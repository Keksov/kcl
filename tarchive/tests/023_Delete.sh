#!/usr/bin/env bash
# Delete - tars made byte by byte, some of their entries deleted by the command of
# deleteJob: what stays has the same bytes, headers too; the kinds of headers;
# names; hard links. (The statuses, the refusals and the words: 024.)
source "$(dirname "${BASH_SOURCE[0]}")/tar_testlib.sh"
t_init Delete "$0" "$@"
# (all of the file, not indented)
if gnutar "deleting from a tar"; then
cd "$TMP" || exit 1
mkdir l out

# parts: the file p.ID is all that belongs to one entry
N150=$(printf '%0150d' 7) N300=$(printf '%0300d' 8)
for i in 0 1 511 512 513 10240; do { hd "s$i" 0 "$i" ''; if (( i )); then dat "$i"; fi; } > "p.$i"; done
{ lk L "l/$N150"; hd "l/${N150:0:98}" 0 700 '' 257 'ustar  '; dat 700; } > p.L
{ lk K "$N300"; hd k 2 0 "${N300:0:100}" 257 'ustar  '; } > p.K
{ lk K "$N300"; lk L "kl/$N150"; hd "kl/${N150:0:97}" 2 0 "${N300:0:100}" 257 'ustar  '; } > p.KL
{ px mtime=1000000000.25 atime=5; hd x 0 700 ''; dat 700; } > p.x
{ px "path=xp/$N150"; hd short 0 513 ''; dat 513; } > p.xp
{ px size=700; hd xs 0 0 ''; dat 700; } > p.xs
{ px "comment=$N300$N300$N300"; hd xc 0 5 ''; dat 5; } > p.xc
{ px mtime=1000000000.25 | tail -c +513 > rec; hd PaxHeaders/x X 23 ''; cat rec; hd sun 0 700 ''; dat 700; } > p.X
{ px size=700 | tail -c +513 > rec; hd PaxHeaders/x X 12 ''; cat rec; hd suns 0 0 ''; dat 700; } > p.Xs
for i in 3 5 60; do sp "sp$i" "$i" > "p.S$i"; done
{ px GNU.sparse.size=8704 GNU.sparse.numblocks=2 GNU.sparse.name=p0 GNU.sparse.map=0,512,8192,512; hd GNUSparseFile.0/x 0 1024 ''; dat 1024; } > p.P0
{ px GNU.sparse.major=1 GNU.sparse.minor=0 GNU.sparse.name=p1 GNU.sparse.realsize=8704; hd GNUSparseFile.0/y 0 1536 ''; txt $'2\n0\n512\n8192\n512\n'; dat 1024; } > p.P1
TYPE=g px comment=0123456789abcdef0123456789abcdef01234567 > p.g
TYPE=g px mtime=5 > p.gt
hd d/ 5 0 '' > p.d; { hd d/in 0 3 ''; dat 3; } > p.din; hd d/s/ 5 0 '' > p.ds; { hd d/s/x 0 3 ''; dat 3; } > p.dsx; { hd dd 0 3 ''; dat 3; } > p.dd
{ hd v/x 0 3 ''; dat 3; } > p.vx; { hd v/y 0 3 ''; dat 3; } > p.vy
hd size/ 5 700 '' > p.dirsize; hd pipe 6 0 '' > p.pipe; hd label V 0 '' 257 'ustar  ' > p.V; hd s0 V 0 '' 257 'ustar  ' > p.Vs; hd s0--Volume 0 0 '' > p.Vf
hd h0 1 0 s513 > p.h; hd h1 1 0 ./s513 > p.h1; hd h0 1 700 s513 > p.hs
{ hd '' 0 600 ''; dat 600; } > p.none; hd ./ 5 0 '' > p.dot
{ hd ./dup 0 4 ''; dat 4 a; } > p.dup1; { hd dup 0 700 ''; dat 700 b; } > p.dup2
{ hd v7 0 700 '' 257 ''; dat 700; } > p.v7
{ hd b256 0 $'\200' ''; } > p.b0
{ hd ../up 0 3 ''; dat 3; } > p.up; { hd /abs/f 0 3 ''; dat 3; } > p.abs
{ hd z 0 2048 ''; zeros 2048; } > p.zero

# cut WHAT IDS NAMES STAY: the tar of these parts, without the entries NAMES: it must be that of the parts STAY,
# whole and as verify wants it
cut() {
    local i f=$TMP/out/o.tar
    local -a a=() b=()
    for i in $2; do a+=("p.$i"); done
    for i in $4; do b+=("p.$i"); done
    { cat "${a[@]}"; tend; } > t.tar
    { if (( ${#b[@]} )); then cat "${b[@]}"; fi; tend; } > want
    # (filled up to 20 blocks, as tar does it)
    i=$(wc -c < want); i=$(( (10240 - i % 10240) % 10240 ))
    if (( i )); then head -c "$i" /dev/zero >> want; fi
    rm -f "$f"
    unset -v ${!A_*}
    call list t.tar A
    # shellcheck disable=SC2086 # words
    if [[ $3 == all ]]; then S=("${!A_name[@]}"); else sel $3; fi
    goes deleteJob t.tar A S "$TMP/l" "$f"
    if [[ $R != 0 ]]; then is "$1" "$R $(<told.err)" 0; return; fi
    i=$R; whole "$f" A S '' ''
    if ! cmp -s want "$f"; then R+=" other bytes: $(cmp want "$f" 2>&1)"; fi
    is "$1" "$i $R" "0 0 0 ${#B_name[@]}"
}

kt_test_section "023: where it stands, and how long it is"
cut "at the front" "0 1 511 512 513 10240" s0 "1 511 512 513 10240"
cut "at the end" "0 1 511 512 513 10240" s10240 "0 1 511 512 513"
cut "several" "0 1 511 512 513 10240" "s1 s511 s513" "0 512 10240"
cut "all of them: an archive with nothing in it" "0 513 d din" all ""
cp out/o.tar out/o; call list out/o B; is "... which only its name tells" "${R% SAID*}" "1 not an archive that is known here"
cut "a file of zeros stays" "0 zero 1" s0 "zero 1"
{ cat p.0 p.513 p.1; tend; echo more; dat 700; } > t.tar; call list t.tar A; sel s0; rm -f out/o; goes deleteJob t.tar A S "$TMP/l" "$TMP/out/o"; whole out/o A S '' ''
is "what is behind the end is not taken over" "$R $(cat p.513 p.1 | cmp - out/o 2>&1 | grep -c EOF) $(tail -c 7000 out/o | tr -d '\0' | wc -c | tr -d ' ')" "0 0 2 1 0"

kt_test_section "023: the kinds of headers"
cut "long names and targets stay" "0 L K KL 1" s0 "L K KL 1"
cut "... go, with their headers" "0 L K KL 1" "l/$N150 kl/$N150 k" "0 1"
cut "headers of pax stay" "0 x xp xs xc X Xs 1" s0 "x xp xs xc X Xs 1"
cut "... go" "0 x xp xs xc X Xs 1" "x xp/$N150 xs xc sun suns" "0 1"
cut "sparse files stay" "S3 S5 0 S60 P0 P1 1" s0 "S3 S5 S60 P0 P1 1"
cut "... go" "0 S3 S5 1 S60 P0 511 P1 1" "sp3 sp5 sp60 p0 p1" "0 1 511 1"
cut "a global header stays, also when what is behind it goes" "g 0 d din gt 1" "s0 d" "g gt 1"
cut "a label of the volume stays, an old header, a size in 256s" "V 0 v7 b0 1" s0 "V v7 b0 1"
cut "... also one that tar lists as it does an entry" "Vs Vf 1" s0--Volume "Vs 1"
cut "a folder that has a size, and no data" "0 dirsize 513" size "0 513"
cut "... stays" "0 dirsize 513" s0 "dirsize 513"
cut "pipes" "pipe 0 1" "pipe" "0 1"

kt_test_section "023: names"
cut "a folder: what is in it, nothing else" "0 d din ds dsx dd 1" d "0 dd 1"
cut "one in it" "0 d din ds dsx dd 1" d/s "0 d din dd 1"
cut "one without an entry of its own" "vx 0 vy" v 0
cut "... half of it" "vx 0 vy" v/x "0 vy"
cut "an entry of several spellings: all go" "dup1 0 dup2 1 dup1" dup "0 1"
cut "... stay" "dup1 0 dup2 1 dup1" s0 "dup1 dup2 1 dup1"
cut "unsafe ones" "up 0 abs 1" "../up /abs/f" "0 1"
cut "what the listing leaves out stays" "none 0 dot 1" s0 "none dot 1"
T=(' lead' 'a  b' $'t\tb' $'l\nf' $'c\r' $'\a1' $'\b\a2' 'b\s' '\t' '\101' $'bad\377' $'\303\251' '*' '[a]' '%s' 'a -> b' 'x link to y' '** Block of NULs **' 'E 0' '-x' '@x')
{ for n in "${T[@]}"; do hd "$n" 0 3 ''; dat 3; done; tend; } > t.tar
call list t.tar A; bad=''; S=()
for i in "${!A_name[@]}"; do if (( i % 2 )); then S+=("$i"); fi; done
rm -f out/o; goes deleteJob t.tar A S "$TMP/l" "$TMP/out/o"; r=$R; whole out/o A S '' ''
is "names of signs: each second one goes" "$r $R" "0 0 0 $(( ${#A_name[@]} - ${#S[@]} ))"
S=("${!A_name[@]}"); rm -f out/o; goes deleteJob t.tar A S "$TMP/l" "$TMP/out/o"; is "... and all" "$R $ASKED $(tr -d '\0' < out/o | wc -c | tr -d ' ')" "0 ${#T[@]} 0"

kt_test_section "023: hard links"
cut "a link goes, the file stays" "513 h h1" h0 "513 h1"
cut "both go" "0 513 h h1" "h0 h1 s513" "0"
cut "one that has a size, and no data" "513 hs 0" s0 "513 hs"
W=(old) E="h0 is a hard link to s513, which has its data"
for i in "513 h 0" "513 h 513 0" "h 513 0"; do
    { for n in $i; do cat "p.$n"; done; tend; } > t.tar
    unset -v ${!A_*}; call list t.tar A; sel s513; call deleteJob t.tar A S "$TMP/l" "$TMP/out/new" W
    is "the file alone, the link stays [$i]" "$R ${W[*]}" "1 $E old"
done
{ cat p.513 p.h; hd h0 0 3 ''; dat 3; tend; } > t.tar
unset -v ${!A_*}; call list t.tar A; sel s513; rm -f out/o; goes deleteJob t.tar A S "$TMP/l" "$TMP/out/o"
is "a link that the listing does not show, for a file of its name comes later: the command finds it" "$R $(<told.err)" "2 tar: $E"
{ cat p.d p.din; hd e/ 5 0 ''; hd e/h 1 0 d/in; tend; } > t.tar
unset -v ${!A_*}; call list t.tar A; sel d; call deleteJob t.tar A S "$TMP/l" "$TMP/out/new" W; is "a folder with its file" "$R" "1 e/h is a hard link to d/in, which has its data"
sel d e; rm -f out/o; goes deleteJob t.tar A S "$TMP/l" "$TMP/out/o"; is "... with the link's folder too" "$R" 0
fi
kt_test_log "023_Delete.sh completed"
