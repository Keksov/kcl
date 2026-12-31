#!/usr/bin/env bash
# SevenAddNo - addJob for a zip and a 7z, by a script in the place of 7-Zip: what is refused, the status of each step, and
# what comes between the call and the command. What it does: 033_SevenAdd.
source "$(dirname "${BASH_SOURCE[0]}")/tar_testlib.sh"
t_init SevenAddNo "$0" "$@"
source "$(dirname "${BASH_SOURCE[0]}")/../../ttreecmp/ttreecmp.sh"
cd "$TMP" || exit 1

fake7 u unix; fake7 p p7zip; fake7 w native; fake7 f unix 23.01
export KCL_7Z=$TMP/u/7z
mkdir -p l out s/d/e/g s/m "s/ü ё"
for i in a d/f d/e/k d/e/g/z m/x "ü ё/é"; do echo "$i" > "s/$i"; done
S=$(cd s && pwd -P) L=$TMP/l O=$TMP/out/new.zip
P=${S#/}/
zinit; ze q d=one; zend > t.zip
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

kt_test_section "034: refused"
# no WHAT WANT INTO NAME...
no() { local w=$1 want=$2; shift 2; add "$@"; is "$w" "$R $(cat ./*/calls 2>/dev/null)" "addJob: 1 $want "; }
N7="7-Zip needs this name for a moment, to pack a source"
clear; en x d; en "${P}a" f; no "an own entry with the long name of a source" "${P}a: $N7" x a
add x m; is "... of another one: well" "$R" 0; add '' a; is "... on top: well" "$R" 0
clear; en x d; en "${P}m/in" f; no "... below it" "${P}m/in: $N7" x m
clear; en x d; en "${P}mm" f; en "${P%/}" d; en "${P%%/*}x" f; en "${P}m" d v ''; add x m; is "... beside it" "$R" 0
clear; en x d n 'x/.'; en q f; no "INTO that cannot be asked for" "x: 7-Zip cannot be asked for it by its name" x a
clear; en x d; en q f e; no "an encrypted one stays" "q: it is encrypted and stays, and nobody could test the new archive without its password" x a
clear; en x d; en x/a f e; add x a; is "... it is replaced" "$R" 0
clear; en x d; en x/a f n; no "one that gives way cannot be asked for" "x/a: 7-Zip cannot be asked for it by its name" x a
clear; en x d; en x/a/b f n; en x/a d; add x a; is "... below a folder that gives way: it goes with it" "$R $(li 1)" '0 "x/a" ' 
clear; en x f; en x/a f u; no "INTO is no folder" "no folder of this archive" x a
clear; en a f; en a/in f u; no "what stays is below a file that gives way" "a/in: it is below a, which is no folder, and 7-Zip would take it out with that" '' a
add '' m; is "... the file stays: well" "$R" 0
KCL_7Z=$TMP/f/7z; clear; en x d; T=$S
mkdir -p $'s/\360\237\230\200/i'; if [[ -d $'s/\360\237\230\200/i' ]]; then
    S+=$'/\360\237\230\200'; no "23.01, a folder to pack from with a character beyond U+FFFF" "$P"$'\360\237\230\200'": this 7-Zip takes no name with a character beyond U+FFFF" x i
    is "... on top it is only entered" "$(add '' i; echo "$R")" 0; S=$T
fi
rm -rf $'s/\360\237\230\200'; KCL_7Z=$TMP/u/7z
if mkdir -p $'s/l\nf/i' 2>/dev/null && [[ -d $'s/l\nf/i' ]]; then S+=$'/l\nf'; no "... with the end of a line" "${P}l?f: 7-Zip takes no name with the end of a line in it" x i; S=$T; fi; rm -rf $'s/l\nf'
if mkfifo s/m/p 2>/dev/null; then
    for i in u p w; do
        KCL_7Z=$TMP/$i/7z; if [[ $i == w ]] && (( ! WIN )); then continue; fi
        add x m; is "a pipe, $i" "${R%%, and no links*}" "addJob: 1 x/m/p: $([[ $i == p ]] && echo "p7zip packs only files and folders" || echo "it is neither a file nor a folder nor a link")"
    done; rm -f s/m/p
fi
if links "a link"; then
    lns "$S/a" s/m/k; KCL_7Z=$TMP/u/7z; add x m; is "a link" "$R" 0; KCL_7Z=$TMP/p/7z; no "... p7zip" "x/m/k: p7zip packs only files and folders, and no links" x m; rm -f s/m/k
fi
# (names in the manifest: what is not on this system can be there too)
man M "$S/m"; N=(m)
mf() { M_p[1]=$2; rm -f "${L:?}"/tarchive.*; KCL_7Z=$TMP/$1/7z; call addJob t.zip A "$S" N x M "$L" "$O" W; }
is "(the manifest)" "${M_p[*]}" " x"
mf p $'x\377'; is "p7zip, a name that is no UTF-8 below a folder" "$R" "1 x/m/x"$'\377'": 7-Zip takes no name that is not UTF-8"
mf p $'\303\251'; is "... one in UTF-8" "$R" "0 1"
if (( WIN )); then for i in 'a?' aux 'NUL.x' 'Conin$'; do mf w "$i"; is "7-Zip for Windows, $i" "$R" "1 x/m/$i: 7-Zip for Windows cannot pack a file of this name"; done; fi
KCL_7Z=$TMP/u/7z; echo mine > "$O.tmp"; no "OUT.tmp" "something is there already where 7-Zip has to write: the name of the new archive and .tmp" x m; rm "$O.tmp"
KCL_7Z=/none; no "no 7-Zip" "KCL_7Z names no 7-Zip: /none" x m; KCL_7Z=$TMP/u/7z
b64 5.rar > r.rar; F=r.rar; no "a rar" "a rar can only be read" x m; F=''

kt_test_section "034: statuses, and what is there"
clear; en q f; en x d; en x/a f
# shellcheck disable=SC2016 # not here
for i in 'd 1 d' 'a 2 d a' 'rn 7 d a rn' 'rn 0 d a rn' 'a 255 d a'; do
    read -r v n w <<< "$i"; echo "if [ \"\$1\" = $v ]; then exit $n; fi" > u/act
    add x a; verbs u; is "$v says $n; no folder is left beside the lists" "$R$(ls -A "$L" | grep -v '^tarchive\.[0-9]*$')" "$n $w "
done
echo 'echo "error of $1" >&2; echo "word of $1"' > u/act
add x a; is "what each says is on stderr" "$(LC_ALL=C sort told.err | tr '\n' ' ')[$(<told)]" "error of a error of d error of rn word of a word of d word of rn []"
: > u/act
man M "$S/a"; N=(a)
# at WHAT WANT: the command W; and has 7-Zip been called
at() { rm -f u/calls; r=0; lim 60 "${W[@]}" > told 2> told.err </dev/null || r=$?; is "$1" "$r $(tail -n 1 told.err) $(ls u/calls 2>/dev/null)" "$2"; }
jo() { rm -f "$O" "${L:?}"/tarchive.*; call addJob "$1" A "$S" N x M "$L" "$O" W; }
zinit; ze q; ze 'x\000y' raw=1; zend > nul.zip; jo nul.zip; at "a NUL in a name that stays" "2 7-Zip: x?y: there is a NUL in this name, and 7-Zip would cut it off there "
jo t.zip; echo mine > "$O"; rm -f u/calls; r=0; lim 60 "${W[@]}" > told 2>&1 || r=$?; is "OUT came before the command ran" "$(( r > 0 )) $(<"$O") $(ls u/calls 2>/dev/null)" "1 mine "
jo t.zip; mv s/a s/b; at "a source is gone" "2 7-Zip: not all of the sources can be read "; mv s/b s/a
mkdir gone; echo > gone/a; T=$S S=$TMP/gone; man M "$S/a"; jo t.zip; S=$T; rm -r gone; at "DIR is gone" "2 $(tail -n 1 told.err) "
is "the old one is as it was" "$(cksum < t.zip)" "$(zinit; ze q d=one; zend | cksum)"
kt_test_log "034_SevenAddNo.sh completed"
