#!/usr/bin/env bash
# SevenWhole - createJob and deleteJob with the 7-Zip that is here: what stays of a zip, by its bytes; names, an empty
# result, a 7z, encrypted ones; what is packed against its manifest; links, rights, what goes away; statuses that lie.
source "$(dirname "${BASH_SOURCE[0]}")/tar_testlib.sh"
t_init SevenWhole "$0" "$@"
source "$(dirname "${BASH_SOURCE[0]}")/../../ttreecmp/ttreecmp.sh"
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
kt_test_section "032: a zip, what stays"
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
kt_test_start "something in front of it: right, or a failure"; case $R in "0 0 0 2"|[1-9]*|deleteJob:*) kt_test_pass "$r, $R" ;; *) kt_test_fail "$R" ;; esac

kt_test_section "032: a new one"
mkdir -p 's/d/e/leer' 's/d/Кириллица ё' s/m; echo a > s/a; echo b > s/-x; echo c > s/@y; echo d > 's/d/Кириллица ё/é ü.txt'; : > s/d/none; echo e > 's/d/e/,;[x] $&'"'"; echo f > 's/ü 1'; head -c 70000 /dev/zero > s/d/big; TZ=UTC0 touch -t 202607011200.01 s/a; chmod 750 s/-x
long=$(printf '%0100d' 0); echo l > "s/$long"
# new KIND NAME...: packed; R = the status, what testJob and verify say
new() {
    local k=$1 st n
    local -a p=()
    shift
    N=("$@"); for n; do p+=("$TMP/s/$n"); done
    man M "${p[@]}"; rm -f "$O" "${L:?}"/tarchive.*
    goes createJob "$k" "$TMP/s" N "$L" "$O"
    if [[ $R != 0 ]]; then R+=" $(<told.err)"; return; fi
    st=$R; whole "$O" '' '' M ''; R="$st $R"
}
for k in zip 7z; do
    O=$TMP/out/new.$k
    new $k a -x @y d 'ü 1' "$long"; is "$k: all is in it" "$R" "0 0 0 ${#B_name[@]}"; is "... so many" "${#B_name[@]}" 13
    call kindOf "$O"; is "... it is one" "$R $REPLY" "0 $k name"
    sel a; for i in "${!B_name[@]}"; do case ${B_name[i]} in a) ma="${B_mtime[i]}" ;; -x) mx=${B_mode[i]} ;; esac; done
    is "... the time" "$(( ma - T ))" 0
    if [[ $HOW == native ]]; then is "... no rights, from Windows" "$mx" ''; elif (( ! WIN )); then is "... the rights" "$mx" 750; fi
    room; unpack "$O" d 'ü 1'; is "... and out again" "$R" "0 whole whole"; cmp -s s/d/big "$IN/d/big"; is "... what is in it" "$?" 0
    cp "$O" "t.$k"; O=$TMP/out/less.$k
    cut "t.$k" d/e a "$long"; is "$k: some go" "$R" "0 0 0 8"
    room; unpack "$O" d; is "... the others are right" "$R" "0 whole"; cmp -s s/d/big "$IN/d/big"; is "... what is in them" "$?" 0
    call list "t.$k" A; cut "t.$k" "${A_name[@]}"; is "$k: all go" "$R" "0 0 0 0"
    O="$TMP/out/no dot"; new $k a; is "$k: a name without a dot" "$R $(ls out | tr '\n' ' ')" "0 0 0 1 $(ls out | tr '\n' ' ')"; [[ -f $O && ! -e $O.$k ]]; is "... that very one" "$?" 0; rm -f "$O"
done
if (( ! WIN )); then O="$TMP/out/*?[a] -x.zip"; new zip a; is "a name like a pattern" "$R" "0 0 0 1"; cp "$O" "in*.zip"; cut "in*.zip" a; is "... of the old one, too" "$R" "0 0 0 0"; rm -f "$O"; fi
O=$TMP/out/e.7z; new 7z $'\360\237\230\200'
echo e > $'s/\360\237\230\200' 2>/dev/null
new 7z $'\360\237\230\200'
if (( ${__TAR_7Z[flat]} )); then is "an emoji: not with this one" "${R%% $'\360'*}" "createJob: 1"; else is "an emoji" "$R" "0 0 0 1"; fi
b64 odd.7z > names.7z; cut names.7z a_b; is "a 7z with odd names" "$R" "0 0 0 ${#B_name[@]}"
b64 e.7z > enc.7z; call list enc.7z A; e=(); for i in "${!A_name[@]}"; do if [[ ${A_flag[i]} == *e* ]]; then e+=("${A_name[i]}"); fi; done
cut enc.7z nothing; is "nothing to delete" "$R" "deleteJob: 1 nothing to delete "
for i in "${!A_name[@]}"; do if [[ ${A_flag[i]} != *e* && ${A_kind[i]} == f ]]; then cut enc.7z "${A_name[i]}"; is "an encrypted 7z" "${R%%it is*}" "deleteJob: 1 ${e[0]}: "; break; fi; done
cut enc.7z "${e[@]}"; kt_test_start "... all that is encrypted goes: right, or a failure"; case $R in "0 0 0 "*|[1-9]*) kt_test_pass "$R" ;; *) kt_test_fail "$R" ;; esac

kt_test_section "032: links, and what cannot be read"
O=$TMP/out/l.zip
if links "links"; then
    ln -s "$TMP/s/a" s/m/k; if (( GONE )); then ln -s nothing s/m/no; fi; ln -s "$TMP/s/d" s/m/dl
    for k in zip 7z; do
        O=$TMP/out/l.$k; new $k m; w="0 0 0 $(( 3 + GONE ))"
        if [[ $HOW == p7zip ]]; then w="2 7-Zip"; R=${R%%:*}
        # (what 7-Zip for Windows makes of the links of these runtimes is for `verify`)
        elif [[ $HOW == native && $R != "$w" ]]; then kt_test_log "7-Zip for Windows and links: $R"; w=$R; fi
        is "$k: links" "$R" "$w"
    done
    rm -f s/m/k s/m/no s/m/dl
fi
if (( ! WIN )) && [[ $(id -u) != 0 ]]; then
    echo x > s/m/shut; chmod 0 s/m/shut; O=$TMP/out/shut.zip; new zip m; is "a file that cannot be read" "$(( ${R%% *} > 0 ))" 1; chmod 644 s/m/shut; rm -f s/m/shut
else skip "a file that cannot be read" "all can be read here"; fi
{ : > $'s/m/x\377'; } 2>/dev/null; x=(s/m/*)
if [[ ${x[0]} == $'s/m/x\377' ]]; then
    O=$TMP/out/latin.zip; new zip m
    if [[ $HOW == p7zip ]]; then is "p7zip: a name that is no UTF-8 below a folder, it would wait for ever" "$R" "2 7-Zip: m/x"$'\377'": p7zip packs only files and folders that can be read and have a name in UTF-8, and no links"
    elif [[ $HOW == native ]]; then is "a name that is no UTF-8 below a folder, for 7-Zip for Windows" "$R" "2 7-Zip: m/x"$'\377'": it is neither a file nor a folder nor a link, or it has a name that Windows cannot have"
    else is "a name that is no UTF-8 below a folder: verify says so" "${R%%m/*}" "0 0 1 "; fi
else skip "a name that is no UTF-8 below a folder" "no such name here"; fi
rm -f s/m/x*
if ln s/a s/m/hard 2>/dev/null; then O=$TMP/out/h.zip; new zip m a; is "a hard link: two files" "$R" "0 0 0 3"; rm -f s/m/hard; else skip "a hard link" "none here"; fi

kt_test_section "032: statuses that lie"
over v; KCL_7Z=$TMP/v/7z
# lie WHAT TEXT WANT: both jobs with that in the place of 7-Zip; the last argument but one is the archive
AT='for x; do p=$q q=$x; done; o=$p'
lie() {
    printf '%s\n' "$AT" "$2" > v/act
    O=$TMP/out/v.zip; new zip a d; r=$R; cut two.zip a
    kt_test_start "$1"; if [[ $r != "0 0 0 "* && $R != "0 0 0 "* ]]; then kt_test_pass "$r | $R"; else kt_test_fail "$r | $R"; fi
}
lie "0, and nothing was done" "exit 0"
lie "0, and half an archive" 'cd /; "$real" "$@"; head -c 60 "$o" > "$d/h"; cat "$d/h" > "$o"; exit 0'
lie "0, and all of it is gone" 'rm -f "$o"; exit 0'
lie "0, and an empty one" 'printf "PK\005\006\000\000\000\000\000\000\000\000\000\000\000\000\000\000\000\000\000\000" > "$o"; exit 0'
lie "1, and all is there" '"$real" "$@"; exit 1'
lie "255" 'exit 255'
printf '%s\n' "$AT" 'rm -f "$d/../s/m/away"' > v/act; echo x > s/m/away; O=$TMP/out/v.zip; new zip m a
kt_test_start "a source goes away behind the look"; if [[ $R != "0 0 0 "* ]]; then kt_test_pass "$R"; else kt_test_fail "$R"; fi
: > v/act; new zip a; is "(the script does it right when nothing is said)" "$R" "0 0 0 1"
fi
kt_test_log "032_SevenWhole.sh completed"
