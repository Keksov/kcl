#!/usr/bin/env bash
# l5_client.sh -- the 5-L live check client (P5_DESIGN.md §10.3, LIVE_CHECKS.md Part 3): what the
# examples do not show -- a menu bar, a status line, a modeless blue dialog to drag by its title. On
# examples/fvclient.sh; bin/fvserve does the UI on the terminal.
#
#     bash l5_client.sh [FVSERVE ARG...]       # e.g. --fv-headless --fv-size 100x30 --fv-keys F
#
# The screen it builds (a bar on row 0, the status line on the last row):
#
#     File  Help                              File: New, Open (F3), a line, Quit (Alt-X)
#     ...                                     Help: About
#        +-[x]------ Drag me ------+          dialog w1, blue (dpBlueDialog: labels and inputs get the
#        |  First   [in1         ] |          dialog colours, not a TWindow's) at desktop 6 3 (screen
#        |                         |          6 4), 40x9; labels at x 2, inputs in1 (10,1) and in2
#        |                         |          (10,4), 26 wide; Esc posts `command ... cmCancel`
#        |  Second  [in2         ] |
#        +-------------------------+
#     F2 Save  F5 Mark  F10 Menu  Alt-X Quit
#
# Every line the server writes goes to the log (L5_LOG, default l5_events.log next to this file),
# never to the terminal. After each event but `row` / `dump` it asks for a `dump`, so the rows of
# the screen after that event follow it in the log (a drag itself writes no event: the next one
# shows where the window went). `command ... cmQuit` (Alt+X, File > Quit) ends it: `quit`, the
# rest of the events logged, status 0 and `l5_client: fvserve exit N` on stdout. The server's
# failure: a line on stderr, its status (2 when it had none).
here=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
source "$here/../../../../fv.serve/examples/fvclient.sh"
[[ -z ${FVSERVE-} ]] && FVSERVE=$here/../../../../../bin/fvserve
LOG=${L5_LOG:-$here/l5_events.log}
: > "$LOG" || exit 2

logl() { printf '%s\n' "$1" >> "$LOG"; }

if ! fv_start "$@"; then
    printf 'l5_client: fvserve did not start (status %s)\n' "$FV_RC" >&2
    exit $(( FV_RC > 1 ? FV_RC : 2 ))
fi
trap '' PIPE
logl "$(IFS=$'\t'; printf '%s' "${FV_HELLO[*]}")"

fv_send menubar sub '~F~ile' item '~N~ew' '' '' cmNew 0 item '~O~pen' F3 kbF3 cmOpen 0 line \
    item '~Q~uit' Alt-X '' cmQuit 0 end sub '~H~elp' item '~A~bout' '' '' cmAbout 0 end
fv_send status '~F2~ Save' kbF2 cmSave '~F5~ Mark' kbF5 cmMark '~F10~ Menu' kbF10 cmMenu '~Alt-X~ Quit' kbAltX cmQuit
fv_send dialog w1 6 3 40 9 'Drag me' blue
fv_send input in1 w1 10 1 26 40
fv_send label l1 w1 2 1 7 First in1
fv_send input in2 w1 10 4 26 40
fv_send label l2 w1 2 4 7 Second in2
fv_send show w1
fv_send dump
if ! fv_batch; then
    for l in "${FV_EVENTS[@]}"; do logl "$l"; done
    fv_stop
    printf 'l5_client: fvserve ended while the screen was built (status %s)\n' "$FV_RC" >&2
    exit $(( FV_RC > 1 ? FV_RC : 2 ))
fi
for l in "${FV_EVENTS[@]}"; do logl "$l"; done
FV_EVENTS=()

while IFS= read -r -u "$FV_R" line; do
    line=${line%$'\r'}
    logl "$line"
    case $line in
        row$'\t'* | dump$'\t'* | sync$'\t'*) continue ;;
        command$'\t'*$'\t'cmQuit$'\t'*) break ;;
        bye$'\t'*) break ;;
    esac
    FV_PEND=0
    fv_send dump                                # the screen after this event (a drag shows here)
done
fv_stop
for l in "${FV_EVENTS[@]}"; do logl "$l"; done
echo "l5_client: fvserve exit $FV_RC"
exit $(( FV_RC == 0 ? 0 : FV_RC > 1 ? FV_RC : 2 ))
