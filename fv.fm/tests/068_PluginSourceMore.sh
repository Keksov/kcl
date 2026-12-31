#!/usr/bin/env bash
# 068_PluginSourceMore.sh - the file a plugin stands on (stage P2b), by kfm's
# keys, the rest of 059_PluginSource.sh and 062_PluginSourceLeft.sh: an opening
# that fails in the place of an open plugin leaves that one's file protected;
# F6 with several targets, one of them the file. Each with its control without
# the Source.

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fm_testlib.sh"
fm_init "$(basename "$0" .sh)" "$@"
source "$FM_TESTS_DIR/fm_steplib.sh"
source "$FM_TESTS_DIR/fm_pluglib.sh"
source "$FM_TESTS_DIR/fm_tstlib.sh"
source "$FM_TESTS_DIR/fm_srclib.sh"

kt_test_section "068: a failed opening in the place of an open plugin"
# again STEP... — the plugin open on a.zip, then STEPs open another in the same
# panel, which fails; F8 on a.zip
again() {
    go "${OP[@]}" "$@" 'run T_READ_RC= T_TITLE_RC=' "$(f0 a.zip)" 'key kbF8' 'key kbChar y' 'wait x' "$ROWSNOW"
}
# bad TITLE BOX STEP...
bad() {
    local title=$1
    BOX=$2
    shift 2
    op "$X/a.zip"
    again "$@"
    ok "$title: F8 on a.zip is still refused" \
        '[[ $Q == "$BOX"*"msg Cannot delete a.zip: $ISOPEN|" && $ROWSN -gt 0 && -z $STARTED$ERRS ]] && cont "$X/a.zip" ZIP' "Q [$Q] rows [$ROWSN]"
    OP=("${NOSRC[@]}")
    again "$@"
    ok "… without the Source: F8 removes it" '[[ $Q == "$BOX"* && $Q != *"Cannot delete"* && $ROWSN == 0 && ! -e $X/a.zip ]]' "Q [$Q] rows [$ROWSN]"
}
bad 'its Source fails' 'msg Cannot open tst:y: ' 'run T_SRC=$X/none' 'run po 1 tst y'
bad 'its Read fails' 'msg Cannot read tst:y: ' 'run T_SRC=$X/b T_READ_RC=1' 'run po 1 tst y'
bad 'its Title fails' 'msg Cannot read tst:y: ' 'run T_SRC=$X/b T_TITLE_RC=1' 'run po 1 tst y'

kt_test_section "068: F6 with three marked, one the open file"
marked=("$(f0 a.zip)" 'key kbIns' 'key kbIns' 'key kbIns' 'key kbF6' "type $X/t2" "$ENTER" 'wait x' 'snap b' "$ESC")
op "$X/a.zip"
go "${OP[@]}" "${marked[@]}"
box b || :
ok 'no box before the question; two moved, the open one listed' \
    '[[ -z $Q && $STARTED == *_cpDlg* && $ERRS == "a.zip=refused: $ISOPEN|" && ${BR[*]} == *a.zip* && ! -e $X/b && ! -e $X/c ]] && cont "$X/a.zip" ZIP && cont "$X/t2/b" B && cont "$X/t2/c" C' "Q [$Q] ERRS [$ERRS] STARTED [$STARTED]"
go "${NOSRC[@]}" "${marked[@]}"
ok '… without the Source: all three moved' '[[ -z $Q$ERRS && ! -e $X/a.zip ]] && cont "$X/t2/a.zip" ZIP && cont "$X/t2/b" B && cont "$X/t2/c" C' "Q [$Q] ERRS [$ERRS]"

kt_test_log "068_PluginSourceMore.sh completed"
