#!/usr/bin/env bash
# 029_CtrlcKey.sh - FV_VIDEO_CTRLC=key (opt-in, fv.fm's FM-D14: Ctrl+C a key
# as in Midnight Commander): initVideo undefines intr in its raw-mode stty
# itself and sets __FV_KB_ISIG=0, so a typed 0x03 arrives as kbCtrlC (no
# SIGINT from the tty, ISIG on or not) and so does the kitty report
# CSI 99;5u; a SIGINT from outside still restores (130, the caller's handler
# once); the restore puts intr back (stty -g equal), the caller's INT trap is
# its own again, and a later initVideo without the option keeps intr.
#   * headless: the value check (intr / empty / key: no debug line; any other
#     value: one, and acts as intr) before the terminal is opened;
#   * on a real pty under util-linux script(1) (SKIP with reason ENV
#     elsewhere).

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fvv_testlib.sh"
fvv_init "$(basename "$0" .sh)" "$@"

kt_test_section "029: FV_VIDEO_CTRLC=key: Ctrl+C a key, kill -INT still restores"

# --- headless ------------------------------------------------------------------------
kt_test_start "FV_VIDEO_CTRLC: intr / empty / key say nothing; a bad value says so in one debug line (and initVideo goes on: no terminal here, rc 1)"
r=''
for v in intr '' key KEY; do
    err="$(VERBOSE_KKLASS=debug; FV_VIDEO_CTRLC=$v FV_TTY=$FVV_TMP/none fv.video.initVideo 2>&1)"; rc=$?
    n=0; [[ $err != *FV_VIDEO_CTRLC* ]] || n=1
    r+="[$v:$rc:$n]"
done
if [[ $r == '[intr:1:0][:1:0][key:1:0][KEY:1:1]' && $err == *"FV_VIDEO_CTRLC 'KEY' is not intr or key; using intr"* && $err == *'cannot open'* ]]; then kt_test_pass "ok"
else kt_test_fail "got $r err=[$err]"; fi

kt_test_start "the option rides in the raw-mode stty itself (no stty of its own: one fork less, nothing a read in flight undoes)"
n=0 bad=''
while IFS= read -r l; do
    [[ ! $l =~ ^[[:space:]]*# ]] || continue
    case $l in *stty*) [[ $l != *'"${__fvv_cc[@]}"'* ]] || n=$(( n + 1 )) ;; esac
    case $l in *'stty '*'intr'*) bad+="[$l]" ;; esac
done < "$FVV_TESTS_DIR/../fv.video.sh"
if [[ $n == 1 && -z $bad ]]; then kt_test_pass "ok"; else kt_test_fail "raw stty lines with the option: $n; other stty with intr: $bad"; fi

# --- on a pty --------------------------------------------------------------------------
NL=$'\n'
REC='printf "%s" "$__FV_VI_RPID" > "$D/rpid"; printf "%s" "$__FV_VI_WPID" > "$D/rpidw"'
# the child: the caller's INT trap, the TUI with the option, the intr setting
# while on, the keys until a typed q, the restore, then a second TUI without
# the option (its intr setting)
INTR='stty -a <&$FV_TTY_FD 2>/dev/null | tr "\n" " " | grep -o "intr = [^;]*"'
BODY='trap "note callerINT" INT
fv.video.initVideo || exit 91
'"$REC"'
note "on [$('"$INTR"')] isig=$__FV_KB_ISIG"
: > "$D/ready"
k=""
while fv.drivers.getEvent; do
    if [[ $FV_EV_WHAT == evKeyDown ]]; then
        if [[ $FV_EV_CHAR == q ]]; then break; fi
        k+="$FV_EV_KEY,"
    fi
done
note "keys=$k"
fv.video.doneVideo
note "after isig=$__FV_KB_ISIG trap=[$(trap -p INT)]"
FV_VIDEO_CTRLC=
fv.video.initVideo || exit 92
note "again [$('"$INTR"')] isig=$__FV_KB_ISIG"
fv.video.doneVideo
exit 0'

TITLES=("key: 0x03 typed twice arrives as kbCtrlC (intr undefined while on, no SIGINT: the caller's handler never runs), q ends; restored (stty -g equal), the caller's INT trap its own; a later initVideo without the option keeps intr"
    "key: kill -INT from outside: restored, status 130, the caller's handler once"
    "key + the kitty protocol: the report CSI 99;5u is kbCtrlC (__FV_KB_ISIG 0), no SIGINT; restored")

run_pty() {
    local l bad
    ptycheck() {
        bad=''
        fvp_file "$1" rc
        [[ $REPLY == "$2" ]] || bad+=" rc=$REPLY"
        fvp_restored "$1" || bad+=" $REPLY"
        fvp_file "$1" log; l=$REPLY
    }

    fvp_case key "FV_VIDEO_CTRLC=key
$BODY"
    fvp_run key ready sleep:0.3 'type:\003' sleep:0.3 'type:\003' sleep:0.3 'type:q'
    kt_test_start "${TITLES[0]}"
    ptycheck key 0
    if [[ -z $bad && $l == *'on [intr = <undef>] isig=0'* && $l == *'keys=kbCtrlC,kbCtrlC,'* && $NL$l$NL != *"${NL}callerINT$NL"* \
          && $l == *"after isig=0 trap=[trap -- 'note callerINT' SIGINT]"* && $l == *'again [intr = ^C] isig=1'* ]]; then kt_test_pass "ok"
    else kt_test_fail "$bad log=[${l//$'\n'/|}]"; fi

    fvp_case kint "FV_VIDEO_CTRLC=key
$BODY"
    fvp_run kint ready sleep:0.3 sig:INT
    kt_test_start "${TITLES[1]}"
    ptycheck kint 130
    if [[ -z $bad && $l == *'on [intr = <undef>]'* && $NL$l$NL == *"${NL}callerINT$NL"* && ${l#*callerINT} != *callerINT* && $l != *keys=* ]]; then kt_test_pass "ok"
    else kt_test_fail "$bad log=[${l//$'\n'/|}]"; fi

    fvp_case kitty "FV_VIDEO_CTRLC=key FV_KBD_PROTO=kitty
$BODY"
    fvp_run kitty ready sleep:0.3 'type:\e[99;5u' sleep:0.3 'type:q'
    kt_test_start "${TITLES[2]}"
    ptycheck kitty 0
    if [[ -z $bad && $l == *'on [intr = <undef>] isig=0'* && $l == *'keys=kbCtrlC,'* && $NL$l$NL != *"${NL}callerINT$NL"* ]]; then kt_test_pass "ok"
    else kt_test_fail "$bad log=[${l//$'\n'/|}]"; fi
}

if fvp_detect; then run_pty; else fvv_skip "${TITLES[@]}"; fi

kt_test_log "029_CtrlcKey.sh completed"
