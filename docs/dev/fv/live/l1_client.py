"""L1 live check for fvserve (P5_DESIGN.md §3.2, §10.3): a native Windows python
client drives bin/fvserve through two pipes; the UI is on the terminal.

    python l1_client.py [BASH] [--selftest]

BASH: the bash.exe to run fvserve with (default: Git-bash, C:\\bin\\Git\\bin\\bash.exe).
--selftest: no terminal (fvserve --fv-headless); the script types and presses
Enter itself. Events are written to l1_events.log next to this file, never to
the terminal (the UI owns it while it runs).
"""
import os
import subprocess
import sys
import threading

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.normpath(os.path.join(HERE, '..', '..', '..', '..', '..'))   # kcl/docs/dev/fv/live -> kbool
LOG = os.path.join(HERE, 'l1_events.log')
args = [a for a in sys.argv[1:] if a != '--selftest']
selftest = '--selftest' in sys.argv[1:]
bash = args[0] if args else r'C:\bin\Git\bin\bash.exe'

env = dict(os.environ)
env['PATH'] = os.path.dirname(bash) + os.pathsep + env.get('PATH', '')
env.setdefault('TERM', 'xterm-256color')   # a native console sets none
cmd = [bash, ROOT.replace('\\', '/') + '/bin/fvserve']
if selftest:
    cmd.append('--fv-headless')
proc = subprocess.Popen(cmd, stdin=subprocess.PIPE, stdout=subprocess.PIPE, env=env)
done = threading.Event()


def reader():
    # events read on a thread (rule R-FLOW: never let the server block on a full pipe)
    with open(LOG, 'w', encoding='utf-8') as log:
        for raw in proc.stdout:
            line = raw.decode('utf-8', 'replace').rstrip('\r\n')
            log.write(line + '\n')
            log.flush()
            if line.split('\t')[0] in ('command', 'closed', 'bye'):
                done.set()
    done.set()


def send(*fields):
    # an empty field is written as \- on the wire
    try:
        proc.stdin.write(('\t'.join(f if f else '\\-' for f in fields) + '\n').encode('utf-8'))
        proc.stdin.flush()
    except OSError:
        pass   # the server is gone: its exit status says why


threading.Thread(target=reader, daemon=True).start()
send('dialog', 'd', '', '', '46', '10', 'L1 check')
send('label', 'l', 'd', '2', '1', '40', 'Type something, then press OK')
send('input', 'i', 'd', '2', '3', '40', '64')
send('button', 'ok', 'd', '2', '6', '12', '~O~K', 'cmOK', 'default')
send('show', 'd')
if selftest:
    send('type', 'hello')
    send('press', 'kbEnter')
done.wait(300)
send('getall', 'd')
send('sync', 'end')
send('quit')
try:
    rc = proc.wait(15)
except subprocess.TimeoutExpired:
    proc.kill()
    rc = 'killed after 15 s'
print('fvserve exit:', rc, '- events in', LOG)
