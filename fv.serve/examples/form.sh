#!/usr/bin/env bash
# form.sh -- a "new user" form over fvserve, in bash (kbool fv.serve; the
# protocol: kcl/fv.serve/README.md). The same form, output and status as
# form.py. Run it in a terminal:
#
#     bash form.sh                  # the form; the answer on stdout
#     bash form.sh --fv-headless    # no terminal (tests): see FVFORM_SCRIPT
#
# Prints one line, `user=NAME role=ROLE mail=yes|no password=N chars` (never
# the password itself), status 0 on OK; `cancelled`, status 1 on Cancel / Esc;
# the server's failure: a line on stderr, its status (2 when it had none).
# An empty name is refused with a message box, then the form comes back.
# Extra arguments go to fvserve. FVSERVE names the server (default kbool's
# bin/fvserve next to this file, else fvserve on PATH); FVSERVE_BASH the bash
# that runs it.
here=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
source "$here/fvclient.sh"
[[ -z ${FVSERVE-} && -f $here/../../../bin/fvserve ]] && FVSERVE=$here/../../../bin/fvserve

# ---- The test hook (a real form needs none) -------------------------------
# FVFORM_SCRIPT names a file of command lines (as on the wire: TAB between
# fields), one block per `exec` / `dlg`, blocks split by an empty line; each
# block is sent right after its exec / dlg: the keys a user would type.
SCRIPT=() SI=0
if [[ -n ${FVFORM_SCRIPT-} ]]; then mapfile -t SCRIPT < "$FVFORM_SCRIPT" || exit 2; fi
script_next() {
    local l
    while (( SI < ${#SCRIPT[@]} )); do
        l=${SCRIPT[SI++]%$'\r'}
        [[ -z $l ]] && return 0
        fv_split "$l" && fv_send "${EV[@]}"
    done
}
# ---------------------------------------------------------------------------

# gone WHAT -- the server failed: a line on stderr, its status
gone() {
    fv_stop 2>/dev/null
    printf 'form.sh: %s (fvserve status %s)\n' "$1" "${FV_RC:-?}" >&2
    exit $(( ${FV_RC:-2} > 1 ? FV_RC : 2 ))
}
if ! fv_start "$@"; then
    printf 'form.sh: fvserve did not start (status %s)\n' "$FV_RC" >&2
    exit $(( FV_RC > 1 ? FV_RC : 2 ))
fi
trap '' PIPE                                # a write to a server that is gone fails, no SIGPIPE death

ROLES=(user admin guest)
fv_send dialog user '' '' 48 15 'New user'
fv_send input name user 13 1 30 40
fv_send label lname user 2 1 10 '~N~ame' name
fv_send input pass user 13 3 30 64 '' password
fv_send label lpass user 2 3 10 '~P~assword' pass
fv_send radio role user 13 5 14 3 User Admin Guest
fv_send label lrole user 2 5 10 '~R~ole' role
fv_send check mail user 13 9 24 1 'Send a welcome mail'
fv_send button ok user 13 11 10 OK cmOK default
fv_send button cancel user 25 11 10 Cancel cmCancel
fv_batch || gone 'ended while the form was built'
for l in "${FV_EVENTS[@]}"; do [[ $l == error* ]] && gone "refused the form: ${l//$'\t'/ }"; done

declare -A V
while :; do
    fv_send exec user
    fv_batch || gone 'ended'                # the form is up (the batch resets fv_send's count)
    script_next
    while fv_read; do [[ ${EV[0]} == result ]] && break; done
    [[ ${EV[0]} == result ]] || gone 'ended before the form did'
    [[ ${EV[2]} == cmOK ]] || break
    V=()
    for (( i = 3; i + 1 < ${#EV[@]}; i += 2 )); do V[${EV[i]}]=${EV[i+1]}; done
    [[ -n ${V[name]// /} ]] && break        # the client's own check
    fv_send dlg need --title 'New user' --msgbox 'Please enter a name.' 0 0
    script_next
    while fv_read; do [[ ${EV[0]} == answer ]] && break; done
    [[ ${EV[0]} == answer ]] || gone 'ended in the message box'
    fv_send focus name
done
ok=${EV[2]}
fv_send close user
fv_stop
if [[ $ok != cmOK ]]; then echo cancelled; exit 1; fi
mail=no
[[ ${V[mail]} == 1 ]] && mail=yes
printf 'user=%s role=%s mail=%s password=%d chars\n' "${V[name]}" "${ROLES[${V[role]:-0}]}" "$mail" "${#V[pass]}"
