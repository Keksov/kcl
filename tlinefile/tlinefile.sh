#!/usr/bin/env bash
[[ ${__KK_UNITS[@]@a} == A* ]] || source "${BASH_SOURCE%tlinefile.sh}../../kbool.sh" || return
kk.unit tlinefile || return $__kk_unit_rc

# Locale self-heal (decision D6, kcl/README.md 1.6), as every kcl unit has it:
# kk.localeDefault exports LC_CTYPE=C.UTF-8 when none of LC_ALL, LC_CTYPE, LANG
# is set. The unit's own work is done on bytes (tlinefile._do).
tlinefile._settings() {
    kk.localeDefault
    return 0
}
kk.settings tlinefile._settings LC_CTYPE || return

# A unit (kklass/USES_PLAN.md §7.4): the two header lines at the top load
# kbool.sh when needed and make a repeated `source` a no-op, also under
# `set -eu`. Dependencies come through kk.uses.
kk.uses kklass_pascal || return

# ---------------------------------------------------------------------------
# tlinefile: a line of a small file, and a file replaced safely; a static
# utility namespace without a screen.
#
#     tlinefile.encode TEXT               # RESULT = TEXT as one line may hold it
#     tlinefile.decode TEXT               # RESULT = the way back
#     tlinefile.replace FILE TEXT [FUNC]  # TEXT becomes the content of FILE
#
# The return contract of the kcl static units (kcl/README.md 1.1): a DIRECT
# call prints nothing and leaves the value in RESULT, inside `$( )` it is
# printed once. rc 2 = a malformed call. replace: rc 1 = FILE is as it was,
# REPLY = the reason word. The `__tlf_*` and `__TLF_*` names are reserved for
# this unit.
#
# Under each member stands a plain function for other kcl units, without the
# dispatcher: tlinefile._enc, _dec, _replace. They answer in REPLY, leave
# RESULT alone and expect what tlinefile._do gives: no nocasematch, none of
# -a -e -u -f -C -E -T; _enc and _dec the C locale (or a readonly LC_ALL as it
# is). A caller of _replace that sets LC_ALL exports it: `cp` and `mv` have to
# read a file's name as bash does.
# ---------------------------------------------------------------------------
class tlinefile
    public
        static proc encode
        static proc decode
        static proc replace
end

# hooks of the tests, empty in real use:
#   __TLF_FAILW   the write of the new file fails (`short`: half of it is written)
#   __TLF_FAILMV  the rename fails
#   __TLF_ROOT    `own` / `other`: as root, with every file root's / not root's
declare -g __TLF_FAILW='' __TLF_FAILMV='' __TLF_ROOT=''

# $1 = value, $2 = exit status (default 0).
tlinefile._ret() {
    RESULT="$1"
    if (( BASH_SUBSHELL > 0 )); then
        printf '%s' "$1"
    fi
    return "${2:-0}"
}

# tlinefile._do NAME ARG... — helper NAME for a public member: bytes, no
# nocasematch (put back after it), none of the caller's -a -e -u -f -C, and no DEBUG,
# RETURN or ERR trap of its (-T, -E: what they print would go into a $( )). Not for
# _replace: the C locale. On the Windows runtimes a file's name depends on the locale, and
# bash, the commands and the caller have to mean the same file by it
tlinefile._do() {
    if [[ a == A ]]; then
        shopt -u nocasematch
        tlinefile._do "$@"
        set -- "$?"
        shopt -s nocasematch
        return "$1"
    fi
    local -
    set +aefuCET
    if [[ $1 != _replace ]]; then
        [[ ${LC_ALL[@]@a} == *r* ]] || local LC_ALL=C
    fi
    "tlinefile.$1" "${@:2}"
}

# ---- one line of a file -----------------------------------------------------
# _enc TEXT / _dec TEXT — REPLY = TEXT as a line has it / as it was
tlinefile._enc() {
    local __tlf_t=$'\t' __tlf_n=$'\n' __tlf_c=$'\r'
    REPLY=${1//'%'/'%25'}
    REPLY=${REPLY//"$__tlf_t"/'%09'} REPLY=${REPLY//"$__tlf_n"/'%0A'} REPLY=${REPLY//"$__tlf_c"/'%0D'}
    if [[ $REPLY == '#'* ]]; then REPLY=%23${REPLY#?}; fi
}
tlinefile._dec() {
    REPLY=$1
    [[ $1 == *%* ]] || return 0
    local __tlf_t=$'\t' __tlf_n=$'\n' __tlf_c=$'\r'
    # (%25 last: `%2509` is a `%09` of the text's own)
    REPLY=${REPLY//'%09'/"$__tlf_t"} REPLY=${REPLY//'%0A'/"$__tlf_n"} REPLY=${REPLY//'%0D'/"$__tlf_c"}
    REPLY=${REPLY//'%23'/'#'} REPLY=${REPLY//'%25'/'%'}
}

# ---- a file replaced --------------------------------------------------------
# _abs PATH — rc 0: an absolute path (`C:/x` on the Windows runtimes only)
tlinefile._abs() { [[ $1 == /* || ( $OSTYPE == cygwin* || $OSTYPE == msys* ) && $1 == [A-Za-z]:[/\\]* ]]; }
# _own PATH — rc 1: this is root, and PATH is not root's
tlinefile._own() {
    if [[ -n $__TLF_ROOT ]]; then [[ $__TLF_ROOT == own ]]; return; fi
    (( EUID != 0 )) || [[ -O $1 ]]
}
# _replace FILE TEXT [FUNC] — TEXT becomes the content of FILE. rc 0, REPLY='';
# rc 1: FILE is as it was, REPLY = notfile readonly folder write check.
# FUNC runs without arguments right before the rename (rc 1 of it: check) and
# sees its caller's locals: every local here has the prefix. The word is kept in
# __tlf_w till the end: FUNC or a trap of the caller's may set REPLY
tlinefile._replace() {
    local __tlf_w=notfile
    if tlinefile._put "$@"; then REPLY=''; return 0; fi
    REPLY=$__tlf_w
    return 1
}
# _put FILE TEXT [FUNC] — _replace's work; rc 1: __tlf_w says why not
tlinefile._put() {
    local __tlf_f=$1 __tlf_x=$2 __tlf_c=${3-} __tlf_g __tlf_d __tlf_p __tlf_t __tlf_y __tlf_n=0
    local -a __tlf_r=()
    if [[ -z $__tlf_f ]]; then return 1; fi
    if [[ $OSTYPE == cygwin* || $OSTYPE == msys* ]]; then __tlf_f=${__tlf_f//\\//}; fi
    # (absolute: FUNC may change the folder)
    if ! tlinefile._abs "$__tlf_f"; then __tlf_f=${PWD%/}/$__tlf_f; fi
    if [[ $__tlf_f == */ || -e $__tlf_f && ! -f $__tlf_f ]]; then return 1; fi
    __tlf_g=$__tlf_f
    # the real file behind the links
    while [[ -L $__tlf_f ]]; do
        __tlf_n=$(( __tlf_n + 1 )) __tlf_w=notfile
        if (( __tlf_n > 40 )); then return 1; fi
        # (-n: without it the BSDs leave out the LF after a target that ends in one)
        __tlf_t=$(command readlink -n -- "$__tlf_f" 2>/dev/null; printf x)
        __tlf_t=${__tlf_t%x}
        __tlf_w=write
        if [[ -z $__tlf_t ]]; then return 1; fi
        if ! tlinefile._abs "$__tlf_t"; then __tlf_t=${__tlf_f%/*}/$__tlf_t; fi
        __tlf_f=$__tlf_t
    done
    __tlf_d=${__tlf_f%/*}/ __tlf_p=${__tlf_f%/*}/
    __tlf_w=readonly
    if [[ -e $__tlf_f ]]; then
        if ! [[ -w $__tlf_f ]] || ! tlinefile._own "$__tlf_f"; then return 1; fi
    else
        # its folder, or the nearest one above that is there
        while ! [[ -d $__tlf_p ]]; do
            __tlf_t=$__tlf_p __tlf_p=${__tlf_p%/} __tlf_p=${__tlf_p%/*}/
            if [[ $__tlf_p == "$__tlf_t" ]]; then __tlf_w=folder; return 1; fi
        done
        if ! tlinefile._own "$__tlf_p"; then return 1; fi
    fi
    __tlf_w=folder
    if ! [[ -d $__tlf_d ]]; then
        if ! [ "$__tlf_f" = "$__tlf_g" ] || ! ( umask 077; exec mkdir -p -- "$__tlf_d" ) >/dev/null 2>&1; then return 1; fi
    fi
    if ! [[ -w $__tlf_d && -x $__tlf_d ]]; then return 1; fi
    # (not made of the file's name: that may be as long as a name can be)
    __tlf_w=write __tlf_t=$__tlf_d.tlinefile.tmp.$BASHPID.$RANDOM
    if ! ( umask 077; set -C; : > "$__tlf_t" ) 2>/dev/null; then return 1; fi
    if tlinefile._fill; then return 0; fi
    command rm -f -- "$__tlf_t" 2>/dev/null
    return 1
}
# _fill — _put's text __tlf_x into its new file __tlf_t, then that one in
# the place of __tlf_f; rc 1: __tlf_w = write or check
tlinefile._fill() {
    __tlf_w=write
    if [[ -e $__tlf_f ]]; then
        command cp -p -- "$__tlf_f" "$__tlf_t" 2>/dev/null || return 1
        # (the Windows runtimes take `foo.exe` for a `foo` that is not there: cp has
        # made a new file with that ending)
        if [[ $OSTYPE == cygwin* || $OSTYPE == msys* ]] && [[ -e $__tlf_t.exe ]]; then command rm -f -- "$__tlf_t.exe" 2>/dev/null; fi
    fi
    if [[ $__TLF_FAILW == short ]]; then printf '%s' "${__tlf_x:0:${#__tlf_x} / 2}" >| "$__tlf_t"
    elif [[ -n $__TLF_FAILW ]] || ! { printf '%s' "$__tlf_x" >| "$__tlf_t"; } 2>/dev/null; then return 1; fi
    { mapfile __tlf_r < "$__tlf_t"; } 2>/dev/null || return 1
    printf -v __tlf_y '%s' "${__tlf_r[@]}"
    [ "$__tlf_x" = "$__tlf_y" ] || return 1
    # (cp and the write took their time: the caller's last look, just before the
    # rename.)
    if [[ -n $__tlf_c ]]; then
        if ! "$__tlf_c"; then __tlf_w=check; return 1; fi
        __tlf_w=write
    fi
    if [[ -n $__TLF_FAILMV || -L $__tlf_f || -e $__tlf_f && ! -f $__tlf_f ]]; then return 1; fi
    command mv -f -- "$__tlf_t" "$__tlf_f" 2>/dev/null || return 1
    if [[ -f $__tlf_f ]]; then return 0; fi
    # (a folder came in between, and mv has put the file into it)
    command rm -f -- "$__tlf_f/${__tlf_t##*/}" 2>/dev/null
    return 1
}

# ---- the members ------------------------------------------------------------
# TEXT -> TEXT as one line may hold it
tlinefile.encode() {
    local REPLY
    if (( $# != 1 )); then tlinefile._ret "" 2; return; fi
    tlinefile._do _enc "$1"
    tlinefile._ret "$REPLY"
}

# TEXT of a line -> the text
tlinefile.decode() {
    local REPLY
    if (( $# != 1 )); then tlinefile._ret "" 2; return; fi
    tlinefile._do _dec "$1"
    tlinefile._ret "$REPLY"
}

# FILE TEXT [FUNC]: rc 0; rc 1 and REPLY = the reason; rc 2 a malformed call
tlinefile.replace() {
    REPLY=''
    if (( $# < 2 || $# > 3 )) || [[ -z $1 ]]; then tlinefile._ret "" 2; return; fi
    if (( $# == 3 )) && ! declare -F -- "$3" >/dev/null 2>&1; then tlinefile._ret "" 2; return; fi
    if tlinefile._do _replace "$@"; then tlinefile._ret ""; return; fi
    tlinefile._ret "" 1
}

# Finalize: extract the bodies above into the `tlinefile` class and generate the
# thin static dispatchers.
build tlinefile
