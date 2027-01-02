#!/usr/bin/env bash
[[ ${__KK_UNITS[@]@a} == A* ]] || source "${BASH_SOURCE%tdirectory.sh}../../kbool.sh" || return
kk.unit tdirectory || return $__kk_unit_rc

# Locale self-heal (decision D6, kcl/README.md 1.6). Listings sort and match
# in the ambient locale; an empty environment means the C locale, where a
# multi-byte name is a string of bytes.
# The settings hook (kkore kk.settings; kklass/docs/dev/archive/IMAGE_PLAN.md §5)
# applies it: kk.localeDefault exports LC_CTYPE=C.UTF-8 when none of LC_ALL,
# LC_CTYPE, LANG is set.
tdirectory._settings() {
    kk.localeDefault
    return 0
}
kk.settings tdirectory._settings LC_CTYPE || return

# A unit (kklass/USES_PLAN.md §7.4, phase U4): the two header lines at the
# top load kbool.sh when needed and make a repeated `source` a no-op, also
# under `set -eu` (they replaced the D7 re-source guard). Dependencies come
# through kk.uses.
kk.uses kklass_pascal || return

# tpath carries the path parsers that understand both separators (decision D5),
# the SHARED filesystem helpers (R13: _statTime, _touchTime, _chmodAttrs,
# _attrs — the same code tfile uses) and the return helper _ret / _retBool.
kk.uses tpath || return

# ---------------------------------------------------------------------------
# TDirectory: a static utility namespace (Free Pascal's TDirectory).
#
# ---- Return contract (decision D3, kcl/README.md 1.1) ----------------------
# A DIRECT call prints NOTHING and leaves the value in RESULT; inside `$( )`
# the value is printed exactly once, so every `v=$(tdirectory.x ...)` caller
# keeps working. Predicates answer with their exit status as well (R8), with
# true/false still in RESULT:
#
#     tdirectory.getFiles "$d"; use "$RESULT"      # no fork
#     if tdirectory.exists "$d"; then ...          # rc; RESULT is true/false
#
# Errors are rc 1 + RESULT='' and print nothing unless VERBOSE_KKLASS=debug is
# set (kcl/README.md 1.2 — the old bodies wrote "Error: ..." to stderr on every
# miss); a bad output-array name is rc 2 (1.7).
#
# Members are `static proc` and answer through tpath._ret rather than being
# `static func` + kk._return, because kklass's THIN static dispatcher re-prints
# kk._return's value on a DIRECT call too; see the note in tpath.sh.
#
# ---- Listings --------------------------------------------------------------
# getFiles / getDirectories / getFileSystemEntries take an optional FOURTH
# argument: the name of a caller array to fill, with the entry COUNT in RESULT
# (kcl/README.md 1.7). That is the only newline-safe form — without it the
# entries come back newline-joined in RESULT, exactly as they used to be
# printed. Listings INCLUDE dot-entries (R13, FPC/.NET parity) and recursion
# does NOT descend into a directory symlink (R13, finding G6-17).
# getEntriesInfo (a kcl extension) lists one directory with the size, write
# time, kind and mode of every entry, from one `stat` call.
# getStatistics (a kcl extension) counts whole trees: files, directories, bytes.
# foldsCase, hasEntry, sameEntry (kcl extensions): does a folder take two
# spellings of a name for one; see "Names and their case" below.
#
# ---- Internal helpers ------------------------------------------------------
# tdirectory._* are NOT class members: plain functions, so members share logic
# without a nested `$( )`. `__td_*` is this unit's reserved variable prefix.
# ---------------------------------------------------------------------------
class tdirectory
    public
        # lifecycle
        static proc createDirectory
        static proc delete
        static proc exists
        static proc copy
        static proc isEmpty
        static proc move
        # path analysis (delegates to tpath)
        static proc isRelativePath
        static proc getDirectoryRoot
        static proc getParent
        # current directory / drives
        static proc getCurrentDirectory
        static proc setCurrentDirectory
        static proc getLogicalDrives
        # listing
        static proc getDirectories
        static proc getFiles
        static proc getFileSystemEntries
        static proc getEntriesInfo
        static proc entriesBegin
        static proc entriesKinds
        static proc entriesSizes
        static proc entriesFull
        static proc entriesStat
        static proc entriesEnd
        static proc getStatistics
        static proc statisticsBegin
        static proc statisticsCommand
        static proc statisticsRead
        # names and their case
        static proc foldsCase
        static proc hasEntry
        static proc sameEntry
        # attributes
        static proc getAttributes
        static proc setAttributes
        # timestamps
        static proc getCreationTime
        static proc setCreationTime
        static proc getCreationTimeUtc
        static proc setCreationTimeUtc
        static proc getLastAccessTime
        static proc setLastAccessTime
        static proc getLastAccessTimeUtc
        static proc setLastAccessTimeUtc
        static proc getLastWriteTime
        static proc setLastWriteTime
        static proc getLastWriteTimeUtc
        static proc setLastWriteTimeUtc
end

# ===========================================================================
# Internal helpers (plain functions, never class members)
# ===========================================================================

# A diagnostic goes to stderr ONLY under VERBOSE_KKLASS=debug (kcl/README 1.2).
tdirectory._debug() {
    if [[ "${VERBOSE_KKLASS:-}" == "debug" ]]; then
        printf '%s\n' "$1" >&2
    fi
}

# -> __td_r = $1 without its trailing separators of either kind. A path that is
#    nothing BUT separators comes back empty, which every caller treats as a
#    refusal — deleting or listing "/" by accident is not a service.
tdirectory._trimSeps() {
    __td_r="$1"
    while [[ "$__td_r" == */ ]] || [[ "$__td_r" == *"$__TPATH_BS" ]]; do
        __td_r="${__td_r%?}"
    done
}

# Turn on the globbing options a listing needs and remember what was there:
# dotglob ON (R13 — dot-entries belong to the listing, G6-09), failglob OFF
# (a caller's failglob used to abort the listing, G6-25), extglob ON (patterns).
# The saved state lands in the caller's __td_g_dot / __td_g_fail / __td_g_ext.
tdirectory._globOn() {
    __td_g_dot=1; shopt -q dotglob  || __td_g_dot=0
    __td_g_fail=1; shopt -q failglob || __td_g_fail=0
    __td_g_ext=1; shopt -q extglob  || __td_g_ext=0
    shopt -s dotglob extglob
    shopt -u failglob
}

tdirectory._globOff() {
    if (( __td_g_dot == 0 )); then shopt -u dotglob; fi
    if (( __td_g_fail == 1 )); then shopt -s failglob; fi
    if (( __td_g_ext == 0 )); then shopt -u extglob; fi
}

# The one walker behind all three listings. $1 dir, $2 pattern, $3 kind
# (d = directories, f = files, e = both), $4 = 1 for AllDirectories.
# Appends to the caller's __td_acc array.
#
# G6-17: `[[ -L ]]` is what stops the recursion at a directory symlink. With
# `loop/a/back -> loop` the old helpers walked the cycle and returned 21
# entries for one real subdirectory.
tdirectory._walk() {
    local __td_d="$1" __td_pat="$2" __td_kind="$3" __td_rec="$4"
    local __td_p __td_base
    for __td_p in "$__td_d"/*; do
        if [[ ! -e "$__td_p" && ! -L "$__td_p" ]]; then
            continue
        fi
        __td_base="${__td_p##*/}"
        if [[ -d "$__td_p" ]]; then
            if [[ "$__td_kind" != "f" ]] && [[ "$__td_base" == $__td_pat ]]; then
                __td_acc+=( "$__td_p" )
            fi
            if (( __td_rec )) && [[ ! -L "$__td_p" ]]; then
                tdirectory._walk "$__td_p" "$__td_pat" "$__td_kind" 1
            fi
        elif [[ -f "$__td_p" ]]; then
            if [[ "$__td_kind" != "d" ]] && [[ "$__td_base" == $__td_pat ]]; then
                __td_acc+=( "$__td_p" )
            fi
        fi
    done
}

# The shared body of getDirectories / getFiles / getFileSystemEntries.
# KIND DIR PATTERN SEARCH-OPTION [OUTARRAY]
tdirectory._list() {
    local __td_kind="$1" __td_dir="${2:-}" __td_pat="${3:-*}"
    local __td_opt="${4:-TopDirectoryOnly}" __td_out="${5:-}"
    local __td_r __td_rec=0
    local __td_g_dot __td_g_fail __td_g_ext
    local -a __td_acc=()

    if [[ -z "$__td_dir" ]]; then
        tdirectory._debug "Error: Directory path cannot be empty"
        tpath._ret "" 1
        return 1
    fi
    if [[ -n "$__td_out" ]] && tpath._badOutName "$__td_out"; then
        tdirectory._debug "Error: bad output array name '$__td_out'"
        tpath._ret "" 2
        return 2
    fi
    # G6-24: a trailing separator used to come out DOUBLED in every path.
    tdirectory._trimSeps "$__td_dir"
    if [[ -n "$__td_r" ]]; then
        __td_dir="$__td_r"
    fi
    if [[ ! -d "$__td_dir" ]]; then
        tdirectory._debug "Error: Directory does not exist: $__td_dir"
        tpath._ret "" 1
        return 1
    fi
    if [[ "$__td_opt" != "TopDirectoryOnly" ]]; then
        __td_rec=1
    fi

    tdirectory._globOn
    tdirectory._walk "$__td_dir" "$__td_pat" "$__td_kind" "$__td_rec"
    tdirectory._globOff

    if [[ -n "$__td_out" ]]; then
        local -n __td_ref="$__td_out"
        __td_ref=( ${__td_acc[@]+"${__td_acc[@]}"} )
        tpath._ret "${#__td_acc[@]}"
        return 0
    fi
    local IFS=$'\n'
    tpath._ret "${__td_acc[*]}"
}

# ---- the entry listing (getEntriesInfo and the entries* chunk API) ----------
# The five arrays live under the fixed names __td_xn (names) __td_xk (kinds)
# __td_xs (sizes) __td_xt (mtimes) __td_xm (modes): getEntriesInfo declares
# them local, the entries* members make them namerefs to the caller's arrays.
# `stat` runs inside the `$( )` it needs anyway, after a `cd` into the
# directory, so its arguments are the bare names: no long path per entry.

# Name characters (+1 each) per `stat` call. 64 Ki is far below the ARG_MAX
# of Linux, macOS and the BSDs, environment included: a directory of a few
# thousand entries costs one call. The Windows runtimes hand a child its
# arguments without that limit (one stat of 60 000 names, 2 MiB, passed on
# Git-bash, MSYS2 and Cygwin), and a fork costs most there: 1 Mi. A native
# stat.exe ahead of /usr/bin would meet CreateProcess's 32 Ki limit: rc 126,
# no answer, and the halving in _statRun brings the lists down to fit.
__TD_STAT_CHUNK=65536
if (( __TPATH_IS_WINDOWS )); then
    __TD_STAT_CHUNK=1048576
fi

# On the Windows runtimes the names do not go on a command line at all where
# find reads them from its input (GNU find 4.9 or later: tdirectory._statFind).
# Microsoft Defender judges command lines, and one with some hundred names of
# C:/Windows/System32 (mshta.exe, certutil.exe, curl.exe, ...) looks like an
# attack to it: it ended that `stat` and told the user of a trojan (2026-12-26).
# __TD_SF_FIND the find that does it ('' none), __TD_SF_PATH the PATH it was
# looked up with.
__TD_SF_FIND='' __TD_SF_PATH=$'\n'

# The names from which on a `stat` answer is taken whole (tdirectory._statAll):
# its fixed cost is the loop's for some 10 entries of one mode, 45 of 14 modes.
__TD_STAT_WHOLE=64

# The kind by the file-type nibble of a raw mode, (mode >> 12) & 15:
# 4 S_IFDIR d, 8 S_IFREG f, 10 S_IFLNK l, anything else o (FIFO, socket, ...).
__TD_KINDS=oooodooofolooooo

# PREFIX -> rc 2 (the error answer made) when PREFIX_<suffix> is not a usable
# array name. One suffix tells for all: _badOutName refuses by the start of a
# name, and no reserved name ends in `_name`.
tdirectory._entriesPrefix() {
    if [[ -z "$1" ]] || tpath._badOutName "${1}_name"; then
        tdirectory._debug "Error: bad output prefix '$1'"
        tpath._ret "" 2
        return 2
    fi
}

# DIR PREFIX: the checks of an entry listing, error answers included (rc 1 a
# bad DIR, rc 2 a bad PREFIX). -> __td_r = DIR without trailing separators,
# and the same as __td_cd in a form `cd` takes literally: absolute, or with a
# leading ./ so neither CDPATH nor `cd -` can steer it.
tdirectory._entriesArgs() {
    local __td_d="$1"
    if [[ -z "$__td_d" ]]; then
        tdirectory._debug "Error: Directory path cannot be empty"
        tpath._ret "" 1
        return 1
    fi
    tdirectory._entriesPrefix "$2" || return
    tdirectory._trimSeps "$__td_d"
    if [[ -n "$__td_r" ]]; then
        __td_d="$__td_r"
    fi
    # A drive's root (C:/, C:\) stays one on the Windows runtimes: a bare C:
    # is that drive's current directory there, which `-d` refuses. (Here, not
    # in _trimSeps: delete must keep refusing a drive root.)
    if (( __TPATH_IS_WINDOWS )) && [[ "$__td_d" == [A-Za-z]: && "$1" != "$__td_d" ]]; then
        __td_d+=/
    fi
    if [[ ! -d "$__td_d" ]]; then
        tdirectory._debug "Error: Directory does not exist: $__td_d"
        tpath._ret "" 1
        return 1
    fi
    __td_r="$__td_d"
    tdirectory._dirForms "$__td_d"
}

# DIR -> __td_cd (see _entriesArgs) and __td_pfx = DIR/ ("/" stays "/": "//"
# is a network path on cygwin; a drive's root C:/ stays C:/). A drive or
# backslash root counts as absolute only on the Windows runtimes, as bash's
# own cd reads it there.
tdirectory._dirForms() {
    __td_pfx="$1/"
    if [[ "$1" == "/" || "$1" == */ ]]; then
        __td_pfx="$1"
    fi
    __td_cd="$1"
    if [[ "$1" == /* ]] || { (( __TPATH_IS_WINDOWS )) && tpath._rooted "$1"; }; then
        return 0
    fi
    __td_cd="./$1"
}

# PATTERN -> __td_xn = the bare names of the entries of the caller's __td_pfx
# that match PATTERN, in glob order (the caller's locale; bash 5.3: its
# GLOBSORT). nullglob, not an `[[ -e ]]` per entry: the glob reads the
# directory itself, so a broken link is matched too, at no syscall per entry.
tdirectory._entriesGlob() {
    local __td_pat="$1" __td_p
    local __td_g_dot __td_g_fail __td_g_ext __td_g_null
    local -a __td_g=()
    tdirectory._globOn
    __td_g_null=1; shopt -q nullglob || __td_g_null=0
    shopt -s nullglob
    __td_xn=( "$__td_pfx"* )
    __td_xn=( ${__td_xn[@]+"${__td_xn[@]##*/}"} )
    if [[ "$__td_pat" != "*" ]]; then
        for __td_p in ${__td_xn[@]+"${__td_xn[@]}"}; do
            if [[ "$__td_p" == $__td_pat ]]; then
                __td_g+=( "$__td_p" )
            fi
        done
        __td_xn=( ${__td_g[@]+"${__td_g[@]}"} )
    fi
    if (( __td_g_null == 0 )); then shopt -u nullglob; fi
    tdirectory._globOff
}

# FROM END: stat the entries FROM..END-1 of __td_xn, in calls of at most
# __TD_STAT_CHUNK name characters, and put their details at the same indices
# of __td_xk/_xs/_xt/_xm. An entry stat does not answer for gets kind '-'.
# Needs __td_cd, __td_pfx and the tpath._statInfoFmt variables. -> __td_bad
# += the '-' count. rc 1 = DIR is gone: the range from the call that found
# it gone on is then '-' (and __td_bad is not kept up), the entries before
# keep their details, as the old body kept them.
#
# What fits one call goes by array-wide expansions: the whole list, or a
# range's names. Those come as one `${a[@]:off:n}` unless the range is a small
# part of the list: bash expands the whole array for it, whatever n is (2 000
# names: as dear as one command a name when the list has some 14 times as
# many). Anything longer: call after call, each list built by index. GNU stat
# reads `-` as standard input, so a name with a leading - goes as ./-NAME.
tdirectory._statRange() {
    local IFS= __td_i="$1" __td_e="$2" __td_j __td_len __td_sx __td_fx='' __td_lr=0
    local -a __td_a=()
    local -A __td_lk=()
    tdirectory._statPath
    __td_len=$(( __TD_STAT_CHUNK + 1 ))
    if (( __td_i == 0 && __td_e == ${#__td_xn[@]} )); then
        __td_len="${__td_xn[*]}"
        __td_len=$(( ${#__td_len} + __td_e ))
    fi
    if (( __td_len <= __TD_STAT_CHUNK )); then
        __td_a=( "${__td_xn[@]/#-/./-}" )
        __td_i=$__td_e
        tdirectory._statRun 0 || __td_i=-1
    elif (( __td_i < __td_e && __td_e - __td_i < ${#__td_xn[@]} )); then
        if (( ${#__td_xn[@]} <= 12 * (__td_e - __td_i) )); then
            __td_a=( "${__td_xn[@]:__td_i:__td_e - __td_i}" )
        else
            for (( __td_j = __td_i; __td_j < __td_e; __td_j++ )); do __td_a+=( "${__td_xn[__td_j]-}" ); done
        fi
        __td_len="${__td_a[*]}"
        # (the last name is the range's last one: no hole was slid over)
        if (( ${#__td_len} + __td_e - __td_i <= __TD_STAT_CHUNK && ${#__td_a[@]} == __td_e - __td_i )) \
            && [ "${__td_a[__td_e - __td_i - 1]}" = "${__td_xn[__td_e - 1]-}" ]; then
            __td_a=( "${__td_a[@]/#-/./-}" )
            __td_j=$__td_i
            __td_i=$__td_e
            tdirectory._statRun "$__td_j" || __td_i=-1
        fi
    fi
    while (( __td_i >= 0 && __td_i < __td_e )); do
        __td_a=()
        __td_len=0
        __td_j=$__td_i
        for (( ; __td_i < __td_e && ( __td_len == 0 || __td_len < __TD_STAT_CHUNK ); __td_i++ )); do
            __td_a+=( "${__td_xn[__td_i]/#-/./-}" )
            __td_len=$(( __td_len + ${#__td_xn[__td_i]} + 1 ))
        done
        tdirectory._statRun "$__td_j" || __td_i=-1
    done
    if (( __td_i < 0 )); then
        return 1
    fi
}

# -> __td_sx = the stat to run inside DIR, resolved in the caller's directory
# as the old body's `stat` was: a PATH with an empty or relative entry must
# not find a `stat` planted in DIR. A `stat` function stays `stat`. '' (no
# hashing, no stat found, a path that is still not absolute) = stat
# DIR/NAME paths from here, without the cd. On the Windows runtimes also
# __td_fx = the find to use instead ('' none; not for a `stat` function),
# whose modes are octal (__tp_sb).
tdirectory._statPath() {
    __td_sx=stat
    if declare -F stat >/dev/null; then
        return 0
    fi
    if (( __TPATH_IS_WINDOWS )); then
        if [[ "$__TD_SF_PATH" != "${PATH-}" ]]; then
            tdirectory._statsFind
            __TD_SF_PATH="${PATH-}" __TD_SF_FIND=''
            if [[ "$(printf '/\0' | "$__TD_ST_FIND" -files0-from - -maxdepth 0 -printf '%y%p' 2>/dev/null)" == d/ ]]; then
                __TD_SF_FIND="$__TD_ST_FIND"
            fi
        fi
        __td_fx="$__TD_SF_FIND"
        if [[ "$__td_fx" != */* ]]; then __td_fx=''; fi   # (a function named find)
        if [[ -n "$__td_fx" && "$__td_fx" != /* ]] && ! tpath._rooted "$__td_fx"; then __td_fx="${PWD%/}/$__td_fx"; fi
        if [[ -n "$__td_fx" ]]; then __tp_sb=8; fi
    fi
    __td_sx=''
    if ! builtin hash stat 2>/dev/null; then   # fails under set +h too
        return 0
    fi
    __td_sx="${BASH_CMDS[stat]-}"
    if [[ -n "$__td_sx" && "$__td_sx" != /* ]] \
        && ! { (( __TPATH_IS_WINDOWS )) && tpath._rooted "$__td_sx"; }; then
        __td_sx="${PWD%/}/$__td_sx"
    fi
    if [[ "$__td_sx" != /* ]] && ! { (( __TPATH_IS_WINDOWS )) && tpath._rooted "$__td_sx"; }; then
        __td_sx=''
    fi
}

# SUFFIX NAME... -> stdout: `stat`'s lines for the NAMEs ("SIZE MTIME MODE", the
# raw mode in octal, then SUFFIX) from __td_fx, which reads the names from its
# input: none is on a command line. rc = find's (1: a name it cannot read)
tdirectory._statFind() {
    local __td_x="$1"
    shift
    printf '%s\0' "$@" | "$__td_fx" -files0-from - -maxdepth 0 \( \
        -type f -printf "%s %Ts 10%04m$__td_x\\n" -o -type d -printf "%s %Ts 4%04m$__td_x\\n" \
        -o -type l -printf "%s %Ts 12%04m$__td_x\\n" -o -printf "%s %Ts 1%04m$__td_x\\n" \)
}

# FIRST NAME...: the entries from FIRST on, whose NAMEs got no answer, are '-' -
# but for one that is there all the same, as bash's own tests see it (the
# call was ended or could not run), or as `ls` does (a name these tests cannot
# reach: _lsKinds): that one keeps a kind and has no details, so
# that it is not taken for a vanished one. __td_bad += their count.
tdirectory._statGone() {
    local __td_i="$1" __td_n __td_p __td_lv
    shift
    for __td_n; do
        tdirectory._statDash "$__td_i" $(( __td_i + 1 ))
        __td_p="$__td_pfx$__td_n"
        if [[ -z "$__td_n" ]]; then :   # (a hole in the names)
        elif [[ -L "$__td_p" ]]; then __td_xk[__td_i]=l
        elif [[ -f "$__td_p" ]]; then __td_xk[__td_i]=f
        elif [[ -d "$__td_p" ]]; then __td_xk[__td_i]=d
        elif [[ -e "$__td_p" ]]; then __td_xk[__td_i]=o
        else
            tdirectory._lsKind "${__td_n#./}"
            if [[ -n "$__td_lv" ]]; then __td_xk[__td_i]=$__td_lv; fi
        fi
        __td_i=$(( __td_i + 1 ))
        __td_bad=$(( __td_bad + 1 ))
    done
}

# The Windows runtimes cut a name of more than 255 bytes in UTF-8 (Windows
# allows 255 characters) to 253 to 255 bytes (__TD_CUT_AWK), and nothing can be
# opened by what is left. readdir still tells what such an entry is, and `ls --file-type` prints
# that without a look at any entry.
# -> the caller's __td_lk[NAME] = the kinds of the entries `ls` calls NAME, a
# letter each (several long names may be cut to the same one), __td_lr = 1.
# Nothing on another system, or where DIR is not to be entered (no x bit: no
# entry can be reached then, whatever its name).
tdirectory._lsKinds() {
    [[ ${LC_ALL[@]@a} == *r* ]] || local LC_ALL=C
    local - IFS=$'\n' __td_o __td_v __td_u
    local -a __td_l=()
    __td_lr=1
    if (( ! __TPATH_IS_WINDOWS )) || [[ ! -x "$__td_cd" ]]; then return 0; fi
    set -f
    tdirectory._statsFind
    __td_u=ls
    if [[ "$__TD_ST_FIND" == */* ]]; then __td_u="${__TD_ST_FIND%/*}/ls"; fi
    __td_o=$("$__td_u" -AUN --file-type -- "$__td_pfx" 2>/dev/null) || return 0
    __td_l=( $__td_o )
    for __td_v in ${__td_l[@]+"${__td_l[@]}"}; do
        if [[ "$__td_v" == */ ]]; then __td_v=${__td_v%/}; __td_lk["$__td_v"]+=d
        else __td_lk["$__td_v"]+=f; fi
    done
    # (a file may end in the character that marks a link: only a name that is
    # not there without it)
    for __td_v in ${__td_l[@]+"${__td_l[@]}"}; do
        if [[ "$__td_v" != ?*[@=\|] ]]; then continue; fi
        __td_u=${__td_v%?}
        if [[ "${__td_lk["$__td_u"]-}" != *[df]* ]]; then
            if [[ "$__td_v" == *@ ]]; then __td_lk["$__td_u"]+=l; else __td_lk["$__td_u"]+=o; fi
        fi
    done
}

# NAME -> __td_lv = its kind as `ls` tells it, '' for a name it does not list;
# asked again for the same one: the next entry of that name
tdirectory._lsKind() {
    __td_lv=''
    if (( ! __td_lr )); then tdirectory._lsKinds; fi
    __td_lv="${__td_lk["$1"]-}"
    if (( ${#__td_lv} > 1 )); then __td_lk["$1"]=${__td_lv:1}; fi
    __td_lv=${__td_lv:0:1}
}

# FROM END: entries FROM..END-1 get kind '-' and empty details
tdirectory._statDash() {
    local __td_i
    for (( __td_i = $1; __td_i < $2; __td_i++ )); do
        __td_xk[__td_i]=- __td_xs[__td_i]='' __td_xt[__td_i]='' __td_xm[__td_i]=''
    done
}

# FIRST [HALVED]: one `stat` of the names in the caller's __td_a; their
# details go to FIRST, FIRST+1, ... A short answer means an entry vanished
# after the glob, or one that stat cannot read (Windows: a name of more than
# 255 bytes in UTF-8): the list is stat-ed once more with the names in the
# answer (_statNames), which tells the missing ones, however many. Where that
# does not help (a name with a newline, a list too long to exec) the list is
# halved and each half stat-ed again, down to single names: ~2 log2(n) calls
# an entry. No answer at all from a stat that ran (rc 1): no name can be
# read, no further call. What has no answer in the end is '-', unless it is
# there after all (_statGone).
# The old body's rule for a full answer: taken whatever stat's rc, but once
# halving (HALVED=1; the old body's one call per name) only with rc 0. When
# `cd` fails, DIR/NAME paths are stat-ed instead: Windows lets stat through
# a directory Cygwin's cd refuses (no x bit), as the old body did. rc 1 =
# DIR is gone: FIRST up to the caller's __td_e is then '-'.
tdirectory._statRun() {
    local IFS=$' \t\n' __td_f="$1" __td_h="${2:-0}" __td_c=${#__td_a[@]} __td_o __td_rc=0
    local __td_k __td_s __td_t __td_u __td_v __td_mp='*[!0-9a-fA-F]*'
    local -a __td_w=() __td_ms=()
    __td_o=$(if [[ -n "$__td_sx" ]] && builtin cd -P -- "$__td_cd"; then
            if [[ -n "$__td_fx" ]]; then tdirectory._statFind '' "${__td_a[@]}"
            else "$__td_sx" "$__tp_sf" "$__tp_sm" -- "${__td_a[@]}"; fi
        elif [[ -n "$__td_fx" ]]; then
            tdirectory._statFind '' "${__td_a[@]/#/"$__td_pfx"}" && exit
            [[ -d "$__td_cd" ]] || exit 97
            exit 1
        else
            stat "$__tp_sf" "$__tp_sm" -- "${__td_a[@]/#/"$__td_pfx"}" && exit
            [[ -d "$__td_cd" ]] || exit 97
            exit 1
        fi 2>/dev/null) || __td_rc=$?
    if (( __td_rc == 97 )) && [[ -z "$__td_o" ]]; then
        tdirectory._statDash "$__td_f" "$__td_e"
        return 1
    fi
    if (( __td_h == 0 && __td_c >= __TD_STAT_WHOLE )) && tdirectory._statAll; then
        return 0
    fi
    __td_w=( $__td_o )
    if (( ${#__td_w[@]} != 3 * __td_c || ( __td_h && __td_rc != 0 ) )); then
        if (( __td_c == 1 )) || (( ${#__td_w[@]} == 0 && __td_rc == 1 )); then
            tdirectory._statGone "$__td_f" "${__td_a[@]}"
            return 0
        fi
        if (( __td_h == 0 )) && tdirectory._statNames; then
            # (__td_o is a full answer now, its __td_ms-th lines made up)
            if (( __td_c < __TD_STAT_WHOLE )) || ! tdirectory._statAll; then
                __td_w=( $__td_o )
                tdirectory._statLoop
            fi
            for __td_k in "${__td_ms[@]}"; do
                tdirectory._statGone $(( __td_f + __td_k )) "${__td_a[__td_k]}"
            done
            return 0
        fi
        __td_w=( "${__td_a[@]}" )
        __td_k=$(( __td_c / 2 ))
        __td_a=( "${__td_w[@]:0:__td_k}" )
        tdirectory._statRun "$__td_f" 1 || return 1
        __td_a=( "${__td_w[@]:__td_k}" )
        tdirectory._statRun $(( __td_f + __td_k )) 1
        return
    fi
    tdirectory._statLoop
}

# The names of _statRun's __td_a stat-ed again, NAME after each line's fields
# (the lines come in the order of the names): -> __td_o = a line for every
# name, "0 0 0" for one stat gave none for, and __td_ms = those, counted from
# 0. rc 1, nothing changed: a name with a newline, or an answer that is not
# such lines in that order.
tdirectory._statNames() {
    [[ ${LC_ALL[@]@a} == *r* ]] || local LC_ALL=C
    local - IFS=$'\n' __td_p __td_i __td_j=0 __td_t __td_n
    local -a __td_l=() __td_r=() __td_g=()
    set -f   # (the answer is split unquoted, and names are in it)
    if [[ -z "$__td_sx" ]]; then return 1; fi
    IFS=/
    __td_n="${__td_a[*]}"
    IFS=$'\n'
    if [[ "$__td_n" == *$'\n'* ]]; then return 1; fi
    __td_n='%n'
    if (( __tp_sb == 8 )); then __td_n='%N'; fi
    __td_p=$(builtin cd -P -- "$__td_cd" || exit
        if [[ -n "$__td_fx" ]]; then tdirectory._statFind ' %p' "${__td_a[@]}"
        else "$__td_sx" "$__tp_sf" "$__tp_sm $__td_n" -- "${__td_a[@]}"; fi 2>/dev/null) || :
    __td_l=( $__td_p )
    if (( ${#__td_l[@]} == 0 )); then return 1; fi   # (no exec, maybe: nothing is known)
    for (( __td_i = 0; __td_i < __td_c; __td_i++ )); do
        __td_t="${__td_l[__td_j]-}" __td_n="${__td_a[__td_i]}"
        if [[ -n "$__td_n" ]] && [ "${__td_t#* * * }" = "$__td_n" ]; then
            __td_r+=( "${__td_t:0:${#__td_t} - ${#__td_n} - 1}" )
            __td_j=$(( __td_j + 1 ))
        else
            __td_r+=( '0 0 0' )
            __td_g+=( "$__td_i" )
        fi
    done
    if (( __td_j != ${#__td_l[@]} )); then return 1; fi
    __td_o="${__td_r[*]}"
    __td_ms=( ${__td_g[@]+"${__td_g[@]}"} )
}

# _statRun's answer __td_w (three fields a name) taken entry by entry
tdirectory._statLoop() {
    local __td_f="$__td_f"
    if (( __tp_sb == 8 )); then
        __td_mp='*[!0-7]*'
    fi
    # No call per entry. A field that is not a number (the guard that keeps a
    # stray token out of $(( ))) makes the entry '-'.
    for (( __td_k = 0; __td_k < 3 * __td_c; __td_f++, __td_k += 3 )); do
        __td_s=${__td_w[__td_k]} __td_t=${__td_w[__td_k + 1]} __td_v=${__td_w[__td_k + 2]}
        __td_u=${__td_t#-}
        if [[ "$__td_s" == *[!0-9]* || -z "$__td_u" || "$__td_u" == *[!0-9]* \
            || "$__td_v" == $__td_mp ]]; then
            tdirectory._statDash "$__td_f" $(( __td_f + 1 ))
            __td_bad=$(( __td_bad + 1 ))
            continue
        fi
        __td_v=$(( $__tp_sb#$__td_v ))
        __td_xk[__td_f]=${__TD_KINDS:(__td_v >> 12) & 15:1}
        __td_xs[__td_f]=$__td_s
        __td_xt[__td_f]=$__td_t
        # the permission bits as octal digits, as printf %o writes them
        __td_xm[__td_f]=$(( (__td_v >> 9 & 7) * 1000 + (__td_v >> 6 & 7) * 100 \
            + (__td_v >> 3 & 7) * 10 + (__td_v & 7) ))
    done
    return 0
}

# _statRun's answer __td_o taken whole, by array-wide expansions: no command
# per entry (one or two for its mode when there are more than two different
# ones). Only a plain answer: __td_c lines "SIZE MTIME MODE", every field a
# number, one blank between two; and only at the end of the four detail arrays (FIRST elements in each, none past FIRST - 1:
# `+=` appends). rc 1 = anything else, nothing changed: _statRun's loop takes
# the answer entry by entry, and decides what an odd line means. In the C
# locale unless readonly: the answer is ASCII, and bash's expansions there cost
# two thirds of what they do in a UTF-8 one.
tdirectory._statAll() {
    [[ ${LC_ALL[@]@a} == *r* ]] || local LC_ALL=C
    local IFS=$'\n' __td_j __td_d __td_v __td_n __td_mk __td_mb
    local -a __td_l=() __td_es=() __td_et=() __td_em=() __td_ek=() __td_ep=()
    local -A __td_dk=() __td_db=()
    if (( ${#__td_xk[@]} != __td_f || ${#__td_xs[@]} != __td_f || ${#__td_xt[@]} != __td_f || ${#__td_xm[@]} != __td_f )) \
        || [[ -n "${__td_xk[__td_f]+x}${__td_xs[__td_f]+x}${__td_xt[__td_f]+x}${__td_xm[__td_f]+x}" ]]; then
        return 1
    fi
    # (FIRST elements, but with a hole: one more would not land at FIRST)
    __td_xk+=( 0 ) __td_xs+=( 0 ) __td_xt+=( 0 ) __td_xm+=( 0 )
    __td_v="${__td_xk[__td_f]-}${__td_xs[__td_f]-}${__td_xt[__td_f]-}${__td_xm[__td_f]-}"
    unset '__td_xk[-1]' '__td_xs[-1]' '__td_xt[-1]' '__td_xm[-1]'
    if [[ "$__td_v" != 0000 ]]; then
        return 1
    fi
    # (an empty line would vanish in the split)
    if [[ "$__td_o" == $'\n'* || "$__td_o" == *$'\n\n'* ]]; then
        return 1
    fi
    __td_l=( $__td_o )
    if (( ${#__td_l[@]} != __td_c )); then
        return 1
    fi
    __td_es=( "${__td_l[@]%% *}" )
    __td_em=( "${__td_l[@]##* }" )
    __td_et=( "${__td_l[@]#* }" )
    __td_et=( "${__td_et[@]% *}" )
    # every size and time digits (a time may have one leading -), none empty
    __td_j=$'\n'"${__td_es[*]}"$'\n'"${__td_et[*]}"$'\n'
    __td_v="$__td_j"
    if [[ "$__td_v" == *-* ]]; then
        __td_l=( "${__td_et[@]#-}" )
        __td_v=$'\n'"${__td_es[*]}"$'\n'"${__td_l[*]}"$'\n'
    fi
    if [[ "$__td_v" == *[!0-9$'\n']* || "$__td_v" == *$'\n\n'* ]]; then
        return 1
    fi
    __td_v="${__td_em[*]}"
    if (( __tp_sb == 8 )); then
        if [[ "$__td_v" == *[!0-7$'\n']* ]]; then
            return 1
        fi
    elif [[ "$__td_v" == *[!0-9a-fA-F$'\n']* ]]; then
        return 1
    fi
    # The fields and two blanks a line must be the whole answer: a line of
    # fewer fields gave one of them twice. A mode may be empty here only: a
    # line of two fields and a blank at its end.
    if (( ${#__td_o} != ${#__td_j} + ${#__td_v} - 1 )) || [[ $'\n'"$__td_v"$'\n' == *$'\n\n'* ]]; then
        return 1
    fi
    __td_d="${__td_em[0]}"
    __td_l=( ${__td_em[@]#"$__td_d"} )
    __td_n=${#__td_l[@]}
    tdirectory._statMode "$__td_d"
    if (( __td_n == 0 )); then
        # one mode for all, a folder of plain files: nothing is left without it
        __td_ek=( "${__td_em[@]/*/$__td_mk}" )
        __td_ep=( "${__td_em[@]/*/$__td_mb}" )
    else
        # Two modes, files and folders: what is left is one text, N times. It
        # is a mode, not the end of one that starts as the first does, when
        # the lengths add up; and what the first mode is replaced by must not
        # look like the second.
        __td_j="${__td_l[0]}"
        __td_l=( ${__td_l[@]#"$__td_j"} )
        if (( ${#__td_l[@]} == 0 && ${#__td_v} == (__td_c - __td_n) * ${#__td_d} + __td_n * ${#__td_j} + __td_c - 1 )) \
            && [[ "$__td_mk" != "$__td_j"* && "$__td_mb" != "$__td_j"* ]]; then
            __td_ek=( "${__td_em[@]/#"$__td_d"/$__td_mk}" )
            __td_ep=( "${__td_em[@]/#"$__td_d"/$__td_mb}" )
            tdirectory._statMode "$__td_j"
            __td_ek=( "${__td_ek[@]/#"$__td_j"/$__td_mk}" )
            __td_ep=( "${__td_ep[@]/#"$__td_j"/$__td_mb}" )
        else
            # More (/etc, /dev): each entry's mode looked up. (The table is
            # keyed by the digits: too many of them are a negative number.)
            __td_n=0
            for __td_d in "${__td_em[@]}"; do
                if [[ -z "${__td_dk["$__td_d"]-}" ]]; then
                    tdirectory._statMode "$__td_d"
                    __td_dk["$__td_d"]=$__td_mk __td_db["$__td_d"]=$__td_mb
                fi
                __td_ek[__td_n]=${__td_dk["$__td_d"]} __td_ep[__td_n++]=${__td_db["$__td_d"]}
            done
        fi
    fi
    __td_xk+=( "${__td_ek[@]}" )
    __td_xs+=( "${__td_es[@]}" )
    __td_xt+=( "${__td_et[@]}" )
    __td_xm+=( "${__td_ep[@]}" )
}

# MODE (digits of base __tp_sb) -> __td_mk = its kind, __td_mb = its permission
# bits as octal digits, as _statRun's loop has them
tdirectory._statMode() {
    local __td_m=$(( $__tp_sb#$1 ))
    __td_mk=${__TD_KINDS:(__td_m >> 12) & 15:1}
    __td_mb=$(( (__td_m >> 9 & 7) * 1000 + (__td_m >> 6 & 7) * 100 + (__td_m >> 3 & 7) * 10 + (__td_m & 7) ))
}

# Drop the '-' entries from the five __td_x* arrays and close the holes a
# partial listing left: an entry never stat-ed keeps empty details.
# -> __td_n = the new count.
tdirectory._compact() {
    local IFS= __td_i __td_k
    local -a __td_cn=() __td_ck=() __td_cs=() __td_ct=() __td_cm=()
    __td_n=${#__td_xn[@]}
    if (( ${#__td_xk[@]} == __td_n )) && [[ "${__td_xk[*]}" != *-* ]]; then
        return 0
    fi
    if tdirectory._compactFew; then
        return 0
    fi
    for (( __td_i = 0; __td_i < __td_n; __td_i++ )); do
        __td_k=${__td_xk[__td_i]-}
        if [[ "$__td_k" == "-" ]]; then
            continue
        fi
        __td_cn+=( "${__td_xn[__td_i]}" )
        __td_ck+=( "$__td_k" )
        __td_cs+=( "${__td_xs[__td_i]-}" )
        __td_ct+=( "${__td_xt[__td_i]-}" )
        __td_cm+=( "${__td_xm[__td_i]-}" )
    done
    __td_xn=( ${__td_cn[@]+"${__td_cn[@]}"} )
    __td_xk=( ${__td_ck[@]+"${__td_ck[@]}"} )
    __td_xs=( ${__td_cs[@]+"${__td_cs[@]}"} )
    __td_xt=( ${__td_ct[@]+"${__td_ct[@]}"} )
    __td_xm=( ${__td_cm[@]+"${__td_cm[@]}"} )
    __td_n=${#__td_xn[@]}
}

# _compact's work without a loop over the entries: at most 64 of them are '-'
# and the five arrays have no hole. rc 1 = not so, nothing changed.
tdirectory._compactFew() {
    [[ ${LC_ALL[@]@a} == *r* ]] || local LC_ALL=C
    local IFS= __td_v __td_g __td_p=0
    local -a __td_i=() __td_h=()
    for __td_g in __td_xn __td_xk __td_xs __td_xt __td_xm; do
        local -n __td_rr=$__td_g
        __td_i=( "${!__td_rr[@]}" )
        unset -n __td_rr
        if (( ${#__td_i[@]} != __td_n || __td_i[-1] != __td_n - 1 )); then return 1; fi
    done
    __td_v="${__td_xk[*]}"
    if (( ${#__td_v} != __td_n )); then return 1; fi   # (a kind '': an entry never stat-ed)
    while [[ "$__td_v" == *-* ]]; do
        if (( ${#__td_h[@]} == 64 )); then return 1; fi
        __td_g="${__td_v%%-*}"
        __td_p=$(( __td_p + ${#__td_g} ))
        __td_h+=( "$__td_p" )
        __td_p=$(( __td_p + 1 ))
        __td_v="${__td_v:${#__td_g} + 1}"
    done
    for __td_g in "${__td_h[@]}"; do
        unset "__td_xn[$__td_g]" "__td_xk[$__td_g]" "__td_xs[$__td_g]" "__td_xt[$__td_g]" "__td_xm[$__td_g]"
    done
    __td_xn=( ${__td_xn[@]+"${__td_xn[@]}"} )
    __td_xk=( ${__td_xk[@]+"${__td_xk[@]}"} )
    __td_xs=( ${__td_xs[@]+"${__td_xs[@]}"} )
    __td_xt=( ${__td_xt[@]+"${__td_xt[@]}"} )
    __td_xm=( ${__td_xm[@]+"${__td_xm[@]}"} )
    __td_n=${#__td_xn[@]}
}

# ===========================================================================
# Method bodies (real bash functions; extracted by `build`)
# ===========================================================================

# ---- lifecycle ------------------------------------------------------------

tdirectory.createDirectory() {
    local dir_path="${1:-}"
    if [[ -z "$dir_path" ]]; then
        tdirectory._debug "Error: Directory path cannot be empty"
        tpath._ret "" 1
        return 1
    fi
    if ! mkdir -p -- "$dir_path" 2>/dev/null; then
        tdirectory._debug "Error: cannot create directory: $dir_path"
        tpath._ret "" 1
        return 1
    fi
    tpath._ret ""
}

# G6-04: `rm -rf -- "lnk/"` on a DIRECTORY SYMLINK deletes the TARGET's
# contents and leaves the link — a trailing slash makes rm follow the link.
# R13: strip the trailing separators first, and if what is left is a symlink,
# remove the LINK and nothing else.
tdirectory.delete() {
    local dir_path="${1:-}" recursive="${2:-true}" __td_r
    local __td_g_dot __td_g_fail __td_g_ext __td_p __td_empty=0
    if [[ -z "$dir_path" ]]; then
        tdirectory._debug "Error: Directory path cannot be empty"
        tpath._ret "" 1
        return 1
    fi
    tdirectory._trimSeps "$dir_path"
    if [[ -z "$__td_r" ]]; then
        # the argument was nothing but separators - refuse, do not delete /
        tdirectory._debug "Error: refusing to delete the root: $dir_path"
        tpath._ret "" 1
        return 1
    fi
    dir_path="$__td_r"
    if [[ -L "$dir_path" ]]; then
        if rm -- "$dir_path" 2>/dev/null; then
            tpath._ret ""
            return 0
        fi
        tdirectory._debug "Error: cannot remove link: $dir_path"
        tpath._ret "" 1
        return 1
    fi
    if [[ ! -d "$dir_path" ]]; then
        tdirectory._debug "Error: Directory does not exist: $dir_path"
        tpath._ret "" 1
        return 1
    fi
    if [[ "$recursive" == "true" ]]; then
        if rm -rf -- "$dir_path" 2>/dev/null; then
            tpath._ret ""
            return 0
        fi
        tdirectory._debug "Error: cannot remove directory: $dir_path"
        tpath._ret "" 1
        return 1
    fi
    # non-recursive: the directory must be empty, dot-entries included (G6-09)
    tdirectory._globOn
    for __td_p in "$dir_path"/*; do
        if [[ -e "$__td_p" || -L "$__td_p" ]]; then
            __td_empty=1
            break
        fi
    done
    tdirectory._globOff
    if (( __td_empty )); then
        tdirectory._debug "Error: Directory is not empty: $dir_path"
        tpath._ret "" 1
        return 1
    fi
    if rmdir -- "$dir_path" 2>/dev/null; then
        tpath._ret ""
        return 0
    fi
    tdirectory._debug "Error: cannot remove directory: $dir_path"
    tpath._ret "" 1
    return 1
}

# exists PATH [FOLLOWLINK=true]
# G6-24: the FollowLink argument was accepted and ignored. `[[ -d ]]` always
# follows, so "do not follow" has to exclude a symlink itself.
tdirectory.exists() {
    local dir_path="${1:-}" follow="${2:-true}"
    if [[ -z "$dir_path" ]]; then
        tpath._retBool 1
        return $?
    fi
    if [[ "$follow" == "false" ]] && [[ -L "$dir_path" ]]; then
        tpath._retBool 1
        return $?
    fi
    if [[ -d "$dir_path" ]]; then
        tpath._retBool 0
    else
        tpath._retBool 1
    fi
}

# G6-10: `cp -r -- src dst` NESTS the source when dst already exists
# (dst/src/a.txt). R13: an existing destination receives the CONTENTS.
tdirectory.copy() {
    local source_dir="${1:-}" dest_dir="${2:-}"
    if [[ -z "$source_dir" || -z "$dest_dir" ]]; then
        tdirectory._debug "Error: Source and destination paths cannot be empty"
        tpath._ret "" 1
        return 1
    fi
    if [[ ! -d "$source_dir" ]]; then
        tdirectory._debug "Error: Source directory does not exist: $source_dir"
        tpath._ret "" 1
        return 1
    fi
    if [[ -e "$dest_dir" ]]; then
        if [[ ! -d "$dest_dir" ]]; then
            tdirectory._debug "Error: Destination is not a directory: $dest_dir"
            tpath._ret "" 1
            return 1
        fi
        # `src/.` copies the CONTENTS, dot-entries included
        if ! cp -r -- "$source_dir/." "$dest_dir" 2>/dev/null; then
            tdirectory._debug "Error: copy failed: $source_dir -> $dest_dir"
            tpath._ret "" 1
            return 1
        fi
        tpath._ret ""
        return 0
    fi
    if ! cp -r -- "$source_dir" "$dest_dir" 2>/dev/null; then
        tdirectory._debug "Error: copy failed: $source_dir -> $dest_dir"
        tpath._ret "" 1
        return 1
    fi
    tpath._ret ""
}

# G6-16: `$(ls -A "$dir")` forked on every call — 73 ms per 200. A glob loop
# with dotglob answers the same question with no process at all, and agrees
# with the listings about dot-entries (G6-09).
tdirectory.isEmpty() {
    local dir_path="${1:-}" __td_p __td_empty=0
    local __td_g_dot __td_g_fail __td_g_ext
    if [[ -z "$dir_path" || ! -d "$dir_path" ]]; then
        tpath._retBool 1
        return $?
    fi
    tdirectory._globOn
    for __td_p in "$dir_path"/*; do
        if [[ -e "$__td_p" || -L "$__td_p" ]]; then
            __td_empty=1
            break
        fi
    done
    tdirectory._globOff
    if (( __td_empty )); then
        tpath._retBool 1
    else
        tpath._retBool 0
    fi
}

# G6-10: an existing destination made `mv` nest the source inside it. R13: an
# existing destination is rc 1, the source is left alone.
tdirectory.move() {
    local source_dir="${1:-}" dest_dir="${2:-}"
    if [[ -z "$source_dir" || -z "$dest_dir" ]]; then
        tdirectory._debug "Error: Source and destination paths cannot be empty"
        tpath._ret "" 1
        return 1
    fi
    if [[ ! -d "$source_dir" ]]; then
        tdirectory._debug "Error: Source directory does not exist: $source_dir"
        tpath._ret "" 1
        return 1
    fi
    if [[ -e "$dest_dir" ]]; then
        tdirectory._debug "Error: Destination already exists: $dest_dir"
        tpath._ret "" 1
        return 1
    fi
    if ! mv -- "$source_dir" "$dest_dir" 2>/dev/null; then
        tdirectory._debug "Error: move failed: $source_dir -> $dest_dir"
        tpath._ret "" 1
        return 1
    fi
    tpath._ret ""
}

# ---- path analysis (delegates to the tpath helpers, not to its members, so
#      nothing forks and nothing prints twice under $( ) — G6-16) ------------

tdirectory.isRelativePath() {
    if tpath._rooted "${1:-}"; then
        tpath._retBool 1
    else
        tpath._retBool 0
    fi
}

tdirectory.getDirectoryRoot() {
    local __tp_r
    tpath._pathRoot "${1:-}"
    tpath._ret "$__tp_r"
}

tdirectory.getParent() {
    local path="${1:-}" __tp_r
    if [[ "$path" == "." ]]; then
        path="$PWD"
    fi
    tpath._dirName "$path"
    tpath._ret "$__tp_r"
}

# ---- current directory / drives -------------------------------------------

tdirectory.getCurrentDirectory() {
    tpath._ret "$PWD"
}

# The thin static dispatcher does not run the body in a subshell, so this `cd`
# still takes effect in the CALLER's shell. `--`, so a leading-dash path is a
# path and not an option (G6-11: `setCurrentDirectory -` used to mean $OLDPWD).
tdirectory.setCurrentDirectory() {
    local dir_path="${1:-}"
    if [[ -z "$dir_path" ]]; then
        tdirectory._debug "Error: Directory path cannot be empty"
        tpath._ret "" 1
        return 1
    fi
    # `cd -- -` still means $OLDPWD: unlike rm/cp/mv, bash's cd reads a lone
    # `-` as the previous directory even after `--` (measured on 5.2 and 5.3).
    # A path API must mean the DIRECTORY named `-`, so spell it out. This is
    # the half of G6-11 that adding `--` in P1 could not fix.
    if [[ "$dir_path" == "-" ]]; then
        dir_path="./-"
    fi
    if ! cd -- "$dir_path" >/dev/null 2>&1; then
        tdirectory._debug "Error: cannot change directory: $dir_path"
        tpath._ret "" 1
        return 1
    fi
    tpath._ret "$PWD"
}

# G6-16: `$(uname -s)` forked on every call; the platform is a load-time
# constant that tpath already computed.
tdirectory.getLogicalDrives() {
    local drives="" letter
    if (( __TPATH_IS_WINDOWS == 0 )); then
        tpath._ret "/"
        return 0
    fi
    for letter in {C..Z}; do
        if [[ -d "$__TPATH_DRIVE_ROOT${letter,}" ]]; then
            drives="${drives}${letter}: "
        fi
    done
    tpath._ret "${drives% }"
}

# ---- listing ---------------------------------------------------------------
# DIR [PATTERN] [TopDirectoryOnly|AllDirectories] [OUTARRAY]

tdirectory.getDirectories() {
    tdirectory._list d "${1:-}" "${2:-*}" "${3:-TopDirectoryOnly}" "${4:-}"
}

tdirectory.getFiles() {
    tdirectory._list f "${1:-}" "${2:-*}" "${3:-TopDirectoryOnly}" "${4:-}"
}

tdirectory.getFileSystemEntries() {
    tdirectory._list e "${1:-}" "${2:-*}" "${3:-TopDirectoryOnly}" "${4:-}"
}

# getEntriesInfo DIR PREFIX [PATTERN] (a kcl extension): every entry of DIR,
# not recursive, with its details in five parallel caller arrays:
#   PREFIX_name   the entry name, without the directory
#   PREFIX_kind   f regular file, d directory, l symlink, o other (FIFO, ...)
#   PREFIX_size   bytes
#   PREFIX_mtime  the write time in epoch seconds
#   PREFIX_mode   the permission bits in octal: 644, 755, 4755
# RESULT = the count. The details are the entry's OWN, as `ls -l` shows them:
# a symlink is kind l with the link's size, and `[[ -d DIR/NAME ]]` tells
# where it points without a fork. Unlike getFileSystemEntries this lists
# every entry - a broken link, a FIFO, a socket too.
#
# Name order: the glob's, in the caller's locale (bash 5.3: also its
# GLOBSORT). A caller that wants byte order sets GLOBSORT= once at the top
# level and wraps the call in `local LC_ALL=C`; not `local GLOBSORT=`, whose
# restore on return switches an imported GLOBSORT on (README).
#
# Cost: a glob, then `stat` in a `cd` into DIR with the bare names, one call
# per __TD_STAT_CHUNK name characters: one fork for a directory of a few
# thousand entries, the details parsed without a call per entry.
# An entry that disappears between the glob and the stat shortens stat's
# answer; that call's names are then halved and stat-ed again until the
# vanished entry stands alone, and it is dropped.
tdirectory.getEntriesInfo() {
    local __td_r __td_cd __td_pfx __td_n __td_bad=0
    local __tp_sf __tp_sm __tp_sb
    local -a __td_xn=() __td_xk=() __td_xs=() __td_xt=() __td_xm=()
    tdirectory._entriesArgs "${1:-}" "${2:-}" || return
    tdirectory._entriesGlob "${3:-*}"
    __td_n=${#__td_xn[@]}
    if (( __td_n > 0 )); then
        if ! tpath._statInfoFmt; then
            tdirectory._debug "Error: no usable stat"
            tpath._ret "" 1
            return 1
        fi
        # rc 1 (DIR gone since the check): '-' from the failing call on
        tdirectory._statRange 0 "$__td_n" || :
        tdirectory._compact
    fi
    local -n __td_rn="${2}_name" __td_rk="${2}_kind" __td_rs="${2}_size" \
        __td_rt="${2}_mtime" __td_rm="${2}_mode"
    __td_rn=( ${__td_xn[@]+"${__td_xn[@]}"} )
    __td_rk=( ${__td_xk[@]+"${__td_xk[@]}"} )
    __td_rs=( ${__td_xs[@]+"${__td_xs[@]}"} )
    __td_rt=( ${__td_xt[@]+"${__td_xt[@]}"} )
    __td_rm=( ${__td_xm[@]+"${__td_xm[@]}"} )
    tpath._ret "$__td_n"
}

# ---- the same listing in slices (a kcl extension), for a caller that must
#      stay responsive (an fv app between event polls): -------------------
#
#     tdirectory.entriesBegin "$dir" P || return; n=$RESULT     # the glob
#     for (( f = 0; f < n; f += 2000 )); do
#         tdirectory.entriesStat P "$f" 2000      # details of f..f+1999
#     done
#     tdirectory.entriesEnd P                    # = getEntriesInfo's arrays
#
# entriesBegin DIR PREFIX [PATTERN]: the glob only. PREFIX_name = the names,
# PREFIX_kind/_size/_mtime/_mode emptied (a re-Begin with the same PREFIX
# starts over), PREFIX_dir = DIR (trailing separators trimmed; a relative
# DIR made absolute with $PWD): the state the other two read, so it lives
# where the arrays live (a caller's local PREFIX_dir keeps it local). RESULT
# = the count. Errors as getEntriesInfo:
# rc 1 a bad DIR, rc 2 a bad PREFIX; nothing is changed then.
tdirectory.entriesBegin() {
    local __td_r __td_cd __td_pfx
    tdirectory._entriesArgs "${1:-}" "${2:-}" || return
    local -n __td_xn="${2}_name" __td_xk="${2}_kind" __td_xs="${2}_size" \
        __td_xt="${2}_mtime" __td_xm="${2}_mode"
    tdirectory._entriesGlob "${3:-*}"
    __td_xk=() __td_xs=() __td_xt=() __td_xm=()
    # a relative DIR is kept against today's directory: a cd before
    # entriesStat must not change what it reads
    if [[ "$__td_cd" != "$__td_r" && "$PWD" == /* ]]; then
        __td_r="${PWD%/}/$__td_r"
    fi
    printf -v "${2}_dir" '%s' "$__td_r"
    tpath._ret "${#__td_xn[@]}"
}

# entriesKinds PREFIX: the kinds alone, of every name at once, as the directory
# itself tells them: one `find` that reads no entry, so it costs the same for a
# folder nobody has read since the start, where Windows takes 2 to 7 ms for the
# first `stat` of a file (36 000 names: 0.1 s). The other three arrays are ''
# for every name; entriesStat fills them later, range by range. An entry gone
# since the glob may be told as f. One that the Windows runtimes cannot open
# (a name of more than 255 bytes) has its kind all the same (_lsKinds).
# RESULT = the count. rc 1, nothing changed:
# no entriesBegin for PREFIX, no find with -printf (macOS, the BSDs, busybox),
# a find that failed; rc 2 a bad PREFIX.
tdirectory.entriesKinds() {
    local __td_o __td_i __td_cd __td_pfx __td_n __td_lr=0 __td_cut=0
    tdirectory._entriesPrefix "${1:-}" || return
    local -n __td_xd="${1}_dir" __td_xn="${1}_name" __td_xk="${1}_kind" \
        __td_xs="${1}_size" __td_xt="${1}_mtime" __td_xm="${1}_mode"
    local -a __td_l=()
    local -A __td_g=() __td_lk=()
    if [[ -z "${__td_xd:-}" ]]; then
        tdirectory._debug "Error: no entriesBegin for '$1'"
        tpath._ret "" 1
        return 1
    fi
    __td_n=${#__td_xn[@]}
    if (( __td_n == 0 )); then
        tpath._ret 0
        return 0
    fi
    tdirectory._statsFind
    tdirectory._dirForms "$__td_xd"
    # (DIR/ with its slash: a link to a directory is gone through. A `/` ends
    # each name, which can hold none; the dot says that find ended well)
    __td_o=$("$__TD_ST_FIND" "$__td_pfx" -mindepth 1 -maxdepth 1 ! -type f -printf '%y%f/' 2>/dev/null && printf '.') || __td_o=''
    if [[ "$__td_o" != *. ]] && (( __TPATH_IS_WINDOWS )); then
        # (it passes over what it cannot find, and fails for any other reason)
        __td_o=$("$__TD_ST_FIND" "$__td_pfx" -ignore_readdir_race -mindepth 1 -maxdepth 1 ! -type f -printf '%y%f/' 2>/dev/null && printf '.') || __td_o=''
        __td_cut=1
    fi
    if [[ "$__td_o" != *. ]] || ! tdirectory._kindsOf "${__td_o%.}"; then
        tdirectory._debug "Error: no usable find for '$__td_xd'"
        tpath._ret "" 1
        return 1
    fi
    if (( __td_cut )); then tdirectory._kindsCut; fi
    tpath._ret "$__td_n"
}

# The entries find passed over -> their kinds in entriesKinds' arrays: those
# `ls` does not call plain files and bash's own tests cannot reach either (few
# are asked: a test opens the file on Windows)
tdirectory._kindsCut() {
    local __td_v __td_lv
    tdirectory._lsKinds
    for __td_i in "${!__td_xn[@]}"; do
        __td_v="${__td_xn[__td_i]}"
        if [[ "${__td_lk["$__td_v"]-}" != *[dlo]* || -n "${__td_g["$__td_v"]-}" ]]; then continue; fi
        if [[ -e "$__td_pfx$__td_v" || -L "$__td_pfx$__td_v" ]]; then continue; fi
        tdirectory._lsKind "$__td_v"
        __td_xk[__td_i]=$__td_lv
    done
}

# find's answer (KIND NAME / ...) -> entriesKinds' arrays; rc 1, nothing
# changed: a kind find could not tell
tdirectory._kindsOf() {
    [[ ${LC_ALL[@]@a} == *r* ]] || local LC_ALL=C
    local - IFS=/ __td_v
    set -f
    __td_l=( $1 )
    for __td_v in ${__td_l[@]+"${__td_l[@]}"}; do
        case "${__td_v:0:1}" in
            d|l) __td_g["${__td_v:1}"]=${__td_v:0:1} ;;
            [pscbD]) __td_g["${__td_v:1}"]=o ;;
            *) return 1 ;;
        esac
    done
    __td_xk=( "${__td_xn[@]/*/f}" )
    __td_xs=( "${__td_xn[@]/*/}" )
    __td_xt=( "${__td_xs[@]}" )
    __td_xm=( "${__td_xs[@]}" )
    if (( ${#__td_g[@]} )); then
        for __td_i in "${!__td_xn[@]}"; do
            __td_v="${__td_g["${__td_xn[__td_i]}"]-}"
            if [[ -n "$__td_v" ]]; then __td_xk[__td_i]=$__td_v; fi
        done
    fi
}

# The sh text of entriesSizes: TOOLS AWK ROBOCOPY DIR [MASK...]. robocopy /L lists DIR
# (nothing is copied) into a file of UTF-16, on a pipe its names would come
# in the console's code page, with `?` for what that lacks. The shell is in
# C.UTF-8: in the C locale cygpath spoils a path that is not ASCII. -> `SIZE MTIME/NAME/`
# for each file, `.` at the end. A NAME of more than 255 bytes is cut as
# these runtimes do it; `SIZE MTIME;SIZE MTIME/NAME/` for several that are then the same
__TD_SZ_SH='
b=$1 a=$2 k=$3 d=$4
shift 4
f=$("$b/mktemp") || exit 1
trap "\"$b/rm\" -f \"$f\"" 0
trap "exit 1" 1 2 15
MSYS2_ARG_CONV_EXCL="*" "$k" "$("$b/cygpath" -w -- "$d")" "C:\\kcl-no-such-folder" "$@" /L /LEV:1 /XJ /BYTES /TS \
    /NC /NDL /NJH /NJS /NP /R:0 /W:0 "/UNILOG:$("$b/cygpath" -w "$f")" </dev/null >/dev/null
if [ $? -ge 8 ]; then exit 1; fi
env LC_ALL=C "$b/gawk" "$a" "$f" && echo .
'
# A line: tab, blanks, tab, tab, SIZE yyyy/mm/dd hh:mm:ss (UTC), tab, DIR\NAME.
# A name of plain ASCII loses its zero bytes at once, another goes through dec
# (UTF-16 -> UTF-8; U+F001..U+F07F are Cygwin'\''s stand-ins for the characters
# Windows does not allow in a name)
# cut: a name as these runtimes give it (O the bytes' numbers). More than 255
# bytes: 255 of them, but a character that lacks more than one byte then goes
# whole, so 253 to 255 are left (measured, Git-bash and Cygwin)
__TD_CUT_AWK='
function cut(x,   n) {
    if (length(x) < 256) return x
    n = 257
    while (O[substr(x, n, 1)] > 127 && O[substr(x, n, 1)] < 192) n--
    return substr(x, 1, n < 257 ? n - 1 : 255)
}
'
__TD_SZ_AWK="$__TD_CUT_AWK"'
function dec(x,   n, i, u, v, r) {
    n = length(x); r = ""
    for (i = 1; i < n; i += 2) {
        u = O[substr(x, i, 1)] + 256 * O[substr(x, i + 1, 1)]
        if (u > 61440 && u < 61568) u -= 61440
        if (u < 128) r = r C[u]
        else if (u < 2048) r = r C[192 + int(u / 64)] C[128 + u % 64]
        else if (u < 55296 || u > 57343) r = r C[224 + int(u / 4096)] C[128 + int(u / 64) % 64] C[128 + u % 64]
        else {
            i += 2
            v = O[substr(x, i, 1)] + 256 * O[substr(x, i + 1, 1)]
            if (u > 56319 || v < 56320 || v > 57343) return ""
            u = 65536 + (u - 55296) * 1024 + v - 56320
            r = r C[240 + int(u / 262144)] C[128 + int(u / 4096) % 64] C[128 + int(u / 64) % 64] C[128 + u % 64]
        }
    }
    return r
}
BEGIN {
    RS = "\r\0\n\0"
    for (i = 0; i < 256; i++) { C[i] = sprintf("%c", i); O[C[i]] = i }
}
match($0, /^([ -~\t]\0)*\t\0/) {
    h = substr($0, 1, RLENGTH); x = substr($0, RLENGTH + 1)
    if (!l) { l = length(x); while (l > 0 && substr(x, l - 1, 2) != "\\\0") l -= 2 }
    x = substr(x, l + 1)
    gsub(/\0/, "", h)
    if (!match(h, /[0-9]+ +[0-9]+\/[0-9]+\/[0-9]+ +[0-9]+:[0-9]+:[0-9]+/)) next
    h = substr(h, RSTART, RLENGTH); s = h; sub(/ .*/, "", s); sub(/^[0-9]+ +/, "", h); gsub(/[\/:]/, " ", h)
    if (x ~ /^([ -~]\0)+$/) gsub(/\0/, "", x); else x = dec(x)
    if (length(x) > 252) { x = cut(x); V[x] = (x in V ? V[x] ";" : "") s " " mktime(h, 1) }
    else if (x != "") printf "%s %d/%s/", s, mktime(h, 1), x
}
END { for (x in V) printf "%s/%s/", V[x], x }
'

# entriesSizes PREFIX: the size and the time of every file (kind f: after
# entriesKinds) at once, as the directory itself tells them, on the Windows
# runtimes: no file is opened, so it costs the same for a folder nobody has read
# lately (entriesKinds' reason; 9906 files: 1.5 s). The modes, and all of the
# other kinds, stay as they are. RESULT = the files told; one that is not (its
# entry changed since the glob) stays as it was. Names of more than 255 bytes
# are told too, which no `stat` can do; several that are the same when cut get
# their sizes in turn. A list of up to 64 such names alone is asked for by name:
# the rest of a large folder is not listed then. A directory may tell an old
# size of a file that is open for writing or has several hard links. rc 1,
# nothing changed: no entriesBegin for PREFIX, another system, no robocopy
# or gawk, a call that failed; rc 2 a bad PREFIX.
tdirectory.entriesSizes() {
    local __td_o='' __td_i __td_cd __td_pfx __td_n __td_c=0 __td_r="${SYSTEMROOT:-${WINDIR:-C:/Windows}}" __td_b
    tdirectory._entriesPrefix "${1:-}" || return
    local -n __td_xd="${1}_dir" __td_xn="${1}_name" __td_xk="${1}_kind" \
        __td_xs="${1}_size" __td_xt="${1}_mtime"
    local -a __td_l=()
    local -A __td_g=()
    if [[ -z "${__td_xd:-}" ]]; then
        tdirectory._debug "Error: no entriesBegin for '$1'"
        tpath._ret "" 1
        return 1
    fi
    __td_n=${#__td_xn[@]}
    if (( __TPATH_IS_WINDOWS && __td_n )); then
        if (( __td_n <= 64 )); then tdirectory._sizesMasks; fi
        tdirectory._statsFind
        tdirectory._dirForms "$__td_xd"
        __td_r="${__td_r//\\//}/System32/robocopy.exe" __td_b="${__TD_ST_FIND%/*}"
        if [[ -x "$__td_r" && -x "$__td_b/gawk" ]]; then
            __td_o=$(env LC_ALL=C.UTF-8 sh -c "$__TD_SZ_SH" tdirectory "$__td_b" "$__TD_SZ_AWK" "$__td_r" "$__td_pfx" ${__td_l[@]+"${__td_l[@]}"} 2>/dev/null) || __td_o=''
        fi
    fi
    if [[ "$__td_o" != *. ]] && (( __td_n || ! __TPATH_IS_WINDOWS )); then
        tdirectory._debug "Error: the directory's own sizes cannot be read for '$__td_xd'"
        tpath._ret "" 1
        return 1
    fi
    tdirectory._sizesOf "${__td_o%.}"
    tpath._ret "$__td_c"
}

# -> __td_l = a mask for each name when every one has 253 bytes or more (only then: a
# virus scanner judges the names on a command line), else empty: the first 200
# bytes, down to the last whole character, and `*`; `?` for what no Windows name
# holds (Cygwin has its own characters for it there) and for a leading `-`
tdirectory._sizesMasks() {
    [[ ${LC_ALL[@]@a} == *r* ]] || local LC_ALL=C
    local __td_v
    for __td_v in "${__td_xn[@]}"; do
        if (( ${#__td_v} < 253 )); then __td_l=(); return 0; fi
        __td_v=${__td_v:0:200}
        while [[ "$__td_v" == *[$'\x80'-$'\xbf'] ]]; do __td_v=${__td_v%?}; done
        __td_v=${__td_v%?} __td_v=${__td_v//[\"*:<>|\\[:cntrl:]]/?}
        __td_l+=( "${__td_v/#-/?}*" )
    done
}

# the answer (SIZE MTIME / NAME / ...) -> entriesSizes' arrays; __td_c = the count
tdirectory._sizesOf() {
    [[ ${LC_ALL[@]@a} == *r* ]] || local LC_ALL=C
    local - IFS=/ __td_v
    set -f
    __td_l=( $1 )
    for (( __td_i = 1; __td_i < ${#__td_l[@]}; __td_i += 2 )); do
        __td_g["${__td_l[__td_i]}"]=${__td_l[__td_i - 1]}
    done
    for __td_i in "${!__td_xn[@]}"; do
        if [[ "${__td_xk[__td_i]-}" != f ]]; then continue; fi
        __td_v="${__td_g["${__td_xn[__td_i]}"]-}"
        if [[ -n "$__td_v" ]]; then
            if [[ "$__td_v" == *';'* ]]; then
                __td_g["${__td_xn[__td_i]}"]=${__td_v#*;}
                __td_v=${__td_v%%;*}
            fi
            __td_xs[__td_i]=${__td_v%% *} __td_xt[__td_i]=${__td_v#* }
            __td_c=$(( __td_c + 1 ))
        fi
    done
}

# The sh text of entriesFull: TOOLS AWK CMD DIR. cmd's own `dir` in UTF-16 (/u), DIR
# as \\?\..., so that its length does not matter: folders, files, links, a
# line `/` after each (no name is that). DIR goes in a variable, put in after cmd has read
# its line (/v:on): a %, & or ! in it means nothing there. `dir` takes no network path in that
# form (\\?\UNC\...), so Windows PowerShell lists such a DIR, in the same way
__TD_FN_SH='
b=$1 a=$2 c=$3
unset DIRCMD
d=$("$b/cygpath" -w -- "$4") || exit 1
case $d in
    "\\\\?\\"*) ;;
    "\\\\"*) d="\\\\?\\UNC\\${d#??}" ;;
    *) d="\\\\?\\$d" ;;
esac
export MSYS2_ARG_CONV_EXCL="*" MSYS2_ENV_CONV_EXCL="*"
case $d in
    "\\\\?\\UNC\\"*)
        KCL_D=$d "${c%/*}/WindowsPowerShell/v1.0/powershell.exe" -NoLogo -NoProfile -NonInteractive -Command "trap { exit 3 }
            \$t = New-Object Text.StringBuilder; \$n = [string][char]13 + [char]10
            \$x = (New-Object IO.DirectoryInfo \$env:KCL_D).GetFileSystemInfos()
            foreach (\$k in 16, 0, 1024) {
                foreach (\$e in \$x) {
                    \$a = [int]\$e.Attributes
                    if (\$a -band 1024) { \$a = 1024 } else { \$a = \$a -band 16 }
                    if (\$a -eq \$k -and \$e.Name.Length -gt 80) { [void]\$t.Append(\$e.Name).Append(\$n) }
                }
                [void]\$t.Append([char]47).Append(\$n)
            }
            \$t = [Text.Encoding]::Unicode.GetBytes(\$t.ToString()); [Console]::OpenStandardOutput().Write(\$t, 0, \$t.Length)" </dev/null 2>/dev/null ;;
    *)
        KCL_D="\"$d\"" "$c" /u /d /v:on /c \
            "dir /b /a:d-l !KCL_D!&echo /&dir /b /a:-d-l !KCL_D!&echo /&dir /b /a:l !KCL_D!&echo /" </dev/null 2>/dev/null ;;
esac | env LC_ALL=C "$b/gawk" "$a" && echo .
'
# -> KIND/CUT/NAME/ for each name of 253 bytes or more: CUT what the
# runtime gives of it, NAME all of it as Windows has it (U+F001..U+F07F stay)
__TD_FN_AWK="$__TD_CUT_AWK"'
function dec(x, w,   n, i, u, v, r) {
    n = length(x); r = ""
    for (i = 1; i < n; i += 2) {
        u = O[substr(x, i, 1)] + 256 * O[substr(x, i + 1, 1)]
        if (w && u > 61440 && u < 61568) u -= 61440
        if (u < 128) r = r C[u]
        else if (u < 2048) r = r C[192 + int(u / 64)] C[128 + u % 64]
        else if (u < 55296 || u > 57343) r = r C[224 + int(u / 4096)] C[128 + int(u / 64) % 64] C[128 + u % 64]
        else {
            i += 2
            v = O[substr(x, i, 1)] + 256 * O[substr(x, i + 1, 1)]
            if (u > 56319 || v < 56320 || v > 57343) return ""
            u = 65536 + (u - 55296) * 1024 + v - 56320
            r = r C[240 + int(u / 262144)] C[128 + int(u / 4096) % 64] C[128 + int(u / 64) % 64] C[128 + u % 64]
        }
    }
    return r
}
BEGIN {
    RS = "\r\0\n\0"; k = "d"
    for (i = 0; i < 256; i++) { C[i] = sprintf("%c", i); O[C[i]] = i }
}
$0 == "/\0" { k = (k == "d" ? "f" : k == "f" ? "l" : "."); next }
length($0) < 170 { next }
{
    x = dec($0, 1)
    if (length(x) > 252) printf "%s/%s/%s/", k, cut(x), dec($0, 0)
}
END { if (k != ".") exit 1 }
'

# entriesFull PREFIX: the whole names of the entries whose name has 253 to 255
# bytes, which these runtimes may have cut (after entriesBegin and a call that tells the kinds):
# PREFIX_full, at the same indices; no element for the others. Nothing here can
# open an entry by such a name, Windows' own programs can. Several entries that are
# the same when cut get theirs in the order of the directory, as entriesSizes gives their
# sizes, and only when the directory has as many of that kind as the listing: a
# folder that changed since tells none of them. RESULT = the names told. rc 1,
# PREFIX_full empty: no entriesBegin for PREFIX, another system, no gawk; rc 2 a
# bad PREFIX.
tdirectory.entriesFull() {
    local __td_o='' __td_i __td_cd __td_pfx __td_v __td_c=0 __td_w="${SYSTEMROOT:-${WINDIR:-C:/Windows}}" __td_b __td_k
    tdirectory._entriesPrefix "${1:-}" || return
    local -n __td_xd="${1}_dir" __td_xn="${1}_name" __td_xk="${1}_kind" __td_xf="${1}_full"
    [[ ${LC_ALL[@]@a} == *r* ]] || local LC_ALL=C
    local - IFS=/
    local -a __td_l=() __td_y=()
    local -A __td_g=() __td_h=()
    __td_xf=()
    if [[ -z "${__td_xd:-}" ]] || (( ! __TPATH_IS_WINDOWS )); then
        tdirectory._debug "Error: no entriesBegin for '$1', or not Windows"
        tpath._ret "" 1
        return 1
    fi
    for __td_i in "${!__td_xn[@]}"; do
        if (( ${#__td_xn[__td_i]} < 253 )); then continue; fi
        __td_y+=("$__td_i")
        __td_k="${__td_xk[__td_i]-}/${__td_xn[__td_i]}"
        __td_h["$__td_k"]=$(( ${__td_h["$__td_k"]:-0} + 1 ))
    done
    if (( ! ${#__td_y[@]} )); then
        tpath._ret 0
        return 0
    fi
    tdirectory._statsFind
    tdirectory._dirForms "$__td_xd"
    __td_w="${__td_w//\\//}/System32/cmd.exe" __td_b="${__TD_ST_FIND%/*}"
    if [[ -x "$__td_w" && -x "$__td_b/gawk" ]]; then
        __td_o=$(env LC_ALL=C.UTF-8 sh -c "$__TD_FN_SH" tdirectory "$__td_b" "$__TD_FN_AWK" "$__td_w" "$__td_pfx" 2>/dev/null) || __td_o=''
    fi
    if [[ "$__td_o" != *. ]]; then
        tdirectory._debug "Error: the names cannot be read for '$__td_xd'"
        tpath._ret "" 1
        return 1
    fi
    set -f
    __td_l=( ${__td_o%.} )
    # (per kind and cut name: NAME/NAME/...; __td_h counts down to 0)
    for (( __td_i = 0; __td_i + 2 < ${#__td_l[@]}; __td_i += 3 )); do
        __td_k="${__td_l[__td_i]}/${__td_l[__td_i + 1]}"
        __td_g["$__td_k"]+="${__td_l[__td_i + 2]}/"
        __td_h["$__td_k"]=$(( ${__td_h["$__td_k"]:-0} - 1 ))
    done
    for __td_i in "${__td_y[@]}"; do
        __td_k="${__td_xk[__td_i]-}/${__td_xn[__td_i]}"
        __td_v="${__td_g["$__td_k"]-}"
        if [[ "${__td_h["$__td_k"]}" != 0 || -z "${__td_v%%/*}" ]]; then continue; fi
        __td_xf[__td_i]=${__td_v%%/*}
        __td_g["$__td_k"]=${__td_v#*/}
        __td_c=$(( __td_c + 1 ))
    done
    tpath._ret "$__td_c"
}

# entriesStat PREFIX FROM COUNT: stat entries FROM..FROM+COUNT-1 of
# PREFIX_name (the range is cut at the end of the list, so FROM past it
# does nothing) into the same indices of the other four arrays. An entry
# gone since the glob (or one stat cannot read: DIR without its x bit)
# gets kind '-' and empty details: the arrays stay aligned, entriesEnd
# drops it. RESULT = the entries of the range that got details.
# rc 1 + RESULT '': FROM or COUNT not a number (decimal, up to 18
# digits), no entriesBegin for PREFIX, no usable stat (nothing changed), or
# PREFIX_dir is no longer a directory (the range is then - from the stat
# call that found it gone);
# rc 2 a bad PREFIX.
tdirectory.entriesStat() {
    local __td_from="${2:-}" __td_cnt="${3:-}" __td_e __td_cd __td_pfx __td_bad=0
    local __tp_sf __tp_sm __tp_sb
    tdirectory._entriesPrefix "${1:-}" || return
    local -n __td_xd="${1}_dir" __td_xn="${1}_name" __td_xk="${1}_kind" \
        __td_xs="${1}_size" __td_xt="${1}_mtime" __td_xm="${1}_mode"
    if [[ ! "$__td_from" =~ ^[0-9]{1,18}$ || ! "$__td_cnt" =~ ^[0-9]{1,18}$ ]]; then
        tdirectory._debug "Error: bad FROM or COUNT '$__td_from' '$__td_cnt'"
        tpath._ret "" 1
        return 1
    fi
    if [[ -z "${__td_xd:-}" ]]; then
        tdirectory._debug "Error: no entriesBegin for '$1'"
        tpath._ret "" 1
        return 1
    fi
    __td_from=$(( 10#$__td_from ))
    __td_e=$(( __td_from + 10#$__td_cnt ))
    if (( __td_e > ${#__td_xn[@]} )); then
        __td_e=${#__td_xn[@]}
    fi
    if (( __td_from >= __td_e )); then
        tpath._ret 0
        return 0
    fi
    if ! tpath._statInfoFmt; then
        tdirectory._debug "Error: no usable stat"
        tpath._ret "" 1
        return 1
    fi
    tdirectory._dirForms "$__td_xd"
    if ! tdirectory._statRange "$__td_from" "$__td_e"; then
        tdirectory._debug "Error: directory gone: $__td_xd"
        tpath._ret "" 1
        return 1
    fi
    tpath._ret $(( __td_e - __td_from - __td_bad ))
}

# entriesEnd PREFIX: drop the '-' entries, so the five arrays are dense and
# parallel, as getEntriesInfo leaves them. An entry no entriesStat reached
# stays, with empty details (kind ''): a caller that stopped early keeps the
# names it has. RESULT = the count. PREFIX_dir stays (a later entriesStat
# re-reads details by the new indices). rc 1 no entriesBegin, rc 2 a bad PREFIX.
tdirectory.entriesEnd() {
    local __td_n
    tdirectory._entriesPrefix "${1:-}" || return
    local -n __td_xd="${1}_dir" __td_xn="${1}_name" __td_xk="${1}_kind" \
        __td_xs="${1}_size" __td_xt="${1}_mtime" __td_xm="${1}_mode"
    if [[ -z "${__td_xd:-}" ]]; then
        tdirectory._debug "Error: no entriesBegin for '$1'"
        tpath._ret "" 1
        return 1
    fi
    tdirectory._compact
    tpath._ret "$__td_n"
}

# ---- statistics: whole trees counted (a kcl extension) --------------------
#
# getStatistics PREFIX PATH... : everything at and below the PATHs (files or
# directories), added up in the caller's variables
#   PREFIX_files    regular files
#   PREFIX_dirs     directories, a PATH that is one included
#   PREFIX_others   symlinks (never followed), FIFOs, sockets, devices
#   PREFIX_size     the bytes of the regular files
#   PREFIX_disk     the bytes all entries take on the disk ('' = not known, only
#                   on the Windows runtimes, below)
#   PREFIX_partial  1: a part could not be read and is not in the sums, else 0
# RESULT = PREFIX_size. rc 1: no PATH, an empty one, nothing there to count,
# or no find / awk; rc 2: a bad PREFIX. A file with several hard links is
# counted at each of them, and so is an entry two of the PATHs both hold.
#
# Cost: one pipeline (sh, find, awk) for all the PATHs, per __TD_STAT_CHUNK
# characters of them. bash adds nothing up itself: a walk with getEntriesInfo
# takes a `stat` fork per directory (1624 directories, 10 259 entries on
# Git-bash: more than 60 s, against 0.85 s). It needs no GNU find: where find
# has no -printf, it runs `stat` (GNU's, busybox's or BSD's) through -exec; on
# macOS and FreeBSD find's own -ls: `stat` cannot open a path of more than
# PATH_MAX bytes (1024 there), and such entries were lost. busybox has neither:
# below 4096 bytes of path all is counted, the rest is a part (PREFIX_partial).
# No name is in the pipeline's output, so none can break it.
#
# For a caller that runs the command itself, to show a progress or to cancel:
#   statisticsBegin PREFIX             the variables at 0; also PREFIX_seen,
#                                      the entries so far, and PREFIX_answers,
#                                      the commands that have ended
#   statisticsCommand OUTARRAY PATH... OUTARRAY = one command's words; its
#                                      stdout is for statisticsRead. Not
#                                      split: a caller with very many PATHs
#                                      runs several commands
#   statisticsRead PREFIX LINE         a line of that output added: rc 0; rc 1
#                                      a line that is not one of its lines
# A command that was ended or could not run leaves PREFIX_answers as it was.
#
# TDIRECTORY_STATS_WAIT=SECONDS (a caller's variable; '' = none) is for the
# Windows runtimes, where find opens each file for its size: a virus scanner
# then reads a file nobody has opened lately, up to 85 ms each (1415 files:
# more than a minute). When find has not ended after SECONDS, the count is
# made another way: the kinds from a find that opens no file, the bytes from
# the directories themselves by Windows' robocopy /L, which only lists (the
# same 1415 files: 0.2 s). PREFIX_disk is '' then: directories do not tell it.
#
# Long names on the Windows runtimes, with the variable or without: Windows
# allows a name of 255 characters, Cygwin one of 255 bytes in UTF-8 (127
# Cyrillic letters). readdir cuts a longer one, and find has no answer for what
# is left: the file, or the folder with all it holds, was not in the sums. When
# find misses a name the count is made again in the way above, and what is at
# or below a folder with such a name comes from robocopy's log, in UTF-16: on a
# pipe its names have `?` for most letters. A PATH that is such a name itself
# (cut, as readdir gives it) is looked up in its folder; when several names
# there begin with these bytes and not all of them are among the PATHs, it
# is not known which is meant: PREFIX_partial. Links below such a folder are
# not counted (robocopy passes them over).

# __TD_ST_FORM  how find's line is made: 0 not known yet (the next command
#               finds out and says so), 1 -printf, 2 `stat -c`, 3 `stat -f`,
#               4 -ls (macOS, FreeBSD)
# __TD_ST_FIND  the find to run, __TD_ST_PATH the PATH both belong to
__TD_ST_FORM=0 __TD_ST_FIND='' __TD_ST_PATH=''

# The awk text: a line per entry (type or raw mode, size, blocks and, from
# GNU stat, the block's size: 512, but 1024 on the Windows runtimes) summed;
# `N n` every p entries; `S files dirs others size disk partial` at the end.
# After `R` (find took too long, or missed a name) from 0 again: a line per
# entry with its type alone (`F`: a file whose name has 253 to 255 bytes, so
# perhaps a cut one), `B size` for a PATH that is a file, robocopy's lines (a tab, the
# size, the name) and whatever else it says, which is passed over; `L files
# dirs size` from its log, the F files among them; the disk is `-`.
__TD_ST_AWK='
{
    if ($1 == "R") { u = 1; f = d = o = s = b = rc = n = 0; next }
    if ($1 == "L" && u) { l = 1; f += $2; d += $3; s += $4; next }
    if ($1 == "E") { if ($2) rc = $2; next }
    if (u) {
        if (/^\t/ || $1 == "B") { s += (/^\t/ ? $1 : $2); next }
        if ($0 !~ /^[a-zA-Z?]$/) next
    }
    n++
    b += $3 * (NF > 3 ? $4 : 512)
    if ($1 == "F") g++
    else if ($1 == "f" || $1 == "10" || $1 ~ /^8...$/) { f++; s += $2 }
    else if ($1 == "d" || $1 == "4" || $1 == "04" || $1 ~ /^4...$/) d++
    else o++
    if (p && n % p == 0) { printf "N %d\n", n; fflush() }
}
END { printf "S %.0f %.0f %.0f %.0f %s %d\n", (l ? f : f + g), d, o, s, (u ? "-" : sprintf("%.0f", b)), (rc != 0) }
'
# The awk text for BSD find's -ls: `INODE BLOCKS MODE LINKS OWNER GROUP SIZE Mon
# DD HH:MM //PATH` -> `4 SIZE BLOCKS`, the line of form 3. The paths given to
# find begin with // or .//, and no name holds a slash: a line without // is the
# rest of a name with an LF in it. (An owner or a group may hold blanks: the size
# is found by the date after it.) A link comes from `stat` with // before it,
# not from -ls, whose line would hold its target, any text at all.
__TD_ST_LS='
/^\/\/E / { print "E " $2; next }
/^\/\// { print substr($0, 3); next }
!/\/\// { next }
match($0, / [0-9]+ +[A-Z][a-z][a-z] +[0-9]+ +[0-9:]+ +\.?\/\//) && $1 ~ /^[0-9]+$/ && $2 ~ /^[0-9]+$/ {
    split(substr($0, RSTART, RLENGTH), v, " ")
    k = substr($3, 1, 1)
    print (k == "d" ? 4 : k == "-" ? 10 : 2), v[1], $2
    next
}
{ print "2 0 0"; print "E 1" }
'
# The gawk text for robocopy's log (UTF-16; `tab blanks count tab DIR\` and the
# lines of its files, `tab blanks tab tab size tab NAME`), LC_ALL=C.
# m = "t", a tree -> `L files dirs size`: the bytes of all files, but only those
# files and directories that find does not tell: at or below a directory whose
# name Cygwin cannot hold, and files whose names have 253 bytes or more (`F`).
# m = "p", the files, then (after the log is made again) the directories of the
# folder P, ARGV the PATHs to look up there -> `D PATH` for a directory,
# `L 1 0 size` for a file, `E 1` for a PATH not found or not certain.
# u8: UTF-16 -> UTF-8, Z = its bytes as Cygwin counts them (U+F001..U+F07F are
# one byte each), Y = 1 with half a surrogate pair, which find cannot open.
__TD_ST_LOG="$__TD_CUT_AWK"'
function u8(x, w,   n, i, u, v, r) {
    n = length(x); r = ""; Z = Y = 0
    for (i = 1; i < n; i += 2) {
        u = O[substr(x, i, 1)] + 256 * O[substr(x, i + 1, 1)]
        if (u > 61440 && u < 61568) { Z++; if (w) { r = r C[u - 61440]; continue } Z -= 3 }
        if (u < 128) { r = r C[u]; Z++ }
        else if (u < 2048) { r = r C[192 + int(u / 64)] C[128 + u % 64]; Z += 2 }
        else if (u > 55295 && u < 56320) {
            v = O[substr(x, i + 2, 1)] + 256 * O[substr(x, i + 3, 1)]
            if (i + 2 > n || v < 56320 || v > 57343) { Y = 1; Z += 3; continue }
            i += 2; Z += 4
            u = 65536 + (u - 55296) * 1024 + v - 56320
            r = r C[240 + int(u / 262144)] C[128 + int(u / 4096) % 64] C[128 + int(u / 64) % 64] C[128 + u % 64]
        }
        else {
            if (u > 56319 && u < 57344) Y = 1
            r = r C[224 + int(u / 4096)] C[128 + int(u / 64) % 64] C[128 + u % 64]; Z += 3
        }
    }
    return r
}
# (x = a directory`s path with the \ at its end: 1 when find cannot open it)
function hid(x,   n, i, j) {
    if (x ~ /^([ -~]\0)*$/) return 0
    n = length(x)
    for (i = j = 1; i < n; i += 2) if (substr(x, i, 2) == "\\\0") {
        u8(substr(x, j, i - j), 1)
        if (Z > 255 || Y) return 1
        j = i + 2
    }
    return 0
}
function hit(b, l) {
    b = (b in W) ? b : cut(b)
    if (b in W) { H[b]++; T[b] = T[b] l "\n" }
}
BEGIN {
    RS = "\r\0\n\0"
    for (i = 0; i < 256; i++) { C[i] = sprintf("%c", i); O[C[i]] = i }
    if (m == "p") {
        P = ENVIRON["TD_P"]
        for (i = 1; i < ARGC - 2; i++) {
            x = ARGV[i]; ARGV[i] = ""; sub(/\/+$/, "", x); b = x; sub(/.*\//, "", b)
            if (length(b) < 253) continue
            if (substr(x, 1, length(x) - length(b)) == P) W[b]++
        }
    }
}
match($0, /^\t\0( \0)*(-\0)?([0-9]\0)+\t\0/) {
    x = substr($0, RLENGTH + 1)
    if (m == "t") { h = hid(x); if (h) d++; next }
    if (!q[FILENAME]++) { base = length(x); next }
    if (FILENAME == ARGV[ARGC - 1] && length(x) - base > 170) {
        b = u8(substr(x, base + 1, length(x) - base - 2), 1); if (Z < 256) next
        x = u8(substr(x, 1, length(x) - 2), 0); hit(b, Y ? "E 1" : "D " x)
    }
    next
}
match($0, /^\t\0( \0)*\t\0\t\0( \0)*([0-9]\0)+\t\0/) {
    z = substr($0, 1, RLENGTH); gsub(/[^0-9]/, "", z); x = substr($0, RLENGTH + 1)
    if (m == "t") {
        s += z
        if (h) f++
        else if (length(x) > 168) { u8(x, 1); if (Z > 252) f++ }
    }
    else if (length(x) > 168) { b = u8(x, 1); if (Z > 255) hit(b, "L 1 0 " z) }
}
END {
    if (m == "t") printf "L %.0f %.0f %.0f\n", f, d, s
    else for (b in W) if (H[b] == W[b]) printf "%s", T[b]; else print "E 1"
}
'
# The sh text for it, run in C.UTF-8 (the locale of the names given to
# robocopy): GAWK_TEXT ROBOCOPY PATH... (directories, and PATHs to look up; what
# else is there is passed over). PATHs of one folder are looked up at once.
__TD_ST_LONG='
a=$1 k=$2
shift 2
f=$(mktemp) && g=$(mktemp) || { echo "E 1"; exit 1; }
trap "rm -f \"$f\" \"$g\"" 0
trap "exit 1" 1 2 15
list() {
    d=$1 e=$2
    shift 2
    : > "$e"
    "$k" "$d" "C:\\kcl-no-such-folder" "$@" /L /XJ /BYTES /NC /NJH /NJS /NP /R:0 /W:0 \
        "/UNILOG:$(cygpath -w "$e")" </dev/null >/dev/null
    if [ $? -ge 8 ]; then echo "E 8"; fi
}
tree() {
    list "$1" "$f" /E
    env LC_ALL=C gawk -v m=t "$a" "$f" || echo "E 1"
}
n="
"
s=$n IFS=$n
set -f
for i; do
    shift
    if [ -d "$i" ] && [ ! -L "$i" ]; then tree "$(cygpath -w -- "$i")"
    elif [ ! -e "$i" ] && [ ! -L "$i" ]; then set -- "$@" "$i"; fi
done
for i; do
    while [ "$i" != "${i%/}" ]; do i=${i%/}; done
    p=${i%/*}/
    case $s in *"$n$p$n"*) continue ;; esac
    s=$s$p$n
    w=$(cygpath -w -- "$p")
    list "$w" "$f" /LEV:1
    list "$w" "$g" /E /LEV:2 /XF "*"
    r=$(env TD_P="$p" LC_ALL=C gawk -v m=p "$a" "$@" "$f" "$g") || r="E 1"
    for l in $r; do
        case $l in "D "*) tree "${l#D }" ;; *) printf "%s\n" "$l" ;; esac
    done
done
'
# (robocopy from a shell in C.UTF-8: in the C locale cygpath spoils a path that
# is not ASCII)
# The sh text: FIND FORM STEP AWK WAIT ROBOCOPY PATH... (WAIT '' = no limit;
# `timeout` from find's folder: Windows has another one. --foreground: it stays
# in the process group a caller cancels). After ROBOCOPY come LONG LOG LS, the
# three texts above.
# look: runs find, its lines to 4, the pipeline -> r its status, l the names it
# missed, o whether it said anything else; gone: -> g the PATHs that are not
# there, those that may be a cut name aside. More missed than gone: long names.
__TD_ST_SH='
x=$1 m=$2 p=$3 a=$4 w=$5 k=$6 q=$7 v=$8 z=$9
shift 9
if [ "$m" = 0 ]; then
    m=3
    case $("$x" -P / -maxdepth 0 -printf "%y %s %b\n" 2>/dev/null) in
        "d "[0-9]*" "[0-9]*) m=1 ;;
        *) case $(stat -c "%f %s %b %B" / 2>/dev/null) in 4*" "[0-9]*" "[0-9]*) m=2 ;; esac
            case $(uname -s) in Darwin|FreeBSD)
                case $("$x" -P / -maxdepth 0 -ls 2>/dev/null) in *" d"*" /") m=4 ;; esac ;;
            esac ;;
    esac
    echo "M $m"
fi
t=${x%/*}/timeout
if [ "$m" != 1 ] || [ ! -x "$t" ]; then w=; fi
look() {
    l=$({ "$@" 2>&1 >&4; echo "r $?"; } | awk '\''
        /^r [0-9]+$/ { r = $2; next }
        /(No such file or directory|File name too long)$/ { l++; next }
        { o = 1 }
        END { print r + 0, l + 0, o + 0 }'\'')
    r=${l%% *} o=${l##* } l=${l#* }
    l=${l% *}
}
gone() {
    g=0
    for i; do
        if [ -e "$i" ] || [ -L "$i" ]; then continue; fi
        while [ "$i" != "${i%/}" ]; do i=${i%/}; done
        i=${i##*/}
        if [ ${#i} -lt 253 ]; then g=$((g + 1)); fi
    done
}
c="????????????????????????????????"
c=$c$c$c$c$c$c$c${c#???}"*"
fast() {
    echo R
    look "$x" -P "$@" \( -name "$c" -type f -printf "F\n" \) -o -printf "%y\n"
    if [ "$l" -gt "$g" ]; then
        if [ "$o$g" != 00 ]; then echo "E 1"; fi
        env LC_ALL=C.UTF-8 MSYS2_ARG_CONV_EXCL="*" sh -c "$q" tdirectory "$v" "$k" "$@"
        k=
    else echo "E $r"; fi
    for i; do
        shift
        if [ -d "$i" ] && [ ! -L "$i" ]; then
            if [ -z "$k" ]; then continue; fi
            env LC_ALL=C.UTF-8 MSYS2_ARG_CONV_EXCL="*" sh -c '\''"$1" "$("$2/cygpath" -w -- "$3")" \
                "C:\\kcl-no-such-folder" /L /E /XJ /BYTES /NC /NDL /NJH /NJS /NP /R:0 /W:0'\'' \
                sh "$k" "${x%/*}" "$i" </dev/null
            r=$?
            if [ "$r" -ge 8 ]; then echo "E $r"; fi
        else
            set -- "$@" "$i"
        fi
    done
    # (a file of 253 bytes of name or more: its F does not count beside the log`s)
    if [ -n "$k" ]; then c=; fi
    if [ $# -gt 0 ]; then "$x" -P "$@" -maxdepth 0 -type f \( -name "$c" -printf "L 1 0 %s\n" -o -printf "B %s\n" \); fi
}
{
    case $m in
        1) if [ -z "$k" ]; then "$x" -P "$@" -printf "%y %s %b\n"; r=$?
            else
                if [ -n "$w" ]; then look "$t" --foreground "$w" "$x" -P "$@" -printf "%y %s %b\n"
                else look "$x" -P "$@" -printf "%y %s %b\n"; fi
                g=0
                if [ "$l" != 0 ]; then gone "$@"; fi
                if [ "$l" -gt "$g" ] || { [ -n "$w" ] && [ "$r" = 124 ]; }; then gone "$@"; fast "$@"; r=0; fi
            fi ;;
        2) "$x" -P "$@" -exec stat -c "%f %s %b %B" {} +; r=$? ;;
        4) for i; do
                shift
                case $i in /*) i=/$i ;; *) i=.//$i ;; esac
                set -- "$@" "$i"
            done
            { "$x" -P "$@" \( -type l -exec /usr/bin/stat -f "//%Hp %z %b" {} + \) -o -ls; echo "//E $?"; } | awk "$z"
            r=0 ;;
        *) "$x" -P "$@" -exec stat -f "%Hp %z %b" {} +; r=$? ;;
    esac
    echo "E $r"
} 2>/dev/null 4>&1 | awk -v p="$p" "$a"
'

# -> __TD_ST_FIND = tpath.findTool's `find`: the first on PATH outside a folder
# named System32 or SysWOW64 (Windows' find.exe searches text), absolute
# entries only. None: `find`. No fork; kept until PATH changes (another PATH
# may bring another find: its form unknown)
tdirectory._statsFind() {
    local RESULT
    if [[ -n "$__TD_ST_FIND" && "$__TD_ST_PATH" == "${PATH-}" ]]; then
        return 0
    fi
    if [[ "$__TD_ST_PATH" != "${PATH-}" ]]; then
        __TD_ST_FORM=0
    fi
    __TD_ST_PATH="${PATH-}" __TD_ST_FIND=find
    # (redirected: in a subshell the member prints its value)
    if tpath.findTool find >/dev/null; then
        __TD_ST_FIND="$RESULT"
    fi
}

# PATH... -> the caller's __td_w = the command's words, STEP from its __td_p
tdirectory._statsWords() {
    local __td_a __td_s="${TDIRECTORY_STATS_WAIT-}" __td_r="${SYSTEMROOT:-${WINDIR:-C:/Windows}}"
    tdirectory._statsFind
    __td_r="${__td_r//\\//}/System32/robocopy.exe"
    if (( ! __TPATH_IS_WINDOWS )) || [[ ! -x "$__td_r" ]]; then __td_r=''; fi
    if [[ -z "$__td_r" || ! "$__td_s" =~ ^[0123456789]{1,6}(\.[0123456789]{1,3})?$ ]]; then __td_s=''; fi
    __td_w=(env LC_ALL=C sh -c "$__TD_ST_SH" tdirectory "$__TD_ST_FIND" "$__TD_ST_FORM" "$__td_p" "$__TD_ST_AWK" "$__td_s" "$__td_r"
        "$__TD_ST_LONG" "$__TD_ST_LOG" "$__TD_ST_LS")
    for __td_a; do
        # (find would read `-x`, `!`, `(` … as its expression)
        if [[ "$__td_a" != [/.]* ]] \
            && ! { (( __TPATH_IS_WINDOWS )) && [[ "$__td_a" == [A-Za-z]:* ]]; }; then
            __td_a="./$__td_a"
        fi
        # (form 4 knows a path by its `//`; on Windows //server/share is one)
        if (( ! __TPATH_IS_WINDOWS )); then
            while [[ "$__td_a" == *//* ]]; do __td_a="${__td_a//'//'//}"; done
        fi
        __td_w+=("$__td_a")
    done
}

# PREFIX: the variables at 0
tdirectory._statsZero() {
    local __td_v
    for __td_v in files dirs others size disk partial seen answers; do
        printf -v "${1}_$__td_v" '%s' 0
    done
}

# PREFIX LINE: rc 1, nothing changed, for a line that is not the command's
tdirectory._statsLine() {
    local __td_l="${2%$'\r'}" __td_k='([0123456789]+)'
    if [[ "$__td_l" =~ ^S\ $__td_k\ $__td_k\ $__td_k\ $__td_k\ ([0123456789]+|-)\ ([01])$ ]]; then
        local -n __td_s1="${1}_files" __td_s2="${1}_dirs" __td_s3="${1}_others" \
            __td_s4="${1}_size" __td_s5="${1}_disk" __td_s6="${1}_partial" \
            __td_s7="${1}_seen" __td_s8="${1}_answers"
        __td_s1=$(( __td_s1 + BASH_REMATCH[1] ))
        __td_s2=$(( __td_s2 + BASH_REMATCH[2] ))
        __td_s3=$(( __td_s3 + BASH_REMATCH[3] ))
        __td_s4=$(( __td_s4 + BASH_REMATCH[4] ))
        # (once not known, never known)
        if [[ "${BASH_REMATCH[5]}" == - ]]; then __td_s5=''
        elif [[ -n "$__td_s5" ]]; then __td_s5=$(( __td_s5 + BASH_REMATCH[5] )); fi
        if (( BASH_REMATCH[6] )); then __td_s6=1; fi
        __td_s7=$(( __td_s1 + __td_s2 + __td_s3 ))
        __td_s8=$(( __td_s8 + 1 ))
    elif [[ "$__td_l" =~ ^N\ $__td_k$ ]]; then
        local -n __td_s1="${1}_files" __td_s2="${1}_dirs" __td_s3="${1}_others" __td_s7="${1}_seen"
        __td_s7=$(( __td_s1 + __td_s2 + __td_s3 + BASH_REMATCH[1] ))
    elif [[ "$__td_l" =~ ^M\ ([1234])$ ]]; then
        __TD_ST_FORM="${BASH_REMATCH[1]}"
    else
        return 1
    fi
}

tdirectory.statisticsBegin() {
    tdirectory._entriesPrefix "${1:-}" || return
    tdirectory._statsZero "$1"
    tpath._ret ""
}

tdirectory.statisticsCommand() {
    local __td_p=500 __td_a
    local -a __td_w=()
    if [[ -z "${1:-}" ]] || tpath._badOutName "$1"; then
        tdirectory._debug "Error: bad output array '${1:-}'"
        tpath._ret "" 2
        return 2
    fi
    if (( $# < 2 )); then tpath._ret "" 1; return 1; fi
    for __td_a in "${@:2}"; do
        if [[ -z "$__td_a" ]]; then tpath._ret "" 1; return 1; fi
    done
    tdirectory._statsWords "${@:2}"
    local -n __td_o="$1"
    __td_o=("${__td_w[@]}")
    tpath._ret "${#__td_w[@]}"
}

tdirectory.statisticsRead() {
    tdirectory._entriesPrefix "${1:-}" || return
    if ! tdirectory._statsLine "$1" "${2:-}"; then
        tpath._ret "" 1
        return 1
    fi
    tpath._ret ""
}

tdirectory.getStatistics() {
    local __td_x="${1:-}" __td_p=0 __td_t __td_i=1 __td_j __td_n __td_c=0
    local -a __td_w=()
    tdirectory._entriesPrefix "$__td_x" || return
    tdirectory._statsZero "$__td_x"
    for __td_t in "${@:2}"; do
        if [[ -z "$__td_t" ]]; then
            tdirectory._debug "Error: an empty path"
            tpath._ret "" 1
            return 1
        fi
    done
    while (( __td_i < $# )); do
        # (at least one PATH, else as many as fit)
        __td_j=$__td_i __td_n=0
        while (( __td_j < $# )); do
            __td_t="${@:__td_j + 1:1}"
            __td_n=$(( __td_n + ${#__td_t} + 1 ))
            if (( __td_j > __td_i && __td_n > __TD_STAT_CHUNK )); then break; fi
            __td_j=$(( __td_j + 1 ))
        done
        tdirectory._statsWords "${@:__td_i + 1:__td_j - __td_i}"
        __td_t=$(command "${__td_w[@]}" </dev/null 2>/dev/null) || :
        __td_t+=$'\n'
        while [[ "$__td_t" == *$'\n'* ]]; do
            tdirectory._statsLine "$__td_x" "${__td_t%%$'\n'*}" || :
            __td_t="${__td_t#*$'\n'}"
        done
        __td_c=$(( __td_c + 1 )) __td_i=$__td_j
    done
    local -n __td_q1="${__td_x}_answers" __td_q2="${__td_x}_seen" __td_q3="${__td_x}_size"
    if (( __td_q1 != __td_c || __td_q2 == 0 )); then
        tdirectory._debug "Error: nothing counted (no such path, or no find / awk)"
        tpath._ret "" 1
        return 1
    fi
    tpath._ret "$__td_q3"
}

# ---- attributes ------------------------------------------------------------

tdirectory.getAttributes() {
    local path="${1:-}" follow="${2:-true}" __tp_r
    if [[ -z "$path" ]] || [[ ! -e "$path" && ! -L "$path" ]]; then
        tpath._ret "" 1
        return 1
    fi
    if tpath._attrs "$path" "$follow"; then
        tpath._ret "$__tp_r"
    else
        tpath._ret "" 1
        return 1
    fi
}

tdirectory.setAttributes() {
    local path="${1:-}"
    if [[ ! -d "$path" ]]; then
        tpath._ret "" 1
        return 1
    fi
    if tpath._chmodAttrs "$path" "${2:-}"; then
        tpath._ret ""
    else
        tpath._ret "" 1
        return 1
    fi
}

# ---- timestamps ------------------------------------------------------------
# The getters and the two settable setters go through the SHARED tpath helpers
# (R13) — the same code tfile uses, so a fix lands in both units at once.
# Creation time is NOT settable (R13): POSIX has no API and Windows' is not
# reachable through touch, so it answers rc 1 the way .NET does on Unix. The
# old body mapped it to `touch -m`, i.e. it silently set the WRITE time.

tdirectory._getTime() {   # STAT-FIELD UTC PATH
    local __tp_r
    if [[ ! -d "$3" ]]; then
        tpath._ret "" 1
        return 1
    fi
    if tpath._statTime "$3" "$1" "$2"; then
        tpath._ret "$__tp_r"
    else
        tpath._ret "" 1
        return 1
    fi
}

tdirectory._setTime() {   # TOUCH-FLAG UTC PATH VALUE
    if [[ ! -d "$3" ]]; then
        tpath._ret "" 1
        return 1
    fi
    if tpath._touchTime "$3" "$4" "$1" "$2"; then
        tpath._ret ""
    else
        tpath._ret "" 1
        return 1
    fi
}

tdirectory.getCreationTime()      { tdirectory._getTime "%W" false "${1:-}"; }
tdirectory.getCreationTimeUtc()   { tdirectory._getTime "%W" true  "${1:-}"; }
tdirectory.getLastAccessTime()    { tdirectory._getTime "%X" false "${1:-}"; }
tdirectory.getLastAccessTimeUtc() { tdirectory._getTime "%X" true  "${1:-}"; }
tdirectory.getLastWriteTime()     { tdirectory._getTime "%Y" false "${1:-}"; }
tdirectory.getLastWriteTimeUtc()  { tdirectory._getTime "%Y" true  "${1:-}"; }

tdirectory.setCreationTime()      { tpath._ret "" 1; return 1; }
tdirectory.setCreationTimeUtc()   { tpath._ret "" 1; return 1; }
tdirectory.setLastAccessTime()    { tdirectory._setTime "-a" false "${1:-}" "${2:-}"; }
tdirectory.setLastAccessTimeUtc() { tdirectory._setTime "-a" true  "${1:-}" "${2:-}"; }
tdirectory.setLastWriteTime()     { tdirectory._setTime "-m" false "${1:-}" "${2:-}"; }
tdirectory.setLastWriteTimeUtc()  { tdirectory._setTime "-m" true  "${1:-}" "${2:-}"; }

# ===========================================================================
# Names and their case
#
# What a program asks before it writes a name into a folder: does the folder
# take `readme` and `README` for one name, is there an entry of exactly this
# spelling, is this path only another spelling of that entry. A wrong "no" of
# foldsCase writes one file over another, so "not known" is an answer of its
# own (rc 3), never rc 1. No member here prints, in a subshell either.
#
# Entries are read as their folder lists them (a glob: no fork, the real
# spelling). The caller's glob options, `set -f` and GLOBIGNORE take no part
# and are as before. A folder that cannot be listed lists no entry.
# ===========================================================================

# __td_x (the caller's) = the glob "$1"*, or with $2 "$1"["$2"]: the entry
# PREFIX + that one character, of that very spelling (the bracket expression
# makes the glob read the folder, so the file system's own idea of a name's
# case, or prog.exe for prog, has no say).
tdirectory._nameGlob() {
    local - __td_s=''
    set +f
    if shopt -q dotglob; then __td_s+=d; fi
    if shopt -q nullglob; then __td_s+=n; fi
    if shopt -q failglob; then __td_s+=f; fi
    if shopt -q nocaseglob; then __td_s+=c; fi
    shopt -u failglob nocaseglob
    tdirectory._nameGlobIn "$@"
    # (only here: the end of _nameGlobIn's local GLOBIGNORE sets dotglob again)
    if [ "${__td_s#*c}" != "$__td_s" ]; then shopt -s nocaseglob; fi
    if [ "${__td_s#*f}" != "$__td_s" ]; then shopt -s failglob; fi
    if [ "${__td_s#*n}" = "$__td_s" ]; then shopt -u nullglob; else shopt -s nullglob; fi
    if [ "${__td_s#*d}" = "$__td_s" ]; then shopt -u dotglob; else shopt -s dotglob; fi
}

tdirectory._nameGlobIn() {
    # A GLOBIGNORE would hide entries. An empty local one hides none.
    if [[ -n ${GLOBIGNORE-} ]] && ! tdirectory._ignoreFixed; then local GLOBIGNORE=''; fi
    shopt -s dotglob nullglob
    if (( $# == 2 )); then __td_x=( "$1"["$2"] ); else __td_x=( "$1"* ); fi
}

# rc 0: a GLOBIGNORE that hides names and cannot be set aside (readonly)
tdirectory._ignoreFixed() {
    [[ -n ${GLOBIGNORE-} ]] || return 1
    local __td_a=${GLOBIGNORE@a}
    [ "${__td_a#*r}" != "$__td_a" ]
}

# rc 0: PATH can name an entry of a folder: not '', no slash at its end, not
# `.` or `..`; on the Windows runtimes `\` is a slash and `C:` a drive
tdirectory._namesEntry() {
    local __td_p=$1 __td_n
    if tpath._winRuntime; then
        __td_p=${__td_p//\\//}
        if [[ $__td_p == ?: ]]; then return 1; fi
    fi
    __td_n=${__td_p##*/}
    ! [[ -z $__td_n || $__td_n == "." || $__td_n == ".." ]]
}

# The entry PATH (one that _namesEntry takes), looked for under the locale of
# the moment -> __td_x (the caller's)
tdirectory._entryGlob() {
    local __td_p=$1 __td_i
    if tpath._winRuntime; then __td_p=${__td_p//\\//}; fi
    __td_i=$(( ${#__td_p} - 1 ))
    tdirectory._nameGlob "${__td_p:0:__td_i}" "${__td_p:__td_i}"
}

# ... and in the C locale: the bracket expression then holds one byte,
# whatever the name is made of
tdirectory._entryGlobC() {
    [[ ${LC_ALL[@]@a} == *r* ]] || local LC_ALL=C
    tdirectory._entryGlob "$1"
}

# The answer of hasEntry for a PATH that _namesEntry takes: rc 0, 1 or 3.
# Looked for in both locales, either may miss a name that is there: the
# caller's a name of another charset, the C locale on Cygwin and MSYS2 a name
# that is no UTF-8 (the runtime gives it other bytes there). A match is that
# very spelling in both. A readonly LC_ALL leaves the caller's only.
tdirectory._hasEntry() {
    local -a __td_x=()
    tdirectory._entryGlob "$1"
    if (( ${#__td_x[@]} )); then return 0; fi
    if [[ ${LC_ALL[@]@a} != *r* ]]; then
        tdirectory._entryGlobC "$1"
        if (( ${#__td_x[@]} )); then return 0; fi
    fi
    # (a name not found under a GLOBIGNORE that stays may be a hidden one)
    if tdirectory._ignoreFixed; then RESULT=globignore; return 3; fi
    return 1
}

# tdirectory.hasEntry PATH - rc 0: PATH's folder lists an entry of exactly
# this spelling (a broken link too), rc 1: it does not. rc 2: a PATH that
# names no entry of a folder; rc 3 (RESULT globignore): not known, a readonly
# GLOBIGNORE is in the way. RESULT is '' otherwise.
tdirectory.hasEntry() {
    RESULT=''
    if (( $# != 1 )) || ! tdirectory._namesEntry "$1"; then return 2; fi
    tdirectory._hasEntry "$1"
}

# rc 0: the two names are one but for the case of their letters. A-Z by a
# table first (tpath._fold): a Turkish locale makes another letter of `I`.
tdirectory._sameButCase() {
    local __td_nc=0 __td_a __td_b __tp_r
    if shopt -q nocasematch; then __td_nc=1; shopt -u nocasematch; fi
    tpath._fold "$1"; __td_a=${__tp_r,,}
    tpath._fold "$2"; __td_b=${__tp_r,,}
    if (( __td_nc )); then shopt -s nocasematch; fi
    [ "$__td_a" = "$__td_b" ]
}

# tdirectory.sameEntry P Q - rc 0: Q is there, but is no entry of its own: it
# is the entry P under another spelling (case, a Unicode form, a short name,
# `prog` for prog.exe). rc 1: it is not (two hard links are two entries).
# rc 2: P or Q names no entry of a folder; rc 3 as hasEntry.
tdirectory.sameEntry() {
    RESULT=''
    if (( $# != 2 )) || ! tdirectory._namesEntry "$1" || ! tdirectory._namesEntry "$2"; then return 2; fi
    if ! [[ -e $2 || -L $2 ]]; then return 1; fi
    local __td_rc=0
    tdirectory._hasEntry "$2" || __td_rc=$?
    case $__td_rc in
        0) return 1 ;;
        3) return 3 ;;
    esac
    tdirectory._hasEntry "$1" || return
    if [[ $2 -ef $1 ]]; then return 0; fi
    # (two spellings of one link that leads nowhere, or to itself)
    [[ -L $1 && -L $2 ]] && tdirectory._sameButCase "$1" "$2"
}

# -> __td_r = $1 in another case, $1 itself when it has no letter with one. A
# name with an ASCII letter changes in A-Z / a-z only, by a table (no locale:
# a Turkish one makes another letter of `i`); any other by the caller's locale.
tdirectory._otherCase() {
    local __td_u=ABCDEFGHIJKLMNOPQRSTUVWXYZ __td_l=abcdefghijklmnopqrstuvwxyz __td_i
    __td_r=$1
    if [[ $1 == *[ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz]* ]]; then
        for (( __td_i = 0; __td_i < 26; __td_i++ )); do __td_r=${__td_r//"${__td_l:__td_i:1}"/"${__td_u:__td_i:1}"}; done
        if [ "$__td_r" = "$1" ]; then
            for (( __td_i = 0; __td_i < 26; __td_i++ )); do __td_r=${__td_r//"${__td_u:__td_i:1}"/"${__td_l:__td_i:1}"}; done
        fi
    else
        __td_r=${1^^}
        if [ "$__td_r" = "$1" ]; then __td_r=${1,,}; fi
    fi
}

# The body of foldsCase: DIR [NAMES], both checked, nocasematch off
tdirectory._foldsCase() {
    local - __td_d=$1 __td_n __td_o __td_j __td_r __td_listed __td_tries=0
    local -a __td_x=()
    set +u   # (an array without elements)
    if tpath._winRuntime; then __td_d=${__td_d//\\//}; fi
    if [[ ! -d $__td_d ]]; then RESULT=notdir; return 3; fi
    if [[ $__td_d != */ ]]; then __td_d+=/; fi
    if (( $# == 2 )); then
        local -n __td_in=$2
        __td_x=( "${__td_in[@]}" )
    else
        tdirectory._nameGlob "$__td_d"
        __td_x=( "${__td_x[@]##*/}" )
    fi
    for __td_n in "${__td_x[@]}"; do
        if [[ -z $__td_n || $__td_n == */* ]]; then continue; fi
        tdirectory._otherCase "$__td_n"
        __td_o=$__td_r
        if [ "$__td_o" = "$__td_n" ]; then continue; fi
        if (( __td_tries++ == 16 )); then break; fi
        if [[ ! -e $__td_d$__td_n ]]; then continue; fi   # gone, a broken link
        __td_listed=0
        for __td_j in "${__td_x[@]}"; do
            if [ "$__td_j" = "$__td_o" ]; then __td_listed=1; break; fi
        done
        if (( __td_listed )); then return 1; fi
        if [[ -e $__td_d$__td_o ]]; then
            if [[ $__td_d$__td_o -ef $__td_d$__td_n ]]; then return 0; fi
        elif [[ ! -L $__td_d$__td_o && -e $__td_d$__td_n ]]; then
            return 1   # (the name is still there: not a folder that changed)
        fi
    done
    RESULT=noname
    return 3
}

# tdirectory.foldsCase DIR [NAMES] - rc 0: DIR takes two spellings of a name
# that differ by case for one; rc 1: it does not; rc 3: not known, RESULT
# notdir (DIR is no folder) or noname (no name there to try it with). rc 2: a
# bad call. NAMES: the name of an array of names of entries of DIR that the
# caller has already; without it DIR is listed.
tdirectory.foldsCase() {
    RESULT=''
    if (( $# < 1 || $# > 2 )) || [[ -z ${1-} ]]; then return 2; fi
    local __td_nc=0 __td_rc=0
    if shopt -q nocasematch; then __td_nc=1; shopt -u nocasematch; fi
    if (( $# == 2 )) && ! tdirectory._isNames "$2"; then
        __td_rc=2
    else
        tdirectory._foldsCase "$@" || __td_rc=$?
    fi
    if (( __td_nc )); then shopt -s nocasematch; fi
    return "$__td_rc"
}

# rc 0: $1 names an array the caller has (not one of the unit's own names)
tdirectory._isNames() {
    if tpath._badOutName "$1"; then return 1; fi
    local -
    set +u   # (the attributes of an array without elements)
    local -n __td_q=$1
    local __td_a=${__td_q@a}
    [ "${__td_a#*a}" != "$__td_a" ] || [ "${__td_a#*A}" != "$__td_a" ]
}

# Remove helper names leaked by older sourced versions of this module.
unset -f get_dirs_recursive get_files_recursive get_entries_recursive 2>/dev/null || true
unset -f tdirectory._get_dirs_recursive tdirectory._get_files_recursive \
         tdirectory._get_entries_recursive 2>/dev/null || true

# Finalize: extract the bodies above into the `tdirectory` class and generate
# the thin static dispatchers (see the header note). The class is named
# `tdirectory`, so the public API stays `tdirectory.<Method>` and the kklass
# metadata array `tdirectory_class_static_methods` is populated as before.
build tdirectory
