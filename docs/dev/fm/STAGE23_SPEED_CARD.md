# kfm stage 23, speed: four steps

Repo: C:\projects\kkbot\kbool (kcl is a submodule at kcl/). kfm is a pure-bash two-panel file manager: unit kcl/fv.fm/fv.fm.sh, command bin/kfm.
The bench suite `kfm` (tools/bench/kfmcases.sh, README "The kfm suite") measures it; the baseline is CI bench run 51607840421 (kbool 838d0f9, kcl eca7c4e), ms:

| row | ubuntu host | debian 13 | alpine 5.2 | macOS | git-bash | msys2 | target (host) |
|---|---|---|---|---|---|---|---|
| fm.copy.1k (`cp -r`) | 1419 (13) | 1417 (21) | 2541 (65) | 3328 (267) | 3169 (637) | 4111 (227) | cp + 300 |
| fm.copy.10k (`cp -r`) | 4690 (109) | 4715 (182) | 11744 (636) | 13907 (4142) | - | - | tracked |
| fm.idle.cpu per 10 s | 305 | 351 | 507 | 218 | 391 | 420 | 120 |
| fm.open.1k / 10k | 116 / 914 | 118 / 954 | 231 / 1919 | 159 / 1431 | 279 / 2304 | 390 / 3160 | 150 / 1000 |
| fm.sort.size.10k | 578 | 646 | 1284 | 935 | 1145 | 1739 | 200 |
| fm.open.100k / Esc | 8919 / 2475 | 9714 / 2626 | 18723 / 5178 | - | - | - | 10000 / 500 |
| fm.down / fm.tab | 6.1 / 24.7 | 6.3 / 24.0 | 11.2 / 45.5 | 6.6 / 26.4 | 10.2 / 40.2 | 16.4 / 64.8 | 4 / 20 |
| fm.pgdn ascii / cyr / cjk | 15 / 30 / 69 | 15 / 30 / 68 | 28 / 51 / 125 | 19 / 39 / 110 | 25 / 47 / 114 | 41 / 79 / 189 | 8 |

## Step 1: copy, move, delete (core: safety rules S1-S12, PLAN §6.2, are untouched)

What was seen, 1,000 small files on Git-bash (about 2.9 s; the `cp` itself 0.7 s):
- jobScan 0.88 s: 0.69 s of it the box's poll reading `find -printf` through a pipe with small timed reads (a bare read loop over the same pipe: 0.33 s; find into a file and `mapfile`: 0.09 s);
- `_cpFinish` 0.82 s for one `mv`: four jobRuns, each building and deleting a progress box (`_jdlg`); the three with no tool to run (`_jwork`) cost about 0.17 s each;
- the question box 0.1 s; staging, watchdog and probes 0.2 s; jobEnd 0.08 s; two `_reread`s 0.12 s.
- On Linux the `-v` lines of cp, one a file, come through the same reader; 10k files take 4.7 s there against 0.1 s, i.e. about 0.4 ms a file: find out where they go (an earlier trace: most commands in fv.dialogs._stRows, `_mfw`, `_mcw`).

Ideas, not orders; measure first, then choose:
- one box for a whole job, opened when there is something to show and closed at its end, its title and lines changing with the phase (or no box for work that is over in some 30 ms: but cancel must work at every moment it works now);
- the scan and the `-v` output read in larger pieces, or into a job file read with mapfile; the live count may be coarser, it must not vanish on a long scan;
- the box redrawn at a fixed rate (some 10 a second), not once per line; one `_stRows` layout per change of its text;
- manifest writers (`_mfw`, `_mcw`): fewer commands per entry, whole-array printf; skip nothing they check.

Not negotiable: what is written, checked, compared, staged, renamed and removed, and in what order, stays as it is. No check dropped, moved after what it guards, or made to look at less. `%D` (the mount check) and `_cpChk` after staging stay. If a speed-up needs
a change there, do not do it: describe it in the report. Esc / Cancel / Ctrl+C work in every phase, as now. The box shows the same words.

Also in this step, two flaws of 021_Jobs seen on CI:
- "USR2 case", JRC 254 (FreeBSD clean, run 51552442292; Debian 13, run 51600052145: `rc 0 JST 0 1 1 1 JEN 1 1 1 1 JRC 0 0 254 0 n 4`): bash loses the exit status of a process substitution that ended at once (kcl/docs/dev/fm/fm_ledger.json FM-N8, `_jwait`); the batch
  then counts as failed though it was not: the user sees an error that is none. Find a way to know the true status (for example the batch writes it itself, to a file of the job or as a last record of its output, NUL-framed so that no file name can fake it), so that 254 means "really unknown". An unknown status still never counts as success.
- Cygwin, run 51600052145: `[rc 1 JRC  gone 0 left []]` where JRC 137 was wanted (a tool killed in the trap / fork window; 021 near line 881): find the cause; test or unit?

Report also what kfm.copy cannot go below and why.

## Step 2: idle. Step 3: big folders (open, sort, Esc while a folder is sorted). Step 4: PgDn, Tab, Down
Cards follow; a design note is being written beside step 1 by another worker, who changes nothing.

## Rules
- Bash 5.1 to 5.3 on Linux (glibc, musl), macOS, FreeBSD, Git-bash, MSYS2, Cygwin. Never `local -a x=("$v")`: declare first, assign after (lint 017). Reads: the rules of fv.fm.sh's header and kcl/README §1.6 (lint 016). set -eu clean. Locals `__fvm_*`, globals `__FV_FM_*`. Comments say what and why, not the history.
- Existing tests keep their meaning: never weaken an assertion to make a change pass. Where a test pins an internal that had to change (the number of boxes, of jobRuns), say which and why.
- Never commit, push, stash, checkout, reset or `git add`. Touch only kcl/fv.fm (unit, README, tests) in step 1. Other sessions and another worker use this tree: leave their files and processes alone; stop only programs you started. Delete only what you made, by exact path.
- Not yours: PLAN.md, the ledger, this card, tools/bench.
- Tests from C:/projects/kkbot/kbool, targeted files only, at most three at a time (`&` and `wait` in one call): `timeout 900 bash ktests/ktests.sh kcl/fv.fm/tests fvfm '/0NN_' </dev/null`; Cygwin:
  `MSYS_NO_PATHCONV=1 env PATH='C:\bin\cygwin64\bin' timeout 900 C:/bin/cygwin64/bin/bash.exe ktests/ktests.sh ...`; MSYS2: `MSYS_NO_PATHCONV=1 env PATH='C:\bin\msys64\usr\bin' MSYSTEM=MSYS timeout 900 C:/bin/msys64/usr/bin/bash.exe ...`. The lab VMs (Debian, Alpine, FreeBSD) as before: off when done.
- Measuring here: relative numbers and call counts (a DEBUG-free function timeline, `set -x` counts), your own measuring scripts about a minute each; the laptop is noisy. CI decides.
- shellcheck as .github/ci/shellcheck.sh does it, on the changed files (/c/Users/1/AppData/Local/Microsoft/WinGet/Packages/koalaman.shellcheck_Microsoft.Winget.Source_8wekyb3d8bbwe/shellcheck); lints `ktests.sh kcl/tests kcl '/001_'`, `'/016_'`, `'/017_'`.
- Every command with `</dev/null` and a timeout. No python from stdin or -c, no `tail -f`. Headless only, never a window or a real terminal session. KFM_SETTINGS= (empty) in every start of kfm. End with `bash ktests/tools/strays.sh list --all`.
- The Bash tool collapses doubled backslashes in a command's text: write such content with Write or Edit.

## Tests of step 1
At the end 003, 015, 020, 021, 022, 023, 024, 025, 026, 027, 031, 032, 033 on Git-bash; 021, 023, 024, 027, 032 on Cygwin; 021, 022, 024, 026 on a Debian VM and on FreeBSD or Alpine. New assertions, few: cancel in every phase under the new box; a long scan shows a count that moves; the batch's true status when bash has lost it;
the number of boxes per job. Break your code in at least six places (status record, cancel, the box's life, a line cut by a read, the last lines at end of file, an unknown status) and see a test fail each time; mutants.sh over 021-024 still kills what it killed.

## Report (at most 45 lines)
What was changed and what each change gave (relative), what stayed and why, the two flaws' causes, tests per runtime, breakages tried, what is not done or not tested, strays.
