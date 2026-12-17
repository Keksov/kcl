#!/usr/bin/env bash
# 006_Pty.sh - kfm on a real terminal (FM-D14, PLAN §7.3): fv.fm.main inside
# util-linux script(1)'s pty (fv.video's harness tests/fvv_pty.sh; SKIP with
# reason ENV where the runtime has none: Git-bash, BSD, macOS), the caller
# holding its own INT trap:
#   * Ctrl+C typed twice (0x03; FV_VIDEO_CTRLC=key: intr undefined, so no
#     SIGINT) is the key kbCtrlC twice (NCC 2), F10 then quits: 0, the
#     terminal restored (stty -g equal, ?1049l ?25h ?7h, mouse and bracketed
#     paste off), the caller's INT trap its own and never run;
#   * SIGTERM: 143, restored; SIGHUP: 129, restored;
#   * kill -INT from outside: 130, restored, the caller's INT handler once
#     (fv.video's INT row).
# No process survives a case (the reader and its watchdog recorded).

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fm_testlib.sh"
fm_init "$(basename "$0" .sh)" "$@"
source "$FM_TESTS_DIR/../../fv.video/tests/fvv_pty.sh"
FVP_ROOT=$FVW_TMP/pty
mkdir -p "$FVP_ROOT"

kt_test_section "006: kfm on a pty: Ctrl+C a key, the signals restore"

# the child (after fvv_pty's preamble): a fixture, the reader's pids
# recorded, `ready` at the first event read (the first frame is out), the
# caller's INT trap; the log line "rc NCC [the INT trap after]"
BODY='mkdir -p "$D/fix/sub"; : > "$D/fix/a.txt"
kk.uses fv.fm || exit 91
eval "fm_rs_$(declare -f fv.video._rstart)"
fv.video._rstart() {
    fm_rs_fv.video._rstart "$@"
    local r=$?
    printf "%s" "${__FV_VI_RPID-}" > "$D/rpid"; printf "%s" "${__FV_VI_WPID-}" > "$D/rpidw"
    return $r
}
eval "fm_ge_$(declare -f fv.drivers.getEvent)"
fv.drivers.getEvent() {
    if [[ ! -e $D/ready ]]; then : > "$D/ready"; fi
    fm_ge_fv.drivers.getEvent "$@"
}
trap "note callerINT" INT
fv.fm.main "$D/fix"
r=$?
note "end $r $__FV_FM_NCC [$(trap -p INT)]"
exit $r'
T="[trap -- 'note callerINT' SIGINT]"
NL=$'\n'

TITLES=("Ctrl+C typed twice: the key twice (NCC 2), no SIGINT; F10 quits: 0, restored, the caller's INT trap its own and never run"
    "SIGTERM: 143, restored"
    "SIGHUP: 129, restored"
    "kill -INT from outside: 130, restored, the caller's INT handler once")

# check NAME RC — BAD: what is wrong with the case's status and restore;
# L = its log
check() {
    BAD=''
    fvp_file "$1" rc
    [[ $REPLY == "$2" ]] || BAD+=" rc=$REPLY"
    fvp_restored "$1" || BAD+=" $REPLY"
    fvp_file "$1" log; L=$REPLY
}

run_pty() {
    fvp_case cc "$BODY"
    fvp_run cc ready sleep:0.5 'type:\003' sleep:0.3 'type:\003' sleep:0.3 'type:\e[21~'
    kt_test_start "${TITLES[0]}"
    check cc 0
    if [[ -z $BAD && $L == "end 0 2 $T" ]]; then kt_test_pass ok; else kt_test_fail "$BAD log=[${L//$NL/|}]"; fi

    fvp_case term "$BODY"
    fvp_run term ready sleep:0.5 sig:TERM
    kt_test_start "${TITLES[1]}"
    check term 143
    if [[ -z $BAD && -z $L ]]; then kt_test_pass ok; else kt_test_fail "$BAD log=[${L//$NL/|}]"; fi

    fvp_case hup "$BODY"
    fvp_run hup ready sleep:0.5 sig:HUP
    kt_test_start "${TITLES[2]}"
    check hup 129
    if [[ -z $BAD && -z $L ]]; then kt_test_pass ok; else kt_test_fail "$BAD log=[${L//$NL/|}]"; fi

    fvp_case kint "$BODY"
    fvp_run kint ready sleep:0.5 sig:INT
    kt_test_start "${TITLES[3]}"
    check kint 130
    if [[ -z $BAD && $L == callerINT ]]; then kt_test_pass ok; else kt_test_fail "$BAD log=[${L//$NL/|}]"; fi
}

if fvp_detect; then run_pty {FVW_ERRFD}>&-
else
    for t in "${TITLES[@]}"; do kt_test_start "$t"; kt_test_pass "SKIP: $FVP_WHY"; done
fi

kt_test_log "006_Pty.sh completed"
