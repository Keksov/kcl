#!/usr/bin/env bash
# NotWhole - ttreecmp.read: what makes an item not complete comes from the file system: a folder
# that cannot be read or entered (000, 644, 311: unreadable), a find batch that fails (every other
# item of it error, a gone one among them too), stat answers that cannot be trusted (`?`), junk
# records (a size not digits, a path of no item, an item's record twice): the batch's items error, a path of an item
# listed twice (error), output cut (its last record dropped, the batch's items error), a status that
# bash lost (read again); a batch the job runner refuses (rc 3, M empty); a cancel during find and
# during the parse (its open file closed). FM_TTREECMP_FILE=FILE: that copy of the unit.

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/tc_testlib.sh"
tc_init "$0" "$@"
tc_fixture

kt_test_section "011: not complete, from the file system"
tc_clean
CH=$T/ch
tc_tree "$CH" f:a/x=1 d:a/locked f:a/locked/in=22 f:b/y=3 f:c/z=4 >/dev/null
chmod 000 "$CH/a/locked"
IC=("$CH/a" "$CH/b" "$CH/c")
if [[ -r $CH/a/locked ]]; then
    chmod 755 "$CH/a/locked"
    kt_test_start "a folder that cannot be read"; kt_test_pass "SKIP: ENV chmod 000 left the folder readable (root, or NTFS)"
else
    # (find fails on it: the other items of its batch are `error`, M1)
    for pf in 1 0; do
        if (( pf && ! JPF0 )); then continue; fi
        tc_clean
        __TC_JPV=$pf
        t_job
        tc_read IC MA; rc=$?
        ok "a folder inside that cannot be read (__TJ_PF $pf): its item unreadable, the other items of the failed find batch error" '[[ $rc == 0 && "${MA_x[*]}" == "unreadable error error" ]]' "rc $rc x [${MA_x[*]}] TJOB_STATUS ${TJOB_STATUS[*]}"
        tj_end
    done
    # (read but not enter, enter but not read: -r and -x both needed)
    for md in 644 311; do
        chmod "$md" "$CH/a/locked"
        tc_clean
        __TJ_MB=1
        t_job
        tc_read IC MA; rc=$?
        ok "a folder inside with mode $md (a find batch per item): its item unreadable, the others complete" '[[ $rc == 0 && "${MA_x[*]}" == "unreadable  " ]]' "rc $rc x [${MA_x[*]}] TJOB_STATUS ${TJOB_STATUS[*]}"
        tj_end
    done
    chmod 755 "$CH/a/locked"
fi
tc_clean
t_job
FEXIT=1 PATH="$FB:$PATH" tc_read IC MA; rc=$?
ok "find's status 1 with no reason the tests show: every item of its batch error" '[[ $rc == 0 && "${MA_x[*]}" == "error error error" ]]' "rc $rc x [${MA_x[*]}]"
tj_end
tc_clean
__TJ_MB=1
t_job
FEXIT=1 FFAIL=$CH/b PATH="$FB:$PATH" tc_read IC MA; rc=$?
ok "… with a find batch per item: only the failed batch's item" '[[ $rc == 0 && "${MA_x[*]}" == " error " ]] && { (( ! __TC_JPV )) || [[ ${#__TJ_O[@]} == 4 ]]; }' "rc $rc x [${MA_x[*]}] batches ${#__TJ_O[@]}"
tj_end
tc_clean
tj_new -s; tj_stage "$T"; S=$REPLY
FEXIT=1 PATH="$FB:$PATH" ttreecmp.read IC MA; rc=$?
ok "… in a -s job: a manifest's failing batch never stops it (only a tool's does) — rc 0, the batch's items error" '[[ $rc == 0 && "${MA_x[*]}" == "error error error" ]]' "rc $rc x [${MA_x[*]}]"
tj_end
# (M1, the critic's e2: an item gone between the unit's -e and find's walk — find
# fails on it — and another item in the same batch: that one is error too)
tc_tree "$T/v" f:x/a=1 f:y/b=2 >/dev/null
IV=("$T/v/x" "$T/v/y")
tc_clean
t_job
VANISH=$T/v/x PATH="$FB:$PATH" tc_read IV MA; rc=$?
ok "an item gone during the walk (gone) and the next item of the same failed find batch (error, not complete)" '[[ $rc == 0 && "${MA_x[*]}" == "gone error" ]]' "rc $rc x [${MA_x[*]}] TJOB_STATUS ${TJOB_STATUS[*]} TJOB_LINES [${TJOB_LINES[*]-}]"
tj_end
if (( JPF0 )); then
    tc_clean
    __TC_JPV=1
    t_job
    tc_read IC MA; n0=$RESULT
    mset MA; want=$REPLY
    tj_end
    tc_clean
    __TC_JPV=1
    t_job
    FJUNK=${IC[0]} PATH="$FB:$PATH" tc_read IC MA; rc=$? n=$RESULT
    mset MA; got=$REPLY
    ok "junk records (a size not digits, a path of no item, the last item's own path again): in no entry, and the batch's items error" '[[ $rc == 0 && $n == "$n0" && $got == "$want" && "${MA_x[*]}" == "error error error" ]]' "rc $rc n $n/$n0 x [${MA_x[*]}] diff [$(sdiff "$want" "$got"; printf '%s' "$REPLY")]"
    tj_end
    tc_clean
    __TC_JPV=1
    t_job
    FTRUNC=1 PATH="$FB:$PATH" tc_read IC MA; rc=$? n=$RESULT
    mset MA; got=$REPLY
    ok "output cut (a last record with no NUL, no end mark): that record dropped, the batch's items error" '[[ $rc == 0 && $n == "$n0" && $got == "$want" && "${MA_x[*]}" == "error error error" ]]' "rc $rc n $n/$n0 x [${MA_x[*]}]"
    tj_end
else
    kt_test_start "junk records"; kt_test_pass "SKIP: ENV this find's -printf does not write the unit's format"
fi
for sm in gnu-drop:0 gnu-drop:1 gnu-bad:0 gnu-empty:0 gnu-rc:0 none:0; do
    if [[ -n $RSN && $sm != none:0 ]]; then kt_test_start "stat that cannot be trusted ($sm)"; kt_test_pass "$RSN"; continue; fi
    tc_clean
    __TC_JPV=0
    # (a stat that passes the flavour probe, then fails in the batch; none:
    # the probe finds no stat)
    sj=0
    if ! [ "$sm" = none:0 ]; then __TC_JSF=1 sj=1; fi
    SMODE=${sm%:*} SRX=${sm#*:} PATH="$SB:$PATH" t_job
    SMODE=${sm%:*} SRX=${sm#*:} PATH="$SB:$PATH" tc_read IC MA; rc=$?
    zs=''
    for j in "${!MA_k[@]}"; do if [[ ${MA_k[j]} == f ]]; then zs+="${MA_z[j]} "; fi; done
    w='^\? \? \? \? $'
    if [[ $sm == gnu-bad:* || $sm == gnu-empty:* ]]; then w='^\? [12] 1 1 $'; fi
    ok "stat that cannot be trusted ($sm): its batch's files sized ? (gnu-bad, gnu-empty: the bad line's file only), never a wrong number" '[[ $rc == 0 && $zs =~ $w && $__TC_JSF == "$sj" ]]' "rc $rc sizes [$zs] __TC_JSF $__TC_JSF"
    tj_end
done

if [[ -z $RSN ]]; then
    tc_clean
    __TC_JPV=0
    t_job
    tc_read IC MA; mset MA; want=$REPLY
    tj_end
    tc_clean
    __TC_JPV=0 __TC_JSF=1
    t_job
    SMODE=gnu-cr PATH="$SB:$PATH" tc_read IC MA; rc=$?
    mset MA
    ok "a stat whose lines end in a CR LF: the sizes" '[[ $rc == 0 && $REPLY == "$want" ]]' "rc $rc sizes [${MA_z[*]}]"
    tj_end
    tc_clean
    __TC_JPV=0 __TC_JSF=1
    t_job
    export SONCE=$R/sonce
    SMODE=gnu-254 PATH="$SB:$PATH" ttreecmp.read IC MA; rc=$? n=$RESULT
    mset MA
    ok "a stat whose status bash lost (254) once: all read again, the sizes known" '[[ $rc == 0 && $REPLY == "$want" && -e $SONCE && $n == ${#MA_i[@]} ]]' "rc $rc sizes [${MA_z[*]}]"
    tj_end
fi
# (no file for an output, tjob.sink rc 1 from the Nth call on: before the probe, before the finds: rc 3;
# before the stats: the kinds are known, no size is)
nosink() {
    SK_N=$1
    eval "t_sk_$(declare -f tjob.sink)"
    tjob.sink() { SK_N=$(( SK_N - 1 )); if (( SK_N <= 0 )); then RESULT=''; return 1; fi; t_sk_tjob.sink "$@"; }
}
nosink_off() { eval "$(declare -f t_sk_tjob.sink | sed '1s/t_sk_//')"; }
r=''
for v in ':1' ':3' "$JPF0:1" '0:1' '0:2'; do
    tc_clean
    __TC_JPV=${v%:*} __TC_JSF=${v%:*}
    if [[ $v == 0:2 ]]; then __TC_JSF=1; fi
    t_job
    MA_r=(stale) MA_x=(stale) MA_i=(9)
    nosink "${v#*:}"
    rc=0; ttreecmp.read IC MA || rc=$?
    r+="$rc/${RESULT}/${#MA_r[@]}${#MA_i[@]} "
    nosink_off
    tj_end
done
ok "no file for an output: rc 3 and M empty for the probe's and a find's; for the stats' every size ?" '[[ $r == "3//00 3//00 3//00 3//00 0/8/38 " && "${MA_z[*]}" == *\?*\?*\?*\?* && "${MA_z[*]}" != *[0-9]* ]]' "$r [${MA_z[*]}]"

# (a batch the job runner refuses, tjob.add rc 2: the manifest is not made —
# rc 3, M empty, never a manifest of what did not run. refused TOOL N: from
# now on the Nth batch of TOOL is refused)
refused() {
    TA_TOOL=$1 TA_N=$2 TA_C=0
    eval "t_ta_$(declare -f tjob.add)"
    tjob.add() {
        if [[ " $* " == *" -- $TA_TOOL "* ]]; then TA_C=$(( TA_C + 1 )); if (( TA_C == TA_N )); then RESULT=''; return 2; fi; fi
        t_ta_tjob.add "$@"
    }
}
refused_off() { eval "$(declare -f t_ta_tjob.add | sed '1s/t_ta_//')"; }
# mf_refused TOOL N — a manifest of IC with that batch refused: RC, N0 (RESULT),
# ML the sizes of M's arrays (stale before), TA_C the batches of TOOL seen
mf_refused() {
    t_job
    MA_r=(stale) MA_x=(stale) MA_i=(9) MA_p=(stale) MA_k=(f) MA_z=(1)
    refused "$1" "$2"
    ttreecmp.read IC MA; RC=$? N0=$RESULT
    refused_off
    ML="${#MA_r[@]}${#MA_x[@]}${#MA_i[@]}${#MA_p[@]}${#MA_k[@]}${#MA_z[@]}"
    tj_end
}
tc_clean
mf_refused find 1
ok "a find batch the runner refuses: rc 3, M empty — no item reported gone" '[[ $RC == 3 && -z $N0 && $ML == 000000 && $TA_C == 1 ]]' "rc $RC n $N0 M $ML x [${MA_x[*]-}] seen $TA_C"
tc_clean
__TJ_MB=1
mf_refused find 2
ok "… the second of the find batches (one per item): rc 3, M empty" '[[ $RC == 3 && -z $N0 && $ML == 000000 && $TA_C == 2 ]]' "rc $RC n $N0 M $ML x [${MA_x[*]-}] seen $TA_C"
tc_clean
__TC_JPV=0 __TC_JSF=1
mf_refused stat 1
ok "a stat batch the runner refuses (-print0 + stat): rc 3, M empty — no manifest with sizes missing" '[[ $RC == 3 && -z $N0 && $ML == 000000 && $TA_C == 1 ]]' "rc $RC n $N0 M $ML z [${MA_z[*]-}] seen $TA_C"
tc_clean
__TC_JPV=0 __TC_JSF=1 __TJ_MB=1
mf_refused stat 2
ok "… the second of the stat batches (one per file), the others taken: rc 3, M empty" '[[ $RC == 3 && -z $N0 && $ML == 000000 && $TA_C -ge 2 ]]' "rc $RC n $N0 M $ML z [${MA_z[*]-}] seen $TA_C"
tc_clean
# (M3: the records read a part a poll — a cancel between them: the open
# file closed, rc 1, the staging folder gone)
if (( JPF0 )); then
    tc_clean
    __TC_JPV=1
    t_job
    fds() { local f; REPLY=''; for f in /dev/fd/*; do REPLY+="${f##*/} "; done; }
    fds; f0=$REPLY
    QS=''
    TICK='if [[ -n ${__tcw_fd-} ]]; then QS+="${__TJ_JOB[q]}:${__tcw_fd} "; tjob.cancel; fi'
    FBIG=20000 PATH="$FB:$PATH" ttreecmp.read IC MC; rc=$?
    TICK=''
    fds
    ok "cancel while the records are read (the file open, a work batch): rc 1, the file closed, the staging folder gone" '[[ $rc == 1 && $QS == 3:* && $REPLY == "$f0" && ! -e $S ]]' "rc $rc QS [$QS] fds [$f0] [$REPLY]"
    tj_end
fi
tc_clean
t_job
TICK='if [[ -s $R/f.pid ]]; then tjob.cancel; fi'
MA_r=(stale) MA_i=(9)
FSLEEP=$R/f.pid PATH="$FB:$PATH" ttreecmp.read IS MA; rc=$?
TICK=''
t_gone "$R/f.pid"; g=$?
t_stages; st=$REPLY
ok "cancel during the manifest's find: rc 1, find killed, the staging folder (and its files) gone, M empty" '[[ $rc == 1 && $g == 0 && -z $st && ! -e $S && ${#MA_r[@]}${#MA_i[@]} == 00 ]]' "rc $rc gone $g stages [$st]"
t_reap
tj_end


kt_test_section "011: a status bash lost, a path listed twice"
# (254: tjob's word for a status that bash lost: all of it read once more; lost again: no word of the item)
tc_clean
t_job
FEXIT=254 FONCE=$R/once PATH="$FB:$PATH" ttreecmp.read IC MA; rc=$? n=$RESULT
ok "a find whose status is lost (254) once: read again, whole; each entry once" \
    '[[ $rc == 0 && "${MA_x[*]}" == "  " && -e $R/once && $n == ${#MA_i[@]} && $n == 8 && ${#__TJ_O[@]} -ge 4 ]]' "rc $rc n $n x [${MA_x[*]}] batches ${#__TJ_O[@]}"
tj_end
tc_clean
t_job
FEXIT=254 PATH="$FB:$PATH" ttreecmp.read IC MA; rc=$? n=$RESULT
ok "… lost each time: twice read, no more; every item of its batch error" '[[ $rc == 0 && "${MA_x[*]}" == "error error error" && $n == 8 && ${#__TJ_O[@]} == $(( JPF0 ? 4 : 8 )) ]]' "rc $rc n $n x [${MA_x[*]}] batches ${#__TJ_O[@]}"
tj_end
for pf in 1 0; do
    if (( pf && ! JPF0 )); then continue; fi
    tc_clean
    __TC_JPV=$pf
    t_job
    FDUP=${IC[2]}/z PATH="$FB:$PATH" tc_read IC MA; rc=$? n=$RESULT
    ok "a path listed twice by find (JPV $pf; a folder that changed under it): once in M, its item error, the others whole" \
        '[[ $rc == 0 && "${MA_x[*]}" == "  error" && $n == 8 ]] && ttreecmp.compare MA MA - && (( RESULT == 0 ))' "rc $rc n $n x [${MA_x[*]}]"
    tj_end
    tc_clean
    __TC_JPV=$pf
    t_job
    FPRE=${IC[2]}/ghost PATH="$FB:$PATH" tc_read IC MA; rc=$? n=$RESULT
    ok "a record of an item before that item's own (JPV $pf): not taken, the batch's items error" '[[ $rc == 0 && "${MA_x[*]}" == "error error error" && $n == 8 && "${MA_i[*]}" != *-* ]] && ! inarr MA_p ghost' "rc $rc n $n x [${MA_x[*]}] i [${MA_i[*]}]"
    tj_end
done
# (an entry gone between find's look at it and bash's)
tc_clean
__TC_JPV=0
t_job
FDUP=${IC[2]}/ghost PATH="$FB:$PATH" tc_read IC MA; rc=$? n=$RESULT
j=$(( ${#MA_p[@]} - 1 ))
ok "an entry gone before its kind was looked at (-print0): kind -, no size, its item never complete" \
    '[[ $rc == 0 && $n == 9 && ${MA_p[j]} == ghost && ${MA_k[j]} == - && -z ${MA_z[j]} ]] && ttreecmp.compare MA MA - && [[ ${TTREECMP_VERDICT[2]} == *kind=1* ]]' "rc $rc n $n k [${MA_k[*]}] [${TTREECMP_VERDICT[*]-}]"
tj_end

tc_clean
tj_nostage
tj_untouched
