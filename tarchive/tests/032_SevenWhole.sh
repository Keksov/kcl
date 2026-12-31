#!/usr/bin/env bash
# SevenWhole - createJob and deleteJob with the 7-Zip that is here: what is packed against its manifest, what is left of it, a 7z,
# encrypted ones; links, rights, what goes away; statuses that lie. What stays of a zip: 039_SevenStays.
source "$(dirname "${BASH_SOURCE[0]}")/tar_testlib.sh"
t_init SevenWhole "$0" "$@"
source "$(dirname "${BASH_SOURCE[0]}")/../../ttreecmp/ttreecmp.sh"
cd "$TMP" || exit 1
mkdir -p l out
L=$TMP/l O=$TMP/out/new.zip

if tool 7z "all of it"; then
kt_test_log "7-Zip: $HOW ${__TAR_7Z[path]}"

# cut FILE NAME...: these taken away; R = the status, what testJob and verify say.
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
    R=$st
}
T=1782907201
zinit; ze a d=1; ze d/b d=2; zend c=remark > two.zip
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
    room; unpack "$O" d 'ü 1'; if apart ü; then is "... and out again: p7zip on macOS writes other names" "$(grep -o 'missing' <<< "$R" | wc -l | tr -d ' ')" 2; else is "... and out again" "$R" "0 whole whole"; fi; cmp -s s/d/big "$IN/d/big"; is "... what is in it" "$?" 0
    cp "$O" "t.$k"; O=$TMP/out/less.$k
    cut "t.$k" d/e a "$long"; is "$k: some go" "$R" "0 0 0 8"
    room; unpack "$O" d; if apart ü; then is "... the others: other names again" "$(grep -c missing <<< "$R")" 1; else is "... the others are right" "$R" "0 whole"; fi; cmp -s s/d/big "$IN/d/big"; is "... what is in them" "$?" 0
    call list "t.$k" A; cut "t.$k" "${A_name[@]}"; is "$k: all go" "$R" "0 0 0 0"
    O="$TMP/out/no dot"; new $k a; is "$k: a name without a dot" "$R $(ls out | tr '\n' ' ')" "0 0 0 1 $(ls out | tr '\n' ' ')"; [[ -f $O && ! -e $O.$k ]]; is "... that very one" "$?" 0; rm -f "$O"
done
if (( ! WIN )); then O="$TMP/out/*?[a] -x.zip"; new zip a; is "a name like a pattern" "$R" "0 0 0 1"; cp "$O" "in*.zip"; cut "in*.zip" a; is "... of the old one, too" "$R" "0 0 0 0"; rm -f "$O"; fi
O=$TMP/out/e.7z; new 7z $'\360\237\230\200'
echo e > $'s/\360\237\230\200' 2>/dev/null
new 7z $'\360\237\230\200'
if (( ${__TAR_7Z[flat]} )); then is "an emoji: not with this one" "${R%% $'\360'*}" "createJob: 1"; else is "an emoji" "$R" "0 0 0 1"; fi
if [[ $HOW == p7zip ]]; then skip "a 7z with odd names" "p7zip cannot list it"; else b64 odd.7z > names.7z; cut names.7z a_b; is "a 7z with odd names" "$R" "0 0 0 ${#B_name[@]}"; fi
b64 e.7z > enc.7z; call list enc.7z A; e=(); for i in "${!A_name[@]}"; do if [[ ${A_flag[i]} == *e* ]]; then e+=("${A_name[i]}"); fi; done
cut enc.7z nothing; is "nothing to delete" "$R" "deleteJob: 1 nothing to delete "
for i in "${!A_name[@]}"; do if [[ ${A_flag[i]} != *e* && ${A_kind[i]} == f ]]; then cut enc.7z "${A_name[i]}"; is "an encrypted 7z" "${R%%it is*}" "deleteJob: 1 ${e[0]}: "; break; fi; done
cut enc.7z "${e[@]}"; kt_test_start "... all that is encrypted goes: right, or a failure"; case $R in "0 0 0 "*|[1-9]*) kt_test_pass "$R" ;; *) kt_test_fail "$R" ;; esac

kt_test_section "032: links, and what cannot be read"
O=$TMP/out/l.zip
if links "links"; then
    lns "$TMP/s/a" s/m/k; if (( GONE )); then lns nothing s/m/no; fi; lns "$TMP/s/d" s/m/dl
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
    else
        # (in a 7z it has other characters, which 7-Zip on Unix shows as the bytes again)
        is "a name that is no UTF-8 below a folder: a zip" "$R" "0 0 0 2"
        O=$TMP/out/latin.7z; new 7z m; is "... a 7z" "$R" "0 0 0 2"
    fi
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
printf '%s\n' "$AT" 'rm -f "$d/../s/m/away"' > v/act; echo x > s/m/away; O=$TMP/out/v.zip; LIM=20 new zip m a
kt_test_start "a source goes away behind the look: it ends by itself, and fails"; if [[ $R != "0 0 0 "* && ${R%% *} != 137 ]]; then kt_test_pass "$R"; else kt_test_fail "$R"; fi
: > v/act; new zip a; is "(the script does it right when nothing is said)" "$R" "0 0 0 1"
fi
kt_test_log "032_SevenWhole.sh completed"
