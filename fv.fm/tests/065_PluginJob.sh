#!/usr/bin/env bash
# 065_PluginJob.sh - a plugin's Open and Read as jobs, by keys and boxes (stage
# P3; plan docs/dev/fm/plugins/PLAN.md §3.3, §3.6): after a failure or an Esc
# the panel is as it was; the box comes late, drops Space and Enter, shows the
# tool and the time; TFmPlugin.Why; what holds while the box is up. The ends
# (the end of input, signals, an error of bash's own): 066_PluginJobEnd.sh.
# The plugin is the tests' own (fm_tstplug.sh), its tools are fm_joblib.sh's.
#
# The driver's steps are read by the box too: a step that starts a job which
# ends by itself is followed by `wait`, which gives no event while it runs.

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fm_testlib.sh"
fm_init "$(basename "$0" .sh)" "$@"
source "$FM_TESTS_DIR/fm_steplib.sh"
source "$FM_TESTS_DIR/fm_pluglib.sh"
source "$FM_TESTS_DIR/fm_tstlib.sh"
source "$FM_TESTS_DIR/fm_joblib.sh"

MSG0=1
W='wait w'
DOWN='key kbDown'
# (where each case starts: a plugin's panel at x, two entries marked or focused)
AT=('run po 0 tst x' "$W" 'run fv.fm._focus 0 zq_notes' 'key kbIns' 'run fv.fm._focus 0 zq_dir')
# unchanged A B — both panels, and the places recorded, as at A
unchanged() { same_all "$1" "$2" && cmp -s "$TMP/p.$1" "$TMP/p.$2"; }
# (the box's count of a run, REPLY)
boxes() { nbox; }

kt_test_section "065: after a failure or an Esc the panel is as it was"
__FV_FM_PLL=1

# Open: the panel shows files
open_row() {   # TITLE CHECK STEP... — a po of a plugin whose Open runs a job
    local title=$1 chk=$2
    shift 2
    fresh
    jrun 'run all a' 'run peek a' "$@" 'run cat "$TLOG" > "$TMP/mid"' 'run all b' 'run peek b' 'run jb x' "$DOWN" 'run dump k'
    loadd k
    rd JB_ "$TMP/jb.x"
    rd MID "$TMP/mid"
    # (Close at the failure, not the one of kfm's end)
    ok "$title" "unchanged a b && [[ \$JB_ == \$CLEAN && \$MID == \"\$CALLS\" && \${A0[I_FOC]} == 1 ]] && $chk"
}
open_row 'Open: a tool fails: the reason once, no Close' \
    '[[ $Q == "msg Cannot open tst:x: boom|" && $CALLS == "Open1 x|" && $RCS == 1 ]]' \
    "run T_OPEN_DO=\$JOB T_STATUS=3 T_MSG=boom" 'run po 0 tst x' "$W"
open_row 'Open: Esc: no box, no Close' \
    '[[ -z $Q && $CALLS == "Open1 x|" && $RCS == 2 ]]' \
    "run T_OPEN_DO=\$JOB; $HOLD" 'run po 0 tst x' "$ESC"
open_row 'Open: Esc, and Open returns 0: Close once' \
    '[[ -z $Q && $CALLS == "Open1 x|Close1|" && $RCS == 2 ]]' \
    "run T_OPEN_DO='tst_job || :'; $HOLD" 'run po 0 tst x' "$ESC"
: > "$TMP/a.zip"
open_row 'Open good, Read: a tool fails: said once, Close once, no row of Source' \
    '[[ $Q == "msg Cannot read tst:x: boom|" && $CALLS == "Open1 x|Src1|Read1 x|Close1|" && $RCS == 1 ]]' \
    "run T_SRC=\$TMP/a.zip T_READ_DO=\$JOB T_STATUS=3 T_MSG=boom" 'run po 0 tst x' "$W" 'run printf %s "${#__FV_FM_SRP[@]}" > "$TMP/srp"'
rd SRP "$TMP/srp"
ok 'Open good, Read fails: no row of Source left' '[[ $SRP == 0 ]]'
open_row 'Open good, Read: Esc: nothing said, Close once' \
    '[[ -z $Q && $CALLS == "Open1 x|Src1|Read1 x|Close1|" && $RCS == 2 ]]' \
    "run T_SRC=\$TMP/a.zip T_READ_DO=\$JOB; $HOLD" 'run po 0 tst x' "$ESC" 'run printf %s "${#__FV_FM_SRP[@]}" > "$TMP/srp2"'
rd SRP "$TMP/srp2"
ok 'Open good, Read Esc: no row of Source left' '[[ $SRP == 0 ]]'

# (the mark of a cancel is one call's: the same again, without an Esc)
fresh
jrun "run $HOLD; T_READ_DO=\$JOB" 'run po 0 tst x' "$ESC" 'run T_WAIT=0' 'run po 0 tst x' "$W" 'run jb x' 'run dump x'
rd JB_ "$TMP/jb.x"
loadd x
ok 'after an Esc the next call is its own: the panel shows the plugin' '[[ -z $Q && $JB_ == $CLEAN && ${A0[I_PL]} == tst && ${A0[I_PD]} == x ]]'

# a plugin's panel: Enter, Up, a place of the history, Ctrl+R
FAIL='run T_READ_DO=$JOB T_STATUS=3 T_MSG=boom'
STOP="run T_READ_DO=\$JOB; $HOLD"
# in_row TITLE CHECK SETUP... — STEPS between `all a` and `all b` in KEYS
in_row() {
    local title=$1 chk=$2
    shift 2
    fresh
    jrun "${PRE_[@]}" "$@" 'run all a' 'run peek a' "${KEYS[@]}" 'run all b' 'run peek b' 'run jb x' "$DOWN" 'run dump k'
    loadd k
    rd JB_ "$TMP/jb.x"
    ok "$title" "unchanged a b && [[ \$JB_ == \$CLEAN && \$CALLS == *'Close1|' && \$CALLS != *Close1\\|*Close1* ]] && $chk"
}
for how in fail esc; do
    if [[ $how == fail ]]; then SET=$FAIL; DO=("$W"); else SET=$STOP; DO=("$ESC"); fi
    PRE_=("${AT[@]}")
    KEYS=("$ENTER" "${DO[@]}")
    if [[ $how == fail ]]; then
        in_row 'Enter, Read fails: rows, focus, marks and place as they were, said once' \
            '[[ $Q == "msg Cannot read tst:x/zq_dir: boom|" && $CALLS == *"Read1 x/zq_dir|Close1|" ]]' "$SET"
    else
        in_row 'Enter, Esc: the same, nothing said' '[[ -z $Q && $CALLS == *"Read1 x/zq_dir|Close1|" ]]' "$SET"
    fi
    PRE_=('run po 0 tst x/zq_dir' "$W" 'run fv.fm._focus 0 ..')
    KEYS=("$ENTER" "${DO[@]}")
    if [[ $how == fail ]]; then
        in_row 'Up, Read fails: the panel as it was, said once' '[[ $Q == "msg Cannot read tst:x: boom|" ]]' "$SET"
    else in_row 'Up, Esc: the panel as it was, nothing said' '[[ -z $Q ]]' "$SET"; fi
    PRE_=('run po 0 tst x' "$W" 'run fv.fm._focus 0 zq_dir' "$ENTER" "$W" 'run T_HAS_RC=0')
    KEYS=("$AD" "$ENTER" "${DO[@]}")
    if [[ $how == fail ]]; then
        in_row 'a place of the history, Read fails: said once' \
            '[[ $Q == "msg Cannot read tst:x: boom|" && $CALLS == *"Has1 x|Read1 x|Close1|" ]]' "$SET"
    else in_row 'a place of the history, Esc: nothing said' '[[ -z $Q && $CALLS == *"Has1 x|Read1 x|Close1|" ]]' "$SET"; fi
    PRE_=("${AT[@]}")
    KEYS=('key kbCtrlR' "${DO[@]}")
    if [[ $how == fail ]]; then
        in_row 'Ctrl+R, Read fails: rows, focus and marks stay, said once' \
            '[[ $Q == "msg Cannot read tst:x: boom|" && $CALLS == *"Read1 x fresh|Close1|" ]]' "$SET"
    else in_row 'Ctrl+R, Esc: the same, nothing said' '[[ -z $Q && $CALLS == *"Read1 x fresh|Close1|" ]]' "$SET"; fi
done

kt_test_section "065: a cancel of the plugin's own, and a member that ignores the user's"
# (a function of the job cancels it at the first line: rc 1 and the reason count)
OWN='tst_cnl() { tjob.cancel; return 1; }; $this.Job own; tjob.add -l tst_cnl -- "$F_TOOL" 0 line; tjob.run; tjob.end; kk._return "too many"; return 1'
fresh
jrun 'run T_READ_DO=$OWN' 'run po 0 tst x' "$W" 'run jb x'
rd JB_ "$TMP/jb.x"
ok 'a job the plugin cancels itself, then rc 1: the box with its reason' \
    '[[ $Q == "msg Cannot read tst:x: too many|" && $CALLS == "Open1 x|Read1 x|Close1|" && $RCS == 1 && $JB_ == $CLEAN ]]'
fresh
jrun "run $HOLD; T_READ_DO='tst_job || :; \$this.Job two; printf %s \$? >> \"\$TMP/j2\"; kk._return x; return 1'" 'run po 0 tst x' "$ESC" 'run jb x'
rd JB_ "$TMP/jb.x"
rd J2 "$TMP/j2"
boxes
ok "a second Job after the user's Esc: rc 1, no box; the call is a 2" \
    '[[ $J2 == 1 && $REPLY == 1 && -z $Q && $CALLS == "Open1 x|Read1 x|Close1|" && $RCS == 2 && $JB_ == $CLEAN ]]'
# (ignores the cancel: returns 0 with its arrays filled; returns 1 with a reason;
# ends the job itself or not)
IGN=('tst_job || :'
    'tst_job || :; kk._return reason; return 1'
    '$this.Job a; tjob.add -- "$T_TOOL" "@$FLAG" 0; tjob.run'
    '$this.Job a; tjob.add -- "$T_TOOL" "@$FLAG" 0; tjob.run; kk._return reason; return 1')
for i in "${!IGN[@]}"; do
    fresh
    jrun 'run all a' 'run peek a' "run $HOLD; T_READ_DO=\${IGN[$i]}" 'run po 0 tst x' "$ESC" 'run all b' 'run peek b' 'run jb x'
    rd JB_ "$TMP/jb.x"
    ok "a member that ignores the cancel ($i): as an Esc" \
        'unchanged a b && [[ -z $Q && $CALLS == "Open1 x|Read1 x|Close1|" && $RCS == 2 && $JB_ == $CLEAN ]]'
done

kt_test_section "065: the box comes late"
__FV_FM_PLL=60000000
fresh
jrun 'run T_READ_DO=$JOB T_WAIT=0.4' 'run po 0 tst x' "$W" 'run dump x'
boxes
loadd x
ok 'a short job: the box was never drawn, the listing is there' '[[ $REPLY == 0 && $RCS == 0 && ${A0[I_PL]} == tst ]]'
__FV_FM_PLL=1
fresh
jrun 'run T_READ_DO=$JOB' 'run po 0 tst x' "$W"
boxes
ok 'at once when the time is past' '[[ $REPLY -gt 0 && $RCS == 0 ]]'
__FV_FM_PLL=60000000
fresh
jrun "run T_READ_DO=\$JOB; $HOLD" 'run po 0 tst x' "$ESC"
boxes
ok 'an Esc as the first event brings the box at once, which cancels' '[[ $REPLY == 1 && $RCS == 2 && -z $Q ]]'
fresh
jrun "run T_READ_DO=\$JOB; $HOLD" 'run po 0 tst x' 'key kbCtrlC'
boxes
ok 'a Ctrl+C too' '[[ $REPLY == 1 && $RCS == 2 && -z $Q ]]'
fresh
jrun 'run T_READ_DO=$JOB T_WAIT=0.4' 'run po 0 tst x' "$DOWN" "$W" 'key kbShiftF9' 'run dump x'
boxes
loadd x
ok 'a Down in the quiet time reaches the panel when the job ends in time' '[[ $REPLY == 0 && $RCS == 0 && ${A0[I_FOC]} == 1 ]]'
__FV_FM_PLL=300000
fresh
jrun "run T_READ_DO=\$JOB; $HOLD" 'run po 0 tst x' "$DOWN" "$ESC" 'run dump x'
loadd x
ok 'an Esc after another key counts when the box comes: cancelled' '[[ $RCS == 2 && -z $Q && ${A0[I_PL]} == "" ]]'
__FV_FM_PLL=1
fresh
jrun "run T_READ_DO=\$JOB; $HOLD" 'run po 0 tst x' 'key kbChar  ' "$ENTER" 'key kbChar  ' 'run : > "$FLAG"' "$W" 'run dump x'
loadd x
ok 'Space and Enter do not press Cancel' '[[ $RCS == 0 && -z $Q && ${A0[I_PL]} == tst && $CALLS == *"Title1 x|"* ]]'
for how in Alt+C click; do
    fresh
    if [[ $how == Alt+C ]]; then k=('key kbAltC c'); else k=('at Cancel' 'down 1' 'up'); fi
    jrun "run T_READ_DO=\$JOB; $HOLD" 'run po 0 tst x' "${k[@]}" 'run dump x'
    loadd x
    ok "Cancel by $how" '[[ $RCS == 2 && -z $Q && ${A0[I_PL]} == "" ]]'
done

kt_test_section "065: two runs in one job, the second short, with the box of the first up"
__FV_FM_PLL=300000
TWICE_='$this.Job two; local i; for i in 1 2 3; do tjob.add -- "$T_TOOL" 1 0; tjob.run; tjob.add -- "$T_TOOL" 0.2 0; tjob.run; done; tjob.end'
fresh
jrun 'run T_READ_DO=$TWICE_' 'run po 0 tst x' "$W" 'run jb x' "$DOWN" 'run dump x'
rd JB_ "$TMP/jb.x"
loadd x
boxes
ok 'kfm lives, several times over' '[[ $RCS == 0 && -z $Q && $REPLY -ge 3 && $JB_ == $CLEAN && ${A0[I_PL]} == tst && ${A0[I_FOC]} == 1 ]]'
# (the second run ends between two polls of the box's: the step releases its tool,
# waits for it to be gone and lets the next step give no event, so an idle tick
# meets a job that is done; with a box that is not modal that would end kfm)
TW2='$this.Job two; tjob.add -- "$T_TOOL" 1 0; tjob.run; tjob.add -- "$T_TOOL" "@$FLAG" 0; tjob.run; tjob.end'
AT2='run if [[ $(grep -c . "$T_PIDS" 2>/dev/null) != 2 ]]; then SI=$(( SI - 1 )) RESULT=evNothing; return 0; fi; : > "$FLAG"; p=$(tail -n 1 "$T_PIDS"); for (( i = 0; i < 200; i++ )); do kill -0 "$p" 2>/dev/null || break; sleep 0.05; done'
fresh
jrun 'run T_READ_DO=$TW2' 'run po 0 tst x' "$AT2" "$W" 'run jb x' "$DOWN" 'run dump x'
rd JB_ "$TMP/jb.x"
loadd x
ok 'the second run ends at an idle tick: kfm lives' '[[ $RCS == 0 && -z $Q && $JB_ == $CLEAN && ${A0[I_PL]} == tst && ${A0[I_FOC]} == 1 ]]'
__FV_FM_PLL=1
# (the member ends its job itself and opens another: the first one's box is gone)
THEN='$this.Job a; tjob.add -- "$T_TOOL" 1 0; tjob.run; tjob.end; $this.Job b; tjob.add -- "$T_TOOL" 1 0; tjob.run; tjob.end'
fresh
jrun 'run T_READ_DO=$THEN' 'run po 0 tst x' "$W" "$W" 'run jb x' "$DOWN" 'run dump x'
rd JB_ "$TMP/jb.x"
loadd x
ok 'a second job of one call: no box of the first left' '[[ $RCS == 0 && $JB_ == $CLEAN && ${A0[I_FOC]} == 1 ]]'
# (Open and Read, each with a job)
fresh
jrun 'run T_OPEN_DO=$JOB T_READ_DO=$JOB T_WAIT=0.4' 'run po 0 tst x' "$W" "$W" 'run jb x' 'run dump x'
rd JB_ "$TMP/jb.x"
loadd x
boxes
ok 'Open, then Read, each with a job' '[[ $RCS == 0 && $REPLY == 2 && $JB_ == $CLEAN && ${A0[I_PL]} == tst && ${A0[I_ROWS]} == ".. zq_dir zq_notes zq_run.sh" ]]'

kt_test_section "065: a 2 of Has and Can"
fresh
jrun 'run po 0 tst x' 'run T_HAS_RC=2; r=0; fv.fm._goPlace 0 tst:y || r=$?; printf "%s %s" "$r" "$REPLY" > "$TMP/g"' 'run dump x'
rd g "$TMP/g"
loadd x
ok 'Has: nothing opened, no box' '[[ $g == "1 plugin" && -z $Q && $CALLS == "Open1 x|Read1 x|Title1 x|Has1 y|Close1|" && ${A0[I_PD]} == x ]]'
fresh
jrun 'run po 0 tst x' 'run T_CAN_RC=2; fv.fm._focus 0 zq_notes' 'key kbF8' 'key kbF7' 'key kbF3' 'snap b' 'run dump x'
box b || :
ok 'Can: refused, no box of any kind' '[[ -z $Q && $BW == 0 && $CALLS == *"Can1 delete x|Can1 mkdir x|Can1 view x|Close1|" ]]'
fresh
jrun 'run po 1 tst x' 'run T_CAN_RC=2; fv.fm._focus 0 zq_other' 'key kbF5' 'snap b' "$ESC"
box b || :
ok 'Can for the other panel: the box of F5 without a reason' '[[ -z $Q && $BT == Copy && ${BR[2]// /} == ▐?▌ && $TXT != *"Not into"* ]]'

kt_test_section "065: what the box shows"
fresh
jrun "run T_READ_DO=\$JOB; $HOLD" 'run po 0 tst x' 'snap b' 'run sleep 1.1' 'key kbShiftF9' 'snap c' 'run : > "$FLAG"' "$W"
box b || :
b1=${BR[1]} b2=${BR[2]} b3=${BR[3]} bt=$BT
box c || :
ok 'one batch: the title, the tool, the seconds, no bar' '[[ $bt == "Tst list" && $b1 == zqlist && $b2 =~ ^[0123456789]+\ s$ && -z $b3 && $RCS == 0 ]]'
ok 'the seconds go on without a line of the tool' '[[ ${BR[2]} =~ ^[0123456789]+\ s$ && ${BR[2]% s} -gt ${b2% s} && ${BR[2]% s} -ge 1 ]]'
# (each: the member's text T, the box while its job holds, CHECK)
for c in say sh prog inner count three; do
    case $c in
        say) T='$this.Job j; fv.fm._jbsay "loading"$'"'"'\n'"'"'it; tjob.add -- "$T_TOOL" "@$FLAG" 0; tjob.run; tjob.end'
            chk='[[ ${BR[1]} == "loading?it" && ${BR[2]} == *" s" ]]' t='what the plugin said, a control character `?`' ;;
        sh) T='$this.Job j; tjob.add -- sh -c "i=0; while [ ! -e \"\$1\" ] && [ \$i -lt 400 ]; do sleep 0.05; i=\$((i+1)); done" x "$FLAG"; tjob.run; tjob.end'
            chk='[[ -z ${BR[1]} && ${BR[2]} == *" s" ]]' t='a shell: no name' ;;
        prog) T='$this.Job j; tjob.add -- sh -c "echo \"a -> b/zq_prog\"; i=0; while [ ! -e \"\$1\" ] && [ \$i -lt 400 ]; do sleep 0.05; i=\$((i+1)); done" x "$FLAG"; tjob.run; tjob.end'
            chk='[[ ${BR[1]} == zq_prog ]]' t='a progress line' ;;
        inner) T='$this.Job j; tjob.add -i -- "$T_TOOL" "@$FLAG" 0; tjob.run; tjob.end'
            chk='[[ ${BR[1]} == zqlist && ${BR[2]} == *" s" && -z ${BR[3]} ]]' t='an -i batch as any other' ;;
        count) T='tst_nl() { :; }; $this.Job j; tjob.add -i -l tst_nl -- "$T_TOOL" "@$FLAG" 0; tjob.run; tjob.end'
            chk='[[ ${BR[1]} == zqlist && ${BR[2]} == *" s" && -z ${BR[3]} ]]' t='-i -l as any other' ;;
        three) T='$this.Job j; local i; for i in 1 2 3; do tjob.add -- "$T_TOOL" "@$FLAG" 0; done; tjob.run; tjob.end'
            chk='[[ ${BR[1]} == zqlist && ${BR[2]} == "0 of 3" && ${BR[3]} == ░* ]]' t='three batches: N of M and the bar' ;;
    esac
    fresh
    # (the progress line: idle ticks until it is on the screen, 400 at most)
    S_='run sleep 0.3'
    if [[ $c == prog ]]; then S_='run if [[ "${__FV_VS_CH[*]}" != *zq_prog* ]] && (( ++WN < 400 )); then sleep 0.02; SI=$(( SI - 1 )) RESULT=evNothing; return 0; fi'; fi
    jrun "run $HOLD; T_READ_DO=\$T; WN=0" 'run po 0 tst x' "$S_" 'key kbShiftF9' 'snap b' 'run : > "$FLAG"' "$W"
    box b || :
    ok "$t" "$chk && [[ \$RCS == 0 ]]"
done
LONG=$(printf 'x%.0s' {1..120})
TTL=$'A\nB\e[31mC'$LONG
for sz in 80x24 40x12; do
    SIZE=$sz
    fresh
    jrun "run $HOLD; T_READ_DO=\$JOB T_JTITLE=\$TTL" 'run po 0 tst x' 'snap b' 'run : > "$FLAG"' "$W"
    box b || :
    w=64; if [[ $sz == 40x12 ]]; then w=40; fi
    ok "$sz: a long title with a line feed and an escape: \`?\`, cut to the box" '[[ $BW == $w && $BT == "A?B?[31mC"xx*[…~] && $b1 == zqlist && ${BR[1]} == zqlist && $RCS == 0 ]]'
done
SIZE=80x24
fresh
jrun "run T_READ_DO=\$JOB T_JTITLE=; $HOLD" 'run po 0 tst x' 'snap b' 'run : > "$FLAG"' "$W"
box b || :
ok 'an empty title: Reading' '[[ $BT == Reading ]]'

kt_test_section "065: fv.fm._jwhy"
# (the codes run in Pick, each a job; WPOST: after the job's end, before Why)
PICK='$this.Job w || return 0; tjob.stage -p; eval "$WCODE"; tjob.run; tjob.end; eval "${WPOST-}"; $this.Why; printf %s "$RESULT" > "$TMP/why.$WN"'
WHY_STEPS=() CODES=() WANT=() TITLES_=() POSTS=()
wc() { TITLES_+=("$1") CODES+=("$2") WANT+=("$3") POSTS+=("${4-}"); }
LONG5=$(printf 'x%.0s' {1..5000})
wc 'not found' 'tjob.add -- zq_nosuch' 'zq_nosuch: command not found'
wc 'status 126 without a line' 'tjob.add -- "$F_TOOL" 126' 'zqfail cannot be run'
wc 'the first line without `TOOL: `' 'tjob.add -- "$F_TOOL" 3 "zqfail: boom"' 'boom'
wc 'another line whole' 'tjob.add -- "$F_TOOL" 3 "other: boom"' 'other: boom'
wc 'not started' 'tst_hk() { return 1; }; tjob.add -P tst_hk -- "$F_TOOL" 0' 'zqfail was not started'
wc 'killed' 'tjob.add -- sh -c "kill -TERM \$\$"' 'the tool was killed (signal 15)'
wc 'a status' 'tjob.add -- "$F_TOOL" 7' 'zqfail ended with status 7'
wc 'ssh, 255: no signal' 'tjob.add -- "$F_TOOL" 255' 'zqfail ended with status 255'
wc 'sh' 'tjob.add -- sh -c "exit 3"' 'the tool ended with status 3'
wc 'env A=b TOOL' 'tjob.add -- env A=b "$F_TOOL" 5' 'zqfail ended with status 5'
wc 'two failed: the first' 'tjob.add -- "$F_TOOL" 3 first; tjob.add -- "$F_TOOL" 4 second' 'first'
wc 'an -i batch before a real one' 'tjob.add -i -- "$F_TOOL" 3 inner; tjob.add -- "$F_TOOL" 4 real' 'real'
wc 'only an -i one failed' 'tjob.add -i -- "$F_TOOL" 3 inner' 'inner'
wc "a good batch's line is not blamed" 'tjob.add -- "$F_TOOL" 0 fine; tjob.add -- "$F_TOOL" 2 bad' 'bad'
wc 'at most 1000 characters, control characters `?`' 'tjob.add -- "$F_TOOL" 1 "$(printf "a\tb")$LONG5"' "a?b${LONG5:0:997}"
wc 'nothing failed' 'tjob.add -- "$F_TOOL" 0 fine' ''
wc 'no batch at all' ':' ''
wc 'lost' 'tjob.add -- "$F_TOOL" 1' 'zqfail: its status was lost' 'TJOB_STATUS[0]=254'
wc 'could not be stopped' 'tjob.add -- "$F_TOOL" 1' 'zqfail could not be stopped' 'TJOB_STATUS[0]='
wc 'signal 1' 'tjob.add -- "$F_TOOL" 1' 'zqfail was killed (signal 1)' 'TJOB_STATUS[0]=129'
wc 'signal 64' 'tjob.add -- "$F_TOOL" 1' 'zqfail was killed (signal 64)' 'TJOB_STATUS[0]=192'
wc '193 is no signal' 'tjob.add -- "$F_TOOL" 1' 'zqfail ended with status 193' 'TJOB_STATUS[0]=193'
wc '128 is no signal' 'tjob.add -- "$F_TOOL" 1' 'zqfail ended with status 128' 'TJOB_STATUS[0]=128'
STEPS_=('run po 0 tst x' "$W" 'run T_PICK_DO=$PICK')
for i in "${!CODES[@]}"; do
    STEPS_+=("run WN=$i WCODE=\${CODES[$i]} WPOST=\${POSTS[$i]}; fv.fm._plCall \"\${__FV_FM_PO[0]}\" Pick a b" "$W")
done
# (no job in this call, after a copy of kfm's: TJOB_* still hold it)
STEPS_+=("run fv.fm.jobNew Copy; tjob.add -- \"\$F_TOOL\" 1 left; fv.fm.jobRun; fv.fm.jobEnd" "$W"
    'run T_PICK_DO='\''$this.Why; printf "[%s]" "$RESULT" > "$TMP/why.n"'\''; fv.fm._plCall "${__FV_FM_PO[0]}" Pick a b'
    "run T_PICK_DO='\$this.Job a; \$this.Why; printf \"[%s]\" \"\$RESULT\" > \"\$TMP/why.j\"'; fv.fm._plCall \"\${__FV_FM_PO[0]}\" Pick a b" 'run jb x')
__FV_FM_PLL=60000000
fresh
rm -f -- "$TMP"/why.*
jrun "${STEPS_[@]}"
for i in "${!CODES[@]}"; do
    GOT='(none)'
    if [[ -f $TMP/why.$i ]]; then rd GOT "$TMP/why.$i"; fi
    ok "Why: ${TITLES_[i]}" '[[ $GOT == "${WANT[i]}" && $RCS == 0 ]]'
done
rd GOT "$TMP/why.n"
ok "Why without a job of this call, after a job of kfm's: nothing" '[[ $GOT == "[]" ]]'
rd GOT "$TMP/why.j"
rd JB_ "$TMP/jb.x"
ok 'Why after Job and no batch: nothing' '[[ $GOT == "[]" && $JB_ == $CLEAN ]]'
__FV_FM_PLL=1

kt_test_section "065: while the box is up"
fresh
jrun 'run po 0 tst x' "$W" "run T_READ_DO=\$JOB; $HOLD" 'key kbCtrlR' 'key kbF8' 'key kbF9' 'key kbF10' 'key kbF3' 'key kbAltX x' 'down 1' 'up' \
    'snap b' 'run : > "$FLAG"' "$W" 'run jb x' "$DOWN" 'run dump x'
box b || :
rd JB_ "$TMP/jb.x"
loadd x
ok 'no other action starts: the menu, F keys and the mouse outside do nothing' \
    '[[ $BT == "Tst list" && -z $Q && $CALLS == "Open1 x|Read1 x|Title1 x|Read1 x fresh|Title1 x|Close1|" && $JB_ == $CLEAN && ${A0[I_FOC]} == 1 ]]'
fresh
jrun 'run po 0 tst x' "$W" "run T_READ_DO=\$JOB; $HOLD" 'key kbCtrlR' 'rsz 100 30' 'snap b' 'run : > "$FLAG"' "$W" 'run jb x'
box b || :
rd JB_ "$TMP/jb.x"
ok "a resize: the box and the panels anew, the panel's old rows" '[[ $BT == "Tst list" && $BX == 18 && ${BR[1]} == zqlist && $TXT == *zq_notes* && ${#ROW[@]} == 30 && -z $Q && $JB_ == $CLEAN ]]'
MEMB='IFS=:; set -f -u -C; tst_job || :'
fresh
jrun 'run all a' "run $HOLD; T_READ_DO=\$MEMB" 'run po 0 tst x' 'snap b' "$ESC" 'run all b' 'run jb x'
box b || :
rd JB_ "$TMP/jb.x"
ok "a member's IFS and set options: the box as ever, Esc reads" 'same_all a b && [[ $BT == "Tst list" && ${BR[1]} == zqlist && ${BR[2]} == *" s" && ${BR[5]} == *Cancel* && $RCS == 2 && $JB_ == $CLEAN ]]'

kt_test_section "065: the session, and kfm's own jobs"
tjob.new -t
tjob.get session
WSES="[$RESULT]"
tjob.end
SES='$this.Job s; tjob.get session; printf "[%s]" "$RESULT" > "$TMP/ses"; tjob.end'
eval "t_s_$(declare -f fv.fm.jobRun)"
fv.fm.jobRun() { local __r=${RESULT-}; tjob.get session; printf '[%s]' "$RESULT" >> "$TMP/ses2"; RESULT=$__r; printf '%s%s|' "${__FV_FM_JB[plug]-}" "${__FV_FM_JB[late]}" >> "$TMP/kj"; t_s_fv.fm.jobRun "$@"; }
rm -f -- "$TMP/ses" "$TMP/ses2" "$TMP/kj"
fresh
L=$P R=$D2
jrun 'run T_READ_DO=$SES' 'run po 0 tst x' "$W"
rd got "$TMP/ses"
ok "the member's job has no terminal where there is a way" '[[ $got == "$WSES" && $RCS == 0 ]]'
fresh
mk_fx
jrun 'run fv.fm._focus 0 zq_notes' 'key kbF5' "$ENTER" "$W" 'run fv.fm._focus 0 zq_notes' 'key kbF8' 'key kbChar y' "$W" 'run jb x'
rd got "$TMP/ses2"
rd k "$TMP/kj"
rd JB_ "$TMP/jb.x"
ok "kfm's own copy and delete: no session, no plugin's box" '[[ -n $got && -z ${got//"[]"/} && $k != *1* && -f $D2/zq_notes && $JB_ == $CLEAN && -z $Q ]]'

kt_test_log "065_PluginJob.sh completed"
