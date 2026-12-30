#!/usr/bin/env bash
# 048_Recent.sh - the window of the places (Alt+Down, stage H3; plan
# docs/dev/fm/plugins/PLAN.md §6.3), headless (the driver: fm_steplib.sh):
#   * where it lies at 80x24, 40x12, 200x50, over either panel; its rows; Enter
#     goes there, the focus on the entry that was left;
#   * the search; a place that is gone (the question), one that is denied;
# (The note and odd names: 049; keys, mouse, the commands, the menu: 050.)

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fm_testlib.sh"
fm_init "$(basename "$0" .sh)" "$@"
source "$FM_TESTS_DIR/fm_steplib.sh"
places_tree
g() { printf 'run fv.fm._go %s %q' "${2:-0}" "$1"; }
# short NAME... — the folders under $TMP/r, short enough to be read in a row
mkdir -p -- "$TMP/r/alpha/sub" "$TMP/r/beta" "$TMP/r/gamma"
RA=$TMP/r/alpha RB=$TMP/r/beta RC=$TMP/r/gamma

kt_test_section "048: where the window lies, its rows, Enter"
# lies SIZE N X W H — three places; Alt+Down over panel N
lies() {
    local keep=$SIZE tab=()
    fresh
    SIZE=$1
    if (( $2 )); then tab=("$TAB_K"); fi
    seed a "$RA" sub "$RB" '' "$RC" ''
    seed b "$RA" sub "$RB" '' "$RC" ''
    run ${tab[@]+"${tab[@]}"} "$AD" 'snap 1' "$ESC"
    SIZE=$keep
    box 1
    ok "$1, panel $2: at column $3, under the title row, $4 x $5, newest first" \
        '[[ $BX == '"$3"' && $BY == 1 && $BW == '"$4"' && $BH == '"$5"' && $BT == Places && ${BR[0]} == */gamma && ${BR[1]} == */beta && ${BR[2]} == */alpha ]]'
}
lies 80x24 0 0 40 5
lies 80x24 1 40 40 5
lies 40x12 0 0 38 5
lies 40x12 1 2 38 5
lies 200x50 0 0 100 5
lies 200x50 1 100 100 5
# (16 rows at most, fewer where the desktop ends)
fresh
many=()
for (( i = 0; i < 30; i++ )); do many+=("$TMP/r/n$i" ''); done
seed a "${many[@]}"
run "$AD" 'snap 1' 'key kbEnd' 'snap 2' "$ESC"
box 1
a=$BH b=${BR[0]}
box 2
ok '30 places: 16 rows; End: the oldest' '[[ $a == 18 && $b == */n29 && ${BR[15]} == */n0 ]]'
SIZE=40x12
run "$AD" 'snap 1' "$ESC"
SIZE=80x24
box 1
ok '... at 40x12 as many as fit over the key bar' '[[ $BY == 1 && $BH == 9 && ${#BR[@]} == 7 ]]'

# (the table of PLAN §6.2)
P=$TMP/p PQ=$TMP/q
fresh
L=$P
run "$(g "$PQ")" 'key kbIns' "$AD" 'snap 1' "$ESC"
brows 1
ok 'start in p, cd q, a mark set: one row, p' '[[ $ROWS_ == *"/p|" && $ROWS_ != *"/q|"* ]]'
L=$PQ
run "$AD" 'snap 1' "$ESC"
brows 1
ok '... ended and started again in q: p' '[[ $ROWS_ == *"/p|" ]]'
L=$P
fresh
run "$(g "$PQ")" "$AD" "$ENTER" 'st 1' "$AD" 'snap 2' "$ENTER" 'st 2'
state 1; a=${ST[0]}
state 2; b=${ST[0]}
brows 2
ok 'p, cd q, Alt+Down, Enter: p; there q is the first row, and Enter leads back' '[[ $a == "$P" && $b == "$PQ" && $ROWS_ == *"/q|" ]]'
L=$A
fresh
seed a "$RA" sub "$RB" ''
run "$AD" 'key kbDown' "$ENTER" 'st 1'
state 1
ok 'Enter goes there, the highlight on the entry of the record' '[[ ${ST[0]} == "$RA" && ${ST[4]} == 1 && -z $Q ]]'
fresh
run 'key kbDown' "key kbDown" "$(g "$RB")" "$AD" "$ENTER" 'st 1'
state 1
ok '... on the place held for the first row too' '[[ ${ST[0]} == "$A" && ${ST[4]} == 2 ]]'
run "$(g "$RB")" "$(g "$RA" 1)" "$TAB_K" "$AD" "$ENTER" 'st 1'
state 1
ok '... of the right panel: it goes, the left one stays' '[[ ${ST[1]} == "$B" && ${ST[0]} == "$RB" ]]'
fresh
seed a "$RA" sub
run 'type abc' "$AD" "$ENTER" 'st 1'
state 1
ok 'with text on the command line: the same, the line kept' '[[ ${ST[0]} == "$RA" && ${ST[2]} == abc ]]'
run 'key kbCtrlS' 'type a' 'st 1' "$AD" 'snap 2' "$ESC" 'st 3'
state 1; a=${ST[3]}
state 3
box 2
ok 'a quick search ends first' '[[ $a == 0 && -z ${ST[3]} && $BT == Places ]]'

kt_test_section "048: the search"
fresh
mkdir -p -- "$TMP/s/kbool" "$TMP/s/a b" "$TMP/s/axb" "$TMP/s/x[1]" "$TMP/s/plain" "$TMP/s/"$'\xd0\x9c\xd0\xb8\xd1\x80'
K=$TMP/s
seed a "$K/kbool" '' "$K/a b" '' "$K/axb" '' "$K/x[1]" '' "$K/plain" '' "$K/"$'\xd0\x9c\xd0\xb8\xd1\x80' ''
# (on Linux a `*` can be a name too; a record needs no folder for the search)
printf '\n%s\t\t\n' "$K/st*r" >> "$S.places.a"
run "$AD" 'type s/kbo' 'snap 1' "$BS_K" "$BS_K" "$BS_K" 'snap 2' "$ESC"
box 1; a=$BT b=${BR[1]} c=${BR[0]}
box 2
ok 'kbo: only the rows that hold it, in the title; Backspace brings them back' \
    '[[ $a == "Places: s/kbo" && $c == */kbool && -z $b && $BT == "Places: s/" && ${#BR[@]} == 7 && ${BR[6]} == */kbool ]]'
run "$AD" 'type S/KBO' 'snap 1' "$ESC"
box 1
ok 'case does not count' '[[ ${BR[0]} == */kbool && ${BR[1]} == "" ]]'
run "$AD" 'type s/a' 'key kbChar  ' 'snap 1' "$ESC"
box 1
ok 'a Space is a character of the search' '[[ $BT == "Places: s/a " && ${BR[0]} == *"/a b" && ${BR[1]} == "" ]]'
for t in $'\xd0\xbc\xd0\xb8' $'\xd0\x9c\xd0\x98'; do
    run "$AD" "type $t" 'snap 1' "$ESC"
    box 1
    ok "Cyrillic, $t: its row" '[[ ${BR[0]} == *'$'\xd0\x9c\xd0\xb8\xd1\x80'' && ${BR[1]} == "" ]]'
done
run "$AD" 'type *' 'snap 1' "$BS_K" 'type [1' 'snap 2' "$ESC"
box 1; a=${BR[0]} b=${BR[1]}
box 2
ok '`*` and `[` are themselves' '[[ $a == *"/st*r" && -z $b && ${BR[0]} == *"/x[1]" && ${BR[1]} == "" ]]'
run "$AD" 'type s/kboQQ' 'snap 1' "$ESC"
box 1
ok 'a character no row holds is not taken' '[[ $BT == "Places: s/kbo" && ${BR[0]} == */kbool ]]'
run "$AD" 'type plain' "$ENTER" 'st 1'
state 1
ok 'Enter takes the record of the row shown' '[[ ${ST[0]} == "$K/plain" ]]'
run "$AD" 'type s/a' 'key kbDown' "$ENTER" 'st 1'
state 1
ok '... of the second of the rows that are left' '[[ ${ST[0]} == "$K/a b" ]]'
# (a long path: the text is looked for in the whole one, not in the row)
long=$TMP/s/long/aaaaaaaaaa/MIDDLEPART/bbbbbbbbbb/cccccccccc/end
mkdir -p -- "$long"
seed a "$K/kbool" '' "$long" ''
SIZE=40x12
run "$AD" 'snap 1' 'type middlepart/bbbbbbbbbb' 'snap 2' "$ENTER" 'st 1'
box 1; a=${BR[0]}
box 2
state 1
ok 'a text of the part that is cut out of the row finds it' '[[ $a != *MIDDLEPART* && $a == */end && ${BR[0]} == */end && ${BR[1]} == "" && ${ST[0]} == "$long" ]]'
ok '... the title too long for the box: its end' '[[ $BT == "…"*middlepart/bbbbbbbbbb && ${#BT} -le 22 ]]'
SIZE=80x24

kt_test_section "048: a place that is gone, one that is denied"
fresh
seed a "$RA" sub "$TMP/r/nowhere" ''
MSG0=1
run "$AD" "$ENTER" 'snap q' "$ENTER" 'st 1' 'run peek 1' "$AD" 'snap 2' "$ESC"
loadp 1
load q; q=$FLAT
brows 2
ok 'gone: asked whether to remove it; No is the default and keeps it' \
    '[[ $q == *Remove*nowherefromthelist?* && $PA == */nowhere* && $ROWS_ == */nowhere* && $Q == "msg Cannot read folder"* ]]'
run "$AD" "$ENTER" 'key kbChar y' 'run peek 1' "$AD" 'snap 2' "$ESC"
loadp 1
brows 2
ok '... Yes: out of the file and of the list' '[[ $PA != *nowhere* && $PA == */alpha:sub* && $ROWS_ != *nowhere* && $ROWS_ == */alpha* ]]'
fresh
mkdir -p -- "$TMP/r/held"
run "$(g "$TMP/r/held")" "$(g "$RB")" 'run rmdir -- "$TMP/r/held"' "$AD" 'snap 1' "$ENTER" 'key kbChar y' "$AD" 'snap 2' "$ESC"
brows 1; a=$ROWS_
brows 2
ok '... the place held for the first row is let go too' '[[ $a == */held\|* && $ROWS_ != */held* && $ROWS_ == *"/one|" ]]'
fresh
: > "$TMP/r/file"
seed a "$TMP/r/file/x" '' 'no/full/path' ''
run "$AD" "$ENTER" 'snap 1' "$AD" 'key kbDown' "$ENTER" 'snap 2' "$AD" 'snap 3' "$ESC"
brows 3; a=$ROWS_
load 1; b=$FLAT
load 2
ok 'no full path, and a place that is denied: the message only, the rows kept' \
    '[[ $b != *fromthelist* && $FLAT != *fromthelist* && $Q == "msg Cannot go to no/full/path"*"Cannot read folder"* && $a == *path*/x* ]]'
seed a "$TMP/r/file/x" ''
run "$AD" "$ENTER" 'snap 1' "$AD" 'snap 2' "$ESC"
load 1; b=$FLAT
brows 2
ok '... denied: no question' '[[ $b != *fromthelist* && $Q == "msg Cannot read folder"* && $ROWS_ == */x\|* ]]'
MSG0=''

kt_test_section "048: Del"
fresh
K=$TMP/s
seed a "$K/kbool" one "$K/a b" '' "$K/axb" two "$K/plain" ''
run "$AD" 'type s/a' 'key kbDown' 'key kbDel' 'snap 1' 'run peek 1' 'key kbDel' 'snap 2' 'run peek 2' "$ENTER" 'st 1'
box 1; a=$BT:${BR[0]}:${BR[1]}
loadp 1; b=$PA
box 2; c=$BT:${BR[0]}:${BR[1]}
loadp 2
state 1
ok 'Del: the row of the focus goes, from the file too; the text stays while a row holds it, then the others come back' \
    '[[ $a == "Places: s/a:"*"/axb:" && $b != *"/a b"* && $b == *kbool*axb*plain* && $c == Places:*/plain:*/kbool && $PA != *axb* && $PA == *kbool*plain* && ${ST[0]} == "$K/plain" ]]'
fresh
seed a "$RA" sub
run "$(g "$RB")" "$AD" 'key kbEnd' 'key kbDel' 'snap 1' 'key kbDel' 'snap 2' 'key kbDel' 'type q' 'snap 3' "$ENTER" 'st 1' "$AD" 'snap 4' "$ESC"
brows 1; a=$ROWS_
brows 2; b=$ROWS_
brows 3; c=$BT:$ROWS_
brows 4
state 1
ok '... the last row, the place held for the first row, then none: No places yet' \
    '[[ $a == *"/one|" && $a != *alpha* && $b == "No places yet|" && $c == "Places:No places yet|" && $ROWS_ == "No places yet|" && ${ST[0]} == "$RB" ]]'
many=()
for (( i = 10; i < 40; i++ )); do many+=("$TMP/r/n$i" ''); done
seed a "${many[@]}"
run "$AD" 'key kbEnd' 'key kbDel' 'key kbDel' 'snap 1' 'run peek 1' "$ESC"
box 1
loadp 1
ok '... at the end of a long list: the list stays full, the focus on the last row' '[[ ${#BR[@]} == 16 && ${BR[15]} == */n12 && $PA != *n11* && $PA != *n10* && $PA == *n12* ]]'

kt_test_log "048_Recent.sh completed"
