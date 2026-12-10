"""l5e_stand.py [reader] -- L5-E variant c: fvclient.py's process model without the protocol.
Git's usr/bin/bash runs l5e_alt.sh with stdin and stdout on pipes and stderr inherited (the
console), as fvclient.py starts fvserve; this python then reads the pipe until it is killed from
outside. Ends by itself when bash ends (or after 120 s of bash's ticks)."""
import os
import subprocess
import sys

here = os.path.dirname(os.path.abspath(__file__))
bash = r'C:\bin\Git\usr\bin\bash.exe'
env = dict(os.environ)
env['PATH'] = os.path.dirname(bash) + os.pathsep + env.get('PATH', '')
p = subprocess.Popen([bash, os.path.join(here, 'l5e_alt.sh').replace('\\', '/')] + sys.argv[1:],
                     stdin=subprocess.PIPE, stdout=subprocess.PIPE, env=env)
n = 0
for line in p.stdout:
    n += 1
    if n > 600:
        break
p.stdin.close()
p.wait()
print('l5e_stand: bash rc', p.returncode)
