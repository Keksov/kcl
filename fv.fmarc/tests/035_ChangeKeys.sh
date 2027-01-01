#!/usr/bin/env bash
# 035_ChangeKeys.sh - F8 and F7 in an archive by keys: the question and its No, the panel and the focus after it, a folder
# that goes with its last entry, both panels on one archive, the box of the job and Esc in it, an archive that has
# changed. What is in the archive afterwards: 031_Change.sh. Keys: fma_steplib.sh.
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fma_testlib.sh"
fma_init "$(basename "$0" .sh)" "$@"
source "$FM_SUITE_DIR/fma_steplib.sh"
source "$FM_TESTS_DIR/fm_joblib.sh"
obj
# (a zip where no tar can be changed: no GNU tar)
K=tar
if ! tarchive.can tar delete; then skip "a tar" "$RESULT"; K=zip; fi
if [[ $K == zip ]] && ! tarchive.can zip delete; then skip "a zip" "$RESULT"; else
L=$TMP/z R=$TMP/two Z=$TMP/z/t.$K
arcs "$L" <<'ARCS'
if [[ $K == zip ]]; then zinit; ze d1/d2/f d=1; ze d1/a d=22; ze b d=333; ze '$(touch ran)' d=4; zend > ../before; exit; fi
{ th d1/d2/f 0 '' 1; th d1/a 0 '' 22; th b 0 '' 333; th '$(touch ran)' 0 '' 4; tend; } > ../before
ARCS
eval "t_ask_$(declare -f fv.fm._ask)"
fv.fm._ask() { printf '%s|' "$2" >> "$TMP/asks"; t_ask_fv.fm._ask "$@"; }
# (HELD N: the Nth command from then on waits for FLAG, 25 s at most)
HELD=0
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
    if [[ $1 == -o ]] && (( HELD && --HELD == 0 )); then a=("${@:1:3}" bash "$TMP/hold" "$FLAG" "${@:4}"); fi
    t_j_tjob.add "${a[@]}"
}
UP_='run if (( SECONDS < LIM )) && [[ ! -s $TMP/boxes || ${__FV_FM_JB[dlg]-} == "" ]]; then SI=$(( SI - 1 )) RESULT=evNothing; return 0; fi'
UPC_='run if (( SECONDS < LIM )) && [[ ${__FV_FM_JB[dlg]-} == "" || ${__FV_FM_JB[say]-} != Comparing ]]; then SI=$(( SI - 1 )) RESULT=evNothing; return 0; fi'
# goc STEP... - go; ASK the questions; SAME 1: the archive is the old one to the byte; BES what is beside it; BOX, JB_ as in 014_Esc.sh
goc() {
    cp "$TMP/before" "$Z"; rm -f -- "$FLAG" "$TMP/boxes" "$TMP/asks" "$T_PIDS" "$TMP"/jb.*
    LIM=$(( SECONDS + 40 ))
    go "run fv.fm._focus 0 t.$K" "$ENTER" "$W" "$@" 'run jb x'
    nbox; BOX=$REPLY JB_='' ASK='' SAME=0 BES=$(ls -A "$L")
    { IFS= read -r -d '' JB_ < "$TMP/jb.x" || :; } 2>/dev/null
    { IFS= read -r -d '' ASK < "$TMP/asks" || :; } 2>/dev/null
    if [[ $(cksum < "$Z") == "$(cksum < "$TMP/before")" ]]; then SAME=1; fi
}
# kc TITLE CONDITION - as `k`, and nothing is beside the archive, nothing was run
kc() { k "$1" "{ $2; } && [[ \$BES == t.$K && -z \$EX && \$JB_ == \"\$CLEAN\" ]] || { BOX=\"\$BOX r [\$r] same [\$SAME] asked [\$ASK] beside [\$BES]\"; false; }"; }
foc '$(touch ran)'; RAN_=$STEP
foc b; B_=$STEP
foc d1; D1_=$STEP
F8='key kbF8' YES='key kbChar y'

kt_test_section "035: F8 and F7"
goc "$B_" 'run pan 0' "$F8" "$ENTER" "$W" 'run pan 1'
kc "No: nothing happens" '[[ $SAME == 1 && $ASK == "Delete b from t.$K?|" && -z $Q ]] && cmp -s "$TMP/pan.0" "$TMP/pan.1"'
goc "$RAN_" "$F8" "$YES" "$W" 'run pan 0' "$D1_" "$F8" "$YES" "$W" 'run pan 1' 'key kbF7' 'type $(touch x) %' "$ENTER" "$W" 'run pan 2'
on 0; r="$NAMES>$FOC_"; on 1; r+=" $NAMES>$FOC_"; on 2; r+=" $NAMES>$FOC_"
kc "a file, a folder, a new one: the rows and the focus" \
    '[[ $r == "..|d1|b|>b ..|b|>b ..|\$(touch x) %|b|>\$(touch x) %" && -z $Q && $ASK == "Delete \$(touch ran) from t.$K?|Delete d1 (2 files, 3 bytes) from t.$K?|" ]]'
goc "$D1_" "$ENTER" "$W" 'run fv.fm._focus 0 d2' "$ENTER" "$W" 'run fv.fm._focus 0 f' "$F8" "$YES" "$W" 'run pan 0'
on 0; kc "the last entry of a folder: the nearest one above it" '[[ $NAMES == "..|a|" && -z $Q ]] && arc_at z/t.$K//d1'

kt_test_section "035: both panels on it"
goc "$D1_" "$ENTER" "$W" 'key kbTab' "run fv.fm._go 1 \"\$L\" t.$K" "$ENTER" "$W" 'key kbIns' 'run fv.fm._focus 1 d1' "$F8" "$YES" "$W" 'run pan 0'
on 0 1; r="$NAMES>$FOC_ $PLC_"; on 0; r+=" $NAMES>$FOC_ $PLC_"; kc "the folder that the other one shows" '[[ -z $Q && $r == "..|\$(touch ran)|b|>\$(touch ran) @/z/t.$K// ..|\$(touch ran)|b|>.. @/z/t.$K//" ]]'

kt_test_section "035: the box and Esc"
goc "$B_" 'run pan 0' 'run HELD=1 __FV_FM_PLL=300000' "$F8" "$YES" "$UP_" 'snap box' "$ESC" 'run pan 1'
load box; kc "while it is packed: the box says so, and nothing is changed" '[[ $TXT == *"Deleting from t.$K"* && $TXT == *Packing* && $SAME == 1 && -z $Q ]] && cmp -s "$TMP/pan.0" "$TMP/pan.1"'
goc "$B_" 'run pan 0' 'run HELD=3 __FV_FM_PLL=300000' "$F8" "$YES" "$UPC_" 'snap box' "$ESC" 'run pan 1'
load box; kc "while it is compared, the last step" '[[ $TXT == *Comparing* && $SAME == 1 && -z $Q ]] && cmp -s "$TMP/pan.0" "$TMP/pan.1"'
goc "$B_" 'run printf x >> "$Z"; cp "$Z" "$TMP/before.x"' "$F8" "$YES" "$W" 'run pan 0'
on 0; kc "changed by another program: the reason, and it is as that one left it" '[[ $Q == "msg Cannot delete from t.$K: the archive has changed: Ctrl+R|" && $NAMES == *"b|"* ]] && cmp -s "$Z" "$TMP/before.x"'
fi
kt_test_log "035_ChangeKeys.sh completed"
