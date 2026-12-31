#!/usr/bin/env bash
# Zip - a zip's own directory, as it is read where there is no 7-Zip: names, kinds,
# sizes, times, modes, flags; what may stand around it; what is refused, and why.
source "$(dirname "${BASH_SOURCE[0]}")/tar_testlib.sh"
t_init Zip "$0" "$@"
cd "$TMP" || exit 1
export KCL_7Z=/nowhere/7z TZ=UTC0
D=1782907200    # the time of an entry that has no other one: 2026-07-01 12:00
U8=$'\320\237\321\200.txt'

zinit
ze f d='some data' os=3 mode=100640; ze d/ os=3 mode=40755; ze d/x os=3 mode=100755 d=x; ze l os=3 mode=120777 d=../f; ze p os=3 mode=10644; ze c os=3 mode=20644
ze s os=3 mode=106755; ze none os=3; ze nokind os=3 mode=644; ze m os=19 mode=100600; ze D a=16; ze dos a=32; ze E/ ; ze 'H\g' ; ze bare/ os=3 mode=100644
zend > t.zip
listing "kinds, sizes, modes" t.zip 'D|d|||D||
E|d|||E/||
H|d|||||v
bare|d||644|bare/||
c|o||644|c||
d|d||755|d/||
dos|f|0||dos||
f|f|9|640|f||
l|l||777|l||
m|f|0|600|m||
nokind|f|0|644|nokind||
none|f|0||none||
p|o||644|p||
s|f|0|6755|s||
H/g|f|0||H\g||n
d/x|f|1|755|d/x||' kind size mode raw link flag
[[ ${A_mtime[*]} == "$D $D  $D"* ]]; is "times of DOS" "$?" 0
[[ ${A_name[8]}${A_ld[8]} == l ]]; is "where a link of a zip leads is not known" "$?" 0

zinit
xut 1000000000; ut=$R; xnt 1100000000; nt=$R; xux 1200000000; ux=$R; xnt -86400; old=$R
les 2 $(( 0x5455 )) 2 5 1 2 4 5; atime=$R; les 2 1 2 8 8 5000000000; big=$R; les 2 4919 2 3 1 1 1 2 1 3; other=$R; les 2 $(( 0x5455 )) 2 200 1 1 4 7; long=$R
ze ut x="$ut"; ze nt x="$nt"; ze ux x="$ux"; ze ut+nt x="$ut$nt"; ze ux+ut x="$ux$ut"; ze old x="$old"; ze atime x="$atime"; ze other x="$other$ut"
ze long x="$long"; ze rest x="$ut\\001"; ze big u=4294967295 x="$big"; ze 'big?' u=4294967295 x="$ut"; xnt 300000000000; ze far x="$R"; ze late x="${ut%"${ut: -16}"}\\000\\000\\000\\220"
zend > t.zip
listing "the extra fields: the times that are exact, the first is NTFS; a size of more than 4 GB" t.zip "atime|$D|0
big|$D|5000000000
big?|1000000000|4294967295
far|$D|0
late|2415919104|0
long|$D|0
nt|1100000000|0
old|-86400|0
other|1000000000|0
rest|1000000000|0
ut|1000000000|0
ut+nt|1100000000|0
ux|1200000000|0
ux+ut|1000000000|0" mtime size

zinit
for i in "0 0" "33 0" "65535 65535" "$(( 45 << 9 | 2 << 5 | 29 )) 0" "$(( 44 << 9 | 2 << 5 | 29 )) 0" "$(( 45 << 9 | 4 << 5 | 31 )) 0" "$(( 45 << 9 | 13 << 5 | 1 )) 0" "$(( 45 << 9 | 32 )) 0" \
    "$(( 45 << 9 | 33 )) $(( 24 << 11 ))" "$(( 45 << 9 | 33 )) $(( 60 << 5 ))" "$(( 45 << 9 | 33 )) 30" "$(( 45 << 9 | 12 << 5 | 31 )) $(( 23 << 11 | 59 << 5 | 29 ))"; do
    ze "$(( 10 + ZN ))" y="${i% *}" t="${i#* }"
done
zend > t.zip
listing "days and hours that are none have no time" t.zip '10|
11|315532800
12|
13|
14|1709164800
15|
16|
17|
18|
19|
20|
21|1767225598' mtime

kt_test_section "008: names"
C=$'\r'
N=(' lead' 'trail ' -dash @at 'a[1].txt' a1.txt "$U8" $'t\tb' $'l\nf' "c${C}r" "cr$C" 'a -> b' 'q"q' '*?' 'b\s' 'b\' $'\a1' $'\b' $'\001\177'
    $'bad\377' $'\303' CASE case END 'E 0' 'Path = x' 'Size = 5' '%s' '$(id)' '`' '#' '~' 10 9 1e1 010 'two  blanks' 'E bad')
zinit
for n in "${N[@]}"; do ze "$n" os=3; ze "D/$n/x" os=3; done
zend > t.zip
unset -v ${!A_*}; call list t.zip A
is "as many as there are" "$R" "0 $(( ${#N[@]} * 3 + 1 ))"
bad='' got=0
for (( i = 0; i < ${#A_name[@]}; i++ )); do
    n=${A_name[i]}
    for m in "${N[@]}"; do
        if [ "$n" = "$m" ] || [ "$n" = "D/$m/x" ]; then got=$(( got + 1 )); [ "${A_raw[i]}" = "$n" ] || bad+=" raw[$n]"; fi
    done
done
for m in "${N[@]}"; do for n in "${A_name[@]}"; do [ "$n" = "$m" ] && continue 2; done; bad+=" none[$m]"; done
is "each name, as a file and as a folder's" "$got$bad" "$(( ${#N[@]} * 2 ))"

U=u
if (( ! WIN )); then U=''; fi
zinit
ze "$U8" os=3; ze "D$U8" fl=2048; ze "m$U8" os=19; ze $'\217.txt'; ze $'u\377' os=3; ze $'t\tb' os=3; ze $'x\177' os=3; ze 'b\s' os=3; ze 'q*' os=3; ze 'a[1]' os=3; ze -d os=3
ze 'v\*/x' os=3; ze $'y\t/plain' os=3; ze 'plain/t\001' os=3 raw=1; ze 'n\000l' os=3 raw=1; ze "$U8.d/z" os=3
zend > t.zip
w='' q=''
if (( WIN )); then w=n q=u; fi
listing "the names unzip cannot be asked for" t.zip "-d|
D$U8|n
a[1]|
b\\s|${q}n
m$U8|n
n?l|n
plain|v
q*|$w
t<T>b|n
u"$'\377'"|n
v\\*|${q}nv
x"$'\177'"|n
y<T>|nv
"$'\217'".txt|n
$U8|
$U8.d|v
plain/t"$'\001'"|n
v\\*/x|${q}n
y<T>/plain|n
$U8.d/z|" flag

zinit
ze $'\303\251' os=3; ze $'\337\277' os=3; ze $'\340\240\200' os=3; ze $'\355\237\277' os=3; ze $'\356\200\200' os=3; ze $'\360\220\200\200' os=3; ze $'\364\217\277\277' os=3
# (unzip on Windows cannot be asked for the last two)
w="0 7[      ]"; if (( WIN )); then w="0 7[     n n]"; fi
zend > t.zip; call list t.zip A; is "what is UTF-8" "$R[${A_flag[*]}]" "$w"
zinit
ze $'\301\277' os=3; ze $'\340\237\277' os=3; ze $'\355\240\200' os=3; ze $'\355\277\277' os=3; ze $'\360\217\277\277' os=3; ze $'\364\220\200\200' os=3; ze $'\365\200\200\200' os=3
zend > t.zip; call list t.zip A; is "what is none: too long, half a pair, behind the last character" "$R[${A_flag[*]}]" "0 7[n n n n n n n]"

zinit
for i in 0 3 5 16 19 30; do ze "l$i" os="$i" mode=120777 d=x; ze "l$i/x" os=3; done; zend > t.zip; call list t.zip A
is "a link is one from every system, and what is below it unsafe" "${A_kind[*]} ${A_flag[*]}" "l l l l l l f f f f f f       u u u u u u"

# (two names shown as one: which one would the tool take)
zinit
ze 'a\000b' raw=1 os=3 d=1; ze 'a?b' os=3 d=22; ze ./s os=3; ze s os=3; ze t os=3; ze t os=3 d=1; ze v os=3; ze .//v os=3; ze .//v os=3; zend > t.zip
call list t.zip A; is "two names shown as one" "$R[${A_name[*]}][${A_size[*]}][${A_flag[*]}]" "0 4[a?b s t v][2 0 1 0][nt nt t nt]"

zinit
ze Link os=3 mode=120777 d=/; ze link/x os=3; ze LINK/s/y os=3; ze File os=3; ze file/z os=3; ze other/x os=3; zend > t.zip
call list t.zip A; r=''
for i in "${!A_name[@]}"; do case ${A_name[i]} in link/x|LINK/s|LINK/s/y|file/z|other/x) r+="${A_name[i]}:${A_flag[i]} " ;; esac; done
if (( __TAR_FOLD )); then is "below a link or a file written in other letters" "$r" "LINK/s:uv LINK/s/y:u file/z:u link/x:u other/x: "
else is "other letters are another name" "$r" "LINK/s:v LINK/s/y: file/z: link/x: other/x: "; fi
(( ! __TAR_FOLD )) || { __TAR_FOLD=0; call list t.zip A; __TAR_FOLD=1; is "... (as elsewhere)" "${A_flag[*]//v/}" "          "; }

kt_test_section "008: too much"
BIG="its names are too long or too many to be listed"
printf -v n '%4096s' ''; n=${n// /x}
zinit; ze "$n"; zend > t.zip; call list t.zip A; is "a name of 4096 bytes" "$R" "0 1"
zinit; ze ok; ze "x$n"; zend > t.zip; A_name=(kept); call list t.zip A; is "of 4097" "$R ${A_name[*]}" "1 $BIG kept"
MAX=("${__TAR_MAX[@]}")
zinit; ze a/b/c/d; ze e; zend > t.zip
# (its folders count: 1 + 3 + 5 + 7 bytes, 7 for the raw name; 2 for e)
__TAR_MAX[1]=25; call list t.zip A; is "all names together" "$R" "0 5"
__TAR_MAX[1]=24; call list t.zip A; is "... one byte more" "$R" "1 $BIG"
__TAR_MAX=("${MAX[@]}"); __TAR_MAX[2]=5; call list t.zip A; is "as many entries as may be" "$R" "0 5"
__TAR_MAX[2]=4; call list t.zip A; is "... one more" "$R" "1 $BIG"
tarchive.listJob t.zip W > /dev/null; is "... nothing on stderr" "$("${W[@]}" 2>&1)" $'TARCHIVE 1 big 0 0\nEND'
__TAR_MAX=("${MAX[@]}")

# the UTF-8 name of a field of its own; its check is the CRC-32 of the other one
zinit
crc=$(printf '\217\340.txt' | gzip -c 2>/dev/null | tail -c 8 | od -An -tu4 -N4)
if [[ -n ${crc// /} ]]; then
    # (a plain one with another beside it: which one unzip takes is not known)
    zinit; xup "$U8" "$(( crc ))"; ze $'\217\340.txt' x="$R"; xup lie 5; ze b x="$R"; xup abd $(( 0x352441c2 )); ze abc os=3 x="$R"; zend > t.zip
    zinit; ze a; for i in {0..39}; do xnt $(( 1700000000 + i * 7919 )); ze "$i" x="$R"; done; zend > s.zip
    call list s.zip B; bad=''
    for i in "${!B_name[@]}"; do [[ ${B_name[i]} == a || ${B_mtime[i]} == $(( 1700000000 + B_name[i] * 7919 )) ]] || bad+=" ${B_name[i]}"; done
    is "times of NTFS, to the second" "$R$bad" "0 41"
    listing "the name in UTF-8 beside another one, when it belongs to it" t.zip "abd|n
b|
$U8|n" flag
else skip "the name in UTF-8" "no gzip for the CRC"; fi

zinit
ze ../up; ze /abs; ze a/../b; ze l os=3 mode=120777; ze l/evil; ze twice d=1; ze twice d=22; ze f; ze f/x; ze ./dot//x; ze ./
zend > t.zip
listing "hostile: absolute, .., below a link and a file, twice" t.zip '..|d||uv
/|d||uv
a|d||v
dot|d||v
f|f|0|
l|l||
twice|f|2|t
../up|f|0|u
/abs|f|0|u
a/..|d||uv
a/../b|f|0|u
dot/x|f|0|
f/x|f|0|u
l/evil|f|0|u' kind size flag

kt_test_section "008: around the directory"
zinit; ze a d=abc fl=1; ze b/c d=12345; ze n d=x fl=8
W='a|3|e
b||v
n|1|
b/c|5|'
zend > t.zip; listing "encrypted" t.zip "$W" size flag
call kindOf t.zip; is "its kind" "$R $REPLY" "0 zip name"
zend c='any text' > c.zip; listing "a comment" c.zip "$W" size flag
{ printf MZ; zeros 700; zend; } > p.zip; listing "something in front" p.zip "$W" size flag
{ zend; zeros 700; } > e.zip; listing "something behind" e.zip "$W" size flag
{ zend z64=1; } > 64.zip; listing "zip64" 64.zip "$W" size flag
{ printf MZ; zeros 300; zend z64=1 c=xyz; } > 64p.zip; listing "zip64, in front and a comment" 64p.zip "$W" size flag
{ zend; zend n=0 len=0 | tail -c 22; } > two.zip; call list two.zip A; is "two zips, one behind the other: 7-Zip would take the first" "$R" "1 it is several zips one behind the other"
{ printf X; cat two.zip; } > x2.zip; call kindOf x2.zip; is "... (with anything else in front it is none)" "$R" "1 "
{ printf MZ; zend; } > mz.zip; listing "a start that is not where the record says, behind a program" mz.zip "$W" size flag
# (its two last bytes say 65535 more)
zend c='PK\005\006\000\000\000\000\000\000\000\000\000\000\000\000\000\000\000\000\377\377' > fake.zip; listing "a last record that does not fit is none" fake.zip "$W" size flag
{ zend | head -c 60000; } > "./-x ' \$(id) é.zip"; listing "a file's odd name" "-x ' \$(id) é.zip" "$W" size flag
zinit; zend > 0.zip; call list 0.zip A; is "an empty zip" "$R ${#A_name[@]}" "0 0 0"

kt_test_start "a comment of 64 KiB"
{ zinit; ze a; printf -v c '%65535s' ''; zend c="$c" > t.zip; } 2>/dev/null
call list t.zip A
if [[ $R == "0 1" ]]; then kt_test_pass ok; else kt_test_fail "$R"; fi

for i in "MZ exe" "\\177ELF elf" "#!/bin/sh\\n sh"; do
    { printf "${i% *}"; zeros 99; } > "none.${i##* }"
    zinit; ze a; { cat "none.${i##* }"; zend; } > "with.${i##* }"
    call kindOf "none.${i##* }"; is "${i##* }: no archive" "$R $REPLY" "1  not an archive that is known here"
    call kindOf "with.${i##* }"; is "${i##* }: a zip behind it" "$R $REPLY" "0 zip content"
    listing "... listed" "with.${i##* }" 'a|0' size
done
zinit; ze a; { printf 'X'; zend; } > x.dat; call kindOf x.dat; is "anything else in front is none" "$R" "1 "
{ printf MZ; zeros 9; zend n=0 len=0 | tail -c 22; } > e.exe; call kindOf e.exe; is "a program with an empty zip's end" "$R" "0 zip"
{ printf MZ; zeros 99; zend n=1 len=46 | tail -c 22; } > e.exe; call kindOf e.exe; is "a program with an end and no directory" "$R" "1 "

kt_test_section "008: refused"
B="the directory at its end is cut off or damaged"
no() { call list "$2" A; is "$1" "$R" "1 $3"; }
zinit; ze a d=abc; ze b/c d=12345; zend > t.zip
s=$(wc -c < t.zip)
unset -v ${!A_*}; A_name=(kept)
for i in 1 21 22 23 60 $(( s - 34 )); do head -c $(( s - i )) t.zip > cut.zip; no "cut off, $i bytes" cut.zip "$B"; done
is "... and no array is touched" "${A_name[*]}" kept
{ printf 'PK\003\004'; zeros 60; } > t.zip; no "no end at all" t.zip "$B"
for i in n=1 n=3 n=0 len=10 len=0 len=99 len=101 len=5000 len=4294967294; do zend "$i" > t.zip; no "a lie: $i" t.zip "$B"; done
zend z64=1 n=3 > t.zip; no "zip64, a lie: n=3" t.zip "$B"
zend z64=1 len=1152921504606846975 > t.zip; no "zip64, a lie: a huge length" t.zip "$B"
zend z64=1 len=-1 > t.zip; no "zip64, the hugest one" t.zip "$B"
for i in disk=1 cdisk=1 here=1; do
    zend "$i" > t.zip; no "in several parts: $i" t.zip "it is one part of an archive in several"
    zend z64=1 "$i" > t.zip; no "zip64 in several parts: $i" t.zip "it is one part of an archive in several"
done
zend z64=1 > t.zip; R=''; les 8 45; n=$R; les 8 44; o=$R
# (the length of the zip64 record itself, 98 bytes before the end, after its sign)
{ head -c $(( $(wc -c < t.zip) - 94 )) t.zip; printf "$n"; tail -c 86 t.zip; } > u.zip; no "zip64 of another form" u.zip "its zip64 directory has a form that is not known here"
{ head -c $(( $(wc -c < t.zip) - 94 )) t.zip; printf "$o"; tail -c 86 t.zip; } > u.zip; call list u.zip A; is "... (the same with the right one)" "$R" "0 3"
for i in "28 a name" "30 an extra field" "32 a comment"; do
    ze_=$ZC; k=${i%% *}; ZC=${ZC:0:k * 4}'\377\177'${ZC:k * 4 + 8}
    zend > t.zip; no "a lie: the length of ${i#* }" t.zip "$B"
    ZC=$ze_
done

ze_=$ZC
ZC=$ze_'\170\170\170\170\170'; zend > t.zip; no "more in the directory than its entries" t.zip "$B"
# (the first one has 47 bytes)
ZC=${ze_:0:48 * 4}'\121'${ze_:49 * 4}; zend > t.zip; no "a second entry without its sign" t.zip "$B"
ZC=$ze_; zend > t.zip; call list t.zip A; is "... with it" "$R" "0 3"

kt_test_start "under set -euCf, in a child"
out=$("$BASH" -c "set -euCf; source '$UNIT'; tarchive.list c.zip A; tarchive.listJob c.zip W; printf '%s ' \"\$RESULT\" \"\${A_name[@]}\"" 2>&1)
if [[ $out == *" a b n b/c " ]]; then kt_test_pass ok; else kt_test_fail "$out"; fi
kt_test_log "008_Zip.sh completed"
