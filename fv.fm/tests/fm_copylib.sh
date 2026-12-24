#!/usr/bin/env bash
# fm_copylib.sh — what the copy tests (024_Copy, 025_Conflicts,
# 032_ConflictsLate, 033_ConflictsUi) share, on top of fm_testlib.sh and
# fm_navlib.sh. Not a test file. Source it after fm_init
# and fmn_init. Every fixture is under the test's temp folder: the sources in
# J/s, the target J/t, KFM_JAIL = J (fmt_jail), the canary tree outside the
# jail (checked last by the test), the current folder a scratch one. The fake
# tools FB/cp, FB/mv (fbon MODE [ARG] / fboff), the slow ones (hold TOOL K),
# the seams (TICK, BSCAN, BHERE, BFIN, HAFTER, LOSE, EERETRY), fx, fxt, cpy,
# clean, was, em, no; fmc_ui the F5 tests' part (kui, ku); fmc_mv the move tests'
# part (026, 027: mov, safe, asks, XDEV).

TMP=$FVW_TMP
mkdir -p -- "$TMP/cwd" "$TMP/tmpd" "$TMP/r"
cd "$TMP/cwd" || exit 1
export TMPDIR=$TMP/tmpd
R=$TMP/r
WIN=0
if [[ $OSTYPE == cygwin* || $OSTYPE == msys* ]]; then WIN=1; fi
# FM_MAC=1 in the environment (Linux): the tools as macOS has them, so that a CI runner
# is not the first to see it: a find without -printf, a stat that knows only -f FORMAT, an
# mv without -T and --no-copy (-h: a link at the new name replaced itself), no mount
# table, no fd that tells a folder (026's kfm part left out: FM_NOUI)
if [[ -n ${FM_MAC-} && $OSTYPE == linux* ]]; then
    mkdir -p -- "$TMP/mac"
    for f in find stat mv; do
        fmt__which "$f" "$TMP/mac" || exit 1
        { printf '#!%s\nREAL=%q\n' "$BASH" "$REPLY"; case $f in
        find) printf '%s\n' 'for a; do if [[ $a == -printf ]]; then echo "find: -printf: unknown primary or operator" >&2; exit 1; fi; done; exec "$REAL" "$@"' ;;
        stat) cat <<'EOS'
case "${1-} ${2-}" in
    '-f %d') f=%d ;; '-f %z') f=%s ;;
    '-f %d %i %z %Fm %p|%Fc') f='%d %i %s %.9Y %f|%.9Z' ;;
    *) echo 'usage: stat [-FLnq] [-f format | -l | -r | -s | -x] [-t timefmt] [file ...]' >&2; exit 1 ;;
esac
exec "$REAL" -c "$f" "${@:3}"
EOS
            ;;
        mv) cat <<'EOS'
a=() h=0
while [[ ${1-} == -?* && $1 != -- ]]; do case $1 in -h) h=1 ;; -n | -f | -i | -v) a+=("$1") ;; *) echo "mv: illegal option -- ${1#-}" >&2; exit 64 ;; esac; shift; done
if (( h )) && [[ -L ${!#} ]]; then a+=(-T); fi
exec "$REAL" "${a[@]}" "$@"
EOS
            ;;
        esac; } > "$TMP/mac/$f"
        chmod +x "$TMP/mac/$f"
    done
    PATH=$TMP/mac:$PATH OSTYPE=darwin23 FM_NOUI=1
    hash -r
    __FV_FM_JPF='' __FV_FM_JPV='' __FV_FM_JIF='' __FV_FM_JSF='' __FV_FM_JSD='' __FV_FM_JFD=0 __FV_FM_JSB='' __FV_FM_MNI=/nonexistent __FV_FM_FDP=/nonexistent
fi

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
FDTELLS=0; exec 9<"$TMP/cwd"; if [[ $__FV_FM_FDP/9 -ef $TMP/cwd ]]; then FDTELLS=1; fi; exec 9<&-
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
if [[ -f $FB/mvpre ]]; then c=$(< "$FB/mvpre"); rm -f -- "$FB/mvpre"; eval "$c"; fi
# (as Linux and the BSDs: a folder its owner cannot write is not moved to another, nothing is moved out of one)
if [[ -f $FB/mvro ]]; then for a; do if [[ $a == */?* && -e $a && ! -w ${a%/*} ]]; then printf "mv: cannot move '%s': Permission denied\n" "$a" >&2; exit 1; fi; if [[ $a == */?* && -d $a && ! -w $a ]]; then printf "mv: cannot move '%s': Permission denied\n" "$a" >&2; exit 1; fi; done; fi
if [[ -f $FB/mvover ]]; then shift; exec "$REAL" -f "$@"; fi
if [[ -f $FB/mvpost ]]; then rc=0; c=$(< "$FB/mvpost"); rm -f -- "$FB/mvpost"; "$REAL" "$@" || rc=$?; eval "$c"; exit "$rc"; fi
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
# (nor the unit's probes: fv.fm._mvProbe)
if [[ ${1-} == --version || $* == */.kfm-mv-* ]]; then exec "$REAL" "$@"; fi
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
# cpy ITEMS T [NAME] — RC, the list (EP EM ET), EE, CPN, EH kept (ENG the engine)
ENG=fv.fm.copyItems
RC='' EP=() EM=() ET=() EE=() CPN=() EH=() EP1=() EM1=()
cpy() {
    rm -f -- "$R/ee.log"
    RC=0 EP1=() EM1=()
    "$ENG" "$@" || RC=$?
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

# fxt SPEC… — t filled (fx made it empty); TB its manifest
fxt() {
    local x r
    local -a a=() l=()
    for x; do if [[ $x == l:* ]]; then l+=("${x#l:}"); else a+=("$x"); fi; done
    fmt_tree "$T" ${a[@]+"${a[@]}"}
    r=$?
    for x in ${l[@]+"${l[@]}"}; do lnk "${x#*->}" "$T/${x%%->*}" || r=3; done
    fmt_manifest "$T" TB
    return "$r"
}
# was — t is byte for byte what fxt left
was() { if ! fmt_tree_diff "$T" TB; then WHY="t: $FMT_DIFF"; return 1; fi; }
# em PATH TEXT… — PATH is in the error list, its text holds each TEXT
em() {
    local i p=$1 x
    shift
    for i in ${EP[@]+"${!EP[@]}"}; do
        if [[ ${EP[i]} == "$p" ]]; then for x; do if [[ ${EM[i]} != *"$x"* ]]; then WHY="em[${EM[i]}] no [$x]"; return 1; fi; done; return 0; fi
    done
    WHY="$p not listed"
    return 1
}
no() { ! [[ -e $1 || -L $1 ]]; }

# fmc_mv — the move tests' part: the engine is fv.fm.moveItems, clean leaves
# the sources alone. mov [POLICY [NAME]] moves IT into T;
# safe [CONTENT…]: every file content s had before is still in s or t, whole, and
# every one t had, but those named;
# asks ANSWER…: mov, the questions answered (their texts in ASK); gone NAME…:
# s has none of them. XDEV 1: every item by the copy; RTS the routes fv.fm._mvRoute gave.
# On Linux TMP/fst/fs is what `stat -f -c %t` says of any folder (REAL: what is so), first an ext4's:
# the unit copies a folder on an overlay (a container's), though one made there renames
fmc_mv() {
ENG=fv.fm.moveItems NOSB=1 XDEV='' RTS=() SNS=() SNT=()
if [[ $OSTYPE == linux* ]]; then
    mkdir -p "$TMP/fst"; printf 'ef53\n' > "$TMP/fst/fs"
    fmt__which stat "$TMP/fst" || exit 1
    printf '#!%s\nif [[ "$1 $2 $3" == "-f -c %%t" ]]; then t=$(< %q); if [[ $t != REAL ]]; then printf "%%s\\n" "$t"; exit; fi; fi\nexec %q "$@"\n' "$BASH" "$TMP/fst/fs" "$REPLY" > "$TMP/fst/stat"
    chmod +x "$TMP/fst/stat"
    PATH0=$TMP/fst:$PATH0 PATH=$TMP/fst:$PATH; hash -r
fi
eval "t_rt_$(declare -f fv.fm._mvRoute)"
eval "t_xs_$(declare -f fv.fm._cfStat)"
fv.fm._mvRoute() {
    local r=0 XR=$XDEV
    t_rt_fv.fm._mvRoute "$@" || r=$?
    RTS=(${__fvmc_rt[@]+"${__fvmc_rt[@]}"})
    return "$r"
}
# (XDEV: the first path fv.fm._mvRoute asks about, T, is on a device of its own)
fv.fm._cfStat() {
    local r=0 xq
    t_xs_fv.fm._cfStat "$@" || r=$?
    if [[ -n ${XR-} ]]; then XR='' xq="$2[0]"; if [[ -n ${!xq-} ]]; then printf -v "$xq" '9%s' "${!xq}"; fi; fi
    return "$r"
}
wass() { if ! fmt_tree_diff "$S" SB; then WHY="s: $FMT_DIFF"; return 1; fi; }
# fcs DIR… — FCS the contents of the files there
fcs() {
    local f c
    local -a a=()
    FCS=()
    mapfile -d '' -t a < <(find "$@" -type d -name '.kfm-*' -prune -o -type f -print0 2>/dev/null)
    for f in ${a[@]+"${a[@]}"}; do c=''; { IFS= read -r -d '' c < "$f"; } 2>/dev/null; FCS+=("$c"); done
}
snap() { fcs "$S"; SNS=(${FCS[@]+"${FCS[@]}"}); fcs "$T"; SNT=(${FCS[@]+"${FCS[@]}"}); }
safe() {
    local c
    local -A h=() o=()
    for c; do o["k$c"]=1; done
    fcs "$S" "$T"
    for c in ${FCS[@]+"${FCS[@]}"}; do h["k$c"]=1; done
    for c in ${SNS[@]+"${SNS[@]}"}; do if [[ -z ${h["k$c"]-} ]]; then WHY="LOST from s: $c"; return 1; fi; done
    for c in ${SNT[@]+"${SNT[@]}"}; do if [[ -z ${h["k$c"]-}${o["k$c"]-} ]]; then WHY="LOST from t: $c"; return 1; fi; done
    clean
}
mov() { snap; cpy IT "$T" "${2-}" '' "${1-}"; }
gone() { local n; for n; do if ! no "$S/$n"; then WHY="s has $n"; return 1; fi; done; }
UIF='' ANS=() ASK=()
eval "t_cd_$(declare -f fv.fm._cfDlg)"
eval "t_ui_$(declare -f fv.fm._ui)"
eval "t_mg_$(declare -f fv.fm._msg)"
fv.fm._ui() { [[ -n $UIF ]] || t_ui_fv.fm._ui; }
fv.fm._msg() { if [[ -z $UIF ]]; then t_mg_fv.fm._msg "$@"; fi; }
fv.fm._cfDlg() {
    if [[ -z $UIF ]]; then t_cd_fv.fm._cfDlg "$@"; return; fi
    ASK+=("$*") REPLY=${ANS[0]-}
    ANS=("${ANS[@]:1}")
}
asks() { UIF=1 ASK=() ANS=("$@"); mov; UIF=''; }
}

# fmc_ui — the F5 tests' part (fm_run, the keys, their end): kui KEYS…, ku NAME CODE
fmc_ui() {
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
    # (the keys come all at once: none while a job's box is up, which would take those for the question after it)
    if [[ ${__FV_VW_TOPVIEW-} == *__fvfmjob ]]; then fv.drivers.clearEvent; RESULT=evNothing; return 0; fi
    t_ge_fv.drivers.getEvent "$@"
}
DIRS=("$S" "$T") XP=() DLG=() MSG=() JS=()
kui() {
    RC='' EP=() EM=() ET=() CPN=()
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
}
