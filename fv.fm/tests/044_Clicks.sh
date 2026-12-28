#!/usr/bin/env bash
# 044_Clicks.sh - a double click whose first press closed or opened a window
# (fv.fm._press), headless (the driver: fm_steplib.sh):
#   * after the bookmarks' menu and their box, a message, an item of the menu:
#     the second and the third press never come to the panel;
#   * the same when kfm was busy between them, also with real bytes through the
#     real fv.drivers;
#   * a click after a pause, on another cell or with the other button counts;
#   * two presses in one window are a double click.

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fm_testlib.sh"
fm_init "$(basename "$0" .sh)" "$@"
source "$FM_TESTS_DIR/fm_steplib.sh"

kt_test_section "044: a double click"
marks Exe x "$E" Beta b "$A/beta" Foo f foo
L=$B/sub
run "$CD" 'at Exe' "${dbl[@]}" 'down 3' 'up' 'snap 1'
load 1
ok 'on a bookmark, over a row with a program: the folder opens, nothing is run, nor by a third press' '[[ ${ST[0]} == "$E" && ${ST[4]} == 0 && -z $LOG && $TXT == *p10* ]]'
# (lower in the menu: a third press that comes through would move the focus)
marks Beta b "$A/beta" Foo f foo Exe x "$E"
run "$CD" 'at Exe' "${dbl[@]}" 'down 3' 'up' 'snap 1'
load 1
ok 'nor does the third press move the focus' '[[ ${ST[0]} == "$E" && ${ST[4]} == 0 && -z $LOG && $TXT == *p10* ]]'
run "$CD" 'at Exe' "${dbl[@]}" 'at p12' "${dbl[@]}"
ok 'the next double click works' '[[ ${ST[0]} == "$E" && $LOG == "p12|" ]]'
L=$E
run "$CD" 'run MX=60 MY=10' 'down 1' 'run MX=5 MY=8' 'down 2' 'up'
ok 'a click beside the menu: the second press is dropped' '[[ ${ST[0]} == "$E" && ${ST[1]} == "$B" && -z $LOG ]]'
R=$E
run 'key kbTab' "$CD" 'key kbF4' 'at OK' 'run printf "%s" "$MX,$MY" > "$TMP/s.at"' "${dbl[@]}" 'snap 1'
load 1
a=$(< "$TMP/s.at")
R=$B
ok "on a button of the bookmarks' box, over a program: closed, nothing is run" '[[ -z $LOG && $FLAT != *Cancel* && ${ST[1]} == "$E" && ${a%,*} -gt 40 && ${a#*,} -lt 19 ]]'
# (the button's left part: its text begins over the frame of the left panel)
run "$CD" 'type f' 'at Ok' 'run MX=$(( MX - 2 )); printf "%s" "$MX,$MY" > "$TMP/s.at"' "${dbl[@]}" 'snap 1'
a=$(< "$TMP/s.at")
load 1
ok 'on OK of the message about a place: closed, nothing is run' '[[ $Q == "msg Cannot go to foo: "* && -z $LOG && $TXT != *Error* && ${ST[0]} == "$E" && ${a%,*} -lt 39 && ${a#*,} -lt 19 ]]'

kt_test_section "044: a double click, any box"
# where TEXT DX STEP... — XY the cell of TEXT, DX further, after these steps
where() {
    local t=$1 n=$2
    shift 2
    run "$@" "at $t" "run printf '%s' \"\$(( MX + $n )):\$MY\" > \"\$TMP/s.at\""
    XY=$(< "$TMP/s.at")
    a="run MX=${XY%:*} MY=${XY#*:}"
}
where Ok -2 'key kbF2'
b="over a program (cell $XY)"
run 'key kbF2' "$a" "${dbl[@]}" 'down 3' 'up' 'snap 1'
load 1
ok "Ok of F2's message, $b: closed, nothing is run, the focus stays" '[[ -z $LOG && ${ST[4]} == 0 && $FLAT != *Ok* && ${XY%:*} -lt 39 && ${XY#*:} -lt 19 ]]'
# (LONG: a double click's time of a minute, so that a slow machine changes nothing)
LONG='__FV_DR_DD=60000000'
PRE=$LONG
run 'key kbF2' "$a" 'down 1' 'up' 'down 1' 'up' 'down 2' 'up'
PRE=''
ok '... the second press read late, as a single one: the same' '[[ -z $LOG && ${ST[4]} == 0 ]]'
run 'key kbF2' "$a" 'down 1' 'up' 'run sleep 0.6' 'down 1' 'up' 'st 1' 'down 2' 'up'
state 1
ok '... after a pause it is a click on the row, then a double click' '[[ ${ST[4]} -gt 0 && $LOG == p*"|" ]]'
run 'key kbF2' "$a" 'down 1' 'up' 'run MY=$(( MY + 1 ))' 'down 1' 'up' 'st 1' 'down 2' 'up'
state 1
ok '... another cell at once: the same' '[[ ${ST[4]} -gt 0 && $LOG == p*"|" ]]'
run 'key kbF2' "$a" 'down 1' 'up' 'down right' 'up'
ok '... the other button at once: a click of its own' '[[ ${ST[4]} -gt 0 && -z $LOG ]]'
# (40 s of waiting, twice, written into the count instead of slept)
w='run __FV_FM_PRW=$(( ${__FV_FM_PRW:-0} + 40000000 ))'
PRE=$LONG
run 'run MX=5 MY=5' 'down 1' 'up' "$w" 'key kbF2' "$a" 'down 1' 'up' "$w" 'st 1' 'down 1' 'up'
PRE=''
state 1; b=${ST[4]}; state end
ok '... the time is counted from the last press, not from an earlier one' '[[ ${ST[4]} == "$b" && -z $LOG ]]'
TWICE=1
run 'key kbF2' "$a" "${dbl[@]}" 'snap 1' "$ENTER" 'snap 2'
TWICE=''
load 1; b=$FLAT
load 2
ok 'two messages one after the other: the second one stays open' '[[ $b == *Ok* && $FLAT != *Ok* && -z $LOG ]]'
run 'key kbF9' 'type c' 'at Swap panels' "${dbl[@]}" 'down 3' 'up'
ok 'an item of the menu: done once, nothing is run' '[[ ${ST[0]} == "$B" && ${ST[1]} == "$E" && -z $LOG ]]'
# (a run is in a subshell here, where tpath would print its answers. The count's
# own box is due after 60 s, not 0.5: on a slow machine it would take the Esc,
# which cancels the count, and no message would come)
PRE='tpath._ret() { RESULT=$1; return "${2:-0}"; }; __FV_FM_SZL=60000000'
# (a press read while the count runs waits in the slot for the next window, a
# box's button maybe: the second one must not be put there)
eval "t_o_$(declare -f fv.drivers.putEvent)"
fv.drivers.putEvent() { if (( FV_EV_MOUSE_DOUBLE )); then printf 'x' >> "$TMP/s.put"; fi; t_o_fv.drivers.putEvent; }
run 'key kbDown' 'key kbF9' 'type f' 'at Statistics' "${dbl[@]}" 'down 3' 'up' 'snap 1' "$ESC"
PRE=''
load 1
ok 'an item that starts a count (the second press comes while it runs): the same' '[[ ${ST[0]} == "$E" && ${ST[4]} == 1 && -z $LOG && $Q == msg* && ! -e $TMP/s.put ]]'
run 'key kbF9' 'type c' 'at Options' 'down 1' 'snap 1' 'up' "$ESC" "$ESC"
load 1
ok 'a click from an open menu to the title of another: that one opens' '[[ $TXT != *"Swap panels"* && $TXT == *"Viewer and editor"* && -z $LOG ]]'
run "$CD" 'key kbF4' 'at b  Beta' "${dbl[@]}" 'snap 1' "$ESC" "$ESC"
load 1
ok 'both presses in one box: a double click (Edit the list: the box of a bookmark)' '[[ $FLAT == *Title*Letter* && -z $LOG ]]'
# (real bytes through the real fv.drivers, which counts the time itself; SLOW
# seconds for a folder to load)
raw() {
    local x
    rm -f -- "$TMP/raw"
    AFTER='printf "%s;%s" "${__FV_FM_D[0]}" "${__FV_FM_FOC[0]}" > "$TMP/raw"'
    STEPS=() SI=0
    rm -f -- "$LOGF" "$ASKED"
    fm_keys "$TMP/k.keys" "$@" f10
    fm_run HOME=/nonexistent "FAKE_LOG=$LOGF" "KFM_SETTINGS=$S" -- --fv-keys "$TMP/k.keys" --fv-size "$SIZE" "$L" "$R" > "$TMP/stdout"
    AFTER='' LOG='' Q='' BAD='' OUT=$(< "$TMP/stdout") RAW=$(< "$TMP/raw")
    if [[ -f $LOGF ]]; then LOG=$(< "$LOGF"); fi
    if [[ -f $ASKED ]]; then Q=$(< "$ASKED"); fi
}
c=click:$(( ${XY%:*} + 1 )):$(( ${XY#*:} + 1 ))
raw f2 "$c" "$c"
ok 'the real driver: a double click on Ok' '[[ $RAW == "$E;0" && -z $LOG ]]'
PRE='FV_DOUBLE_DELAY=60'
raw click:5:8 click:5:8
PRE=''
ok '... in the panel it still runs the program' '[[ $LOG == p*"|" ]]'
L=$B/sub SLOW=0.6
for (( i = 2; i < 5; i++ )); do
    n=()
    for (( j = 0; j < i; j++ )); do n+=(click:5:5); done
    raw ctrl:d "${n[@]}"
    ok "... $i quick clicks on a bookmark whose folder loads for 0.6 s: the first one counts" '[[ $RAW == "$E;0" && -z $LOG ]]'
done
SLOW=''
L=$A

kt_test_log "044_Clicks.sh completed"
