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
#
# The loop (5a-2):
#   fvsv_main FILE [OPT...]  a headless session in this shell:
#                         fv.serve.main --fv-headless OPT... < FILE (FILE
#                         &N: stdin from fd N); the events as fvsv_runf's,
#                         the rc in FVSV_RC
#   fvsv_hooks on|off     the test hooks: __FVS_XCMD=fvsv_xcmd (the commands
#                         below); the application's HandleEvent logs each
#                         key / command it gets as `ev KEY` / `evc COMMAND`
#                         (TApplication's body in __FV_VW_IMPL wrapped);
#                         fv.serve._drain wrapped: `loop KIND OWN DEPTH`
#                         each time the loop that drains changes (DEPTH =
#                         the exec stack's size)
#   fvsv_xcmd             the test-only commands (exec is 5b-1's: these stand
#                         in, private to the tests; press / type / click are
#                         the unit's since 5a-4):
#                         note TEXT    `note TEXT` (not a foreign-loop verb:
#                                       waits in a foreign loop)
#                         twin ID       a TWindow (10 3 50 15) on the
#                                       desktop, selected
#                         tbounds ID    `bounds ID AX AY BX BY`
#                         texec ID      a TDialog run modal by the server:
#                                       pushed on the exec stack (its mark
#                                       slot emptied: fv.serve._mkClear),
#                                       execView, popped (emptied again),
#                                       `result ID COMMAND`, deleted
#                         tmodal ID     the same as a handler would run it
#                                       (not on the stack: a foreign loop)
#                         tput CMD      an evCommand CMD put (PutEvent)
#                         tmenu         the menu bar File > One (cmOne)
#                         tbtn ID       a TWindow with a button (cmFoo)
#                         tdis CMD      the command CMD disabled
#                         tstate ID     `state ID disabled=0|1 csc=FLAG`
#                                       (the button's sfDisabled, then
#                                       FV_COMMANDSETCHANGED)
#                         tmouse        a mouse tracking loop (mouseEvent
#                                       on the desktop), `mouse-done WHAT`
#                         tlatch        the end of input latched as a view
#                                       would (__FV_VW_EOF=1)
#                         tview ID      (5a-3) `view ID "AX AY BX BY" v=1|0
#                                       d=1|0 cur=ID own=1|''`: a server
#                                       view's bounds, sfVisible,
#                                       sfDisabled, its Current's id, an
#                                       owner or none
#                         tlive         `live N M`: the live views named
#                                       __fvs_*, the __SVFV_* variables
#   fvsv_status on|off    the application gets TProgram's default status
#                         line (F10 menu, Ctrl+F5 resize ...) / none
# fva's scripted event source (fva_events) also sets fv.keyboard's
# FV_KEY_EOF when it ends, as the driver does: the hook checks that flag.

FVSV_TESTS_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$FVSV_TESTS_DIR/../../fv.app/tests/fva_testlib.sh"
__fvsv_src=$(declare -f fva_src)
eval "__fvsv_fva_src${__fvsv_src#fva_src}"
unset -v __fvsv_src
fva_src() {
    local r=0
    __fvsv_fva_src "$@" || r=$?
    FV_KEY_EOF=$(( r == 1 && FV_EV_EOF ))
    return "$r"
}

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

fvsv_main() {
    local f=$1 l
    shift
    FVSV_RC=0 FVSV_LK=''
    if [[ $f == '&'* ]]; then fv.serve.main --fv-headless "$@" <&"${f#&}" > "$FVW_TMP/fvsv.ev" || FVSV_RC=$?
    else fv.serve.main --fv-headless "$@" < "$f" > "$FVW_TMP/fvsv.ev" || FVSV_RC=$?; fi
    mapfile -t FVSV_EV < "$FVW_TMP/fvsv.ev"
    FVSV_OUT=''
    for l in "${FVSV_EV[@]}"; do FVSV_OUT+=${FVSV_OUT:+|}${l//$'\t'/⇥}; done
    return 0
}

fvsv_appev() {
    case $FV_EV_WHAT in
        evKeyDown) fv.serve._out ev "$FV_EV_KEY" ;;
        evCommand) fv.serve._out evc "$FV_EV_COMMAND" ;;
    esac
    fv.app._appEvent "$@"
}
FVSV_LK=''
fvsv_hooks() {
    local src
    if [ "$1" = on ]; then
        __FVS_XCMD=fvsv_xcmd FVSV_LK=''
        __FV_VW_IMPL[TApplication.HandleEvent]=fvsv_appev
        if ! declare -F __fvsv_orig_drain >/dev/null; then
            src=$(declare -f fv.serve._drain)
            eval "__fvsv_orig_drain${src#fv.serve._drain}"
            fv.serve._drain() {
                if [[ "$2 $1 ${#__FVS_STK[@]}" != "$FVSV_LK" ]]; then FVSV_LK="$2 $1 ${#__FVS_STK[@]}"; fv.serve._out loop "$2" "$1" "${#__FVS_STK[@]}"; fi
                __fvsv_orig_drain "$@"
            }
        fi
    else
        __FVS_XCMD=''
        __FV_VW_IMPL[TApplication.HandleEvent]=fv.app._appEvent
        if declare -F __fvsv_orig_drain >/dev/null; then
            src=$(declare -f __fvsv_orig_drain)
            eval "fv.serve._drain${src#__fvsv_orig_drain}"
            unset -f __fvsv_orig_drain
        fi
    fi
}

fvsv_xcmd() {
    local v=${__FVS_F[0]} a=${__FVS_F[1]-} k r
    case $v in
        note) fv.serve._out note "$a" ;;
        twin) TWindow.new "t_$a" 10 3 50 15 "$a" 0; fv.views.insert "$FV_DESKTOP" "t_$a"; fv.views.select "t_$a" ;;
        tbounds) fv.views.getBounds "t_$a"; fv.serve._out bounds "$a" "$RESULT" ;;
        texec|tmodal)
            TDialog.new "t_$a" 20 5 50 13 "$a"
            # (as 5b-1's exec will: the new depth's mark slot emptied at the entry and the exit)
            if [ "$v" = texec ]; then fv.serve._mkClear "$(( ${#__FVS_STK[@]} + 1 ))"; __FVS_STK+=("t_$a"); fi
            fv.views.execView "$FV_DESKTOP" "t_$a"
            r=$RESULT
            if [ "$v" = texec ]; then fv.serve._mkClear "${#__FVS_STK[@]}"; unset -v '__FVS_STK[-1]'; fi
            fv.serve._out result "$a" "$r"
            "t_$a.delete" ;;
        tput) fv.drivers.clearEvent; FV_EV_WHAT=evCommand FV_EV_COMMAND=$a; "$__FV_VW_PUTEVENT" ;;
        tmenu) fv.menus.menuBar sub '~F~ile' item '~O~ne' '' '' cmOne 0 end ;;
        tbtn)
            TWindow.new "t_$a" 5 3 40 12 "$a" 0
            TButton.new "t_${a}b" 2 2 12 4 Foo cmFoo
            fv.views.insert "t_$a" "t_${a}b"
            fv.views.insert "$FV_DESKTOP" "t_$a"
            fv.views.select "t_$a" ;;
        tdis) fv.views.disableCommands "$a" ;;
        tstate)
            local -n __fvsv_d="t_${a}b_data"
            fv.serve._out state "$a" "disabled=$(( ${__fvsv_d[State]:-0} & FV_SF_DISABLED ? 1 : 0 ))" "csc=$FV_COMMANDSETCHANGED" ;;
        tmouse) fv.views.mouseEvent "$FV_DESKTOP" 0 || :; fv.serve._out mouse-done "${FV_EV_WHAT-}" ;;
        tlatch) __FV_VW_EOF=1 ;;
        tview)
            k=${__FVS_ID2V[$a]-}
            local -n __fvsv_v="${k:-__fvsv_none}_data"
            fv.views.getBounds "$k"
            r=${__fvsv_v[Current]-}
            fv.serve._out view "$a" "$RESULT" "v=$(( ${__fvsv_v[State]:-0} & FV_SF_VISIBLE ? 1 : 0 ))" \
                "d=$(( ${__fvsv_v[State]:-0} & FV_SF_DISABLED ? 1 : 0 ))" "cur=${__FVS_V2ID[${r:-.}]-}" "own=${__fvsv_v[Owner]:+1}" ;;
        tlive)
            r=0
            for k in "${!__FV_VW_LIVE[@]}"; do if [[ $k == __fvs_* ]]; then r=$(( r + 1 )); fi; done
            fv.serve._out live "$r" "$(( $(compgen -v __SVFV_ | wc -l) ))" ;;
        *) return 1 ;;
    esac
    return 0
}

fvsv_status() {
    if [ "$1" = on ]; then __FV_VW_IMPL[TServeApp.InitStatusLine]=fv.app._progInitStatusLine
    else __FV_VW_IMPL[TServeApp.InitStatusLine]=fv.serve._noStatus; fi
}
