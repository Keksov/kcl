# P1c — moving about inside a plugin, and going to its places

Plan: [PLAN.md](PLAN.md) §3.2, §3.3, §4, facts F21, F22, F28. Where this card is more exact, the card counts.
Base: kcl e5ce19e (P1b, [P1B_CARD.md](P1B_CARD.md), with what its critic changed). The card has been through a critic (2026-12-30: no S1, 2 S2, 8 S3, all taken over), who built it once for a trial: the design holds.

## Goal

In a panel that a plugin has, Enter, `..`, Backspace, Ctrl+PgUp, Ctrl+PgDn and Ctrl+R do what the plugin says; a place written as text, `NAME:DATA`, can be gone to: by `fv.fm._goPlace` (Ctrl+D and the window of places use it) and by a typed `cd NAME:DATA`.
**The registry stays empty in the product**: for a user nothing changes. The tests' plugin (`fm_tstplug.sh`) gets the members it lacks.

Not here: the gate, `Can`, `Source` (P2a, P2b); places of plugins in the history and the name Ctrl+D proposes, `Lists`, `Pick` (P2c). `_rcLeft` still gets the plugin's name as its fourth argument, so nothing is recorded.

## What changes

| function | change |
|---|---|
| **new `fv.fm._plGo N PLACE [ENTRY]`** | panel N, a plugin's, shows another PLACE of **the object it has**: `_plLine PLACE` (no: a box, `Cannot read NAME: its place is not one line of text`), then `_plShow N PO PLACE BASE[N] ENTRY`. rc 1: the box `Cannot read NAME:PLACE: REASON`; rc 2 (Esc): none. In both the panel stays as it was and **nothing is closed**. rc 0: `_rcLeft` with the plugin's name, as `_plOpen` does |
| `_plShow N OBJECT PLACE BASE [ENTRY [fresh]]` | the word `fresh`: `Read` gets it as its third argument, and the marks, the focus and the top row are kept as `_refresh` keeps them: the marks by name on what is still shown, the focus on its name (gone: the same row, clamped), the top row at the same distance. The focused name is taken after `_pull` and before the arrays are emptied. No `_center`. Without the word: as today |
| **new `fv.fm._plFresh N`** | Ctrl+R in a plugin's panel: `_plShow N PO PD BASE '' fresh`; rc 1: the box; rc 1 and 2: rows, marks, focus as they were. The place is the same, so `_rcLeft` is not called, `RCD`, `RCW` stay |
| **new `fv.fm._again N`** | what the *user* asks for: `_plFresh N` when `PL[N]`, else `_reread N`. Called by `_pAct` (`reread`) and by `_mcmd` (`cmFmRead0`, `cmFmRead1`: also for the panel that is not active). **`_reread` itself stays as it is**: a command, F5 to F8 and the end of a job call it, and none of them reads a plugin (PLAN §3.3) |
| `_enter N IN` | `PL[N]` set, after `_pull` and the test for no row, **before** `_det` and every test of a kind or a mode: `..` as today (IN 1: `_up`, IN 0: nothing); any other entry: `_plCall PO Enter PD NAME`, NAME from `_name`, not from `_dn`. rc 0: `_plGo N RESULT` (an empty `RESULT` is the empty place). rc 1 without a RESULT: nothing, no box. rc 1 **with** one (an error of bash's own, which `_plDo` reports so): the box `Cannot enter ENTRY: RESULT`. rc 2: nothing. Never `_exec`, `_cmAdd`, `_epath`, `_go`. The kind does not count: a file can be entered (a table), a folder may refuse |
| `_up N` | `PL[N]` set: `_plCall PO Up PD`. rc 0: `_plGo N RESULT REPLY`; rc 1: `_leave N REPLY` (the entry to focus in the base folder), before it, when there is a RESULT, the box `Cannot go up: RESULT`; rc 2: nothing. Take `RESULT` and `REPLY` before anything else runs |
| `_open` | nothing: F3 on a folder calls `_enter N 0` already. A test |
| **new `fv.fm._plName TEXT`** | rc 0 and REPLY = NAME when TEXT begins with `NAME:` and NAME is in the registry (`PLC`): the part before the first `:`, looked at by `_nameOk` **before** it becomes a subscript. Else rc 1, REPLY as it was |
| `_goPlace N TEXT [ENTRY]` | **first** `_plName` on the text as it came, before `\` is turned (F22). A plugin's: DATA is what follows the first `:`. Not one line of text: the box `Cannot go to NAME: its place is not one line of text`, REPLY `text`, rc 1, nothing loaded. The panel shows this very place: ENTRY gets the focus, nothing is read, rc 0. Else, the panel is this plugin's and `Has DATA` is rc 0: `_plGo N DATA ENTRY`. Else `_plOpen N NAME DATA ENTRY`. A failure of either, also Esc: REPLY `plugin`, rc 1, no box of its own (they have shown theirs). `NAME:` that is not in the registry: as today, `text` |
| `_cdw N TEXT` | the one word, quotes removed and the words split as today: when `_plName` takes it, REPLY = the word **as it is** (before `\` is turned, before `CDPATH`, before `_abs`). `~`, `$`, a pattern, an operator make it a command as for any `cd`: quotes help (`cd 'tst:a*'`). `cd ./tst:x` is the folder; `cd -- tst:x` is the plugin |
| `_run` | `_cdw`'s REPLY goes into a local first (`_plName` answers in REPLY too); empty: nothing; `_plName` takes it: `_goPlace N` with that text, else `_go`. An answer of `_cdw` for a folder is a full path, which `_plName` never takes (`_nameOk` wants two letters: no drive) |
| `_recents`, `_books` | nothing: they call `_goPlace`. In `_recents` only `gone` asks for the row's removal: a test that `plugin` does not |

`Has` is asked only of the object of panel N, never of the other panel's (PLAN: two panels, two objects).
`_swap` needs nothing: a test that Enter, Backspace and Ctrl+R after Ctrl+U go to the object that came along.
`OLD[N]` is the base folder's own: inside one object the base stays, and `cd -` leads to the folder of before the plugin only when `Open` gave another base; else to where it would have led from that folder. `cd .` is the way to the base folder.
Known: when no place of a plugin can be read any more, `..` and Ctrl+R show the box each time and the panel stays; the way out is `cd .`, Alt+Down, Ctrl+D or a drive.
A `RESULT` or `REPLY` of a member goes through no other function before it is kept in a local.

The comments above `_enter`, `_up`, `_reread`, `_goPlace`, `_cdw`, `_run` and the words "(P1c)" in the file follow the change.

## Tests

`fm_tstplug.sh`: `Has`, `Enter`, `Up` as members of `TTstPlugin`, in the log as the others, with knobs. Their defaults make a small tree: `Enter x zq_dir` is `x/zq_dir`; any other entry rc 1; `Up x/zq_dir` is `x` with REPLY `zq_dir`; `Up x` is rc 1 with REPLY `zq_notes`. `Read` notes the word `fresh` in the log only when it is there, so the logs of 053 and 054 stay.
A second name `two` in the registry of the test, the same class.

New `055_PluginGo.sh` (`056` when it takes longer than a minute on Git-bash). The log of calls is compared as a whole:

* Enter on `zq_dir`, again a level lower, Backspace twice, Ctrl+PgUp, Enter on `..`, a double click, Ctrl+PgDn on `zq_dir` and on `..` (nothing), F3 on `zq_dir`: the calls, `PD`, the title on the screen, the focus (`zq_dir` after the way up), the same object, `Close` never.
* Enter on `zq_run.sh` (executable, named like a real one of the base) and on `zq_notes`: `Enter` is asked, nothing else: no box, no command in the history, counters on `_exec` and `_shell` 0. `T_ENTER` says yes for the file: it is entered.
* An entry with a LF, one with a control character: `Enter` gets the real name.
* An error of bash's own in `Enter` and in `Up` (`T_ENTER`, `T_UP` answer rc 1 and a text, as `_plDo` does; the error itself is 053's): the box; after `Up` the panel is in the base folder.
* `Read` fails always, two levels deep: `..` and Ctrl+R show the box; `cd .` leads to the base, `Close` once. `cd -` with a base of `Open`'s own, and without one.
* `Up` rc 1: out to the base, focus on the entry of REPLY, `Close` once after the folder is read; the base gone: the climb.
* `Enter` and `Up` that answer a place with a LF; `Read` after them with rc 1 (with and without a reason), rc 2, a refused listing, a `Title` that fails: everything of the panel as before (`all`, `same_all`), the box or none, no `Close`, and Backspace works afterwards.
* Ctrl+R: `Read x fresh`; the marks on names that are still there, one gone; the focus by name, gone: the row clamped; the top row in a long list; sort by size keeps; a failure and Esc: as before. Ctrl+R in a folder's panel: `_reread`, no plugin called. The menu's Read again for the other panel, a plugin's.
* After a command, F7 in the other panel: no `Read` (051 has it with a hand-made state; here with a live object).
* `_goPlace`: the table of its row above, each with the word in REPLY: this very place with ENTRY and without; `Has` yes; `Has` no (a new object, the old one closed after); the other name `two`; from files; a failed `Open`, a failed `Read` after `Has`, Esc; a TEXT with a LF, with `\` inside (kept, on Windows too), with a second `:`; `nope:x`, `T:x`, `t:x`, `:x`, `a]b:x`, `$(touch F):x` (rc 1 `text`, F does not exist).
* `cd tst:x`, `cd 'tst:a b'`, `cd "tst:a\b"`, `cd -- tst:x`, with a folder `tst:x` in an entry of `CDPATH` (where the system allows the name); `cd ./tst:x` (a folder of this name where the system allows one) ; `cd tst:x y`, `cd tst:$HOME` run as commands (a counter on `_exec` that runs nothing: bash's own message would be in the test's stderr); the line is in the history of commands as typed.
* The window of places with a row `tst:x` put into the list by hand: Enter goes there; with `T_OPEN_RC=1` the row is not asked about and stays.
* Ctrl+U, then Enter and Ctrl+R in the panel it went to; both panels with one plugin: each its own object.
* A job (`Job`, 0.6 s) in the `Read` of an Enter and of a Ctrl+R: the box gone, the keys back.
* The history of places after all this: no `tst:`.

What the change breaks, with `PO` a name without an object there. 051: Backspace, Ctrl+PgUp and Enter on `..` leave for the base folder; Ctrl+R shows the box and the panel stays; Ctrl+PgDn stays as it is. 052: the three pairs `Enter on a program`, `Enter on a folder`, `Ctrl+PgDn on a folder`: on the plugin's panel nothing happens now, no box (`-z $Q`), the tree and the folder as before; all else in 052 stays. 053: the line of `_plCall`'s table for `Up`, when `Up` answers an entry by default. Say which lines changed.

Mutants, each killed by a named test: `_enter` without the branch; NAME from `_fnm`; the box of `Enter` and of `Up` left out; `_up` leaving at once, or without ENTRY, or `_leave` without REPLY; `_plGo` closing on a failure, without `_plLine`, with a box for rc 2; `_plShow` without the word to `Read`, emptying the marks at `fresh`, focus 0 at `fresh`, centred at `fresh`; `_again` calling `_reread`; `_reread` reading a plugin; the menu calling `_reread`; `_goPlace` with `\` turned first, `Has` not asked, `Has` asked of another plugin's object, reading when it is shown already, REPLY not `plugin`, `gone` for a failure; `_plName` without `_nameOk`; `_cdw` testing after `\`, after `CDPATH`; `_run` calling `_go` with it, or `_goPlace` with the NAME alone; `_rcLeft` without the name.

## Rules

As in [P1B_CARD.md](P1B_CARD.md), "Rules". Times: median of 5 on Git-bash before and after, for Enter and Backspace in a folder, `cd /path` typed, Ctrl+R; more than 2 ms: say where it goes. No fork is added on any of them.

## Done when

1. The new tests, 001, 011, 012, 016, 028, 043, 044, 046, 047, 048, 050 to 054 are green on Git-bash, one at a time; the new ones, 001, 051, 053 on Cygwin; counts. ShellCheck (the CI's lists, on the changed files); `kcl/tests` lints 002, 016, 017.
2. The mutants are killed, a table with their tests.
3. The times.
4. A report: changes with line numbers, counts, mutants, times, deviations with reasons, unclear points.
