#!/usr/bin/env bash
# SevenAdd - addJob for a zip and a 7z, by a script in the place of 7-Zip: its calls and their lists, and what is named when a
# folder is on both sides. What is refused: 034_SevenAddNo. The real one: 035_SevenAddWhole.
source "$(dirname "${BASH_SOURCE[0]}")/tar_testlib.sh"
t_init SevenAdd "$0" "$@"
source "$(dirname "${BASH_SOURCE[0]}")/../../ttreecmp/ttreecmp.sh"
cd "$TMP" || exit 1

fake7 u unix; fake7 w native
export KCL_7Z=$TMP/u/7z
mkdir -p l out s/d/e/g s/m "s/ü ё"
for i in a d/f d/e/k d/e/g/z m/x "ü ё/é"; do echo "$i" > "s/$i"; done
S=$(cd s && pwd -P) L=$TMP/l LP=$(cd l && pwd -P) O=$TMP/out/new.zip
P=${S#/}/
zinit; ze q d=one; zend > t.zip
b64 e.7z > t.7z
# add INTO NAME...: the command, on S; R = its status, or why there is none
add() {
    local into=$1 n p=()
    shift
    N=("$@")
    for n; do p+=("$S/$n"); done
    ordered; man M "${p[@]}"; rm -f "$O" "${L:?}"/tarchive.* */calls
    goes addJob "${F:-t.zip}" A "$S" N "$into" M "$L" "$O"
}
# verbs FAKE: R = R, and the first word of each call
verbs() { R+=" $(grep -x 'a\|d\|rn' "$1/calls" 2>/dev/null | tr '\n' ' ')"; }
# li N: list N in one line
li() { LC_ALL=C sort "$L/tarchive.$1" | tr '\n' ' '; }
# pairs N: the same of a list of pairs, as OLD>NEW, without the way to S
pairs() { paste -d '>' - - < "$L/tarchive.$1" | sed "s|\"$P|\"|" | LC_ALL=C sort | tr '\n' ' '; }

kt_test_section "033: on top"
C="-spd -ssc -sae -scsUTF-8 -sccUTF-8 -y -bso0 -bsp0 -bse1"
clear; en q f; en d/ d '' d/; en a f; en d/f f; en d/e d v ''; en d/e/k f; en d/old f
# shellcheck disable=SC2016 # not here
echo 'cmp -s "$d/../t.zip" "$d/../out/new.zip"; echo "$?" > "$d/same"' > u/act
A_name[1]=d
add '' m; is "nothing gives way: one call, in the folder" "$R $ASKED $(tr '\n' ' ' < u/calls)" "0 1 $S a -tzip -mcu=on $C -snl $O @$L/tarchive.1 "
is "... the copy is whole when it starts" "$(<u/same)" 0
is "... the list" "$(<u/list)" '"m"'
add '' a d 'ü ё'
is "files give way, folders do not" "$R $(tr '\n' ' ' < u/calls)" "0 $LP/tarchive.1.d d -tzip $C $O @$L/tarchive.1 $S a -tzip -mcu=on $C -snl $O @$L/tarchive.2 "
is "... what goes" "$(li 1)" '"a" "d/e/k" "d/f" '; is "... what comes" "$(<"$L/tarchive.2")" $'"a"\n"d"\n"ü ё"'
F=t.7z O=$TMP/out/new.7z; add '' m; is "a 7z" "$R $(tail -n +2 u/calls | tr '\n' ' ')" "0 a -t7z $C -snl $O @$L/tarchive.1 "; F='' O=$TMP/out/new.zip
clear; en q f; en d f; en a d; en a/x f; en m d v ''; en m/x d; en m/x/y f
add '' a d m; is "a folder over a file, a file over a folder: all of it goes" "$R $(li 1)" '0 "a" "d" "m/x" '

kt_test_section "033: into a folder"
clear; en q f; en x d; en x/keep f; en y d v ''; en y/z f
add x a m; is "by the long names, from the root, then renamed" "$R $(tr '\n' ' ' < u/calls)" "0 / a -tzip -mcu=on $C -snl $O @$L/tarchive.1 $LP/tarchive.2.d rn -tzip -mcu=on $C $O @$L/tarchive.2 "
is "... the first list" "$(li 1)" "\"${P}a\" \"${P}m\" "; is "... the second" "$(pairs 2)" '"a">"x/a" "m">"x/m" '
add y 'ü ё'; is "a folder without an entry" "$R $(pairs 2)" '0 "ü ё">"y/ü ё" '
clear; en x d; en x/a f; en x/m d; en x/m/x f; en x/d/f f; en x/d d v ''
add x a m d; is "what gives way" "$R $(li 1)" '0 "x/a" "x/d/f" "x/m/x" '; verbs u; is "... three calls" "$R" "0 d a rn "
is "a folder that both have is not named, one that has no entry there is" "$(pairs 3)" '"a">"x/a" "d">"x/d" "m/x">"x/m/x" '
clear; en x d; en x/d d; en x/d/e d; en x/d/e/g d; en x/d/e/g/mine f
add x d; is "three deep" "$R $(pairs 2)" '0 "d/e/g/z">"x/d/e/g/z" "d/e/k">"x/d/e/k" "d/f">"x/d/f" '
clear; en x d; en x/d d v ''; en x/d/e d v ''; en x/d/e/g d
add x d; is "... only the deepest has one" "$R $(pairs 2)" '0 "d/e/g/z">"x/d/e/g/z" "d/e/k">"x/d/e/k" "d/f">"x/d/f" '
clear; en x d; en x/d d; en x/d/e d v ''; en x/d/e/mine f
add x d a; is "... only the first" "$R $(pairs 2)" '0 "a">"x/a" "d/e">"x/d/e" "d/f">"x/d/f" '
clear; en x d; en x/m d; add x m; is "... a folder and what is in it" "$R $(pairs 2)" '0 "m/x">"x/m/x" '
mkdir s/none; clear; en x d; en x/none d; add x none; verbs u; is "an empty one that is there: nothing to do" "$R" "0 "
clear; en "${P%/}" d; en q f; add "${P%/}" a m; verbs u; is "the long name is the new one: no rename" "$R $(li 1)" "0 a  \"${P}a\" \"${P}m\" "
mkdir "s/q\"" ; echo > 's/q"/i"'; clear; en x d
if [[ -e 's/q"/i"' ]]; then add x 'q"'; is "a quote" "$R $(pairs 2)" '0 "q"">"x/q"" '; fi; rm -rf 's/q"'
if links "a folder below a link"; then
    lns "$S" way; clear; en x d; T=$S S=$TMP/way; add x a; S=$T
    is "a folder below a link: by where it is" "$R $(li 1)" "0 \"${P}a\" "
fi
clear; en x d; M_r=(//etc) M_x=('') M_i=(0) M_p=('') M_k=(d) M_z=(''); N=(etc); rm -f "$O" "${L:?}"/tarchive.*
for i in "${!M_@}"; do case $i in M_[rxipkz]) ;; *) unset -v "$i" ;; esac; done
call addJob t.zip A / N x M "$L" "$O" W; is "from the root" "$R $(tr '\n' ' ' < "$L/tarchive.1")$(tr '\n' ' ' < "$L/tarchive.2")" '0 1 "etc" "etc" "x/etc" '
rm -f "${L:?}"/tarchive.*; en etc f; ordered; call addJob t.zip A / N x M "$L" "$O" W; is "... and the archive has it on top" "$R" "1 etc: 7-Zip needs this name for a moment, to pack a source"
if (( WIN )); then
    KCL_7Z=$TMP/w/7z; D=$(cygpath -m "$S"); y=${D:3}/ D=${D:0:3}
    clear; en x d; en 'x/m' d '' 'x\m'; en x/m/x f '' 'x\m\x'
    add x m a; is "7-Zip for Windows: its own names" "$R $(li 1)$(li 2)" "0 \"x/m/x\" \"${y}a\" \"${y}m/x\" "
    is "... from the root of the drive" "$(sed -n '/^a$/{x;p;};h' w/calls | cygpath -m -f -)" "$D"
    KCL_7Z=$TMP/u/7z
fi

kt_test_log "033_SevenAdd.sh completed"
