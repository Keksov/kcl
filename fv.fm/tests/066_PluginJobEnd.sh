#!/usr/bin/env bash
# 066_PluginJobEnd.sh - the ends of a plugin's job (stage P3): the end of input
# cancels it (kfm's own jobs run on), an error of bash's own while its box is up
# or after it, TERM and HUP on a terminal. The keys and boxes: 065_PluginJob.sh.

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fm_testlib.sh"
fm_init "$(basename "$0" .sh)" "$@"
source "$FM_TESTS_DIR/fm_steplib.sh"
source "$FM_TESTS_DIR/fm_pluglib.sh"
source "$FM_TESTS_DIR/fm_tstlib.sh"
source "$FM_TESTS_DIR/fm_joblib.sh"

MSG0=1
W='wait w'
# (`run EOFNOW=1; return 1`: the input ends at this read)
EOFNOW=''
eval "t_e_$(declare -f fv.drivers.getEvent)"
fv.drivers.getEvent() {
    if [[ -n $EOFNOW ]] && (( ! ${#__FV_DR_PEND[@]} )); then return 1; fi
    t_e_fv.drivers.getEvent "$@"
}
END='run EOFNOW=1; return 1'
# eok TITLE CHECK — a run that the end of input has ended: rc 255
eok() {
    kt_test_start "$1"
    if eval "$2" && [[ $FM_RC == 255 && -z $FM_ERR$OUT && -z $BAD ]]; then kt_test_pass ok
    else kt_test_fail "$2 rc [$FM_RC] err [$FM_ERR] out [$OUT] bad [$BAD] asked [$Q] calls [$CALLS]"; fi
}

kt_test_section "066: the end of input"
for how in box quiet; do
    fresh
    __FV_FM_PLL=1
    if [[ $how == quiet ]]; then __FV_FM_PLL=60000000; fi
    jrun 'run T_READ_DO=$JOB; T_CLOSE_DO="jb end"; T_WAIT=@$FLAG' 'run po 0 tst x' "$END"
    rd JB_ "$TMP/jb.end"
    eok "the input ends ($how): the job cancelled, nothing said, no listing taken, Close once" \
        '[[ -z $Q && $CALLS == "Open1 x|Read1 x|Close1|" && $RCS == 2 && $JB_ == $CLEAN ]]'
done
__FV_FM_PLL=1
# (kfm's own job runs on without keys)
fresh
jrun 'run fv.fm.jobNew X; tjob.add -- "$T_TOOL" 1 0; r=0; fv.fm.jobRun || r=$?; printf "%s %s" "$r" "${TJOB_STATUS[0]}" > "$TMP/own"; fv.fm.jobEnd' "$END"
rd got "$TMP/own"
eok "kfm's own job: the end of input lets it run on" '[[ $got == "0 0" && -z $Q ]]'
EOFNOW=''

kt_test_section "066: an error of bash's own (kfm in the main shell)"
# mainrun STEP... — kfm in this shell (in a subshell bash's own error ends it,
# whatever holds it): MRC, CALLS, Q
mainrun() {
    rm -f -- "$TLOG" "$TMP/rc" "$TMP"/s.* "$TMP"/t.* "$TMP"/d.* "$TMP/asked" "$TMP/flag" "$T_PIDS" "$TMP"/jb.* "$TMP/boxes"
    T_WAIT=0 T_STATUS=0 T_MSG='' T_JTITLE='Tst list' T_OPEN_DO='' T_READ_DO='' EOFNOW=''
    STEPS=("$@" 'st end') SI=0 TQ=''
    fm_keys "$TMP/k.keys" f10
    MRC=0
    ASKED=$TMP/asked KFM_SETTINGS=$S fv.fm.main --fv-headless --fv-keys "$TMP/k.keys" --fv-size 80x24 "$L" "$R" \
        > "$TMP/main.out" 2> "$TMP/main.err" || MRC=$?
    CALLS='' Q=''
    rd CALLS "$TLOG"
    rd Q "$TMP/asked"
    rd ERRS "$TMP/main.err"
}
# (members without an eval around their text: fm_tstplug.sh's TTstRaw, whose
# Read calls T_RAWFN; bash's own error then goes as far as fv.fm._plDo)
tst_bad() { local v=08 x; x=$(( v + 1 )); }
boxbad() {
    $this.Job bad
    tjob.add -l tst_bad -- sh -c 'echo $$ >> "$T_PIDS"; echo zq; exec sleep 20'
    tjob.run
    tjob.end
}
afterbad() { tst_job || :; local v=08 x; x=$(( v + 1 )); }
RAW='run fv.fm._plLoad tst; __FV_FM_PLU[raw]=$TU __FV_FM_PLC[raw]=TTstRaw; T_RAW=fn T_RAWFN='
__FV_FM_PLL=1
fresh
mainrun 'run all a' "${RAW}boxbad" 'run po 0 raw x' "$W" 'run printf "[%s]" "$__FV_VW_TOPVIEW" > "$TMP/top"; jb e' \
    'run all b' 'key kbDown' 'run dump k'
rd top "$TMP/top"
rd JB_ "$TMP/jb.e"
loadd k
kt_test_start 'in a function of the job while the box is up: the panel as it was, a reason, no box, no top view left, keys to the panel'
if [[ $MRC == 0 && -z $ERRS && $Q == "msg Cannot read raw:x: an error in the plugin|" && $CALLS == Close+([0123456789])"|" && $top == '[]' && $JB_ == "$CLEAN" && ${A0[I_FOC]} == 1 ]] && same_all a b; then kt_test_pass ok
else kt_test_fail "rc [$MRC] err [$ERRS] asked [$Q] calls [$CALLS] top [$top] jb [$JB_] foc [${A0[I_FOC]}]"; fi
# (and a box of kfm's after it works as ever)
MSG0=''
mainrun "${RAW}boxbad" 'run po 0 raw x' "$W" "$ENTER" 'run dump k' 'key kbDown' 'run fv.fm._msg again' "$ENTER" 'run dump m'
MSG0=1
loadd k
loadd m
kt_test_start 'a box of kfm after it: Enter closes it, the keys come back'
if [[ $MRC == 0 && -z $ERRS && ${A0[I_FOC]} == 1 ]]; then kt_test_pass ok
else kt_test_fail "rc [$MRC] err [$ERRS] foc [${A0[I_FOC]-}]"; fi
fresh
mainrun 'run all a' "${RAW}afterbad" 'run po 0 raw x' "$W" 'run jb e; all b' 'key kbDown' 'run dump k'
rd JB_ "$TMP/jb.e"
loadd k
kt_test_start 'in the member after the job: job ended, box away, a reason, the panel as it was'
if [[ $MRC == 0 && -z $ERRS && $Q == "msg Cannot read raw:x: an error in the plugin|" && $CALLS == Close+([0123456789])"|" && $JB_ == "$CLEAN" && ${A0[I_FOC]} == 1 ]] && same_all a b; then kt_test_pass ok
else kt_test_fail "rc [$MRC] err [$ERRS] asked [$Q] calls [$CALLS] jb [$JB_]"; fi

# (an error that the member's own eval holds: the call ends with rc 0, and the
# box it went through is not left as the top view)
held() {
    $this.Job bad
    tjob.add -l tst_bad -- sh -c 'echo $$ >> "$T_PIDS"; echo zq; exec sleep 20'
    eval 'tjob.run' || :
    tjob.end
}
fresh
mainrun "${RAW}held" 'run po 0 raw x' "$W" 'run printf "[%s]" "$__FV_VW_TOPVIEW" > "$TMP/top"; jb e'
rd top "$TMP/top"
rd JB_ "$TMP/jb.e"
kt_test_start "an error held by the member's own eval: no top view left"
if [[ $MRC == 0 && -z $ERRS$Q && $top == '[]' && $JB_ == "$CLEAN" ]]; then kt_test_pass ok
else kt_test_fail "rc [$MRC] err [$ERRS] asked [$Q] top [$top] jb [$JB_]"; fi

kt_test_section "066: TERM and HUP on a terminal"
source "$FM_TESTS_DIR/../../fv.video/tests/fvv_pty.sh"
FVP_ROOT=$FVW_TMP/pty
mkdir -p "$FVP_ROOT"
export TU T_OPEN_DO='' T_WAIT='' T_JTITLE='Tst list'
# (the child: the registry, a plugin whose Open waits for ever in its job; the
# place typed on the command line)
BODY='mkdir -p "$D/fix"
export T_PIDS="$D/pids" TLOG="$D/calls" T_WAIT="@$D/never" T_OPEN_DO="tst_job || :"
kk.uses fv.fm || exit 91
__FV_FM_PLU[tst]=$TU __FV_FM_PLC[tst]=TTstPlugin
eval "fm_ge_$(declare -f fv.drivers.getEvent)"
fv.drivers.getEvent() {
    if [[ ! -e $D/ready ]]; then : > "$D/ready"; fi
    # (a read with the box of a job on the desktop)
    if [[ -n ${__FV_FM_JB[dlg]-} ]]; then : > "$D/boxup"; fi
    fm_ge_fv.drivers.getEvent "$@"
}
fv.fm.main "$D/fix"
exit $?'
# pty_case NAME SIG RC TITLE
pty_case() {
    local name=$1 sig=$2 want=$3 p a=0 o=0 bad='' i calls=''
    rm -f -- "$JTMP"/.kfm-job-*
    fvp_case "$name" "$BODY"
    fvp_run "$name" ready sleep:0.5 'type:cd tst:x\r' wait:pids wait:boxup sleep:0.5 "sig:$sig"
    fvp_file "$name" rc
    [[ $REPLY == "$want" ]] || bad+=" rc=$REPLY"
    fvp_restored "$name" || bad+=" $REPLY"
    p=''
    if [[ -f $FVP_ROOT/$name/pids ]]; then read -r p < "$FVP_ROOT/$name/pids" || :; fi
    # (the watchdog ends the tool and removes the folder once kfm is gone)
    for (( i = 0; i < 200; i++ )); do
        a=0 o=0
        if [[ -n $p ]] && kill -0 "$p" 2>/dev/null; then a=1; fi
        for o in "$JTMP"/.kfm-job-*; do if [[ -e $o ]]; then a=$(( a + 1 )); fi; done
        if (( ! a )); then break; fi
        sleep 0.05
    done
    (( ! a )) || bad+=" left=$a"
    [[ -n $p ]] || bad+=' no-tool'
    [[ -e $FVP_ROOT/$name/boxup ]] || bad+=' no-box'
    fvp_file "$name" calls
    calls=$REPLY
    [[ $calls == "Open1 x|" ]] || bad+=" calls=$calls"
    kt_test_start "$4"
    if [[ -z $bad ]]; then kt_test_pass ok; else kt_test_fail "$bad"; fi
}
TITLES=("SIGTERM while the box is up: 143, restored; the tool ended, no folder, no Close"
    "SIGHUP: 129, the same")
export T_TOOL
if fvp_detect; then
    pty_case term TERM 143 "${TITLES[0]}" {FVW_ERRFD}>&-
    pty_case hup HUP 129 "${TITLES[1]}" {FVW_ERRFD}>&-
else
    for t in "${TITLES[@]}"; do kt_test_start "$t"; kt_test_pass "SKIP: $FVP_WHY"; done
fi

kt_test_log "066_PluginJobEnd.sh completed"
