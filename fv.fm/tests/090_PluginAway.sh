#!/usr/bin/env bash
# 090_PluginAway.sh - a place at another end (sftp SB1, docs/dev/fm/sftp/SB_CARD.md, C4 and C6): Read says `away` with its rc 1:
# no place above it is looked for, the panel keeps what it shows, one box; what never reads a plugin's panel at all;
# and a Count that opens a job, with its Esc. Count without a job: 071_PluginCount.sh. The climb: 080_PluginChange.sh.

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fm_testlib.sh"
fm_init "$(basename "$0" .sh)" "$@"
source "$FM_TESTS_DIR/fm_steplib.sh"
source "$FM_TESTS_DIR/fm_pluglib.sh"
source "$FM_TESTS_DIR/fm_tstlib.sh"
source "$FM_TESTS_DIR/fm_joblib.sh"

MSG0=1
__FV_FM_PLL=1
W='wait w' Y='key kbChar y'
IN='Open1 x/zq_dir|Read1 x/zq_dir|Title1 x/zq_dir|'
# (the panel one folder below the top, a mark and the focus on entries)
AT=('run po 0 tst x/zq_dir' 'run fv.fm._focus 0 zq_notes' 'key kbIns')
AWAY='run T_READ_RC=1 T_READR=away T_READ_WHY="no answer"'
DEL=('run T_CAN_RC=0 T_DEL_RC=0' 'key kbF8' "$Y")
still() { same_all a b; }

kt_test_section "090: away"
fresh
runp "${AT[@]}" 'run all a' "$AWAY" "${DEL[@]}" 'run all b'
ok 'after a change (F8): not climbed, rows, mark, focus and place stay, one box with the reason' \
    'still && [[ $CALLS == "$IN"*"|Remove1 x/zq_dir zq_notes|Read1 x/zq_dir|Close1|" && $Q == "msg Cannot read tst:x/zq_dir: no answer|" ]]'
# (nothing but the whole word is it)
an=''
for s in '' Away 'away ' gone; do
    fresh
    runp "${AT[@]}" 'run T_READ_DO='\''T_READ_RC=0; if [[ $1 == */* ]]; then T_READ_RC=1 T_READ_WHY=why; fi'\'" T_READR='$s'" "${DEL[@]}" 'run dump b'
    loadd b
    an+="$([[ $CALLS == *"|Read1 x/zq_dir|Up1 x/zq_dir|Read1 x|Title1 x|Close1|" ]] && echo 1)${A0[I_PD]}$Q,"
done
ok 'any other word, or none: climbed as before, without a box' '[[ $an == "1x,1x,1x,1x," ]]'
fresh
runp "${AT[@]}" 'run all a' 'run T_READ_RC=1 T_READ_DO='\''if [[ $1 == */* ]]; then T_READR= T_READ_WHY=gone; else T_READR=away T_READ_WHY=lost; fi'\' "${DEL[@]}" 'run all b'
ok 'gone, and on the way up away: no step further, as it was, one box' \
    'still && [[ $CALLS == *"|Read1 x/zq_dir|Up1 x/zq_dir|Read1 x|Close1|" && $Q == "msg Cannot read tst:x/zq_dir: lost|" ]]'
fresh
runp "${AT[@]}" 'run T_READ_RC=1 T_READR=away T_READ_DO='\''if [[ -n ${T_A-} ]]; then T_READR=; fi; T_A=1'\' "${DEL[@]}" "${DEL[@]}"
ok 'the word of one Read is not the next one'"'"'s' '[[ $CALLS == *"|Read1 x/zq_dir|"*"|Read1 x/zq_dir|Up1 x/zq_dir|Read1 x|"* ]]'
fresh
runp "${AT[@]}" 'run all a' "$AWAY" 'key kbCtrlR' 'run all b'
ok 'Ctrl+R: as it was, one box' 'still && [[ $CALLS == "${IN}Read1 x/zq_dir fresh|Close1|" && $Q == "msg Cannot read tst:x/zq_dir: no answer|" ]]'
fresh
runp "${AT[@]}" 'run fv.fm._focus 0 zq_dir' 'run all a' "$AWAY" "$ENTER" 'run all b'
ok 'Enter: as it was, one box' 'still && [[ $CALLS == "${IN}Enter1 x/zq_dir zq_dir|Read1 x/zq_dir/zq_dir|Close1|" && $Q == "msg Cannot read tst:x/zq_dir/zq_dir: no answer|" ]]'

kt_test_section "090: what never reads a plugin's panel"
fresh
runp "${AT[@]}" 'type :' "$ENTER" 'key kbTab' 'type :' "$ENTER" 'key kbTab' 'key kbCtrlU' 'key kbCtrlU' \
    'run T_CAN_RC=0 T_GET_RC=0' 'key kbF5' "$ENTER" "$W" 'run dump b'
loadd b
ok 'a command line that ends, from either side, Ctrl+U, F5 into a folder' \
    '[[ $CALLS == "${IN}Can1 copyout x/zq_dir|Get1 x/zq_dir zq_notes|Close1|" && -z $Q && -f $D2/zq_notes && ${A0[I_PD]} == x/zq_dir ]]'

fresh
runp "${AT[@]}" 'key kbAltF9' 'run __FV_FM_PLE[tst]=.tst' 'key kbAltF9'
ok 'Alt+F9 there: a plugin that opens no files is called no archive' \
    '[[ $Q == "msg Cannot unpack in tst: this is no archive, F5 copies from it|msg Cannot unpack in tst: F5 copies out of an archive|" ]]'

kt_test_section "090: a Count with a job"
CNT="run T_CAN_RC=0 T_COUNT_RC=0 T_COUNT='2 1 0 4321 0' T_COUNT_DO=\$JOB"
SP='key kbChar  ' CL='key kbCtrlL'
PO=('run po 0 tst x' 'run fv.fm._focus 0 zq_dir')
# sz NAME — a step's: the counted sizes of panel 0, the marks' number and sum
sz() { local -n __d=__FMFV_0_dsz; printf '%s/%s:%s' "${__d[*]}" "${__FV_FM_MCN[0]}" "${__FV_FM_MSZ[0]}" > "$TMP/sz.$1"; }
szv() { rd REPLY "$TMP/sz.$1"; [[ $REPLY == "$2" ]]; }
fresh
jrun "${PO[@]}" "$CNT" "$SP" "$W" 'run sz a' 'run jb x'
rd JB_ "$TMP/jb.x"
nbox
ok 'Space on a folder: the size when the job is done' '[[ $REPLY == 1 && -z $Q && $JB_ == $CLEAN ]] && szv a 4321/1:4321'
fresh
jrun "${PO[@]}" "$CNT" 'run T_WAIT=@$FLAG' "$SP" "$ESC" 'run sz a' 'run jb x' 'run dump b'
rd JB_ "$TMP/jb.x"
ok 'Esc in its box: the mark stays, no size, not a word' '[[ -z $Q && $JB_ == $CLEAN ]] && szv a /1:0'
fresh
jrun "${PO[@]}" "$CNT" 'run T_WAIT=@$FLAG' "$CL" "$ESC" 'run all a' 'key kbF8' "$ESC" 'run all b' 'run sz a' 'snap 1'
ok 'Esc in the box of Ctrl+L and of F8: no sum, no question' 'still && szv a /0:0 && [[ -z $Q && $CALLS != *Remove* ]] && ! box 1'
fresh
jrun "${PO[@]}" "$CNT" 'run T_STATUS=3 T_MSG=boom' "$SP" "$W" 'run sz a'
ok 'its tool fails: a box, the mark stays, no size' '[[ $Q == "msg Cannot count in tst: boom|" ]] && szv a /1:0'
kt_test_log "090_PluginAway.sh completed"
