#!/usr/bin/env bash
# Fake7z - a 7-Zip that is a script and says what a test wants: which program is taken for
# one; p7zip, which writes a line feed in a name as it is; what the driver asks for.
source "$(dirname "${BASH_SOURCE[0]}")/tar_testlib.sh"
t_init Fake7z "$0" "$@"
cd "$TMP" || exit 1
export TZ=EST5EDT,M3.2.0,M11.1.0

# DIR/7z says DIR/i to `i`; to `l` DIR/slt with -slt, DIR/lf when names with a line feed are asked
# for, else DIR/plain; its status is that of DIR/rc, with DIR/lf of DIR/rclf; each call is a line of DIR/calls
fake() {
    mkdir -p "$1"
    cat > "$1/${2:-7z}" <<'SH'
#!/bin/sh
d=${0%/*}
[ "$1" = i ] && { cat "$d/i"; exit; }
printf '%s|' "$LC_ALL" "$TZ" "$@" >> "$d/calls"; echo >> "$d/calls"
case " $* " in *" -ir!"*) cat "$d/lf"; [ -f "$d/rclf" ] && exit "$(cat "$d/rclf")" ;; *" -slt "*) cat "$d/slt" ;; *) cat "$d/plain" ;; esac
exit "$(cat "$d/rc")"
SH
    chmod +x "$1/${2:-7z}"
    : > "$1/lf"; : > "$1/slt"; echo 0 > "$1/rc"; : > "$1/calls"
    printf '%s\n' '' "${3:-7-Zip (z) 26.01 (x64) : Copyright (c)}" '' Formats: ' 0 C...F....  zip      zip z01 zipx jar  P K' ' 0  .......  Rar      rar r00       R a r !' Codecs: ' 0 D  40303 Rar3' > "$1/i"
}
P7=$'7-Zip [64] 17.05 : Copyright (c)\np7zip Version 17.05 (locale=utf8,Utf16=on,HugeFiles=on,64 bits,4 CPUs)'
# e NAME [SIZE [LINES]]: an entry as p7zip shows one of a zip
e() { printf '%s\n' "Path = $1" "Folder = -" "Size = ${2:-0}" "Packed Size = 0" "Modified = 2026-07-01 08:00:00" "Created = " "Accessed = " "Attributes = _ -rw-r--r--" "Encrypted = -" "Comment = ${3-}" "CRC = 00000000" "Method = Store" "Characteristics = ${4-}" "Host OS = Unix" "Version = 10" ""; }
plain() { printf '%s\n' '' 'Listing archive: a.zip' '' '--' 'Path = a.zip' "2026-07-01 08:00:00 ....A   0   0  x" '------' "2026-07-01 08:00:00            9            9  $1"; }
zinit; ze x; zend > a.zip; b64 odd.7z > a.7z; b64 5.rar > a.rar
is_7z() { call can 7z list; is "$1" "$R" "0 "; }

kt_test_section "011: which program"
fake z 7zz; fake n 7z; fake a 7za; fake r 7zr; fake p 7z "$P7"
fake no 7z "something else"; fake nozip 7z; sed -i.old 's/  zip .*//' nozip/i
A=$PATH
unset -v KCL_7Z
which7() { local PROGRAMFILES=''; PATH=$1:$A; tarchive.can zip create && printf '%s' "${__TAR_7Z[path]}"; }
is "7zz before 7z before 7za" "$(which7 "$TMP/a:$TMP/n:$TMP/z")" "$TMP/z/7zz"
is "... 7z of the first folder" "$(which7 "$TMP/a:$TMP/p:$TMP/n" | sed 's|/7zz$|/7z|')" "$( [[ -n $(PATH=$A type -P 7zz) ]] && PATH=$A type -P 7zz | sed 's|/7zz$|/7z|' || echo "$TMP/p/7z")"
kt_test_start "a relative folder of PATH is passed over"
R=$(which7 "z:./z"); if [[ $R != z/* && $R != ./* && $R != "$TMP/z/"* ]]; then kt_test_pass "[$R]"; else kt_test_fail "$R"; fi
for i in no nozip r; do
    PATH_=$TMP/$i
    R=$(PROGRAMFILES='' PATH=$PATH_; tarchive.can 7z list)
    kt_test_start "none: $i"; if [[ $R == "7-Zip is not on PATH; "* && $R != *$'\n'* ]]; then kt_test_pass "$R"; else kt_test_fail "$R"; fi
    export KCL_7Z=$TMP/$i/7z; call can 7z list; is "KCL_7Z names one that is none: $i" "$R" "1 KCL_7Z names no 7-Zip: $TMP/$i/7z"
    unset -v KCL_7Z
done
if (( WIN )); then
    mkdir -p pf; fake pf/7-Zip 7z.exe
    kt_test_start "on Windows last the folder of its setup"
    R=$(PROGRAMFILES="$(cygpath -w "$TMP/pf")" PATH=/usr/bin; if [[ -n $(type -aP 7zz 7z 7za) ]]; then echo there; else tarchive.can 7z list && printf '%s' "${__TAR_7Z[path]}"; fi)
    if [[ $R == there ]]; then kt_test_pass "SKIP: a 7-Zip in /usr/bin"; elif [[ $R == */pf/7-Zip/7z.exe ]]; then kt_test_pass "$R"; else kt_test_fail "$R"; fi
fi
export KCL_7Z=$TMP/z/7zz
is_7z "KCL_7Z names it"
R=$(KCL_7Z=z/7zz; tarchive.can 7z list; cd z; tarchive.listJob ../a.7z W > /dev/null; printf '%s\n' "${W[@]}" | grep '7zz$'); is "... by a relative path: the words do not depend on the folder" "$R" "$TMP/z/7zz"
KCL_7Z=$TMP/p/7z; is_7z "another one, in the same shell"; is "... it is asked again" "${__TAR_7Z[path]} ${__TAR_7Z[how]}" "$TMP/p/7z p7zip"

KCL_7Z=$TMP/late/7z; call can 7z list; is "one that is not there yet" "$R" "1 KCL_7Z names no 7-Zip: $TMP/late/7z"
fake late; is_7z "... it is found when it is"

fake x=y 7z; echo '' > x=y/calls; e in > x=y/slt
KCL_7Z=$TMP/x=y/7z; is_7z "in a folder with a = in its name"
call list a.zip L; is "... it lists" "$R ${L_name[*]}" "0 1 in"
call list a.7z L; is "... a 7z too" "$R ${L_name[*]}" "0 1 in"

kt_test_section "011: what it can"
for a in list extract test create delete; do call can zip $a; is "zip $a" "$R" "0 "; call can 7z $a; is "7z $a" "$R" "0 "; done
for k in zip 7z; do
    call can $k add; is "$k add" "$R" "1 adding to a $k is not there yet"; call can $k rename; is "$k rename" "$R" "1 renaming in a $k is not there yet"
done
for a in list extract test; do call can rar $a; is "rar $a" "$R" "0 "; done
for a in create add delete rename; do call can rar $a; is "rar $a" "$R" "1 a rar can only be read"; done
sed -i.old 's/.*Rar3.*//' z/i; KCL_7Z=$TMP/z/../z/7zz
call can rar list; is "without the codec: rar list" "$R" "0 "
call can rar extract
kt_test_start "... rar extract"; if [[ $R == "1 this 7-Zip has no rar in it: "* ]]; then kt_test_pass "$R"; else kt_test_fail "$R"; fi
sed -i.old 's/ Rar .*//' z/i; KCL_7Z=$TMP/z/../z/../z/7zz
call list a.rar L; kt_test_start "without the format: list"; if [[ $R == "1 this 7-Zip has no rar in it: "* ]]; then kt_test_pass "$R"; else kt_test_fail "$R"; fi

kt_test_section "011: the calls"
b7=$TMP/n KCL_7Z=$TMP/n/7z
{ printf 'Path = n_l\nSize = 0\n\n'; } > n/lf
{ e n_l; e 'a b' 7; e ut 0 '' UT:M:1; e ut2 0 '' UT; e ut3 0 '' 'UT NTFS'; e ut4 0 '' 'UT Encrypt'; e ua 0 '' UT:A:1; e ux 0 '' UX; } > n/slt
listing "the names of the first call are n; local and exact times" a.zip 'a b|7|1782907200|
n_l|0|1782907200|n
ua|0|1782907200|
ut|0|1782892800|
ut2|0|1782892800|
ut3|0|1782892800|
ut4|0|1782892800|
ux|0|1782892800|' size mtime flag
L=C.UTF-8
if [[ $OSTYPE == darwin* ]]; then L=en_US.UTF-8; fi
is "the words of both calls" "$(< n/calls)" "$L|UTC0|l|-sccUTF-8|-p|-slt|-ba|-ir!*"$'\n'"*|--|$TMP/a.zip|"$'\n'"$L|UTC0|l|-sccUTF-8|-p|-slt|-ba|--|$TMP/a.zip|"
: > n/calls
R=$(__TAR_WIN=0; tarchive.listJob a.zip W; W[11]='/a*.zip'; "${W[@]}" > /dev/null)
is "a file's name that would be a pattern" "$(< n/calls)" "$L|UTC0|l|-sccUTF-8|-p|-slt|-ba|-ir!*"$'\n'"*|--|/a*.zip|"$'\n'"$L|UTC0|l|-sccUTF-8|-p|-slt|-ba|-spd|--|/a*.zip|"
echo 'Path = x' > n/slt; call list a.zip A; is "an entry without its keys" "$R" "1 the tool listed something that is not understood"
{ e x; echo 'Size = 7'; } > n/slt; call list a.zip A; is "a key behind the remark is no key" "$R ${A_size[*]}" "0 1 0"
{ e x | sed 's/^Encrypted.*/&\nSize = 7/'; } > n/slt; call list a.zip A; is "a key twice" "$R" "1 the tool listed something that is not understood"
e 'e\f' | sed 's/^Host OS.*/Host OS = FAT/' > n/slt; call list a.zip A; is "a backslash of DOS is a folder's end on every system" "$R ${A_name[*]} ${A_raw[1]}" '0 2 e e/f e\f'
e x > n/slt; echo 7 > n/rclf; call list a.zip A; is "the first call failed" "$R" "1 the tool listed something that is not understood"; rm n/rclf
echo 1 > n/rc; e x > n/slt; call list a.zip A; is "status 1" "$R" "1 the tool failed, status 1"
echo 2 > n/rc; echo 'ERROR: a.7z : Can not open encrypted archive. Wrong password?' > n/lf; call list a.7z A; is "status 2, encrypted names" "$R" "1 the names in it are encrypted"
echo 255 > n/rc; call list a.7z A; is "status 255" "$R" "1 the tool failed, status 255"

kt_test_section "011: too much, and two shown as one"
echo 0 > n/rc; : > n/lf
BIG="1 its names are too long or too many to be listed"
printf -v x '%4096s' ''; x=${x// /x}
# rarlink NAME TARGET [HARD]: a link as one of a rar is shown
rarlink() { e "$1" | sed '/^Comment/,$d'; printf '%s\n' "Symbolic Link = $2" "Hard Link = ${3-}" ''; }
e "$x" > n/slt; call list a.zip A; is "a name of 4096 bytes" "$R" "0 1"
e "x$x" > n/slt; call list a.zip A; is "of 4097, the last entry" "$R" "$BIG"
{ e "x$x"; e b; } > n/slt; call list a.zip A; is "... the first" "$R" "$BIG"
rarlink l "x$x" > n/slt; call list a.rar A; is "a link's target of 4097" "$R" "$BIG"
rarlink l '' "x$x" > n/slt; call list a.rar A; is "a hard link's" "$R" "$BIG"
{ e a/b/c/d; e e; } > n/slt; MAX=("${__TAR_MAX[@]}")
__TAR_MAX[1]=25; call list a.zip A; is "all names together" "$R" "0 5"
__TAR_MAX[1]=24; call list a.zip A; is "... one byte more" "$R" "$BIG"
echo 'Path = 123' > n/lf; __TAR_MAX[1]=27; call list a.zip A; is "... those of the first call too" "$R" "$BIG"; : > n/lf
__TAR_MAX=("${MAX[@]}"); __TAR_MAX[2]=5; call list a.zip A; is "as many entries as may be" "$R" "0 5"
__TAR_MAX[2]=4; call list a.zip A; is "... one more" "$R" "$BIG"
__TAR_MAX=("${MAX[@]}")
{ e ./s; e s; e t; e t; } > n/slt; call list a.zip A; is "two names shown as one" "$R[${A_flag[*]}]" "0 2[n ]"
# a hard link to a folder that is only a part of names
{ e d/x; rarlink h '' d; } > n/slt
call list a.rar A; rows A name kind flag; is "a hard link to a folder without an entry" "$R" $'d|d|v\nh|f|h\nd/x|f|'

kt_test_section "011: names a 7-Zip cannot be asked for"
# asked DIR BANNER: R = the flags of a CR, a character beyond U+FFFF, `*` and `?`
E=$'\360\237\230\200'
asked() {
    fake "$1" 7z "$2"; { e $'c\rx'; e "$E"; e 'a*'; e 'b?'; e aux; } > "$1/slt"; plain "5 files" > "$1/plain"
    KCL_7Z=$TMP/$1/7z; call list a.zip A; R=''
    for i in "${!A_name[@]}"; do n=${A_name[i]/"$E"/@}; R+=" ${n//$'\r'/.}=${A_flag[i]}"; done
}
for v in 9.20 21.07 23.01 24.08; do asked "v$v" "7-Zip (z) $v (x64) : Copyright (c)"; is "$v: beyond U+FFFF" "$R" " a*= aux= b?= c.x=n @=n"; done
for v in 24.09 25.01 26.00 100.01; do asked "v$v" "7-Zip (z) $v (x64) : Copyright (c)"; is "$v: only the CR" "$R" " a*= aux= b?= c.x=n @="; done
asked pz "$P7"; is "p7zip: patterns" "$R" " a*=n aux= b?=n c.x=n @="

kt_test_section "011: p7zip"
KCL_7Z=$TMP/p/7z
# p7 WHAT WANT COUNTED: the listing of p/slt
p7() { plain "$3" > p/plain; unset -v ${!A_*}; call list a.zip A; if [[ $R == 0* ]]; then rows A name kind size flag; fi; is "$1" "$R" "$2"; }
ODD="1 the tool listed something that is not understood"
{ e a 1; e $'n\nl' 2; e $'n\n\nE 0' 3; e $'t\tb\nx = y\n' 4; } > p/slt
p7 "a line feed in names" $'a|f|1|\nn<L><L>E 0|f|3|n\nn<L>l|f|2|n\nt<T>b<L>x = y<L>|f|4|n' "4 files"
{ e d/a 1; e b 2; } | sed 's/^Path = d.*/Path = d/; 1,3s/^Folder = -/Folder = +/' > p/slt
p7 "files and folders are counted" $'b|f|2|\nd|d||' "1 files, 1 folders"
p7 "more counted than listed" "$ODD" "3 files"
p7 "fewer" "$ODD" "1 files"
p7 "warnings behind it" $'b|f|2|\nd|d||' $'1 files, 1 folders\n\nWarnings: 1'
# (p7 has a line of dashes in front of the first line)
e $'x\n-------\n 9 files' > p/slt
p7 "a forged sum in a name" "x<L>-------<L> 9 files|f|0|n" $'x\n-------\n 9 files\n------- ----\n 2026-07-01 08:00:00  0  0  1 files\n\nWarnings: 1'
p7 "... and no true one" "$ODD" $'x\n 1 files\n-------'
{ e $'\357\277\275s'; e $'\357\277\274s'; e $'\356\276\200'; } > p/slt; p7 "a character that stands for none" $'\356\276\200|f|0|n\n\357\277\274s|f|0|\n\357\277\275s|f|0|n' "3 files"
p7 "nothing counted" "$ODD" "nothing"
{ e a; e $'x\nFolder = -\nSize = 0\nModified = \n\nPath = forged'; } > p/slt
p7 "a whole forged entry" "$ODD" "2 files"
for i in 'Folder = +' 'Size = 5' 'Modified = 2000-01-01 00:00:00' 'Attributes = D' 'Comment = x' 'Encrypted = +'; do
    e "x"$'\n'"$i" > p/slt
    p7 "a forged key: $i" "$ODD" "1 files"
done
{ e a 1 $'one\nSize = 5\nCharacteristics = UT:M:1\n\nE 0\ntwo'; e b 2; } > p/slt
p7 "a remark of many lines forges nothing" $'a|f|1|\nb|f|2|' "2 files"
is "... no time either" "${A_mtime[*]}" "1782907200 1782907200"
e $'x\nPath = y' > p/slt; echo 2 > p/rc; p7 "its status comes first" "1 the tool failed, status 2" "1 files"; echo 0 > p/rc
: > p/slt; p7 "nothing in it" "" "0 files"
# before 16 it does not say which times are local ones: then it shows all by the zone, and all are made UTC
: > p/calls; e x > p/slt; p7 "one of now: UTC is asked for" "x|f|0|" "1 files"
[[ $(< p/calls) == *'|UTC0|l|'*'|UTC0|l|'* ]]; is "... in both calls" "$?" 0
fake o 7z "${P7//17.05/15.14}"; KCL_7Z=$TMP/o/7z; plain "1 files" > o/plain
e x | sed '/^Characteristics/d' > o/slt; call list a.zip A; is "an old one: a zip" "$R ${A_mtime[*]}" "0 1 1782907200"
[[ $(< o/calls) != *'UTC0'* ]]; is "... UTC is not asked for" "$?" 0
: > o/calls; printf '%s\n' 'Path = x' 'Size = 0' 'Modified = 2026-07-01 12:00:00' 'Attributes = A' '' > o/slt; call list a.7z A; is "... a 7z" "$R ${A_mtime[*]}" "0 1 1782907200"
[[ $(< o/calls) == *'|UTC0|l|'* ]]; is "... there it is" "$?" 0

tarchive.listJob a.zip W
R=$(printf ' R 0\nL\n%s\nE 0\nmore\n' "$(e x)" | LC_ALL=C awk -v how=p7zip "${W[6]}")
is "a status that is not the last line is none" "${R%%$'\n'*}" "TARCHIVE 1 cut 1 0"

kt_test_section "011: unzip"
export KCL_7Z=/nowhere/7z
# unz DIR TEXT: an unzip that says TEXT
unz() { mkdir -p "$1"; printf '#!/bin/sh\necho "%s"\n' "$2" > "$1/unzip"; chmod +x "$1/unzip"; }
unz u 'UnZip 6.00 of 20 April 2009, by Info-ZIP.'; unz bsd 'Usage: unzip [-aCcfjLlnopqtuvy] [-d dir] zipfile'; unz busy 'BusyBox v1.37 Usage: unzip [-lnojpqK] FILE'; unz what hello
KCL_UNZIP=$TMP/u/unzip
for a in list extract test; do call can zip $a; is "zip $a" "$R" "0 "; done
KCL_UNZIP=/nowhere/unzip; call can zip list; is "without it: list" "$R" "0 "
for a in extract test create add delete rename; do call can zip $a; is "... $a: the reason is that of 7-Zip, the driver to have" "$R" "1 KCL_7Z names no 7-Zip: /nowhere/7z"; done
unset -v KCL_UNZIP
R=$(PATH=$TMP/u; tarchive.can zip extract); is "unzip in PATH" "$?" 0
R=$(PATH=$TMP/none; tarchive.can zip extract); is "none" "$?" 1
# (which one of PATH, and is it Info-ZIP's)
whichu() { R=$(PATH=$1; tarchive._unzip && printf '%s|%s' "${__TAR_UNZIP[path]}" "${__TAR_UNZIP[info]}"); }
whichu "$TMP/u"; is "Info-ZIP's" "$R" "$TMP/u/unzip|1"
whichu "$TMP/bsd:$TMP/u"; is "FreeBSD's" "$R" "$TMP/bsd/unzip|"
whichu "$TMP/busy:$TMP/what:$TMP/u"; is "that of busybox and one that is none are passed over" "$R" "$TMP/u/unzip|1"
KCL_UNZIP=$TMP/busy/unzip; R=$(tarchive._unzip || printf '%s' "$REPLY"); is "KCL_UNZIP names one that is none" "$R" "KCL_UNZIP names no unzip: $TMP/busy/unzip"
kt_test_log "011_Fake7z.sh completed"
