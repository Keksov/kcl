# Plugins in kfm: the contract, and the history of places (Alt+Down)

Status: **draft, revision 2, 2026-12-27, after critic's round 1 (§11); no code yet; the owner's answers in §9.**
The owner's request (2026-12-27): a history of places and commands as in Total Commander by Alt+Down, made as a service class
that plugins use for a history of their own. Plugins to come: archives, files on a remote host (sftp / ssh), a mysql / postgres
browser, a command line in place of a panel.

## 1. What the user gets

| action | key | result |
|---|---|---|
| the places this panel has shown | Alt+Down; F9, Command, Places | a list over the active panel, the newest first. Its first row is always the place shown just before, so Alt+Down, Enter goes back |
| go to a place | Enter, a double click | the panel goes there, the focus on the entry it was on when the place was left |
| find one | type a part of it | only the rows that hold the text; Backspace takes a character back |
| forget one | Del | the row is gone, from the file too |
| another list | Tab | the next list of this panel: `Places`, `Commands`; in a database panel also `SQL` |
| the commands | Alt+H, as today | the same window, opened on `Commands`; Enter puts the text on the command line, it never runs it |

The first version has no Alt+Left / Alt+Right (back and forth) and leaves the targets of F5 / F6 as they are: stage H4.

## 2. Facts

Read in fv.fm.sh at kcl d6ff6c0, or measured 2026-12-27 on the laptop, single runs. "C+" = found by the critic and repeated by the
supervisor, "A" = from the archives session. MSYS2, Linux, macOS and FreeBSD are **not** measured.

| # | fact | consequence |
|---|---|---|
| F1 | kfm has no plugins and no hook for them | the contract is new (§3) |
| F2 | Every change of folder by the user goes through `_go`: Enter, `..`, `cd`, a drive. Besides it `_load` is called by `_panels` (the start) and `_reread` (the folder is gone, its nearest parent) | one place to record from |
| F3 | Some forty places use `D[N]` as a real folder and join names to it. An empty one is no protection: `_join '' NAME` gives `/NAME` | §3.2 |
| F4 | C+: a panel has a **second** real folder, `__FMFV_N_dir`: `_det`, `_long` and `_need` stat names in it. `_swap` does not exchange it. **A bug of today**: after Ctrl+U a quick listing (64 entries or more on the Windows runtimes) gets the sizes of the other folder's files | fixed on its own, before all this; §3.2 |
| F5 | Nothing exists below `/dev/null`; `cd`, `mkdir` and writing there fail (Git-bash 5.3, Cygwin 5.2). C+: `/dev/null` **itself** is taken by `_cpTo` as the target of one file (folder `/dev`, new name `null`); a path below it is refused. `_reread` and `_up` climb from there to `/dev` | §3.2 |
| F6 | A, C: both panels are read again after every command, F7, F8, F5 and F6, also when the action was in the other one | §3.3 |
| F7 | A: F5 of one file towards `/home/u/a.zip`, answered Overwrite, replaces the archive | §3.4, both panels |
| F8 | `fv.histlist` keeps strings only, in memory, ids 0–255; one store of 64 KB for all lists, so a busy list pushes out the strings of the others | not the base of the new class |
| F9 | The commands are its list 250 (Alt+P / N / H), the targets of F5 / F6 list 251, bound to a `THistory` view that takes a number | commands move to the new class, the targets later |
| F10 | One line appended to a file: 0.18 ms (Git-bash), 0.24 ms (Cygwin). 1000 lines read and the newest 50 different ones taken: 37 and 51 ms | the file is a log (§5) |
| F11 | C+: two processes that append 200 records each: whole up to 900 bytes a record; of 400 records 35 are damaged at 1500 bytes, 125 at 6000 (Git-bash; Cygwin alike): bash writes a long one in pieces | a record in the file has 900 bytes at most |
| F12 | Alt+Down, Alt+Left and Alt+Right arrive in conhost, Windows Terminal and mintty, on Git-bash, MSYS2 and Cygwin (termcheck, 16 runs). VS Code, Linux and macOS terminals: no run | an F9 item for each; termcheck items |
| F13 | `_qs` looks at every `kbAlt*` key first, but takes only those with a character | Alt+Down passes; a search that runs is ended by it |
| F14 | C: a closed window (SIGHUP) runs no code of kfm | what must not be lost is written at once |
| F15 | C: the Command menu has 8 items and fills all 10 rows at 40x12 | the four `Insert ...` items go into a submenu there |
| F16 | C: `kk.uses` inside a kfm started from an image loads a unit with a class derived from one of fv.fm's (11 ms). When it fails it prints to stderr, over the screen | §3.5 |

## 3. The contract

### 3.1 Two kinds of plugin

* **A list plugin** gives entries; kfm draws them, moves the focus, marks, sorts, searches. Archives, sftp, the
  databases and tables of a server.
* **A view plugin** gives a view that stands in the panel's window instead of the list. The command line panel, the rows of a table.
  Only its place in the registry and its history are settled here; the rest belongs to the plan of the first one.

The file system stays what it is, not a plugin: its code is tested, its speed is bound by FM-D20, and nothing is won by rewriting it.

### 3.2 What a panel shows

| variable | files | a plugin |
|---|---|---|
| `PL[N]`, `PO[N]` | empty | the plugin's name; its object |
| `PD[N]` | empty | where in it: text only the plugin understands |
| `D[N]` and `__FMFV_N_dir` | the folder | **`/dev/null/NAME`** |
| `BASE[N]` | empty | a real folder that belongs to the place: what `Open` gives (an archive: the folder that holds it), else the folder the panel was in before |

`D[N]` is a path that cannot exist (F5): a place in the code that was overlooked fails, and does not work on a real file that has
the same name as an entry of the plugin. The gate (§3.4) is the first protection, this is the second. It does not protect where the code
climbs: `_reread` and `_up` test `PL[N]` first, each with a mutant test.

`fv.fm._base N` gives the real folder in both cases. It is used by what needs one: the prompt, a command's folder, `cd` with a
relative path, `OLD[N]` (`cd -` and the child's OLDPWD), `--cwd-file`, the settings. So after a restart the panel shows the base folder.

A plugin's listing is never a quick one: `LZ`, `LZS` 0, `LNG` 1, `INC` 0, `FOLD` 0, `KK` empty. `_swap` exchanges everything a panel
has: today's list, `_dir`, the variables above, and those of §6.

### 3.3 The class

`TFmPlugin` in fv.fm; a plugin is a class derived from it. kfm calls it once per action, never per row. The object holds what is
open (a connection, a listing read once), **not** where the panel is: the place is an argument, `PD[N]` is kfm's. Members of the first
version, only what archives and sftp are known to need:

| member | does |
|---|---|
| `Open DATA` | connects, prepares. rc 0 and `RESULT` = the base folder, or empty; rc 1 and `RESULT` = the reason |
| `Read PLACE PREFIX` | the entries into the arrays `PREFIX_name _kind _size _mtime _mode`, as `tdirectory` fills them, and `_ld` (1 a link to a folder, 2 to nothing); an unknown size, time or mode is empty. rc 1 and `RESULT` = the reason |
| `Enter PLACE NAME` | rc 0 and `RESULT` = the new place; rc 1: nothing to enter |
| `Up PLACE` | rc 0 and `RESULT` = the place above; rc 1: this is the top, `..` leaves for the base folder. In both cases `REPLY` = the entry to focus there (`a.zip`) |
| `Title PLACE` | `RESULT` = the text of the panel's title and of its rows in the history; without a password |
| `Source` | `RESULT` = the real file the plugin stands on, or empty. F5, F6 and F8 refuse to replace, move or delete it, or to write below its path (F7) |
| `Can ACTION` | rc 0: it can; rc 1 and `RESULT` = the reason |
| `Lists` | the names of its own history lists, the one Alt+Down opens first (default: `places`) |
| `Close` | the panel leaves it, or kfm ends |

* **Names** are unique, not empty, without `/`, in byte order: marks go by name, and "sort by name" is the order of the read.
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

One function, `fv.fm._may N ACTION`. Closed by default: what the table does not give to kfm is refused in a plugin's panel, with the
plugin's reason or a general one. Asked in the four ways an action starts: the panel's keys and its double click (`_pAct`), the command
line's keys (`_clRoute`), the F keys (`_appEvent`), the menu (`_mcmd`, whose commands can name the other panel).

| action | whose decision |
|---|---|
| focus, marks (Ins, Space, right click, `+ - *`), sort and the other settings, quick search, Tab, Ctrl+U, Ctrl+R, Ctrl+O, Alt+Down, Ctrl+D, a drive, `cd`, a command (runs in the base folder) | kfm's own, always yes |
| `view` (F3), `edit` (F4), `new` (Shift+F4), `mkdir`, `delete`, `rename`, `count` (the size after Space, Ctrl+L) | the panel's plugin |
| `copyout`, `moveout` | the source panel's plugin |
| `copyin`, `movein` | the other panel's plugin, only when the target is its place. The box of F5 / F6 offers that place when it can, else an empty line and the reason; a real folder typed there is an ordinary copy |
| names onto the command line: Ctrl+X p / t, Alt+Enter, and from the **other** panel Ctrl+X Ctrl+P / Ctrl+T; their menu items | never from a plugin: `rm NAME` would meet real files in the base folder |
| Enter on an entry that is no folder | the plugin's `Enter`; nothing is ever run |

A test goes over every key and every menu item, with the test plugin in the active and in the other panel, its entries named like
real files of the base folder, and compares the whole fixture tree before and after.

### 3.5 Finding and loading

A table in fv.fm, a row per plugin: name, unit, class, what starts it (a file's kind, a menu item). The unit is loaded with
`kk.uses` at the first use: who never opens a database does not pay for it at the start. Its stderr is kept off the screen (F16); a unit
that cannot be loaded is a message box that names it. Only plugins of kcl; files from the user's folder later, the table does not stand in
their way.

### 3.6 Slow plugins

`Open` and `Read` run their tool through kfm's job runner, with progress and Esc, never in a plain `$(...)`. The runner cannot do
that yet; archives K0 adds it, and the needs are these (most from the archives session):

* a tool whose output goes to a file and is read by `mapfile`: through the pipe 52 KB took 0.9 s;
* a private temporary folder that depends neither on a writable panel folder nor on `KFM_JAIL`, removed at the end;
* the tool's locale chosen by the plugin: the runner sets `LC_ALL=C`, in which `unzip` spoils Cyrillic names;
* no question on the terminal: ssh asks for a password on `/dev/tty`, over the screen. Until sftp's plan has a box for it: `BatchMode=yes`.

Until K0 is there, only the synchronous test plugin uses the contract.

## 4. A place as text

One line of text names a place, in the history and wherever else it is stored:

* a folder: its path as the panel has it, `/work`, `C:/work`, `//host/share`;
* a plugin's: `NAME:DATA`, `sftp:me@host:/srv`. NAME is `[a-z][a-z0-9]+`, two characters at least, so it is neither a path nor a drive.

`fv.fm._place N` gives it, `fv.fm._goPlace N TEXT [ENTRY]` goes there: a folder through `_go`, a plugin through `Open` and `Read`.
Bookmarks ([../bookmarks/PLAN.md](../bookmarks/PLAN.md)) keep a value that the class does not look into; with this text a bookmark can
be a plugin's place at no cost.

Rules for every plugin, each with a test in its own suite:

* **No secret in a place**: no password, no key; a connection's name or `user@host`.
* **A place is foreign data**: it comes from a file. It is never `eval`ed or expanded, and a host or a name that begins with `-` never
  reaches a tool as an option (`ssh -oProxyCommand=...`).
* **Going to a place changes nothing** there. A stored query is put into a line, never run.

## 5. The class `TRecentList`

Unit `kcl/trecentlist`; the name `THistory` is taken by fv.dialogs. It knows nothing of kfm and nothing of a screen. A record
is a **value** (compared byte for byte, one record per value), a **label** (what a list shows; empty: the value) and an **extra** (kfm:
the entry that had the focus).

| member (names provisional) | does |
|---|---|
| `Create FILE [readonly]` | nothing is read yet; FILE `''`: this session only |
| `Add VALUE [LABEL [EXTRA]]` | to the front, an older record of the value gone; appended to the file. No fork, but for the first one ever, which makes the file and its folder |
| `Count`, `Get INDEX` | 0 the newest |
| `Remove VALUE`, `Clear` | gone from memory and from the file |
| `Load` | reads the file; called by the first `Count` / `Get` |
| `Close` | compacts the file when this session has added to it |
| `Max` | records kept, 50; kfm's commands: 500 |

```bash
kk.uses trecentlist
TRecentList.new sql "$dir/sql"
sql.Add 'select * from t' '' ''
sql.Get 0; echo "$RESULT"
```

**The file is a log.** Its first line is `# kbool recent list 1`. A record is a LF, `VALUE TAB LABEL TAB EXTRA`, a LF: the first LF ends a line that
a full disk has cut, empty lines are skipped. `%`, TAB, LF, CR and a `#` at the beginning are written `%25 %09 %0A %0D %23`; the last
record of a value counts. Therefore:

* a record is in the file at once: a closed window or a kill does not lose it;
* two open kfm do not undo each other's records: both append. Each shows what the file held when it read it, plus its own;
* the start of kfm reads nothing and starts no process.

**900 bytes at most** (F11): a longer record loses its extra, then its label; still longer: it stays in memory for this session only. So a long SQL query is
not kept between sessions, also when the user has turned that on.

**A file that is not ours** (not empty, another first line) is never written: the list is for the session, the caller is told once. The same for a file
that cannot be read or written, and, as root, for one that root does not own (the rule of 25a).

**Compacting** at `Load` and at `Close`, when the file has more than 4 × `Max` records: read again, the newest `Max` written to a new file
beside it, renamed over it, mode kept; a symlink is written in place instead. `Remove` does the same at once, so that a deleted line is
really gone. Between the reading and the rename a record another kfm appends is lost; accepted, and written in the README.

A record without a value is skipped; more than three fields: the rest stays with it. The file is made with mode 600, its folder with 700.

## 6. The history in kfm

### 6.1 Which lists

| list | file | shown by |
|---|---|---|
| the places of a panel | beside the settings file: its name + `.places.a` and `.places.b` (`~/.config/kfm/settings.places.a`) | every list plugin and the files: one list, so from a database Alt+Down leads back to the folder |
| commands | none (FM-D19: a command may hold a password) | Alt+H, Alt+P / N; Tab from the places |
| a plugin's own | its choice, none by default | its panel |

**Each panel has its own places**, and Ctrl+U moves them with the folder. The files are not called left and right for that reason: the
settings say which panel uses which (`left.places=a`, `right.places=b`), `_swap` exchanges the two values and always saves then. The keys are
treated as `folder` is, not as `sort`: the end of the session re-reads the file, and a swap in another kfm must not pair this one's folders with the
wrong list. Both the same, or unknown: `a` and `b`.

Settings turned off (`KFM_SETTINGS=` empty, or headless without it): no files.

### 6.2 What is recorded

* **On leaving a place**, once the new one has opened: only then the focused entry and what was done there are known. A place that did
  not open leaves nothing.
* **At the first thing done there** as well, so that a closed window does not lose the folder somebody worked in (F14). A place where nothing was
  done yet is lost then.
* **At the end** of kfm the two places shown, before the settings are written.

Going to the place shown already, and Ctrl+R, record nothing. A folder that is gone at a re-read is not recorded.

**Thinning** (Total Commander does it as well). *Done* is: a mark set, a command run, a file opened by F3 / F4, a job of F5 to F8 that was
started; for the target panel of F5 / F6 too. A cancelled box is nothing done. The *way* is told by the two paths, however the user went (`cd ..` is `up`,
as Backspace): the new place lies below the old one: `down`; above: `up`; else, and at the start: `jump`. In a plugin: `Enter` is `down`, `Up`
is `up`, all else `jump`.

| something done | came | leaves | kept |
|---|---|---|---|
| yes | any | any | yes |
| no | any | by a jump | yes |
| no | down or jump | up | yes: the user went there to look |
| no | any | down | no: passed through |
| no | up | up | no: passed through |

`/work` → `src` → `lib` → `core`, then `cd /tmp`: only `core` is kept. With a file viewed in `src`: `src` and `core`.

**The first row** is the place shown just before, also when the table does not keep it: it is held in memory and goes at the next move.
Without this Alt+Down, Enter after `cd /work`, `src` would lead past `/work`.

Known: somebody who looks into fifty folders one after the other with Enter and Backspace fills the list with them.

### 6.3 The window

`TFmRecent`, a window with a list viewer, under the active panel's title, as wide as the panel, at least 38 cells (moved to the left where that does
not fit), at most 16 rows; it replaces `TFmHist`. The title shows the list's name and the text typed: `Places: kbo`. The search takes every typed
character, Space too (the list viewer would take it), ignores case and looks anywhere in the label. Long labels are cut in the middle; control characters are
shown as in the panels. Esc and Ctrl+C close it. An empty list: the window says `No places yet`.

* **Nothing is checked at the opening**: a look at a network drive or a host that does not answer would hold kfm. A place that is
  gone gives today's message, then the question whether to remove it from the list.
* **A plugin that is not there** (an older kfm, a unit that cannot be loaded): its rows stay, Enter says so.

## 7. The contract tried on the plugins to come

| | place | reads | history | what the contract does not give yet |
|---|---|---|---|---|
| archives | `arc:` + the archive's path and the folder in it; form to be fixed in K1 | once, then a filter | places | actions: K2–K7. A source without a path on the disk needs its own way through the copy (AR-D4) |
| sftp / ssh | `sftp:me@host:/srv` | each folder, slow | places | a connection kept open between two reads; a box for the password |
| mysql / postgres | `db:shop/public/orders` | names; no size, no date | places, `sql` | the rows of a table: a view plugin; column titles |
| command line | none | not a list | `commands` | the view; full-screen programs (`vim`, `top`) run on the whole screen as today, a terminal inside a panel is not planned |

## 8. Stages

As [../PLAN.md §11](../PLAN.md): one concern each, own tests, CI, a critic after the core ones.

| stage | content | lines | core |
|---|---|---|---|
| **S0** | the bug F4: `_swap` exchanges `_dir`; a test with two quick listings. Done apart from this plan, in the session that works on Ctrl+L | 5 | — |
| **H1** | `trecentlist`: the list, the log, compacting, foreign and broken files, two processes | 220 | yes |
| **H2** | fv.fm: recording, the way, done, thinning, the first row; `_place` / `_goPlace` are there from bookmarks B4; `left.places` | 200 | — |
| **H3** | fv.fm: `TFmRecent`, Alt+Down, Alt+H, Alt+P / N on the new class, the menu (F15), F1, README, `--help`, termcheck and live items | 250 | — |
| **P1** | fv.fm: `TFmPlugin`, the registry, loading; the state of §3.2; read, enter, up, title, swap, with a synchronous test plugin | 300 | yes |
| **P2** | fv.fm: the gate and its table; `_base` and its users; the re-read rule; `Source`; places of plugins in the history | 250 | yes |
| **K0** | archives' stage, with the needs of §3.6; ledger FM-N23 looked at first | — | yes |
| **P3** | fv.fm: `Open` and `Read` on the runner: progress, cancel, a failure after a good `Open` | 150 | yes |
| **H4** | later: Alt+Left / Alt+Right; the targets of F5 / F6 (needs a `THistory` that takes a `TRecentList`) | 150 | — |

Between P1 and P2 no plugin is in the registry, so nobody can get into a panel whose gate is not there yet.

**Order** (PL-D8, PL-D9): S0 now; 25a → 25b → bookmarks B4 → FM-N24 → H1 → H2 → H3 → P1 → P2 → K0 → P3 →
`tarchive` A0–A4 → archives K1–K8 → sftp → the others. The history comes first within the block: it needs nothing of the plugins,
and P2 records places of plugins in it.

**What changes in other plans**

* archives: §4.1 and §4.2 are P1 and P2 here; K1 becomes the archive plugin on them; K0 comes before P3.
* bookmarks (its revision 2 agrees): B4 stores `fv.fm._place N` and goes by `fv.fm._goPlace`; B4 comes first (right after 25b) and
  makes the two functions for folders, H2 uses them, P2 adds the plugins. One encoder for both files (§5). Both plans also need a
  file written beside and renamed, and room in the Command menu: the second takes it from the first. The shared writer has to serve
  two ways with a symlink: bookmarks follow it and rename over the real file, §5 here writes in place.
* 25a: its settings table gets the keys `left.places` and `right.places` in H2.

Tests that must fail on a mutant: every row of the thinning table; two processes that append 200 records each of 100 and of 900 bytes, and one
of 1500 that must not reach the file; a cut last line, then an append; a foreign file, byte for byte the same after `Add`, `Remove` and
`Close`; a value with TAB, LF, `%09`, a leading `#`, a byte that is not UTF-8, `$(...)`; `Remove`, then the bytes of the file; Ctrl+U, then a
restart; a swap in a second kfm before the first one ends; the start of kfm with no new fork and no file read; the speed rows of
FM-D20 unchanged.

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
* `/c/Work` and `/c/work` are two places, also where the folder folds case.
* Alt+F8 does nothing: mintty does not send it, Alt+H is there.

## 11. Critic's round 1 (2026-12-27, read only, Git-bash and Cygwin)

Verdict: the direction is sound, H1, P1 and P2 of revision 1 were not ready. Taken over: all S1 and S2 findings and the S3 ones. The main
changes: the second folder variable and today's bug behind it (F4), a path below `/dev/null` instead of `/dev/null` itself (F5), the 900 bytes
and the LF in front (F11), the first line that marks a file as ours, the place as an argument of `Read`, no re-reading of plugins
after foreign actions, the action table, the first row of the list, the record at the first thing done, H before P. Repeated by the supervisor: F4, F5,
F11. Revision 2 has not been before a critic. Not checked by anyone: ssh itself, view plugins, the log on MSYS2, Linux, macOS and FreeBSD.
