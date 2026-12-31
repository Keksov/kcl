#!/usr/bin/env bash
# 014_Esc.sh - a listing that takes its time: the box of the job, and Esc in it, which
# leaves the panel as it was, wherever it was asked for. The box itself:
# fv.fm/tests/065_PluginJob.sh. Keys: fma_steplib.sh.
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fma_testlib.sh"
fma_init "$(basename "$0" .sh)" "$@"
source "$FM_SUITE_DIR/fma_steplib.sh"
source "$FM_TESTS_DIR/fm_joblib.sh"
L=$TMP/z Z=$TMP/z/m.zip
arcs "$L" <<'ARCS'
zinit; ze d1/d2/f d=1; ze d1/a d=1; zend > m.zip
zinit; ze d1/d2/g d=1; ze d1/n d=1; zend > ../changed
cp m.zip ../before; cp m.zip $'l\nf.zip' 2>/dev/null
ARCS
ONE='run fv.fm._focus 0 m.zip' D1='run fv.fm._focus 0 d1' D2='run fv.fm._focus 0 d2'
# (HELD: the tool that lists waits for FLAG, 25 s at most; else it is as it is)
HELD=''
PRE='__FV_FM_PLL=60000000'   # (no box for the others)
cat > "$TMP/hold" <<'EOT'
#!/usr/bin/env bash
echo "$BASHPID" >> "$T_PIDS"
while [[ ! -e $1 ]] && (( SECONDS < 25 )); do sleep 0.05; done
exec "${@:2}"
EOT
eval "t_j_$(declare -f tjob.add)"
tjob.add() {
    local -a a=("$@")
    if [[ -n $HELD && $1 == -o ]]; then a=("${@:1:3}" bash "$TMP/hold" "$FLAG" "${@:4}"); fi
    t_j_tjob.add "${a[@]}"
}
NOW='run : > "$FLAG"' HOLD_='run HELD=1 __FV_FM_PLL=300000' GOON='run HELD= __FV_FM_PLL=60000000' CHG='run cat "$TMP/changed" > "$Z"'
# (steps: the box is waited for, seen when it was drawn; by its own delay of 0.3 s;
# not longer than until LIM)
UP_='run if (( SECONDS < LIM )) && [[ ! -s $TMP/boxes || ${__FV_FM_JB[dlg]-} == "" ]]; then SI=$(( SI - 1 )) RESULT=evNothing; return 0; fi'
# goe STEP... - go; BOX times a box was drawn, JB_ what is left of the job (after the step `run jb x`)
goe() {
    cp "$TMP/before" "$Z"; rm -f -- "$FLAG" "$TMP/boxes" "$T_PIDS" "$TMP"/jb.*
    LIM=$(( SECONDS + 40 ))
    go "$@" 'run jb x'
    nbox; BOX=$REPLY JB_=''
    { IFS= read -r -d '' JB_ < "$TMP/jb.x" || :; } 2>/dev/null
}
S0() { local x; on 0; x=$PLC_$FOC_$NAMES$TIT$MARKS$DIR_; on 1; [[ $x == "$PLC_$FOC_$NAMES$TIT$MARKS$DIR_" && -z $Q$EX && $JB_ == "$CLEAN" && $BOX == 1 ]]; }

kt_test_section "014: a listing that takes longer"
goe "$ONE" "$ENTER" "$W" 'run pan 0' 'run fv.fm._leave 0' "$HOLD_" "$ONE" "$ENTER" "$UP_" 'snap box' "$NOW" "$W" 'run pan 1'
on 1; load box; k "the box says what is read; then the archive is there" '[[ $TXT == *"Reading m.zip"* && $BOX == 1 && $JB_ == "$CLEAN" ]] && arc_at z/m.zip//'
if [[ -f $L/$'l\nf.zip' ]]; then
    foc $'l\nf.zip'
    goe "$HOLD_" "$STEP" "$ENTER" "$UP_" 'snap box' "$NOW" "$W" 'run pan 1'
    on 1; load box; k "a name with a line feed: one line of the box" '[[ $TXT == *"Reading l"?"f.zip"* && $JB_ == "$CLEAN" ]] && arc_at z/l%0Af.zip//'
else skip "a name with a line feed" "none can be made here"; fi

kt_test_section "014: Esc"
goe "$ONE" "$HOLD_" 'run pan 0' "$ENTER" "$UP_" "$ESC" 'run pan 1' "$GOON" "$ENTER" "$W" 'run pan 2'
k "at the first listing: the folder's panel stays, no word" 'S0 && file_at z m.zip'
on 2; k "... Enter again opens it" 'arc_at z/m.zip//'
goe "$ONE" "$ENTER" "$W" "$D1" 'key kbIns' "$D1" "$HOLD_" 'run pan 0' "$RR" "$UP_" "$ESC" 'run pan 1' "$GOON" "$ENTER" "$W" 'run pan 2'
k "at Ctrl+R: rows, mark and focus stay" 'S0 && arc_at z/m.zip// d1 && [[ $MARKS == 1 ]]'
on 2; k "... Enter goes on" 'arc_at z/m.zip//d1'
IN=("$ONE" "$ENTER" "$W" "$D1" "$ENTER" "$W" "$D2" "$CHG" "$HOLD_" 'run pan 0')
goe "${IN[@]}" "$ENTER" "$UP_" "$ESC" 'run pan 1' "$GOON" "$UPK" "$W" 'run pan 2'
k "at Enter, the archive has changed: the place stays" 'S0 && arc_at z/m.zip//d1 d2'
on 2; k "... \`..\` leads out: above is the same to wait for" 'file_at z m.zip && [[ -z $Q ]]'
goe "${IN[@]}" "$UPK" "$UP_" "$ESC" 'run pan 1' "$RR" "$UP_" "$ESC" "$GOON" "$UPK" "$W" 'run pan 2'
BOX=$(( BOX - 1 ))
k "at \`..\`: the place stays" 'S0 && arc_at z/m.zip//d1 d2'
on 2; k "... after two of them \`..\` leads out" 'file_at z m.zip && [[ -z $Q ]]'
goe "$ONE" "$ENTER" "$W" "$D1" "$ENTER" "$W" "$HOLD_" "$RR" "$UP_" "$ESC" "$GOON" "$UPK" "$W" 'run pan 2'
on 2; k "Ctrl+R of an archive that has not changed: \`..\` goes up" 'arc_at z/m.zip// d1'
goe "${IN[@]}" "$ENTER" "$UP_" "$ESC" "$GOON" "$ENTER" "$W" 'run pan 2'
on 2; k "Enter again: the folder, as it is now" 'arc_at z/m.zip//d1/d2 && [[ $NAMES == "..|g|" ]]'
kt_test_log "014_Esc.sh completed"
