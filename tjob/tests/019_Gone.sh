#!/usr/bin/env bash
# Gone - the shell that runs a job leaves in the middle of it (exit, SIGTERM, SIGKILL, with a
# staging folder and without): the watchdog leaves no process (the tool, its grandchild, an
# orphan of its, itself) and no staging folder. FM_TJOB_FILE=FILE: that copy of the unit
# (tj_testlib.sh).

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/tj_testlib.sh"
tj_init "$0" "$@"
tj_tools

kt_test_section "019: the shell leaves in the middle of a job (no process left)"
# job.sh - a program of its own: a job (staged where $1 is 1) whose tool never ends by itself;
# `exit` in $2: the shell ends by `exit` once the tool runs, else it is killed from outside.
# $3: eval'd before the job
cat > "$TMP/job.sh" <<'EOS'
source "$TJ_KBOOL"
source "$TJ_UNIT" || exit 9
drive() {
    while tjob.isRunning; do
        tjob.poll 1
        if [[ $HOW == exit && -s $R/g.pid ]]; then exit 0; fi
    done
}
STAGED=$1 HOW=$2
eval "${3-}"
tjob.new -m tj || exit 9
tjob.onWait drive
if (( STAGED )); then tjob.stage "$T" || exit 9; printf '%s' "$RESULT" > "$R/stage"; fi
W=()
if (( MK )); then W=("orphan:$R/o.pid"); fi
tjob.add -- "$BIN/ft" "nonce:$NONCE" ${W[@]+"${W[@]}"} "pid:$R/t.pid" "gc:$R/g.pid" sleep:60
tjob.run
EOS
export TJ_KBOOL TJ_UNIT R T MK BIN NONCE
# (the watchdog's pid into wd.pid whenever one starts)
WD='eval "t_wd_$(declare -f tjob._wdon)"; tjob._wdon() { t_wd_tjob._wdon; printf "%s" "${__TJ_JOB[wpid]}" > "$R/wd.pid"; }'
# left TITLE - one test once the shell is gone: nothing left
left() {
    t_gone "$R/t.pid" "$R/g.pid" "$R/o.pid" "$R/wd.pid"; local g=$? i st nz gs=''
    if (( g )); then gs=$(set -- $GONE; while (( $# > 1 )); do t_desc "$2"; shift 2; done); fi
    for (( i = 0; i < 100; i++ )); do t_stages; [[ -z $REPLY ]] && break; sleep 0.05; done
    st=$REPLY
    t_clear; nz=$REPLY
    ok "$1" '[[ $g == 0 && -s $R/wd.pid && -z $st && -z $nz ]]' "gone $g [$GONE] $gs stages [$st] nonce [$nz] $(t_desc $nz) log [$(<"$TMP/bg.log")]"
    t_reap
}
for staged in 1 0; do
    if (( staged )); then ws='with a staging folder'; else ws='without a staging folder (the watchdog from tjob.run)'; fi
    t_clean
    "$BASH" "$TMP/job.sh" "$staged" exit "$WD" </dev/null >"$TMP/bg.log" 2>&1
    left "exit with the job running, $ws: the tool, its grandchild and the watchdog gone, no staging folder, no process with this file's nonce"
    for sig in TERM KILL; do
        t_clean
        "$BASH" "$TMP/job.sh" "$staged" wait "$WD" </dev/null >"$TMP/bg.log" 2>&1 &
        bg=$!
        for (( i = 0; i < 300; i++ )); do [[ -s $R/g.pid ]] && break; sleep 0.05; done
        { kill -"$sig" "$bg"; wait "$bg"; } 2>/dev/null
        left "the shell killed by SIG$sig with the job running, $ws: the tool, its grandchild and the watchdog gone, no staging folder, no process with the nonce"
    done
done
# (killed after the fork, before the shell's own `p PID` to the watchdog - tjob._wd stops
# there -: once the tool runs, at once, and while an `env` that is slow to start is not
# the tool yet: no mark in its environment, on the Windows runtimes another start time than
# the one the watchdog noted)
SENV=$TMP/slowenv
mkdir -p -- "$SENV"
{ printf '#!%s\nprintf x > %q\nsleep 1\nexec %q "$@"\n' "$BASH" "$R/env.up" "$(type -P env)"; } > "$SENV/env" && chmod +x "$SENV/env" || exit 1
FK='eval "t_jw_$(declare -f tjob._wd)"; tjob._wd() { if [[ $1 == "p "[123456789]* ]]; then printf x > "$R/forked"; while :; do :; done; fi; t_jw_tjob._wd "$@"; }'
# (the watchdog reads its word before the first exec)
SL='PATH='"$SENV"':$PATH; eval "t_ms_$(declare -f tjob._tell)"; tjob._tell() { t_ms_tjob._tell "$@"; sleep 0.5; }'
for x in "$R/g.pid" "$R/forked" "$R/env.up"; do
    t_clean
    pre=$WD$'\n'$FK
    if [[ $x == */env.up ]]; then pre+=$'\n'$SL; fi
    "$BASH" "$TMP/job.sh" 1 wait "$pre" </dev/null >"$TMP/bg.log" 2>&1 &
    bg=$!
    for (( i = 0; i < 400; i++ )); do [[ -s $x && -s $R/forked ]] && break; sleep 0.05; done
    a=$([[ -s $x ]] && echo there)
    { kill -KILL "$bg"; wait "$bg"; } 2>/dev/null
    # (left alone, the tool would be there by then)
    if [[ $x == */env.up ]]; then sleep 3; fi
    ok "… the moment of the kill was reached (${x##*/})" '[[ $a == there ]]'
    left "the shell killed between the fork of a batch and its own word of it to the watchdog (${x##*/}): the tool gone all the same, no staging folder"
done

tj_nostage
tj_untouched
