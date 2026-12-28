#!/usr/bin/env bash
[[ ${__KK_UNITS[@]@a} == A* ]] || source "${BASH_SOURCE%tpath.sh}../../kbool.sh" || return
kk.unit tpath || return $__kk_unit_rc

# Locale self-heal (decision D6, kcl/README.md 1.6). Character semantics are
# part of this unit's contract: ${#s} must count characters and ${s,,} must not
# corrupt multi-byte text. An empty environment means the C locale.
# The settings hook (kkore kk.settings; kklass/docs/dev/archive/IMAGE_PLAN.md §5)
# applies it: kk.localeDefault exports LC_CTYPE=C.UTF-8 when none of LC_ALL,
# LC_CTYPE, LANG is set.
tpath._settings() {
    kk.localeDefault
    return 0
}
kk.settings tpath._settings LC_CTYPE || return

# A unit (kklass/USES_PLAN.md §7.4, phase U4): the two header lines at the
# top load kbool.sh when needed and make a repeated `source` a no-op, also
# under `set -eu` (they replaced the D7 re-source guard). Dependencies come
# through kk.uses.
kk.uses kklass_pascal || return

# ---------------------------------------------------------------------------
# Platform constants (decision D5).
#
# On MSYS/cygwin the shell, every external tool and every path the caller ever
# types use `/`, so DirectorySeparatorChar is `/` on EVERY platform; `\` is the
# ALTERNATE separator that the parsers still accept on input, because Windows
# paths (C:\Users\me\f.txt, \\srv\share) reach a bash script all the time.
# Only the DIRECTORY separator is POSIX-ised: PathSeparator and
# VolumeSeparatorChar keep their Windows values, they name different things.
#
# These are deliberately top-level variables, NOT `static var`s: a class with
# static variables gets the capturing static dispatcher (funsub on bash 5.3,
# scratch file on 5.2); a class WITHOUT them gets the thin, zero-overhead
# dispatcher on every bash. Bash has no file scope, so top-level variables are
# process-wide globals - hence the __TPATH_ prefix and `readonly` below; the
# public way to read them is the tpath.get*() methods.
# ---------------------------------------------------------------------------
# Assigned once per process (uses U4, pattern rule 10): a reload after
# `kk.unit --forget tpath` (U24') keeps the readonly constants instead of failing
# on `readonly variable` (under `set -e` that exited the caller). Each name is
# guarded on its own (I1b critic L4): one of them made readonly beforehand does
# not leave the others unset. The values go to the scratch table __tpath_c
# (released below); `${x@a}` is guarded by `${x+x}`: under `set -u` it is
# unbound for an unset name.
declare -gA __tpath_c=()
# $OSTYPE, not `$(uname -s)` (U4 final review R8: no fork at load): bash
# sets msys (Git-bash, MSYS2), cygwin (Cygwin, some MSYS2 builds) — uname's
# MINGW*/MSYS*/CYGWIN* — or linux-gnu, darwin..., the POSIX branch.
case $OSTYPE in
    msys*|cygwin*|mingw*|win32*)
        __tpath_c[IS_WINDOWS]=1
        __tpath_c[DIRECTORY_SEPARATOR_CHAR]='/'
        __tpath_c[ALT_DIRECTORY_SEPARATOR_CHAR]='\'
        __tpath_c[PATH_SEPARATOR]=';'
        __tpath_c[VOLUME_SEPARATOR_CHAR]=':'
        ;;
    *)
        __tpath_c[IS_WINDOWS]=0
        __tpath_c[DIRECTORY_SEPARATOR_CHAR]='/'
        __tpath_c[ALT_DIRECTORY_SEPARATOR_CHAR]='/'
        __tpath_c[PATH_SEPARATOR]=':'
        __tpath_c[VOLUME_SEPARATOR_CHAR]='/'
        ;;
esac

__tpath_c[EXTENSION_SEPARATOR_CHAR]='.'

# A literal backslash in its own variable. A bracket expression cannot carry
# one: inside [...] bash reads `\` as an escape, so `${p##*[/\\]}` and
# `[[ $p == [/\\]* ]]` match NEITHER `/` nor `\` (that is the mechanism behind
# finding G6-01 - the class silently collapsed to `/` only, and on 5.2/5.3 it
# does not even match that). `${p##*"$__TPATH_BS"}` and
# `[[ $p == *"$__TPATH_BS"* ]]` are the forms that do work.
__tpath_c[BS]='\'

# Where drive X: is mounted, as a prefix for the lowercase letter: MSYS2 and
# Git-bash mount it at /x, Cygwin at /cygdrive/x (the prefix is
# configurable). Both runtimes link /proc/cygdrive to that prefix, so
# /proc/cygdrive/x is drive X: on either, with no fork; without it, /x.
__tpath_c[DRIVE_ROOT]=/
if (( __tpath_c[IS_WINDOWS] )) && [[ -d /proc/cygdrive ]]; then
    __tpath_c[DRIVE_ROOT]=/proc/cygdrive/
fi

# __TPATH_<KEY> = __tpath_c[KEY], readonly — each one unless it is readonly already
for __tpath_n in "${!__tpath_c[@]}"; do
    __tpath_v=__TPATH_$__tpath_n
    if [[ -z ${!__tpath_v+x} || ${!__tpath_v@a} != *r* ]]; then
        declare -gr "$__tpath_v=${__tpath_c[$__tpath_n]}"
    fi
done
unset -v __tpath_c __tpath_n __tpath_v

# ---------------------------------------------------------------------------
# TPath: a static utility namespace (Free Pascal's TPath / .NET System.IO.Path).
#
# ---- Return contract (decision D3, kcl/README.md 1.1) ----------------------
# A DIRECT call prints NOTHING and leaves the value in RESULT; inside `$( )`
# the value is printed exactly once, so every `v=$(tpath.x ...)` caller keeps
# working. Booleans additionally answer with their exit status (R8):
#
#     tpath.getFileName "$p"; use "$RESULT"        # no fork
#     name="$(tpath.getFileName "$p")"             # still works, forks
#     if tpath.isPathRooted "$p"; then ...         # rc; RESULT is true/false
#
# Members are `static proc`, not `static func`, and the value goes out through
# tpath._ret. That is NOT a deviation from D3's semantics, it is the only way
# to get them: kklass's THIN static dispatcher (the one a class without static
# variables receives) re-prints kk._return's value UNCONDITIONALLY, i.e. on a
# direct call too - `static func` would make every member echo on every call
# (the same measurement tregex.sh records in its header). tpath._ret is
# kk._return's contract with the subshell test kept and the dispatcher's
# unconditional printf avoided.
#
# Errors are rc 1 + RESULT='' and print nothing (kcl/README.md 1.2).
#
# ---- Internal helpers ------------------------------------------------------
# The tpath._* helpers below are NOT class members: they are plain functions,
# so members can share logic WITHOUT a nested `$( )` (finding G6-16) and
# without double-printing under `$( )`. They answer in the caller's local
# `__tp_r` / `__tp_rootlen` (bash scopes locals dynamically) - a member that
# calls one MUST declare `local __tp_r` first. Those two names, and the
# `__tp_*` prefix, are reserved for this unit.
#
# tpath._statTime / _touchTime / _chmodAttrs / _attrs are the SHARED filesystem
# helpers (R13): tfile and tdirectory both source this unit and call them, so
# the timestamp and attribute logic exists exactly once.
# ---------------------------------------------------------------------------
class tpath
    public
        # separator/property accessors
        static proc getAltDirectorySeparatorChar
        static proc getDirectorySeparatorChar
        static proc getExtensionSeparatorChar
        static proc getPathSeparator
        static proc getVolumeSeparatorChar
        # path combination and analysis
        static proc combine
        static proc getFileName
        static proc getDirectoryName
        static proc getExtension
        static proc getFileNameWithoutExtension
        static proc changeExtension
        static proc hasExtension
        # root / rooted / relative
        static proc getPathRoot
        static proc isPathRooted
        static proc isRelativePath
        static proc getFullPath
        # path type detection
        static proc isUNCPath
        static proc isUNCRooted
        static proc isDriveRooted
        static proc isExtendedPrefixed
        static proc driveExists
        # system paths
        static proc getTempPath
        static proc getHomePath
        static proc getDocumentsPath
        static proc getDownloadsPath
        # temporary and random file names
        static proc getTempFileName
        static proc getGUIDFileName
        static proc getRandomFileName
        # character and path validation
        static proc isValidFileNameChar
        static proc isValidPathChar
        static proc hasValidFileNameChars
        static proc hasValidPathChars
        static proc matchesPattern
        # file attributes
        static proc getAttributes
        # tools on PATH
        static proc findTool
        static proc toolPath
        # physical paths
        static proc getPhysicalPath
        static proc getRuntimePath
        static proc isInside
        static proc physicalAncestors
        static proc driveRoots
        static proc isRoot
end

# ===========================================================================
# Internal helpers (plain functions, never class members)
# ===========================================================================

# The return contract of every member (see the header note).
# $1 = value, $2 = exit status (default 0).
tpath._ret() {
    RESULT="$1"
    if (( BASH_SUBSHELL > 0 )); then
        printf '%s' "$1"
    fi
    return "${2:-0}"
}

# Boolean answer: RESULT/stdout carry true|false and the exit status carries
# the same answer (R8). $1 = 0 for true, anything else for false.
tpath._retBool() {
    if [[ "$1" == "0" ]]; then
        tpath._ret "true" 0
    else
        tpath._ret "false" 1
    fi
}

# -> __tp_r = the part of $1 after the last `/` or `\` (FPC ExtractFileName).
tpath._fileName() {
    __tp_r="${1##*/}"
    __tp_r="${__tp_r##*"$__TPATH_BS"}"
}

# -> __tp_rootlen = length of the root of $1, following FPC ExtractFileDrive
#    plus the POSIX root: //server/share (UNC), C: / C:/ (drive), / .
tpath._rootLen() {
    local __tp_p="$1" __tp_n=${#1} __tp_i __tp_c
    __tp_rootlen=0
    if [[ -z "$__tp_p" ]]; then
        return 0
    fi
    if tpath._unc "$__tp_p"; then
        __tp_i=2
        while (( __tp_i < __tp_n )); do
            __tp_c="${__tp_p:__tp_i:1}"
            if [[ "$__tp_c" == "/" || "$__tp_c" == "$__TPATH_BS" ]]; then
                break
            fi
            (( __tp_i++ )) || :
        done
        (( __tp_i++ )) || :
        while (( __tp_i < __tp_n )); do
            __tp_c="${__tp_p:__tp_i:1}"
            if [[ "$__tp_c" == "/" || "$__tp_c" == "$__TPATH_BS" ]]; then
                break
            fi
            (( __tp_i++ )) || :
        done
        if (( __tp_i > __tp_n )); then
            __tp_i=$__tp_n
        fi
        __tp_rootlen=$__tp_i
        return 0
    fi
    if [[ "$__tp_p" == [A-Za-z]:* ]]; then
        __tp_rootlen=2
        __tp_c="${__tp_p:2:1}"
        if [[ "$__tp_c" == "/" || "$__tp_c" == "$__TPATH_BS" ]]; then
            __tp_rootlen=3
        fi
        return 0
    fi
    if [[ "$__tp_p" == /* ]] || [[ "$__tp_p" == "$__TPATH_BS"* ]]; then
        __tp_rootlen=1
    fi
    return 0
}

# -> __tp_r = the directory part of $1 (.NET Path.GetDirectoryName / FPC
#    ExtractFileDir): all trailing separators stripped, cut at the LAST
#    separator of EITHER kind, the root kept when nothing else is left, ""
#    when the path has no directory part. Input characters are preserved
#    (C:\f.txt -> C:\), FPC-style. This is finding G6-12.
tpath._dirName() {
    local __tp_p="$1" __tp_n=${#1} __tp_i __tp_c
    local __tp_rootlen
    tpath._rootLen "$__tp_p"
    if (( __tp_n <= __tp_rootlen )); then
        __tp_r=""
        return 0
    fi
    __tp_i=$__tp_n
    while (( __tp_i > __tp_rootlen )); do
        (( __tp_i-- )) || :
        __tp_c="${__tp_p:__tp_i:1}"
        if [[ "$__tp_c" == "/" || "$__tp_c" == "$__TPATH_BS" ]]; then
            break
        fi
    done
    while (( __tp_i > __tp_rootlen )); do
        __tp_c="${__tp_p:__tp_i-1:1}"
        if [[ "$__tp_c" != "/" && "$__tp_c" != "$__TPATH_BS" ]]; then
            break
        fi
        (( __tp_i-- )) || :
    done
    __tp_r="${__tp_p:0:__tp_i}"
    return 0
}

# -> __tp_r = the root of $1 (FPC ExtractFileDrive plus the POSIX root), with
#    the input characters preserved; "" when the path is relative.
tpath._pathRoot() {
    local __tp_rootlen
    __tp_r=""
    if [[ -z "$1" ]]; then
        return 0
    fi
    tpath._rootLen "$1"
    if (( __tp_rootlen == 0 )); then
        return 0
    fi
    if tpath._unc "$1"; then
        __tp_r="${1:0:__tp_rootlen}"
        return 0
    fi
    if [[ "$1" == [A-Za-z]:* ]]; then
        __tp_r="${1:0:2}"
        return 0
    fi
    __tp_r="${1:0:1}"
    return 0
}

# rc 0 when $1 is rooted (absolute or drive-relative), rc 1 otherwise.
tpath._rooted() {
    if [[ -z "$1" ]]; then
        return 1
    fi
    if [[ "$1" == /* ]] || [[ "$1" == "$__TPATH_BS"* ]] || [[ "$1" == [A-Za-z]:* ]]; then
        return 0
    fi
    return 1
}

# rc 0 when $1 starts with two separators of either kind (UNC).
tpath._unc() {
    local __tp_c1="${1:0:1}" __tp_c2="${1:1:1}"
    if [[ "$__tp_c1" != "/" && "$__tp_c1" != "$__TPATH_BS" ]]; then
        return 1
    fi
    if [[ "$__tp_c2" != "/" && "$__tp_c2" != "$__TPATH_BS" ]]; then
        return 1
    fi
    return 0
}

# -> __tp_r = the home directory (fork-free).
tpath._home() {
    __tp_r="${HOME:-}"
}

# -> __tp_r = the temp directory (fork-free).
tpath._tempPath() {
    if [[ -n "${TMPDIR:-}" ]]; then
        __tp_r="$TMPDIR"
    elif [[ -n "${TEMP:-}" ]]; then
        __tp_r="$TEMP"
    elif [[ -n "${TMP:-}" ]]; then
        __tp_r="$TMP"
    else
        __tp_r="/tmp"
    fi
}

# rc 0 when the name contains a character Windows forbids in a FILE name.
# $2 == "true" allows the wildcards * and ?. `~` is legal (G6-20).
tpath._badFileNameChars() {
    if [[ "$1" == *[[:cntrl:]]* ]]; then
        return 0
    fi
    if [[ "$1" == */* ]] || [[ "$1" == *"$__TPATH_BS"* ]]; then
        return 0
    fi
    if [[ "$1" == *[\<\>\|\":]* ]]; then
        return 0
    fi
    if [[ "${2:-false}" != "true" ]] && [[ "$1" == *[\*\?]* ]]; then
        return 0
    fi
    return 1
}

# rc 0 when the path contains a character Windows forbids in a PATH.
# Separators and the drive colon are legal here; wildcards depend on $2.
tpath._badPathChars() {
    if [[ "$1" == *[[:cntrl:]]* ]]; then
        return 0
    fi
    if [[ "$1" == *[\<\>\|\"]* ]]; then
        return 0
    fi
    if [[ "${2:-false}" != "true" ]] && [[ "$1" == *[\*\?]* ]]; then
        return 0
    fi
    return 1
}

# rc 0 when $1 is NOT usable as the name of a caller output variable or array
# (kcl/README.md 1.7). Shared by every member of the three filesystem units
# that fills a caller-named variable; a rejected name is rc 2 at the member.
tpath._badOutName() {
    case "${1:-}" in
        ""|RESULT|REPLY|IFS|this|__inst__|__class__) return 0 ;;
        __kk_*|__KK_*|__tp_*|__TPATH_*|__tf_*|__td_*) return 0 ;;
    esac
    if [[ ! "$1" =~ ^[A-Za-z_][A-Za-z_0-9]*$ ]]; then
        return 0
    fi
    return 1
}

# ---- shared filesystem helpers (R13; used by tfile and tdirectory) --------

# The stat flavour (launch L3.5-1 R1), probed lazily once per process - no
# fork at source time: gnu = `stat -c FMT` (GNU coreutils, busybox), bsd =
# `stat -f FMT` (FreeBSD, macOS), none = neither works. The cache does not
# survive `$( )`: a getter called in a command substitution probes once per
# subshell; a direct call (the RESULT mode) probes once for the whole shell.
__TP_STAT=''   # '' unknown | gnu | bsd | none

# rc 0 and __TP_STAT set when a usable stat exists; rc 1 (none) otherwise.
tpath._statFlavour() {
    if stat -c %Y -- / >/dev/null 2>&1; then
        __TP_STAT=gnu
    elif stat -f %m -- / >/dev/null 2>&1; then
        __TP_STAT=bsd
    else
        __TP_STAT=none
        return 1
    fi
    return 0
}

# -> __tp_e = the GNU `stat -c %LETTER` value of path $2, on either flavour.
# LETTER: X (access), Y (write), W (birth), a (octal mode). $3 == L adds -L
# (follow a symlink; both flavours accept it). rc 1 = stat failed.
tpath._stat() {
    local __tp_sf __tp_sm
    if [[ -z "$__TP_STAT" ]]; then
        tpath._statFlavour || return 1
    fi
    case "$__TP_STAT:$1" in
        gnu:[XYWa]) __tp_sf=-c; __tp_sm="%$1" ;;
        bsd:X) __tp_sf=-f; __tp_sm=%a ;;
        bsd:Y) __tp_sf=-f; __tp_sm=%m ;;
        bsd:W) __tp_sf=-f; __tp_sm=%B ;;
        bsd:a) __tp_sf=-f; __tp_sm=%Lp ;;
        *) return 1 ;;
    esac
    if [[ "${3:-}" == "L" ]]; then
        __tp_e=$(stat -L "$__tp_sf" "$__tp_sm" -- "$2" 2>/dev/null) || return 1
    else
        __tp_e=$(stat "$__tp_sf" "$__tp_sm" -- "$2" 2>/dev/null) || return 1
    fi
    return 0
}

# The one-call format of size, write time and raw mode, used by
# tfile.getSize and tdirectory.getEntriesInfo: -> __tp_sf = the flag,
# __tp_sm = the format (one line "SIZE MTIME MODE" per path), __tp_sb = the
# base of the MODE field: GNU `%f` is hex, BSD `%p` is octal. Both carry the
# file-type bits that tpath._modeKind reads. rc 1 = no usable stat.
tpath._statInfoFmt() {
    if [[ -z "$__TP_STAT" ]]; then
        tpath._statFlavour || return 1
    fi
    case "$__TP_STAT" in
        gnu) __tp_sf=-c; __tp_sm='%s %Y %f'; __tp_sb=16 ;;
        bsd) __tp_sf=-f; __tp_sm='%z %m %p'; __tp_sb=8 ;;
        *) return 1 ;;
    esac
    return 0
}

# rc 0 when $1 is a MODE field of the format above, in base __tp_sb: the
# guard that keeps a stray token out of $(( )).
tpath._isStatMode() {
    if (( __tp_sb == 8 )); then
        [[ "$1" =~ ^[0-7]+$ ]]
    else
        [[ "$1" =~ ^[0-9a-fA-F]+$ ]]
    fi
}

# -> __tp_k = the kind of raw mode $1 (a number): d directory, f regular
# file, l symlink, o anything else (FIFO, socket, device).
tpath._modeKind() {
    case $(( $1 & 0170000 )) in
        16384) __tp_k=d ;;   # S_IFDIR 0040000
        32768) __tp_k=f ;;   # S_IFREG 0100000
        40960) __tp_k=l ;;   # S_IFLNK 0120000
        *) __tp_k=o ;;
    esac
}

# -> __tp_r = "YYYY-MM-DD HH:MM:SS" of stat format $2 (%X, %Y or %W) for path
# $1. $3 == "true" formats in UTC. rc 1 = no such path / no such timestamp.
# The formatting is the printf builtin (no `date` fork); a temporary TZ=UTC0
# does not stick to the shell. printf reads the epochs -1 and -2 as "now" and
# "shell start": those two seconds are built from their minute (-60) in UTC,
# and in local time come from `date -d @E` (GNU, busybox) / `date -r E` (BSD),
# else (busybox has no -1) from their local minute too - exact unless the
# zone's 1969 offset has seconds (e.g. Africa/Monrovia, -0:44:30).
tpath._statTime() {
    local __tp_p="$1" __tp_f="${2#%}" __tp_utc="${3:-false}" __tp_e
    __tp_r=""
    # No `[[ -e ]]` probe first: `stat` already fails for a missing path, and
    # on NTFS an ACCESS-time read is destroyed by the extra access — Windows
    # rewrites a stored access time that is far in the past on the next
    # access, so the probe made getLastAccessTime answer "now" instead of the
    # value the setter had just stored. One syscall, one answer.
    tpath._stat "$__tp_f" "$__tp_p" || return 1
    # No birth time falls back to the write time: cygwin answers -1 (G6-26),
    # GNU 0, busybox the letter `W`, BSD 0 or -1 (launch L3.5-b C2).
    if [[ "$__tp_f" == "W" && ! "$__tp_e" =~ ^[1-9][0-9]*$ ]]; then
        tpath._stat Y "$__tp_p" || return 1
    fi
    if [[ ! "$__tp_e" =~ ^-?[0-9]+$ ]]; then
        return 1
    fi
    if [[ "$__tp_e" == -[12] ]]; then
        if [[ "$__tp_utc" == "true" ]]; then
            TZ=UTC0 printf -v __tp_r '%(%Y-%m-%d %H:%M)T:%02d' -60 $(( 60 + __tp_e ))
        else
            __tp_r=$(date -d "@$__tp_e" '+%Y-%m-%d %H:%M:%S' 2>/dev/null)                 || __tp_r=$(date -r "$__tp_e" '+%Y-%m-%d %H:%M:%S' 2>/dev/null)                 || printf -v __tp_r '%(%Y-%m-%d %H:%M)T:%02d' -60 $(( 60 + __tp_e ))
        fi
    elif [[ "$__tp_utc" == "true" ]]; then
        TZ=UTC0 printf -v __tp_r '%(%Y-%m-%d %H:%M:%S)T' "$__tp_e"
    else
        printf -v __tp_r '%(%Y-%m-%d %H:%M:%S)T' "$__tp_e"
    fi
    return 0
}

# Epoch seconds of a canonical UTC date string `YYYY-MM-DD HH:MM:SS` (years
# 1000..9999), computed in bash: no `date`, no fork (launch OG8: uutils 0.2.2
# `date -u -d` ignores -u for a zone-less string and reads local time).
# rc 0 + REPLY = the epoch; rc 1 when $1 is not canonical or names a date that
# does not exist (month 1-12, day within the month, Gregorian leap years,
# hour 0-23, minute 0-59, second 0-59). Days-from-civil after H. Hinnant; for
# years >= 1000 every operand is positive, so bash's truncating `/` is exact.
tpath._utcEpoch() {
    local __tp_s="${1:-}"
    local __tp_re='^([0-9]{4})-([0-9]{2})-([0-9]{2}) ([0-9]{2}):([0-9]{2}):([0-9]{2})$'
    if [[ ! "$__tp_s" =~ $__tp_re ]]; then
        return 1
    fi
    local __tp_y=$((10#${BASH_REMATCH[1]})) __tp_mo=$((10#${BASH_REMATCH[2]}))
    local __tp_d=$((10#${BASH_REMATCH[3]})) __tp_h=$((10#${BASH_REMATCH[4]}))
    local __tp_mi=$((10#${BASH_REMATCH[5]})) __tp_se=$((10#${BASH_REMATCH[6]}))
    local __tp_ml __tp_era __tp_yoe __tp_doy __tp_doe
    if (( __tp_mo < 1 || __tp_mo > 12 || __tp_h > 23 || __tp_mi > 59 || __tp_se > 59 )); then
        return 1
    fi
    case $__tp_mo in
        4|6|9|11) __tp_ml=30 ;;
        2)
            if (( __tp_y % 4 == 0 && (__tp_y % 100 != 0 || __tp_y % 400 == 0) )); then
                __tp_ml=29
            else
                __tp_ml=28
            fi ;;
        *) __tp_ml=31 ;;
    esac
    if (( __tp_d < 1 || __tp_d > __tp_ml )); then
        return 1
    fi
    if (( __tp_mo <= 2 )); then
        __tp_y=$(( __tp_y - 1 ))
    fi
    __tp_era=$(( __tp_y / 400 ))
    __tp_yoe=$(( __tp_y - __tp_era * 400 ))
    __tp_doy=$(( (153 * (__tp_mo > 2 ? __tp_mo - 3 : __tp_mo + 9) + 2) / 5 + __tp_d - 1 ))
    __tp_doe=$(( __tp_yoe * 365 + __tp_yoe / 4 - __tp_yoe / 100 + __tp_doy ))
    REPLY=$(( (__tp_era * 146097 + __tp_doe - 719468) * 86400 + __tp_h * 3600 + __tp_mi * 60 + __tp_se ))
    return 0
}

# Set a timestamp of $1. $2 = epoch seconds or a date string, $3 = touch flag
# (-a or -m), $4 == "true" reads a date STRING as UTC (an epoch is absolute
# and never shifts). A date string is `YYYY-MM-DD HH:MM:SS` everywhere; a
# canonical UTC string is converted in bash without `date` (launch OG8: uutils
# 0.2.2 `date -u -d` ignores -u for zone-less strings); every other form still
# needs a `date` that parses it correctly (`date -d`: GNU, busybox; BSD has
# `date -j -f`).
#
# G6-08: the old code went through `date +%Y%m%d%H%M.%S` and `touch -t`, and
# `touch -t` reads LOCAL time - so every *Utc setter stored a value shifted by
# the local offset (three hours on this box). Everything now goes through an
# EPOCH, formatted as a UTC stamp and given to `touch -t` under TZ=UTC0
# (POSIX; `touch -d @epoch` is GNU only), so set/get round-trips exactly in
# both zones (launch L3.5-1 R3).
tpath._touchTime() {
    local __tp_p="$1" __tp_v="${2:-}" __tp_flag="${3:-}" __tp_utc="${4:-false}"
    local __tp_e __tp_touch __tp_st
    if [[ ! -e "$__tp_p" && ! -L "$__tp_p" ]]; then
        return 1
    fi
    if [[ -z "$__tp_v" ]]; then
        return 1
    fi
    if [[ "$__tp_v" =~ ^[0-9]+$ ]]; then
        __tp_e="$__tp_v"
    elif [[ "$__tp_utc" == "true" ]]; then
        if tpath._utcEpoch "$__tp_v"; then
            __tp_e="$REPLY"
        elif [[ "$__tp_v" =~ ^[0-9]{4}-[0-9]{2}-[0-9]{2}\ [0-9]{2}:[0-9]{2}:[0-9]{2}$ ]]; then
            return 1   # canonical but not a date (2023-02-29, hour 24, ...)
        else
            __tp_e=$(date -u -d "$__tp_v" +%s 2>/dev/null) \
                || __tp_e=$(date -u -j -f '%Y-%m-%d %H:%M:%S' "$__tp_v" +%s 2>/dev/null) \
                || return 1
        fi
    else
        __tp_e=$(date -d "$__tp_v" +%s 2>/dev/null) \
            || __tp_e=$(date -j -f '%Y-%m-%d %H:%M:%S' "$__tp_v" +%s 2>/dev/null) \
            || return 1
    fi
    # Decimal, also with leading zeros (`0100` is 100, `08` is 8, not octal);
    # at most 12 digits, and a UTC year 1000..9999, the range `touch -t`
    # can express.
    if [[ ! "$__tp_e" =~ ^(-?)0*([0-9]{1,12})$ ]]; then
        return 1
    fi
    __tp_e=$(( ${BASH_REMATCH[1]}10#${BASH_REMATCH[2]} ))
    if (( __tp_e < -30610224000 || __tp_e > 253402300799 )); then
        return 1
    fi
    # Prefer POSIX/GNU touch over a vendor touch.exe earlier in PATH.
    __tp_touch="/usr/bin/touch"
    if [[ ! -x "$__tp_touch" ]]; then
        __tp_touch="$(command -v touch 2>/dev/null)" || return 1
    fi
    # -1 and -2 are "now" and "shell start" to printf: from their minute.
    if [[ "$__tp_e" == -[12] ]]; then
        TZ=UTC0 printf -v __tp_st '%(%Y%m%d%H%M)T.%02d' -60 $(( 60 + __tp_e )) || return 1
    else
        TZ=UTC0 printf -v __tp_st '%(%Y%m%d%H%M.%S)T' "$__tp_e" || return 1
    fi
    TZ=UTC0 "$__tp_touch" "$__tp_flag" -t "$__tp_st" -- "$__tp_p" 2>/dev/null
}

# Apply an FPC attribute token list to $1 with chmod. faReadOnly is the only
# token a POSIX filesystem has; every other list clears the read-only bit.
tpath._chmodAttrs() {
    local __tp_p="$1" __tp_a="${2:-}"
    if [[ ! -e "$__tp_p" ]]; then
        return 1
    fi
    if [[ "$__tp_a" == *faReadOnly* ]]; then
        chmod -- a-w "$__tp_p" 2>/dev/null || return 1   # `--` before the mode: BSD getopt stops at the mode (launch L3.5-2)
    else
        chmod -- u+w "$__tp_p" 2>/dev/null || return 1
    fi
    return 0
}

# -> __tp_r = the FPC attribute token list of $1. $2 == "false" describes the
#    LINK instead of its target: `stat -L` FOLLOWS, so it belongs to the
#    follow_link == "true" branch, where the old code had it backwards
#    (G6-14). rc 1 = no such path.
tpath._attrs() {
    local __tp_p="$1" __tp_follow="${2:-true}" __tp_mode __tp_name __tp_e
    __tp_r=""
    if [[ -z "$__tp_p" ]]; then
        return 1
    fi
    if [[ "$__tp_follow" == "false" ]]; then
        tpath._stat a "$__tp_p" || return 1
    else
        tpath._stat a "$__tp_p" L || return 1
    fi
    __tp_mode="$__tp_e"
    if [[ -z "$__tp_mode" ]]; then
        return 1
    fi
    tpath._fileName "$__tp_p"
    __tp_name="$__tp_r"
    # A symlink is a directory only when we FOLLOW it: `[[ -d ]]` always
    # follows, so the not-follow branch has to exclude links itself.
    if [[ -d "$__tp_p" ]] && { [[ "$__tp_follow" != "false" ]] || [[ ! -L "$__tp_p" ]]; }; then
        __tp_r="faDirectory"
    else
        __tp_r="faNormal"
    fi
    # Read-only comes from the MODE that was just read, not from `-w`: `-w`
    # follows a symlink unconditionally, which is what made the FollowLink
    # answers identical (G6-14). Owner write bit clear = faReadOnly.
    if [[ "$__tp_mode" =~ ^[0-7]?[0-7][0-7][0-7]$ ]]; then
        if (( (8#${__tp_mode: -3:1} & 2) == 0 )); then
            __tp_r="${__tp_r},faReadOnly"
        fi
    elif [[ ! -w "$__tp_p" ]]; then
        __tp_r="${__tp_r},faReadOnly"
    fi
    if [[ "$__tp_name" == .* ]]; then
        __tp_r="${__tp_r},faHidden"
    fi
    if [[ "$__tp_mode" =~ ^[0-7]?[0-7][0-7][0-7]$ ]] && (( (8#${__tp_mode: -3:1} & 4) == 0 )); then
        __tp_r="${__tp_r},faSystem"
    fi
    return 0
}

# -> __tp_r = the absolute path $1 (starts with `/`) normalised lexically:
# empty and `.` components dropped, `..` pops one (never above `/`), no
# trailing `/`. Symlinks are not resolved (bash only, no fork).
tpath._normPath() {
    local __tp_rest="${1#/}" __tp_c IFS=/
    local -a __tp_st=()
    while :; do
        __tp_c="${__tp_rest%%/*}"
        case "$__tp_c" in
            ""|.) ;;
            ..) if (( ${#__tp_st[@]} )); then unset '__tp_st[-1]'; fi ;;
            *) __tp_st+=("$__tp_c") ;;
        esac
        [[ "$__tp_rest" == */* ]] || break
        __tp_rest="${__tp_rest#*/}"
    done
    __tp_r="/${__tp_st[*]}"
}

# ===========================================================================
# Method bodies (real bash functions; extracted by `build`)
# ===========================================================================

# ---- property accessors ---------------------------------------------------

tpath.getAltDirectorySeparatorChar() {
    tpath._ret "$__TPATH_ALT_DIRECTORY_SEPARATOR_CHAR"
}

tpath.getDirectorySeparatorChar() {
    tpath._ret "$__TPATH_DIRECTORY_SEPARATOR_CHAR"
}

tpath.getExtensionSeparatorChar() {
    tpath._ret "$__TPATH_EXTENSION_SEPARATOR_CHAR"
}

tpath.getPathSeparator() {
    tpath._ret "$__TPATH_PATH_SEPARATOR"
}

tpath.getVolumeSeparatorChar() {
    tpath._ret "$__TPATH_VOLUME_SEPARATOR_CHAR"
}

# ---- combination and analysis ---------------------------------------------

tpath.combine() {
    local path1="${1:-}" path2="${2:-}"

    if [[ -n "$path2" ]] && tpath._rooted "$path2"; then
        tpath._ret "$path2"
        return 0
    fi
    if [[ -z "$path1" ]]; then
        tpath._ret "$path2"
        return 0
    fi
    if [[ -z "$path2" ]]; then
        tpath._ret "$path1"
        return 0
    fi
    # ALL trailing separators of either kind, not just one (G6-22), and the
    # joint is DirectorySeparatorChar = `/` (D5, G6-15) - the old body emitted
    # `\`, and its own parsers could not read the result back.
    while [[ "$path1" == */ ]] || [[ "$path1" == *"$__TPATH_BS" ]]; do
        path1="${path1%?}"
    done
    tpath._ret "${path1}${__TPATH_DIRECTORY_SEPARATOR_CHAR}${path2}"
}

tpath.getFileName() {
    local __tp_r
    if [[ -z "${1:-}" ]]; then
        tpath._ret ""
        return 0
    fi
    tpath._fileName "$1"
    tpath._ret "$__tp_r"
}

tpath.getDirectoryName() {
    local __tp_r
    if [[ -z "${1:-}" ]]; then
        tpath._ret ""
        return 0
    fi
    tpath._dirName "$1"
    tpath._ret "$__tp_r"
}

tpath.getExtension() {
    local __tp_r name
    if [[ -z "${1:-}" ]]; then
        tpath._ret ""
        return 0
    fi
    tpath._fileName "$1"
    name="$__tp_r"
    if [[ "$name" != *.* ]]; then
        tpath._ret ""
        return 0
    fi
    tpath._ret ".${name##*.}"
}

tpath.getFileNameWithoutExtension() {
    local __tp_r name
    if [[ -z "${1:-}" ]]; then
        tpath._ret ""
        return 0
    fi
    tpath._fileName "$1"
    name="$__tp_r"
    if [[ "$name" != *.* ]]; then
        tpath._ret "$name"
        return 0
    fi
    tpath._ret "${name%.*}"
}

# FPC ChangeFileExt: the scan for the extension separator stops at the first
# directory or drive separator, so a dot in a DIRECTORY name is never touched
# (G6-02: `changeExtension dir.d/file .txt` used to answer `dir.txt`, and
# `changeExtension /home/u/.config/app/file .bak` answered `/home/u/.bak`).
tpath.changeExtension() {
    local __tp_r path extension dir name base
    path="${1:-}"
    extension="${2:-}"
    if [[ -z "$path" ]]; then
        tpath._ret ""
        return 0
    fi
    tpath._fileName "$path"
    name="$__tp_r"
    dir="${path%"$name"}"
    if [[ "$name" == *.* ]]; then
        base="${name%.*}"
    else
        base="$name"
    fi
    if [[ -n "$extension" ]]; then
        if [[ "$extension" != .* ]]; then
            extension=".$extension"
        fi
        tpath._ret "${dir}${base}${extension}"
    else
        tpath._ret "${dir}${base}"
    fi
}

tpath.hasExtension() {
    local __tp_r
    if [[ -z "${1:-}" ]]; then
        tpath._retBool 1
        return $?
    fi
    tpath._fileName "$1"
    if [[ "$__tp_r" == *.* ]]; then
        tpath._retBool 0
    else
        tpath._retBool 1
    fi
}

# ---- root / rooted / relative ---------------------------------------------

# FPC ExtractFileDrive semantics with the input characters preserved:
# //server/share for UNC (G6-22 - the old body stopped after the server),
# C: for a drive, the leading separator otherwise.
tpath.getPathRoot() {
    local __tp_r
    tpath._pathRoot "${1:-}"
    tpath._ret "$__tp_r"
}

tpath.isPathRooted() {
    if tpath._rooted "${1:-}"; then
        tpath._retBool 0
    else
        tpath._retBool 1
    fi
}

# G6-16: the old body ran `$(tpath.isPathRooted "$path")` - a fork per call
# (21 ms per 200 calls). The sibling logic is a plain helper now.
tpath.isRelativePath() {
    if tpath._rooted "${1:-}"; then
        tpath._retBool 1
    else
        tpath._retBool 0
    fi
}

# G6-13: `realpath` without -m answered the RAW relative input as soon as an
# intermediate component was missing, and -e answered nothing at all. -m
# resolves a path whose components need not exist.
tpath.getFullPath() {
    local path full
    path="${1:-}"
    if [[ -z "$path" ]]; then
        tpath._ret ""
        return 0
    fi
    if command -v realpath >/dev/null 2>&1; then
        full="$(realpath -m -- "$path" 2>/dev/null)" || full=""
        if [[ -n "$full" ]]; then
            tpath._ret "$full"
            return 0
        fi
    fi
    if command -v readlink >/dev/null 2>&1; then
        full="$(readlink -m -- "$path" 2>/dev/null)" || full=""
        if [[ -n "$full" ]]; then
            tpath._ret "$full"
            return 0
        fi
    fi
    # Neither has -m (busybox, BSD): a lexical normaliser (launch L3.5-1 R5).
    # It does not resolve symlinks, so with a symlink in the path this answer
    # differs from GNU's. A drive-rooted or UNC path is answered as given.
    if tpath._rooted "$path"; then
        full="$path"
    else
        full="$PWD/$path"
    fi
    if [[ "$full" == /* ]] && ! tpath._unc "$full"; then
        local __tp_r
        tpath._normPath "$full"
        full="$__tp_r"
    fi
    tpath._ret "$full"
}

# ---- path type detection --------------------------------------------------

tpath.isUNCPath() {
    if [[ -n "${1:-}" ]] && tpath._unc "$1"; then
        tpath._retBool 0
    else
        tpath._retBool 1
    fi
}

tpath.isUNCRooted() {
    if [[ -n "${1:-}" ]] && tpath._unc "$1"; then
        tpath._retBool 0
    else
        tpath._retBool 1
    fi
}

tpath.isDriveRooted() {
    if [[ "${1:-}" == [A-Za-z]:* ]]; then
        tpath._retBool 0
    else
        tpath._retBool 1
    fi
}

tpath.isExtendedPrefixed() {
    local path="${1:-}"
    if [[ -n "$path" ]] && tpath._unc "$path" && [[ "${path:2:1}" == "?" ]]; then
        tpath._retBool 0
    else
        tpath._retBool 1
    fi
}

# G6-16: `$(uname -s)` on EVERY call cost 45 ms per 200 calls; the platform is
# a load-time constant. G6-20: the answer used to be pure syntax - every `X:`
# was "true". A drive exists when its mount point does.
tpath.driveExists() {
    local path="${1:-}" letter
    if [[ -z "$path" ]] || (( __TPATH_IS_WINDOWS == 0 )); then
        tpath._retBool 1
        return $?
    fi
    if [[ "$path" != [A-Za-z]:* ]]; then
        tpath._retBool 1
        return $?
    fi
    letter="${path:0:1}"
    if [[ -d "$__TPATH_DRIVE_ROOT${letter,}" ]]; then
        tpath._retBool 0
    else
        tpath._retBool 1
    fi
}

# ---- system paths ---------------------------------------------------------

tpath.getTempPath() {
    local __tp_r
    tpath._tempPath
    tpath._ret "$__tp_r"
}

tpath.getHomePath() {
    local __tp_r
    tpath._home
    tpath._ret "$__tp_r"
}

tpath.getDocumentsPath() {
    local __tp_r
    tpath._home
    tpath._ret "$__tp_r/Documents"
}

tpath.getDownloadsPath() {
    local __tp_r
    tpath._home
    tpath._ret "$__tp_r/Downloads"
}

# ---- temporary and random names -------------------------------------------

tpath.getTempFileName() {
    local __tp_r temp_dir temp_file stamp
    tpath._tempPath
    temp_dir="$__tp_r"
    temp_file="$(mktemp "$temp_dir/tmp.XXXXXXXXXX" 2>/dev/null)" || temp_file=""
    if [[ -z "$temp_file" ]]; then
        printf -v stamp '%(%s)T' -1
        temp_file="$temp_dir/tmp_${stamp}_$RANDOM"
        if ! : > "$temp_file" 2>/dev/null; then
            tpath._ret "" 1
            return 1
        fi
    fi
    tpath._ret "$temp_file"
}

tpath.getGUIDFileName() {
    local use_separator="${1:-false}" guid stamp
    if command -v uuidgen >/dev/null 2>&1; then
        guid="$(uuidgen 2>/dev/null)"
        guid="${guid,,}"
        guid="${guid%$'\r'}"
        if [[ "$use_separator" == "false" ]]; then
            guid="${guid//-/}"
        fi
        tpath._ret "$guid"
        return 0
    fi
    printf -v stamp '%(%s)T' -1
    if [[ "$use_separator" == "false" ]]; then
        printf -v guid "%08x%04x%04x%04x%08x" \
            "$(( stamp ))" "$(( RANDOM & 0xFFFF ))" "$(( RANDOM & 0xFFFF ))" \
            "$(( RANDOM & 0xFFFF ))" "$(( (RANDOM << 16) | RANDOM ))"
    else
        printf -v guid "%08x-%04x-%04x-%04x-%012x" \
            "$(( stamp ))" "$(( RANDOM & 0xFFFF ))" "$(( RANDOM & 0xFFFF ))" \
            "$(( RANDOM & 0xFFFF ))" "$(( (RANDOM << 16) | RANDOM ))"
    fi
    tpath._ret "$guid"
}

tpath.getRandomFileName() {
    local stamp name
    printf -v stamp '%(%s)T' -1
    printf -v name "tmp_%x_%04x" "$(( stamp ))" "$RANDOM"
    tpath._ret "$name"
}

# ---- character and path validation ----------------------------------------

tpath.isValidFileNameChar() {
    local char="${1:-}"
    if [[ -z "$char" ]] || (( ${#char} != 1 )); then
        tpath._retBool 1
        return $?
    fi
    if tpath._badFileNameChars "$char" "false"; then
        tpath._retBool 1
    else
        tpath._retBool 0
    fi
}

tpath.isValidPathChar() {
    local char="${1:-}"
    if [[ -z "$char" ]] || (( ${#char} != 1 )); then
        tpath._retBool 1
        return $?
    fi
    if tpath._badPathChars "$char" "false"; then
        tpath._retBool 1
    else
        tpath._retBool 0
    fi
}

tpath.hasValidFileNameChars() {
    local filename="${1:-}" use_wildcards="${2:-false}"
    if [[ -z "$filename" ]]; then
        tpath._retBool 0
        return $?
    fi
    if tpath._badFileNameChars "$filename" "$use_wildcards"; then
        tpath._retBool 1
    else
        tpath._retBool 0
    fi
}

tpath.hasValidPathChars() {
    local path="${1:-}" use_wildcards="${2:-false}"
    if [[ -z "$path" ]]; then
        tpath._retBool 0
        return $?
    fi
    if tpath._badPathChars "$path" "$use_wildcards"; then
        tpath._retBool 1
    else
        tpath._retBool 0
    fi
}

# G6-21: the old body turned nocasematch OFF afterwards unconditionally, so a
# caller that had it ON lost it. Save what was there and put it back.
tpath.matchesPattern() {
    local filename="${1:-}" pattern="${2:-}" case_sensitive="${3:-true}"
    local had_nocase=1 matched=1
    if [[ -z "$filename" ]] || [[ -z "$pattern" ]]; then
        tpath._retBool 1
        return $?
    fi
    shopt -q nocasematch || had_nocase=0
    if [[ "$case_sensitive" == "false" ]]; then
        shopt -s nocasematch
    fi
    if [[ "$filename" == $pattern ]]; then
        matched=0
    fi
    if (( had_nocase )); then
        shopt -s nocasematch
    else
        shopt -u nocasematch
    fi
    tpath._retBool "$matched"
}

# ---- file attributes ------------------------------------------------------

tpath.getAttributes() {
    local __tp_r
    if tpath._attrs "${1:-}" "${2:-true}"; then
        tpath._ret "$__tp_r"
    else
        tpath._ret "" 1
    fi
}

# ===========================================================================
# Tools on PATH
#
# One rule for both members: an entry of the list is searched only when it
# starts with `/` (an empty or relative one never is: no program out of the
# current folder); slashes at its end do not count; a folder whose last part is
# system32 or syswow64, in any letter case, is one of Windows' (its find.exe,
# sort.exe and timeout.exe are other programs than the tools of that name). The
# list is separated by `:` on every system. No fork; nothing is expanded.
# ===========================================================================

# -> __tp_r = the entry $1 as a folder to look into, without the slashes at its
# end (`/` -> ""); rc 1 for an entry that is not searched.
tpath._searched() {
    [[ $1 == /* ]] || return 1
    __tp_r=${1%"${1##*[!/]}"}
}

# rc 0: the folder $1 (from tpath._searched) is one of Windows'.
tpath._windowsDir() {
    local __tp_u=${1,,}
    [[ $__tp_u == */system32 || $__tp_u == */syswow64 ]]
}

# rc 0: $1 is a tool: a file that is executable and not a directory.
tpath._isTool() {
    [[ -x $1 && ! -d $1 ]]
}

# NAME [PATHLIST] -> FOLDER/NAME of the first searched folder that has the tool
# and is not one of Windows'; rc 1 and "" for none; rc 2 for a NAME that is
# empty or holds a `/`. PATHLIST: $PATH when it is not given.
tpath.findTool() {
    if (( $# < 1 || $# > 2 )) || [[ -z $1 || $1 == */* ]]; then tpath._ret "" 2; return; fi
    local __tp_r __tp_d __tp_l="${2-${PATH-}}:"
    while [[ -n $__tp_l ]]; do
        __tp_d=${__tp_l%%:*}
        __tp_l=${__tp_l#*:}
        tpath._searched "$__tp_d" || continue
        if tpath._windowsDir "$__tp_r"; then continue; fi
        if tpath._isTool "$__tp_r/$1"; then
            tpath._ret "$__tp_r/$1"
            return 0
        fi
    done
    tpath._ret "" 1
}

# [PATHLIST] -> the list as it is; but when the first `find` of its searched
# entries lies in one of Windows' folders (a bash started with Windows' PATH),
# those folders after all the others, each group in its order. rc 0 always.
tpath.toolPath() {
    local __tp_r __tp_d __tp_l __tp_a='' __tp_b='' __tp_first=''
    local __tp_all=${1-${PATH-}}
    __tp_l=$__tp_all:
    while [[ -n $__tp_l ]]; do
        __tp_d=${__tp_l%%:*}
        __tp_l=${__tp_l#*:}
        if ! tpath._searched "$__tp_d"; then
            __tp_a+=:$__tp_d
        elif tpath._windowsDir "$__tp_r"; then
            __tp_b+=:$__tp_d
            if [[ -z $__tp_first ]] && tpath._isTool "$__tp_r/find"; then __tp_first=windows; fi
        else
            __tp_a+=:$__tp_d
            if [[ -z $__tp_first ]] && tpath._isTool "$__tp_r/find"; then __tp_first=other; fi
        fi
    done
    if [[ $__tp_first == windows ]]; then
        __tp_a+=$__tp_b
        __tp_all=${__tp_a:1}
    fi
    tpath._ret "$__tp_all"
}

# ===========================================================================
# Physical paths
#
# Which folder a path really names, and what lies above it: what a program asks
# before it writes or deletes below a folder. A wrong "no" of isInside may cost
# the user's files, so "not known" is an answer of its own (rc 3), never "no".
#
# The checks are PHYSICAL and builtin: `[[ A -ef B ]]` (one device and inode:
# links followed, a `..` after a link taken physically, case folded and 8.3
# aliases resolved on NTFS), `-d`: stats, no fork. A walk upward goes X, X/..,
# X/../.. - never by dirname: the textual parents of J/link/x are J/link and J,
# a link in the middle fools them - until X -ef X/.. (the root), a drive's root
# on the Windows runtimes, or __TPATH_WALK_MAX steps (a loop, a path the system
# finds too long: `deep`).
#
# On the Windows runtimes (OSTYPE cygwin* / msys*) `..` is physical only in the
# form /proc/cygdrive/x/... (probed after a junction and after a Cygwin link on
# Git-bash and Cygwin): a drive path's (C:/...) is textual, and a mount point's
# `..` is the runtime's namespace parent (/tmp/.. and /c/.. are the runtime's
# `/`). So every path is put into that form first (tpath._runtimePath).
#
# Limits (README.md, "Physical paths"): a Linux bind mount is not seen through
# (its `..` is the mount point's parent: the answer is for the place the path
# names); a Cygwin link whose target is a POSIX path through a mount point
# (`l -> /tmp`) walks up the namespace there; synthetic inode numbers (Cygwin
# hashes the path on FAT, exFAT and some SMB shares) make `-ef` false for two
# spellings of one folder, and a hash collision makes it true the other way.
#
# State, read once per shell by tpath._mounts and declared here as unread, so
# that a load image holds it so: MOK '' unread, 1 the table was read, 0 it was
# not or has no mount; MP[] / MS[] the mount points and their sources, MF[] a
# mount point that folds case in lower case ('' one that does not); CYP the
# cygdrive prefix. DRV[] the drives' roots as last looked for (tpath._drives:
# a drive may come later). Knobs for tests: MTAB the table's
# path, WALK_MAX the steps of a walk (a value that is no number: 256).
# ===========================================================================
__TPATH_MTAB=/proc/mounts __TPATH_WALK_MAX=256
__TPATH_MOK='' __TPATH_CYP=''
__TPATH_MP=() __TPATH_MS=() __TPATH_MF=() __TPATH_DRV=()

# rc 0 on the Windows runtimes. OSTYPE at the call, not the constant of the load.
tpath._winRuntime() {
    [[ ${OSTYPE-} == cygwin* || ${OSTYPE-} == msys* ]]
}

# rc 0 when $1 is NOT usable as the caller's output array: a name that
# tpath._badOutName refuses, a readonly variable (an assignment would end the
# caller's function) or an associative array. No pattern match that the
# caller's nocasematch reaches.
tpath._badOutArray() {
    local -
    if tpath._badOutName "$1"; then return 0; fi
    set +u   # (the attributes of an array without elements)
    local -n __tp_o=$1
    local __tp_c=${__tp_o@a}
    if [ "${__tp_c#*r}" != "$__tp_c" ] || [ "${__tp_c#*A}" != "$__tp_c" ]; then return 0; fi
    return 1
}

# -> __tp_c = the letter $1 (A-Z, a-z) in lower case. By a table: `${x,}` goes
# by the locale, and a Turkish one makes another letter of `I`.
tpath._lower() {
    local __tp_i=ABCDEFGHIJKLMNOPQRSTUVWXYZ
    __tp_c=$1
    __tp_i=${__tp_i%%"$1"*}
    if (( ${#__tp_i} < 26 )); then
        __tp_c=abcdefghijklmnopqrstuvwxyz
        __tp_c=${__tp_c:${#__tp_i}:1}
    fi
}

# -> __tp_r = $1 with A-Z in lower case, the other characters as they are. No
# locale takes part: not `${1,,}` (tpath._lower).
tpath._fold() {
    local __tp_c __tp_i
    __tp_r=$1
    if [[ $1 != *[ABCDEFGHIJKLMNOPQRSTUVWXYZ]* ]]; then return 0; fi
    for __tp_i in A B C D E F G H I J K L M N O P Q R S T U V W X Y Z; do
        tpath._lower "$__tp_i"
        __tp_r=${__tp_r//"$__tp_i"/"$__tp_c"}
    done
}

# __tp_p (the caller's) with each run of slashes and each `.` between slashes
# made one slash: neither takes part in the match of a mount point. A `/` or a
# `/.` at the end stays.
tpath._oneSlash() {
    while [[ $__tp_p == *//* || $__tp_p == */./* ]]; do
        __tp_p=${__tp_p//\/\///}
        __tp_p=${__tp_p//\/.\///}
    done
}

# The mount table of a Windows runtime, read once (MOK): __TPATH_MTAB
# (/proc/mounts, `SOURCE POINT TYPE ...`, a blank in a field as \040) through
# mapfile, no fork. MP[] / MS[]: drive paths C:/... and UNC //host/share/...
# only; the drive rows `C: /c` give CYP, the cygdrive prefix (`/` on Git-bash
# and MSYS2, /cygdrive on Cygwin), other rows are left out. MF[]: a mount with
# `posix=0` among its options (Git-bash's /tmp) is found in any letter case, the
# others (/bin, /usr/bin) and the prefix in their own only.
tpath._mounts() {
    if [[ -n $__TPATH_MOK ]]; then return 0; fi
    [[ ${LC_ALL[@]@a} == *r* ]] || local LC_ALL=C
    local __tp_l __tp_s __tp_m __tp_r __tp_b=ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz
    local -a __tp_t=()
    __TPATH_MOK=0 __TPATH_MP=() __TPATH_MS=() __TPATH_MF=() __TPATH_CYP=''
    { mapfile -t __tp_t < "${__TPATH_MTAB-}"; } 2>/dev/null || return 0
    for __tp_l in ${__tp_t[@]+"${__tp_t[@]}"}; do
        __tp_s=${__tp_l%% *} __tp_m=${__tp_l#* } __tp_m=${__tp_m%% *}
        __tp_s=${__tp_s//\\040/ } __tp_s=${__tp_s//\\011/$'\t'} __tp_s=${__tp_s//\\012/$'\n'} __tp_s=${__tp_s//\\134/\\}
        __tp_m=${__tp_m//\\040/ } __tp_m=${__tp_m//\\011/$'\t'} __tp_m=${__tp_m//\\012/$'\n'} __tp_m=${__tp_m//\\134/\\}
        if ! [[ $__tp_m == /* ]]; then continue; fi
        if [[ $__tp_s == ["$__tp_b"]: ]]; then
            __TPATH_CYP=${__tp_m%/*}
            __TPATH_CYP=${__TPATH_CYP:-/}
        elif [[ $__tp_s == ["$__tp_b"]:/* || $__tp_s == //[!/]* ]]; then
            __TPATH_MP+=("$__tp_m") __TPATH_MS+=("$__tp_s")
            __tp_l=${__tp_l#* } __tp_l=${__tp_l#* } __tp_l=${__tp_l#* } __tp_l=,${__tp_l%% *}, __tp_r=''
            if [ "${__tp_l#*,posix=0,}" != "$__tp_l" ]; then tpath._fold "$__tp_m"; fi
            __TPATH_MF+=("$__tp_r")
        fi
    done
    if (( ${#__TPATH_MP[@]} )); then __TPATH_MOK=1; fi
}

# DRV[] = the roots /proc/cygdrive/x that exist now (26 stats).
tpath._drives() {
    local __tp_c
    __TPATH_DRV=()
    for __tp_c in a b c d e f g h i j k l m n o p q r s t u v w x y z; do
        if [[ -d /proc/cygdrive/$__tp_c ]]; then __TPATH_DRV+=("/proc/cygdrive/$__tp_c"); fi
    done
}

# Is the path $1 the mount point $2 (in lower case, MF) or below it, in any
# letter case: rc 0 yes, 1 no, 2 not sure. Sure only for A-Z: the runtime folds
# other letters by Windows' own table. Not sure: all the rest is the same, and
# the mount point has a letter that is not ASCII; or $1 has one where the mount
# point has an i, k or s (the only ASCII letters that are the other case of one:
# U+0130, U+0131, U+017F, U+212A).
tpath._mountFold() {
    local __tp_r=${1#/}/ __tp_t=${2#/}/ __tp_q='' __tp_u __tp_v
    while [[ -n $__tp_t ]]; do
        __tp_u=${__tp_r%%/*} __tp_r=${__tp_r#*/} __tp_t=${__tp_t#*/}
        if [[ -z $__tp_u ]]; then return 1; fi
        __tp_q+=/$__tp_u
    done
    tpath._fold "$__tp_q"
    if [ "$__tp_r" = "$2" ]; then return 0; fi
    __tp_q=$__tp_r __tp_u=${__tp_q//[![:ascii:]]/} __tp_v=${2//[![:ascii:]]/}
    if [ "$__tp_u" = "$__tp_q" ] && [ "$__tp_v" = "$2" ]; then return 1; fi
    if [ "${__tp_u//[iks]/}" != "${__tp_v//[iks]/}" ]; then return 1; fi
    if [ "$__tp_v" = "$2" ] && (( ${#__tp_u} >= ${#__tp_v} )); then return 1; fi
    return 2
}

# -> __tp_k = where the POSIX path $1 lies: the index of the longest mount
# point that is $1 or a prefix of it by whole components (its letter case kept,
# or folded where the mount folds: MF); -2 a drive of /proc/cygdrive below the
# cygdrive prefix; -3 the prefix itself; -1 nowhere, or it is not sure in which
# mount (tpath._mountFold; two of one length). `[ ]` and substrings: the
# caller's nocasematch does not reach them.
tpath._mountOf() {
    local __tp_y=${__TPATH_CYP%/} __tp_i __tp_c __tp_n=0 __tp_z=0 __tp_s
    local __tp_l=ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz
    __tp_k=-1
    if [[ -n $__tp_y ]] && { [ "$1" = "$__tp_y" ] || [ "$1" = "$__tp_y/" ]; }; then __tp_k=-3; return 0; fi
    if [[ -n $__TPATH_CYP ]] && [ "${1:0:${#__tp_y}+1}" = "$__tp_y/" ]; then
        __tp_c=${1:${#__tp_y}+1}
        if [[ $__tp_c == ["$__tp_l"] || $__tp_c == ["$__tp_l"]/* ]]; then
            tpath._lower "${__tp_c:0:1}"
            if [[ -d /proc/cygdrive/$__tp_c ]]; then __tp_k=-2; return 0; fi
        fi
    fi
    for __tp_i in "${!__TPATH_MP[@]}"; do
        __tp_c=${__TPATH_MP[__tp_i]} __tp_s=1
        if [ "$__tp_c" = / ] || [ "$1" = "$__tp_c" ] || [ "${1:0:${#__tp_c}+1}" = "$__tp_c/" ]; then __tp_s=0
        elif [[ -n ${__TPATH_MF[__tp_i]} ]]; then
            __tp_s=0
            tpath._mountFold "$1" "${__TPATH_MF[__tp_i]}" || __tp_s=$?
        fi
        if (( __tp_s == 1 )); then continue; fi
        if (( __tp_s == 2 || ${#__tp_c} == __tp_n )); then
            if (( ${#__tp_c} > __tp_z )); then __tp_z=${#__tp_c}; fi
        elif (( ${#__tp_c} > __tp_n )); then __tp_k=$__tp_i __tp_n=${#__tp_c}; fi
    done
    if (( __tp_z && __tp_z >= __tp_n )); then __tp_k=-1; fi
}

# PATH -> __tp_r = PATH as the walk upward needs it. Elsewhere than on the
# Windows runtimes: PATH as it is. On them `\` is read as `/`; a relative PATH is
# taken from $PWD; then a drive path (C:, C:/...), a path below the cygdrive
# prefix (/c/..., /cygdrive/c/...: a drive /proc/cygdrive/c has) and a path below
# a mount of the table (its Windows source) become /proc/cygdrive/x/..., a UNC
# path stays //host/share/...; the rest is kept as written (a `..`, a `/` or `/.`
# at the end) but for repeated slashes and a `.` in the middle. Kept as they
# are: the cygdrive prefix itself, /proc and /dev paths, //host, and `//`: the
# root of the network, another folder than `/`.
#
# rc 1 and '': PATH cannot be placed, that is: a `..` that climbs above the mount
# point, drive or share the path starts at (the runtime's namespace and the
# physical walk part there), or that leads from one mount to another (the
# runtime goes there, the source's own folders do not), or in a /proc or /dev
# path; a drive-relative C:x; a relative PATH while $PWD is not the working
# folder; a POSIX path with the mount table unreadable or whose mount is not
# sure (tpath._mountOf); one `\` at the start, or three slashes and more with a
# `\` among them (the runtime takes the current drive's root there: `\bin` is
# C:/bin); the Windows forms //?/... and //./... .
tpath._runtimePath() {
    local __tp_p=${1//\\//} __tp_t __tp_c __tp_i __tp_k __tp_o __tp_d=0 __tp_up=0
    local __tp_l=ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz
    __tp_r=$1
    if ! tpath._winRuntime; then return 0; fi
    __tp_r=''
    if ! [[ $__tp_p == /* || $__tp_p == ["$__tp_l"]:* ]]; then
        [[ ${PWD-} == /* && $PWD -ef . ]] || return 1
        __tp_p=${PWD%/}/$__tp_p
    fi
    __tp_t=${1%%[!/\\]*}
    if (( ${#__tp_t} != 2 )) && [[ $__tp_t == *\\* ]]; then return 1; fi
    # (three slashes and more are one; two are the network's)
    if [[ $__tp_p == ///* ]]; then __tp_p=/${__tp_p#"${__tp_p%%[!/]*}"}; fi
    if [[ $__tp_p == //* ]]; then
        __tp_o=${__tp_p:2}
        __tp_o=//${__tp_o%%/*}
        case $__tp_o in '//?'|//.|//..) return 1 ;; esac
        __tp_p=${__tp_p:${#__tp_o}}
        if [[ -z $__tp_p || $__tp_p == / ]]; then __tp_r=$__tp_o$__tp_p; return 0; fi
        tpath._oneSlash
        __tp_c=${__tp_p:1}
        __tp_c=${__tp_c%%/*}
        if [ "$__tp_c" = .. ]; then return 1; fi
        __tp_o+=/$__tp_c __tp_t=${__tp_p:${#__tp_c}+1}
    else
        tpath._oneSlash
        if [[ $__tp_p == */../* || $__tp_p == */.. ]]; then __tp_up=1; fi
        if [[ $__tp_p == ["$__tp_l"]:* ]]; then
            __tp_t=${__tp_p:2}
            [[ -z $__tp_t || $__tp_t == /* ]] || return 1
            tpath._lower "${__tp_p:0:1}"
            __tp_o=/proc/cygdrive/$__tp_c
        elif [ "${__tp_p:0:15}" = /proc/cygdrive/ ] && [[ ${__tp_p:15} == ["$__tp_l"] || ${__tp_p:15} == ["$__tp_l"]/* ]]; then
            tpath._lower "${__tp_p:15:1}"
            __tp_o=/proc/cygdrive/$__tp_c __tp_t=${__tp_p:16}
        elif [ "$__tp_p" = /proc ] || [ "${__tp_p:0:6}" = /proc/ ] || [ "$__tp_p" = /dev ] || [ "${__tp_p:0:5}" = /dev/ ]; then
            (( ! __tp_up )) || return 1
            __tp_r=$__tp_p
            return 0
        else
            tpath._mounts
            [ "$__TPATH_MOK" = 1 ] || return 1
            tpath._mountOf "$__tp_p"
            if (( __tp_up )); then
                __tp_i=$__tp_k
                tpath._normPath "$__tp_p"
                tpath._mountOf "$__tp_r"
                __tp_r=''
                (( __tp_k == __tp_i )) || return 1
            fi
            case $__tp_k in
                -1) return 1 ;;
                -3) __tp_r=$__tp_p; return 0 ;;
                -2)
                    __tp_c=${__TPATH_CYP%/}
                    __tp_t=${__tp_p:${#__tp_c}+2}
                    tpath._lower "${__tp_p:${#__tp_c}+1:1}"
                    __tp_o=/proc/cygdrive/$__tp_c ;;
                *)
                    __tp_c=${__TPATH_MP[__tp_k]} __tp_o=${__TPATH_MS[__tp_k]%/}
                    __tp_t=${__tp_p:${#__tp_c}}
                    if [ "$__tp_c" = / ]; then __tp_t=/$__tp_t; fi
                    if [[ $__tp_o == ["$__tp_l"]:* ]]; then
                        tpath._lower "${__tp_o:0:1}"
                        __tp_o=/proc/cygdrive/$__tp_c${__tp_o:2}
                    fi ;;
            esac
        fi
    fi
    # (`..` never above the start: the runtime takes the namespace's parent there)
    __tp_c=$__tp_t/
    while [[ -n $__tp_c ]]; do
        __tp_i=${__tp_c%%/*} __tp_c=${__tp_c#*/}
        if [ "$__tp_i" = .. ]; then
            __tp_d=$(( __tp_d - 1 ))
            (( __tp_d >= 0 )) || return 1
        elif [[ -n $__tp_i ]] && ! [ "$__tp_i" = . ]; then __tp_d=$(( __tp_d + 1 )); fi
    done
    __tp_t=${__tp_t#/}
    __tp_r=$__tp_o${__tp_t:+/$__tp_t}
    if [[ $__tp_p == */ && $__tp_r != */ ]]; then __tp_r+=/; fi
}

# The walk upward from the folder __tp_x (the caller's, from tpath._runtimePath)
# through its physical ancestors. BASE $1: rc 0 when one of them is it (`-ef`,
# tested before the stops: `/` lies in `/`). BASE '': each one goes into the
# caller's array __tp_a. rc 1: the root was reached (X -ef X/..; on the Windows
# runtimes also a drive's root, whose `..` is the runtime's /proc/cygdrive). On
# Git-bash and MSYS2 that is the runtime's `/`, the `..` of /usr too: only the
# list of drives tells them apart, so it is made anew before the walk goes on.
# rc 3 and __tp_why: `notdir` __tp_x is no folder, `deep` WALK_MAX steps
# without an answer.
tpath._walkUp() {
    local __tp_i=0 __tp_m=${__TPATH_WALK_MAX-} __tp_w=0 __tp_u __tp_v
    if [[ -z $__tp_m || $__tp_m == *[!0123456789]* || ${#__tp_m} -gt 6 ]]; then __tp_m=256; fi
    if tpath._winRuntime; then __tp_w=1; tpath._mounts; fi
    if ! [[ -d $__tp_x ]]; then __tp_why=notdir; return 3; fi
    while (( __tp_i++ < 10#$__tp_m )); do
        if [[ -z $1 ]]; then __tp_a+=("$__tp_x"); elif [[ $__tp_x -ef $1 ]]; then return 0; fi
        # (`/` + `..` is `/..`, never `//..`: a share's path on the Windows runtimes)
        if [[ $__tp_x == */ ]]; then __tp_u=$__tp_x..; else __tp_u=$__tp_x/..; fi
        if [[ $__tp_x -ef $__tp_u ]]; then return 1; fi
        if (( __tp_w )) && [[ $__tp_u -ef /proc/cygdrive ]]; then
            for __tp_v in ${__TPATH_DRV[@]+"${__TPATH_DRV[@]}"}; do
                if [[ $__tp_x -ef $__tp_v ]]; then return 1; fi
            done
            # (a drive that came after the last look)
            tpath._drives
            for __tp_v in ${__TPATH_DRV[@]+"${__TPATH_DRV[@]}"}; do
                if [[ $__tp_x -ef $__tp_v ]]; then return 1; fi
            done
        fi
        __tp_x=$__tp_u
    done
    __tp_why=deep
    return 3
}

# DIR -> the physical path of the folder DIR, absolute; rc 1 and "" when it
# cannot be entered. `cd -P` to it and back, without a fork; in a subshell when
# the way back is not sure: $PWD is not the working folder (deleted, renamed)
# or cannot be entered, or PWD / OLDPWD is readonly.
tpath.getPhysicalPath() {
    if (( $# != 1 )) || [[ -z $1 ]]; then tpath._ret "" 2; return; fi
    local __tp_d=$1 __tp_r='' __tp_o=${PWD-} __tp_q=${OLDPWD-} __tp_u=${OLDPWD+x}
    local __tp_e=${OLDPWD[@]@a} __tp_x=${PWD[@]@a} __tp_l=ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz
    [[ ${CDPATH[@]@a} == *r* ]] || local CDPATH=''
    # (a relative DIR from ./ : `-` is a name, and no CDPATH, a readonly one either)
    if [[ $__tp_d != /* ]] && ! { tpath._winRuntime && [[ $__tp_d == ["$__tp_l"]:* || ${__tp_d:0:1} == "$__TPATH_BS" ]]; }; then
        __tp_d=./$__tp_d
    fi
    # (tested first: an interactive shell's cdspell would correct the name)
    if ! [[ -d $__tp_d ]]; then tpath._ret "" 1; return; fi
    if [[ $__tp_o == /* && $__tp_o -ef . && -x . && $__tp_e$__tp_x != *r* ]]; then
        if { builtin cd -P -- "$__tp_d"; } 2>/dev/null; then
            if [[ $PWD == /* && $PWD -ef . ]]; then __tp_r=$PWD; fi
            # (-L: under the caller's `set -P` PWD would lose a link it goes through)
            if { builtin cd -L -- "$__tp_o"; } 2>/dev/null && [ "$PWD" != "$__tp_o" ]; then PWD=$__tp_o; fi
            if [[ -n $__tp_u ]]; then OLDPWD=$__tp_q
            else
                unset OLDPWD
                if [[ $__tp_e == *x* ]]; then export OLDPWD; fi
            fi
        fi
    else
        # (posix mode: only there `pwd -P` looks whether the shell's own idea of
        # its folder still holds, and `cd -P` builds a relative DIR's path on it.
        # The dot keeps newlines at the end)
        __tp_r=$({
            set -o posix
            builtin pwd -P >/dev/null || :
            set +o posix
            if builtin cd -P -- "$__tp_d" >/dev/null && [[ $PWD == /* && $PWD -ef . ]]; then builtin printf '%s.' "$PWD"; fi
        } 2>/dev/null) || __tp_r=''
        __tp_r=${__tp_r%.}
        if ! [[ -n $__tp_r && $__tp_r -ef $__tp_d ]]; then __tp_r=''; fi
    fi
    # (`cd //x` keeps both slashes also where they mean nothing)
    if [[ $__tp_r == //* ]] && ! tpath._winRuntime; then __tp_r=/${__tp_r#"${__tp_r%%[!/]*}"}; fi
    if [[ -z $__tp_r ]]; then tpath._ret "" 1; return; fi
    tpath._ret "$__tp_r"
}

# PATH -> PATH in the form whose `..` is physical (tpath._runtimePath); rc 1
# and "" when it cannot be placed.
tpath.getRuntimePath() {
    if (( $# != 1 )) || [[ -z $1 ]]; then tpath._ret "" 2; return; fi
    local __tp_r
    if tpath._runtimePath "$1"; then tpath._ret "$__tp_r"; else tpath._ret "" 1; fi
}

# The four below print nothing, in a subshell either: their callers run in one
# whose stdout is somebody else's.

# DIR BASE -> rc 0: the folder DIR is the folder BASE or lies physically below
# it, RESULT=""; rc 1: it does not, RESULT=""; rc 3: not known, RESULT = `path`
# (DIR or BASE cannot be placed), `notdir` (one of them is no folder), `deep`.
tpath.isInside() {
    RESULT=''
    if (( $# != 2 )) || [[ -z $1 || -z $2 ]]; then return 2; fi
    local __tp_r __tp_x __tp_b __tp_why='' __tp_s=0
    tpath._runtimePath "$1" || { RESULT=path; return 3; }
    __tp_x=$__tp_r
    tpath._runtimePath "$2" || { RESULT=path; return 3; }
    __tp_b=$__tp_r
    if ! [[ -d $__tp_b ]]; then RESULT=notdir; return 3; fi
    tpath._walkUp "$__tp_b" || __tp_s=$?
    RESULT=$__tp_why
    return "$__tp_s"
}

# DIR ARR -> ARR = DIR and its physical ancestors up to the root, RESULT = their
# number, rc 0; rc 3: the root was not reached, ARR = what was walked, RESULT as
# in isInside.
tpath.physicalAncestors() {
    RESULT=''
    if (( $# != 2 )) || [[ -z $1 ]] || tpath._badOutArray "$2"; then return 2; fi
    local __tp_r __tp_x __tp_why='' __tp_s=0
    local -a __tp_a=()
    local -n __tp_out=$2
    __tp_out=()
    tpath._runtimePath "$1" || { RESULT=path; return 3; }
    __tp_x=$__tp_r
    tpath._walkUp '' || __tp_s=$?
    __tp_out=(${__tp_a[@]+"${__tp_a[@]}"})
    if (( __tp_s != 1 )); then RESULT=$__tp_why; return 3; fi
    RESULT=${#__tp_a[@]}
}

# ARR -> ARR = /proc/cygdrive/x of each drive there is at this call (none
# elsewhere than on the Windows runtimes), RESULT = their number.
tpath.driveRoots() {
    RESULT=''
    if (( $# != 1 )) || tpath._badOutArray "$1"; then return 2; fi
    local -n __tp_out=$1
    __tp_out=()
    if ! tpath._winRuntime; then RESULT=0; return 0; fi
    tpath._drives
    __tp_out=(${__TPATH_DRV[@]+"${__TPATH_DRV[@]}"})
    RESULT=${#__TPATH_DRV[@]}
}

# DIR -> rc 0 when DIR is written as a root: `/` (any number of slashes); on the
# Windows runtimes, where `\` counts as `/`, also C:, C:/, //host, //host/share.
# Slashes at the end do not count. rc 1: it is not. The spelling alone: no file
# system. RESULT stays as it was, but for rc 2.
tpath.isRoot() {
    if (( $# != 1 )) || [[ -z $1 ]]; then RESULT=''; return 2; fi
    local __tp_p=$1 __tp_w=0 __tp_l=ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz
    if tpath._winRuntime; then __tp_w=1 __tp_p=${__tp_p//\\//}; fi
    __tp_p=${__tp_p%"${__tp_p##*[!/]}"}
    if [[ -z $__tp_p ]]; then return 0; fi
    if (( ! __tp_w )); then return 1; fi
    if [[ $__tp_p == ["$__tp_l"]: ]]; then return 0; fi
    [[ $__tp_p == //[!/]* ]] || return 1
    __tp_p=${__tp_p#//}
    if ! [[ $__tp_p == */* ]]; then return 0; fi
    __tp_p=${__tp_p#*/}
    __tp_p=${__tp_p#"${__tp_p%%[!/]*}"}
    ! [[ $__tp_p == */* ]]
}

# Finalize: extract the bodies above into the `tpath` class and generate the
# thin static dispatchers (see the header note). The class is named `tpath`,
# so the public API stays `tpath.<Method>` and the kklass metadata array
# `tpath_class_static_methods` is populated as before.
build tpath
