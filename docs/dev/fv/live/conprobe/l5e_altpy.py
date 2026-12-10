"""l5e_altpy.py -- L5-E variants e / e0: no bash, no fvserve. Native python turns on VT processing
on its console output (cmd starts children with it off), switches to the alternate screen buffer
(ESC [ ? 1049 h) and sleeps until it is killed from outside (ends by itself after 120 s)."""
import ctypes
import sys
import time

k32 = ctypes.windll.kernel32
h = k32.GetStdHandle(-11)                     # STD_OUTPUT_HANDLE: the console
mode = ctypes.c_uint32()
k32.GetConsoleMode(h, ctypes.byref(mode))
k32.SetConsoleMode(h, mode.value | 0x0004)    # ENABLE_VIRTUAL_TERMINAL_PROCESSING
sys.stdout.write('\x1b[?1049h\x1b[H\x1b[2JL5E: the alternate screen, set by native python\n')
sys.stdout.flush()
time.sleep(120)
