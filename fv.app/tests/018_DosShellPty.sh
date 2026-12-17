#!/usr/bin/env bash
# 018_DosShellPty.sh - kfm stage 10 (fm PLAN §7.2, §10) on a real terminal: a
# pty under script(1) (fv.video's tests/fvv_pty.sh: util-linux, or BSD on
# macOS / FreeBSD, where stty is compared without pendin; SKIP with reason
# ENV where the runtime has none: Git-bash). 017_DosShell holds every
# assertion that needs no terminal. One application runs on the pty; its
# HandleEvent turns the keys e / a / c / s / r / o into the shell-outs and
# the main-screen view, each noting what it saw:
#   * e: a child that leaves the tty changed (stty -echo): nothing of it is
#     kept (the first stty save stays: the next child and the end see the
#     cooked mode of before);
#   * a: dosShell -C DIR CMD — the child in DIR, its status (7), RESULT kept,
#     the stty it reads on /dev/tty == the cooked mode before the first
#     initVideo; raw mode after the re-init == raw mode after the first init;
#     its stderr (a file here) is the terminal (a line it writes is in the
#     typescript, not in the file);
#   * c: Ctrl+C (0x03 typed into the pty) while the foreground child runs:
#     the child ends with 130, the application lives on, the caller's INT
#     handler (set before TApplication.new) does not run;
#   * s: no CMD: $SHELL (a script that writes its folder) after "Type EXIT to
#     return..." on the terminal (this shell's stderr is a file); status 5;
#   * r: a child that resizes the pty (120 x 40): the application comes back
#     resized (the desktop 120 x 39);
#   * o: showMainScreen, `x` typed: the key taken (the application never sees
#     it); ESC[?1049l then ESC[?1049h in the typescript;
#   * Alt+X, Done: the terminal restored (stty before == after), the caller's
#     INT / QUIT traps as before, the alternate-screen switches counted (7 on,
#     7 off: the init, five returns + the view / five leaves + the view, Done)
#     and the mouse turned on 7 times (the init, five re-inits, the view).
# The Ctrl+C-as-a-key case (FV_VIDEO_CTRLC=key): a SIGINT right after
# doneVideo and right before the re-init (wrappers) is ignored (the
# application lives, the caller's handler does not run); the child sees intr
# ^C, the re-init undefines it again (raw mode == the first), a typed 0x03
# then arrives as kbCtrlC; the caller's INT trap as before at the end.
# The re-init fails (initVideo refused after the first call): dosShell rc 1
# and one Error line, the end-of-input latch ends Run, the terminal restored.
# The caller's TUI on the main screen (initVideo noalt), its events turned off,
# stays there (and the events off) across a shell-out, and showMainScreen
# refuses (rc 1).

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fva_testlib.sh"
fva_init "$(basename "$0" .sh)" "$@"
source "$FVA_TESTS_DIR/../../fv.video/tests/fvv_pty.sh"
FVP_ROOT=$FVW_TMP/pty
mkdir -p "$FVP_ROOT"

kt_test_section "018: DosShell and the main-screen view on a pty (script(1))"

TITLES=("e + a: the child in DIR, status 7, RESULT kept; stty during the child == before the first initVideo (also after a child that left -echo); raw after the re-init == raw after the first init; the child's stderr is the terminal"
    "c: Ctrl+C typed while the foreground child runs: the child 130, the application lives on, the caller's INT handler not run"
    "s: no CMD: \$SHELL in its folder after 'Type EXIT to return...' on the terminal, status 5"
    "r: the pty resized by the child (120 x 40): the application comes back resized"
    "o: the main-screen view: ESC[?1049l, the key x taken, ESC[?1049h"
    "the run: status 0, the alternate screen switched 7 times each way, the mouse turned on 7 times (the init, five re-inits, the view), the caller's INT / QUIT traps as before"
    "the run: the terminal restored"
    "Ctrl+C a key: a SIGINT just before and just after the child (around doneVideo / initVideo) ignored, the caller's handler not run; the child's intr ^C, undefined again after; a typed 0x03 then is kbCtrlC; the caller's INT trap as before"
    "the Ctrl+C-key run: the terminal restored"
    "the re-init fails: dosShell rc 1 with one Error line, the end-of-input latch ends Run, status 0"
    "the failed re-init: the terminal restored"
    "a TUI the caller turned on with noalt, its events turned off: dosShell comes back on the main screen (no ESC[?1049 ever) with the events still off (the mouse on once: the init), showMainScreen rc 1"
    "the noalt run: the terminal restored")

skip_all() {
    local t
    for t in "${TITLES[@]}"; do kt_test_start "$t"; kt_test_pass "SKIP: $FVP_WHY"; done
}

# (a mutant copy of the unit reaches the pty child too: FVA_UNIT_FILE)
LOAD='if [[ -n ${FVA_UNIT_FILE-} ]]; then source "$FVA_UNIT_FILE" || exit 93; else kk.uses fv.app || exit 92; fi'
# count TS SEQ — REPLY = how often SEQ is in TS
count() { local LC_ALL=C t=${1//"$2"/}; REPLY=$(( (${#1} - ${#t}) / ${#2} )); }

if ! fvp_detect bsd; then
    skip_all
else
    fvp_case run "$LOAD"'
trap "note callerINT" INT
trap "note callerQUIT" QUIT
t0=$(trap -p INT QUIT)
mkdir -p "$D/sub dir"
printf "#!%s\nprintf %%s \"\$PWD\" > \"%s/sh.txt\"\nexit 5\n" "$BASH" "$D" > "$D/fakesh"
chmod +x "$D/fakesh"
printf -v Q %q "$D"
class TSApp : TApplication
    public
        override proc HandleEvent
end
TSApp.HandleEvent() {
    inherited HandleEvent "$@"
    [ "$FV_EV_WHAT" = evKeyDown ] || return 0
    local k=$FV_EV_CHAR rc res
    case $k in
        e) fv.app.dosShell "stty -echo < /dev/tty"; note "e rc=$? shell=$FV_APP_SHELL_RC" ;;
        a) RESULT=keep
           fv.app.dosShell -C "$D/sub dir" "pwd > $Q/pwd.txt; stty -g < /dev/tty > $Q/g.child; echo ERRLINE >&2; exit 7"; rc=$? res=$RESULT
           stty -g <&"$FV_TTY_FD" > "$D/raw.a"
           note "a rc=$rc shell=$FV_APP_SHELL_RC res=$res" ;;
        c) fv.app.dosShell ": > $Q/c.ready; exec sleep 5"; note "c rc=$? shell=$FV_APP_SHELL_RC" ;;
        s) SHELL=$D/fakesh fv.app.dosShell; note "s rc=$? shell=$FV_APP_SHELL_RC" ;;
        r) fv.app.dosShell "stty rows 40 cols 120 < /dev/tty"; rc=$?; fv.views.getBounds "$FV_DESKTOP"; note "r rc=$rc desk $RESULT" ;;
        o) fv.app.showMainScreen; note "o rc=$?" ;;
        x) note "x seen" ;;
        *) return 0 ;;
    esac
    : > "$D/$k.done"
    fv.views.clearEvent "$this"
}
build TSApp
TSApp.new app || exit 91
stty -g <&"$FV_TTY_FD" > "$D/raw.1"
: > "$D/ready"
app.Run
app.delete
[[ $(trap -p INT QUIT) == "$t0" ]] && t=same || t=DIFF
note "end traps=$t"
exit 0'
    fvp_run run ready sleep:0.5 type:e wait:e.done type:a wait:a.done type:c wait:c.ready sleep:0.5 'type:\003' wait:c.done \
        type:s wait:s.done type:r wait:r.done type:o sleep:0.5 type:x wait:o.done 'type:\033x'
    fvp_file run rc; rc=$REPLY
    fvp_file run log; log=$REPLY
    fvp_file run child.err; err=$REPLY
    fvp_file run before; before=$REPLY
    fvp_file run g.child; gchild=$REPLY
    fvp_file run raw.1; raw1=$REPLY
    fvp_file run raw.a; rawa=$REPLY
    fvp_file run pwd.txt; pwd=$REPLY
    fvp_file run sh.txt; sh=$REPLY
    fvp_ts run; ts=$REPLY
    want_dir=$(cd "$FVP_ROOT/run/sub dir" && pwd)
    want_d=$(cd "$FVP_ROOT/run" && pwd)
    # line WORD — REPLY = the first log line that starts with WORD
    line() { local l; REPLY=''; while IFS= read -r l; do if [[ $l == "$1"* ]]; then REPLY=$l; return 0; fi; done <<< "$log"; }

    kt_test_start "${TITLES[0]}"
    line e; e=$REPLY
    line a
    if [[ $e == 'e rc=0 shell=0' && $REPLY == 'a rc=0 shell=7 res=keep' && $pwd == "$want_dir" && -n $gchild && -n $raw1 && $ts == *ERRLINE* && $err != *ERRLINE* ]] \
        && fvp_sttyeq "$gchild" "$before" && fvp_sttyeq "$rawa" "$raw1"; then kt_test_pass "ok"
    else kt_test_fail "[$e] [$REPLY] pwd=[$pwd] want [$want_dir] stty child [$gchild] before [$before] raw [$raw1] -> [$rawa] ERRLINE in the typescript: $([[ $ts == *ERRLINE* ]] && echo yes || echo no), stderr=[$err]"; fi
    kt_test_start "${TITLES[1]}"
    line c
    if [[ $REPLY == 'c rc=0 shell=130' && $log != *callerINT* ]]; then kt_test_pass "ok"; else kt_test_fail "[$REPLY] log=[${log//$'\n'/|}]"; fi
    kt_test_start "${TITLES[2]}"
    line s
    if [[ $REPLY == 's rc=0 shell=5' && $sh == "$want_d" && $ts == *'Type EXIT to return...'* && $err != *'Type EXIT'* ]]; then kt_test_pass "ok"
    else kt_test_fail "[$REPLY] sh=[$sh] want [$want_d] stderr=[$err]"; fi
    kt_test_start "${TITLES[3]}"
    line r
    if [[ $REPLY == 'r rc=0 desk 0 0 120 39' ]]; then kt_test_pass "ok"; else kt_test_fail "[$REPLY]"; fi
    kt_test_start "${TITLES[4]}"
    line o
    if [[ $REPLY == 'o rc=0' && $log != *'x seen'* && $ts == *$'\e[?1049l'*$'\e[?1049h'* ]]; then kt_test_pass "ok"; else kt_test_fail "[$REPLY] log=[${log//$'\n'/|}]"; fi
    kt_test_start "${TITLES[5]}"
    count "$ts" $'\e[?1049h'; n=$REPLY
    count "$ts" $'\e[?1049l'; n+=" $REPLY"
    count "$ts" $'\e[?1000h'; n+=" $REPLY"
    line end
    if [[ $rc == 0 && $n == '7 7 7' && $REPLY == 'end traps=same' ]]; then kt_test_pass "ok"; else kt_test_fail "rc=$rc ?1049h/l, mouse on=[$n] [$REPLY]"; fi
    kt_test_start "${TITLES[6]}"
    if fvp_restored run; then kt_test_pass "ok"; else kt_test_fail "$REPLY"; fi

    fvp_case key "$LOAD"'
FV_VIDEO_CTRLC=key
trap "note callerINT" INT
t0=$(trap -p INT)
printf -v Q %q "$D"
K=0
eval "origi_$(declare -f fv.video.initVideo)"
eval "origd_$(declare -f fv.video.doneVideo)"
fv.video.initVideo() { if (( K )); then kill -INT "$BASHPID"; note "sigint before the re-init"; fi; origi_fv.video.initVideo "$@"; }
fv.video.doneVideo() { origd_fv.video.doneVideo "$@"; local r=$?; if (( K )); then kill -INT "$BASHPID"; note "sigint after doneVideo"; fi; return "$r"; }
# (each stty fv.video runs meanwhile but `stty size`, after its INT trap is back,
# gets a SIGINT first, as from a Ctrl+C typed then: a subshell that signals
# itself, then execs stty — it dies when INT is not ignored here)
stty() { if (( K )) && [[ ${1-} != size ]]; then ( kill -INT "$BASHPID"; exec stty "$@" ); return; fi; command stty "$@"; }
class TKApp : TApplication
    public
        override proc HandleEvent
end
TKApp.HandleEvent() {
    inherited HandleEvent "$@"
    [ "$FV_EV_WHAT" = evKeyDown ] || return 0
    if [ "$FV_EV_CHAR" = k ]; then
        K=1
        fv.app.dosShell "stty -a < /dev/tty > $Q/a.child"; rc=$?
        note "k rc=$rc shell=$FV_APP_SHELL_RC int=$(trap -p INT)"
        K=0
        stty -a <&"$FV_TTY_FD" > "$D/a.raw2"
        stty -g <&"$FV_TTY_FD" > "$D/raw.2"
        : > "$D/k.done"
    elif [ "$FV_EV_KEY" = kbCtrlC ]; then
        note "kbCtrlC"
        : > "$D/ctrlc.done"
    else
        return 0
    fi
    fv.views.clearEvent "$this"
}
build TKApp
TKApp.new app || exit 91
stty -g <&"$FV_TTY_FD" > "$D/raw.1"
: > "$D/ready"
app.Run
app.delete
[[ $(trap -p INT) == "$t0" ]] && t=same || t=DIFF
note "end traps=$t"
exit 0'
    fvp_run key ready sleep:0.5 type:k wait:k.done sleep:0.3 'type:\003' wait:ctrlc.done 'type:\033x'
    fvp_file key rc; rc=$REPLY
    fvp_file key log; log=$REPLY
    fvp_file key a.child; achild=$REPLY
    fvp_file key a.raw2; araw=$REPLY
    fvp_file key raw.1; raw1=$REPLY
    fvp_file key raw.2; raw2=$REPLY
    want=$'sigint after doneVideo\nsigint before the re-init\nk rc=0 shell=0 int=trap -- \'fv.video._onsig INT 2\' SIGINT\nkbCtrlC\nend traps=same'
    kt_test_start "${TITLES[7]}"
    if [[ $rc == 0 && $log == "$want" && $achild == *'intr = ^C'* && $araw == *'intr = <undef>'* && -n $raw1 ]] && fvp_sttyeq "$raw2" "$raw1"; then kt_test_pass "ok"
    else kt_test_fail "rc=$rc log=[${log//$'\n'/|}] child intr ^C: $([[ $achild == *'intr = ^C'* ]] && echo yes || echo no), after <undef>: $([[ $araw == *'intr = <undef>'* ]] && echo yes || echo no), raw [$raw1] -> [$raw2]"; fi
    kt_test_start "${TITLES[8]}"
    if fvp_restored key; then kt_test_pass "ok"; else kt_test_fail "$REPLY"; fi

    fvp_case fail "$LOAD"'
trap "note callerINT" INT
t0=$(trap -p INT)
eval "orig_$(declare -f fv.video.initVideo)"
N=0
fv.video.initVideo() { N=$(( N + 1 )); if (( N > 1 )); then return 1; fi; orig_fv.video.initVideo "$@"; }
class TFApp : TApplication
    public
        override proc HandleEvent
end
TFApp.HandleEvent() {
    inherited HandleEvent "$@"
    if [ "$FV_EV_WHAT" = evKeyDown ] && [ "$FV_EV_CHAR" = a ]; then
        fv.app.dosShell "exit 0"; note "a rc=$? eof=$__FV_VW_EOF video=$FV_VIDEO_ON"
        [[ $(trap -p INT) == "$t0" ]] && note "int same" || note "int DIFF"
        fv.views.clearEvent "$this"
    fi
}
build TFApp
TFApp.new app || exit 91
: > "$D/ready"
app.Run
note "run ended"
app.delete
exit 0'
    fvp_run fail ready sleep:0.5 type:a
    fvp_file fail rc; rc=$REPLY
    fvp_file fail log; log=$REPLY
    fvp_file fail child.err; err=$REPLY
    kt_test_start "${TITLES[9]}"
    if [[ $rc == 0 && $log == $'a rc=1 eof=1 video=0\nint same\nrun ended' && $err == 'Error: fv.app: dosShell: the terminal could not be turned back on'* && $err != *$'\n'* ]]; then kt_test_pass "ok"
    else kt_test_fail "rc=$rc log=[${log//$'\n'/|}] stderr=[$err]"; fi
    kt_test_start "${TITLES[10]}"
    if fvp_restored fail; then kt_test_pass "ok"; else kt_test_fail "$REPLY"; fi

    fvp_case noalt "$LOAD"'
fv.video.initVideo noalt || exit 94
TApplication.new app || exit 91
# (the caller turned the events off: the re-init leaves them off)
fv.drivers.doneEvents; __FV_AP_EVENTS=0
fv.app.dosShell "exit 4"; note "d rc=$? shell=$FV_APP_SHELL_RC video=$FV_VIDEO_ON"
fv.app.showMainScreen; note "o rc=$?"
app.delete
fv.video.doneVideo
exit 0'
    fvp_run noalt
    fvp_file noalt rc; rc=$REPLY
    fvp_file noalt log; log=$REPLY
    fvp_ts noalt; ts=$REPLY
    count "$ts" $'\e[?1000h'; n=$REPLY
    kt_test_start "${TITLES[11]}"
    if [[ $rc == 0 && $log == $'d rc=0 shell=4 video=1\no rc=1' && $ts != *$'\e[?1049'* && $n == 1 ]]; then kt_test_pass "ok"
    else kt_test_fail "rc=$rc log=[${log//$'\n'/|}] mouse on $n, ?1049 in the typescript: $([[ $ts == *$'\e[?1049'* ]] && echo yes || echo no)"; fi
    kt_test_start "${TITLES[12]}"
    if fvp_restored noalt 0; then kt_test_pass "ok"; else kt_test_fail "$REPLY"; fi
fi

kt_test_log "018_DosShellPty.sh completed"
