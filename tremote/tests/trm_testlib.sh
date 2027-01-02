#!/usr/bin/env bash
# trm_testlib.sh - what the tremote test files share. Not a test file (the ktests runner picks up
# NNN_*.sh only). TREMOTE_FILE=FILE: that copy of the unit instead.
#
#   is WHAT GOT WANT     a test: GOT is WANT
#   has WHAT GOT PART    a test: PART is in GOT
#   skip WHAT WHY        a test that cannot run here
#   call OBJ.MEMBER ARG...   R = "rc RESULT|REPLY", both set to old before; nothing may be printed
#   rows PREFIX FIELD... R = the arrays PREFIX_FIELD, a line per entry, `|` between the fields; LF as <L>,
#                        TAB as <T>, and no byte that is no ASCII: <XX>
#   fs [VAR=VALUE...]    the stand-in's variables (fakessh.sh) for the next Start: these and no other
#   ended                R = '' when every process of every stand-in so far has ended, looked at for 5 s
#   left                 what there is in TMPDIR, but for the FIFOs `sh-np.*` that bash makes for a <( ) where there is no /dev/fd:
#                        a shell that is killed leaves its own
#   holds TEXT DIR       the plain files below DIR with TEXT in them (never grep -r: that of the BSDs opens a FIFO, and waits for ever)
#   soon WHAT MS         a test: it took no longer than 15 s. What is told apart is a stub that sleeps for 50 s or more, or an end
#                        that never comes: a loaded computer takes seconds for a tenth of one
#   ms                   REPLY = the time in ms
#   lns TARGET LINK      a link that leads anywhere (Windows: the runtime's own kind, which needs no right)
# A file that stands in one test for TRM_LIMIT seconds (300) is killed, and says in which (guard). That one process also
# stops the sshds of the file, $TMP/fs/srv, when its shell has been killed.
# $TMP the folder of the file; $TMP/t is TMPDIR: the private folders are in there

source "$(cd "$(dirname "${BASH_SOURCE[0]}")/../../../ktests" && pwd)/ktest.sh"
TRM_TESTS="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
UNIT=${TREMOTE_FILE:-"$(cd "$TRM_TESTS/.." && pwd)/tremote.sh"}
source "$UNIT" || exit 1

# (of a failure the gate keeps one line only: that has to name the test)
eval "$(declare -f kt_test_start kt_test_fail | sed 's/^kt_test_start /started /; s/^kt_test_fail /failed /')"
kt_test_start() { TEST_IS=$*; if [[ -n ${TMP-} && -d $TMP/fs ]]; then printf '%s\n' "$*" > "$TMP/fs/at"; fi; started "$@"; }
kt_test_fail() { failed "$TEST_IS: $*"; }

is() {
    kt_test_start "$1"
    if [ "$2" = "$3" ]; then kt_test_pass ok; else kt_test_fail "[$2] want [$3]"; fi
}
has() {
    kt_test_start "$1"
    if [[ $2 == *"$3"* ]]; then kt_test_pass ok; else kt_test_fail "[$2] has no [$3]"; fi
}
skip() { kt_test_start "$1"; kt_test_pass "SKIP: $2"; }

call() {
    local rc=0
    RESULT=old REPLY=old
    "$@" > "$TMP/said" 2>&1 || rc=$?
    R="$rc $RESULT|$REPLY"
    if [[ -s $TMP/said ]]; then R+=" SAID $(<"$TMP/said")"; fi
}
rows() {
    local p=$1 f l i LC_ALL=C x c
    shift
    local -n n=${p}_name
    R=''
    for i in "${!n[@]}"; do
        l=''
        for f; do local -n a=${p}_$f; l+="|${a[i]-UNSET}"; done
        l=${l//$'\t'/<T>} l=${l//$'\n'/<L>}
        while [[ $l =~ [^[:print:]] ]]; do x=${BASH_REMATCH[0]}; printf -v c '%02X' "$(( $(printf '%d' "'$x") & 255 ))"; l=${l//"$x"/<$c>}; done
        R+=${l#|}$'\n'
    done
    R=${R%$'\n'}
}
fs() {
    local v
    for v in ${!FS_@}; do if [[ $v != FS_PIDS ]]; then unset "$v"; fi; done
    for v; do export "${v?}"; done
}
ended() {
    local p i
    for (( i = 0; i < 50; i++ )); do
        R=''
        while read -r p; do if kproc.alive "$p"; then R+="$p "; fi; done < "$FS_PIDS"
        if [[ -z $R ]]; then return 0; fi
        sleep 0.1
    done
}
left() { ls -A "$TMPDIR" | grep -v '^sh-np\.' || :; }
holds() { find "$2" -type f -exec grep -lF -- "$1" {} + 2>/dev/null; }
soon() { if (( $2 <= 15000 )); then is "$1" yes yes; else is "$1" "$2 ms" "15 s at most"; fi; }
lns() { MSYS=winsymlinks:sys CYGWIN=winsymlinks:sys command ln -s -- "$@"; }
ms() { REPLY=${EPOCHREALTIME//[!0123456789]/}; REPLY=${REPLY%???}; }

# below PID - R = what it has started, and those, but for this shell
below() {
    local p pp l=" $1 " x=''
    R=''
    while [[ $l != "$x" ]]; do
        x=$l
        while read -r p pp; do if [[ $l == *" $pp "* && $l != *" $p "* && $p != "$BASHPID" ]]; then l+="$p " R+=" $p"; fi; done \
            < <(if (( WIN )); then ps -ef | awk '{ print $2, $3 }'; else ps -A -o pid= -o ppid= 2>/dev/null || ps -o pid,ppid; fi)
    done
}
# (a loop of `sleep`s, each ended with it; its stdout is the file's, for the one line)
guard() {
    local o=$BASHPID
    (
        trap - EXIT; trap '' HUP INT; trap 'kill "$k" 2>/dev/null; exit 0' TERM
        k='' n=0 was='' now=''
        exec {out}>&1 </dev/null >/dev/null 2>&1
        while kill -0 "$o"; do
            sleep 2 {out}>&- & k=$!; wait "$k"
            IFS= read -r now < "$TMP/fs/at"
            if [[ $now == "$was" ]]; then n=$(( n + 2 )); else n=0 was=$now; fi
            if (( n >= ${TRM_LIMIT:-300} )); then printf '[FAIL] stands still for %s s in: %s\n' "$n" "$now" >&"$out"; below "$o"; kill -KILL "$o" $R; break; fi
        done
        while read -r k p; do if [[ -s $p ]]; then p=$(<"$p"); fi; "$k" "$p"; done < "$TMP/fs/srv"
    ) &
    GUARD=$!
    disown "$GUARD"
}
# t_init NAME "$0" "$@"
t_init() {
    kt_test_init "$1" "$(dirname "$2")" "${@:3}"
    TMP="$(cd "$(kt_fixture_tmpdir)" && pwd)"
    : "${TMP:?no folder of its own}"
    WIN=0
    if [[ $OSTYPE == cygwin* || $OSTYPE == msys* ]]; then WIN=1; fi
    mkdir -p "$TMP/t" "$TMP/fs"
    export TMPDIR=$TMP/t FS_PIDS=$TMP/pids KCL_SSH=$TMP/ssh
    : > "$FS_PIDS"; : > "$TMP/fs/srv"; : > "$TMP/fs/at"
    guard
    # (by this bash, and a file that can be run, whatever the checkout says)
    { printf '#!%s\n' "$BASH"; tail -n +2 "$TRM_TESTS/fakessh.sh"; } > "$KCL_SSH"; chmod +x "$KCL_SSH"
}
# t_done: the two last tests of a file: nothing is left
t_done() {
    ended; is "no process of a stand-in is left" "$R" ''
    is "no private folder is left" "$(left)" ''
    kill "$GUARD" 2>/dev/null
}
