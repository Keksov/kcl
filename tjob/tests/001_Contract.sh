#!/usr/bin/env bash
# Contract - what this unit keeps of the kcl-wide contract (kcl/README.md section 1):
# it loads, and re-loads, under `set -eu`, without any fv.* unit and without a word;
# a job runs under `set -eu` and under a readonly LC_ALL; a second load changes
# nothing of a job that is open; a call prints nothing and keeps REPLY (its answers,
# one by one: 003_Calls.sh). FM_TJOB_FILE=FILE (the mutant harness): that copy
# is loaded in place of tjob.sh, whole, by every test here, but where a unit is asked
# for by its name.

KTESTS_LIB_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../../../ktests" && pwd)"
source "$KTESTS_LIB_DIR/ktest.sh"

kt_test_init "Contract" "$(dirname "$0")" "$@"

REAL="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)/tjob.sh"
UNIT=${FM_TJOB_FILE:-$REAL}
KBOOL="$(cd "$(dirname "${BASH_SOURCE[0]}")/../../.." && pwd)/kbool.sh"
# (a copy is not two folders below kbool.sh: that one first)
PRE=''
if [[ -n ${FM_TJOB_FILE-} ]]; then PRE="source '$KBOOL'"; source "$KBOOL"; fi
source "$UNIT"
TMP="$(cd "$(kt_fixture_tmpdir)" && pwd)"
: "${TMP:?no folder of its own}"

kt_test_start "the unit source parses"
if err="$(bash -n "$UNIT" 2>&1)"; then kt_test_pass ok; else kt_test_fail "$err"; fi

expect_clean() {   # TITLE SNIPPET [BEFORE]
    local out rc err errf="$TMP/setu.err"
    kt_test_start "$1"
    out="$(bash -c "set -eu
${3-}
$PRE
source '$UNIT'
$2
printf OK" 2>"$errf" </dev/null)"; rc=$?
    err="$(<"$errf")"
    if [[ $rc -eq 0 && $out == OK && -z $err ]]; then kt_test_pass ok; else kt_test_fail "rc=$rc out='$out' stderr='$err'"; fi
}
mkdir -- "$TMP/t"
JOB="
tjob.new
tjob.stage '$TMP/t'
s=\$RESULT
tjob.add -- mkdir -- \"\$s/x\"
tjob.run
[[ \$RESULT == 0 && \${TJOB_STATUS[0]} == 0 && -d \$s/x ]]
tjob.end
[[ ! -e \$s ]]"
expect_clean "the unit loads under set -eu" ":"
expect_clean "loading it twice is a no-op" "source '$UNIT'"
UNIT=$REAL expect_clean "kk.uses tjob by name" "kk.uses tjob; declare -F tjob.new >/dev/null" "source '$KBOOL'"
expect_clean "a job under set -eu" "$JOB"
expect_clean "a second load while a job is open changes nothing of it" "
tjob.new
tjob.add -- true
source '$UNIT'
tjob.isOpen
tjob.count
[[ \$RESULT == 1 ]]
tjob.run
tjob.end"
expect_clean "a job under a readonly LC_ALL" "$JOB" "readonly LC_ALL=C"
expect_clean "a failing call returns to the caller under set -e" '
tjob.run || [ "$?" = 3 ]
tjob.add -- true || [ "$?" = 2 ]
tjob.get nothing || [ "$?" = 2 ]
if tjob.isOpen; then exit 9; fi'

kt_test_start "loaded alone it loads no fv.* unit, and nothing named fv.* or FV_* is there"
out="$(bash -c "
source '$KBOOL'
source '$UNIT' || exit
for u in \"\${!__KK_UNITS[@]}\"; do [[ \$u != fv.* ]] || printf ' %s' \"\$u\"; done
compgen -A function fv.
compgen -v __FV_
compgen -v FV_
declare -F tjob.run >/dev/null && printf OK" 2>&1 </dev/null)"
if [[ $out == OK ]]; then kt_test_pass ok; else kt_test_fail "[$out]"; fi

kt_test_start "loading and a job leave only the unit's own names behind (tjob.*, __TJ_*, TJOB_*), none of its locals"
out="$(bash -c "
source '$KBOOL'
kk.uses tpath kproc
compgen -v | LC_ALL=C sort > '$TMP/v0'
compgen -A function | LC_ALL=C sort > '$TMP/f0'
source '$UNIT'
$JOB
compgen -v | LC_ALL=C sort > '$TMP/v1'
compgen -A function | LC_ALL=C sort > '$TMP/f1'" 2>&1 </dev/null)"
newv="$(LC_ALL=C comm -13 "$TMP/v0" "$TMP/v1" | grep -vE '^(__TJ_[A-Z]+|TJOB_[A-Z_]+|BASH_REMATCH|RESULT|KK_UNIT_DIR|LC_CTYPE|s|__kk_ft|__kk_[a-z_]+|__KK_SITE_[A-Z0-9]+)$' | tr '\n' ' ')"
newf="$(LC_ALL=C comm -13 "$TMP/f0" "$TMP/f1" | grep -vE '^tjob\.' | tr '\n' ' ')"
if [[ -z $out && -s $TMP/f1 && -z $newv && -z $newf ]]; then kt_test_pass ok; else kt_test_fail "[$out] variables [$newv] functions [$newf]"; fi

# (the calls who runs a job may use; README.md "Calls")
kt_test_start "the public calls are there; every other function of the unit is private (tjob._…)"
pub=" new stage run end poll cancel add split batches scan work keep onWait sink live isStage hold heldAt heldRef heldPath isOpen isReady isRunning isCancelled get count state silent guard progress progressBase workAdd moved onRemove folder tool findPrints held heldTells heldNum isHere toolOf "
bad=''
for f in $pub; do declare -F "tjob.$f" >/dev/null || bad+=" no:$f"; done
while IFS= read -r f; do
    f=${f#tjob.}
    [[ $f == _* || $pub == *" $f "* ]] || bad+=" more:$f"
done < <(compgen -A function tjob.)
if [[ -z $bad ]]; then kt_test_pass ok; else kt_test_fail "$bad"; fi

kt_test_start "a direct call prints nothing and keeps REPLY"
OUT="$TMP/out"
REPLY=mine bad=''
{ tjob.new; tjob.isOpen; tjob.isReady; tjob.add -w 2 -- true; tjob.count; tjob.get state; tjob.silent; tjob.run; tjob.end; } > "$OUT" 2>&1 || bad=" rc $?"
declare -A ST=()
tjob.state ST >> "$OUT" 2>&1 || bad+=" state rc $?"
if [[ -z $bad && ! -s $OUT && $REPLY == mine && ${ST[kind]-} == tool ]]; then kt_test_pass ok; else kt_test_fail "$bad [$(<"$OUT")] REPLY [$REPLY] kind [${ST[kind]-}]"; fi

kt_test_start "a bare environment gets a UTF-8 LC_CTYPE at load"
out="$(env -u LC_ALL -u LC_CTYPE -u LANG bash -c "$PRE
source '$UNIT'; printf %s \"\${LC_CTYPE:-}\"" 2>&1 </dev/null)"
if [[ $out == C.UTF-8 ]]; then kt_test_pass ok; else kt_test_fail "[$out]"; fi
