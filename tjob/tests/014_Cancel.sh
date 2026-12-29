#!/usr/bin/env bash
# Cancel - tjob.cancel: the tool's tree (a tool that ignores or forks on SIGTERM, orphans
# found by the job's mark, the tree read with ps), the watchdog at the end of its pipe.
# FM_TJOB_FILE=FILE: that copy of the unit (tj_testlib.sh).

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/tj_testlib.sh"
tj_init "$0" "$@"
tj_tools
tj_psbin

kt_test_section "014: cancel (S5, S9), headless"
t_clean
tj_new
tj_stage "$T"; S=$REPLY
: > "$S/staged"
tj_sum "$TMP/canary" CB
tjob.add -- "${F[@]}" "pid:$R/t.pid" "gc:$R/g.pid" p:"'a' -> 'b'\\n" "sleep:$LONG"
tjob.add -- "${F[@]}" "touch:$R/never"
TICK='if [[ -s $R/g.pid ]]; then tjob.cancel; fi'
t0=$SECONDS
tj_run; rc=$?
TICK=''
dt=$(( SECONDS - t0 ))
t_gone "$R/t.pid" "$R/g.pid"; g=$?
t_clear; nz=$REPLY
t_pid "$R/t.pid"; tp=$REPLY
t_pid "$R/g.pid"; gp=$REPLY
kt_test_start "cancel during a batch: rc 1, st cancel, the tool killed by SIGTERM (143: the tree frozen, then SIGTERM and SIGCONT), its grandchild and every process under them too$( (( PROC )) || echo ' (no /proc: the tree from ps)'), the staging folder removed, the next batch never run"
if [[ $rc == 1 && ${__TJ_JOB[st]} == cancel && ${TJOB_STATUS[0]} == 143 && -n $tp && ! -e $S && ! -e $R/never && $dt -lt 15 && $g == 0 ]] \
    && ! t_alive "$tp" && { (( ! PROC )) || [[ -z $nz ]]; }; then kt_test_pass "TJOB_STATUS ${TJOB_STATUS[0]}, ${dt} s"
else kt_test_fail "rc $rc st ${__TJ_JOB[st]} TJOB_STATUS [${TJOB_STATUS[*]}] tool $tp $(t_alive "$tp" && echo alive) gc $gp $(t_alive "$gp" && echo alive) stage $([[ -e $S ]] && echo kept) never $([[ -e $R/never ]] && echo ran) ${dt} s left [$nz]"; fi
tj_run; rc=$?
tj_sum "$TMP/canary" CB2
ok "… tjob.run of the cancelled job: rc 1 again; nothing outside the target folder touched" '[[ $rc == 1 && $CB2 == "$CB" ]]' "rc $rc [$CB2]"
t_reap
tj_end
t_clean
tj_new
tjob.add -- "${F[@]}" trapterm "pid:$R/t.pid" "gc:$R/g.pid" "sleep:$LONG"
TICK='if [[ -s $R/g.pid ]]; then tjob.cancel; fi'
tj_run; rc=$?
TICK=''
# 137; or, a loaded Windows runner's cancel past its deadline (seen on Cygwin
# CI), stuck: TJOB_STATUS '', the pid in JOB[stuck], and tjob.end's watchdog ends the tree
j0=${TJOB_STATUS[0]-} sk=${__TJ_JOB[stuck]}
t_pid "$R/t.pid"; tp=$REPLY
tj_end
t_gone "$R/t.pid" "$R/g.pid"; g=$?
t_clear; nz=$REPLY
ok "a tool that ignores SIGTERM (and its grandchild): SIGKILL after the grace, status 137 (on Windows also stuck, the watchdog's), nothing left" \
    '[[ $rc == 1 && -n $tp && $g == 0 ]] && { [[ $j0 == 137 ]] || [[ -z $j0 && $WIN == 1 && $sk == "$tp"* ]]; } && ! t_alive "$tp" && { (( ! PROC )) || [[ -z $nz ]]; }' "rc $rc TJOB_STATUS [$j0] stuck [$sk] tool $tp gone $g left [$nz]"
t_reap
t_clean
tj_new
jb "termgc:$R/g.pid" "pid:$R/t.pid" "sleep:$LONG" "sleep:$LONG"
TICK='if [[ -s $R/t.pid ]]; then tjob.cancel; fi'
t_go
TICK=''
# 137 (its child forked, or not yet: a slow Windows fork in the trap that
# SIGKILL overtook); on the Windows runtimes also 0 with no child (the trap's
# fork lost to the kill rounds, the tool's own SIGKILL with it: it ran on to
# its end, its sleeps killed); or, a loaded runner's cancel past its
# deadline, stuck (a legal end: TJOB_STATUS '', the pid in JOB[stuck]) and tjob.end's
# watchdog ends the tree — every way nothing is left
j0=${TJOB_STATUS[0]-} sk=${__TJ_JOB[stuck]}
t_pid "$R/t.pid"; tp=$REPLY
tj_end
t_gone "$R/t.pid" "$R/g.pid"; g=$?
t_clear; nz=$REPLY
ok "a tool that forks on SIGTERM (its trap starts a child after the signal, then it sleeps on): the tree frozen again before each SIGKILL takes the new processes (M1): 137 (its child made or not; on Windows also 0 with none; or stuck, the watchdog's), nothing left" \
    '[[ $RC == 1 && $g == 0 ]] && { [[ $j0 == 137 ]] || [[ $j0 == 0 && $WIN == 1 && ! -s $R/g.pid ]] || [[ -z $j0 && -n $tp && $sk == "$tp"* ]]; } && { (( ! PROC )) || [[ -z $nz ]]; }' "rc $RC TJOB_STATUS [$j0] stuck [$sk] gc $([[ -s $R/g.pid ]] && echo forked) gone $g left [$nz] $(t_desc $nz)"
t_reap
# an orphan (its parent ended before the cancel: 1's child) is not in the
# tree; the job's mark in its environment (/proc/PID/environ) finds it
MK=0
if (( PROC )) && [[ -r /proc/$BASHPID/environ ]]; then MK=1; fi
t_clean
tj_new
jb "orphan:$R/o.pid" "pid:$R/t.pid" "sleep:$LONG"
TICK='if [[ -s $R/t.pid ]]; then tjob.cancel; fi'
t_go
TICK=''
t_gone "$R/t.pid" "$R/o.pid"; g=$?
t_clear; nz=$REPLY
t_pid "$R/o.pid"; op=$REPLY
if (( MK )); then
    # (a loaded Windows runtime: SIGKILL can come before the orphan has noted its SIGTERM)
    ok "cancel: an orphan of the tool's (1's child, out of the tree) joins the frozen tree by the job's mark (__TJOB in its environment) and gets its SIGTERM: 143, nothing left" \
        '[[ $RC == 1 && ${TJOB_STATUS[0]} == 143 && -n $op && ( -s $R/o.pid.term || $WIN == 1 ) && $g == 0 && -z $nz ]]' "rc $RC TJOB_STATUS ${TJOB_STATUS[*]} orphan $op term $([[ -s $R/o.pid.term ]] && echo got) gone $g left [$nz] $(t_desc $nz)"
else
    kt_test_start "cancel: an orphan of the tool's killed by the job's mark"; kt_test_pass "SKIP: ENV no /proc/PID/environ here"
fi
t_reap
tj_end
t_clean
tj_new
tj_stage "$T"; S=$REPLY
jb "orphan:$R/o.pid" "pid:$R/t.pid" "sleep:$LONG"
TICK='if [[ -s $R/t.pid && -n ${__TJ_JOB[wfd]} ]]; then tjob._wdoff; fi'
t_go
TICK=''
t_gone "$R/t.pid" "$R/o.pid"; g=$?
# the watchdog removes the folder after its whole kill (the grace sweeps):
# up to 15 s (wall clock) for that on a loaded runner
e=$(( ${EPOCHREALTIME//[!0123456789]/} + 15000000 ))
while [[ -e $S ]] && (( ${EPOCHREALTIME//[!0123456789]/} < e )); do sleep 0.05; done
t_clear; nz=$REPLY
t_pid "$R/o.pid"; op=$REPLY
if (( MK )); then
    # (no SIGTERM asked of the orphan here: a slow runner's 1 s freeze can end
    # before the sweep, and a grace sweep's SIGKILL is as good; the cancel
    # variant above pins the SIGTERM)
    ok "the watchdog at the end of its pipe with a tool running (as when the shell is gone): the tool (143), an orphan of its (the mark) and the staging folder gone" \
        '[[ ${TJOB_STATUS[0]} == 143 && -n $op && $g == 0 && -z $nz && ! -e $S ]]' "TJOB_STATUS ${TJOB_STATUS[*]} orphan $op gone $g left [$nz] stage $([[ -e $S ]] && echo kept)"
else
    kt_test_start "the watchdog: an orphan of the tool's killed by the job's mark"; kt_test_pass "SKIP: ENV no /proc/PID/environ here"
fi
t_reap
tj_end >/dev/null || :
rm -rf -- "$S"
# an orphan made after the tree is gone (the tool's SIGTERM trap starts it,
# then the tool exits): only the sweeps after the tree's end find it
t_clean
tj_new
jb "termorph:$R/o.pid" "pid:$R/t.pid" "sleep:$LONG"
TICK='if [[ -s $R/t.pid ]]; then tjob.cancel; fi'
t_go
TICK=''
t_gone "$R/t.pid" "$R/o.pid"; g=$?
t_clear; nz=$REPLY
t_pid "$R/o.pid"; op=$REPLY
if (( MK )); then
    # 143: the trap ran to its end, the orphan made; 137: its two forks took
    # longer than the 0.5 s SIGTERM grace (a slow runner) and SIGKILL came
    # first, an orphan made or not — nothing left either way
    # (0 on the Windows runtimes: ended by `kill -f`, whose status reads 0)
    ok "cancel: an orphan the tool makes as it ends (after the SIGTERM): found by the sweeps after the tree's end (the mark), killed; 143 (137: its trap outlasted the grace), nothing left" \
        '[[ $RC == 1 && $g == 0 && -z $nz ]] && { [[ ${TJOB_STATUS[0]} == 143 && -n $op ]] || [[ ${TJOB_STATUS[0]} == 137 ]] || [[ $WIN == 1 && ${TJOB_STATUS[0]} == 0 ]]; }' "rc $RC TJOB_STATUS ${TJOB_STATUS[*]} orphan $op gone $g left [$nz] $(t_desc $nz)"
else
    kt_test_start "cancel: an orphan the tool makes as it ends"; kt_test_pass "SKIP: ENV no /proc/PID/environ here"
fi
t_reap
tj_end
# a tool gone already (it ended, its orphan runs on): tjob._kill of its
# pid still sweeps for the mark (the watchdog's case: the shell and the tool gone)
t_clean
tj_new
jb "orphan:$R/o.pid" "pid:$R/t.pid"
t_go
t_pid "$R/t.pid"; tp=$REPLY
t_pid "$R/o.pid"; op=$REPLY
# (the orphan alive first: waited for, 5 s at most — a Windows fork and
# exec can lag its pid file)
a='' e=$(( ${EPOCHREALTIME//[!0123456789]/} + 5000000 ))
while [[ -n $op ]]; do
    if t_alive "$op"; then a=alive; break; fi
    if (( ${EPOCHREALTIME//[!0123456789]/} >= e )); then break; fi
    sleep 0.05
done
tjob._kill "$tp" "$BASHPID"; rc=$?
t_gone "$R/o.pid"; g=$?
t_clear; nz=$REPLY
if (( MK )); then
    ok "tjob._kill of a tool that has ended: its orphan (alive till then) killed by the mark, rc 0" \
        '[[ $RC == 0 && -n $tp && $a == alive && $rc == 0 && $g == 0 && -z $nz ]]' "rc $RC orphan $op [$a] kill rc $rc gone $g left [$nz]"
else
    kt_test_start "tjob._kill of a tool that has ended: its orphan killed by the mark"; kt_test_pass "SKIP: ENV no /proc/PID/environ here"
fi
t_reap
tj_end
# t_native — NP: a native Windows program whose environment is over 1.5 MB (a
# PowerShell that sets 60 variables of 30000 characters for itself): Cygwin
# 3.6's runtime ends whoever reads its /proc/PID/environ (status 129, FM-N23).
# NS the status of such a reader (0 or 1: a runtime that reads it, or no
# answer in 30 s); rc 1: no PowerShell here
t_native() {
    local ps i
    NP='' NS=''
    ps=$(type -P powershell.exe) || ps=$(cygpath -u "${SYSTEMROOT:-C:/Windows}/System32/WindowsPowerShell/v1.0/powershell.exe" 2>/dev/null) || return 1
    [[ -x $ps ]] || return 1
    "$ps" -NoProfile -NonInteractive -Command '1..60 | % { [Environment]::SetEnvironmentVariable("KT_BIG$_", "x" * 30000) }; Start-Sleep 90' </dev/null >/dev/null 2>&1 &
    NP=$!
    for (( i = 0; i < 100; i++ )); do
        # (the group: bash's own word of the Hangup is not the test's)
        { ( mapfile -d '' -t v < "/proc/$NP/environ" ); NS=$?; } >/dev/null 2>&1
        if (( NS > 1 )); then break; fi
        sleep 0.3
    done
}
kt_test_start "a sweep for the mark beside a native program whose environment ends its reader (FM-N23): this shell lives, the orphan is killed"
if (( ! WIN || ! MK )); then kt_test_pass "SKIP: ENV not a Windows runtime"
elif ! t_native; then kt_test_pass "SKIP: ENV no powershell.exe"
else
    t_clean
    tj_new
    jb "orphan:$R/o.pid" "pid:$R/t.pid"
    t_go
    t_pid "$R/t.pid"; tp=$REPLY
    t_pid "$R/o.pid"; op=$REPLY
    # (a subshell: without the cure it is the one that ends)
    ( tjob._kill "$tp" "$BASHPID"; exit $(( $? + 40 )) ) 2>"$R/native.err"
    rc=$?
    er=$(<"$R/native.err")
    t_gone "$R/o.pid"; g=$?
    a=$(t_alive "$NP" && echo alive)
    if [[ $rc == 40 && -n $op && $g == 0 && $a == alive && -z $er ]]; then kt_test_pass "a reader of its environ: status $NS"
    else kt_test_fail "kill rc $rc (40 asked) orphan $op gone $g native [$a] reader $NS stderr [$er]"; fi
    # (the child is for programs from elsewhere: its end is a signal to the watchdog)
    kt_test_start "the sweep's child reads the native program, not the runtime's own ones (sleep: read by the shell, found)"
    env "__TJOB=${__TJ_JOB[mark]}" sleep 30 </dev/null >/dev/null 2>&1 & sp=$!
    sleep 0.5
    a=$(
        kproc._envChild() { printf ' %s' "$@" > "$R/jswr"; printf 'end\n'; }
        declare -A __tj_s=() __tj_x=(); declare -a __tj_t=()
        tjob._sweep; printf '%s|%s' "$?" "${__tj_t[*]}"
    )
    v="$(<"$R/jswr") "
    kill -KILL "$sp" 2>/dev/null; wait "$sp" 2>/dev/null
    if [[ $a == "0|$sp" && $v == *" $NP "* && $v != *" $sp "* && $v != *" $$ "* ]]; then kt_test_pass ok
    else kt_test_fail "[$a] sleep $sp native $NP child's [$v]"; fi
    kill -KILL "$NP" 2>/dev/null; wait "$NP" 2>/dev/null
    t_reap
    tj_end
fi
# the tree read with ps (__TJ_PS forces it; where /proc is, a fake ps that reads it)
t_clean
tj_new
jb "pid:$R/t.pid" "gc:$R/g.pid" "sleep:$LONG"
TICK='if [[ -s $R/g.pid ]]; then tjob.cancel; fi'
__TJ_PS=1
if (( PROC )); then PATH="$PB:$PATH" t_go; else t_go; fi
__TJ_PS=''
TICK=''
t_gone "$R/t.pid" "$R/g.pid"; g=$?
t_clear; nz=$REPLY
ok "the tree read with ps -A -o pid= -o ppid=$( (( PROC )) && echo ' (a fake one from /proc here)'): the tool and its grandchild killed (143)" \
    '[[ $RC == 1 && ${TJOB_STATUS[0]} == 143 && $g == 0 ]] && { (( ! PROC )) || [[ -z $nz ]]; }' "rc $RC TJOB_STATUS ${TJOB_STATUS[*]} gone $g left [$nz]"
t_reap
tj_end
# the freeze ends after two quiet rounds (a fork the first read missed shows
# in the second): tjob._frz alone on a tree of one (a sleep), its rounds
# counted by a ps that logs each call, a deadline 10 s off
RP=$PB/ps
if (( ! PROC )); then RP=$(type -P ps) || RP=''; fi
if [[ -n $RP ]]; then
    mkdir -p -- "$TMP/cpsbin"
    { printf '#!%s\n' "$BASH"; printf 'printf x >> %q; exec %q "$@"\n' "$R/ps.n" "$RP"; } > "$TMP/cpsbin/ps" && chmod +x "$TMP/cpsbin/ps"
    : > "$R/ps.n"
    sleep 30 & sp=$!
    __tj_t=("$sp"); declare -A __tj_s=(["$sp"]=1) __tj_x=()
    __TJ_PS=1
    PATH="$TMP/cpsbin:$PATH" tjob._frz "$(( ${EPOCHREALTIME//[!0123456789]/} + 10000000 ))"
    __TJ_PS=''
    kill "$sp" 2>/dev/null; wait "$sp" 2>/dev/null
    t_pid "$R/ps.n"; pn=$REPLY
    unset __tj_t __tj_s __tj_x
    ok "the tree frozen once no new process shows in two rounds in a row (a tree of one: two reads)" '[[ $pn == xx ]]' "[$pn]"
else
    kt_test_start "the tree frozen after two quiet rounds"; kt_test_pass "SKIP: ENV no ps here"
fi
# a tool cancelled as it execs: on the Windows runtimes a SIGSTOP that meets
# the exec leaves the new image stopped for good, deaf to every signal (a
# probe under load: 1-10 in 25 tries; the window is a few ms, so a cancel
# here meets it by chance only). ft's dff makes such a process for certain
# (a child of the tool's, in its tree): the cancel's later KILL rounds must
# end it with the runtime's kill -f; the tool itself ends by its TERM. Some
# of these never show stopped (state S): a freeze unbounded until the
# deadline left one KILL round and no kill -f (2 of 3 runs on Git-bash)
t_clean
# (the fd of the live output file, open while its batch runs, is closed by a cancel)
tj_new
tj_stage "$T"; S=$REPLY
jb p:'a -> b\n' "pid:$R/t.pid" "sleep:$LONG"
tjob.live 0
SFD=''
TICK='if [[ -s $R/t.pid && -n ${__TJ_JOB[sfd]} ]]; then SFD=${__TJ_JOB[sfd]}; tjob.cancel; fi'
t_go
TICK=''
a=closed; if [[ -n $SFD ]] && { true <&"$SFD"; } 2>/dev/null; then a=open; fi
ok "a cancel closes the live output file of the running batch" '[[ $RC == 1 && -n $SFD && $a == closed ]]' "rc $RC fd [$SFD] $a"
t_reap
tj_end

kt_test_section "014: a cancel by the function of tjob.add -l"
# (critic of N6b: with a tool that had ended already the job said cancelled and ran the batches after it)
c_lf() { CN=$(( CN + 1 )); if (( CN == CA )); then tjob.cancel; fi; return "$CR"; }
# by_lf TITLE ST STAGE CA CR WANT TOOL ARG… - a job of the batch TOOL ARG… (-l c_lf, which cancels at its line CA
# and returns CR) and two that must not run; ST -s or '', STAGE 1 a staging folder and a live file.
# WANT the pattern of the batches' statuses (a tool that has just written may be killed or have ended)
by_lf() {
    local t=$1 st=$2 sg=$3 want=$6 S=''
    CA=$4 CR=$5 CN=0
    shift 6
    t_clean
    tj_new $st
    if (( sg )); then tj_stage "$T"; S=$REPLY; fi
    tjob.add -l c_lf -- "$@"
    if (( sg )); then tjob.live 0; fi
    jb "touch:$R/ran1"
    jb "touch:$R/ran2"
    t_go
    sleep 0.3
    ok "cancelled by -l's FUNC, $t: rc 1, cancelled, FUNC called no more, no other batch run, none noted as running" \
        '[[ $RC == 1 && $CN == "$CA" && ! -e $R/ran1 && ! -e $R/ran2 && -z ${__TJ_JOB[pid]}${__TJ_JOB[fd]}${__TJ_JOB[sfd]} && ( -z $S || ! -e $S ) ]] && tjob.isCancelled && [[ "${TJOB_STATUS[*]}" == $want ]]' \
        "rc $RC calls $CN st ${__TJ_JOB[st]} statuses [${TJOB_STATUS[*]-}] pid [${__TJ_JOB[pid]}] fds [${__TJ_JOB[fd]} ${__TJ_JOB[sfd]}] $(ls "$R")"
    tj_end
}
by_lf "its tool over" '' 0 1 0 '+([0-9])' "${F[@]}" p:'one\ntwo\nthree\n'
by_lf "the second line" '' 0 2 0 '+([0-9])' "${F[@]}" p:'one\ntwo\nthree\n'
by_lf "a last line without LF" '' 0 1 0 '+([0-9])' "${F[@]}" p:'one'
by_lf "a tool that fails, a -s job" -s 0 1 0 '+([0-9])' "${F[@]}" p:'one\ntwo\n' exit:5
by_lf "its tool at work" '' 0 1 0 '1[0-9][0-9]' "${F[@]}" p:'one\ntwo\n' "sleep:$LONG"
by_lf "a tool that is not there" '' 0 1 0 127 no-such-tool-here
by_lf "a live file" '' 1 1 0 '+([0-9])' "${F[@]}" p:'one\ntwo\n'
by_lf "a live file, a last line without LF" '' 1 1 0 '+([0-9])' "${F[@]}" p:'one'
by_lf "a live file, its tool at work" '' 1 1 0 '1[0-9][0-9]' "${F[@]}" p:'one\ntwo\n' "sleep:$LONG"
by_lf "which leaves the line" '' 0 1 1 '+([0-9])' "${F[@]}" p:'one\ntwo\n'
ok "… that line is a message of its own batch, the ones after it are dropped" '[[ "${TJOB_LINES[*]}" == one && "${TJOB_LINES_BATCH[*]}" == 0 ]]' "[${TJOB_LINES[*]-}] [${TJOB_LINES_BATCH[*]-}]"

tj_nostage
tj_untouched
