#!/usr/bin/env bash
# SevenStays - deleteJob for a zip with the 7-Zip that is here: what stays, by its bytes; names, an empty result, encrypted
# ones. The other calls: 032_SevenWhole.
source "$(dirname "${BASH_SOURCE[0]}")/tar_testlib.sh"
t_init SevenStays "$0" "$@"
cd "$TMP" || exit 1
mkdir -p l out
L=$TMP/l O=$TMP/out/new.zip

if tool 7z "all of it"; then
kt_test_log "7-Zip: $HOW ${__TAR_7Z[path]}"

# cut FILE NAME...: these taken away; R = the status, what testJob and verify say. RAW: the names as the zip has them, when
# they are others: then R ends in `bytes`, when what stays is not all as it was
cut() {
    local f=$1 st was
    shift
    rm -f "$O" "${L:?}"/tarchive.*
    unset -v ${!A_*}; call list "$f" A
    if [[ $R != "0 "* ]]; then R="list: $R"; return; fi
    sel "$@"
    was=$(cksum "$f")
    goes deleteJob "$f" A S "$L" "$O"
    if [[ $R != 0 ]]; then R+=" $(<told.err)"; return; fi
    st=$R; whole "$O" A S '' ''; st+=" $R"
    [[ $was == "$(cksum "$f")" ]] || st+=" changed"
    if [[ -n ${RAW+x} ]]; then
        zread "$f" "${RAW[@]}"; was=$R; zread "$O"
        if [[ $was != "$R" ]]; then st+=" bytes"; kt_test_log "was:"$'\n'"$was"$'\n'"is:"$'\n'"$R"; fi
    fi
    R=$st
}
T=1782907201
xut $T; UT=$R; xnt $T; NT=$R; xux $T; UX=$R
les 2 $(( 0x9999 )) 2 3; ODD=$R'\001\002\003'
# (`data data data data data` and a LF, deflated)
DEF='\113\111\054\111\124\110\101\047\271\000'
kt_test_section "039: a zip, what stays"
zinit
ze gone d=gone; ze plain os=3 mode=100644 d=plain; ze old os=3 mode=100755 "x=$UT" "xl=$UT" d=x; ze ntfs a=32 "x=$NT" d=y c=remark
ze ux os=3 mode=104711 "x=$UX$ODD" "xl=$ODD" d=z; ze d/ os=3 mode=40700; ze d/in d=in; ze d/s/x d=x; ze dd d=dd; ze d.x d=dx
ze 'b\377yte' raw=1 d=1; ze é fl=2048 d=2; ze 'é\012\140' raw=1 fl=2048 d=3; ze 'cr\015' raw=1 d=4; ze 'st*r?' d=5; ze 'a"q|<>' os=3 mode=100600 d=6
ze ' lead' d=7; ze 'end. ' d=8; ze aux d=9; ze dos\\x d=0; ze -x d=x; ze sl os=3 mode=120777 d=plain; ze none; ze ro a=33 d=r; ze behind dd=1 d=behind os=3 mode=100644
zend c='the \000 remark' > z.zip
RAW=(gone); cut z.zip gone; is "one goes, all others are the same to the byte" "$R" "0 0 0 ${#B_name[@]}"; is "... and are all there" "$(( ${#A_name[@]} - ${#B_name[@]} ))" 1
RAW=(d/ d/in d/s/x); cut z.zip d; is "a folder: nothing beside it" "$R" "0 0 0 ${#B_name[@]}"
RAW=(d/s/x); cut z.zip d/s; is "a folder that has no entry" "$R" "0 0 0 ${#B_name[@]}"
RAW=(d/); sel d/; call list z.zip A; zread z.zip nothing; w=$R; zread z.zip "${RAW[@]}"; if [[ $w != "$R" ]]; then w=1; else w=0; fi; is "(the comparison sees one entry less)" "$w" 1
# (each by its name; those that cannot be asked for are refused)
call list z.zip A; all=("${A_name[@]}") flags=("${A_flag[@]}") raws=("${A_raw[@]}")
no=0; for i in "${!all[@]}"; do
    n=${all[i]}
    case $n in -x|' lead'|'end. '|aux|'st*r?'|'a"q|<>'|é|sl|none) ;; *) continue ;; esac
    RAW=("$n"); [[ $n == dos* ]] && RAW=('dos\x'); cut z.zip "$n"
    if [[ ${flags[i]} == *n* ]]; then is "by its name: $n: refused" "$R" "deleteJob: 1 $n: 7-Zip cannot be asked for it by its name "
    elif [[ $HOW == p7zip && $n == é ]]; then is "p7zip, $n beside a name that is no UTF-8" "${R%%:*}" "2 7-Zip"
    else is "by its name: $n" "$R" "0 0 0 ${#B_name[@]}"; fi
done
unset -v RAW
zinit; ze ./a/x d=1; ze ../b d=2; ze a//y d=3; ze b2 d=4; ze d/ os=3 mode=40755; ze d/./x d=1; zend > dot.zip
RAW=(b2); cut dot.zip b2; is "names with ./ .. and // stay" "$R" "0 0 0 ${#B_name[@]}"; RAW=(a//y); cut dot.zip a/y
is "... // goes" "$R" "0 0 0 ${#B_name[@]}"
unset -v RAW; cut dot.zip ../b; is "... but .. cannot be asked for" "$R" "deleteJob: 1 ../b: 7-Zip cannot be asked for it by its name "
cut dot.zip a; is "... nor ./" "$R" "deleteJob: 1 a/x: 7-Zip cannot be asked for it by its name "
zinit; ze 'x\377' raw=1 d=1; ze xÿ fl=2048 d=2; ze x d=3; zend > latin.zip
RAW=(x); cut latin.zip x; is "a plain name beside a name that is no UTF-8" "$R" "0 0 0 ${#B_name[@]}"; unset -v RAW
cut latin.zip xÿ
if [[ $HOW == p7zip ]]; then is "p7zip would take xÿ for it" "${R%%:*} $([[ $R == *"no UTF-8"* ]]; echo $?)" "2 7-Zip 0"; else is "xÿ goes, and the other one stays" "$R" "0 0 0 2"; fi
zinit; ze 'x\000y' raw=1; ze a; zend > nul.zip; call list nul.zip A; if [[ $R == '0 '* ]]; then cut nul.zip a; is "a NUL" "$R" "2 7-Zip: x?y: there is a NUL in this name, and 7-Zip would cut it off there"; else skip "a NUL" "this one lists no such zip: $R"; fi
zinit; ze a d=1; ze d/b d=2; zend c=remark > two.zip
cut two.zip a d; is "all of it: an empty zip" "$R $(wc -c < "$O" | tr -d ' ')" "0 0 0 0 28"
cp "$O" none.zip; call list none.zip A; is "... it can be listed" "$R" "0 0"
rm -f out/*; O="$TMP/out/no dot"; cut two.zip a; is "a name without a dot" "$R $(ls out)" "0 0 0 2 no dot"; rm -f "$O"
O=$TMP/out/wrong.7z; cut two.zip a; is "a zip that is called .7z" "$R" "0 0 0 2"; rm -f "$O"; O=$TMP/out/new.zip
b64 e.zip > enc.zip; cut enc.zip sub; is "encrypted, it stays" "$R" "deleteJob: 1 empty: it is encrypted and stays, and nobody could test the new archive without its password "
cut enc.zip empty sub/deep/f; is "... all that is encrypted goes" "$R ${B_name[*]}" "0 0 0 2 sub sub/deep"
{ printf 'MZ stub'; cat two.zip; } > stub.zip; call list stub.zip A; r=$R; cut stub.zip a
kt_test_start "something in front of it: right, or a failure"; case $R in "0 0 0 2"|[1-9]*|deleteJob:*|list:*) kt_test_pass "$r, $R" ;; *) kt_test_fail "$R" ;; esac
fi
kt_test_log "039_SevenStays.sh completed"
