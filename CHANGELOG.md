# Changelog — kcl

kcl is the class library of kbool: bash ports of Free Pascal / Delphi units
(`TList`, `TStringList`, `TDictionary`, `TIniFile`, `TPath`, `TRegEx`, ...) and
wrappers around GNU command-line tools (`TGrep`, `TSed`, `TAwk`, ...). This file groups the whole history by phase, newest first. The
unit list and the contract every unit meets are in [README.md](README.md).
Commit hashes in parentheses point at the change for readers who want the diff.

## Unreleased

### kfm: the files of a server (2027-01-02)

* **Ctrl+F in kfm connects to a server** by ssh: `me@host`, `me@host:/srv`, `me@host:2222:/srv`; also `cd sftp:me@host:/srv`, a bookmark, Alt+Down. F3, F5 from
  there, Space and Ctrl+L work. Nothing at the server can be changed yet.
* ssh logs in with the user's own settings, keys and agent. A new host key is asked about, a changed one is refused. A password is typed into a box, and is
  kept in kfm's memory, nowhere else, until the panel leaves the server.
* New unit **fv.fmsftp**, class `TFmSftp`, the plugin `sftp` of kfm, on tremote. kfm loads it at the first server.

### kfm: over-long names on a network path (2027-01-02)

* **Fixed:** on a network path (`//server/share`) F3, F5, F6, Shift+F6 and F8 did not work on names of more than 255 bytes: `cmd`'s `dir` and
  `del` take no such path in the form that has no limit of length. Windows PowerShell does these two now.
* **Fixed:** F6 of a folder with such a name from a network path to a drive did not see a link in it and deleted the source with it; the
  source stays now, and the list says so, as on a drive.
* **Fixed:** in a folder whose name ends in a dot, beside one without it (`X.` and `X`), F8 of such a name deleted the file of that name in the
  neighbour as well, and F6 into such a folder put the file into the neighbour. Both are refused now, before anything is done.
* **Fixed:** F6 of such a name between two shares, or two drive letters, of one volume: an Esc could leave a part of the file under its
  name in the target, told as moved. It goes through the staging folder now and is compared, as between two drives.
* **tdirectory**: `entriesFull` tells the whole names of a folder on a network path too.

### fv.app, kfm on Windows: a terminal killed while an editor is open (2027-01-02)

* **kfm no longer stays behind when its mintty is killed while an editor, a pager or a shell that it started is
  open in it.** Both end within about two seconds, as when the window is closed. The same for every program that
  uses `fv.app.dosShell`. Git-bash, MSYS2 and Cygwin.
* A Windows program with a window of its own (Notepad, for one) stays open, with what is not saved in it; only kfm
  ends. A native console program (a server, `ping -t`) may run on too, without a terminal.

### thttpserver, tpipe: a stop that could hang on bash 5.1 (2027-01-02)

* **thttpserver** on bash 5.1 (Ubuntu 22.04): a forced stop of a listener could hang, one of 1100 in a test. bash 5.1 can lose the timeout of
  a read when a child ends at that moment, and the pause of the stop was such a read. It is a `sleep` there now. bash 5.2 and later never had it.
* **tpipe**: the same pause in the stop of a producer's tree; there it took another child of the script ending at that moment.

### tpipe: three more hangs on Linux (2027-01-02)

All of them rare, and only under load; the wrappers that run over tpipe (`TGrep`, `TSed`, `TAwk`, ...) had them too.

* A call whose producer ended very fast could wait until every other child of the script had ended, for ever beside a server: bash 5.1 and 5.2,
  one of 1400 calls on 5.2.37 under load.
* `first` or `stop` right when a function producer was starting a program could last as long as that program: one of 300 to one of 900
  stops, on bash 5.3 more rarely.
* Each program that a function producer starts only after the stop gets a `TERM` when it has run for 5 s, the programs of the function's own
  EXIT or `TERM` trap too; before there was no bound. A program that such a trap runs by `exec` gets one at once.

### tremote: a server's folders by ssh (2027-01-02)

* New unit **tremote**, class `TRemote`: one `ssh` that is kept, and folders at its other end listed and counted over it; names with any bytes in
  them. It needs nothing there but `sh`, `stat`, `find` and `awk`, GNU's or not.
* An unknown host key, a pass phrase or a password come to a function of yours; a changed key is refused. A secret is in no file, no argument
  and no environment variable, and is remembered only after `KeepSecret`.
* It works with the `ssh.exe` of Windows too, and over a jump host.
* `Get`: files and folders from there into an empty folder here, over the same connection. What is there afterwards is whole; what is missing, was
  changed while it was read, or could not be read there to its end has its reason by name. Nothing is written outside of that folder, whatever the server sends.
* **tjob**: `tjob.add -f FD`, twice at most, hands an open descriptor of the script to a tool, as its 3 and 4.

### kfm's plugins: questions and connections (2027-01-02)

* A plugin of **kfm** can ask the user, Yes or No, or for a password that is shown as stars and that kfm keeps nowhere; it can offer a connection
  by Ctrl+F, count by a job, and say that its server is not reached, so that the panel stays. The plugin `sftp` uses all of this.
* **fv.app**: `FV_APP_SHELL_CLOSE` names descriptors that a program started by `fv.app.dosShell` does not get.

### kfm: changing an archive (2027-01-01)

* **kfm**: in a zip, 7z, tar or compressed tar F8 deletes, F7 makes a folder, Shift+F6 renames (not in a tar).
* **kfm**: F5 and F6 in a folder copy and move into the archive of the other panel; F6 in an archive moves out of it.
* **kfm**: Alt+F5, or File, `Pack...`, packs the marked files into a new archive; the ending of its name is its format.
* The new archive is made beside the old one, tested and compared, and only then takes its place. When something goes wrong, or after an Esc,
  the old one is there as it was. F6 deletes a source only when it is in the archive and has not changed meanwhile.
* Not yet: F4 in an archive, and copying from one archive straight into another. A rar is read only.

### kfm: out of an archive (2027-01-01)

* **kfm**: in an archive F3 shows a file, and F5 copies files and folders out of it, with the questions of an ordinary copy.
* **kfm**: Alt+F9, or File, `Unpack...`, unpacks the marked archives, or the highlighted one, each into a folder of its own when you want that.
* **kfm**: File, `Test archive` says whether an archive is whole.
* A damaged file is not copied; for a folder in which something is damaged or missing kfm asks first. No password can be given.
* To unpack or test a zip takes 7-Zip or Info-ZIP's `unzip`.

### kfm: a look into archives (2026-12-31)

* **kfm**: Enter on a zip, 7z, rar, tar or compressed tar shows what is in it, like a folder; `..` leads out again. Ctrl+PgDn does so with any
  file that is an archive by its content (`.docx`, `.jar`). Nothing is unpacked to show it.
* **kfm**: Space on a folder and Ctrl+L count in an archive too, without unpacking.
* **kfm**: a script or a program whose name ends like that of an archive (`run.tar`) is not run by Enter any more; type `./run.tar` on the command line.
* A zip can be looked at without other programs; a tar needs GNU tar, a 7z and a rar 7-Zip.
* New unit **fv.fmarc** (kfm's plugin `arc`), loaded at the first archive.

### tjob: tools without a terminal, a private folder, an honest cancel (2026-12-31)

* **tjob**: `tjob.new -t` runs the tools of the job without a terminal, so that none of them (ssh, an `unzip` that wants a
  password) asks over your screen or takes your keys. It needs `setsid` or perl; `tjob.get session` says which was found.
* **tjob**: `tjob.stage -p [T]` makes the staging folder private (mode 700); without T in `$TMPDIR`, else in `/tmp`.
* **tjob**: a batch that a cancel found running never has status 0 in `TJOB_STATUS` any more, it has 137: a tool that catches TERM
  and ends well, or one ended by `kill -f` on Windows, looked as if it had finished.
* **tjob**, **kfm**: on a Linux with the coreutils of uutils (Ubuntu since 25.10) each tool of a job left a folder `.tmpXXXXXX` in `$TMPDIR`: its
  `stdbuf` does not remove it. Now it is called once a session, and that folder is removed. The folders of before can be deleted.
* **tjob**: `tjob.toolOf B` says what batch B runs (the tool's name, `env` passed over) and whether it was added with `-i`.
* **tjob**: a staging folder at the root of a drive (`C:/`) was never removed; a cancel under `set -f` left the tool's
  children running; `tjob.new -t` under `PERL5OPT=-w` put a warning into every batch, and a relative `PERL5LIB` made
  perl load modules from the folder a batch runs in.

### tarchive: what is in an archive, a part of it unpacked, an archive changed (2026-12-31)

* New unit **tarchive**: zip, 7z, rar, tar and the compressed tars, through the programs that are there (GNU tar, 7-Zip, unzip).
  `kindOf`, `can`, `list` (the entries as arrays, also as two halves for a job), `folder`; `pick`, `extractJob` and `manifest` to unpack a
  part and to compare it by ttreecmp; `testJob`. A zip is listed without any of the programs.
* A tar, compressed or not, can be made (`createJob`), added to (`addJob`) and deleted from (`deleteJob`), with GNU tar. The old archive is never written
  to: the command makes a new one beside it, and `testJob` and `verify` say whether that is complete. What stays is copied block by
  block, headers included; a tar that can be read in two ways is refused.
* A zip and a 7z can be made, added to, deleted from, and an entry or a folder in them can get another name (`renameJob`), all by 7-Zip on
  a copy; `renamed` gives the listing that `verify` has to find then. A rar can only be read. What 7-Zip would store wrongly, or wait at
  for ever, is refused beforehand, with the reason.
* What an archive says is not trusted: names that lead out are marked and never unpacked, limits on the size of a listing, no question
  for a password, a damaged compressed tar is an error also where GNU tar says nothing.
* It needs no screen.

### kfm: the places shown before, Alt+Down (2026-12-30)

* **kfm**: Alt+Down opens a list of the places the panel has shown, the newest first; Enter goes there, the highlight on
  the entry it was left on. Typed text leaves only the rows that hold it, Del forgets one. Each panel has its own list, the last 50, kept
  between sessions beside the settings (`left.places`, `right.places`); a folder that was only passed through is not kept.
* **kfm**: Alt+H, the commands typed, has the same window with the same search; Tab goes from one list to the other. The
  commands are still for the session only, never in a file.
* **kfm**: a place that is gone is told apart from one that may not be entered; the first can be taken out of the list.

### tjob, kfm: a job no longer stands still on bash 5.1 (2026-12-30)

* **kfm** on bash 5.1 (Ubuntu 22.04): the box of a copy, a move or a delete could now and then stand still when a tool had
  ended, until a key was pressed: bash 5.1's timed read can lose its timeout when a child ends at that moment. No
  file was at risk. bash 5.2 and later never had it.
* **tjob**: `tjob.guard SECONDS` before a timed read of your own and `tjob.guard` after it: on bash 5.1 the watchdog ends
  a read that has lost its timeout.

### ttreecmp: is the copy of a tree whole (2026-12-30)

* New unit **ttreecmp**: what is in a list of files and folders and in their copy, compared: a verdict per item, what
  differs, and of the complete items the files and folders of the source, which may be deleted then. Moved out of kfm,
  which behaves as before. Answers in `RESULT`, `REPLY` is kept; a malformed call, list or manifest is rc 2 and leaves
  no older answer. A manifest is six plain arrays that a script may fill itself, from an archive's listing for one.
* **kfm**: a file that `find` failed to list is no longer reported as gone: it is looked at again on its own.
* **kfm**: when bash loses the status of a `stat` (254) while a copy is checked, the check is made once more; before, the
  sizes counted as not known and the source was kept.

### tjob: kfm's job runner is a unit of its own (2026-12-29)

* New unit **tjob**: external tools run one after the other in the background of the script, with a private staging
  folder, a cancel that kills the tool with all it started, and a watchdog that does so when the script is killed.
  Moved out of kfm, which behaves as before. Answers in `RESULT`; `tjob.new -m MARK` names the staging folder and the
  messages; a malformed call is rc 2 and changes nothing.
* On macOS, in a script with `set -C` (noclobber), the watchdog was not reached and removed the staging folder at once:
  fixed. (kfm sets no noclobber.)

### TPipe.stop on Windows; fv.video, kfm and tpipe on kproc (2026-12-29)

* **tpipe**: on Git-bash, MSYS2 and Cygwin `TPipe.stop` could last as long as the producer: a signal sent to a process
  in the middle of an `exec` is lost there (1 to 4 stops of 50 when the producer execs just then). `TERM` is now sent
  again for up to 1 s, so a producer's own `TERM` handler can run several times. Still no `KILL`.
* **fv.video**: when the terminal reader does not start, ending it can no longer hang on a lost signal.
* **fv.video, kfm, tpipe** use kkore's new unit `kproc` in place of their own copies.

### thttpserver: no hang on macOS when the port is busy (2026-12-29)

* **thttpserver** over GNU netcat on macOS: with the port taken, `Serve` now always returns 1 with nc's message. Rarely
  (about 1 start in 700 on a loaded machine) it hung instead, without a word, and TERM did not end it.

### fv.keyboard: a key is no longer cut in two on a loaded Windows machine, in VS Code (2026-12-29)

* **fv.keyboard**: when the terminal speaks the kitty keyboard protocol, the byte after an ESC and those that follow
  are awaited 1 s instead of 0.1 s (0.02 s off Windows). The Esc key has a code of its own there, so no key gets
  slower. In kfm, in the VS Code terminal, `Ctrl+D` on a Russian layout could end as `[1074;5u` on the command line.
  A set `FV_ESC_TIMEOUT` still decides.

### kfm: the prompt after a resize; notes on VS Code (2026-12-28)

* **A window made larger while a box is open**: the command line's prompt is made for the new width at once. It
  stayed cut until the box closed.
* **README**: what is different in the VS Code terminal (keys it keeps for itself, the right button, colours).

### tdirectory: names and their case (2026-12-28)

* **tdirectory**: `foldsCase DIR [NAMES]` tells whether a folder takes `readme` and `README` for one name ("not known" is
  rc 3, apart from "no"); `hasEntry PATH` whether an entry of exactly this spelling is listed; `sameEntry P Q` whether Q is
  only another spelling of the entry P.
* **kfm** uses them. Where it cannot be told whether the target folder folds case, a copy now takes it as folding, so two
  names that differ only by case are refused instead of one being written over the other. On MSYS2 and Cygwin kfm now
  finds a name that is not valid UTF-8 where it has to look at the folder's own list.

### tpath: physical paths; kfm's checks on them (2026-12-28)

* **tpath**: `getPhysicalPath`, `getRuntimePath`, `isInside`, `physicalAncestors`, `driveRoots`, `isRoot`: which folder
  a path really names, and what lies above it. Links, and a `..` after a link, are taken as the system takes them,
  on Git-bash, MSYS2 and Cygwin too. "Not known" (rc 3) is an answer apart from "no" (rc 1).
* **kfm** uses them for its checks before a copy, move or delete. Fixed there, all on Windows and all rare:
  `/TMP` typed for `/tmp` in Git-bash got past "a folder into itself"; the root of a drive that was plugged in while
  kfm ran could be deleted (Cygwin); `//?/C:/...` was not known as a path on drive C. What cannot be told is refused.

### kfm on Windows: killed while a copy was starting (2026-12-28)

* **The copy, move or delete no longer runs on by itself** when kfm is killed at the very moment its tool starts.
  The helper that cleans up after kfm took the starting tool for one that had ended: on Git-bash, MSYS2 and Cygwin
  `/proc/PID/stat` calls a process a zombie while it replaces itself by another program. `fv.video` now asks twice.

### New unit trecentlist (2026-12-28)

* **trecentlist**: `TRecentList`, a list of recent places, commands or queries that keeps itself in a log file.
  One line is appended per `Add`, so a killed program loses nothing and two programs do not undo each other;
  a long file is compacted. A file that is not such a list is never written.

### New unit tlinefile; fv.bookmarks on it (2026-12-28)

* **tlinefile**: `encode` / `decode` put any text into one line of a file and back; `replace FILE TEXT [FUNC]`
  replaces a file as a whole or leaves it as it was (behind links, mode kept, read back, a last look by FUNC, rename).
* **fv.bookmarks** uses it and behaves as before. The temporary file of a write is now
  `.tlinefile.tmp.PID.RANDOM`; the test hooks are `__TLF_FAILW`, `__TLF_FAILMV`, `__TLF_ROOT`.

### New unit tformat; tpath.findTool, tpath.toolPath (2026-12-28)

* **tformat**: numbers for people: `thousands` (`1,234,567`), `fileSize` (`1.1 MB`), `fileSizeFull`
  (`1,234,567 bytes (1.1 MB)`). Pure bash, no fork.
* **tpath**: `findTool NAME` finds a tool on `PATH` and passes over Windows' own programs of the same name
  (`find.exe`, `sort.exe`); `toolPath` gives the `PATH` with Windows' folders last when their `find` would come first.
* **kfm, tdirectory** use them. Changed there: `find` and `sort` are looked for only in absolute entries of `PATH`,
  no longer in the current folder by an empty or relative entry.

### fv.video on Windows: a killed terminal, and the idle load (2026-12-28)

* **A program no longer stays behind when its mintty is killed** (Task Manager, `taskkill`, a crash). Before,
  kfm and every other full-screen program of kcl ran on without a window until it was stopped by hand. Now it
  ends within about a second, as when the window is closed. Git-bash, MSYS2 and Cygwin.
* **The idle load is gone**: while such a program was open, one of its helper processes took 10 to 13 % of a
  processor core all the time. Now it takes next to nothing.

### kfm, tpipe: a cancel could end the shell itself on Windows (2026-12-28)

* **kfm**: on Git-bash, MSYS2 and Cygwin a cancel could end kfm with `Hangup` (status 129) and leave the job's
  tools stopped, when a native Windows program started from a bash shell (a php test run, for one) was running
  at that moment. **tpipe**: the same could end a script in `stop` of a pipe whose producer has children.
* The cause is in the runtime (Cygwin 3.6): reading `/proc/PID/environ` of a native program that has more than
  1.5 MB of memory at its environment is a fatal error of the process that reads. Both units now read
  programs from outside the runtime's `/usr/bin` in a child, pass over the one it ended at, and go on with the rest.

### kfm: bookmarks by Ctrl+D (2026-12-27)

* **kfm**: Ctrl+D (or F9, Command, Bookmarks) opens a menu of folders over the active panel; a letter, Enter
  or a click goes there. `Add this place...` (Ins) and `Edit the list...` (F4) are in the menu. Before, Ctrl+D did nothing.
* The list is in a file of its own beside the settings, `~/.config/kfm/settings.bookmarks`. The start of kfm
  is as fast as before: the list is loaded at the first Ctrl+D.
* **A double click no longer goes through a box that its first click has closed.** Before, a double click on the Ok
  of any message or box could run the program that lay in the panel under it. Now the second click counts only
  when the first one came to the same window.
* On a screen of 12 rows the four `Insert ...` items of the menu Command are in a submenu `Insert`.

### New unit fv.bookmarks: a list of bookmarks, its file and its menu (2026-12-27)

* **fv.bookmarks**: the class `TBookmarks` keeps bookmarks, submenus and separators in
  a file of their own: `Load`, `Save`, `Add`, `Insert`, `Change`, `Remove`, `Move`, `List`. A change by
  another session, a failed write or a file that cannot be read loses nothing; symlinks, comments
  and lines it does not know are kept.
* `Execute OWNER X Y [VALUE TITLE]` shows the list as a menu and answers the chosen value: submenus beside
  each other, pages for long lists, letters in any keyboard layout.
* `Add this place...` in the menu opens a box with title, letter, submenu and value. A change by another session, or
  a file that cannot be written, is asked about or said there.
* `Edit the list...` shows all of it in a box: edit, new, delete, move up and down, also into submenus and
  out of them. Nothing is written before OK; Cancel gives back what was there. kfm uses it for Ctrl+D.

### kfm: your own programs for F3 and F4, set in a box (2026-12-27)

* **kfm**: the menu (F9) has a new item `Options`, `Viewer and editor...`: a box for the programs that
  F3 and F4 run. A program set there goes before `$PAGER`, `$VISUAL` and `$EDITOR`; an empty line leaves
  those as before. Options and paths with blanks work (`"/opt/My Editor/bin/edit" --wait`). A program
  that is not found is told, no other one is run in its place.
* The settings file keeps what another open kfm has set, and lines it does not know (before: dropped at
  the next write). As root the programs are taken only from a file that root owns.

### kfm renames, moves, copies, deletes and shows files with too long names (2026-12-27)

* **kfm** on Windows: Shift+F6, F6, F5, F8 and F3 work on files and folders whose name has more than
  255 bytes in UTF-8 (before: `its name is too long`). Windows' own programs do it by the whole
  name, so of two rows that look alike the right one is taken; F8's question shows the whole name.
  Nothing is written over: a name the target has is refused. Links and copies of hidden files with such names are refused too.
* F8 on a file whose name has exactly 255 bytes, beside a longer name that begins with it, deletes the
  file under the highlight (before: always the one with 255 bytes).

### A literal `~` in menus and the status line (2026-12-27)

* **fv.menus**: in the text of a menu item, a Param or a status line item `~~` is now one
  literal `~`, so a name such as `PROGRA~1` can be shown (write `PROGRA~~1`). Before, `~~`
  drew nothing and every `~` switched the highlight. fv.dialogs is unchanged.

### Ctrl+U in kfm: the sizes of the right folder (2026-12-27)

* **kfm** on Windows: after Ctrl+U a panel whose folder has 64 entries or more could show the
  sizes and dates of files with the same names in the other panel's folder.

### Names cut in the middle of a letter; whole names (2026-12-27)

* **tdirectory** on Windows: Cygwin leaves 253 to 255 bytes of a longer name, by the letter at the
  edge, not always 255. `getStatistics`, `entriesSizes` and **kfm**'s panel took a name of 253 or 254 bytes for a
  short one: files counted twice or without a size (Chinese letters and emoji; not Cyrillic).
* New `entriesFull`: the whole names of such entries, for Windows' own programs.

### Names of more than 255 bytes are in the panel (2026-12-27)

* **kfm** on Windows: a folder with a name of more than 255 bytes in UTF-8 (127 Cyrillic
  letters) was not in the panel, nor were files with such names beside it or in a folder of
  fewer than 64 entries. They all are now, files with size and date. Cygwin's tools cannot open
  them: Enter, F5, F6 and F8 say `its name is too long` and change nothing.
* **tdirectory** `getEntriesInfo`, `entriesStat` and `entriesKinds` list such entries with their
  kind (before: left out, or rc 1), `entriesSizes` tells the size and the time of such files.

### No file falls out of the statistics (2026-12-27)

* **tdirectory** `getStatistics`, and with it **kfm**'s Ctrl+L and Space: on Windows files
  with names of more than 255 bytes in UTF-8 (127 Cyrillic letters) were not counted, nor
  folders with such names and all they hold. They are now, from the folders themselves
  (`robocopy /L`); the box has no line `On disk` then. The quick count for files nobody has
  opened lately told too few files and folders below such a folder: fixed as well.
* On macOS what lies deeper than 1024 bytes of path was not counted: `find -ls` in place
  of `find -exec stat`.

### Large folders open at once on Windows (2026-12-26)

* **kfm** shows a folder of 64 entries or more from its names and kinds and reads
  sizes and dates for the rows on the screen; what needs all of them (a sort by
  size or time, a group mark) takes them from the folder itself, about 2 seconds for
  10 000 files (new in **tdirectory**: `entriesSizes`). A long read shows
  `Reading 1200 of 9906, Esc stops`. A folder of 9 906 files: 3.2 s before, 0.2 s
  now; one not looked at since the start of Windows took up to a minute.
* **tdirectory**: `entriesKinds`, the kinds of a listing without a look at any
  entry. Names that `stat` cannot answer for cost one more call for a slice, not
  some 25. An entry that is there but got no answer stays in the listing.
* **kfm**'s Ctrl+L and Space on a folder count files nobody has opened lately in
  seconds, not minutes, on Windows: after 2 s the sizes come from the folders
  themselves (`robocopy /L`; new in **tdirectory**: `TDIRECTORY_STATS_WAIT`). The box
  has no line `On disk` then. The count stood at `0 entries` for long before.
* On Windows the names of a listing go to `find`'s input, not on a command line:
  Microsoft Defender took a `stat` with the names of `C:/Windows/System32` for a
  trojan (ClickFix) and ended it, and up to 2 000 files could be missing in the panel
  without a word.

### fv.serve on Windows: a signal ends a server whose client does not read (2026-12-26)

On Cygwin, MSYS2 and Git-bash a headless `bin/fvserve` blocked in an event
write could sit through SIGTERM, SIGINT or SIGHUP until the client read
again. It now dies of the signal at once, as on the other systems.

### kfm, a two-panel file manager (2026-12-14 .. 2026-12-25)

New unit `fv.fm` and the command `bin/kfm`, after Midnight Commander. The
manual: [fv.fm/README.md](fv.fm/README.md).

* Two panels with sort orders, hidden files, quick search, marks and the mouse.
* Space marks and shows a folder's size, Ctrl+L counts files, folders and bytes
  (Total Commander's keys); marked names are red.
* A command line that runs in the active panel's folder; Ctrl+O shows the
  output; F3 / F4 / Shift+F4 run your pager and editor.
* F5 copy, F6 move and rename, F7 new folder, F8 delete, with progress,
  cancel, conflicts, folder merges and a list of what failed with Retry. A copy
  is made aside and renamed into place; a move to another disk compares names,
  kinds and sizes before it deletes the source. `KFM_JAIL` keeps the changes
  in one folder.
* A menu (F9), a key list (F1), kept panel settings and folders, screens from
  40 x 12, ASCII and 16-colour modes, `--fv-headless`.
* The shell function `fm` leaves your shell in the panel's folder.

### The fv units (for kfm, usable by any application)

* **fv.app**: `fv.app.dosShell` (FV's `DosShell`: the terminal handed to a
  command or your shell, then back) and `fv.app.showMainScreen` (the main
  screen until a key).
* **fv.video**: `FV_VIDEO_CTRLC=key` makes a typed Ctrl+C an ordinary key.
  Rows that mix wide characters and box drawing are drawn faster; the cells of
  many texts are measured in one call.
* **fv.views**: `TListViewer` has a `Painter` field (a function that draws the
  item rows); `fv.views.cursorView` shows a cursor while the focused view asks
  for none. The wheel no longer scrolls a list past its last full page.
* **fv.keyboard**: on a loaded machine an arrow key or a mouse click no longer
  falls apart into Esc and stray characters when bash wakes too late for a byte
  that came in time.

### tdirectory: whole trees counted (2026-12-26)

* `tdirectory.getStatistics PREFIX PATH...`: files, directories, bytes and the
  space on the disk of whole trees, in one pipeline of `find` and `awk`. GNU
  `find` is not needed, and Windows' `find.exe` on `PATH` is passed over.
  `statisticsBegin` / `statisticsCommand` / `statisticsRead` are its parts, for
  a program that shows a progress or can cancel (kfm does).

### A carriage return in a value is kept on Git-bash and MSYS2 (2026-12-24)

bash 5.3 of Git-bash and MSYS2 drops every CR from the values of
`local -a x=("$v")` (a compound assignment that is an argument of `local`,
`declare` or `readonly`), so `a\rb` became `ab`. kcl now declares the array
first and assigns it after. Affected there: `TList.BatchInsert`,
`TDictionary.ForEach` and `Clear`'s notifications, `THashSet`'s set operations,
`ForEach` and `Clear`, `math.randomFrom`, `TAwk`'s message about a refused
extra option, the events of the `fv.*` dialogs and the fields of `fvserve`.
Other systems were not affected. `tests/017_CompoundCr.sh` refuses the lossy
form in every unit file.

### tdirectory: a faster getEntriesInfo and a listing in slices (2026-12-16)

* **`TDirectory.getEntriesInfo` is faster**, with the same arrays: `stat` runs
  in the directory with the bare names, and one loop reads its answer.
  Measured on CI for this shape: 3–4.5× faster on Linux, 2.4–3.3× on macOS,
  FreeBSD and Windows (`docs/dev/fm/STAGE0.md`). An entry that vanishes
  during the listing costs ~2·log2(n) extra `stat` calls instead of one per
  name. The `stat` is resolved from the caller's directory before the `cd`,
  so a `PATH` with an empty or `.` entry cannot run a `stat` planted in the
  listed directory.
* **New: `entriesBegin DIR PREFIX [PATTERN]`, `entriesStat PREFIX FROM COUNT`,
  `entriesEnd PREFIX`**: the same listing in slices, so an fv app can poll its
  events between them. `PREFIX_dir` holds the directory between the calls.
* The name order is unchanged (the caller's locale; bash 5.3: `GLOBSORT`).
  For byte order the README sets `GLOBSORT=` once at the top level and wraps
  the call in `local LC_ALL=C`. A wrapper with `local GLOBSORT=` is wrong: on
  return, bash 5.3 switches on a `GLOBSORT` imported from the environment
  that was inert until then.
* **Big folders list faster** (2026-12-25): a slice's `stat` answer is taken
  by whole-array expansions.
* **Fixed**: on the Windows runtimes `getEntriesInfo` lists a drive's root (`C:/`);
  before, the slash was cut off and the bare `C:` was refused.

## 0.2.0 — 2026-12-14

kcl 0.2.0 adds a text user interface: 13 `fv.*` units that port Free Vision's
views, windows, dialogs and menus to bash. On top of them, `fv.dlg` gives
whiptail- and dialog-compatible dialogs (the command `bin/fvdlg`), and
`fv.serve` is a UI server that a program in any language drives over a pipe (the
command `bin/fvserve`). Every unit can now be loaded through a kkore load image.
`TArray.sort` and `TFile`'s whole-file reads are faster, and Latin-1 text on bash
5.1 and 5.2 or a readonly `LC_ALL` no longer breaks units.

### Changes you may notice

* **`$(q.Count)` of `TQueue` and `TStack` prints the count once**; it printed it
  twice. This follows kklass's new rule for what a `func` answers (see the
  [kklass changelog](https://github.com/Keksov/kklass/blob/main/CHANGELOG.md)).
* **`TFILE_USE_CP` is no longer readonly.** A caller's readonly value is kept.
* **`TPipe` on bash 5.1 and 5.2 in a UTF-8 locale** reads records in the C
  locale (`each`, `toList`, `first`, `count`), so a record with a Latin-1 byte
  no longer merges with the next one. Each record costs a little more there;
  bash 5.3 is unchanged.
* **Under a readonly `LC_ALL`** that is not `C` or `POSIX`, `TArray`'s byte mode
  and `TStringHelper.compareTo` compare with the `test` builtin: the same byte
  order as before, but slower. Nothing changes when `LC_ALL` is not readonly.

### A text user interface: the `fv.*` units (2026-11-09 .. 2026-12-10)

Free Vision's classes as kklass classes with Free Vision's field and method
names, in four layers:

* **The terminal:** `fv.keyboard` (terminal bytes to Free Vision key names, the
  kitty keyboard protocol, bracketed paste, hot keys with any keyboard layout),
  `fv.mouse` (SGR and X10 reports), `fv.drivers` (keys, mouse, resize and idle as
  one event; double clicks, auto-repeat while a button is held), `fv.video` (raw
  mode, the alternate screen, a screen buffer with a damage diff written in one
  `printf` per frame, 256 colours with a 16-colour fallback, an ASCII mode, the
  cursor shape, the OSC 52 clipboard) and `fv.unicode` (display widths of
  Unicode 16.0.0 with glibc's rules: CJK and emoji take 2 cells, marks 0).
* **Views:** `fv.views` (`TView`, `TGroup`, `TFrame`, `TWindow`, `TScrollBar`,
  `TListViewer`: the subview tree, palettes, shadows, focus, commands, modal
  views, window zoom and drag), `fv.app` (`TBackground`, `TDesktop`,
  `TProgram`, `TApplication`, tile and cascade) and `fv.menus` (`TStatusLine`,
  `TMenuBar`, `TMenuBox`, `TMenuPopup`).
* **Widgets:** `fv.dialogs` (`TDialog`, `TButton`, `TStaticText`, `TLabel`,
  `TCheckBoxes`, `TRadioButtons`, `TInputLine` with selection, password mode,
  the clipboard and paste, `TListBox`, `THistory`), `fv.histlist` (input
  history) and `fv.msgbox` (`messageBox`, `inputBox`).
* **Speed:** a built-in virtual method runs as a plain function unless a class
  of yours overrides it, and widgets redraw only what changed.
* **Platforms:** every CI row (Linux with glibc and musl, macOS, FreeBSD, and
  Windows with Git-bash, MSYS2 and Cygwin). On the Windows runtimes a small
  reader process feeds the terminal's input through a pipe, because a timed read
  of a console can hang there.
* Runnable demos: `fv.app/examples/demo.sh` and
  `fv.dialogs/examples/widgets.sh` (both also `--headless`).

### Dialogs for shell scripts: `fv.dlg` and `bin/fvdlg` (2026-11-22 .. 2026-12-05)

* **`fvdlg`** takes whiptail's and dialog's flags: `--msgbox`, `--yesno`,
  `--infobox`, `--inputbox`, `--passwordbox`, `--gauge`, `--textbox`, `--menu`,
  `--checklist`, `--radiolist`; both tools' spellings; exit codes 0 / 1 / 255;
  `--stdout`, `--output-fd N`, `NO_COLOR`. It starts from a load image:
  launch to first frame of a msgbox takes 0.15 s on CI Linux, 0.20 s on macOS
  and 0.26–0.31 s on the Windows runtimes (a normal load: 0.56 s on Linux).
  Without a terminal it refuses with 255 and one line, before loading anything.
* **`fv.dlg.run`** is the same for bash scripts that load kbool: the answer in
  `RESULT` (lists in `FV_DLG_TAGS`), sessions (`fv.dlg.begin` / `fv.dlg.end`,
  one screen for several dialogs) and dialogs inside a running fv application.
  A msgbox costs about 50 ms on Linux (32 ms in a session).
* Example: `fv.dlg/examples/setup.sh`. Reference:
  [fv.dlg/README.md](fv.dlg/README.md).

### A UI server for any language: `fv.serve` and `bin/fvserve` (2026-12-05 .. 2026-12-10)

* **`fvserve`** reads TAB-separated command lines on stdin and writes event
  lines on stdout; the UI is on the terminal. Commands build windows and dialogs
  with text, labels, inputs, buttons, check boxes, radio buttons and lists, run
  modal dialogs, show whiptail-style one-command dialogs (`dlg`), and set up a
  status line and a menu bar. Events report keys, clicks, commands, changed
  values, dialog results and resizes.
* **Clients:** `fv.serve/examples/fvclient.sh` (bash 4.4+) and
  `fv.serve/examples/fvclient.py` (python 3.8+, the standard library); the same
  "new user" form in both (`form.sh`, `form.py`).
* **Cost** (CI Linux): launch to `hello` through the load image 100–244 ms, a
  change to its frame 30–46 ms while active, about 40–80 ms of CPU per 10 s idle.
* Reference: [fv.serve/README.md](fv.serve/README.md).

### Load images (2026-11-24 .. 2026-12-14)

* Every unit keeps its environment-dependent load code in a kkore settings
  hook, so it can be loaded through `kk.image`. Tests simulate an image start
  for every unit and for combined loads.
* `fv.dlg` and `fv.serve` name the classes every start needs with `kk.lazy
  --eager` (`fv.dlg` its dialog classes only for its own image), so a `fvdlg
  --msgbox` start builds 2 classes at first use instead of 6.

### Faster `TArray.sort` and `TFile` reads (2026-12-04)

* **`TArray.sort`** merges on associative work arrays: 2 to 2.8 times faster for
  128,000 elements in the string, numeric and `cmpFn` modes (a Fedora VM, bash
  5.3) (5b9e63e).
* **`TFile.readAllText`, `readAllBytes`, `readAllTextVar` and `readAllLines`**
  on Git-bash and MSYS2 with bash 5.3 read a file in blocks instead of one byte
  per system call. A 1 MB `readAllText` takes 57 ms instead of 1280 on Git-bash
  (laptop) (5683588). On every platform `readAllText`, `readAllBytes` and
  `readAllLines` read straight into `RESULT` instead of copying the text twice
  (15b9873).

### Reads on bash 5.1 and 5.2, and a readonly `LC_ALL` (2026-12-06 .. 2026-12-11)

* **`TIniFile`** read a line ending in a Latin-1 byte together with the next one
  on bash 5.1 and 5.2 in a UTF-8 locale (377074d). `TPipe`: see "Changes you may
  notice" (4d51a62).
* **`THttpServer`:** under load, bash 5.1 and 5.2 could lose the newline of the
  request line in a timed read; the line is now read a byte at a time (8af20f8).
* **A readonly `LC_ALL`:** assigning to it ends a `set -e` shell, even through an
  `LC_ALL=C cmd` prefix inside `2>/dev/null`. No kcl unit assigns `LC_ALL` when it
  is readonly any more: `Math` starts awk as `env LC_ALL=C awk`, `THttpServer`
  sends the same response bytes in any locale (and reads a request body in a C
  child), `TUtil`'s CR filter runs `env LC_ALL=C sed`, and the `fv.*` units use
  the caller's locale as it is (9fa9a19, 81c9580, d5057da).
* `fv.dlg` no longer hangs on Git-bash, MSYS2 and Cygwin with a dialog text of
  about 64 KiB; the `TPipe` README warns about `TPipe.each` with a here-string
  of that size (252a52a).
* Contributors: the README's §1.6 says how kcl reads text; test 016 checks every
  `read` and every `LC_ALL` assignment in kcl.

## 0.1.1 — 2026-11-08

### TSed.editInFile (2026-11-04)

* **TSed.editInFile** `EXPR PATH...`: a sed expression applied to files in place,
  the sed-syntax twin of `TSed.replaceInFile` for a change at one spot (an address
  or a section range) when the old text is unknown. The sandbox is forced, at
  least one path is required, CRLF is kept on disk, no backup is made (f02db39).
  Its test of the refusals no longer needs GNU sed on the machine (46d7382).

### File sizes and a detailed listing (2026-11-04)

Two kcl extensions (neither member is in the upstream `TFile` / `TDirectory`):

* **TFile.getSize** `f`: the size in bytes of a regular file, following a
  symlink; a directory, a FIFO or a broken link is rc 1. One `stat`, GNU or BSD.
* **TDirectory.getEntriesInfo** `DIR PREFIX [PATTERN]`: every entry of a
  directory with its kind, size, write time (epoch) and mode, in five parallel
  arrays `PREFIX_name`, `_kind`, `_size`, `_mtime`, `_mode`. All entries cost
  one `stat` call, not one each: the per-entry getters fork once per file,
  which on Windows is 16 ms a file.

### Cygwin (2026-11-04)

The first full run on a standalone Cygwin (3.6.10, bash 5.2.21) found two
places where kcl took the MSYS2 runtime of Git-bash and MSYS2 for all of
"cygwin" (their bash reports `OSTYPE=cygwin` too):

* **TGrep, TSed, TAwk**: on Cygwin a CRLF record kept its CR in text mode. Cygwin's
  grep, sed and gawk keep the CR like the Linux tools do (only the MSYS2 builds
  drop it), but the wrappers assumed they drop it and added nothing. The runtime
  is now told by `/proc/version` (`CYGWIN_NT-…`), with no fork.
* **TPath.driveExists**, **TDirectory.getLogicalDrives**: drives were looked up at
  `/c`, which is MSYS2's mount; on Cygwin (`/cygdrive/c`) every drive was
  reported missing. Both now look at `/proc/cygdrive/c`, which both runtimes
  link to their drive prefix.

## 0.1.0 — 2026-11-01

### CI and the bash 5.1 floor (2026-10-29 .. 2026-10-30, launch L4.5, L5.4, L5.6, L5.7)

* The minimum bash is now **5.1** (was 5.2): unquoted file-descriptor redirect
  targets in `math`, `thttpmessage` and the benches were rewritten, and a static
  check (`tests/002_Bash51Hazards`) keeps 5.1-hostile constructs out (b59b370).
* **TRegEx**: `\<`, `\>` and `\b` work on every C library. Where the library does
  not spell a word edge, TRegEx rewrites it; where the right rewrite depends on
  context and cannot be decided (macOS), the pattern is rc 2 instead of a silent
  wrong answer (cfd6802, 21c9aeb).
* **math**: the engine start probe can no longer kill its caller with SIGPIPE
  when the awk co-process dies at start (df09a88).
* Tests call `"$KT_TIMEOUT"` and report SKIP, not FAIL, on a machine with neither
  `timeout` nor `gtimeout`; a tregex locale case no longer breaks on macOS runners.
* CI: kcl has its own workflow that runs the 13-row kbool matrix with this
  commit as kcl (6306e33); `CONTRIBUTING.md` added (40b61dc).
* **TGrep** gains `quiet` (`-q`), `TGrep.contains TEXT PATH...` (rc only) and
  `TGrep.countMatching TEXT PATH...` (RESULT = matching lines); **TFind** gains
  `TFind.quoteGlob TEXT` (a literal `-name` / `-iname` pattern). Literal text in,
  no regex or glob syntax for the caller to escape (launch L6.0, HELPERS_PLAN H2).

### Other platforms: Alpine, FreeBSD, GNU tool resolution (2026-10-26 .. 2026-10-29, launch L3, L3.4)

* **Wrappers find their GNU tool through `ktool`** (kkore): `TUtil`, `TSed`, `TAwk`,
  `TGrep`, `TFind`, `THead`, `TTail` resolve an absolute path (`ggrep`, `gfind`,
  `gsed`, `gawk`, ... on FreeBSD); with no usable tool every sink answers rc 2 with
  the reason. uutils `head`/`tail` from 0.2.2 are accepted.
* **TFile**: `encrypt`/`decrypt` use a new encrypt-then-MAC format (`KBTF1`,
  HMAC-SHA256), so a wrong password or tampered data is always detected.
  **Breaking:** files written by the earlier format are refused (c765adc).
* **TPipe** recovers the exit status of process-substitution producers that bash
  loses under load, external producers included; the status line is tagged (b9b6ec3,
  2d63608).
* **TPath**: portable time, attribute and path helpers for busybox and BSD
  (`getFullPath` keeps `realpath -m` where it exists and normalises lexically
  elsewhere); canonical UTC date strings are parsed in bash.
* **math** runs on the BWK awk of macOS/FreeBSD and starts quietly; **thttpserver**
  uses a fresh FIFO per listener and leaves no `sh-np.*` files behind on bashes with
  FIFO process substitution (2da8dac, bdbabff).
* Tests use portable BSD/busybox idioms; the GNU `stat`/`date` oracles moved to
  `tpath/tests/_fsoracle.sh`.

### Linux first: portability and shared contracts (2026-10-20 .. 2026-10-22, launch L0, L2)

* All text files are LF; every script starts with `#!/usr/bin/env bash` and has its
  exec bit (b138394, f5d74f3).
* **One CR contract** for `TUtil`/`TSed`/`TAwk`/`TGrep`: in text mode a script
  never sees the trailing CR of a CRLF line on any platform, as on Windows before;
  `binary=1` keeps it, and a CR a script writes on purpose survives (f8d94bf).
* **TPipe.stop** stops the producer's whole process tree (90dcf55).
* **thttpserver** detects the network backend and never starts a non-GNU netcat with
  GNU flags; a new **TSocatTransport** is chosen automatically where GNU netcat is
  absent (349c2fe, 542de10).
* **math** gets a portable awk engine (`mawk`, `gawk` preferred), NaN/inf guards that
  end an endless-loop hazard, and a co-process that `exec`s awk so a wedged engine
  can be stopped (27c2844, 26d9c6b).
* **TRegEx**: an empty pattern is rc 2 on every engine. **TSed** gains literal-replace
  helpers `addReplace FROM TO [FLAGS]`, `quoteRe`, `quoteRepl` (8928a1b).
* Comma-locale-safe `EPOCHREALTIME` handling in tests and benches (`de_DE`, `ru_RU`).
* Internal plans, ledgers and reviews moved to `docs/dev/` (82057ad).

### Units are kbool units: `kk.uses` (2026-10-12 .. 2026-10-15, uses U4, U5)

* Every kcl unit now carries a unit header and is loaded by name:
  `kk.uses tlist`. Sourcing the file directly still works (dbb7538 .. 6ecb74e).
* `math` engine state no longer trusts the environment (251094a).
* `kcl/tests` checks that every unit meets the unit shape; README documents the
  header rule (1c94f0e).
* Temp hygiene and suite wrappers (d6acafa).

### kklass round follow-ups (2026-10-02)

* The `$this.NAME` text rewrite is gone from kklass; kcl wording and
  `thttpserver` internals follow (`kk.isAbstract` / `kk.derivesFrom` replace
  reaching into kklass internals).

### thttpserver and timing-test hygiene (2026-09-26 .. 2026-09-30)

* **thttpserver** (P0-P3, 1cc2d57): a minimal HTTP server on kklass: `THttpRequest`,
  `THttpResponse`, `THttpRouter`/`THttpRouteObject`, `THttpServer` over a pluggable
  transport (`TReplayTransport` for tests, `TNetcatTransport` with two pre-spawned
  slots) and `THttpApplication : TCustomApplication`; examples, bench, docs.
* A post-completion review closed six findings (F1-F6).
* Timing tests no longer fork inside timed windows (71f22d1); `ttail` follow tests
  have hang guards.

### CLI-tool wrapper family (2026-09-10 .. 2026-09-24)

* **TPipe**: a stream-to-callback adaptor (`each`, `stop`, `lastRc`, sinks `toArray`,
  `toList`, `first`, `count`, `-0`/`-c`). Final design: no refusals in subshells,
  warnings through `kk.warn`.
* **TUtil**: the base class for command-line wrappers (typed options into a pinned
  argv, `run`, `mapRc`, sinks through TPipe).
* **TGrep** (GNU grep, 22 typed options), **THead** and **TTail** (coreutils, with
  `follow`), **TFind** (findutils), **TSed** (sed, `expr`/`addExpr`/`scriptFile`) and
  **TAwk** (gawk 5.0 and 5.4, `program`/`addProgram`/`programFile`, `setVar`).
* Every wrapper has a README, benches, coverage notes and tests.

### thashset (2026-09-09)

* **THashSet** (P0-P4): FPC `THashSet` with set algebra (`UnionWith`, `IntersectWith`,
  `ExceptWith`, `SymmetricExceptWith`, `AddRange`), notification events
  (`onNotify`, destroy fires `removed`), bench and docs.

### Deep review of all units, P0-P10 (2026-09-06 .. 2026-09-09)

* The review (`docs/dev/REVIEW.md`) found three error conventions and five boolean
  conventions across the corpus; the **kcl contract** (README section 1) fixed one:
  results in `RESULT`, errors as rc 1 with silent stderr, rc 2 for malformed calls,
  exact numeric guards, `set -eu` safety, locale-exact parsing, no forks in hot
  paths (61ea0ee).
* P1 cross-unit hardening; P2 containers (`tlist`, `tobjectlist`, `tstringlist`,
  `tarray`, `thashset`, `tqueuestack`, `tdictionary`); P3 file system (`tpath`,
  `tfile`, `tdirectory`: separators, symlinks, setters); P5 `tstringhelper` (FPC
  semantics, O(n) paths); P6 `dateutils` and `tstopwatch` (numeric boundaries,
  ISO/Julian parity, DST-aware offsets); P7 `math` and `tregex` (engine lifecycle,
  flags, escape); P8 `tinifile` (persistence safety, write-side validation).
* **TCustomApplication**: the option parser is now a line-by-line port of FPC 3.2.2
  `custapp.pp` (6afbc8d); option handling now follows FPC where the earlier
  hand-written parser differed.
* Unit table with contract status, docs headers and ledger statuses (P9); the
  `fpjson` plan was rewritten (P10); the remaining open findings were closed by
  owner decisions (125f768).

### FPC / Delphi ports (2026-07-11 .. 2026-07-18)

* **dateutils** (FPC `DateUtils`, 185 members), **math** (FPC `Math`, 123 members,
  pure-bash core plus an awk float engine), **tdictionary** (`TDictionary`,
  `TObjectDictionary`), **tstopwatch** (Delphi `TStopwatch`).
* **tregex**: a `TRegEx`-shaped API over bash `[[ =~ ]]` ERE. **tarray**: sort,
  binary search and scan helpers; `TList`/`TStringList` delegate sorting to it, and
  `TList.Sort` with no argument is a byte-order sort.
* **tobjectlist** (the owning list), **tinifile** (`TIniFile`, `TMemIniFile`),
  **tqueuestack** (`TQueue`, `TStack`, `TObjectQueue`, `TObjectStack`).
* Classes were ported to the Pascal DSL (7dde59c); benches use the shared
  `TStopwatch` clock.

### Hardening (2026-07-08)

* A security and performance pass over the whole class library (bfa1f26).

### Foundations (2025-10-30 .. 2026-05-26)

* First units: **tpath**, **tstringhelper** (named `tsringhelper` for its first week),
  **tdirectory**, **tfile**, **tlist**, **tstringlist**, **tcustomapplication**
  (with `getopts`, `OptionChar`, argument caching).
* `eval` was removed from `tlist` and `tcustomapplication`.
* Tests were split into numbered per-case files and moved onto the ktests framework;
  performance passes on list and string-list operations (adaptive growth, no
  array copies, no external grep/sed).
