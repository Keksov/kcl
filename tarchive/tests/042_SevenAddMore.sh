#!/usr/bin/env bash
# SevenAddMore - addJob with the 7-Zip that is here: a 7z, links, and on Windows a folder in other letters than on the disk. The
# rest: 035_SevenAddWhole.
source "$(dirname "${BASH_SOURCE[0]}")/tar_testlib.sh"
t_init SevenAddMore "$0" "$@"
source "$(dirname "${BASH_SOURCE[0]}")/../../ttreecmp/ttreecmp.sh"
cd "$TMP" || exit 1
mkdir -p l out
L=$TMP/l

if tool 7z "all of it"; then
kt_test_log "7-Zip: $HOW ${__TAR_7Z[path]}"
mkdir -p s/d/e/g s/none s/new/deep/er 's/ü ё' s/m
for i in a f d/f d/e/k d/e/g/z new/deep/er/x 'ü ё/é' m/x; do echo "new $i" > "s/$i"; done
echo b > s/-x; echo c > s/@y; echo d > "s/,;[x] \$&'"
Q=$(cd s && pwd -P)
P=${Q#/}; if [[ $HOW == native ]]; then P=$(cygpath -m "$Q"); P=${P:3}; fi

zinit; ze a d=old; ze x/ os=3 mode=40700; ze x/keep d=k; ze m/y d=y; zend > z.zip; GONE=() KEEP=''

kt_test_section "042: the folder"
if [[ $HOW == native ]]; then
    mkdir "Long name of a folder" Src; for i in "Long name of a folder" Src; do cp -R s/f s/none "$i/"; done
    T=$Q; Q=$TMP/sRC; bringOk "the folder in other letters than on the disk" z.zip x f none
    Q=$TMP/"LONG Name of a FOLDER"; x=$(cygpath -u "$(cygpath -ms "$Q")")
    if [[ $x == *~* ]]; then bringOk "... a long name" z.zip x f none; Q=$x; bringOk "... by its short name" z.zip x f none; else skip "... a long name" "it has no short one here"; fi
    Q=$T
fi

kt_test_section "042: a 7z"
cp -R s t7; mkdir t7/x; mv t7/d t7/a t7/x/; echo old > t7/x/d/e/g/old; man M "$TMP/t7/x" "$TMP/t7/f"
N=(x f); O=$TMP/a.7z; rm -f "${L:?}"/tarchive.*; goes createJob 7z "$TMP/t7" N "$L" "$O"; is "(an archive)" "$R" 0
bringOk "on top" a.7z '' f new; came "... it is the new one" new/deep/er/x s/new/deep/er/x
bringOk "into a folder, one that both have" a.7z x d a -x; A_name=("${B_name[@]}"); sel x/d/e/g/old x/d/e/g/z x/a; is "... all is there" "${#S[@]}" 3; came "... " x/d/f s/d/f

kt_test_section "042: links"
if links "links"; then
    lns "$Q/a" s/m/k; if (( GONE )); then lns nothing s/m/no; fi; lns "$Q/d" s/m/dl
    for i in z.zip a.7z; do
        GONE=(); bring "$i" x m; w="0 0 0 ${#B_name[@]}"
        if [[ $HOW == p7zip ]]; then is "$i: p7zip and links" "${R%%, and no links*}" "addJob: 1 x/m/${R:12:0}$(printf %s "${R#*x/m/}" | sed 's/:.*//'): p7zip packs only files and folders"
        elif [[ $HOW == native ]]; then kt_test_log "$i: 7-Zip for Windows and links: $R"
        else is "$i: links" "$R" "$w"; fi
    done
    rm -f s/m/k s/m/no s/m/dl
fi
fi
kt_test_log "042_SevenAddMore.sh completed"
