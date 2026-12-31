#!/usr/bin/env bash
# 007_Count.sh - the member Count: files, folders, others and bytes of some entries and
# all below them, of a folder, of the whole archive; what makes the sum a part; what is no
# longer there. By keys: 016_Count.sh.
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fma_testlib.sh"
fma_init "$(basename "$0" .sh)" "$@"
arcs "$TMP/a" <<'ARCS'
zinit; ze docs/ os=3 mode=40755; ze docs/img/x.png d=abc; ze docs/b d=12; ze docs2/c d=1; ze a.txt d=hello
ze ln os=3 mode=120777 d=docs; ze only/deep/f d=1; ze @ d=7777; ze '*/s' d=88; ze '$(touch hit)' d=1; ze $'x\377\ty/z' d=1; zend > a.zip
cp a.zip b.zip
zinit; zend > empty.zip
zinit; ze ok d=1; ze ../up d=1; ze /etc/x d=1; ze docs/a d=22; ze docs/../../x d=1; ze docs/z d=333; ze sub/s d=4444; ze x..y/..z d=1; zend > part.zip
zinit; les 2 1 2 8 8 $(( 0x7fffffffffffffff )); ze b/big x="$R" xl="$R" u=4294967295; ze b/small d=1; ze c d=12; zend > big.zip
zinit; les 2 1 2 8 8 9000000000000000; X=$R; for i in {1..112}; do ze b/$i x="$X" xl="$X" u=4294967295; done; ze c d=12; zend > sum.zip
{ th d/ 5 '' '' 755; th d/f 0 '' data; th hard 1 d/f; th lf 2 d/f; th ld 2 d; th dev 3; tend; } > l.tar
ARCS
A=$TMP/a
JOBS=0
eval "t_$(declare -f tjob.run)"; tjob.run() { JOBS=$(( JOBS + 1 )); t_tjob.run "$@"; }
# cn PLACE NAME... - R = the answer of Count for these names
cn() { local p=$1; shift; WANTED=("$@"); c Count "$p" WANTED; }

kt_test_section "007: files, folders, others, bytes, 1: a part"
obj; opn "$A/a.zip"
cn "$P"; is "before anything was read" "$R" "1 the archive has changed: Ctrl+R"
rd "$P"; JOBS=0
cn "$P" a.txt; is "a file" "$R" "0 1 0 0 5 0"
cn "$P" docs; is "a folder: itself and all below; not docs2" "$R" "0 2 2 0 5 0"
cn "$P" only; is "folders without an entry of their own" "$R" "0 1 2 0 1 0"
cn "$P" ln; is "a link: one of the others, no bytes" "$R" "0 0 0 1 0 0"
cn "$P" ln docs a.txt docs2; is "several" "$R" "0 4 3 1 11 0"
cn "$P" a.txt a.txt; is "one twice: once" "$R" "0 1 0 0 5 0"
cn "$P" @; r=$R; cn "$P" '*'; is "called @ and *" "$r|$R" "0 1 0 0 4 0|0 1 1 0 2 0"
cn "${P}*"; is "... in the place *" "$R" "0 1 0 0 2 0"
cn "$P" '$(touch hit)'; r=$R; for n in "${N_name[@]}"; do if [[ $n == x*y ]]; then cn "$P" "$n"; fi; done
is "a command, a byte that is no UTF-8" "$r|$R" "0 1 0 0 1 0|0 1 1 0 1 0"
cn "$P"; is "the whole archive" "$R" "0 9 7 1 20 0"
cn "${P}docs"; is "a place in it, not itself" "$R" "0 2 1 0 5 0"
cn "${P}docs" img; r=$R; cn "${P}docs/img" x.png; is "entries of it" "$r|$R" "0 1 1 0 3 0|0 1 0 0 3 0"
c Can count "$P"; is "Can count: yes; no job for any of it" "$R $JOBS" "0 0"
opn "$A/empty.zip"; rd "$P"; cn "$P"; is "an empty archive" "$R" "0 0 0 0 0 0"
if ktool.gnu tar; then
    TAR=$RESULT
    opn "$A/l.tar"; rd "$P"; cn "$P"; r=$R; cn "$P" hard; is "a tar: a hard link is a file as the panel shows it" "$r|$R" "0 2 1 3 8 0|0 1 0 0 4 0"
    # (a real tree, against find)
    mkdir -p "$TMP/t/tree/b c/d" "$TMP/t/tree/empty"; head -c 3000 /dev/zero > "$TMP/t/tree/b c/d/f"; echo 12345 > "$TMP/t/tree/.h"; : > "$TMP/t/tree/0"
    ( cd "$TMP/t" && "$TAR" -cf ../tree.tar tree )
    opn "$TMP/tree.tar"; rd "$P"; cn "$P" tree
    is "a real tree" "$R" "0 $(find "$TMP/t/tree" -type f | grep -c .) $(find "$TMP/t/tree" -type d | grep -c .) 0 $(( 3000 + 6 )) 0"
else skip "a tar" "no GNU tar"; fi

kt_test_section "007: a part is missing"
opn "$A/part.zip"; rd "$P"
cn "$P"; is "names that no panel can show, in the whole" "$R" "0 5 3 0 11 1"
cn "$P" docs; is "... in the folder asked for" "$R" "0 2 1 0 5 1"
cn "${P}docs"; is "... in the place" "$R" "0 2 0 0 5 1"
cn "$P" ok sub; is "... elsewhere" "$R" "0 2 1 0 5 0"
cn "$P" x..y; is "two dots in a name are none" "$R" "0 1 1 0 1 0"
opn "$A/big.zip"; rd "$P"
cn "$P" b; is "a size that is not known" "$R" "0 2 1 0 1 1"
cn "$P" c; is "... in another one" "$R" "0 1 0 0 2 0"
# (a listing of 7-Zip can have none at all; no archive here makes it do so)
at="__FV_FA_O_$O[at]"; declare -n z=__FV_FA_L${!at}_${O}_size n=__FV_FA_L${!at}_${O}_name
for i in "${!n[@]}"; do if [[ ${n[i]} == c ]]; then z[i]=''; fi; done; unset -n z n
cn "$P" c; is "... none in the listing" "$R" "0 1 0 0 0 1"
opn "$A/sum.zip"; rd "$P"; cn "$P"
is "a sum of more than 18 digits" "$R" "0 113 1 0 999000000000000002 1"

kt_test_section "007: what is no longer there"
CR='1 the archive has changed: Ctrl+R'
opn "$A/a.zip"; rd "$P"
cn "$P" none; is "a name that is not there" "$R" "$CR"
cn "$P" a.txt none; is "... beside one that is" "$R" "$CR"
cn "$P" ''; is "... an empty one" "$R" "$CR"
cn "${P}docs" img/x.png; is "... a path is no name" "$R" "$CR"
cn "${P}none"; r=$R; cn "${P}a.txt"; is "a place that is not there; one that is a file" "$r|$R" "$CR|$CR"
cn "$A/b.zip//"; r=$R; cn "${P}docs/.."; is "a place of another archive, one that is none" "$r|$R" "1 this is no place in the archive|1 this is no place in the archive"
rd "${P}docs"; cat "$A/part.zip" > "$A/a.zip"; cn "${P}docs" img; r=$R; rd "${P}docs/img"; cn "${P}docs" img
is "changed behind the panel: by the old listing until it is read again" "$r|$R" "0 1 1 0 3 0|$CR"
is "nothing of a name was run" "$(find "$TMP" -name hit; ls hit 2>/dev/null)" ''
kt_test_log "007_Count.sh completed"
