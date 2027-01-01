#!/usr/bin/env bash
# fma_testlib.sh - what the fv.fmarc test files share. Not a test file. kfm and its
# test library come from ../../fv.fm/tests, the makers of archives from
# ../../tarchive/tests/tar_testlib.sh.
#   FMARC_FILE=FILE    that copy of the unit instead (for mutants); FM_UNIT_FILE=FILE: of kfm's
#
#   fma_init NAME ARG...  kfm loaded, the registry as it is; TMP, WIN
#   arcs DIR              stdin is code that makes files in the folder DIR (made here): it has
#                         th tend, zinit ze zend, b64 of tar_testlib.sh. In a subshell: neither
#                         tarchive nor fv.fmarc is loaded in the test by it
#   is WHAT GOT WANT      a test: GOT is WANT
#   skip WHAT WHY         a test that cannot run here
#   lns TARGET NAME       a link, as Windows has them where it is needed; rc 1: none can be made here
# Members without a screen:
#   obj                   O = a new object of the plugin
#   c MEMBER ARG...       by fv.fm._plCall (DIRECT=1: as a method): R = "rc RESULT" and, when it is not empty, "~REPLY"; $TMP is @
#   opn FILE              obj, Open; P = its place; R of the Open
#   rd PLACE [fresh]      Read into the arrays N_name ...: R = "rc RESULT", then the names, ` ` between
#                         them, or that fv.fm._plBad refuses it
#   sh TEXT               R = TEXT with $TMP as @, TAB LF CR as <T> <L> <C>
#   jt_                   REPLY = what is in TMPDIR, but for the FIFO of a `> >(…)` (FreeBSD): bash itself removes
#                         it, some time after its process has ended
#   left [OBJECT]         R = the variables of objects (of that one) that are there, and jobs and their folders

FM_SUITE_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
FMA_KCL="$(cd "$FM_SUITE_DIR/../.." && pwd)"
source "$FMA_KCL/fv.fm/tests/fm_testlib.sh"

fma_init() {
    fm_init "$@" || exit 1
    TMP=$FVW_TMP
    WIN=0
    if [[ $OSTYPE == cygwin* || $OSTYPE == msys* ]]; then WIN=1; fi
    if [[ -n ${FMARC_FILE-} ]]; then __FV_FM_PLU[arc]=$FMARC_FILE; fi
    mkdir -p -- "$TMP/jt"
    export TMPDIR=$TMP/jt
}
arcs() {
    local __code
    IFS= read -r -d '' __code || :
    mkdir -p -- "$1"
    (
        source "$FMA_KCL/tarchive/tests/tar_testlib.sh"
        cd -- "$1" || exit 1
        TMP=$1
        eval "$__code"
    )
}
is() {
    kt_test_start "$1"
    if [ "$2" = "$3" ]; then kt_test_pass ok; else kt_test_fail "$1: [$2] want [$3]"; fi
}
lns() {
    MSYS=winsymlinks:nativestrict CYGWIN=winsymlinks:native command ln -s "$1" "$2" 2>/dev/null
    # (without the right to make one of Windows: the runtime's own kind)
    [[ -L $2 ]] || MSYS=winsymlinks:sys CYGWIN=winsymlinks:sys command ln -s "$1" "$2" 2>/dev/null
    [[ -L $2 ]]
}
skip() { kt_test_start "$1"; kt_test_pass "SKIP: $2"; }

FMA_ON='' ON=0 O='' P='' R=''
sh() {
    R=${1//"$TMP"/@}
    R=${R//$'\t'/<T>} R=${R//$'\n'/<L>} R=${R//$'\r'/<C>}
}
obj() {
    # (an object is made by kfm, never in posix mode: bash 5.2 ends there in kklass)
    local -
    set +o posix
    if [[ -z $FMA_ON ]]; then fv.fm._plLoad arc; FMA_ON=1; fi
    ON=$(( ON + 1 ))
    fv.fm._plDo fv.views._newReserved '' "fmplug$ON" TFmArchive || echo "obj: no object" >&2
    O=$RESULT
}
c() {
    local rc=0
    RESULT=old REPLY=old
    if [[ -n ${DIRECT-} ]]; then RESULT='' REPLY=''; "$O.$1" "${@:2}" >/dev/null || rc=$?
    else fv.fm._plCall "$O" "$@" || rc=$?; fi
    PL_=$RESULT
    sh "$rc${RESULT:+ $RESULT}${REPLY:+~$REPLY}"
}
opn() { obj; c Open "$1"; P=$PL_; }
rd() {
    unset -v ${!N_*}
    declare -ga N_name=() N_kind=() N_size=() N_mtime=() N_mode=() N_ld=()
    c Read "$1" N ${2+"$2"}
    if [[ $R == 0 ]]; then
        if fv.fm._plBad N; then R="refused: $REPLY"; else local IFS=' '; sh "0 ${N_name[*]}"; fi
    fi
}
jt_() {
    local f
    REPLY=''
    while IFS= read -r f; do if [[ -n $f && $f != sh-np.* ]]; then REPLY+="$f "; fi; done <<< "$(ls -A "$TMP/jt")"
}
left() {
    local v REPLY
    R=''
    for v in "${!__FV_FA_@}"; do if [[ $v == *"${1-fmplug}"* || $v == __FV_FA_T* ]]; then R+="$v "; fi; done
    jt_; R+=$REPLY
    if tjob.isOpen; then R+='a job'; fi
}
