#!/usr/bin/env bash
# Names - items and paths below them with every odd name this file system keeps (tc_odd: a leading -,
# an LF, a CR, `*` `[` `]` `@`, `$(touch pwned)`, bytes that are no UTF-8 …), read by both ways
# (find -printf; -print0, bash's tests and stat) and compared: each file of a whole copy once in the
# answers as it is on the disk, each fault at its own path; nothing of a name run. The same answers
# under the caller's nullglob, nocasematch, noclobber, dotglob and extglob, odd IFS, set -eu, a readonly
# LC_ALL. And a manifest a caller filled itself with names no file system here would keep.
# FM_TTREECMP_FILE=FILE: that copy of the unit (tc_testlib.sh).

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/tc_testlib.sh"
tc_init "$0" "$@"

# ---- the trees: src/N a file each, src2/d/N files, src2/N/in a file in a folder of that name -------
tc_odd "$T/src/one"
tc_odd "$T/src/two/d"
NAMES=("${ODD[@]}")
for n in "${NAMES[@]}"; do mkdir -p -- "$T/src/two/$n" && printf 'in' > "$T/src/two/$n/in"; done
(( ${#NAMES[@]} >= 10 )) || { echo "too few odd names" >&2; exit 1; }
mkdir -p "$T/dst"
cp -R -P -p "$T/src/one" "$T/src/two" "$T/dst/" || exit 1
N=${#NAMES[@]}
# CN[k] - NAMES[k] as the C locale sees it: that is how it is in a manifest and in FILES (another word only on
# Cygwin and MSYS2, for bytes that are no UTF-8)
CN=()
cnames() {
    local LC_ALL=C e k
    local -a l
    tj_gl; l=("$T/src/two/d"/*); tj_gl_off
    for (( k = 0; k < N; k++ )); do
        CN[k]=${NAMES[k]}
        for e in "${l[@]}"; do if [[ $e -ef $T/src/two/d/${NAMES[k]} ]]; then CN[k]=${e##*/}; break; fi; done
    done
}
cnames
SRC=() DST=() P_i=() P_p=()
for (( k = 0; k < N; k++ )); do SRC+=("$T/src/one/${NAMES[k]}") DST+=("$T/dst/one/${NAMES[k]}"); P_i+=("$k") P_p+=(.); done
SRC+=("$T/src/two") DST+=("$T/dst/two")
for n in "${CN[@]}"; do P_i+=("$N" "$N") P_p+=("d/$n" "$n"); done
# (what a whole copy answers: every file, every folder, by bash's own hand)
WF=("${SRC[@]:0:N}") WD=("$T/src/two" "$T/src/two/d")
for n in "${CN[@]}"; do WF+=("$T/src/two/d/$n" "$T/src/two/$n/in"); WD+=("$T/src/two/$n"); done
# same A B - rc 0: the arrays hold the same strings, in any order
same() {
    local -n a=$1 b=$2
    local -A h=()
    local x
    if (( ${#a[@]} != ${#b[@]} )); then return 1; fi
    for x in "${b[@]}"; do h[k$x]=1; done
    for x in "${a[@]}"; do if [[ -z ${h[k$x]-} ]]; then return 1; fi; h[k$x]=''; done
}
# trip JPV - read, read, compare: OUT all the answers; rc 0: each call's was 0
trip() {
    local r1=0 r2=0 r3=0 n1 n2 n3
    __TC_JPV=$1 __TC_JSF=''
    t_job || return 9
    tc_read SRC MA || r1=$?
    n1=$RESULT
    tc_read DST MB || r2=$?
    n2=$RESULT
    ttreecmp.compare MA MB P || r3=$?
    n3=$RESULT
    tj_end
    # (not by declare -p or %q: how they write a name goes by the locale)
    local v IFS=$'\x02'
    OUT="$r1$r2$r3 $n1 $n2 $n3"
    for v in MA_x MA_i MA_p MA_k MA_z MB_x MB_i MB_p MB_k MB_z TTREECMP_VERDICT TTREECMP_EXTRA TTREECMP_FILES TTREECMP_FOLDERS TTREECMP_DIFF_ITEM TTREECMP_DIFF_PATH TTREECMP_DIFF_KIND; do
        local -n a=$v
        OUT+=$'\n'"$v ${#a[@]} ${a[*]}"
        unset -n a
    done
    (( ! (r1 + r2 + r3) ))
}
WAYS=(0); if (( JPF0 )); then WAYS=(1 0); fi
for pf in "${WAYS[@]}"; do
    w='find -printf'; (( pf )) || w='-print0, tests, stat'
    rc=0; trip $pf || rc=$?
    if [[ "${TTREECMP_VERDICT[*]}" != *[!\ ]* ]]; then w2=1; else w2=0; fi
    ok "($w) $N items of odd names and a folder of them, a whole copy: every item complete, FILES and FOLDERS just what is there" \
        '[[ $rc == 0 && $w2 == 1 && ${#TTREECMP_VERDICT[@]} == $(( N + 1 )) && ${#TTREECMP_DIFF_ITEM[@]} == 0 ]] && same TTREECMP_FILES WF && same TTREECMP_FOLDERS WD && bottomup TTREECMP_FOLDERS' "$rc [${TTREECMP_VERDICT[*]}] ${#TTREECMP_FILES[@]} ${#TTREECMP_FOLDERS[@]}"
done

# ---- one fault at each name ---------------------------------------------------------------------
# (even names: the copy's file in the folder is longer; odd ones: it is gone; and the item's own copy
# is longer for every third)
WI=() WP=() WK=() WV=()
for (( k = 0; k < N; k++ )); do
    n=${NAMES[k]} WV[k]=''
    if (( k % 3 == 0 )); then printf more >> "$T/dst/one/$n"; WI+=("$k") WP+=('') WK+=(s) WV[k]=size=1; fi
done
for (( k = 0; k < N; k++ )); do
    n=${NAMES[k]}
    if (( k % 2 )); then rm -f -- "$T/dst/two/d/$n"; WK+=(m); else printf more >> "$T/dst/two/d/$n"; WK+=(s); fi
    WI+=("$N") WP+=("d/${CN[k]}")
done
WV[N]="missing=$(( N / 2 )) size=$(( N - N / 2 ))"
WX=() GX=()
for k in "${!WI[@]}"; do WX+=("${WI[k]} ${WK[k]} ${WP[k]}"); done
declare -A PLAIN=()
for pf in "${WAYS[@]}"; do
    w='find -printf'; (( pf )) || w='-print0, tests, stat'
    rc=0; trip $pf || rc=$?
    PLAIN[$pf]=$OUT
    GX=(); for k in "${!TTREECMP_DIFF_ITEM[@]}"; do GX+=("${TTREECMP_DIFF_ITEM[k]} ${TTREECMP_DIFF_KIND[k]} ${TTREECMP_DIFF_PATH[k]}"); done
    bad=''
    for (( k = 0; k <= N; k++ )); do if [[ ${TTREECMP_VERDICT[k]} != "${WV[k]}" ]]; then bad+=" {$k [${TTREECMP_VERDICT[k]}], not [${WV[k]}]}"; fi; done
    if ! same GX WX; then bad+=" {differ: ${GX[*]@Q}}"; fi
    WF=(); for (( k = 0; k < N; k++ )); do if (( k % 3 )); then WF+=("${SRC[k]}"); fi; done
    if ! same TTREECMP_FILES WF; then bad+=" {files: ${TTREECMP_FILES[*]@Q}}"; fi
    if (( ${#TTREECMP_FOLDERS[@]} )); then bad+=' {folders}'; fi
    done_ "($w) a file longer or gone at each odd name: the verdicts, each difference at its own path and class, no other file in FILES"
done

# ---- the same under the caller's options --------------------------------------------------------
# under NAME CODE - trip in a subshell after CODE, against the plain answers
under() {
    local pf r
    for pf in "${WAYS[@]}"; do
        ( eval "$2"; r=0; trip $pf || r=$?; if [[ $r == 0 && $OUT == "${PLAIN[$pf]}" ]]; then printf same; else printf '%s' "rc $r $OUT"; fi ) > "$TMP/under" 2>"$TMP/under.err"
        if [[ $(<"$TMP/under") != same || -s $TMP/under.err ]]; then bad+=" {$1, way $pf: $(head -c 300 "$TMP/under") $(head -c 300 "$TMP/under.err")}"; fi
    done
    done_ "the same answers under $1"
}
under 'nullglob, nocasematch, extglob, dotglob' 'shopt -s nullglob nocasematch extglob dotglob'
under 'failglob, nocaseglob' 'shopt -s failglob nocaseglob'
under 'noclobber, noglob' 'set -Cf'
under 'set -eu' 'set -eu'
under 'set -eu -o pipefail with an ERR trap (set -E) that ends the shell' 'set -Eeuo pipefail; trap "echo ERR; exit 9" ERR'
under 'an odd IFS (a letter, a digit, /, no blank)' "IFS=\$'a1/d\\n'"
under 'an empty IFS' "IFS=''"
under 'IFS unset' 'unset IFS'
under 'a readonly LC_ALL=C' 'export LC_ALL=C; readonly LC_ALL'
if [[ -n $U8 && $OSTYPE != cygwin* && $OSTYPE != msys* ]]; then under "a readonly LC_ALL=$U8" "export LC_ALL=$U8; readonly LC_ALL"; fi
ok "nothing of a name was run" '[[ ! -e $TMP/cwd/pwned && ! -e $T/pwned ]]'

# ---- a caller's own manifest --------------------------------------------------------------------
# (no file is there: names no file system here would keep; item numbers and paths that look like
# keys of one another)
OWN=($'a\nb' $'\n' '-n' '-- x' '*' '?' '[' ']' '[@]' '@' 'a]' '$(touch pwned)' '`touch pwned`' '${x[$(touch pwned)]}' $'\xff\xfe' $'\xc3' ' ' '  x ' '0/x' '1/0' "'" '"' '\' 'a\' '\n' '~' '~root' '#' '%s' 'a=b' $'\e[2J' $'\x01' '...' '.x' 'x.' 'k' 'K' 'é' 'É')
# (a CR written in `(…)` itself is lost on the Windows runtimes)
CR=$'\r'; OWN+=("$CR" "x$CR" "$CR$CR")
mkown() {
    local -n r=${1}_r x=${1}_x i=${1}_i p=${1}_p k=${1}_k z=${1}_z
    local n
    r=("$2 [0]" "$2"$'\n[1]') x=('' '') i=(0 1) p=('' '') k=(d d) z=('' '')
    for n in "${OWN[@]}"; do i+=(0 1 1) p+=("$n" "$n" "$n/$n") k+=(f d f) z+=(5 '' 7); done
}
mkown A /tc-no/src; mkown B /tc-no/dst
bad=''
row 0 2 ttreecmp.compare A B -
if [[ "${TTREECMP_VERDICT[*]}" != ' ' || ${#TTREECMP_FILES[@]} != $(( 2 * ${#OWN[@]} )) || ${#TTREECMP_FOLDERS[@]} != $(( ${#OWN[@]} + 2 )) || ${TTREECMP_FILES[2]} != $'/tc-no/src [0]/\n' ]]; then bad+=" {[${TTREECMP_VERDICT[*]}] ${#TTREECMP_FILES[@]} ${#TTREECMP_FOLDERS[@]} ${TTREECMP_FILES[2]@Q}}"; fi
done_ "a caller's manifest of ${#OWN[@]} names that are hostile: a whole copy"
for (( j = 0; j < ${#OWN[@]}; j++ )); do
    mkown B /tc-no/dst
    B_z[2 + 3 * j]=6 B_p[4 + 3 * j]="${OWN[j]}/other"
    PP_i=(0 1) PP_p=(. "${OWN[j]}")
    row 0 0 ttreecmp.compare A B PP
    v="${TTREECMP_VERDICT[0]}|${TTREECMP_VERDICT[1]}|${TTREECMP_EXTRA[*]}|${TTREECMP_DIFF_KIND[*]}|${TTREECMP_DIFF_PATH[*]}"
    if [[ $v != "size=1|missing=1 kept=$(( ${#OWN[@]} - 1 ))|0 1|s m x|${OWN[j]} ${OWN[j]}/${OWN[j]} ${OWN[j]}/other" ]]; then bad+=" {${OWN[j]@Q}: ${v@Q}}"; fi
done
done_ "… for each name: another size, one missing, one extra, the folder of that name alone placed"
( shopt -s nocasematch nullglob; IFS=0; mkown B /tc-no/dst; B_z[2]=6; ttreecmp.compare A B - && printf '%s|' "$RESULT" "${TTREECMP_VERDICT[@]}" ) > "$TMP/own"
ok "… under nocasematch, nullglob and IFS=0 (k and K, é and É are two)" '[[ $(<"$TMP/own") == "1|size=1||" ]]' "$(<"$TMP/own")"
A_r=(rel) A_x=('') A_i=(0) A_p=('') A_k=(f) A_z=(1); B_r=(rel2) B_x=('') B_i=(0) B_p=('') B_k=(f) B_z=(1)
bad=''; row 0 1 ttreecmp.compare A B -
if [[ ${TTREECMP_FILES[*]} != rel ]]; then bad+=" {${TTREECMP_FILES[*]}}"; fi
done_ "an item's path (M_r) may be a relative one"
ok "nothing of a name was run (2)" '[[ ! -e $TMP/cwd/pwned && ! -e $T/pwned ]]'

rm -rf -- "${T:?}/src" "${T:?}/dst"
tj_nostage
tj_untouched
