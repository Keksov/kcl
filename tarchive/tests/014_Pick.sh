#!/usr/bin/env bash
# Pick - which entries can be unpacked, and the manifest of them: `pick` and
# `manifest` on written arrays, without any tool.
source "$(dirname "${BASH_SOURCE[0]}")/tar_testlib.sh"
t_init Pick "$0" "$@"
source "$(dirname "${BASH_SOURCE[0]}")/../../ttreecmp/ttreecmp.sh"
cd "$TMP" || exit 1

# ent NAME KIND [FLAG [LINK [SIZE]]]: one more entry of A, in the order of a listing
none() { A_name=() A_kind=() A_size=() A_mtime=() A_mode=() A_ld=() A_raw=() A_link=() A_flag=(); }
ent() {
    local s=''
    if [[ $2 == f ]]; then s=${5-3}; fi
    A_name+=("$1") A_kind+=("$2") A_flag+=("${3-}") A_link+=("${4-}") A_size+=("$s")
    A_mtime+=('') A_mode+=('') A_ld+=('') A_raw+=("$1")
}
# pk KIND NAME...: R = rc, RESULT, what is taken, what is left out with its letter, what is needed beside
names() { local i; for i; do R+=" ${A_name[i]}"; done; }
pk() {
    local k=$1 i
    shift
    sel "$@"
    call pick A "$k" S P
    R+=" :"; names "${P_take[@]}"; R+=" -"
    for i in "${!P_skip[@]}"; do R+=" ${A_name[P_skip[i]]}=${P_why[i]}"; done
    R+=" +"; names "${P_help[@]}"
}

kt_test_section "014: a folder stands for what is in it"
none
ent d d; ent dd d; ent f f; ent l l; ent d/a f; ent d/b f; ent d/s d v; ent dd/x f; ent d/s/deep f
pk tar d; is "all of it, not that of a like name" "$R" "0 5 : d d/a d/b d/s d/s/deep - +"
pk tar f l d/s; is "single ones" "$R" "0 4 : f l d/s d/s/deep - +"
pk tar d/s d f d d/a; is "twice, or it and a folder over it: once" "$R" "0 6 : d f d/a d/b d/s d/s/deep - +"
pk zip d; is "the same of a zip" "$R" "0 5 : d d/a d/b d/s d/s/deep - +"
pk tar; is "nothing asked for" "$R" "0 0 : - +"
none; pk tar; is "an empty archive" "$R" "0 0 : - +"

kt_test_section "014: what is left out"
none
ent d d; ent d/c o; ent d/e f e; ent d/en f en; ent d/f f; ent d/l l; ent d/n f n; ent d/no o n; ent d/u f uen; ent d/ud d u; ent d/ud/x f u
pk tar d; is "each with the first letter that fits" "$R" "0 3 : d d/f d/l - d/c=o d/e=e d/en=e d/n=n d/no=n d/u=u d/ud=u d/ud/x=u +"
none
ent d d; ent l l; ent l/x f u; ent d/f f; ent d/f/z f u; ent d/f/z/y f u
pk tar d; is "below a file: reported too" "$R" "0 2 : d d/f - d/f/z=u d/f/z/y=u +"
pk tar l; is "below a link that is asked for alone: not asked for" "$R" "0 1 : l - +"
pk 7z d l; is "7z: a file or link with something below it is not asked for: it would come with it" "$R" "0 0 : - d=b l=b d/f=b d/f/z=u d/f/z/y=u +"
none
ent a f; ent a/b d uv; ent a/b/c f u; ent h f h a; ent k f; ent k.x f; ent k.x/y o u
pk zip a h k k.x; is "zip: ... wherever it is below, nor is a hard link to it" "$R" "0 1 : k - a=b h=h k.x=b +"
pk tar h; is "tar: that is no matter" "$R" "0 1 : h - + a"
none
ent a d; ent e d; ent i d v; ent a/p o; ent a/s d; ent i/p o; ent a/s/q o
pk tar a e i; is "tar: a folder alone, but one without an entry has nothing" "$R" "0 3 : a e a/s - i=b a/p=o i/p=o a/s/q=o +"
pk 7z a e i; is "7z: an empty one, none that has something that is left out" "$R" "0 1 : e - a=b i=b a/p=o a/s=b i/p=o a/s/q=o +"
none
ent a d; ent n d n; ent v d nv; ent w d nv; ent a/s d; ent v/x f; ent w/x f n; ent a/s/f f
pk 7z a n v w; is "7z: a folder that something is taken of comes with it, whatever its flag" "$R" "0 5 : a v a/s v/x a/s/f - n=n w=n w/x=n +"

kt_test_section "014: hard links"
none
ent a f; ent b f h a; ent c f h b; ent d d; ent d/x f h a; ent d/y f h d/x
pk tar b; is "the first name is needed" "$R" "0 1 : b - + a"
pk tar a b; is "... not when it is taken itself" "$R" "0 2 : a b - +"
pk tar c d; is "a chain: all of it, once" "$R" "0 4 : c d d/x d/y - + a b"
none
ent aa f h zz 7; ent bb f h gone ''; ent cc f h l; ent ee f h en; ent en f e; ent gg o h dev; ent l l; ent uu f h ../up; ent .. d uv; ent zz f; ent ../up f u
A_size[2]=3
pk tar bb cc ee gg uu; is "its first name not there, a link, encrypted, a device, unsafe" "$R" "0 0 : - bb=h cc=h ee=h gg=h uu=h +"
none
ent early f h late ''; ent late f; ent ok f h late 3
pk tar early ok; is "tar: a first name that comes later" "$R" "0 1 : ok - early=h + late"
pk rar early; is "... of a rar nothing says so" "$R" "0 1 : early - + late"
none
ent r1 f h r2; ent r2 f h r1; ent self f h self
pk tar r1 r2 self; is "a ring" "$R" "0 0 : - r1=h r2=h self=h +"
none
for (( i = 10; i < 30; i++ )); do ent "c$i" f h "c$(( i + 1 ))"; done; ent c30 f
pk tar c14; is "a chain of 16" "${R%% -*}" "0 1 : c14"
pk tar c13; is "... of 17" "$R" "0 0 : - c13=h +"
none
ent d d v; ent f f; ent d/h f h f
pk tar d; is "a folder with a hard link alone" "$R" "0 2 : d d/h - + f"

kt_test_section "014: names are data"
T=(']' '@' '*' '[' '$(touch hit)' 'x[$(touch hit)]' '"' "'" '`touch hit`' '%s' '-n' ' ' 'a b' '#' '!' '\' '$HOME' $'\n' $'\001' '~' 'i' '0')
none
ent '/' d uv
for n in "${T[@]}"; do ent "$n" d; done
for n in "${T[@]}"; do ent "$n/f" f; ent "$n/h" f h "$n/f"; done
S=("${!A_name[@]}"); S=("${S[@]:1:${#T[@]}}"); call pick A tar S P
is "names of all signs" "$R ${#P_skip[@]} ${#P_help[@]}" "0 $(( ${#T[@]} * 3 )) 0 0"
call manifest A P S /r M
bad=''
for i in "${!M_p[@]}"; do
    want=("" f h)
    [ "/r/${A_name[P_take[i]]}" = "${M_r[M_i[i]]}${M_p[i]:+/${M_p[i]}}" ] || bad+=" $i"
done
is "... and their manifest" "$R${bad}" "0 $(( ${#T[@]} * 3 ))"
if [[ -e hit ]]; then w=run; else w=''; fi
is "... none was run" "$w" ''

kt_test_section "014: the manifest"
none
ent d d; ent e d v; ent f f; ent l l '' d; ent d/s d; ent d/u f '' '' ''; ent d/x f '' '' 0; ent d/s/y f '' '' 99; ent e/p o
# mf ROOT NAME...: R = rc, RESULT; then the items and the entries
mf() {
    local root=$1 i
    shift
    sel "$@"; call pick A tar S P; call manifest A P S "$root" M
    R+=" :"
    for i in "${!M_r[@]}"; do R+=" ${M_r[i]}${M_x[i]-UNSET}"; done
    R+=" :"
    for i in "${!M_i[@]}"; do R+=" ${M_i[i]},${M_p[i]},${M_k[i]},${M_z[i]}"; done
}
mf /r f d l; is "items in the order of SEL, entries below their item" "$R" "0 7 : /r/f /r/d /r/l : 1,,d, 0,,f,3 2,,l, 1,s,d, 1,u,f,? 1,x,f,0 1,s/y,f,99"
mf / d/s; is "an item in a folder; the root /" "$R" "0 2 : /d/s : 0,,d, 0,y,f,99"
mf /r/// d/x d/u; is "two of one folder; slashes behind the root" "$R" "0 2 : /r/d/x /r/d/u : 1,,f,? 0,,f,0"
mf /r e f; is "an item that is left out has no entry" "$R" "0 1 : /r/e /r/f : 1,,f,3"
mf a.tar f; is "a relative ROOT" "$R" "0 1 : a.tar/f : 0,,f,3"
mf /r; is "nothing" "$R" "0 0 : :"
sel d; call pick A tar S P
for w in "f f" "d d/x" "d/s/y d" "d f d/s"; do
    # shellcheck disable=SC2086 # words
    sel $w; call pick A tar S P; call manifest A P S /r M; is "malformed: items in one another: $w" "$R" "2 "
done
sel d; call pick A tar S P; sel f; call manifest A P S /r M; is "malformed: a P that was picked for another SEL" "$R" "2 "
none; ent d d; ent d/u f u; sel d/u; call pick A tar S P; call manifest A P S /r M
is "an unsafe name as an item" "$R" "1 an entry with an unsafe name has no place there"

kt_test_section "014: where A and a are one file"
# fo NAME...: R = the flag of each item
FOLD=$__TAR_FOLD
fo() { local x; sel "$@"; call pick A tar S P; call manifest A P S /r M; for x in "${M_x[@]}"; do R+=" ${x:--}"; done; }
__TAR_FOLD=1
none; ent A f; ent X f; ent a f; ent b f; ent d d; ent x f; ent e/h f h x; ent g f h e/h; ent d/h f h x; ent d/y f
fo A a b; is "two items" "$R" "0 3 error error -"
fo A b; is "the other one is not unpacked" "$R" "0 2 - -"
fo X d b; is "what a hard link brings, and the item with that link" "$R" "0 5 error error -"
fo X g b; is "... over two links" "$R" "0 3 error error -"
fo d g; is "... none there" "$R" "0 4 - -"
none; ent D d; ent E f; ent P d; ent d d; ent e d v; ent p f; ent q f h P/z; ent D/a f; ent D/x f; ent P/z f; ent d/a f; ent d/y f; ent e/k d; ent e/k/x f
fo D/a d; is "a file, and a folder with one" "$R" "0 4 error error"
fo D/x d/y; is "two folders with different files: nothing is lost" "$R" "0 2 - -"
fo E e/k; is "a file and a folder over an item" "$R" "0 3 error error"
fo e/k/x E; is "... far over it" "$R" "0 2 error error"
fo p q; is "... over what a hard link brings" "$R" "0 2 error error"
none; ent A/T d; ent A/t f; ent B d; ent C f; ent B/h f h A/t
sel A/T A/t; fo A/T A/t; is "a file and a folder" "$R" "0 2 error error"
none; ent t d; ent u f h t/a; ent z f; ent t/A f; ent t/a f
fo t z; is "both in one item: that is for the comparison" "$R" "0 4 - -"
fo t u z; is "... but not for a hard link elsewhere" "$R" "0 5 - error -"
none; ent A f h A; ent a f; ent b f h b; S=(0 1 2); P_take=(0 1 2) P_help=(); call manifest A P S /r M; is "rings in a P made by hand end" "$R ${M_x[*]}" "0 3 error error "
none; ent Z d; ent w f h z; ent z f; fo Z w; is "what a hard link brings and a folder" "$R" "0 2 error error"
__TAR_FOLD=0
none; ent A f; ent a f; fo A a; is "where they are two" "$R" "0 2 - -"
__TAR_FOLD=$FOLD

kt_test_section "014: with ttreecmp"
none; ent d d; ent f f; ent l l '' d; ent d/x f '' '' 0
sel d f l; call pick A tar S P; call manifest A P S /r M; call manifest A P S /q N
r=0; ttreecmp.compare M N - || r=$?
is "it takes such a manifest" "$r $RESULT" "0 3"

kt_test_section "014: malformed calls"
declare -A HASH=(); declare -i P2_take=0; TEXT=1
S=(0)
for w in "" "A tar S" "A tar S P x" "nope tar S P" "1x tar S P" "A nope S P" "A '' S P" "A tar HASH P" "A tar TEXT P" "A tar S 1x" "A tar S P2" "A tar S __tar_x" "A tar nix P"; do
    eval "call pick $w"; is "pick $w" "$R" "2 "
done
P_take=(old)
for n in 4 -1 1.5 01 '' ' 0' 'x' '0 1' 'P_take' 'a[$(touch hit)]' 9999999999; do S=("$n"); call pick A tar S P; is "an index [$n]" "$R ${P_take[*]}" "2  old"; done
S=(0); A_flag+=(''); call pick A tar S P; is "arrays that do not fit together" "$R" "2 "
unset -v 'A_flag[-1]'; call pick A tar S P; is "... and as they were" "$R" "0 2"
for w in "" "A P S /r" "nope P S /r M" "A nope S /r M" "A P HASH /r M" "A P S /r 1x" "A P S '' M"; do eval "call manifest $w"; is "manifest $w" "$R" "2 "; done
P_take=(0 9); call manifest A P S /r M; is "a P that names no entry" "$R" "2 "
if [[ -e hit ]]; then w=run; else w=''; fi
is "nothing was run" "$w" ''

kt_test_section "014: 10 000 entries"
if [[ -n ${CI-} ]]; then
    none
    for (( i = 100; i < 200; i++ )); do ent "d$i" d; done
    for (( i = 100; i < 200; i++ )); do for (( k = 100; k < 199; k++ )); do ent "d$i/file $k" f h "d$i/file $(( k > 100 ? 100 : 999 ))"; done; done
    for (( i = 100; i < 10000; i += 99 )); do A_flag[i]='' A_link[i]=''; done
    S=(); for (( i = 0; i < 100; i++ )); do S+=("$i"); done
    printf -v t0 '%s' "${EPOCHREALTIME/[.,]/}"
    call pick A tar S P; r=$R
    printf -v t1 '%s' "${EPOCHREALTIME/[.,]/}"
    call manifest A P S /r M
    printf -v t2 '%s' "${EPOCHREALTIME/[.,]/}"
    is "pick $(( (t1 - t0) / 1000 )) ms, manifest $(( (t2 - t1) / 1000 )) ms" "$r $R" "0 10000 0 10000"
else skip "10 000 entries" "timed on CI only"; fi
kt_test_log "014_Pick.sh completed"
