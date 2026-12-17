#!/usr/bin/env bash
# 030_Painter.sh - TListViewer's Painter field (kfm stage 5; kcl/docs/dev/fm
# PLAN.md 4.3, rule 4 for custom rows):
#   * without Painter nothing changes: the bytes written for a full paint, a
#     Down inside the page (rule 4) and a Down that scrolls are pinned (the
#     pins were taken on the code before the field existed);
#   * with a Painter `FN V Y1 Y2`: called for the item rows only, view rows
#     0-based as drawPart's: a full paint 0 SizeY, a Down inside the page the
#     two rows through drawPart (one call), distant rows one call each, a
#     scroll the whole page; its writes are the frame, == a full repaint;
#     the cursor of the focused item stays the list's, also in two columns;
#   * a Painter that is no function: one Error line, no crash, the event loop
#     goes on; '' brings the built-in rows back.

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fvw_testlib.sh"
fvw_init "$(basename "$0" .sh)" "$@"

kt_test_section "030: TListViewer Painter"

key() {
    local k
    for k; do
        fv.drivers.clearEvent
        FV_EV_WHAT=evKeyDown FV_EV_KEY=$k
        fv.views._virt app HandleEvent
    done
    REPLY="${w2l_data[Focused]} ${w2l_data[TopItem]}"
}
# seg OFFSET -> "cksum size" of the bytes written to the terminal since OFFSET
seg() { REPLY=$(tail -c +"$(( $1 + 1 ))" "$FVW_TMP/screen.out" | cksum); }

fvw_lscene 80 24

kt_test_start "no Painter: the bytes of a full paint, a Down inside the page (rule 4) and a Down that scrolls are as they were before the field (pinned)"
fvw_outsize; o0=$REPLY
fv.views.drawView app
seg "$o0"; p1=$REPLY; fvw_outsize; o1=$REPLY
key kbHome kbDown
seg "$o1"; p2=$REPLY; fvw_outsize; o2=$REPLY
key kbCtrlPgDn kbDown
seg "$o2"; p3=$REPLY
r="$p1|$p2|$p3 ${w2l_data[Focused]} ${w2l_data[TopItem]} [${w2l_data[Painter]-}]"
want="533966368 4283|1088309829 127|2254931592 1123 21 1 []"
if [[ $r == "$want" ]]; then kt_test_pass "ok"; else kt_test_fail "got [$r]"; fi

# the painter: item i at view row y = " P<i>" padded to the row (38 cells), in
# symbol 3 (CListViewer's focused) for the focused item, else 2; the log
# gets "Y1 Y2;" of every call
pnt() {
    PLOG+="$2 $3;"
    local -n d=${1}_data
    local y i t a c
    for (( y = $2; y < $3; y++ )); do
        i=$(( d[TopItem] + y ))
        printf -v t ' P%-36d' "$i"
        if (( i == d[Focused] )); then c=${FV_DRAW_PAL:2:1}; else c=${FV_DRAW_PAL:1:1}; fi
        a=${t//?/$c}
        fv.views.writeLine 0 "$y" 1 "$t" "$a"
    done
}
key kbHome
w2l_data[Painter]=pnt
fv.views.getColor w2l 2; c2=$RESULT; fv.views.getColor w2l 3; c3=$RESULT

kt_test_start "a Painter, full paint: called once with the rows 0 SizeY (0 21); its writes are the frame (item P0 focused in colour 3, P1 in 2), the bar and the frame stay the unit's; == a full repaint"
PLOG=''
fv.views.drawView app
a=$PLOG
fvw_cells 41 1 4; r="$RESULT|${REPLY:0:4}"
fvw_cells 41 2 4; r+="|$RESULT|${REPLY:0:4}"
fv.video.getRow 1; bar=${RESULT:79:1}
if [[ $a == '0 21;' && $r == " P0 |$c3$c3$c3$c3| P1 |$c2$c2$c2$c2" && $bar == '▲' ]] && fvw_full app; then kt_test_pass "ok"; else kt_test_fail "calls [$a] cells [$r] bar [$bar] $FVW_DIFF"; fi

kt_test_start "rule 4 kept: Down inside the page = one drawPart over the two rows (0 2, then 1 3), no full drawView; the focused colour moved; == a full repaint"
PLOG=''
key kbDown; a=$PLOG
PLOG=''
key kbDown; a+="|$PLOG"
fvw_cells 41 1 4; r="${REPLY:0:4}"
fvw_cells 41 3 4; r+="|${REPLY:0:4}"
if [[ $a == '0 2;|1 3;' && $r == "$c2$c2$c2$c2|$c3$c3$c3$c3" && ${w2l_data[Focused]} == 2 ]]; then kt_test_pass "ok"; else kt_test_fail "calls [$a] colours [$r]"; fi
PLOG=''
fvw_full app || kt_test_fail "not a full repaint: $FVW_DIFF"

kt_test_start "rule 4, rows apart (item 2 -> item 5): one call per row (2 3, 5 6); the same item again: its row"
PLOG=''
fv.views.listFocusItem w2l 5; a=$PLOG
PLOG=''
fv.views.listFocusItem w2l 5; a+="|$PLOG"
if [[ $a == '2 3;5 6;|5 6;' && ${w2l_data[Focused]} == 5 ]]; then kt_test_pass "ok"; else kt_test_fail "calls [$a]"; fi

kt_test_start "Ctrl+PgDn (the page's last row) = two rows (5 6, 20 21); a Down that scrolls = the whole page (0 21) once; the frame == a full repaint; the cursor stays the list's"
PLOG=''
key kbCtrlPgDn; a=$PLOG
PLOG=''
key kbDown; a+="|$PLOG"
fvw_cells 41 1 5; r="$RESULT"
fvw_cells 41 21 5; r+="|$RESULT|${w2l_data[CursorX]} ${w2l_data[CursorY]}"
PLOG=''
if [[ $a == '5 6;20 21;|0 21;' && $r == ' P1  | P21 |1 20' ]] && fvw_full app; then kt_test_pass "ok"; else kt_test_fail "calls [$a] cells [$r] $FVW_DIFF"; fi

kt_test_start "a Painter that is no function: one Error line per paint (fv.views._bad: rc 2), no item row drawn, the event loop goes on (a key, drawPart's path too); '' brings the built-in rows back == a full repaint"
src=$(declare -f kk.debug)
DBG=''
kk.debug() { DBG+="$*;"; }
w2l_data[Painter]=nosuch
PLOG=''
fv.views.drawView w2l; fv.views.drawView w2l
fv.drivers.clearEvent; key kbUp; r=$?
eval "$src"
w2l_data[Painter]=''
fv.views.drawView app
fvw_cells 41 2 8   # (list row 1 = item 2 after the Up: top 1)
want="Error: fv.views.TListViewer.Draw: Painter 'nosuch' is not a function;"
if [[ $DBG == "$want$want"* && $r == 0 && -z $PLOG && $RESULT == ' item 2 ' ]] && fvw_full app; then kt_test_pass "ok"; else kt_test_fail "debug [$DBG] rc $r calls [$PLOG] row [$RESULT] $FVW_DIFF"; fi

kt_test_start "a Painter in two columns: called for the rows 0 SizeY, the cursor of the focused item (column 1, row 4) at CursorX = column width + 1 = 21, CursorY 4"
w2l_data[Painter]=pnt w2l_data[NumCols]=2 w2l_data[Focused]=25 w2l_data[TopItem]=0
PLOG=''
fv.views.drawView w2l
r="$PLOG ${w2l_data[CursorX]} ${w2l_data[CursorY]}"
w2l_data[Painter]='' w2l_data[NumCols]=1
if [[ $r == '0 21; 21 4' ]]; then kt_test_pass "ok"; else kt_test_fail "[$r]"; fi

fvw_unlscene
kt_test_log "030_Painter.sh completed"
