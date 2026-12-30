#!/usr/bin/env bash
# tar_testlib.sh - what the tarchive test files share. Not a test file (the ktests runner picks
# up NNN_*.sh only). TARCHIVE_FILE=FILE: that copy of the unit instead (for mutants).
#
#   is WHAT GOT WANT      a test: GOT is WANT
#   skip WHAT WHY         a test that cannot run here
#   call MEMBER ARG...    R = "rc RESULT", with RESULT and REPLY set before; nothing may be printed
#   rows PREFIX FIELD...  R = the arrays PREFIX_FIELD, a line per entry, `|` between the fields;
#                         TAB LF CR BS BEL as <T> <L> <C> <B> <G>
#   th NAME TYPE [LINK [DATA [MODE [MTIME]]]]
#                         a tar entry to stdout, by printf: any name on every system. TYPE as in
#                         the header: 0 file, 1 hard link, 2 link, 3 device (1,3), 5 folder, 6 FIFO
#   tend                  the two zero blocks at a tar's end

source "$(cd "$(dirname "${BASH_SOURCE[0]}")/../../../ktests" && pwd)/ktest.sh"
UNIT=${TARCHIVE_FILE:-"$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)/tarchive.sh"}
source "$UNIT" || exit 1

is() {
    kt_test_start "$1"
    if [ "$2" = "$3" ]; then kt_test_pass ok; else kt_test_fail "[$2] want [$3]"; fi
}
skip() { kt_test_start "$1"; kt_test_pass "SKIP: $2"; }

call() {
    local rc=0
    RESULT=old REPLY=old
    "tarchive.$1" "${@:2}" > "$TMP/said" 2>&1 || rc=$?
    R="$rc $RESULT"
    if [[ -s $TMP/said ]]; then R+=" SAID $(<"$TMP/said")"; fi
}

rows() {
    local p=$1 f l i
    shift
    local -n n=${p}_name
    R=''
    for i in "${!n[@]}"; do
        l=''
        for f; do local -n a=${p}_$f; l+="|${a[i]-UNSET}"; done
        l=${l//$'\t'/<T>} l=${l//$'\n'/<L>} l=${l//$'\r'/<C>} l=${l//$'\b'/<B>} l=${l//$'\a'/<G>}
        R+=${l#|}$'\n'
    done
    R=${R%$'\n'}
}

# zeros N
Z='\0\0\0\0\0\0\0\0' Z=$Z$Z$Z$Z Z=$Z$Z$Z$Z Z=$Z$Z$Z$Z Z=$Z$Z
zeros() { printf "${Z:0:$1 * 2}"; }
th() {
    local LC_ALL=C name=$1 type=$2 link=${3-} data=${4-} mode=${5:-644} time=${6:-1000000000} h sum=256 i c
    local -a f
    printf -v mode '%07o' "0$mode"; printf -v c '%011o' "${#data}"; printf -v time '%011o' "$time"
    f=("$name" "$mode" 0000000 0000000 "$c" "$time" "$type" "$link" ustar 00 0000001 0000003)
    # (the sum of all bytes, the sum field itself as 8 blanks)
    printf -v h '%s' "${f[@]}"
    for (( i = 0; i < ${#h}; i++ )); do
        printf -v c '%d' "'${h:i:1}"
        sum=$(( sum + (c & 255) ))
    done
    field 100 "${f[0]}"; field 8 "${f[1]}"; field 8 "${f[2]}"; field 8 "${f[3]}"; field 12 "${f[4]}"; field 12 "${f[5]}"
    printf '%06o\0 ' "$sum"
    printf '%s' "$type"; field 100 "$link"; field 6 ustar; printf 00; zeros 64; field 8 "${f[10]}"; field 8 "${f[11]}"; zeros 167
    if [[ -n $data ]]; then printf '%s' "$data"; if (( ${#data} % 512 )); then zeros $(( 512 - ${#data} % 512 )); fi; fi
}
# field WIDTH TEXT
field() { printf '%s' "$2"; if (( $1 > ${#2} )); then zeros $(( $1 - ${#2} )); fi; }
tend() { zeros 1024; }

t_init() {
    kt_test_init "$1" "$(dirname "$2")" "${@:3}"
    TMP="$(cd "$(kt_fixture_tmpdir)" && pwd)"
    WIN=0
    if [[ $OSTYPE == cygwin* || $OSTYPE == msys* ]]; then WIN=1; fi
    TAR=''
    if ktool.gnu tar; then TAR=$RESULT; fi
}
# gnutar WHAT - rc 1, the skip said: no GNU tar here
gnutar() {
    if [[ -n $TAR ]]; then return 0; fi
    ktool.lastError
    skip "$1" "$RESULT"
    return 1
}
