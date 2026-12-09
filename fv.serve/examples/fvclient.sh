# fvclient.sh -- a bash client's helpers for fvserve (kbool fv.serve; the
# protocol: kcl/fv.serve/README.md). Pure bash 4.4+, no kbool needed: source it.
#
#     source fvclient.sh
#     fv_start || exit                     # fvserve as the coprocess FV, its hello read
#     fv_send dialog login '' '' 40 9 Login
#     fv_send input user login 2 1 30 64
#     fv_send exec login
#     fv_batch || exit                     # R-FLOW: read up to this batch's sync
#     while fv_read; do case ${EV[0]} in result) echo "user=${EV[4]-}"; break ;; esac; done
#     fv_stop                              # quit; FV_RC = the server's status
#
# R-FLOW: a bash client cannot read and write at once. It sends one batch, then
# reads up to that batch's sync before it sends more; fv_send syncs by itself
# when a batch grows past FV_BATCH_MAX bytes (16384).
#
# fv_start [ARG...]  "${FVSERVE:-fvserve}" ARG... (run by $FVSERVE_BASH when set)
#                    as `coproc FV { trap - INT; exec ...; }` (a script's coproc
#                    starts with SIGINT ignored, and the server could not trap
#                    it); FV_HELLO = its hello's fields. rc 1 when it ends first,
#                    FV_RC its status (255: no terminal for the UI, bad options)
# fv_send FIELD...   one command line: TAB, LF, backslash escaped, '' as \-
# fv_batch           ends the batch: `sync fvbN`, the lines before its answer
#                    appended to FV_EVENTS (raw: fv_split one into EV); rc 1 at
#                    the end of the events
# fv_read            EV = the next event's fields, unescaped; rc 1 at the end
# fv_split LINE      EV = the fields of LINE, unescaped
# fv_unesc FIELD     REPLY = the field unescaped; rc 1 = a bad escape
# fv_stop            quit, the rest of the events into FV_EVENTS, FV_RC = status
# One session at a time. A write (but fv_stop's) to a server that is gone
# raises SIGPIPE: `trap '' PIPE` makes it a failed fv_send instead. (The fd
# targets are unquoted on purpose, coproc fds are numbers: bash 5.1's
# declare -f prints >&"$fd" as &> "$fd", a file.) Every helper works in the C
# locale, on bytes: in UTF-8, bash 5.1 / 5.2's read takes the LF after a lone
# lead byte into the character (two events run together), and an invalid
# byte next to a backslash or 0x01 may change.
FV_PEND=0 FV_NB=0
FV_EVENTS=()
fv_start() {
    FV_PEND=0 FV_EVENTS=() FV_HELLO=() FV_RC=''
    coproc FV { trap - INT; exec ${FVSERVE_BASH:+"$FVSERVE_BASH"} "${FVSERVE:-fvserve}" "$@"; }
    FV_SPID=$FV_PID                         # (bash unsets FV and FV_PID when it reaps it)
    if [[ -n ${FV[0]-} ]]; then
        exec {FV_R}<&${FV[0]}               # the events: a copy that outlives the reap
        if fv_read && [[ ${EV[0]} == hello ]]; then FV_HELLO=("${EV[@]}"); return 0; fi
        exec {FV_R}<&-
    fi                                      # (else reaped already: no fd to read)
    unset -v FV_R
    wait "$FV_SPID"
    FV_RC=$?
    return 1
}
fv_send() {
    local f l='' LC_ALL=C
    for f; do
        f=${f//\\/\\\\}; f=${f//$'\t'/\\t}; f=${f//$'\n'/\\n}
        l+=${l:+$'\t'}${f:-'\-'}
    done
    if (( FV_PEND && FV_PEND + ${#l} >= ${FV_BATCH_MAX:-16384} )); then fv_batch || return; fi
    FV_PEND=$(( FV_PEND + ${#l} + 1 ))
    [[ -n ${FV[1]-} ]] && printf '%s\n' "$l" >&${FV[1]}
}
fv_batch() {
    local l t=fvb$(( ++FV_NB )) LC_ALL=C
    FV_PEND=0
    fv_send sync "$t" || return
    FV_PEND=0
    while IFS= read -r -u "${FV_R:-${FV[0]}}" l; do
        [[ $l == sync$'\t'"$t" ]] && return 0
        FV_EVENTS+=("$l")
    done
    return 1
}
fv_unesc() {
    local s=$1 o='' LC_ALL=C
    [[ $s == '\-' ]] && { REPLY=''; return 0; }
    while [[ $s == *\\* ]]; do
        o+=${s%%\\*} s=${s#*\\}
        case ${s:0:1} in t) o+=$'\t' ;; n) o+=$'\n' ;; \\) o+='\' ;; *) return 1 ;; esac
        s=${s:1}
    done
    REPLY=$o$s
}
fv_read() {
    local i LC_ALL=C
    IFS=$'\t' read -r -a EV -u "${FV_R:-${FV[0]}}" || return
    for i in "${!EV[@]}"; do [[ ${EV[i]} == *\\* ]] && fv_unesc "${EV[i]}" && EV[i]=$REPLY; done
    return 0
}
fv_split() {
    local l=$1 i LC_ALL=C
    EV=()
    while [[ $l == *$'\t'* ]]; do EV+=("${l%%$'\t'*}"); l=${l#*$'\t'}; done
    EV+=("$l")
    for i in "${!EV[@]}"; do [[ ${EV[i]} == *\\* ]] && fv_unesc "${EV[i]}" && EV[i]=$REPLY; done
    return 0
}
fv_stop() {
    local l t LC_ALL=C
    t=$(trap -p PIPE)
    trap '' PIPE                            # (the server may be gone already)
    FV_PEND=0
    fv_send quit 2>/dev/null
    eval "${t:-trap - PIPE}"
    while IFS= read -r -u "$FV_R" l; do FV_EVENTS+=("$l"); done
    exec {FV_R}<&-
    unset -v FV_R
    wait "$FV_SPID"
    FV_RC=$?
}
