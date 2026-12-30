#!/usr/bin/env bash
# 021_Jobs.sh - kfm's side of the job runner (stage 15; PLAN §6.2, §6.3), with the unit
# loaded in this shell (mutants.sh reaches every assertion). The runner itself is kcl's unit
# tjob, and its tests are its own (kcl/tjob/tests, 010_ and later); here is what kfm adds:
#   * the wrappers jobNew, jobStage, jobRun, jobEnd: the `.kfm-job-…` name, the answers in
#     REPLY, their rc, the jail (asked once, for a folder that could be used);
#   * the box's item from a `-v` line (fv.fm._jsrc) and its rows (tjob.state, _jbsay);
#   * the waits between two polls (fv.fm._appRead);
#   * the batch functions of the engines that refuse a batch nothing was noted of;
#   * the TUI (fm_run, the scripted terminal fva_events, an F12 hook): polls from Idle
#     (chained there too), from GetEvent under held keys (D40), a tool that closed its
#     output and runs on does not stop the polls; Esc, Ctrl+C, Alt+C and a click on
#     [Cancel] cancel, Enter does not; the end of the keys runs the job on to its end;
#     the dialog's rows (the item, `n of N`, the bar, `…`; a scan's `Scanning…` and its
#     count); one dialog a job, the count of a long scan moving in it, Esc in its second
#     run (a scan, a tool, a work batch), deleted before a question;
#   * kfm leaving mid-job — exit, SIGTERM, SIGKILL, with a staging folder and without —
#     leaves no process (the tool, its grandchild, the watchdog: by pid and by a nonce in
#     /proc's command lines) and no staging folder (the watchdog).
# Fake tools (ft, find: bash scripts written into the test's temp folder; ft first on PATH,
# find where a test puts it) print `-v` lines, sleep, exit with a chosen status, start a
# grandchild, print find's records. Every fixture is under the test's temp folder, KFM_JAIL
# is the fixture folder (fmt_jail) all along, the current folder a scratch one, the canary
# tree outside the jail checked last.

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fm_testlib.sh"
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fm_navlib.sh"
fm_init "$(basename "$0" .sh)" "$@"
fmn_init

# FM_FIRSTFAIL=1 in the environment: the first failed test ends the file (rc 1) - mutants.sh
if [[ -n ${FM_FIRSTFAIL-} ]]; then
    eval "fmmk_ff_$(declare -f kt_test_fail)"
    kt_test_fail() { fmmk_ff_kt_test_fail "$@"; exit 1; }
fi
TMP=$FVW_TMP
mkdir -p -- "$TMP/cwd" "$TMP/run"
cd "$TMP/cwd" || exit 1
WIN=0
if [[ $OSTYPE == cygwin* || $OSTYPE == msys* ]]; then WIN=1; fi
PROC=0
if [[ -r /proc/$BASHPID/stat ]]; then PROC=1; fi
MK=0
if (( PROC )) && [[ -r /proc/$BASHPID/environ ]]; then MK=1; fi
NONCE=kfmt021-$BASHPID-$EPOCHSECONDS
R=$TMP/run

# ---- the fake tools -----------------------------------------------------------
# ft nonce:N OP... — the OPs in order: p:TEXT (printf %b), sleep:S, pid:FILE ($$),
# gc:FILE (a grandchild: ft with the same nonce sleeping 60 s, its pid in FILE), close
# (stdout and stderr to /dev/null), orphan:FILE (ft sleeping 60 s, its output /dev/null,
# from a subshell that ends at once: 1's child; its pid in FILE), touch:FILE, exit:N. Its
# own PATH (this shell's first one) is in it: it runs under any PATH. The nonce: in its
# command line, and KFMT_NONCE in the environment of all it starts (never argv[0]: a
# multi-call coreutils, Alpine's, dispatches on it).
BIN=$TMP/bin
mkdir -p -- "$BIN"
{
    printf '#!%s\n' "$BASH"
    printf 'FT=%q PATH=%q\nexport KFMT_NONCE=%q\n' "$BIN/ft" "$PATH" "$NONCE"
    cat <<'EOF'
gcf() { "$FT" "$1" sleep:60 & printf '%s' "$!" > "$2"; }
orf() { ( "$FT" "$1" sleep:60 >/dev/null 2>&1 & printf '%s' "$!" > "$2" ); }
for op; do
    case $op in
        nonce:*) ;;
        p:*) printf '%b' "${op#p:}" ;;
        sleep:*) sleep "${op#sleep:}" ;;
        pid:*) printf '%s' "$$" > "${op#pid:}" ;;
        gc:*) gcf "$1" "${op#gc:}" ;;
        orphan:*) orf "$1" "${op#orphan:}" ;;
        close) exec >/dev/null 2>&1 ;;
        touch:*) : > "${op#touch:}" ;;
        exit:*) exit "${op#exit:}" ;;
    esac
done
exit 0
EOF
} > "$BIN/ft" && chmod +x "$BIN/ft" || exit 1
# find (in FB) — `-maxdepth` (the -printf probe): rc 0; else per absolute
# argument the records `0 5 d` and `1 9 f4` (the item on device 5, an entry
# of 4 bytes on device 9; without -printf: the path and path/x); FMSG=1: a
# message of find's after them (stderr); FSLEEP=FILE: its pid there, then it
# sleeps 60 s (exec, the nonce in its environment); rc FEXIT (0)
FB=$TMP/fbin
mkdir -p -- "$FB"
{
    printf '#!%s\n' "$BASH"
    printf 'NONCE=%q\n' "$NONCE"
    cat <<'EOF'
p=0
for a; do if [ "$a" = -maxdepth ]; then exit 0; elif [ "$a" = -printf ]; then p=1; fi; done
for a; do if [[ $a == /* ]]; then if (( p )); then printf '0 5 d\n1 9 f4\n'; else printf '%s\n' "$a" "$a/x"; fi; fi; done
if [[ -n ${FMSG-} ]]; then printf "find: '/x': Permission denied\n" >&2; fi
if [[ -n ${FSLEEP-} ]]; then printf '%s' "$$" > "$FSLEEP"; export KFMT_NONCE=$NONCE; exec sleep 60; fi
exit "${FEXIT:-0}"
EOF
} > "$FB/find" && chmod +x "$FB/find" || exit 1
export PATH="$BIN:$PATH"
F=(ft "nonce:$NONCE")

# ---- helpers ---------------------------------------------------------------------
ok() { kt_test_start "$1"; if eval "$2"; then kt_test_pass ok; else kt_test_fail "$2 [${3-}]"; fi; }
# t_alive PID — rc 0 while PID runs (kproc's check: a zombie is gone, '' none)
t_alive() { kproc.alive "$1"; }
# t_pid FILE — REPLY = the pid in FILE ('' none)
t_pid() { REPLY=''; if [[ -s $1 ]]; then { IFS= read -r -d '' REPLY || :; } < "$1"; fi; }
# t_gone FILE... — wait up to 15 s (wall clock: the forks of a slow runner do
# not stretch it toward LONG; a kill alone may take tjob._kill 5 s) for the
# pids in the FILEs to end; rc 0 all gone, else 1 and GONE names those left
GONE=''
t_gone() {
    local f a e=$(( ${EPOCHREALTIME//[!0123456789]/} + 15000000 ))
    while :; do
        a=0
        GONE=''
        for f; do t_pid "$f"; if t_alive "$REPLY"; then a=1 GONE+="${f##*/} $REPLY "; fi; done
        if (( ! a )); then return 0; fi
        if (( ${EPOCHREALTIME//[!0123456789]/} >= e )); then return 1; fi
        sleep 0.05
    done
}
# LONG — the seconds a tool (and a grandchild: 60, in ft) sleeps when the test
# ends it: far beyond t_gone's 15 s, so only a kill passes
LONG=60
# t_desc PID... — REPLY-free: prints each PID's stat (state, ppid) and command line
t_desc() { local p s c; for p; do s=$(< "/proc/$p/stat") 2>/dev/null; c=$(tr "\\0" " " < "/proc/$p/cmdline" 2>/dev/null); printf "{%s: %s | %s} " "$p" "${s#*) }" "$c"; done; }
# t_clear — wait up to 5 s for t_nonce to find nothing; REPLY what is left
t_clear() {
    local e=$(( ${EPOCHREALTIME//[!0123456789]/} + 5000000 ))
    while t_nonce; [[ -n $REPLY ]]; do
        if (( ${EPOCHREALTIME//[!0123456789]/} >= e )); then return 1; fi
        sleep 0.05
    done
}
# t_nonce — REPLY = the pids whose command line holds this file's nonce, or
# whose environment KFMT_NONCE is it ('' none, or no /proc). On the Windows
# runtimes the environment only of programs from this bash's own folder (all
# a job here starts is): that of a native one can end this very shell, status
# 129 (FM-N23; seen twice here, somebody's php beside the test)
t_nonce() {
    local d e m x u=''
    local -a c=() v=()
    REPLY=''
    (( PROC )) || return 0
    if (( WIN )); then IFS= read -r u 2>/dev/null < "/proc/$BASHPID/exename" || :; u=${u%/*}/; fi
    for d in /proc/[0123456789]*; do
        [[ -r $d/cmdline && ${d#/proc/} != "$BASHPID" ]] || continue
        c=() v=() m=0
        mapfile -d '' -t c 2>/dev/null < "$d/cmdline" || continue
        if [[ " ${c[*]-} " == *"$NONCE"* ]]; then m=1
        else
            if (( WIN )); then
                x=''
                IFS= read -r x 2>/dev/null < "$d/exename" || :
                [[ ${x%/*}/ == "$u" ]] || continue
            fi
            mapfile -d '' -t v 2>/dev/null < "$d/environ" || :
            for e in ${v[@]+"${v[@]}"}; do if [[ $e == "KFMT_NONCE=$NONCE" ]]; then m=1; break; fi; done
        fi
        if (( m )) && t_alive "${d#/proc/}"; then REPLY+="${d#/proc/} "; fi
    done
}
# t_reap — every process this file started that is left (by the pid files
# and the nonce) killed by pid; the jobs closed
t_reap() {
    local f p
    for f in "$R"/*.pid; do
        [[ -e $f ]] || continue
        t_pid "$f"
        if t_alive "$REPLY"; then kill -KILL "$REPLY" 2>/dev/null; fi
    done
    t_nonce
    for p in $REPLY; do kill -KILL "$p" 2>/dev/null; done
    # (a process stopped in its exec on a Windows runtime takes no signal: the
    # runtime's kill -f, TerminateProcess)
    if (( WIN )); then
        for f in "$R"/*.pid; do [[ -e $f ]] || continue; t_pid "$f"; if t_alive "$REPLY"; then env kill -f -KILL "$REPLY" >/dev/null 2>&1; fi; done
        t_nonce
        for p in $REPLY; do env kill -f -KILL "$p" >/dev/null 2>&1; done
    fi
}
t=$(trap -p EXIT)
eval "set -- $t"
trap "t_reap; ${3-}" EXIT
set --
# t_clean — the pid files gone, the job closed (jobEnd), JOB as new
t_clean() { rm -f -- "$R"/*; fv.fm.jobEnd >/dev/null 2>&1 || :; }
# t_tick — JTICK: TICK eval'd after each headless poll
TICK=''
t_tick() { if [[ -n $TICK ]]; then eval "$TICK"; fi; }
__FV_FM_JTICK=t_tick
# t_stages — REPLY = the .kfm-job-* entries in T
t_stages() {
    local e
    REPLY=''
    fmt__gl
    for e in "$T"/.kfm-job-*; do REPLY+="${e##*/} "; done
    fmt__gl_off
}
# jb OP... — a batch of ft (this file's nonce first); t_go — jobRun: RC, REPLY
# (__TJ_FG: the fake find below knows no --version)
__TJ_FG=1
jb() { tjob.add -- "${F[@]}" "$@"; }
t_go() { RC=0; fv.fm.jobRun || RC=$?; }
q=\'
# ---- fixtures ----
fmt_jail "$TMP/j" "$TMP/canary" || exit 1
T=$KFM_JAIL
O=$TMP/o
mkdir -p -- "$O"

kt_test_section "021: kfm's wrappers of the runner (jobNew, jobStage, jobRun, jobEnd)"
t_clean
fv.fm.jobNew Copy
fv.fm.jobStage "$T"; rc=$?; S=$REPLY
kt_test_start "jobStage T: made in T by this job (.kfm-job-PID-K, a folder, JOB[stage]), the watchdog started"
if [[ $rc == 0 && $S == "$T/.kfm-job-$BASHPID-"* && -d $S && ! -L $S && ${__TJ_JOB[stage]} == "$S" && ${__TJ_JOB[T]} == "$T" ]] \
    && t_alive "${__TJ_JOB[wpid]}"; then kt_test_pass "${S##*/}"
else kt_test_fail "rc $rc [$S] stage [${__TJ_JOB[stage]}] wpid [${__TJ_JOB[wpid]}]"; fi
fv.fm.jobEnd
fv.fm.jobNew Copy
fv.fm.jobStage "$T/nonexistent"; rc=$?; a=$REPLY
fv.fm.jobStage "$O"; rc2=$?; b=$REPLY
t_stages; c=$REPLY
fmt__gl; o=("$O"/.kfm*); fmt__gl_off
ok "jobStage of a T that is not a folder: notdir; of a T outside the jail: refused (fv.fm._jailD's word); nothing made" \
    '[[ $rc == 1 && $a == notdir && $rc2 == 1 && $b == outside && -z $c && ${#o[@]} == 0 ]]' "$rc $a $rc2 $b [$c] ${o[*]-}"
a=$(cd -- "${T%/*}" && { fv.fm.jobStage "${T##*/}"; printf '%s' "$? $REPLY"; }); t_stages; c=$REPLY
ok "jobStage of a folder by a path that is not absolute: refused by the runner with no word of its own, told as notdir; nothing made" \
    '[[ $a == "1 notdir" && -z $c ]]' "$a [$c]"
fv.fm.jobEnd
ok "jobStage without an open job: rc 1 busy" '! fv.fm.jobStage "$T" && [[ $REPLY == busy ]] && t_stages && [[ -z $REPLY ]]'
fv.fm.jobNew Copy
fv.fm.jobStage "$T"; S=$REPLY
mkdir -p -- "$O/.kfm-job-1-1" && : > "$O/.kfm-job-1-1/keep"
__TJ_JOB[stage]=$O/.kfm-job-1-1
fv.fm.jobEnd; rc=$?; y=$REPLY
ok "JOB[stage] a .kfm-job-* folder outside T: refused, kept" '[[ $rc == 1 && $y == refused && -e $O/.kfm-job-1-1/keep ]]' "$rc $y"
rm -rf -- "$S" "$O/.kfm-job-1-1"
__TJ_JOB[stage]=''
t_clean
fv.fm.jobNew -s Fail; jb p:'ok1\n'; jb p:'x\n' exit:5; jb "touch:$R/b3"
t_go; y="$RC $REPLY"
fv.fm.jobRun; y+=" $? $REPLY"
ok "jobRun: tjob.run's rc (2 stopped by -s, then 0 for the batches left), REPLY how many of the job's tools failed" '[[ $y == "2 1 0 1" && -e $R/b3 ]]' "$y"
fv.fm.jobEnd
fv.fm.jobRun; a=$?
fv.fm.jobNew A; b=$?
fv.fm.jobNew B; c=$?
fv.fm.jobEnd
ok "jobRun without an open job: rc 3; jobNew with one open: rc 1" '[[ $a$b$c == 301 ]]' "$a$b$c"
t_clean

# (kfm's jobStage: the jail)
JN=()
eval "t_jl_$(declare -f fv.fm._jailD)"
fv.fm._jailD() { JN+=("$1"); if [[ -n ${JNO-} ]]; then REPLY=outside; return 1; fi; t_jl_fv.fm._jailD "$@"; }
t_clean
fv.fm.jobNew Jail
r=0; fv.fm.jobStage "$T/nosuch" || r=$?; a=$REPLY
JNO=1; fv.fm.jobStage "$T" || r+=$?; a+=" $REPLY"; JNO=''; t_stages; b=$REPLY
fv.fm.jobStage "$T" || r+=$?; S=$REPLY
fv.fm.jobStage "$T" || r+=$?; a+=" $REPLY"
jb p:'x\n'; t_go; tjob.moved "$T"; fv.fm.jobEnd || r+=$?
ok "jobStage asks the jail for a folder it could use, once: no folder made where it says no (its word); asked neither for one that is not there, nor with a staging folder made, nor at the end" \
    '[[ $r == 111 && $a == "notdir outside busy" && -z $b && "${JN[*]}" == "$T $T" && ! -e $S ]]' "$r [$a] [$b] [${JN[*]}]"
eval "$(declare -f t_jl_fv.fm._jailD | sed '1s/t_jl_//')"

# (the tree the dialog's scans run over)
SC=$T/scan
mkdir -p -- "$SC/a b/sub"
printf '%10s' '' > "$SC/a b/f10"
printf '%20s' '' > "$SC/a b/sub/f20"
printf 'xyz' > "$SC/-lead"
NL=$SC/$'nl\nd'
if mkdir -- "$NL" 2>/dev/null && [[ -d $NL ]]; then printf '%7s' '' > "$NL/f7"; NLOK=1; else NL=$SC/nl-d; mkdir -- "$NL"; printf '%7s' '' > "$NL/f7"; NLOK=0; fi
IT=("$SC/a b" "$SC/-lead" "$SC/missing" "$NL")
IP=("$SC/a b" "$SC/-lead" "$SC/missing")
JPF0=1

kt_test_section "021: the -v lines' item (display only: crude, bounded)"
# t_src LINE — S1 = fv.fm._jsrc's REPLY, or <1> (rc 1)
t_src() { if fv.fm._jsrc "$1"; then S1=$REPLY; else S1='<1>'; fi; }
t_src "'a b' -> 'S/a b'"
ok "GNU: 'a b' -> 'S/a b' gives a b (the destination's last component)" '[[ $S1 == "a b" ]]' "$S1"
t_src "\$'caf\\303\\251 x' -> \$'S/caf\\303\\251 x'"
w=$'caf\xc3\xa9 x'
ok "GNU: \$'S/caf\\303\\251 x' (octal bytes) gives the UTF-8 name" '[[ $S1 == "$w" ]]' "$S1"
t_src "'a' -> 'S/a'\$'\\n''b'"
ok "GNU: 'S/a'\$'\\n''b' (quotes glued, another escape) gives a?b" '[[ $S1 == "a?b" ]]' "$S1"
t_src "renamed 'S/a' -> 'T/b'"
ok "mv: renamed 'S/a' -> 'T/b' gives b" '[[ $S1 == b ]]' "$S1"
t_src "dir/a b -> S/a b"
ok "BSD: dir/a b -> S/a b gives a b" '[[ $S1 == "a b" ]]' "$S1"
t_src "'d1' -> 'S/d1/'"
ok "a destination with a trailing / gives its last component" '[[ $S1 == d1 ]]' "$S1"
t_src "'u' -> ''"; a=$S1
t_src "plain words"; b=$S1
ok "nothing to show (rc 1): an empty destination, no arrow" '[[ $a$b == "<1><1>" ]]' "$a $b"
# (the critic's p4: a 16-level path of 255-byte names in \303\251 escapes, as the destination)
e=''
for (( i = 0; i < 85; i++ )); do e+='\303\251'; done
L="'/a' -> 'S"
for (( i = 0; i < 16; i++ )); do L+="'/'\$'$e'"; done
fv.fm._jsrc "$L"; rc=$?
t_blen() { local LC_ALL=C; n=${#1}; }; t_blen "$REPLY"
w=$'\xc3\xa9\xc3\xa9\xc3\xa9\xc3\xa9'
ok "a long line (${#L} bytes): only its last 256 bytes read, the escapes there decoded" '[[ $rc == 0 && $n -le 256 && $REPLY == *"$w" ]]' "rc $rc $n bytes"
printf -v z '%600s' ''
t_src "'a' -> 'S/${z// /z}'"
ok "a destination name of 600 bytes: its tail from the line's last 256 bytes" '[[ ${#S1} == 255 && $S1 == zzz* ]]' "${#S1}"
t_clean
fv.fm.jobNew Copy
fv.fm.jobStage "$T"; S=$REPLY
tjob.add -- cp -R -P -p -v -- "$SC/a b" "$S/"
fv.fm.jobRun; rc=$?
ok "… the dialog's item from cp's line: a name of the copy (the destination's last component)" '[[ $rc == 0 ]] && fv.fm._jsrc "${__TJ_JOB[cur]}" && [[ " a b sub f10 f20 " == *" $REPLY "* || $REPLY == "a b" ]]' "rc $rc [${__TJ_JOB[cur]}] [$REPLY]"
fv.fm.jobEnd

kt_test_section "021: the waits between two polls"
# w_ JTF AGE — the TIMEOUT fv.fm._appRead gives when the job has been silent AGE us (`usual`: none)
w_() {
    __FV_FM_JTF=$1
    __TJ_JOB=([st]=run [more]=0 [act]=$(( ${EPOCHREALTIME//[!0123456789]/} - $2 ))) __FV_FM_JB=([dlg]=x [last]=${EPOCHREALTIME//[!0123456789]/})
    fv.fm._appRead app
}
w=$(
    fv.app._progGetEvent() { printf '%s ' "${2-usual}"; FV_EV_WHAT=evNothing; }
    w_ 5000 0; w_ 5000 1000000; w_ 5000 -9000000; w_ 50000 0; w_ 50000 100000; w_ 50000 1000000
)
ok "5 ms at least; long silent, or the last output still to come (a clock set back): the usual wait; with the floor of bash 5.1 always the usual one" \
    '[[ $w == "0.00"[56]*" usual usual usual usual usual " ]]' "[$w]"
ok "… that floor on bash < 5.2 only" '(( __FV_FM_JTF == (BASH_VERSINFO[0] * 100 + BASH_VERSINFO[1] < 502 ? 50000 : 5000) ))' "$__FV_FM_JTF"
w=$(
    fv.app._progGetEvent() { FV_EV_WHAT=evKeyDown; }
    tjob.poll() { printf 'poll '; }
    fv.fm._jshow() { printf 'draw '; }
    e=${EPOCHREALTIME//[!0123456789]/}
    for a in 0 -200000 9000000; do
        __TJ_JOB=([st]=run [more]=0 [act]=$e) __FV_FM_JB=([dlg]=x [last]=$(( e + a )) [drawn]=$(( e + a )))
        fv.fm._appRead app
        printf '/'
    done
)
ok "after a key: no poll within 0.1 s of the last; one, and the rows drawn, after it, and when the last is still to come" \
    '[[ $w == "/poll draw /poll draw /" ]]' "[$w]"
# (bash 5.1 can lose the timeout of such a read: tjob.guard around each. g_ CALL…: one read by CALL, `(` the guard
# open, `)` closed, r the read)
g_() {
    __TJ_JOB=([st]=run [more]=0 [act]=${EPOCHREALTIME//[!0123456789]/}) __FV_FM_JB=([dlg]=x [last]=${EPOCHREALTIME//[!0123456789]/})
    "$@"
    printf '/'
}
w=$(
    tjob.guard() { if (( $# )); then printf '('; else printf ')'; fi; }
    tjob.poll() { :; }
    fv.app._progGetEvent() { printf r; __TJ_JOB[st]=done; FV_EV_WHAT=evNothing; return "$GR"; }
    for GR in 0 1; do g_ fv.fm._appRead app; g_ fv.fm._jquiet 9000000; done
)
ok "a key read of a running job, with its box and before it, lies between the two calls of tjob.guard; at the end of the keys too" \
    '[[ $w == "(r)/(r)/(r)/(r)/" ]]' "[$w]"
w=$(
    tjob.guard() { if (( $# )); then printf '('; else printf ')'; fi; }
    fv.fm._qs() { :; }; fv.fm._clRoute() { :; }; fv.fm._clShow() { :; }
    fv.app._appEvent() { printf h; }; fv.fm._resized() { printf d; }
    FV_EV_WHAT=evCommand FV_EV_COMMAND=cmResizeApp
    fv.fm._appEvent app
)
ok "a resize within that read: the guard is closed before the repaint" '[[ $w == ")hd" ]]' "[$w]"
t_clean

kt_test_section "021: the box's rows (tjob.state, _jbsay)"
# bx — the rows a box would show, `K text` a line (a stub of the dialog)
declare -A kfmtbox_data=([SizeX]=64)
t_clean
fv.fm.jobNew Rows
__FV_VW_LIVE[kfmtbox]=1 __FV_FM_JB[dlg]=kfmtbox
eval "t_bs_$(declare -f fv.fm._jset)"
fv.fm._jset() { if ! [ "${BS[$1]-}" = "$2" ]; then BS[$1]=$2 BR+="$1 $2|"; fi; }
BS=() BR=''
bx() { BR=''; fv.fm._jshow; REPLY=${BR%%'|2 '*}; REPLY=${REPLY%'|'}; if [[ $REPLY == '2 '* ]]; then REPLY=''; fi; }
tjob._add 0 10 cp; tjob._add 0 10 cp
__TJ_JOB[q]=0 __TJ_JOB[tool]=cp
bx; w="$REPLY/"
REPLY=r0 RESULT=r1; fv.fm._jbsay "Deleting"; w+="$REPLY$RESULT/"
bx; w+="$REPLY/"
tjob._line "'x' -> 'S/one'"; bx; w+="$REPLY/"
bx; w+="$REPLY/"
fv.fm._jbsay "Placing"; bx; w+="$REPLY/"
tjob._line "'x' -> 'S/one'"; bx; w+="$REPLY/"
ok "_jbsay's text shows until a progress line comes that is newer than the call; an older one does not come back, the same line again is a new one; REPLY and RESULT kept" \
    '[[ $w == "1 0 of 20/r0r1/0 Deleting/0 one|1 1 of 20//0 Placing/0 one|1 2 of 20/" ]]' "[$w]"
fv.fm._jbsay "Placing"
__FV_FM_BTX[0]='a and 3 more'; bx; w="$REPLY/"
__TJ_JOB[b]=1; bx; w+="$REPLY/"
__TJ_JOB[dw]=10; bx; w+="$REPLY/"
__TJ_JOB[dw]=99; bx; w+="$REPLY/"
ok "a batch's own text (BTX) before the job's; n of N at least the weight done, at most N" '[[ $w == "0 a and 3 more/0 Placing/1 10 of 20/1 20 of 20/" ]]' "[$w]"
__TJ_JOB[dw]=10
__TJ_JOB[q]=1 __TJ_JOB[sj]=2 __TJ_JOB[ents]=7 __TJ_I=(a b c d); bx; w="$REPLY/$BR/"
__TJ_JOB[q]=2 __TJ_JOB[m0]=4; bx; w+="$REPLY/"
__TJ_JOB[q]=3; tjob.progress 5 3; bx; w+="$REPLY/"
__FV_FM_SZN=12 __TJ_JOB[q]=4; bx; w+="$REPLY/$BR/"
D=$__FV_FM_DOTS
ok "a scan's rows, an inner batch's, a work batch's, a count's" \
    '[[ $w == "0 Scanning$D|1 7 entries/"*" 75%|/0 Verifying$D|1 6 of 16/1 5 of 5/0 Counting$D|1 12 entries/0 Counting$D|1 12 entries|/" ]]' "[$w]"
unset "__FV_VW_LIVE[kfmtbox]"
eval "$(declare -f t_bs_fv.fm._jset | sed '1s/t_bs_//')"
__FV_FM_JB[dlg]=''
t_clean

kt_test_section "021: the engines' batch functions"
CD=$T/hdir
mkdir -p -- "$CD"
tjob.hold "$CD"; CF=$RESULT
# (kfm's own, of a batch nothing was noted of)
: > "$CD/x"; mkdir -- "$CD/to"
t_clean
fv.fm.jobNew Unnoted
tjob.add -c "$CD" "$CF" -k -q fv.fm._jcdin -- mv -n -- ./x ./to
tjob.add -c "$CD" "$CF" -k -P fv.fm._jmsrc -- mv -n -- ./x ./to
t_go
ok "_jcdin and _jmsrc refuse a batch for which no folder was noted: nothing is run" \
    '[[ $RC == 0 && "${TJOB_STATUS[*]}" == "125 125" && "${TJOB_LINES[*]}" == "kfm: a folder in the target is no longer the one it was: nothing run kfm: the source folder is no longer the one it was: nothing run" && -e $CD/x && ! -e $CD/to/x ]]' \
    "rc $RC TJOB_STATUS [${TJOB_STATUS[*]}] TJOB_LINES [${TJOB_LINES[*]-}]"
t_clean
if [[ -n $CF ]]; then exec {CF}<&-; fi
rm -rf -- "$CD"

kt_test_section "021: the dialog (fm_run, the scripted terminal)"
# tjob — the F12 hook: a job (staged when TSTAGE), the batches TJOB (eval'd
# lines), jobRun; the results into tui.res; jobEnd
TSTAGE=1 TJOB=''
# The look at a hang (ledger FM-N33: a job of this part that never ended, seen
# twice on CI, the shell's place not to be told from the gate's dump). While
# HW is set, tjob says in hw.job that it runs and answers USR2 with its stack
# (t_stack: hw.stack); t_hw, a process of its own beside the test, sends it to
# a job that is HWT s old and notes the shell's state and CPU time before and
# after (hw.look). No stack in spite of the signal: bash itself hangs, not
# kfm's code
HW='' HWT=240
t_stack() {
    local i
    {
        printf 'st %s pid %s fd %s polls %s\n' "${__TJ_JOB[st]-}" "${__TJ_JOB[pid]-}" "${__TJ_JOB[fd]-}" "${__TJ_JOB[polls]-}"
        for (( i = 1; i < ${#FUNCNAME[@]}; i++ )); do printf '%s:%s\n' "${FUNCNAME[i]}" "${BASH_LINENO[i - 1]}"; done
    } >> "$TMP/hw.stack" 2>/dev/null
}
t_hw() {
    local j='' o='' t=0 n
    while [[ -e $TMP/hw.on ]] && kill -0 "$1" 2>/dev/null; do
        j=''
        if [[ -s $TMP/hw.job ]]; then j=$(< "$TMP/hw.job"); fi
        if [[ -z $j || $j != "$o" ]]; then o=$j t=$SECONDS
        elif (( SECONDS - t >= HWT )); then
            for n in 1 2 3; do
                { printf '%s: ' "$n"; cat "/proc/${j%% *}/stat" || ps -o pid=,stat=,time= -p "${j%% *}"; } >> "$TMP/hw.look" 2>&1
                kill -USR2 "${j%% *}" 2>/dev/null
                sleep 2
            done
            t=$(( SECONDS + 100000 ))
        fi
        sleep 1
    done
    rm -f -- "$TMP/hw.pid"
}
tjob() {
    local r=0
    if [[ -n $HW ]]; then trap t_stack USR2; printf '%s %s' "$BASHPID" "$EPOCHREALTIME" > "$TMP/hw.job"; fi
    fv.fm.jobNew 'Copy test' || :
    if (( TSTAGE )); then fv.fm.jobStage "$T" || :; printf '%s' "$REPLY" > "$R/stage"; fi
    eval "$TJOB"
    fv.fm.jobRun || r=$?
    printf '%s\0' "$r" "${__TJ_JOB[st]}" "${TJOB_STATUS[*]-}" "${__TJ_ST[*]-}" "${__TJ_EN[*]-}" "${__TJ_JOB[n]}" \
        "${__TJ_JOB[polls]}" "${__FV_FM_JB[epolls]}" "$__FV_VW_EOF" > "$R/tui.res"
    fv.fm.jobEnd || :
    if [[ -n $HW ]]; then rm -f -- "$TMP/hw.job"; trap - USR2; fi
}
HW=1
: > "$TMP/hw.on"; : > "$TMP/hw.pid"
# (not a child of this shell: no `wait` here meets it)
( t_hw "$$" </dev/null >/dev/null 2>&1 & )
HK[kbF12]=tjob
# the watchdog's pid into wd.pid whenever one starts (jobStage or jobRun)
eval "t_wd_$(declare -f tjob._wdon)"
tjob._wdon() { t_wd_tjob._wdon; printf '%s' "${__TJ_JOB[wpid]}" > "$R/wd.pid"; }
# the rows the dialog showed (fv.fm._jset: K TEXT, every call)
eval "t_js_$(declare -f fv.fm._jset)"
fv.fm._jset() { printf '%s\0' "$1$2" >> "$R/jset.log"; t_js_fv.fm._jset "$@"; }
# tidle / twait / tkeys — scripted-terminal steps: evNothing (Idle) while the
# job runs / until the grandchild's pid file is there; a key (F11, nothing
# binds it) while the job runs. Each at most 400 times (a bound file then).
# tsnap — the job's state into snap; tclick — a click on [Cancel]
TI=0
tidle() { if [ "${__TJ_JOB[st]-}" = run ]; then if (( TI++ < 400 )); then sleep 0.02; FVA_Q=(nothing 'run tidle' "${FVA_Q[@]}"); else : > "$R/bound"; fi; fi; }
twait() { if ! [[ -s $R/g.pid ]]; then if (( TI++ < 400 )); then sleep 0.02; FVA_Q=(nothing 'run twait' "${FVA_Q[@]}"); else : > "$R/bound"; fi; fi; }
tkeys() { if [ "${__TJ_JOB[st]-}" = run ]; then if (( TI++ < 400 )); then sleep 0.02; FVA_Q=('key kbF11' 'run tkeys' "${FVA_Q[@]}"); else : > "$R/bound"; fi; fi; }
tsnap() { printf '%s' "${__TJ_JOB[st]-}" > "$R/snap"; }
tclick() {
    fv.views.makeGlobal "${__FV_FM_JB[dlg]}__fvcancel" 2 0 >/dev/null || return 0
    FVA_Q=("down $FV_POINT_X $FV_POINT_Y" "up $FV_POINT_X $FV_POINT_Y" "${FVA_Q[@]}")
}
# tui EVENT... — fm_run on T with the scripted events (F12 first); TR the results, JS the rows
tui() {
    TR=() JS=()
    fva_events 'key kbF12' "$@"
    fm_run HOME=/nonexistent -- "$T" "$T"
    fva_noevents
    __FV_VW_EOF=0
    if [[ -f $R/tui.res ]]; then mapfile -d '' -t TR < "$R/tui.res"; fi
    if [[ -f $R/jset.log ]]; then mapfile -d '' -t JS < "$R/jset.log"; fi
}
# chained TR — rc 0: __TJ_ST[b] = __TJ_EN[b-1] in the words of TR[3] TR[4]
chained() {
    local -a s=(${TR[3]-}) e=(${TR[4]-})
    local b
    (( ${#s[@]} > 1 )) || return 1
    for (( b = 1; b < ${#s[@]}; b++ )); do [[ ${s[b]} == "${e[b - 1]-}" ]] || return 1; done
}
inl() { local -n a=$1; local x; for x in ${a[@]+"${a[@]}"}; do if [[ $x == $2 ]]; then return 0; fi; done; return 1; }

t_clean
# (each line shows for 1 s: a poll of a loaded FreeBSD VM came later than 0.3 s)
TJOB='tjob.add -- "${F[@]}" p:"${q}f1${q} -> ${q}S/f1${q}\\n" sleep:1
tjob.add -- "${F[@]}" p:"${q}f2${q} -> ${q}S/f2${q}\\n" sleep:1
tjob.add -- "${F[@]}" p:"${q}f3${q} -> ${q}S/f3${q}\\n" sleep:1 p:"${q}u${q} -> ${q}${q}\\n" sleep:1'
TI=0
tui 'run tidle'
t_stages; st=$REPLY
kt_test_start "polled by Idle (the keys idle): rc 0, all 3 batches, chained in Idle's polls too, before the end of the keys; the staging folder gone"
if [[ ${TR[0]-} == 0 && ${TR[1]-} == done && ${TR[2]-} == '0 0 0' && ${TR[8]-} == 0 && ! -e $R/bound && -z $st && ${TR[6]:-0} -gt 3 ]] && chained; then kt_test_pass "polls ${TR[6]}, __TJ_ST ${TR[3]} __TJ_EN ${TR[4]}"
else kt_test_fail "res [${TR[*]-}] bound $([[ -e $R/bound ]] && echo yes) stages [$st] rc $FM_RC err [$FM_ERR]"; fi
kt_test_start "the rows: the items f1 f2 f3, then '…' for a line that names nothing; '3 of 3'; the bar to 100%; the title on the screen"
if inl JS 0f1 && inl JS 0f2 && inl JS 0f3 && inl JS '0…' && inl JS '13 of 3' && inl JS '2*100%' && inl JS '1[12] of 3' && [[ $FM_FRAMES == *'Copy test'* ]]; then kt_test_pass ok
else kt_test_fail "rows [${JS[*]-}]"; fi
t_clean
TJOB='ISC=("$SC/a b" "$SC/-lead"); tjob.scan ISC; printf "%s" "$?|$RESULT|${TJOB_ENTRIES[*]}" > "$R/scan.res"'
TI=0
tui 'run tidle'
SR=''
if [[ -f $R/scan.res ]]; then SR=$(< "$R/scan.res"); fi
ok "a scan in the box: Scanning… and the count so far (5 entries at its end), the bar to 100%; tjob.scan rc 0, TJOB_ENTRIES 4 1" \
    '[[ $SR == "0|0|4 1" ]] && inl JS "0Scanning…" && inl JS "15 entries" && inl JS "2*100%"' "scan [$SR] rows [${JS[*]-}]"
t_clean
TJOB='tjob.add -- "${F[@]}" p:"${q}c1${q} -> ${q}S/c1${q}\\n" close sleep:3
tjob.add -- "${F[@]}" p:"${q}c2${q} -> ${q}S/c2${q}\\n"'
TI=0
tui 'run tidle'
# (a loaded Windows runner polls slower: 14 seen; a poll that waited would give ~4)
pm=15; if (( WIN )); then pm=8; fi
ok "a tool that closes its output and runs on 3 s: the polls go on meanwhile (no wait in a poll), then both batches end (rc 0, chained)" \
    '[[ ${TR[0]-} == 0 && ${TR[2]-} == "0 0" && ${TR[6]:-0} -gt $pm && ! -e $R/bound ]] && chained' "res [${TR[*]-}] polls ${TR[6]-}"
if (( ! PROC )); then
    # (no /proc/PID/stat, macOS and FreeBSD: a tool that has ended answers `kill -0` until bash has reaped it; here it does until tjob._reap's subshell)
    eval "t_al0_$(declare -f kproc.alive)"; eval "t_rp0_$(declare -f tjob._reap)"
    kproc.alive() { if [[ -n ${__TJ_JOB[pid]-} && $1 == "${__TJ_JOB[pid]}" && -z ${__TJ_JOB[fd]-} && ! -e $R/reaped ]]; then return 0; fi; t_al0_kproc.alive "$@"; }
    tjob._reap() { local a=${__TJ_JOB[rp]-}; t_rp0_tjob._reap; if [[ -n $a && ${__TJ_JOB[rp]} != "$a" ]]; then : > "$R/reaped"; fi; }
    t_clean
    TJOB='tjob.add -- "${F[@]}" p:"${q}c1${q} -> ${q}S/c1${q}\\n"
tjob.add -- "${F[@]}" p:"${q}c2${q} -> ${q}S/c2${q}\\n"'
    TI=0
    tui 'run tidle'
    ok "a tool that ended but was not reaped (the box): the polls have bash look for it, both batches end" '[[ ${TR[0]-} == 0 && ${TR[2]-} == "0 0" && -e $R/reaped && ! -e $R/bound ]]' "res [${TR[*]-}] reaped $([[ -e $R/reaped ]] && echo yes)"
    unset -f kproc.alive tjob._reap
    eval "$(declare -f t_al0_kproc.alive | sed '1s/t_al0_//')"; eval "$(declare -f t_rp0_tjob._reap | sed '1s/t_rp0_//')"
fi
t_clean
TJOB='tjob.add -- "${F[@]}" "pid:$R/t.pid" "gc:$R/g.pid" p:"${q}a${q} -> ${q}b${q}\\n" "sleep:$LONG"
tjob.add -- "${F[@]}" "touch:$R/never"'
# (the time holds the start of the TUI too: 16 s seen on a loaded Cygwin runner; the tool itself runs LONG)
dm=15; if (( WIN )); then dm=40; fi
for k in kbEsc kbCtrlC kbAltC click enter; do
    t_clean
    TI=0 t0=$SECONDS
    case $k in
        click) tui 'run twait' 'run tclick' ;;
        enter) tui 'run twait' 'key kbEnter' 'run tsnap' 'key kbEsc' ;;
        kbAltC) tui 'run twait' 'key kbAltC c' ;;
        *) tui 'run twait' "key $k" ;;
    esac
    dt=$(( SECONDS - t0 ))
    t_gone "$R/t.pid" "$R/g.pid"; g=$?
    t_clear; nz=$REPLY
    t_pid "$R/t.pid"; tp=$REPLY
    t_stages; st=$REPLY
    sn=''
    if [[ -f $R/snap ]]; then sn=$(< "$R/snap"); fi
    case $k in
        click) w='a click on [Cancel]' ;;
        enter) w='Enter (nothing: [Cancel] is not the default; the job still running after it), then Esc' ;;
        *) w=$k ;;
    esac
    kt_test_start "$w in the dialog: rc 1, the tool and its grandchild killed, the staging folder gone, the next batch never run$([[ $k == kbCtrlC ]] && echo ", the application's Ctrl+C count untouched")"
    if [[ ${TR[0]-} == 1 && ${TR[1]-} == cancel && ${TR[2]-} =~ ^[0123456789]+$ && ${TR[2]} -gt 128 && -n $tp && -z $st && ! -e $R/never && ! -e $R/bound && $dt -lt $dm && $FM_NCC == 0 && $g == 0 ]] \
        && [[ $k != enter || $sn == run ]] && ! t_alive "$tp" && { (( ! PROC )) || [[ -z $nz ]]; }; then kt_test_pass "TJOB_STATUS ${TR[2]}, ${dt} s"
    else kt_test_fail "res [${TR[*]-}] snap [$sn] tool $tp gone $g stages [$st] never $([[ -e $R/never ]] && echo ran) ${dt} s ncc $FM_NCC rc $FM_RC err [$FM_ERR] left [$nz]"; fi
    t_reap
done
t_clean
TJOB='tjob.add -- "${F[@]}" p:"${q}e1${q} -> ${q}S/e1${q}\\n" sleep:0.4
tjob.add -- "${F[@]}" p:"${q}e2${q} -> ${q}S/e2${q}\\n" sleep:0.4'
tui
t_stages; st=$REPLY
ok "the keys end while the job runs: the job runs on to its end (rc 0, both batches), its rows still drawn" \
    '[[ ${TR[0]-} == 0 && ${TR[2]-} == "0 0" && ${TR[8]-} == 1 && -z $st ]] && inl JS 0e2 && inl JS "12 of 2"' "res [${TR[*]-}] rows [${JS[*]-}]"
t_clean
TJOB='tjob.add -- "${F[@]}" p:"${q}k1${q} -> ${q}S/k1${q}\\n" sleep:0.5
tjob.add -- "${F[@]}" p:"${q}k2${q} -> ${q}S/k2${q}\\n" sleep:0.5'
TI=0
tui 'run tkeys'
ok "a held key (no evNothing, so no Idle): GetEvent polls (D40), the job ends before the keys do" \
    '[[ ${TR[0]-} == 0 && ${TR[2]-} == "0 0" && ${TR[7]:-0} -gt 0 && ${TR[8]-} == 0 && ! -e $R/bound ]]' "res [${TR[*]-}] bound $([[ -e $R/bound ]] && echo yes)"

kt_test_section "021: one dialog a job"
# BX: a line per TFmProgress made; at the job's end `left` when one is still there
eval "t_nr_$(declare -f fv.views._newReserved)"
fv.views._newReserved() { if [ "$2" = fmjob ]; then printf 'x' >> "$R/box"; fi; t_nr_fv.views._newReserved "$@"; }
eval "t_je_$(declare -f fv.fm.jobEnd)"
fv.fm.jobEnd() {
    local d=${__FV_FM_JB[dlg]-} r=0
    # (a cancel leaves none, even before the job is closed)
    if [[ ${__TJ_JOB[st]-} == cancel && -n $d ]]; then printf cancelled >> "$R/box"; fi
    t_je_fv.fm.jobEnd "$@" || r=$?
    if [[ -n $d && -n ${__FV_VW_LIVE[$d]-} ]]; then printf left >> "$R/box"; fi
    return "$r"
}
t_boxes() { REPLY=''; if [[ -f $R/box ]]; then REPLY=$(< "$R/box"); fi; }
# (fnd: `0 5 d`, then 4 times 60 entries, 0.4 s between)
FC=$TMP/fcount
mkdir -p -- "$FC"
{
    printf '#!%s\n' "$BASH"
    cat <<'EOF'
for a; do if [ "$a" = -maxdepth ]; then exit 0; fi; done
printf -v s '%60s' ''
printf '0 5 d\n'
for i in 1 2 3 4; do printf '%s' "${s// /1 5 f2$'\n'}"; sleep 0.4; done
EOF
} > "$FC/find" && chmod +x "$FC/find" || exit 1
t_two() { tjob.progress +1 3; (( __TJ_JOB[wn] < 3 )); }
for TSTAGE in 1 0; do
    t_clean
    TJOB='ISC=("$SC/a b"); __TJ_PF=1; PATH="$FC:$PATH" tjob.scan ISC; printf "%s" "${TJOB_ENTRIES[*]}|${TJOB_BYTES[*]}" > "$R/scan.res"
jb p:"${q}f1${q} -> ${q}S/f1${q}\\n"; fv.fm.jobRun; tjob.work t_two; jb p:"${q}f2${q} -> ${q}S/f2${q}\\n"'
    TI=0
    tui 'run tidle' 'run tidle' 'run tidle' 'run tidle'
    t_boxes; bx=$REPLY SR=''
    if [[ -f $R/scan.res ]]; then SR=$(< "$R/scan.res"); fi
    cn=() cp0=0 cb=''
    for x in ${JS[@]+"${JS[@]}"}; do if [[ $x == '1'*' entries' ]]; then x=${x#1} x=${x% entries}; if (( x != cp0 )); then cn+=("$x"); fi; if (( x < cp0 )); then cb=back; fi; cp0=$x; fi; done
    ok "a scan, a tool, a work batch, a tool$( (( TSTAGE )) || echo ' (no staging folder: the scan through the pipe)'): all in one dialog; the scan's count moves while find runs (3 values or more, up to 241)" \
        '[[ ${TR[0]-} == 0 && ${TR[1]-} == done && ${TR[2]-} == "0 0 0 0" && $bx == x && $SR == "241|480" && ${#cn[@]} -ge 3 && -z $cb && $cp0 == 241 ]] && inl JS 0f1 && inl JS 0f2 && inl JS "0Verifying…" && inl JS "13 of 3"' \
        "res [${TR[*]-}] boxes [$bx] scan [$SR] counts [${cn[*]-}] rows [${JS[*]-}]"
done
TSTAGE=1
# (tesc: Esc once the phase under test runs: PHF is there)
PHF=''
tesc() { if [[ -s $PHF ]]; then FVA_Q=('key kbEsc' "${FVA_Q[@]}"); elif (( TI++ < 400 )); then sleep 0.02; FVA_Q=(nothing 'run tesc' "${FVA_Q[@]}"); else : > "$R/bound"; fi; }
t_ever() { printf w > "$R/work"; tjob.progress +0 9; }
for ph in scan tool work; do
    t_clean
    TJOB='jb p:"${q}f1${q} -> ${q}S/f1${q}\\n"; fv.fm.jobRun; '
    case $ph in
        scan) PHF=$R/f.pid TJOB+='ISC=("$SC/a b"); __TJ_PF=1; FSLEEP=$R/f.pid PATH="$FB:$PATH" tjob.scan ISC' ;;
        tool) PHF=$R/t.pid TJOB+='jb "pid:$R/t.pid" "sleep:$LONG"; jb "touch:$R/never"' ;;
        work) PHF=$R/work TJOB+='tjob.work t_ever' ;;
    esac
    TI=0
    tui 'run tesc'
    t_boxes; bx=$REPLY
    t_gone "$R/f.pid" "$R/t.pid"; g=$?
    t_clear; nz=$REPLY
    t_stages; st=$REPLY
    ok "Esc in the dialog's second run, a $ph batch: rc 1, cancelled, nothing left running, no staging folder, still one dialog" \
        '[[ -s $PHF && ${TR[0]-} == 1 && ${TR[1]-} == cancel && $bx == x && $g == 0 && -z $st && ! -e $R/never && ! -e $R/bound ]] && { (( ! PROC )) || [[ -z $nz ]]; }' \
        "res [${TR[*]-}] boxes [$bx] gone $g [$GONE] stages [$st] left [$nz] bound $([[ -e $R/bound ]] && echo yes)"
    t_reap
done
t_clean
# (a question of the job's own: the dialog is gone under it, a new one after)
TJOB='jb p:"${q}f1${q} -> ${q}S/f1${q}\\n"; fv.fm.jobRun; D1=${__FV_FM_JB[dlg]}; printf "%s" "${D1:+box}" > "$R/d1"
fv.fm._ask Delete "Go on?"; printf "%s" "$?[${__FV_FM_JB[dlg]}${__FV_VW_LIVE[$D1]-}]" > "$R/d2"; jb p:"${q}f2${q} -> ${q}S/f2${q}\\n"'
TI=0
tui 'run tidle' 'key kbAltY y' 'run tidle'
t_boxes
ok "a question between two runs of a job: the dialog deleted before it, a second one after it" \
    '[[ ${TR[0]-} == 0 && $REPLY == xx && $(< "$R/d1") == box && $(< "$R/d2") == "0[]" ]]' "res [${TR[*]-}] boxes [$REPLY] [$(< "$R/d1")] [$(< "$R/d2")]"
# (the terminal narrower than the dialog: under the cover no key would reach
# it; a new one instead. trz: Esc once the tool runs, the resizes RZ first)
trz() { if [[ -s $PHF ]]; then FVA_Q=("${RZ[@]}" 'key kbEsc' "${FVA_Q[@]}"); elif (( TI++ < 400 )); then sleep 0.02; FVA_Q=(nothing 'run trz' "${FVA_Q[@]}"); else : > "$R/bound"; fi; }
PHF=$R/t.pid
for x in 'between two runs' 'and larger again, in the middle of a run'; do
    t_clean
    TJOB='jb p:"${q}f1${q} -> ${q}S/f1${q}\\n"; fv.fm.jobRun; '
    if [[ $x == between* ]]; then TJOB+='FVA_Q=("resize 50 20" "${FVA_Q[@]}"); fv.app._progGetEvent "$FV_APP" 0; ' RZ=(nothing) y=xx
    else RZ=('resize 50 20' nothing 'resize 80 24' nothing) y=xxx; fi
    TJOB+='jb "pid:$R/t.pid" "sleep:$LONG"'
    TI=0
    tui 'run trz'
    t_boxes; bx=$REPLY
    t_gone "$R/t.pid"; g=$?
    t_stages; st=$REPLY
    ok "the terminal narrower than the dialog $x: a new dialog each time, Esc cancels" \
        '[[ ${TR[0]-} == 1 && ${TR[1]-} == cancel && $bx == "$y" && $g == 0 && -z $st && ! -e $R/bound ]]' "res [${TR[*]-}] boxes [$bx] gone $g [$GONE] stages [$st]"
    t_reap
done
unset -f fv.views._newReserved fv.fm.jobEnd
__TJ_PF=''
eval "$(declare -f t_je_fv.fm.jobEnd | sed '1s/t_je_//')"
eval "$(declare -f t_nr_fv.views._newReserved | sed '1s/t_nr_//')"

HW=''
rm -f -- "$TMP/hw.on"
for (( i = 0; i < 200; i++ )); do [[ -e $TMP/hw.pid ]] || break; sleep 0.05; done
ok "no job of the dialog part hung for $HWT s (FM-N33)" '[[ ! -e $TMP/hw.look && ! -e $TMP/hw.stack ]]' \
    "$(cat "$TMP/hw.look" "$TMP/hw.stack" 2>/dev/null | tr '\n' '|')"

kt_test_section "021: kfm leaving in the middle of a job (S9: no process left)"
# (where the mark works, an orphan of the tool's too: only the watchdog's sweep finds it)
OR=()
if (( MK )); then OR=("orphan:$R/o.pid"); fi
TJOB='tjob.add -- "${F[@]}" ${OR[@]+"${OR[@]}"} "pid:$R/t.pid" "gc:$R/g.pid" "sleep:$LONG"'
for TSTAGE in 1 0; do
    if (( TSTAGE )); then ws='with a staging folder'; else ws='without a staging folder (the watchdog from jobRun)'; fi
    # (exit: the JTICK hook of a headless run in a subshell ends it)
    t_clean
    (
        trap - EXIT
        TICK='if [[ -s $R/g.pid ]]; then exit 0; fi'
        tjob
    ) </dev/null >/dev/null 2>&1
    t_gone "$R/t.pid" "$R/g.pid" "$R/o.pid" "$R/wd.pid"; g=$?
    for (( i = 0; i < 100; i++ )); do t_stages; [[ -z $REPLY ]] && break; sleep 0.05; done
    st=$REPLY
    t_clear; nz=$REPLY
    ok "exit with the job running, $ws: the tool, its grandchild and the watchdog gone, no staging folder, no process with this file's nonce" \
        '[[ $g == 0 && -s $R/t.pid && -s $R/wd.pid && -z $st && -z $nz ]] && { (( ! TSTAGE )) || [[ -s $R/stage ]]; }' "gone $g [$GONE] stages [$st] nonce [$nz]"
    t_reap
    for sig in TERM KILL; do
        t_clean
        (
            trap - EXIT
            fva_events 'key kbF12'
            fv.fm.main --fv-headless --fv-out "$TMP/bg.out" "$T" "$T"
        ) </dev/null >"$TMP/bg.log" 2>&1 &
        bg=$!
        for (( i = 0; i < 200; i++ )); do [[ -s $R/g.pid ]] && break; sleep 0.05; done
        { kill -"$sig" "$bg"; wait "$bg"; } 2>/dev/null
        t_gone "$R/t.pid" "$R/g.pid" "$R/o.pid" "$R/wd.pid"; g=$?
        for (( i = 0; i < 100; i++ )); do t_stages; [[ -z $REPLY ]] && break; sleep 0.05; done
        st=$REPLY
        t_clear; nz=$REPLY
        ok "kfm killed by SIG$sig with the job running, $ws: the tool, its grandchild and the watchdog gone, no staging folder, no process with the nonce" \
            '[[ $g == 0 && -s $R/t.pid && -s $R/wd.pid && -z $st && -z $nz ]] && { (( ! TSTAGE )) || [[ -s $R/stage ]]; }' \
            "gone $g [$GONE] stages [$st] nonce [$nz] $(t_desc $nz) tool $(<"$R/t.pid") gc $(<"$R/g.pid") wd $(<"$R/wd.pid") log [$(<"$TMP/bg.log")]"
        t_reap
    done
done
TSTAGE=1
# (killed after the fork, before kfm's own `p PID` to the watchdog — tjob._wd stops
# there —: once the tool runs, at once, and while an `env` that is slow to
# start is not the tool yet: no mark in its environment, on the Windows
# runtimes another start time than the one the watchdog noted)
SENV=$TMP/slowenv
mkdir -p -- "$SENV"
{ printf '#!%s\nprintf x > %q\nsleep 1\nexec %q "$@"\n' "$BASH" "$R/env.up" "$(type -P env)"; } > "$SENV/env" && chmod +x "$SENV/env" || exit 1
for x in "$R/g.pid" "$R/forked" "$R/env.up"; do
    t_clean
    rm -f -- "$R/env.up"
    sp=''
    if [[ $x == */env.up ]]; then sp=$SENV:; fi
    (
        trap - EXIT
        if [[ -n $sp ]]; then
            # (the watchdog reads its word before the first exec)
            PATH=$sp$PATH
            eval "t_ms_$(declare -f tjob._tell)"
            tjob._tell() { t_ms_tjob._tell "$@"; sleep 0.5; }
        fi
        eval "t_jw_$(declare -f tjob._wd)"
        tjob._wd() { if [[ $1 == 'p '[123456789]* ]]; then printf x > "$R/forked"; while :; do :; done; fi; t_jw_tjob._wd "$@"; }
        tjob
    ) </dev/null >/dev/null 2>&1 &
    bg=$!
    for (( i = 0; i < 400; i++ )); do [[ -s $x && -s $R/forked ]] && break; sleep 0.05; done
    { kill -KILL "$bg"; wait "$bg"; } 2>/dev/null
    # (left alone, the tool would be there by then)
    if [[ -n $sp ]]; then sleep 3; fi
    t_gone "$R/t.pid" "$R/g.pid" "$R/o.pid" "$R/wd.pid"; g=$?
    for (( i = 0; i < 100; i++ )); do t_stages; [[ -z $REPLY ]] && break; sleep 0.05; done
    st=$REPLY
    t_clear; nz=$REPLY
    ok "kfm killed between the fork of a batch and its own word of it to the watchdog (${x##*/}): the tool gone all the same, no staging folder" \
        '[[ -s $x && -s $R/wd.pid && $g == 0 && -z $st && -z $nz ]]' "gone $g [$GONE] stages [$st] nonce [$nz] $(t_desc $nz)"
    t_reap
done

t_clean
t_stages
ok "no staging folder left in T" '[[ -z $REPLY ]]' "$REPLY"
fmt_assert_untouched "$TMP/canary"
