#!/usr/bin/env bash
# 003_Members.sh - the members of the plugin without a screen, called as kfm does
# (fv.fm._plCall), on archives of every kind that can be made here: what a folder
# holds, what is entered, what is left out, what is left behind.
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fma_testlib.sh"
fma_init "$(basename "$0" .sh)" "$@"
arcs "$TMP/a" <<'ARCS'
zinit; ze docs/ os=3 mode=40755; ze docs/img/x.png os=3 mode=100644 d=abc; ze docs/b os=3 mode=100600 d=12; ze a.txt os=3 mode=100644 d=hello
ze run.sh os=3 mode=100755 d='#!/bin/sh'; ze ln os=3 mode=120777 d=docs; ze only/deep/f; zend > a.zip
zinit; zend > empty.zip
zinit; ze x.ZIP d=1; ze x.txt d=1; ze y.tar/z.tar.gz d=1; ze l.tgz os=3 mode=120777 d=x.ZIP; zend > in.zip
zinit; ze ok d=1; ze ../up d=1; ze /etc/x d=1; ze docs/a d=22; ze docs/../../x d=1; ze docs/z d=333; ze sub/s d=4444; zend > part.zip
zinit; ze ../up; ze /etc/x; zend > none.zip
zinit; les 2 1 2 8 8 $(( 0x7fffffffffffffff )); ze big x="$R" xl="$R" u=4294967295; ze small d=1; zend > big.zip
{ th d/ 5 '' '' 755; th d/f 0 '' data; th e/ 5 '' '' 700; th hard 1 d/f; th lf 2 d/f; th ld 2 d; th lup 2 d/../e; th lno 2 nowhere; th lfile/ 5; th 'x y' 2 $'d\n/.'; th dev 3; tend; } > l.tar
tend > empty.tar
b64 odd.7z > odd.7z; b64 5.rar > 5.rar
ARCS
A=$TMP/a

kt_test_section "003: a zip"
JOBS=0
eval "t_$(declare -f tjob.run)"; tjob.run() { JOBS=$(( JOBS + 1 )); t_tjob.run "$@"; }
rows() { local i; R=''; for i in "${!N_name[@]}"; do R+="${N_name[i]}|${N_kind[i]}|${N_size[i]}|${N_mode[i]}|${N_ld[i]} "; done; sh "$R"; }
opn "$A/a.zip"; P0=$P
rd "$P0"; is "the top" "$R" "0 a.txt docs ln only run.sh"
rows; is "... with kind, size and mode" "$R" "a.txt|f|5|644| docs|d||755| ln|l||777| only|d||| run.sh|f|9|755| "
is "... and a time, where one is known" "${N_mtime[*]//[0-9]/}|${#N_mtime[0]}" "    |10"
is "... six arrays and no more" "$(echo ${!N_*})" "N_kind N_ld N_mode N_mtime N_name N_size"
c Title "$P0"; is "the title is the file" "$R" "0 @/a/a.zip"
c Enter "$P0" docs; is "Enter a folder" "$R" "0 @/a/a.zip//docs"; P1=$PL_
for n in a.txt run.sh ln none '' .. / 'a*' 'docs/img'; do c Enter "$P0" "$n"; is "Enter [$n]: nothing, no reason" "$R" 1; done
rd "$P1"; is "the folder" "$R" "0 b img"
rows; is "... a folder without an entry of its own" "$R" "b|f|2|600| img|d||| "
c Enter "$P1" a.txt; is "an entry of the folder above is none here" "$R" 1
c Enter "$P1" img; P2=$PL_; rd "$P2"; is "deeper" "$R" "0 x.png"
c Title "$P2"; is "... its title" "$R" "0 @/a/a.zip/docs/img"
c Up "$P2"; is "Up: the folder above, the focus on where we came from" "$R" "0 @/a/a.zip//docs~img"
c Up "$P1"; is "... the top" "$R" "0 @/a/a.zip//~docs"
c Up "$P0"; is "... out, the focus on the archive" "$R" "1~a.zip"
is "one job for all of it" "$JOBS" 1
rd "$P0" fresh; is "\`fresh\`: another one" "$R $JOBS" "0 a.txt docs ln only run.sh 2"
rd "$A/a.zip//none"; is "no such folder" "$R" "1 this folder is not in the archive"
rd "$A/a.zip//a.txt"; is "... a file is none" "$R" "1 this folder is not in the archive"
rd "$A/a.zip//docs/.."; is "a place that is none" "$R" "1 this is no place in the archive"
rd "$A/part.zip//"; is "a place on another file" "$R $JOBS" "1 this is no place in the archive 2"
c Source; is "Source" "$R" "0 @/a/a.zip"
out=''; for w in edit new; do c Can "$w" "$P0"; if [[ $R != '1 this cannot be done in an archive yet' ]]; then out+="$w "; fi; done
is "Can: a no with its reason for each word" "$out" ''
w=0; tarchive.can zip extract || w="1 $RESULT"
c Can view "$P0"; r=$R; r+="|$( tarchive.can() { RESULT='no unzip here'; return 1; }; c Can view "$P0"; echo "$R" )"
is "... but view: when there is a program that unpacks it" "$r" "$w|1 no unzip here"
c Can copyout "$P0"; is "... and copyout" "$R" "$w"
m=$( tarchive.can() { RESULT="no $2"; [[ $2 != "$NO_" ]]; }
    for NO_ in extract delete add; do for v in moveout movein; do c Can "$v" "$P0"; printf '%s|' "$R"; done; done )
is "F6 out of it: unpack and delete; into it: add" "$m" "1 no extract|0|1 no delete|0|0|1 no add|"
for n in ln a.txt docs none; do c Enter "$P0" "$n" view; r+="|$R"; done
is "Enter for F3: no word more for a link of a zip" "$r" "$w|1 no unzip here|1|1|0 @/a/a.zip//docs|1"

kt_test_section "003: the arrays are the object's own"
O1=$O; opn "$A/part.zip"; O2=$O; Q=$P
rd "$Q"; r=$R; O=$O1; rd "$P1"; O=$O2; c Enter "$Q" docs
is "two objects at once" "$r|$R" "0 docs ok sub|0 @/a/part.zip//docs"
# (kfm refuses what Read has given: the panel stays where it was, and so must Enter)
O=$O1; rd "$P2"; c Enter "$P0" docs; is "Enter goes by the place it is given, not by the last Read" "$R" "0 @/a/a.zip//docs"
c Close; left; is "Close: nothing of it is left, the other object is whole" \
    "$R" "$(for v in D L0; do for s in flag kind ld link mode mtime name raw size; do echo -n "__FV_FA_${v}_${O2}_$s "; done; done)__FV_FA_O_$O2 "
O=$O2; c Close; left; is "... and of that one" "$R" ''

kt_test_section "003: what no panel can show"
opn "$A/part.zip"
rd "$P"; rows; is "\`..\` and \`/\` at the top are left out, the rest is right" "$R" "docs|d||| ok|f|1|| sub|d||| "
c Title "$P"; is "... the title says so" "$R" "0 @/a/part.zip (part)"
rd "$P""docs"; rows; is "deeper" "$R" "a|f|2|| z|f|3|| "
c Title "$P""docs"; is "... too" "$R" "0 @/a/part.zip/docs (part)"
c Title "$P""sub"; is "... not that of another folder" "$R" "0 @/a/part.zip/sub"
rd "$P""sub"; c Title "$P""sub"; is "a folder where all can be shown" "$R" "0 @/a/part.zip/sub"
opn "$A/none.zip"; rd "$P"; r=$R; c Title "$P"; is "nothing else in it" "$r|$R" "0 |0 @/a/none.zip (part)"
opn "$A/big.zip"; rd "$P"; rows; is "a size that is none in kfm: not known" "$R" "big|f||| small|f|1|| "
opn "$A/in.zip"; rd "$P"; w='1 an archive in an archive cannot be opened yet'
c Enter "$P" x.ZIP; r=$R; rd "${P}y.tar"; c Enter "${P}y.tar" z.tar.gz; is "Enter on an archive in it, in any letters: a reason" "$r|$R" "$w|$w"
rd "$P"; r=''; for n in x.txt l.tgz y.tar; do c Enter "$P" "$n"; r+="$R|"; done
is "... another file, a link, a folder of such a name" "$r" "1|1|0 @/a/in.zip//y.tar|"
for e in empty.zip empty.tar; do
    if [[ $e == *.tar ]] && ! ktool.gnu tar; then skip "an empty tar" "no GNU tar"; continue; fi
    opn "$A/$e"; rd "$P"; r=$R; c Up "$P"; is "$e" "$r|$R" "0 |1~$e"
done

kt_test_section "003: links, in a tar"
if ! ktool.gnu tar; then skip "links in a tar" "no GNU tar"; else
opn "$A/l.tar"; rd "$P"; rows
is "what they lead to" "$R" "d|d||755| dev|o||644| e|d||700| hard|f|4|644| ld|l||644|1 lf|l||644| lfile|d||644| lno|l||644|2 lup|l||644|1 x y|l||644|2 "
c Enter "$P" ld; is "to a folder: a reason" "$R" "1 it is a link to d"
c Enter "$P" lup; is "... to one elsewhere" "$R" "1 it is a link to d/../e"
for n in lf lno hard dev 'x y'; do c Enter "$P" "$n"; is "Enter $n: nothing" "$R" 1; done
r=''; for n in ld lf lno 'x y' hard; do c Enter "$P" "$n" view; r+="$R|"; done
is "... for F3 where each link leads" "$r" "1 it is a link to d|1 it is a link to d/f|1 it is a link to nowhere|1 it is a link to d?/.|1|"
N_ld=(); declare -n t=__FV_FA_D_${O}_ld l=__FV_FA_D_${O}_name; for i in "${!l[@]}"; do if [ "${l[i]}" = 'x y' ]; then t[i]=1; fi; done
c Enter "$P" 'x y'; is "a target with a line feed: the reason is one line" "$R" "1 it is a link to d?/."
fi
kt_test_section "003: 7z and rar"
obj; if tarchive.can 7z list; then
    f=odd.7z n=12
    # (p7zip cannot list that one: one of its own then)
    if [[ ${__TAR_7Z[how]} == p7zip ]]; then
        f=own.7z n=1
        mkdir -p "$TMP/s/d"; echo a > "$TMP/s/a"; echo f > "$TMP/s/d/f"
        ( cd "$TMP/s" && "${__TAR_7Z[path]}" a "$A/$f" a d ) >/dev/null 2>&1 < /dev/null
    fi
    opn "$A/$f"; rd "$P"; is "a 7z ($f)" "${R%% *} $(( ${#N_name[@]} > n ))" "0 1"
    c Enter "$P" d; r=$PL_; rd "$r"; is "... a folder in it" "${R%% *} $(( ${#N_name[@]} > 0 ))" "0 1"
else skip "a 7z" "$RESULT"; fi
if tarchive.can rar list; then opn "$A/5.rar"; rd "$P"; is "a rar" "${R%% *} $(( ${#N_name[@]} > 1 ))" "0 1"; else skip "a rar" "$RESULT"; fi
kt_test_log "003_Members.sh completed"
