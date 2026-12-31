#!/usr/bin/env bash
# Add - sources put into tars made byte by byte, by the command of addJob: what
# stays has the same bytes, what is new comes behind it; what gives way; the folder
# they are put into, by names of all signs. (Global headers, links, compressions: 026;
# the statuses, the refusals and the words: 027.)
source "$(dirname "${BASH_SOURCE[0]}")/tar_testlib.sh"
t_init Add "$0" "$@"
source "$(dirname "${BASH_SOURCE[0]}")/../../ttreecmp/ttreecmp.sh"
# (all of the file, not indented)
if gnutar "adding to a tar"; then
cd "$TMP" || exit 1
umask 022
added

kt_test_section "025: behind what is there"
ok "one file" "z x S" "z x S" 1 '' f
listing "... it is the last one, with what it has" "$O" $'f|f|5\nsparse|f|20480\nx|f|700\nz|f|3' kind size
ok "a folder with all that is in it, an empty file, an empty folder" "z V" "z V" 1 '' d none e
rows B name kind size; is "... is there" "$R" $'d|d|\ne|d|\nnone|f|0\nz|f|3\nd/in|f|6\nd/s|d|\nd/s/new|d|\nd/s/new/a|f|1'
ok "to an archive with nothing in it" "" "" 1 '' f d
ok "behind a long one" "z big x" "z big x" 1 '' f
{ cat p.z; tend; dat 700; } > t.tar; call list t.tar A; STAY=(z); add 1 '' f; is "what is behind the end is not taken over" "$R $(grep -c xxx "$O")" "0 0 0 2 0"
for i in 1 17 18 19 20; do
    old z; { cat p.z; for (( j = 0; j < i; j++ )); do hd "n$j" 0 0 ''; done; tend; } > t.tar; call list t.tar A; add 1 '' f
    if [[ $R != "0 0 0 $(( i + 2 ))" ]]; then break; fi
done
is "every length of what is there" "$i $R" "20 0 0 0 22"

kt_test_section "025: into a folder"
ok "with an entry" "z d din" "z d din" 1 d f
listing "... one folder d in the listing" "$O" $'d|d\nz|f\nd/f|f\nd/in|f' kind
ok "without one" "vx vwy" "vx vwy" 1 v/w f d
ok "that is called ./e2 there" "e2 z" "e2 z" 1 e2 f
listing "... one folder" "$O" $'e2|d|./e2/\nz|f|z\ne2/f|f|e2/f' kind raw
ok "a deeper one, by a folder of the same name" "d ds dsx" "d ds dsx" 1 d/s d
T=(' lead' 'a  b' $'t\tb' $'l\nf' $'c\r' $'\a1' $'\b\a2' $'bad\377' $'\303\251' '*' '[a]' '%s' '&' 'a&b' 'x|y' 'a,b;c' '^$' 's|a|b|g' '#' '-C' '--x' "q'q" '"' '$(id)' '~')
if (( ! WIN )); then T+=('b\s' '\' '\1' '\&' '\L\U' 'e\' '\n' '\|' '&\'); fi
x='' y=''; for n in "${T[@]}"; do x+=/$n y=/$n$y; done
{ hd "a/" 5 0 ''; lk L "${x#/}/"; hd x/ 5 0 '' 257 'ustar  '; lk L "${y#/}/"; hd y/ 5 0 '' 257 'ustar  '; tend; } > t.tar
call list t.tar A; STAY=()
for n in "${x#/}" "${y#/}"; do
    # (each folder on the way is one of the listing, without an entry)
    add 1 "$n" f d; is "names of all signs, one in the other" "$R ${#A_name[@]}" "0 0 0 $(( ${#A_name[@]} + 6 )) $(( ${#T[@]} * 2 + 1 ))"
    bad=missing; for i in "${!B_name[@]}"; do if [ "${B_raw[i]}" = "$n/d/s/new/a" ]; then bad=''; fi; done; is "... by the right name" "$bad" ''
done

kt_test_section "025: what gives way"
ok "a file for a file" "f z" "z" 1 '' f
ok "... of two spellings, and stored twice" "f z f2 x f" "z x" 1 '' f
ok "... not one of other letters" "up2 f z" "up2 z" 1 '' f
ok "a folder comes to a folder: what has one name, no more" "z d din dold ds dsx dd" "z dold dsx dd" 1 '' d
rows B name kind size; is "... they are together" "$R" $'d|d|\ndd|f|3\nz|f|3\nd/in|f|6\nd/old|f|3\nd/s|d|\nd/s/new|d|\nd/s/x|f|3\nd/s/new/a|f|1'
ok "a file for a folder: all below it goes" "z d din dold ds dsx dd" "z dd" 2 '' d
ok "... for one without an entry" "vx z vwy" "z" 1 '' v
ok "a folder for a file" "f z up2" "z up2" 2 '' f
{ cat p.f; f3 f/x; cat p.z; tend; } > t.tar; call list t.tar A; STAY=(z); add 2 '' f; is "... with what a hostile archive has below that" "$R" "0 0 0 3"
{ cat p.f; f3 f/x; cat p.z; tend; } > t.tar; call list t.tar A; STAY=(); add 1 '' f; is "a file for a file: that stays, and unsafe" "$R $(rows B name flag; printf %s "$R")" $'0 0 0 3 f|\nz|\nf/x|u'
ok "in a folder" "f d din z dold" "f d z dold" 1/d d in
ok "several" "f d din dd z e" "z" 1 '' f d dd e
mkdir 1h; printf 1 > 1h/h
ok "a hard link goes, its file stays" "f h z" "f z" 1h '' h
# no WHAT OLD WANT DIR NAME: refused, and WORDS are as they were
no() {
    # shellcheck disable=SC2086 # words
    old $2
    N=("$5"); man M "$TMP/$4/$5"; W=(old); rm -f "$O"
    call addJob t.tar A "$TMP/$4" N '' M "$L" "$O" W
    is "$1" "$R ${W[*]}" "1 $3 old"
}
no "the file that a hard link needs" "f h z" "h is a hard link to f, which has its data" 1 f
no "... below a folder that goes" "d din h2" "h2 is a hard link to d/in, which has its data" 2 d
no "... in one that comes to a folder" "d din h2" "h2 is a hard link to d/in, which has its data" 1 d
{ cat p.f p.h; f3 h; tend; } > t.tar; call list t.tar A; add 1 '' f; is "a link that the listing does not show: the command finds it" "$R" "2 tar: h is a hard link to f, which has its data"

fi
kt_test_log "025_Add.sh completed"
