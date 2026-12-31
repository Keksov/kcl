#!/usr/bin/env bash
# SevenNew - createJob for a zip and a 7z, by a script in the place of 7-Zip: its words, the names that are refused, the
# look at the sources before it starts, statuses. The real one: 032_SevenWhole.
source "$(dirname "${BASH_SOURCE[0]}")/tar_testlib.sh"
t_init SevenNew "$0" "$@"
cd "$TMP" || exit 1

fake7 u unix; fake7 p p7zip; fake7 f unix 23.01; fake7 f2 unix 24.09
export KCL_7Z=$TMP/u/7z
mkdir -p s/d/e s/m l "out/x y"
echo a > s/a; echo b > "s/-x"; echo b > s/@y; echo c > s/d/e/in; echo c > 's/ü ё'
S=$(cd s && pwd -P) L=$TMP/l O=$TMP/out/new.zip
# the arguments of the last call, without its folder
said() { tail -n +2 "$1/calls" | tr '\n' ' '; }
# new KIND NAME...: the command, on S; R = its status, or why there is none
new() { local k=$1; shift; n=("$@"); rm -f "${L:?}"/tarchive.* */calls; goes createJob "$k" "$S" n "$L" "$O"; }

kt_test_section "030: the words"
C="-spd -ssc -sae -scsUTF-8 -sccUTF-8 -y -bso0 -bsp0 -bse1 -snl"
new zip a d -x @y 'ü ё'
is "a zip" "$R $ASKED $(said u)" "0 5 a -tzip -mcu=on $C $O @$L/tarchive.1 "
is "... in the folder" "$(sed 1q u/calls)" "$S"
is "... a line per name, in double quotes" "$(<u/list)" $'"a"\n"d"\n"-x"\n"@y"\n"ü ё"'
O=$TMP/out/new.7z; new 7z a; is "a 7z" "$R $ASKED $(said u)" "0 1 a -t7z $C $O @$L/tarchive.1 "
KCL_7Z=$TMP/p/7z; O=$TMP/out/new.zip; new zip a; is "p7zip: with one thread" "$R $(said p)" "0 a -tzip -mcu=on -mmt=1 $C $O @$L/tarchive.1 "
O=$TMP/out/new.7z; new 7z a; is "... not for a 7z" "$R $(said p)" "0 a -t7z $C $O @$L/tarchive.1 "; O=$TMP/out/new.zip
KCL_7Z=$TMP/u/7z; O="$TMP/out/x y/no dot"; new zip a; is "a name without a dot, with blanks" "$R $(said u)" "0 a -tzip -mcu=on $C $O @$L/tarchive.1 "
O=$TMP/out/new.zip
# shellcheck disable=SC2016 # not here
echo 'echo "$LC_ALL" > "$d/lc"; cat > "$d/in"; echo "a word"; echo "an error" >&2; printf "with CR\r\n"' > u/act
r=0; call createJob zip "$S" n "$L" "$O" W; echo rest | ( cd out && lim 60 "${W[@]}" ) > told 2> told.err || r=$?
is "run elsewhere: its locale, no stdin, all that it says on stderr" "$r $(<u/lc) [$(<u/in)] [$(<told)] $(od -An -c told.err | tr -d ' \n')" "0 $([[ $OSTYPE == darwin* ]] && echo en_US || echo C).UTF-8 [] [] aword\\nanerror\\nwithCR\\n"

kt_test_section "030: statuses"
for i in 1 2 7 255; do echo "exit $i" > u/act; new zip a; is "$i" "$R" "$i"; done
# shellcheck disable=SC2016 # not here
echo 'kill -9 $$' > u/act; new zip a; is "it was killed" "$(( R > 0 ))" 1
: > u/act

kt_test_section "030: names"
# no WHAT WANT NAME: refused with that reason, and there is no list
no() { new zip a "$3"; is "$1" "$R $(ls "$L")" "createJob: 1 $2 "; }
no "a line feed" "x?y: 7-Zip takes no name with the end of a line in it" $'x\ny'
no "a CR" "x?: 7-Zip takes no name with the end of a line in it" $'x\r'
for x in $'x\377' $'\303' $'\300\200' $'\340\200\200' $'\355\240\200' $'\360\200\200\200' $'\364\220\200\200' $'\303\303\251\251' $'\200'; do
    printf -v i %q "$x"; no "no UTF-8: $i" "$x: 7-Zip takes no name that is not UTF-8" "$x"
done
for x in é я $'\340\244\205' € $'\355\237\277' $'\357\277\275' $'\360\220\200\200' $'\364\217\277\277' $'é\200я'; do
    [[ $x == *$'é\200'* ]] && w=1 || w=0; printf -v i %q "$x"; ( LC_ALL=C; tarchive._7zName "$x" ); is "UTF-8: $i" "$?" $w
done
KCL_7Z=$TMP/f/7z; no "23.01 and an emoji" $'\360\237\230\200'": this 7-Zip takes no name with a character beyond U+FFFF" $'\360\237\230\200'
new zip a 'q"*?\:<>|'$'\t' && if (( WIN )); then is "on Unix all else" "$R" "createJob: 2 "; else is "on Unix all else is well, but it is not there" "$(( R > 0 )) $(ls f/calls 2>&1 | grep -c '^f/calls$')" "1 0"; fi
if (( WIN )); then
    fake7 w native; KCL_7Z=$TMP/w/7z
    for x in 'a*' 'a?' 'a"' 'a<' 'a>' 'a|' 'ab:c' $'a\tb' $'a\001' $'a\037' aux NUL nul.txt 'Com1 .x' lpt9 'conin$' 'CONOUT$'; do
        no "7-Zip for Windows: $x" "${x//[[:cntrl:]]/?}: 7-Zip for Windows cannot pack a file of this name" "$x"
    done
    no "a drive" "c:x: it could not be unpacked again under this name on Windows" c:x
    echo > s/auxi; echo > s/com; echo > s/x.aux; echo > "s/[a]'&;^%~\$"; echo > 's/conin$.x'; echo > s/conout; new zip auxi com x.aux "[a]'&;^%~\$" 'conin$.x' conout; is "... these are well" "$R" 0
    is "... the paths are those of Windows" "$(sed -n '$p' w/calls)" "@$(cygpath -m "$L/tarchive.1")"
    is "... the folder is not" "$(sed 1q w/calls)" "$S"
    # below a folder the command finds them
    # (a name of these cannot be made everywhere)
    for x in 'q?' 'c:d' $'t\tb'; do
        mkdir -p s/w/e; if ( : > "s/w/e/$x" ) 2>/dev/null && [[ -e s/w/e/$x ]]; then
            new zip w; is "... below a folder: $x" "$R $(<told.err) $(ls w/calls 2>/dev/null)" "2 7-Zip: w/e/${x//$'\t'/?}: it is neither a file nor a folder nor a link, or it has a name that Windows cannot have "
        else skip "... below a folder: $x" "no such name here"; fi
        rm -rf s/w
    done
    mkdir -p "s/w/Кириллица ё"; echo > "s/w/Кириллица ё/[x] é"; new zip w; is "... others below it" "$R" 0; rm -rf s/w
fi

kt_test_section "030: the look before it"
KCL_7Z=$TMP/u/7z
# lk WHAT WANT NAME...: the command, not longer than 20 s; 7-Zip has not started, when it fails
lk() {
    local w=$1 want=$2
    shift 2
    n=("$@"); rm -f "${L:?}"/tarchive.* */calls
    call createJob zip "$S" n "$L" "$O" W
    r=0; lim 20 "${W[@]}" > told 2> told.err < /dev/null || r=$?
    is "$w" "$r $(LC_ALL=C sed -n '/^7-Zip: /p' told.err)$(cat ./*/calls 2>/dev/null | sed -n 2p)" "$want"
}
Y="it is neither a file nor a folder nor a link"
if ! mkfifo s/m/p 2>/dev/null; then skip "a pipe" "no pipes here"
else
    mkdir s/two; mkfifo s/two/p s/two/q; n=(a two); rm -f "${L:?}"/tarchive.*; call createJob zip "$S" n "$L" "$O" W; r=0; lim 20 "${W[@]}" > told 2> told.err < /dev/null || r=$?
    is "two pipes: one is named, in one line" "$r $(wc -l < told.err | tr -d ' ') $(grep -c "^7-Zip: two/[pq]: $Y\$" told.err)" "2 1 1"; rm -r s/two
    lk "a pipe" "2 7-Zip: m/p: $Y" a m; mv s/m/p s/p; lk "... on top" "2 7-Zip: p: $Y" a p; mkdir -p s/d/e/f; mv s/p s/d/e/f/p
    lk "... below a folder" "2 7-Zip: d/e/f/p: $Y" a d; lk "... and beside what is asked for" "0 a" a m
    x=$'\tx\\c'; if (( WIN )); then x=$'\tx'; fi
    mv s/d/e/f/p "s/d/e/f/$x"; lk "... with an odd name" "2 7-Zip: d/e/f/${x//$'\t'/?}: $Y" d
    rm -rf s/d/e/f
fi
lk "a source that is gone" "2 7-Zip: not all of the sources can be read" a gone
is "... and which one" "$(grep -c 'gone' told.err)" 1
if (( ! WIN )) && [[ $(id -u) != 0 ]]; then
    mkdir -p s/m/shut; chmod 000 s/m/shut; lk "a folder that cannot be read" "2 7-Zip: not all of the sources can be read" m; chmod 755 s/m/shut; rm -r s/m/shut
else skip "a folder that cannot be read" "all can be read here"; fi
echo y > "s/-name"; echo y > 's/(' ; echo y > 's/!'; lk "names like words of find" "0 a" -name '(' '!'
mkdir s/many; for (( i = 0; i < 300; i++ )); do : > "s/many/$i a name of some length to fill what one call can take"; done; n=(); for i in s/many/*; do n+=("${i##*/}"); done
S=$S/many; lk "many" "0 a" "${n[@]}"; is "... all are in the list" "$(wc -l < u/list | tr -d ' ')" 300; S=${S%/many}
if links "links"; then
    lns "$S/a" s/m/k; if (( GONE )); then lns nothing s/m/no; fi
    lk "a link" "0 a" m; KCL_7Z=$TMP/p/7z
    call createJob zip "$S" n "$L" "$O" W; r=0; lim 60 "${W[@]}" > told 2> told.err || r=$?
    kt_test_start "p7zip: it cannot store one"; if [[ $r == 2 && $(<told.err) == "7-Zip: m/"*": p7zip packs only files and folders that can be read and have a name in UTF-8, and no links" ]]; then kt_test_pass "$(<told.err)"; else kt_test_fail "$r $(<told.err)"; fi
    rm -f s/m/k s/m/no; KCL_7Z=$TMP/u/7z
fi

KCL_7Z=$TMP/p/7z; Y="p7zip packs only files and folders that can be read and have a name in UTF-8, and no links"
mkdir -p "s/m/Кириллица" s/m2; echo > "s/m/Кириллица/ё é"; lk "p7zip: names in UTF-8" "0 a" m
lk0() { n=(m m2); rm -f "${L:?}"/tarchive.* */calls; call createJob zip "$S" n "$L" "$O" W; r=0; lim 60 "${W[@]}" > told 2>&1 < /dev/null || r=$?; R="$r $(<told)"; }
eachAwk "p7zip: names in UTF-8" lk0 "0 "
if mkfifo s/m2/p 2>/dev/null; then lk "p7zip: a pipe" "2 7-Zip: m2/p: $Y" m m2; rm -f s/m2/p; else skip "p7zip: a pipe" "no pipes here"; fi
{ : > $'s/m2/x\377'; } 2>/dev/null; x=(s/m2/*)
if [[ ${x[0]} == $'s/m2/x\377' ]]; then
    # (it would wait for ever)
    lk "p7zip: a name that is none" "2 7-Zip: m2/x"$'\377'": $Y" m m2; eachAwk "p7zip: a name that is no UTF-8" lk0 "2 7-Zip: m2/x"$'\377'": $Y"
    KCL_7Z=$TMP/u/7z; lk "... 7-Zip packs it" "0 a" m2; KCL_7Z=$TMP/p/7z
else skip "p7zip: a name that is no UTF-8" "no such name here"; fi
rm -f s/m2/x*; echo > s/m2/shut; chmod 0 s/m2/shut
if [[ -r s/m2/shut ]]; then skip "p7zip: a file that cannot be read" "all can be read here"
else lk "p7zip: a file that cannot be read" "2 7-Zip: m2/shut: $Y" m m2; eachAwk "p7zip: a file that cannot be read" lk0 "2 7-Zip: m2/shut: $Y"; fi
chmod 644 s/m2/shut; mkdir "s/m2/\$x \"q\""; echo > "s/m2/\$x \"q\"/-r *" 2>/dev/null; lk "... odd names that can" "0 a" m2
KCL_7Z=$TMP/u/7z

kt_test_section "030: what is there"
echo mine > "$O.tmp"; new zip a; is "OUT.tmp" "$R" "createJob: 1 something is there already where 7-Zip has to write: the name of the new archive and .tmp"; rm "$O.tmp"
echo mine > "$O"; new zip a; is "OUT" "$R" "createJob: 1 something is there already under the name of the new archive"; rm "$O"
call createJob zip "$S" n "$L" "$O" W; echo mine > "$O"; rm -f u/calls; r=0; lim 60 "${W[@]}" 2> told.err || r=$?
is "OUT came before the command ran" "$r $(<told.err) $(<"$O") $(ls u/calls 2>/dev/null)" "2 7-Zip: the new archive is there already mine "; rm "$O"
call createJob rar "$S" n "$L" "$O" W; is "a rar" "$R" "1 a rar can only be read"
KCL_7Z=/none; call createJob zip "$S" n "$L" "$O" W; is "no 7-Zip" "$R" "1 KCL_7Z names no 7-Zip: /none"
is "nothing was made" "$(ls out)" "x y"
kt_test_log "030_SevenNew.sh completed"
