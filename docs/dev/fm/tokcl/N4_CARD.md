# FM-N24 stage N4: processes, a unit `kproc` in kkore

Repo: C:\projects\kkbot\kbool with submodules kkore, kklass, kcl, ktests. Four small functions on processes live in `kcl/fv.video` and are used by it and 28 times by kfm (`kcl/fv.fm/fv.fm.sh`); a sweep of
`/proc/*/environ` exists twice, in kfm (`_jsw`, `_jsm`, `_jswr`) and in `kcl/tpipe` (`_ptOrphans`, `_ptEnv`, `_ptHas`). The later unit `tjob` needs them without the terminal. They become one unit.
What stands on them: a tool that runs on after kfm was killed writes into the user's files; a wrong pid gets a signal meant for another. **No behaviour changes but where this card says so.**

## Read first
- `kcl/docs/dev/fm/tokcl/PLAN.md` §1, §2 ("kproc", "Why so"), §5, §6; `kcl/README.md` §1; `kkore/README.md` sections 1 to 3 and 7.
- `kkore/ktool.sh` whole: the model of a unit loaded on demand (header, namespace, readonly `LC_ALL`, load image, tests, README).
- `kcl/fv.video/fv.video.sh`: `_fdclose`, `_alive`, `_runs`, `_ppid`, `_mine`, `_tholder`, `_hgone` and every caller (traps, the reader, the watchdog).
- `kcl/fv.fm/fv.fm.sh`: `_jkill`, `_jsw`, `_jsm`, `_jswr`, `_jfrz`, `_jdog`, `_jgone`, `_jst`, and every use of `fv.video._(alive|ppid|mine|fdclose)`; `kcl/tpipe/tpipe.sh` from `_ptScan` to `_ptReap`.
- The ledger `kcl/docs/dev/fm/fm_ledger.json`: FM-N23, FM-N33, FM-N35, FM-N37.

## Part A: `kkore/kproc.sh`
| call | from | answer |
|---|---|---|
| `kproc.alive PID` | `_runs`, `_alive` | rc 0: PID runs: `kill -0`, and it is no zombie: `/proc/PID/exename` is not `<defunct>` where there is an exename (Cygwin family; `stat` there costs 25 ms and says `Z` of a live process during an exec, FM-N35), else `/proc/PID/stat` is not `Z`, else `kill -0` alone. rc 1: not. `''` or no number: rc 1 (callers hand over an empty pid) |
| `kproc.parent PID` | `_ppid` | `RESULT` = its parent, rc 0; not known: rc 1 and `''` |
| `kproc.isChild PID` | `_mine` | rc 0: PID's parent is this process (`BASHPID`); 1: not; 3: not known (today's `_mine` says yes there: callers say so themselves) |
| `kproc.closeFds [KEEP]` | `_fdclose` | every fd but 0, 1, 2, KEEP and bash's own 255 is closed |
| `kproc.startTime PID` | `fv.fm._jst` | `RESULT` = field 22 of `/proc/PID/stat`; not known: rc 1 and `''` |
| `kproc.findEnv [-l] [-s SIGNAL] ENTRY OUT BAD PID…` | the two sweeps | the PIDs (the caller's candidates, in order) whose environment has ENTRY (`NAME=VALUE`; `-l`: NAME's value is a `:` list that has VALUE) are appended to the array OUT; `-s`: each gets SIGNAL **at once, by the process that found it**. BAD: an associative array of pids that ended a reader: passed over, new ones added. rc 0 one was found, 1 none, 3 no `/proc/PID/environ` here |

- `findEnv` on the Cygwin family reads programs outside this bash's own folder in a child only, as both sweeps do now (FM-N23: the read can end the reader, status 129, no trap runs); others in this process, no fork where there is no foreign program.
- Return values by kcl README §1. **Nothing here prints**, in a subshell either. Fork-free but for `findEnv`'s child and where the system has no `/proc` (say which; today's functions do not fork there: neither do these).
- They are called in **trap handlers**, in the watchdog, in a process between fork and exec: no use of `REPLY`; `RESULT` is written only by the two that give one; safe under `set -eu`, any `IFS`, `nocasematch`, `extglob`, readonly `LC_ALL`, a locale that does not exist (no `local LC_ALL=C` that prints a setlocale warning on return: `tpipe` test 008).
- A unit loaded on demand (`kk.uses kproc`), namespace `kproc`; works in a load image as `ktool` does. Tests `kkore/tests/035_Kproc.sh` on every system, README section, a row in the table of units.

## Part B: over to it
- `fv.video`: its `_fdclose`, `_alive`, `_runs`, `_ppid`, `_mine` go, no wrapper of an old name. `_tholder`, `_hgone` stay. A handler that calls `kproc.parent` protects the `RESULT` of what it interrupted (`local RESULT`).
- `fv.fm`: the same; `_jsw`, `_jsm`, `_jswr`, `_jst` go; `_jkill`'s arrays and order stay (a found process is stopped at once, then joins the tree). `tpipe`: `_ptOrphans` keeps its choice of candidates, `_ptEnv`, `_ptHas` go; `_ptAlive`, `_ptScan`, `_ptFrozen` stay.
- `kklass/kklass.sh` 2652, 2673, 2696 (FM-N37): `return \"\$__kk_status\"` in the three templates of the static dispatchers; look for the same in the other generated bodies. A test in kklass: an `IFS` of digits, statuses 0 to 3 arrive.
- Tests that define or name the old functions go over; no expected value changes. `kcl/tests/016_ReadLocale.sh`'s lists follow. `kcl/fv.fm/tests/001_Contract.sh`: none of the old names is defined.

## Checks
- Mutants (on a copy): `Z` believed on the Cygwin family; `<defunct>` not looked at; `findEnv` reading a foreign program in the own process; the BAD list not kept; SIGNAL sent by the caller after the sweep only; `isChild` 3 taken for 0 at one site; `closeFds` closing KEEP; the quotes in one kklass template left out.
- `RESULT` / `REPLY` table of every call site, as in N2_CARD.md.
- Start: count what a start of `fv`, `kfm` and `tpipe` does more (files sourced, forks: none); times come from CI's bench, before and after.

## Rules
As in `N3_CARD.md`, "Rules", but these files are yours: `kkore/kproc.sh` and its tests and README, `kklass/kklass.sh` (the three lines) and one test, `kcl/fv.video/**`, `kcl/fv.fm/**`, `kcl/tpipe/**`, `kcl/tests/016_ReadLocale.sh`. Not `kkore`'s other units, `docs/dev/**`, `CHANGELOG.md` (propose the texts).
Tests here: kkore's new one and 030; kklass's new one; fv.video 016 and the two that name the functions; `fv.fm/tests` 001; `fileops` 021, 022; tpipe 004, 006, 008; `kcl/tests` 001, 015, 016, 017; the new kkore test and fv.video 016 also on MSYS2 and Cygwin. At most two at a time, each under `timeout`.

## Report
Files; the call-site table; tests with their real rc; mutants; where an answer can differ from before; what is left.

## After the critic (2026-12-29)
kproc and kfm, fv.video, tpipe on it: no regression found. Fixed beside it:
- **A signal sent into an exec is lost on the Cygwin family**, SIGKILL too, and `kill` says 0: `< <(exec sleep)` killed at once lived on in 95 of 100 on Git-bash, 83 of 100 on Cygwin; a function's process substitution in 0 of 1200. A second one arrives. In kproc's header and kkore README §9: repeat, bounded, before a `wait`.
- `tpipe._close`: `tpipe._ptReterm` between the producer's TERM and the `wait` (cygwin backend): TERM again every 0.1 s while it runs, 1 s at most, `kproc.isChild` before each one (3 = yes), never a KILL. After the bound: `wait`, as before.
- `fv.video._rabort`: new `_ckill`: KILL again every 50 ms, 1 s at most, the child check each round, no `wait` for what is alive after it; the watchdog's pipe is closed before its KILL, in `_rstop` too (there no loop: the watchdog ends at the end of its pipe).
- kklass: all returns of a status in the caller's `IFS` are quoted (25 beside the three templates); a lazy class's first use failed under an `IFS` with a digit. `__KK_CKK_FORMAT` 7 -> 8.
- `kproc.findEnv`: a line `+` of the child's without a pid is passed over.
- Left: `return $__kk_unit_rc` in every unit's header (kbool-wide; it runs only when a load fails or repeats). `kkore/kerr.sh` 116, 126, 128 were quoted at the review.
