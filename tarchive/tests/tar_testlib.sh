#!/usr/bin/env bash
# tar_testlib.sh - what the tarchive test files share. Not a test file (the ktests runner picks
# up NNN_*.sh only). TARCHIVE_FILE=FILE: that copy of the unit instead (for mutants).
#
#   is WHAT GOT WANT      a test: GOT is WANT
#   skip WHAT WHY         a test that cannot run here
#   call MEMBER ARG...    R = "rc RESULT", with RESULT and REPLY set before; nothing may be printed
#   rows PREFIX FIELD...  R = the arrays PREFIX_FIELD, a line per entry, `|` between the fields;
#                         TAB LF CR BS BEL as <T> <L> <C> <B> <G>
#   th NAME TYPE [LINK [DATA [MODE [MTIME]]]]
#                         a tar entry to stdout, by printf: any name on every system. TYPE as in
#                         the header: 0 file, 1 hard link, 2 link, 3 device (1,3), 5 folder, 6 FIFO.
#                         TH_UID: the owner, 7 octal digits
#   tend                  the two zero blocks at a tar's end
#   zinit, ze, zend       a zip, the same way: see there
#   seven WHAT            rc 1, the skip said: no 7-Zip here
#   tool 7z|unzip WHAT    the next calls about a zip go to that one; HOW = which 7-Zip it is, or unzip; rc 1, the
#                         skip said: it is not here
#   lns, lim, apart       a link; a command with a limit of time (LIM: seconds, for goes and unpack); see there
#   sel, room, unpack     unpacking, for the files that load tjob and ttreecmp too: see there
#   clear, en, ordered    a listing A, written by hand: see there
#   hd, dat, px, goes, whole ...
#                         changing, for the same: see there
#   bring, bringOk, came  adding to a zip or 7z, for the same: see there
#   ren, renOk, has       renaming, for the same: see there
#   listing WHAT FILE WANT FIELD...
#                         a test: the listing of FILE, the name first
#   b64 NAME              a small archive of 7-Zip or rar
#   eachAwk WHAT FUNCTION WANT
#                         a test for each awk that is here: with it as `awk` FUNCTION sets R to WANT

source "$(cd "$(dirname "${BASH_SOURCE[0]}")/../../../ktests" && pwd)/ktest.sh"
UNIT=${TARCHIVE_FILE:-"$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)/tarchive.sh"}
source "$UNIT" || exit 1

# (of a failure the gate keeps one line only: that has to name the test)
eval "$(declare -f kt_test_start kt_test_fail | sed 's/^kt_test_start /started /; s/^kt_test_fail /failed /')"
kt_test_start() { TEST_IS=$*; started "$@"; }
kt_test_fail() { failed "$TEST_IS: $*"; }

is() {
    kt_test_start "$1"
    if [ "$2" = "$3" ]; then kt_test_pass ok; else kt_test_fail "[$2] want [$3]"; fi
}
skip() { kt_test_start "$1"; kt_test_pass "SKIP: $2"; }

call() {
    local rc=0
    RESULT=old REPLY=old
    "tarchive.$1" "${@:2}" > "$TMP/said" 2>&1 || rc=$?
    R="$rc $RESULT"
    if [[ -s $TMP/said ]]; then R+=" SAID $(<"$TMP/said")"; fi
}

rows() {
    local p=$1 f l i
    shift
    local -n n=${p}_name
    R=''
    for i in "${!n[@]}"; do
        l=''
        for f; do local -n a=${p}_$f; l+="|${a[i]-UNSET}"; done
        l=${l//$'\t'/<T>} l=${l//$'\n'/<L>} l=${l//$'\r'/<C>} l=${l//$'\b'/<B>} l=${l//$'\a'/<G>}
        R+=${l#|}$'\n'
    done
    R=${R%$'\n'}
}

# zeros N
Z='\0\0\0\0\0\0\0\0' Z=$Z$Z$Z$Z Z=$Z$Z$Z$Z Z=$Z$Z$Z$Z Z=$Z$Z
zeros() { printf "${Z:0:$1 * 2}"; }
th() {
    local LC_ALL=C name=$1 type=$2 link=${3-} data=${4-} mode=${5:-644} time=${6:-1000000000} h sum=256 i c
    local -a f
    printf -v mode '%07o' "0$mode"; printf -v c '%011o' "${#data}"; printf -v time '%011o' "$time"
    f=("$name" "$mode" "${TH_UID:-0000000}" 0000000 "$c" "$time" "$type" "$link" ustar 00 0000001 0000003)
    # (the sum of all bytes, the sum field itself as 8 blanks)
    printf -v h '%s' "${f[@]}"
    for (( i = 0; i < ${#h}; i++ )); do
        printf -v c '%d' "'${h:i:1}"
        sum=$(( sum + (c & 255) ))
    done
    field 100 "${f[0]}"; field 8 "${f[1]}"; field 8 "${f[2]}"; field 8 "${f[3]}"; field 12 "${f[4]}"; field 12 "${f[5]}"
    printf '%06o\0 ' "$sum"
    printf '%s' "$type"; field 100 "$link"; field 6 ustar; printf 00; zeros 64; field 8 "${f[10]}"; field 8 "${f[11]}"; zeros 167
    if [[ -n $data ]]; then printf '%s' "$data"; if (( ${#data} % 512 )); then zeros $(( 512 - ${#data} % 512 )); fi; fi
}
# field WIDTH TEXT
field() { printf '%s' "$2"; if (( $1 > ${#2} )); then zeros $(( $1 - ${#2} )); fi; }
tend() { zeros 1024; }

t_init() {
    kt_test_init "$1" "$(dirname "$2")" "${@:3}"
    TMP="$(cd "$(kt_fixture_tmpdir)" && pwd)"
    WIN=0
    if [[ $OSTYPE == cygwin* || $OSTYPE == msys* ]]; then WIN=1; fi
    TAR=''
    if ktool.gnu tar; then TAR=$RESULT; fi
}
# gnutar WHAT - rc 1, the skip said: no GNU tar here
gnutar() {
    if [[ -n $TAR ]]; then return 0; fi
    ktool.lastError
    skip "$1" "$RESULT"
    return 1
}

eachAwk() {
    local a p r
    mkdir -p "$TMP/bin"
    for a in "gawk --posix" "gawk --traditional" mawk "busybox awk" original-awk nawk bwk; do
        p=$(type -P "${a%% *}")
        # shellcheck disable=SC2086 # words
        if [[ -z $p ]] || ! "$p" ${a#"${a%% *}"} 'BEGIN { exit 0 }' </dev/null >/dev/null 2>&1; then skip "$1: $a" "not here"; continue; fi
        printf '#!/bin/sh\nexec "%s"%s "$@"\n' "$p" "${a#"${a%% *}"}" > "$TMP/bin/awk"; chmod +x "$TMP/bin/awk"
        r=$(PATH=$TMP/bin:$PATH; hash -r; "$2"; printf '%s.' "$R")
        is "$1: $a" "${r%.}" "$3"
    done
}

# ---- zips, byte by byte -----------------------------------------------------
#   zinit; ze NAME [KEY=VALUE...] ...; zend [KEY=VALUE...] > FILE
# an entry's keys (numbers, or text as printf's format has it):
#   d data   os the system it was made on (0 DOS, 3 Unix, 19 macOS)   mode octal, with the kind
#   a the attributes of DOS   fl flags   t, y the time and the day of DOS   x extra fields
#   c comment   u the size it says it has   raw=1: NAME is such a format, too   crc another check sum
#   m the method of d   xl extra fields in front of the data   dd=1 a record behind the data, too
# the end's: c comment, n the number of entries it says, here those of this part, len the directory's
# length, disk the part, cdisk that of the directory; z64=1: a zip64 record says all that but c
# (oct TEXT: R = TEXT as such a format; le N VALUE: R = VALUE as N bytes, the lowest first)
oct() {
    local LC_ALL=C i c
    R=''
    for (( i = 0; i < ${#1}; i++ )); do printf -v c '%d' "'${1:i:1}"; printf -v c '\\%03o' $(( c & 255 )); R+=$c; done
}
le() {
    local i c v=$2
    R=''
    for (( i = 0; i < $1; i++ )); do printf -v c '\\%03o' $(( v & 255 )); R+=$c; v=$(( v >> 8 )); done
}
# les N VALUE N VALUE ... : the same of several
les() { local r=''; while (( $# )); do le "$1" "$2"; r+=$R; shift 2; done; R=$r; }
# flen FORMAT: LEN = how many bytes it makes
flen() { local LC_ALL=C s=$1 o='\\[0-7][0-7][0-7]'; s=${s//$o/x}; LEN=${#s}; }
# crc32 FORMAT: CRC = the CRC-32 of the bytes it makes
CRCT=()
crc32() {
    local LC_ALL=C i=0 k c v=$(( 0xffffffff ))
    if (( ! ${#CRCT[@]} )); then
        for (( k = 0; k < 256; k++ )); do
            c=$k
            for (( i = 0; i < 8; i++ )); do c=$(( c & 1 ? (c >> 1) ^ 0xEDB88320 : c >> 1 )); done
            CRCT[k]=$c
        done
        i=0
    fi
    while (( i < ${#1} )); do
        if [[ ${1:i:4} == '\'[0-7][0-7][0-7] ]]; then c=$(( 8#${1:i + 1:3} )); i=$(( i + 4 )); else printf -v c '%d' "'${1:i:1}"; i=$(( i + 1 )); fi
        v=$(( CRCT[(v ^ c) & 255] ^ (v >> 8) ))
    done
    CRC=$(( v ^ 0xffffffff ))
}
zinit() { ZL='' ZC='' ZN=0 ZO=0; }
ze() {
    local n=$1 d='' os=0 mode=0 a=0 fl=0 t=$(( 12 << 11 )) y=$(( 46 << 9 | 7 << 5 | 1 )) x='' c='' u='' raw='' crc='' m=0 xl='' dd='' nl dl xn cl k l
    shift
    for k; do local "$k"; done
    if [[ -z $raw ]]; then oct "$n"; n=$R; fi
    if [[ -z $crc ]]; then crc32 "$d"; crc=$CRC; fi
    flen "$n"; nl=$LEN; flen "$d"; dl=$LEN; flen "$x"; xn=$LEN; flen "$c"; cl=$LEN; flen "$xl"
    if [[ -n $dd ]]; then fl=$(( fl | 8 )); les 4 $(( 0x08074b50 )) 4 "$crc" 4 "$dl" 4 "${u:-$dl}"; dd=$R; fi
    les 4 $(( 0x04034b50 )) 2 20 2 "$fl" 2 "$m" 2 "$t" 2 "$y" 4 "$crc" 4 "$dl" 4 "${u:-$dl}" 2 "$nl" 2 "$LEN"
    l=$R$n$xl$d$dd
    ZL+=$l
    les 4 $(( 0x02014b50 )) 2 $(( os << 8 | 20 )) 2 20 2 "$fl" 2 "$m" 2 "$t" 2 "$y" 4 "$crc" 4 "$dl" 4 "${u:-$dl}" 2 "$nl" 2 "$xn" 2 "$cl" 2 0 2 0 4 $(( 8#$mode << 16 | a )) 4 "$ZO"
    ZC+=$R$n$x$c
    flen "$l"; ZO=$(( ZO + LEN )) ZN=$(( ZN + 1 ))
}
zend() {
    local c='' n=$ZN here='' len='' disk=0 cdisk=0 z64='' at=$ZO k r=''
    for k; do local "$k"; done
    flen "$ZC"; len=${len:-$LEN} here=${here:-$n}
    if [[ -n $z64 ]]; then
        les 4 $(( 0x06064b50 )) 8 44 2 45 2 45 4 "$disk" 4 "$cdisk" 8 "$here" 8 "$n" 8 "$len" 8 "$ZO"; r=$R
        les 4 $(( 0x07064b50 )) 4 0 8 $(( ZO + len )) 4 1; r+=$R
        n=65535 here=65535 disk=0 cdisk=0 len=$(( 0xffffffff )) at=$len
    fi
    flen "$c"
    les 4 $(( 0x06054b50 )) 2 "$disk" 2 "$cdisk" 2 "$here" 2 "$n" 4 "$len" 4 "$at" 2 "$LEN"
    # shellcheck disable=SC2059 # formats
    printf "$ZL$ZC$r$R$c"
}
# the extra fields of a time: UT, NTFS and the old one of Unix; UP NAME CRC the UTF-8 name
xut() { les 2 $(( 0x5455 )) 2 5 1 1 4 "$1"; }
xnt() { les 2 10 2 32 4 0 2 1 2 24 8 $(( ($1 + 11644473600) * 10000000 )) 8 0 8 0; }
xux() { les 2 $(( 0x5855 )) 2 8 4 5 4 "$1"; }
xup() { local n; oct "$1"; n=$R; flen "$n"; les 2 $(( 0x7075 )) 2 $(( LEN + 5 )) 1 1 4 "$2"; R+=$n; }

# ---- a listing A, by hand ---------------------------------------------------
# en NAME KIND [FLAG [RAW]]: one more entry of the listing A
clear() { unset -v ${!A_*}; }
en() {
    local f
    A_name+=("$1") A_kind+=("$2") A_flag+=("${3-}") A_raw+=("${4-$1}")
    for f in size mtime mode ld link; do local -n a=A_$f; a+=(''); done
}
# ordered: as a listing is, folder by folder
ordered() {
    local f i o
    local -a n=("${!A_name[@]}") b
    o=$(for i in "${n[@]}"; do f=; if [[ ${A_name[i]} == */* ]]; then f=${A_name[i]%/*}; fi; printf '%s\001%s\001/%s\n' "$f" "${A_name[i]}" "$i"; done | LC_ALL=C sort)
    for f in "${!A_@}"; do
        local -n a=$f
        b=(); while IFS= read -r i; do i=${i##*/}; b+=("${a[i]}"); done <<< "$o"
        a=("${b[@]}")
    done
}

# ---- unpacking --------------------------------------------------------------
#   sel NAME...           S = the indexes of these entries of A
#   room                  a new folder $TMP/u/w/in to unpack into, and $TMP/u/w/l for the lists: what gets out
#                         by one or two `..` is still in the test's own folder
#   unpack FILE [NAME...] A = the listing of FILE; these entries (none: all at its top, but unsafe ones)
#                         picked into P and unpacked into the room; then `compared`. What the
#                         command said is in $TMP/told and told.err
#   compared              what is in the room against the manifest: R = the command's status, per item
#                         `whole` or why not, then what is there and was not asked for, as `+NAME`
#   links WHAT [nativestrict]
#                         rc 1, the skip said: no links can be made here (nativestrict: none of Windows' own, all
#                         that a program that is not Cygwin's can make). GONE = 1: also one to nothing (the
#                         runtime of MSYS2 makes none)
sel() {
    local n i
    S=()
    for n; do for i in "${!A_name[@]}"; do if [ "${A_name[i]}" = "$n" ]; then S+=("$i"); fi; done; done
}
room() {
    if [[ -d ${TMP:?}/u ]]; then chmod -R u+rwx "${TMP:?}/u"; rm -rf "${TMP:?}/u"; fi
    mkdir -p "$TMP/u/w/in" "$TMP/u/w/l"
    IN=$TMP/u/w/in
}
unpack() {
    local f=$1 k i
    shift
    unset -v ${!A_*} ${!P_*}
    call list "$f" A
    if [[ $R != '0 '* ]]; then R="list: $R"; return; fi
    call kindOf "$f"; k=$RESULT
    sel "$@"
    if (( ! $# )); then for i in "${!A_name[@]}"; do if [[ ${A_name[i]} != */* && ${A_flag[i]} != *u* ]]; then S+=("$i"); fi; done; fi
    call pick A "$k" S P
    W=(false)
    call extractJob "$f" A P "$IN" "$TMP/u/w/l" W
    if [[ $R != '0 '* ]]; then R="extractJob: $R"; return; fi
    ASKED=$RESULT ST=0
    ( cd / && lim "${LIM:-60}" "${W[@]}" ) > "$TMP/told" 2> "$TMP/told.err" < /dev/null || ST=$?
    compared
}
compared() {
    local v i n r
    local -a c=()
    local -A want=()
    call manifest A P S "$TMP/no such/archive" M
    if [[ $R != '0 '* ]]; then R="manifest: $R"; return; fi
    r=$ST
    for i in "${S[@]}"; do c+=("$IN/${A_name[i]}"); done
    if tjob.new && tjob.stage "$TMP" && ttreecmp.read c C && ttreecmp.compare M C -; then
        for v in "${TTREECMP_VERDICT[@]}"; do r+=" ${v:-whole}"; done
    else r+=" no comparison"; fi
    tjob.end || r+=" tjob.end"
    for i in "${P_take[@]}" "${P_help[@]}"; do
        n=${A_name[i]}
        while want["/$n"]=1; [[ $n == */* ]]; do n=${n%/*}; done
    done
    while IFS= read -r -d '' n; do
        n=${n#"$IN"}
        if [[ -n $n && -z ${want["$n"]-} ]]; then r+=" +${n#/}"; fi
    done < <(LC_ALL=C find "$IN" -print0 2>/dev/null)
    R=$r
}
links() {
    MSYS=winsymlinks:nativestrict CYGWIN=winsymlinks:${2:-native} command ln -s "$TMP" "$TMP/link.$$" 2>/dev/null
    if [[ -L $TMP/link.$$ ]]; then
        rm -f "$TMP/link.$$"
        MSYS=winsymlinks:nativestrict CYGWIN=winsymlinks:${2:-native} command ln -s nothing "$TMP/link.$$" 2>/dev/null
        if [[ -L $TMP/link.$$ ]]; then GONE=1; rm -f "$TMP/link.$$"; else GONE=0; fi
        kt_test_log "$1: links can be made; to nothing: $GONE"
        return 0
    fi
    skip "$1" "no links can be made here"
    return 1
}

# lns TARGET NAME: a link as links() makes them
lns() { MSYS=winsymlinks:nativestrict CYGWIN=winsymlinks:native command ln -s "$@"; }

# lim SECONDS COMMAND...: its status, or that of a kill (137) when it has not come to its end by then. Not by timeout: that of
# busybox ends one process only, that of uutils takes only arguments in UTF-8, and that of GNU leaves what does not
# hear a TERM when the one it knows does
lim() {
    local p n=0 r=0
    # (a group of its own, to end all of it)
    set -m; "${@:2}" & p=$!; set +m
    while kill -0 "$p" 2>/dev/null; do
        if (( ++n > $1 * 10 )); then
            # (on the runtimes of Windows a signal can get lost)
            for (( n = 0; n < 20; n++ )); do kill -9 -- "-$p" 2>/dev/null || break; sleep 0.1; done
            break
        fi
        sleep 0.1
    done
    wait "$p" 2>/dev/null || r=$?
    return "$r"
}
# apart NAME: rc 0: p7zip on macOS writes this name with its letters taken apart (`ё` as two)
apart() { local LC_ALL=C; [[ $OSTYPE == darwin* && $HOW == p7zip && $1 == *[$'\200'-$'\377']* ]]; }
# others: 1 when R tells of such a name: below a folder it is missing; one that was asked for is found, for macOS takes
# both for the same, but what is there has another name than that
others() { grep -cE 'missing|whole [+]' <<< "$R"; }

# seven WHAT [PREFIX] - rc 1, the skip said: no 7-Zip here
seven() {
    if call can zip create; [[ $R == '0 '* ]]; then return 0; fi
    skip "$1" "${R#* }"
    return 1
}
# tool 7z|unzip WHAT
SEVEN=${KCL_7Z-}
tool() {
    unset -v KCL_7Z
    if [[ $1 == unzip ]]; then
        KCL_7Z=/nowhere/7z HOW=unzip
        if call can zip extract; [[ $R == '0 '* ]]; then return 0; fi
        skip "$2" "no unzip"
        return 1
    fi
    if [[ -n $SEVEN ]]; then KCL_7Z=$SEVEN; fi
    seven "$2" || return 1
    HOW=${__TAR_7Z[how]:-7zz}
}
# listing WHAT FILE WANT FIELD... : the listing of FILE, the name first
listing() {
    local w=$1 f=$2 want=$3
    shift 3
    unset -v ${!A_*}
    call list "$f" A
    if [[ $R != "0 ${#A_name[@]}" ]]; then is "$w" "$R" "rc 0"; return; fi
    rows A name "$@"
    is "$w" "$R" "$want"
}

# b64 NAME: a small archive to stdout. odd.7z: names of all sorts, every entry empty, of
# 2026-07-01 12:00 UTC; 5.rar, 4.rar: the new and the old rar (made by hand from the format's
# description); e.7z, e.zip: encrypted files; eh.7z: encrypted names
b64() {
    local t
    case $1 in
        odd.7z)
            t="N3q8ryccAARIxT9AAAAAAAAAAAAQAgAAAAAAAPCG7jcBBRYOA////A8D+//8EYDtAG4ACgBsAAAAdAAJAGIAAABjAA0AcgAAAHEAIgAqAD8AAABiAFwAcwAA\
AGQAAABkAC8AeAAAAGwAbgAAAB8EQAQAAHAACgBQAGEAdABoACAAPQAgAGYAbwByAGcAZQBkAAoAUwBpAHoAZQAgAD0AIAA1AAoACgBFACAAMAAAAC4ALgAv\
AHUAcAAAAC8AYQBiAHMAAABDADoALwB4AAAACvBxAAAAYQBfAGIAAAAgAGwAZQBhAGQAIAAAAGUAbgBkAC4AAABhAHUAeAAuAHQAeAB0AAAAAQBjAAAAANhz\
AAAAZQABAw4gAAB3AAAAFICyAQAAoHokUQndAQCgeiRRCd0BAKB6JFEJ3QEAoHokUQndAQCgeiRRCd0BAKB6JFEJ3QEAoHokUQndAQCgeiRRCd0BAKB6JFEJ\
3QEAoHokUQndAQCgeiRRCd0BAKB6JFEJ3QEAoHokUQndAQCgeiRRCd0BAKB6JFEJ3QEAoHokUQndAQCgeiRRCd0BAKB6JFEJ3QEAoHokUQndAQCgeiRRCd0B\
AKB6JFEJ3QEAoHokUQndARVaAQAggKSBIIDtiSAAAAAgAAAAAICkgRCA7UEBAAAAIID/oSAAAAAgAAAAIAAAACAAAAAgAAAAIAAAACAAAAAgAAAAIAAAACAA\
AAAgAAAAIAAAACAAAAAQBAAAAAA=" ;;
        5.rar)
            t="UmFyIRoHAQDFGjMyAwEAAEAbQesQAgIAAwDtgwFAAUVqAAEBZBLZD0kbAgIEBgSggwJAAUVqY/PzrQABCGQv0J8udHh0ZGF0YaF6d28eAgMIAAYA/8MCQAFF\
agAAAAAAAQJsbgcFAQADZC94ry/RTyMCAw0ABgCggwJAAUVqAAAAAAABAmhsDAUEAAhkL9CfLnR4dKdjVvMYAgIFBgUgQAFFahw69csAAAd3aW4udHh0MTIz\
NDUZsjo1AwUAAA==" ;;
        4.rar)
            t="UmFyIRoHAM+QcwAADQAAAAAAAACDnnTggCEAAAAAAAAAAAADAAAAAABg4VwUMAEA7UEAAGTthHQAgCcAAwAAAAMAAAACwkEkNQBg4VwUMAcAIAAAAGRceC50\
eHRhYmNUgXQAgCEAAAAAAAAAAAADAAAAAABg4VwUMAEAgIEAAHXEPXsAQAcA" ;;
        e.7z)
            t="N3q8ryccAATeJ4vyiwAAAAAAAAAhAAAAAAAAAOdmY5crKwQKwfEMtI4e5S6L83uvAACBMweuD87ysgwHsMPa919FiphISvieIOL8YweQMQhwDc9E3zM57C7e\
9VRMvp+5rfUpZ4RRbvdtjWfpzoXU/v+ghBKBRCRkoeIbZ5l9vmuKRDhSC1DJ3kNSJf6T0gVUDygj7w7On5jA4E/YTwOTRe6aIdx+htnlvQAAFwYQAQl7AAcL\
AQABIwMBAQVdABAAAAyAogoBa9ETcgAA" ;;
        e.zip)
            t="UEsDBBQAAQAAAO50nl0AAAAADAAAAAAAAAAFAAAAZW1wdHnlVkmua7BGU6Z4oD9QSwMEFAAAAAAA7nSeXQAAAAAAAAAAAAAAAAQAAABzdWIvUEsDBBQAAAAA\
AO50nl0AAAAAAAAAAAAAAAAJAAAAc3ViL2RlZXAvUEsDBBQAAQAAAO50nl1CVZ2gDgAAAAIAAAAKAAAAc3ViL2RlZXAvZvsP8TBxGh8SkfhuVvYOUEsBAj8A\
FAABAAAA7nSeXQAAAAAMAAAAAAAAAAUAJAAAAAAAAAAgAAAAAAAAAGVtcHR5CgAgAAAAAAABABgALle2bFKY3QEAAAAAAAAAAAAAAAAAAAAAUEsBAj8AFAAA\
AAAA7nSeXQAAAAAAAAAAAAAAAAQAJAAAAAAAAAAQAAAALwAAAHN1Yi8KACAAAAAAAAEAGADjx7VsUpjdAQAAAAAAAAAAAAAAAAAAAABQSwECPwAUAAAAAADu\
dJ5dAAAAAAAAAAAAAAAACQAkAAAAAAAAABAAAABRAAAAc3ViL2RlZXAvCgAgAAAAAAABABgAoEK2bFKY3QEAAAAAAAAAAAAAAAAAAAAAUEsBAj8AFAABAAAA\
7nSeXUJVnaAOAAAAAgAAAAoAJAAAAAAAAAAgAAAAeAAAAHN1Yi9kZWVwL2YKACAAAAAAAAEAGAAuV7ZsUpjdAQAAAAAAAAAAAAAAAAAAAABQSwUGAAAAAAQA\
BABkAQAArgAAAAAA" ;;
        eh.7z)
            t="N3q8ryccAARqAZljkAAAAAAAAAA9AAAAAAAAAPDpFB3KOQfomMcPOMWCgKaLFXEn7AcGW9oBUjqB4AOOKz5CWPjz6CI3quhecyogq6IAujirkg+iGTxbk0VM\
n3vCn+QDDRl5SmeULBuGvbn+ihHAY7Pz4cbkJXn0s9wC7G3r7iCRKPYy8j2kOp8dHoA5ppnqxTEopAL5wZz6wLkviuAn7ui/o1F4Pp3TRK+4vXbjgtwXBhAB\
CYCAAAcLAQACJAbxBwESUw9NaKVPBBLUcuMmqTf3nmgvIwMBAQVdABAAAAEADHuAogoBRGa/YgAA" ;;
    esac
    printf %s "$t" | base64 -d
}

# ---- changing ---------------------------------------------------------------
#   hd NAME TYPE SIZE LINK [OFFSET TEXT]...
#                         a header with any field: SIZE a number, or the field as it is; more texts by their places
#                         in it, in order (257: the mark; none given: that of ustar)
#   dat N [CHAR]          N bytes of data and what fills the block
#   px RECORD...          a header of pax with these records `KEY=VALUE`; TYPE=g: a global one
#   lk K|L TEXT           GNU's header for a long target or name
#   sp NAME N             GNU's old sparse file with N parts
#   goes MEMBER ARG...    createJob or deleteJob with these and W, then the command, from /: R = its status, what it
#                         said is in $TMP/told and told.err; or R = `MEMBER: rc RESULT`
#   whole OUT OLD GONE M INTO
#                         R = testJob's status for OUT, then the answer of verify; its listing is B
#   man M PATH...         M = the manifest of these sources, by ttreecmp
#   halves                the programs fh/tar and fh/gzip: when it packs tar writes `half a` in two pieces, and gzip speaks
#                         between them. Each waits for the other, but not for ever
hd() {
    local LC_ALL=C s=0 i c z=$3 at=0 f='' m
    local -a a
    a=("${@:5}")
    if [[ $z != *[!0-9]* ]]; then printf -v z '%011o' "$z"; fi
    if [[ " ${a[*]} " != *" 257 "* ]]; then a=(257 ustar 263 00 "${a[@]}"); fi
    # (a folder that can be entered)
    m=0000644; if [[ $2 == 5 ]]; then m=0000755; fi
    a=(0 "$1" 100 "$m" 108 0000000 116 0000000 124 "$z" 136 07346545000 148 '        ' 156 "$2" 157 "$4" "${a[@]}")
    for (( i = 1; i < ${#a[@]}; i += 2 )); do f+=${a[i]}; done
    for (( i = 0; i < ${#f}; i++ )); do printf -v c %d "'${f:i:1}"; s=$(( s + (c & 255) )); done
    printf -v s '%06o' "$s"
    for (( i = 0; i < ${#a[@]}; i += 2 )); do
        c=${a[i + 1]}
        if (( a[i] > at )); then zeros $(( a[i] - at )); fi
        if (( a[i] == 148 )); then printf '%s\0 ' "$s"; else printf %s "$c"; fi
        at=$(( a[i] + ${#c} ))
    done
    if (( at < 512 )); then zeros $(( 512 - at )); fi
}
txt() { local LC_ALL=C; printf %s "$1"; if (( ${#1} % 512 )); then zeros $(( 512 - ${#1} % 512 )); fi; }
dat() { local s; printf -v s '%*s' "$1" ''; txt "${s// /${2:-x}}"; }
px() {
    local LC_ALL=C r='' k n
    for k; do
        n=$(( ${#k} + 3 )); n=$(( n + ${#n} ))
        if (( ${#n} + ${#k} + 2 != n )); then n=$(( ${#n} + ${#k} + 2 )); fi
        r+="$n $k"$'\n'
    done
    hd PaxHeaders/x "${TYPE:-x}" ${#r} ''; txt "$r"
}
lk() {
    local LC_ALL=C
    hd ././@LongLink "$1" $(( ${#2} + 1 )) '' 257 'ustar  '
    printf '%s\0' "$2"; if (( (${#2} + 1) % 512 )); then zeros $(( 512 - (${#2} + 1) % 512 )); fi
}
sp() {
    local n=$2 i a at=386 m
    local -a f=(257 'ustar  ')
    for (( i = 0; i < n && i < 4; i++ )); do printf -v a '%011o' $(( i * 4096 )); f+=("$at" "$a" $(( at + 12 )) 00000001000); at=$(( at + 24 )); done
    if (( n > 4 )); then f+=(482 $'\001'); fi
    printf -v a '%011o' $(( n * 4096 ))
    hd "$1" S $(( n * 512 )) '' "${f[@]}" 483 "$a"
    while (( i < n )); do
        for (( m = 0; m < 21; m++, i++ )); do
            if (( i < n )); then printf '%011o\0%011o\0' $(( i * 4096 )) 512; else zeros 24; fi
        done
        if (( i < n )); then printf '\001'; else zeros 1; fi
        zeros 7
    done
    dat $(( n * 512 )) s
}
goes() {
    W=(false)
    call "$@" W
    if [[ $R != '0 '* ]]; then R="$1: $R"; return; fi
    ASKED=$RESULT ST=0
    ( cd / && lim "${LIM:-60}" "${W[@]}" ) > "$TMP/told" 2> "$TMP/told.err" < /dev/null || ST=$?
    R=$ST
}
whole() {
    local r=0
    call testJob "$1" W
    lim 60 "${W[@]}" > "$TMP/tested" 2>&1 < /dev/null || r=$?
    unset -v ${!B_*}
    call list "$1" B
    if [[ $R == '0 '* ]]; then call verify "$2" "$3" B "$4" "$5"; fi
    R="$r $R"
}
man() {
    local -a c
    c=("${@:2}")
    if ! { tjob.new && tjob.stage "$TMP" && ttreecmp.read c "$1"; }; then kt_test_log "no manifest of $2"; fi
    tjob.end
}
halves() {
    local w='wt() { i=0; while [ ! -e "$d/$1" ] && [ "$i" -lt 100 ]; do sleep 0.1; i=$((i + 1)); done; }'
    mkdir fh
    { printf '#!/bin/sh\nd="%s/fh" t="%s"\n%s\n' "$TMP" "$TAR" "$w"
        # shellcheck disable=SC2016 # not here
        printf '%s\n' 'case $1 in --version) echo "tar (GNU tar) 9.9"; exit ;; -c) ;; *) exec "$t" "$@" ;; esac' \
            'printf "half " >&2; : > "$d/half"; wt spoken; echo a >&2; echo "$0: a word" >&2; exec "$t" "$@" 2>/dev/null'; } > fh/tar
    { printf '#!/bin/sh\nd="%s/fh" g="%s"\n%s\n' "$TMP" "$(type -P gzip)" "$w"
        # shellcheck disable=SC2016 # not here
        printf '%s\n' 'case $1 in -dc) exec "$g" -dc ;; esac' 'wt half; echo "gzip: a word" >&2; : > "$d/spoken"; exec "$g" -c'; } > fh/gzip
    chmod +x fh/tar fh/gzip
}

#   zread FILE [NAME...]  R = the zip by its bytes, a line per entry in the order of the names, all but the place of the entry
#                         in it: the name (hex), the fields of the directory, its extra field and comment, those in front
#                         of the data, the data and what is behind them; last the comment of the archive. Without NAMEs
#   fake7 DIR FAMILY [VERSION]
#                         a 7-Zip that is a script, DIR/7z. FAMILY: native, p7zip or unix. A call writes its arguments to
#                         DIR/calls and its list to DIR/list, then runs the text DIR/act
#   over DIR              the same in front of the real one: DIR/act for `a` and `d` only, in it "$real" is the real one
zread() {
    local f=$1 n e p l k w='' IFS=$' \n' x nl xl cl sz t
    local -a b r=()
    shift
    for n; do oct "$n"; w+=" ${R//\\/}"; done
    b=($(od -An -v -to1 < "$f"))
    # num P K: v = the number of K bytes there; tx P N: v = N bytes
    num() { local i; v=0; for (( i = $1 + $2 - 1; i >= $1; i-- )); do v=$(( v << 8 | 8#${b[i]} )); done; }
    tx() { local IFS=''; v="${b[*]:$1:$2}"; }
    local v
    for (( e = ${#b[@]} - 22; e >= 0; e-- )); do tx "$e" 4; if [[ $v == 120113005006 ]]; then break; fi; done
    if (( e < 0 )); then R="no zip"; return; fi
    num $(( e + 10 )) 2; k=$v; num $(( e + 16 )) 4; p=$v
    for (( ; k > 0; k-- )); do
        tx "$p" 4; if [[ $v != 120113001002 ]]; then R="no directory"; return; fi
        num $(( p + 28 )) 2; nl=$v; num $(( p + 30 )) 2; xl=$v; num $(( p + 32 )) 2; cl=$v; num $(( p + 20 )) 4; sz=$v; num $(( p + 42 )) 4; l=$v
        tx $(( p + 46 )) "$nl"; n=$v; x=$n
        tx $(( p + 4 )) 24; x+=" $v"; num $(( p + 8 )) 2; t=$(( v & 8 ? 16 : 0 )); tx $(( p + 34 )) 8; x+=" $v"
        tx $(( p + 46 + nl )) "$xl"; x+=" x$v"; tx $(( p + 46 + nl + xl )) "$cl"; x+=" c$v"
        p=$(( p + 46 + nl + xl + cl ))
        num $(( l + 26 )) 2; nl=$v; num $(( l + 28 )) 2; xl=$v; tx "$l" $(( 30 + nl + xl + sz + t )); x+=" $v"
        if [[ " $w " != *" $n "* ]]; then r+=("$x"); fi
    done
    num $(( e + 20 )) 2; tx $(( e + 22 )) "$v"
    R="$(if (( ${#r[@]} )); then printf '%s\n' "${r[@]}" | LC_ALL=C sort; fi)"$'\n'"end $v"
}
fake7() {
    local b="7-Zip (z) ${3:-26.01} (x64) : Copyright (c)" e=''
    case $2 in p7zip) b=$'7-Zip [64] 17.05 : Copyright (c)\np7zip Version 17.05 (locale=utf8)' ;; native) e=$'\r' ;; esac
    mkdir -p "$1"
    printf '%s\n' "$e" "$b$e" "Formats:$e" " 0 C...F....  zip      zip$e" > "$1/i"
    printf '%s\n' '#!/bin/sh' 'd=${0%/*}' '[ "$1" = i ] && { cat "$d/i"; exit; }' '{ pwd -P; printf "%s\n" "$@"; } >> "$d/calls"' \
        'for l; do :; done; cat "${l#@}" > "$d/list"' '. "$d/act"' > "$1/7z"
    chmod +x "$1/7z"; : > "$1/act"
}
over() {
    mkdir -p "$1"
    printf '%s\n' '#!/bin/sh' 'd=${0%/*}' "real='${__TAR_7Z[path]}'" 'case $1 in a|d) . "$d/act" ;; esac' 'exec "$real" "$@"' > "$1/7z"
    chmod +x "$1/7z"; : > "$1/act"
}

# ---- adding to a zip or 7z ---------------------------------------------------
# bring OLD INTO NAME...: these out of the folder $Q; R = the status, what testJob and verify say. GONE: the names that give way, as the zip has them; KEEP:
# folders that both have, and that have to stay as they are: R ends in `bytes`, when what stays of a zip is not all as it was
bring() {
    local f=$1 into=$2 n st was p=()
    shift 2
    N=("$@"); for n; do p+=("$Q/$n"); done
    man M "${p[@]}"; O=$TMP/out/new.${f##*.}
    rm -f "$O" "${L:?}"/tarchive.*; unset -v ${!A_*}; call list "$f" A
    was=$(cksum "$f")
    goes addJob "$f" A "$Q" N "$into" M "$L" "$O"
    if [[ $R != 0 ]]; then R+=" $(<told.err)"; return; fi
    st=$R; whole "$O" A '' M "$into"; st+=" $R"
    [[ $was == "$(cksum "$f")" ]] || st+=" changed"
    if [[ $f == *.zip ]]; then
        zread "$f" "${GONE[@]}"; was=$R
        NEW=()
        for i in "${!M_p[@]}"; do
            n=${M_r[M_i[i]]}; n=${into:+$into/}${n##*/}${M_p[i]:+/${M_p[i]}}
            if [[ " $KEEP " != *" $n "* ]]; then NEW+=("$n" "$n/"); fi
        done
        zread "$O" "${NEW[@]}"
        if [[ $was != "$R" ]]; then st+=" bytes"; kt_test_log "was:"$'\n'"$was"$'\n'"is:"$'\n'"$R"; fi
    fi
    R=$st
}
# bringOk WHAT OLD INTO NAME...: all is well
bringOk() { local w=$1; shift; bring "$@"; is "$w" "$R" "0 0 0 ${#B_name[@]}"; }
# came WHAT PATH FILE: PATH of the new archive, unpacked, is what is in FILE
came() { room; unpack "$O" "$2"; if apart "$2"; then is "$1: another name" "$(others)" 1; else cmp -s "$3" "$IN/$2"; is "$1" "$? $R" "0 0 whole"; fi; }

# ---- renaming ---------------------------------------------------------------
# ren FILE OLD NEW: R = the status, what testJob and verify say (against `renamed`), and `bytes`, when what stays of a zip is not
# all as it was
ren() {
    local f=$1 i n st was old=() new=()
    unset -v ${!A_*} ${!N_*}; call list "$f" A
    O=$TMP/out/new.${f##*.}; rm -f "$O" "${L:?}"/tarchive.*
    sel "$2"; i=${S[0]-none}
    was=$(cksum "$f")
    goes renameJob "$f" A "$i" "$3" "$L" "$O"
    if [[ $R != 0 ]]; then R+=" $(<told.err)"; return; fi
    st=$R; call kindOf "$f"; call renamed A "$RESULT" "$i" "$3" N; [[ $R == '0 '* ]] || st+=" renamed: $R"
    whole "$O" N '' '' ''; st+=" $R"
    [[ $was == "$(cksum "$f")" ]] || st+=" changed"
    if [[ $f == *.zip ]]; then
        for i in "${!A_name[@]}"; do
            n=${A_name[i]}
            if [[ $n == "$2" || $n == "$2"/* ]]; then old+=("${A_raw[i]//\\//}" "${A_raw[i]//\\//}/") new+=("$3${n#"$2"}" "$3${n#"$2"}/"); fi
        done
        zread "$f" "${old[@]}"; was=$R; zread "$O" "${new[@]}"
        if [[ $was != "$R" ]]; then st+=" bytes"; kt_test_log "was:"$'\n'"$was"$'\n'"is:"$'\n'"$R"; fi
    fi
    R=$st
}
# renOk WHAT FILE OLD NEW: all is well
renOk() { ren "${@:2}"; is "$1" "$R" "0 0 0 ${#B_name[@]}"; }
# has PATH TEXT: PATH of the new archive, unpacked, has this in it
has() { room; unpack "$O" "$1"; if apart "$1"; then is "... another name" "$(others)" 1; return; fi; is "... what is in it" "$R $(<"$IN/$1")" "0 whole $2"; }

# ---- adding -----------------------------------------------------------------
#   added                 the old archives' parts, p.ID: all that belongs to one entry; and the sources: 1 a file f, a
#                         folder d ...; 2 the other way round
#   old, add, ok          see there
f3() { hd "$1" 0 3 ''; dat 3 "${2:-o}"; }
added() {
    mkdir l out
    L=$TMP/l O=$TMP/out/o.tar
    f3 f > p.f; f3 ./f p > p.f2; f3 z > p.z; f3 F > p.up2
    hd d/ 5 0 '' > p.d; f3 d/in > p.din; f3 d/old > p.dold; hd d/s/ 5 0 '' > p.ds; f3 d/s/x > p.dsx; f3 dd > p.dd
    f3 v/x > p.vx; f3 v/w/y > p.vwy; hd e/ 5 0 '' > p.e; hd ./e2/ 5 0 '' > p.e2
    hd h 1 0 f > p.h; hd h2 1 0 ./d/in > p.h2; f3 ../up > p.up; hd label V 0 '' 257 'ustar  ' > p.V
    { px mtime=1000000000.25; hd x 0 700 ''; dat 700; } > p.x
    sp sparse 5 > p.S; { hd big 0 600000 ''; head -c 600000 /dev/zero | tr '\0' b; zeros 64; } > p.big
    # the sources: 1 a file f, a folder d; 2 the other way round
    mkdir -p 1/d/s/new 1/e 2/f; printf 12345 > 1/f; printf 123456 > 1/d/in; printf 1 > 1/d/s/new/a; : > 1/none; printf 1234 > 1/dd; printf new > 1/v
    printf 1 > 2/f/in; printf 12 > 2/d; printf 1 > 2/x
}
# old ID...: t.tar of these parts, its listing A
old() { local n; { for n; do cat "p.$n"; done; tend; } > t.tar; unset -v ${!A_*}; call list t.tar A; }
# add DIR INTO NAME...: the command, on t.tar; R = its status, what testJob and verify say; `bytes`, when what
# stays (the parts STAY) is not all as it was; `blocks`, when it is not whole blocks
STAY=()
add() {
    local d=$TMP/$1 into=$2 n i p=()
    shift 2
    N=("$@")
    for n; do p+=("$d/$n"); done
    man M "${p[@]}"; rm -f "$O"
    goes addJob t.tar A "$d" N "$into" M "$L" "$O"
    if [[ $R != 0 ]]; then R+=" $(<told.err)"; return; fi
    i=$R; whole "$O" A '' M "$into"; R="$i $R"
    : > want; for n in "${STAY[@]}"; do cat "p.$n"; done >> want
    head -c "$(wc -c < want | tr -d ' ')" "$O" | cmp want - > told 2>&1 || R+=" bytes"
    (( $(wc -c < "$O") % 10240 == 0 )) || R+=" blocks"
}
# ok WHAT OLD STAY DIR INTO NAME...: all is well, and STAY of the parts OLD are there
ok() {
    local w=$1
    # shellcheck disable=SC2086 # words
    old $2
    read -r -a STAY <<< "$3"
    add "${@:4}"
    is "$w" "$R" "0 0 0 ${#B_name[@]}"
}
