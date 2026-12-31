#!/usr/bin/env bash
# SevenCut - deleteJob for a zip and a 7z, by a script in the place of 7-Zip: the copy, its words, which names it is asked
# for, what is refused, the zip's own directory, statuses. The real one: 032_SevenWhole.
source "$(dirname "${BASH_SOURCE[0]}")/tar_testlib.sh"
t_init SevenCut "$0" "$@"
cd "$TMP" || exit 1

fake7 u unix; fake7 p p7zip; fake7 w native; fake7 f unix 23.01
export KCL_7Z=$TMP/u/7z
mkdir -p l out
L=$TMP/l O=$TMP/out/new.zip
said() { tail -n +2 "$1/calls" | tr '\n' ' '; }
# cut NAME...: the command that takes these away; R = its status, or why there is none
cut() { sel "$@"; rm -f "$O" "${L:?}"/tarchive.* */calls; goes deleteJob "${F:-t.zip}" A S "$L" "$O"; }
zinit; ze a d=one; ze d/x d=two; ze -y; zend c=remark > t.zip
b64 e.7z > t.7z

kt_test_section "031: the words"
C="-spd -ssc -sae -scsUTF-8 -sccUTF-8 -y -bso0 -bsp0 -bse1"
clear; en -y f; en a f; en d d v ''; en d/x f
# shellcheck disable=SC2016 # not here
echo 'cmp -s "$d/../t.zip" "$d/../out/new.zip"; echo "$? $LC_ALL" > "$d/lc"; cat > "$d/in"; echo "a word"; echo "an error" >&2; printf "with CR\r\n"' > u/act
cksum t.zip > sum
cut a -y
is "a zip" "$R $ASKED $(said u)" "0 2 d -tzip $C $O @$L/tarchive.1 "
is "... the copy is whole when it starts; its locale; no stdin" "$(<u/lc) [$(<u/in)]" "0 $([[ $OSTYPE == darwin* ]] && echo en_US || echo C).UTF-8 []"
is "... all that it says is on stderr" "[$(<told)] $(od -An -c told.err | tr -d ' \n')" "[] aword\\nanerror\\nwithCR\\n"
is "... the list" "$(<u/list)" $'"-y"\n"a"'
is "... the old one is as it was, and is not named" "$(cksum t.zip) $(grep -c 't\.zip' u/calls)" "$(<sum) 0"
: > u/act; F=t.7z O=$TMP/out/new.7z; cut a; is "a 7z" "$R $(said u)" "0 d -t7z $C $O @$L/tarchive.1 "; cmp -s t.7z "$O"; is "... the copy" "$?" 0
F='' O="$TMP/out/x y"; cut a; is "a name with a blank, without a dot" "$R $(said u)" "0 d -tzip $C $O @$L/tarchive.1 "; rm -f "$O"; O=$TMP/out/new.zip

kt_test_section "031: which names"
li() { local w=$1 want=$2; shift 2; cut "$@"; is "$w" "$R $(tr '\n' ' ' < u/list)" "0 $want "; }
clear; en a f; en d d '' d/; en e d v ''; en 'q"' f; en d/s d v ''; en d/x f; en e/o d; en e/y f; en d/s/z f n; en e/o/p f n
li "a folder: it alone, what is in it goes with it, whatever its name is" '"d"' d
li "... and asked for with it" '"a" "d"' d a d/x
li "a folder without an entry: what is in it" '"e/o" "e/y"' e
li "... of a folder that stays" '"d/x"' d/x
li "a quote" '"q""' 'q"'
cut d/s; is "a name that cannot be asked for" "$R" "deleteJob: 1 d/s/z: 7-Zip cannot be asked for it by its name"
is "... there is no list" "$(ls "$L")" ""
clear; en a f '' ./a; en d d '' d/; en e d '' e; en d/x f '' ./d/x; en e/x f n './e/x'
N="7-Zip cannot be asked for it by its name"
cut d; is "a name with ./ in front is not below the folder, and is no name for 7-Zip" "$R" "deleteJob: 1 d/x: $N"
cut a; is "... a file" "$R" "deleteJob: 1 a: $N"; cut e; is "... below a folder without an entry" "$R" "deleteJob: 1 e/x: $N"
# (with `..` or `x/.` it would take all, with the others nothing)
for x in / /a ../b .. x/.. x/. a/../b a/./b; do clear; en k f; en z f u "$x"; cut z; is "... [$x]" "$R" "deleteJob: 1 z: $N"; done
clear; en k f; en d d; en d/b f '' d/./b; en a//b f '' a//b; en ..b f; en c.. f; li "... what is below a folder goes with it, and dots that are a part of a name" '"d" "a//b" "..b" "c.."' d a//b ..b c..
clear; en a f '' a; en 'c;d' d '' 'c;d'; en 'c;d/x' f '' 'c;d\x'; en y\\z f '' 'y\z'
if (( WIN )); then
    KCL_7Z=$TMP/w/7z; cut 'c;d/x'; is "7-Zip for Windows, a name with its backslash" "$R $(<w/list)" '0 "c;d/x"'
    cut 'c;d'; is "... a folder and what is in it" "$R $(<w/list)" '0 "c;d"'
    is "... the paths" "$(sed -n '$p' w/calls) $(tail -n 2 w/calls | sed 1q)" "@$(cygpath -m "$L/tarchive.1") $(cygpath -m "$O")"
    KCL_7Z=$TMP/u/7z
fi
li "a backslash that is a part of the name" '"y\z"' 'y\z'
clear; for (( i = 0; i < 500; i++ )); do en "$i" f; done; cut "${A_name[@]}"; is "many" "$R $ASKED $(wc -l < u/list | tr -d ' ')" "0 500 500"

kt_test_section "031: the folder it runs in"
# (it is empty, for 7-Zip for Windows takes the letters of a name from what is there)
clear; en a f
# shellcheck disable=SC2016 # not here
echo 'ls -A . | wc -l | tr -d " " > "$d/n"; exit 3' > u/act
LP=$(cd l && pwd -P); cut a; is "one of its own, empty, and it goes again when 7-Zip fails" "$R $(sed 1q u/calls) $(<u/n) $(ls -A l)" "3 $LP/tarchive.1.d 0 tarchive.1"
: > u/act; cut a; is "... and when not" "$R $(ls -A l)" "0 tarchive.1"
call deleteJob t.zip A S "$L" "$TMP/out/two.zip" W; mkdir l/tarchive.2.d; r=0; lim 60 "${W[@]}" || r=$?; is "one that was left there" "$r $(ls -A l | tr '\n' ' ')" "0 tarchive.1 tarchive.2 "
rm -f out/two.zip u/calls; mkdir l/tarchive.2.d; echo mine > l/tarchive.2.d/x; r=0; lim 60 "${W[@]}" 2> told.err || r=$?
is "... with something in it" "$r $(tail -n 1 told.err) $(<l/tarchive.2.d/x) $(ls u/calls 2>/dev/null)" "2 7-Zip: no empty folder can be made beside the lists mine "; rm -r l/tarchive.2.d out/two.zip

clear; en a f; en d d; en d/x f; en b f; sel d b; W=(); w=("${S[@]}")
opts() ( set -aefuC; shopt -s nocasematch; IFS=1ad; tarchive.deleteJob t.zip A w "$L" "$TMP/out/opts.zip" W > /dev/null; e=$?; IFS=' '; printf '%s\n' "$e" "${W[@]}" )
rm -f "${L:?}"/tarchive.*; x=$(opts); rm -f "${L:?}"/tarchive.*; call deleteJob t.zip A S "$L" "$TMP/out/opts.zip" W
is "the options of the caller change nothing" "$x" "$(printf '%s\n' 0 "${W[@]}")"; is "... in the list" "$(tr '\n' ' ' < "$L/tarchive.1")" '"d" "b" '

kt_test_section "031: refused"
clear; en a f; en c f e; en d d; en d/x f e; en d/y f
cut a; is "an encrypted one stays" "$R" "deleteJob: 1 c: it is encrypted and stays, and nobody could test the new archive without its password"
cut c; is "... another one" "${R%%:*}: ${R#*1 }" "deleteJob: d/x: it is encrypted and stays, and nobody could test the new archive without its password"
li "all of them go" '"c" "d"' c d
clear; en a f h; A_link=(b); en b f; cut b; is "hard links: as for a tar" "$R" "deleteJob: 1 a is a hard link to b, which has its data"
clear; en a f; en x f n; en b f
cut x; is "a name that cannot be asked for" "$R" "deleteJob: 1 x: 7-Zip cannot be asked for it by its name"
li "... it may stay" '"a"' a
echo mine > "$O.tmp"; cut a; is "OUT.tmp" "$R $(<"$O.tmp")" "deleteJob: 1 something is there already where 7-Zip has to write: the name of the new archive and .tmp mine"; rm "$O.tmp"
if links "OUT.tmp is a link" && (( GONE )); then lns nothing "$O.tmp"; cut a; is "OUT.tmp is a link to nothing" "${R%:*}" "deleteJob: 1 something is there already where 7-Zip has to write"; rm "$O.tmp"; fi
S=(); call deleteJob t.zip A S "$L" "$O" W; is "nothing" "$R" "1 nothing to delete"
S=(0); b64 5.rar > r.rar; call deleteJob r.rar A S "$L" "$O" W; is "a rar" "$R" "1 a rar can only be read"
KCL_7Z=/none; call deleteJob t.zip A S "$L" "$O" W; is "no 7-Zip" "$R" "1 KCL_7Z names no 7-Zip: /none"; KCL_7Z=$TMP/u/7z
call deleteJob t.zip A S "$L" "$O" W; echo mine > "$O"; rm -f u/calls; r=0; lim 60 "${W[@]}" > told 2>&1 || r=$?
is "OUT came before the command ran" "$(( r > 0 )) $(<"$O") $(ls u/calls 2>/dev/null)" "1 mine "

kt_test_section "031: the old archive"
# at WHAT WANT: the command W; what it says, and has 7-Zip been called
at() { rm -f u/calls "$O"; r=0; lim 60 "${W[@]}" > told 2> told.err </dev/null || r=$?; is "$1" "$r $(tail -n 1 told.err) $(ls u/calls 2>/dev/null)" "$2"; }
for k in zip 7z; do
    cp "t.$k" "v.$k"; rm -f "$O"; call deleteJob "v.$k" A S "$L" "$O" W; rm "v.$k"
    if [[ $k == zip ]]; then x="the directory of the zip is not understood"; else x="the old archive cannot be copied"; fi
    at "$k: it is gone" "2 7-Zip: $x "; [[ -e $O ]]; is "... there is no new one" "$?" 1
    : > "v.$k"; if [[ $k == 7z ]]; then x="the copy of the old archive is not whole"; fi; at "$k: it is empty" "2 7-Zip: $x "
done
rm -f "$O"; mkdir -p b; printf '#!/bin/sh\nhead -c 9\n' > b/cat; chmod +x b/cat
call deleteJob t.7z A S "$L" "$O" W; PATH_=$PATH; PATH=$TMP/b:$PATH; at "the copy is short, and that is called a success" "2 7-Zip: the copy of the old archive is not whole "; PATH=$PATH_

kt_test_section "031: the zip's own directory"
# dr WHAT WANT
dr() { rm -f "$O"; call deleteJob o.zip A S "$L" "$O" W; at "$@"; }
zinit; ze a; ze 'x\000y' raw=1; ze b; zend > o.zip; N="this name, and 7-Zip would cut it off there"
dr "a NUL in a name that stays" "2 7-Zip: x?y: there is a NUL in $N "; [[ -e $O ]]; is "... nothing was written" "$?" 1
KCL_7Z=$TMP/p/7z; dr "... p7zip" "2 7-Zip: x?y: there is a NUL in $N "; KCL_7Z=$TMP/u/7z
zinit; ze a; ze '\001\000' raw=1; zend > o.zip; dr "... and a control character" "2 7-Zip: ??: there is a NUL in $N "
zinit; zend > o.zip; dr "an empty zip" "0  u/calls"
zinit; ze a; ze 'x\377' raw=1; ze "$(printf 'x\303\277')" fl=2048; ze z x='\001\000\002\000\000\000' c='\000'; zend > o.zip
dr "a name that is no UTF-8; a NUL elsewhere" "0  u/calls"
clear; en a f; en xÿ f; en z f
rm -f "$O"; S=(0); KCL_7Z=$TMP/p/7z; call deleteJob o.zip A S "$L" "$O" W; r=0; lim 60 "${W[@]}" > told 2>&1 || r=$?; is "p7zip, and plain names go" "$r" 0; rm -f "$O"
S=(0 1); call deleteJob o.zip A S "$L" "$O" W; r=0; lim 60 "${W[@]}" > told 2>&1 || r=$?; rm -f "$O"
is "... others: it would take it for a name in Latin letters" "$r $(<told)" "2 7-Zip: x"$'\377'": this name is no UTF-8, and p7zip may take it for another one"
zinit; ze a; ze xÿ fl=2048; ze zé; zend > o.zip; call deleteJob o.zip A S "$L" "$O" W; r=0; lim 60 "${W[@]}" > told 2>&1 || r=$?; is "... all are UTF-8" "$r" 0
KCL_7Z=$TMP/u/7z; S=(0)
zinit; ze a; ze b; zend n=5 > o.zip; dr "it is damaged" "2 7-Zip: the directory of the zip is not understood "
zinit; ze 'a\000' raw=1; ze b; zend > one; zinit; ze a; zend > two; cat one two > o.zip; dr "two zips in one file" "2 7-Zip: the directory of the zip is not understood "
zinit; for (( i = 0; i < 99; i++ )); do ze "n$i"; done; ze 'z\000' raw=1; zend z64=1 > o.zip; dr "zip64, the last of many" "2 7-Zip: z?: there is a NUL in $N "
zinit; ze a; ze 'x\000y' raw=1; ze "é"; zend > o.zip
nul() { rm -f "$O"; call deleteJob o.zip A S "$L" "$O" W; rm -f "$O"; r=0; lim 60 "${W[@]}" > told 2>&1 </dev/null || r=$?; R="$r $(<told)"; }
eachAwk "a NUL" nul "2 7-Zip: x?y: there is a NUL in $N"
KCL_7Z=$TMP/p/7z; clear; en é f
zinit; ze 'x\377' raw=1; ze "é"; ze 'z\344\270\255\360\237\230\200' raw=1; zend > o.zip
eachAwk "no UTF-8" nul "2 7-Zip: x"$'\377'": this name is no UTF-8, and p7zip may take it for another one"
zinit; ze "é"; ze 'z\344\270\255\360\237\230\200' raw=1; zend > o.zip; eachAwk "UTF-8" nul "0 "
KCL_7Z=$TMP/u/7z

kt_test_section "031: statuses"
clear; en a f
for i in 1 2 7 255; do echo "exit $i" > u/act; cut a; is "$i" "$R" "$i"; done
# shellcheck disable=SC2016 # not here
echo 'kill -9 $$' > u/act; cut a; is "it was killed" "$(( R > 0 ))" 1
kt_test_log "031_SevenCut.sh completed"
