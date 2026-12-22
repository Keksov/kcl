#!/usr/bin/env bash
# 024_Copy.sh - copy on the job runner (stage 18; PLAN §6.2 S1-S6 S8, §6.3,
# §6.5 row 1, §6.6, §6.8, Q16-b), with the unit loaded in this shell
# (mutants.sh reaches every assertion). Every fixture is under the test's
# temp folder: the sources in J/s, the target J/t, KFM_JAIL = J (fmt_jail)
# but where a test says so, the canary tree outside the jail checked last,
# the current folder a scratch one. After every copy: no `.kfm-*` folder in
# the target (or where it went), the job closed, the sources as they were. A fake
# cp (FB/cp, first on PATH only where a test puts it; its argv into FB/cp.log)
# runs the real one and then: cuts every `trunc*` file it wrote to half and
# fails (a full disk), fails with nothing missing, makes no link (as
# nativestrict), puts an entry in the target, a file only in the copy; or
# renames the target folder first. A fake mv puts an entry in the target right
# before the real one. Another cp and mv stop after an item, for the cancels.
#   * fv.fm.copyItems called directly: files, a deep tree, several batches
#     (their argv: `cp -R -P -p [-v] -- /SRC… ./.kfm-job-…/`, no source with
#     a trailing `/`); every odd name of the testlib; a folder lands as
#     T/s/…; a link stays a link (its target, dangling too where the runtime
#     can), a link to a folder outside is copied, not followed; a FIFO; mode
#     and mtime of a file, a folder, a 0555 folder; -v dropped above CVM on
#     the Windows runtimes only; a new name, in the same folder too;
#   * refused before anything runs: relative, trailing `/`, `.` `..`, gone,
#     the folder itself, into itself, by a link too, onto itself, outside the
#     jail, the jail, a target outside the jail, a bad KFM_JAIL, a target
#     that is no folder; what exists in the target (a file, a folder, a
#     dangling link: untouched); two items of one name, and of one name after
#     folding where the target folds; a bad call: rc 2;
#   * what came out: a truncated file not placed, the whole ones of its batch
#     placed; a folder without its truncated file, listed, its mtime kept; an
#     unreadable inner file; a status with nothing missing told (CPN); a copy
#     that cannot be compared not placed; a file only in the copy removed;
#   * the links' second pass: a link cp could not make, inside a folder, in a
#     0555 folder, to another link, a target that ends in a LF; one that
#     cannot be made listed with its target; no pass when no batch failed;
#   * the finish: an entry that appeared in the target during the copy, and
#     right before the mv, stays and the item is listed; a 0555 folder's mode
#     after a finish cancelled halfway;
#   * the target renamed and replaced: before the copy's first batch,
#     between batches, before the finish: nothing in the new folder, no
#     staging folder left in the old one; a link swapped to elsewhere;
#   * cancel in the scan, in cp, in the finish; Retry: runs what failed,
#     never a refused one nor a folder placed incomplete, the same target
#     (its fd) and name; no fd left behind;
#   * F5 in kfm (fm_run, the keys, their end): the focused item, the marks
#     (unmarked when copied, a failed one still marked), `..` nothing, the
#     box, its default, history, Esc and an empty line, a relative and an
#     absolute target, a new name, no such folder, a file as the target.

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fm_testlib.sh"
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fm_navlib.sh"
fm_init "$(basename "$0" .sh)" "$@"
fmn_init

# FM_FIRSTFAIL=1 in the environment: the first failed test ends the file (rc 1) - mutants.sh
if [[ -n ${FM_FIRSTFAIL-} ]]; then
    eval "fmmk_ff_$(declare -f kt_test_fail)"
    kt_test_fail() { fmmk_ff_kt_test_fail "$@"; exit 1; }
fi
TMP=$FVW_TMP
mkdir -p -- "$TMP/cwd" "$TMP/tmpd" "$TMP/r"
cd "$TMP/cwd" || exit 1
export TMPDIR=$TMP/tmpd
R=$TMP/r
WIN=0
if [[ $OSTYPE == cygwin* || $OSTYPE == msys* ]]; then WIN=1; fi

ok() { kt_test_start "$1"; if eval "$2"; then kt_test_pass ok; else kt_test_fail "${3:-$2} [rc $RC EP ${EP[*]-} EM ${EM[*]-} ET ${ET[*]-} CPN ${CPN[*]-}]"; fi; }
skip() { kt_test_start "$1"; kt_test_pass "SKIP: ENV $2"; }
fmt_jail "$TMP/j" "$TMP/canary" || exit 1
J=$KFM_JAIL
S=$J/s T=$J/t
OUTM=$(cd "$TMP/canary" && pwd -P)
# lnk TARGET LINK — a link, native (LKV nativestrict) or, on a Windows
# runtime where this user may make none, the runtime's own (LKV sys: then a
# cp and an ln that make those come first on PATH, TMP/sys, so that every link
# test runs; DANG 1: a link to nothing can be made); rc 1 none here
LKV=nativestrict DANG=$(( ! WIN ))
lnk() {
    if MSYS=winsymlinks:$LKV CYGWIN=winsymlinks:$LKV ln -s -- "$1" "$2" 2>/dev/null && [[ -L $2 ]]; then return 0; fi
    if [[ -e $2 && ! -L $2 ]]; then rm -rf -- "$2"; fi
    return 1
}
LNK=1; if ! lnk "$TMP/cwd" "$TMP/lp"; then LNK=0; fi
if (( WIN && ! LNK )); then
    LKV=sys
    if lnk nowhere "$TMP/lp"; then
        LNK=1 DANG=1
        mkdir "$TMP/sys"
        for f in cp ln; do
            fmt__which "$f" "$TMP/sys" || exit 1
            printf '#!%s\nexec env MSYS=winsymlinks:sys CYGWIN=winsymlinks:sys %q "$@"\n' "$BASH" "$REPLY" > "$TMP/sys/$f"
            chmod +x "$TMP/sys/$f"
        done
        PATH=$TMP/sys:$PATH
        hash -r
    fi
fi
# (do links' targets come NUL-ended from find? no second pass for links elsewhere: macOS, FreeBSD)
NUL_=0; if [[ $(find -P "$TMP/lp" -maxdepth 0 -printf '%l\0' 2>/dev/null | tr '\0' x) == *x ]]; then NUL_=1; fi
FDTELLS=0; exec 9<"$TMP/cwd"; if [[ /dev/fd/9 -ef $TMP/cwd ]]; then FDTELLS=1; fi; exec 9<&-
# (does the OS keep a mode, and refuse one without the right? not root's, not every mount's)
MODES=0; mkdir "$TMP/mp"; chmod 0555 "$TMP/mp"; if [[ ! -w $TMP/mp ]]; then MODES=1; fi; chmod 0755 "$TMP/mp"
NOREAD_=0; : > "$TMP/nr"; chmod 0000 "$TMP/nr"; if [[ ! -r $TMP/nr ]]; then NOREAD_=1; fi
mode() { local l; l=$(LC_ALL=C ls -ld -- "$1"); REPLY=${l:0:10}; }

# ---- seams ----------------------------------------------------------------------
# errEnd's arguments into ee.log; EERETRY non-empty: one Retry first, inside
# the outermost copyItems, the code eval'd before (as the box's button); EHE the hook by then
EERETRY='' EHE=''
eval "t_ee_$(declare -f fv.fm.errEnd)"
fv.fm.errEnd() {
    printf '%s\0' "$1 $2" >> "$R/ee.log"
    EHE=" ${__FV_FM_EH[*]-} "
    if [[ -n $EERETRY ]] && (( ! __FV_FM_EIN )); then eval "$EERETRY"; EERETRY=''; EP1=("${__FV_FM_EP[@]}") EM1=("${__FV_FM_EM[@]}"); fv.fm._eretry || :; fi
    t_ee_fv.fm.errEnd "$@"
}
# JTICK: TICK eval'd after each headless poll (cancel)
TICK=''
t_tick() { if [[ -n $TICK ]]; then eval "$TICK"; fi; }
__FV_FM_JTICK=t_tick
# BSCAN / BHERE / BFIN: eval'd once before the scan / after cp's batches / before the finish
BSCAN='' BHERE='' BFIN=''
eval "t_he_$(declare -f fv.fm._cpHere)"
# (HAFTER K: HCODE eval'd right after its K-th call)
HAFTER=0 HCODE=''
fv.fm._cpHere() {
    local r=0
    if [[ -n $BHERE ]]; then eval "$BHERE"; BHERE=''; fi
    t_he_fv.fm._cpHere "$@" || r=$?
    if (( HAFTER )); then HAFTER=$(( HAFTER - 1 )); if (( ! HAFTER )); then eval "$HCODE"; fi; fi
    return "$r"
}
eval "t_js_$(declare -f fv.fm.jobScan)"
fv.fm.jobScan() { if [[ -n $BSCAN ]]; then eval "$BSCAN"; BSCAN=''; fi; t_js_fv.fm.jobScan "$@"; }
eval "t_fin_$(declare -f fv.fm._cpFinish)"
fv.fm._cpFinish() { if [[ -n $BFIN ]]; then eval "$BFIN"; BFIN=''; fi; t_fin_fv.fm._cpFinish "$@"; }

# LOSE TOOL: the status of its next LOSEN batches is lost (254, as fv.fm._jwait gives it)
LOSE='' LOSEN=0
eval "t_wt_$(declare -f fv.fm._jwait)"
fv.fm._jwait() {
    local r=0
    t_wt_fv.fm._jwait "$@" || r=$?
    if [[ -n $LOSE && ${__FV_FM_JR[tool]} == "$LOSE" ]] && (( LOSEN )); then LOSEN=$(( LOSEN - 1 )) r=254; fi
    return "$r"
}

FB=$TMP/fb
mkdir -p -- "$FB"
fmt__which cp "$FB" || exit 1
REALCP=$REPLY
fmt__which mv "$FB" || exit 1
REALMV=$REPLY
# FB/cpmode: the mode, then its argument lines (see the header)
{
    printf '#!%s\n' "$BASH"
    printf 'REAL=%q FB=%q\n' "$REALCP" "$FB"
    cat <<'EOF'
shopt -s nullglob dotglob
if [[ ${1-} == --version ]]; then exec "$REAL" "$@"; fi
{ IFS= read -r mode; IFS= read -r a1; } < "$FB/cpmode"
printf '@@\0' >> "$FB/cp.log"; printf '%s\0' "$@" >> "$FB/cp.log"
items=() dd=0
for a; do if (( dd )); then items+=("$a"); elif [[ $a == -- ]]; then dd=1; fi; done
dst=${items[${#items[@]} - 1]}
unset "items[${#items[@]}-1]"
if [[ $mode == mvt && ! -e $FB/.done ]]; then : > "$FB/.done"; if mv -- "$a1" "$a1-old" 2>/dev/null; then mkdir -- "$a1"; : > "$FB/.moved"; fi; fi
if [[ $mode == nolink ]]; then
    k=() rc=0
    for i in "${items[@]}"; do
        if [[ -L $i ]]; then printf "cp: cannot create symbolic link '%s' to 'x': No such file or directory\n" "$dst${i##*/}" >&2; rc=1; else k+=("$i"); fi
    done
    if (( ${#k[@]} )); then "$REAL" -R -P -p -- "${k[@]}" "$dst"; fi
    for i in "${k[@]}"; do
        chmod -R -- u+w "$dst${i##*/}"
        for f in "$dst${i##*/}"/* "$dst${i##*/}"/*/*; do
            if [[ -L $f ]]; then rm -f -- "$f"; printf "cp: cannot create symbolic link '%s' to 'x': No such file or directory\n" "$f" >&2; rc=1; fi
        done
        for f in "$dst${i##*/}"/*/ "$dst${i##*/}"/; do
            f=${f%/} g=$i${f#"$dst${i##*/}"}
            if [[ -d $g && ! -L $g ]]; then touch -r "$g" -- "$f"; l=$(LC_ALL=C ls -ld -- "$g"); if [[ ${l:2:1} != w ]]; then chmod -- u-w "$f"; fi; fi
        done
    done
    if [[ -n $a1 ]]; then printf '%s\n' "$a1" >&2; fi
    exit "$rc"
fi
if [[ $mode == none ]]; then printf 'cp: nothing works\n' >&2; exit 1; fi
rc=0
"$REAL" "$@" || rc=$?
case $mode in
    half*)
        d=("$dst"/trunc* "$dst"/*/trunc* "$dst"/*/*/trunc*)
        if [[ -f $dst ]]; then d=("$dst"); fi
        for f in "${d[@]}"; do
            [[ -f $f ]] || continue
            IFS= read -r -d '' c < "$f"
            printf '%s' "${c:0:${#c} / 2}" > "$f"
            if [[ $mode == half ]]; then printf "cp: error writing '%s': No space left on device\n" "${f//\/\///}" >&2; fi
            rc=1
        done
        case $mode in half125) exit 125 ;; half127) exit 127 ;; halfkill) kill -9 "$$" ;; esac ;;
    sock) rm -f -- "$dst${items[0]##*/}/sock"; printf 'cp: %s is a socket (not copied).\n' "${items[0]}/sock" >&2 ;;
    swapk) rm -rf -- "$a1"; printf x > "$a1"; printf 'cp: %s: changed\n' "$a1" >&2; rc=1 ;;
    warn) printf "cp: failed to preserve ownership for '%s': Operation not permitted\n" "$dst${items[0]##*/}" >&2; rc=1 ;;
    quiet1) rc=1 ;;
    extra) printf x > "$dst${items[0]##*/}/onlyincopy"; rc=1 ;;
    late) printf theirs > "$a1" ;;
    laterc) printf theirs > "$a1"; rc=1 ;;
esac
exit "$rc"
EOF
} > "$FB/cp" && chmod +x "$FB/cp" || exit 1
{
    printf '#!%s\n' "$BASH"
    printf 'REAL=%q FB=%q\n' "$REALMV" "$FB"
    cat <<'EOF'
printf '@@\0' >> "$FB/mv.log"; printf '%s\0' "$@" >> "$FB/mv.log"
if [[ -f $FB/mvmode ]]; then IFS= read -r a1 < "$FB/mvmode"; printf theirs > "$a1"; rm -f -- "$FB/mvmode"; fi
if [[ -f $FB/mvonce ]]; then rm -f -- "$FB/mvonce"; printf 'mv: cannot move: Permission denied\n' >&2; exit 1; fi
# (as Linux and the BSDs: a folder its owner cannot write is not moved to another)
if [[ -f $FB/mvro ]]; then for a; do if [[ $a == */?* && -d $a && ! -w $a ]]; then printf "mv: cannot move '%s': Permission denied\n" "$a" >&2; exit 1; fi; done; fi
if [[ -f $FB/mvover ]]; then shift; exec "$REAL" -f "$@"; fi
if [[ -f $FB/mvpost ]]; then rc=0; "$REAL" "$@" || rc=$?; source "$FB/mvpost"; rm -f -- "$FB/mvpost"; exit "$rc"; fi
exec "$REAL" "$@"
EOF
} > "$FB/mv" && chmod +x "$FB/mv" || exit 1
fbon() { printf '%s\n' "$1" "${2-}" > "$FB/cpmode"; rm -f -- "$FB/.done" "$FB/.moved" "$FB/cp.log" "$FB/mv.log"; PATH=$FB:$PATH0; hash -r; }
PATH0=$PATH
# TMP/slow/cp, mv: the items one by one; after the K-th of the TOOL that
# TMP/slow/hold names, TMP/slow/held is made and it waits to be killed
mkdir -p -- "$TMP/slow"
for f in cp mv; do
    if [[ $f == cp ]]; then x=$REALCP; else x=$REALMV; fi
    {
        printf '#!%s\nREAL=%q D=%q TOOL=%s\n' "$BASH" "$x" "$TMP/slow" "$f"
        cat <<'EOF'
if [[ ${1-} == --version ]]; then exec "$REAL" "$@"; fi
IFS=' ' read -r t k < "$D/hold"
o=() i=() dd=0 n=0
for a; do if (( dd )); then i+=("$a"); elif [[ $a == -- ]]; then dd=1; else o+=("$a"); fi; done
dst=${i[${#i[@]} - 1]}
unset "i[${#i[@]}-1]"
for a in "${i[@]}"; do
    "$REAL" "${o[@]}" -- "$a" "$dst" || exit
    n=$(( n + 1 ))
    if [[ $t == "$TOOL" && $n == "$k" ]]; then : > "$D/held"; sleep 100; exit 1; fi
done
EOF
    } > "$TMP/slow/$f" && chmod +x "$TMP/slow/$f" || exit 1
done
# hold TOOL K — cancel the job once TOOL has done K items
hold() { printf '%s %s\n' "$1" "$2" > "$TMP/slow/hold"; rm -f -- "$TMP/slow/held"; TICK='if [[ -e $TMP/slow/held ]]; then fv.fm._jcancel; fi'; PATH=$TMP/slow:$PATH0; hash -r; }
fboff() { PATH=$PATH0; hash -r; }
# relnkc TARGET LINK — REPLY = a command that makes LINK, a link, one to TARGET (as lnk)
relnkc() { printf -v REPLY 'rm -f -- %q; MSYS=winsymlinks:%s CYGWIN=winsymlinks:%s ln -s -- %q %q' "$2" "$LKV" "$LKV" "$1" "$2"; }
# cs DIR — on a Windows runtime, DIR tells names apart by case (where NTFS lets it be)
cs() { if (( WIN )); then "$(cygpath -S)/fsutil.exe" file setCaseSensitiveInfo "$(cygpath -w "$1")" enable </dev/null >/dev/null 2>&1 || :; fi; }
# two DIR — DIR holds two entries (what was made in it is not one name here)
two() { fmt__ls "$1"; (( ${#FMT__HAVE[@]} == 2 )); }

# fx SPEC… — J made new: s (the specs of fmt_tree, below s/; the links last,
# by lnk), t empty; SB s' manifest
fx() {
    local r x
    local -a a=() l=()
    for x; do if [[ $x == l:* ]]; then l+=("${x#l:}"); else a+=("$x"); fi; done
    chmod -R -- u+rwx "$J" 2>/dev/null; rm -rf -- "$J"; mkdir -p -- "$S" "$T"
    fmt_tree "$S" ${a[@]+"${a[@]}"}
    r=$?
    for x in ${l[@]+"${l[@]}"}; do lnk "${x#*->}" "$S/${x%%->*}" || r=3; done
    fmt_manifest "$S" SB
    return "$r"
}
# cpy ITEMS T [NAME] — RC, the list (EP EM ET), EE, CPN, EH kept
RC='' EP=() EM=() ET=() EE=() CPN=() EH=() EP1=() EM1=()
cpy() {
    rm -f -- "$R/ee.log"
    RC=0 EP1=() EM1=()
    fv.fm.copyItems "$@" || RC=$?
    EP=(${__FV_FM_EP[@]+"${__FV_FM_EP[@]}"}) EM=(${__FV_FM_EM[@]+"${__FV_FM_EM[@]}"}) ET=(${__FV_FM_ET[@]+"${__FV_FM_ET[@]}"})
    CPN=(${__FV_FM_CPN[@]+"${__FV_FM_CPN[@]}"}) EH=(${__FV_FM_EH[@]+"${__FV_FM_EH[@]}"}) EE=()
    if [[ -f $R/ee.log ]]; then mapfile -d '' -t EE < "$R/ee.log"; fi
}
# clean — no staging folder below J, the job closed, the sources as they were
clean() {
    local f
    fmt__gl
    for f in "$J"/.kfm-* "$J"/*/.kfm-* "$J"/*/*/.kfm-*; do fmt__gl_off; WHY="left $f"; return 1; done
    fmt__gl_off
    if ! [[ ${__FV_FM_JR[st]:-idle} == idle ]]; then WHY='job open'; return 1; fi
    WHY=''
    if [[ -z ${NOSB-} ]] && ! fmt_tree_diff "$S" SB; then WHY="source $FMT_DIFF"; return 1; fi
}
WHY=''
# same — t holds exactly what s holds
same() { fmt_tree_diff "$T" SB; }
# tis NAME… — the names in t
tis() {
    local n
    local -A w=()
    for n; do w["$n"]=1; done
    fmt__ls "$T"
    if (( ${#FMT__HAVE[@]} != ${#w[@]} )); then WHY="t has [${!FMT__HAVE[*]}]"; return 1; fi
    for n in "${!w[@]}"; do if [[ -z ${FMT__HAVE["$n"]+x} ]]; then WHY="t has [${!FMT__HAVE[*]}]"; return 1; fi; done
}
cont() { local c=''; { IFS= read -r -d '' c < "$1"; } 2>/dev/null; [[ $c == "$2" ]]; }
nfd() { local f; REPLY=''; if [[ -d /proc/$BASHPID/fd ]]; then REPLY=0; for f in /proc/"$BASHPID"/fd/*; do REPLY=$(( REPLY + 1 )); done; fi; }
all() { IT=(); fmt__gl; local f; for f in "$S"/*; do IT+=("$f"); done; fmt__gl_off; }

kt_test_section "024: what a copy makes"
fx f:a.txt=hello f:b=world d:deep/er/est f:deep/er/f=1 f:deep/er/est/g=22 d:empty x:run
fmt_touch 200102030405.06 "$S/a.txt" "$S/deep/er/f" "$S/deep/er" "$S/deep"
all
nfd; n1=$REPLY
cpy IT "$T"
nfd; n2=$REPLY
ok "files, a tree, an empty folder, an executable: T holds the same; rc 0, no error, nothing noted, errEnd 'Copied 5', no staging folder" \
    '[[ $RC == 0 && ${#EP[@]} == 0 && ${#CPN[@]} == 0 && "${EE[*]-}" == "Copied 5" && -x $T/run ]] && same && clean' "$FMT_DIFF $WHY"
ok "… mtimes kept: a file, one inside, the folders" \
    '! [[ $T/a.txt -nt $S/a.txt || $T/a.txt -ot $S/a.txt || $T/deep/er/f -nt $S/deep/er/f || $T/deep -nt $S/deep || $T/deep/er -nt $S/deep/er ]]' "$(ls -l "$T")"
if [[ -n $n1 ]]; then ok "… no fd left open, no hook naming one" '[[ $n1 == "$n2" && ${#EH[@]} == 0 ]]' "$n1 $n2 ${EH[*]-}"; else skip "… no fd left open" "no /proc/PID/fd"; fi

fx d:odd
fmt_oddnames "$S"
rm -rf -- "$S/odd"; fmt_oddnames "$S/odd folder"; ODD2=${#FMT_ODD[@]}
fmt_manifest "$S" SB
all
fbon real
cpy IT "$T"
fboff
ok "every odd name of the testlib (${#IT[@]}: a leading -, LF, glob characters, an invalid byte …), at the top and in a folder ($ODD2)" '[[ $RC == 0 && ${#EP[@]} == 0 ]] && same && clean' "$FMT_DIFF $WHY"
mapfile -d '' -t LOG < "$FB/cp.log"
ok "… one batch: cp -R -P -p -v -- the paths, no '/' at an end, then ./.kfm-job-…/" \
    '[[ "${LOG[*]:0:7}" == "@@ -R -P -p -v -- $S/"* && ${LOG[${#LOG[@]} - 1]} == ./.kfm-job-*/ && ${#LOG[@]} == $(( ${#IT[@]} + 7 )) && "${LOG[*]:6:${#IT[@]}}" == "${IT[*]}" ]]' "${LOG[*]}"
rm -rf -- "$T"; mkdir "$T"
if [[ -e $S/-leading\ dash ]]; then
    IT=("$S/a b"); printf x > "$S/a b"; fmt_manifest "$S" SB
    cpy IT "$T" '-n -f'
    ok "a new name with a leading '-': T/-n -f" '[[ $RC == 0 && ${#EP[@]} == 0 ]] && tis "-n -f" && cont "$T/-n -f" x && clean' "$WHY"
fi
if fx f:m1=1 f:m2=2 f:m3=3 f:m4=4 f:m5=5; then
    all
    JMN0=$__FV_FM_JMN; __FV_FM_JMN=2
    fbon real; cpy IT "$T"; fboff
    __FV_FM_JMN=$JMN0
    mapfile -d '' -t LOG < "$FB/cp.log"
    n=0; for x in "${LOG[@]}"; do if [[ $x == @@ ]]; then n=$(( n + 1 )); fi; done
    ok "five items, two a batch: three cp runs, all there" '[[ $n == 3 && $RC == 0 && ${#EP[@]} == 0 ]] && same && clean' "$n $WHY"
fi
CVM0=$__FV_FM_CVM; __FV_FM_CVM=3
rm -rf -- "$T"; mkdir "$T"
fbon real; cpy IT "$T"; fboff
__FV_FM_CVM=$CVM0
mapfile -d '' -t LOG < "$FB/cp.log"
if (( WIN )); then ok "more entries than CVM on a Windows runtime: cp without -v" '[[ "${LOG[*]:0:5}" == "@@ -R -P -p --" && $RC == 0 ]] && same' "${LOG[*]}"
else ok "more entries than CVM elsewhere: -v kept" '[[ "${LOG[*]:0:6}" == "@@ -R -P -p -v --" && $RC == 0 ]] && same' "${LOG[*]}"; fi

fx f:f=data d:dir f:dir/in=1
IT=("$S/dir"); cpy IT "$T" new
ok "one folder under a new name: T/new/in" '[[ $RC == 0 && ${#EP[@]} == 0 ]] && tis new && cont "$T/new/in" 1 && clean' "$WHY"
IT=("$S/f"); NOSB=1; cpy IT "$S" 'f2'
ok "a file to a new name in its own folder" '[[ $RC == 0 && ${#EP[@]} == 0 ]] && cont "$S/f2" data && cont "$S/f" data && clean' "$WHY"
NOSB=''
IT=("$S/dir" "$S/dir"); cpy IT "$T"
ok "the same path twice is one item" '[[ $RC == 0 && ${#EP[@]} == 0 && "${EE[*]-}" == "Copied 1" ]] && cont "$T/dir/in" 1'

if (( LNK )); then
    fx f:file=1 l:tofile'->'file d:sub f:sub/x=1 l:todir'->'sub
    lnk "$OUTM" "$S/out"; fmt_manifest "$S" SB
    all; cpy IT "$T"
    ok "links to a file, a folder, a folder outside the jail: links with the same targets, nothing followed" '[[ $RC == 0 && ${#EP[@]} == 0 && -L $T/out && -L $T/todir && -L $T/tofile ]] && same && clean' "$FMT_DIFF $WHY"
    if (( DANG )); then
        fx l:dead'->'nowhere d:sub; lnk $'odd\n' "$S/sub/lf"; fmt_manifest "$S" SB
        all; fbon real; cpy IT "$T"; fboff
        ok "dangling links, a target that ends in a LF" '[[ $RC == 0 && ${#EP[@]} == 0 && $(readlink "$T/sub/lf"; printf x) == $(readlink "$S/sub/lf"; printf x) ]] && same && clean' "$FMT_DIFF $WHY"
    fi
else skip "links stay links" "no native link here"; fi
fx p:pipe f:n; r=$?
if (( r )); then skip "a FIFO" "none here"
else all; cpy IT "$T"; ok "a FIFO is copied as one, not read" '[[ $RC == 0 && ${#EP[@]} == 0 && -p $T/pipe ]] && clean' "$WHY"; fi

fx f:ro/in=1 f:ro/sub/deep=2 f:w=1
chmod 0640 "$S/w"; chmod 0555 "$S/ro/sub" "$S/ro"
fmt_touch 200102030405.06 "$S/ro/sub" "$S/ro"
all; cpy IT "$T"
mode "$S/ro"; m1=$REPLY; mode "$T/ro"; m2=$REPLY; mode "$S/w"; m3=$REPLY; mode "$T/w"; m4=$REPLY; mode "$S/ro/sub"; m5=$REPLY; mode "$T/ro/sub"; m6=$REPLY
ok "a read-only folder (0555, one inside it too) and a 0640 file: placed, the modes the same, its mtime kept" \
    '[[ $RC == 0 && ${#EP[@]} == 0 && $m1 == "$m2" && $m3 == "$m4" && $m5 == "$m6" ]] && ! [[ $T/ro -nt $S/ro || $T/ro -ot $S/ro ]] && same && clean' "$m1 $m2 $m3 $m4 $m5 $m6 $WHY"

kt_test_section "024: refused before anything runs"
fx f:a=1 d:dir/in f:c=3
fbon real
IT=(a "$S/dir/" "$S/dir/." "$S/dir/.." "$S/nothere" "$S/a" "$S/.kfm-mf-$BASHPID-1")
: > "$S/.kfm-mf-$BASHPID-1"; fmt_manifest "$S" SB
cpy IT "$T"
ok "a relative path, a trailing /, . and .., one that is gone, a name of kfm's own: listed with the reason; the seventh copied" \
    '[[ $RC == 0 && ${#EP[@]} == 6 && ${EM[0]} == *"cannot be checked" && ${EM[1]} == *"ends in /" && ${EM[2]} == *". or .." && ${EM[3]} == *". or .." && ${EM[4]} == "it is no longer there" && ${EM[5]} == *"kfm uses"* ]] && tis a' "$WHY"
fx f:a=1 d:dir/in f:c=3
fbon real
IT=("$S/dir" "$S/a"); NOSB=1; cpy IT "$S/dir/in"; NOSB=''
ok "a folder into a folder inside itself: refused, the other item copied" '[[ ${#EP[@]} == 1 && ${EP[0]} == "$S/dir" && ${EM[0]} == *"into itself" ]] && cont "$S/dir/in/a" 1 && [[ ! -e $S/dir/in/dir ]]'
rm -f -- "$S/dir/in/a"
IT=("$S/dir"); cpy IT "$S/dir"
ok "… into itself" '[[ ${#EP[@]} == 1 && ${EM[0]} == *"into itself" && ! -e $FB/x && ! -e $S/dir/dir ]] && clean' "$WHY"
cpy IT "$S/dir" new
ok "… into itself under a new name" '[[ ${#EP[@]} == 1 && ${EM[0]} == *"into itself" && ! -e $S/dir/new ]] && clean' "$WHY"
if (( LNK )); then
    lnk "$S/dir/in" "$J/way"
    cpy IT "$J/way"
    ok "… into itself through a link to a folder inside it" '[[ ${#EP[@]} == 1 && ${EM[0]} == *"into itself" && ! -e $S/dir/in/dir ]] && clean' "$WHY"
fi
IT=("$S/a" "$S/dir"); cpy IT "$S"
ok "a file and a folder onto themselves" '[[ ${#EP[@]} == 2 && ${EM[0]} == *"onto itself" && ${EM[1]} == *"onto itself" ]] && clean' "$WHY"
fbon real
IT=("$J"); cpy IT "$T"; m=${EM[0]-}
IT=("$S/a" "$OUTM/keep.txt" "$OUTM/sub"); cpy IT "$T"
ok "items outside the jail and the jail itself: refused, the one inside copied" \
    '[[ $RC == 0 && ${#EP[@]} == 2 && ${EM[0]} == *"outside the jail"* && ${EM[1]} == *"outside the jail"* && $m == refused* ]] && tis a && clean' "$WHY"
IT=("$S/a" "$S/c")
rm -f -- "$FB/cp.log"
cpy IT "$OUTM"
ok "a target outside the jail: every item listed, rc 1, no tool run" '[[ $RC == 1 && ${#EP[@]} == 2 && ${EM[0]} == *"target folder is outside the jail"* && ! -e $FB/cp.log ]] && clean' "$WHY"
if (( LNK )); then lnk "$OUTM" "$J/lout"; cpy IT "$J/lout"; ok "… through a link in the jail" '[[ $RC == 1 && ${#EP[@]} == 2 && ${EM[0]} == *"target folder is outside the jail"* && ! -e $FB/cp.log ]]'; fi
KFM_JAIL=nonsense; cpy IT "$T"; KFM_JAIL=$J
ok "a KFM_JAIL that is no folder: nothing" '[[ $RC == 1 && ${EM[0]} == *KFM_JAIL* && ! -e $FB/cp.log ]]'
cpy IT "$S/a"; m=${EM[0]-}; r=$RC; cpy IT t; m2=${EM[0]-}; r2=$RC; cpy IT "$J/none"
ok "a target that is a file, relative, not there: nothing" '[[ $r == 1 && $m == *"no longer there" && $r2 == 1 && $m2 == *absolute* && $RC == 1 && ! -e $FB/cp.log ]]' "$m $m2"
fboff
fx f:a=1 f:b=2 f:dir/x=1 f:dang=1 f:c=3
printf old > "$T/a"; mkdir "$T/dir"; printf old > "$T/dir/x"
if (( DANG && LNK )); then lnk nowhere "$T/dang"; else printf old > "$T/dang"; fi
all; cpy IT "$T"
ok "a file, a folder, a link to nothing there already: 'already exists in the target', the target's untouched; the rest copied" \
    '[[ $RC == 0 && ${#EP[@]} == 3 && ${EM[0]} == "already exists in the target" && ${EM[1]} == "${EM[0]}" && ${EM[2]} == "${EM[0]}" ]] && tis a b c dang dir && cont "$T/a" old && cont "$T/dir/x" old && cont "$T/b" 2 && [[ ! -L $T/dang || ! -e $T/nowhere ]] && clean' "$WHY"
IT=("$S/b"); cpy IT "$T" a
ok "… also as the new name" '[[ ${#EP[@]} == 1 && ${EM[0]} == "already exists in the target" ]] && cont "$T/a" old'
fx f:one/n=1 f:two/n=2
IT=("$S/one/n" "$S/two/n"); cpy IT "$T"
ok "two items of one name from two folders: the first copied, the second listed" '[[ ${#EP[@]} == 1 && ${EP[0]} == "$S/two/n" && ${EM[0]} == *"same name"* ]] && cont "$T/n" 1 && clean' "$WHY"
eval "t_jf_$(declare -f fv.fm.jobFolds)"
fv.fm.jobFolds() { return 1; }
rm -rf -- "$T"; mkdir "$T"; cpy IT "$T"
unset -f fv.fm.jobFolds; eval "$(declare -f t_jf_fv.fm.jobFolds | sed '1s/t_jf_//')"
ok "… whatever the target does with case" '[[ ${#EP[@]} == 1 && ${EP[0]} == "$S/two/n" ]] && cont "$T/n" 1 && clean' "$WHY"
fx f:d/x=1 f:a=1
IT=("$S/d" "$S/a"); unset KFM_JAIL; __FV_FM_WMAX=1; cpy IT "$T"; __FV_FM_WMAX=256; KFM_JAIL=$J
ok "a target too deep to walk to its root: a folder is refused (not known not to hold it), a file copied" '[[ ${#EP[@]} == 1 && ${EP[0]} == "$S/d" && ${EM[0]} == *deep* ]] && tis a && clean' "$WHY"
fx f:one/Name=1 f:two/nAME=2 f:one/other=3
printf x > "$T/Zz"
if [[ -e $T/zZ ]]; then
    rm -f -- "$T/Zz"
    IT=("$S/one/Name" "$S/two/nAME" "$S/one/other"); fbon real; cpy IT "$T"; fboff
    ok "two names the target folds into one: the second listed, never over the first in staging" '[[ ${#EP[@]} == 1 && ${EP[0]} == "$S/two/nAME" && ${EM[0]} == *"same name"* ]] && tis Name other && cont "$T/Name" 1 && clean' "$WHY"
    u1=$'\xd0\x98\xd0\xbc\xd1\x8f' u2=$'\xd0\xb8\xd0\xbc\xd1\x8f'
    fx d:one d:two; printf 1 > "$S/one/$u1"; printf 2 > "$S/two/$u2"; printf 3 > "$S/one/$u1$u1"; fmt_manifest "$S" SB
    IT=("$S/one/$u1" "$S/two/$u2" "$S/one/$u1$u1"); cpy IT "$T"
    if [[ -e $S/one/$u2 ]]; then
        ok "… not ASCII only" '[[ ${#EP[@]} == 1 && ${EP[0]} == "$S/two/$u2" ]] && cont "$T/$u1" 1 && cont "$T/$u1$u1" 3 && clean' "$WHY"
        cpyc() { local LC_ALL=C; cpy "$@"; }
        rm -rf -- "$T"; mkdir "$T"; cpyc IT "$T"
        ok "… in the C locale too (its case rules know ASCII only)" '[[ ${#EP[@]} == 1 && ${EP[0]} == "$S/two/$u2" ]] && cont "$T/$u1" 1 && clean' "$WHY"
    else ok "… names that differ in case this file system keeps apart: all three" '[[ ${#EP[@]} == 0 ]] && clean' "$WHY"; fi
else
    rm -f -- "$T/Zz"
    IT=("$S/one/Name" "$S/two/nAME"); cpy IT "$T"
    ok "names that differ in case on a file system that keeps them apart: both" '[[ ${#EP[@]} == 0 ]] && tis Name nAME && clean' "$WHY"
fi
IT=("$S/one"); r=''
cpy 'bad name' "$T"; r+=$RC; cpy IT "$T" a/b; r+=$RC; cpy IT "$T" ..; r+=$RC
IT2=("$S/one" "$S/two"); cpy IT2 "$T" x; r+=$RC; IT2=(); cpy IT2 "$T"; r+=$RC; IT2=("$S/one/n" "$S/one"); cpy IT2 "$T"; r+=$RC
fv.fm.jobNew Busy; cpy IT "$T"; r+=$RC; fv.fm.jobEnd
ok "a bad call (no name of an array, a NAME with / or .., a NAME for two, no item, an item inside another, a job open): rc 2" '[[ $r == 2222222 ]]' "$r"

kt_test_section "024: what came out"
fx f:a=aaaa f:truncated=0123456789 f:z=zzzz
all; fbon half; cpy IT "$T"; fboff
ok "cp fails at a full disk: the cut file not placed, listed with cp's message; the whole ones of its batch placed" \
    '[[ $RC == 0 && ${#EP[@]} == 1 && ${EP[0]} == "$S/truncated" && ${ET[0]} == "No space left on device" && ${EM[0]} == "not copied whole" ]] && tis a z && cont "$T/a" aaaa && clean' "$WHY"
IT=("$S/truncated"); rm -f -- "$T"/*; fbon half; cpy IT "$T" new; fboff
ok "… under a new name" '[[ ${#EP[@]} == 1 && ${ET[0]} == "No space left on device" ]] && tis && clean' "$WHY"
fx f:d/a=aaaa f:d/truncated=0123456789 f:d/sub/trunc2=0123456789 f:d/sub/z=1
fmt_touch 200102030405.06 "$S/d/sub" "$S/d"
IT=("$S/d"); EERETRY='rm -f -- "$FB/cp.log"'; fbon half; cpy IT "$T"
r=0; if [[ -e $FB/cp.log ]]; then r=1; fi; fboff
ok "a folder with two cut files in it: placed without them, listed 'copied without 2 entries' with their names" \
    '[[ $RC == 0 && ${#EP[@]} == 1 && ${EM[0]} == "copied without 2 entries: "* && ${EM[0]} == *"sub/trunc2 (No space left on device)"* && ${EM[0]} == *truncated* && -z ${ET[0]} && ! -e $T/d/truncated && ! -e $T/d/sub/trunc2 ]] && cont "$T/d/a" aaaa && cont "$T/d/sub/z" 1 && clean' "$WHY"
ok "… its folders' times kept" '! [[ $T/d -nt $S/d || $T/d -ot $S/d || $T/d/sub -nt $S/d/sub || $T/d/sub -ot $S/d/sub ]]' "$(ls -lR "$T")"
ok "… Retry lists it again, runs nothing" '[[ ${#EP1[@]} == 1 && $r == 0 && "${EM1[0]}" == "${EM[0]}" ]]' "$r"
if (( NOREAD_ )); then
    fx f:d/a=aaaa f:d/secret=x f:locked=x f:ok=1
    chmod 0000 "$S/d/secret" "$S/locked"
    all; NOSB=1; cpy IT "$T"; NOSB=''
    ok "a file that cannot be read, one inside a folder: the first not copied, the folder placed without the second, both listed with why" \
        '[[ $RC == 0 && ${#EP[@]} == 2 && ${EP[0]} == "$S/d" && ${EM[0]} == "copied without 1 entry: secret (Permission denied)" && ${EP[1]} == "$S/locked" && ${ET[1]} == "Permission denied" ]] && tis d ok && [[ ! -e $T/d/secret ]] && cont "$T/d/a" aaaa' "$WHY"
    chmod 0644 "$S/d/secret" "$S/locked"
    fx f:d/a=aaaa f:d/shut/x=1 f:ok=1 f:e/truncated=0123456789
    chmod 0000 "$S/d/shut"
    all; NOSB=1; fbon half; cpy IT "$T"; fboff; NOSB=''
    ok "a folder that cannot be read inside an item: never placed as if whole; its batch's others are" '[[ $RC == 0 && ${EP[0]} == "$S/d" && ${#EP[@]} == 2 && ! -e $T/d/shut/x && ${EM[1]} == "copied without 1 entry: truncated"* ]] && cont "$T/ok" 1' "$WHY"
    chmod 0755 "$S/d/shut"; if [[ -e $T/d/shut ]]; then chmod 0755 "$T/d/shut"; fi
else skip "a file that cannot be read" "this user or mount reads everything"; fi
r=''
for x in half125 half127 halfkill; do
    fx f:a=aaaa f:truncated=0123456789
    all; fbon $x; cpy IT "$T"; fboff
    if [[ $RC == 0 && "${EP[*]-}" == "$S/truncated" ]] && tis a && clean; then r+=.; fi
done
ok "cp ends with 125, 127 or by a signal and says nothing: its items compared as with any other status, the cut file not placed" '[[ $r == ... ]]' "$r $WHY"
fx f:d/sock=S f:d/z=2
IT=("$S/d"); fbon sock; cpy IT "$T"; fboff
ok "cp says something and its status is 0 (a BSD's 'is a socket (not copied)'): compared too, the entry listed" '[[ $RC == 0 && ${#EP[@]} == 1 && ${EM[0]} == "copied without 1 entry: sock"* ]] && cont "$T/d/z" 2 && clean' "$WHY"
rm -rf -- "$T"; mkdir "$T"
JLM0=$__FV_FM_JLMAX; __FV_FM_JLMAX=0; fbon sock; cpy IT "$T"; fboff; __FV_FM_JLMAX=$JLM0
ok "… and when its line was not kept (JLMAX)" '[[ ${#EP[@]} == 1 && ${EM[0]} == "copied without 1 entry: sock"* ]] && clean' "$WHY"
fx f:d/sub/c=1 f:d/z=2
IT=("$S/d"); NOSB=1; fbon swapk "$S/d/sub"; cpy IT "$T"; fboff; NOSB=''
ok "a source folder that became a file during the copy: its copy removed, nothing made in its place" '[[ ${#EP[@]} == 1 && ${EM[0]} == *sub* && ! -e $T/d/sub ]] && cont "$T/d/z" 2' "$(ls -lR "$T")"
mkdir "$TMP/norm"
fmt__which rm "$TMP/norm" || exit 1
{ printf '#!%s\nREAL=%q\n' "$BASH" "$REPLY"; cat <<'EOF'; } > "$TMP/norm/rm"
for a; do if [[ $a == */trunc* ]]; then echo 'rm: cannot remove' >&2; exit 1; fi; done
exec "$REAL" "$@"
EOF
chmod +x "$TMP/norm/rm"
fx f:d/a=1 f:d/trunc=0123456789 f:b=1
all; fbon half; PATH=$TMP/norm:$PATH; cpy IT "$T"; fboff
ok "a cut file in a folder that cannot be removed: that folder not placed" '[[ ${#EP[@]} == 1 && ${EP[0]} == "$S/d" && ${EM[0]} == *"could not be removed" ]] && tis b && clean' "$WHY"
VAC0=$__FV_FM_VAC; __FV_FM_VAC=10
fx; for x in {1..30}; do printf x > "$S/f$x"; done; fmt_manifest "$S" SB
all; fbon quiet1; cpy IT "$T"; fboff; __FV_FM_VAC=$VAC0
ok "a cp that fails over 30 files of one size, all whole: all placed" '[[ ${#EP[@]} == 0 ]] && same && clean' "$WHY"
eval "t_al_$(declare -f fv.fm._alias)"
fv.fm._alias() { return 0; }
fx f:a=1 f:b=1; all; fbon quiet1; cpy IT "$T"; fboff
unset -f fv.fm._alias; eval "$(declare -f t_al_fv.fm._alias | sed '1s/t_al_//')"
ok "staged copies that are their sources themselves: not placed" '[[ ${#EP[@]} == 2 && ${EM[0]} == *"same file"* ]] && tis && clean' "$WHY"
fx f:a=1 f:b=2
all; fbon warn; cpy IT "$T"; fboff
ok "cp fails with nothing missing, a message on one item: placed, no error item, the message noted" '[[ $RC == 0 && ${#EP[@]} == 0 && ${#CPN[@]} == 1 && ${CPN[0]} == *"problem with a: Operation not permitted" ]] && same && clean' "$WHY"
rm -f -- "$T"/*; fbon quiet1; cpy IT "$T"; fboff
ok "… and no message at all: its status noted" '[[ $RC == 0 && ${#EP[@]} == 0 && ${CPN[0]-} == *"status 1" ]] && same && clean' "$WHY"
rm -f -- "$T"/*; LOSE=cp LOSEN=1; cpy IT "$T"
ok "a cp whose status bash lost, all there, no word of it: placed, nothing noted" '[[ $RC == 0 && ${#EP[@]} == 0 && ${#CPN[@]} == 0 ]] && same && clean' "$WHY"
rm -f -- "$T"/*; LOSE=cp LOSEN=1; fbon warn; cpy IT "$T"; fboff; LOSE='' LOSEN=0
ok "… and it said something: noted" '[[ $RC == 0 && ${#EP[@]} == 0 && ${#CPN[@]} == 1 && ${CPN[0]} == *"problem with a: Operation not permitted" ]] && same && clean' "$WHY"
rm -f -- "$T"/*; fbon none; cpy IT "$T"; fboff
ok "cp makes nothing: every item 'not copied'" '[[ $RC == 0 && ${#EP[@]} == 2 && ${EM[0]} == "not copied" ]] && tis && clean' "$WHY"
fx f:d/a=1
IT=("$S/d"); fbon extra; cpy IT "$T"; fboff
ok "a file only in the copy (its source went meanwhile: not known to be whole): removed, listed" '[[ ${#EP[@]} == 1 && ${EM[0]} == *"onlyincopy"* && ! -e $T/d/onlyincopy ]] && cont "$T/d/a" 1 && clean' "$WHY"
fx f:a=1 f:trunc=0123456789
all
eval "t_mf_$(declare -f fv.fm.jobManifest)"
fv.fm.jobManifest() { t_mf_fv.fm.jobManifest "$@" || return; if [[ $2 == *_bm ]]; then fmcp_bm_x[0]=$MFX; fi; }
MFX=unreadable; fbon half; cpy IT "$T"; r1=$RC p1="${EP[*]-}" m1=${EM[0]-}
rm -f -- "$T"/*; MFX=error; cpy IT "$T"; fboff
unset -f fv.fm.jobManifest; eval "$(declare -f t_mf_fv.fm.jobManifest | sed '1s/t_mf_//')"
ok "a copy that could not be read whole: not placed (unreadable; error, asked again alone too)" '[[ $r1 == 0 && $p1 == "$S/a $S/trunc" && $m1 == "not copied"* && ${#EP[@]} == 2 && ${EM[0]} == *"could not be checked" ]] && tis && clean' "$p1 $m1 $WHY"

fx f:d/a=1
eval "t_mf_$(declare -f fv.fm.jobManifest)"
fv.fm.jobManifest() { t_mf_fv.fm.jobManifest "$@" || return; if [[ $2 == *_am ]]; then fmcp_am_x[0]=unreadable; fi; }
IT=("$S/d"); fbon quiet1; cpy IT "$T"; fboff
unset -f fv.fm.jobManifest; eval "$(declare -f t_mf_fv.fm.jobManifest | sed '1s/t_mf_//')"
ok "a source folder the compare could not read whole: placed as cp made it, and listed" '[[ $RC == 0 && ${#EP[@]} == 1 && ${EM[0]} == *"cannot be read" ]] && cont "$T/d/a" 1 && clean' "$WHY"

fx f:d/a=1 f:b=2
eval "t_mf_$(declare -f fv.fm.jobManifest)"
fv.fm.jobManifest() { local i; t_mf_fv.fm.jobManifest "$@" || return; if [[ $2 == *_bm ]]; then for i in "${!fmcp_bm_p[@]}"; do if [[ ${fmcp_bm_p[i]} == a ]]; then fmcp_bm_z[i]='?'; fi; done; fi; }
all; fbon quiet1; cpy IT "$T"; fboff
unset -f fv.fm.jobManifest; eval "$(declare -f t_mf_fv.fm.jobManifest | sed '1s/t_mf_//')"
ok "a file in a folder whose copy's size cannot be read: that folder not placed" '[[ ${#EP[@]} == 1 && ${EP[0]} == "$S/d" && ${EM[0]} == *"size of its copy cannot be read" ]] && tis b && clean' "$WHY"

kt_test_section "024: names the target folds, a cp that is not GNU's"
# bsd — first on PATH a cp by the BSDs' rules: a name that is there is written over, through a link
mkdir "$TMP/bsd"
{ printf '#!%s\nLKV=%q\n' "$BASH" "$LKV"; cat <<'EOF'; } > "$TMP/bsd/cp"
if [[ ${1-} == --version ]]; then echo 'cp (uutils coreutils) 0.0.29'; exit 0; fi
shopt -s nullglob dotglob
a=(); dd=0; rc=0; for x; do if (( dd )); then a+=("$x"); elif [[ $x == -- ]]; then dd=1; fi; done
dst=${a[${#a[@]} - 1]}; unset "a[${#a[@]}-1]"
c() {
    local s=$1 d=$2 e
    if [[ -L $s ]]; then
        if [[ -e $d ]]; then rm -f -- "$d"; fi
        MSYS=winsymlinks:$LKV CYGWIN=winsymlinks:$LKV ln -s -- "$(readlink "$s")" "$d" || rc=1
    elif [[ -d $s ]]; then [[ -e $d ]] || mkdir -- "$d"; for e in "$s"/*; do c "$e" "$d/${e##*/}"; done
    elif [[ ! -s $s ]]; then : > "$d" || rc=1
    else cat < "$s" > "$d" || rc=1; fi
}
for x in "${a[@]}"; do if [[ -d $dst ]]; then c "$x" "${dst%/}/${x##*/}"; else c "$x" "$dst"; fi; done
exit "$rc"
EOF
chmod +x "$TMP/bsd/cp"
CPG0=''
bsd() { CPG0=$__FV_FM_CPG; __FV_FM_CPG=''; PATH=$TMP/bsd:$PATH0; hash -r; }
bsdoff() { __FV_FM_CPG=$CPG0; fboff; }
# (every system: the source keeps the two apart, T is said to fold)
eval "t_jf_$(declare -f fv.fm.jobFolds)"
folds() { fv.fm.jobFolds() { return 0; }; }
foldsoff() { unset -f fv.fm.jobFolds; eval "$(declare -f t_jf_fv.fm.jobFolds | sed '1s/t_jf_//')"; }
fx d:d d:d/sub d:e d:e/x d:e/y; cs "$S/d/sub"
printf 'the README' > "$S/d/sub/README"; printf rm > "$S/d/sub/Readme"; printf 1 > "$S/e/x/N"; printf 2 > "$S/e/y/n"; printf 3 > "$S/f"
fmt_manifest "$S" SB
if two "$S/d/sub"; then
    all; folds; bsd; cpy IT "$T"; bsdoff; foldsoff
    ok "a folder with README and Readme in one folder of it: refused before any cp, both named; N and n in two folders are no pair" \
        '[[ $RC == 0 && ${#EP[@]} == 1 && ${EP[0]} == "$S/d" && ${EM[0]} == "holds two names the target cannot keep apart: "* && ${EM[0]} == *README* && ${EM[0]} == *Readme* ]] && tis e f && cont "$T/e/x/N" 1 && cont "$T/e/y/n" 2 && clean' "$WHY"
    IT=("$S/d"); folds; cpy IT "$T"; foldsoff
    if (( WIN )); then ok "… GNU's cp refuses the second itself: placed without it, listed" '[[ ${#EP[@]} == 1 && ${EM[0]} == "copied without 1 entry: "* ]] && clean' "$WHY"; fi
else skip "README and Readme in one folder" "the file system here holds no such two"; fi
if (( LNK )); then
    fx d:d; cs "$S/d"; mkdir "$J/out"; printf KEEP > "$J/out/precious"
    lnk "$J/out/precious" "$S/d/NOTES"; printf content > "$S/d/notes"; fmt_manifest "$S" SB
    if [[ -L $S/d/NOTES && ! -L $S/d/notes ]]; then
        IT=("$S/d"); folds; bsd; cpy IT "$T"; bsdoff; foldsoff
        ok "… a link NOTES and a file notes: refused, what the link names is not written" '[[ ${#EP[@]} == 1 && ${EM[0]} == *"cannot keep apart: "* ]] && cont "$J/out/precious" KEEP && tis && clean' "$WHY"
    else skip "a link NOTES and a file notes" "the file system here holds no such two"; fi
fi
fx d:d d:d/e f:g=1; u1=$'\xd0\x98\xd0\xbc\xd1\x8f'
for x in a a~b .x "$u1" 'b c ' LONGFI~1.TXT longname.text; do printf '%s' "$x" > "$S/d/e/$x"; done
fmt_manifest "$S" SB
all; folds; bsd; cpy IT "$T"; bsdoff; foldsoff
ok "names T is asked about (not ASCII, a ~, a blank at the end) that it keeps apart: copied" '[[ $RC == 0 && ${#EP[@]} == 0 ]] && cont "$T/d/e/$u1" "$u1" && cont "$T/d/e/a~b" "a~b" && clean' "$WHY"
eval "t_pr_$(declare -f fv.fm._cpProbe)"; fv.fm._cpProbe() { return 1; }
rm -rf -- "$T"; mkdir "$T"
folds; bsd; cpy IT "$T"; r1=${#EP[@]} m1=${EM[0]-}; tis && r1+=.; bsdoff
eval "t_cf_$(declare -f fv.fm._cpFold)"; fv.fm._cpFold() { return 0; }
bsd; cpy IT "$T"; bsdoff; foldsoff
unset -f fv.fm._cpFold fv.fm._cpProbe; eval "$(declare -f t_cf_fv.fm._cpFold | sed '1s/t_cf_//')"; eval "$(declare -f t_pr_fv.fm._cpProbe | sed '1s/t_pr_//')"
ok "… where T cannot be asked: the items refused; the folder with such names refused, the file copied" '[[ $r1 == 2. && $m1 == *"could not be checked"* && ${#EP[@]} == 1 && ${EP[0]} == "$S/d" && ${EM[0]} == *"could not all be checked" ]] && tis g && clean' "$r1 $m1 $WHY"
fx f:one/a=1 f:one/b=2
IT=("$S/one/a" "$S/one/b"); eval "t_pr_$(declare -f fv.fm._cpProbe)"
# (a folder where b is there and cannot be made nor found: a link to nothing; one that is gone)
fv.fm._cpProbe() { t_pr_fv.fm._cpProbe || return; rm -rf -- "$REPLY"; }
cpy IT "$T"; r1=${#EP[@]} m1=${EM[0]-}; tis && r1+=.
fv.fm._cpProbe() { t_pr_fv.fm._cpProbe || return; printf x > "$REPLY/b"; }
fv.fm.jobFolds() { return 1; }; cpy IT "$T"; foldsoff
ok "a name that cannot be made where T is asked: refused as not checked; one T has already there: refused as the same name, also where T is said to keep case" \
    '[[ $r1 == 2. && $m1 == *"could not be checked"* && ${#EP[@]} == 1 && ${EP[0]} == "$S/one/b" && ${EM[0]} == *"same name"* ]] && tis a && clean' "$r1 $m1 $WHY"
fx f:dot/a.=1 f:blank/'b '=1 f:tilde/a~b=1 d:utf f:plain/a=1; printf 1 > "$S/utf/$u1"; fmt_manifest "$S" SB
fv.fm._cpProbe() { return 1; }
eval "t_cf_$(declare -f fv.fm._cpFold)"; fv.fm._cpFold() { return 0; }
all; folds; bsd; cpy IT "$T"; bsdoff; foldsoff
ok "a folder with a name that ends in a dot, in a blank, has a ~, is not ASCII: each one is asked about, a plain one not" \
    '[[ "${EP[*]-}" == "$S/blank $S/dot $S/tilde $S/utf" ]] && tis plain && clean' "$WHY"
# (T asked, `a.` is there once a is: what NTFS does)
fx f:d/a=1 f:d/a.=2; IT=("$S/d")
fv.fm._cpProbe() { t_pr_fv.fm._cpProbe || return; printf x > "$REPLY/a."; }
eval "t_nw_$(declare -f fv.fm._cpNw)"
fv.fm._cpNw() { local r=0 p=$__fvmw_ph q=$__fvmw_p; t_nw_fv.fm._cpNw || r=$?; if (( __fvmw_i == 1 && __fvmw_ph == 1 )); then eval "$NWS"; fi; if (( p == 2 && __fvmw_p - q > NWM )); then NWM=$(( __fvmw_p - q )); fi; return "$r"; }
NWM=0 NWS='__fvmw_e=("$S/d" "$S/d/a" "$S/d/a.")'
folds; bsd; cpy IT "$T"; bsdoff
ok "a. and a, one name in T: refused, both named" '[[ ${#EP[@]} == 1 && ${EM[0]} == "holds two names the target cannot keep apart: a and a." ]] && tis && clean' "$WHY"
if (( DANG && LNK )); then
    fx f:d/a=1 f:d/b~=2; IT=("$S/d")
    fv.fm._cpProbe() { t_pr_fv.fm._cpProbe || return; lnk nowhere "$REPLY/b~"; }
    NWS=''; bsd; cpy IT "$T"; bsdoff
    ok "a name that cannot be made and is not there either: refused as not checked, no two names told" '[[ ${#EP[@]} == 1 && ${EM[0]} == *"could not all be checked" ]] && tis && clean' "$WHY"
fi
fx d:d d:d/x d:d/y; : > "$S/d/x/$u1"; : > "$S/d/y/$u1"; fmt_manifest "$S" SB; IT=("$S/d"); PN=0 NWS=''
fv.fm._cpProbe() { t_pr_fv.fm._cpProbe || return; PN=$(( PN + 1 )); if (( PN == 2 )); then printf x > "$REPLY/$u1"; fi; }
bsd; cpy IT "$T"; bsdoff
ok "two folders of an item to ask about: the second one is asked too" '[[ $PN == 2 && ${#EP[@]} == 1 && ${EM[0]} == *"could not all be checked" ]] && tis && clean' "$PN $WHY"
fx d:d; for (( x = 1000; x < 1300; x++ )); do : > "$S/d/$u1$x"; done; fmt_manifest "$S" SB
NWM=0 NWS=''
unset -f fv.fm._cpProbe; eval "$(declare -f t_pr_fv.fm._cpProbe | sed '1s/t_pr_//')"
bsd; cpy IT "$T"; bsdoff; r1="${#EP[@]} $NWM"; same && r1+=.
rm -rf -- "$T"; mkdir "$T"
fv.fm._cpProbe() { t_pr_fv.fm._cpProbe || return; printf x > "$REPLY/$u1"1299; }
NWS="__fvmw_e=(\"\$S/d\" \"\$S/d/$u1\"{1000..1299})"
bsd; cpy IT "$T"; bsdoff; foldsoff
unset -f fv.fm._cpNw fv.fm._cpFold fv.fm._cpProbe; eval "$(declare -f t_nw_fv.fm._cpNw | sed '1s/t_nw_//')"; eval "$(declare -f t_cf_fv.fm._cpFold | sed '1s/t_cf_//')"; eval "$(declare -f t_pr_fv.fm._cpProbe | sed '1s/t_pr_//')"
ok "300 names to ask about: at most 256 a step, copied; the last one there already: refused" '[[ $r1 == "0 256." && ${#EP[@]} == 1 && ${EM[0]} == *"cannot keep apart: "*1299 ]] && tis && clean' "$r1 $WHY"
mkdir "$TMP/nofind"
fmt__which find "$TMP/nofind" || exit 1
printf '#!%s\nif [[ ${!#} == -print0 ]]; then %q "$@"; echo "find: cannot" >&2; exit 1; fi\nexec %q "$@"\n' "$BASH" "$REPLY" "$REPLY" > "$TMP/nofind/find"; chmod +x "$TMP/nofind/find"
fx f:d/a=1 f:g=1
all; folds; bsd; PATH=$TMP/nofind:$PATH; cpy IT "$T"; bsdoff; foldsoff
ok "names that cannot be read whole (find fails): the folder refused, the file copied" '[[ ${#EP[@]} == 1 && ${EP[0]} == "$S/d" && ${EM[0]} == *"could not all be checked" ]] && tis g && clean' "$WHY"
all; folds; bsd; rm -f -- "$T/g"; TICK='if [[ ${__FV_FM_JR[tool]} == find && ${__FV_FM_JR[q]} == 2 ]]; then fv.fm._jcancel; fi'; cpy IT "$T"; TICK=''; bsdoff; foldsoff
ok "cancelled while they are read: nothing copied" '[[ ( $RC == 1 && ${#EP[@]} == 2 && ${EM[0]} == "not copied (cancelled)" ) || ( $RC == 0 && ${#EP[@]} == 0 ) ]] && clean' "$WHY"
if (( WIN )); then
    # (T itself folds here: what it is asked)
    u2=$'\xd0\xb8\xd0\xbc\xd1\x8f'
    fx d:d; cs "$S/d"; printf 1 > "$S/d/$u1"; printf 2 > "$S/d/$u2"; fmt_manifest "$S" SB; IT=("$S/d")
    if two "$S/d"; then bsd; cpy IT "$T"; bsdoff; ok "two names in a folder that differ in case, not ASCII: refused" '[[ ${#EP[@]} == 1 && ${EM[0]} == "holds two names the target cannot keep apart: "* ]] && tis && clean' "$WHY"; fi
    fx d:one d:two d:d; printf LONG > "$S/one/longfilename.txt"; x=$(cygpath -d "$S/one/longfilename.txt"); x=${x##*\\}
    if [[ $x == *'~'* ]]; then
        printf SHORT > "$S/two/$x"; printf SHORT > "$S/d/$x"; printf LONG > "$S/d/longfilename.txt"; printf 1 > "$S/d/aaa"; fmt_manifest "$S" SB
        IT=("$S/one/longfilename.txt" "$S/two/$x"); cpy IT "$T"
        ok "a long name and the short one ($x) T gives it, two items: the second listed, never over the first" '[[ ${#EP[@]} == 1 && ${EP[0]} == "$S/two/$x" && ${EM[0]} == *"same name"* ]] && cont "$T/longfilename.txt" LONG && clean' "$WHY"
        rm -f -- "$T"/*; cs "$T"
        cpy IT "$T"; m="${EP[*]-} ${EM[*]-}"; rm -f -- "$T"/*
        fv.fm.jobFolds() { return 1; }; cpy IT "$T"; foldsoff
        ok "… also into a T that keeps case (NTFS gives it short names all the same)" '[[ $m == "$S/two/$x "*"same name"* && ${#EP[@]} == 1 && ${EP[0]} == "$S/two/$x" ]] && cont "$T/longfilename.txt" LONG && clean' "$m $WHY"
        rm -rf -- "$T"; mkdir "$T"
        IT=("$S/d"); bsd; cpy IT "$T"; bsdoff
        ok "… both in one folder: refused, the two named" '[[ ${#EP[@]} == 1 && ${EM[0]} == *"cannot keep apart: longfilename.txt and $x" ]] && tis && clean' "$WHY"
        mkdir "$TMP/revfind"
        fmt__which find "$TMP/revfind" || exit 1
        printf '#!%s\nif [[ ${!#} != -print0 ]]; then exec %q "$@"; fi\nmapfile -d "" -t a < <(%q "$@"); printf "%%s\\0" "${a[0]}"; for (( i = ${#a[@]} - 1; i; i-- )); do printf "%%s\\0" "${a[i]}"; done\n' "$BASH" "$REPLY" "$REPLY" > "$TMP/revfind/find"; chmod +x "$TMP/revfind/find"
        bsd; PATH=$TMP/revfind:$PATH; cpy IT "$T"; bsdoff
        ok "… and when the folder lists the short one first (FAT: as they were made)" '[[ ${#EP[@]} == 1 && ${EM[0]} == *"cannot keep apart: "* ]] && tis && clean' "$WHY"
    else skip "a long name and its short one" "the file system here gives no short names"; fi
fi

kt_test_section "024: the links' second pass"
if (( LNK && NUL_ )); then
    fx f:file=1 d:dd f:dd/in=1 l:aa'->'file l:dd/lk'->'in l:dd/lk2'->'lk d:zz f:zz/t=1 l:ab'->'zz
    fmt_touch 200102030405.06 "$S/dd"
    all; fbon nolink; cpy IT "$T"; fboff
    ok "links cp could not make (at the top, in a folder, to a link, to a folder): all made, the same targets, no error item" \
        '[[ $RC == 0 && ${#EP[@]} == 0 && -L $T/aa && -L $T/dd/lk && -L $T/dd/lk2 && -L $T/ab ]] && same && clean' "$FMT_DIFF $WHY"
    ok "… and nothing noted: cp's messages about them are no problem any more" '[[ ${#CPN[@]} == 0 ]]'
    ok "… the folder's time kept" '! [[ $T/dd -nt $S/dd || $T/dd -ot $S/dd ]]' "$(ls -ld "$T/dd" "$S/dd")"
    rm -rf -- "$T"; mkdir "$T"
    fbon nolink "cp: failed to preserve something else"; cpy IT "$T"; fboff
    ok "… another message of that cp is still told" '[[ ${#EP[@]} == 0 && ${#CPN[@]} == 1 && ${CPN[0]} == *"something else" ]] && clean' "$WHY"
    fx f:dd/in=1 l:dd/lk'->'./in
    IT=("$S/dd"); fbon nolink; cpy IT "$T"; fboff
    ok "… a target that starts with ./: made as it is, nothing beside the staging folder" '[[ $RC == 0 && ${#EP[@]} == 0 && $(readlink "$T/dd/lk") == "$(readlink "$S/dd/lk")" ]] && tis dd && same && clean' "$WHY [$(ls -A "$T")]"
    fx f:file=1 l:l1'->'file l:l2'->'file
    all; fbon quiet1; cpy IT "$T"; fboff
    ok "two links to one target in a batch that failed, both copied: both placed" '[[ $RC == 0 && ${#EP[@]} == 0 ]] && same && clean' "$WHY"
    fx d:e; cs "$S/e"; mkdir "$J/out"; lnk "$J/out" "$S/e/LK"; lnk "$TMP/cwd" "$S/e/lk"; fmt_manifest "$S" SB
    if (( WIN )) && two "$S/e"; then
        IT=("$S/e"); r=''
        for x in nolink quiet1; do rm -rf -- "$T"; mkdir "$T"; fbon $x; cpy IT "$T"; fboff; r+="${#EP[@]} ${EM[0]-} "; done
        fmt__ls "$J/out"
        ok "links LK and lk, one name in T: one made, the other listed; nothing made in the folder the first names" '[[ $r == "1 copied without 1 entry: "*"1 copied without 1 entry: "* && ${#FMT__HAVE[@]} == 0 ]] && clean' "$r $WHY"
    else skip "links LK and lk, one name in T" "the file system here holds no such two, or T keeps them apart"; fi
    # (every system: another link is at that name by the time of the ln, as LK's is for lk)
    mkdir "$TMP/dupln" "$J/out2"; r=''
    fmt__which ln "$TMP/dupln" || exit 1
    x=$REPLY
    lnk "$J/out2" "$TMP/dup"
    printf '#!%s\nfor d; do :; done\nif [[ $d == */lk ]]; then MSYS=winsymlinks:%s CYGWIN=winsymlinks:%s %q -s -- %q "$d"; fi\nexec %q "$@"\n' "$BASH" "$LKV" "$LKV" "$x" "$J/out2" "$x" > "$TMP/dupln/ln"; chmod +x "$TMP/dupln/ln"
    fx f:d/in=1 l:d/lk'->'in; mkdir "$J/out2"
    IT=("$S/d"); fbon nolink; PATH=$TMP/dupln:$PATH; cpy IT "$T"; fboff
    fmt__ls "$J/out2"
    ok "a link whose name is another link's by then: not made, listed with what ln said; nothing made in the folder that one names" \
        '[[ ${#EP[@]} == 1 && ${EM[0]} == "copied without 1 entry: lk (link to in: "* && ${EM[0]} != *"Windows makes no"* && ${#FMT__HAVE[@]} == 0 ]] && clean' "[${!FMT__HAVE[*]}] $WHY"
    for x in 1 2; do
        fx f:d/in=1 l:d/l1'->'in l:d/l2'->'in l:d/l3'->'l2
        all; LOSE=ln LOSEN=$x; fbon nolink; cpy IT "$T"; fboff
        ok "an ln whose status bash lost ($x of them): that round's links made again, all there, none listed" '[[ $RC == 0 && ${#EP[@]} == 0 && $LOSEN == 0 ]] && same && clean' "left $LOSEN $WHY"
    done
    rm -rf -- "$T"; mkdir "$T"
    LOSE=ln LOSEN=999; fbon nolink; cpy IT "$T"; fboff; x=$(( 999 - LOSEN )); LOSE='' LOSEN=0
    ok "… every one of them: it ends (at most 3 rounds of 3), all listed" '[[ $x -le 9 && ${#EP[@]} == 1 && ${EM[0]} == "copied without 3 entries: "* ]] && clean' "$x $WHY"
    fx f:ro/in=1 l:ro/lk'->'in
    chmod 0555 "$S/ro"; IT=("$S/ro"); fbon nolink; cpy IT "$T"; fboff
    mode "$S/ro"; m1=$REPLY; mode "$T/ro"; m2=$REPLY
    r=0; if [[ ${#EP[@]} == 0 && -L $T/ro/lk ]] && same; then r=made; fi
    # (an elevated Cygwin: -w says yes, so no u+w, and Windows refuses the native link)
    if (( WIN && ! MODES )) && [[ ${#EP[@]} == 1 && ${EM[0]} == "copied without 1 entry: lk (link to in: "?* && ! -L $T/ro/lk && -e $T/ro/in ]]; then r=listed; fi
    ok "… in a 0555 folder: made, or (rights kfm cannot see) listed with why; its mode kept" '[[ $r != 0 && $m1 == "$m2" ]] && clean' "$r $m1 $m2 $WHY"
    if (( DANG )); then
        fx d:e; lnk $'odd\n' "$S/e/lf"; lnk -n "$S/e/dash"; lnk nowhere "$S/top"; fmt_manifest "$S" SB
        all; fbon nolink; cpy IT "$T"; fboff
        ok "… a target that ends in a LF, one with a leading '-', one that is nowhere" '[[ ${#EP[@]} == 0 && $(readlink "$T/e/lf"; printf x) == $'"'odd\n\nx'"' ]] && same && clean' "$FMT_DIFF $WHY"
    fi
    fx f:file=1 l:aa'->'file f:dd/in=1 l:dd/lk'->'in
    mkdir "$TMP/noln"; printf '#!%s\nprintf "ln: failed to create symbolic link: Operation not permitted\\n" >&2\nexit 1\n' "$BASH" > "$TMP/noln/ln"; chmod +x "$TMP/noln/ln"
    all; fbon nolink; PATH=$TMP/noln:$PATH; cpy IT "$T"; fboff
    ok "links that cannot be made: the link itself an error item naming its target, the folder placed without the other; the reason is ln's, not cp's" \
        '[[ $RC == 0 && ${#EP[@]} == 2 && ${EP[0]} == "$S/aa" && ${EM[0]} == "link to file not made: Operation not permitted" && ${EM[1]} == "copied without 1 entry: lk (link to in: Operation not permitted)" ]] && tis dd file && [[ ! -L $T/dd/lk ]] && clean' "$WHY"
else skip "the links' second pass" "no link here, or find writes no NUL-ended targets (macOS, FreeBSD)"; fi

kt_test_section "024: the finish"
fx f:a=mine f:b=2 f:d/x=1
all; fbon late "$T/a"; cpy IT "$T"; fboff
ok "a file that appeared in T during the copy: it stays, the item listed, the rest placed" \
    '[[ $RC == 0 && ${#EP[@]} == 1 && ${EP[0]} == "$S/a" && ${EM[0]} == "appeared in the target during the copy" && -z ${ET[0]} ]] && cont "$T/a" theirs && tis a b d && clean' "$WHY"
rm -rf -- "$T"; mkdir "$T"
fbon real; printf '%s\n' "$T/b" > "$FB/mvmode"; cpy IT "$T"
mapfile -d '' -t LOG < "$FB/mv.log"; fboff
ok "… right before the mv: the same (mv -n)" '[[ ${#EP[@]} == 1 && ${EP[0]} == "$S/b" && ${EM[0]} == "appeared in the target during the copy" ]] && cont "$T/b" theirs && tis a b d && clean' "$WHY"
ok "… its argv: mv -n -- ./.kfm-job-…/NAME… ./" '[[ "${LOG[*]:0:3}" == "@@ -n --" && ${LOG[3]} == ./.kfm-job-*/a && ${LOG[${#LOG[@]} - 1]} == ./ ]]' "${LOG[*]}"
rm -rf -- "$T"; mkdir "$T"
BFIN='printf theirs > "$T/a"'; fbon real; : > "$FB/mvover"; cpy IT "$T"; fboff; rm -f -- "$FB/mvover"
ok "… before the finish: that item is not even given to mv (one that knows no -n)" '[[ ${#EP[@]} == 1 && ${EP[0]} == "$S/a" ]] && cont "$T/a" theirs && tis a b d && clean' "$WHY"
if (( DANG && LNK )); then
    rm -rf -- "$T"; mkdir "$T"
    BFIN='lnk nowhere "$T/a"'; cpy IT "$T"
    ok "… a link to nothing: it stays (not taken for a free name)" '[[ ${#EP[@]} == 1 && ${EP[0]} == "$S/a" && $(readlink "$T/a") == nowhere ]] && clean' "$WHY"
fi
if (( WIN )); then
    rm -rf -- "$T"; mkdir "$T"
    fbon real; : > "$FB/mvonce"; cpy IT "$T"; fboff
    ok "a mv that Windows refuses once (a scanner in the new folder): tried again" '[[ $RC == 0 && ${#EP[@]} == 0 ]] && same && clean' "$WHY"
fi
if (( LNK )); then
    fx f:a=1; mkdir "$J/other"; printf keep > "$J/other/a"
    all; BFIN='mv -- "$__fvmc_s" "$J/was"; lnk "$J/other" "$__fvmc_s"'; cpy IT "$T"
    fmt__ls "$T"; x="${!FMT__HAVE[*]}"
    ok "the staging folder replaced by a link to another folder: nothing taken from that one, a message" '[[ ${#EP[@]} == 1 && ${CPN[0]-} == *"could not be removed"* && $x == .kfm-job-* && $x != *" "* && ${__FV_FM_JR[st]:-idle} == idle ]] && cont "$J/other/a" keep' "[$x] $(ls -A "$J/other")"
    fx f:d/trunc=0123456789; mkdir -p "$J/other/d"; printf keep > "$J/other/d/trunc"
    all; BHERE='mv -- "$__fvmc_s" "$J/was"; lnk "$J/other" "$__fvmc_s"'; fbon half; cpy IT "$T"; fboff
    ok "… before what came out is compared: nothing removed in that one" '[[ ${#EP[@]} == 1 && ! -e $T/d ]] && cont "$J/other/d/trunc" keep' "$(ls -AR "$J/other")"
fi
mkdir "$TMP/nomv"; printf '#!%s\nprintf "mv: cannot move\\n" >&2\nexit 1\n' "$BASH" > "$TMP/nomv/mv"; chmod +x "$TMP/nomv/mv"
fx f:ro/in=1 f:b=1
chmod 0555 "$S/ro"
all; PATH=$TMP/nomv:$PATH0; cpy IT "$T"; PATH=$PATH0
ok "a mv that moves nothing: every item listed, T empty, no staging folder left (a 0555 folder in it)" '[[ $RC == 0 && ${#EP[@]} == 2 && ${EM[0]} == "could not be moved into place" ]] && tis && clean' "$WHY"
if (( MODES )); then
    fmt__which rm "$TMP/nomv" || exit 1
    mkdir "$TMP/rorm"
    {
        printf '#!%s\nREAL=%q\n' "$BASH" "$REPLY"
        cat <<'EOF'
for a; do if [[ $a == */.kfm-job-* && ! -w $a/ro && -d $a/ro ]]; then echo 'rm: Permission denied' >&2; exit 1; fi; done
exec "$REAL" "$@"
EOF
    } > "$TMP/rorm/rm"; chmod +x "$TMP/rorm/rm"
    rm -rf -- "$T"; mkdir "$T"
    PATH=$TMP/rorm:$TMP/nomv:$PATH0; hash -r; cpy IT "$T"; fboff
    ok "… where rm cannot empty such a folder (Linux, the BSDs): its rights given back first" '[[ $RC == 0 && ${#EP[@]} == 2 && ${#CPN[@]} == 0 ]] && tis && clean' "$WHY"
    fx f:ro/in=1 f:b=1
    chmod 0555 "$S/ro"
    all; fbon real; : > "$FB/mvro"; cpy IT "$T"; fboff; rm -f -- "$FB/mvro"
    mode "$T/ro"
    ok "a 0555 folder where such a one cannot be moved to another folder (Linux, the BSDs): placed, its mode kept" '[[ ${#EP[@]} == 0 && $REPLY == dr-xr-xr-x ]] && same && clean' "$REPLY $WHY"
    fx f:r1/in=1 f:r2/in=2 f:r3/in=3
    chmod 0555 "$S/r1" "$S/r2" "$S/r3"
    all; fbon real; : > "$FB/mvro"; cpy IT "$T"; fboff; rm -f -- "$FB/mvro"
    r=''; for x in r1 r2 r3; do mode "$T/$x"; r+="$REPLY "; done
    ok "… three of them: all placed, their modes kept" '[[ ${#EP[@]} == 0 && $r == "dr-xr-xr-x dr-xr-xr-x dr-xr-xr-x " ]] && same && clean' "$r $WHY"
    if (( LNK )); then
        fx f:ro/in=1; mkdir "$J/other"; chmod 0555 "$S/ro"
        relnkc "$J/other" "$T/ro"; all; fbon real; printf 'chmod -R u+w %q; rm -rf -- %q; %s\n' "$T/ro" "$T/ro" "$REPLY" > "$FB/mvpost"; cpy IT "$T"; fboff; rm -f -- "$FB/mvpost"
        mode "$J/other"
        ok "… replaced by a link once placed: no chmod through it" '[[ -L $T/ro && $REPLY == d?w* ]] && clean' "$REPLY $WHY"
        fx f:ro/in=1 d:x; mkdir "$J/v1" "$J/v2" "$J/v2/ro"; lnk "$J/v1" "$J/cur"; chmod 0555 "$S/ro"
        IT=("$S/ro"); HAFTER=2 HCODE='rm -f -- "$J/cur"; lnk "$J/v2" "$J/cur"'; cpy IT "$J/cur"
        mode "$J/v2/ro"; chmod u+w "$J/v1/ro"
        ok "… T retargeted right before the last chmod: none through the new path" '[[ $REPLY == d?w* && ${#CPN[@]} -gt 0 ]]' "$REPLY"
    fi
    fx f:a/in=1 f:b/in=1 f:c/in=1
    chmod 0555 "$S/a" "$S/b" "$S/c"
    all; hold mv 1; cpy IT "$T"; PATH=$PATH0; TICK=''
    mode "$T/a"
    ok "cancelled in the finish, 0555 folders: the one placed has its mode again" '[[ $RC == 3 && ${#EP[@]} == 2 && $REPLY == dr-xr-xr-x ]] && clean' "$REPLY $WHY"
else skip "a 0555 folder's mode after a cancelled finish" "modes are not kept or not honoured here"; fi

kt_test_section "024: the target moved"
# mvt — T renamed and another folder made at its path; MOVED 1 when the OS let it
mvt() { MOVED=0; if mv -- "$T" "$T-old" 2>/dev/null; then mkdir -- "$T"; MOVED=1; fi; }
NOW='SKIP: ENV the OS refused to rename the folder while the job is in it'
movedok() {
    kt_test_start "$1"
    if (( ! MOVED )); then if [[ ${#EP[@]} == 0 ]] && clean; then kt_test_pass "$NOW"; else kt_test_fail "not moved, yet [${EM[*]-}] $WHY"; fi
    elif tis && clean && [[ $RC == 0 && ${#EP[@]} == ${#IT[@]} && ${EM[0]} == *'target folder moved'* && $EHE != *' x '* && ! -e $T-old/a && ! -e $T-old/d ]]; then kt_test_pass ok
    else kt_test_fail "rc $RC EP [${EP[*]-}] EM [${EM[*]-}] CPN [${CPN[*]-}] $WHY t [$(ls -A "$T")] old [$(ls -A "$T-old")]"; fi
}
fx f:d/x=1
IT=("$S/d"); BSCAN=mvt; MOVED=0; cpy IT "$T"
movedok "the target renamed and replaced after the staging folder was made, one folder to copy: nothing in the new one, nothing left in the old"
fx f:d/x=1
IT=("$S/d"); MOVED=0; eval "t_gn_$(declare -f fv.fm._cpGnu)"
fv.fm._cpGnu() { mvt; return 1; }
folds; cpy IT "$T"; foldsoff
unset -f fv.fm._cpGnu; eval "$(declare -f t_gn_fv.fm._cpGnu | sed '1s/t_gn_//')"
movedok "… right before the names in the folder are read (a cp that is not GNU's)"
fx f:a=1 f:b=2
all; __FV_FM_JMN=1; fbon mvt "$T"; cpy IT "$T"; MOVED=0; if [[ -e $FB/.moved ]]; then MOVED=1; fi; fboff; __FV_FM_JMN=$JMN0
movedok "… during the first of two batches"
fx f:a=1 f:d/x=2
all; BFIN=mvt; MOVED=0; cpy IT "$T"
movedok "… before the finish"
FDP0=$__FV_FM_FDP JFD0=$__FV_FM_JFD
fx f:d/x=1
IT=("$S/d"); BSCAN=mvt; MOVED=0; __FV_FM_FDP=$TMP/nofd __FV_FM_JFD=0; cpy IT "$T"; __FV_FM_FDP=$FDP0 __FV_FM_JFD=$JFD0
movedok "… where /dev/fd names no folder (macOS: its path is all that is known): the same, S is not in the new one"
fx f:d/x=1
IT=("$S/d"); BSCAN=mvt; MOVED=0; set -f; cpy IT "$T"; set +f
movedok "… with the caller's set -f: the same"
# (a folder beside T with a staging folder of the same name in it, met first: not T; the jail is T's own folder: what is beside it is outside)
fx f:a=1
IT=("$S/a"); MOVED=0; DECOY=''
BFIN='mvt; if (( MOVED )); then DECOY=$J/a-decoy/${__fvmc_s##*/}; mkdir -p -- "$DECOY"; if [[ -n ${__FV_FM_JR[mfd]} ]]; then mkdir -- "$DECOY/${__FV_FM_JR[mfd]##*/}"; fi; printf keep > "$DECOY/a"; fi'
cpy IT "$T"
if (( MOVED && FDTELLS )); then
    r=0; if cont "$DECOY/a" keep; then r=1; fi; rm -rf -- "$J/a-decoy"
    ok "… beside a folder that holds one of the same name: that one is not touched" '[[ $r == 1 && ${#EP[@]} == 1 ]] && tis && clean' "$r $WHY"
fi
fx f:k/a=1; mkdir "$J/k"; mkdir "$J/k/in"; printf 1 > "$J/k/in/a"
KFM_JAIL=$J/k; IT=("$J/k/in/a"); MOVED=0 KEPT=''
BFIN='if mv -- "$J/k" "$J/k-old" 2>/dev/null; then mkdir -- "$J/k"; MOVED=1 KEPT=$J/k-old/${__fvmc_s##*/}; fi'; cpy IT "$J/k"; KFM_JAIL=$J
if (( MOVED )); then
    r=0; if [[ -d $KEPT ]]; then r=1; fi; rm -rf -- "$J/k-old"
    ok "… T, the jail itself, moved: its new place is outside the jail, nothing removed there" '[[ $r == 1 && ${#EP[@]} == 1 && ${CPN[0]-} == *"moved during the copy" ]] && clean' "$r $WHY"
fi
if (( LNK )); then
    fx f:a=mine f:b=mine2; mkdir "$J/v1" "$J/v2"; printf OLD > "$J/v2/a"; printf OLD > "$J/v2/b"; lnk "$J/v1" "$J/cur"; all
    eval "t_md_$(declare -f fv.fm._cpMode)"
    fv.fm._cpMode() { if [[ -n $SWAP ]]; then eval "$SWAP"; SWAP=''; fi; t_md_fv.fm._cpMode "$@"; }
    SWAP='rm -f -- "$J/cur"; lnk "$J/v2" "$J/cur"'; cpy IT "$J/cur"
    unset -f fv.fm._cpMode; eval "$(declare -f t_md_fv.fm._cpMode | sed '1s/t_md_//')"
    ok "a target link retargeted inside the finish, before the mv, to a folder with the same names: not taken for the copies" '[[ ${#EP[@]} == 2 && ${EM[0]} == *"check it" ]] && cont "$J/v2/a" OLD && clean' "$WHY"
    fx f:a=mine; mkdir "$J/v1" "$J/v2"; printf OLD > "$J/v2/a"; lnk "$J/v1" "$J/cur"; all
    relnkc "$J/v2" "$J/cur"; fbon real; printf '%s\n' "$REPLY" > "$FB/mvpost"; cpy IT "$J/cur"; fboff; rm -f -- "$FB/mvpost"
    ok "… right after it: listed, to be checked; nothing in the new folder" '[[ ${#EP[@]} == 1 && ${EM[0]} == *"check it" ]] && cont "$J/v2/a" OLD && cont "$J/v1/a" mine && clean' "$WHY"
    fx f:a=1 d:real; mkdir "$J/other"; lnk "$T" "$J/way"
    IT=("$S/a"); BFIN='rm -f -- "$J/way"; lnk "$J/other" "$J/way"'; cpy IT "$J/way"
    fmt__ls "$J/other"
    ok "a target named by a link, the link swapped to another folder: nothing in that one" '[[ ${#FMT__HAVE[@]} == 0 && ${#EP[@]} == 1 && ${EM[0]} == *"target folder moved"* ]] && tis && clean' "$WHY [${!FMT__HAVE[*]}]"
fi

kt_test_section "024: cancel and Retry"
fx f:c1=1 f:c2=2 f:c3=3 f:c4=4
printf t > "$T/there"
all
TICK='if [[ ${__FV_FM_JR[q]} == 1 ]]; then fv.fm._jcancel; fi'; cpy IT "$T"; TICK=''
ok "cancelled in the scan: rc 1, all 'not copied (cancelled)', T as it was" '[[ $RC == 1 && ${#EP[@]} == 4 && ${EM[0]} == "not copied (cancelled)" ]] && tis there && clean' "$WHY"
hold cp 2; cpy IT "$T"; TICK=''
ok "cancelled in cp after two items: rc 3, nothing in T, no staging folder, all listed" '[[ $RC == 3 && ${#EP[@]} == 4 && ${EM[0]} == "not copied (cancelled)" && ${EM[3]} == "${EM[0]}" ]] && tis there && clean' "$WHY"
hold mv 2
EERETRY='PATH=$PATH0; TICK=""'
cpy IT "$T"; TICK=''; PATH=$PATH0
ok "cancelled in the finish after two items: those there whole, c3 c4 listed; Retry copies the two" \
    '[[ $RC == 3 && "${EP1[*]-}" == "$S/c3 $S/c4" && ${EM1[0]} == "not copied (cancelled)" && ${#EP[@]} == 0 ]] && tis there c1 c2 c3 c4 && cont "$T/c4" 4 && clean' "EP1 [${EP1[*]-}] $WHY"
rm -f -- "$T"/*; all
BFIN='printf theirs > "$T/c4"'; hold mv 1; cpy IT "$T"; TICK=''; PATH=$PATH0
ok "… and one that appeared in T before it: listed, not taken for a copy placed" '[[ $RC == 3 && "${EP[*]-}" == "$S/c2 $S/c3 $S/c4" && ${EM[2]} == "appeared in the target during the copy" ]] && tis c1 c4 && cont "$T/c4" theirs && clean' "$WHY"
fx f:a=1 f:trunc=0123456789 f:gone=1
IT=("$S/a" "$S/trunc" "$OUTM/keep.txt" "$S/later" "$S/dir/..")
EERETRY='fboff; printf 5 > "$S/later"; KFM_JAIL_=$KFM_JAIL; unset KFM_JAIL'
NOSB=1; fbon half; cpy IT "$T"; fboff; NOSB=''; KFM_JAIL=$J
ok "Retry: the cut file copied now, the one that was gone too; the refused ones listed again, never run (the jail unset meanwhile)" \
    '[[ ${#EP1[@]} == 4 && "${EP[*]-}" == *"$OUTM/keep.txt"* && ${#EP[@]} == 2 ]] && tis a trunc later && cont "$T/trunc" 0123456789 && cont "$T/a" 1' "EP1 [${EP1[*]-}] $WHY"
fx f:trunc=0123456789
IT=("$S/trunc"); EERETRY='fboff'; fbon half; cpy IT "$T" new; fboff
ok "Retry keeps the new name" '[[ ${#EP1[@]} == 1 && ${#EP[@]} == 0 ]] && tis new && cont "$T/new" 0123456789 && clean' "$WHY"
rm -f -- "$T/new"
MOVED=0; EERETRY='fboff; mvt'; fbon half; cpy IT "$T"; fboff
if (( ! FDTELLS )); then skip "Retry after the target was replaced" "/dev/fd does not tell a folder from another at its path (a known limit)"
elif (( MOVED )); then ok "Retry after the target was replaced: refused, nothing in the new folder" '[[ ${#EP[@]} == 1 && ${EM[0]} == *"no longer the one"* ]] && tis && clean' "$WHY"; else skip "Retry after the target was replaced" "the OS refused to rename it"; fi
fx f:trunc=0123456789
IT=("$S/trunc"); EERETRY='fboff; printf theirs > "$T/trunc"'; fbon half; cpy IT "$T"; fboff
ok "Retry when the name is taken by then: an error item, the target untouched" '[[ ${#EP[@]} == 1 && ${EM[0]} == "already exists in the target" ]] && cont "$T/trunc" theirs && clean' "$WHY"

# FM_NOUI=1 in the environment: without the F5 section - mutants.sh over the engine
if [[ -n ${FM_NOUI-} ]]; then fmt_assert_untouched "$TMP/canary"; exit; fi
kt_test_section "024: F5 in kfm (fm_run, the keys, their end)"
# the state after F5 into files, the box's label and default (fv.fm._cpDlg)
# and what it gave, the message boxes (fv.fm._msg)
eval "t_cp_$(declare -f fv.fm._copy)"
fv.fm._copy() {
    t_cp_fv.fm._copy "$@"
    dump "$R/d.1"
    RESULT=''; fv.histlist.historyStr "$__FV_FM_HLC" 0 || :; printf '%s' "$RESULT" > "$R/hist.bin"
    if (( ${#__FV_FM_EP[@]} )); then printf '%s\0' "${__FV_FM_EP[@]}" > "$R/ep.bin"; fi
}
eval "t_cd_$(declare -f fv.fm._cpDlg)"
fv.fm._cpDlg() { local r=0; t_cd_fv.fm._cpDlg "$@" || r=$?; printf '%s\0' "$1" "$2" "$r" "$REPLY" >> "$R/dlg.log"; return "$r"; }
eval "t_ms_$(declare -f fv.fm._msg)"
fv.fm._msg() { printf '%s\0' "$*" >> "$R/msg.log"; t_ms_fv.fm._msg "$@"; }
eval "t_jset_$(declare -f fv.fm._jset)"
fv.fm._jset() { printf '%s\0' "$1$2" >> "$R/jset.log"; t_jset_fv.fm._jset "$@"; }
eval "t_ge_$(declare -f fv.drivers.getEvent)"
fv.drivers.getEvent() {
    if [[ ${__FV_VW_TOPVIEW-} == *fvfmcopy* && ! -e $R/box.out ]]; then cp -- "$FVW_TMP/fm.out" "$R/box.out"; fi
    t_ge_fv.drivers.getEvent "$@"
}
DIRS=("$S" "$T") XP=() DLG=() MSG=() JS=()
kui() {
    rm -f -- "$R"/d.1 "$R"/*.bin "$R"/*.log "$R"/box.out
    fm_keys "$FVW_TMP/k.keys" "$@" || return
    fm_run HOME=/nonexistent -- --fv-keys "$FVW_TMP/k.keys" "${DIRS[@]}"
    XP=() DLG=() MSG=() JS=() DUMP=()
    getd "$R/d.1"
    if [[ -s $R/ep.bin ]]; then mapfile -d '' -t XP < "$R/ep.bin"; fi
    if [[ -f $R/dlg.log ]]; then mapfile -d '' -t DLG < "$R/dlg.log"; fi
    if [[ -f $R/msg.log ]]; then mapfile -d '' -t MSG < "$R/msg.log"; fi
    if [[ -f $R/jset.log ]]; then mapfile -d '' -t JS < "$R/jset.log"; fi
}
st() { REPLY="dlg [${DLG[*]-}] msg [${MSG[*]-}] xp [${XP[*]-}] dump [${DUMP[*]-}] $WHY err [$FM_ERR]"; }
ku() { st; ok "$1" "$2" "$REPLY"; }
fx f:a.txt=1 f:b.txt=2 f:c.txt=3 f:dir/in=4
# rows: .. dir/ a.txt b.txt c.txt
kui down down f5 enter
ku "F5, Enter on a.txt: 'Copy a.txt to:' the other panel's folder, copied; the focus stays, both panels read again" \
    '[[ ${DLG[0]-} == "Copy a.txt to:" && ${DLG[1]-} == "$T" && ${DLG[3]-} == "$T" && ${DUMP[18]-} == a.txt && ${#XP[@]} == 0 && ${#MSG[@]} == 0 ]] && tis a.txt && cont "$T/a.txt" 1 && clean'
if [[ -f $R/box.out ]]; then
    fm_screen "$R/box.out" 80 24
    ok "… the box: the label, the folder in the line, OK and Cancel, the history's arrow" '[[ $FM_SCR == *"Copy a.txt to:"* && $FM_SCR == *OK*Cancel* && $FM_SCR == *"${T:0:20}"* && $FM_SCR == *▐?▌* ]]' "${FM_SCR//|/$'\n'}"
fi
x=0; for f in ${JS[@]+"${JS[@]}"}; do if [[ $f == '0Placing…' ]]; then x=1; fi; done
ku "… the progress box says 'Placing…' in the finish" '[[ $x == 1 ]]'
rm -rf -- "$T"; mkdir "$T"; printf old > "$T/b.txt"
kui down ins ins ins f5 enter enter
ku "dir, a.txt and b.txt marked, b.txt taken in the target: counts in the label; the copied ones unmarked, b.txt still marked, the error list" \
    '[[ ${DLG[0]-} == "Copy 2 files and 1 folder to:" && ${DUMP[8]-} == b.txt && ${DUMP[18]-} == c.txt && "${XP[*]-}" == "$S/b.txt" ]] && tis dir a.txt b.txt && cont "$T/b.txt" old && cont "$T/dir/in" 4 && clean'
rm -rf -- "$T"; mkdir "$T"
eval "t_kp_$(declare -f fv.fm._keep)"; fv.fm._keep() { REPLY=keep; return 0; }
kui down f5 enter
unset -f fv.fm._keep; eval "$(declare -f t_kp_fv.fm._keep | sed '1s/t_kp_//')"
ku "a folder F8 would keep (S7: one the panel's folder is in, by a mount): copied all the same" '[[ ${DLG[0]-} == "Copy dir to:" && ${#XP[@]} == 0 ]] && cont "$T/dir/in" 4 && clean'
kui f5; ku "F5 on '..': no box" '[[ ${#DLG[@]} == 0 && ${#MSG[@]} == 0 ]]'
rm -rf -- "$T"; mkdir "$T"
kui down down f5 raw:$'\e[27u'; n=${DLG[2]-}
kui down down f5 ctrl:y enter
ku "Esc; an emptied line and Enter: nothing" '[[ $n == 1 && ${DLG[2]-} == 1 ]] && tis && clean'
kui down down f5 ctrl:y raw:../t/new.txt enter
ku "a relative path that is no folder: the new name in its folder" '[[ ${#MSG[@]} == 0 && ${#XP[@]} == 0 ]] && tis new.txt && cont "$T/new.txt" 1 && clean'
kui down f5 ctrl:y raw:../t enter
ku "… that is one: into it, dir/in there" '[[ ${#MSG[@]} == 0 ]] && cont "$T/dir/in" 4 && clean'
NOSB=1; kui down down f5 ctrl:y raw:copy.txt enter
ku "a bare name: a copy beside it" '[[ ${#MSG[@]} == 0 && ${#XP[@]} == 0 ]] && cont "$S/copy.txt" 1 && clean'
rm -f -- "$S/copy.txt"; NOSB=''
rm -rf -- "$T"; mkdir "$T"
m=()
kui down down f5 ctrl:y raw:../none/x enter enter; m+=("${MSG[*]-}")
kui down down f5 ctrl:y raw:../t/none/ enter enter; m+=("${MSG[*]-}")
kui down down f5 ctrl:y raw:../t/none/. enter enter; m+=("${MSG[*]-}")
kui down ins ins f5 ctrl:y raw:../t/none enter enter; m+=("${MSG[*]-}")
kui down ins ins f5 ctrl:y raw:c.txt enter enter; m2=${MSG[*]-}
ku "no such folder: under a folder not there, with a trailing / or /., for two items; a file for two: a message, nothing done" \
    '[[ ${m[0]} == *"no such folder"* && ${m[1]} == *"no such folder"* && ${m[2]} == *"no such folder"* && ${m[3]} == *"no such folder"* && $m2 == *"not a folder"* ]] && tis && clean'
kui down down f5 ctrl:y raw:b.txt enter enter
ku "an existing file as the target of one item: an error item, the file untouched" '[[ ${#MSG[@]} == 0 && "${XP[*]-}" == "$S/a.txt" ]] && cont "$S/b.txt" 2 && clean'
if (( WIN )); then
    w=$(cygpath -w "$T")
    kui down down f5 ctrl:y raw:"$w" enter
    ku "a Windows path ($w)" '[[ ${#MSG[@]} == 0 ]] && tis a.txt && clean'
    rm -f -- "$T/a.txt"; kui down down f5 ctrl:y raw:C:rel enter enter
    ku "… drive-relative: refused" '[[ ${MSG[*]-} == *colon* ]] && tis'
fi
T2=$J/t$'\001'x; mkdir -- "$T2"
DIRS=("$S" "$T2"); kui down down f5 enter; DIRS=("$S" "$T")
ku "the other folder's name holds a control character (the line cannot show it): the line left as it came is that folder" '[[ ${#MSG[@]} == 0 && ${DLG[3]-} == "$T2" ]] && cont "$T2/a.txt" 1 && clean'
rm -rf -- "$T2" "$T"; mkdir "$T"
kui down down f5 ctrl:y raw:../t/one enter
H=$(< "$R/hist.bin")
POST='fv.histlist.historyAdd "$__FV_FM_HLC" ../t/two || :'
kui down down f5 down enter enter
POST=''
ku "the history: the text used is kept; Down on the line, Enter takes one" '[[ $H == ../t/one && ${DLG[3]-} == ../t/two ]] && tis one two && clean'

fmt_assert_untouched "$TMP/canary"
chmod -R -- u+rwx "$J" 2>/dev/null
kt_test_log "024_Copy.sh completed"
