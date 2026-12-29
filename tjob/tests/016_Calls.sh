#!/usr/bin/env bash
# Job - the calls of who runs a job: tjob.add's options, a work function, tjob.scan -d,
# tjob.get, tjob.state, tjob.keep, tjob.moved, the caller's own trap for USR1.
# FM_TJOB_FILE=FILE: that copy of the unit (tj_testlib.sh).

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/tj_testlib.sh"
tj_init "$0" "$@"
tj_tools
tj_scanfix

kt_test_section "016: the calls of who runs a job (tjob.add's options, tjob.get, tjob.keep, tjob.moved, USR1)"
t_clean
tj_new
tj_stage "$T"; S=$REPLY
# (the options: -o, -i, -l, each by itself)
: > "$R/o1"
REPLY=r0 RESULT=r1
tjob.add -o "$R/o1" -- sh -c 'echo out; echo err >&2'; rc=$?
ok "tjob.add keeps REPLY, RESULT is the batch's number" '[[ $rc == 0 && $REPLY == r0 && $RESULT == 0 ]]' "$rc $REPLY $RESULT"
tjob.count; n=$RESULT
t_go
ok "tjob.add -o FILE: the tool's stdout in FILE, its stderr the job's message; tjob.count: how many" \
    '[[ $RC == 0 && $n == 1 && $(< "$R/o1") == out && "${TJOB_LINES[*]}" == err && ${TJOB_STATUS[0]} == 0 ]]' "rc $RC n $n [$(< "$R/o1")] TJOB_LINES [${TJOB_LINES[*]-}]"
tj_end
t_clean
tj_new -s
tjob.add -i -- "${F[@]}" p:'a -> b\n' exit:3
jb p:'c -> d\n' "touch:$R/i2"
t_go; y=$REPLY
ok "tjob.add -i: a status of 3 is recorded, no failure of the job (REPLY 0, a -s job goes on); a line with ' -> ' of it is a message, no progress" \
    '[[ $RC == 0 && $y == 0 && "${TJOB_STATUS[*]}" == "3 0" && ${__TJ_JOB[fail]} == 0 && -e $R/i2 && "${TJOB_LINES[*]}" == "a -> b" && ${__TJ_JOB[n]} == 1 ]]' \
    "rc $RC $y TJOB_STATUS [${TJOB_STATUS[*]}] fail ${__TJ_JOB[fail]} TJOB_LINES [${TJOB_LINES[*]-}] n ${__TJ_JOB[n]}"
jb exit:3
t_go
ok "… without -i the same status stops it (rc 2)" '[[ $RC == 2 && ${__TJ_JOB[fail]} == 1 ]]' "rc $RC fail ${__TJ_JOB[fail]}"
t_clean
LG=()
t_lf() { if [[ $1 == no* ]]; then return 1; fi; LG+=("$1"); }
tj_new
tjob.add -l t_lf -- "${F[@]}" p:'one -> 1\nno, not mine\ntwo\r\n\nthree' exit:4
jb p:'four\n'
tjob.add -i -l t_lf -- "${F[@]}" p:'five\nno more\n' exit:4
t_go; y=$REPLY
ok "tjob.add -l FUNC: FUNC gets each line of that batch (a CR at the end dropped), one it says rc 1 to is a message, as are the other batches' lines; the status counts, with -i it does not" \
    '[[ $RC == 0 && $y == 1 && "$(printf "%s|" "${LG[@]}")" == "one -> 1|two|three|five|" && "$(printf "%s|" "${TJOB_LINES[@]}")" == "no, not mine|four|no more|" && "${TJOB_LINES_BATCH[*]}" == "0 1 2" && ${__TJ_JOB[n]} == 0 ]]' \
    "rc $RC $y LG [$(printf "%s|" "${LG[@]}")] TJOB_LINES [$(printf "%s|" "${TJOB_LINES[@]}")] TJOB_LINES_BATCH [${TJOB_LINES_BATCH[*]}] n ${__TJ_JOB[n]}"
tj_end
# (all of it, in another order, by a work function)
CD=$T/cdir
mkdir -p -- "$CD"
tjob.hold "$CD"; CF=$RESULT
t_clean
: > "$R/o2"
WR=() WB=''
t_wadd() {
    tjob.add -k -i -o "$R/o2" -w 5 -c "$CD" "$CF" sh -c 'pwd -P'; WR+=("$?") WB=$RESULT
    tjob.progress 1 1
    return 1
}
tj_new
jb p:'x\n'
t_go
tjob.work t_wadd; rc=$?
ok "tjob.add -k -i -o -w -c by a work function (any order, no --): added to the running job, run after it, in its folder, -k and the weight kept" \
    '[[ $rc == 0 && "${WR[*]}" == 0 && ${TJOB_STATUS[WB]} == 0 && ${__TJ_CK[WB]} == 1 && ${__TJ_W[WB]} == 5 && $(< "$R/o2") -ef $CD ]]' \
    "rc $rc WR [${WR[*]}] b $WB TJOB_STATUS [${TJOB_STATUS[*]}] __TJ_CK [${__TJ_CK[WB]-}] __TJ_W [${__TJ_W[*]}] o2 [$(< "$R/o2")] TJOB_LINES [${TJOB_LINES[*]-}]"
# (from outside while the job runs: before any work function and after one)
for x in 0 1; do
    t_clean
    tj_new
    if (( x )); then tjob.work t_wadd || :; fi
    jb "touch:$R/up" sleep:0.4
    tjob.count; n=$RESULT OA=''
    TICK='if [[ -e $R/up && -z $OA ]]; then OA=0; jb p:"late\n" || OA=$?; tjob.workAdd t_wadd || OA+=$?; fi'
    t_go
    TICK=''
    tjob.count
    ok "tjob.add and tjob.workAdd while the job runs, not from its work function$( (( x )) && echo ', one having run before'): rc 2, nothing added" \
        '[[ $RC == 0 && $OA == 22 && $RESULT == "$n" ]]' "rc $RC OA [$OA] batches $RESULT of $n"
done
if [[ -n $CF ]]; then exec {CF}<&-; fi
# (malformed; BF an fd on the folder T: what is wrong is only what is meant)
t_clean
tjob.hold "$T"; BF=$RESULT
bad=''
bads() {
    tjob.count; local n=$RESULT r=0
    REPLY=r0 RESULT=r1
    tjob.add "$@" || r=$?
    if ! [[ $r == 2 && $REPLY == r0 && -z $RESULT && ${#__TJ_O[@]} == "$n" && ${#__TJ_OF[@]}${#__TJ_LF[@]}${#__TJ_CD[@]} == 000 && ${#__TJ_HO[@]}${#__TJ_HC[@]}${#__TJ_HF[@]} == 000 && ${__TJ_JOB[tw]} == 1 ]]; then bad+=" [$*]:$r"; fi
}
tj_new
jb p:'x\n'
bads
bads --
bads -w
bads -w x ft
bads -w '' ft
bads -w -1 ft
bads -o
bads -o '' ft
bads -i -l t_nosuch -- ft
bads -l '' ft
bads -o "$R/o" -l t_lf -c "$T"
bads -o "$R/o" -l t_lf -c "$T" x -- ft
bads -o "$R/o" -l t_lf -c '' "$BF" -- ft
bads -c "$T" 0 -- ft
bads -o "$R/o" -l t_lf
bads -o "$R/o" -l t_lf -c "$T" "$BF" -z ft
bads -o "$R/o" -l t_lf -- A=b ft
bads -o "$R/o" -l t_lf -- -x
bads -P
bads -P t_nosuch -- ft
bads -p '' ft
bads -c "$T" "$BF" -q t_nosuch -- ft
bads -q t_lf -- ft
bads -P t_lf -p t_lf -- A=b ft
tjob.workAdd t_nosuch && bad+=' tjob.workAdd'
if [[ -n $BF ]]; then exec {BF}<&-; fi
t_go
ok "a malformed tjob.add: rc 2, nothing of it added, RESULT '', REPLY kept, the job runs what it had" '[[ -z $bad && $RC == 0 && "${TJOB_STATUS[*]}" == 0 ]]' "$bad rc $RC TJOB_STATUS [${TJOB_STATUS[*]}]"
tjob.cancel
r=0; jb p:'x\n' || r=$?
ok "… and one of a cancelled job, and with no job: rc 2" '[[ $r == 2 ]] && tjob.isCancelled && tjob.isOpen && tj_end && ! tjob.isOpen && { r=0; jb p:x || r=$?; (( r == 2 )); }' "$r"

# (tjob.scan -d)
t_clean
SDW=1; if ! stat -c %d / >/dev/null 2>&1; then SDW=2; fi
JPS1=$__TJ_PF
__TJ_PF=0
tj_new; tjob.scan IP; w="$? ${TJOB_ENTRIES[*]}|${TJOB_MOUNTS[*]}"; tj_end
tj_new; tjob.scan -d "$SDW" IP; w+="/$? ${TJOB_ENTRIES[*]}|${TJOB_MOUNTS[*]}"; tj_end
tj_new
r=''; for x in 3 x 12; do tjob.scan -d "$x" IP; r+=$?; done; tjob.scan -d 1; r+=$?
n=${#__TJ_O[@]}
tj_end
__TJ_PF=$JPS1
ok "tjob.scan -d HOW without -printf: the devices read as HOW says (TJOB_MOUNTS 0 0 0), without it not; another HOW, no ITEMS: rc 2, nothing run" \
    '[[ $w == "0 4 1 0|  /0 4 1 0|0 0 0" && $r == 2222 && $n == 0 ]]' "[$w] r $r n $n"

# (what the job knows)
t_clean
tj_new
tj_stage "$T"; S=$REPLY
tjob.folder; D=$RESULT REPLY=r1 w=''
for x in state stage mfd lost lines ents dirs sm; do RESULT=x; tjob.get "$x"; w+="$?$RESULT|"; done
for x in nosuch '' st T title; do RESULT=x; tjob.get "$x"; w+="$?$RESULT|"; done
ok "tjob.get: state, stage, mfd, lost, lines, ents, dirs, sm; another key (no key, one of the runner's own): rc 2, RESULT ''; REPLY kept" \
    '[[ $w == "0new|0$S|0$D|00|00|0|00|00|2|2|2|2|2|" && $REPLY == r1 ]]' "[$w] $REPLY"
# (a cancel, tjob.keep)
t_keep() { : > "$S/staged"; jb "touch:$R/up" "sleep:$LONG"; TICK='if [[ -e $R/up ]]; then tjob.cancel; fi'; t_go; TICK=''; }
REPLY=r0; tjob.keep; r=$?; tjob.keep x; r+=$? y=$REPLY; tjob.keep ''; r+=$?
t_keep; a=0; if [[ -e $S/staged ]]; then a=1; fi
tj_end; rc=$?
ok "tjob.keep: a cancel leaves the staging folder and what is in it, tjob.end removes it; another word: rc 2, nothing changed" \
    '[[ $r == 022 && $y == r0 && $RC == 1 && $a == 1 && $rc == 0 && ! -e $S ]]' "$r $y rc $RC there $a end $rc"
r=0; tjob.keep || r=$?
t_clean
tj_new
tj_stage "$T"; S=$REPLY
tjob.keep 1; tjob.keep 0
t_keep; a=0; if [[ -e $S ]]; then a=1; fi
tj_end
ok "tjob.keep 0: a cancel removes it again; tjob.keep without a job: rc 2" '[[ $RC == 1 && $a == 0 && $r == 2 ]]' "rc $RC there $a $r"
t_clean
tj_new
tj_stage "$T"; S=$REPLY
t_keep; a=0; if [[ -e $S ]]; then a=1; fi
tj_end
ok "… and so it does in the next job (no tjob.keep)" '[[ $RC == 1 && $a == 0 ]]' "rc $RC there $a"

# (tjob.moved)
# mj — a job staged in T/m1, a file and its own folder in the staging folder: S its path, N its name, D the folder's name
mj() { t_clean; rm -rf -- "$T/m1" "$T/m2" "$T/m3"; mkdir -- "$T/m1" "$T/m2"; tj_new; tj_stage "$T/m1"; S=$REPLY N=${REPLY##*/}; tjob.folder; D=${RESULT##*/}; : > "$S/staged"; }
mj
REPLY=r0; tjob.moved "$T/m1"; r=$? y=$REPLY
tjob.get stage; a=$RESULT; tjob.get mfd; b=$RESULT
tjob.moved ''; r+=$?
tj_end; rc=$?
ok "tjob.moved to the same folder: rc 0, nothing changed, REPLY kept, tjob.end removes the staging folder; no DIR: rc 2" \
    '[[ $r == 02 && $y == r0 && $a == "$S" && $b == "$S/$D" && $rc == 0 && ! -e $S ]]' "$r $y [$a] [$b] end $rc"
mj
mv -- "$T/m1" "$T/m3"
tjob.moved "$T/m3"; r=$?
tjob.get stage; a=$RESULT; tjob.get mfd; b=$RESULT c=0
if [[ -e $a/staged ]]; then c=1; fi
tj_end; rc=$?
ok "tjob.moved after the target folder was renamed: the staging folder and the job's own in it followed, tjob.end removes it there" \
    '[[ $r == 0 && $a == "$T/m3/$N" && $b == "$T/m3/$N/$D" && $c == 1 && $rc == 0 && -d $T/m3 && ! -e $T/m3/$N ]]' "$r [$a] [$b] $c end $rc"
# mjno WHAT — S still where it was, nothing of m2's removed, tjob.end refuses
mjno() {
    tjob.moved "$T/m2"; r=$?
    tjob.get stage; a=$RESULT x=0
    if tjob.isStage "$S"; then x=1; fi
    if tjob.isStage "$T/m2/$N"; then x=2; fi
    tj_end; rc=$? y=$REPLY
    ok "tjob.moved to a folder that $1: rc 1, not followed; neither is removed (tjob.end: refused)" '[[ $r == 1 && $a == "$S" && $x == 0 && $rc == 1 && $y == refused ]] && '"$2" "$r [$a] $x end $rc $y"
}
mj
mjno 'has no such staging folder' '[[ -z $(ls -A "$T/m2") ]]'
mj
mkdir -- "$T/m2/$N"; : > "$T/m2/$N/keep"
mjno "has a folder of its name without the job's own in it" '[[ -e $T/m2/$N/keep ]]'
mj
mkdir -- "$O/mv-victim" "$O/mv-victim/$D"
if mkl "$T/m2/$N" "$O/mv-victim"; then
    mjno 'has a link of its name' '[[ -d $O/mv-victim/$D ]]'
    rm -f -- "$T/m2/$N" 2>/dev/null || rmdir -- "$T/m2/$N" 2>/dev/null
else kt_test_start "tjob.moved to a folder that has a link of its name"; kt_test_pass "SKIP: ENV no link could be made here"; fi
t_clean
rm -rf -- "$T/m1" "$T/m2" "$T/m3" "$CD"
r=0; tj_new; tjob.moved "$T" || r=$?; tj_end
ok "tjob.moved in a job without a target folder: rc 2" '[[ $r == 2 ]]' "$r"
# (the watchdog told of it: the shell killed outright after the target folder was renamed and tjob.moved called with DIR)
# mk DIR — that; WM what the shell told the watchdog in tjob.moved
mk() {
    t_clean; rm -rf -- "$T/m1" "$T/m2" "$T/m3" "$R0/mk" "$R0/mk.wd"; mkdir -- "$T/m1" "$T/m2"
    (
        trap - EXIT
        tj_new; tj_stage "$T/m1"; N=${REPLY##*/}; tjob.folder; : > "$T/m1/$N/staged"
        mv -- "$T/m1" "$T/m3"
        mkdir -- "$T/m2/$N"; : > "$T/m2/$N/keep"
        eval "t_wm_$(declare -f tjob._wd)"
        tjob._wd() { printf '%s\n' "$1" >> "$R0/mk.wd"; t_wm_tjob._wd "$@"; }
        : > "$R0/mk.wd"
        tjob.moved "$1" || :
        printf '%s' "$N" > "$R0/mk"
        while :; do sleep 0.1; done
    ) </dev/null >/dev/null 2>&1 &
    bg=$!
    for (( i = 0; i < 400; i++ )); do [[ -s $R0/mk ]] && break; sleep 0.05; done
    { kill -KILL "$bg"; wait "$bg"; } 2>/dev/null
    N=$(cat "$R0/mk") WM=$(cat "$R0/mk.wd")
    for (( i = 0; i < ${2:-200}; i++ )); do [[ -e $T/m3/$N ]] || break; sleep 0.05; done
}
mk "$T/m3"
ok "… followed, and the shell killed outright: the watchdog, told the new path, removes the staging folder there" \
    '[[ -n $N && $WM == "s $T/m3/$N" && -d $T/m3 && ! -e $T/m3/$N && -e $T/m2/$N/keep ]]' "[$N] [$WM] $(ls -A "$T/m3")"
mk "$T/m2" 30
ok "… not followed: the watchdog is told nothing, and nothing is removed, neither there nor in the folder named" \
    '[[ -n $N && -z $WM && -e $T/m3/$N/staged && -e $T/m2/$N/keep ]]' "[$N] [$WM] $(ls -A "$T/m2" "$T/m3")"
mk "$T" 1
ok "… nor for a folder with nothing of that name in it" '[[ -n $N && -z $WM && -e $T/m3/$N/staged ]]' "[$N] [$WM] $(ls -A "$T/m3")"
rm -rf -- "$T/m1" "$T/m2" "$T/m3"

# (the caller's own trap for USR1)
UU=0
trap 'UU=$(( UU + 1 ))' USR1
w=$(trap -p USR1)
t_clean
tj_new; jb p:'x\n'; t_go
a=$(trap -p USR1)
tj_end
y=$(trap -p USR1)
kill -USR1 "$BASHPID"
ok "the caller's trap for USR1: the job's own while a job is open, the caller's again after tjob.end, and it runs" '[[ $RC == 0 && $a != "$w" && $y == "$w" && $UU == 1 ]]' "rc $RC [$a] [$y] UU $UU"
tj_new; jb p:'x\n'
exec() { builtin exec {__tj_w}>&-; return 1; }
tjob._wdon
unset -f exec
y=$(trap -p USR1)
tj_end
ok "… and after a watchdog that does not start" '[[ $y == "$w" && $(trap -p USR1) == "$w" ]]' "[$y]"
( tj_new; jb p:'x\n'; t_go; tj_end; trap -p USR1 > "$R/trap.sub"; trap 'x=1' USR1; tj_new; jb p:'x\n'; t_go; tj_end; trap -p USR1 >> "$R/trap.sub" )
y=$(< "$R/trap.sub")
ok "… in a subshell: the parent's trap, not active there, is not set by it; the subshell's own is" "[[ \$y == \"trap -- 'x=1' SIGUSR1\" || \$y == \"trap -- 'x=1' USR1\" ]]" "[$y]"
trap '' USR1
tj_new; jb p:'x\n'; t_go; tj_end
y=$(trap -p USR1)
trap - USR1
ok "… and an ignored one stays ignored" '[[ $RC == 0 && $y == "trap -- '"''"' "* ]]' "rc $RC [$y]"
t_clean

kt_test_section "016: what a drawing of the job reads (tjob.state)"
t_clean
declare -A ST=()
# st - REPLY = kind, n, of of the state
st() { tjob.state ST; REPLY="${ST[kind]} ${ST[n]}/${ST[of]}"; }
tj_new
tjob._add 0 10 cp; tjob._add 0 10 cp
__TJ_JOB[q]=0 __TJ_JOB[tool]=cp
st; w="$REPLY, "
tjob._line "'x' -> 'S/one'"; st; w+="$REPLY ${ST[cur]} ${ST[lines]}, "
__TJ_JOB[dw]=10; st; w+="$REPLY, "
__TJ_JOB[dw]=99; st; w+="$REPLY"
ok "a tool's batch: n the progress lines, at least the weight done, at most the job's" \
    "[[ \$w == \"tool 0/20, tool 1/20 'x' -> 'S/one' 1, tool 10/20, tool 20/20\" ]]" "[$w]"
__TJ_JOB[dw]=10
__TJ_JOB[q]=1 __TJ_JOB[sj]=2 __TJ_JOB[ents]=7 __TJ_I=(a b c d); st; w="$REPLY ${ST[ents]}, "
__TJ_JOB[q]=2 __TJ_JOB[m0]=4; st; w+="$REPLY, "
__TJ_JOB[q]=3; tjob.progress 5 3; st; w+="$REPLY, "
__TJ_JOB[q]=4; st; w+="${REPLY%% *}"
ok "a scan's the items reached, an inner one's the weight done since tjob.progressBase, a work batch's tjob.progress's; an own one's kind" \
    '[[ $w == "scan 3/4 7, inner 6/16, work 5/5, own" ]]' "[$w]"
t_clean

tj_nostage
tj_untouched
