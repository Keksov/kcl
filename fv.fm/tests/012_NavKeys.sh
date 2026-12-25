#!/usr/bin/env bash
# 012_NavKeys.sh - the rest of stage 7's panel keys (PLAN §8.1, §8.3, §4.2):
# the interceptions before TListViewer's, the swap, the drive dialog, the
# mouse and the model/view sync, headless through fm_run with the unit loaded
# in this shell (mutants.sh reaches every assertion):
#   * Ctrl+U: the panels exchange folder, listing, sort / reverse / dirs first
#     / dot names / mode, marks and focus (no read), the active side stays,
#     titles and prompt follow; twice is the identity;
#   * Alt+.: dot names off and on in the active panel only, `..` and the
#     focus (by name) kept;
#   * Ins on `..` marks nothing (it moves down; Space is the command line's; an
#     Ins on another row still moves down); Ctrl+S D E X A F G V are dropped
#     (the WordStar maps TListViewer would act on: moves, a mark; brief mode
#     so that the column moves show); Ctrl+R re-reads, it is not PgUp;
#   * the mouse: a click focuses the row (and activates the other panel), a
#     double click is Enter (a folder: in; `..`: up; a file: nothing; below
#     the last row: nothing; the other panel too; no mark toggled), two
#     single clicks are not, the wheel scrolls the page, not the focus;
#   * the model and the view agree: a toggle, a re-read and a swap after
#     keys that moved the focus and scrolled the page keep both (the stage
#     4 survivors of fv.fm._pull / _push), full and brief;
#   * the drive dialog (Alt+F1 / Alt+F2) on the Windows runtimes: the list is
#     tdirectory.getLogicalDrives, Enter loads the drive's root into that
#     panel, Cancel does nothing, a drive with no media is the message box;
#     where OSTYPE is not cygwin / msys the key does nothing (emulated here
#     by OSTYPE=linux-gnu on every runtime);
#   * PATH='': these key paths without a fork.

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fm_testlib.sh"
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fm_navlib.sh"
fm_init "$(basename "$0" .sh)" "$@"
fmn_init

TMP=$FVW_TMP
FIX=$TMP/fix OTHER=$TMP/other MANY=$TMP/many BIG=$TMP/big
mkfix() {
    fmt_tree "$FIX" d:sub d:sub/deep f:sub/in.txt d:zdir f:.hid f:a.txt f:b.txt >/dev/null
    fmt_tree "$OTHER" f:o1 f:o2 f:.od d:os f:os/x >/dev/null
}
mkfix
names=()
for (( i = 1; i <= 30; i++ )); do printf -v n 'f%02d' "$i"; names+=("$n"); done
fm_mk "$MANY" "${names[@]}"
names=()
for (( i = 1; i <= 60; i++ )); do printf -v n 'f%02d' "$i"; names+=("$n"); done
fm_mk "$BIG" "${names[@]}"
DIRS=("$FIX" "$OTHER")
HK[kbF12]='dump "$TMP/d.1"; HK[kbF12]=""'
active() { [[ ${FM_ROW[0]:0:1} == '╔' ]] && REPLY=0 || REPLY=1; }

kt_test_section "012: Ctrl+U swaps the panels"
HK[kbF11]='fv.fm._set 0 rev 1; fv.fm._set 0 hid 0; fv.fm._set 0 sort ext; fv.fm._set 1 df 0; fv.fm._set 1 mode brief; fv.fm._mark 0 1 a.txt; fv.fm._focus 0 b.txt; HK[kbF11]=""'
go f11 f12
getd "$TMP/d.1"
b0=("${DUMP[@]}")
lnames; bl=$REPLY
rnames; br=$REPLY
go f11 ctrlu f12
getd "$TMP/d.1"
ttl0; t0=$REPLY
ttl1; t1=$REPLY
lnames; n=$REPLY
rnames; rn=$REPLY
mini0; m0=$REPLY
mini1; m1=$REPLY
active; ac=$REPLY
kt_test_start "before: left /fix (reverse, sort ext, no dot names, a.txt marked, focus b.txt), right /other (dirs not first, brief)"
if [[ $bl == '..|zdir|sub|b.txt|a.txt|' && $br == '..|.od|o1|o2|os|' && ${b0[1]-} == "$OTHER" && ${b0[18]-} == b.txt ]]; then kt_test_pass ok; else kt_test_fail "[$bl] [$br] [${b0[*]}]"; fi
kt_test_start "Ctrl+U: folders, titles, listings and the prompt exchanged; the left side stays the active one"
if [[ $FM_RC == 0 && -z $FM_ERR && ${DUMP[0]-} == "$OTHER" && ${DUMP[1]-} == "$FIX" && $t0 == *"/other" && $t1 == *"/fix" \
    && $n == '..|.od|o1|o2|os|' && $rn == '..|zdir|sub|b.txt|a.txt|' && ${FM_ROW[22]} == *'/other$ '* && $ac == 0 ]]; then kt_test_pass ok
else kt_test_fail "rc $FM_RC err [$FM_ERR] [${DUMP[0]-}] [${DUMP[1]-}] [$t0] [$t1] [$n] [$rn] [${FM_ROW[22]}] active $ac"; fi
kt_test_start "... settings go with the folder (sort, reverse, dirs first, dot names, mode), the marks (names and mirror rows) and the focus (row, name) too"
if [[ ${DUMP[10]-} == name && ${DUMP[11]-} == ext && ${DUMP[12]-} == 0 && ${DUMP[13]-} == 1 && ${DUMP[14]-} == 1 && ${DUMP[15]-} == 0 \
    && ${DUMP[16]-} == brief && ${DUMP[17]-} == full && ${DUMP[20]-} == 0 && ${DUMP[21]-} == 1 \
    && ${DUMP[8]-} == '' && ${DUMP[9]-} == a.txt && ${DUMP[6]-} == '' && ${DUMP[7]-} == 4 \
    && ${DUMP[2]-} == 0 && ${DUMP[3]-} == 3 && ${DUMP[18]-} == .. && ${DUMP[19]-} == b.txt && $m0 == .. && $m1 == b.txt ]]; then kt_test_pass ok
else kt_test_fail "[${DUMP[*]}] [$m0] [$m1]"; fi

go f11 ctrlu ctrlu f12
kt_test_start "Ctrl+U twice is the identity: the screen as before"
G=$FM_GRID
go f11 f12
if [[ $FM_RC == 0 && $G == "$FM_GRID" ]]; then kt_test_pass ok; else kt_test_fail "rc $FM_RC: the screen differs"; fi

HK[kbF11]=''
go tab ctrlu
ttl0; t0=$REPLY
ttl1; t1=$REPLY
active; ac=$REPLY
kt_test_start "Tab, Ctrl+U: the right side stays the active one and its prompt shows the folder it holds now (/fix)"
if [[ $FM_RC == 0 && $t0 == *"/other" && $t1 == *"/fix" && $ac == 1 && ${FM_ROW[22]} == *'/fix$ '* ]]; then kt_test_pass ok; else kt_test_fail "rc $FM_RC [$t0] [$t1] active $ac [${FM_ROW[22]}]"; fi

kt_test_section "012: Alt+. toggles the dot names"
go down down down down
G4=$FM_GRID
go down down down down altdot f12
getd "$TMP/d.1"
lnames; n=$REPLY
rnames; rn=$REPLY
mini0; m=$REPLY
kt_test_start "Alt+.: the dot name goes (not '..'), the focus stays on a.txt, only the active panel's setting changes"
if [[ $FM_RC == 0 && $n == '..|sub|zdir|a.txt|b.txt|' && $m == a.txt && ${DUMP[14]-} == 0 && ${DUMP[15]-} == 1 && $rn == '..|os|.od|o1|o2|' ]]; then kt_test_pass ok
else kt_test_fail "rc $FM_RC [$n] [$m] [${DUMP[14]-}] [${DUMP[15]-}] [$rn]"; fi
go down down down down altdot altdot
kt_test_start "Alt+. twice: the dot names are back, the screen as before"
if [[ $FM_RC == 0 && $FM_GRID == "$G4" ]]; then kt_test_pass ok; else kt_test_fail "rc $FM_RC: the screen differs"; fi
go tab altdot f12
getd "$TMP/d.1"
lnames; n=$REPLY
rnames; rn=$REPLY
kt_test_start "Tab, Alt+.: the right panel's dot names go, the left one's stay"
if [[ $FM_RC == 0 && $n == '..|sub|zdir|.hid|a.txt|b.txt|' && $rn == '..|os|o1|o2|' && ${DUMP[14]-} == 1 && ${DUMP[15]-} == 0 ]]; then kt_test_pass ok
else kt_test_fail "rc $FM_RC [$n] [$rn] [${DUMP[14]-}] [${DUMP[15]-}]"; fi

kt_test_section "012: Ins and Space on '..', the WordStar keys, Ctrl+R"
go ins f12
getd "$TMP/d.1"
mini0; m=$REPLY
kt_test_start "Ins on '..': nothing marked (mirror and names), the focus moves down to sub"
if [[ $FM_RC == 0 && ${DUMP[6]-?} == '' && ${DUMP[8]-?} == '' && $m == sub ]]; then kt_test_pass ok; else kt_test_fail "rc $FM_RC [${DUMP[6]-?}] [${DUMP[8]-?}] [$m]"; fi
go space f12
getd "$TMP/d.1"
mini0; m=$REPLY
kt_test_start "Space on '..': the command line's (stage 11, Q9): nothing marked, the focus stays on '..'"
if [[ $FM_RC == 0 && ${DUMP[6]-?} == '' && ${DUMP[8]-?} == '' && $m == .. && ${DUMP[2]-} == 0 ]]; then kt_test_pass ok; else kt_test_fail "rc $FM_RC [${DUMP[6]-?}] [${DUMP[8]-?}] [$m]"; fi
go down ins
mini0; m=$REPLY
kt_test_start "Ins on another row still goes down (sub -> zdir)"
if [[ $FM_RC == 0 && $m == zdir ]]; then kt_test_pass ok; else kt_test_fail "rc $FM_RC [$m]"; fi

DIRS=("$MANY" "$OTHER")
HK[kbF11]='fv.fm._set 0 mode brief; HK[kbF11]=""'
go f11 down down down down down f12
getd "$TMP/d.1"
GB=$FM_GRID
kt_test_start "(the control for the WordStar keys: five Downs in brief mode: focus row 5, nothing marked)"
if [[ $FM_RC == 0 && ${DUMP[2]-} == 5 && ${DUMP[6]-?} == '' ]]; then kt_test_pass ok; else kt_test_fail "rc $FM_RC [${DUMP[2]-}] [${DUMP[6]-?}]"; fi
for L in s d e x a f g v; do
    HK[kbF11]='fv.fm._set 0 mode brief; HK[kbF11]=""'
    go f11 down down down down down "ctrl:$L" f12
    getd "$TMP/d.1"
    kt_test_start "Ctrl+${L^^}: dropped (no move, no mark): the screen and the focus as without it"
    if [[ $FM_RC == 0 && -z $FM_ERR && $FM_GRID == "$GB" && ${DUMP[2]-} == 5 && ${DUMP[6]-?} == '' ]]; then kt_test_pass ok
    else kt_test_fail "rc $FM_RC err [$FM_ERR] focus [${DUMP[2]-}] mirror [${DUMP[6]-?}]: the screen differs=$([[ $FM_GRID == "$GB" ]] && echo 0 || echo 1)"; fi
done
DIRS=("$BIG" "$OTHER")
HK=()
HK[kbF12]='dump "$TMP/d.1"; HK[kbF12]=""'
go pgdn pgdn f12
GP=$FM_GRID
getd "$TMP/d.1"
f0=${DUMP[2]-}
go pgdn pgdn ctrlr f12
getd "$TMP/d.1"
kt_test_start "Ctrl+R re-reads, it is not PgUp: after two PgDn and Ctrl+R the screen and the focus (row $f0) are as before"
if [[ $FM_RC == 0 && $FM_GRID == "$GP" && ${DUMP[2]-} == "$f0" && $f0 != 0 ]]; then kt_test_pass ok; else kt_test_fail "rc $FM_RC focus [${DUMP[2]-}] want [$f0]"; fi

kt_test_section "012: the model and the view agree (fv.fm._pull / _push)"
HK[kbF12]='dump "$TMP/d.1"; HK[kbF12]=""'
go pgdn pgdn up up up up up f12
GS=$FM_GRID
getd "$TMP/d.1"
fs=${DUMP[2]-} ts=${DUMP[4]-}
lnames 17; ns=$REPLY
kt_test_start "(the control: PgDn PgDn, five Ups in a list of 61 rows: the focus row $fs, the page scrolled by $ts, not at its top)"
if [[ $FM_RC == 0 && $fs != 0 && $ts != 0 && $fs -gt $ts ]]; then kt_test_pass ok; else kt_test_fail "rc $FM_RC focus [$fs] top [$ts]"; fi
go pgdn pgdn up up up up up altdot altdot f12
getd "$TMP/d.1"
kt_test_start "a toggle (_set) after keys moved the focus and scrolled the page keeps both: the screen, the focus row and the top row as before"
if [[ $FM_RC == 0 && $FM_GRID == "$GS" && ${DUMP[2]-} == "$fs" && ${DUMP[4]-} == "$ts" ]]; then kt_test_pass ok
else kt_test_fail "rc $FM_RC focus [${DUMP[2]-}] top [${DUMP[4]-}] want [$fs] [$ts]: same screen=$([[ $FM_GRID == "$GS" ]] && echo 1 || echo 0)"; fi
go pgdn pgdn up up up up up ctrlr f12
getd "$TMP/d.1"
kt_test_start "a re-read (_refresh) keeps the focus and the page the same way"
if [[ $FM_RC == 0 && $FM_GRID == "$GS" && ${DUMP[2]-} == "$fs" && ${DUMP[4]-} == "$ts" ]]; then kt_test_pass ok
else kt_test_fail "rc $FM_RC focus [${DUMP[2]-}] top [${DUMP[4]-}] want [$fs] [$ts]: same screen=$([[ $FM_GRID == "$GS" ]] && echo 1 || echo 0)"; fi
go pgdn pgdn up up up up up ctrlu ctrlu f12
getd "$TMP/d.1"
kt_test_start "two swaps keep them too"
if [[ $FM_RC == 0 && $FM_GRID == "$GS" && ${DUMP[2]-} == "$fs" && ${DUMP[4]-} == "$ts" ]]; then kt_test_pass ok
else kt_test_fail "rc $FM_RC focus [${DUMP[2]-}] top [${DUMP[4]-}] want [$fs] [$ts]: same screen=$([[ $FM_GRID == "$GS" ]] && echo 1 || echo 0)"; fi
HK[kbF11]='fv.fm._set 0 mode brief; HK[kbF11]=""'
go f11 pgdn pgdn up f12
GBR=$FM_GRID
getd "$TMP/d.1"
fb=${DUMP[2]-} tb=${DUMP[4]-}
go f11 pgdn pgdn up altdot altdot f12
getd "$TMP/d.1"
kt_test_start "brief mode (two columns): PgDn PgDn Up, then two toggles: the screen, the focus row and the top row as before"
if [[ $FM_RC == 0 && $FM_GRID == "$GBR" && ${DUMP[2]-} == "$fb" && ${DUMP[4]-} == "$tb" && $fb != 0 ]]; then kt_test_pass ok
else kt_test_fail "rc $FM_RC focus [${DUMP[2]-}] top [${DUMP[4]-}] want [$fb] [$tb]: same screen=$([[ $FM_GRID == "$GBR" ]] && echo 1 || echo 0)"; fi
HK=()
DIRS=("$FIX" "$OTHER")

kt_test_section "012: the mouse"
go
G0=$FM_GRID
go click:6:5
mini0; m=$REPLY
active; ac=$REPLY
kt_test_start "a click on a row of the active panel: the focus moves to it (zdir), nothing else"
if [[ $FM_RC == 0 && $m == zdir && $ac == 0 && ${FM_ROW[22]} == *'/fix$ '* ]]; then kt_test_pass ok; else kt_test_fail "rc $FM_RC [$m] active $ac"; fi
go click:46:4
mini1; m=$REPLY
active; ac=$REPLY
ttl0; t0=$REPLY
kt_test_start "a click on a row of the other panel: that panel is active (prompt /other), its focus on the row (os), the folder unchanged"
if [[ $FM_RC == 0 && $m == os && $ac == 1 && ${FM_ROW[22]} == *'/other$ '* && $t0 == *"/fix" ]]; then kt_test_pass ok; else kt_test_fail "rc $FM_RC [$m] active $ac [${FM_ROW[22]}]"; fi

RUNENV=(FV_DOUBLE_DELAY=1000)
go click:6:4 click:6:4
ttl0; t=$REPLY
lnames; n=$REPLY
mini0; m=$REPLY
kt_test_start "a double click on a folder (sub): Enter: in (title, prompt, listing)"
if [[ $FM_RC == 0 && $t == *"/fix/sub" && $n == '..|deep|in.txt|' && ${FM_ROW[22]} == *'/fix/sub$ '* && $m == '..' ]]; then kt_test_pass ok; else kt_test_fail "rc $FM_RC [$t] [$n] [${FM_ROW[22]}] [$m]"; fi
go down enter click:6:3 click:6:3
ttl0; t=$REPLY
mini0; m=$REPLY
kt_test_start "a double click on '..': up, the focus on the folder we came from"
if [[ $FM_RC == 0 && $t == *"/fix" && $m == sub ]]; then kt_test_pass ok; else kt_test_fail "rc $FM_RC [$t] [$m]"; fi
HK[kbF12]='dump "$TMP/d.1"; HK[kbF12]=""'
go click:6:7 click:6:7 f12
getd "$TMP/d.1"
ttl0; t=$REPLY
mini0; m=$REPLY
kt_test_start "a double click on a file (a.txt): focused, nothing run, nothing marked (the built-in mark toggle of a double click is off)"
if [[ $FM_RC == 0 && -z $FM_ERR && $t == *"/fix" && $m == a.txt && ${DUMP[6]-?} == '' && ${DUMP[8]-?} == '' ]]; then kt_test_pass ok
else kt_test_fail "rc $FM_RC [$t] [$m] [${DUMP[6]-?}] [${DUMP[8]-?}]"; fi
HK[kbF11]='fv.fm._set 0 df 0; HK[kbF11]=""'
go f11 click:6:13 click:6:13
ttl0; t=$REPLY
mini0; m=$REPLY
kt_test_start "a double click below the last row (a folder, zdir): the last row is focused, nothing is entered"
if [[ $FM_RC == 0 && $t == *"/fix" && $m == zdir ]]; then kt_test_pass ok; else kt_test_fail "rc $FM_RC [$t] [$m]"; fi
HK[kbF11]=''
RUNENV=(FV_DOUBLE_DELAY=0.000001)
go click:6:4 click:6:4
ttl0; t=$REPLY
mini0; m=$REPLY
kt_test_start "two single clicks on a folder (too far apart for a double click): focused, not entered"
if [[ $FM_RC == 0 && $t == *"/fix" && $m == sub ]]; then kt_test_pass ok; else kt_test_fail "rc $FM_RC [$t] [$m]"; fi
RUNENV=(FV_DOUBLE_DELAY=1000)
go click:46:4 click:46:4
ttl0; t0=$REPLY
ttl1; t1=$REPLY
rnames; rn=$REPLY
kt_test_start "a double click on a folder (os) of the other panel: that panel goes in (the title, prompt, listing), the left one stays"
if [[ $FM_RC == 0 && $t0 == *"/fix" && $t1 == *"/other/os" && $rn == '..|x|' && ${FM_ROW[22]} == *'/other/os$ '* ]]; then kt_test_pass ok
else kt_test_fail "rc $FM_RC [$t0] [$t1] [$rn] [${FM_ROW[22]}]"; fi
RUNENV=(FV_DOUBLE_DELAY=0.000001)
DIRS=("$MANY" "$OTHER")
go wheeld:6:5 wheeld:6:5 wheeld:6:5
lnames 3; n=$REPLY
mini0; m=$REPLY
kt_test_start "the wheel: three notches down scroll the page by three rows (f03 first), the focus stays on '..'"
if [[ $FM_RC == 0 && $n == 'f03|f04|f05|' && $m == '..' ]]; then kt_test_pass ok; else kt_test_fail "rc $FM_RC [$n] [$m]"; fi
go wheeld:6:5 wheeld:6:5 wheeld:6:5 wheelu:6:5
lnames 2; n=$REPLY
kt_test_start "... and one notch up scrolls back by one (f02 first)"
if [[ $FM_RC == 0 && $n == 'f02|f03|' ]]; then kt_test_pass ok; else kt_test_fail "rc $FM_RC [$n]"; fi
DIRS=("$FIX" "$OTHER")

kt_test_section "012: the drive dialog (Windows runtimes)"
WIN=0
if [[ $OSTYPE == cygwin* || $OSTYPE == msys* ]]; then WIN=1; fi
UNAVAIL=''
for L in Z Y X W V U T S R Q P O N M L K J I H G F E D; do if [[ ! -e $L:/ ]]; then UNAVAIL=$L; break; fi; done
tdirectory.getLogicalDrives >/dev/null 2>&1; REALD=$RESULT
# dlgrows: REPLY = the dialog's list rows of the snapshot 1, '|' after each ('' for none)
dlgrows() {
    local -a sv=("${FM_ROW[@]}")
    local sg=$FM_GRID y t s=''
    fm_screen "$TMP/snap.1" 80 24
    for y in "${!FM_ROW[@]}"; do
        t=${FM_ROW[y]:26:28}
        if [[ ${FM_ROW[y]:25:1} == '╔' ]]; then s+="T$t|"
        elif [[ ${FM_ROW[y]:25:1} == '║' && ${t// /} != '' && $t != *'▀'* ]]; then s+="${t// /}|"; fi
    done
    FM_ROW=("${sv[@]}") FM_GRID=$sg
    REPLY=${s// /}
}
kt_test_start "Alt+F1 on a Windows runtime: the dialog 'Left drive' lists every drive of tdirectory.getLogicalDrives with OK and Cancel (SKIP: ENV elsewhere)"
if (( WIN )); then
    SNAP=$TMP/snap
    go altf1 tab tab enter
    SNAP=''
    nsnap; ns=$REPLY
    dlgrows; r=$REPLY
    want=''
    n=0
    for d in $REALD; do (( n++ < 10 )) && want+=$d'|'; done
    ttl0; t=$REPLY
    if [[ $FM_RC == 0 && $ns == 1 && $r == *Leftdrive* && $r == *"|$want"* && $r == *'OK'*'Cancel'* && $t == *"/fix" ]]; then kt_test_pass "$r"
    else kt_test_fail "rc $FM_RC snaps $ns [$r] want [$want] [$t]"; fi
else kt_test_pass "SKIP: ENV not a Windows runtime ($OSTYPE)"; fi

kt_test_start "a fake drive list (C: and one letter no drive has): Enter loads the first drive's root into the left panel (title C:/, prompt, no '..'), the right panel and the active side as they were (SKIP: ENV elsewhere)"
if (( WIN )) && [[ -n $UNAVAIL ]]; then
    tdirectory.getLogicalDrives() { RESULT="C: $UNAVAIL:"; }
    go altf1 enter
    ttl0; t0=$REPLY
    ttl1; t1=$REPLY
    lnames 2; n=$REPLY
    active; ac=$REPLY
    G0=$FM_GRID
    if [[ $FM_RC == 0 && -z $FM_ERR && $t0 == C:/ && $t1 == *"/other" && ${FM_ROW[22]} == 'C:/$ '* && $n != '..|'* && $ac == 0 ]]; then kt_test_pass ok
    else kt_test_fail "rc $FM_RC err [$FM_ERR] [$t0] [$t1] [${FM_ROW[22]}] [$n] active $ac"; fi
    kt_test_start "Alt+F2: the same for the right panel (title C:/), the left one and the active side as they were"
    go altf2 enter
    ttl0; t0=$REPLY
    ttl1; t1=$REPLY
    active; ac=$REPLY
    SNAP=$TMP/snap
    go altf2 tab tab enter
    SNAP=''
    dlgrows; r=$REPLY
    if [[ $FM_RC == 0 && $t0 == *"/fix" && $t1 == C:/ && $ac == 0 && $r == *Rightdrive* ]]; then kt_test_pass ok; else kt_test_fail "rc $FM_RC [$t0] [$t1] active $ac [$r]"; fi
    kt_test_start "a drive that cannot be read (no media): the message box names it, the panel stays as it was"
    SNAP=$TMP/snap
    go altf1 down enter enter
    SNAP=''
    nsnap; ns=$REPLY
    boxtext 2; bt=$REPLY
    ttl0; t0=$REPLY
    if [[ $FM_RC == 0 && $ns == 2 && $bt == "CannotreadfolderX:/:doesnotexist" || ( $FM_RC == 0 && $ns == 2 && $bt == "Cannotreadfolder$UNAVAIL:/:doesnotexist" ) ]] && [[ $t0 == *"/fix" ]]; then kt_test_pass ok
    else kt_test_fail "rc $FM_RC snaps $ns [$bt] [$t0]"; fi
    kt_test_start "Cancel (Tab, Tab, Enter) loads nothing"
    go altf1 down tab tab enter
    ttl0; t0=$REPLY
    if [[ $FM_RC == 0 && $t0 == *"/fix" && $FM_GRID != '' ]]; then kt_test_pass ok; else kt_test_fail "rc $FM_RC [$t0]"; fi
else kt_test_pass "SKIP: ENV not a Windows runtime ($OSTYPE) or every drive letter is taken"; fi

kt_test_start "elsewhere (OSTYPE not cygwin / msys, emulated): Alt+F1 and Alt+F2 do nothing, no dialog"
RUNENV=(OSTYPE=linux-gnu)
SNAP=$TMP/snap
go
G0=$FM_GRID
go altf1 altf2
SNAP=''
nsnap; ns=$REPLY
if [[ $FM_RC == 0 && -z $FM_ERR && $ns == 0 && $FM_GRID == "$G0" ]]; then kt_test_pass ok; else kt_test_fail "rc $FM_RC err [$FM_ERR] snaps $ns: the screen differs=$([[ $FM_GRID == "$G0" ]] && echo 0 || echo 1)"; fi
RUNENV=()

kt_test_section "012: Ctrl+U in detail (both views pulled, every array and flag travels)"
DIRS=("$FIX" "$OTHER")
HK=()
HK[kbF12]='dump "$TMP/d.1"; HK[kbF12]=""'
go down down tab down ctrlu f12
getd "$TMP/d.1"
mini0; m0=$REPLY
mini1; m1=$REPLY
kt_test_start "Ctrl+U after the left focus went to row 2 (zdir) and the right one to row 1 (os): the left panel (now /other) has os, the right one (/fix) zdir"
if [[ $FM_RC == 0 && ${DUMP[2]-} == 1 && ${DUMP[3]-} == 2 && $m0 == os && $m1 == zdir ]]; then kt_test_pass ok; else kt_test_fail "rc $FM_RC [${DUMP[2]-}] [${DUMP[3]-}] [$m0] [$m1]"; fi
go ctrlu down enter
ttl0; t=$REPLY
kt_test_start "after Ctrl+U Enter on a folder of the swapped listing goes in (its kinds came along): /other/os"
if [[ $FM_RC == 0 && $t == *"/other/os" ]]; then kt_test_pass ok; else kt_test_fail "rc $FM_RC [$t]"; fi
go ctrlu enter
ttl0; t=$REPLY
mini0; m=$REPLY
# (the end of the folder's name: the title cuts a long one at its left)
kt_test_start "after Ctrl+U Enter on '..' goes up with the focus on 'other' (the '..' row moved with the listing)"
if [[ $FM_RC == 0 && $t == *"${TMP: -12}" && $m == other ]]; then kt_test_pass ok; else kt_test_fail "rc $FM_RC [$t] [$m]"; fi
go ctrlu ins f12
getd "$TMP/d.1"
kt_test_start "after Ctrl+U Ins on '..' marks nothing (the '..' row moved with the listing)"
if [[ $FM_RC == 0 && ${DUMP[6]-?} == '' && ${DUMP[8]-?} == '' ]]; then kt_test_pass ok; else kt_test_fail "rc $FM_RC [${DUMP[6]-?}] [${DUMP[8]-?}]"; fi
INJ[sub]='l 1'
go ctrlu f12
rn=${FM_ROW[3]:40:40}
kt_test_start "a link to a folder (injected) keeps its '~' mark and its place among the folders across Ctrl+U"
if [[ $FM_RC == 0 && $rn == *'~sub'* ]]; then kt_test_pass ok; else kt_test_fail "rc $FM_RC [$rn]"; fi
go ctrlu tab down enter
ttl1; t=$REPLY
kt_test_start "... and Enter on it goes in (the link's flag came along): /fix/sub"
if [[ $FM_RC == 0 && $t == *"/fix/sub" ]]; then kt_test_pass ok; else kt_test_fail "rc $FM_RC [$t]"; fi
INJ=()
HK[kbF11]='__FV_FM_INC[0]=1; fv.fm._push 0; HK[kbF11]=""'
go f11 ctrlu
kt_test_start "the incomplete flag goes with its listing: the divider line says ' incomplete ' over the right panel after Ctrl+U, not the left one"
if [[ $FM_RC == 0 && ${FM_ROW[19]:40:40} == *' incomplete '* && ${FM_ROW[19]:0:40} != *incomplete* ]]; then kt_test_pass ok; else kt_test_fail "rc $FM_RC [${FM_ROW[19]}]"; fi
HK=()
SZA=$TMP/sza SZB=$TMP/szb
fm_mk "$SZA" ä1 ä2
fm_mk "$SZB" ö1 ö2
printf '%0100d' 0 > "$SZA/ä1"
printf '%05d' 0 > "$SZA/ä2"
printf '#!/bin/sh\n' > "$SZB/ö1"
chmod 755 "$SZB/ö1"
printf '%02000d' 0 > "$SZB/ö2"
touch -t 200101010101 "$SZB/ö1"
touch -t 200301010101 "$SZB/ö2"
touch -t 200501010101 "$SZA/ä1"
touch -t 200101010101 "$SZA/ä2"
xm=' '
if [[ -x $SZB/ö1 ]]; then xm='*'; fi
DIRS=("$SZA" "$SZB")
go ctrlu
kt_test_start "the cached size, date and name cells and the modes go with the listing: after Ctrl+U the left panel shows ${xm}ö1, 10 and 2001-01-01 01:01, the right one ä1 and 100"
if [[ $FM_RC == 0 && ${FM_ROW[3]:0:40} == *"${xm}ö1 "*' 10│'*'2001-01-01 01:01'* && ${FM_ROW[3]:40:40} == *' ä1 '*' 100│'* ]]; then kt_test_pass ok
else kt_test_fail "rc $FM_RC [${FM_ROW[3]}]"; fi
HK[kbF11]='fv.fm._set 0 sort size; HK[kbF11]=""'
go ctrlu f11
lnames 3; n=$REPLY
kt_test_start "after Ctrl+U a sort by size uses the swapped sizes (ö1 10 bytes before ö2 2000)"
if [[ $FM_RC == 0 && $n == '..|ö1|ö2|' ]]; then kt_test_pass ok; else kt_test_fail "rc $FM_RC [$n]"; fi
HK[kbF11]='fv.fm._set 0 sort mtime; HK[kbF11]=""'
go ctrlu f11
lnames 3; n=$REPLY
kt_test_start "... and a sort by modify time the swapped times (ö1 2001 before ö2 2003)"
if [[ $FM_RC == 0 && $n == '..|ö1|ö2|' ]]; then kt_test_pass ok; else kt_test_fail "rc $FM_RC [$n]"; fi
HK=()
DIRS=("$FIX" "$OTHER")
HK[kbF12]='dump "$TMP/d.1"; HK[kbF12]=""'
go down ins f12
getd "$TMP/d.1"
kt_test_start "Ins on a row that is not '..' is the list's own: the row is marked (mirror) and the focus moves down"
if [[ $FM_RC == 0 && ${DUMP[6]-} == 1 && ${DUMP[2]-} == 2 ]]; then kt_test_pass ok; else kt_test_fail "rc $FM_RC mirror [${DUMP[6]-}] focus [${DUMP[2]-}]"; fi
go down space f12
getd "$TMP/d.1"
kt_test_start "Space on a row that is not '..': the command line's (stage 11, Q9), no mark, the focus stays"
if [[ $FM_RC == 0 && ${DUMP[6]-?} == "" && ${DUMP[2]-} == 1 ]]; then kt_test_pass ok; else kt_test_fail "rc $FM_RC mirror [${DUMP[6]-}] focus [${DUMP[2]-}]"; fi

# (the attribute of an empty array is an unset value: a caller's set -u stopped the swap)
xch() {
    set -u
    local -a a=() b=([3]=x)
    local -A c=() d=([k]=v)
    fv.fm._xchg a b; fv.fm._xchg d c
    [[ $- == *u* ]] || printf 'set -u lost '
    printf '%s' "${!a[*]}=${a[*]} ${#b[@]} ${!c[*]}=${c[*]} ${#d[@]}"
}
r=$(xch 2>&1)
kt_test_start "the swap of an empty array under a caller's set -u (indexed and associative; set -u is kept)"
if [[ $r == '3=x 0 k=v 0' ]]; then kt_test_pass ok; else kt_test_fail "[$r]"; fi

kt_test_section "012: fv.fm._push's scroll rules and the model without a view"
DIRS=("$BIG" "$OTHER")
HK=()
HK[kbF11]='__FV_FM_FOC[0]=50; __FV_FM_TOP[0]=0; fv.fm._push 0; HK[kbF11]=""'
go f11
lnames 1; n=$REPLY
kt_test_start "full: the focus (row 50) below the page: the page scrolls so that it is the last row (f34 first)"
if [[ $FM_RC == 0 && $n == 'f34|' ]]; then kt_test_pass ok; else kt_test_fail "rc $FM_RC [$n]"; fi
HK[kbF11]='__FV_FM_FOC[0]=3; __FV_FM_TOP[0]=34; fv.fm._push 0; HK[kbF11]=""'
go f11
lnames 1; n=$REPLY
kt_test_start "full: the focus (row 3) above the page: the page scrolls so that it is the first row (f03 first)"
if [[ $FM_RC == 0 && $n == 'f03|' ]]; then kt_test_pass ok; else kt_test_fail "rc $FM_RC [$n]"; fi
HK[kbF11]='__FV_FM_FOC[0]=60; __FV_FM_TOP[0]=60; fv.fm._push 0; HK[kbF11]=""'
go f11
lnames 1; n=$REPLY
kt_test_start "full: a top row past the list's last page is clamped (the page full: f44 first)"
if [[ $FM_RC == 0 && $n == 'f44|' ]]; then kt_test_pass ok; else kt_test_fail "rc $FM_RC [$n]"; fi
HK[kbF11]='fv.fm._set 0 mode brief; __FV_FM_FOC[0]=50; __FV_FM_TOP[0]=0; fv.fm._push 0; HK[kbF11]=""'
go f11
lnames 1; n=$REPLY
kt_test_start "brief: the focus (row 50) right of the page: the page scrolls by columns so that it is in the second one (f17 first)"
if [[ $FM_RC == 0 && $n == 'f17|' ]]; then kt_test_pass ok; else kt_test_fail "rc $FM_RC [$n]"; fi
HK[kbF11]='fv.fm._set 0 mode brief; __FV_FM_FOC[0]=3; __FV_FM_TOP[0]=17; fv.fm._push 0; HK[kbF11]=""'
go f11
lnames 1; n=$REPLY
kt_test_start "brief: the focus (row 3) left of the page: the page scrolls back to its column ('..' first)"
if [[ $FM_RC == 0 && $n == '..|' ]]; then kt_test_pass ok; else kt_test_fail "rc $FM_RC [$n]"; fi
DIRS=("$MANY" "$OTHER")
HK[kbF11]='fv.fm._set 0 mode brief; __FV_FM_FOC[0]=20; __FV_FM_TOP[0]=17; fv.fm._push 0; HK[kbF11]=""'
go f11
lnames 1; n=$REPLY
kt_test_start "brief: a list that fits in the two columns (31 rows) has no top row scrolled off: '..' first"
if [[ $FM_RC == 0 && $n == '..|' ]]; then kt_test_pass ok; else kt_test_fail "rc $FM_RC [$n]"; fi
HK=()
kt_test_start "no view for the panel: fv.fm._pull, _push and _center change nothing and make no array behind it"
out=$( __FV_FM_P=(); __FV_FM_FOC[0]=5; __FV_FM_TOP[0]=7; fv.fm._pull 0; fv.fm._push 0; fv.fm._center 0
    printf '%s/%s' "${__FV_FM_FOC[0]}" "${__FV_FM_TOP[0]}"; if declare -p _data >/dev/null 2>&1; then printf ' data'; fi )
if [[ $out == 5/7 ]]; then kt_test_pass ok; else kt_test_fail "[$out]"; fi

kt_test_section "012: more of the mouse and the roots"
DMANY=$TMP/dmany
names=()
for (( i = 1; i <= 30; i++ )); do printf -v n 'd%02d' "$i"; names+=("$n/"); done
fm_mk "$DMANY" "${names[@]}"
DIRS=("$DMANY" "$OTHER")
RUNENV=(FV_DOUBLE_DELAY=1000)
go wheeld:6:5 wheeld:6:5 wheeld:6:5 click:6:3 click:6:3
ttl0; t=$REPLY
kt_test_start "a double click on a scrolled page (three quick wheel notches: 1 + 4 + 4 rows): the row under the mouse (the page's first, d09), not the list's first row"
if [[ $FM_RC == 0 && $t == *"/dmany/d09" ]]; then kt_test_pass ok; else kt_test_fail "rc $FM_RC [$t]"; fi
DIRS=("$FIX" "$OTHER")
HK[kbF12]='dump "$TMP/d.1"; HK[kbF12]=""'
go click:6:7 click:6:7 down ins f12
getd "$TMP/d.1"
kt_test_start "after a double click on a file the list's marks work again: Down, Ins marks the next row (b.txt, row 5)"
if [[ $FM_RC == 0 && ${DUMP[6]-} == 5 ]]; then kt_test_pass ok; else kt_test_fail "rc $FM_RC mirror [${DUMP[6]-}]"; fi
RUNENV=()
INJ[a.txt]='l 2'
SNAP=$TMP/snap
go down down down down enter enter
SNAP=''
nsnap; ns=$REPLY
fm_screen "$TMP/snap.1" 80 24
bx=-1 t=''
for y in "${!FM_ROW[@]}"; do
    (( y )) || continue
    if [[ ${FM_ROW[y]} == *╔* ]]; then pre=${FM_ROW[y]%%╔*}; bx=${#pre} t=${FM_ROW[y]}; break; fi
done
kt_test_start "the message box is an error box 64 wide (columns 8-71) with the title Error"
if [[ $ns == 1 && $bx == 8 && ${t:71:1} == '╗' && $t == *Error* ]]; then kt_test_pass ok; else kt_test_fail "snaps $ns col [$bx] [$t]"; fi
go down down down down ctrlpgdn
nsnap; ns=$REPLY
kt_test_start "Ctrl+PgDn on a link to nothing does nothing (no box): only Enter says it points nowhere"
SNAP=''
if [[ $FM_RC == 0 && $ns == 0 ]]; then kt_test_pass ok; else kt_test_fail "rc $FM_RC snaps $ns"; fi
INJ=()
DIRS=(/ "$OTHER")
NOREAD=/
go enter ctrlpgdn ctrlpgup ins space altdot altdot
ttl0; t=$REPLY
kt_test_start "an empty list (the root, unreadable at the start): Enter, Ctrl+PgDn, Ctrl+PgUp, Ins, Space and Alt+. do nothing and break nothing"
if [[ $FM_RC == 0 && -z $FM_ERR && $t == / ]]; then kt_test_pass ok; else kt_test_fail "rc $FM_RC err [$FM_ERR] [$t]"; fi
SNAP=$TMP/snap
go ctrlr enter
SNAP=''
nsnap; ns=$REPLY
bt=''
if (( ns == 1 )); then boxtext 1; bt=$REPLY; fi
kt_test_start "Ctrl+R in a root that cannot be read at all: the message box (nothing above to climb to), the panel stays"
if [[ $FM_RC == 0 && $ns == 1 && $bt == 'Cannotreadfolder/:cannotbelisted' ]]; then kt_test_pass ok; else kt_test_fail "rc $FM_RC snaps $ns [$bt]"; fi
NOREAD=''
DIRS=("$FIX" "$OTHER")

DIRS=(--fv-size 60x20 "$FIX" "$OTHER")
INJ[a.txt]='l 2'
SNAP=$TMP/snap
go down down down down enter enter
SNAP=''
INJ=()
fm_screen "$TMP/snap.1" 60 20
bx=-1 t=''
for y in "${!FM_ROW[@]}"; do
    (( y )) || continue
    if [[ ${FM_ROW[y]} == *╔* ]]; then pre=${FM_ROW[y]%%╔*}; bx=${#pre} t=${FM_ROW[y]}; break; fi
done
kt_test_start "on a 60-wide screen the message box is as wide as the desktop (columns 0-59), not 64"
if [[ $bx == 0 && ${t:59:1} == '╗' ]]; then kt_test_pass ok; else kt_test_fail "col [$bx] [$t]"; fi
DIRS=("$FIX" "$OTHER")
DBIG=$TMP/dbig
names=()
for (( i = 1; i <= 60; i++ )); do printf -v n 'd%02d' "$i"; names+=("$n/"); done
fm_mk "$DBIG" "${names[@]}"
DIRS=("$DBIG" "$OTHER")
HK[kbF11]='fv.fm._set 0 mode brief; __FV_FM_FOC[0]=60; __FV_FM_TOP[0]=0; fv.fm._push 0; HK[kbF11]=""'
RUNENV=(FV_DOUBLE_DELAY=1000)
go f11 click:26:15 click:26:15
ttl0; t=$REPLY
mini0; m=$REPLY
kt_test_start "brief mode, scrolled to the end: a double click on the empty part of the second column (below the last row, past the list) enters nothing"
if [[ $FM_RC == 0 && $t == *"/dbig" && $m == d60 ]]; then kt_test_pass ok; else kt_test_fail "rc $FM_RC [$t] [$m]"; fi
RUNENV=()
HK=()
ONE=$TMP/one
fm_mk "$ONE" d1/
DIRS=("$ONE" "$OTHER")
HK[kbF11]='__FMFV_0_ord=(); __FV_FM_UP[0]=; fv.fm._push 0; HK[kbF11]=""'
go f11 enter ctrlpgdn
ttl0; t=$REPLY
kt_test_start "a panel with no row at all (everything hidden in a root): Enter and Ctrl+PgDn do nothing, not enter the first entry of the arrays"
if [[ $FM_RC == 0 && -z $FM_ERR && $t == *"/one" ]]; then kt_test_pass ok; else kt_test_fail "rc $FM_RC err [$FM_ERR] [$t]"; fi
HK=()
DIRS=("$FIX" "$OTHER")

kt_test_section "012: the drive dialog's edges"
kt_test_start "an empty drive list: Alt+F1 shows no dialog (SKIP: ENV elsewhere)"
if (( WIN )); then
    tdirectory.getLogicalDrives() { RESULT=''; }
    SNAP=$TMP/snap
    go altf1
    SNAP=''
    nsnap; ns=$REPLY
    if [[ $FM_RC == 0 && $ns == 0 ]]; then kt_test_pass ok; else kt_test_fail "rc $FM_RC snaps $ns"; fi
else kt_test_pass "SKIP: ENV not a Windows runtime ($OSTYPE)"; fi
kt_test_start "twelve drives: the list shows ten rows (a dialog 16 rows high), the rest by scrolling (SKIP: ENV elsewhere)"
if (( WIN )); then
    tdirectory.getLogicalDrives() { RESULT='C: D: E: F: G: H: I: J: K: L: M: N:'; }
    SNAP=$TMP/snap
    go altf1 tab tab enter
    SNAP=''
    nsnap; ns=$REPLY
    fm_screen "$TMP/snap.1" 80 24
    hh=0
    for y in "${!FM_ROW[@]}"; do if [[ ${FM_ROW[y]:25:1} == '╔' || ${FM_ROW[y]:25:1} == '║' || ${FM_ROW[y]:25:1} == '╚' ]]; then hh=$(( hh + 1 )); fi; done
    if [[ $FM_RC == 0 && $ns == 1 && $hh == 16 ]]; then kt_test_pass ok; else kt_test_fail "rc $FM_RC snaps $ns height $hh"; fi
else kt_test_pass "SKIP: ENV not a Windows runtime ($OSTYPE)"; fi

kt_test_section "012: PATH='' (no fork on these key paths)"
KEYS=(ins space altdot altdot ctrlu ctrlu down down down enter ctrlpgdn ctrl:X ctrl:V tab ctrlu tab click:6:5 click:6:5 wheeld:6:5)
go "${KEYS[@]}"
GF=$FM_GRID
rcf=$FM_RC
POST="PATH=''"
RUNENV=(OSTYPE=linux-gnu)
go "${KEYS[@]}" altf1 altf2
POST=''
RUNENV=()
kt_test_start "Ins, Space, Alt+., Ctrl+U, a file's Enter and Ctrl+PgDn, dropped WordStar keys, Tab, clicks, the wheel: rc 0, nothing on stderr, the screen as with a PATH"
if [[ $rcf == 0 && $FM_RC == 0 && -z $FM_ERR && -z $FM_VT && $FM_GRID == "$GF" ]]; then kt_test_pass ok
else kt_test_fail "rc $rcf / $FM_RC err [$FM_ERR] vt [$FM_VT]: same screen=$([[ $FM_GRID == "$GF" ]] && echo 1 || echo 0)"; fi

kt_test_log "012_NavKeys.sh completed"
