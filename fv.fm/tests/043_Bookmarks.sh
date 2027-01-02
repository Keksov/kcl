#!/usr/bin/env bash
# 043_Bookmarks.sh - Ctrl+D (stage B4; plan docs/dev/fm/bookmarks/PLAN.md §4),
# headless through fm_run with the unit loaded in this shell (the driver:
# fm_steplib.sh; double clicks: 044_Clicks.sh;
# the file: 045_BookmarkFile.sh):
#   * the menu by the key and by F9: a letter, Enter, a click; the panel goes
#     there, the other one and the command line stay;
#   * `Add this place...` and `Edit the list...`, odd names too;
#   * a place that is no folder: a message, nothing moves.

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fm_testlib.sh"
fm_init "$(basename "$0" .sh)" "$@"
source "$FM_TESTS_DIR/fm_steplib.sh"

kt_test_section "043: the menu"
marks Beta b "$A/beta" Two t "$B/sub" Exe x "$E"
run 'type some text' "$CD" 'snap m' 'type b' 'snap after' 'st 1' "$CD" 'type t'
load m
ok 'Ctrl+D: the menu at the upper left corner inside the frame of the active panel; the list and the two fixed items' \
    '[[ ${ROW[1]:1:3} == " ┌─" && ${ROW[2]} == *"b  Beta "* && ${ROW[3]} == *"t  Two "* && ${ROW[4]} == *"x  Exe "* && $FLAT == *Addthisplace...Ins*Editthelist...F4* ]]'
load after
state 1
ok 'a letter: the panel goes there; the other one and the text on the command line stay; the menu is gone' \
    '[[ ${ST[0]} == "$A/beta" && ${ST[1]} == "$B" && ${ST[2]} == "some text" && ${ST[5]} == loaded && -z $Q && -z $LOG && $FLAT != *Editthelist* && ${ROW[0]} == *beta* ]]'
state end
ok '... the next Ctrl+D goes on from there' '[[ ${ST[0]} == "$B/sub" && ${ST[1]} == "$B" && ${ST[2]} == "some text" ]]'
run "$CD" 'key kbDown' "$ENTER" 'st 1' "$CD" 'at Exe' 'down 1' 'up'
state 1; a=${ST[0]}
state end
ok 'Down and Enter; a click' '[[ $a == "$B/sub" && ${ST[0]} == "$E" && ${ST[1]} == "$B" && -z $LOG ]]'
run 'key kbTab' "$CD" 'snap m' 'type b'
load m
ok 'in the right panel: over it, and it goes' '[[ ${ROW[1]:41:3} == " ┌─" && ${ST[0]} == "$A" && ${ST[1]} == "$A/beta" ]]'
run 'key kbF9' 'type c' 'snap c' 'type b' 'snap m' 'type t'
load c; a=$TXT
load m
ok 'the menu Command has Bookmarks: the same menu' '[[ $a == *"Bookmarks "*"Ctrl+D "* && ${ROW[1]:1:3} == " ┌─" && ${ROW[2]} == *"b  Beta "* && ${ST[0]} == "$B/sub" && ${ST[1]} == "$B" ]]'
run "$CD" "$ESC" 'st 1' 'key kbDown' "$CD" "$CD" 'key kbCtrlC' 'st 2' "$CD" 'key kbF10'
state 1; a=${ST[0]}:${ST[4]}
state 2; b=${ST[0]}:${ST[4]}
state end
ok 'Esc, a second Ctrl+D (nothing) and Ctrl+C, F10: closed, nothing moves, not the focus either' '[[ $a == "$A:0" && $b == "$A:1" && ${ST[0]} == "$A" && ${ST[4]} == 1 && -z $Q ]]'
run 'key kbCtrlS' 'type o' 'st 1' "$CD" 'st 2' 'snap m' "$ESC"
state 1; a=${ST[3]}
state 2; b=${ST[3]}
load m
state end
ok 'a quick search ends first, its focus stays' '[[ $a == 0 && -z $b && $TXT == *"b  Beta "* && ${ST[4]} == 2 ]]'
marks Same s "$A/other/../"
run 'key kbDown' 'key kbDown' 'run : > "$TMP/loads"' "$CD" 'type s'
ok 'the place where the panel is, written in another way too: nothing happens, the focus stays' '[[ ${ST[0]} == "$A" && ${ST[4]} == 2 && ! -s $TMP/loads && -z $Q ]]'

kt_test_section "043: Add this place, Edit the list"
rm -f -- "$BM"
odd=()
for n in 'with two  blanks' '~' '50%20' $'new\nline' '$(x)' $'\xd1\x81 \xd0\xb8'; do
    mkdir -p -- "$O/$n" 2>/dev/null || continue
    # (a system may keep another name)
    for d in "$O"/*; do if [[ $d == "$O/$n" ]]; then odd+=("$n"); fi; done
done
steps=("${add[@]}" 'run fv.fm._go 0 /' "$CD" 'key kbIns' 'snap box' "$ENTER")
for n in "${odd[@]}"; do printf -v q %q "$O/$n"; steps+=("run fv.fm._go 0 $q" "${add[@]}"); done
run "${steps[@]}" "$CD" 'snap m' "$ESC"
infile
want=$'# kbool bookmarks 1\nitem=one\nletter=o\nvalue='$A$'\nitem=/\nvalue=/\n'
load box; a=$FLAT
load m
ok 'Add with its defaults: the last part of the path and its letter; the root is called /' '[[ $FILE == "$want"* && $a == *Title*/* && $TXT == *"o  one "* && ${#odd[@]} -ge 4 && -z $Q ]]'
steps=()
for i in "${!odd[@]}"; do
    steps+=('run fv.fm._go 0 "$A"' "$CD" 'key kbDown' 'key kbDown')
    for (( j = 0; j < i; j++ )); do steps+=('key kbDown'); done
    steps+=("$ENTER" "st $i")
done
run "${steps[@]}"
for i in "${!odd[@]}"; do
    state "$i"
    printf -v q %q "${odd[i]}"
    ok "... then there from another folder: $q" '[[ ${ST[0]} == "$O/${odd[i]}" ]]'
done
if (( WIN )) && [[ -d C:/ ]]; then
    marks
    run 'run fv.fm._go 0 C:/' "${add[@]}" 'run fv.fm._go 0 "$A"' "$CD" "$ENTER"
    infile
    want=$'\nitem=C:/\nletter=c\nvalue=C:/\n'
    ok "a drive's root: the title is the path itself" '[[ $FILE == *"$want" && ${ST[0]} == C:/ ]]'
fi
marks Beta b "$A/beta" Two t "$B/sub"
run "$CD" 'key kbF4' 'snap e' 'key kbDown' 'key kbDel' 'key kbAltK k' "$CD" 'snap m' 'type b'
infile
load e; a=$TXT
load m
ok 'Edit the list, a bookmark deleted, OK: the file has it, the next menu too' '[[ $a == *"b  Beta "*"t  Two "* && $FILE == *item=Beta* && $FILE != *Two* && $TXT == *"b  Beta "* && $TXT != *"t  Two"* && ${ST[0]} == "$A/beta" ]]'

kt_test_section "043: a place that is no folder"
bad=("$A/gone" foo nosuch:x "$A/a.txt" '' ./beta)
say=("Cannot read folder $A/gone: does not exist" 'Cannot go to foo: ' 'Cannot go to nosuch:x: ' "Cannot read folder $A/a.txt: is not a folder" '' 'Cannot go to ./beta: ')
if (( ! WIN )); then bad+=(C:/x) say+=('Cannot go to C:/x: '); fi
for i in "${!bad[@]}"; do
    [[ -n ${bad[i]} ]] || continue
    marks Bad b "${bad[i]}"
    infile; a=$FILE
    run 'key kbDown' "$CD" 'type b' 'snap msg' "$ENTER"
    infile
    load msg
    ok "${bad[i]##*/}: a message, the panel and the bookmark stay" '[[ $Q == "msg ${say[i]}"* && $FLAT == *Error*Ok* && ${ST[0]} == "$A" && ${ST[4]} == 1 && $FILE == "$a" ]]'
done
if (( WIN )); then
    p=$(cygpath -m "$A/beta")
    b='\'
    marks Win w "${p//'/'/"$b"}"
    run "$CD" 'type w'
    ok 'C:\...: \ counts as /' '[[ ${ST[0]} == "$p" && -z $Q ]]'
fi

kt_test_section "043: a list of places"
marks Here h "$A/there"
mkdir -p -- "$A/there"
L=$A/there
run 'run rm -rf -- "$A/there"' "$CD" 'type h' 'snap msg' "$ENTER"
L=$A
ok "the panel's own folder, gone meanwhile: a message" '[[ $Q == "msg Cannot read folder $A/there: does not exist"* ]]'
run 'run fv.fm._place 0; a=$REPLY; r=; fv.fm._goPlace 0 "$B" || r+=1; fv.fm._goPlace 0 "$B" || r+=2; printf "%s;%s" "$a" "$r" > "$TMP/s.rc"' 'st 1'
a=$(< "$TMP/s.rc")
ok '_place and _goPlace: rc 0 there and where it is already' '[[ $a == "$A;" && ${ST[0]} == "$B" && -z $Q ]]'
MSG0=1
run 'run r=; for p in foo "$A/gone"; do RESULT=keep; fv.fm._goPlace 0 "$p"; r+="$?;"; done; printf "%s" "$r" > "$TMP/s.rc"'
MSG0=''
a=$(< "$TMP/s.rc")
ok '_goPlace: rc 1 when the panel stays' '[[ $a == "1;1;" && ${ST[0]} == "$A" && $Q == *"Cannot go to foo"*"Cannot read folder"* ]]'

kt_test_log "043_Bookmarks.sh completed"
