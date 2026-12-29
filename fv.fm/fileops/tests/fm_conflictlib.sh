#!/usr/bin/env bash
# fm_conflictlib.sh — what the conflict tests (025_Conflicts, 032_ConflictsLate,
# 033_ConflictsUi) share, on top of fm_copylib.sh. Not a test file. Source it
# after fm_init, fmn_init and fm_copylib.sh. It holds the unit's settings for
# these tests and FM_FIRSTFAIL, the texts of the error list, pol, isl, cnt, the GAP seam and
# the questions' answers (ANS, ASK, CTS, asks: fv.fm._cfDlg, _ui, _msg replaced).

# (screens below kfm's minimum are used here: the question box at 30x10. 0x0 = no cover, stage 22)
__FV_FM_MINW=0 __FV_FM_MINH=0

# FM_FIRSTFAIL=1 in the environment: the first failed test ends the file (rc 1) - mutants.sh
if [[ -n ${FM_FIRSTFAIL-} ]]; then
    eval "fmmk_ff_$(declare -f kt_test_fail)"
    kt_test_fail() { fmmk_ff_kt_test_fail "$@"; exit 1; }
fi

EXIST='already exists in the target'
FOLDER='the target has a folder of that name' FILE='the target has a file (or a link) of that name, not a folder'
LATE='appeared in the target during the copy' CHANGED='changed in the target during the copy'
LOST='its copy went from the staging folder' UNSURE='perhaps not copied: what is in the target now could not be checked'
# pol POLICY — IT copied into T with it
pol() { cpy IT "$T" '' '' "$1"; }
isl() { [[ -L $1 ]]; }
# cnt N OF — REPLY = the question's count: `of OF` where find's -printf tells the kinds
cnt() { if [[ $__FV_FM_JPF == 1 ]] && (( $2 > 1 )); then REPLY="$1 of $2 files"; elif (( $1 == 1 )); then REPLY='1 file'; else REPLY="$1 files"; fi; }
# ANS: the buttons, one a question (none left: ''); UIF 1: an application is there. ASK: TEXT DEF BUTTONS
UIF='' ANS=() ASK=() CTS=()
eval "t_cd_$(declare -f fv.fm._cfDlg)"
eval "t_ui_$(declare -f fv.fm._ui)"
eval "t_mg_$(declare -f fv.fm._msg)"
fv.fm._ui() { [[ -n $UIF ]] || t_ui_fv.fm._ui; }
fv.fm._msg() { if [[ -z $UIF ]]; then t_mg_fv.fm._msg "$@"; fi; }
fv.fm._cfDlg() {
    if [[ -z $UIF ]]; then t_cd_fv.fm._cfDlg "$@"; return; fi
    ASK+=("$*") CTS+=("$__fvm_c")
    REPLY=${ANS[0]-}
    ANS=("${ANS[@]:1}")
}
# asks ANSWER… — IT copied with those answers
asks() { UIF=1 ASK=() CTS=() ANS=("$@"); cpy IT "$T"; UIF=''; }
# GAP: eval'd in the batch's own process: fv.fm._jcd's seam, after its first check
GAP=''
fv.fm._jcdgap() { if [[ -n $GAP && ${__FV_FM_JR[keep]} == 1 ]]; then eval "$GAP"; fi; }
