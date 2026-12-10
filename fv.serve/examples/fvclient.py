"""fvclient.py -- a python client for fvserve (kbool fv.serve; the protocol:
kcl/fv.serve/README.md). Python 3.8+, the standard library only.

    from fvclient import FvClient
    with FvClient() as fv:                    # fvserve started, its hello read
        fv.send('dialog', 'login', '', '', 40, 9, 'Login')
        fv.send('input', 'user', 'login', 2, 1, 30, 64)
        fv.send('exec', 'login')
        ev, before = fv.wait('result', timeout=None)
        print('user =', ev[4])

Events are read on a thread from the start (rule R-FLOW: a client that writes
a long burst before it reads blocks for ever once the server blocks on its own
write; native Windows python's pipes hold 4 KiB). Fields are str; bytes that
are not UTF-8 arrive as surrogate escapes and are sent back unchanged.

Where the UI gets a terminal: Linux, macOS, MSYS2's or Cygwin's python3 on
their own terminals; native Windows python in Windows Terminal or conhost, not
under mintty (Git-bash's window): use MSYS2's python3 there. Native Windows
python gives the server pipes for stdin and stdout, so its stderr is the one
console handle left: keep stderr on the console (no `2> file`). Elsewhere
fvserve exits 255 before its hello: FvNoTerminal. Tests, CI: args=['--fv-headless'].
A server killed by SIGINT (Ctrl+C in the terminal) ends wait() with
KeyboardInterrupt, not FvError.
The server: FVSERVE (default kbool's bin/fvserve next to this file, else
fvserve on PATH), run by FVSERVE_BASH (default bash; native Windows python:
Git's usr/bin/bash.exe) -- the environment or the parameters fvserve=, bash=.
"""
import os
import queue
import shutil
import signal
import subprocess
import threading
import time

_UN = {'t': '\t', 'n': '\n', '\\': '\\'}
NO_TERMINAL = ('fvserve exited 255 before its hello: no terminal for its UI, or a bad option '
               '(its own line is on stderr). On Windows native python gets the terminal in '
               'Windows Terminal or conhost (its stderr must stay on the console, no '
               '`2> file`), not under mintty (Git-bash\'s window): use '
               'MSYS2\'s python3 there. Tests and CI: --fv-headless.')


def _sigint(rc):
    """True when the server's status says it was killed by SIGINT: -SIGINT (python's report on
    POSIX), 512 = 2 << 8 on Windows (the Cygwin-family runtime's report to a native parent)."""
    return rc == -signal.SIGINT or (os.name == 'nt' and rc == 512)


class FvError(Exception):
    """The session cannot go on: no hello, the server gone."""


class FvNoTerminal(FvError):
    """fvserve exited 255 before its hello (NO_TERMINAL says the ways out)."""


def esc(f):
    """One field for the wire: TAB, LF, backslash escaped; '' is \\-."""
    f = str(f)
    return '\\-' if f == '' else f.replace('\\', '\\\\').replace('\t', '\\t').replace('\n', '\\n')


def unesc(f):
    """One field from the wire; ValueError on a bad escape (a lone trailing backslash too)."""
    if f == '\\-':
        return ''
    out, i = [], 0
    while i < len(f):
        if f[i] != '\\':
            out.append(f[i])
            i += 1
            continue
        if i + 1 >= len(f) or f[i + 1] not in _UN:
            raise ValueError('bad escape in %r' % f)
        out.append(_UN[f[i + 1]])
        i += 2
    return ''.join(out)


def _bash():
    b = os.environ.get('FVSERVE_BASH')
    if b or os.name != 'nt':
        return b or 'bash'
    roots = [os.path.join(os.environ.get('ProgramFiles', r'C:\Program Files'), 'Git')]
    d = shutil.which('git')                   # Git\cmd\git.exe, Git\mingw64\bin\git.exe ...
    for _ in range(3 if d else 0):
        d = os.path.dirname(d)
        roots.insert(0, d)
    for r in roots:                           # the real bash, not Git\bin's launcher
        if os.path.isfile(os.path.join(r, 'usr', 'bin', 'bash.exe')):
            return os.path.join(r, 'usr', 'bin', 'bash.exe')
    raise FvError('no bash for fvserve: set FVSERVE_BASH or pass bash=')


def _fvserve():
    p = os.environ.get('FVSERVE') or os.path.normpath(os.path.join(
        os.path.dirname(os.path.abspath(__file__)), '..', '..', '..', 'bin', 'fvserve'))
    return p if os.path.isfile(p) else (shutil.which('fvserve') or p)


class FvClient:
    """fvserve with its pipes: send(), wait(), close(); hello, size (W, H)."""

    def __init__(self, args=(), bash=None, fvserve=None, env=None, timeout=60.0):
        bash, srv = bash or _bash(), fvserve or _fvserve()
        env = dict(os.environ if env is None else env)
        if not env.get('TERM'):               # unset or empty (a Windows console sets none)
            env['TERM'] = 'xterm-256color'
        if os.name == 'nt':                   # bash takes C:/... paths; its own tools first
            srv = srv.replace('\\', '/')
            if os.path.isabs(bash):
                env['PATH'] = os.path.dirname(bash) + os.pathsep + env.get('PATH', '')
        self.proc = subprocess.Popen([bash, srv] + [str(a) for a in args], env=env,
                                     stdin=subprocess.PIPE, stdout=subprocess.PIPE)
        self.events, self._back = queue.Queue(), []
        self._t = threading.Thread(target=self._reader, daemon=True)
        self._t.start()
        try:
            ev = self.events.get(timeout=timeout)
        except queue.Empty:
            ev = 'no hello in %s s' % timeout
        if isinstance(ev, list) and ev[0] == 'hello':
            self.hello, self.size = ev, (int(ev[3]), int(ev[4]))
            return
        rc = self.close(5)
        if ev is None and rc == 255:
            raise FvNoTerminal(NO_TERMINAL)
        if ev is None and _sigint(rc):        # Ctrl+C while the server starts: as in wait()
            raise KeyboardInterrupt
        why = ev if isinstance(ev, str) else 'no hello: %r' % (ev,) if ev else 'ended before its hello'
        raise FvError('fvserve %s (exit %s)' % (why, rc))

    def _reader(self):                        # R-FLOW: read from the first line on
        try:
            for raw in self.proc.stdout:
                line = raw.decode('utf-8', 'surrogateescape').rstrip('\n')
                try:
                    self.events.put([unesc(x) for x in line.split('\t')])
                except ValueError as e:       # raised by wait() in the caller's thread
                    self.events.put(e)
        except (OSError, ValueError):
            pass
        self.events.put(None)                 # the server is gone

    def send(self, *fields):
        """One command line (fields: str, numbers)."""
        self.send_raw(('\t'.join(map(esc, fields)) + '\n').encode('utf-8', 'surrogateescape'))

    def send_raw(self, data):
        """Bytes as they are (whole lines, already escaped)."""
        try:
            self.proc.stdin.write(data)
            self.proc.stdin.flush()
        except (OSError, ValueError) as e:
            raise FvError('fvserve is gone (exit %s)' % self.proc.poll()) from e

    def wait(self, kind=None, timeout=10.0):
        """(the next event named KIND -- a str, a tuple, None: any --, the events before it).
        TimeoutError after TIMEOUT s (None: no limit), FvError when the server ends first
        (KeyboardInterrupt when it was killed by SIGINT), ValueError for a line with a bad
        escape; the events taken are kept for the next wait."""
        kinds = (kind,) if isinstance(kind, str) else kind
        end = None if timeout is None else time.monotonic() + timeout
        before = []
        while True:
            try:
                ev = self._back.pop(0) if self._back else self.events.get(
                    timeout=None if end is None else max(0.0, end - time.monotonic()))
            except queue.Empty:
                self._back[:0] = before
                raise TimeoutError('no %s event in %s s' % (kind or 'other', timeout)) from None
            if ev is None:
                self._back[:0] = before + [None]
                try:
                    rc = self.proc.wait(2)
                except subprocess.TimeoutExpired:
                    rc = 'not yet'
                if _sigint(rc):               # Ctrl+C in conhost: python got no SIGINT itself
                    raise KeyboardInterrupt
                raise FvError('fvserve ended (exit %s)' % rc)
            if isinstance(ev, ValueError):
                self._back[:0] = before
                raise ev
            if kinds is None or ev[0] in kinds:
                return ev, before
            before.append(ev)

    def close(self, timeout=10.0):
        """quit, stdin closed, the server awaited (killed after TIMEOUT s): its exit status."""
        if self.proc.poll() is None:
            try:
                self.send('quit')
            except FvError:
                pass
        try:
            self.proc.stdin.close()
        except OSError:
            pass
        try:
            rc = self.proc.wait(timeout)
        except subprocess.TimeoutExpired:
            self.proc.kill()
            rc = self.proc.wait()
        self._t.join(5)
        self.proc.stdout.close()
        return rc

    def __enter__(self):
        return self

    def __exit__(self, *exc):
        self.close()
