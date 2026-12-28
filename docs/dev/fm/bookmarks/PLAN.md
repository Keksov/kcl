# Bookmarks in kfm (Ctrl+D), and `TBookmarks`, the class under them

Status: **revision 3, 2026-12-27, after critic's round 1 (§10); answered by the owner (§8); all stages, B0 to B5, done 2026-12-28 (critics: §11 to §14). Live check, [../live/LIVE_FM.md](../live/LIVE_FM.md) Part 8: done by a script the same day, [../live/RESULTS_2026-12-28.md](../live/RESULTS_2026-12-28.md).**
The owner's request (2026-12-27): bookmarks as in Total Commander by Ctrl+D, made as a service class that plugins can use later: a plugin
saves its own set and shows a menu with it. A place is written as in [../plugins/PLAN.md §4](../plugins/PLAN.md) (the owner, the same day:
the same in the bookmarks and in the history by Alt+Down).

## 1. What the user gets

| action | key | result |
|---|---|---|
| open the menu | Ctrl+D; F9, Command, Bookmarks | a menu over the active panel: the bookmarks, submenus, separators, then `Add this place...` and `Edit the list...` |
| go to a place | its letter, or the arrows and Enter, or a click | the active panel goes there; the text on the command line stays |
| add the present place | Ins in the menu, or its item | a box: title, letter, place, the submenu it goes into |
| change the list | F4 in the menu, or its item | a box: edit, new, delete, up, down |
| a folder that is gone | | kfm's present message `Cannot read folder ...`; the panel stays, the bookmark too |

Today Ctrl+D is taken and dropped in a panel (`fv.fm._pAct`), so nothing loses its key.

## 2. Facts

Read in the code, or measured headless on Git-bash on the laptop, 2026-12-27. "C" = found by the critic, "C+" = found by the critic and
repeated by the supervisor. No other runtime was tried.

| # | fact | consequence |
|---|---|---|
| F1 | `TMenuPopup` gives separators, hot letters, keys of items (Ins: probed) and the mouse. Made with 15 items in 8 ms, with 60 in 27 ms | no new kind of view; the menu is made at each Ctrl+D |
| F2 | It does not scroll: 60 items on 80x24 put its first row at -40 | pages (§5) |
| F3 | A `~` in an item's text always marks a hot letter and is not drawn: `PROGRA~1` gets the letter `1` and loses its `~`. C: `x~~y` draws `xy` | stage B0 |
| F4 | F10 does nothing in an open popup. Ctrl+C neither, but C+: kfm turns it into Esc while a box is open (`fv.fm._appGetEvent`) | §5 |
| F5 | kfm's settings file is written whole at each change of a panel, and a kfm before stage 25a drops the lines it does not know | bookmarks get a file of their own |
| F6 | `TIniFile` trims values, strips quotes and replaces a symlink by a file | not used: folder names may begin or end with a blank, and people link their dotfiles |
| F7 | At 40x12 the Command menu has 8 items and fills all 10 rows | one more item needs a submenu there |
| F8 | kfm has no plugins yet; their contract is a draft, [../plugins/PLAN.md](../plugins/PLAN.md) | §4 uses two things of it: the text of a place and the plugin's name |
| F9 | C: a submenu of fv.menus is a plain `TMenuBox` made inside: it cannot be paged, and the caller does not see its keys. A popup inserted by the caller stays on the screen while another one runs over it; with the event source wrapped, letters, Right / Left, Esc and F10 worked on two levels, and the screen was clean after each (probed by the supervisor) | each level is a popup of its own (§5) |
| F10 | C: an item with an empty text, or a box wider than the screen, breaks the menu (rc 2; a negative x). The room for a text is the screen's width - 7 | §5 |
| F11 | C: `mapfile` on a folder answers rc 0 with no lines; `mv -f` replaces a read-only file, cuts a hard link, and moves the file **into** a target that is a folder, rc 0 | §6 |
| F12 | C: `TInputLine` gives a TAB, or a byte that is not UTF-8, back changed | an unchanged field keeps the stored bytes |
| F13 | A public field is set by `marks.noun = 'server'`, with blanks (C+). C: a `func` that fails and does not set RESULT leaves the caller's old one | §3 |

## 3. The class

Unit `kcl/fv.bookmarks`, class `TBookmarks`. It knows nothing of kfm. A list is a flat row of records:

| kind | fields |
|---|---|
| `item` | title, letter (may be empty), value |
| `sub` | title, letter; the records up to its `end` are inside, 8 levels at most |
| `end`, `line` | none; `line` is a separator |

The **value** is text that the class never looks into, runs or expands: for kfm a place (§4), for another owner anything it can put into
one text. INDEX is a record's position in this row, from 0, `end` counted too.

```bash
kk.uses fv.bookmarks

TBookmarks.new marks "$dir/servers"              # the file; '' = this session only
marks.noun = 'server'                            # the menu says "Add this server..."

if marks.Execute "$FV_DESKTOP" "$x" "$y" 'me@host:/srv' 'host'; then
    connect "$RESULT"                            # the chosen bookmark's value
fi
marks.delete
```

| member (names provisional) | does |
|---|---|
| `Create FILE [readonly]` | nothing is read yet |
| `Execute OWNER X Y [VALUE TITLE]` | reads the file, shows the menu, does adding and editing itself. rc 0 and `RESULT` = the value; rc 1 and `RESULT` empty: nothing chosen; rc 2: a malformed call, or a subshell. Without `VALUE TITLE` there is no `Add this ...` |
| `Load` | the file into memory, what was in memory is gone; rc 1: `reason`. A failed one (`unreadable`, `notfile`, `foreign`, or `missing` after a list was seen there) leaves memory as it was |
| `Save [force]` | memory into the file (§6); rc 1: `reason` |
| `Add VALUE TITLE [LETTER [SUB]]` | at the end of the top level, or of the submenu with the INDEX `SUB`; then `Save` |
| `Insert INDEX KIND [TITLE [LETTER [VALUE]]]`, `Change INDEX TITLE LETTER VALUE`, `Remove INDEX`, `Move INDEX -1\|1` | change memory only; the caller ends with `Save`. A `sub` is inserted with its `end`, removed and moved with all it holds |
| `List ARRAY` | four elements a record: kind, title, letter, value; `RESULT` = the number of records |
| `reason` (field) | one word: `none missing changed readonly notfile unreadable foreign toolong full folder write` |
| `dirty` (field) | 1: memory holds a change that is not in the file |

`Move` steps over one neighbour: over an `item` or a `line`; over a `sub` line it leaves or enters that submenu, over an `end` likewise, so a
bookmark goes through the whole list by one key. A `sub` moves as a block and does the same; a step that would pass 8 levels is refused.

The arrays belong to the instance, are freed by its destructor and refused as the target of `List`, as are the reserved names (kcl README §1). Every
`func` sets RESULT in all cases.

## 4. Places and plugins

**The value of kfm's bookmark is a place as text**, by the rules of [../plugins/PLAN.md §4](../plugins/PLAN.md), the same as in the history:
a folder is its path as the panel has it (`/work`, `C:/work`, `//host/share`), a plugin's place is `NAME:DATA` (`sftp:me@host:/srv`), without a password or a key.

* kfm stores what `fv.fm._place N` gives and goes there by `fv.fm._goPlace N TEXT` (names provisional). The history comes after ledger FM-N24, so
  B4 is first and makes the two functions, over `D[N]` and `_go`; the plugins are added by P2 of that plan.
* **Never `D[N]` itself** for a bookmark: in a plugin's panel it will be `/dev/null/NAME`.
* `_goPlace` takes an absolute path only (the test of `_cfgOpen`: `/...`, on the Windows runtimes `X:/...` too). Anything else (`foo` typed in the box,
  `C:/x` on Linux, `sftp:...` before P2) is a message that names it; the bookmark stays.
* So Ctrl+D holds folders and plugins' places in one list (BM-D1), and the plugin does nothing for it.
* **A list of its own** is for what is not a place, SQL queries for example: the plugin makes a `TBookmarks` with a file of its own and shows it by
  its own key. `fv.fm.bookmarkFile NAME` → `RESULT` gives the file; NAME is the plugin's (`[a-z][a-z0-9]+`).

## 5. The menu

* **Levels**: each is a `TMenuPopup` made from its records and inserted by the class; the one it was opened from stays on the screen beside it (F9). A
  submenu opens by Enter, its letter, a click or Right; Left and Esc close one level; F10, a click outside all levels and a resize close
  everything, nothing chosen. Ctrl+C is Esc here, as in kfm's boxes. Ctrl+D does nothing: held down it must not walk into submenus. The second press of a double click
  is dropped when the first one has opened a submenu or turned a page.
* **How**: for the run of a popup, and only for that, the class puts its own function before the event source (`__FV_VW_GETEVENT`) and puts the old one back
  after it, on every way out. It turns the keys above into Enter or Esc and remembers "close all". While one of the class's boxes is open the old source is in place.
* **An item's text** is a column of the letter, then the title: `~k~  kbool`. So a letter need not be in the title, and a cut title loses none.
  Titles are cut in the middle to the screen's width - 10 cells; control characters are shown as `?`. An empty title: the value is shown;
  a `sub` without one: `(no name)`. An item without a value is not in the menu, only in the edit box. Submenus have `>` at the right.
* **Letters**: one character, not a blank, a control character or `~`; compared folded. Stored, never given out anew when the list changes. Adding offers the
  first letter or digit of the title that is free on that level. A letter that the level has already: the box says so. In a file edited by hand the first one counts.
  A letter works on every page of its level: the class compares it itself, by `fv.views.hotKeyIs` in its two passes (typed, then base), so it works under another layout as
  in all fv menus.
* **`Add this ...` and `Edit the list...`** stand below a separator on the first page of the first level only. They have keys, Ins and F4, and no letters, so they never meet
  the user's.
* **Pages**: a level that is higher than the owner gets pages, with the items `More...` (PgDn) at the end and `Back...` (PgUp) at the top; a page takes the place of the one
  before. At 40x12 the first page has room for 4 bookmarks, the next ones for 6.
* A separator at the top or the end of a page, or beside another one, is not shown, so the first highlight is always on an item. An empty list has the two fixed items only.
* **Place**: X Y is the wished corner; the popup moves so that it fits; the least screen is 40x12.
* In kfm: while a box, a question or a job is open Ctrl+D does nothing; a quick search ends first.

## 6. The file

Beside kfm's settings, named after that file as the history's files are: `~/.config/kfm/settings.bookmarks`, a plugin's own
list `settings.bookmarks.NAME`. Settings turned off (`KFM_SETTINGS=` empty, or headless without it), or a settings file that exists and is not a regular
one (`/dev/null`): bookmarks for this session only. Read only for kfm (`CFGRO`: root with another user's HOME): `readonly`.

```
# kbool bookmarks 1
sub=Projects
letter=p
item=kbool
letter=k
value=/c/projects/kkbot/kbool
end=
line=
item=Temp
letter=t
value=/tmp
```

**Data**: never sourced, never `eval`ed. `%`, TAB, LF, CR and a `#` at the beginning of a value are written `%25 %09 %0A %0D %23`, as in the history's files: one encoder for
both, so a place is the same bytes in both. Everything is read and compared in the C locale (guarded for a readonly `LC_ALL`).

**States.** A read tells them apart, never by an empty result alone:

| state | when | the list | may be written |
|---|---|---|---|
| `missing` | nothing there, or an empty file where this session has seen a list | empty; when this session has seen a list there that was not empty: memory stays | yes; in the second case only after a question |
| ok | a regular file whose first line is `# kbool bookmarks 1` (a BOM before it and CR LF ends are taken), or an empty file where no list was seen | read | yes |
| `foreign` | another first line, or a NUL byte in the file | memory stays (at first: empty) | no |
| `toolong` | more than 4000 lines, or a line over 16384 bytes | what was read | no; when the file is good or gone later: `changed` / `missing`, and that part never goes over a list, also not with `force` |
| `notfile`, `unreadable` | a folder, a FIFO (never opened), no permission, a read that broke off (a part locked by another program: bash's `mapfile` says rc 0 then, `read` does not) | memory stays (at first: empty) | no |

In a state that may not be written the menu opens all the same, and changing says why it cannot be kept. **The limit for the user** is lower, 500 records: an
`Add` or `Insert` past it is refused with `full`, so a list never locks itself.

**Lines the class does not know** are kept byte for byte (CRs at the end are dropped):

* `KEY=...` right after a record's own lines (also a second `letter=`): belongs to that record and is written after it. Right after the first line of the file:
  belongs to the file, stays there and never goes with a record (a later version's settings);
* everything else (a comment, a blank line, a line without `=`): belongs to the next record, `end` too, and is written before it; after the last record: the tail of the
  file. When a record is deleted its comments go with it;
* an `end=` without a `sub=` is dropped; a missing one is added at the end of the file. A `letter=` that §5 does not allow counts as none.

**Writing**

1. Refused as `readonly`: `Create`'s flag; a file without `-w`; as root, a file, or for a new one its folder, that root does not own (`-O`; the rule of 25a).
2. **Compared**: the file is read again; its raw lines differ from those of the last `Load` or `Save`: `changed`, nothing is written. Not times: lines.
3. **A symlink** is followed step by step by `readlink -n` (no `-f`: not on every system; without `-n` the BSDs differ for a target that ends in LF), a relative target from the link's folder, 40 steps at most. The real file is
   replaced, the link stays. A link to nothing: the file is made there when its folder exists, else `folder`.
4. The folder is made (700) when it is missing, but not a link's target folder. A folder that cannot be written: `folder`, also when the file itself could be.
5. A new file beside the real one, its name `.bookmarks.tmp.PID.RANDOM` (never a plugin's list; not made of the file's name, which may be as long as a name can be), made with noclobber and umask 077; over an old file `cp -p` comes first and
   gives mode and owner. The text is written and **read back and compared**; then `mv -f`, only while the target is still a regular file or missing. On every
   failure the new file is removed: `write`.

Forks are fine here: it happens only when the user changes the list. No lock: of two writes in the same instant one can be lost. A hard link is cut. Both go into the README.

**Changes that are not in the file** (`dirty`): a write that failed, a session without a file, `changed`. While it is 1 `Execute` does **not** read the file, so nothing the user did
is lost while kfm runs; the next `Save` that works writes all of it and clears it. In the boxes:

* `Add`: not dirty: `Load`, add, `Save`; so two sessions that each add keep both. Dirty: add to memory, `Save`. With `SUB`, when the file is not the one the
  caller's list came from: `changed`, nothing is added (an INDEX of an old list); with `dirty` 0 there is nothing of one's own to write, so the box only shows the new list.
* `changed`: a question, `Another session has changed the list.` [Write mine] (`Save force`) [Take the other one] (`Load`) [Cancel] (stays dirty).
* another reason: a message with it, and that the change holds for this session only. Told at each change.

## 7. The boxes

An unchanged field keeps the stored bytes (F12). Both fit 40x12 (10 rows, frame included).

**Add / Edit one**: input lines Title, Letter, and the value under a label with the noun; for `Add` also the submenu, a button that opens a list of them, indented, by INDEX (titles may repeat).
[OK], [Cancel]. OK refuses an empty value and a letter that is not allowed, and asks about a letter used twice on that level. The same value twice: a line in the box says so.

**The list**: a list viewer of all records, submenus indented, `line` as `-----`, `end` not shown, 4 rows at least; below it two rows of buttons: Edit, New, Delete / Up, Down, OK, Cancel. In the
list Enter edits, Ins is New, Del is Delete, Ctrl+Up / Ctrl+Down move. New asks for bookmark, submenu or separator and puts it after the highlighted row. Deleting a submenu that is not
empty asks, with the number of its bookmarks. **Nothing is saved before OK**: the box works on memory, OK is `Save`; Cancel or Esc after a change asks, then the list is as it was
when the box opened (also when it was dirty).

## 8. Owner decisions (2026-12-27: all as recommended)

| # | decision | not chosen |
|---|---|---|
| BM-D1 | **Places of plugins** (`sftp:me@host:/srv`) stand in kfm's Ctrl+D menu together with the folders; a plugin's own list is for what is not a place | only in a menu of the plugin's own |
| BM-D2 | **A bookmark in kfm** is one place; the file's format leaves room for more | also a pair of folders for both panels, or a command |
| BM-D3 | **The list is changed** in a box in kfm (B3) | the file opened in the F4 editor |
| BM-D4 | **When**: the class now (B0–B3, B5), Ctrl+D in kfm (B4) after 25b | all of it before 25a |

## 9. Stages

As [../PLAN.md §11](../PLAN.md): one concern each, own tests, CI, a critic after the core ones.

| stage | content | lines | core |
|---|---|---|---|
| **B0** | fv.menus: `~~` in a text is a literal `~`, pairs taken from the left (`~P~~~1` draws `P~1`, the `~` hot with the P), in `_pat1` (items, Params, the status line) and `_mmaps` (hot letters). Only texts that hold `~~` change; none in fv.* does. fv.dialogs reads `~` with its own code and stays. README, CHANGELOG. **Done 2026-12-27**, green on CI | 30 | — |
| **B1** | `fv.bookmarks`: the records, all members but `Execute`, the file (§3, §6); the unit's README, its row in kcl/tests' list of units. **Done 2026-12-27**, green on CI | 280 | yes |
| **B2a** | `Execute`: levels, pages, letters, closing (§5); an own cut by cells (kfm's is in fv.fm). **Done 2026-12-27**, green on CI | 220 | yes |
| **B2b** | the box for one bookmark, `Add`, the messages and questions of §6. **Done 2026-12-27**, critic: §13 | 180 | — |
| **B3** | the box of the list (§7). **Done 2026-12-27**, critic: §13 | 250 | — |
| **B5** | a small second client in `fv.bookmarks/examples`, values that are not places: the test that the class does not depend on kfm (`examples/queries.sh`). **Done 2026-12-28** | 60 | — |
| **B4** | **after stage 25b.** kfm: `_place` and `_goPlace` for folders, Ctrl+D, the menu item (F7: the four `Insert ...` items into a submenu on low screens), `fv.fm.bookmarkFile`, F1, README, `--help`, termcheck and live items. The unit is loaded at the first Ctrl+D, its stderr off the screen, a failure is a message. A double click on a bookmark: its second press comes to the panel as a double one, which is Enter there (and runs a program); B4 drops it. **Done 2026-12-28**, critic: §14 | 120 | — |

Order: B0 → B1 → B2a → B2b → B3 → B5; B4 after 25b (BM-D4). Only B4 touches fv.fm: `_pAct`, `_mlist`, `_mcmd` and `_klist`, which stage 25b and the archives' K stages change
too. The history (H1–H3) needs the same encoder, a file written beside and renamed, and the submenu of F7: whichever is built second takes them from the first.

**Tests that must fail on a mutant**

* B1: a value with `$(...)`, `~`, TAB, `%09`, a leading `#`, blanks at both ends, LF, a byte that is not UTF-8. Each row of the states' table, the file byte for byte the same after a refused `Save`.
  A change by a second process between `Load` and `Save`; both of two `Add`s kept. A write that fails (a hook for the write and for `mv`; a read-only folder where the system
  has one), then a good one: nothing lost, no new file left behind. A link, a chain, a relative one, one to nothing, a loop (skipped where links cannot be made). Mode kept. Root by a hook, as 030
  does. Unknown lines, comments, CR LF, BOM: three writes give the same bytes. 500 records and one more.
* B2a: 0, 1, 60 and 500 records on 80x24 and 40x12, the highlight always on the screen; a letter on another page; two levels closed by each way of §5; a resize; after each run the screen is a full
  repaint's, `__FV_VW_GETEVENT` is the old one, no instance is left. `PROGRA~1` drawn whole.
* B3: Cancel after each kind of change; `Move` through a list with two levels and back gives the same bytes.
* B4: kfm's start with no new fork, no unit and no file more before the first Ctrl+D; every test sets KFM_SETTINGS.

**Defaults (the owner may change any)**

* `Add` offers the last part of the folder's path as the title; for `/` or the root of a drive the path itself; for a plugin's place its `Title`.
* Paths are stored as the panel shows them (links not resolved). Git-bash and Cygwin name one folder differently (`/c/x`, `/cygdrive/c/x`), so a list shared by both works only for paths written `C:/x`.
* No `$HOME` or `%VAR%` in a folder: a value is taken as it stands.
* Later: a second key that adds without the menu; import of Total Commander's `[DirMenu]` from `wincmd.ini`.

## 10. Critic's round 1 (2026-12-27, read only, Git-bash)

Verdict on revision 2: every stage but B5 to be fixed first. All eight S1 findings are taken over: a failed write undone by the next opening, `Remove` / `Move` by an index of an old list, an
unreadable file taken for an empty one, the line limit that locked the list, owner / mode / folder at the rename, symlinks without a method, lines without an owner, fields the input line changes. The S2 findings too, some
in another way: levels as popups of the class's own in place of fv.menus' submenus (so they page, and close by F10), the letter in a column, Ins and F4 for the fixed items in place of
letters. Repeated by the supervisor: the wrapped event source over two levels, Ins as an item's key, `noun = `, Ctrl+C in kfm (read). Revision 3 has not been before a critic. Not checked by anyone: any runtime but Git-bash, real symlinks, root, two
processes at once, the mouse on two levels.

## 11. Critic's round on B1's code (2026-12-27, Git-bash and Cygwin)

Verdict: fix first. All findings are taken over, each with a test:

* S1: a read that breaks off (a real lock on Windows) counted as an empty list, and "Write mine" then wiped the file. Now `unreadable`; repeated by the supervisor with a real lock.
* S2: no way out of `toolong` but a new session, also when the file was good again; a file cut to 0 bytes loaded as an empty list; five rules without a test.
* S3: `List` into another instance's arrays or `LC_ALL`; other letters under a readonly UTF-8 `LC_ALL`; allexport; file names over about 230 bytes; more than one CR at a line's end;
  limits missing in the README (ACL and Hidden on Git-bash, no fsync, a loop of links).

CI then found one more on macOS and FreeBSD: a link's target that ends in LF. Not checked: real root.

## 12. Critic's round on B2a (2026-12-27, Git-bash and Cygwin, headless)

No S1. 164 walks over random lists and 160 runs of random events found no wrong value and nothing left behind.

* S2, both closed: a double click on a submenu or on `More...` chose what came up under the pointer; a click where a submenu lies over its parent had no test.
* S3, closed: Ctrl+D as Right, more format characters shown as `?`, the README on clicks on lower levels, on Down at the last row, on a window as OWNER.
* Left as it is: two slow clicks in the place of `More...` take the bookmark that is there now; the wheel does nothing; a page may be narrower than the one before.
* Not checked: a real terminal, mouse and keyboard layouts (with B4, in kfm).

## 13. Critic's round on B2b and B3, the boxes (2026-12-27, Git-bash and Cygwin, headless)

Verdict: fix first. 196 random walks against a tree model and 40 runs of random events found no difference in the list, the file or the screen.

* S1, closed: the second press of a double click on `Edit the list...` went to the box that had just opened; on some places it was `[Delete]`,
  and OK then wrote the file without a bookmark nobody had chosen. A box now takes such a press only after a single one of its own. That also closes the
  double click on `[Delete]` that deleted two records; quick clicks on `[Up]` and `[Down]` still count each.
* S2, all closed, each with a test:
  * plain letters were the buttons' keys in the list: typing `dark` deleted a record and saved. Only Alt+letter now;
  * a list that this session had never shown could be replaced behind the words "Another session has changed the list". Other words now, and both texts say what `[Write mine]` drops;
  * the file was gone, the box showed the whole list, and OK said and wrote nothing. It asks now;
  * the program's own change of a letter or a value only was not noticed;
  * "the list changes while the question of Del is open" had no test.
* S3, closed: Del on a record that is out of sight only shows it; after a click on `[Up]` or `[Down]` the arrow keys are the list's; a file that is no list or too long
  is said before the box opens; README on TAB and LF in a changed field and on one instance opened twice.
* Left as it is: a double click below the last row edits the last record (so does fv's list); the letter of a bookmark without a value counts as used, for the box shows that bookmark;
  a move to a level that has the letter says nothing.
* Not checked: a real terminal, mouse and keyboard; real root; kfm as the caller (B4).

## 14. Critic's round on B4, Ctrl+D in kfm (2026-12-27, Git-bash, headless)

Verdict: fix first. No S2.

* S1, closed: with a folder that loads longer than 0.44 s the clicks wait and are read late, so fv.drivers takes the second for a single one and the third for a
  double one, and that ran the program under the pointer (reproduced with 8000 files).
* S3, closed: the message "The bookmarks cannot be opened" had no guard; a bookmark to the panel's own folder that is gone said nothing; `_goPlace`'s rc 1 had no test;
  the names of the file in F1 and `--help`; README on `_place`, `_goPlace` and `bookmarkFile`.
* **The owner's decision (2026-12-27): the second press of a double click is closed for all of kfm's windows**, not for the bookmarks only. A double click on the Ok of F2's
  message or on `Swap panels` in the menu did the same before B4. The rule is `fv.fm._press`: a second or third press counts only in the window that got the first one. The time that kfm
  was busy does not count, but such a press is only dropped, never made a double one: that could run a program by two slow clicks.
* Found on the way, closed: a press read while a short count runs (`_jquiet`) went round the rule to the next box.
* Found by the stage in the class, closed: with an application's name that begins with `__fv` the box of the list was empty, and Del deleted a record nobody saw.
* A real terminal, mouse and keyboard: checked on 2026-12-28 in WT, conhost and mintty (RESULTS_2026-12-28). Not checked: real root.
