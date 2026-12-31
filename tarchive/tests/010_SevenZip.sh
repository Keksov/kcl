#!/usr/bin/env bash
# SevenZip - what `list` says through the 7-Zip that is here, of a zip, a 7z and a rar; the
# same zip through its own directory gives the same arrays.
source "$(dirname "${BASH_SOURCE[0]}")/tar_testlib.sh"
t_init SevenZip "$0" "$@"
# (all of the file, not indented)
if seven "the listing of 7-Zip"; then
cd "$TMP" || exit 1
P=$'\320\237.txt'
HOW=${__TAR_7Z[how]} OLD=${__TAR_7Z[old]}
# (kept: a call with another KCL_7Z forgets it)
kt_test_log "7-Zip: ${__TAR_7Z[path]} ${HOW:-7-Zip}"
U8=$'\320\237\321\200.txt'
export TZ=EST5EDT,M3.2.0,M11.1.0

# a zip through both. Not the same: _raw, which each has as its own tool wants it, the flag n, and
# the mode of what is made on macOS
for i in odd.7z e.7z eh.7z 5.rar 4.rar e.zip; do o=./$i; b64 "$i" > "$o"; done
zinit
xut 1000000000; ut=$R; xnt 1100000000; nt=$R; xux 1200000000; ux=$R
ze f d='some data' os=3 mode=100640; ze d/ os=3 mode=40755; ze d/x os=3 mode=100755 d=x x="$ut"; ze l os=3 mode=120777 d=../f x="$nt"; ze p os=3 mode=10644 x="$ux"
ze s os=3 mode=106755 x="$ux$ut"; ze none os=3 y=33 t=0; ze D a=16 y=0; ze dos a=32 x="$ut$nt"; ze E/ y=$(( 20 << 9 | 7 << 5 | 1 )); ze 'F\g' y=65535
ze "$U8" os=3; ze "$U8/x" fl=2048; ze ' lead' os=3; ze -dash os=3; ze @at os=3; ze 'a[1].txt' os=3; ze a1.txt os=3; ze $'t\tb' os=3; ze 'a -> b' os=3
ze 'q"q' os=3; ze '*?' os=3; ze 'Size = 5' os=3; ze 'Path = x' os=3; ze 'Folder = +' os=3; ze ../up; ze /abs; ze l/evil os=3; ze twice d=1; ze twice d=22; ze ./dot//x
ze CASE os=3; ze case os=3; ze enc fl=1 d=aaaaaaaaaaaaa os=3; ze rem os=3 c='Size = 7'; ze END os=3; ze 'E 0' os=3
zend c=remark > t.zip
{ printf '#!/bin/sh\n'; zend; } > t.sh
for f in t.zip t.sh e.zip; do
    unset -v ${!A_*} ${!B_*}
    call list "$f" A; a=$R; KCL_7Z=/nowhere/7z call list "$f" B
    is "$f: as many entries in both" "$a ${#A_name[@]}" "$R ${#B_name[@]}"
    A_flag=("${A_flag[@]//n/}") B_flag=("${B_flag[@]//n/}")
    for v in name kind size mtime mode ld link flag; do
        rows A name $v; a=$R; rows B name $v
        if [[ $v == mtime && -n $OLD ]]; then
            # (it does not say which times are exact, so those are wrong by an hour, or that of UX is not seen)
            a=$(grep -Ev '^(d/x|l|p|s|dos)\|' <<< "$a"); R=$(grep -Ev '^(d/x|l|p|s|dos)\|' <<< "$R")
        fi
        is "$f: the same $v" "$a" "$R"
    done
done
zinit; zend > 0.zip; call list 0.zip A; is "an empty zip" "$R" "0 0"
zinit; ze a; { zend; zeros 50; } > t.zip; listing "a zip with something behind" t.zip 'a|0' size
{ zend | head -c 50; } > t.zip; call list t.zip A
kt_test_start "a zip that is cut off"; if [[ $R == "1 the tool failed, status 2" ]]; then kt_test_pass ok; else kt_test_fail "$R"; fi

kt_test_section "010: names that 7-Zip cannot be asked for"
zinit
ze n_l os=3; ze $'n\nl' os=3; ze plain os=3; ze $'x\ny/z' os=3; ze $'bad\377' os=3; ze $'c\nPath = forged\nSize = 5\n\nE 0' os=3; ze d/b os=3; ze 'last_' os=3
zend > t.zip
unset -v ${!A_*}; call list t.zip A
if [[ $HOW == p7zip ]]; then is "a line feed and forged lines through p7zip" "$R" "1 the tool listed something that is not understood"
else
    got=''
    for i in "${!A_name[@]}"; do got+="${A_kind[i]}${A_flag[i]} "; done
    # bad, c_..., d, last_, n_l (two of one name), plain, x_y, d/b, x_y/z
    is "with a line feed or no UTF-8: n, and the folder of one" "$got" "fn fn dv f fnt f dnv f fn "
fi
zinit; ze $'n\nl' os=3; ze $'x\ny/z' os=3; ze a_b os=3; zend > t.zip
unset -v ${!A_*}; call list t.zip A; rows A flag; is "... without such lines, through every 7-Zip" "$R" $'\nn\nnv\nn'

call list odd.7z A
if [[ $HOW == p7zip ]]; then is "a 7z of odd names and forged lines through p7zip" "$R" "1 the tool listed something that is not understood"
else
    is "a 7z of odd names" "$R" "0 25"
    got='' bad=''
    for i in "${!A_name[@]}"; do
        n=${A_name[i]} n=${n//$'\t'/<T>} n=${n//$'\r'/<C>}
        case $n in
            '..'|/|C:) continue ;;      # folders of unsafe names
            'b\s'|b/s) continue ;;      # (its own test)
            ln|w) [[ ${A_kind[i]} == l ]] || bad+=" kind[$n]" ;;
            d) [[ ${A_kind[i]} == d && ${A_mode[i]} == 755 ]] || bad+=" d" ;;
            't<T>b') [[ ${A_mode[i]} == 4755 ]] || bad+=" $n" ;;
        esac
        [[ ${A_mtime[i]} == 1782907200 ]] || bad+=" time[$n]"
        case ${A_flag[i]} in *n*) got+="$n," ;; esac
    done
    kt_test_start "... which of them are n"
    w='c<C>r,n_l,p_Path = forged_Size = 5__E 0,'
    # (it writes the others under another name; and may show a CR as `_`)
    if [[ $HOW == native ]]; then w=$'\001c, lead ,aux.txt,c<C>r,end.,n_l,p_Path = forged_Size = 5__E 0,q"*?,t<T>b,'; if [[ $got != *'<C>'* ]]; then w=${w/'c<C>r,'}; fi; fi
    if [[ $got == "$w"*'s,'?(C:/x,) ]]; then kt_test_pass "$got"; else kt_test_fail "$got"; fi
    is "... the time, the modes, the links" "$bad" ""
fi
if [[ $HOW == native ]]; then
    for i in "${!A_name[@]}"; do if [[ ${A_name[i]} == 'b\s' ]]; then R="${A_flag[i]} ${A_raw[i]}"; fi; done
    is "a backslash in a name, on Windows" "$R" $'u b\357\201\234s'
fi

kt_test_section "010: 7z and rar"
unset -v ${!A_*}; call list e.7z A; rows A name kind flag; is "encrypted files" "$R" $'sub|d|\nsub/deep|d|\nsub/deep/f|f|e'
call list eh.7z A; is "encrypted names" "$R" "1 the names in it are encrypted"
head -c 150 odd.7z > cut.7z; call list cut.7z A
kt_test_start "a 7z that is cut off"; if [[ $R == "1 the tool failed, status "* ]]; then kt_test_pass "$R"; else kt_test_fail "$R"; fi
if ! call can rar list || [[ $R != '0 '* ]]; then skip "the listing of a rar" "${R#* }"
else
    listing "a new rar: links, exact times" 5.rar "d|d||1782907200|755|||
hl|f|4|1782907200|640|d/$P||h
ln|l||1782907200|777|d/x|2|
win.txt|f|5|1782907200||||
d/$P|f|4|1782907200|640|||" kind size mtime mode link ld flag
    # (the old one has local times)
    listing "an old rar" 4.rar 'd|d||1782921600
u|f|0|1782921600
d/x.txt|f|3|1782921600' kind size mtime
fi

kt_test_section "010: the file's name"
zinit; ze ok; mkdir "$U8.d"
for n in "$U8.zip" "$U8.d/a b.zip" ./-slt.zip @x.zip 'a[1].zip' "it's \$(id) \`x\`.zip"; do
    zend > "$n"
    call list "${n#./}" A; is "$n" "$R ${A_name[*]}" "0 1 ok"
done
if (( WIN )); then skip "a pattern as a file's name" "Windows has no such names"
else
    zend > 'o*.zip'; zinit; ze other; zend > ox.zip
    call list 'o*.zip' A; is "a pattern as a file's name" "$R ${A_name[*]}" "0 1 ok"
fi
kt_test_start "under set -euCf, in a child"
out=$("$BASH" -c "set -euCf; source '$UNIT'; tarchive.list t.sh A; printf %s \"\$RESULT\"; tarchive.list 'a[1].zip' A; printf ' %s' \"\$RESULT\" \"\${A_name[@]}\"" 2>&1)
if [[ $out == [0-9]*" 1 ok" ]]; then kt_test_pass ok; else kt_test_fail "$out"; fi
fi
kt_test_log "010_SevenZip.sh completed"
