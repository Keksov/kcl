#!/usr/bin/env bash
# Stage - the staging folder (tjob.stage, tjob.end) and its guard: only the folder the job
# made is removed; the watchdog's signals; who drives a run's polls (tjob.onWait) and what
# is left of a staging folder (tjob.onRemove).
# FM_TJOB_FILE=FILE: that copy of the unit (tj_testlib.sh).

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/tj_testlib.sh"
tj_init "$0" "$@"
tj_tools

kt_test_section "010: the staging folder (S4, S5)"
t_clean
# this job's watchdog lingers 0.5 s after its work at EOF (a slow runner's;
# its exit shadowed in the watchdog's process only): tjob.end's spin waits it out
JD0=$(declare -f tjob._dog)
eval "t_jdog0${JD0#tjob._dog}"
tjob._dog() { exit() { sleep 0.5; builtin exit "$@"; }; t_jdog0; }
tj_new
tj_stage "$T"; rc=$?; S=$REPLY
eval "$JD0"
kt_test_start "tjob.stage T: made in T by this job (.tj-job-PID-K, a folder, JOB[stage]), the watchdog started"
if [[ $rc == 0 && $S == "$T/.tj-job-$BASHPID-"* && -d $S && ! -L $S && ${__TJ_JOB[stage]} == "$S" && ${__TJ_JOB[T]} == "$T" ]] \
    && t_alive "${__TJ_JOB[wpid]}"; then kt_test_pass "${S##*/}"
else kt_test_fail "rc $rc [$S] stage [${__TJ_JOB[stage]}] wpid [${__TJ_JOB[wpid]}]"; fi
WP=${__TJ_JOB[wpid]}
# the signals sent once the watchdog ran its trap line (SigIgn in its
# /proc/PID/status: HUP INT PIPE TERM, 0x5003 everywhere; without one, 0.3 s):
# before it, they end it (README: a known limit)
t_ign() {
    local l f=0 e=$(( ${EPOCHREALTIME//[!0123456789]/} + 5000000 ))
    while [[ -r /proc/$1/status ]] && (( ${EPOCHREALTIME//[!0123456789]/} < e )); do
        while IFS= read -r l; do
            if [[ $l == SigIgn:* ]]; then f=1 l=${l#SigIgn:} l=${l//[[:space:]]/}; if (( (16#$l & 0x5003) == 0x5003 )); then return 0; fi; break; fi
        done < "/proc/$1/status"
        (( f )) || break
        sleep 0.02
    done
    (( f )) || sleep 0.3
}
t_ign "$WP"
{ kill -TERM "$WP"; kill -INT "$WP"; kill -HUP "$WP"; kill -PIPE "$WP"; } 2>/dev/null
sleep 0.3
ok "the watchdog ignores TERM, INT, HUP, PIPE (a signal to this shell's group must not end it first)" 't_alive "$WP"'
tj_stage "$T"; rc=$?
ok "a second tjob.stage in the same job: rc 1, busy, nothing made" '[[ $rc == 1 && $REPLY == busy ]] && t_stages && [[ $REPLY == "${S##*/} " ]]' "$rc $REPLY"
: > "$S/f"
tj_end; rc=$?
kt_test_start "tjob.end: the staging folder removed, the watchdog (one 0.5 s slow to end) ended by the time it returns (no wait for it after), the job idle"
if [[ $rc == 0 && ! -e $S && -z ${__TJ_JOB[stage]} && ${__TJ_JOB[st]} == idle ]] && ! t_alive "$WP"; then kt_test_pass ok
else kt_test_fail "rc $rc exists $([[ -e $S ]] && echo yes) st ${__TJ_JOB[st]} wd alive $(t_alive "$WP" && echo yes)"; rm -rf -- "$S"; fi
# the caller's noclobber: on macOS `> >(…)` is refused then, and a watchdog whose pipe was
# never opened here takes this shell for gone and removes the folder
set -C
tj_new
tj_stage "$T"; rc=$?; S=$REPLY
set +C
sleep 0.5
ok "under the caller's noclobber: the watchdog holds on, the staging folder stays" '[[ $rc == 0 && -n ${__TJ_JOB[wfd]} && -d $S ]] && t_alive "${__TJ_JOB[wpid]}"' "rc $rc wfd [${__TJ_JOB[wfd]}] $([[ -d $S ]] || echo gone)"
tj_end
# a read-only folder inside (only where chmod a-w takes: NTFS ignores it on folders, root writes anyway)
tj_new
tj_stage "$T"; S=$REPLY
mkdir -p -- "$S/ro/deep" && : > "$S/ro/deep/f" && chmod a-w "$S/ro/deep" "$S/ro"
kt_test_start "tjob.end: a read-only folder inside the staging folder (chmod -R u+w, a second rm)"
if [[ -w $S/ro ]]; then
    tj_end
    kt_test_pass "SKIP: ENV chmod a-w left the folder writable here (NTFS folders, or root)"
else
    tj_end; rc=$?
    if [[ $rc == 0 && ! -e $S ]]; then kt_test_pass ok; else kt_test_fail "rc $rc [$REPLY] exists $([[ -e $S ]] && echo yes)"; chmod -R u+w "$S" 2>/dev/null; rm -rf -- "$S"; fi
fi
tj_new
tj_stage "$T/nonexistent"; rc=$?; a=$REPLY
t_stages; c=$REPLY
ok "tjob.stage of a T that is not a folder: rc 1, notdir; nothing made" '[[ $rc == 1 && $a == notdir && -z $c ]]' "$rc $a [$c]"
a=$(cd -- "${T%/*}" && { RESULT=x; tjob.stage "${T##*/}"; printf '%s' "$? [$RESULT]"; }); t_stages; c=$REPLY
ok "tjob.stage of a folder by a path that is not absolute: rc 2, RESULT '', nothing made" \
    '[[ $a == "2 []" && -z $c ]]' "$a [$c]"
tj_end
ok "tjob.stage without an open job: rc 1 busy" '! tj_stage "$T" && [[ $REPLY == busy ]] && t_stages && [[ -z $REPLY ]]'

kt_test_section "010: the guard (S5): only the folder the job made"
mkdir -p -- "$O/victim" && : > "$O/victim/keep"
tj_new
tj_stage "$T"; S=$REPLY
rmdir -- "$S"
if mkl "$S" "$O/victim"; then
    tj_end; rc=$?; y=$REPLY
    kt_test_start "the staging folder swapped for a link (${LK[$S]}) named .tj-job-…: refused, the link and its target kept"
    if [[ $rc == 1 && $y == refused && -L $S && -e $O/victim/keep ]]; then kt_test_pass ok; else kt_test_fail "rc $rc [$y] link $([[ -L $S ]] && echo yes) keep $([[ -e $O/victim/keep ]] && echo yes)"; fi
    rm -f -- "$S" 2>/dev/null || rmdir -- "$S" 2>/dev/null
else
    tj_end
    kt_test_start "the staging folder swapped for a link"; kt_test_pass "SKIP: ENV no link could be made here"
fi
tj_new
tj_stage "$T"; S=$REPLY
mkdir -p -- "$O/.tj-job-1-1" && : > "$O/.tj-job-1-1/keep"
__TJ_JOB[stage]=$O/.tj-job-1-1
tj_end; rc=$?; y=$REPLY
ok "JOB[stage] a .tj-job-* folder outside T: refused, kept" '[[ $rc == 1 && $y == refused && -e $O/.tj-job-1-1/keep ]]' "$rc $y"
mkdir -p -- "$T/notjob" && : > "$T/notjob/keep"
tj_new
__TJ_JOB[stage]=$T/notjob __TJ_JOB[T]=$T
tj_end; rc=$?; y=$REPLY
ok "JOB[stage] a folder in T not named .tj-job-*: refused, kept" '[[ $rc == 1 && $y == refused && -e $T/notjob/keep ]]' "$rc $y"
__TJ_JOB[stage]=$T/notjob __TJ_JOB[T]=$T
tjob.isStage "$S"; rc=$?
ok "tjob.isStage of a .tj-job-* folder in T that is not JOB[stage] (another job's): no" '[[ $rc == 1 && -d $S ]]' "$rc"
rm -rf -- "$S" "$T/notjob" "$O/.tj-job-1-1"
__TJ_JOB[stage]=''
t_clean

kt_test_section "010: tjob.onWait, tjob.onRemove"
WN=0
w_f() { WN=$(( WN + 1 )); return 3; }
t_clean
r=0; tjob.onWait w_f || r=$?; tjob.onRemove w_f || r+=$?
tjob.new
tjob.onWait t_nosuch || r+=$?; tjob.onRemove t_nosuch || r+=$?
ok "tjob.onWait and tjob.onRemove without a job, or with no such function: rc 2" '[[ $r == 2222 ]]' "$r"
jb sleep:0.3 "touch:$R/w1"
jb "touch:$R/w2"
rc=0; tjob.run || rc=$?
ok "tjob.run without a function polls by itself" '[[ $rc == 0 && "${TJOB_STATUS[*]}" == "0 0" && -e $R/w2 && $WN == 0 ]]' "rc $rc TJOB_STATUS [${TJOB_STATUS[*]}]"
rm -f -- "$R/w1" "$R/w2"
tjob.onWait w_f; r=$?
jb sleep:0.3 "touch:$R/w1"
jb "touch:$R/w2"
rc=0; tjob.run || rc=$?
ok "a function that returns early is called once; the job is polled to its end all the same" '[[ $r == 0 && $rc == 0 && $RESULT == 0 && $WN == 1 && "${TJOB_STATUS[*]}" == "0 0 0 0" && -e $R/w2 ]]' "rc $rc WN $WN TJOB_STATUS [${TJOB_STATUS[*]}]"
w=$( set -e; jb sleep:0.2; tjob.run; echo "on ${TJOB_STATUS[4]}" )
ok "… its status ends no shell (set -e)" '[[ $w == "on 0" ]]' "[$w]"
WN=0
tjob.add -- tj-no-such-fn-tool
rc=0; tjob.run || rc=$?; r=$RESULT; tjob.run || rc+=$?
ok "not called for a job that is over at once (a tool that is not there), nor with no batch waiting" '[[ $rc == 0 && $r == 1 && $WN == 0 && ${TJOB_STATUS[4]} == 127 ]]' "rc $rc $r WN $WN TJOB_STATUS [${TJOB_STATUS[*]}]"
w_c() { tjob.onWait w_f || WN=$?; tjob.poll 0; tjob.cancel; }
tjob.onWait w_c
jb "sleep:$LONG"
rc=0; tjob.run || rc=$?
ok "one that cancels the job: rc 1; tjob.onWait while the job runs: rc 2" '[[ $rc == 1 && $WN == 2 ]] && tjob.isCancelled' "rc $rc WN $WN"
tjob.end

# (what is left of the staging folder: an `rm` that leaves it, RMK times; the second time RMF makes something of it)
RB=$TMP/rmbin
mkdir -p -- "$RB"
{
    printf '#!%s\nREAL=%q K=%q\n' "$BASH" "$(type -P rm)" "$R0/rmk"
    cat <<'EOF'
n=0
if [[ -s $K ]]; then read -r n < "$K"; fi
if [[ ${!#} == */.tj-job-* ]] && (( n > 0 )); then
    printf '%s\n' "$(( n - 1 ))" > "$K"
    if [[ $n == 1 && -s $K.file ]]; then "$REAL" -rf -- "${!#}"; : > "${!#}"; fi
    exit 1
fi
exec "$REAL" "$@"
EOF
} > "$RB/rm" && chmod +x "$RB/rm" || exit 1
RL=$R0/rm.log
RMR=$(type -P rm)
# (not `command -p`: bash 5.1 takes the remembered path, the stand-in, there too)
r_f() { printf '%s %s\n' "$BASHPID" "$1" >> "$RL"; if [[ -z ${RKEEP-} ]]; then "$RMR" -rf -- "$1"; fi; return 1; }
# rj N — a job with a staging folder S, r_f its function, whose rm leaves the folder N times
rj() { t_clean; rm -f -- "$RL" "$R0/rmk.file"; tjob.new -m tj; tjob.onRemove r_f; tjob.stage "$T"; S=$RESULT; : > "$S/x"; printf '%s\n' "$1" > "$R0/rmk"; }
P0=$PATH
rj 0; r=0; tjob.onRemove r_f || r=$?
PATH=$RB:$P0; hash -r; rc=0; tjob.end || rc=$?; tjob.get why; a=$RESULT; PATH=$P0; hash -r
ok "tjob.onRemove's function: not called when rm removed the folder; once there is a watchdog it cannot be set (rc 2)" '[[ $rc == 0 && ! -e $S && ! -e $RL && $r == 2 ]]' "rc $rc $a r $r"
rj 1; PATH=$RB:$P0; hash -r; rc=0; tjob.end || rc=$?; tjob.get why; a=$RESULT; PATH=$P0; hash -r
ok "… nor when the second rm did" '[[ $rc == 0 && ! -e $S && ! -e $RL ]]' "rc $rc $a"
rj 9; PATH=$RB:$P0; hash -r; rc=0; tjob.end || rc=$?; tjob.get why; a=$RESULT; PATH=$P0; hash -r
ok "… called once, with its path, when both left something; the folder gone then: tjob.end's rc 0, whatever it returned" '[[ $rc == 0 && ! -e $S && $(< "$RL") == "$BASHPID $S" ]]' "rc $rc $a [$(cat "$RL" 2>&1)]"
rj 9; RKEEP=1; PATH=$RB:$P0; hash -r; rc=0; tjob.end || rc=$?; tjob.get why; a=$RESULT; PATH=$P0; hash -r; RKEEP=''
ok "… and still there after it: rc 1, kept" '[[ $rc == 1 && $a == kept && -d $S && $(< "$RL") == "$BASHPID $S" ]]' "rc $rc $a"
rm -rf -- "$S"
rj 2; printf 1 > "$R0/rmk.file"; PATH=$RB:$P0; hash -r; rc=0; tjob.end || rc=$?; tjob.get why; a=$RESULT; PATH=$P0; hash -r
ok "… not called for what is no longer the staging folder (a file of its name after the second rm)" '[[ $rc == 1 && $a == kept && -f $S && ! -e $RL ]]' "rc $rc $a [$(cat "$RL" 2>&1)]"
rm -f -- "$S"
t_clean; rm -f -- "$RL" "$R0/rmk.file"
( trap - EXIT; PATH=$RB:$P0; hash -r; tjob.new -m tj; tjob.onRemove r_f; tjob.stage "$T"; : > "$RESULT/x"; printf '9\n' > "$R0/rmk"; printf '%s %s' "$BASHPID" "$RESULT" > "$R0/rk"; while :; do sleep 0.1; done ) </dev/null >/dev/null 2>&1 &
bg=$!
for (( i = 0; i < 200; i++ )); do [[ -s $R0/rk ]] && break; sleep 0.05; done
{ kill -KILL "$bg"; wait "$bg"; } 2>/dev/null
x=$(cat "$R0/rk"); S=${x#* }
for (( i = 0; i < 200; i++ )); do if [[ ! -e $S && -e $RL ]]; then break; fi; sleep 0.05; done
y=$(cat "$RL" 2>/dev/null)
ok "… the watchdog calls it too, when the shell was killed outright" '[[ -n $S && ! -e $S && $y == *" $S" && ${y%% *} != "${x%% *}" ]]' "[$x] [$y] $(ls -A "$T")"
printf '0\n' > "$R0/rmk"

tj_nostage
tj_untouched
