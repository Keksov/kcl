#!/usr/bin/env bash
# 012_Places.sh - the ways to a place in an archive that is known as text: `cd arc:`, the
# history of places, a bookmark. Keys: fma_steplib.sh.
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fma_testlib.sh"
fma_init "$(basename "$0" .sh)" "$@"
source "$FM_SUITE_DIR/fma_steplib.sh"
L=$TMP/z
arcs "$L" <<'ARCS'
zinit; ze docs/deep/x d=1; ze docs/b d=22; ze a.txt d=333; zend > m.zip
echo text > z.txt
ARCS
ONE='run fv.fm._focus 0 m.zip' DOCS='run fv.fm._focus 0 docs'

kt_test_section "012: a place typed, from the history, a bookmark"
C="type cd arc:$L/m.zip"
go "$C" "$ENTER" "$W" 'run pan 0' "${C}//docs" "$ENTER" "$W" 'run pan 1' "$C" "$ENTER" "$W" 'run pan 2' "${C}//docs/none" "$ENTER" "$W" 'run pan 3' \
    "${C}//docs/../docs" "$ENTER" "$W" 'type cd arc:m.zip' "$ENTER" "$W" 'type cd arc:'"$L/z.txt" "$ENTER" "$W" 'run pan 4'
on 0; k "cd arc:FILE: the full form of the place" 'arc_at z/m.zip//'
on 1; k "cd arc:FILE//FOLDER" 'arc_at z/m.zip//docs'
on 2; k "... FILE again" 'arc_at z/m.zip//'
on 3; k "a folder that is not there: the panel stays" 'arc_at z/m.zip//'
on 4; k "four boxes, the panel stays" 'arc_at z/m.zip// && [[ $Q == "msg Cannot read arc:@/z/m.zip//docs/none: this folder is not in the archive|msg Cannot open arc:@/z/m.zip//docs/../docs: this is no place in an archive|msg Cannot open arc:m.zip: the full path of an archive is wanted|msg Cannot open arc:@/z/z.txt: not an archive that is known here|" ]]'
fresh
go "$C" "$ENTER" "$W" "type cd $L" "$ENTER" "${C}//" "$ENTER" "$W" "type cd $L" "$ENTER" 'run rows 0 0' "$AD" 'snap 0' "$ENTER" "$W" 'run pan 0'
loadr 0
on 0; load 0
r=${ROWS_//m.zip\/\/>}
k "two spellings of one place: one row in the history" '[[ $ROWS_ != - ]] && (( ${#ROWS_} - ${#r} == 8 ))'
k "Alt+Down, Enter: there again" 'arc_at z/m.zip// && [[ $TXT == *m.zip* ]]'
rm -f "$BM"
go "$ONE" "$ENTER" "$W" "$DOCS" "$ENTER" "$W" "${add[@]}" "$UPK" "$W" "$UPK" "$W" 'run pan 0' "$CD" "$ENTER" "$W" 'run pan 1'
on 0; r=$PLG$FOC_; infile
on 1; k "a bookmark on a folder of it" '[[ $r == m.zip && $FILE == *"/m.zip//docs"* ]] && arc_at z/m.zip//docs ..'
kt_test_log "012_Places.sh completed"
