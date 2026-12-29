#!/usr/bin/env bash
# Calls - every public call of ttreecmp, row by row of README.md's table: its status, its answer in
# RESULT ('' when it has none), REPLY kept, nothing printed; what a call that fails leaves in M and in
# the TTREECMP_ arrays; what the functions of the job (tjob.onWait) write into RESULT and REPLY reaches
# nobody. FM_TTREECMP_FILE=FILE: that copy of the unit (tc_testlib.sh).

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/tc_testlib.sh"
tc_init "$0" "$@"

tc_tree "$T/s" f:a/x=1 d:a/sub f:a/sub/y=22 f:b=333
tc_tree "$T/c" f:a/x=1 d:a/sub f:a/sub/y=2x f:b=4444
SRC=("$T/s/a" "$T/s/b" "$T/s/none") CPY=("$T/c/a" "$T/c/b" "$T/c/none") NONE=() P_i=(0) P_p=(.)
stale() { A_r=(/old) A_x=('') A_i=(0) A_p=('') A_k=(f) A_z=(1); }
full() { ttreecmp.compare OK_ OK_ - || return; (( ${#TTREECMP_VERDICT[@]} )); }
OK__r=(/tc-no/a) OK__x=('') OK__i=(0) OK__p=('') OK__k=(f) OK__z=(1)

# ---- with no job ----------------------------------------------------------------------
idle() {   # [STAGE]: 1 where there is a staging folder to ask in
    stale
    row 3 '' ttreecmp.read SRC A
    empty A
    __TC_JPV=''
    if (( ${1-0} && JPF0 )); then row 0 = ttreecmp.findPrints; else row 1 = ttreecmp.findPrints; fi
    __TC_JPV=1
    row 0 = ttreecmp.findPrints
    __TC_JPV=0
    row 1 = ttreecmp.findPrints
    __TC_JPV=$JPF0
    row 0 1 ttreecmp.compare OK_ OK2 -
}
OK2_r=(/tc-no/b) OK2_x=('') OK2_i=(0) OK2_p=('') OK2_k=(f) OK2_z=(1)
idle
done_ "without a job: read says 3 and M is empty; findPrints 1 when it would have to ask, else as it was asked; compare works"
row 0 '' ttreecmp.why 0
TTREECMP_VERDICT=()
row 2 '' ttreecmp.why 0
done_ "why: '' for a complete item; before any compare there is no item 0"

tj_new
idle
E=()
row 3 '' ttreecmp.read E A
done_ "a job without a staging folder: the same; for no items too"
tj_end
t_job
tjob.add -- true
idle 1
tj_run
done_ "batches waiting: the same, but findPrints can ask"
tj_end
idle
done_ "after tjob.end: the same"

# ---- in a job ---------------------------------------------------------------------------
tc_clean
t_job
__TC_JPV=''
if (( JPF0 )); then row 0 = ttreecmp.findPrints; else row 1 = ttreecmp.findPrints; fi
if [[ $__TC_JPV != "$JPF0" ]]; then bad+=" {__TC_JPV $__TC_JPV}"; fi
done_ "findPrints asks this find once (here: $JPF0)"
A_r=(/old) A_i=(1 2 3)
row 0 5 ttreecmp.read SRC A
row 0 5 ttreecmp.read CPY B
if [[ "${A_x[*]}" != '  gone' || "${A_r[*]}" != "${SRC[*]}" || ${#A_i[@]}${#A_p[@]}${#A_k[@]}${#A_z[@]} != 5555 ]]; then bad+=" {A: [${A_x[*]}] [${A_r[*]}]}"; fi
row 0 0 ttreecmp.read NONE Z
empty Z
row 0 0 ttreecmp.compare Z Z -
nothing
done_ "read: the number of entries, M's six arrays made; no items: 0 and an empty M"
AGAIN=("${A_i[*]}|${A_p[*]}|${A_k[*]}|${A_z[*]}")
row 0 5 ttreecmp.read A_r A
if [[ "${A_i[*]}|${A_p[*]}|${A_k[*]}|${A_z[*]}" != "$AGAIN" || "${A_r[*]}" != "${SRC[*]}" ]]; then bad+=" {[${A_r[*]}]}"; fi
done_ "read A_r A: a manifest read again by its own list of items"
# (item 0 is whole in this copy: contents of one size are not looked at)
row 0 1 ttreecmp.compare A B -
if [[ "${TTREECMP_VERDICT[*]}" != ' size=1 gone' || "${TTREECMP_EXTRA[*]}" != '0 0 0' ]]; then bad+=" {[${TTREECMP_VERDICT[*]}]}"; fi
row 0 '' ttreecmp.why 0
row 0 '1 of another size in the copy' ttreecmp.why 1
row 0 'it is no longer there' ttreecmp.why 2
row 0 1 ttreecmp.compare A B P
row 0 1 ttreecmp.compare -a 0 A B P
row 0 1 ttreecmp.compare -a -1 A B P
if [[ "${TTREECMP_VERDICT[*]}" != ' size=1 kept=1 gone' ]]; then bad+=" {[${TTREECMP_VERDICT[*]}]}"; fi
row 0 '1 of another size in the copy; 1 in the copy not put there by this job' ttreecmp.why 1
done_ "compare: the number of complete items; why: its words, several joined"

# every word of a verdict
full
TTREECMP_VERDICT=('gone copy-gone' unreadable error copy-unreadable copy-error alias alike missing=3 kind=4 'size=5 kept=6')
row 0 'it is no longer there; its copy could not be read whole' ttreecmp.why 0
row 0 'a folder in it cannot be read' ttreecmp.why 1
row 0 'it could not be read whole' ttreecmp.why 2
row 0 'its copy could not be read whole' ttreecmp.why 3
row 0 'its copy could not be read whole' ttreecmp.why 4
row 0 'its copy is the same file as another' ttreecmp.why 5
row 0 'too many copies alike to check' ttreecmp.why 6
row 0 '3 missing in the copy' ttreecmp.why 7
row 0 '4 of another kind in the copy' ttreecmp.why 8
row 0 '5 of another size in the copy; 6 in the copy not put there by this job' ttreecmp.why 9
for k in 10 '' x -1 ' 0' '0 ' 00 01 0x1 1+1 'TTREECMP_VERDICT[0]' 1234567890 99999999999999999999; do row 2 '' ttreecmp.why "$k"; done
row 2 '' ttreecmp.why
row 2 '' ttreecmp.why 0 1
( IFS=/; ttreecmp.why 9; printf %s "$RESULT" ) > "$TMP/sub" 2>&1
if [[ $(<"$TMP/sub") != '5 of another size in the copy; 6 in the copy not put there by this job' ]]; then bad+=" {IFS=/: $(<"$TMP/sub")}"; fi
done_ "why: each word; rc 2 for a K that is no item of the last compare, or no plain number"

# ---- a compare that fails has no answers, and no item for why ------------------------------
full; row 2 '' ttreecmp.compare A B; nothing 'no P'
row 2 '' ttreecmp.why 0
done_ "after a compare that failed why has no item 0"

# ---- cancelled --------------------------------------------------------------------------
tc_clean
t_job
TICK='tjob.cancel'
stale
FSLEEP=$R/f.pid PATH="$FB:$PATH" row 1 '' ttreecmp.read SRC A
empty A
TICK=''
full
stale
row 3 '' ttreecmp.read SRC A
empty A
tj_end
tc_clean
big() { local i; BA_r=(/tc-no/a) BA_x=('') BA_i=() BA_p=() BA_k=() BA_z=(); for (( i = 0; i < 12000; i++ )); do BA_i[i]=0 BA_p[i]=f$i BA_k[i]=f BA_z[i]=1; done; }
big
t_job
full
TICK='tjob.cancel'
row 1 '' ttreecmp.compare BA BA -
TICK=''
nothing cancelled
tj_end
done_ "cancelled: 1, M empty, the arrays of the compare empty; a cancelled job reads no more (3)"

# (a work function that does not come to its end - a fault of the runner's: never an answer)
saved=$(declare -f ttreecmp._mcw)
ttreecmp._mcw() { return 1; }
full && bad+=' {answered}'
row 1 '' ttreecmp.compare OK_ OK2 -
nothing 'the work not done'
eval "$saved"
saved=$(declare -f ttreecmp._mfw)
ttreecmp._mfw() { return 1; }
t_job
stale
row 3 '' ttreecmp.read SRC A
empty A
tj_end
eval "$saved"
done_ "the work not done to its end: compare 1, read 3, no answers"

# ---- what the job's own functions write ------------------------------------------------------
tc_clean
tjob.new -m tj
noisy() { while tjob.isRunning; do tjob.poll 1; RESULT=noise REPLY=noise; done; }
tjob.onWait noisy
tj_stage "$T"
row 0 5 ttreecmp.read SRC A
row 0 5 ttreecmp.read CPY B
row 0 1 ttreecmp.compare A B -
tj_end
done_ "a function of tjob.onWait that writes RESULT and REPLY: the answers are the calls' own, REPLY is kept"

# (each call by itself, in a function whose RESULT is local: the caller's is the caller's)
outer() { local RESULT=inner; ttreecmp.compare OK_ OK2 -; IN=$RESULT; }
RESULT=outer
outer
ok "a caller's own local RESULT gets the answer, the one above it is kept" '[[ $IN == 1 && $RESULT == outer ]]' "$IN $RESULT"

tc_clean
tj_nostage
tj_untouched
