#!/usr/bin/env bash
# 020_Mkdir.sh - F7 mkdir and F8's confirmation dialogs (stage 14; PLAN §6.1,
# §6.2 S1 S7 S8 S10, §6.9, X10, Q10), headless through fm_run with the unit
# loaded in this shell (mutants.sh reaches every assertion). The first test
# file that writes: every fixture is under the test's temp folder, KFM_JAIL
# is the fixture folder (fmt_jail) for every test that writes, the current
# folder is a scratch one, and the canary tree outside the jail is checked
# last (fmt_assert_untouched).
#   * fv.fm._mkd called directly: a plain name, a space, a leading `-`, UTF-8,
#     a newline, glob characters (the odd names this file system keeps), the
#     chain a/b/c, a doubled and a trailing `/`, an absolute path inside the
#     jail; a name with a `.` or `..` component refused, nothing made; an
#     absolute path outside the jail, a path through a link out of it (the
#     deepest folder that exists is the link), KFM_JAIL unset allowed, a bad
#     KFM_JAIL refused; a folder that exists, a file, a dangling link; a
#     parent that is a file (the tool's message: sanitized, last `: ` part);
#     a read-only parent where the OS honours it; the one fork: `mkdir -p --
#     PATH` with LC_ALL=C whatever LC_ALL is, stdin /dev/null; fv.fm._nm;
#   * F7 through the keys: the input box (empty at the start), the new
#     folder focused in the active panel (the first component of the name),
#     both panels read again, marks kept, Esc / empty / Cancel: nothing, the
#     error boxes' words, an absolute name, the other panel active;
#   * F8's questions (no engine): fv.fm._targets (the marks, else the focus,
#     `..` never, S7's entries left out), fv.fm._full (no fork), the box
#     texts (one name, counts), No the default (Enter), Y / N / Esc, a
#     second box for a non-empty real folder (Yes, No = skipped, Esc =
#     everything), a link to a folder asked once, a long and an odd name
#     sanitized and cut; Yes hands the confirmed entries to the engine
#     (fv.fm.delItems, stubbed here: 023_Delete tests it) as paths, with
#     their kinds and the folder held open, and the tree stays byte for
#     byte what it was; the key bar's items.
# Links: a native one (nativestrict), else the runtime's own, else on the
# Windows runtimes a junction; none: SKIP: ENV with the reason.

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
mkdir -p -- "$TMP/cwd"
cd "$TMP/cwd" || exit 1
WIN=0
if [[ $OSTYPE == cygwin* || $OSTYPE == msys* ]]; then WIN=1; fi
K_ESC=raw:$'\e[27u'

# ---- what a run records: the message boxes, the questions, the end state ----
# (a wrapper in this shell: the run's subshell has it; each is appended to a file)
eval "t_msg_$(declare -f fv.fm._msg)"
fv.fm._msg() { local t; printf -v t "$1" "${@:2}"; printf '%s\0' "$t" >> "$TMP/msg.log"; t_msg_fv.fm._msg "$@"; }
eval "t_ask_$(declare -f fv.fm._ask)"
fv.fm._ask() { local r=0; t_ask_fv.fm._ask "$@" || r=$?; printf '%s\0%s\0%s\0' "$1" "$2" "$r" >> "$TMP/ask.log"; return "$r"; }
# the questions' boxes are snapshotted too (one at a time: a box that follows
# another of the same name is a new one)
eval "t_ev_$(declare -f fv.views.execView)"
fv.views.execView() { fmn_seen=''; t_ev_fv.views.execView "$@"; }
# S7's entries: PROT = a glob; the entries of that name are kept
PROT=''
eval "t_kp_$(declare -f fv.fm._keep)"
fv.fm._keep() {
    local -n t_nm=__FMFV_${1}_name
    if [[ -n $PROT && ${t_nm[$2]-} == $PROT ]]; then REPLY=keep; return 0; fi
    t_kp_fv.fm._keep "$@"
}
HK[kbF12]='dump "$TMP/d.1"; printf "%s\0" "${__FMFV_0_dn[@]}" > "$TMP/n0.bin"; printf "%s\0" "${__FMFV_1_dn[@]}" > "$TMP/n1.bin"'
HK[kbF11]='fv.fm._focus 0 "$FNAME"'
FNAME=''
typ() { local i; for (( i = 0; i < ${#1}; i++ )); do KEYS+=("raw:${1:i:1}"); done; }

# the engine stubbed (stage 17; 023 tests it): its call into del.log — REF
# (/dev/fd/N: the folder held open, F8's; the path where that cannot be),
# then PATH KIND per item; it deletes nothing
fv.fm.delItems() {
    local -n t_di=$1 t_dk=$3
    local t_i
    printf '%s\0' "$2" >> "$TMP/del.log"
    for t_i in "${!t_di[@]}"; do printf '%s\0%s\0' "${t_di[t_i]}" "${t_dk[t_i]-}" >> "$TMP/del.log"; done
    if [[ $2 == /dev/fd/* ]] && tjob.heldPath "${t_di[0]%/*}" "$2"; then printf '%s\0' held >> "$TMP/del.log"; fi
}
MSG=() ASK=() N0=() N1=() DEL=()
# ui KEY... — a run on DIRS (F10 added): DUMP (the state at the F12 key),
# N0 / N1 the names of the two panels then, MSG the text of every message
# box, ASK the questions: TITLE TEXT RC, RC 0 Yes, 1 No, 2 Esc; DEL the
# engine's call (REF PATH KIND …, then `held` when REF is /dev/fd/N and holds
# the first path's folder: tjob.heldPath — -ef, or on macOS its physical path)
ui() {
    rm -f -- "$TMP"/d.1 "$TMP"/n0.bin "$TMP"/n1.bin "$TMP"/msg.log "$TMP"/ask.log "$TMP"/del.log
    go "$@"
    DUMP=()
    if [[ -f $TMP/d.1 ]]; then getd "$TMP/d.1"; fi
    MSG=() ASK=() N0=() N1=()
    if [[ -f $TMP/msg.log ]]; then mapfile -d '' -t MSG < "$TMP/msg.log"; fi
    if [[ -f $TMP/ask.log ]]; then mapfile -d '' -t ASK < "$TMP/ask.log"; fi
    if [[ -f $TMP/n0.bin ]]; then mapfile -d '' -t N0 < "$TMP/n0.bin"; fi
    if [[ -f $TMP/n1.bin ]]; then mapfile -d '' -t N1 < "$TMP/n1.bin"; fi
    DEL=()
    if [[ -f $TMP/del.log ]]; then mapfile -d '' -t DEL < "$TMP/del.log"; fi
}
ok() { kt_test_start "$1"; if eval "$2"; then kt_test_pass ok; else kt_test_fail "$2 [REPLY=$REPLY] msg [${MSG[*]}] ask [${ASK[*]}] rc [$FM_RC] err [$FM_ERR]"; fi; }
# inl ARRAY WORD — rc 0 when WORD is an element
inl() { local -n a=$1; local x; for x in ${a[@]+"${a[@]}"}; do if [[ $x == "$2" ]]; then return 0; fi; done; return 1; }
# cnt DIR — REPLY = the entries in DIR (dot names too)
cnt() { local f; REPLY=0; fmt__gl; for f in "$1"/*; do REPLY=$(( REPLY + 1 )); done; fmt__gl_off; }
# idx N NAME — REPLY = NAME's entry index in panel N ('' and rc 1: none)
idx() {
    local -n a=__FMFV_${1}_name
    local i
    REPLY=''
    for i in "${!a[@]}"; do if [[ ${a[i]} == "$2" ]]; then REPLY=$i; return 0; fi; done
    return 1
}
declare -A LK=()
# mkl LINK TARGET — a link at LINK to the folder TARGET (absolute): native
# (nativestrict), else the runtime's own kind, else on the Windows runtimes a
# junction. rc 1: none could be made (a deep copy a runtime made is removed)
mkl() {
    local c a b
    fmt__under "$1" || return 2
    if MSYS=winsymlinks:nativestrict CYGWIN=winsymlinks:nativestrict ln -s -- "$2" "$1" 2>/dev/null && [[ -L $1 ]]; then LK[$1]=native; return 0; fi
    if [[ -e $1 && ! -L $1 ]]; then rm -rf -- "$1"; fi
    if env -u MSYS -u CYGWIN ln -s -- "$2" "$1" 2>/dev/null && [[ -L $1 ]]; then LK[$1]=own; return 0; fi
    if [[ -e $1 && ! -L $1 ]]; then rm -rf -- "$1"; fi
    (( WIN )) && type -P cygpath >/dev/null || return 1
    c=$(cygpath -u "${SYSTEMROOT:-C:/Windows}")/System32/cmd.exe a=$(cygpath -w "$1") b=$(cygpath -w "$2")
    [[ -x $c && $a != *' '* && $b != *' '* ]] || return 1
    MSYS2_ARG_CONV_EXCL='*' "$c" /c "mklink /J $a $b" >/dev/null 2>&1 </dev/null
    if [[ -L $1 ]]; then LK[$1]=junction; return 0; fi
    return 1
}
NOLINK='SKIP: ENV no link could be made here (nativestrict refused, no own kind, no junction)'

# ---- fixtures ----
fmt_jail "$TMP/j" "$TMP/canary" || exit 1
J=$KFM_JAIL
O=$TMP/o
fmt_tree "$O" d:x f:f >/dev/null
fmt_manifest "$O" OB
# fx — the fixture folder J: .. | empty/ full/ sub/ | a.txt b.txt c.txt
fx() {
    fm_mk "$J" a.txt b.txt c.txt empty/ full/ sub/ || return
    : > "$J/full/in.txt"
    : > "$J/sub/s.txt"
    fmt_manifest "$J" M0
}
# same TITLE — J is as fx left it
same() { fmt_same_tree "$J" M0 "$1"; }
# out TITLE — the folder outside the jail is as it was
out() { fmt_same_tree "$O" OB "$1"; }
DIRS=("$J" "$J")
RUNENV=()

kt_test_section "020: fv.fm._rows"
r=()
for a in 2 1 0; do fv.fm._rows "ab cd" "$a"; r+=("$REPLY"); done
fv.fm._rows $'one two\n\nthree' 20; r+=("$REPLY")
ok "the rows of a wrapped text; a width under 2 counts as 2 (it ends: at 1 a word never did)" '[[ ${r[*]} == "4 4 4 3" ]]'

kt_test_section "020: fv.fm._nm"
kt_test_start "a plain name as it is; an ESC, a newline and a TAB each '?'; trailing blanks dropped"
fv.fm._nm 'plain.txt' 20; a=$REPLY
fv.fm._nm $'a\e[31mb' 20; b=$REPLY
fv.fm._nm $'a\nb\tc' 20; c=$REPLY
fv.fm._nm 'x   ' 20; d=$REPLY
if [[ $a == plain.txt && $b == 'a?[31mb' && $c == 'a?b?c' && $d == x ]]; then kt_test_pass ok; else kt_test_fail "[$a] [$b] [$c] [$d]"; fi
kt_test_start "a name that fits W is not cut, one cell more is: W - 1 cells and an ellipsis"
fv.fm._nm 0123456789 10; a=$REPLY
fv.fm._nm 01234567890 10; b=$REPLY
fv.fm._nm 'ab日本語cd' 6; c=$REPLY
if [[ $a == 0123456789 && $b == 012345678… && $c == 'ab日…' ]]; then kt_test_pass ok; else kt_test_fail "[$a] [$b] [$c]"; fi

kt_test_section "020: fv.fm._mkd (S1, S8, S10), called directly"
fx
__FV_FM_D[0]=$J
kt_test_start "a plain name: made in the panel's folder, REPLY = its path, rc 0, nothing else changed"
fv.fm._mkd 0 plain; rc=$?; r=$REPLY
cnt "$J"
if [[ $rc == 0 && $r == "$J/plain" && -d $J/plain && $REPLY == 7 ]]; then kt_test_pass ok; else kt_test_fail "rc $rc [$r] count $REPLY"; fi
kt_test_start "a space, a leading '-', UTF-8, glob characters: each name made as it is"
U=$'\xc3\xbcn\xc3\xaf-\xd0\xb8\xd0\xbc\xd1\x8f'
bad=''
for n in 'with space' '-leading dash' '-' "$U" 'glob*?[x]' '~tilde' '$(touch PWNED)'; do
    fv.fm._mkd 0 "$n"; rc=$?
    if ! [[ $rc == 0 && -d $J/$n ]]; then bad+=" [$n]rc$rc:$REPLY"; fi
done
if [[ -z $bad && ! -e $J/PWNED && ! -e $PWD/PWNED ]]; then kt_test_pass ok; else kt_test_fail "$bad"; fi
kt_test_start "a newline, a TAB, an ESC, a trailing space (where this file system keeps them)"
fmt_oddnames "$TMP/oddprobe"
bad='' k=0
for n in "${FMT_ODD[@]}"; do
    case $n in $'new\nline'|$'tab\there'|$'esc\e[31mseq'|'trailing space '|$'bad\xffbyte') ;; *) continue ;; esac
    k=$(( k + 1 ))
    fv.fm._mkd 0 "$n"; rc=$?
    if ! [[ $rc == 0 && -d $J/$n && $REPLY == "$J/$n" ]]; then bad+=" [${n//[[:cntrl:]]/?}]rc$rc"; fi
done
if (( k == 0 )); then kt_test_pass "SKIP: ENV this file system keeps none of those names"
elif [[ -z $bad ]]; then kt_test_pass "ok ($k names)"; else kt_test_fail "$bad"; fi
fx
kt_test_start "a/b/c makes the chain; a doubled and a trailing '/' are one"
fv.fm._mkd 0 a/b/c; rc=$?; r=$REPLY
fv.fm._mkd 0 'x//y/'; rc2=$?; r2=$REPLY
if [[ $rc == 0 && $rc2 == 0 && $r == "$J/a/b/c" && $r2 == "$J/x/y" && -d $J/a/b/c && -d $J/x/y ]]; then kt_test_pass ok; else kt_test_fail "$rc $rc2 [$r] [$r2]"; fi
kt_test_start "an absolute path inside the jail is taken as it is (the panel's folder does not matter)"
__FV_FM_D[0]=$J/sub
fv.fm._mkd 0 "$J/abs/deep"; rc=$?; r=$REPLY
__FV_FM_D[0]=$J
if [[ $rc == 0 && $r == "$J/abs/deep" && -d $J/abs/deep && ! -e $J/sub/abs ]]; then kt_test_pass ok; else kt_test_fail "$rc [$r]"; fi
kt_test_start "the panel's folder is the join's: a relative name in another panel's folder"
__FV_FM_D[1]=$J/sub
fv.fm._mkd 1 inner; rc=$?
if [[ $rc == 0 && -d $J/sub/inner && ! -e $J/inner ]]; then kt_test_pass ok; else kt_test_fail "$rc"; fi
fx
kt_test_start "a . or .. component is refused (nothing made, even a/b): .. . a/.. ../a a/./b ./a a/. a/b/../c"
fmt_manifest "$J" B1
bad=''
for n in .. . a/.. ../a a/./b ./a a/. a/b/../c "$J/.." "$J/a/../b"; do
    fv.fm._mkd 0 "$n"; rc=$?
    if ! [[ $rc == 1 && $REPLY == *'"."'*'".."'* ]]; then bad+=" [$n]rc$rc:$REPLY"; fi
done
if [[ -z $bad ]] && fmt_tree_diff "$J" B1 && [[ ! -e $TMP/a && ! -e $TMP/b ]]; then kt_test_pass ok; else kt_test_fail "$bad $FMT_DIFF"; fi
if (( WIN )); then
    kt_test_start "the Windows runtimes: a\\..\\b is refused too, a\\b is the chain a/b"
    fv.fm._mkd 0 'a\..\b'; rc=$?
    fv.fm._mkd 0 'wa\wb'; rc2=$?
    if [[ $rc == 1 && $rc2 == 0 && -d $J/wa/wb ]]; then kt_test_pass ok; else kt_test_fail "$rc $rc2"; fi
fi
kt_test_start "an empty name: refused"
fv.fm._mkd 0 ''; rc=$?
if [[ $rc == 1 && $REPLY == *empty* ]]; then kt_test_pass ok; else kt_test_fail "$rc [$REPLY]"; fi
kt_test_start "an absolute path outside the jail (the folder that exists is outside): refused, nothing made"
fv.fm._mkd 0 "$O/new"; rc=$?; r=$REPLY
fv.fm._mkd 0 "$O/new/a/b"; rc2=$?
fv.fm._mkd 0 "$TMP/canary/new"; rc3=$?
if [[ $rc == 1 && $rc2 == 1 && $rc3 == 1 && $r == *outside*jail* && ! -e $O/new && ! -e $TMP/canary/new ]]; then kt_test_pass ok; else kt_test_fail "$rc $rc2 $rc3 [$r]"; fi
out "… the folder outside is as it was"
kt_test_start "a sibling whose name starts with the jail's name is outside"
mkdir -p -- "$J-sibling"
fv.fm._mkd 0 "$J-sibling/new"; rc=$?
if [[ $rc == 1 && ! -e $J-sibling/new ]]; then kt_test_pass ok; else kt_test_fail "$rc [$REPLY]"; fi
rm -rf -- "$J-sibling"
kt_test_start "through a link that points out of the jail: refused, and what it points to is untouched"
if mkl "$J/out" "$O"; then
    fv.fm._mkd 0 out/new; rc=$?; r=$REPLY
    fv.fm._mkd 0 out/a/b/c; rc2=$?
    fv.fm._mkd 0 out; rc3=$?; r3=$REPLY
    if [[ $rc == 1 && $rc2 == 1 && $r == *outside*jail* && ! -e $O/new && ! -e $O/a && $rc3 == 1 && $r3 == *exists* ]]; then kt_test_pass ok; else kt_test_fail "$rc $rc2 [$r] $rc3 [$r3]"; fi
    out "… the link's target is as it was"
    rm -f -- "$J/out"
    if [[ -e $J/out ]]; then rmdir -- "$J/out" 2>/dev/null || :; fi
else kt_test_pass "$NOLINK"; fi
kt_test_start "a link inside the jail to a folder inside it: the new folder is made in the target"
if mkl "$J/inl" "$J/full"; then
    fv.fm._mkd 0 inl/made; rc=$?
    if [[ $rc == 0 && -d $J/full/made ]]; then kt_test_pass ok; else kt_test_fail "$rc [$REPLY]"; fi
    rm -rf -- "$J/full/made"
    rm -f -- "$J/inl"
    if [[ -e $J/inl ]]; then rmdir -- "$J/inl" 2>/dev/null || :; fi
else kt_test_pass "$NOLINK"; fi
kt_test_start "KFM_JAIL unset: allowed anywhere (here in the fixture's other folder); empty, relative, missing: refused"
fmt_unjail
fv.fm._mkd 0 "$O/free"; rc=$?
rmdir -- "$O/free" 2>/dev/null || :
KFM_JAIL=''; fv.fm._mkd 0 "$J/e1"; rc1=$?
KFM_JAIL=rel/jail; fv.fm._mkd 0 "$J/e2"; rc2=$?
KFM_JAIL=$TMP/nojail; fv.fm._mkd 0 "$J/e3"; rc3=$?; r3=$REPLY
fmt_jail "$J" >/dev/null
if [[ $rc == 0 && $rc1 == 1 && $rc2 == 1 && $rc3 == 1 && $r3 == *KFM_JAIL* && ! -e $J/e1 && ! -e $J/e2 && ! -e $J/e3 && $KFM_JAIL == "$J" ]]; then kt_test_pass ok; else kt_test_fail "$rc $rc1 $rc2 $rc3 [$r3]"; fi
out "… the folder outside is as it was"
fx
kt_test_start "a folder that exists: refused, 'it already exists'; a file, a link to a file, a link to nothing: 'a file of that name already exists'"
fv.fm._mkd 0 sub; rc=$?; r=$REPLY
fv.fm._mkd 0 a.txt; rc2=$?; r2=$REPLY
fv.fm._mkd 0 "$J/sub/"; rc3=$?
fv.fm._mkd 0 full/in.txt; rc4=$?; r4=$REPLY
if [[ $rc == 1 && $r == *'already exists' && $rc2 == 1 && $r2 == 'a file of that name already exists' && $rc3 == 1 && $rc4 == 1 && $r4 == 'a file of that name already exists' ]]; then kt_test_pass ok; else kt_test_fail "$rc [$r] $rc2 [$r2] $rc3 $rc4 [$r4]"; fi
same "… and the tree is as it was"
mkdir -p -- "$TMP/gone"
if mkl "$J/dangle" "$TMP/gone" && rmdir -- "$TMP/gone" 2>/dev/null && [[ -L $J/dangle && ! -e $J/dangle ]]; then
    kt_test_start "a link to nothing: 'a file of that name already exists', nothing written through it"
    fv.fm._mkd 0 dangle; rc=$?; r=$REPLY
    fv.fm._mkd 0 dangle/x; rc2=$?
    if [[ $rc == 1 && $r == 'a file of that name already exists' && $rc2 == 1 && ! -e $TMP/gone ]]; then kt_test_pass ok; else kt_test_fail "$rc [$r] $rc2"; fi
    rm -rf -- "$J/dangle"
else rmdir -- "$TMP/gone" 2>/dev/null; rm -rf -- "$J/dangle"; kt_test_start "a link to nothing"; kt_test_pass "$NOLINK"; fi
fx
kt_test_start "the parent is a file: mkdir's own message (last ': ' part), sanitized, nothing made"
fv.fm._mkd 0 a.txt/x; rc=$?; r=$REPLY
fv.fm._mkd 0 a.txt/x/y/z; rc2=$?
if [[ $rc == 1 && $rc2 == 1 && -n $r && $r != *mkdir* && $r != *"$J"* && $r != *[[:cntrl:]]* ]]; then kt_test_pass "ok [$r]"; else kt_test_fail "$rc $rc2 [$r]"; fi
same "… the tree is as it was"
kt_test_start "a read-only parent: refused with the tool's message (a file system that ignores the mode: SKIP: ENV)"
mkdir -p -- "$J/ro"
chmod a-w "$J/ro" 2>/dev/null
if mkdir -- "$J/ro/probe" 2>/dev/null; then
    rmdir -- "$J/ro/probe"
    kt_test_pass "SKIP: ENV this OS or user (root?) writes into a read-only folder"
else
    fv.fm._mkd 0 ro/new; rc=$?; r=$REPLY
    if [[ $rc == 1 && -n $r && ! -e $J/ro/new && $r != *mkdir* ]]; then kt_test_pass "ok [$r]"; else kt_test_fail "$rc [$r]"; fi
fi
chmod u+w "$J/ro" 2>/dev/null
rmdir -- "$J/ro"
fx
kt_test_start "the one fork: 'mkdir -p -- PATH' once, LC_ALL=C whatever LC_ALL is, stdin /dev/null, after the checks"
SH=$TMP/shim
mkdir -p -- "$SH"
real=$(type -P mkdir)
{
    printf '#!%s\n' "$BASH"
    printf 'REAL=%q\n' "$real"
    cat <<'EOF'
rc=0; read -r -t 1 -n 1 x || rc=$?
printf '%s\0' "LC_ALL=${LC_ALL-unset}" "stdin=$rc" "$@" '@@END@@' >> "$SHIMLOG"
exec "$REAL" "$@"
EOF
} > "$SH/mkdir"
chmod +x "$SH/mkdir"
SHIMLOG=$TMP/shim.log
export SHIMLOG
: > "$SHIMLOG"
oldpath=$PATH oldlc=${LC_ALL-}
PATH=$SH:$PATH LC_ALL=C.UTF-8
export LC_ALL
printf 'x' > "$TMP/stdin.dat"
fv.fm._mkd 0 'new one' < "$TMP/stdin.dat"; rc=$?
fv.fm._mkd 0 sub; rc2=$?
fv.fm._mkd 0 "$O/new"; rc3=$?
PATH=$oldpath
if [[ -n $oldlc ]]; then LC_ALL=$oldlc; else unset LC_ALL; fi
mapfile -d '' -t L < "$SHIMLOG"
if [[ $rc == 0 && $rc2 == 1 && $rc3 == 1 && ${#L[@]} == 6 && ${L[0]} == LC_ALL=C && ${L[1]} == stdin=1 && ${L[2]} == -p && ${L[3]} == -- && ${L[4]} == "$J/new one" && ${L[5]} == @@END@@ ]]; then
    kt_test_pass ok
else kt_test_fail "$rc $rc2 $rc3 [${L[*]}]"; fi
kt_test_start "… also with a readonly LC_ALL (the child gets C: env, not an assignment)"
: > "$SHIMLOG"
(
    readonly LC_ALL=C.UTF-8
    PATH=$SH:$PATH
    fv.fm._mkd 0 ro2; echo "$?" > "$TMP/ro.rc"
)
mapfile -d '' -t L < "$SHIMLOG"
read -r rc < "$TMP/ro.rc"
if [[ $rc == 0 && ${L[0]-} == LC_ALL=C && ${L[4]-} == "$J/ro2" && -d $J/ro2 ]]; then kt_test_pass ok; else kt_test_fail "$rc [${L[*]}]"; fi
kt_test_start "a failing mkdir: its first line, last ': ' part, control characters made '?', cut to fit; a silent one: 'mkdir failed, status N'"
SH2=$TMP/shim2
mkdir -p -- "$SH2"
{
    printf '#!%s\n' "$BASH"
    cat <<'EOF'
case $3 in
    *silent) exit 3 ;;
    *long) printf 'mkdir: cannot create directory: %s\nsecond line\n' "$(printf 'w%.0s' {1..120})"; exit 1 ;;
esac
printf 'mkdir: cannot create directory: \033[31mbad\nsecond line\n'
exit 1
EOF
} > "$SH2/mkdir"
chmod +x "$SH2/mkdir"
(
    PATH=$SH2:$PATH
    fv.fm._mkd 0 fails; echo "$? $REPLY" > "$TMP/fail1.txt"
    fv.fm._mkd 0 a-silent; echo "$? $REPLY" > "$TMP/fail2.txt"
    fv.fm._mkd 0 a-long; echo "$? $REPLY" > "$TMP/fail3.txt"
)
read -r -d '' f1 < "$TMP/fail1.txt"; read -r -d '' f2 < "$TMP/fail2.txt"; read -r -d '' f3 < "$TMP/fail3.txt"
f1=${f1%$'\n'} f2=${f2%$'\n'} f3=${f3%$'\n'}
if [[ $f1 == '1 ?[31mbad' && $f2 == '1 mkdir failed, status 3' && ${#f3} -le 52 && $f3 == '1 w'*… ]]; then kt_test_pass ok; else kt_test_fail "[$f1] [$f2] [$f3]"; fi
rm -rf -- "$SH2" "$TMP/fail1.txt" "$TMP/fail2.txt" "$TMP/fail3.txt"
rm -rf -- "$SH" "$SHIMLOG" "$TMP/ro.rc" "$TMP/stdin.dat"

kt_test_section "020: F7 through the keys"
SNAP=''
fx
base() { fmt_manifest "$J" M0; }
kt_test_start "F7, 'newdir', Enter: made, both panels read again, the active panel's focus on it, no message"
KEYS=(f7); typ newdir; KEYS+=(enter f12)
ui "${KEYS[@]}"
if [[ -d $J/newdir && ${#MSG[@]} == 0 && ${DUMP[18]-} == newdir && $FM_RC == 0 ]] && inl N0 newdir && inl N1 newdir; then kt_test_pass ok; else kt_test_fail "[${DUMP[18]-}] N0 [${N0[*]}] N1 [${N1[*]}] msg [${MSG[*]}] rc $FM_RC"; fi
kt_test_start "… the other panel's focus stays where it was (on '..')"
if [[ ${DUMP[19]-} == .. ]]; then kt_test_pass ok; else kt_test_fail "[${DUMP[19]-}]"; fi
fx
kt_test_start "the input box starts EMPTY (its title and label; nothing typed yet)"
SNAP=$TMP/snap
ui f7 f12
SNAP=''
fm_screen "$TMP/snap.1" 80 24
ok "… 'Create a new folder', 'Folder name', an empty line" '[[ $FM_SCR == *"Create a new folder"* && $FM_SCR == *"Folder name"* ]]'
same "… nothing made"
for n in 'with space' -dash "$U"; do
    fx
    KEYS=(f7); typ "$n"; KEYS+=(enter f12)
    ui "${KEYS[@]}"
    ok "F7 with the name [$n]: made as it is, focused" '[[ -d $J/$n && ${DUMP[18]-} == "$n" && ${#MSG[@]} == 0 ]]'
done
fx
KEYS=(f7); typ a/b/c; KEYS+=(enter f12)
ui "${KEYS[@]}"
ok "F7 'a/b/c': the chain made, the focus on its first component 'a'" '[[ -d $J/a/b/c && ${DUMP[18]-} == a && ${#MSG[@]} == 0 ]] && inl N0 a'
fx
KEYS=(f7); typ 'tr/'; KEYS+=(enter f12)
ui "${KEYS[@]}"
ok "F7 'tr/': made, focused" '[[ -d $J/tr && ${DUMP[18]-} == tr ]]'
fx
KEYS=(f7); typ "$J/abs1"; KEYS+=(enter f12)
ui "${KEYS[@]}"
ok "F7 an absolute path inside the jail (and inside the panel's folder): made, focused" '[[ -d $J/abs1 && ${DUMP[18]-} == abs1 && ${#MSG[@]} == 0 ]]'
fx
KEYS=(f7); typ "$J/sub/deep"; KEYS+=(enter f12)
ui "${KEYS[@]}"
ok "F7 an absolute path below 'sub': made, the focus on its first component below the panel's folder, 'sub'" '[[ -d $J/sub/deep && ${DUMP[18]-} == sub ]]'
fx
DIRS=("$J/sub" "$J/sub")
KEYS=(down f7); typ "$J/zz"; KEYS+=(enter f12)
ui "${KEYS[@]}"
DIRS=("$J" "$J")
ok "F7 an absolute path outside the panel's folder (inside the jail): made, the panel stays on s.txt" '[[ -d $J/zz && ${DUMP[18]-} == s.txt && ${DUMP[0]-} == "$J/sub" ]]'
fx
KEYS=(ins ins ins ins f7); typ zdir; KEYS+=(enter f12)
ui "${KEYS[@]}"
ok "marks are kept (empty, full, sub), the focus on the new folder, the new folder not marked" '[[ ${DUMP[8]-} == *empty* && ${DUMP[8]-} == *full* && ${DUMP[8]-} == *sub* && ${DUMP[8]-} != *zdir* && ${DUMP[18]-} == zdir ]]'
fx
DIRS=("$J/sub" "$J")
KEYS=(tab f7); typ right1; KEYS+=(enter f12)
ui "${KEYS[@]}"
DIRS=("$J" "$J")
ok "the right panel active: the folder made in the RIGHT panel's folder, focused there; the left one (sub) unchanged" '[[ -d $J/right1 && ! -e $J/sub/right1 && ${DUMP[19]-} == right1 && ${DUMP[18]-} == .. ]] && inl N1 right1 && ! inl N0 right1'
fx
KEYS=(f7); typ nope; KEYS+=("$K_ESC" f12)
ui "${KEYS[@]}"
ok "F7, a name, Esc: nothing made, no message" '[[ ! -e $J/nope && ${#MSG[@]} == 0 ]]'
same "… the tree is as it was"
ui f7 enter f12
ok "F7, Enter on the empty line: nothing made, no message" '[[ ${#MSG[@]} == 0 && ${DUMP[18]-} == .. ]]'
same "… the tree is as it was"
KEYS=(f7); typ nope; KEYS+=(tab tab enter f12)
ui "${KEYS[@]}"
ok "F7, a name, Tab to Cancel, Enter: nothing made" '[[ ! -e $J/nope && ${#MSG[@]} == 0 ]]'
fx
KEYS=(down down f7); typ sub; KEYS+=(enter enter f12)
ui "${KEYS[@]}"
ok "F7 on a folder that exists: a message box 'Cannot create folder sub: it already exists', the focus stays" '[[ ${MSG[0]-} == "Cannot create folder sub: it already exists" && ${#MSG[@]} == 1 && ${DUMP[18]-} == full ]]'
same "… the tree is as it was"
KEYS=(f7); typ a.txt; KEYS+=(enter enter f12)
ui "${KEYS[@]}"
ok "F7 on a file's name: 'Cannot create folder a.txt: a file of that name already exists'" '[[ ${MSG[0]-} == "Cannot create folder a.txt: a file of that name already exists" && ${#MSG[@]} == 1 ]]'
same "… the tree is as it was"
for n in .. a/../b ./x; do
    KEYS=(f7); typ "$n"; KEYS+=(enter enter f12)
    ui "${KEYS[@]}"
    ok "F7 [$n]: 'Cannot create folder $n: a name with \".\" or \"..\" in it is refused', nothing made" '[[ ${MSG[0]-} == "Cannot create folder $n: a name with \".\" or \"..\" in it is refused" && ${#MSG[@]} == 1 ]]'
done
KEYS=(f7 "raw:"$'\e[200~a\xe2\x80\x8bb/..\e[201~' enter enter f12)
ui "${KEYS[@]}"
ok "F7 with a pasted name that holds a zero-width space (U+200B): the message shows it sanitized (as ?)" '[[ ${MSG[0]-} == "Cannot create folder a?b/..: "* && ${#MSG[@]} == 1 ]]'
same "… the tree is as it was"
KEYS=(f7); typ "$TMP/canary/new"; KEYS+=(enter enter f12)
ui "${KEYS[@]}"
ok "F7 an absolute path outside the jail: the message says the jail, nothing made" '[[ ${MSG[0]-} == "Cannot create folder"*"outside the jail (KFM_JAIL)" && ${#MSG[@]} == 1 && ! -e $TMP/canary/new ]]'
same "… the tree is as it was"
KEYS=(f7); typ a.txt/x; KEYS+=(enter enter f12)
ui "${KEYS[@]}"
ok "F7 below a file: 'Cannot create folder a.txt/x: ' and mkdir's reason, nothing made" '[[ ${MSG[0]-} == "Cannot create folder a.txt/x: "?* && ${#MSG[@]} == 1 && ${MSG[0]} != *mkdir* ]]'
same "… the tree is as it was"
if mkl "$J/out" "$O"; then
    fmt_manifest "$J" M0
    KEYS=(f7); typ out/new; KEYS+=(enter enter f12)
    ui "${KEYS[@]}"
    ok "F7 through a link out of the jail: the jail message, nothing made" '[[ ${MSG[0]-} == "Cannot create folder out/new: it is outside the jail (KFM_JAIL)" && ${#MSG[@]} == 1 && ! -e $O/new ]]'
    out "… the link's target is as it was"
    rm -f -- "$J/out"; if [[ -e $J/out ]]; then rmdir -- "$J/out" 2>/dev/null || :; fi
else kt_test_start "F7 through a link out of the jail"; kt_test_pass "$NOLINK"; fi
fx
fmt_unjail
KEYS=(f7); typ "$O/unjailed"; KEYS+=(enter f12)
ui "${KEYS[@]}"
fmt_jail "$J" >/dev/null
ok "KFM_JAIL unset: F7 makes it anywhere (here in the fixture's other folder)" '[[ -d $O/unjailed && ${#MSG[@]} == 0 ]]'
rmdir -- "$O/unjailed" 2>/dev/null || :
out "… (the folder outside is as it was again)"
fx
kt_test_start "the key bar's '7Mkdir' item: a click does what F7 does"
ui f12
v=${FM_ROW[23]%%7Mkdir*}
KEYS=("click:$(( ${#v} + 2 )):24"); typ viabar; KEYS+=(enter f12)
ui "${KEYS[@]}"
if [[ -d $J/viabar && ${DUMP[18]-} == viabar ]]; then kt_test_pass ok; else kt_test_fail "[${FM_ROW[23]}] [${DUMP[18]-}]"; fi

kt_test_section "020: fv.fm._targets and fv.fm._full"
fx
fv.fm._load 0 "$J" || exit 1
tg=()
kt_test_start "nothing marked: the focused entry"
fv.fm._focus 0 a.txt
fv.fm._targets 0 tg; rc=$?
idx 0 a.txt
if [[ $rc == 0 && ${#tg[@]} == 1 && ${tg[0]} == "$REPLY" ]]; then kt_test_pass ok; else kt_test_fail "$rc [${tg[*]}] a.txt=$REPLY"; fi
kt_test_start "marked: the marked entries in display order (not the focused one)"
fv.fm._mark 0 1 c.txt a.txt
fv.fm._focus 0 sub
fv.fm._targets 0 tg; rc=$?
idx 0 a.txt; a=$REPLY; idx 0 c.txt; c=$REPLY
if [[ $rc == 0 && ${#tg[@]} == 2 && ${tg[0]} == "$a" && ${tg[1]} == "$c" ]]; then kt_test_pass ok; else kt_test_fail "$rc [${tg[*]}] a=$a c=$c"; fi
fv.fm._markAll 0 0
kt_test_start "'..' focused: no target, rc 1, nothing counted as left out"
fv.fm._focus 0 ..
fv.fm._targets 0 tg; rc=$?
if [[ $rc == 1 && ${#tg[@]} == 0 && $REPLY == 0 ]]; then kt_test_pass ok; else kt_test_fail "$rc [${tg[*]}] [$REPLY]"; fi
kt_test_start "an entry S7 keeps is left out and counted (marked with a file: the file only; alone: none, rc 1)"
PROT=sub
fv.fm._mark 0 1 sub a.txt
fv.fm._targets 0 tg; rc=$?; n1=$REPLY; t1=${#tg[@]}
fv.fm._markAll 0 0
fv.fm._focus 0 sub
fv.fm._targets 0 tg; rc2=$?; n2=$REPLY
PROT=''
if [[ $rc == 0 && $t1 == 1 && $n1 == 1 && $rc2 == 1 && ${#tg[@]} == 0 && $n2 == 1 ]]; then kt_test_pass ok; else kt_test_fail "$rc $t1 $n1 $rc2 ${#tg[@]} $n2"; fi
mkdir -p -- "$J/dotted" "$J/ro"
: > "$J/dotted/.hidden"
fv.fm._load 0 "$J" || exit 1
kt_test_start "fv.fm._full: an empty folder no, a folder with a file yes, with only a dot name yes, a file no"
idx 0 empty; e=$REPLY; idx 0 full; f=$REPLY; idx 0 dotted; d=$REPLY; idx 0 a.txt; t=$REPLY
fv.fm._full 0 "$e"; r1=$?
fv.fm._full 0 "$f"; r2=$?
fv.fm._full 0 "$d"; r3=$?
fv.fm._full 0 "$t"; r4=$?
if [[ $r1 == 1 && $r2 == 0 && $r3 == 0 && $r4 == 1 ]]; then kt_test_pass ok; else kt_test_fail "$r1 $r2 $r3 $r4"; fi
kt_test_start "… no fork (PATH=''), the caller's dotglob / nullglob kept (off), a set GLOBIGNORE: not known empty"
shopt -u dotglob nullglob
( PATH=''; fv.fm._full 0 "$e"; echo $? > "$TMP/full.rc"; fv.fm._full 0 "$f"; echo $? >> "$TMP/full.rc" ) 2>"$TMP/full.err"
shopt -q dotglob && g1=on || g1=off
shopt -q nullglob && g2=on || g2=off
mapfile -t L < "$TMP/full.rc"
( GLOBIGNORE='*'; fv.fm._full 0 "$e"; echo $? > "$TMP/full.rc" )
read -r g3 < "$TMP/full.rc"
if [[ ${L[0]-} == 1 && ${L[1]-} == 0 && ! -s $TMP/full.err && $g1 == off && $g2 == off && $g3 == 0 ]]; then kt_test_pass ok; else kt_test_fail "[${L[*]}] err [$(<"$TMP/full.err")] $g1 $g2 gi $g3"; fi
kt_test_start "… in this shell: dotglob / nullglob / failglob put back as they were (off, then on)"
shopt -u dotglob nullglob failglob
fv.fm._full 0 "$e"; q1=$?; fv.fm._full 0 "$f"; q2=$?
g1=$(shopt dotglob nullglob failglob | tr -s ' \t' ' ' | tr '\n' ',')
shopt -s dotglob nullglob failglob
fv.fm._full 0 "$e"; q3=$?; fv.fm._full 0 "$f"; q4=$?
g2=$(shopt dotglob nullglob failglob | tr -s ' \t' ' ' | tr '\n' ',')
shopt -u dotglob nullglob failglob
if [[ $q1$q2$q3$q4 == 1010 && $g1 == 'dotglob off,nullglob off,failglob off,' && $g2 == 'dotglob on,nullglob on,failglob on,' ]]; then kt_test_pass ok
else kt_test_fail "$q1$q2$q3$q4 [$g1] [$g2]"; fi
if mkl "$J/lkfull" "$J/full"; then
    fv.fm._load 0 "$J" || exit 1
    kt_test_start "… a link to a non-empty folder: no (a link is removed as a link)"
    idx 0 lkfull; fv.fm._full 0 "$REPLY"; rc=$?
    if [[ $rc == 1 ]]; then kt_test_pass ok; else kt_test_fail "$rc"; fi
    rm -f -- "$J/lkfull"; if [[ -e $J/lkfull ]]; then rmdir -- "$J/lkfull" 2>/dev/null || :; fi
else kt_test_start "… a link to a non-empty folder"; kt_test_pass "$NOLINK"; fi
kt_test_start "… a folder that cannot be listed: yes (not known empty)"
chmod 000 "$J/ro" 2>/dev/null
if [[ -r $J/ro && -x $J/ro ]]; then kt_test_pass "SKIP: ENV this OS or user lists a folder without rights"
else
    fv.fm._load 0 "$J" || exit 1
    idx 0 ro; fv.fm._full 0 "$REPLY"; rc=$?
    if [[ $rc == 0 ]]; then kt_test_pass ok; else kt_test_fail "$rc"; fi
fi
chmod 755 "$J/ro" 2>/dev/null
rmdir -- "$J/ro" 2>/dev/null || :
rm -rf -- "$J/dotted"
__FV_FM_D[0]=''; __FV_FM_D[1]=''


kt_test_section "020: F8, the questions (the engine stubbed: nothing is deleted)"
# (Yes: no message any more; the stubbed engine records its call, DEL)
fx
DIRS=("$J" "$J")
# rows: .. empty/ full/ sub/ a.txt b.txt c.txt (empty has nothing, full and sub a file each)
ui down down down down f8 enter f12
ok "F8 on a.txt: one question 'Delete a.txt?', Enter answers it: No (the default), nothing more" '[[ ${#ASK[@]} == 3 && ${ASK[0]} == Delete && ${ASK[1]} == "Delete a.txt?" && ${ASK[2]} == 1 && ${#MSG[@]} == 0 ]]'
same "… the tree is as it was"
SNAP=$TMP/snap
ui down down down down f8
SNAP=''
boxtext 1
ok "… the box shows the question" '[[ $REPLY == *Deletea.txt?* ]]'
fm_screen "$TMP/snap.1" 80 24
ok "… and a Yes and a No button" '[[ ${FM_ROW[12]}${FM_ROW[13]}${FM_ROW[14]}${FM_ROW[15]} == *Yes*No* ]]'
ui down down down down f8 raw:y f12
ok "Y: Yes (rc 0), then the engine gets a.txt's path (kind f) and the panel's folder held open (/dev/fd/N), no message" '[[ ${ASK[2]} == 0 && ${#ASK[@]} == 3 && ${#MSG[@]} == 0 && ${DEL[0]} == /dev/fd/* && ${DEL[1]} == "$J/a.txt" && ${DEL[2]} == f && ${DEL[3]-} == held && ${#DEL[@]} == 4 ]]'
same "… nothing deleted: the tree is byte for byte as it was"
ui down down down down f8 raw:n f12
ok "N: No (rc 1), no message, no engine" '[[ ${ASK[2]} == 1 && ${#MSG[@]} == 0 && ${#DEL[@]} == 0 ]]'
ui down down down down f8 "$K_ESC" f12
ok "Esc: the third answer (rc 2), no message, no engine" '[[ ${ASK[2]} == 2 && ${#MSG[@]} == 0 && ${#DEL[@]} == 0 ]]'
same "… the tree is as it was"
ui down down down down ins ins ins f8 enter f12
ok "three files marked: 'Delete 3 files?'" '[[ ${ASK[1]} == "Delete 3 files?" && ${ASK[2]} == 1 && ${#ASK[@]} == 3 ]]'
ui down down down down ins f8 enter f12
ok "a.txt marked, the focus moved on to b.txt: the marked one is the target" '[[ ${ASK[1]} == "Delete a.txt?" && ${#ASK[@]} == 3 ]]'
ui down down ins ins f8 raw:n f12
ok "two folders marked (full, sub): 'Delete 2 folders?'" '[[ ${ASK[1]} == "Delete 2 folders?" && ${#ASK[@]} == 3 ]]'
ui down ins down down ins f8 raw:y f12
ok "a folder and a file: 'Delete 1 file and 1 folder?' (the folder is empty: no second box), Yes: the engine gets both, in display order, with the kinds the question saw (e: a folder not asked about)" '[[ ${ASK[1]} == "Delete 1 file and 1 folder?" && ${ASK[2]} == 0 && ${#ASK[@]} == 3 && ${DEL[1]-} == "$J/empty" && ${DEL[2]-} == e && ${DEL[3]-} == "$J/a.txt" && ${DEL[4]-} == f && ${#MSG[@]} == 0 ]]'
ui down ins down down ins ins f8 raw:n f12
ok "a folder and two files: 'Delete 2 files and 1 folder?'" '[[ ${ASK[1]} == "Delete 2 files and 1 folder?" ]]'
ui down ins ins down ins f8 raw:n f12
ok "two folders and a file: 'Delete 1 file and 2 folders?'" '[[ ${ASK[1]} == "Delete 1 file and 2 folders?" ]]'
ui ins ins ins ins ins ins ins f8 raw:n f12
ok "everything marked: 'Delete 3 files and 3 folders?'" '[[ ${ASK[1]} == "Delete 3 files and 3 folders?" ]]'
same "… the tree is as it was"
ui down down f8 raw:y raw:y f12
ok "a non-empty folder (full): 'Delete full?', then 'Folder full is not empty. Delete it with everything in it?'; Yes, Yes: the engine gets full" '[[ ${#ASK[@]} == 6 && ${ASK[1]} == "Delete full?" && ${ASK[2]} == 0 && ${ASK[4]} == "Folder full is not empty. Delete it with everything in it?" && ${ASK[5]} == 0 && ${DEL[1]-} == "$J/full" && ${DEL[2]-} == d ]]'
same "… the tree is as it was"
ui down down f8 raw:y enter f12
ok "… Yes, then Enter on the second box (No is its default too): skipped, nothing is left, no message, no engine" '[[ ${#ASK[@]} == 6 && ${ASK[5]} == 1 && ${#MSG[@]} == 0 && ${#DEL[@]} == 0 ]]'
ui down down f8 raw:y "$K_ESC" f12
ok "… Yes, then Esc on the second box: the whole question ends, no message, no engine" '[[ ${#ASK[@]} == 6 && ${ASK[5]} == 2 && ${#MSG[@]} == 0 && ${#DEL[@]} == 0 ]]'
ui down down ins ins f8 raw:y "$K_ESC" f12
ok "… two non-empty folders marked, Yes, then Esc on the FIRST second box: the whole question ends, the other folder is not asked" '[[ ${#ASK[@]} == 6 && ${ASK[5]} == 2 && ${#MSG[@]} == 0 ]]'
ui down down ins ins f8 raw:y raw:n "$K_ESC" f12
ok "… Yes, No on the first, Esc on the second folder: the whole question ends, no message" '[[ ${#ASK[@]} == 9 && ${ASK[5]} == 1 && ${ASK[8]} == 2 && ${#MSG[@]} == 0 ]]'
ui down down f8 enter f12
ok "… No on the first box: the second is not asked" '[[ ${#ASK[@]} == 3 && ${ASK[2]} == 1 && ${#MSG[@]} == 0 ]]'
ui down down ins ins ins f8 raw:y raw:n raw:y f12
ok "full, sub and a.txt marked: both folders are asked, in order; No on full skips it only, Yes on sub keeps it: the engine gets sub and a.txt" '[[ ${#ASK[@]} == 9 && ${ASK[1]} == "Delete 1 file and 2 folders?" && ${ASK[4]} == "Folder full is not empty."* && ${ASK[5]} == 1 && ${ASK[7]} == "Folder sub is not empty."* && ${ASK[8]} == 0 && ${DEL[1]-} == "$J/sub" && ${DEL[3]-} == "$J/a.txt" && ${DEL[5]-} == held && ${#DEL[@]} == 6 ]]'
ui down f8 raw:y f12
ok "an empty folder: one question only, then the engine" '[[ ${#ASK[@]} == 3 && ${ASK[1]} == "Delete empty?" && ${DEL[1]-} == "$J/empty" && ${#MSG[@]} == 0 ]]'
same "… the tree is as it was"
ui f8 f12
ok "F8 on '..': nothing at all (no question, no message)" '[[ ${#ASK[@]} == 0 && ${#MSG[@]} == 0 ]]'
same "… the tree is as it was"
ui ins f8 enter f12
ok "Ins on '..' only moves down: F8 then asks for the row below" '[[ ${ASK[1]} == "Delete empty?" ]]'
if mkl "$J/lk" "$J/full"; then
    fmt_manifest "$J" M0
    # rows: .. empty full lk sub a.txt b.txt c.txt
    ui down down down f8 raw:y f12
    ok "a link to a non-empty folder: ONE question, 'Delete lk?' (it is removed as a link); Yes: the engine gets lk, kind l" '[[ ${#ASK[@]} == 3 && ${ASK[1]} == "Delete lk?" && ${DEL[1]-} == "$J/lk" && ${DEL[2]-} == l ]]'
    same "… the link and the folder are as they were"
    rm -f -- "$J/lk"; if [[ -e $J/lk ]]; then rmdir -- "$J/lk" 2>/dev/null || :; fi
else kt_test_start "a link to a folder"; kt_test_pass "$NOLINK"; fi
fx
LONG=$(printf 'n%.0s' {1..80}).txt
: > "$J/$LONG"
fmt_manifest "$J" M0
FNAME=$LONG
ui f11 f8 enter f12
ok "a long name is cut to fit, with an ellipsis" '[[ ${ASK[1]} == "Delete nnn"*"…?" && ${#ASK[1]} -lt 60 ]]'
rm -f -- "$J/$LONG"
fmt_oddnames "$J"
fmt_manifest "$J" M0
bad='' k=0
for FNAME in "${FMT_ODD[@]}"; do
    if [[ $FNAME == *$'\xff'* && $OSTYPE == cygwin* ]]; then continue; fi
    k=$(( k + 1 ))
    ui f11 f8 enter f12
    if ! [[ ${#ASK[@]} == 3 && ${ASK[1]} == Delete\ * && ${ASK[1]} != *[[:cntrl:]]* ]]; then bad+=" [${FNAME//[[:cntrl:]]/?}] ask [${ASK[1]-}]"; fi
done
FNAME=''
kt_test_start "the odd names ($k) in the question: each shown sanitized, no control character in it"
if (( k == 0 )); then kt_test_pass "SKIP: ENV this file system keeps none of the odd names"
elif [[ -z $bad ]]; then kt_test_pass ok; else kt_test_fail "$bad"; fi
same "… the tree is as it was"
fx
PROT=sub
ui down down down ins ins f8 enter f12
PROT=''
ok "S7 in F8: 'sub' marked with a.txt and kept: the question is for a.txt only" '[[ ${ASK[1]} == "Delete a.txt?" && ${#ASK[@]} == 3 ]]'
PROT=sub
ui down down down f8 enter f12
PROT=''
ok "… 'sub' alone: no question, a message that the folder is protected" '[[ ${#ASK[@]} == 0 && ${#MSG[@]} == 1 && ${MSG[0]} == "Cannot delete: "* ]]'
same "… the tree is as it was"
kt_test_start "the key bar's '8Delete' item: a click does what F8 does"
ui f12
v=${FM_ROW[23]%%8Delete*}
ui down "click:$(( ${#v} + 2 )):24" enter f12
if [[ ${ASK[1]-} == "Delete empty?" && ${ASK[2]-} == 1 ]]; then kt_test_pass ok; else kt_test_fail "[${FM_ROW[23]}] ask [${ASK[*]-}]"; fi
same "… the tree is as it was"
fmt_assert_untouched "$TMP/canary"
out "the folder outside the jail is as it was at the start"
