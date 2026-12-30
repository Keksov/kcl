#!/usr/bin/env bash
# Limits - a compare of 10000 entries: no program run (PATH empty), its work in parts of 256 entries
# at most, each a call in the job's polls, one bad entry at its very end found there; items by the
# hundred; what tells that two paths are one file, for paths a caller gave relative.
# FM_TTREECMP_FILE=FILE: that copy of the unit (tc_testlib.sh).

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/tc_testlib.sh"
tc_init "$0" "$@"

# ---- 10000 entries ---------------------------------------------------------------------------
NE=10000
A_r=(/tc-no/a) A_x=('') B_r=(/tc-no/b) B_x=('')
for (( j = 0; j < NE; j++ )); do
    A_i[j]=0 A_p[j]=d$(( j / 100 ))/f$j A_k[j]=f A_z[j]=$j
    if (( j % 100 == 0 )); then A_p[j]=d$(( j / 100 )) A_k[j]=d A_z[j]=''; fi
    P_i[j]=0 P_p[j]=${A_p[j]}
done
A_p[0]=''; A_p[1]=d0 A_k[1]=d A_z[1]='' P_p[0]=.
B_i=("${A_i[@]}") B_p=("${A_p[@]}") B_k=("${A_k[@]}") B_z=("${A_z[@]}")
# (each call of the work counted, and how many entries it went through: __tcw_i is its place)
eval "$(declare -f ttreecmp._mcw | sed '1s/ttreecmp\._mcw/real_mcw/')"
CALLS=0 STEP=0
ttreecmp._mcw() {
    local i0=$__tcw_i p0=$__tcw_ph r=0 d
    real_mcw || r=$?
    CALLS=$(( CALLS + 1 ))
    if (( __tcw_ph == p0 )); then d=$(( __tcw_i - i0 )); if (( d < 0 )); then d=$(( -d )); fi; if (( d > STEP )); then STEP=$d; fi; fi
    return "$r"
}
PATH0=$PATH
PATH=''; rc=0; ttreecmp.compare A B P || rc=$?; n=$RESULT; PATH=$PATH0
ok "a compare of $NE entries placed one by one, no program to be found: complete" '[[ $rc == 0 && $n == 1 && ${#TTREECMP_FILES[@]} == $(( NE - 101 )) && ${#TTREECMP_FOLDERS[@]} == 101 && ${TTREECMP_FOLDERS[100]} == /tc-no/a ]]' "$rc $n ${#TTREECMP_FILES[@]} ${#TTREECMP_FOLDERS[@]}"
ok "… in parts of 256 entries at most (the checks of A's and B's entries and of P among them), each a call" '(( STEP == 256 && CALLS >= 6 * NE / 256 && CALLS <= 6 * NE / 256 + 20 ))' "$STEP $CALLS"
CALLS=0 STEP=0
B_k[NE - 1]=ff
rc=0; ttreecmp.compare A B - || rc=$?
ok "one bad entry, B's last: rc 2, found in its part, nothing answered" '[[ $rc == 2 && -z $RESULT && ${#TTREECMP_VERDICT[@]}${#TTREECMP_DIFF_ITEM[@]} == 00 ]] && (( CALLS > 2 * NE / 256 && STEP <= 256 ))' "$rc $CALLS $STEP"
B_k[NE - 1]=f B_i=("${B_i[@]:0:NE-1}") B_p=("${B_p[@]:0:NE-1}") B_k=("${B_k[@]:0:NE-1}") B_z=("${B_z[@]:0:NE-1}")
B_p[NE - 2]=other
CALLS=0 STEP=0
t_job
rc=0; ttreecmp.compare A B - || rc=$?
v="${TTREECMP_VERDICT[*]}|${TTREECMP_EXTRA[*]}|${TTREECMP_DIFF_KIND[*]}|${TTREECMP_DIFF_PATH[*]}|${#TTREECMP_FILES[@]}"
ok "in a job: two missing, one extra; what the copy has more looked for in parts too" '[[ $rc == 0 && $v == "missing=2|1|m m x|d99/f9998 d99/f9999 other|0" ]] && (( STEP == 256 ))' "$rc $v $STEP"
tj_end

# ---- 600 items ----------------------------------------------------------------------------------
A_r=() A_x=() A_i=() A_p=() A_k=() A_z=() B_r=()
for (( j = 0; j < 600; j++ )); do A_r[j]=/tc-no/a$j B_r[j]=/tc-no/b$j A_x[j]='' A_i[j]=$j A_p[j]='' A_k[j]=f A_z[j]=$j; done
B_x=("${A_x[@]}") B_i=("${A_i[@]}") B_p=("${A_p[@]}") B_k=("${A_k[@]}") B_z=("${A_z[@]}")
B_z[599]=1
CALLS=0 STEP=0
rc=0; ttreecmp.compare A B - || rc=$?
ok "600 items: every one but the last complete, in parts too" '[[ $rc == 0 && $RESULT == 599 && ${#TTREECMP_VERDICT[@]} == 600 && ${TTREECMP_VERDICT[599]} == size=1 && ${#TTREECMP_FILES[@]} == 599 ]] && (( STEP == 256 ))' "$rc $RESULT $STEP"
B_z=(); for (( j = 0; j < 600; j++ )); do A_z[j]=7 B_z[j]=7; done
rc=0; ttreecmp.compare A B - || rc=$?
ok "600 copies of one size, more pairs than are looked at (20000): each alike, none complete" '[[ $rc == 0 && $RESULT == 0 && ${TTREECMP_VERDICT[0]} == alike && ${TTREECMP_VERDICT[599]} == alike && ${#TTREECMP_FILES[@]} == 0 ]]' "$rc $RESULT ${TTREECMP_VERDICT[0]}"
# (201 of one size: 20100 pairs; 200: 19900)
cut() { local v; for v in A_r A_x A_i A_p A_k A_z B_r B_x B_i B_p B_k B_z; do local -n a=$v; a=("${a[@]:0:$1}"); unset -n a; done; }
cut 201; rc=0; ttreecmp.compare A B - || rc=$?; w="$rc $RESULT"
cut 200; rc=0; ttreecmp.compare A B - || rc=$?; w+=" $rc $RESULT"
ok "… 201 of them are too many, 200 are not" '[[ $w == "0 0 0 200" ]]' "$w"
unset -f ttreecmp._mcw; source <(declare -f real_mcw | sed '1s/real_mcw/ttreecmp._mcw/')

# ---- one file or two, by paths a caller gave relative ----------------------------------------------
tc_tree "$T/w" f:f=1 f:g=1 d:e f:e/f=1
LNK=1; tc_tree "$T/w" 'l:l->f' 'l:e/l->../f' 'l:dang->nowhere' 'l:e/dang->nowhere' 'l:l2->f' 'l:dang2->other' || LNK=0
# al VERDICTS KIND A… / B… - the verdicts of items of that kind (AZ a size per item, else 1 each; MAX for -a)
AZ=() MAX=20000
al() {
    local want=$1 kd=$2; shift 2
    A_r=() B_r=() A_x=() A_i=() A_p=() A_k=() A_z=()
    while [[ $1 != / ]]; do A_r+=("$1"); shift; done
    shift; B_r=("$@")
    for (( j = 0; j < ${#A_r[@]}; j++ )); do A_x+=('') A_i+=("$j") A_p+=('') A_k+=("$kd") A_z+=("${AZ[j]-1}"); done
    B_x=("${A_x[@]}") B_i=("${A_i[@]}") B_p=("${A_p[@]}") B_k=("${A_k[@]}") B_z=("${A_z[@]}")
    ttreecmp.compare -a "$MAX" A B - || bad+=" {rc $?}"
    local IFS=,
    if [[ "${TTREECMP_VERDICT[*]}" != "$want" ]]; then bad+=" {${A_r[*]} / ${B_r[*]}: [${TTREECMP_VERDICT[*]}], not [$want]}"; fi
}
bad=''
cd "$T/w" || exit 1
al alias f f / f
al alias f f / ./f
al alias f f / "$T/w/f"
al alias f e/f / e/../e/f
al '' f f / g
al '' f f / e/f
al ',' f f g / e/f nothere
al 'alias,alias' f f ./f / g ./g
al '' f nothere / nothere2
done_ "files: the copy is its source, two copies are one file (told by the file, not by the name)"
# (-a: pairs in all, not per group; a copy known to be the source stays that)
AZ=(1 1 2 2) MAX=1
# (which of the two groups is looked at is not said)
bad0=$bad; al ',,alike,alike' f a b c d / f g e/f nothere
if [[ "${TTREECMP_VERDICT[*]}" == 'alike alike  ' ]]; then bad=$bad0; fi
AZ=(1 1 2 2) MAX=2
al ',,,' f a b c d / f g e/f nothere
AZ=() MAX=0
al 'alias,alike' f f a / f g
MAX=-1
al 'alias,' f f a / f g
MAX=20000
done_ "-a counts the pairs of all groups together; a copy that is its source is alias even where nobody looks at the pairs"
# (46 of one size, 1035 pairs, some 17 calls: of them only the 3rd and the 45th, and the last two, are one file)
AI=() BI=() want=''
for (( j = 0; j < 46; j++ )); do AI+=("a$j") BI+=("none$j"); done
BI[2]=f BI[43]=e/f BI[44]=./e/f BI[45]=./f
for (( j = 0; j < 46; j++ )); do case $j in 2|43|44|45) want+=,alias ;; *) want+=, ;; esac; done
al "${want#,}" f "${AI[@]}" / "${BI[@]}"
# (127: 8001 pairs, 125 calls of 64 and the last pair alone in one more)
AI=() BI=() want=''
for (( j = 0; j < 127; j++ )); do AI+=("a$j") BI+=("none$j"); if (( j < 125 )); then want+=,; else want+=,alias; fi; done
BI[125]=f BI[126]=./f
al "${want#,}" f "${AI[@]}" / "${BI[@]}"
done_ "every pair of a big group is looked at, over many calls, the last one too"
# (folders: grouped by how many entries and bytes they have; what a caller has in M_z of a folder is no byte)
fold() {   # Z0 Z1 F0 F1 - items 0 and 1 the copies e and ./e, a folder q (Z its M_z) and a file (F its size) in each
    A_r=(a0 a1) B_r=(e ./e) A_x=('' '') A_i=(0 0 0 1 1 1) A_p=('' q r '' q r) A_k=(d d f d d f) A_z=('' "$1" "$3" '' "$2" "$4")
    B_x=("${A_x[@]}") B_i=("${A_i[@]}") B_p=("${A_p[@]}") B_k=("${A_k[@]}") B_z=("${A_z[@]}")
    ttreecmp.compare -a "$MAX" A B - || bad+=" {rc $?}"
    local IFS=,
    if [[ "${TTREECMP_VERDICT[*]}" != "$5" ]]; then bad+=" {fold $*: [${TTREECMP_VERDICT[*]}]}"; fi
}
fold '' '' 5 5 alias,alias
fold 1 2 5 5 alias,alias
MAX=0
fold '' '' 5 5 alike,alike
fold '' '' 5 6 ,
MAX=20000
done_ "two copies that are one folder: told by their entries and bytes, then by the folder"
if (( LNK )); then
    al alias l l / l
    al alias l l / ./l
    al alias l "$T/w/l" / l
    al alias l l / "$T/w/l"
    al '' l l / e/l
    al '' l l / f
    al '' l f / l
    al '' l l / l2
    al '' l dang / dang2
    al 'alias,alias' l e/l e/dang / l l2
    al 'alias,alias' l e/l e/dang / dang dang2
    al '' l e/l / l
    al alias l dang / ./dang
    al '' l dang / e/dang
    al 'alias,alias' l e/l e/./l / l ./l
    al ',' l e/l e/dang / l dang
    al 'alias,alias' l e/dang e/./dang / dang ./dang
    al ',' l l dang / e/l e/dang
    done_ "links: the source's by their folder and name, never by what they lead to; two copies in one folder by that too; with no folder in the path the current one"
else kt_test_start "links by relative paths"; kt_test_pass "SKIP: ENV no symbolic links here"; fi
cd "$TMP/cwd" || exit 1
rm -rf -- "${T:?}/w"
tj_nostage
tj_untouched
