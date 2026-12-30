#!/usr/bin/env bash
# KindOf - the kind of a file by its first bytes and its name; the reasons.
source "$(dirname "${BASH_SOURCE[0]}")/tar_testlib.sh"
t_init KindOf "$0" "$@"
cd "$TMP" || exit 1

kind() { call kindOf "$1"; R+=" $REPLY"; }
# file NAME FORMAT: printf's FORMAT, and some bytes that say nothing
file() { printf "$2"; zeros 300; } > "$1"

ZIP='PK\003\004' Z7='7z\274\257\047\034' RAR='Rar!\032\007\001' GZ='\037\213\010' XZ='\3757zXZ\000' ZST='\050\265\057\375'
BZ='BZh91AY&SY'

while read -r name want; do
    case $want in
        zip*) file "$name" "$ZIP" ;; 7z*) file "$name" "$Z7" ;; rar*) file "$name" "$RAR" ;;
        tar.gz*) file "$name" "$GZ" ;; tar.bz2*) file "$name" "$BZ" ;; tar.xz*) file "$name" "$XZ" ;; tar.zst*) file "$name" "$ZST" ;;
        *) th x 0 > "$name" ;;
    esac
    kind "$name"
    is "$name: $want" "$R" "0 $want"
done <<'LIST'
a.zip zip name
A.ZIP zip name
a.docx zip content
a.jar zip content
noname zip content
a.7z 7z name
a.rar rar name
a.exe rar content
a.tar tar name
a.bin tar content
b.tar.gz tar.gz name
b.TGZ tar.gz name
b.tar.bz2 tar.bz2 name
b.tbz2 tar.bz2 name
b.tbz tar.bz2 name
b.tar.xz tar.xz name
b.txz tar.xz name
b.tar.zst tar.zst name
b.tzst tar.zst name
c.zip 7z content
c.7z zip content
c.tgz tar.xz content
c.tar tar.gz content
c.tar.gz tar content
LIST

kt_test_section "002: other beginnings"
file e.zip 'PK\005\006'; kind e.zip; is "an empty zip" "$R" "0 zip name"
file s.zip 'PK\007\010'; kind s.zip; is "the first volume of a zip" "$R" "0 zip name"
file e.tbz 'BZh9\027rE8P\220'; kind e.tbz; is "bzip2 of nothing" "$R" "0 tar.bz2 name"
file o.tar 'old'; kind o.tar; is "a .tar without a mark is a tar of old" "$R" "0 tar name"
: > n.tar; kind n.tar; is "... an empty one too" "$R" "0 tar name"
printf 'PK\003\004' > short; kind short; is "a file of four bytes" "$R" "0 zip content"

kt_test_section "002: no archive"
NO='1  not an archive that is known here' ONE='1  one compressed file, no archive'
for f in "a.gz $GZ" "a.xz $XZ" "a.zst $ZST" "a.bz2 $BZ" "g.zip $GZ"; do
    file "${f%% *}" "${f#* }"; kind "${f%% *}"; is "${f%% *}: one compressed file" "$R" "$ONE"
done
file t.txt 'some text'; kind t.txt; is "a text" "$R" "$NO"
file t.zip 'some text'; kind t.zip; is "a .zip that is none" "$R" "$NO"
file t.b 'BZh9 is how bzip2 begins'; kind t.b; is "a text that begins as bzip2 does" "$R" "$NO"
: > empty; kind empty; is "an empty file" "$R" "$NO"
{ zeros 256; printf ustar; zeros 200; } > off; kind off; is "ustar one byte too early" "$R" "$NO"
{ zeros 257; printf ustar; } > on; kind on; is "ustar in its place, the last bytes of the file" "$R" "0 tar content"
kind nope; is "no file" "$R" "1  no regular file"
kind .; is "a folder" "$R" "1  no regular file"
file locked.zip "$ZIP"; chmod 000 locked.zip
if cat locked.zip >/dev/null 2>&1; then skip "a file that cannot be read" "it can (root, or no such rights here)"
else kind locked.zip; is "a file that cannot be read" "$R" "1  not readable"; fi
chmod 600 locked.zip

kt_test_section "002: names"
for f in -x.zip $'\320\237\321\200.zip' ' a b.zip' 'a[1]*.zip'; do
    if (( WIN )) && [[ $f == *'*'* ]]; then f='a[1].zip'; fi
    file "$f" "$ZIP"; kind "$f"; is "the name [$f]" "$R" "0 zip name"
done
if (( WIN )); then mkdir d; file d/w.zip "$ZIP"; kind 'd\w.zip'; is 'a \ between folders' "$R" "0 zip name"; fi
if [[ $(LC_ALL=tr_TR.UTF-8; x=I; printf '%s' "${x,,}") == i ]] 2>/dev/null; then skip "A.ZIP in a Turkish locale" "none here"
else R=$(LC_ALL=tr_TR.UTF-8; tarchive.kindOf A.ZIP; printf ' %s' "$REPLY"); is "A.ZIP in a Turkish locale" "$R" "zip name"; fi
kt_test_log "002_KindOf.sh completed"
