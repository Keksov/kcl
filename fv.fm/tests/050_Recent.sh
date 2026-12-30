#!/usr/bin/env bash
# 050_Recent.sh - the window of the places (048) and of the commands (stage H3;
# plan docs/dev/fm/plugins/PLAN.md §6.3), headless (the driver: fm_steplib.sh):
#   * an empty list, Tab, Esc, Ctrl+C, the close mark, keys that do nothing;
#   * clicks and double clicks, a resize while it is open;
#   * the commands: Alt+H, Alt+P / Alt+N, 200 of them, never in a file;
#   * the menu: every item reachable.

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fm_testlib.sh"
fm_init "$(basename "$0" .sh)" "$@"
source "$FM_TESTS_DIR/fm_steplib.sh"
places_tree
g() { printf 'run fv.fm._go %s %q' "${2:-0}" "$1"; }
mkdir -p -- "$TMP/r/alpha" "$TMP/r/beta" "$TMP/r/gamma"
RA=$TMP/r/alpha RB=$TMP/r/beta RC=$TMP/r/gamma
# nobox NAME — no window of kfm's on the snapshot
nobox() { load "$1"; [[ $TXT != *'╔═[■]'* ]]; }
# (two commands of the session)
two=('run fv.fm._cmAdd zz1' 'run fv.fm._cmAdd zz2')

kt_test_section "050: an empty list"
fresh
run "$AD" 'snap 1' "$ENTER" 'snap 2' 'st 1'
brows 1
state 1
ok 'no places: one line; Enter closes, nothing chosen' '[[ $ROWS_ == "No places yet|" && ${ST[0]} == "$A" && -z $Q ]] && nobox 2'
run 'type abc' "$AH" 'snap 1' "$ENTER" 'snap 2' 'st 1'
brows 1
state 1
ok 'no commands: one line; Enter closes, the line kept' '[[ $ROWS_ == "No commands yet|" && ${ST[2]} == abc && -z $Q ]] && nobox 2'
run "$AH" 'key kbChar q' 'snap 1' 'key kbBack' "$ESC"
brows 1
ok '... a character is not taken there' '[[ $ROWS_ == "No commands yet|" && $BT == Commands ]]'

kt_test_section "050: Tab, Esc, Ctrl+C, the close mark, other keys"
fresh
seed a "$RA" '' "$RB" ''
run "${two[@]}" "$AD" 'type r/a' 'snap 1' "$TAB_K" 'snap 2' "$TAB_K" 'snap 3' "$ESC"
brows 1; a="$BT:$ROWS_"
brows 2; b="$BT:$ROWS_"
brows 3; c="$BT:${#BR[@]}"
ok 'Tab: the commands, all of them; Tab again: the places; the typed text dropped' \
    '[[ $a == "Places: r/a:"*"/alpha|" && $b == "Commands:zz2|zz1|" && $c == Places:2 ]]'
run "${two[@]}" "$AH" 'type 1' "$TAB_K" 'snap 1' "$ESC"
brows 1
ok '... from the commands too' '[[ $BT == Places && ${#BR[@]} == 2 ]]'
for k in "$ESC" 'key kbCtrlC'; do
    run 'type abc' "$AD" 'type r/a' "$k" 'snap 1' 'st 1'
    state 1
    ok "${k#key }, also with a text typed: closed, nothing chosen" '[[ ${ST[0]} == "$A" && ${ST[2]} == abc && $FM_NCC == 0 ]] && nobox 1'
done
run "$AD" 'at [■]' 'run MX=$(( MX + 1 ))' 'down 1' 'up' 'snap 1' 'st 1'
state 1
ok 'a click on the close mark: the same' '[[ ${ST[0]} == "$A" ]] && nobox 1'
run "$AD" "$AD" "$AD" 'key kbIns' 'key kbF3' 'key kbF5' 'key kbCtrlU' "$AH" 'key kbShiftTab' 'snap 1' 'st 1' "$ESC" 'snap 2'
brows 1; a=$BT:${#BR[@]}
state 1
ok 'Alt+Down held down, Ins, F keys ...: taken, nothing; one Esc closes all' '[[ $a == Places:2 && ${ST[0]} == "$A" && ${ST[1]} == "$B" && -z $LOG$Q ]] && nobox 2'
many=()
for (( i = 10; i < 40; i++ )); do many+=("$TMP/r/n$i" ''); done
seed a "${many[@]}"
run "$AD" 'key kbPgDn' 'snap 1' 'key kbHome' 'key kbDown' 'key kbDown' 'key kbUp' 'snap 2' 'key kbEnd' 'key kbPgUp' 'snap 3' "$ESC"
box 1; a=${BR[0]}
box 2; b=${BR[0]}
box 3; c=${BR[0]}
ok 'PgDn, Home, Up, Down, End, PgUp: the list moves' '[[ $a != */n39 && $b == */n39 && $c != */n39 && $c != */n10 ]]'
MSG0=1
run "$AD" 'key kbHome' 'key kbDown' 'key kbDown' 'key kbUp' "$ENTER" "$ESC"
MSG0=''
ok '... and Enter takes the row the focus is on' '[[ $Q == *"/r/n38:"* ]]'

kt_test_section "050: clicks, a resize"
fresh
seed a "$RA" '' "$RB" ''
run "$AD" 'at /alpha' 'down 1' 'up' "$ENTER" 'st 1'
state 1
ok 'a click moves the focus to its row' '[[ ${ST[0]} == "$RA" ]]'
seed a "$E" '' "$RB" ''
run "$AD" 'at /exe' "${dbl[@]}" 'down 3' 'up' 'snap 1'
ok 'a double click on a row chooses it; no press reaches the panel under it' '[[ ${ST[0]} == "$E" && ${ST[4]} == 0 && -z $LOG ]] && nobox 1'
run 'key kbF9' 'type c' 'at Places shown' "${dbl[@]}" 'snap 1' "$ESC"
brows 1
ok 'a double click on the item of the menu: the window stays open' '[[ $BT == Places && ${#BR[@]} == 2 ]]'
seed a "$RA" '' "$RB" '' "$RC" ''
run "$AD" 'type /beta' 'at …/beta' 'run MY=$(( MY + 1 ))' "${dbl[@]}" 'snap 1' 'st 1' "$ESC"
brows 1
state 1
ok 'a double click below the last row: nothing' '[[ $BT == "Places: /beta" && ${ST[0]} == "$A" ]]'
# (not `/a` alone: the runner's own folder is /d/a/... on Windows)
run "$AD" 'type r/a' 'rsz 100 30' 'snap 1' "$ENTER" 'st 1'
box 1
state 1
ok 'a resize: centred, the same rows and text; then Enter' '[[ $BT == "Places: r/a" && $BX == 30 && $BW == 40 && ${ST[0]} == "$RA" ]]'
run "$AD" 'rsz 30 10' 'snap 1' "$ESC" 'snap 2' 'rsz 80 24' 'snap 3' 'st 1'
load 1; a=$TXT
state 1
ok 'a window too small for it: the cover, Esc closes the box' '[[ $a == *"too small"*"Esc closes the box"* && ${ST[0]} == "$A" ]] && nobox 3'

kt_test_section "050: the commands"
fresh
cmds=('type cd beta' "$ENTER" 'type cd ..' "$ENTER")
run "${cmds[@]}" "$AH" 'snap 1' 'key kbDown' "$ENTER" 'st 1' 'key kbAltP' 'st 2' 'key kbAltP' 'st 3' 'key kbAltN' 'st 4' 'key kbAltN' 'st 5'
brows 1
state 1; a=${ST[2]}:${ST[0]}
state 2; b=${ST[2]}
state 3; c=${ST[2]}
state 4; d=${ST[2]}
state 5; e=${ST[2]}
ok 'Alt+H: the newest first; Enter: on the line, not run; then Alt+P / Alt+N from the newest' \
    '[[ $ROWS_ == "cd ..|cd beta|" && $a == "cd beta:$A" && $b == "cd .." && $c == "cd beta" && $d == "cd .." && $e == "cd beta" ]]'
L=$E
run 'key kbDown' "$ENTER" "$AH" 'snap 1' "$ESC"
brows 1
ok 'an executable run by Enter is one' '[[ $ROWS_ == "./p10|" && $LOG == "p10|" ]]'
L=$A
run 'run for (( i = 1; i <= 201; i++ )); do fv.fm._cmAdd "c$i"; done' "$AH" 'key kbEnd' "$ENTER" 'st 1' "$AH" "$ENTER" 'st 2'
state 1; a=${ST[2]}
state 2
ok '201 commands: 200 kept, the oldest is the second' '[[ $a == c2 && ${ST[2]} == c201 ]]'
run 'run fv.fm._cmAdd $'"'"'a\tb'"'"'' "$AH" 'snap 1' "$ESC"
brows 1
ok 'control characters are shown as in the panels' '[[ $ROWS_ == "a?b|" ]]'
run "${two[@]}" 'run fv.fm._cmAdd zz3' "$AH" 'key kbDown' 'key kbDel' 'snap 1' "$ESC" 'key kbAltP' 'st 1' 'key kbAltP' 'st 2' "$AH" 'key kbDel' 'key kbDel' 'snap 3' 'key kbDel' "$ENTER" 'key kbAltP' 'st 3'
brows 1; a=$ROWS_
brows 3
state 1; b=${ST[2]}
state 2; c=${ST[2]}
state 3
ok 'Del: the command is gone, for Alt+P too; the last one: No commands yet' \
    '[[ $a == "zz3|zz1|" && $b == zz3 && $c == zz1 && $ROWS_ == "No commands yet|" && ${ST[2]} == zz1 && -z $Q ]]'
mkdir -p -- "$TMP/conf"
SS=$S S=$TMP/conf/settings
run 'type : s3cr3t-w0rd' "$ENTER" 'type cd beta' "$ENTER" "$AH" "$ENTER" "$AD" "$ESC"
kt_test_start 'no file of the session holds the text of a command'
a=$(grep -r -a -l -e s3cr3t -e 'cd beta' -- "$TMP/conf" 2>/dev/null)
if [[ $FM_RC == 0 && -z $a && -s $S.places.a && -s $S ]]; then kt_test_pass ok; else kt_test_fail "rc $FM_RC found [$a]"; fi
S=$SS
run 'run eval "$(declare -f fv.views._newReserved | sed "1s/^fv\.views\._newReserved/t_nr/")"; fv.views._newReserved() { [[ $3 == TRecentList && $2 == fmcmds ]] && return 1; t_nr "$@"; }' \
    'type cd beta' "$ENTER" 'key kbAltP' 'st 1' "$AH" 'snap 1' "$ESC"
state 1
brows 1
ok 'the list cannot be made: no history, no message' '[[ -z ${ST[2]} && $ROWS_ == "No commands yet|" && -z $Q ]]'

kt_test_section "050: the menu"
fresh
seed a "$RA" ''
for s in 80x24 40x12 80x13 80x14 80x15 40x13 40x14 40x15; do
    SIZE=$s
    run 'key kbF9' 'type c' 'snap 1' 'at Insert' 'run printf "%s" "$MY" > "$TMP/s.y"' 'key kbChar i' 'snap 2' "$ESC" "$ESC" "$ESC"
    load 1
    a="$TXT" miss=''
    for t in 'Swap panels' 'Quick search' 'Main screen' 'Places shown before' 'Alt+Down' 'Command history' 'Bookmarks' Insert; do
        [[ $a == *"$t"* ]] || miss+=" [$t]"
    done
    # (the box whole over the key bar)
    [[ ${ROW[${s#*x} - 1]} == *1Help* && ${ROW[${s#*x} - 1]} != *└* ]] || miss+=' key-bar'
    n=0
    for t in "Insert name" "Insert marked names" 'Insert other' 'Insert its'; do if [[ $a == *"$t"* ]]; then n=$(( n + 1 )); fi; done
    if (( n != 4 )); then
        load 2
        n=0
        for t in "Insert name" "Insert marked names" 'Insert other' 'Insert its'; do if [[ $TXT == *"$t"* ]]; then n=$(( n + 1 )); fi; done
        # (the submenu's own place is FV's: at 40x12 it reaches the key bar
        # with or without the item of the places)
    fi
    ok "$s: every item of Command is there ($n Insert items)" '[[ -z $miss && $n == 4 ]] || { echo "$miss"; false; }'
done
SIZE=80x24
run 'key kbF9' 'type cp' 'snap 1' "$ESC" 'key kbF9' 'type ch' 'snap 2' "$ESC"
box 1; a=$BT
box 2
ok 'the items Places shown before and Command history open the windows' '[[ $a == Places && $BT == Commands ]]'

kt_test_log "050_Recent.sh completed"
