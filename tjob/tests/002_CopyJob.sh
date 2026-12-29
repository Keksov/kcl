#!/usr/bin/env bash
# CopyJob - tjob alone, no fv.* unit loaded: a tree copied through a staging folder, the
# failures told, a cancel. The runner's own large test is kfm's
# (kcl/fv.fm/fileops/tests/021_Jobs.sh). FM_TJOB_FILE=FILE: that copy of the unit.

KTESTS_LIB_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../../../ktests" && pwd)"
source "$KTESTS_LIB_DIR/ktest.sh"

kt_test_init "CopyJob" "$(dirname "$0")" "$@"

if [[ -n ${FM_TJOB_FILE-} ]]; then source "$(cd "$(dirname "${BASH_SOURCE[0]}")/../../.." && pwd)/kbool.sh"; fi
source "${FM_TJOB_FILE:-"$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)/tjob.sh"}"
TMP="$(cd "$(kt_fixture_tmpdir)" && pwd)"
mkdir -p -- "$TMP/src/tree/deep/er" "$TMP/src/tree/empty" "$TMP/dst"
printf 'one\n' > "$TMP/src/tree/a file"
printf 'two\n' > "$TMP/src/tree/deep/b"
: > "$TMP/src/tree/deep/er/none"

# left DIR — the staging folders in DIR
left() { local f; for f in "$1"/.kcl-job-*; do if [[ -e $f || -L $f ]]; then printf '%s ' "$f"; fi; done; }

kt_test_start "new, stage, add, run, end: the tree copied into the staging folder, then placed; the staging folder gone, no job open"
S='' r1='' r2='' r3='' st='' in='' q=''
tjob.new; r1=$?
tjob.stage "$TMP/dst"; r1+=$? S=$RESULT
if [[ $S == "$TMP/dst/.kcl-job-"* && -d $S ]]; then
    tjob.add -- cp -R -- "$TMP/src/tree" "$S/"; r1+=$?
    tjob.run; r2=$? q=$RESULT st="${TJOB_STATUS[*]}"
    diff -r -- "$TMP/src/tree" "$S/tree" > "$TMP/diff" 2>&1 && in=same
    # (a second run of the same job)
    tjob.add -- mv -- "$S/tree" "$TMP/dst/"; r2+=$?
    tjob.run; r2+=$? q+=$RESULT st+="|${TJOB_STATUS[*]}"
fi
tjob.end; r3=$?
if [[ $r1 == 000 && $r2 == 000 && $r3 == 0 && $q == 00 && $st == '0|0 0' && $in == same && ! -e $S && -z $(left "$TMP/dst") ]] \
    && diff -r -- "$TMP/src/tree" "$TMP/dst/tree" > "$TMP/diff" 2>&1 && ! tjob.isOpen; then kt_test_pass ok
else kt_test_fail "rc $r1 $r2 $r3 RESULT $q status [$st] staged [$in] S [$S] left [$(left "$TMP/dst")] diff [$(<"$TMP/diff")]"; fi

kt_test_start "a tool that fails: its status and its message kept, the next one runs, RESULT the failed ones; -s: the job stops there"
tjob.new
tjob.add -- ls -- "$TMP/no such"
tjob.add -- mkdir -- "$TMP/after"
tjob.run; r1=$? q=$RESULT st="${TJOB_STATUS[*]}" n=${#TJOB_LINES[@]} b=${TJOB_LINES_BATCH[*]}
tjob.end
tjob.new -s
tjob.add -- ls -- "$TMP/no such"
tjob.add -- mkdir -- "$TMP/never"
tjob.run; r2=$?
tjob.end; r3=$?
if [[ $r1 == 0 && $q == 1 && $st == [1-9]*' 0' && $n == 1 && $b == 0 && -d $TMP/after && $r2 == 2 && ! -e $TMP/never && $r3 == 0 ]]; then kt_test_pass "status $st"
else kt_test_fail "rc $r1 $r2 $r3 RESULT $q status [$st] lines $n batches [$b]"; fi

# (the tool is `sleep`, cancelled by the function that drives the polls; 60 s would be seen)
kt_test_start "a cancel: the tool killed, the staging folder gone at once, rc 1; the target folder as it was"
drive() { tjob.poll 0; tjob.cancel; }
t0=$SECONDS
tjob.new
tjob.onWait drive; r1=$?
tjob.stage "$TMP/dst"; r1+=$? S=$RESULT
tjob.add -- sleep 60
tjob.run; r2=$?
gone=0; if [[ ! -e $S ]]; then gone=1; fi
tjob.isCancelled; r1+=$?
tjob.end; r3=$?
if [[ $r1 == 000 && $r2 == 1 && $r3 == 0 && $gone == 1 && -n $S && -z $(left "$TMP/dst") && -d $TMP/dst/tree ]] && (( SECONDS - t0 < 40 )); then kt_test_pass ok
else kt_test_fail "rc $r1 $r2 $r3 gone $gone S [$S] left [$(left "$TMP/dst")] $(( SECONDS - t0 )) s"; fi

kt_test_start "no fv.* unit was loaded for any of it"
bad=''
for u in "${!__KK_UNITS[@]}"; do if [[ $u == fv.* ]]; then bad+=" $u"; fi; done
if [[ -z $bad ]]; then kt_test_pass ok; else kt_test_fail "$bad"; fi
