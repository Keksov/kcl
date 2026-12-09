"""form.py -- a "new user" form over fvserve, in python (kbool fv.serve; the
protocol: kcl/fv.serve/README.md). The same form, output and status as form.sh.

    python3 form.py                  # the form; the answer on stdout
    python3 form.py --fv-headless    # no terminal (tests): see FVFORM_SCRIPT

Prints one line, `user=NAME role=ROLE mail=yes|no password=N chars` (never the
password itself), status 0 on OK; `cancelled`, status 1 on Cancel / Esc; the
server's failure: a line on stderr, status 255 for no terminal, else 2. An
empty name is refused with a message box, then the form comes back. Extra
arguments go to fvserve; FVSERVE / FVSERVE_BASH as fvclient.py says.

Where the form gets a terminal: Linux, macOS, MSYS2's or Cygwin's python3 on
their own terminals. On Windows, native python: in Windows Terminal or conhost,
not under mintty (Git-bash's window) -- use MSYS2's python3 there. Elsewhere
fvserve has no terminal for its UI: FvNoTerminal says so (status 255).
Python 3.8+, the standard library and fvclient.py (next to this file).
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))  # (python -I adds no script dir)
from fvclient import FvClient, FvError, FvNoTerminal, unesc  # noqa: E402

# ---- The test hook (a real form needs none) ---------------------------------
# FVFORM_SCRIPT names a file of command lines (as on the wire: TAB between
# fields), one block per `exec` / `dlg`, blocks split by an empty line; each
# block is sent right after its exec / dlg: the keys a user would type.
SCRIPT = []
if os.environ.get('FVFORM_SCRIPT'):
    with open(os.environ['FVFORM_SCRIPT'], encoding='utf-8') as f:
        SCRIPT = f.read().split('\n')


def script_next(fv):
    while SCRIPT:
        line = SCRIPT.pop(0).rstrip('\r')
        if not line:
            return
        fv.send(*map(unesc, line.split('\t')))
# -----------------------------------------------------------------------------


ROLES = ['user', 'admin', 'guest']
FORM = [
    ('dialog', 'user', '', '', 48, 15, 'New user'),
    ('input', 'name', 'user', 13, 1, 30, 40),
    ('label', 'lname', 'user', 2, 1, 10, '~N~ame', 'name'),
    ('input', 'pass', 'user', 13, 3, 30, 64, '', 'password'),
    ('label', 'lpass', 'user', 2, 3, 10, '~P~assword', 'pass'),
    ('radio', 'role', 'user', 13, 5, 14, 3, 'User', 'Admin', 'Guest'),
    ('label', 'lrole', 'user', 2, 5, 10, '~R~ole', 'role'),
    ('check', 'mail', 'user', 13, 9, 24, 1, 'Send a welcome mail'),
    ('button', 'ok', 'user', 13, 11, 10, 'OK', 'cmOK', 'default'),
    ('button', 'cancel', 'user', 25, 11, 10, 'Cancel', 'cmCancel'),
]


def form(fv):
    """The form until OK with a name, or Cancel: the values, or None."""
    for cmd in FORM:
        fv.send(*cmd)
    fv.send('sync', 'built')
    for ev in fv.wait('sync')[1]:
        if ev[0] == 'error':
            raise FvError('fvserve refused the form: ' + ' '.join(ev))
    while True:
        fv.send('exec', 'user')
        script_next(fv)
        ev = fv.wait('result', timeout=None)[0]
        if ev[2] != 'cmOK':
            return None
        v = dict(zip(ev[3::2], ev[4::2]))
        if v['name'].replace(' ', ''):             # the client's own check
            return v
        fv.send('dlg', 'need', '--title', 'New user', '--msgbox', 'Please enter a name.', 0, 0)
        script_next(fv)
        fv.wait('answer', timeout=None)
        fv.send('focus', 'name')


def main():
    try:
        with FvClient(sys.argv[1:]) as fv:
            v = form(fv)
            fv.send('close', 'user')
    except FvError as e:
        print('form.py: %s' % e, file=sys.stderr)
        return 255 if isinstance(e, FvNoTerminal) else 2
    except KeyboardInterrupt:                      # Ctrl+C: the server restored the terminal
        return 130
    if v is None:
        print('cancelled')
        return 1
    print('user=%s role=%s mail=%s password=%d chars' % (
        v['name'], ROLES[int(v['role'] or 0)], 'yes' if v['mail'] == '1' else 'no', len(v['pass'])))
    return 0


if __name__ == '__main__':
    sys.exit(main())
