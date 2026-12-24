# kfm stage 23: the bench suite `kfm`, and a shorter test suite

Repo: C:\projects\kkbot\kbool (kcl is a submodule at kcl/). kfm is a pure-bash two-panel file manager: the unit is
kcl/fv.fm/fv.fm.sh, the command bin/kfm. Two independent parts, one worker each. The common rules at the end hold for both.

## Part A: tests/025_Conflicts.sh in three files (tests only)

Why: the gate runs a suite's files eight at a time in number order; 025 (629 lines, ~120-135 assertions) starts among the last and then runs
alone for about 300 s. The kcl/fv.fm suite takes up to 1200 s on the Windows CI rows, their limit is 1500 s.
- Split it by subject into 025_Conflicts.sh, 032_ConflictsLate.sh and 033_ConflictsUi.sh (better names are welcome), of about equal running time as far as the
  subjects allow. Each file runs alone, in any order, beside the others, with its own fixture folder.
- What two of them share moves to fm_copylib.sh (or a new fm_conflictlib.sh, if 024 has no use for it): no helper copied twice.
- Not one assertion lost, weakened or renamed: the set of assertion names before and after is the same. Prove it: run the old file (from git show HEAD:...,
  in your scratch folder or before you edit) and the new three with `-v info`, compare the sorted names and the counts.
- The settings at the head of 025 (`__FV_FM_MINW=0`, FM_FIRSTFAIL, FM_NOUI, what mutants.sh uses) go on working; mutants.sh's comments and any place that names
  025 follow. The head comment of each file says what is in that file.
- Look at 021, 022, 023 and 024 as well: say in the report (do not do it) whether one of them has a natural cut in case this is not enough.
- While you work fv.fm.sh may get a small change from the other worker (an option of fv.fm.main): not yours; if a run fails oddly, run it again.

## Part B: tools/bench suite `kfm`

Read first: kcl/docs/dev/fm/PLAN.md §9 (rows and targets); tools/bench/README.md; tools/bench/bench.sh; tools/bench/fvviewcases.sh (actions inside app.Run:
one Run over the keys N times minus a Run without them); tools/bench/fvdlgcases.sh (starts, `--fv-times`, images in a temp folder, waiting for the background
writer); .github/workflows/bench.yml. The throwaway suite `fmpanel` of commit 0e0c132 (`git show 0e0c132 -- tools/bench`) was a stand-in for the panels before kfm existed: take what is useful.

New: tools/bench/kfmcases.sh ROOT CASE [N], printing `LABEL MICROSECONDS` and `# note` lines like the others; the suite `kfm` in bench.sh with its report rows (and derived ratio
rows); its section in tools/bench/README.md; a line in the comments of ci.conf that list the suites (ci.conf stays idle).
Rows, 80x24 unless named, everything on the REAL kfm (its unit, its panels, its painter):

| row | what is timed |
|---|---|
| `fm.start.frame`, `fm.start` | launch of bin/kfm through a warm image to the first frame, and to the exit after F10; `fm.start.plain.*` with KBOOL_IMAGE=off; beside them a bare bash start |
| `fm.paint`, `fm.paint.200x50` | first paint, two panels, as fvviews `W.paint` does it |
| `fm.down`, `fm.scroll`, `fm.pgdn.ascii`, `.cyr`, `.cjk`, `fm.tab`, `fm.ins` | one key each, inside app.Run |
| `fm.open.1k`, `.10k`, `.100k` | Enter on a folder of that many files to the painted panel; 100k on Linux only, one run |
| `fm.sort.size.10k` | the sort key pressed in a panel of 10k files |
| `fm.copy.1k`, `.10k` | the copy job of a tree of small files (F5, Enter), beside `cp -r` of the same tree in the same run: the difference and the ratio as derived rows |
| `fm.shellout` | the command `true` from the command line and back; headless if that measures the real path, otherwise say what is missing and leave the row out |
| `fm.idle.cpu` | CPU ms of kfm over 10 s without a key, only where it can be read without a new tool (/proc/PID/stat or `times`); else a note |

- fixtures: made once per case in a temp folder, no process per file (redirections in a loop), removed at the end by the exact path the script made. Windows runners are slow at files: 10k copies there only if
  a case stays under ~3 min; else a note. The whole suite at ROUNDS=3 for one side: at most ~25 min on a Windows row, ~12 on Linux. Give a case its own fresh process.
- Every case checks that what it timed really happened (the panel shows the folder, the file count of the copy is right, the focus moved) before it prints a number; if not: rc 3 and a message, as the fv suite does.
  A wrong number is worse than none.
- KFM_SETTINGS= (empty) in every start: the user's settings and image cache are never read or written (KBOOL_IMAGE_DIR in the temp folder). Wait for every background image writer.
- A side whose kcl has no fv.fm, or an old one without a hook you need: `-` and a note, not an error.
- fv.fm.sh: only if needed, `--fv-times FILE` for fv.fm.main as fvdlg has it (marks `loaded`, `frame`, `exit`), headless only, no cost per key without it; bin/kfm's help / argument checks and tests 001 or 003 follow (few assertions).
  No other change to the unit. If a measurement needs one, say so.
- Check it here with tiny N (`--n 1 --rounds 1`) on Git-bash, on Cygwin and on MSYS2: that every row comes out and is about the right thing. Numbers from this laptop are not results: do not tune by them.
  CI runs it on Alpine (busybox, bash 5.1-5.3), Debian, Ubuntu, Fedora, macOS (brew bash, BSD tools; EPOCHREALTIME is there), Git-bash, MSYS2, Cygwin: no GNU-only options without a fallback; the checkout is mounted read-only in the
  containers (/src:ro), the sides are under /bench.
- Do not optimise anything in this part. If you see where kfm loses time, write it in the report with the evidence.

## Rules for both
- Bash 5.1 to 5.3. Never `local -a x=("$v")`: declare first, assign after. Comments say what and why, not the history. LF line ends.
- Never commit, push, stash, checkout, reset or `git add`. Touch only your part's files and your own scratch folder. Other sessions and the other worker use this tree: leave their files and processes alone; stop only
  programs you started. Delete only what you made, by exact path.
- Not yours: PLAN.md, the ledger, this card.
- Tests from C:/projects/kkbot/kbool, targeted files only, at most three at a time (`&` and `wait` in one call): `timeout 900 bash ktests/ktests.sh kcl/fv.fm/tests fvfm '/0NN_' </dev/null` (the third word is a pattern); Cygwin:
  `MSYS_NO_PATHCONV=1 env PATH='C:\bin\cygwin64\bin' timeout 900 C:/bin/cygwin64/bin/bash.exe ktests/ktests.sh ...`; MSYS2: `MSYS_NO_PATHCONV=1 env PATH='C:\bin\msys64\usr\bin' MSYSTEM=MSYS timeout 900 C:/bin/msys64/usr/bin/bash.exe ...`.
- shellcheck as .github/ci/shellcheck.sh does it (its code lists), on the changed files only; the binary is
  /c/Users/1/AppData/Local/Microsoft/WinGet/Packages/koalaman.shellcheck_Microsoft.Winget.Source_8wekyb3d8bbwe/shellcheck. For changes in kcl also the lints `ktests.sh kcl/tests kcl '/001_'`, `'/016_'`, `'/017_'`.
- Every command with `</dev/null` and a timeout. No python from stdin or -c, no `tail -f`. Headless only: never a window or a real terminal session. End with `bash ktests/tools/strays.sh list --all`.
- The Bash tool collapses doubled backslashes in a command's text: write such content with Write or Edit.

## Report (at most 40 lines)
What was built, what you decided where the card was open, test counts per runtime, known limits, strays. Say plainly what is not done or not tested.
