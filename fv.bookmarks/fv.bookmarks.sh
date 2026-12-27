#!/usr/bin/env bash
[[ ${__KK_UNITS[@]@a} == A* ]] || source "${BASH_SOURCE%fv.bookmarks.sh}../../kbool.sh" || return
kk.unit fv.bookmarks || return $__kk_unit_rc

# fv.bookmarks — TBookmarks: a list of bookmarks with submenus and separators,
# and the file it is kept in (plan kcl/docs/dev/fm/bookmarks/PLAN.md). This
# stage (B1) holds the records, their members and the file; the menu
# (`Execute`) comes later. API, file format, limits: README.md.
#
#   TBookmarks.new B FILE [readonly]     FILE '' = this session only
#   B.Load                               the file into memory
#   B.Save [force]                       memory into the file
#   B.Add VALUE TITLE [LETTER [SUB]]     Load, an item more, Save
#   B.Insert INDEX KIND [TITLE [LETTER [VALUE]]]   KIND: item sub line
#   B.Change INDEX TITLE LETTER VALUE    B.Remove INDEX    B.Move INDEX -1|1
#   B.List ARRAY                         kind title letter value of each record
#   B.reason  B.dirty  B.noun            fields
#
# rc 0 done; 1 refused or failed, `reason` says why; 2 a malformed call.
# Nothing is printed, nothing of the file is run or expanded.
#
# The records of instance I are six arrays, one element a record:
#   I_bk_k kind   I_bk_t title   I_bk_l letter   I_bk_v value
#   I_bk_b the unknown lines before it, I_bk_a the unknown KEY= lines after its
#          own (whole lines, each with its LF)
# Every member runs its work through fv.bookmarks._do, which gives the helpers
# these arrays, the C locale and calm shell options; the helpers read the
# fields and each other's `__fvb_*` through bash's dynamic scope.

kk.uses kklass_pascal || return

# the file's first line; the limits: records (for changes), lines and bytes
# a line (of the file), levels of submenus
declare -g __FV_BK_HEAD='# kbool bookmarks 1' __FV_BK_MAX=500 __FV_BK_LINES=4000 __FV_BK_LEN=16384 __FV_BK_LEVELS=8
# hooks of the tests, empty in real use:
#   __FV_BK_FAILW   the write of the new file fails (`short`: half of it is written)
#   __FV_BK_FAILMV  the rename fails
#   __FV_BK_ROOT    `own` / `other`: as root, with every file root's / not root's
declare -g __FV_BK_FAILW='' __FV_BK_FAILMV='' __FV_BK_ROOT=''

class TBookmarks
    public
        var noun
        var reason
        var dirty
        constructor Create
        destructor  Destroy
        proc Load
        proc Save
        proc Add
        proc Insert
        proc Change
        proc Remove
        proc Move
        nofields func List
    private
        var _file
        var _ro
        var _state
        var _raw
        var _had
        var _head
        var _tail
end

TBookmarks.Create() {
    noun=place reason=none dirty=0
    # what is known of the file: _state (ok missing toolong; '' = nothing read
    # yet), _raw its lines as last read or written, _had 1 when they held a list.
    # _head, _tail: the unknown lines right after the first one / after the last
    # record
    _file='' _ro='' _state='' _raw='' _had='' _head='' _tail=''
    local __fvb_n
    for __fvb_n in k t l v b a; do
        unset -v "${__inst__}_bk_$__fvb_n"
        declare -ga "${__inst__}_bk_$__fvb_n"
    done
    fv.bookmarks._do _create "$@"
}
TBookmarks.Destroy() {
    local __fvb_n
    for __fvb_n in k t l v b a; do unset -v "${__inst__}_bk_$__fvb_n"; done
}
TBookmarks.Load() { fv.bookmarks._do _load "$@"; }
TBookmarks.Save() { fv.bookmarks._do _save "$@"; }
TBookmarks.Add() { fv.bookmarks._do _add "$@"; }
TBookmarks.Insert() { fv.bookmarks._do _insert "$@"; }
TBookmarks.Change() { fv.bookmarks._do _change "$@"; }
TBookmarks.Remove() { fv.bookmarks._do _remove "$@"; }
TBookmarks.Move() { fv.bookmarks._do _move "$@"; }
# (nofields: a caller's array may be called `dirty` or `reason`)
TBookmarks.List() { fv.bookmarks._do _list "$@" || { kk._return ''; return 2; }; }

build TBookmarks || return

# fv.bookmarks._do NAME ARG... — helper NAME for the running member: bytes, no
# nocasematch (put back after it), none of the caller's -a -e -u -f -C
fv.bookmarks._do() {
    if [[ a == A ]]; then
        shopt -u nocasematch
        fv.bookmarks._do "$@"
        set -- "$?"
        shopt -s nocasematch
        return "$1"
    fi
    local -
    set +aefuC
    [[ ${LC_ALL[@]@a} == *r* ]] || local LC_ALL=C
    local -n __fvb_K=${__inst__}_bk_k __fvb_T=${__inst__}_bk_t __fvb_L=${__inst__}_bk_l
    local -n __fvb_V=${__inst__}_bk_v __fvb_B=${__inst__}_bk_b __fvb_A=${__inst__}_bk_a
    local -n __fvb_why="${__inst__}_data[reason]"
    local REPLY
    "fv.bookmarks.$1" "${@:2}"
}
# fv.bookmarks._bad MEMBER MSG — a malformed call: rc 2, a debug line
fv.bookmarks._bad() {
    __fvb_why=none
    kk.debug "Error: TBookmarks.$1: $2"
    return 2
}
# fv.bookmarks._no WORD — refused or failed: rc 1
fv.bookmarks._no() {
    __fvb_why=$1
    kk.debug "Error: TBookmarks: $__inst__: $1"
    return 1
}

# ---- one line of the file ---------------------------------------------------
# _enc TEXT / _dec TEXT — REPLY = TEXT as the file has it / as it was
fv.bookmarks._enc() {
    local __fvb_t=$'\t' __fvb_n=$'\n' __fvb_c=$'\r'
    REPLY=${1//'%'/'%25'}
    REPLY=${REPLY//"$__fvb_t"/'%09'} REPLY=${REPLY//"$__fvb_n"/'%0A'} REPLY=${REPLY//"$__fvb_c"/'%0D'}
    if [[ $REPLY == '#'* ]]; then REPLY=%23${REPLY#?}; fi
}
fv.bookmarks._dec() {
    REPLY=$1
    [[ $1 == *%* ]] || return 0
    local __fvb_t=$'\t' __fvb_n=$'\n' __fvb_c=$'\r'
    # (%25 last: `%2509` is a `%09` of the text's own)
    REPLY=${REPLY//'%09'/"$__fvb_t"} REPLY=${REPLY//'%0A'/"$__fvb_n"} REPLY=${REPLY//'%0D'/"$__fvb_c"}
    REPLY=${REPLY//'%23'/'#'} REPLY=${REPLY//'%25'/'%'}
}
# _long LINE — rc 0: more bytes than a line may have. printf's width counts
# bytes in every locale (a readonly LC_ALL may be a UTF-8 one)
fv.bookmarks._long() {
    local __fvb_p
    if (( ${#1} > __FV_BK_LEN )); then return 0; fi
    printf -v __fvb_p '%*s' "$(( __FV_BK_LEN + 1 ))" "$1"
    (( ${#__fvb_p} == ${#1} ))
}
# _letter TEXT — rc 0: empty, or one character that is no blank, control
# character or `~`. The same characters twice: by bytes, and (a readonly UTF-8
# LC_ALL, where a byte is no character) by code points
fv.bookmarks._letter() {
    local __fvb_p=$'\xc3\xa9' __fvb_c=$'[\x80-\xbf]' __fvb_u
    if [[ -z $1 ]]; then return 0; fi
    if [[ $1 == '~' ]]; then return 1; fi
    if (( ${#__fvb_p} == 1 )); then
        printf -v __fvb_u '%d' "'$1"
        if (( ${#1} == 2 && __fvb_u >= 0xd800 && __fvb_u <= 0xdbff )); then
            # (Windows: a character of 4 bytes is two of 16 bits there; not
            # ED xx xx, half of one, and a byte more. printf counts bytes)
            printf -v __fvb_p '%5s' "$1"
            printf -v __fvb_u '%.1s' "$1"
            (( ${#__fvb_p} == 3 )) && ! [ "$__fvb_u" = $'\xed' ]
            return
        fi
        if (( ${#1} != 1 )); then return 1; fi
        # (C1 controls, blanks, marks without a shape, surrogates)
        if (( __fvb_u <= 32 || __fvb_u >= 127 && __fvb_u <= 160 || __fvb_u == 0x1680 || __fvb_u >= 0x2000 && __fvb_u <= 0x200f
            || __fvb_u >= 0x2028 && __fvb_u <= 0x202f || __fvb_u >= 0x205f && __fvb_u <= 0x206f || __fvb_u == 0x3000
            || __fvb_u == 0xfeff || __fvb_u >= 0xd800 && __fvb_u <= 0xdfff || __fvb_u > 0x10ffff )); then return 1; fi
        # (a byte that is not UTF-8 has a number too, but does not come back from it)
        printf -v __fvb_u '\\U%08x' "$__fvb_u"
        printf -v __fvb_u '%b' "$__fvb_u"
        [ "$1" = "$__fvb_u" ]
        return
    fi
    if [[ $1 == [[:graph:]] ]]; then return 0; fi
    case $1 in
        # the same ones as above; bytes that are not UTF-8
        $'\xc2'[$'\x80'-$'\xa0']|$'\xe1\x9a\x80'|$'\xe2\x80'[$'\x80'-$'\x8f'$'\xa8'-$'\xaf']|$'\xe2\x81'[$'\x9f'-$'\xaf']) return 1 ;;
        $'\xe3\x80\x80'|$'\xef\xbb\xbf'|$'\xe0'[$'\x80'-$'\x9f']*|$'\xed'[$'\xa0'-$'\xbf']*) return 1 ;;
        $'\xf0'[$'\x80'-$'\x8f']*|$'\xf4'[$'\x90'-$'\xbf']*) return 1 ;;
        [$'\xc2'-$'\xdf']$__fvb_c|[$'\xe0'-$'\xef']$__fvb_c$__fvb_c|[$'\xf0'-$'\xf4']$__fvb_c$__fvb_c$__fvb_c) return 0 ;;
    esac
    return 1
}

# ---- reading ----------------------------------------------------------------
# _read — the caller's __fvb_s = the file's state (ok missing notfile
# unreadable foreign toolong), __fvb_r = its raw lines, __fvb_y = the same as one
# text. No fork
fv.bookmarks._read() {
    local __fvb_l __fvb_d=$_file
    __fvb_r=() __fvb_y=''
    if [[ $_file == */ || -e $_file && ! -f $_file ]]; then __fvb_s=notfile; return; fi
    __fvb_s=unreadable
    if ! [[ -e $_file ]]; then
        # (in a folder that may not be looked into nobody knows)
        while [[ $__fvb_d == */* ]]; do
            __fvb_d=${__fvb_d%/*}
            if [[ -d $__fvb_d/ ]]; then [[ -x $__fvb_d/ ]] || return; break; fi
        done
        __fvb_s=missing
        return
    fi
    if ! [[ -r $_file ]] || ! { mapfile -t -n "$(( __FV_BK_LINES + 1 ))" __fvb_r < "$_file"; } 2>/dev/null; then return; fi
    __fvb_s=ok
    # (mapfile tells no failed read from the end of the file: a part that another
    # program has locked, a bad disk. And a list that is an empty file now is as
    # good as gone)
    if (( ${#__fvb_r[@]} == 0 )); then
        if [[ -s $_file ]]; then __fvb_s=unreadable; elif [[ -n $_had ]]; then __fvb_s=missing; fi
        return
    fi
    __fvb_l=${__fvb_r[0]#$'\xef\xbb\xbf'}
    if ! [ "${__fvb_l%$'\r'}" = "$__FV_BK_HEAD" ]; then __fvb_s=foreign; return; fi
    # (rc 0: a NUL byte, bash cannot hold what follows it in its line. `read` does
    # tell a failed read: it leaves the variable alone)
    __fvb_l=''
    if { IFS= read -r -d '' __fvb_l < "$_file"; } 2>/dev/null; then __fvb_s=foreign; return; fi
    if [[ -z $__fvb_l ]]; then __fvb_s=unreadable; return; fi
    printf -v __fvb_y '%s\n' "${__fvb_r[@]}"
    if (( ${#__fvb_r[@]} > __FV_BK_LINES )); then __fvb_s=toolong; return; fi
    for __fvb_l in "${__fvb_r[@]}"; do
        if (( ${#__fvb_l} * 4 > __FV_BK_LEN )) && fv.bookmarks._long "$__fvb_l"; then __fvb_s=toolong; return; fi
    done
}
# _parse — the lines __fvb_r (the first is the head) into the records. A line
# is a record's own, a KEY= line right after those (kept in A; right after the
# head in _head), or one before the next record (kept in B; after the last one in
# _tail)
fv.bookmarks._parse() {
    local __fvb_i __fvb_l __fvb_k __fvb_n=-1 __fvb_d=0 __fvb_o=1 __fvb_sl=1 __fvb_sv=1 __fvb_p=''
    __fvb_K=() __fvb_T=() __fvb_L=() __fvb_V=() __fvb_B=() __fvb_A=() _head=''
    for (( __fvb_i = 1; __fvb_i < ${#__fvb_r[@]} && __fvb_i < __FV_BK_LINES; __fvb_i++ )); do
        __fvb_l=${__fvb_r[__fvb_i]}
        # (every CR at the end: one left there would go with the next reading)
        if [[ $__fvb_l == *$'\r' ]]; then __fvb_l=${__fvb_l%"${__fvb_l##*[!$'\r']}"}; fi
        if (( ${#__fvb_l} * 4 > __FV_BK_LEN )) && fv.bookmarks._long "$__fvb_l"; then continue; fi
        if [[ $__fvb_l != [!#=]*=* ]]; then __fvb_p+=$__fvb_l$'\n' __fvb_o=0; continue; fi
        __fvb_k=${__fvb_l%%=*}
        case $__fvb_k in
            item|sub|end|line)
                # sl, sv: 1 = no letter= / value= is this record's own any more
                __fvb_sl=1 __fvb_sv=1
                case $__fvb_k in
                    item) __fvb_sl=0 __fvb_sv=0 ;;
                    sub) __fvb_sl=0 __fvb_d=$(( __fvb_d + 1 )) ;;
                    end) if (( __fvb_d == 0 )); then continue; fi
                        __fvb_d=$(( __fvb_d - 1 )) ;;
                esac
                fv.bookmarks._dec "${__fvb_l#*=}"
                __fvb_n=$(( __fvb_n + 1 )) __fvb_o=1
                __fvb_K[__fvb_n]=$__fvb_k __fvb_T[__fvb_n]=$REPLY __fvb_L[__fvb_n]='' __fvb_V[__fvb_n]=''
                __fvb_B[__fvb_n]=$__fvb_p __fvb_A[__fvb_n]='' __fvb_p=''
                continue ;;
            letter)
                if (( ! __fvb_sl )); then
                    __fvb_sl=1 __fvb_o=1
                    fv.bookmarks._dec "${__fvb_l#*=}"
                    if fv.bookmarks._letter "$REPLY"; then __fvb_L[__fvb_n]=$REPLY; continue; fi
                fi ;;
            value)
                if (( ! __fvb_sv )); then
                    __fvb_sv=1 __fvb_o=1
                    fv.bookmarks._dec "${__fvb_l#*=}"
                    __fvb_V[__fvb_n]=$REPLY
                    continue
                fi ;;
        esac
        if (( ! __fvb_o )); then __fvb_p+=$__fvb_l$'\n'
        elif (( __fvb_n < 0 )); then _head+=$__fvb_l$'\n'
        else __fvb_A[__fvb_n]+=$__fvb_l$'\n'; fi
    done
    for (( ; __fvb_d > 0; __fvb_d-- )); do
        __fvb_n=$(( __fvb_n + 1 ))
        __fvb_K[__fvb_n]=end __fvb_T[__fvb_n]='' __fvb_L[__fvb_n]='' __fvb_V[__fvb_n]=''
        __fvb_B[__fvb_n]=$__fvb_p __fvb_A[__fvb_n]='' __fvb_p=''
    done
    _tail=$__fvb_p
}
fv.bookmarks._load() {
    if (( $# )); then fv.bookmarks._bad Load 'wrong argument count'; return; fi
    __fvb_why=none
    # (this session only: memory is the only place, it stays)
    if [[ -z $_file ]]; then return 0; fi
    local __fvb_s __fvb_y
    local -a __fvb_r=()
    fv.bookmarks._read
    # (no list to be had: the one in memory stays, with what is known of the file)
    case $__fvb_s:$_had in unreadable:*|notfile:*|foreign:*|missing:1) fv.bookmarks._no "$__fvb_s"; return ;; esac
    fv.bookmarks._parse
    _state=$__fvb_s dirty=0
    fv.bookmarks._seen "$__fvb_y"
    if [[ $__fvb_s != ok ]]; then fv.bookmarks._no "$__fvb_s"; return; fi
}
# _seen TEXT — TEXT is what the file holds, as this session knows it
fv.bookmarks._seen() {
    _raw=$1 _had=''
    if [[ $1 == *$'\n'?* ]]; then _had=1; fi
}

# ---- writing ----------------------------------------------------------------
# _text — the caller's __fvb_x = the records as the file has them; rc 1: more
# than _read takes
fv.bookmarks._text() {
    local __fvb_i __fvb_l __fvb_b __fvb_u=$_head __fvb_o=$_head __fvb_c=1 __fvb_n=${#__fvb_K[@]} __fvb_e=$'\n'
    for (( __fvb_i = 0; __fvb_i <= __fvb_n; __fvb_i++ )); do
        __fvb_b=${__fvb_B[__fvb_i]-$_tail}
        __fvb_o+=$__fvb_b __fvb_u+=$__fvb_b
        if (( __fvb_i == __fvb_n )); then break; fi
        fv.bookmarks._enc "${__fvb_T[__fvb_i]}"
        __fvb_l=${__fvb_K[__fvb_i]}=$REPLY
        __fvb_o+=$__fvb_l$'\n' __fvb_c=$(( __fvb_c + 1 ))
        if (( ${#__fvb_l} * 4 > __FV_BK_LEN )) && fv.bookmarks._long "$__fvb_l"; then return 1; fi
        if [[ ${__fvb_K[__fvb_i]} == item || ${__fvb_K[__fvb_i]} == sub ]]; then
            # (written empty too where a kept line would be taken for it)
            __fvb_b=${__fvb_A[__fvb_i]}${__fvb_B[__fvb_i + 1]-$_tail}
            if [[ -n ${__fvb_L[__fvb_i]} || $__fvb_b == *letter=* ]]; then
                fv.bookmarks._enc "${__fvb_L[__fvb_i]}"
                __fvb_o+=letter=$REPLY$'\n' __fvb_c=$(( __fvb_c + 1 ))
            fi
            if [[ ${__fvb_K[__fvb_i]} == item && ( -n ${__fvb_V[__fvb_i]} || $__fvb_b == *value=* ) ]]; then
                fv.bookmarks._enc "${__fvb_V[__fvb_i]}"
                __fvb_l=value=$REPLY
                __fvb_o+=$__fvb_l$'\n' __fvb_c=$(( __fvb_c + 1 ))
                if (( ${#__fvb_l} * 4 > __FV_BK_LEN )) && fv.bookmarks._long "$__fvb_l"; then return 1; fi
            fi
        fi
        __fvb_o+=${__fvb_A[__fvb_i]} __fvb_u+=${__fvb_A[__fvb_i]}
    done
    __fvb_x=$__FV_BK_HEAD$'\n'$__fvb_o
    # (the kept lines are counted only when there may be too many: slow)
    if (( __fvb_c + ${#__fvb_u} <= __FV_BK_LINES )); then return 0; fi
    local - IFS=$'\n'
    local -a __fvb_q=()
    set -f
    __fvb_q=(x${__fvb_u//"$__fvb_e"/"$__fvb_e"x})
    (( __fvb_c + ${#__fvb_q[@]} - 1 <= __FV_BK_LINES ))
}
# _check [force] — may the file, as it is now, be replaced? rc 1: __fvb_w says
# why not
fv.bookmarks._check() {
    fv.bookmarks._read
    if [[ $__fvb_s != ok && $__fvb_s != missing ]]; then __fvb_w=$__fvb_s; return 1; fi
    # (memory holds only the part of a too long file that was read: it never goes
    # over a list, and `Load` takes the one that is there now)
    if [[ $_state == toolong && $__fvb_s == ok ]]; then
        __fvb_w=changed
        if [[ -n ${1-} ]]; then __fvb_w=toolong; fi
        return 1
    fi
    if [[ -n ${1-} ]] || [ "$__fvb_x" = "$__fvb_y" ]; then return 0; fi
    if [[ $__fvb_s == missing ]]; then __fvb_w=missing; [[ -z $_had ]]; return; fi
    __fvb_w=changed
    [ "$__fvb_y" = "$_raw" ]
}
# _own PATH — rc 1: this is root, and PATH is not root's
fv.bookmarks._own() {
    if [[ -n $__FV_BK_ROOT ]]; then [[ $__FV_BK_ROOT == own ]]; return; fi
    (( EUID != 0 )) || [[ -O $1 ]]
}
# _write [force] — memory into the file; rc 1: __fvb_w says why not, and the
# file is as it was
fv.bookmarks._write() {
    local __fvb_s __fvb_y __fvb_x __fvb_f=$_file __fvb_d __fvb_p __fvb_t __fvb_n=0
    local -a __fvb_r=()
    __fvb_w=notfile
    if [[ -z $_file ]]; then return 1; fi
    __fvb_w=readonly
    if [[ -n $_ro ]]; then return 1; fi
    # (a part of a too long file: what is there now comes first, for memory itself
    # may be too long too)
    if [[ $_state == toolong ]]; then __fvb_x=-; fv.bookmarks._check "$@" || return 1; fi
    __fvb_w=toolong
    if ! fv.bookmarks._text; then return 1; fi
    fv.bookmarks._check "$@" || return 1
    # (the file says all of it already)
    if ! [ "$__fvb_x" = "$__fvb_y" ]; then
        # the real file behind the links
        while [[ -L $__fvb_f ]]; do
            __fvb_n=$(( __fvb_n + 1 )) __fvb_w=notfile
            if (( __fvb_n > 40 )); then return 1; fi
            # (-n: without it the BSDs leave out the LF after a target that ends in one)
            __fvb_t=$(command readlink -n -- "$__fvb_f" 2>/dev/null; printf x)
            __fvb_t=${__fvb_t%x}
            __fvb_w=write
            if [[ -z $__fvb_t ]]; then return 1; fi
            if ! fv.bookmarks._abs "$__fvb_t"; then __fvb_t=${__fvb_f%/*}/$__fvb_t; fi
            __fvb_f=$__fvb_t
        done
        __fvb_d=${__fvb_f%/*}/ __fvb_p=${__fvb_f%/*}/
        __fvb_w=readonly
        if [[ -e $__fvb_f ]]; then
            if ! [[ -w $__fvb_f ]] || ! fv.bookmarks._own "$__fvb_f"; then return 1; fi
        else
            # its folder, or the nearest one above that is there
            while ! [[ -d $__fvb_p ]]; do
                __fvb_t=$__fvb_p __fvb_p=${__fvb_p%/} __fvb_p=${__fvb_p%/*}/
                if [[ $__fvb_p == "$__fvb_t" ]]; then __fvb_w=folder; return 1; fi
            done
            if ! fv.bookmarks._own "$__fvb_p"; then return 1; fi
        fi
        __fvb_w=folder
        if ! [[ -d $__fvb_d ]]; then
            if ! [ "$__fvb_f" = "$_file" ] || ! ( umask 077; exec mkdir -p -- "$__fvb_d" ) >/dev/null 2>&1; then return 1; fi
        fi
        if ! [[ -w $__fvb_d && -x $__fvb_d ]]; then return 1; fi
        # (not made of the file's name: that may be as long as a name can be)
        __fvb_w=write __fvb_t=$__fvb_d.bookmarks.tmp.$BASHPID.$RANDOM
        if ! ( umask 077; set -C; : > "$__fvb_t" ) 2>/dev/null; then return 1; fi
        if ! fv.bookmarks._replace "$@"; then
            command rm -f -- "$__fvb_t" 2>/dev/null
            return 1
        fi
    fi
    _state=ok
    fv.bookmarks._seen "$__fvb_x"
}
# _replace [force] — the text __fvb_x into the new file __fvb_t, then that one in
# the place of __fvb_f
fv.bookmarks._replace() {
    if [[ -e $__fvb_f ]]; then command cp -p -- "$__fvb_f" "$__fvb_t" 2>/dev/null || return 1; fi
    if [[ $__FV_BK_FAILW == short ]]; then printf '%s' "${__fvb_x:0:${#__fvb_x} / 2}" >| "$__fvb_t"
    elif [[ -n $__FV_BK_FAILW ]] || ! { printf '%s' "$__fvb_x" >| "$__fvb_t"; } 2>/dev/null; then return 1; fi
    { mapfile __fvb_r < "$__fvb_t"; } 2>/dev/null || return 1
    printf -v __fvb_y '%s' "${__fvb_r[@]}"
    [ "$__fvb_x" = "$__fvb_y" ] || return 1
    # (cp and the write took their time: the file once more, just before the rename)
    fv.bookmarks._check "$@" || return 1
    __fvb_w=write
    if [[ -n $__FV_BK_FAILMV || -L $__fvb_f || -e $__fvb_f && ! -f $__fvb_f ]]; then return 1; fi
    command mv -f -- "$__fvb_t" "$__fvb_f" 2>/dev/null || return 1
    if [[ -f $__fvb_f ]]; then return 0; fi
    # (a folder came in between, and mv has put the file into it)
    command rm -f -- "$__fvb_f/${__fvb_t##*/}" 2>/dev/null
    return 1
}
fv.bookmarks._save() {
    if (( $# > 1 )) || [[ ${1-force} != force ]]; then fv.bookmarks._bad Save "only 'force' may follow"; return; fi
    local __fvb_w
    if ! fv.bookmarks._write "$@"; then fv.bookmarks._no "$__fvb_w"; return; fi
    __fvb_why=none dirty=0
}

# ---- the records ------------------------------------------------------------
# _abs PATH — rc 0: an absolute path (`C:/x` on the Windows runtimes only)
fv.bookmarks._abs() { [[ $1 == /* || ( $OSTYPE == cygwin* || $OSTYPE == msys* ) && $1 == [A-Za-z]:[/\\]* ]]; }

fv.bookmarks._create() {
    if (( $# < 1 || $# > 2 )) || [[ ${2-readonly} != readonly ]]; then fv.bookmarks._bad Create "FILE [readonly]"; return; fi
    local __fvb_f=$1
    if [[ -n $__fvb_f ]]; then
        if [[ $OSTYPE == cygwin* || $OSTYPE == msys* ]]; then __fvb_f=${__fvb_f//\\//}; fi
        # (absolute: a later cd does not lead to another file)
        if ! fv.bookmarks._abs "$__fvb_f"; then __fvb_f=${PWD%/}/$__fvb_f; fi
    fi
    _file=$__fvb_f _ro=${2-}
}
# _index TEXT MAX — the caller's __fvb_i = TEXT as a number, 0 to MAX; else rc 1
fv.bookmarks._index() {
    if [[ -z $1 || $1 == *[!0123456789]* || ${#1} -gt 9 ]]; then return 1; fi
    __fvb_i=$(( 10#$1 ))
    (( __fvb_i <= $2 ))
}
# _block I — the caller's __fvb_e = the index after record I and all it holds,
# __fvb_h = the levels of submenus in that
fv.bookmarks._block() {
    local __fvb_d=0
    __fvb_e=$1 __fvb_h=0
    while :; do
        case ${__fvb_K[__fvb_e]} in
            sub) __fvb_d=$(( __fvb_d + 1 )); if (( __fvb_d > __fvb_h )); then __fvb_h=$__fvb_d; fi ;;
            end) __fvb_d=$(( __fvb_d - 1 )) ;;
        esac
        __fvb_e=$(( __fvb_e + 1 ))
        if (( __fvb_d <= 0 )); then return 0; fi
    done
}
# _depth I — the caller's __fvb_d = the submenus around position I
fv.bookmarks._depth() {
    local __fvb_j
    __fvb_d=0
    for (( __fvb_j = 0; __fvb_j < $1; __fvb_j++ )); do
        case ${__fvb_K[__fvb_j]} in
            sub) __fvb_d=$(( __fvb_d + 1 )) ;;
            end) __fvb_d=$(( __fvb_d - 1 )) ;;
        esac
    done
}
# _fits TITLE VALUE — rc 0: both make lines that _read takes
fv.bookmarks._fits() {
    fv.bookmarks._enc "$1"
    if fv.bookmarks._long "item=$REPLY"; then return 1; fi
    fv.bookmarks._enc "$2"
    ! fv.bookmarks._long "value=$REPLY"
}
# _turn A B C — the records A..B-1 and B..C-1 change places
fv.bookmarks._turn() {
    local __fvb_q
    for __fvb_q in k t l v b a; do
        local -n __fvb_z=${__inst__}_bk_$__fvb_q
        __fvb_z=("${__fvb_z[@]:0:$1}" "${__fvb_z[@]:$2:$3 - $2}" "${__fvb_z[@]:$1:$2 - $1}" "${__fvb_z[@]:$3}")
    done
}
# _put I KIND TITLE LETTER VALUE — a new record at I
fv.bookmarks._put() {
    local __fvb_q=${#__fvb_K[@]}
    __fvb_K[__fvb_q]=$2 __fvb_T[__fvb_q]=$3 __fvb_L[__fvb_q]=$4 __fvb_V[__fvb_q]=$5 __fvb_B[__fvb_q]='' __fvb_A[__fvb_q]=''
    if (( $1 < __fvb_q )); then fv.bookmarks._turn "$1" "$__fvb_q" "$(( __fvb_q + 1 ))"; fi
}

fv.bookmarks._insert() {
    local __fvb_i __fvb_d=0 __fvb_n=${#__fvb_K[@]} __fvb_m=1
    if (( $# < 2 || $# > 5 )); then fv.bookmarks._bad Insert 'wrong argument count'; return; fi
    if ! fv.bookmarks._index "$1" "$__fvb_n"; then fv.bookmarks._bad Insert "no position '$1'"; return; fi
    case $2:${3:+t}${4:+l}${5:+v} in
        item:*|sub:|sub:t|sub:l|sub:tl|line:) ;;
        *) fv.bookmarks._bad Insert "not a record: '$2' with these fields"; return ;;
    esac
    if ! fv.bookmarks._letter "${4-}"; then fv.bookmarks._bad Insert "not a letter: '$4'"; return; fi
    if [[ $2 == sub ]]; then __fvb_m=2; fv.bookmarks._depth "$__fvb_i"; fi
    if (( __fvb_n + __fvb_m > __FV_BK_MAX || __fvb_d >= __FV_BK_LEVELS )); then fv.bookmarks._no full; return; fi
    if ! fv.bookmarks._fits "${3-}" "${5-}"; then fv.bookmarks._no toolong; return; fi
    fv.bookmarks._put "$__fvb_i" "$2" "${3-}" "${4-}" "${5-}"
    if [[ $2 == sub ]]; then fv.bookmarks._put "$(( __fvb_i + 1 ))" end '' '' ''; fi
    __fvb_why=none dirty=1
}
fv.bookmarks._change() {
    local __fvb_i
    if (( $# != 4 )); then fv.bookmarks._bad Change 'wrong argument count'; return; fi
    if ! fv.bookmarks._index "$1" "$(( ${#__fvb_K[@]} - 1 ))"; then fv.bookmarks._bad Change "no record '$1'"; return; fi
    case ${__fvb_K[__fvb_i]}:${4:+v} in
        item:*|sub:) ;;
        *) fv.bookmarks._bad Change "record $1 (${__fvb_K[__fvb_i]}) has no such field"; return ;;
    esac
    if ! fv.bookmarks._letter "$3"; then fv.bookmarks._bad Change "not a letter: '$3'"; return; fi
    if ! fv.bookmarks._fits "$2" "$4"; then fv.bookmarks._no toolong; return; fi
    __fvb_why=none
    if [ "$2" = "${__fvb_T[__fvb_i]}" ] && [ "$3" = "${__fvb_L[__fvb_i]}" ] && [ "$4" = "${__fvb_V[__fvb_i]}" ]; then return 0; fi
    __fvb_T[__fvb_i]=$2 __fvb_L[__fvb_i]=$3 __fvb_V[__fvb_i]=$4 dirty=1
}
# (an `end` is not removed or moved alone: rc 2)
fv.bookmarks._remove() {
    local __fvb_i __fvb_e __fvb_h __fvb_q
    if (( $# != 1 )) || ! fv.bookmarks._index "$1" "$(( ${#__fvb_K[@]} - 1 ))" || [[ ${__fvb_K[__fvb_i]} == end ]]; then
        fv.bookmarks._bad Remove "no record '${1-}'"
        return
    fi
    fv.bookmarks._block "$__fvb_i"
    for __fvb_q in k t l v b a; do
        local -n __fvb_z=${__inst__}_bk_$__fvb_q
        __fvb_z=("${__fvb_z[@]:0:__fvb_i}" "${__fvb_z[@]:__fvb_e}")
    done
    __fvb_why=none dirty=1
}
# (each step is a change of places with one neighbour, whatever that is: past a
# `sub` or an `end` line the record is on another level)
fv.bookmarks._move() {
    local __fvb_i __fvb_e __fvb_h __fvb_d
    if (( $# != 2 )) || [[ $2 != 1 && $2 != -1 ]] || ! fv.bookmarks._index "$1" "$(( ${#__fvb_K[@]} - 1 ))" \
        || [[ ${__fvb_K[__fvb_i]} == end ]]; then
        fv.bookmarks._bad Move "no record '${1-}', or not -1 or 1"
        return
    fi
    fv.bookmarks._block "$__fvb_i"
    if (( $2 == 1 ? __fvb_e >= ${#__fvb_K[@]} : __fvb_i == 0 )); then fv.bookmarks._no none; return; fi
    # (into a submenu: from above by its `sub`, from below by its `end`)
    if (( __fvb_h )) && [[ $2 == 1 && ${__fvb_K[__fvb_e]} == sub || $2 == -1 && ${__fvb_K[__fvb_i - 1]} == end ]]; then
        fv.bookmarks._depth "$__fvb_i"
        if (( __fvb_d + 1 + __fvb_h > __FV_BK_LEVELS )); then fv.bookmarks._no full; return; fi
    fi
    if [[ $2 == 1 ]]; then fv.bookmarks._turn "$__fvb_i" "$__fvb_e" "$(( __fvb_e + 1 ))"
    else fv.bookmarks._turn "$(( __fvb_i - 1 ))" "$__fvb_i" "$__fvb_e"; fi
    __fvb_why=none dirty=1
}
fv.bookmarks._add() {
    local __fvb_i=0 __fvb_e __fvb_h __fvb_o=$_raw __fvb_os=$_state
    if (( $# < 2 || $# > 4 )) || [[ -z $1 || $# == 4 && ( -z $4 || $4 == *[!0123456789]* ) ]]; then
        fv.bookmarks._bad Add 'VALUE TITLE [LETTER [SUB]]'
        return
    fi
    if ! fv.bookmarks._letter "${3-}"; then fv.bookmarks._bad Add "not a letter: '$3'"; return; fi
    if ! fv.bookmarks._fits "$2" "$1"; then fv.bookmarks._no toolong; return; fi
    if [[ $dirty != 1 ]]; then
        # (a read that fails leaves the list as it is: Save says why it is not written)
        fv.bookmarks._load
        # SUB is an index of the list the caller has seen
        if (( $# == 4 )) && [[ -n $__fvb_os ]] && ! [ "$__fvb_os$__fvb_o" = "$_state$_raw" ]; then fv.bookmarks._no changed; return; fi
    fi
    __fvb_e=${#__fvb_K[@]}
    if (( $# == 4 )); then
        if ! fv.bookmarks._index "$4" "$(( __fvb_e - 1 ))" || [[ ${__fvb_K[__fvb_i]} != sub ]]; then fv.bookmarks._bad Add "no submenu '$4'"; return; fi
        fv.bookmarks._block "$__fvb_i"
        __fvb_e=$(( __fvb_e - 1 ))
    fi
    fv.bookmarks._insert "$__fvb_e" item "$2" "${3-}" "$1" && fv.bookmarks._save
}
# (refused too: LC_ALL, local in _do, and the records of any instance;
# after _list only the caller's array and RESULT are changed)
fv.bookmarks._list() {
    if (( $# != 1 )) || ! kk._outName "$1" __fvb_ || [[ $1 == LC_ALL || $1 == *_bk_[ktlvba] ]]; then fv.bookmarks._bad List "bad array name '${1-}'"; return; fi
    local -n __fvb_out=$1
    # (an associative, readonly, integer ... variable cannot take the texts)
    if [[ ${__fvb_out@a} == *[!axt]* ]]; then fv.bookmarks._bad List "'$1' cannot take the list"; return; fi
    local __fvb_i __fvb_j=0
    __fvb_out=()
    for (( __fvb_i = 0; __fvb_i < ${#__fvb_K[@]}; __fvb_i++, __fvb_j += 4 )); do
        __fvb_out[__fvb_j]=${__fvb_K[__fvb_i]} __fvb_out[__fvb_j + 1]=''
        # (a text after `line=` or `end=` is kept, but it is no title)
        if [[ ${__fvb_K[__fvb_i]} == item || ${__fvb_K[__fvb_i]} == sub ]]; then __fvb_out[__fvb_j + 1]=${__fvb_T[__fvb_i]}; fi
        __fvb_out[__fvb_j + 2]=${__fvb_L[__fvb_i]} __fvb_out[__fvb_j + 3]=${__fvb_V[__fvb_i]}
    done
    __fvb_why=none RESULT=${#__fvb_K[@]}
}
