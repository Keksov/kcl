#!/usr/bin/env bash
# 062_PluginSourceLeft.sh - the file a plugin stands on (stage P2b), by kfm's
# keys, the rest of 059_PluginSource.sh: after the plugin is left, in every way,
# the file is as any other; a Source that is not taken opens nothing.

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fm_testlib.sh"
fm_init "$(basename "$0" .sh)" "$@"
source "$FM_TESTS_DIR/fm_steplib.sh"
source "$FM_TESTS_DIR/fm_pluglib.sh"
source "$FM_TESTS_DIR/fm_tstlib.sh"
source "$FM_TESTS_DIR/fm_srclib.sh"

kt_test_section "062: after the plugin is left"
# gone TITLE STEP... — the plugin left by STEPs, then F8 on a.zip removes it
left() {
    local title=$1
    shift
    op "$X/a.zip"
    go "$@" "$ROWSNOW" "$(f0 a.zip)" 'key kbF8' 'key kbChar y' 'wait x'
    ok "$title: F8 removes the file" '[[ $ROWSN == 0 && -z $ERRS && ! -e $X/a.zip ]]'
}
op "$X/a.zip"
left '`..`' "${OP[@]}" 'key kbTab' 'run fv.fm._focus 1 ..' "$ENTER" 'key kbTab'
left 'cd' "${OP[@]}" 'key kbTab' "type cd $X/t2" "$ENTER" 'key kbTab'
left 'another plugin in its place' "${OP[@]}" 'run T_SRC=' 'run po 1 tst y'
left 'a Read that fails at the opening' 'run T_READ_RC=1' "${OP[@]}"
left 'a Title that fails at the opening' 'run T_TITLE_RC=1' "${OP[@]}"
go "${OP[@]}" 'key kbCtrlU' 'key kbTab' 'run fv.fm._focus 1 a.zip' 'key kbF8'
ok 'after Ctrl+U it is still protected' '[[ $Q == "msg Cannot delete a.zip: $ISOPEN|" && -z $STARTED ]] && cont "$X/a.zip" ZIP'
go "run T_BASE=\$X T_SRC=$(printf '%q' "$X/a.zip")" 'run po 0 tst x' 'run T_BASE=$P' 'run po 1 tst x' 'run fv.fm._focus 0 ..' "$ENTER" \
    "$(f0 a.zip)" 'key kbF8' "$ROWSNOW"
ok 'both panels on the file, one left: still protected' \
    '[[ $Q == "msg Cannot delete a.zip: $ISOPEN|" && $ROWSN -gt 0 && -z $STARTED ]] && cont "$X/a.zip" ZIP'
__FV_FM_SRP=("$X/a.zip") __FV_FM_SRK=(f) __FV_FM_SRO=(gone)
go "$ROWSNOW"
ok 'rows left over, kfm started again: none' '[[ $ROWSN == 0 ]]'
__FV_FM_SRP=() __FV_FM_SRK=() __FV_FM_SRO=()

kt_test_section "062: a Source that is not taken"
# bad TITLE REASON SETTINGS — the box once, Close once, no row, the panel as it
# was
bad() {
    go "run T_BASE=\$P; $3" 'run all a' 'run po 1 tst x' 'run all b' "$ROWSNOW"
    WHYB=$2
    ok "$1" '[[ $Q == "msg Cannot open tst:x: $WHYB|" && $CALLS == "Open1 x|Src1|Close1|" && $ROWSN == 0 && $RCS == 1 ]] && same_all a b'
}
bad 'rc 1 and a reason' 'no archive here' 'T_SRC="no archive here" T_SRC_RC=1'
bad 'rc 1 without one' 'the plugin does not name its file' 'T_SRC= T_SRC_RC=1'
# (rc 2 is an Esc: no box, the status the Esc's)
go 'run T_BASE=$P; T_SRC= T_SRC_RC=2' 'run all a' 'run po 1 tst x' 'run all b' "$ROWSNOW"
ok 'rc 2: no box, Close once, no row, the panel as it was' '[[ -z $Q && $CALLS == "Open1 x|Src1|Close1|" && $ROWSN == 0 && $RCS == 2 ]] && same_all a b'
bad 'a relative path' 'it does not name its file by a full path' 'T_SRC=a.zip'
bad 'a folder' 'its file is not there' 'T_SRC=$X'
bad 'a file that is not there' 'its file is not there' 'T_SRC=$X/none'

# (an error of bash's own ends a subshell, where `run` has kfm: asked here, in
# the main shell, as kfm runs)
rm -f -- "$TLOG"
: > "$TMP/asked"
ASKED=$TMP/asked
r=0 q='' c=''
T_SRC_BAD=1
fv.fm._plOpen 0 tst x || r=$?
unset T_SRC_BAD
rd q "$TMP/asked"
rd c "$TLOG"
k=${c#Open} k=${k%% *}
kt_test_start "an error of bash's own in Source: the box, Close once, no row"
if [[ $r == 1 && $q == "msg Cannot open tst:x: an error in the plugin|" && $c == "Open$k x|Src$k|Close$k|" && ${#__FV_FM_SRP[@]} == 0 && -z ${__FV_FM_PL[0]} ]]; then kt_test_pass ok
else kt_test_fail "rc [$r] box [$q] calls [$c] rows ${#__FV_FM_SRP[@]}"; fi

kt_test_log "062_PluginSourceLeft.sh completed"
