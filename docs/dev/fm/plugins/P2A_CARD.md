# P2a — the gate

Plan: [PLAN.md](PLAN.md) §3.4 (the table of actions), §3.3 (`Can`), facts F5, F17, F25. Where this card is more exact, the card counts.
Base: kcl eea369a (P1c, [P1C_CARD.md](P1C_CARD.md)). The card has been through a critic (2026-12-31: no S1, 2 S2, 10 S3, all taken over), who built it once for a trial: the design holds, and no way past the gate was found.

## Goal

In a panel that a plugin has, kfm's own code for view, edit, new file, new folder, delete, rename, count, copy, move and names on the command line never runs. The user is told why, by one box. Everything that only moves, marks, sorts, searches or goes somewhere works as in a folder.
Until now only `/dev/null/NAME` protects (052); it stays as the second protection. **The registry stays empty in the product**: for a user nothing changes, and a session without a plugin pays one test per event.

Not here: `Source` (P2b); places in the history, `Lists`, `Pick` (P2c); members that do an action (archives K2, K3, K5, K6).

## The table

`declare -gA __FV_FM_GATE`, one row for each thing an event can turn into, KEY → action word (PLAN §3.4) or `skip` (the plan's second list: no action):

| KEY | from | rows |
|---|---|---|
| `p:WORD` | what `_pAct` puts into `__fvm_a` | `enter into dbl` = enter; `up` = up; `sel0 sel1 inv space rclick` = mark; `reread swap dot` = list; `drive0 drive1 book places` = go; `stat` = count; `drop` = skip |
| `l:WORD` | what `_clRoute` puts into `__fvm_a` | `key paste clip cx old new list run` = line; `p t P T` = names; `drop bad` = skip |
| `c:CMD` | the commands of `_appEvent` and `_mcmd`; what follows the first `_` is cut off (`cmFmSet0`, `cmFmOpt`) | `cmFmView` view, `cmFmEdit` edit, `cmFmNew` new, `cmFmMkdir` mkdir, `cmFmDelete` delete, `cmFmCopy` copyout, `cmFmRenMov` moveout, `cmFmRename` rename, `cmFmStat` count, `cmFmNamesp cmFmNamest cmFmOtherp cmFmOthert` names, `cmFmSel0 cmFmSel1 cmFmSeli` mark, `cmFmSet0 cmFmSet1 cmFmRead0 cmFmRead1 cmFmSwap cmFmSearch` list, `cmFmDrive0 cmFmDrive1 cmFmPlaces cmFmBook` go, `cmFmHist` line, `cmMenu cmFmHelp cmFmAbout cmFmOpt cmFmUserMenu cmFmScreen` app; `cmFmMenuOff cmFmNext cmFmConf1` ... `cmFmConf5` skip; `cmQuit cmResizeApp cmPasteText` skip (never asked) |
| `a:KEY` | the keys `_appEvent` and `_qs` handle themselves | `kbTab` move, `kbCtrlC` line, `kbCtrlO` app, `kbCtrlS` list, `kbAlt` list (Alt + a letter or a digit). Never asked, they are here for the test |

The list viewer's own keys (Ins, the arrows, PgUp, PgDn, Home, End, the wheel) and the letters of a running quick search have no row: they mark, move or search and never reach the gate.

The words `move enter up mark list go line app skip` are always yes. All others are refusals in this stage.

## Functions

| function | does |
|---|---|
| **`fv.fm._can N WORD`** | rc 0: kfm's own code may do WORD in panel N. A folder's panel: always. A plugin's: the nine words above rc 0; `names`: rc 1, REPLY `its names are no files`; `view edit new mkdir delete rename count copyout moveout copyin movein`: `_plCall PO Can WORD PD`: rc not 0: rc 1 and REPLY = its RESULT, or `the plugin cannot do this` when that is empty; **rc 0: rc 1 all the same**, REPLY `kfm cannot do this in a plugin yet` (PLAN: a yes for an action that has no member is a refusal). Any other WORD, also the empty one (KEY has no row): rc 1, REPLY `kfm does not know this action`. No box. RESULT kept |
| **`fv.fm._gate N KEY`** | the first line: neither panel has a plugin: rc 0. WORD from the table, `''` when KEY has no row. `view` with the focus (after `_pull`) on `..`, a folder or a link to one (`_kind` d, `_ld` 1) becomes `enter` (PLAN §3.4). `_can N WORD`: rc 0. Else one box and rc 1: `Cannot PHRASE NAME: REASON`, PHRASE by the word: `view in`, `edit in`, `make a file in`, `make a folder in`, `delete in`, `rename in`, `count in`, `copy from`, `move from`, `insert names from`, for an unknown one `do this in` |

Who asks, each before it does anything (no name box, no `_did`, no `tjob.hold`, no look for an editor first):

| place | N |
|---|---|
| `_pAct`, one call before its last `case`, and one before the mouse branch (`dbl`, `rclick`): refused = the event cleared, rc 2 | the panel of the view |
| `_clRoute`, before its last `case`, when `__fvm_a` is not empty: refused = the event cleared **and `return 0`**, the `case` not entered | the active one; `P`, `T`: the other one |
| `_appEvent`, before the `case` over the commands, for `cmMenu` and `cmFm*`: refused = the event cleared **and the `case` not entered** (`fv.views.clearEvent` leaves `FV_EV_COMMAND` as it was: without this the box is shown and the action runs), then `_clShow` as ever. Not once more in `_mcmd`, which only `_appEvent` calls (the tests call it too: they then test no gate) | `cmFmSet0`, `cmFmRead1`, `cmFmDrive0` ...: the digit; `cmFmOtherp`, `cmFmOthert`: the other one; else the active one; no active one (a dialog is open): not asked, for the functions do nothing then |

**Asked again where one action turns into another**:

* `_space`: `_can N count` only where the count would start (the row has got the mark and its kind is `d`): no: the mark stays, no size, **no box**. A file, or a mark taken off: not asked.
* `_open`: nothing. The gate has let `view` through only as `enter`, and `_open` calls `_enter N 0` then.
* `_cpKey` (F5, F6; not Shift+F6), when the **other** panel is a plugin's: `_can OTHER copyin` (`movein` for F6), asked after the targets are found (nothing to copy: not asked) and **after the label is made**: `_can` answers in REPLY, which holds `_many`'s text until then. No, which is always in this stage: the line of the box is empty instead of `/dev/null/NAME`, and a row under it says `Not into NAME: REASON`. (Yes would offer `_place OTHER`: written now, one line, reached by a stub in the test.) An empty line and OK: nothing, as today. A real folder typed there is an ordinary copy.
* `_cpDlg LABEL DIR [TITLE [NOTE]]`: NOTE in the free row 4 of the box: a `TStaticText` 3 4 (w - 2) 5, its text through `_nm` to **w - 6** cells: a full row would be wrapped, and what follows is not visible.
* `_cpTo`: the first thing: `_plName TEXT`: rc 1, REPLY `kfm cannot copy or move into a plugin yet`. So `tst:x` is never a new file; `./tst:x` is one (where the system allows the name). `_plName` looks at the text as it came, before `\` is turned.
* F7, Shift+F4 and Shift+F6 in a folder's panel take a name `tst:x` as a name, as today.

`README.md`, "Internals": a short paragraph: a new key, command or menu item needs its row, else test 057 fails, and a plugin's panel refuses it.

## Tests

New `057_Gate.sh` (`058` when it takes longer than a minute on Git-bash).

**The table is complete.** The words that `_pAct` and `_clRoute` assign to `__fvm_a` (from `declare -f`, `sel1` and `drive0` as they stand there; an assignment of an expansion or of `''` is no word), the `cm...` words of `_appEvent`, `_mcmd` and of the menu (`_mlist`, `_mpanel`, `_mi`: made, not read: the list for both panels, at 80x25 and at 80x12), of the key bar, and the `kb...` words that `_appEvent` tests: each has a row; a class `[01]` is written out. And the other way: no row without its word; `cmFmMenuOff cmFmNext cmFmConf1` ... `cmFmConf5` are a fixed list in the test, looked for in the whole file. The whole table is compared with a copy written out in the test. A mutant with a new key without a row has to fail here.

**Every row does what it says.** A list in the test gives each KEY its steps (a real key or a click for `p:`, `l:`, the key bar's key **and** the command for `c:`; `fm_steplib.sh` gets a step `cmd CMD`, which answers an event `evCommand`: `_mcmd` called by a step goes round the gate; `l:paste` needs `FV_EV_INFO`, `l:bad` `FV_KEY_SEQ`, `l:clip` `FV_CLIPBOARD`; `p:drive0`, `p:drive1` on the Windows runtimes only); a KEY without steps fails. Every KEY is run with the plugin in the active panel; those that name the other one (`P T`, `cmFmOther..`, `cmFmSet1`, `cmFmRead1`, `cmFmDrive1`) and F5, F6 also with it in the other. Its entries are named like real files of the base folder. Twice: `Can` always no (with a reason), `Can` **always yes**. To save time several rows go into one run, with a snapshot between them; the box is caught by `MSG0`. `_gate` is wrapped and its arguments logged: `0 p:rclick`, `1 c:cmFmSet1` and so on are compared for every KEY. Wanted, after each **refused** word:

* the fixture tree byte for byte the same; `D[N]`, the rows and the marks of the plugin's panel the same;
* **nothing was started**: counters on `_exec`, `_shell`, `fv.fm.jobNew`, `tjob.add`, `tjob.hold`, `_mkd`, `_input`, `_confirm`, `_cpDlg`, `_count`, `_lgView`; for `names` the command line is unchanged;
* the box, by its whole text, once;
* `Can` was asked with the word and the place, once (the log of the test's plugin); for `names` never.

For the words that are always yes: no box of the gate, and `Can` not asked, but by Space on a folder (`count`).

And:

* F3 on a folder of the plugin and on `..`: `Enter` is asked / nothing; no box, no `Can`.
* Space on a folder: marked, no size, no box; Space on a file and one that takes a mark off: no `Can`; `*`, `+`, `-`, Ins, a right click mark.
* F5 and F6 from files with a plugin in the other panel: the box with an empty line and the row under it on the screen; Enter: nothing; a real folder typed: copied, moved there; `tst:x` typed: the box `Cannot copy to tst:x: ...`, no file of that name anywhere; `./tst:x` with one file: a file of that name (where the system allows it); `nope:x`: as today. The label is `Copy zq_other to:` as ever. A reason of one word of 100 characters ends in `…` on the screen; a reason with a LF: one row.
* F5 with `_can` stubbed to yes: the line holds `tst:x`.
* The row `p:rclick` taken out by hand: a right click marks nothing and brings the box.
* An unknown word: `fv.fm._gate 0 c:cmFmNoSuch` rc 1 and the box; the same in a folder's panel beside a plugin: rc 0.
* The first line: without a plugin neither the table nor `_can` is looked at (counter), `_pull` not called.
* After Ctrl+U the gate stands with the panel the plugin came to.
* `Can` with an error of bash's own (`$(( 08 ))`, called by `_plCall` in the main shell: only that rc 1 with a text is a refusal, by a knob): the box has that text.

**052 becomes the run without the gate**: `fv.fm._gate` is stubbed to rc 0 and `_can` to rc 0 for `count`; everything else in it stays, but the target of F5 and F6 into the plugin's panel: the box offers nothing now, so `/dev/null/tst` is typed, **only when `mode` is `plug`**; the control on files takes what the box offers. It is the proof that the second protection still holds alone. Say in the report which lines changed.
`fm_tstplug.sh`: `Can` as a member, logged as `CanK ACTION PLACE`, knobs `T_CAN_RC` (1) and `T_CAN` (`the plugin cannot do this`; 053 pins this default).
051, 053 to 056: unchanged, or say why not. 028 (the menu) and 004 (the keys) unchanged.

Mutants, each killed by a named test: each `_gate` call left out, one by one; a row of a refused word given `list`; the event refused but the `case` entered, in `_appEvent` and in `_clRoute`; `_can` asked before the label; a row left out; the unknown word let through; `Can`'s yes let through; `view` not turned into `enter`, turned for a file; `_space` counting; `_space` with a box; N of `P` / `T`, of `cmFmOther..`, of `cmFmSet1` the active one; the gate asked after `_input`; `_cpTo` without `_plName`, after `\`; the line of the box `/dev/null/tst`; the note missing; the first line of `_gate` without the second panel.

## Rules

As in [P1C_CARD.md](P1C_CARD.md), "Rules". No bare `timeout` in a test (`$KT_TIMEOUT`, may be empty), no GNU-only option (`stat -c`, `sed -i`, `readlink -f`): the tests run on macOS and FreeBSD. In the unit write `a|b)` in a `case`, not `a | b)`: 001's scan for forks takes ` | ` for a pipe.
Times: median of 5 on Git-bash before and after, without a plugin: Down, Ins, a letter typed, F3 on a file (to the start of the pager), the start. More than 1 ms on a key: say where it goes. No fork is added.

## Done when

1. The new tests, 001, 004, 005, 012, 014, 016, 018, 028, 037, 044 and 051 to 056 are green on Git-bash, one at a time; the new ones, 001, 052 on Cygwin; the copy and move tests of `fv.fm/tests/fileops` that open the box (find them by `_cpDlg`, `kbF5`, `kbF6`); counts. ShellCheck (the CI's lists, on the changed files); `kcl/tests` lints 002, 016, 017.
2. The mutants are killed, a table with their tests.
3. The times.
4. A report: changes with line numbers, counts, mutants, times, deviations with reasons, unclear points.
