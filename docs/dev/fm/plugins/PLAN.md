# Plugins in kfm: the contract, and the history of places (Alt+Down)

Status: **revision 9, 2027-01-02: the members `Connect`, `Ask` and `AskSecret`, the word `away` of `Read`, a job in `Count` (§3.3, §3.5; approved by the owner; built in stage SB of sftp).
Revision 8, 2027-01-01: the members that change something, `Remove`, `MakeDir`, `Rename`, `Put` and `Pack`, and the words `move` and `moved` (§3.3; built in the archives' stage KB); `Pack` approved by the owner the same day, PL-D13.
Revision 7, 2027-01-01: the members `Get` and `Test`, the third word of `Enter` (§3.3; built in the archives' stage KA).
Revision 6, 2026-12-31: the member `Count` (§3.3, the owner's decision AR-D8 of [../archives/PLAN.md](../archives/PLAN.md); built in K1). P1a to P3 are built.
Revision 5, 2026-12-30: the contract brought up to the code after H3 and through critic's round 3 (§13); before that rounds 1 and 2
(§11, §12); the owner's answers in §9. Built: H0 to H3. The contract
(§3, §4, stages P1a–P3) is approved by the owner, 2026-12-30 (PL-D11).**
The owner's request (2026-12-27): a history of places and commands as in Total Commander by Alt+Down, made as a service class
that plugins use for a history of their own. Plugins to come: archives, files on a remote host (sftp / ssh), a mysql / postgres
browser, a command line in place of a panel.

## 1. What the user gets

| action | key | result |
|---|---|---|
| the places this panel has shown | Alt+Down; F9, Command, Places | a list over the active panel, the newest first, without the place shown now. Its first row is the place shown just before, so Alt+Down, Enter goes back |
| go to a place | Enter, a double click | the panel goes there, the focus on the entry it was on when the place was left |
| find one | type a part of it | only the rows that hold the text; Backspace takes a character back |
| forget one | Del | the row is gone, from the file too |
| another list | Tab | the next list of this panel: `Places`, `Commands`, then the plugin's own (a database: `SQL`) |
| the commands | Alt+H, as today | the same window, opened on `Commands`; Enter puts the text on the command line, it never runs it |

The first version has no Alt+Left / Alt+Right (back and forth) and leaves the targets of F5 / F6 as they are: stage H4.

## 2. Facts

Read in fv.fm.sh at kcl d6ff6c0, compared with d1c4a35 on 2026-12-28 and with c3bda84 (after FM-N24, H2 and H3) on 2026-12-30, or measured on the laptop, single runs. "C1", "C2" = found
by the critic of that round and repeated by the supervisor, "A" = from the archives session. MSYS2, Linux, macOS and FreeBSD are
**not** measured.

| # | fact | consequence |
|---|---|---|
| F1 | kfm has no plugins and no hook for them | the contract is new (§3) |
| F2 | Every change of folder by the user goes through `_go`: Enter, `..`, `cd`, a drive, `_goPlace`. Besides it `_load` is called by `_panels` (the start) and `_reread` (the folder is gone, its nearest parent) | one place to record from |
| F3 | Some forty places use `D[N]` as a real folder and join names to it. An empty one is no protection: `_join '' NAME` gives `/NAME` | §3.2 |
| F4 | C1: a panel has a **second** real folder, `__FMFV_N_dir`: `_det`, `_long` and `_need` stat names in it. `_swap` did not exchange it: fixed in 8324f69 | §3.2 |
| F5 | Nothing exists below `/dev/null`; `cd`, `mkdir` and writing there fail (Git-bash 5.3, Cygwin 5.2). C1: `/dev/null` **itself** is taken by `_cpTo` as the target of one file. C2: from `/dev/null/NAME` `_cpTo` takes `../..` as `/dev`, `../../x` as a new `/dev/x`, `../../../x` as `/x`. `_reread` and `_up` climb to `/dev` too, `_cfgOpen` at the next start | §3.2 |
| F6 | A, C1: both panels are read again after every command, F7, F8, F5 and F6, also when the action was in the other one | §3.3 |
| F7 | A: F5 of one file towards `/home/u/a.zip`, answered Overwrite, replaces the archive. C2: so does F5 of `/other/a.zip` with the target `/home/u`, and the merge of a folder that holds an `a.zip`: the target line names it in neither case | §3.4 |
| F8 | `fv.histlist` keeps strings only, in memory, ids 0–255; one store of 64 KB for all lists, so a busy list pushes out the strings of the others | not the base of the new class |
| F9 | The commands are its list 250 (Alt+P / N / H), the targets of F5 / F6 list 251, bound to a `THistory` view that takes a number | commands move to the new class, the targets later |
| F10 | One line appended to a file: 0.2 to 0.5 ms; with the file's first line read before it 0.8 ms (Git-bash), 2.4 ms (Cygwin, critic's run). 1000 lines read and the newest 50 different ones taken: 37 and 51 ms | the file is a log (§5); its first line is looked at once a session |
| F11 | C1, C2: two processes that append 200 records each: whole up to 900 bytes a record; of 400 records 35 are damaged at 1500 bytes, 125 at 6000 (Git-bash; Cygwin alike): bash writes a long one in pieces | a record in the file has 900 bytes at most |
| F12 | Alt+Down, Alt+Left and Alt+Right arrive in conhost, Windows Terminal and mintty, on Git-bash, MSYS2 and Cygwin (termcheck, 16 runs). VS Code, Linux and macOS terminals: no run | an F9 item for each; termcheck items |
| F13 | `_qs` looks at every `kbAlt*` key first, but takes only those with a character | Alt+Down passes; a search that runs is ended by it |
| F14 | C1: a closed window (SIGHUP) runs no code of kfm | what must not be lost is written at once |
| F15 | The Command box has 12 rows with its frame, 13 with the separator; where fewer fit, the four `Insert ...` items are a submenu (done in H3) | one more item moves both limits in `_mlist` again (`>= 13`, `< 12`) |
| F16 | `kk.uses` inside a kfm started from an image loads a unit with a class derived from one of fv.fm's (11 ms). When it fails it prints to stderr, over the screen. `_books` shows the pattern | §3.5 |
| F17 | C2: one function runs programs, `_exec`, and three call it: `_run` (the typed line), `_enter` (`./NAME`), `_open` (F3 / F4, the **bare name**). With `_exec` in the base folder, F4 on an entry `notes.txt` changed the real `notes.txt` there | §3.2 |
| F18 | C2: `_push` (title, prompt), `_clShow` (cwd file, prompt), `_read` (`OLD`), `_goPlace` and `_cfgEnd` ask "is it another place" by comparing `D[N]`, which is the same for all places of a plugin | §3.2 |
| F19 | C2: the end of a session takes every row of the settings table from the file again. A list's name kept as such a row was paired with the wrong folder after a swap in another kfm | §6.1 |
| F20 | `tjob.run` is rc 0 when a tool has failed; how many have is in `RESULT` (run: `unzip` on a file that is not there: status 9, rc 0, `RESULT` 1). There is one job at a time: `tjob.new` in an open one is rc 1 | §3.6; revision 3's sketch took a failed listing for a good one |
| F21 | `_rcWay` tells the way between two places by comparing their texts as paths | right for folders only: in a plugin the caller says it (§6.2) |
| F22 | On the Windows runtimes `_goPlace` turns each `\` of its text into `/` and then wants a full path | a plugin's place is looked for first, on the text as it came (§4) |
| F23 | A row's label is the place's text: `_rcAdd` gives none, and the place held for the first row has none. The window reads no plugin | the title is recorded with the place (§3.2), the held place gets a variable for it (`RCL[N]`). A label from the file counts only for a value that begins with `NAME:`, else a damaged file could show `/work` and go to `/other` |
| F24 | `_exec` and `_shell` take the folder from `D[N]` themselves, in four spots (the test, `dosShell -C`, the message, `PWD` from `OLD[N]`) | the folder becomes their argument (§3.2) |
| F25 | A line of SQL on kfm's command line is a shell command: `delete from t where id > notes` said `delete: command not found` and left the real file `notes` with 0 bytes | nothing of a plugin's goes on that line |
| F26 | A member of a class that does `RESULT=TEXT; return 1` leaves the caller the old `RESULT` (func and proc); `kk._return TEXT; return 1` brings it; `REPLY` comes with any status | how a reason is given (§3.3) |
| F27 | `tjob.onWait` before `tjob.new` is rc 2; after `tjob.end` `tjob.isCancelled` says no. `fv.fm.jobNew` opens kfm's jobs, with the box's state | §3.6 |
| F28 | `_cdw` joins `cd NAME:x` to the panel's folder, and `_run` hands the answer to `_go`, never to `_goPlace` | §4 |

## 3. The contract

### 3.1 Two kinds of plugin

* **A list plugin** gives entries; kfm draws them, moves the focus, marks, sorts, searches. Archives, sftp, the
  databases and tables of a server.
* **A view plugin** gives a view that stands in the panel's window instead of the list. The command line panel, the rows of a table.

**Stages P1 to P3 build list plugins only.** Nothing of view plugins is settled; the registry gets a column for them with the first one. Open, for the plan
of the first one: how a list turns into a view (`Enter` on a table), what `_swap` does with views, which today stay where they are, and what a
panel without a place means for the history, for Ctrl+D and for `_place`.

The file system stays what it is, not a plugin: its code is tested, its speed is bound by FM-D20, and nothing is won by rewriting it.

### 3.2 What a panel shows

| variable | files | a plugin |
|---|---|---|
| `PL[N]`, `PO[N]` | empty | the plugin's name; its object |
| `PD[N]` | empty | the PLACE: the whole text after `NAME:` (§4), which only the plugin understands |
| `PT[N]` | empty | the title: `Title` asked once after each good `Read`, before the panel is taken over. The window's title, the row's label in the history and the comparison in `_push` take it from here: at the moment they need it the object may be closed already |
| `D[N]` and `__FMFV_N_dir` | the folder | **`/dev/null/NAME`** |
| `BASE[N]` | empty | a real folder that belongs to the place: what `Open` gives (an archive: the folder that holds it), else `_base N` of before: the folder the panel was in, or the old plugin's base |

`D[N]` is a path that cannot exist (F5): a place in the code that was overlooked fails, and does not work on a real file that has
the same name as an entry of the plugin. The gate (§3.4) is the first protection, this is the second.

`fv.fm._base N` gives the real folder in both cases. **The list of its users is closed**; anything else keeps `D[N]` (30 functions name it today;
those not named here are behind the gate, or read a listing):

| user | what it takes from `_base` |
|---|---|
| `_run`, the typed command line | the folder, which it hands to `_exec` as an argument. **`_exec` and `_shell` never ask `_base` themselves**: the folder becomes an argument of both (F24), and `_enter` and `_open` hand them `D[N]` (F17) |
| `cd` with a relative path; `OLD[N]` (`cd -` and the child's OLDPWD) | the folder |
| the prompt, `--cwd-file`, the settings' `folder` (`_cfgSave`, `_cfgEnd`) | the folder; so after a restart the panel shows the base folder |
| a relative target typed in the box of F5 / F6 (`_cpTo`) | the folder it is joined to (F5) |

**Where the code climbs** or compares, each with a mutant test:

* `_reread` and `_up` test `PL[N]` first. When the base folder itself is gone, leaving the plugin goes to its nearest parent, as `_reread` does for files.
* "Is it another place" (F18): `_push` compares the title's text (`PT[N]`), `_goPlace` the text of `_place N`, `_clShow`, `_read` and `_cfgEnd`
  `_base N`.

A plugin's listing is never a quick one: `LZ`, `LZS` 0, `LNG` 1, `INC` 0, `FOLD` 0, `KK` empty. `_main` empties the new variables where it does the others. `_swap` exchanges everything a panel
has: today's list, the variables above, and those of §6.

### 3.3 The class

`TFmPlugin` in fv.fm; a plugin is a class derived from it. kfm calls it once per action, never per row. The object holds what is
open (a connection, a listing read once), **not** where the panel is: the place is an argument, `PD[N]` is kfm's. Members of the first
version, only what archives and sftp are known to need, and the two for a history of the plugin's own, which the owner asked for:

**How a member answers**: `RESULT` by `kk._return TEXT`, at rc 1 too: a plain `RESULT=TEXT; return 1` is lost on the way (F26). The test plugin's suite sets `RESULT=old`
before each call that fails. **rc 2 of `Open`, `Read`, `Get`, `Test`, `Count`, `Connect` and the members that change something: the user pressed Esc**: no reason, no error box.

| member | does |
|---|---|
| `Open DATA` | connects, prepares; changes nothing at the other end. rc 0, `RESULT` = the place to read first (DATA itself, or its full form: `me@host` gives `me@host:/home/me`), `REPLY` = the base folder, or empty; rc 1 and `RESULT` = the reason |
| `Has PLACE` | (rc 1 for a place on another file: one object stands on one `Source` as long as it lives) rc 0: this open object serves the place, so `_goPlace` only reads (from `sftp:h:/srv` to `sftp:h:/etc` without a new connection); default rc 1 |
| `Read PLACE PREFIX [fresh]` | the entries into the arrays `PREFIX_name`, `_kind` (`f` file, `d` folder, `l` link, `o` other), `_size` (bytes), `_mtime` (seconds since 1970), `_mode` (octal digits) and `_ld` (1 a link to a folder, 2 to nothing); an unknown size, time or mode is empty. No `..`: kfm adds it. The word `fresh`: what the object keeps of an earlier read counts no more; it comes with Ctrl+R, after the plugin's own action and when the panel was an action's target. rc 1 and `RESULT` = the reason. Since revision 9 rc 1 with the word `away` in `REPLY`: the place cannot be reached now (a server is off). Then the panel keeps its rows, its marks and its place, and one box says the reason; without it kfm looks for the nearest place above that can be read |
| `Job [TITLE]` | **of `TFmPlugin` itself, not to be overridden**: opens a job for `Open`, `Read`, `Get`, `Test`, `Count` (since revision 9) and the members that change something, through `fv.fm.jobNew` (`tjob.new -t`), so with kfm's box and Esc; rc 1: one is open, or the user has cancelled a job of this call. A plugin never calls `tjob.new` |
| `Why` | **of `TFmPlugin` itself, not to be overridden**: `RESULT` = one line about the tool of this call's job that failed, for a reason ([P3_CARD.md](P3_CARD.md) §3); empty when none did or the call opened no job. It does not hold back a password |
| `Ask TEXT [TITLE]` | since revision 9, **of `TFmPlugin` itself, not to be overridden**: a box with Yes and No, No the default. rc 0: Yes; rc 1: No, Esc, or no box at all: a job is open, the user has pressed Esc in a job of this call, or the member is none that may open a job, `Connect` or `Pick`. TEXT may be a server's: its lines stay lines, a control character is a `?`, a long line is wrapped. What does not fit on the screen goes with a `…`, first the ends of very long lines, then the lines in the middle: a fingerprint stands in a line of its own near the beginning or the end. TITLE is the plugin's own word for who asks. What was typed before the box is there does not answer it. After it `Job` may open the job's box again |
| `AskSecret TEXT [TITLE]` | since revision 9, the same with a line to type in, a star for each character. rc 0: `RESULT` = what was typed, up to 1000 characters, empty too; rc 1: Esc, Cancel or no box, `RESULT` empty. kfm keeps it nowhere else. The plugin never puts it into a file, an exported variable, a tool's words or a reason, and empties `RESULT` |
| `Enter PLACE NAME [view]` | since revision 7 the word `view` when F3 on a link asks, so that the reason says where it leads. rc 0 and `RESULT` = the new place; rc 1 without a RESULT: nothing to enter; with one: kfm shows it as the reason |
| `Up PLACE` | rc 0 and `RESULT` = the place above; rc 1: this is the top, `..` leaves for the base folder. In both cases `REPLY` = the entry to focus there (`a.zip`) |
| `Title PLACE` | `RESULT` = the text of the panel's title and of its row in the history, where it is recorded as the label (F23): the window of places never calls a plugin; without a password |
| `Source` | `RESULT` = the real file the plugin stands on, by its full path, or empty (§3.4). Asked once, after a good `Open`. The plugin's own actions ask `fv.fm._srcHit` themselves before they replace or delete a file outside ([P2B_CARD.md](P2B_CARD.md)) |
| `Can ACTION PLACE` | rc 0: it can; rc 1 and `RESULT` = the reason. The place counts: a table can be copied into a schema, not into the list of servers |
| `Count PLACE NAMES` | since revision 6. NAMES an array of entries' names in PLACE, empty: all that is in the place. rc 0 and `RESULT` = `FILES FOLDERS OTHERS BYTES PARTIAL`, the sum of these entries and all below them; the place's own folder is not counted, links are others, PARTIAL is 1 when something is missing in the sum. Called on Space and Ctrl+L after `Can count` said yes, and by F8 before its question. Since revision 9 it may open a job when the object does not hold the answer; Space waits for it, so a plugin that can answers without one. rc 1 and a reason; the default. rc 2, an Esc: nothing is said, the mark of Space stays, without a size |
| `Get PLACE NAMES DIR WHY [move]` | since revision 7. With `move` (revision 8, F6): what has no WHY goes from PLACE afterwards, so all that is not known to have come out as it is gets one. The entries NAMES (empty: all that is in the place) put into DIR, an empty folder of kfm's, under their own names, by a job; what is not whole does not stay in DIR. WHY, the caller's array: `WHY[i]` is why `NAMES[i]` is not there or what it lacks, with a `?` in front for a folder that may not be whole (kfm asks before it places it); with NAMES empty one element more for what no panel shows. In the folder that holds DIR the job may have its staging folder. Called after a yes of `Can view` (F3) or `Can copyout` (F5, Alt+F9). rc 1 and a reason: nothing at all, the default |
| `Test` | since revision 7. Reads all of what `Open` stands on, by a job, and changes nothing; no `Read` may have been before. rc 0: whole, only when all of it was read and nothing was wrong; rc 1 and the reason, the default. Called after a yes of `Can test` |
| `Remove PLACE NAMES [moved]` | since revision 8, as the four below. The entries NAMES, never none, gone from PLACE with all below them; kfm has asked. By a job. rc 0: done, and the next `Read` gives what is there; rc 1 and a reason, rc 2 an Esc: **nothing is changed**. What is there is at every moment the old state or the new one. `moved` (F6): NAMES are those that the last `Get … move` gave whole; something else is there than what that `Get` read: a reason. After a yes of `Can delete`; F6 out of the place asks `Can moveout` |
| `MakeDir PLACE NAME` | a new empty folder; the name is taken: a reason. After `Can mkdir`. The rest as with `Remove` |
| `Rename PLACE NAME NEW` | another name; it is taken: a reason, never replaced; the same name in other letters is allowed. After `Can rename` |
| `Put PLACE DIR NAMES [replace SEEN]` | the entries NAMES of the real folder DIR copied into PLACE; folders are merged, a folder and something else never replace each other. Files would be replaced: **rc 3**, nothing is done, `RESULT` = what for the user, `REPLY` = all of it in a form of the plugin's. kfm asks, and calls again with `replace` and that answer; only what it names may be replaced, anything else is rc 3 again. After `Can copyin`; F6 asks `Can movein`, and deletes the sources itself after rc 0 |
| `Pack FILE DIR NAMES [replace SEEN]` | Alt+F5: a new file FILE of these entries, on an object that is made, not opened, and deleted after it. `Can pack ''` gives the endings that work here, `Can pack FILE` looks at the name. FILE is there: rc 3 as with `Put`. FILE has its name only when it is whole |
| `Connect` | since revision 9. Ctrl+F and its menu item: what is to be opened, asked by boxes of the plugin's own, `Ask` and `AskSecret` among them; no job. rc 0: `RESULT` = the DATA, one line, without a password; the panel goes there as by `cd NAME:DATA`. rc 1 and a reason: a box, the default; rc 1 without one and rc 2: nothing. On an object that is made, not opened, and deleted after it without a `Close` |
| `Lists ARRAY` | its own history lists, two elements each: the name shown (`SQL`), the `TRecentList` object. The first one is what Alt+Down opens, Tab goes on to the places and the commands; none (the default): the panel's places. The window is `_rbox` of H3 as it is; Del is the object's `Remove`, done by kfm |
| `Pick LIST VALUE` | Enter on a row of such a list, the window already closed. LIST is the name shown, VALUE the record's value. The plugin decides what it does, and **never touches kfm's command line**: that is a shell's (F25). A stored query goes into a box or a view of the plugin's own, which the plan of the databases settles; it is never run by the choice. Until then the test plugin only notes the call |
| `Close` | the panel leaves it, or kfm ends; called once for each good `Open`, never after a failed one |

* **Names** are unique, not empty, without `/`, in byte order: marks go by name, and "sort by name" is the order of the read. They are
  foreign data: kfm refuses the whole listing, in one place, when a name is empty, `.`, `..` or has a `/`, or a size, time or mode is no number. Order and
  uniqueness are the plugin's duty; a helper for the plugins' suites checks them.
* **`Read` fills arrays of its own**; kfm takes them over after rc 0 only. After a failure or a cancel the panel keeps its rows and its place,
  and says so once.
* **No reading again behind the user's back**: a plugin's panel is read again by Ctrl+R, by its own actions, and by an action whose target it
  was. Not after a command or a job elsewhere (F6): each `ls` would cost a call over the network.
* **The order of a change**, the same for a new plugin, a plugin in place of another and the way out:
  1. a new object, `Open`. It fails: the object is deleted, without `Close`; the panel stays as it was;
  2. `Read`, then the names are looked at, then `Title`. One of them fails: `Close`, the object deleted; the panel stays;
  3. the place that is left is recorded (P2c), the arrays and the variables of §3.2 are taken over;
  4. the old object's `Close`, and it is deleted.

  Out to a folder: the folder is read first, then step 4. Inside one object (`Enter`, `Up`, `Has`): steps 2 and 3, and a failure closes nothing. At the end
  of kfm `Close` comes after the history and the settings are written, for both ask for the place, the title and the base.
* Between steps 1 and 4 there are two objects. Two panels on one server have two
  objects; whether they share the connection is the plugin's business.
* **After a plugin's own action** kfm reads the panel again once the action's job has ended (`tjob.end`): `Read` opens a job of its own (F20).
* `Close` does not run when the window is closed (F14): a plugin that keeps a process gives it a time limit of its own.

What F3, F5, F6, F7, F8 call is added by the stage that builds the first use (archives K2, K3, K5, K6). `Count` came with K1, `Get` and `Test` with KA: kfm places what `Get` gave by the code of a move, so a plugin
never writes into the user's folder itself. Alt+F9 and `Test archive` open an object that no panel shows. A signature without a
user would be a guess.

### 3.4 The gate

One function, `fv.fm._may N ACTION`, N the panel the action works on: the active one, the other one, or the one that a command names
(`cmFmSet1_...`, `cmFmRead0`, Alt+F2). Asked in the four ways an action starts: the panel's keys and its double click (`_pAct`), the
command line's keys (`_clRoute`), the F keys (`_appEvent`), the menu (`_mcmd`). Three more take keys but only mark, search or move
(`_pSel`, `_qs`, the list viewer): they are rows of the table, always yes. **And asked again where a function turns one action into another**: `_space`
(marks, then counts), `_open` (F3 on a folder is `enter`), the box of F5 / F6 (only its target tells `copyin` from an ordinary copy).

What is no action stands in a second list, so that the test makes everybody who adds a key or a command choose one of the two: the commands inside a box
(`cmFmNext`, `cmFmConf...`, `cmFmMenuOff`), those of Free Vision (`cmQuit`, `cmMenu`, `cmResizeApp`, `cmPasteText`, `cmTile`, `cmCascade`, `cmDosShell`), the keys the panel
drops (Ctrl+E, A, G, V), Esc and `kbUnknown`.

**Closed by default, and complete**: every key and every command that is not in that second list has a row here and in the code's table. One without a row is refused in a
plugin's panel, and a test that reads the keys and commands out of the four dispatchers fails on it.

**In a plugin's panel kfm's own code for view, edit, new, mkdir, delete, rename, count, copy and move never runs**, whatever `Can` says.
A yes for an action that has no member yet is a refusal.

| action word | keys and menu items | whose decision |
|---|---|---|
| `move` | arrows, PgUp, PgDn, Home, End, wheel, click, Tab | kfm, always yes |
| `enter` | Enter, double click, Ctrl+PgDn; F3 on a folder | the plugin's `Enter`; rc 1: nothing happens, nothing is ever run |
| `up` | `..`, Backspace, Ctrl+PgUp | the plugin's `Up` |
| `mark` | Ins, Space, right click, `+ - *`, the menu's three | kfm, always yes. Space on a folder marks it, the size only after `count` |
| `list` | sort, reverse, folders first, dot files (Alt+.), columns, quick search (Ctrl+S, Alt+letter or digit), Ctrl+R, Ctrl+U | kfm, always yes |
| `go` | Alt+Down and its menu item, Ctrl+D, Alt+F1 / F2, `cd`; since revision 9 Ctrl+F and its menu item | kfm, always yes |
| `line` | typing, paste, the editing keys, Ctrl+C, Ctrl+X, Alt+P / N / H; Enter on a typed line: a command in the base folder | kfm, always yes |
| `app` | F1, F2 (the user menu, empty today), F9, F10, Alt+X, Ctrl+O, the menus Options and Help | kfm, always yes |
| `view`, `edit`, `new`, `mkdir`, `delete`, `rename`, `count` | F3, F4, Shift+F4, F7, F8, Shift+F6, Ctrl+L | the panel's plugin |
| `copyout`, `moveout` | F5, F6 | the source panel's plugin |
| `copyin`, `movein` | F5, F6 | the other panel's plugin, only when the target is its place. The box offers that place when it can, else an empty line and the reason; a real folder typed there is an ordinary copy. From plugin to plugin: refused in the first version |
| `names` | Ctrl+X p / t, Alt+Enter; from the **other** panel Ctrl+X Ctrl+P / Ctrl+T; their menu items | never from a plugin: `rm NAME` would meet real files in the base folder |

**What the box of F5 / F6 takes for a place**: a text that begins with `NAME:` of a plugin in the registry is a place or is refused, never
a new file of that name; `./db:shop` is the file.

**`Source` is protected** in the other panel and in this one (F7); it is one file in the first version. While a plugin with a `Source` is open, each conflict that a
copy or a move meets is compared with it (`-ef`) **inside the engine** (`_cfQ`), which sees every way a file is replaced: overwrite all, a merge, a folder as the target, the
retry of the error box. F6, F8 and Shift+F6 refuse the file and every folder above it, each compared by `-ef`, above the path as given **and** above the
physical file (an archive opened through a link); `_keep` knows only the panel's own folder, so this is new code. F4 on it from the other panel is allowed, and so is a typed `rm`: the
user's own doing, and the plugin's next `Read` with `fresh` fails with a reason.

**The tests of the gate.** A test goes over every row of the table with the test plugin in the active and in the other panel, its entries named like
real files of the base folder, once with a `Can` that always says no, and once with one that **always says yes**. It wants three things: the fixture tree is the
same as before; **nothing was started** (counters on `_exec`, `_shell`, `jobNew`, `tjob.add`, `_mkd`, the viewer and the editor; the command line unchanged for
`names`); the refusal was shown. The tree alone proves nothing: with the gate taken out it stays the same, for the second protection holds. That one, `/dev/null/NAME`, has
its own run, with the gate stubbed to yes.

### 3.5 Finding and loading

A table in fv.fm, a row per plugin: name, unit, class, what starts it (a file's kind, a menu item; since revision 9 the text of that item, for a plugin with `Connect`). The unit is loaded with
`kk.uses` at the first use: who never opens a database does not pay for it at the start. Its stderr is kept off the screen (F16); a unit
that cannot be loaded is a message box that names it. Only plugins of kcl; files from the user's folder later, the table does not stand in
their way.

### 3.6 Slow plugins

`Open` and `Read` run their tool as a job, with progress and Esc, never in a plain `$(...)`. The runner is `tjob`
([../../../../tjob/README.md](../../../../tjob/README.md), done). What is needed, and where it comes from:

| need | from |
|---|---|
| the output in a file, read by `mapfile` (through the pipe 52 KB took 0.9 s) | `tjob.sink`, `tjob.add -o` |
| a private folder that needs neither a writable panel folder nor `KFM_JAIL` | `tjob.stage -p` (K0; in `$TMPDIR`, else `/tmp`): `tjob` knows no jail, kfm asks it for its own jobs |
| the tool's own locale (in `LC_ALL=C` `unzip` spoils Cyrillic names) | `env LC_ALL=...` as the tool |
| no question on the terminal (ssh asks on `/dev/tty`, over the screen; a plugin asks by `Ask` and `AskSecret`, between two jobs) | K0, `tjob.new -t`: [K0_CARD.md](K0_CARD.md). A second folder is dropped: nobody needs one beside `tjob.folder` |

**Who shows the box**: kfm. The plugin opens its job by the member `Job`, which calls `fv.fm.jobNew` (the box, Esc, the name on the disk); so nobody can forget the box, and
a plugin written against P1b's class does not change when P3 gives `Job` its box. The sketch was run on Git-bash as the `Read` of a real plugin class, through
`fv.fm._plCall` (no desktop, so no box), with a good archive (rc 0, the listing) and a missing one (rc 1, `unzip ended with status 9`: `-Z` says what is wrong on stdout,
which goes to the sink). `unzip -Z` stands for any tool here, it is **no way to list a zip** (FreeBSD's has no `-Z`, and it spoils names of zips made on
Windows): `tarchive` has its own, [../archives/PLAN.md](../archives/PLAN.md):

```bash
arc.Read() {   # PLACE PREFIX [fresh]; _zip: the archive
    local out rc=1
    $this.Job 'Reading the archive' || { kk._return 'another job is open'; return 1; }
    if tjob.stage -p && tjob.sink; then
        out=$RESULT
        tjob.add -o "$out" -- env LC_ALL=C.UTF-8 unzip -Z "$_zip"
        # RESULT: how many tools have failed (F20)
        if tjob.run && (( RESULT == 0 )); then rc=0; mapfile -t _raw < "$out"; fi
    fi
    tjob.end || :                               # the results stay
    # (an Esc needs nothing here: kfm takes the member's status for 2, whatever it is)
    if (( rc )); then $this.Why; kk._return "$RESULT"; return 1; fi
    arc._parse "$1" "$2"                        # PREFIX_name, _kind ...
}
```

A job is a list of tools that ends. How a connection lives from one `Read` to the next is therefore no matter of the runner: sftp's plan chooses
between a connection per read and a process that the plugin keeps. Until a plugin of its own is built, only the tests' plugin uses the contract.

## 4. A place as text

One line of text names a place, in the history and wherever else it is stored:

* a folder: its path as the panel has it, `/work`, `C:/work`, `//host/share`;
* a plugin's: `NAME:DATA`, `sftp:me@host:/srv`. NAME is `[a-z][a-z0-9]+`, two characters at least, so it is neither a path nor a drive.
  **DATA, the PLACE of §3.3 and `PD[N]` are one and the same text.**

`fv.fm._place N` gives it, `fv.fm._goPlace N TEXT [ENTRY]` goes there: a folder through `_go`; a plugin through `Has` and `Read`, or `Open`
and `Read`. For folders both are built (B4, H2):

* ENTRY gets the focus, also when the panel shows the place already;
* rc 1 comes with a word in `REPLY`: `gone` (does not exist), `denied`, `text` (no place). P1b adds `plugin` (not there, or its `Open` or `Read`
  failed). Only `gone` is asked about in the window of places, so a host that is down never costs a row.

**The order of the tests** (F22): first `NAME:` of a plugin in the registry, on the text as it came, no `\` turned; then a full path. `NAME:` that no
plugin has is `text`.

**A typed `cd NAME:DATA`** goes the same way (F28): one word whose beginning is a plugin of the registry is tested before `_cdw` and given to `_goPlace`; with any other
beginning, and as `cd ./db:shop`, it is a folder as today.

Bookmarks ([../bookmarks/PLAN.md](../bookmarks/PLAN.md)) keep a value that the class does not look into; with this text a bookmark can
be a plugin's place at no cost.

Rules for every plugin, each with a test in its own suite:

* **No secret in a place**: no password, no key; a connection's name or `user@host`.
* **A place is foreign data**: it comes from a file. It is never `eval`ed or expanded, and a host or a name that begins with `-` never
  reaches a tool as an option (`ssh -oProxyCommand=...`).
* **Going to a place changes nothing** there. A stored query is never run by its choice, and never put on kfm's command line (F25).

## 5. The class `TRecentList`

Unit `kcl/trecentlist`; the name `THistory` is taken by fv.dialogs. It knows nothing of kfm and nothing of a screen, and loads no unit that
does. A record is a **value** (compared byte for byte, one record per value), a **label** (what a list shows; empty: the value) and an
**extra** (kfm: the entry that had the focus).

| member (names provisional) | does | rc |
|---|---|---|
| `Create FILE [readonly]` | nothing is read yet; FILE `''`: this session only | 2: bad arguments |
| `Add VALUE [LABEL [EXTRA]]` | to the front, an older record of the value gone; appended to the file. No fork, but for the first one ever, which makes the file and its folder | 0 in the file (or FILE is `''`); 1 in memory only, `reason` says why; 2 VALUE empty |
| `Count` | `RESULT` = the number of records | 0 |
| `Get INDEX [value\|label\|extra]` | `RESULT` = that field, `value` when none is named; 0 is the newest | 1: no such record |
| `List ARRAY` | three elements a record, the newest first; `RESULT` = the number of records | 2: a name that cannot be used, as in `TBookmarks.List` |
| `Remove VALUE`, `Clear` | gone from memory and from the file | as `Add`; `Remove` of what is not there: 0 |
| `Load` | reads the file; called by the first `Count`, `Get`, `List`, `Remove`, `Clear` | as `Add` |
| `Close` | compacts the file when this session has added to it | as `Add` |
| `Max` | records kept, 50; kfm's commands: 200, set before the first call that reads the file, which is cut to it | |
| `reason` | why the file is not used or the last record is not in it: `none`, `foreign`, `unreadable`, `readonly` (as root also: not root's), `notfile`, `folder`, `write`, `toolong` | |

**Nothing is printed and nobody is asked.** The caller tells the user, once, when `reason` is no longer `none`; `toolong` belongs to one
record and is not worth a message. kfm tells it in the window of the list (H3), not while the user moves about (decided in H2).

```bash
kk.uses trecentlist
TRecentList.new sql "$dir/sql"
sql.Add 'select * from t' '' ''
sql.Get 0; echo "$RESULT"
```

**The file is a log.** Its first line is `# kbool recent list 1`. A record is a LF, `VALUE TAB LABEL TAB EXTRA`, a LF, always with both TABs. `%`, TAB, LF,
CR and a `#` at the beginning are written `%25 %09 %0A %0D %23`; the last record of a value counts. Therefore:

* a record is in the file at once: a closed window or a kill does not lose it;
* two open kfm do not undo each other's records: both append. Each shows what the file held when it read it, plus its own;
* the start of kfm reads nothing and starts no process.

**Reading it**:

* an empty line is skipped, and one that begins with `#` (a value never does): two sessions that make the file at the same time both append the
  first line, with `>>`, never with `>`;
* a line with **fewer than two TABs is skipped**: a full disk has cut it in its value or label, and `/work/pro` is not `/work/projects`.
  Cut in its extra it counts; the focus is then not found. More than two TABs: the rest belongs to the extra;
* a line without a value is skipped;
* the first line may be **a beginning** of the right one (at least `# kbool r`): cut when the file was made, still ours. Compacting writes it whole.

**What `Add` has done before `Load`** is kept in order and played on top of what the file gives. So the records of this session are always the newest
ones, also those that never reached the file.

**900 bytes at most** (F11): a longer record loses its extra, then its label; still longer: it stays in memory for this session only (rc 1, `toolong`). So a
long SQL query is not kept between sessions, also when the user has turned that on.

**A file that is not ours** (not empty, another first line) is never written: the list is for the session, `reason` is `foreign`. The same for a file
that cannot be read or written, and, as root, for one that root does not own (the rule of 25a). The first line is looked at before every append:
another program may put its own file there while the session runs (0.17 ms).

**Compacting** at `Load` and at `Close`, when the file has more than 4 × `Max` records: read again, the newest `Max` written to a new file
and renamed over the old one, by the function of stage H0. `Remove` and `Clear` do the same at once, so that a deleted line is
really gone. A symlink stays: the real file behind it is replaced, as bookmarks do. Has another kfm appended in the meantime, the step begins again,
five times at most. A record is lost only when it comes in the instant between that last look and the rename; accepted, and written in the README.

The file is made with mode 600, its folder with 700.

## 6. The history in kfm

### 6.1 Which lists

| list | file | shown by |
|---|---|---|
| the places of a panel | beside the settings file: its name + `.places.a` and `.places.b` (`~/.config/kfm/settings.places.a`) | every list plugin and the files: one list, so from a database Alt+Down leads back to the folder |
| commands | none (FM-D19: a command may hold a password) | Alt+H, Alt+P / N; Tab from the places |
| a plugin's own | none by default; if it wants one, `fv.fm.recentFile NAME`: the settings' name + `.recent.NAME` | its panel, by `Lists` |

`fv.fm.recentFile` answers as `fv.fm.bookmarkFile` does, for the places too: `''` with the settings off, headless without them, and when they are no regular file
(`KFM_SETTINGS=/dev/null` must not give `/dev/null.places.a`). Settings that are read only: the lists are `readonly`.

**Each panel has its own places**, and Ctrl+U moves them with the folder. The files are not called left and right for that reason: the
settings say which panel uses which (`left.places=a`, `right.places=b`), `_swap` exchanges the two values and always saves then.

**The two keys are no rows of the settings table** (F19). They are handled beside `folder`: in `_cfgRead` (the end of a session does not take them from
the file), in `_cfgSave` (six lines more than the table's instead of four), and in `_cfgEnd`, whose early return compares them too. Both the same, or
unknown: `a` and `b`.

`trecentlist` is loaded with fv.fm and is in its image; loaded at the first move it would hold that one up.

### 6.2 What is recorded

* **On leaving a place**, once the new one has opened: only then the focused entry and what was done there are known. A place that did
  not open leaves nothing.
* **At the first thing done there** as well, **before** the command or the job starts, so that a closed window does not lose the folder somebody worked in (F14). A
  place where nothing was done yet is lost then.
* **At the end** of kfm the two places shown, before the settings are written.

Going to the place shown already, and Ctrl+R, record nothing. A folder that is gone at a re-read is not recorded; the parent it climbs to
came by `jump`, and the place held for the first row stays the same.

**Thinning** (Total Commander does it as well). *Done* is: a mark set, a command run, a file opened by F3 / F4, a job of F5 to F8 that was
started; for the other panel too when the target of F5 / F6 is the place it shows. A cancelled box is nothing done. The *way* is told by the two paths, however
the user went (`cd ..` is `up`, as Backspace): the new place lies below the old one: `down`; above: `up`; else, and at the start: `jump`. In a plugin
the texts say nothing (F21), the caller gives the word: `Enter` is `down`, `Up` with rc 0 is `up`, all else `jump`, into a plugin and out of it too.

| something done | came | leaves | kept |
|---|---|---|---|
| yes | any | any | yes |
| no | any | by a jump | yes |
| no | down or jump | up | yes: the user went there to look |
| no | any | down | no: passed through |
| no | up | up | no: passed through |

`/work` → `src` → `lib` → `core`, then `cd /tmp`: only `core` is kept. With a file viewed in `src`: `src` and `core`.

**The rows** are made for the window, not in the list's order alone:

1. the place shown just before, also when the table does not keep it: it is held in memory and goes at the next move. Without this Alt+Down, Enter
   after `cd /work`, `src` would lead past `/work`;
2. then the list, without that place;
3. **the place the panel shows now is never a row.** It can be the newest record (something was done in it, or the last session ended in it), and Enter
   on it would do nothing.

| keys | rows |
|---|---|
| start in `/p`, `cd /q`, a mark set | `/p` |
| the same, then kfm ended and started again in `/q` | `/p` |
| `/p`, `cd /q`, Alt+Down, Enter | in `/p`: `/q`; the same again leads back to `/q` |

Known: somebody who looks into fifty folders one after the other with Enter and Backspace fills the list with them.

### 6.3 The window

`TFmRecent`, a window with a list viewer, under the active panel's title, as wide as the panel, at least 38 cells (moved to the left where that does
not fit), at most 16 rows; it replaces `TFmHist`. It gets the rows, a title and a function for the chosen one, so places, commands and a plugin's own list
(`Lists`, `Pick`) are the same window. The title shows the list's name and the text typed: `Places: kbo`. The search takes every typed
character, Space too (the list viewer would take it), ignores case and looks anywhere in the label. Long labels are cut in the middle; control characters are
shown as in the panels. Esc and Ctrl+C close it. An empty list: the window says `No places yet`. The second press of a double click that opened or closed a
box is dropped by `fv.fm._press`; the window's own double click is tested against it.

* **Nothing is checked at the opening**: a look at a network drive or a host that does not answer would hold kfm. A place that cannot be entered
  gives today's message; **only for `gone`** (§4) the question follows whether to remove it from the list. No permission, or a host that does not
  answer, is no reason to forget a place.
* **A plugin that is not there** (an older kfm, a unit that cannot be loaded): its rows stay, Enter says so.

## 7. The contract tried on the plugins to come

| | place | reads | history | what the contract does not give yet |
|---|---|---|---|---|
| archives | `arc:` + the archive's path and the folder in it; `arc:FILE//FOLDER` (archives §4.1) | once, then a filter | places | actions: K2–K7. A source without a path on the disk needs its own way through the copy (AR-D4) |
| sftp / ssh | `sftp:me@host:/srv` | each folder, slow | places | a connection kept open between two reads; a box for the password; **who asks for the host** |
| mysql / postgres | `db:shop/public/orders` | names; no size, no date | places; `sql` by `Lists` and `Pick` | the rows of a table: a view plugin; column titles; who asks for the server |
| command line | none | not a list | `commands` | a view plugin (§3.1); full-screen programs (`vim`, `top`) run on the whole screen as today, a terminal inside a panel is not planned |

**Who asks for the host** is open: an archive starts from a file, sftp from a menu item with no DATA. Two ways, chosen in sftp's plan: `cd sftp:me@host:/srv` on the
command line, which needs only `_goPlace`, or a member `Ask` with a box. `ssh` found on the PATH of this laptop is Windows' own OpenSSH, not
Git's (C2): that plan has to say which one it takes.

## 8. Stages

As [../PLAN.md §11](../PLAN.md): one concern each, own tests, CI, a critic after the core ones.

| stage | content | lines | core |
|---|---|---|---|
| ~~S0~~ | the bug F4: **done**, 8324f69 | | |
| ~~H0~~ | **done** 2026-12-28 as `tlinefile`, 0a46866, a055b8d. A kcl unit without a screen: the encoder of a line, and "put this text in the place of that file" (behind the links, a new file beside it, mode kept, read back, a last look by the caller's function, `mv`). Both are in fv.bookmarks today, private, and the second is tied to the class's fields; fv.bookmarks goes over to the unit, its tests unchanged | 150 | yes |
| **H1** | **done** 2026-12-28 ([H1_CARD.md](H1_CARD.md)), its critic too (no S1, one S2: a long file was read in the square of its length). `trecentlist`: the list, the log, compacting, foreign and broken files, two processes | 220 | yes |
| **H2** | **done** 2026-12-30 ([H2_CARD.md](H2_CARD.md)). fv.fm: recording, the way, done, thinning, the rows; ENTRY and the reasons of `_goPlace`; `left.places`, `fv.fm.recentFile` | 220 | — |
| **H3** | **done** 2026-12-30 ([H3_CARD.md](H3_CARD.md)); typed text filters the rows, not only finds one. fv.fm: `TFmRecent`, Alt+Down, Alt+H, Alt+P / N on the new class, the menu (F15), F1, README, `--help`, termcheck and live items | 250 | — |
| ~~PA~~ | **done** 2026-12-30: the owner has approved the contract (PL-D11); no code. (1) §3, §4 and the stages P1a–P3 are brought up to the code of that day. (2) A critic checks the contract as a whole, not only the changes. (3) The owner gets a short description in Russian with concrete examples: what a plugin must be able to do, how kfm protects files while a plugin is open in a panel, what is left out. (4) P1a starts only after the owner's "yes", given in the tab of the session that has this plan | — | — |
| **P1a** | **built** 2026-12-30 ([P1A_CARD.md](P1A_CARD.md)), its critic too (no S1, no S2; five gaps in the tests closed). fv.fm: the panel's state of §3.2, `_base` and its closed list of users, the folder as an argument of `_exec` and `_shell`, the climbs and the comparisons, the re-read rule. No plugin yet: the tests set the variables | 200 | yes |
| **P1b** | **built** 2026-12-30 ([P1B_CARD.md](P1B_CARD.md)), its critic too (one S1: an error of bash's own in a member ended kfm; fixed, the call is inside an `eval` now). fv.fm: `TFmPlugin` with `Job`, the registry, loading; the order of a change (§3.3) with each of its failures, a good `Open` with a bad `Read` among them; title, close, the end of kfm; with a synchronous test plugin | 200 | yes |
| **P1c** | **done** 2026-12-30 ([P1C_CARD.md](P1C_CARD.md)). fv.fm: enter, up, swap, `fresh`, `_goPlace` with the order of its tests and the word `plugin`, `cd NAME:...`. Places of plugins are not recorded yet | 200 | yes |
| **P2a** | **done** 2026-12-31 ([P2A_CARD.md](P2A_CARD.md)). fv.fm: the gate, its table and its second list; the box of F5 / F6 and a place | 300 | yes |
| **P2b** | **done** 2026-12-31 ([P2B_CARD.md](P2B_CARD.md)). fv.fm: `Source`, in the engine and for the folders above it | 150 | yes |
| **P2c** | **done** 2026-12-31 ([P2C_CARD.md](P2C_CARD.md)). fv.fm: places of plugins in the history (the title as the label, the held one's too; the way as a word) and in Ctrl+D (the title as the name proposed); `Lists` and `Pick` with the test plugin | 120 | — |
| **K0** | **done** 2026-12-31 ([K0_CARD.md](K0_CARD.md)). `tjob`: `tjob.new -t` (the tools have no terminal), `tjob.stage -p` (a private folder), a cancelled batch never has status 0 | 100 | yes |
| **P3** | **done** 2026-12-31 ([P3_CARD.md](P3_CARD.md), ledger FM-N58). fv.fm: `Open` and `Read` as jobs: the box of `Job`, progress, Esc (rc 2), a tool that fails after a good `Open`. For its card: `_plDo`'s `eval` holds an error of bash's own (`$(( 08 ))`) in the main shell only; in a subshell, so in a job too, bash ends the subshell with rc 1 (seen in P2a): the box has to say so | 150 | yes |
| **H4** | later: Alt+Left / Alt+Right; the targets of F5 / F6 (needs a `THistory` that takes a `TRecentList`) | 150 | — |

The line counts are low guesses: H2 took 272 for 220, H3 330 for 250.

Until P2b is done only the test plugin is in the registry, so no user can get into a panel whose protection is not there yet.

**Order** (PL-D8, PL-D9): 25a, 25b, S0 and bookmarks B4 are done. FM-N24 → H0 → H1 → H2 → H3 → PA → P1a → P1b → P1c → P2a → P2b → P2c → K0 →
P3 → archives K1–K8 → sftp → the others. The history comes first within the block: it needs nothing of the plugins,
and P2c records places of plugins in it. H0 and H1 do not touch `fv.fm.sh` and could run beside FM-N24; from N2 to N8 everything else waits.
FM-N24 moves `_root`, `_canon`, `_walk`, `_fold` and the runner: the card of each stage from H2 on compares the names here with the code of that day.
PA (owner, 2026-12-29) came after H3, because FM-N24, H2 and H3 still changed functions the contract stands on. `tarchive` A0–A4 no longer waits (PL-D12):
it does not touch kfm. K0 to K8 keep their place.

**What changes in other plans**

* archives: §4.1 and §4.2 are P1 and P2 here; K1 becomes the archive plugin on them; K0 comes before P3.
* bookmarks: H0 takes its encoder and its writer into a unit of their own. kfm's settings file stays as it is, written in place.
* 25a: `left.places` and `right.places` beside `folder` (§6.1), in H2.

Tests that must fail on a mutant: every row of the thinning table and of the table of rows; two processes that append 200 records each of 100 and of 900 bytes, and one
of 1500 that must not reach the file; a record cut in its value, in its label and in its extra, then an append; the first line cut; the first line twice;
`Add` before `Load`, one of them too long; a foreign file, byte for byte the same after `Add`, `Remove` and
`Close`; a value with TAB, LF, `%09`, a leading `#`, a byte that is not UTF-8, `$(...)`; `Remove`, then the bytes of the file; a symlink that is
still one after compacting; Ctrl+U, then a restart; a swap in a second kfm before the first one ends; the start of kfm with no new fork and no file
read; the speed rows of FM-D20 unchanged. For the plugins: F3, F4, Enter and a typed command on an entry named like a file of the base folder; every relative
target of F5; F5 into the folder that holds the `Source`, a merge, F8 one folder above; Enter into a second folder of the test plugin (the title changes).

## 9. Owner decisions

2026-12-27, "all as recommended":

| # | decision | not chosen |
|---|---|---|
| PL-D1 | Plugins are units of kcl, loaded at the first use | also files from `~/.config/kfm/plugins` (possible later) |
| PL-D2 | The contract comes before the archives in kfm | archives first, the panel rebuilt for sftp |
| PL-D3 | One list of places for all that opens in a panel; commands and queries in lists of their own | a list per plugin only |
| PL-D4 | Alt+Down opens the list that fits the active panel; Tab goes to the others | places always |
| PL-D5 | Each panel has its own places; Ctrl+U moves them along | one list for both |
| PL-D6 | Places are kept between sessions, commands are not (FM-D19), SQL queries not unless the user turns it on | everything kept |
| PL-D7 | Folders only passed through are not kept | every folder |
| PL-D8 | The history is built together with the contract, after FM-N24 | right after 25b |
| PL-D9 | `tarchive` (A0–A4) waits for the contract too | only K0–K8 wait |
| PL-D10 | Places of plugins go into kfm's one Ctrl+D menu; a plugin's own list is for what is no place (SQL queries) | a menu per plugin only |

PL-D8 to D10: answered 2026-12-27 in another session and passed on by it.

2026-12-30, in the session of this plan, after critic's round 3 and a description with examples:

| # | decision | not chosen |
|---|---|---|
| PL-D11 | The contract, revision 5, is approved; P1a starts | — |
| PL-D12 | `tarchive` A0–A4 starts at once, beside the stages of the contract (instead of PL-D9) | after P3 |

2027-01-01, relayed by the coordinating session, after the stages KB and KC:

| # | decision | not chosen |
|---|---|---|
| PL-D13 | The member `Pack` of the contract (§3.3, revision 8) is approved as built (AR-D9 of [../archives/PLAN.md](../archives/PLAN.md)) | — |

## 10. Defaults (the owner may change any)

* 50 places per panel. No dates, no count of visits.
* `/c/Work` and `/c/work` are two places, also where the folder folds case; so are `/c/work` and `C:/work`.
* Alt+F8 does nothing: mintty does not send it, Alt+H is there.

## 11. Critic's round 1 (2026-12-27, read only, Git-bash and Cygwin)

Verdict: the direction is sound, H1, P1 and P2 of revision 1 were not ready. Taken over: all S1 and S2 findings and the S3 ones. The main
changes: the second folder variable and the bug behind it (F4), a path below `/dev/null` instead of `/dev/null` itself (F5), the 900 bytes
and the LF in front (F11), the first line that marks a file as ours, the place as an argument of `Read`, no re-reading of plugins
after foreign actions, the action table, the first row of the list, the record at the first thing done, H before P. Repeated by the
supervisor: F4, F5, F11.

## 12. Critic's round 2 (2026-12-28, on revision 2 and kcl d1c4a35, read only, Git-bash and Cygwin)

Verdict: H1, H2 and H3 ready after fixes; P1, P2 and P3 not ready. 2 findings S1, 16 S2, 9 S3. The two S1: `_base` in the function that runs
programs would have let F4 change a real file of the base folder (F17), and `Open`, `PD[N]` and `Read` did not say that they mean the same text (§3.3, §4).

Taken over: all but two, which were changed.

* The critic wanted `Lists` out of the first version, since neither archives nor sftp uses it. It stays, because the owner asked for a
  plugin's own history from the start; it now gives the objects, and `Pick` says what Enter does.
* A member `Ask` for a plugin started from a menu: an open point of sftp's plan (§7), beside the simpler `cd sftp:...`.

Repeated by the supervisor with the critic's probes: F17, F18 (in the code), F19, the climbs of `_cpTo` (F5), the replacement of the `Source` by a folder
target and by a merge (F7), the cut record, the cut and the doubled first line, the present place as a row, `/dev/null.places.a`.

Not checked by anyone: ssh and databases themselves, view plugins, the log on MSYS2, Linux, macOS and FreeBSD, a disk that is really full, an append
during a real compaction, a network share that does not answer, the speed of taking over large arrays from `Read`. Revision 3 has not been before a critic
as a whole; the card of each core stage gets one.

## 13. Critic's round 3 (2026-12-30, stage PA: the contract as a whole, on kcl c3bda84; read only, Git-bash and Cygwin)

Before it (revision 4) every name of §3, §4 and of the stages was looked up in the code after FM-N24, H2 and H3; that gave F20 to F24. The sketch of §3.6 had taken a
tool that failed for a success.

Verdict of the critic: P1a, P2a, P2b, P3 ready after fixes; P1b and P2c not ready, in the text only, no redesign. 1 finding S1, 8 S2, 8 S3. No way was found by which kfm's own
actions reach a real file while a plugin is open. The S1: a stored query on kfm's command line would have been a shell command that empties files (F25).

All are taken over:

* S2: how a reason is given (F26); `fresh`; the tests of the gate want that nothing was started; `cd NAME:...` (F28); `PT[N]`; `Job`, so that no job is without its box (F27);
  rc 2 for Esc; the order of a change.
* S3: where the gate is asked again; its second list; the folders above a `Source` by `-ef`, twice; labels of folders from the file do not count; the letters of the kinds; nothing recorded
  before P2c; P1b cut in two; the column *kind* gone. `Lists` and `Pick` stay, for the owner asked for them.

Repeated by the supervisor: F20, F25, F26, F27. Not repeated: the replaced files that `_cfQ` sees, `/dev/null/NAME` in every test of a file.

Not checked by anyone: `/dev/null/NAME` on Linux, macOS, FreeBSD and MSYS2 (P1a's tests run there), ssh and databases, very large listings from `Read`. Revision 5 has not been before a critic
as a whole; the card of each core stage gets one.
