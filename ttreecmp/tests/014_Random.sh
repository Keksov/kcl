#!/usr/bin/env bash
# Random - ttreecmp.compare against a second, slow and plain one written here on its own (ref: every
# answer looked up by going through the whole lists, no key, no phase, no part), on RUNS random
# manifests and Ps: trees of a few names that are parts of one another, with and without entries
# that are missing, of another kind or size, extra, not placed; items gone, flagged, without an entry
# of their own; and some manifests that are malformed. The same answers, all of them, each time.
#   SEED=N RUNS=N bash 014_Random.sh -v info
# FM_TTREECMP_FILE=FILE: that copy of the unit (tc_testlib.sh).

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/tc_testlib.sh"
tc_init "$0" "$@"
RUNS=${RUNS:-400}
SEED=${SEED:-$(( EPOCHSECONDS % 32768 ))}
RANDOM=$SEED

NM=(a b aa ab 'a b' $'a\n' '*' '[a]' '.a' A)
KD=(f f f f d d l p '-' '?' U o)
r() { R=$(( RANDOM % $1 )); }
# gen - A, B, P at random: A items with random trees, B from A with faults
gen() {
    local k n j p q kd z x
    A_r=() A_x=() A_i=() A_p=() A_k=() A_z=() B_r=() B_x=() B_i=() B_p=() B_k=() B_z=() P_i=() P_p=() PN=P
    r 5; n=$R
    r 4; FAULT=$(( R + 1 ))   # (1 none … 4 many)
    for (( k = 0; k < n; k++ )); do
        A_r+=("/tc-no/s$k") B_r+=("/tc-no/d$k") A_x+=('') B_x+=('')
        r 12; case $R in 0) A_x[k]=gone ;; 1) A_x[k]=error ;; 2) A_x[k]=unreadable ;; esac
        r 14; case $R in 0) B_x[k]=gone ;; 1) B_x[k]=error ;; 2) B_x[k]=unreadable ;; esac
        if [[ ${A_x[k]} == gone ]]; then r 3; if (( R )); then continue; fi; fi
        local -a ps=()
        r 15; if (( R )); then r 3; if (( R )); then one "$k" '' d; ps=(''); else one "$k" '' f; fi; fi
        r 9; j=$R
        for (( ; j > 0 && ${#ps[@]}; j-- )); do
            r ${#ps[@]}; p=${ps[R]}
            r ${#NM[@]}; q=${p:+$p/}${NM[R]}
            if has "$k" "$q"; then continue; fi
            r ${#KD[@]}; kd=${KD[R]}
            if (( R > 7 && FAULT < 3 )); then kd=f; fi
            one "$k" "$q" "$kd"
            if [[ $kd == d ]]; then ps+=("$q"); fi
        done
    done
    # P: `-`, whole items, single paths, a folder above them
    r 4
    if (( ! R )); then PN=-; return; fi
    for (( k = 0; k < n; k++ )); do r 5; if (( R > 1 || FAULT == 1 )); then P_i+=("$k") P_p+=(.); fi; done
    for (( j = 0; j < ${#A_i[@]}; j++ )); do
        r 3; if (( R )); then continue; fi
        p=${A_p[j]:-.}
        r 3; if (( ! R )) && [[ $p == */* ]]; then p=${p%/*}; fi
        P_i+=("${A_i[j]}") P_p+=("$p")
    done
}
has() { local j; for (( j = 0; j < ${#A_i[@]}; j++ )); do if [[ ${A_i[j]} == "$1" && ${A_p[j]} == "$2" ]]; then return 0; fi; done; return 1; }
hasb() { local j; for (( j = 0; j < ${#B_i[@]}; j++ )); do if [[ ${B_i[j]} == "$1" && ${B_p[j]} == "$2" ]]; then return 0; fi; done; return 1; }
one() {
    local kd=$3 z='' e
    if [[ $kd == f ]]; then r 4; z=$R; r 25; if (( ! R && FAULT > 2 )); then z='?'; fi; fi
    A_i+=("$1") A_p+=("$2") A_k+=("$kd") A_z+=("$z")
    r $(( 40 / (FAULT * FAULT) ))
    if (( FAULT > 1 && R == 0 )); then return; fi   # (missing)
    if (( FAULT > 1 && R == 1 )); then r ${#KD[@]}; kd=${KD[R]}; fi
    if (( FAULT > 1 && R == 2 )) && [[ $kd == f ]]; then z=$(( ${z/\?/7} + 1 )); fi
    if [[ $kd == f && -z $z ]]; then z=3; fi
    if ! hasb "$1" "$2"; then B_i+=("$1") B_p+=("$2") B_k+=("$kd") B_z+=("$z"); fi
    if (( FAULT > 1 && R == 3 )); then
        e=${2:+$2.}more
        if ! hasb "$1" "$e"; then B_i+=("$1") B_p+=("$e") B_k+=(f) B_z+=(1); fi
    fi
}
# spoil - one thing malformed
spoil() {
    local j
    if (( ! ${#B_i[@]} )); then B_r+=(x); return; fi
    r ${#B_i[@]}; j=$R
    r 9
    case $R in
        0) B_i[j]=${#B_r[@]} ;; 1) B_i[j]=0$j ;; 2) B_p[j]=/a ;; 3) B_p[j]=a/../b ;; 4) B_k[j]= ;;
        5) B_i+=("${B_i[j]}") B_p+=("${B_p[j]}") B_k+=(f) B_z+=(1) ;;
        6) unset "B_k[j]"; B_k+=(f); if (( j == ${#B_i[@]} - 1 )); then B_k+=(f); fi ;;
        7) B_x[0]=what ;; 8) B_z+=(1) ;;
    esac
}
# ref - the answers by the words of the manual, into V E F D X (X: lines `ITEM CLASS PATH`); no fork
ref() {
    local k j m p q n nb nm c s ok own v
    local -a ms=() kn=() sz=() kp=() fo=()
    V=() E=() F=() D=() X=()
    for (( k = 0; k < ${#A_r[@]}; k++ )); do
        n=0 nb=0 nm=0 own=0; c=(0 0 0 0)
        for (( m = 0; m < ${#B_i[@]}; m++ )); do if [[ ${B_i[m]} == "$k" ]]; then nb=$((nb + 1)); fi; done
        for (( j = 0; j < ${#A_i[@]}; j++ )); do
            if [[ ${A_i[j]} != "$k" ]]; then continue; fi
            p=${A_p[j]}
            if [[ -z $p ]]; then own=1; fi
            for (( m = 0; m < ${#B_i[@]}; m++ )); do if [[ ${B_i[m]} == "$k" && ${B_p[m]} == "$p" ]]; then break; fi; done
            if (( m == ${#B_i[@]} )); then c[0]=$((c[0] + 1)); X+=("$k m $p"); continue; fi
            nm=$((nm + 1))
            if [[ ${A_k[j]} != "${B_k[m]}" || ${A_k[j]} != [fdlpsbcD] ]]; then c[1]=$((c[1] + 1)); X+=("$k k $p")
            elif [[ ${A_k[j]} == f && ( ${A_z[j]} != "${B_z[m]}" || ${A_z[j]} == '?' ) ]]; then
                c[2]=$((c[2] + 1)); s=s
                if [[ ${A_z[j]}${B_z[m]} == *'?'* ]]; then s=u; fi
                X+=("$k $s $p")
            fi
            if [[ ${A_k[j]} == d || $PN == - ]]; then continue; fi
            ok=0
            for (( m = 0; m < ${#P_i[@]}; m++ )); do
                q=${P_p[m]}
                if [[ ${P_i[m]} == "$k" ]] && [[ $q == . || $q == "$p" || $p == "$q"/* ]]; then ok=1; fi
            done
            if (( ! ok )); then c[3]=$((c[3] + 1)); fi
        done
        v=${A_x[k]}
        if [[ -z $v ]] && (( ! own )); then v=gone; fi
        if [[ -n ${B_x[k]} ]] && ! { [[ ${B_x[k]} == gone ]] && (( ! nb )); }; then v+=" copy-${B_x[k]}"; fi
        for j in 0 1 2 3; do m=(missing kind size kept); if (( c[j] )); then v+=" ${m[j]}=${c[j]}"; fi; done
        V+=("${v# }") E+=("$((nb - nm))")
    done
    for (( m = 0; m < ${#B_i[@]}; m++ )); do
        if ! has "${B_i[m]}" "${B_p[m]}"; then X+=("${B_i[m]} x ${B_p[m]}"); fi
    done
    for (( j = 0; j < ${#A_i[@]}; j++ )); do
        if [[ -n ${V[A_i[j]]} ]]; then continue; fi
        p=${A_r[A_i[j]]}${A_p[j]:+/${A_p[j]}}
        if [[ ${A_k[j]} == d ]]; then D=("$p" ${D[@]+"${D[@]}"}); else F+=("$p"); fi
    done
}
declare -a V E F D X G
whole=0 part=0 none=0 mal=0
bad=''
for (( RUN = 0; RUN < RUNS; RUN++ )); do
    gen
    want=0
    if (( RUN % 20 == 19 )); then
        spoil; mal=$((mal + 1))
        rc=0; ttreecmp.compare A B "$PN" || rc=$?
        if [[ $rc != 2 || -n $RESULT || ${#TTREECMP_VERDICT[@]}${#TTREECMP_FILES[@]} != 00 ]]; then bad+=" {run $RUN malformed: rc $rc RESULT [$RESULT] $(declare -p B_x B_i B_p B_k B_z)}"; fi
        continue
    fi
    ref
    rc=0; ttreecmp.compare A B "$PN" || rc=$?
    G=(); for j in ${TTREECMP_DIFF_ITEM[@]+"${!TTREECMP_DIFF_ITEM[@]}"}; do G+=("${TTREECMP_DIFF_ITEM[j]} ${TTREECMP_DIFF_KIND[j]} ${TTREECMP_DIFF_PATH[j]}"); done
    n=0; for v in ${V[@]+"${V[@]}"}; do if [[ -z $v ]]; then n=$((n + 1)); fi; done
    a="$rc|$RESULT|${TTREECMP_VERDICT[*]@Q}|${TTREECMP_EXTRA[*]}|${TTREECMP_FILES[*]@Q}|${TTREECMP_FOLDERS[*]@Q}|$(printf '%q\n' ${G[@]+"${G[@]}"} | LC_ALL=C sort)"
    b="0|$n|${V[*]@Q}|${E[*]}|${F[*]@Q}|${D[*]@Q}|$(printf '%q\n' ${X[@]+"${X[@]}"} | LC_ALL=C sort)"
    if [[ $a != "$b" ]]; then bad+=" {SEED=$SEED run $RUN: got ${a//$'\n'/;} want ${b//$'\n'/;}"$'\n'"$(declare -p A_x A_i A_p A_k A_z B_x B_i B_p B_k B_z P_i P_p)}"; if (( ${#bad} > 4000 )); then break; fi; fi
    if (( n && n == ${#A_r[@]} )); then whole=$((whole + 1)); elif (( n )); then part=$((part + 1)); else none=$((none + 1)); fi
done
done_ "SEED=$SEED: $RUN random compares as the plain checker says ($whole all complete, $part some, $none none; $mal malformed)"
ok "… the random trees are of every sort" '(( whole >= RUNS / 20 && part >= RUNS / 10 && none >= RUNS / 10 && mal >= RUNS / 25 ))' "$whole $part $none $mal"

tj_nostage
tj_untouched
