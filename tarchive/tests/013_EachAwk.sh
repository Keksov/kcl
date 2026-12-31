#!/usr/bin/env bash
# EachAwk - the awk texts for a zip and for the output of 7-Zip, stored here, with each awk that
# is on this system. (That for tar: 007.)
source "$(dirname "${BASH_SOURCE[0]}")/tar_testlib.sh"
t_init EachAwk "$0" "$@"
cd "$TMP" || exit 1
export TZ=UTC0
FIELDS=(name kind size mtime mode link flag)

kt_test_section "013: a zip"
zinit
ze d/ os=3 mode=40755; ze d/f os=3 mode=100640 d=12345; xut 1000000001; ze t os=3 x="$R"; xnt 1000000002; ze n x="$R"
ze 'w\x' a=32; ze l os=3 mode=120777 d=x; ze l/u os=3; ze ../up os=3; ze $'\303\251' os=3; ze $'\303' os=3; ze $'\202'
ze $'l\nf' os=3; ze 'a\000b' raw=1 os=3; ze 'a?b' os=3; ze big u=4294967295 x='\001\000\010\000\000\000\000\000\002\000\000\000'; ze e fl=1 os=3
zend c=remark > t.zip
zipped() { unset -v ${!A_*}; KCL_7Z=/nowhere/7z call list t.zip A; rows A "${FIELDS[@]}"; }
zipped; WANT=$R; printf -v up '%b' '\303\251'
is "the listing" "$(LC_ALL=C sort <<< "$WANT")" "$(LC_ALL=C sort <<EOT
..|d|||||uv
../up|f|0|1782907200|||u
a?b|f|0|1782907200|||nt
big|f|8589934592|1782907200|||
d|d||1782907200|755||
d/f|f|5|1782907200|640||
e|f|0|1782907200|||e
l|l||1782907200|777||
l/u|f|0|1782907200|||u
l<L>f|f|0|1782907200|||n
n|f|0|1000000002|||
t|f|0|1000000001|||
w|d|||||v
w/x|f|0|1782907200|||n
$(printf '\202|f|0|1782907200|||n\n\303|f|0|1782907200|||n\n%s|f|0|1782907200|||' "$up")
EOT
)"
eachAwk "a zip" zipped "$WANT"
# (in a child the reason is printed as well)
printf 'PK\003\004' > bad.zip; bad() { KCL_7Z=/nowhere/7z call list bad.zip A; R=${R%% SAID*}; }
eachAwk "a damaged one" bad "1 the directory at its end is cut off or damaged"
printf -v x '%4097s' ''; zinit; ze "${x// /x}"; ze y; zend > long.zip; long() { KCL_7Z=/nowhere/7z call list long.zip A; R=${R%% SAID*}; }
eachAwk "a name that is too long" long "1 its names are too long or too many to be listed"

kt_test_section "013: what 7-Zip said"
# the words of a listing, for the awk program in them: any script is good enough for a 7-Zip here
printf '#!/bin/sh\necho; echo "7-Zip (z) 26.01 : Copyright"; echo " 0 C  zip  zip  P K"\n' > 7z; chmod +x 7z
KCL_7Z=$TMP/7z call listJob t.zip W; is "the words" "$R" "0 ${#W[@]}"
# en NAME FOLDER SIZE ATTRIBUTES [LINE...]: an entry; the LINEs come after its times
en() { printf 'Path = %s\nFolder = %s\nSize = %s\nPacked Size = 0\nModified = 2026-07-01 15:00:00.1234567\nCreated = \nAttributes = %s\nEncrypted = -\n' "$1" "$2" "$3" "$4"; printf '%s\n' "${@:5}" ''; }
rar() { en "$1" "$2" "$3" "$4" "Symbolic Link = ${5-}" "Hard Link = ${6-}" "Host OS = ${7-Unix}"; }
{
    printf ' Path = l_f\n R 0\nL\n'
    rar 'd' + 0 'D drwxr-xr-x'; rar 'd\f' - 5 'A -rw-r-----'; rar 'd\h' - 0 'A -rw-r-----' '' 'd\f'; rar s - 0 'A lrwxrwxrwx' 'd\f'; rar 's\u' - 1 A
    rar l_f - 2 A; rar $'q\357\200\277' - 3 A; rar $'\356\276\200' - 0 A; rar 'w\x' - 4 A '' '' Windows
    en z - 6 A 'Comment = Size = 3' 'Size = 4' 'Characteristics = NTFS' 'Host OS = FAT'; en y - 7 A 'Comment = ' 'Characteristics = ' 'Host OS = FAT'
    printf '\nE 0\n'
} | sed 's/$/\r/; s/^\(E 0\| R 0\|L\)\r/\1/' > native
{
    printf ' 2026-07-01  9 1  3 files, 1 folders\n R 0\nL\n'
    en d + 0 'D_ drwxr-xr-x' 'Comment = ' 'Characteristics = ' 'Host OS = Unix'; en $'l\nf\n\nE 0' - 2 '_ -rw-r--r--' 'Comment = ' 'Characteristics = UT:MA:1 ux' 'Host OS = Unix'
    en 'b\s' - 3 '_ -rwsr-xr-t' 'Comment = ' 'Characteristics = ' 'Host OS = Unix'; en 'w\x' - 4 A 'Comment = ' 'Characteristics = ' 'Host OS = FAT'
    printf '\nE 0\n'
} > p7zip
said() { unset -v ${!B_*}; LC_ALL=C awk -v win=0 -v zone=0 -v how="$1" -v bias="$2" "${W[6]}" < "$1" > got; call listRead got B; rows B "${FIELDS[@]}"; }
native() { said native 10800; }
p7zip() { said p7zip 0; }
native; WANT=$R
is "native" "$WANT" "$(cat <<EOT
d|d||1782907200|755||
l_f|f|2|1782907200|||n
q?|f|3|1782907200|||
s|l||1782907200|777|d/f|
w|d|||||v
y|f|7|1782918000|||
z|f|6|1782907200|||
$(printf '\356\276\200')|f|0|1782907200|||n
d/f|f|5|1782907200|640||
d/h|f|5|1782907200|640|d/f|h
s/u|f|1|1782907200|||u
w/x|f|4|1782907200|||
EOT
)"
eachAwk "native" native "$WANT"
p7zip; WANT=$R
is "p7zip" "$WANT" $'b\\s|f|3|1782918000|5755||\nd|d||1782918000|755||\nl<L>f<L><L>E 0|f|2|1782918000|644||n\nw|d|||||v\nw/x|f|4|1782918000|||'
eachAwk "p7zip" p7zip "$WANT"
kt_test_log "013_EachAwk.sh completed"
