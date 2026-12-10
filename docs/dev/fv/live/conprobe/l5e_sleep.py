"""l5e_sleep.py -- L5-E variant b: a native python child of cmd that only sleeps (killed by pid
from outside; ends by itself after 120 s)."""
import time

print('l5e_sleep: up', flush=True)
time.sleep(120)
