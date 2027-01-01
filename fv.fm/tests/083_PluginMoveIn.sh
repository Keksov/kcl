#!/usr/bin/env bash
# 083_PluginMoveIn.sh - F6 from a folder into a plugin's panel, with the tests' plugin (fm_tstplug.sh): the sources go only after
# the plugin's own yes, and only what is still what it was before the plugin was asked; what stays is
# told. Changed meanwhile, and refused: 084_PluginMoveInFault.sh. Everything is below $TMP. Real archives: fv.fmarc/tests/042_MoveIn.sh.

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fm_testlib.sh"
fm_init "$(basename "$0" .sh)" "$@"
source "$FM_TESTS_DIR/fm_steplib.sh"
source "$FM_TESTS_DIR/fm_pluglib.sh"
source "$FM_TESTS_DIR/fm_tstlib.sh"
source "$FM_TESTS_DIR/fm_cplib.sh"
source "$FM_TESTS_DIR/fm_mvinlib.sh"

kt_test_section "083: the sources go after a yes"
pt 'key kbF6' 'snap b' "$ENTER" "$W"
k 'done: they are gone, both panels are read again' '[[ $CALLS == "$PUT|$AGAIN" && -z $AS$Q$E$MK ]] && tree "a.zip=zip"'
asked b; k '... the line has the title of its panel' '[[ $REPLY == *"Move 1 file and 1 folder to: /a.zip/docs "* ]]'
pt 'key kbF6' "type $P" "$ENTER" "$W"
k 'a folder typed there: a move as ever, the plugin is not asked' '[[ $CALLS == "$CI" && -f $P/zq_other && -f $P/zq_sub/in && -z $AS$Q$E ]] && tree "a.zip=zip"'

kt_test_section "083: no yes, and nothing goes"
pt 'run T_PUT_RC=1 T_PUT="bad day"' "${F6_[@]}"
k 'a reason' '[[ $CALLS == "$PUT|" && $Q == "msg Cannot move to /a.zip/docs: bad day|" && $MK == "zq_other zq_sub " && -z $E ]] && tree "$ALL"'
pt 'run T_PUT_RC=2' "${F6_[@]}" 'run T_PUT_RC=3 T_PUT="1 file: a"' "${F6_[@]}" "$ENTER" "$W" "${F6_[@]}" "$ESC" "$W"
k 'an Esc of the member; No, and Esc, in the question' \
    '[[ $CALLS == "$PUT|$PUT|$PUT|" && $AS == "Move=1 file is in the archive already: a. Replace it?=|Move=1 file is in the archive already: a. Replace it?=|" && -z $Q$E ]] && tree "$ALL"'
pt 'run T_PUT_RC=7' "${F6_[@]}"
k 'a status that is none' '[[ $CALLS == "$PUT|" && -n $Q ]] && tree "$ALL"'
pt "$(pd '__FV_FM_PLX=1')" "${F6E[@]}"
k 'an Esc, and the member has done it all the same: the sources stay, and both are told' \
    '[[ $CALLS == "$PUT|$AGAIN" && $E == "Moved 2 zq_sub=${NOW}source kept: cancelled|zq_other=${NOW}source kept: cancelled|;" ]] && tree "$ALL"'
pt "$(pd 'if [[ -z ${4-} ]]; then T_PUT_RC=3 T_PUT="1 file: a" T_PUTR=A; else T_PUT_RC=0; fi')" 'key kbF6' "$ENTER" "$W" "$Y" "$W"
k 'Yes: they go' '[[ $CALLS == "$PUT|Put1 x @ zq_sub|zq_other replace A|$AGAIN" && -z $Q$E ]] && tree "a.zip=zip"'
kt_test_log "083_PluginMoveIn.sh completed"
