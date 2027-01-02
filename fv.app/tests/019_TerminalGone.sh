#!/usr/bin/env bash
# 019_TerminalGone.sh - Windows ends the terminal (mintty by the Task Manager,
# taskkill, a crash) while a child program of fv.app.dosShell has it: no
# SIGHUP from the runtime, a blocked read never returns. fv.video's watcher
# (_hwon, _hwatch, _hangup) sends what the runtime should have sent.
#   * without a terminal (Cygwin family; a `sleep` stands in for the holder):
#     the watcher runs while the child does and is gone after; the child does
#     not have its pipe; the holder gone but the terminal alive: nobody gets a
#     signal; no holder known: no watcher;
#   * on a pty (script(1) ended by taskkill; SKIP where there is none:
#     Git-bash): a child that reads the terminal, an interactive shell with a
#     job in the foreground: all end, the program too (a job in the background
#     is the shell's affair: bash 5.2 leaves it at any SIGHUP on a terminal,
#     5.3 ends it); a native Windows program is left to run, the program ends.

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fva_testlib.sh"
fva_init "$(basename "$0" .sh)" "$@"
source "$FVA_TESTS_DIR/../../fv.video/tests/fvv_pty.sh"
FVP_ROOT=$FVW_TMP/pty
mkdir -p "$FVP_ROOT"

kt_test_section "019: the terminal ended by Windows while a child program has it"

WIN=0
if [[ $OSTYPE == msys* || $OSTYPE == cygwin* ]]; then WIN=1; fi
LOAD='if [[ -n ${FVA_UNIT_FILE-} ]]; then source "$FVA_UNIT_FILE" || exit 93; else kk.uses fv.app || exit 92; fi'
ok() { kt_test_start "$1"; if [[ $2 == "$3" ]]; then kt_test_pass "ok"; else kt_test_fail "got [$2] want [$3]"; fi; }

# ---- without a terminal ----
T1="the watcher: one process while it is on, gone and its pipe closed after"
T2="the holder gone, the terminal takes a write: no signal to the program or its child, one NUL, the watcher ends"
T3="the holder gone, the terminal dead: SIGHUP to the program, to its child and to its child's child"
T4="no holder known: no watcher"
if (( WIN )); then
    cd "$FVW_TMP" || exit 1
    FV_TTY=$FVW_TMP/tty __FV_VI_POLL=0.1
    : > tty
    sleep 60 & h=$!
    __FV_VI_TPID=$h
    fv.video._hwon
    w=$__FV_VI_HPID f=$__FV_VI_HFD r=''
    kproc.alive "$w" && r+="on "
    [[ -e /dev/fd/$f ]] && r+="pipe "
    fv.video._hwoff
    kproc.alive "$w" || r+="off "
    [[ -e /dev/fd/$f ]] || r+="closed "
    ok "$T1" "$r[$__FV_VI_HPID$__FV_VI_HFD]" "on pipe off closed []"

    # the program: a bash of its own (in the holder's place: its own sleep)
    prog='trap "echo HUP >> hup" HUP
sleep 60 & h=$!; __FV_VI_TPID=$h __FV_VI_POLL=0.1 FV_TTY=$PWD/tty
fv.video._hwon; w=$__FV_VI_HPID
bash -c "trap \"echo child >> hup; exit\" HUP; bash -c \"trap \\\"echo grand >> hup; exit\\\" HUP; : > up; for i in {1..200}; do sleep 0.05; done\" & for i in {1..200}; do sleep 0.05; done; wait" & c=$!
for (( i = 0; i < 200; i++ )); do [[ -e up ]] && break; sleep 0.05; done
kill -KILL "$h"; wait "$h" 2>/dev/null
'
    printf '%s\n' "cd '$FVW_TMP'; source '$FVP_KBOOL'; $LOAD; $prog"'
for (( i = 0; i < 60; i++ )); do kproc.alive "$w" || break; sleep 0.05; done
kproc.alive "$w" && echo "watcher on"; kproc.alive "$c" && echo "child on"
kill "$c"; fv.video._hwoff; od -An -tx1 tty' > p2.sh
    : > tty; rm -f hup up
    r=$("$KT_TIMEOUT" -k 2 40 "$BASH" p2.sh 2>/dev/null)
    ok "$T2" "$r hup=$([[ -e hup ]] && cat hup)" "child on"$'\n'" 00 hup="
    printf '%s\n' "cd '$FVW_TMP'; source '$FVP_KBOOL'; $LOAD; $prog"'
for (( i = 0; i < 100; i++ )); do [[ -e hup && $(sort hup | tr "\n" " ") == "HUP child grand " ]] && break; sleep 0.05; done
sort hup | tr "\n" " "; fv.video._hwoff' > p3.sh
    rm -f hup up tty
    r=$("$KT_TIMEOUT" -k 2 40 "$BASH" p3.sh 2>/dev/null)
    ok "$T3" "$r" "HUP child grand "
    kill "$h" 2>/dev/null; wait "$h" 2>/dev/null
    __FV_VI_TPID=''
    fv.video._hwon
    ok "$T4" "[$__FV_VI_HPID$__FV_VI_HFD]" "[]"
    fv.video._hwoff
    unset FV_TTY __FV_VI_POLL
    cd "$FVA_TESTS_DIR" || exit 1
else
    for t in "$T1" "$T2" "$T3" "$T4"; do kt_test_start "$t"; kt_test_pass "SKIP: not a runtime on Windows"; done
fi

# ---- on a pty ----
P1="a child that reads the terminal: it and the program end, within 5 s"
P2="an interactive shell with a job in the foreground (a group of its own): both end, the program too"
P3="a native Windows program: left to run; the program ends"
P4="the child does not have the watcher's pipe"
# tcase NAME CMD WANT TITLE — CMD run by dosShell writes its pids to rpid.N;
# WANT: what is still running of them 3 s after the program has ended
tcase() {
    local l k s=''
    fvp_case "$1" "$LOAD"'
sid=$(</proc/$BASHPID/sid); printf "%s" "$(</proc/$sid/ppid)" > "$D/holder"
fv.video.initVideo || exit 91
fv.app.dosShell "$(<"$D/cmd")"
while fv.drivers.getEvent; do :; done
note "loop ended"'
    printf '%s' "$2" > "$FVP_ROOT/$1/cmd"
    fvp_run "$1" ready sleep:1 call:fvp_termkill call:left
    fvp_file "$1" k9; k=$REPLY
    fvp_file "$1" left; l=$REPLY
    kt_test_start "$4"
    if [[ -n $k && $k != *[!0-9]* && $l == "$3" ]] && (( k <= 5000 )); then kt_test_pass "$k ms"
    else fvp_file "$1" log; s=$REPLY; kt_test_fail "the program: [$k] ms, its children left: [$l] want [$3], log [$s]"; fi
}
left() {
    local f p r=''
    sleep 3
    for f in "$1"/rpid.*; do p=$(<"$f"); if kproc.alive "$p"; then r+="${f##*.} "; fi; done
    printf '%s' "$r" > "$1/left"
}
if (( WIN )) && fvp_detect; then
    tcase read 'printf %s "$BASHPID" > rpid.1; ls -l /proc/self/fd > fds; : > ready; read -r x < /dev/tty' '' "$P1"
    fvp_file read fds; n=$(grep -c 'pipe:' <<< "$REPLY")
    ok "$P4" "$n" "0"
    tcase shell 'exec bash --norc -ic '\''set -m; printf %s "$$" > rpid.1; bash -c "printf %s \"\$\$\" > rpid.2; : > ready; read -r x < /dev/tty"'\' '' "$P2"
    tcase native "printf %s \"\$BASHPID\" > rpid.1; : > ready; exec '$(cygpath -u "$SYSTEMROOT")/System32/ping.exe' -n 20 127.0.0.1 > /dev/null" '1 ' "$P3"
else
    if (( ! WIN )); then FVP_WHY="not a runtime on Windows"; fi
    for t in "$P1" "$P4" "$P2" "$P3"; do kt_test_start "$t"; kt_test_pass "SKIP: $FVP_WHY"; done
fi

kt_test_log "019_TerminalGone.sh completed"
