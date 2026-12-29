#!/usr/bin/env bash
# Read - ttreecmp.read: a manifest against the tree as bash's glob sees it (kinds - find's own
# letters -, sizes, relative paths) on both ways to read (-printf; -print0, bash's tests and stat,
# GNU's and BSD's), names with an LF made to fake a record of the other form (NUL safety), odd
# names, links (one to a folder), a FIFO, an empty folder, an item not there (gone); the probes of
# find and stat; several find batches; what is refused. FM_TTREECMP_FILE=FILE: that copy of the unit.

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/tc_testlib.sh"
tc_init "$0" "$@"
tc_fixture

kt_test_section "010: the manifest"
for pf in 1 0; do
    tc_clean
    if (( pf && ! JPF0 )); then kt_test_start "the manifest with -printf"; kt_test_pass "SKIP: ENV this find's -printf does not write the unit's format"; continue; fi
    __TC_JPV=$pf
    w='-printf'; (( pf )) || w='-print0, kinds by bash, sizes by stat'
    t_job
    tc_read IS MA; rc=$?; n=$RESULT
    mset MA; got=$REPLY
    expect IS; want=$REPLY
    sdiff "$want" "$got"
    ok "ttreecmp.read ($w): every entry as bash's glob sees it, kinds and sizes (odd names ${#ODD[@]}, links $LNK, a FIFO $FIFO, an LF in names $NLOK), the item not there gone, RESULT the count$NLN" \
        '[[ $rc == 0 && $got == "$want" && -n $want && $n == ${#MA_i[@]} && "${MA_x[*]}" == "  gone" && "${MA_r[*]}" == "${IS[*]}" ]]' "rc $rc x [${MA_x[*]}] diff [$REPLY]"
    bad=''
    for p in ${MA_p[@]+"${MA_p[@]}"}; do
        case $p in zz|q|x|nl|dir|dir/in|f999*) bad+="[$p]" ;; esac
        if [[ $p != *$'\n'* && $p == *"$SRC"* ]]; then bad+="[$p]"; fi
    done
    sok=1; tj_gl; for e in "$S"/*; do [ "$e" = "${__TJ_JOB[mfd]}" ] || sok=0; done; tj_gl_off
    ok "… NUL-safe: the names made to fake records are one entry each (the LF kept), no entry 'a' twice, none named after a fake path$NLN" \
        '[[ -z $bad ]] && { (( ! NLOK )) || { inarr MA_p $'"'"'q\n'"'"'"$SRC/d/a" && inarr MA_p $'"'"'x\nf999 '"'"'"$SRC/d/zz" && inarr MA_p $'"'"'nl\ndir/in'"'"'; }; }' "bad $bad"
    a=0; for p in "${MA_p[@]}"; do if [ "$p" = a ]; then a=$(( a + 1 )); fi; done
    ok "… 'a' listed once" '[[ $a == 1 ]]' "$a"
    ok "… the batches: one find (__TJ_Q 2) and the unit's work after it (__TJ_Q 3)$( (( pf )) || echo ', then one stat and the work again'), status 0, no message; the staging folder holds only the job's manifest folder" \
        '[[ "${__TJ_Q[*]}" == "2 3"$( (( pf )) || echo " 2 3") && "${TJOB_STATUS[*]}" == "0 0"$( (( pf )) || echo " 0 0") && ${#TJOB_LINES[@]} == 0 && $sok == 1 ]]' "__TJ_Q ${__TJ_Q[*]} TJOB_STATUS ${TJOB_STATUS[*]} TJOB_LINES [${TJOB_LINES[*]-}]"
    tj_end
done
if [[ -n $RSN ]]; then
    kt_test_start "-print0 with a BSD stat"; kt_test_pass "$RSN"
else
    tc_clean
    __TC_JPV=0
    SMODE=bsd PATH="$SB:$PATH" t_job
    SMODE=bsd PATH="$SB:$PATH" tc_read IS MA; rc=$?
    mset MA; got=$REPLY
    expect IS; want=$REPLY
    sdiff "$want" "$got"
    ok "-print0 with a BSD stat (only \`-f %z\`): the flavour probed (2), the sizes as GNU's" '[[ $rc == 0 && $__TC_JSF == 2 && $got == "$want" ]]' "rc $rc __TC_JSF $__TC_JSF diff [$REPLY]"
    tj_end
fi
# (the probes, ttreecmp._probe: once a session, by the batch's very call on a
# file of the job's, the output parsed)
tc_clean
__TC_JPV=''
t_job
tc_read IS MA; rc=$?
mset MA; got=$REPLY
expect IS; want=$REPLY
sdiff "$want" "$got"
sj=''
if (( ! JPF0 )); then
    sj=0
    if [ "${RSA[0]-}" = -c ]; then sj=1; elif [ "${RSA[0]-}" = -f ]; then sj=2; fi
fi
ok "the probes with this host's tools: __TC_JPV as this test finds -printf ($JPF0), __TC_JSF only where that is 0 (as this test finds stat: '$sj'), the manifest right" \
    '[[ $rc == 0 && $__TC_JPV == "$JPF0" && $__TC_JSF == "$sj" && ( $got == "$want" || -n $RSN ) ]]' "rc $rc __TC_JPV $__TC_JPV __TC_JSF $__TC_JSF diff [$REPLY]"
tj_end
tc_clean
__TC_JPV=''
t_job
set -C
tc_read IS MA; rc=$?
set +C
ok "… the same under the caller's noclobber (set -C)" '[[ $rc == 0 && $__TC_JPV == "$JPF0" && $__TC_JSF == "$sj" ]]' "rc $rc __TC_JPV $__TC_JPV __TC_JSF $__TC_JSF"
tj_end
for fm in FPBAD FPNUL; do
    tc_clean
    __TC_JPV=''
    t_job
    declare -x "$fm=1"
    PATH="$FB:$PATH" tc_read IS MA; rc=$?
    unset "$fm"
    mset MA; got=$REPLY
    expect IS; want=$REPLY
    sdiff "$want" "$got"
    ok "a find that takes -printf but writes another format ($fm; FPNUL: FreeBSD's, no NUL): __TC_JPV 0, -print0 and stat instead, the manifest right" \
        '[[ $rc == 0 && $__TC_JPV == 0 && "${MA_x[*]}" == "  gone" && ( $got == "$want" || -n $RSN ) ]]' "rc $rc __TC_JPV $__TC_JPV x [${MA_x[*]}] diff [$REPLY]"
    tj_end
done
if (( JPF0 )); then
    tc_clean
    __TC_JPV=''
    t_job
    FEXIT=1 PATH="$FB:$PATH" tc_read IS MA; rc=$?
    ok "a find that writes the right record and says 1 is not asked by -printf (__TC_JPV 0)" '[[ $rc == 0 && $__TC_JPV == 0 && "${MA_x[*]}" == "error error gone" ]]' "rc $rc __TC_JPV $__TC_JPV x [${MA_x[*]}]"
    tj_end
fi
for sm in gnu-bad gnu-rc; do
    if [[ -n $RSN ]]; then kt_test_start "the stat probe ($sm)"; kt_test_pass "$RSN"; continue; fi
    tc_clean
    __TC_JPV=0
    SMODE=$sm PATH="$SB:$PATH" t_job
    SMODE=$sm PATH="$SB:$PATH" tc_read IS MA; rc=$?
    zs=''
    for j in "${!MA_k[@]}"; do if [[ ${MA_k[j]} == f ]]; then zs+="${MA_z[j]} "; fi; done
    ok "the stat probe: a stat that writes something else than the size (gnu-bad: \`12a\`) or fails (gnu-rc) is none (__TC_JSF 0): every size ?" \
        '[[ $rc == 0 && $__TC_JSF == 0 && $zs =~ ^(\?\ )+$ ]]' "rc $rc __TC_JSF $__TC_JSF sizes [$zs]"
    tj_end
done
tc_clean
__TC_JPV=1
(( JPF0 )) || __TC_JPV=0
__TJ_MB=1
t_job
tc_read IS MA; rc=$?
mset MA; got=$REPLY
ok "items over B bytes each: a find batch (and file) per item present, the records joined as one find's" '[[ $rc == 0 && $got == "$want" && ${#__TJ_O[@]} -ge 2 && ${__TJ_OF[0]} != "${__TJ_OF[1]}" ]]' "rc $rc batches ${#__TJ_O[@]}"
tj_end

tc_clean
t_job
n0=${#__TJ_O[@]}
MA_r=(stale) MA_x=(stale) MB_r=(stale) MB_i=(9)
r=''
for it in 'rel/x' "$SRC/d/" "$SRC/d|$SRC/d" "$SRC/d|$SRC/d/sub" "$SRC/d/sub|$SRC/d" "$SRC|$SRC/top" '/'; do
    IFS='|' read -r -a IB <<< "$it"
    ttreecmp.read IB MB; r+="$?"
done
for m in __tc_x 1abc '' 'a-b'; do ttreecmp.read IS "$m"; r+="$?"; done
for m in __tc_ci 1abc ''; do ttreecmp.read "$m" MA; r+="$?"; done
ok "refused, rc 2, nothing run: a relative item, one ending in /, one twice, one inside another (either order), /, a bad M name, a bad ITEMS name; M emptied (L-c)" '[[ $r == 22222222222222 && ${#__TJ_O[@]} == "$n0" && ${#MB_r[@]}${#MB_i[@]}${#MA_r[@]}${#MA_x[@]} == 0000 ]]' "$r M [${MB_r[*]-}] [${MA_r[*]-}]"
tjob.add -- fo '' '' 0
mz=''
MA_r=(stale) MA_i=(9)
ttreecmp.read IS MA; r=$?; mz+=${#MA_r[@]}${#MA_i[@]}
tj_run
tj_end
MA_r=(stale) MA_i=(9)
ttreecmp.read IS MA; r+=$?; mz+=${#MA_r[@]}${#MA_i[@]}
tj_new
MA_r=(stale) MA_i=(9)
ttreecmp.read IS MA; r+=$?; mz+=${#MA_r[@]}${#MA_i[@]}
tj_end
ok "rc 3: batches waiting, no open job, no staging folder; M emptied each time" '[[ $r == 333 && $mz == 000000 ]]' "$r M [$mz]"


tc_clean
tj_nostage
tj_untouched
