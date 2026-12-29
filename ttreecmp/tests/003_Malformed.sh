#!/usr/bin/env bash
# Malformed - a call that cannot mean anything: rc 2, RESULT '', REPLY kept, nothing printed; M empty
# and the arrays of the compare empty, never an older answer. Names that cannot be; ITEMS that is no
# list or holds what is no item; M's arrays that cannot be written as they are; and what is in a
# manifest or a P a caller filled itself: every fault alone, in A and in B.
# FM_TTREECMP_FILE=FILE: that copy of the unit (tc_testlib.sh).

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/tc_testlib.sh"
tc_init "$0" "$@"

tc_tree "$T/s" f:a/x=1 f:b=333
SRC=("$T/s/a" "$T/s/b")
stale() { A_r=(/old) A_x=('') A_i=(0) A_p=('') A_k=(f) A_z=(1); }
OK__r=(/tc-no/a) OK__x=('') OK__i=(0) OK__p=('') OK__k=(f) OK__z=(1)
# cmp2 CALL... - ttreecmp.compare CALL is rc 2, the arrays of the last compare (one with an answer) emptied
ON_r=(/tc-no/a /tc-no/b) ON_x=('' '') ON_i=(0 0 1) ON_p=('' x '') ON_k=(d f f) ON_z=('' 1 1)
OO_r=(/tc-no/c /tc-no/d) OO_x=('' '') OO_i=(0 0 1) OO_p=('' x '') OO_k=(d f f) OO_z=('' 1 2)
cmp2() { ttreecmp.compare ON OO -; row 2 '' ttreecmp.compare "$@"; nothing "$*"; }
rd2() { stale; row 2 '' ttreecmp.read "$@"; }

ttreecmp.compare ON OO -
ok "(the older answer: every array of the last compare has something in it)" '[[ -n ${TTREECMP_VERDICT[1]} && ${#TTREECMP_EXTRA[@]} == 2 && ${#TTREECMP_FILES[@]} == 1 && ${#TTREECMP_FOLDERS[@]} == 1 && ${#TTREECMP_DIFF_ITEM[@]}${#TTREECMP_DIFF_PATH[@]}${#TTREECMP_DIFF_KIND[@]} == 111 ]]'
t_job
n0=${#__TJ_O[@]}
# ---- names ------------------------------------------------------------------------------
# (M is six names, M_r ...: `__TC` would be the unit's own __TC_r)
BADN=('' 1x 'a b' 'a-b' 'a[0]' '-x' 'x;y' $'a\nb' 'é' __tc __tc_x __tcw_ar __TC __TC_X TTREECMP TTREECMP_A __tj __tj_x __TJ __TJ_X TJOB TJOB_X __kk __kkx RESULT REPLY IFS)
for m in "${BADN[@]}"; do rd2 SRC "$m"; done
rd2 SRC
rd2
stale; row 2 '' ttreecmp.read SRC A more; empty A
done_ "read: a name of M that cannot be, none, a word too many"
for m in "${BADN[@]}"; do
    rd2 "$m" A; empty A
    cmp2 "$m" OK_ -; cmp2 OK_ "$m" -; cmp2 OK_ OK_ "$m"
done
done_ "read, compare: the same names of ITEMS, A, B and P"
for m in __TCx TTREECMPx TJOBx __TJx RESULTx IFS_ _ tc; do
    declare -a "${m}=(/tc-no/i)" "${m}_r=(x)"
    row 0 3 ttreecmp.read SRC "$m"
done
done_ "names that only begin like the unit's are the caller's"
unset nothere
str=text; declare -A AA=() AK=([0]=/a) ; HOLE=([0]="$T/s/a" [2]="$T/s/b") TAIL=([1]="$T/s/a")
for m in nothere str AK AA HOLE TAIL; do rd2 "$m" A; empty A; done
empty=''; rd2 empty A; empty A
done_ "read: ITEMS that is not there, no array, an associative one, one with a hole; M empty"
for i in 'rel/x' '' . .. './x' "$T/s/" "$T/s/a/" / // 'C:' '~/x' '-x'; do IT=("$i"); rd2 IT A; empty A; done
IT=("$T/s/a" "$T/s/b" "$T/s/a"); rd2 IT A; empty A
IT=("$T/s/a" "$T/s"); rd2 IT A; empty A
IT=("$T/s" "$T/s/a/x"); rd2 IT A; empty A
IT=("$T/s/a" "$T/s/b/"); rd2 IT A; empty A
if (( ${#__TJ_O[@]} < n0 )); then bad+=' {batches}'; fi
done_ "read: an item that is not absolute, ends in /, is there twice or lies in another (one bad among good ones too); M empty"

# ---- M's arrays that cannot be written ------------------------------------------------------
for k in r x i p k z; do
    (
        # shellcheck disable=SC2034
        stale; unset "A_$k"; declare -A "A_$k=([q]=old)"
        row 2 '' ttreecmp.read SRC A
        if [[ -n $(eval "printf %s \"\${A_$k[*]}\"") ]]; then bad+=' {not emptied}'; fi
        for a in i l u; do unset "A_$k"; declare "-$a" "A_$k"; row 2 '' ttreecmp.read SRC A; done
        # (under set -u a word given to a `declare -i` is the name of a variable that is not there)
        set -u
        unset "A_$k"; declare -i "A_$k"; row 2 '' ttreecmp.read SRC A
        printf %s "$bad END"
    ) > "$TMP/sub" 2>&1
    if [[ $(<"$TMP/sub") != ' END' ]]; then bad+=" {A_$k: $(<"$TMP/sub")}"; fi
    (
        stale; readonly "A_$k"
        row 2 '' ttreecmp.read SRC A
        row 2 '' ttreecmp.read SRC A
        for j in r x i p k z; do if [[ $j != "$k" ]]; then declare -n v=A_$j; if (( ${#v[@]} )); then bad+=" {A_$j kept}"; fi; unset -n v; fi; done
        printf %s "$bad END"
    ) > "$TMP/sub" 2>&1
    if [[ $(<"$TMP/sub") != ' END' ]]; then bad+=" {readonly A_$k: $(<"$TMP/sub")}"; fi
done
done_ "read: one of M's arrays is associative, declare -i -l -u (it would change a path), readonly: rc 2 - the caller goes on -, the others empty"
unset -v ML_r ML_i
inner() { local -a ML_r=(old) ML_x ML_i ML_p ML_k ML_z; row 0 3 ttreecmp.read SRC ML; IN="${ML_r[*]}|${#ML_i[@]}"; }
inner
if [[ $IN != "${SRC[*]}|3" || -n ${ML_r+x}${ML_i+x} ]]; then bad+=" {[$IN]}"; fi
scalar=1; A_r=text; unset A_x; row 0 3 ttreecmp.read SRC A
if [[ ${A_x[*]-} != ' ' ]]; then bad+=" {A_x [${A_x[*]-}]}"; fi
done_ "read into a function's own arrays, into names that are not there yet, over a plain variable"
tj_end

# ---- the shape of a manifest ------------------------------------------------------------------
# M: item 0 a folder with a file x and a folder d/e with a file, item 1 a file, item 2 is gone
mk() {
    unset -v "$1_r" "$1_x" "$1_i" "$1_p" "$1_k" "$1_z"
    local -n r=${1}_r x=${1}_x i=${1}_i p=${1}_p k=${1}_k z=${1}_z
    r=(/tc-no/"$1"/a /tc-no/"$1"/b /tc-no/"$1"/c) x=('' '' gone)
    i=(0 0 0 0 0 1) p=('' x d d/e d/e/f '') k=(d f d d f f) z=('' 12 '' '' 0 7)
}
mk MA; mk MB
row 0 2 ttreecmp.compare MA MB -
if [[ "${TTREECMP_VERDICT[*]}" != '  gone' || ${#TTREECMP_FILES[@]} != 3 || "${TTREECMP_FOLDERS[*]}" != '/tc-no/MA/a/d/e /tc-no/MA/a/d /tc-no/MA/a' ]]; then bad+=" {[${TTREECMP_VERDICT[*]}] [${TTREECMP_FILES[*]}] [${TTREECMP_FOLDERS[*]}]}"; fi
done_ "arrays a caller filled itself: compared without a job"
PATH0=$PATH; PATH=''; ttreecmp.compare MA MB -; rc=$? n=$RESULT; PATH=$PATH0
ok "… with an empty PATH: the same" '[[ $rc == 0 && $n == 2 ]]' "$rc $n"

# each fault, in A then in B: FAULT is eval'd with M the manifest's name
both() {
    local m
    for m in MA MB; do mk MA; mk MB; eval "${1//M_/${m}_}"; cmp2 MA MB -; if [[ $bad == *'rc 0'* ]]; then bad+=" <= $m: $1"; fi; done
    mk MA; mk MB
}
for k in r x i p k z; do
    both "unset M_$k"
    both "unset M_$k; M_$k=text"
    both "unset M_$k; declare -gA M_$k=([0]=1)"
    both "unset M_$k; declare -gA M_$k=([0]=1 [1]=1 [2]=1 [3]=1 [4]=1 [5]=1)"
    unset MA_$k MB_$k
    both "unset 'M_$k[1]'"
    both "unset 'M_$k[0]'"
    both "unset 'M_$k[-1]'; M_$k[20]=1"
    both "unset 'M_$k[-1]'"
    both "M_$k+=(x)"
done
done_ "compare: an array of A or B that is not there, is no indexed array, has a hole, is longer or shorter than its fellows"
# (one item, one entry: a plain variable of one character looks like a list of one)
for k in r x i p k z; do
    for m in r x i p k z; do unset "S_$m"; done
    S_r=(/) S_x=('') S_i=(0) S_p=('') S_k=(f) S_z=(1)
    row 0 0 ttreecmp.compare S S -
    v=''; case $k in r) v=/ ;; i) v=0 ;; k) v=f ;; z) v=1 ;; esac
    unset "S_$k"; declare "S_$k=$v"
    cmp2 S MB -; cmp2 S S -
done
Q_i=0; Q_p=(.); cmp2 MA MB Q
unset Q_i Q_p; Q_i=(0); Q_p=.; cmp2 MA MB Q
unset Q_i Q_p
done_ "compare: a plain variable of one character where a list of one is meant"
(
    set -u
    unset nothere; E=() F_i=() F_p=()
    t_job
    row 0 0 ttreecmp.read E A
    row 2 '' ttreecmp.read nothere A
    tj_end
    row 0 0 ttreecmp.compare A A -
    row 0 0 ttreecmp.compare A A F
    row 0 0 ttreecmp.compare MA MB F
    row 2 '' ttreecmp.compare MA nothere -
    row 2 '' ttreecmp.compare MA MB nothere
    row 2 '' ttreecmp.why
    printf %s "$bad END"
) > "$TMP/sub" 2>&1
if [[ $(<"$TMP/sub") != ' END' ]]; then bad+=" {$(<"$TMP/sub")}"; fi
done_ "under set -u: empty lists are lists, names that are not there rc 2, no unbound variable"
mk MA; mk MB; MA_r+=(/tc-no/A/d) MA_x+=('')
cmp2 MA MB -; cmp2 MB MA -
done_ "compare: A and B with other numbers of items"
for i in '' x 3 9 -1 00 01 +1 ' 1' '1 ' 1.0 0x1 '1+1' 'MA_i[0]' 1234567890 18446744073709551616; do both "M_i[4]='$i'"; done
done_ "compare: an item number that is no plain number or out of range"
for p in /x x/ a//b . .. ./x x/. ../x x/.. a/../b a/./b / //; do both "M_p[4]='$p'"; done
done_ "compare: a path that is not in normal form"
for k in '' ff 'd ' é; do both "M_k[4]='$k'"; done
done_ "compare: a kind that is not one character"
both "M_p[4]=x"
both "M_p[4]=''"
both "M_i[5]=0"
both "M_i[5]=0 M_p[5]=d/e/f"
done_ "compare: an entry twice in an item"
both "M_r[2]=''"
for x in x Gone 'gone ' 'gone error' copy-error alias missing=1 ' '; do both "M_x[2]='$x'"; done
done_ "compare: an item's path that is '', a word in M_x that is none of its words"

# ---- P -----------------------------------------------------------------------------------------
mk MA; mk MB
badp() { eval "$1"; cmp2 MA MB Q; }
for q in 'unset Q_i' 'unset Q_p' 'Q_i=x' 'unset Q_i; declare -gA Q_i=([0]=0)' 'unset Q_i; Q_i=(0 1)' 'Q_p=(. .)' 'Q_i=([1]=0)' 'Q_i=([1]=0) Q_p=([1]=.)' 'Q_i=(0 1) Q_p=([0]=. [2]=.)'; do
    unset Q_i Q_p; Q_i=(0) Q_p=(.); badp "$q"
done
unset Q_i Q_p
for i in 3 -1 00 x '' '0 ' 1+1 1234567890; do Q_i=(0 "$i") Q_p=(. .); badp :; done
for p in '' /x x/ a//b .. ./x x/. ../x a/../b; do Q_i=(0 0) Q_p=(x "$p"); badp :; done
cmp2 MA MB
cmp2 MA MB ''
cmp2 MA MB - -
cmp2 MA
cmp2
cmp2 - MB -
cmp2 MA - -
done_ "compare: a P that is not whole and dense, an item number or a path that cannot be; no P, an empty name, a word too many, - for A or B"
Q_i=(0 0) Q_p=(. .)
row 0 1 ttreecmp.compare MA MB Q
Q_i=() Q_p=()
row 0 0 ttreecmp.compare MA MB Q
if [[ "${TTREECMP_VERDICT[*]}" != 'kept=2 kept=1 gone' ]]; then bad+=" {[${TTREECMP_VERDICT[*]}]}"; fi
row 0 2 ttreecmp.compare MA MA -
done_ "… a path placed twice is one; an empty P places nothing; A against itself is no malformed call"
bad=''
for x in '' x 1x +1 01 - -- -01 --1 1.5 '1 ' 1234567890123456789; do cmp2 -a "$x" MA MB -; done
cmp2 -a
cmp2 -a 1
cmp2 -a 1 -a 1 MA MB -
cmp2 MA MB - -a 1
row 0 2 ttreecmp.compare -a 123456789012345678 MA MB -
row 0 2 ttreecmp.compare -a -123456789012345678 MA MB -
done_ "compare -a: no number, none, twice, at the end; a long one"

# ---- doubts that are no malformed call: not complete ----------------------------------------------
# verd WANT EDIT - the verdicts, FILES' count and the class of what differs, after EDIT
verd() { mk MA; mk MB; eval "$2"; ttreecmp.compare MA MB - || bad+=" {$2: rc $?}"; local v="${TTREECMP_VERDICT[0]}|${#TTREECMP_FILES[@]}|${TTREECMP_DIFF_KIND[*]}"; if [[ $v != "$1" ]]; then bad+=" {$2: [$v], not [$1]}"; fi; }
for z in '?' '' x -1 +12 012 '12 ' 1e3 12a 0x12 99999999999999999999; do
    verd 'size=1|1|u' "MA_z[1]='$z'"
    verd 'size=1|1|u' "MB_z[1]='$z'"
    verd 'size=1|1|u' "MA_z[1]='$z' MB_z[1]='$z'"
done
verd 'size=1|1|s' "MA_z[1]=13"
verd '|3|' "MA_z[0]=77 MB_z[2]=x"
done_ "a size that is no plain number is not known: never equal, not to itself either (class u); a folder's is not looked at"
for k in - '?' U o; do verd 'kind=1|1|k' "MA_k[1]='$k' MB_k[1]='$k'"; done
for k in p s b c D l F; do verd '|3|' "MA_k[1]='$k' MB_k[1]='$k'"; done
verd 'kind=1|1|k' 'MA_k[1]=F'
verd 'kind=1|1|k' 'MB_k[1]=D'
verd 'kind=1|1|k' 'MB_k[1]=" "'
done_ "a kind nobody knows (- ? U o) is never equal; any other one is to itself, letter by letter"
verd 'gone|1|x' "MA_i=(0 0 0 0 1) MA_p=(x d d/e d/e/f '') MA_k=(f d d f f) MA_z=(12 '' '' 0 7)"
verd 'missing=1|1|m' "MB_i=(0 0 0 0 1) MB_p=(x d d/e d/e/f '') MB_k=(f d d f f) MB_z=(12 '' '' 0 7)"
done_ "an item with no flag and no entry of its own is not there: gone; a copy without one lacks it"
verd 'copy-gone|1|' 'MB_x[0]=gone'
verd 'copy-error|1|' 'MB_x[0]=error'
verd 'copy-unreadable|1|' 'MB_x[0]=unreadable'
verd 'error|1|' 'MA_x[0]=error'
verd 'gone|1|' 'MA_x[0]=gone'
done_ "a flag on either side keeps the item: a copy that is gone and has entries too"

# ---- nothing of the caller's changed ----------------------------------------------------------------
mk MA; mk MB
MA_z[1]='?' Q_i=(0) Q_p=(.)
v0=$(declare -p MA_r MA_x MA_i MA_p MA_k MA_z MB_r MB_x MB_i MB_p MB_k MB_z Q_i Q_p)
ttreecmp.compare MA MB Q; ttreecmp.compare MA MB -
v1=$(declare -p MA_r MA_x MA_i MA_p MA_k MA_z MB_r MB_x MB_i MB_p MB_k MB_z Q_i Q_p)
ok "compare changes nothing of A, B, P" '[[ $v0 == "$v1" ]]'
readonly MA_r MA_x MA_i MA_p MA_k MA_z MB_r MB_x MB_i MB_p MB_k MB_z Q_i Q_p
row 0 0 ttreecmp.compare MA MB Q
done_ "… they can be readonly"

tj_nostage
tj_untouched
