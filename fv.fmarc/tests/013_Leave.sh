#!/usr/bin/env bash
# 013_Leave.sh - the archive is changed, damaged or removed behind the panel: what Enter,
# Ctrl+R and `..` say then, that the panel stays as it was, and that `..` always leads out.
# The same without keys: 005_Changed.sh. Keys: fma_steplib.sh.
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fma_testlib.sh"
fma_init "$(basename "$0" .sh)" "$@"
source "$FM_SUITE_DIR/fma_steplib.sh"
A=$TMP/a L=$TMP/z/sub Z=$TMP/z/sub/m.zip
arcs "$A" <<'ARCS'
zinit; ze d1/d2/d3/f d=1; ze d1/a d=1; zend > one
zinit; ze d1/n d=1; ze other d=1; zend > nod2
zinit; ze top d=1; zend > flat
echo 'some text' > text
ARCS
mkdir -p "$L"
# (DEEP: in d1/d2; the change is put in before the keys)
DEEP=("run fv.fm._go 0 \"\$L\" m.zip" "$ENTER" "$W" 'run fv.fm._focus 0 d1' "$ENTER" "$W" 'run fv.fm._focus 0 d2' "$ENTER" "$W" 'run fv.fm._focus 0 d3' 'run pan 0')
# deep CHANGE STEP... - a run from there; `S0` says that the panel is as it was then
deep() { cp "$A/one" "$Z"; go "${DEEP[@]}" "run $1" "${@:2}"; }
S0() { local x; on 0; x=$PLC_$FOC_$NAMES$TIT; on "$1"; [[ $x == "$PLC_$FOC_$NAMES$TIT" && $PLC_ == @/z/sub/m.zip//d1/d2 && $FOC_ == d3 ]]; }
NO='not an archive that is known here'
CR='msg Cannot read arc:@/z/sub/m.zip//d1' CU='msg Cannot go up: '

kt_test_section "013: it is no archive any more"
TX='cat "$A/text" > "$Z"'
deep "$TX" "$ENTER" "$W" 'run pan 1' "$ENTER" "$W" 'run pan 2' "$UPK" "$W" 'run pan 3'
k "Enter, twice: a box each time, the panel stays" 'S0 1 && S0 2 && [[ $Q == "$CR/d2/d3: $NO|$CR/d2/d3: $NO|$CU$NO|" ]]'
on 3; k "... \`..\` leads out at once, on the file" 'file_at z/sub m.zip'
deep "$TX" "$RR" "$W" 'run pan 1' 'key kbCtrlPgUp' "$W" 'run pan 2'
k "Ctrl+R: a box, the rows stay" 'S0 1 && [[ $Q == "$CR/d2: $NO|$CU$NO|" ]]'
on 2; k "... Ctrl+PgUp: out" 'file_at z/sub m.zip'
deep "$TX" "$UPK" "$W" 'run pan 1' "$UPK" "$W" 'run pan 2'
k "\`..\` first: a box, the panel stays" 'S0 1 && [[ $Q == "$CR: $NO|$CU$NO|" ]]'
on 2; k "... the second time: out" 'file_at z/sub m.zip'
deep "$TX" "$RR" "$W" 'run cat "$A/one" > "$Z"' "$UPK" "$W" 'run pan 1'
on 1; k "whole again, unseen: \`..\` still leads out" 'file_at z/sub m.zip'
deep "$TX" "$RR" "$W" 'run cat "$A/one" > "$Z"' "$RR" "$W" "$UPK" "$W" 'run pan 3'
on 3; k "... seen by Ctrl+R: \`..\` goes up" 'arc_at z/sub/m.zip//d1 d2 && [[ $Q == "$CR/d2: $NO|" ]]'

kt_test_section "013: it is gone"
GO='the archive is not there'
deep 'rm "$Z"' "$ENTER" "$W" 'run pan 1' "$RR" "$W" 'run pan 2' "$UPK" "$W" 'run pan 3'
k "Enter, Ctrl+R: a box, the panel stays" 'S0 1 && S0 2 && [[ $Q == "$CR/d2/d3: $GO|$CR/d2: $GO|$CU$GO|" ]]'
on 3; k "... \`..\`: out" 'file_at z/sub ..'
deep 'rm "$Z"' 'run fv.fm._focus 0 ..' "$ENTER" "$W" 'run pan 1'
on 1; k "\`..\` first: out at once" 'file_at z/sub && [[ $Q == "$CU$GO|" ]]'
deep 'rm -r "$L"' "$UPK" "$W" 'run pan 1'
on 1; k "the folder over it too: the nearest that is there" 'file_at z && [[ $Q == "$CU$GO|" ]]'
mkdir -p "$L"

kt_test_section "013: another archive in its place"
IN='this folder is not in the archive'
deep 'cat "$A/nod2" > "$Z"' "$ENTER" "$W" 'run pan 1' "$RR" "$W" 'run pan 2' "$UPK" "$W" 'run pan 3'
k "without the folder: Enter, Ctrl+R say it, the panel stays" 'S0 1 && S0 2 && [[ $Q == "$CR/d2/d3: $IN|$CR/d2: $IN|" ]]'
on 3; k "... \`..\`: the folder above, as it is now" 'arc_at z/sub/m.zip//d1 && [[ $NAMES == "..|n|" ]]'
deep 'cat "$A/flat" > "$Z"' "$UPK" "$W" 'run pan 1' "$UPK" "$W" 'run pan 2' "$UPK" "$W" 'run pan 3'
k "without any of them: \`..\` says it, the panel stays" 'S0 1 && [[ $Q == "$CR: $IN|" ]]'
on 2; k "... the second time: the top" 'arc_at z/sub/m.zip// && [[ $NAMES == "..|top|" ]]'
on 3; k "... then out" 'file_at z/sub m.zip'
kt_test_log "013_Leave.sh completed"
