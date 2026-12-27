# kfm stages 25a and 25b: the settings box, first group "Viewer and editor"

kfm is in main since 2026-12-27, so 25a may start (FM-D22). Two parts, one worker task and one commit each: **25a** the table, the file and the
programs; then a critic's round; then **25b** the menu and the box. Do only the part you were given. Test numbers and names below are of
2026-12-26: check them first.

Repo: C:\projects\kkbot\kbool (kcl is a submodule at kcl/). kfm is a pure-bash two-panel file manager; the unit is
kcl/fv.fm/fv.fm.sh. Today F3 and F4 run `$PAGER` / `$VISUAL` / `$EDITOR`, and nothing in kfm can change that.

## Read first
- kcl/docs/dev/fm/PLAN.md: **§8.7 is the design and binds**; also FM-D8, FM-D19, FM-D22, §7.4, §8.5, §8.6.
- kcl/fv.fm/fv.fm.sh: `_cfgPath`, `_cfgRead`, `_cfgOpen`, `_cfgEnc`, `_cfgSave`, `_cfgEnd`, `_set`, `_swap`, `_tool`, `_open`; for 25b also
  `_mlist`, `_mpanel`, `_mcmd`, `_klist`, `_cpDlg` (a box with an input line), `_scr`, `_msg`, `_ask`.
- 25b: kcl/fv.dialogs/README.md: TDialog (`Valid`), TInputLine, TCheckBoxes, TRadioButtons, TLabel.
- kcl/fv.fm/README.md: "View and edit", "Settings", "Menu", "Safety", "Limits". Tests 018, 028, 030, 031, fm_testlib.sh, fm_navlib.sh.

## Changed since the plan was written (kcl d429362, 2026-12-27)
- `_open`, F3 on a name longer than the Windows runtime's (`_lgView`): the program gets a temporary copy, removed as soon as it returns.
  Check the set program before that copy is made: with one that is not found, or an open quote, no copy and no job. A viewer that
  returns at once (`code`) finds the copy gone: README, Limits, with `code --wait` as the way round. F4 on such a name keeps its message.
- `_exec` runs commands with the user's own PATH (`__FV_FM_UPT`), `_tool` looks them up with kfm's (`_toolPath`): the same folders in another
  order. So give `_exec` the word as it was set, never the path that `type -P` found.
- The settings code (`_cfg*`) is as it was. Tests 038 to 040 are new; 040 covers F3 and F4 on long names (Windows runtimes): run it too.

## 25a, in this order
1. The settings table; the panels' keys read and written from it. The file is the same as before, byte for byte: 030 green, unchanged.
2. The file's rules of §8.7: re-read, pending, missing things, a cut file, unknown lines, order, 256 lines; `_cfgSave` tells: written, failed (and why), or
   not written in this session (off, read only, root with another's file). 030
   changes in two places only: its 64-line case becomes 256, and its `body()` skips `programs.*`.
3. `programs.viewer` / `programs.editor` in `_open`: the split, absolute paths, the messages, root's rule.
4. README: Settings, View and edit, Safety, Limits; bin/kfm --help where it names the programs.

The box does not exist yet: a value is set by the function the box will call; test that function. It takes a
key and a value, marks the value pending and does not write: one `_cfgSave` follows for all the fields of an OK. The message for a program that is not
found names the key and the settings file; 25b changes it to the menu item.

## 25b, in this order
1. `Options` in the bar, `Cmd` below 43 columns, the low screen's submenu `Dis~p~lay`; the group table.
2. The box from a group's rows, its own `Valid` with the message and the question, OK's messages. The F3 / F4 message of 25a names the
   menu item now, with its test.
3. README (Menu; the box in Settings), F1's `Good to know`.

The box draws all three types though only text is used now; the other two are tested with a group that only the test adds.

## Rules
- A field left as it was keeps the stored value byte for byte, also one the input line cannot show whole (`_cpDlg` does this).
- Known values are written with `_cfgEnc` and read back the same way; unknown lines raw. Never sourced, never `eval`ed.
- No fork on any new path. No fork and no new class at the start, also with a settings file that holds programs.
- Pure bash 5.1 to 5.3 on Linux, macOS, FreeBSD, Git-bash, MSYS2, Cygwin; `set -eu` clean; locals `__fvm_*`, globals `__FV_FM_*`.
- Do not change fv.menus, fv.dialogs, fv.views or fv.app: report a fault there with a small reproduction.
- About 200 lines of unit code a part; say so if one needs more than 260.
- Never commit, push, stash, checkout or reset. Other sessions may work in this tree. PLAN.md, the ledger and this card are not yours.

## Tests
One new file a part, with the next free number, about 25 assertions each, several checks per run of kfm, no sleeps. Every test sets
KFM_SETTINGS (fm_init does). Programs are small scripts in the fixture that record their arguments: never a real editor, never a window.

Tools: a second session that changes a panel or ends is a child `bin/kfm --fv-headless` with the same KFM_SETTINGS (one shell cannot run
two). One that sets a program (25a has no key for it) is a rewrite of the file by a hook, as 030 does it (with an `active=` line, or it does not count), or a child bash that sources
the unit and calls the setter. The `HK` hooks do not
run while a box is open: for that copy the driver of 031 (`STEPS`, with its `run CODE` and `snap`).

**25a**
- Set wins over the environment; empty: as before (018 unchanged). Shift+F4 uses the editor too.
- The split, rule by rule (§8.7, 1 to 4), with `$(...)` and `*` taken as text. A **run** of a program given as `X:\…\name` with a blank in the
  path, on Git-bash and on Cygwin.
- Not found, a relative path (with `/`, on the Windows runtimes with `\` too), an open quote in the file: the message at F3 and at F4, nothing started. F3 on a folder goes in all the same.
- Two sessions: A open, B sets the editor, A changes the order: B's editor stays, and A's order is in the file. B clears the editor: it stays empty.
- A failed write: the value holds after the next change; once a write has worked, B's later value is not undone.
- The file emptied, removed, without the key, cut after `right.sort=` or in the middle of `programs.editor=` while A is open: A's values and
  unknown lines are written at its next change.
- Three writes in a row give the same bytes, with unknown lines (one with `%`, one with a byte that is not UTF-8), a comment and CR LF in
  the first file. A comment and a line over 16384 bytes are gone, the others kept. 300 unknown lines after the known keys: after kfm's
  write every known key and `active=` are within the 256 lines.
- Root (`__FV_FM_UID` is the hook; see how 030 does it, and give the ownership test one too if it needs it): a program from a file that is
  not root's is not used and its line stays byte for byte after a write, also with a value set in the session; the panels' settings are used. No
  file yet: root's value is saved.

**25b**
- Cancel, Esc and Ctrl+C change nothing; OK with no change does not write the file.
- Not found at OK: No keeps the box open on that line, Yes stores it. An unchanged line with a missing program is not asked about.
- Two bad lines: the upper one first; Yes for it and No for the lower, then OK again: only the lower is asked about.
- A's box open while B changes the other field: after A's OK both changes are in the file.
- Off, read only, and root with a file that is not root's: OK says "this session only", F4 uses the value. A failed write is told at each OK.
- The box and the bar at 40x12 and 80x24: whole, hot letters distinct, `Right` visible; a resize while the box is open.
- 028 pins the bar's text and its hot letters, 029 the end of the key list, 031 every box at 40x12: extend them.

Break the code in at least six places a part and see a test fail each time; restore it.

Run only targeted files, at most two at a time, each with `</dev/null` and `timeout -k 30 N`: the new file, 001, 003, 005, 018, 030 (25b: also
028, 029, 031) on Git-bash; the new file, 001, 030 (25b: also 028) on Cygwin; the lints `kcl/tests '/001_'`, `/016_`, `/017_`; shellcheck as
.github/ci/shellcheck.sh does it, on the changed files. No background jobs. The full suite runs on CI (the supervisor starts it). At
the end `bash ktests/tools/strays.sh list --all`.

## Not in these stages
- A check box "do not wait". `start notepad++` on Git-bash is checked live by the supervisor, only on the owner's go; the README
  recommends it only after that.
- Programs per file type, an internal viewer or editor, colours, keys.
- docs/dev/fm/archives/PLAN.md also edits the menu and the key list: whichever comes second merges.

## Report (at most 40 lines)
What was built, what you decided where the card was open, test counts per runtime, the breakages tried, known limits, line count,
strays. Say plainly what is not done or not tested.
