#!/usr/bin/env bash
# The values: thousands commas on the digits as text, sizes 1024 a step with
# one decimal cut and not rounded (kfm's forms, FM-D21).

KTESTS_LIB_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../../../ktests" && pwd)"
source "$KTESTS_LIB_DIR/ktest.sh"

kt_test_init "Values" "$(dirname "$0")" "$@"

source "$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)/tformat.sh"

# table MEMBER TITLE INPUT=EXPECTED...
table() {
    local m=$1 p bad=''
    kt_test_start "$2"
    shift 2
    for p; do
        RESULT=__unset__
        if "tformat.$m" "${p%%=*}" && [[ $RESULT == "${p#*=}" ]]; then continue; fi
        bad+=" [$p]:[$RESULT]"
    done
    if [[ -z $bad ]]; then kt_test_pass ok; else kt_test_fail "$bad"; fi
}

table thousands "thousands: a comma before each group of three" \
    0=0 1=1 12=12 999=999 1000=1,000 1234=1,234 999999=999,999 1000000=1,000,000 1234567=1,234,567 \
    9223372036854775807=9,223,372,036,854,775,807
table thousands "thousands: a negative number, leading zeros, any length" \
    -1=-1 -999=-999 -1000=-1,000 -1234=-1,234 007=7 000=0 -0=0 -007=-7 010=10 0001234=1,234 \
    123456789012345678901234567890=123,456,789,012,345,678,901,234,567,890
table fileSize "fileSize: bytes under 1024, 'byte' for 1" \
    '0=0 bytes' '1=1 byte' '001=1 byte' '2=2 bytes' '12=12 bytes' '1023=1023 bytes' '01023=1023 bytes' '010=10 bytes'
table fileSize "fileSize: each unit's borders (1024^k - 1, 1024^k), cut and not rounded" \
    '1024=1.0 KB' '1025=1.0 KB' '1126=1.0 KB' '1127=1.1 KB' '1535=1.4 KB' '1536=1.5 KB' '1048575=1023.9 KB' '1048576=1.0 MB' \
    '1073741823=1023.9 MB' '1073741824=1.0 GB' '1099511627775=1023.9 GB' '1099511627776=1.0 TB' \
    '1125899906842623=1023.9 TB' '1125899906842624=1.0 PB' '1152921504606846975=1023.9 PB' \
    '1152921504606846976=1.0 EB' '9223372036854775807=7.9 EB'
table fileSizeFull "fileSizeFull: under 1024 as fileSize, from 1 KB on the bytes with commas and the short form" \
    '0=0 bytes' '1=1 byte' '1023=1023 bytes' '1024=1,024 bytes (1.0 KB)' '1234567=1,234,567 bytes (1.1 MB)' \
    '0001234567=1,234,567 bytes (1.1 MB)' '1099511627775=1,099,511,627,775 bytes (1023.9 GB)' \
    '9223372036854775807=9,223,372,036,854,775,807 bytes (7.9 EB)'
