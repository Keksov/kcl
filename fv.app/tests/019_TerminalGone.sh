#!/usr/bin/env bash
# 019_TerminalGone.sh - Windows ends the terminal (mintty by the Task Manager,
# taskkill, a crash) while a child program of fv.app.dosShell has it: no
# SIGHUP from the runtime, a blocked read never returns. fv.video's watcher
# (_hwon, _hwatch, _hangup) sends what the runtime should have sent.
#   * without a terminal (Cygwin family; a `sleep` stands in for the holder):
#     the watcher runs while the child does and is gone after, and holds no
#     other pipe of the program; the holder gone but the terminal alive:
#     nobody gets a signal; dead: one SIGHUP each to the program's group, none
#     to another session; no holder known: no watcher;
#   * on a pty (script(1) ended by taskkill; SKIP where there is none:
#     Git-bash): a child that reads the terminal, a chain of three, an
#     interactive shell with a job in the foreground (one in the background is
#     the shell's affair: bash 5.2 leaves it at any SIGHUP on a terminal, 5.3
#     ends it), a reader started by a native program (its parent is 1): all
#     end, the program too; what a SIGHUP handler saves is saved to its end; a
#     native Windows program is left to run, the program ends.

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
T1="the watcher: one process while it is on, gone and its pipe closed after; a pipe of the program's is not in it"
T2="the holder gone, the terminal takes a write: no signal to the program or its child, one NUL, the watcher ends"
T3="the holder gone, the terminal dead: one SIGHUP to the program, its child and its child's child, none to a process of another session"
T4="no holder known: no watcher"
# a program of its own process group (set -m in its starter): no signal of a
# case can reach the test's runner; it refuses to go on without one
# (short sleeps: a bash runs its trap only after the foreground child)
cat > "$FVW_TMP/prog.sh" <<EOF
cd '$FVW_TMP' || exit 89
IFS= read -r g < /proc/\$\$/pgid; [[ \$g == "\$\$" ]] || { echo "no group of its own"; exit 95; }
source '$FVP_KBOOL'; $LOAD
EOF
cat >> "$FVW_TMP/prog.sh" <<'EOF'
trap 'echo HUP >> hup' HUP
sleep 30 & h=$!; __FV_VI_TPID=$h __FV_VI_POLL=0.1 FV_TTY=$PWD/tty
if type -P setsid > /dev/null; then setsid "$BASH" -c 'trap "echo other >> hup" HUP; : > up3; for i in {1..160}; do [[ -e stop ]] && break; sleep 0.05; done' & else : > up3; fi
fv.video._hwon; w=$__FV_VI_HPID
"$BASH" -c 'trap "echo child >> hup" HUP; "$BASH" -c "trap \"echo grand >> hup\" HUP; : > up; for i in {1..160}; do [[ -e stop ]] && break; sleep 0.05; done" & for i in {1..160}; do [[ -e stop ]] && break; sleep 0.05; done; wait' & c=$!
for (( i = 0; i < 200; i++ )); do [[ -e up && -e up3 ]] && break; sleep 0.05; done
kill -KILL "$h"; wait "$h" 2>/dev/null
for (( i = 0; i < 100; i++ )); do kproc.alive "$w" || break; sleep 0.05; done
kproc.alive "$w" && echo "watcher on"; kproc.alive "$c" && echo "child on"
sleep 0.3; : > stop; fv.video._hwoff; wait "$c"
EOF
# prog NAME — in a folder of its own: REPLY = what it printed, then the signals
# noted (sorted); TTY 1: the terminal is there
prog() {
    local d=$FVW_TMP/$1
    mkdir -p "$d"
    if [[ $2 == 1 ]]; then : > "$d/tty"; fi
    sed "1s|.*|cd '$d' \|\| exit 89|" "$FVW_TMP/prog.sh" > "$d/prog.sh"
    REPLY=$("$KT_TIMEOUT" -k 2 50 "$BASH" -c 'set -m; "$BASH" "$1" & wait $!' _ "$d/prog.sh" 2>/dev/null)
    REPLY+=" [$([[ -e $d/hup ]] && sort "$d/hup" | tr '\n' ' ')]"
}
if (( WIN )) && kt_need_timeout; then
    FV_TTY=$FVW_TMP/tty __FV_VI_POLL=0.1
    : > "$FVW_TMP/tty"
    sleep 60 & h=$!
    __FV_VI_TPID=$h
    exec {x}> >(cat > /dev/null); xp=$!
    fv.video._hwon
    w=$__FV_VI_HPID f=$__FV_VI_HFD r=''
    kproc.alive "$w" && r+="on "
    [[ -e /dev/fd/$f ]] && r+="pipe "
    # (the other pipe's end closed here: its reader sees the end of it)
    exec {x}>&-
    for (( i = 0; i < 100; i++ )); do kproc.alive "$xp" || break; sleep 0.05; done
    kproc.alive "$xp" && { r+="HELD "; kill "$xp"; }
    fv.video._hwoff
    kproc.alive "$w" || r+="off "
    [[ -e /dev/fd/$f ]] || r+="closed "
    ok "$T1" "$r[$__FV_VI_HPID$__FV_VI_HFD]" "on pipe off closed []"
    kill "$h" 2>/dev/null; wait "$h" 2>/dev/null

    prog live 1
    ok "$T2" "$REPLY nuls=$(od -An -tx1 < "$FVW_TMP/live/tty" | tr -d ' \n')" "child on [] nuls=00"
    prog dead 0
    ok "$T3" "$REPLY" "child on [HUP child grand ]"
    __FV_VI_TPID=''
    fv.video._hwon
    ok "$T4" "[$__FV_VI_HPID$__FV_VI_HFD]" "[]"
    fv.video._hwoff
    unset FV_TTY __FV_VI_POLL
else
    if (( WIN )); then w="ENV: $KT_TIMEOUT_WHY"; else w="not a runtime on Windows"; fi
    for t in "$T1" "$T2" "$T3" "$T4"; do kt_test_start "$t"; kt_test_pass "SKIP: $w"; done
fi

# ---- on a pty ----
P1="a child that reads the terminal: it and the program end, within 8 s"
P2="the child does not have the watcher's pipe"
P3="a chain of three, the last one reads the terminal: all end (three times)"
P4="an interactive shell with a job in the foreground (a group of its own): both end, the program too"
P5="a reader started by a native Windows program (its parent is 1): it ends, the program too"
P6="a SIGHUP handler of the child that saves something for 1.5 s: saved to its end"
P7="a native Windows program without a console: left to run; the program ends"
# tcase NAME CMD WANT — CMD run by dosShell writes its pids to rpid.N; WANT:
# what is still running of them 3 s after the program has ended; rc, REPLY
tcase() {
    local l k s=''
    fvp_case "$1" "$LOAD"'
sid=$(</proc/$BASHPID/sid); printf "%s" "$(</proc/$sid/ppid)" > "$D/holder"
ls -l /proc/self/fd > fds0
fv.video.initVideo || exit 91
fv.app.dosShell "$(<"$D/cmd")"
while fv.drivers.getEvent; do :; done
note "loop ended"'
    printf '%s' "$2" > "$FVP_ROOT/$1/cmd"
    fvp_run "$1" ready sleep:1 call:fvp_termkill call:left
    fvp_file "$1" k9; k=$REPLY
    fvp_file "$1" left; l=$REPLY
    if [[ -n $k && $k != *[!0-9]* && $l == "$3" ]] && (( k <= 8000 )); then REPLY="$k ms"; return 0; fi
    fvp_file "$1" log; s=$REPLY; REPLY="the program: [$k] ms, its children left: [$l] want [$3], log [$s]"
    return 1
}
# (`done`: the wrapper of fvv_pty.sh is in the program's group, it ends too)
left() {
    local f p r=''
    sleep 3
    for f in "$1"/rpid.*; do p=$(<"$f"); if [[ -z $p ]] || kproc.alive "$p"; then r+="${f##*.} "; fi; done
    printf '%s' "$r" > "$1/left"
    : > "$1/done"
}
ptest() {
    local r=0
    tcase "$1" "$2" "$3" || r=1
    kt_test_start "$4"
    if (( ! r )); then kt_test_pass "$REPLY"; else kt_test_fail "$REPLY"; fi
}
if (( WIN )) && fvp_detect; then
    me='printf %s "$$" > rpid.'
    rd=': > ready; read -r x < /dev/tty'
    ptest read "${me}1; ls -l /proc/self/fd > fds; $rd" '' "$P1"
    # (pipes there before the program began are the test's surroundings: CI)
    fvp_file read fds; m=$(grep -c ' 0 -> ' <<< "$REPLY") n=$(grep -o 'pipe:.*' <<< "$REPLY" | sort -u)
    fvp_file read fds0; m+=$(grep -c ' 0 -> ' <<< "$REPLY") x=$(grep -o 'pipe:.*' <<< "$REPLY" | sort -u)
    ok "$P2" "$m $n" "11 $x"
    bad='' ms=''
    printf '%s\n' "${me}2; \"$BASH\" w3.sh; :" > "$FVW_TMP/w2.sh"
    printf '%s\n' "${me}3; $rd" > "$FVW_TMP/w3.sh"
    for i in 1 2 3; do
        if tcase "chain$i" "${me}1; cp '$FVW_TMP'/w[23].sh .; \"$BASH\" w2.sh; :" ''; then ms+="$REPLY "; else bad+="$REPLY; "; fi
    done
    kt_test_start "$P3"; if [[ -z $bad ]]; then kt_test_pass "$ms"; else kt_test_fail "$bad"; fi
    ptest shell 'exec bash --norc -ic '\''set -m; printf %s "$$" > rpid.1; bash -c "printf %s \"\$\$\" > rpid.2; : > ready; read -r x < /dev/tty"'\' '' "$P4"
    printf '%s\n' "${me}2; $rd" > "$FVW_TMP/n.sh"
    ptest native2 "cp '$FVW_TMP/n.sh' .; MSYS2_ARG_CONV_EXCL='*' '$(cygpath -u "$SYSTEMROOT")/System32/cmd.exe' /c '$(cygpath -w "$BASH")' n.sh" '' "$P5"
    ptest save "${me}1; trap 'echo one > saved; sleep 1.5; echo two >> saved; exit' HUP; ( $rd ); :" '' "$P6"
    fvp_file save saved
    ok "$P6: the file" "$REPLY" $'one\ntwo'
    # (a console program may end with the console that the runtime made for it)
    ws=$(cygpath -u "$SYSTEMROOT")/System32/wscript.exe
    if [[ -x $ws ]]; then
        echo 'WScript.Sleep(25000);' > "$FVW_TMP/wait.js"
        ptest native "${me}1; cp '$FVW_TMP/wait.js' .; : > ready; exec '$ws' //B //E:jscript wait.js" '1 ' "$P7"
    else kt_test_start "$P7"; kt_test_pass "SKIP: ENV: no wscript.exe"; fi
else
    if (( ! WIN )); then FVP_WHY="not a runtime on Windows"; fi
    for t in "$P1" "$P2" "$P3" "$P4" "$P5" "$P6" "$P6: the file" "$P7"; do kt_test_start "$t"; kt_test_pass "SKIP: $FVP_WHY"; done
fi

kt_test_log "019_TerminalGone.sh completed"
