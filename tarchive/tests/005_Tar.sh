#!/usr/bin/env bash
# Tar - what `list` says of a tar: names, kinds, sizes, times, modes, links; the
# hostile ones; a tar that fails. The tars are written byte by byte (th), so
# each name can be tried on each system.
source "$(dirname "${BASH_SOURCE[0]}")/tar_testlib.sh"
t_init Tar "$0" "$@"
# (all of the file, not indented)
if gnutar "the listing of a tar"; then
cd "$TMP" || exit 1
U8=$'\320\237\321\200.txt'

# lst WHAT WANT FIELD...: t.tar's arrays (name first)
lst() {
    local w=$1 want=$2
    shift 2
    unset -v ${!A_*}
    call list t.tar A
    if [[ $R != "0 ${#A_name[@]}" ]]; then is "$w" "$R" "rc 0"; return; fi
    rows A name "$@"
    is "$w" "$R" "$want"
}

{ th ./ 5; th ./f 0 '' 'some data' 640; th ./d/ 5 '' '' 755; th d/x 0 '' '' 755 0; th ./d/l 2 ../f '' 777; th p 6; th c 3; tend; } > t.tar
lst "kinds, sizes, times, modes, ./ and / taken off" $'c|o||1000000000|644|c|\nd|d||1000000000|755|./d/|\nf|f|9|1000000000|640|./f|\np|o||1000000000|644|p|\nd/l|l||1000000000|777|./d/l|../f\nd/x|f|0|0|755|d/x|' kind size mtime mode raw link

{ for m in 0 1 7 70 700 4755 2755 1777 4644 2644 1666 7000 7777; do th "m$m" 0 '' '' "$m"; done; tend; } > t.tar
lst "modes: s S t T too" $'m0|0\nm1|1\nm1666|1666\nm1777|1777\nm2644|2644\nm2755|2755\nm4644|4644\nm4755|4755\nm7|7\nm70|70\nm700|700\nm7000|7000\nm7777|7777' mode

# (a leap day, the ends of years, a year that is none by 100 and one that is by 400; 8 GB of seconds)
s='' w=''
for m in 0 1 68169599 68169600 68255999 951782400 951868799 951868800 978307199 1709164800 1735689599 2147483648 4107542399 4107542400 8589934591; do
    printf -v n '%011d' "$m"; s+=" $n" w+="$n|$m"$'\n'
done
{ for m in $s; do th "$m" 0 '' '' 644 "$(( 10#$m ))"; done; tend; } > t.tar
lst "times" "${w%$'\n'}" mtime
TZ=America/New_York lst "... whatever the zone" "${w%$'\n'}" mtime

kt_test_section "005: too much"
BIG="1 its names are too long or too many to be listed"
printf -v n '%4096s' ''; n=${n// /x}
long() { th ././@LongLink L '' "$1"; th "${1:0:100}" 0; }
{ long "$n"; tend; } > t.tar; call list t.tar A; is "a name of 4096 bytes" "$R" "0 1"
{ th ok 0; long "x$n"; tend; } > t.tar; call list t.tar A; is "of 4097" "$R" "$BIG"
{ th ././@LongLink K '' "x$n"; th l 2 "${n:0:100}"; tend; } > t.tar; call list t.tar A; is "a link's target of 4097" "$R" "$BIG"
{ th ././@LongLink K '' "x$n"; th h 1 "${n:0:100}"; tend; } > t.tar; call list t.tar A; is "a hard link's" "$R" "$BIG"
{ th a/b/c/d 0; th l 2 xy; tend; } > t.tar
MAX=("${__TAR_MAX[@]}")
# (1 + 3 + 5 + 7 and the raw name's 7; 1, 1 and the target's 2)
__TAR_MAX[1]=27; call list t.tar A; is "all names together" "$R" "0 5"
__TAR_MAX[1]=26; call list t.tar A; is "... one byte more" "$R" "$BIG"
__TAR_MAX=("${MAX[@]}"); __TAR_MAX[2]=5; call list t.tar A; is "as many entries as may be" "$R" "0 5"
__TAR_MAX[2]=4; call list t.tar A; is "... one more" "$R" "$BIG"
__TAR_MAX=("${MAX[@]}")
{ th ./s 0; th s 0; tend; } > t.tar; lst "./s and s are one file" 's|t' flag

kt_test_section "005: names"
# (Git-bash's bash drops a CR written inside the brackets)
C=$'\r'
N=(' lead' 'trail ' -dash @at 'a[1].txt' a1.txt "$U8" $'t\tb' $'l\nf' "c${C}r" "cr$C" 'a -> b' 'x link to y' 'q"q' '*?' 'b\s' 'b\' 'b\ c' '\\' '\t' '\101' $'e\033B' $'\a1' $'\b' $'\001\177'
    $'bad\377' $'\303' CASE case END 'E 0' 'Size = 5' '%s' '$(id)' '`' '#' '~' 10 9 1e1 010 'two  blanks')
{ for n in "${N[@]}"; do th "$n" 0; th "D/$n/x" 0; th "L$n" 2 "$n"; done; tend; } > t.tar
unset -v ${!A_*}; call list t.tar A
is "as many as there are" "$R" "0 $(( ${#N[@]} * 4 + 1 ))"
bad='' got=0
for (( i = 0; i < ${#A_name[@]}; i++ )); do
    n=${A_name[i]}
    for m in "${N[@]}"; do
        if [ "$n" = "$m" ] || [ "$n" = "D/$m/x" ]; then got=$(( got + 1 )); [ "${A_raw[i]}" = "$n" ] || bad+=" raw[$n]"
        elif [ "$n" = "L$m" ]; then got=$(( got + 1 )); [ "${A_link[i]}${A_kind[i]}" = "${m}l" ] || bad+=" link[$n][${A_link[i]}]"
        elif [ "$n" = "D/$m" ]; then got=$(( got + 1 )); [ "${A_kind[i]}${A_flag[i]#u}" = dv ] || bad+=" folder[$n]"; fi
    done
done
is "each name, as a file, in a folder of that name, with a link to it" "$got$bad" "$(( ${#N[@]} * 4 ))"
for d in '' D; do
    call folder A "$d" Q
    printf '%s\0' "${Q_name[@]}" > have; LC_ALL=C sort -z have > want 2>/dev/null
    if [[ ! -s want ]]; then skip "byte order in [$d]" "this sort has no -z"
    else kt_test_start "byte order in [$d]"; if cmp have want >/dev/null 2>&1; then kt_test_pass ok; else kt_test_fail "$(tr '\0' '|' < have | cat -v)"; fi; fi
done
{ th a//b/./c 0; th ././e/. 5; th . 5; tend; } > t.tar
lst "empty parts and . inside" $'a|\ne|././e/.\na/b|\na/b/c|a//b/./c' raw
n=$(printf '%0100d' 0); { th "$n" 0; tend; } > t.tar
lst "a name as long as the field" "$n|$n" raw

kt_test_section "005: links"
{
    th d/ 5; th d/s/ 5; th f 0; th v/x 0
    th d/up 2 ..; th d/top 2 ../..; th d/self 2 .; th d/sib 2 ../d/s; th d/file 2 ../f; th d/no 2 nothing
    th l1 2 d; th l2 2 d/; th l3 2 ./d//s/; th l4 2 l1; th l5 2 l1/s; th l6 2 f/x; th l7 2 v; th l8 2 /d; th l9 2 D; th la 2 no/../d; th lb 2 f/../d
    tend
} > t.tar
lst "where a link leads: 1 a folder, 2 nothing that is here, empty a file or not known" \
    $'d|\nf|\nl1|1\nl2|1\nl3|1\nl4|\nl5|\nl6|2\nl7|1\nl8|2\nl9|2\nla|2\nlb|2\nv|\nd/file|\nd/no|2\nd/s|\nd/self|1\nd/sib|1\nd/top|2\nd/up|1\nv/x|' ld
{ th ./a 0 '' 12345; th b 1 ./a; th c 1 b; th n 1 gone; th l 2 a; th hl 1 l; th 'x y' 1 'a -> b'; tend; } > t.tar
lst "hard links: the first name as in _name, its size; to a link: no file; first name not here" \
    $'a|f|5|./a||\nb|f|5|b|a|h\nc|f|5|c|b|h\nhl|o||hl|l|h\nl|l||l|a|\nn|f||n|gone|h\nx y|f||x y|a -> b|h' kind size raw link flag

kt_test_section "005: hostile"
{ th /etc/passwd 0; th ../up 0; th a/../../b 0; th ..x 0; th x.. 0; th ... 0; tend; } > t.tar
lst "absolute names and .. are unsafe, and so are the folders they make" \
    $'..|uv\n...|\n..x|\n/|uv\na|v\nx..|\n../up|u\n/etc|uv\n/etc/passwd|u\na/..|uv\na/../..|uv\na/../../b|u' flag
{ th C:/x 0; th c:y 0; th 'a\b' 0; th d/C: 0; th CC:x 0; tend; } > t.tar
if (( WIN )); then w=$'C:|uv\nCC:x|\na\\b|u\nc:y|u\nd|v\nC:/x|u\nd/C:|'; else w=$'C:|v\nCC:x|\na\\b|\nc:y|\nd|v\nC:/x|\nd/C:|'; fi
lst "a drive and a \\ are unsafe on the Windows runtimes only" "$w" flag
{ th l 2 /etc; th l/x 0; th l/d/y 0; th f 0; th f/z 0; th g/ 5; th g/ok 0; tend; } > t.tar
lst "below a link, below a file" $'f|f|\ng|d|\nl|l|\nf/z|f|u\ng/ok|f|\nl/d|d|uv\nl/x|f|u\nl/d/y|f|u' kind flag
{ th l 2 /etc; th l/x 0; th l/ 5; tend; } > t.tar
lst "below what was a link first" $'l|d|wt\nl/x|f|u' kind flag
{ th l 0; th l/ 5; th L 2 /etc; th m/ 5; th m/ 5; th n/x 0; tend; } > t.tar
lst "a folder that was a file; one that is there twice; one without an entry" $'L|l|\nl|d|wt\nm|d|t\nn|d|v\nn/x|f|' kind flag
{ th x 0 '' one; th y 0; th ./x 0 '' three 600 7; th d/ 5; th d 0; tend; } > t.tar
lst "an entry twice: the last one" $'d|f|0|1000000000|d\nx|f|5|7|./x\ny|f|0|1000000000|y' kind size mtime raw
{ th 'my lab' V; th 'my lab' 0; tend; } > t.tar
lst "the archive's label is no entry" 'my lab|f' kind
{ th odd Z; th after 0; tend; } > t.tar
lst "a type tar does not know" $'after|f\nodd|o' kind
tend > t.tar; call list t.tar A; is "an empty archive" "$R" "0 0"
{ th a 0; th '' 0; tend; } > t.tar; lst "an entry without a name" "a|f" kind

FAIL="1 the tool failed, status 2"
{ th a 0; th b 0 '' "$(printf '%0900d' 0)"; tend; } > t.tar
head -c 1700 t.tar > c.tar; call list c.tar A; is "cut off in the data of a file" "$R" "$FAIL"
printf 'no archive at all, just a text\n' > c.tar; call list c.tar A; is "no tar" "$R" "$FAIL"
is "the arrays are as they were" "${A_name[*]}" a
# (GNU tar takes the end of the file for the end of the archive there, status 0)
for i in 512 700; do head -c $i t.tar > c.tar; call list c.tar B; is "cut off between two entries or in a header ($i): tar does not say so" "$R ${B_name[*]}" "0 1 a"; done
for k in "tgz gzip" "tbz2 bzip2" "txz xz" "tzst zstd"; do
    p=${k#* } f=t.${k% *}
    if ! type -P "$p" >/dev/null; then skip "a .$f" "no $p here"; continue; fi
    "$p" -c < t.tar > "$f"
    call list "$f" B; is "$f" "$R ${B_name[*]}" "0 2 a b"
    head -c 60 "$f" > "c.$f"
    call list "c.$f" B; is "$f cut off" "$R" "$FAIL"
done

kt_test_section "005: tar's own words"
# a tar that prints what is in the file `say` and ends with the status in `end`
printf '#!/bin/sh\ncase $1 in --version) echo "tar (GNU tar) 9.9"; exit ;; esac\ncat "%s/say"; exit "$(cat "%s/end")"\n' "$TMP" "$TMP" > fake
chmod +x fake
fake() { printf '%s' "$2" > say; echo "$1" > end; KCL_GNU_TAR=$TMP/fake call list t.tar B; rows B name mtime; }
L='-rw-r--r-- 0/0 1 1970-01-01 00:00:01'
fake 0 "$L a"; is "a last line without its LF" "$R" 'a|1'
B_name=(old) B_mtime=(old)
said() { printf '%s' "$3" > say; echo "$2" > end; KCL_GNU_TAR=$TMP/fake call list t.tar B; is "$1" "$R" "$4"; }
said "a line that looks like the status" 2 "$L a"$'\nE 0\n' "$FAIL"
said "... and one after which tar ends well" 0 "E 2"$'\n'"$L a"$'\n' "0 1"
call listJob t.tar W
printf '%s\n' "$L a" 'E 0' "$L b" | LC_ALL=C awk -v win=0 "${W[7]}" > cut.out
call listRead cut.out B; is "ended before tar's status, after a line that looks like it" "$R $(head -1 cut.out)" "1 the listing is cut off TARCHIVE 1 cut 2 0"
said "a line of another form" 0 "$L a"$'\nhello\n' "1 the tool listed something that is not understood"
said "a link without its arrow" 0 "l${L#-} a"$'\n' "1 the tool listed something that is not understood"
said "a hard link without its words" 0 "h${L#-} a"$'\n' "1 the tool listed something that is not understood"
said "killed" 137 "$L a"$'\n' "1 the tool failed, status 137"
fake 0 "-rw-r--r-- 0/0 1     99999999999999 far"$'\n'"-rw-r--r-- 0/0 1 -0005-01-01 00:00:00 old"$'\n'"-rw-r--r-- 0/0 1 1969-12-31 23:59:55.25 neg"
is "times: a number, a year before 1, a part of a second" "$R" $'far|99999999999999\nneg|-5\nold|'
fi
kt_test_log "005_Tar.sh completed"
