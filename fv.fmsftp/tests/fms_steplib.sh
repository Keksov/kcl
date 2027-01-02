#!/usr/bin/env bash
# fms_steplib.sh - what the test files with keys share: a run of kfm driven by steps (fm_steplib.sh of kfm's own tests, whose names
# and variables are used here), on the folders L and R, with the stand-in for ssh. Not a test file. Sourced after fms_init and server.
#
#   go STEP...       a run; then the variables of `run`, LEFT = what the objects of kfm have left at its end
#   pan NAME         a step's: both panels written down, and whether a job's box is up
#   on NAME [N]      panel N (0) of `pan NAME`: PLG the plugin, PLC_ the place, TIT the title, DIR_ the real folder, FOC_ the
#                    focused name, NAMES the rows, each with a `|`, MARKS how many, JOB_ the box; $TMP is @
#   goto TEXT        GO = the steps of Ctrl+F with this text
#   UP_              a step: until a job's box is up, 30 s at most
#   k TITLE CONDITION   as `ok`, and nothing is left
source "$FM_TESTS_DIR/fm_steplib.sh"
W='wait w'
CF='key kbCtrlF' UPK='key kbBack' RR='key kbCtrlR' F3='key kbF3' F5='key kbF5' TAB='key kbTab' YES='key kbChar y'
MSG0=1
PRE='__FV_FM_PLL=1'
AFTER='kept; printf %s "$R" > "$TMP/left"'
UP_='run if (( SECONDS < LIM )) && [[ -z ${__FV_FM_JB[dlg]-} ]]; then SI=$(( SI - 1 )) RESULT=evNothing; return 0; fi'
mkdir -p "$TMP/d/sub/deep" "$TMP/in" "$TMP/to"; L=$TMP/in R=$TMP/to
D=$(cd "$TMP/d" && pwd -P)
echo text > "$D/a.txt"; echo more > "$D/sub/b"

go() {
    rm -f -- "$TMP"/pan.* "$TMP/left"
    LIM=$(( SECONDS + 30 ))
    R=$TMP/to
    run "$@"
    LEFT=none
    { IFS= read -r -d '' LEFT < "$TMP/left" || :; } 2>/dev/null
    Q=${Q//"$TMP"/@}
}
pan() {
    local n e i r=${RESULT-} y=${REPLY-}
    for n in 0 1; do
        fv.fm._pull "$n"
        local -n __nm=__FMFV_${n}_name __or=__FMFV_${n}_ord __mk=__FMFV_${n}_marks
        i=${__or[__FV_FM_FOC[n]]-}
        printf '%s\0' "${__FV_FM_PL[n]}" "${__FV_FM_PD[n]}" "${__FV_FM_PT[n]}" "${__FV_FM_BASE[n]:-${__FV_FM_D[n]}}" "${i:+${__nm[i]}}"
        for e in "${__or[@]}"; do printf '%s|' "${__nm[e]}"; done
        e=0; for i in "${__mk[@]}"; do if [[ $i == 1 ]]; then e=$(( e + 1 )); fi; done
        printf '\0%s\0%s\0' "$e" "${__FV_FM_JB[dlg]-}"
    done > "$TMP/pan.$1"
    RESULT=$r REPLY=$y
}
on() {
    local -a a=()
    mapfile -d '' -t a < "$TMP/pan.$1" 2>/dev/null || :
    a=("${a[@]:8 * ${2-0}:8}")
    a=("${a[@]//"$TMP"/@}")
    PLG=${a[0]-?} PLC_=${a[1]-?} TIT=${a[2]-?} DIR_=${a[3]-?} FOC_=${a[4]-?} NAMES=${a[5]-?} MARKS=${a[6]-?} JOB_=${a[7]-?}
}
# ssh_at PLACE [FOCUS] - the state of `on`: the panel of the plugin at PLACE
ssh_at() { [[ $PLG == sftp && $PLC_ == "$1" && $TIT == "sftp:$1" ]] && { (( $# < 2 )) || [[ $FOC_ == "$2" ]]; }; }
file_at() { [[ -z $PLG$PLC_$TIT && $DIR_ == "@/$1" ]]; }
foc() { printf -v STEP 'run fv.fm._focus 0 %q' "$1"; }
goto() { GO=("$CF" "type $1" "$ENTER" "$W"); }
k() {
    kt_test_start "$1"
    if eval "$2" && [[ $FM_RC == 0 && -z $FM_ERR$OUT && -z $BAD && -z $LEFT ]]; then kt_test_pass ok
    else kt_test_fail "$1: $2 rc [$FM_RC] err [$FM_ERR] out [$OUT] bad [$BAD] left [$LEFT] asked [$Q] at [$PLG:$PLC_ $TIT $DIR_ >$FOC_ $NAMES $MARKS $JOB_]"; fi
}
