#!/usr/bin/env bash
# 011_Move.sh - moving about in an archive by keys and the mouse: down, `..`, out, the
# focus on the way back, reading again, both panels. What opens one: 010_Open.sh; the
# ways to a place as text: 012_Places.sh. Keys: fma_steplib.sh.
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fma_testlib.sh"
fma_init "$(basename "$0" .sh)" "$@"
source "$FM_SUITE_DIR/fma_steplib.sh"
L=$TMP/z
arcs "$L" <<'ARCS'
zinit; ze docs/deep/x d=1; ze docs/b d=22; ze a.txt d=333; ze $'c%d\te/f' d=1; zend > m.zip
zinit; ze new d=1; ze docs/n d=1; zend > ../two.zip
cp m.zip a.zip; echo text > z.txt; mkdir zz
ARCS
ONE='run fv.fm._focus 0 m.zip'
F() { printf -v REPLY 'run fv.fm._focus %q %q' "${2-0}" "$1"; }
F docs; DOCS=$REPLY; F deep; DEEP=$REPLY; F a.txt; TXT_=$REPLY
PU='key kbCtrlPgUp' MARK='key kbIns' UU='key kbCtrlU'
# (times that a tool was started for an archive)
eval "t_j_$(declare -f tjob.run)"
tjob.run() { printf x >> "$TMP/jobs"; t_j_tjob.run "$@"; }
goj() { rm -f -- "$TMP/jobs"; go "$@"; JOBS=''; { IFS= read -r -d '' JOBS < "$TMP/jobs" || :; } 2>/dev/null; JOBS=${#JOBS}; }

kt_test_section "011: down and up"
goj "$ONE" "$ENTER" "$W" 'run pan 0' "$DOCS" "$ENTER" "$W" 'run pan 1' "$DEEP" "$DN" "$W" 'run pan 2' "$UPK" "$W" 'run pan 3' \
    'run fv.fm._focus 0 ..' "$ENTER" "$W" 'run pan 4' "$DOCS" "$ENTER" "$W" "$PU" "$W" 'run pan 5' "$PU" "$W" 'run pan 6'
on 0; k "opened: the focus on \`..\`" 'arc_at z/m.zip// ..'
on 1; k "Enter on a folder" 'arc_at z/m.zip//docs .. && [[ $NAMES == "..|deep|b|" && $TIT == @/z/m.zip/docs && $DIR_ == @/z ]]'
on 2; k "Ctrl+PgDn on one" 'arc_at z/m.zip//docs/deep .. && [[ $NAMES == "..|x|" ]]'
on 3; k "Backspace: the focus on where we came from" 'arc_at z/m.zip//docs deep'
on 4; k "Enter on \`..\`" 'arc_at z/m.zip// docs'
on 5; k "Ctrl+PgUp" 'arc_at z/m.zip// docs'
on 6; k "... out, on the archive" 'file_at z m.zip'
k "the archive was listed once for all of it" '[[ $JOBS == 1 && -z $Q$EX ]]'
goj "$ONE" "$ENTER" "$W" 'at docs' "${dbl[@]}" "$W" 'run pan 0' 'at deep' 'run MX=$(( MX - 1 ))' 'at ..' "${dbl[@]}" "$W" 'run pan 1' \
    "$DOCS" 'key kbF3' "$W" 'run pan 2'
on 0; k "a double click on a folder" 'arc_at z/m.zip//docs ..'
on 1; k "... on \`..\`" '[[ -z $Q$EX ]] && arc_at z/m.zip// docs'
on 2; k "F3 on a folder goes in" 'arc_at z/m.zip//docs ..'
F $'c%d\te'; ODD=$REPLY
goj "$ONE" "$ENTER" "$W" "$ODD" "$ENTER" "$W" 'run pan 0' "$UPK" "$W" 'run pan 1' "$TXT_" "$ENTER" 'run pan 2' "$DN" 'run pan 3'
on 0; k "a name with a % and a TAB" "arc_at 'z/m.zip//c%25d%09e' .."
on 1; k "... and back" "arc_at z/m.zip// 'c%d<T>e'"
on 2; r=$PLC_$FOC_; on 3; k "a file in it: nothing" '[[ $r == @/z/m.zip//a.txt && $PLC_$FOC_ == "$r" && -z $Q$EX ]]'

kt_test_section "011: read again, the other panel"
goj "$ONE" "$ENTER" "$W" "$TXT_" "$MARK" "$DOCS" "$RR" "$W" 'run pan 0' 'run cat "$TMP/two.zip" > "$L/m.zip"' "$TXT_" 'run pan 1' "$RR" "$W" 'run pan 2'
on 0; k "Ctrl+R: the mark and the focus stay" 'arc_at z/m.zip// docs && [[ $MARKS == 1 ]]'
on 1; r=$NAMES; on 2; k "... with another content: that" '[[ $r == "..|c%d<T>e|docs|a.txt|" && $NAMES == "..|docs|new|" && $JOBS == 3 && -z $Q ]]'
cp "$L/a.zip" "$L/m.zip"
goj "$ONE" "$ENTER" "$W" "$DOCS" "$ENTER" "$W" "$UU" 'run pan 0' "$UU" 'run pan 1' 'key kbTab' 'run pan 2' "$UPK" 'run pan 3' 'key kbTab' "$UPK" "$W" 'run pan 4'
on 0; r=$PLG$DIR_; on 0 1; k "Ctrl+U: in the other panel" '[[ $r == @/two ]] && arc_at z/m.zip//docs'
on 1; k "... and back" 'arc_at z/m.zip//docs'
on 3; r=$PLC_; on 3 1; k "Tab, Backspace: the other panel's folder, not the archive" '[[ $r == @/z/m.zip//docs && $DIR_ == @ ]]'
on 4; k "Tab again: in the archive" 'arc_at z/m.zip// docs'
R=$L
goj "$ONE" "$ENTER" "$W" "$DOCS" "$ENTER" "$W" 'key kbTab' 'run fv.fm._focus 1 m.zip' "$ENTER" "$W" 'run pan 0' 'run fv.fm._focus 1 docs' "$ENTER" "$W" "$UPK" "$W" "$UPK" "$W" 'run pan 1' 'key kbTab' "$UPK" "$W" 'run pan 2'
R=$TMP/two
on 0; r=$PLC_; on 0 1; k "one archive in both panels" 'arc_at z/m.zip// .. && [[ $r == @/z/m.zip//docs ]]'
on 1; r=$PLC_; on 1 1; k "... one leaves, the other stays" 'file_at z m.zip && [[ $r == @/z/m.zip//docs ]]'
on 2; k "... and goes on" 'arc_at z/m.zip// docs'
kt_test_log "011_Move.sh completed"
