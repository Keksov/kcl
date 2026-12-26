#!/usr/bin/env bash
[[ ${__KK_UNITS[@]@a} == A* ]] || source "${BASH_SOURCE%fv.serve.sh}../../kbool.sh" || return
kk.unit fv.serve || return $__kk_unit_rc

# fv.serve — the fv protocol utility (P5, face B; design
# kcl/docs/dev/fv/P5_DESIGN.md rev 2, owner decisions D42 / D43): a server
# that builds fv views from command lines on stdin and writes event lines on
# stdout, the UI on the terminal. Stages 5a-1 (the wire (§1), the id table,
# the number guard (§6.3), `hello` / `sync` / `quit`), 5a-2 (the loop,
# §4: TServeApp, the hook, the poll, the queue, the loop rule, the session's
# end, fv.serve.main), 5a-3 (the commands that build views, §2: window
# dialog [PALETTE: blue cyan gray] text label input button check radio list items set get getall
# title enable focus show hide close dump; one frame per drained batch)
# 5a-4 (the events, §5: key command click changed closed, the marks per
# server loop, coalescing; the injected input press type click), 5b-1
# (modal views, P5-8: exec, close of the top modal, M3's refusals), 5b-2
# (one-command dialogs, P5-9: dlg → answer, fv.dlg.run's host mode),
# 5b-3 (the status line and the menu bar, Q3 (b): status, menubar),
# 5b-4 (bin/fvserve's side: --in / --out as IFD / OFD, P5-16's net) and
# 5b-5 (the lifetime, P5-11: a failed write → exit 3, the signals'
# handler, the stderr buffer, --fv-ctrl-c, `resize`, a terminal's key EOF).
#
# The wire (§1, README "The wire"): a line is fields joined by one TAB, ended
# by LF; one CR before the LF dropped (so the last field cannot end in CR);
# inside a field `\t` TAB, `\n` LF, `\\` a backslash, `\-` (the whole field)
# the empty string (D43, Q2 (b)); any other backslash pair or a lone trailing
# backslash: `error SEQ bad-escape FIELD`, the command not run. A real empty
# field is accepted too (the split keeps empty fields). Blank lines and lines
# starting with `#` are skipped; every line read has a number SEQ (from 1).
# A line longer than __FVS_CAP characters (65 536; bash counts characters
# in a UTF-8 locale; a CR before the LF counts) is discarded up to its LF and
# answered `error SEQ line-too-long` once; the partial line kept between
# reads never grows past the cap (M1). NUL bytes are dropped by bash's read;
# so is a \x01 right after an invalid UTF-8 lead byte (a bash limit of
# `read -n` in a UTF-8 locale). The split runs in the C
# locale (byte-exact for invalid UTF-8).
#
# Safety (§6.3, P5-7): a client field is data only — never eval'd, never a
# printf format, a variable / function name or an unquoted pattern; an id is
# only an associative-array key (after fv.serve._idok), entries removed with
# `unset -v 'A[$k]'` only; every number goes through fv.serve._num (the
# pattern, the sign split, the field's range) before any arithmetic. No
# here-string anywhere: Git-bash, MSYS2 and Cygwin hang on a here-string of
# 65 536 characters or more (probed, 5a-1), and a line may be that long.
#
# Conventions (as the other fv units): locals `__fvs_*`, globals `__FVS_*`,
# instance names `__fvs_N`; fork-free; set -eu clean; character classes as
# lists (no ranges). A caller's nocasematch widens no client-visible match:
# the key / command prefixes and the escape letters are compared with
# `[ "$a" = "$b" ]`, and fv.serve._line clears nocasematch around the split
# and the verb dispatch (restored after).

kk.uses fv.dlg || return
# lazy image: the classes every session loads, hello and quit alone too (kklass LAZY_PLAN §7.3)
kk.lazy --eager TServeApp TDesktop TBackground || return

# ---- state ----------------------------------------------------------------------
# PROTO      the protocol major (§1.4)
# CAP        the line cap in characters (M1; the tests lower it)
# OFD        the fd the event lines go to (1; bin/fvserve's --out): digits
#            only — fv.serve._out writes `>&$__FVS_OFD` unquoted (bash 5.1),
#            the load sets 1, bin/fvserve a number, fv.serve.main refuses
#            anything else (255)
# SEQ        the number of the last line read (comments and blanks too)
# PART       the partial line kept between reads; DISC 1 while an over-long
#            line is discarded up to its LF; EOF 1 after the end of input
# BUF        what a split read gave past the line it ended (NSPLIT; empty
#            whenever EOF is 1); NSPLIT 1 = a timed read of a pipe, socket
#            or terminal does not stop at LF (bash < 5.3, fv.serve._take; set
#            at load, a test may set 0 / 1)
# QUIT       '' / quit / eof / error: the session ends (the hook unwinds
#            every loop, fv.serve._end); RC its exit status
# F          the fields of the line being run (unescaped)
# BAD        why fv.serve._num refused a number (the error's DETAIL)
# ID2V[id] = __fvs_N, V2ID[__fvs_N] = id, KIND[id] = the view's kind; NV the
#            last N
# RANGE[kind] = "LO HI": the range of a numeric field (§6.3); LO / HI are
#            arithmetic on server globals only (FV_SCREEN_W / _H)
# The loop (5a-2):
# IFD        the fd the command lines come from (0; bin/fvserve's --in)
# Q[]        the lines read and not yet run (as fv.serve._take gave them);
#            QH / QT the head's and the tail's index
# INJ[]      the injected key events "KEY|CHAR" (press / type: 5a-4); IH / IT
# STK[]      the server's exec stack: the application, then each view the
#            server's `exec` runs (5b-1); the loop rule compares with it
# APP        the application while fv.serve.main runs
# MORE       1: the last poll stopped on its budget or a partial line (the
#            next event read does not wait)
# KGONE      1 once the key input ended (headless without --fv-keys, or the
#            file ran out): the wait moves to stdin
# LAST       the clock (µs) of the last input (a line read, a key)
# TA / TQ    the read timeouts while active / after QAFTER µs of quiet
#            (--fv-idle; 0.05 / 0.25, 2 s); BUDGET the poll's slice in µs
# BLK        the SEQ of the last `blocked` line; HB 1 when the last drain
#            stopped at a blocked head; QS the queue index the quit scan behind
#            a blocked head has reached (each line scanned once)
# NOW        a test clock (fv.drivers' __FV_DR_NOW): '' = EPOCHREALTIME
# XCMD       a test hook: a function run for a verb the unit does not know
#            (rc 0: it took the line); '' none. TARITH 1: a test hook,
#            an arithmetic error right after the hello line (P5-16's net)
# DONE       0 while fv.serve.main runs, 1 once it returned (fv.serve._net)
# FOK[xVERB] the verbs that run inside a foreign loop (P5-15)
# GONE       1 after a failed event write (5b-5): nothing more is written
# SZ         "W H" the client was last told (hello, `resize`)
# HELLO / BYE 1 once the hello / a bye line was written (the signal handler
#            and the net write their bye only after a hello, never twice)
# NSIG       the server's signal handlers run (fv.serve._out's retry); INW 1
#            while an event write is under way; NFD the fd printf's own
#            error message goes to (2; /dev/null while fv.serve.main runs)
# KEEP       1: this libc keeps a failed write's bytes in stdout's buffer
#            (FreeBSD, macOS: libc stdio/fflush.c __sflush; set at load from
#            OSTYPE, a test may set 0 / 1), and bash flushes stdout once more
#            after every builtin before it purges it (execute_cmd.c,
#            execute_builtin_or_function): the line of a printf a trapped
#            signal cut goes out in that flush, which blocks until the client
#            reads — so no retry there (fv.serve._out), and no trap of a
#            signal can run until then. glibc, musl and newlib (Cygwin, MSYS2)
#            drop the bytes: the line is retried; so do NetBSD and OpenBSD
#            (4.4BSD's __sflush), and DragonFly for a write that wrote
#            nothing (it keeps only the rest of a partial one): KEEP 0 there.
# HOLD       1 on Cygwin / MSYS2 / Git-bash: a pipe with a few bytes free
#            takes a part of the line, a signal then ends that write(2) with
#            the short count, and stdio blocks again on the rest: no trap can
#            run until the client reads (CI 51971559223). Linux writes a line
#            up to PIPE_BUF whole or not at all.
#            OWNSIG the signals whose trap is fv.serve._sig's (set by
#            fv.serve.traps: "INT TERM HUP"; whoever replaces one of those
#            traps takes it out); DFL (fv.serve.main: KEEP or HOLD 1, no UI up) the
#            OWNSIG signals that keep their default action while an event
#            write is under way: such a signal then kills at once (no bye, as
#            during a blocked write), also in that second flush
declare -g __FVS_PROTO=1 __FVS_CAP=65536 __FVS_OFD=1 __FVS_SEQ=0 __FVS_PART='' __FVS_DISC=0 __FVS_EOF=0
declare -g __FVS_QUIT='' __FVS_RC=0 __FVS_BAD='' __FVS_NV=0 __FVS_GONE=0 __FVS_SZ=''
declare -g __FVS_HELLO=0 __FVS_BYE=0 __FVS_NSIG=0 __FVS_INW=0 __FVS_NFD=2
declare -g __FVS_OWNSIG=${__FVS_OWNSIG-}
declare -ga __FVS_DFL=()
declare -g __FVS_KEEP=0
if [[ $OSTYPE == freebsd* || $OSTYPE == darwin* ]]; then __FVS_KEEP=1; fi
declare -g __FVS_HOLD=0
if [[ $OSTYPE == cygwin* || $OSTYPE == msys* ]]; then __FVS_HOLD=1; fi
declare -g __FVS_BUF='' __FVS_NSPLIT=$(( BASH_VERSINFO[0] * 100 + BASH_VERSINFO[1] < 503 ))
declare -g __FVS_IFD=0 __FVS_QH=0 __FVS_QT=0 __FVS_IH=0 __FVS_IT=0 __FVS_APP='' __FVS_MORE=0 __FVS_KGONE=0 __FVS_LAST=0
declare -g __FVS_TA=0.05 __FVS_TQ=0.25 __FVS_QAFTER=2000000 __FVS_BUDGET=20000 __FVS_BLK=0 __FVS_HB=0 __FVS_QS=0
declare -g __FVS_NOW=${__FVS_NOW-} __FVS_XCMD=${__FVS_XCMD-} __FVS_TARITH=${__FVS_TARITH-} __FVS_DONE=1
declare -ga __FVS_F=() __FVS_Q=() __FVS_INJ=() __FVS_STK=()
declare -gA __FVS_FOK=([xpress]=1 [xtype]=1 [xclick]=1 [xget]=1 [xgetall]=1 [xdump]=1 [xsync]=1 [xhello]=1 [xquit]=1)
declare -gA __FVS_ID2V=() __FVS_V2ID=() __FVS_KIND=()
declare -gA __FVS_RANGE=([win.w]='4 FV_SCREEN_W' [win.h]='3 FV_SCREEN_H' [win.x]='0 FV_SCREEN_W-1'
    [win.y]='0 FV_SCREEN_H-1' [ctl.x]='0 998' [ctl.y]='0 998' [ctl.w]='1 999' [ctl.h]='1 99'
    [maxlen]='1 65535' [flags]='0 15' [index]='0 999999' [click.x]='0 FV_SCREEN_W-1'
    [click.y]='0 FV_SCREEN_H-1' [version]='1 999999' [winno]='0 9' [bool]='0 1' [list.w]='2 999' [buttons]='1 7')
# The views (5a-3): PAR[id] = a control's window id; KIDS[win] = its
# controls' ids in order, space-separated (ids hold no blank); SHOWN[win] 1
# after its first `show`. A list's items and marks: the arrays __SVFV_L<N>
# / __SVFV_M<N> (N of its __fvs_N; fv's List / Marks refuse names that
# start with _fv / __fv).
# CC / CCL: the control characters dropped from display texts (C0 and DEL;
# CCL keeps LF, a static text's new line). VERB[xVERB] = the function that
# runs a view verb; NF[VERB] = a control verb's most fields (none: no limit).
declare -gA __FVS_PAR=() __FVS_KIDS=() __FVS_SHOWN=()
declare -gA __FVS_VERB=([xwindow]=fv.serve._win [xdialog]=fv.serve._win [xtext]=fv.serve._ctl [xlabel]=fv.serve._ctl
    [xinput]=fv.serve._ctl [xbutton]=fv.serve._ctl [xcheck]=fv.serve._ctl [xradio]=fv.serve._ctl [xlist]=fv.serve._ctl
    [xitems]=fv.serve._op [xset]=fv.serve._op [xget]=fv.serve._op [xgetall]=fv.serve._op [xtitle]=fv.serve._op
    [xenable]=fv.serve._op [xfocus]=fv.serve._op [xshow]=fv.serve._op [xhide]=fv.serve._op [xclose]=fv.serve._op
    [xdump]=fv.serve._op [xpress]=fv.serve._inp [xtype]=fv.serve._inp [xclick]=fv.serve._inp [xexec]=fv.serve._exec
    [xdlg]=fv.serve._dlg [xstatus]=fv.serve._bar [xmenubar]=fv.serve._bar)
declare -gA __FVS_NF=([text]=7 [label]=7 [list]=7 [input]=8 [button]=8 [window]=7 [dialog]=7 [dump]=0 [get]=1
    [getall]=1 [focus]=1 [show]=1 [hide]=1 [close]=1 [title]=2 [enable]=2 [set]=2 [type]=1 [click]=4 [exec]=1)
declare -g __FVS_CC=$'\x01\x02\x03\x04\x05\x06\x07\x08\x09\x0a\x0b\x0c\x0d\x0e\x0f\x10\x11\x12\x13\x14\x15\x16\x17\x18\x19\x1a\x1b\x1c\x1d\x1e\x1f\x7f'
declare -g __FVS_CCL=${__FVS_CC//$'\n'/}
# The events (5a-4, §5): MK[D] 1 = the event the server's loop at depth D
# (${#STK[@]}: the application 1, each exec one more) handed out last is
# read at that loop's next GetEvent (P5-6; a foreign loop sets none; 5b-1's
# exec empties its slot at entry and exit: fv.serve._mkClear). TCH " ID
# ..." the controls touched since the last value check (Q7); VAL[id] the
# value the client last saw (made, `set`, written in `changed`). CLW / CLV:
# the window a handed-out cmClose names and its values then (`closed` once
# it is gone). KB[base] FV's key bases (`press`).
# The modal views (5b-1): CLX the view a `close` ended while it ran modal
# (its `exec` destroys it after its `result`; while set the queue stops).
declare -ga __FVS_MK=() __FVS_CLV=()
declare -g __FVS_TCH='' __FVS_CLW='' __FVS_CLX=''
declare -gA __FVS_VAL=() __FVS_KB=()

# fv.serve._reset — a new session: the reader, SEQ, the end flags, the id
# table, the queues and the loop's state emptied (the cap, the fds, the
# timeouts and the test hooks kept).
fv.serve._reset() {
    fv.serve._dropAll
    __FVS_PAR=() __FVS_KIDS=() __FVS_SHOWN=()
    __FVS_SEQ=0 __FVS_PART='' __FVS_DISC=0 __FVS_EOF=0 __FVS_QUIT='' __FVS_RC=0 __FVS_BAD='' __FVS_NV=0 __FVS_GONE=0
    __FVS_BUF='' __FVS_HELLO=0 __FVS_BYE=0 __FVS_INW=0
    __FVS_F=() __FVS_ID2V=() __FVS_V2ID=() __FVS_KIND=()
    __FVS_Q=() __FVS_QH=0 __FVS_QT=0 __FVS_INJ=() __FVS_IH=0 __FVS_IT=0 __FVS_STK=() __FVS_MORE=0 __FVS_KGONE=0
    __FVS_LAST=0 __FVS_BLK=0 __FVS_HB=0 __FVS_QS=0
    __FVS_MK=() __FVS_TCH='' __FVS_CLW='' __FVS_CLV=() __FVS_VAL=() __FVS_CLX=''
    return 0
}

# ---- writing ---------------------------------------------------------------------
# fv.serve._esc VALUE — REPLY = VALUE as a wire field: \ -> \\, TAB -> \t,
# LF -> \n, the empty string -> \-.
fv.serve._esc() {
    REPLY=$1
    if [[ -z $REPLY ]]; then REPLY='\-'; return 0; fi
    if [[ $REPLY == *[\\$'\t\n']* ]]; then
        REPLY=${REPLY//\\/\\\\}; REPLY=${REPLY//$'\t'/\\t}; REPLY=${REPLY//$'\n'/\\n}
    fi
    return 0
}

# fv.serve._out FIELD... — one event line (the fields escaped), one printf
# to __FVS_OFD (digits only: an unquoted target, bash 5.1's declare -f
# prints >&"FD" as &> FD); a `bye` line sets BYE. A write a trapped signal
# interrupted (EINTR: bash's traps have no SA_RESTART but CHLD / WINCH; NSIG
# counts the server's handlers) is retried — a line over PIPE_BUF cut after
# a part was written then repeats that part (accepted: rare); where KEEP is
# 1 bash's own flush after the printf has written the line (its unwritten
# rest): not retried — unless a second handler ran (NSIG 2 or more past
# the start): that flush may have been cut too, and bash purges what it
# kept (the line lost, or cut without its LF), so the session ends as for
# a failed write. DFL's signals keep their default action during the
# printf (KEEP's flush, HOLD's rest would hold their traps until the client reads); one
# that came a moment before `trap -` and is still pending then meets the
# default (bash's two `run_pending_traps: bad value` warnings; accepted:
# a window of microseconds). A
# write that fails with no signal seen (the client is gone; SIGPIPE ignored,
# bin/fvserve) ends the session (P5-11): GONE, RC 3, one line on stderr
# (bash's own message goes to NFD), every loop unwinds through the hook,
# nothing more is written (no `bye`). INW 1 while a write is under way. rc 0.
fv.serve._out() {
    local __fvs_l='' __fvs_f __fvs_n __fvs_r
    if (( __FVS_GONE )); then return 0; fi
    if [ "${1-}" = bye ]; then __FVS_BYE=1; fi
    for __fvs_f; do
        if [[ -z $__fvs_f || $__fvs_f == *[\\$'\t\n']* ]]; then fv.serve._esc "$__fvs_f"; __fvs_f=$REPLY; fi
        __fvs_l+=${__fvs_l:+$'\t'}$__fvs_f
    done
    while :; do
        __fvs_n=$__FVS_NSIG __FVS_INW=1 __fvs_r=0
        if (( ${#__FVS_DFL[@]} )); then trap - "${__FVS_DFL[@]}"; fi
        printf '%s\n' "$__fvs_l" 2>&$__FVS_NFD >&$__FVS_OFD || __fvs_r=1
        if (( ${#__FVS_DFL[@]} )); then fv.serve._traps "${__FVS_DFL[@]}"; fi
        __FVS_INW=0
        if (( ! __fvs_r )); then return 0; fi
        if (( __fvs_n == __FVS_NSIG )); then break; fi
        if (( __FVS_KEEP )); then
            if (( __FVS_NSIG - __fvs_n >= 2 )); then break; fi
            return 0
        fi
    done
    __FVS_GONE=1 __FVS_RC=3 __FVS_QUIT=${__FVS_QUIT:-gone}
    fv.serve._say 'the event output is gone (a write failed)'
}

# fv.serve._err CODE DETAIL — `error SEQ CODE DETAIL` for the line being run
# (§1.5); the caller cuts an echoed field to 64 characters.
fv.serve._err() { fv.serve._out error "$__FVS_SEQ" "$1" "${2-}"; }

# fv.serve._hello — the server's hello line (§1.4); SZ = its W H, HELLO.
fv.serve._hello() { __FVS_SZ="$FV_SCREEN_W $FV_SCREEN_H" __FVS_HELLO=1; fv.serve._out hello fvserve "$__FVS_PROTO" "$FV_SCREEN_W" "$FV_SCREEN_H"; }

# ---- reading ---------------------------------------------------------------------
# fv.serve._take FD [TIMEOUT] — one line from FD into REPLY (its CR kept;
# "\n" = a line over the cap, discarded). rc 0 a line; 1 the end of input
# (nothing more); 2 TIMEOUT ran out with the line incomplete (kept in PART:
# every byte read so far, on both paths below, so a caller may take again —
# fv.serve._poll does, D45). Every read is `-n CAP + 3 - ${#PART}`
# characters (M1): a read that fills it found no LF within the cap, so the
# line is discarded up to its LF. SLACK: PART alone is discarded only past
# CAP + 2 and a whole line is checked against CAP. A read that ends inside
# a character (a timeout; bash < 5.3's untimed read in bytes,
# fv.serve._readb) leaves its 2 or 3 bytes in PART, which ${#PART} counts
# as 2 or 3 characters: a line at the cap was refused under load (CI). A
# last line without LF before the end of input is a line. TIMEOUT 0 (`read
# -t 0` reads nothing): rc 2 at once when nothing waits, else the read waits
# 0.01 s.
# A timed read on bash < 5.3 (NSPLIT 1) does not stop at LF: bash 5.1 / 5.2
# check the timeout once more after the loop that read the delimiter (bash
# 5.1.16 builtins/read.def:744 CHECK_ALRM, 5.2.21 :819 check_read_timeout),
# so under load `read -t -n` returns 142 with the LF eaten (two lines run
# together) or with all N characters (PART over the cap). 5.3 fixed it
# (CHANGES, 5.3: "y. Fix for checking `read' builtin timeouts after we check
# for having read the delimiter"). The split read is `-d '' -n 4096` into
# BUF: LF is a plain byte, stored before any check (a NUL delimiter eaten so
# is one NUL, which a field cannot hold anyway); not -N, whose buffered
# reads (zreadn) keep bytes a timeout cuts off where `read -t 0` and the
# next `read -n` do not see them. fv.serve._cut takes the line out of BUF,
# the rest is the next call's (a line in BUF comes before EOF and before
# TIMEOUT 0's check); EOF is set with BUF empty (an end of input is read
# twice then: a pipe or a socket gives it again; a terminal wants a second
# ^D). The split read waits its
# TIMEOUT unless 4096 bytes come: on 5.1 / 5.2 a timed read costs its
# timeout. Everything but a regular file is read so (a pipe, a FIFO, a
# socket, a terminal: where a read waits for a writer and the timeout
# fires while the line comes; not `-p || -S || -t`: a named FIFO's
# /dev/fd/N is none of them on Git-bash, MSYS2 and Cygwin); a regular file
# is read at once and keeps `read -n`, which stops at the LF (nothing past
# a `quit` is read: 007 checks the fd's offset; a split read reads ahead),
# untimed on every bash: a regular file never blocks, and a timed read of
# it could still lose its LF on 5.1 / 5.2 (TIMEOUT 0 reads with 0.01 s).
fv.serve._take() {
    local __fvs_l __fvs_rc __fvs_n __fvs_f
    local -a __fvs_t=()
    if [[ -n $__FVS_BUF ]] && fv.serve._cut; then return 0; fi
    if (( __FVS_EOF )); then return 1; fi
    if [[ -n ${2-} ]]; then
        __fvs_t=(-t "$2")
        if [[ -z ${2//[0.]/} ]]; then
            read -r -t 0 -u "$1" || return 2
            __fvs_t=(-t 0.01)
        fi
    fi
    if (( __FVS_NSPLIT && ${#__fvs_t[@]} )) && [[ ! -f /dev/fd/$1 ]]; then
        while :; do
            __fvs_rc=0
            # (a readonly LC_ALL: no prefix, it would only warn — RA-1)
            if [[ ${LC_ALL[@]@a} == *r* ]]; then
                IFS= read -r "${__fvs_t[@]}" -d '' -n 4096 -u "$1" __FVS_BUF || __fvs_rc=$?
            else
                LC_ALL=C IFS= read -r "${__fvs_t[@]}" -d '' -n 4096 -u "$1" __FVS_BUF || __fvs_rc=$?
            fi
            if fv.serve._cut; then return 0; fi
            if (( __fvs_rc > 128 )); then return 2; fi
            if (( ! __fvs_rc )); then continue; fi
            __FVS_EOF=1
            if (( __FVS_DISC )); then __FVS_DISC=0 REPLY=$'\n'; return 0; fi
            if [[ -z $__FVS_PART ]]; then return 1; fi
            if (( ${#__FVS_PART} > __FVS_CAP )); then __FVS_PART='' REPLY=$'\n'; return 0; fi
            REPLY=$__FVS_PART __FVS_PART=''
            return 0
        done
    fi
    if (( ${#__fvs_t[@]} )) && [[ -f /dev/fd/$1 ]]; then __fvs_t=(); fi
    while :; do
        __fvs_n=$(( __FVS_CAP + 3 - ${#__FVS_PART} )) __fvs_l='' __fvs_rc=0
        fv.serve._readb "$1"
        if (( __fvs_f && ! __FVS_DISC )); then
            # (N read, no LF yet: PART keeps them; over the cap (+ SLACK):
            # discarded up to the LF)
            __FVS_PART+=$__fvs_l
            if (( ${#__FVS_PART} > __FVS_CAP + 2 )); then __FVS_DISC=1 __FVS_PART=''; fi
        fi
        if (( __fvs_rc > 128 )); then
            # (all N bytes and a timeout: bash 5.1 / 5.2, see above)
            if (( ! __fvs_f && ! __FVS_DISC )); then __FVS_PART+=$__fvs_l; fi
            return 2
        fi
        if (( __fvs_rc == 0 && __fvs_f )); then continue; fi
        if (( __fvs_rc )); then __FVS_EOF=1; fi
        __fvs_l=$__FVS_PART$__fvs_l __FVS_PART=''
        if (( __FVS_DISC )); then __FVS_DISC=0 REPLY=$'\n'; return 0; fi
        if (( __fvs_rc )) && [[ -z $__fvs_l ]]; then return 1; fi
        if (( ${#__fvs_l} > __FVS_CAP )); then REPLY=$'\n'; return 0; fi
        REPLY=$__fvs_l
        return 0
    done
}

# fv.serve._readb FD — fv.serve._take's line read: up to N (__fvs_n) bytes,
# timed by __fvs_t, in the C locale into __fvs_l, rc in __fvs_rc, __fvs_f 1
# = all N (no LF yet). Every read of fv.serve._take is in C (the split read
# too): in UTF-8 bash's `read` decodes characters and (a) on 5.1 / 5.2 takes
# the bytes after a lone lead byte into its character until one cannot
# continue it — the LF too: `sync<TAB>\303<LF>sync...` reads on as one line
# (every 5.1 / 5.2 on CI: .github/ci/readprobe.sh); (b) a timed read that
# times out inside a character loses the bytes after its first (5.3 too:
# e2 82, a pause, ac read as e2 ac). In C a byte is a character; the cap
# still counts characters (the caller's locale): SLACK, fv.serve._take's note.
fv.serve._readb() {
    if [[ ${LC_ALL[@]@a} != *r* ]]; then local LC_ALL=C; fi
    IFS= read -r "${__fvs_t[@]}" -n "$__fvs_n" -u "$1" __fvs_l || __fvs_rc=$?
    __fvs_f=$(( ${#__fvs_l} == __fvs_n ))
}

# fv.serve._cut — BUF (a split read's text) cut at its first LF: the line,
# PART before it, in REPLY ("\n" when it is over the cap or DISC was on: DISC
# ends), the rest left in BUF, rc 0. No LF: BUF joins PART (past CAP + 2:
# DISC, PART emptied) or the discard, BUF emptied, rc 1. The cap counts in
# the caller's locale (characters), the cut is fv.serve._lf's.
fv.serve._cut() {
    local __fvs_l
    if fv.serve._lf; then
        __fvs_l=$__FVS_PART$REPLY __FVS_PART=''
        if (( __FVS_DISC || ${#__fvs_l} > __FVS_CAP )); then __FVS_DISC=0 REPLY=$'\n'; else REPLY=$__fvs_l; fi
        return 0
    fi
    if (( ! __FVS_DISC )); then __FVS_PART+=$__FVS_BUF; fi
    __FVS_BUF=''
    if (( ${#__FVS_PART} > __FVS_CAP + 2 )); then __FVS_DISC=1 __FVS_PART=''; fi
    return 1
}

# fv.serve._lf — BUF cut at its first LF: REPLY = the text before it, BUF =
# the text after it, rc 0; no LF: rc 1, BUF kept. On bytes, in the C locale
# (in UTF-8 `%%` turns an invalid lead byte before a backslash into another
# character: Cygwin runtimes, 5.3.15; fv.serve._split's note); the head by
# `%%`, the rest by offset (`#*LF` is quadratic in the line's length).
fv.serve._lf() {
    if [[ ${LC_ALL[@]@a} != *r* ]]; then local LC_ALL=C; fi
    [[ $__FVS_BUF == *$'\n'* ]] || return 1
    REPLY=${__FVS_BUF%%$'\n'*}
    __FVS_BUF=${__FVS_BUF:${#REPLY}+1}
    return 0
}

# fv.serve._unesc FIELD — REPLY = FIELD unescaped; rc 1 = a bad escape. The
# field is split at its backslashes (word splitting, globbing off: linear,
# where a loop of ${s#*\\} is quadratic — seconds for a 64 KiB field); the
# escape letter compared with [ = ] (nocasematch cannot widen it). It runs in
# the caller's locale (fv.serve._split's C): byte-exact in UTF-8 too (an
# invalid lead byte next to a backslash or an escape: 245 cases probed, 5a-1
# round 1), so it sets none of its own.
fv.serve._unesc() {
    if [ "$1" = '\-' ]; then REPLY=''; return 0; fi
    local - IFS='\' __fvs_o __fvs_p __fvs_c __fvs_i=1 __fvs_n
    local -a __fvs_a
    set -f
    __fvs_a=( ${1}x )
    __fvs_n=${#__fvs_a[@]}
    __fvs_a[__fvs_n - 1]=${__fvs_a[__fvs_n - 1]%x}
    __fvs_o=${__fvs_a[0]}
    while (( __fvs_i < __fvs_n )); do
        __fvs_p=${__fvs_a[__fvs_i]}
        if [[ -z $__fvs_p ]]; then
            # two backslashes in a row (`\\`), or a lone one at the end
            if (( __fvs_i + 1 >= __fvs_n )); then return 1; fi
            __fvs_o+=\\${__fvs_a[__fvs_i + 1]} __fvs_i=$(( __fvs_i + 2 ))
            continue
        fi
        __fvs_c=${__fvs_p:0:1}
        if [ "$__fvs_c" = t ]; then __fvs_o+=$'\t'
        elif [ "$__fvs_c" = n ]; then __fvs_o+=$'\n'
        else return 1; fi
        __fvs_o+=${__fvs_p:1} __fvs_i=$(( __fvs_i + 1 ))
    done
    REPLY=$__fvs_o
    return 0
}

# fv.serve._split LINE — __FVS_F = LINE's fields, unescaped, empty ones kept
# (each field is prefixed with x so that TAB, IFS white space, never meets an
# empty one; globbing off; the C locale: in UTF-8 "${F[@]#x}" mangles an
# invalid byte before a backslash). rc 1 = a bad escape, REPLY the field as
# written.
fv.serve._split() {
    local - IFS=$'\t' __fvs_s __fvs_i
    if [[ ${LC_ALL[@]@a} != *r* ]]; then local LC_ALL=C; fi
    set -f
    __fvs_s=x${1//$'\t'/$'\t'x}
    __FVS_F=( $__fvs_s )
    __FVS_F=( "${__FVS_F[@]#x}" )
    for __fvs_i in "${!__FVS_F[@]}"; do
        [[ ${__FVS_F[__fvs_i]} == *\\* ]] || continue
        if ! fv.serve._unesc "${__FVS_F[__fvs_i]}"; then REPLY=${__FVS_F[__fvs_i]}; return 1; fi
        __FVS_F[__fvs_i]=$REPLY
    done
    return 0
}

# fv.serve._line LINE — run one line as read: SEQ + 1; the cap's marker
# answered; one CR at the end dropped; a blank or `#` line skipped; split,
# then the command (a caller's nocasematch off meanwhile: `HELLO` is no
# verb; restored after).
fv.serve._line() {
    local __fvs_s=$1 __fvs_nc=0
    __FVS_SEQ=$(( __FVS_SEQ + 1 ))
    if [[ $__fvs_s == $'\n' ]]; then fv.serve._err line-too-long "more than $__FVS_CAP characters"; return 0; fi
    __fvs_s=${__fvs_s%$'\r'}
    if [[ -z $__fvs_s || $__fvs_s == '#'* ]]; then return 0; fi
    if shopt -q nocasematch; then __fvs_nc=1; shopt -u nocasematch; fi
    if fv.serve._split "$__fvs_s"; then fv.serve._cmd; else fv.serve._err bad-escape "${REPLY:0:64}"; fi
    if (( __fvs_nc )); then shopt -s nocasematch; fi
    return 0
}

# fv.serve._feed [FD] — the in-process driver (tests; 5a-2's headless reader
# reuses it): read lines from FD (default 0) and run each until the end of
# input or the end of the session (nothing is read after it).
fv.serve._feed() {
    local __fvs_fd=${1:-0}
    while [[ -z $__FVS_QUIT ]] && fv.serve._take "$__fvs_fd"; do
        fv.serve._line "$REPLY"
    done
    return 0
}

# ---- names and numbers (§6.3) ----------------------------------------------------
# fv.serve._idok ID — rc 0 when ID is a client id: [A-Za-z_][A-Za-z0-9_.-]{0,63}
fv.serve._idok() {
    [[ -n $1 && ${#1} -le 64 && $1 != [!ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz_]* \
        && $1 != *[!ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789_.-]* ]]
}
# fv.serve._keyok NAME — rc 0 when NAME is a key name: kb[A-Za-z0-9]{1,24}
fv.serve._keyok() {
    [[ ${#1} -ge 3 && ${#1} -le 26 && ${1:2} != *[!ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789]* ]] \
        && [ "${1:0:2}" = kb ]
}
# fv.serve._cmdok NAME — rc 0 when NAME is a command name: cm[A-Za-z0-9_]{1,40}
fv.serve._cmdok() {
    [[ ${#1} -ge 3 && ${#1} -le 42 && ${1:2} != *[!ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789_]* ]] \
        && [ "${1:0:2}" = cm ]
}

# fv.serve._num NAME VALUE LO HI FIELD — NAME (the server's variable, never a
# client's) = VALUE when it is -?[0-9]{1,6} and in LO..HI; rc 1 otherwise,
# __FVS_BAD = "FIELD 'VALUE'" / "FIELD VALUE not in LO..HI". The sign split:
# `10#` takes no sign, so "-0012" is -10#0012 (H1). No arithmetic sees VALUE
# before the pattern held. NAME must not be one of the two functions' own
# locals (__fvs_num_* / __fvs_numf_*: it would be shadowed): rc 2, a
# server-side error on stderr.
fv.serve._num() {
    if [[ $1 == __fvs_num_* || $1 == __fvs_numf_* ]]; then
        printf 'fv.serve: internal: %s cannot be a number target\n' "$1" >&2
        return 2
    fi
    local -n __fvs_num_v=$1
    local __fvs_num_d=${2#-}
    if [[ -z $__fvs_num_d || ${#__fvs_num_d} -gt 6 || $__fvs_num_d == *[!0123456789]* ]]; then
        __FVS_BAD="$5 '${2:0:64}'"
        return 1
    fi
    __fvs_num_v=$(( ${2%%[0123456789]*}10#$__fvs_num_d ))
    if (( __fvs_num_v < $3 || __fvs_num_v > $4 )); then __FVS_BAD="$5 $2 not in $3..$4"; return 1; fi
    return 0
}

# fv.serve._numf NAME VALUE KIND FIELD — fv.serve._num with KIND's range
# (__FVS_RANGE, resolved against the screen size now). An unknown KIND (a
# server bug): rc 2, a server-side error on stderr, NAME untouched.
fv.serve._numf() {
    local __fvs_numf_r=${__FVS_RANGE[$3]-}
    if [[ -z $__fvs_numf_r ]]; then
        printf 'fv.serve: internal: no range for the kind %s\n' "$3" >&2
        return 2
    fi
    fv.serve._num "$1" "$2" "$(( ${__fvs_numf_r% *} ))" "$(( ${__fvs_numf_r#* } ))" "$4"
}

# ---- the id table (§1.3, §6.3) ---------------------------------------------------
# fv.serve._idNew ID KIND — REPLY = a new instance name __fvs_N for ID; rc 1
# with `bad-id` / `id-in-use` written.
fv.serve._idNew() {
    if ! fv.serve._idok "$1"; then fv.serve._err bad-id "${1:0:64}"; return 1; fi
    if [[ -n ${__FVS_ID2V[$1]-} ]]; then fv.serve._err id-in-use "$1"; return 1; fi
    __FVS_NV=$(( __FVS_NV + 1 ))
    REPLY=__fvs_$__FVS_NV
    __FVS_ID2V[$1]=$REPLY __FVS_V2ID[$REPLY]=$1 __FVS_KIND[$1]=$2
    return 0
}

# fv.serve._id ID — REPLY = ID's instance name; rc 1 with `bad-id` /
# `unknown-id` written.
fv.serve._id() {
    if ! fv.serve._idok "$1"; then fv.serve._err bad-id "${1:0:64}"; return 1; fi
    REPLY=${__FVS_ID2V[$1]-}
    if [[ -z $REPLY ]]; then fv.serve._err unknown-id "$1"; return 1; fi
    return 0
}

# fv.serve._idFree ID — ID's entries removed (none: nothing). Single-quoted
# subscripts: `unset -v` expands the key once (never `unset "A[$k]"`).
fv.serve._idFree() {
    local __fvs_k=$1 __fvs_v=${__FVS_ID2V[$1]-}
    if [[ -n $__fvs_v ]]; then unset -v '__FVS_V2ID[$__fvs_v]'; fi
    unset -v '__FVS_ID2V[$__fvs_k]' '__FVS_KIND[$__fvs_k]'
    return 0
}

# ---- the commands ----------------------------------------------------------------
# fv.serve._nf MAX — rc 0 when the line has at most MAX fields after its
# verb; else `bad-args` written (omitted trailing fields are empty ones).
fv.serve._nf() {
    if (( ${#__FVS_F[@]} - 1 <= $1 )); then return 0; fi
    fv.serve._err bad-args "${__FVS_F[0]} takes at most $1 fields (got $(( ${#__FVS_F[@]} - 1 )))"
    return 1
}

# fv.serve._cmd — run the command in __FVS_F (a table of verbs: the client's
# verb is only compared, never used as a name).
fv.serve._cmd() {
    local __fvs_x
    case ${__FVS_F[0]} in
        hello)
            fv.serve._nf 1 || return 0
            if [[ -n ${__FVS_F[1]-} ]]; then
                if ! fv.serve._numf __fvs_x "${__FVS_F[1]}" version VERSION; then fv.serve._err bad-number "$__FVS_BAD"; return 0; fi
                if (( __fvs_x != __FVS_PROTO )); then
                    # a session error (§1.4, §1.5): `bye error`, exit 2 at the end
                    fv.serve._err version "server speaks $__FVS_PROTO"
                    __FVS_QUIT=error; (( __FVS_GONE )) || __FVS_RC=2
                    return 0
                fi
            fi
            fv.serve._hello ;;
        sync)
            # the touched values checked (`changed`, 5a-4), the frame shown. The
            # token is the reply's last field: one ending in CR would lose it
            # at the client (§1.1), so it is refused
            fv.serve._nf 1 || return 0
            if [[ ${__FVS_F[1]-} == *$'\r' ]]; then fv.serve._err bad-text 'TOKEN ends in CR'; return 0; fi
            fv.serve._settle
            fv.serve._chg
            fv.views._showNow
            fv.serve._out sync "${__FVS_F[1]-}" ;;
        quit)
            # (the hook then unwinds every loop: fv.serve._end)
            if fv.serve._nf 0; then __FVS_QUIT=quit __FVS_RC=0; fi ;;
        *)
            # (the views' verbs (5a-3): the table VERB, keyed as FOK)
            __fvs_x=${__FVS_VERB[x${__FVS_F[0]}]-}
            if [[ -n $__fvs_x ]]; then "$__fvs_x"; return 0; fi
            if [[ -n $__FVS_XCMD ]] && "$__FVS_XCMD"; then return 0; fi
            fv.serve._err unknown-command "${__FVS_F[0]:0:64}" ;;
    esac
    return 0
}

# ---- the views (5a-3: §2.1 - §2.3) -----------------------------------------------
# fv.serve._mk NAME CLASS ARGS... — CLASS.new under the server's name NAME:
# __fvs_N holds `__fv`, which fv.views keeps for framework-made views (the
# two steps of fv.views._newReserved, whose ROLE cannot hold the `_`).
fv.serve._mk() {
    local __fvs_n=$1 __fvs_c=$2 __fvs_s=0
    shift 2
    __FV_VW_RESNAME=$__fvs_n
    "$__fvs_c.new" "$__fvs_n" "$@" || __fvs_s=$?
    __FV_VW_RESNAME=''
    return "$__fvs_s"
}

# fv.serve._clean TEXT [LF] — REPLY = TEXT without control characters (with
# LF: LF kept, a static text's new line), so that no client text switches
# fv's formatting (TStaticText's ^C centring, ^B).
fv.serve._clean() {
    if [[ -n ${2-} ]]; then REPLY=${1//[$__FVS_CCL]/}; else REPLY=${1//[$__FVS_CC]/}; fi
}

# fv.serve._words TEXT — the caller's __fvs_ws = TEXT's blank-separated words
# (globbing off).
fv.serve._words() { local - IFS=' '; set -f; __fvs_ws=( $1 ); }

# fv.serve._kind ID KIND... — REPLY = ID's instance name when ID's kind is
# one of KIND...; else rc 1, `bad-id` / `unknown-id` / `bad-kind` written.
fv.serve._kind() {
    local __fvs_i=$1 __fvs_k
    fv.serve._id "$1" || return 1
    shift
    for __fvs_k; do if [ "${__FVS_KIND[$__fvs_i]}" = "$__fvs_k" ]; then return 0; fi; done
    fv.serve._err bad-kind "${__FVS_F[0]} $__fvs_i: ${__FVS_KIND[$__fvs_i]}"
    return 1
}

# fv.serve._opt VALUE WORD N — rc 0 when the optional field N is empty or
# WORD; else `bad-args`, rc 1.
fv.serve._opt() {
    if [[ -z $1 ]] || [ "$1" = "$2" ]; then return 0; fi
    fv.serve._err bad-args "${__FVS_F[0]}: field $3 is $2 or empty"
    return 1
}

# fv.serve._nums NAME VALUE KIND FIELD ... — fv.serve._numf per quad; the
# first refusal: `bad-number`, rc 1.
fv.serve._nums() {
    while (( $# >= 4 )); do
        if ! fv.serve._numf "$1" "$2" "$3" "$4"; then fv.serve._err bad-number "$__FVS_BAD"; return 1; fi
        shift 4
    done
}

# fv.serve._val ID — REPLY = the value of ID (§2.2): an input's text; a
# check's 0 / 1 per item; a radio's index; a list's focused index, then its
# marked ones (multi), one field, blank-separated; a text's / label's /
# button's text.
fv.serve._val() {
    local __fvs_v=${__FVS_ID2V[$1]} __fvs_i __fvs_s=''
    local -n __fvs_d=${__fvs_v}_data
    case ${__FVS_KIND[$1]} in
        input) fv.dialogs.getText "$__fvs_v"; REPLY=$RESULT ;;
        check)
            local -n __fvs_ci=${__fvs_v}_items
            for (( __fvs_i = 0; __fvs_i < ${#__fvs_ci[@]}; __fvs_i++ )); do __fvs_s+=$(( (${__fvs_d[Value]:-0} >> __fvs_i) & 1 )); done
            REPLY=$__fvs_s ;;
        radio) REPLY=${__fvs_d[Value]:-0} ;;
        list)
            local -n __fvs_lm=__SVFV_M${__fvs_v#__fvs_}
            REPLY=${__fvs_d[Focused]:-0}
            for __fvs_i in "${!__fvs_lm[@]}"; do if [[ -n ${__fvs_lm[__fvs_i]} && ${__fvs_lm[__fvs_i]} != 0 ]]; then REPLY+=" $__fvs_i"; fi; done ;;
        button) REPLY=${__fvs_d[Title]-} ;;
        *) REPLY=${__fvs_d[Text]-} ;;
    esac
}

# fv.serve._pairs WIN — the caller's __fvs_l = "ID VALUE" for each control of
# WIN that has a value (input, check, radio, list), in their order.
fv.serve._pairs() {
    local -a __fvs_ws
    local __fvs_q __fvs_k
    __fvs_l=()
    fv.serve._words "${__FVS_KIDS[$1]-}"
    for __fvs_q in "${__fvs_ws[@]}"; do
        __fvs_k=${__FVS_KIND[$__fvs_q]}
        if [[ $__fvs_k != text && $__fvs_k != label && $__fvs_k != button ]]; then fv.serve._val "$__fvs_q"; __fvs_l+=("$__fvs_q" "$REPLY"); fi
    done
}

# fv.serve._forget WIN — WIN's and its controls' entries removed (the id
# table, PAR, KIDS, SHOWN, the lists' arrays); the views are the caller's.
fv.serve._forget() {
    local -a __fvs_ws
    local __fvs_k=$1 __fvs_q
    fv.serve._words "${__FVS_KIDS[$1]-}"
    for __fvs_q in "${__fvs_ws[@]}"; do
        if [ "${__FVS_KIND[$__fvs_q]-}" = list ]; then fv.serve._lfree "${__FVS_ID2V[$__fvs_q]#__fvs_}"; fi
        unset -v '__FVS_PAR[$__fvs_q]' '__FVS_VAL[$__fvs_q]'
        fv.serve._idFree "$__fvs_q"
    done
    unset -v '__FVS_KIDS[$__fvs_k]' '__FVS_SHOWN[$__fvs_k]'
    fv.serve._idFree "$__fvs_k"
}
# fv.serve._lfree N — the list arrays __SVFV_L<N> / __SVFV_M<N> removed (the
# namerefs' targets).
fv.serve._lfree() {
    local -n __fvs_la=__SVFV_L$1 __fvs_lm=__SVFV_M$1
    unset -v '__fvs_la' '__fvs_lm'
}
# fv.serve._dropAll — every server window destroyed when it still lives (one
# never shown has no owner to destroy it) and forgotten.
fv.serve._dropAll() {
    local __fvs_q __fvs_v
    for __fvs_q in "${!__FVS_KIDS[@]}"; do
        __fvs_v=${__FVS_ID2V[$__fvs_q]-}
        if [[ -n $__fvs_v && -n ${__FV_VW_LIVE[$__fvs_v]-} ]]; then "$__fvs_v.delete" || :; fi
        fv.serve._forget "$__fvs_q"
    done
}

# fv.serve._first WIN — the first time (`show`, `exec`): WIN's first
# selectable, visible, enabled control focused.
fv.serve._first() {
    local -a __fvs_ws
    local __fvs_t
    if [[ -n ${__FVS_SHOWN[$1]-} ]]; then return 0; fi
    __FVS_SHOWN[$1]=1
    fv.serve._words "${__FVS_KIDS[$1]}"
    for __fvs_t in "${__fvs_ws[@]}"; do
        local -n __fvs_cd=${__FVS_ID2V[$__fvs_t]}_data
        if (( (${__fvs_cd[Options]:-0} & FV_OF_SELECTABLE) && (${__fvs_cd[State]:-0} & FV_SF_VISIBLE) && !(${__fvs_cd[State]:-0} & FV_SF_DISABLED) )); then
            fv.views.select "${__FVS_ID2V[$__fvs_t]}"
            return 0
        fi
    done
}

# fv.serve._nosel V CMD ARG... — CMD run; while a server modal runs, with
# the window V not selectable meanwhile: inserting, showing, hiding or
# deleting a selectable window resets the desktop's Current (FV's
# ResetCurrent: the front-most selectable one), which would take the focus
# from the modal (execView made it not selectable).
fv.serve._nosel() {
    local __fvs_o
    if (( ${#__FVS_STK[@]} < 2 )); then "${@:2}"; return; fi
    local -n __fvs_nd=${1}_data
    __fvs_o=${__fvs_nd[Options]:-0}
    __fvs_nd[Options]=$(( __fvs_o & ~FV_OF_SELECTABLE ))
    "${@:2}" || :
    if [[ -n ${__FV_VW_LIVE[$1]-} ]]; then __fvs_nd[Options]=$__fvs_o; fi
}

# fv.serve._close WIN V — WIN (instance V) destroyed (out of its owner
# first), its ids freed, `closed WIN cmClose ID VALUE …`.
fv.serve._close() {
    local -a __fvs_l
    fv.serve._pairs "$1"
    local -n __fvs_cd=${2}_data
    if [[ -n ${__fvs_cd[Owner]-} ]]; then fv.serve._nosel "$2" fv.views.delete "${__fvs_cd[Owner]}" "$2"; fi
    "$2.delete" || :
    fv.serve._forget "$1"
    fv.serve._out closed "$1" cmClose "${__fvs_l[@]}"
}

# fv.serve._win — `window ID X Y W H TITLE [NUMBER]` / `dialog ID X Y W H
# TITLE [PALETTE]`: a TWindow / TDialog, inserted by `show`; X / Y empty =
# centred on the desktop (the screen without one). PALETTE (a dialog's only):
# `blue` / `cyan` / `gray` = FV's dpBlueDialog / dpCyanDialog / dpGrayDialog
# (TDialog's Palette field); empty or absent = gray; any other word:
# `bad-args`, nothing made. A window's controls get TWindow's palette (FV).
fv.serve._win() {
    local -a __fvs_a=()
    __fvs_a=("${__FVS_F[@]}")
    local __fvs_x=0 __fvs_y=0 __fvs_w __fvs_h __fvs_no=0 __fvs_dw=$FV_SCREEN_W __fvs_dh=$FV_SCREEN_H __fvs_t __fvs_v __fvs_pl=$FV_DP_GRAYDIALOG
    fv.serve._nf "${__FVS_NF[${__fvs_a[0]}]}" || return 0
    fv.serve._nums __fvs_w "${__fvs_a[4]-}" win.w W __fvs_h "${__fvs_a[5]-}" win.h H || return 0
    if [[ -n ${__fvs_a[2]-} ]]; then fv.serve._nums __fvs_x "${__fvs_a[2]}" win.x X || return 0; fi
    if [[ -n ${__fvs_a[3]-} ]]; then fv.serve._nums __fvs_y "${__fvs_a[3]}" win.y Y || return 0; fi
    if [[ -n ${__fvs_a[7]-} ]]; then
        if [ "${__fvs_a[0]}" = window ]; then
            fv.serve._nums __fvs_no "${__fvs_a[7]}" winno NUMBER || return 0
        else
            case ${__fvs_a[7]} in
                blue) __fvs_pl=$FV_DP_BLUEDIALOG ;;
                cyan) __fvs_pl=$FV_DP_CYANDIALOG ;;
                gray) ;;
                *) fv.serve._err bad-args 'dialog: field 7 is blue, cyan, gray or empty'; return 0 ;;
            esac
        fi
    fi
    if [[ -n ${FV_DESKTOP-} && -n ${__FV_VW_LIVE[$FV_DESKTOP]-} ]]; then
        local -n __fvs_dd=${FV_DESKTOP}_data
        __fvs_dw=${__fvs_dd[SizeX]:-0} __fvs_dh=${__fvs_dd[SizeY]:-0}
    fi
    if [[ -z ${__fvs_a[2]-} ]]; then __fvs_x=$(( __fvs_dw > __fvs_w ? (__fvs_dw - __fvs_w) / 2 : 0 )); fi
    if [[ -z ${__fvs_a[3]-} ]]; then __fvs_y=$(( __fvs_dh > __fvs_h ? (__fvs_dh - __fvs_h) / 2 : 0 )); fi
    fv.serve._clean "${__fvs_a[6]-}"
    __fvs_t=$REPLY
    fv.serve._idNew "${__fvs_a[1]-}" "${__fvs_a[0]}" || return 0
    __fvs_v=$REPLY
    if [ "${__fvs_a[0]}" = window ]; then
        fv.serve._mk "$__fvs_v" TWindow "$__fvs_x" "$__fvs_y" "$(( __fvs_x + __fvs_w ))" "$(( __fvs_y + __fvs_h ))" "$__fvs_t" "$__fvs_no"
    else
        fv.serve._mk "$__fvs_v" TDialog "$__fvs_x" "$__fvs_y" "$(( __fvs_x + __fvs_w ))" "$(( __fvs_y + __fvs_h ))" "$__fvs_t"
    fi || { fv.serve._idFree "${__fvs_a[1]}"; fv.serve._err refused "${__fvs_a[0]} ${__fvs_a[1]}"; return 0; }
    if (( __fvs_pl != FV_DP_GRAYDIALOG )); then
        local -n __fvs_wd=${__fvs_v}_data
        __fvs_wd[Palette]=$__fvs_pl
        fv.views.resetPalette "$__fvs_v" || :
    fi
    __FVS_KIDS[${__fvs_a[1]}]=''
}

# fv.serve._ctl — a control in a window (§2.1): `text ID WIN X Y W H TEXT`,
# `label ID WIN X Y W TEXT [LINK]`, `input ID WIN X Y W MAXLEN [VALUE]
# [password]`, `button ID WIN X Y W LABEL [COMMAND] [default]` (2 rows: the
# shadow), `check` / `radio ID WIN X Y W H ITEM...`, `list ID WIN X Y W H
# [multi]` (its scroll bar the last column). X / Y inside the frame (+ 1);
# every check before the first view is made; inserted into WIN.
fv.serve._ctl() {
    local -a __fvs_a=() __fvs_it=()
    __fvs_a=("${__FVS_F[@]}")
    local __fvs_k=${__FVS_F[0]} __fvs_id=${__FVS_F[1]-} __fvs_p=${__FVS_F[2]-} __fvs_pv __fvs_v __fvs_x __fvs_y __fvs_w
    local __fvs_h=1 __fvs_m=0 __fvs_l='' __fvs_c=cmOK __fvs_t='' __fvs_f __fvs_n
    if [[ -n ${__FVS_NF[$__fvs_k]-} ]]; then fv.serve._nf "${__FVS_NF[$__fvs_k]}" || return 0; fi
    fv.serve._kind "$__fvs_p" window dialog || return 0
    __fvs_pv=$REPLY
    __fvs_f=ctl.w
    if [ "$__fvs_k" = list ]; then __fvs_f=list.w; fi
    fv.serve._nums __fvs_x "${__fvs_a[3]-}" ctl.x X __fvs_y "${__fvs_a[4]-}" ctl.y Y __fvs_w "${__fvs_a[5]-}" $__fvs_f W || return 0
    if [[ $__fvs_k != label && $__fvs_k != input && $__fvs_k != button ]]; then
        fv.serve._nums __fvs_h "${__fvs_a[6]-}" ctl.h H || return 0
    elif [ "$__fvs_k" = button ]; then __fvs_h=2; fi
    case $__fvs_k in
        text) fv.serve._clean "${__fvs_a[7]-}" LF; __fvs_t=$REPLY ;;
        label)
            fv.serve._clean "${__fvs_a[6]-}"
            __fvs_t=$REPLY
            if [[ -n ${__fvs_a[7]-} ]]; then
                fv.serve._id "${__fvs_a[7]}" || return 0
                __fvs_l=$REPLY
                if ! [ "${__FVS_PAR[${__fvs_a[7]}]-}" = "$__fvs_p" ]; then fv.serve._err bad-kind "LINK ${__fvs_a[7]}: not a control of $__fvs_p"; return 0; fi
            fi ;;
        input)
            fv.serve._nums __fvs_m "${__fvs_a[6]-}" maxlen MAXLEN || return 0
            fv.serve._opt "${__fvs_a[8]-}" password 8 || return 0 ;;
        button)
            fv.serve._clean "${__fvs_a[6]-}"
            __fvs_t=$REPLY
            if [[ -n ${__fvs_a[7]-} ]]; then
                if ! fv.serve._cmdok "${__fvs_a[7]}"; then fv.serve._err bad-command "${__fvs_a[7]:0:64}"; return 0; fi
                __fvs_c=${__fvs_a[7]}
            fi
            fv.serve._opt "${__fvs_a[8]-}" default 8 || return 0
            if [[ -n ${__fvs_a[8]-} ]]; then __fvs_m=$FV_BF_DEFAULT; else __fvs_m=$FV_BF_NORMAL; fi ;;
        list) fv.serve._opt "${__fvs_a[7]-}" multi 7 || return 0 ;;
    esac
    if [[ $__fvs_k == check || $__fvs_k == radio ]]; then
        for __fvs_f in "${__fvs_a[@]:7}"; do fv.serve._clean "$__fvs_f"; __fvs_it+=("$REPLY"); done
        if [ "$__fvs_k" = check ] && (( ${#__fvs_it[@]} > 32 )); then fv.serve._err bad-args "check: at most 32 items"; return 0; fi
    fi
    fv.serve._idNew "$__fvs_id" "$__fvs_k" || return 0
    __fvs_v=$REPLY __fvs_n=${REPLY#__fvs_}
    set -- "$(( __fvs_x + 1 ))" "$(( __fvs_y + 1 ))" "$(( __fvs_x + 1 + __fvs_w ))" "$(( __fvs_y + 1 + __fvs_h ))"
    case $__fvs_k in
        text) fv.serve._mk "$__fvs_v" TStaticText "$@" "$__fvs_t" ;;
        label) fv.serve._mk "$__fvs_v" TLabel "$@" "$__fvs_t" "$__fvs_l" ;;
        input) fv.serve._mk "$__fvs_v" TInputLine "$@" "$__fvs_m" ;;
        button) fv.serve._mk "$__fvs_v" TButton "$@" "$__fvs_t" "$__fvs_c" "$__fvs_m" ;;
        check) fv.serve._mk "$__fvs_v" TCheckBoxes "$@" "${__fvs_it[@]}" ;;
        radio) fv.serve._mk "$__fvs_v" TRadioButtons "$@" "${__fvs_it[@]}" ;;
        list)
            declare -ga "__SVFV_L$__fvs_n=()" "__SVFV_M$__fvs_n=()"
            fv.views._newReserved "$__fvs_v" bar TScrollBar "$(( $3 - 1 ))" "$2" "$3" "$4" \
                && fv.serve._mk "$__fvs_v" TListBox "$1" "$2" "$(( $3 - 1 ))" "$4" 1 "${__fvs_v}__fvbar" \
                && fv.views.insert "$__fvs_pv" "${__fvs_v}__fvbar" ;;
    esac || { fv.serve._lfree "$__fvs_n"; fv.serve._idFree "$__fvs_id"; fv.serve._err refused "$__fvs_k $__fvs_id"; return 0; }
    fv.views.insert "$__fvs_pv" "$__fvs_v"
    __FVS_PAR[$__fvs_id]=$__fvs_p
    __FVS_KIDS[$__fvs_p]+=" $__fvs_id"
    local -n __fvs_d=${__fvs_v}_data
    case $__fvs_k in
        input)
            if [[ -n ${__fvs_a[8]-} ]]; then __fvs_d[PasswordChar]='*'; fi
            if [[ -n ${__fvs_a[7]-} ]]; then fv.dialogs.setText "$__fvs_v" "${__fvs_a[7]}"; fi ;;
        list)
            fv.dialogs.newList "$__fvs_v" "__SVFV_L$__fvs_n"
            if [[ -n ${__fvs_a[7]-} ]]; then __fvs_d[Marks]=__SVFV_M$__fvs_n; fi ;;
    esac
    if [[ $__fvs_k == input || $__fvs_k == check || $__fvs_k == radio || $__fvs_k == list ]]; then fv.serve._val "$__fvs_id"; __FVS_VAL[$__fvs_id]=$REPLY; fi
    return 0
}

# fv.serve._op — the commands on a view (§2.1): `items ID set|add ITEM...`
# (a list, radio or check: replaced / appended), `set ID VALUE...` (§2.2; a
# list's indexes as one field or several), `get ID` → `value ID VALUE`,
# `getall WIN` → `values WIN ID VALUE ...`, `title ID TEXT`, `enable ID 0|1`
# (sfDisabled), `focus ID`, `show WIN` (modeless: inserted, brought up, the
# first time its first selectable control focused), `hide ID`, `close WIN`
# (destroyed: `closed WIN cmClose ID VALUE ...`), `dump` (`row N TEXT` per
# screen row, then `dump end`). While a server modal runs (M3, 5b-1): `show`
# / `hide` of it `modal`, of another window inserted behind every window, not
# selected (a `show` after the modal brings it up); `focus` only of a
# control of the top modal (`not-in-modal`); `close` of the top modal ends
# it (fv.serve._exec destroys it after its `result`), of a lower one
# `not-top-modal`; a window's `hide` / `close` keeps the modal's focus
# (fv.serve._nosel).
fv.serve._op() {
    local -a __fvs_a=() __fvs_l=() __fvs_ws=() __fvs_ix=()
    __fvs_a=("${__FVS_F[@]}")
    local __fvs_k=${__FVS_F[0]} __fvs_id=${__FVS_F[1]-} __fvs_v __fvs_i __fvs_n=0 __fvs_t='' __fvs_s
    # (`title` of a text, label or button: its text, as `set`)
    __fvs_s=${__FVS_KIND[${__fvs_id:-.}]-}
    if [[ $__fvs_k == title && ( $__fvs_s == text || $__fvs_s == label || $__fvs_s == button ) ]]; then __fvs_k=set; fi
    # (`set` of a list: its indexes as several fields too)
    if [[ -n ${__FVS_NF[$__fvs_k]-} ]] && ! [[ $__fvs_k == set && $__fvs_s == list ]]; then
        fv.serve._nf "${__FVS_NF[$__fvs_k]}" || return 0
    fi
    case $__fvs_k in
        dump)
            if [[ -z $__FVS_APP ]]; then fv.serve._err refused 'no screen'; return 0; fi
            for (( __fvs_i = 0; __fvs_i < FV_SCREEN_H; __fvs_i++ )); do
                fv.video.getRow "$__fvs_i" || break
                fv.serve._out row "$__fvs_i" "$RESULT"
            done
            fv.serve._out dump end ;;
        get)
            fv.serve._kind "$__fvs_id" text label input button check radio list || return 0
            fv.serve._val "$__fvs_id"
            fv.serve._out value "$__fvs_id" "$REPLY" ;;
        getall)
            fv.serve._kind "$__fvs_id" window dialog || return 0
            fv.serve._pairs "$__fvs_id"
            fv.serve._out values "$__fvs_id" "${__fvs_l[@]}" ;;
        items)
            fv.serve._kind "$__fvs_id" list radio check || return 0
            __fvs_v=$REPLY
            if [[ ${__fvs_a[2]-} != set && ${__fvs_a[2]-} != add ]]; then fv.serve._err bad-args "items ID set|add ITEM..."; return 0; fi
            for __fvs_t in "${__fvs_a[@]:3}"; do fv.serve._clean "$__fvs_t"; __fvs_l+=("$REPLY"); done
            local -n __fvs_d=${__fvs_v}_data
            if [ "${__FVS_KIND[$__fvs_id]}" = list ]; then
                local -n __fvs_li=__SVFV_L${__fvs_v#__fvs_} __fvs_lm=__SVFV_M${__fvs_v#__fvs_}
                __fvs_n=${__fvs_d[Focused]:-0}
                if [ "${__fvs_a[2]}" = set ]; then __fvs_li=("${__fvs_l[@]}") __fvs_lm=() __fvs_n=0; else __fvs_li+=("${__fvs_l[@]}"); fi
                fv.dialogs.newList "$__fvs_v" "__SVFV_L${__fvs_v#__fvs_}"
                if (( __fvs_n )); then fv.views.listFocusItem "$__fvs_v" "$__fvs_n"; fi
            else
                local -n __fvs_ci=${__fvs_v}_items
                if [ "${__fvs_a[2]}" = add ]; then __fvs_l=("${__fvs_ci[@]}" "${__fvs_l[@]}"); fi
                if [ "${__FVS_KIND[$__fvs_id]}" = check ] && (( ${#__fvs_l[@]} > 32 )); then fv.serve._err bad-args "check: at most 32 items"; return 0; fi
                if (( ${__fvs_d[Value]:-0} >= ${#__fvs_l[@]} )) && [ "${__FVS_KIND[$__fvs_id]}" = radio ]; then __fvs_d[Value]=0; fi
                fv.dialogs.setItems "$__fvs_v" "${__fvs_l[@]}"
            fi ;;
        set)
            fv.serve._kind "$__fvs_id" text label input button check radio list || return 0
            __fvs_v=$REPLY __fvs_t=${__fvs_a[2]-}
            local -n __fvs_d=${__fvs_v}_data
            case ${__FVS_KIND[$__fvs_id]} in
                input) fv.dialogs.setText "$__fvs_v" "$__fvs_t" ;;
                text) fv.serve._clean "$__fvs_t" LF; fv.dialogs.setLabel "$__fvs_v" "$REPLY" ;;
                label) fv.serve._clean "$__fvs_t"; fv.dialogs.setLabel "$__fvs_v" "$REPLY" ;;
                button) fv.serve._clean "$__fvs_t"; fv.dialogs.setTitle "$__fvs_v" "$REPLY" ;;
                check)
                    local -n __fvs_ci=${__fvs_v}_items
                    if [[ ${#__fvs_t} -ne ${#__fvs_ci[@]} || $__fvs_t == *[!01]* ]]; then fv.serve._err bad-args "VALUE: ${#__fvs_ci[@]} digits 0 / 1"; return 0; fi
                    for (( __fvs_i = 0; __fvs_i < ${#__fvs_t}; __fvs_i++ )); do
                        if [ "${__fvs_t:__fvs_i:1}" = 1 ]; then __fvs_n=$(( __fvs_n | 1 << __fvs_i )); fi
                    done
                    __fvs_d[Value]=$__fvs_n
                    fv.views.drawView "$__fvs_v" ;;
                radio)
                    local -n __fvs_ci=${__fvs_v}_items
                    if ! fv.serve._num __fvs_n "$__fvs_t" 0 "$(( ${#__fvs_ci[@]} - 1 ))" INDEX; then fv.serve._err bad-number "$__FVS_BAD"; return 0; fi
                    __fvs_d[Value]=$__fvs_n __fvs_d[Sel]=$__fvs_n
                    fv.views.drawView "$__fvs_v" ;;
                list)
                    local -n __fvs_li=__SVFV_L${__fvs_v#__fvs_} __fvs_lm=__SVFV_M${__fvs_v#__fvs_}
                    __fvs_s=''
                    for __fvs_t in "${__fvs_a[@]:2}"; do __fvs_s+=" $__fvs_t"; done
                    fv.serve._words "$__fvs_s"
                    if (( ${#__fvs_ws[@]} < 1 )) || { [[ -z ${__fvs_d[Marks]-} ]] && (( ${#__fvs_ws[@]} > 1 )); }; then
                        fv.serve._err bad-args "VALUE: the focused index, then the marked ones (multi)"; return 0
                    fi
                    for __fvs_t in "${__fvs_ws[@]}"; do
                        if ! fv.serve._num __fvs_n "$__fvs_t" 0 "$(( ${#__fvs_li[@]} - 1 ))" INDEX; then fv.serve._err bad-number "$__FVS_BAD"; return 0; fi
                        __fvs_ix+=("$__fvs_n")
                    done
                    __fvs_lm=()
                    for __fvs_n in "${__fvs_ix[@]:1}"; do __fvs_lm[__fvs_n]=1; done
                    fv.views.listFocusItem "$__fvs_v" "${__fvs_ix[0]}"
                    fv.views.drawView "$__fvs_v" ;;
            esac ;;
        title)
            fv.serve._kind "$__fvs_id" window dialog || return 0
            __fvs_v=$REPLY
            local -n __fvs_d=${__fvs_v}_data
            fv.serve._clean "${__fvs_a[2]-}"
            __fvs_d[Title]=$REPLY
            if [[ -n ${__FV_VW_LIVE[${__fvs_v}__fvframe]-} ]]; then fv.views.drawView "${__fvs_v}__fvframe"; fi ;;
        enable)
            fv.serve._kind "$__fvs_id" text label input button check radio list || return 0
            __fvs_v=$REPLY
            fv.serve._nums __fvs_n "${__fvs_a[2]-}" bool ENABLE || return 0
            fv.views.setState "$__fvs_v" "$FV_SF_DISABLED" "$(( 1 - __fvs_n ))"
            fv.views.drawView "$__fvs_v" ;;
        focus)
            fv.serve._kind "$__fvs_id" window dialog input button check radio list || return 0
            if (( ${#__FVS_STK[@]} > 1 )) && ! [ "${__FVS_ID2V[${__FVS_PAR[$__fvs_id]:-.}]-}" = "${__FVS_STK[-1]}" ]; then
                fv.serve._err not-in-modal "$__fvs_id"; return 0
            fi
            fv.views.focus "$REPLY" || : ;;
        hide)
            fv.serve._id "$__fvs_id" || return 0
            __fvs_v=$REPLY
            local -n __fvs_d=${__fvs_v}_data
            if (( ${__fvs_d[State]:-0} & FV_SF_MODAL )); then fv.serve._err modal "$__fvs_id"; return 0; fi
            if [[ -n ${__FVS_KIDS[$__fvs_id]+x} ]]; then fv.serve._nosel "$__fvs_v" fv.views.hide "$__fvs_v"; else fv.views.hide "$__fvs_v"; fi
            if [[ -n ${__FV_VW_LIVE[${__fvs_v}__fvbar]-} ]]; then fv.views.hide "${__fvs_v}__fvbar"; fi ;;
        show)
            fv.serve._kind "$__fvs_id" window dialog || return 0
            __fvs_v=$REPLY
            if [[ -z ${FV_DESKTOP-} ]]; then fv.serve._err refused 'no desktop'; return 0; fi
            local -n __fvs_d=${__fvs_v}_data
            if (( ${__fvs_d[State]:-0} & FV_SF_MODAL )); then fv.serve._err modal "$__fvs_id"; return 0; fi
            if (( ${#__FVS_STK[@]} > 1 )); then
                # (M3: in front of the desktop's background, behind every
                # window; not selected, the first control not focused yet)
                local -n __fvs_dl=${FV_DESKTOP}_views __fvs_dd=${FV_DESKTOP}_data
                __fvs_t=${__fvs_dl[0]-}
                if ! [ "$__fvs_t" = "${__fvs_dd[Background]-}" ]; then __fvs_t=''; fi
                if [[ -z ${__fvs_d[Owner]-} ]]; then fv.serve._nosel "$__fvs_v" fv.views.insertBefore "$FV_DESKTOP" "$__fvs_v" "$__fvs_t"; fi
                if (( ! (${__fvs_d[State]:-0} & FV_SF_VISIBLE) )); then fv.serve._nosel "$__fvs_v" fv.views.show "$__fvs_v"; fi
                return 0
            fi
            if [[ -z ${__fvs_d[Owner]-} ]]; then fv.views.insert "$FV_DESKTOP" "$__fvs_v"; fi
            if (( ! (${__fvs_d[State]:-0} & FV_SF_VISIBLE) )); then fv.views.show "$__fvs_v"; fi
            fv.views.select "$__fvs_v"
            fv.serve._first "$__fvs_id" ;;
        close)
            fv.serve._kind "$__fvs_id" window dialog || return 0
            __fvs_v=$REPLY
            local -n __fvs_d=${__fvs_v}_data
            if (( ${__fvs_d[State]:-0} & FV_SF_MODAL )); then
                # (the top modal ended now, destroyed when its exec returns;
                # the queue stops meanwhile: fv.serve._drain)
                if (( ${#__FVS_STK[@]} < 2 )) || ! [ "${__FVS_STK[-1]}" = "$__fvs_v" ]; then fv.serve._err not-top-modal "$__fvs_id"; return 0; fi
                __FVS_CLX=$__fvs_v
                fv.views.endModal "$__fvs_v" cmCancel || :
                return 0
            fi
            fv.serve._close "$__fvs_id" "$__fvs_v" ;;
    esac
    # (the value the client saw: no `changed` for its own `set` / `items`)
    if [[ ( $__fvs_k == set || $__fvs_k == items ) && -n ${__FVS_VAL[${__fvs_id:-.}]+x} ]]; then fv.serve._val "$__fvs_id"; __FVS_VAL[$__fvs_id]=$REPLY; fi
    return 0
}

# ---- the modal views (5b-1: P5-8, §2.1, §5.3) ------------------------------------
# fv.serve._exec — `exec DLG`: the dialog DLG runs modal inside the command
# (FV's execView on the desktop; the queue is global, the inner loop's hook
# drains on; a TWindow is refused: `bad-kind`, nothing but close would end
# it). Refused: DLG already modal (`already-modal`), 32 running
# (`refused`), no desktop. Pushed on STK, its depth's mark slot emptied at
# the entry and the exit (a mark its loop left must not come back at the
# next loop of that depth); the first control focused the first time (as
# `show`); a dialog on the desktop shown and brought up, not selected (the
# outer modal keeps the desktop's Current for execView to restore). After
# it: the outer modal brought back in front, or (none left) the desktop's
# Current reset when the restored one was hidden or closed meanwhile; the
# values checked (§5.3 rule 3), `result WIN COMMAND ID VALUE …`;
# WIN stays alive (`exec` again works) unless `close` ended it (CLX): then
# destroyed, `closed WIN …` (rule 5). `quit` / stdin's end: the latch ends
# every loop, so each exec answers cmCancel, the innermost first (rule 6).
fv.serve._exec() {
    local -a __fvs_l=()
    local __fvs_id=${__FVS_F[1]-} __fvs_v __fvs_r __fvs_n __fvs_r2
    fv.serve._nf 1 || return 0
    fv.serve._kind "$__fvs_id" dialog || return 0
    __fvs_v=$REPLY
    if [[ -z ${FV_DESKTOP-} ]] || (( ! ${#__FVS_STK[@]} )); then fv.serve._err refused 'no desktop'; return 0; fi
    local -n __fvs_d=${__fvs_v}_data
    if (( ${__fvs_d[State]:-0} & FV_SF_MODAL )); then fv.serve._err already-modal "$__fvs_id"; return 0; fi
    if (( ${#__FVS_STK[@]} > 32 )); then fv.serve._err refused 'more than 32 modal views'; return 0; fi
    # (not selectable meanwhile: no ResetCurrent, as fv.serve._nosel)
    __fvs_n=${__fvs_d[Options]:-0} __fvs_d[Options]=$(( ${__fvs_d[Options]:-0} & ~FV_OF_SELECTABLE ))
    if [[ -n ${__fvs_d[Owner]-} ]]; then fv.views.makeFirst "$__fvs_v"; fi
    fv.views.show "$__fvs_v"
    __fvs_d[Options]=$__fvs_n
    fv.serve._first "$__fvs_id"
    __fvs_n=$(( ${#__FVS_STK[@]} + 1 ))
    fv.serve._mkClear "$__fvs_n"
    __FVS_STK+=("$__fvs_v")
    RESULT=''
    fv.views.execView "$FV_DESKTOP" "$__fvs_v" || :
    __fvs_r=${RESULT:-cmCancel}
    fv.serve._mkClear "$__fvs_n"
    unset -v '__FVS_STK[__fvs_n - 1]'
    if (( ${#__FVS_STK[@]} > 1 )); then
        # (a modal still runs: back in front — WIN may cover it; not
        # selectable while modal, so no ResetCurrent)
        fv.views.makeFirst "${__FVS_STK[-1]}"
    else
        # (the Current execView restored hidden or gone meanwhile: FV's
        # ResetCurrent, as a hide / close without the modal does)
        __fvs_r2="${FV_DESKTOP}_data[Current]"
        __fvs_r2=${!__fvs_r2-}
        __fvs_r2="${__fvs_r2:-__fvs_0}_data[State]"
        if (( ! (${!__fvs_r2:-0} & FV_SF_VISIBLE) )); then fv.views._resetCurrent "$FV_DESKTOP"; fi
    fi
    fv.serve._chg
    if [[ -n ${__FV_VW_LIVE[$__fvs_v]-} ]]; then fv.serve._pairs "$__fvs_id"; fi
    fv.serve._out result "$__fvs_id" "$__fvs_r" "${__fvs_l[@]}"
    if [ "$__FVS_CLX" = "$__fvs_v" ]; then __FVS_CLX='' __fvs_n=c; fi
    if [[ -z ${__FV_VW_LIVE[$__fvs_v]-} ]]; then fv.serve._forget "$__fvs_id"
    elif [ "$__fvs_n" = c ]; then fv.serve._close "$__fvs_id" "$__fvs_v"; fi
}

# ---- the one-command dialogs (5b-2: P5-9, §2.1, §5.1) ----------------------------
# fv.serve._dlg — `dlg ID ARGV…`: fv.dlg.run ARGV… (word for word; an empty
# field an empty word) in the server's application — fv.dlg's host mode, its
# modal on the desktop (in front of a running exec), a foreign `modal` loop
# (P5-15: no marks, other verbs `blocked`) — then `answer ID RC TEXT TAG…`
# (fv.dlg's 0 / 1 / 255, RESULT, FV_DLG_TAGS one field each). ID is checked
# and taken as a view's while the dialog runs, freed after its answer. ARGV
# is parsed first by fv.dlg's own parser (a friend use: its record is the
# __fvl_* locals here), so that before any screen change a malformed call
# and --help / --version are `bad-args` (fv.dlg's message, cut), the gauge
# is `refused` (§1.5: the server's loop reads no percentages), and so are
# the options of the terminal (fv.dlg's TOPT: --fv-headless, --fv-keys, …)
# and of the result's fd (--stdout / --stderr / --output-fd: the server's
# stdout is the protocol's). fv.dlg's refusals after the parse (a textbox's
# file, a desktop too small): `answer ID 255 \-`, its line on the server's
# stderr. `quit` / stdin's end meanwhile: `answer ID 255 \-` first, then
# each exec's `result`, then `bye`.
fv.serve._dlg() {
    local -a __fvs_a=() __fvl_p=()
    __fvs_a=("${__FVS_F[@]:2}")
    local -A __fvl_o=()
    local __fvs_id=${__FVS_F[1]-} __fvs_k='' __fvs_r=0 __fvl_w='' __fvl_err='' __fvl_m=''
    fv.serve._idNew "$__fvs_id" dlg || return 0
    # (no application: fv.dlg would start its own on the terminal)
    if [[ -z $__FVS_APP ]]; then __fvs_k='refused no desktop'
    elif ! fv.dlg._parse "${__fvs_a[@]}"; then __fvs_k="bad-args $__fvl_err"
    elif [[ -n $__fvl_m ]]; then __fvs_k="bad-args '$__fvl_m' is for the command (fvdlg)"
    elif [ "$__fvl_w" = gauge ]; then __fvs_k='refused a gauge in dlg (the server reads no percentages)'
    elif [[ -n ${__fvl_o[out]+x} ]]; then __fvs_k='refused --stdout / --stderr / --output-fd: the result is the answer line'
    else
        for __fvs_r in headless keys size fvout times ascii mouse screen; do   # (fv.dlg._call's list)
            if [[ -n ${__fvl_o[$__fvs_r]+x} ]]; then __fvs_k="refused ${__FV_DL_TOPT[$__fvs_r]} belongs to the server"; break; fi
        done
        __fvs_r=0
    fi
    if [[ -n $__fvs_k ]]; then
        fv.serve._idFree "$__fvs_id"
        __fvs_k=${__fvs_k:0:200}
        fv.serve._err "${__fvs_k%% *}" "${__fvs_k#* }"
        return 0
    fi
    fv.dlg.run "${__fvs_a[@]}" || __fvs_r=$?
    __fvs_a=("${FV_DLG_TAGS[@]}")
    fv.serve._idFree "$__fvs_id"
    fv.serve._out answer "$__fvs_id" "$__fvs_r" "$RESULT" "${__fvs_a[@]}"
}

# ---- the status line and the menu bar (5b-3: Q3 (b), §2.1) -----------------------
# fv.serve._bar — `status TEXT KEY COMMAND …`: a TStatusLine on the last row
# over the triples (TStatusLine.new's; no `def` groups: the server's views
# have no help contexts), KEY empty = a click-only item; `menubar WORD…`:
# fv.menus.menuBar with the word list (item / line / sub … end). Again:
# replaced; no fields: removed. All checked before anything changes: the
# triples' count, the menu list by fv.menus' own parser (a friend use: its
# record is the __fvm_* locals here, its message __FV_MN_ERR, nothing
# printed) → `bad-args`; every KEY against the key table (`bad-key`), every
# COMMAND as a button's (`bad-command`); texts without control characters.
# The desktop re-laid between them (fv.serve._desk). Their commands come
# back as `command \- COMMAND \-` (the marks; cmQuit: fv.serve._getEvent).
fv.serve._bar() {
    local -a __fvs_a=() __fvm_tt=() __fvm_tp=() __fvm_tk=() __fvm_tc=() __fvm_th=() __fvm_ts=() __fvm_sl=()
    __fvs_a=("${__FVS_F[@]:1}")
    local __fvs_k=${__FVS_F[0]} __fvs_i
    if [[ -z $__FVS_APP ]]; then fv.serve._err refused 'no application'; return 0; fi
    if [ "$__fvs_k" = status ]; then
        if (( ${#__fvs_a[@]} % 3 )); then fv.serve._err bad-args "status TEXT KEY COMMAND ...: the fields come as triples (got ${#__fvs_a[@]})"; return 0; fi
        for (( __fvs_i = 0; __fvs_i < ${#__fvs_a[@]}; __fvs_i += 3 )); do
            fv.serve._clean "${__fvs_a[__fvs_i]}"
            __fvs_a[__fvs_i]=$REPLY __fvm_tk+=("${__fvs_a[__fvs_i + 1]}") __fvm_tc+=("${__fvs_a[__fvs_i + 2]}")
        done
    elif (( ${#__fvs_a[@]} )); then
        for __fvs_i in "${!__fvs_a[@]}"; do fv.serve._clean "${__fvs_a[__fvs_i]}"; __fvs_a[__fvs_i]=$REPLY; done
        __FV_MN_ERR=''
        if ! VERBOSE_KKLASS=quiet fv.menus._mparse menubar "${__fvs_a[@]}"; then fv.serve._err bad-args "${__FV_MN_ERR:0:200}"; return 0; fi
    fi
    for __fvs_i in "${!__fvm_tk[@]}"; do
        if [[ -n ${__fvm_tk[__fvs_i]} ]] && ! fv.serve._keyname "${__fvm_tk[__fvs_i]}"; then fv.serve._err bad-key "${__fvm_tk[__fvs_i]:0:64}"; return 0; fi
        if [[ -n ${__fvm_tc[__fvs_i]} || $__fvs_k == status ]] && ! fv.serve._cmdok "${__fvm_tc[__fvs_i]}"; then
            fv.serve._err bad-command "${__fvm_tc[__fvs_i]:0:64}"; return 0
        fi
    done
    if [ "$__fvs_k" = menubar ]; then
        fv.serve._desk fv.menus.menuBar "${__fvs_a[@]}" || fv.serve._err refused 'menubar'
    else
        fv.serve._desk fv.serve._sl "${__fvs_a[@]}" || fv.serve._err refused 'status'
    fi
    return 0
}
# fv.serve._sl [TEXT KEY COMMAND]... — the status line (FV_STATUSLINE)
# destroyed, then (triples given) made again as APP__fvstatus, inserted.
fv.serve._sl() {
    if [[ -n ${FV_STATUSLINE-} && -n ${__FV_VW_LIVE[$FV_STATUSLINE]-} ]]; then
        fv.views.delete "$__FVS_APP" "$FV_STATUSLINE" || :
        "$FV_STATUSLINE.delete" || :
    fi
    FV_STATUSLINE=''
    if (( ! $# )); then return 0; fi
    local -n __fvs_ad=${__FVS_APP}_data
    fv.views._newReserved "$__FVS_APP" status TStatusLine 0 "$(( ${__fvs_ad[SizeY]:-0} - 1 ))" "${__fvs_ad[SizeX]:-0}" "${__fvs_ad[SizeY]:-0}" "$@" || return
    FV_STATUSLINE=$RESULT
    fv.views.insert "$__FVS_APP" "$FV_STATUSLINE"
}
# fv.serve._desk CMD ARG... — CMD run, then the desktop between the menu
# bar's row and the status line's (fv.views.locate); its windows keep their
# bounds (their grow modes off meanwhile: FV's windows grow with the
# desktop, gfGrowRel), so the client's coordinates stay. CMD's rc.
fv.serve._desk() {
    local -A __fvs_g=()
    local __fvs_q __fvs_y=0 __fvs_b __fvs_s=0
    if [[ -z ${FV_DESKTOP-} || -z ${__FV_VW_LIVE[$FV_DESKTOP]-} ]]; then "$@"; return; fi
    local -n __fvs_dd=${FV_DESKTOP}_data __fvs_dl=${FV_DESKTOP}_views __fvs_ad=${__FVS_APP}_data
    for __fvs_q in "${__fvs_dl[@]}"; do
        if [ "$__fvs_q" = "${__fvs_dd[Background]-}" ]; then continue; fi
        local -n __fvs_qd=${__fvs_q}_data
        __fvs_g[$__fvs_q]=${__fvs_qd[GrowMode]:-0} __fvs_qd[GrowMode]=0
    done
    "$@" || __fvs_s=$?
    __fvs_b=${__fvs_ad[SizeY]:-0}
    if [[ -n ${FV_MENUBAR-} && -n ${__FV_VW_LIVE[$FV_MENUBAR]-} ]]; then __fvs_y=1; fi
    if [[ -n ${FV_STATUSLINE-} && -n ${__FV_VW_LIVE[$FV_STATUSLINE]-} ]]; then __fvs_b=$(( __fvs_b - 1 )); fi
    if (( ${__fvs_dd[OriginY]:-0} != __fvs_y || ${__fvs_dd[SizeY]:-0} != __fvs_b - __fvs_y )); then
        fv.views.locate "$FV_DESKTOP" 0 "$__fvs_y" "${__fvs_ad[SizeX]:-0}" "$__fvs_b" || :
    fi
    for __fvs_q in "${!__fvs_g[@]}"; do
        if [[ -n ${__FV_VW_LIVE[$__fvs_q]-} ]]; then local -n __fvs_qd=${__fvs_q}_data; __fvs_qd[GrowMode]=${__fvs_g[$__fvs_q]}; fi
    done
    return "$__fvs_s"
}

# ---- the events and the injected input (5a-4: §5, §2.1) --------------------------
# fv.serve._kbInit — KB: the bases of FV's key names (fv.keyboard's README).
fv.serve._kbInit() {
    local __fvs_k
    for __fvs_k in {A..Z} {0..9} F{1..35} Up Down Left Right Home End PgUp PgDn Ins Del Center Esc Enter Tab Back \
        Space Minus Equal LftBrack RgtBrack SemiCol Quote OpQuote BkSlash Comma Period Slash Backslash RBracket Caret Underscore; do
        __FVS_KB[$__fvs_k]=1
    done
}
fv.serve._kbInit

# fv.serve._keyname NAME — rc 0 when NAME is an FV key name: kb, then Ctrl,
# Alt, Shift (each optional, in this order), then a base of KB (kbF5,
# kbShiftTab, kbCtrlAltDel). Compared only, never evaluated.
fv.serve._keyname() {
    local __fvs_b=${1#kb}
    fv.serve._keyok "$1" || return 1
    __fvs_b=${__fvs_b#Ctrl} __fvs_b=${__fvs_b#Alt}
    __fvs_b=${__fvs_b#Shift}
    [[ -n $__fvs_b && -n ${__FVS_KB[$__fvs_b]-} ]]
}

# fv.serve._inp — the input a client injects (§2.1, P5-10): `press KEY…`
# (every name checked before any key is queued: `bad-key`; an Alt + letter
# or digit carries its character, as fv.keyboard's, for the hot keys),
# `type TEXT` (one kbChar per character; a control character: `bad-text`),
# `click X Y [BUTTONS] [double]` (a mouse down at the screen cell, BUTTONS
# FV's bits, 1 left by default, then the up). The event source hands them
# out before the terminal's next key; the next command waits until their
# events are written (P5-5).
fv.serve._inp() {
    local -a __fvs_a=()
    __fvs_a=("${__FVS_F[@]}")
    local __fvs_k __fvs_c __fvs_x __fvs_y __fvs_b=1 __fvs_i
    if [[ -n ${__FVS_NF[${__fvs_a[0]}]-} ]]; then fv.serve._nf "${__FVS_NF[${__fvs_a[0]}]}" || return 0; fi
    case ${__fvs_a[0]} in
        press)
            if (( ${#__fvs_a[@]} < 2 )); then fv.serve._err bad-args 'press KEY...'; return 0; fi
            for __fvs_k in "${__fvs_a[@]:1}"; do
                if ! fv.serve._keyname "$__fvs_k"; then fv.serve._err bad-key "${__fvs_k:0:64}"; return 0; fi
            done
            for __fvs_k in "${__fvs_a[@]:1}"; do
                __fvs_c=''
                if [[ $__fvs_k == kbAlt? ]]; then __fvs_c=${__fvs_k:5}; __fvs_c=${__fvs_c,}; fi
                fv.serve._inject "$__fvs_k" "$__fvs_c"
            done ;;
        type)
            __fvs_k=${__fvs_a[1]-}
            if [[ $__fvs_k == *[$__FVS_CC]* ]]; then fv.serve._err bad-text 'a control character (press its key)'; return 0; fi
            for (( __fvs_i = 0; __fvs_i < ${#__fvs_k}; __fvs_i++ )); do fv.serve._inject kbChar "${__fvs_k:__fvs_i:1}"; done ;;
        click)
            fv.serve._nums __fvs_x "${__fvs_a[1]-}" click.x X __fvs_y "${__fvs_a[2]-}" click.y Y || return 0
            if [[ -n ${__fvs_a[3]-} ]]; then fv.serve._nums __fvs_b "${__fvs_a[3]}" buttons BUTTONS || return 0; fi
            fv.serve._opt "${__fvs_a[4]-}" double 4 || return 0
            fv.serve._inject "evMouseDown $__fvs_x $__fvs_y $__fvs_b ${__fvs_a[4]:+1}"
            fv.serve._inject "evMouseUp $__fvs_x $__fvs_y 0" ;;
    esac
    return 0
}

# fv.serve._mkClear D — the slot of the server loop at depth D emptied
# (5b-1's exec: at its entry and exit, D its loop's depth).
fv.serve._mkClear() {
    unset -v '__FVS_MK[$1]'
}

# fv.serve._focus — the caller's __fvs_w / __fvs_c = the id of the server
# window selected on the desktop / of its focused control ('' none).
fv.serve._focus() {
    local __fvs_p
    __fvs_w='' __fvs_c=''
    if [[ -z ${FV_DESKTOP-} ]]; then return 0; fi
    __fvs_p="${FV_DESKTOP}_data[Current]"
    __fvs_w=${__FVS_V2ID[${!__fvs_p:-.}]-}
    if [[ -n $__fvs_w ]]; then __fvs_p="${__FVS_ID2V[$__fvs_w]}_data[Current]"; __fvs_c=${__FVS_V2ID[${!__fvs_p:-.}]-}; fi
}

# fv.serve._got — an event was handed out (the hook's step 4, the caller's
# __fvs_own): in the server's own loop its depth's slot set (P5-6); the
# focused control touched (Q7); an evCommand cmClose naming a server window
# (FV_EV_INFO, the frame's icon; none: the selected one): the touched values
# checked now (`changed` before `closed`, §5.3 rule 3), the window's values
# kept for `closed` (written once the window is gone: fv.serve._evts).
fv.serve._got() {
    local -a __fvs_l
    local __fvs_w __fvs_c
    if (( __fvs_own )); then __FVS_MK[${#__FVS_STK[@]}]=1; fi
    fv.serve._focus
    if [[ -n $__fvs_c && $__FVS_TCH != *" $__fvs_c "* ]]; then __FVS_TCH+=" $__fvs_c "; fi
    if [ "$FV_EV_WHAT" = evCommand ] && [ "$FV_EV_COMMAND" = cmClose ]; then
        if [[ -n $FV_EV_INFO ]]; then __fvs_w=${__FVS_V2ID[$FV_EV_INFO]-}; fi
        if [[ -n ${__FVS_KIDS[${__fvs_w:-.}]+x} ]]; then
            fv.serve._chg
            fv.serve._pairs "$__fvs_w"
            __FVS_CLW=$__fvs_w __FVS_CLV=("${__fvs_l[@]}")
        fi
    fi
}

# fv.serve._evts — the hook's steps 1 and 2 (§4.2; the caller's __fvs_own):
# the window a handed-out cmClose named gone → `closed WIN cmClose ID VALUE
# …`, its ids freed; in the server's own loop, what its last dispatch left
# unhandled (its depth's slot; FV_EV_* as the dispatch left it): an
# evCommand → `command WIN COMMAND SOURCE` (SOURCE the button, WIN its
# window; the values first, §5.3 rule 3), an evKeyDown → `key WIN VIEW KEY
# CHAR` (Q6: only keys no view took), an evMouseDown → `click …`
# (fv.serve._click); then, when the burst is over — no injected key queued,
# no key in fv.keyboard's queue or on the key fd (fv.keyboard.pollKeyEvent:
# `read -t 0`, a waiting key decoded and kept for the next read; the end of
# the key input is none, and after it nothing is polled) — `changed`
# for the touched controls (Q7, fv.serve._chg).
fv.serve._evts() {
    local __fvs_d=${#__FVS_STK[@]} __fvs_w __fvs_c
    if [[ -n $__FVS_CLW ]]; then
        __fvs_c=${__FVS_ID2V[$__FVS_CLW]-}
        if [[ -n $__fvs_c && -z ${__FV_VW_LIVE[$__fvs_c]-} ]]; then
            fv.serve._forget "$__FVS_CLW"
            fv.serve._out closed "$__FVS_CLW" cmClose "${__FVS_CLV[@]}"
        fi
        __FVS_CLW='' __FVS_CLV=()
    fi
    if (( __fvs_own )) && [[ -n ${__FVS_MK[__fvs_d]-} ]]; then
        unset -v '__FVS_MK[__fvs_d]'
        case $FV_EV_WHAT in
            evCommand) fv.serve._cmdEv ;;
            evKeyDown) fv.serve._focus; fv.serve._out key "$__fvs_w" "$__fvs_c" "$FV_EV_KEY" "$FV_EV_CHAR" ;;
            evMouseDown) fv.serve._click ;;
        esac
    fi
    if [[ -n $__FVS_TCH ]] && (( __FVS_IH >= __FVS_IT )) && { (( __FVS_KGONE )) || ! fv.keyboard.pollKeyEvent 2>/dev/null; }; then
        fv.serve._chg
    fi
}

# fv.serve._cmdEv — `command WIN COMMAND SOURCE` for the evCommand in
# FV_EV_* (SOURCE the button, WIN its window; none: `\-` — a menu item, a
# status key); the values first (§5.3 rule 3).
fv.serve._cmdEv() {
    local __fvs_c='' __fvs_w
    if [[ -n $FV_EV_INFO ]]; then __fvs_c=${__FVS_V2ID[$FV_EV_INFO]-}; fi
    __fvs_w=${__FVS_PAR[${__fvs_c:-.}]-}
    fv.serve._chg
    fv.serve._out command "$__fvs_w" "$FV_EV_COMMAND" "$__fvs_c"
}

# fv.serve._chg — `changed WIN ID VALUE` for each touched control and the
# one focused now whose value differs from VAL (the value the client last
# saw), in the order they were touched; the touched set emptied (none: a
# no-op). A control no longer live is skipped.
fv.serve._chg() {
    local -a __fvs_ws
    local __fvs_w __fvs_c __fvs_q __fvs_v
    if [[ -z $__FVS_TCH ]]; then return 0; fi
    fv.serve._focus
    fv.serve._words "$__FVS_TCH $__fvs_c"
    __FVS_TCH=''
    for __fvs_q in "${__fvs_ws[@]}"; do
        __fvs_v=${__FVS_ID2V[$__fvs_q]-}
        if [[ -z $__fvs_v || -z ${__FV_VW_LIVE[$__fvs_v]-} || -z ${__FVS_VAL[$__fvs_q]+x} ]]; then continue; fi
        fv.serve._val "$__fvs_q"
        if [[ $REPLY != "${__FVS_VAL[$__fvs_q]}" ]]; then
            __FVS_VAL[$__fvs_q]=$REPLY
            fv.serve._out changed "${__FVS_PAR[$__fvs_q]}" "$__fvs_q" "$REPLY"
        fi
    done
}

# fv.serve._click — `click WIN VIEW X Y BUTTONS DOUBLE` for the mouse press
# in FV_EV_*: WIN the selected server window when the cell is in it (a press
# nobody took lies there or outside every window), VIEW its visible control
# at the cell (the last made wins), X Y in VIEW, else in WIN, else the
# screen's.
fv.serve._click() {
    local -a __fvs_ws
    local __fvs_w __fvs_c __fvs_q __fvs_v __fvs_p __fvs_x=$FV_EV_MOUSE_X __fvs_y=$FV_EV_MOUSE_Y
    fv.serve._focus
    __fvs_c='' __fvs_v=${__FVS_ID2V[${__fvs_w:-.}]-}
    if [[ -n $__fvs_v ]] && fv.views.mouseInView "$__fvs_v" "$__fvs_x" "$__fvs_y"; then
        fv.serve._words "${__FVS_KIDS[$__fvs_w]-}"
        for __fvs_q in "${__fvs_ws[@]}"; do
            __fvs_p="${__FVS_ID2V[$__fvs_q]}_data[State]"
            if (( ${!__fvs_p:-0} & FV_SF_VISIBLE )) && fv.views.mouseInView "${__FVS_ID2V[$__fvs_q]}" "$__fvs_x" "$__fvs_y"; then
                __fvs_c=$__fvs_q __fvs_v=${__FVS_ID2V[$__fvs_q]}
            fi
        done
        fv.views.makeLocal "$__fvs_v" "$__fvs_x" "$__fvs_y"
        __fvs_x=$FV_POINT_X __fvs_y=$FV_POINT_Y
    else
        __fvs_w=''
    fi
    fv.serve._out click "$__fvs_w" "$__fvs_c" "$__fvs_x" "$__fvs_y" "$FV_EV_MOUSE_BUTTONS" "$FV_EV_MOUSE_DOUBLE"
}

# ---- the loop (§4) ---------------------------------------------------------------
# fv.serve._now — REPLY = the clock in µs (__FVS_NOW, else EPOCHREALTIME).
fv.serve._now() { REPLY=${__FVS_NOW:-$EPOCHREALTIME}; REPLY=$(( 10#${REPLY//[!0123456789]/} )); }

# fv.serve._inject KEY [CHAR] — one key event queued for the event source
# (press / type; a click's two: "evMouseDown X Y BUTTONS [1]", "evMouseUp X
# Y 0"); it is read before the terminal's next key.
fv.serve._inject() { __FVS_INJ[__FVS_IT]="$1|${2-}" __FVS_IT=$(( __FVS_IT + 1 )); }

# fv.serve._poll [BLOCK] — the lines waiting on stdin into the queue (§4.2;
# fv.dlg's _gPoll made general): `read -t 0` (nothing waits: done), then
# fv.serve._take with 0.01 s per line; a read that times out keeps its part
# (PART) and sets MORE; every 16 lines the time budget (spent: MORE — a flood
# is read in slices, the keys keep their turn). A read that times out while
# `read -t 0` still sees data is taken again (D45: under load the 0.01 s
# runs out on a line already in the pipe, and a key would go first) — while
# the poll's retries are at most its lines taken + 1, or within the budget.
# Not the budget alone: under load a reader with every line there takes
# them slower than the budget (5 lines in 57 ms at 24 busy loops, 16 cores:
# 004's key-first race barely moved, 16 of 40 rounds, 0 of 42 so). A
# writer that trickles a line still costs at most the budget and one take
# (0.01 s) more; each whole line buys one retry, and the slice's 16 lines
# bound those. A part with nothing behind it (no LF yet) is not retried
# (the timed-out read took what was there, PART keeps it). BLOCK 1: the
# first read waits (no key input: the wait is on stdin). Nothing is read
# after stdin's end or the session's end. Lines read: LAST.
fv.serve._poll() {
    local __fvs_b=${1-0} __fvs_n=0 __fvs_t0 __fvs_rc __fvs_r=0
    __FVS_MORE=0
    fv.serve._now
    __fvs_t0=$REPLY
    while (( ! __FVS_EOF )) && [[ -z $__FVS_QUIT ]]; do
        __fvs_rc=0
        if (( __fvs_b )); then
            __fvs_b=0
            fv.serve._take "$__FVS_IFD" || __fvs_rc=$?
        else
            # (a line may wait in BUF with nothing in the pipe)
            [[ -n $__FVS_BUF ]] || read -r -t 0 -u "$__FVS_IFD" || break
            fv.serve._take "$__FVS_IFD" 0.01 || __fvs_rc=$?
        fi
        if (( __fvs_rc == 2 )); then
            # (D45: data still waiting — the take ran out on a line already
            # there: again, while the retries are at most the lines taken +
            # 1, or within the budget)
            fv.serve._now
            if (( __fvs_r++ <= __fvs_n || REPLY - __fvs_t0 < __FVS_BUDGET )) && read -r -t 0 -u "$__FVS_IFD"; then continue; fi
            __FVS_MORE=1
            break
        fi
        if (( __fvs_rc )); then break; fi
        __FVS_Q[__FVS_QT]=$REPLY __FVS_QT=$(( __FVS_QT + 1 )) __fvs_n=$(( __fvs_n + 1 ))
        if (( __fvs_n % 16 == 0 )); then
            fv.serve._now
            if (( REPLY - __fvs_t0 >= __FVS_BUDGET )); then __FVS_MORE=1; break; fi
        fi
    done
    if (( __fvs_n )); then fv.serve._now; __FVS_LAST=$REPLY; fi
    return 0
}

# fv.serve._drain OWN KIND — run the queue's head while the session goes on
# and the UI is quiescent (P5-5: no injected key queued, no FV event
# pending), so that all a command causes comes before the next one's
# replies. In a foreign loop (OWN 0, P5-15) only the verbs of FOK (and
# blank, comment and over-long lines) run: the first other line waits —
# `blocked SEQ VERB KIND` once per line — and a `quit` line behind it ends
# the session at once (each line scanned once: QS). HB = 1 when it stopped
# at a blocked head. Before each line: fv.serve._settle; after a line that
# ended the top modal (`close`: CLX) it stops. Re-entrant: a command may
# run a loop whose hook drains on (`exec`).
fv.serve._drain() {
    local __fvs_l __fvs_s __fvs_v __fvs_i __fvs_hb=0
    # (the terminal update held over the batch as over one event: an
    # EH-kind hold, so that fv.views._showNow still sends a frame for `sync`
    # and for a loop a command runs; the hook shows the batch once after)
    __FV_VW_LSU=$(( __FV_VW_LSU + 1 )) __FV_VW_EH=$(( __FV_VW_EH + 1 ))
    while (( __FVS_QH < __FVS_QT && __FVS_IH >= __FVS_IT && ! ${#__FV_DR_PEND[@]} )) && [[ -z $__FVS_QUIT ]]; do
        __fvs_l=${__FVS_Q[__FVS_QH]}
        __fvs_s=${__fvs_l%$'\r'}
        __fvs_v=${__fvs_s%%$'\t'*}
        if (( ! $1 )) && [[ -n $__fvs_s && $__fvs_s != '#'* && $__fvs_l != $'\n' && -z ${__FVS_FOK[x$__fvs_v]-} ]]; then
            __fvs_hb=1
            for (( __fvs_i = __FVS_QS > __FVS_QH ? __FVS_QS : __FVS_QH + 1; __fvs_i < __FVS_QT; __fvs_i++ )); do
                if [ "${__FVS_Q[__fvs_i]%$'\r'}" = quit ]; then __FVS_QUIT=quit __FVS_RC=0; break 2; fi
            done
            __FVS_QS=$__FVS_QT
            if (( __FVS_BLK != __FVS_SEQ + 1 )); then
                __FVS_BLK=$(( __FVS_SEQ + 1 ))
                fv.serve._out blocked "$__FVS_BLK" "${__fvs_v:0:64}" "$2"
            fi
            break
        fi
        unset -v '__FVS_Q[__FVS_QH]'
        __FVS_QH=$(( __FVS_QH + 1 ))
        fv.serve._settle
        fv.serve._line "$__fvs_l"
        # (a `close` ended the top modal: the queue stops until its loop
        # has ended, so its `result` / `closed` come first, §5.3 rule 5)
        if [[ -n $__FVS_CLX ]]; then break; fi
    done
    __FV_VW_LSU=$(( __FV_VW_LSU - 1 )) __FV_VW_EH=$(( __FV_VW_EH - 1 ))
    __FVS_HB=$__fvs_hb
    return 0
}

# fv.serve._settle — the part of Idle a command must not miss (P5-5): a
# changed command set broadcast (cmCommandSetChanged to the application,
# TProgram.Idle's part; the status line's Update is left to Idle), so a
# command sees the views' state after the command before it.
fv.serve._settle() {
    if (( FV_COMMANDSETCHANGED )) && [[ -n $__FVS_APP ]]; then
        fv.views._message "$__FVS_APP" evBroadcast cmCommandSetChanged '' || :
        FV_COMMANDSETCHANGED=0
    fi
    fv.serve._rsz
}

# fv.serve._rsz — a resize (5b-5): a SIGWINCH not yet handled
# (FV_VIDEO_RESIZED) re-lays the application now (fv.app's resize), so a
# command sees the new desktop; a size the client was not told: `resize W H`.
fv.serve._rsz() {
    if (( FV_VIDEO_RESIZED )) && [[ -n $__FVS_APP ]]; then
        fv.video.updateSize
        fv.app._resize "$__FVS_APP" "$FV_SCREEN_W" "$FV_SCREEN_H"
    fi
    if [[ -n $__FVS_APP && "$FV_SCREEN_W $FV_SCREEN_H" != "$__FVS_SZ" ]]; then
        __FVS_SZ="$FV_SCREEN_W $FV_SCREEN_H"
        fv.serve._out resize "$FV_SCREEN_W" "$FV_SCREEN_H"
    fi
    return 0
}

# fv.serve._loop — which loop reads the event (§4.5): the caller's
# __fvs_own (1: the server's own — the application's, or a view its `exec`
# runs) and __fvs_k (server / modal / menu / drag / mouse / other).
# FUNCNAME is walked from the hook's caller up: the event-source chain
# (kk._exec, *.GetEvent, fv.views._virt, fv.app._getEvent) is skipped, the
# first other frame is the loop, and the fv.views._groupExecute frames are
# counted. The loop is the server's when it is one and the count equals the
# exec stack: a modal a handler runs adds a frame the stack lacks. 0 forks.
declare -gA __FVS_LOOPK=([fv.views._groupExecute]=server [fv.menus._mvExecute]=menu [fv.views.dragView]=drag
    [fv.views._dragNext]=drag [fv.views._dragDrain]=drag [fv.views.mouseEvent]=mouse [fv.views._track]=mouse
    [fv.views._trackDrain]=mouse)
fv.serve._loop() {
    local __fvs_f __fvs_l='' __fvs_n=0
    for __fvs_f in "${FUNCNAME[@]:2}"; do
        if [[ -z $__fvs_l ]]; then
            if [[ $__fvs_f == kk._exec || $__fvs_f == fv.views._virt || $__fvs_f == fv.app._getEvent || $__fvs_f == *.GetEvent ]]; then continue; fi
            __fvs_l=$__fvs_f
        fi
        if [ "$__fvs_f" = fv.views._groupExecute ]; then __fvs_n=$(( __fvs_n + 1 )); fi
    done
    __fvs_own=0 __fvs_k=other
    if [[ -n $__fvs_l ]]; then __fvs_k=${__FVS_LOOPK[$__fvs_l]:-other}; fi
    if [ "$__fvs_k" = server ]; then
        if (( __fvs_n == ${#__FVS_STK[@]} )); then __fvs_own=1; else __fvs_k=modal; fi
    fi
}

# fv.serve._end — the session's end for the event source (P5-11): the queues
# dropped, the end of input answered (FV_EV_EOF, the latch __FV_VW_EOF: every
# loop ends, the inner first; the caller returns 1).
fv.serve._end() {
    __FVS_Q=() __FVS_QH=$__FVS_QT __FVS_QS=0 __FVS_INJ=() __FVS_IH=$__FVS_IT
    fv.drivers.clearEvent
    FV_EV_EOF=1 __FV_VW_EOF=1 RESULT=''
}

# TServeApp.GetEvent [TIMEOUT] (func) — the hook (§4.2; registered in
# __FV_VW_IMPL: no dispatch per wake). After the session's end: the end of
# input. Else: which loop reads (fv.serve._loop); the events of the last
# dispatch and the burst's values (fv.serve._evts, 5a-4); stdin polled, the
# queue drained, the frame shown; stdin's end with nothing left that can run (no
# key or FV event pending, the queue empty or its head blocked) ends the
# session (eof). A `close` ended the top modal (CLX): evNothing at once, so
# its loop ends. Then the event: an injected key; else TProgram's GetEvent
# with the caller's TIMEOUT (fv's drains pass 0) or the adaptive one — 0
# while a runnable line is queued or MORE, TA while there was input in the
# last QAFTER µs, else TQ. Once the key input ended (KGONE): evNothing,
# after Idle; when nothing can run, a blocking read of stdin first. KGONE
# is set by fv.keyboard's FV_KEY_EOF only, headless: another failure of the
# event source — a terminal's key EOF too (5b-5) — is a session error
# (`error 0 terminal`, `bye error`, rc 2). After the event read: fv.serve._rsz. An
# event handed out: fv.serve._got (the mark, the touched control); an
# evCommand cmQuit in the server's loop: `command` now, evNothing (5b-3).
fv.serve._getEvent() {
    local -a __fvs_ws
    local __fvs_own __fvs_k __fvs_t __fvs_r=0
    if [[ -n $__FVS_QUIT ]]; then fv.serve._end; return 1; fi
    fv.serve._loop
    fv.serve._evts
    fv.serve._poll
    fv.serve._drain "$__fvs_own" "$__fvs_k"
    fv.views._showNow
    if [[ -z $__FVS_QUIT ]] && (( __FVS_EOF && __FVS_IH >= __FVS_IT && ! ${#__FV_DR_PEND[@]} && (__FVS_QH >= __FVS_QT || __FVS_HB) )); then
        __FVS_QUIT=eof __FVS_RC=0
    fi
    if [[ -n $__FVS_QUIT ]]; then fv.serve._end; return 1; fi
    # (keep `-n $__FVS_CLX &&` first: it short-circuits the indirect read)
    __fvs_t="${__FVS_CLX:-__fvs_0}_data[EndState]"
    if [[ -n $__FVS_CLX && -n ${!__fvs_t-} ]] && (( __fvs_own )); then
        # (the top modal ended by `close`: back to its loop at once, no event)
        fv.drivers.clearEvent
        FV_EV_WHAT=evNothing RESULT=evNothing
        return 0
    fi
    if (( __FVS_IH < __FVS_IT && ! ${#__FV_DR_PEND[@]} )); then
        __fvs_t=${__FVS_INJ[__FVS_IH]}
        unset -v '__FVS_INJ[__FVS_IH]'
        __FVS_IH=$(( __FVS_IH + 1 ))
        fv.drivers.clearEvent
        if [[ $__fvs_t == ev* ]]; then
            # (a click's down or up: fv.serve._inp)
            fv.serve._words "${__fvs_t%|}"
            FV_EV_WHAT=${__fvs_ws[0]} FV_EV_MOUSE_X=${__fvs_ws[1]} FV_EV_MOUSE_Y=${__fvs_ws[2]} FV_EV_MOUSE_BUTTONS=${__fvs_ws[3]} FV_EV_MOUSE_DOUBLE=${__fvs_ws[4]:-0}
        else
            FV_EV_WHAT=evKeyDown FV_EV_KEY="${__fvs_t%%|*}" FV_EV_CHAR="${__fvs_t#*|}"
        fi
        RESULT=$FV_EV_WHAT
        fv.serve._got
        return 0
    fi
    if (( $# > 1 )); then __fvs_t=$2
    elif (( __FVS_MORE || (__FVS_QH < __FVS_QT && ! __FVS_HB) )); then __fvs_t=0
    else
        fv.serve._now
        if (( REPLY - __FVS_LAST < __FVS_QAFTER )); then __fvs_t=$__FVS_TA; else __fvs_t=$__FVS_TQ; fi
    fi
    if (( __FVS_KGONE && ! ${#__FV_DR_PEND[@]} )); then
        if (( $# < 2 && ! __FVS_MORE && (__FVS_QH >= __FVS_QT || __FVS_HB) )); then fv.serve._poll 1; fi
        fv.drivers.clearEvent
        FV_EV_WHAT=evNothing
        fv.views._virt "$1" Idle || :
        fv.views._showNow
        RESULT=evNothing
        return 0
    fi
    FV_KEY_EOF=0
    fv.app._progGetEvent "$1" "$__fvs_t" || __fvs_r=$?
    fv.serve._rsz
    if (( __fvs_r == 1 && FV_KEY_EOF )) && [ "${FV_APP_HEADLESS-}" = 1 ]; then
        # (the key input ended — fv.keyboard's flag —, not the session:
        # TProgram latched it; a terminal's end is a session error, below)
        __FVS_KGONE=1 __FV_VW_EOF=0 __fvs_r=0
        fv.drivers.clearEvent
        FV_EV_WHAT=evNothing RESULT=evNothing
    elif (( __fvs_r )); then
        # (the event source failed, or the end latched by someone else: a
        # session error, §1.5)
        fv.serve._out error 0 terminal "the event source ended (rc $__fvs_r)"
        __FVS_QUIT=error; (( __FVS_GONE )) || __FVS_RC=2
        fv.serve._end
        return 1
    elif (( ! __fvs_r )) && ! [ "${FV_EV_WHAT:-evNothing}" = evNothing ]; then
        fv.serve._now
        __FVS_LAST=$REPLY
        if (( __fvs_own )) && [ "$FV_EV_WHAT" = evCommand ] && [ "$FV_EV_COMMAND" = cmQuit ]; then
            # (cmQuit — a status key, a menu item, a button — ends no
            # session: TProgram would end the application; the client
            # gets `command` and decides, `quit`)
            fv.serve._cmdEv
            fv.drivers.clearEvent
            FV_EV_WHAT=evNothing RESULT=evNothing
            return 0
        fi
        fv.serve._got
    fi
    return "$__fvs_r"
}

# TServeApp : TApplication — the server's application: no status line until
# `status` (5b-3; the body is in __FV_VW_IMPL, so a test may put TProgram's
# there), GetEvent the hook. Both bodies registered in fv.views' elision
# table (fv.dlg's TDlgApp does the same), again by fv.serve.main when the
# entry is missing.
class TServeApp : TApplication
    public
        nofields override proc InitStatusLine
        nofields override func GetEvent
end
TServeApp.InitStatusLine() { fv.serve._noStatus "$this" || return; }
TServeApp.GetEvent() { fv.serve._getEvent "$this" "$@" || return; }
build TServeApp
fv.serve._noStatus() { return 0; }
fv.serve._register() {
    __FV_VW_IMPL[TServeApp.InitStatusLine]=fv.serve._noStatus
    __FV_VW_IMPL[TServeApp.GetEvent]=fv.serve._getEvent
}
fv.serve._register

# fv.serve._say MSG — one `fvserve: MSG` line on stderr.
fv.serve._say() { printf 'fvserve: %s\n' "$1" >&2; }

# fv.serve.main [--fv-headless] [--fv-size WxH] [--fv-out FILE]
#     [--fv-keys FILE|&N] [--fv-idle ACTIVE,QUIET] [--fv-ctrl-c int|key]
#     — one session: the
# application (TServeApp; --fv-headless as fvdlg's: no terminal, the size
# (80x24), the frames to FILE (/dev/null), the keys from FILE or the fd N
# (none: the wait moves to stdin)), the hello line, the loop until `quit`,
# stdin's end or a session error, the application closed, `bye REASON`
# (quit / eof / error; a loop the application ended itself: quit). --fv-idle:
# the read timeouts in seconds (0.05,0.25; each 0.01 or more). --fv-ctrl-c
# (Q5): Ctrl+C an interrupt (int, the default) or a `key` event (key). Not
# headless: the stderr buffer (P4-6). rc 0; 2 a session error; 3 a failed
# event write; 255 bad options or no terminal (one line on stderr). DONE 0
# while it runs (fv.serve._net). The signals: bin/fvserve's traps (_sig).
fv.serve.main() {
    local __fvs_r=0
    __FVS_DONE=0
    # (L-2: the session in a locale every `local LC_ALL` and LC_ALL=C read
    # prefix restores — fv.video._gu; the caller's put back after it)
    fv.video._gu fv.serve._main "$@" || __fvs_r=$?
    __FVS_DONE=1
    return "$__fvs_r"
}

# fv.serve._net — P5-16's net: bin/fvserve's top-level line after
# `fv.serve.main "$@"`. An arithmetic error anywhere in fv drops the rest
# of main's line, so DONE stays 0: the terminal restored (fv.video's exit
# path, as its traps), `error 0 internal` and `bye error` after a hello and
# before any bye (SIGPIPE ignored, a failed write ignored), exit 70. Main
# finished: rc its status.
fv.serve._net() {
    local __fvs_r=$?
    if (( __FVS_DONE )); then return "$__fvs_r"; fi
    fv.video.doneVideo || :
    fv.dlg._bufOff || :
    trap '' PIPE
    if (( __FVS_HELLO && ! __FVS_BYE )); then
        { fv.serve._out error 0 internal 'an arithmetic error in fv' && fv.serve._out bye error; } 2>/dev/null || :
    fi
    exit 70
}

# fv.serve._sig SIG N — bin/fvserve's INT / TERM / HUP handler (P5-11,
# §6.1): the terminal restored (when the UI is up fv.video's handler has
# done it and runs this one as the caller's), the stderr buffer replayed,
# `bye signal` after a hello and before any bye (none when stdout is gone,
# nor when the signal broke into an event write: the client is not
# reading, a bye would block), then the process dies of SIG (status 128 +
# N), as fv.video's handler does.
fv.serve._sig() {
    __FVS_NSIG=$(( __FVS_NSIG + 1 ))
    fv.video.doneVideo || :
    fv.dlg._bufOff || :
    if (( __FVS_HELLO && ! __FVS_BYE && ! __FVS_INW )); then { fv.serve._out bye signal; } 2>/dev/null; fi
    trap - EXIT "$1"
    kill -"$1" "$BASHPID"
    exit "$(( 128 + $2 ))"
}

# fv.serve._ctrlc — the INT trap of --fv-ctrl-c key: kbCtrlC injected (NSIG
# counted: an event write the signal broke into is retried).
fv.serve._ctrlc() { __FVS_NSIG=$(( __FVS_NSIG + 1 )); fv.serve._inject kbCtrlC; }

# fv.serve.traps — the server's signal set-up (P5-11), bin/fvserve's: SIGPIPE
# ignored (a write to a gone client fails: exit 3), INT / TERM / HUP trapped
# with fv.serve._sig, OWNSIG = those three. A bash of your own that runs
# fv.serve.main calls it the same way. A signal the process got ignored at
# its start stays ignored (bash cannot trap it: README). rc 0.
fv.serve.traps() {
    trap '' PIPE
    fv.serve._traps INT TERM HUP
    __FVS_OWNSIG='INT TERM HUP'
}

# fv.serve._traps SIG... — fv.serve._sig's trap for each SIG of INT TERM HUP
# (the one place of their texts: fv.serve.traps, and fv.serve._out after a
# write for DFL's).
fv.serve._traps() {
    local __fvs_s
    for __fvs_s; do
        case $__fvs_s in
            INT) trap 'fv.serve._sig INT 2' INT ;;
            TERM) trap 'fv.serve._sig TERM 15' TERM ;;
            HUP) trap 'fv.serve._sig HUP 1' HUP ;;
        esac
    done
}

# fv.serve._main — fv.serve.main's body.
fv.serve._main() {
    local __fvs_hl=0 __fvs_kfd='' __fvs_ofd='' __fvs_x __fvs_y __fvs_t __fvs_sz __fvs_id __fvs_i __fvs_f
    local -A __fvs_o=([size]=80x24 [out]=/dev/null [keys]=/dev/null [idle]='0.05,0.25' [ctrl-c]=int)
    local FV_APP_HEADLESS=${FV_APP_HEADLESS-} FV_SCREEN_W=$FV_SCREEN_W FV_SCREEN_H=$FV_SCREEN_H
    local FV_VIDEO_OUT_FD=${FV_VIDEO_OUT_FD-} FV_KEY_FD=${FV_KEY_FD-}
    local -a __FVS_DFL=()
    while (( $# )); do
        if [ "$1" = --fv-headless ]; then __fvs_hl=1; shift; continue; fi
        __fvs_t=${1#--fv-}
        if [[ $1 != --fv-?* || -z ${__fvs_o[$__fvs_t]-} ]]; then fv.serve._say "unknown option '$1'"; return 255; fi
        if (( $# < 2 )); then fv.serve._say "$1 needs a value"; return 255; fi
        __fvs_o[$__fvs_t]=$2
        shift 2
    done
    if [[ -z $__FVS_OFD || $__FVS_OFD == *[!0123456789]* ]]; then fv.serve._say "the event fd '$__FVS_OFD' is not a number"; return 255; fi
    if ! [ "${__fvs_o[ctrl-c]}" = int ] && ! [ "${__fvs_o[ctrl-c]}" = key ]; then fv.serve._say "--fv-ctrl-c must be int or key (got '${__fvs_o[ctrl-c]}')"; return 255; fi
    __fvs_sz=${__fvs_o[size]} __fvs_id=${__fvs_o[idle]}
    __fvs_x=${__fvs_sz%%x*} __fvs_y=${__fvs_sz#*x}
    if [[ $__fvs_sz != *x* ]] || ! fv.serve._num __fvs_x "$__fvs_x" 1 1000 W || ! fv.serve._num __fvs_y "$__fvs_y" 1 1000 H; then
        fv.serve._say "--fv-size must be WxH, 1..1000 each (got '$__fvs_sz')"
        return 255
    fi
    for __fvs_t in "${__fvs_id%%,*}" "${__fvs_id#*,}"; do
        if [[ $__fvs_id != *,* || -z $__fvs_t || $__fvs_t == *[!0123456789.]* || $__fvs_t == .* || $__fvs_t == *. \
            || $__fvs_t == *.*.* || $__fvs_t == *.???????* || ${#__fvs_t} -gt 12 ]]; then
            __fvs_t=-
        else
            # (in µs: below 0.01 the idle loop would spin)
            __fvs_f=${__fvs_t#*.} __fvs_i=${__fvs_t%%.*}
            if [[ $__fvs_t != *.* ]]; then __fvs_f=''; fi
            __fvs_f=${__fvs_f}000000
            if (( 10#$__fvs_i * 1000000 + 10#${__fvs_f:0:6} < 10000 )); then __fvs_t=-; fi
        fi
        if [ "$__fvs_t" = - ]; then
            fv.serve._say "--fv-idle must be ACTIVE,QUIET in seconds, 0.01 or more, at most 6 decimals (got '$__fvs_id')"
            return 255
        fi
    done
    if (( __fvs_hl )); then
        __fvs_t="${__fvs_o[keys]#&}"
        if [ "&$__fvs_t" = "${__fvs_o[keys]}" ]; then
            # (&N: a dup of the inherited fd N; a pipe's /dev/fd/N cannot be
            # opened again on the Windows runtimes)
            if [[ -z $__fvs_t || $__fvs_t == *[!0123456789]* ]] || ! { exec {__fvs_kfd}<&$__fvs_t; } 2>/dev/null; then
                fv.serve._say "cannot read the key fd '${__fvs_o[keys]}'"
                return 255
            fi
        elif ! { exec {__fvs_kfd}<"${__fvs_o[keys]}"; } 2>/dev/null; then fv.serve._say "cannot read the key file '${__fvs_o[keys]}'"; return 255; fi
        if ! { exec {__fvs_ofd}>"${__fvs_o[out]}"; } 2>/dev/null; then
            exec {__fvs_kfd}<&-
            fv.serve._say "cannot write the frame file '${__fvs_o[out]}'"
            return 255
        fi
        FV_APP_HEADLESS=1 FV_SCREEN_W=$__fvs_x FV_SCREEN_H=$__fvs_y FV_VIDEO_OUT_FD=$__fvs_ofd FV_KEY_FD=$__fvs_kfd
    fi
    # (KEEP, HOLD: a signal during a blocked event write kills by its default
    # action — no UI to restore; with the UI up fv.video's traps chain ours
    # and the signal waits for the client to read or close)
    if (( __FVS_KEEP || __FVS_HOLD )) && [ "$FV_APP_HEADLESS" = 1 ]; then
        for __fvs_t in INT TERM HUP; do
            if [[ " $__FVS_OWNSIG " == *" $__fvs_t "* ]]; then __FVS_DFL+=("$__fvs_t"); fi
        done
    fi
    fv.serve._reset
    __FVS_TA=${__fvs_id%%,*} __FVS_TQ=${__fvs_id#*,}
    fv.serve._now
    __FVS_LAST=$REPLY
    if [[ -z ${__FV_VW_IMPL[TServeApp.GetEvent]-} ]]; then fv.serve._register; fi
    # (printf's own message for a failed event write: fv.serve._out says its own)
    { exec {__FVS_NFD}>/dev/null; } 2>/dev/null || __FVS_NFD=2
    # (P4-6: the server's own stderr, when it is the terminal, held while the
    # UI is up and replayed after the restore — fv.dlg's buffer, its EXIT trap)
    if ! [ "$FV_APP_HEADLESS" = 1 ]; then fv.dlg._bufOn; fi
    if fv.views._newReserved '' fvsapp TServeApp; then
        __FVS_APP=$RESULT __FVS_STK=("$RESULT")
        if [ "${__fvs_o[ctrl-c]}" = key ] && [[ -n ${FV_TTY_FD-} ]]; then
            # (Q5 (c): Ctrl+C a key — the tty's signal keys off until the
            # restore's stty, 0x03 read as kbCtrlC; a SIGINT anyway (bash's
            # `read -n` of the terminal sets ISIG while it waits, shtty.c
            # tt_setonechar, on the Cygwin-family ptys too: the whole foreground
            # group gets it, README) injected as kbCtrlC until doneVideo puts
            # the caller's INT trap back; the kitty report raises none)
            stty -isig >/dev/null 2>&1 <&$FV_TTY_FD || :   # fork: --fv-ctrl-c key, once
            trap fv.serve._ctrlc INT
            __FV_KB_ISIG=0
        fi
        fv.serve._hello
        if [ "$__FVS_TARITH" = 1 ]; then __fvs_t=$(( 1 / 0 )); fi   # (the test hook)
        fv.views._virt "$__FVS_APP" Run || :
        "$__FVS_APP.delete" || :
        fv.serve._dropAll
        if [[ -z $__FVS_QUIT ]]; then __FVS_QUIT=quit; fi
        fv.serve._out bye "$__FVS_QUIT"
    else
        __FVS_QUIT=error __FVS_RC=255
        fv.serve._say "no terminal (${FV_TTY:-/dev/tty})"
    fi
    fv.dlg._bufOff
    if (( __FVS_NFD != 2 )); then exec {__FVS_NFD}>&-; __FVS_NFD=2; fi
    __FVS_APP='' __FVS_STK=()
    if [[ -n $__fvs_kfd ]]; then exec {__fvs_kfd}<&- {__fvs_ofd}>&-; fi
    return "$__FVS_RC"
}
