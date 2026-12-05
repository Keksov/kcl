#!/usr/bin/env bash
# fvserve_testlib.sh — what the fv.serve test files share. Not a test file
# (the ktests runner picks up NNN_*.sh only). It reuses fv.app's test lib
# (fvw_forks, the stderr capture of fvw_init) and adds:
#
#   fvsv_init NAME "$@"   ktest init + fv.serve (with fv.dlg) + $FVW_TMP; the
#                         file's stderr is captured as in fvw_init: anything
#                         on it fails one test at exit
#   fvsv_runf FILE        a new session (fv.serve._reset), then the
#                         in-process driver fv.serve._feed over FILE: the
#                         event lines in FVSV_EV (an array; TAB shown as ⇥)
#                         and FVSV_OUT (them joined by '|')
#   fvsv_run TEXT         the same over TEXT written to a file (printf '%s':
#                         no LF added; no here-string — a 64 KiB here-string
#                         hangs the Windows runtimes)
#   fvsv_check TITLE WANT one test: FVSV_OUT == WANT
#   fvsv_state            REPLY = the session state a command must not
#                         change by accident (the id table, the end flags)

FVSV_TESTS_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$FVSV_TESTS_DIR/../../fv.app/tests/fva_testlib.sh"

fvsv_init() {
    local name=$1
    shift
    # no load image for the tests (as fv.dlg's: no image in the real cache)
    export KBOOL_IMAGE=off
    source "$FVSV_TESTS_DIR/../fv.serve.sh"
    kt_test_init "$name" "$FVSV_TESTS_DIR" "$@"
    FVW_TMP="$(cd "$(kt_fixture_tmpdir)" && pwd)"
    FVW_ERR=$FVW_TMP/stderr.txt
    exec {FVW_ERRFD}>&2 2>"$FVW_ERR"
    local t
    t=$(trap -p EXIT)
    eval "set -- $t"
    trap "fvw_errcheck; ${3-}" EXIT
}

fvsv_runf() {
    local l
    fv.serve._reset
    fv.serve._feed 0 < "$1" > "$FVW_TMP/fvsv.ev"
    mapfile -t FVSV_EV < "$FVW_TMP/fvsv.ev"
    FVSV_OUT=''
    for l in "${FVSV_EV[@]}"; do FVSV_OUT+=${FVSV_OUT:+|}${l//$'\t'/⇥}; done
    return 0
}

fvsv_run() {
    printf '%s' "$1" > "$FVW_TMP/fvsv.cmds"
    fvsv_runf "$FVW_TMP/fvsv.cmds"
}

fvsv_check() {
    kt_test_start "$1"
    if [[ $FVSV_OUT == "$2" ]]; then kt_test_pass "${FVSV_OUT:0:200}"; else kt_test_fail "got [${FVSV_OUT:0:400}] want [${2:0:400}]"; fi
}

fvsv_state() {
    local k
    REPLY="quit=$__FVS_QUIT rc=$__FVS_RC nv=$__FVS_NV ids:"
    for k in "${!__FVS_ID2V[@]}"; do REPLY+=" $k=${__FVS_ID2V[$k]}/${__FVS_KIND[$k]-}"; done
    REPLY+=" v2id:${#__FVS_V2ID[@]}"
}
