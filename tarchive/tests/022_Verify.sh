#!/usr/bin/env bash
# Verify - is a listing what it must be: `verify` on written arrays, without any
# tool: each field, what is missing or too much, folders without an entry, what
# was unsafe, sources.
source "$(dirname "${BASH_SOURCE[0]}")/tar_testlib.sh"
t_init Verify "$0" "$@"
cd "$TMP" || exit 1

FIELDS=(name kind size mtime mode ld raw link flag)
# none P; ent P NAME KIND [FLAG [LINK [SIZE]]]: one more entry of P, in the order of a listing
none() { local f; for f in "${FIELDS[@]}"; do unset -v "${1}_$f"; declare -ga "${1}_$f=()"; done; }
ent() {
    local -n n=${1}_name k=${1}_kind z=${1}_size m=${1}_mtime o=${1}_mode d=${1}_ld q=${1}_raw l=${1}_link g=${1}_flag
    n+=("$2") k+=("$3") g+=("${4-}") l+=("${5-}") m+=(1000) o+=(644) d+=('') q+=("./$2")
    if [[ $3 == f ]]; then z+=("${6-3}"); else z+=(''); fi
}
# copy [NAME...]: B = A without these entries
copy() {
    local i f
    none B
    for i in "${!A_name[@]}"; do
        if [[ " $* " == *" ${A_name[i]} "* ]]; then continue; fi
        for f in "${FIELDS[@]}"; do local -n a=A_$f b=B_$f; b+=("${a[i]}"); done
    done
}
# ver WHAT WANT [NAME...]: verify A without these, B
ver() { local w=$1 want=$2; shift 2; sel "$@"; call verify A S B '' ''; is "$w" "$R" "$want"; }

kt_test_section "022: what stays"
none A
ent A d d; ent A f f; ent A l l '' d; ent A p o; ent A v d v; ent A d/a f; ent A d/h f h f; ent A d/s d; ent A v/x f; ent A d/s/y f '' '' 99
copy; ver "the same" "0 10"
copy f; ver "one is missing" "1 f: it is missing, 1 in all"
copy f d/a; ver "two are" "1 $(call verify A '' B '' ''; printf %s "${RESULT%%:*}"): it is missing, 2 in all"
copy; ent B z f; ver "one more" "1 z: it should not be there"
w=("kind d another kind" "size 4 another size" "mtime 1001 another time" "mode 645 another mode" "raw f another spelling of the name" "link x another target of the link" "flag e another flag")
for x in "${w[@]}"; do
    read -r f v t <<< "$x"
    for i in 1 9; do copy; declare -n b=B_$f; b[i]=$v; declare +n b; if [[ $f == flag && $i == 9 ]]; then B_flag[9]=u; fi; ver "$f of ${A_name[i]}" "1 ${A_name[i]}: $t"; done
done
copy; B_ld[2]=2; ver "what a link leads to is counted again: no difference" "0 10"
copy; B_size[1]=''; ver "a size that is not known" "1 f: another size"
none B; ver "nothing at all" "1 $(call verify A '' B '' ''; printf %s "${RESULT%%:*}"): it is missing, 9 in all"

# (`t`: there is more than one of this name)
copy; B_flag[1]=t; ver "one is there twice now" "1 f: it is there more than once"
copy; B_flag[0]=t; ver "... a folder" "1 d: it is there more than once"
A_flag[1]=t A_flag[0]=t A_flag[9]=ut; copy; ver "... it was before" "0 10"
B_flag[1]=''; ver "... and is not now" "1 f: another flag"; B_flag[1]=et; ver "... it still is, and something else" "1 f: another flag"
A_flag[1]='' A_flag[0]='' A_flag[9]=''

kt_test_section "022: what goes"
copy d d/a d/h d/s d/s/y; ver "a folder, with all that is in it" "0 5" d
copy d d/h d/s d/s/y; ver "... something of it is left" "1 d/a: it should not be there" d
copy d d/a d/h d/s d/s/y f; ver "... more than that is gone" "1 f: it is missing, 1 in all" d
copy; ver "nothing has gone" "1 f: it should not be there" f
copy d/s; none B; copy d/s; B_flag[0]=''; ver "a folder's entry alone" "1 d/s/y: it should not be there" d/s
copy v v/x; ver "a folder without an entry goes with what is in it" "0 8" v/x
copy v/x; ver "... or stays" "0 9" v/x
copy; ver "SEL twice, and a folder over it" "1 d: it should not be there" d d/a d/a
copy; B_flag[0]=v; ver "a folder lost its own entry" "1 d: another flag"
copy; B_flag[4]=''; ver "a folder has one that had none" "1 v: it should not be there"
none B; S=(0 1 2 3 4); call verify A S B '' ''; is "all" "$R" "0 0"
S=(); copy; call verify A S B '' ''; is "none: an empty array" "$R" "0 10"

kt_test_section "022: what was unsafe for being below a file or a link"
none A; ent A l l '' ..; ent A l/x f u; ent A l/y d u; ent A l/y/z f u; ent A ../u f u
copy l; for i in 0 1 2; do B_flag[i]=''; done; ent B l d v
ver "the link has gone" "0 5" l
B_flag[3]=''; ver "another one" "1 ../u: another flag" l
copy; B_flag[1]=''; ver "the link is there" "1 l/x: another flag"
copy l; B_flag[0]=e; ver "another flag" "1 l/x: another flag" l
x=$__TAR_FOLD
none A; ent A L l '' ..; ent A l d v; ent A l/x f u
copy L; B_flag[1]=''
__TAR_FOLD=1; ver "where A and a are one name" "0 2" L
A_flag=('' t ut) B_flag=(t t); __TAR_FOLD=1; ver "... and twice, as before" "0 2" L; A_flag=('' '' u) B_flag=('' '')
__TAR_FOLD=0; ver "... where they are not" "1 l/x: another flag" L
__TAR_FOLD=$x

kt_test_section "022: what was added"
# mani ITEM...; me ITEM PATH KIND [SIZE]
mani() { M_r=("$@") M_x=("${@/*/}") M_i=() M_p=() M_k=() M_z=(); }
me() { M_i+=("$1") M_p+=("$2") M_k+=("$3") M_z+=("${4-}"); }
# add WHAT WANT [INTO [OLD]]
add() { call verify "${4-}" '' B M "${3-}"; is "$1" "$R" "$2"; }
tree() { mani /s/d /s/f /s/l; me 1 '' f 5; me 0 '' d; me 0 a f 0; me 0 p p; me 0 e d; me 2 '' l; }
tree; none B; ent B d d; ent B f f '' '' 5; ent B l l '' x; ent B d/a f '' '' 0; ent B d/e d; ent B d/p o
add "a new archive" "0 6"
for i in 0 1 2 3 5; do B_flag[i]=t; add "twice: ${B_name[i]}" "1 ${B_name[i]}: it is there more than once"; B_flag[i]=''; done
B_size[1]=4; add "another size" "1 f: another size"; B_size[1]=5
B_kind[5]=f; add "another kind" "1 d/p: another kind"; B_kind[5]=o
B_flag[4]=v; add "a folder without its entry" "1 d/e: it is missing"; B_flag[4]=''
ent B d/z f; add "one more" "1 d/z: it should not be there"
unset -v 'B_name[-1]' 'B_kind[-1]' 'B_size[-1]' 'B_mtime[-1]' 'B_mode[-1]' 'B_ld[-1]' 'B_raw[-1]' 'B_link[-1]' 'B_flag[-1]'
for i in 0 3; do B_flag[i]=u; add "unsafe there: ${B_name[i]}" "1 ${B_name[i]}: it could not be unpacked again: its name is unsafe here"; B_flag[i]=''; done
none B; ent B d d; ent B f f '' '' 5; ent B l l '' x; ent B d/e d; ent B d/p o
add "one is missing" "1 d/a: it is missing, 1 in all"
ent B d/a f h f 0; add "a hard link has the size of its file" "0 6"
tree; M_z[0]='?'; add "a size that is not known" "1 f: another size"
tree; M_z[0]=''; B_size[1]=''; add "... on both sides" "1 f: another size"; B_size[1]=5
for x in s D - '?' U o; do tree; M_k[3]=$x; add "a source of the kind $x: no tar has it" "1 d/p: another kind"; done
for x in b c; do tree; M_k[3]=$x; add "... $x" "0 6"; done
tree; M_x[0]=unreadable; add "a source that was not read whole" "1 d: this source is not there or was not read whole"
tree; M_x[1]=gone; add "... that is gone" "1 f: this source is not there or was not read whole"
mani /s/f /s/none; me 0 '' f 5; none B; ent B f f '' '' 5; add "... that has no entry" "1 none: this source is not there or was not read whole"
mani /s/f /t/f; me 0 '' f 5; me 1 '' f 5; add "two of one name" "1 f: two of the sources have this name"
mani; none B; add "nothing" "0 0"
none A; ent A in d v; ent A keep f; ent A in/f f '' '' 9; ent A in/g f
mani /s/f; me 0 '' f 5
copy; B_size[2]=5; add "into a folder, in the place of an old one" "0 4" in A
copy; add "... the old one is there still" "1 in/f: another size" in A
copy in/f; add "... none is" "1 in/f: it is missing, 1 in all" in A

kt_test_section "022: what gives way to it"
none A; ent A d d; ent A f f; ent A l l '' ..; ent A v d v; ent A d/a f; ent A d/s d; ent A v/x f; ent A d/s/y f; ent A f/z f u
mani /s/d; me 0 '' f 5
copy d d/a d/s d/s/y; ent B d f '' '' 5; add "a file for a folder: all that was in it goes" "0 6" '' A
copy d d/a d/s; ent B d f '' '' 5; add "... something of it is there" "1 d/s/y: it should not be there" '' A
copy d d/a d/s d/s/y f; ent B d f '' '' 5; add "... more has gone" "1 f: it is missing, 1 in all" '' A
copy d/a d/s d/s/y; add "... the folder is there" "1 d: another kind" '' A
mani /s/v; me 0 '' l; copy v v/x; ent B v l; add "a link for a folder without an entry" "0 8" '' A
mani /s/d; me 0 '' d; me 0 a f 7; me 0 n f 1
copy d d/a; ent B d d; ent B d/a f '' '' 7; ent B d/n f '' '' 1; add "a folder for a folder: the rest stays" "0 10" '' A
copy d d/a d/s d/s/y; ent B d d; ent B d/a f '' '' 7; ent B d/n f '' '' 1; add "... it has gone" "1 $(call verify A '' B M ''; printf %s "${RESULT%%:*}"): it is missing, 2 in all" '' A
S=(0); call verify A S B M ''; is "... as it had to" "$R" "0 8"
mani /s/f; me 0 '' d; me 0 n f 1
copy f f/z; ent B f d; ent B f/n f '' '' 1; add "a folder for a file, and for what was below that" "0 9" '' A
copy f; ent B f d; ent B f/n f '' '' 1; add "... it is there" "1 f/z: it should not be there" '' A
mani /s/f; me 0 '' f 5; copy f; ent B f f '' '' 5; add "a file for a file: what is below stays" "0 9" '' A

kt_test_section "022: names are data"
T=(']' '@' '*' '[' '$(touch hit)' 'x[$(touch hit)]' '"' "'" '`touch hit`' '%s' '-n' ' ' 'a b' '#' '!' '\' '$HOME' $'\n' $'\001' '~' 'i' '0')
none A; for n in "${T[@]}"; do ent A "$n" d; done; for n in "${T[@]}"; do ent A "$n/f" f; done
copy; call verify A '' B '' ''; is "names of all signs" "$R" "0 $(( ${#T[@]} * 2 ))"
bad=''; for i in "${!A_name[@]}"; do B_mode[i]=1; call verify A '' B '' ''; [[ $R == "1 ${A_name[i]//[[:cntrl:]]/?}: another mode" ]] || bad+=" $i"; B_mode[i]=644; done
is "... each is told by its name, in one line" "$bad" ''
S=(0); call verify A S B '' ''; is "... and goes" "$R" "1 ]: it should not be there"
if [[ -e hit ]]; then w=run; else w=''; fi
is "... none was run" "$w" ''

kt_test_section "022: malformed"
none A; ent A f f; copy; S=(0); mani /s/f; me 0 '' f 3
# mal WHAT ARG...
mal() { local w=$1; shift; call verify "$@"; is "malformed: $w" "$R" "2 "; }
mal "four arguments" A S B ''
mal "no such OLD" nope '' B '' ''; mal "no such NEW" A '' nope '' ''; mal "no such GONE" A nope_ B '' ''; mal "no such ADDED" A '' B nope ''
mal "GONE without OLD" '' S B '' ''
mal "INTO with a / at its end" A '' B M in/
S=(1); mal "an index that is none" A S B '' ''
B_mode=(); mal "arrays of different lengths" A '' B '' ''; copy
M_z=(); mal "... of the manifest" A '' B M ''; M_z=(3)
M_i=(1); mal "a number of no item" A '' B M ''
kt_test_log "022_Verify.sh completed"
