#!/usr/bin/env bash
# Scan - the pre-scan (tjob.scan: entries, bytes, another device; find with and without
# -printf; cancel) and the splitter (tjob.split, tjob.batches: names never split).
# FM_TJOB_FILE=FILE: that copy of the unit (tj_testlib.sh).

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/tj_testlib.sh"
tj_init "$0" "$@"
__TJ_FG=1   # (the fake finds know no --version)
tj_tools
tj_fbin

kt_test_section "011: the pre-scan (scan batches of find)"
tj_scanfix
t_clean
tj_new
if (( JPF0 )); then
    __TJ_PF=1
    tjob.scan IT; rc=$?; y=$RESULT
    ok "with -printf: one scan batch, TJOB_ENTRIES 4 1 0 2, TJOB_BYTES 30 3 0 7, TJOB_MOUNTS 0, 7 entries, RESULT 0 (the item not there is not given to find), no message, the job done$( (( NLOK )) || echo ' (no newline names here)')" \
        '[[ $rc == 0 && $y == 0 && "${__TJ_Q[*]}" == 1 && "${TJOB_STATUS[*]}" == 0 && "${TJOB_ENTRIES[*]}" == "4 1 0 2" && "${TJOB_BYTES[*]}" == "30 3 0 7" && "${TJOB_MOUNTS[*]}" == "0 0 0 0" && ${__TJ_JOB[ents]} == 7 && ${#TJOB_LINES[@]} == 0 && ${__TJ_JOB[st]} == done ]]' \
        "rc $rc $y __TJ_Q ${__TJ_Q[*]} TJOB_STATUS ${TJOB_STATUS[*]} TJOB_ENTRIES ${TJOB_ENTRIES[*]} TJOB_BYTES ${TJOB_BYTES[*]} TJOB_MOUNTS ${TJOB_MOUNTS[*]} ents ${__TJ_JOB[ents]} TJOB_LINES [${TJOB_LINES[*]-}]"
else
    kt_test_start "with -printf"; kt_test_pass "SKIP: ENV this find has no -printf"
fi
tj_end
tj_new
__TJ_PF=0
tjob.scan IP; rc=$?; y=$RESULT
ok "without -printf (-print): TJOB_ENTRIES 4 1 0, 5 entries, bytes and devices unknown (TJOB_BYTES, TJOB_MOUNTS '')" \
    '[[ $rc == 0 && $y == 0 && "${TJOB_ENTRIES[*]}" == "4 1 0" && -z ${TJOB_BYTES[0]}${TJOB_BYTES[1]}${TJOB_MOUNTS[0]} && ${#TJOB_BYTES[@]} == 3 && ${__TJ_JOB[ents]} == 5 && ${#TJOB_LINES[@]} == 0 ]]' \
    "rc $rc $y TJOB_ENTRIES ${TJOB_ENTRIES[*]} TJOB_BYTES [${TJOB_BYTES[*]}] ents ${__TJ_JOB[ents]} TJOB_LINES [${TJOB_LINES[*]-}]"
tj_end
__TJ_PF=''
tj_new
__TJ_MB=40
tjob.scan IP; rc=$?
__TJ_MB=65536
ok "items over B (40 bytes) each: a find per item, the counts as one find's (TJOB_ENTRIES 4 1 0)" \
    '[[ $rc == 0 && ${#__TJ_O[@]} == 2 && "${__TJ_Q[*]}" == "1 1" && "${TJOB_STATUS[*]}" == "0 0" && "${TJOB_ENTRIES[*]}" == "4 1 0" && ${__TJ_JOB[ents]} == 5 ]]' \
    "rc $rc batches ${#__TJ_O[@]} TJOB_STATUS ${TJOB_STATUS[*]} TJOB_ENTRIES ${TJOB_ENTRIES[*]} ents ${__TJ_JOB[ents]}"
tj_end
t_clean
tj_new
__TJ_PF=1
FEXIT=1 PATH="$FB:$PATH" tjob.scan IP; rc=$?; y=$RESULT
ok "an entry on another device under each item (a fake find's records): TJOB_MOUNTS 1 1 0, TJOB_BYTES 4 4 0, TJOB_ENTRIES 2 2 0; find's status 1 in RESULT, rc 0, not a failed batch" \
    '[[ $rc == 0 && $y == 1 && "${TJOB_MOUNTS[*]}" == "1 1 0" && "${TJOB_BYTES[*]}" == "4 4 0" && "${TJOB_ENTRIES[*]}" == "2 2 0" && ${__TJ_JOB[fail]} == 0 ]]' \
    "rc $rc $y TJOB_MOUNTS ${TJOB_MOUNTS[*]} TJOB_BYTES ${TJOB_BYTES[*]} TJOB_ENTRIES ${TJOB_ENTRIES[*]} fail ${__TJ_JOB[fail]}"
tj_end
t_clean
tj_new
__TJ_PF=0
FMSG=1 PATH="$FB:$PATH" tjob.scan IP; rc=$?
__TJ_PF=1
ok "-print, a message of find's after the records (find: …): not an entry, the job's message (TJOB_ENTRIES 2 2 0, TJOB_LINES 1)" \
    '[[ $rc == 0 && "${TJOB_ENTRIES[*]}" == "2 2 0" && ${#TJOB_LINES[@]} == 1 && ${TJOB_LINES[0]} == "find: "* ]]' \
    "rc $rc TJOB_ENTRIES ${TJOB_ENTRIES[*]} TJOB_LINES [${TJOB_LINES[*]-}]"
tj_end
t_clean
tj_new
# (cancelled once find's pid is written and its records were read: they
# come before it, and a poll may run the hook before it reads them)
TICK='if [[ -s $R/f.pid && ${TJOB_ENTRIES[1]-} == 2 ]]; then tjob.cancel; fi'
FSLEEP=$R/f.pid PATH="$FB:$PATH" tjob.scan IP; rc=$?
TICK=''
t_gone "$R/f.pid"; g=$?
# TJOB_STATUS > 128; on the Windows runtimes 0 too: a find stopped in its exec of
# sleep ends only by tjob._kill's `kill -f`, whose status reads 0
ok "cancel in the middle of a scan: rc 1, st cancel, find killed (TJOB_STATUS > 128; 0 after a Windows runtime's kill -f), the records so far counted (TJOB_ENTRIES 2 2 0)" \
    '[[ $rc == 1 && ${__TJ_JOB[st]} == cancel && $g == 0 && -n ${TJOB_STATUS[0]-} && "${TJOB_ENTRIES[*]}" == "2 2 0" ]] && { (( TJOB_STATUS[0] > 128 )) || (( WIN && TJOB_STATUS[0] == 0 )); }' \
    "rc $rc st ${__TJ_JOB[st]} gone $g TJOB_STATUS [${TJOB_STATUS[*]}] TJOB_ENTRIES ${TJOB_ENTRIES[*]}"
t_reap
tj_end
__TJ_PF=''
tj_new
IR=("$SC/a b" "rel/x")
tjob.scan IR; rc=$?
IR=("-name" "x")
tjob.scan IR; rc2=$?
ok "a relative item, an item that would be a find option: rc 2, nothing run" '[[ $rc == 2 && $rc2 == 2 && ${#__TJ_O[@]} == 0 ]]' "$rc $rc2 ${#__TJ_O[@]}"
tj_end
tjob.scan IP; rc=$?
ok "tjob.scan without an open job: rc 3" '[[ $rc == 3 ]]' "$rc"
kt_test_section "011: the splitter"
A=()
for (( i = 0; i < 450; i++ )); do A+=("n$i"); done
tjob.split A
ok "450 items, the default 200 a batch: 0 200 400 450" '[[ "${TJOB_SPLIT[*]}" == "0 200 400 450" ]]' "${TJOB_SPLIT[*]}"
A=(a b c d e f g)
tjob.split A 3
ok "N 3: 0 3 6 7" '[[ "${TJOB_SPLIT[*]}" == "0 3 6 7" ]]' "${TJOB_SPLIT[*]}"
A=(123456789 123456789 123456789 123456789 123456789 123456789 123456789)
tjob.split A 100 35
ok "B 35 bytes, items of 9 (10 with the NUL): 3 a batch: 0 3 6 7" '[[ "${TJOB_SPLIT[*]}" == "0 3 6 7" ]]' "${TJOB_SPLIT[*]}"
printf -v L '%100s' ''
A=(a "${L// /x}" b)
tjob.split A 100 50
ok "an item over B: a batch alone (never split): 0 1 2 3" '[[ "${TJOB_SPLIT[*]}" == "0 1 2 3" ]]' "${TJOB_SPLIT[*]}"
A=($'\xc3\xa9\xc3\xa9' $'\xc3\xa9\xc3\xa9' $'\xc3\xa9\xc3\xa9' $'\xc3\xa9\xc3\xa9')
if [[ -n $U8 ]]; then
    LC_ALL=$U8 tjob.split A 100 10
    ok "bytes, not characters (a UTF-8 locale around it: $U8): 'éé' is 5, B 10 -> 2 a batch" '[[ "${TJOB_SPLIT[*]}" == "0 2 4" ]]' "${TJOB_SPLIT[*]}"
else
    tjob.split A 100 10
    ok "bytes, not characters: 'éé' is 5, B 10 -> 2 a batch (no UTF-8 locale here)" '[[ "${TJOB_SPLIT[*]}" == "0 2 4" ]]' "${TJOB_SPLIT[*]}"
fi
# a real run: 450 items with odd names at the edges, PRE (fa LOG) POST (--end)
A=()
for (( i = 0; i < 450; i++ )); do A+=("n$i"); done
A[0]='-lead' A[199]='with space' A[200]=$'new\nline' A[201]='' A[449]='$(x) *'
LOG=$TMP/fa.log
rm -f -- "$LOG"
PREA=(fa "$LOG") POSTA=(--end)
t_clean
tj_new
tjob.batches PREA POSTA A; rc=$?
ok "tjob.batches: 3 batches, weights 200 200 50" '[[ $rc == 0 && ${#__TJ_O[@]} == 3 && "${__TJ_W[*]}" == "200 200 50" && ${__TJ_JOB[tw]} == 450 ]]' "$rc ${#__TJ_O[@]} ${__TJ_W[*]}"
tj_run; rc=$?
G=()
mapfile -d '' -t G 2>/dev/null < "$LOG"
kt_test_start "the run: each tool got PRE's args, its items whole and in order, POST; all 450 (odd names too)"
want=() k=0
for (( b = 0; b < 3; b++ )); do
    want+=(@@)
    for (( i = b * 200; i < (b + 1) * 200 && i < 450; i++ )); do want+=("${A[i]}"); done
    want+=(--end)
done
if [[ $rc == 0 && ${#G[@]} == "${#want[@]}" ]]; then
    for (( i = 0; i < ${#G[@]}; i++ )); do if ! [ "${G[i]}" = "${want[i]}" ]; then k=$(( k + 1 )); fi; done
fi
if [[ $rc == 0 && ${#G[@]} == "${#want[@]}" && $k == 0 ]]; then kt_test_pass "${#G[@]} words"; else kt_test_fail "rc $rc ${#G[@]} words of ${#want[@]}, $k differ"; fi
tj_end
t_clean


tj_nostage
tj_untouched
