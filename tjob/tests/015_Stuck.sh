#!/usr/bin/env bash
# Stuck - what a cancel cannot end: a child deaf to every signal (the Windows runtimes), a
# tool or a process of its tree left alive (JOB[stuck], the watchdog's), and which pid
# tjob._kill takes.
# FM_TJOB_FILE=FILE: that copy of the unit (tj_testlib.sh).

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/tj_testlib.sh"
tj_init "$0" "$@"
tj_tools

kt_test_section "015: what a cancel cannot end"
kt_test_start "a tool's child deaf to every signal (a STOP met its exec): the cancel ends it (kill -f), rc 1, the tool > 128, none stuck, nothing left"
if (( WIN )); then
    t_clean
    tj_new
    jb "pid:$R/t.pid" "deaf:$R/d.pid" "sleep:$LONG"
    TICK='if [[ -s $R/d.pid || -e $R/d.pid.none ]]; then tjob.cancel; fi'
    t_go
    TICK=''
    jrc=${TJOB_STATUS[0]-} stk=${__TJ_JOB[stuck]-}
    t_pid "$R/d.pid"; dp=$REPLY
    g=0
    if [[ -n $dp ]]; then t_gone "$R/d.pid"; g=$?; fi
    ds=''; if (( g )); then ds=$(t_desc "$dp"); fi
    t_reap
    tj_end
    t_clear; nz=$REPLY
    if [[ -z $dp ]]; then kt_test_pass "SKIP: no deaf child in 40 tries (rc $RC TJOB_STATUS [$jrc])"
    elif [[ $RC == 1 && -n $jrc ]] && (( jrc > 128 )) && [[ -z $stk && $g == 0 && -z $nz ]]; then kt_test_pass "TJOB_STATUS $jrc"
    else kt_test_fail "rc $RC TJOB_STATUS [$jrc] stuck [$stk] child $dp gone $g $ds left [$nz]"; fi
else kt_test_pass "SKIP: ENV not a Windows runtime (no STOP lost in an exec)"; fi
# a tool the cancel cannot kill (L2: a D-state one; here the runner's own kill made a no-op)
t_clean
tj_new
tj_stage "$T"; S=$REPLY
jb "pid:$R/t.pid" "sleep:$LONG"
JK0=$(declare -f tjob._kill)
tjob._kill() { return 1; }
TICK='if [[ -s $R/t.pid ]]; then tjob.cancel; fi'
t_go
TICK=''
eval "$JK0"
t_pid "$R/t.pid"; tp=$REPLY
a="$RC|${__TJ_JOB[stuck]}|${TJOB_STATUS[0]-x}|$(t_alive "$tp" && echo alive)|$([[ -d $S ]] && echo kept)"
wp=${__TJ_JOB[wpid]}
tj_end; rc=$?; y=$REPLY
t_gone "$R/t.pid"; g=$?
# the folder goes when the watchdog's kill is over (the sweeps after the
# tree's end too), then the watchdog ends: up to 15 s for that (wall clock)
e=$(( ${EPOCHREALTIME//[!0123456789]/} + 15000000 ))
while t_alive "$wp" && (( ${EPOCHREALTIME//[!0123456789]/} < e )); do sleep 0.05; done
w=$(t_alive "$wp" && echo alive)
ok "a tool a cancel cannot kill: rc 1, not waited for (TJOB_STATUS ''), its pid in JOB[stuck], the staging folder kept; tjob.end rc 1 stuck, the watchdog then kills it, removes the folder and ends" \
    '[[ -n $tp && $a == "1|$tp||alive|kept" && $rc == 1 && $y == stuck && $g == 0 && -n $wp && -z $w && ! -e $S ]]' "[$a] tjob.end $rc [$y] gone $g watchdog $wp [$w] stage $([[ -e $S ]] && echo kept)"
t_reap
# (A) the tool killed, another process of its tree still alive after the
# kill (tjob._kill rc 1, REPLY the pids; here the real kill of the tool,
# then a process of the test's own named as the one left): stuck too —
# JOB[stuck] its pid, the watchdog told (`z PID STIME`), the staging folder
# kept; tjob.end rc 1 stuck; the watchdog's end kills it and removes the folder
t_clean
"$BIN/ft" "nonce:$NONCE" "pid:$R/s.pid" "sleep:$LONG" </dev/null >/dev/null 2>&1 &
SP=$!
for (( i = 0; i < 200; i++ )); do [[ -s $R/s.pid ]] && break; sleep 0.05; done
tj_new
tj_stage "$T"; S=$REPLY
jb "pid:$R/t.pid" "sleep:$LONG"
JK0=$(declare -f tjob._kill)
eval "${JK0/tjob._kill/t_jk0}"
tjob._kill() { t_jk0 "$@" || :; REPLY="$1 $SP"; return 1; }
TICK='if [[ -s $R/t.pid ]]; then tjob.cancel; fi'
t_go
TICK=''
eval "$JK0"
t_pid "$R/t.pid"; tp=$REPLY
sk=${__TJ_JOB[stuck]}
a="$RC|${TJOB_STATUS[0]-x}|$(t_alive "$SP" && echo alive)|$([[ -d $S ]] && echo kept)"
wp=${__TJ_JOB[wpid]}
tj_end; rc=$?; y=$REPLY
e=$(( ${EPOCHREALTIME//[!0123456789]/} + 15000000 ))
while t_alive "$wp" && (( ${EPOCHREALTIME//[!0123456789]/} < e )); do sleep 0.05; done
w=$(t_alive "$wp" && echo alive)
t_gone "$R/s.pid" "$R/t.pid"; g=$?
# (the tool itself: killed and waited for — 143 or 137 —, or, a loaded
# runner's kill past its deadline, stuck before the other)
ok "(A) a process of the tool's tree the kill left alive: rc 1, its pid in JOB[stuck], the staging folder kept; tjob.end rc 1 stuck; the watchdog then kills it, removes the folder and ends" \
    '[[ -n $tp && $a == "1|"*"|alive|kept" && $rc == 1 && $y == stuck && $g == 0 && -n $wp && -z $w && ! -e $S ]] && { [[ $sk == "$SP" && $a == "1|"1[34][37]"|"* ]] || [[ $sk == "$tp $SP" && $a == 1\|\|* ]]; }' "[$a] stuck [$sk] tool $tp other $SP tjob.end $rc [$y] gone $g watchdog $wp [$w] stage $([[ -e $S ]] && echo kept)"
{ kill -KILL "$SP"; wait "$SP"; } 2>/dev/null
t_reap
# (M-b) a last job's watchdog still at its kills after tjob.end (here its
# tjob._kill made 4 s slow, past tjob.end's 3 s): __TJ_WP notes it, and the next job's
# tjob.stage waits for it to end before anything of its own starts
t_clean
"$BIN/ft" "nonce:$NONCE" "pid:$R/s.pid" "sleep:$LONG" </dev/null >/dev/null 2>&1 &
SP=$!
for (( i = 0; i < 200; i++ )); do [[ -s $R/s.pid ]] && break; sleep 0.05; done
JK0=$(declare -f tjob._kill)
eval "${JK0/tjob._kill/t_jk0}"
TP0=$BASHPID
tjob._kill() { if [[ $BASHPID != "$TP0" ]]; then sleep 4; t_jk0 "$@"; return; fi; t_jk0 "$@" || :; REPLY="$1 $SP"; return 1; }
tj_new
tj_stage "$T"; S=$REPLY
jb "pid:$R/t.pid" "sleep:$LONG"
TICK='if [[ -s $R/t.pid ]]; then tjob.cancel; fi'
t_go
TICK=''
eval "$JK0"
wp=${__TJ_JOB[wpid]}
tj_end; rc=$?
a=''; if [[ -n $wp && $__TJ_WP == "$wp" ]] && t_alive "$wp"; then a=waiting; fi
tj_new
tj_stage "$T"; S2=$REPLY
b=$(t_alive "$wp" && echo alive)
c=$(t_alive "$SP" && echo alive)
tj_end
ok "a last job's watchdog still at work after tjob.end (__TJ_WP): the next tjob.stage waits for it to end; its kill of the stuck process done, the old staging folder gone" \
    '[[ $RC == 1 && $rc == 1 && $a == waiting && -n $wp && -z $b && -z $c && -z $__TJ_WP && ! -e $S && -n $S2 && ! -e $S2 ]]' "rc $RC/$rc [$a] watchdog $wp [$b] stuck $SP [$c] __TJ_WP [$__TJ_WP] old stage $([[ -e $S ]] && echo kept)"
{ kill -KILL "$SP"; wait "$SP"; } 2>/dev/null
t_reap
# the first signal only to a pid that is still the tool's (L1): a process
# whose parent is neither OWNER nor 1 is left, unless its start time is the
# one noted (the watchdog's case: the tool adopted by a subreaper)
t_clean
"$BIN/ft" "nonce:$NONCE" "gc:$R/g.pid" "sleep:$LONG" </dev/null >/dev/null 2>&1 &
FP=$!
for (( i = 0; i < 200; i++ )); do [[ -s $R/g.pid ]] && break; sleep 0.05; done
t_pid "$R/g.pid"; gp=$REPLY
if (( PROC )) && [[ -n $gp ]]; then
    tjob._kill "$gp" "$BASHPID"
    a=$(t_alive "$gp" && echo alive)
    kproc.startTime "$gp"; st0=$RESULT
    tjob._kill "$gp" "$BASHPID" 1
    b=$(t_alive "$gp" && echo alive)
    tjob._kill "$gp" "$BASHPID" "$st0"
    t_gone "$R/g.pid"; g=$?
    ok "tjob._kill of a pid whose parent is not OWNER (nor 1): left alone; with another start time too; with its own start time: killed" \
        '[[ $a == alive && $b == alive && -n $st0 && $g == 0 ]]' "[$a] [$b] start [$st0] gone $g"
else
    kt_test_start "tjob._kill of a pid whose parent is not OWNER"; kt_test_pass "SKIP: ENV no /proc here (the parent unknown: the pid is taken)"
fi
{ kill -KILL "$FP"; wait "$FP"; } 2>/dev/null
t_reap
# (M-b) a start time given and known decides alone: an orphan of 1 (a pid
# the watchdog was told of, reused) with another start time is spared; with
# none given, its parent 1 lets it be taken
t_clean
( "$BIN/ft" "nonce:$NONCE" "pid:$R/o.pid" "sleep:$LONG" </dev/null >/dev/null 2>&1 & )
for (( i = 0; i < 200; i++ )); do [[ -s $R/o.pid ]] && break; sleep 0.05; done
t_pid "$R/o.pid"; op=$REPLY
kproc.startTime "$op"; ost=$RESULT
if (( PROC )) && [[ -n $op && -n $ost ]]; then
    kproc.parent "$op"; opp=$RESULT
    tjob._kill "$op" "$BASHPID" 1
    a=$(t_alive "$op" && echo alive)
    tjob._kill "$op" "$BASHPID"
    t_gone "$R/o.pid"; g=$?
    ok "tjob._kill of an orphan (its parent 1) with a stale start time given: spared; with none given: taken" '[[ $a == alive && $g == 0 ]]' "parent $opp [$a] gone $g"
else
    kt_test_start "tjob._kill of an orphan with a stale start time"; kt_test_pass "SKIP: ENV no /proc here (no start time: the parent decides)"
fi
t_reap


tj_nostage
tj_untouched
