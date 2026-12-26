#!/usr/bin/env bash
# 014_Select.sh - selection (stage 9; PLAN §4.3, §8.1, §8.3, Q11), headless
# through fm_run with the unit loaded in this shell (mutants.sh reaches every
# assertion). A run's state is read at its last key, F12: a hook dumps the
# model, the marks' two sides checked against each other (the truth _marks by
# name, the mirror _mk by row, the running totals MCN / MSZ recomputed from
# the arrays: fmsel_chk) and the frames so far:
#   * Ins marks the focused row and moves down, toggles; Space toggles too and
#     stays (what it counts: 037); `..` is never marked (Ins
#     on it just moves down); a folder is marked like a file; on the last row
#     Ins stays;
#   * a right click marks the row under the mouse and moves the focus below it
#     (the last row: stays), on `..` it only moves down, below the last row
#     it does nothing, on the other panel it makes that panel current; twice
#     on a row unmarks it;
#   * the truth and the mirror agree, and the totals are the sum over the
#     marked entries, after every step and after sort, reverse, hide (a hidden
#     name loses its mark), refresh (a vanished name loses it, a changed size
#     is the new one), swap (Ctrl+U) and the unit's _mark / _markAll;
#   * `+` / `-` ask for a mask in an input box (default `*`; Esc, an empty
#     mask: nothing): a glob matched literally on the shown names (`a*`,
#     `*.txt`, `[ab]*`, `?bc`, a name with a space, `\*` `\?` `\[` escapes on
#     names that hold those characters, no expansion, no command substitution,
#     no extglob even when the caller's shell has it, case-blind only when
#     the folder folds case and the caller's nocasematch never leaks in or
#     out), files only unless the mask ends in `/` (then folders, `/` alone
#     every folder, a link to a folder is one); `..` and hidden names never;
#   * `*` inverts the files (folders keep their marks); with the quick search
#     on, `+` `-` `*` are the search's characters (the search ends first when
#     it is off);
#   * the totals on the divider line: ` 1,000 bytes in 1 file ` in the titles'
#     colour (the entry row stays the focused entry), `byte` / `file` for 1,
#     folders add a file and no bytes, sizes of any width up to the cap, ` 3
#     files ` where the full text does not fit, nothing where even that does
#     not, nothing for an incomplete read, brief mode too;
#   * rule 4: Ins and a right click repaint only the rows that change
#     plus one write of the mini status; PATH='': the whole flow without a fork.

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fm_testlib.sh"
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fm_navlib.sh"
fm_init "$(basename "$0" .sh)" "$@"
# (screens below kfm's minimum are used here: the totals at 24 columns. 0x0 = no cover, stage 22)
__FV_FM_MINW=0 __FV_FM_MINH=0
fmn_init

# FM_FIRSTFAIL=1 in the environment: the first failed test ends the file (rc 1) - the mutant
# harness (mutants.sh) needs the verdict, not the rest of a 4 minute run
if [[ -n ${FM_FIRSTFAIL-} ]]; then
    eval "fmsel_ff_$(declare -f kt_test_fail)"
    kt_test_fail() { fmsel_ff_kt_test_fail "$@"; exit 1; }
fi
TMP=$FVW_TMP
ESC=$'\e'
K_ESC=raw:$'\e[27u' K_BS=raw:$'\x7f' K_END=raw:$'\e[F'
C_FILE=7/4/0 C_MARK=9/4/1 C_HEAD=11/4/1
S=$TMP/s M=$TMP/many
# the display order of S: .., Bdir, adir, then .hid README a.txt abc b.txt c.log readme.md 'with space'
# (rows 0-10; sizes 5 6 4 1 10 1000 3 0)
fmt_tree "$S" d:adir d:Bdir f:.hid=hhhhh f:README=RRRRRR f:a.txt=aaaa f:abc=x f:b.txt=bbbbbbbbbb size:c.log=1000 f:readme.md=mmm 'f:with space' >/dev/null
names=()
for (( i = 1; i <= 40; i++ )); do printf -v n 'f%02d' "$i"; names+=("$n"); done
fm_mk "$M" "${names[@]}"
DIRS=("$S" "$S")
SZ=()
Q=()

# fmsel_chk N — REPLY = ok, or what differs: the mirror's rows (all 1) and
# the truth's names (value 1) are the same set, MCN / MSZ are the count and
# the bytes of the marked entries (a folder or a link to one adds no bytes)
fmsel_chk() {
    local n=$1 k x c=0 s=0 e t=0 bad=''
    local -n mk=__FMFV_${n}_mk dn=__FMFV_${n}_dn ma=__FMFV_${n}_marks sz=__FMFV_${n}_size kd=__FMFV_${n}_kind ld=__FMFV_${n}_ld or=__FMFV_${n}_ord
    local -A inm=()
    for k in "${!mk[@]}"; do
        if [[ ${mk[k]} != 1 ]]; then bad+=" mk[$k]=${mk[k]}"; continue; fi
        inm["${dn[k]}"]=1 c=$(( c + 1 )) e=${or[k]}
        if [[ ${kd[e]} != d && ${ld[e]-} != 1 ]]; then s=$(( s + ${sz[e]:-0} )); fi
    done
    for x in "${!ma[@]}"; do
        if [[ ${ma["$x"]} != 1 ]]; then continue; fi
        t=$(( t + 1 ))
        if [[ -z ${inm["$x"]-} ]]; then bad+=" truth-only[$x]"; fi
    done
    if (( t != c )); then bad+=" truth $t mirror $c"; fi
    if (( ${__FV_FM_MCN[n]} != c )); then bad+=" MCN ${__FV_FM_MCN[n]} want $c"; fi
    if (( ${__FV_FM_MSZ[n]} != s )); then bad+=" MSZ ${__FV_FM_MSZ[n]} want $s"; fi
    REPLY=${bad:-ok}
}
# fmsel_state — the F12 hook's record: Q[0] the left mirror's names ('|' after
# each), Q[1] / Q[2] fmsel_chk 0 / 1, Q[3] Q[4] MCN MSZ of the left panel,
# Q[5] Q[6] of the right one, Q[7] the right mirror's names, Q[8] Q[9] whether
# extglob / nocasematch are on, Q[10] Q[11] the quick search's QN / QP, Q[12]
# the number of names in the left truth (an unmarked name may stay in it, with
# an empty value), Q[13] FOLD[0], Q[14] 1 when the right panel is the desktop's current window
fmsel_state() {
    local k a='' b='' c1 c2 e=0 m=0 w=0
    for k in "${!__FMFV_0_mk[@]}"; do a+=${__FMFV_0_dn[k]}'|'; done
    for k in "${!__FMFV_1_mk[@]}"; do b+=${__FMFV_1_dn[k]}'|'; done
    fmsel_chk 0; c1=$REPLY
    fmsel_chk 1; c2=$REPLY
    if shopt -q extglob; then e=1; fi
    if shopt -q nocasematch; then m=1; fi
    if [[ -n $FV_DESKTOP ]]; then local -n dk=${FV_DESKTOP}_data; if [[ ${dk[Current]-} == "${__FV_FM_W[1]-x}" ]]; then w=1; fi; fi
    printf '%s\0' "$a" "$c1" "$c2" "${__FV_FM_MCN[0]}" "${__FV_FM_MSZ[0]}" "${__FV_FM_MCN[1]}" "${__FV_FM_MSZ[1]}" "$b" "$e" "$m" "$__FV_FM_QN" "$__FV_FM_QP" "${#__FMFV_0_marks[@]}" "${__FV_FM_FOLD[0]-}" "$w"
}
HK[kbF12]='dump "$TMP/d.1"; fmsel_state > "$TMP/q.1"; cp -- "$TMP/fm.out" "$TMP/mid.out"'
HK[kbShiftF11]='eval "$H4"'
HK[kbShiftF12]='eval "$H5"'
H4='' H5=''
# rn FROM TO — (a POST helper) panel 0's entry FROM renamed TO in the model: a
# name no file system keeps everywhere (`*`, `?`) shows in the panel
rn() {
    local i
    for i in "${!__FMFV_0_name[@]}"; do if [[ ${__FMFV_0_name[i]} == "$1" ]]; then __FMFV_0_name[i]=$2; fi; done
    fv.fm._view 0
    fv.fm._push 0
}
typ() { local i; for (( i = 0; i < ${#1}; i++ )); do KEYS+=("raw:${1:i:1}"); done; }
# rcl X Y — a right click at the 1-based cell (SGR button 2, press and release)
rcl() { REPLY="raw:${ESC}[<2;$1;$2M${ESC}[<2;$1;$2m"; }
# sgo KEY... — the keys, then F12; Q, DUMP, the screen of the F12 moment; FM_RC 255
sgo() {
    fm_keys "$TMP/k.keys" "$@" f12 || return
    rm -f -- "$TMP/mid.out" "$TMP/d.1" "$TMP/q.1"
    fm_run HOME=/nonexistent "${RUNENV[@]}" -- --fv-keys "$TMP/k.keys" ${SZ[@]+"${SZ[@]}"} "${DIRS[@]}"
    getd "$TMP/d.1"
    Q=()
    mapfile -d '' -t Q < "$TMP/q.1" 2>/dev/null || :
    if [[ -f $TMP/mid.out ]]; then fm_screen "$TMP/mid.out" "${SW:-80}" "${SH:-24}"; fi
}
SW=80 SH=24
# mkeys OP MASK [KEY...] — KEYS = OP, MASK typed, Enter, the KEYs
mkeys() { KEYS=("raw:$1"); typ "$2"; KEYS+=(enter); shift 2; KEYS+=("$@"); }
# want DESC LEFT FOCUS TOTAL [RIGHT [RTOTAL]] — after sgo: the left mirror's
# names, the left focus, MCN/MSZ, the right panel's the same; both sides
# consistent
want() {
    local ok=0 r=${5-} rt=${6:-0/0}
    kt_test_start "$1"
    if [[ $FM_RC == 255 && -z $FM_ERR && -z $FM_VT && ${Q[0]-x} == "$2" && ${Q[1]-} == ok && ${Q[2]-} == ok && ${DUMP[18]-x} == "$3" \
        && ${Q[3]-}/${Q[4]-} == "$4" && ${Q[7]-x} == "$r" && ${Q[5]-}/${Q[6]-} == "$rt" ]]; then kt_test_pass ok
    else kt_test_fail "rc $FM_RC err [$FM_ERR] vt [$FM_VT] marked [${Q[0]-}] chk [${Q[1]-}|${Q[2]-}] focus [${DUMP[18]-}] tot [${Q[3]-}/${Q[4]-}] right [${Q[7]-}] [${Q[5]-}/${Q[6]-}]"; fi
}
# at X Y — REPLY = the cell's FG/BG/BOLD
at() { REPLY=${VT_A[$2 * ${SW:-80} + $1]-}; }
lrow() { REPLY=${FM_ROW[$1]:1:38}; }
rrow() { REPLY=${FM_ROW[$1]:41:38}; }
POST='__FV_FM_FOLD=(0 0)'

kt_test_section "014: Ins (TListViewer's key, SelectItem through the model); Space"
sgo ins
want "Ins on '..': nothing marked, the focus moves down to Bdir" '' Bdir 0/0
sgo space
want "Space on '..': nothing marked, the focus stays" '' '..' 0/0
sgo down ins
want "Ins on a folder (Bdir) marks it (a folder is one entry, no bytes) and moves down to adir" 'Bdir|' adir 1/0
sgo down down down down ins
want "Ins on README marks it (6 bytes) and moves down to a.txt" 'README|' a.txt 1/6
sgo down space
want "Space on Bdir (an empty folder) marks it, the focus stays" 'Bdir|' Bdir 1/0
sgo down down down down space down down space
want "Space on README and abc: 6 + 1 bytes, the focus stays on abc" 'README|abc|' abc 2/7
sgo down space space
want "Space twice: unmarked again" '' Bdir 0/0
sgo down ins up ins
want "Ins, Up, Ins on the same row: unmarked again (the focus ends on adir)" '' adir 0/0
sgo "$K_END" ins
want "Ins on the last row marks it (0 bytes in 1 file) and the focus stays" 'with space|' 'with space' 1/0
sgo down down down down ins ins ins
want "three Ins in a row (README, a.txt, abc): 6 + 4 + 1 bytes in 3 files, the focus on b.txt" 'README|a.txt|abc|' b.txt 3/11
sgo down ins down down down down down down ins up up space
want "marks on rows apart (Bdir, c.log), then Space two rows above the focus (b.txt): marked too; totals 3 entries, 1010 bytes" 'Bdir|b.txt|c.log|' b.txt 3/1010
sgo ins ins
want "Ins on '..' (moves down), then Ins on Bdir: only Bdir is marked" 'Bdir|' adir 1/0

kt_test_section "014: a right click marks the row under it and moves the focus below it"
# the left panel's rows: screen row 3 (1-based) is '..', row 4 Bdir, row 5 adir, ... row 13 'with space'; column 6 is inside the left panel, 46 the right one's
rcl 6 4; sgo "$REPLY"
want "right click on Bdir (the focus was on '..'): Bdir marked, the focus on adir" 'Bdir|' adir 1/0
rcl 6 11; sgo "$REPLY"
want "right click on c.log (row 8, the focus elsewhere): c.log marked (1000 bytes), the focus on readme.md" 'c.log|' readme.md 1/1000
rcl 6 3; sgo "$REPLY"
want "right click on '..': nothing marked, the focus moves down to Bdir" '' Bdir 0/0
rcl 6 13; sgo "$REPLY"
want "right click on the last row: marked, the focus stays on it" 'with space|' 'with space' 1/0
rcl 6 20; sgo "$REPLY"
want "right click below the last row: nothing marked, the focus stays on '..'" '' '..' 0/0
rcl 6 4; r1=$REPLY
sgo "$r1" "$r1"
want "right click twice on Bdir: marked, then unmarked (the focus on adir both times)" '' adir 0/0
rcl 6 4; r1=$REPLY; rcl 6 6; sgo "$r1" "$REPLY"
want "right click on Bdir, then on .hid (row 3): both marked, 0 + 5 bytes, the focus on README" 'Bdir|.hid|' README 2/5
rcl 46 4; sgo "$REPLY"
want "right click on the other panel's Bdir: that panel marks it and the left stays clean (and the left focus stays)" '' '..' 0/0 'Bdir|' 1/0
kt_test_start "... and it makes the right panel the desktop's current window"
if [[ ${Q[14]-} == 1 ]]; then kt_test_pass ok; else kt_test_fail "[${Q[14]-}]"; fi
rcl 46 4; sgo "$REPLY" ins
want "... the right panel became current: the Ins after the click marks adir there (the focus the click left)" '' '..' 0/0 'Bdir|adir|' 2/0
sgo "click:6:8"
want "a left click on a.txt's row: the focus goes there, nothing marked" '' a.txt 0/0
sgo "click:6:8" "click:6:8" ins
want "a double click on a file marks nothing and does nothing else (Enter on a file); the next Ins marks the row it left the focus on" 'a.txt|' abc 1/4

kt_test_section "014: truth and mirror agree, totals follow (sort, reverse, hide, refresh, swap, the unit's API)"
POST='__FV_FM_FOLD=(0 0); fv.fm._mark 0 1 Bdir a.txt c.log .hid'
sgo
want "_mark of four names (a folder, two files, a dot file): 4 entries, 0 + 4 + 1000 + 5 bytes" 'Bdir|.hid|a.txt|c.log|' '..' 4/1009
H4='fv.fm._set 0 sort size'; sgo sf11
want "sort by size: the marks stay on their names (rows move: the folder, then a.txt 4, .hid 5, c.log 1000), the totals the same" 'Bdir|a.txt|.hid|c.log|' '..' 4/1009
H4='fv.fm._set 0 rev 1'; sgo sf11
want "reversed name order (folders stay first): the marks follow their names (Bdir, then c.log, a.txt, .hid), the totals the same" 'Bdir|c.log|a.txt|.hid|' '..' 4/1009
H4='fv.fm._set 0 sort ext'; sgo sf11
want "sort by extension (no extension first: .hid, then log, txt): the marks follow, 1009 bytes" 'Bdir|.hid|c.log|a.txt|' '..' 4/1009
H4='fv.fm._set 0 sort mtime'; sgo sf11
kt_test_start "sort by mtime (the order depends on the file times): both sides agree, four marks, 1009 bytes"
if [[ $FM_RC == 255 && -z $FM_ERR && ${Q[1]-} == ok && ${Q[3]-}/${Q[4]-} == 4/1009 ]]; then kt_test_pass ok; else kt_test_fail "rc $FM_RC [$FM_ERR] chk [${Q[1]-}] [${Q[3]-}/${Q[4]-}]"; fi
H4=''
sgo altdot
want "dot names hidden (Alt+.): the dot file loses its mark: 3 entries, 1004 bytes" 'Bdir|a.txt|c.log|' '..' 3/1004
sgo altdot altdot
want "shown again: it does not come back marked" 'Bdir|a.txt|c.log|' '..' 3/1004
H5='rm -f -- "$S/c.log"'; sgo sf12 ctrlr
want "refresh (Ctrl+R) after c.log vanished: it loses its mark, the totals are rebuilt (Bdir, a.txt, .hid: 3 entries, 9 bytes)" 'Bdir|.hid|a.txt|' '..' 3/9
fmt_tree "$S" size:c.log=1000 >/dev/null
H5='printf "%s" aaaaaaaa > "$S/a.txt"'; sgo sf12 ctrlr
want "refresh after a.txt grew (4 -> 8 bytes): the totals are the new size (0 + 8 + 5 + 1000)" 'Bdir|.hid|a.txt|c.log|' '..' 4/1013
printf aaaa > "$S/a.txt"
sgo ctrlu
want "Ctrl+U swaps the marks with the folders: the left panel clean, the right one has the four and their totals" '' '..' 0/0 'Bdir|.hid|a.txt|c.log|' 4/1009
POST='__FV_FM_FOLD=(0 0); fv.fm._markAll 0 1'
sgo
want "_markAll 1: every row but '..' (2 folders + 8 files = 10 entries, 1029 bytes)" 'Bdir|adir|.hid|README|a.txt|abc|b.txt|c.log|readme.md|with space|' '..' 10/1029
POST='__FV_FM_FOLD=(0 0); fv.fm._markAll 0 1; fv.fm._markAll 0 0'
sgo
want "_markAll 0 after _markAll 1: nothing marked, totals 0" '' '..' 0/0
POST='__FV_FM_FOLD=(0 0)'

kt_test_section "014: the unit's counters (_markAt, _mark, _tot)"
# esz NAME BYTES — entry NAME's size in the model of panel 0 (the arrays are in read order, '..' last)
esz() {
    local i
    for i in "${!__FMFV_0_name[@]}"; do if [[ ${__FMFV_0_name[i]} == "$1" ]]; then __FMFV_0_size[i]=$2; fi; done
}
# elk NAME — entry NAME of panel 0 a link to a folder
elk() {
    local i
    for i in "${!__FMFV_0_name[@]}"; do if [[ ${__FMFV_0_name[i]} == "$1" ]]; then __FMFV_0_kind[i]=l __FMFV_0_ld[i]=1; fi; done
}
# (rows of S: 0 '..', 1 Bdir, 2 adir, 3 .hid, 4 README, 5 a.txt, 6 abc, 7 b.txt, 8 c.log, 9 readme.md, 10 'with space')
fv.fm._load 0 "$S" >/dev/null
fv.fm._markAt 0 4 1
fv.fm._markAt 0 4 1
kt_test_start "_markAt 1 twice on a row: counted once (README 6 bytes)"
if [[ ${__FV_FM_MCN[0]} == 1 && ${__FV_FM_MSZ[0]} == 6 ]]; then kt_test_pass ok; else kt_test_fail "[${__FV_FM_MCN[0]}] [${__FV_FM_MSZ[0]}]"; fi
fv.fm._markAt 0 6 0
kt_test_start "_markAt 0 on an unmarked row: nothing counted down"
if [[ ${__FV_FM_MCN[0]} == 1 && ${__FV_FM_MSZ[0]} == 6 ]]; then kt_test_pass ok; else kt_test_fail "[${__FV_FM_MCN[0]}] [${__FV_FM_MSZ[0]}]"; fi
r1=0
fv.fm._markAt 0 0 1 || r1=$?
kt_test_start "_markAt on '..' (row 0): refused (rc 1), nothing counted"
if [[ $r1 == 1 && ${__FV_FM_MCN[0]} == 1 && ${__FV_FM_MSZ[0]} == 6 ]]; then kt_test_pass ok; else kt_test_fail "[$r1] [${__FV_FM_MCN[0]}]"; fi
fv.fm._markAt 0 4 0
kt_test_start "_markAt 0 on the marked row: back to 0 / 0, the truth keeps '' for it (not 1), the mirror has no row"
if [[ ${__FV_FM_MCN[0]} == 0 && ${__FV_FM_MSZ[0]} == 0 && -z ${__FMFV_0_marks[README]-x} && -z ${__FMFV_0_mk[4]-} ]]; then kt_test_pass ok
else kt_test_fail "[${__FV_FM_MCN[0]}] [${__FV_FM_MSZ[0]}] [${__FMFV_0_marks[README]-unset}] [${__FMFV_0_mk[4]-}]"; fi
r1=0
fv.fm._mark 0 t Bdir c.log nosuch || r1=$?
kt_test_start "_mark t on a folder, a file and a name not shown (rc 1): 2 entries, 1000 bytes"
if [[ $r1 == 1 && ${__FV_FM_MCN[0]} == 2 && ${__FV_FM_MSZ[0]} == 1000 ]]; then kt_test_pass ok; else kt_test_fail "[$r1] [${__FV_FM_MCN[0]}] [${__FV_FM_MSZ[0]}]"; fi
fv.fm._load 0 "$S" >/dev/null
kt_test_start "a read (fv.fm._load) clears the marks and the totals"
if [[ ${__FV_FM_MCN[0]} == 0 && ${__FV_FM_MSZ[0]} == 0 ]]; then kt_test_pass ok; else kt_test_fail "[${__FV_FM_MCN[0]}] [${__FV_FM_MSZ[0]}]"; fi
# sizes that are not digits, empty, 17 digits; a link to a folder: the count always, the bytes by the rule
esz .hid abc; esz README ''; esz a.txt 99999999999999999; esz abc 7; elk abc
fv.fm._mark 0 1 .hid README a.txt abc
kt_test_start "a size that is not digits or is empty adds no bytes, 17 digits counts as 10^15, a link to a folder adds none: 4 entries, 10^15 bytes"
if [[ ${__FV_FM_MCN[0]} == 4 && ${__FV_FM_MSZ[0]} == 1000000000000000 ]]; then kt_test_pass ok; else kt_test_fail "[${__FV_FM_MCN[0]}] [${__FV_FM_MSZ[0]}]"; fi
fv.fm._mark 0 0 a.txt
kt_test_start "... and unmarking the capped one takes exactly the cap off"
if [[ ${__FV_FM_MCN[0]} == 3 && ${__FV_FM_MSZ[0]} == 0 ]]; then kt_test_pass ok; else kt_test_fail "[${__FV_FM_MCN[0]}] [${__FV_FM_MSZ[0]}]"; fi
fv.fm._load 0 "$S" >/dev/null
esz README 999999999999999; esz a.txt 9999999999999999
fv.fm._mark 0 1 README
kt_test_start "a 15-digit size is exact (999999999999999)"
if [[ ${__FV_FM_MCN[0]} == 1 && ${__FV_FM_MSZ[0]} == 999999999999999 ]]; then kt_test_pass ok; else kt_test_fail "[${__FV_FM_MCN[0]}] [${__FV_FM_MSZ[0]}]"; fi
fv.fm._mark 0 1 a.txt
kt_test_start "a 16-digit size counts as 10^15 (9999999999999999 would overflow a sum of a few of them), on top of the exact one"
if [[ ${__FV_FM_MCN[0]} == 2 && ${__FV_FM_MSZ[0]} == 1999999999999999 ]]; then kt_test_pass ok; else kt_test_fail "[${__FV_FM_MCN[0]}] [${__FV_FM_MSZ[0]}]"; fi
fv.fm._load 0 "$S" >/dev/null
__FV_FM_MCN[0]=3 __FV_FM_MSZ[0]=1234567
fv.fm._tot 0 80; a=$REPLY
fv.fm._tot 0 30; b=$REPLY
fv.fm._tot 0 29; c=$REPLY
kt_test_start "_tot: ' 1,234,567 bytes in 3 files ' (28 cells); where W - 2 is exactly 28 it fits, one less it is ' 3 files '"
if [[ $a == ' 1,234,567 bytes in 3 files ' && $b == "$a" && $c == ' 3 files ' ]]; then kt_test_pass ok; else kt_test_fail "[$a] [$b] [$c]"; fi
fv.fm._tot 0 11; a=$REPLY; r1=0
fv.fm._tot 0 11 || r1=$?
fv.fm._tot 0 10; b=$REPLY; r2=0
fv.fm._tot 0 10 || r2=$?
kt_test_start "_tot: ' 3 files ' (9 cells) fits at W 11 (rc 0), at W 10 nothing: '' and rc 1"
if [[ $a == ' 3 files ' && $r1 == 0 && -z $b && $r2 == 1 ]]; then kt_test_pass ok; else kt_test_fail "[$a] $r1 [$b] $r2"; fi
__FV_FM_MCN[0]=1 __FV_FM_MSZ[0]=1
fv.fm._tot 0 80; a=$REPLY
__FV_FM_MCN[0]=1 __FV_FM_MSZ[0]=0
fv.fm._tot 0 80; b=$REPLY
__FV_FM_MCN[0]=2 __FV_FM_MSZ[0]=999
fv.fm._tot 0 80; c=$REPLY
__FV_FM_MCN[0]=2 __FV_FM_MSZ[0]=1000
fv.fm._tot 0 80; d=$REPLY
__FV_FM_MCN[0]=2 __FV_FM_MSZ[0]=1000000
fv.fm._tot 0 80; e=$REPLY
kt_test_start "_tot: singular for 1 (' 1 byte in 1 file '), '0 bytes', no comma under 1000, a comma at 1,000 and 1,000,000"
if [[ $a == ' 1 byte in 1 file ' && $b == ' 0 bytes in 1 file ' && $c == ' 999 bytes in 2 files ' && $d == ' 1,000 bytes in 2 files ' && $e == ' 1,000,000 bytes in 2 files ' ]]; then kt_test_pass ok
else kt_test_fail "[$a] [$b] [$c] [$d] [$e]"; fi
__FV_FM_MCN[0]=0 __FV_FM_MSZ[0]=0
fv.fm._tot 0 80; r1=$?
kt_test_start "_tot: nothing marked: '' and rc 1"
if [[ -z $REPLY && $r1 == 1 ]]; then kt_test_pass ok; else kt_test_fail "[$REPLY] $r1"; fi

kt_test_section "014: '+' and '-': the mask box, shell globs matched literally"
mkeys + 'a*'; sgo "${KEYS[@]}"
want "+ a*: a.txt and abc (files only: adir is a folder, '..' never)" 'a.txt|abc|' '..' 2/5
mkeys + '*.txt'; sgo "${KEYS[@]}"
want "+ *.txt: a.txt, b.txt (4 + 10)" 'a.txt|b.txt|' '..' 2/14
mkeys + '[ab]*'; sgo "${KEYS[@]}"
want "+ [ab]*: a.txt abc b.txt (the folders Bdir / adir are not files)" 'a.txt|abc|b.txt|' '..' 3/15
mkeys + '?bc'; sgo "${KEYS[@]}"
want "+ ?bc: abc only" 'abc|' '..' 1/1
mkeys + 'with space'; sgo "${KEYS[@]}"
want "+ with space: the name with a blank (the blank is typed in the box)" 'with space|' '..' 1/0
mkeys + '.*'; sgo "${KEYS[@]}"
want "+ .*: .hid only ('..' matches the glob but is never marked)" '.hid|' '..' 1/5
mkeys + ''; sgo "${KEYS[@]}"
want "+ and Enter at once: the default mask * takes every file (8 files, 1029 bytes), the folders stay" '.hid|README|a.txt|abc|b.txt|c.log|readme.md|with space|' '..' 8/1029
KEYS=(raw:+); typ 'a*'; KEYS+=("$K_ESC"); sgo "${KEYS[@]}"
want "+ a* then Esc (not Enter): cancelled, nothing marked" '' '..' 0/0
KEYS=(raw:+ "$K_BS" enter); sgo "${KEYS[@]}"
want "+ with the mask erased: an empty mask marks nothing" '' '..' 0/0
mkeys + 'zzz*'; sgo "${KEYS[@]}"
want "+ zzz*: no name matches: nothing marked" '' '..' 0/0
mkeys + '*/'; sgo "${KEYS[@]}"
want "+ */: folders only (Bdir, adir; two entries, no bytes)" 'Bdir|adir|' '..' 2/0
mkeys + 'a*/'; sgo "${KEYS[@]}"
want "+ a*/: the folder adir (the slash is dropped)" 'adir|' '..' 1/0
mkeys + '/'; sgo "${KEYS[@]}"
want "+ / alone: every folder" 'Bdir|adir|' '..' 2/0
mkeys + '*'; mkeys2=("${KEYS[@]}"); mkeys - '*.txt'; sgo "${mkeys2[@]}" "${KEYS[@]}"
want "+ * then - *.txt: the files but a.txt and b.txt stay marked (1029 - 14 bytes in 6 files)" '.hid|README|abc|c.log|readme.md|with space|' '..' 6/1015
mkeys + '*'; mkeys2=("${KEYS[@]}"); mkeys - ''; sgo down ins "${mkeys2[@]}" "${KEYS[@]}"
want "+ * then - (the default mask): no file is marked any more, a folder marked by Ins stays (files only)" 'Bdir|' adir 1/0
mkeys + '*'; mkeys2=("${KEYS[@]}"); mkeys - '*/'; sgo down ins "${mkeys2[@]}" "${KEYS[@]}"
want "- */ unmarks the folders only: Bdir (marked by Ins) goes, the 8 files stay" '.hid|README|a.txt|abc|b.txt|c.log|readme.md|with space|' adir 8/1029
mkeys + 'a*'; sgo tab "${KEYS[@]}"
want "on the right panel: + a* marks there, the left panel's marks untouched" '' '..' 0/0 'a.txt|abc|' 2/5
mkeys + '*'; sgo altdot "${KEYS[@]}" altdot
want "a hidden name is not marked by a mask (.hid), and not afterwards either: 7 files" 'README|a.txt|abc|b.txt|c.log|readme.md|with space|' '..' 7/1024
mkeys + 'a*'; sgo "${KEYS[@]}" "${KEYS[@]}"
want "the same mask twice: still two entries (marking a marked row changes nothing)" 'a.txt|abc|' '..' 2/5
mkeys + 'a*'; sgo "${KEYS[@]}" down down ins
want "the focus after a mask is where it was ('..': two Down, then Ins marks adir; the focus goes to .hid)" 'adir|a.txt|abc|' .hid 3/5

kt_test_section "014: a mask repaints the panel and the totals; the focus stays; '-' leaves nothing behind"
mkeys + 'a*'; sgo "${KEYS[@]}"
lrow 19; a=$REPLY; at 2 7; b=$REPLY; at 2 8; c=$REPLY; at 2 9; d=$REPLY
kt_test_start "after + a*: the divider line has ' 5 bytes in 2 files ', a.txt and abc are drawn in the marked colour, b.txt is not"
if [[ $a == '─ 5 bytes in 2 files ┴────────────────' && $b == "$C_MARK" && $c == "$C_MARK" && $d == "$C_FILE" ]]; then kt_test_pass ok; else kt_test_fail "[$a] [$b] [$c] [$d]"; fi
mkeys + 'a*'; sgo down down down "${KEYS[@]}"
want "the focus stays where it was (.hid, row 3) through a mask" 'a.txt|abc|' .hid 2/5
mkeys + 'a*'; mkeys2=("${KEYS[@]}"); mkeys - 'a*'; sgo "${mkeys2[@]}" "${KEYS[@]}"
want "+ a* then - a*: unmarked again, 0 / 0" '' '..' 0/0
lrow 19; a=$REPLY
kt_test_start "... and the divider line is plain again"
if [[ $a == '─────────────┴───────┴────────────────' ]]; then kt_test_pass ok; else kt_test_fail "[$a]"; fi
mkeys - '*'; sgo "${KEYS[@]}"
kt_test_start "- on a panel with nothing marked leaves no names in the truth (Q[12] = 0), not one empty value per file"
if [[ ${Q[12]-x} == 0 && ${Q[1]-} == ok ]]; then kt_test_pass ok; else kt_test_fail "[${Q[12]-}] [${Q[1]-}]"; fi
mkeys + 'a*'; mkeys2=("${KEYS[@]}"); mkeys - '*'; sgo "${mkeys2[@]}" "${KEYS[@]}"
kt_test_start "+ a* then - *: two names stay in the truth with an empty value (Q[12] = 2), none marked"
if [[ ${Q[12]-x} == 2 && ${Q[0]-x} == '' && ${Q[1]-} == ok ]]; then kt_test_pass ok; else kt_test_fail "[${Q[12]-}] [${Q[0]-}] [${Q[1]-}]"; fi

kt_test_section "014: the real fold probe decides the case when nothing is injected"
POST=''
if [[ -e $S/.HID ]]; then truth=1; w='README|readme.md|' wt=2/9; else truth=0; w='README|' wt=1/6; fi
mkeys + 'READ*'; sgo "${KEYS[@]}"
want "no injection: READ* by the folder's own answer (a probe of '.HID': folds=$truth)" "$w" '..' "$wt"
kt_test_start "... FOLD[0] is that answer ($truth)"
if [[ ${Q[13]-x} == "$truth" ]]; then kt_test_pass ok; else kt_test_fail "[${Q[13]-}] want $truth"; fi
POST='__FV_FM_FOLD=(0 0)'

kt_test_section "014: masks are not code (no expansion, no extglob, nocasematch neither way)"
rm -f -- "$TMP/pwn" "$TMP/pwn2" "$TMP/pwn3"
mkeys + "\$(touch $TMP/pwn)"; sgo "${KEYS[@]}"
want "+ \$(touch FILE): marks nothing, runs nothing" '' '..' 0/0
kt_test_start "... the command did not run (no FILE)"
if [[ ! -e $TMP/pwn ]]; then kt_test_pass ok; else kt_test_fail "created"; fi
mkeys + "\`touch $TMP/pwn2\`"; sgo "${KEYS[@]}"
kt_test_start "+ with backticks: no FILE either"
if [[ ! -e $TMP/pwn2 && ${Q[0]-x} == '' ]]; then kt_test_pass ok; else kt_test_fail "[${Q[0]-}]"; fi
mkeys + "a*\${x:=\$(touch $TMP/pwn3)}"; sgo "${KEYS[@]}"
kt_test_start "+ with a parameter expansion that would run a command: no FILE, nothing marked"
if [[ ! -e $TMP/pwn3 && ${Q[0]-x} == '' ]]; then kt_test_pass ok; else kt_test_fail "[${Q[0]-}]"; fi
H4='shopt -s extglob nocasematch'
mkeys + '@(a.txt|abc)'; sgo sf11 "${KEYS[@]}"
want "extglob on in the caller's shell: @(a.txt|abc) is no extended pattern (literal characters): nothing marked" '' '..' 0/0
kt_test_start "... extglob and nocasematch are on again after the call (the caller's state is put back)"
if [[ ${Q[8]-} == 1 && ${Q[9]-} == 1 ]]; then kt_test_pass ok; else kt_test_fail "[${Q[8]-}] [${Q[9]-}]"; fi
mkeys + 'readme*'; sgo sf11 "${KEYS[@]}"
want "the caller's nocasematch on, a folder that does not fold: readme* marks readme.md only (README is a different name)" 'readme.md|' '..' 1/3
H4=''
mkeys + 'readme*'; sgo "${KEYS[@]}"
kt_test_start "with the caller's nocasematch and extglob off the call leaves both off (readme.md marked)"
if [[ ${Q[8]-} == 0 && ${Q[9]-} == 0 && ${Q[0]-} == 'readme.md|' ]]; then kt_test_pass ok; else kt_test_fail "[${Q[8]-}] [${Q[9]-}] [${Q[0]-}]"; fi

kt_test_section "014: case: the folder's flag (FOLD)"
POST='__FV_FM_FOLD=(1 1)'
mkeys + 'READ*'; sgo "${KEYS[@]}"
want "a folder that folds case: READ* takes README and readme.md" 'README|readme.md|' '..' 2/9
mkeys + 'read*'; sgo "${KEYS[@]}"
want "... read* the same two" 'README|readme.md|' '..' 2/9
mkeys + '[A-C]*.TXT'; sgo "${KEYS[@]}"
want "... a range in the mask matches the other case too ([A-C]*.TXT: a.txt, b.txt)" 'a.txt|b.txt|' '..' 2/14
POST='__FV_FM_FOLD=(0 0)'
mkeys + 'READ*'; sgo "${KEYS[@]}"
want "a folder that does not fold: READ* takes README only" 'README|' '..' 1/6
mkeys + 'read*'; sgo "${KEYS[@]}"
want "... read* takes readme.md only" 'readme.md|' '..' 1/3
POST='__FV_FM_FOLD=(1 0)'
mkeys + 'READ*'; sgo tab "${KEYS[@]}"
want "the flag is per panel: folding left, case-sensitive right (the right panel's READ* takes README only)" '' '..' 0/0 'README|' 1/6
POST='__FV_FM_FOLD=(0 0)'

kt_test_section "014: names with glob characters: escapes in the mask (names put in the model)"
POST='__FV_FM_FOLD=(0 0); rn "with space" "a*b"; rn readme.md "a?b"; rn README "a[1]"'
mkeys + 'a\*b'; sgo "${KEYS[@]}"
want "a\\*b: the name with a star only" 'a*b|' '..' 1/0
mkeys + 'a\?b'; sgo "${KEYS[@]}"
want "a\\?b: the name with a question mark only (3 bytes)" 'a?b|' '..' 1/3
mkeys + 'a?b'; sgo "${KEYS[@]}"
want "a?b: the two names that have one character between a and b" 'a?b|a*b|' '..' 2/3
mkeys + 'a\[1\]'; sgo "${KEYS[@]}"
want "a\\[1\\]: the name with brackets only (6 bytes)" 'a[1]|' '..' 1/6
mkeys + 'a[1]'; sgo "${KEYS[@]}"
want "a[1] as a glob is 'a1': no such name" '' '..' 0/0
mkeys + 'a*b'; sgo "${KEYS[@]}"
want "a*b: the two names that start with a and end with b" 'a?b|a*b|' '..' 2/3
POST='__FV_FM_FOLD=(0 0)'

kt_test_section "014: links to folders count as folders (injected)"
INJ=(['with space']='l 1')
mkeys + '*'; sgo "${KEYS[@]}"
want "+ *: a link to a folder is not a file (7 files)" '.hid|README|a.txt|abc|b.txt|c.log|readme.md|' '..' 7/1029
mkeys + '*/'; sgo "${KEYS[@]}"
want "+ */: it is a folder (Bdir, adir, the link)" 'Bdir|adir|with space|' '..' 3/0
sgo down down down ins
want "Ins marks a link to a folder (row 3, after the two folders): one entry, no bytes, the focus on .hid" 'with space|' .hid 1/0
INJ=()
INJ=(['with space']='l 2')
mkeys + '*'; sgo "${KEYS[@]}"
want "a link to nothing is not a folder: + * marks it with the files (8 files)" '.hid|README|a.txt|abc|b.txt|c.log|readme.md|with space|' '..' 8/1029
INJ=()

kt_test_section "014: '*' inverts the files"
sgo raw:\*
want "* with nothing marked: every file (8 files, 1029 bytes), no folder" '.hid|README|a.txt|abc|b.txt|c.log|readme.md|with space|' '..' 8/1029
sgo raw:\* raw:\*
want "* twice: nothing marked again" '' '..' 0/0
sgo down ins raw:\*
want "* with a folder marked: the files are marked, the folder keeps its mark" 'Bdir|.hid|README|a.txt|abc|b.txt|c.log|readme.md|with space|' adir 9/1029
mkeys + 'a*'; sgo "${KEYS[@]}" raw:\*
want "* after + a*: the complement among the files (6 files, 1024 bytes)" '.hid|README|b.txt|c.log|readme.md|with space|' '..' 6/1024
sgo altdot raw:\* altdot
want "* does not touch hidden names (.hid stays unmarked): 7 files" 'README|a.txt|abc|b.txt|c.log|readme.md|with space|' '..' 7/1024
INJ=(['with space']='l 1')
sgo raw:\*
want "* does not mark a link to a folder" '.hid|README|a.txt|abc|b.txt|c.log|readme.md|' '..' 7/1029
INJ=()
sgo tab raw:\*
want "* on the right panel: the left one untouched" '' '..' 0/0 '.hid|README|a.txt|abc|b.txt|c.log|readme.md|with space|' 8/1029

kt_test_section "014: the quick search owns the characters while it is on"
sgo ctrl:s raw:a raw:+
want "Ctrl+S, a, +: '+' is not in any name after 'a': not taken (prefix stays 'a'), no mask box, nothing marked" '' adir 0/0
kt_test_start "... the search is still on (QN 0, QP 'a')"
if [[ ${Q[10]-} == 0 && ${Q[11]-} == a ]]; then kt_test_pass ok; else kt_test_fail "[${Q[10]-}] [${Q[11]-}]"; fi
sgo ctrl:s raw:a raw:\*
want "Ctrl+S, a, *: no inversion while the search is on" '' adir 0/0
sgo ctrl:s raw:a raw:-
want "Ctrl+S, a, -: no unmarking box" '' adir 0/0
P=$TMP/punct
fmt_tree "$P" f:+plus=pp f:-minus=m f:abc >/dev/null
DIRS=("$P" "$P")
sgo ctrl:s raw:+
want "Ctrl+S then '+' in a folder that has +plus: the prefix is '+', the focus goes to it, nothing marked" '' +plus 0/0
kt_test_start "... the prefix is '+' (QP)"
if [[ ${Q[10]-} == 0 && ${Q[11]-} == + ]]; then kt_test_pass ok; else kt_test_fail "[${Q[10]-}] [${Q[11]-}]"; fi
sgo ctrl:s raw:-
want "Ctrl+S then '-': the prefix, the focus on -minus, no box" '' -minus 0/0
DIRS=("$S" "$S")
sgo ctrl:s raw:a "$K_ESC" raw:\*
want "Ctrl+S, a, Esc (the search ends), then *: inverts the files" '.hid|README|a.txt|abc|b.txt|c.log|readme.md|with space|' adir 8/1029
sgo ctrl:s raw:a down raw:\*
want "the search ended by a Down (adir to .hid): * inverts the files" '.hid|README|a.txt|abc|b.txt|c.log|readme.md|with space|' .hid 8/1029

kt_test_section "014: the totals on the divider line"
# the label starts at cell 1 of the 38 inside the panel (cell 0 is a ─) and hides the ┴ it covers
# (the dividers are at cells 13 and 21)
sgo down down down down down down down down ins
lrow 19; a=$REPLY; rrow 19; b=$REPLY; lrow 20; c=$REPLY
kt_test_start "c.log marked (the focus moved on to readme.md): ' 1,000 bytes in 1 file ' covers both ┴; the right panel's line plain; the left entry row is the focused entry"
if [[ $a == '─ 1,000 bytes in 1 file ──────────────' && $b == '─────────────┴───────┴────────────────' && $c == 'readme.md '*'3 '* ]]; then kt_test_pass ok
else kt_test_fail "[$a] [$b] [$c]"; fi
at 1 19; a=$REPLY; at 2 19; b=$REPLY; at 12 19; c=$REPLY; at 24 19; d=$REPLY; at 25 19; e=$REPLY; at 3 20; f=$REPLY; at 41 19; g=$REPLY
kt_test_start "colours: the label (cells 1-23) in the titles' colour, the ─ before and after it in the file colour, the entry row and the other panel's line in the file colour"
if [[ $a == "$C_FILE" && $b == "$C_HEAD" && $c == "$C_HEAD" && $d == "$C_HEAD" && $e == "$C_FILE" && $f == "$C_FILE" && $g == "$C_FILE" ]]; then kt_test_pass ok
else kt_test_fail "[$a] [$b] [$c] [$d] [$e] [$f] [$g]"; fi
sgo down down down down down down down down ins ctrlu
rrow 19; a=$REPLY; lrow 19; b=$REPLY
kt_test_start "after Ctrl+U the totals are on the other panel's line and the left one is plain"
if [[ $a == '─ 1,000 bytes in 1 file ──────────────' && $b == '─────────────┴───────┴────────────────' ]]; then kt_test_pass ok; else kt_test_fail "[$a] [$b]"; fi
sgo down down down down down down ins
lrow 19; a=$REPLY
kt_test_start "abc marked (1 byte in 1 file): ' 1 byte in 1 file ', the ┴ at cell 21 shows again"
if [[ $a == '─ 1 byte in 1 file ──┴────────────────' ]]; then kt_test_pass ok; else kt_test_fail "[$a]"; fi
sgo "$K_END" ins
lrow 19; a=$REPLY
kt_test_start "a 0-byte file: ' 0 bytes in 1 file '"
if [[ $a == '─ 0 bytes in 1 file ─┴────────────────' ]]; then kt_test_pass ok; else kt_test_fail "[$a]"; fi
sgo down ins
lrow 19; a=$REPLY
kt_test_start "a folder alone: ' 0 bytes in 1 file ' too (one entry, no bytes)"
if [[ $a == '─ 0 bytes in 1 file ─┴────────────────' ]]; then kt_test_pass ok; else kt_test_fail "[$a]"; fi
sgo down ins ins
lrow 19; a=$REPLY
kt_test_start "two folders: ' 0 bytes in 2 files '"
if [[ $a == '─ 0 bytes in 2 files ┴────────────────' ]]; then kt_test_pass ok; else kt_test_fail "[$a]"; fi
sgo down ins up ins
lrow 19; a=$REPLY
kt_test_start "the line is plain again when the last mark is gone"
if [[ $a == '─────────────┴───────┴────────────────' ]]; then kt_test_pass ok; else kt_test_fail "[$a]"; fi
# esz2 NAME BYTES (a POST helper) — the size of a name in panel 0's model
esz2() { local i; for i in "${!__FMFV_0_name[@]}"; do if [[ ${__FMFV_0_name[i]} == "$1" ]]; then __FMFV_0_size[i]=$2; fi; done; }
POST='__FV_FM_FOLD=(0 0); esz2 "with space" 1234567; esz2 readme.md 20000000000'
sgo "$K_END" ins up ins
lrow 19; a=$REPLY
kt_test_start "sizes 1,234,567 and 20,000,000,000 (the column says 18.6G; here the exact sum): ' 20,001,234,567 bytes in 2 files '"
if [[ $a == '─ 20,001,234,567 bytes in 2 files ────' ]]; then kt_test_pass ok; else kt_test_fail "[$a]"; fi
POST='__FV_FM_FOLD=(0 0); esz2 "with space" 99999999999999999999'
sgo "$K_END" ins
lrow 19; a=$REPLY
kt_test_start "a 20-digit size counts as 10^15; ' 1,000,000,000,000,000 bytes in 1 file ' (39 cells) does not fit the 36: ' 1 file '"
if [[ $a == '─ 1 file ────┴───────┴────────────────' ]]; then kt_test_pass ok; else kt_test_fail "[$a]"; fi
POST='__FV_FM_FOLD=(0 0); __FV_FM_INC[0]=1'
sgo down ins ins
lrow 19; a=$REPLY
kt_test_start "an incomplete read: ' incomplete ' (not the totals) on the line, though entries are marked"
if [[ $a == '─ incomplete ┴───────┴────────────────' ]]; then kt_test_pass ok; else kt_test_fail "[$a]"; fi
POST='__FV_FM_FOLD=(0 0)'
H4='fv.fm._set 0 mode brief'
sgo down ins ins sf11
lrow 19; a=$REPLY
kt_test_start "brief mode: the totals are there too (' 0 bytes in 2 files ')"
if [[ $a == *' 0 bytes in 2 files '* ]]; then kt_test_pass ok; else kt_test_fail "[$a]"; fi
sgo down down down down down down ins sf11
lrow 19; a=$REPLY
kt_test_start "brief mode, abc (1 byte) marked: ' 1 byte in 1 file ' and the first column's divider (cell 19) a '┴' right after it"
if [[ $a == '─ 1 byte in 1 file ┴──────────────────' ]]; then kt_test_pass ok; else kt_test_fail "[$a]"; fi
H4=''
SW=40 SH=24 SZ=(--fv-size 40x24)
sgo down ins ins
a=${FM_ROW[19]:1:18}
kt_test_start "a 40-column screen (panels of 18 inside): ' 0 bytes in 2 files ' (20 cells) does not fit the 16, ' 2 files ' does"
if [[ $a == '─ 2 files ┴───────' ]]; then kt_test_pass ok; else kt_test_fail "[$a]"; fi
SW=24 SH=24 SZ=(--fv-size 24x24)
sgo down ins ins
kt_test_start "a 24-column screen (10 inside): even ' 2 files ' does not fit: no totals, no error"
a=${FM_ROW[19]:1:10}
if [[ $FM_RC == 255 && -z $FM_ERR && -z $FM_VT && $a != *files* ]]; then kt_test_pass ok; else kt_test_fail "rc $FM_RC [$FM_ERR] [$FM_VT] [$a]"; fi
SW=80 SH=24 SZ=()
POST='__FV_FM_FOLD=(0 0)'

kt_test_section "014: rule 4 (Ins and a right click repaint the rows that change, one status write; Space its row only)"
DIRS=("$M" "$M")
PLOG=$TMP/paint.log
eval "fm_pt_$(declare -f fv.fm._paint)"
fv.fm._paint() {
    fm_pt_fv.fm._paint "$@"
    if [[ -n $PLOG ]]; then
        local -n t_d=${1}_data
        printf 'p%s %s %s %s\n' "${t_d[Num]-}" "$2" "$3" "${t_d[Focused]}" >> "$PLOG"
    fi
}
eval "fm_bd_$(declare -f fv.fm._barDraw)"
fv.fm._barDraw() {
    fm_bd_fv.fm._barDraw "$@"
    local -n t_b=${1}_data
    if [[ -n $PLOG && ${t_b[Part]} == s && ${FV_DRAW_VIEW-} == "$1" ]]; then printf 'b%s %s\n' "${t_b[Num]}" "${__FV_FM_SO:-0}" >> "$PLOG"; fi
}
# plog KEY... — the Painter / status draws the keys cause after the first paint
plog() {
    local base l n=0
    : > "$PLOG"
    fm_keys "$TMP/p.keys" "$@" || return
    fm_run HOME=/nonexistent -- --fv-keys /dev/null "${DIRS[@]}"
    base=$(wc -l < "$PLOG")
    : > "$PLOG"
    fm_run HOME=/nonexistent -- --fv-keys "$TMP/p.keys" "${DIRS[@]}"
    REPLY=''
    while IFS= read -r l; do
        n=$(( n + 1 ))
        if (( n > base )); then REPLY+="$l|"; fi
    done < "$PLOG"
}
POST='__FV_FM_FOLD=(0 0)'
plog down
kt_test_start "Down (nothing marked): rows 0-1 (Focused 1) and the entry row only (b0 1)"
if [[ $REPLY == 'p0 0 2 1|b0 1|' ]]; then kt_test_pass ok; else kt_test_fail "[$REPLY]"; fi
plog down ins
kt_test_start "Ins on row 1: one Painter call for rows 1-2 (the marked row and the new focus row, Focused 2), then ONE status write, the whole mini status (b0 0: the totals changed)"
if [[ $REPLY == 'p0 0 2 1|b0 1|p0 1 3 2|b0 0|' ]]; then kt_test_pass ok; else kt_test_fail "[$REPLY]"; fi
plog down ins ins
kt_test_start "a second Ins: rows 2-3 and the status once more (the count changed again)"
if [[ $REPLY == 'p0 0 2 1|b0 1|p0 1 3 2|b0 0|p0 2 4 3|b0 0|' ]]; then kt_test_pass ok; else kt_test_fail "[$REPLY]"; fi
plog ins
kt_test_start "Ins on '..' (nothing marked): rows 0-1 and the entry row only, as a Down"
if [[ $REPLY == 'p0 0 2 1|b0 1|' ]]; then kt_test_pass ok; else kt_test_fail "[$REPLY]"; fi
plog down space
kt_test_start "Space on row 1: that row painted, then the whole status once"
if [[ $REPLY == 'p0 0 2 1|b0 1|p0 1 2 1|b0 0|' ]]; then kt_test_pass ok; else kt_test_fail "[$REPLY]"; fi
plog space
kt_test_start "Space on '..': nothing painted"
if [[ -z $REPLY ]]; then kt_test_pass ok; else kt_test_fail "[$REPLY]"; fi
rcl 6 5; plog "$REPLY"
kt_test_start "right click on row 2 (the focus on '..'): row 2 painted marked, then the focus move (rows 0 and 3), then the status once (whole)"
if [[ $REPLY == 'p0 2 3 0|p0 0 1 3|p0 3 4 3|b0 0|' ]]; then kt_test_pass ok; else kt_test_fail "[$REPLY]"; fi
rcl 6 3; plog down down "$REPLY"
kt_test_start "right click on '..' (the focus on row 2): nothing marked, the focus moves to row 1: rows 1-2 and the entry row only (no whole status)"
if [[ $REPLY == 'p0 0 2 1|b0 1|p0 1 3 2|b0 1|p0 1 3 1|b0 1|' ]]; then kt_test_pass ok; else kt_test_fail "[$REPLY]"; fi
rcl 6 5; plog down "$REPLY"
kt_test_start "right click on row 2 while the focus is on row 1: row 2 painted marked, the focus move (rows 1 and 3), the whole status once"
if [[ $REPLY == 'p0 0 2 1|b0 1|p0 2 3 1|p0 1 2 3|p0 3 4 3|b0 0|' ]]; then kt_test_pass ok; else kt_test_fail "[$REPLY]"; fi
plog down down ins up ins
kt_test_start "Ins, Up, Ins on a marked row: the rows painted and the whole status each time (the count changed), Up the entry row only"
if [[ $REPLY == 'p0 0 2 1|b0 1|p0 1 3 2|b0 1|p0 2 4 3|b0 0|p0 2 4 2|b0 1|p0 2 4 3|b0 0|' ]]; then kt_test_pass ok; else kt_test_fail "[$REPLY]"; fi
H4='fv.views._virt "${__FV_FM_P[0]}" SelectItem 3'
plog sf11
kt_test_start "SelectItem called from outside the key handler (a broadcast, a script): the row itself is repainted (row 3, the focus stays on row 0), nothing else"
if [[ $REPLY == 'p0 3 4 0|' ]]; then kt_test_pass ok; else kt_test_fail "[$REPLY]"; fi
H4=''
MLOG=$TMP/msg.log
eval "fm_ms_$(declare -f fv.views._message)"
fv.views._message() {
    if [[ -n $MLOG && ${3-} == cmListItemSelected ]]; then printf 'm%s %s\n' "$1" "$4" >> "$MLOG"; fi
    fm_ms_fv.views._message "$@"
}
: > "$MLOG"
plog down ins
ml=$(< "$MLOG")
kt_test_start "Ins still sends the owner the cmListItemSelected broadcast (the inherited TListViewer part of SelectItem), once, from the panel"
if [[ $ml == m* && $ml != *$'\n'* ]]; then kt_test_pass ok; else kt_test_fail "[$ml]"; fi
MLOG=''
DIRS=("$S" "$S")
rcl 6 13; plog "$REPLY"
kt_test_start "right click on the last row (the focus on '..'): no extra repaint of the clicked row; the focus move paints rows 0 and 10, the whole status once"
if [[ $REPLY == 'p0 0 1 10|p0 10 11 10|b0 0|' ]]; then kt_test_pass ok; else kt_test_fail "[$REPLY]"; fi
DIRS=("$M" "$M")
PLOG=''
DIRS=("$S" "$S")

kt_test_section "014: PATH='' (no fork on Ins, a right click, the mask box, '*')"
rcl 6 5; r1=$REPLY
KEYS=(ins down ins down ins "$r1" raw:+); typ 'a*'; KEYS+=(enter raw:- raw:a "$K_BS" enter raw:\* ctrl:s raw:z "$K_ESC" raw:\* raw:+ enter)
POST=''
go "${KEYS[@]}"
GF=$FM_GRID rcf=$FM_RC
POST="PATH=''"
go "${KEYS[@]}"
kt_test_start "a whole flow (Ins, a right click, + a*, - with a mask, * twice, a search, + with the default) under PATH='': rc 0, nothing on stderr, the screen as with a PATH"
if [[ $rcf == 0 && $FM_RC == 0 && -z $FM_ERR && -z $FM_VT && $FM_GRID == "$GF" ]]; then kt_test_pass ok
else kt_test_fail "rc $rcf / $FM_RC err [$FM_ERR] vt [$FM_VT]: same screen=$([[ $FM_GRID == "$GF" ]] && echo 1 || echo 0)"; fi
POST=''

kt_test_log "014_Select.sh completed"
