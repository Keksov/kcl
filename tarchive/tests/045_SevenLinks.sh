#!/usr/bin/env bash
# SevenLinks - links that go into a zip or 7z: 7-Zip for Windows keeps of one to a folder its name only, and `verify` says no to
# it; what is in the archive already stays; every other one comes out again as it was. No right is needed for a junction.
source "$(dirname "${BASH_SOURCE[0]}")/tar_testlib.sh"
t_init SevenLinks "$0" "$@"
source "$(dirname "${BASH_SOURCE[0]}")/../../ttreecmp/ttreecmp.sh"
cd "$TMP" || exit 1
mkdir -p l out q/d real gone
L=$TMP/l Q=$TMP/q KEEP='' GONE=()
echo in > real/x; echo f > q/f; echo g > q/d/g; mkdir -p q/t/o
LOST=': 7-Zip has not kept where this link leads'

kt_test_section "045: the listing"
# en NAME FOLDER SIZE ATTRIBUTES [TARGET]: an entry; FOLDER, SIZE `-`: no such line
en() {
    printf 'Path = %s\n' "$1"
    if [[ $2 != . ]]; then printf 'Folder = %s\n' "$2"; fi
    if [[ $3 != . ]]; then printf 'Size = %s\n' "$3"; fi
    printf 'Packed Size = 0\nModified = 2026-07-01 15:00:00\nAttributes = %s\nEncrypted = -\n' "$4"
    if (( $# > 4 )); then printf 'Symbolic Link = %s\n' "$5"; fi
    echo
}
printf '#!/bin/sh\necho; echo "7-Zip (z) 26.01 : Copyright"; echo " 0 C  zip  zip  P K"\n' > 7z; chmod +x 7z
zinit; ze a; zend > a.zip
KCL_7Z=$TMP/7z call listJob a.zip W
{
    printf ' R 0\nL\n'
    en zip-dl + 0 DL; en 7z-dl . 0 DL; en wsl - 19 AL; en unix - 7 'A_ lrwxrwxrwx'; en unix-none - 0 'A_ lrwxrwxrwx'
    en no-size - '' 'A_ lrwxrwxrwx'; en no-line - . 'A_ lrwxrwxrwx'; en rar5 - 0 'A lrwxrwxrwx' real; en rar5-dl + 0 DL real; en file - 0 A; en dir + 0 D
    printf '\nE 0\n'
} > slt
unset -v ${!B_*}
LC_ALL=C awk -v win=0 -v zone=0 -v how= -v bias=0 "${W[6]}" < slt > got; call listRead got B; rows B name kind flag
is "a link without data has the flag x; no word about its size is none about that" "$R" "$(printf '%s\n' '7z-dl|l|x' 'dir|d|' 'file|f|' 'no-line|l|' 'no-size|l|' 'rar5|l|' 'rar5-dl|l|' 'unix|l|' 'unix-none|l|x' 'wsl|l|' 'zip-dl|l|x')"

if tool 7z "all of it"; then
kt_test_log "7-Zip: $HOW ${__TAR_7Z[path]}"
# new KIND NAME...: packed out of q; R = the status, what testJob and verify say
new() {
    local k=$1 n st
    local -a p=()
    shift
    N=("$@"); for n; do p+=("$Q/$n"); done
    O=$TMP/out/c.$k; man M "${p[@]}"; rm -f "$O" "${L:?}"/tarchive.*
    goes createJob "$k" "$Q" N "$L" "$O"
    if [[ $R != 0 ]]; then R+=" $(<told.err)"; return; fi
    st=$R; whole "$O" '' '' M ''; R="$st $R"
}
for k in zip 7z; do new $k f t; cp "$O" "base.$k"; done

kt_test_section "045: junctions"
# junction NAME FOLDER: of Windows itself (no name is a way, so no shell changes one)
junction() { ( cd "${1%/*}" && MSYS2_ARG_CONV_EXCL='*' "$(cygpath -u "$SYSTEMROOT")/System32/cmd.exe" /c mklink /J "${1##*/}" "$(cygpath -w "$2")" ) < /dev/null > /dev/null 2>&1; [[ -L $1 ]]; }
if [[ $HOW != native ]]; then skip "junctions" "only with 7-Zip for Windows itself"
elif ! junction "$Q/j" "$TMP/real"; then skip "junctions" "none can be made here"
else
    mkdir -p q/deep/er q/none
    junction "$Q/deep/er/j" "$TMP/real"; junction "$Q/none/j" "$TMP/gone"; rmdir gone
    kt_test_start "(one leads to nothing)"; if [[ -L q/none/j && ! -e q/none/j ]]; then kt_test_pass ok; else kt_test_fail "$(ls -l q/none)"; fi
    for k in zip 7z; do
        new $k f j; is "create, $k: no" "$R" "0 0 1 j$LOST"
        # (it is an archive all the same, with such a link: the old one of what follows)
        cp "$O" "old.$k"
        bring base.$k t/o d deep; is "add, $k, into a folder, and two folders deep: no" "$R" "0 0 1 t/o/deep/er/j$LOST"
        # (the link of the old archive stays, and does not stand in the way)
        unset -v ${!A_*}; call list old.$k A; rows A name kind flag; is "an old one with such a link, $k" "$R" $'f|f|\nj|l|x'
        bringOk "... something is added" old.$k '' d; rows B name kind flag; is "... the link is there" "$R" $'d|d|\nf|f|\nj|l|x\nd/g|f|'
        if [[ $k == 7z ]]; then continue; fi
        new $k deep; is "create, two folders deep: no" "$R" "0 0 1 deep/er/j$LOST"
        new $k none; is "... it leads to nothing" "$R" "0 0 1 none/j$LOST"
        bring base.$k '' j; is "add, at the top: no" "$R" "0 0 1 j$LOST"
        renOk "an old one: something gets another name" old.$k f f2
        GONE=(j/); bring old.$k '' j; GONE=(); is "... the same comes again in its place: no" "$R" "0 0 1 j$LOST"
    done
    is "nobody has touched what they lead to" "$(<real/x)" in
    for i in q/j q/deep/er/j q/none/j; do rm -f "$i"; done
fi

kt_test_section "045: links that are kept"
# out WHAT: each of LN, links in q/m, goes into a zip and a 7z, and comes out again with its target
out() {
    local i was=''
    for i in "${LN[@]}"; do was+="$i=$(readlink "q/m/$i") "; done
    for k in zip 7z; do
        bringOk "$1, $k" base.$k t/o m
        room; unpack "$O" t/o/m; is "... they come out" "$R" "0 whole"
        R=''; for i in "${LN[@]}"; do R+="$i=$(readlink "$IN/t/o/m/$i") "; done
        is "... and lead where they did" "$R" "$was"
    done
}
# (none with `..`: 7-Zip does not unpack such a one into a folder, and says so)
mkdir -p q/m/sub; echo y > q/m/near
if [[ $HOW == 7zz ]] && (( ! WIN )); then
    ln -s sub q/m/dir; ln -s sub/none q/m/no; ln -s near q/m/file; LN=(dir no file)
    out "links of Unix"
elif [[ $HOW == native ]]; then
    # (Cygwin's own, which are those of WSL: no right is needed. MSYS2 makes copies)
    ( cd q/m && unset -v CYGWIN MSYS && ln -s sub dir && ln -s near file && ln -s none no ) 2> /dev/null
    if [[ -L q/m/dir && -L q/m/file ]]; then LN=(dir no file); out "links of Cygwin"
    else skip "links of Cygwin" "this runtime makes none"; fi
else skip "links that are kept" "$HOW packs none, or this is Windows"; fi
fi
kt_test_log "045_SevenLinks.sh completed"
