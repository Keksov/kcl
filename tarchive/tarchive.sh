#!/usr/bin/env bash
[[ ${__KK_UNITS[@]@a} == A* ]] || source "${BASH_SOURCE%tarchive.sh}../../kbool.sh" || return
kk.unit tarchive || return $__kk_unit_rc

# Locale self-heal (decision D6, kcl/README.md 1.6), as every kcl unit has it:
# kk.localeDefault exports LC_CTYPE=C.UTF-8 when none of LC_ALL, LC_CTYPE, LANG
# is set. The unit's own work is done on bytes (tarchive._do).
tarchive._settings() {
    kk.localeDefault
    return 0
}
kk.settings tarchive._settings LC_CTYPE || return

# (ktool: GNU tar)
kk.uses kklass_pascal || return
kk.uses ktool || return

# ---------------------------------------------------------------------------
# tarchive: what is in an archive; a static class without a screen.
#
#     tarchive.kindOf FILE            # RESULT = zip 7z rar tar tar.gz tar.bz2 tar.xz tar.zst;
#                                     # REPLY = name / content: what says so
#     tarchive.can KIND ACTION        # rc 0; rc 1 and RESULT = why not
#     tarchive.list FILE PREFIX       # the entries into PREFIX_name ...; RESULT = how many
#     tarchive.folder PREFIX DIR OUT  # what DIR holds, into OUT_name ...
#
# list in two halves, for a caller that runs the command itself (kcl/tjob):
#     tarchive.listJob FILE WORDS     # the array WORDS = the words of one command
#     tarchive.listRead OUT PREFIX    # OUT = the file with that command's stdout
#
# The arrays, one element per entry:
#   _name   the name: no `./` in front, no `/` at the end, no part empty or `.`
#   _kind   f file, d folder, l link, o other
#   _size   bytes, of files only      _mtime  seconds since 1970
#   _mode   octal                     _raw    the name as the archive has it
#   _link   a link's target; a hard link's first name, as it is in _name
#   _ld     a link: 1 to a folder of this archive, 2 to nothing that is in it
#   _flag   letters: u unsafe name, e encrypted, n cannot be named to the tool,
#           h hard link, v a folder without an entry of its own
# What is not known is empty. The order: by the folder an entry is in, then by
# its name, both in byte order; tarchive._folder relies on it.
#
# The return contract of the kcl static units (kcl/README.md 1.1): a DIRECT
# call prints nothing and leaves the value in RESULT, inside `$( )` it is
# printed once. rc 1: RESULT = the reason (kindOf: REPLY), no array is touched.
# rc 2: a malformed call. The `__tar_*` and `__TAR_*` names are reserved for
# this unit. Everything in an archive is foreign data: nothing here runs or
# expands it.
# ---------------------------------------------------------------------------
class tarchive
    public
        static proc kindOf
        static proc can
        static proc listJob
        static proc listRead
        static proc list
        static proc folder
end

# A driver: one per program. Not for callers of the unit. Both answer in REPLY,
# the reason with rc 1:
#   can KIND ACTION         does ACTION work here
#   listCommand KIND FILE   the caller's array __tar_w = the words of the command
class TArchiveDriver
    public
        abstract proc can
        abstract proc listCommand
end
class TTarDriver : TArchiveDriver
    public
        override proc can
        override proc listCommand
end

# the drivers of a kind: the first that can do an action does it
declare -gA __TAR_DRIVERS=(
    [zip]='' [7z]='' [rar]=''
    [tar]=TTarDriver [tar.gz]=TTarDriver [tar.bz2]=TTarDriver [tar.xz]=TTarDriver [tar.zst]=TTarDriver
)
# the program behind a compression, and its package: FreeBSD macOS Alpine Debian Fedora
declare -gA __TAR_PROG=( [tar.gz]=gzip [tar.bz2]=bzip2 [tar.xz]=xz [tar.zst]=zstd )
declare -gA __TAR_PKG=(
    [gzip]='gzip gzip gzip gzip gzip' [bzip2]='bzip2 bzip2 bzip2 bzip2 bzip2'
    [xz]='xz xz xz xz-utils xz' [zstd]='zstd zstd zstd zstd zstd'
)
# 1 on the Windows runtimes
declare -g __TAR_WIN=0
if [[ $OSTYPE == cygwin* || $OSTYPE == msys* ]]; then __TAR_WIN=1; fi
declare -ga __TAR_ARRAYS=( name kind size mtime mode ld raw link flag )

# ---- the parsed listing -----------------------------------------------------
# What a driver's command writes and tarchive._read takes in:
#     TARCHIVE 1 STATUS COUNT CODED
#     a line per array of __TAR_ARRAYS, in that order (none with COUNT 0)
#     END
# STATUS: the tool's, `cut` when it did not get so far, `odd` when it printed a
# line that is not understood. Each element ends in a BS (8). In names BEL, BS,
# TAB and LF (7 to 10) are BEL and 1 to 4, so neither end is in one, and names
# still compare in byte order; CODED = 1 when there is such a name.
#
# The awk text all drivers share. Any awk, in the C locale. A driver's own rules
# call add() per entry and set st; `win`: 1 on the Windows runtimes.
__TAR_AWK='
# Every name is a number, folders without an entry too: ID, NAME; P the folder it is in
# (a smaller number; 0 the top), U it is unsafe, B it is, or was, no folder
BEGIN { ID[""] = 0; NAME[0] = ""; K[0] = "d" }
# the name of the part B in the folder D
function join(d, b) { return d (d == "" || d == "/" ? "" : "/") b }
# -> the number of the part B in the folder with the number D
function child(d, b,   x) {
    x = join(NAME[d], b)
    if (!(x in ID)) {
        ID[x] = ++n; NAME[n] = x; P[n] = d; NEXT[n] = FIRST[d]; FIRST[d] = n
        if ((d in U) || b == ".." || b == "/" || win && (index(b, "\\") || !d && b ~ /^[A-Za-z]:/)) U[n] = 1
    }
    return ID[x]
}
# an entry
function add(raw, kind, size, time, bits, link, flag,   a, i, m, d) {
    d = substr(raw, 1, 1) == "/" ? child(0, "/") : 0
    m = split(raw, a, "/")
    for (i = 1; i <= m; i++) if (a[i] != "" && a[i] != ".") d = child(d, a[i])
    if (!d) return
    if (kind != "d") B[d] = 1
    K[d] = kind; S[d] = size; M[d] = time; O[d] = bits; L[d] = link; F[d] = flag; R[d] = raw
}
# RAW as a name
function clean(raw,   a, i, m, x) {
    x = substr(raw, 1, 1) == "/" ? "/" : ""
    m = split(raw, a, "/")
    for (i = 1; i <= m; i++) if (a[i] != "" && a[i] != ".") x = join(x, a[i])
    return x
}
# where the link LINK in the folder D leads: 1 a folder, 2 nothing that is here.
# Empty: something else, or not known, as behind another link
function leads(link, d,   a, i, m, x) {
    if (substr(link, 1, 1) == "/") return 2
    m = split(link, a, "/")
    for (i = 1; i <= m; i++) {
        if (a[i] == "" || a[i] == ".") continue
        if (K[d] != "d") return K[d] == "l" ? "" : 2
        if (a[i] != "..") {
            x = join(NAME[d], a[i])
            if (!(x in ID)) return 2
            d = ID[x]
        }
        else if (!d) return 2
        else d = P[d]
    }
    return K[d] == "d" ? 1 : ""
}
# A[LO..HI] in byte order, by merging
function sort(lo, hi,   w, i, j, k, m, e, t) {
    for (w = 1; w <= hi - lo; w *= 2) {
        for (i = lo; i + w <= hi; i = e) {
            j = i; k = m = i + w; e = m + w
            if (e > hi + 1) e = hi + 1
            if (A[m - 1] < A[m]) continue
            for (t = i; t < e; t++) T[t] = (k >= e || j < m && A[j] < A[k]) ? A[j++] : A[k++]
            for (t = i; t < e; t++) A[t] = T[t]
        }
    }
}
# seconds since 1970 of a day and a time, both UTC
function secs(y, m, d, H, MI, SE) {
    if (y < 1) return ""
    if (m < 3) { y--; m += 12 }
    d += 365 * y + int(y / 4) - int(y / 100) + int(y / 400) + int((153 * (m - 3) + 2) / 5) - 719469
    return sprintf("%.0f", ((d * 24 + H) * 60 + MI) * 60 + SE)
}
function put(a,   i) {
    for (i = 1; i <= n; i++) printf "%s\010", a[N[i]]
    print ""
}
END {
    m = 0
    for (i = 1; i <= n; i++) {
        if (!(i in K)) { K[i] = "d"; F[i] = "v" }
        if (P[i] in B) B[i] = U[i] = 1
        if (i in U) F[i] = "u" F[i]
        if (index(NAME[i] R[i] L[i], "\007")) coded = 1
        if (i in FIRST) A[++m] = NAME[i]
    }
    for (i = 1; i <= n; i++) if (K[i] == "l" && !(i in U)) D[i] = leads(L[i], P[i])
    # the folders in order, and in each what is in it
    sort(1, m)
    for (i = 1; i <= m; i++) DIR[i] = ID[A[i]]
    for (i = t = 0; i <= m; i++) {
        l = t + 1
        for (j = FIRST[DIR[i] + 0]; j; j = NEXT[j]) A[++t] = NAME[j]
        sort(l, t)
    }
    for (i = 1; i <= n; i++) N[i] = ID[A[i]]
    print "TARCHIVE 1", (st == "" ? "cut" : st), n + 0, coded + 0
    if (n) { put(NAME); put(K); put(S); put(M); put(O); put(D); put(R); put(L); put(F) }
    print "END"
}
'
# The sh text: AWK WIN TOOL ARG... , run in the C locale. The tool`s status comes as the last line,
# after a LF of its own; an earlier line like it does not count.
# TAR_OPTIONS: the user`s own options would change what tar says
__TAR_SH='
a=$1 w=$2
shift 2
unset TAR_OPTIONS
{ "$@" </dev/null; printf "\nE %s\n" "$?"; } | awk -v win="$w" "$a"
'

# ---- GNU tar ----------------------------------------------------------------
# A line of tar -tv: `drwxr-xr-x UID/GID SIZE DATE TIME NAME`, behind it
# ` -> TARGET` or ` link to FIRST`. In names a blank is `\ `, so blanks part the
# fields; tar writes a backslash as `\\`, other bytes as `\t` or `\320`. A time
# too far away for a date is one number. ESC (never in what tar writes) takes
# the place of the backslash, for `\\` is hard to tell to every awk alike
__TAR_AWK_TAR='
function text(s,   a, i, m, r) {
    m = split(s, a, "\033")
    r = a[1]
    for (i = 2; i <= m; i++) r = r (a[i] ~ /^[0-7]/ ? C[substr(a[i], 1, 3)] substr(a[i], 4) : C[substr(a[i], 1, 1)] substr(a[i], 2))
    return r
}
function mode(s,   i, r) {
    if (!(s in MODE)) {
        for (i = r = 0; i < 9; i++) {
            c = substr(s, i + 2, 1)
            if (c != "-" && c != "S" && c != "T") r += 2 ^ (8 - i)
            if (c ~ /[sS]/) r += i == 2 ? 2048 : 1024
            if (c ~ /[tT]/) r += 512
        }
        MODE[s] = sprintf("%o", r)
    }
    return MODE[s]
}
BEGIN {
    for (i = 1; i < 256; i++) C[sprintf("%03o", i)] = sprintf("%c", i)
    C["a"] = C["007"] = "\007" 1; C["b"] = C["010"] = "\007" 2; C["t"] = C["011"] = "\007" 3; C["n"] = C["012"] = "\007" 4
    C["v"] = "\013"; C["f"] = "\014"; C["r"] = "\015"; C["B"] = "\\"; C["S"] = " "
}
/^E [0-9]+$/ { st = $2; at = NR; next }
$0 == "" { next }
# (the label of the archive, no entry)
/^V/ { next }
{
    if (index($0, "\\")) { gsub(/\\\\/, "\033B"); gsub(/\\ /, "\033S"); gsub(/\\/, "\033") }
    f = 6; time = ""; k = substr($1, 1, 1); size = link = flag = ""
    if ($4 ~ /^-?[0-9]+-[0-9][0-9]-[0-9][0-9]$/ && $5 ~ /^[0-9][0-9]:[0-9][0-9]:[0-9][0-9]/) {
        if (split($4, a, "-") == 3) time = secs(a[1], a[2], a[3], substr($5, 1, 2), substr($5, 4, 2), substr($5, 7, 2))
    }
    else if ($4 ~ /^-?[0-9]+$/) { f = 5; time = $4 }
    else odd = 1
    if (k == "-" || k == "C") { k = "f"; if ($3 ~ /^[0-9]+$/) size = $3 }
    else if (k == "l") { if ($(f + 1) != "->") odd = 1; link = text($(f + 2)) }
    else if (k == "h") {
        # (tar gives a hard link the size 0: it has that of its first name, when
        # that is a file and here)
        if ($(f + 1) != "link") odd = 1
        link = clean(text($(f + 3))); flag = "h"
        k = "f"
        if (link in ID) { i = ID[link]; if ((i in K) && K[i] == "f") size = S[i]; else k = "o" }
    }
    else if (k == "M") { sub(/--Continued.*/, "", $f); k = "o"; flag = "n" }
    else if (k != "d") k = "o"
    add(text($f), k, size, time, mode($1), link, flag)
}
END { if (at != NR) st = "cut"; else if (odd && st == 0) st = "odd" }
'

# ---- helpers ----------------------------------------------------------------
# $1 = value, $2 = exit status (default 0).
tarchive._ret() {
    RESULT="$1"
    if (( BASH_SUBSHELL > 0 )); then
        printf '%s' "$1"
    fi
    return "${2:-0}"
}

# tarchive._do NAME ARG... — helper NAME for a public member: bytes, words split
# at blanks and never taken for patterns, no nocasematch (put back after it), none
# of the caller's -a -e -u -C, and no DEBUG, RETURN or ERR trap of its (-T, -E)
tarchive._do() {
    if [[ a == A ]]; then
        shopt -u nocasematch
        tarchive._do "$@"
        set -- "$?"
        shopt -s nocasematch
        return "$1"
    fi
    local - IFS=$' \t\n'
    set +aeuCET -f +o posix
    [[ ${LC_ALL[@]@a} == *r* ]] || local LC_ALL=C
    "tarchive.$1" "${@:2}"
}

# _pkg PROGRAM — REPLY = that it is missing, and what to install here
tarchive._pkg() {
    local -a __tar_p
    __tar_p=(${__TAR_PKG[$1]})
    REPLY="$1 is not on PATH; "
    case $OSTYPE in
        freebsd*) REPLY+="FreeBSD: pkg install ${__tar_p[0]}" ;;
        darwin*)  REPLY+="macOS: brew install ${__tar_p[1]}" ;;
        linux-musl*) REPLY+="Alpine: apk add ${__tar_p[2]}" ;;
        cygwin*|msys*) REPLY+="MSYS2: pacman -S ${__tar_p[2]}; Cygwin: the package ${__tar_p[2]} of its setup; Git-bash: $1.exe in a folder of PATH" ;;
        *) REPLY+="Debian/Ubuntu: apt install ${__tar_p[3]}; Fedora: dnf install ${__tar_p[4]}" ;;
    esac
}

# _driver KIND ACTION — rc 0: the caller's __tar_o = the object of the driver
# that does it; rc 1: REPLY = why there is none; rc 2: no such KIND or ACTION
tarchive._driver() {
    local __tar_c __tar_y=''
    [[ -n $1 && -n ${__TAR_DRIVERS[$1]+x} && $2 == @(list|extract|test|create|add|delete|rename) ]] || return 2
    for __tar_c in ${__TAR_DRIVERS[$1]}; do
        __tar_o=__tar_o_$__tar_c
        declare -F -- "$__tar_o.can" >/dev/null || "$__tar_c.new" "$__tar_o" || return 1
        if "$__tar_o.can" "$1" "$2"; then return 0; fi
        # (the first one's reason: it is the driver to have)
        __tar_y=${__tar_y:-$REPLY}
    done
    REPLY=${__tar_y:-"no driver for $1 yet"}
    return 1
}

# _kind FILE — rc 0: the caller's __tar_k = the kind, REPLY = name or content;
# rc 1: REPLY = the reason
tarchive._kind() {
    local f=$1 n x
    __tar_k=''
    if (( __TAR_WIN )); then f=${f//\\//}; fi
    REPLY='no regular file'
    [[ -f $f ]] || return 1
    REPLY='not readable'
    { x=$(command od -An -v -tx1 -N262 < "$f"); } 2>/dev/null || return 1
    x=${x//[[:space:]]/}
    n=${f##*/}
    case ${n,,} in
        *.zip) n=zip ;; *.7z) n=7z ;; *.rar) n=rar ;; *.tar) n=tar ;;
        *.tar.gz|*.tgz) n=tar.gz ;;
        *.tar.bz2|*.tbz2|*.tbz) n=tar.bz2 ;;
        *.tar.xz|*.txz) n=tar.xz ;;
        *.tar.zst|*.tzst) n=tar.zst ;;
        *) n='' ;;
    esac
    case $x in
        504b0304*|504b0506*|504b0708*) __tar_k=zip ;;
        377abcaf271c*) __tar_k=7z ;;
        526172211a07*) __tar_k=rar ;;
        1f8b*) __tar_k=tar.gz ;;
        425a683[1-9]314159265359*|425a683[1-9]177245385090*) __tar_k=tar.bz2 ;;
        fd377a585a00*) __tar_k=tar.xz ;;
        28b52ffd*) __tar_k=tar.zst ;;
        *) # (`ustar` at 257; the tar of old has no mark)
            if [[ ${x:514:10} == 7573746172 || $n == tar ]]; then __tar_k=tar; fi ;;
    esac
    REPLY='not an archive that is known here'
    if [[ $__tar_k == tar.* && $n != tar* ]]; then
        REPLY='one compressed file, no archive' __tar_k=''
    fi
    [[ -n $__tar_k ]] || return 1
    REPLY=content
    if [[ $__tar_k == "$n" ]]; then REPLY=name; fi
}

# _words FILE — the caller's __tar_w = the listing command's words; rc 1: REPLY
# = the reason
tarchive._words() {
    local __tar_k __tar_o __tar_f=$1
    tarchive._kind "$__tar_f" || return 1
    if (( __TAR_WIN )); then __tar_f=${__tar_f//\\//}; fi
    if [[ $__tar_f != /* ]] && ! { (( __TAR_WIN )) && [[ $__tar_f == [A-Za-z]:/* ]]; }; then __tar_f=${PWD%/}/$__tar_f; fi
    tarchive._driver "$__tar_k" list || return 1
    "$__tar_o.listCommand" "$__tar_k" "$__tar_f"
}

# _names P [WRITE] — rc 2: P is no name for the arrays P_name ..., or (with WRITE)
# one of them is there and takes no text as it is
tarchive._names() {
    local __tar_a
    kk._outName "${1:-0}" __tar_ __TAR_ || return 2
    for __tar_a in ${2:+"${__TAR_ARRAYS[@]}"}; do
        tarchive._plain "${1}_$__tar_a" || return 2
    done
}
# _plain NAME — rc 1: no array of text can be put there. (An integer one would
# compute what is written to it: names of the archive)
tarchive._plain() {
    local -n __tar_r=$1
    [[ ${__tar_r@a} != *[Ailru]* ]]
}

# _put ARRAY TEXT — TEXT of a listing's line into ARRAY; __tar_c: some are coded
tarchive._put() {
    local -n __tar_r=$1
    local IFS=$'\b'
    __tar_r=($2)
    if [[ $__tar_c == 0 ]]; then return; fi
    __tar_r=("${__tar_r[@]//$'\a4'/$'\n'}")
    __tar_r=("${__tar_r[@]//$'\a3'/$'\t'}")
    __tar_r=("${__tar_r[@]//$'\a2'/$'\b'}")
    # (last: a BEL of a name's own may stand before a digit)
    __tar_r=("${__tar_r[@]//$'\a1'/$'\a'}")
}

# _read TEXT PREFIX — the parsed listing TEXT into the arrays; REPLY = the number
# of entries, or with rc 1 the reason
tarchive._read() {
    local __tar_i __tar_c IFS=$'\n'
    local -a __tar_l __tar_h
    __tar_l=($1)
    REPLY='the listing is cut off'
    IFS=' '
    __tar_h=(${__tar_l[0]-})
    [[ ${__tar_h[*]} == 'TARCHIVE 1 '* && ${#__tar_h[@]} == 5 && ${__tar_h[3]} != *[!0-9]* && ${__tar_l[-1]} == END ]] || return 1
    if [[ ${#__tar_l[@]} != 11 && ${#__tar_l[@]}${__tar_h[3]} != 20 ]]; then return 1; fi
    case ${__tar_h[2]} in
        0) ;;
        cut) return 1 ;;
        odd) REPLY='the tool listed something that is not understood'; return 1 ;;
        *) REPLY="the tool failed, status ${__tar_h[2]}"; return 1 ;;
    esac
    __tar_c=${__tar_h[4]}
    unset -v '__tar_l[-1]'
    for __tar_i in "${!__TAR_ARRAYS[@]}"; do
        tarchive._put "${2}_${__TAR_ARRAYS[__tar_i]}" "${__tar_l[__tar_i + 1]-}"
    done
    REPLY=${__tar_h[3]}
}

# the members' work, under tarchive._do; REPLY = the answer or the reason
tarchive._listJob() {
    local -a __tar_w
    kk._outName "$2" __tar_ __TAR_ && tarchive._plain "$2" || return 2
    tarchive._words "$1" || return 1
    local -n __tar_r=$2
    __tar_r=("${__tar_w[@]}")
    REPLY=${#__tar_w[@]}
}
tarchive._listRead() {
    local __tar_x
    tarchive._names "$2" write || return 2
    REPLY='the listing is not there or not readable'
    [[ -f $1 && -r $1 ]] || return 1
    { __tar_x=$(< "$1"); } 2>/dev/null
    tarchive._read "$__tar_x" "$2"
}
tarchive._list() {
    local __tar_x
    local -a __tar_w
    tarchive._names "$2" write || return 2
    tarchive._words "$1" || return 1
    { __tar_x=$(command "${__tar_w[@]}" </dev/null); } 2>/dev/null
    tarchive._read "$__tar_x" "$2"
}

# _at DIR NAME — REPLY = the first index of the caller's __tar_n whose entry does
# not come before NAME in the folder DIR. (`[`: bytes in every locale)
tarchive._at() {
    local __tar_a=0 __tar_b=${#__tar_n[@]} __tar_x __tar_p
    while (( __tar_a < __tar_b )); do
        REPLY=$(( (__tar_a + __tar_b) / 2 ))
        __tar_x=${__tar_n[REPLY]}
        tarchive._up "$__tar_x"
        if [ "$__tar_p" \< "$1" ] || { [ "$__tar_p" = "$1" ] && [ "$__tar_x" \< "$2" ]; }; then __tar_a=$(( REPLY + 1 ))
        else __tar_b=$REPLY; fi
    done
    REPLY=$__tar_a
}
# _up NAME — the caller's __tar_p = the folder NAME is in
tarchive._up() {
    __tar_p=''
    case $1 in
        /) ;;
        */*) __tar_p=${1%/*}; __tar_p=${__tar_p:-/} ;;
    esac
}
# _folder PREFIX DIR OUT
tarchive._folder() {
    local __tar_p __tar_s __tar_e __tar_v
    tarchive._names "$1" && tarchive._names "$3" write && [[ $1 != "$3" ]] || return 2
    local -n __tar_n=${1}_name __tar_t=${1}_kind
    [[ ${__tar_n@a} == *a* ]] || return 2
    if [[ -n $2 ]]; then
        tarchive._up "$2"
        tarchive._at "$__tar_p" "$2"
        [ "${__tar_n[REPLY]-}" = "$2" ] && [[ ${__tar_t[REPLY]} == d ]] || { REPLY='no folder of this archive'; return 1; }
    fi
    # (its entries stand together: from the first one to that of the next folder)
    tarchive._at "$2" ''; __tar_s=$REPLY
    tarchive._at "$2"$'\001' ''; __tar_e=$REPLY
    for __tar_v in "${__TAR_ARRAYS[@]}"; do
        local -n __tar_r=${1}_$__tar_v __tar_q=${3}_$__tar_v
        __tar_q=("${__tar_r[@]:__tar_s:__tar_e - __tar_s}")
    done
    local -n __tar_q=${3}_name
    if [[ -n $2 ]]; then __tar_q=("${__tar_q[@]#"${2%/}/"}"); fi
    REPLY=$(( __tar_e - __tar_s ))
}

# ---- the drivers ------------------------------------------------------------
TTarDriver.can() {
    local RESULT
    if [[ $2 == rename ]]; then REPLY='tar cannot rename an entry of an archive'; return 1; fi
    if ! ktool.gnu tar; then ktool.lastError; REPLY=$RESULT; return 1; fi
    if [[ $1 != tar ]] && ! type -P "${__TAR_PROG[$1]}" >/dev/null; then tarchive._pkg "${__TAR_PROG[$1]}"; return 1; fi
    return 0
}
TTarDriver.listCommand() {
    local RESULT
    ktool.gnu tar || return 1
    # (-P: else tar talks about each unsafe name; the listing is the same)
    __tar_w=(env LC_ALL=C TZ=UTC0 sh -c "$__TAR_SH" sh "$__TAR_AWK_TAR$__TAR_AWK" "$__TAR_WIN"
        "$RESULT" --force-local --full-time --numeric-owner --quoting-style=escape "--quote-chars= " -P -tvf "$2")
}

# ---- the members ------------------------------------------------------------
# _answer NAME ARG... — helper NAME: its rc, RESULT = its REPLY
tarchive._answer() {
    local REPLY=''
    tarchive._do "$@" || { set -- "$?"; if [[ $1 == 2 ]]; then REPLY=''; fi; tarchive._ret "$REPLY" "$1"; return; }
    tarchive._ret "$REPLY"
}

# FILE -> its kind; REPLY = name or content, or with rc 1 the reason
tarchive.kindOf() {
    local __tar_k=''
    REPLY=''
    if (( $# != 1 )) || [[ -z $1 ]]; then tarchive._ret "" 2; return; fi
    if tarchive._do _kind "$1"; then tarchive._ret "$__tar_k"; return; fi
    tarchive._ret "" 1
}

# KIND ACTION: rc 0; rc 1 the reason; rc 2 no such KIND or ACTION
tarchive.can() {
    local __tar_o
    if (( $# != 2 )); then tarchive._ret "" 2; return; fi
    tarchive._answer _can "$@"
}
tarchive._can() { tarchive._driver "$@" && REPLY=''; }

# FILE WORDS: WORDS = one command's words
tarchive.listJob() {
    if (( $# != 2 )) || [[ -z $1 ]]; then tarchive._ret "" 2; return; fi
    tarchive._answer _listJob "$@"
}

# OUT PREFIX: what that command wrote -> the arrays
tarchive.listRead() {
    if (( $# != 2 )) || [[ -z $1 ]]; then tarchive._ret "" 2; return; fi
    tarchive._answer _listRead "$@"
}

# FILE PREFIX -> the arrays
tarchive.list() {
    if (( $# != 2 )) || [[ -z $1 ]]; then tarchive._ret "" 2; return; fi
    tarchive._answer _list "$@"
}

# PREFIX DIR OUT: what is in the folder DIR ('' the top)
tarchive.folder() {
    if (( $# != 3 )); then tarchive._ret "" 2; return; fi
    tarchive._answer _folder "$@"
}

# Finalize: extract the bodies above into the classes and generate the static
# dispatchers.
build TArchiveDriver
build TTarDriver
build tarchive
