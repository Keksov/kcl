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
zinit; ze docs/a d=1; ze gone/x d=1; ze f.txt d=1; zend > old; cp old c.zip
zinit; ze docs/a d=55555; ze docs/b d=55555; ze new d=1; ze f.txt d=666666; zend > new
zinit; ze a d=11; ze a/b d=22; ze a/c/d d=1; ze z d=1; ze l os=3 mode=120777 d=zz; ze l/x d=22; ze zz/k d=1; ze zz/f d=1; ze zz/f/deep/x d=1; ze zz/g d=333; zend > below.zip
zinit; for i in {10..70}; do ze "m/d$i/f" d=$i; ze "m/d$i/s/g" d=1; done; ze m/d10!/h d=1; ze m/file d=7; ze m-/x d=1; ze m/d11/s/g/x d=1; ze m/d12/../q d=1; ze n/d13/f d=1; zend > many.zip
few() { for i in {10..19}; do ze "$1d$i/f" d=$i; ze "$1d$i/s/g" d=1; done; ze "$1e" d=5; }
zinit; few ''; few w/; ze x/y d=1; zend > clean.zip
zinit; few ''; ze ../up d=1; zend > up.zip
zinit; few ''; ze e/below d=1; zend > over.zip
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
rd "${P}*"; cn "${P}*"; is "... in the place *" "$R" "0 1 0 0 2 0"
rd "$P"; cn "$P" '$(touch hit)'; r=$R; for n in "${N_name[@]}"; do if [[ $n == x*y ]]; then cn "$P" "$n"; fi; done
is "a command, a byte that is no UTF-8" "$r|$R" "0 1 0 0 1 0|0 1 1 0 1 0"
cn "$P"; is "the whole archive" "$R" "0 9 7 1 20 0"
rd "${P}docs"; cn "${P}docs"; is "a place in it, not itself" "$R" "0 2 1 0 5 0"
cn "${P}docs" img; r=$R; rd "${P}docs/img"; cn "${P}docs/img" x.png; is "entries of it" "$r|$R" "0 1 1 0 3 0|0 1 0 0 3 0"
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
rd "${P}docs"; cn "${P}docs"; is "... in the place" "$R" "0 2 0 0 5 1"
rd "$P"; cn "$P" ok sub; is "... elsewhere" "$R" "0 2 1 0 5 0"
cn "$P" x..y; is "two dots in a name are none" "$R" "0 1 1 0 1 0"
opn "$A/big.zip"; rd "$P"
cn "$P" b; is "a size that is not known" "$R" "0 2 1 0 1 1"
cn "$P" c; is "... in another one" "$R" "0 1 0 0 2 0"
# (a listing of 7-Zip can have none at all; no archive here makes it do so)
at="__FV_FA_O_$O[at]"; declare -n z=__FV_FA_L${!at}_${O}_size n=__FV_FA_L${!at}_${O}_name
for i in "${!n[@]}"; do if [[ ${n[i]} == c ]]; then z[i]=''; fi; done; unset -n z n; rd "${P}b"; rd "$P"
cn "$P" c; is "... none in the listing" "$R" "0 1 0 0 0 1"
opn "$A/sum.zip"; rd "$P"; cn "$P"
is "a sum of more than 18 digits" "$R" "0 113 1 0 999000000000000002 1"

kt_test_section "007: below a file or a link"
opn "$A/below.zip"; rd "$P"; c Title "$P"; is "the title of the folder that shows such a file: a part" "$R" "0 @/a/below.zip (part)"
cn "$P"; is "what is below them is left out, a part" "$R" "0 5 1 1 8 1"
cn "$P" a; r=$R; cn "$P" l; is "the file, the link" "$r|$R" "0 1 0 0 2 1|0 0 0 1 0 1"
cn "$P" z; r=$R; cn "$P" zz; is "another file; the folder that holds one" "$r|$R" "0 1 0 0 1 0|0 3 1 0 5 1"
rd "${P}zz"; c Title "${P}zz"; is "... its title" "$R" "0 @/a/below.zip/zz (part)"
cn "${P}zz" g; r=$R; cn "${P}zz" f; is "... in it" "$r|$R" "0 1 0 0 3 0|0 1 0 0 1 1"

kt_test_section "007: one, some, many, all: the same as entry by entry"
# (NAIVE: the sums of WANTED in the folder $1 of the listing, by the words of README)
naive() {
    local -n nn=__FV_FA_L0_${O}_name nk=__FV_FA_L0_${O}_kind nz=__FV_FA_L0_${O}_size
    local i n p h w f=0 d=0 o=0 s=0 q=0 in
    local -A no=() want=()
    for w in "${WANTED[@]}"; do want["n$w"]=1; done
    for i in "${!nn[@]}"; do if [[ ${nk[i]} != d ]]; then no["/${nn[i]}"]=1; fi; done
    for i in "${!nn[@]}"; do
        n=${nn[i]}
        if [[ -n $1 ]]; then if [[ $n == "$1"/* ]]; then w=${n:${#1} + 1}; else continue; fi; else w=$n; fi
        if (( ${#WANTED[@]} )) && [[ -z ${want["n${w%%/*}"]-} ]]; then continue; fi
        h='' p=$n
        while [[ $p == */* ]]; do p=${p%/*}; if [[ -n ${no["/$p"]-} ]]; then h=1; fi; done
        if [[ -n $h || $n == /* || /$n/ == */../* ]]; then q=1; continue; fi
        case ${nk[i]} in f) f=$(( f + 1 )) s=$(( s + nz[i] )) ;; d) d=$(( d + 1 )) ;; *) o=$(( o + 1 )) ;; esac
    done
    NAIVE="0 $f $d $o $s $q"
}
# same DIR NAME... - rc 1: BAD = how the two differ
same() { local p=$1; shift; cn "$P$p" "$@"; naive "$p"; if [[ $R != "$NAIVE" ]]; then BAD+="[$p: ${*:0:3} ... $#: $R want $NAIVE] "; fi; }
opn "$A/many.zip"; BAD=''
rd "$P"; same ''; same '' m; same '' m m- n; same '' m-
rd "${P}m"; all=("${N_name[@]}"); same m; same m "${all[@]}"; same m "${all[@]:0:4}"; same m "${all[@]:0:55}"; same m "${all[@]:8:60}"; same m file d10; same m 'd10!'
r=(); for (( i = ${#all[@]} - 1; i > 1; i-- )); do r+=("${all[i]}"); done; same m "${r[@]}"
is "with unsafe names among them, in two orders, a \`!\` that sorts before the \`/\`" "$BAD" ''
rd "${P}n"; same n; rd "${P}m/d11"; same m/d11; same m/d11 s; rd "${P}m/d12"; same m/d12; rd "${P}m/d70"; same m/d70; same m/d70 f s
is "... deeper" "$BAD" ''
opn "$A/below.zip"; rd "$P"; same ''; same '' "${N_name[@]}"; rd "${P}zz"; same zz; same zz "${N_name[@]}"
opn "$A/a.zip"; rd "$P"; all=("${N_name[@]}"); same '' "${all[@]}"; for n in "${all[@]}"; do same '' "$n"; done
is "... the other archives" "$BAD" ''
for z in clean up over; do
    opn "$A/$z.zip"; rd "$P"; all=(d{10..19}); same ''; same '' "${all[@]}"; same '' "${all[@]}" e; same '' "${all[@]:0:9}"; same '' "${all[@]:2:5}"
    if [[ $z == clean ]]; then rd "${P}w"; same w; same w "${all[@]}"; same w "${all[@]:1}"; same w "${N_name[@]}"; fi
done
is "... all folders, all but one, half of them; with others that no panel shows beside them" "$BAD" ''
opn "$A/clean.zip"; rd "$P"; at="__FV_FA_O_$O[at]"; declare -n z=__FV_FA_L${!at}_${O}_size n=__FV_FA_L${!at}_${O}_name
for i in "${!n[@]}"; do if [[ ${n[i]} == w/d15/f ]]; then z[i]=''; fi; done; unset -n z n
cn "$P"; r=$R; cn "$P" d10 d11 d12 d13 d14 d15; is "... a size that is missing, in all of it; not in others" "$r|$R" "0 43 42 0 61 1|0 12 12 0 18 0"

kt_test_section "007: what is no longer there"
CR='1 the archive has changed: Ctrl+R'
opn "$A/a.zip"; rd "$P"
cn "$P" none; is "a name that is not there" "$R" "$CR"
cn "$P" a.txt none; is "... beside one that is" "$R" "$CR"
cn "$P" ''; is "... an empty one" "$R" "$CR"
rd "${P}docs"; cn "${P}docs" img/x.png; is "... a path is no name" "$R" "$CR"
cn "${P}none"; r=$R; cn "${P}a.txt"; is "a place that is not there; one that is a file" "$r|$R" "$CR|$CR"
rd "$P"; cn "${P}docs" img; r=$R; rd "${P}docs"; cn "$P" docs; is "a folder that is not the one shown" "$r|$R" "$CR|$CR"
O1=$O P1=$P
opn "$A/c.zip"; rd "$P"; cat "$A/new" > "$A/c.zip"; cn "$P" docs; r=$R; rd "${P}gone"; r+="|$R"
cn "$P" docs; r+="|$R"; cn "$P"; is "listed anew without the folder asked for: the old rows are not counted by the new listing" "$r|$R" "0 1 1 0 1 0|1 this folder is not in the archive|$CR|$CR"
c Enter "$P" docs; is "... nor entered" "$R" "$CR"
rd "$P"; cn "$P" docs; r=$R; c Enter "$P" docs; is "... read again: the new ones" "$r|$R" "0 2 1 0 10 0|0 @/a/c.zip//docs"
O=$O1 P=$P1; rd "${P}docs"
cn "$A/b.zip//"; r=$R; cn "${P}docs/.."; is "a place of another archive, one that is none" "$r|$R" "1 this is no place in the archive|1 this is no place in the archive"
rd "${P}docs"; cat "$A/part.zip" > "$A/a.zip"; cn "${P}docs" img; r=$R; rd "${P}docs/img"; cn "${P}docs" img
is "changed behind the panel: by the old listing until it is read again" "$r|$R" "0 1 1 0 3 0|$CR"
is "nothing of a name was run" "$(find "$TMP" -name hit; ls hit 2>/dev/null)" ''
kt_test_log "007_Count.sh completed"
