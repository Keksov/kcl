#!/usr/bin/env bash
[[ ${__KK_UNITS[@]@a} == A* ]] || source "${BASH_SOURCE%fv.bookmarks.sh}../../kbool.sh" || return
kk.unit fv.bookmarks || return $__kk_unit_rc

# fv.bookmarks — TBookmarks: a list of bookmarks with submenus and separators,
# the file it is kept in, and the menu that shows it (plan
# kcl/docs/dev/fm/bookmarks/PLAN.md) with the box that adds a bookmark
# and the one that changes the list. API, keys, file format, limits: README.md.
#
#   TBookmarks.new B FILE [readonly]     FILE '' = this session only
#   B.Load                               the file into memory
#   B.Save [force]                       memory into the file
#   B.Add VALUE TITLE [LETTER [SUB]]     Load, an item more, Save
#   B.Insert INDEX KIND [TITLE [LETTER [VALUE]]]   KIND: item sub line
#   B.Change INDEX TITLE LETTER VALUE    B.Remove INDEX    B.Move INDEX -1|1
#   B.List ARRAY                         kind title letter value of each record
#   B.Execute OWNER X Y [VALUE TITLE]    the menu; RESULT = the chosen value
#   B.reason  B.dirty  B.noun            fields
#
# rc 0 done; 1 refused or failed, `reason` says why; 2 a malformed call.
# Nothing is printed, nothing of the file is run or expanded.
#
# The records of instance I are six arrays, one element a record:
#   I_bk_k kind   I_bk_t title   I_bk_l letter   I_bk_v value
#   I_bk_b the unknown lines before it, I_bk_a the unknown KEY= lines after its
#          own (whole lines, each with its LF)
# Every member but Execute (see "the menu" below) runs its work through
# fv.bookmarks._do, which gives the helpers these arrays, the C locale and calm
# shell options; the helpers read the fields and each other's `__fvb_*` through
# bash's dynamic scope.

kk.uses kklass_pascal fv.views fv.menus fv.dialogs || return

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
        nofields func Execute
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
# (nofields: the program's code runs inside, its own `dirty` is not ours)
TBookmarks.Execute() { fv.bookmarks._execute "$@" || { set -- "$?"; kk._return ''; return "$1"; }; }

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

# ---- the menu ---------------------------------------------------------------
# Execute shows a level (the top one, or a submenu) as a TMenuPopup of its own,
# inserted into OWNER; the levels it was opened from stay on the screen. The
# records are copied before the first popup: the program's code runs while the
# menu is open (its event source, Idle) and may change or free the instance.
# That code runs in the caller's locale and options, so nothing here runs in
# fv.bookmarks._do but the copy.
#
# Locals of _execute / _menu that the helpers and the event source below share:
#   __fvb_mk mt ml mv     the records: kind title letter value
#   __fvb_o ow oh         OWNER, its width and height
#   __fvb_new             1: there is an `Add this ...`;  __fvb_noun its noun
#   __fvb_n               the level that is open, from 1
#   __fvb_la lp ln lx ly  per level: its first record, its page, its popup, the
#                         corner it was asked for
#   __fvb_e               the records level n shows (_level); page p of it is
#   __fvb_pa __fvb_pz     e[pa[p]] .. e[pz[p] - 1]
#   __fvb_act             what the event source has decided: '' nothing (the
#                         popup's own answer counts), all (close everything),
#                         to2 (back to level 2), or a command of an item
#   __fvb_dr              1: a press was dropped, and all of the mouse goes until the next one
# An item's command: cmBk7 = record 7; cmBkNext cmBkPrev cmBkAdd cmBkEdit cmBkNone

# _snap — the caller's __fvb_mk mt ml mv = the records
fv.bookmarks._snap() {
    __fvb_mk=("${__fvb_K[@]}") __fvb_mt=("${__fvb_T[@]}") __fvb_ml=("${__fvb_L[@]}") __fvb_mv=("${__fvb_V[@]}")
}
fv.bookmarks._execute() {
    local -n __fvb_dt=${__inst__}_data
    local __fvb_o=${1-} __fvb_x __fvb_act='' __fvb_new=0 __fvb_noun __fvb_ow __fvb_oh
    local -a __fvb_mk=() __fvb_mt=() __fvb_ml=() __fvb_mv=()
    if (( $# != 3 && $# != 5 )); then fv.bookmarks._do _bad Execute 'OWNER X Y [VALUE TITLE]'; return; fi
    for __fvb_x in "${2#-}" "${3#-}"; do
        if [[ -z $__fvb_x || $__fvb_x == *[!0123456789]* || ${#__fvb_x} -gt 8 ]]; then fv.bookmarks._do _bad Execute 'X Y must be integers'; return; fi
    done
    if [[ -z $__fvb_o || -z ${__FV_VW_LIVE[$__fvb_o]-} || -z ${__FV_VW_GRP[$__fvb_o]-} ]]; then fv.bookmarks._do _bad Execute "'$__fvb_o' is not a group"; return; fi
    if ! [ "$BASHPID" = "$__FV_VW_OWNER" ]; then fv.bookmarks._do _bad Execute 'refused in a subshell: the screen is not its own'; return; fi
    __fvb_dt[reason]=none
    # (a list that cannot be read, or not be written, is shown as it is in memory)
    if [[ ${__fvb_dt[dirty]} != 1 ]]; then "$__inst__.Load" || :; fi
    fv.bookmarks._do _snap
    if [[ -n ${4-} ]]; then __fvb_new=1; fi
    __fvb_noun=${__fvb_dt[noun]} __fvb_x="${__fvb_o}_data[SizeX]" __fvb_ow=${!__fvb_x} __fvb_x="${__fvb_o}_data[SizeY]" __fvb_oh=${!__fvb_x}
    fv.bookmarks._menu "$2" "$3"
    case $__fvb_act in
        cmBkAdd) fv.bookmarks._boxAdd "$4" "$5" || : ;;
        cmBkEdit) fv.bookmarks._boxEdit || : ;;
        cmBk[0-9]*) RESULT=${__fvb_mv[${__fvb_act#cmBk}]}; return 0 ;;
    esac
    return 1
}

# _menu X Y — the levels, until something is chosen (__fvb_act = its command) or
# all is closed (__fvb_act = all); no popup is left
fv.bookmarks._menu() {
    local __fvb_n=1 __fvb_rz=${__FV_VW_RESIZES:-0} __fvb_src __fvb_i __fvb_p __fvb_v __fvb_dr=0
    local -a __fvb_la=(0 0) __fvb_lp=(0 0) __fvb_ln=() __fvb_lx=(0) __fvb_ly=(0) __fvb_e=() __fvb_pa=() __fvb_pz=()
    __fvb_lx[1]=$((10#${1#-})) __fvb_ly[1]=$((10#${2#-}))
    if [[ $1 == -* ]]; then __fvb_lx[1]=0; fi
    if [[ $2 == -* ]]; then __fvb_ly[1]=0; fi
    fv.bookmarks._level
    fv.bookmarks._page first
    while :; do
        # the event source is ours for the run of a popup only
        __fvb_act='' __fvb_src=$__FV_VW_GETEVENT RESULT=cmCancel
        __FV_VW_GETEVENT=fv.bookmarks._getEvent
        fv.views.execView "$__fvb_o" "${__fvb_ln[__fvb_n]}" || __fvb_act=all
        if [ "$__FV_VW_GETEVENT" = fv.bookmarks._getEvent ]; then __FV_VW_GETEVENT=$__fvb_src; fi
        if [[ -z $__fvb_act ]]; then __fvb_act=$RESULT; fi
        # (the program has freed the popup, maybe with its owner. At the end of input execView
        # answers cmCancel for each level at once)
        if [[ -z ${__FV_VW_LIVE[${__fvb_ln[__fvb_n]:-.}]-} ]]; then __fvb_act=all; fi
        case $__fvb_act in
            cmCancel|cmBkNone)
                if (( __fvb_n == 1 )); then __fvb_act=all; break; fi
                fv.bookmarks._close "$(( __fvb_n - 1 ))" ;;
            to*) fv.bookmarks._close "${__fvb_act#to}" ;;
            cmBkNext) __fvb_lp[__fvb_n]=$(( __fvb_lp[__fvb_n] + 1 )); fv.bookmarks._page first ;;
            cmBkPrev) __fvb_lp[__fvb_n]=$(( __fvb_lp[__fvb_n] - 1 )); fv.bookmarks._page last ;;
            cmBk[0-9]*)
                __fvb_i=${__fvb_act#cmBk}
                if [[ ${__fvb_mk[__fvb_i]} == item ]]; then break; fi
                # a submenu: beside its item, which stays highlighted; the frames meet
                fv.views.lockScreenUpdate
                fv.bookmarks._goto "$__fvb_i"
                __fvb_v=${__fvb_ln[__fvb_n]}
                local -n __fvb_vd=${__fvb_v}_data
                __fvb_p=$(( __fvb_vd[OriginX] + __fvb_vd[SizeX] - 1 )) __fvb_v=$(( __fvb_vd[OriginY] + __fvb_vd[Current] ))
                __fvb_n=$(( __fvb_n + 1 ))
                __fvb_la[__fvb_n]=$(( __fvb_i + 1 )) __fvb_lp[__fvb_n]=0 __fvb_ln[__fvb_n]=''
                __fvb_lx[__fvb_n]=$__fvb_p __fvb_ly[__fvb_n]=$__fvb_v
                fv.bookmarks._level
                fv.bookmarks._page first
                fv.views.unlockScreenUpdate ;;
            *) break ;;
        esac
    done
    fv.bookmarks._close 0
}
# _close N — the levels above N are closed, N is the one that is open
fv.bookmarks._close() {
    fv.views.lockScreenUpdate
    while (( __fvb_n > $1 )); do
        fv.bookmarks._drop "${__fvb_ln[__fvb_n]}"
        __fvb_ln[__fvb_n]='' __fvb_n=$(( __fvb_n - 1 ))
    done
    if (( __fvb_n )); then
        fv.bookmarks._level
        fv.bookmarks._light "${__fvb_ln[__fvb_n]}"
    fi
    fv.views.unlockScreenUpdate
}
# (kklass's .new and .delete with a default IFS)
fv.bookmarks._drop() {
    local IFS=$' \t\n'
    if [[ -n $1 && -n ${__FV_VW_LIVE[$1]-} ]]; then "$1.delete" || :; fi
}
# _light POPUP [ROW] — the highlight of a popup that does not run on ROW, or
# where it was (fv.menus takes it off after each run, and begins the next one
# at the menu's Default)
fv.bookmarks._light() {
    if [[ -z ${__FV_VW_LIVE[$1]-} ]]; then return 0; fi
    local -n __fvb_df=${1}_mdef __fvb_vd=${1}_data
    if (( $# > 1 )); then __fvb_df[0]=$2; fi
    __fvb_vd[Current]=${__fvb_df[0]}
    fv.views.drawView "$1" || :
}
# _goto I — level n shows the page with record I, which is highlighted
fv.bookmarks._goto() {
    local __fvb_p __fvb_j
    for (( __fvb_p = 0; __fvb_p < ${#__fvb_pa[@]}; __fvb_p++ )); do
        for (( __fvb_j = __fvb_pa[__fvb_p]; __fvb_j < __fvb_pz[__fvb_p]; __fvb_j++ )); do
            if (( __fvb_e[__fvb_j] == $1 )); then break 2; fi
        done
    done
    if (( __fvb_p != __fvb_lp[__fvb_n] )); then __fvb_lp[__fvb_n]=$__fvb_p; fv.bookmarks._page "$1"; return; fi
    # (on page 1 and later `Back...` is the first row)
    fv.bookmarks._light "${__fvb_ln[__fvb_n]}" "$(( __fvb_j - __fvb_pa[__fvb_p] + (__fvb_p > 0) ))"
}

# _level — __fvb_e, __fvb_pa, __fvb_pz of level n: its records without the items
# that have no value and the separators that part nothing; cut into pages
fv.bookmarks._level() {
    local __fvb_i=${__fvb_la[__fvb_n]} __fvb_c=${#__fvb_mk[@]} __fvb_d=0 __fvb_s='' __fvb_r __fvb_f=0 __fvb_z __fvb_p=0
    __fvb_e=() __fvb_pa=() __fvb_pz=()
    for (( ; __fvb_i < __fvb_c; __fvb_i++ )); do
        case ${__fvb_mk[__fvb_i]} in
            end) if (( __fvb_d == 0 )); then break; fi
                __fvb_d=$(( __fvb_d - 1 )); continue ;;
            sub) __fvb_d=$(( __fvb_d + 1 ))
                if (( __fvb_d > 1 )); then continue; fi ;;
            item) if (( __fvb_d )) || [[ -z ${__fvb_mv[__fvb_i]} ]]; then continue; fi ;;
            line) if (( __fvb_d == 0 && ${#__fvb_e[@]} )); then __fvb_s=$__fvb_i; fi
                continue ;;
        esac
        # (a separator is taken only before something, and after something)
        if [[ -n $__fvb_s ]]; then __fvb_e+=("$__fvb_s") __fvb_s=''; fi
        __fvb_e+=("$__fvb_i")
    done
    # r: the rows inside the frame; f: the fixed items and the line above them
    __fvb_c=${#__fvb_e[@]} __fvb_r=$(( __fvb_oh - 2 )) __fvb_i=0
    if (( __fvb_n == 1 )); then __fvb_f=$(( 1 + __fvb_new + (__fvb_c > 0) )); fi
    if (( __fvb_c + __fvb_f <= __fvb_r )); then __fvb_pa=(0) __fvb_pz=("$__fvb_c"); return 0; fi
    while :; do
        # the room without `Back...`, or without the fixed items; then without `More...`
        if (( __fvb_p )); then __fvb_z=$(( __fvb_r - 1 )); else __fvb_z=$(( __fvb_r - __fvb_f )); fi
        __fvb_pa[__fvb_p]=$__fvb_i __fvb_pz[__fvb_p]=$__fvb_c
        if (( __fvb_c - __fvb_i <= __fvb_z )); then return 0; fi
        __fvb_z=$(( __fvb_z > 1 ? __fvb_i + __fvb_z - 1 : __fvb_i + 1 ))
        if (( __fvb_z >= __fvb_c )); then return 0; fi
        # (a separator at the end of a page, or at the top of the next one, is left out)
        __fvb_pz[__fvb_p]=$__fvb_z __fvb_i=$__fvb_z
        if [[ ${__fvb_mk[__fvb_e[__fvb_z - 1]]} == line ]]; then __fvb_pz[__fvb_p]=$(( __fvb_z - 1 )); fi
        if [[ ${__fvb_mk[__fvb_e[__fvb_z]]} == line ]]; then __fvb_i=$(( __fvb_z + 1 )); fi
        __fvb_p=$(( __fvb_p + 1 ))
    done
}
# _page first|last|I — level n's popup, anew, with page lp[n]; the highlight on its
# first or last bookmark or on record I
fv.bookmarks._page() {
    local __fvb_p=${__fvb_lp[__fvb_n]} __fvb_j __fvb_i __fvb_m __fvb_h=0 __fvb_r=0 __fvb_q=$__fvb_n __fvb_w IFS=$' \t\n' REPLY
    local -a __fvb_it=()
    fv.views.lockScreenUpdate
    if (( __fvb_p )); then __fvb_it=(item '   Back...' PgUp kbPgUp cmBkPrev 0) __fvb_r=1; fi
    if [[ $1 != last ]]; then __fvb_h=$__fvb_r; fi
    for (( __fvb_j = __fvb_pa[__fvb_p]; __fvb_j < __fvb_pz[__fvb_p]; __fvb_j++, __fvb_r++ )); do
        __fvb_i=${__fvb_e[__fvb_j]} __fvb_m=''
        if [[ ${__fvb_mk[__fvb_i]} == line ]]; then __fvb_it+=(line); continue; fi
        if [[ ${__fvb_mk[__fvb_i]} == sub ]]; then __fvb_m='>'; fi
        if [[ $1 == last || $1 == "$__fvb_i" ]]; then __fvb_h=$__fvb_r; fi
        fv.bookmarks._label "$__fvb_i"
        __fvb_it+=(item "$REPLY" "$__fvb_m" '' "cmBk$__fvb_i" 0)
    done
    if (( __fvb_p + 1 < ${#__fvb_pa[@]} )); then __fvb_it+=(item '   More...' PgDn kbPgDn cmBkNext 0); fi
    if (( __fvb_n == 1 && __fvb_p == 0 )); then
        if (( __fvb_r )); then __fvb_it+=(line); fi
        if (( __fvb_new )); then
            # (28: the frame, the words, `Ins`)
            fv.bookmarks._cells "$__fvb_noun" "$(( __fvb_ow - 28 ))"
            __fvb_it+=(item "   Add this ${REPLY//'~'/'~~'}..." Ins kbIns cmBkAdd 0)
        fi
        __fvb_it+=(item '   Edit the list...' F4 kbF4 cmBkEdit 0)
    fi
    # (a submenu with nothing to show)
    if (( ${#__fvb_it[@]} == 0 )); then __fvb_it=(item '   (empty)' '' '' cmBkNone 0); fi
    fv.bookmarks._drop "${__fvb_ln[__fvb_n]-}"
    # (a free name: the program may run another menu while this one is open)
    while [[ -n ${__FV_VW_LIVE[${__fvb_o}__fvbk$__fvb_q]-} ]]; do __fvb_q=$(( __fvb_q + 1 )); done
    __fvb_ln[__fvb_n]=''
    # (TMenuBox makes itself as large as its items, and moves left and up to fit)
    if fv.views._newReserved "$__fvb_o" "bk$__fvb_q" TMenuPopup "${__fvb_lx[__fvb_n]}" "${__fvb_ly[__fvb_n]}" "$__fvb_ow" "$__fvb_oh" "${__fvb_it[@]}"; then
        __fvb_ln[__fvb_n]=$RESULT
        fv.bookmarks._light "$RESULT" "$__fvb_h"
        fv.views.insert "$__fvb_o" "${__fvb_ln[__fvb_n]}" || :
    fi
    fv.views.unlockScreenUpdate
}
# _label I — REPLY = the text of record I's item: a column for the letter, then the
# title (without one the value), cut so that the widest one fills the owner
fv.bookmarks._label() {
    local __fvb_t=${__fvb_mt[$1]} __fvb_m=$(( __fvb_ow - 10 )) __fvb_w=0 __fvb_l='' __fvb_b='   '
    if [[ ${__fvb_mk[$1]} == sub ]]; then
        # (4: the column of the `>`)
        __fvb_m=$(( __fvb_m - 4 ))
        if [[ -z $__fvb_t ]]; then __fvb_t='(no name)'; fi
    elif [[ -z $__fvb_t ]]; then __fvb_t=${__fvb_mv[$1]}; fi
    if [[ -n ${__fvb_ml[$1]} ]]; then fv.bookmarks._cells "${__fvb_ml[$1]}" 2; __fvb_l="~$REPLY~"; fi
    __fvb_b=${__fvb_b:__fvb_w}
    fv.bookmarks._cells "$__fvb_t" "$__fvb_m"
    REPLY=$__fvb_l$__fvb_b${REPLY//'~'/'~~'}
}
# _cells TEXT W — REPLY = TEXT safe to show, in W cells at most (at least 1): one
# too wide has `…` in the middle; the caller's __fvb_w = its cells. (fv.video.clusters
# takes no array named __fv*)
fv.bookmarks._cells() {
    local __fvb_m=$(( $2 < 1 ? 1 : $2 )) __fvb_c __fvb_i __fvb_j IFS=''
    local -a __bkc_l=() __bkc_c=() __bkc_y=() __bkc_z=()
    fv.bookmarks._plain "$1"
    if [[ $REPLY != *[![:ascii:]]* ]]; then
        __fvb_w=${#REPLY}
        if (( __fvb_w > __fvb_m )); then
            __fvb_c=$(( __fvb_m / 2 )) __fvb_j=$(( __fvb_w - (__fvb_m - 1 - __fvb_m / 2) )) __fvb_w=$__fvb_m
            REPLY=${REPLY:0:__fvb_c}…${REPLY:__fvb_j}
        fi
        return 0
    fi
    fv.video.clusters "$REPLY" __bkc_l __bkc_c || return 0
    # (a first character that has no cell of its own would join the blank before it)
    if fv.video.clusters " ${__bkc_l[0]}" __bkc_y __bkc_z && (( ${#__bkc_y[@]} == 1 )); then __bkc_l[0]='?' __bkc_c[0]=1; fi
    __fvb_w=0
    for __fvb_c in "${__bkc_c[@]}"; do __fvb_w=$(( __fvb_w + __fvb_c )); done
    if (( __fvb_w <= __fvb_m )); then REPLY="${__bkc_l[*]}"; return 0; fi
    __fvb_c=0 __fvb_i=0 __fvb_j=${#__bkc_l[@]} __fvb_w=1
    while (( __fvb_c + __bkc_c[__fvb_i] <= __fvb_m / 2 )); do __fvb_c=$(( __fvb_c + __bkc_c[__fvb_i] )) __fvb_i=$(( __fvb_i + 1 )); done
    __fvb_w=$(( __fvb_c + 1 ))
    while (( __fvb_w + __bkc_c[__fvb_j - 1] <= __fvb_m )); do __fvb_j=$(( __fvb_j - 1 )) __fvb_w=$(( __fvb_w + __bkc_c[__fvb_j] )); done
    REPLY="${__bkc_l[*]:0:__fvb_i}…${__bkc_l[*]:__fvb_j}"
}
# _plain TEXT — REPLY = TEXT with `?` for the format characters a terminal gives no
# cell or lets turn the line round (as kfm shows names): U+061C, 200B-200F, 2028-202E,
# 2060-2069, FEFF, and F000-F0FF, Cygwin's stand-ins. By bytes, which bash does in a
# readonly UTF-8 LC_ALL too: the patterns are no whole characters. (A control
# character is a `?` in all that fv.video draws.) A very long text loses its
# middle first, which no screen shows
fv.bookmarks._plain() {
    [[ ${LC_ALL[@]@a} == *r* ]] || local LC_ALL=C
    REPLY=$1
    if (( ${#REPLY} > 8000 )); then REPLY=${REPLY:0:4000}${REPLY: -4000}; fi
    REPLY=${REPLY//$'\xd8\x9c'/'?'}
    if [[ $REPLY == *[$'\xe2\xef']* ]]; then
        REPLY=${REPLY//$'\xe2\x80'[$'\x8b'-$'\x8f'$'\xa8'-$'\xae']/'?'}
        REPLY=${REPLY//$'\xe2\x81'[$'\xa0'-$'\xa9']/'?'}
        REPLY=${REPLY//$'\xef'[$'\x80'-$'\x83'][$'\x80'-$'\xbf']/'?'}
        REPLY=${REPLY//$'\xef\xbb\xbf'/'?'}
    fi
}

# _getEvent [TIMEOUT] — the event source while a popup runs: the old one's event;
# one that this menu takes in its own way becomes an Esc, which ends the popup, and
# __fvb_act says what is meant. While the old source runs it is in its place: a box
# that the program opens there gets its keys as they are
fv.bookmarks._getEvent() {
    local __fvb_q=0 __fvb_k __fvb_j
    __FV_VW_GETEVENT=$__fvb_src
    "$__fvb_src" "$@" || __fvb_q=$?
    if [ "$__FV_VW_GETEVENT" = "$__fvb_src" ]; then __FV_VW_GETEVENT=fv.bookmarks._getEvent; fi
    if (( __fvb_q )); then return "$__fvb_q"; fi
    __fvb_k=${FV_EV_KEY:-kbNoKey}
    if [ "$FV_EV_WHAT" = evCommand ]; then
        # (a command ends the popup, which puts it back: it is the program's)
        if ! [ "$FV_EV_COMMAND" = cmMenu ]; then __fvb_act=all; fi
        return 0
    elif (( ${__FV_VW_RESIZES:-0} != __fvb_rz )); then __fvb_act=all
    elif (( __fvb_dr )) && [[ $FV_EV_WHAT == evMouse* && $FV_EV_WHAT != evMouseDown ]]; then
        FV_EV_WHAT=evNothing
    elif [ "$FV_EV_WHAT" = evMouseDown ] && (( FV_EV_MOUSE_DOUBLE || FV_EV_MOUSE_TRIPLE )); then
        # (the second half of a double click: the first one has opened a submenu,
        # closed a level or turned a page, so nobody meant what is under the pointer)
        __fvb_dr=1 FV_EV_WHAT=evNothing
    elif [ "$FV_EV_WHAT" = evMouseDown ]; then
        __fvb_dr=0
        for (( __fvb_j = __fvb_n; __fvb_j > 0; __fvb_j-- )); do
            if fv.views.mouseInView "${__fvb_ln[__fvb_j]}" "$FV_EV_MOUSE_X" "$FV_EV_MOUSE_Y"; then break; fi
        done
        if (( __fvb_j == __fvb_n )); then return 0; fi
        # (on a level below: that one gets the click)
        if (( __fvb_j )); then "$__FV_VW_PUTEVENT" || :; __fvb_act=to$__fvb_j; else __fvb_act=all; fi
    elif ! [ "$FV_EV_WHAT" = evKeyDown ]; then return 0
    elif [ "$__fvb_k" = kbF10 ]; then __fvb_act=all
    elif [ "$__fvb_k" = kbIns ] && (( __fvb_new )); then __fvb_act=cmBkAdd
    elif [ "$__fvb_k" = kbF4 ]; then __fvb_act=cmBkEdit
    elif [ "$__fvb_k" = kbCtrlD ]; then
        # (the key that opens the menu in kfm: held down it is no `Right`)
        FV_EV_WHAT=evNothing
    elif [ "$__fvb_k" = kbChar ] || [[ $__fvb_k == kbAlt* ]]; then
        fv.bookmarks._hot
    elif ! [ "$__fvb_k" = kbEsc ] && ! [ "$__fvb_k" = kbCtrlC ]; then
        __fvb_k=${__FV_VW_C2A[$__fvb_k]-$__fvb_k}
        if [ "$__fvb_k" = kbRight ]; then
            # (the highlighted item, when it is a submenu)
            __fvb_k="${__fvb_ln[__fvb_n]}_data[Current]"
            __fvb_k="${__fvb_ln[__fvb_n]}_mcmd[${!__fvb_k}]" __fvb_k=${!__fvb_k-}
            if [[ $__fvb_k == cmBk[0-9]* && ${__fvb_mk[${__fvb_k#cmBk}]-} == sub ]]; then __fvb_act=$__fvb_k; else FV_EV_WHAT=evNothing; fi
        elif ! [ "$__fvb_k" = kbLeft ]; then return 0; fi
    fi
    if ! [ "$FV_EV_WHAT" = evNothing ] || [[ -n $__fvb_act ]]; then
        FV_EV_WHAT=evKeyDown FV_EV_KEY=kbEsc FV_EV_CHAR='' FV_EV_BASE=''
    fi
    RESULT=$FV_EV_WHAT
}
# _hot — a typed character: __fvb_act = the command of the first record of level n
# with that letter, on any page; first as typed, then by the key's place in the
# base layout, as in all fv menus. None: the event is dropped
fv.bookmarks._hot() {
    local __fvb_p __fvb_i
    for __fvb_p in typed base; do
        for __fvb_i in "${__fvb_e[@]}"; do
            if [[ -n ${__fvb_ml[__fvb_i]} ]] && fv.views.hotKeyIs "${__fvb_ml[__fvb_i]}" plain "$__fvb_p"; then __fvb_act=cmBk$__fvb_i; return 0; fi
        done
    done
    FV_EV_WHAT=evNothing
}

# ---- the boxes --------------------------------------------------------------
# They run after the menu is closed, one over the other, each a TBkBox in the
# desktop (without a live one: in OWNER), with the program's own event source.
# In a label or on a button fv.dialogs takes a `~` for the mark of a hot key and
# never draws it, so the user's texts stand in static texts, list rows and titles.
#
# Locals of _boxAdd that the helpers share, beside those of _execute:
#   __fvb_xt xl xv        the fields, as bytes to store: title letter value
#   __fvb_xs              the chosen submenu, an index of __fvb_mk; '' = the top level
#   __fvb_lp              the letter that was proposed
# of _box:
#   __fvb_bd              the box;  __fvb_it il iv is in  its input lines, the name
#                         of the submenu, the note
#   __fvb_bt bl bv        what an input line made of xt xl xv
#   __fvb_nv              the value that the note is right for;  __fvb_me the record itself
# of all who open one:    __fvb_d the box, __fvb_bw its width, __fvb_cu the view that
#                         was current before

# TBkBox: a dialog that ends with any command of ours too, on Ctrl+C, and when the
# program sends a command, which is put back. It keeps to its owner's size:
# BkW x BkH cells, less where there is no room, in the middle. BkPr is 1 when the last key
# or press of this run was a press; the second one of a double click counts only then: the
# first one has opened this box, or closed the one over it, so nobody meant what is
# under the pointer
class TBkBox : TDialog
    public
        var BkW
        var BkH
        var BkPr
        nofields override proc HandleEvent
        nofields override proc CalcBounds
        nofields override proc ChangeBounds
end
TBkBox.HandleEvent() { fv.bookmarks._bxEvent "$this" "$@" || return; }
TBkBox.CalcBounds() { fv.bookmarks._bxBounds "$this" "$@" || return; }
TBkBox.ChangeBounds() { fv.bookmarks._bxChange "$this" "$@" || return; }
build TBkBox || return
__FV_VW_IMPL[TBkBox.HandleEvent]=fv.bookmarks._bxEvent
__FV_VW_IMPL[TBkBox.CalcBounds]=fv.bookmarks._bxBounds
__FV_VW_IMPL[TBkBox.ChangeBounds]=fv.bookmarks._bxChange

fv.bookmarks._bxEvent() {
    local __fvb_c=''
    if [ "$FV_EV_WHAT" = evMouseDown ]; then
        local -n __fvb_pd=${1}_data
        if (( ! FV_EV_MOUSE_DOUBLE && ! FV_EV_MOUSE_TRIPLE )); then __fvb_pd[BkPr]=1
        elif [[ -z ${__fvb_pd[BkPr]-} ]]; then fv.views.clearEvent "$1"; return 0; fi
    elif [ "$FV_EV_WHAT" = evKeyDown ]; then
        local -n __fvb_pd=${1}_data
        __fvb_pd[BkPr]=''
        # (in the list a letter without Alt is no button's: who types a name to find it would
        # delete, move and save)
        if [ "$1" = "${__fvb_lb-}" ] && [ "$FV_EV_KEY" = kbChar ] && ! [ "$FV_EV_CHAR" = ' ' ]; then fv.views.clearEvent "$1"; return 0; fi
    fi
    if [ "$FV_EV_WHAT" = evKeyDown ] && [ "$FV_EV_KEY" = kbCtrlC ]; then __fvb_c=cmCancel
    elif [ "$FV_EV_WHAT" = evCommand ] && [[ $FV_EV_COMMAND == cmBk* ]]; then __fvb_c=$FV_EV_COMMAND
    elif [ "$FV_EV_WHAT" = evBroadcast ] && [ "$FV_EV_COMMAND" = cmListItemSelected ]; then
        # (a double click, or Space)
        __fvb_c=cmOK
        if [ "$1" = "${__fvb_lb-}" ]; then __fvb_c=cmBkChg; fi
    else
        if [ "$FV_EV_WHAT" = evKeyDown ] && [ "$1" = "${__fvb_lb-}" ]; then
            case $FV_EV_KEY in
                kbIns) __fvb_c=cmBkNew ;;
                kbDel) __fvb_c=cmBkDel ;;
                kbCtrlUp) __fvb_c=cmBkUp ;;
                kbCtrlDown) __fvb_c=cmBkDown ;;
            esac
        fi
    fi
    if [[ -z $__fvb_c ]]; then
        fv.dialogs._dlgEvent "$@" || :
        if [[ -z ${__FV_VW_LIVE[$1]-} ]]; then return 0; fi
        if [ "$FV_EV_WHAT" = evCommand ]; then
            # (a paste that no input line wanted is nobody's)
            case $FV_EV_COMMAND in
                cmPaste|cmPasteText|cmMenu|cmResizeApp) ;;
                *) "$__FV_VW_PUTEVENT" || :
                    __fvb_c=cmCancel
                    if [ "$1" = "${__fvb_lb-}" ]; then __fvb_gone=1; fi ;;
            esac
        fi
        if [ "$1" = "${__fvb_bd-}" ]; then fv.bookmarks._note; fi
    fi
    if [[ -z $__fvb_c ]]; then return 0; fi
    fv.views._virt "$1" EndModal "$__fvb_c" || :
    fv.views.clearEvent "$1"
}
# _bxFit W H OWNER — FV_RECT_* = a box of W x H cells in OWNER
fv.bookmarks._bxFit() {
    local -n __fvb_od=${3}_data
    local __fvb_w=$1 __fvb_h=$2
    if (( __fvb_w > __fvb_od[SizeX] )); then __fvb_w=${__fvb_od[SizeX]}; fi
    if (( __fvb_h > __fvb_od[SizeY] )); then __fvb_h=${__fvb_od[SizeY]}; fi
    FV_RECT_AX=$(( (__fvb_od[SizeX] - __fvb_w) / 2 )) FV_RECT_AY=$(( (__fvb_od[SizeY] - __fvb_h) / 2 ))
    FV_RECT_BX=$(( FV_RECT_AX + __fvb_w )) FV_RECT_BY=$(( FV_RECT_AY + __fvb_h ))
}
fv.bookmarks._bxBounds() {
    local -n __fvb_vd=${1}_data
    fv.bookmarks._bxFit "${__fvb_vd[BkW]}" "${__fvb_vd[BkH]}" "${__fvb_vd[Owner]}"
}
# (a list keeps its highlighted row in sight, which TListViewer leaves to its user)
fv.bookmarks._bxChange() {
    fv.views._groupChangeBounds "$@" || return
    if [[ -z ${__FV_VW_LIVE[${1}__fvlist]-} ]]; then return 0; fi
    local -n __fvb_vd=${1}__fvlist_data
    fv.views._lvSetRange "${1}__fvlist" "${__fvb_vd[Range]}" || :
    fv.views._lvFocusNum "${1}__fvlist" "${__fvb_vd[Focused]}" || :
}
# _bxOpen TITLE W H — the caller's __fvb_d = a new box, __fvb_bw, __fvb_cu; the
# screen is held until _bxShow
fv.bookmarks._bxOpen() {
    local __fvb_p=$__fvb_o __fvb_q=0 IFS=$' \t\n'
    if [[ -n ${FV_DESKTOP-} && -n ${__FV_VW_LIVE[$FV_DESKTOP]-} ]]; then __fvb_p=$FV_DESKTOP; fi
    __fvb_d=''
    if [[ -z ${__FV_VW_LIVE[$__fvb_p]-} ]]; then return 1; fi
    __fvb_cu="${__fvb_p}_data[Current]" __fvb_cu=${!__fvb_cu-}
    # (a free name, as for the popups)
    while [[ -n ${__FV_VW_LIVE[${__fvb_p}__fvbkb$__fvb_q]-} ]]; do __fvb_q=$(( __fvb_q + 1 )); done
    fv.bookmarks._bxFit "$2" "$3" "$__fvb_p"
    __fvb_bw=$(( FV_RECT_BX - FV_RECT_AX ))
    fv.bookmarks._line "$1" "$(( __fvb_bw - 12 ))"
    fv.views._newReserved "$__fvb_p" "bkb$__fvb_q" TBkBox "$FV_RECT_AX" "$FV_RECT_AY" "$FV_RECT_BX" "$FV_RECT_BY" "$REPLY" || return 1
    __fvb_d=$RESULT
    local -n __fvb_vd=${__fvb_d}_data
    __fvb_vd[BkW]=$2 __fvb_vd[BkH]=$3
    fv.views.lockScreenUpdate
}
# _bxPut GROW ROLE CLASS AX AY BX BY ARG... — RESULT = a new view in the box
fv.bookmarks._bxPut() {
    local IFS=$' \t\n'
    fv.views._newReserved "$__fvb_d" "${@:2}" || return 0
    local __fvb_v=$RESULT
    local -n __fvb_vd=${__fvb_v}_data
    __fvb_vd[GrowMode]=$1
    fv.views.insert "$__fvb_d" "$__fvb_v" || :
    RESULT=$__fvb_v
}
# _bxShow — the box is put in its owner
fv.bookmarks._bxShow() {
    fv.views.insert "${__fvb_d%__fvbkb*}" "$__fvb_d" || :
    fv.views.unlockScreenUpdate
}
# _bxRun [on] — RESULT = the command that has ended it, cmCancel also for a box that is gone;
# on: the run before goes on, for quick clicks on one button
fv.bookmarks._bxRun() {
    local -n __fvb_vd=${__fvb_d}_data
    if [[ -z ${1-} && -n ${__FV_VW_LIVE[$__fvb_d]-} ]]; then __fvb_vd[BkPr]=''; fi
    fv.views.execView "${__fvb_d%__fvbkb*}" "$__fvb_d" || RESULT=cmCancel
}
# _bxShut — the box is freed; RESULT is kept
fv.bookmarks._bxShut() {
    local __fvb_p=${__fvb_d%__fvbkb*} __fvb_r=$RESULT
    fv.views.lockScreenUpdate
    fv.bookmarks._drop "$__fvb_d"
    if [[ -n $__fvb_cu && -n ${__FV_VW_LIVE[$__fvb_cu]-} && -n ${__FV_VW_LIVE[$__fvb_p]-} ]]; then fv.views._setCurrent "$__fvb_p" "$__fvb_cu"; fi
    fv.views.unlockScreenUpdate
    RESULT=$__fvb_r
}
# _line TEXT W — _cells for one line of a static text (which would break it at a LF or CR,
# and move it at ^B or ^C)
fv.bookmarks._line() {
    local __fvb_w
    fv.bookmarks._cells "$@"
    REPLY=${REPLY//[$'\r\n\x02\x03']/'?'}
}

# _ask TEXT [BUTTON COMMAND]... — a question; without buttons a message with [OK].
# RESULT = the command, cmCancel for Esc and all that ends a box. The last button has the
# focus, so that Enter loses nothing, or the one with a `*` before it. TEXT has 4 rows of 35 cells;
# its own LFs, for fv.dialogs begins a row that it breaks with a blank
fv.bookmarks._ask() {
    local __fvb_d __fvb_bw __fvb_cu __fvb_x=2 __fvb_y=5 __fvb_w=0 __fvb_t=$1 REPLY
    shift
    if (( ! $# )); then set -- 'O~K~' cmOK; fi
    # (the buttons side by side, in a second row what has no room)
    local -a __fvb_bx=() __fvb_by=()
    local __fvb_i __fvb_q=$(( $# - 1 )) __fvb_v
    for (( __fvb_i = 1; __fvb_i < $#; __fvb_i += 2 )); do
        __fvb_w=${!__fvb_i} __fvb_w=${__fvb_w//[~*]} __fvb_w=$(( ${#__fvb_w} + 3 ))
        if (( __fvb_w < 9 )); then __fvb_w=9; fi
        if [[ ${!__fvb_i} == '*'* ]]; then __fvb_q=$__fvb_i; fi
        if (( __fvb_x + __fvb_w > 39 )); then __fvb_x=2 __fvb_y=$(( __fvb_y + 2 )); fi
        __fvb_bx[__fvb_i]=$__fvb_x __fvb_by[__fvb_i]=$__fvb_y __fvb_x=$(( __fvb_x + __fvb_w + 1 )) __fvb_bx[__fvb_i + 1]=$(( __fvb_x - 1 ))
    done
    fv.bookmarks._bxOpen Bookmarks 40 "$(( __fvb_y + 3 ))" || { RESULT=cmCancel; return 0; }
    fv.bookmarks._bxPut 0 text TStaticText 2 1 38 5 "$__fvb_t"
    for (( __fvb_i = 1; __fvb_i < $#; __fvb_i += 2 )); do
        __fvb_w=$FV_BF_NORMAL
        if (( __fvb_i == __fvb_q )); then __fvb_w=$FV_BF_DEFAULT; fi
        __fvb_t=$(( __fvb_i + 1 ))
        fv.bookmarks._bxPut 0 "b$__fvb_i" TButton "${__fvb_bx[__fvb_i]}" "${__fvb_by[__fvb_i]}" "${__fvb_bx[__fvb_i + 1]}" "$(( __fvb_by[__fvb_i] + 2 ))" "${!__fvb_i#'*'}" "${!__fvb_t}" "$__fvb_w"
        if (( __fvb_i == __fvb_q )); then __fvb_v=$RESULT; fi
    done
    fv.views.focus "$__fvb_v" || :
    fv.bookmarks._bxShow
    fv.bookmarks._bxRun
    fv.bookmarks._bxShut
}
# _alive — rc 1: the program has freed the instance meanwhile
fv.bookmarks._alive() { declare -F "$__inst__.Save" >/dev/null; }
# _tell — after a Save that has failed (`reason` says why): asks what may be asked,
# says the rest, until the file is written, or taken, or the user leaves it
fv.bookmarks._tell() {
    local __fvb_t
    while fv.bookmarks._alive; do
        case ${__fvb_dt[reason]} in
            none) return 0 ;;
            changed)
                __fvb_t=$'Another session has changed the\nlist. Write mine drops its changes,\ntaking it drops yours. After Cancel\nyours hold for this session only.'
                # (this session has never had a list from there)
                if [[ -z ${__fvb_dt[_had]} ]]; then __fvb_t=$'The file holds a list that was not\nshown here. Write mine replaces it,\ntaking it drops your changes. After\nCancel they hold for this session.'; fi
                fv.bookmarks._ask "$__fvb_t" '~W~rite mine' cmBkMine '~T~ake the other one' cmBkTake Cancel cmCancel ;;
            missing) fv.bookmarks._ask $'The file with the list is gone.\nAfter Cancel the list is kept for\nthis session only.' \
                '~W~rite mine' cmBkMine Cancel cmCancel ;;
            *)
                case ${__fvb_dt[reason]} in
                    foreign) __fvb_t=$'The file holds something else, no\nlist of bookmarks.' ;;
                    toolong) __fvb_t='The list or its file is too long.' ;;
                    readonly) __fvb_t='The file is read-only.' ;;
                    unreadable) __fvb_t='The file cannot be read.' ;;
                    folder) __fvb_t=$'The folder of the file cannot be\nwritten.' ;;
                    notfile) __fvb_t=$'What stands in the place of the\nfile is no file.'
                        if [[ -z ${__fvb_dt[_file]} ]]; then __fvb_t='There is no file for the list.'; fi ;;
                    *) __fvb_t='The file could not be written.' ;;
                esac
                # (not after `Take the other one`: nothing of one's own is left)
                if [[ ${__fvb_dt[dirty]} == 1 ]]; then __fvb_t+=$'\nYour changes hold for this session\nonly.'; fi
                fv.bookmarks._ask "$__fvb_t"
                return 0 ;;
        esac
        fv.bookmarks._alive || return 0
        case $RESULT in
            cmBkMine) "$__inst__.Save" force || : ;;
            cmBkTake) "$__inst__.Load" || : ;;
            *) return 0 ;;
        esac
    done
}

# _boxAdd VALUE TITLE — `Add this ...`: the box until something is added or it is
# cancelled. A SUB is an index: when the list is another one meanwhile nothing is
# added, and the box comes again with the new list and all that was typed
fv.bookmarks._boxAdd() {
    local __fvb_xv=$1 __fvb_xt=$2 __fvb_xl='' __fvb_xs='' __fvb_lp='' __fvb_q __fvb_c __fvb_t REPLY
    while :; do
        fv.bookmarks._box Add item || return 0
        fv.bookmarks._alive || return 0
        __fvb_t=''
        if [[ -n $__fvb_xs ]] && ! fv.bookmarks._do _same; then __fvb_t=changed
        else
            local -n __fvb_rk=${__inst__}_bk_k
            __fvb_q=${__fvb_dt[dirty]} __fvb_c=${#__fvb_rk[@]}
            if "$__inst__.Add" "$__fvb_xv" "$__fvb_xt" "$__fvb_xl" ${__fvb_xs:+"$__fvb_xs"}; then return 0; fi
            # added, but not written?
            if [[ ${__fvb_dt[dirty]} == 1 ]] && (( __fvb_q != 1 || ${#__fvb_rk[@]} > __fvb_c )); then fv.bookmarks._tell; return 0; fi
            __fvb_t=${__fvb_dt[reason]}
        fi
        case $__fvb_t in
            changed) __fvb_xs=''
                fv.bookmarks._ask $'The list is another one meanwhile.\nNothing is added yet: choose the\nsubmenu again.' ;;
            full) fv.bookmarks._full ;;
            *) fv.bookmarks._toolong ;;
        esac
        fv.bookmarks._alive || return 0
        fv.bookmarks._do _snap
    done
}
fv.bookmarks._full() { fv.bookmarks._ask "The list is full: $__FV_BK_MAX records."; }
fv.bookmarks._toolong() { fv.bookmarks._ask $'The title or the text below it is\ntoo long.'; }
# _same — rc 0: the records are still those of _snap
fv.bookmarks._same() {
    local __fvb_i
    if (( ${#__fvb_mk[@]} != ${#__fvb_K[@]} )); then return 1; fi
    for (( __fvb_i = 0; __fvb_i < ${#__fvb_K[@]}; __fvb_i++ )); do
        if ! [ "${__fvb_mk[__fvb_i]}" = "${__fvb_K[__fvb_i]}" ] || ! [ "${__fvb_mt[__fvb_i]}" = "${__fvb_T[__fvb_i]}" ] \
            || ! [ "${__fvb_ml[__fvb_i]}" = "${__fvb_L[__fvb_i]}" ] || ! [ "${__fvb_mv[__fvb_i]}" = "${__fvb_V[__fvb_i]}" ]; then return 1; fi
    done
}

# _box Add|New|Change KIND [I] — the box with the fields xt xl xv for a new item or sub, or
# for record I. Add has the row of the submenu; for the others xs is the one it is in. A sub has no
# value. rc 0: OK, the fields are what is to be stored; rc 1: cancelled, or gone
fv.bookmarks._box() {
    local __fvb_d __fvb_bw __fvb_cu __fvb_bd='' __fvb_it __fvb_il __fvb_iv='' __fvb_is='' __fvb_in __fvb_nv='' __fvb_y=3 __fvb_r=1
    local __fvb_bt __fvb_bl __fvb_bv='' __fvb_me=${3-} __fvb_t="$1 this" __fvb_h=6 REPLY
    if [[ $1 == New ]]; then __fvb_t=New; fi
    if [[ $1 == Add ]]; then __fvb_h=7; fi
    if [[ $2 == item ]]; then __fvb_t+=" $__fvb_noun" __fvb_h=$(( __fvb_h + 3 )); else __fvb_t+=' submenu'; fi
    fv.bookmarks._bxOpen "$__fvb_t" 64 "$__fvb_h" || return 1
    fv.bookmarks._bxPut "$FV_GF_GROWHIX" title TInputLine 9 1 "$(( __fvb_bw - 2 ))" 2 "$__FV_BK_LEN"; __fvb_it=$RESULT
    fv.bookmarks._bxPut 0 titlel TLabel 1 1 9 2 '~T~itle' "$__fvb_it"
    fv.bookmarks._bxPut 0 letter TInputLine 9 2 13 3 1; __fvb_il=$RESULT
    fv.bookmarks._bxPut 0 letterl TLabel 1 2 9 3 '~L~etter' "$__fvb_il"
    if [[ $1 == Add ]]; then
        fv.bookmarks._bxPut 0 sub TButton 1 3 15 4 '~S~ubmenu...' cmBkSub "$FV_BF_NORMAL"
        fv.bookmarks._bxPut "$FV_GF_GROWHIX" subn TStaticText 16 3 "$(( __fvb_bw - 2 ))" 4 ''; __fvb_is=$RESULT
        __fvb_y=4
    fi
    if [[ $2 == item ]]; then
        fv.bookmarks._line "$__fvb_noun" "$(( __fvb_bw - 10 ))"
        fv.bookmarks._bxPut "$FV_GF_GROWHIX" valuel TStaticText 2 "$__fvb_y" "$(( __fvb_bw - 2 ))" "$(( __fvb_y + 1 ))" "The $REPLY:"
        fv.bookmarks._bxPut "$FV_GF_GROWHIX" value TInputLine 1 "$(( __fvb_y + 1 ))" "$(( __fvb_bw - 2 ))" "$(( __fvb_y + 2 ))" "$__FV_BK_LEN"; __fvb_iv=$RESULT
        fv.bookmarks._bxPut "$FV_GF_GROWHIX" note TStaticText 2 "$(( __fvb_y + 2 ))" "$(( __fvb_bw - 2 ))" "$(( __fvb_y + 3 ))" ''; __fvb_in=$RESULT
        __fvb_y=$(( __fvb_y + 3 ))
    fi
    fv.bookmarks._bxPut "$(( FV_GF_GROWLOX + FV_GF_GROWHIX ))" ok TButton "$(( __fvb_bw - 23 ))" "$__fvb_y" "$(( __fvb_bw - 13 ))" "$(( __fvb_y + 2 ))" 'O~K~' cmOK "$FV_BF_DEFAULT"
    fv.bookmarks._bxPut "$(( FV_GF_GROWLOX + FV_GF_GROWHIX ))" cancel TButton "$(( __fvb_bw - 12 ))" "$__fvb_y" "$(( __fvb_bw - 2 ))" "$(( __fvb_y + 2 ))" Cancel cmCancel "$FV_BF_NORMAL"
    # what an input line makes of the text: as long as it says that, the stored bytes stay
    fv.dialogs.setText "$__fvb_it" "$__fvb_xt" || :; fv.dialogs.getText "$__fvb_it"; __fvb_bt=$RESULT
    if [[ -n $__fvb_iv ]]; then fv.dialogs.setText "$__fvb_iv" "$__fvb_xv" || :; fv.dialogs.getText "$__fvb_iv"; __fvb_bv=$RESULT; fi
    fv.dialogs.setText "$__fvb_il" "$__fvb_xl" || :; fv.dialogs.getText "$__fvb_il"; __fvb_bl=$RESULT
    if [[ $1 == Add ]]; then fv.bookmarks._chosen; fi
    __fvb_bd=$__fvb_d
    fv.bookmarks._note
    fv.views.selectNext "$__fvb_d" 0 || :
    fv.bookmarks._bxShow
    while :; do
        fv.bookmarks._bxRun
        # (gone, or gone while a question was open: cmCancel)
        case $RESULT in
            cmBkSub) if fv.bookmarks._pick; then fv.bookmarks._chosen; fi ;;
            cmOK) if fv.bookmarks._fields; then __fvb_r=0; break; fi ;;
            *) break ;;
        esac
    done
    __fvb_bd=''
    fv.bookmarks._bxShut
    return "$__fvb_r"
}
# _fields — OK in the box: rc 0, and xt xl xv are what is to be stored; rc 1: the
# box stays, the wrong field has the focus
fv.bookmarks._fields() {
    local __fvb_t __fvb_l __fvb_v __fvb_f=$__fvb_iv
    fv.bookmarks._field "$__fvb_it" "$__fvb_bt" "$__fvb_xt"; __fvb_t=$REPLY
    fv.bookmarks._field "$__fvb_il" "$__fvb_bl" "$__fvb_xl"; __fvb_l=$REPLY
    __fvb_v=$__fvb_xv
    if [[ -n $__fvb_iv ]]; then fv.bookmarks._field "$__fvb_iv" "$__fvb_bv" "$__fvb_xv"; __fvb_v=$REPLY; fi
    # (a file edited by hand may have an item without a value: it may stay so)
    if [[ -n $__fvb_iv && -z $__fvb_v && ( -z $__fvb_me || -n $__fvb_xv ) ]]; then
        fv.bookmarks._line "$__fvb_noun" 26
        fv.bookmarks._ask "The $REPLY is empty."
    elif __fvb_f=$__fvb_il; ! fv.bookmarks._do _letter "$__fvb_l"; then
        fv.bookmarks._ask $'The letter must be one character\nthat can be seen, and not "~".'
    else
        # (nor is one asked about a letter that the record has already)
        if [[ -n $__fvb_l ]] && ! { [[ -n $__fvb_me ]] && [ "$__fvb_l" = "$__fvb_xl" ]; } && fv.video._g fv.bookmarks._used "$__fvb_l"; then
            fv.bookmarks._line "$__fvb_l" 2
            fv.bookmarks._ask "The letter $REPLY is used here already,"$'\nand the key finds only the first\none. Use it all the same?' '~Y~es' cmYes '~N~o' cmNo
        else RESULT=cmYes; fi
        if [ "$RESULT" = cmYes ]; then __fvb_xt=$__fvb_t __fvb_xl=$__fvb_l __fvb_xv=$__fvb_v; return 0; fi
    fi
    fv.views.focus "$__fvb_f" || :
    return 1
}
# _field INPUT SHOWN BYTES — REPLY = the text of the input line; while it is still
# SHOWN, the BYTES that it stands for
fv.bookmarks._field() {
    fv.dialogs.getText "$1" || RESULT=$2
    REPLY=$RESULT
    if [ "$REPLY" = "$2" ]; then REPLY=$3; fi
}
# _note — says so when the value is in the list already
fv.bookmarks._note() {
    local __fvb_r=${RESULT-} __fvb_i __fvb_t=''
    if [[ -z $__fvb_iv ]]; then return 0; fi
    fv.bookmarks._field "$__fvb_iv" "$__fvb_bv" "$__fvb_xv"
    RESULT=$__fvb_r
    if [ "$REPLY" = "$__fvb_nv" ]; then return 0; fi
    __fvb_nv=$REPLY
    if [[ -n $REPLY ]]; then
        for __fvb_i in "${!__fvb_mv[@]}"; do
            if [ "$REPLY" = "${__fvb_mv[__fvb_i]}" ] && [ "$__fvb_i" != "$__fvb_me" ]; then __fvb_t=1; break; fi
        done
    fi
    if [[ -n $__fvb_t ]]; then
        # (34: the words, the frame and a blank at each end)
        fv.bookmarks._line "$__fvb_noun" "$(( __fvb_bw - 34 ))"
        __fvb_t="This $REPLY is in the list already."
    fi
    fv.dialogs.setLabel "$__fvb_in" "$__fvb_t" || :
}
# _chosen — another submenu (or the first look at the box): its name beside the
# button, and a letter for it, unless the user has typed one
fv.bookmarks._chosen() {
    local __fvb_t='(top level)'
    if [[ -n $__fvb_xs ]]; then __fvb_t=${__fvb_mt[__fvb_xs]:-(no name)}; fi
    fv.bookmarks._line "$__fvb_t" "$(( __fvb_bw - 19 ))"
    fv.dialogs.setLabel "$__fvb_is" "$REPLY" || :
    fv.bookmarks._field "$__fvb_il" "$__fvb_bl" "$__fvb_xl"
    if ! [ "$REPLY" = "$__fvb_lp" ]; then return 0; fi
    fv.bookmarks._field "$__fvb_it" "$__fvb_bt" "$__fvb_xt"
    fv.video._g fv.bookmarks._propose "$REPLY"
    __fvb_xl=$__fvb_lp
    fv.dialogs.setText "$__fvb_il" "$__fvb_xl" || :; fv.dialogs.getText "$__fvb_il"; __fvb_bl=$RESULT
}
# These three by fv.video._g, for small and capital letters in UTF-8:
# _letters — the caller's __fvb_z = the letters of the level xs, small ones, a blank
# around each; without that of record __fvb_me
fv.bookmarks._letters() {
    local __fvb_i=0 __fvb_d=0
    __fvb_z=' '
    if [[ -n $__fvb_xs ]]; then __fvb_i=$(( __fvb_xs + 1 )); fi
    for (( ; __fvb_i < ${#__fvb_mk[@]}; __fvb_i++ )); do
        case ${__fvb_mk[__fvb_i]} in
            end) if (( __fvb_d == 0 )); then break; fi
                __fvb_d=$(( __fvb_d - 1 )); continue ;;
            sub) __fvb_d=$(( __fvb_d + 1 ))
                if (( __fvb_d > 1 )); then continue; fi ;;
            *) if (( __fvb_d )); then continue; fi ;;
        esac
        if ! [ "$__fvb_i" = "$__fvb_me" ]; then __fvb_z+="${__fvb_ml[__fvb_i],,} "; fi
    done
}
# _used LETTER — rc 0: something of that level has it
fv.bookmarks._used() {
    local __fvb_z
    fv.bookmarks._letters
    [[ $__fvb_z == *" ${1,,} "* ]]
}
# _propose TITLE — __fvb_lp = its first letter or digit that is free there ('' = none)
fv.bookmarks._propose() {
    local __fvb_z __fvb_i __fvb_c
    fv.bookmarks._letters
    __fvb_lp=''
    # (a long text: its beginning. `${t:i:1}` counts from the start each time)
    for (( __fvb_i = 0; __fvb_i < ${#1} && __fvb_i < 200; __fvb_i++ )); do
        __fvb_c=${1:__fvb_i:1}
        if [[ $__fvb_c != [[:alnum:]] ]]; then continue; fi
        __fvb_c=${__fvb_c,,}
        if [[ $__fvb_z != *" $__fvb_c "* ]] && fv.bookmarks._do _letter "$__fvb_c"; then __fvb_lp=$__fvb_c; return 0; fi
    done
}
# _pick — the list of the submenus; rc 0: xs is the chosen one
fv.bookmarks._pick() {
    local __fvb_d __fvb_bw __fvb_cu __fvb_i __fvb_j=0 __fvb_b __fvb_l __fvb_h=0 __fvb_p='                    ' __fvb_r=1 REPLY
    local -a __fvb_ix=('')
    for __fvb_i in "${!__fvb_mk[@]}"; do
        if [[ ${__fvb_mk[__fvb_i]} == sub ]]; then __fvb_ix+=("$__fvb_i"); fi
    done
    fv.bookmarks._bxOpen 'Submenu' 50 "$(( ${#__fvb_ix[@]} > 16 ? 20 : ${#__fvb_ix[@]} + 4 ))" || return 1
    # (named after the view, as those of the list below; no local: the program may open another such list over this one)
    declare -ga "fvbk_${__fvb_d}__fvlist_bkr"
    local -n __fvb_rr=fvbk_${__fvb_d}__fvlist_bkr
    __fvb_rr=('(top level)')
    for __fvb_i in "${!__fvb_mk[@]}"; do
        case ${__fvb_mk[__fvb_i]} in
            end) __fvb_j=$(( __fvb_j - 1 )) ;;
            sub) __fvb_j=$(( __fvb_j + 1 ))
                if [ "$__fvb_i" = "$__fvb_xs" ]; then __fvb_h=${#__fvb_rr[@]}; fi
                fv.bookmarks._line "${__fvb_mt[__fvb_i]:-(no name)}" "$(( __fvb_bw - 7 - 2 * __fvb_j ))"
                __fvb_rr+=("${__fvb_p:0:2 * __fvb_j}$REPLY") ;;
        esac
    done
    __fvb_i="${__fvb_d}_data[SizeY]" __fvb_i=${!__fvb_i}
    fv.bookmarks._bxPut "$(( FV_GF_GROWLOX + FV_GF_GROWHIX + FV_GF_GROWHIY ))" bar TScrollBar "$(( __fvb_bw - 3 ))" 1 "$(( __fvb_bw - 2 ))" "$(( __fvb_i - 3 ))"; __fvb_b=$RESULT
    fv.bookmarks._bxPut "$(( FV_GF_GROWHIX + FV_GF_GROWHIY ))" list TListBox 2 1 "$(( __fvb_bw - 3 ))" "$(( __fvb_i - 3 ))" 1 "$__fvb_b"; __fvb_l=$RESULT
    fv.bookmarks._bxPut "$FV_GF_GROWALL" ok TButton "$(( __fvb_bw - 23 ))" "$(( __fvb_i - 3 ))" "$(( __fvb_bw - 13 ))" "$(( __fvb_i - 1 ))" 'O~K~' cmOK "$FV_BF_DEFAULT"
    fv.bookmarks._bxPut "$FV_GF_GROWALL" cancel TButton "$(( __fvb_bw - 12 ))" "$(( __fvb_i - 3 ))" "$(( __fvb_bw - 2 ))" "$(( __fvb_i - 1 ))" Cancel cmCancel "$FV_BF_NORMAL"
    fv.dialogs.newList "$__fvb_l" "fvbk_${__fvb_l}_bkr" || :
    fv.views._lvFocusNum "$__fvb_l" "$__fvb_h" || :
    fv.views.selectNext "$__fvb_d" 0 || :
    fv.bookmarks._bxShow
    fv.bookmarks._bxRun
    if [ "$RESULT" = cmOK ] && [[ -n ${__FV_VW_LIVE[$__fvb_l]-} ]]; then
        __fvb_i="${__fvb_l}_data[Focused]"
        __fvb_xs=${__fvb_ix[${!__fvb_i}]} __fvb_r=0
    fi
    fv.bookmarks._bxShut
    unset -v "fvbk_${__fvb_l}_bkr"
    return "$__fvb_r"
}

# ---- the box of the list ----------------------------------------------------
# Locals of _boxEdit that its helpers share, beside those above:
#   __fvb_lb ll           the box, its list
#   __fvb_i               the INDEX of the highlighted record; '' = there is none
#   __fvb_h               its row
#   __fvb_ch              1: a member has changed something
#   __fvb_gone            1: the program has sent a command, which closes the box
#   __fvb_on              on: the last thing done was a step up or down (_bxRun)
#   __fvb_sk st sl sv sb sa  the six arrays of the records, __fvb_sf the fields, as they were
# The rows are arrays of the list view V, not locals: the program may open another menu, and its
# list, over this one: fvbk_V_bkx INDEX, _bkd depth, _bkp INDEX of the submenu around it; _bkn the instance.
# (V alone may begin with __fv, and no list box takes an array with such a name)

# _boxEdit — `Edit the list...`. The box works on memory by the members; OK is Save.
# All other ends put the records, `dirty` and what is known of the file back
fv.bookmarks._boxEdit() {
    local __fvb_d __fvb_bw __fvb_cu __fvb_lb='' __fvb_ll __fvb_i='' __fvb_h=0 __fvb_ch='' __fvb_gone='' __fvb_on='' __fvb_ok='' __fvb_x __fvb_y __fvb_b REPLY
    local -a __fvb_sk=() __fvb_st=() __fvb_sl=() __fvb_sv=() __fvb_sb=() __fvb_sa=() __fvb_sf=()
    # (what the menu has found, before somebody works on a list that is not the file's)
    case ${__fvb_dt[reason]-} in
        toolong) fv.bookmarks._ask $'The file is too long. Only its\nbeginning is shown, and no change\ncan be written.' ;;
        unreadable|foreign|notfile) fv.bookmarks._tell ;;
    esac
    fv.bookmarks._alive || return 0
    fv.bookmarks._do _snap
    fv.bookmarks._do _keep
    # (10 rows at least, 4 of them the list's; higher for a longer list)
    __fvb_y=$(( ${#__fvb_mk[@]} + 10 ))
    fv.bookmarks._bxOpen 'Edit the list' 70 "$(( __fvb_y < 16 ? 16 : __fvb_y > 40 ? 40 : __fvb_y ))" || return 0
    __fvb_y="${__fvb_d}_data[SizeY]" __fvb_y=$(( ${!__fvb_y} - 5 )) __fvb_x=$(( FV_GF_GROWLOY + FV_GF_GROWHIY ))
    fv.bookmarks._bxPut "$(( FV_GF_GROWLOX + FV_GF_GROWHIX + FV_GF_GROWHIY ))" bar TScrollBar "$(( __fvb_bw - 3 ))" 1 "$(( __fvb_bw - 2 ))" "$__fvb_y"; __fvb_b=$RESULT
    fv.bookmarks._bxPut "$(( FV_GF_GROWHIX + FV_GF_GROWHIY ))" list TListBox 2 1 "$(( __fvb_bw - 3 ))" "$__fvb_y" 1 "$__fvb_b"; __fvb_ll=$RESULT
    # (Enter in the list is Edit)
    fv.bookmarks._bxPut "$__fvb_x" edit TButton 2 "$__fvb_y" 10 "$(( __fvb_y + 2 ))" '~E~dit' cmBkChg "$FV_BF_DEFAULT"
    fv.bookmarks._bxPut "$__fvb_x" new TButton 11 "$__fvb_y" 18 "$(( __fvb_y + 2 ))" '~N~ew' cmBkNew "$FV_BF_NORMAL"
    fv.bookmarks._bxPut "$__fvb_x" del TButton 19 "$__fvb_y" 29 "$(( __fvb_y + 2 ))" '~D~elete' cmBkDel "$FV_BF_NORMAL"
    __fvb_y=$(( __fvb_y + 2 ))
    fv.bookmarks._bxPut "$__fvb_x" up TButton 2 "$__fvb_y" 8 "$(( __fvb_y + 2 ))" '~U~p' cmBkUp "$FV_BF_NORMAL"
    fv.bookmarks._bxPut "$__fvb_x" down TButton 9 "$__fvb_y" 17 "$(( __fvb_y + 2 ))" 'Do~w~n' cmBkDown "$FV_BF_NORMAL"
    fv.bookmarks._bxPut "$FV_GF_GROWALL" ok TButton "$(( __fvb_bw - 21 ))" "$__fvb_y" "$(( __fvb_bw - 13 ))" "$(( __fvb_y + 2 ))" 'O~K~' cmOK "$FV_BF_NORMAL"
    fv.bookmarks._bxPut "$FV_GF_GROWALL" cancel TButton "$(( __fvb_bw - 12 ))" "$__fvb_y" "$(( __fvb_bw - 2 ))" "$(( __fvb_y + 2 ))" Cancel cmCancel "$FV_BF_NORMAL"
    declare -g "fvbk_${__fvb_ll}_bkn=$__inst__"
    declare -ga "fvbk_${__fvb_ll}_bkx" "fvbk_${__fvb_ll}_bkd" "fvbk_${__fvb_ll}_bkp"
    fv.bookmarks._rows
    fv.dialogs.newList "$__fvb_ll" "fvbk_${__fvb_ll}_bkx" fv.bookmarks._row || :
    fv.views.selectNext "$__fvb_d" 0 || :
    __fvb_lb=$__fvb_d
    fv.bookmarks._bxShow
    while :; do
        fv.bookmarks._bxRun "$__fvb_on"
        __fvb_on=''
        if ! fv.bookmarks._alive || [[ -z ${__FV_VW_LIVE[$__fvb_lb]-} ]]; then break; fi
        case $RESULT in
            cmOK) __fvb_ok=1; break ;;
            cmBk*) fv.bookmarks._act "${RESULT#cmBk}" ;;
            *)
                if (( __FV_VW_EOF )) || [[ -n $__fvb_gone ]] || ! fv.bookmarks._changed; then break; fi
                # (a command or the end of input while this is open: the box ends then)
                fv.bookmarks._ask $'Drop all that you have changed in\nthis list?' '~Y~es' cmYes '~N~o' cmNo
                if [ "$RESULT" = cmYes ]; then break; fi ;;
        esac
    done
    __fvb_lb=''
    fv.bookmarks._bxShut
    unset -v "fvbk_${__fvb_ll}_bkn" "fvbk_${__fvb_ll}_bkx" "fvbk_${__fvb_ll}_bkd" "fvbk_${__fvb_ll}_bkp"
    fv.bookmarks._alive || return 0
    if [[ -n $__fvb_ch ]] && { [[ -z $__fvb_ok ]] || ! fv.bookmarks._changed; }; then fv.bookmarks._do _back; fi
    if [[ -z $__fvb_ok ]]; then return 0; fi
    if [[ ${__fvb_dt[dirty]} == 1 ]]; then "$__inst__.Save" || fv.bookmarks._tell
    # (nothing is changed, but the menu has found the file gone: this list is all there is)
    elif [[ ${__fvb_sf[0]} == missing && -n ${__fvb_dt[_had]} ]]; then
        "$__inst__.Save" || if [[ ${__fvb_dt[reason]} == missing ]]; then fv.bookmarks._tell; fi
    fi
}
# _keep — the records and fields as they are now;  _back — as they were then;
# _changed — rc 0: the records are others than those
fv.bookmarks._keep() {
    __fvb_sk=("${__fvb_K[@]}") __fvb_st=("${__fvb_T[@]}") __fvb_sl=("${__fvb_L[@]}") __fvb_sv=("${__fvb_V[@]}") __fvb_sb=("${__fvb_B[@]}") __fvb_sa=("${__fvb_A[@]}")
    __fvb_sf=("${__fvb_dt[reason]}" "${__fvb_dt[dirty]}" "${__fvb_dt[_state]}" "${__fvb_dt[_raw]}" "${__fvb_dt[_had]}" "${__fvb_dt[_head]}" "${__fvb_dt[_tail]}")
}
fv.bookmarks._back() {
    __fvb_K=("${__fvb_sk[@]}") __fvb_T=("${__fvb_st[@]}") __fvb_L=("${__fvb_sl[@]}") __fvb_V=("${__fvb_sv[@]}") __fvb_B=("${__fvb_sb[@]}") __fvb_A=("${__fvb_sa[@]}")
    __fvb_dt[reason]=${__fvb_sf[0]} __fvb_dt[dirty]=${__fvb_sf[1]} __fvb_dt[_state]=${__fvb_sf[2]} __fvb_dt[_raw]=${__fvb_sf[3]}
    __fvb_dt[_had]=${__fvb_sf[4]} __fvb_dt[_head]=${__fvb_sf[5]} __fvb_dt[_tail]=${__fvb_sf[6]}
}
fv.bookmarks._changed() { [[ -n $__fvb_ch ]] && ! fv.bookmarks._do _asKept; }
fv.bookmarks._asKept() {
    local __fvb_j
    if (( ${#__fvb_sk[@]} != ${#__fvb_K[@]} )); then return 1; fi
    for (( __fvb_j = 0; __fvb_j < ${#__fvb_K[@]}; __fvb_j++ )); do
        [ "${__fvb_sk[__fvb_j]}" = "${__fvb_K[__fvb_j]}" ] && [ "${__fvb_st[__fvb_j]}" = "${__fvb_T[__fvb_j]}" ] \
            && [ "${__fvb_sl[__fvb_j]}" = "${__fvb_L[__fvb_j]}" ] && [ "${__fvb_sv[__fvb_j]}" = "${__fvb_V[__fvb_j]}" ] \
            && [ "${__fvb_sb[__fvb_j]}" = "${__fvb_B[__fvb_j]}" ] && [ "${__fvb_sa[__fvb_j]}" = "${__fvb_A[__fvb_j]}" ] || return 1
    done
}
# _rows — the rows for the records of _snap; __fvb_h = the row of record __fvb_i
fv.bookmarks._rows() {
    local -n __fvb_rx=fvbk_${__fvb_ll}_bkx __fvb_rd=fvbk_${__fvb_ll}_bkd __fvb_rp=fvbk_${__fvb_ll}_bkp
    local __fvb_j __fvb_n=0 __fvb_q=0
    local -a __fvb_z=('')
    __fvb_rx=() __fvb_rd=() __fvb_rp=()
    for (( __fvb_j = 0; __fvb_j < ${#__fvb_mk[@]}; __fvb_j++ )); do
        if [[ ${__fvb_mk[__fvb_j]} == end ]]; then __fvb_q=$(( __fvb_q - 1 )); continue; fi
        if [ "$__fvb_j" = "$__fvb_i" ]; then __fvb_h=$__fvb_n; fi
        __fvb_rx[__fvb_n]=$__fvb_j __fvb_rd[__fvb_n]=$__fvb_q __fvb_rp[__fvb_n]=${__fvb_z[__fvb_q]} __fvb_n=$(( __fvb_n + 1 ))
        if [[ ${__fvb_mk[__fvb_j]} == sub ]]; then __fvb_q=$(( __fvb_q + 1 )) __fvb_z[__fvb_q]=$__fvb_j; fi
    done
}
# _row ROW WIDTH — the list's formatter: RESULT = the text of a row (WIDTH: the list's and 1):
# the letter's column, the title by its depth, for a submenu ` >`
fv.bookmarks._row() {
    local -n __fvb_rx=fvbk_${FV_DRAW_VIEW}_bkx __fvb_rd=fvbk_${FV_DRAW_VIEW}_bkd
    local __fvb_t="fvbk_${FV_DRAW_VIEW}_bkn" __fvb_j=${__fvb_rx[$1]-} __fvb_m=$(( $2 - 6 )) __fvb_n __fvb_l='' __fvb_e='' __fvb_w=0 REPLY
    local -n __fvb_rk=${!__fvb_t}_bk_k __fvb_rt=${!__fvb_t}_bk_t __fvb_rl=${!__fvb_t}_bk_l __fvb_rv=${!__fvb_t}_bk_v
    RESULT=''
    if [[ -z $__fvb_j ]]; then return 0; fi
    __fvb_t=${__fvb_rt[__fvb_j]-}
    case ${__fvb_rk[__fvb_j]-} in
        sub) __fvb_t=${__fvb_t:-(no name)} __fvb_e=' >' ;;
        item) if [[ -z ${__fvb_rv[__fvb_j]-} ]]; then __fvb_e=' (no value)'; fi
            __fvb_t=${__fvb_t:-${__fvb_rv[__fvb_j]-}} ;;
        line) __fvb_t=----- ;;
        *) return 0 ;;
    esac
    # (levels without end: at least 10 cells for the title)
    __fvb_n=$(( 2 * __fvb_rd[$1] )) __fvb_m=$(( __fvb_m - ${#__fvb_e} ))
    if (( __fvb_n > __fvb_m - 10 )); then __fvb_n=$(( __fvb_m > 10 ? __fvb_m - 10 : 0 )); fi
    if [[ -n ${__fvb_rl[__fvb_j]-} ]]; then fv.bookmarks._cells "${__fvb_rl[__fvb_j]}" 2; __fvb_l=$REPLY; fi
    printf -v __fvb_l '%s%*s' "$__fvb_l" "$(( 3 - __fvb_w + __fvb_n ))" ''
    fv.bookmarks._line "$__fvb_t" "$(( __fvb_m - __fvb_n ))"
    RESULT=$__fvb_l$REPLY$__fvb_e
}
# _act WHAT — a button or key of the box: Chg New Del Up Down, for the highlighted record
fv.bookmarks._act() {
    local -n __fvb_rx=fvbk_${__fvb_ll}_bkx __fvb_rp=fvbk_${__fvb_ll}_bkp
    local __fvb_xt='' __fvb_xl='' __fvb_xv='' __fvb_xs __fvb_lp='' __fvb_c __fvb_f=$1 __fvb_j
    __fvb_h="${__fvb_ll}_data[Focused]" __fvb_h=${!__fvb_h}
    __fvb_i=${__fvb_rx[__fvb_h]-} __fvb_xs=${__fvb_rp[__fvb_h]-} __fvb_c=${__fvb_mk[__fvb_i]-}
    # (the wheel and the bar leave it behind)
    local -n __fvb_vd=${__fvb_ll}_data
    if (( __fvb_h < __fvb_vd[TopItem] || __fvb_h >= __fvb_vd[TopItem] + __fvb_vd[SizeY] )); then
        fv.views._lvFocusNum "$__fvb_ll" "$__fvb_h" || :
        # (nobody has seen what this would delete)
        if [[ $1 == Del ]]; then fv.views.focus "$__fvb_ll" || :; return 0; fi
    fi
    if ! fv.bookmarks._do _same; then fv.bookmarks._other
    elif [[ $1 == New ]]; then fv.bookmarks._new
    elif [[ -n $__fvb_i ]]; then
        case $1:$__fvb_c in
            Chg:line) ;;
            Chg:*) fv.bookmarks._edit ;;
            Del:*) fv.bookmarks._del ;;
            Up:*|Down:*)
                __fvb_j=1
                if [[ $1 == Up ]]; then __fvb_j=-1; fi
                if "$__inst__.Move" "$__fvb_i" "$__fvb_j"; then __fvb_ch=1 __fvb_on=on __fvb_i=$(( __fvb_i + __fvb_j ))
                elif [[ ${__fvb_dt[reason]} == full ]]; then fv.bookmarks._deep; fi ;;
        esac
    fi
    if ! fv.bookmarks._alive || [[ -z ${__FV_VW_LIVE[$__fvb_ll]-} ]]; then return 0; fi
    fv.views.lockScreenUpdate
    fv.bookmarks._do _snap
    fv.bookmarks._rows
    fv.views._lvSetRange "$__fvb_ll" "${#__fvb_rx[@]}" || :
    fv.views._lvFocusNum "$__fvb_ll" "$__fvb_h" || :
    fv.views.drawView "$__fvb_ll" || :
    # (Up and Down keep the focus, for the next Enter; not after a click, for the arrow keys)
    __fvb_j="${__fvb_lb}_data[BkPr]"
    if [[ $__fvb_f != Up && $__fvb_f != Down || -n ${!__fvb_j-} ]]; then fv.views.focus "$__fvb_ll" || :; fi
    fv.views.unlockScreenUpdate
}
# (an INDEX of the rows on the screen is worth nothing now)
fv.bookmarks._other() {
    __fvb_i=''
    fv.bookmarks._ask $'The list is another one meanwhile.\nNothing is done: look at it again.'
}
fv.bookmarks._deep() { fv.bookmarks._ask "No more than $__FV_BK_LEVELS submenus, one in"$'\nthe other.'; }
# _edit — the box for record i
fv.bookmarks._edit() {
    __fvb_xt=${__fvb_mt[__fvb_i]} __fvb_xl=${__fvb_ml[__fvb_i]} __fvb_xv=${__fvb_mv[__fvb_i]}
    while fv.bookmarks._box Change "$__fvb_c" "$__fvb_i"; do
        fv.bookmarks._alive || return 0
        if ! fv.bookmarks._do _same; then fv.bookmarks._other; return 0; fi
        if "$__inst__.Change" "$__fvb_i" "$__fvb_xt" "$__fvb_xl" "$__fvb_xv"; then __fvb_ch=1; return 0; fi
        fv.bookmarks._toolong
    done
}
# _new — a new record under the highlighted row: after its record, for a submenu
# inside it, at the start (there is no other way into an empty one but Move; one step
# up brings it out again)
fv.bookmarks._new() {
    local __fvb_p=$(( ${__fvb_i:--1} + 1 )) __fvb_k
    if (( ${#__fvb_mk[@]} >= __FV_BK_MAX )); then fv.bookmarks._full; return 0; fi
    if [[ $__fvb_c == sub ]]; then __fvb_xs=$__fvb_i; fi
    fv.bookmarks._ask 'What is to be put below this row?' '*~B~ookmark' cmBkItem '~S~ubmenu' cmBkMenu 'Se~p~arator' cmBkLine Cancel cmCancel
    case $RESULT in cmBkItem) __fvb_k=item ;; cmBkMenu) __fvb_k=sub ;; cmBkLine) __fvb_k=line ;; *) return 0 ;; esac
    while [[ $__fvb_k == line ]] || fv.bookmarks._box New "$__fvb_k"; do
        fv.bookmarks._alive || return 0
        if ! fv.bookmarks._do _same; then fv.bookmarks._other; return 0; fi
        if "$__inst__.Insert" "$__fvb_p" "$__fvb_k" "$__fvb_xt" "$__fvb_xl" "$__fvb_xv"; then __fvb_ch=1 __fvb_i=$__fvb_p; return 0; fi
        if ! [[ ${__fvb_dt[reason]} == full ]]; then fv.bookmarks._toolong; continue; fi
        if (( ${#__fvb_mk[@]} + 2 > __FV_BK_MAX )); then fv.bookmarks._full; else fv.bookmarks._deep; fi
        return 0
    done
}
# _del — record i with all it holds; the highlight stays on the row
fv.bookmarks._del() {
    local __fvb_e __fvb_h __fvb_j __fvb_n=0
    if [[ $__fvb_c == sub && ${__fvb_mk[__fvb_i + 1]} != end ]]; then
        fv.bookmarks._do _block "$__fvb_i"
        for (( __fvb_j = __fvb_i; __fvb_j < __fvb_e; __fvb_j++ )); do
            if [[ ${__fvb_mk[__fvb_j]} == item ]]; then __fvb_n=$(( __fvb_n + 1 )); fi
        done
        fv.bookmarks._line "${__fvb_mt[__fvb_i]:-(no name)}" 34
        fv.bookmarks._ask $'Delete this submenu and all in it?\n'"$REPLY"$'\n'"Bookmarks in it: $__fvb_n" '~Y~es' cmYes '~N~o' cmNo
        if ! [ "$RESULT" = cmYes ] || ! fv.bookmarks._alive; then return 0; fi
        if ! fv.bookmarks._do _same; then fv.bookmarks._other; return 0; fi
    fi
    if "$__inst__.Remove" "$__fvb_i"; then __fvb_ch=1 __fvb_i=''; fi
}
