# kcl/fv.bookmarks — a list of bookmarks, its file and its menu

`TBookmarks` keeps a list of bookmarks with submenus and separators, and the file
it lives in, shows it as a menu in an `fv.*` program, and lets the user add to it and change it there.
It is made for the file manager [kfm](../fv.fm/README.md) (Ctrl+D there) and for other
programs that want a list of places, servers or queries: a bookmark's **value** is
any text, and the class never looks into it, runs it or expands it.

## Quick start

```bash
source /path/to/kbool/kbool.sh
kk.uses fv.bookmarks

TBookmarks.new marks "$HOME/.config/mytool/servers"      # nothing is read yet
marks.Add 'me@host:/srv' 'Host' h || echo "not kept: $(marks.reason)"

marks.Load || [[ $(marks.reason) == missing ]]
marks.Insert 0 sub 'Work' w                              # record 0, and its `end`
marks.Insert 1 item 'Build box' b 'me@build:/'           # inside it
marks.Save || echo "not kept: $(marks.reason)"

marks.List a                                             # RESULT = 4 records
for (( i = 0; i < ${#a[@]}; i += 4 )); do
    printf '%s: title=%s letter=%s value=%s\n' "${a[@]:i:4}"
done
marks.delete
```

In a program with a screen ([fv.app](../fv.app/README.md)), in a handler of its own:

```bash
if marks.Execute "$FV_DESKTOP" 10 3 'me@host:/srv' 'host'; then
    connect "$RESULT"                                    # the value that was chosen
fi
```

A whole program: [`examples/queries.sh`](examples/queries.sh), a list of SQL queries (`bash kcl/fv.bookmarks/examples/queries.sh [FILE]`).

## The records

A list is a flat row of records. INDEX is a place in this row, from 0.

| kind | what it is |
|---|---|
| `item` | a bookmark: title, letter, value |
| `sub` | a submenu: title, letter; the records up to its `end` are inside, 8 levels at most |
| `end` | the end of a submenu; it is a record too and counts in INDEX |
| `line` | a separator |

A **letter** is one character or nothing: not a blank, a control character or `~`.

## Members

| member | does |
|---|---|
| `TBookmarks.new B FILE [readonly]` | nothing is read yet. FILE `''`: a list for this session only. A relative FILE is taken from the present folder, once. `readonly`: `Save` always refuses |
| `Load` | the file into memory; what was in memory is gone. When there is no list to be had (`unreadable`, `notfile`, `foreign`, or `missing` after this session has had a list there) memory, `dirty` and all that is known of the file stay as they were. With FILE `''` nothing happens |
| `Save [force]` | memory into the file. Refused with `changed` when the file is not what this session last read or wrote, with `missing` when it held a list and is gone; `force` writes in these two cases. A file that says the same already is not written |
| `Add VALUE TITLE [LETTER [SUB]]` | `Load` (not when `dirty`), an item at the end of the top level, or of the submenu with the INDEX `SUB`, then `Save`. So two sessions that each add keep both. rc 1: the item is in memory and `dirty` is 1; but with `full` or `toolong` for the item itself, and with `changed` and `dirty` 0, nothing was added |
| `Insert INDEX KIND [TITLE [LETTER [VALUE]]]` | a new record before INDEX, or at the end; KIND is `item`, `sub` (with its `end`) or `line` |
| `Change INDEX TITLE LETTER VALUE` | an item, or a sub (VALUE `''`) |
| `Remove INDEX` | a sub goes with all it holds |
| `Move INDEX -1\|1` | one step: over an item or a line; over a `sub` or an `end` line, and so into or out of that submenu. A sub moves with all it holds. The record is then at INDEX - 1 or INDEX + 1 |
| `List ARRAY` | four elements a record: kind, title, letter, value; `RESULT` = the number of records |
| `Execute OWNER X Y [VALUE TITLE]` | shows the menu, see below. rc 0 and `RESULT` = the value of the bookmark that was chosen; rc 1 and `RESULT` empty: nothing chosen, also after `Add this place...` and `Edit the list...`, whatever was done there (`reason` and `dirty` say it) |
| `delete` | frees all; an unsaved change is lost |

`Insert`, `Change`, `Remove` and `Move` change memory only: end with `Save`.

**`Add` with a SUB**: INDEX is that of the list you have seen. When the file has changed
since, `Add` refuses with `changed`, `dirty` is 0 and memory holds the new list: call
`List` and choose the submenu again.

## The menu

`Execute` first reads the file as `Load` does, but not while `dirty` is 1. When there is no list to
be had, or the file may not be written, the menu opens all the same with what is in memory;
`reason` then has `Load`'s word. OWNER is a live group of the program's views, as a rule
`$FV_DESKTOP`; X Y is the wished corner in it, and the menu moves so that it fits. VALUE and TITLE are
the place the program is at now, for `Add this place...`; without them, or with an empty VALUE, that item is not there.

| key | does |
|---|---|
| a letter; Alt+letter | the bookmark or submenu with that letter on this level, on any page of it. First the character as it was typed, then the key's place in the Latin layout. Two with one letter: the first |
| Up, Down, Home, End, Enter, a click | choose |
| Right | opens the submenu that is highlighted; on a bookmark nothing |
| Left, Esc, Ctrl+C, a click on the frame or a separator | close one level; the first one: the menu |
| F10, a click outside all levels, a resize | close all |
| PgDn, PgUp | the next, the previous page (`More...`, `Back...`) |
| Ins | `Add this place...`, on every level and page |
| F4 | `Edit the list...`, on every level and page |

* A submenu opens beside its item; the levels below stay on the screen, and a click on one of them
  goes back to it and counts there: on its frame it closes that level too.
* The second press of a double click does nothing in the menu: a double click opens a submenu or turns a page, and chooses
  nothing in what comes up. After a click that chooses a bookmark the second press of a double click
  comes to the program.
* Down on the last row goes to the first one of the same page. The WordStar keys of all fv menus work (Ctrl+E, Ctrl+X, Ctrl+S), but
  Ctrl+D does nothing: it opens the menu in kfm.
* A level that is higher than OWNER has pages. The two fixed items stand on the first page of the first level only.
* A bookmark without a value is not shown, nor a separator at the edge of a page or beside another one. An empty submenu says `(empty)`.
* A bookmark without a title shows its value, a submenu without one `(no name)`. A title that is too wide is
  cut in the middle; shown as `?` are control characters, broken UTF-8, and the format characters U+061C, 200B-200F, 2028-202E, 2060-2069, FEFF, F000-F0FF.
* `noun` stands in `Add this place...`: `marks.noun = 'server'`.
* The program's own code (its event source, its `Idle`) runs while the menu is open. It may change or free the
  list, or run another menu: this one goes on with the list it was opened with. A command it
  posts, and the end of input, close the menu with rc 1; the command is still there afterwards.
* rc 2, and nothing is read or shown: a wrong count, an OWNER that is no live group, X or Y that is no integer, a call in a subshell.

## The box: Add this place...

It has the title, the letter, the submenu and the value, and opens when the menu is closed.

* **Submenu...** shows all submenus as a list, each under the one it is in; the first row is the top level. The bookmark
  goes to the end of the level that is chosen.
* **The letter** that is proposed is the first letter or digit of the title that nothing on that level has. It is found again when
  another submenu is chosen, but not after you have typed or deleted a letter.
* OK refuses an empty value and a letter that is not allowed, and asks when something on that level has the letter
  already. A line in the box says when the value is in the list already, on any level; it may be added again.
* A field you do not change is stored byte for byte, also with bytes that an input line cannot hold (a TAB, broken UTF-8).
  A field you change is what the line shows, and a TAB or LF in it, which the line does not show, is gone.
* The second press of a double click that began in the menu, or in a box over this one, does nothing in a box.
* Enter is OK, or the button that has the focus. Esc, Ctrl+C, `[Cancel]`, the button on the frame, the end of input and a
  command of the program end a box; the command is still there afterwards. A resize keeps the boxes and what was typed.
* The boxes stand in the middle of the desktop (without one, of OWNER), and the program's own event source is in place.

**When the list has changed** (another session, or the program itself) and a submenu was chosen, nothing is added:
the box comes again with the new list and your texts, and you choose the submenu again. Without a submenu the bookmark goes
to the end of the new list, and nothing is asked.

## The box: Edit the list...

It shows all records, also those that the menu leaves out: submenus with ` >`, what is in them indented, separators as `-----`,
bookmarks without a value; before each its letter. It takes 40x12 to 70x40 cells.

| key, button | does with the highlighted record |
|---|---|
| Enter, a double click, `[Edit]` | the box of a bookmark (title, letter, value) or a submenu (title, letter); a separator has nothing to edit |
| Ins, `[New]` | asks for a bookmark, a submenu or a separator, and puts it below this row |
| Del, `[Delete]` | deletes it; a submenu with all that is in it: that is asked first, with the number of its bookmarks |
| Ctrl+Up, Ctrl+Down, `[Up]`, `[Down]` | one step, also into a submenu and out of it (`Move`) |

* A letter without Alt does nothing here: Alt+letter is the button. So typing a name to look for it changes nothing.
* When the highlighted record is out of sight (after the wheel or the scroll bar), Del only shows it; the next Del deletes it.
* Below a submenu's row is inside it, at its start: so an empty submenu gets its first bookmark. For a place before the submenu go
  one step up.
* The highlight goes with the record that was edited, made or moved; after a delete it is on the next one, or on the last.
* The box of a bookmark works as that of `Add this place...`, without a proposed letter. A letter that is there twice already is not asked
  about again. A bookmark that has no value (a file edited by hand) may stay so.
* What cannot be done is said and nothing is lost: more than 500 records, more than 8 submenus one in the other, a text that is too long.
* **OK** closes the box and writes all changes at once (`Save`); before it the file is not touched. OK without a change writes nothing,
  but for changes from before that are not in the file yet. When the file with the list is gone, OK asks also without a change.
* When the menu found no list that it can read, or one that is too long, that is said before the box opens.
* **`[Cancel]`**, Esc, Ctrl+C and the button on the frame ask when something is changed. Then the list, `dirty` and all that is known of the
  file are as they were when the box was opened. The end of input, a command of the program and a box that it frees do the same without
  a question.
* When the program itself has changed the list meanwhile, that is said, nothing is done, and the box shows the new list. (Cancel after
  a change of yours takes back the program's changes too.)

## When the file is not written

What was added or changed is in memory then (`dirty` 1), and a box says why and that the changes hold for this session
only; so it does at each change until a write works, which writes all of them. Two cases are questions:

| | |
|---|---|
| another session has changed the list | `[Write mine]` (`Save force`: the other one's changes are gone), `[Take the other one]` (`Load`: yours are gone), `[Cancel]` (as it is) |
| the file has a list now, and this session has never had one from it | the same three; the text says that the list there was not shown, and that `[Write mine]` replaces it |
| the file with the list is gone | `[Write mine]`, `[Cancel]` |

`[Cancel]` has the focus, and Esc is the same: your changes stay in memory, `Edit the list...` shows them, and its OK asks again. For
`Add this place...` the first question comes only while there is a change of yours that is not in the file: else `Add` reads the file first.

## Answers

rc 0 done; rc 1 refused or failed, and `reason` says why; rc 2 a malformed
call (no such INDEX, a wrong kind, letter or count). Nothing is printed
(`VERBOSE_KKLASS=debug` shows a line). A refused `Insert`, `Change`, `Remove` or `Move`
changes nothing.

| field | |
|---|---|
| `reason` | one word, set by every member; see below |
| `dirty` | 1: memory holds a change that is not in the file. A `Save` that works clears it |
| `noun` | what a bookmark is called in the menu and the boxes (`place`); `marks.noun = 'server'` |

| `reason` | |
|---|---|
| `none` | done; also after rc 2, and when `Move` has nowhere to go (rc 1) |
| `missing` | no such file, or for `Load` a loop of links; also an empty file where this session had a list. For `Save` only when this session had a list there |
| `changed` | the file is not what this session last read or wrote |
| `readonly` | the flag; a file without write permission; as root, a file (or for a new one a folder) that is not root's |
| `notfile` | a folder, a FIFO, a device, for `Save` a loop of links; also `Save` with FILE `''` |
| `unreadable` | no permission, or the read broke off (another program has locked the file, a bad disk) |
| `foreign` | not a bookmarks file: another first line, or a NUL byte in it |
| `toolong` | a file of more than 4000 lines or with a line over 16384 bytes; also a change that would make such a file |
| `full` | more than 500 records, or more than 8 levels |
| `folder` | the file's folder cannot be made or written |
| `write` | the write failed (no space, the file is in use, ...) |

A file that is `foreign`, `notfile`, `unreadable` or `toolong` is never written, also not with
`force`. Nor does a list of which only a part was read (`toolong`) go over a good one: `Save` says
`changed` when the file is good now, and `Load` takes it.

## The file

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

It is data: never sourced, never evaluated. `%`, TAB, LF, CR and a `#` at the beginning of a
title or value are written `%25 %09 %0A %0D %23`; every other byte is itself. It may be
edited by hand; CR LF line ends and a BOM are read, and gone after the next write. An empty file is
an empty list.

What the class does not know is kept byte for byte:

* `KEY=...` lines right after the first line belong to the file and stay there;
* `KEY=...` lines right after a record's own lines belong to that record;
* comments, blank lines and the rest belong to the next record, or to the end of the file.
  They move with the record and go when it is removed.

An `end=` without a `sub=` is dropped, a missing one is added at the end. A file with more
than 500 records is read and written; only `Insert` and `Add` refuse.

**How it is written** (by [tlinefile](../tlinefile/README.md), which also has the encoding of a
line): a new file `.tlinefile.tmp.PID.RANDOM` beside the old one, with its mode and
owner; written, read back and compared; the old file is compared once more; then a rename. On
a failure the new file is removed and the old one is as it was. A symlink stays, the real file
behind it is replaced. A missing folder is made with mode 700 and a new file with 600.

## Limits

* The menu needs an OWNER of 40 columns and 10 rows (a screen of 40x12), the boxes such a desktop. In a smaller one they open too, but parts can be outside.
* When the desktop gets smaller while a box is open, a long noun or name in it can lose its end.
* When the program opens the same instance again over the box of the list, and something is added there, the changes in the
  box are written with it, and `[Cancel]` does not take them out of the file.
* When the program's own code frees a box while that box waits for an event, fv.views writes a line to stderr at the next event; the
  box counts as cancelled.
* The menu has the colours of a menu in the desktop only; in a window it takes the window's.
* Under a readonly `LC_ALL=C` letters that are not ASCII are compared as they are, small and capital apart.
* No lock: of two writes in the same instant one can be lost.
* A hard link is cut: the other name keeps the old list.
* A file that you can write but do not own is yours after a write, when the system does not let
  you give it back.
* A file with a NUL byte is `foreign`: bash cannot hold that byte.
* A process that is killed in the middle of a write can leave the `.tlinefile.tmp.` file behind.
* The disk is not told to flush (no fsync): after a power cut the last write can be missing.
* On Windows the rights of the folder show through: a new file is not always 600. With Git-bash a
  write loses rights given to the file itself (its ACL) and the Hidden attribute.

## Contract (kcl README §1)

Locals `__fvb_*` and `__bkc_*`, globals `__FV_BK_*`, and `fvbk_*` while a list is on the screen; `set -eu` clean; the caller's IFS, `nocasematch`,
`failglob`, `noglob`, `noclobber` and locale neither change the result nor are changed. Bytes are
compared in the C locale; under a readonly `LC_ALL` in that one, with the same result. Forks:
only in `Save` and `Add`, when something is written. An instance `B` keeps its records in the
arrays `B_bk_*`; `List` refuses such a name of any instance, `LC_ALL`, and a variable that cannot take texts (associative,
integer, readonly, `-u`, `-l`), with rc 2. `Execute` forks only when its box writes the file.

The unit belongs to the `fv.*` framework: it loads fv.menus and fv.dialogs and uses private parts of its
neighbours (friend uses). Of fv.views: `__FV_VW_GETEVENT` (replaced while a popup of the menu runs, and put back after
it; while the program's own source runs it is in its place) and `__FV_VW_PUTEVENT`, reads of `__FV_VW_LIVE`,
`__FV_VW_GRP`, `__FV_VW_OWNER`, `__FV_VW_RESIZES`, `__FV_VW_C2A`, `__FV_VW_EOF`, `__FV_VW_IMPL` (the entries of its own class `TBkBox`), `_virt`, `_setCurrent`, `_groupChangeBounds`, `_lvFocusNum`,
`_lvSetRange` and `_newReserved` (the popups are called
`OWNER__fvbkN`, the boxes `OWNER__fvbkbN`). Of fv.dialogs: `_dlgEvent`. Of fv.video: `_g`. Of fv.menus: a popup's `_mdef` (its Default) and `_mcmd`, and its field `Current`.

500 records on a Windows laptop: `Load` 0.09 s, `List` 0.01 s, `Save` 0.37 s, `Add` 0.42 s; `Execute` until the
menu is on the screen 0.12 s (60 records: 0.04 s), a page 0.06 s. From `Execute`
through the menu to the box 0.14 s, a key in it takes 0.01 s, the list of the submenus 0.08 s.
The box of the list: 0.13 s until it is there, a move 0.045 s, a delete 0.05 s, OK as `Save`.

## Tests

`bash kcl/fv.bookmarks/tests/tests.sh`

| file | what |
|---|---|
| 001_Contract | loads and works under `set -eu`; silence; no names left; `List` and the array names; forks |
| 002_Records | every member, every refusal, `Move` through two levels and back, the limits, letters, any bytes |
| 003_File | every state of the file, with nothing loaded before and with a good list; reads that break off; round trips; unknown lines; lists made at random |
| 004_Writing | two sessions, also in the middle of a write; writes that fail at each step; folder, mode, readonly, root, links, names |
| 005_CallerState | all of it but the menu under 20 states of the caller's shell and locale; the same letters in every locale |
| 006_Menu | what the menu shows, choosing, levels and each way to close them, letters, the fixed items, the program's code meanwhile, states of the file, malformed calls; after each run the screen is a full repaint's and nothing is left |
| 007_MenuPages | 0, 1, 60 and 500 bookmarks on 80x24 and 40x12, page by page; lists made at random; letters on other pages; titles too wide, wide, broken |
| 008_MenuCaller | the menu under 16 states of the caller's shell and locale; no fork |
| 009_AddBox | the box of `Add this place...` on 80x24 and 40x12, the list of the submenus, the proposed letter, what OK refuses or asks, bytes an input line cannot hold, texts with `~`, every way out, resizes, boxes and owners that are freed |
| 010_AddSave | another session between the box and OK, a submenu of an old list, both questions with every answer, every write that fails and the good one after it, a full list, texts too long; the box for a record that is there |
| 011_BoxCaller | the boxes of `Add this place...` under 16 states of the caller's shell and locale; no fork before OK |
| 012_ListBox | the box of `Edit the list...`: what it shows, each key and button with the record it works on, where a new record goes, questions, moves; double clicks that began elsewhere, letters without Alt, a record out of sight, the program's changes |
| 013_ListWays | Cancel after each kind of change gives the same bytes; every way out, the program's code meanwhile, a list over a list; sizes and resizes |
| 014_ListSave | OK and the file: nothing before it, `Move` through two levels and back, another session or a file that is gone with every answer, a list that has not been shown, writes that fail; files that an editor has made (unknown lines, nine levels, 600 records) |
| 015_ListCaller | the box of the list under 16 states of the caller's shell and locale; no fork before OK |
| 016_Example | `examples/queries.sh`: values that are no places, of several lines, chosen, added, kept and read again; a file that is something else |

`fvb_testlib.sh`, `fvb_menulib.sh` and `fvb_statelib.sh` are shared by them.

Hooks for tests, empty by default and never taken from the environment, those of tlinefile:
`__TLF_FAILW` (the write fails; `short`: half of it is written), `__TLF_FAILMV` (the rename fails),
`__TLF_ROOT` (`own` / `other`: as root, every file is root's / is not).
