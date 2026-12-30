#!/usr/bin/env bash
# Hostile - tars made to write where they should not, or to have less in them
# than they say: what is unpacked, and that the comparison finds the rest. All
# is unpacked two folders deep in a folder of the test (`room`).
source "$(dirname "${BASH_SOURCE[0]}")/tar_testlib.sh"
t_init Hostile "$0" "$@"
source "$(dirname "${BASH_SOURCE[0]}")/../../ttreecmp/ttreecmp.sh"
# (all of the file, not indented)
if gnutar "unpacking a hostile tar"; then
cd "$TMP" || exit 1
umask 022

# all FILE: every entry of FILE asked for, also what is at its top and unsafe; R = the letters, then the
# command's status and what is on the disk
all() {
    local i ST=- r=''
    unset -v ${!A_*} ${!P_*}
    call list "$1" A; S=("${!A_name[@]}"); call pick A tar S P
    for i in "${!P_skip[@]}"; do r+="${A_name[P_skip[i]]}=${P_why[i]} "; done
    call extractJob "$1" A P "$IN" "$TMP/u/w/l" W
    if [[ $R == '0 '* ]]; then ST=0; "${W[@]}" > told 2> told.err || ST=$?; fi
    R="$r: $ST$(cd "$TMP/u" && LC_ALL=C find . ! -path './w/l/*' ! -type d -print | LC_ALL=C sort | tr '\n' ' ' | sed 's/ $//; s/^/ /')"
}

kt_test_section "016: names that lead out"
{ th ok 0 '' 1; th ../up 0 '' 1; th ../../up 0 '' 1; th a/../../up 0 '' 1; th "$TMP/u/abs" 0 '' 1; th a/b 0 '' 1; tend; } > r.tar
room; all r.tar
is "\`..\` and absolute ones are left out" "${R##*: }" "0 ./w/in/a/b ./w/in/ok"
is "... with that letter" "$(printf '%s ' "${P_why[@]}" | tr -d 'u ')" ''
room; unpack r.tar a ok; is "of a folder with one of them, the rest" "$R ${P_why[*]}" "0 whole whole u u u"
if (( WIN )); then
    { th 'C:/x' 0; th 'a\b' 0; th '..\up' 0; th ok 0; tend; } > r.tar
    room; all r.tar; is "Windows: a drive, a backslash" "$R" '..\up=u C:=u a\b=u C:/x=u : 0 ./w/in/ok'
fi

kt_test_section "016: names that look like options and lists"
{ th Big 0 '' 1; th -C../outside 0 '' 2; th --to-command=x 0 '' 3; th @r.tar 0 '' 4; th -T 0 '' 5; th '# x' 0 '' 6; tend; } > r.tar
room; mkdir "$TMP/u/w/outside"
unpack r.tar; is "each is a file of that name" "$R $(ls -A "$TMP/u/w/outside")" "0 whole whole whole whole whole whole "

kt_test_section "016: links"
{ th l 2 ../../out; th l/x 0 '' new; th m 2 "$TMP/u/out"; th m/x 0 '' new; tend; } > r.tar
room; mkdir "$TMP/u/out"; echo old > "$TMP/u/out/x"
unpack r.tar
is "nothing is written through a link" "$(<"$TMP/u/out/x") $(ls -A "$TMP/u/out")" "old x"
S=(0 1 2 3); call pick A tar S P; is "... what is below it is not asked for" "${P_why[*]}" "u u"
# (P made by hand, as if the rule were not there: tar does not do it either)
room; mkdir "$TMP/u/out"; echo old > "$TMP/u/out/x"
printf 'l\0l/x\0m\0m/x\0' > list
call extractJob r.tar A P "$IN" "$TMP/u/w/l" W; W=("${W[@]/#"$TMP/u/w/l/tarchive.1"/$TMP/list}"); "${W[@]}" > out 2>&1
is "... and tar would not" "$(<"$TMP/u/out/x")" old
{ th l 2 ../../out; th l 5 '' '' 755; th l/x 0 '' new; tend; } > r.tar
room; mkdir "$TMP/u/out"; echo old > "$TMP/u/out/x"
unpack r.tar; is "first a link, then a folder" "$(<"$TMP/u/out/x") ${P_why[*]} $(ls -ld "$IN/l" 2>/dev/null | cut -c1)" "old u d"
if links "a link and more"; then
    { th f 0 '' 123; th f 2 ../../out/x; tend; } > r.tar
    room; mkdir "$TMP/u/out"; echo old > "$TMP/u/out/x"
    unpack r.tar; is "first a file, then a link: the last one" "$R $(<"$TMP/u/out/x")" "0 whole old"
    { th f 2 ../../out/x; th f 0 '' 123; tend; } > r.tar
    room; mkdir "$TMP/u/out"; echo old > "$TMP/u/out/x"
    # (tar puts such a link in at its end, over the file, when the file got the inode of what stood for the link)
    unpack r.tar; R+=" $(<"$TMP/u/out/x") $(<"$IN/f")"
    if [[ $R == "0 kind=1 old old" ]]; then w=$R; else w="0 whole old 123"; fi
    is "first a link, then a file: the file, or the comparison tells" "$R" "$w"
fi

kt_test_section "016: hard links"
{ th a 0 '' 123; th h1 1 ../../out/x; th h2 1 "$TMP/u/out/x"; th h3 1 a/../../../out/x; th h4 1 gone; th r1 1 r2; th r2 1 r1; th s 1 s; tend; } > r.tar
room; mkdir "$TMP/u/out"; echo old > "$TMP/u/out/x"; all r.tar
is "to a name outside, to none, in a ring" "$R" "h1=h h2=h h3=h h4=h r1=h r2=h s=h : 0 ./out/x ./w/in/a"
{ th early 1 late; th late 0 '' 123; tend; } > r.tar
room; unpack r.tar early late; is "to a file that comes later: left out, so there is no such item in the copy" "$R ${P_why[*]}" "0 gone whole h"
{ for (( i = 1; i < 20; i++ )); do if (( i == 1 )); then th c1 0 '' 123; else th "c$i" 1 "c$(( i - 1 ))"; fi; done; tend; } > r.tar
room; unpack r.tar c17 c18; is "a chain: 16 are followed" "$R ${P_why[*]} ${#P_help[@]}" "0 whole gone h 16"

kt_test_section "016: twice, and names that fold"
{ th x 0 '' one; th x 0 '' three; tend; } > r.tar
room; unpack r.tar; is "a file twice: the last one" "$R $(<"$IN/x")" "0 whole three"
{ th x 5 '' '' 755; th x/y 0 '' 1; th x 0 '' two; tend; } > r.tar
room; unpack r.tar; is "a folder, then a file" "$R $(<"$IN/x")" "0 whole two"
{ th CASE 0 '' one; th case 0 '' one; th D/ 5 '' '' 755; th D/a 0; th d/ 5 '' '' 755; th d/b 0; tend; } > r.tar
room; mkdir "$TMP/low"; if [[ -e $TMP/LOW ]]; then fold=1; else fold=0; fi
unpack r.tar CASE case; r=$R; unset -v 'A_name'; room; unpack r.tar D d
if (( fold )); then
    is "one file of two names: not complete" "$r" "0 error alias error alias"
    is "... one folder" "$R" "0 alias alias +D/b"
else is "two files whose names fold elsewhere" "$r|$R" "0 whole whole|0 whole whole"; fi
{ th d/ 5 '' '' 755; th d/CASE 0 '' one; th d/case 0 '' one; tend; } > r.tar
room; unpack r.tar
if (( fold )); then is "... inside an item" "$R" "0 missing=1"; else is "... inside an item" "$R" "0 whole"; fi

if (( fold )); then
    { th X 0 '' AAAAA; th x 0 '' BBBBB; th d/ 5 '' '' 755; th d/h 1 x; th ok 0 '' 1; tend; } > r.tar
    room; unpack r.tar X d ok; is "one that a hard link brings is another's file here: not complete" "$R $(<"$IN/X")" "0 error error whole BBBBB"
    { th D/ 5 '' '' 755; th D/a 0 '' AAAAA; th d/ 5 '' '' 755; th d/a 0 '' BBBBB; th D/b 0 '' 1; tend; } > r.tar
    room; unpack r.tar D/a d D/b; is "... nor a file of a folder that is another one's too" "$R $(<"$IN/D/a")" "0 error error whole BBBBB"
fi

kt_test_section "016: less than it says"
# (the listing of one tar, the data of another: as if it had changed, or lied)
{ th d/ 5 '' '' 755; th d/a 0 '' 12345; th d/b 0 '' 123; th l 0 '' 1; tend; } > r.tar
{ th d/ 5 '' '' 755; th d/a 0 '' 1234; th d/b 5 '' '' 755; th l 0 '' 1; tend; } > s.tar
room; call list r.tar A; sel d l; call pick A tar S P
call extractJob s.tar A P "$IN" "$TMP/u/w/l" W; ST=0; "${W[@]}" > out 2>&1 || ST=$?; compared
is "another size, another kind: status 0, not complete" "$R" "0 kind=1 size=1 whole"
{ th a 0 '' 1; th b 0 '' "$(printf '%0900d' 0)"; th c 0 '' 1; tend; } > r.tar; head -c 2200 r.tar > s.tar
room; call list r.tar A; sel a b c; call pick A tar S P
call extractJob s.tar A P "$IN" "$TMP/u/w/l" W; ST=0; "${W[@]}" > out 2>&1 || ST=$?; compared
is "cut off in the data of a file" "$R" "2 whole size=1 missing=1"
head -c 2560 r.tar > s.tar
room; call extractJob s.tar A P "$IN" "$TMP/u/w/l" W; ST=0; "${W[@]}" > out 2>&1 || ST=$?; compared
is "cut off between two entries" "${R#* }" "whole whole missing=1"
fi
kt_test_log "016_Hostile.sh completed"
