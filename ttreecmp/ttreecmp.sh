#!/usr/bin/env bash
[[ ${__KK_UNITS[@]@a} == A* ]] || source "${BASH_SOURCE%ttreecmp.sh}../../kbool.sh" || return
kk.unit ttreecmp || return $__kk_unit_rc

# ttreecmp: is a copy of files and folders whole, and may its source be deleted? Two
# manifests, lists of what is there (a source's and its copy's), and their compare: a
# verdict per item, what differs, and of the complete items the files and folders of the
# source. Nothing is copied or deleted here. The tools (find, stat) run as batches of a job
# of kcl/tjob. Plain functions, no class, no screen. The calls: "The API" below; README.md.
#
# Every doubt answers "not complete": who moves a tree deletes what is called complete here.
#
# The comments below say `kfm` for the shell that runs the job, and "the box" for what shows
# its progress there: the file manager kfm (kcl/fv.fm) is the program this was made for. The
# § and S…, H…, M…, FM-… of the comments: kcl/docs/dev/fm/PLAN.md.
#
# Answers in RESULT and by the status (kcl/README.md 1.1): 0 the value; 1 there is none,
# RESULT ''; 2 a malformed call, RESULT ''. Nothing is ever printed. Every call keeps REPLY.
# Locals `__tc_*` and, what a work function reads of its caller's, `__tcw_*`: a name given
# by a caller (of a list, a manifest, a P) begins with none of `__tc`, `__TC_`, `TTREECMP_`,
# those of tjob (`__tj`, `__TJ_`, `TJOB_`) and `__kk`, and is not RESULT, REPLY or IFS (else
# rc 2: ttreecmp._mname). Globals `__TC_*` (private) and `TTREECMP_*` (read by the caller,
# written here only). set -eu clean.

# Locale self-heal (decision D6, kcl/README.md 1.6), as every kcl unit has it:
# kk.localeDefault exports LC_CTYPE=C.UTF-8 when none of LC_ALL, LC_CTYPE, LANG
# is set. The unit's own reads are in the C locale.
ttreecmp._settings() {
    kk.localeDefault
    return 0
}
kk.settings ttreecmp._settings LC_CTYPE || return

# (tjob: the job that runs find and stat, and the work in its polls)
kk.uses tjob || return

# ---- state ----------------------------------------------------------------------
# This unit's functions alone write what this paragraph names. The last compare's answers:
# TTREECMP_VERDICT[k] item k's verdict ('' complete), TTREECMP_EXTRA[k] how many entries only its
# copy has (information); TTREECMP_FILES and TTREECMP_FOLDERS the complete items' sources, the
# folders bottom-up; TTREECMP_DIFF_ITEM / TTREECMP_DIFF_PATH / TTREECMP_DIFF_KIND an entry that
# differs: its item, relative path, class (m k s u x). Private: __TC_JPV the manifest's `find
# -printf` ('' probe once, 1: its exact format works, else not; tjob.findPrints says less), __TC_JSF
# the stat flavour ('' probe once, 0 none, 1 GNU -c, 2 BSD -f)
declare -ga TTREECMP_VERDICT=() TTREECMP_EXTRA=() TTREECMP_FILES=() TTREECMP_FOLDERS=()
declare -ga TTREECMP_DIFF_ITEM=() TTREECMP_DIFF_PATH=() TTREECMP_DIFF_KIND=()
declare -g __TC_JPV='' __TC_JSF=''

# ---- the manifest and the compare (stage 16, PLAN §6.6, S3, S4) -------------------------
# A manifest M is six arrays, and their shape is public: a caller may fill them itself (an
# archive's listing against the unpacked tree). Per item k: M_r[k] its path (what the
# entries' paths are put behind), M_x[k] what is wrong with the whole of it: '', gone,
# unreadable, error. Per entry j: M_i[j] its item k, M_p[j] its path relative to the item
# ('' the item itself, which each item that is there has), M_k[j] its kind (one character,
# find's %y letter as it is: f d l p s b c D …; `-` gone between the walk and its test),
# M_z[j] a regular file's size (digits; anything else is not known). A folder before what is
# in it, as find lists.
#
# ttreecmp.read makes one. Built as batches of the job, so the box shows it (`Verifying…`)
# and cancel works: the manifest batches
# (tjob.add -i: find, stat) and work batches (tjob.work: this unit's own parse
# of their output, run in bounded parts in the job's polls). NUL-safe by
# construction: no name is ever taken from an LF-split stream (the runner's
# reader splits on LF, and a name may hold an LF: FM-N3). Each batch's stdout
# goes to a file of the job's own (S4: in one folder of the staging folder,
# `.MARK-mf-PID-K`, tjob.folder — a name kfm's engines leave alone; the
# files made there exclusively and fork-free, tjob.sink; tjob.add -o), its stderr
# to the pipe as messages (TJOB_LINES); a find batch's file is read back with
# `mapfile -d '' -n` a part a call (untimed, from a plain file: none of bash
# < 5.3's timed-read traps), one NUL-ended record per entry:
#   find -P ITEMS… FILE -printf '%y%s %p\0'  where this very format works
#            (__TC_JPV, ttreecmp._probe): the kind letter, the size, a blank, the
#            path
#   find -P ITEMS… FILE -print0  elsewhere (macOS, FreeBSD, busybox): the
#            path only; the kinds from bash's own tests (-L -d -f -p -S -b
#            -c -e, no fork; o another kind), the regular files' sizes from
#            `stat` batches into files of their own (GNU `-c %s`, BSD `-f
#            %z`: __TC_JSF, probed the same way; no stat: every
#            size `?`) — digits only, one LF-ended line per path given, so
#            nothing there can be a name; a batch whose status is not 0 or
#            whose line count is not its path count gives its files the size
#            `?` (never equal: their items are not complete)
# FILE (the batch's own output file) is find's last path: its record must be
# the file's last; one that is not there means the output was cut — its last
# record (maybe without its NUL) is dropped and the batch counts as failed.
# A record belongs to the item whose path it is or begins (`ITEM/…`); items
# that lie inside one another, or twice, are refused, so that is never
# ambiguous, and the records come in the items' order. What makes an item
# not complete comes from the file system only: a folder in it that bash
# cannot read and enter (-r -x) marks it `unreadable`; an item with no
# record is `gone` (`error` when its batch failed and it is still there); one with an entry listed twice (a folder changed under
# find) and every other item of a find batch that failed (its status
# not 0, or its output cut) is `error` (conservative: the source is kept).
# No tool message is parsed for a decision.
#
# The compare (§6.6, S3): a source manifest A, the manifest B of its copy and
# P, what this job PLACED there: item k of A against item k of B by relative
# path (kind; size for a file). TTREECMP_VERDICT[k] '' complete, else its reasons — A's
# flag (gone, unreadable, error; gone too: no entry of its own), B's as copy-unreadable /
# copy-error (copy-gone: gone, and yet it has entries), alias
# (B's item is A's, or a folder that A's lies in, or another of B's: the same file — `-ef`; a link: the
# same folder and name, or for two of B's any name and their targets alike;
# no locale: B's items grouped by what one file has once — kind, size, a
# folder's entries and bytes — and `-ef` within each group), alike (a group
# too big to check: MAX), missing=N (entries not in the
# copy), kind=N (another kind, or one nobody knows: `-`, `?`, `U`, `o`), size=N, kept=N
# (non-folder entries of A whose copy this job
# did not place: their path is not in P, nor a folder above them, nor the
# item — a merge's skip, a late conflict's target, a file kept: H1). P is
# positive and fail-safe: what it does not name is not placed, so with empty arrays
# nothing verifies; that all of B is the job's own has to be said (`-`).
# TTREECMP_EXTRA[k] the entries only in the copy (information: they do not threaten the
# source). TTREECMP_DIFF_ITEM / TTREECMP_DIFF_PATH / TTREECMP_DIFF_KIND name each entry
# that differs: its item, its relative path, its class — m missing in the copy, k of
# another kind, s of another size, u a size not known, x only in the copy.
# TTREECMP_FILES = the non-folder entries of the complete items' sources: what a move
# deletes, and nothing else; TTREECMP_FOLDERS = their folders bottom-up (the
# reverse of A's order: each after everything inside it) for `rmdir`,
# which fails on anything left. An item with any reason keeps its whole
# source: none of its entries is listed (S3). Run as a work batch of the open
# job (the box, cancel: every TTREECMP_ array emptied), else here.
#
# The API (each returns, none exits; RESULT '' wherever the status is not 0):
#   ttreecmp.read ITEMS M  the manifest of the absolute paths in the
#                array ITEMS (by name) into M's six arrays, emptied first (a refusal,
#                a cancel: M stays empty). An open job,
#                no batch waiting, a staging folder (S4); run at once. rc 0, RESULT
#                the number of entries; 1 cancelled (the staging folder gone);
#                2 ITEMS no list (an indexed array without a hole), a name that cannot be, one of M's
#                arrays that cannot be written as it is (readonly, associative, `declare -i`), a bad
#                item (not absolute, ending in `/`, twice, one inside
#                another; nothing run); 3 no open job, batches waiting, no
#                staging folder, or no file could be made in it
#   ttreecmp.compare [-a MAX] A B P  the compare (above) into the TTREECMP_… arrays; RESULT the
#                number of complete items. P the arrays P_i P_p: per entry the item
#                index and the relative path (`.` the whole item; normal
#                form: no empty, `.` or `..` part, no `/` at an end) the job
#                placed (empty arrays: nothing); `-` in P's place: all that is
#                in B. MAX how many pairs of B's items may be checked for being one
#                file (20000; below 0: no look at all). rc 1 cancelled; 2 no P, a bad name or MAX, A and
#                B without the same number of items, a manifest or a P that is not one: an array
#                missing or with a hole, of another length than its fellows, an M_r that is '',
#                an item twice or in another of the same manifest, another word in M_x, an item number out of range, a kind that is not one character,
#                a path not in normal form ('' in a manifest: the item itself), an entry twice.
#                The arrays are empty each time the status is not 0
#   ttreecmp.why K              RESULT = TTREECMP_VERDICT[K] in words ("2 missing in the
#                copy; 1 of another size in the copy"; '' complete). rc 2: K is no item of the last
#                compare
#   ttreecmp.findPrints    rc 0: a find here writes NUL-ended names by -printf (below); 1: not, or it cannot be
#                asked here (no job with a staging folder). RESULT kept

# ttreecmp._probe — the manifest's tools, probed once a session (__TC_JPV, then __TC_JSF
# where __TC_JPV is not 1; '' until then), before the run, never in a poll: each by
# the very call a batch makes (`command`: a function of that name is not asked, as env asks none), on a file of the job's own (tjob.sink: F,
# 4 bytes written; each probe's output to a new file of its own, all made
# first), its output parsed (`1<>`: a new empty file opened as it is, no
# truncation, so a caller's noclobber does not refuse it; no `>|`, which
# the static scan of kfm's 001 reads as a pipe). __TC_JPV 1: `find -P F -printf '%y%s %p\0'` wrote
# exactly F's record (`f4 F`, NUL); else 0 (a find that takes -printf but
# not this format: FreeBSD's, which ends the format at `\0` — its records
# have no NUL). Where __TC_JPV is not 1, __TC_JSF 1: `stat -c %s -- F`
# wrote exactly `4`, one line; else 2: `stat -f %z -- F` did; else 0 (no
# stat: every size `?`). A status not 0 or any other output: not that one
# (fail-safe). rc 1: no file made (tjob.sink; nothing probed)
ttreecmp._probe() {
    local __tc_f __tc_v __tc_w __tc_j RESULT=''
    local -a __tc_a=() __tc_o=()
    # (F, then the outputs: find's, stat -c's, stat -f's)
    for __tc_j in 0 1 2 3; do tjob.sink || return 1; __tc_o+=("$RESULT"); done
    __tc_f=${__tc_o[0]}
    { printf 'kfmx' 1<> "$__tc_f"; } 2>/dev/null || :
    if [[ -z $__TC_JPV ]]; then
        __TC_JPV=0 __tc_v='' __tc_w=''
        if command find -P "$__tc_f" -printf '%y%s %p\0' 2>/dev/null </dev/null 1<> "${__tc_o[1]}" \
            && { IFS= read -r -d '' __tc_v && ! IFS= read -r -d '' __tc_w; } 2>/dev/null < "${__tc_o[1]}" \
            && [[ $__tc_v == "f4 $__tc_f" && -z $__tc_w ]]; then __TC_JPV=1; fi
    fi
    if ! [ "$__TC_JPV" = 1 ] && [[ -z $__TC_JSF ]]; then
        __TC_JSF=0
        for __tc_j in 1 2; do
            __tc_a=(-c %s) __tc_v='' __tc_w=''
            if (( __tc_j == 2 )); then __tc_a=(-f %z); fi
            if command stat "${__tc_a[@]}" -- "$__tc_f" 2>/dev/null </dev/null 1<> "${__tc_o[__tc_j + 1]}" \
                && { IFS= read -r __tc_v && ! IFS= read -r -d '' __tc_w; } 2>/dev/null < "${__tc_o[__tc_j + 1]}" \
                && [[ $__tc_v == 4 && -z $__tc_w ]]; then __TC_JSF=$__tc_j; break; fi
        done
    fi
    return 0
}

# ttreecmp._mname M — rc 0: M can name a list, a manifest or a P: an identifier, and neither M nor
# the names made of it (`M_r` …) are the unit's own, tjob's, kbool's (its namerefs and work state would
# meet them as their own). (Cut, not matched: a nocasematch of the caller's changes nothing)
ttreecmp._mname() {
    local __tc_e
    if ! kk._is_ident "${1-}" || [ "$1" = RESULT ] || [ "$1" = REPLY ] || [ "$1" = IFS ]; then return 1; fi
    for __tc_e in __tc __TC_ TTREECMP_ __tj __TJ_ TJOB_ __kk; do
        if [ "${1#"$__tc_e"}" != "$1" ] || [ "$1"_ = "$__tc_e" ]; then return 1; fi
    done
}
# ttreecmp._plain V N — rc 0: V is a plain number of at most N digits: no sign, no 0 before others
ttreecmp._plain() { [[ -n $1 && $1 != *[!0123456789]* && ( $1 == 0 || $1 != 0* ) && ${#1} -le $2 ]]; }
# ttreecmp._list NAME — rc 0: an indexed array without a hole (0 … n-1). An empty one tells its kind but on
# bash 5.1: any variable without a value passes there
ttreecmp._list() {
    local -
    set +u
    local -n __tc_lr=$1
    local __tc_lt=${__tc_lr@a}
    if (( ${#__tc_lr[@]} )); then
        local -a __tc_lx=()
        __tc_lx=("${__tc_lr[@]:${#__tc_lr[@]}:1}")
        [ "${__tc_lt%%a*}" != "$__tc_lt" ] && (( ! ${#__tc_lx[@]} ))
        return
    fi
    __tc_lt+=${__tc_lr[*]@a}
    if [ "${__tc_lt%%a*}" != "$__tc_lt" ]; then return 0; fi
    (( BASH_VERSINFO[0] == 5 && BASH_VERSINFO[1] == 1 )) && [[ -z $__tc_lt ]] && declare -p "$1" >/dev/null 2>&1
}
# ttreecmp._out NAME — NAME made an empty indexed array (what it held is gone). rc 1: it cannot take
# any path as it is: readonly (as it was), associative, `declare -i -l -u -c` (empty). Tried with a value, by
# printf -v: to a readonly one it is only a status, where an assignment ends the caller's function too
ttreecmp._out() {
    local __tc_j=0
    printf -v "$1[__tc_j]" %s 1+1 2>/dev/null || return 1
    local -n __tc_lr=$1
    __tc_lr=()
    printf -v "$1[__tc_j]" %s 1+1
    if [ "${!__tc_lr[*]}" = 0 ] && [ "${__tc_lr[0]}" = 1+1 ]; then
        printf -v "$1[__tc_j]" %s aB
        if [ "${__tc_lr[0]}" = aB ]; then __tc_lr=(); return 0; fi
    fi
    __tc_lr=()
    return 1
}

# ttreecmp._apart NAME — rc 0: of the paths in the list NAME none is there twice and none lies in another, by their text
ttreecmp._apart() {
    local -n __tc_lr=$1
    local -A __tc_s=()
    local __tc_p
    for __tc_p in ${__tc_lr[@]+"${__tc_lr[@]}"}; do
        if [[ -n ${__tc_s[/$__tc_p]+x} ]]; then return 1; fi
        __tc_s[/$__tc_p]=1
    done
    for __tc_p in ${__tc_lr[@]+"${__tc_lr[@]}"}; do
        while [[ $__tc_p == */* ]]; do
            __tc_p=${__tc_p%/*}
            if [[ -n $__tc_p && -n ${__tc_s[/$__tc_p]+x} ]]; then return 1; fi
        done
    done
    return 0
}

# ttreecmp.findPrints — rc 0: a find of this session writes NUL-ended names by -printf (__TC_JPV 1:
# ttreecmp._probe, which has to run first where __TC_JPV is '': an open job with a staging folder).
# REPLY and RESULT kept
ttreecmp.findPrints() {
    if [[ -z $__TC_JPV ]]; then ttreecmp._probe || return 1; fi
    [ "$__TC_JPV" = 1 ]
}

# ttreecmp.read ITEMS M — see above
ttreecmp.read() {
    local __tc_rn=''
    RESULT=''
    ttreecmp._read "$@" || return
    RESULT=$__tc_rn
}

# ttreecmp._read ITEMS M — ttreecmp.read with a RESULT of its own (what the job's functions
# and the calls of tjob write); the answer into its caller's __tc_rn. The work after find (the
# records, the kinds, the sizes, the folders' -r -x, the failed batches) is
# ttreecmp._mfw's, in work batches; its state is the __tcw_* locals here (the
# result copied into M's arrays at the end, from this frame). (An assoc's
# value is copied out before any arithmetic: a key is a path, and `(( a[$k]
# ))` would expand it again)
ttreecmp._read() {
    [[ ${LC_ALL[@]@a} == *r* ]] || local LC_ALL=C
    local __tc_k __tc_j __tc_p __tc_e=0 __tc_g RESULT=''
    local -a __tc_x=() __tc_a=()
    local __tcw_ph __tcw_j __tcw_i __tcw_c __tcw_ld __tcw_fd='' __tcw_hd __tcw_hv
    local -a __tcw_r=() __tcw_x=() __tcw_ei=() __tcw_ep=() __tcw_ek=() __tcw_ez=() __tcw_pp=() __tcw_pi=() \
        __tcw_fb=() __tcw_fn=() __tcw_sk=() __tcw_tr=() __tcw_rs=() __tcw_fp=() __tcw_fj=() __tcw_bs=() __tcw_bn=() __tcw_ss=()
    local -A __tcw_pos=() __tcw_sn=()
    # (the items first: they may be an array of M's; then M emptied, before any other refusal:
    # never an older manifest left)
    if (( $# != 2 )) || ! ttreecmp._mname "$1" || ! ttreecmp._list "$1"; then __tc_e=1
    else
        local -n __tc_ci=$1
        __tcw_r=(${__tc_ci[@]+"${__tc_ci[@]}"})
    fi
    if ! ttreecmp._mname "${2-}"; then return 2; fi
    for __tc_k in r x i p k z; do ttreecmp._out "${2}_$__tc_k" || __tc_e=1; done
    if (( __tc_e )); then return 2; fi
    for (( __tc_k = 0; __tc_k < ${#__tcw_r[@]}; __tc_k++ )); do
        __tc_p=${__tcw_r[__tc_k]}
        if ! [[ $__tc_p == /?* || ( ( $OSTYPE == cygwin* || $OSTYPE == msys* ) && $__tc_p == [ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz]:/?* ) ]] \
            || [[ $__tc_p == */ ]]; then return 2; fi
        __tcw_pos[$__tc_p]=$__tc_k
    done
    if ! ttreecmp._apart __tcw_r; then return 2; fi
    if ! tjob.isReady; then return 3; fi
    tjob.get stage
    if [[ -z $RESULT ]]; then return 3; fi
    # (once more when bash lost the status of a find or a stat, 254: not an `error` of its items, no size `?` yet)
    for (( __tc_g = 0; __tc_g < 2; __tc_g++ )); do
        __tcw_ph=1 __tcw_j=0 __tcw_i=0 __tcw_c=-1 __tcw_ld=0 __tcw_hd='' __tcw_hv=0
        __tcw_x=() __tcw_ei=() __tcw_ep=() __tcw_ek=() __tcw_ez=() __tcw_pp=() __tcw_pi=() __tcw_fn=() __tcw_sk=() __tcw_tr=() \
            __tcw_fp=() __tcw_fj=() __tcw_bs=() __tcw_bn=() __tcw_ss=() __tcw_sn=()
        for (( __tc_k = 0; __tc_k < ${#__tcw_r[@]}; __tc_k++ )); do
            __tcw_x[__tc_k]=gone
            if [[ -e ${__tcw_r[__tc_k]} || -L ${__tcw_r[__tc_k]} ]]; then __tcw_pp+=("${__tcw_r[__tc_k]}") __tcw_pi+=("$__tc_k"); fi
        done
        if (( ! ${#__tcw_pp[@]} )); then break; fi
        # (the tools probed once a session: here, never in a poll)
        if [[ -z $__TC_JPV ]] || { ! [ "$__TC_JPV" = 1 ] && [[ -z $__TC_JSF ]]; }; then ttreecmp._probe || return 3; fi
        __tc_a=(-print0)
        if [ "$__TC_JPV" = 1 ]; then __tc_a=(-printf '%y%s %p\0'); fi
        # (the find batches: one file each, all made before the first is
        # added; the file is each one's last path; __tcw_fn their numbers)
        tjob.split __tcw_pp "${#__tcw_pp[@]}"
        __tcw_fb=("${TJOB_SPLIT[@]}")
        for (( __tc_j = 0; __tc_j + 1 < ${#__tcw_fb[@]}; __tc_j++ )); do tjob.sink || return 3; __tcw_sk+=("$RESULT"); done
        tjob.progressBase
        for (( __tc_j = 0; __tc_j + 1 < ${#__tcw_fb[@]}; __tc_j++ )); do
            __tc_x=(find -P)
            for (( __tc_k = __tcw_fb[__tc_j]; __tc_k < __tcw_fb[__tc_j + 1]; __tc_k++ )); do __tc_x+=("${__tcw_pp[__tc_k]}"); done
            tjob.add -i -w "$(( __tcw_fb[__tc_j + 1] - __tcw_fb[__tc_j] ))" -o "${__tcw_sk[__tc_j]}" -- "${__tc_x[@]}" "${__tcw_sk[__tc_j]}" "${__tc_a[@]}" || return 3
            __tcw_fn+=("$RESULT")
        done
        tjob.workAdd ttreecmp._mfw || return 3
        # (the file a cancel left open closed here; a -s job never stops on a
        # manifest's batch, only on a tool's)
        __tc_e=0
        tjob.run || __tc_e=$?
        if [[ -n $__tcw_fd ]]; then exec {__tcw_fd}<&-; __tcw_fd=''; fi
        if (( __tc_e )); then return 1; fi
        # (the work not done to its end — a batch of its own refused —: nothing is known)
        if (( __tcw_ph != 5 )); then return 3; fi
        for __tc_j in "${__tcw_fn[@]}" ${__tcw_bn[@]+"${__tcw_bn[@]}"}; do if [ "${TJOB_STATUS[__tc_j]-}" = 254 ]; then __tc_e=1; fi; done
        if (( ! __tc_e )); then break; fi
    done
    local -n __tc_mr=${2}_r __tc_mx=${2}_x __tc_mi=${2}_i __tc_mp=${2}_p __tc_mk=${2}_k __tc_mz=${2}_z
    __tc_mr=(${__tcw_r[@]+"${__tcw_r[@]}"}) __tc_mx=(${__tcw_x[@]+"${__tcw_x[@]}"})
    __tc_mi=(${__tcw_ei[@]+"${__tcw_ei[@]}"}) __tc_mp=(${__tcw_ep[@]+"${__tcw_ep[@]}"})
    __tc_mk=(${__tcw_ek[@]+"${__tcw_ek[@]}"}) __tc_mz=(${__tcw_ez[@]+"${__tcw_ez[@]}"})
    __tc_rn=${#__tcw_ei[@]}
}

# ttreecmp._mfw — ttreecmp.read's work (tjob.work's contract; its state the
# __tcw_* locals of ttreecmp._read), 64 records or 128 entries a call (some
# 20 ms on a Windows runtime: a UI poll's budget), in
# phases (__tcw_ph): 1 the find batches' files, read a part a call (`mapfile
# -n` from the file kept open between calls; ttreecmp._read closes one a cancel
# left open; the progress the items reached; an item's first record is its
# own path; anything else is dropped and the batch counts as cut; a path the item had already: dropped, the item `error`); 2 (-print0)
# the kinds by bash's tests, then the stat batches added with a work batch
# after them (rc 1 here: this one is done); 3 (-print0) their files, a batch
# a call; 4 the folders' -r -x, then the failed or cut find batches; done
ttreecmp._mfw() {
    [[ ${LC_ALL[@]@a} == *r* ]] || local LC_ALL=C
    local __tc_v __tc_k __tc_z __tc_p __tc_t __tc_e __tc_q=0 __tc_j __tc_b __tc_n=0 RESULT=''
    local -a __tc_x=() __tc_rs=()
    case $__tcw_ph in
        1)
            if (( __tcw_j + 1 >= ${#__tcw_fb[@]} )); then
                __tcw_ph=4 __tcw_i=0
                tjob.progress 0 "${#__tcw_ei[@]}"
                if ! [ "$__TC_JPV" = 1 ]; then __tcw_ph=2; fi
                return 0
            fi
            if (( ! __tcw_ld )); then
                __tcw_hv=0 __tcw_hd=''
                tjob.progress +0 "${#__tcw_pp[@]}"
                if ! { exec {__tcw_fd}<"${__tcw_sk[__tcw_j]}"; } 2>/dev/null; then
                    __tcw_fd='' __tcw_tr[__tcw_j]=1 __tcw_j=$(( __tcw_j + 1 ))
                    return 0
                fi
                __tcw_ld=1
            fi
            # (64 records from the open file, the last one held back: at the
            # file's end it must be the end mark — else the output was cut,
            # and that record is dropped)
            __tcw_rs=() __tc_b=$__tcw_j
            if (( __tcw_hv )); then __tcw_rs=("$__tcw_hd"); fi
            mapfile -d '' -n 64 -O "$__tcw_hv" -u "$__tcw_fd" -t __tcw_rs 2>/dev/null || :
            __tc_q=$(( ${#__tcw_rs[@]} - __tcw_hv )) __tcw_hv=0
            if (( ${#__tcw_rs[@]} )); then __tcw_hd=${__tcw_rs[${#__tcw_rs[@]} - 1]} __tcw_hv=1; unset '__tcw_rs[-1]'; fi
            if (( __tc_q < 64 )); then
                __tc_v=$__tcw_hd
                if [ "$__TC_JPV" = 1 ]; then __tc_v=${__tc_v#*' '}; fi
                if (( ! __tcw_hv )) || ! [ "$__tc_v" = "${__tcw_sk[__tcw_j]}" ]; then __tcw_tr[__tcw_j]=1; fi
                exec {__tcw_fd}<&-
                __tcw_fd='' __tcw_ld=0 __tcw_hv=0 __tcw_j=$(( __tcw_j + 1 ))
            fi
            for __tc_v in ${__tcw_rs[@]+"${__tcw_rs[@]}"}; do
                __tc_k='' __tc_z='' __tc_p=$__tc_v
                if [ "$__TC_JPV" = 1 ]; then
                    if [[ $__tc_v != *' '* ]]; then __tcw_tr[__tc_b]=1; continue; fi
                    __tc_z=${__tc_v%%' '*} __tc_p=${__tc_v#*' '}
                    __tc_k=${__tc_z:0:1} __tc_z=${__tc_z:1}
                    if [[ -z $__tc_k || $__tc_z == *[!0123456789]* ]]; then __tcw_tr[__tc_b]=1; continue; fi
                    if ! [ "$__tc_k" = f ]; then __tc_z=''; fi
                fi
                if [[ -z $__tc_p ]]; then __tcw_tr[__tc_b]=1; continue; fi
                __tc_t=${__tcw_pos[$__tc_p]--1}
                if (( __tc_t > __tcw_c )); then __tcw_c=$__tc_t __tc_e='' __tcw_x[__tc_t]='' __tcw_sn=() __tc_n=$(( __tc_n + 1 ))
                elif (( __tcw_c >= 0 )) && [[ $__tc_p == "${__tcw_r[__tcw_c]}"/?* ]]; then __tc_e=${__tc_p:${#__tcw_r[__tcw_c]}+1}
                else __tcw_tr[__tc_b]=1; continue; fi
                if [[ -n ${__tcw_sn[/$__tc_e]+x} ]]; then __tcw_x[__tcw_c]=error; continue; fi
                __tcw_sn[/$__tc_e]=1
                __tcw_ei+=("$__tcw_c") __tcw_ep+=("$__tc_e") __tcw_ek+=("$__tc_k") __tcw_ez+=("$__tc_z")
            done
            __tcw_rs=()
            tjob.progress "+$__tc_n"
            return 0 ;;
        2)
            # (up to 8 file tests an entry: the clock read every 8 entries, 10 ms at most)
            __tc_t=${EPOCHREALTIME//[!0123456789]/}
            for (( ; __tcw_i < ${#__tcw_ei[@]} && __tc_q < 128; __tcw_i++, __tc_q++ )); do
                if (( __tc_q && ! (__tc_q & 7) && ${EPOCHREALTIME//[!0123456789]/} - __tc_t > 10000 )); then break; fi
                __tc_p=${__tcw_r[__tcw_ei[__tcw_i]]}${__tcw_ep[__tcw_i]:+/${__tcw_ep[__tcw_i]}}
                if [[ -L $__tc_p ]]; then __tc_k=l; elif [[ -d $__tc_p ]]; then __tc_k=d
                elif [[ -f $__tc_p ]]; then __tc_k=f __tcw_fp+=("$__tc_p") __tcw_fj+=("$__tcw_i")
                elif [[ -p $__tc_p ]]; then __tc_k=p; elif [[ -S $__tc_p ]]; then __tc_k=s
                elif [[ -b $__tc_p ]]; then __tc_k=b; elif [[ -c $__tc_p ]]; then __tc_k=c
                elif [[ -e $__tc_p ]]; then __tc_k=o; else __tc_k=-; fi
                __tcw_ek[__tcw_i]=$__tc_k
            done
            tjob.progress "+$__tc_q"
            if (( __tcw_i < ${#__tcw_ei[@]} )); then return 0; fi
            __tcw_i=0 __tcw_j=0 __tcw_ph=4
            tjob.progress 0
            if (( ! ${#__tcw_fp[@]} )); then return 0; fi
            __tcw_ph=3
            tjob.progress 0 "${#__tcw_fp[@]}"
            if (( ! __TC_JSF )); then return 0; fi
            # (the stat batches, each with its file, __tcw_bn their numbers, then this work again)
            tjob.split __tcw_fp "${#__tcw_fp[@]}"
            __tc_x=("${TJOB_SPLIT[@]}")
            for (( __tc_j = 0; __tc_j + 1 < ${#__tc_x[@]}; __tc_j++ )); do
                if ! tjob.sink; then __tcw_ss=(); return 0; fi
                __tcw_ss+=("$RESULT")
            done
            __tcw_bs=("${__tc_x[@]}")
            __tc_x=(stat -c %s --)
            if [ "$__TC_JSF" = 2 ]; then __tc_x=(stat -f %z --); fi
            for (( __tc_j = 0; __tc_j + 1 < ${#__tcw_bs[@]}; __tc_j++ )); do
                __tc_rs=("${__tc_x[@]}")
                for (( __tc_k = __tcw_bs[__tc_j]; __tc_k < __tcw_bs[__tc_j + 1]; __tc_k++ )); do __tc_rs+=("${__tcw_fp[__tc_k]}"); done
                tjob.add -i -w "$(( __tcw_bs[__tc_j + 1] - __tcw_bs[__tc_j] ))" -o "${__tcw_ss[__tc_j]}" -- "${__tc_rs[@]}" || return 3
                __tcw_bn+=("$RESULT")
            done
            tjob.workAdd ttreecmp._mfw || return 3
            return 1 ;;
        3)
            if (( __tcw_j + 1 < ${#__tcw_bs[@]} )); then
                __tc_b=${__tcw_bn[__tcw_j]} __tc_e=0
                mapfile -t __tc_rs 2>/dev/null < "${__tcw_ss[__tcw_j]}" || :
                if [ "${TJOB_STATUS[__tc_b]-}" = 0 ] && (( ${#__tc_rs[@]} == __tcw_bs[__tcw_j + 1] - __tcw_bs[__tcw_j] )); then __tc_e=1; fi
                for (( __tc_k = __tcw_bs[__tcw_j]; __tc_k < __tcw_bs[__tcw_j + 1]; __tc_k++ )); do
                    __tc_v=${__tc_rs[__tc_k - __tcw_bs[__tcw_j]]-} __tc_v=${__tc_v%$'\r'}
                    if (( ! __tc_e )) || [[ -z $__tc_v || $__tc_v == *[!0123456789]* ]]; then __tc_v='?'; fi
                    __tcw_ez[__tcw_fj[__tc_k]]=$__tc_v
                done
                tjob.progress "${__tcw_bs[__tcw_j + 1]}"
                __tcw_j=$(( __tcw_j + 1 ))
                return 0
            fi
            # (no stat batch ran — no stat, no file for its output: every size ?)
            if (( ${#__tcw_bs[@]} < 2 )); then
                for (( __tc_k = 0; __tc_k < ${#__tcw_fj[@]}; __tc_k++ )); do __tcw_ez[__tcw_fj[__tc_k]]='?'; done
            fi
            __tcw_ph=4 __tcw_i=0
            tjob.progress 0 "${#__tcw_ei[@]}"
            return 0 ;;
        4)
            for (( ; __tcw_i < ${#__tcw_ei[@]} && __tc_q < 128; __tcw_i++, __tc_q++ )); do
                if ! [ "${__tcw_ek[__tcw_i]}" = d ]; then continue; fi
                __tc_p=${__tcw_r[__tcw_ei[__tcw_i]]}${__tcw_ep[__tcw_i]:+/${__tcw_ep[__tcw_i]}}
                if ! [[ -r $__tc_p && -x $__tc_p ]]; then __tcw_x[__tcw_ei[__tcw_i]]=unreadable; fi
            done
            tjob.progress "+$__tc_q"
            if (( __tcw_i < ${#__tcw_ei[@]} )); then return 0; fi
            # (a find batch that failed or was cut: each of its items with no reason yet `error`; so one with no
            # record that is still there)
            for (( __tc_j = 0; __tc_j + 1 < ${#__tcw_fb[@]}; __tc_j++ )); do
                if [ "${TJOB_STATUS[__tcw_fn[__tc_j]]-}" = 0 ] && [[ -z ${__tcw_tr[__tc_j]-} ]]; then continue; fi
                for (( __tc_k = __tcw_fb[__tc_j]; __tc_k < __tcw_fb[__tc_j + 1]; __tc_k++ )); do
                    __tc_v=${__tcw_x[__tcw_pi[__tc_k]]} __tc_p=${__tcw_pp[__tc_k]}
                    if [[ -z $__tc_v ]] || { [ "$__tc_v" = gone ] && [[ -e $__tc_p || -L $__tc_p ]]; }; then __tcw_x[__tcw_pi[__tc_k]]=error; fi
                done
            done
            __tcw_ph=5
            return 1 ;;
    esac
    return 1
}

# ttreecmp._alias P Q [F] — rc 0: P and Q are the same file: `-ef` where
# neither is a link (both there). Where one is (a link's target is never
# taken for it): the same folder (`-ef`) and the same name — F 1: any name,
# and then their targets alike (both there and `-ef`, or neither there):
# two links in one folder whose names a file system folds into one. Without F two names that differ
# in their case only are looked at in the same way
ttreecmp._alias() {
    local __tc_a=${1%/*} __tc_b=${2%/*}
    # (a caller's own manifest may have a relative path)
    if [[ $1 != */* ]]; then __tc_a=.; fi
    if [[ $2 != */* ]]; then __tc_b=.; fi
    if [[ -L $1 || -L $2 ]]; then
        local __tc_c=${1##*/} __tc_d=${2##*/}
        if [ "${3-}" = 1 ] || ! [ "$__tc_c" = "$__tc_d" ]; then
            if ! [ "${3-}" = 1 ] && ! [ "${__tc_c,,}" = "${__tc_d,,}" ]; then return 1; fi
            [[ -e $1 && -e $2 && $1 -ef $2 ]] || [[ ! -e $1 && ! -e $2 ]] || return 1
        fi
        [[ ${__tc_a:-/} -ef ${__tc_b:-/} ]]
    else [[ -e $1 && -e $2 && $1 -ef $2 ]]; fi
}

# ttreecmp._holds D P — rc 0: P lies in D: D is a folder, no link, and one of the folders above P, as P is written, is D
ttreecmp._holds() {
    if [[ ! -d $1 || -L $1 ]]; then return 1; fi
    local __tc_p=$2
    while [[ $__tc_p == */* ]]; do
        __tc_p=${__tc_p%/*}
        if [[ ${__tc_p:-/} -ef $1 ]]; then return 0; fi
    done
    [[ $2 != /* && $2 != [[:alpha:]]:/* && $1 -ef . ]]
}

# ttreecmp.compare [-a MAX] A B P — see above
ttreecmp.compare() {
    local __tc_rn='' __tc_rc=0
    RESULT=''
    ttreecmp._compare "$@" || __tc_rc=$?
    if (( __tc_rc )); then
        TTREECMP_VERDICT=() TTREECMP_EXTRA=() TTREECMP_FILES=() TTREECMP_FOLDERS=() TTREECMP_DIFF_ITEM=() TTREECMP_DIFF_PATH=() TTREECMP_DIFF_KIND=()
        return "$__tc_rc"
    fi
    RESULT=$__tc_rn
}

# ttreecmp._norm P — rc 0: P is a relative path in normal form: not empty, no empty, `.` or `..` part, no `/` at an end
ttreecmp._norm() { [[ /$1/ != *//* && /$1/ != */./* && /$1/ != */../* ]]; }

# ttreecmp._compare [-a MAX] A B P — ttreecmp.compare; the answer into its caller's __tc_rn. A, B and P: their arrays
# are there, without a hole and as long as they have to be (else rc 2), and copied into the __tcw_* locals
# here (ttreecmp._mcw's state; what is in them is checked there, in the polls: one thing bad, rc 2); then
# the work: B's entries in one assoc keyed `K/REL` (never empty, never `@`
# or `*`), P's paths in another (`.` stored as ''); per item k its counts:
# B's entries, those A has too, A's missing from B, of another kind, of
# another size, not placed. A size that is not a plain number is `?` and never
# matches; nor does a kind nobody knows (`-` `?` `U` `o`). The aliases need no locale: B's items are
# grouped by what one file has once — its kind, a file's size, a folder's
# entry count and bytes (two names of one folder walked alike) — and
# compared pairwise (`-ef`, ttreecmp._alias 1) within each group: at most MAX
# checks (20000) in all; a group past what is left is not checked, its items
# `alike` (fail-safe). MAX below 0: nobody looks, no item is `alike`
ttreecmp._compare() {
    [[ ${LC_ALL[@]@a} == *r* ]] || local LC_ALL=C
    local __tc_k __tc_m
    local -a __tcw_ar=() __tcw_ax=() __tcw_ai=() __tcw_ap=() __tcw_ak=() __tcw_az=() __tcw_br=() __tcw_bx=() \
        __tcw_bi=() __tcw_bp=() __tcw_bk=() __tcw_bz=() __tcw_pi=() __tcw_pp=() __tcw_bt=() __tcw_bu=() __tcw_ow=() \
        __tcw_nb=() __tcw_nm=() __tcw_ms=() __tcw_kd=() __tcw_sz=() __tcw_kp=() __tcw_al=() __tcw_gl=() \
        __tcw_rv=() __tcw_re=() __tcw_rf=() __tcw_rd=() __tcw_ri=() __tcw_rp=() __tcw_rk=()
    local -A __tcw_h=() __tcw_u=() __tcw_cv=() __tcw_gk=()
    local __tcw_ph=0 __tcw_i=0 __tcw_n=0 __tcw_bad=0 __tcw_gx=0 __tcw_gy=1 __tcw_va=20000 __tcw_pa=0
    if [ "${1-}" = -a ]; then
        __tc_k=${2-}
        if ! ttreecmp._plain "${__tc_k#-}" 18; then return 2; fi
        __tcw_va=$__tc_k; shift 2
    fi
    # (IFS readonly: the lists of numbers in the work could not be cut)
    if (( $# != 3 )) || [[ ${IFS[@]@a} == *r* ]]; then return 2; fi
    if [ "$3" = - ]; then __tcw_pa=1; elif ! ttreecmp._mname "$3" || ! ttreecmp._list "${3}_i" || ! ttreecmp._list "${3}_p"; then return 2; fi
    for __tc_m in "$1" "$2"; do
        if ! ttreecmp._mname "$__tc_m"; then return 2; fi
        for __tc_k in r x i p k z; do ttreecmp._list "${__tc_m}_$__tc_k" || return 2; done
    done
    local -n __tc_ar=${1}_r __tc_ax=${1}_x __tc_ai=${1}_i __tc_ap=${1}_p __tc_ak=${1}_k __tc_az=${1}_z \
        __tc_br=${2}_r __tc_bx=${2}_x __tc_bi=${2}_i __tc_bp=${2}_p __tc_bk=${2}_k __tc_bz=${2}_z
    if ! ttreecmp._apart "${1}_r" || ! ttreecmp._apart "${2}_r"; then return 2; fi
    if (( ${#__tc_ar[@]} != ${#__tc_br[@]} || ${#__tc_ax[@]} != ${#__tc_ar[@]} || ${#__tc_bx[@]} != ${#__tc_br[@]} )); then return 2; fi
    if (( ${#__tc_ap[@]} != ${#__tc_ai[@]} || ${#__tc_ak[@]} != ${#__tc_ai[@]} || ${#__tc_az[@]} != ${#__tc_ai[@]} )); then return 2; fi
    if (( ${#__tc_bp[@]} != ${#__tc_bi[@]} || ${#__tc_bk[@]} != ${#__tc_bi[@]} || ${#__tc_bz[@]} != ${#__tc_bi[@]} )); then return 2; fi
    __tcw_ar=(${__tc_ar[@]+"${__tc_ar[@]}"}) __tcw_ax=(${__tc_ax[@]+"${__tc_ax[@]}"}) __tcw_ai=(${__tc_ai[@]+"${__tc_ai[@]}"})
    __tcw_ap=(${__tc_ap[@]+"${__tc_ap[@]}"}) __tcw_ak=(${__tc_ak[@]+"${__tc_ak[@]}"}) __tcw_az=(${__tc_az[@]+"${__tc_az[@]}"})
    __tcw_br=(${__tc_br[@]+"${__tc_br[@]}"}) __tcw_bx=(${__tc_bx[@]+"${__tc_bx[@]}"}) __tcw_bi=(${__tc_bi[@]+"${__tc_bi[@]}"})
    __tcw_bp=(${__tc_bp[@]+"${__tc_bp[@]}"}) __tcw_bk=(${__tc_bk[@]+"${__tc_bk[@]}"}) __tcw_bz=(${__tc_bz[@]+"${__tc_bz[@]}"})
    if (( ! __tcw_pa )); then
        local -n __tc_pi=${3}_i __tc_pp=${3}_p
        if (( ${#__tc_pi[@]} != ${#__tc_pp[@]} )); then return 2; fi
        __tcw_pi=(${__tc_pi[@]+"${__tc_pi[@]}"}) __tcw_pp=(${__tc_pp[@]+"${__tc_pp[@]}"})
    fi
    TTREECMP_VERDICT=() TTREECMP_EXTRA=() TTREECMP_FILES=() TTREECMP_FOLDERS=() TTREECMP_DIFF_ITEM=() TTREECMP_DIFF_PATH=() TTREECMP_DIFF_KIND=()
    # (cancelled; or the work did not come to its end)
    if ! tjob.work ttreecmp._mcw || (( __tcw_ph != 8 && ! __tcw_bad )); then return 1; fi
    if (( __tcw_bad )); then return 2; fi
    # (the answers only now: a function that waits for the job may have compared something of its own meanwhile)
    TTREECMP_VERDICT=(${__tcw_rv[@]+"${__tcw_rv[@]}"}) TTREECMP_EXTRA=(${__tcw_re[@]+"${__tcw_re[@]}"})
    TTREECMP_FILES=(${__tcw_rf[@]+"${__tcw_rf[@]}"}) TTREECMP_FOLDERS=(${__tcw_rd[@]+"${__tcw_rd[@]}"})
    TTREECMP_DIFF_ITEM=(${__tcw_ri[@]+"${__tcw_ri[@]}"}) TTREECMP_DIFF_PATH=(${__tcw_rp[@]+"${__tcw_rp[@]}"}) TTREECMP_DIFF_KIND=(${__tcw_rk[@]+"${__tcw_rk[@]}"})
    __tc_rn=$__tcw_n
}

# ttreecmp._entry I P K — rc 0: an entry of a manifest: a plain item number in range, '' or a path in normal form, a kind of one character
ttreecmp._entry() { ttreecmp._plain "$1" 9 && (( $1 < ${#__tcw_ar[@]} )) && { [[ -z $2 ]] || ttreecmp._norm "$2"; } && (( ${#3} == 1 )); }

# ttreecmp._mcw — ttreecmp.compare's work (tjob.work's contract; its state the
# __tcw_* locals of ttreecmp._compare), 256 entries (64 alias checks) a call,
# in phases: 0 what is in the arrays, checked: the items (their path, their flag; the counts begun; P `-`: each placed
# whole), then A's entries (an item number in range, a path in normal form or '', one character of kind, no entry twice: `K/REL`
# into U; a size that is no plain number: `?`), then 1 B's entries, checked the same, into their assoc (an item's own record: its kind
# and size, BT; a folder's entries and bytes, NB BU) and P's paths into
# theirs (each checked: an item number in range, `.` or a relative path in
# normal form — no `.` `..` or empty part, no `/` at an end); one thing that is not so:
# BAD, done; 2 per item: is B's item A's (ttreecmp._alias) or does it hold it (ttreecmp._holds), its group (GK);
# the groups of two or more into GL, as MAX allows (the rest `alike`, AL
# 2); 3 the checks within each group (GX GY the pair); 4 A's entries against
# B's (a non-folder entry is placed when P holds its path, a folder above
# it, or the item: `K/` — kept=N else), those that differ into RI RP RK; 9
# (only when the copy has more) B's entries A lacks into them; 5 the verdicts (RV, RE, the
# count); 6 RF, the files, in A's order; 7 RD, the folders, in its reverse; 8 done. (R…: what ttreecmp._compare
# puts into the TTREECMP_ arrays at the end)
ttreecmp._mcw() {
    [[ ${LC_ALL[@]@a} == *r* ]] || local LC_ALL=C
    local __tc_q=0 __tc_n=0 __tc_i __tc_v __tc_w __tc_e __tc_k __tc_j IFS=' '
    local -a __tc_m=()
    case $__tcw_ph in
        0)
            __tc_j=${#__tcw_ar[@]}
            if (( __tcw_i == 0 )); then tjob.progress 0 "$(( ${#__tcw_bi[@]} + ${#__tcw_pi[@]} + 2 * __tc_j + 4 * ${#__tcw_ai[@]} ))"; fi
            for (( ; __tcw_i < __tc_j && __tc_q < 256; __tcw_i++, __tc_q++ )); do
                for __tc_v in "${__tcw_ax[__tcw_i]}" "${__tcw_bx[__tcw_i]}"; do
                    if ! { [[ -z $__tc_v ]] || [ "$__tc_v" = gone ] || [ "$__tc_v" = unreadable ] || [ "$__tc_v" = error ]; }; then __tcw_bad=1; return 1; fi
                done
                if [[ -z ${__tcw_ar[__tcw_i]} || -z ${__tcw_br[__tcw_i]} ]]; then __tcw_bad=1; return 1; fi
                __tcw_nb[__tcw_i]=0 __tcw_nm[__tcw_i]=0 __tcw_ms[__tcw_i]=0 __tcw_kd[__tcw_i]=0 __tcw_sz[__tcw_i]=0 __tcw_kp[__tcw_i]=0
                __tcw_al[__tcw_i]=0 __tcw_bu[__tcw_i]=0
                if (( __tcw_pa )); then __tcw_cv[$__tcw_i/]=1; fi
            done
            for (( ; __tcw_i >= __tc_j && __tcw_i < __tc_j + ${#__tcw_ai[@]} && __tc_q < 256; __tcw_i++, __tc_q++ )); do
                __tc_k=$(( __tcw_i - __tc_j ))
                __tc_i=${__tcw_ai[__tc_k]} __tc_e=${__tcw_ap[__tc_k]}
                # (the common entry in one test: a call for each costs more than the test. All else, a name with a dot
                # first too: ttreecmp._entry decides)
                __tc_v=${__tcw_ak[__tc_k]}
                if ! { { [[ ${#__tc_i} -le 9 && ( $__tc_i == 0 || $__tc_i == [123456789]* ) && $__tc_i != *[!0123456789]* && ( -z $__tc_e || /$__tc_e/ != *//* && /$__tc_e/ != */.* ) && ${#__tc_v} == 1 ]] && (( __tc_i < ${#__tcw_ar[@]} )); } || ttreecmp._entry "$__tc_i" "$__tc_e" "$__tc_v"; } || [[ -n ${__tcw_u[$__tc_i/$__tc_e]+x} ]]; then __tcw_bad=1; return 1; fi
                __tcw_u[$__tc_i/$__tc_e]=1
                if [[ -z $__tc_e ]]; then __tcw_ow[__tc_i]=1; fi
                __tc_v=${__tcw_az[__tc_k]}
                if ! { [[ $__tc_v == [123456789]* && $__tc_v != *[!0123456789]* && ${#__tc_v} -le 18 ]] || ttreecmp._plain "$__tc_v" 18; }; then __tcw_az[__tc_k]='?'; fi
            done
            tjob.progress "+$__tc_q"
            if (( __tcw_i < __tc_j + ${#__tcw_ai[@]} )); then return 0; fi
            __tcw_ph=1 __tcw_i=0
            return 0 ;;
        1)
            for (( ; __tcw_i < ${#__tcw_bi[@]} && __tc_q < 256; __tcw_i++, __tc_q++ )); do
                __tc_i=${__tcw_bi[__tcw_i]} __tc_e=${__tcw_bp[__tcw_i]} __tc_k=${__tcw_bk[__tcw_i]} __tc_v=${__tcw_bz[__tcw_i]}
                if ! { { [[ ${#__tc_i} -le 9 && ( $__tc_i == 0 || $__tc_i == [123456789]* ) && $__tc_i != *[!0123456789]* && ( -z $__tc_e || /$__tc_e/ != *//* && /$__tc_e/ != */.* ) && ${#__tc_k} == 1 ]] && (( __tc_i < ${#__tcw_ar[@]} )); } || ttreecmp._entry "$__tc_i" "$__tc_e" "$__tc_k"; } || [[ -n ${__tcw_h[$__tc_i/$__tc_e]+x} ]]; then __tcw_bad=1; return 1; fi
                if ! [ "$__tc_k" = f ]; then __tc_v=''; elif ! { [[ $__tc_v == [123456789]* && $__tc_v != *[!0123456789]* && ${#__tc_v} -le 18 ]] || ttreecmp._plain "$__tc_v" 18; }; then __tc_v='?'; fi
                __tcw_h[$__tc_i/$__tc_e]="$__tc_k $__tc_v"
                __tcw_nb[__tc_i]=$(( __tcw_nb[__tc_i] + 1 ))
                if [[ -z $__tc_e ]]; then __tcw_bt[__tc_i]="$__tc_k $__tc_v"
                elif [[ -n $__tc_v && $__tc_v != '?' ]]; then __tcw_bu[__tc_i]=$(( __tcw_bu[__tc_i] + __tc_v )); fi
            done
            for (( ; __tcw_i >= ${#__tcw_bi[@]} && __tcw_i < ${#__tcw_bi[@]} + ${#__tcw_pi[@]} && __tc_q < 256; __tcw_i++, __tc_q++ )); do
                __tc_k=$(( __tcw_i - ${#__tcw_bi[@]} ))
                __tc_i=${__tcw_pi[__tc_k]} __tc_e=${__tcw_pp[__tc_k]}
                if ! ttreecmp._plain "$__tc_i" 9 || (( __tc_i >= ${#__tcw_ar[@]} )); then __tcw_bad=1; return 1; fi
                if [ "$__tc_e" = . ]; then __tc_e=''; elif ! ttreecmp._norm "$__tc_e"; then __tcw_bad=1; return 1; fi
                __tcw_cv[$__tc_i/$__tc_e]=1
            done
            tjob.progress "+$__tc_q"
            if (( __tcw_i < ${#__tcw_bi[@]} + ${#__tcw_pi[@]} )); then return 0; fi
            __tcw_ph=2 __tcw_i=0
            return 0 ;;
        2)
            # (B's item A's; its group: a file's size, a folder's entries and
            # bytes, else its kind; a copy gone has none)
            for (( ; __tcw_i < ${#__tcw_ar[@]} && __tc_q < 64; __tcw_i++, __tc_q++ )); do
                if ttreecmp._alias "${__tcw_br[__tcw_i]}" "${__tcw_ar[__tcw_i]}"; then __tcw_al[__tcw_i]=1; fi
                __tc_v=${__tcw_bt[__tcw_i]-}
                if [[ -z $__tc_v ]]; then continue; fi
                # (the source in its own copy: what the copy has there is the source's. A test a level: they count)
                if [ "${__tc_v%% *}" = d ]; then
                    __tc_q=$(( __tc_q + 7 )) __tc_n=$(( __tc_n + 7 ))
                    if ttreecmp._holds "${__tcw_br[__tcw_i]}" "${__tcw_ar[__tcw_i]}"; then __tcw_al[__tcw_i]=1; fi
                fi
                case ${__tc_v%% *} in
                    f) __tc_v="f ${__tc_v#* }" ;;
                    d) __tc_v="d ${__tcw_nb[__tcw_i]} ${__tcw_bu[__tcw_i]}" ;;
                    *) __tc_v=${__tc_v%% *} ;;
                esac
                __tcw_gk[k$__tc_v]+=" $__tcw_i"
            done
            tjob.progress "+$(( __tc_q - __tc_n ))"
            if (( __tcw_i < ${#__tcw_ar[@]} )); then return 0; fi
            __tc_w=$__tcw_va
            for __tc_v in ${__tcw_gk[@]+"${__tcw_gk[@]}"}; do
                __tc_m=($__tc_v)
                __tc_k=${#__tc_m[@]}
                # (MAX below 0: nobody looks)
                if (( __tc_k < 2 || __tc_w < 0 )); then continue; fi
                if (( __tc_k * (__tc_k - 1) / 2 > __tc_w )); then
                    for __tc_j in "${__tc_m[@]}"; do if (( ! __tcw_al[__tc_j] )); then __tcw_al[__tc_j]=2; fi; done
                    continue
                fi
                __tc_w=$(( __tc_w - __tc_k * (__tc_k - 1) / 2 ))
                __tcw_gl+=("$__tc_v")
            done
            __tcw_ph=3 __tcw_i=0 __tcw_gx=0 __tcw_gy=1
            return 0 ;;
        3)
            # (each pair of a group once: GX < GY its members' places)
            while (( __tcw_i < ${#__tcw_gl[@]} && __tc_q < 64 )); do
                __tc_m=(${__tcw_gl[__tcw_i]})
                while (( __tc_q < 64 )); do
                    if (( __tcw_gy >= ${#__tc_m[@]} )); then
                        __tcw_gx=$(( __tcw_gx + 1 ))
                        __tcw_gy=$(( __tcw_gx + 1 ))
                        if (( __tcw_gy >= ${#__tc_m[@]} )); then break; fi
                    fi
                    __tc_i=${__tc_m[__tcw_gx]} __tc_j=${__tc_m[__tcw_gy]}
                    if ttreecmp._alias "${__tcw_br[__tc_i]}" "${__tcw_br[__tc_j]}" 1; then __tcw_al[__tc_i]=1 __tcw_al[__tc_j]=1; fi
                    __tcw_gy=$(( __tcw_gy + 1 )) __tc_q=$(( __tc_q + 1 ))
                done
                if (( __tcw_gx + 1 >= ${#__tc_m[@]} )); then __tcw_i=$(( __tcw_i + 1 )) __tcw_gx=0 __tcw_gy=1; fi
            done
            tjob.progress "+$__tc_q"
            if (( __tcw_i < ${#__tcw_gl[@]} )); then return 0; fi
            __tcw_ph=4 __tcw_i=0
            return 0 ;;
        4)
            for (( ; __tcw_i < ${#__tcw_ai[@]} && __tc_q < 256; __tcw_i++, __tc_q++ )); do
                __tc_i=${__tcw_ai[__tcw_i]} __tc_e=${__tcw_ap[__tcw_i]} __tc_k=${__tcw_ak[__tcw_i]}
                __tc_v=$__tc_i/$__tc_e
                if [[ -z ${__tcw_h[$__tc_v]+x} ]]; then __tcw_ms[__tc_i]=$(( __tcw_ms[__tc_i] + 1 )) __tcw_ri+=("$__tc_i") __tcw_rp+=("$__tc_e") __tcw_rk+=(m); continue; fi
                __tcw_nm[__tc_i]=$(( __tcw_nm[__tc_i] + 1 )) __tc_w=${__tcw_h[$__tc_v]}
                __tcw_h[$__tc_v]=''
                if ! [ "${__tc_w%% *}" = "$__tc_k" ] || [ "${__tc_k#[-?Uo]}" != "$__tc_k" ]; then
                    __tcw_kd[__tc_i]=$(( __tcw_kd[__tc_i] + 1 )) __tcw_ri+=("$__tc_i") __tcw_rp+=("$__tc_e") __tcw_rk+=(k)
                elif [ "$__tc_k" = f ] && { [ "${__tcw_az[__tcw_i]}" = '?' ] || ! [ "${__tc_w#* }" = "${__tcw_az[__tcw_i]}" ]; }; then
                    __tcw_sz[__tc_i]=$(( __tcw_sz[__tc_i] + 1 )) __tcw_ri+=("$__tc_i") __tcw_rp+=("$__tc_e")
                    if [[ ${__tcw_az[__tcw_i]} == '?' || ${__tc_w#* } == '?' ]]; then __tcw_rk+=(u); else __tcw_rk+=(s); fi
                fi
                if [ "$__tc_k" = d ]; then continue; fi
                while :; do
                    if [[ -n ${__tcw_cv[$__tc_i/$__tc_e]+x} ]]; then break; fi
                    if [[ -z $__tc_e ]]; then __tcw_kp[__tc_i]=$(( __tcw_kp[__tc_i] + 1 )); break; fi
                    if [[ $__tc_e == */* ]]; then __tc_e=${__tc_e%/*}; else __tc_e=''; fi
                done
            done
            tjob.progress "+$__tc_q"
            if (( __tcw_i < ${#__tcw_ai[@]} )); then return 0; fi
            __tcw_ph=5 __tcw_i=0
            for __tc_i in "${!__tcw_nb[@]}"; do if (( __tcw_nb[__tc_i] > __tcw_nm[__tc_i] )); then __tcw_ph=9; fi; done
            return 0 ;;
        9)
            # (the copy's entries the source lacks: those phase 4 did not meet)
            for (( ; __tcw_i < ${#__tcw_bi[@]} && __tc_q < 256; __tcw_i++, __tc_q++ )); do
                __tc_v=${__tcw_bi[__tcw_i]}/${__tcw_bp[__tcw_i]}
                if [[ -n ${__tcw_h[$__tc_v]} ]]; then __tcw_ri+=("${__tcw_bi[__tcw_i]}") __tcw_rp+=("${__tcw_bp[__tcw_i]}") __tcw_rk+=(x); fi
            done
            if (( __tcw_i < ${#__tcw_bi[@]} )); then return 0; fi
            __tcw_ph=5 __tcw_i=0
            return 0 ;;
        5)
            for (( ; __tcw_i < ${#__tcw_ar[@]} && __tc_q < 256; __tcw_i++, __tc_q++ )); do
                __tc_k=$__tcw_i
                __tc_v=${__tcw_ax[__tc_k]}
                if [[ -z $__tc_v && -z ${__tcw_ow[__tc_k]-} ]]; then __tc_v=gone; fi
                if [[ -n ${__tcw_bx[__tc_k]} ]] && { ! [ "${__tcw_bx[__tc_k]}" = gone ] || (( __tcw_nb[__tc_k] )); }; then __tc_v+=" copy-${__tcw_bx[__tc_k]}"; fi
                if (( __tcw_al[__tc_k] == 1 )); then __tc_v+=' alias'; elif (( __tcw_al[__tc_k] )); then __tc_v+=' alike'; fi
                if (( __tcw_ms[__tc_k] )); then __tc_v+=" missing=${__tcw_ms[__tc_k]}"; fi
                if (( __tcw_kd[__tc_k] )); then __tc_v+=" kind=${__tcw_kd[__tc_k]}"; fi
                if (( __tcw_sz[__tc_k] )); then __tc_v+=" size=${__tcw_sz[__tc_k]}"; fi
                if (( __tcw_kp[__tc_k] )); then __tc_v+=" kept=${__tcw_kp[__tc_k]}"; fi
                __tcw_re[__tc_k]=$(( __tcw_nb[__tc_k] - __tcw_nm[__tc_k] ))
                __tcw_rv[__tc_k]=${__tc_v# }
                if [[ -z ${__tcw_rv[__tc_k]} ]]; then __tcw_n=$(( __tcw_n + 1 )); fi
            done
            if (( __tcw_i < ${#__tcw_ar[@]} )); then return 0; fi
            __tcw_ph=6 __tcw_i=0
            return 0 ;;
        6)
            # (the complete items' entries: the files in A's order, the folders in its reverse)
            for (( ; __tcw_i < ${#__tcw_ai[@]} && __tc_q < 256; __tcw_i++, __tc_q++ )); do
                __tc_i=${__tcw_ai[__tcw_i]}
                if [[ -n ${__tcw_rv[__tc_i]} ]] || [ "${__tcw_ak[__tcw_i]}" = d ]; then continue; fi
                __tcw_rf+=("${__tcw_ar[__tc_i]}${__tcw_ap[__tcw_i]:+/${__tcw_ap[__tcw_i]}}")
            done
            tjob.progress "+$__tc_q"
            if (( __tcw_i < ${#__tcw_ai[@]} )); then return 0; fi
            __tcw_ph=7 __tcw_i=$(( ${#__tcw_ai[@]} - 1 ))
            return 0 ;;
        7)
            for (( ; __tcw_i >= 0 && __tc_q < 256; __tcw_i--, __tc_q++ )); do
                __tc_i=${__tcw_ai[__tcw_i]}
                if [[ -n ${__tcw_rv[__tc_i]} ]] || ! [ "${__tcw_ak[__tcw_i]}" = d ]; then continue; fi
                __tcw_rd+=("${__tcw_ar[__tc_i]}${__tcw_ap[__tcw_i]:+/${__tcw_ap[__tcw_i]}}")
            done
            tjob.progress "+$__tc_q"
            if (( __tcw_i >= 0 )); then return 0; fi
            __tcw_ph=8
            return 1 ;;
    esac
    return 1
}

# ttreecmp.why K — RESULT = the last compare's TTREECMP_VERDICT[K] in words, '; ' between
# them ('' complete). rc 2: K is no item of the last compare (one that failed has none)
ttreecmp.why() {
    RESULT=''
    if [[ ${IFS[@]@a} == *r* ]]; then return 2; fi
    local __tc_w __tc_n __tc_s='' IFS=' '
    if (( $# != 1 )) || ! ttreecmp._plain "$1" 9 || (( $1 >= ${#TTREECMP_VERDICT[@]} )); then return 2; fi
    for __tc_w in ${TTREECMP_VERDICT[$1]}; do
        __tc_n=${__tc_w#*=}
        case ${__tc_w%%=*} in
            gone) __tc_s+='; it is no longer there' ;;
            unreadable) __tc_s+='; a folder in it cannot be read' ;;
            error) __tc_s+='; it could not be read whole' ;;
            copy-*) __tc_s+='; its copy could not be read whole' ;;
            alias) __tc_s+='; its copy is the same file as another' ;;
            alike) __tc_s+='; too many copies alike to check' ;;
            missing) __tc_s+="; $__tc_n missing in the copy" ;;
            kind) __tc_s+="; $__tc_n of another kind in the copy" ;;
            size) __tc_s+="; $__tc_n of another size in the copy" ;;
            kept) __tc_s+="; $__tc_n in the copy not put there by this job" ;;
        esac
    done
    RESULT=${__tc_s#; }
}
