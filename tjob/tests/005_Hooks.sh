#!/usr/bin/env bash
# Hooks - the functions of a batch (tjob.add -P, -p, -q; README.md): called in the batch's
# process in their order; the tool runs only when each has returned 0 and left it a word.
# One that does not return — `exit`, whatever its status, `set -e`, `${x?}` — is the
# batch's status 125 too, never the tool's 0. No trap of the caller's runs in it. FM_TJOB_FILE=FILE:
# that copy of the unit.

KTESTS_LIB_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../../../ktests" && pwd)"
source "$KTESTS_LIB_DIR/ktest.sh"

kt_test_init "Hooks" "$(dirname "$0")" "$@"

KBOOL="$(cd "$(dirname "${BASH_SOURCE[0]}")/../../.." && pwd)/kbool.sh"
UNIT=${FM_TJOB_FILE:-"$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)/tjob.sh"}
source "$KBOOL"
source "$UNIT"
TMP="$(cd "$(kt_fixture_tmpdir)" && pwd)"
: "${TMP:?no folder of its own}"
mkdir -- "$TMP/d"
tjob.hold "$TMP/d"; D=$RESULT

# one OPT FUNC - a job of one batch with the function FUNC, whose tool leaves $TMP/ran: ST its
# status, RAN 1 when the tool ran, FL the job's failed ones, MSG its lines. Once more, up to 3 times, when
# bash has lost the status of so short a process (254: README.md, "A lost status")
one() { local i; for i in 1 2 3; do one_ "$@"; if [[ $ST != 254 ]]; then return; fi; done; }
# again FN - FN, which sets `out`, the same way
again() { local i; for i in 1 2 3; do "$1"; if [[ " $out " != *' 254 '* ]]; then return; fi; done; }
# lost - the statuses of the job here hold a 254
lost() { [[ " ${TJOB_STATUS[*]} " == *' 254 '* ]]; }
one_() {
    rm -f -- "$TMP/ran"
    tjob.new
    tjob.add "$1" "$2" -c "$TMP/d" "$D" -- sh -c ': > "$1"' sh "$TMP/ran" || { ST="add $?"; tjob.end; return; }
    tjob.run; FL=$RESULT
    ST=${TJOB_STATUS[0]} MSG=${TJOB_LINES[*]-} RAN=0
    if [[ -e $TMP/ran ]]; then RAN=1; fi
    tjob.end
}

ok0() { return 0; }
ret1() { return 1; }
exit0() { exit 0; }
exit3() { exit 3; }
sete() { set -e; false; return 0; }
unbound() { : "${no_such_variable?}"; }
nounset() { set -u; : "$no_such_variable"; }
subexit() { ( exit 0 ); return 0; }
emptied() { local -n a=$2; a=(); }
says() { echo "it says so"; exit 0; }
for o in -P -p -q; do
    kt_test_start "$o: the tool runs after a function that returns 0"
    one "$o" ok0; a="$ST $RAN $FL"
    one "$o" subexit; b="$ST $RAN $FL"
    if [[ $a == '0 1 0' && $b == '0 1 0' ]]; then kt_test_pass ok; else kt_test_fail "[$a] [$b] $MSG"; fi
    for h in ret1 exit0 exit3 sete unbound nounset emptied; do
        kt_test_start "$o: $h: status 125, a failure of the job, the tool not run"
        one "$o" "$h"
        if [[ "$ST $RAN $FL" == '125 0 1' ]]; then kt_test_pass ok; else kt_test_fail "status $ST ran $RAN failed $FL [$MSG]"; fi
    done
    kt_test_start "$o: what a function says before it ends the process is among the batch's lines"
    one "$o" says
    if [[ $ST == 125 && $RAN == 0 && $MSG == 'it says so' ]]; then kt_test_pass ok; else kt_test_fail "status $ST ran $RAN [$MSG]"; fi
done

kt_test_start "no word left: nothing is run in the tool's place either (env alone would say 0, stdbuf alone 125 by itself)"
SB=$__TJ_SB
__TJ_SB=0
for i in 1 2 3; do
    tjob.new
    tjob.add -P emptied -- true; tjob.add -p emptied -- true; tjob.add -q emptied -c "$TMP/d" "$D" -- true
    tjob.run; tjob.end
    lost || break
done
__TJ_SB=$SB
if [[ "${TJOB_STATUS[*]}" == '125 125 125' && ${#TJOB_LINES[@]} == 0 ]]; then kt_test_pass ok; else kt_test_fail "[${TJOB_STATUS[*]}] ${#TJOB_LINES[@]} lines"; fi

kt_test_start "the trap ends with the function: an output file that cannot be opened is status 126, not its 125"
: > "$TMP/ro"; chmod 444 "$TMP/ro"
if [[ -w $TMP/ro ]]; then kt_test_pass "SKIP: ENV a read-only file stays writable here (root)"
else
    for i in 1 2 3; do tjob.new; tjob.add -P ok0 -p ok0 -o "$TMP/ro" -- true; tjob.run; tjob.end; lost || break; done
    if [[ ${TJOB_STATUS[0]} == 126 ]]; then kt_test_pass ok; else kt_test_fail "status ${TJOB_STATUS[0]}"; fi
fi
chmod 644 "$TMP/ro"

kt_test_start "the tool's own status stays its own: nothing of the runner's trap is left for it"
for i in 1 2 3; do
    tjob.new
    tjob.add -P ok0 -p ok0 -c "$TMP/d" "$D" -q ok0 -- sh -c 'exit 7'
    tjob.add -P ok0 -- sh -c 'exit 0'
    tjob.add -P ok0 -- no-such-tool-here
    tjob.run; tjob.end
    lost || break
done
if [[ "${TJOB_STATUS[*]}" == '7 0 127' ]]; then kt_test_pass ok; else kt_test_fail "[${TJOB_STATUS[*]}]"; fi

kt_test_start "the order: -P, -p, -q, the tool; the arguments; an operand taken out; the folder entered for -q"
hP() { printf 'P %s %s %s\n' "$1" "$#" "${PWD##*/}"; }
hp() { local -n a=$2; printf 'p %s\n' "${#a[@]}"; a=("${a[@]:0:3}"); }
hq() { local -n a=$2; printf 'q %s %s\n' "${a[2]}" "${PWD##*/}"; if [[ $3 == "$D" ]]; then echo same fd; fi; }
cd -- "$TMP" || exit
tjob.new; tjob.add -P hP -p hp -q hq -c "$TMP/d" "$D" -- printf 'T %s\n' ONE TWO; tjob.run; tjob.end
printf -v x '%s|' "${TJOB_LINES[@]}"
if [[ $x == "P 0 2 ${TMP##*/}|p 4|q ONE d|same fd|T ONE|" ]]; then kt_test_pass ok; else kt_test_fail "[$x]"; fi

kt_test_start "the caller's EXIT trap does not run in a batch's process, and is there for the caller as before"
run1() {
: > "$TMP/traps"
out=$(bash -c "
source '$KBOOL'
source '$UNIT'
h() { return 0; }
x() { exit 0; }
trap 'printf \"exit %s\n\" \"\$BASHPID\" >> \"$TMP/traps\"' EXIT
printf '%s\n' \"\$BASHPID\" > '$TMP/pid'
tjob.new; tjob.add -P h -p h -- true; tjob.add -P x -- true; tjob.add -- true; tjob.run
echo \"\${TJOB_STATUS[*]}\"; tjob.end" 2>&1 </dev/null)
}
again run1
if [[ $out == '0 125 0' && $(<"$TMP/traps") == "exit $(<"$TMP/pid")" ]]; then kt_test_pass ok; else kt_test_fail "[$out] [$(<"$TMP/traps")] pid $(<"$TMP/pid")"; fi

kt_test_start "the caller's ERR, DEBUG and RETURN traps do not run for what a function does (set -E, set -T)"
run2() {
out=$(bash -c "
source '$KBOOL'
source '$UNIT'
h() { false; ( exit 3 ); return 0; }
mine() { if [[ \$BASHPID != \$ME && \${FUNCNAME[*]} == *' h '* ]]; then echo \"\$1\" >> '$TMP/traps2'; fi; }
ME=\$BASHPID
: > '$TMP/traps2'
tjob.hold '$TMP/d'; D=\$RESULT
set -ET
trap 'mine E' ERR; trap 'mine D' DEBUG; trap 'mine R' RETURN
tjob.new; tjob.add -P h -p h -q h -c '$TMP/d' \"\$D\" -- true; tjob.run
trap - ERR DEBUG RETURN
echo \"\${TJOB_STATUS[*]}\"; tjob.end" 2>&1 </dev/null)
}
again run2
if [[ $out == 0 && ! -s $TMP/traps2 ]]; then kt_test_pass ok; else kt_test_fail "[$out] [$(sort "$TMP/traps2" | uniq -c)]"; fi

kt_test_start "under the caller's set -eu a function that returns 0 is one, one with a failing command in it is not"
run3() {
out=$(bash -c "
source '$KBOOL'
source '$UNIT'
set -eu
h() { return 0; }
x() { false; return 0; }
tjob.new; tjob.add -P h -p h -- true; tjob.add -P x -- true; tjob.add -p x -- true; tjob.run
echo \"\${TJOB_STATUS[*]}\"; tjob.end" 2>&1 </dev/null)
}
again run3
if [[ $out == '0 125 125' ]]; then kt_test_pass ok; else kt_test_fail "[$out]"; fi
exec {D}<&-
