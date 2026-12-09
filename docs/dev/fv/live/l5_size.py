"""l5_size.py -- the console window's size for livedrive.ps1 (LIVE_CHECKS.md Part 3): cmd has no
`stty size`, so a cmd window runs

    python -I l5_size.py FILE

and FILE gets `ROWS COLS` (stty's order) of the console stdout is attached to (the window, not
its scroll-back buffer). Status 1 when stdout is no console.
"""
import os
import sys

try:
    cols, rows = os.get_terminal_size(sys.stdout.fileno())
except OSError as e:
    print('l5_size: %s' % e, file=sys.stderr)
    sys.exit(1)
with open(sys.argv[1], 'w', encoding='ascii') as f:
    f.write('%d %d\n' % (rows, cols))
