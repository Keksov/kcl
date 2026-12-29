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
# The code was moved out of kfm as it was (FM-N24, stage N7a); its contract is being made:
# answers in REPLY for now (RESULT is kept), nothing is printed. Locals `__tc_*` and, what a
# work function reads of its caller's, `__tcw_*`: an array a caller gives by name has a name
# that does not begin with `__tc` (else rc 2: ttreecmp._mname). Globals `__TC_*` (private)
# and `TTREECMP_*` (read by the caller, written here only). set -eu clean.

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
# The manifest (§6.6, S3): per entry under a list of absolute items, its
# item, its path relative to the item ('' the item itself), its kind (find's
# %y letter as it is: f d l p s b c D …; '-' gone between the walk and its
# test) and, for a regular file, its size. Built as batches of the job, so
# the box shows it (`Verifying…`) and cancel works: the manifest batches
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
# record is `gone`; every other item of a find batch that failed (its status
# not 0, or its output cut) is `error` (conservative: the source is kept).
# No tool message is parsed for a decision.
#
# The compare (§6.6, S3): a source manifest A, the manifest B of its copy and
# P, what this job PLACED there: item k of A against item k of B by relative
# path (kind; size for a file). TTREECMP_VERDICT[k] '' complete, else its reasons — A's
# flag (gone, unreadable, error), B's as copy-unreadable / copy-error, alias
# (B's item is A's, or another of B's: the same file — `-ef`; a link: the
# same folder and name, or for two of B's any name and their targets alike;
# no locale: B's items grouped by what one file has once — kind, size, a
# folder's entries and bytes — and `-ef` within each group), alike (a group
# too big to check: MAX), missing=N (entries not in the
# copy), kind=N, size=N, kept=N (non-folder entries of A whose copy this job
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
# reverse of find's preorder: each after everything inside it) for `rmdir`,
# which fails on anything left. An item with any reason keeps its whole
# source: none of its entries is listed (S3). Run as a work batch of the open
# job (the box, cancel: TTREECMP_VERDICT TTREECMP_FILES TTREECMP_FOLDERS emptied), else here.
#
# The API (each returns, none exits):
#   ttreecmp.read ITEMS M  the manifest of the absolute paths in the
#                array ITEMS (by name) into the arrays M_r (the items), M_x
#                (per item: '', gone, unreadable, error), M_i M_p M_k M_z
#                (per entry: item, relative path, kind, size); M emptied
#                first (a refusal, a cancel: M stays empty). An open job,
#                no batch waiting, a staging folder (S4); run at once. rc 0
#                (REPLY the entries); 1 cancelled (the staging folder gone);
#                2 a bad ITEMS or M name (an identifier, not __tc…) or a bad
#                item (not absolute, ending in `/`, twice, one inside
#                another; nothing run); 3 no open job, batches waiting, no
#                staging folder, or no file could be made in it
#   ttreecmp.compare [-a MAX] A B P  the compare (above) into the TTREECMP_… arrays; REPLY the
#                complete items. P the arrays P_i P_p: per entry the item
#                index and the relative path (`.` the whole item; normal
#                form: no empty, `.` or `..` part, no `/` at an end) the job
#                placed (empty arrays: nothing); `-` in P's place: all that is
#                in B. MAX how many pairs of B's items may be checked for being one
#                file (20000; below 0: no look at all). rc 1 cancelled (the
#                arrays empty); 2 no P, a bad name or MAX, A and
#                B without the same number of items, or a bad P (P_i and
#                P_p of other lengths or sparse, an item number out of
#                range, a path not in normal form)
#   ttreecmp.why K              REPLY = TTREECMP_VERDICT[K] in words ("2 missing in the
#                copy; 1 of another size in the copy"). rc 1: K is no number
#   ttreecmp.findPrints    rc 0: a find here writes NUL-ended names by -printf (below)

# ttreecmp._probe — the manifest's tools, probed once a session (__TC_JPV, then __TC_JSF
# where __TC_JPV is not 1; '' until then), before the run, never in a poll: each by
# the very call a batch makes, on a file of the job's own (tjob.sink: F,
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
        if find -P "$__tc_f" -printf '%y%s %p\0' </dev/null 1<> "${__tc_o[1]}" 2>/dev/null \
            && { IFS= read -r -d '' __tc_v && ! IFS= read -r -d '' __tc_w; } < "${__tc_o[1]}" \
            && [[ $__tc_v == "f4 $__tc_f" && -z $__tc_w ]]; then __TC_JPV=1; fi
    fi
    if ! [ "$__TC_JPV" = 1 ] && [[ -z $__TC_JSF ]]; then
        __TC_JSF=0
        for __tc_j in 1 2; do
            __tc_a=(-c %s) __tc_v='' __tc_w=''
            if (( __tc_j == 2 )); then __tc_a=(-f %z); fi
            if stat "${__tc_a[@]}" -- "$__tc_f" </dev/null 1<> "${__tc_o[__tc_j + 1]}" 2>/dev/null \
                && { IFS= read -r __tc_v && ! IFS= read -r -d '' __tc_w; } < "${__tc_o[__tc_j + 1]}" \
                && [[ $__tc_v == 4 && -z $__tc_w ]]; then __TC_JSF=$__tc_j; break; fi
        done
    fi
    return 0
}

# ttreecmp._mname M — rc 0: M can name a manifest or a list (an identifier; not
# __tc…, which this unit's namerefs and work state would meet as their own)
ttreecmp._mname() {
    [[ $1 =~ ^[ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz_][ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789_]*$ ]] && ! [ "${1:0:4}" = __tc ]
}

# ttreecmp.findPrints — rc 0: a find of this session writes NUL-ended names by -printf (__TC_JPV 1:
# ttreecmp._probe, which has to run first where __TC_JPV is '': an open job with a staging folder)
ttreecmp.findPrints() {
    if [[ -z $__TC_JPV ]]; then ttreecmp._probe || return 1; fi
    [ "$__TC_JPV" = 1 ]
}

# ttreecmp.read ITEMS M — see above. The work after find (the records,
# the kinds, the sizes, the folders' -r -x, the failed batches) is
# ttreecmp._mfw's, in work batches; its state is the __tcw_* locals here (the
# result copied into M's arrays at the end, from this frame). (An assoc's
# value is copied out before any arithmetic: a key is a path, and `(( a[$k]
# ))` would expand it again)
ttreecmp.read() {
    [[ ${LC_ALL[@]@a} == *r* ]] || local LC_ALL=C
    local __tc_m=${2-} __tc_k __tc_j __tc_p RESULT=''
    local -a __tc_x=() __tc_a=(-print0)
    local __tcw_ph=1 __tcw_j=0 __tcw_i=0 __tcw_c=-1 __tcw_ld=0 __tcw_fd='' __tcw_hd='' __tcw_hv=0 __tc_r=0
    local -a __tcw_r=() __tcw_x=() __tcw_ei=() __tcw_ep=() __tcw_ek=() __tcw_ez=() __tcw_pp=() __tcw_pi=() \
        __tcw_fb=() __tcw_fn=() __tcw_sk=() __tcw_tr=() __tcw_rs=() __tcw_fp=() __tcw_fj=() __tcw_bs=() __tcw_bn=() __tcw_ss=()
    local -A __tcw_pos=()
    # (M emptied first: a refusal or a cancel never leaves an older manifest)
    if ! ttreecmp._mname "$__tc_m"; then return 2; fi
    local -n __tc_mr=${__tc_m}_r __tc_mx=${__tc_m}_x __tc_mi=${__tc_m}_i __tc_mp=${__tc_m}_p __tc_mk=${__tc_m}_k __tc_mz=${__tc_m}_z
    __tc_mr=() __tc_mx=() __tc_mi=() __tc_mp=() __tc_mk=() __tc_mz=() REPLY=0
    if ! tjob.isReady; then return 3; fi
    tjob.get stage
    if [[ -z $RESULT ]]; then return 3; fi
    if ! ttreecmp._mname "${1-}"; then return 2; fi
    local -n __tc_ci=$1
    for (( __tc_k = 0; __tc_k < ${#__tc_ci[@]}; __tc_k++ )); do
        __tc_p=${__tc_ci[__tc_k]-}
        if ! [[ $__tc_p == /?* || ( ( $OSTYPE == cygwin* || $OSTYPE == msys* ) && $__tc_p == [ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz]:/?* ) ]] \
            || [[ $__tc_p == */ || -n ${__tcw_pos[$__tc_p]+x} ]]; then return 2; fi
        __tcw_pos[$__tc_p]=$__tc_k
    done
    for __tc_p in ${__tc_ci[@]+"${__tc_ci[@]}"}; do
        while [[ $__tc_p == */* ]]; do
            __tc_p=${__tc_p%/*}
            if [[ -n $__tc_p && -n ${__tcw_pos[$__tc_p]+x} ]]; then return 2; fi
        done
    done
    __tcw_r=(${__tc_ci[@]+"${__tc_ci[@]}"})
    for (( __tc_k = 0; __tc_k < ${#__tcw_r[@]}; __tc_k++ )); do
        __tcw_x[__tc_k]=gone
        if [[ -e ${__tcw_r[__tc_k]} || -L ${__tcw_r[__tc_k]} ]]; then __tcw_pp+=("${__tcw_r[__tc_k]}") __tcw_pi+=("$__tc_k"); fi
    done
    if (( ${#__tcw_pp[@]} )); then
        # (the tools probed once a session: here, never in a poll)
        if [[ -z $__TC_JPV ]] || { ! [ "$__TC_JPV" = 1 ] && [[ -z $__TC_JSF ]]; }; then ttreecmp._probe || return 3; fi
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
            tjob.add -i -w "$(( __tcw_fb[__tc_j + 1] - __tcw_fb[__tc_j] ))" -o "${__tcw_sk[__tc_j]}" -- "${__tc_x[@]}" "${__tcw_sk[__tc_j]}" "${__tc_a[@]}" || { REPLY=0; return 3; }
            __tcw_fn+=("$RESULT")
        done
        tjob.workAdd ttreecmp._mfw || { REPLY=0; return 3; }
        # (the file a cancel left open closed here; a -s job never stops on a
        # manifest's batch, only on a tool's)
        tjob.run || __tc_r=$?
        if [[ -n $__tcw_fd ]]; then exec {__tcw_fd}<&-; fi
        if (( __tc_r )); then return 1; fi
        # (the work not done to its end — a batch of its own refused —: nothing is known)
        if (( __tcw_ph != 5 )); then REPLY=0; return 3; fi
        # (a find whose status bash lost, 254: all of it once more, not an `error` of its items)
        for (( __tc_j = 0; __tc_j + 1 < ${#__tcw_fb[@]}; __tc_j++ )); do
            if [ "${TJOB_STATUS[__tcw_fn[__tc_j]]-}" = 254 ] && [[ -z ${__tc_again-} ]]; then local __tc_again=1; ttreecmp.read "$1" "$2"; return; fi
        done
    fi
    __tc_mr=(${__tcw_r[@]+"${__tcw_r[@]}"}) __tc_mx=(${__tcw_x[@]+"${__tcw_x[@]}"})
    __tc_mi=(${__tcw_ei[@]+"${__tcw_ei[@]}"}) __tc_mp=(${__tcw_ep[@]+"${__tcw_ep[@]}"})
    __tc_mk=(${__tcw_ek[@]+"${__tcw_ek[@]}"}) __tc_mz=(${__tcw_ez[@]+"${__tcw_ez[@]}"})
    REPLY=${#__tcw_ei[@]}
}

# ttreecmp._mfw — ttreecmp.read's work (tjob.work's contract; its state the
# __tcw_* locals of ttreecmp.read), 64 records or 128 entries a call (some
# 20 ms on a Windows runtime: a UI poll's budget), in
# phases (__tcw_ph): 1 the find batches' files, read a part a call (`mapfile
# -n` from the file kept open between calls; ttreecmp.read closes one a cancel
# left open; the progress the items reached; an item's first record is its
# own path; anything else is skipped); 2 (-print0)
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
            __tcw_rs=()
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
                    if [[ $__tc_v != *' '* ]]; then continue; fi
                    __tc_z=${__tc_v%%' '*} __tc_p=${__tc_v#*' '}
                    __tc_k=${__tc_z:0:1} __tc_z=${__tc_z:1}
                    if [[ -z $__tc_k || $__tc_z == *[!0123456789]* ]]; then continue; fi
                    if ! [ "$__tc_k" = f ]; then __tc_z=''; fi
                fi
                if [[ -z $__tc_p ]]; then continue; fi
                __tc_t=${__tcw_pos[$__tc_p]--1}
                if (( __tc_t > __tcw_c )); then __tcw_c=$__tc_t __tc_e='' __tcw_x[__tc_t]='' __tc_n=$(( __tc_n + 1 ))
                elif (( __tcw_c >= 0 )) && [[ $__tc_p == "${__tcw_r[__tcw_c]}"/?* ]]; then __tc_e=${__tc_p:${#__tcw_r[__tcw_c]}+1}
                else continue; fi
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
                mapfile -t __tc_rs < "${__tcw_ss[__tcw_j]}" 2>/dev/null || :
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
            # (a find batch that failed or was cut: each of its items with no reason yet `error`)
            for (( __tc_j = 0; __tc_j + 1 < ${#__tcw_fb[@]}; __tc_j++ )); do
                if [ "${TJOB_STATUS[__tcw_fn[__tc_j]]-}" = 0 ] && [[ -z ${__tcw_tr[__tc_j]-} ]]; then continue; fi
                for (( __tc_k = __tcw_fb[__tc_j]; __tc_k < __tcw_fb[__tc_j + 1]; __tc_k++ )); do
                    if [[ -z ${__tcw_x[__tcw_pi[__tc_k]]} ]]; then __tcw_x[__tcw_pi[__tc_k]]=error; fi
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
# two links in one folder whose names a file system folds into one
ttreecmp._alias() {
    local __tc_a=${1%/*} __tc_b=${2%/*}
    if [[ -L $1 || -L $2 ]]; then
        if [ "${3-}" = 1 ]; then
            [[ -e $1 && -e $2 && $1 -ef $2 ]] || [[ ! -e $1 && ! -e $2 ]] || return 1
        elif ! [ "${1##*/}" = "${2##*/}" ]; then return 1; fi
        [[ ${__tc_a:-/} -ef ${__tc_b:-/} ]]
    else [[ -e $1 && -e $2 && $1 -ef $2 ]]; fi
}

# ttreecmp.compare [-a MAX] A B P — see above. A, B and P are checked (P: as many
# P_i as P_p, neither sparse; else rc 2) and copied into the __tcw_* locals
# here (ttreecmp._mcw's state, P's paths checked there: one bad, rc 2); then
# the work: B's entries in one assoc keyed `K/REL` (never empty, never `@`
# or `*`), P's paths in another (`.` stored as ''); per item k its counts:
# B's entries, those A has too, A's missing from B, of another kind, of
# another size, not placed. A size that is not plain digits (`?`) never
# matches; nor does the kind `-`. The aliases need no locale: B's items are
# grouped by what one file has once — its kind, a file's size, a folder's
# entry count and bytes (two names of one folder walked alike) — and
# compared pairwise (`-ef`, ttreecmp._alias 1) within each group: at most MAX
# checks (20000) in all; a group past what is left is not checked, its items
# `alike` (fail-safe). MAX below 0: nobody looks, no item is `alike`
ttreecmp.compare() {
    [[ ${LC_ALL[@]@a} == *r* ]] || local LC_ALL=C
    local __tc_k __tc_n
    local -a __tcw_ar=() __tcw_ax=() __tcw_ai=() __tcw_ap=() __tcw_ak=() __tcw_az=() __tcw_br=() __tcw_bx=() \
        __tcw_bi=() __tcw_bp=() __tcw_bk=() __tcw_bz=() __tcw_pi=() __tcw_pp=() __tcw_bt=() __tcw_bu=() \
        __tcw_nb=() __tcw_nm=() __tcw_ms=() __tcw_kd=() __tcw_sz=() __tcw_kp=() __tcw_al=() __tcw_gl=() __tcw_gm=()
    local -A __tcw_h=() __tcw_cv=() __tcw_gk=()
    local __tcw_ph=1 __tcw_i=0 __tcw_n=0 __tcw_bad=0 __tcw_gx=0 __tcw_gy=1 __tcw_va=20000
    TTREECMP_VERDICT=() TTREECMP_EXTRA=() TTREECMP_FILES=() TTREECMP_FOLDERS=() TTREECMP_DIFF_ITEM=() TTREECMP_DIFF_PATH=() TTREECMP_DIFF_KIND=() REPLY=0
    if [ "${1-}" = -a ]; then
        if ! [[ ${2-} =~ ^-?(0|[123456789][0123456789]{0,17})$ ]]; then return 2; fi
        __tcw_va=$2; shift 2
    fi
    if (( $# != 3 )) || ! ttreecmp._mname "$1" || ! ttreecmp._mname "$2" || { ! [ "$3" = - ] && ! ttreecmp._mname "$3"; }; then return 2; fi
    local -n __tc_ar=${1}_r __tc_ax=${1}_x __tc_ai=${1}_i __tc_ap=${1}_p __tc_ak=${1}_k __tc_az=${1}_z \
        __tc_br=${2}_r __tc_bx=${2}_x __tc_bi=${2}_i __tc_bp=${2}_p __tc_bk=${2}_k __tc_bz=${2}_z
    if (( ${#__tc_ar[@]} != ${#__tc_br[@]} || ${#__tc_ax[@]} != ${#__tc_ar[@]} || ${#__tc_bx[@]} != ${#__tc_br[@]} )); then return 2; fi
    __tcw_ar=(${__tc_ar[@]+"${__tc_ar[@]}"}) __tcw_ax=(${__tc_ax[@]+"${__tc_ax[@]}"}) __tcw_ai=(${__tc_ai[@]+"${__tc_ai[@]}"})
    __tcw_ap=(${__tc_ap[@]+"${__tc_ap[@]}"}) __tcw_ak=(${__tc_ak[@]+"${__tc_ak[@]}"}) __tcw_az=(${__tc_az[@]+"${__tc_az[@]}"})
    __tcw_br=(${__tc_br[@]+"${__tc_br[@]}"}) __tcw_bx=(${__tc_bx[@]+"${__tc_bx[@]}"}) __tcw_bi=(${__tc_bi[@]+"${__tc_bi[@]}"})
    __tcw_bp=(${__tc_bp[@]+"${__tc_bp[@]}"}) __tcw_bk=(${__tc_bk[@]+"${__tc_bk[@]}"}) __tcw_bz=(${__tc_bz[@]+"${__tc_bz[@]}"})
    if [ "$3" = - ]; then
        # (all of B: every item placed whole)
        for (( __tc_k = 0; __tc_k < ${#__tcw_br[@]}; __tc_k++ )); do __tcw_pi+=("$__tc_k") __tcw_pp+=(.); done
    else
        local -n __tc_pi=${3}_i __tc_pp=${3}_p
        # (as many item numbers as paths, neither array sparse: one a P never
        # half read)
        __tc_n=${#__tc_pi[@]}
        if (( __tc_n != ${#__tc_pp[@]} )); then return 2; fi
        if (( __tc_n )); then
            local -a __tc_x=() __tc_y=()
            __tc_x=("${!__tc_pi[@]}") __tc_y=("${!__tc_pp[@]}")
            if (( __tc_x[__tc_n - 1] != __tc_n - 1 || __tc_y[__tc_n - 1] != __tc_n - 1 )); then return 2; fi
        fi
        __tcw_pi=(${__tc_pi[@]+"${__tc_pi[@]}"}) __tcw_pp=(${__tc_pp[@]+"${__tc_pp[@]}"})
    fi
    for (( __tc_k = 0; __tc_k < ${#__tcw_ar[@]}; __tc_k++ )); do
        __tcw_nb[__tc_k]=0 __tcw_nm[__tc_k]=0 __tcw_ms[__tc_k]=0 __tcw_kd[__tc_k]=0 __tcw_sz[__tc_k]=0 __tcw_kp[__tc_k]=0
        __tcw_al[__tc_k]=0 __tcw_bu[__tc_k]=0
    done
    if ! tjob.work ttreecmp._mcw; then TTREECMP_VERDICT=() TTREECMP_EXTRA=() TTREECMP_FILES=() TTREECMP_FOLDERS=() TTREECMP_DIFF_ITEM=() TTREECMP_DIFF_PATH=() TTREECMP_DIFF_KIND=() REPLY=0; return 1; fi
    if (( __tcw_bad )); then TTREECMP_VERDICT=() TTREECMP_EXTRA=() TTREECMP_FILES=() TTREECMP_FOLDERS=() TTREECMP_DIFF_ITEM=() TTREECMP_DIFF_PATH=() TTREECMP_DIFF_KIND=() REPLY=0; return 2; fi
    REPLY=$__tcw_n
}

# ttreecmp._mcw — ttreecmp.compare's work (tjob.work's contract; its state the
# __tcw_* locals of ttreecmp.compare), 256 entries (64 alias checks) a call,
# in phases: 1 B's entries into their assoc (an item's own record: its kind
# and size, BT; a folder's entries and bytes, NB BU) and P's paths into
# theirs (each checked: an item number in range, `.` or a relative path in
# normal form — no `.` `..` or empty part, no `/` at an end; one that is not:
# BAD, done); 2 per item: is B's item A's (ttreecmp._alias), its group (GK);
# the groups of two or more into GL, as MAX allows (the rest `alike`, AL
# 2); 3 the checks within each group (GX GY the pair); 4 A's entries against
# B's (a non-folder entry is placed when P holds its path, a folder above
# it, or the item: `K/` — kept=N else), those that differ into TTREECMP_DIFF_ITEM TTREECMP_DIFF_PATH TTREECMP_DIFF_KIND; 9
# (only when the copy has more) B's entries A lacks into them; 5 the verdicts (TTREECMP_VERDICT, TTREECMP_EXTRA, REPLY's
# count); 6 TTREECMP_FILES in find's order; 7 TTREECMP_FOLDERS in its reverse; done
ttreecmp._mcw() {
    [[ ${LC_ALL[@]@a} == *r* ]] || local LC_ALL=C
    local __tc_q=0 __tc_i __tc_v __tc_w __tc_e __tc_k __tc_j IFS=' '
    local -a __tc_m=()
    case $__tcw_ph in
        1)
            if (( __tcw_i == 0 )); then tjob.progress 0 "$(( ${#__tcw_bi[@]} + ${#__tcw_pi[@]} + ${#__tcw_ar[@]} + 3 * ${#__tcw_ai[@]} ))"; fi
            for (( ; __tcw_i < ${#__tcw_bi[@]} && __tc_q < 256; __tcw_i++, __tc_q++ )); do
                __tc_i=${__tcw_bi[__tcw_i]} __tc_v=${__tcw_bz[__tcw_i]}
                __tcw_h[$__tc_i/${__tcw_bp[__tcw_i]}]="${__tcw_bk[__tcw_i]} $__tc_v"
                __tcw_nb[__tc_i]=$(( __tcw_nb[__tc_i] + 1 ))
                if [[ -z ${__tcw_bp[__tcw_i]} ]]; then __tcw_bt[__tc_i]="${__tcw_bk[__tcw_i]} $__tc_v"
                elif [[ -n $__tc_v && $__tc_v != *[!0123456789]* ]]; then __tcw_bu[__tc_i]=$(( __tcw_bu[__tc_i] + 10#$__tc_v )); fi
            done
            for (( ; __tcw_i >= ${#__tcw_bi[@]} && __tcw_i < ${#__tcw_bi[@]} + ${#__tcw_pi[@]} && __tc_q < 256; __tcw_i++, __tc_q++ )); do
                __tc_k=$(( __tcw_i - ${#__tcw_bi[@]} ))
                __tc_i=${__tcw_pi[__tc_k]} __tc_e=${__tcw_pp[__tc_k]}
                if ! [[ $__tc_i =~ ^(0|[123456789][0123456789]*)$ ]] || (( ${#__tc_i} > 9 || __tc_i >= ${#__tcw_ar[@]} )); then __tcw_bad=1; return 1; fi
                if [ "$__tc_e" = . ]; then __tc_e=''
                elif [[ -z $__tc_e || $__tc_e == /* || $__tc_e == */ || $__tc_e == *//* || /$__tc_e/ == */./* || /$__tc_e/ == */../* ]]; then __tcw_bad=1; return 1; fi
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
                case ${__tc_v%% *} in
                    f) __tc_v="f ${__tc_v#* }" ;;
                    d) __tc_v="d ${__tcw_nb[__tcw_i]} ${__tcw_bu[__tcw_i]}" ;;
                    *) __tc_v=${__tc_v%% *} ;;
                esac
                __tcw_gk[k$__tc_v]+=" $__tcw_i"
            done
            tjob.progress "+$__tc_q"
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
                if [[ -z ${__tcw_h[$__tc_v]+x} ]]; then __tcw_ms[__tc_i]=$(( __tcw_ms[__tc_i] + 1 )) TTREECMP_DIFF_ITEM+=("$__tc_i") TTREECMP_DIFF_PATH+=("$__tc_e") TTREECMP_DIFF_KIND+=(m); continue; fi
                __tcw_nm[__tc_i]=$(( __tcw_nm[__tc_i] + 1 )) __tc_w=${__tcw_h[$__tc_v]}
                __tcw_h[$__tc_v]=''
                if ! [ "${__tc_w%% *}" = "$__tc_k" ] || [ "$__tc_k" = - ]; then
                    __tcw_kd[__tc_i]=$(( __tcw_kd[__tc_i] + 1 )) TTREECMP_DIFF_ITEM+=("$__tc_i") TTREECMP_DIFF_PATH+=("$__tc_e") TTREECMP_DIFF_KIND+=(k)
                elif [ "$__tc_k" = f ] && { [[ -z ${__tcw_az[__tcw_i]} || ${__tcw_az[__tcw_i]} == *[!0123456789]* ]] || ! [ "${__tc_w#* }" = "${__tcw_az[__tcw_i]}" ]; }; then
                    __tcw_sz[__tc_i]=$(( __tcw_sz[__tc_i] + 1 )) TTREECMP_DIFF_ITEM+=("$__tc_i") TTREECMP_DIFF_PATH+=("$__tc_e")
                    if [[ ${__tcw_az[__tcw_i]} == '?' || ${__tc_w#* } == '?' ]]; then TTREECMP_DIFF_KIND+=(u); else TTREECMP_DIFF_KIND+=(s); fi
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
                if [[ -n ${__tcw_h[$__tc_v]} ]]; then TTREECMP_DIFF_ITEM+=("${__tcw_bi[__tcw_i]}") TTREECMP_DIFF_PATH+=("${__tcw_bp[__tcw_i]}") TTREECMP_DIFF_KIND+=(x); fi
            done
            if (( __tcw_i < ${#__tcw_bi[@]} )); then return 0; fi
            __tcw_ph=5 __tcw_i=0
            return 0 ;;
        5)
            for (( __tc_k = 0; __tc_k < ${#__tcw_ar[@]}; __tc_k++ )); do
                __tc_v=${__tcw_ax[__tc_k]}
                if [[ -n ${__tcw_bx[__tc_k]} ]] && ! [ "${__tcw_bx[__tc_k]}" = gone ]; then __tc_v+=" copy-${__tcw_bx[__tc_k]}"; fi
                if (( __tcw_al[__tc_k] == 1 )); then __tc_v+=' alias'; elif (( __tcw_al[__tc_k] )); then __tc_v+=' alike'; fi
                if (( __tcw_ms[__tc_k] )); then __tc_v+=" missing=${__tcw_ms[__tc_k]}"; fi
                if (( __tcw_kd[__tc_k] )); then __tc_v+=" kind=${__tcw_kd[__tc_k]}"; fi
                if (( __tcw_sz[__tc_k] )); then __tc_v+=" size=${__tcw_sz[__tc_k]}"; fi
                if (( __tcw_kp[__tc_k] )); then __tc_v+=" kept=${__tcw_kp[__tc_k]}"; fi
                TTREECMP_EXTRA[__tc_k]=$(( __tcw_nb[__tc_k] - __tcw_nm[__tc_k] ))
                TTREECMP_VERDICT[__tc_k]=${__tc_v# }
                if [[ -z ${TTREECMP_VERDICT[__tc_k]} ]]; then __tcw_n=$(( __tcw_n + 1 )); fi
            done
            __tcw_ph=6 __tcw_i=0
            return 0 ;;
        6)
            # (the complete items' entries: the files in find's order, the folders in its reverse)
            for (( ; __tcw_i < ${#__tcw_ai[@]} && __tc_q < 256; __tcw_i++, __tc_q++ )); do
                __tc_i=${__tcw_ai[__tcw_i]}
                if [[ -n ${TTREECMP_VERDICT[__tc_i]} ]] || [ "${__tcw_ak[__tcw_i]}" = d ]; then continue; fi
                TTREECMP_FILES+=("${__tcw_ar[__tc_i]}${__tcw_ap[__tcw_i]:+/${__tcw_ap[__tcw_i]}}")
            done
            tjob.progress "+$__tc_q"
            if (( __tcw_i < ${#__tcw_ai[@]} )); then return 0; fi
            __tcw_ph=7 __tcw_i=$(( ${#__tcw_ai[@]} - 1 ))
            return 0 ;;
        7)
            for (( ; __tcw_i >= 0 && __tc_q < 256; __tcw_i--, __tc_q++ )); do
                __tc_i=${__tcw_ai[__tcw_i]}
                if [[ -n ${TTREECMP_VERDICT[__tc_i]} ]] || ! [ "${__tcw_ak[__tcw_i]}" = d ]; then continue; fi
                TTREECMP_FOLDERS+=("${__tcw_ar[__tc_i]}${__tcw_ap[__tcw_i]:+/${__tcw_ap[__tcw_i]}}")
            done
            tjob.progress "+$__tc_q"
            if (( __tcw_i >= 0 )); then return 0; fi
            __tcw_ph=8
            return 1 ;;
    esac
    return 1
}

# ttreecmp.why K — REPLY = the last compare's TTREECMP_VERDICT[K] in words, '; ' between
# them ('' complete). rc 1: K is not an item number
ttreecmp.why() {
    local __tc_w __tc_n __tc_s='' IFS=' '
    REPLY=''
    if [[ -z ${1-} || $1 == *[!0123456789]* ]]; then return 1; fi
    for __tc_w in ${TTREECMP_VERDICT[10#$1]-}; do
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
    REPLY=${__tc_s#; }
}
