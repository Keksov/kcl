#!/usr/bin/env bash
# 007_Loop.sh - the loop with two inputs (P5_DESIGN.md §4, stage 5a-2): a
# headless session in this shell (fv.serve.main) over command files, with
# the test hooks of fvserve_testlib.sh (the test-only commands note /
# texec / tmodal / twin / tbounds / tput / tmenu, the keys by press (5a-4);
# `ev` / `evc` for what the application's HandleEvent gets, an unhandled
# key / command also as its `key` / `command` event (5a-4);
# `loop KIND OWN DEPTH` when the loop that drains changes):
#   * the session: hello first, replies in order, `bye quit` / `bye eof` /
#     `bye error` (rc 2) last; the options refused with rc 255 (--fv-idle
#     below 0.01 too); the end of input latched outside fv.keyboard's end
#     of keys, an event source failing: a session error;
#   * the critic's probes (design review, H2), adapted to 5a-2's commands:
#     q.cmds (quit inside an exec: `result … cmCancel`, `bye`, the lines
#     after quit not run), q2.cmds (quit, the lines after it not run),
#     dup.cmds (keys and two execs in order), stdin's end inside an exec;
#   * quiescence (P5-5): a command waits for the injected keys and for a
#     pending FV event (PutEvent) — `evc` before the next command's reply;
#     a command set change is broadcast before the next command / sync;
#   * quit unwinds nested execs, the inner first; nothing is read after quit
#     (the fd's offset);
#   * the loop rule (P5-15, §4.5): the loop detection's cases (the server's
#     loops at depth 1 / 2 / 3, a modal a handler runs — also inside a
#     server exec —, a menu box, a drag by keys, a mouse tracking loop); in
#     a foreign loop the foreign-loop verbs run (sync, press), another waits
#     (`blocked SEQ VERB LOOP` once, over many wakes, the timeout not 0),
#     runs after the loop; a quit behind it ends the session (each line
#     scanned once); stdin's end with a blocked head ends it (`bye eof`);
#     no key input with a blocked head: a blocking read of stdin;
#   * the poll: a partial line kept across polls (MORE set, then the line
#     whole), a line read sets LAST; a 1000-line flood read in slices with
#     the keys served between them (the budget lowered: deterministic) and
#     with the budget 20 / 120 ms (stdin open, a quit once all ran: every
#     reply in order, every key served, whatever the runner's speed);
#   * the adaptive timeout (a test clock, as fv.drivers' __FV_DR_NOW): 0.05
#     while there was input in the last 2 s, 0.25 after, back at a key.

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fvserve_testlib.sh"
fvsv_init "$(basename "$0" .sh)" "$@"

TMP=$FVW_TMP
T=$'\t'
H='hello⇥fvserve⇥1⇥80⇥24'
L1='loop⇥server⇥1⇥1'
# the events (5a-4) the cases below cause: KF<N> = kbF<N> no view took (no
# server window), C<CMD> = a command nobody handled
KF2='key⇥\-⇥\-⇥kbF2⇥\-' KF3='key⇥\-⇥\-⇥kbF3⇥\-' KF4='key⇥\-⇥\-⇥kbF4⇥\-' KF5='key⇥\-⇥\-⇥kbF5⇥\-'
CFOO='command⇥\-⇥cmFoo⇥\-' CONE='command⇥\-⇥cmOne⇥\-'

# lines LINE... — the command file $TMP/c.cmds
lines() { printf '%s\n' "$@" > "$TMP/c.cmds"; }
# case_ TITLE WANT LINE... — one session over LINE..., FVSV_OUT == WANT
case_() {
    local t=$1 w=$2
    shift 2
    lines "$@"
    fvsv_main "$TMP/c.cmds"
    fvsv_check "$t" "$w"
}
# held LINE... — stdin held open after LINE... (a process substitution
# that sleeps; killed by unheld), its fd in HFD once the lines are there
HFD='' HPID=''
held() {
    local i
    # (the writer marks the end of its write: waiting for the first byte only
    # let a slow runner read the lines in parts — extra 0 timeouts)
    rm -f "$TMP/held.done"
    exec {HFD}< <(if (( $# )); then printf '%s\n' "$@"; fi; : > "$TMP/held.done"; exec sleep 5)
    HPID=$!
    if (( $# )); then
        for (( i = 0; i < 500; i++ )); do [[ -e $TMP/held.done ]] && break; sleep 0.01; done
    fi
}
unheld() {
    exec {HFD}<&-
    kill "$HPID" 2>/dev/null
    HFD='' HPID=''
}
t_quit() { __FVS_QUIT=quit; }
TICKS=()
t_tick() { __FVS_NOW=${TICKS[0]}; TICKS=("${TICKS[@]:1}"); }

fvsv_hooks on

kt_test_section "007: the session"
case_ "hello first, the replies in order, bye quit last (rc 0)" "$H|$L1|sync⇥a|$H|error⇥3⇥unknown-command⇥bogus|bye⇥quit" \
    "sync${T}a" hello bogus quit "sync${T}after"
kt_test_start "rc 0 after quit"
if (( FVSV_RC == 0 )); then kt_test_pass ok; else kt_test_fail "rc $FVSV_RC"; fi
case_ "stdin's end: the queued lines run, then bye eof" "$H|$L1|sync⇥a|sync⇥b|bye⇥eof" "sync${T}a" "sync${T}b"
case_ "a hello version mismatch: error, bye error (a session error), the rest not run" \
    "$H|$L1|sync⇥a|error⇥2⇥version⇥server speaks 1|bye⇥error" "sync${T}a" "hello${T}2" "sync${T}b"
kt_test_start "the session error's rc is 2"
if (( FVSV_RC == 2 )); then kt_test_pass ok; else kt_test_fail "rc $FVSV_RC"; fi
kt_test_start "the options: unknown, a missing value, a bad size, a bad --fv-idle (below 0.01 too: the idle loop would spin), an unreadable key file -> 255, one line each, no session"
lines quit
out=''
for o in '--bogus' '--fv-size' '--fv-size 80' '--fv-size 0x24' '--fv-size 80x24x2' '--fv-idle 0.05' '--fv-idle .5,1' \
    '--fv-idle 0.0000001,1' '--fv-idle 1,2,3' '--fv-idle 0,0' '--fv-idle 0.05,0.009' '--fv-idle 0.009999,1' \
    '--fv-idle 0.00,1' "--fv-keys $TMP/none/keys"; do
    read -r -a a <<< "$o"
    rc=0
    fv.serve.main "${a[@]}" < "$TMP/c.cmds" > "$TMP/o.ev" 2> "$TMP/o.err" || rc=$?
    mapfile -t e < "$TMP/o.err"
    [[ $rc == 255 && ${#e[@]} == 1 && ${e[0]} == 'fvserve: '* && ! -s $TMP/o.ev ]] || out+=" [$o: rc $rc, ${#e[@]} lines: ${e[*]}]"
done
if [[ -z $out ]]; then kt_test_pass ok; else kt_test_fail "$out"; fi
kt_test_start "an event fd that is not digits (it is an unquoted redirect target, bash 5.1) -> 255, no session"
rc=0
__FVS_OFD='1 2'
fv.serve.main --fv-headless < "$TMP/c.cmds" > "$TMP/o.ev" 2> "$TMP/o.err" || rc=$?
__FVS_OFD=1
mapfile -t e < "$TMP/o.err"
if [[ $rc == 255 && ${#e[@]} == 1 && ${e[0]} == "fvserve: the event fd '1 2' is not a number" && ! -s $TMP/o.ev ]]; then kt_test_pass ok; else kt_test_fail "rc $rc: ${e[*]}"; fi

kt_test_section "007: the critic's probes (H2), adapted"
case_ "q.cmds: quit inside an exec -> result cmCancel, bye quit; the lines after quit not run" \
    "$H|$L1|loop⇥server⇥1⇥2|result⇥d1⇥cmCancel|bye⇥quit" "texec${T}d1" quit "note${T}after" "sync${T}afterquit"
case_ "q2.cmds: quit, the lines after it not run" "$H|$L1|bye⇥quit" quit "note${T}x" "sync${T}afterquit"
case_ "dup.cmds: a key, then two execs each ended by a key, then sync: each in its turn" \
    "$H|$L1|ev⇥kbF5|$KF5|loop⇥server⇥1⇥2|result⇥d1⇥cmCancel|result⇥d2⇥cmCancel|sync⇥s1|bye⇥quit" \
    "press${T}kbF5" "texec${T}d1" "press${T}kbEsc" "texec${T}d2" "press${T}kbEsc" "sync${T}s1" quit
case_ "eof.cmds: stdin's end inside an exec -> result cmCancel, bye eof" \
    "$H|$L1|loop⇥server⇥1⇥2|result⇥d1⇥cmCancel|bye⇥eof" "texec${T}d1"

kt_test_section "007: quiescence (P5-5)"
case_ "an injected key is dispatched before the next command runs (an unhandled key: its key event first)" "$H|$L1|ev⇥kbF2|$KF2|ev⇥kbF3|$KF3|note⇥x|bye⇥quit" \
    "press${T}kbF2${T}kbF3" "note${T}x" quit
case_ "a pending FV event (PutEvent) is dispatched before the next command runs (unhandled: its command event first)" "$H|$L1|evc⇥cmFoo|$CFOO|note⇥x|bye⇥quit" \
    "tput${T}cmFoo" "note${T}x" quit
case_ "a command set change (Idle's cmCommandSetChanged) is broadcast before the next command and before sync's frame" \
    "$H|$L1|sync⇥s|state⇥w⇥disabled=1⇥csc=0|bye⇥quit" "tbtn${T}w" "tdis${T}cmFoo" "sync${T}s" "tstate${T}w" quit

kt_test_section "007: quit and the end of input (P5-11)"
case_ "quit inside nested execs: the inner result first, then the outer, then bye" \
    "$H|$L1|loop⇥server⇥1⇥2|loop⇥server⇥1⇥3|result⇥d2⇥cmCancel|result⇥d1⇥cmCancel|bye⇥quit" \
    "texec${T}d1" "texec${T}d2" quit "note${T}x"
kt_test_start "nothing is read after quit: the poll read one slice (16 lines), the next line is still unread"
{
    printf 'sync\ta\nquit\n'
    for i in $(seq 1 30); do printf 'sync\tL%d\n' "$i"; done
} > "$TMP/q30.cmds"
exec {qfd}< "$TMP/q30.cmds"
__FVS_BUDGET=0
fvsv_main "&$qfd"
__FVS_BUDGET=20000
IFS= read -r -u "$qfd" next || next='(none)'
exec {qfd}<&-
if [[ $FVSV_OUT == "$H|$L1|sync⇥a|bye⇥quit" && $next == "sync${T}L15" ]]; then kt_test_pass "next [$next]"; else kt_test_fail "out [$FVSV_OUT] next [$next]"; fi
kt_test_start "the end of input latched by someone else (not fv.keyboard's end of keys), an event source failing (rc 2): a session error, bye error, rc 2"
held "tlatch"
fva_events nothing nothing
fvsv_main "&$HFD"
o1="$FVSV_OUT rc $FVSV_RC"
unheld
held
fva_events 'fail 2'
fvsv_main "&$HFD"
o2="$FVSV_OUT rc $FVSV_RC"
fva_noevents
unheld
if [[ $o1 == "$H|$L1|error⇥0⇥terminal⇥the event source ended (rc 1)|bye⇥error rc 2" \
    && $o2 == "$H|$L1|error⇥0⇥terminal⇥the event source ended (rc 2)|bye⇥error rc 2" ]]; then
    kt_test_pass ok
else
    kt_test_fail "[$o1] [$o2]"
fi

kt_test_section "007: the loop rule (P5-15, §4.5)"
case_ "the server's loops: depth 1, 2, 3 (texec in texec), each own; back to 2 after the inner ends" \
    "$H|$L1|loop⇥server⇥1⇥2|loop⇥server⇥1⇥3|sync⇥s|result⇥d2⇥cmCancel|loop⇥server⇥1⇥2|result⇥d1⇥cmCancel|note⇥end|bye⇥quit" \
    "texec${T}d1" "texec${T}d2" "sync${T}s" "press${T}kbEsc" "press${T}kbEsc" "note${T}end" quit
case_ "a modal a handler runs (not on the exec stack): foreign 'modal'; sync and press run there, note after it" \
    "$H|$L1|loop⇥modal⇥0⇥1|sync⇥a|result⇥d1⇥cmCancel|note⇥after|bye⇥quit" \
    "tmodal${T}d1" "sync${T}a" "press${T}kbEsc" "note${T}after" quit
case_ "a modal a handler runs: note waits, a quit behind it ends the session (the modal ends with cmCancel)" \
    "$H|$L1|loop⇥modal⇥0⇥1|result⇥d1⇥cmCancel|bye⇥quit" "tmodal${T}d1" "note${T}x" quit
case_ "a handler's modal inside a server exec (3 frames, stack 2): 'modal'; sync runs there, note after it in the exec" \
    "$H|$L1|loop⇥server⇥1⇥2|loop⇥modal⇥0⇥2|sync⇥a|result⇥d2⇥cmCancel|note⇥in-d1|loop⇥server⇥1⇥2|result⇥d1⇥cmCancel|note⇥app|bye⇥quit" \
    "texec${T}d1" "tmodal${T}d2" "sync${T}a" "press${T}kbEsc" "note${T}in-d1" "press${T}kbEsc" "note${T}app" quit
case_ "a handler's modal inside a server exec: note blocked there, stdin's end -> both end (inner first), bye eof" \
    "$H|$L1|loop⇥server⇥1⇥2|loop⇥modal⇥0⇥2|blocked⇥3⇥note⇥modal|result⇥d2⇥cmCancel|result⇥d1⇥cmCancel|bye⇥eof" \
    "texec${T}d1" "tmodal${T}d2" "note${T}x" "press${T}kbEsc"
case_ "a mouse tracking loop a command runs: 'mouse'; sync inside; a quit behind a blocked note ends it" \
    "$H|$L1|loop⇥mouse⇥0⇥1|sync⇥m|mouse-done⇥evNothing|bye⇥quit" tmouse "sync${T}m" "note${T}x" quit
case_ "a mouse tracking loop: note blocked (once), stdin's end with a blocked head -> bye eof" \
    "$H|$L1|loop⇥mouse⇥0⇥1|blocked⇥2⇥note⇥mouse|mouse-done⇥evNothing|bye⇥eof" tmouse "note${T}x"
fvsv_status on
case_ "a menu box (F10 -> the bar): 'menu'; sync runs inside; Enter Enter chooses One; its command comes before the next reply" \
    "$H|$L1|ev⇥kbF10|evc⇥cmMenu|loop⇥menu⇥0⇥1|sync⇥in-menu|$L1|evc⇥cmOne|$CONE|note⇥after|bye⇥quit" \
    tmenu "press${T}kbF10" "sync${T}in-menu" "press${T}kbEnter${T}kbEnter" "note${T}after" quit
case_ "a menu box: note blocked (once), stdin's end with a blocked head -> bye eof" \
    "$H|$L1|ev⇥kbF10|evc⇥cmMenu|loop⇥menu⇥0⇥1|blocked⇥3⇥note⇥menu|bye⇥eof" \
    tmenu "press${T}kbF10" "note${T}x" "sync${T}y" "press${T}kbEsc"
case_ "a menu box: a quit behind a blocked head ends the session at once (the lines before it dropped)" \
    "$H|$L1|ev⇥kbF10|evc⇥cmMenu|loop⇥menu⇥0⇥1|bye⇥quit" tmenu "press${T}kbF10" "note${T}x" "sync${T}y" quit "note${T}z"
case_ "a drag by keys (Ctrl+F5 -> cmResize -> dragView): 'drag'; sync inside; the arrows move the window; then own again" \
    "$H|$L1|bounds⇥w1⇥10 3 50 15|ev⇥kbCtrlF5|evc⇥cmResize|loop⇥drag⇥0⇥1|sync⇥in-drag|$L1|bounds⇥w1⇥8 3 48 15|bye⇥quit" \
    "twin${T}w1" "tbounds${T}w1" "press${T}kbCtrlF5" "sync${T}in-drag" "press${T}kbLeft${T}kbLeft${T}kbEnter" "tbounds${T}w1" quit
case_ "a drag by keys: twin blocked (once), the key behind it never runs, stdin's end -> bye eof" \
    "$H|$L1|ev⇥kbCtrlF5|evc⇥cmResize|loop⇥drag⇥0⇥1|blocked⇥3⇥twin⇥drag|bye⇥eof" \
    "twin${T}w1" "press${T}kbCtrlF5" "twin${T}w2" "press${T}kbEnter"

kt_test_start "a blocked head over many wakes (stdin open): blocked once, the timeout stays 0.05 (no spin), the line runs after the menu"
held tmenu "press${T}kbF10" "note${T}x"
__FVS_NOW=1000.000000
fva_events nothing nothing nothing 'key kbEsc' 'run t_quit' nothing
fvsv_main "&$HFD"
to=$FVA_TO
fva_noevents
__FVS_NOW=''
unheld
# (the two 0s: TProgram reading a pending event — the status line's cmMenu,
# then the menu's own — through the driver with 0: no wait. Every wait with
# the head blocked is 0.05)
if [[ $FVSV_OUT == "$H|$L1|ev⇥kbF10|evc⇥cmMenu|loop⇥menu⇥0⇥1|blocked⇥3⇥note⇥menu|$L1|note⇥x|bye⇥quit" && $to == '0/0/0.05/0.05/0.05/0.05/0.05/' ]]; then
    kt_test_pass "timeouts $to"
else
    kt_test_fail "out [$FVSV_OUT] timeouts [$to]"
fi
kt_test_start "the quit scan behind a blocked head: each line once (the mark QS at the tail), a quit read later still found"
fv.serve._reset
__FVS_Q=("note${T}x" "set${T}w${T}v" "set${T}w${T}v") __FVS_QT=3
fv.serve._drain 0 menu > "$TMP/scan.ev"
r1="$__FVS_QS $__FVS_HB ${__FVS_QUIT:--}"
__FVS_Q[3]=quit __FVS_QT=4
fv.serve._drain 0 menu > "$TMP/scan.ev"
r2="$__FVS_QS ${__FVS_QUIT:--}"
fv.serve._reset
if [[ "$r1|$r2" == '3 1 -|3 quit' ]]; then kt_test_pass ok; else kt_test_fail "[$r1] [$r2]"; fi
kt_test_start "no key input (the keys at their end) and a blocked head: the wait is a blocking read of stdin (a few polls, no spin), the quit written 0.3 s later ends it"
NPOLL=0
src=$(declare -f fv.serve._poll)
eval "__t_poll${src#fv.serve._poll}"
fv.serve._poll() { NPOLL=$(( NPOLL + 1 )); __t_poll "$@"; }
exec {HFD}< <(printf '%s\n' tmenu "press${T}kbF10" "note${T}x"; sleep 0.3; printf 'quit\n'; exec sleep 5)
HPID=$!
fvsv_main "&$HFD"
unheld
eval "fv.serve._poll${src#fv.serve._poll}"
unset -f __t_poll
if [[ $FVSV_OUT == "$H|$L1|ev⇥kbF10|evc⇥cmMenu|loop⇥menu⇥0⇥1|blocked⇥3⇥note⇥menu|bye⇥quit" ]] && (( NPOLL <= 12 )); then
    kt_test_pass "$NPOLL polls"
else
    kt_test_fail "out [$FVSV_OUT] $NPOLL polls"
fi
fvsv_status off

kt_test_section "007: the poll (§4.2, M1)"
# t_partial — (stdin: the writer's pipe) polls until two lines are queued,
# each new state recorded: "more=M qt=N part=[PART];"
t_partial() {
    local i r rec='' last=''
    fv.serve._reset
    for (( i = 0; i < 300 && __FVS_QT < 2 && ! __FVS_EOF; i++ )); do
        fv.serve._poll
        r="more=$__FVS_MORE qt=$__FVS_QT part=[${__FVS_PART//$T/⇥}]"
        if [[ $r != "$last" ]]; then rec+="$r;"; last=$r; fi
        sleep 0.02
    done
    printf '%s\n' "$rec" "${__FVS_Q[0]-}" "${__FVS_Q[1]-}"
}
kt_test_start "a line written in two parts 0.4 s apart: the part kept across polls (MORE set by the read that timed out, then clear), then the whole line"
{ printf 'sync\tpa'; sleep 0.4; printf 'rt\nsync\tq\n'; } | t_partial > "$TMP/part.out"
mapfile -t p < "$TMP/part.out"
if [[ ${p[0]} == *'more=1 qt=0 part=[sync⇥pa];more=0 qt=0 part=[sync⇥pa];'* && ${p[0]} == *'qt=2 part=[];' \
    && ${p[1]} == "sync${T}part" && ${p[2]} == "sync${T}q" ]]; then
    kt_test_pass "${p[0]}"
else
    kt_test_fail "${p[*]//$T/⇥}"
fi

kt_test_start "a line read sets LAST (the clock), lines read in order"
printf 'sync\ta\nsync\tb\n' > "$TMP/l.cmds"
fv.serve._reset
__FVS_NOW=5000.000000
fv.serve._poll < "$TMP/l.cmds"
__FVS_NOW=''
if [[ "$__FVS_LAST $__FVS_QT ${__FVS_Q[0]} ${__FVS_Q[1]}" == "5000000000 2 sync${T}a sync${T}b" ]]; then kt_test_pass ok; else kt_test_fail "$__FVS_LAST $__FVS_QT"; fi
fv.serve._reset

{ for i in $(seq 1 1000); do printf 'sync\t%d\n' "$i"; done; } > "$TMP/flood.cmds"
want="$H|$L1"
for i in $(seq 1 1000); do
    want+="|sync⇥$i"
    case $i in 16) want+="|ev⇥kbF2|$KF2" ;; 32) want+="|ev⇥kbF3|$KF3" ;; 48) want+="|ev⇥kbF4|$KF4" ;; esac
done
want+='|bye⇥eof'
kt_test_start "a 1000-line flood, the budget 0: read in slices of 16 lines, a key served after each slice, the read not waiting (timeout 0)"
fva_events 'key kbF2' 'key kbF3' 'key kbF4'
__FVS_BUDGET=0
fvsv_main "$TMP/flood.cmds"
__FVS_BUDGET=20000
to=$FVA_TO
fva_noevents
if [[ $FVSV_OUT == "$want" && $to == '0/0/0/0/' ]]; then kt_test_pass "${#FVSV_EV[@]} lines, timeouts $to"; else kt_test_fail "${#FVSV_EV[@]} lines, timeouts [$to], first diff near [${FVSV_OUT:0:300}]"; fi
# (the real budget: how many slices the flood takes depends on the runner's
# speed, so stdin stays open — its end can not come before the keys — and
# the session ends by a quit once every line ran: t_qdone)
t_qdone() {
    if (( __FVS_SEQ >= 1000 && __FVS_QH >= __FVS_QT )); then __FVS_QUIT=quit; else FVA_Q=(nothing 'run t_qdone' "${FVA_Q[@]}"); fi
}
mapfile -t flood < "$TMP/flood.cmds"
w=${want//"|ev⇥kbF2|$KF2"/} w=${w//"|ev⇥kbF3|$KF3"/} w=${w//"|ev⇥kbF4|$KF4"/} w=${w%'|bye⇥eof'}'|bye⇥quit'
for b in 20000 120000; do
    kt_test_start "the same flood with the budget $(( b / 1000 )) ms (stdin open): every reply in order, every key served, bye quit"
    held "${flood[@]}"
    fva_events 'key kbF2' 'key kbF3' 'key kbF4' 'run t_qdone'
    __FVS_BUDGET=$b
    fvsv_main "&$HFD"
    __FVS_BUDGET=20000
    fva_noevents
    unheld
    got=${FVSV_OUT//"|ev⇥kbF2|$KF2"/} got=${got//"|ev⇥kbF3|$KF3"/} got=${got//"|ev⇥kbF4|$KF4"/}
    if [[ $got == "$w" && $FVSV_OUT == *"|ev⇥kbF2|$KF2|"*"|ev⇥kbF3|$KF3|"*"|ev⇥kbF4|$KF4|"* ]]; then
        kt_test_pass "${#FVSV_EV[@]} lines"
    else
        i=0
        while (( i < ${#got} )) && [[ ${got:i:1} == "${w:i:1}" ]]; do i=$(( i + 1 )); done
        kt_test_fail "${#FVSV_EV[@]} lines; keys: ${FVSV_OUT//[!F]/}; got/want from char $i: [${got:i:60}] [${w:i:60}]"
    fi
done

kt_test_section "007: the adaptive timeout (P5-3)"
kt_test_start "0.05 at the start and 1.9 s later, 0.25 after 2.1 s of quiet, 0.05 after a key, 0.25 again 2.1 s later"
held
__FVS_NOW=1000.000000
TICKS=(1001.900000 1002.100000 1004.200000)
fva_events 'run t_tick' nothing 'run t_tick' nothing 'key kbF2' 'run t_tick' nothing 'run t_quit' nothing
fvsv_main "&$HFD"
to=$FVA_TO
fva_noevents
__FVS_NOW=''
unheld
if [[ $to == '0.05/0.05/0.25/0.05/0.25/' && $FVSV_OUT == "$H|$L1|ev⇥kbF2|$KF2|bye⇥quit" ]]; then kt_test_pass "timeouts $to"; else kt_test_fail "timeouts [$to] out [$FVSV_OUT]"; fi
kt_test_start "--fv-idle ACTIVE,QUIET sets both"
held
__FVS_NOW=1000.000000
TICKS=(1003.000000)
fva_events 'run t_tick' nothing 'run t_quit' nothing
fvsv_main "&$HFD" --fv-idle 0.02,0.5
to=$FVA_TO
fva_noevents
__FVS_NOW=''
unheld
if [[ $to == '0.02/0.5/' ]]; then kt_test_pass "timeouts $to"; else kt_test_fail "timeouts [$to]"; fi

fvsv_hooks off
kt_test_log "007_Loop.sh completed"
