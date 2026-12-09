#!/usr/bin/env bash
# 010_Pty.sh - bin/fvserve on a real pty (P5_DESIGN.md P5-11, §6.1, §8 row
# 010; stage 5b-5): util-linux script(1) (MSYS2, Cygwin, Linux; SKIP: ENV
# elsewhere — Git-bash has no script(1), macOS / FreeBSD ship a BSD one:
# fvv_pty's detection). Never this terminal. Inside the pty a bash client
# runs the server as a coprocess (its UI on the pty):
#   * keys typed into the pty, events read: the client builds a login
#     dialog (an input, a default button), reads up to its `sync` (the frame
#     is on the terminal), the feeder types `hi` and Enter, the client reads
#     `changed … hi` and `command … cmOK ok`, sends quit, reads `bye quit`;
#     the server's status 0; `stty -g` the same before and after; one
#     ?1049h and one ?1049l; the restore sequences; the key → event latency
#     logged;
#   * the client SIGKILLed with the UI up: the server sees stdin's end, the
#     terminal is restored and the server gone within FVSV_PTY_GONE s
#     (default 5: generous, the design's figure is 2 s — CI's Windows,
#     macOS and FreeBSD runners are slow; the time logged); `stty -g` equal
#     (taken after the server's end); no process left (the server, its
#     reader and watchdog on the Windows runtimes: the wrapper's process
#     group empty, the server's pid reaped and named if alive);
#   * the same four rows through the python client fvclient.py (stage 5c-2;
#     M4's matrix): the case's child execs a python 3.8+ (fvsv_python) that
#     runs FvClient with the same dialog, keys, quit and SIGKILL. SKIP: ENV
#     without one, and for a native Windows python (os.name nt): it cannot
#     give the server this pty (no controlling terminal across a native
#     process, §3.2) — MSYS2's / Cygwin's own python3 runs it.

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fvserve_testlib.sh"
fvsv_init "$(basename "$0" .sh)" "$@"
TMP=$FVW_TMP
EX="$(cd "$FVSV_TESTS_DIR/../examples" && pwd)"
T=$'\t'
GONE=${FVSV_PTY_GONE:-5}
# lines FILE -> R_OUT: its lines joined by '|' (TAB shown as ⇥)
lines() {
    local l
    R_OUT=''
    while IFS= read -r l; do R_OUT+=${R_OUT:+|}${l//$'\t'/⇥}; done < "$1"
}
# t_type DIR — the time, then `hi` and Enter typed
t_type() { printf '%s' "$EPOCHREALTIME" > "$1/t_type"; printf 'hi\r'; }

TITLES=(
    "keys typed on the pty reach the server, events come back: changed d1 name hi, command d1 cmOK ok, then bye quit; the server's status 0"
    "the session on the pty: stty -g equal, one ?1049h and one ?1049l, the restore sequences, no process left"
    "the client SIGKILLed with the UI up: the server gone within $GONE s, the terminal restored (?1049l, stty -g equal after the server's end)"
    "after the client's SIGKILL: no process left (the server, its reader / watchdog, the wrapper's group empty)"
)

# checks C K P — the four rows over the case C (keys typed) and K (the
# client's SIGKILL), each title prefixed by P
checks() {
    local c=$1 k=$2 p=$3 d src ts x y nh nl a b t post
    LC_ALL=C
    d=$FVP_ROOT/$c
    lines "$d/ev" 2>/dev/null || R_OUT=''
    src=$(cat "$d/src" 2>/dev/null)
    kt_test_start "$p${TITLES[0]}"
    if [[ $src == 0 && $R_OUT == 'hello⇥fvserve⇥1⇥100⇥30|sync⇥s|'*'changed⇥d1⇥name⇥hi|command⇥d1⇥cmOK⇥ok|bye⇥quit' ]]; then kt_test_pass ok
    else kt_test_fail "server $src events [$R_OUT] err [$(cat "$d/child.err" 2>/dev/null | tail -5)]"; fi
    if [[ -s $d/t_ev && -s $d/t_type ]]; then
        a=$(<"$d/t_type") b=$(<"$d/t_ev")
        kt_test_log "# ${p}latency key->changed $(( (10#${b/[.,]/} - 10#${a/[.,]/}) / 1000 )) ms (the poll + the coalescing check)"
    fi
    fvp_ts "$c"; ts=$REPLY
    x=${ts//$'\e[?1049h'/} y=${ts//$'\e[?1049l'/}
    nh=$(( (${#ts} - ${#x}) / 8 )) nl=$(( (${#ts} - ${#y}) / 8 ))
    kt_test_start "$p${TITLES[1]}"
    if (( nh == 1 && nl == 1 )) && fvsv_pty_ok "$c"; then kt_test_pass ok; else kt_test_fail "?1049h x$nh ?1049l x$nl $REPLY"; fi

    d=$FVP_ROOT/$k
    t=''
    if [[ -s $d/t_mark && -s $d/t_gone ]]; then
        a=$(<"$d/t_mark") b=$(<"$d/t_gone")
        t=$(( (10#${b/[.,]/} - 10#${a/[.,]/}) / 1000 ))
        kt_test_log "# ${p}kill->server gone $t ms"
    fi
    fvp_ts "$k"; ts=$REPLY
    post=${ts#*$'\e[?1049h'}
    kt_test_start "$p${TITLES[2]}"
    if [[ -n $t ]] && (( t <= GONE * 1000 )) && [[ $(<"$d/rc") == 137 && $post == *$'\e[?1049l'* ]] && fvsv_pty_ok "$k"; then kt_test_pass "$t ms"
    else kt_test_fail "gone after [${t:-never}] ms rc $(cat "$d/rc" 2>/dev/null) $REPLY"; fi
    unset LC_ALL
    kt_test_start "$p${TITLES[3]}"
    if [[ ! -s $d/surv && ! -e $d/survivors ]]; then kt_test_pass ok
    else kt_test_fail "[$(cat "$d/surv" "$d/survivors" 2>/dev/null)]"; fi
}

PYWHY=''
if ! fvsv_pty_init; then
    for t in "${TITLES[@]}"; do kt_test_start "$t"; kt_test_pass "SKIP: $FVP_WHY"; done
    PYWHY=$FVP_WHY
else
    DLG=("dialog${T}d1${T}10${T}2${T}40${T}10${T}Login" "input${T}name${T}d1${T}2${T}1${T}20${T}30"
        "button${T}ok${T}d1${T}2${T}4${T}10${T}OK${T}${T}default" "show${T}d1" "sync${T}s")
    # the client's start (both cases): the coprocess, its pid to spid,
    # hello and the dialog up to its sync (ev: every line read), then ready
    # (the README's coproc: SIGINT given back, a script's coproc ignores it)
    START="coproc FV { trap - INT; exec \"\$B\" \"\$F\"; }
sp=\$FV_PID
printf '%s' \"\$sp\" > \"\$D/spid\"
exec {SO}<&\"\${FV[0]}\"
printf '%s\n' $(printf "'%s' " "${DLG[@]}") >&\"\${FV[1]}\"
while IFS= read -r -t 30 -u \"\$SO\" l; do printf '%s\n' \"\$l\" >> \"\$D/ev\"; [[ \$l == sync\$'\t's ]] && break; done
: > \"\$D/ready\""
    fvsv_pty_case client "$START
while IFS= read -r -t 30 -u \"\$SO\" l; do
    printf '%s\n' \"\$l\" >> \"\$D/ev\"
    if [[ \$l == changed* ]]; then printf '%s' \"\$EPOCHREALTIME\" > \"\$D/t_ev\"; fi
    [[ \$l == command* ]] && break
done
printf 'quit\n' >&\"\${FV[1]}\"
while IFS= read -r -t 30 -u \"\$SO\" l; do printf '%s\n' \"\$l\" >> \"\$D/ev\"; done
wait \"\$sp\"
printf '%s' \"\$?\" > \"\$D/src\""
    fvsv_pty_run client ready call:t_type
    fvsv_pty_case kill "$START
while :; do IFS= read -r -t 0.5 -u \"\$SO\" l && printf '%s\n' \"\$l\" >> \"\$D/ev\" || (( \$? > 128 )) || break; done"
    fvsv_pty_run kill ready sleep:0.3 sig:KILL
    checks client kill ''
fi

# ---- the same through fvclient.py ----
if [[ -z $PYWHY ]]; then
    if ! fvsv_python; then PYWHY='ENV: no python 3.8+'
    elif [[ -n $FVSV_PYNT ]]; then
        PYWHY="ENV: $FVSV_PY is a native Windows python: it cannot give the server this pty (no controlling terminal across a native process, P5_DESIGN.md §3.2); MSYS2's or Cygwin's own python3 runs these rows"
    fi
fi
if [[ -n $PYWHY ]]; then
    for t in "${TITLES[@]}"; do kt_test_start "python: $t"; kt_test_pass "SKIP: $PYWHY"; done
else
    # the python client (argv: the case folder, fvserve, bash, client|kill,
    # the examples): FvClient, the dialog up to its sync (ev: every event,
    # the hello first), ready; client: the events up to the command (t_ev at
    # changed), quit, up to bye, close()'s status to src; kill: waits to be
    # killed. Nothing on the pty (the UI is there).
    cat > "$TMP/t010.py" <<'EOF'
import os
import sys
import time

D, F, B, MODE, EX = sys.argv[1:6]
sys.path.insert(0, EX)
from fvclient import FvClient  # noqa: E402


def put(name, text, mode='w'):
    with open(os.path.join(D, name), mode) as f:
        f.write(text)


def log(*evs):
    for ev in evs:
        put('ev', '\t'.join(ev) + '\n', 'a')


fv = FvClient([], bash=B, fvserve=F, timeout=30)
put('spid', str(fv.proc.pid))
log(fv.hello)
fv.send('dialog', 'd1', 10, 2, 40, 10, 'Login')
fv.send('input', 'name', 'd1', 2, 1, 20, 30)
fv.send('button', 'ok', 'd1', 2, 4, 10, 'OK', '', 'default')
fv.send('show', 'd1')
fv.send('sync', 's')
ev, before = fv.wait('sync', 30)
log(*before, ev)
put('ready', '')
if MODE == 'kill':
    time.sleep(60)                      # SIGKILLed here
    sys.exit(9)
while True:
    ev = fv.wait(None, 30)[0]
    log(ev)
    if ev[0] == 'changed':
        put('t_ev', '%.6f' % time.time())
    if ev[0] == 'command':
        break
fv.send('quit')
ev, before = fv.wait('bye', 30)
log(*before, ev)
put('src', str(fv.close(10)))
EOF
    PYA=$(type -P "$FVSV_PY")
    for m in client kill; do
        fvsv_pty_case "py$m" "exec '$PYA' -I -B '$TMP/t010.py' \"\$D\" \"\$F\" \"\$B\" $m '$EX'"
    done
    fvsv_pty_run pyclient ready call:t_type
    fvsv_pty_run pykill ready sleep:0.3 sig:KILL
    checks pyclient pykill 'python: '
    kt_test_log "# python: $PYA"
fi

kt_test_log "010_Pty.sh completed"
