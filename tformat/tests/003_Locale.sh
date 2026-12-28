#!/usr/bin/env bash
# The values are the same under a readonly LC_ALL and in a locale whose decimal
# point is a comma: integer arithmetic only, a literal `.` and `,`.

KTESTS_LIB_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../../../ktests" && pwd)"
source "$KTESTS_LIB_DIR/ktest.sh"

kt_test_init "Locale" "$(dirname "$0")" "$@"

UNIT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)/tformat.sh"
SNIP="source '$UNIT'
tformat.thousands -1234567; a=\$RESULT
tformat.fileSize 1536; b=\$RESULT
tformat.fileSizeFull 1234567
printf '%s|%s|%s' \"\$a\" \"\$b\" \"\$RESULT\""
WANT='-1,234,567|1.5 KB|1,234,567 bytes (1.1 MB)'

kt_test_start "a readonly LC_ALL, under set -eu"
out="$(bash -c "set -eu
readonly LC_ALL=C
$SNIP" 2>&1)"
if [[ $out == "$WANT" ]]; then kt_test_pass ok; else kt_test_fail "[$out]"; fi

kt_test_start "a locale with a decimal comma"
loc=''
for l in de_DE.UTF-8 de_DE.utf8 ru_RU.UTF-8 ru_RU.utf8 fr_FR.UTF-8; do
    v="$(LC_ALL=$l bash -c 'printf "%.1f" 1,5' 2>/dev/null)"
    if [[ $v == 1,5 ]]; then loc=$l; break; fi
done
if [[ -z $loc ]]; then
    kt_test_pass "SKIP: ENV no locale with a decimal comma here"
else
    out="$(LC_ALL=$loc bash -c "set -eu
$SNIP" 2>&1)"
    if [[ $out == "$WANT" ]]; then kt_test_pass "$loc"; else kt_test_fail "$loc [$out]"; fi
fi
