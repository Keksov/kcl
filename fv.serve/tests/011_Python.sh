#!/usr/bin/env bash
# 011_Python.sh - the clients in kcl/fv.serve/examples (P5_DESIGN.md §1.6,
# §1.7, §5.4 R-FLOW, Q8, Q9; §8 row 011; stage 5c-1), headless only:
#   * fvclient.py, where a python 3.8+ runs (python3, else python: a version
#     check written to a file and run as `python -I pycheck.py`, never -c or
#     stdin; none → every python row `SKIP: ENV: no python 3.8+`). Native
#     Windows python gets Windows paths (cygpath -w). One script, a line per
#     row: the hello and the size; round trips of awkward values (sync, get);
#     invalid UTF-8 kept both ways (surrogateescape); ValueError for every bad
#     escape, also from wait() for a line with one (a stand-in server), the
#     events after it kept; TERM defaulted when unset or empty, kept when set;
#     the server's 255 before hello → FvNoTerminal naming the ways out (and
#     its one stderr line is about the tty, not TERM), another early end →
#     FvError (naming also the stderr clause); a stand-in killed by SIGINT, after its
#     hello or before it → KeyboardInterrupt (python's -2, native Windows python's
#     512), one that exits 3 → FvError "exit 3"; wait()'s timeout keeping the events, the end of the server;
#     THE DEADLOCK (H4): a naive client writes the burst (a 1000-character
#     text, 2500 `get` of it) before it reads: no progress for 3 s after 10 s
#     → "deadlock as documented", only its own server killed; the threaded
#     client's same burst passes; close()'s status and `bye quit`;
#   * fvclient.sh (bash, every row): fv_start / fv_batch / fv_split / fv_read /
#     fv_stop round trip (awkward values, an exec and its result, bye last,
#     status 0); the burst through fv_send, which syncs by itself per batch
#     (FV_BATCH_MAX); fv_start when the server ends first (rc 1, FV_RC 255).
# Every server runs under timeout (the python script as a whole, the bash
# client's server through a wrapper); the python script closes every server.

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fvserve_testlib.sh"
fvsv_init "$(basename "$0" .sh)" "$@"
TMP=$FVW_TMP
ROOT="$(cd "$FVSV_TESTS_DIR/../../.." && pwd)"
EX="$(cd "$FVSV_TESTS_DIR/../examples" && pwd)"
CMD=$ROOT/bin/fvserve
NOTTY=$TMP/none/tty
TO=()
if kt_need_timeout; then TO=("$KT_TIMEOUT" -k 5); fi

# ---- the python side ----
# (the finder: fvsv_python, shared with 010 and 013)
fvsv_python || :
PY=$FVSV_PY
path() { fvsv_pypath "$1"; }

cat > "$TMP/fake.sh" <<'EOF'
# a stand-in server: bad (a line with a bad escape between good ones), term
# (the TERM it got), exit2 (exit 2 before any hello), sigint0 (killed by SIGINT before any
# hello), sigint (hello, then killed by SIGINT), exit3 (hello, then exit 3)
[[ $1 == exit2 ]] && exit 2
[[ $1 == sigint0 ]] && { trap - INT; kill -INT $$; sleep 30; exit 9; }
printf 'hello\tfvserve\t1\t80\t24\n'
[[ $1 == sigint ]] && { trap - INT; kill -INT $$; sleep 30; exit 9; }
[[ $1 == exit3 ]] && exit 3
printf 'term\t%s\n' "${TERM:-\\-}"
[[ $1 == bad ]] && printf 'value\tx\tC:\\data\nafter\tok\n'
while IFS= read -r l; do [[ $l == quit ]] && break; done
printf 'bye\tquit\n'
EOF

cat > "$TMP/t011.py" <<'EOF'
import os
import subprocess
import sys
import threading
import time

EX, BASH, SRV, FAKE, NOTTY = sys.argv[1:6]
N = int(sys.argv[6])
sys.path.insert(0, EX)
from fvclient import FvClient, FvError, FvNoTerminal, esc, unesc  # noqa: E402

HL = ['--fv-headless']
res = []


def case(f):
    try:
        ok, why = f()
    except Exception as e:                # a case that raises fails, the next one runs
        ok, why = False, 'raised %s: %s' % (type(e).__name__, e)
    res.append(ok)
    print('R%d %s %s' % (len(res), 'ok' if ok else 'bad', ascii(why)[1:-1][:600]), flush=True)


def client(args=HL, **kw):
    return FvClient(args, bash=BASH, fvserve=kw.pop('fvserve', SRV), **kw)


def raises(f):
    try:
        f()
    except ValueError:
        return True
    return False


VALUES = ['', 'a b', '\t', '\n', '\\', 'C:\\data', '\\-', '&', 'x\\ty', 'a\rb', '%s%n', '\u00e9\u20ac',
          ' lead', 'trail ', '-', '#hash', '\\\\t', '\t\t', '$(touch PWNED)', 'a\tb\nc\\d']
BAD = ('\\q', 'a\\', '\\', 'a\\-', '\\-x', '\\r')


def r_start():
    with client() as c:
        a = (c.hello, c.size)
    with client(HL + ['--fv-size', '100x30']) as c:
        b = c.size
    return a == (['hello', 'fvserve', '1', '80', '24'], (80, 24)) and b == (100, 30), '%r %r' % (a, b)


def r_trips():
    bad = []
    with client() as c:
        for v in VALUES:
            c.send('sync', v)
            ev, before = c.wait('sync')
            if ev != ['sync', v] or before:
                bad.append(repr((v, ev, before)))
        c.send('dialog', 'd', '', '', 50, 10, 'T')
        c.send('input', 'i', 'd', 1, 1, 40, 100, 'C:\\data & \u00e9')
        c.send('get', 'i')
        ev, before = c.wait('value')
        if ev != ['value', 'i', 'C:\\data & \u00e9'] or before:
            bad.append(repr((ev, before)))
        rc = c.close()
    return not bad and rc == 0 and not os.path.exists('PWNED'), '%d values, rc %s %s' % (
        len(VALUES), rc, ' '.join(bad))


def r_bytes():
    # (the last two end in a lead byte right before the LF: bash 5.1 / 5.2's UTF-8 `read -n`
    # took the LF into the character; the server reads bytes there, fv.serve._readb)
    vals = ['\udcff\udcfe', 'a\udc80b', '\udcc3x', '\u00e9\udce9\u20ac', '\udcc3', '\udcf0\udc9f']
    with client() as c:
        got = []
        for v in vals:
            c.send('sync', v)
            got.append(c.wait('sync')[0][1])
    return got == vals, ascii(got)


def r_esc():
    bad = ['accepted ' + repr(b) for b in BAD if not raises(lambda: unesc(b))]
    bad += [repr(v) for v in VALUES if unesc(esc(v)) != v]
    with client(['bad'], fvserve=FAKE) as c:
        c.wait('term')
        bad += [] if raises(c.wait) else ['the line with C:\\data was no ValueError']
        ev = c.wait()[0]
        bad += [] if ev == ['after', 'ok'] else ['after the bad line: %r' % (ev,)]
    return not bad, 'ValueError for %d bad escapes and from wait() %s' % (len(BAD), ' '.join(bad))


def r_term():
    got = []
    for t in (None, '', 'screen'):
        env = dict(os.environ)
        env.pop('TERM', None)
        if t is not None:
            env['TERM'] = t
        with client(['term'], fvserve=FAKE, env=env) as c:
            got.append(c.wait('term')[0][1])
    return got == ['xterm-256color', 'xterm-256color', 'screen'], 'unset, empty, screen -> %r' % got


def r_noterm():
    try:
        client([], env=dict(os.environ, FV_TTY=NOTTY, TERM='')).close()
        return False, 'no FvNoTerminal'
    except FvNoTerminal as e:
        m = str(e)
    try:
        client(['exit2'], fvserve=FAKE).close()
        return False, 'no FvError for exit 2'
    except FvNoTerminal:
        return False, 'FvNoTerminal for exit 2'
    except FvError as e:
        m2 = str(e)
    ok = all(w in m for w in ('255', 'Windows Terminal', 'conhost', 'mintty', 'MSYS2', 'stderr', '2> file')) \
        and 'exit 2' in m2
    return ok, m2 + ' | ' + m


def r_wait():
    bad = []
    c = client()
    c.send('get', 'nope')
    t0 = time.monotonic()
    try:
        c.wait('never', timeout=0.5)
        bad.append('no TimeoutError')
    except TimeoutError:
        pass
    dt = time.monotonic() - t0
    ev, before = c.wait('error')                   # kept for the next wait
    if ev[:3] != ['error', '1', 'unknown-id'] or before:
        bad.append(repr((ev, before)))
    c.send('dialog', 'd', '', '', 40, 8, 'T')
    c.send('exec', 'd')
    c.send('quit')
    ev, before = c.wait(('result', 'closed'))
    if ev[:3] != ['result', 'd', 'cmCancel']:
        bad.append(repr(ev))
    try:
        c.wait('never')
        bad.append('no FvError at the end')
    except FvError:
        ev, _ = c.wait()                           # the events before the end are kept
        if ev != ['bye', 'quit']:
            bad.append('after the end %r' % (ev,))
    rc = c.close()
    return not bad and rc == 0 and 0.4 < dt < 5, 'timeout %.2f s, rc %s %s' % (dt, rc, ' '.join(bad))


def r_sigint():
    bad = []
    c = client(['sigint'], fvserve=FAKE)               # hello, then killed by SIGINT
    for n in ('first', 'second'):                      # the end stays queued for the next wait
        try:
            c.wait('never', timeout=15)
            bad.append('the %s wait() returned' % n)
        except KeyboardInterrupt:
            pass
        except Exception as e:
            bad.append('the %s wait() raised %s: %s' % (n, type(e).__name__, e))
    rc = c.close()
    try:                                               # killed by SIGINT before any hello
        client(['sigint0'], fvserve=FAKE).close()
        bad.append('no exception before the hello')
    except KeyboardInterrupt:
        pass
    except Exception as e:
        bad.append('before the hello: %s: %s' % (type(e).__name__, e))
    return not bad, 'KeyboardInterrupt from wait() (twice) and before the hello; python saw rc %s %s' % (
        rc, ' '.join(bad))


def r_exit3():
    c = client(['exit3'], fvserve=FAKE)
    try:
        c.wait('never', timeout=15)
        return False, 'wait() returned'
    except KeyboardInterrupt:
        return False, 'KeyboardInterrupt for exit 3'
    except FvError as e:
        m = str(e)
    c.close()
    return m == 'fvserve ended (exit 3)', m


# the burst of H4 (P5_DESIGN.md 5.4): a text of 1000 characters with a 64-character id, then N
# `get` of it before anything is read: 69 bytes a line in, ~1 KB out -- the server blocks on its
# write after ~64 lines, and the client's remaining ~170 KB overflow a 4 KiB or a 64 KiB pipe
ID, TEXT = 'w' + 'x' * 63, 'v' * 1000
SETUP = ('dialog\td\t\\-\t\\-\t60\t8\tT\ntext\t%s\td\t1\t1\t50\t1\t%s\n' % (ID, TEXT)).encode()
BURST = ('get\t%s\n' % ID).encode() * N + b'sync\tend\n'
if os.name == 'nt':
    SRV = SRV.replace('\\', '/')                   # (bash takes C:/... paths, as FvClient passes)


def r_naive():
    p = subprocess.Popen([BASH, SRV] + HL, stdin=subprocess.PIPE, stdout=subprocess.PIPE)
    hello = p.stdout.readline()
    if not hello.startswith(b'hello\t'):
        p.kill()
        p.wait()
        p.stdout.close()
        p.stdin.close()
        return False, 'no hello: %r' % hello
    sent, done = [0], threading.Event()

    def writer():
        try:
            p.stdin.write(SETUP)
            for i in range(0, len(BURST), 512):
                p.stdin.write(BURST[i:i + 512])
                p.stdin.flush()
                sent[0] = min(i + 512, len(BURST))
            done.set()
        except (OSError, ValueError):
            pass

    t = threading.Thread(target=writer, daemon=True)
    t.start()
    t0, last, at = time.monotonic(), -1, time.monotonic()
    while not done.wait(0.5):                      # 10 s; longer while the writes still move
        now = time.monotonic()
        if sent[0] != last:
            last, at = sent[0], now
        if (now - t0 >= 10 and now - at >= 3) or now - t0 >= 60:
            break
    if done.is_set():
        p.stdin.close()
        p.stdout.read()
        p.wait()
        p.stdout.close()
        return False, 'no deadlock: %d lines written in %.1f s (pipes bigger than 64 KiB?)' % (
            N, time.monotonic() - t0)
    stalled, alive = time.monotonic() - at, p.poll() is None
    p.kill()                                       # the watchdog: only this server
    rc = p.wait()
    t.join(5)
    p.stdout.close()
    try:
        p.stdin.close()
    except OSError:
        pass
    return stalled >= 3 and alive, 'deadlock as documented: %d of %d bytes written, no progress ' \
        'for %.1f s, the server %s (rc %s)' % (sent[0], len(BURST), stalled,
                                             'killed' if alive else 'had ended', rc)


def r_threaded():
    with client() as c:
        t0 = time.monotonic()
        c.send_raw(SETUP + BURST)
        ev, before = c.wait('sync', timeout=180)
        dt = time.monotonic() - t0
        good = sum(1 for e in before if e == ['value', ID, TEXT])
    return good == N and len(before) == N, '%d of %d values then sync in %.2f s (%.2f ms a get)' % (
        good, N, dt, dt * 1000 / N)


def r_close():
    with client() as c:
        c.send('quit')
        ev, _ = c.wait('bye')
    rc = c.proc.returncode
    return ev == ['bye', 'quit'] and rc == 0, '%r rc %s' % (ev, rc)


for f in (r_start, r_trips, r_bytes, r_esc, r_term, r_noterm, r_wait, r_naive, r_threaded, r_close,
          r_sigint, r_exit3):
    case(f)
print('python %s %s' % (sys.version.split()[0], sys.platform), flush=True)
EOF

TITLES=(
    "fvclient.py: FvClient starts the server, reads its hello: the fields and size (80, 24); --fv-size 100x30 gives (100, 30)"
    "fvclient.py: round trips through the server: 20 awkward values (TAB, LF, backslashes, \\-, '', \$(...), CR inside) by sync, an input's value by get; close() 0"
    "fvclient.py: invalid UTF-8 kept both ways (surrogateescape: lone bytes 0xff 0xfe 0x80 0xc3 0xe9 0xf0 among valid text; a lead byte last in the line)"
    "fvclient.py: unesc raises ValueError for every bad escape (\\q, a lone \\, \\- inside a field, the one of CR); esc/unesc round trip; wait() raises it for a line with one, the next event kept"
    "fvclient.py: TERM xterm-256color when unset or empty (the server's environment), kept when set"
    "fvclient.py: the server's 255 before hello (no terminal) → FvNoTerminal naming Windows Terminal / conhost (stderr on the console, no 2> file) / mintty / MSYS2; exit 2 before hello → FvError; the server's one stderr line names the tty"
    "fvclient.py: wait(): TimeoutError keeps the events taken; a tuple of kinds; the end of the server → FvError, the events before it kept (bye quit)"
    "fvclient.py: THE DEADLOCK (H4, §5.4): a naive client writing the 2500-get burst before reading stalls (10 s watchdog, 3 s without progress) — deadlock as documented, its server killed"
    "fvclient.py: the threaded client's same burst passes: 2500 values then sync (R-FLOW)"
    "fvclient.py: quit → bye quit, the with block's close(): status 0"
    "fvclient.py: a server killed by SIGINT (a stand-in: -2 on POSIX, 512 on native Windows python) → KeyboardInterrupt from wait() (the end stays queued) and from the start before its hello"
    "fvclient.py: a server that exits 3 after its hello → FvError 'fvserve ended (exit 3)', no KeyboardInterrupt"
)
if [[ -z $PY ]]; then
    for t in "${TITLES[@]}"; do kt_test_start "$t"; kt_test_pass "SKIP: ENV: no python 3.8+"; done
else
    A=()
    for f in "$EX" "$BASH" "$CMD" "$TMP/fake.sh" "$NOTTY"; do path "$f"; A+=("$REPLY"); done
    (cd "$TMP" && "${TO[@]}" ${TO:+280} "$PY" -I -B t011.py "${A[@]}" 2500) > "$TMP/py.out" 2> "$TMP/py.err"
    prc=$?
    mapfile -t PO < "$TMP/py.out"
    mapfile -t PE < "$TMP/py.err"
    for i in "${!TITLES[@]}"; do
        kt_test_start "${TITLES[i]}"
        l=''
        for r in "${PO[@]}"; do r=${r%$'\r'}; [[ $r == "R$(( i + 1 )) "* ]] && l=${r#R* }; done
        # (row 6: the script's stderr is the server's refusal, about the tty)
        if (( i == 5 )) && [[ ${#PE[@]} != 1 || ${PE[0]%$'\r'} != 'fvserve: no terminal ('*'tty)' ]]; then
            l="bad stderr [$(printf '%s|' "${PE[@]}")] ${l#* }"
        fi
        if [[ $l == 'ok '* ]]; then kt_test_pass "${l#ok }"
        else kt_test_fail "${l:-no result (rc $prc): [$(printf '%s|' "${PO[@]: -3}" "${PE[@]: -5}")]}"; fi
    done
    kt_test_log "# $PY: ${PO[*]: -1} (rc $prc)"
fi

# ---- the bash side: fvclient.sh ----
source "$EX/fvclient.sh"
# the server through a wrapper: under timeout (120 s), its stderr to sh.err
printf 'exec %s %q %q "$@" 2>> %q\n' "${TO[*]:+${TO[*]} 120}" "$BASH" "$CMD" "$TMP/sh.err" > "$TMP/fvs.sh"
FVSERVE=$TMP/fvs.sh FVSERVE_BASH=$BASH
# (the CR value is built outside the ( ): MSYS / Cygwin bashes drop the CR of a literal
# $'\r' inside a compound assignment, so $'a\rb' there was ab, fv ledger RA-2)
CR=$'\r'
BV=('' 'a b' $'\t' $'\n' '\' 'C:\data' '\-' '&' 'x\ty' "a${CR}b" '%s%n' 'é€' ' lead' 'trail ' '-' '#hash' '\\t' $'\t\t' '$(touch PWNED)')
# invalid UTF-8 (fvclient.sh reads bytes): a lead byte last in the line (bash 5.1 / 5.2's
# UTF-8 read ran two events together), before a backslash, a lone 0xff
BV+=($'\303' $'a\342\202' $'\363\\' $'\377x')
# same A B — A and B are the same bytes (compared in C)
same() { local LC_ALL=C; [[ $1 == "$2" ]]; }
: > "$TMP/sh.err"
bad=''
(( ${#BV[9]} == 3 )) || bad+=" [BV[9] lost its CR: ${#BV[9]} characters]"
if fv_start --fv-headless; then
    [[ ${FV_HELLO[*]} == 'hello fvserve 1 80 24' ]] || bad+=" hello:[${FV_HELLO[*]}]"
    fv_send dialog d '' '' 40 10 Login
    fv_send input name d 2 1 20 30
    fv_send button ok d 2 4 10 OK '' default
    fv_send show d
    for v in "${BV[@]}"; do fv_send sync "$v"; done
    fv_batch || bad+=" batch-rc"
    i=0
    for l in "${FV_EVENTS[@]}"; do
        fv_split "$l"
        same "${EV[1]-}" "${BV[i]-}" && [[ ${#EV[@]} == 2 && ${EV[0]} == sync ]] || { printf -v q '%q' "${BV[i]-}"; bad+=" $q:[${EV[*]}]"; }
        i=$(( i + 1 ))
    done
    (( i == ${#BV[@]} )) || bad+=" events:$i"
    FV_EVENTS=()
    fv_send exec d
    fv_send type 'hi there'
    fv_send press kbEnter
    r=''
    while fv_read; do [[ ${EV[0]} == result ]] && { r="${EV[*]}"; break; }; done
    [[ $r == 'result d cmOK name hi there' ]] || bad+=" result:[$r]"
    fv_stop
    l=${FV_EVENTS[${#FV_EVENTS[@]}-1]-}
    [[ $FV_RC == 0 && $l == bye$'\t'quit ]] || bad+=" stop:$FV_RC:[$l]"
else
    bad+=" start:rc $FV_RC"
fi
kt_test_start "fvclient.sh: fv_start (hello), a batch of ${#BV[@]} awkward sync values (invalid UTF-8 among them) read by fv_batch and split by fv_split exactly, exec → fv_read's result, fv_stop: bye quit last, status 0"
if [[ -z $bad && ! -e PWNED && ! -s $TMP/sh.err ]]; then kt_test_pass ok; else kt_test_fail "${bad:0:500} err [$(<"$TMP/sh.err")]"; fi

# the burst through fv_send: it syncs by itself every FV_BATCH_MAX bytes,
# so the replies never fill the pipe while the client writes (R-FLOW)
bad='' n=1200 id=w$(printf '%063d' 0)
t0=$EPOCHREALTIME
if fv_start --fv-headless; then
    fv_send dialog d '' '' 60 8 T
    fv_send text "$id" d 1 1 50 1 value
    nb=$FV_NB
    for (( i = 0; i < n; i++ )); do fv_send get "$id"; done
    fv_batch || bad+=" batch-rc"
    c=0
    for l in "${FV_EVENTS[@]}"; do [[ $l == value$'\t'"$id"$'\t'value ]] && c=$(( c + 1 )); done
    (( c == n && ${#FV_EVENTS[@]} == n )) || bad+=" values $c of $n (events ${#FV_EVENTS[@]})"
    (( FV_NB - nb > 4 )) || bad+=" batches $(( FV_NB - nb ))"
    fv_stop
    [[ $FV_RC == 0 ]] || bad+=" rc $FV_RC"
else
    bad+=" start:rc $FV_RC"
fi
ms=$(( (10#${EPOCHREALTIME/[.,]/} - 10#${t0/[.,]/}) / 1000 ))
kt_test_start "fvclient.sh: the burst ($n get of a 64-character id) through fv_send passes: it syncs by itself every FV_BATCH_MAX bytes"
if [[ -z $bad && ! -s $TMP/sh.err ]]; then kt_test_pass "$n values, $(( FV_NB - nb )) batches, $ms ms"; else kt_test_fail "${bad:0:500} err [$(<"$TMP/sh.err")]"; fi

kt_test_start "fvclient.sh: fv_start when the server ends before hello (no terminal): rc 1, FV_RC 255, FV_R closed"
r=0
FV_TTY=$NOTTY fv_start || r=$?
if [[ $r == 1 && $FV_RC == 255 && -z ${FV_R+x} && $(<"$TMP/sh.err") == 'fvserve: no terminal ('*'tty)' ]]; then kt_test_pass ok
else kt_test_fail "rc $r FV_RC $FV_RC FV_R ${FV_R-unset} err [$(<"$TMP/sh.err")]"; fi

kt_test_log "011_Python.sh completed"
