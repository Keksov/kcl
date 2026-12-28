#!/usr/bin/env bash
# Contract - the kcl-wide contract for this unit (kcl/README.md section 1):
# it loads, and re-loads, under `set -eu`; a direct call is silent and answers
# through RESULT; inside `$( )` the value is printed once; a malformed call is
# rc 2 and RESULT='', nothing printed.

KTESTS_LIB_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../../../ktests" && pwd)"
source "$KTESTS_LIB_DIR/ktest.sh"

kt_test_init "Contract" "$(dirname "$0")" "$@"

UNIT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)/tformat.sh"
source "$UNIT"
TMP="$(cd "$(kt_fixture_tmpdir)" && pwd)"

kt_test_start "the unit source parses"
if err="$(bash -n "$UNIT" 2>&1)"; then kt_test_pass ok; else kt_test_fail "$err"; fi

expect_clean() {   # TITLE SNIPPET
    local out rc err errf="$TMP/setu.err"
    kt_test_start "$1"
    out="$(bash -c "set -eu
source '$UNIT'
$2
printf OK" 2>"$errf")"; rc=$?
    err="$(<"$errf")"
    if [[ $rc -eq 0 && $out == OK && -z $err ]]; then kt_test_pass ok; else kt_test_fail "rc=$rc out='$out' stderr='$err'"; fi
}
expect_clean "the unit loads under set -eu" ":"
expect_clean "loading it twice is a no-op" "source '$UNIT'"
expect_clean "every member under set -eu" '
tformat.thousands 1234567 >/dev/null
tformat.thousands -0007 >/dev/null
tformat.fileSize 0 >/dev/null
tformat.fileSize 9223372036854775807 >/dev/null
tformat.fileSizeFull 1023 >/dev/null
tformat.fileSizeFull 1024 >/dev/null'
expect_clean "a failing call returns to the caller under set -e" '
tformat.thousands x >/dev/null || [ "$?" = 2 ]'

OUT="$TMP/out"
kt_test_start "a direct call is silent and answers through RESULT"
bad=''
for c in 'thousands 1234 1,234' 'fileSize 2048 2.0_KB' 'fileSizeFull 2048 2,048_bytes_(2.0_KB)'; do
    read -r m a w <<<"$c"
    RESULT=__unset__
    "tformat.$m" "$a" > "$OUT" 2>&1
    [[ ! -s $OUT && $RESULT == "${w//_/ }" ]] || bad+=" $m:[$(<"$OUT")][$RESULT]"
done
if [[ -z $bad ]]; then kt_test_pass ok; else kt_test_fail "$bad"; fi

kt_test_start "\$( ) prints the value exactly once"
a="$(tformat.thousands 1234567; printf .)" b="$(tformat.fileSize 2048; printf .)" c="$(tformat.fileSizeFull 2048; printf .)"
if [[ $a == '1,234,567.' && $b == '2.0 KB.' && $c == '2,048 bytes (2.0 KB).' ]]; then kt_test_pass ok; else kt_test_fail "[$a] [$b] [$c]"; fi

kt_test_start "a malformed call: rc 2, RESULT='', nothing printed, in the shell and in a subshell"
bad=''
: > "$TMP/marker"
chk() {   # MEMBER ARG...
    local rc=0 o
    RESULT=__unset__
    "tformat.$1" "${@:2}" > "$OUT" 2>&1 || rc=$?
    [[ $rc == 2 && -z $RESULT && ! -s $OUT ]] || bad+=" [$*]:rc$rc[$RESULT][$(<"$OUT")]"
    rc=0
    o="$("tformat.$1" "${@:2}" 2>&1)" || rc=$?
    [[ $rc == 2 && -z $o ]] || bad+=" \$([$*]):rc$rc[$o]"
}
for m in thousands fileSize fileSizeFull; do
    chk "$m"
    chk "$m" ''
    chk "$m" 1 2
    for v in x 1x ' 1' '1 ' 1.5 1,000 +1 -- - 0x10 '1e3' '١' 'a[$(touch '"$TMP"'/pwn)]' $'1\n2'; do chk "$m" "$v"; done
done
chk fileSize -1
chk fileSize -0
chk fileSizeFull -1024
chk fileSize 9223372036854775808
chk fileSize 9223372036854775810
chk fileSize 9999999999999999999
chk fileSize 10000000000000000000
chk fileSizeFull 9223372036854775808
chk fileSizeFull 18446744073709551616
if [[ -z $bad && ! -e $TMP/pwn ]]; then kt_test_pass ok; else kt_test_fail "${bad:-an argument was evaluated}"; fi

kt_test_start "a bare environment gets a UTF-8 LC_CTYPE at load"
out="$(env -u LC_ALL -u LC_CTYPE -u LANG bash -c "source '$UNIT'; printf %s \"\${LC_CTYPE:-}\"" 2>&1)"
if [[ $out == C.UTF-8 ]]; then kt_test_pass ok; else kt_test_fail "[$out]"; fi
