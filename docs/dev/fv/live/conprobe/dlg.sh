#!/bin/bash
# dlg.sh LOG N TRACE — N msgbox calls; 's I TIME' before and 'e I RC TIME' after each; TRACE=1
# runs each call under bash -x with timestamps into LOG.trace.I; ends after N calls or 200 s
log=$1 n=${2:-10} trace=${3:-0}
[[ -n ${4-} ]] && export FV_ESC_TIMEOUT=$4
cd /c/projects/kkbot/kbool || exit 1
echo "TERM=[${TERM-unset}] NO_COLOR=[${NO_COLOR-unset}] FV_ESC_TIMEOUT=[${FV_ESC_TIMEOUT-unset}]" > "$log.env"
for (( i = 1; i <= n && SECONDS < 200; i++ )); do
    echo "s $i $EPOCHREALTIME" >> "$log"
    if (( trace )); then
        PS4='+ $EPOCHREALTIME ${BASH_SOURCE[0]##*/}:$LINENO ${FUNCNAME[0]:-} ' BASH_XTRACEFD=7 bash -x bin/fvdlg --msgbox "Call $i" 8 30 2>> "$log.err" 7> "$log.trace.$i"
    else
        bin/fvdlg --msgbox "Call $i" 8 30 2>> "$log.err"
    fi
    echo "e $i $? $EPOCHREALTIME" >> "$log"
done
echo done >> "$log"
