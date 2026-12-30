#!/usr/bin/env bash
# tj_testlib.sh - what the tjob test files 010_ and later share. Not a test file (the ktests
# runner picks up NNN_*.sh only). A file sources it and calls tj_init; then it asks for what it
# needs: tj_tools (the fake tool), tj_fbin (a fake find), tj_psbin (a fake ps). Every file has
# its own fixture folder and its own nonce, so that they run beside each other: a test that looks
# for processes left behind sees only its own file's.
# FM_TJOB_FILE=FILE (the mutant harness): that copy of the unit, loaded whole.
# FM_FIRSTFAIL=1: the first failed test ends the file (rc 1).
# TJ_SUITE_DIR: the folder of another suite that uses this file (kcl/ttreecmp/tests), for its
# fixtures.
#
#   tj_init "$0" "$@"   kbool, the unit, ktest; TMP the fixture folder, T a target folder in it,
#                       O a folder outside T, R the folder for a test's pid and word files,
#                       TMP/canary a tree that no test may change (tj_untouched); the current
#                       folder a scratch one; anything on stderr fails one test at the end
#   ok TITLE EXPR [INFO]   one test: EXPR eval'd
#   tj_new [-s]         tjob.new -m tj, with tj_onwait driving the polls (TICK)
#   tj_stage T          tjob.stage: REPLY the path, or rc and the word of tjob.get why
#   tj_run              tjob.run: its rc; REPLY how many tools failed (kept with rc 3)
#   tj_end              tjob.end: its rc; REPLY '' or the word why
#   t_go                tj_run, RC its rc
#   jb OP...            a batch of the fake tool (tj_tools)
#   TICK                eval'd after each poll of a job made by tj_new

export KBOOL_IMAGE=off
TJ_TESTS_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
KTESTS_LIB_DIR="$(cd "$TJ_TESTS_DIR/../../../ktests" && pwd)"
source "$KTESTS_LIB_DIR/ktest.sh"
TJ_KBOOL="$(cd "$TJ_TESTS_DIR/../../.." && pwd)/kbool.sh"
TJ_UNIT=${FM_TJOB_FILE:-"$(cd "$TJ_TESTS_DIR/.." && pwd)/tjob.sh"}

# (the unit is sourced here, outside every function: it declares its globals)
if [[ -n ${FM_TJOB_FILE-} ]]; then source "$TJ_KBOOL"; fi
source "$TJ_UNIT" || exit 1

tj_init() {
    local file=$1 name
    shift
    name=${file##*/} name=${name%.sh}
    kt_test_init "$name" "${TJ_SUITE_DIR:-$TJ_TESTS_DIR}" "$@"
    TMP="$(cd "$(kt_fixture_tmpdir)" && pwd)"
    : "${TMP:?no folder of its own}"
    TJ_ERR=$TMP/stderr.txt
    exec {TJ_ERRFD}>&2 2>"$TJ_ERR"
    local t
    t=$(trap -p EXIT)
    eval "set -- $t"
    trap "t_reap; tj_errcheck; ${3-}" EXIT
    set --
    if [[ -n ${FM_FIRSTFAIL-} ]]; then
        eval "tj_ff_$(declare -f kt_test_fail)"
        kt_test_fail() { tj_ff_kt_test_fail "$@"; exit 1; }
    fi
    mkdir -p -- "$TMP/cwd" "$TMP/run" "$TMP/o" "$TMP/j" "$TMP/canary/sub"
    printf outside > "$TMP/canary/keep.txt"
    printf deep > "$TMP/canary/sub/deep"
    T="$(cd -P -- "$TMP/j" && pwd)"
    O=$TMP/o R=$TMP/run R0=$TMP/run0
    mkdir -p -- "$R0"
    tj_sum "$TMP/canary" TJ_CANARY
    cd "$TMP/cwd" || exit 1
    WIN=0
    if [[ $OSTYPE == cygwin* || $OSTYPE == msys* ]]; then WIN=1; fi
    PROC=0
    if [[ -r /proc/$BASHPID/stat ]]; then PROC=1; fi
    MK=0
    if (( PROC )) && [[ -r /proc/$BASHPID/environ ]]; then MK=1; fi
    NONCE=tjt${name%%_*}-$BASHPID-$EPOCHSECONDS
    local l
    U8=''
    for l in C.UTF-8 en_US.UTF-8 C.utf8 en_US.utf8; do if t_u8 "$l"; then U8=$l; break; fi; done
}
tj_errcheck() {
    exec 2>&"$TJ_ERRFD"
    if [[ -s $TJ_ERR ]]; then
        kt_test_start "no unexpected output on stderr"
        kt_test_fail "$(head -c 800 "$TJ_ERR")"
    fi
}

ok() { kt_test_start "$1"; if eval "$2"; then kt_test_pass ok; else kt_test_fail "$2 [${3-}]"; fi; }

# ---- a job ----------------------------------------------------------------------
TICK=''
tj_onwait() {
    while tjob.isRunning; do
        tjob.poll 1
        if [[ -n $TICK ]]; then eval "$TICK" || :; fi
    done
}
tj_new() {
    local RESULT=''
    tjob.new "$@" -m tj || return 1
    tjob.onWait tj_onwait
}
tj_stage() {
    local RESULT='' r=0
    tjob.stage "$@" || r=$?
    if (( ! r )); then REPLY=$RESULT; return 0; fi
    tjob.get why
    REPLY=$RESULT
    return "$r"
}
tj_run() {
    local RESULT='' r=0
    tjob.run || r=$?
    if (( r != 3 )); then tjob.get fail; REPLY=$RESULT; fi
    return "$r"
}
tj_end() {
    local RESULT=''
    tjob.isOpen || return 0
    if tjob.end; then REPLY=''; return 0; fi
    tjob.get why
    REPLY=$RESULT
    return 1
}
t_go() { RC=0; tj_run || RC=$?; }

# ---- processes and files ----------------------------------------------------------
# LONG - the seconds a tool (and a grandchild: 60, in ft) sleeps when the test
# ends it: far beyond t_gone's 15 s, so only a kill passes
LONG=60
q=\'
# t_alive PID - rc 0 while PID runs (kproc's check: a zombie is gone, '' none)
t_alive() { kproc.alive "$1"; }
# t_pid FILE - REPLY = the pid in FILE ('' none)
t_pid() { REPLY=''; if [[ -s $1 ]]; then { IFS= read -r -d '' REPLY || :; } < "$1"; fi; }
# t_gone FILE... - wait up to 15 s (wall clock: the forks of a slow runner do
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
# t_desc PID... - prints each PID's stat (state, ppid) and command line
t_desc() { local p s c; for p; do s=$(< "/proc/$p/stat") 2>/dev/null; c=$(tr "\\0" " " < "/proc/$p/cmdline" 2>/dev/null); printf "{%s: %s | %s} " "$p" "${s#*) }" "$c"; done; }
# t_clear - wait up to 5 s for t_nonce to find nothing; REPLY what is left
t_clear() {
    local e=$(( ${EPOCHREALTIME//[!0123456789]/} + 5000000 ))
    while t_nonce; [[ -n $REPLY ]]; do
        if (( ${EPOCHREALTIME//[!0123456789]/} >= e )); then return 1; fi
        sleep 0.05
    done
}
# t_nonce - REPLY = the pids whose command line holds this file's nonce, or
# whose environment KFMT_NONCE is it ('' none, or no /proc). On the Windows
# runtimes the environment only of programs from this bash's own folder (all
# a job here starts is): that of a native one can end this very shell, status
# 129 (FM-N23; seen twice here, somebody's php beside the test)
t_nonce() {
    local d e m x u=''
    local -a c=() v=()
    REPLY=''
    if ! (( PROC )) || [[ -z ${NONCE-} ]]; then return 0; fi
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
# t_reap - every process this file started that is left (by the pid files
# and the nonce) killed by pid
t_reap() {
    local f p
    [[ -n ${R-} ]] || return 0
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
# t_clean - the pid files gone, the job closed
t_clean() { rm -f -- "$R"/*; tj_end >/dev/null 2>&1 || :; }
# t_stages - REPLY = the .tj-job-* entries in T
t_stages() {
    local e
    REPLY=''
    tj_gl
    for e in "$T"/.tj-job-*; do REPLY+="${e##*/} "; done
    tj_gl_off
}
# t_u8 - rc 0: LC_ALL=$1 is a UTF-8 locale here
t_u8() { local LC_ALL=$1 x=$'\xc3\xa9'; (( ${#x} == 1 )); } 2>/dev/null
# t_env FILE - E = the record ft env:FILE wrote
t_env() { E=(); mapfile -d '' -t E 2>/dev/null < "$1" || :; }

# tj_under PATH: PATH lies under $TMP (no .. component): every fixture call
# that removes refuses anything else
tj_under() { [[ -n ${TMP-} && $1 == "$TMP"/* && /$1/ != */../* ]]; }
# tj_gl / tj_gl_off: dotglob + nullglob on / the caller's state back
tj_gl() { TJ_SH=''; shopt -q dotglob || TJ_SH+='dotglob '; shopt -q nullglob || TJ_SH+='nullglob '; shopt -s dotglob nullglob; }
tj_gl_off() { [[ $TJ_SH != *dotglob* ]] || shopt -u dotglob; [[ $TJ_SH != *nullglob* ]] || shopt -u nullglob; }

# tj_sum DIR VAR - VAR = one line per entry below DIR (a link is an entry of its own):
# its kind, its path in DIR, a link's target or a file's cksum
tj_sum() {
    local tj_s=''
    tj_gl
    tj_walk "$1" ''
    tj_gl_off
    printf -v "$2" '%s' "$tj_s"
}
tj_walk() {
    local e r
    for e in "$1"/*; do
        r=$2${e##*/}
        if [[ -L $e ]]; then tj_s+="l $r $(readlink -- "$e")"$'\n'
        elif [[ -d $e ]]; then tj_s+="d $r"$'\n'; tj_walk "$e" "$r/"
        else tj_s+="f $r $(cksum < "$e")"$'\n'; fi
    done
}
# tj_untouched - one test: the canary tree is as it was made
tj_untouched() {
    local now
    tj_sum "$TMP/canary" now
    kt_test_start "nothing outside the target folder changed"
    if [[ $now == "$TJ_CANARY" ]]; then kt_test_pass ok; else kt_test_fail "[$now] was [$TJ_CANARY]"; fi
}
# tj_nostage - one test: no staging folder is left in T
tj_nostage() {
    t_clean
    t_stages
    ok "no staging folder left in T" '[[ -z $REPLY ]]' "$REPLY"
}

declare -A LK=()
# mkl LINK TARGET - a link to the folder TARGET (native, the runtime's own, a junction); rc 1 none
mkl() {
    local c a b
    tj_under "$1" || return 2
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

# ---- the fake tools -----------------------------------------------------------
# tj_tools: BIN with ft and fa, first on PATH; F the words of a batch of ft
# ft nonce:N OP... - the OPs in order: p:TEXT (printf %b), rep:N:C (C N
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
# fa LOG ARG... - appends "@@" ARG... (NUL-ended) to LOG
tj_tools() {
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
    export PATH="$BIN:$PATH"
    F=(ft "nonce:$NONCE")
}
jb() { tjob.add -- "${F[@]}" "$@"; }

# tj_fbin: FB with a fake find - `-maxdepth` (the -printf probe): rc 0; else per absolute
# argument the records `0 5 d` and `1 9 f4` (the item on device 5, an entry
# of 4 bytes on device 9; without -printf: the path and path/x); FMSG=1: a
# message of find's after them (stderr); FSLEEP=FILE: its pid there, then it
# sleeps 60 s (exec, the nonce in its environment); rc FEXIT (0)
tj_fbin() {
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
}
# tj_psbin: PB with a fake ps - `PID PPID` lines from /proc (the Windows runtimes'
# ppid file, else stat's field 4), as `ps -A -o pid= -o ppid=` prints them
tj_psbin() {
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
}

# tj_scanfix: SC, a tree for the scans (a space, a leading `-`, a newline in names,
# where this file system keeps one: NLOK), IT its items with one that is not there, IP
# the first three; JPF0 1 where this find has -printf
tj_scanfix() {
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
}

# tj_slow_cp DIR SECS - a `cp` in DIR, to go first on PATH: one real cp (found now) per
# source operand, each after a sleep of SECS; DIR/slow.log gets `start ITEM` before an
# item's sleep and `done ITEM rc=N` after it. tj_slow_count LOG: REPLY = the starts
tj_slow_cp() {
    local real sl
    real=$(type -P cp) sl=$(type -P sleep) || return 1
    mkdir -p -- "$1" || return 1
    : > "$1/slow.log"
    {
        printf '#!%s\n' "$BASH"
        printf 'REAL=%q SLEEP=%q LOG=%q SECS=%q\n' "$real" "$sl" "$1/slow.log" "$2"
        cat <<'EOF'
opts=() items=() dd=0
for a; do
    if (( dd )); then items+=("$a")
    elif [[ $a == -- ]]; then dd=1
    elif [[ $a == -?* ]]; then opts+=("$a")
    else items+=("$a"); fi
done
dest=${items[${#items[@]} - 1]}
unset "items[$(( ${#items[@]} - 1 ))]"
rc=0
for it in "${items[@]}"; do
    printf 'start %q\n' "$it" >> "$LOG"
    "$SLEEP" "$SECS"
    "$REAL" "${opts[@]}" -- "$it" "$dest"
    r=$?
    if (( r )); then rc=$r; fi
    printf 'done %q rc=%s\n' "$it" "$r" >> "$LOG"
done
exit $rc
EOF
    } > "$1/cp" && chmod +x "$1/cp" || return 1
}
tj_slow_count() {
    local l n=0
    while IFS= read -r l; do if [[ $l == start\ * ]]; then n=$(( n + 1 )); fi; done < "$1"
    REPLY=$n
}
