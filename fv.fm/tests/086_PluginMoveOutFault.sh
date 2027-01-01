#!/usr/bin/env bash
# 086_PluginMoveOutFault.sh - F6 out of a plugin's panel when the plugin says no, when the user ends it, and when what was
# placed is not what it should be: nothing is removed from there then, and a box says so. The rest: 085_PluginMoveOut.sh.

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fm_testlib.sh"
fm_init "$(basename "$0" .sh)" "$@"
source "$FM_TESTS_DIR/fm_steplib.sh"
source "$FM_TESTS_DIR/fm_pluglib.sh"
source "$FM_TESTS_DIR/fm_tstlib.sh"
source "$FM_TESTS_DIR/fm_cplib.sh"
source "$FM_TESTS_DIR/fm_mvoutlib.sh"
STILL='msg The files are copied. They are still in the archive: '
ONE="$CO zq_notes [move]|" RM='Remove1 x zq_notes [moved]|'

kt_test_section "086: the plugin says no"
mo 'run T_DEL_RC=1 T_DEL="bad day"; fv.fm._focus 0 zq_dir' 'key kbIns' 'run fv.fm._focus 0 zq_notes' 'key kbIns' "${F6_[@]}" 'run mk a'
rd m "$TMP/mk.a"
k 'to `Remove`: the files are there, the marks are gone, as with F5' '[[ $CALLS == "$CO zq_dir zq_notes [move]|Remove1 x zq_dir|zq_notes [moved]|" && $Q == "${STILL}bad day|" && -z $E && $m == "0/"* ]] && tree "zq_dir=copy of zq_dir zq_notes=copy of zq_notes $HAS"'
mo 'run T_DEL_RC=2' "${F6_[@]}"
k 'an Esc there' '[[ $CALLS == "$ONE$RM" && $Q == "${STILL}cancelled|" ]]'
mo "run T_DEL_DO='__FV_FM_PLX=1'" "${F6_[@]}"
k '... and it has done it all the same' '[[ $CALLS == "$ONE$RM$AGAIN" && -z $Q$E ]]'
mo 'run T_GET_RC=1 T_GET="bad day"' "${F6_[@]}" 'run T_GET_RC=2' "${F6_[@]}"
k 'to `Get`, and an Esc there: nothing is copied or removed' '[[ $CALLS == "$ONE$ONE" && $Q == "msg Cannot move from tst: bad day|" ]] && tree "$HAS"'

kt_test_section "086: not in its place"
mo "run echo old > $D2/zq_notes" "$ALL3" "${F6_[@]}" "$ESC" "$W"
k 'Esc in the question of what is there' '[[ $CALLS != *Remove* && -z $E ]] && tree "zq_notes=old $HAS"'
mo 'run eval "t_r_$(declare -f fv.fm._cpFinish)"; fv.fm._cpFinish() { t_r_fv.fm._cpFinish; tjob.cancel; return 1; }' "${F6_[@]}" "$ESC" "$W"
k 'Esc while it is placed: what is there is there, and nothing is removed' '[[ $CALLS == "$ONE" && $Q == "${STILL}cancelled|" && -f $D2/zq_notes ]]'
mo 'run eval "t_r_$(declare -f fv.fm._unRm)"; fv.fm._unRm() { t_r_fv.fm._unRm; rm -f -- "$D2/zq_run.sh"; }' "$ALL3" "${F6_[@]}"
k 'gone again before the end: none is removed' '[[ $CALLS != *Remove* && $Q == "${STILL}zq_run.sh is not in the target any more|" && -f $D2/zq_notes ]]'
mo 'run eval "t_r_$(declare -f fv.fm._mvRoute)"; fv.fm._mvRoute() { t_r_fv.fm._mvRoute; __fvmc_rt=(c); }' "${F6_[@]}" "$ESC" "$W"
k 'copied, not renamed into its place: it stays, and is told' '[[ $CALLS == "$ONE" && $E == "Copied 1 zq_notes=copied; it stays in the archive: kfm cannot tell here whether all of it is in its place| retry;" ]] && tree "zq_notes=copy of zq_notes $HAS"'
mo "$(gd "$FOLD")" "run mkdir -p $D2/zq_dir/a" "$ALL3" "${F6_[@]}" "$ESC" "$W"
k 'a file in it that cannot be placed: the folder stays there' '[[ $CALLS == *"|Remove1 x zq_notes|zq_run.sh [moved]|$AGAIN" && $E == "Copied 3 zq_dir=copied without 1 entry: a (the target has a folder of that name)| retry;" && -d $D2/zq_dir/a ]]'
mo "$(gd "$FOLD")" "run mkdir -p $D2/zq_dir/a" "$ALL3" "${F6_[@]}" "run rmdir $D2/zq_dir/a" 'key kbAltR r' "$W"
k '... and goes after a Retry that has placed it' '[[ $CALLS == *"|Remove1 x zq_dir|zq_notes|zq_run.sh [moved]|$AGAIN" && $(<"$D2/zq_dir/a") == a && -z $Q ]]'
kt_test_log "086_PluginMoveOutFault.sh completed"
