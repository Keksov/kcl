#!/usr/bin/env bash
# 070_PluginJobMore.sh - a plugin's jobs, what stage P3's critic found (the rest:
# 065_PluginJob.sh, 066_PluginJobEnd.sh): the quiet time counted from the job's
# first run; typed characters and a press that must not cancel; the percent of
# the bar; marks and Why by call; a member's own options; rows of the box.

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fm_testlib.sh"
fm_init "$(basename "$0" .sh)" "$@"
source "$FM_TESTS_DIR/fm_steplib.sh"
source "$FM_TESTS_DIR/fm_pluglib.sh"
source "$FM_TESTS_DIR/fm_tstlib.sh"
source "$FM_TESTS_DIR/fm_joblib.sh"

MSG0=1
W='wait w'
DOWN='key kbDown'
# (where the open panel is, two of its entries focused and marked)
IN=('run po 0 tst x' "$W")
# (`run WT=text WN=0` and then $SEEN: idle ticks until the screen holds the text,
# 400 of them at most)
SEEN='run if [[ "${__FV_VS_CH[*]}" != *"$WT"* ]] && (( ++WN < 400 )); then sleep 0.02; SI=$(( SI - 1 )) RESULT=evNothing; return 0; fi'
# gone - what a run has left in $TMP of its own
gone() { rm -f -- "$TMP/o" "$TMP/n"; }

kt_test_section "070: the quiet time is the job's, not a run's"
__FV_FM_PLL=300000
MANY='$this.Job many; local i; for (( i = 0; i < 25; i++ )); do tjob.add -- "$T_TOOL" 0.15 0; tjob.run || break; done; tjob.end'
fresh
jrun 'run T_READ_DO=$MANY' 'run po 0 tst x' "$W" 'run jb x'
rd JB_ "$TMP/jb.x"
boxes() { nbox; }
boxes
ok '25 short runs: the box comes' '[[ $REPLY -ge 1 && $RCS == 0 && -z $Q && $JB_ == $CLEAN ]]'
fresh
jrun 'run T_READ_DO=$MANY' 'run po 0 tst x' "$DOWN" 'key kbEsc'
ok 'a Down and then an Esc among them: cancelled' '[[ $RCS == 2 && -z $Q && $CALLS == "Open1 x|Read1 x|Close1|" ]]'
# (between the quiet time and 4 times it: no box after a key)
__FV_FM_PLL=2000000
fresh
jrun 'run T_READ_DO=$JOB T_WAIT=3' 'run po 0 tst x' "$DOWN" "$W" 'key kbShiftF9' 'run dump x'
loadd x
boxes
ok 'after a key the box waits 4 times as long, the key goes to the panel' '[[ $REPLY == 0 && $RCS == 0 && ${A0[I_FOC]} == 1 ]]'
# (the key counts for the runs that follow: together longer than the quiet time, far below 4 times it)
__FV_FM_PLL=3000000
# (runs for 5 s by the clock: longer than PLL, and well under 4 times that, on a slow machine too)
SOME='$this.Job some; local s=${EPOCHREALTIME//[!0-9]/}; while (( ${EPOCHREALTIME//[!0-9]/} - s < 5000000 )); do tjob.add -- "$T_TOOL" 0.15 0; tjob.run || break; done; tjob.end'
fresh
jrun 'run T_READ_DO=$SOME' 'run po 0 tst x' "$DOWN" "$W" 'key kbShiftF9' 'run dump x'
loadd x
boxes
ok 'a key in one run keeps the box back in the next ones' '[[ $REPLY == 0 && $RCS == 0 && ${A0[I_FOC]} == 1 ]]'

kt_test_section "070: what is typed or pressed for the panel does not cancel"
__FV_FM_PLL=1
fresh
jrun "run T_READ_DO=\$JOB; $HOLD" 'run po 0 tst x' 'type cd ..' 'key kbChar c' 'run : > "$FLAG"' "$W" 'run dump x'
loadd x
ok 'a typed `cd ..` and a `c`: the job ends' '[[ $RCS == 0 && -z $Q && ${A0[I_PL]} == tst && $CALLS == *"Title1 x|"* ]]'
__FV_FM_PLL=1000000
fresh
# (where the box's Cancel will be, at 80x24)
jrun "run T_READ_DO=\$JOB; $HOLD" 'run po 0 tst x' 'run MX=40 MY=13' 'down 1' 'up' 'key kbShiftF9' 'snap b' 'run : > "$FLAG"' "$W" 'run dump x'
loadd x
box b || :
ok 'a press before the box is there is dropped: the box comes, the job ends' '[[ $BT == "Tst list" && $RCS == 0 && -z $Q && ${A0[I_PL]} == tst ]]'
__FV_FM_PLL=1
KJ='run fv.fm.jobNew X; tjob.add -- "$T_TOOL" "@$FLAG" 0; r=0; fv.fm.jobRun || r=$?; printf %s "$r" > "$TMP/o"; fv.fm.jobEnd'
gone
fresh
jrun "run $HOLD" "$KJ" 'key kbChar  '
rd got "$TMP/o"
ok "kfm's own box: Space still presses Cancel" '[[ $got == 1 && -z $Q ]]'

kt_test_section "070: the percent of the bar"
# (the second of three is held: 33%)
PJ='$this.Job p; tjob.add -- "$T_TOOL" 0 0; for i in 1 2; do tjob.add -- "$T_TOOL" "@$FLAG" 0; done; tjob.run; tjob.end'
KP='run fv.fm.jobNew K; tjob.add -- "$T_TOOL" 0 0; for i in 1 2; do tjob.add -- "$T_TOOL" "@$FLAG" 0; done; fv.fm.jobRun; fv.fm.jobEnd'
# pct TITLE BAR ASCII STEP
pct() {
    fresh
    jrun "run FV_VIDEO_ASCII=$3; $HOLD" "$4" 'run WT=" 33%" WN=0' "$SEEN" 'snap b' 'run : > "$FLAG"' "$W" 'run FV_VIDEO_ASCII=0'
    box b || :
    ok "$1" "[[ \${BR[3]} == $2*' 33%' ]]"
}
for sz in 80x25 40x12; do
    SIZE=$sz
    pct "$sz: kfm's own job: the percent is there" '█' 0 "$KP"
    pct "$sz: a plugin's: the same" '█' 0 "run T_PICK_DO=\$PJ; po 0 tst x; fv.fm._plCall \"\${__FV_FM_PO[0]}\" Pick a b"
done
SIZE=80x24
fresh
jrun "run FV_VIDEO_ASCII=1; $HOLD" "$KP" 'run WT=" 33%" WN=0' "$SEEN" 'snap b' 'run : > "$FLAG"' "$W" 'run FV_VIDEO_ASCII=0'
ok 'ASCII mode: the same' 'grep -q "##::.* 33%" "$TMP/s.b" || grep -q "##*::* 33%" "$TMP/s.b"'

kt_test_section "070: the rows"
pick() {   # STEPS... - a panel of the plugin's, then its Pick runs $P
    gone
    fresh
    jrun "run T_PICK_DO=\$P; $HOLD" "${IN[@]}" 'run r=0; fv.fm._plCall "${__FV_FM_PO[0]}" Pick a b || r=$?; printf " rc%s %s" "$r" "$RESULT" >> "$TMP/o"' "$@"
    rd got "$TMP/o"
}
P='$this.Job w; tst_w() { [[ -e $FLAG ]] && return 1; tjob.progress 7 20; sleep 0.02; return 0; }; tjob.workAdd tst_w; tjob.run; tjob.end'
pick 'run WT="7 of 20" WN=0' "$SEEN" 'snap b' 'run : > "$FLAG"' "$W"
box b || :
ok 'a work batch alone that says how many: N of M and the bar' '[[ ${BR[2]} == "7 of 20" && ${BR[3]} == █*" 35%" ]]'
P='$this.Job w; tst_w() { [[ -e $FLAG ]] && return 1; sleep 0.02; return 0; }; tjob.workAdd tst_w; tjob.run; tjob.end'
pick 'run WT=" s" WN=0' "$SEEN" 'snap b' 'run : > "$FLAG"' "$W"
box b || :
ok 'one that does not: the seconds' '[[ ${BR[2]} == *" s" && -z ${BR[3]} ]]'
P='tst_nl() { :; }; $this.Job t; tjob.add -i -l tst_nl -- "$T_TOOL" 0 0; for i in 1 2; do tjob.add -i -l tst_nl -- "$T_TOOL" "@$FLAG" 0; done; tjob.run; tjob.end'
pick 'run WT="1 of 3" WN=0' "$SEEN" 'snap b' 'run : > "$FLAG"' "$W"
box b || :
ok 'three -i -l batches: the batches done count' '[[ ${BR[2]} == "1 of 3" ]]'
# (between two runs the box stays: its first row still names the tool)
P='$this.Job t; tjob.add -- "$T_TOOL" 0.5 0; tjob.run; snap_ between; tjob.end'
pick "$W"
box between || :
ok 'past the last batch: the name of the last tool' '[[ ${BR[1]} == zqlist ]]'
# (_jshow keeps the caller's RESULT and REPLY)
P='tst_sh() { RESULT=aa REPLY=bb; fv.fm._jshow; printf %s "$RESULT$REPLY" > "$TMP/n"; }; $this.Job t; tjob.add -l tst_sh -- sh -c "sleep 0.5; echo z"; tjob.run; tjob.end'
pick "$W"
rd got "$TMP/n"
ok "the box's rows leave RESULT and REPLY alone" '[[ $got == aabb ]]'
# (a second job of one call: the first one's box is gone with it)
P='$this.Job a; tjob.add -- "$T_TOOL" 0.5 0; tjob.run; tjob.end; $this.Job b; tjob.add -- "$T_TOOL" "@$FLAG" 0; tjob.run; tjob.end'
pick 'run if [[ ${__FV_FM_JB[title]} != b ]]; then SI=$(( SI - 1 )) RESULT=evNothing; return 0; fi' 'run WT=zqlist WN=0' "$SEEN" 'snap b' 'run : > "$FLAG"' "$W"
box b || :
ok 'the second job has a box of its own' '[[ $BT == b ]]'
fresh
jrun 'run T_READ_DO=$JOB T_JTITLE=-s; '"$HOLD" 'run po 0 tst x' 'snap b' 'run : > "$FLAG"' "$W"
box b || :
ok 'a title `-s` is a title' '[[ $BT == -s && $RCS == 0 ]]'

kt_test_section "070: marks and Why by call"
# (a member here goes to another place of its own object: Has serves it)
IN+=('run T_HAS_RC=0')
P='$this.Job a; tjob.add -- "$F_TOOL" 3 boom; tjob.run; tjob.end; fv.fm._goPlace 0 tst:y; $this.Why; kk._return "$RESULT"; return 1'
pick "$W" "$W"
ok 'a job fails, a place gone to with no job: Why tells it' '[[ $got == " rc1 boom" ]]'
P='$this.Job a; tjob.add -- "$F_TOOL" 3 boom; tjob.run; tjob.end; T_WAIT=0 T_STATUS=3 T_MSG=nested T_READ_DO=tst_job; fv.fm._goPlace 0 tst:y; $this.Why; kk._return "[$RESULT]"; return 1'
pick "$W" "$W"
ok 'a job in the nested call: Why is empty' '[[ $got == " rc1 []" ]]'
P='$this.Job a; tjob.add -- "$F_TOOL" 3 boom; tjob.run; tjob.end; fv.fm.jobNew K; tjob.add -- "$F_TOOL" 3 other; tjob.run; fv.fm.jobEnd; $this.Why; kk._return "[$RESULT]"; return 1'
pick "$W" "$W"
ok "a job of kfm's in between: the same" '[[ $got == " rc1 []" ]]'
P='$this.Job a; tjob.add -- "$T_TOOL" "@$FLAG" 0; tjob.run; tjob.end; fv.fm._can 0 delete; $this.Job b; printf "job%s" $? >> "$TMP/o"; tjob.end'
pick 'key kbEsc' "$W"
ok 'an Esc, a nested Can, a second Job: rc 1, the call a 2' '[[ $got == "job1 rc2 "* ]]'
P='T_READ_DO=$JOB; fv.fm._goPlace 0 tst:y; kk._return "my reason"; return 1'
pick 'key kbEsc' "$W"
ok "an Esc in a nested Read, Pick rc 1: the reason counts" '[[ $got == " rc1 my reason" ]]'
P='$this.Job a; tjob.add -- "$T_TOOL" "@$FLAG" 0; tjob.run'
pick 'key kbEsc' "$W"
ok 'an Esc in a job of Pick: rc 2' '[[ $got == " rc2 "* ]]'
fresh
jrun "run $HOLD" "${IN[@]}" 'run fv.fm._focus 0 zq_dir; T_ENTER_DO="tst_job || :"; all a; peek a' 'key kbEnter' 'key kbEsc' 'run all b; peek b; jb x'
rd JB_ "$TMP/jb.x"
ok 'an Esc in a job of Enter: nothing entered' 'same_all a b && [[ -z $Q && $CALLS == "Open1 x|Read1 x|Title1 x|Enter1 x zq_dir|Close1|" && $JB_ == $CLEAN ]]'

kt_test_section "070: a member's own options"
fresh
jrun "run $HOLD; T_READ_DO='set -o posix; tst_job || :'" 'run po 0 tst x' 'key kbEsc' 'run [[ -o posix ]] && : > "$TMP/n"; set +o posix'
boxes
ok 'under set -o posix: the box, and Esc cancels' '[[ $REPLY == 1 && $RCS == 2 && -z $Q ]]'
P='unset -f fv.fm._jonrm; $this.Job x; printf "job%s" $? >> "$TMP/o"; tjob.isOpen; printf " open%s" $? >> "$TMP/o"'
pick "$W" "$W"
ok "tjob refuses kfm's function: no job, rc 1" '[[ $got == "job1 open1 rc0"* ]]'
P='tst_f() { kk._return val; }; tst_ln() { local a; a=$(tst_f); printf "[%s]" "$a" >> "$TMP/n"; }; $this.Job j; tjob.add -l tst_ln -- "$T_TOOL" 0.5 0; tjob.run; tjob.end'
pick "$W"
rd got "$TMP/n"
ok 'a func read by $( ) in a function of tjob.add -l' '[[ $got == "[val][val][val]" ]]'
# (a last line without a line feed is given to the function outside tjob's own IFS)
P='tst_o() { printf "%s %q|" "$-" "$IFS" > "$TMP/n"; }; set -u -C -a; IFS=:; $this.Job j; tjob.add -l tst_o -- sh -c "sleep 0.5; printf zq"; tjob.run; tjob.end'
pick "$W"
rd got "$TMP/n"
read -r f_ i_ <<< "${got%|}"
ok "the box's run has neither the member's IFS nor its options" '[[ -n $f_ && $f_ != *[uCa]* && $i_ == "\$'"'"' \t\n'"'"'" ]]'
kt_test_section "070: fv.fm._jwhy"
# why TITLE WANT BATCHES
why() {
    P="\$this.Job w; tjob.stage -p; $3; tjob.run; tjob.end; \$this.Why; printf '[%s]' \"\$RESULT\" > \"\$TMP/n\""
    pick "$W"
    rd got "$TMP/n"
    ok "$1" "[[ \$got == '[$2]' ]]"
}
why '126 with a line: whole' 'zqfail: Permission denied' 'tjob.add -- "$F_TOOL" 126 "zqfail: Permission denied"'
why 'a batch that never ran is not blamed' 'line' 'tst_cnl() { tjob.cancel; return 1; }; tjob.add -i -l tst_cnl -- "$F_TOOL" 0 line; tjob.add -- "$T_TOOL" 0 0'

kt_test_log "070_PluginJobMore.sh completed"
