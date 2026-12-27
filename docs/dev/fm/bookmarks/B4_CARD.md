# kfm stage B4: bookmarks by Ctrl+D

One worker task, one commit. Repo: C:\projects\kkbot\kbool (kcl is a submodule at kcl/). kfm is a two-panel file manager in pure bash, its unit is
kcl/fv.fm/fv.fm.sh. The class `TBookmarks` (kcl/fv.bookmarks) is ready: it keeps the list, shows the menu and has the boxes. This stage only calls it.

## Read first
- [PLAN.md](PLAN.md): §1, §4 (places), the last lines of §5, §6 and "Defaults" in §9 bind.
- kcl/fv.bookmarks/README.md, all but "The file".
- fv.fm.sh: `_pAct`, `_pEvent`, `_mlist`, `_mpanel`, `_mcmd`, `_kmap`, `_klist`, `_qs`, `_go`, `_cannot`, `_abs`, `_root`, `_msg`, `_scr`, `_act`, `_cfgPath`, `_cfgOpen`, `_cfgSave` (what
  it takes for "no file"), `_appGetEvent`, `_appGetEventT`, `_appEvent`, `_sbox`, and where a session begins and ends.
- kcl/fv.fm/README.md: Keys, Menu, Settings, Limits. Tests 004, 028, 029, 030, 031, 042 and the libs `fm_testlib.sh`, `fm_navlib.sh`.

## To do
1. `fv.fm._place N`: REPLY = the place of panel N as text, today its folder. `fv.fm._goPlace N TEXT`: panel N goes there by `_go`. It takes an absolute path only (the test of
   `_cfgOpen`; on the Windows runtimes `\` counts as `/`). Anything else is a message that names the text. The place where the panel is already: nothing happens, the focus stays.
   Both are for the history and the plugins later, so nothing of the bookmarks is in them.
2. `fv.fm.bookmarkFile [NAME]`: RESULT = `CFG.bookmarks`, with NAME `CFG.bookmarks.NAME`; '' when the settings are off, or the settings file is there and is no regular file.
   NAME is `[a-z][a-z0-9]+`, else rc 2.
3. Ctrl+D in a panel, and `~B~ookmarks`, Ctrl+D, in the menu Command (its hot letter must be free there): the unit is loaded at the first one (`kk.uses`), the instance is made then, with `readonly` when `CFGRO`
   is set, and lives until the session ends, so that a change that could not be written stays. A load that fails is a message; nothing of it goes to the screen.
   The menu opens over the active panel, at its upper left corner inside the frame. VALUE is `_place`, TITLE the last part of the path, for a root the path itself.
   A value that comes back goes to `_goPlace`. The command line keeps its text.
4. The second press of a double click comes to kfm after the menu or a box has closed on the first one; in a panel it would be Enter and could run a program. Drop it:
   after `Execute`, a press that is a double or triple one does nothing until a single press or a key has come.
5. The menu Command has one item more. 40x12 has room for 8 items: there the four `Insert ...` items go into a submenu, and the separator needs a row more than today. Hot letters distinct at every size.
6. F1's list, README (Keys, Menu, Settings: the second file; Limits), `bin/kfm --help` and the termcheck list where they name keys, the live checklist docs/dev/fm/live/LIVE_FM.md (menu, a
   letter under the Russian layout, a double click, a click outside, Add, Edit, a folder that is gone, 40x12), CHANGELOG, and the sentence "which does not use it yet" in fv.bookmarks/README.md.

## Rules
- Before the first Ctrl+D: no new fork, no unit, no file and no class more than today. Measure the first Ctrl+D and the next ones on Git-bash, with the image and without it (`KBOOL_IMAGE=off`).
- Do not change fv.bookmarks, fv.menus, fv.dialogs, fv.views or fv.app: report a fault there with a small reproduction.
- Pure bash 5.1 to 5.3 on Linux, macOS, FreeBSD, Git-bash, MSYS2, Cygwin; `set -eu` clean; locals `__fvm_*`, globals `__FV_FM_*`. Comments short, in plain English, as in the unit.
- About 120 lines of unit code; say so if it needs more than 170.
- Never commit, push, stash, checkout or reset: other sessions work in this tree. PLAN.md, the ledger and this card are not yours.
- Python never reads its program from stdin or `-c`: write a file. Leave no process behind.

## Tests
A new file with the next free number, every run with KFM_SETTINGS in the fixture (fm_init does it), headless, no sleeps:
- Ctrl+D and the menu item; a letter, Enter, a click; the other panel is not touched; text on the command line stays; a quick search ends first.
- Add with its defaults (a folder, a root, a name with blanks, `~`, `%`, LF where the system has such names), then go there from another folder. Edit and OK.
- A folder that is gone, `foo`, `sftp:x`, `C:/x` on Linux: the message, the panel and the bookmark stay.
- A double click on a bookmark over a row with an executable file: nothing is run, for the menu and for a click on a box's button. The next real double click works.
- Settings off, `/dev/null`, `CFGRO`: this session only, or refused, as PLAN §6 says. Two sessions, each adds one: both are there.
- A start and an end without Ctrl+D: no file, no unit. After a session with it: no instance and no name left; a second session in the same shell works, also with another settings file.
- 40x12 and 80x24, a resize while the menu is open; under `set -eu`, and under a readonly `LC_ALL`.
- 004, 028, 029, 031 pin the dropped key, the menus, the end of the key list and the windows at 40x12: extend them.

Break the code in at least ten places and see a test fail each time; do that on a copy, never in the tree.

Run only targeted files, at most three at a time, each with `</dev/null` and `timeout -k 30 N`: the new file, 001, 002, 003, 004, 005, 013, 016, 028 to 031, 038, 042, kcl/tests 001, 002, 003, 016, 017 and fv.bookmarks 006.
The new file on Cygwin too (`/c/bin/cygwin64/bin/bash.exe --login`).

## Report
What was built, in which functions; line count; times; mutants with the test that caught each; what was not checked; faults found elsewhere. No screens of output.
