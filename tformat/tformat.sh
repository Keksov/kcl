#!/usr/bin/env bash
[[ ${__KK_UNITS[@]@a} == A* ]] || source "${BASH_SOURCE%tformat.sh}../../kbool.sh" || return
kk.unit tformat || return $__kk_unit_rc

# Locale self-heal (decision D6, kcl/README.md 1.6), as every kcl unit has it:
# kk.localeDefault exports LC_CTYPE=C.UTF-8 when none of LC_ALL, LC_CTYPE, LANG
# is set. The values made here are ASCII in any locale.
tformat._settings() {
    kk.localeDefault
    return 0
}
kk.settings tformat._settings LC_CTYPE || return

# A unit (kklass/USES_PLAN.md §7.4): the two header lines at the top load
# kbool.sh when needed and make a repeated `source` a no-op, also under
# `set -eu`. Dependencies come through kk.uses.
kk.uses kklass_pascal || return

# ---------------------------------------------------------------------------
# TFormat: numbers for people, a static utility namespace.
#
#     tformat.thousands 1234567       # RESULT=1,234,567
#     tformat.fileSize 1234567        # RESULT=1.1 MB
#     tformat.fileSizeFull 1234567    # RESULT=1,234,567 bytes (1.1 MB)
#
# The return contract of the kcl static units (kcl/README.md 1.1): a DIRECT
# call prints nothing and leaves the value in RESULT, inside `$( )` it is
# printed once (`static proc` + tformat._ret, see the note in tpath.sh). A
# malformed call (not one argument, not a number, too large) is rc 2 and
# RESULT='', nothing printed. No fork, no external tool. The digits are ASCII
# and the decimal point is `.` in every locale. The `__tf_*` names are reserved
# for this unit.
# ---------------------------------------------------------------------------
class tformat
    public
        static proc thousands
        static proc fileSize
        static proc fileSizeFull
end

# $1 = value, $2 = exit status (default 0).
tformat._ret() {
    RESULT="$1"
    if (( BASH_SUBSHELL > 0 )); then
        printf '%s' "$1"
    fi
    return "${2:-0}"
}

# -> __tf_r = the digits $1 without leading zeros (`000` -> `0`); rc 1 when $1
# is empty or holds anything but ASCII digits.
tformat._digits() {
    if [[ -z $1 || $1 == *[!0123456789]* ]]; then return 1; fi
    __tf_r=${1#"${1%%[!0]*}"}
    __tf_r=${__tf_r:-0}
}

# -> __tf_r = the digits $1 with a comma before each group of three.
tformat._commas() {
    local __tf_u=$1 __tf_a=''
    while (( ${#__tf_u} > 3 )); do
        __tf_a=,${__tf_u: -3}$__tf_a
        __tf_u=${__tf_u:0:${#__tf_u}-3}
    done
    __tf_r=$__tf_u$__tf_a
}

# -> __tf_r = $1 as digits bash's arithmetic holds (0 … 9223372036854775807);
# rc 1 for anything else.
tformat._bytes() {
    tformat._digits "$1" || return 1
    if (( ${#__tf_r} > 19 )); then return 1; fi
    # (19 digits: compared in two parts, neither of which can wrap)
    if (( ${#__tf_r} == 19 )); then
        if (( 10#${__tf_r:0:18} > 922337203685477580 )); then return 1; fi
        if (( 10#${__tf_r:0:18} == 922337203685477580 && 10#${__tf_r:18} > 7 )); then return 1; fi
    fi
    return 0
}

# -> __tf_r = the short form of $1 bytes (checked by tformat._bytes): 1024 a
# step, one decimal, cut and not rounded.
tformat._short() {
    local __tf_v=$1 __tf_b=1 __tf_i=0
    local -a __tf_n=(bytes KB MB GB TB PB EB)
    while (( __tf_v / __tf_b >= 1024 )); do
        __tf_b=$(( __tf_b * 1024 )) __tf_i=$(( __tf_i + 1 ))
    done
    if (( ! __tf_i )); then
        __tf_r="$__tf_v bytes"
        if [ "$__tf_v" = 1 ]; then __tf_r='1 byte'; fi
        return 0
    fi
    __tf_r="$(( __tf_v / __tf_b )).$(( __tf_v % __tf_b / (__tf_b / 1024) * 10 / 1024 )) ${__tf_n[__tf_i]}"
}

# N -> `1,234,567`; N is an optional `-` and ASCII digits, of any length.
tformat.thousands() {
    local __tf_r __tf_s=''
    if (( $# != 1 )); then tformat._ret "" 2; return; fi
    if [[ $1 == -* ]]; then __tf_s=-; fi
    if ! tformat._digits "${1#-}"; then tformat._ret "" 2; return; fi
    if [[ $__tf_r == 0 ]]; then __tf_s=''; fi
    tformat._commas "$__tf_r"
    tformat._ret "$__tf_s$__tf_r"
}

# BYTES -> `1 byte`, `12 bytes`, `1.2 KB` … `EB`
tformat.fileSize() {
    local __tf_r
    if (( $# != 1 )) || ! tformat._bytes "$1"; then tformat._ret "" 2; return; fi
    tformat._short "$__tf_r"
    tformat._ret "$__tf_r"
}

# BYTES -> `1,234,567 bytes (1.1 MB)`; under 1024 as fileSize
tformat.fileSizeFull() {
    local __tf_r __tf_v __tf_s
    if (( $# != 1 )) || ! tformat._bytes "$1"; then tformat._ret "" 2; return; fi
    __tf_v=$__tf_r
    tformat._short "$__tf_v"
    if (( __tf_v >= 1024 )); then
        __tf_s=$__tf_r
        tformat._commas "$__tf_v"
        __tf_r="$__tf_r bytes ($__tf_s)"
    fi
    tformat._ret "$__tf_r"
}

# Finalize: extract the bodies above into the `tformat` class and generate the
# thin static dispatchers.
build tformat
