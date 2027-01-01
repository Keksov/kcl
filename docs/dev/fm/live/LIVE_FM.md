# Owner live check: kfm (bin/kfm, the two-panel file manager)

Checks that need a real terminal window. Parts 1 to 11 take 10-15 minutes each and are independent
(each starts with the "session block" below). Write the result of each numbered step as **OK** or what
was seen (a screenshot helps for anything odd), and send the list back.

**Done on 2027-01-01** by the same script: Part 11, archives, in WT, and 11.2, 11.4, 11.6 and 11.10 in conhost and mintty
(results in `RESULTS_2027-01-01.md`). **Left for a person:** 11.A to 11.D.

**Done on 2026-12-28** by the same script: Part 8, the bookmarks (`Ctrl+D`), in WT, conhost and mintty
(results in `RESULTS_2026-12-28.md`). The same day: Part 9; `Ctrl+D` in MSYS2 and Cygwin; Parts 4, 8 and 9 in VS Code,
where some keys do not arrive (L-13 there).

**Already done on 2026-12-26** by a script (`fmdrive.ps1`; results in `RESULTS_2026-12-26.md`): Parts 1, 3
and 4, Part 5 in WT, and Part 2 with the window resized by a program. **Left for a person:** Part 2 by
dragging (2.1, 2.5, 2.8), Part 5 in conhost and mintty, Part 6, and
Part 7 if wanted. Part 0 is needed first only if the test folder is gone.

## The session block

Paste this first in **every** new Bash window used here (Git-bash, MSYS2 or Cygwin):

```
cd "$(cygpath -u 'C:\projects\kkbot\kbool')"
T="$(cygpath -u "${LOCALAPPDATA:?}")/Temp/kfmlive"
export KFM_JAIL="$T" KFM_SETTINGS="$T/settings"
git log -1 --oneline
```

* `KFM_JAIL` keeps every change kfm makes (F5 to F8) inside the test folder.
* It does **not** limit the command line or the editor. Type only the commands written here.
* `KFM_SETTINGS` keeps your own kfm settings (`~/.config/kfm`) untouched.
* The last line prints the version under test. Copy it into your answer (if `git` is not found, skip it).

## The windows

How to open each one is in `tools/termcheck/README.md`, "Open the terminal, then go to the folder".

* **WT**: Windows Terminal, *Git Bash* profile.
* **conhost**: Win+R, `conhost.exe C:\bin\Git\bin\bash.exe`.
* **mintty**: Start menu, *Git Bash*.
* **MSYS2**: Win+R, `C:\bin\msys64\msys2.exe`.
* **Cygwin**: Win+R, `C:\bin\cygwin64\bin\mintty.exe -`.
* **VS Code**: menu Terminal > New Terminal, Git Bash.

## If something goes wrong

* kfm does not react: wait 10 seconds, press `Esc`, then `F10`. If it still hangs, close **that
  terminal window** (or tab) with its X. Only that window holds the test.
* The prompt comes back but typing is invisible or the screen is garbled: type `reset` and press Enter.
* A screen says **The window is too small**: make the window larger.
* Note what was on the screen and what was pressed. A hang is a result too.

---

## Part 0 — Preparation (once, in WT)

Paste the session block, then this. It makes the test folder again from nothing, so it can be repeated
at any time.

```
rm -rf "${T:?}"
mkdir -p "$T/left/many" "$T/left/slow/a" "$T/right"
printf 'hello\n' > "$T/left/two words.txt"
: > "$T/left/файл кириллица.txt"
: > "$T/left/中文文件.txt"
: > "$T/left/rocket 🚀.txt"
: > "$T/left/.dotfile"
(cd "$T/left/many" && touch file{001..300}.txt)
(cd "$T/left/slow/a" && touch f{00001..05000}.txt)
for d in b c d; do cp -R "$T/left/slow/a" "$T/left/slow/$d"; done
head -c 200M /dev/zero > "$T/left/big.bin"
ls "$T/left"
```

0.1. It ends with a list: `big.bin`, `many`, `rocket 🚀.txt`, `slow`, `two words.txt`, and the Cyrillic
and Chinese names. **No error lines?** (The `slow` folder holds 20000 small files. Making it can take
a minute.)

**At the very end of all checks**, remove the folder:

```
unset KFM_JAIL KFM_SETTINGS
rm -rf "${T:?}"
```

---

## Part 1 — Windows Terminal with Git-bash

Open WT, Git Bash tab, paste the session block.

### Start and move

1.1. Type `bin/kfm "$T/left" "$T/right"`, Enter. **Two panels** with columns Name, Size, Modify time,
a command line under them and a bar `1Help … 10Quit` at the bottom? The left one lists the test files.
1.2. Press `Down`, `Up`, `End`, `Home`. **Does the bar move** each time without leftovers?
1.3. Press `Down` until `many` is highlighted, `Enter`. Then `PgDn`, `PgUp`, `End`. **Do you see**
`file001.txt … file300.txt` scrolling? Press `Backspace`: **back in `left`, with `many` highlighted?**
1.4. Press `Tab`, then `Tab` again. **Does the double frame move** to the right panel and back?
1.5. Press `F1`. **A list titled Keys?** Press `PgDn`, then `Esc`: **the panels as before?**
1.6. Press `F9`. **A menu line Left File Command Options Help Right?** Press `Right`, `Enter`, `Down`, `Down`.
**Does a menu open and the highlight move?** Press `Esc` until the menu line is gone.
1.7. Press `F9`, `Enter`, `v` (Left > Drive...). **A box Left drive with `C:` and others?** Press `Esc`.

### Marks, search, command line

1.8. Press `Down` until `big.bin` is highlighted, then `Ins` twice. **Are two rows coloured as marked**, and does the line
under the panel say `… bytes in 2 files`?
1.9. Press `*` twice. **Do the marks of the files invert and come back?**
1.10. Press `+`. **A box Select group with `Mask: *`?** Press `Esc`. Press `-`: **a box Unselect
group?** Press `Esc`.
1.11. Press `Ctrl+S`, type `tw`. **The line under the panel says `Search: tw`** and the highlight is on
`two words.txt`? Press `Esc`.
1.12. Type `ls` and press `Enter`. **Does the screen return to the panels at once**, with
`Exit status 0` under the left panel?
1.13. Press `Ctrl+O`. **The output of `ls`** (the test file names)? Press any key: **panels back?**

### View and edit

1.14. Put the highlight on `two words.txt`, press `F3`. **`hello` in the pager?** Press `q`:
panels back?
1.15. Press `F4`. **An editor with `hello`?** (It is vim unless `$EDITOR` is set.) Leave it: `Esc`,
then type `:q!` and Enter. **Panels back?**

### Copy, move, folder, delete

1.16. With `two words.txt` highlighted press `F5`. **A box `Copy two words.txt to:`** with the right
panel's folder? Press `Enter`. **Does the file appear in the right panel?**
1.17. Press `F5`, `Enter` again. **A question that 1 file exists in the target**, with `Overwrite all`,
`Skip all`, `Overwrite older`, `Ask for each`, `Cancel`? Press `s` (Skip all).
**Does the box close, with nothing else on the screen?**
1.18. Press `F5`, type `/c/Windows` (the first key replaces the text), `Enter`.
**Is it refused**, saying the target folder is outside the jail (`KFM_JAIL`)? Press `Enter` to close.
1.19. Press `F7`, type `newdir`, `Enter`. **A folder `newdir` in the left panel?**
1.20. With `newdir` highlighted press `Shift+F6`. **`Rename newdir to:`?** Type `renamed`, `Enter`:
**the folder is now `renamed`?**
1.21. Press `F6`. **`Move renamed to:`** with the right folder? `Enter`: **`renamed` left the left
panel and is in the right one?**
1.22. Highlight `many`, press `F5`, `Enter`. Then `Tab`, highlight `many` on the right, press `F8`.
**A question `Delete many?`** with `No` as the default? Press `y`. **A second question that the folder
is not empty?** Press `y`. **Is `many` gone from the right panel** (and still in the left one)?

### A cancel

1.23. Press `Tab` to the left panel, highlight `slow`, press `F5`, `Enter`, and **at once** `Esc`.
**A progress box, then a list with `slow — not copied (cancelled)`?** Press `Enter` (Close).
**The right panel has no `slow`, not even a part of it?** (If the copy ended before `Esc`, say so.)

### Leaving

1.24. Press `F10`. **The prompt comes back and the screen of before kfm is there?** Type `echo $?`:
**0?** **Do typed letters show, is the cursor visible, does the mouse wheel scroll the terminal as
usual** (no strange characters)?
1.25. Start again with `bin/kfm "$T/left" "$T/right"` and press `Alt+X`. **Same result?**

---

## Part 2 — A real resize (WT, Git Bash tab)

Session block, then `bin/kfm "$T/left" "$T/right"`. To resize, drag a corner of the window.

2.1. In the panels: drag smaller, then larger, slowly and then fast. **Do the panels, the command line
and the bottom bar follow**, with no broken lines and no old text left over?
2.2. Press `F1`, resize, then `Esc`. **Does the box stay centred and whole**, and the screen clean after?
2.3. Press `F9`, `Enter` (a menu open), resize. **Does the menu close** without doing anything, and the
panels redraw cleanly?
2.4. Highlight `two words.txt`, press `F5`, `Enter`. If no question about an existing file appears,
press `F5`, `Enter` once more. With that question on the screen, resize. **Is it still centred and
usable?** Press `Esc`.
2.5. Highlight `slow`, press `F5`, `Enter`, and resize while the progress box is up. **Does the box move
with the window**, and does the copy end? (If it ends too fast to resize, say so.) Close any list with
`Enter`. Then go to the right panel (`Tab`), highlight `slow`, press `F8`, `y`, `y`, and `Tab` back.
2.6. Make the window smaller than 40 columns by 12 rows. **A text `The window is too small` with the
size now and `needs 40x12`?** Press some letters and `Enter`: **nothing happens?** Make it large again:
**the panels are back as they were?**
2.7. Press `F1`, shrink below 40 x 12, then enlarge. **Is the Keys box still there?** Shrink again and
press `Esc` under the cover (it says `Esc closes the box`), then enlarge. **Is the box gone?**
2.8. Zoom the font with `Ctrl` + mouse wheel, in and out, several steps, in the panels and with the
`F1` box open. **Does the screen redraw cleanly at every step?** `Ctrl+0` sets the font back.
2.9. Below 40 x 12 with no box open, press `F10`. **kfm quits and the terminal is normal?**
2.10. Repeat 2.1, 2.3 and 2.6 in **conhost** and in **mintty** (paste the session block and start kfm
there). **Any difference?**

---

## Part 3 — Ctrl+C (WT, conhost, mintty)

Do all steps in each of the three windows. The important question: **does kfm quit** when `Ctrl+C` is
typed? It should not. If it does, the prompt comes back: type `echo $?` and write the number (130
means the terminal sent an interrupt), then start kfm again.

Session block, then `bin/kfm "$T/left" "$T/right"`.

3.1. In the panels type `abc` (it appears on the command line), press `Ctrl+C`. **Is the line emptied**
and kfm still there?
3.2. Press `Ctrl+C` again on the empty line. **Nothing happens?**
3.3. Press `F1`, then `Ctrl+C`. **The box closes?** Press `F9`, `Ctrl+C`: **the menu closes?**
3.4. Press `F8` on `two words.txt`, then `Ctrl+C`. **The question closes, nothing is deleted, kfm is still
there?** The same with `F5` and with `F7` after typing a few letters.
3.5. Highlight `slow`, press `F5`, `Enter`, then `Ctrl+C` at once. **Is the copy cancelled** (a list with
`not copied (cancelled)`), kfm still there? Press `Enter` to close the list.
3.6. Type `sleep 30`, `Enter`, wait 2 seconds, press `Ctrl+C`. **Back in the panels at once**, with
`Exit status 130` under a panel, kfm still running?
3.7. `F10`. **The terminal is normal** (typing shows, `Ctrl+C` at the prompt gives a new prompt line)?

---

## Part 4 — Keys that have not been tried in a terminal yet

For each key and terminal write **OK**, or what happened (nothing, a terminal menu, full screen, ...).
Every key that does not arrive still has a menu item, given in the table. To check the bytes a terminal
sends instead of what kfm does: `bash tools/termcheck/termcheck.sh --only kfm`.

Session block, then `bin/kfm "$T/left" "$T/right"` in each terminal. Press `Ctrl+C` to empty the
command line between keys that write into it.

Preparation for the history keys: type `echo one`, `Enter`, `echo two`, `Enter`.

| Key | What must be seen | The same from the F9 menu |
|---|---|---|
| `Ctrl+S` | `Search:` under the panel (`Esc` ends) | Command > Quick search |
| `Ctrl+O` | the main screen, any key returns | Command > Main screen |
| `Ctrl+U` | the two panels change places (press again) | Command > Swap panels |
| `Ctrl+D` | a small menu at the panel's upper left corner (`Esc`) | Command > Bookmarks |
| `Alt+Down` | a window `Places` under the panel's title (`Esc`) | Command > Places shown before |
| `Ctrl+R` | a file made outside kfm appears (see below) | Left or Right > Read again |
| `Ctrl+X`, then `p` | the highlighted name on the command line | Command > Insert name |
| `Ctrl+X`, then `t` | the marked names (mark two with `Ins` first) | Command > Insert marked names |
| `Alt+.` | `.dotfile` disappears; again: it is back | Left or Right > Show dot files |
| `Alt+Enter` | the highlighted name on the command line | Command > Insert name |
| `Alt+P`, `Alt+N` | `echo two`, then `echo one`; `Alt+N` goes forward | Command > Command history |
| `Shift+F4` | a box `New file` (`Esc`) | File > New file |
| `Shift+F6` | a box `Rename … to:` (`Esc`) | File > Rename |
| `Ctrl+PgDn` on `many` | inside `many` | none (`Enter` does it) |
| `Ctrl+PgUp` | one folder up | none (`Backspace` on an empty line) |
| `+` | a box `Select group` (`Esc`) | File > Select group |
| `-` | a box `Unselect group` (`Esc`) | File > Unselect group |
| `*` | the marks of the files invert | File > Invert selection |
| `Space` on `many` (empty line) | the name turns red, its size instead of `<DIR>`, the highlight stays | none (`Ins` marks) |
| `Ctrl+L` | a box with files, folders, size, on disk, free (`Enter`) | File > Statistics |

For `Ctrl+R`: in Explorer open `%LOCALAPPDATA%\Temp\kfmlive\left`, make a new text file there, then
press `Ctrl+R` in kfm. (A name that uses an emoji may be written as `$'...\360...'` on the command line.
That is right.)

Results (one row per key, one column per terminal):

| Key | WT | conhost | mintty | MSYS2 | Cygwin | VS Code |
|---|---|---|---|---|---|---|
| Ctrl+S | | | | | | |
| Ctrl+O | | | | | | |
| Ctrl+U | | | | | | |
| Ctrl+D | | | | | | |
| Alt+Down | | | | | | |
| Ctrl+R | | | | | | |
| Ctrl+X p | | | | | | |
| Ctrl+X t | | | | | | |
| Alt+. | | | | | | |
| Alt+Enter | | | | | | |
| Alt+P / Alt+N | | | | | | |
| Shift+F4 | | | | | | |
| Shift+F6 | | | | | | |
| Ctrl+PgUp / PgDn | | | | | | |
| + - * | | | | | | |

(Windows Terminal and conhost take `Alt+Enter` for full screen; press it again to return.)

---

## Part 5 — The mouse (WT; then conhost and mintty if time allows)

Session block, then `bin/kfm "$T/left" "$T/right"`.

5.1. Click a row in the left panel. **Is it highlighted?** Click a row in the right panel:
**does that panel become active?**
5.2. Double-click `many` on the left. **Inside the folder?** Double-click `..`: **back?**
5.3. Right-click a file. **Marked**, and the highlight one row lower? Right-click it again: **unmarked?**
5.4. Enter `many` and turn the wheel over the panel. **Does the list scroll?**
5.5. Click `1Help` on the bottom bar. **The Keys box?** Turn the wheel in it, then click `OK`.
5.6. Click `7Mkdir` on the bottom bar: **the folder box?** Click `Cancel`.
5.7. Click `9PullDn`, then `File` on the top line, then `New file`. **A box `New file`?** Click `Cancel`.
5.8. In conhost: if a drag only selects text and clicks do nothing, write that.
5.9. `F10`. **After kfm ends the mouse works as usual** in the terminal?

---

## Part 6 — Look and speed (WT; glance at the others)

Session block, then `bin/kfm "$T/left" "$T/right"`.

6.1. **Are the colours readable** (marked rows, the highlight, boxes, the menu)?
6.2. **Are the frames whole**, and the column lines straight down the panel?
6.3. Look at the rows with the Chinese name, the emoji and the Cyrillic name. **Do the column lines stay
in line**, also when the highlight passes over them?
6.4. Move fast through `left` and `many`. **Any flicker?**
6.5. In `many`, hold `Down` for 3 seconds and let go. Then hold `PgDn`. **Does the list stop when the key
is released, or does it keep moving behind?** (A matter of feeling: say what you feel.)
6.6. Enter `slow`, then `a` (5000 files). **How long does it feel?** `Backspace` twice.
6.7. `F10`, then `bin/kfm "$T/left" "$T/right"` again. **How long until the panels show?**
6.8. Optional: `NO_COLOR=1 bin/kfm "$T/left" "$T/right"`. **Is it usable in one colour?** `F10`.

---

## Part 7 — Optional: Linux over ssh

In a WT tab connect to the machine and go to a checkout of the repository
(`git clone --recurse-submodules` if there is none; branch `perf` of kbool while kfm is not in `main`:
`git checkout perf && git submodule update`). Then:

```
T=/tmp/kfmlive
export KFM_JAIL="$T" KFM_SETTINGS="$T/settings"
```

7.1. Paste the block of Part 0.
7.2. Do 1.1-1.6, 1.8-1.13, 1.16, 1.22, 1.24 of Part 1 (skip the `C:` drive step). **All as in WT?**
7.3. Do 2.1 and 2.6, and 3.1, 3.5, 3.6.
7.4. Remove: `unset KFM_JAIL KFM_SETTINGS; rm -rf /tmp/kfmlive`.

---

## Part 8 — Bookmarks: Ctrl+D (WT; 8.4 to 8.7 in conhost and mintty too)

Paste the session block, then this. It makes a folder whose rows are all small programs: a double click that
goes wrong would run one of them and leave the file `RAN`.

```
mkdir -p "$T/prog" "$T/gone"
for i in {10..40}; do printf '#!/bin/sh\necho ran >> "%s/RAN"\n' "$T" > "$T/prog/p$i"; done
chmod +x "$T/prog/"p*
rm -f "$T/RAN" "$T/settings.bookmarks"
bin/kfm "$T/left" "$T/right"
```

8.1. Type `abc`, press `Ctrl+D`. **A menu in the upper left corner of the left panel** with `Add this place...` and
`Edit the list...`? Press `Esc`. **The panels as before, `abc` still there?** `Ctrl+C` empties the line.
8.2. `F9`, `c`, `b`. **The same menu?** Press `Ins`. **A box with the title `left` and the letter `l`?** Press `Enter`.
8.3. Type `cd ../prog`, `Enter`, then `Ctrl+D`, `Ins`, `Enter`. Type `cd ../gone`, `Enter`, and again `Ctrl+D`, `Ins`,
`Enter`. Press `Ctrl+D`. **Three lines: `l left`, `p prog`, `g gone`?** Press `l`. **The left panel shows
`left`?**
8.4. Switch the keyboard to **Russian**. Press `Ctrl+D`. **The menu?** Press the key where `p` is (`з`). **The panel
shows `prog`?** Press `Ctrl+D`, then the key of `l` (`д`): **`left` again?** Switch the keyboard back.
8.5. Press `Ctrl+D` and **double-click** the line `prog`. **The panel shows `prog`, and nothing else happens** (no
flash of the main screen, no `Exit status`)? Do it three times (`Ctrl+D`, `l` between them).
8.6. In `prog` press `Ctrl+D` and click the empty right panel. **Only the menu closes?** Do it once more with a
double click.
8.7. Press `Tab`, `Ctrl+D`, `p`: **the right panel shows `prog`?** Then `Ctrl+D`, `F4`. **The list of three bookmarks?**
Double-click the button `OK`. **Only the box closes?**
Press `F2` and double-click the button `Ok`. **Only the message closes?** `F9`, `c`, double-click `Swap panels`. **The panels
change places, once?** (Press `Ctrl+U` to put them back.)
Press `F10` and type `ls "$T/RAN"`. **`No such file or directory`?** (If the file is there, a program was run.)
8.8. Start kfm again: `bin/kfm "$T/left" "$T/right"`. Press `Ctrl+D`, `F4`, highlight `gone`, press `Enter`. **A box with
its title, letter and folder?** Change the title to `Away`, `Enter`, then click `OK`. `Ctrl+D`: **`Away` is there?** `Esc`.
8.9. Type `rmdir ../gone`, `Enter`. Press `Ctrl+D`, `g`. **A message `Cannot read folder …: does not exist`**, and after
`Enter` the panel is where it was?
8.10. Make the window about 40 columns by 12 rows (the line `The window is too small` must not show). `Ctrl+D`: **the
whole menu is there?** `Esc`, `F9`, `c`: **`Bookmarks` and `Insert` in the box?** Press `i`: **four `Insert ...` items?**
Press `Esc` three times, not too fast (L-8). `Ctrl+D` and resize: **the menu closes?** `F10`.
8.11. Remove what this part has made: `rm -rf "${T:?}/prog" "${T:?}/gone" "${T:?}/RAN" "${T:?}/settings.bookmarks"`.

## Part 9 — The settings box: F9, Options (WT; 9.1 to 9.9 in conhost and mintty too)

By the script: `fmdrive.ps1 -Script part9a`, `part9b` and `part9c` (9.11). By hand, after the session block:

```
export KFM_SETTINGS="$T/settings.part9"
bin/kfm "$T/left" "$T/right"
```

9.1. Press `F9`, `o`, `v`. **A box `Viewer and editor` with two lines, `OK` and `Cancel`?**
9.2. Type `less -N`, press `Tab`, type `nano`, press `Enter`. **The box closes without a message?**
9.3. Highlight `two words.txt`, press `F3`. **The text with a line number?** Press `q`. **The panels as before?**
9.4. Press `F4`. **nano with the file?** Press `Ctrl+X`. **The panels as before?**
9.5. Press `F9`, `o`, `v`, type `nosuch` over the marked text, press `Enter`. **`nosuch was not found. Keep it anyway?`** Press
`n`. **The box still open on that line?** Click `OK`: **the question again?** Press `Esc` twice.
9.6. Press `F9`, `o`, `v`, click the second line, type `x`, click `Cancel`. Open the box again. **`less -N` and `nano`?**
9.7. Type `less "a`, press `Enter`. **A message about the open quote?** Press `Enter`. **The box still open?**
9.8. Mark the line (`Home`, `Shift+End`), type `nosuch`, `Enter`, `y`. Press `F3`. **A message that names `F9, Options`?**
9.9. Press `Enter`, `F10`, start kfm again, press `F9`, `o`, `v`. **`nosuch` and `nano` are there?** Empty both lines, click
`OK`. Press `F1`, `End`. **The programs are named there?** `Esc`, `F10`.
9.10. Make the window about 45 columns by 13 rows, start kfm, press `F9`, `o`, `v`. **The whole box is there?** Make the window
larger. **The box in the middle, its text kept, the command line's prompt whole?** `Esc`, `F10`.
9.11. Make the window about 41 columns by 13 rows, start kfm, press `F9`. **`Cmd` in the bar instead of `Command`?** `c`: **the
command menu?** `Esc`, `F10`. Then `rm -f "$T/settings.part9"`.

## Part 10 — Places and commands: Alt+Down, Alt+H (WT; 10.2 to 10.5 in conhost and mintty too)

**Done on 2026-12-30** by the script, in WT, conhost and mintty (`RESULTS_2026-12-30.md`). Left for a person: 10.A to 10.C at
the end of this part. To repeat it by hand, paste the session block, then this:

```
mkdir -p "$T/places/alpha" "$T/places/beta" "$T/places/gone"
export T KFM_SETTINGS="$T/settings.part10"
bin/kfm "$T/left" "$T/right"
```

10.1. Type `cd ../places/alpha`, `Enter`, press `Ins` or type `true`, `Enter` (something done there). Type `cd ../beta`,
`Enter`, type `true`, `Enter`, `cd ../gone`, `Enter`, `true`, `Enter`, `cd ../../left`, `Enter`.
10.2. Press `Alt+Down` (in Windows Terminal it may move between panes: then `F9`, `c`, `p`, and note that). **A window
`Places` under the left panel's title, `gone`, `beta`, `alpha` newest first?** Type `bet`. **Only `beta`, the title
`Places: bet`?** `Backspace` three times: **all rows back?**
10.3. Press `Down`, `Enter`. **The panel shows `beta`?** `Alt+Down`, `Enter`: **back in `left`?**
10.4. Press `Alt+Down`, then `Tab`. **The window `Commands` with `true` and the `cd` lines?** `Tab`: **the places again?**
Press `Enter` on a command after `Tab`: **it is on the command line, not run?** `Ctrl+C`.
10.5. Press `Alt+Down` and **double-click** a row that has a file of the panel behind it. **The panel goes there and nothing else
happens?**
10.6. Type `rmdir $T/places/gone`, `Enter`. `Alt+Down`, choose `gone`. **A message, then `Remove … from the list?` with
`No` as the default?** `Enter`; `Alt+Down`: **`gone` is still there?** Choose it again, press `y`. `Alt+Down`: **it is
gone?** Highlight `alpha`, press `Del`. **The row goes, the window stays?** `Esc`, `Alt+Down`: **still gone?** `Esc`.
10.7. Make the window about 40 columns by 12 rows. `Alt+Down`: **the whole window over the panels, the close mark and the
rows?** Make it larger while it is open: **the window in the middle, its rows kept?** `Esc`.
10.8. `F10`, start kfm again with the same command. `Alt+Down`: **the places of the last session?** `Alt+H`:
**`No commands yet`?** `Esc`, `F10`.
10.A. In `left`, press `Alt+Down`. **Is the title `Places` easy to read? Does the window open without a wait you notice?** `Esc`.
10.B. Press `Alt+Down`, then drag the terminal window's corner to make it smaller and larger. **Does the list stay whole, with
nothing left behind on the panels?** `Esc`.
10.C. Press `Alt+Down`, hold `Down`, then turn the mouse wheel over the list. **Does the highlighted row follow smoothly?** `Esc`.
10.9. Remove what this part has made: `rm -rf "${T:?}/places" "${T:?}"/settings.part10*; unset KFM_SETTINGS`.

## Part 11 — Archives (WT; 11.2, 11.4, 11.6 and 11.10 in conhost and mintty too)

It needs 7-Zip on the computer for the zip. Paste the session block, then this:

```
rm -rf "${T:?}/arc"
mkdir -p "$T/arc/from/docs/deep" "$T/arc/to"
for i in {1..9}; do printf 'file %s\n' "$i" > "$T/arc/from/docs/f$i.txt"; done
printf 'deep\n' > "$T/arc/from/docs/deep/one.txt"
printf 'hello\n' > "$T/arc/from/note one.txt"
printf 'привет\n' > "$T/arc/from/файл.txt"
head -c 60M /dev/urandom > "$T/arc/from/big.dat"
bin/kfm "$T/arc/from" "$T/arc/to"
```

Pack:

11.1. Highlight `docs`, press `Ins`. Mark `note one.txt` and `файл.txt` with `Ins` too (not `big.dat`). Press `Alt+F5` (if nothing comes: `F9`, `f`, then `Pack...`).
**A box `Pack 3 entries to:` with a path that ends in `from.zip`, and a row `Endings:` under it?** Press `End`. **The cursor is behind `.zip`?** Press `Enter`.
**The right panel has `from.zip`, the marks on the left are gone?**

Look into it:

11.2. Press `Tab`, highlight `from.zip`, `Enter`. **The title ends in `from.zip`, and `docs`, `note one.txt` and `файл.txt` are in the panel?** Go into `docs`, then press
`Backspace` twice. **Out again, the highlight on `from.zip`?**
11.3. `Enter` on `from.zip`. Highlight `note one.txt`, press `F3`. **The text `hello`?** `q` (or `Enter` in a box). Highlight `docs`, press `Space`. **A size in its row?** `Space` again takes the mark off.
Press `F4`. **A box says that it cannot be done in an archive yet?** `Esc`.

Change it (the right panel is in `from.zip`):

11.4. Press `F7`, type `new folder`, `Enter`. **The folder is there?** Highlight `note one.txt`, press `Shift+F6`, change the name to `note two.txt`, `Enter`. **The new name?**
Press `F8`. **`Delete note two.txt from from.zip?`, `No undo.`, `No` the default?** `Enter`. **Still there?** `F8`, `y`. **Gone?**
11.5. Press `Tab` (left panel, the folder `from`). Highlight `note one.txt`, press `F5`. **The line of the box has the title of the archive?** `Enter`. **It is in the archive?** `F5`, `Enter` once more.
**`1 file is in the archive already: note one.txt. Replace it?`, `No` the default?** `Esc`.
11.6. Highlight `файл.txt`, press `F6`, `Enter`, and `y` at the question. **It is gone from the left panel, and in the archive?** Press `Tab`, highlight `файл.txt`, press `F6`, `Enter`.
**It is back in the left panel, and gone from the archive?** Press `F3` on it there. **`привет`?**

Cancel:

11.7. Left panel: highlight `big.dat`, press `F5`, `Enter`, and, as soon as the box `Packing` is there, `Esc`. **The box goes within about a second, the archive has no `big.dat`, `big.dat` is still on the left?**
Right panel: press `Ctrl+R`. **The archive is as it was?**

Unpack and test:

11.8. Right panel: `Backspace` until `from.zip` is highlighted. Press `Alt+F9` (else `F9`, `f`, `Unpack...`). **A box `Unpack from.zip to:` with the other panel's folder?** Put a cross at
`Each into a folder of its own` (`Alt+O`, or `Tab` and `Space`), `Enter`. **A folder `from` on the left, with `docs` in it?**
11.9. Right panel, on `from.zip`: `F9`, `f`, `Test archive`. **`from.zip is whole.`?** `Enter`.
11.10. Press `F1`, `End`. **The archives are named in the last part?** `Esc`, `F10`. Type `ls -A "$T/arc/to"`. **Only `from.zip`, nothing with `.kfm` in its name?**

A tar.gz, shorter:

11.11. Start kfm again with the same command. Highlight `docs`, `Alt+F5`, `End`, change `.zip` to `.tar.gz`, `Enter`. `Tab`, `Enter` on `docs.tar.gz`, go into `docs`, highlight `f1.txt`, `F8`, `y`.
**Gone?** Press `Shift+F6` on `f2.txt`. **A box says that a tar cannot have an entry renamed?** `Enter`, `F10`.

For a person:

11.A. **Are the questions clear before you read the manual?** Above all 11.5 (one question for all files) and the box of `Alt+F5` (the ending is the format).
11.B. **Is the waiting bearable?** F5 into `from.zip` and F6 out of it take about 3 to 4 seconds on this laptop.
11.C. Press `Alt+F5` with a long path in the line. **Would you rather see the end of the line (the name) at once than its beginning?**
11.D. Drag the window's corner while `Packing` is on the screen (`big.dat`, `F5`). **The box in the middle, nothing left behind?** `Esc`.
11.12. Remove what this part has made: `rm -rf "${T:?}/arc"`.
