#!/usr/bin/env bash
# 016_Times.sh - --fv-times FILE (stage 4e, design §4.2 / §6.2: the marks the
# bench's fvdlg suite reads), with --fv-headless only:
#   * the command (bin/fvdlg): FILE gets `loaded`, `frame`, `exit` in this
#     order, each `NAME EPOCHREALTIME`, the numbers not decreasing (msgbox,
#     menu, inputbox, an infobox's one paint, a gauge with its stdin from a
#     file); the lines are appended (a second call adds three more);
#   * the sourced face (fv.dlg.run): `frame`, `exit` (no `loaded`: only
#     bin/fvdlg notes it); a call that ends before its first event read
#     (a refusal) leaves only `exit`; the one-shot swap of TDlgApp.GetEvent
#     is put back after every call (also Esc, an error); a call without
#     --fv-times writes nothing and keeps no file from the call before;
#   * refused: without --fv-headless (255, one line, FILE not made), in a
#     session (fv.dlg.begin), and RESULT / the status of a call are the same
#     with and without the flag;
#   * an unwritable FILE does not fail the call.

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fvdlg_testlib.sh"
fvdl_init "$(basename "$0" .sh)" "$@"
TMP=$FVW_TMP
ROOT="$(cd "$FVDL_TESTS_DIR/../../.." && pwd)"
CMD=$ROOT/bin/fvdlg
printf '\r' > "$TMP/enter.keys"
printf '\033[B\r' > "$TMP/down.keys"
printf 'xy\r' > "$TMP/xy.keys"
printf '\033' > "$TMP/esc.keys"
: > "$TMP/none.keys"
printf '30\n60\n' > "$TMP/gauge.in"

# tm FILE -> TM_NAMES ("loaded frame exit") and TM_OK (1: every line is
# `NAME NUMBER[.,]NUMBER` and the numbers do not decrease)
tm() {
    local n t prev=0 x
    TM_NAMES='' TM_OK=1
    [[ -f $1 ]] || { TM_OK=0; return 0; }
    while read -r n t; do
        TM_NAMES+=${TM_NAMES:+ }$n
        if [[ $t != [0-9]*[.,][0-9]* || $t == *[!0-9.,]* ]]; then TM_OK=0; continue; fi
        x=$(( 10#${t//[.,]/} ))
        if (( x < prev )); then TM_OK=0; fi
        prev=$x
    done < "$1"
}

kt_test_section "016: the command"
# cmd NAME RC STDIN ARG... : bin/fvdlg headless with --fv-times
cmd() {
    local name=$1 want=$2 in=$3 f
    shift 3
    f=$TMP/$name.t
    rm -f -- "$f"
    "$BASH" "$CMD" --fv-headless --fv-size 80x24 --fv-out /dev/null --fv-times "$f" "$@" <"$in" >"$TMP/c.o" 2>"$TMP/c.e"
    R=$?
    tm "$f"
    kt_test_start "bin/fvdlg $name: loaded frame exit in order, the numbers not decreasing, rc $want"
    if [[ $R == "$want" && $TM_NAMES == 'loaded frame exit' && $TM_OK == 1 ]]; then kt_test_pass ok
    else kt_test_fail "rc $R names [$TM_NAMES] ok $TM_OK err [$(<"$TMP/c.e")] file [$(<"$f")]"; fi
}
cmd msgbox 0 /dev/null --fv-keys "$TMP/enter.keys" --title T --msgbox 'Hello' 0 0
cmd menu 0 /dev/null --fv-keys "$TMP/down.keys" --menu Pick 0 0 0 a Apple b Banana
cmd inputbox 0 /dev/null --fv-keys "$TMP/xy.keys" --inputbox Name 0 0 ab
cmd esc 255 /dev/null --fv-keys "$TMP/esc.keys" --yesno Q 0 0
cmd infobox 0 /dev/null --infobox 'wait' 0 0
cmd gauge 0 "$TMP/gauge.in" --fv-keys "$TMP/none.keys" --gauge G 0 0

f=$TMP/two.t
rm -f -- "$f"
for _ in 1 2; do
    "$BASH" "$CMD" --fv-headless --fv-keys "$TMP/enter.keys" --fv-times "$f" --msgbox x 0 0 </dev/null >/dev/null 2>&1
done
tm "$f"
kt_test_start "the file is appended to: two calls, six lines, the numbers not decreasing"
if [[ $TM_NAMES == 'loaded frame exit loaded frame exit' && $TM_OK == 1 ]]; then kt_test_pass ok; else kt_test_fail "names [$TM_NAMES] ok $TM_OK"; fi

kt_test_start "an unwritable FILE does not fail the call (rc 0, nothing on stderr)"
"$BASH" "$CMD" --fv-headless --fv-keys "$TMP/enter.keys" --fv-times "$TMP/no/such/dir/t" --msgbox x 0 0 </dev/null >"$TMP/c.o" 2>"$TMP/c.e"; r=$?
if [[ $r == 0 && ! -s $TMP/c.e && ! -s $TMP/c.o ]]; then kt_test_pass ok; else kt_test_fail "rc $r err [$(<"$TMP/c.e")]"; fi

kt_test_section "016: the refusals"
rm -f -- "$TMP/r.t"
FV_APP_HEADLESS=1 "$BASH" "$CMD" --fv-times "$TMP/r.t" --msgbox x 0 0 </dev/null >"$TMP/c.o" 2>"$TMP/c.e"; r=$?
kt_test_start "without --fv-headless: 255, one line, the file not made"
if [[ $r == 255 && $(<"$TMP/c.e") == 'fvdlg: --fv-keys, --fv-size, --fv-out and --fv-times are for --fv-headless' && ! -e $TMP/r.t ]]; then kt_test_pass ok
else kt_test_fail "rc $r err [$(<"$TMP/c.e")] made [$([[ -e $TMP/r.t ]] && echo yes || echo no)]"; fi
kt_test_start "--fv-times needs a value"
"$BASH" "$CMD" --fv-headless --msgbox x 0 0 --fv-times </dev/null >"$TMP/c.o" 2>"$TMP/c.e"; r=$?
if [[ $r == 255 && $(<"$TMP/c.e") == "fvdlg: option '--fv-times' needs a value" ]]; then kt_test_pass ok; else kt_test_fail "rc $r err [$(<"$TMP/c.e")]"; fi
kt_test_start "fv.dlg.begin refuses it (a dialog's option, not the session's); no session left"
r=0
fv.dlg.begin --fv-headless --fv-times "$TMP/b.t" 2>"$TMP/b.e"; r=$?
if [[ $r == 255 && -z ${__FV_DL_SES[app]-} && ! -e $TMP/b.t && $(<"$TMP/b.e") == *"'times' is a dialog's option"* ]]; then kt_test_pass ok; else kt_test_fail "rc $r [$(<"$TMP/b.e")]"; fi

kt_test_section "016: the sourced face and the swap"
GE() { REPLY=${__FV_VW_IMPL[TDlgApp.GetEvent]-}; }
run() {   # NAME KEYS ARG... : fv.dlg.run headless with --fv-times; R, RES
    local f=$TMP/$1.t
    rm -f -- "$f"
    fv.dlg.run --fv-headless --fv-keys "$2" --fv-times "$f" "${@:3}" 2>"$TMP/s.e"
    R=$? RES=$RESULT
    tm "$f"
    GE
}
run run1 "$TMP/xy.keys" --inputbox Name 0 0 ab
kt_test_start "fv.dlg.run: frame exit (no loaded), RESULT and the status as without the flag, the swap put back"
fv.dlg.run --fv-headless --fv-keys "$TMP/xy.keys" --inputbox Name 0 0 ab 2>/dev/null; r2=$? res2=$RESULT
if [[ $TM_NAMES == 'frame exit' && $TM_OK == 1 && $R == 0 && $R == "$r2" && $RES == xy && $RES == "$res2" && $REPLY == fv.dlg._appGetEvent ]]; then kt_test_pass ok
else kt_test_fail "names [$TM_NAMES] ok $TM_OK rc $R/$r2 res [$RES]/[$res2] impl [$REPLY]"; fi

run run2 "$TMP/esc.keys" --yesno Q 0 0
kt_test_start "Esc: frame exit, rc 255, the swap put back"
if [[ $TM_NAMES == 'frame exit' && $TM_OK == 1 && $R == 255 && $REPLY == fv.dlg._appGetEvent ]]; then kt_test_pass ok; else kt_test_fail "names [$TM_NAMES] rc $R impl [$REPLY]"; fi

run run3 "$TMP/enter.keys" --textbox "$TMP/missing.txt" 0 0
kt_test_start "a refusal before the dialog (a missing --textbox file): exit only, rc 255, the swap not left set"
if [[ $TM_NAMES == exit && $R == 255 && $REPLY == fv.dlg._appGetEvent ]]; then kt_test_pass ok; else kt_test_fail "names [$TM_NAMES] rc $R impl [$REPLY]"; fi

run run4 "$TMP/enter.keys" --infobox 'wait' 0 0
kt_test_start "an infobox: frame exit (its one paint, no loop), rc 0"
if [[ $TM_NAMES == 'frame exit' && $TM_OK == 1 && $R == 0 && $REPLY == fv.dlg._appGetEvent ]]; then kt_test_pass ok; else kt_test_fail "names [$TM_NAMES] rc $R impl [$REPLY]"; fi

kt_test_start "a call without --fv-times writes nothing and forgets the file of the call before"
fv.dlg.run --fv-headless --fv-keys "$TMP/enter.keys" --msgbox x 0 0 2>/dev/null; r=$?
tm "$TMP/run4.t"
if [[ $r == 0 && $TM_NAMES == 'frame exit' && -z $__FV_DL_TFILE ]]; then kt_test_pass ok; else kt_test_fail "rc $r names [$TM_NAMES] tfile [$__FV_DL_TFILE]"; fi

kt_test_start "fv.dlg._tmark writes a time as given (a decimal comma stays), RESULT untouched"
RESULT=keep __FV_DL_TFILE=$TMP/comma.t
rm -f -- "$TMP/comma.t"
fv.dlg._tmark loaded '1700000000,123456'
__FV_DL_TFILE=''
if [[ $(<"$TMP/comma.t") == 'loaded 1700000000,123456' && $RESULT == keep ]]; then kt_test_pass ok; else kt_test_fail "file [$(<"$TMP/comma.t")] RESULT [$RESULT]"; fi

kt_test_log "016_Times.sh completed"
