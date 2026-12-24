# kfm stage 22: the screen (sizes, resize, ASCII, 16 colours, wide names)

Repo: C:\projects\kkbot\kbool (kcl is a submodule at kcl/). kfm is a pure-bash two-panel file manager; the unit is
kcl/fv.fm/fv.fm.sh. It is complete in function. This stage makes it behave on small screens, after a resize at any moment, in
ASCII mode and with 16 colours. Not a core stage: no change to what a file operation does.

## Read first
- kcl/docs/dev/fm/PLAN.md §8.5 and §12; kcl/fv.app/README.md on `cmResizeApp`; kcl/fv.views/README.md on Z order, `ChangeBounds`, `locate`,
  `execView`; kcl/fv.menus/README.md "Menus" (LIST format, submenus).
- kcl/fv.fm/fv.fm.sh: the header; fv.fm._appEvent, _appGetEvent, _appIdle, _kmap, _menu / _mlist / _mpanel, every function that makes a box
  (grep `SizeX\]:-0} __fvm_x`: _msg / _ask, the drive box, _hlist, the F7 / F5 / F6 box, the job's box, _errors, the conflict box, _keys), _title-like cuts
  (`_ctr`, the function at "that fit in M-1", REPLY=…), _colors.
- kcl/fv.fm/tests/: fm_testlib.sh, fm_navlib.sh, 002, 010, 014 (sizes 40x24, 24x24), 023 (40x24), 025 (its sizes), 028 (RSZ: how a resize is sent).

## What was seen (Git-bash, headless)
- 40x12: the F5 question loses its end: `Copy a very long file name that` and no `to:`. The F7 box is wider than the screen: no frame at the sides.
  F9 `Left` is 17 rows: it covers the bar and the key bar; on fewer rows items are cut off.
- F2 at any size shows a literal `\n`: `yet.\nF9`. 20x6: F7 and F1 cannot be used at all, but still take keys.
- ASCII mode (FV_ASCII=1): every `…` becomes `?`: `+=== ?hots80x24...`, a wrong hint for a cut.
- A box that is open during a resize stays where it was, partly or wholly off the screen.

## 1. The minimum size and the cover
- Everything works from **40 x 12** up: every box fits with its whole frame, all its lines that matter and all its buttons. A question never loses its verb or
  its end (`to:`, `?`): the NAME inside is cut instead, in its middle or from the left, by cells. Narrower is used where the box cannot shrink: fix the box.
- Below the minimum, or when an open box is larger than the screen after a resize, kfm shows a **cover**: a plain view over the whole
  application, above every box and the menu, with `The window is too small` / `NNxNN, needs NNxNN` centred, cut to what fits (it must not fail at 1x1).
- While the cover is up no key and no mouse event reaches anything below it (the danger is a blind Enter on a hidden `Delete?` or `Overwrite?`): only a resize, and,
  when no box and no job is open, F10 and Ctrl+C, which quit as F10 does. The keys are dropped, not kept for later. The end of input still ends kfm.
  One place decides this (fv.fm._appGetEvent or what you find better); not a check per box.
- A running job goes on under the cover, and its box and results are right when the window is large enough again. A question that comes up meanwhile waits.
- Large enough again: the cover goes, the screen is what it would have been, focus and cursor included.
- The same at the start in a small window. Existing tests below 40 x 12: 002 (20x6) changes to the cover; 010 (widths 36, 38) and 014 (24x24) test the painter and the cut
  itself: give them a way round (the minimum in two globals a test's hook can lower), do not weaken them.

## 2. Resize
- An open box is centred again after a resize (all of kfm's own boxes and the message boxes, nested ones too), text typed in it, the focused button, list position and history kept.
  One function for all, found through the desktop's / application's children, not one line per box.
- An open menu: a resize closes it, nothing chosen, kfm goes on. The quick search and the Ctrl+X prefix survive or end cleanly.
- The panels after a resize: the focused entry stays the focused entry and visible, top row sensible (no blank rows below when the list is longer), marks kept, the command
  line's cursor visible. Two resizes in a row before any key; 80x24 to 200x50 and back gives the first screen byte for byte.
- After `Ctrl+O`, F3 / F4 and a command the size may have changed: covered by fv.app; one check that the panels follow.

## 3. The menu on few rows
- When a menu's box does not fit above the key bar, build it shorter: first without the separators; if that is still too tall, with the four orders in a submenu
  `Order` and the reverse / folders / dot files in `Options` (Left, Right), and the selection commands in `Select` (File); find a split where every box fits at 40 x 12. All
  commands are reachable, hot letters distinct in each box. At 80x24 the menus stay exactly as today.
- fv.menus can do submenus; its `sub` items are in its README. Do not change fv.menus.

## 4. ASCII mode, 16 colours
- A cut is shown by `~` instead of `…` in ASCII mode, everywhere (titles, prompt, names, `Scanning…`: there `...`). One helper or one global set when the mode is known, not a test at each place;
  the mode can change with the screen (`fv.video` decides it in initVideo). No other non-ASCII character of kfm's own may reach the screen in that mode: check by a scan of every box.
- FV_COLORS=16: every pair of the panel (normal, focused, marked, marked and focused, folder, link, title active / not) differs from the others that must be told apart, and
  text is readable (not the same colour as its ground). A test on the palette's 16-colour form; change _colors only if something is wrong, and say what.

## 5. Wide names
- CJK, emoji, combining marks and bad bytes at each cut: panel rows, mini status, titles, prompt, questions, the job's box, the error list, the conflict box, the history list, the drive box,
  the command line's scroll. A cut never leaves half a wide character and never moves the frame: a table-driven test, name widths around the edge (exactly fits, one more, half a character).
  Most of it is right already (010, 023, 025): look for places without a test; do not repeat those that have one.

## Constraints
- Pure bash 5.1 to 5.3 on Linux, macOS, FreeBSD, Git-bash, MSYS2, Cygwin. set -eu clean; locals `__fvm_*`, globals `__FV_FM_*`; no fork on any new path; comments say what and why, not the history.
  Never `local -a x=("$v")`: declare first, assign after (the lint kcl/tests 017).
- No cost per key in the normal case beyond one integer test; nothing new is built at the start; 005 pins the eager classes.
- Do not change fv.menus, fv.views, fv.app, fv.dialogs or fv.msgbox. If something there is wrong, report it with a small reproduction and go on with the rest.
- About 200 lines of unit code; say so if it needs more than 320.
- Never commit, push, stash, checkout or reset. Do not touch files outside kcl/fv.fm and your scratch folder. Another session may work in this tree: leave its files and
  processes alone. Stop only programs you started.
- Not yours: PLAN.md, the ledger, this card. Yours: README of fv.fm (a short "Screen size, ASCII, colours" section; FV_ASCII and FV_COLORS; the menu section).

## Tests: kcl/fv.fm/tests/031_Screen.sh (LF; I set the executable bit)
At most about 45 assertions, several checks per run of kfm, no sleeps: the suite is close to its time limit on Windows CI.
- every box at 40x12: whole frame, all buttons, the question's end; F1, About and F2 (its two lines);
- the cover: start at 39x12, 40x11, 1x1; a resize below the minimum with a `Delete` question open, then Enter, y, Space, a click, then large again: the file is still there, the question still open;
  F10 quits only without a box; a copy job runs to its end under the cover;
- a resize with each kind of box open, and with the menu open; the byte-for-byte round trip;
- menus at 40x12: each command reachable (compare the set of commands with the one at 80x24);
- ASCII: no byte above 0x7e on the screen in any box; 16 colours; the wide-name table.
Run from C:/projects/kkbot/kbool, only targeted files, at most three at a time, in parallel with `&` and `wait` where they do not depend on each other:
  `timeout 900 bash ktests/ktests.sh kcl/fv.fm/tests fvfm '/0NN_' </dev/null` (the third word is a pattern);
  on Cygwin `MSYS_NO_PATHCONV=1 env PATH='C:\bin\cygwin64\bin' timeout 900 C:/bin/cygwin64/bin/bash.exe ktests/ktests.sh ...`.
At the end: 001, 002, 004, 005, 010, 014, 015, 016, 020, 023, 025, 028, 029, 031 on Git-bash; 001, 002, 028, 031 on Cygwin; the lints `kcl/tests '/001_'`, `'/016_'`, `'/017_'`;
shellcheck as .github/ci/shellcheck.sh does it, on the changed files only.
Break your own code in at least six places (cover's key filter, box centring, menu split, the ASCII cut, the question's cut, a wide cut) and see a test fail each time; restore it.
- Every command with `</dev/null` and a timeout. No python from stdin or -c, no `tail -f`, no `cat` without a file. No timing measurements on this laptop. Headless only, never a window or a real
  terminal session. End with `bash ktests/tools/strays.sh list --all`.

## Report (at most 40 lines)
What was built (functions, one line each), what you decided where the card was open, trouble in other units, test counts per runtime, the breakages tried, known limits, line count, strays.
Say plainly what is not done or not tested.
