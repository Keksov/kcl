#!/usr/bin/env bash
# SevenLetters - changing a zip with the 7-Zip that is here, where the disk has the names of the archive in other letters: 7-Zip for
# Windows goes by those. And two names that it takes for the keyboard. Names that are in the archive twice: 044_SevenTwice.
source "$(dirname "${BASH_SOURCE[0]}")/tar_testlib.sh"
t_init SevenLetters "$0" "$@"
source "$(dirname "${BASH_SOURCE[0]}")/../../ttreecmp/ttreecmp.sh"
cd "$TMP" || exit 1
mkdir -p l out
L=$TMP/l

if tool 7z "all of it"; then
kt_test_log "7-Zip: $HOW ${__TAR_7Z[path]}"
mkdir -p s/d; Q=$(cd s && pwd -P)
P=${Q#/}; if [[ $HOW == native ]]; then P=$(cygpath -m "$Q"); P=${P:3}; fi
# the first folder of the way to the sources, its small letters big and its big ones small
T=${P%%/*}; X=''
for (( i = 0; i < ${#T}; i++ )); do c=${T:i:1}; if [[ $c == "${c^}" ]]; then X+=${c,}; else X+=${c^}; fi; done
kt_test_log "INTO is $X, on the disk there is $T"

kt_test_section "043: a folder of the archive is on the disk, in other letters"
echo new > s/v; echo new > s/d/v
zinit; ze "$X/" os=3 mode=40755; ze "$X/v" d='old\012'; ze "$X/d/v" d='old\012'; ze "$X/keep" d=k; zend > z.zip
GONE=("$X/v") KEEP=''; bringOk "a new file of the same size" z.zip "$X" v; came "... out again" "$X/v" s/v
GONE=("$X/d/v"); bringOk "... in a folder that both have" z.zip "$X" d; came "... out again" "$X/d/v" s/d/v
zinit; ze "$X/v/" os=3 mode=40755; ze "$X/keep" d=k; zend > e.zip
GONE=("$X/v/"); bringOk "a file in the place of a folder" e.zip "$X" v; came "... out again" "$X/v" s/v

kt_test_section "043: the folder of the caller has the names, in other letters"
mkdir -p cwd/docs/a; echo x > cwd/readme.txt
# in_ JOB WANTED ARG...: the command of JOB, in cwd; R = its status, testJob, verify against WANTED, and what is left
in_() {
    local job=$1 r=0 i want=$2
    shift 2
    O=$TMP/out/o.zip; rm -f "$O" "${L:?}"/tarchive.*
    call "$job" c.zip A "$@" "$L" "$O" W; if [[ $R != '0 '* ]]; then return; fi
    ( cd cwd && lim 60 "${W[@]}" ) > told 2>&1 </dev/null || r=$?
    i=S; if [[ $want != A ]]; then i=''; fi
    whole "$O" "$want" "$i" '' ''; R="$r $R:"; for i in "${!B_name[@]}"; do if [[ ${B_flag[i]} != *v* ]]; then R+=" ${B_name[i]}"; fi; done
}
zinit; ze README.txt d=1; ze Docs/a d=2; ze other d=3; zend > c.zip; call list c.zip A
sel README.txt; in_ deleteJob A S; is "delete a file" "$R" "0 0 0 3: other Docs/a"
sel Docs; in_ deleteJob A S; is "... a folder" "$R" "0 0 0 2: README.txt other"
sel README.txt; call renamed A zip "${S[0]}" Readme.TXT N; in_ renameJob N "${S[0]}" Readme.TXT; is "another name" "$R" "0 0 0 4: Readme.TXT other Docs/a"
sel Docs; call renamed A zip "${S[0]}" DOCS N; in_ renameJob N "${S[0]}" DOCS; is "... a folder" "$R" "0 0 0 4: README.txt other DOCS/a"
zinit; ze README.txt d=1; ze readme.txt d=2; zend > c.zip; call list c.zip A
sel README.txt; in_ deleteJob A S; is "both are in the archive: the one that was asked for" "$R" "0 0 0 1: readme.txt"
sel readme.txt; in_ deleteJob A S; is "... the other one" "$R" "0 0 0 1: README.txt"
is "nothing is left beside the lists" "$(ls -A l)" tarchive.1

if [[ $HOW == native ]]; then
    kt_test_section "043: the keyboard of Windows"
    # (7-Zip waits for a key at the first two)
    LIM=20; for i in 'conin$' 'CONOUT$'; do echo k > "s/$i"; bring c.zip '' "$i"; is "$i" "$R" "addJob: 1 $i: 7-Zip for Windows cannot pack a file of this name "; done
    for i in 'conin$.txt' conout 'xconin$'; do echo k > "s/$i"; bringOk "$i: it is packed" c.zip '' "$i"; done
fi
fi
kt_test_log "043_SevenLetters.sh completed"
