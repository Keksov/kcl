#!/usr/bin/env bash
# 035_ViewDiff.sh - fv.fm._view (whole arrays, names carried through the sort)
# against the loops it replaced, kept below VERBATIM as the reference (only
# their three names changed): _ord, _dn, _mk (indices too), _marks, MCN, MSZ,
# FOC, TOP and RESULT must be equal. In this shell (fm_init loads the unit),
# on injected listings:
#   * every sort x reversed x folders first x dot names hidden, with the
#     sparse sort and with the external one (SZT 0), no marks, marks (shown,
#     hidden, gone, `..`, one kept with the value ''), the focus on a name
#     that is there, hidden, gone, '', two names joined by a `/`;
#   * listings: names with every byte a name may hold, globs, quotes, `&`,
#     backslashes, blanks, invalid UTF-8; the same without control
#     characters (the external sort then carries the names); files only;
#     folders only; links to a folder, a file, nothing; a root (no `..`); one
#     row, none; keys that are huge, negative, '', 0x1, 007, -0, code; keys of
#     as many digits as the sparse sort takes and of one more, both signs;
#   * random listings (a fixed seed), also with no `sort` on PATH;
#   * a caller's IFS, nocasematch, nullglob, set -eu, a readonly LC_ALL (then
#     the C locale is not set: the same rows for every odd name in UTF-8);
#   * a `sort` that writes CR LF;
#   * fv.fm._read stopped after any count of entries: those names are kept.

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fm_testlib.sh"
fm_init "$(basename "$0" .sh)" "$@"

TMP=$FVW_TMP

# ---- the reference: the three bodies before stage 23's speed step ----------------
ref._view() {
    local __fvm_p=__FMFV_$1 __fvm_i __fvm_k __fvm_up=${__FV_FM_UP[$1]-} __fvm_s=${__FV_FM_SORT[$1]-}
    local -n __fvm_nm=${__fvm_p}_name __fvm_kd=${__fvm_p}_kind __fvm_or=${__fvm_p}_ord __fvm_dn=${__fvm_p}_dn \
        __fvm_mk=${__fvm_p}_mk __fvm_ma=${__fvm_p}_marks __fvm_ld=${__fvm_p}_ld
    local -a __fvm_c=() __fvm_r=()
    local -A __fvm_m2=()
    local __fvm_n=${__fvm_up:-${#__fvm_nm[@]}} __fvm_f=${__FV_FM_FOC[$1]-} __fvm_t=${__FV_FM_TOP[$1]-} __fvm_fn __fvm_nf=-1
    if [[ -z $__fvm_f || $__fvm_f == *[!0-9]* || ${#__fvm_f} -gt 9 ]]; then __fvm_f=0; fi
    if [[ -z $__fvm_t || $__fvm_t == *[!0-9]* || ${#__fvm_t} -gt 9 ]]; then __fvm_t=$__fvm_f; fi
    __fvm_f=$(( 10#$__fvm_f )) __fvm_t=$(( 10#$__fvm_t ))
    __fvm_fn=${2-${__fvm_dn[__fvm_f]-}}
    for (( __fvm_i = 0; __fvm_i < __fvm_n; __fvm_i++ )); do
        if [ "${__FV_FM_HID[$1]-}" = 0 ] && [[ ${__fvm_nm[__fvm_i]} == .* ]]; then continue; fi
        __fvm_c+=("$__fvm_i")
    done
    if [ "$__fvm_s" = ext ]; then fv.fm._ext
    elif [ "$__fvm_s" = size ]; then ref._byKey "${__fvm_p}_size"
    elif [ "$__fvm_s" = mtime ]; then ref._byKey "${__fvm_p}_mtime"; fi
    if [ "${__FV_FM_REV[$1]-}" = 1 ]; then
        for (( __fvm_i = ${#__fvm_c[@]} - 1; __fvm_i >= 0; __fvm_i-- )); do __fvm_r+=("${__fvm_c[__fvm_i]}"); done
        __fvm_c=(${__fvm_r[@]+"${__fvm_r[@]}"}) __fvm_r=()
    fi
    __fvm_or=()
    if [[ -n $__fvm_up ]]; then __fvm_or=("$__fvm_up"); fi
    if [ "${__FV_FM_DF[$1]-}" = 0 ]; then __fvm_or+=(${__fvm_c[@]+"${__fvm_c[@]}"})
    else
        for __fvm_i in ${__fvm_c[@]+"${__fvm_c[@]}"}; do
            if [ "${__fvm_kd[__fvm_i]-}" = d ] || [ "${__fvm_ld[__fvm_i]-}" = 1 ]; then __fvm_or+=("$__fvm_i"); else __fvm_r+=("$__fvm_i"); fi
        done
        __fvm_or+=(${__fvm_r[@]+"${__fvm_r[@]}"})
    fi
    __fvm_dn=() __fvm_mk=()
    __FV_FM_MCN[$1]=0 __FV_FM_MSZ[$1]=0
    for (( __fvm_k = 0; __fvm_k < ${#__fvm_or[@]}; __fvm_k++ )); do
        __fvm_i=${__fvm_or[__fvm_k]}
        __fvm_dn[__fvm_k]=${__fvm_nm[__fvm_i]}
        if (( __fvm_nf < 0 )) && [ "${__fvm_nm[__fvm_i]}" = "$__fvm_fn" ]; then __fvm_nf=$__fvm_k; fi
        if [ "${__fvm_ma["${__fvm_nm[__fvm_i]}"]-}" = 1 ] && ! [ "$__fvm_i" = "$__fvm_up" ]; then
            __fvm_mk[__fvm_k]=1 __fvm_m2["${__fvm_nm[__fvm_i]}"]=1
            fv.fm._mdelta "$1" "$__fvm_i" 1
        fi
    done
    __fvm_ma=()
    for __fvm_i in "${!__fvm_m2[@]}"; do __fvm_ma["$__fvm_i"]=1; done
    if (( __fvm_nf < 0 )); then __fvm_nf=$__fvm_f; fi
    if (( __fvm_nf >= ${#__fvm_or[@]} )); then __fvm_nf=$(( ${#__fvm_or[@]} - 1 )); fi
    if (( __fvm_nf < 0 )); then __fvm_nf=0; fi
    __fvm_t=$(( __fvm_nf - (__fvm_f > __fvm_t ? __fvm_f - __fvm_t : 0) ))
    __FV_FM_FOC[$1]=$__fvm_nf __FV_FM_TOP[$1]=$(( __fvm_t < 0 ? 0 : __fvm_t ))
    RESULT=${#__fvm_or[@]}
}

ref._byKey() {
    local -n __fvm_kv=$1
    local -a __fvm_s=()
    local __fvm_i __fvm_v __fvm_u __fvm_lo='' __fvm_hi='' __fvm_m=10 __fvm_z=${__FV_FM_SZT-} __fvm_q=0
    if [[ -z $__fvm_z || $__fvm_z == *[!0-9]* || ${#__fvm_z} -gt 9 ]]; then __fvm_z=20000; fi
    if (( ${#__fvm_c[@]} > 10#$__fvm_z )); then __fvm_q=1; fi
    for __fvm_i in ${__fvm_c[@]+"${__fvm_c[@]}"}; do
        if (( __fvm_q )); then break; fi
        __fvm_v=${__fvm_kv[__fvm_i]-} __fvm_u=${__fvm_v#-}
        if [[ -z $__fvm_u || $__fvm_u == *[!0-9]* || $__fvm_u == 0?* || ${#__fvm_u} -gt 18 ]]; then __fvm_q=1; break; fi
        if [[ -z $__fvm_lo ]] || (( __fvm_v < __fvm_lo )); then __fvm_lo=$__fvm_v; fi
        if [[ -z $__fvm_hi ]] || (( __fvm_v > __fvm_hi )); then __fvm_hi=$__fvm_v; fi
    done
    while (( __fvm_m <= ${#__fvm_nm[@]} )); do __fvm_m=$(( __fvm_m * 10 )); done
    if (( ! __fvm_q )) && [[ -n $__fvm_lo ]] && (( __fvm_hi - __fvm_lo > (1 << 62) / __fvm_m )); then __fvm_q=1; fi
    if (( __fvm_q )); then ref._sortz; return 0; fi
    for __fvm_i in ${__fvm_c[@]+"${__fvm_c[@]}"}; do
        __fvm_v=$(( (__fvm_kv[__fvm_i] - __fvm_lo) * __fvm_m + __fvm_i ))
        __fvm_s[__fvm_v]=$__fvm_i
    done
    __fvm_c=(${__fvm_s[@]+"${__fvm_s[@]}"})
}

ref._sortz() {
    local __fvm_i __fvm_v __fvm_u __fvm_tb=$'\t' __fvm_x=''
    local -a __fvm_q=() __fvm_o=()
    for __fvm_i in ${__fvm_c[@]+"${__fvm_c[@]}"}; do
        __fvm_v=${__fvm_kv[__fvm_i]-} __fvm_u=${__fvm_v#-}
        if [[ -n $__fvm_u && $__fvm_u != *[!0-9]* ]]; then __fvm_q+=(0 "$__fvm_v" "$__fvm_i"); else __fvm_q+=(1 0 "$__fvm_i"); fi
    done
    if (( ! ${#__fvm_q[@]} )); then return 0; fi
    __fvm_i=${PATH-}:
    while [[ -n $__fvm_i && -z $__fvm_x ]]; do
        __fvm_v=${__fvm_i%%:*} __fvm_i=${__fvm_i#*:}
        __fvm_u=${__fvm_v,,}
        if [[ -n $__fvm_v && $__fvm_u != */system32 && $__fvm_u != */syswow64 && -x $__fvm_v/sort && ! -d $__fvm_v/sort ]]; then __fvm_x=$__fvm_v/sort; fi
    done
    if [[ -z $__fvm_x ]]; then return 0; fi
    mapfile -d '' -t __fvm_o < <(printf '%s\t%s\t%s\0' "${__fvm_q[@]}" | env LC_ALL=C "$__fvm_x" -z -t "$__fvm_tb" -k1,1n -k2,2n -k3,3n 2>/dev/null)
    if (( ${#__fvm_o[@]} == ${#__fvm_c[@]} )); then __fvm_c=("${__fvm_o[@]##*"$__fvm_tb"}"); fi
}
# ---- end of the reference ----------------------------------------------------------

# dump -- REPLY = panel 0's display, every value and index quoted
dump() {
    local a x k
    local -a ks=()
    printf -v REPLY 'R %s F %s T %s C %s Z %s\n' "$RESULT" "${__FV_FM_FOC[0]}" "${__FV_FM_TOP[0]}" "${__FV_FM_MCN[0]}" "${__FV_FM_MSZ[0]}"
    for a in ord dn mk; do
        local -n da=__FMFV_0_$a
        printf -v x '%q ' "$a" "${#da[@]}" "${!da[@]}" "${da[@]}"
        REPLY+=$x$'\n'
    done
    # (the marks in the display's order, then the count)
    for k in "${__FMFV_0_dn[@]}"; do if [[ -n ${__FMFV_0_marks["$k"]+x} ]]; then printf -v x '%q=%q ' "$k" "${__FMFV_0_marks["$k"]}"; REPLY+=$x; fi; done
    REPLY+=${#__FMFV_0_marks[@]}
}
# add NAME KIND SIZE MTIME [LD] -- an entry behind the others (name order is
# the order of the calls: _view takes the listing's)
add() {
    __FMFV_0_name+=("$1") __FMFV_0_kind+=("$2") __FMFV_0_size+=("$3") __FMFV_0_mtime+=("$4") __FMFV_0_mode+=(644)
    if [[ -n ${5-} ]]; then __FMFV_0_ld[${#__FMFV_0_name[@]} - 1]=$5; fi
}
new() { __FMFV_0_name=() __FMFV_0_kind=() __FMFV_0_size=() __FMFV_0_mtime=() __FMFV_0_mode=() __FMFV_0_ld=() __FV_FM_UP[0]=''; }
up() { __FV_FM_UP[0]=${#__FMFV_0_name[@]}; add .. d '' ''; }

BAD='' VIEWS=0
# pair MARKS(0|1) FOC TOP [NAME] -- both bodies from the same state (the old
# display: the listing's own order); BAD = the first difference
pair() {
    local m=$1 f=$2 t=$3 v want=''
    shift 3
    for v in ref._view fv.fm._view; do
        __FMFV_0_marks=() __FMFV_0_mk=() __FMFV_0_ord=()
        if (( m )); then
            for (( i = 0; i < ${#__FMFV_0_name[@]}; i += 3 )); do __FMFV_0_marks["${__FMFV_0_name[i]}"]=1; done
            __FMFV_0_marks[gone]=1 __FMFV_0_marks[..]=1
            if (( ${#__FMFV_0_name[@]} > 1 )); then __FMFV_0_marks["${__FMFV_0_name[1]}"]=''; fi
        fi
        __FMFV_0_dn=("${__FMFV_0_name[@]}") __FV_FM_FOC[0]=$f __FV_FM_TOP[0]=$t RESULT=''
        "$v" 0 "$@"
        dump
        if [[ $v == ref._view ]]; then want=$REPLY; fi
    done
    VIEWS=$(( VIEWS + 1 ))
    if [[ $REPLY != "$want" ]]; then
        BAD="SORT ${__FV_FM_SORT[0]} REV ${__FV_FM_REV[0]} DF ${__FV_FM_DF[0]} HID ${__FV_FM_HID[0]} SZT $__FV_FM_SZT marks $m foc $f top $t name [${*-none}]"$'\n'"$REPLY"$'\n--- wanted\n'"$want"
        return 1
    fi
}
# matrix TITLE [SORTS [1]] -- one assertion: the listing in every setting (1:
# keys that all go to the external sort: each setting once)
matrix() {
    local s r d h z
    BAD='' VIEWS=0
    for z in 20000 ${3-0}; do for s in ${2-name ext size mtime unsorted}; do for r in 0 1; do for d in 0 1; do for h in 0 1; do
        # (the external sort: its two sorts, once a setting; two pipelines a view)
        if [[ $z == 1 || ( $z == 0 || -n ${3-} ) && ( $h == 0 || $s != size && $s != mtime ) ]]; then continue; fi
        __FV_FM_SZT=$z __FV_FM_SORT[0]=$s __FV_FM_REV[0]=$r __FV_FM_DF[0]=$d __FV_FM_HID[0]=$h
        pair 1 0 0 "${__FMFV_0_name[${#__FMFV_0_name[@]} / 2]-}" || break 5
        [[ $z != 0 && -z ${3-} ]] || continue
        pair 0 $(( r * 3 + d )) 1 || break 5
        pair 1 2 0 "${__FMFV_0_name[0]-}/${__FMFV_0_name[1]-}" || break 5
        pair 0 7 9 nosuch || break 5
        pair 0 1 1 '' || break 5
    done; done; done; done; done
    kt_test_start "$1"
    if [[ -z $BAD ]]; then kt_test_pass "$VIEWS views"; else kt_test_fail "$BAD"; fi
}

kt_test_section "035: the display, whole arrays against loops"
odd=('a b' ' lead' 'trail ' '*' '?x' '[a]' '&' '&&\&' 'back\slash' '\' "quo'te" 'dou"ble' '$(:>'"$TMP"'/pwned)' '`id`' '-dash' '--' '~' '#h' 'x=1' 'a]b' ']' '@k' '!'
    '.dot' '.*' '...' '..x' 'a.b.c' 'no.ext.' $'\xc3\xa9.txt' $'\xff\xfe' $'bad\xffbyte.t' $'\xe6\x97\xa5.md' 'x;y' 'a|b' '{1,2}' 'A.TXT' 'a.txt' '0' '00' '1/0' '/')
# (the last two are no names: a `/` in a List must not confuse the focus' search)
unset 'odd[-1]' 'odd[-1]'
fillodd() {
    local n i=0 k
    for n in "${odd[@]}"; do
        i=$(( i + 1 )) k=f
        case $(( i % 7 )) in 2) k=d ;; 4) add "$n" l $(( i % 5 )) $(( 1700000000 - i % 4 )) $(( i % 3 )); continue ;; 6) k=o ;; esac
        add "$n" "$k" $(( i * 37 % 11 )) $(( 1700000000 + i * 53 % 13 ))
    done
}
new; fillodd; up
matrix "${#odd[@]} odd names without control characters (the external sort carries them)"
new; fillodd
for (( k = 1; k < 32; k++ )); do printf -v x '\\x%02x' "$k"; printf -v x '%b' "c${x}k"; if (( k == 10 )); then x=$'c\nk'; fi; add "$x" "$( (( k % 5 )) && printf f || printf d)" $(( k % 4 )) $(( -k % 6 )); done
add $'del\x7f' f 3 3; add $'\x01' f 3 3; add $'nl at the end\n' f 2 2; add $'cr at the end\r' f 2 2; up
matrix "the same with every control character, times before 1970"
new; for (( k = 0; k < 60; k++ )); do printf -v x 'f%03d.%d' "$k" $(( k % 3 )); add "$x" f $(( k * 7919 % 47 )) $(( 1700000000 - k * 31 % 17 )); done; up
matrix "60 plain files"
new; for (( k = 0; k < 12; k++ )); do add "d$k" d 0 $(( k * 5 % 7 )); done; up
matrix "folders only"
new; add a f 5 1; add bl l 5 5 1; add c d 1 1; add dl l 2 2; add el l 2 2 2; add f f 3 3
matrix "links to a folder, a file and nothing; a root (no '..')"
new; up; matrix "'..' alone"
new; add .x f 1 1; up; matrix "one dot file"
new; matrix "nothing at all"
new
k=0
for x in 5 '' -7 007 0x1 -0 0 'x' '-' '--3' 9223372036854775807 -9223372036854775807 99999999999999999999999 140737488355328 '$(:>'"$TMP"'/pwned)' 'a[0]' ' 4' 1e3 '5' '+5'; do
    k=$(( k + 1 )); add "k$k" "$( (( k % 6 )) && printf f || printf d)" "$x" "$x"
done
up
matrix "keys that are no plain integers" 'size mtime' 1
new; add a f 99999999999999999 1; add b f 9999999999999999 -99999999999999999; add c f 0 -9999999999999999; add d d 1 0; up
matrix "keys at the sparse sort's limit of digits" 'size mtime'
# (LETTER by LETTER: a key at the limit, over it; the biggest of each; small ones)
for n in 17 16; do
    new
    printf -v x '%0*d' "$n" 0; y=${x//0/9} x=1$x
    add a f "$y" "-$y"; add b f "$x" "-$x"; add c f "9$y" "-9$y"; add d d "3${x:1}" "$x"; add e f 5 -5; add f f 0 0; add g f "$x" "9$y"
    if (( n == 16 )); then for x in h i j k; do add "$x" f "2$y" "-2$y"; done; fi
    up
    matrix "keys of $n digits, the sparse sort's limit for ${#__FMFV_0_name[@]} rows, and of $(( n + 1 ))" 'size mtime' 1
done

kt_test_section "035: random listings"
RANDOM=2323
pool=(0 1 2 3 5 5 9 10 100 4096 1700000000 1700000001 -1 -5)
wild=('' 08 x 123456789012345678 1234567890123456789 -0)
BAD='' VIEWS=0
for (( q = 0; q < 60; q++ )); do
    new
    w=$(( RANDOM % 4 == 0 ))
    for (( k = RANDOM % 40; k > 0; k-- )); do
        printf -v x '%s%d.%c' "$(( RANDOM % 5 ))" "$k" "$(( RANDOM % 4 ))"
        if (( RANDOM % 9 == 0 )); then x=.$x; fi
        y=${pool[RANDOM % ${#pool[@]}]}
        if (( w && RANDOM % 5 == 0 )); then y=${wild[RANDOM % ${#wild[@]}]}; fi
        case $(( RANDOM % 6 )) in 0) add "$x" d "$y" "$y" ;; 1) add "$x" l "$y" "$y" $(( RANDOM % 3 )) ;; *) add "$x" f "$y" "$y" ;; esac
    done
    if (( RANDOM % 8 )); then up; fi
    ss=(size mtime size mtime ext name)
    __FV_FM_SORT[0]=${ss[RANDOM % 6]} __FV_FM_REV[0]=$(( RANDOM % 2 )) __FV_FM_DF[0]=$(( RANDOM % 2 )) __FV_FM_HID[0]=$(( RANDOM % 3 > 0 )) __FV_FM_SZT=$(( RANDOM % 3 ? 20000 : 5 ))
    P0=$PATH
    if (( q % 10 == 9 )); then PATH=$TMP/none; fi
    pair $(( RANDOM % 2 )) $(( RANDOM % 45 )) $(( RANDOM % 45 )) || { PATH=$P0; break; }
    PATH=$P0
done
kt_test_start "random listings, settings, marks and focus (no sort on PATH in some): as the loops"
if [[ -z $BAD ]]; then kt_test_pass "$VIEWS views"; else kt_test_fail "round $q: $BAD"; fi

kt_test_section "035: the caller's shell"
new; fillodd; up
BAD='' VIEWS=0
o0=$IFS
for x in IFS1 nocase glob; do
    if [[ $x == IFS1 ]]; then IFS='1d/'; elif [[ $x == nocase ]]; then shopt -s nocasematch; else shopt -u nocasematch; shopt -s nullglob; fi
    for __FV_FM_SZT in 20000 0; do for y in name size ext; do for d in 0 1; do
        __FV_FM_SORT[0]=$y __FV_FM_REV[0]=1 __FV_FM_DF[0]=$d __FV_FM_HID[0]=1
        pair 1 0 0 a.txt || break 4
    done; done; done
    if [[ $x == IFS1 && $IFS != '1d/' ]]; then BAD="IFS changed"; fi
    IFS=$o0
done
IFS=$o0; shopt -u nocasematch nullglob
kt_test_start "an IFS of name characters, nocasematch (A.TXT and a.txt), nullglob: the same rows, IFS kept"
if [[ -z $BAD ]]; then kt_test_pass "$VIEWS views"; else kt_test_fail "$BAD"; fi

mkdir -p "$TMP/eu/d" "$TMP/noext"
printf '%s' xxx > "$TMP/eu/a"; printf x > "$TMP/eu/b"; printf xx > "$TMP/eu/"$'\xc3\xa9'
printf '#!%s\nexit 3\n' "$BASH" > "$TMP/noext/sort"; chmod +x "$TMP/noext/sort"
eu() { env "$@" "$BASH" -c 'set -eu; source "$1"; source "$2"; [[ -z ${RO-} ]] || readonly LC_ALL
    fv.fm._load 0 "$3"; __FV_FM_SORT[0]=size; fv.fm._view 0; printf "%s|" "${__FMFV_0_dn[@]}"
    __FV_FM_SZT=0; fv.fm._view 0; printf "%s|" "${__FMFV_0_dn[@]}"
    PATH=$4:$PATH; fv.fm._view 0; printf "%s|" "${__FMFV_0_dn[@]}"' _ "$FM_KBOOL" "$FM_UNIT" "$TMP/eu" "$TMP/noext" 2>&1 </dev/null; }
kt_test_start "set -eu: the sparse sort, the external one, a sort that fails (name order, the shell goes on)"
w=$'..|d|b|\xc3\xa9|a|'
x=$(eu)
if [[ $x == "$w$w"$'..|d|a|b|\xc3\xa9|' ]]; then kt_test_pass ok; else kt_test_fail "[$x]"; fi
kt_test_start "the same under a readonly LC_ALL=C.UTF-8"
x=$(eu LC_ALL=C.UTF-8 RO=1)
if [[ $x == "$w$w"$'..|d|a|b|\xc3\xa9|' ]]; then kt_test_pass ok; else kt_test_fail "[$x]"; fi

kt_test_section "035: a stopped read"
# (40 files, the read stopped after the first slice: what is dropped from the
# names, 39 to 0 of them, goes in groups and the rest one by one)
mkdir "$TMP/stop"
w=()
for (( q = 0; q < 40; q++ )); do printf -v x 'n%02d' "$q"; w+=("$x"); : > "$TMP/stop/$x"; done
stop() { return 0; }
BAD='' VIEWS=0 __FV_FM_POLL=stop
for (( q = 1; q <= 41; q++ )); do
    __FV_FM_SLICE=$q x=$(( q < 40 ? q : 40 ))
    fv.fm._read 0 "$TMP/stop"
    VIEWS=$(( VIEWS + 1 ))
    if [[ $RESULT != "$x" || "${__FMFV_0_name[*]}" != "${w[*]:0:x} .." || ${__FV_FM_INC[0]} != "$(( q < 40 ))" ]] ||
        (( ${#__FMFV_0_kind[@]} != x + 1 || ${#__FMFV_0_size[@]} != x + 1 || ${#__FMFV_0_mtime[@]} != x + 1 || ${#__FMFV_0_mode[@]} != x + 1 )); then
        BAD="slice $q: $RESULT, inc ${__FV_FM_INC[0]}, ${__FMFV_0_name[*]}"; break
    fi
done
__FV_FM_SLICE=2000 __FV_FM_POLL=fv.fm._pollEsc
kt_test_start "a read of 40 files stopped after 1, 2 ... 39 of them (40, 41: not stopped): those names, five arrays as long"
if [[ -z $BAD ]]; then kt_test_pass "$VIEWS reads"; else kt_test_fail "$BAD"; fi

# In UTF-8 with LC_ALL readonly _view may not set the C locale. (Locales: the
# first one this system has; none: the assertion is C's twice.)
new; fillodd; up
utf8() {
    local s r y
    for y in C.UTF-8 en_US.UTF-8; do LC_ALL=$y; x=$'\xc3\xa9'; (( ${#x} != 1 )) || break; done
    readonly LC_ALL
    for __FV_FM_SZT in 20000 0; do for s in name ext size mtime; do for r in 0 1; do
        if [[ $__FV_FM_SZT == 0 && $s == [ne]* ]]; then continue; fi
        __FV_FM_SORT[0]=$s __FV_FM_REV[0]=$r __FV_FM_DF[0]=$r __FV_FM_HID[0]=$(( ! r ))
        for y in $'\xc3\xa9.txt' $'\xff\xfe' $'bad\xffbyte.t' $'\xe6' $'\xa9.txt' a.TXT; do pair 1 0 0 "$y" || break 4; done
    done; done; done
    printf '%s' "${BAD:-$VIEWS views in $LC_ALL}"
}
add $'\xe6' f 1 1; add $'\xe6\x97' f 1 2; add $'\xa9.txt' f 3 1; __FV_FM_UP[0]=''
BAD='' VIEWS=0
x=$(utf8 2>/dev/null)
kt_test_start "odd names (invalid UTF-8, a lone lead byte last) in a UTF-8 locale that is readonly: as the loops"
if [[ $x == *' views in '* ]]; then kt_test_pass "$x"; else kt_test_fail "$x"; fi

# a `sort` whose lines end with CR LF (not its records: the reference's -z)
mkdir -p "$TMP/crlf"
printf '#!%s\nPATH=%q\ncase " $* " in *" -z "*) exec sort "$@" ;; esac\nsort "$@" | while IFS= read -r l; do printf "%%s\\r\\n" "$l"; done\n' "$BASH" "$PATH" > "$TMP/crlf/sort"
chmod +x "$TMP/crlf/sort"
P0=$PATH
x=$(printf 'b\na\n' | "$TMP/crlf/sort"; printf .)
kt_test_start "(the fake sort writes CR LF)"
if [[ $x == $'a\r\nb\r\n.' ]]; then kt_test_pass ok; else kt_test_fail "$(printf '%q' "$x")"; fi
BAD='' VIEWS=0 __FV_FM_SZT=0
for q in 0 1; do
    new; fillodd
    if (( q )); then add $'cr\r' f 1 1; add $'t\tb' f 1 1; add x f '' 08x; fi
    up
    PATH=$TMP/crlf:$P0
    for y in size mtime; do for d in 0 1; do for r in 0 1; do
        __FV_FM_SORT[0]=$y __FV_FM_REV[0]=$r __FV_FM_DF[0]=$d __FV_FM_HID[0]=1
        pair 1 0 0 a.txt || break 4
    done; done; done
    PATH=$P0
done
PATH=$P0
kt_test_start "a sort that writes CR LF, names along with it and not: the same rows, no CR in a name or an index"
if [[ -z $BAD ]]; then kt_test_pass "$VIEWS views"; else kt_test_fail "$BAD"; fi

kt_test_start "nothing in a name or a key ran"
if [[ ! -e $TMP/pwned ]]; then kt_test_pass ok; else kt_test_fail "pwned"; fi

kt_test_log "035_ViewDiff.sh completed"
