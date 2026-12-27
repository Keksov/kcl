# Bookmarks in kfm (Ctrl+D), and `TBookmarks`, the class under them

Status: **revision 2, answered by the owner 2026-12-27 (§8); no code yet; next: a critic's round on this design, then stage B0.** Revision 2: a place is written as in [../plugins/PLAN.md §4](../plugins/PLAN.md) (the owner, 2026-12-27:
the same in the bookmarks and in the history by Alt+Down). The owner's request (2026-12-27): bookmarks as in Total Commander by Ctrl+D, made as a
service class that plugins can use later: a plugin saves its own set and shows a menu with it.

## 1. What the user gets

| action | key | result |
|---|---|---|
| open the menu | Ctrl+D; F9, Command, Bookmarks | a menu over the active panel: the bookmarks, submenus, separators, then `Add this place...` and `Edit the list...` |
| go to a place | its letter, or the arrows and Enter, or a click | the active panel goes there; the text on the command line stays |
| add the present place | the menu's `Add this place...` | a box: title (the folder's name, or the plugin's `Title`), letter, place, the submenu it goes into |
| change the list | the menu's `Edit the list...` | a box: edit, delete, move up / down, new submenu, separator |
| a folder that is gone | | kfm's present message `Cannot read folder ...`; the panel stays, the bookmark too |

Today Ctrl+D is taken and dropped in a panel (`fv.fm._pAct`), so nothing loses its key.

## 2. Facts

Read in the code, or measured on Git-bash on the laptop, 2026-12-27 (one run of a headless probe).

| # | fact | consequence |
|---|---|---|
| F1 | `TMenuPopup` gives submenus, separators, hot letters and the mouse. Made with 15 items in 8 ms, with 60 in 27 ms | no new kind of view; the menu is made at each Ctrl+D |
| F2 | It does not scroll: 60 items on 80x24 put its first row at -40, so the highlighted first item is not on the screen | long lists are split by us (§5) |
| F3 | A `~` in an item's text always marks a hot letter and is not drawn: `PROGRA~1` gets the letter `1` and loses its `~` | fv.menus needs a way to draw a `~` (stage B0) |
| F4 | Its Execute gives back the chosen command only; Ctrl+C, F10, Ins, Del and F4 do nothing in it | add and edit are items of the menu; closing by Ctrl+C is ours to add |
| F5 | kfm's settings file is written whole at each change of a panel, and a kfm before stage 25a drops the lines it does not know | bookmarks get a file of their own |
| F6 | `TIniFile` trims values, strips quotes and replaces a symlink by a file | not used: folder names may begin or end with a blank, and people link their dotfiles |
| F7 | At 40x12 the Command menu has 8 items and fills all 10 rows | one more item needs a submenu there |
| F8 | kfm has no plugins yet; their contract is a draft, [../plugins/PLAN.md](../plugins/PLAN.md) | §4 uses two things of it: the text of a place and the plugin's name |

## 3. The class

Unit `kcl/fv.bookmarks`, class `TBookmarks`. It knows nothing of kfm: it needs an fv application and a
file. A bookmark is a **title**, a **letter** (may be empty) and a **value**. The value is text that the
class never looks into, runs or expands: for kfm a place (§4), for another owner anything it can put into
one line of text.

```bash
kk.uses fv.bookmarks

TBookmarks.new marks "$dir/servers"              # the file; '' = this session only
marks.noun='server'                              # the menu says "Add this server..."

if marks.Execute "$FV_DESKTOP" "$x" "$y" 'me@host:/srv' 'host'; then
    connect "$RESULT"                            # the chosen bookmark's value
fi
marks.delete
```

| member (names provisional) | does |
|---|---|
| `Create FILE [readonly]` | nothing is read yet |
| `Execute OWNER X Y [VALUE [TITLE]]` | reads the file, shows the menu, does adding and editing itself. rc 0 and `RESULT` = the value; rc 1: nothing chosen. `VALUE` / `TITLE` are what `Add this ...` offers; without them the item is not there |
| `Add VALUE TITLE [LETTER [SUBMENU]]`, `Remove INDEX`, `Move INDEX STEP` | change the list and save it; for scripts, and used by the boxes |
| `List ARRAY` | titles and values into an array of the caller |
| `Load`, `Save` | rc says whether it worked; `Execute` and the changes call them |

So a plugin needs a file name and one call. It gets the same boxes as kfm, and its own list.

## 4. Places and plugins

**The value of kfm's bookmark is a place as text**, by the rules of [../plugins/PLAN.md §4](../plugins/PLAN.md), the same as in the history:
a folder is its path as the panel has it (`/work`, `C:/work`, `//host/share`), a plugin's place is `NAME:DATA` (`sftp:me@host:/srv`), without a password or a key.

* kfm stores what `fv.fm._place N` gives and goes there by `fv.fm._goPlace N TEXT` (names provisional). Stage H2 of that plan makes both
  for folders, P2 adds the plugins. The history comes after ledger FM-N24, so B4 is
  first and makes the two functions, over `D[N]` and `_go`.
* **Never `D[N]` itself**: in a plugin's panel it is `/dev/null/NAME`, a path that does not exist.
* So Ctrl+D holds folders and plugins' places in one list, and the plugin does nothing for it. A place whose plugin
  is not there or cannot open: a message, the bookmark stays.
* **A list of its own** is for what is not a place, SQL queries for example: the plugin makes a `TBookmarks` with a file of its own and shows it by
  its own key. `fv.fm.bookmarkFile NAME` → `RESULT` gives the file; NAME is the plugin's (`[a-z][a-z0-9]+`).

## 5. The menu

* **Letters**: the user's own, one per bookmark. Adding offers the first letter of the title that is
  still free on that level. It is stored, so it does not change when the list does. The same letter twice on a
  level: the box says so; in a file edited by hand the first one counts.
* **Letters under another keyboard layout** work as in every fv menu (fv.menus' hot letters).
* **Long lists** (F2): a level shows what fits, the rest goes into a last item `More...`, a submenu, again and
  again if need be. A long title is cut in its middle to the screen's width.
* **Closing**: Esc, Ctrl+C, F10, a click outside.
* **Place**: under the active panel's title, moved so that it fits; the least screen is 40x12.
* While a box, a question or a job is open Ctrl+D does nothing. A quick search ends first.

## 6. The file

Beside kfm's settings, named after that file as the history's files are: `~/.config/kfm/settings.bookmarks`, a plugin's own
list `settings.bookmarks.NAME`. So two settings files in one folder do not share bookmarks. Settings
turned off (`KFM_SETTINGS=` empty, or headless without it): bookmarks for this session only, so no test
touches the user's file. As root with another user's HOME: read only, as the settings.

```
# bookmarks of kfm: one key=value per line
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

* **Data**: never sourced, never `eval`ed. `%`, TAB, LF, CR and a `#` at the beginning are written `%25 %09 %0A %0D %23`, as in
  the history's files: one encoder for both, so a place is the same bytes in both.
* **Read** at each opening of the menu, so what another kfm stored is there at once. 1000 lines at most; more: the
  list is shown cut, a message says so, and nothing is written over the file.
* **Written** as a new file beside the real one (a symlink is followed), then renamed over it: a reader
  never sees half a file, a full disk leaves the old one. Forks are fine here: it happens only when the user
  changes the list. The mode is kept.
* **Two sessions**: a change is made on the list read right before it, not on the one in memory: two kfm that each
  add a bookmark both keep it. In the edit box: the file has changed since it opened, so it asks
  whether to write over. No lock: of two writes in the same instant one can be lost.
* **Lines not known** (a newer version's) after an `item=` stay with that item; comments are kept in front of the
  item they stand before. A `sub=` without its `end=` is closed at the end of the file.
* **A write that fails** is told each time; the change then holds for this session.

## 7. Stages

As [../PLAN.md §11](../PLAN.md): one concern each, own tests, CI, a critic after the core ones.

| stage | content | lines | core |
|---|---|---|---|
| **B0** | fv.menus: a literal `~` in an item's text (F3), the width, the drawing, the hot letters; nothing changes for the texts of today | 30 | — |
| **B1** | `fv.bookmarks`: the model and the file: read, write, two sessions, broken and foreign files, no screen | 220 | yes |
| **B2** | `Execute`: the menu, `More...`, letters, closing; the box `Add` | 220 | — |
| **B3** | the box `Edit the list` | 250 | — |
| **B4** | **after stage 25b.** kfm: `_place` and `_goPlace` for folders, Ctrl+D, the menu item (F7: the four `Insert ...` items into a submenu on low screens), `fv.fm.bookmarkFile`, F1, README, `--help` | 80 | — |
| **B5** | a small second client in `fv.bookmarks/examples`, with values that are not folders: the test that the class does not depend on kfm; README of the unit; termcheck item and live list for Ctrl+D | 60 | — |

Order: a critic's round → B0 → B1 → B2 → B3 → B5; B4 after 25b (BM-D4). B0–B3 and B5 do not touch fv.fm. B4 changes `_pAct`, `_mlist`, `_mcmd` and `_klist`, which stage 25b and the archives' K stages
change too: whichever comes second merges.
The history (H1–H3) needs the same encoder, a file written beside and renamed, and the submenu of F7: whichever is built second takes them from the
first. B1 is core because it can lose the user's list.

Tests that must fail on a mutant: a value with `$(...)`, `~`, TAB, `%09`, a leading `#`, blanks at both ends, LF, a byte that is not
UTF-8; two sessions; a symlinked file; a disk that is full (a write that fails half way); 60 items on 80x24 and 40x12,
the highlight always on the screen; kfm's start with no new fork and no file read before the first Ctrl+D.

## 8. Owner decisions (2026-12-27: all as recommended)

| # | decision | not chosen |
|---|---|---|
| BM-D1 | **Places of plugins** (`sftp:me@host:/srv`) stand in kfm's Ctrl+D menu together with the folders; a plugin's own list is for what is not a place | only in a menu of the plugin's own |
| BM-D2 | **A bookmark in kfm** is one place; the file's format leaves room for more | also a pair of folders for both panels, or a command |
| BM-D3 | **The list is changed** in a box in kfm (B3) | the file opened in the F4 editor |
| BM-D4 | **When**: the class now (B0–B3, B5), Ctrl+D in kfm (B4) after 25b | all of it before 25a |

## 9. Defaults (the owner may change any)

* `Add` offers the last part of the folder's path as the title; for `/` or the root of a drive the path itself. For a
  plugin's place: its `Title`.
* The same place added twice is allowed, the box says that it is there already.
* Paths are stored as the panel shows them (links not resolved). Git-bash and Cygwin name one folder
  differently (`/c/x`, `/cygdrive/c/x`), so a list shared by both works only for paths written `C:/x`.
* No `$HOME` or `%VAR%` in a folder: a value is taken as it stands.
* Later: a second key that adds without the menu; import of Total Commander's `[DirMenu]` from `wincmd.ini`.
