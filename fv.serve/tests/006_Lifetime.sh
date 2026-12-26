#!/usr/bin/env bash
# 006_Lifetime.sh - how a session ends (P5_DESIGN.md P5-11, P5-16, §6.1,
# §8 row 006; stage 5b-5):
#   * through the command bin/fvserve (headless, a child): stdin's end (bye
#     eof); `quit` with stdin kept open (the server ends while the writer
#     still holds it; the line after quit not read); quit inside nested
#     execs (each `result … cmCancel`, the innermost first, then bye); a
#     hello mismatch (2); stdout closed (EBADF) and a broken pipe (EPIPE,
#     the reader gone before the next event): exit 3, no SIGPIPE death, one
#     failed write only (nothing written after it), the server's one line;
#     stdin closed: read as its end (bye eof);
#   * signals, headless: SIGTERM / SIGHUP / SIGINT to the waiting server →
#     143 / 129 / 130, `bye signal` last (SIGTERM inside an exec: no result
#     line, bye signal); a signal during a blocked event write (key mode's
#     SIGINT: the write retried, nothing lost; SIGTERM: the death, no bye —
#     also with KEEP forced, the FreeBSD / macOS rule, and its traps back
#     after each write);
#     one bye only (a signal after main's bye), no bye without a hello;
#   * in this shell (fv.serve.main): a write that fails inside nested execs
#     and right after a dlg (the event fd closed by the scripted terminal):
#     rc 3, one failed write, no view left, the exec stack empty; the
#     terminal's key EOF (not headless) is a session error (`error 0
#     terminal`, `bye error`, rc 2), headless only the wait moves to stdin;
#     a resize: the scripted terminal's → `resize W H`; a SIGWINCH not yet
#     handled is settled before the next command (the desktop re-laid,
#     `resize` first); --fv-ctrl-c int|key, a bad value 255; headless never
#     buffers stderr (fv.dlg._isTerm saying yes: the line lands at once);
#   * on a pty (util-linux script(1): MSYS2, Cygwin, Linux; SKIP: ENV
#     elsewhere — fvv_pty's detection): the stderr buffer (a line the
#     server writes while the UI is up lands once, after the restore), the
#     net (an arithmetic error: bye error, 70, the line replayed, `stty -g`
#     equal, the restore sequences), SIGTERM with the UI up (fv.video's
#     handler runs the server's: restored, the line replayed, bye signal,
#     143), Ctrl+C (130, restored) and `--fv-ctrl-c key` (one `key …
#     kbCtrlC` event, the session goes on, a bash caller's INT trap back).

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fvserve_testlib.sh"
fvsv_init "$(basename "$0" .sh)" "$@"
TMP=$FVW_TMP
ROOT="$(cd "$FVSV_TESTS_DIR/../../.." && pwd)"
CMD=$ROOT/bin/fvserve
T=$'\t'
H='hello⇥fvserve⇥1⇥80⇥24'
D1="dialog${T}d1${T}${T}${T}30${T}8${T}One" D2="dialog${T}d2${T}${T}${T}30${T}8${T}Two"
export FV_TTY=$TMP/none/tty
TO=()
if kt_need_timeout; then TO=("$KT_TIMEOUT" -k 5 60); fi

# lines FILE -> R_OUT: its lines joined by '|' (TAB shown as ⇥)
lines() {
    local l
    R_OUT=''
    while IFS= read -r l; do R_OUT+=${R_OUT:+|}${l//$'\t'/⇥}; done < "$1"
}
# nwerr FILE -> REPLY = its lines that report a failed write (the server's own)
nwerr() {
    local l
    REPLY=0
    while IFS= read -r l; do if [[ $l == *'the event output is gone'* ]]; then REPLY=$(( REPLY + 1 )); fi; done < "$1"
}
# held LINE... — HFD: a pipe that gives LINE... and stays open (the writer
# sleeps; its end mark awaited); HPID the writer
HFD='' HPID=''
held() {
    local i
    rm -f "$TMP/held.done"
    exec {HFD}< <(printf '%s\n' "$@"; : > "$TMP/held.done"; exec sleep 30)
    HPID=$!
    for (( i = 0; i < 500; i++ )); do [[ -e $TMP/held.done ]] && break; sleep 0.01; done
}
unheld() { exec {HFD}<&-; kill "$HPID" 2>/dev/null; wait "$HPID" 2>/dev/null; HFD='' HPID=''; }
# srv ARG... — bin/fvserve in a child, stdin the fd HFD; R_RC, R_OUT, R_ERR
# (the file r.err)
srv() {
    "${TO[@]}" "$BASH" "$CMD" "$@" <&"$HFD" >"$TMP/r.out" 2>"$TMP/r.err"
    R_RC=$?
    lines "$TMP/r.out"
}

kt_test_section "006: the ends, through bin/fvserve (headless)"

printf 'sync\ta\n' > "$TMP/eof.cmds"
exec {HFD}<"$TMP/eof.cmds"
srv --fv-headless
exec {HFD}<&-
kt_test_start "stdin's end: the replies, bye eof, rc 0"
if [[ $R_RC == 0 && $R_OUT == "$H|sync⇥a|bye⇥eof" && ! -s $TMP/r.err ]]; then kt_test_pass ok; else kt_test_fail "rc $R_RC out [$R_OUT]"; fi

held quit "sync${T}after"
srv --fv-headless
alive=0
if kill -0 "$HPID" 2>/dev/null; then alive=1; fi
unheld
kt_test_start "quit with stdin kept open: bye quit, rc 0, the server ends while the writer still holds stdin; the line after quit never read"
if [[ $R_RC == 0 && $R_OUT == "$H|bye⇥quit" && $alive == 1 ]]; then kt_test_pass ok; else kt_test_fail "rc $R_RC out [$R_OUT] writer alive $alive"; fi

held "$D1" "exec${T}d1" "$D2" "exec${T}d2" "sync${T}in" quit "sync${T}after"
srv --fv-headless
unheld
kt_test_start "quit inside nested execs (stdin kept open): result d2 cmCancel, result d1 cmCancel, bye quit; rc 0"
if [[ $R_RC == 0 && $R_OUT == "$H|sync⇥in|result⇥d2⇥cmCancel|result⇥d1⇥cmCancel|bye⇥quit" ]]; then kt_test_pass ok; else kt_test_fail "rc $R_RC out [$R_OUT]"; fi

held "hello${T}2" "sync${T}a"
srv --fv-headless
unheld
kt_test_start "a hello version mismatch: error, bye error, rc 2 (nothing after it run)"
if [[ $R_RC == 2 && $R_OUT == "$H|error⇥1⇥version⇥"*'|bye⇥error' && $R_OUT != *sync* ]]; then kt_test_pass ok; else kt_test_fail "rc $R_RC out [$R_OUT]"; fi

held "sync${T}a" "sync${T}b"
# (stdout closed inside the timeout: uutils' timeout, a Rust program, opens
# /dev/null on a closed fd 0-2 at its start — Ubuntu 26.04's coreutils)
"${TO[@]}" "$BASH" -c 'exec "$0" "$@" >&-' "$BASH" "$CMD" --fv-headless <&"$HFD" 2>"$TMP/r.err"
R_RC=$?
unheld
nwerr "$TMP/r.err"
kt_test_start "stdout closed (EBADF): exit 3, one failed write (the hello; nothing written after it), no other stderr"
if [[ $R_RC == 3 && $REPLY == 1 && $(wc -l < "$TMP/r.err") -eq 1 ]]; then kt_test_pass ok; else kt_test_fail "rc $R_RC write errors $REPLY err [$(<"$TMP/r.err")]"; fi

"${TO[@]}" "$BASH" -c 'exec "$0" "$@" <&-' "$BASH" "$CMD" --fv-headless >"$TMP/r.out" 2>"$TMP/r.err"
R_RC=$?
lines "$TMP/r.out"
kt_test_start "stdin closed (bin/fvserve holds it on /dev/null): read as its end — bye eof, rc 0, nothing on stderr"
if [[ $R_RC == 0 && $R_OUT == "$H|bye⇥eof" && ! -s $TMP/r.err ]]; then kt_test_pass ok; else kt_test_fail "rc $R_RC out [$R_OUT] err [$(<"$TMP/r.err")]"; fi

kt_test_start "a broken pipe (the reader gone after hello, then a command): exit 3, no SIGPIPE death (141), one line on stderr (the server's)"
rm -f "$TMP/gone" "$TMP/p.rc" "$TMP/p.first"
exec {HFD}< <(for (( i = 0; i < 400; i++ )); do [[ -e $TMP/gone ]] && break; sleep 0.05; done; printf 'sync\tx\nsync\ty\n'; exec sleep 30)
HPID=$!
{ "${TO[@]}" "$BASH" "$CMD" --fv-headless <&"$HFD" 2>"$TMP/r.err"; printf '%s' "$?" > "$TMP/p.rc"; } \
    | { IFS= read -r l; printf '%s' "$l" > "$TMP/p.first"; : > "$TMP/gone"; }
unheld
nwerr "$TMP/r.err"
R_RC=$(<"$TMP/p.rc")
if [[ $R_RC == 3 && $REPLY == 1 && $(wc -l < "$TMP/r.err") -eq 1 && $(<"$TMP/p.first") == hello$'\t'* ]]; then kt_test_pass ok; else kt_test_fail "rc $R_RC write errors $REPLY err [$(<"$TMP/r.err")]"; fi

kt_test_section "006: signals, headless"
# sigrun SIG LINE... — bin/fvserve headless on a held stdin (LINE...), in the
# foreground (an async child would ignore SIGINT); a background killer
# waits for the hello line and the last LINE's reply (sync), sends SIG to
# the server (its pid from the wrapper), SIGKILLs it after 20 s more (K_LATE
# then 1); R_RC R_OUT. SRUN: the server's script and arguments
printf '%s\n' 'printf "%s" "$$" > "$1"; shift; exec "$BASH" "$@"' > "$TMP/w.sh"
SRUN=("$CMD" --fv-headless)
sigrun() {
    local sig=$1 i kp
    shift
    held "$@"
    rm -f "$TMP/s.pid" "$TMP/s.late" "$TMP/r.out"
    (
        for (( i = 0; i < 400; i++ )); do
            [[ -s $TMP/s.pid && -s $TMP/r.out ]] && grep -q "^sync${T}w\$" "$TMP/r.out" && break
            sleep 0.05
        done
        kill -"$sig" "$(<"$TMP/s.pid")" 2>/dev/null
        for (( i = 0; i < 400; i++ )); do kill -0 "$(<"$TMP/s.pid")" 2>/dev/null || exit 0; sleep 0.05; done
        : > "$TMP/s.late"
        kill -KILL "$(<"$TMP/s.pid")" 2>/dev/null
    ) &
    kp=$!
    # (the group: the shell's own "Terminated" notice goes nowhere)
    { "$BASH" "$TMP/w.sh" "$TMP/s.pid" "${SRUN[@]}" <&"$HFD" >"$TMP/r.out" 2>"$TMP/r.err"; } 2>/dev/null
    R_RC=$?
    wait "$kp"
    unheld
    lines "$TMP/r.out"
    K_LATE=0
    if [[ -e $TMP/s.late ]]; then K_LATE=1; fi
}
for s in TERM:143 HUP:129 INT:130; do
    kt_test_start "SIG${s%:*} while the server waits on stdin: rc ${s#*:}, bye signal last, nothing on stderr"
    # (a signal this shell got ignored is ignored in its children: no trap there)
    if [[ $(trap -p "${s%:*}") == "trap -- '' SIG${s%:*}" ]]; then kt_test_pass "SKIP: ENV: SIG${s%:*} ignored in this shell"; continue; fi
    sigrun "${s%:*}" "sync${T}w"
    if [[ $R_RC == "${s#*:}" && $R_OUT == "$H|sync⇥w|bye⇥signal" && $K_LATE == 0 && ! -s $TMP/r.err ]]; then kt_test_pass ok
    else kt_test_fail "rc $R_RC out [$R_OUT] late $K_LATE err [$(<"$TMP/r.err")]"; fi
done
sigrun TERM "$D1" "exec${T}d1" "sync${T}w"
kt_test_start "SIGTERM inside an exec: no result line, bye signal, rc 143"
if [[ $R_RC == 143 && $R_OUT == "$H|sync⇥w|bye⇥signal" && $K_LATE == 0 ]]; then kt_test_pass ok; else kt_test_fail "rc $R_RC out [$R_OUT] late $K_LATE"; fi

kt_test_section "006: a signal during a blocked event write, the bye's guards"
# srvc.sh PIDFILE MODE [keep] — bin/fvserve's last lines as a script of its
# own (sourced kbool, fv.serve.traps; MODE key: --fv-ctrl-c key's INT trap,
# fv.serve._ctrlc (INT then taken out of OWNSIG); dbl: a SIGTERM in the
# window between main's bye and its end — fv.dlg._bufOff called from
# fv.serve._main sends it; noh: a SIGTERM before the hello —
# fv.serve._hello sends it first); headless. keep: KEEP 1 whatever the
# libc (the FreeBSD / macOS rule: DFL lifts the traps during each write).
# T_PROG set: one byte into that file before each event write (blk_wait)
{
    printf 'source %q || exit 90\nkk.uses fv.serve || exit 91\n' "$ROOT/kbool.sh"
    cat <<'EOF'
if [ "${3-}" = keep ]; then __FVS_KEEP=1; fi
__FVS_IFD=0 __FVS_OFD=1
fv.serve.traps
case $2 in
    key) trap fv.serve._ctrlc INT; __FVS_OWNSIG='TERM HUP' ;;
    dbl)
        src=$(declare -f fv.dlg._bufOff); eval "__t_bo${src#fv.dlg._bufOff}"
        fv.dlg._bufOff() {
            if [ "${FUNCNAME[1]}" = fv.serve._main ] && [[ -z ${T_SENT-} ]]; then T_SENT=1; kill -TERM "$BASHPID"; fi
            __t_bo "$@"
        } ;;
    noh)
        src=$(declare -f fv.serve._hello); eval "__t_he${src#fv.serve._hello}"
        fv.serve._hello() { kill -TERM "$BASHPID"; __t_he "$@"; } ;;
esac
if [[ -n ${T_PROG-} ]]; then
    exec 9>>"$T_PROG"
    src=$(declare -f fv.serve._out); eval "__t_ou${src#fv.serve._out}"
    fv.serve._out() { printf . >&9; __t_ou "$@"; }
fi
printf '%s' "$BASHPID" > "$1"
fv.serve.main --fv-headless
fv.serve._net
exit
EOF
} > "$TMP/srvc.sh"
for (( i = 0; i < 3000; i++ )); do printf 'sync\t%s\n' "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa$i"; done > "$TMP/big.cmds"

kt_test_start "--fv-ctrl-c key's SIGINT while an event write is blocked (the client reads late): the write retried — every reply, the key event, bye eof, rc 0, nothing on stderr"
rm -f "$TMP/b.pid"
( for (( i = 0; i < 200; i++ )); do [[ -s $TMP/b.pid ]] && break; sleep 0.05; done; sleep 1.5; kill -INT "$(<"$TMP/b.pid")" 2>/dev/null ) &
kp=$!
"${TO[@]}" "$BASH" "$TMP/srvc.sh" "$TMP/b.pid" key < "$TMP/big.cmds" 2>"$TMP/b.err" | { sleep 3; cat > "$TMP/b.out"; }
rc=${PIPESTATUS[0]}
wait "$kp"
n=0 nk=0 last=''
while IFS= read -r l; do n=$(( n + 1 )) last=$l; if [[ $l == key$'\t'*kbCtrlC* ]]; then nk=$(( nk + 1 )); fi; done < "$TMP/b.out"
if [[ $rc == 0 && $n == 3003 && $nk == 1 && $last == bye$'\t'eof && ! -s $TMP/b.err ]]; then kt_test_pass ok
else kt_test_fail "rc $rc lines $n (want 3003) keys $nk last [$last] err [$(<"$TMP/b.err")]"; fi

# blk_wait — waits (30 s at most) until the server blocks in an event write:
# T_PROG has grown and then stood still for a second. A fixed wait caught a
# slow machine's server between two writes (CI 51971559223, msys2).
blk_wait() {
    local a=0 b still=0 end=$(( SECONDS + 30 ))
    while (( SECONDS < end )); do
        b=$(wc -c < "$TMP/prog" 2>/dev/null) b=$(( ${b:-0} + 0 ))
        if (( b > 0 && b == a )); then still=$(( still + 1 )); else still=0; fi
        if (( still >= 10 )); then return 0; fi
        a=$b
        sleep 0.1
    done
    return 1
}

# (KEEP forced on glibc / musl / newlib passes with the old code too — 143
# either way, the trap's death; only where KEEP or HOLD is the system's own
# (FreeBSD, macOS; Windows) does the first row test the default action during the write)
for k in '' keep; do
    kt_test_start "SIGTERM while an event write is blocked (the client never reads; KEEP ${k:+1 forced}${k:-as this libc}): the server dies of it (143) at once, no bye (it would block), nothing on stderr"
    rm -f "$TMP/b.pid" "$TMP/b.rc" "$TMP/r.pid" "$TMP/prog"
    { T_PROG="$TMP/prog" "$BASH" "$TMP/srvc.sh" "$TMP/b.pid" int ${k:+"$k"} < "$TMP/big.cmds" 2>"$TMP/b.err"; printf '%s' "$?" > "$TMP/b.rc"; } 2>/dev/null \
        | { printf '%s' "$BASHPID" > "$TMP/r.pid"; exec sleep 60; } &
    bg=$!
    for (( i = 0; i < 200; i++ )); do [[ -s $TMP/b.pid ]] && break; sleep 0.05; done
    blk_wait
    kill -TERM "$(<"$TMP/b.pid")" 2>/dev/null
    for (( i = 0; i < 200; i++ )); do kill -0 "$(<"$TMP/b.pid")" 2>/dev/null || break; sleep 0.05; done
    hang=0
    if kill -0 "$(<"$TMP/b.pid")" 2>/dev/null; then hang=1; kill -KILL "$(<"$TMP/b.pid")" 2>/dev/null; fi
    kill "$(<"$TMP/r.pid")" 2>/dev/null
    wait "$bg" 2>/dev/null
    if [[ $hang == 0 && $(<"$TMP/b.rc") == 143 && ! -s $TMP/b.err ]]; then kt_test_pass ok
    else kt_test_fail "hang $hang rc $(<"$TMP/b.rc") err [$(<"$TMP/b.err")]"; fi
done

kt_test_start "KEEP 1 (DFL lifts the traps during each write): they are back after it — SIGTERM while the server waits: bye signal last, 143"
SRUN=("$TMP/srvc.sh" "$TMP/x.pid" int keep)
sigrun TERM "sync${T}w"
SRUN=("$CMD" --fv-headless)
if [[ $R_RC == 143 && $R_OUT == "$H|sync⇥w|bye⇥signal" && $K_LATE == 0 && ! -s $TMP/r.err ]]; then kt_test_pass ok
else kt_test_fail "rc $R_RC out [$R_OUT] late $K_LATE err [$(<"$TMP/r.err")]"; fi

printf 'sync\ta\nquit\n' > "$TMP/dq.cmds"
{ "${TO[@]}" "$BASH" "$TMP/srvc.sh" "$TMP/b.pid" dbl < "$TMP/dq.cmds" > "$TMP/r.out" 2>"$TMP/r.err"; } 2>/dev/null
R_RC=$?
lines "$TMP/r.out"
kt_test_start "a signal right after main's bye: one bye only (bye quit), the death by the signal (143)"
if [[ $R_RC == 143 && $R_OUT == "$H|sync⇥a|bye⇥quit" ]]; then kt_test_pass ok; else kt_test_fail "rc $R_RC out [$R_OUT] err [$(<"$TMP/r.err")]"; fi
{ "${TO[@]}" "$BASH" "$TMP/srvc.sh" "$TMP/b.pid" noh < "$TMP/dq.cmds" > "$TMP/r.out" 2>"$TMP/r.err"; } 2>/dev/null
R_RC=$?
lines "$TMP/r.out"
kt_test_start "a signal before the hello: no bye without a hello (nothing on stdout), 143"
if [[ $R_RC == 143 && -z $R_OUT ]]; then kt_test_pass ok; else kt_test_fail "rc $R_RC out [$R_OUT] err [$(<"$TMP/r.err")]"; fi

kt_test_section "006: in this shell (fv.serve.main)"

# t_keep KEEP N — fv.serve._out with printf stubbed: its first event write
# fails as a write cut by N signals would (NSIG += N); REPLY = "CALLS GONE RC
# [OUT] ERRLINES" (no libc here keeps bytes as FreeBSD's does: the rule only)
t_keep() {
    local k=$__FVS_KEEP
    fv.serve._reset
    __FVS_KEEP=$1 T_PFS=$2 T_PFN=0
    printf() {
        if [[ $1 == '%s\n' ]]; then
            T_PFN=$(( T_PFN + 1 ))
            if (( T_PFN == 1 )); then __FVS_NSIG=$(( __FVS_NSIG + T_PFS )); return 1; fi
        fi
        builtin printf "$@"
    }
    fv.serve._out sync x > "$TMP/k.out" 2> "$TMP/k.err"
    unset -f printf
    __FVS_KEEP=$k
    REPLY="$T_PFN $__FVS_GONE $__FVS_RC [$(<"$TMP/k.out")] $(( $(wc -l < "$TMP/k.err") ))"
    fv.serve._reset
}
t_keep 1 1; a=$REPLY
t_keep 1 2; b=$REPLY
t_keep 0 1; c=$REPLY
kt_test_start "a write cut by signals: KEEP 1 and one handler — not retried (bash's flush wrote it), the session goes on; KEEP 1 and two — the line may be lost: GONE, rc 3, the one stderr line; KEEP 0 — retried"
if [[ $a == '1 0 0 [] 0' && $b == '1 1 3 [] 1' && $c == "2 0 0 [sync${T}x] 0" ]]; then kt_test_pass ok; else kt_test_fail "[$a] [$b] [$c]"; fi

# t_gone — the scripted terminal closes the event fd (1: fvsv_main's file)
t_gone() { exec 1>&-; }
t_tty() { FV_APP_HEADLESS=0; }
t_quit() { __FVS_QUIT=quit; }
# hrun LINE... — a session on held stdin with the scripted terminal EVS once
# the lines are read (fvsv_events: the gate), stderr to $TMP/h.err
EVS=()
hrun() {
    held "$@"
    fvsv_events $# "${EVS[@]}"
    fvsv_main "&$HFD" 2>"$TMP/h.err"
    fva_noevents
    __FV_VW_EOF=0
    unheld
}
# nlive -> REPLY = the live views named __fvs_*
nlive() { local k; REPLY=0; for k in "${!__FV_VW_LIVE[@]}"; do if [[ $k == __fvs_* ]]; then REPLY=$(( REPLY + 1 )); fi; done; }

EVS=('run t_gone' 'key kbEsc' 'run t_quit' nothing)
hrun "$D1" "exec${T}d1" "$D2" "exec${T}d2"
nwerr "$TMP/h.err"; nw=$REPLY
nlive
kt_test_start "a failed write inside nested execs (the fd closed, then Esc ends d2): rc 3, one failed write, no line after it, every loop unwound (no view left, the exec stack empty)"
if [[ $FVSV_RC == 3 && $nw == 1 && $FVSV_OUT == "$H" && $REPLY == 0 && ${#__FVS_STK[@]} == 0 && $__FVS_GONE == 1 ]]; then kt_test_pass ok
else kt_test_fail "rc $FVSV_RC write errors $nw out [$FVSV_OUT] live $REPLY stk ${#__FVS_STK[@]} err [$(<"$TMP/h.err")]"; fi

EVS=('run t_gone' 'key kbEnter' 'run t_quit' nothing)
hrun "dlg${T}m${T}--msgbox${T}Hello${T}0${T}0"
nwerr "$TMP/h.err"; nw=$REPLY
kt_test_start "a failed write right after a dlg (its answer): rc 3, one failed write, nothing after it"
if [[ $FVSV_RC == 3 && $nw == 1 && $FVSV_OUT == "$H" ]]; then kt_test_pass ok; else kt_test_fail "rc $FVSV_RC write errors $nw out [$FVSV_OUT] err [$(<"$TMP/h.err")]"; fi

EVS=('run t_tty')
hrun "sync${T}a"
kt_test_start "the terminal's key EOF (not headless): a session error — error 0 terminal, bye error, rc 2"
if [[ $FVSV_RC == 2 && $FVSV_OUT == "$H|sync⇥a|error⇥0⇥terminal⇥"*'|bye⇥error' && ! -s $TMP/h.err ]]; then kt_test_pass ok; else kt_test_fail "rc $FVSV_RC out [$FVSV_OUT]"; fi

printf 'sync\ta\n' > "$TMP/k.cmds"
fva_events nothing
fvsv_main "$TMP/k.cmds"
fva_noevents; __FV_VW_EOF=0
kt_test_start "headless, the key input's end only moves the wait to stdin: the session goes on to stdin's end (bye eof, rc 0)"
if [[ $FVSV_RC == 0 && $FVSV_OUT == "$H|sync⇥a|bye⇥eof" ]]; then kt_test_pass ok; else kt_test_fail "rc $FVSV_RC out [$FVSV_OUT]"; fi

EVS=('resize 100 30' 'run t_quit' nothing)
hrun "sync${T}a"
kt_test_start "a resize from the terminal (the scripted cmResizeApp): resize 100 30 after the re-layout"
if [[ $FVSV_OUT == "$H|sync⇥a|resize⇥100⇥30|bye⇥quit" ]]; then kt_test_pass ok; else kt_test_fail "out [$FVSV_OUT]"; fi

# t6_xcmd — twinch: a SIGWINCH as fv.video's trap leaves it (the flag; the
# size source answers 30 rows, 100 columns); tdesk: `desk BOUNDS` (the
# desktop's)
t6_qs() { RESULT='30 100'; }
t6_xcmd() {
    case ${__FVS_F[0]} in
        twinch) FV_VIDEO_RESIZED=1; __t6_qs=$(declare -f fv.video.querySize); fv.video.querySize() { t6_qs; } ;;
        tdesk) fv.views.getBounds "$FV_DESKTOP"; fv.serve._out desk "$RESULT" ;;
        *) return 1 ;;
    esac
}
__FVS_XCMD=t6_xcmd
printf '%s\n' twinch tdesk quit > "$TMP/w.cmds"
fvsv_main "$TMP/w.cmds"
__FVS_XCMD=''
eval "$__t6_qs"
FV_VIDEO_RESIZED=0
kt_test_start "a SIGWINCH not yet handled is settled before the next command: resize 100 30 first, then the command sees the re-laid desktop"
if [[ $FVSV_OUT == "$H|resize⇥100⇥30|desk⇥0 0 100 30|bye⇥quit" ]]; then kt_test_pass ok
else kt_test_fail "out [$FVSV_OUT]"; fi

printf 'quit\n' > "$TMP/q.cmds"
fvsv_main "$TMP/q.cmds" --fv-ctrl-c key
a="$FVSV_RC $FVSV_OUT"
fvsv_main "$TMP/q.cmds" --fv-ctrl-c int
b="$FVSV_RC"
fvsv_main "$TMP/q.cmds" --fv-ctrl-c bogus 2>"$TMP/c.err"
c="$FVSV_RC [$FVSV_OUT] $(<"$TMP/c.err")"
kt_test_start "--fv-ctrl-c key / int accepted (headless: nothing to change); another value: 255, one line, no event"
if [[ $a == "0 $H|bye⇥quit" && $b == 0 && $c == "255 [] fvserve: --fv-ctrl-c must be int or key (got 'bogus')" ]]; then kt_test_pass ok
else kt_test_fail "[$a] [$b] [$c]"; fi

kt_test_start "headless never buffers stderr (fv.dlg._isTerm saying yes for fd 2): a line written during the session lands at once"
src=$(declare -f fv.dlg._isTerm)
fv.dlg._isTerm() { return 0; }
t6_say() { if [ "${__FVS_F[0]}" = say ]; then printf 'SAY\n' >&2; SEEN=$(( $(wc -c < "$TMP/b.err") )); return 0; fi; return 1; }
__FVS_XCMD=t6_say SEEN=x
printf 'say\nquit\n' > "$TMP/b.cmds"
fvsv_main "$TMP/b.cmds" 2>"$TMP/b.err"
__FVS_XCMD=''
eval "$src"
if [[ $SEEN == 4 && $(<"$TMP/b.err") == SAY && $FVSV_RC == 0 ]]; then kt_test_pass ok; else kt_test_fail "seen $SEEN err [$(<"$TMP/b.err")]"; fi

kt_test_section "006: on a pty (script(1))"
PTYT=(
    "the stderr buffer: a line the server writes while the UI is up lands once, after the restore (?1049l), not before; rc 0, bye quit"
    "the net on a pty (an arithmetic error in a command): rc 70, error 0 internal then bye error last, the buffered line replayed once after the restore, stty -g equal, restored"
    "SIGTERM with the UI up (fv.video's handler runs the server's): rc 143, bye signal last, the buffered line replayed once after the restore, stty -g equal, restored"
    "Ctrl+C typed (an interrupt by default): rc 130, bye signal last, stty -g equal, restored"
    "--fv-ctrl-c key (a bash caller with its own INT trap): Ctrl+C typed comes as one key … kbCtrlC, the session goes on (quit: rc 0, bye quit), the caller's INT trap back after fv.serve.main, stty -g equal (intr back), restored"
    "no process of a case left (the server, its readers, the stdin writer: the wrapper's process group empty)"
)
if ! fvsv_pty_init; then
    for t in "${PTYT[@]}"; do kt_test_start "$t"; kt_test_pass "SKIP: $FVP_WHY"; done
else
    # t_ws DIR / t_wk DIR — wait (20 s) for the line `sync s` / a key
    # kbCtrlC event in the case's out (then the file q: the writer quits)
    t_wl() { local i l; for (( i = 0; i < 400; i++ )); do while IFS= read -r l; do [[ $l == $2 ]] && return 0; done < "$1/out"; sleep 0.05; done 2>/dev/null; return 1; }
    t_ws() { t_wl "$1" "sync${T}s"; }
    t_wk() { t_wl "$1" "key${T}*${T}kbCtrlC${T}*"; : > "$1/q"; }
    # t_rep CASE — the case's typescript has MSG-DURING-UI exactly once
    # (T_NM: the count), after the restore (?1049l) and none after it
    t_rep() {
        local ts t pre post
        fvp_ts "$1"; ts=$REPLY
        t=${ts//MSG-DURING-UI/} pre=${ts%%MSG-DURING-UI*} post=${ts#*MSG-DURING-UI}
        T_NM=$(( (${#ts} - ${#t}) / 13 ))
        [[ $T_NM == 1 && $pre == *$'\e[?1049l'* && $post != *$'\e[?1049l'* ]]
    }
    DW="dialog${T}d1${T}10${T}2${T}30${T}8${T}One"
    # (the sourced cases: say → MSG-DURING-UI on stderr; boom → an
    # arithmetic error, the net; stderr the tty, so the typescript has it)
    SAY="kk.uses fv.serve || exit 91
t_say() { case \${__FVS_F[0]} in say) printf 'MSG-DURING-UI\n' >&2 ;; boom) local x; x=\$(( 1 / 0 )) ;; *) return 1 ;; esac; return 0; }
__FVS_XCMD=t_say
exec 2>/dev/tty"
    printf '%s\n' "$DW" "show${T}d1" say "sync${T}s" quit > "$TMP/buf.cmds"
    fvsv_pty_case buf "$SAY
source \"\$F\" < '$TMP/buf.cmds' > \"\$D/out\""
    fvsv_pty_run buf
    printf '%s\n' "$DW" "show${T}d1" say "sync${T}s" boom > "$TMP/net.cmds"
    fvsv_pty_case net "$SAY
source \"\$F\" < '$TMP/net.cmds' > \"\$D/out\""
    fvsv_pty_run net
    fvsv_pty_case term "$SAY
source \"\$F\" < <(fvsv_held '$DW' 'show${T}d1' say 'sync${T}s') > \"\$D/out\""
    fvsv_pty_run term call:t_ws sig:TERM
    fvsv_pty_case cc "exec \"\$B\" \"\$F\" < <(fvsv_held '$DW' 'show${T}d1' 'sync${T}s') > \"\$D/out\""
    fvsv_pty_run cc call:t_ws 'type:\x03'
    fvsv_pty_case cck "kk.uses fv.serve || exit 91
trap 'echo callertrap' INT
__FVS_IFD=0 __FVS_OFD=1
fv.serve.main --fv-ctrl-c key < <(fvsv_held '$DW' 'show${T}d1' 'sync${T}s') > \"\$D/out\"
r=\$?
trap -p INT > \"\$D/trapint\"
printf '%s' \"\$r\" > \"\$D/mrc\""
    fvsv_pty_run cck call:t_ws 'type:\x03' call:t_wk
    LC_ALL=C
    # 1: the buffer
    fvp_file buf rc; rc=$REPLY; lines "$FVP_ROOT/buf/out"
    kt_test_start "${PTYT[0]}"
    if [[ $rc == 0 && $R_OUT == *'|bye⇥quit' ]] && t_rep buf && fvsv_pty_ok buf; then kt_test_pass ok
    else kt_test_fail "rc $rc out [$R_OUT] msg count $T_NM $REPLY"; fi
    # 2: the net
    fvp_file net rc; rc=$REPLY; lines "$FVP_ROOT/net/out"
    kt_test_start "${PTYT[1]}"
    if [[ $rc == 70 && $R_OUT == 'hello⇥fvserve⇥1⇥100⇥30|'*'sync⇥s|error⇥0⇥internal⇥'*'|bye⇥error' ]] && t_rep net && fvsv_pty_ok net; then kt_test_pass ok
    else kt_test_fail "rc $rc out [$R_OUT] msg count $T_NM $REPLY"; fi
    # 3: SIGTERM
    fvp_file term rc; rc=$REPLY; lines "$FVP_ROOT/term/out"
    kt_test_start "${PTYT[2]}"
    if [[ $rc == 143 && $R_OUT == *'|sync⇥s|bye⇥signal' ]] && t_rep term && fvsv_pty_ok term; then kt_test_pass ok
    else kt_test_fail "rc $rc out [$R_OUT] msg count $T_NM $REPLY"; fi
    # 4: Ctrl+C
    fvp_file cc rc; rc=$REPLY; lines "$FVP_ROOT/cc/out"
    kt_test_start "${PTYT[3]}"
    if [[ $rc == 130 && $R_OUT == *'|sync⇥s|bye⇥signal' ]] && fvsv_pty_ok cc; then kt_test_pass ok
    else kt_test_fail "rc $rc out [$R_OUT] $REPLY"; fi
    # 5: --fv-ctrl-c key
    fvp_file cck rc; rc=$REPLY; fvp_file cck mrc; mrc=$REPLY; fvp_file cck trapint; ti=$REPLY
    lines "$FVP_ROOT/cck/out"
    nk=0
    while IFS= read -r l; do if [[ $l == key${T}*${T}kbCtrlC${T}* ]]; then nk=$(( nk + 1 )); fi; done < "$FVP_ROOT/cck/out"
    kt_test_start "${PTYT[4]}"
    if [[ $rc == 0 && $mrc == 0 && $nk == 1 && $ti == "trap -- 'echo callertrap' SIGINT" && $R_OUT == *'|sync⇥s|key⇥'*'|bye⇥quit' ]] && fvsv_pty_ok cck; then kt_test_pass ok
    else kt_test_fail "rc $rc main $mrc keys $nk (want 1) INT trap [$ti] out [$R_OUT] $REPLY"; fi
    unset LC_ALL
    kt_test_start "${PTYT[5]}"
    bad=''
    for n in buf net term cc cck; do
        if [[ -s $FVP_ROOT/$n/surv || -e $FVP_ROOT/$n/survivors ]]; then bad+=" $n:[$(cat "$FVP_ROOT/$n/surv" "$FVP_ROOT/$n/survivors" 2>/dev/null)]"; fi
    done
    if [[ -z $bad ]]; then kt_test_pass ok; else kt_test_fail "$bad"; fi
fi

kt_test_log "006_Lifetime.sh completed"
