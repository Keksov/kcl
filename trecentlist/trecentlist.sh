#!/usr/bin/env bash
[[ ${__KK_UNITS[@]@a} == A* ]] || source "${BASH_SOURCE%trecentlist.sh}../../kbool.sh" || return
kk.unit trecentlist || return $__kk_unit_rc

# Locale self-heal (decision D6, kcl/README.md 1.6), as every kcl unit has it:
# kk.localeDefault exports LC_CTYPE=C.UTF-8 when none of LC_ALL, LC_CTYPE, LANG
# is set. The unit's own work is done on bytes (trecentlist._do).
trecentlist._settings() {
    kk.localeDefault
    return 0
}
kk.settings trecentlist._settings LC_CTYPE || return

# A unit (kklass/USES_PLAN.md §7.4): the two header lines at the top load
# kbool.sh when needed and make a repeated `source` a no-op, also under
# `set -eu`. Dependencies come through kk.uses.
kk.uses kklass_pascal tlinefile || return

# ---------------------------------------------------------------------------
# trecentlist: TRecentList, a list of recent values (places, commands,
# queries) that keeps itself in a log file which several processes append to.
# A unit without a screen. API, file format, limits: README.md.
#
#   TRecentList.new L FILE [readonly]    FILE '' = this session only
#   L.Add VALUE [LABEL [EXTRA]]          the newest now; a line into the file
#   L.Count    L.Get INDEX [value|label|extra]    L.List ARRAY
#   L.Remove VALUE    L.Clear    L.Load    L.Close
#   L.Max  L.reason                      fields
#
# rc 0 done; 1 no (no such record; in memory only, `reason` says why); 2 a
# malformed call. Nothing is printed, nothing of the file is run or expanded.
#
# The records of instance I are three arrays, the newest first: I_rl_v value,
# I_rl_l label, I_rl_e extra. The first `_mine` of them are the ones this
# session has added: they stay on top of what `Load` reads.
# Every member runs its work through trecentlist._do, which gives the helpers
# these arrays, the fields under __trl_* names, the C locale and calm shell
# options; the helpers read each other's `__trl_*` through bash's dynamic scope.
# ---------------------------------------------------------------------------

# the file's first line; how much of it a cut one has at least; the bytes of a
# record with both its LFs (a longer line is not appended as one piece)
declare -g __TRL_HEAD='# kbool recent list 1' __TRL_CUT=9 __TRL_LEN=900

class TRecentList
    public
        var Max
        var reason
        constructor Create
        destructor  Destroy
        proc Add
        func Count
        func Get
        nofields func List
        proc Remove
        proc Clear
        proc Load
        proc Close
    private
        var _file
        var _ro
        var _loaded
        var _mine
        var _stuck
        var _added
end

TRecentList.Create() {
    Max=50 reason=none
    # _stuck: foreign / notfile / unreadable, as found, until the next Load;
    # _added: this session has appended to the file
    _file='' _ro='' _loaded='' _mine=0 _stuck='' _added=''
    local __trl_n
    for __trl_n in v l e; do
        unset -v "${__inst__}_rl_$__trl_n"
        declare -ga "${__inst__}_rl_$__trl_n"
    done
    trecentlist._do _create "$@"
}
TRecentList.Destroy() {
    local __trl_n
    for __trl_n in v l e; do unset -v "${__inst__}_rl_$__trl_n"; done
}
TRecentList.Add() { trecentlist._do _add "$@"; }
TRecentList.Count() { trecentlist._do _count "$@" || { set -- "$?"; kk._return ''; return "$1"; }; }
TRecentList.Get() { trecentlist._do _get "$@" || { set -- "$?"; kk._return ''; return "$1"; }; }
# (nofields: a caller's array may be called `Max` or `reason`)
TRecentList.List() { trecentlist._do _list "$@" || { kk._return ''; return 2; }; }
TRecentList.Remove() { trecentlist._do _remove "$@"; }
TRecentList.Clear() { trecentlist._do _clear "$@"; }
TRecentList.Load() { trecentlist._do _reload "$@"; }
TRecentList.Close() { trecentlist._do _close "$@"; }

build TRecentList || return

# trecentlist._do NAME ARG... — helper NAME for the running member: bytes (-x:
# mkdir, cp and mv mean the same file by a name), no nocasematch (put back after
# it), none of the caller's -a -e -u -f -C -E -T
trecentlist._do() {
    if [[ a == A ]]; then
        shopt -u nocasematch
        trecentlist._do "$@"
        set -- "$?"
        shopt -s nocasematch
        return "$1"
    fi
    local -
    set +aefuCET
    [[ ${LC_ALL[@]@a} == *r* ]] || local -x LC_ALL=C
    local -n __trl_V=${__inst__}_rl_v __trl_L=${__inst__}_rl_l __trl_E=${__inst__}_rl_e
    local -n __trl_F="${__inst__}_data[_file]" __trl_ro="${__inst__}_data[_ro]"
    local -n __trl_loaded="${__inst__}_data[_loaded]" __trl_mine="${__inst__}_data[_mine]"
    local -n __trl_stuck="${__inst__}_data[_stuck]" __trl_added="${__inst__}_data[_added]"
    local -n __trl_max="${__inst__}_data[Max]" __trl_why="${__inst__}_data[reason]"
    local REPLY
    "trecentlist.$1" "${@:2}"
}
# _bad MEMBER MSG — a malformed call: rc 2, a debug line
trecentlist._bad() {
    kk.debug "Error: TRecentList.$1: $2"
    return 2
}
# _no WORD — not done: `reason`, rc 1
trecentlist._no() {
    __trl_why=$1
    kk.debug "Error: TRecentList: $__inst__: $1"
    return 1
}
# _max — the caller's __trl_m = the records kept
trecentlist._max() {
    if kk.isInt "$__trl_max" __trl_m && (( __trl_m >= 1 && __trl_m <= 9999 )); then return 0; fi
    __trl_m=50
}

# ---- the records in memory --------------------------------------------------
# _trim — no more than __trl_m of them
trecentlist._trim() {
    local __trl_n=${#__trl_V[@]}
    while (( __trl_n > __trl_m )); do
        __trl_n=$(( __trl_n - 1 ))
        unset -v '__trl_V[__trl_n]' '__trl_L[__trl_n]' '__trl_E[__trl_n]'
    done
    if (( __trl_mine > ${#__trl_V[@]} )); then __trl_mine=${#__trl_V[@]}; fi
}
# _forget VALUE — memory without it; rc 1: it was not there
trecentlist._forget() {
    local __trl_i=0 __trl_v
    for __trl_v in "${__trl_V[@]}"; do
        if ! [ "$__trl_v" = "$1" ]; then __trl_i=$(( __trl_i + 1 )); continue; fi
        __trl_V=("${__trl_V[@]:0:__trl_i}" "${__trl_V[@]:__trl_i + 1}")
        __trl_L=("${__trl_L[@]:0:__trl_i}" "${__trl_L[@]:__trl_i + 1}")
        __trl_E=("${__trl_E[@]:0:__trl_i}" "${__trl_E[@]:__trl_i + 1}")
        if (( __trl_i < __trl_mine )); then __trl_mine=$(( __trl_mine - 1 )); fi
        return 0
    done
    return 1
}

# ---- reading ----------------------------------------------------------------
# _first — whose is the file __trl_F (there, not empty), by its first line: the
# caller's __trl_s = ok foreign unreadable
trecentlist._first() {
    local __trl_l=''
    __trl_s=unreadable
    # (-N: no more than that of a file that is one long line)
    { IFS= read -r -N 64 __trl_l < "$__trl_F"; } 2>/dev/null
    if [[ -z $__trl_l ]]; then
        # (emptied just now, or not to be read)
        [[ -s $__trl_F ]] || __trl_s=ok
        return
    fi
    __trl_s=foreign
    if (( ${#__trl_l} == 64 )) && [[ $__trl_l != *$'\n'* ]]; then return; fi
    __trl_l=${__trl_l%%$'\n'*}
    __trl_l=${__trl_l#$'\xef\xbb\xbf'}
    __trl_l=${__trl_l%"${__trl_l##*[!$'\r']}"}
    if (( ${#__trl_l} >= __TRL_CUT )) && [ "${__TRL_HEAD:0:${#__trl_l}}" = "$__trl_l" ]; then __trl_s=ok; fi
}
# _notfile — rc 0: at __trl_F is something that is no regular file. Looked at
# twice, and -e before -f: another session may make the file or take it away
# between two looks, and the word `notfile` keeps this one from writing
trecentlist._notfile() {
    [[ $__trl_F == */ || -e $__trl_F && ! -f $__trl_F && -e $__trl_F && ! -f $__trl_F ]]
}
# _read — the caller's __trl_s = the file's state (ok missing notfile
# unreadable foreign), __trl_y = its text when ok. No fork
trecentlist._read() {
    local __trl_d=$__trl_F
    __trl_s=notfile __trl_y=''
    if trecentlist._notfile; then return; fi
    if ! [[ -e $__trl_F ]]; then
        __trl_s=unreadable
        # (in a folder that may not be looked into nobody knows)
        while [[ $__trl_d == */* ]]; do
            __trl_d=${__trl_d%/*}
            if [[ -d $__trl_d/ ]]; then [[ -x $__trl_d/ ]] || return; break; fi
        done
        __trl_s=missing
        return
    fi
    if ! [[ -s $__trl_F ]]; then __trl_s=ok; return; fi
    trecentlist._first
    if [[ $__trl_s != ok ]]; then return; fi
    # (-N: in big pieces, mapfile goes line by line and is 100 times slower here.
    # A failed read leaves the variable alone; NUL bytes are dropped)
    if [[ ${LC_ALL[@]@a} == *r* ]]; then
        # (in a UTF-8 locale `read` drops a $'\x01' after a broken character)
        local -a __trl_r=()
        mapfile -d '' -t __trl_r < "$__trl_F"
        printf -v __trl_y '%s' "${__trl_r[@]}"
    else
        IFS= read -r -N 2000000000 __trl_y < "$__trl_F"
    fi 2>/dev/null
    if [[ -z $__trl_y && -s $__trl_F ]]; then __trl_s=unreadable; fi
}
# _scan LIMIT [VALUE] — the records of the text __trl_y, the newest first:
# __trl_k = the lines of the newest LIMIT different values that the caller's
# __trl_seen does not have; __trl_n = all records; __trl_held=1: VALUE has one
# (it is not taken)
trecentlist._scan() {
    local __trl_i __trl_l __trl_t=$'\t' __trl_got=0
    local -a __trl_r=()
    local -
    set -f
    if [[ ${LC_ALL[@]@a}${IFS[@]@a} == *r* ]]; then
        # (no IFS to be had; or a locale in which the splitting changes bytes that
        # are no characters of it)
        mapfile -t __trl_r < <(printf '%s' "$__trl_y")
    else
        # (empty lines go with the splitting)
        local IFS=$'\n'
        __trl_r=($__trl_y)
    fi
    # (from the first line only: `#` on a long text takes time by its square)
    if (( ${#__trl_r[@]} )); then __trl_r[0]=${__trl_r[0]#$'\xef\xbb\xbf'}; fi
    __trl_k=() __trl_n=0 __trl_held=''
    for (( __trl_i = ${#__trl_r[@]} - 1; __trl_i >= 0; __trl_i-- )); do
        __trl_l=${__trl_r[__trl_i]}
        # (no line of ours: cutting it up takes time by the square of its length)
        if (( ${#__trl_l} > 65536 )); then continue; fi
        if [[ $__trl_l == *$'\r' ]]; then __trl_l=${__trl_l%"${__trl_l##*[!$'\r']}"}; fi
        # a comment; fewer than two TABs (cut by a full disk); no value
        if [[ $__trl_l != [!#]*"$__trl_t"*"$__trl_t"* || $__trl_l == "$__trl_t"* ]]; then continue; fi
        __trl_n=$(( __trl_n + 1 ))
        if (( __trl_got >= $1 && $# < 2 )); then continue; fi
        tlinefile._dec "${__trl_l%%"$__trl_t"*}"
        if (( $# > 1 )) && [ "$REPLY" = "$2" ]; then __trl_held=1; continue; fi
        if (( __trl_got >= $1 )) || [[ -n ${__trl_seen["k$REPLY"]+x} ]]; then continue; fi
        __trl_seen["k$REPLY"]=1
        __trl_k+=("$__trl_l") __trl_got=$(( __trl_got + 1 ))
    done
}
# _load — the file into memory, this session's records on top of it
trecentlist._load() {
    __trl_loaded=1 __trl_stuck=''
    if [[ -z $__trl_F ]]; then __trl_why=none; return 0; fi
    local __trl_s __trl_y __trl_m __trl_n __trl_held __trl_i __trl_l __trl_w __trl_t=$'\t'
    local -a __trl_k=()
    local -A __trl_seen=()
    trecentlist._read
    # (no list to be had: the one in memory stays)
    if [[ $__trl_s != ok && $__trl_s != missing ]]; then __trl_stuck=$__trl_s; trecentlist._no "$__trl_s"; return; fi
    trecentlist._max
    trecentlist._trim
    for (( __trl_i = 0; __trl_i < __trl_mine; __trl_i++ )); do __trl_seen["k${__trl_V[__trl_i]}"]=1; done
    trecentlist._scan "$(( __trl_m - __trl_mine ))"
    __trl_V=("${__trl_V[@]:0:__trl_mine}") __trl_L=("${__trl_L[@]:0:__trl_mine}") __trl_E=("${__trl_E[@]:0:__trl_mine}")
    for __trl_l in "${__trl_k[@]}"; do
        tlinefile._dec "${__trl_l%%"$__trl_t"*}"; __trl_V+=("$REPLY")
        __trl_w=${__trl_l#*"$__trl_t"}
        tlinefile._dec "${__trl_w%%"$__trl_t"*}"; __trl_L+=("$REPLY")
        tlinefile._dec "${__trl_w#*"$__trl_t"}"; __trl_E+=("$REPLY")
    done
    __trl_why=none
    # (a long file is made short; a failure loses nothing and is not told)
    if (( __trl_n > 4 * __trl_m )) && [[ -z $__trl_ro ]]; then trecentlist._rewrite keep || :; fi
    return 0
}

# ---- writing ----------------------------------------------------------------
# _make — the file that is missing: its folder (700), the file (600) with its
# first line. The one fork of Add
trecentlist._make() {
    local __trl_d=${__trl_F%/*}/ __trl_p=${__trl_F%/*}/ __trl_t
    # the nearest folder that is there
    while ! [[ -d $__trl_p ]]; do
        __trl_t=$__trl_p __trl_p=${__trl_p%/} __trl_p=${__trl_p%/*}/
        if [[ $__trl_p == "$__trl_t" ]]; then trecentlist._no folder; return; fi
    done
    if ! tlinefile._own "$__trl_p"; then trecentlist._no readonly; return; fi
    (
        umask 077
        if ! [[ -d $__trl_d ]]; then command mkdir -p -- "$__trl_d" || [[ -d $__trl_d ]] || exit 3; fi
        printf '%s\n' "$__TRL_HEAD" >> "$__trl_F" || exit 4
    ) 2>/dev/null
    case $? in
        0) return 0 ;;
        3) trecentlist._no folder ;;
        4) trecentlist._no write ;;
        *)
            # (bash can lose the status of a child that ends at once: the file tells)
            if [[ -s $__trl_F ]]; then return 0; fi
            trecentlist._no write ;;
    esac
}
# _append RECORD — one line more. `>>` always: others append too
trecentlist._append() {
    local __trl_s
    if [[ -n $__trl_stuck ]]; then trecentlist._no "$__trl_stuck"; return; fi
    if [[ -n $__trl_ro ]]; then trecentlist._no readonly; return; fi
    # (each test is a stat, not cheap on Windows: a regular file, the usual case,
    # is asked once. `x/` is none)
    if [[ -f $__trl_F ]]; then
        if ! [[ -w $__trl_F ]] || ! tlinefile._own "$__trl_F"; then trecentlist._no readonly; return; fi
        if [[ -s $__trl_F ]]; then
            # (before every append: the file may be another one by now)
            trecentlist._first
            if [[ $__trl_s != ok ]]; then __trl_stuck=$__trl_s; trecentlist._no "$__trl_s"; return; fi
        elif ! { printf '%s\n' "$__TRL_HEAD" >> "$__trl_F"; } 2>/dev/null; then
            trecentlist._no write; return
        fi
    elif trecentlist._notfile; then
        __trl_stuck=notfile; trecentlist._no notfile; return
    else
        trecentlist._make || return
    fi
    # (the LF in front: what a full disk has cut stays a line of its own)
    if ! { printf '\n%s\n' "$1" >> "$__trl_F"; } 2>/dev/null; then trecentlist._no write; return; fi
    __trl_added=1
}
# _long RECORD — rc 0: more bytes than fit between the two LFs. printf's width
# counts bytes in every locale (a readonly LC_ALL may be a UTF-8 one)
trecentlist._long() {
    local __trl_p
    if (( ${#1} > __TRL_LEN - 2 )); then return 0; fi
    printf -v __trl_p '%*s' "$(( __TRL_LEN - 1 ))" "$1"
    (( ${#__trl_p} == ${#1} ))
}
# _same — the look that tlinefile._replace takes just before its rename: rc 0
# when the file is still the text __trl_y of _rewrite
trecentlist._same() {
    local __trl_was=$__trl_y __trl_s __trl_y
    trecentlist._read
    if [[ $__trl_s == ok ]] && [ "$__trl_y" = "$__trl_was" ]; then return 0; fi
    __trl_moved=1
    return 1
}
# _rewrite keep|drop|clear [VALUE] — the file anew, made of what it holds now:
# `keep` its newest records, when it has more than 4 x Max; `drop` them without
# VALUE, when it has that; `clear` the first line only. rc 0: done or nothing to
# do; rc 1: the caller's __trl_s = the word, the file is as it was
trecentlist._rewrite() {
    local __trl_try __trl_y __trl_x __trl_n __trl_held __trl_i __trl_m __trl_moved
    local -a __trl_k=()
    trecentlist._max
    for (( __trl_try = 0; __trl_try < 5; __trl_try++ )); do
        trecentlist._read
        if [[ $__trl_s == missing ]]; then return 0; fi
        if [[ $__trl_s != ok ]]; then return 1; fi
        if [[ $1 == clear ]]; then
            if [[ -z $__trl_y ]] || [ "$__trl_y" = "$__TRL_HEAD"$'\n' ]; then return 0; fi
        else
            local -A __trl_seen=()
            trecentlist._scan "$__trl_m" "${@:2}"
            if [[ $1 == drop ]]; then
                if [[ -z $__trl_held ]]; then return 0; fi
            elif (( __trl_n <= 4 * __trl_m )); then return 0; fi
        fi
        __trl_s=readonly
        if [[ -n $__trl_ro ]]; then return 1; fi
        __trl_x=$__TRL_HEAD$'\n'
        for (( __trl_i = ${#__trl_k[@]} - 1; __trl_i >= 0; __trl_i-- )); do
            __trl_x+=$'\n'${__trl_k[__trl_i]}$'\n'
        done
        __trl_moved=''
        if tlinefile._replace "$__trl_F" "$__trl_x" trecentlist._same; then return 0; fi
        __trl_s=$REPLY
        # (another session has written in between: all of it once more. _same
        # tells that, not REPLY, which a caller's trap may set)
        if [[ -z $__trl_moved ]]; then
            case $__trl_s in notfile|readonly|folder|write) ;; *) __trl_s=write ;; esac
            return 1
        fi
    done
    __trl_s=write
    return 1
}
# _erase drop|clear WAS [VALUE] — memory is without it already (WAS 1: it had
# it); now the file
trecentlist._erase() {
    __trl_why=none
    if [[ -z $__trl_F ]]; then return 0; fi
    local __trl_s=$__trl_stuck
    if [[ -z $__trl_s ]]; then
        if trecentlist._rewrite "$1" "${@:3}"; then return 0; fi
    fi
    case $__trl_s in
        foreign|notfile|unreadable)
            __trl_stuck=$__trl_s
            # (a value that memory had not either is nowhere; what an unreadable
            # file holds nobody knows)
            if [[ -z $2 && $__trl_s != unreadable ]]; then return 0; fi ;;
    esac
    trecentlist._no "$__trl_s"
}

# ---- the members ------------------------------------------------------------
trecentlist._create() {
    if (( $# < 1 || $# > 2 )) || [[ ${2-readonly} != readonly ]]; then trecentlist._bad Create 'FILE [readonly]'; return; fi
    local __trl_f=$1
    if [[ -n $__trl_f ]]; then
        if [[ $OSTYPE == cygwin* || $OSTYPE == msys* ]]; then __trl_f=${__trl_f//\\//}; fi
        # (absolute: a later cd does not lead to another file)
        if ! tlinefile._abs "$__trl_f"; then __trl_f=${PWD%/}/$__trl_f; fi
    fi
    __trl_F=$__trl_f __trl_ro=${2-}
}
trecentlist._add() {
    if (( $# < 1 || $# > 3 )) || [[ -z $1 ]]; then trecentlist._bad Add 'VALUE [LABEL [EXTRA]]'; return; fi
    local __trl_m __trl_v __trl_l='' __trl_t=$'\t' __trl_r
    trecentlist._max
    trecentlist._forget "$1" || :
    __trl_V=("$1" "${__trl_V[@]}") __trl_L=("${2-}" "${__trl_L[@]}") __trl_E=("${3-}" "${__trl_E[@]}")
    __trl_mine=$(( __trl_mine + 1 ))
    trecentlist._trim
    __trl_why=none
    if [[ -z $__trl_F ]]; then return 0; fi
    tlinefile._enc "$1"; __trl_v=$REPLY
    # (a label equal to the value is written empty)
    if ! [ "${2-}" = "$1" ]; then tlinefile._enc "${2-}"; __trl_l=$REPLY; fi
    tlinefile._enc "${3-}"
    __trl_r=$__trl_v$__trl_t$__trl_l$__trl_t$REPLY
    # too long: without the extra; without the label too; not at all
    if trecentlist._long "$__trl_r"; then
        __trl_r=$__trl_v$__trl_t$__trl_l$__trl_t
        if trecentlist._long "$__trl_r"; then
            __trl_r=$__trl_v$__trl_t$__trl_t
            if trecentlist._long "$__trl_r"; then trecentlist._no toolong; return; fi
        fi
    fi
    trecentlist._append "$__trl_r"
}
trecentlist._count() {
    if (( $# )); then trecentlist._bad Count 'no arguments'; return; fi
    local __trl_m
    if [[ -z $__trl_loaded ]]; then trecentlist._load || :; fi
    trecentlist._max
    RESULT=$(( ${#__trl_V[@]} < __trl_m ? ${#__trl_V[@]} : __trl_m ))
}
trecentlist._get() {
    local __trl_i __trl_m
    if (( $# < 1 || $# > 2 )) || ! kk.isInt "$1" __trl_i; then trecentlist._bad Get 'INDEX [value|label|extra]'; return; fi
    case ${2-value} in
        value|label|extra) ;;
        *) trecentlist._bad Get "no field '$2'"; return ;;
    esac
    if [[ -z $__trl_loaded ]]; then trecentlist._load || :; fi
    trecentlist._max
    if (( __trl_i < 0 || __trl_i >= __trl_m || __trl_i >= ${#__trl_V[@]} )); then
        kk.debug "Error: TRecentList.Get: no record $1"
        return 1
    fi
    case ${2-value} in
        value) RESULT=${__trl_V[__trl_i]} ;;
        label) RESULT=${__trl_L[__trl_i]:-${__trl_V[__trl_i]}} ;;
        extra) RESULT=${__trl_E[__trl_i]} ;;
    esac
}
trecentlist._list() {
    if (( $# != 1 )) || ! kk._outName "$1" __trl_ || [[ $1 == LC_ALL || $1 == *_rl_[vle] ]]; then trecentlist._bad List "bad array name '${1-}'"; return; fi
    local -n __trl_out=$1
    # (an associative, readonly, integer ... variable cannot take the texts)
    if [[ ${__trl_out@a} == *[!axt]* ]]; then trecentlist._bad List "'$1' cannot take the list"; return; fi
    # (nor one element of an array, which a nameref of the caller's can stand for)
    if [[ ${!__trl_out} == *'['* ]]; then trecentlist._bad List "'$1' is no array"; return; fi
    local __trl_i __trl_j=0 __trl_m
    if [[ -z $__trl_loaded ]]; then trecentlist._load || :; fi
    trecentlist._max
    __trl_out=()
    for (( __trl_i = 0; __trl_i < ${#__trl_V[@]} && __trl_i < __trl_m; __trl_i++, __trl_j += 3 )); do
        __trl_out[__trl_j]=${__trl_V[__trl_i]}
        __trl_out[__trl_j + 1]=${__trl_L[__trl_i]:-${__trl_V[__trl_i]}}
        __trl_out[__trl_j + 2]=${__trl_E[__trl_i]}
    done
    RESULT=$__trl_i
}
trecentlist._remove() {
    if (( $# != 1 )) || [[ -z $1 ]]; then trecentlist._bad Remove VALUE; return; fi
    local __trl_was=''
    if [[ -z $__trl_loaded ]]; then trecentlist._load || :; fi
    if trecentlist._forget "$1"; then __trl_was=1; fi
    trecentlist._erase drop "$__trl_was" "$1"
}
trecentlist._clear() {
    if (( $# )); then trecentlist._bad Clear 'no arguments'; return; fi
    if [[ -z $__trl_loaded ]]; then trecentlist._load || :; fi
    __trl_V=() __trl_L=() __trl_E=() __trl_mine=0
    trecentlist._erase clear 1
}
trecentlist._reload() {
    if (( $# )); then trecentlist._bad Load 'no arguments'; return; fi
    trecentlist._load
}
trecentlist._close() {
    if (( $# )); then trecentlist._bad Close 'no arguments'; return; fi
    __trl_why=none
    if [[ -z $__trl_F || -z $__trl_added ]]; then return 0; fi
    local __trl_s=$__trl_stuck
    if [[ -n $__trl_s ]] || ! trecentlist._rewrite keep; then
        case $__trl_s in foreign|notfile|unreadable) __trl_stuck=$__trl_s ;; esac
        trecentlist._no "$__trl_s"
        return
    fi
    __trl_added=''
}
