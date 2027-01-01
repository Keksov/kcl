#!/usr/bin/env bash
# fma_steplib.sh - what the test files with keys share: a run of kfm driven by steps
# (fm_steplib.sh of kfm's own tests, whose names and variables are used here), and
# what a panel shows written down. Not a test file. Sourced after fma_init.
#
#   go STEP...            a run on the folders L and R; then the variables of `run`, EX the commands that
#                         kfm wanted to run (none is), LEFT what is left of objects and jobs at the end
#   pan NAME              a step's: both panels written down
#   on NAME [N]           panel N (0) of `pan NAME`: PLG the plugin, PLC_ the place, TIT the title, DIR_ the
#                         real folder, FOC_ the focused name, NAMES the rows, each with a `|`, MARKS how many,
#                         HIST commands in the history; $TMP is @
#   key steps             EN Enter, UPK Backspace, DN Ctrl+PgDn, each with the end of the job waited for;
#                         foc NAME: STEP = the focus on that name (any bytes)
#   k TITLE CONDITION     as `ok`, and nothing is left
source "$FM_TESTS_DIR/fm_steplib.sh"
export TMPDIR=$TMP/jt
W='wait w'
UPK='key kbBack' DN='key kbCtrlPgDn' RR='key kbCtrlR'

eval "t_ex_$(declare -f fv.fm._exec)"
fv.fm._exec() { printf '%s|' "$3" >> "$TMP/exec"; if [[ -n ${EXECS-} ]]; then t_ex_fv.fm._exec "$@"; fi; }
fma_after() {
    left
    printf '%s' "$R" > "$TMP/left"
}
AFTER='fma_after'
# (the boxes: their texts are taken from _msg, and none is shown)
MSG0=1

go() {
    rm -f -- "$TMP"/pan.* "$TMP/exec" "$TMP/left" "$TMP"/n.*
    run "$@"
    EX='' LEFT=none
    { IFS= read -r -d '' EX < "$TMP/exec" || :; } 2>/dev/null
    { IFS= read -r -d '' LEFT < "$TMP/left" || :; } 2>/dev/null
    # (kfm has ended: now none of its FIFOs is there either, as jt_ has it)
    LEFT+=$(ls -A "$TMP/jt")
    sh "$Q"
    Q=$R R=$TMP/two
}
pan() {
    local n e i r=${RESULT-} y=${REPLY-}
    local -a h=()
    fv.fm._cmRows h
    for n in 0 1; do
        fv.fm._pull "$n"
        local -n __nm=__FMFV_${n}_name __or=__FMFV_${n}_ord __mk=__FMFV_${n}_marks
        i=${__or[__FV_FM_FOC[n]]-}
        printf '%s\0' "${__FV_FM_PL[n]}" "${__FV_FM_PD[n]}" "${__FV_FM_PT[n]}" "${__FV_FM_BASE[n]:-${__FV_FM_D[n]}}" "${i:+${__nm[i]}}"
        for e in "${__or[@]}"; do printf '%s|' "${__nm[e]}"; done
        e=0; for i in "${__mk[@]}"; do if [[ $i == 1 ]]; then e=$(( e + 1 )); fi; done
        printf '\0%s\0%s\0' "$e" "$(( ${#h[@]} / 3 ))"
    done > "$TMP/pan.$1"
    RESULT=$r REPLY=$y
}
on() {
    local -a a=()
    local i
    mapfile -d '' -t a < "$TMP/pan.$1" 2>/dev/null || :
    a=("${a[@]:8 * ${2-0}:8}")
    for i in "${!a[@]}"; do sh "${a[i]}"; a[i]=$R; done
    R=$TMP/two
    PLG=${a[0]-?} PLC_=${a[1]-?} TIT=${a[2]-?} DIR_=${a[3]-?} FOC_=${a[4]-?} NAMES=${a[5]-?} MARKS=${a[6]-?} HIST=${a[7]-?}
}
# at_ PLACE [FOCUS] - the state of `on`: the plugin's panel at @/PLACE
arc_at() { [[ $PLG == arc && $PLC_ == "@/$1" ]] && { (( $# < 2 )) || [[ $FOC_ == "$2" ]]; }; }
# file_at FOLDER [FOCUS] - a folder's panel at @/FOLDER
file_at() { [[ -z $PLG$PLC_$TIT && $DIR_ == "@/$1" ]] && { (( $# < 2 )) || [[ $FOC_ == "$2" ]]; }; }
foc() { printf -v STEP 'run fv.fm._focus 0 %q' "$1"; }
k() {
    kt_test_start "$1"
    if eval "$2" && [[ $FM_RC == 0 && -z $FM_ERR$OUT && -z $BAD && -z $LEFT ]]; then kt_test_pass ok
    else kt_test_fail "$1: $2 rc [$FM_RC] err [$FM_ERR] bad [$BAD] left [$LEFT] asked [$Q] ran [$EX] box [${BOX-} ${JB_-}] at [$PLG:$PLC_ $TIT $DIR_ >$FOC_ $NAMES $MARKS $HIST]"; fi
}
