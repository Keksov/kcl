#!/usr/bin/env bash
# CopyTree - a real `cp -R -P -p -v` job over a tree into the staging folder, whole and
# cancelled.
# FM_TJOB_FILE=FILE: that copy of the unit (tj_testlib.sh).

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/tj_testlib.sh"
tj_init "$0" "$@"

kt_test_section "018: a real cp -v job (a cp that is slow to start each item)"
t_clean
CS=$T/cpsrc
mkdir -p -- "$CS/d1/e"
printf aa > "$CS/d1/a"; printf bbb > "$CS/d1/b"; printf t > "$CS/top"
tj_sum "$CS" CSM
# (0.8 s an item: the cancel below comes from a headless poll, one each 0.25 s, and must fall before the second item)
tj_slow_cp "$TMP/slow" 0.8 || exit 1
tj_new
tj_stage "$T"; S=$REPLY
IC=("$CS/d1" "$CS/top")
tjob.scan IC
PREC=(cp -R -P -p -v --) POSTC=("$S/")
tjob.batches -s PREC POSTC IC
PATH="$TMP/slow:$PATH" tj_run; rc=$?
tj_sum "$CS" CSM2
kt_test_start "cp -R -P -p -v into the staging folder: rc 0, a progress line per entry (= the scan's count), the copy whole, the sources as they were"
if [[ $rc == 0 && "${TJOB_STATUS[*]}" == "0 0" && "${__TJ_Q[*]}" == "1 0" && ${__TJ_JOB[n]} == "${__TJ_JOB[ents]}" && ${#TJOB_LINES[@]} == 0 && -f $S/d1/b && -d $S/d1/e && -f $S/top && $CSM2 == "$CSM" ]]; then kt_test_pass "n ${__TJ_JOB[n]}, cur [${__TJ_JOB[cur]}]"
else kt_test_fail "rc $rc TJOB_STATUS ${TJOB_STATUS[*]} n ${__TJ_JOB[n]} ents ${__TJ_JOB[ents]} TJOB_LINES [${TJOB_LINES[*]-}]"; fi
tj_end
ok "… tjob.end: the staging folder and the copy in it gone" '[[ ! -e $S ]]'
tj_new
tj_stage "$T"; S=$REPLY
# (this job's own staging folder: the last one's is gone — a cp let start
# into it would make it again, outside every job)
POSTC=("$S/")
tjob.batches PREC POSTC IC
TICK='tj_slow_count "$TMP/slow/slow.log"; if (( REPLY >= 1 )); then tjob.cancel; fi'
: > "$TMP/slow/slow.log"
PATH="$TMP/slow:$PATH" tj_run; rc=$?
TICK=''
sleep 1.2
tj_slow_count "$TMP/slow/slow.log"; n=$REPLY
mapfile -t SL < "$TMP/slow/slow.log"
tj_sum "$CS" CSM2
t_stages; st=$REPLY
ok "cancelled after the first item started: rc 1, no item done, none started after, the staging folder gone (no .tj-job-* in T), the sources as they were" \
    '[[ $rc == 1 && $n == 1 && "${SL[*]}" != *done* && ! -e $S && -z $st && $CSM2 == "$CSM" ]]' "rc $rc n $n [${SL[*]}] stages [$st]"
tj_end


tj_nostage
tj_untouched
