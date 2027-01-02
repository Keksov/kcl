# fv.fm — kfm, a two-panel file manager on the fv.* text UI

kfm is a file manager for the terminal, written in bash on kbool's [fv units](../docs/fv.md). It has
the layout and most of the keys of Midnight Commander (mc): two panels of files side by side, a
command line under them and a bar of function keys at the bottom. You move with the arrows, mark
files, copy, move, rename and delete them, view and edit them, and run shell commands, without
leaving the screen. New after kbool 0.2.0, not yet in a release.

This page has two parts: the manual, then the internals.

## Contents

Manual:

* [What it needs](#what-it-needs)
* [Starting kfm](#starting-kfm)
* [The first five minutes](#the-first-five-minutes)
* [Keys](#keys)
* [Menu: F9](#menu-f9)
* [Moving around](#moving-around)
* [Selection](#selection)
* [Statistics: Ctrl+L](#statistics-ctrll)
* [Bookmarks: Ctrl+D](#bookmarks-ctrld)
* [Places and commands: Alt+Down, Alt+H](#places-and-commands-altdown-alth)
* [Archives](#archives)
* [Servers: Ctrl+F](#servers-ctrlf)
* [Quick search](#quick-search)
* [The command line](#the-command-line)
* [View and edit: F3, F4, Shift+F4](#view-and-edit-f3-f4-shiftf4)
* [Copy: F5](#copy-f5)
* [Conflicts](#conflicts)
* [Move and rename: F6, Shift+F6](#move-and-rename-f6-shiftf6)
* [New folder and delete: F7, F8](#new-folder-and-delete-f7-f8)
* [Settings](#settings)
* [Screen size, ASCII, colours](#screen-size-ascii-colours)
* [Environment variables](#environment-variables)
* [Exit status](#exit-status)
* [Safety](#safety)
* [Windows notes](#windows-notes)
* [Speed](#speed)
* [Limits](#limits)

[Internals](#internals): the unit, headless runs, the panel model and painter, the command line,
delete, copy, move, path checks, the job runner, verify and errors, tests.

## What it needs

* **bash 5.1 or later.** macOS's `/bin/bash` 3.2 is refused with one line; `brew install bash`.
* **The usual file tools**, GNU, BSD or busybox: `stat` (every folder read), `find`, `sort` (large
  folders), `cp`, `mv`, `rm`, `rmdir`, `mkdir`, `ln`, `env`, `stty`; `sh`, `awk` and `df` (to count);
  `ps` on macOS and FreeBSD (to cancel a job). `stdbuf` is used when it is there.
* **A pager and an editor** for F3 and F4: the ones [set in kfm](#programs-set-in-kfm), else
  `$PAGER` or `less`, `$VISUAL`, `$EDITOR` or `vi`.
* **For [archives](#archives)**: GNU tar for a tar (with the program of its compression), 7-Zip for a 7z or a rar; a zip can be looked
  at without either, to unpack or test one takes 7-Zip or Info-ZIP's `unzip`.
* **For [servers](#servers-ctrlf)**: `ssh` here (the one of Windows will do), and a `tar`, GNU's or a bsdtar.
* **A terminal.** A terminal on Linux, macOS or FreeBSD, or Windows Terminal, the classic console
  window or mintty (the window of Git-bash, MSYS2 and Cygwin). Some terminals keep a few keys for
  themselves; the menu does the same things ([Windows notes](#windows-notes)).

## Starting kfm

kbool is not installed: its commands live in `bin/`. Put that folder on your path, or call the file
by its path.

```bash
export PATH=/path/to/kbool/bin:$PATH
kfm                     # both panels on the folders of the last session
kfm .                   # both panels on the current folder
kfm DIR1                # both panels on DIR1
kfm DIR1 DIR2           # the left panel on DIR1, the right one on DIR2
kfm --help              # usage; --version the same
```

Without a kept session (the first start, or the settings turned off) `kfm` opens the current folder.

**`fm`: leave the shell where kfm was.** kfm runs as a program of its own, so it cannot change the
folder of the shell that started it. The shell function `fm` does that. Add two lines to
`~/.bashrc`:

```bash
export PATH=/path/to/kbool/bin:$PATH
source /path/to/kbool/kcl/fv.fm/examples/kfm.bash
```

Then `fm` (with any kfm arguments) runs kfm, and when you quit, your shell is in the folder of the
panel that was active.

## The first five minutes

Try this in a folder with files you can lose, or with a jail ([Safety](#safety)): after
`mkdir -p /tmp/try/sub`, `KFM_JAIL=/tmp/try kfm /tmp/try /tmp/try/sub` keeps copy, move, delete and
new folder inside `/tmp/try`.

1. **Start**: `kfm .`. Both panels show the current folder. One of them is active: it has the
   highlighted row.
2. **Move**: the arrows, PgUp, PgDn, Home, End. Enter on a folder goes into it. Backspace, or Enter
   on `..`, goes up. Tab switches to the other panel.
3. **Another folder**: type `cd /some/folder` and press Enter. The active panel goes there.
4. **Mark**: Ins marks the file under the highlight and goes one row down; Space marks it and stays,
   and shows the size of a folder. Marked names are red. The line under the list shows how many
   bytes and files are marked. Ctrl+L counts everything in the marked files and folders.
5. **Copy**: F5. The box suggests the other panel's folder. Press Enter. Without marks F5 copies the
   highlighted file.
6. **Delete**: F8. kfm asks first and `No` is the default. Press `y` to delete.
7. **Quit**: F10, or Alt+X.

F1 lists every key. F9 opens the menu. A key your terminal swallows has a menu item.

## Keys

| Key | Does |
|---|---|
| Tab | the other panel (a click on a panel too) |
| ↑ ↓ PgUp PgDn | move in the list |
| Home End | move in the list; with text on the command line they move in it |
| ← → | the other column of the brief list; with text on the command line they move in it |
| Enter | with text on the command line: run it; else on a folder (or a link to one): go in; on `..`: go up, the highlight on the folder just left; on a file named like an [archive](#archives): look into it, it is never run; on another executable file: run `./NAME`; on any other file: nothing |
| Ctrl+PgDn / Ctrl+PgUp | into the highlighted folder (nothing on `..`), or into an [archive](#archives), which is known by its content; on another file a box says that it is none / up one folder |
| Backspace | up one folder (with text on the command line: delete a character) |
| Ctrl+R | read the folder of the active panel again (highlight, marks and settings kept; a folder that is gone: the nearest parent that exists) |
| Ctrl+U | swap the panels: folders, listings, settings, marks and highlight; the active side stays |
| Ctrl+D | go to a [bookmark](#bookmarks-ctrld), or make one |
| Ctrl+F | connect to a [server](#servers-ctrlf); also Command, `Connect to a server...` |
| Alt+Down | go to a place the panel has shown: [Places and commands](#places-and-commands-altdown-alth) |
| Alt+. | show / hide the dot names of the active panel |
| Alt+F1 / Alt+F2 | the drive list of the left / right panel (Git-bash, MSYS2, Cygwin) |
| Ins, Space, a right click, `+` `-` `*` | marking: [Selection](#selection) |
| Ctrl+L | how many files, folders and bytes: [Statistics](#statistics-ctrll) |
| Ctrl+S, Alt+character | [quick search](#quick-search) |
| typing, Ctrl+X p / t, Alt+Enter, Alt+P / N / H, Shift+Ins | [the command line](#the-command-line) |
| a click | the row under it is highlighted; a click on the other panel makes it active too |
| a double click | Enter on the row under it (nothing below the last row). Both clicks must come to the same window: after a click that closed or opened a box or a menu, the next quick click on that spot does nothing |
| the wheel | scrolls the page, not the highlight |
| F1, a click on `1Help` | the list of all keys |
| F2, a click on `2Menu` | there is no user menu yet: a message says so |
| F3 / F4 / Shift+F4 | view / edit / new file: [View and edit](#view-and-edit-f3-f4-shiftf4) |
| F5, a click on `5Copy` | [copy](#copy-f5) |
| F6 / Shift+F6, a click on `6RenMov` | [move or rename / rename](#move-and-rename-f6-shiftf6) |
| F7, a click on `7Mkdir` | [make a folder](#new-folder-and-delete-f7-f8) |
| F8, a click on `8Delete` | [delete](#new-folder-and-delete-f7-f8), after asking |
| Alt+F5 | [pack](#a-new-archive) the highlighted entry or the marked ones into a new archive; also File, `Pack...` |
| Alt+F9 | [unpack](#out-of-an-archive) the highlighted archive or the marked ones; also File, `Unpack...` |
| F9, a click on `9PullDn` | [the menu](#menu-f9) |
| F10, Alt+X, a click on `10Quit` | quit |
| Ctrl+C | a key, it never quits: it empties the command line, closes a box, cancels a job, stops a folder read |
| Ctrl+O | the main screen (what the shell printed before kfm and the output of commands) until any key; then kfm again. The mouse is off and the cursor shown meanwhile; a paste is kept for kfm; a quick search ends first |
| Esc | ends the quick search; cancels a box or a job; stops a folder read |

Ctrl+E, A, G and V do nothing in a panel.

The F1 list is the same list, in a box that scrolls (arrows, PgUp / PgDn, Home / End, the wheel;
Esc, Enter, F1, F10, Ctrl+C and OK close it). On a screen under 76 columns its rows are wrapped.

## Menu: F9

The bar (`Left File Command Options Help Right`, `Cmd` for `Command` below 43 columns) is over the
top row only while the menu is open; the panels do not move. The first highlighted item is `Left` or
`Right`, the side of the active panel. Arrows, Enter, Esc and the hot letters choose; an F-key
shown in a menu (F1, F3-F8, Shift+F4, Shift+F6, Alt+F5, Alt+F9) chooses its item. Esc, F9, F10 and Ctrl+C
close the menu (F10 does not quit from it). While a dialog, a question or a progress box is open
there is no menu.

| Menu | Items |
|---|---|
| Left, Right (that panel, whichever is active) | Full list, Brief list; Name, Extension, Size, Time order; Reverse order, Folders first, Show dot files (`* ` marks what is on); Read again; Drive... (Git-bash, MSYS2, Cygwin) |
| File | View, Edit, New file, Copy, Rename or move, Rename, New folder, Delete; Pack..., Unpack..., Test archive ([archives](#archives)); Select group, Unselect group, Invert selection, Statistics (these work with text on the command line too); Quit |
| Command | Swap panels, Quick search, Main screen, Places shown before, Command history, Bookmarks; Insert name, Insert marked names, Insert other panel's name, Insert its marked names |
| Options | Viewer and editor... (the [programs of F3 and F4](#programs-set-in-kfm), in a box) |
| Help | Keys, About |

A menu item does what its key does; Test archive has no key. On few rows a box that would cover the key bar loses its
separators; still too high, part of it goes into submenus: the four orders into `Order`, reverse /
folders first / dot files into `Display` (Left, Right), New file, New folder, Rename, Pack, Unpack and Test archive into `New`,
the selection commands into `Select` (File), the four Insert commands into `Insert` (Command). At 40 x 12 every box fits and every command is there.
Under 50 columns two names of the Command menu are shorter. A resize closes an open menu, nothing
chosen.

## Moving around

Each panel shows its folder's path in the title (a long one cut from the left with `…`) and its
entries in rows: a type mark, the name, the size and the modify time. `..` is first (not in `/`,
nor in the root of a drive or of a network share on Windows), then the folders, then the files,
each sorted by bytes. The type marks are `/` folder, `~` link to a folder, `!` link to nothing,
`@` another link, `*` executable file, `|` FIFO, socket or device. A character that cannot be shown
in a name appears as `?`.

* Paths are the logical ones: a link to a folder is entered by its own name, and `..` is the parent
  in the path, not the parent of the link's target.
* A folder that cannot be read (removed, no permission, a link to nothing) is a message box; the
  panel stays where it was.
* A read that takes longer than 0.15 s shows how far it is in the line under the panel:
  `Reading 1200 of 9906, Esc stops`. Esc or Ctrl+C stops it; the panel keeps what was read and its
  divider line says ` incomplete `.
* On Windows a folder of 64 entries or more is shown at once, with names and kinds only. Sizes,
  dates and the `*` of executable files follow a moment later for the rows on the screen and the
  page below. A sort by size or time and a group mark (`+`, `*`) need the sizes of all files: they
  come from the folder itself then, all at once (10 000 files: about 2 seconds). Only where that does
  not work each file is looked at, with the count shown; Esc gives up and changes nothing. (The first
  look at a file nobody has opened lately takes 2 to 85 ms, minutes for 10 000 files.)
* Windows allows longer names than Cygwin's tools can open (more than 255 bytes, 127 Cyrillic
  letters). Files and folders with such names are in the panel, files with size and date, and Ctrl+L
  and the totals of the marks count them. F3, F5, F6, Shift+F6 and F8 work on them by Windows' own
  programs (`cmd`, `robocopy`; on a network path also Windows PowerShell), also when two names look the same
  in the panel:
  * F8 shows the whole name in its question, and asks about each marked file whose name looks like
    another's. After it kfm looks whether the file is gone. There is no undo, as everywhere.
  * F5 and F6 never write over anything: a name the target has is refused (`already exists in the
    target`); there is no question with Overwrite or Merge. A copy is made in the staging folder,
    compared by robocopy (size and time of every file) and then put in its place. A move to
    another drive then compares once more and deletes the source; a source that somebody wrote
    to meanwhile is kept, and the list says so. After Esc the list tells what is really there.
  * Links with such names, copies of hidden files and folders with such names, and such names that end
    in a dot or a space, or lie in or go into a folder whose name ends in a dot, are refused. A folder is copied
    without the links in it, and the list says so; a move to another drive then keeps the source.
  * F3 shows a temporary copy, deleted afterwards. F4 and Enter on a folder only say that the name is too
    long: Shift+F6 gives it a shorter one.
  * When the names have changed since the listing and kfm cannot tell which file a row stands for, it does
    nothing and says so. When one of two rows that look the same is marked, the mark goes when the folder
    is read again: kfm could not tell which of them had it.
* The drive list (Git-bash, MSYS2, Cygwin): one row per drive (`C:`, `D:`), OK loads the drive's
  root into that panel (the active side does not change); Esc or Cancel do nothing; a drive with no
  media is a message box.

## Selection

Marks say which entries a copy, a move or a delete works on. Without marks it works on the
highlighted entry. Marks stay through a change of order, a hide, a re-read and Ctrl+U; a name that
is hidden or gone loses its mark. `..` is never marked.

| Key | Does |
|---|---|
| Ins | mark / unmark the focused row, then the focus goes down one row (MC). On `..` it only moves down; on the last row it stays |
| Space | mark / unmark the focused row, the focus stays (Total Commander). A folder that gets the mark is counted: the size of all files in it takes the place of `<DIR>`. On `..` nothing. With text on the command line it is a blank typed into it |
| right click | mark / unmark the row under the mouse, the focus goes to the row below it (the last row: stays). On `..` it only moves the focus; below the last row it does nothing. On the other panel it makes that panel current first, as a left click does |
| `+` | "Select group": an input box (default mask `*`); the files that match are marked |
| `-` | "Unselect group": the same box; the files that match are unmarked |
| `*` | invert: every shown file is marked if it was not and the other way round; folders are left as they are (as mc does by default) |

`+`, `-` and `*` are plain characters: they act only while the quick search is
off (while it runs they are its characters) and only while the
command line is empty. Esc or Cancel in the box, an empty mask or a mask that
nothing matches changes nothing.

**Masks** are shell globs (`*`, `?`, `[abc]`, `[a-c]`, `\*` for a star)
matched against the whole shown name; nothing else is interpreted: a mask is
data (no parameter, command or arithmetic expansion, no extended patterns
such as `@(a|b)` even when the calling shell has `extglob` on, no brace or
tilde expansion). Case: as in the quick search, a mask
ignores case where the folder does (Windows file systems, the default of
macOS) and is exact elsewhere; the caller's `nocasematch` has no
say and is put back. Where MC has a "Files only" checkbox, kfm has one rule:
a mask selects **files**; a mask that ends with `/` selects **folders** (a
link to a folder is one), the `/` is dropped, and `/` alone means every
folder. To mark both, use two steps. Only the names shown are looked at.
Several masks in one box (`a*,b*`) are not supported: `,` and `;` are
characters.

**Totals**: when anything is marked, the divider line under the rows shows
MC's ` 123,456 bytes in 3 files ` in the titles' colour, from its second
cell (` 1 byte in 1 file `, ` 0 bytes in 2 files `). A marked folder is an entry and
adds the bytes Space has counted in it, none when it was not counted (marked by Ins, a right click or
a mask); a link to a folder adds none; a link to anything else adds its own
size; a size that is not a number adds none and one of 16 digits or more counts
as 10^15 (so the sum cannot overflow). A line too narrow for it shows
` 3 files `, a narrower one nothing. An incomplete read (` incomplete `) keeps
its label instead. The mini status below still shows the focused entry.

**A folder's size** is what Space found at that moment: it stays when the mark is taken off and is
gone after every read of the panel's folder (Ctrl+R, a copy, another folder). A `>` before it: a part
of the folder could not be read, so there is more. A count that takes longer than half a second shows
a box; Esc stops it, and the folder is marked without a size.

## Statistics: Ctrl+L

Ctrl+L (F9, File, Statistics) counts the marked entries, or the highlighted one when nothing is
marked; on `..` the whole folder of the panel. It works with text on the command line too. The box
shows:

* `Files` and `Folders`, at every depth (a marked folder is one of them; the panel's own folder is
  not); `Others`: links, devices, pipes, when there are any;
* `Size`, the bytes of all the files; `On disk`, the space they and the folders take;
* `Free`, the free space of the disk and its size.

Links are not followed. A file with several names (hard links) counts once for each name. What cannot
be read is left out, and the box says so. Esc stops a long count.

On Windows a count of files that nobody has opened lately would take minutes, because the virus
scanner reads each of them. After 2 seconds kfm takes the sizes from the folders themselves instead:
the box comes soon after, without the line `On disk`, which folders do not tell.
Files and folders with names too long for Cygwin's tools (more than 255 bytes, 127 Cyrillic letters)
are counted in the same way.

## Bookmarks: Ctrl+D

Ctrl+D, or F9, Command, Bookmarks, opens a menu of your bookmarks over the active panel. A letter,
Enter or a click takes that panel to the folder; the other panel and the text on the command line stay
as they are. In the menu:

* **Add this place...** (Ins) makes a bookmark of the panel's folder. The box proposes the folder's
  name as the title and a free letter; Enter takes both. It can go into a submenu.
* **Edit the list...** (F4) changes the list: edit, new (a bookmark, a submenu or a separator),
  delete, move up and down. Nothing is written before OK.
* Esc closes the menu, or one submenu; F10, a click beside it and a resize close all of it.

All the keys, the boxes and what happens when two kfm change the list at once:
[fv.bookmarks](../fv.bookmarks/README.md).

* A bookmark holds the full path of a folder, or a place in an [archive](#archives) (`arc:/path/a.zip//docs`). Any other text (`foo`, or `C:/x` on Linux) and a folder that is
  gone are a message box: the panel stays where it was, and so does the bookmark.
* `$HOME`, `~` and `%VAR%` in a path are not replaced: they are read as they stand.
* On Windows `\` counts as `/`. Git-bash and Cygwin have different names for one folder (`/c/x`,
  `/cygdrive/c/x`); a bookmark that both are to use is written `C:/x`.
* A double click on a bookmark is the same as one click: the second one never comes to the panel under it.
* The list is kept in a file beside the [settings](#settings).

## Places and commands: Alt+Down, Alt+H

Alt+Down, or F9, Command, Places shown before, opens a list of the places the active panel has shown, the newest
first, under the panel's title. Alt+H opens the commands typed in this session in the same window; Tab goes from one
list to the other. (In Windows Terminal Alt+Down may move between split panes: use the menu there.)

| In the window | Does |
|---|---|
| a character, Space too | only the rows that hold the typed text stay, case apart, looked for anywhere in the row's whole text, also in the part that is cut out; the title shows the text. A character that would leave no row is not taken |
| Backspace | takes the last character back |
| Enter, a double click on a row | that row |
| Del | the row is forgotten, without a question: a place in its file too |
| Tab | the next list, with nothing typed |
| Up, Down, PgUp, PgDn, Home, End, the wheel, a click | move in the list |
| Esc, Ctrl+C, the close mark | close, nothing chosen |

* **A place**: the panel goes there, the highlight on the entry it had when you left it. A place that does not exist
  any more is told, and then you are asked whether to remove it from the list (No is the default). A place that
  cannot be entered for another reason (no rights, a share that does not answer) stays in the list without a question.
* **The first row** is the place shown just before, also one that was only passed through: Alt+Down, Enter goes
  back. The place shown now is never a row. Which folders are kept, and where: [Settings](#settings).
* **A note under the rows** (`Not saved: …`) says why the places are not kept in their file: it is not a list of kfm,
  it cannot be read or written, it is no regular file, or its folder cannot be made.
* **A command** is put on the command line, not run; Enter runs it, as typed. The commands are kept for the session
  only, the last 200, and are never written to a file: one may hold a password.
* The window has 1 to 16 rows, as many as fit, is as wide as the panel and at least 38 cells.

## Archives

Enter on `a.zip` shows what is in the archive, like a folder. Nothing is unpacked to show it. `..`, Backspace and Ctrl+PgUp go up, and at the
top out again, the highlight on the archive.

| Key | Opens |
|---|---|
| Enter, a double click | a file, or a link to one, named `.zip` `.7z` `.rar` `.tar` `.tar.gz` `.tgz` `.tar.bz2` `.tbz2` `.tbz` `.tar.xz` `.txz` `.tar.zst` `.tzst`, in small or capital letters |
| Ctrl+PgDn | any file whose content is that of an archive: `.docx`, `.jar`, a zip that unpacks itself. On another file a box says that it is none. A compressed tar needs its name: by its content it is one compressed file |
| `cd arc:/path/a.zip` on the command line | that archive; `cd arc:/path/a.zip//docs` its folder `docs`. In the form with `//` write a `%` in a name as `%25` |

* **A script or a program with such a name is not run by Enter any more**: kfm looks into it, or says in a box why it cannot. To run it, type
  `./NAME` on the command line. (On a disk where every file is executable Enter would run `./a.zip` otherwise.)
* **What works in an archive**: F3, F5 and F6 ([below](#out-of-an-archive)); moving around, the orders, marks, quick search, bookmarks and Alt+Down as in
  a folder. A command you type runs in the folder that holds the archive.
* **F8 deletes from an archive, F7 makes a folder in it, Shift+F6 renames an entry**, [F5 copies into it and F6 moves](#into-an-archive). F8 asks once, also for a folder that is not empty: the question says how much is in it.
  A new name that something has already is refused; a tar (also a compressed one) cannot have an entry renamed: copy it out and in again.
* **How an archive is changed**: the archive is packed anew into a file beside it, which is tested and compared with the old one, and only then takes its place. So until the end the old one
  is untouched, and when anything fails, or after Esc, it stays. There is room needed for a second one (a zip and a 7z: a third for a moment).
* **Where it refuses**, with a reason in a box: a `.rar`; a zip or 7z without 7-Zip; a file that is an archive only by its content (`.docx`, `.jar`, a program); one part of several; a file with several
  names (hard links), one that is somebody else's or write-protected, one with rights that kfm cannot give to a new file. Viewing and copying out work all the same.
* **F4 and a new file do not work in an archive yet**: a box says so.
* **`cd NAME`, `cd ..` and every command you type are about the folder that holds the archive**, not about what the panel shows: `cd docs` goes to a real
  folder `docs` beside the archive. Into the archive's `docs` goes Enter, or `cd arc:/path/a.zip//docs`.
* **Space on a folder and Ctrl+L** count from the list of the archive, at once and without unpacking. The sizes are those of the unpacked files. At
  `..` Ctrl+L counts all that the panel's place holds. Links are counted as `Others`, and nothing is said about a disk.
* **A link** is shown, but never followed: Enter on a link to a folder says where it leads. (In a zip or a 7z nobody
  knows where: there nothing happens.)
* **An archive in an archive** cannot be opened yet: Enter on it says so.
* **` (part)` after the title**: this folder has entries that no panel can show, such as `../x`, `/etc/x`, or some below a file or a link. They are left out, and a
  size with them in it has a `>` before it, as of a folder that cannot be read whole.
* **When the archive changes**, Ctrl+R lists it anew; so does the next Enter or `..`. An archive that is gone or broken: a box says so, and `..` leads out.
  If the new list does not have the panel's folder any more, the old rows stay, and Enter, Space and Ctrl+L on them say that the archive has changed.
* The list of a big archive takes its time: a box comes after 0.3 s, and Esc leaves the panel as it was. After an Esc on an archive that has changed `..` leads out of it.
* While an archive is open in a panel, kfm does not delete, move or replace it, nor a folder that holds it.
* What is needed for which kind, and what a listing cannot tell: [tarchive](../tarchive/README.md#who-does-it).

### Into an archive

With an archive in the other panel F5 copies the marked entries, else the highlighted one, into the folder shown there. The line of the box has the title of that panel
(`/path/a.zip/docs`); left as it is it means the archive. Any other text means a real folder, as ever: the archive in the other panel is the only one that can be chosen.

* **Something is there already**: one question before anything is done, `3 files are in the archive already: a, docs/b, docs/c. Replace them?`, five names at most. No is the default and does nothing
  at all, nor does Esc. There is no answer for single files: unmark them. Folders that are on both sides come together. A file never replaces a folder, nor a folder a file.
* **Yes is for those files only.** When others are to be replaced by then, because something has changed, you are asked again.
* On Windows and macOS a name that differs from one in the archive only in its letters (`A`, `a`) is refused: it could not be unpacked beside it.
* All or nothing: a file that cannot be read or packed, or that gets another size meanwhile, is a reason in a box, and the archive is as it was. Not seen is a file that another program writes to
  meanwhile and that keeps its size: the copy may be half old and half new then, as with any copy.
* The archive itself, and a folder that holds it, cannot be copied into it. From one archive into another: copy it to a folder first.
* When it is done, the marks go, and both panels are read again.

**F6 moves into it**: the same, and then the sources are deleted. What they are is noted before they are packed, and only when the new archive has been tested, compared and put in its place,
kfm deletes what is still that: the same file, its size and its times.

* A source that was changed meanwhile stays, and the list at the end says both: `it is in the archive now; source kept: it changed during the move`. So does one that cannot be deleted. Of a folder to which
  something came, or from which something went, all stays; of one in which a file was written to, that file.
* After an Esc, a No, or any fault before that, no source is touched. Esc while the sources are deleted: they are all in the archive, and the list names those that are left.
* Refused before anything is packed: a folder with a pipe, a socket or a device in it, for these do not come out of an archive again; one with a mount point in it, or with a folder that you may not write to; a source whose folder you
  may not write to; what F6 refuses elsewhere.
* **What an archive does not keep**, and what is gone with the source: ACLs, extended attributes, alternate data streams and attributes of Windows; that two names were one file (a tar keeps it, when both go into it at once). A zip and a 7z
  have no owners, on Windows no rights either; a tar has whole seconds only. To keep these copy with F5, and delete by yourself.

### A new archive

Alt+F5, or File, `Pack...`, packs the marked entries, else the highlighted one, folders with all that is in them, into a new archive. The box offers the other panel's
folder (this one's, when an archive is shown there) and the entry's name, for several that of their folder, with `.zip` behind it, `.tar.gz` without 7-Zip.

* **The ending is the format.** The row under the line names those that work here, such as `.zip .7z .tar.gz .tar.xz .tar.zst .tar.bz2 .tar`; `.tgz` and the other short ones do too. With no ending, another
  one, or one whose program is missing, a box says so and nothing is made.
* A name without a folder is one in this panel's folder.
* **A file of that name is there**: `a.zip is there already. Replace it?`, and No is the default. After a Yes the old file stays until the new archive is made, read by its tool
  and compared with the sources; then it takes its place at once, with the rights of the old one. A file that comes under that name while kfm packs is never replaced: a box says so.
* All or nothing, as [into an archive](#into-an-archive), and the same is not seen. Esc leaves no archive behind.
* Refused: an archive that a panel shows, a file among the sources, a name below one of them (`x` into `x/a.zip`), a folder of that name, a file with two names (hard links) or of another user.
* When it is done, the marks go, and both panels are read again. From an archive's panel: copy it to a folder first.
* Some terminals, mintty among them, may not send Alt+F5: use the menu.

### Out of an archive

| In | Key | Does |
|---|---|---|
| an archive | F3 | shows a file: it is unpacked into a temporary folder, which is removed when the viewer ends |
| an archive | F5 | copies the marked entries, else the highlighted one, folders with all that is in them. The box is that of [Copy](#copy-f5): a folder, or for one entry a new name |
| an archive | F6 | the same as F5, and what came out whole is then deleted from the archive, all at once |
| a folder | Alt+F9, or File, `Unpack...` | unpacks the marked archives, else the highlighted one, whole. With `Each into a folder of its own` (on when there are several) `a.tar.gz` goes into a folder `a`, a file without a known ending into `NAME.unpacked` |
| both | File, `Test archive` | reads all of the archive and says whether it is whole. Nothing is written |

* Some terminals, mintty among them, may not send Alt+F9: use the menu.
* Any file can be tried, whatever its name; one that is no archive is listed with the reason.
* **What is there already** in the target is asked about as in [Conflicts](#conflicts), for each archive anew. A folder that is there is merged with the new one.
* **Only what is whole goes to its place without a question.** Everything is unpacked beside it first, in a folder `.kfm-un-…` in the target, and compared with
  the archive's list. A damaged file, an encrypted one (kfm asks for no password), a device, and a name that leads out of the archive (`../x`) are
  not copied: a list at the end says which and why. For a folder in which something is damaged or missing kfm asks, and the answer is No unless you say Yes; then
  it is copied as it is, the damaged file too.
* What was copied or unpacked whole loses its mark; the rest keeps it.
* **F6 deletes from the archive only what is whole in the target**, and only after all is there. An entry with any word against it stays in the archive: one that was skipped, or a folder in which something was skipped, one that could not be placed,
  a folder that was copied with something missing, and all of them after an Esc. What is below such a folder stays with it. Two more stay, and the list says so: a link in a zip or a 7z (nobody can say where it leads, so
  kfm cannot compare it), and an entry that the archive has more than once (only the last one comes out). F5 copies both.
* When the archive cannot be changed then, or is another one by that time: `The files are copied. They are still in the archive: REASON`. Nothing is lost, and the marks are gone, as after F5. Where nothing can be deleted
  from an archive, a `.rar` for one, F6 says so before its box. The owner, and the set-uid, set-gid and sticky bits of a file do not come out.
* From an archive into another one: copy to a folder first. The box says so, and takes a folder.
* Several archives: one that is damaged does not stop the others, and there is one list at the end. Esc stops all; what is in its place by then stays.
* `Test archive` finds a wrong check sum and an archive that is cut off. A plain tar has no check sums of its files' contents: a
  changed byte there is not found. An encrypted archive is never called whole: it cannot be read without its password.

## Servers: Ctrl+F

Ctrl+F, or `Connect to a server...` in the menu Command, asks for a server and shows its files in the panel, over ssh. In this version you can look at files
there and copy them here. Nothing at the server can be changed yet.

| Typed | Goes to |
|---|---|
| `host` | the home folder there; the user's name is the one that ssh would take |
| `me@host` | the home folder of `me` |
| `me@host:/srv/www` | that folder |
| `me@host:2222:/srv` | with a port |
| `[::1]:/srv` | an address with colons |

`cd sftp:me@host:/srv` on the command line does the same. The folder begins with `/`; `~` is not known. In it a `%` is written as `%25`. Ctrl+F offers the last
server of this session again.

* **ssh logs in, as in a terminal**: with your `~/.ssh/config` (names, ports, keys, `ProxyJump`), your keys and your agent. Some things kfm
  sets itself, whatever the settings say: no forwarding, no shared connection (`ControlMaster`), no `RemoteCommand` or `LocalCommand`, and the key of a host is always checked.
* **A server seen for the first time**: a box shows its name, the kind of its key and the fingerprint. After a Yes ssh writes the key into `known_hosts`. No is the
  default. With a jump host there may be two such boxes.
* **The key of a server has changed**: kfm refuses, and the box says which line of `known_hosts` has the old one. There is no button to go on.
* **A password, a pass phrase, a code**: a box with the words of ssh and a line of stars. Esc ends the login. A wrong one: a box with the reason, and you begin again.
* **Who can read the password**: kfm keeps it in its memory until the panel leaves the server, so that it does not ask again when the connection has to be made
  anew. It is in no file and no list of processes. An administrator can read the memory of a program, and on Windows any program of yours can; another ordinary
  user cannot. A key with `ssh-agent` avoids all of this. A one-time code is not kept.
* **What works**: moving around, the orders, marks, quick search, F3, F5 from there into a folder here, Space and Ctrl+L (the server counts),
  bookmarks, Alt+Down, Ctrl+U. Each panel has its own connection.
* **What does not work yet**: F4, F6, F7, F8, F5 to the server or from it into an archive. A box says so.
* **F5**: a file is there when it is whole. What could not be read there, or changed meanwhile, is listed with its reason.
* **A link to a folder** is entered under its own name, and `..` leads back to where you came from. F3 on a link says where it leads.
* **Commands you type** run on this computer, in the folder that the panel showed before. At `/` `..` leads back to that folder.
* **When the connection has gone**, the next Enter, Ctrl+R, F3 or F5 makes a new one. If the server is not reached, a box says so and the panel keeps its rows. Something
  that was under way is not repeated by itself. An Esc in a slow folder or in F5 ends the connection too.
* **The server** needs `sh` and the usual file tools, GNU's or not. One that allows sftp only does not work yet.

## Quick search

Ctrl+S, or Alt plus a typable character (a letter, a digit, punctuation,
Space; the character itself is the first one of the prefix, `Alt+A` is `A`),
starts it in the active panel. Alt+X (quit), Alt+. (dot names) and Alt+P / N /
H (the command line's history) do not
start it. While it runs the mini status's entry row shows `Search: PREFIX` in
place of the focused entry (the other panel's status is its own) and the keys
go to the search first.

| Key while searching | Does |
|---|---|
| a printable character (ASCII, a space, UTF-8, or an Alt key's) | extends the prefix; the focus goes to the first row in display order whose name starts with it |
| Backspace, Ctrl+H | shortens it; the focus goes to the first match of the shorter prefix (from the top); an empty prefix leaves the focus where it is, the search stays on |
| Ctrl+S | the next match after the focus, wrapping to the first; nothing for an empty prefix |
| Esc | ends it, the focus stays |
| Enter | ends it and does Enter on the focused row (a folder: in) |
| Up Down PgUp PgDn Home End, Tab, an F key, Ctrl+C, Ctrl+R and any other key, a mouse press (click) | ends it, then does what it always does |

* The compare is by bytes and literal (no glob, no pattern: `*`, `?`, `[`, a
  leading `-` or space are characters), against the names as displayed in the
  panel's order (dirs first, a reversed sort, ...). `..` never matches. A
  character after which no row matches is not taken: the prefix and the focus
  stay (MC beeps).
* **Case**: where the folder ignores case (Windows file systems, the default of macOS) the compare
  ignores it too.

## The command line

The line under the panels holds the prompt `DIR$` of the active panel (`~` for `$HOME`; a long
folder is cut from the left with `…`) and what you type. The panels keep the focus; kfm routes
the keys (E = the line holds text):

| Key | Does |
|---|---|
| a typed character (ASCII, UTF-8) | goes into the line — but `+` `-` `*` and Space while the line is empty stay the panel's (the masks, the mark). A typed byte that is not UTF-8: refused (a message box) |
| ← → Home End Backspace Del Ctrl+← Ctrl+→ Ctrl+Y | edit the line while E; else the panel's (Backspace on an empty line: up one folder) |
| ↑ ↓ PgUp PgDn Ins, Tab, the F keys | always the panel's / kfm's |
| Shift+Ins, a bracketed paste | into the line at the cursor: a TAB becomes a blank, other control characters are dropped; a paste with a line break (CR, LF) or a byte that is not UTF-8 (or a character the line would show as `?`) is refused whole, with a message box |
| Enter | E: run the line (below); blanks only: the line emptied and the panel's Enter. Not E: the panel's Enter — a folder or an [archive](#archives): in; an executable file (an x bit): `./NAME` run as a command |
| Ctrl+X p / Ctrl+X t | the focused name / the marked names (none marked: the focused one) inserted at the cursor, each quoted by `printf %q` and followed by a blank (MC); names that do not fit in the line's room are refused whole (a message box), never cut. Ctrl+X Ctrl+P / Ctrl+X Ctrl+T: the other panel's. Ctrl+X and any other key: nothing; a click, a paste, a resize or a quick search after Ctrl+X ends it |
| Alt+Enter | the focused name, as Ctrl+X p (where the terminal passes it: Windows Terminal and conhost take it for full screen) |
| Alt+P / Alt+N | the history: the previous / next command on the line; after the newest the line's own text comes back |
| Alt+H | the [list of commands](#places-and-commands-altdown-alth) (the newest first): Enter or a double click puts that command on the line, Esc or Ctrl+C nothing; Tab: the next list |
| Ctrl+C | empties the line; never quits. During a quick search it only ends the search |

The terminal cursor stays at the line's edit position while a panel has the focus (as in mc).

**Running**: Enter puts the text into the history (this session only) and
empties the line; the terminal is handed over and `bash -c TEXT` runs in the
active panel's folder in the foreground (Ctrl+C is the command's; aliases and
functions of your shell do not apply). Its output stays on the main screen
(Ctrl+O). Back in kfm the active panel's mini status shows `Exit status N`
(`Not run` when nothing ran: the folder was removed meanwhile — a message box
says so — or the terminal could not be handed over) until the next key or click, and both panels
are read again: the focus stays on its name, the marks on the names that
still exist, a folder that is gone goes to its nearest parent (as Ctrl+R).
The child gets the environment kfm was started with: kbool's own exports
(`KBOOL_HOME`, and the `LC_CTYPE=C.UTF-8` kbool sets when `LC_ALL`, `LC_CTYPE`
and `LANG` are all empty) are not passed on; its `OLDPWD` is the panel's
previous folder (unset before the panel's first change).

**`cd`** is not run: a lone `cd` moves the active panel (a message box when
the folder cannot be read; the panel stays). The words after `cd` are split
and quote-removed first, as bash reads them (`'single quotes'`, `"double
quotes"` with `\"` `\\` `\$` `` \` ``, `\X`), then bash's rules apply to the
values: a first `--` is skipped; no word: `$HOME`; `-` (quoted or not, after
`--` too): the panel's folder before its last change (none yet: nothing); a
`~` that starts the word unquoted, alone or before `/`: `$HOME` (unset or
empty: run as a command); a relative folder is looked up in `CDPATH` as bash
does (each `:` entry in turn, an empty entry or a relative one from the
panel's folder; not for `.` `..` `./…` `../…`), then from the panel's folder.
On the Windows runtimes `\` is `/` in a folder, and `C:`, `C:/…`, `C:\…`,
`//host/…`, `\\host\…` are absolute; a drive-relative `C:x` and a lone `//`
run as a command. Anything else — an option (`-x`, `"-P"` before `--`), two
words, `$VAR` or `$(...)` (also in double quotes), a glob, `;` `&&` `|`, a
comment, `~user`, a `~` elsewhere unquoted (`a=~/x`), `cd ''` — runs as a
command (in a child, where `cd` changes nothing).

**`--cwd-file FILE`** (what `fm` uses): the active panel's folder and a NUL are written
to FILE at the start (the folder the session really starts in) and whenever it changes (a Tab, a `cd`, Enter on a
folder, Ctrl+U), with no fork and no trap, so the file is right after F10 /
Alt+X, the end of the keys, and a `kill -INT` / `-TERM` / `-HUP` alike (it
may hold the last folder after a crash too). FILE is refused (255, one line
on stderr) when it is empty or exists and is not a regular file (a folder, a
FIFO, a device; `/dev/null` is allowed); it is created (or emptied) with the
start folder only once the folders and the terminal are fine, and a failed
write then is a refusal too. A caller's `noclobber` does not stop the writes.
The wrapper [`examples/kfm.bash`](examples/kfm.bash) defines `fm`, which runs
kfm with a temporary FILE and `cd`s your shell there (a shell under `set -e`
too: kfm's status comes back after the `cd`).

## View and edit: F3, F4, Shift+F4

The program runs as a command line does: in the active panel's folder, with the terminal; back in
kfm both panels are read again, the highlight and the marks kept. No `Exit status 0` is shown (any
other status is).

| Key | Does |
|---|---|
| F3, a click on `3View` | on a file (or a link to one): `${PAGER:-less}` with the file's name; on a folder (or a link to one): goes in, as MC's F3 does; on `..`, a device, a pipe: nothing; a link to nothing: a message box |
| F4, a click on `4Edit` | on a file: `${VISUAL:-${EDITOR:-vi}}` with the file's name; on `..` or a folder: nothing; no such command: a message box (`Cannot edit: X was not found`) |
| Shift+F4 | an input box `New file` (a file name, empty at the start); the editor then runs on that name in the active panel's folder and makes the file. Cancel, Esc, an empty name, `.`, `..` or a name ending in `/`: nothing. No editor: the message box comes first, the name is not asked |

`$PAGER`, `$VISUAL` and `$EDITOR` are split into words at blanks (any run is
one separator; no quote removal, no expansion, nothing is `eval`ed: `PAGER='less -R'`
works, `EDITOR='code -w'` too); a value that is itself an executable file is
one word (a path with blanks). The first word is found by `type -P` (a path:
must be an executable file). The file's name is the last word, one argument
(`printf %q` into the `bash -c` text), written `./NAME` when it begins with `-`
or `+` (an option, vi's `+cmd`): a name with blanks, a newline, quotes,
`$(...)`, a glob or non-ASCII bytes reaches the program unchanged.

No pager found (no viewer set, and `$PAGER` or `less` is not a command): `bin/fvdlg --textbox
NAME 0 0` in a separate process, from
`$KBOOL_HOME/bin` if it is there, else from `PATH`, else a message box. Its
status is not shown. fvdlg's text box takes files up to 1 MiB;
a file it refuses (larger, or not text) ends it with its message on the main
screen and status 255, which kfm does not tell from Esc: Ctrl+O shows the
message.

### Programs set in kfm

`programs.viewer` (F3) and `programs.editor` (F4, Shift+F4) of the
[settings file](#settings) go before `$PAGER`, `$VISUAL` and `$EDITOR`; empty,
or blanks only, they leave those as above. Set them in the menu (F9), `Options`,
`Viewer and editor...`: a box with a line for each, `[OK]` and `[Cancel]`.

* Nothing changes before OK; Cancel, Esc and Ctrl+C leave everything as it was.
  OK with no change writes nothing, unless a value still waits to be written.
* A line you leave as it was keeps its value byte for byte, also one the line
  cannot show whole (a line feed in it, more than 1024 characters).
* At OK the changed lines are checked from the top. An open quote: a message. A
  program that is not found: a question whether to keep it all the same (one
  settings file may serve several systems); it is asked once for a text while
  the box is open. After the message, No or Esc the box stays open on that line
  and nothing is stored.
* The box shows what another kfm has stored before it opened; a line you do not
  change keeps what another kfm stores while the box is open.
* When the settings are off or read only, or as root with a file that is not
  root's, OK says that the values hold for this session only. A write that
  fails is told at every OK, and the value waits for the next write.

The lines can be written into the file too, with no blank before the key or
around the `=`. If kfm has made the file already, keep its last line, `active=`.

    programs.viewer=less -R
    programs.editor="/opt/My Editor/bin/edit" --wait

Such a text is read like this:

1. A text that is itself an executable file is one word (a path with blanks).
2. Else it is split at blanks. `"` switches quoting on and off anywhere in a
   word and is dropped; `""` alone is an empty word; a `"` itself cannot be
   written. `'`, `$`, `~`, `*` and `\` are themselves: nothing is expanded or
   `eval`ed.
3. The first word is a command on `PATH` or an absolute path. A relative path
   counts as not found: kfm and the panel may be in different folders. On
   Git-bash, MSYS2 and Cygwin `X:/…`, `X:\…` and `\\…` are absolute too, and a
   `\` in the first word reads as `/`
   (`programs.editor="C:\Program Files\Some Editor\edit.exe" -w`).

In the file, `%25`, `%0A` and `%0D` in such a line stand for `%`, a line feed
and a carriage return. F3 or F4 with a program that is not found, or with an
open quote: a message box names the text and the menu item, and nothing is run,
neither `less`, fvdlg nor `vi` in its place. F3 on a folder still goes in.

## Copy: F5

F5 copies the marked entries, else the highlighted one; `..` is never one. A box asks `Copy NAME
to:` or `Copy 3 files and 2 folders to:`, with the other panel's folder in the line, selected.
Down on the line opens the targets used in this session. Esc, Cancel and an empty line do nothing.

| You type | Means |
|---|---|
| an existing folder, or a link to one | copy into it |
| one item, a name that does not exist, in a folder that does | copy it under that new name |
| one item, an existing file | copy over it, after the question of [Conflicts](#conflicts) |
| anything else | a message (`no such folder (F7 makes one)`, `it is not a folder`), nothing done |

A relative path starts at the active panel's folder. A `~` is an ordinary character. Links are
copied as links, modes and times are kept, and two names of one hard-linked file become two separate
files. A box shows the progress; Esc, Ctrl+C or [Cancel] stop
the copy ([Safety](#safety)). At the end both panels are read again, the copied entries lose their
mark, and a list says what failed, with [Retry failed].

## Conflicts

When names exist in the target, one question is asked before anything is copied: `3 of 120 files
exist in /x/y (2 inside folder d):` (macOS: `3 files exist in …`).

* **Overwrite all**.
* **Skip all** (the default): what the target does not have is copied, the rest stays.
* **Overwrite older**: only where the source is newer. A link on either side is skipped.
* **Ask for each**: a box for each file with the size and date of both sides: Overwrite, Skip (the
  default), Overwrite all and Skip all for the rest, Cancel.
* **Cancel** (Esc, Ctrl+C): nothing is copied, you are back in the panels.

A read-only file that would be overwritten is asked about again: `report.pdf is read-only.
Overwrite?` Yes, All, Skip (the default).

A folder that meets a folder is merged: the target keeps what only it has. A folder never
replaces a file, nor a file a folder: that item is refused and listed. A skipped file is not an
error; it keeps its mark.

## Move and rename: F6, Shift+F6

F6 moves the marked entries, else the highlighted one. The box, its line and its history are those
of F5, and one item may get a new name there. Shift+F6 renames the highlighted entry, whatever is
marked: `Rename NAME to:` with the name in the line; the highlight follows the new name. The
checks, the question of [Conflicts](#conflicts), Cancel, Retry and the list at the end are those
of a copy.

On the same disk kfm renames: nothing is read. To another disk it copies, compares, then deletes
the source ([Safety](#safety)).

## New folder and delete: F7, F8

**F7** asks `Create a new folder`. `a/b/c` makes the whole chain. A full path works too. The panel
highlights the new folder. A name with `.` or `..` in it, or one that exists, is refused.

**F8** deletes the marked entries, else the highlighted one, after asking: `Delete NAME?` or `Delete
3 files and 2 folders?`, with `Yes` and `No`. **No is the default**. `y` and `n` answer; Esc cancels.
For each folder that is not empty a second question asks whether to delete it with everything in
it: Yes deletes it, No skips it, Esc ends the whole delete. **Delete is permanent**: there is no
trash. A link is removed as a link; what it points to stays. kfm asks again before it deletes a
folder that holds a mount point (another file system).

## Settings

kfm keeps, for each panel, the list (full / brief), the order, reverse,
folders first, dot files and the folder, and which panel was active; and the
[programs of F3 and F4](#programs-set-in-kfm), set in the menu `Options`. No
mark, no command typed.

* The file: `$XDG_CONFIG_HOME/kfm/settings` when that variable is an absolute
  path, else `$HOME/.config/kfm/settings`, on every system.
  `KFM_SETTINGS=FILE` names another one; `KFM_SETTINGS=` (empty) turns the
  settings off. Without a usable `HOME` they are off. Headless
  (`--fv-headless`, `FV_APP_HEADLESS=1`) they are off unless `KFM_SETTINGS`
  names a file. As root with another user's `HOME` (`sudo kfm`) the default
  file is read, never written.
* Text, one `key=value` per line (`left.sort=size`, `right.dotfiles=0`; per
  side the keys `list`, `sort`, `reverse`, `foldersfirst`, `dotfiles`,
  `folder` and `places`; then `programs.viewer`, `programs.editor` and
  `active=left` / `right`). It is read as data, never as a script: known keys with known
  values count, in the first 256 lines; of a key given twice the last. In a
  folder's name and in a program's text `%`, a line feed and a carriage return
  are written `%25`, `%0A`, `%0D`. Only an absolute folder counts.
* Lines kfm does not know are kept as they are, after its own, so that an older
  kfm does not drop a newer one's settings: `name=value`, the name made of
  letters, digits, `_`, `.` and `-` (not first `.` or `-`), 16384 bytes at
  most. Comments and other lines are dropped, as are unknown lines that would
  not fit in the 256.
* Read at the start; written at once when a setting changes (the menu,
  Alt+., Ctrl+U), in place, so a symlink of yours stays one; its folder is
  made when missing. A write that fails is told once a session (at the OK of a
  box of `Options`: every time).
* Right before each write, and when a box of `Options` opens, the programs and
  the unknown lines are read again, so that another kfm's stay. A value set in
  a box that is still waiting to be written (its write failed, or the session
  does not write) is not read over: it is written at the next chance, also over
  a later one that another kfm has stored since.
  `active=` is the last line kfm writes and marks
  the end: from a file that starts with kfm's first line and does not have it
  (cut short, or another kfm is just writing it) nothing is taken then. A file
  you wrote yourself needs neither line. The panels' settings are not read
  again: two kfm at once, the last change wins.
* The folders and the active side are written with every such write and when
  the session ends (F10, Alt+X, the end of the keys), if the file does not say
  so already; a failure then is silent. They are not written on each change of
  folder, and not after SIGHUP or SIGTERM: a kill or a crash can lose the last
  folders, never a changed setting.
* `kfm` without a DIR opens both panels on the kept folders, the kept side
  active. A kept folder that is gone or cannot be listed: its nearest parent
  that can; when only a root is left of it, the current folder. With a DIR on
  the command line the folders are as given (`kfm .` for the current one);
  the other settings still apply.
* A kept folder on a network drive that does not answer can delay the start;
  `kfm .` does not look at it.
* **The places each panel has shown are in two more files beside it**, `FILE.places.a` and `FILE.places.b`
  (Alt+Down [shows them](#places-and-commands-altdown-alth)). `left.places=a` and `right.places=b` say which panel has which; Ctrl+U
  exchanges the two, so the places go with the folder. A file is a list of [trecentlist](../trecentlist/README.md):
  a folder's full path a record, with the name that had the highlight there, the last 50. A folder is
  recorded when you leave it (not one that you only passed through), at the first thing you do in it (a mark, a
  command, F3 / F4, a copy, move, delete or new folder), and both at the end. The files are read only when
  needed, never at the start. With the settings off, or with a settings file that is not a regular file, the
  places are remembered for the session only; with read only settings the files are read, never written. A
  file at one of these names that is not such a list is left as it is.
* **The [bookmarks](#bookmarks-ctrld) are in one more file beside it**, named after it:
  `~/.config/kfm/settings.bookmarks`, or `FILE.bookmarks` with `KFM_SETTINGS=FILE`. It is read at each
  Ctrl+D and written when you change the list, never at the start or the end. With the settings off, or with a
  settings file that is not a regular file (`/dev/null`), the bookmarks hold for this session only. As
  root with another user's `HOME` the default file is read, never written; what you change
  holds for this session. A change that cannot be written is told and stays until kfm ends.

## Screen size, ASCII, colours

kfm works on **40 x 12** and up: every box fits with its frame and buttons; in
a question a name too long is cut, never the question's end. The key list's
rows wrap on a narrow screen, F8's note has a short form on a low one.

Below that, or while an open box is larger than the screen after a resize, a
**cover** lies over everything: `The window is too small` and `NNxNN, needs
NNxNN`. Keys, clicks and pastes are dropped (not kept); only a resize counts,
Esc and Ctrl+C, which close an open box (the cover says `Esc closes the box`),
and, with no box and no job, F10 and Ctrl+C, which quit. A running job goes
on; a question waits.

After a resize open boxes are centred again, what was typed, the focused
button and a list's place kept; the panels keep the focused entry in sight,
the marks and the command line's cursor.

* `FV_ASCII=1` (and a locale without UTF-8): the frames are `+ - = |`, a cut
  is marked `~` (not `…`), work going on `...`; kfm shows no character of its
  own beyond ASCII (names keep theirs: what cannot be drawn shows as
  `?`).
* `FV_COLORS=16` (else what the terminal has): the panel's colours
  map to the 16 standard ones; file, folder, executable, marked, focused and
  focused marked stay apart and readable.

## Environment variables

| Variable | Does |
|---|---|
| `KFM_JAIL=DIR` | kfm's changes (F5 to F8; not your commands or your editor) stay inside DIR, checked on the real folders; a value that is not an absolute path of a folder refuses every change |
| `KFM_SETTINGS=FILE` | the settings file; empty: no settings |
| `XDG_CONFIG_HOME`, `HOME` | where the default settings file is ([Settings](#settings)); `HOME` also serves `~` in the prompt and `cd` |
| `PAGER`, `VISUAL`, `EDITOR` | the programs of F3 and F4 when the [settings file](#settings) names none |
| `CDPATH` | searched by `cd` on the command line, as bash does |
| `TMPDIR` | where F8 makes a scratch folder once, to try what `rm` can do (else `/tmp`) |
| `TERM` | empty or `dumb` counts as no terminal |
| `KFM_FORCE=1` | start although `TERM` is empty or `dumb` |
| `FV_TTY` | the terminal (default `/dev/tty`) |
| `FV_ASCII=1` | frames and marks in ASCII only |
| `FV_COLORS=16` or `256` | the number of colours |
| `FV_ESC_TIMEOUT` | the seconds a lone Esc is waited for (0.1 suits ssh) |
| `KBOOL_IMAGE=off` | load kbool without the saved load image (a slower start) |

## Exit status

| Status | When |
|---|---|
| 0 | you quit (F10, Alt+X) |
| 255 | a refusal, with one `kfm: …` line on stderr: an unknown option, a folder that is not one, more than two folders, no terminal, a `--cwd-file` that cannot be written, a start inside a running fv application; also the end of the key input without a quit (headless runs) |
| 130, 129, 143 | SIGINT, SIGHUP, SIGTERM from outside; the terminal is restored |

## Safety

What kfm does with your files when something goes wrong.

* **A copy that is cancelled or fails leaves nothing half written.** Everything is first copied
  into a folder of kfm's own, `.kfm-job-…`, inside the target. Only whole files are then renamed
  into place. A cancel before that step leaves the target as it was. A cancel during it leaves the
  items already placed complete, and the rest absent.
* **An overwrite replaces the old file only when the new one is complete.** It is one rename: at
  any moment the target holds the old file or the new one. kfm replaces only the file it asked
  about: one that changed meanwhile stays and is listed.
* **A move to another disk deletes a source only after the copy was compared.** Every entry of the
  source must be in the copy with the same kind and size. **Contents are not compared.** When
  something was skipped, refused or failed, the source stays and the list says so.
* **A cancelled move leaves every file whole in at least one place**, and the list says which.
* **Delete is permanent.** A cancel stops it: what is deleted by then is gone, the rest stays.
* **A killed kfm** (a closed window, `kill`, also `kill -9`) also ends the running tool, and the
  `.kfm-job-…` folder is removed. After a power cut, or when something stops kfm's helper process
  too (Windows Terminal may, when its window is closed), such a folder may stay: it can be deleted. Look into both sides of a move that was cut
  short before you delete either. `.kfm-un-…`, the folder for what comes out of an archive, is removed in the same way and may
  stay in the same cases.
* **The jail.** With `KFM_JAIL=DIR` kfm's own changes (F5 to F8) stay inside DIR. It does not hold
  back a command you type, or your editor.
* **Whoever can write the settings file chooses what F3 and F4 run**
  (`programs.viewer`, `programs.editor`). A folder kfm makes for it is yours
  alone (mode 700); a file you name with `KFM_SETTINGS` or `XDG_CONFIG_HOME` belongs where others
  cannot write. As root, kfm takes no program from a settings file that root
  does not own, however the file was named, and leaves those lines as they are;
  the panels' settings are used. A file that is not there yet becomes root's.

A few rare cases stay open (a file written in the split second between the last check and the
rename, a mount of the same device, Windows folders replaced during a job). They are listed in the
[internals](#internals).

## Windows notes

Git-bash, MSYS2 and Cygwin.

* **Links.** A link is copied as a link, or the item fails with a message. It never turns into a
  copy of what it points to. MSYS2 and Cygwin cannot make a link whose target does not exist at
  that moment, so a dangling link may fail there.
* **Drives.** Alt+F1 and Alt+F2 list the drives of the left and right panel. mintty does not send
  them: use F9, then Left or Right, then `Drive...`. The same for Alt+F5 and Alt+F9: F9, File, `Pack...` or `Unpack...`.
* **Alt+Enter** is full screen in Windows Terminal and the classic console; use Ctrl+X p.
* **Ctrl+C** is a key in kfm: it clears the command line and cancels a job. Checked in Windows
  Terminal, the classic console and mintty with Git-bash. **In MSYS2 with runtime 3.6.9** (`uname -r`)
  a Ctrl+C never reaches kfm: use Esc for boxes and jobs, Ctrl+Y to empty the line. Git-bash and
  Cygwin with runtime 3.6.10 are not affected.
* **The VS Code terminal** keeps some keys for itself: F1, F3, Shift+F6, Ctrl+PgUp, Ctrl+PgDn (F5 and F6 are on
  its list too: `terminal.integrated.commandsToSkipShell`). The F9 menu has the same actions; Enter and Backspace
  go into a folder and up. A right click there also pastes the clipboard into the command line
  (`terminal.integrated.rightClickBehavior`). In its default colours the frame of a box cannot be seen, and
  marked names are white, not red.
* **A key right after a resize.** In Windows Terminal and the classic console a function key pressed
  while the window is being resized may arrive in pieces (`OP` on the command line). The console loses
  the bytes before kfm reads them. Press the key again.
* **Names.** `\` reads as `/`. Windows folds case, and `prog` also names `prog.exe`; kfm refuses a
  copy that would put one over the other.
* **Speed.** Starting a program costs much more on Windows than on Linux, so a folder read, a copy
  or a delete takes longer. A copy of more than 50 entries counts its progress by batch.

## Speed

Measured by kbool's bench on a CI Linux host, 80 x 24 screen (run 51719420290, a slow host; other
runs are about 20 % faster). Windows and macOS are slower. The rows of archives are from run 53103002308 (Ubuntu host);
on a Windows laptop with Git-bash they take three to five times as long: opening 1 to 2 s, F5 2 to 3 s, F6 out of a tar.gz 4.4 s.
A change packs, tests and compares the whole archive, so a big one takes longer.

| What | Time |
|---|---|
| start to the first frame | 0.25 to 0.3 s |
| a Down inside the page | 6 ms |
| PgDn (names in ASCII / Cyrillic / CJK) | 14 / 17 / 24 ms |
| switch panels (Tab) | 30 ms |
| open a folder of 1 000 files | 0.08 s |
| open a folder of 10 000 files | 0.36 s |
| open a folder of 100 000 files | 4.2 s; Esc stops it within about 0.3 s |
| sort 10 000 files by size | 0.24 s |
| copy 1 000 small files | 0.5 s (`cp -r`: 0.04 s) |
| copy 10 000 small files | 1.3 s (`cp -r`: 0.35 s) |
| open an archive of 1 000 files (zip / tar.gz) | 0.2 s, the first one after the start 0.45 s |
| open a zip of 10 000 files | 0.75 s |
| F5 of one file out of an archive of 1 MB | 0.6 s |
| F5 of one file into it | 0.5 s |
| F6 of one file out of it | 0.95 s |
| idle, CPU used in 10 s | 0.07 s (Git-bash, Cygwin: 0.125 s; MSYS2: 0.19 s) |

## Limits

kfm does not have:

* an internal viewer or editor (F3 and F4 run yours; without a pager F3 shows text files up to
  1 MiB in a box);
* a way to edit a file in an [archive](#archives) (F4), to copy from one archive straight into another, to open an archive in an archive, to change a `.rar`, or to give a password;
* changes of files at a [server](#servers-ctrlf), a copy to one, F4 there; servers without a shell (sftp only), and ftp;
* a trash: delete is permanent;
* editing of owners, groups or permissions, or creation of links;
* bookmarks for a pair of folders or for a command: one is one folder;
* a user menu (F2), a file search, a folder compare, a directory tree;
* automatic refresh: Ctrl+R reads a folder again;
* name order by the rules of your language: names sort by bytes;
* a compare of file contents;
* settings for colours or keys, or a kept command history;
* your shell's aliases and functions: a command runs in `bash -c`.

The programs of F3 and F4:

* kfm waits for the program. One with a window that stays until the window is
  closed holds kfm that long.
* One that returns at once, as `code` does, has a problem with F3 on a name too
  long for Git-bash, MSYS2 or Cygwin: it is given a temporary copy, which is
  removed when it returns. Set `code --wait`.
* F3 and F4 use the programs kfm read last: at the start, when the box opens,
  and before each of its writes. A change of the file, by hand or by another
  kfm, counts from then.
* A value whose write failed is written later over one that another kfm has
  stored meanwhile.
* The settings file has no lock: of two writes at the same instant one can be
  lost.

---

# Internals

The sections below are for work on kfm itself. The plan, its safety rules (S1 to S12) and its
decisions: [docs/dev/fm/PLAN.md](../docs/dev/fm/PLAN.md).

## The unit

The unit is `fv.fm.sh` and five parts, which it loads. All functions are called `fv.fm.*`, whatever
file they are in. A part is not a unit of its own: `kk.uses fv.fm`, never `kk.uses fv.fm.box` alone.

| File | In it |
|---|---|
| `fv.fm.sh` | the state, the classes and their bodies, the panels, the screen, `fv.fm.main` |
| `fv.fm.panel.sh` | the panel model, details on demand, the painter, navigation, marks, counting, quick search, the command line, F3 / F4 |
| `fv.fm.ops.sh` | path checks, the questions of F7 and F8, the jobs, verify and errors, delete |
| `fv.fm.copy.sh` | copy, long names, conflicts, move and rename |
| `fv.fm.plug.sh` | plugins, the gate with the handler of the panel's keys (`fv.fm._pAct`), F5 out of a plugin, whole archives |
| `fv.fm.box.sh` | the menu, the key list, the settings and their box, bookmarks, places |

`fv.fm.main ARG…` is the command's face. Classes: `TFmApp` (TApplication:
the key bar, the desktop, Tab, the Ctrl+C key), `TFmWindow` (TWindow: a
panel's frame, no shadow, the title cut from the left), `TFilePanel`
(TListViewer, `Dir`, `Num`: the item rows), `TFmBar` (TView, `Num`, `Part`:
a panel's column titles or its mini status), `TFmPrompt` (TView, the
prompt), `TCmdLine` (TInputLine, the command line: its own palette, entry 8
of the app palette for all five colours, as kfm's panel colours own
entries 16-23; its HandleEvent is TInputLine's with `sfSelected` on for the
call only), `TFmRecent` (TDialog: the window of the places and of the
commands, its HandleEvent has the keys), `TFmProgress` (TDialog: a job's progress box,
Ctrl+C cancels, Enter does nothing; `TFmApp`'s Idle and GetEvent poll the job behind it: "The
job runner"), `TFmErrors` (TDialog: the end-of-job error list, Ctrl+C closes
it: "Verify and errors"), `TFmConflict` (TDialog: a copy's questions, "Conflicts"),
`TFmSettings` (TDialog: the box of a group of settings, its `Valid` asks about
a program; a row of the table `__FV_FM_CFGT` is a field, a row of
`__FV_FM_CFGG` a group and its menu item). `bin/kfm` starts from a load image (`kk.image --background
fv.fm`) with the start set eager (`kk.lazy --eager`).

**Bookmarks.** Ctrl+D (`fv.fm._books`) loads the unit [fv.bookmarks](../fv.bookmarks/README.md) at its first use in a
session and makes one `TBookmarks`, which lives until the session ends. The first two of these functions
know nothing of bookmarks and serve any list of places; the last two give a plugin a file for its own list:

| Function | Does |
|---|---|
| `fv.fm._place N` | `REPLY` = panel N's place as text: its folder, in a plugin's panel `NAME:PLACE` |
| `fv.fm._goPlace N TEXT [ENTRY]` | panel N goes there, the highlight on ENTRY when it is shown: a folder by its absolute path, or `NAME:DATA` of a plugin; any other text is a message (a `NAME:` that no plugin has says so); where the panel is already, only the highlight moves (but a folder that is gone is told). rc 1: the panel stayed, `REPLY` = `text` (no place), `plugin` (the plugin did not come there), `gone` (no folder there) or `denied` |
| `fv.fm.bookmarkFile [NAME]` | `RESULT` = the file of kfm's bookmarks, with NAME (`[a-z][a-z0-9]+`) of a list of its own beside it, `settings.bookmarks.NAME`; empty: no session runs, or it keeps nothing. rc 2: another NAME |
| `fv.fm.recentFile NAME` | `RESULT` = the file of a plugin's own list of recent things, `settings.recent.NAME`; NAME is needed; empty and rc 2 as above; `REPLY` = `readonly` when the settings are read only, else empty |

**Places.** A panel's places are a `TRecentList` (`fv.fm._rcObj`, made at the first need), recorded by `fv.fm._go`
(`_rcLeft`, thinned), by `fv.fm._did` at the first thing done in a folder and by `fv.fm._rcEnd` at the session's end.
`fv.fm._rcRows N ARRAY` gives the rows the window shows (the place shown just before first, the present one
never) and `fv.fm._goPlace` goes to one.
A plugin's place is recorded the same way, with its title as the record's label (cut to 200 characters, and by bytes so far that the record keeps its entry), which is
what its row shows; a label of the file counts only for a value `NAME:...`. The texts of such places say nothing
about the way, so the caller of `_rcLeft` names it: the plugin's `Enter` is `down`, its `Up` with rc 0 is `up`, all
else `jump`, into a plugin and out of it too. Ctrl+D proposes the title as the name of a bookmark.

**The window of the places and commands.** `fv.fm._recents N places|cmds` is the loop over the lists (Tab: the
next one, round): the panel's plugin's own lists when it has any, the places, the commands. `fv.fm._rbox N TITLE EMPTY ROWS [NOTE]` shows one (a `TFmRecent` with a `TListBox`) and returns the
chosen record's index (rc 1: nothing, 3: Tab). ROWS is value, label, extra a record, so a list of a plugin's own can
use the same window; the caller's `__fvm_rcut` cuts a label to the row (`fv.fm._nm`, or `fv.fm._nmid` for paths).
The note under the places comes from `fv.fm._rcWhy`, under a plugin's list from its `reason` (`fv.fm._rcNote`).

**Double clicks.** `TFmApp.GetEvent` gives every mouse press to `fv.fm._press`, which drops the second and
third press of a double or triple click whose first one came to another window (the modal view that runs, or the
application). Without it a double click on a box's Ok would run the program in the panel under it. A press on
the same cell counts as the second one while kfm has *waited* for input no longer than the double click's time:
clicks made while kfm lists a long folder are read late, and fv.drivers takes them for single ones. The marks of
one window do not hold for the next: a box writes the key `FmPr` into the data of its own view.

**Idle.** The event loop is fv.app's: `TFmApp.GetEvent` reads a key with a
timeout, `TFmApp.Idle` runs when none came. The timeout is fv.drivers' 0.05 s.
After 20 reads in a row without an event (about a second) kfm is quiet and
waits 0.25 s, so it wakes a fifth as often; an event or a resize brings 0.05 s
back. The long wait is not used while a job runs, with `FV_IDLE_TIMEOUT` set,
or for a read whose caller gave a timeout. A key and a signal end a read at
once. A resize only sets a flag, which a quiet kfm sees up to 0.25 s later (a
drag of the window's edge pays that once). `TFmApp.Idle` updates the key bar
only in the first idle tick after an event or a resize, after a command was
enabled or disabled, and while a job runs.

### Headless runs (tests)

`--fv-headless` runs without a terminal: `--fv-keys FILE` the key bytes,
`--fv-out FILE` the frames, `--fv-size WxH` the screen (80x24), as
`bin/fvdlg`'s. `--fv-times FILE` (the bench suite `kfm`, `tools/bench`) appends
the session's times to FILE as lines `NAME EPOCHREALTIME`: `loaded` (`bin/kfm`
only: its load is done), `frame` (the first event read returned: both panels are
painted, one key is read) and `exit`. The tests in `tests/` drive kfm this way; `006_Pty` runs it on a
real pty under util-linux `script(1)` where the runtime has one (Linux,
Cygwin, MSYS2; a SKIP elsewhere).

### Folders and navigation

* The listing comes from tdirectory's chunk API (`entriesBegin` / `entriesStat` / `entriesEnd`)
  with `LC_ALL=C` around the calls and `GLOBSORT=` set for the process by `fv.fm.main` (bash 5.3
  would else sort by an imported value).
* A link to a folder is entered with `cd -L`; a path is joined to its parent (`/` + `usr` is
  `/usr`, never `//usr`).
* The window title and the command line's prompt follow every change of folder. After Enter on a
  folder the page is centred on the focus only when the focus is restored by name (going up), as
  MC does.
* The drive list: `tdirectory.getLogicalDrives`. On POSIX runtimes Alt+F1 / Alt+F2 do nothing: MC
  has no drive menu there (its `cd /` and the command line cover it).
* A listing is read with tdirectory's `stat` per slice, so a folder read needs `stat` on `PATH`;
  everything else on the navigation keys is fork-free.
* Windows' own `find.exe`: when the first `find` on `PATH` lies in a `System32` or `SysWOW64`
  folder (a bash started with Windows' `PATH`), kfm looks its own tools up with those folders after
  all the others (`tpath.toolPath`; only the absolute entries of `PATH` are searched, for this and for
  `sort`). A command typed in kfm keeps the `PATH` kfm was started with.

### Marks

Each panel has the marks in two forms that always agree: the truth, `_marks`, keyed by **name**
(so a sort, a hide, a refresh or Ctrl+U keeps them), and the mirror `_mk` by row (what the list
view and the painter read). Every change goes through `fv.fm._markAt` / `_markAll` (the unit's
functions; `TFilePanel`'s `SelectItem` is one of their callers), which also keep a running count
and byte total per panel (`__FV_FM_MCN`, `__FV_FM_MSZ`), so the divider line costs nothing per
key; only a read, a sort or a hide (`fv.fm._view`) recount, once. A folder's counted size is in `_dsz`
(`fv.fm._dset`), next to the read's `_size`.

Cost: Ins, Space and a right click repaint the rows that change (`TListViewer`'s rule 4: the
marked row and the new focus row in one call when they are neighbours) and write the two-row mini
status once; a mask or `*` repaints the panel once. None of them forks, but Space on a folder.

### Counting

Space on a folder and Ctrl+L run `fv.fm._count`: a job of the [runner](#the-job-runner) with its own
kind of batch (`__TJ_Q` 4), the command of `tdirectory.statisticsCommand`: `find -P` over the paths,
whose `-printf`, or `stat` where there is none, prints a kind, a size and the blocks of each entry,
and `awk` adds them up (`tdirectory.statisticsRead` takes its lines), with a line every
500 entries for the box. On the Windows runtimes a `find` slower than `__FV_FM_SZW` (2 s) is given up
for the quick count of `TDIRECTORY_STATS_WAIT` (see [tdirectory](../tdirectory/README.md)), and so is
one that missed a name of more than 255 bytes. Only for such names two temporary files are written, and
no name is in the output, so no name can break it. `fv.fm._jquiet` polls the job for the first half second (`__FV_FM_SZL`) without a box; a
key typed meanwhile waits for the panel (the box, which would swallow it, then comes after 2 s), and an Esc brings the box, which cancels.

### Case folding and the quick search

Whether a panel's folder folds case (the quick search and the masks use it) is decided once per
read (`fv.fm._fold`, no fork) by [`tdirectory.foldsCase`](../tdirectory/README.md) with the panel's
names: the first listed name with a letter that has another case decides. Not known (no such name),
or an incomplete read (Esc while it was read): does not fold. A read forgets the answer; Ctrl+U
moves it with the folder. The compare lower-cases both sides in the locale.

A quick-search move repaints the old and the new focus row and the status row (rule 4), the page
only when the match is off it; no search key forks. The search is on while `__FV_FM_QN` is set
(the panel's number): the command line takes no typed character then.

### The command line and Ctrl+C

Design: [fm PLAN §7.1-§7.3, §7.5](../docs/dev/fm/PLAN.md). Row H-2 holds the prompt (a
`TFmPrompt`: a long folder cut by cells to two thirds of the row, a control or invalid byte in it
as `?`) and, from the blank after `$`, the `TCmdLine` (a `TInputLine`: FV's editing keys, wide
characters, a paste). The list of commands is the window above. The terminal cursor is kept at the line's edit position by naming the line
fv.views' cursor view (`fv.views.cursorView`), whose cursor shows while the focused view asks for
none and no dialog runs.

A command is run by `fv.app.dosShell -C DIR -- TEXT`; the history is a `TRecentList` without a file,
200 commands, made at the first one (`fv.fm._cmAdd`; F5's target line has fv.histlist's list 251). F3,
F4 and Shift+F4 run their program the same way ([fm PLAN §7.4](../docs/dev/fm/PLAN.md)); the
fallback viewer is a separate `bin/fvdlg` process, so fv.dlg is not loaded into kfm.

Cost: a typed character is TInputLine's fast path (one cluster, one row drawn); routing is a few
string compares per key; Enter forks the command's child (headless: also dosShell's `trap -p`)
and then reads both panels again, which forks tdirectory's `stat` per panel as any read does.

How Ctrl+C is a key: kfm sets fv.video's option `FV_VIDEO_CTRLC=key` for its start, so the
terminal's interrupt character is undefined while kfm runs (the saved terminal settings put it
back on every exit). A typed Ctrl+C is then the byte 0x03, not a signal. A signal from outside
still quits with the terminal restored: `kill -INT` (130), `kill -TERM` (143), `kill -HUP` (129).
kfm sets no trap of its own: a caller's INT / TERM / HUP handlers run as fv.video's exit table
says and are its own again after kfm.

Not checked yet: a native Windows console without a pseudo-terminal (conhost or Windows Terminal).
If such a console raises SIGINT anyway, counting SIGINT as the key there is the fallback.

### The panel model

Each panel N (0 left, 1 right) is plain data, with no class call per row:
the five arrays of `tdirectory.getEntriesInfo` (`__FMFV_<N>_name`, `_kind`,
`_size`, `_mtime`, `_mode`, with `..` appended last), the display order
`_ord`, the display names `_dn` (the panel's `List`), the marks `_marks`
(keyed by name) and their mirror `_mk` (by row: the panel's `Marks`). The
unit's own functions (`fv.fm._load`, `_refresh`, `_set`, `_mark`,
`_markAt`, `_markAll`, `_find`, `_focus`; contracts in `fv.fm.panel.sh`) keep
the focus and the marks on their names across a sort, the hidden filter
and a re-read. Navigation and marking are on keys.

A panel may show a plugin's entries, not files (`__FV_FM_PL[N]` set). The registry has a row per plugin: the unit
that brings it (`__FV_FM_PLU`), its class (`__FV_FM_PLC`), the endings of the names it opens at Enter (`__FV_FM_PLE`); `__FV_FM_PLA` is the
one that Ctrl+PgDn asks, and `__FV_FM_PLN` holds the menu item of one that connects to something (Ctrl+F). There are two: `arc`, archives
([fv.fmarc](../fv.fmarc/README.md)), and `sftp`, servers ([fv.fmsftp](../fv.fmsftp/README.md)); the unit of each is loaded when it is first needed, never at the start. The panel's folder `D[N]` is then `/dev/null/NAME`, a path that
cannot exist, so code that joins a name to it fails instead of working on a
real file of that name; what needs a real folder (a typed command, `cd`, the
prompt, the settings, a relative copy target) asks `fv.fm._base N`, and
`fv.fm._leave` goes back there.

A plugin is a class derived from `TFmPlugin` (the contract of each member is in
the comment above it). kfm calls a member through `fv.fm._plCall` only: stdin,
stdout and stderr are `/dev/null`, so a member answers by `kk._return`, not by
what it prints; a job it leaves open is ended. An expansion error in a member is
its rc 1; `exit` and `${X:?}` would end kfm. `fv.fm._plOpen N NAME DATA` gives a panel to a
plugin: `Open`, `Source`, `Read`, a look at the listing (`fv.fm._plBad`), `Title`, and only
then is the panel changed; a failure leaves it as it was. An object is closed
when its panel goes to a folder or to another object, and at the end of kfm,
after the settings and the places are written.

A member whose tool takes time (`Open`, `Read`, `Get`, `Test`, `Remove`, `MakeDir`, `Rename`, `Put`, `Pack`, `Count`) runs it in a job that it opens by
`$this.Job TITLE`, not by `tjob.new`: kfm's job box, without a terminal for the
tool (`tjob.new -t`), shown when the job, from its first tool on, runs longer than 0.3 s. The box shows the
tool's progress line (else what the plugin said, else the tool's name) and, for one
tool, the seconds it has run; for several, `N of M` and a bar. It takes Esc, Ctrl+C
and `Cancel` (a click or Alt+C); Enter and plain characters do nothing, other actions wait. A job the user has
cancelled (the end of the key input too) makes the member's status 2: the panel stays
as it was, nothing is said, and a second `Job` in the same call is refused.
`$this.Why` is one line about the tool that failed, for the member's reason.

Between its jobs such a member, `Connect` and `Pick` may ask the user: `$this.Ask TEXT TITLE` is a box with Yes and No
(No the default), `$this.AskSecret TEXT TITLE` one with a line that shows a star for each character. With a job open, or
after an Esc in the job's box, both answer 1 without a box. Keys and clicks from before the box do not answer it: all
input is dropped until a read has waited for more and found nothing (`fv.fm._ahead`); so what comes in one go with the
box, a paste too, is dropped. TEXT may be a server's: control characters are shown as `?`, and what does not fit goes with
a `…`. What was typed is in `RESULT` and nowhere else in kfm (`fv.fm._plWipe`; `088_PluginSecret.sh` looks through all
variables); a clipboard whose text is a part of it is emptied. Not in kfm's hand: what the terminal keeps, and the
memory of the process that reads the keys.

Ctrl+F, in any panel, and its menu item ask the plugin with a row in `__FV_FM_PLN` (of several the first in byte order)
for what to open: its `Connect`, on an object made for this alone. The active panel goes there as by `cd NAME:DATA`.
Without such a plugin the key does nothing, and neither the menu nor F1 names it.

A `Read` that fails with the word `away` in `REPLY` says that the other end is not reached now: the panel keeps its rows,
marks and place, and a box gives the reason. Without the word kfm looks for the nearest place above (`fv.fm._plStill`).

`Lists` gives a plugin lists of its own (`fv.fm._plLists`, asked once per window): Alt+Down opens the first one,
Tab goes on to the others, the places and the commands. Its rows come from the `TRecentList`'s `List`, Del is its
`Remove`, and Enter closes the window and hands the value to the plugin's `Pick`; kfm does nothing else with it.

In a plugin's panel Enter, `..`, Backspace and Ctrl+PgUp / PgDn ask the plugin
(`Enter`, `Up`), and Ctrl+R and the menu's Read again read its place anew
(`Read` gets the word `fresh`; marks, focus and top row stay). A command, F5 to
F8 and the end of a job never read a plugin, but when its own place was changed (F7, F8, Shift+F6, F5 and F6 into it, F6 out of it): then that is read again, without `fresh`, and the other panel when it stands on the same file (`fv.fm._plDone`). A place written `NAME:DATA` can be
gone to by `fv.fm._goPlace N TEXT` and by a typed `cd NAME:DATA`; `cd ./NAME:x`
is the folder of that name. When the panel's own object serves DATA (`Has`), it
only reads.

In a plugin's panel kfm's own view, edit, new file, new folder, delete, rename,
count, copy, move and names on the command line never run; a box says why
(`fv.fm._gate`, `fv.fm._can`). Where `Can` says yes the plugin's own member does it; so far that is `count`,
`view`, `copyout`, `test`, `delete` (`Remove`, after kfm's question), `mkdir` (`MakeDir`), `rename` (`Rename`), `copyin` (`Put`, F5 from the other panel), `movein` (`Put`, F6) and `moveout` (`Get`, then `Remove`, F6). What `Put` would replace it tells by rc 3 and does nothing; kfm asks, and
calls again with that answer, so a yes stands for these files only (`fv.fm._plAsk`). F6 into a plugin (`fv.fm._plMove`) notes the sources as a move to another disk does, before `Put`, and deletes them by the same code (`fv.fm._mvBase`, `_mvFold`, `_mvDw`) only after its rc 0; an Esc
that `Put` has answered with 0 deletes nothing. F6 out of one (`fv.fm._unOut` with `move`, `fv.fm._unGone`): `Get` gets the word `move` and has to have a WHY for all that it cannot answer for, then one `Remove` with `moved` of the
entries that were placed whole, by renames alone; no panel is read between the two, and the plugin refuses when what is there is not what `Get` read. `Pack` (Alt+F5, `fv.fm._pack`) is asked of an object that was made, not opened, and that no panel shows; a file that is there is rc 3 too. `fv.fm._plCount` asks `Count` for `FILES FOLDERS OTHERS BYTES PARTIAL`, at Space on a folder and at Ctrl+L, and takes nothing else for an answer. `Get` puts entries into a folder of kfm's: for F3 a temporary
one, for F5, F6 and Alt+F9 one inside the target, from where the code of a move places them ("out of a plugin" and "whole archives" in `fv.fm.plug.sh`).
`Test` reads all of what the plugin stands on. Alt+F9 and `Test archive` in a folder's panel open an object of their own for each file, which no panel shows. What an event can turn into has a row in the
table `__FV_FM_GATE`: **a new key, command or menu item needs its row**, else
`057_Gate.sh` fails and a plugin's panel refuses it. The box of F5 / F6 takes no
text that begins with a plugin's `NAME:` as a file name; `./NAME:...` is one,
and also reaches a real folder of such a name.

A plugin may stand on a real file (`Source`; an archive). While it is open in a
panel, kfm's own copy, move, rename and delete never replace, move or remove
that file (by any name of it, a second hard link too), a folder that holds it,
or a folder or a link in the text of its path or of a link that names it: the
operation says why. What you do yourself is not stopped (F4 on it, a program, a
typed `rm`), nor is a copy of it. Not protected: a link in the middle of the path
that leads through another link (that other one and the folders that hold it;
the file stays, only the plugin's path is dead); what a link of the path led to
when another program has pointed it elsewhere since; on Linux the folders above
the original of a bind mount; on the Windows runtimes the folders above the
folder of a share or of a `subst` drive, when the file was opened through it (the
archive `//localhost/pub/a.zip`, `pub` the folder `C:/data/pub`: F8 on `C:/data`
removes it), two spellings on a file system without file numbers
(FAT, some shares), and a folder reached by its short 8.3 name when its own name
is longer than the runtime's. kfm's own files (settings, bookmarks, places) and
those named on its command line are not looked at; neither are volumes of one
archive (`.001`, `.z01`), and nothing locks the file against other programs.

| Setting | Values | Default |
|---|---|---|
| sort | `name`, `ext`, `size`, `mtime`, `unsorted` (= the read's order, the same as `name` here) | `name` |
| reverse | 0, 1 (folders stay first, `..` stays on top) | 0 |
| dirs first | 0, 1 (a link to a folder counts as one) | 1 (X2) |
| dot names shown | 0, 1 | 1 (X1) |
| mode (`fv.fm._set N mode …`) | `full`, `brief` | `full` (X3) |

Costs: a folder shown as it was read (by name, nothing hidden, no folder in
it) is a few copies of whole arrays; another order is one simple command or
a few per entry. A size or date sort of more than 4 000 entries runs one
external `sort`, as does one whose keys the sort in bash cannot take (a size
of more than 14 to 17 digits, by the number of entries; the first `sort` on
`PATH` outside a `System32` or `SysWOW64` folder: Windows' own `sort.exe`
has other options); the names go through it too, unless one holds a control
character. busybox's `sort` (Alpine) compares numbers as floating-point ones:
where it does the sorting, files larger than 2^53 bytes (8 PiB) may stand in
the wrong order among themselves. A folder is read in slices of 2 000 entries (tdirectory's
`stat` per slice), Esc or Ctrl+C checked between two slices: either stops
the read and keeps what was read (no key is looked at while the rows are put
in order: a half-built order is worse than a late Esc). A folder that cannot be listed (no read
or search permission) leaves the panel as it was; at start-up such a
folder shows only `..`. The session then applies the kept settings ("Settings").

### The panel painter

A panel's window holds three views, top to bottom: the column titles (a
`TFmBar`, one row), the item rows (the `TFilePanel`) and the mini status (a
`TFmBar`, two rows: a divider line, then the focused entry). The item rows
are the whole `TFilePanel`, so a page is its height, and `Range`,
`TopItem`, `Focused` and the cursor keep `TListViewer`'s meaning. At 80x24
a panel has 17 item rows (screen rows 2–18), the divider line on row 19 and
the mini status on row 20.

The rows are drawn by `fv.fm._paint`, the `TFilePanel`'s `Painter`
(`fv.views`' contract: `FN VIEW Y1 Y2`, no `Draw` override). One call
composes the rows Y1..Y2-1 from the panel's arrays (no class call per row,
no fork) and sends them in one `writeLines`. A page of full mode is composed
in passes (`_paintf`): the names that are not printable ASCII cut by one
`fv.video._cellsof` call (`_cutn`; a name it refuses goes through `_cut`
alone), the plain entries' dates by one `printf` (`_fills`), then one
`printf` for all rows and one attribute string per colour; one or two rows,
and brief mode, are composed row by row (`_paintr`, brief mode's names by
`_cutn` too). Both give the same rows (`tests/036`). A Down inside the page repaints
the two rows that changed (`TListViewer`'s rule 4), then the mini status
(one write). PgDn repaints the page.

```
    Name     │ Size  │  Modify time        full (the default, X3)
/..          │UP--DIR│
/sub         │  <DIR>│2020-01-02 03:04
*run.sh      │   1234│2020-01-02 03:04
 big         │9765.6K│2020-01-02 03:04
─────────────┴───────┴────────────────
run.sh           1234 2020-01-02 03:04     the mini status

       Name        │       Name             brief: names in 2 columns
```

* Full mode: the type mark and the name take the rest of the width, then the
  size (7 cells) and the modify time (16). Below 9 name cells the date
  column is dropped; below 9 again the size column too. Brief mode: two name
  columns (`NumCols` 2). The setting is per panel: `fv.fm._set N mode full`
  or `brief`.
* Type marks (MC's): `/` folder (and `..`), `~` link to a folder, `!` link
  to nothing (its target does not exist: one `-e` per link at the read),
  `@` other link, `*` executable file (any x bit), `|` other (FIFO, socket,
  device), blank for a plain file.
* Size (X5): `UP--DIR` for `..`, `<DIR>` for a folder (its counted size after
  Space) or a link to one,
  bytes up to 9 999 999, then K, M, G, T, P with one decimal, cut, not
  rounded (10 000 000 is `9765.6K`). The mini status uses MC's brief words:
  `UP--DIR`, `SUB-DIR` (a folder without a size or a link to one), `SYMLINK` (another
  link), else the size.
* Date (X4): `YYYY-MM-DD HH:MM` in local time (`TZ`), by bash's
  `printf %(…)T` (an mtime of -1 or -2, which that printf reads as "now" /
  "the shell's start", is shown as the minute it is in, 1969-12-31 23:59
  UTC). Cut to 16 characters (a year past 9999).
* Names: printable ASCII cut by characters; any other name cut by display
  cells, so the size column stays in place. Shown as `?`: control
  characters (C0, DEL, C1) and invalid UTF-8 bytes (fv.video), the format
  characters U+200B–200F, U+2028–202E, U+2066–2069, U+FEFF and U+F000–F0FF
  (Cygwin's stand-ins for bytes a Windows name cannot hold), and a combining
  or zero-width character at a name's start (it would join the type mark).
  A wide character the cut would halve leaves a blank. Other characters,
  combining marks after a letter included, are drawn as they are. (Under a
  readonly `LC_ALL` other than C the format characters are not mapped.) The
  mini status shows a name with any of these `%q`-escaped (`$'esc\E[31m'`).
  Size, date and the cut name are cached per entry (the cut per width); a
  read empties the caches. A long folder title is cut by cells from the
  left (`…` and the path's end).
* Colours (X8, MC's default skin) come from the fv palette, not from escape
  codes: the panel palette maps to the application palette's entries 16–23
  and 15, which kfm sets at start (`fv.fm._colors`; FV's cyan window, which
  kfm does not use, and the blue one's reserved entry). File and link
  lightgray, a link to nothing bright magenta, folder bright white,
  executable bright green, marked bright red, the column titles and the
  totals yellow, the focused row black on cyan in the active panel (marked:
  bright white on red). The other panel shows no bar: its focused row keeps its colour
  (MC). Dividers in the file colour, in the focused row the row's.
* The divider line under the rows has `┴` under each column divider and
  starts with ` incomplete ` when the last read was stopped (Esc), with
  ` cannot read ` when the folder could not be listed at the start.
* A Down repaints the two rows that changed and the mini status's entry
  row (the divider line stays); a mark change draws the whole mini status
  (the divider line carries the totals: "Selection").

### Path checks

What every writing operation asks before it touches a path
(PLAN §6.2; contracts in `fv.fm.ops.sh`, "physical path checks"). All are
builtin tests (`[[ -ef ]]`, `-d`, `-L`), no fork; each answers with its
status and a reason word in `REPLY` (`outside`, `jail`, `jailroot`, `dots`,
`notdir`, `deep`, `path`, `itself`, `same`, `keep`).

* `fv.fm._join DIR NAME`, `fv.fm._epath N E`: a path is the panel's folder
  and the name as listed (S1); `/` + `x` is `/x`, never `//x` (a UNC path on
  Git-bash, MSYS2 and Cygwin).
* The jail (S8): with `KFM_JAIL=DIR` (an absolute path of a folder; set but
  anything else refuses every path) a source must lie physically inside DIR
  (`fv.fm._jail`: `tpath.isInside` of its folder; its last component is never
  followed, so a link in
  the jail that points out is an entry inside, and the jail itself is not a
  source), and a target folder must be DIR or inside it (`fv.fm._jailD`,
  followed). Unset: no jail.
* Into itself (S6, `fv.fm._into SRC DIR`): a real folder (not a link) is never
  copied or moved into itself or below itself; the source already in the
  target folder is reported apart (`same`, status 2).
* Never deleted (S7, `fv.fm._keep N E`): `..`, the panel's folder and its
  ancestors, `/` (the runtime's own folder on the Windows runtimes), a
  drive's root, a UNC share root.

The checks are physical because a panel enters a link to a folder
logically (its path keeps the link's name). What a path really names and what
lies above it is [tpath](../tpath/README.md#physical-paths)'s: `isInside`,
`physicalAncestors`, `getRuntimePath` (the form in which Git-bash, MSYS2 and
Cygwin take `..` physically), `getPhysicalPath`, `driveRoots`, `isRoot`. kfm asks
the questions and gives the words. tpath tells "not known" apart from "no", and
each check goes on only on the one answer that allows it. A
walk stops at a drive's root, so a jail at the runtime's `/` holds what lies
in that folder, not every drive. A path that cannot be placed (a `..` above
its mount or drive, `/proc/mounts` unreadable) is refused (`path`; S7
keeps). Limits: a Linux bind mount is not seen through; a file system with
synthetic inode numbers (Cygwin on FAT, exFAT, some SMB shares) can make
`-ef` false for one folder in two spellings (the jail then refuses; into
itself and S7 can miss).

### The job runner

Design: [fm PLAN §6.2](../docs/dev/fm/PLAN.md) S4 S5 S9–S12, §6.3. What
delete, copy, move and rename run their tools with: a unit of its own, [tjob](../tjob/README.md). One job at a
time; a job is open from `fv.fm.jobNew` to `fv.fm.jobEnd`; every call
returns (none exits).

| Call | What | Status |
|---|---|---|
| `fv.fm.jobNew [-s] TITLE` | a job; TITLE the dialog's title; `-s`: a failing tool's batch stops the job | 1 one is open |
| `fv.fm.jobStage T` | the staging folder `T/.kfm-job-PID-K` (plain `mkdir`, on T's file system), the watchdog started; `REPLY` its path | 1: `REPLY` busy, notdir, mkdir or the jail's word |
| `fv.fm.jobRun` | the batches not run yet | 0 all ran, 1 cancelled, 2 stopped (`-s`): `REPLY` how many tools failed; 3 no open job (`REPLY` kept) |
| `fv.fm.jobEnd` | the staging folder removed, the watchdog stopped | 1 the folder is still there (`REPLY` kept / refused / stuck) |

kfm's four calls stand for `tjob.new -m kfm`, `tjob.stage`, `tjob.run` and `tjob.end`, answer in `REPLY` as all of kfm's own
do (the runner answers in `RESULT`, which they keep), and add what the runner knows
nothing of: the box (`tjob.onWait`), the jail, and names longer than the runtime's (`tjob.onRemove`: Windows' `rd` for
a staging folder that `rm` could not remove whole). Every other call of the runner is made by its own name; they are in
[tjob's README](../tjob/README.md). kfm uses only its public calls and reads only its `TJOB_…` variables
(`tests/001_Contract.sh` looks); `JOB` below is the runner's own record of the job (`__TJ_JOB`).

How the runner runs a job is told in tjob's README, and holds here with kfm as
"the script": [a batch](../tjob/README.md#a-batch) (the form a tool runs in, its
statuses and messages), [what is written where](../tjob/README.md#what-is-written-where)
(only the staging folder is ever removed), [the watchdog](../tjob/README.md#when-the-script-is-killed)
(kfm returns, exits or is killed with a job running), and [how a job runs](../tjob/README.md#how-a-job-runs)
(reading, a status bash lost, the live output files, the scan, the cancel, a stuck process).
What kfm makes of it: a status 254 is a failure like any other (a copy is then
compared); the live output files hold the records of a scan and the lines of
`cp -v` where the job has a staging folder, not those of a delete, which has
none; the box decides nothing, so a count cut short by a full disk costs no
more than that; a stuck process is listed in `JOB[stuck]`, and `jobEnd` says
`stuck`.

With the application running, `jobRun` shows the modal `TFmProgress` box:
the title, the current item (from the last `-v` line, crude and bounded:
its last 256 bytes, the destination's last component, quotes dropped,
`\NNN` decoded there; `…` when nothing is left), `n of N` (the progress
lines, at least the batches done), a bar, and [Cancel] (not the default
button: an Enter typed ahead of the box does nothing). A scan shows
`Scanning…` and the entries counted so far. A job has one box: it stays when
a `jobRun` is done and the next one goes on in it; it is deleted before a
question of the job's own, at a cancel or a stop, and by `jobEnd`. When the
terminal has become too narrow for it (or a narrow one wide enough for a new
one) a new one takes its place, in the middle of a run too: under the cover
of a window that is too small no key would reach it. Its rows
are drawn at most 10 times a second. The box is display only:
nothing decides by it. Its polls come from `TFmApp.Idle` and, after an event
when the last poll is 0.1 s old, from `TFmApp.GetEvent` (a held key keeps the
job moving); between two polls it waits a quarter of the time the job has
been silent, 5 ms to `FV_IDLE_TIMEOUT` (on bash 5.1 always the latter: its
`read -t` can miss an alarm that comes at once and then waits for a key); a poll reads for at most ~30 ms, and only a chained batch's
start forks in one (a test runs the polls with a PATH that holds no tool).
When the key input ends (headless runs) the job runs on to its end without
keys. Without an application (tests) `jobRun` polls by itself.

Cancel — Esc, **Ctrl+C** (in the box it cancels; it is never SIGINT),
Alt+C or a click on [Cancel] — is `tjob.cancel`
([what it does](../tjob/README.md#how-a-job-runs)); `jobRun` returns 1.

How the engines call it: delete (`fv.fm.delItems`) `jobNew Delete;
tjob.scan items DIR/.` (1: cancelled), `tjob.split items; tjob.add -w W -c DIR FD -- rm -rf
[--one-file-system | -x] [--preserve-root=all] -- ./NAME…` (`rmdir -- ./NAME…` for
empty folders; on the Windows runtimes one batch an operand that cannot be held) per batch, `jobRun; jobEnd`; copy (`fv.fm.copyItems`) `jobNew Copy; jobStage T` (`REPLY` = S), `tjob.scan
items; tjob.split; tjob.add -w W -c T FD -k -- cp -R -P -p [-v] -- /SRC… ./.kfm-job-…/`
per batch, `jobRun` (1: cancelled, the staging folder is gone), for the failed
batches' items `ttreecmp.read` twice and `ttreecmp.compare`, then the finish as more
batches of the same job (`tjob.keep`: a cancel leaves S to `jobEnd`; `tjob.add
-c T FD -k -- mv -n -- ./.kfm-job-…/NAME… ./; jobRun`), `jobEnd`; its conflicts add a walk and
a question after the scan, and to the finish batches of `mv -n` and `mv -f` that run in a folder
of T (`-q fv.fm._jcdin`, `__FV_FM_BTF`: `mv -f -- ../.kfm-job-…/d/x… ./`); move adds the source
folder a batch starts from (`-P fv.fm._jmsrc`, `-p fv.fm._jmsrd`, `__FV_FM_BSH`, `__FV_FM_BSF`: `mv -n [--no-copy] --
/dev/fd/N/x… ./`, and in that folder itself `rm -f -- ./NAME…`, `rmdir -- ./REL…`).

### Verify and errors

Design: [fm PLAN §6.6, §6.8](../docs/dev/fm/PLAN.md), S3, S4. What
move's verify and the end of every engine build on; F8's
delete uses the error list and its Retry. The manifest of a tree and the compare of a source's and
its copy's are a unit of their own, [ttreecmp](../ttreecmp/README.md) (the calls, the `TTREECMP_…`
arrays, how a tree is read, what makes an item complete, the reasons, the cost); kfm uses only its public calls and
only reads those arrays (`tests/001_Contract.sh` looks). Contracts of the error list in `fv.fm.ops.sh`
("verify and errors").

| Call | What | Status |
|---|---|---|
| `fv.fm.errNew` | the error list emptied, no hook | 0 |
| `fv.fm.errRetry FN ARG…` | the Retry hook: `FN ARG… LIST` (LIST the name of the array of the failed items' paths, each once); FN's status 0: it ran every item and listed each that failed again; not 0: it did not (cancelled, stopped), and every path it did not list comes back | 2 FN is not a function |
| `fv.fm.errAdd PATH [TEXT]` | a failed item: PATH as the engine ran it, TEXT kfm's reason; a path added again joins its row (`; ` between texts); a tool line in `TJOB_LINES` that names it adds its message (display only) | 0 |
| `fv.fm.errEnd VERB TOTAL` | the `TFmErrors` box while the list is not empty; without a live application nothing (the list kept) | 0 |

**What kfm takes from it.** A name may hold an LF (and can fake a tool's line), so no name is ever taken
from the runner's LF-split reader: the manifests' batches write to files of the job's own, `m-K` in one
folder per job, `S/.kfm-mf-PID-K` in the staging folder S. **An engine must leave that folder out** of
whatever it moves or lists from S (`tjob.get mfd` names it; it goes with S at `jobEnd`). Reading and
comparing run in the job's polls: the box shows `Verifying…` with `n of N`, cancel works. An item with any reason
keeps its whole source: `TTREECMP_FILES` and `TTREECMP_FOLDERS` list nothing of it (S3).

**What the engines pass as P.** Copy and move pass each item they compare as placed whole (`P_i=K P_p=.`):
what is compared is the staged copy, or what they know to have placed. An item that was not (left in S by `mv -n`
because T/name appeared meanwhile, a file skipped or kept in a merge) is not compared, or is marked `error` in the
source's manifest before the compare, and keeps its source.

**Between the compare and `rm -f` of `TTREECMP_FILES`** a folder inside the source can be
replaced by a link to elsewhere; `rm -f -- PATH` would then remove the file at the
link's target. So a move deletes a folder's files in that folder itself, gone into from
the held source folder with every step up compared (`fv.fm._jmsrc`), and each file
only while its identity is the one noted before `cp` (`fv.fm._jmsrd`).

**The error box.** `TFmErrors`: the summary (`Copied 117 of 120; 3
failed`), a list of `name — message` (the item's last component and the
tool's message where one names it, else kfm's reason; both through the
name sanitizer of the panels; `-` for the dash in ASCII), [Retry failed]
(only with a hook) and [Close], the default; 64 columns, up to 100 when a row
needs them and the screen has them, 10 rows of
list (a scroll bar past that), centred, never past the desktop (a small
one: the box at its corner, its height, the rows past it cut). Close, Esc,
Enter and Ctrl+C end it; Retry runs the hook over the failed items (each
path once) with a new list, and its own `errEnd` returns at once: the box
then shows what the retry left, with the counts of the whole operation.
The engine contract of a hook: status 0 only when it ran every item and
`errAdd`-ed each that failed again (the list it leaves is the whole truth);
any other status (the user cancelled the retry's job, it stopped, it
refused) brings back every path it did not list, with its texts, after its
own rows, and the hook when it set none. `errAdd` finds a path's tool message through an index of
`TJOB_LINES` emptied by `jobNew` and grown with `TJOB_LINES` (no rescan per call: 5000 failures
cost what 5000 lookups do).

How the engines call it: move after the finish `ttreecmp.read SRC A;
ttreecmp.read PLACED B; ttreecmp.compare A B P`, then `rm -f --` batches of `TTREECMP_FILES` and
`rmdir --` of `TTREECMP_FOLDERS`, and per item with a reason `ttreecmp.why K; errAdd`. Every
engine: `errNew; errRetry FN ANSWERS…` before its job, `errAdd` per failed
item, `jobEnd`, `errEnd VERB TOTAL`.

```bash
bash kcl/fv.fm/tests/tests.sh           # the panels, keys, menus, settings, viewer
bash kcl/fv.fm/fileops/tests/tests.sh   # jobs, mkdir, delete, copy, move, conflicts, long names
```

### Mkdir and the delete questions

Design: [fm PLAN §6.1, §6.2](../docs/dev/fm/PLAN.md), §6.9. The delete itself is below ("Delete: F8").

**F7**: an input box `Create a new folder`, empty at the start (MC's is too:
Enter on it makes nothing). Esc, Cancel and an empty name do nothing. The name
is made in the active panel's folder (`a/b/c` makes the chain, `mkdir -p --`),
or is an absolute path (`/…`; `C:/…`, `C:\…`, `//host/…` on the Windows
runtimes) as it is; `\` is `/` there; no `~` expansion. Refused, with a message
box and nothing made: a name with a `.` or `..` component; a path that exists
(a folder: `it already exists`; a file or a link: `a file of that name
already exists`); with `KFM_JAIL` set, a path whose deepest existing folder is
not physically inside the jail (a link out of it included); `mkdir`'s own
failure (read-only parent, a file in the way: its message, last `: ` part
only, in the C locale, sanitized). One `mkdir` fork per F7, stdin
`/dev/null`. After it both panels are read again (focus and marks kept) and the
active panel focuses the new folder: the first component of the name when it
lies below this panel's folder, else the panel stays where it was.

**F8**: the targets are the marked entries, or the focused one; `..`, the
panel's own folder and its parents and a root are never targets (S7). A box
`Delete NAME?` for one target, `Delete 3 files and 2 folders?` for several (a
real folder is a folder; a link, even to a folder, is a file: it is removed as
a link) with `Yes` and `No`; **No is the default and has the focus** (a permanent delete
is not one Enter away; MC lists Yes first, which is not checked here). `Y` and
`N` answer; Esc is a third answer. For each target that is a non-empty real
folder (a link is never one, a folder that cannot be listed counts as
non-empty) a second box: `Folder NAME is not empty. Delete it with everything in
it?`: Yes keeps it, No skips that folder, Esc ends the whole question. The
first box says under its question: `It cannot be undone. A cancel stops it:
what is deleted by then is gone, the rest stays.` On Yes the delete runs
("Delete: F8", below). The questions' parts:
`fv.fm._targets N ARR` (ARR = the entry indexes, in display order; REPLY = how
many S7 left out; rc 1 none) and `fv.fm._confirm N ARR` (asks; ARR = what to
delete; REPLY = the folders skipped; rc 0 at least one target is left, rc 1
nothing to delete). The jail (S8) is the engine's: its re-check.

### Delete: F8

Design: [fm PLAN §6.2](../docs/dev/fm/PLAN.md) S1 S2 S7 S8, §6.7, §6.8, §6.9,
§5.5. On F8's Yes the entries are handed over as full paths (the panel's
folder joined with each name, never a trailing `/`), each with the kind the
question saw — the panel's, never read again: `d` a real folder the `is not
empty` question was asked about, `e` a real folder it was not (empty), `l` a
link, `f` anything else — and the panel's folder held open (`exec {fd}<DIR`,
before the question: `/dev/fd/N` is that folder even after a rename). Where
`/dev/fd/N` does not name what fd N holds — macOS' `/dev/fd` for a folder,
FreeBSD without fdescfs: probed once (`__TJ_FD`) — the folder's physical path at
that moment is kept with the fd instead (`cd -P`, no fork), and every later
check compares a path's physical path with it: a path swapped for a link to
elsewhere is refused; a folder replaced by another real one at the same
physical path is not (a known limit there). The fd is closed when the delete
returns. Where kfm has no way to read devices (`find` without `-printf` —
macOS, FreeBSD, busybox — and no `stat` that reads one), the first box adds `kfm cannot tell here whether a folder holds a mount point (another
file system): what is on it would be deleted too.` (the box grows to show its
text whole, up to the desktop's height).

1. **The re-check**, at the job's start and again after the mount question,
   per item (no fork; a folder's checks once per folder): an
   absolute path not ending in `/`, not `.` or `..`, still there; its
   folder still the one the question was asked in (`-ef` the held one); with
   `KFM_JAIL` set, inside the jail as "Path checks" says (the last component not
   followed: a link inside the jail to outside, or to the jail itself, is
   removed as a link), not the jail itself; not a root (`/`, a drive's root,
   `//HOST/SHARE`) and not a real folder that holds the items' folder (S7:
   the folder's `tpath.physicalAncestors`, the drive roots, `/`;
   a walk that does not reach a root keeps every real folder; a link is
   never followed); still of the kind the question saw (a folder swapped for
   a link, a file for a folder, an empty folder filled meanwhile: refused).
   A refused item is never run and goes into the error list with its reason
   (`refused: …`, `it is no longer there`, `its name is too long`: one the Windows runtimes have
   cut, `fv.fm._tooLong`) — after a cancelled scan or an
   Esc on the mount question too.
2. **The pre-scan** (`tjob.scan` with the items' folder as TOP: entry counts
   for the progress; `TJOB_MOUNTS` 1 a mount point below an item — an entry on
   another device —, 2 the item itself on another device than its folder,
   `''` not known). The devices come from `find -printf %D`, else per item
   from `find -P ITEM -exec stat -c|-f %d {} +` (GNU's or BSD's `stat`,
   probed with the flags), else from nothing. Not trusted, so `''`: every
   item when the TOP batch failed, every item of a batch whose item records
   are not one each (an item gone meanwhile shifts the rest). A scan
   cancelled: nothing run, every item not refused listed `not deleted
   (cancelled)` (the box says `Deleted 0 of N`).
3. **The mount question**, for every item `TJOB_MOUNTS` marks, whatever rm flag
   there is (an rm may take the flag and ignore it: uutils; BSD's `-x` does
   not stop at an operand that is itself a mount point): `Folder NAME holds
   a mount point (another file system): what is on it may be deleted too.
   Delete it?` (`is a mount point` for `TJOB_MOUNTS` 2; for `TJOB_MOUNTS` `''` and a real
   folder of kind `d`: `kfm cannot tell whether folder NAME is or holds a
   mount point …`), No the default. No skips it (not listed, not counted),
   Esc ends the delete (nothing deleted; the rest listed `not deleted
   (cancelled)`), Yes
   holds that folder open: the answer is good for that very folder only
   (`-ef`), during this delete and its Retry in the error box; once the
   delete returns, the fds are closed and a later Retry asks again. Then
   **the rm flags**, probed once a session (`fv.fm._delRx`): in a folder of
   kfm's own in `TMPDIR` (else `/tmp`; made by `mkdir` without `-p`, held
   open, used only while it is a real folder, removed only while it is that
   very folder), `rm -rf FLAG -- S` on a scratch folder S with a file in it,
   as a batch runs it (by `env`: never a shell function; none of kfm's fds),
   for `--one-file-system` (GNU), then `-x` (BSD): the first that returns 0,
   writes nothing and removes S is used; none (busybox): `-`. Then GNU's
   `--preserve-root=all` (an operand that is itself a mount point is
   refused) the same way; and, where `find` has no `-printf`, `stat -c %d`
   then `stat -f %d` on that folder (one line of digits: the device reader).
   The folder is removed at the end whatever the probe found (`rm -rf`, else
   `find -depth -delete`; one made but not held: `rmdir`). A probe that
   cannot run (no folder could be made or held) leaves the flag unproven
   (`?`): no flag; the next F8 probes again. Not detected (a known limit): a bind mount of the same file system
   (the same device).
4. **The batches**: `rm -rf [FLAG] [--preserve-root=all] -- ./NAME…`, and
   `rmdir -- ./NAME…` for the `e` items (empty at the question: one filled
   since is left, not taken with what was written into it) (`tjob.split`: at
   most 200 items and 64 KiB a batch; weights the scanned entries), each run
   in the held folder (`tjob.add -c`: `cd -P` to the folder's path, then `-ef`
   the held fd — or the kept physical path —, else the batch is not run,
   status 125 — the folder's path renamed and replaced, or made a link,
   between batches deletes nothing elsewhere). On the Windows runtimes
   `./NAME` resolves through the working folder's path, so there each batch
   holds its operands open (real folders, regular files: the folder cannot
   be renamed while they are) and is checked again after the holds; an
   operand that cannot be held (a link, no read right) runs in a batch of its
   own, checked right before it (in a batch of more than one it is not run:
   `kfm: cannot hold './NAME' open: not run`). **A known limit** there: the
   time between that last check and the unlink of such an operand (or of a
   batch's last held one) — a rename of the folder in that window still
   sends it through the new path. Where there is no folder reference
   (REF `''`) or it cannot be held, the paths as they are. The box
   `Deleting…` and `n of N`. Cancel (Esc, Ctrl+C, [Cancel]) kills the running
   rm: what it deleted is gone, the rest stays and is listed `not deleted
   (cancelled)`.
5. **The result** is the file system's: every item still there (`-e` or
   `-L`) after the run, while the folder's path is still the held folder, is
   in the error list — `not deleted (cancelled)`, `is a mount point`, `holds a
   mount point` (where the scan saw it), else `not deleted` —, with rm's
   message for display only; if the folder's path is not the held
   folder any more, no status counts as a delete: every item is listed —
   `not deleted: its folder is no longer the one it was asked in` where its
   batch was refused (125), else `not checked: its folder moved during the
   delete`. Then both panels are read again (the focus
   on the same name, else on the row it had: the neighbour), and the error
   box `Deleted N of TOTAL; F failed` with [Retry failed], which runs the
   delete again over the failed items — every check again, with their kinds
   and their mount answers (while held) —; a refused item is listed again,
   never run.

| Call | What | Status |
|---|---|---|
| `fv.fm.delItems ITEMS [REF [KINDS [YES]]]` | the engine (what F8 calls): ITEMS the array of absolute paths; REF the folder they must still be in (`/dev/fd/N` of a folder the caller holds, or a path, which it holds itself; `''` no such check, no pinning); KINDS per item `d` / `e` / `l` / `f` (`''` not checked); YES per item `''` or `/dev/fd/N` of a folder held open whose mount question was answered Yes. `errNew` first, `errEnd Deleted TOTAL` at the end, always (TOTAL less the items skipped by No) | 0 ran (failures in the list), 1 nothing deleted (the scan cancelled, Esc on the mount question; the refusals listed), 2 a bad call (not array names, a `__fvm…` name, a job open), 3 cancelled while deleting |
| `fv.fm._delRetry REF (PATH KIND YES)… LIST` | the Retry hook (`errRetry`): per failed item its kind and its Yes (`''` or `/dev/fd/N`); a refused one `x` and its reason, listed again, never run; a path it does not know listed `refused: not one this delete asked about` | 0 (its list the whole truth), 1 a bad call |

### Copy: F5

Design: [fm PLAN §6.2](../docs/dev/fm/PLAN.md) S1–S6 S8, §6.3, §6.5 row 1,
§6.6, §6.8. F5 copies the marked entries, else the focused one; `..`
is never one (F5 on it does nothing). What F8 keeps from a delete may be
copied. A box asks `Copy NAME to:` or `Copy 3 files and 2 folders to:`, the
other panel's folder in the line, selected; Down on the line opens the
history of the targets used in this session. Esc, Cancel and an empty line:
nothing. The text:

| Text | Means |
|---|---|
| an existing folder, or a link to one | copy into it |
| one item, no such entry, its folder exists, no `/`, `.` or `..` at the end | copy it under that new name |
| one item, an existing file | copy over it, after the question of "Conflicts" |
| anything else | a message (`no such folder (F7 makes one)`, `it is not a folder`), nothing done |

A relative path starts at the active panel's folder, `..` is the string's
parent (as everywhere in kfm); a `~` is a plain character. On the Windows
runtimes `\` reads as `/`, `C:\x` and `\\host\share` are absolute, `C:x` is
refused.

The engine (`fv.fm.copyItems`) then works in this order:

1. **The target folder T** is held open for the whole copy and checked: a
   folder, the held one, inside the jail (`KFM_JAIL`). Every tool runs with T
   as its working folder and only while that is the held folder, so a T that
   is renamed, replaced or retargeted during the copy gets nothing written
   to its old path: the items are listed `not copied: the target folder moved
   during the copy`, and the staging folder is removed where T is now.
2. **Per item**, before the scan and again after it: an absolute path of an
   entry that is there; inside the jail; a real folder is not T nor a parent
   of it; not onto itself; a name that is taken in T: "Conflicts" below; no
   two items under one name — T's own file system
   is asked about each (case, Unicode forms, `a.` and `a`, a short name
   `LONGFI~1.TXT`). Where T folds case a folder that holds two names of one
   folder T cannot keep apart is refused whole before cp runs (`holds two names
   the target cannot keep apart: README and Readme`), as is one whose names
   cannot all be read: a BSD or busybox cp would write the second over the
   first, through it when it is a link, with status 0. GNU's cp refuses the
   second itself (the folder is placed without it, listed), so its names are
   not read first. A refused item is listed, the others go on.
3. **Staging**: `cp -R -P -p -v -- ITEMS… S/` in batches into the job's own
   folder `S` = `T/.kfm-job-…` (a link is copied as a link, a FIFO as a FIFO;
   modes and times kept). `-v` feeds the box only. On the Windows runtimes it
   is dropped above 50 entries (`__FV_FM_CVM`): their pipe is read at 10 to
   110 lines a second (300 small files on a laptop: 0.3 to 3 s without `-v`,
   3 to 50 s with it). The box then shows the batch's items and moves by batch.
4. **What came out** is asked of the file system, never of cp's words. The
   items of a batch whose status is not 0, or that printed a message, are
   compared with their staged copies (`ttreecmp.read`, `ttreecmp.compare`). A file that is not whole (a full
   disk, a read error) is not placed. A folder is placed without the entries
   that are missing, and listed: `copied without 2 entries: a (Permission
   denied), b`; an inner copy of another size or kind is removed from S
   first, so no truncated file is ever placed. An item whose copy cannot be
   compared (its folder unreadable, the disk too full for the compare) is not
   placed. A status that is not 0 with nothing missing (an owner not kept) is
   shown in a message box, but not one only about links made in 5.
5. **Links the batches could not make** (MSYS2, Cygwin, Git-bash: a native
   link needs its target there first) are made in S afterwards with `ln -s`,
   from the target the source link has. One that still fails is listed with
   its target and the reason: a link to nothing, or to something that is not
   beside its copy, cannot be made on those runtimes.
6. **The finish**: `mv -n` from S into T, one rename an item. A name taken in T
   meanwhile stays: `appeared in the target during the copy`. A read-only
   folder (0555) is given `u+w` for the rename and loses it after. On the
   Windows runtimes a rename refused (a virus scanner has a new file in the
   folder open) is tried 4 times more, half a second apart. When T is found
   renamed or replaced after it, no item counts as placed: `perhaps not copied:
   the target folder moved in the last step; check it` (they may be whole in
   the folder where T is now; a 0555 one then keeps `u+w`).
7. **Cancel** (Esc, Ctrl+C, [Cancel]) before the finish leaves T as it was; in
   the finish the items placed by then are complete, the rest is not there.
   Both are listed `not copied (cancelled)`. A Cancel in a question about what is
   in T ("Conflicts") shows no error box, unless an item was refused before it.
8. Both panels are read again; the items copied whole lose their mark, the
   failed ones keep it. The error box `Copied N of TOTAL; F failed` has [Retry
   failed]: the same T (still the held folder), the same new name, every check
   and every question about conflicts again ("Conflicts"). A folder placed
   incomplete is a merge then. A refused item is listed again, not run.

Known limits. Where a folder cannot be held through `/dev/fd` (macOS, FreeBSD
without fdescfs) T is known by its physical path: another real folder put at
the same path is told apart only by the staging folder it lacks: nothing is
copied into it, but a Retry takes it for T. T moved to another parent folder during
the copy on macOS, FreeBSD or the Windows runtimes: the staging folder stays in
it (a message says so). On the Windows runtimes a moment is left between a
batch's check of T and its tool's start. BSD's `mv -n` takes a link to nothing
for a free name: one made in T in the moment between kfm's look and the rename
is replaced. An item with the BSD flag `uchg` is copied with it and cannot be
renamed into place: listed, removed from S. A folder in an item that even its
owner cannot read makes its copy unreadable too: that item is not placed. The
second pass needs a `find` with `-printf '%l\0'` (GNU's); a link it makes has
today's time. Cygwin and MSYS2 take `prog` for `prog.exe`: with `prog.exe` in
T, `prog` is refused (`the target has it under another name`). Of a folder that holds both,
their `cp` makes no `prog` when it comes to `prog.exe` first: `prog` is listed (`File exists`).
A name added to a source folder
after its names were read is not looked at. The names inside a folder are not
read on a T that keeps case but takes two other names for one (Unicode forms),
macOS apart: a cp that is not GNU's then writes the second over the first. kfm killed in the finish can leave a 0555 folder with `u+w`.

#### Conflicts

Design: [fm PLAN §6.4, §6.5](../docs/dev/fm/PLAN.md).
What a name that T has already means (a link is never followed, on either side):

| To copy | In T | |
|---|---|---|
| anything | the same file, by a link too | `refused: a copy onto itself` |
| a folder | a folder | merged: T's folder stays, with what only it has, its mode and its owner |
| a file, a link, a FIFO | a file, a FIFO, a link of any kind | a conflict: the question |
| a folder | a file, or a link even to a folder | refused, untouched |
| a file, a link, a FIFO | a folder | refused, untouched |

Inside a merged folder each entry is looked at the same way; a merge never
goes into a link. An entry refused inside a folder is listed with the folder
(`copied without 2 entries: …`), the others are copied.

One question is asked, after the scan and before anything is copied: `3 of 120
files exist in /x/y (2 inside folder d):` (`3 files exist in …` where `find` has no
`-printf`, macOS: the scan does not tell files from folders there). A path too wide is
cut in its middle (`a/b…/name`), the file's name stays. On a small screen (30x10) the buttons
are shown without their shadows and the text gives way: first the count (`(2 inside
folder d)`), then the lines are cut.

- **Overwrite all**; **Skip all** (the default): what T does not have is copied,
  the rest stays;
- **Overwrite older**: only where the source is strictly newer; where either
  side is a link it is skipped;
- **Ask for each**: a box a file with the size and date of both sides:
  Overwrite, Skip (the default), Overwrite all and Skip all for the rest,
  Cancel for the whole copy;
- **Cancel** (Esc, Ctrl+C): nothing is copied, T stays as it is, and no error
  box is shown (the marks stay). Only when an item was refused before the
  question, or in a Retry, the box lists what was not copied.

Then, for each read-only file that would be overwritten: `report.pdf is
read-only. Overwrite?` Yes, All, Skip (the default). A merge that meets no
taken name asks nothing. A skip is an answer, not an error: it is not in the
error list, `Copied N` does not count the item, and the item keeps its mark (a
folder too in which something was skipped).

**What is replaced.** Only the very file the question was about. What it was
(device, inode, size, times, mode) is noted before the question and read again
in the process that replaces it, right before its `mv -f`. A file written, or
replaced by another, meanwhile stays: `changed in the target during the copy`,
whatever its date is. A file that is gone meanwhile is a new name then. A name taken meanwhile stays too (`mv -n`): `appeared in the target
during the copy`. A replacement is one rename of a copy that is whole: at any
moment T has the old file or the new one. A link in T is replaced itself; what it
names is not touched. The renames of a merged folder run in that folder, after a check that it
is still the real folder at that place below T, no link on the way. After an `mv -f`
that failed the files are read once more: one that is still the old one was not replaced (its
staged copy vanished: a virus scanner), listed `not copied: its copy went from the staging
folder`; one that cannot be read or told then is listed `perhaps not copied: …`.
What the look before the question met in a merged folder (to be replaced or new, below a new
folder too) and is not in the staging folder at the end is listed the same way, though `cp`
reported nothing; one that is gone from the source as well only when it was to
replace something (`it is no longer there`).

On the Windows runtimes `prog` also names `prog.exe` where there is no `prog`. A copy is
taken for `prog` only under its real name, on both sides: when the staged `prog` is gone,
`prog.exe` does not go in its place.

**What is not.** In a folder of T that is not writable: `cannot replace: folder
not writable`. A folder of T that is another file system's mount: copy into it
by itself. An entry that T has under another name only (`LONGFI~1.TXT`,
`prog` for `prog.exe`), and the second of two entries that are one name in T:
no copy is ever put over one of the same job. Without an application (a call
in a script) a conflict is listed `already exists in the target` unless
POLICY says what to do; a read-only target is then listed.

Cancel in the finish: each file is old or new; the folder is listed `copied in part
(cancelled)`. **Retry** asks again, whatever was answered: what is in T by then nobody was
asked about (for a folder copied in part also the files the first run put there). Only Skip
all is kept, it replaces nothing. A caller's POLICY too is for the first run only, but
`skip`.

Known limits of conflicts. A moment is left between that last look and the rename: a
write into the old file then is lost. On the Windows runtimes a working folder is a path: a
folder of T replaced by a link in that same moment is not noticed; nor is a staged `prog`
that goes in it while a `prog.exe` is there. A file that vanishes from the staged copy of an
item T did not have (a whole new folder: nothing is asked about it, so its names are not read)
is noticed only when `cp` failed or said something: telling it would take one more
walk through the source and the copy at every copy. A mount of the same
device inside T (a bind mount) is not told from a folder: the rename there is a copy. MSYS2 and
Git-bash cannot replace a FIFO: listed. On a file system that gives a file another inode
number at each look nothing is replaced: `changed in the target`. Hard links in T are
broken by a replacement (the other names keep the old content). More than 2048 names that
are not ASCII in one folder of T, and an entry there under a name T holds for the same
(`é` in another Unicode form, `Имя` for `имя`): `its name in the target could not be
checked`, not replaced. Each merged folder takes up to two `mv` (one for what is new, one for
what is replaced): many small ones are slow. After a Retry with Skip a folder keeps its
mark though it is complete by then.

| Call | What | Status |
|---|---|---|
| `fv.fm.copyItems ITEMS T [NAME [REF [POLICY]]]` | the engine (what F5 calls): ITEMS the array of absolute paths (one given twice is one), T the target folder (absolute), NAME a new name for one item, REF `/dev/fd/N` of T held by the caller (a Retry's), POLICY what a conflict means: `''` ask (nobody to ask: listed), `all` overwrite, `skip`, `older` overwrite where the source is newer, `each` ask for each; for this run only: its Retry asks, but after `skip`. `errNew` first, `errEnd Copied TOTAL` at the end; `__FV_FM_CPN` the notes the message box shows | 0 ran (failures in the list), 1 nothing copied (T refused or not writable, cancelled before cp; all listed), 2 a bad call (no items, an item inside another, two with a NAME, a NAME with `/`, `.` or `..`, another POLICY, a job open), 3 cancelled while copying |
| `fv.fm._cpRetry T REF NAME POLICY (PATH KIND WHY)… LIST` | the Retry hook (`errRetry`), POLICY `''` or `skip`: KIND `''` copied again, `x` listed again with WHY, never run; a path it does not know refused | 0 (its list the whole truth), 1 a bad call |

### Move and rename: F6, Shift+F6

Design: [fm PLAN §6.2 S7, §6.4, §6.5](../docs/dev/fm/PLAN.md). F6 moves the
marked entries, else the focused one; the box (`Move 3 files to:`), its line
and its history are F5's, and one item may get a new name there. Shift+F6
renames the focused entry, whatever is marked: `Rename NAME to:` with its name
in the line; the focus goes to the new name. A `/` in that line, `.`, `..`, or the
name of a folder that is there: a message, nothing done; the name unchanged:
nothing. A name another file has: the question of "Conflicts". `..` is neither moved
nor renamed. The checks, the question, the messages, Cancel, Retry and
the error box (`Moved N of TOTAL; F failed`) are the copy's.

**How an item goes** is decided per item, by one function (`fv.fm._mvRoute`):

* **Renamed**: the source folder and T are on one device, and a file of
  kfm's own (`.kfm-mv-…`) that was renamed out of the source folder into T's
  staging folder kept its inode. One device number alone does not say it (two bind
  mounts, two btrfs subvolumes); on the Windows runtimes it has to. No data
  is read. `mv -n` for what is new, `mv -f` for an answered overwrite after the same last look as
  a copy's; with `--no-copy` where `mv` has it (GNU 9.2), so that it never
  turns into a copy. A folder takes what is mounted in it along.
  With a new name `mv` gets the flag that makes that name a name, not a folder to go into: `-T`, or
  the BSDs' `-h`, whichever a try once a session finds to replace a link to a folder itself.
  A folder that comes under the new name right before an `mv` that has only `-h` or neither
  takes the item in: what has the new name is compared with what was moved, and the list says where it is.
* **Copied, compared, deleted**: any other device, anything not known, every
  folder on an overlayfs, a folder to be merged with a mount point in it, and an item whose new
  name is a link where `mv` has no such flag (a copy replaces the link itself).
  A link that appears there only after this choice: nothing is run, the item is listed.
* **Another spelling** of the same entry's name, where the folder folds case
  (`readme` to `README`; `prog.exe` to `prog` on the Windows runtimes): two renames,
  through `.kfm-ren-…` in the same folder. The folder's real entries tell it: two
  hard links of one file are two entries, and one onto the other is refused.

**Merges.** A folder that meets a folder is walked down and its entries go one by one;
the source's folders that are empty after it are removed (`rmdir`, never
`rm`). A skipped file stays where it was, with the folders above it.

**The source of a copied item is deleted only when** the whole item was
placed, nothing in it was skipped, refused, late or missing, `cp` reported no problem
with it or with an item copied in the same batch, nothing was cancelled, no mount point is in it,
each of its folders is writable, and the copy, read again where it was placed, holds every
entry of the source with the same kind and size: kind and size only, no contents are
compared. That the source is the one `cp` read is what its identity says: the device, inode, size and
times of every file and folder, noted before `cp`. Those of all the folders are read again before the
first `rm`: one that is another, was put away and back, or had something added, replaced or
taken out keeps the whole source of its item (`it changed during the move`). Else the whole source stays and the item is
listed: `copied; source kept: WHY`, or `copied without 2 entries: …; source
kept`. What is deleted is only what was in the source before `cp`, is still the
same file and still has its copy in T: that is read again (of the copy only that it is there)
in the very process that then runs `rm -f -- ./NAME…`, in the real folder the file is in (every
step up from it compared, no link on the way). Then `rmdir`, the
deepest first. Never `rm -r`. A file written in its place, or anything that came after the look at the
folders, stays with the folders above it: `copied; a part of the source is left: …`.

**Refused**, besides what a copy refuses: `/`, a drive's or a share's
root, the jail; an item whose folder is not writable or cannot be held open; a merge into the
folder that holds the item (`T/m/m` into T); more than 64 source folders in one call;
a T that cannot be held open.

**Cancel** leaves every file whole in at least one place, and the list says
which: a renamed item is moved or not (`moved in part (cancelled)` for a merge); a
copied one before the finish left T and the source as they were; in the finish
the source stays (`copied; source kept: cancelled`); while the source is being deleted T has
all of it (`copied whole; the source may be deleted in part (cancelled)`). A **Retry** makes every check and asks every question
again; source folders it does not need are let go, so that more than 64 go in turns. A panel whose folder was moved shows the nearest folder that is still there.

Known limits. Copied to another file system: hard links become separate
files, ACLs and extended attributes are as `cp -p` leaves them, and an owner or a mode T
cannot keep may make `cp` report a problem: the source is kept then. A relative
link is moved as it is and may then name nothing, on any file system. A moment is left
between the last look at a file's identity and `rm`: a write in it is lost (`T` has
what the file was before). Where the tools tell times in whole seconds a file written in that second with its
size unchanged is not noticed. A file with two names among what is moved: its ctime is left out (each name deleted
changes it), so one written in its place with its size and mtime kept is not noticed. Of the folder the
items are in, only being put away and back tells (its ctime without its mtime): others may
work in it, and a folder put into another one and back may look like that; folders further up are not looked at.
Except on Linux, where a held fd names it, the source folder of a rename is
named by its physical path: one replaced in the moment between the check and `mv` is not
noticed. Whether a folder holds a mount point is asked of every entry's device number and, on Linux, of the
mount table (a bind mount of the same device is seen only there); where no tool tells them, the source
of a copied folder is kept. Where `find` has no `-printf` (macOS) and more than 64 items go at once, that is not
asked before the choice, and a folder to be merged is copied, compared and deleted. An `mv` without `--no-copy` that finds two
file systems after all copies, then deletes its source; cut short, the item is listed `perhaps cut
short: …`: a part of it may be in its folder only, another in the target only, so delete neither
before you looked into both. kfm killed in between can leave an empty `.kfm-mv-…` file in the
source folder, or a renamed entry under its `.kfm-ren-…` name.

| Call | What | Status |
|---|---|---|
| `fv.fm.moveItems ITEMS T [NAME [REF [POLICY]]]` | the engine (what F6 and Shift+F6 call): the words of `fv.fm.copyItems`; a rename is T = the item's folder with a NAME. `errEnd Moved TOTAL` at the end | as `fv.fm.copyItems` |
| `fv.fm._mvRetry …` | the Retry hook: `fv.fm._cpRetry`'s words | as there |
