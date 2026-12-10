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
#   fvsv_xcmd             the test-only commands (private to the tests;
#                         press / type / click are the unit's since 5a-4,
#                         exec since 5b-1):
#                         note TEXT    `note TEXT` (not a foreign-loop verb:
#                                       waits in a foreign loop)
#                         twin ID       a TWindow (10 3 50 15) on the
#                                       desktop, selected
#                         tbounds ID    `bounds ID AX AY BX BY`
#                         tmodal ID     a TDialog run modal as a handler
#                                       would run it (execView, not on the
#                                       exec stack: a foreign loop), then
#                                       `result ID COMMAND`, deleted
#                         tdown X Y     (5b-1) a mouse press injected
#                                       without its release (a held button)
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
#                         tpal ID       `pal ID FIELD SYM err=0|1`: a dialog's
#                                       Palette field (a control: none), its
#                                       first palette entry's fv.video
#                                       symbol (fv.views.getColor 1), err=1
#                                       when that is FV's ErrorAttr symbol
#                         tlive         `live N M`: the live views named
#                                       __fvs_*, the __SVFV_* variables
#   fvsv_status on|off    the application gets TProgram's default status
#                         line (F10 menu, Ctrl+F5 resize ...) / none
# fva's scripted event source (fva_events) also sets fv.keyboard's
# FV_KEY_EOF when it ends, as the driver does: the hook checks that flag.

#
# The python clients (5c, 010 / 011 / 013):
#   fvsv_python           FVSV_PY = a python 3.8+ (python3, else python: a
#                         version check written to a file and run as
#                         `python -I pycheck.py`, never -c or stdin; 30 s
#                         under timeout), FVSV_PYNT=1 for a native Windows
#                         python (os.name nt); rc 1 and FVSV_PY '' when none.
#                         FVSV_PYTHON (the names tried, default
#                         `python3 python`; `none`: none) for a check by hand
#   fvsv_pypath P         REPLY = the path P as FVSV_PY takes it (cygpath -w
#                         for a native Windows python)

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

fvsv_python() {
    local p r to=()
    FVSV_PY='' FVSV_PYNT=''
    if kt_need_timeout; then to=("$KT_TIMEOUT" -k 5 30); fi
    printf 'import os, sys\nprint("ok", os.name) if sys.version_info >= (3, 8) else print("old")\n' > "$FVW_TMP/pycheck.py"
    for p in ${FVSV_PYTHON:-python3 python}; do
        type -P "$p" >/dev/null 2>&1 || continue
        r=$(cd "$FVW_TMP" && "${to[@]}" "$p" -I pycheck.py 2>/dev/null) || continue
        r=${r%$'\r'}
        if [[ $r == 'ok '* ]]; then FVSV_PY=$p; [[ $r == 'ok nt' ]] && FVSV_PYNT=1; return 0; fi
    done
    return 1
}

fvsv_pypath() {
    if [[ -n $FVSV_PYNT ]]; then REPLY=$(cygpath -w "$1"); else REPLY=$1; fi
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
        tmodal)
            TDialog.new "t_$a" 20 5 50 13 "$a"
            fv.views.execView "$FV_DESKTOP" "t_$a"
            r=$RESULT
            fv.serve._out result "$a" "$r"
            "t_$a.delete" ;;
        tdown) fv.serve._inject "evMouseDown $a ${__FVS_F[2]-} 1" ;;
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
        tpal)
            k=${__FVS_ID2V[$a]-}
            local -n __fvsv_p="${k:-__fvsv_none}_data"
            fv.views.getColor "$k" 1
            fv.serve._out pal "$a" "${__fvsv_p[Palette]-}" "$RESULT" "err=$([[ $RESULT == "$__FV_VW_ERRSYM" ]] && echo 1 || echo 0)" ;;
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

# The scripted terminal's gate: for a session on a held stdin, whose first
# spec must find the client's lines already read (and run, up to a blocked
# head). A line already in the pipe is no line read: a poll's timed take of
# it can time out under load (0.01 s; MORE set), and the terminal's key then
# has its turn first — the protocol allows it (P5_DESIGN.md §5.3 rule 7: a
# user's event comes at any time; the poll's retry, D45, makes it rare, not
# impossible: it has a budget), a test must not assume otherwise; nor can
# fixed leading `nothing` specs or a sleep stand in for the lines' reading.
#   fvsv_events N SPEC...  fva_events with a gate in front: `run t_gate`
#                         puts back an evNothing (and itself behind it)
#                         until the server has read N lines (QT) and run
#                         what it can of them (none queued, or the head
#                         blocked: HB); at most 3000 rounds. The rounds put
#                         back are not counted in FVA_N / FVA_TO: when the
#                         lines come at once the session is the same as
#                         without the gate. N = the lines held (the ones a
#                         spec queues later, as 004's t_more, not counted)
FVSV_GATE=0 FVSV_GATEN=0
t_gate() {
    if (( (__FVS_QT < FVSV_GATE || (__FVS_QH < __FVS_QT && ! __FVS_HB)) && FVSV_GATEN++ < 3000 )); then
        FVA_Q=(nothing 'run t_gate' "${FVA_Q[@]}") FVA_N=$(( FVA_N - 1 ))
        FVA_TO=${FVA_TO%/}
        FVA_TO=${FVA_TO%"${FVA_TO##*/}"}
    fi
}
fvsv_events() {
    FVSV_GATE=$1 FVSV_GATEN=0
    shift
    fva_events 'run t_gate' "$@"
}

# The pty (5b-5, 006 / 010): fv.video's fvv_pty.sh (util-linux script(1);
# the cases run bin/fvserve on the pty, never on this terminal):
#   fvsv_pty_init         fvv_pty sourced, FVP_ROOT; rc 1 with FVP_WHY
#                         ("ENV: …") where there is no util-linux script(1)
#   fvsv_pty_case NAME BODY  fvp_case with FVSV_PTY_PRE before BODY and the
#                         wrapper's tail after the child: the server's end
#                         awaited when BODY wrote its pid to spid (10 s; the
#                         time to t_gone), then the wrapper's process group
#                         empty (5 s; what is left named in the file surv —
#                         the readers and watchdogs of the Windows runtimes
#                         too); fvp_run's survivor check also reaps spid
#                         (named rpidS)
#   fvsv_pty_run NAME ACT...  fvp_run without the runner's stderr fd
#   fvsv_pty_ok NAME [ALT]  rc 0 when fvp_restored NAME ALT and surv is
#                         empty; else REPLY says what is wrong
# In BODY (FVSV_PTY_PRE): FV_TTY / FV_APP_HEADLESS unset, F = bin/fvserve,
# B = this bash; fvsv_held LINE...
# writes LINE... then holds the server's stdin until the server ($$ after
# an exec) is gone, writing `quit` once the file q exists (60 s at most). It
# ignores SIGINT: a typed Ctrl+C reaches the whole foreground process group,
# the writer too, even under --fv-ctrl-c key (bash's `read -n` of the
# terminal turns ISIG on while it waits: lib/sh/shtty.c tt_setonechar). A
# process substitution ignores INT, but bash 5.1 / 5.2 give its children
# (the writer's sleep) the default back (5.3 keeps them ignoring it:
# set_signal_async_ignored): the writer ended there, stdin before `quit`
# (bye eof). `trap ''` is inherited as ignored on every version. Test
# plumbing only, never a client's way: the writer starts nothing that needs
# INT, while a server started with INT ignored can never trap it (bash keeps
# a signal ignored at its start: no kbCtrlC, no Ctrl+C death) — a client
# catches INT instead (README, the lifetime).
fvsv_pty_init() {
    source "$FVSV_TESTS_DIR/../../fv.video/tests/fvv_pty.sh"
    FVP_ROOT=${FVSV_PTY_DIR:-$FVW_TMP/pty}   # (FVSV_PTY_DIR: a folder kept for a look)
    mkdir -p "$FVP_ROOT"
    fvp_detect
}
FVSV_PTY_PRE='unset FV_TTY FV_APP_HEADLESS
F=$(cd "${FVP_KB%/*}" && pwd)/bin/fvserve B=$BASH
fvsv_held() {
    local i
    trap "" INT
    printf "%s\n" "$@"
    for (( i = 0; i < 600; i++ )); do
        kill -0 "$$" 2>/dev/null || return 0
        if [[ -e $D/q ]]; then printf "quit\n"; return 0; fi
        sleep 0.1
    done
}
'
fvsv_pty_case() {
    local d=$FVP_ROOT/$1 w
    fvp_case "$1" "FVP_KB='$FVP_KBOOL'
$FVSV_PTY_PRE
$2"
    w=$(<"$d/wrap.sh")
    [[ $w == *"printf '%s' \"\$?\" > rc"* ]] || { printf 'fvsv_pty_case: wrap.sh has no rc line to patch\n' >&2; return 1; }
    w=${w/'printf '\''%s'\'' "$?" > rc'/'printf '\''%s'\'' "$?" > rc
if [[ -s spid ]]; then cp spid rpidS; n=0; while kill -0 "$(<spid)" 2>/dev/null && (( n++ < 200 )); do sleep 0.05; done; printf "%s" "$EPOCHREALTIME" > t_gone; fi
# (psln LINE: pid ppid pgid rest of a ps line; the Cygwin-family ps puts a
# status letter I / S / O first for a process waiting on a tty: dropped)
psln() {
    local a
    read -r a pid ppid pgid rest <<< "$1"
    if [[ $a == [[:alpha:]] ]]; then return 0; fi
    rest="$pgid $rest" pgid=$ppid ppid=$pid pid=$a
    rest=${rest% }
}
procs() {
    local pid ppid pgid rest g=$1 l
    case $OSTYPE in
        cygwin*|msys*) ps > ps.tmp 2>/dev/null ;;
        *) ps -e -o pid= -o ppid= -o pgid= -o args= > ps.tmp 2>/dev/null ;;
    esac
    while IFS= read -r l; do
        psln "$l"
        [[ $pid == "$$" || $pid == PID || $pgid != "$g" ]] && continue
        [[ $rest == */ps || $rest == "ps "* ]] && continue
        printf "%s %s\n" "$pid" "$rest"
    done < ps.tmp
}
PG=""
procs x > /dev/null
while IFS= read -r l; do psln "$l"; if [[ $pid == "$$" ]]; then PG=$pgid; fi; done < ps.tmp
n=0
while [[ -n $PG ]] && (( n++ < 50 )); do procs "$PG" > surv; [[ -s surv ]] || break; sleep 0.1; done'}
    printf '%s\n' "$w" > "$d/wrap.sh"
}
fvsv_pty_run() { fvp_run "$@" {FVW_ERRFD}>&-; }
fvsv_pty_ok() {
    local bad=''
    fvp_restored "$1" "${2:-1}" || bad=$REPLY
    if [[ -s $FVP_ROOT/$1/surv ]]; then bad+=" left:[$(<"$FVP_ROOT/$1/surv")]"; fi
    REPLY=$bad
    [[ -z $bad ]]
}
