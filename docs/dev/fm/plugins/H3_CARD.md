# H3 — the window of the places and commands (Alt+Down, Alt+H)

Plan: [PLAN.md](PLAN.md) §6.2 (the rows), §6.3 (the window), F15 (the menu). Where this card is more exact, the card counts.
Base: the commit of H2 on local main ([H2_CARD.md](H2_CARD.md)): `fv.fm._rcRows N ARRAY`, `fv.fm._goPlace N TEXT ENTRY` with its word in REPLY, `fv.fm._rcObj N`.

## Goal

Alt+Down in a panel opens the list of the places it has shown, newest first; Enter goes there, with the highlight on the entry it was left on. Alt+H opens the commands in the same window; Tab goes
from one list to the other. `TFmHist` goes. No plugin exists yet: the list of lists is written so that PA / P1 can put a plugin's own in front.

## The window

**`TFmRecent : TDialog`** (gray dialog colours as the other boxes; own `HandleEvent` only: `fv.fm._rbEvent`, in `__FV_FM_IMPL`), with one `TListBox` and its scroll bar. No buttons.
Not in the eager hint of the image.

**`fv.fm._rbox N TITLE EMPTY ROWS [NOTE]`** — the window over panel N. ROWS: an array of value, label, extra (as `_rcRows` gives them). rc 0: RESULT = the index of the chosen record; 1: nothing chosen; 3: Tab, the next list.

| what | how |
|---|---|
| place | under the title row of panel N's window, as wide as it, at least 38 cells; moved to the left where that does not fit the desktop. Works from 40 x 12 (`fv.fm._scr`) |
| height | the rows, 1 to 16, with the frame and NOTE's row; less where the desktop ends |
| title | `Places`, `Commands`; with typed text `Places: kbo` (too long: its end is shown) |
| a row | `fv.fm._nmid` of the label for places, `fv.fm._nm` for commands: control characters as in the panels |
| no rows | one line, `No places yet` / `No commands yet`; Enter closes, nothing chosen |
| NOTE | one more row under the list (a `TStaticText`), cut by `_nm`; `''`: none |
| resize | GrowMode 0, as every box of kfm |

**Keys in it** (handled before the list box gets the event):

| key | does |
|---|---|
| a character (kbChar: Space, UTF-8 too) | added to the text. **Only the rows whose label holds it stay**; case does not count (`${x,,}` on both sides, quoted: `*` and `[` are themselves), anywhere in the whole label, not in the cut one. A character that would leave no row is not taken |
| Backspace | the last character of the text away, the rows come back |
| Enter, a double click on a row | that row |
| Tab | the next list, the text is dropped |
| Esc, Ctrl+C, a click on the close mark | nothing chosen; also with a text typed |
| Up, Down, PgUp, PgDn, Home, End, wheel, click | the list box's own |
| Del | the row's record is forgotten, in the file too, no question; the next row gets the focus. No row left that holds the text: the text goes (added at the review: PLAN §1 has it, this card had left it out) |
| anything else (Alt+Down held down, Ins, F-keys) | taken, nothing |

After each change of the text the focus is on the first row, and only the box is drawn again. A double click: the second press must not reach the panel (`fv.fm._press`), a test like 044's.

## The lists

**`fv.fm._recents N WHAT`** — WHAT `places` or `cmds`: the list opened first; Tab: the other one, round. A `case` per list gives rows, title, note and what happens to the chosen one:

* **places**: `_rcRows N`; chosen: `_goPlace N VALUE EXTRA`. When that says `gone`, a question: `Remove NAME from the list?` (Yes / No, No is the default; `fv.msgbox`), Yes: the object's `Remove`, and `RCP[N]` / `RCE[N]`
  emptied when it was that place. `text` and `denied`: no question. REPLY must be read before anything else is called.
* **cmds**: the commands of the session; chosen: on the line by `_clSet`, `HI=-1` (as today), not run.

**The note** (H2 left it for this window): `fv.fm._rcWhy N` — REPLY = '' or one line on why the places are not kept, from the object's `reason` after its `List`: `none`, `toolong`: ''; `readonly` with read only settings (`CFGRO`): '' (the user asked for it); no file
(settings off): ''. Else `Not saved: ` and `the file is not a list of kfm` (`foreign`), `the file cannot be read`, `not a regular file`, `the file is read only`, `its folder cannot be made`, `the file cannot be written`.

**The commands** go from `fv.histlist` to a `TRecentList` with FILE `''` and `Max` 200: `__FV_FM_CH` (`''` until the first command; made, reset and deleted where `BK` is), **never a file** (FM-D19: a command may hold a password). `_run` adds, `_hist` (Alt+P / Alt+N) reads `Count` and `Get`,
its behaviour as today: `HI`, `HD`, the line's own text back after the newest. If the object cannot be made: no history, no message. `HLI`, `TFmHist`, `_hlist`, `_hPal`, `_hEvent` are removed with their table entries. F5's target line (`HLC`) stays on `fv.histlist`.
The calls keep the rules of H2's card: `local RESULT REPLY IFS __kk_return_silent=1`, output to /dev/null.

## Where it is called

* `_pAct`: `kbAltDown` → `fv.fm._recents N places` (also with text on the command line: Alt+Down is no key of the line; a quick search ends first, as for every other key). `kbAltUp`: not used.
* `_clRoute` `list` and `cmFmHist` → `_recents ACTIVE cmds`.
* The Command menu: `~P~laces shown before`, Alt+Down, `cmFmPlaces`, before `Command ~h~istory`. The box has one row more: both limits in `_mlist` go up by one (`>= 13` for the separator, `< 12` for the submenu; F15); 40 x 12 fits.
* No box, no job, no menu: nothing of this opens over one (as today with Alt+H).

## Documents

* `_klist`: `  Alt+Down                the places shown before: go to one` (Panels), Alt+H's line `the commands typed (Tab: the places)`; "Good to know": the places' files beside the bookmarks'. Rows stay ASCII, at most 70 cells.
* `fv.fm/README.md`: the keys, a section "Places and commands (Alt+Down, Alt+H)", the sentence "(nothing shows them yet)" goes, "Internals". In Windows Terminal Alt+Down may move between split panes: say that the menu has it too.
* `../bin/kfm` `--help`: one line for Alt+Down, after Ctrl+D's (kbool's repo: a file of its own commit).
* `docs/dev/fm/live/LIVE_FM.md`: the key's row in Part 4 and a Part 10 (open, search, Enter, Tab, a double click, a removed folder, 40 x 12, a restart); `../tools/termcheck`: Alt+Down in the `kfm` set. Written, **not run**.

## Tests

New `fv.fm/tests/048_Recent.sh` (048b.. if it takes longer than a minute on Git-bash) on `fm_steplib.sh`:

* Alt+Down opens over the active panel, left and right, at 80x24, 40x12 and 200x50 (the screen's rows); the rows of PLAN §6.2's table; Enter goes there with the entry focused; the same twice leads back.
* The search: `kbo`, a Space, Cyrillic in both cases, `*` and `[`; a character without a match is not taken; Backspace; Enter takes the filtered row's own record (not the index in the whole list).
* `gone`: the question, No keeps, Yes removes from the file and from the first row; `denied`: no question; a foreign file: its note, the file untouched after Yes.
* An empty list; Tab round; Esc, Ctrl+C, the close mark; Alt+Down held down; double click (one press reaches nothing); a resize while it is open.
* Names with LF, TAB, ESC, an invalid byte, 300 characters, a leading `-`, `%`, `$(x)`: shown as in the panels, gone to exactly.
* Commands: Alt+H, choose, Alt+P / Alt+N as 016 has them; 201 commands; **no file of the session holds a command's text** (grep over the settings' folder).
* Settings off, `/dev/null`, read only.
* The menu at 80x24, 40x12 and at 13, 14, 15 rows: every item reachable.

001, 016, 028, 029, 031, 046 and others that pin today's classes, texts or `HLI` are changed only for what this card changes; say which lines. Mutants, each killed by a named test: the search matches the cut label; the index of the filtered list used for the whole one; the question also for
`denied`; Yes without emptying `RCP`; Tab keeps the text; the commands' list with a file; the limits of the menu not moved; the entry not given to `_goPlace`; Enter on the empty line chooses.

## Rules

As in H2's card, and: files that may be touched are `fv.fm/fv.fm.sh`, `fv.fm/README.md`, `fv.fm/tests/`, `docs/dev/fm/live/LIVE_FM.md`, and in kbool `bin/kfm` and `tools/termcheck/`. Git-bash, Cygwin and MSYS2 are all usable; single test files, one after another; everything on every system runs in CI after the
review. In every script a temp folder is checked before a path is built from it: an empty `TMP` once overwrote a program of the owner's Git-bash (FM-N52).

## Done when

1. The tests above and the changed ones are green on Git-bash and Cygwin, with counts; ShellCheck as CI does it; `kcl/tests` lints 002, 016, 017.
2. The mutants are killed, with a table.
3. Times on Git-bash, median of 5: Alt+Down to the painted window with 1, 16 and 50 rows of long paths; a typed character with 50 rows. More than 150 ms or 50 ms: say where it goes. kfm's start and a move: as H2.
4. A report: changes with line numbers, counts, mutants, times, deviations and unclear points.
