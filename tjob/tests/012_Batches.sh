#!/usr/bin/env bash
# Batches - a batch's environment, chained batches, the wait by pid (a trapped signal, a
# status bash lost, the watchdog's USR1), failing batches and messages, polls that never fork.
# FM_TJOB_FILE=FILE: that copy of the unit (tj_testlib.sh).

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/tj_testlib.sh"
tj_init "$0" "$@"
tj_tools

kt_test_section "012: the tools' environment (S9 S10 S11)"
t_clean
printf 'LEAK\n' > "$TMP/stdin.txt"
exec {XFD}<"$TMP/stdin.txt"
tj_new
for b in 0 1 2; do tjob.add -- "${F[@]}" "env:$R/env$b" p:"line $b\\n"; done
LC_ALL=${U8:-C} MSYS=winsymlinks:lnk CYGWIN=winsymlinks:lnk tj_run < "$TMP/stdin.txt"; rc=$?
WFD=${__TJ_JOB[wfd]}
exec {XFD}<&-
SB=unset SBN=1
if [[ $OSTYPE != darwin* ]] && type -P stdbuf >/dev/null; then SB=L; fi
if [[ $OSTYPE == linux* && $(stdbuf --version 2>/dev/null) == *uutils* ]]; then SBN=2; fi
bad=''
for b in 0 1 2; do
    t_env "$R/env$b"
    if ! [[ ${E[0]-} == C && ${E[1]-} == winsymlinks:nativestrict && ${E[2]-} == winsymlinks:nativestrict && ${E[3]-} == "$SB" && ${E[4]-} == 1: ]]; then bad+=" [$b: ${E[*]-}]"; fi
    if [[ -n ${E[5]-} ]] && [[ ${E[5]} == *" $XFD "* || ( -n $WFD && ${E[5]} == *" $WFD "* ) ]]; then bad+=" [$b fds:${E[5]}]"; fi
done
kt_test_start "every batch: LC_ALL=C, MSYS / CYGWIN winsymlinks:nativestrict, stdin /dev/null (this shell's was a file), stdbuf ${SB/unset/none}, no fd of this shell's (wfd $WFD, $XFD)"
if [[ $rc == 0 && -z $bad ]]; then kt_test_pass "fds [${E[5]-no /proc}]"; else kt_test_fail "rc $rc$bad"; fi
ok "stdbuf detected once (__TJ_SB $([[ $SB == L ]] && echo "$SBN" || echo 0))" '[[ $__TJ_SB == $([[ $SB == L ]] && echo "$SBN" || echo 0) ]]' "$__TJ_SB"
tj_end

kt_test_section "012: which stdbuf is used; nothing is left in TMPDIR"
SB1=$__TJ_SB OS1=$OSTYPE SBL1=${__TJ_SBL-} TD1=${TMPDIR-}
mkdir -p -- "$TMP/sb" "$TMP/td"
# a stdbuf that says $SAYS; called for a tool it leaves a folder in $TMPDIR, as that of uutils does, with
# its library (or has that in $LIBDIR, as on Ubuntu), and says what the tool would have in its environment
{ printf '#!%s\n' "$BASH"; cat <<'EOF'
if [[ $1 == --version ]]; then printf 'v' >> "$ASKED"; printf '%s\n' "$SAYS"; exit 0; fi
printf 'c' >> "$ASKED"
d=$TMPDIR/.tmpAbC123; mkdir -p "$d"; d=${LIBDIR:-$d}; mkdir -p "$d"; printf lib > "$d/libstdbuf.so"
printf 'A=b\nLD_PRELOAD=/x.so:%s\n_STDBUF_O=L\n' "$d/libstdbuf.so"
EOF
} > "$TMP/sb/stdbuf"
chmod +x "$TMP/sb/stdbuf"
export ASKED=$TMP/sb/asked SAYS LIBDIR TMPDIR=$TMP/td
UU='stdbuf (uutils coreutils) 0.10.0'
# sbon OS SAYS LIBDIR - REPLY = what the stdbuf was called for, __TJ_SB, what is in TMPDIR
sbon() {
    SAYS=$2 LIBDIR=$3
    : > "$ASKED"
    OSTYPE=$1
    PATH=$TMP/sb:$PATH tjob._sbon
    OSTYPE=$OS1
    REPLY="$(< "$ASKED") $__TJ_SB $(ls -A "$TMP/td")"
}
sbon linux-gnu 'stdbuf (GNU coreutils) 9.4' ''; ok "GNU's: used" '[[ $REPLY == "v 1 " ]]' "$REPLY"
sbon linux-musl '' ''; ok "one that says nothing: used" '[[ $REPLY == "v 1 " ]]' "$REPLY"
sbon freebsd14 "$UU" ''; ok "not on Linux: not asked, used" '[[ $REPLY == " 1 " ]]' "$REPLY"
sbon darwin25 "$UU" ''; ok "macOS: neither" '[[ $REPLY == " 0 " ]]' "$REPLY"
sbon linux-gnu "$UU" "$TMP/sb/lib"; ok "uutils' with its library in a place of its own: called once, nothing left, that library" '[[ $REPLY == "vc 2 " && $__TJ_SBL == "$TMP/sb/lib/libstdbuf.so" ]]' "$REPLY $__TJ_SBL"
sbon linux-gnu "$UU" ''
if [[ $__TJ_SB == 2 ]]; then
    ok "uutils' that leaves its library: called once, nothing left, the library open" \
        '[[ $REPLY == "vc 2 " && $__TJ_SBL == "/proc/$BASHPID/fd/"* && $(< "$__TJ_SBL") == lib ]]' "$REPLY $__TJ_SBL"
    i=${__TJ_SBL##*/}; exec {i}<&-
else ok "uutils' that leaves its library, no /proc here: not used, nothing left" '[[ $REPLY == "vc 0 " && $OS1 != linux* ]]' "$REPLY"; fi
unset -v ASKED SAYS LIBDIR
# (a library that is gone: asked for again)
__TJ_SB=$SB1 __TJ_SBL=/nowhere/lib.so
tj_new
for b in 0 1; do tjob.add -- "${F[@]}" "env:$R/sb$b" p:x; done
tj_run; rc=$?
tj_end
t_env "$R/sb1"
a=$(ls -A "$TMP/td")
ok "a job of two batches with the stdbuf that is here: its lines at once, the library found again, nothing in TMPDIR" \
    '[[ $rc == 0 && -z $a && $__TJ_SB == "$SB1" && ${E[3]-} == "$SB" && ( $SB1 != 2 || $__TJ_SBL == "$SBL1" || $__TJ_SBL == /proc/* ) ]]' "rc $rc [$a] $__TJ_SB $__TJ_SBL [${E[*]}]"
if [[ -n $TD1 ]]; then TMPDIR=$TD1; else unset -v TMPDIR; fi

kt_test_section "012: chained batches, wait by pid"
t_clean
tj_new
for b in 0 1 2 3; do jb p:"'f$b' -> 'S/f$b'\n"; done
t_go
kt_test_start "4 batches: each started in the poll the one before ended in (__TJ_ST[b] = __TJ_EN[b-1]), all status 0, 4 progress lines"
k=0
for b in 1 2 3; do if ! [[ ${__TJ_ST[b]-x} == "${__TJ_EN[b - 1]-y}" ]]; then k=1; fi; done
if [[ $RC == 0 && $k == 0 && "${TJOB_STATUS[*]}" == "0 0 0 0" && ${__TJ_JOB[n]} == 4 && ${__TJ_JOB[st]} == done ]]; then kt_test_pass "__TJ_ST ${__TJ_ST[*]} __TJ_EN ${__TJ_EN[*]} polls ${__TJ_JOB[polls]}"
else kt_test_fail "rc $RC __TJ_ST ${__TJ_ST[*]} __TJ_EN ${__TJ_EN[*]} TJOB_STATUS ${TJOB_STATUS[*]} n ${__TJ_JOB[n]}"; fi
tj_end
t_clean
U1=0
trap 'U1=$(( U1 + 1 ))' USR2
tj_new
jb close sleep:1 "sig:USR2:$BASHPID" sleep:0.6 exit:3
t_go
trap - USR2
ok "a trapped signal in the middle of the wait (the tool's output closed, then USR2 to this shell): waited again, the status 3" \
    '[[ $RC == 0 && $U1 == 1 && ${TJOB_STATUS[0]} == 3 && ${__TJ_JOB[fail]} == 1 ]]' "rc $RC usr 2 $U1 TJOB_STATUS ${TJOB_STATUS[*]}"
tj_end
t_clean
# (a trapped signal that comes while bash reaps the tool costs its status: the
# watchdog sends its USR1 only once the tool is gone)
WN=0
wait() { if [[ ${1-} == "${__TJ_JOB[pid]-}" ]]; then WN=$(( WN + 1 )); fi; builtin wait "$@"; }
tj_new; jb close sleep:1.2 exit:3; jb p:'y\n'
t_go
unset -f wait
ok "a tool that runs on 1.2 s after its output closed: one wait, no signal of the watchdog's in it, its status 3" \
    '[[ $RC == 0 && $WN == 2 && "${TJOB_STATUS[*]}" == "3 0" ]]' "rc $RC waits $WN (one a batch) TJOB_STATUS ${TJOB_STATUS[*]}"
tj_end
t_clean
# (bash's race cannot be had on demand: a `wait` that asks for another child,
# which outlives the test, blocks as the lost one does)
sleep 60 >/dev/null 2>&1 & LSP=$!
LOST=1
wait() { if [[ ${__TJ_JOB[b]} == 1 && ${1-} == "${__TJ_JOB[pid]}" ]]; then LOST=''; builtin wait "$LSP"; else builtin wait "$@"; fi; }
tj_new; jb p:'x\n'; jb exit:3; jb p:'y\n'
t0=$SECONDS; t_go; t1=$(( SECONDS - t0 ))
unset -f wait
kill "$LSP"; wait "$LSP" 2>/dev/null
ok "a status bash lost (its \`wait\` blocks while another child lives): the watchdog ends the wait, status 254, the next batch runs" \
    '[[ $RC == 0 && -z $LOST && "${TJOB_STATUS[*]}" == "0 254 0" && ${__TJ_JOB[fail]} == 1 && $t1 -lt 20 ]]' "rc $RC lost [$LOST] TJOB_STATUS ${TJOB_STATUS[*]} $t1 s"
tj_end
ok "… USR1 no longer trapped once the job is closed" '[[ -z $(trap -p USR1) ]]' "$(trap -p USR1)"
t_clean
# (USR1 right before the tool's end: the first wait ends by it, bash holds the status)
WN=0 WS=0
wait() {
    if [[ ${__TJ_JOB[b]} != 1 || ${1-} != "${__TJ_JOB[pid]}" ]]; then builtin wait "$@"; return; fi
    WN=$(( WN + 1 ))
    if (( WN == 1 )); then WS=0; builtin wait "$1" || WS=$?; __TJ_WK=1; return 158; fi
    return "$WS"
}
tj_new; jb p:'x\n'; jb exit:143; jb p:'y\n'
t_go
unset -f wait
ok "USR1 ends the wait and the tool is gone by then: waited once more, its own status (143: not taken for a wait that was ended)" \
    '[[ $RC == 0 && $WN == 2 && "${TJOB_STATUS[*]}" == "0 143 0" ]]' "rc $RC waits $WN TJOB_STATUS ${TJOB_STATUS[*]}"
tj_end
t_clean
# (no watchdog: the pipe to it is not made)
exec() { builtin exec {__tj_w}>&-; return 1; }
tjob._wdon
unset -f exec
ok "a watchdog that does not start: USR1 not left trapped" '[[ -z ${__TJ_JOB[wfd]} && -z $(trap -p USR1) ]]' "[${__TJ_JOB[wfd]}] $(trap -p USR1)"
kt_test_section "012: failing batches, messages"
# t_fail [-s] — the job of three: ok1, a failure (5), a marker
t_fail() { tj_new "$@"; jb p:'ok1\n'; jb p:'cp: cannot stat x\n' exit:5; jb "touch:$R/b3"; t_go; }
t_clean
t_fail; y=$REPLY
ok "without -s: the failed batch recorded (5), the next one run, rc 0, REPLY 1, the messages kept with their batches" \
    '[[ $RC == 0 && $y == 1 && "${TJOB_STATUS[*]}" == "0 5 0" && -e $R/b3 && "${TJOB_LINES[*]}" == "ok1 cp: cannot stat x" && "${TJOB_LINES_BATCH[*]}" == "0 1" ]]' \
    "rc $RC $y TJOB_STATUS ${TJOB_STATUS[*]} TJOB_LINES ${TJOB_LINES[*]} TJOB_LINES_BATCH ${TJOB_LINES_BATCH[*]}"
tj_end
t_clean
t_fail -s; y=$REPLY
ok "-s: stopped after the failed batch: rc 2, st stop, the third not run" '[[ $RC == 2 && $y == 1 && "${TJOB_STATUS[*]}" == "0 5" && ! -e $R/b3 && ${__TJ_JOB[st]} == stop ]]' "rc $RC TJOB_STATUS ${TJOB_STATUS[*]} st ${__TJ_JOB[st]}"
tj_run; rc=$?
ok "… tjob.run again: the batches left (the third), rc 0, the failure still counted" '[[ $rc == 0 && $REPLY == 1 && "${TJOB_STATUS[*]}" == "0 5 0" && -e $R/b3 ]]' "rc $rc $REPLY ${TJOB_STATUS[*]}"
tj_end
# both ways a batch can start (__TJ_SB forced; 1 only where stdbuf is: its own
# message names no tool on GNU, its status is 2 on FreeBSD — the runner's lookup
# comes first)
SB0=$__TJ_SB
for SBM in 0 1; do
    if (( SBM )) && { [[ $OSTYPE == darwin* ]] || ! type -P stdbuf >/dev/null; }; then
        kt_test_start "a tool not on PATH, stdbuf on"; kt_test_pass "SKIP: ENV no stdbuf here"; continue
    fi
    t_clean
    tj_new
    tjob.add -- "tj-no-such-tool-$NONCE" a
    jb p:'bad\x1b[31mmsg\tx\n'
    __TJ_SB=$SBM
    t_go
    __TJ_SB=$SB0
    ok "a tool not on PATH (__TJ_SB $SBM): 127, the message names it (the runner's own: nothing run); a message's control characters '?'" \
        '[[ $RC == 0 && "${TJOB_STATUS[*]}" == "127 0" && ${#TJOB_LINES[@]} == 2 && ${TJOB_LINES[0]} == "tj-no-such-tool-$NONCE: command not found" && ${TJOB_LINES[1]} == "bad?[31mmsg?x" ]]' \
        "rc $RC ${TJOB_STATUS[*]} TJOB_LINES [${TJOB_LINES[*]}]"
    tj_end
done
t_clean
__TJ_LMAX=3
tj_new
jb p:'m1\nm2\nm3\nm4\nm5\n'
t_go
__TJ_LMAX=1000
ok "at most __TJ_LMAX messages (3 of 5), JOB[lost] the rest (2)" '[[ ${#TJOB_LINES[@]} == 3 && ${__TJ_JOB[lost]} == 2 ]]' "${#TJOB_LINES[@]} ${__TJ_JOB[lost]}"
tj_end
tj_new
tjob.add -- -x; a=$?
tjob.add -- A=B x; b=$?
tjob.add --; e=$?
tj_end
tjob.add -- ft; f=$?
ok "tjob.add refuses: a TOOL with a leading '-' (an unknown option too) or '=', no TOOL, no open job (rc 2 each)" '[[ "$a$b$e$f" == 2222 ]]' "$a$b$e$f"
tj_run; a=$?
tj_new; b=$?
tj_new; c=$?
tj_end
ok "tjob.run without an open job: rc 3; tjob.new with one open: rc 1" '[[ $a$b$c == 301 ]]' "$a$b$c"
__TJ_JOB[tool]=cp
tjob._line "cp: cannot create 'a' -> 'b'"
tjob._line "'a' -> 'b'"
ok "a tool's message with an arrow (cp: … -> …) is a message, not progress" '[[ ${__TJ_JOB[n]} == 1 && ${#TJOB_LINES[@]} == 1 ]]' "${__TJ_JOB[n]} ${#TJOB_LINES[@]}"
tj_end
kt_test_section "012: the polls never fork (PATH without tools)"
# the batches' tools by absolute path (ft keeps its own PATH), env hashed (a
# batch's start looks it up: the one fork a poll may make); a command looked
# up in a poll is not found and logged by command_not_found_handle
t_clean
mkdir -p -- "$TMP/empty"
EV=$(type -P env)
: > "$R/cnf.log"
command_not_found_handle() { printf '%s\n' "$1" >> "$R/cnf.log"; return 127; }
tj_new
tjob.add -- "$BIN/ft" "nonce:$NONCE" p:"'a' -> 'b'\\n" sleep:0.4 p:"'c' -> 'd'\\n"
tjob.add -- "$BIN/ft" "nonce:$NONCE" p:"'e' -> 'f'\\n"
SB=$__TJ_SB P0=$PATH
__TJ_SB=0
PATH=$TMP/empty
hash -p "$EV" env
t_go
PATH=$P0
__TJ_SB=$SB
unset -f command_not_found_handle
ok "PATH an empty folder: both batches ran (chained), 3 progress lines, no message, and nothing was looked up on PATH" \
    '[[ $RC == 0 && "${TJOB_STATUS[*]}" == "0 0" && ${__TJ_JOB[n]} == 3 && ${#TJOB_LINES[@]} == 0 && ! -s $R/cnf.log && ${__TJ_ST[1]-x} == "${__TJ_EN[0]-y}" ]]' \
    "rc $RC TJOB_STATUS ${TJOB_STATUS[*]} n ${__TJ_JOB[n]} TJOB_LINES [${TJOB_LINES[*]-}] looked up [$(< "$R/cnf.log")]"
tj_end
kt_test_section "012: the watchdog and a wait that is over"
t_clean
# (the watchdog is told of a wait and, after it, that it is over; one that was not told would
# take the waited pid for one that ended under a wait that goes on, and send USR1 again and again)
tj_new
tjob._wdon
( exit 3 ) & wp=$!
a=0; tjob._wait "$wp" || a=$?
UW=0
trap 'UW=$(( UW + 1 ))' USR1
sleep 1.5
trap '__TJ_WK=1' USR1
ok "after a wait the watchdog is told it is over: no USR1 comes then (1.5 s watched), the status 3" '[[ $a == 3 && $UW == 0 && -n ${__TJ_JOB[wfd]} ]]' "status $a signals $UW"
tj_end
# (the watchdog's look at a waited pid: here tjob._gone says `gone` once, then `not yet`; then `gone` ever)
# t_dog TIMES - the watchdog fed one wait of 1.5 s, its tjob._gone saying gone TIMES times first:
# UW the USR1 it sent
t_dog() {
    local w='' d
    eval "t_go0_$(declare -f tjob._gone)"
    GN=$1
    tjob._gone() { if (( GN > 0 )); then GN=$(( GN - 1 )); return 0; fi; return 1; }
    UW=0
    trap 'UW=$(( UW + 1 ))' USR1
    __TJ_JOB[own]=$BASHPID
    exec {w}> >(tjob._dog)
    d=$!
    printf 'w %s\0' 1 >&"$w"
    sleep 1.5
    printf 'n\0' >&"$w"
    exec {w}>&-
    wait "$d" 2>/dev/null
    trap - USR1
    eval "$(declare -f t_go0_tjob._gone | sed '1s/t_go0_//')"
    unset -f t_go0_tjob._gone
}
t_dog 1; a=$UW
t_dog 100; b=$UW
ok "the watchdog ends a wait only after its pid was gone two looks in a row (one look alone: no USR1; gone for good: USR1)" '(( a == 0 && b > 0 ))' "once $a, ever $b"
# (bash before 5.2: a timed read can lose its timeout at the end of a child; tjob.guard tells the watchdog of
# one. t_guard NG CMD…: with __TJ_NG NG and a watchdog, CMD…, then the shell does nothing for US us (5 s): UW the USR1
# it got, UF the ms from CMD to the first, UG the least ms between two)
US=5000000
t_guard() {
    local t=$__TJ_NG b e
    __TJ_NG=$1
    shift
    tj_new
    tjob._wdon
    UW=0 UF='' UG=99999
    b=${EPOCHREALTIME//[!0123456789]/}
    trap 'UW=$(( UW + 1 )) UN=$(( (${EPOCHREALTIME//[!0123456789]/} - b) / 1000 )); if [[ -z $UF ]]; then UF=$UN; elif (( UN - UL < UG )); then UG=$(( UN - UL )); fi; UL=$UN' USR1
    "$@"
    e=$(( b + US ))
    while (( ${EPOCHREALTIME//[!0123456789]/} < e )); do :; done
    trap '__TJ_WK=1' USR1
    tj_end
    __TJ_NG=$t
}
t_onoff() { tjob.guard 0.05; tjob.guard; }
# (the first message of a tool that starts comes from its own process: also after the shell's)
t_late() { tjob.guard 0.05; ( tjob._tell ); }
# (a function of tjob.onWait that leaves its read open, then a `wait` of the job's owner)
t_left() { while tjob.isRunning; do tjob.poll 0; done; tjob.guard 0.05; }
t_after() { tjob.onWait t_left; tjob.add -- true; tjob.run; sleep 3 & wait "$!"; OW=$?; }
# (what the shell does of its own while a tool ends: its `wait` is not cut short)
t_own() { sleep 0.3 & tjob._wd "p $!"; sleep 2 & wait "$!"; OW=$?; }
if [[ $OSTYPE == linux* ]]; then
    US=8000000
    t_guard 1 tjob.guard .05; a=$UW f=$UF g=$UG
    US=5000000
    t_guard 1 tjob.guard 2; c=$UW h=$UF
    ok "tjob.guard (as on bash before 5.2): a timed read 1 to 2 s over its time gets USR1 from the watchdog, 5 at most, 0.5 s apart; not before" \
        '(( a > 1 && a <= 5 && f >= 1900 && g >= 300 && c > 0 && c <= 5 && h >= 3900 ))' "0.05: $a, the first after $f ms, $g ms apart; 2: $c, $h ms"
    t_guard 1 t_late; a=$UW f=$UF
    ok "… the first message of a tool that comes while the shell reads does not end the look at that read" '(( a > 0 && f >= 1900 ))' "$a, the first after $f ms"
    OW=''
    t_guard 1 t_onoff; a=$UW
    t_guard 1 t_own; c=$UW
    t_guard 0 tjob.guard 0.05; b=$UW
    h=$OW OW=''
    t_guard 1 t_after; e=$UW
    ok "… none once tjob.run is over, though the function of tjob.onWait left its read open (the wait of the owner: 0)" '[[ "$e $OW" == "0 0" ]]' "$e, wait $OW"
    OW=$h
    ok "… none once the read is over, none to a shell in a \`wait\` of its own as a tool ends (its status 0), none on a later bash" \
        '[[ "$a $c $OW $b" == "0 0 0 0" && $__TJ_NG == $(( BASH_VERSINFO[0] * 100 + BASH_VERSINFO[1] < 502 )) ]]' "over $a own $c (wait $OW) later $b here $__TJ_NG"
    # (a process that does not catch USR1 would die of it: a program started in the shell's place)
    a=0 b=0
    trap : USR1; tjob._hears "$BASHPID" || a=$?
    trap - USR1
    sleep 5 & sleep 0.5; tjob._hears "$!" || b=$?
    kill "$!"; wait "$!" 2>/dev/null
    ok "tjob._hears: a shell with a trap for USR1, not a program that has none" '[[ "$a $b" == "0 1" ]]' "$a $b"
else kt_test_start "tjob.guard: the watchdog ends an overdue read"; kt_test_pass "SKIP: ENV not Linux (bash 5.1 on Linux is what it is for)"; fi
# (tjob.poll's own timed reads: each between the two calls)
eval "t_g0_$(declare -f tjob.guard)"
GW='' GN=$__TJ_NG __TJ_NG=1
tjob.guard() { GW+="${1-.} "; }
tj_new; jb p:'x\n' sleep:0.6
t_go
eval "$(declare -f t_g0_tjob.guard | sed '1s/t_g0_//')"
unset -f t_g0_tjob.guard
__TJ_NG=$GN
# (the one that is left is tjob.run's own, after the function of tjob.onWait)
a=${GW//0.25 . /}
ok "tjob.poll: tjob.guard with the timeout before each timed read, and without one after it" '[[ $RC == 0 && $GW == "0.25 "* && $a == ". " ]]' "rc $RC [$GW]"
tj_end
# (without a start time to tell by — macOS, FreeBSD, the Windows runtimes — a pid that
# answers may be a zombie: gone once 5 s are over, and not before)
t_gone5() {
    local __tj_e __tj_g=0 a=0 b=0
    __tj_e=$(( ${EPOCHREALTIME//[!0123456789]/} + 60000000 ))
    tjob._gone "$BASHPID" '' || a=$?
    __tj_e=$(( ${EPOCHREALTIME//[!0123456789]/} - 1 ))
    tjob._gone "$BASHPID" '' || b=$?
    REPLY="$a $b"
}
t_gone5
ok "tjob._gone of a pid that answers, with no start time: not gone before its 5 s are over, gone after them" '[[ $REPLY == "1 0" ]]' "$REPLY"

t_clean
tj_untouched
