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
# Unpacking a part, from those arrays; again the caller runs the command:
#     tarchive.pick PREFIX KIND SEL P                    # what of SEL can be unpacked, into P_take ...
#     tarchive.extractJob FILE PREFIX P DIR LISTS WORDS  # WORDS = the command that unpacks it into DIR
#     tarchive.manifest PREFIX P SEL ROOT M              # what must be there then, for kcl/ttreecmp;
#                                                        # ROOT: a path for the archive as its source
#     tarchive.testJob FILE WORDS                        # WORDS = the command that reads all of it
#
# A new archive, or one without some entries, or with more; the one that is there is never written to:
#     tarchive.createJob KIND DIR NAMES LISTS OUT WORDS  # WORDS = the command that packs NAMES of DIR into OUT
#     tarchive.deleteJob FILE PREFIX SEL LISTS OUT WORDS # ... that writes FILE without SEL into OUT
#     tarchive.addJob FILE PREFIX DIR NAMES INTO M LISTS OUT WORDS
#                                                        # ... that writes FILE with NAMES of DIR in its folder INTO
#                                                        # into OUT; M: their manifest, by kcl/ttreecmp
#     tarchive.renameJob FILE PREFIX I NAME LISTS OUT WORDS
#                                                        # ... that writes FILE with its entry I called NAME into OUT
#     tarchive.renamed PREFIX KIND I NAME OUT            # the listing as it must be then: OLD for verify
#     tarchive.verify OLD GONE NEW ADDED INTO            # is the listing NEW what it must be
#
# The arrays, one element per entry:
#   _name   the name: no `./` in front, no `/` at the end, no part empty or `.`
#   _kind   f file, d folder, l link, o other
#   _size   bytes, of files only      _mtime  seconds since 1970
#   _mode   octal                     _raw    the name as the archive has it
#   _link   a link's target; a hard link's first name, as it is in _name
#   _ld     a link: 1 to a folder of this archive, 2 to nothing that is in it
#   _flag   letters: u unsafe name, e encrypted, n cannot be named to the tool,
#           h hard link, v a folder without an entry of its own, w one that was no folder by an earlier entry,
#           t there is more than one of this name, x a link in a zip or 7z that has lost where it leads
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
        static proc pick
        static proc extractJob
        static proc manifest
        static proc testJob
        static proc createJob
        static proc deleteJob
        static proc addJob
        static proc renameJob
        static proc renamed
        static proc verify
end

# A driver: one per program. Not for callers of the unit. Both answer in REPLY,
# the reason with rc 1:
#   can KIND ACTION         does ACTION work here
#   listCommand KIND FILE   the caller's array __tar_w = the words of the command
#   testCommand KIND FILE   the same
#   extractCommand KIND FILE DIR LIST
#                           the same, REPLY = how many names are asked for. What to unpack: the caller's
#                           __tar_t, indexes into its __tar_n (names), __tar_q (raw ones), __tar_h (kinds)
#                           and __tar_g (flags); LIST: a file that is not there yet, for the names
#   createCommand KIND DIR LIST OUT
#                           the same; the caller's __tar_v: the names in DIR
#   deleteCommand KIND FILE LIST OUT
#                           the same; the caller's __tar_x: indexes into its __tar_n and __tar_q; __tar_y[i] = 1: all
#                           that goes, folders without an entry too
#   addCommand KIND FILE LIST OUT DIR INTO
#                           both: without __tar_x, and with __tar_v of DIR in the folder INTO; the caller's __tar_a and
#                           __tar_ak: what is packed, see tarchive._added
#   renameCommand KIND FILE LIST OUT I NAME
#                           the same; NAME: the new name of the entry I
class TArchiveDriver
    public
        abstract proc can
        abstract proc listCommand
        abstract proc extractCommand
        abstract proc testCommand
        abstract proc createCommand
        abstract proc deleteCommand
        abstract proc addCommand
        abstract proc renameCommand
end
class TTarDriver : TArchiveDriver
    public
        override proc can
        override proc listCommand
        override proc extractCommand
        override proc testCommand
        override proc createCommand
        override proc deleteCommand
        override proc addCommand
        override proc renameCommand
end
class TSevenZipDriver : TArchiveDriver
    public
        override proc can
        override proc listCommand
        override proc extractCommand
        override proc testCommand
        override proc createCommand
        override proc deleteCommand
        override proc addCommand
        override proc renameCommand
end
# (unzip unpacks; the listing is read out of the zip itself)
class TUnzipDriver : TArchiveDriver
    public
        override proc can
        override proc listCommand
        override proc extractCommand
        override proc testCommand
        override proc createCommand
        override proc deleteCommand
        override proc addCommand
        override proc renameCommand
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
# what was found out about 7-Zip (tarchive._7z) and unzip (_unzip), and the zones (tarchive._zone)
declare -gA __TAR_7Z=() __TAR_UNZIP=() __TAR_ZONE=()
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
# Names; what is too long is told by the big() of each program
__TAR_AWK_NAME='
# the name of the part B in the folder D
function join(d, b) { return d (d == "" || d == "/" ? "" : "/") b }
# RAW as a name
function clean(raw,   a, i, m, x) {
    if (length(raw) > MAX[1] + 0) big()
    x = substr(raw, 1, 1) == "/" ? "/" : ""
    m = split(raw, a, "/")
    for (i = 1; i <= m; i++) if (a[i] != "" && a[i] != ".") x = join(x, a[i])
    return x
}
'
__TAR_AWK_UTF8='
# is S UTF-8
function utf8(s) {
    if (s !~ /[\200-\377]/) return 1
    gsub(/[\302-\337][\200-\277]|\340[\240-\277][\200-\277]|[\341-\354\356\357][\200-\277][\200-\277]|\355[\200-\237][\200-\277]/, "", s)
    gsub(/\360[\220-\277][\200-\277][\200-\277]|[\361-\363][\200-\277][\200-\277][\200-\277]|\364[\200-\217][\200-\277][\200-\277]/, "", s)
    return s !~ /[\200-\377]/
}
'
# The awk text all drivers share. Any awk, in the C locale. A driver's own rules
# call add() per entry and set st; `win`: 1 on the Windows runtimes; `zone`: the
# words of tarchive._zone, where times are local ones; `apart`: two raw names shown
# as one are two entries; MAX and `fold`: __TAR_MAX and __TAR_FOLD, see tarchive._awk.
__TAR_AWK=$__TAR_AWK_UTF8'
# Every name is a number, folders without an entry too: ID, NAME; P the folder it is in
# (a smaller number; 0 the top), U it is unsafe, B it is, or was, no folder
BEGIN { ID[""] = 0; NAME[0] = ""; K[0] = "d"; ZN = split(zone, Z, " ") }
# too much: the listing ends here, with that status and without entries. (Not left to END: this
# may be called from there)
function big() { print "TARCHIVE 1 big 0 0"; print "END"; done = 1; exit }
# K more bytes of names
function room(k) { total += k; if (total > MAX[2] + 0) big() }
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
    if (d in K) DB[d] = 1
    K[d] = kind; S[d] = size; M[d] = time; O[d] = bits; L[d] = link; F[d] = flag; R[d] = raw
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
# the mode `drwxr-xr-x`, octal. (No `^` anywhere: the busybox of Ubuntu ends at it, it is built without mathematics)
function mode(s,   i, r, c, x) {
    if (!(s in MODE)) {
        for (i = r = x = 0; i < 9; i++) {
            c = substr(s, i + 2, 1)
            r = r * 2 + (c != "-" && c != "S" && c != "T")
            if (c ~ /[sS]/) x += i == 2 ? 2048 : 1024
            if (c ~ /[tT]/) x += 512
        }
        MODE[s] = sprintf("%o", r + x)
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
        else if (K[i] == "d" && (i in B)) F[i] = F[i] "w"
        if (i in DB) F[i] = F[i] "t"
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
# told ARG...: an awk that reads the pipe to its end, also when it ends early itself (killed, or with enough): on the
# runtimes of Windows who writes to a pipe that nobody reads may hang
__TAR_SH_AWK='told() { awk "$@"; r=$?; cat >/dev/null; return "$r"; }'
# The sh text of tar: AWK WIN TOOL ARG... , run in the C locale. The tool`s status comes as the last line,
# after a LF of its own; an earlier line like it does not count.
# TAR_OPTIONS: the user`s own options would change what tar says
__TAR_SH=$__TAR_SH_AWK'
a=$1 w=$2
shift 2
unset TAR_OPTIONS
{ "$@" </dev/null; printf "\nE %s\n" "$?" 2>/dev/null; } | told -v win="$w" "$a"
'

# The sh text to read a whole archive: arc PROG FILE TAR ARG... . No options out of the environment. PROG, when
# there is one, runs here and not under tar: tar stops at its end mark and lets a PROG go that has more behind
# it, and with it the check sum. So the rest is read too, unless tar has failed, and both must be content
__TAR_SH_ARC=$__TAR_SH_AWK'
unset TAR_OPTIONS GZIP BZIP BZIP2 XZ_OPT XZ_DEFAULTS
arc() {
    p=$1 f=$2
    shift 2
    if [ -z "$p" ]; then "$@" -f "$f" </dev/null; return; fi
    exec 4>&1
    r=$({ { "$p" -dc <"$f" 3>&- 4>&- || echo bad >&3; } | { if "$@" -f - 3>&- >&4 4>&-; then r=ok; else r=t$?; fi; cat >/dev/null; echo "$r" >&3; }; } 3>&1)
    # (when tar has failed PROG may have been ended by that)
    case $r in ok) ;; *t*) r=${r#*t}; return "${r%%[!0-9]*}" ;; *) return 2 ;; esac
}
'
__TAR_SH_RUN=$__TAR_SH_ARC'arc "$@"'

# The sh text of 7-Zip and unzip, unpacking or testing: AWK HOW DIR INPUT TOOL ARG... , run in DIR (7-Zip
# would put the archive`s name for a `*` in the folder of its -o). What the awk makes of the tool`s stdout
# goes to 4, its status to 3; the rest is stderr, without the CR of Windows
__TAR_SH_TOLD=$__TAR_SH_AWK'
a=$1 h=$2 d=$3 i=$4
shift 4
unset UNZIP UNZIPOPT
cd "$d" || exit
exec 4>&1
r=$({ { { "$@" <"$i" 3>&- 4>&-; printf "\nE %s\n" "$?" 2>/dev/null; } | told -v how="$h" "$a" >&4 3>&-; echo "$?" >&3; } 2>&1 | tr -d "\015" >&2; } 3>&1)
exit "${r:-2}"
'
# The sh text of a test with FreeBSD's unzip, which reads entry after entry and does not miss the directory: SH ARG...
# TOOL ARG... , where SH is __TAR_SH_ZIP with its 5 ARGs. The directory is read first
__TAR_SH_LISTED='
x=$(sh -c "$1" sh "$2" "$3" "$4" "$5" "$6" </dev/null | sed -n 1p)
shift 6
case $x in "TARCHIVE 1 0 "*) exec "$@" ;; esac
echo "unzip: the directory of the zip is not there or damaged" >&2
exit 2
'
# A line per name. HOW: `7z`; `unzip`; `test`, which has what is wrong on stdout (it goes to stderr);
# `infotest`, Info-ZIP's: its status 1 is a warning (something in front of the zip, an empty one), and the zip is whole
# when its last line, or its only one, says so. (The remark of the zip is shown too, in front of that)
__TAR_AWK_TOLD='
function say(s) { print s; fflush() }
/^E [0-9]+$/ { st = $2; next }
how == "7z" { if (sub(/^[-T] /, "")) { sub(/\015$/, ""); say($0) }; next }
how == "unzip" { if ($1 ~ /^[A-Za-z]+ing:$/) { sub(/^ *[A-Za-z]+: +/, ""); sub(/ +(-> .*)?$/, ""); say($0) }; next }
/^ *testing: / { some = 1 }
/^ *testing: .*OK *$/ { sub(/^ *testing: +/, ""); sub(/[ \t]+OK *$/, ""); say($0); next }
NF && !/^Archive: / { last = $0; if (m < 100) M[++m] = $0 }
END {
    if (st == "") st = 2
    if (st == 1 && how == "infotest" && (last ~ /^No errors detected in / || !some && last ~ /^warning \[.*\]:  zipfile is empty$/)) st = 0
    if (st) for (i = 1; i <= m; i++) print M[i] | "cat >&2"
    exit st
}
'

# ---- GNU tar ----------------------------------------------------------------
# A line of tar -tv: `drwxr-xr-x UID/GID SIZE DATE TIME NAME`, behind it
# ` -> TARGET` or ` link to FIRST`. In names a blank is `\ `, so blanks part the
# fields; tar writes a backslash as `\\`, other bytes as `\t` or `\320`. A time
# too far away for a date is one number. ESC (never in what tar writes) takes
# the place of the backslash, for `\\` is hard to tell to every awk alike
__TAR_AWK_TEXT='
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
'
__TAR_AWK_TAR=$__TAR_AWK_TEXT'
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

# Is a tar whole. The sh text: AWK PROG FILE TAR ARG... . With -R each line of tar -t has `block N: ` in front, and
# the last one says how the archive ended: at its blocks of zeros, or where the file did; then it is cut
# off between two entries, and tar has nothing against that. (An entry of such a name is never the last line)
__TAR_SH_TEST=$__TAR_SH_ARC'
a=$1
shift
{ arc "$@"; printf "\nE %s\n" "$?" 2>/dev/null; } | told "$a"
r=$?
if [ "$r" = 3 ]; then echo "tar: the archive has no end: it is cut off between two entries" >&2; fi
exit "$r"
'
# (the names go out one by one, for a progress)
__TAR_AWK_TEST='
/^E / { st = $2; next }
$0 == "" { next }
{ if (some) { print last; fflush() }; some = 1; last = $0; sub(/^block [0-9]+: /, "", last) }
END { if (st == "") exit 2; if (st != 0) exit st; if (last != "** Block of NULs **") exit 3 }
'

# put PROG OUT CMD ARG...: what CMD writes, through PROG when there is one, into the file OUT, which is made
# here (-C) and never written over. What fails counts: CMD, PROG, the writing
__TAR_SH_PUT='
put() {
    p=$1 o=$2
    shift 2
    set -C
    if [ -z "$p" ]; then "$@" >"$o"; return; fi
    r=$({ { if "$@" 3>&-; then echo ok >&3; else echo "t$?" >&3; fi; } | { "$p" -c >"$o" 3>&- || { echo bad >&3; cat >/dev/null; }; }; } 3>&1)
    case $r in ok) ;; t*) r=${r#t}; return "${r%%[!0-9]*}" ;; *) return 2 ;; esac
}
'
# The sh text that packs: AWK PROG OUT TAR ARG... The archive is tar's stdout, so its names come on stderr, with what
# it has to say; the awk parts the two, names to stdout (a name cannot begin with a /, a word that looks like a name does
# no harm). Only tar's stderr goes there, by 6: tar writes a name in pieces, and what the sh or PROG said between two of
# them would be a part of the name. The status comes last
__TAR_SH_NEW=$__TAR_SH_ARC$__TAR_SH_PUT'
named() { "$@" 2>&6; }
a=$1 p=$2 o=$3
shift 3
{ put "$p" "$o" named "$@" </dev/null; printf "\nE %s\n" "$?" 2>/dev/null >&6; } 6>&1 | told "$a"
'
__TAR_AWK_NEW='
function say(s) {
    # (sh and environment: the shell, when it cannot start tar)
    if (s ~ /^(\/|(tar|gtar|sh|environment): )/) print s | "cat >&2"
    else { print s; fflush() }
}
{ if (last != "") say(last); last = $0 }
END { if (last !~ /^E [0-9]+$/) exit 2; exit substr(last, 3) + 0 }
'

# An archive without some of its entries: the parts of the tar that stay are copied as they are. (tar --delete damages
# sparse files, and what is behind them, with status 0 too, drops the global headers of pax, and makes a cut-off
# archive look whole.) The sh text: AWK NEW LIST PROG FILE OUT TAR [ARG...]. With ARGs, those of a `tar -c`, its archive
# comes right behind the parts, in the place of their end; NEW: __TAR_AWK_NEW, as in __TAR_SH_NEW
#   map     which blocks stay: words `SKIP:COUNT`, the last one `SKIP:0:ZEROS`; none when anything is in doubt
#   copy    copies them out of the tar on 5: parts, and one piece after the other
# A block is a line for the awk: NUL and LF are changed (to 377 and 376) and each 512 bytes get a line. The
# tar is read three times: by tar, by the awk, by dd, which with fullblock gets whole blocks out of a pipe too.
# (head -c takes more than it gives on macOS and FreeBSD.) Who reads a pipe reads it to its end, also when all is lost
__TAR_SH_CUT=$__TAR_SH_ARC$__TAR_SH_PUT'
a=$1 e=$2 l=$3 P=$4 F=$5 O=$6 T=$7
shift 7
x=iflag=fullblock
if ! dd $x count=0 </dev/null >/dev/null 2>&1; then echo "tar: this dd has no fullblock" >&2; exit 2; fi
map() {
    {
        cat "$l"; echo
        arc "$P" "$F" "$T" --force-local --full-time --numeric-owner --quoting-style=escape "--quote-chars= " -P -tvR; printf "\nE %s\n" "$?"
        if [ -z "$P" ]; then cat <"$F"; else "$P" -dc <"$F"; fi | tr "\000\012" "\377\376" | fold -b -w 512
        echo
    } | told "$a"
}
no() { echo "tar: the parts that stay cannot be copied" >&2; return 2; }
# piece BLOCKS ARG...: dd copies so many out of 5. What it says of that goes to 8, with the number that it must be
piece() {
    k=$1
    shift
    echo "W $k" >&8
    dd "$@" count="$k" $x <&5 2>&8 || no
}
# (one awk for all of them: a $(...) for each doubles the time)
copy() {
    { parts "$@"; echo "S $?" >&8; } 8>&1 >&7 | told "
        / records out/ { if (\$1 != w \"+0\") bad = 1; w = 0 }
        /^[WS] / { if (w) bad = 1; w = \$2; st = /^S/ ? w : \"\" }
        END { if (st == \"\") st = 2; else if (st + 0 == 0 && bad) { print \"tar: dd did not copy all that it was to\" | \"cat >&2\"; st = 2 }; exit st }"
} 7>&1
parts() {
    for n in $(cat); do
        s=${n%%:*} n=${n#*:} b=0 z=
        case $n in 0:*) z=${n#0:} n=0 ;; esac
        # (what is long in larger pieces; in a file dd need not read what it skips)
        if [ -n "$P" ] && [ "$s" -gt 1024 ]; then piece $((s / 128)) bs=65536 >/dev/null || return; s=$((s % 128)); fi
        if [ "$n" -gt 1024 ]; then b=$(( (n - 1) / 128 )); n=$((n - b * 128)); fi
        if [ -n "$z" ]; then
            # (at the right place: here is the end)
            r=$(dd bs=512 skip="$s" count=1 $x <&5 2>/dev/null | tr "\000" z)
            case $r in *[!z]*) r= ;; esac
            [ ${#r} = 512 ] || { no; return; }
            # (this has an end of its own and is a multiple of 20 blocks long: the zeros behind it fill up what is in front)
            [ $# = 0 ] || "$T" "$@" 5<&- 7>&- 8>&- </dev/null 2>&6 || return
            piece "$z" bs=512 if=/dev/zero
            return
        fi
        piece "$n" bs=512 skip="$s" || return
        [ "$b" = 0 ] || piece "$b" bs=65536 || return
    done
    return 2
}
rest() {
    if [ -z "$P" ]; then map | copy "$@" 5<"$F"; return; fi
    exec 4>&1
    r=$({ { "$P" -dc <"$F" 4>&- || echo bad >&3; } | { exec 5<&0; if map 3>&- 4>&- | copy "$@" 3>&- >&4 4>&-; then echo ok >&3; else echo "t$?" >&3; fi; cat <&5 >/dev/null; }; } 3>&1)
    case $r in ok) ;; t*) r=${r#t}; return "${r%%[!0-9]*}" ;; *) return 2 ;; esac
}
if [ $# = 0 ]; then put "$P" "$O" rest; exit; fi
{ put "$P" "$O" rest "$@" </dev/null; printf "\nE %s\n" "$?" 2>/dev/null >&6; } 6>&1 | told "$e"
'
# In: the names that go, a line each, and an empty one; the lines of tar -tvR, `E` and its status; the blocks.
# The entries as tar finds them and as they are found here must be at the same places, up to the end, and of the same size:
# else the data of one could look like the headers of the next, and the cut would be between other blocks. Where tar does not
# print the size that is stored (sparse files, devices) only a form is taken that leaves no doubt.
# `names`: how many go. `add`: 1 when new entries come behind them: a global header of pax holds for these too
__TAR_AWK_MAP='
# (no exit: see above)
function bad(s) { if (!out) { gsub(/[\001-\037]/, "?", s); print "tar: " s | "cat >&2" }; out = 1; px = 0 }
function big() { bad("a name in it is too long") }
# an octal number; -1: none
function oct(s,   i, v) {
    sub(/^[ \377]+/, "", s); sub(/[ \377].*$/, "", s)
    if (s !~ /^[0-7]*$/) return -1
    for (i = 1; i <= length(s); i++) v = v * 8 + substr(s, i, 1)
    return v + 0
}
# the blocks from the last entry`s start to B: they go or they stay
function part(b,   k) {
    k = b - from; from = b
    if (!k) return
    if (go) { s += k; stay = 0; return }
    if (!stay) { S[++r] = s; K[r] = s = 0; stay = 1 }
    K[r] += k; all += k
}
# a name as tar takes it for a link: without what leads out of the folder
function bare(s) { s = "/" s; sub(/^.*\/\.\.\//, "", s); sub(/^\/+/, "", s); return s }
# has each of the K parts of a sparse file, 24 bytes each and the first length at P, a length: tar ends at one without
function full(p, k) { while (k-- > 0) if (substr($0, p + 24 * k, 1) == "\377") return 0; return 1 }
# the records `LENGTH KEY=VALUE` of a header of pax: its size is the one that counts; `sparse`: 2 with a map of the parts,
# without one tar takes the size for that of the data. Of a global one: is there more than a comment or the label
function pax(   i, k, l, h) {
    for (i = 1; i <= px; i += l) {
        h = substr(buf, i, 12); k = index(h, " "); l = substr(h, 1, k - 1)
        if (l !~ /^[0-9]+$/ || l + 0 < k + 3 || i + l > px + 1) { bad("a header of pax is damaged"); return }
        h = substr(buf, i + k, l - k - 1)
        if (gl && add && h !~ /^(comment|GNU\.volume\.label)=/) { bad("a global header in it would hold for new entries too: " h); return }
        if (h ~ /^[ \t]/ || gl && h ~ /^(size=|GNU\.sparse\.)/) { bad("a header of pax is not understood"); return }
        if (gl) continue
        if (h ~ /^GNU\.sparse\./) sparse = sparse == 2 || h ~ /^GNU\.sparse\.(major=1$|map=|numbytes=)/ ? 2 : 1
        if (h ~ /^size=/) size = substr(h, 6)
        if (size !~ /^[0-9]*$/) { bad("a header of pax is damaged"); return }
    }
    px = 0
}
BEGIN { ZERO = "\377"; while (length(ZERO) < 512) ZERO = ZERO ZERO; size = "" }
out { next }
!asked {
    if ($0 != "") { GO[$0] = DATA[bare($0)] = 1; want++; next }
    asked = 1
    if (want + 0 != names) bad("the list of the names that go is not whole")
    next
}
!told {
    if ($0 == "") next
    if (/^E [0-9]+$/) { told = 1; if ($2 != 0) bad("it cannot be read whole"); next }
    if (!/^block [0-9]+: /) bad("tar listed something that is not understood")
    # (the label of the archive: of a header at its start, or anywhere of a global one of pax, which is no entry)
    if (/^block 0: V/) next
    AT[++m] = $2 + 0
    sub(/^block [0-9]+: /, ""); last = $0
    if (index($0, "\\")) { gsub(/\\\\/, "\033B"); gsub(/\\ /, "\033S"); gsub(/\\/, "\033") }
    f = $4 ~ /^-?[0-9]+$/ ? 5 : 6
    NAME[m] = clean(text($f)); SIZE[m] = $3
    if (/^h/) LINK[m] = clean(text($(f + 3)))
    next
}
{ b = nb++ }
done { next }
skip > 0 { skip--; if (px) { buf = buf $0; if (!skip) pax() }; next }
ext {
    ext = substr($0, 505, 1) != "\377"
    if (ext && !full(13, 21)) bad("a sparse file in it is not understood")
    if (!ext) skip = data
    next
}
$0 == ZERO { done = 1; if (!open) part(b); next }
{
    t = substr($0, 157, 1); n = oct(substr($0, 125, 12)); plain = substr($0, 125, 12) ~ /^ *[0-7]+[ \377]*$/
    if (!open) { part(b); go = 0 }
    if (t ~ /[gxXLK]/) {
        # (what of these belongs to which entry is not to be guessed)
        gl = t == "g"; k = t == "L" || t == "K"
        if (!plain || !k && n > 1048576 || gl && open) bad("a header in it is not understood")
        skip = int((n + 511) / 512)
        if (!gl) open = 1
        if (k) long += skip + 1; else { px = n; buf = "" }
        # (of two only the second one counts)
        if (!gl && !k) { sparse = 0; size = "" }
        next
    }
    if (t == "V" && !b) { if (n) bad("the label of it is not understood"); next }
    if (t == "M") bad("it is a part of an archive in several")
    if (++j >= m || AT[j] != b - long) bad("block " b " of it is not what tar takes it for")
    # (over 8 GB the header has no octal number: that of tar, which for a sparse file is another one: see `plain`)
    # (a hard link has no data, whatever its header says; when pax says it, tar goes by that)
    k = t == "1" || t == "5"
    if (size == "") size = t == "1" ? 0 : n; else { size += 0; if (k && size) bad("a link or folder in it has data") }
    if (size < 0 && substr($0, 125, 1) == "\200" && SIZE[j] ~ /^[0-9]+$/) size = SIZE[j] + 0
    if (size < 0) bad("the size of an entry is not understood")
    data = k ? 0 : int((size + 511) / 512)
    ext = t == "S" && substr($0, 483, 1) != "\377"
    if (!ext) skip = data
    if (t == "S") k = plain && !sparse && substr($0, 258, 8) == "ustar  \377" && (!ext || full(399, 4))
    else if (sparse) k = plain && sparse == 2 && t == "0" && substr($0, 258, 6) == "ustar\377" && substr($0, 488, 1) != " "
    else if (t == "3" || t == "4") k = !size
    # (a folder has no data. Of one whose header has a size the tar of Ubuntu says 0 since its updates of 2026, others the size)
    else k = size == SIZE[j] + 0 || t == "5" && SIZE[j] == "0"
    if (!k) bad("the size of an entry is not what tar takes it for")
    go = t != "V" && (NAME[j] in GO)
    if (go && !(NAME[j] in SEEN)) { SEEN[NAME[j]] = 1; found++ }
    if (!go && t == "1" && (bare(LINK[j]) in DATA)) bad(NAME[j] " is a hard link to " LINK[j] ", which has its data")
    open = long = sparse = 0; size = ""
}
END {
    if (out) exit 1
    if (!done || open || last != "** Block of NULs **") bad("it is cut off")
    else if (j != m - 1 || AT[m] != from) bad("its end is not where tar finds it")
    else if (found != want) bad("an entry that is to go is not in it")
    else {
        for (i = 1; i <= r; i++) printf "%.0f:%.0f\n", S[i], K[i]
        for (n = 2; (all + n) % 20; ) n++
        printf "%.0f:0:%d\n", s, n
    }
}
'

# ---- 7-Zip ------------------------------------------------------------------
# The sh text: AWK WIN ZONE HOW BIAS FILE TOOL ARG... HOW: `native`, 7-Zip for Windows itself (CR LF,
# a backslash between folders), `p7zip`, or nothing; BIAS: what it adds to a time that is not a local one.
# The first call, its lines with a blank in front, is for what the second cannot tell: which names
# have a line feed (7-Zip shows it as `_`); of p7zip, which writes it as it is, how many entries there are.
# A `*` or `?` in the name of FILE would be a pattern: -spd, which the first call cannot have for its own
__TAR_SH_7Z=$__TAR_SH_AWK'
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
} </dev/null | told -v win="$w" -v zone="$z" -v how="$how" -v bias="$bias" "$a"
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
# does the native 7-Zip write the raw name S under another one
function renames(s,   a, i, m) {
    if (s ~ /[\001-\037"*<>?|:]/) return 1
    gsub(/\\/, "/", s)
    m = split(tolower(s), a, "/")
    for (i = 1; i <= m; i++) if (a[i] !~ /^\.\.?$/ && a[i] ~ /[. ]$|^(aux|con|nul|prn|com[0-9]|lpt[0-9]) *(\.|$)/) return 1
    return 0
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
    # (where a link of a zip or 7z leads is its data. A folder has none, and 7-Zip for Windows makes a folder of a link to one.
    # No size at all is no word about that)
    if (kind == "l" && link == "" && (V["Folder"] == "+" || m ~ /^[A-Za-z_]*D/ || V["Size"] ~ /^0+$/)) flag = flag "x"
    # (7-Zip shows a byte that is no UTF-8 as U+EF80 and on, half a pair on macOS as U+FFFD)
    if (lf || (raw in LF) || !utf8(raw) || raw ~ /\356[\276\277]|\357\277\275/) flag = flag "n"
    # (a CR ends a line of its list files; `flat` see tarchive._7z; p7zip takes the name of a new file for a
    # pattern when it looks whether it is there)
    else if (index(raw, "\015") || flat && raw ~ /[\360-\364]/ || how == "p7zip" && raw ~ /[*?]/ || how == "native" && renames(raw)) flag = flag "n"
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

# Making and changing a zip or 7z. 7-Zip changes an archive in its place, and for that it has a copy: it never hears the name
# of the old one. Its switches: no -p (p7zip would encrypt what is added, with no password), and no -- in front of the
# @LIST, which would be a name then. -sae: the archive has the very name it is given, else 7-Zip puts its `.zip`
# behind one without a dot; and the TYPE is always said, else a 7z that is called `.zip` is none. All that it says
# goes to stderr, without the CR of Windows, and only its status 0 is good
#   step TOOL ARG...            one call
#   apart TOOL ARG...           one call in the folder q, which is made for it, is empty, and goes again. 7-Zip for Windows gives a name of its
#                               list the letters of what is on the disk under that name, seen from where it runs, also with
#                               -ssc: beside a `readme.txt` it does not find the README.txt of the archive, and calls that a success
#   copy FILE OUT               7-Zip would make an empty archive where none is, and call that a success
#   look TEXT LINK NAME AWK WHY LIST  the names of LIST in this folder and all below them: is there something that 7-Zip would
#                               store wrongly, or wait for: it reads a pipe, and never comes back
__TAR_SH_SEVEN=$__TAR_SH_PUT'
s="-spd -ssc -sae -scsUTF-8 -sccUTF-8 -y -bso0 -bsp0 -bse1"
no() { printf "7-Zip: %s\n" "$1" >&2; exit 2; }
step() {
    r=$({ { "$@" </dev/null 2>&1 3>&-; echo "$?" >&3; } | tr -d "\015" >&2 3>&-; } 3>&1)
    return "${r:-2}"
}
apart() {
    rmdir "$q" 2>/dev/null
    mkdir "$q" 2>/dev/null || no "no empty folder can be made beside the lists"
    ( cd "$q" || exit 2; step "$@" )
    r=$?
    rmdir "$q" || { sleep 1; rmdir "$q"; }
    return "$r"
}
copy() {
    # (asked first: the sh of FreeBSD ends at a `<` that fails)
    { [ -f "$1" ] && [ -r "$1" ]; } || no "the old archive cannot be copied"
    put "" "$2" cat <"$1" || no "the old archive cannot be copied"
    n=$(wc -c <"$1") && [ $n -gt 0 ] && [ $n -eq $(wc -c <"$2") ] || no "the copy of the old archive is not whole"
}
# (no braces with a comma here: the sh of macOS makes several words of them, even in quotes)
look() {
    x=$(sed "s,^.,./,;s/.\$//" "$6" | tr "\012" "\000" | xargs -0 sh -c "$1" sh "$2" "$3" "$4") || no "not all of the sources can be read"
    if [ -n "$x" ]; then no "$(printf "%s\n" "$x" | sed -e "1!d" -e "s,^\./,," -e "s/[[:cntrl:]]/?/g"): $5"; fi
}
'
# what look() asks for: LINK NAME AWK PATH... : LINK `l`: links are all right, `f`: they are not; NAME: a pattern of names that
# are not. AWK, on Windows and for p7zip: which names are no UTF-8, asked in the locale of the tool (in the C locale Cygwin
# shows other bytes). p7zip cannot open such a file, and in a zip it waits for ever then. So does it for a file
# that it may not read (the -readable of find is no help: that of macOS has none, that of FreeBSD says it of all in a folder)
__TAR_SH_LOOK='
l=$1 n=$2 a=$3
shift 3
if [ -n "$a" ]; then
    env LC_ALL=C.UTF-8 find "$@" -print | awk "$a"
fi
if [ "$l" = f ]; then
    find "$@" -type f -exec sh -c "for f; do [ -r \"\$f\" ] || printf \"%s\n\" \"\$f\"; done" sh {} +
fi
exec find "$@" \( ! -type f ! -type d ! -type "$l" -o -name "$n" \) -print
'
# All changes, and a new archive too: TYPE ZIP END AWK FILE OUT NAME CUT ADD MOVE [TEXT LINK NAME AWK WHY DIR] TOOL ARG... NAME:
# OUT as 7-Zip has it; FILE is empty for a new one. CUT, ADD, MOVE: lists, empty when there is nothing for that step: the
# names that go; those in DIR that are packed (with the five of look(), and DIR); an old and a new name in turns. ZIP,
# when a zip is changed: __TAR_SH_ZIP, with the next two its first ones (see __TAR_AWK_ODD). All paths are absolute, for only
# what is packed is called in DIR
__TAR_SH_7ZCUT=$__TAR_SH_SEVEN'
t=$1 z=$2 e=$3 a=$4 f=$5 o=$6 w=$7 i=$8 b=$9
shift 9
j=$1 u=$t m=
shift
if [ "$t" = -tzip ]; then u="$t -mcu=on"; fi
if [ -n "$b" ]; then
    cd "$6" || exit 2
    if [ -z "$f" ] && { [ -e "$o" ] || [ -L "$o" ]; }; then no "the new archive is there already"; fi
    look "$1" "$2" "$3" "$4" "$5" "$b"
    # (p7zip: with more threads it waits for ever, in a zip, at a file that it cannot open)
    if [ "$2$t" = f-tzip ]; then m=-mmt=1; fi
    shift 6
fi
if [ -n "$z" ]; then
    x=$(sh -c "$z" sh "$e" "$a" "" "" "$f" </dev/null)
    if [ "$x" != ok ]; then no "${x:-the directory of the zip cannot be read}"; fi
fi
if [ -n "$f" ]; then copy "$f" "$o"; fi
q=${i:-$j}.d
if [ -n "$i" ]; then apart "$@" d $t $s "$w" "@$i" || exit; fi
if [ -n "$b" ]; then step "$@" a $u $m $s -snl "$w" "@$b" || exit; fi
if [ -n "$j" ]; then apart "$@" rn $u $s "$w" "@$j" || exit; fi
'

# ---- the directory of a zip -------------------------------------------------
# A zip ends in its directory, an entry of 46 bytes and three texts for each file, and a record of 22
# bytes behind it that says how long the directory is, with a comment of up to 64 KiB. Anything may
# stand in front of a zip. All of it is foreign: each length is held against what is there.
# The sh text: END AWK WIN ZONE FILE. Without AWK only the question: is there such a directory?
# (tail: what the directory`s start is counted from is the end)
__TAR_SH_ZIP=$__TAR_SH_AWK'
e=$1 a=$2 w=$3 z=$4 f=$5
s=$(wc -c < "$f")
set -- $(tail -c 65633 < "$f" 2>/dev/null | od -An -v -tu1 | told -v all="$s" "$e")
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
} 2>/dev/null | told -v win="$w" -v zone="$z" -v count="$4" "$a"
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
# The directory, byte by byte: entry() is called for each entry, whose bytes are in Y
__TAR_AWK_DIR='
function text(p, n,   s) {
    for (s = ""; n > 0; n--) { if (!Y[p]) nul = 1; s = s C[Y[p++]] }
    return s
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
# The listing. For the names that unzip can be asked for see the flag n in entry()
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
    # have (nor ask for: 4 bytes of UTF-8), and beyond ASCII only UTF-8 from a Unix; anything else it may
    # write under another name
    if (name != raw || raw ~ /[\001-\037\177]/ || index(raw, "\\") || index(raw, "\007") || nul) flag = flag "n"
    else if (win && raw ~ /["*?<>|:\360-\364]/ || raw ~ /[\200-\377]/ && (Y[6] != 3 || !utf8(raw))) flag = flag "n"
    if (!unix) gsub(/\\/, "/", name)
    k = int(num(41, 2) / 4096); m = num(41, 2) % 4096
    # (a link is one from every system: unzip makes it)
    if (k == 10) kind = "l"
    else if (name ~ /\/$/ || (unix ? k == 4 : int(Y[39] / 16) % 2)) kind = "d"
    else if (!unix || k == 0 || k == 8) kind = "f"
    else kind = "o"
    add(name, raw, kind, kind == "f" ? sprintf("%.0f", size) : "", time, unix && k + m ? sprintf("%o", m) : "", "", flag)
}
'$__TAR_AWK_DIR
# Is there a name in it that 7-Zip would not leave as it is: `ok`, or the reason. `far`: p7zip is asked for names beyond
# ASCII; it reads bytes that are no UTF-8 as Latin letters, and takes such a name for another one
__TAR_AWK_ODD='
function entry(   s) {
    s = text(47, num(29, 2))
    if (nul && why == "") why = s ": there is a NUL in this name, and 7-Zip would cut it off there"
    if (far && why == "" && !utf8(s)) why = s ": this name is no UTF-8, and p7zip may take it for another one"
}
END {
    if (st != "0") why = "the directory of the zip is not understood"
    gsub(/[\001-\037\177]/, "?", why)
    print (why == "" ? "ok" : why)
}
'$__TAR_AWK_DIR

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
# __TAR_SH_7Z and TSevenZipDriver.listCommand; [flat]: 1 when one name with a character beyond U+FFFF
# in its list file fails the whole call; [time]: what it does to the time of a renamed entry of a zip, see _times; [banner].
# rc 1: REPLY = the reason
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
            __TAR_7Z[how]='' __TAR_7Z[old]='' __TAR_7Z[flat]=0 __TAR_7Z[time]=''
            case $__tar_y in
                *'p7zip Version 9.'*|*'p7zip Version 1'[0-5].*) __TAR_7Z[how]=p7zip __TAR_7Z[old]=1 ;;
                *'p7zip Version '*) __TAR_7Z[how]=p7zip ;;
                *$'\r'*) __TAR_7Z[how]=native ;;
            esac
            # (measured: 21.07 and 23.01 fail, 24.09 and later ones do not, nor does p7zip)
            if [[ ${__TAR_7Z[how]} == p7zip ]]; then __TAR_7Z[time]=second
            elif [[ $__tar_y =~ 7-Zip[^0-9]*([0-9]+)\.([0-9]+) ]]; then
                __tar_x=$(( 10#${BASH_REMATCH[1]} * 100 + 10#${BASH_REMATCH[2]} ))
                if (( __tar_x < 2409 )); then __TAR_7Z[flat]=1; fi
                if (( __tar_x >= 2301 )); then __TAR_7Z[time]=zone; elif (( __tar_x <= 2107 )); then __TAR_7Z[time]=second; fi
            fi
            break
        done
    fi
    if [[ -n ${__TAR_7Z[path]} ]]; then return 0; fi
    tarchive._pkg 7-Zip
    if [[ -n ${KCL_7Z-} ]]; then REPLY="KCL_7Z names no 7-Zip: ${KCL_7Z//[[:cntrl:]]/?}"; fi
    return 1
}

# _unzip — rc 0: __TAR_UNZIP tells of the unzip here: [path]; [info]: 1 for Info-ZIP's and those made of it,
# empty for FreeBSD's. That of busybox is none: it knows neither passwords nor -t
tarchive._unzip() {
    local __tar_x __tar_y
    local -a __tar_l
    if [[ ${__TAR_UNZIP[key]-} != "${KCL_UNZIP-}|$PATH" || -z ${__TAR_UNZIP[path]} ]]; then
        __TAR_UNZIP=( [key]="${KCL_UNZIP-}|$PATH" [path]='' )
        tarchive._tools KCL_UNZIP unzip
        for __tar_x in "${__tar_l[@]}"; do
            { __tar_y=$(unset UNZIP UNZIPOPT; command "$__tar_x" </dev/null 2>&1); } 2>/dev/null
            case $__tar_y in
                *BusyBox*) continue ;;
                *Info-ZIP*) __TAR_UNZIP[info]=1 ;;
                *[Uu]sage:*unzip*) __TAR_UNZIP[info]='' ;;
                *) continue ;;
            esac
            __TAR_UNZIP[path]=$__tar_x
            break
        done
    fi
    if [[ -n ${__TAR_UNZIP[path]} ]]; then return 0; fi
    tarchive._pkg unzip
    if [[ -n ${KCL_UNZIP-} ]]; then REPLY="KCL_UNZIP names no unzip: ${KCL_UNZIP//[[:cntrl:]]/?}"; fi
    return 1
}

# _awk TEXT [REST] — REPLY = the program of a driver: TEXT and what all share (or REST in its place)
tarchive._awk() {
    REPLY="BEGIN { fold = $__TAR_FOLD; split(\"${__TAR_MAX[*]}\", MAX, \" \") }"$'\n'"$1$__TAR_AWK_NAME${2-$__TAR_AWK}"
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

# _path PATH — REPLY = PATH, on Windows with / for each backslash; rc 1: it is not absolute
tarchive._path() {
    REPLY=$1
    if (( __TAR_WIN )); then REPLY=${REPLY//\\//}; fi
    [[ $REPLY == /* ]] || { (( __TAR_WIN )) && [[ $REPLY == [A-Za-z]:/* ]]; }
}

# _words FILE ACTION [ARG...] — the caller's __tar_w = the words of the command for ACTION (list,
# extract, test, delete), ARG: what the driver wants to know beside the kind and the file; rc 1: REPLY = the reason
tarchive._words() {
    local __tar_k __tar_o __tar_f
    tarchive._kind "$1" || return 1
    tarchive._path "$1" || REPLY=${PWD%/}/$REPLY
    __tar_f=$REPLY
    tarchive._driver "$__tar_k" "$2" || return 1
    "$__tar_o.$2Command" "$__tar_k" "$__tar_f" "${@:3}"
}

# _names P [WRITE] — rc 2: P is no name for the arrays P_name ..., or (with WRITE)
# one of them is there and takes no text as it is
tarchive._names() { tarchive._outs "${1-}" ${2:+"${__TAR_ARRAYS[@]}"}; }
# _outs P SUFFIX... — the same of the arrays P_SUFFIX ...
tarchive._outs() {
    local __tar_a
    kk._outName "${1:-0}" __tar_ __TAR_ || return 2
    for __tar_a in "${@:2}"; do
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
    tarchive._words "$1" list || return 1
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
    tarchive._words "$1" list || return 1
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
# _isFolder NAME — REPLY = the index of the folder NAME in the caller's __tar_n and __tar_t; rc 1: REPLY = the reason
tarchive._isFolder() {
    local __tar_p
    tarchive._up "$1"
    tarchive._at "$__tar_p" "$1"
    [ "${__tar_n[REPLY]-}" = "$1" ] && [[ ${__tar_t[REPLY]} == d ]] || { REPLY='no folder of this archive'; return 1; }
}
# _folder PREFIX DIR OUT
tarchive._folder() {
    local __tar_p __tar_s __tar_e __tar_v
    tarchive._names "$1" && tarchive._names "$3" write && [[ $1 != "$3" ]] || return 2
    local -n __tar_n=${1}_name __tar_t=${1}_kind
    [[ ${__tar_n@a} == *a* ]] || return 2
    if [[ -n $2 ]]; then tarchive._isFolder "$2" || return 1; fi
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

# ---- unpacking --------------------------------------------------------------
# _entries PREFIX — rc 2: it does not name the arrays of a listing, all of one length
tarchive._entries() {
    local __tar_a
    tarchive._names "$1" && tarchive._isList "${1}_name" || return 2
    local -n __tar_r=${1}_name
    for __tar_a in "${__TAR_ARRAYS[@]}"; do
        local -n __tar_y=${1}_$__tar_a
        (( ${#__tar_y[@]} == ${#__tar_r[@]} )) || return 2
    done
}
# _isList NAME — rc 1: it is no indexed array. (An empty one tells its kind but on bash 5.1: there
# any variable without a value passes)
tarchive._isList() {
    local -n __tar_r=$1
    local __tar_y=${__tar_r@a}${__tar_r[*]@a}
    if [[ -z $__tar_y ]] && (( ! ${#__tar_r[@]} )); then declare -p "$1" >/dev/null 2>&1; return; fi
    [[ $__tar_y == *a* && $__tar_y != *A* ]]
}
# _index NAME N — the caller's __tar_s = what is in the array NAME; rc 2: not all of it are indexes below N
tarchive._index() {
    kk._outName "$1" __tar_ __TAR_ && tarchive._isList "$1" || return 2
    local -n __tar_r=$1
    __tar_s=("${__tar_r[@]}")
    tarchive._indexed "$2"
}
# _indexed N — rc 2: not all of the caller's __tar_s are indexes below N
tarchive._indexed() {
    local __tar_x
    for __tar_x in "${__tar_s[@]}"; do
        [[ -n $__tar_x && $__tar_x != *[!0123456789]* && ( $__tar_x == 0 || $__tar_x != 0* ) && ${#__tar_x} -lt 10 ]] || return 2
        (( __tar_x < $1 )) || return 2
    done
}

# _pick PREFIX KIND SEL P — the letters: README. What is below a folder stands behind it, so whether an
# entry is asked for is known from the folder it is in; whether something of a folder is taken, only
# after all of them. In the hashes a name has a / in front
tarchive._pick() {
    local __tar_i __tar_k __tar_x __tar_p __tar_y __tar_c='' __tar_in='' __tar_tar='' __tar_hard=''
    local -a __tar_s __tar_own=() __tar_go=() __tar_no=() __tar_help=() __tar_dirs=() __tar_doubt=() __tar_links=() __tar_need=()
    # __tar_over: what an unsafe entry is directly below, but in a tar
    # __tar_ix: a name's index. __tar_deep: what is in it is asked for. __tar_full: a folder with something in it, 1 when
    # some of that is taken
    local -A __tar_ix=() __tar_deep=() __tar_full=() __tar_over=()
    [[ -n $2 && -n ${__TAR_DRIVERS[$2]+x} ]] && tarchive._entries "$1" && tarchive._outs "$4" take skip why help || return 2
    local -n __tar_n=${1}_name __tar_t=${1}_kind __tar_z=${1}_size __tar_l=${1}_link __tar_g=${1}_flag
    tarchive._index "$3" "${#__tar_n[@]}" || return 2
    # (tar can be asked for a folder alone; the others would unpack all that is in it)
    if [[ ${__TAR_DRIVERS[$2]} == TTarDriver ]]; then __tar_tar=1; fi
    if [[ ${__tar_g[*]} == *h* ]]; then __tar_hard=1; fi
    for __tar_i in "${__tar_s[@]}"; do __tar_own[__tar_i]=1; done
    # (what is below a file or a link is unsafe, and 7-Zip would unpack it with that)
    if [[ -z $__tar_tar && ${__tar_g[*]} == *u* ]]; then
        for __tar_i in "${!__tar_g[@]}"; do
            if [[ ${__tar_g[__tar_i]} == *u* ]]; then tarchive._up "${__tar_n[__tar_i]}"; __tar_over["/$__tar_p"]=1; fi
        done
    fi

    for __tar_i in "${!__tar_n[@]}"; do
        __tar_x=${__tar_n[__tar_i]}
        if [[ -n $__tar_hard ]]; then __tar_ix["/$__tar_x"]=$__tar_i; fi
        # (_up, without a call per entry)
        case $__tar_x in
            /) __tar_p='' ;;
            */*) __tar_p=${__tar_x%/*}; __tar_p=${__tar_p:-/} ;;
            *) __tar_p='' ;;
        esac
        if [[ $__tar_p != "$__tar_c" ]]; then
            __tar_c=$__tar_p __tar_in=${__tar_deep["/$__tar_p"]-}
            if [[ -n $__tar_in ]]; then __tar_full["/$__tar_c"]=0; fi
        fi
        if [[ -z $__tar_in${__tar_own[__tar_i]-} ]]; then continue; fi
        # (inside, a link or a file too: what a hostile archive has below one)
        if [[ -n $__tar_in || ${__tar_t[__tar_i]} == d ]]; then __tar_deep["/$__tar_x"]=1; fi
        case ${__tar_g[__tar_i]} in *u*) __tar_y=u ;; *e*) __tar_y=e ;; *n*) __tar_y=n ;; *) __tar_y='' ;; esac
        if [[ ${__tar_t[__tar_i]} == d && $__tar_y != u ]]; then
            __tar_dirs+=("$__tar_i") __tar_doubt+=("$__tar_y") __tar_go[__tar_i]=1
        elif [[ -n $__tar_y ]]; then __tar_no[__tar_i]=$__tar_y
        elif [[ -n ${__tar_over["/$__tar_x"]-} ]]; then __tar_no[__tar_i]=b
        elif [[ ${__tar_g[__tar_i]} == *h* ]]; then __tar_links+=("$__tar_i")
        elif [[ ${__tar_t[__tar_i]} == o ]]; then __tar_no[__tar_i]=o
        else __tar_go[__tar_i]=1 __tar_full["/$__tar_c"]=1; fi
    done
    for __tar_i in "${__tar_links[@]}"; do tarchive._first "$__tar_i"; done
    for __tar_i in "${!__tar_need[@]}"; do
        if [[ -z ${__tar_go[__tar_i]-} ]]; then __tar_help+=("$__tar_i"); fi
    done
    # the folders, what is inside before its folder
    for (( __tar_k = ${#__tar_dirs[@]} - 1; __tar_k >= 0; __tar_k-- )); do
        __tar_i=${__tar_dirs[__tar_k]}
        __tar_x=${__tar_n[__tar_i]} __tar_y=${__tar_doubt[__tar_k]}
        case ${__tar_full["/$__tar_x"]-} in
            1) __tar_y='' ;;
            0) if [[ -z $__tar_tar || ${__tar_g[__tar_i]} == *v* ]]; then __tar_y=${__tar_y:-b}; fi ;;
        esac
        if [[ -n $__tar_y ]]; then unset -v '__tar_go[__tar_i]'; __tar_no[__tar_i]=$__tar_y; continue; fi
        tarchive._up "$__tar_x"
        __tar_full["/$__tar_p"]=1
    done
    local -n __tar_r=${4}_take; __tar_r=("${!__tar_go[@]}")
    local -n __tar_r=${4}_skip; __tar_r=("${!__tar_no[@]}")
    local -n __tar_r=${4}_why;  __tar_r=("${__tar_no[@]}")
    local -n __tar_r=${4}_help; __tar_r=("${__tar_help[@]}")
    REPLY=${#__tar_go[@]}
}
# _first I — the hard link I of _pick: taken, with the names it leads to noted in __tar_need, or not.
# A first name may be a hard link itself, in a hostile archive in a ring
tarchive._first() {
    local __tar_j=$1 __tar_k
    local -a __tar_a=()
    for (( __tar_k = 0; __tar_k < 16; __tar_k++ )); do
        # (in a tar the size is that of a first name in front of it; tar finds no other)
        if [[ -n $__tar_tar && -z ${__tar_z[__tar_j]} ]]; then break; fi
        __tar_j=${__tar_ix["/${__tar_l[__tar_j]}"]-}
        if [[ -z $__tar_j || ${__tar_t[__tar_j]} != f || ${__tar_g[__tar_j]} == *[uen]* || -n ${__tar_over["/${__tar_n[__tar_j]}"]-} ]]; then break; fi
        __tar_a+=("$__tar_j")
        if [[ ${__tar_g[__tar_j]} == *h* ]]; then continue; fi
        for __tar_j in "${__tar_a[@]}"; do __tar_need[__tar_j]=1; done
        tarchive._up "${__tar_n[$1]}"
        __tar_go[$1]=1 __tar_full["/$__tar_p"]=1
        return
    done
    __tar_no[$1]=h
}

# _extractJob FILE PREFIX P DIR LISTS WORDS
tarchive._extractJob() {
    local __tar_d __tar_f __tar_i
    local -a __tar_s __tar_t __tar_w
    tarchive._entries "$2" && tarchive._names "$3" && kk._outName "$6" __tar_ __TAR_ && tarchive._plain "$6" || return 2
    local -n __tar_n=${2}_name __tar_q=${2}_raw __tar_g=${2}_flag __tar_h=${2}_kind
    tarchive._index "${3}_take" "${#__tar_n[@]}" || return 2
    __tar_t=("${__tar_s[@]}")
    tarchive._index "${3}_help" "${#__tar_n[@]}" || return 2
    __tar_t+=("${__tar_s[@]}")
    # (pick takes none of these)
    for __tar_i in "${__tar_t[@]}"; do if [[ ${__tar_g[__tar_i]} == *u* ]]; then return 2; fi; done
    tarchive._path "$4" || return 2
    __tar_d=$REPLY
    tarchive._path "$5" || return 2
    __tar_f=${REPLY%/}
    REPLY='the folder to unpack into is not there or not empty'
    [[ -d $__tar_d && -r $__tar_d && -x $__tar_d ]] && tarchive._empty "$__tar_d" || return 1
    # (nothing is in the one, so the other is not in it)
    REPLY='no folder of its own for the list of names'
    [[ -d $__tar_f/ && ! $__tar_f/ -ef $__tar_d ]] || return 1
    tarchive._newList || return 1
    tarchive._words "$1" extract "$__tar_d" "$__tar_f" || return 1
    local -n __tar_r=$6
    __tar_r=("${__tar_w[@]}")
}
# _empty DIR — rc 0: nothing is in it. (A subshell, for the options)
tarchive._empty() (
    unset -v GLOBIGNORE
    set +f
    shopt -u failglob
    shopt -s nullglob dotglob
    set -- "$1"/*
    (( $# == 0 ))
)

# _asked — the caller's __tar_x = those of its __tar_t that a tool is asked for that unpacks a folder with all
# that is in it: no folder of which something else is asked for; it comes with that. rc 1: REPLY = the reason
tarchive._asked() {
    local __tar_i
    local -A __tar_in=()
    for __tar_i in "${__tar_t[@]}"; do
        if [[ ${__tar_n[__tar_i]} == */* ]]; then __tar_in["/${__tar_n[__tar_i]%/*}"]=1; fi
    done
    for __tar_i in "${__tar_t[@]}"; do
        if [[ -z ${__tar_in["/${__tar_n[__tar_i]}"]-} ]]; then __tar_x+=("$__tar_i"); fi
    done
    REPLY='nothing to unpack'
    (( ${#__tar_x[@]} ))
}

# _testJob FILE WORDS
tarchive._testJob() {
    local -a __tar_w
    kk._outName "$2" __tar_ __TAR_ && tarchive._plain "$2" || return 2
    tarchive._words "$1" test || return 1
    local -n __tar_r=$2
    __tar_r=("${__tar_w[@]}")
}

# _folded PREFIX P — for _manifest, where the file system takes `A` and `a` for one name: the caller's __tar_f[k] = 1
# for each item k that may hold what is another entry's: a name in it, over it, or that a hard link of it leads to,
# is that of another entry too. (Two folders are none the worse; of two in one item the comparison misses one)
tarchive._folded() {
    local __tar_i __tar_j __tar_k __tar_x __tar_y
    local -a __tar_e __tar_m=() __tar_v __tar_o
    # __tar_first: the first one of a name; __tar_two: names that two have, 2 when not both are of one item
    local -A __tar_first=() __tar_two=() __tar_up=()
    local -n __tar_l=${1}_link
    # the names: of take, of help, of the folders over SEL and help; __tar_o their kinds
    __tar_e=("${__tar_s[@]}") __tar_o=("${__tar_mk[@]}")
    tarchive._index "${2}_help" "${#__tar_n[@]}" || return 1
    __tar_e+=("${__tar_s[@]}") __tar_o+=("${__tar_s[@]/*/f}")
    for __tar_i in "${__tar_e[@]}"; do __tar_m+=("${__tar_n[__tar_i]}"); done
    for __tar_i in "${!__tar_own[@]}" "${__tar_s[@]}"; do
        __tar_x=${__tar_n[__tar_i]}
        while [[ $__tar_x == */* ]]; do
            __tar_x=${__tar_x%/*}
            if [[ -n ${__tar_up["/$__tar_x"]-} ]]; then break; fi
            __tar_up["/$__tar_x"]=1 __tar_m+=("$__tar_x")
        done
    done
    __tar_v=("${__tar_m[@],,}")
    if [[ "${__tar_v[*]}" == "${__tar_m[*]}" ]]; then return 0; fi
    for __tar_i in "${!__tar_v[@]}"; do
        __tar_x=/${__tar_v[__tar_i]}
        __tar_j=${__tar_first["$__tar_x"]-}
        if [[ -z $__tar_j ]]; then __tar_first["$__tar_x"]=$__tar_i
        elif [[ ${__tar_m[__tar_i]} == "${__tar_m[__tar_j]}" || ${__tar_o[__tar_i]-d}${__tar_o[__tar_j]-d} == dd ]]; then continue
        elif [[ -n ${__tar_mi[__tar_i]-} && ${__tar_mi[__tar_i]} == "${__tar_mi[__tar_j]-}" ]]; then : "${__tar_two["$__tar_x"]:=1}"
        else __tar_two["$__tar_x"]=2; fi
    done
    if (( ! ${#__tar_two[@]} )); then return 0; fi
    for __tar_i in "${!__tar_own[@]}"; do
        __tar_x=/${__tar_n[__tar_i]}
        if tarchive._two "${__tar_x%/*}"; then __tar_f[__tar_own[__tar_i]]=1; fi
    done
    for __tar_i in "${!__tar_mi[@]}"; do
        if [[ -n ${__tar_f[__tar_mi[__tar_i]]-} ]]; then continue; fi
        __tar_y=${__tar_two["/${__tar_v[__tar_i]}"]-} __tar_j=$__tar_i
        # (`pick` takes no longer chain)
        for (( __tar_k = 0; __tar_k < 17; __tar_k++ )); do
            if [[ $__tar_y == 2 || -z ${__tar_e[__tar_j]-} || ${__tar_g[__tar_e[__tar_j]]} != *h* ]]; then break; fi
            __tar_x=/${__tar_l[__tar_e[__tar_j]]}
            if tarchive._two "$__tar_x"; then __tar_y=2; fi
            __tar_j=${__tar_first["${__tar_x,,}"]-${#__tar_e[@]}}
        done
        if [[ $__tar_y == 2 ]]; then __tar_f[__tar_mi[__tar_i]]=1; fi
    done
}
# _two /NAME — rc 0: it, or a folder over it, is in the caller's __tar_two
tarchive._two() {
    local __tar_x=${1,,}
    while [[ -n $__tar_x ]]; do
        if [[ -n ${__tar_two["$__tar_x"]-} ]]; then return 0; fi
        __tar_x=${__tar_x%/*}
    done
    return 1
}

# _manifest PREFIX P SEL ROOT M. (ROOT/NAME are the paths of the source, for ttreecmp: with those of the
# copy each item would be its own copy, and none complete)
tarchive._manifest() {
    local __tar_i __tar_k __tar_x __tar_y __tar_c='' __tar_len __tar_d=$4
    local -a __tar_f=()
    local -a __tar_s __tar_own=() __tar_a=() __tar_mi=() __tar_mp=() __tar_mk=() __tar_mz=()
    # __tar_at: of a folder its item's number and how long that one's name is
    local -A __tar_top=() __tar_at=()
    tarchive._entries "$1" && tarchive._names "$2" && tarchive._outs "$5" r x i p k z && [[ -n $4 ]] || return 2
    while [[ $__tar_d == */ ]]; do __tar_d=${__tar_d%/}; done
    local -n __tar_n=${1}_name __tar_t=${1}_kind __tar_z=${1}_size __tar_g=${1}_flag
    tarchive._index "$3" "${#__tar_n[@]}" || return 2
    for __tar_k in "${!__tar_s[@]}"; do
        __tar_i=${__tar_s[__tar_k]}
        if [[ -n ${__tar_own[__tar_i]-} ]]; then return 2; fi
        __tar_x=${__tar_n[__tar_i]}
        __tar_own[__tar_i]=$__tar_k __tar_top["/$__tar_x"]=1 __tar_a+=("$__tar_d/$__tar_x")
    done
    for __tar_i in "${__tar_s[@]}"; do
        if [[ ${__tar_g[__tar_i]} == *u* ]]; then REPLY='an entry with an unsafe name has no place there'; return 1; fi
        # none in another. (Those of one folder stand together, mostly)
        __tar_x=${__tar_n[__tar_i]}
        if [[ $__tar_x != */* || ${__tar_x%/*} == "$__tar_c" ]]; then continue; fi
        __tar_c=${__tar_x%/*}
        while [[ $__tar_x == */* ]]; do
            __tar_x=${__tar_x%/*}
            if [[ -n ${__tar_top["/$__tar_x"]-} ]]; then return 2; fi
        done
    done
    tarchive._index "${2}_take" "${#__tar_n[@]}" || return 2
    __tar_c=''
    for __tar_i in "${__tar_s[@]}"; do
        __tar_x=${__tar_n[__tar_i]}
        if [[ -n ${__tar_own[__tar_i]-} ]]; then
            __tar_k=${__tar_own[__tar_i]} __tar_len=${#__tar_x} __tar_c=''
        elif [[ $__tar_x != */* ]]; then return 2
        elif [[ ${__tar_x%/*} != "$__tar_c" ]]; then
            __tar_c=${__tar_x%/*}
            __tar_y=${__tar_at["/$__tar_c"]-}
            # (below none of SEL, or in front of its folder: this P was not picked for it)
            if [[ -z $__tar_y ]]; then return 2; fi
            __tar_k=${__tar_y% *} __tar_len=${__tar_y#* }
        fi
        __tar_y=''
        case ${__tar_t[__tar_i]} in
            d) __tar_at["/$__tar_x"]="$__tar_k $__tar_len" ;;
            f) __tar_y=${__tar_z[__tar_i]:-?} ;;
        esac
        __tar_mi+=("$__tar_k") __tar_mp+=("${__tar_x:__tar_len + 1}") __tar_mk+=("${__tar_t[__tar_i]}") __tar_mz+=("$__tar_y")
    done
    local -n __tar_r=${5}_r; __tar_r=("${__tar_a[@]}")
    if (( __TAR_FOLD )); then tarchive._folded "$1" "$2" || return 2; fi
    __tar_a=("${__tar_a[@]/*/}")
    for __tar_k in "${!__tar_f[@]}"; do __tar_a[__tar_k]=error; done
    local -n __tar_r=${5}_x; __tar_r=("${__tar_a[@]}")
    local -n __tar_r=${5}_i; __tar_r=("${__tar_mi[@]}")
    local -n __tar_r=${5}_p; __tar_r=("${__tar_mp[@]}")
    local -n __tar_r=${5}_k; __tar_r=("${__tar_mk[@]}")
    local -n __tar_r=${5}_z; __tar_r=("${__tar_mz[@]}")
    REPLY=${#__tar_mi[@]}
}

# ---- changing: a new archive, or one without some entries ---------------------
# _gone — what goes of the caller's __tar_n (names) and __tar_t (kinds): its __tar_y[i] = 1. These are its __tar_s, indexes,
# with all that is below a folder of them, and what gives way to new entries (its __tar_a and __tar_ak, see _added): the one
# of the same name, and when only one of the two is a folder, all below it too. (A folder over a folder: what is in them
# comes together.) By the order of a listing: a folder before what is in it
tarchive._gone() {
    local __tar_i __tar_k __tar_x __tar_p __tar_c='' __tar_in=''
    local -A __tar_deep=()
    for __tar_i in "${__tar_s[@]}"; do __tar_y[__tar_i]=1; done
    for __tar_i in "${!__tar_n[@]}"; do
        __tar_x=${__tar_n[__tar_i]}
        # (_up, without a call per entry)
        case $__tar_x in
            /) __tar_p='' ;;
            */*) __tar_p=${__tar_x%/*}; __tar_p=${__tar_p:-/} ;;
            *) __tar_p='' ;;
        esac
        if [[ $__tar_p != "$__tar_c" ]]; then __tar_c=$__tar_p __tar_in=${__tar_deep["/$__tar_p"]-}; fi
        if [[ -n $__tar_in ]]; then __tar_y[__tar_i]=1
        elif [[ -z ${__tar_y[__tar_i]-} || ${__tar_t[__tar_i]} != d ]]; then
            __tar_k=${__tar_a["/$__tar_x"]-}
            if [[ -z $__tar_k ]]; then continue; fi
            __tar_y[__tar_i]=1
            case ${__tar_t[__tar_i]}${__tar_ak[__tar_k]} in dd) continue ;; d*|*d) ;; *) continue ;; esac
        fi
        __tar_deep["/$__tar_x"]=1
    done
}
# _goes — the caller's __tar_y as by _gone, its __tar_x = these indexes without folders that have no entry; rc 1: REPLY = the
# hard link that would stay without its data
tarchive._goes() {
    local __tar_i __tar_p
    local -A __tar_u=()
    tarchive._gone
    __tar_x=()
    for __tar_i in "${!__tar_y[@]}"; do
        # (a folder without an entry goes with what is in it)
        if [[ ${__tar_g[__tar_i]} != *v* ]]; then __tar_x+=("$__tar_i") __tar_p=/${__tar_n[__tar_i]}; __tar_p=${__tar_p##*/../}; __tar_p=${__tar_p#/}; __tar_u["/${__tar_p#/}"]=1; fi
    done
    # the data of a hard link are those of its first name. (tar links to the name without what leads out of the folder:
    # `/a` and `a` are one)
    if (( ! ${#__tar_x[@]} )) || [[ ${__tar_g[*]} != *h* ]]; then return 0; fi
    for __tar_i in "${!__tar_n[@]}"; do
        if [[ ${__tar_g[__tar_i]} != *h* || -n ${__tar_y[__tar_i]-} ]]; then continue; fi
        __tar_p=/${__tar_l[__tar_i]}; __tar_p=${__tar_p##*/../}; __tar_p=${__tar_p#/}
        if [[ -n ${__tar_u["/${__tar_p#/}"]-} ]]; then
            REPLY="${__tar_n[__tar_i]} is a hard link to ${__tar_l[__tar_i]}, which has its data"
            REPLY=${REPLY//[[:cntrl:]]/?}
            return 1
        fi
    done
}
# _new OUT LISTS — for a new archive: the caller's __tar_d = OUT, its __tar_f = a new file for names in LISTS;
# rc 2: not absolute; rc 1: REPLY = the reason
tarchive._new() {
    tarchive._path "$1" && [[ $REPLY != */ ]] || return 2
    __tar_d=$REPLY
    tarchive._path "$2" || return 2
    __tar_f=${REPLY%/}
    REPLY='something is there already under the name of the new archive'
    [[ ! -e $__tar_d && ! -L $__tar_d ]] || return 1
    REPLY='the folder for the new archive is not there'
    [[ -d ${__tar_d%/*}/ ]] || return 1
    tarchive._newList
}
# _newList — the caller's __tar_f, a folder, becomes the path of a new file for names in it. (Not over the list of
# an earlier call, whose command may still have to run)
tarchive._newList() {
    local __tar_i=1
    REPLY='no folder of its own for the list of names'
    [[ -d $__tar_f/ ]] || return 1
    while [[ -e $__tar_f/tarchive.$__tar_i || -L $__tar_f/tarchive.$__tar_i ]]; do __tar_i=$(( __tar_i + 1 )); done
    __tar_f=$__tar_f/tarchive.$__tar_i
}
# _within FOLDER DIR — rc 0: FOLDER is one of the caller's __tar_v in DIR, or below one. By what they are and not
# by their names, for a link may lead there; one of __tar_v that is a link is packed as a link
tarchive._within() {
    local __tar_a __tar_b __tar_i
    __tar_a=$(builtin cd -P -- "$1" 2>/dev/null && builtin pwd -P && printf .)
    __tar_a=${__tar_a%$'\n.'}
    while [[ -n $__tar_a && $__tar_a != / ]]; do
        __tar_b=${__tar_a%/*}
        if [[ ${__tar_b:-/} -ef $2 ]]; then
            for __tar_i in "${__tar_v[@]}"; do if [[ $__tar_a -ef $2/$__tar_i && ! -L $2/$__tar_i ]]; then return 0; fi; done
        fi
        __tar_a=$__tar_b
    done
    return 1
}

# _packed DIR NAMES LISTS OUT [INTO] — what is to be packed: the caller's __tar_v = the names, its __tar_p = DIR, and __tar_d and
# __tar_f of _new. rc 2: malformed; rc 1: REPLY = the reason
tarchive._packed() {
    local __tar_i __tar_b
    local -A __tar_u=()
    kk._outName "$2" __tar_ __TAR_ && tarchive._isList "$2" || return 2
    local -n __tar_r=$2
    __tar_v=("${__tar_r[@]}")
    (( ${#__tar_v[@]} )) || return 2
    for __tar_i in "${__tar_v[@]}"; do
        case $__tar_i in ''|.|..|*/*) return 2 ;; *\\*) (( ! __TAR_WIN )) || return 2 ;; esac
        [[ -z ${__tar_u["/$__tar_i"]-} ]] || return 2
        __tar_u["/$__tar_i"]=1
    done
    tarchive._path "$1" || return 2
    __tar_p=$REPLY
    tarchive._new "$4" "$3" || return
    REPLY='the folder to pack from is not there'
    [[ -d $__tar_p/ ]] || return 1
    # (the listing takes it for a drive, and it is unsafe)
    if (( __TAR_WIN )) && [[ -z ${5-} ]]; then
        for __tar_i in "${__tar_v[@]}"; do if [[ $__tar_i == [A-Za-z]:* ]]; then tarchive._differs "$__tar_i" 'it could not be unpacked again under this name on Windows'; return; fi; done
    fi
    REPLY='the new archive would lie in what is packed'
    if tarchive._within "${__tar_d%/*}/" "$__tar_p"; then return 1; fi
    # (or be it: then the name is there as soon as the command runs)
    if [[ ${__tar_d%/*}/ -ef $__tar_p/ ]]; then
        __tar_b=${__tar_d##*/}
        for __tar_i in "${__tar_v[@]}"; do if [[ $__tar_i == "$__tar_b" || $__TAR_FOLD${__tar_i,,} == "1${__tar_b,,}" ]]; then return 1; fi; done
    fi
    REPLY='the list of names would lie in what is packed'
    if tarchive._within "${__tar_f%/*}/" "$__tar_p"; then return 1; fi
}

# _createJob KIND DIR NAMES LISTS OUT WORDS
tarchive._createJob() {
    local __tar_d __tar_f __tar_o __tar_p
    local -a __tar_v __tar_w
    kk._outName "$6" __tar_ __TAR_ && tarchive._plain "$6" || return 2
    tarchive._packed "$2" "$3" "$4" "$5" && tarchive._driver "$1" create || return
    "$__tar_o.createCommand" "$1" "$__tar_p" "$__tar_f" "$__tar_d" || return 1
    local -n __tar_r=$6
    __tar_r=("${__tar_w[@]}")
}

# _deleteJob FILE PREFIX SEL LISTS OUT WORDS
tarchive._deleteJob() {
    local __tar_d __tar_f
    local -a __tar_s __tar_w __tar_x __tar_y=()
    local -A __tar_a=()
    tarchive._entries "$2" && kk._outName "$6" __tar_ __TAR_ && tarchive._plain "$6" || return 2
    local -n __tar_n=${2}_name __tar_t=${2}_kind __tar_g=${2}_flag __tar_l=${2}_link __tar_q=${2}_raw
    tarchive._index "$3" "${#__tar_n[@]}" || return 2
    tarchive._new "$5" "$4" || return
    REPLY='nothing to delete'
    (( ${#__tar_s[@]} )) || return 1
    tarchive._goes && tarchive._words "$1" delete "$__tar_f" "$__tar_d" || return 1
    local -n __tar_r=$6
    __tar_r=("${__tar_w[@]}")
}

# _addJob FILE PREFIX DIR NAMES INTO M LISTS OUT WORDS. What gives way is worked out from M, as _verify does it, and not
# from the disk: what has changed there since is a difference then
tarchive._addJob() {
    local __tar_d __tar_f __tar_i __tar_p
    local -a __tar_s=() __tar_v __tar_w __tar_x __tar_y=()
    local -A __tar_a=()
    tarchive._entries "$2" && kk._outName "$9" __tar_ __TAR_ && tarchive._plain "$9" || return 2
    local -n __tar_n=${2}_name __tar_t=${2}_kind __tar_g=${2}_flag __tar_l=${2}_link __tar_q=${2}_raw
    tarchive._packed "$3" "$4" "$7" "$8" "$5" || return
    tarchive._added "$6" "$5" || return
    local -n __tar_ar=${6}_r __tar_ak=${6}_k
    [[ ${#__tar_ar[@]} == "${#__tar_v[@]}" ]] || return 2
    for __tar_i in "${!__tar_v[@]}"; do [[ ${__tar_ar[__tar_i]##*/} == "${__tar_v[__tar_i]}" ]] || return 2; done
    if [[ -n $5 ]]; then
        tarchive._isFolder "$5" || return 1
        case ${__tar_g[REPLY]} in
            *u*) REPLY='nothing is put into a folder with an unsafe name'; return 1 ;;
            *w*) tarchive._differs "$5" 'an earlier entry of this name is no folder, nothing is unpacked below it'; return ;;
        esac
    fi
    tarchive._goes || return 1
    if (( __TAR_FOLD )); then tarchive._below || return 1; fi
    tarchive._words "$1" add "$__tar_f" "$__tar_d" "$__tar_p" "$5" || return 1
    local -n __tar_r=$9
    __tar_r=("${__tar_w[@]}")
}
# _below — for _addJob, where `A` and `a` are one name: rc 1: REPLY = an entry that would be unsafe in the new archive, for
# what comes together in it: below something that is no folder (or was one by an earlier entry). In __tar_low: these, /NAME in
# small letters
tarchive._below() {
    local __tar_i __tar_x __tar_c=''
    local -A __tar_low=()
    # (the index as a value: bash 5.1 would expand the name in ${a[b["$x"]]} once more)
    for __tar_x in "${!__tar_a[@]}"; do if [[ ${__tar_ak[${__tar_a["$__tar_x"]}]} != d ]]; then __tar_low["${__tar_x,,}"]=$__tar_x; fi; done
    for __tar_i in "${!__tar_n[@]}"; do
        __tar_x=/${__tar_n[__tar_i]}
        if [[ -n ${__tar_y[__tar_i]-} || ${__tar_g[__tar_i]} == *u* || ${__tar_x%/*} == "$__tar_c" ]]; then continue; fi
        __tar_c=${__tar_x%/*}
        tarchive._over "$__tar_x" || return
    done
    for __tar_i in "${!__tar_n[@]}"; do
        if [[ -z ${__tar_y[__tar_i]-} && ${__tar_t[__tar_i]}${__tar_g[__tar_i]} != d*([!w]) ]]; then __tar_x=/${__tar_n[__tar_i]}; __tar_low["${__tar_x,,}"]=$__tar_x; fi
    done
    for __tar_x in "${!__tar_a[@]}"; do tarchive._over "$__tar_x" || return; done
}
# _over /NAME — rc 1: the folder it is in is in the caller's __tar_low
tarchive._over() {
    local __tar_p=${1%/*}
    __tar_p=${__tar_p:+${__tar_low["${__tar_p,,}"]-}}
    [[ -z $__tar_p ]] || tarchive._differs "$1" "it would be below ${__tar_p#/}, which is no folder"
}

# _moved I NAME — the entry I of the caller's __tar_n ... gets the name NAME: its __tar_y[i] = 1 for this and all that
# is below it, its __tar_raw = the name of I as 7-Zip has it. rc 1: REPLY = why it cannot; rc 2: no such index
tarchive._moved() {
    local __tar_i __tar_x __tar_o __tar_c
    local -a __tar_z=() __tar_s
    local -A __tar_low=()
    __tar_s=("$1")
    tarchive._indexed "${#__tar_n[@]}" || return 2
    __tar_o=${__tar_n[$1]} __tar_c='7-Zip cannot be asked for it by its name'
    case /$2/ in *//*|*/./*|*/../*) tarchive._differs "/$2" 'this is no name for an entry'; return ;; esac
    if (( __TAR_WIN )) && [[ $2 == *\\* || $2 == [A-Za-z]:* ]]; then tarchive._differs "/$2" 'it could not be unpacked again under this name on Windows'; return; fi
    case $2 in
        "$__tar_o") tarchive._differs "/$2" 'it has this name already'; return ;;
        "$__tar_o"/*) tarchive._differs "/$2" 'it would be below itself'; return ;;
    esac
    __tar_raw=${__tar_q[$1]%/}
    if [[ ${__tar_g[$1]} == *v* ]]; then __tar_raw=$__tar_o; if [[ ${__TAR_7Z[how]-} == native ]]; then __tar_raw=${__tar_raw//\//\\}; fi; fi
    if [[ $__tar_o == / ]]; then tarchive._differs "/$__tar_o" "$__tar_c"; return; fi
    for __tar_i in "${!__tar_n[@]}"; do
        __tar_x=${__tar_n[__tar_i]}
        __tar_z+=("/$__tar_x")
        case $__tar_x in
            "$__tar_o"|"$__tar_o"/*)
                __tar_y[__tar_i]=1 __tar_z[__tar_i]=/$2${__tar_x#"$__tar_o"}
                if [[ $__tar_i != "$1" && ${__tar_t[$1]} != d || ${__tar_g[__tar_i]} == *w* ]]; then tarchive._differs "/$__tar_o" 'it is no folder, or was none by an earlier entry, and something is below it'; return; fi
                # (7-Zip gives each the new name in the place of the old one in front: that must be the same for all)
                __tar_x=${__tar_q[__tar_i]//\\//}
                if [[ ${__tar_g[__tar_i]} != *v* && ( ${__tar_g[__tar_i]} == *n* || $__tar_x/ != "${__tar_raw//\\//}"/* ) ]]; then tarchive._differs "/${__tar_n[__tar_i]}" "$__tar_c"; return; fi ;;
            "$2") tarchive._differs "/$2" 'something in the archive has this name'; return ;;
            *) if [[ $2 == "$__tar_x"/* && ${__tar_t[__tar_i]}${__tar_g[__tar_i]} != d*([!w]) ]]; then tarchive._differs "/$2" "it would be below $__tar_x, which is no folder"; return; fi ;;
        esac
    done
    if (( ! __TAR_FOLD )); then return 0; fi
    # (where `A` and `a` are one name: nothing may come below what is no folder in that way)
    for __tar_i in "${!__tar_n[@]}"; do
        if [[ ${__tar_t[__tar_i]}${__tar_g[__tar_i]} != d*([!w]) ]]; then __tar_x=${__tar_z[__tar_i]}; __tar_low["${__tar_x,,}"]=$__tar_x; fi
    done
    for __tar_i in "${!__tar_n[@]}"; do
        if [[ ${__tar_g[__tar_i]} != *u* ]]; then tarchive._over "${__tar_z[__tar_i]}" || return; fi
    done
    # (the folders over it need not be there)
    __tar_x=/$2
    while [[ -n $__tar_x ]]; do tarchive._over "$__tar_x" || return; __tar_x=${__tar_x%/*}; done
}
# _renameJob FILE PREFIX I NAME LISTS OUT WORDS
tarchive._renameJob() {
    local __tar_d __tar_f
    local -a __tar_w __tar_s
    __tar_s=("$3")
    tarchive._entries "$2" && kk._outName "$7" __tar_ __TAR_ && tarchive._plain "$7" || return 2
    local -n __tar_n=${2}_name __tar_t=${2}_kind __tar_g=${2}_flag __tar_q=${2}_raw
    tarchive._indexed "${#__tar_n[@]}" || return 2
    tarchive._new "$6" "$5" || return
    tarchive._words "$1" rename "$__tar_f" "$__tar_d" "$3" "$4" || return 1
    local -n __tar_r=$7
    __tar_r=("${__tar_w[@]}")
}
# _renamed PREFIX KIND I NAME OUT. The order is that of PREFIX: this is for verify, not for tarchive.folder
tarchive._renamed() {
    local __tar_i __tar_k __tar_o __tar_raw __tar_u
    local -a __tar_y=()
    tarchive._entries "$1" && tarchive._names "$5" write && [[ $1 != "$5" ]] || return 2
    local -n __tar_n=${1}_name __tar_t=${1}_kind __tar_g=${1}_flag __tar_q=${1}_raw
    tarchive._driver "$2" rename && tarchive._moved "$3" "$4" || return
    __tar_o=${__tar_n[$3]} __tar_u=${__tar_g[$3]} __tar_k=$4
    if [[ ${__TAR_7Z[how]} == native ]]; then __tar_k=${4//\//\\}; fi
    for __tar_i in "${__TAR_ARRAYS[@]}"; do
        local -n __tar_a=${1}_$__tar_i __tar_b=${5}_$__tar_i
        __tar_b=("${__tar_a[@]}")
    done
    local -n __tar_b=${5}_name __tar_a=${5}_raw __tar_c=${5}_flag __tar_m=${5}_mtime __tar_z=${5}_ld
    __tar_z=("${__tar_z[@]/*/}")
    for __tar_i in "${!__tar_y[@]}"; do
        __tar_b[__tar_i]=$4${__tar_b[__tar_i]#"$__tar_o"}
        # (unsafe for what it was in; it is not there now)
        if [[ $__tar_u == *u* ]]; then __tar_c[__tar_i]=${__tar_c[__tar_i]#u}; fi
        if [[ ${__tar_c[__tar_i]} == *v* ]]; then continue; fi
        __tar_a[__tar_i]=$__tar_k${__tar_a[__tar_i]#"$__tar_raw"}
        if [[ $2 == zip ]]; then tarchive._times "${__tar_m[__tar_i]}"; __tar_m[__tar_i]=$REPLY; fi
    done
    REPLY=${#__tar_y[@]}
}
# _times TIME — REPLY = the times that an entry of a zip with this one may have when it was renamed, for _verify. 7-Zip up to 21.07
# and p7zip make a time of DOS of it: 2 seconds a step, rounded up. Those from 23.01 on write one of NTFS, and make it of a
# time of DOS with the offset that the zone has today: that for Windows with the one of Windows. (Between the two: not known)
# TIME may be empty, when the time of DOS is 0 and no day: all write that of the first moment of 1980 then, with none of NTFS, so
# it is read by the zone of this shell. (The blank in front: none is right, too)
tarchive._times() {
    local __tar_x
    REPLY=$1
    if [[ -z $1 ]]; then
        if [[ -n ${__TAR_7Z[time]} ]]; then tarchive._offset 315532800; REPLY=" $(( 315532800 - REPLY ))"; fi
        return
    fi
    case ${__TAR_7Z[time]} in
        second) if (( $1 % 2 )); then REPLY+=" $(( $1 + 1 ))"; fi ;;
        zone)
            if [[ ${__TAR_7Z[how]} != native ]]; then printf -v __tar_x '%(%s)T' -1; tarchive._offset "$__tar_x"
            elif [[ -z ${__TAR_7Z[bias]-} ]]; then if ! tarchive._bias; then REPLY=$1; return; fi
            else REPLY=${__TAR_7Z[bias]}; fi
            __tar_x=$REPLY
            tarchive._offset "$1"
            __tar_x=$(( $1 + REPLY - __tar_x )) REPLY=$1
            if (( __tar_x != $1 )); then REPLY+=" $__tar_x"; fi ;;
    esac
}

# _verify OLD GONE NEW ADDED INTO. In the hashes a name has a / in front. __tar_u: of each name that must be there its
# index in OLD, or `+` and that in ADDED. A folder without an entry of its own is there for what is in it: nobody
# asks for it, and it is no difference. The time in OLD may be several (_times), and one of them has to be there
tarchive._verify() {
    local __tar_i __tar_k __tar_x __tar_left=0
    local -a __tar_s=() __tar_y=()
    local -A __tar_u=() __tar_c=() __tar_a=() __tar_h=()
    tarchive._entries "$3" && [[ $5 != */ ]] || return 2
    if [[ -n $4 ]]; then
        tarchive._added "$4" "$5" || return
        local -n __tar_ak=${4}_k __tar_az=${4}_z
    fi
    if [[ -n $1 ]]; then
        tarchive._entries "$1" || return 2
        local -n __tar_n=${1}_name __tar_t=${1}_kind __tar_z=${1}_size __tar_m=${1}_mtime __tar_o=${1}_mode __tar_l=${1}_link __tar_q=${1}_raw __tar_g=${1}_flag
        if [[ -n $2 ]]; then tarchive._index "$2" "${#__tar_n[@]}" || return 2; fi
        tarchive._gone
        for __tar_i in "${!__tar_n[@]}"; do
            __tar_x=/${__tar_n[__tar_i]}
            if [[ -n ${__tar_y[__tar_i]-} ]]; then
                if (( __TAR_FOLD )); then __tar_x=${__tar_x,,}; fi
                __tar_c["$__tar_x"]=1
            elif [[ ${__tar_g[__tar_i]} != *v* ]]; then __tar_u["$__tar_x"]=$__tar_i __tar_left=$(( __tar_left + 1 )); fi
        done
    elif [[ -n $2 ]]; then return 2; fi
    for __tar_x in "${!__tar_a[@]}"; do __tar_u["$__tar_x"]=+${__tar_a["$__tar_x"]} __tar_left=$(( __tar_left + 1 )); done

    local -n __tar_nn=${3}_name __tar_nt=${3}_kind __tar_nz=${3}_size __tar_nm=${3}_mtime __tar_no=${3}_mode __tar_nl=${3}_link __tar_nq=${3}_raw __tar_ng=${3}_flag
    for __tar_i in "${!__tar_nn[@]}"; do
        __tar_x=/${__tar_nn[__tar_i]}
        __tar_k=${__tar_u["$__tar_x"]-}
        case $__tar_k in
            '') if [[ ${__tar_ng[__tar_i]} == *v* ]]; then continue; fi
                tarchive._differs "$__tar_x" 'it should not be there'; return ;;
            +*) __tar_k=${__tar_k#+}
                # (a pipe or a device is `o` in a listing; what else find knows is not in a tar)
                case ${__tar_ng[__tar_i]}/${__tar_ak[__tar_k]}${__tar_nt[__tar_i]} in
                    *v*/*) if ! tarchive._open "$__tar_x"; then tarchive._differs "$__tar_x" 'it is missing'; return; fi ;;
                    *u*/*) tarchive._differs "$__tar_x" 'it could not be unpacked again: its name is unsafe here'; return ;;
                    *t*/*) tarchive._differs "$__tar_x" 'it is there more than once'; return ;;
                    *x*/ll) tarchive._differs "$__tar_x" '7-Zip has not kept where this link leads'; return ;;
                    */ff) if [[ -z ${__tar_az[__tar_k]} || ${__tar_az[__tar_k]} != "${__tar_nz[__tar_i]}" ]]; then tarchive._differs "$__tar_x" 'another size'; return; fi ;;
                    */dd|*/ll|*/[pbc]o) ;;
                    *) tarchive._differs "$__tar_x" 'another kind'; return ;;
                esac ;;
            *)  if [[ ${__tar_t[__tar_k]} != "${__tar_nt[__tar_i]}" ]]; then __tar_k='another kind'
                elif [[ ${__tar_z[__tar_k]} != "${__tar_nz[__tar_i]}" ]]; then __tar_k='another size'
                elif [[ " ${__tar_m[__tar_k]} " != *" ${__tar_nm[__tar_i]} "* ]]; then __tar_k='another time'
                elif [[ ${__tar_o[__tar_k]} != "${__tar_no[__tar_i]}" ]]; then __tar_k='another mode'
                elif [[ ${__tar_l[__tar_k]} != "${__tar_nl[__tar_i]}" ]]; then __tar_k='another target of the link'
                elif [[ ${__tar_q[__tar_k]} != "${__tar_nq[__tar_i]}" ]]; then __tar_k='another spelling of the name'
                # (what was unsafe for being below a file or a link is not, when that is gone)
                elif [[ ${__tar_g[__tar_k]} == "${__tar_ng[__tar_i]}" ]] || { [[ ${__tar_g[__tar_k]} == "u${__tar_ng[__tar_i]}" ]] && tarchive._freed "$__tar_x"; }; then __tar_k=''
                elif [[ ${__tar_g[__tar_k]} != *t* && ${__tar_ng[__tar_i]} == *t* ]]; then __tar_k='it is there more than once'
                else __tar_k='another flag'; fi
                if [[ -n $__tar_k ]]; then tarchive._differs "$__tar_x" "$__tar_k"; return; fi ;;
        esac
        __tar_u["$__tar_x"]='' __tar_left=$(( __tar_left - 1 ))
    done
    if (( __tar_left )); then
        for __tar_x in "${!__tar_u[@]}"; do if [[ -n ${__tar_u["$__tar_x"]} ]]; then break; fi; done
        tarchive._differs "$__tar_x" "it is missing, $__tar_left in all"
        return
    fi
    REPLY=${#__tar_nn[@]}
}
# _differs /NAME WHAT — rc 1, REPLY = both in one line
tarchive._differs() { REPLY="${1#/}: $2"; REPLY=${REPLY//[[:cntrl:]]/?}; return 1; }
# _open /NAME — for an added folder without an entry of its own in the new archive: rc 0: it had none in OLD, and below it are
# two folders that came together, of OLD and of what was added. 7-Zip was not asked for it as a whole then (_7zPieces), and
# what is lost is the time and the mode of this folder. (The caller's __tar_h, filled by the first call: `v` a folder of OLD without an
# entry, `w` such two are below it)
tarchive._open() {
    local __tar_i __tar_x
    if (( ! ${#__tar_h[@]} )); then
        __tar_h[/]=1
        for __tar_i in "${!__tar_n[@]}"; do
            if [[ ${__tar_t[__tar_i]} != d ]]; then continue; fi
            __tar_x=/${__tar_n[__tar_i]}
            if [[ ${__tar_g[__tar_i]} == *v* ]]; then __tar_h["v$__tar_x"]=1; continue; fi
            __tar_i=${__tar_a["$__tar_x"]-}
            if [[ -z $__tar_i || ${__tar_ak[__tar_i]} != d ]]; then continue; fi
            while __tar_x=${__tar_x%/*}; [[ -n $__tar_x && -z ${__tar_h["w$__tar_x"]-} ]]; do __tar_h["w$__tar_x"]=1; done
        done
    fi
    [[ -n ${__tar_h["v$1"]-} && -n ${__tar_h["w$1"]-} ]]
}
# _freed /NAME — rc 0: something over it is in the caller's __tar_c, the names that are gone
tarchive._freed() {
    local __tar_x=${1%/*}
    if (( __TAR_FOLD )); then __tar_x=${__tar_x,,}; fi
    while [[ -n $__tar_x ]]; do
        if [[ -n ${__tar_c["$__tar_x"]-} ]]; then return 0; fi
        __tar_x=${__tar_x%/*}
    done
    return 1
}
# _added M INTO — the entries of the manifest M (kcl/ttreecmp) below INTO: the caller's __tar_a[/NAME] = the index in M.
# rc 2: it is no manifest; rc 1: REPLY = why it cannot be compared
tarchive._added() {
    local __tar_i __tar_k __tar_x
    local -a __tar_s __tar_h=()
    kk._outName "$1" __tar_ __TAR_ || return 2
    for __tar_i in r x i p k z; do tarchive._isList "${1}_$__tar_i" || return 2; done
    local -n __tar_r=${1}_r __tar_e=${1}_x __tar_p=${1}_p __tar_mk=${1}_k __tar_mz=${1}_z
    tarchive._index "${1}_i" "${#__tar_r[@]}" || return 2
    [[ ${#__tar_e[@]} == "${#__tar_r[@]}" && ${#__tar_p[@]}/${#__tar_mk[@]}/${#__tar_mz[@]} == "${#__tar_s[@]}/${#__tar_s[@]}/${#__tar_s[@]}" ]] || return 2
    for __tar_i in "${!__tar_s[@]}"; do
        __tar_k=${__tar_s[__tar_i]}
        __tar_x=/${2:+$2/}${__tar_r[__tar_k]##*/}${__tar_p[__tar_i]:+/${__tar_p[__tar_i]}}
        if [[ -z ${__tar_p[__tar_i]} ]]; then __tar_h[__tar_k]=1; fi
        if [[ -n ${__tar_a["$__tar_x"]-} ]]; then tarchive._differs "$__tar_x" 'two of the sources have this name'; return; fi
        __tar_a["$__tar_x"]=$__tar_i
    done
    for __tar_k in "${!__tar_r[@]}"; do
        if [[ -z ${__tar_h[__tar_k]-} || -n ${__tar_e[__tar_k]} ]]; then tarchive._differs "/${__tar_r[__tar_k]##*/}" 'this source is not there or was not read whole'; return; fi
    done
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
# The list holds names as they are (--null, --no-unquote), a folder does not stand for what is in it
# (--no-recursion), nor is one a pattern (--no-wildcards, before -T; Fedora's tar has patterns as the default for
# -x, so say it for --delete too), and no set-uid bit or owner comes out of an archive. What is in a folder without the
# right to write must get there first (--delay-directory-restore). No remark per entry on a time to come or on
# a header that only another system has.
# The runtimes of Windows: MSYS2's would write a copy where it cannot make a link, or of a file outside
TTarDriver.extractCommand() {
    local RESULT __tar_i
    local -a __tar_x=() __tar_e=()
    for __tar_i in "${__tar_t[@]}"; do
        if [[ ${__tar_g[__tar_i]} != *v* ]]; then __tar_x+=("${__tar_q[__tar_i]}"); fi
    done
    # (an empty list would stand for the whole archive)
    REPLY='nothing to unpack'
    (( ${#__tar_x[@]} )) || return 1
    ktool.gnu tar || return 1
    REPLY='the list of the names cannot be written'
    { printf '%s\0' "${__tar_x[@]}" > "$4"; } 2>/dev/null || return 1
    if (( __TAR_WIN )); then __tar_e+=(MSYS=winsymlinks:nativestrict CYGWIN=winsymlinks:native); fi
    __tar_w=(env LC_ALL=C "${__tar_e[@]}" sh -c "$__TAR_SH_RUN" sh "${__TAR_PROG[$1]-}" "$2" "$RESULT" -x -v --force-local --quoting-style=escape
        --no-same-owner --no-same-permissions --delay-directory-restore --warning=no-timestamp
        --warning=no-unknown-keyword --no-recursion --no-wildcards --null --no-unquote --verbatim-files-from
        -C "$3" -T "$4")
    REPLY=${#__tar_x[@]}
}
# (--no-seek: the data of the files are read too, not passed over)
TTarDriver.testCommand() {
    local RESULT
    ktool.gnu tar || return 1
    __tar_w=(env LC_ALL=C sh -c "$__TAR_SH_TEST" sh "$__TAR_AWK_TEST" "${__TAR_PROG[$1]-}" "$2"
        "$RESULT" --force-local --no-seek --quoting-style=escape -P -tR)
    REPLY=${#__tar_w[@]}
}

# The names as in extractCommand; a folder stands for all that is in it here. -v: a line per name. The format of GNU
# has names of any length and bytes, and no parts of a second
TTarDriver.createCommand() {
    local RESULT
    local -a __tar_e
    ktool.gnu tar && tarchive._tarNew "$2" "$3" '' || return 1
    __tar_w=(env LC_ALL=C sh -c "$__TAR_SH_NEW" sh "$__TAR_AWK_NEW" "${__TAR_PROG[$1]-}" "$4" "$RESULT" "${__tar_e[@]}")
    REPLY=${#__tar_v[@]}
}
# _tarNew DIR LIST INTO — the caller's __tar_e = the arguments of tar that pack its __tar_v, names in DIR, into the folder
# INTO; they are in the file LIST then. (S: what a link leads to stays; a hard link's first name is one of the entries.
# -P: on Windows tar would take the `c:` of a name `c:x` for a drive; a name in DIR has nothing else that it would drop)
tarchive._tarNew() {
    local __tar_i=$3
    REPLY='the list of the names cannot be written'
    { printf '%s\0' "${__tar_v[@]}" > "$2"; } 2>/dev/null || return 1
    __tar_i=${__tar_i//'\'/'\\'}; __tar_i=${__tar_i//'&'/'\&'}; __tar_i=${__tar_i//'|'/'\|'}
    __tar_e=(-c -v --format=gnu --force-local --quoting-style=escape -P --null --no-unquote --verbatim-files-from -C "$1")
    if [[ -n $3 ]]; then __tar_e+=("--transform=s|^|$__tar_i/|S"); fi
    __tar_e+=(-T "$2" -f -)
}
TTarDriver.deleteCommand() {
    local RESULT
    ktool.gnu tar && tarchive._tarCut "$@" || return 1
    REPLY=${#__tar_x[@]}
}
TTarDriver.addCommand() {
    local RESULT __tar_f=${3%/*}
    local -a __tar_e
    ktool.gnu tar && tarchive._tarCut "$1" "$2" "$3" "$4" 1 && tarchive._newList && tarchive._tarNew "$5" "$__tar_f" "$6" || return 1
    __tar_w+=("${__tar_e[@]}")
    REPLY=${#__tar_v[@]}
}
# (can says no)
TTarDriver.renameCommand() { $this.can "$1" rename; }
# _tarCut KIND FILE LIST OUT [1] — the words of __TAR_SH_CUT; 1: something is added. (The list as the awk has the names: _put)
tarchive._tarCut() {
    local __tar_i
    local -a __tar_a=()
    for __tar_i in "${__tar_x[@]}"; do __tar_a+=("${__tar_n[__tar_i]}"); done
    __tar_a=("${__tar_a[@]//$'\a'/$'\a1'}")
    __tar_a=("${__tar_a[@]//$'\b'/$'\a2'}")
    __tar_a=("${__tar_a[@]//$'\t'/$'\a3'}")
    __tar_a=("${__tar_a[@]//$'\n'/$'\a4'}")
    REPLY='the list of the names cannot be written'
    { if (( ${#__tar_a[@]} )); then printf '%s\n' "${__tar_a[@]}"; fi > "$3"; } 2>/dev/null || return 1
    tarchive._awk "BEGIN { add = ${5:-0}; names = ${#__tar_a[@]} }$__TAR_AWK_TEXT" "$__TAR_AWK_MAP"
    __tar_w=(env LC_ALL=C sh -c "$__TAR_SH_CUT" sh "$REPLY" "$__TAR_AWK_NEW" "$3" "${__TAR_PROG[$1]-}" "$2" "$4" "$RESULT")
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
# _7zPath FILE [OPTION] — REPLY = its path for 7-Zip: Windows' own for that of Windows, by this option of cygpath
tarchive._7zPath() {
    REPLY=$1
    if [[ ${__TAR_7Z[how]} != native ]]; then return 0; fi
    REPLY=$(command env LC_ALL=C.UTF-8 cygpath "${2:--m}" -- "$1") && [[ -n $REPLY ]] || { REPLY='no path for Windows'; return 1; }
}
# _toolEnv PROGRAM [VAR=VALUE...] — the caller's __tar_e = the first words of a call of 7-Zip or unzip: a UTF-8
# locale, for p7zip and unzip write names in its characters. On Windows Git-bash may change none of the
# arguments, and no copy is made in place of a link, as in TTarDriver.extractCommand
tarchive._toolEnv() {
    __tar_e=(env LC_ALL=C.UTF-8 "${@:2}")
    if [[ $OSTYPE == darwin* ]]; then __tar_e[1]=LC_ALL=en_US.UTF-8; fi
    if (( __TAR_WIN )); then __tar_e+=(MSYS2_ARG_CONV_EXCL='*' MSYS=winsymlinks:nativestrict CYGWIN=winsymlinks:native); fi
    # (env takes a path with a `=` for one more variable)
    if [[ $1 == *=* ]]; then __tar_e+=(sh -c 'exec "$@"' sh); fi
    __tar_e+=("$1")
}
# _bias — REPLY = what the zone of Windows adds to UTC today; kept in __TAR_7Z[bias]
tarchive._bias() {
    local __tar_b
    __tar_b=$(command env -u TZ date '+%s %Y %j %H %M')
    if [[ $__tar_b != +([0-9])*(\ +([0-9])) ]]; then REPLY='no zone of Windows'; return 1; fi
    tarchive._offset "${__tar_b%% *}" "${__tar_b#* }"
    __TAR_7Z[bias]=$REPLY
}
TSevenZipDriver.listCommand() {
    local __tar_f __tar_b=0 __tar_z='' __tar_u=TZ=UTC0
    local -a __tar_e
    tarchive._7zPath "$2" || return 1
    __tar_f=$REPLY
    if [[ ${__TAR_7Z[how]} == native ]]; then
        # (it goes by the zone of Windows, and by the offset of today for every time)
        __tar_u=''
        tarchive._bias || return 1
        __tar_b=$REPLY
    elif [[ -n ${__TAR_7Z[old]} && $1 == zip ]]; then
        # (it does not say which times are local ones: all are made so)
        __tar_u=''
    fi
    tarchive._toolEnv "${__TAR_7Z[path]}" ${__tar_u:+"$__tar_u"}
    if [[ $1 != 7z ]]; then tarchive._zone; __tar_z=$REPLY; fi
    tarchive._awk "BEGIN { flat = ${__TAR_7Z[flat]} }$__TAR_AWK_7Z"
    __tar_w=(env LC_ALL=C sh -c "$__TAR_SH_7Z" sh "$REPLY" "$__TAR_WIN" "$__tar_z" "${__TAR_7Z[how]}" "$__tar_b" "$__tar_f"
        "${__tar_e[@]}" l -sccUTF-8 -p)
}
# Each name of the list in double quotes: else 7-Zip takes the blanks off its ends. The names as they
# were listed; no patterns (-spd), no other letters (-ssc), no question (-y, -p), a line per name (-bb1), no
# progress (-bsp0)
TSevenZipDriver.extractCommand() {
    local __tar_i __tar_f
    local -a __tar_x=() __tar_y=() __tar_e
    tarchive._asked && tarchive._7zPath "$2" || return 1
    __tar_f=$REPLY
    tarchive._7zPath "$4" || return 1
    for __tar_i in "${__tar_x[@]}"; do __tar_y+=("\"${__tar_q[__tar_i]}\""); done
    tarchive._toolEnv "${__TAR_7Z[path]}"
    __tar_w=(env LC_ALL=C sh -c "$__TAR_SH_TOLD" sh "$__TAR_AWK_TOLD" 7z "$3" /dev/null
        "${__tar_e[@]}" x -spd -ssc -y -p -bb1 -bsp0 -scsUTF-8 -sccUTF-8 "-i@$REPLY" -- "$__tar_f")
    REPLY='the list of the names cannot be written'
    { printf '%s\n' "${__tar_y[@]}" > "$4"; } 2>/dev/null || return 1
    REPLY=${#__tar_x[@]}
}
TSevenZipDriver.testCommand() {
    local -a __tar_e
    tarchive._7zPath "$2" || return 1
    tarchive._toolEnv "${__TAR_7Z[path]}"
    __tar_w=(env LC_ALL=C sh -c "$__TAR_SH_TOLD" sh "$__TAR_AWK_TOLD" 7z / /dev/null
        "${__tar_e[@]}" t -spd -p -bb1 -bsp0 -sccUTF-8 -- "$REPLY")
    REPLY=${#__tar_w[@]}
}
# What is in the way of 7-Zip is refused here on top, and below by the look of the command
TSevenZipDriver.createCommand() {
    local __tar_i
    local -a __tar_s=() __tar_add __tar_move=()
    __tar_add=("${__tar_v[@]}")
    for __tar_i in "${__tar_v[@]}"; do tarchive._7zName "$__tar_i" || return 1; done
    tarchive._7zChange "$1" '' "$3" "$4" "$2" || return 1
    REPLY=${#__tar_v[@]}
}
TSevenZipDriver.deleteCommand() {
    local -a __tar_s=() __tar_add=() __tar_move=()
    tarchive._7zStays && tarchive._7zGoes && tarchive._7zChange "$@" || return 1
    REPLY=${#__tar_x[@]}
}
# Into a folder: 7-Zip has no word for that, so it packs the sources by their long names, from the root, and gives each its
# name in INTO then
TSevenZipDriver.addCommand() {
    local __tar_i __tar_x __tar_b __tar_l=$5 __tar_c='it is neither a file nor a folder nor a link'
    local -a __tar_s=() __tar_add __tar_move=()
    __tar_add=("${__tar_v[@]}")
    # (a folder that a new one comes to stays, for 7-Zip would delete with it all that is in it)
    for __tar_i in "${!__tar_y[@]}"; do
        __tar_x=${__tar_a["/${__tar_n[__tar_i]}"]-}
        if [[ ${__tar_t[__tar_i]} == d && -n $__tar_x && ${__tar_ak[__tar_x]} == d ]]; then unset -v '__tar_y[__tar_i]'; fi
    done
    tarchive._7zStays && tarchive._7zGoes || return 1
    for __tar_i in "${__tar_v[@]}"; do tarchive._7zName "$__tar_i" || return 1; done
    if [[ ${__TAR_7Z[how]} == p7zip ]]; then __tar_c='p7zip packs only files and folders, and no links'; fi
    for __tar_x in "${!__tar_a[@]}"; do
        case ${__tar_ak[${__tar_a["$__tar_x"]}]}${__TAR_7Z[how]} in [df]*|l|lnative) ;; *) tarchive._differs "$__tar_x" "$__tar_c"; return ;; esac
        if [[ -n ${__TAR_7Z[how]} ]]; then tarchive._7zName "${__tar_x##*/}" "$__tar_x" || return 1; fi
    done
    if [[ -n $6 ]]; then
        tarchive._isFolder "$6" || return 1
        if [[ ${__tar_g[REPLY]} == *n* ]]; then tarchive._differs "/$6" '7-Zip cannot be asked for it by its name'; return; fi
        tarchive._7zLong "$5" && tarchive._7zPieces "$6" || return 1
    fi
    tarchive._7zChange "$1" "$2" "$3" "$4" "$__tar_l" || return 1
    REPLY=${#__tar_v[@]}
}
TSevenZipDriver.renameCommand() {
    local __tar_i __tar_x __tar_raw
    local -a __tar_s=() __tar_add=() __tar_move=() __tar_y=()
    tarchive._moved "$5" "$6" || return 1
    __tar_move=("$__tar_raw" "$6")
    # (what p7zip might take for another one: also what is below it)
    for __tar_i in "${!__tar_y[@]}"; do __tar_s+=("${__tar_q[__tar_i]}"); done
    __tar_x=${__tar_s[*]} __tar_s=()
    # (what moves has to be tested, too)
    __tar_y=()
    tarchive._7zStays && tarchive._7zParts "$6" && tarchive._7zChange "$1" "$2" "$3" "$4" '' "$__tar_x" || return 1
    REPLY=1
}
# _7zParts NAME — rc 1: 7-Zip could not pack a file of this name, or be asked for it when it is in the archive; REPLY = the reason. (U+FFFD,
# U+EF80 to U+EFFF, for Windows U+F001 to U+F07F but the slash: what 7-Zip shows for others, so such a name gets the flag n)
tarchive._7zParts() {
    local __tar_x IFS=/
    for __tar_x in $1; do
        tarchive._7zName "$__tar_x" "/$1" || return 1
        case ${__TAR_7Z[how]}/$__tar_x in p7zip/*[*?]*|native/*[.\ ]|*/*$'\357\277\275'*|*/*$'\356'[$'\276\277']*|\
            native/*$'\357\200'[$'\201'-$'\256\260'-$'\277']*|native/*$'\357\201'*) tarchive._differs "/$1" 'this 7-Zip could not be asked for it again by this name'; return ;; esac
    done
}
# _7zStays — rc 1: an entry is encrypted that is not in the caller's __tar_y; REPLY = the reason
tarchive._7zStays() {
    local __tar_i
    for __tar_i in "${!__tar_g[@]}"; do
        if [[ ${__tar_g[__tar_i]} == *e* && -z ${__tar_y[__tar_i]-} ]]; then
            tarchive._differs "/${__tar_n[__tar_i]}" 'it is encrypted and stays, and nobody could test the new archive without its password'
            return
        fi
    done
}
# _7zGoes — the caller's __tar_s = the names that 7-Zip has to delete, for all that is in the caller's __tar_y; rc 1: REPLY = the
# reason. It takes with a folder all that is below it. So nothing is named that goes with an entry over it, by the names
# that 7-Zip has, and what cannot be named may go in that way. The same it does with what is below a file: that may not stay
tarchive._7zGoes() {
    local __tar_i __tar_p __tar_r __tar_k
    local -A __tar_c=() __tar_h=()
    for __tar_i in "${!__tar_y[@]}"; do
        __tar_p=/${__tar_n[__tar_i]} __tar_r=${__tar_q[__tar_i]%/}
        __tar_k=${__tar_c["${__tar_p%/*}/"]-}
        if [[ ${__tar_g[__tar_i]} == *v* ]]; then
            if [[ -n $__tar_k ]]; then __tar_c["$__tar_p/"]=$__tar_k/${__tar_p##*/}; fi
            continue
        fi
        if [[ ${__TAR_7Z[how]} == native ]]; then __tar_r=${__tar_r//\\//}; fi
        if [[ -z $__tar_k || $__tar_r != "$__tar_k"/* ]]; then
            # (`..` and `x/.` in a list stand for all that is in the archive, `./x` and `/x` for nothing)
            if [[ ${__tar_g[__tar_i]} == *n* || $__tar_r == @(|/*) || /$__tar_r/ == */@(.|..)/* ]]; then tarchive._differs "$__tar_p" '7-Zip cannot be asked for it by its name'; return; fi
            __tar_s+=("$__tar_r")
        fi
        if [[ ${__tar_t[__tar_i]} == d ]]; then __tar_c["$__tar_p/"]=$__tar_r; else __tar_h["$__tar_p"]=1; fi
    done
    if (( ! ${#__tar_h[@]} )); then return 0; fi
    # (all such have the flag u)
    for __tar_i in "${!__tar_g[@]}"; do
        if [[ ${__tar_g[__tar_i]} != *u* || -n ${__tar_y[__tar_i]-} ]]; then continue; fi
        __tar_p=/${__tar_n[__tar_i]}
        while [[ $__tar_p == */* ]]; do
            __tar_p=${__tar_p%/*}
            if [[ -n $__tar_p && -n ${__tar_h["$__tar_p"]-} ]]; then tarchive._differs "/${__tar_n[__tar_i]}" "it is below ${__tar_p#/}, which is no folder, and 7-Zip would take it out with that"; return; fi
        done
    done
}
# _7zLong DIR — the caller's __tar_l = the root over DIR for 7-Zip, its __tar_b = the way from there to DIR, with a / at its
# end; rc 1: REPLY = the reason
tarchive._7zLong() {
    local __tar_x IFS=/
    __tar_b=$(builtin cd -P -- "$1" 2>/dev/null && builtin pwd -P && printf .)
    __tar_b=${__tar_b%$'\n.'}
    REPLY='the folder to pack from cannot be entered'
    [[ $__tar_b == /* ]] || return 1
    __tar_l=/
    if [[ ${__TAR_7Z[how]} == native ]]; then
        # (7-Zip packs each name as it is on the disk, whatever letters it was asked for: the short name leads there)
        tarchive._7zPath "$__tar_b" -ms && tarchive._7zPath "$REPLY" -ml || return 1
        # (cygpath puts that in front of a long one)
        __tar_b=${REPLY#//\?/}
        REPLY='7-Zip for Windows needs a folder on a drive to pack from'
        [[ $__tar_b == [A-Za-z]:/* ]] || return 1
        __tar_l=${__tar_b:0:3} __tar_b=${__tar_b:2}
    fi
    for __tar_x in $__tar_b; do if [[ -n $__tar_x ]]; then tarchive._7zName "$__tar_x" "$__tar_b" || return 1; fi; done
    while [[ $__tar_b == /* ]]; do __tar_b=${__tar_b#/}; done
    __tar_b=${__tar_b:+${__tar_b%/}/}
}
# _7zPieces INTO — what is packed by its long name: the caller's __tar_add, and its __tar_move, which brings each into INTO. A
# folder that is in the archive too is not taken as a whole, for then there would be two of it, but each thing in it; the
# same for every folder over that one. rc 1: REPLY = the reason
tarchive._7zPieces() {
    local __tar_i __tar_x __tar_p
    local -A __tar_o=()
    __tar_add=()
    for __tar_i in "${!__tar_n[@]}"; do
        if [[ -n ${__tar_y[__tar_i]-} || ${__tar_g[__tar_i]} == *v* ]]; then continue; fi
        __tar_x=${__tar_n[__tar_i]}
        # (such an entry would be replaced, or go to INTO with the new ones)
        if [[ $__tar_x == "$__tar_b"* ]]; then
            __tar_p=${__tar_x#"$__tar_b"}
            if [[ -n $__tar_p && -n ${__tar_a["/$1/${__tar_p%%/*}"]-} ]]; then tarchive._differs "/$__tar_x" '7-Zip needs this name for a moment, to pack a source'; return; fi
        fi
        __tar_x=/$__tar_x
        if [[ ${__tar_t[__tar_i]} != d ]]; then continue; fi
        while [[ -n ${__tar_a["$__tar_x"]-} && -z ${__tar_o["$__tar_x"]-} ]]; do __tar_o["$__tar_x"]=1 __tar_x=${__tar_x%/*}; done
    done
    for __tar_x in "${!__tar_a[@]}"; do
        __tar_p=${__tar_x%/*}
        if [[ -n ${__tar_o["$__tar_x"]-} || $__tar_p != "/$1" && -z ${__tar_o["$__tar_p"]-} ]]; then continue; fi
        __tar_p=${__tar_x#"/$1/"}
        tarchive._7zName "$__tar_p" || return 1
        __tar_add+=("$__tar_b$__tar_p")
        if [[ $__tar_b != "$1/" ]]; then __tar_move+=("$__tar_b$__tar_p" "$1/$__tar_p"); fi
    done
}
# _7zChange KIND FILE LIST OUT [DIR [NAMES]] — the caller's __tar_w = the words of __TAR_SH_7ZCUT for its __tar_s, __tar_add (names in DIR)
# and __tar_move. NAMES: those that p7zip must not take for others, else __tar_s. rc 1: REPLY = the reason
tarchive._7zChange() {
    local __tar_i __tar_o __tar_z='' __tar_b='' __tar_f=$3 __tar_c='it is neither a file nor a folder nor a link'
    local -a __tar_e __tar_l=() __tar_k=()
    tarchive._7zOut "$4" || return 1
    __tar_o=$REPLY
    if [[ $1 == zip && -n $2 ]]; then
        if [[ ${__TAR_7Z[how]} == p7zip && ${6-"${__tar_s[*]}"} == *[$'\200'-$'\377']* ]]; then __tar_b='BEGIN { far = 1 }'; fi
        __tar_b+=$__TAR_AWK_UTF8$__TAR_AWK_NUM$__TAR_AWK_ODD __tar_z=$__TAR_SH_ZIP
    fi
    for __tar_i in __tar_s __tar_add __tar_move; do
        local -n __tar_h=$__tar_i
        if (( ! ${#__tar_h[@]} )); then __tar_l+=(''); continue; fi
        if [[ -e $__tar_f ]]; then __tar_f=${__tar_f%/*}; tarchive._newList || return 1; fi
        tarchive._7zList "$__tar_f" "${__tar_h[@]}" || return 1
        __tar_l+=("$REPLY")
    done
    if (( ${#__tar_add[@]} )); then
        # (link or not, a pattern, an awk text, the reason: see __TAR_SH_LOOK)
        __tar_k=(l '' '')
        if [[ -n ${__TAR_7Z[how]} ]]; then __tar_k[2]="$__TAR_AWK_UTF8!utf8(\$0)"; fi
        case ${__TAR_7Z[how]} in
            p7zip) __tar_k[0]=f __tar_c='p7zip packs only files and folders that can be read and have a name in UTF-8, and no links' ;;
            # (it would store U+F000 + the code)
            native) __tar_k[1]=$'*[\001-\037"*:<>?|]*' __tar_c+=', or it has a name that Windows cannot have' ;;
        esac
        __tar_k=("$__TAR_SH_LOOK" "${__tar_k[@]}" "$__tar_c" "$5")
    fi
    tarchive._toolEnv "${__TAR_7Z[path]}"
    __tar_w=(env LC_ALL=C sh -c "$__TAR_SH_7ZCUT" sh "-t$1" "$__tar_z" "$__TAR_AWK_NUM$__TAR_AWK_END" "$__tar_b" "$2" "$4" "$__tar_o" "${__tar_l[@]}" "${__tar_k[@]}" "${__tar_e[@]}")
}
# _7zOut OUT — REPLY = its path for 7-Zip, which writes a changed archive beside it first
tarchive._7zOut() {
    REPLY='something is there already where 7-Zip has to write: the name of the new archive and .tmp'
    [[ ! -e $1.tmp && ! -L $1.tmp ]] || return 1
    tarchive._7zPath "$1"
}
# _7zList LIST NAME... — the names into the file LIST; REPLY = its path for 7-Zip
tarchive._7zList() {
    REPLY='the list of the names cannot be written'
    { printf '"%s"\n' "${@:2}" > "$1"; } 2>/dev/null || return 1
    tarchive._7zPath "$1"
}
# _7zName NAME [SHOWN] — rc 1: 7-Zip cannot pack the file NAME under this name; REPLY = the reason, for SHOWN
tarchive._7zName() {
    local __tar_x=$1
    if [[ $1 == *[$'\200'-$'\377']* ]]; then
        # (each character of UTF-8 beyond ASCII one sign)
        __tar_x=${__tar_x//[$'\302'-$'\337'][$'\200'-$'\277']/-}
        __tar_x=${__tar_x//$'\340'[$'\240'-$'\277'][$'\200'-$'\277']/-}
        __tar_x=${__tar_x//$'\355'[$'\200'-$'\237'][$'\200'-$'\277']/-}
        __tar_x=${__tar_x//[$'\341'-$'\354\356\357'][$'\200'-$'\277'][$'\200'-$'\277']/-}
        __tar_x=${__tar_x//$'\360'[$'\220'-$'\277'][$'\200'-$'\277'][$'\200'-$'\277']/-}
        __tar_x=${__tar_x//$'\364'[$'\200'-$'\217'][$'\200'-$'\277'][$'\200'-$'\277']/-}
        __tar_x=${__tar_x//[$'\361'-$'\363'][$'\200'-$'\277'][$'\200'-$'\277'][$'\200'-$'\277']/-}
    fi
    REPLY=''
    if [[ $1 == *[$'\n\r']* ]]; then REPLY='7-Zip takes no name with the end of a line in it'
    elif [[ $__tar_x == *[$'\200'-$'\377']* ]]; then REPLY='7-Zip takes no name that is not UTF-8'
    elif [[ ${__TAR_7Z[flat]} == 1 && $1 == *[$'\360'-$'\364']* ]]; then REPLY='this 7-Zip takes no name with a character beyond U+FFFF'
    # (`aux` is stored as an empty file, and `nul` from nothing; `conin$` is the keyboard, and it waits for ever)
    elif [[ ${__TAR_7Z[how]} == native && ( $1 == *[$'\001'-$'\037'\"*:\<\>?\|]* || ${1,,} == @(aux|con|nul|prn|com[0-9]|lpt[0-9])*(\ )?(.*) || ${1,,} == con@(in|out)\$ ) ]]; then
        REPLY='7-Zip for Windows cannot pack a file of this name'
    fi
    [[ -z $REPLY ]] || tarchive._differs "${2-/$1}" "$REPLY"
}
TUnzipDriver.can() {
    case $2 in
        list) return 0 ;;
        extract|test)
            tarchive._unzip
            return ;;
        *) tarchive._pkg 7-Zip ;;
    esac
    return 1
}
# (can says no to all of these)
TUnzipDriver.createCommand() { $this.can "$1" create; }
TUnzipDriver.deleteCommand() { $this.can "$1" delete; }
TUnzipDriver.addCommand() { $this.can "$1" add; }
TUnzipDriver.renameCommand() { $this.can "$1" rename; }
TUnzipDriver.listCommand() {
    local __tar_z
    tarchive._zone
    __tar_z=$REPLY
    tarchive._awk "$__TAR_AWK_NUM$__TAR_AWK_ZIP"
    __tar_w=(env LC_ALL=C sh -c "$__TAR_SH_ZIP" sh "$__TAR_AWK_NUM$__TAR_AWK_END" "$REPLY" "$__TAR_WIN" "$__tar_z" "$2")
}
# _zipPath FILE — REPLY = its path for unzip. When there is a sign of a pattern anywhere in it Info-ZIP's takes
# the last part, and only that, for one
tarchive._zipPath() {
    local __tar_x=${1##*/}
    REPLY=$1
    if [[ -z ${__TAR_UNZIP[info]} || $1 != *[[*?]* ]]; then return; fi
    __tar_x=${__tar_x//\[/$'\001'}
    __tar_x=${__tar_x//\\/[\\\\]}
    __tar_x=${__tar_x//\*/[*]}
    __tar_x=${__tar_x//\?/[?]}
    REPLY=${1%/*}/${__tar_x//$'\001'/[[]}
}
# A name is a pattern: each sign in it gets a backslash, and a `-` in front is `[-]`, else it would be an
# option. FreeBSD's unzip knows a folder without the / behind it only. As many calls as the names need (xargs).
# -P: any password, so that it never asks for one.
# Each call makes its links at its end, and the next one would write through them: `é/x` through the link `É`, or
# `LONGLI~1/x` through `longlinkname`, where these are one name. So links come behind all others, and the deepest
# first: what is below a name is there before the name can be a link.
# Status 1 of Info-ZIP's is a warning, and xargs would make 123 of it; that of FreeBSD's is any error
TUnzipDriver.extractCommand() {
    local __tar_i __tar_p __tar_k
    local -a __tar_x=() __tar_y=() __tar_e __tar_o=()
    tarchive._asked && tarchive._unzip || return 1
    for __tar_i in "${__tar_x[@]}"; do
        # (a name has at most 4096 bytes)
        __tar_p=${__tar_n[__tar_i]//[!\/]} __tar_k=$(( 4096 - ${#__tar_p} ))
        if [[ ${__tar_h[__tar_i]} == l ]]; then __tar_k=$(( __tar_k + 5000 )); fi
        __tar_o[__tar_k]+=" $__tar_i"
    done
    __tar_k=${__tar_o[*]}
    for __tar_i in $__tar_k; do
        __tar_p=${__tar_q[__tar_i]}
        # (none of these is in take when unzip's own driver has listed it)
        if [[ $__tar_p == *[[:cntrl:]\\]* ]]; then REPLY='the listing is one of 7-Zip, which is not here now: list it again'; return 1; fi
        if [[ -z ${__TAR_UNZIP[info]} ]]; then __tar_p=${__tar_p%/}; fi
        __tar_p=${__tar_p//\[/\\[}; __tar_p=${__tar_p//\]/\\]}; __tar_p=${__tar_p//\*/\\*}; __tar_p=${__tar_p//\?/\\?}
        if [[ $__tar_p == -* ]]; then __tar_p="[-]${__tar_p#-}"; fi
        __tar_y+=("$__tar_p")
    done
    REPLY='the list of the names cannot be written'
    { printf '%s\0' "${__tar_y[@]}" > "$4"; } 2>/dev/null || return 1
    tarchive._zipPath "$2"
    tarchive._toolEnv xargs
    __tar_o=()
    if [[ -n ${__TAR_UNZIP[info]} ]]; then __tar_o=(sh -c '"$@" || { r=$?; [ "$r" = 1 ] || exit "$r"; }' sh); fi
    __tar_w=(env LC_ALL=C sh -c "$__TAR_SH_TOLD" sh "$__TAR_AWK_TOLD" unzip "$3" "$4"
        "${__tar_e[@]}" -0 "${__tar_o[@]}" "${__TAR_UNZIP[path]}" -o -P x "$REPLY")
    REPLY=${#__tar_x[@]}
}
TUnzipDriver.testCommand() {
    local -a __tar_e __tar_x=()
    tarchive._unzip || return 1
    if [[ -z ${__TAR_UNZIP[info]} ]]; then
        $this.listCommand "$@"
        # (its words: env LC_ALL=C sh -c TEXT sh ARG...)
        __tar_x=(sh -c "$__TAR_SH_LISTED" sh "${__tar_w[4]}" "${__tar_w[@]:6}")
    fi
    tarchive._zipPath "$2"
    tarchive._toolEnv "${__TAR_UNZIP[path]}"
    __tar_w=(env LC_ALL=C "${__tar_x[@]}" sh -c "$__TAR_SH_TOLD" sh "$__TAR_AWK_TOLD" "${__TAR_UNZIP[info]:+info}test" / /dev/null "${__tar_e[@]}" -t -P x "$REPLY")
    REPLY=${#__tar_w[@]}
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

# PREFIX KIND SEL P: which of the entries SEL (indexes) and of what is below them can be unpacked
tarchive.pick() {
    if (( $# != 4 )); then tarchive._ret "" 2; return; fi
    tarchive._answer _pick "$@"
}

# FILE PREFIX P DIR LISTS WORDS: WORDS = the command that unpacks them into DIR
tarchive.extractJob() {
    if (( $# != 6 )) || [[ -z $1 ]]; then tarchive._ret "" 2; return; fi
    tarchive._answer _extractJob "$@"
}

# PREFIX P SEL ROOT M: M = the entries of P below each of SEL as a manifest of kcl/ttreecmp, with ROOT/NAME for
# the paths of the items
tarchive.manifest() {
    if (( $# != 5 )); then tarchive._ret "" 2; return; fi
    tarchive._answer _manifest "$@"
}

# FILE WORDS: WORDS = the command that reads the whole archive
tarchive.testJob() {
    if (( $# != 2 )) || [[ -z $1 ]]; then tarchive._ret "" 2; return; fi
    tarchive._answer _testJob "$@"
}

# KIND DIR NAMES LISTS OUT WORDS: WORDS = the command that packs NAMES of DIR into the new archive OUT
tarchive.createJob() {
    if (( $# != 6 )); then tarchive._ret "" 2; return; fi
    tarchive._answer _createJob "$@"
}

# FILE PREFIX SEL LISTS OUT WORDS: WORDS = the command that writes FILE without its entries SEL into OUT
tarchive.deleteJob() {
    if (( $# != 6 )) || [[ -z $1 ]]; then tarchive._ret "" 2; return; fi
    tarchive._answer _deleteJob "$@"
}

# FILE PREFIX DIR NAMES INTO M LISTS OUT WORDS: WORDS = the command that writes FILE with NAMES of DIR in its folder INTO
# into OUT; M: their manifest
tarchive.addJob() {
    if (( $# != 9 )) || [[ -z $1 ]]; then tarchive._ret "" 2; return; fi
    tarchive._answer _addJob "$@"
}

# FILE PREFIX I NAME LISTS OUT WORDS: WORDS = the command that writes FILE with its entry I, and all below it, called NAME into OUT
tarchive.renameJob() {
    if (( $# != 7 )) || [[ -z $1 ]]; then tarchive._ret "" 2; return; fi
    tarchive._answer _renameJob "$@"
}

# PREFIX KIND I NAME OUT: the listing PREFIX, of an archive of that kind, as it must be then: into the arrays OUT_name ...
tarchive.renamed() {
    if (( $# != 5 )); then tarchive._ret "" 2; return; fi
    tarchive._answer _renamed "$@"
}

# OLD GONE NEW ADDED INTO: is the listing NEW that of OLD without GONE and with the manifest ADDED below INTO
tarchive.verify() {
    if (( $# != 5 )); then tarchive._ret "" 2; return; fi
    tarchive._answer _verify "$@"
}

# Finalize: extract the bodies above into the classes and generate the static
# dispatchers.
build TArchiveDriver
build TTarDriver
build TSevenZipDriver
build TUnzipDriver
build tarchive
