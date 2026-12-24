# kfm stage 21: the F9 menu, its options, F1

Repo: C:\projects\kkbot\kbool (kcl is a submodule at kcl/). kfm is a pure-bash two-panel file manager; the
unit is kcl/fv.fm/fv.fm.sh. Today F1, F2 and F9 do nothing. This stage makes every action reachable from a
menu, lets the user change the panels' settings, and adds the key list. Not a core stage: no file is
written or removed by new code; the menu only calls what the keys call.

## Read first
- kcl/docs/dev/fm/PLAN.md: §8 (keys, terminals), §12 (X6: the bar hidden, shown on F9), FM-D14, FM-D15.
- kcl/fv.menus/README.md, "Menus (P3 stage 3f)": the LIST format, Execute, Events. fv.menus.sh:
  fv.menus._mvEvent, _doSelect, _mvExecute, _exKey, _exHot.
- kcl/fv.fm/fv.fm.sh: the header; fv.fm._initStatus, _appEvent, _act, _set, _swap, _drive, _pAct, _sel, _qs, _clRoute,
  _names, _hlist, _msg, _ask, _appGetEvent, main / _main; the eager hint (kk.lazy) near the top.
- kcl/fv.fm/README.md: "Keys". kcl/fv.fm/tests/: 001, 004, 005, 012, fm_testlib.sh, fm_navlib.sh.

## 1. The menu bar (F9, a click on `9PullDn`: both post cmMenu)
- Hidden otherwise. On cmMenu kfm makes a `TMenuBar` over row 0 of the application (the full width), above the
  panels' titles; the desktop is NOT moved or resized (so not fv.menus.menuBar, which moves it). Suggested: make it by
  fv.views._newReserved, insert it into the application, run its HandleEvent with the cmMenu event (FV's DoSelect: runs it modal,
  posts the chosen command), then remove and delete it on every path. Afterwards the screen is the one before,
  with the same active panel, focus, top rows, marks, command-line text and cursor place.
- The list is built at each opening, so it shows the present settings. Nothing else is kept from one opening to the next.
- The top item first highlighted: `Left` when the left panel is active, `Right` when the right one is (MC).
- Keys inside: FV's (arrows, Enter, Esc, hot letters, an item's own key such as F5). Added by kfm, only while its menu
  runs: Ctrl+C (FM-D14: it closes a dialog; today the WordStar map would make it PgDn), F9 and F10 close the whole menu
  and do nothing else. F10 must not quit kfm from an open menu.
- cmMenu while a dialog, a question or a job's box is open: nothing happens. A quick search ends first, as with any other key.
- A resize while the menu is open must not break anything (stage 22 looks at sizes in detail).

## 2. The menus
`Left` and `Right` (the same items, for panel 0 and panel 1, whichever is active):
  Full list, Brief list | Name order, Extension order, Size order, Time order | Reverse order,
  Folders first, Show dot files | Read again, Drive... (Drive only on the Windows runtimes; param Alt+F1 / Alt+F2)
  - The state is shown by two cells before the text: `* ` for what is on, two blanks for off (plain ASCII).
    Exactly one of the two lists and one of the four orders has the star. `unsorted` stays out of the menu (it is the
    same as name); if it is set, `Name order` has the star.
  - Every one of them goes through fv.fm._set / _reread / _drive. The command carries the target value, not "toggle"
    (for example cmFmSet0_rev_1), so one `case` handles them all.
  - `Read again` rereads that menu's panel.
`File`: View F3, Edit F4, New file Shift+F4, Copy F5, Rename or move F6, Rename Shift+F6, New folder F7, Delete F8 |
  Select group +, Unselect group -, Invert selection * | Quit F10
`Command`: Swap panels Ctrl+U, Quick search Ctrl+S, Main screen Ctrl+O, Command history Alt+H | Insert name Ctrl+X p,
  Insert marked names Ctrl+X t, Insert other panel's name Ctrl+X Ctrl+P, Insert its marked names Ctrl+X Ctrl+T
`Help`: Keys F1, About
- The third field shows the key. The item's KEY is set only for the F-keys F1, F3-F8 and their Shift forms, never for F10
  (see above). The order of the bar: Left File Command Help Right (MC has Left first and Right last).
- Each menu: distinct hot letters. The longest box fits in 24 rows.
- `+ - *` from the menu work whatever is on the command line (the keys only with an empty line).
- Insert ... : the text goes to the cursor's place in the line, exactly as with the keys.
- Quick search from the menu starts it in the active panel, as Ctrl+S does.
- One function per action: a menu command and its key call the same code. Do not write any action a second time.

## 3. F1, About, F2
- F1 (and Help > Keys, and a click on `1Help`): a dialog with a scrollable list (TListBox or what fits best) of all keys, grouped
  under headings (Panels, Marks, Files, Command line, Menu and other), one line per key, at most 70 cells wide, plain
  ASCII. Arrows, PgUp / PgDn, Home / End and the wheel scroll; Esc, Enter, F1, F10, Ctrl+C and OK close it. It must agree
  with the README's table: go through the real handlers, do not copy blindly. The Alt+F1 / Alt+F2 line only on Windows
  runtimes.
- At its end a heading `Good to know` with these facts, in plain words, each short: a copy of a hard-linked file is a separate
  file (FM-D15); delete is permanent; a move to another disk compares names, kinds and sizes, not contents, before the originals are
  deleted; where the settings are kept (section 4).
- About: an information box: `kfm 0.1`, one line on what it is, kbool's address as the repo's README gives it. The version is one
  constant in the unit; bin/kfm --version prints it before the load, so it keeps its own copy, and a test compares the two.
- F2 (`2Menu`): a message box `There is no user menu yet. F9 opens the menu.`

## 4. Settings kept for the user (owner, 2026-12-24; do it last, when the menu works)
- What: per panel the five settings of `Left` / `Right` (list, order, reverse, folders first, dot files). Nothing else: no folders, no marks,
  no command history (it may hold passwords).
- Where: `$XDG_CONFIG_HOME/kfm/settings` when that variable is an absolute path, else `$HOME/.config/kfm/settings`; the same rule on
  every system. `KFM_SETTINGS=FILE` names another file; `KFM_SETTINGS=` (set, empty) turns it off: defaults, nothing read or written. No usable
  HOME: off, silently. With --fv-headless / FV_APP_HEADLESS it is off unless KFM_SETTINGS names a file, so that no test and no script can
  ever touch the user's own file. As root (EUID 0) with a HOME that is not root's own (`sudo kfm` on macOS): read, never written.
- Form: text, one `key=value` per line, for example `left.sort=size`, `right.dotfiles=0`, with a first comment line saying what it is.
  Read as data: never sourced or eval'd; only known keys with known values count, everything else is skipped (a line of any length, bytes that
  are not UTF-8, CR at the line's end, NUL, an unreadable file, a folder or a FIFO in its place: defaults, no message, no hang, no crash). Read at most
  a small fixed number of lines. The project's read rules hold (LC_ALL=C or mapfile; lint kcl/tests 016).
- When: read once at the start, before the panels are made. Written at once whenever a setting changes, whatever changed it: the menu, Alt+., the swap
  of the panels (Ctrl+U swaps the settings, so the file follows). Not written when nothing changed, nor at the start or the exit.
  The one place all changes go through (fv.fm._set, fv.fm._swap) is where it hangs.
- How: the folder made if missing (mkdir -p, mode 700 for what it makes), the file written in place, so that a user's symlink to a dotfiles
  repository stays a link; only when it is a regular file or not there. No fork when the folder exists. Two kfm at once: the last change wins.
- A write that fails: one message box per session naming the file and the reason; the setting still works in this session.
- The start stays fork-free and must not load another class or unit for this (no tinifile).
- `Good to know` in F1 then says where the settings are kept, not that they are lost. README: a section "Settings"; bin/kfm --help: KFM_SETTINGS.
- Tests: 030_Settings.sh, at most 25 assertions: a change by each route survives a restart, for the right panel; every kind of bad file; the off
  switch; headless without KFM_SETTINGS writes nothing below a fixture HOME; the failed write; a symlink stays; the swap. Add it to the runs
  at the end, on Git-bash and on Cygwin. At least three breakages of its own.

### 4a. The last folders (owner, 2026-12-24; overrides "no folders", "not at the exit" and "the one place" above where they differ)
- The same file also keeps both panels' folders and the active side: `left.folder=`, `right.folder=`, `active=left|right`.
- `kfm` with no DIR opens both panels there, the kept side active. With DIR1 or DIR1 DIR2 everything is as today (`kfm .` is the way to the present folder);
  the settings still apply. Nothing kept, KFM_SETTINGS empty, or headless without KFM_SETTINGS: `$PWD` in both, as today.
- A kept folder that is gone or cannot be listed: its nearest parent that can; when only a root is left of it, `$PWD`. Each panel by itself. Never a refusal to
  start and no message. Only an absolute path counts. A DIR given on the command line is still refused as today when it is no folder.
- When: folders and side are written when the session ends (quit, and the end of the key input), if the file does not say so already, and along with every write
  that a changed setting causes. Not on each change of folder. A kill or a crash may lose the last folders, never the settings. After SIGHUP or SIGTERM: only if
  it needs no new trap.
- At the exit a failed write is silent (no message box, nothing on stderr); the exit status stays.
- A folder name is any bytes but NUL: `%`, LF and CR in it are written as `%25`, `%0A`, `%0D` and read back the same way; no other escapes, no eval. Test it with a name that
  holds `%0A` literally, one with a real LF (where the file system takes it), one that is not UTF-8 (Linux) and a non-ASCII one.
- `--cwd-file` gets the folder the session really starts in.
- README "Settings", the "The command line" part on DIRs, `--help`, F1's `Good to know`. Note the limit: a kept folder on a network drive that does not
  answer can delay the start; `kfm .` avoids it.
- Tests: in 030, at most 15 assertions more.

## Constraints
- Pure bash 5.1 to 5.3 on Linux, macOS, FreeBSD, Git-bash, MSYS2, Cygwin. set -eu clean; locals `__fvm_*`, globals `__FV_FM_*`, no
  fork on any new path; match the comment form around you (say what and why, not the history of the change).
- The start must not get slower: the menu and dialog classes stay out of the eager hint (005 pins it) and nothing is built
  before F9 / F1.
- Do not change fv.menus, fv.views or fv.app. If something there is wrong, stop at that point and report it with a
  small reproduction; go on with the rest.
- About 250 lines of unit code for sections 1-3 and 160 for section 4. Say so if it needs more than 520.
- Never commit, push, stash, checkout or reset. Do not touch files outside kcl/fv.fm, bin/kfm and your scratch folder. Another
  session may work in this tree: leave its files and processes alone. Stop only programs you started.
- Not yours: PLAN.md, the ledger, this card. Yours: README (the Keys table, a "Menu: F9" and a "Key list: F1" section, the status
  note at the top), bin/kfm's header and --help text where they list keys.

## Tests: kcl/fv.fm/tests/028_Menu.sh, 029_Help.sh (LF; I set the executable bit)
The suite is close to its time limit on Windows CI: together at most about 60 assertions, several checks per run of kfm, no sleeps.
- the screen before F9 and after Esc is the same byte for byte (grid with attributes), with marks, a scrolled list and text on the line;
- Left and Right from either active panel change only their own panel; all settings, checked in the model (fm_navlib's dump) and
  by the stars at the next opening;
- a menu command equals its key for every item: a table-driven test that checks which function each command reaches
  (stubs in the test's shell), plus a real run for Copy (the box opens), Insert name, Quick search, Select group;
- F9, F10, Ctrl+C, Esc close the menu from the bar and from an open box, kfm goes on; Quit in the menu quits with 0; F5 pressed in the open menu
  opens the copy box;
- a mouse click on `9PullDn`, then on a top item, then on an item;
- cmMenu and F1 while a dialog is open: nothing;
- every key named in the key list is handled, and every binding of the key bar is in the list;
- the hot letters of each menu are distinct; the longest box fits in 24 rows; the version is the same in the unit and in bin/kfm.
Run from C:/projects/kkbot/kbool, only targeted files, at most two at a time:
  `timeout 900 bash ktests/ktests.sh kcl/fv.fm/tests fvfm '/0NN_' </dev/null` (the third word is a glob);
  on Cygwin `MSYS_NO_PATHCONV=1 env PATH='C:\bin\cygwin64\bin' timeout 900 C:/bin/cygwin64/bin/bash.exe ktests/ktests.sh ...`.
At the end: 001, 003, 004, 005, 012, 013, 016, 028, 029, 030 on Git-bash; 001, 028, 029, 030 on Cygwin; the lints
`kcl/tests '/001_'` and `kcl/tests '/016_'`; shellcheck as .github/ci/shellcheck.sh does it, on the changed files only.
Break your own code in at least six places (one per numbered rule above) and see a test fail each time; restore it.
- Every command with `</dev/null` and a timeout. No python from stdin or -c, no `tail -f`. No timing measurements on this laptop.
  Never open a window or a real terminal session: headless only. End with `bash ktests/tools/strays.sh list --all`.

## Report (at most 40 lines)
What was built (functions, one line each), what you decided where the card was open, anything in fv.menus / fv.views that got in
the way, test counts per runtime, the breakages tried, known limits, line count, strays. Say plainly what is not done or not tested.
