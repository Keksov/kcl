#!/usr/bin/env bash
# 046_MoveOutMore.sh - `Get` with `move`, and `Remove` with `moved`, without a screen: what is not known to have come out as it is in
# the archive has a word, so that it stays there; and no listing but that of `Get` is right for the other one. By keys: 044_MoveOut.sh.
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fma_testlib.sh"
fma_init "$(basename "$0" .sh)" "$@"
source "$FM_SUITE_DIR/fma_getlib.sh"
obj
source "$FM_SUITE_DIR/fma_chglib.sh"
# gm NAME... - as g of fma_getlib.sh, in P and with the word `move`
gm() {
    local i r
    D=$TMP/o/$(( ++GNO ))/D
    mkdir -p -- "$D"
    GN=("$@") GW=(old old old)
    c Get "$P" GN "$D" GW move
    r=$R
    tree_
    r+=" / $REPLY/ "
    for i in "${!GW[@]}"; do r+="$i:${GW[i]}|"; done
    sh "$r"
}
GNO=100 IN_='it stays in the archive: '
LK='(a link: where it leads cannot be compared)' TW='(there is more than one of this name)'

kt_test_section "046: a tar"
if ! tarchive.can tar add; then skip "a tar" "$RESULT"; else
arcs "$A" <<'ARCS'
{ th a 0 '' 1; th d/ 5 '' '' 755; th d/x 0 '' 1; th d/y 0 '' 7; th a 0 '' 22; th d/x 0 '' 33; th d/ 5 '' '' 755; th b 0 '' b; th b/u 0 '' u; th ok/ 5 '' '' 755; th ok/f 0 '' f; th hard 1 ok/f; tend; } > d.tar
{ th t 0 '' t; th l 2 t; tend; } > l.tar
ARCS
opn "$A/d.tar"; rd "$P"
g "$P" a d; is "F5: no word" "$R" '0 / a=22 d/ d/x=33 d/y=7 / '
gm a d b ok; t "two of one name, and what is below a file: a word each; the file itself does not come" "0 / d/ d/x=33 d/y=7 ok/ ok/f=f / 0:${IN_}a $TW|1:${IN_}d/x $TW|2:*b/u (an unsafe name)*|"
gm a; t "... by itself" "0 / / 0:${IN_}a $TW|"
opn "$A/l.tar"; rd "$P"; gm t
is "a tar says where a link leads" "$R" '0 / t=t / '
fi

kt_test_section "046: a zip"
if ! tarchive.can zip delete; then skip "a zip" "$RESULT"; else
arcs "$A" <<'ARCS'
zinit; ze docs/b d=1; ze docs/l os=3 mode=120777 d=b; ze ln os=3 mode=120777 d=docs; ze x d=22; ze more/y d=333; zend > l.zip
ARCS
opn "$A/l.zip"; rd "$P"
gm docs ln x more
t "a link stays, and the folder with one in it; the others have no word" "0 / docs/ docs/b=1 *more/ more/y=333 x=22 / 0:*${IN_}docs/l $LK|1:${IN_}ln $LK|"
rm_ x; r=$R; ents; is "Remove" "$r|$R" '0 +3|0 docs ln more'
fi

kt_test_section "046: the listing that Get read"
if one_; then
at_ "$X"; keep_ "$X"
mvd() { GN=("$@") RUNS=0; c Remove "$P" GN moved; did_; }
mvd keep; kept "no Get before" "$CR"
gm keep; cat "$X" > "$X.2"; touch -t 200201010101 "$X.2"; mv -f "$X.2" "$X"; rd "$P" fresh; keep_ "$X"
mvd keep; kept "another archive, and it is listed anew: not that one" "$CR"
gm keep; rd "$P"; mvd keep; r=$R; ents; t "read again and the same: as asked" '0 * docs'; is "... done" "$r" '0 +3'
mvd docs; t "a second time" "$CR"
fi
kt_test_log "046_MoveOutMore.sh completed"
