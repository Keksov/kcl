#!/usr/bin/env bash
# 021_Jobs.sh - the job runner (stage 15; PLAN §6.2 S4 S5 S9-S12, §6.3, Q3),
# with the unit loaded in this shell (mutants.sh reaches every assertion).
# Fake tools (ft, fa, find, ps: bash scripts written into the test's temp
# folder, ft and fa first on PATH, find and ps where a test puts them) print
# `-v` lines, sleep, exit with a chosen status, ignore SIGTERM (and fork on
# it), start a grandchild, record their argv and environment, print find's
# records, list the processes; fmt_slow_tools' shim for a real `cp -v` job.
# Every fixture is under the test's temp folder, KFM_JAIL is the fixture
# folder (fmt_jail) all along, the current folder a scratch one, the canary
# tree outside the jail checked last.
#   * staging: made in T (mkdir, the name, the watchdog), busy, notdir, a T
#     outside the jail, removed by jobEnd (a read-only folder inside, where
#     chmod takes), the watchdog (a slow one) ended by then; the guard: a link named
#     .kfm-job-…, a folder outside T, a name that is not .kfm-job-* — each
#     refused and left as it is; another job's folder in T;
#   * the pre-scan (scan batches of find): counts with a space, a leading
#     `-`, a newline in names, an item not there, bytes and the device mark
#     where -printf works, '' without it (both paths forced); split over
#     several finds; another device (TJOB_MOUNTS 1) and find's status through a fake
#     find; a message of find's (-print); cancel in the middle; a relative item;
#   * the splitter: the count and the byte limits (C-locale bytes), an item
#     over the limit alone, names never split (a real run of 450 argv items);
#   * the tools' environment (every batch): LC_ALL=C, MSYS and CYGWIN
#     winsymlinks:nativestrict, stdin /dev/null (this shell's stdin is not),
#     no fd of kfm's beyond 0-2, stdbuf where it is found;
#   * chained batches: each starts in the poll the one before ended in;
#   * wait by pid: a trapped signal in the middle of the wait (the retry);
#   * a failing batch: recorded and the job goes on; -s stops it (and jobRun
#     goes on from there); a tool not found (127); the messages kept,
#     sanitized, at most __TJ_LMAX;
#   * the `-v` lines' item (crude, the last 256 bytes); a line split across
#     two reads, a lone UTF-8 lead byte at a read's end, a 4096-byte slice
#     ending inside a character, CRLF, the last line without LF, the 16 KiB
#     cut; a UI poll's 30 ms budget (by polls); polls never fork (PATH
#     without tools, a command_not_found_handle);
#   * a live output file: read while its batch runs, a line in two writes, the
#     last one without LF, no file: the pipe; a scan both ways the same; every
#     line of mapfile's in two elements; a find that is not GNU's: the pipe;
#   * the waits between two polls, their floor, a clock that was set back;
#   * cancel (headless, through JTICK): the tool and its grandchild killed
#     (SIGTERM: 143), SIGTERM ignored -> SIGKILL, a child forked on SIGTERM
#     killed too, the tree read with ps (a fake ps), two quiet rounds, the staging folder
#     removed, the later batches never run, nothing outside touched; a tool
#     the cancel cannot kill left to the watchdog; the sweep for the mark
#     beside a native program whose environ ends its reader (FM-N23);
#   * the TUI (fm_run, the scripted terminal fva_events, an F12 hook): polls
#     from Idle (chained there too), from GetEvent under held keys (D40), a
#     tool that closed its output and runs on does not stop the polls; Esc,
#     Ctrl+C, Alt+C and a click on [Cancel] cancel, Enter does not; the end
#     of the keys runs the job on to its end; the dialog's rows (the item,
#     `n of N`, the bar, `…`; a scan's `Scanning…` and its count); one dialog
#     a job, the count of a long scan moving in it, Esc in its second run (a
#     scan, a tool, a work batch), deleted before a question;
#   * the calls of who runs a job: each option of tjob.add by itself, all of
#     them from a work function, refused from outside while the job runs and
#     when malformed (nothing added); tjob.scan -d; tjob.get of every key and of
#     others; tjob.keep with a cancel; tjob.moved (the same folder, one renamed, one
#     without the staging folder, with another one, with a link: nothing
#     removed); the caller's own trap for USR1 set again;
#   * kfm leaving mid-job — exit, SIGTERM, SIGKILL, with a staging folder
#     and without — leaves no process (the tool, its grandchild, the
#     watchdog: by pid and by a nonce in /proc's command lines) and no
#     staging folder (the watchdog).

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
NONCE=kfmt021-$BASHPID-$EPOCHSECONDS
R=$TMP/run

# ---- the fake tools -----------------------------------------------------------
# ft nonce:N OP... — the OPs in order: p:TEXT (printf %b), rep:N:C (C N
# times), sleep:S, pid:FILE ($$), gc:FILE (a grandchild: ft with the same
# nonce sleeping 60 s, its pid in FILE), env:FILE (NUL-separated: LC_ALL,
# MSYS, CYGWIN, _STDBUF_O, a read of stdin "rc:text", the open fds), close
# (stdout and stderr to /dev/null), sig:SIG:PID, trapterm (SIGTERM ignored,
# also by what it starts), termgc:FILE (on SIGTERM: a gc:FILE child, after
# the signal), orphan:FILE (ft sleeping 60 s, its output /dev/null, from a
# subshell that ends at once: 1's child; its pid in FILE, FILE.term written
# when it gets SIGTERM), termorph:FILE (on SIGTERM: an orphan:FILE, then
# exit 143), termlog:FILE (on SIGTERM: FILE written, exit 143), touch:FILE,
# wf:FILE (waits up to 10 s for it), deaf:FILE (dff below), exit:N. Its
# own PATH (this shell's first one) is in it: it runs under any PATH. The
# nonce: in its command line, and KFMT_NONCE in the environment of all it
# starts (never argv[0]: a multi-call coreutils, Alpine's, dispatches on it).
# fa LOG ARG... — appends "@@" ARG... (NUL-ended) to LOG
BIN=$TMP/bin
mkdir -p -- "$BIN"
{
    printf '#!%s\n' "$BASH"
    printf 'FT=%q PATH=%q\nexport KFMT_NONCE=%q\n' "$BIN/ft" "$PATH" "$NONCE"
    cat <<'EOF'
gcf() { "$FT" "$1" sleep:60 & printf '%s' "$!" > "$2"; }
orf() { ( "$FT" "$1" "termlog:$2.term" sleep:60 >/dev/null 2>&1 & printf '%s' "$!" > "$2" ); }
# dff FILE: a child deaf to every signal, its pid in FILE (FILE.none: none in
# 40 tries); the Windows runtimes only. A bash that writes its pid and execs
# sleep gets SIGSTOP 0-3 ms after the write (its exec under way), then
# tjob._kill's order: 30 ms, TERM + CONT, STOP + KILL rounds. One still
# alive after them is stopped for good: only kill -f (TerminateProcess) ends it
dff() {
    local j n p e
    for (( j = 0; j < 40; j++ )); do
        rm -f -- "$1.p"
        bash -c 'printf "%s" "$$" > "$1"; exec sleep 60' x "$1.p" </dev/null >/dev/null 2>&1 &
        p=$!
        for (( n = 0; n < 100000; n++ )); do [[ -s $1.p ]] && break; done
        e=$(( ${EPOCHREALTIME//[!0123456789]/} + RANDOM % 3000 )); while (( ${EPOCHREALTIME//[!0123456789]/} < e )); do :; done
        kill -STOP "$p" 2>/dev/null
        e=$(( ${EPOCHREALTIME//[!0123456789]/} + 30000 )); while (( ${EPOCHREALTIME//[!0123456789]/} < e )); do :; done
        kill -TERM "$p" 2>/dev/null; kill -CONT "$p" 2>/dev/null
        for (( n = 0; n < 10; n++ )); do kill -0 "$p" 2>/dev/null || break; sleep 0.05; done
        for (( n = 0; n < 5; n++ )); do kill -0 "$p" 2>/dev/null || break; kill -STOP "$p" 2>/dev/null; kill -KILL "$p" 2>/dev/null; sleep 0.1; done
        if kill -0 "$p" 2>/dev/null; then rm -f -- "$1.p"; printf '%s' "$p" > "$1"; return 0; fi
        wait "$p" 2>/dev/null
    done
    rm -f -- "$1.p"; : > "$1.none"
}
for op; do
    case $op in
        nonce:*) ;;
        p:*) printf '%b' "${op#p:}" ;;
        rep:*) v=${op#rep:}; printf -v s '%*s' "${v%%:*}" ''; printf '%s' "${s// /${v#*:}}" ;;
        sleep:*) sleep "${op#sleep:}" ;;
        deaf:*) dff "${op#deaf:}" ;;
        pid:*) printf '%s' "$$" > "${op#pid:}" ;;
        gc:*) gcf "$1" "${op#gc:}" ;;
        orphan:*) orf "$1" "${op#orphan:}" ;;
        termorph:*) to=${op#termorph:}; trap 'orf "$1" "$to"; exit 143' TERM ;;
        termlog:*) tl=${op#termlog:}; trap 'printf t > "$tl"; exit 143' TERM ;;
        env:*)
            x='' r=0
            IFS= read -r x || r=$?
            fds=' '
            if [[ -d /proc/$$/fd ]]; then for d in /proc/$$/fd/*; do fds+="${d##*/} "; done; fi
            printf '%s\0' "${LC_ALL-unset}" "${MSYS-unset}" "${CYGWIN-unset}" "${_STDBUF_O-unset}" "$r:$x" "$fds" > "${op#env:}" ;;
        close) exec >/dev/null 2>&1 ;;
        sig:*) v=${op#sig:}; kill -"${v%%:*}" "${v#*:}" ;;
        trapterm) trap '' TERM ;;
        termgc:*) tg=${op#termgc:}; trap 'gcf "$1" "$tg"' TERM ;;
        touch:*) : > "${op#touch:}" ;;
        wf:*) for (( i = 0; i < 200; i++ )); do [[ -e ${op#wf:} ]] && break; sleep 0.05; done ;;
        exit:*) exit "${op#exit:}" ;;
    esac
done
exit 0
EOF
} > "$BIN/ft" && chmod +x "$BIN/ft" || exit 1
{
    printf '#!%s\n' "$BASH"
    printf '%s\n' 'log=$1; shift; printf "%s\0" @@ "$@" >> "$log"'
} > "$BIN/fa" && chmod +x "$BIN/fa" || exit 1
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
# ps (in PB) — `PID PPID` lines from /proc (the Windows runtimes' ppid file,
# else stat's field 4), as `ps -A -o pid= -o ppid=` prints them
PB=$TMP/psbin
mkdir -p -- "$PB"
{
    printf '#!%s\n' "$BASH"
    cat <<'EOF'
for d in /proc/[0-9]*; do
    p=''
    if [[ -r $d/ppid ]]; then read -r p < "$d/ppid" 2>/dev/null
    elif [[ -r $d/stat ]]; then read -r s < "$d/stat" 2>/dev/null; s=${s##*) }; s=${s#* }; p=${s%% *}; fi
    if [[ -n $p ]]; then printf '%6s %6s\n' "${d#/proc/}" "$p"; fi
done 2>/dev/null
EOF
} > "$PB/ps" && chmod +x "$PB/ps" || exit 1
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
# t_u8 — rc 0: LC_ALL=$1 is a UTF-8 locale here
t_u8() { local LC_ALL=$1 x=$'\xc3\xa9'; (( ${#x} == 1 )); } 2>/dev/null
U8=''
for l in C.UTF-8 en_US.UTF-8 C.utf8 en_US.utf8; do if t_u8 "$l"; then U8=$l; break; fi; done
# t_env FILE — E = the record ft env:FILE wrote
t_env() { E=(); mapfile -d '' -t E 2>/dev/null < "$1" || :; }
# jb OP... — a batch of ft (this file's nonce first); t_go — jobRun: RC, REPLY
# (__TJ_FG: the fake finds below know no --version; its own test empties it)
__TJ_FG=1
jb() { tjob.add -- "${F[@]}" "$@"; }
t_go() { RC=0; fv.fm.jobRun || RC=$?; }
q=\'
declare -A LK=()
# mkl LINK TARGET — a link to the folder TARGET (020's: native, the runtime's own, a junction); rc 1 none
mkl() {
    local c a b
    fmt__under "$1" || return 2
    if MSYS=winsymlinks:nativestrict CYGWIN=winsymlinks:nativestrict ln -s -- "$2" "$1" 2>/dev/null && [[ -L $1 ]]; then LK[$1]=native; return 0; fi
    if [[ -e $1 && ! -L $1 ]]; then rm -rf -- "$1"; fi
    if env -u MSYS -u CYGWIN ln -s -- "$2" "$1" 2>/dev/null && [[ -L $1 ]]; then LK[$1]=own; return 0; fi
    if [[ -e $1 && ! -L $1 ]]; then rm -rf -- "$1"; fi
    (( WIN )) && type -P cygpath >/dev/null || return 1
    c=$(cygpath -u "${SYSTEMROOT:-C:/Windows}")/System32/cmd.exe a=$(cygpath -w "$1") b=$(cygpath -w "$2")
    [[ -x $c && $a != *' '* && $b != *' '* ]] || return 1
    MSYS2_ARG_CONV_EXCL='*' "$c" /c "mklink /J $a $b" >/dev/null 2>&1 </dev/null
    if [[ -L $1 ]]; then LK[$1]=junction; return 0; fi
    return 1
}

# ---- fixtures ----
fmt_jail "$TMP/j" "$TMP/canary" || exit 1
T=$KFM_JAIL
O=$TMP/o
mkdir -p -- "$O"

kt_test_section "021: the staging folder (S4, S5)"
t_clean
# this job's watchdog lingers 0.5 s after its work at EOF (a slow runner's;
# its exit shadowed in the watchdog's process only): jobEnd's spin waits it out
JD0=$(declare -f tjob._dog)
eval "t_jdog0${JD0#tjob._dog}"
tjob._dog() { exit() { sleep 0.5; builtin exit "$@"; }; t_jdog0; }
fv.fm.jobNew Copy
fv.fm.jobStage "$T"; rc=$?; S=$REPLY
eval "$JD0"
kt_test_start "jobStage T: made in T by this job (.kfm-job-PID-K, a folder, JOB[stage]), the watchdog started"
if [[ $rc == 0 && $S == "$T/.kfm-job-$BASHPID-"* && -d $S && ! -L $S && ${__TJ_JOB[stage]} == "$S" && ${__TJ_JOB[T]} == "$T" ]] \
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
ok "the watchdog ignores TERM, INT, HUP, PIPE (a signal to kfm's group must not end it first)" 't_alive "$WP"'
fv.fm.jobStage "$T"; rc=$?
ok "a second jobStage in the same job: rc 1, busy, nothing made" '[[ $rc == 1 && $REPLY == busy ]] && t_stages && [[ $REPLY == "${S##*/} " ]]' "$rc $REPLY"
: > "$S/f"
fv.fm.jobEnd; rc=$?
kt_test_start "jobEnd: the staging folder removed, the watchdog (one 0.5 s slow to end) ended by the time it returns (no wait for it after), the job idle"
if [[ $rc == 0 && ! -e $S && -z ${__TJ_JOB[stage]} && ${__TJ_JOB[st]} == idle ]] && ! t_alive "$WP"; then kt_test_pass ok
else kt_test_fail "rc $rc exists $([[ -e $S ]] && echo yes) st ${__TJ_JOB[st]} wd alive $(t_alive "$WP" && echo yes)"; rm -rf -- "$S"; fi
# a read-only folder inside (only where chmod a-w takes: NTFS ignores it on folders, root writes anyway)
fv.fm.jobNew Copy
fv.fm.jobStage "$T"; S=$REPLY
mkdir -p -- "$S/ro/deep" && : > "$S/ro/deep/f" && chmod a-w "$S/ro/deep" "$S/ro"
kt_test_start "jobEnd: a read-only folder inside the staging folder (chmod -R u+w, a second rm)"
if [[ -w $S/ro ]]; then
    fv.fm.jobEnd
    kt_test_pass "SKIP: ENV chmod a-w left the folder writable here (NTFS folders, or root)"
else
    fv.fm.jobEnd; rc=$?
    if [[ $rc == 0 && ! -e $S ]]; then kt_test_pass ok; else kt_test_fail "rc $rc [$REPLY] exists $([[ -e $S ]] && echo yes)"; chmod -R u+w "$S" 2>/dev/null; rm -rf -- "$S"; fi
fi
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

kt_test_section "021: the guard (S5): only the folder the job made"
mkdir -p -- "$O/victim" && : > "$O/victim/keep"
fv.fm.jobNew Copy
fv.fm.jobStage "$T"; S=$REPLY
rmdir -- "$S"
if mkl "$S" "$O/victim"; then
    fv.fm.jobEnd; rc=$?; y=$REPLY
    kt_test_start "the staging folder swapped for a link (${LK[$S]}) named .kfm-job-…: refused, the link and its target kept"
    if [[ $rc == 1 && $y == refused && -L $S && -e $O/victim/keep ]]; then kt_test_pass ok; else kt_test_fail "rc $rc [$y] link $([[ -L $S ]] && echo yes) keep $([[ -e $O/victim/keep ]] && echo yes)"; fi
    rm -f -- "$S" 2>/dev/null || rmdir -- "$S" 2>/dev/null
else
    fv.fm.jobEnd
    kt_test_start "the staging folder swapped for a link"; kt_test_pass "SKIP: ENV no link could be made here"
fi
fv.fm.jobNew Copy
fv.fm.jobStage "$T"; S=$REPLY
mkdir -p -- "$O/.kfm-job-1-1" && : > "$O/.kfm-job-1-1/keep"
__TJ_JOB[stage]=$O/.kfm-job-1-1
fv.fm.jobEnd; rc=$?; y=$REPLY
ok "JOB[stage] a .kfm-job-* folder outside T: refused, kept" '[[ $rc == 1 && $y == refused && -e $O/.kfm-job-1-1/keep ]]' "$rc $y"
mkdir -p -- "$T/notjob" && : > "$T/notjob/keep"
fv.fm.jobNew Copy
__TJ_JOB[stage]=$T/notjob __TJ_JOB[T]=$T
fv.fm.jobEnd; rc=$?; y=$REPLY
ok "JOB[stage] a folder in T not named .kfm-job-*: refused, kept" '[[ $rc == 1 && $y == refused && -e $T/notjob/keep ]]' "$rc $y"
__TJ_JOB[stage]=$T/notjob __TJ_JOB[T]=$T
tjob.isStage "$S"; rc=$?
ok "tjob.isStage of a .kfm-job-* folder in T that is not JOB[stage] (another job's): no" '[[ $rc == 1 && -d $S ]]' "$rc"
rm -rf -- "$S" "$T/notjob" "$O/.kfm-job-1-1"
__TJ_JOB[stage]=''

kt_test_section "021: the pre-scan (scan batches of find)"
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
if ! find / -maxdepth 0 -printf '' </dev/null >/dev/null 2>&1; then JPF0=0; fi
t_clean
fv.fm.jobNew Scan
if (( JPF0 )); then
    __TJ_PF=1
    tjob.scan IT; rc=$?; y=$RESULT
    ok "with -printf: one scan batch, TJOB_ENTRIES 4 1 0 2, TJOB_BYTES 30 3 0 7, TJOB_MOUNTS 0, 7 entries, RESULT 0 (the item not there is not given to find), no message, the job done$( (( NLOK )) || echo ' (no newline names here)')" \
        '[[ $rc == 0 && $y == 0 && "${__TJ_Q[*]}" == 1 && "${TJOB_STATUS[*]}" == 0 && "${TJOB_ENTRIES[*]}" == "4 1 0 2" && "${TJOB_BYTES[*]}" == "30 3 0 7" && "${TJOB_MOUNTS[*]}" == "0 0 0 0" && ${__TJ_JOB[ents]} == 7 && ${#TJOB_LINES[@]} == 0 && ${__TJ_JOB[st]} == done ]]' \
        "rc $rc $y __TJ_Q ${__TJ_Q[*]} TJOB_STATUS ${TJOB_STATUS[*]} TJOB_ENTRIES ${TJOB_ENTRIES[*]} TJOB_BYTES ${TJOB_BYTES[*]} TJOB_MOUNTS ${TJOB_MOUNTS[*]} ents ${__TJ_JOB[ents]} TJOB_LINES [${TJOB_LINES[*]-}]"
else
    kt_test_start "with -printf"; kt_test_pass "SKIP: ENV this find has no -printf"
fi
fv.fm.jobEnd
fv.fm.jobNew Scan
__TJ_PF=0
tjob.scan IP; rc=$?; y=$RESULT
ok "without -printf (-print): TJOB_ENTRIES 4 1 0, 5 entries, bytes and devices unknown (TJOB_BYTES, TJOB_MOUNTS '')" \
    '[[ $rc == 0 && $y == 0 && "${TJOB_ENTRIES[*]}" == "4 1 0" && -z ${TJOB_BYTES[0]}${TJOB_BYTES[1]}${TJOB_MOUNTS[0]} && ${#TJOB_BYTES[@]} == 3 && ${__TJ_JOB[ents]} == 5 && ${#TJOB_LINES[@]} == 0 ]]' \
    "rc $rc $y TJOB_ENTRIES ${TJOB_ENTRIES[*]} TJOB_BYTES [${TJOB_BYTES[*]}] ents ${__TJ_JOB[ents]} TJOB_LINES [${TJOB_LINES[*]-}]"
fv.fm.jobEnd
__TJ_PF=''
fv.fm.jobNew Scan
__TJ_MB=40
tjob.scan IP; rc=$?
__TJ_MB=65536
ok "items over B (40 bytes) each: a find per item, the counts as one find's (TJOB_ENTRIES 4 1 0)" \
    '[[ $rc == 0 && ${#__TJ_O[@]} == 2 && "${__TJ_Q[*]}" == "1 1" && "${TJOB_STATUS[*]}" == "0 0" && "${TJOB_ENTRIES[*]}" == "4 1 0" && ${__TJ_JOB[ents]} == 5 ]]' \
    "rc $rc batches ${#__TJ_O[@]} TJOB_STATUS ${TJOB_STATUS[*]} TJOB_ENTRIES ${TJOB_ENTRIES[*]} ents ${__TJ_JOB[ents]}"
fv.fm.jobEnd
t_clean
fv.fm.jobNew Scan
__TJ_PF=1
FEXIT=1 PATH="$FB:$PATH" tjob.scan IP; rc=$?; y=$RESULT
ok "an entry on another device under each item (a fake find's records): TJOB_MOUNTS 1 1 0, TJOB_BYTES 4 4 0, TJOB_ENTRIES 2 2 0; find's status 1 in RESULT, rc 0, not a failed batch" \
    '[[ $rc == 0 && $y == 1 && "${TJOB_MOUNTS[*]}" == "1 1 0" && "${TJOB_BYTES[*]}" == "4 4 0" && "${TJOB_ENTRIES[*]}" == "2 2 0" && ${__TJ_JOB[fail]} == 0 ]]' \
    "rc $rc $y TJOB_MOUNTS ${TJOB_MOUNTS[*]} TJOB_BYTES ${TJOB_BYTES[*]} TJOB_ENTRIES ${TJOB_ENTRIES[*]} fail ${__TJ_JOB[fail]}"
fv.fm.jobEnd
t_clean
fv.fm.jobNew Scan
__TJ_PF=0
FMSG=1 PATH="$FB:$PATH" tjob.scan IP; rc=$?
__TJ_PF=1
ok "-print, a message of find's after the records (find: …): not an entry, the job's message (TJOB_ENTRIES 2 2 0, TJOB_LINES 1)" \
    '[[ $rc == 0 && "${TJOB_ENTRIES[*]}" == "2 2 0" && ${#TJOB_LINES[@]} == 1 && ${TJOB_LINES[0]} == "find: "* ]]' \
    "rc $rc TJOB_ENTRIES ${TJOB_ENTRIES[*]} TJOB_LINES [${TJOB_LINES[*]-}]"
fv.fm.jobEnd
t_clean
fv.fm.jobNew Scan
# (cancelled once find's pid is written and its records were read: they
# come before it, and a poll may run the hook before it reads them)
TICK='if [[ -s $R/f.pid && ${TJOB_ENTRIES[1]-} == 2 ]]; then tjob.cancel; fi'
FSLEEP=$R/f.pid PATH="$FB:$PATH" tjob.scan IP; rc=$?
TICK=''
t_gone "$R/f.pid"; g=$?
# TJOB_STATUS > 128; on the Windows runtimes 0 too: a find stopped in its exec of
# sleep ends only by tjob._kill's `kill -f`, whose status reads 0
ok "cancel in the middle of a scan: rc 1, st cancel, find killed (TJOB_STATUS > 128; 0 after a Windows runtime's kill -f), the records so far counted (TJOB_ENTRIES 2 2 0)" \
    '[[ $rc == 1 && ${__TJ_JOB[st]} == cancel && $g == 0 && -n ${TJOB_STATUS[0]-} && "${TJOB_ENTRIES[*]}" == "2 2 0" ]] && { (( TJOB_STATUS[0] > 128 )) || (( WIN && TJOB_STATUS[0] == 0 )); }' \
    "rc $rc st ${__TJ_JOB[st]} gone $g TJOB_STATUS [${TJOB_STATUS[*]}] TJOB_ENTRIES ${TJOB_ENTRIES[*]}"
t_reap
fv.fm.jobEnd
__TJ_PF=''
fv.fm.jobNew Scan
IR=("$SC/a b" "rel/x")
tjob.scan IR; rc=$?
IR=("-name" "x")
tjob.scan IR; rc2=$?
ok "a relative item, an item that would be a find option: rc 2, nothing run" '[[ $rc == 2 && $rc2 == 2 && ${#__TJ_O[@]} == 0 ]]' "$rc $rc2 ${#__TJ_O[@]}"
fv.fm.jobEnd
tjob.scan IP; rc=$?
ok "tjob.scan without an open job: rc 3" '[[ $rc == 3 ]]' "$rc"

kt_test_section "021: the splitter"
A=()
for (( i = 0; i < 450; i++ )); do A+=("n$i"); done
tjob.split A
ok "450 items, the default 200 a batch: 0 200 400 450" '[[ "${TJOB_SPLIT[*]}" == "0 200 400 450" ]]' "${TJOB_SPLIT[*]}"
A=(a b c d e f g)
tjob.split A 3
ok "N 3: 0 3 6 7" '[[ "${TJOB_SPLIT[*]}" == "0 3 6 7" ]]' "${TJOB_SPLIT[*]}"
A=(123456789 123456789 123456789 123456789 123456789 123456789 123456789)
tjob.split A 100 35
ok "B 35 bytes, items of 9 (10 with the NUL): 3 a batch: 0 3 6 7" '[[ "${TJOB_SPLIT[*]}" == "0 3 6 7" ]]' "${TJOB_SPLIT[*]}"
printf -v L '%100s' ''
A=(a "${L// /x}" b)
tjob.split A 100 50
ok "an item over B: a batch alone (never split): 0 1 2 3" '[[ "${TJOB_SPLIT[*]}" == "0 1 2 3" ]]' "${TJOB_SPLIT[*]}"
A=($'\xc3\xa9\xc3\xa9' $'\xc3\xa9\xc3\xa9' $'\xc3\xa9\xc3\xa9' $'\xc3\xa9\xc3\xa9')
if [[ -n $U8 ]]; then
    LC_ALL=$U8 tjob.split A 100 10
    ok "bytes, not characters (a UTF-8 locale around it: $U8): 'éé' is 5, B 10 -> 2 a batch" '[[ "${TJOB_SPLIT[*]}" == "0 2 4" ]]' "${TJOB_SPLIT[*]}"
else
    tjob.split A 100 10
    ok "bytes, not characters: 'éé' is 5, B 10 -> 2 a batch (no UTF-8 locale here)" '[[ "${TJOB_SPLIT[*]}" == "0 2 4" ]]' "${TJOB_SPLIT[*]}"
fi
# a real run: 450 items with odd names at the edges, PRE (fa LOG) POST (--end)
A=()
for (( i = 0; i < 450; i++ )); do A+=("n$i"); done
A[0]='-lead' A[199]='with space' A[200]=$'new\nline' A[201]='' A[449]='$(x) *'
LOG=$TMP/fa.log
rm -f -- "$LOG"
PREA=(fa "$LOG") POSTA=(--end)
t_clean
fv.fm.jobNew Batches
tjob.batches PREA POSTA A; rc=$?
ok "tjob.batches: 3 batches, weights 200 200 50" '[[ $rc == 0 && ${#__TJ_O[@]} == 3 && "${__TJ_W[*]}" == "200 200 50" && ${__TJ_JOB[tw]} == 450 ]]' "$rc ${#__TJ_O[@]} ${__TJ_W[*]}"
fv.fm.jobRun; rc=$?
G=()
mapfile -d '' -t G 2>/dev/null < "$LOG"
kt_test_start "the run: each tool got PRE's args, its items whole and in order, POST; all 450 (odd names too)"
want=() k=0
for (( b = 0; b < 3; b++ )); do
    want+=(@@)
    for (( i = b * 200; i < (b + 1) * 200 && i < 450; i++ )); do want+=("${A[i]}"); done
    want+=(--end)
done
if [[ $rc == 0 && ${#G[@]} == "${#want[@]}" ]]; then
    for (( i = 0; i < ${#G[@]}; i++ )); do if ! [ "${G[i]}" = "${want[i]}" ]; then k=$(( k + 1 )); fi; done
fi
if [[ $rc == 0 && ${#G[@]} == "${#want[@]}" && $k == 0 ]]; then kt_test_pass "${#G[@]} words"; else kt_test_fail "rc $rc ${#G[@]} words of ${#want[@]}, $k differ"; fi
fv.fm.jobEnd

kt_test_section "021: the tools' environment (S9 S10 S11)"
t_clean
printf 'LEAK\n' > "$TMP/stdin.txt"
exec {XFD}<"$TMP/stdin.txt"
fv.fm.jobNew Env
for b in 0 1 2; do tjob.add -- "${F[@]}" "env:$R/env$b" p:"line $b\\n"; done
LC_ALL=${U8:-C} MSYS=winsymlinks:lnk CYGWIN=winsymlinks:lnk fv.fm.jobRun < "$TMP/stdin.txt"; rc=$?
WFD=${__TJ_JOB[wfd]}
exec {XFD}<&-
SB=unset
if [[ $OSTYPE != darwin* ]] && type -P stdbuf >/dev/null; then SB=L; fi
bad=''
for b in 0 1 2; do
    t_env "$R/env$b"
    if ! [[ ${E[0]-} == C && ${E[1]-} == winsymlinks:nativestrict && ${E[2]-} == winsymlinks:nativestrict && ${E[3]-} == "$SB" && ${E[4]-} == 1: ]]; then bad+=" [$b: ${E[*]-}]"; fi
    if [[ -n ${E[5]-} ]] && [[ ${E[5]} == *" $XFD "* || ( -n $WFD && ${E[5]} == *" $WFD "* ) ]]; then bad+=" [$b fds:${E[5]}]"; fi
done
kt_test_start "every batch: LC_ALL=C, MSYS / CYGWIN winsymlinks:nativestrict, stdin /dev/null (this shell's was a file), stdbuf ${SB/unset/none}, no fd of this shell's (wfd $WFD, $XFD)"
if [[ $rc == 0 && -z $bad ]]; then kt_test_pass "fds [${E[5]-no /proc}]"; else kt_test_fail "rc $rc$bad"; fi
ok "stdbuf detected once (__TJ_SB $([[ $SB == L ]] && echo 1 || echo 0))" '[[ $__TJ_SB == $([[ $SB == L ]] && echo 1 || echo 0) ]]' "$__TJ_SB"
fv.fm.jobEnd

kt_test_section "021: chained batches, wait by pid"
t_clean
fv.fm.jobNew Chain
for b in 0 1 2 3; do jb p:"'f$b' -> 'S/f$b'\n"; done
t_go
kt_test_start "4 batches: each started in the poll the one before ended in (__TJ_ST[b] = __TJ_EN[b-1]), all status 0, 4 progress lines"
k=0
for b in 1 2 3; do if ! [[ ${__TJ_ST[b]-x} == "${__TJ_EN[b - 1]-y}" ]]; then k=1; fi; done
if [[ $RC == 0 && $k == 0 && "${TJOB_STATUS[*]}" == "0 0 0 0" && ${__TJ_JOB[n]} == 4 && ${__TJ_JOB[st]} == done ]]; then kt_test_pass "__TJ_ST ${__TJ_ST[*]} __TJ_EN ${__TJ_EN[*]} polls ${__TJ_JOB[polls]}"
else kt_test_fail "rc $RC __TJ_ST ${__TJ_ST[*]} __TJ_EN ${__TJ_EN[*]} TJOB_STATUS ${TJOB_STATUS[*]} n ${__TJ_JOB[n]}"; fi
fv.fm.jobEnd
t_clean
U1=0
trap 'U1=$(( U1 + 1 ))' USR2
fv.fm.jobNew Usr2
jb close sleep:1 "sig:USR2:$BASHPID" sleep:0.6 exit:3
t_go
trap - USR2
ok "a trapped signal in the middle of the wait (the tool's output closed, then USR2 to this shell): waited again, the status 3" \
    '[[ $RC == 0 && $U1 == 1 && ${TJOB_STATUS[0]} == 3 && ${__TJ_JOB[fail]} == 1 ]]' "rc $RC usr 2 $U1 TJOB_STATUS ${TJOB_STATUS[*]}"
fv.fm.jobEnd
t_clean
# (a trapped signal that comes while bash reaps the tool costs its status: the
# watchdog sends its USR1 only once the tool is gone)
WN=0
wait() { if [[ ${1-} == "${__TJ_JOB[pid]-}" ]]; then WN=$(( WN + 1 )); fi; builtin wait "$@"; }
fv.fm.jobNew Long; jb close sleep:1.2 exit:3; jb p:'y\n'
t_go
unset -f wait
ok "a tool that runs on 1.2 s after its output closed: one wait, no signal of the watchdog's in it, its status 3" \
    '[[ $RC == 0 && $WN == 2 && "${TJOB_STATUS[*]}" == "3 0" ]]' "rc $RC waits $WN (one a batch) TJOB_STATUS ${TJOB_STATUS[*]}"
fv.fm.jobEnd
t_clean
# (bash's race cannot be had on demand: a `wait` that asks for another child,
# which outlives the test, blocks as the lost one does)
sleep 60 >/dev/null 2>&1 & LSP=$!
LOST=1
wait() { if [[ ${__TJ_JOB[b]} == 1 && ${1-} == "${__TJ_JOB[pid]}" ]]; then LOST=''; builtin wait "$LSP"; else builtin wait "$@"; fi; }
fv.fm.jobNew Lost; jb p:'x\n'; jb exit:3; jb p:'y\n'
t0=$SECONDS; t_go; t1=$(( SECONDS - t0 ))
unset -f wait
kill "$LSP"; wait "$LSP" 2>/dev/null
ok "a status bash lost (its \`wait\` blocks while another child lives): the watchdog ends the wait, status 254, the next batch runs" \
    '[[ $RC == 0 && -z $LOST && "${TJOB_STATUS[*]}" == "0 254 0" && ${__TJ_JOB[fail]} == 1 && $t1 -lt 20 ]]' "rc $RC lost [$LOST] TJOB_STATUS ${TJOB_STATUS[*]} $t1 s"
fv.fm.jobEnd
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
fv.fm.jobNew Late; jb p:'x\n'; jb exit:143; jb p:'y\n'
t_go
unset -f wait
ok "USR1 ends the wait and the tool is gone by then: waited once more, its own status (143: not taken for a wait that was ended)" \
    '[[ $RC == 0 && $WN == 2 && "${TJOB_STATUS[*]}" == "0 143 0" ]]' "rc $RC waits $WN TJOB_STATUS ${TJOB_STATUS[*]}"
fv.fm.jobEnd
t_clean
# (no watchdog: the pipe to it is not made)
exec() { builtin exec {__tj_w}>&-; return 1; }
tjob._wdon
unset -f exec
ok "a watchdog that does not start: USR1 not left trapped" '[[ -z ${__TJ_JOB[wfd]} && -z $(trap -p USR1) ]]' "[${__TJ_JOB[wfd]}] $(trap -p USR1)"

kt_test_section "021: failing batches, messages"
# t_fail [-s] — the job of three: ok1, a failure (5), a marker
t_fail() { fv.fm.jobNew "$@" Fail; jb p:'ok1\n'; jb p:'cp: cannot stat x\n' exit:5; jb "touch:$R/b3"; t_go; }
t_clean
t_fail; y=$REPLY
ok "without -s: the failed batch recorded (5), the next one run, rc 0, REPLY 1, the messages kept with their batches" \
    '[[ $RC == 0 && $y == 1 && "${TJOB_STATUS[*]}" == "0 5 0" && -e $R/b3 && "${TJOB_LINES[*]}" == "ok1 cp: cannot stat x" && "${TJOB_LINES_BATCH[*]}" == "0 1" ]]' \
    "rc $RC $y TJOB_STATUS ${TJOB_STATUS[*]} TJOB_LINES ${TJOB_LINES[*]} TJOB_LINES_BATCH ${TJOB_LINES_BATCH[*]}"
fv.fm.jobEnd
t_clean
t_fail -s; y=$REPLY
ok "-s: stopped after the failed batch: rc 2, st stop, the third not run" '[[ $RC == 2 && $y == 1 && "${TJOB_STATUS[*]}" == "0 5" && ! -e $R/b3 && ${__TJ_JOB[st]} == stop ]]' "rc $RC TJOB_STATUS ${TJOB_STATUS[*]} st ${__TJ_JOB[st]}"
fv.fm.jobRun; rc=$?
ok "… jobRun again: the batches left (the third), rc 0, the failure still counted" '[[ $rc == 0 && $REPLY == 1 && "${TJOB_STATUS[*]}" == "0 5 0" && -e $R/b3 ]]' "rc $rc $REPLY ${TJOB_STATUS[*]}"
fv.fm.jobEnd
# both ways a batch can start (__TJ_SB forced; 1 only where stdbuf is: its own
# message names no tool on GNU, its status is 2 on FreeBSD — kfm's lookup
# comes first)
SB0=$__TJ_SB
for SBM in 0 1; do
    if (( SBM )) && { [[ $OSTYPE == darwin* ]] || ! type -P stdbuf >/dev/null; }; then
        kt_test_start "a tool not on PATH, stdbuf on"; kt_test_pass "SKIP: ENV no stdbuf here"; continue
    fi
    t_clean
    fv.fm.jobNew Missing
    tjob.add -- "kfm-no-such-tool-$NONCE" a
    jb p:'bad\x1b[31mmsg\tx\n'
    __TJ_SB=$SBM
    t_go
    __TJ_SB=$SB0
    ok "a tool not on PATH (__TJ_SB $SBM): 127, the message names it (kfm's own: nothing run); a message's control characters '?'" \
        '[[ $RC == 0 && "${TJOB_STATUS[*]}" == "127 0" && ${#TJOB_LINES[@]} == 2 && ${TJOB_LINES[0]} == "kfm-no-such-tool-$NONCE: command not found" && ${TJOB_LINES[1]} == "bad?[31mmsg?x" ]]' \
        "rc $RC ${TJOB_STATUS[*]} TJOB_LINES [${TJOB_LINES[*]}]"
    fv.fm.jobEnd
done
t_clean
__TJ_LMAX=3
fv.fm.jobNew Lots
jb p:'m1\nm2\nm3\nm4\nm5\n'
t_go
__TJ_LMAX=1000
ok "at most __TJ_LMAX messages (3 of 5), JOB[lost] the rest (2)" '[[ ${#TJOB_LINES[@]} == 3 && ${__TJ_JOB[lost]} == 2 ]]' "${#TJOB_LINES[@]} ${__TJ_JOB[lost]}"
fv.fm.jobEnd
fv.fm.jobNew X
tjob.add -- -x; a=$?
tjob.add -- A=B x; b=$?
tjob.add --; e=$?
fv.fm.jobEnd
tjob.add -- ft; f=$?
ok "tjob.add refuses: a TOOL with a leading '-' (an unknown option too) or '=', no TOOL, no open job (rc 2 each)" '[[ "$a$b$e$f" == 2222 ]]' "$a$b$e$f"
fv.fm.jobRun; a=$?
fv.fm.jobNew A; b=$?
fv.fm.jobNew B; c=$?
fv.fm.jobEnd
ok "jobRun without an open job: rc 3; jobNew with one open: rc 1" '[[ $a$b$c == 301 ]]' "$a$b$c"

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
fv.fm.jobNew M
__TJ_JOB[tool]=cp
tjob._line "cp: cannot create 'a' -> 'b'"
tjob._line "'a' -> 'b'"
ok "a tool's message with an arrow (cp: … -> …) is a message, not progress" '[[ ${__TJ_JOB[n]} == 1 && ${#TJOB_LINES[@]} == 1 ]]' "${__TJ_JOB[n]} ${#TJOB_LINES[@]}"
fv.fm.jobEnd

kt_test_section "021: the reads (bash < 5.3 rules, the C locale)"
t_clean
fv.fm.jobNew Split
jb p:"'abc" sleep:0.7 p:"def' -> 'x'\n"
t_go
ok "a line split across two reads (0.7 s between): one progress line, whole; nothing taken for a message; more than one poll" \
    '[[ $RC == 0 && ${__TJ_JOB[n]} == 1 && ${__TJ_JOB[cur]} == "${q}abcdef${q} -> ${q}x${q}" && ${#TJOB_LINES[@]} == 0 && ${__TJ_JOB[polls]} -ge 2 ]]' \
    "rc $RC n ${__TJ_JOB[n]} cur [${__TJ_JOB[cur]}] TJOB_LINES [${TJOB_LINES[*]-}] polls ${__TJ_JOB[polls]}"
fv.fm.jobEnd
t_clean
fv.fm.jobNew Lead
jb p:"'x\xc3" sleep:0.7 p:"\xa9' -> 'y'\n" sleep:0.5
LC_ALL=${U8:-C} t_go
w=$'\'x\xc3\xa9\' -> \'y\''
ok "a lone UTF-8 lead byte at a read's end (LC_ALL ${U8:-C} around): the line's bytes whole" '[[ $RC == 0 && ${__TJ_JOB[n]} == 1 && ${__TJ_JOB[cur]} == "$w" && ${#TJOB_LINES[@]} == 0 ]]' \
    "rc $RC n ${__TJ_JOB[n]} cur [${__TJ_JOB[cur]}] TJOB_LINES [${TJOB_LINES[*]-}]"
fv.fm.jobEnd
t_clean
fv.fm.jobNew Lead
jb p:'x\xc3' sleep:0.7 p:'\xa9 -> y\nnext -> z\n'
LC_ALL=${U8:-C} t_go
ok "… and the line after it its own" '[[ $RC == 0 && ${__TJ_JOB[n]} == 2 && ${__TJ_JOB[cur]} == "next -> z" && ${#TJOB_LINES[@]} == 0 ]]' "rc $RC n ${__TJ_JOB[n]} cur [${__TJ_JOB[cur]}] TJOB_LINES [${TJOB_LINES[*]-}]"
fv.fm.jobEnd
t_clean
fv.fm.jobNew Mid
jb p:"'x\xe2\x82" sleep:0.7 p:"\xac' -> 'y'\n" sleep:0.5
LC_ALL=${U8:-C} t_go
w=$'\'x\xe2\x82\xac\' -> \'y\''
ok "a read that times out inside a 3-byte character (e2 82 | ac; a UTF-8 read would lose the 82: bug 2): the bytes whole" \
    '[[ $RC == 0 && ${__TJ_JOB[n]} == 1 && ${__TJ_JOB[cur]} == "$w" ]]' "rc $RC n ${__TJ_JOB[n]} cur [${__TJ_JOB[cur]}]"
fv.fm.jobEnd
t_clean
fv.fm.jobNew Slice
jb rep:4095:a p:'\xc3\xa9 -> z\r\ntail\n'
LC_ALL=${U8:-C} t_go
printf -v w '%4095s' ''
w=${w// /a}$'\xc3\xa9 -> z'
ok "a 4096-byte slice ending inside a character: the line whole, CRLF's CR dropped, the next line a message" \
    '[[ $RC == 0 && ${__TJ_JOB[n]} == 1 && ${__TJ_JOB[cur]} == "$w" && "${TJOB_LINES[*]}" == tail ]]' "rc $RC n ${__TJ_JOB[n]} cur [${__TJ_JOB[cur]:4090}] TJOB_LINES [${TJOB_LINES[*]-}]"
fv.fm.jobEnd
t_clean
fv.fm.jobNew Last
jb p:'one -> a\nlast -> w'
t_go
ok "the last line without LF taken" '[[ $RC == 0 && ${__TJ_JOB[n]} == 2 && ${__TJ_JOB[cur]} == "last -> w" ]]' "rc $RC n ${__TJ_JOB[n]} cur [${__TJ_JOB[cur]}]"
fv.fm.jobEnd
t_clean
fv.fm.jobNew Long
jb rep:40000:x p:'\nend\n'
t_go
# a cut comes after the slice that takes the buffer past 16 KiB, so every
# piece but the rest is 16385..20480 bytes; how many pieces the slice sizes
# decide (a loaded machine reads smaller slices: 19049 20480 471)
CN=$(( ${#TJOB_LINES[@]} - 1 )) CS=0 CB='' CL=''
for (( i = 0; i < CN; i++ )); do
    (( CS += ${#TJOB_LINES[i]} )); CL+=" ${#TJOB_LINES[i]}"
    (( ${#TJOB_LINES[i]} <= 20480 && ( i == CN - 1 || ${#TJOB_LINES[i]} > 16384 ) )) || CB=1
done
ok "a line past 16 KiB with no LF: run as it is (cut at a slice past 16 KiB), the rest its own line, then the next" \
    '[[ $RC == 0 && $CN -ge 2 && -z $CB && $CS == 40000 && ${TJOB_LINES[CN]} == end ]]' \
    "rc $RC $CN pieces:$CL [${TJOB_LINES[CN]-}]"
fv.fm.jobEnd
# the budget: one UI poll (tjob.poll 0) with more output waiting than 30
# ms can take — it returns with the batch running and output unread. BL the
# lines: what a 3 s budget would read all of (the Windows runtimes read a
# pipe a byte a syscall, ~15 KB/s; elsewhere ~1 MB/s), 15 times what 30 ms
# reads. BU the most one poll may take: BL/4 (BL/2 on the Windows runtimes:
# a quick moment there took 260 of 1000 lines, the slice over its budget)
t_clean
BT='' BM='' BS='' BN='' BL=80000 BU=20000
if (( WIN )); then BL=1000 BU=500; fi
fv.fm.jobNew Budget
jb "pid:$R/t.pid" sleep:0.5 "rep:$BL:x -> y
"
# (the measured poll once the output is in the pipe — ft builds its lines
# first, slowly on some runtimes — and a moment more for the pipe to fill)
t_inpipe() {
    local e=$(( ${EPOCHREALTIME//[!0123456789]/} + 20000000 ))
    until read -t 0 -u "$1" 2>/dev/null; do
        if (( ${EPOCHREALTIME//[!0123456789]/} >= e )); then return 1; fi
        sleep 0.05
    done
}
TICK='if [[ -z $BT && -s $R/t.pid ]]; then BT=1; t_inpipe "${__TJ_JOB[fd]}"; sleep 0.3; tjob.poll 0; BM=${__TJ_JOB[more]} BS=${__TJ_JOB[st]} BN=${__TJ_JOB[n]}; tjob.cancel; fi'
t_go
TICK=''
ok "one UI poll with $BL lines waiting: it stops on its budget (JOB[more] 1; a slice that timed out with bytes does not end it), the batch still running, a part of the lines taken" \
    '[[ $BT == 1 && $BM == 1 && $BS == run && ${BN:-0} -gt 0 && ${BN:-0} -lt $BU ]]' "more [$BM] st [$BS] lines [$BN] (fewer than $BU)"
t_reap
fv.fm.jobEnd
# (FM-N34: the clock past the budget from the start, as in a shell the system
# held up: a poll that looks at it first would never take anything. Ten polls,
# since one short slice may come back empty under load)
t_clean
BT='' BN=''
fv.fm.jobNew Late
jb "pid:$R/t.pid" sleep:0.5 "rep:$BL:x -> y
"
eval "t_jl_$(declare -f tjob._late)"
TICK='if [[ -z $BT && -s $R/t.pid ]]; then BT=1; t_inpipe "${__TJ_JOB[fd]}"; sleep 0.3; tjob._late() { return 0; }; for BI in 1 2 3 4 5 6 7 8 9 10; do tjob.poll 0; done; eval "$(declare -f t_jl_tjob._late | sed "1s/t_jl_//")"; BN=${__TJ_JOB[n]}; tjob.cancel; fi'
t_go
TICK=''
ok "polls that are late from the start take lines all the same (one slice each)" '[[ $BT == 1 && ${BN:-0} -gt 0 ]]' "lines [$BN]"
t_reap
fv.fm.jobEnd

kt_test_section "021: a live output file (tjob.live: a scan's records, cp's -v lines)"
t_clean
fv.fm.jobNew Live
fv.fm.jobStage "$T"; S=$REPLY
jb "p:a -> b\nc -> " "touch:$R/half" sleep:1 "p:d\nnot a progress line\n" "rep:600:r -> s
" "p:last -> z"
jb p:'x -> y\n'
tjob.live 0; LF0=${__TJ_OF[0]}
LN='' LB=''
TICK='if [[ -z $LN && -e $R/half && ${__TJ_JOB[n]} -gt 0 ]]; then LN=${__TJ_JOB[n]} LB=${__TJ_JOB[sbuf]}; fi'
t_go
TICK=''
ok "read while the batch runs (1 line, the half line kept for later), a line in two writes whole, 600 at once, the last one without LF; a line that is no progress to TJOB_LINES, with its batch" \
    '[[ $RC == 0 && $LF0 == "$S"/.kfm-mf-*/m-* && $LN == 1 && $LB == "c -> " && ${__TJ_JOB[n]} == 604 && "${TJOB_LINES[*]}" == "not a progress line" && "${TJOB_LINES_BATCH[*]}" == 0 && ${__TJ_JOB[cur]} == "x -> y" ]]' \
    "rc $RC file [$LF0] early [$LN] [$LB] n ${__TJ_JOB[n]} TJOB_LINES [${TJOB_LINES[*]-}] cur [${__TJ_JOB[cur]}]"
ok "… the file closed and emptied when its batch ended" '[[ -z ${__TJ_JOB[sfd]} && -f $LF0 && ! -s $LF0 ]]' "fd [${__TJ_JOB[sfd]}] $(wc -c < "$LF0")"
fv.fm.jobEnd
t_clean
fv.fm.jobNew Live
fv.fm.jobStage "$T"; S=$REPLY
jb p:'a -> b\nc -> d\n' exit:4
tjob.live 0
rm -f -- "${__TJ_OF[0]}"
t_go
ok "the file gone before its batch: the output through the pipe, the tool run all the same (its status 4)" \
    '[[ $RC == 0 && "${TJOB_STATUS[*]}" == 4 && ${__TJ_JOB[n]} == 2 && ${#TJOB_LINES[@]} == 0 && ! -e ${__TJ_OF[0]} ]]' "rc $RC TJOB_STATUS ${TJOB_STATUS[*]} n ${__TJ_JOB[n]} TJOB_LINES [${TJOB_LINES[*]-}]"
fv.fm.jobEnd
t_clean
fv.fm.jobNew Live
fv.fm.jobStage "$T"; S=$REPLY
tjob.add -- "$BASH" -c 'exec 2>&-; sleep 0.4; echo "late -> x"; printf "late too"'
tjob.live 0
t_go
ok "the pipe closed (stderr) before the last lines are written to the file: they are read once the tool has ended" \
    '[[ $RC == 0 && "${TJOB_STATUS[*]}" == 0 && ${__TJ_JOB[n]} == 1 && "${TJOB_LINES[*]}" == "late too" ]]' "rc $RC TJOB_STATUS ${TJOB_STATUS[*]} n ${__TJ_JOB[n]} TJOB_LINES [${TJOB_LINES[*]-}]"
fv.fm.jobEnd
t_clean
fv.fm.jobNew Live
tjob.live 0
ok "no staging folder (a delete's job): no file, the pipe" '[[ -z ${__TJ_OF[0]-}${__TJ_LV[0]-} ]]' "[${__TJ_OF[0]-}]"
fv.fm.jobEnd
if (( JPF0 )); then
    # (the same tree scanned both ways)
    LE=()
    for LK0 in 0 1; do
        fv.fm.jobNew Scan
        if (( LK0 )); then fv.fm.jobStage "$T" || :; fi
        __TJ_PF=1
        tjob.scan IT || :
        LE[LK0]="${TJOB_ENTRIES[*]}|${TJOB_BYTES[*]}|${TJOB_MOUNTS[*]}|${__TJ_JOB[ents]}|${__TJ_JOB[dirs]}|${__TJ_LV[*]-}"
        fv.fm.jobEnd
    done
    ok "a scan through the file and through the pipe: the same counts, bytes, devices" '[[ ${LE[0]} == "4 1 0 2|30 3 0 7|0 0 0 0|7|3|" && ${LE[1]} == "${LE[0]}1" ]]' "[${LE[0]}] [${LE[1]}]"
fi
# (find's records cut by a full disk: this find writes only the item's start the first time, then fails)
FD=$TMP/fdisk
mkdir -p -- "$FD"
{
    printf '#!%s\n' "$BASH"
    cat <<'EOF'
for a; do if [ "$a" = -maxdepth ]; then exit 0; fi; done
printf '0 5 d\n'
if [ ! -e "$FDONCE" ]; then : > "$FDONCE"; printf 'find: write error\n' >&2; exit 1; fi
printf '1 9 f4\n'
EOF
} > "$FD/find" && chmod +x "$FD/find" || exit 1
IT1=("$SC/a b")
JM0=$__TJ_LMAX
for jm in "$JM0" 0; do
t_clean
rm -f -- "$FD/once"
fv.fm.jobNew Scan
fv.fm.jobStage "$T" || :
__TJ_PF=1 __TJ_LMAX=$jm
FDONCE=$FD/once PATH="$FD:$PATH" tjob.scan IT1; rc=$?; y=$RESULT
__TJ_LMAX=$JM0
ok "a find that failed while it wrote to the file (at most $jm messages): scanned again through the pipe, the mount point in the item seen (TJOB_MOUNTS 1), counted once, no message of the first left" \
    '[[ $rc == 0 && $y == 0 && "${TJOB_STATUS[*]}" == "1 0" && "${__TJ_LV[*]}" == 1 && "${TJOB_MOUNTS[*]}" == 1 && "${TJOB_ENTRIES[*]}" == 2 && ${__TJ_JOB[ents]} == 2 && ${__TJ_JOB[dirs]} == 1 && ${#TJOB_LINES[@]} == 0 && ${__TJ_JOB[lost]} == 0 ]]' \
    "rc $rc $y TJOB_STATUS ${TJOB_STATUS[*]} __TJ_LV [${__TJ_LV[*]-}] TJOB_MOUNTS [${TJOB_MOUNTS[*]}] TJOB_ENTRIES ${TJOB_ENTRIES[*]} ents ${__TJ_JOB[ents]} TJOB_LINES [${TJOB_LINES[*]-}] lost ${__TJ_JOB[lost]}"
fv.fm.jobEnd
done
# (mapfile reads on at the end of a growing file: a line written meanwhile is two
# elements anywhere in its array. Here it cuts every line so, each at another
# place, and the polls are the UI's)
CUT=0
mapfile() {
    builtin mapfile "$@" || return
    if [[ "$1 $2" != '-n 256' ]]; then return 0; fi
    local e i
    local -a o=()
    for e in ${__tj_a[@]+"${__tj_a[@]}"}; do
        i=$(( CUT++ % ${#e} ))
        if (( i )); then o+=("${e:0:i}" "${e:i}"); else o+=("$e"); fi
    done
    __tj_a=(${o[@]+"${o[@]}"})
}
eval "t_jr_$(declare -f tjob.poll)"
tjob.poll() { t_jr_tjob.poll 0; }
t_clean
fv.fm.jobNew Cut
fv.fm.jobStage "$T"
jb "rep:700:dir/a file -> S/dir/a file
" "p:b * -> S/b" sleep:0.1 "p: *\nc -" sleep:0.1 "p:> S/c\n"
tjob.live 0
t_go
ok "every line cut in two by mapfile: 702 progress lines, none taken for a message" \
    '[[ $RC == 0 && "${__TJ_LV[*]}" == 1 && ${__TJ_JOB[n]} == 702 && ${#TJOB_LINES[@]} == 0 && ${__TJ_JOB[lost]} == 0 && ${__TJ_JOB[cur]} == "c -> S/c" ]] && (( CUT > 700 ))' \
    "rc $RC cut $CUT n ${__TJ_JOB[n]} TJOB_LINES ${#TJOB_LINES[@]} [${TJOB_LINES[*]:0:3}] cur [${__TJ_JOB[cur]}]"
fv.fm.jobEnd
# (fg: `find --version` says $FVER, noted in $R/ver.log; else a folder, a file, an entry on another device, a file)
FG=$TMP/fgnu
mkdir -p -- "$FG"
{
    printf '#!%s\n' "$BASH"
    cat <<'EOF'
for a; do
    if [ "$a" = -maxdepth ]; then exit 0; fi
    if [ "$a" = --version ]; then printf 'x\n' >> "$FVLOG"; printf '%s\n' "$FVER"; exit 0; fi
done
printf '0 5 d\n1 5 f7\n1 9 d4\n2 5 f1\n'
EOF
} > "$FG/find" && chmod +x "$FG/find" || exit 1
bad=''
for (( i = 0; i < 8; i++ )); do
    t_clean
    fv.fm.jobNew Scan
    fv.fm.jobStage "$T" || :
    __TJ_PF=1 CUT=$i
    PATH="$FG:$PATH" tjob.scan IT1 || bad+=" rc $?"
    if ! [[ "${__TJ_LV[*]-} ${TJOB_MOUNTS[*]} ${TJOB_ENTRIES[*]} ${TJOB_BYTES[*]} ${#TJOB_LINES[@]}" == '1 1 4 8 0' ]]; then bad+=" $i: [${__TJ_LV[*]-} ${TJOB_MOUNTS[*]} ${TJOB_ENTRIES[*]} ${TJOB_BYTES[*]} ${TJOB_LINES[*]-}]"; fi
    fv.fm.jobEnd
done
ok "… a scan's records cut so, at 8 places: the entry on another device seen (TJOB_MOUNTS 1), 4 entries, 8 bytes" '[[ -z $bad ]]' "$bad"
unset -f mapfile
eval "$(declare -f t_jr_tjob.poll | sed '1s/t_jr_//')"
unset -f t_jr_tjob.poll
bad=''
for v in 'find (GNU findutils) 4.9.0:1' 'find: illegal option -- -:' ':'; do
    t_clean
    rm -f -- "$R/ver.log"
    __TJ_FG=''
    for i in 1 2; do
        fv.fm.jobNew Scan
        if (( i )); then fv.fm.jobStage "$T" || :; fi
        __TJ_PF=1
        FVLOG=$R/ver.log FVER=${v%:*} PATH="$FG:$PATH" tjob.scan IT1 || bad+=" rc $?"
        if ! [[ "${__TJ_LV[*]-}|${TJOB_MOUNTS[*]} ${TJOB_ENTRIES[*]}" == "${v##*:}|1 4" ]]; then bad+=" $v: [${__TJ_LV[*]-}|${TJOB_MOUNTS[*]} ${TJOB_ENTRIES[*]}]"; fi
        fv.fm.jobEnd
    done
    if [[ $(< "$R/ver.log") != x ]]; then bad+=" $v: probed [$(< "$R/ver.log")]"; fi
done
ok "only a find that says GNU writes its records to the file, any other to the pipe; asked once a session" '[[ -z $bad ]]' "$bad"
__TJ_FG=1
__TJ_PF=''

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
t_clean

kt_test_section "021: the polls never fork (PATH without tools)"
# the batches' tools by absolute path (ft keeps its own PATH), env hashed (a
# batch's start looks it up: the one fork a poll may make); a command looked
# up in a poll is not found and logged by command_not_found_handle
t_clean
mkdir -p -- "$TMP/empty"
EV=$(type -P env)
: > "$R/cnf.log"
command_not_found_handle() { printf '%s\n' "$1" >> "$R/cnf.log"; return 127; }
fv.fm.jobNew NoFork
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
fv.fm.jobEnd

kt_test_section "021: cancel (S5, S9), headless"
t_clean
fv.fm.jobNew Cancel
fv.fm.jobStage "$T"; S=$REPLY
: > "$S/staged"
fmt_manifest "$TMP/canary" CB
tjob.add -- "${F[@]}" "pid:$R/t.pid" "gc:$R/g.pid" p:"'a' -> 'b'\\n" "sleep:$LONG"
tjob.add -- "${F[@]}" "touch:$R/never"
TICK='if [[ -s $R/g.pid ]]; then tjob.cancel; fi'
t0=$SECONDS
fv.fm.jobRun; rc=$?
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
fv.fm.jobRun; rc=$?
ok "… jobRun of the cancelled job: rc 1 again; nothing outside the jail touched" '[[ $rc == 1 ]] && fmt_tree_diff "$TMP/canary" CB' "rc $rc $FMT_DIFF"
t_reap
fv.fm.jobEnd
t_clean
fv.fm.jobNew Cancel
tjob.add -- "${F[@]}" trapterm "pid:$R/t.pid" "gc:$R/g.pid" "sleep:$LONG"
TICK='if [[ -s $R/g.pid ]]; then tjob.cancel; fi'
fv.fm.jobRun; rc=$?
TICK=''
# 137; or, a loaded Windows runner's cancel past its deadline (seen on Cygwin
# CI), stuck: TJOB_STATUS '', the pid in JOB[stuck], and jobEnd's watchdog ends the tree
j0=${TJOB_STATUS[0]-} sk=${__TJ_JOB[stuck]}
t_pid "$R/t.pid"; tp=$REPLY
fv.fm.jobEnd
t_gone "$R/t.pid" "$R/g.pid"; g=$?
t_clear; nz=$REPLY
ok "a tool that ignores SIGTERM (and its grandchild): SIGKILL after the grace, status 137 (on Windows also stuck, the watchdog's), nothing left" \
    '[[ $rc == 1 && -n $tp && $g == 0 ]] && { [[ $j0 == 137 ]] || [[ -z $j0 && $WIN == 1 && $sk == "$tp"* ]]; } && ! t_alive "$tp" && { (( ! PROC )) || [[ -z $nz ]]; }' "rc $rc TJOB_STATUS [$j0] stuck [$sk] tool $tp gone $g left [$nz]"
t_reap
t_clean
fv.fm.jobNew Cancel
jb "termgc:$R/g.pid" "pid:$R/t.pid" "sleep:$LONG" "sleep:$LONG"
TICK='if [[ -s $R/t.pid ]]; then tjob.cancel; fi'
t_go
TICK=''
# 137 (its child forked, or not yet: a slow Windows fork in the trap that
# SIGKILL overtook); on the Windows runtimes also 0 with no child (the trap's
# fork lost to the kill rounds, the tool's own SIGKILL with it: it ran on to
# its end, its sleeps killed); or, a loaded runner's cancel past its
# deadline, stuck (a legal end: TJOB_STATUS '', the pid in JOB[stuck]) and jobEnd's
# watchdog ends the tree — every way nothing is left
j0=${TJOB_STATUS[0]-} sk=${__TJ_JOB[stuck]}
t_pid "$R/t.pid"; tp=$REPLY
fv.fm.jobEnd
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
fv.fm.jobNew Cancel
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
fv.fm.jobEnd
t_clean
fv.fm.jobNew Dog
fv.fm.jobStage "$T"; S=$REPLY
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
    ok "the watchdog at the end of its pipe with a tool running (as when kfm is gone): the tool (143), an orphan of its (the mark) and the staging folder gone" \
        '[[ ${TJOB_STATUS[0]} == 143 && -n $op && $g == 0 && -z $nz && ! -e $S ]]' "TJOB_STATUS ${TJOB_STATUS[*]} orphan $op gone $g left [$nz] stage $([[ -e $S ]] && echo kept)"
else
    kt_test_start "the watchdog: an orphan of the tool's killed by the job's mark"; kt_test_pass "SKIP: ENV no /proc/PID/environ here"
fi
t_reap
fv.fm.jobEnd >/dev/null || :
rm -rf -- "$S"
# an orphan made after the tree is gone (the tool's SIGTERM trap starts it,
# then the tool exits): only the sweeps after the tree's end find it
t_clean
fv.fm.jobNew Cancel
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
fv.fm.jobEnd
# a tool gone already (it ended, its orphan runs on): tjob._kill of its
# pid still sweeps for the mark (the watchdog's case: kfm and the tool gone)
t_clean
fv.fm.jobNew Left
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
fv.fm.jobEnd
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
kt_test_start "a sweep for the mark beside a native program whose environment ends its reader (FM-N23): kfm's shell lives, the orphan is killed"
if (( ! WIN || ! MK )); then kt_test_pass "SKIP: ENV not a Windows runtime"
elif ! t_native; then kt_test_pass "SKIP: ENV no powershell.exe"
else
    t_clean
    fv.fm.jobNew Native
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
    fv.fm.jobEnd
fi
# the tree read with ps (__TJ_PS forces it; where /proc is, a fake ps that reads it)
t_clean
fv.fm.jobNew Cancel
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
fv.fm.jobEnd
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
kt_test_start "a tool's child deaf to every signal (a STOP met its exec): the cancel ends it (kill -f), rc 1, the tool > 128, none stuck, nothing left"
if (( WIN )); then
    t_clean
    fv.fm.jobNew Deaf
    jb "pid:$R/t.pid" "deaf:$R/d.pid" "sleep:$LONG"
    TICK='if [[ -s $R/d.pid || -e $R/d.pid.none ]]; then tjob.cancel; fi'
    t_go
    TICK=''
    jrc=${TJOB_STATUS[0]-} stk=${__TJ_JOB[stuck]-}
    t_pid "$R/d.pid"; dp=$REPLY
    g=0
    if [[ -n $dp ]]; then t_gone "$R/d.pid"; g=$?; fi
    t_reap
    fv.fm.jobEnd
    t_clear; nz=$REPLY
    if [[ -z $dp ]]; then kt_test_pass "SKIP: no deaf child in 40 tries (rc $RC TJOB_STATUS [$jrc])"
    elif [[ $RC == 1 && -n $jrc ]] && (( jrc > 128 )) && [[ -z $stk && $g == 0 && -z $nz ]]; then kt_test_pass "TJOB_STATUS $jrc"
    else kt_test_fail "rc $RC TJOB_STATUS [$jrc] stuck [$stk] child $dp gone $g left [$nz]"; fi
else kt_test_pass "SKIP: ENV not a Windows runtime (no STOP lost in an exec)"; fi
# a tool the cancel cannot kill (L2: a D-state one; here kfm's own kill made a no-op)
t_clean
fv.fm.jobNew Stuck
fv.fm.jobStage "$T"; S=$REPLY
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
fv.fm.jobEnd; rc=$?; y=$REPLY
t_gone "$R/t.pid"; g=$?
# the folder goes when the watchdog's kill is over (the sweeps after the
# tree's end too), then the watchdog ends: up to 15 s for that (wall clock)
e=$(( ${EPOCHREALTIME//[!0123456789]/} + 15000000 ))
while t_alive "$wp" && (( ${EPOCHREALTIME//[!0123456789]/} < e )); do sleep 0.05; done
w=$(t_alive "$wp" && echo alive)
ok "a tool a cancel cannot kill: rc 1, not waited for (TJOB_STATUS ''), its pid in JOB[stuck], the staging folder kept; jobEnd rc 1 stuck, the watchdog then kills it, removes the folder and ends" \
    '[[ -n $tp && $a == "1|$tp||alive|kept" && $rc == 1 && $y == stuck && $g == 0 && -n $wp && -z $w && ! -e $S ]]' "[$a] jobEnd $rc [$y] gone $g watchdog $wp [$w] stage $([[ -e $S ]] && echo kept)"
t_reap
# (A) the tool killed, another process of its tree still alive after the
# kill (tjob._kill rc 1, REPLY the pids; here the real kill of the tool,
# then a process of the test's own named as the one left): stuck too —
# JOB[stuck] its pid, the watchdog told (`z PID STIME`), the staging folder
# kept; jobEnd rc 1 stuck; the watchdog's end kills it and removes the folder
t_clean
"$BIN/ft" "nonce:$NONCE" "pid:$R/s.pid" "sleep:$LONG" </dev/null >/dev/null 2>&1 &
SP=$!
for (( i = 0; i < 200; i++ )); do [[ -s $R/s.pid ]] && break; sleep 0.05; done
fv.fm.jobNew Stuck
fv.fm.jobStage "$T"; S=$REPLY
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
fv.fm.jobEnd; rc=$?; y=$REPLY
e=$(( ${EPOCHREALTIME//[!0123456789]/} + 15000000 ))
while t_alive "$wp" && (( ${EPOCHREALTIME//[!0123456789]/} < e )); do sleep 0.05; done
w=$(t_alive "$wp" && echo alive)
t_gone "$R/s.pid" "$R/t.pid"; g=$?
# (the tool itself: killed and waited for — 143 or 137 —, or, a loaded
# runner's kill past its deadline, stuck before the other)
ok "(A) a process of the tool's tree the kill left alive: rc 1, its pid in JOB[stuck], the staging folder kept; jobEnd rc 1 stuck; the watchdog then kills it, removes the folder and ends" \
    '[[ -n $tp && $a == "1|"*"|alive|kept" && $rc == 1 && $y == stuck && $g == 0 && -n $wp && -z $w && ! -e $S ]] && { [[ $sk == "$SP" && $a == "1|"1[34][37]"|"* ]] || [[ $sk == "$tp $SP" && $a == 1\|\|* ]]; }' "[$a] stuck [$sk] tool $tp other $SP jobEnd $rc [$y] gone $g watchdog $wp [$w] stage $([[ -e $S ]] && echo kept)"
{ kill -KILL "$SP"; wait "$SP"; } 2>/dev/null
t_reap
# (M-b) a last job's watchdog still at its kills after jobEnd (here its
# tjob._kill made 4 s slow, past jobEnd's 3 s): __TJ_WP notes it, and the next job's
# jobStage waits for it to end before anything of its own starts
t_clean
"$BIN/ft" "nonce:$NONCE" "pid:$R/s.pid" "sleep:$LONG" </dev/null >/dev/null 2>&1 &
SP=$!
for (( i = 0; i < 200; i++ )); do [[ -s $R/s.pid ]] && break; sleep 0.05; done
JK0=$(declare -f tjob._kill)
eval "${JK0/tjob._kill/t_jk0}"
TP0=$BASHPID
tjob._kill() { if [[ $BASHPID != "$TP0" ]]; then sleep 4; t_jk0 "$@"; return; fi; t_jk0 "$@" || :; REPLY="$1 $SP"; return 1; }
fv.fm.jobNew Stuck
fv.fm.jobStage "$T"; S=$REPLY
jb "pid:$R/t.pid" "sleep:$LONG"
TICK='if [[ -s $R/t.pid ]]; then tjob.cancel; fi'
t_go
TICK=''
eval "$JK0"
wp=${__TJ_JOB[wpid]}
fv.fm.jobEnd; rc=$?
a=''; if [[ -n $wp && $__TJ_WP == "$wp" ]] && t_alive "$wp"; then a=waiting; fi
fv.fm.jobNew Next
fv.fm.jobStage "$T"; S2=$REPLY
b=$(t_alive "$wp" && echo alive)
c=$(t_alive "$SP" && echo alive)
fv.fm.jobEnd
ok "a last job's watchdog still at work after jobEnd (__TJ_WP): the next jobStage waits for it to end; its kill of the stuck process done, the old staging folder gone" \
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

# a cp job through fmt_slow_tools' shim (one real cp per item, 0.3 s before each)
kt_test_section "021: a real cp -v job (fmt_slow_tools)"
t_clean
CS=$T/cpsrc
fmt_tree "$CS" d:d1 f:d1/a=aa f:d1/b=bbb d:d1/e f:top=t >/dev/null
fmt_manifest "$CS" CSM
# (0.8 s an item: the cancel below comes from a headless poll, one each 0.25 s, and must fall before the second item)
fmt_slow_tools "$TMP/slow" 0.8 cp || exit 1
fv.fm.jobNew Copy
fv.fm.jobStage "$T"; S=$REPLY
IC=("$CS/d1" "$CS/top")
tjob.scan IC
PREC=(cp -R -P -p -v --) POSTC=("$S/")
tjob.batches -s PREC POSTC IC
PATH="$TMP/slow:$PATH" fv.fm.jobRun; rc=$?
kt_test_start "cp -R -P -p -v into the staging folder: rc 0, a progress line per entry (= the scan's count), the copy whole, the sources as they were"
fmt_manifest "$S" CPD
fmt_manifest "$CS" CSM2
if [[ $rc == 0 && "${TJOB_STATUS[*]}" == "0 0" && "${__TJ_Q[*]}" == "1 0" && ${__TJ_JOB[n]} == "${__TJ_JOB[ents]}" && ${#TJOB_LINES[@]} == 0 && -f $S/d1/b && -d $S/d1/e && -f $S/top && $CSM2 == "$CSM" ]]; then kt_test_pass "n ${__TJ_JOB[n]}, cur [${__TJ_JOB[cur]}]"
else kt_test_fail "rc $rc TJOB_STATUS ${TJOB_STATUS[*]} n ${__TJ_JOB[n]} ents ${__TJ_JOB[ents]} TJOB_LINES [${TJOB_LINES[*]-}]"; fi
ok "… the dialog's item from cp's line: a name of the copy (the destination's last component)" 'fv.fm._jsrc "${__TJ_JOB[cur]}" && [[ " d1 a b e top " == *" $REPLY "* ]]' "[${__TJ_JOB[cur]}] [$REPLY]"
fv.fm.jobEnd
ok "… jobEnd: the staging folder and the copy in it gone" '[[ ! -e $S ]]'
fv.fm.jobNew Copy
fv.fm.jobStage "$T"; S=$REPLY
# (this job's own staging folder: the last one's is gone — a cp let start
# into it would make it again, outside every job)
POSTC=("$S/")
tjob.batches PREC POSTC IC
TICK='fmt_slow_count "$TMP/slow/slow.log"; if (( REPLY >= 1 )); then tjob.cancel; fi'
: > "$TMP/slow/slow.log"
PATH="$TMP/slow:$PATH" fv.fm.jobRun; rc=$?
TICK=''
sleep 1.2
fmt_slow_count "$TMP/slow/slow.log"; n=$REPLY
mapfile -t SL < "$TMP/slow/slow.log"
fmt_manifest "$CS" CSM2
t_stages; st=$REPLY
ok "cancelled after the first item started: rc 1, no item done, none started after, the staging folder gone (no .kfm-job-* in T), the sources as they were" \
    '[[ $rc == 1 && $n == 1 && "${SL[*]}" != *done* && ! -e $S && -z $st && $CSM2 == "$CSM" ]]' "rc $rc n $n [${SL[*]}] stages [$st]"
fv.fm.jobEnd

# ---- the TUI --------------------------------------------------------------------------
kt_test_section "021: the calls of who runs a job (tjob.add's options, tjob.get, tjob.keep, tjob.moved, USR1)"
t_clean
fv.fm.jobNew Calls
fv.fm.jobStage "$T"; S=$REPLY
# (the options: -o, -i, -l, each by itself)
: > "$R/o1"
REPLY=r0 RESULT=r1
tjob.add -o "$R/o1" -- sh -c 'echo out; echo err >&2'; rc=$?
ok "tjob.add keeps REPLY, RESULT is the batch's number" '[[ $rc == 0 && $REPLY == r0 && $RESULT == 0 ]]' "$rc $REPLY $RESULT"
tjob.count; n=$RESULT
t_go
ok "tjob.add -o FILE: the tool's stdout in FILE, its stderr the job's message; tjob.count: how many" \
    '[[ $RC == 0 && $n == 1 && $(< "$R/o1") == out && "${TJOB_LINES[*]}" == err && ${TJOB_STATUS[0]} == 0 ]]' "rc $RC n $n [$(< "$R/o1")] TJOB_LINES [${TJOB_LINES[*]-}]"
fv.fm.jobEnd
t_clean
fv.fm.jobNew -s Inner
tjob.add -i -- "${F[@]}" p:'a -> b\n' exit:3
jb p:'c -> d\n' "touch:$R/i2"
t_go; y=$REPLY
ok "tjob.add -i: a status of 3 is recorded, no failure of the job (REPLY 0, a -s job goes on); a line with ' -> ' of it is a message, no progress" \
    '[[ $RC == 0 && $y == 0 && "${TJOB_STATUS[*]}" == "3 0" && ${__TJ_JOB[fail]} == 0 && -e $R/i2 && "${TJOB_LINES[*]}" == "a -> b" && ${__TJ_JOB[n]} == 1 ]]' \
    "rc $RC $y TJOB_STATUS [${TJOB_STATUS[*]}] fail ${__TJ_JOB[fail]} TJOB_LINES [${TJOB_LINES[*]-}] n ${__TJ_JOB[n]}"
jb exit:3
t_go
ok "… without -i the same status stops it (rc 2)" '[[ $RC == 2 && ${__TJ_JOB[fail]} == 1 ]]' "rc $RC fail ${__TJ_JOB[fail]}"
t_clean
LG=()
t_lf() { if [[ $1 == no* ]]; then return 1; fi; LG+=("$1"); }
fv.fm.jobNew Lines
tjob.add -l t_lf -- "${F[@]}" p:'one -> 1\nno, not mine\ntwo\r\n\nthree' exit:4
jb p:'four\n'
tjob.add -i -l t_lf -- "${F[@]}" p:'five\nno more\n' exit:4
t_go; y=$REPLY
ok "tjob.add -l FUNC: FUNC gets each line of that batch (a CR at the end dropped), one it says rc 1 to is a message, as are the other batches' lines; the status counts, with -i it does not" \
    '[[ $RC == 0 && $y == 1 && "$(printf "%s|" "${LG[@]}")" == "one -> 1|two|three|five|" && "$(printf "%s|" "${TJOB_LINES[@]}")" == "no, not mine|four|no more|" && "${TJOB_LINES_BATCH[*]}" == "0 1 2" && ${__TJ_JOB[n]} == 0 ]]' \
    "rc $RC $y LG [$(printf "%s|" "${LG[@]}")] TJOB_LINES [$(printf "%s|" "${TJOB_LINES[@]}")] TJOB_LINES_BATCH [${TJOB_LINES_BATCH[*]}] n ${__TJ_JOB[n]}"
fv.fm.jobEnd
# (all of it, in another order, by a work function)
CD=$T/cdir
mkdir -p -- "$CD"
tjob.hold "$CD"; CF=$RESULT
t_clean
: > "$R/o2"
WR=() WB=''
t_wadd() {
    tjob.add -k -i -o "$R/o2" -w 5 -c "$CD" "$CF" sh -c 'pwd -P'; WR+=("$?") WB=$RESULT
    tjob.progress 1 1
    return 1
}
fv.fm.jobNew Work
jb p:'x\n'
t_go
tjob.work t_wadd; rc=$?
ok "tjob.add -k -i -o -w -c by a work function (any order, no --): added to the running job, run after it, in its folder, -k and the weight kept" \
    '[[ $rc == 0 && "${WR[*]}" == 0 && ${TJOB_STATUS[WB]} == 0 && ${__TJ_CK[WB]} == 1 && ${__TJ_W[WB]} == 5 && $(< "$R/o2") -ef $CD ]]' \
    "rc $rc WR [${WR[*]}] b $WB TJOB_STATUS [${TJOB_STATUS[*]}] __TJ_CK [${__TJ_CK[WB]-}] __TJ_W [${__TJ_W[*]}] o2 [$(< "$R/o2")] TJOB_LINES [${TJOB_LINES[*]-}]"
# (from outside while the job runs: before any work function and after one)
for x in 0 1; do
    t_clean
    fv.fm.jobNew Outside
    if (( x )); then tjob.work t_wadd || :; fi
    jb "touch:$R/up" sleep:0.4
    tjob.count; n=$RESULT OA=''
    TICK='if [[ -e $R/up && -z $OA ]]; then OA=0; jb p:"late\n" || OA=$?; tjob.workAdd t_wadd || OA+=$?; fi'
    t_go
    TICK=''
    tjob.count
    ok "tjob.add and tjob.workAdd while the job runs, not from its work function$( (( x )) && echo ', one having run before'): rc 2, nothing added" \
        '[[ $RC == 0 && $OA == 22 && $RESULT == "$n" ]]' "rc $RC OA [$OA] batches $RESULT of $n"
done
if [[ -n $CF ]]; then exec {CF}<&-; fi
# (malformed; BF an fd on the folder T: what is wrong is only what is meant)
t_clean
tjob.hold "$T"; BF=$RESULT
bad=''
bads() {
    tjob.count; local n=$RESULT r=0
    REPLY=r0 RESULT=r1
    tjob.add "$@" || r=$?
    if ! [[ $r == 2 && $REPLY == r0 && -z $RESULT && ${#__TJ_O[@]} == "$n" && ${#__TJ_OF[@]}${#__TJ_LF[@]}${#__TJ_CD[@]} == 000 && ${#__TJ_HO[@]}${#__TJ_HC[@]}${#__TJ_HF[@]} == 000 && ${__TJ_JOB[tw]} == 1 ]]; then bad+=" [$*]:$r"; fi
}
fv.fm.jobNew Bad
jb p:'x\n'
bads
bads --
bads -w
bads -w x ft
bads -w '' ft
bads -w -1 ft
bads -o
bads -o '' ft
bads -i -l t_nosuch -- ft
bads -l '' ft
bads -o "$R/o" -l t_lf -c "$T"
bads -o "$R/o" -l t_lf -c "$T" x -- ft
bads -o "$R/o" -l t_lf -c '' "$BF" -- ft
bads -c "$T" 0 -- ft
bads -o "$R/o" -l t_lf
bads -o "$R/o" -l t_lf -c "$T" "$BF" -z ft
bads -o "$R/o" -l t_lf -- A=b ft
bads -o "$R/o" -l t_lf -- -x
bads -P
bads -P t_nosuch -- ft
bads -p '' ft
bads -c "$T" "$BF" -q t_nosuch -- ft
bads -q t_lf -- ft
bads -P t_lf -p t_lf -- A=b ft
tjob.workAdd t_nosuch && bad+=' tjob.workAdd'
if [[ -n $BF ]]; then exec {BF}<&-; fi
t_go
ok "a malformed tjob.add: rc 2, nothing of it added, RESULT '', REPLY kept, the job runs what it had" '[[ -z $bad && $RC == 0 && "${TJOB_STATUS[*]}" == 0 ]]' "$bad rc $RC TJOB_STATUS [${TJOB_STATUS[*]}]"
tjob.cancel
r=0; jb p:'x\n' || r=$?
ok "… and one of a cancelled job, and with no job: rc 2" '[[ $r == 2 ]] && tjob.isCancelled && tjob.isOpen && fv.fm.jobEnd && ! tjob.isOpen && { r=0; jb p:x || r=$?; (( r == 2 )); }' "$r"

# (tjob.scan -d)
t_clean
SDW=1; if ! stat -c %d / >/dev/null 2>&1; then SDW=2; fi
JPS1=$__TJ_PF JSD1=$__FV_FM_JSD
__TJ_PF=0 __FV_FM_JSD=$SDW
fv.fm.jobNew Scan; tjob.scan IP; w="$? ${TJOB_ENTRIES[*]}|${TJOB_MOUNTS[*]}"; fv.fm.jobEnd
__FV_FM_JSD=''
fv.fm.jobNew Scan; tjob.scan -d "$SDW" IP; w+="/$? ${TJOB_ENTRIES[*]}|${TJOB_MOUNTS[*]}"; fv.fm.jobEnd
fv.fm.jobNew Scan
r=''; for x in 3 x 12; do tjob.scan -d "$x" IP; r+=$?; done; tjob.scan -d 1; r+=$?
n=${#__TJ_O[@]}
fv.fm.jobEnd
__TJ_PF=$JPS1 __FV_FM_JSD=$JSD1
ok "tjob.scan -d HOW without -printf: the devices read as HOW says (TJOB_MOUNTS 0 0 0), without it not, whatever kfm's own probe said; another HOW, no ITEMS: rc 2, nothing run" \
    '[[ $w == "0 4 1 0|  /0 4 1 0|0 0 0" && $r == 2222 && $n == 0 ]]' "[$w] r $r n $n"

# (what the job knows)
t_clean
fv.fm.jobNew Know
fv.fm.jobStage "$T"; S=$REPLY
tjob.folder; D=$RESULT REPLY=r1 w=''
for x in state stage mfd lost lines ents dirs sm; do RESULT=x; tjob.get "$x"; w+="$?$RESULT|"; done
for x in nosuch '' st T title; do RESULT=x; tjob.get "$x"; w+="$?$RESULT|"; done
ok "tjob.get: state, stage, mfd, lost, lines, ents, dirs, sm; another key (no key, one of the runner's own): rc 2, RESULT ''; REPLY kept" \
    '[[ $w == "0new|0$S|0$D|00|00|0|00|00|2|2|2|2|2|" && $REPLY == r1 ]]' "[$w] $REPLY"
# (a cancel, tjob.keep)
t_keep() { : > "$S/staged"; jb "touch:$R/up" "sleep:$LONG"; TICK='if [[ -e $R/up ]]; then tjob.cancel; fi'; t_go; TICK=''; }
REPLY=r0; tjob.keep; r=$?; tjob.keep x; r+=$? y=$REPLY; tjob.keep ''; r+=$?
t_keep; a=0; if [[ -e $S/staged ]]; then a=1; fi
fv.fm.jobEnd; rc=$?
ok "tjob.keep: a cancel leaves the staging folder and what is in it, jobEnd removes it; another word: rc 2, nothing changed" \
    '[[ $r == 022 && $y == r0 && $RC == 1 && $a == 1 && $rc == 0 && ! -e $S ]]' "$r $y rc $RC there $a end $rc"
r=0; tjob.keep || r=$?
t_clean
fv.fm.jobNew Keep0
fv.fm.jobStage "$T"; S=$REPLY
tjob.keep 1; tjob.keep 0
t_keep; a=0; if [[ -e $S ]]; then a=1; fi
fv.fm.jobEnd
ok "tjob.keep 0: a cancel removes it again; tjob.keep without a job: rc 2" '[[ $RC == 1 && $a == 0 && $r == 2 ]]' "rc $RC there $a $r"
t_clean
fv.fm.jobNew Keep1
fv.fm.jobStage "$T"; S=$REPLY
t_keep; a=0; if [[ -e $S ]]; then a=1; fi
fv.fm.jobEnd
ok "… and so it does in the next job (no tjob.keep)" '[[ $RC == 1 && $a == 0 ]]' "rc $RC there $a"

# (tjob.moved)
# mj — a job staged in T/m1, a file and its own folder in the staging folder: S its path, N its name, D the folder's name
mj() { t_clean; rm -rf -- "$T/m1" "$T/m2" "$T/m3"; mkdir -- "$T/m1" "$T/m2"; fv.fm.jobNew Moved; fv.fm.jobStage "$T/m1"; S=$REPLY N=${REPLY##*/}; tjob.folder; D=${RESULT##*/}; : > "$S/staged"; }
mj
REPLY=r0; tjob.moved "$T/m1"; r=$? y=$REPLY
tjob.get stage; a=$RESULT; tjob.get mfd; b=$RESULT
tjob.moved ''; r+=$?
fv.fm.jobEnd; rc=$?
ok "tjob.moved to the same folder: rc 0, nothing changed, REPLY kept, jobEnd removes the staging folder; no DIR: rc 2" \
    '[[ $r == 02 && $y == r0 && $a == "$S" && $b == "$S/$D" && $rc == 0 && ! -e $S ]]' "$r $y [$a] [$b] end $rc"
mj
mv -- "$T/m1" "$T/m3"
tjob.moved "$T/m3"; r=$?
tjob.get stage; a=$RESULT; tjob.get mfd; b=$RESULT c=0
if [[ -e $a/staged ]]; then c=1; fi
fv.fm.jobEnd; rc=$?
ok "tjob.moved after the target folder was renamed: the staging folder and the job's own in it followed, jobEnd removes it there" \
    '[[ $r == 0 && $a == "$T/m3/$N" && $b == "$T/m3/$N/$D" && $c == 1 && $rc == 0 && -d $T/m3 && ! -e $T/m3/$N ]]' "$r [$a] [$b] $c end $rc"
# mjno WHAT — S still where it was, nothing of m2's removed, jobEnd refuses
mjno() {
    tjob.moved "$T/m2"; r=$?
    tjob.get stage; a=$RESULT x=0
    if tjob.isStage "$S"; then x=1; fi
    if tjob.isStage "$T/m2/$N"; then x=2; fi
    fv.fm.jobEnd; rc=$? y=$REPLY
    ok "tjob.moved to a folder that $1: rc 1, not followed; neither is removed (jobEnd: refused)" '[[ $r == 1 && $a == "$S" && $x == 0 && $rc == 1 && $y == refused ]] && '"$2" "$r [$a] $x end $rc $y"
}
mj
mjno 'has no such staging folder' '[[ -z $(ls -A "$T/m2") ]]'
mj
mkdir -- "$T/m2/$N"; : > "$T/m2/$N/keep"
mjno "has a folder of its name without the job's own in it" '[[ -e $T/m2/$N/keep ]]'
mj
mkdir -- "$O/mv-victim" "$O/mv-victim/$D"
if mkl "$T/m2/$N" "$O/mv-victim"; then
    mjno 'has a link of its name' '[[ -d $O/mv-victim/$D ]]'
    rm -f -- "$T/m2/$N" 2>/dev/null || rmdir -- "$T/m2/$N" 2>/dev/null
else kt_test_start "tjob.moved to a folder that has a link of its name"; kt_test_pass "SKIP: ENV no link could be made here"; fi
t_clean
rm -rf -- "$T/m1" "$T/m2" "$T/m3" "$CD"
r=0; fv.fm.jobNew NoStage; tjob.moved "$T" || r=$?; fv.fm.jobEnd
ok "tjob.moved in a job without a target folder: rc 2" '[[ $r == 2 ]]' "$r"
# (the watchdog told of it: kfm killed outright after the target folder was renamed and tjob.moved called with DIR)
# mk DIR — that; WM what kfm told the watchdog in tjob.moved
mk() {
    t_clean; rm -rf -- "$T/m1" "$T/m2" "$T/m3" "$R0/mk" "$R0/mk.wd"; mkdir -- "$T/m1" "$T/m2"
    (
        trap - EXIT
        fv.fm.jobNew Moved; fv.fm.jobStage "$T/m1"; N=${REPLY##*/}; tjob.folder; : > "$T/m1/$N/staged"
        mv -- "$T/m1" "$T/m3"
        mkdir -- "$T/m2/$N"; : > "$T/m2/$N/keep"
        eval "t_wm_$(declare -f tjob._wd)"
        tjob._wd() { printf '%s\n' "$1" >> "$R0/mk.wd"; t_wm_tjob._wd "$@"; }
        : > "$R0/mk.wd"
        tjob.moved "$1" || :
        printf '%s' "$N" > "$R0/mk"
        while :; do sleep 0.1; done
    ) </dev/null >/dev/null 2>&1 &
    bg=$!
    for (( i = 0; i < 400; i++ )); do [[ -s $R0/mk ]] && break; sleep 0.05; done
    { kill -KILL "$bg"; wait "$bg"; } 2>/dev/null
    N=$(cat "$R0/mk") WM=$(cat "$R0/mk.wd")
    for (( i = 0; i < ${2:-200}; i++ )); do [[ -e $T/m3/$N ]] || break; sleep 0.05; done
}
R0=$TMP/run0
mkdir -p -- "$R0"
mk "$T/m3"
ok "… followed, and kfm killed outright: the watchdog, told the new path, removes the staging folder there" \
    '[[ -n $N && $WM == "s $T/m3/$N" && -d $T/m3 && ! -e $T/m3/$N && -e $T/m2/$N/keep ]]' "[$N] [$WM] $(ls -A "$T/m3")"
mk "$T/m2" 30
ok "… not followed: the watchdog is told nothing, and nothing is removed, neither there nor in the folder named" \
    '[[ -n $N && -z $WM && -e $T/m3/$N/staged && -e $T/m2/$N/keep ]]' "[$N] [$WM] $(ls -A "$T/m2" "$T/m3")"
mk "$T" 1
ok "… nor for a folder with nothing of that name in it" '[[ -n $N && -z $WM && -e $T/m3/$N/staged ]]' "[$N] [$WM] $(ls -A "$T/m3")"
rm -rf -- "$T/m1" "$T/m2" "$T/m3"

# (the caller's own trap for USR1)
UU=0
trap 'UU=$(( UU + 1 ))' USR1
w=$(trap -p USR1)
t_clean
fv.fm.jobNew Trap; jb p:'x\n'; t_go
a=$(trap -p USR1)
fv.fm.jobEnd
y=$(trap -p USR1)
kill -USR1 "$BASHPID"
ok "the caller's trap for USR1: the job's own while a job is open, the caller's again after jobEnd, and it runs" '[[ $RC == 0 && $a != "$w" && $y == "$w" && $UU == 1 ]]' "rc $RC [$a] [$y] UU $UU"
fv.fm.jobNew Trap; jb p:'x\n'
exec() { builtin exec {__tj_w}>&-; return 1; }
tjob._wdon
unset -f exec
y=$(trap -p USR1)
fv.fm.jobEnd
ok "… and after a watchdog that does not start" '[[ $y == "$w" && $(trap -p USR1) == "$w" ]]' "[$y]"
( fv.fm.jobNew Sub; jb p:'x\n'; t_go; fv.fm.jobEnd; trap -p USR1 > "$R/trap.sub"; trap 'x=1' USR1; fv.fm.jobNew Sub; jb p:'x\n'; t_go; fv.fm.jobEnd; trap -p USR1 >> "$R/trap.sub" )
y=$(< "$R/trap.sub")
ok "… in a subshell: the parent's trap, not active there, is not set by it; the subshell's own is" "[[ \$y == \"trap -- 'x=1' SIGUSR1\" || \$y == \"trap -- 'x=1' USR1\" ]]" "[$y]"
trap '' USR1
fv.fm.jobNew Trap; jb p:'x\n'; t_go; fv.fm.jobEnd
y=$(trap -p USR1)
trap - USR1
ok "… and an ignored one stays ignored" '[[ $RC == 0 && $y == "trap -- '"''"' "* ]]' "rc $RC [$y]"
t_clean

R0=$TMP/run0
mkdir -p -- "$R0"
kt_test_section "021: the functions in a batch's process (tjob.add -P, -p, -q)"
CD=$T/hdir
mkdir -p -- "$CD"
tjob.hold "$CD"; CF=$RESULT
printf given > "$R0/given"
# (HX an fd of kfm's, 17 the one -p opens)
exec {HX}<"$R0/given"
# hl TEXT — a line of the log HL: the order and what each moment sees
HL=$R0/h.log
hl() { printf '%s\n' "$1" >> "$HL"; }
hfd() { if { : <&"$1"; } 2>/dev/null; then REPLY=open; else REPLY=closed; fi; }
hin() { local x='' r=0; IFS= read -r -t 1 x || r=$?; REPLY="$r:$x"; }
# (each takes the first operand off, at the place after the tool's log)
hcut() { local -n h_a=$1; h_a=("${h_a[@]:0:2}" "${h_a[@]:3}"); }
h_P() { local REPLY a; hfd "$HX"; a=$REPLY; hfd "$CF"; a+=" $REPLY"; hin; hl "P $1 $# $a $REPLY"; echo 'said by P' >&2; hcut "$2"; }
h_p() { local REPLY a; hfd "$HX"; a=$REPLY; hfd "$CF"; a+=" $REPLY"; hin; hl "p $1 $# $a $REPLY $([[ . -ef $CD ]] && echo in)"; echo 'said by p' >&2; exec 17<"$R0/given"; hcut "$2"; }
h_q() { hl "q $1 $# $([[ $3 == "$CF" ]] && echo fd) $([[ . -ef $CD ]] && echo in)"; echo 'said by q'; hcut "$2"; }
eval "t_gap_$(declare -f tjob._cdgap)"
tjob._cdgap() { hl gap; }
eval "t_ht_$(declare -f tjob._tell)"
tjob._tell() { hl told; t_ht_tjob._tell; }
# ha OPTIONS… — a batch with them (in CD; its operands a b c d into h.args, fd 17 into h.17)
{ printf '#!%s\n' "$BASH"; printf '%s\n' 'log=$1; shift; printf "%s " "$@" > "$log"; x=none; if { : <&17; } 2>/dev/null; then IFS= read -r x <&17; fi; printf %s "$x" > "$log.17"'; } > "$BIN/hargs" && chmod +x "$BIN/hargs" || exit 1
ha() { rm -f -- "$HL" "$R0/h.args" "$R0/h.args.17"; tjob.add -c "$CD" "$CF" -k "$@" -- hargs "$R0/h.args" a b c d; }
# hs — REPLY = what is in the log and what the tool got
hs() { REPLY="$(tr '\n' '/' < "$HL")$(cat "$R0/h.args" 2>/dev/null || echo 'not run ')$(cat "$R0/h.args.17" 2>/dev/null)"; }
t_clean
fv.fm.jobNew Hooks
jb p:'x\n'
ha -q h_q -P h_P -p h_p; t_go; hs
ok "-P, -p and -q: the watchdog told, -P with every fd open (stdin at its end), the others closed but -c's, -p (stdin at its end; the fd it opens is the tool's), the folder entered, -q in it with -c's fd, the tool with the operands they left; what they print is among the batch's lines" \
    '[[ $RC == 0 && $REPLY == "told/told/P 1 2 open open 1:/p 1 2 closed open 1: /gap/q 1 3 fd in/d given" && "${TJOB_LINES[*]}" == "x said by P said by p said by q" && "${TJOB_LINES_BATCH[*]}" == "0 1 1 1" ]]' \
    "rc $RC [$REPLY] TJOB_LINES [${TJOB_LINES[*]-}] TJOB_LINES_BATCH [${TJOB_LINES_BATCH[*]-}]"
bad=''
for x in P p q; do
    t_clean; fv.fm.jobNew One
    ha "-$x" "h_$x"; t_go; hs
    case $x in
        P) y='told/P 0 2 open open 1:/gap/b c d none' ;;
        p) y='told/p 0 2 closed open 1: /gap/b c d given' ;;
        q) y='told/gap/q 0 3 fd in/b c d none' ;;
    esac
    if ! [[ $RC == 0 && $REPLY == "$y" ]]; then bad+=" $x:$RC[$REPLY]"; fi
done
t_clean; fv.fm.jobNew None
ha; t_go; hs
ok "… each of them alone, and none" '[[ -z $bad && $REPLY == "told/gap/a b c d none" ]]' "$bad [$REPLY]"
h_no() { echo "no from $1"; return 1; }
h_all() { local -n h_a=$2; h_a=(); }
bad=''
for x in P p q; do
    for y in h_no h_all h_gone; do
        t_clean; fv.fm.jobNew No
        if [[ $y == h_gone ]]; then h_gone() { :; }; fi
        ha "-$x" "$y"
        if [[ $y == h_gone ]]; then unset -f h_gone; fi
        jb p:'after\n'
        t_go; hs
        if ! [[ $RC == 0 && $REPLY == *'not run ' && "${TJOB_STATUS[*]}" == '125 0' && ${__TJ_JOB[fail]} == 1 && ${TJOB_LINES[${#TJOB_LINES[@]} - 1]} == after ]]; then bad+=" $x $y:$RC[$REPLY][${TJOB_STATUS[*]}]"; fi
        if [[ $y == h_no && ${TJOB_LINES[0]} != 'no from 0' || $y == h_all && ${TJOB_LINES[*]} != after ]]; then bad+=" $x TJOB_LINES[${TJOB_LINES[*]-}]"; fi
    done
done
ok "one that says no, leaves no word, or is no function any more: the tool is not run, status 125 (a failed batch), its message kept, the next batch runs" '[[ -z $bad ]]' "$bad"
# (by a work function: the batches' numbers, what is written of them after tjob.add)
HB=()
h_num() { local -n h_a=$2; echo "$1 ${HB[$1]-unset}"; [[ ${HB[$1]-} != no ]]; }
HK=0
t_hadd() {
    local x r=0
    for x in one no three; do
        tjob.add -P h_num -p h_num -c "$CD" "$CF" -k -q h_num -- "$BIN/ft" "nonce:$NONCE" "p:ran $x\\n" || r=1
        HB[RESULT]=$x
    done
    HK=$(( HK + 1 ))
    return "$(( r || HK == 2 ))"
}
t_clean
fv.fm.jobNew Work
jb p:'x\n'
t_go
tjob.work t_hadd; rc=$?
tjob.count
printf -v w '%s|' ${TJOB_LINES[@]+"${TJOB_LINES[@]}"}
ok "batches added by a work function: each function is called for its own batch, and knows what was written of it after tjob.add" \
    '[[ $rc == 0 && $w == "x|2 one|2 one|2 one|ran one|3 no|4 three|4 three|4 three|ran three|5 one|5 one|5 one|ran one|6 no|7 three|7 three|7 three|ran three|" && "${TJOB_STATUS[*]}" == "0 0 0 125 0 0 125 0" ]]' "rc $rc [$w] TJOB_STATUS [${TJOB_STATUS[*]}]"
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
eval "$(declare -f t_ht_tjob._tell | sed '1s/t_ht_//')"
eval "$(declare -f t_gap_tjob._cdgap | sed '1s/t_gap_//')"
t_clean
if [[ -n $CF ]]; then exec {CF}<&-; fi
exec {HX}<&-
rm -rf -- "$CD"

kt_test_section "021: the runner's own (tjob.new, tjob.onWait, tjob.onRemove)"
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
tjob.add -- kfmt-no-such-tool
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
if [[ ${!#} == */.kfm-job-* ]] && (( n > 0 )); then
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
rj() { t_clean; rm -f -- "$RL" "$R0/rmk.file"; tjob.new -m kfm; tjob.onRemove r_f; tjob.stage "$T"; S=$RESULT; : > "$S/x"; printf '%s\n' "$1" > "$R0/rmk"; }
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
( trap - EXIT; PATH=$RB:$P0; hash -r; tjob.new -m kfm; tjob.onRemove r_f; tjob.stage "$T"; : > "$RESULT/x"; printf '9\n' > "$R0/rmk"; printf '%s %s' "$BASHPID" "$RESULT" > "$R0/rk"; while :; do sleep 0.1; done ) </dev/null >/dev/null 2>&1 &
bg=$!
for (( i = 0; i < 200; i++ )); do [[ -s $R0/rk ]] && break; sleep 0.05; done
{ kill -KILL "$bg"; wait "$bg"; } 2>/dev/null
x=$(cat "$R0/rk"); S=${x#* }
for (( i = 0; i < 200; i++ )); do if [[ ! -e $S && -e $RL ]]; then break; fi; sleep 0.05; done
y=$(cat "$RL" 2>/dev/null)
ok "… the watchdog calls it too, when kfm was killed outright" '[[ -n $S && ! -e $S && $y == *" $S" && ${y%% *} != "${x%% *}" ]]' "[$x] [$y] $(ls -A "$T")"
printf '0\n' > "$R0/rmk"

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
