#!/usr/bin/env bash
# Folder - what a folder of a listing holds: the entries, their order, the names
# without the folder, what is no folder; against a plain search through all entries.
source "$(dirname "${BASH_SOURCE[0]}")/tar_testlib.sh"
t_init Folder "$0" "$@"
gnutar "the folders of a tar" || { kt_test_log "006_Folder.sh completed"; exit 0; }
cd "$TMP" || exit 1

{
    th ./ 5; th ./b/ 5; th ./b/z 0 '' 12; th ./b/a 2 z; th ./a.txt 0; th ./b.txt 0; th ./b/c/d/e 0; th 'b b/x' 0; th b-/x 0; th b0/x 0
    th $'b\001/x' 0; th $'b\001\001/x' 0; th B/q 0; th $'b/n\nl/t\tx' 0; th ln 2 b; th 'a[1]/*' 0; th a1/x 0; th "$(printf '\320\237')/y" 0; th /abs/f 0; th ../up 0; th e/ 5; tend
} > t.tar
call list t.tar A; is "the listing" "${R%% *}" 0

fo() {   # WHAT DIR WANT
    unset -v ${!O_*}
    call folder A "$2" O
    if [[ $R != "0 ${#O_name[@]}" ]]; then is "$1" "$R" "rc 0"; return; fi
    rows O name kind flag; is "$1" "$R" "$3"
}
fo "the top" '' $'..|d|uv\n/|d|uv\nB|d|v\na.txt|f|\na1|d|v\na[1]|d|v\nb|d|\nb\001|d|v\nb\001\001|d|v\nb b|d|v\nb-|d|v\nb.txt|f|\nb0|d|v\ne|d|\nln|l|\n\320\237|d|v'
fo "a folder" b $'a|l|\nc|d|v\nn<L>l|d|v\nz|f|'
rows O raw size mtime mode ld link; is "... all its arrays" "$R" $'./b/a||1000000000|644||z\n|||||\n|||||\n./b/z|2|1000000000|644||'
fo "a folder without an entry" b/c $'d|d|v'
fo "names of odd bytes" $'b/n\nl' $'t<T>x|f|'
fo "a name like a pattern" 'a[1]' '*|f|'
fo "an empty folder" e ''
fo "the root" / 'abs|d|uv'
fo "below it" /abs 'f|f|u'
fo "above the top" .. 'up|f|u'
for d in b.txt ln nope b/ ./b B/ 'a*' 'b/c/' ' '; do call folder A "$d" O; is "no folder: [$d]" "$R" "1 no folder of this archive"; done
is "... and OUT is as it was" "${O_name[*]}" up

# each folder: the same as a walk through all the names
n=0 bad=''
for (( i = -1; i < ${#A_name[@]}; i++ )); do
    d='' p=''
    if (( i >= 0 )); then
        [[ ${A_kind[i]} == d ]] || continue
        d=${A_name[i]} p=${A_name[i]%/}/
    fi
    want=''
    for m in "${A_name[@]}"; do
        if [[ -n $m && $m == "$p"?* && ( ${m#"$p"} != */* || $m == / ) && ! ( $d == / && $m == / ) ]]; then want+="${m#"$p"}"$'\n'; fi
    done
    call folder A "$d" O
    printf -v got '%s\n' "${O_name[@]}"
    if (( ! ${#O_name[@]} )); then got=''; fi
    n=$(( n + ${#O_name[@]} ))
    [ "$got" = "$want" ] || bad+=" [$d]:[$got][$want]"
done
is "every entry is in one folder, and a walk finds the same" "$n$bad" "${#A_name[@]}"

kt_test_section "006: names of arrays"
for w in "A b A" "A b __tar_x" "__tar_x b O" "A b 1" "1 b O" "nolist b O"; do
    # shellcheck disable=SC2086 # words
    call folder $w; is "refused: $w" "$R" "2 "
done
call folder A b; is "two words" "$R" "2 "
SC_name=text; call folder SC b O; is "refused: PREFIX_name is no array" "$R" "2 "
tend > t.tar; call list t.tar E; call folder E '' O; is "the top of an empty archive" "$R ${#O_name[@]}" "0 0 0"
call folder E x O; is "... has no folder" "$R" "1 no folder of this archive"
kt_test_log "006_Folder.sh completed"
