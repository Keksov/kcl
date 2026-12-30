# P1b — the class, the registry, the order of a change

Plan: [PLAN.md](PLAN.md) §3.2, §3.3, §3.5, §4, facts F14, F16, F20, F26, F27. Where this card is more exact, the card counts.
Base: kcl 375e550 (P1a, [P1A_CARD.md](P1A_CARD.md)). The card has been through a critic (2026-12-30: 1 S1, 6 S2, 6 S3, all taken over), who built it once for a trial: the design holds.

## Goal

A panel can be given to a plugin and taken back, by functions; every failure on the way leaves the panel as it was, and nothing open behind.
**The registry is empty in the product**: no key, no menu item, no text leads to a plugin yet, so for a user nothing changes. The tests bring a plugin of their own, a synchronous one.

Not here: `Enter`, `Up`, `Has`, Ctrl+R and `fresh`, `_goPlace`, `cd NAME:...` (P1c); the gate, `Can`, `Source` (P2a, P2b); places in the history, `Lists`, `Pick` (P2c). The box of a job comes already now (`fv.fm.jobNew` sets `tjob.onWait`); P3 has its texts, progress and Esc.

## The class `TFmPlugin`

No view; a class of kklass without properties of its own. All members of §3.3 with these defaults (a reason always by `kk._return TEXT; return 1`, F26), each `nofields`; `Open Has Enter Up Read Title Source Can` are `func`, `Lists Pick Close Job` are `proc`:

| member | default |
|---|---|
| `Open DATA` | rc 0, `RESULT` = DATA, `REPLY` empty |
| `Has PLACE`, `Enter PLACE NAME`, `Up PLACE` | rc 1, `RESULT` and `REPLY` empty |
| `Read PLACE PREFIX [fresh]` | rc 1, a reason |
| `Title PLACE` | `RESULT` = PLACE |
| `Source` | `RESULT` empty |
| `Can ACTION PLACE` | rc 1, a reason |
| `Lists ARRAY` | ARRAY emptied |
| `Pick LIST VALUE`, `Close` | nothing |
| `Job [TITLE]` | `fv.fm.jobNew TITLE`; rc 1 when a job is open. The plugin itself ends the job with `tjob.end` |

The contract of each member stands in the comment above the class, short; the plan stays the place for the reasons. `001_Contract.sh` pins the classes by name: `TFmPlugin` goes into its two lists; it is **not** in `kk.lazy --eager`.

## The functions

| function | does |
|---|---|
| `__FV_FM_PLU[NAME]`, `__FV_FM_PLC[NAME]` | the registry: the unit and the class. Empty in the product. NAME is `[a-z][a-z0-9]+` |
| `__FV_FM_PLO[OBJECT]` | the open objects: OBJECT to NAME. An object is in it from a good `Open` to its `Close`; what is not in it is never closed |
| `fv.fm._plCall OBJECT MEMBER ARG...` | the only way kfm calls a member: `RESULT` and `REPLY` emptied before, IFS as at the start, stdout and stderr to `/dev/null`, `kk._return` silent. The member's status, `RESULT` and `REPLY` come back; the caller's `set -e` does not end kfm on a member's 1. Any status but 0 and 2 is taken as 1. `local -` (a member's `set -f` stays its own); stdin from `/dev/null` (a tool without a job would eat keys; kfm reads and draws by descriptors of its own). **When no job was open before the call, it ends what the member has left**: `fv.fm.jobEnd`, then `fv.fm._jbox0` (after the plugin's own `tjob.end` the box is still on the desktop and takes the keys, and `jobEnd` returns early); the member's status, `RESULT` and `REPLY` are kept over it |
| `fv.fm._plLoad NAME` | the class is there, or `kk.uses UNIT` brings it, its output off the screen (F16; `_books` shows the way). rc 1: a box, `Cannot load the plugin NAME (UNIT)`; also when the unit loads and has no such class |
| `fv.fm._plOpen N NAME DATA [ENTRY]` | steps 1 to 4 of §3.3, for a new object: below. rc 0; 1 (a box said why); 2 (the user's Esc, no box) |
| `fv.fm._plShow N OBJECT PLACE BASE [ENTRY]` | steps 2 and 3 for an open object: `Read`, the look at the entries, `Title`, then the panel is taken over. It closes nothing: P1c uses it inside one object. rc 1 and the reason in `REPLY`, 2 = Esc |
| `fv.fm._plBad PREFIX` | rc 0 and the reason in `REPLY`: the listing is refused |
| `fv.fm._plClose OBJECT` | `Close`, out of `PLO`, deleted. An OBJECT not in `PLO`: nothing. Keeps the caller's `RESULT` and `REPLY` |

**`_plOpen`**

0. Asked before anything changes: the old object, the old plugin's name, the place, the entry (`_rcAt`) and `_base`.
1. `_plLoad`; a new object, `fv.views._newReserved '' "fmplug$K" CLASS`, K a counter that only grows, never made from N (two objects of one panel are alive between the steps, Ctrl+U moves objects, and a name used twice silently takes the first one's place). It fails: the box `Cannot open ...`, nothing in `PLO`. Then `Open DATA`. rc not 0, or a place with a LF or another control character: the object is deleted **without** `Close` in the first case, with it in the second, and the box says `Cannot open NAME:DATA: its place is not one line of text`.
   The place = `RESULT`, or DATA when that is empty. The base = `REPLY` when it is a full path (`_isAbs`) of a folder that is there, through `_abs`; else `_base N` of before.
2. `_plShow`. Not 0: `_plClose` of the new object; the panel, its rows, marks, focus and its old object as they were; one box, `Cannot read NAME:PLACE: REASON` (step 1: `Cannot open NAME:DATA: REASON`); an empty reason is `no reason given`; rc 2 has no box, a 2 of `Title` neither.
3. Taken over (`_plShow`), then the history as `_go` has it: the place left, the entry and the old plugin's name are asked before, `_rcLeft N OLD ENTRY OLDPLUGIN` afterwards when the place is another. So a **folder** that is left for a plugin is recorded as a jump, a plugin's place is not (P2c).
4. `_plClose` of the old object, when the panel had one.

**`_plShow`**: `Read` gets a prefix of kfm's own (`__FMPL`), whose arrays are emptied before and unset after, on each way out. Taken over, all together and only after a good `Title`:

* the arrays `name kind size mtime mode ld`; `..` added last (`_kind` d, the rest empty) and `UP[N]` its index; `ord dn mk fsz fdt fnm dsz` and the marks emptied. (The panel read again in the same place keeps its marks: P1c.)
* `PL PO PD PT BASE`, `D[N]` and `__FMFV_N_dir` = `/dev/null/NAME`; `LZ` 0, `LZK` '', `LZS` 0, `LNG` 1, `INC` 0, `FOLD` 0, `KK` ''.
* `OLD[N]` = the `_base` of before when the new base is another folder, as `_read` does.
* `FOC`, `TOP`, then `_view N ENTRY`, `_center`, `_push`, as `_load`.

An empty title becomes `NAME:PLACE`.

**`_plBad`**, over the whole listing, without a loop over the entries (20000 of them: 250 ms at most on Git-bash, measured): `name kind size mtime mode` have the same count and no holes; `ld` may be shorter or have holes, has no index from the count on (that is `..`), its values are empty, 1 or 2, and not empty only where the kind is `l`;
a name is not empty, not `.`, not `..`, has no `/`; a kind is `f d l o`; a size is empty or decimal digits, 18 at most, no leading 0 beside `0` itself; a time the same, with one `-` in front allowed (files from before 1970; `tarchive` answers `-5`); a mode is empty or 1 to 6 octal digits.
In `LC_ALL=C`, unless that is readonly. A `/` inside an element: the elements joined with `IFS=''` hold one. The other rules: joined with `/`, tested with `[[ == ]]`. **No `${x//...}` over the joined text**: with a class like `[!/]` it takes 33 s for 20000 names. Digits are written out, `[0123456789]`. The indexes: `${!a[*]}` of the five arrays are the same text, and its last number is the count less 1. The reason names the first kind of fault, never a name: `an entry has no name`, `an entry's name has a /`, ...

**The way out**: `_load` is the one way from a plugin to a folder (`_go`, `_leave`, `_climb` use it). It asks `PO[N]` before `_read` and closes that object after `_push`. A failed `_read` closes nothing.

**The end of kfm**: every object still in `PLO` is closed after `_rcEnd` and `_cfgEnd`, before the application is deleted; `PLO` is empty then. The registry stays (it is no state of a session).

`_swap` needs nothing new (`PO` is exchanged since P1a; `PLO` knows no panels).

## Tests

`fv.fm/tests/fm_tstplug.sh`: the test plugin `TTstPlugin`, a unit of its own beginning with `kk.unit fm_tstplug` and `kk.uses kklass_pascal`, **without** `fv.fm`: a mutant's copy is loaded from another folder, `kk.uses` would refuse it, and every mutant would die for the wrong reason. The registry's UNIT may be a path: the test sets `PLU[tst]` to the file's full path. **Before the mutants one run with an unchanged copy by `FM_UNIT_FILE` has to be green.** It writes every call (`Open x`, `Read x`, `Close`) with its object into a log; knobs say which member fails, with which rc and reason, what `Open` answers as place and base, and which entries `Read` gives. Its entries are named like real files of the base folder.
`fm_pluglib.sh`'s `plug` stays as it is (`PO` is then a name that is not in `PLO`: leaving it must call nothing).

New `053_Plugin.sh` (`054` when it takes longer than a minute on Git-bash). For each case the log of the calls is compared as a whole, and `PLO`:

* A good `_plOpen` from files: the rows, the title, the base from `Open` and without one, a base that is no folder; the place of `Open` (full form) in `PD`; ENTRY; `OLD`; the folder left is in the history, `tst:x` nowhere. The calls: `Open`, `Read`, `Title`.
* Each failure, from files **and** from an open plugin, everything of the panel compared before and after (P1a's `dump`, the names, sizes and marks): the unit is not there; the unit has no such class; `Open` 1 with a reason, 1 without, 2; a place with a LF; a good `Open` with a bad `Read` 1 and 2; a listing refused; `Title` 1. After each: how often `Close` ran (never after a failed `Open`, else once, on the new object), the box and its text, or none.
* `_plCall` called by the test itself with `RESULT=old REPLY=old` before: a member that fails with a reason, one without, and a good one that sets neither: never `old`. (Set before `_plOpen` they test nothing: making the object overwrites them.)
* A plugin in place of another: the order in the log is `Open Read Title` of the new one, then `Close` of the old one.
* Out: `cd`, `_goPlace`, `_leave`, `_leave` with the base gone (the climb): `Close` once, after the folder's read; a `cd` to a folder that cannot be read: none.
* Both panels, Ctrl+U, then one is left: its own object is closed, not the other's.
* The end of kfm: `Close` of each, once, after the settings and the history are written; the plugin's `Close` copies both files. Plugins in both panels: the copy of the settings holds both base folders. A plugin in the left panel only: the copy of `.places.b` holds the right panel's folder. Two sessions in one shell: `PLO` empty between them.
* `_plBad`: a table, a row for each rule with a listing that breaks only this one, at the first, a middle and the last entry; and listings that are right: no entry at all, one, names with blanks, LF, `*`, a leading `-`, bytes that are not UTF-8, unknown sizes, times and modes. `-5` is right as a time, refused as a size; `-`, `--5`, `5-` and `-05` are refused.
* An entry with an unknown size, time and mode: sort by size and by time, marked, in the brief and the full list: nothing on stderr.
* A member that prints on stdout and stderr: nothing on the screen or in the test's stderr. A member that changes IFS (`IFS=:`) or sets `set -f`: kfm goes on, `$-` as before. A member that reads its stdin gets nothing, and the keys still come to kfm.
* `Job`, with the application live: from `Read`, a tool that takes 0.6 s, `tjob.run`, `tjob.end`. After the read no job is open, no folder is left, `JB[dlg]` is empty, no view `*fmjob*` is in `__FV_VW_LIVE`, and a Down key moves the focus; the same for a member that does not end its job. A second `Job` in an open one: rc 1. The step after `_plOpen` is `wait`: the box takes the steps that follow.
* Without a plugin: no call into `_pl...` but the one test in `_load` (a counter on `_plClose`).

Mutants, each killed by a named test: `Close` after a failed `Open`; none after a bad `Read`, a refused listing, a bad `Title`; the old object closed before the new one's `Read`; `_load` closing before `_read`, or not at all, or after a failed one; the end without closing, before `_cfgEnd`, or before `_rcEnd`; `PLO` not emptied of the closed one; the panel taken over before `Title`; `_plCall` without emptying `RESULT`, `REPLY`, without its own IFS, `local -`, each of the three redirections, without `jobEnd`, without `_jbox0`; rc 2 with a box; the base of `Open` not looked at; `OLD` not set; `_rcLeft` not called; each rule of `_plBad` left out, one by one; one of `LZ LZK LZS LNG INC FOLD KK` not set (set them to other values before).

## Rules

As in [P1A_CARD.md](P1A_CARD.md), "Rules": touch only `fv.fm/fv.fm.sh`, `fv.fm/README.md` ("Internals", a short paragraph) and `fv.fm/tests/`. And, since 2026-12-30: **one test file at a time, nothing parallel**; the free commit read before a batch (below 8 GB: wait, 10 minutes at most, else leave it out and say so); a result with a failed fork does not count; every wait has a time limit.
Cygwin from Git-bash: a script file as the argument of `bash.exe`, not `-lc '...'`, whose paths get lost.

## Done when

1. The new tests, 001, 005, 016, 030, 038, 043, 046, 047, 048, 050, 051, 052 are green on Git-bash; the new ones, 001, 046, 051 on Cygwin; counts. ShellCheck (the CI's lists, on the changed files); `kcl/tests` lints 002, 016, 017.
2. The mutants are killed, a table with their tests.
3. Times on Git-bash, median of 5, before (`git show 375e550:fv.fm/fv.fm.sh`) and after: the start from an image and the load without one, Enter and Backspace, Ins; `_plBad` over 20000 entries. More than 2 ms on a key: say where it goes. For the start from an image give both medians and the spread (single runs differ by 50 to 150 ms); the load without an image grows by about 50 ms, the class.
4. A report: changes with line numbers, counts, mutants, times, deviations with reasons, unclear points.
