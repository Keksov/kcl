# kfm stage 24: the documents

Repo: C:\projects\kkbot\kbool (kcl is a submodule at kcl/). kfm is a pure-bash two-panel file manager: the unit kcl/fv.fm/fv.fm.sh, the
command bin/kfm. Stages 0-23 are done; it is complete for its first version. This stage writes what a user reads. Two workers, separate files:

* **Worker A**: kcl/fv.fm/README.md, kcl/README.md, kcl/docs/fv.md, kcl/fv.serve/README.md (one claim), README.md, docs/benchmarks.md,
  CHANGELOG.md, kcl/CHANGELOG.md, the comment head and the `--help` text of bin/kfm (words only).
* **Worker B**: kcl/docs/dev/fm/live/LIVE_FM.md (new), tools/termcheck/ (termcheck.sh, README.md, tests/).

Nobody else's files. fv.fm.sh and kcl/fv.fm/tests belong to the supervisor; a wrong comment or a bug there goes into your report.

## Rules for both
- Never commit, push or run git that changes the tree. Never touch docs/dev/launch/announce/.
- Every statement is checked against the code or by a headless run (`KBOOL_IMAGE=off KFM_SETTINGS= bash bin/kfm --fv-headless ...`), not taken from an
  older text. A statement you could not check: say so in the report.
- Work only in the repo's files above and the scratch folder you are given. Never read or write ~/.config/kfm. No file operation outside scratch.
- No live window, no real terminal, no VM. No `tail -f`, nothing that waits on stdin (`</dev/null`, `timeout`). No python from stdin or `-c`.
- The Bash tool collapses doubled backslashes: write such text with the Write / Edit tools. Files are LF.
- Plain English, short sentences, the style of the document you edit. No praise words. No "we". No stage numbers, decision numbers (FM-D…) or finding
  numbers in text for users; those live in docs/dev/fm.
- Slow commands: split and run side by side, at most four at a time.
- At the end: `bash ktests/tools/strays.sh list --all` must show nothing of yours.
- Report (at most 40 lines): what changed per file, what was checked and how, what is not checked, bugs found.

## Worker A

### A1. kcl/fv.fm/README.md (1347 lines now)
Two parts in one file, a contents list on top (as in kcl/docs/fv.md):
1. **The manual**, for a person who has never seen kfm and knows Midnight Commander or not: what it is (one paragraph), what it needs (bash 5.1+,
   GNU / BSD / busybox tools it calls, terminals), start (`kfm`, `kfm .`, `kfm DIR1 DIR2`, the `fm` shell function that leaves the shell in the last folder and how
   to install it), a first five minutes (move, mark, copy, delete, quit), the key table, menu, selection, quick search, command line, view and edit, copy with its
   conflicts, move and rename, delete, settings, screen size / ASCII / colours, environment variables and exit status in one place each.
   Then **Safety**: what kfm guarantees when a job is cancelled, fails or is killed, in words of what the user sees (a cancelled copy leaves nothing half
   written; an overwrite replaces the old file only when the new one is complete; a move to another disk deletes a source only after names, kinds and sizes were
   compared; delete is permanent; KFM_JAIL). PLAN §6.2 holds the rules; the code decides.
   Then **Windows notes** (Git-bash, MSYS2, Cygwin: symlinks, drives, Alt+F1/F2 that mintty does not send and the menu's Drive..., Ctrl+C, speed) and
   **Speed** (a short table from PLAN §9.1 and §9.4: what a key, a page, a folder of 1k / 10k / 100k files and a copy cost on the CI's Linux host, and that Windows is
   slower: numbers only where the PLAN or a bench report has them, with the run named).
   Then **Limits**: what kfm does not do (PLAN §2.4 has the list of later things; no internal viewer, no archive or network file systems, ...).
2. **Internals**: today's technical sections (the unit, panel model, painter, path checks, job runner, verify, headless runs, ...), kept word for word where they
   are right. Facts must not get lost: before you finish, go through the old headings and paragraphs (git show HEAD:fv.fm/README.md in kcl) and list in the report every
   passage that has no home in the new file and why.
Headings lose "(stage N)"; fix every reference to them (inside the file, other READMEs, fv.fm.sh comments: report the last). The "Work in progress" note goes; instead one line: new after
kbool 0.2.0, not yet in a release.

### A2. The other documents
- kcl/README.md row and any text on fv.fm; kcl/docs/fv.md rows ("in progress", "today a two-panel browser" is out of date) and its text where an application example is
  named: kfm is the larger example of an fv application; README.md (two places); docs/benchmarks.md: the kfm rows if the page has the fv numbers, in its form.
- bin/kfm: the comment head and `--help` lose "work in progress" and what is out of date. `--version` stays. Tests compare the help text: grep kcl/fv.fm/tests for what you change and run those files.
- kcl/fv.serve/README.md line ~552 says a Cygwin / MSYS2 pty sends SIGINT for a typed Ctrl+C whatever the settings are. kfm's pty test (kcl/fv.fm/tests/006_Pty.sh, fv.video's
  FV_VIDEO_CTRLC=key: `intr undef`) shows Ctrl+C arriving as a key there. Read both, find what is true for fvserve, and reword to that.

### A3. CHANGELOGs
"Unreleased" of kcl/CHANGELOG.md: kfm (what a user gets, a dozen lines, a link to the README), then what changed for users of the units it needed, from `git -C kcl log origin/main..HEAD` (81 commits;
read the bodies, most are kfm's own): fv.app (`dosShell`, `showMainScreen`), fv.video (`FV_VIDEO_CTRLC`, faster rows), fv.views (`Painter`, cursorView, ...), tdirectory (slices exist there already; now faster stat and big folders),
bug fixes. Nothing about bugs that were born and fixed after 0.2.0. CHANGELOG.md of kbool: a short "Unreleased" section in its own style (`git log origin/main..HEAD`): kfm, what changed in tools and CI.

### A4. Checks
`grep -rn "mdlinks" tools .github` shows the link checker: run it on the changed files. Run the kcl test files that read READMEs (grep README in kcl/tests/*.sh) and fv.fm's 001, 003 and 029.

## Worker B

### B1. kcl/docs/dev/fm/live/LIVE_FM.md
The owner's checklist, in English, click-level, in the form of kcl/docs/dev/fv/live/LIVE_CHECKS.md: numbered steps, each with what to type and what must be seen, answer OK or what was seen. The reader is the
owner on Windows 11, not a kfm developer. Parts, each 10-15 minutes and independent:
0. Preparation: one script-free command block that makes a scratch folder with test files (names with blanks, Cyrillic, CJK, an emoji, 300 files, one 200 MB file) under the user's temp folder; `KFM_JAIL` set to
   it for the whole check, so that no step can change anything outside it; `KFM_SETTINGS` to a file in it. How to remove it at the end.
1. Windows Terminal with Git-bash: start, move, both panels, F9, F1, marks, quick search, command line, Ctrl+O, F3 / F4, F5 / F6 / F7 / F8, a conflict, a cancel, F10 and the state of the terminal after.
2. **A real resize**: the window dragged smaller and larger in the panels, in an open box, with a menu open, during a job, below 40 x 12 and back; font zoom (Ctrl + wheel).
3. Ctrl+C in the panels, in a box, during a copy, during a command that kfm runs: in Windows Terminal, conhost and mintty (open item FM-O1 of fm_ledger.json: does a typed Ctrl+C still raise SIGINT there?).
4. The keys PLAN §8.4 lists "to verify", one row a key, one column a terminal (Windows Terminal, conhost, mintty Git-bash, MSYS2, Cygwin, VS Code): Ctrl+S, Ctrl+O, Ctrl+U, Ctrl+R, Ctrl+X p / t, Alt+., Alt+Enter, Alt+P / Alt+N, Shift+F4, Shift+F6, Ctrl+PgUp / PgDn, `+ - *`.
   What each does in kfm so that it can be seen; the menu item that does the same.
5. The mouse: click, double click, right click, wheel, key bar, menu.
6. Look and speed: colours readable, frames whole, wide names in line, does it flicker, does a held Down or PgDn lag behind (a matter of feeling: say so).
7. Optional: Linux over ssh.
Every step's expected result is checked by you: send the same keys headless (or read the code where it cannot be shown headless) and see it happen. Paths to the programs are in tools/termcheck/README.md.
What can go wrong in a step and how to get out of it (a hung window: which window to close) is said where it matters.

### B2. termcheck
tools/termcheck/termcheck.sh gets the keys of part 4 that it does not ask for yet (a group of their own, `kfm`, or the place its structure suggests; tc_build_items). Its README: the group, the count and the time. tests/selftest.sh
extended the same way as for the present groups and run. autodrive.ps1 (live automation): look whether it needs the new names and add them, do not run it.
