# Plugins in kfm: the contract, and the history of places (Alt+Down)

Status: **draft, revision 3, 2026-12-28, after critic's round 2 (§12); the owner's answers in §9. Built: H0 to H3. The contract
(§3, §4, stages P1a–P3) is not approved yet: the owner does that in stage PA (§8), before P1a.**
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

Read in fv.fm.sh at kcl d6ff6c0 and compared with d1c4a35 on 2026-12-28, or measured on the laptop, single runs. "C1", "C2" = found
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
| F15 | The Command box has 11 rows with its frame, 12 with the separator, and 8 on a screen of 12 rows, where the four `Insert ...` items are a submenu (B4) | with `Places` in it both limits in `_mlist` go up by one: `>= 13`, `< 12` |
| F16 | `kk.uses` inside a kfm started from an image loads a unit with a class derived from one of fv.fm's (11 ms). When it fails it prints to stderr, over the screen. `_books` shows the pattern | §3.5 |
| F17 | C2: one function runs programs, `_exec`, and three call it: `_run` (the typed line), `_enter` (`./NAME`), `_open` (F3 / F4, the **bare name**). With `_exec` in the base folder, F4 on an entry `notes.txt` changed the real `notes.txt` there | §3.2 |
| F18 | C2: `_push` (title, prompt), `_clShow` (cwd file, prompt), `_read` (`OLD`), `_goPlace` and `_cfgEnd` ask "is it another place" by comparing `D[N]`, which is the same for all places of a plugin | §3.2 |
| F19 | C2: the end of a session takes every row of the settings table from the file again. A list's name kept as such a row was paired with the wrong folder after a swap in another kfm | §6.1 |

## 3. The contract

### 3.1 Two kinds of plugin

* **A list plugin** gives entries; kfm draws them, moves the focus, marks, sorts, searches. Archives, sftp, the
  databases and tables of a server.
* **A view plugin** gives a view that stands in the panel's window instead of the list. The command line panel, the rows of a table.

**Stages P1 to P3 build list plugins only.** Of view plugins only the word `view` in the registry's column *kind* is settled. Open, for the plan
of the first one: how a list turns into a view (`Enter` on a table), what `_swap` does with views, which today stay where they are, and what a
panel without a place means for the history, for Ctrl+D and for `_place`.

The file system stays what it is, not a plugin: its code is tested, its speed is bound by FM-D20, and nothing is won by rewriting it.

### 3.2 What a panel shows

| variable | files | a plugin |
|---|---|---|
| `PL[N]`, `PO[N]` | empty | the plugin's name; its object |
| `PD[N]` | empty | the PLACE: the whole text after `NAME:` (§4), which only the plugin understands |
| `D[N]` and `__FMFV_N_dir` | the folder | **`/dev/null/NAME`** |
| `BASE[N]` | empty | a real folder that belongs to the place: what `Open` gives (an archive: the folder that holds it), else the folder the panel was in before |

`D[N]` is a path that cannot exist (F5): a place in the code that was overlooked fails, and does not work on a real file that has
the same name as an entry of the plugin. The gate (§3.4) is the first protection, this is the second.

`fv.fm._base N` gives the real folder in both cases. **The list of its users is closed**; anything else keeps `D[N]`:

| user | what it takes from `_base` |
|---|---|
| `_run`, the typed command line | the folder, which it hands to `_exec` as an argument. **`_exec` and `_shell` never ask `_base` themselves**, and `_enter` and `_open` hand them `D[N]` (F17) |
| `cd` with a relative path; `OLD[N]` (`cd -` and the child's OLDPWD) | the folder |
| the prompt, `--cwd-file`, the settings' `folder` (`_cfgSave`, `_cfgEnd`) | the folder; so after a restart the panel shows the base folder |
| a relative target typed in the box of F5 / F6 (`_cpTo`) | the folder it is joined to (F5) |

**Where the code climbs** or compares, each with a mutant test:

* `_reread` and `_up` test `PL[N]` first. When the base folder itself is gone, leaving the plugin goes to its nearest parent, as `_reread` does for files.
* "Is it another place" (F18): `_push` compares the title's text, `_goPlace` the text of `_place N`, `_clShow`, `_read` and `_cfgEnd`
  `_base N`.

A plugin's listing is never a quick one: `LZ`, `LZS` 0, `LNG` 1, `INC` 0, `FOLD` 0, `KK` empty. `_swap` exchanges everything a panel
has: today's list, the variables above, and those of §6.

### 3.3 The class

`TFmPlugin` in fv.fm; a plugin is a class derived from it. kfm calls it once per action, never per row. The object holds what is
open (a connection, a listing read once), **not** where the panel is: the place is an argument, `PD[N]` is kfm's. Members of the first
version, only what archives and sftp are known to need, and the two for a history of the plugin's own, which the owner asked for:

| member | does |
|---|---|
| `Open DATA` | connects, prepares; changes nothing at the other end. rc 0, `RESULT` = the place to read first (DATA itself, or its full form: `me@host` gives `me@host:/home/me`), `REPLY` = the base folder, or empty; rc 1 and `RESULT` = the reason |
| `Has PLACE` | rc 0: this open object serves the place, so `_goPlace` only reads (from `sftp:h:/srv` to `sftp:h:/etc` without a new connection); default rc 1 |
| `Read PLACE PREFIX` | the entries into the arrays `PREFIX_name _kind _size _mtime _mode`, as `tdirectory` fills them, and `_ld` (1 a link to a folder, 2 to nothing); an unknown size, time or mode is empty. rc 1 and `RESULT` = the reason |
| `Enter PLACE NAME` | rc 0 and `RESULT` = the new place; rc 1: nothing to enter |
| `Up PLACE` | rc 0 and `RESULT` = the place above; rc 1: this is the top, `..` leaves for the base folder. In both cases `REPLY` = the entry to focus there (`a.zip`) |
| `Title PLACE` | `RESULT` = the text of the panel's title and of its rows in the history; without a password |
| `Source` | `RESULT` = the real file the plugin stands on, or empty (§3.4) |
| `Can ACTION PLACE` | rc 0: it can; rc 1 and `RESULT` = the reason. The place counts: a table can be copied into a schema, not into the list of servers |
| `Lists ARRAY` | its own history lists, two elements each: the name shown (`SQL`), the `TRecentList` object. The first one is what Alt+Down opens; none (the default): the panel's places |
| `Pick LIST VALUE` | Enter on a row of such a list, the window already closed. The plugin decides what it does; a stored query is put into a line, never run |
| `Close` | the panel leaves it, or kfm ends |

* **Names** are unique, not empty, without `/`, in byte order: marks go by name, and "sort by name" is the order of the read. They are
  foreign data: kfm refuses the whole listing, in one place, when a name is empty, `.`, `..` or has a `/`. Order and
  uniqueness are the plugin's duty; a helper for the plugins' suites checks them.
* **`Read` fills arrays of its own**; kfm takes them over after rc 0 only. After a failure or a cancel the panel keeps its rows and its place,
  and says so once.
* **No reading again behind the user's back**: a plugin's panel is read again by Ctrl+R, by its own actions, and by an action whose target it
  was. Not after a command or a job elsewhere (F6): each `ls` would cost a call over the network.
* **Changing**: the new plugin opens before the old one closes, so for a moment there are two objects. Two panels on one server have two
  objects; whether they share the connection is the plugin's business.
* `Close` does not run when the window is closed (F14): a plugin that keeps a process gives it a time limit of its own.

What F3, F5, F6, F7, F8 call is added by the stage that builds the first use (archives K2, K3, K5, K6). A signature without a
user would be a guess.

### 3.4 The gate

One function, `fv.fm._may N ACTION`, N the panel the action works on: the active one, the other one, or the one that a command names
(`cmFmSet1_...`, `cmFmRead0`, Alt+F2). Asked in the four ways an action starts: the panel's keys and its double click (`_pAct`), the
command line's keys (`_clRoute`), the F keys (`_appEvent`), the menu (`_mcmd`).

**Closed by default, and complete**: every key and every `cmFm*` command has a row here and in the code's table. One without a row is refused in a
plugin's panel, and a test that reads the keys and commands out of the four dispatchers fails on it.

**In a plugin's panel kfm's own code for view, edit, new, mkdir, delete, rename, count, copy and move never runs**, whatever `Can` says.
A yes for an action that has no member yet is a refusal.

| action word | keys and menu items | whose decision |
|---|---|---|
| `move` | arrows, PgUp, PgDn, Home, End, wheel, click, Tab | kfm, always yes |
| `enter` | Enter, double click, Ctrl+PgDn; F3 on a folder | the plugin's `Enter`; rc 1: nothing happens, nothing is ever run |
| `up` | `..`, Backspace, Ctrl+PgUp | the plugin's `Up` |
| `mark` | Ins, Space, right click, `+ - *`, the menu's three | kfm, always yes. Space on a folder marks it, the size only after `count` |
| `list` | sort, reverse, folders first, dot files (Alt+.), columns, quick search (Ctrl+S, Alt+letter), Ctrl+R, Ctrl+U | kfm, always yes |
| `go` | Alt+Down, Ctrl+D, Alt+F1 / F2, `cd` | kfm, always yes |
| `line` | typing, paste, the editing keys, Ctrl+C, Ctrl+X, Alt+P / N / H; Enter on a typed line: a command in the base folder | kfm, always yes |
| `app` | F1, F2, F9, F10, Alt+X, Ctrl+O, the menus Options and Help | kfm, always yes |
| `view`, `edit`, `new`, `mkdir`, `delete`, `rename`, `count` | F3, F4, Shift+F4, F7, F8, Shift+F6, Ctrl+L | the panel's plugin |
| `copyout`, `moveout` | F5, F6 | the source panel's plugin |
| `copyin`, `movein` | F5, F6 | the other panel's plugin, only when the target is its place. The box offers that place when it can, else an empty line and the reason; a real folder typed there is an ordinary copy. From plugin to plugin: refused in the first version |
| `names` | Ctrl+X p / t, Alt+Enter; from the **other** panel Ctrl+X Ctrl+P / Ctrl+T; their menu items | never from a plugin: `rm NAME` would meet real files in the base folder |

**What the box of F5 / F6 takes for a place**: a text that begins with `NAME:` of a plugin in the registry is a place or is refused, never
a new file of that name; `./db:shop` is the file.

**`Source` is protected** in the other panel and in this one (F7). While a plugin with a `Source` is open: each conflict that a copy or a move meets is
compared with it (`-ef`), at the target line and **inside the engine** (`_cfQ`), so also in a folder as the target and in a merge; F6, F8 and
Shift+F6 refuse the file and every folder above it. A typed `rm` is the user's own: the plugin's next `Read` fails with a reason.

A test goes over every row of the table with the test plugin in the active and in the other panel, its entries named like
real files of the base folder, and compares the whole fixture tree before and after. It runs twice: with a `Can` that always says no, and
with one that **always says yes**.

### 3.5 Finding and loading

A table in fv.fm, a row per plugin: name, kind (`list`, `view`), unit, class, what starts it (a file's kind, a menu item). The unit is loaded with
`kk.uses` at the first use: who never opens a database does not pay for it at the start. Its stderr is kept off the screen (F16); a unit
that cannot be loaded is a message box that names it. Only plugins of kcl; files from the user's folder later, the table does not stand in
their way.

### 3.6 Slow plugins

`Open` and `Read` run their tool as a job, with progress and Esc, never in a plain `$(...)`. The runner is `tjob`
([../tokcl/PLAN.md §3](../tokcl/PLAN.md), FM-N24 stage N6). What is needed, and where it comes from:

| need | from |
|---|---|
| the output in a file, read by `mapfile` (through the pipe 52 KB took 0.9 s) | `tjob.sink`, `tjob.add -o` |
| a private folder that needs neither a writable panel folder nor `KFM_JAIL` | `tjob.stage "$TMPDIR"`, once the jail is asked by kfm |
| the tool's own locale (in `LC_ALL=C` `unzip` spoils Cyrillic names) | `env LC_ALL=...` as the tool |
| a second folder; no question on the terminal (ssh asks on `/dev/tty`, over the screen; until sftp has a box: `BatchMode=yes`) | archives K0 |

**Who shows the box**: kfm. It sets `tjob.onWait` before it calls `Open` or `Read`; the plugin only says what to run. A sketch, not run, the names are
those of the tokcl plan's revision 2:

```bash
arc.Read() {   # PLACE PREFIX; _zip: the archive
    local out rc=0
    tjob.new && tjob.stage "${TMPDIR:-/tmp}" && tjob.sink || { RESULT='no temporary folder'; return 1; }
    out=$RESULT
    tjob.add -o "$out" -- env LC_ALL=C.UTF-8 unzip -Z "$_zip"
    tjob.run || rc=1                       # Esc, or the tool failed
    if (( ! rc )); then mapfile -t _raw < "$out"; fi
    tjob.end
    (( ! rc )) && arc._parse "$1" "$2"     # PREFIX_name, _kind ...
}
```

A job is a list of tools that ends. How a connection lives from one `Read` to the next is therefore no matter of the runner: sftp's plan chooses
between a connection per read and a process that the plugin keeps. Until K0 is there, only the synchronous test plugin uses the contract.

## 4. A place as text

One line of text names a place, in the history and wherever else it is stored:

* a folder: its path as the panel has it, `/work`, `C:/work`, `//host/share`;
* a plugin's: `NAME:DATA`, `sftp:me@host:/srv`. NAME is `[a-z][a-z0-9]+`, two characters at least, so it is neither a path nor a drive.
  **DATA, the PLACE of §3.3 and `PD[N]` are one and the same text.**

`fv.fm._place N` gives it, `fv.fm._goPlace N TEXT [ENTRY]` goes there: a folder through `_go`; a plugin through `Has` and `Read`, or `Open`
and `Read`. Both exist since bookmarks B4, for folders and without ENTRY. H2 adds:

* ENTRY gets the focus, also when the panel shows the place already;
* rc 1 comes with a word in `REPLY`: `gone` (does not exist), `denied`, `text` (no place), `plugin` (not there, or its `Open` or `Read` failed).

Bookmarks ([../bookmarks/PLAN.md](../bookmarks/PLAN.md)) keep a value that the class does not look into; with this text a bookmark can
be a plugin's place at no cost.

Rules for every plugin, each with a test in its own suite:

* **No secret in a place**: no password, no key; a connection's name or `user@host`.
* **A place is foreign data**: it comes from a file. It is never `eval`ed or expanded, and a host or a name that begins with `-` never
  reaches a tool as an option (`ssh -oProxyCommand=...`).
* **Going to a place changes nothing** there. A stored query is put into a line, never run.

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
| `Max` | records kept, 50; kfm's commands: 500, set before the first call that reads the file, which is cut to it | |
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
the user went (`cd ..` is `up`, as Backspace): the new place lies below the old one: `down`; above: `up`; else, and at the start: `jump`. In a plugin:
`Enter` is `down`, `Up` is `up`, all else `jump`.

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
| archives | `arc:` + the archive's path and the folder in it; form to be fixed in K1 | once, then a filter | places | actions: K2–K7. A source without a path on the disk needs its own way through the copy (AR-D4) |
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
| **PA** | **the owner approves the contract**; no code. (1) §3, §4 and the stages P1a–P3 are brought up to the code of that day. (2) A critic checks the contract as a whole, not only the changes. (3) The owner gets a short description in Russian with concrete examples: what a plugin must be able to do, how kfm protects files while a plugin is open in a panel, what is left out. (4) P1a starts only after the owner's "yes", given in the tab of the session that has this plan | — | — |
| **P1a** | fv.fm: the panel's state of §3.2, `_base` and its closed list of users, the climbs and the comparisons, the re-read rule. No plugin yet: the tests set the variables | 200 | yes |
| **P1b** | fv.fm: `TFmPlugin`, the registry, loading; open, read, enter, up, title, close, swap, with a synchronous test plugin | 250 | yes |
| **P2a** | fv.fm: the gate and its table; the box of F5 / F6 and a place | 250 | yes |
| **P2b** | fv.fm: `Source`, in the engine and for the folders above it | 120 | yes |
| **P2c** | fv.fm: places of plugins in the history and in Ctrl+D; `Lists` and `Pick` with the test plugin | 120 | — |
| **K0** | archives' stage, with what §3.6 leaves to it; ledger FM-N23 looked at first | — | yes |
| **P3** | fv.fm: `Open` and `Read` as jobs: `onWait`, progress, cancel, a failure after a good `Open` | 150 | yes |
| **H4** | later: Alt+Left / Alt+Right; the targets of F5 / F6 (needs a `THistory` that takes a `TRecentList`) | 150 | — |

Until P2b is done only the test plugin is in the registry, so no user can get into a panel whose protection is not there yet.

**Order** (PL-D8, PL-D9): 25a, 25b, S0 and bookmarks B4 are done. FM-N24 → H0 → H1 → H2 → H3 → PA → P1a → P1b → P2a → P2b → P2c → K0 →
P3 → `tarchive` A0–A4 → archives K1–K8 → sftp → the others. The history comes first within the block: it needs nothing of the plugins,
and P2c records places of plugins in it. H0 and H1 do not touch `fv.fm.sh` and could run beside FM-N24; from N2 to N8 everything else waits.
FM-N24 moves `_root`, `_canon`, `_walk`, `_fold` and the runner: the card of each stage from H2 on compares the names here with the code of that day.
PA (owner, 2026-12-29) comes after H3, because FM-N24, H2 and H3 still change functions the contract stands on. Open, for the owner:
whether `tarchive` A0–A4 may start right after PA or only after P3, as the order says now.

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
