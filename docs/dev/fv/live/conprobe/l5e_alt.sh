#!/bin/bash
# l5e_alt.sh [reader] [noalt] -- L5-E variant c: fvserve's terminal work without the protocol.
# /dev/tty opened, stty raw as fv.video.initVideo does, the alternate screen; a tick line to stdout
# every 0.2 s (SIGPIPE ignored, as bin/fvserve) and stdin polled; on stdin's end or a failed write
# the restore in fv.video._restore's order (SGR/cursor/alt screen leave/mouse off, then stty),
# exit 3. "reader": also a background process that blocks reading the tty (fv.video's reader on
# the Cygwin-family runtimes), killed before the stty, as fv.video._rstop does. "noalt": the main
# screen only (no ESC [ ? 1049 h / l). Ends after 120 s.
trap '' PIPE
reader=0 alt_on=$'\e[?1049h' alt_off=$'\e[?1049l'
for a; do
    case $a in
        reader) reader=1 ;;
        noalt) alt_on='' alt_off='' ;;
    esac
done
exec {t}<>/dev/tty || exit 255
saved=$(stty -g <&$t) || exit 255
stty -echo -icanon -ixon min 1 time 0 <&$t
rpid=''
if (( reader )); then
    { trap - PIPE; exec cat <&$t >/dev/null; } &
    rpid=$!
fi
printf '%s\e[?25l\e[?7l\e[0m\e[H\e[2J\e[?2004hL5E stand-in: raw tty, alt=[%s]\n' "$alt_on" "${alt_on:+on}" >&$t
why=''
while (( SECONDS < 120 )); do
    if IFS= read -r -t 0.2 line; then :; else
        rc=$?
        if (( rc <= 128 )); then why=eof; break; fi
    fi
    printf 'tick %s\n' "$SECONDS" || { why=write; break; }
done
printf '\e[0m\e[?7h\e[?25h%s\e[?1006l\e[?1003l\e[?1002l\e[?1000l\e[?2004l' "$alt_off" >&$t
if [[ -n $rpid ]]; then kill "$rpid" 2>/dev/null; wait "$rpid" 2>/dev/null; fi
stty "$saved" <&$t
exec {t}>&-
echo "l5e_alt: restored ($why), exit 3" >&2
exit 3
