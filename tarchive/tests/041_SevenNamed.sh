#!/usr/bin/env bash
# SevenNamed - renamed, the times that it gives by version of 7-Zip and by zone, and what verify takes for right after a renaming
# and after adding: by listings written by hand. The words: 036_SevenName.
source "$(dirname "${BASH_SOURCE[0]}")/tar_testlib.sh"
t_init SevenNamed "$0" "$@"
cd "$TMP" || exit 1

fake7 u unix; fake7 p p7zip; fake7 w native; fake7 f unix 23.01; fake7 o unix 21.07; fake7 b unix 22.01; fake7 b2 unix 21.08
export KCL_7Z=$TMP/u/7z
mkdir -p l out
L=$TMP/l O=$TMP/out/new.zip
zinit; ze q d=one; zend > t.zip
kt_test_section "041: the listing"
clear; en q f; en d d; en d/v d v ''; en d/v/x f u; en z f
A_size=(1 '' '' 4 5) A_mtime=(1000000001 '' '' 1000000003 7) A_mode=(644 755 '' 600 '') A_link=('' '' '' '' ln) A_ld=(1 2 3 4 5)
A_flag=('' '' v u ''); A_name=(q d d/v d/v/x z) A_raw=(q d/ '' d/v/x z)
rows A name kind size mtime mode flag link raw ld; w=$R
KCL_7Z=$TMP/b/7z; call renamed A zip 1 k/e N; is "a folder" "$R" "0 3"
rows N name kind size mtime mode flag link raw ld; is "... all but the names stays" "$R" $'q|f|1|1000000001|644|||q|\nk/e|d|||755|||k/e/|\nk/e/v|d||||v|||\nk/e/v/x|f|4|1000000003|600|u||k/e/v/x|\nz|f|5|7|||ln|z|'
rows A name kind size mtime mode flag link raw ld; is "... the old one is as it was" "$R" "$w"
A_flag=(u u uv u ''); A_name[0]=../q A_raw[0]=../q; call renamed A 7z 0 q N; is "an unsafe name" "$R ${N_flag[*]}|${N_name[0]}|${N_raw[0]}" "0 1  u uv u |q|q"
for x in 5 -1 x '' 00 08; do call renamed A zip "$x" k N; r=$R; call renameJob t.zip A "$x" k "$L" "$O" W; is "malformed: I = [$x]" "$r|$R" "2 |2 "; done
call renamed A zip 0 k A; is "... OUT is PREFIX" "$R" "2 "; call renamed nope_ zip 0 k N; is "... no such arrays" "$R" "2 "
call renamed A zip 0 k; is "... four arguments" "$R" "2 "; call renamed A nope 0 k N; r=$R; call renameJob t.zip A 0 k "$L" "$O"; is "... six arguments" "$R" "2 "
is "... no such kind" "${r%% *}" 2
rm -f "$O"; call renamed A tar 0 k N; r=$R; if gnutar "a tar"; then th q 0 '' x > o.tar; tend >> o.tar; call renameJob o.tar A 0 k "$L" "$O" W; is "a tar" "$r|$R" "1 tar cannot rename an entry of an archive|1 tar cannot rename an entry of an archive"; fi
b64 5.rar > r.rar; call renameJob r.rar A 0 k "$L" "$O" W; is "a rar" "$R" "1 a rar can only be read"
KCL_7Z=/none; call renameJob t.zip A 0 k "$L" "$O" W; is "no 7-Zip" "$R" "1 KCL_7Z names no 7-Zip: /none"

kt_test_section "041: the times"
clear; en q f; en j f; en o f; J=1735732800 S=1751371201; A_mtime=($J $S 9)
export TZ=CET-1CEST,M3.5.0,M10.5.0/3
# off TIME: R = what the zone adds then
off() { printf -v R '%(%H)T' "$1"; R=$(( (10#$R * 3600 - $1 % 86400 + $1 % 3600 + 86400) % 86400 )); }
printf -v x '%(%s)T' -1; off "$x"; now=$R; off $J; oj=$R; off $S; os=$R; is "(the zone has a summer)" "$oj $os" "3600 7200"
# (now it is summer or winter: one of the two is off)
for i in "$J $oj" "$S $os"; do read -r x y <<< "$i"; z=$x; if (( y != now )); then z+=" $(( x + y - now ))"; fi; w+=("$z"); done
w=("${w[@]:1}")
# ti WHAT 7-ZIP KIND WANT...
ti() { local w=$1; KCL_7Z=$TMP/$2/7z; call renamed A "$3" 0 k N; r=${N_mtime[0]}; call renamed A "$3" 1 k N; printf -v x '%s|' "${@:4}"; is "$w" "$r|${N_mtime[1]}|${N_mtime[2]}|" "${x}9|"; }
ti "23.01, a zone with a summer" f zip "${w[@]}"; ti "... 26.01" u zip "${w[@]}"; ti "... a 7z" u 7z $J $S
ti "21.07: an odd second" o zip $J "$S $(( S + 1 ))"; ti "... p7zip" p zip $J "$S $(( S + 1 ))"; ti "... a 7z" p 7z $J $S
ti "21.08: nobody asked it" b2 zip $J $S; ti "... 22.01" b zip $J $S
if (( WIN )); then
    # (by the zone of Windows, not that of TZ)
    x=$(command env -u TZ date +%z); n=$(( ${x:0:1}(10#${x:1:2} * 3600 + 10#${x:3} * 60) )); z=(); for i in "$J $oj" "$S $os"; do read -r x y <<< "$i"; if (( y != n )); then x+=" $(( x + y - n ))"; fi; z+=("$x"); done
    ti "7-Zip for Windows" w zip "${z[@]}"
fi
TZ=UTC0; ti "a zone without a summer" u zip $J $S; unset -v TZ

# (no time: all make the first moment of 1980 of it, a time of DOS: by what the zone added then, not now. Singapore has
# changed that for good; not every system knows it)
clear; en q f; en j f; en o f; A_mtime=('' 5 '')
for z in CET-1CEST,M3.5.0,M10.5.0/3 Asia/Singapore; do
    export TZ=$z; case $z in CET*) n=3600 ;; *) printf -v x '%(%H%M)T' 315532800; if [[ $x != 0730 ]]; then skip "no time: $z" "it is not known here"; continue; fi; n=27000 ;; esac
    for i in u f o p; do KCL_7Z=$TMP/$i/7z; call renamed A zip 0 k N; is "no time: $i, $z" "$R|${N_mtime[0]}|${N_mtime[1]}|${N_mtime[2]}" "0 1| $(( 315532800 - n ))|5|"; done
done
unset -v TZ
KCL_7Z=$TMP/b/7z; call renamed A zip 0 k N; is "... 22.01: nobody asked it" "$R|${N_mtime[0]}" "0 1|"
if (( WIN )); then
    printf -v x '%(%Y %H %M)T' 315532800; read -r x y n <<< "$x"; n=$(( 10#$y * 3600 + 10#$n * 60 )); if (( x == 1979 )); then n=$(( n - 86400 )); fi
    KCL_7Z=$TMP/w/7z; call renamed A 7z 0 k N; is "no time: 7-Zip for Windows, a 7z" "${N_mtime[0]}" ''
    call renamed A zip 0 k N; is "... a zip" "$R|${N_mtime[0]}|${N_mtime[1]}|${N_mtime[2]}" "0 1| $(( 315532800 - n ))|5|"
    unset -v ${!B_*}; for f in name kind size mtime mode flag link raw ld; do declare -n a=N_$f b=B_$f; b=("${a[@]}"); unset -n a b; done
    for x in '' $(( 315532800 - n )); do B_mtime[0]=$x; call verify N '' B '' ''; is "... verify takes [$x]" "$R" "0 3"; done
    for x in $(( 315532800 - n + 1 )) 0; do B_mtime[0]=$x; call verify N '' B '' ''; is "... not $x" "$R" "1 k: another time"; done
    B_mtime[0]='' B_mtime[2]=$(( 315532800 - n )); call verify N '' B '' ''; is "... nor of one that stays" "$R" "1 o: another time"
fi

kt_test_section "041: verify"
# ve WHAT WANT: verify, for the listing N as it should be, and B
ve() { call verify N '' B '' ''; is "$1" "$R" "$2"; }
clear; en o f; en q f; A_mtime=(1000000001 1000000003); KCL_7Z=$TMP/o/7z; call renamed A zip 1 r N
unset -v ${!B_*}; for f in name kind size mtime mode flag link raw ld; do declare -n a=A_$f b=B_$f; b=("${a[@]}"); unset -n a b; done
B_name[1]=r B_raw[1]=r
ve "the same time" "0 2"; B_mtime[1]=1000000004; ve "a second later" "0 2"
for x in 1000000002 1000000005 '' 1000000003.5 '1000000003 1000000004 ' 0000000; do B_mtime[1]=$x; ve "[$x]" "1 r: another time"; done
B_mtime=(1000000002 1000000003); ve "a second later, of one that stays" "1 o: another time"
B_mtime=(1000000001 1000000003) B_raw[1]=./r; ve "another spelling" "1 r: another spelling of the name"
B_raw[1]=q B_name[1]=q; ve "it has the old name" "1 q: it should not be there"
# a folder without an entry, with one below it that comes together with a new one: what 7-Zip leaves then
M_r=("$TMP/m") M_x=('') M_i=(0 0 0 0) M_p=('' e e/k n) M_k=(d d f f) M_z=('' '' 1 1)
for i in "${!M_@}"; do case $i in M_[rxipkz]) ;; *) unset -v "$i" ;; esac; done
# op FLAG OF m IN OLD, KIND AND FLAG OF m/e, THOSE OF m IN NEW
op() {
    local i
    clear; en x d; en x/m d "$1"; en x/m/e "$2" "$3"; if [[ $2 == d ]]; then en x/m/e/mine f; fi
    unset -v ${!B_*} ${!N_*}; for i in name kind size mtime mode flag link raw ld; do local -n a=A_$i b=B_$i c=N_$i; b=("${a[@]}"); c=("${a[@]}"); unset -n a b c; done
    B_flag[1]=$4 B_kind[2]=d B_flag[2]=${5-}
    for i in x/m/e/k x/m/n; do B_name+=("$i") B_kind+=(f) B_size+=(1) B_mtime+=(5) B_mode+=('') B_flag+=('') B_link+=('') B_raw+=("$i") B_ld+=(''); done
    call verify N '' B M x
}
op '' d '' ''; is "a folder on both sides" "$R" "0 6"
op v d '' v; is "... without an entry, before and after" "$R" "0 6"
op '' d '' v; is "... it had one" "$R" "1 x/m: it is missing"
op v d v v; is "... what is in it has none either" "${R%%:*}" "1 x/m"
op v f '' v; is "... a file comes to a folder there" "$R" "1 x/m: it is missing"
M_p=('' e) M_i=(0 0) M_k=(d f) M_z=('' 1); clear; en x d; en x/m d v; en x/m/e d
unset -v ${!B_*}; for i in name kind size mtime mode flag link raw ld; do declare -n a=A_$i b=B_$i; b=("${a[@]}"); unset -n a b; done
B_kind[2]=f B_size[2]=1; call verify A '' B M x; is "... a file for a folder there" "$R" "1 x/m: it is missing"
M_p=('' e e/k n) M_i=(0 0 0 0) M_k=(d d f f) M_z=('' '' 1 1); op v d '' v
unset -v ${!N_*}; for i in name kind size mtime mode flag link raw ld; do declare -n c=N_$i; c=(); unset -n c; done; call verify '' '' B M x; is "... there was no old one" "${R%%:*}" "1 x"

# N empty folders on both sides, in folders without an entry: how many commands verify is. (Not how long it takes: that is another
# thing on each machine. OLD was gone through once for each of them)
much() {
    local i n=$1 k
    clear; en x d; unset -v ${!B_*}; M_i=() M_p=() M_k=() M_z=() M_r=("$TMP/m") M_x=('')
    for (( i = 0; i < n; i++ )); do en "x/m/$i" d v; en "x/m/$i/e" d; en "x/m/$i/f" f; M_p+=("$i" "$i/e") M_k+=(d d); done
    en x/m d v; M_p+=('') M_k+=(d); for i in "${M_p[@]}"; do M_i+=(0) M_z+=(''); done
    for i in name kind size mtime mode flag link raw ld; do local -n a=A_$i b=B_$i; b=("${a[@]}"); unset -n a b; done
    call verify A '' B M x; is "$n folders: right" "$R" "0 ${#A_name[@]}"
    : > trace; ( exec 9> trace; BASH_XTRACEFD=9; set -x; tarchive.verify A '' B M x ) > /dev/null; k=$(wc -l < trace); R=$(( k ))
}
much 20; a=$R; much 80; kt_test_log "commands: $a, $R"; is "four times as many folders are about four times the work" "$(( a > 400 && R < a * 5 ))" 1
kt_test_log "041_SevenNamed.sh completed"
