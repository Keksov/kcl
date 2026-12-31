#!/usr/bin/env bash
# SevenAddWhole - addJob for a zip with the 7-Zip that is here: testJob and verify, what stays by its bytes, folders on both
# sides, names, and what is unpacked again. More: 042_SevenAddMore.
source "$(dirname "${BASH_SOURCE[0]}")/tar_testlib.sh"
t_init SevenAddWhole "$0" "$@"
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

T=1782907201
xut $T; UT=$R; xnt $T; NT=$R; les 2 $(( 0x9999 )) 2 3; ODD=$R'\001\002\003'
old() {
zinit
ze a d=old; ze d/ os=3 mode=40755; ze d/f d=old; ze d/old os=3 mode=100755 "x=$UT" "xl=$UT" d=x; ze d/e/g/ os=3 mode=40711; ze d/e/g/mine a=33 "x=$NT$ODD" d=y c=remark
ze x/ os=3 mode=40700; ze x/a d=old; ze x/d/f d=old; ze x/d/e/g/ os=3 mode=40755; ze x/d/e/g/old d=1; ze x/d/e/g/z d=2; ze x/keep d=k; ze y/z d=y; ze m d=file
ze 'st*r?' d=5; ze 'end. ' d=6; ze sl os=3 mode=120777 d=a; ze behind dd=1 d=b
}
old; zend c='a remark' > z.zip
# (a name that a shell must not read a second time; each file is there for the comparison with it, too)
SH='$(touch hit)'; echo e > "s/$SH"

kt_test_section "035: on top"
GONE=() KEEP=''; bringOk "new ones" z.zip '' f none new
GONE=(a); bringOk "odd names, one is replaced" z.zip '' a -x @y "ü ё" ",;[x] \$&'" "$SH"; is "... no name is run" "$([[ -e hit || -e s/hit ]]; echo $?)" 1; came "... it is the new one" a s/a
GONE=(d/ d/f d/e/g/); bringOk "a folder to a folder" z.zip '' d
A_name=("${B_name[@]}"); sel d/e/g/mine d/old d/f d/e/k; is "... what was in it, and what is new" "${#S[@]}" 4; came "... " d/f s/d/f
GONE=(m); bringOk "a folder in the place of a file" z.zip '' m

kt_test_section "035: into a folder"
# (beside the way to the sources, not below the file a)
old; ze "$P" d=own; ze "${P%%/*}x" d=own; zend c='a remark' > z.zip
GONE=(); bringOk "new ones, an own entry has the first part of the long way" z.zip x none new f -x "ü ё" "$SH"; is "... no name is run" "$([[ -e hit || -e s/hit ]]; echo $?)" 1
came "... out again" "x/ü ё/é" "s/ü ё/é"; came "... another one" x/new/deep/er/x s/new/deep/er/x
bringOk "a folder without an entry of its own" z.zip y f new; bringOk "a deep one" z.zip d/e/g f none
GONE=(x/a x/d/f x/d/e/g/z) KEEP=x/d/e/g; bringOk "a folder that both have, without an entry; one below it that has one" z.zip x d a m
A_name=("${B_name[@]}"); sel x/d/f x/d/e/k x/d/e/g/old x/d/e/g/z; is "... it is one of both" "${#S[@]}" 4; came "... what is new" x/d/e/g/z s/d/e/g/z
b=$(printf '%s\n' "${B_name[@]}" | sort | uniq -d); is "... no name is there twice" "$b" ''
cp "$O" two.zip; GONE=(x/a x/m/x x/d/f x/d/e/k x/d/e/g/z) KEEP='x/m x/d/e/g'; bringOk "once more: all of it is there" two.zip x a m d
zinit; ze q/ os=3 mode=40755; ze q/d/ os=3 mode=40700 "x=$UT"; ze q/d/e/ os=3 mode=40711; ze q/d/e/g/ os=3 mode=40755; ze q/d/e/g/mine d=1; ze q/d/e/k d=2; zend > deep.zip
GONE=(q/d/e/k) KEEP='q/d q/d/e q/d/e/g'; bringOk "three deep, each with an entry: they stay as they are" deep.zip q d; is "... so many" "${#B_name[@]}" 8
GONE=() KEEP=''; zinit; ze "$P/" os=3 mode=40755; ze "$P/keep" d=1; zend > long.zip
bringOk "INTO is where the sources are: no rename" long.zip "$P" a d none
zinit; ze x/ os=3 mode=40755; ze "$P/a" d=own; ze "$P/ab" d=own; zend > own.zip
bring own.zip x a; is "an own entry with the long name" "$R" "addJob: 1 $P/a: 7-Zip needs this name for a moment, to pack a source "
bringOk "... another source" own.zip x f; bringOk "... on top" own.zip '' f
lns "$Q" way 2>/dev/null
if [[ -L way ]]; then T=$Q Q=$TMP/way; bringOk "the sources are below a link" z.zip x f none; Q=$T; fi
fi
kt_test_log "035_SevenAddWhole.sh completed"
