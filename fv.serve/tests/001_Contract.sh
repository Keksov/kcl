#!/usr/bin/env bash
# 001_Contract.sh - fv.serve follows the kcl contract (kcl README §1) and the
# 5a-1 rules of the design (P5_DESIGN.md §6.3, §8.1 row 001): the source
# parses; the API of the stage (the wire, the id table, the number guard,
# hello / sync / quit) and fv.dlg's closure loaded by name; the state's
# defaults and the range table of §6.3; the unit loads under set -eu (twice;
# by name); the main path (the in-process driver over a command file, the id
# table, the number guard) under set -eu; a re-source and `kk.unit --forget
# fv.serve` + a re-source keep it working; a failing check returns under set
# -e; nothing on stdout but event lines (and nothing at all from the load);
# no stray globals or functions; fork-free: PATH='' over the main path and the
# static scan (no forking construct on any code line); the safety scan (no
# eval, no here-string, no printf format from a variable, every unset is
# `unset -v '…'`); the frame names §4.5's loop detection relies on (5a-2)
# exist. Stage 5a-2's rows: the loop's API and defaults, TServeApp's bodies
# registered in fv.views' elision table (P5-3), a headless session
# (fv.serve.main) under set -eu and under PATH=''. Stage 5a-3's rows: its
# API, the verbs table (VERB, NF; FOK unchanged), the range table's new
# kinds, every 5a-3 verb on the main path and in a session (set -eu,
# PATH=''). Stage 5a-4's rows: its API and state, press / type / click in
# VERB and FOK, FV's key table (`press` names), the events of a session
# with injected input under set -eu and PATH=''. Stage 5b-1's rows: its
# API, exec in VERB / NF (not in FOK), an exec / close in a session under
# set -eu and PATH=''. Stage 5b-2's rows: dlg in VERB (not in FOK, no NF),
# fv.dlg's friend names, a dlg answered and a gauge refused in a session
# under set -eu and PATH=''. Stage 5b-3's rows: status / menubar in VERB
# (not in FOK, no NF), fv.menus' friend names, a status key and a menu key
# in a session under set -eu and PATH=''. RA-1: the sourced face
# (fv.serve.main) under a readonly LC_ALL (C.UTF-8, C) gives the same
# session, with no 'readonly variable' line; the split read forced under a
# readonly C.UTF-8 (its own branch) reads a piped session in two pieces
# with a UTF-8 field.

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fvserve_testlib.sh"
fvsv_init "$(basename "$0" .sh)" "$@"

UNIT="$(cd "$FVSV_TESTS_DIR/.." && pwd)/fv.serve.sh"
KBOOL="$(cd "$FVSV_TESTS_DIR/../../.." && pwd)/kbool.sh"
TMP=$FVW_TMP
T=$'\t'
{
    printf 'hello\nhello\t1\n# a comment\n\nsync\ta\\tb\\\\c\\nd\nsync\t\\-\nsync\tcr\r\n'
    printf 'bogus\nsync\tbad\\q\nsync\t1\t2\nhello\t-5\n'
    printf '%070000d\n' 0
    printf 'quit\nsync\tafter\n'
} > "$TMP/main.cmds"
# 5a-3's verbs (the in-process driver: show and dump refused; a session:
# all of them run), the window closed at the end (no list array left)
{
    printf 'window\tw\t0\t0\t30\t10\tW\t1\ninput\ti\tw\t0\t0\t10\t5\tv\tpassword\nlabel\tl\tw\t0\t1\t5\t~L~\ti\n'
    printf 'check\tc\tw\t0\t2\t10\t1\ta\nradio\tr\tw\t0\t3\t10\t2\tp\tq\nlist\tm\tw\t0\t5\t10\t3\tmulti\n'
    printf 'items\tm\tset\tx\ty\nitems\tm\tadd\tz\nitems\tr\tadd\ts\nset\tm\t1\t0\nset\tr\t1\nset\tc\t1\nset\ti\tw\n'
    printf 'button\tb\tw\t0\t8\t8\tOK\tcmOK\tdefault\ntext\tt\tw\t12\t0\t10\t2\thi\\nho\ntitle\tw\tT\ntitle\tb\tGo\n'
    printf 'set\tt\tyo\nenable\tb\t0\nhide\tt\nfocus\ti\nget\tm\nget\tb\ngetall\tw\nshow\tw\ndump\nclose\tw\nbogus\n'
} > "$TMP/build.cmds"
# 5a-4's injected input and its events (a session)
{
    printf 'dialog\td\t\t\t30\t8\tD\ninput\ti\td\t0\t0\t10\t5\nbutton\tb\td\t0\t2\t8\tOK\tcmOK\tdefault\nshow\td\n'
    printf 'type\tab\npress\tkbF5\nclick\t0\t23\npress\tkbEnter\nsync\ts\n'
    # (5b-1: exec of the shown d, Esc; exec of e, its close)
    printf 'exec\td\npress\tkbEsc\ndialog\te\t\t\t20\t6\tE\nexec\te\nclose\te\n'
    # (5b-2: a dlg answered, a gauge refused)
    printf 'dlg\tn\t--inputbox\tN\t0\t0\ntype\tab\npress\tkbEnter\ndlg\tg\t--gauge\tG\t0\t0\n'
    # (5b-3: a status key, a menu key, both removed)
    printf 'status\tS\tkbF2\tcmS\npress\tkbF2\nmenubar\titem\tM\t\tkbF3\tcmM\t0\npress\tkbF3\nstatus\nmenubar\nquit\n'
} > "$TMP/ev.cmds"
WANT_EV="hello${T}fvserve${T}1${T}80${T}24
changed${T}d${T}i${T}ab
key${T}d${T}i${T}kbF5${T}\\-
click${T}\\-${T}\\-${T}0${T}23${T}1${T}0
command${T}d${T}cmOK${T}b
sync${T}s
result${T}d${T}cmCancel${T}i${T}ab
result${T}e${T}cmCancel
closed${T}e${T}cmClose
answer${T}n${T}0${T}ab
error${T}18${T}refused${T}a gauge in dlg (the server reads no percentages)
command${T}\\-${T}cmS${T}\\-
command${T}\\-${T}cmM${T}\\-
bye${T}quit"
WANT_MAIN="hello${T}fvserve${T}1${T}80${T}24
hello${T}fvserve${T}1${T}80${T}24
sync${T}a\\tb\\\\c\\nd
sync${T}\\-
sync${T}cr
error${T}8${T}unknown-command${T}bogus
error${T}9${T}bad-escape${T}bad\\\\q
error${T}10${T}bad-args${T}sync takes at most 1 fields (got 2)
error${T}11${T}bad-number${T}VERSION -5 not in 1..999999
error${T}12${T}line-too-long${T}more than 65536 characters"

kt_test_section "001: the kcl contract"

kt_test_start "the unit source parses"
if err="$(bash -n "$UNIT" 2>&1)"; then kt_test_pass "bash -n clean"; else kt_test_fail "bash -n: $err"; fi

kt_test_start "the API of 5a-1, fv.dlg's closure loaded (fv.dlg, fv.app, fv.dialogs)"
miss=''
for f in fv.serve._reset fv.serve._esc fv.serve._out fv.serve._err fv.serve._hello fv.serve._take fv.serve._cut fv.serve._lf fv.serve._unesc \
    fv.serve._split fv.serve._line fv.serve._feed fv.serve._idok fv.serve._keyok fv.serve._cmdok fv.serve._num \
    fv.serve._numf fv.serve._idNew fv.serve._id fv.serve._idFree fv.serve._nf fv.serve._cmd \
    fv.serve._now fv.serve._inject fv.serve._poll fv.serve._drain fv.serve._loop fv.serve._end fv.serve._getEvent \
    fv.serve._noStatus fv.serve._register fv.serve._say fv.serve.main TServeApp.new \
    fv.serve._mk fv.serve._clean fv.serve._words fv.serve._kind fv.serve._opt fv.serve._nums fv.serve._val \
    fv.serve._pairs fv.serve._forget fv.serve._lfree fv.serve._dropAll fv.serve._win fv.serve._ctl fv.serve._op \
    fv.serve._kbInit fv.serve._keyname fv.serve._inp fv.serve._mkClear fv.serve._focus fv.serve._got fv.serve._evts \
    fv.serve._chg fv.serve._click fv.serve._first fv.serve._nosel fv.serve._close fv.serve._exec fv.serve._dlg \
    fv.serve._bar fv.serve._sl fv.serve._desk fv.serve._cmdEv fv.serve._main fv.serve._net \
    fv.dlg.run TApplication.new TDialog.new; do
    declare -F "$f" >/dev/null || miss+=" $f"
done
if [[ -z $miss ]]; then kt_test_pass ok; else kt_test_fail "missing:$miss"; fi

kt_test_start "the state's defaults: protocol 1, the cap 65536 (M1), events on fd 1, the id tables associative"
s="$__FVS_PROTO $__FVS_CAP $__FVS_OFD $__FVS_SEQ [$__FVS_PART] $__FVS_DISC $__FVS_EOF [$__FVS_QUIT] $__FVS_RC ${__FVS_ID2V@a}${__FVS_V2ID@a}${__FVS_KIND@a}${__FVS_RANGE@a} ${__FVS_F@a}"
if [[ $s == '1 65536 1 0 [] 0 0 [] 0 AAAA a' ]]; then kt_test_pass "$s"; else kt_test_fail "$s"; fi

kt_test_start "the loop's defaults (5a-2): stdin, the timeouts 0.05 / 0.25 after 2 s, the 20 ms budget, no test hooks, the foreign-loop verbs of P5-15"
s="$__FVS_IFD $__FVS_TA $__FVS_TQ $__FVS_QAFTER $__FVS_BUDGET [$__FVS_NOW] [$__FVS_XCMD] ${__FVS_Q@a}${__FVS_INJ@a}${__FVS_STK@a} ${__FVS_FOK@a}${__FVS_LOOPK@a}"
fok=''
while IFS= read -r k; do fok+=" ${k#x}"; done < <(printf '%s\n' "${!__FVS_FOK[@]}" | LC_ALL=C sort)
if [[ "$s|$fok" == '0 0.05 0.25 2000000 20000 [] [] aaa AA| click dump get getall hello press quit sync type' ]]; then kt_test_pass "$s|$fok"; else kt_test_fail "$s|$fok"; fi

kt_test_start "the elision registration (P5-3): TServeApp's GetEvent and InitStatusLine bodies in __FV_VW_IMPL, TServeApp their owner (no dispatch per wake)"
s="${__FV_VW_IMPL[TServeApp.GetEvent]-} ${__FV_VW_IMPL[TServeApp.InitStatusLine]-} ${TServeApp_class_method_owner[GetEvent]-} ${TServeApp_class_method_owner[InitStatusLine]-} ${TServeApp_parent_class-}"
if [[ $s == 'fv.serve._getEvent fv.serve._noStatus TServeApp TServeApp TApplication' ]]; then kt_test_pass "$s"; else kt_test_fail "$s"; fi

kt_test_start "the range table holds §6.3's rows and 5a-3's (NUMBER, ENABLE, a list's W) (no range starts at 0 where fv divides: W, H, MAXLEN)"
want='bool=0 1;buttons=1 7;click.x=0 FV_SCREEN_W-1;click.y=0 FV_SCREEN_H-1;ctl.h=1 99;ctl.w=1 999;ctl.x=0 998;ctl.y=0 998;flags=0 15;index=0 999999;list.w=2 999;maxlen=1 65535;version=1 999999;win.h=3 FV_SCREEN_H;win.w=4 FV_SCREEN_W;win.x=0 FV_SCREEN_W-1;win.y=0 FV_SCREEN_H-1;winno=0 9;'
got=''
while IFS= read -r k; do got+="$k=${__FVS_RANGE[$k]};"; done < <(printf '%s\n' "${!__FVS_RANGE[@]}" | LC_ALL=C sort)
if [[ $got == "$want" ]]; then kt_test_pass ok; else kt_test_fail "got [$got]"; fi

kt_test_start "the verbs of 5a-3 (§2.1): each in the table VERB, a function of the unit; its field count in NF (check / radio / items: no limit); none in FOK but get / getall / dump (P5-15)"
bad=''
for v in window dialog text label input button check radio list items set get getall title enable focus show hide close dump; do
    f=${__FVS_VERB[x$v]-}
    [[ -n $f ]] && declare -F "$f" >/dev/null || bad+=" verb:$v"
    if [[ -n ${__FVS_FOK[x$v]-} && $v != get && $v != getall && $v != dump ]]; then bad+=" fok:$v"; fi
    if [[ -z ${__FVS_NF[$v]-} && $v != check && $v != radio && $v != items ]]; then bad+=" nf:$v"; fi
done
# (25 through 5b-2; 5b-3's status, menubar)
if [[ -z $bad && ${#__FVS_VERB[@]} == 27 ]]; then kt_test_pass ok; else kt_test_fail "${bad:-${#__FVS_VERB[@]} verbs}"; fi

kt_test_start "5b-1: exec in VERB (fv.serve._exec), NF 1, not in FOK (it runs only in the server's loops); CLX empty"
s="${__FVS_VERB[xexec]-} ${__FVS_NF[exec]-} [${__FVS_FOK[xexec]-}] [$__FVS_CLX]"
if [[ $s == 'fv.serve._exec 1 [] []' ]]; then kt_test_pass "$s"; else kt_test_fail "$s"; fi

kt_test_start "5b-2: dlg in VERB (fv.serve._dlg), no field limit in NF, not in FOK (a dlg sent while a dlg runs waits); fv.dlg's parser and its terminal options' table (the friend uses) exist"
s="${__FVS_VERB[xdlg]-} [${__FVS_NF[dlg]-}] [${__FVS_FOK[xdlg]-}] $(declare -F fv.dlg._parse) ${__FV_DL_TOPT@a}"
if [[ $s == 'fv.serve._dlg [] [] fv.dlg._parse A' ]]; then kt_test_pass "$s"; else kt_test_fail "$s"; fi
kt_test_start "5b-3: status / menubar in VERB (fv.serve._bar), no field limit in NF, not in FOK (blocked in a menu box); fv.menus' parser, menuBar and its message global (the friend uses) exist"
s="${__FVS_VERB[xstatus]-} ${__FVS_VERB[xmenubar]-} [${__FVS_NF[status]-}${__FVS_NF[menubar]-}] [${__FVS_FOK[xstatus]-}${__FVS_FOK[xmenubar]-}] $(declare -F fv.menus._mparse) $(declare -F fv.menus.menuBar) ${__FV_MN_ERR+set}"
if [[ $s == 'fv.serve._bar fv.serve._bar [] [] fv.menus._mparse fv.menus.menuBar set' ]]; then kt_test_pass "$s"; else kt_test_fail "$s"; fi

kt_test_start "5a-4: press / type / click in VERB (fv.serve._inp) and in FOK; NF type 1, click 4, press none; the events' state empty"
s="${__FVS_VERB[xpress]-} ${__FVS_VERB[xtype]-} ${__FVS_VERB[xclick]-} ${__FVS_FOK[xpress]-}${__FVS_FOK[xtype]-}${__FVS_FOK[xclick]-}"
s+=" ${__FVS_NF[type]-}${__FVS_NF[click]-}[${__FVS_NF[press]-}] ${#__FVS_MK[@]}[$__FVS_TCH][$__FVS_CLW]${#__FVS_CLV[@]}${#__FVS_VAL[@]} ${__FVS_MK@a}${__FVS_VAL@a}${__FVS_KB@a}"
if [[ $s == 'fv.serve._inp fv.serve._inp fv.serve._inp 111 14[] 0[][]00 aAA' ]]; then kt_test_pass "$s"; else kt_test_fail "$s"; fi

kt_test_start "5a-4: FV's key names (kb + Ctrl / Alt / Shift in this order + a base) pass, anything else is refused"
bad=''
for k in kbF5 kbF35 kbEnter kbEsc kbTab kbShiftTab kbCtrlA kbAltX kbAlt0 kbCtrlAltDel kbCtrlShiftHome kbAltShiftBack kbPgDn \
    kbCenter kbAltLftBrack kbCtrlBackslash kbSpace; do
    fv.serve._keyname "$k" || bad+=" refused:$k"
done
for k in '' kb kbCtrl kbAltCtrlA kbShiftCtrlA kbChar kbAltChar kbPaste kbF36 kbF0 kbf5 KBF5 kbF5x 'kbF5 ' kbCtrl_A 'kb$(id)' \
    'kb[A]' kbBogus kbCtrlCtrlA "kb${T}F5"; do
    if fv.serve._keyname "$k"; then bad+=" passed:[$k]"; fi
done
if [[ -z $bad ]]; then kt_test_pass ok; else kt_test_fail "$bad"; fi

expect_clean() {
    local out rc err
    kt_test_start "$1"
    out="$(bash -c "set -eu
$2
printf OK" 2>"$TMP/setu.err")"; rc=$?
    err="$(<"$TMP/setu.err")"
    if [[ $rc -eq 0 && $out == OK && -z $err ]]; then kt_test_pass "clean under set -eu"; else kt_test_fail "rc=$rc out='$out' stderr='$err'"; fi
}
# the main path: the driver over a command file (every kind of line of 5a-1),
# the id table, the number guard, refusals in if
MAIN="
fv.serve._reset
fv.serve._feed 0 < '$TMP/main.cmds' > '$TMP/main.ev'
[[ \$__FVS_QUIT == quit && \$__FVS_SEQ == 13 ]]
fv.serve._reset
fv.serve._idNew a1 dialog
[[ \$REPLY == __fvs_1 ]]
fv.serve._id a1
fv.serve._idFree a1
if fv.serve._id a1 > /dev/null; then exit 9; fi
fv.serve._numf x 5 ctl.x X
if fv.serve._numf x -1 ctl.x X; then exit 9; fi
fv.serve._split 'a\\tb'
if fv.serve._split 'a\\qb'; then exit 9; fi
fv.serve._keyok kbF5
fv.serve._cmdok cmOK
fv.serve._reset
fv.serve._feed 0 < '$TMP/build.cmds' > '$TMP/build.ev'
fv.serve._reset"

expect_clean "the unit loads under set -eu" "export KBOOL_IMAGE=off; source '$UNIT'"
expect_clean "loading it twice under set -eu is a no-op" "export KBOOL_IMAGE=off; source '$UNIT'; source '$UNIT'"
expect_clean "kk.uses fv.serve by name under set -eu (fv.dlg with it)" \
    "export KBOOL_IMAGE=off; source '$KBOOL'; kk.uses fv.serve; declare -F fv.serve._feed >/dev/null; declare -F fv.dlg.run >/dev/null"
expect_clean "the main path under set -eu" "export KBOOL_IMAGE=off; source '$UNIT'
$MAIN"

# the loop's main path: one headless session over the same file (fv.serve.main)
LOOP="
fv.serve.main --fv-headless --fv-size 60x20 --fv-idle 0.02,0.1 < '$TMP/main.cmds' > '$TMP/loop.ev'
[[ \$__FVS_QUIT == quit && -z \$__FVS_APP && -z \$FV_APP ]]
if fv.serve.main --bogus 2> /dev/null; then exit 9; fi
fv.serve.main --fv-headless --fv-size 40x12 < '$TMP/build.cmds' > '$TMP/build2.ev'
fv.serve.main --fv-headless < '$TMP/ev.cmds' > '$TMP/ev.ev'"
expect_clean "the loop's main path under set -eu (a headless session, a refused option)" "export KBOOL_IMAGE=off; source '$UNIT'
$LOOP"
kt_test_start "the loop's events: hello (the session's size) first, the main path's replies, bye quit last"
ev="$(<"$TMP/loop.ev")"
want="hello${T}fvserve${T}1${T}60${T}20
${WANT_MAIN//80${T}24/60${T}20}
bye${T}quit"
if [[ $ev == "$want" ]]; then kt_test_pass ok; else kt_test_fail "got [${ev//$T/⇥}]"; fi

# a readonly LC_ALL (RA-1): the command's environment cannot carry one
# (readonly does not cross exec), the sourced face can: fv.serve.main in a
# child shell that makes LC_ALL readonly itself gives the same session
for L in C.UTF-8 C; do
    "$BASH" -c "readonly LC_ALL=$L; export KBOOL_IMAGE=off; source '$UNIT'
fv.serve.main --fv-headless --fv-size 60x20 --fv-idle 0.02,0.1 < '$TMP/main.cmds' > '$TMP/ro.ev'" 2> "$TMP/ro.err"
    rc=$? ev="$(<"$TMP/ro.ev")" err="$(<"$TMP/ro.err")"
    kt_test_start "the sourced face under a readonly LC_ALL=$L: the session's events as above, rc 0, no 'readonly variable' line"
    if [[ $rc == 0 && $ev == "$want" && $err != *readonly* ]]; then kt_test_pass ok
    else kt_test_fail "rc=$rc err [${err:0:300}] got [${ev//$T/⇥}]"; fi
done
# the split read (bash < 5.3, forced here) has a branch of its own for a
# readonly LC_ALL (no prefix): a pipe in two pieces with a UTF-8 field
"$BASH" -c "readonly LC_ALL=C.UTF-8; export KBOOL_IMAGE=off; source '$UNIT'; __FVS_NSPLIT=1
fv.serve.main --fv-headless --fv-size 40x12 --fv-idle 0.02,0.1 < <(printf 'sync\ta\n'; sleep 0.2; printf 'sync\t\xd0\x96\xe2\x82\xac\nquit\n') > '$TMP/ro2.ev'" 2> "$TMP/ro.err"
rc=$? ev="$(<"$TMP/ro2.ev")" err="$(<"$TMP/ro.err")"
kt_test_start "the sourced face under a readonly LC_ALL=C.UTF-8, the split read forced: a piped session in two pieces, a field 'Ж€' echoed whole, rc 0, no 'readonly variable' line"
if [[ $rc == 0 && $ev == "hello${T}fvserve${T}1${T}40${T}12"$'\n'"sync${T}a"$'\n'"sync${T}Ж€"$'\n'"bye${T}quit" && $err != *readonly* ]]; then kt_test_pass ok
else kt_test_fail "rc=$rc err [${err:0:300}] got [${ev//$T/⇥}]"; fi

kt_test_start "the main path's events (every line kind of 5a-1; nothing after quit)"
ev="$(<"$TMP/main.ev")"
if [[ $ev == "$WANT_MAIN" ]]; then kt_test_pass ok; else kt_test_fail "got [${ev//$T/⇥}]"; fi

kt_test_start "5a-3's verbs on the main path (in-process: show / dump refused) and in a session (12 rows, bye eof)"
B1="value${T}m${T}1 0
value${T}b${T}Go
values${T}w${T}i${T}w${T}c${T}1${T}r${T}1${T}m${T}1 0"
B2="closed${T}w${T}cmClose${T}i${T}w${T}c${T}1${T}r${T}1${T}m${T}1 0
error${T}28${T}unknown-command${T}bogus"
ev="$(<"$TMP/build.ev")"
ev2=''
while IFS= read -r l; do if [[ $l == "row$T"* ]]; then ev2+=r; else ev2+=$l$'\n'; fi; done < "$TMP/build2.ev"
want2="hello${T}fvserve${T}1${T}40${T}12
$B1
rrrrrrrrrrrrdump${T}end
$B2
bye${T}eof
"
if [[ $ev == "$B1
error${T}25${T}refused${T}no desktop
error${T}26${T}refused${T}no screen
$B2" && $ev2 == "$want2" ]]; then kt_test_pass ok; else kt_test_fail "got [${ev//$T/⇥}] [${ev2//$T/⇥}]"; fi

kt_test_start "5a-4's injected input in a session: changed, key, click, command (the default button), sync; 5b-1's exec and close of a modal; bye"
ev="$(<"$TMP/ev.ev")"
if [[ $ev == "$WANT_EV" ]]; then kt_test_pass ok; else kt_test_fail "got [${ev//$T/⇥}]"; fi

expect_clean "a re-source and kk.unit --forget + re-source keep it working" "export KBOOL_IMAGE=off
source '$UNIT'
source '$UNIT'
kk.unit --forget fv.serve
source '$UNIT'
[[ \$__FVS_CAP == 65536 && \$__FVS_PROTO == 1 ]]
$MAIN"

kt_test_start "a failing check returns to the caller under set -e"
out="$(bash -c "set -e
export KBOOL_IMAGE=off
source '$UNIT'
if fv.serve._numf x abc win.w W; then echo got; else echo none\$?; fi
fv.serve._id 'no id' > /dev/null || echo rc\$?
echo end" 2>&1)"
if [[ $out == $'none1\nrc1\nend' ]]; then kt_test_pass ok; else kt_test_fail "out='$out'"; fi

kt_test_start "nothing on stdout from the load; only event lines from the driver (also inside \$( ))"
out="$(bash -c "
export KBOOL_IMAGE=off
x=\$(source '$UNIT')
source '$UNIT'
fv.serve._reset
y=\$(fv.serve._feed 0 < '$TMP/main.cmds')
printf '[%s]' \"\$x\"
printf '%s\n' \"\$y\" | while IFS= read -r l; do case \${l%%\$'\t'*} in hello|sync|error) ;; *) printf 'stray [%s]' \"\$l\" ;; esac; done" 2>&1)"
if [[ $out == '[]' ]]; then kt_test_pass ok; else kt_test_fail "out='$out'"; fi

kt_test_start "loading and using the unit leaves only its names behind (__FVS_*, fv.serve.*; fv.views' own tables, set once a view is made; no __SVFV_* array after the close)"
out="$(bash -c "
export LC_ALL=C.UTF-8 KBOOL_IMAGE=off
source '$KBOOL'
kk.uses fv.dlg
compgen -v | LC_ALL=C sort > '$TMP/v0'
compgen -A function | LC_ALL=C sort > '$TMP/f0'
source '$UNIT'
$MAIN
compgen -v | LC_ALL=C sort > '$TMP/v1'
compgen -A function | LC_ALL=C sort > '$TMP/f1'
" 2>&1)"
newv="$(comm -13 "$TMP/v0" "$TMP/v1" | grep -vE '^(__FVS_[A-Z0-9]+|__FV_VW_[A-Z0-9]+|REPLY|x|KK_UNIT_DIR|__kk_[a-z_]+|__KK_SITE_[A-Z0-9]+|TServeApp_[A-Za-z0-9_]+)$' | tr '\n' ' ')"
newf="$(comm -13 "$TMP/f0" "$TMP/f1" | grep -vE '^(fv\.serve\..*|TServeApp\.[A-Za-z_]+|__kkc\.TServeApp|__kkm\.TServeApp\.[A-Za-z]+)$' | tr '\n' ' ')"
if [[ -z $out && -z $newv && -z $newf ]]; then kt_test_pass ok; else kt_test_fail "stray vars: [$newv] functions: [$newf] output: [$out]"; fi

kt_test_section "001: fork-free"
kt_test_start "PATH='': the main path, no external command"
out="$(bash -c "
export KBOOL_IMAGE=off
source '$UNIT'
PATH=''
$MAIN
$LOOP
printf done" 2>&1)"
if [[ $out == done ]]; then kt_test_pass ok; else kt_test_fail "out='$out'"; fi

kt_test_start "the static scan: no forking construct on a code line of fv.serve.sh"
bad='' n=0 fn=''
while IFS= read -r l || [[ -n $l ]]; do
    n=$(( n + 1 ))
    if [[ $l =~ ^([A-Za-z_][A-Za-z0-9_.]*)\(\)\ \{ ]]; then fn=${BASH_REMATCH[1]}; fi
    if fvw_forks "$l"; then bad+=" $n(${fn:-file}):[$l]"; fi
done < "$UNIT"
if [[ -z $bad ]] && (( n > 200 )); then kt_test_pass "$n lines clean"; else kt_test_fail "${bad:-only $n lines}"; fi

kt_test_section "001: the safety rules (§6.3)"
kt_test_start "the safety scan: no eval, no here-string (64 KiB hangs the Windows runtimes), no printf format from a variable, every unset is \`unset -v '…'\` (never \"A[\$k]\")"
bad='' n=0
while IFS= read -r l || [[ -n $l ]]; do
    n=$(( n + 1 ))
    [[ $l =~ ^[[:space:]]*(#|$) ]] && continue
    l=${l%%[[:space:]]#*}
    if [[ $l =~ (^|[^A-Za-z0-9_.])eval([^A-Za-z0-9_]|$) ]]; then bad+=" eval@$n"; fi
    if [[ $l == *'<<<'* ]]; then bad+=" here-string@$n"; fi
    if [[ $l =~ printf[[:space:]]+(-v[[:space:]]+[^[:space:]]+[[:space:]]+)?[^\'[:space:]] ]]; then bad+=" printf@$n"; fi
    if [[ $l =~ (^|[^A-Za-z0-9_.])unset([[:space:]]|$) && ! $l =~ (^|[^A-Za-z0-9_.])unset\ -v\ \'[^\']*\'(\ \'[^\']*\')*\;?\ *(fi)?$ ]]; then bad+=" unset@$n"; fi
done < "$UNIT"
if [[ -z $bad ]]; then kt_test_pass "$n lines"; else kt_test_fail "$bad"; fi

kt_test_start "the frame names §4.5's loop detection reads (5a-2) exist"
miss=''
for f in fv.views._groupExecute fv.menus._mvExecute fv.views.dragView fv.views._dragNext fv.views.mouseEvent \
    fv.views._track fv.views._trackDrain fv.app._getEvent fv.views._virt kk._exec; do
    declare -F "$f" >/dev/null || miss+=" $f"
done
if [[ -z $miss ]]; then kt_test_pass ok; else kt_test_fail "missing:$miss"; fi

kt_test_log "001_Contract.sh completed"
