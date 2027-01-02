#!/usr/bin/env bash
# fms_testlib.sh - what the fv.fmsftp test files share. Not a test file. kfm and its test library come from
# ../../fv.fm/tests, the stand-in for ssh and the sshd from ../../tremote/tests.
#   FMSFTP_FILE=FILE   that copy of the unit instead (for mutants); FM_UNIT_FILE=FILE: of kfm's
#
#   fms_init NAME ARG...  kfm loaded, the registry as it is; TMP, WIN
#   server                what trm_testlib.sh has, tremote loaded by it: the stand-in is KCL_SSH, TMPDIR is $TMP/t, fs, ended, left, guard,
#                         t_done. A name's path at the server is its path here
# Members without a screen:
#   obj                   O = a new object of the plugin
#   c MEMBER ARG...       by fv.fm._plCall: R = "rc RESULT" and, when it is not empty, "~REPLY"; $TMP is @, LF <L>; V the RESULT as it is
#   opn DATA              obj, Open; P = its place; what was not opened is deleted, as by kfm
#   cls                   Close and delete
#   rd PLACE              Read into N_name ...: R = "rc RESULT", then the names, or that fv.fm._plBad refuses it
#   ans ANSWER...         what the user answers to the next questions: yes or no to Ask, `=TEXT` or no to AskSecret; none left: no.
#                         SAYS = `ask TITLE: TEXT|` or `secret TITLE: TEXT|` of each that was asked
#   lines TEXT...         what the user types into the line of Connect, one after the other; `-`: Esc. BOXES = `title,label=offered|` of
#                         each and `box: TEXT|` of each message
#   kept [OBJECT]         R = what objects (that one) have left: variables, entries of tables, TMPDIR, a job

FM_SUITE_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
FMS_KCL="$(cd "$FM_SUITE_DIR/../.." && pwd)"
source "$FMS_KCL/fv.fm/tests/fm_testlib.sh"

fms_init() {
    fm_init "$@" || exit 1
    TMP=$FVW_TMP
    WIN=0
    if [[ $OSTYPE == cygwin* || $OSTYPE == msys* ]]; then WIN=1; fi
    if [[ -n ${FMSFTP_FILE-} ]]; then __FV_FM_PLU[sftp]=$FMSFTP_FILE; fi
}
server() {
    source "$FMS_KCL/tremote/tests/trm_testlib.sh"
    # (the file is begun already: fm_init)
    eval "$(declare -f kt_test_init | sed '1s/kt_test_init/begun_/')"
    kt_test_init() { :; }
    kt_fixture_tmpdir() { echo "$FVW_TMP"; }
    t_init x "$0"
    eval "$(declare -f begun_ | sed '1s/begun_/kt_test_init/')"
}
is() {
    kt_test_start "$1"
    if [ "$2" = "$3" ]; then kt_test_pass ok; else kt_test_fail "$1: [$2] want [$3]"; fi
}
has() {
    kt_test_start "$1"
    if [[ $2 == *"$3"* ]]; then kt_test_pass ok; else kt_test_fail "$1: [$2] has no [$3]"; fi
}
skip() { kt_test_start "$1"; kt_test_pass "SKIP: $2"; }

FMS_ON='' ON=0 O='' P='' R='' V=''
obj() {
    local -
    set +o posix
    if [[ -z $FMS_ON ]]; then fv.fm._plLoad sftp; FMS_ON=1; fi
    ON=$(( ON + 1 ))
    fv.fm._plDo fv.views._newReserved '' "fmplug$ON" TFmSftp || echo "obj: no object" >&2
    O=$RESULT
}
c() {
    local rc=0
    RESULT=old REPLY=old
    fv.fm._plCall "$O" "$@" || rc=$?
    V=$RESULT
    R="$rc${RESULT:+ $RESULT}${REPLY:+~$REPLY}"
    R=${R//"$TMP"/@} R=${R//$'\n'/<L>}
}
opn() { obj; c Open "$1"; P=$V; if [[ $R != 0* ]]; then fv.fm._plDo "$O.delete"; fi; }
cls() { c Close; fv.fm._plDo "$O.delete"; }
rd() {
    unset -v ${!N_*}
    declare -ga N_name=() N_kind=() N_size=() N_mtime=() N_mode=() N_ld=()
    c Read "$1" N
    if [[ $R == 0 ]]; then
        if fv.fm._plBad N; then R="refused: $REPLY"; else local IFS=' '; R="0 ${N_name[*]}"; R=${R//$'\n'/<L>}; fi
    fi
}
ANS=() SAYS='' LINES_=() BOXES=''
ans() { ANS=("$@") SAYS=''; }
next_() { A_=${ANS[0]-no}; ANS=("${ANS[@]:1}"); }
# (the boxes themselves are kfm's, and tested there)
stubs() {
    fv.fm._plAskOk() { ! tjob.isOpen; }
    fv.fm._plYes() { SAYS+="ask $2: $1|"; next_; [[ $A_ == yes ]]; }
    fv.fm._plSecret() { SAYS+="secret $2: $1|"; next_; [[ $A_ == =* ]] && __fvm_x=${A_#=}; }
    fv.fm._input() {
        BOXES+="$1,$2=${!3}|"
        RESULT=cmCancel
        if (( ! ${#LINES_[@]} )) || [[ ${LINES_[0]} == - ]]; then return 0; fi
        printf -v "$3" %s "${LINES_[0]}"
        LINES_=("${LINES_[@]:1}") RESULT=cmOK
    }
    fv.fm._msg() { local t; printf -v t "$@"; BOXES+="box: $t|"; }
}
lines() { LINES_=("$@") BOXES=''; }
kept() {
    local v f
    R=''
    for v in $(compgen -v | grep -- "${1-fmplug}"); do R+="$v "; done
    for v in "${!__TRM_FD[@]}" "${!__TRM_SEC[@]}" "${!FV_APP_SHELL_CLOSE[@]}"; do if [[ $v == *"${1-fmplug}"* ]]; then R+="[$v] "; fi; done
    R+=$(ls -A "$TMPDIR" | grep -v '^sh-np\.')
    if tjob.isOpen; then R+=' a job'; fi
}
