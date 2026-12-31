#!/usr/bin/env bash
# SevenName - renameJob by a script in the place of 7-Zip: its words, and what is refused, by `renamed` too. What that
# answers: 041_SevenNamed. The real one: 037_SevenNameWhole.
source "$(dirname "${BASH_SOURCE[0]}")/tar_testlib.sh"
t_init SevenName "$0" "$@"
cd "$TMP" || exit 1

fake7 u unix; fake7 p p7zip; fake7 w native; fake7 f unix 23.01
export KCL_7Z=$TMP/u/7z
mkdir -p l out
L=$TMP/l O=$TMP/out/new.zip
zinit; ze q d=one; zend > t.zip
b64 e.7z > t.7z
FOLD=$__TAR_FOLD
# at NAME: I = its index in A
at() { local i; I=none; for i in "${!A_name[@]}"; do if [[ ${A_name[i]} == "$1" ]]; then I=$i; fi; done; }
# ren OLD NEW: the command; R = its status, or why there is none; ALSO = what `renamed` says, in N
ren() {
    ordered; at "$1"; rm -f "$O" "${L:?}"/tarchive.* */calls; unset -v ${!N_*}
    call renamed A zip "$I" "$2" N; ALSO=$R
    goes renameJob "${F:-t.zip}" A "$I" "$2" "$L" "$O"
}
# yes WHAT OLD NEW LIST COUNT: it is done, with that list, and so many have another name
yes() { ren "$2" "$3"; is "$1" "$R $(tr '\n' ' ' < "$L/tarchive.1") $ALSO" "0 $4  0 $5"; }
# no WHAT WANT OLD NEW: refused by both, and there is no list
no() { ren "$3" "$4"; is "$1" "$R|$ALSO|$(ls "$L")" "renameJob: 1 $2|1 $2|"; }

kt_test_section "036: the words"
C="-spd -ssc -sae -scsUTF-8 -sccUTF-8 -y -bso0 -bsp0 -bse1"
clear; en q f; en d d '' d/; en d/in f; en e d v ''; en e/x f; en dd f
ren q 'ü ё'
is "a zip" "$R $ASKED $(tr '\n' ' ' < u/calls)$(ls -A l)" "0 1 $(cd l && pwd -P)/tarchive.1.d rn -tzip -mcu=on $C $O @$L/tarchive.1 tarchive.1"
is "... the list" "$(<u/list)" $'"q"\n"ü ё"'
F=t.7z O=$TMP/out/new.7z; ren q r; is "a 7z" "$R $(tail -n +2 u/calls | tr '\n' ' ')" "0 rn -t7z $C $O @$L/tarchive.1 "; cmp -s t.7z "$O"; is "... the copy" "$?" 0; F='' O=$TMP/out/new.zip
yes "a folder: it alone is named" d k '"d" "k"' 2
yes "... without an entry" e k '"e" "k"' 2
yes "into another folder" q d/q '"q" "d/q"' 1
yes "into one that is not there" d a/b/c '"d" "a/b/c"' 2
yes "out of its folder" d/in in '"d/in" "in"' 1
yes "a name that begins with its own" d dd2 '"d" "dd2"' 2
yes "a quote, words like options" q '-x"@' '"q" "-x"@"' 1
yes "three dots" q '...' '"q" "..."' 1
echo 'exit 7' > u/act; ren q r; is "its status" "$R" 7; : > u/act
if (( WIN )); then
    KCL_7Z=$TMP/w/7z; clear; en a d '' a; en a/b f '' 'a\b'; en e d v ''; en e/f d v ''; en e/f/x f '' 'e\f\x'
    yes "7-Zip for Windows: the name that it has" a/b c/d '"a\b" "c/d"' 1; rows N name raw; is "... the listing" "$R" $'a|a\ne|\nc/d|c\\d\ne/f|\ne/f/x|e\\f\\x'
    yes "... a folder without an entry" e/f g '"e\f" "g"' 2; KCL_7Z=$TMP/u/7z
fi

kt_test_section "036: refused"
# (what holds where names fold comes below)
__TAR_FOLD=0
N7="7-Zip cannot be asked for it by its name" NO="this is no name for an entry" BE="which is no folder"
clear; en q f; en d d '' d/; en d/in f; en e d v ''; en e/x f; en dd f; en k f n; en m d; en m/n f n; en w d w; en w/x f uw; en l l
for x in '' . .. ./x ../x x/ x/. x/.. / /x a//b a/./b a/../b; do no "NAME [$x]" "$x: $NO" q "$x"; done
no "the same" "q: it has this name already" q q
no "one that is there" "dd: something in the archive has this name" q dd
no "... a folder" "d: something in the archive has this name" q d
no "... one without an entry" "e: something in the archive has this name" d e
no "below itself" "d/x: it would be below itself" d d/x
no "below a file" "dd/x: it would be below dd, $BE" d dd/x
no "... deeper" "dd/x/y: it would be below dd, $BE" d dd/x/y
no "below a link" "l/x: it would be below l, $BE" q l/x
no "below what was no folder once" "w/y: it would be below w, $BE" q w/y
no "one that cannot be asked for" "k: $N7" k x
no "... what is in it cannot" "m/n: $N7" m x
no "it was no folder once" "w: it is no folder, or was none by an earlier entry, and something is below it" w x
# only WHAT WANT OLD NEW: refused by renameJob for what 7-Zip is
only() { ren "$3" "$4"; is "$1" "$R|$(ls "$L")" "renameJob: 1 $2|"; }
only "the end of a line" "a/x?y: 7-Zip takes no name with the end of a line in it" q $'a/x\ny'
only "no UTF-8" $'a\377/x: 7-Zip takes no name that is not UTF-8' q $'a\377/x'
KCL_7Z=$TMP/f/7z; only "23.01 and an emoji" $'x/\360\237\230\200: this 7-Zip takes no name with a character beyond U+FFFF' q $'x/\360\237\230\200'
KCL_7Z=$TMP/p/7z; for x in 'a*/x' '?'; do only "p7zip: $x" "$x: this 7-Zip could not be asked for it again by this name" q "$x"; done
yes "... others" q 'a[b]' '"q" "a[b]"' 1
# (what the listing shows for others, and gives the flag n: U+FFFD, U+EF80, U+EFFF; those beside them are well)
for i in u p; do
    KCL_7Z=$TMP/$i/7z
    for x in $'\357\277\275' $'a/x\356\276\200' $'\356\277\277y/a'; do only "$i: $(oct "$x"; printf %s "$R")" "$x: this 7-Zip could not be asked for it again by this name" q "$x"; done
done
for x in $'\357\277\274' $'\356\275\277' $'\357\200\200' $'\357\200\272'; do yes "p7zip takes $(oct "$x"; printf %s "$R")" q "$x" "\"q\" \"$x\"" 1; done
if (( WIN )); then
    for x in 'x\y' c:x; do no "on Windows: $x" "$x: it could not be unpacked again under this name on Windows" q "$x"; done
    KCL_7Z=$TMP/w/7z
    for x in 'x.' 'a /x'; do only "7-Zip for Windows: [$x]" "$x: this 7-Zip could not be asked for it again by this name" q "$x"; done
    # (and U+F001 to U+F07F, for what Windows cannot have; there is none for the slash)
    for x in $'\357\277\275' $'\356\277\277' $'\357\200\201' $'\357\200\256' $'\357\200\260' $'\357\200\277' $'a/\357\201\200' $'x\357\201\277'; do only "7-Zip for Windows: $(oct "$x"; printf %s "$R")" "$x: this 7-Zip could not be asked for it again by this name" q "$x"; done
    for x in $'\357\200\200' $'\357\200\257' $'\357\202\200' $'\356\275\277'; do yes "... it takes $(oct "$x"; printf %s "$R")" q "$x" "\"q\" \"$x\"" 1; done
    for x in 'a?' b/aux 'CONIN$'; do only "7-Zip for Windows: $x" "$x: 7-Zip for Windows cannot pack a file of this name" q "$x"; done
fi
KCL_7Z=$TMP/u/7z
en d/s f e; E="it is encrypted and stays, and nobody could test the new archive without its password"
only "an encrypted one stays" "d/s: $E" q x; only "... it moves" "d/s: $E" d x; only "... it alone" "d/s: $E" d/s x
clear; en q f; en 'a/x' f '' ./a/x; yes "a name with ./: rn takes it as it is" a/x b '"./a/x" "b"' 1
clear; en q f; en a d; en a/x f '' a//x; en a/y f '' ./a/y; no "... below a folder" "a/y: $N7" a b
clear; en q f; en a d; en a/x f '' a//x; yes "... with //, it goes along" a b '"a" "b"' 2
clear; en q f; echo mine > "$O.tmp"; only "OUT.tmp" "something is there already where 7-Zip has to write: the name of the new archive and .tmp" q x; rm "$O.tmp"
# (at the time of the command)
wd() { r=0; lim 60 "${W[@]}" > told 2> told.err < /dev/null || r=$?; is "$1" "$r $(tail -n 1 told.err)" "$2"; }
clear; en q f; en é f; at é; call renameJob t.zip A 0 x "$L" "$O" W; echo mine > "$O"; r=0; lim 60 "${W[@]}" > told 2>&1 || r=$?; is "OUT came before the command ran" "$(( r > 0 )) $(<"$O")" "1 mine"
zinit; ze q; ze 'x\000y' raw=1; zend > o.zip; rm -f "$O"; call renameJob o.zip A 0 x "$L" "$O" W; wd "a NUL in a name that stays" "2 7-Zip: x?y: there is a NUL in this name, and 7-Zip would cut it off there"
zinit; ze q; ze é fl=2048; ze 'x\377' raw=1; zend > o.zip; KCL_7Z=$TMP/p/7z; rm -f "$O"; call renameJob o.zip A 0 x "$L" "$O" W; wd "p7zip, no UTF-8, and a plain name moves" "0 "
rm -f "$O"; call renameJob o.zip A "$I" x "$L" "$O" W; wd "... another one" $'2 7-Zip: x\377: this name is no UTF-8, and p7zip may take it for another one'
KCL_7Z=$TMP/u/7z; rm -f "$O"

kt_test_section "036: where A and a are one name"
clear; en q f; en d d; en d/in f; en g f; en s d v; en s/G/x f u; en l l
# fold WHAT OLD NEW [WANT]
fold() {
    __TAR_FOLD=1; if (( $# > 3 )); then no "$1" "$4" "$2" "$3"; else ren "$2" "$3"; is "$1" "$R ${ALSO%% *}" "0 0"; fi
    __TAR_FOLD=0; ren "$2" "$3"; is "... elsewhere" "$R ${ALSO%% *}" "0 0"
}
fold "below a file" q G/x "G/x: it would be below g, $BE"
fold "... deeper" d L/x/y "L/x: it would be below l, $BE"
fold "a file to the name of a folder" q D "d/in: it would be below D, $BE"
fold "a folder to that of a file" d G "G/in: it would be below g, $BE"
fold "a name in other letters" d D; fold "... of a file" g G; fold "beside one in other letters" q IN
__TAR_FOLD=$FOLD

kt_test_log "036_SevenName.sh completed"
