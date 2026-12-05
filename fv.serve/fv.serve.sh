#!/usr/bin/env bash
[[ ${__KK_UNITS[@]@a} == A* ]] || source "${BASH_SOURCE%fv.serve.sh}../../kbool.sh" || return
kk.unit fv.serve || return $__kk_unit_rc

# fv.serve — the fv protocol utility (P5, face B; design
# kcl/docs/dev/fv/P5_DESIGN.md rev 2, owner decisions D42 / D43): a server
# that builds fv views from command lines on stdin and writes event lines on
# stdout, the UI on the terminal. Stages 5a-1 (the wire (§1), the id table,
# the number guard (§6.3), `hello` / `sync` / `quit`) and 5a-2 (the loop,
# §4: TServeApp, the hook, the poll, the queue, the loop rule, the session's
# end, fv.serve.main). The commands that build views are 5a-3 on.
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

# ---- state ----------------------------------------------------------------------
# PROTO      the protocol major (§1.4)
# CAP        the line cap in characters (M1; the tests lower it)
# OFD        the fd the event lines go to (1; --out comes in 5b-4): digits
#            only — fv.serve._out writes `>&$__FVS_OFD` unquoted (bash 5.1),
#            the load sets 1, fv.serve.main refuses anything else (255)
# SEQ        the number of the last line read (comments and blanks too)
# PART       the partial line kept between reads; DISC 1 while an over-long
#            line is discarded up to its LF; EOF 1 after the end of input
# QUIT       '' / quit / eof / error: the session ends (the hook unwinds
#            every loop, fv.serve._end); RC its exit status
# F          the fields of the line being run (unescaped)
# BAD        why fv.serve._num refused a number (the error's DETAIL)
# ID2V[id] = __fvs_N, V2ID[__fvs_N] = id, KIND[id] = the view's kind; NV the
#            last N
# RANGE[kind] = "LO HI": the range of a numeric field (§6.3); LO / HI are
#            arithmetic on server globals only (FV_SCREEN_W / _H)
# The loop (5a-2):
# IFD        the fd the command lines come from (0; --in comes in 5b-4)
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
#            (rc 0: it took the line); '' none
# FOK[xVERB] the verbs that run inside a foreign loop (P5-15)
declare -g __FVS_PROTO=1 __FVS_CAP=65536 __FVS_OFD=1 __FVS_SEQ=0 __FVS_PART='' __FVS_DISC=0 __FVS_EOF=0
declare -g __FVS_QUIT='' __FVS_RC=0 __FVS_BAD='' __FVS_NV=0
declare -g __FVS_IFD=0 __FVS_QH=0 __FVS_QT=0 __FVS_IH=0 __FVS_IT=0 __FVS_APP='' __FVS_MORE=0 __FVS_KGONE=0 __FVS_LAST=0
declare -g __FVS_TA=0.05 __FVS_TQ=0.25 __FVS_QAFTER=2000000 __FVS_BUDGET=20000 __FVS_BLK=0 __FVS_HB=0 __FVS_QS=0
declare -g __FVS_NOW=${__FVS_NOW-} __FVS_XCMD=${__FVS_XCMD-}
declare -ga __FVS_F=() __FVS_Q=() __FVS_INJ=() __FVS_STK=()
declare -gA __FVS_FOK=([xpress]=1 [xtype]=1 [xclick]=1 [xget]=1 [xgetall]=1 [xdump]=1 [xsync]=1 [xhello]=1 [xquit]=1)
declare -gA __FVS_ID2V=() __FVS_V2ID=() __FVS_KIND=()
declare -gA __FVS_RANGE=([win.w]='4 FV_SCREEN_W' [win.h]='3 FV_SCREEN_H' [win.x]='0 FV_SCREEN_W-1'
    [win.y]='0 FV_SCREEN_H-1' [ctl.x]='0 998' [ctl.y]='0 998' [ctl.w]='1 999' [ctl.h]='1 99'
    [maxlen]='1 65535' [flags]='0 15' [index]='0 999999' [click.x]='0 FV_SCREEN_W-1'
    [click.y]='0 FV_SCREEN_H-1' [version]='1 999999')

# fv.serve._reset — a new session: the reader, SEQ, the end flags, the id
# table, the queues and the loop's state emptied (the cap, the fds, the
# timeouts and the test hooks kept).
fv.serve._reset() {
    __FVS_SEQ=0 __FVS_PART='' __FVS_DISC=0 __FVS_EOF=0 __FVS_QUIT='' __FVS_RC=0 __FVS_BAD='' __FVS_NV=0
    __FVS_F=() __FVS_ID2V=() __FVS_V2ID=() __FVS_KIND=()
    __FVS_Q=() __FVS_QH=0 __FVS_QT=0 __FVS_INJ=() __FVS_IH=0 __FVS_IT=0 __FVS_STK=() __FVS_MORE=0 __FVS_KGONE=0
    __FVS_LAST=0 __FVS_BLK=0 __FVS_HB=0 __FVS_QS=0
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
# prints >&"FD" as &> FD); its rc (a failed write: 5b-5's exit 3).
fv.serve._out() {
    local __fvs_l='' __fvs_f
    for __fvs_f; do
        if [[ -z $__fvs_f || $__fvs_f == *[\\$'\t\n']* ]]; then fv.serve._esc "$__fvs_f"; __fvs_f=$REPLY; fi
        __fvs_l+=${__fvs_l:+$'\t'}$__fvs_f
    done
    printf '%s\n' "$__fvs_l" >&$__FVS_OFD
}

# fv.serve._err CODE DETAIL — `error SEQ CODE DETAIL` for the line being run
# (§1.5); the caller cuts an echoed field to 64 characters.
fv.serve._err() { fv.serve._out error "$__FVS_SEQ" "$1" "${2-}"; }

# fv.serve._hello — the server's hello line (§1.4).
fv.serve._hello() { fv.serve._out hello fvserve "$__FVS_PROTO" "$FV_SCREEN_W" "$FV_SCREEN_H"; }

# ---- reading ---------------------------------------------------------------------
# fv.serve._take FD [TIMEOUT] — one line from FD into REPLY (its CR kept;
# "\n" = a line over the cap, discarded). rc 0 a line; 1 the end of input
# (nothing more); 2 TIMEOUT ran out with the line incomplete (kept in PART).
# Every read is `-n CAP + 1 - ${#PART}` characters (M1): a read that fills
# it found no LF within the cap, so the line is discarded up to its LF. A
# last line without LF before the end of input is a line. TIMEOUT 0 (`read
# -t 0` reads nothing): rc 2 at once when nothing waits, else the read waits
# 0.01 s.
fv.serve._take() {
    local __fvs_l __fvs_rc __fvs_n
    local -a __fvs_t=()
    if (( __FVS_EOF )); then return 1; fi
    if [[ -n ${2-} ]]; then
        __fvs_t=(-t "$2")
        if [[ -z ${2//[0.]/} ]]; then
            read -r -t 0 -u "$1" || return 2
            __fvs_t=(-t 0.01)
        fi
    fi
    while :; do
        __fvs_n=$(( __FVS_CAP + 1 - ${#__FVS_PART} )) __fvs_l='' __fvs_rc=0
        IFS= read -r "${__fvs_t[@]}" -n "$__fvs_n" -u "$1" __fvs_l || __fvs_rc=$?
        if (( __fvs_rc > 128 )); then
            if (( ! __FVS_DISC )); then __FVS_PART+=$__fvs_l; fi
            return 2
        fi
        if (( __fvs_rc == 0 && ${#__fvs_l} == __fvs_n )); then __FVS_DISC=1 __FVS_PART=''; continue; fi
        if (( __fvs_rc )); then __FVS_EOF=1; fi
        __fvs_l=$__FVS_PART$__fvs_l __FVS_PART=''
        if (( __FVS_DISC )); then __FVS_DISC=0 REPLY=$'\n'; return 0; fi
        if (( __fvs_rc )) && [[ -z $__fvs_l ]]; then return 1; fi
        REPLY=$__fvs_l
        return 0
    done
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
    local - IFS=$'\t' LC_ALL=C __fvs_s __fvs_i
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
                    __FVS_QUIT=error __FVS_RC=2
                    return 0
                fi
            fi
            fv.serve._hello ;;
        sync)
            # the frame shown first (5a-4: the values flushed too). The
            # token is the reply's last field: one ending in CR would lose it
            # at the client (§1.1), so it is refused
            fv.serve._nf 1 || return 0
            if [[ ${__FVS_F[1]-} == *$'\r' ]]; then fv.serve._err bad-text 'TOKEN ends in CR'; return 0; fi
            fv.serve._settle
            fv.views._showNow
            fv.serve._out sync "${__FVS_F[1]-}" ;;
        quit)
            # (the hook then unwinds every loop: fv.serve._end)
            if fv.serve._nf 0; then __FVS_QUIT=quit __FVS_RC=0; fi ;;
        *)
            if [[ -n $__FVS_XCMD ]] && "$__FVS_XCMD"; then return 0; fi
            fv.serve._err unknown-command "${__FVS_F[0]:0:64}" ;;
    esac
    return 0
}

# ---- the loop (§4) ---------------------------------------------------------------
# fv.serve._now — REPLY = the clock in µs (__FVS_NOW, else EPOCHREALTIME).
fv.serve._now() { REPLY=${__FVS_NOW:-$EPOCHREALTIME}; REPLY=$(( 10#${REPLY/[.,]/} )); }

# fv.serve._inject KEY [CHAR] — one key event queued for the event source
# (press / type: 5a-4); it is read before the terminal's next key.
fv.serve._inject() { __FVS_INJ[__FVS_IT]="$1|${2-}" __FVS_IT=$(( __FVS_IT + 1 )); }

# fv.serve._poll [BLOCK] — the lines waiting on stdin into the queue (§4.2;
# fv.dlg's _gPoll made general): `read -t 0` (nothing waits: done), then
# fv.serve._take with 0.01 s per line; a read that times out keeps its part
# (PART) and sets MORE; every 16 lines the time budget (spent: MORE — a flood
# is read in slices, the keys keep their turn). BLOCK 1: the first read
# waits (no key input: the wait is on stdin). Nothing is read after stdin's
# end or the session's end. Lines read: LAST.
fv.serve._poll() {
    local __fvs_b=${1-0} __fvs_n=0 __fvs_t0 __fvs_rc
    __FVS_MORE=0
    fv.serve._now
    __fvs_t0=$REPLY
    while (( ! __FVS_EOF )) && [[ -z $__FVS_QUIT ]]; do
        __fvs_rc=0
        if (( __fvs_b )); then
            __fvs_b=0
            fv.serve._take "$__FVS_IFD" || __fvs_rc=$?
        else
            read -r -t 0 -u "$__FVS_IFD" || break
            fv.serve._take "$__FVS_IFD" 0.01 || __fvs_rc=$?
        fi
        if (( __fvs_rc == 2 )); then __FVS_MORE=1; break; fi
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
# at a blocked head. Before each line: fv.serve._settle. Re-entrant: a
# command may run a loop whose hook drains on.
fv.serve._drain() {
    local __fvs_l __fvs_s __fvs_v __fvs_i __fvs_hb=0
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
    done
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
# input. Else: which loop reads (fv.serve._loop); stdin polled, the queue
# drained, the frame shown; stdin's end with nothing left that can run (no
# key or FV event pending, the queue empty or its head blocked) ends the
# session (eof). Then the event: an injected key; else TProgram's GetEvent
# with the caller's TIMEOUT (fv's drains pass 0) or the adaptive one — 0
# while a runnable line is queued or MORE, TA while there was input in the
# last QAFTER µs, else TQ. Once the key input ended (KGONE): evNothing,
# after Idle; when nothing can run, a blocking read of stdin first. KGONE
# is set by fv.keyboard's FV_KEY_EOF only: another failure of the event
# source is a session error (`error 0 terminal`, `bye error`, rc 2).
fv.serve._getEvent() {
    local __fvs_own __fvs_k __fvs_t __fvs_r=0
    if [[ -n $__FVS_QUIT ]]; then fv.serve._end; return 1; fi
    fv.serve._loop
    fv.serve._poll
    fv.serve._drain "$__fvs_own" "$__fvs_k"
    fv.views._showNow
    if [[ -z $__FVS_QUIT ]] && (( __FVS_EOF && __FVS_IH >= __FVS_IT && ! ${#__FV_DR_PEND[@]} && (__FVS_QH >= __FVS_QT || __FVS_HB) )); then
        __FVS_QUIT=eof __FVS_RC=0
    fi
    if [[ -n $__FVS_QUIT ]]; then fv.serve._end; return 1; fi
    if (( __FVS_IH < __FVS_IT && ! ${#__FV_DR_PEND[@]} )); then
        __fvs_t=${__FVS_INJ[__FVS_IH]}
        unset -v '__FVS_INJ[__FVS_IH]'
        __FVS_IH=$(( __FVS_IH + 1 ))
        fv.drivers.clearEvent
        FV_EV_WHAT=evKeyDown FV_EV_KEY="${__fvs_t%%|*}" FV_EV_CHAR="${__fvs_t#*|}" RESULT=evKeyDown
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
    if (( __fvs_r == 1 && FV_KEY_EOF )); then
        # (the key input ended — fv.keyboard's flag —, not the session:
        # TProgram latched it)
        __FVS_KGONE=1 __FV_VW_EOF=0 __fvs_r=0
        fv.drivers.clearEvent
        FV_EV_WHAT=evNothing RESULT=evNothing
    elif (( __fvs_r )); then
        # (the event source failed, or the end latched by someone else: a
        # session error, §1.5)
        fv.serve._out error 0 terminal "the event source ended (rc $__fvs_r)"
        __FVS_QUIT=error __FVS_RC=2
        fv.serve._end
        return 1
    elif (( ! __fvs_r )) && ! [ "${FV_EV_WHAT:-evNothing}" = evNothing ]; then
        fv.serve._now
        __FVS_LAST=$REPLY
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
#     [--fv-keys FILE|&N] [--fv-idle ACTIVE,QUIET] — one session: the
# application (TServeApp; --fv-headless as fvdlg's: no terminal, the size
# (80x24), the frames to FILE (/dev/null), the keys from FILE or the fd N
# (none: the wait moves to stdin)), the hello line, the loop until `quit`,
# stdin's end or a session error, the application closed, `bye REASON`
# (quit / eof / error; a loop the application ended itself: quit). --fv-idle:
# the read timeouts in seconds (0.05,0.25; each 0.01 or more). rc 0; 2 a
# session error; 255 bad options or no terminal (one line on stderr).
# bin/fvserve's guards are 5b-4, the terminal paths and signals 5b-5.
fv.serve.main() {
    local __fvs_hl=0 __fvs_kfd='' __fvs_ofd='' __fvs_x __fvs_y __fvs_t __fvs_sz __fvs_id __fvs_i __fvs_f
    local -A __fvs_o=([size]=80x24 [out]=/dev/null [keys]=/dev/null [idle]='0.05,0.25')
    local FV_APP_HEADLESS=${FV_APP_HEADLESS-} FV_SCREEN_W=$FV_SCREEN_W FV_SCREEN_H=$FV_SCREEN_H
    local FV_VIDEO_OUT_FD=${FV_VIDEO_OUT_FD-} FV_KEY_FD=${FV_KEY_FD-}
    while (( $# )); do
        if [ "$1" = --fv-headless ]; then __fvs_hl=1; shift; continue; fi
        __fvs_t=${1#--fv-}
        if [[ $1 != --fv-?* || -z ${__fvs_o[$__fvs_t]-} ]]; then fv.serve._say "unknown option '$1'"; return 255; fi
        if (( $# < 2 )); then fv.serve._say "$1 needs a value"; return 255; fi
        __fvs_o[$__fvs_t]=$2
        shift 2
    done
    if [[ -z $__FVS_OFD || $__FVS_OFD == *[!0123456789]* ]]; then fv.serve._say "the event fd '$__FVS_OFD' is not a number"; return 255; fi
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
    fv.serve._reset
    __FVS_TA=${__fvs_id%%,*} __FVS_TQ=${__fvs_id#*,}
    fv.serve._now
    __FVS_LAST=$REPLY
    if [[ -z ${__FV_VW_IMPL[TServeApp.GetEvent]-} ]]; then fv.serve._register; fi
    if fv.views._newReserved '' fvsapp TServeApp; then
        __FVS_APP=$RESULT __FVS_STK=("$RESULT")
        fv.serve._hello
        fv.views._virt "$__FVS_APP" Run || :
        "$__FVS_APP.delete" || :
        if [[ -z $__FVS_QUIT ]]; then __FVS_QUIT=quit; fi
        fv.serve._out bye "$__FVS_QUIT"
    else
        __FVS_QUIT=error __FVS_RC=255
        fv.serve._say "no terminal (${FV_TTY:-/dev/tty})"
    fi
    __FVS_APP='' __FVS_STK=()
    if [[ -n $__fvs_kfd ]]; then exec {__fvs_kfd}<&- {__fvs_ofd}>&-; fi
    return "$__FVS_RC"
}
