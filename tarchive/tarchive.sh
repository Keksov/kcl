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

# (ktool: GNU tar. 7-Zip and unzip are found here: KCL_7Z, KCL_UNZIP name one)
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
class TSevenZipDriver : TArchiveDriver
    public
        override proc can
        override proc listCommand
end
# (unzip unpacks; the listing is read out of the zip itself)
class TUnzipDriver : TArchiveDriver
    public
        override proc can
        override proc listCommand
end

# the drivers of a kind: the first that can do an action does it
declare -gA __TAR_DRIVERS=(
    [zip]='TSevenZipDriver TUnzipDriver' [7z]=TSevenZipDriver [rar]=TSevenZipDriver
    [tar]=TTarDriver [tar.gz]=TTarDriver [tar.bz2]=TTarDriver [tar.xz]=TTarDriver [tar.zst]=TTarDriver
)
# the program behind a compression; the packages: FreeBSD macOS Alpine Debian Fedora,
# and of MSYS2 and Cygwin when it is not as Alpine's
declare -gA __TAR_PROG=( [tar.gz]=gzip [tar.bz2]=bzip2 [tar.xz]=xz [tar.zst]=zstd )
declare -gA __TAR_PKG=(
    [gzip]='gzip gzip gzip gzip gzip' [bzip2]='bzip2 bzip2 bzip2 bzip2 bzip2'
    [xz]='xz xz xz xz-utils xz' [zstd]='zstd zstd zstd zstd zstd'
    [unzip]='unzip unzip unzip unzip unzip' [7-Zip]='7-zip sevenzip 7zip 7zip 7zip p7zip'
)
# what was found out about 7-Zip (tarchive._7z), and the zones (tarchive._zone)
declare -gA __TAR_7Z=() __TAR_ZONE=()
# 1 on the Windows runtimes
declare -g __TAR_WIN=0
if [[ $OSTYPE == cygwin* || $OSTYPE == msys* ]]; then __TAR_WIN=1; fi
# 1 where the file system takes `A` and `a` for one name
declare -g __TAR_FOLD=$__TAR_WIN
if [[ $OSTYPE == darwin* ]]; then __TAR_FOLD=1; fi
# what is listed at most: bytes of one name, bytes of all names, entries. A small archive can hold
# names that take more memory than there is: each folder of a name is a name of its own
declare -ga __TAR_MAX=( 4096 67108864 1000000 )
declare -ga __TAR_ARRAYS=( name kind size mtime mode ld raw link flag )

# ---- the parsed listing -----------------------------------------------------
# What a driver's command writes and tarchive._read takes in:
#     TARCHIVE 1 STATUS COUNT CODED
#     a line per array of __TAR_ARRAYS, in that order (none with COUNT 0)
#     END
# STATUS: the tool's, or a word of __TAR_SAYS. Each element ends in a BS (8). In names BEL, BS,
# TAB and LF (7 to 10) are BEL and 1 to 4, so neither end is in one, and names
# still compare in byte order; CODED = 1 when there is such a name.
#
declare -gA __TAR_SAYS=(
    [cut]='the listing is cut off'
    [odd]='the tool listed something that is not understood'
    [locked]='the names in it are encrypted'
    [bad]='the directory at its end is cut off or damaged'
    [volumes]='it is one part of an archive in several'
    [two]='it is several zips one behind the other'
    [big]='its names are too long or too many to be listed'
    [zip64]='its zip64 directory has a form that is not known here'
)
# The awk text all drivers share. Any awk, in the C locale. A driver's own rules
# call add() per entry and set st; `win`: 1 on the Windows runtimes; `zone`: the
# words of tarchive._zone, where times are local ones; `apart`: two raw names shown
# as one are two entries; MAX and `fold`: __TAR_MAX and __TAR_FOLD, see tarchive._awk.
__TAR_AWK='
# Every name is a number, folders without an entry too: ID, NAME; P the folder it is in
# (a smaller number; 0 the top), U it is unsafe, B it is, or was, no folder
BEGIN { ID[""] = 0; NAME[0] = ""; K[0] = "d"; ZN = split(zone, Z, " ") }
# too much: the listing ends here, with that status and without entries. (Not left to END: this
# may be called from there)
function big() { print "TARCHIVE 1 big 0 0"; print "END"; done = 1; exit }
# K more bytes of names
function room(k) { total += k; if (total > MAX[2] + 0) big() }
# the name of the part B in the folder D
function join(d, b) { return d (d == "" || d == "/" ? "" : "/") b }
# -> the number of the part B in the folder with the number D
function child(d, b,   x) {
    x = join(NAME[d], b)
    if (!(x in ID)) {
        room(length(x))
        if (n >= MAX[3] + 0) big()
        ID[x] = ++n; NAME[n] = x; P[n] = d; NEXT[n] = FIRST[d]; FIRST[d] = n
        if ((d in U) || b == ".." || b == "/" || win && (index(b, "\\") || !d && b ~ /^[A-Za-z]:/)) U[n] = 1
    }
    return ID[x]
}
# an entry; RAW: its name as the archive has it
function add(name, raw, kind, size, time, bits, link, flag,   a, i, m, d) {
    if (length(name) > MAX[1] + 0 || length(link) > MAX[1] + 0) big()
    room(length(raw) + length(link))
    d = substr(name, 1, 1) == "/" ? child(0, "/") : 0
    m = split(name, a, "/")
    for (i = 1; i <= m; i++) if (a[i] != "" && a[i] != ".") d = child(d, a[i])
    if (!d) return
    if (kind != "d") B[d] = 1
    # (which of the two would the tool take)
    if (apart && (d in K) && flag !~ /n/ && (R[d] != raw || F[d] ~ /n/)) flag = flag "n"
    # (a folder without an entry shares the doubt when its name is more than letters)
    if (flag ~ /n/) for (i = P[d]; i; i = P[i]) if (NAME[i] ~ "[^-A-Za-z0-9 ./]") Q[i] = 1
    K[d] = kind; S[d] = size; M[d] = time; O[d] = bits; L[d] = link; F[d] = flag; R[d] = raw
}
# RAW as a name
function clean(raw,   a, i, m, x) {
    if (length(raw) > MAX[1] + 0) big()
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
# the mode `drwxr-xr-x`, octal
function mode(s,   i, r, c) {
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
# seconds since 1970 of a day and a time, both UTC
function secs(y, m, d, H, MI, SE) {
    if (y < 1) return ""
    if (m < 3) { y--; m += 12 }
    d += 365 * y + int(y / 4) - int(y / 100) + int(y / 400) + int((153 * (m - 3) + 2) / 5) - 719469
    return sprintf("%.0f", ((d * 24 + H) * 60 + MI) * 60 + SE)
}
# the same of a local time; empty when there is no such day or hour
function here(y, m, d, H, MI, SE,   t, lo, hi, i) {
    if (m < 1 || m > 12 || d < 1 || H > 23 || MI > 59 || SE > 59) return ""
    if (d > (m == 2 ? 28 + (y % 4 == 0 && (y % 100 || y % 400 == 0)) : 30 + (m + int(m / 8)) % 2)) return ""
    t = secs(y, m, d, H, MI, SE)
    # Z: the first offset, then pairs: from which local time on, the next offset
    lo = 0; hi = int((ZN - 1) / 2) + 1
    while (hi - lo > 1) { i = int((lo + hi) / 2); if (Z[2 * i] + 0 <= t + 0) lo = i; else hi = i }
    return sprintf("%.0f", t - Z[2 * lo + 1])
}
# is S UTF-8
function utf8(s) {
    if (s !~ /[\200-\377]/) return 1
    gsub(/[\302-\337][\200-\277]|\340[\240-\277][\200-\277]|[\341-\354\356\357][\200-\277][\200-\277]|\355[\200-\237][\200-\277]/, "", s)
    gsub(/\360[\220-\277][\200-\277][\200-\277]|[\361-\363][\200-\277][\200-\277][\200-\277]|\364[\200-\217][\200-\277][\200-\277]/, "", s)
    return s !~ /[\200-\377]/
}
function put(a,   i) {
    for (i = 1; i <= n; i++) printf "%s\010", a[N[i]]
    print ""
}
END {
    if (done) exit
    m = 0
    if (fold) for (i in B) LOW[tolower(NAME[i])] = 1
    for (i = 1; i <= n; i++) {
        if (!(i in K)) { K[i] = "d"; F[i] = (i in Q ? "n" : "") "v" }
        if ((P[i] in B) || (tolower(NAME[P[i]]) in LOW)) B[i] = U[i] = 1
        if (i in U) F[i] = "u" F[i]
        if (index(NAME[i] R[i] L[i], "\007")) coded = 1
        if (i in FIRST) A[++m] = NAME[i]
    }
    for (i = 1; i <= n; i++) if (K[i] == "l" && L[i] != "" && !(i in U)) D[i] = leads(L[i], P[i])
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
# The sh text of tar: AWK WIN TOOL ARG... , run in the C locale. The tool`s status comes as the last line,
# after a LF of its own; an earlier line like it does not count.
# TAR_OPTIONS: the user`s own options would change what tar says
__TAR_SH='
a=$1 w=$2
shift 2
unset TAR_OPTIONS
{ "$@" </dev/null; printf "\nE %s\n" "$?" 2>/dev/null; } | awk -v win="$w" "$a"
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
    # (a byte is at most 4 here, and there are two names)
    if (length($0) > 10 * MAX[1]) big()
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
    name = text($f)
    add(name, name, k, size, time, mode($1), link, flag)
}
END { if (at != NR) st = "cut"; else if (odd && st == 0) st = "odd" }
'

# ---- 7-Zip ------------------------------------------------------------------
# The sh text: AWK WIN ZONE HOW BIAS FILE TOOL ARG... HOW: `native`, 7-Zip for Windows itself (CR LF,
# a backslash between folders), `p7zip`, or nothing; BIAS: what it adds to a time that is not a local one.
# The first call, its lines with a blank in front, is for what the second cannot tell: which names
# have a line feed (7-Zip shows it as `_`); of p7zip, which writes it as it is, how many entries there are.
# A `*` or `?` in the name of FILE would be a pattern: -spd, which the first call cannot have for its own
__TAR_SH_7Z='
a=$1 w=$2 z=$3 how=$4 bias=$5 f=$6
shift 6
lf="
"
case $f in *[*?]*) spd=-spd ;; *) spd= ;; esac
{
    {
        if [ "$how" = p7zip ]; then "$@" $spd -- "$f"; else "$@" -slt -ba "-ir!*$lf*" -- "$f"; fi
        printf "\nR %s\n" "$?"
    } 2>&1 | sed "s/^/ /"
    echo L
    "$@" -slt -ba $spd -- "$f"
    printf "\nE %s\n" "$?" 2>/dev/null
} </dev/null | awk -v win="$w" -v zone="$z" -v how="$how" -v bias="$bias" "$a"
'
# With -slt an entry is lines `Key = value` from `Path` on, the same keys in each. Path and Comment
# are foreign text, with p7zip of any lines. What such a line can forge: an entry (then there are more
# than p7zip counted), or a key (then it is there twice, or before its place)
__TAR_AWK_7Z='
# control characters as the listing format has them
function code(s) {
    if (s ~ /[\007-\011]/) { gsub(/\007/, "\007" 1, s); gsub(/\010/, "\007" 2, s); gsub(/\011/, "\007" 3, s) }
    return s
}
# a name of the archive as it was meant: a backslash between folders, from Windows and by the native
# 7-Zip; the native one shows what Windows cannot have in a name as U+F000 + its code
function plain(s,   a, i, m, r) {
    if (how == "native" || V["Host OS"] != "" && V["Host OS"] !~ /Unix|OS.X/) gsub(/\\/, "/", s)
    if (how != "native") return s
    m = split(s, a, "\357")
    r = a[1]
    for (i = 2; i <= m; i++) r = r ((substr(a[i], 1, 2) in F0) ? F0[substr(a[i], 1, 2)] substr(a[i], 3) : "\357" a[i])
    return r
}
function entry(   a, m, t, kind, size, time, link, flag, i) {
    if (!inside) return
    if (naming) odd = 1
    m = split(V["Attributes"], a, " ")
    t = a[m] ~ /^.[-r][-w][-xsS][-r][-w][-xsS][-r][-w][-xtT]$/ ? a[m] : ""
    m = t == a[1] ? "" : a[1]
    if (t ~ /^l/ || m ~ /^[A-Za-z_]*L/) kind = "l"
    else if (V["Folder"] == "+" || t ~ /^d/ || m ~ /^[A-Za-z_]*D/) kind = "d"
    else kind = t == "" || t ~ /^[-0]/ ? "f" : "o"
    size = kind == "f" ? V["Size"] : ""
    # In a zip and in the old rar most times are local ones, as they are shown. Others, and all of
    # a 7z (no Folder) and of a new rar (Symbolic Link), are shown with BIAS
    if (split(V["Modified"], a, /[-: .]/) >= 6) {
        if (V["Folder"] != "" && !("Symbolic Link" in V) && V["Characteristics"] !~ /NTFS|UX|UT( |$|:[A-Z]*M)/) time = here(a[1], a[2], a[3], a[4], a[5], a[6])
        else time = sprintf("%.0f", secs(a[1], a[2], a[3], a[4], a[5], a[6]) - bias)
    }
    link = plain(code(V["Symbolic Link"]))
    if (V["Encrypted"] == "+") flag = "e"
    # (7-Zip shows a byte that is no UTF-8 as U+EF80 and on, half a pair on macOS as U+FFFD)
    if (lf || (raw in LF) || !utf8(raw) || raw ~ /\356[\276\277]|\357\277\275/) flag = flag "n"
    if (V["Hard Link"] != "") {
        link = clean(plain(code(V["Hard Link"]))); flag = flag "h"
        if (link in ID) { i = ID[link]; if ((i in K) && K[i] == "f") size = S[i] }
    }
    add(plain(raw), raw, kind, size, time, t == "" || t == "0---------" ? "" : mode(t), link, flag)
}
BEGIN {
    m = split("Folder Size Modified Attributes Encrypted Comment", a, " ")
    for (i = 1; i <= m; i++) KEY[a[i]] = 1
    apart = 1
    KEY["Symbolic Link"] = KEY["Hard Link"] = KEY["Host OS"] = 1
    # (not U+F000 and the slash: neither can be in a name)
    for (i = 1; i < 128; i++) if (i != 47) F0[i < 64 ? "\200" sprintf("%c", 128 + i) : "\201" sprintf("%c", 64 + i)] = i == 10 ? "\007" 4 : code(sprintf("%c", i))
}
how == "native" { sub(/\015$/, "") }
!main && /^L/ { main = 1; next }
!main {
    if (sub(/^ Path = /, "") && how != "p7zip") { room(length($0)); LF[code($0)] = 1 }
    else if (NF) {
        last = $0
        # (the sum is behind the last line of dashes, where no name can be, and warnings behind it)
        if (/^ -------/) count = ""
        else if (/^ [-: 0-9]* [0-9]+ files(, [0-9]+ folders)?$/) count = $0
        if (/encrypted archive/) locked = 1
    }
    next
}
/^E [0-9]+$/ { st = $2; at = NR }
/^Path = / {
    entry()
    if (length($0) > 10 * MAX[1]) big()
    raw = code(substr($0, 8)); inside = naming = 1; seen++; lf = remark = 0
    split("", V)
    next
}
{
    i = index($0, " = ")
    key = i ? substr($0, 1, i - 1) : ""
    if (naming) {
        if (key == "Folder" || key == "Size") naming = 0
        else { if (key in KEY) odd = 1; raw = raw "\007" 4 code($0); lf = 1; if (length(raw) > 10 * MAX[1]) big(); next }
    }
    if (remark) { if (key == "Characteristics" || key == "Host OS") V[key] = substr($0, i + 3) }
    else if (key in KEY) {
        if (key in V) odd = 1
        V[key] = substr($0, i + 3)
        remark = key == "Comment"
    }
}
END {
    if (done) exit
    entry()
    if (at != NR) st = "cut"
    else if (st == 2 && locked) st = "locked"
    else if (st == 0) {
        if (how == "p7zip") { m = split(count, a, " "); i = a[m] == "folders" ? a[m - 1] + a[m - 3] : a[m - 1]; if (seen && i != seen) odd = 1 }
        if (odd || last != " R 0") st = "odd"
    }
}
'

# ---- the directory of a zip -------------------------------------------------
# A zip ends in its directory, an entry of 46 bytes and three texts for each file, and a record of 22
# bytes behind it that says how long the directory is, with a comment of up to 64 KiB. Anything may
# stand in front of a zip. All of it is foreign: each length is held against what is there.
# The sh text: END AWK WIN ZONE FILE. Without AWK only the question: is there such a directory?
# (tail: what the directory`s start is counted from is the end)
__TAR_SH_ZIP='
e=$1 a=$2 w=$3 z=$4 f=$5
s=$(wc -c < "$f")
set -- $(tail -c 65633 < "$f" 2>/dev/null | od -An -v -tu1 | awk -v all="$s" "$e")
if [ "$1" = 0 ] && [ "$3" -gt 0 ]; then
    case $(tail -c "$2" < "$f" 2>/dev/null | od -An -tx1 -N4 | tr -d " \n") in 504b0102) ;; *) set -- bad ;; esac
fi
# (7-Zip would list the first of several zips)
if [ "$1" = 0 ] && [ "$5" != 0 ]; then
    case $(od -An -tx1 -N4 < "$f" | tr -d " \n") in 504b0304) set -- two ;; esac
fi
if [ -z "$a" ]; then [ "$1" = 0 ]; exit; fi
{
    if [ "$1" = 0 ] && [ "$3" -gt 0 ]; then tail -c "$2" < "$f" | od -An -v -tu1 -N "$3"; fi
    echo "E $1"
} 2>/dev/null | awk -v win="$w" -v zone="$z" -v count="$4" "$a"
'
# the number of K bytes at P, the lowest first
__TAR_AWK_NUM='
function num(p, k,   v) {
    for (v = 0; k-- > 0; ) v = v * 256 + Y[p + k]
    return v
}
'
# The last record that fits. Out: 0, how many bytes from the directory`s start to the file`s end, how
# long it is, the number of entries, how far its start is from where the record says; or a word of
# __TAR_SAYS. `all`: the size of the file
__TAR_AWK_END='
function sign(p, c, d) { return p > 0 && Y[p] == 80 && Y[p + 1] == 75 && Y[p + 2] == c && Y[p + 3] == d }
{ for (i = 1; i <= NF; i++) Y[++n] = $i }
END {
    for (e = n - 21; e > 0; e--) if (sign(e, 5, 6) && e + 21 + num(e + 20, 2) <= n) break
    if (e < 1) { print "bad"; exit }
    count = num(e + 10, 2); size = num(e + 12, 4); start = num(e + 16, 4); s = 0
    part = num(e + 4, 2) % 65535 + num(e + 6, 2) % 65535 || num(e + 8, 2) != count
    # Zip64: a second record of 56 bytes, and 20 bytes that say where it is, in front of the first one
    if (sign(e - 20, 6, 7)) {
        e -= 76
        if (!sign(e, 6, 6) || num(e + 4, 8) != 44) s = "zip64"
        if (num(e + 16, 4) || num(e + 20, 4) || num(e + 24, 8) != num(e + 32, 8)) part = 1
        if (count != 65535 && count != num(e + 32, 8) || size != 4294967295 && size != num(e + 40, 8)) s = "bad"
        count = num(e + 32, 8); size = num(e + 40, 8); start = num(e + 48, 8)
    }
    from = n - e + 1 + size
    if (s == 0 && part) s = "volumes"
    if (s == 0 && (from > all + 0 || size < 46 * count)) s = "bad"
    if (s != 0) print s
    else printf "0 %.0f %.0f %.0f %.0f\n", from, size, count, all - from - start
}
'
# The directory, byte by byte, an entry at a time in Y. For the names that unzip can be asked for see
# the flag n in entry()
__TAR_AWK_ZIP='
function exor(a, b) { return X[int(a / 16), int(b / 16)] * 16 + X[a % 16, b % 16] }
# the CRC-32 of the N bytes at P
function crc(p, n,   i, j, k, c0, c1, c2, c3) {
    if (!(255 in T0)) {
        for (i = 0; i < 16; i++) for (j = 0; j < 16; j++)
            for (k = 1; k < 16; k *= 2) X[i, j] += (int(i / k) + int(j / k)) % 2 * k
        for (i = 0; i < 256; i++) {
            c0 = i; c1 = c2 = c3 = 0
            for (k = 0; k < 8; k++) {
                j = c0 % 2
                c0 = int(c0 / 2) + c1 % 2 * 128; c1 = int(c1 / 2) + c2 % 2 * 128; c2 = int(c2 / 2) + c3 % 2 * 128; c3 = int(c3 / 2)
                if (j) { c0 = exor(c0, 32); c1 = exor(c1, 131); c2 = exor(c2, 184); c3 = exor(c3, 237) }
            }
            T0[i] = c0; T1[i] = c1; T2[i] = c2; T3[i] = c3
        }
    }
    c0 = c1 = c2 = c3 = 255
    for (; n > 0; n--) { i = exor(c0, Y[p++]); c0 = exor(c1, T0[i]); c1 = exor(c2, T1[i]); c2 = exor(c3, T2[i]); c3 = T3[i] }
    return 4294967295 - (((c3 * 256 + c2) * 256 + c1) * 256 + c0)
}
function text(p, n,   s) {
    for (s = ""; n > 0; n--) { if (!Y[p]) nul = 1; s = s C[Y[p++]] }
    return s
}
# the times of NTFS at P: its tag 1 holds 100 ns since 1601. (None after the year 9999)
function ntfs(p, e,   k) {
    for (; p + 4 <= e; p += 4 + k) {
        k = num(p + 2, 2)
        if (num(p, 2) == 1 && k >= 8 && p + 4 + k <= e && num(p + 8, 4) < 617000000)
            return int(num(p + 4, 8) / 10000000) - 11644473600
    }
    return ""
}
function entry(   raw, name, flag, kind, size, time, ut, ux, unix, p, e, k, id, q, t, m) {
    p = 47 + num(29, 2); e = p + num(31, 2); nul = 0
    raw = name = text(47, p - 47)
    size = num(25, 4); unix = Y[6] == 3 || Y[6] == 19; time = ut = ux = ""
    if (Y[9] % 2) flag = "e"
    # the extra fields: a number, a length, that many bytes
    for (; p + 4 <= e; p = q + k) {
        id = num(p, 2); k = num(p + 2, 2); q = p + 4
        if (q + k > e) break
        if (id == 1 && k >= 8 && size == 4294967295) size = num(q, 8)
        else if (id == 10 && k > 4) time = ntfs(q + 4, q + k)
        else if (id == 21589 && k > 4 && Y[q] % 2) ut = num(q + 1, 4)
        else if (id == 22613 && k > 7) ux = num(q + 4, 4)
        # (the true name, in UTF-8, as long as it belongs to the other one)
        else if (id == 28789 && k > 5 && Y[q] == 1 && num(q + 1, 4) == crc(47, num(29, 2))) name = text(q + 5, k - 5)
    }
    t = num(13, 2); m = num(15, 2)
    if (time == "") time = ut
    if (time == "") time = ux
    if (time == "") time = here(1980 + int(m / 512), int(m / 32) % 16, m % 32, int(t / 2048), int(t / 32) % 64, t % 32 * 2)
    else time = sprintf("%.0f", time)
    # unzip takes only plain names: no control character, no backslash, on Windows nothing that it cannot
    # have, and beyond ASCII only UTF-8 from a Unix; anything else it may write under another name
    if (name != raw || raw ~ /[\001-\037\177]/ || index(raw, "\\") || index(raw, "\007") || nul) flag = flag "n"
    else if (win && raw ~ /["*?<>|:]/ || raw ~ /[\200-\377]/ && (Y[6] != 3 || !utf8(raw))) flag = flag "n"
    if (!unix) gsub(/\\/, "/", name)
    k = int(num(41, 2) / 4096); m = num(41, 2) % 4096
    # (a link is one from every system: unzip makes it)
    if (k == 10) kind = "l"
    else if (name ~ /\/$/ || (unix ? k == 4 : int(Y[39] / 16) % 2)) kind = "d"
    else if (!unix || k == 0 || k == 8) kind = "f"
    else kind = "o"
    add(name, raw, kind, kind == "f" ? sprintf("%.0f", size) : "", time, unix && k + m ? sprintf("%o", m) : "", "", flag)
}
BEGIN {
    for (i = 1; i < 256; i++) C[i] = sprintf("%c", i)
    # (a name with a NUL is shown with a `?`, and nobody can be asked for it)
    C[0] = "?"; C[7] = "\007" 1; C[8] = "\007" 2; C[9] = "\007" 3; C[10] = "\007" 4
    want = 46; apart = 1
}
$1 == "E" { st = $2; if (st == 0 && (have || seen % 65536 != count % 65536)) st = "bad"; next }
{
    for (i = 1; i <= NF; i++) {
        Y[++have] = $i
        if (have < want) continue
        if (want == 46) {
            if (num(1, 4) != 33639248) { st = "bad"; exit }
            want += num(29, 2) + num(31, 2) + num(33, 2)
            if (have < want) continue
        }
        entry(); seen++; have = 0; want = 46
    }
}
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
        cygwin*|msys*)
            __tar_p=("${__tar_p[5]:-${__tar_p[2]}}")
            REPLY+="MSYS2: pacman -S $__tar_p; Cygwin: the package $__tar_p of its setup; Git-bash: "
            if [[ $1 == 7-Zip ]]; then REPLY+='the setup of 7-zip.org'; else REPLY+="$1.exe in a folder of PATH"; fi ;;
        *) REPLY+="Debian/Ubuntu: apt install ${__tar_p[3]}; Fedora: dnf install ${__tar_p[4]}" ;;
    esac
}

# _tools VAR PROGRAM... — the caller's __tar_l = the programs to try: the one VAR
# names, else those in PATH, its relative folders left out
tarchive._tools() {
    local IFS=$'\n' __tar_x
    __tar_l=()
    if [[ -n ${!1-} ]]; then
        __tar_x=$(type -P -- "${!1}")
        if [[ -n $__tar_x && $__tar_x != /* && $__tar_x != ?:/* ]]; then __tar_x=${PWD%/}/$__tar_x; fi
        __tar_l=($__tar_x)
        return 0
    fi
    for __tar_x in $(type -aP -- "${@:2}"); do
        if [[ $__tar_x == /* ]]; then __tar_l+=("$__tar_x"); fi
    done
}

# _7z — rc 0: __TAR_7Z tells of the 7-Zip here: [path]; [how] and [old], see
# __TAR_SH_7Z and TSevenZipDriver.listCommand; [banner]. rc 1: REPLY = the reason
tarchive._7z() {
    local __tar_x __tar_y
    local -a __tar_l
    # (none found: looked for again each time)
    if [[ ${__TAR_7Z[key]-} != "${KCL_7Z-}|$PATH" || -z ${__TAR_7Z[path]} ]]; then
        __TAR_7Z=( [key]="${KCL_7Z-}|$PATH" [path]='' )
        tarchive._tools KCL_7Z 7zz 7z 7za
        if (( __TAR_WIN )) && [[ -z ${KCL_7Z-} && -n ${PROGRAMFILES-} ]]; then __tar_l+=("${PROGRAMFILES//\\//}/7-Zip/7z.exe"); fi
        for __tar_x in "${__tar_l[@]}"; do
            [[ -f $__tar_x ]] || continue
            { __tar_y=$(command "$__tar_x" i </dev/null); } 2>/dev/null
            # (one that knows no zip is 7zr)
            if [[ $__tar_y != *([[:space:]])7-Zip* || $__tar_y != *[[:blank:]]zip[[:blank:]]* ]]; then continue; fi
            __TAR_7Z[path]=$__tar_x
            __TAR_7Z[banner]=$__tar_y
            __TAR_7Z[how]='' __TAR_7Z[old]=''
            case $__tar_y in
                *'p7zip Version 9.'*|*'p7zip Version 1'[0-5].*) __TAR_7Z[how]=p7zip __TAR_7Z[old]=1 ;;
                *'p7zip Version '*) __TAR_7Z[how]=p7zip ;;
                *$'\r'*) __TAR_7Z[how]=native ;;
            esac
            break
        done
    fi
    if [[ -n ${__TAR_7Z[path]} ]]; then return 0; fi
    tarchive._pkg 7-Zip
    if [[ -n ${KCL_7Z-} ]]; then REPLY="KCL_7Z names no 7-Zip: ${KCL_7Z//[[:cntrl:]]/?}"; fi
    return 1
}

# _awk TEXT — REPLY = the program of a driver: TEXT and what all share
tarchive._awk() {
    REPLY="BEGIN { fold = $__TAR_FOLD; split(\"${__TAR_MAX[*]}\", MAX, \" \") }"$'\n'"$1$__TAR_AWK"
}

# _offset TIME [FIELDS] — REPLY = what the zone adds to UTC then, in seconds. FIELDS: the local
# time, as year, day of the year, hour, minute. (Not %z: that of macOS is wrong for some years)
tarchive._offset() {
    printf -v REPLY '%(%Y %j %H %M)T' "$1"
    # shellcheck disable=SC2086 # words
    set -- "$1" ${2:-$REPLY}
    # (477 leap days before 1970)
    REPLY=$(( (($2 - 1970) * 365 + ($2 - 1) / 4 - ($2 - 1) / 100 + ($2 - 1) / 400 - 477 + 10#$3 - 1) * 86400
        + 10#$4 * 3600 + 10#$5 * 60 - $1 / 60 * 60 ))
}
# _zone — REPLY = the words that make UTC of a local time, for the function here()
# of __TAR_AWK: the offset of 1980, then for each change until 2040 the local time
# of it and the new offset. Asked month by month, once per zone
tarchive._zone() {
    local __tar_t __tar_a __tar_b __tar_o __tar_n __tar_z __tar_k="${TZ-unset} ${TZ@a}"
    if [[ -z ${__TAR_ZONE[$__tar_k]-} ]]; then
        tarchive._offset 315532800
        __tar_o=$REPLY __tar_z=$REPLY
        for (( __tar_t = 315532800; __tar_t < 2208988800; __tar_t += 2592000 )); do
            tarchive._offset $(( __tar_t + 2592000 ))
            if (( REPLY == __tar_o )); then continue; fi
            # (in quarters of an hour)
            __tar_n=$REPLY __tar_a=$(( __tar_t / 900 )) __tar_b=$(( __tar_t / 900 + 2880 ))
            while (( __tar_b - __tar_a > 1 )); do
                tarchive._offset $(( (__tar_a + __tar_b) / 2 * 900 ))
                if (( REPLY == __tar_o )); then __tar_a=$(( (__tar_a + __tar_b) / 2 )); else __tar_b=$(( (__tar_a + __tar_b) / 2 )); fi
            done
            __tar_z+=" $(( __tar_b * 900 + __tar_o )) $__tar_n"
            __tar_o=$__tar_n
        done
        __TAR_ZONE[$__tar_k]=$__tar_z
    fi
    REPLY=${__TAR_ZONE[$__tar_k]}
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
            if [[ ${x:514:10} == 7573746172 || $n == tar ]]; then __tar_k=tar
            # (a program or a script may have a zip behind it)
            elif [[ $x == @(4d5a|7f454c46|2321)* ]] && command sh -c "$__TAR_SH_ZIP" sh "$__TAR_AWK_NUM$__TAR_AWK_END" '' '' '' "$f" 2>/dev/null; then __tar_k=zip; fi ;;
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
    [[ ${__tar_r@a} != *[Acilru]* ]]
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
        *) REPLY=${__TAR_SAYS[${__tar_h[2]}]-"the tool failed, status ${__tar_h[2]}"}; return 1 ;;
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
    tarchive._awk "$__TAR_AWK_TAR"
    # (-P: else tar talks about each unsafe name; the listing is the same)
    __tar_w=(env LC_ALL=C TZ=UTC0 sh -c "$__TAR_SH" sh "$REPLY" "$__TAR_WIN"
        "$RESULT" --force-local --full-time --numeric-owner --quoting-style=escape "--quote-chars= " -P -tvf "$2")
}

TSevenZipDriver.can() {
    tarchive._7z || return 1
    if [[ $1 != rar ]]; then return 0; fi
    case $2 in
        list) if [[ ${__TAR_7Z[banner]} == *[[:blank:]]Rar[[:blank:]]* ]]; then return 0; fi ;;
        extract|test) if [[ ${__TAR_7Z[banner]} == *Rar[1-5]* ]]; then return 0; fi ;;
        *) REPLY='a rar can only be read'; return 1 ;;
    esac
    REPLY="this 7-Zip has no rar in it: ${__TAR_7Z[path]}; Debian/Ubuntu: apt install 7zip-rar or p7zip-rar"
    return 1
}
TSevenZipDriver.listCommand() {
    local __tar_f=$2 __tar_b=0 __tar_z='' __tar_u=C.UTF-8
    local -a __tar_e
    # p7zip writes names in the locale's characters
    if [[ $OSTYPE == darwin* ]]; then __tar_u=en_US.UTF-8; fi
    __tar_e=("LC_ALL=$__tar_u" TZ=UTC0)
    if [[ ${__TAR_7Z[how]} == native ]]; then
        # (its paths are Windows', and Git-bash may change none of its arguments. It goes by the zone
        # of Windows, and by the offset of today for every time)
        __tar_f=$(command env LC_ALL=C.UTF-8 cygpath -m -- "$2") || { REPLY='no path for Windows'; return 1; }
        __tar_e=("LC_ALL=$__tar_u" MSYS2_ARG_CONV_EXCL='*')
        __tar_b=$(command env -u TZ date '+%s %Y %j %H %M')
        if [[ $__tar_b != +([0-9])*(\ +([0-9])) ]]; then REPLY='no zone of Windows'; return 1; fi
        tarchive._offset "${__tar_b%% *}" "${__tar_b#* }"; __tar_b=$REPLY
    elif [[ -n ${__TAR_7Z[old]} && $1 == zip ]]; then
        # (it does not say which times are local ones: all are made so)
        __tar_e=("LC_ALL=$__tar_u")
    fi
    # (env takes a path with a `=` for one more variable)
    if [[ ${__TAR_7Z[path]} == *=* ]]; then __tar_e+=(sh -c 'exec "$@"' sh); fi
    if [[ $1 != 7z ]]; then tarchive._zone; __tar_z=$REPLY; fi
    tarchive._awk "$__TAR_AWK_7Z"
    __tar_w=(env LC_ALL=C sh -c "$__TAR_SH_7Z" sh "$REPLY" "$__TAR_WIN" "$__tar_z" "${__TAR_7Z[how]}" "$__tar_b" "$__tar_f"
        env "${__tar_e[@]}" "${__TAR_7Z[path]}" l -sccUTF-8 -p)
}
TUnzipDriver.can() {
    local -a __tar_l
    case $2 in
        list) return 0 ;;
        extract|test)
            tarchive._tools KCL_UNZIP unzip
            if (( ${#__tar_l[@]} )); then return 0; fi
            tarchive._pkg unzip
            if [[ -n ${KCL_UNZIP-} ]]; then REPLY="KCL_UNZIP names no program: ${KCL_UNZIP//[[:cntrl:]]/?}"; fi ;;
        *) tarchive._pkg 7-Zip ;;
    esac
    return 1
}
TUnzipDriver.listCommand() {
    local __tar_z
    tarchive._zone
    __tar_z=$REPLY
    tarchive._awk "$__TAR_AWK_NUM$__TAR_AWK_ZIP"
    __tar_w=(env LC_ALL=C sh -c "$__TAR_SH_ZIP" sh "$__TAR_AWK_NUM$__TAR_AWK_END" "$REPLY" "$__TAR_WIN" "$__tar_z" "$2")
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
build TSevenZipDriver
build TUnzipDriver
build tarchive
