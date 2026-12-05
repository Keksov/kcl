#!/usr/bin/env bash
[[ ${__KK_UNITS[@]@a} == A* ]] || source "${BASH_SOURCE%fv.serve.sh}../../kbool.sh" || return
kk.unit fv.serve || return $__kk_unit_rc

# fv.serve — the fv protocol utility (P5, face B; design
# kcl/docs/dev/fv/P5_DESIGN.md rev 2, owner decisions D42 / D43): a server
# that builds fv views from command lines on stdin and writes event lines on
# stdout, the UI on the terminal. Stage 5a-1 (this file so far): the wire
# (§1), the id table, the number guard (§6.3), `hello` / `sync` / `quit`.
# The loop (TServeApp, the poll, the queue) is 5a-2; the commands that build
# views 5a-3 on.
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
# OFD        the fd the event lines go to (1; --out comes in 5b-4)
# SEQ        the number of the last line read (comments and blanks too)
# PART       the partial line kept between reads; DISC 1 while an over-long
#            line is discarded up to its LF; EOF 1 after the end of input
# QUIT       '' / quit / error: the session ends (quit: the flag only in
#            5a-1, the loop's unwinding is 5a-2); RC its exit status
# F          the fields of the line being run (unescaped)
# BAD        why fv.serve._num refused a number (the error's DETAIL)
# ID2V[id] = __fvs_N, V2ID[__fvs_N] = id, KIND[id] = the view's kind; NV the
#            last N
# RANGE[kind] = "LO HI": the range of a numeric field (§6.3); LO / HI are
#            arithmetic on server globals only (FV_SCREEN_W / _H)
declare -g __FVS_PROTO=1 __FVS_CAP=65536 __FVS_OFD=1 __FVS_SEQ=0 __FVS_PART='' __FVS_DISC=0 __FVS_EOF=0
declare -g __FVS_QUIT='' __FVS_RC=0 __FVS_BAD='' __FVS_NV=0
declare -ga __FVS_F=()
declare -gA __FVS_ID2V=() __FVS_V2ID=() __FVS_KIND=()
declare -gA __FVS_RANGE=([win.w]='4 FV_SCREEN_W' [win.h]='3 FV_SCREEN_H' [win.x]='0 FV_SCREEN_W-1'
    [win.y]='0 FV_SCREEN_H-1' [ctl.x]='0 998' [ctl.y]='0 998' [ctl.w]='1 999' [ctl.h]='1 99'
    [maxlen]='1 65535' [flags]='0 15' [index]='0 999999' [click.x]='0 FV_SCREEN_W-1'
    [click.y]='0 FV_SCREEN_H-1' [version]='1 999999')

# fv.serve._reset — a new session: the reader, SEQ, the end flags and the id
# table emptied (the cap and the output fd kept).
fv.serve._reset() {
    __FVS_SEQ=0 __FVS_PART='' __FVS_DISC=0 __FVS_EOF=0 __FVS_QUIT='' __FVS_RC=0 __FVS_BAD='' __FVS_NV=0
    __FVS_F=() __FVS_ID2V=() __FVS_V2ID=() __FVS_KIND=()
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
# to __FVS_OFD; its rc (a failed write: 5b-5's exit 3).
fv.serve._out() {
    local __fvs_l='' __fvs_f
    for __fvs_f; do
        if [[ -z $__fvs_f || $__fvs_f == *[\\$'\t\n']* ]]; then fv.serve._esc "$__fvs_f"; __fvs_f=$REPLY; fi
        __fvs_l+=${__fvs_l:+$'\t'}$__fvs_f
    done
    printf '%s\n' "$__fvs_l" >&"$__FVS_OFD"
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
            # (5a-2 / 5a-4: values flushed and the frame shown first). The
            # token is the reply's last field: one ending in CR would lose it
            # at the client (§1.1), so it is refused
            fv.serve._nf 1 || return 0
            if [[ ${__FVS_F[1]-} == *$'\r' ]]; then fv.serve._err bad-text 'TOKEN ends in CR'; return 0; fi
            fv.serve._out sync "${__FVS_F[1]-}" ;;
        quit)
            if fv.serve._nf 0; then __FVS_QUIT=quit __FVS_RC=0; fi ;;
        *)
            fv.serve._err unknown-command "${__FVS_F[0]:0:64}" ;;
    esac
    return 0
}
