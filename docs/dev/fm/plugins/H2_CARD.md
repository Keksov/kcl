# H2 — kfm records its places

Plan: [PLAN.md](PLAN.md) §4 (a place as text, `_goPlace`), §6.1 (the lists), §6.2 (what is recorded, thinning, the rows). Where this card is more exact, the card counts.
Base: kcl e7843eb (fv.fm.sh of 9733 lines). The list itself is `kcl/trecentlist` (stage H1, its README): do not change it.

## Goal

Each panel keeps the places it has shown, in memory and in a file beside the settings. **Nothing is shown yet**: the window, Alt+Down, the menu and F1 are stage H3, which calls
what this stage makes: `fv.fm._rcRows N ARRAY` and `fv.fm._goPlace N TEXT ENTRY`.

## The state (names fixed; one block beside `__FV_FM_BK`, reset in `_main` with its neighbours)

| variable | what |
|---|---|
| `__FV_FM_RCK[N]` | the letter of the list panel N uses, `a` or `b` |
| `__FV_FM_KP[N]` | the letters the settings file holds, beside `KF`; reset where `KF` is |
| `__FV_FM_RCO[a\|b]` (assoc) | the `TRecentList` of that letter; `''`: not made yet; `-`: it could not be made, not tried again |
| `__FV_FM_RCW[N]` | how panel N came to its place: `down`, `up`, `jump` (at the start) |
| `__FV_FM_RCD[N]` | 1: something was done there |
| `__FV_FM_RCP[N]`, `__FV_FM_RCE[N]` | the place shown just before, and the entry that had the focus there; `''`: none |

`_swap` exchanges `RCK RCW RCD RCP RCE` with the other settings of a panel (its second loop) and **always** saves (`_cfgSave`), not only when a setting differs.

## The functions (a section "places" after "bookmarks")

`trecentlist` is added to the `kk.uses` line at the top of the unit. Every function that calls an object has `local RESULT='' REPLY='' IFS=$' \t\n' __kk_return_silent=1` (as `_books`; callers keep
values in REPLY and RESULT, and kfm may run in a subshell, where a kklass method prints its RESULT) and sends the call's output to /dev/null.

* **`fv.fm._rcObj N`** — REPLY = the object of panel N's list, made at the first need by `fv.views._newReserved '' fmplaces<letter> TRecentList FILE [readonly]` (as `_books` does it); FILE = `fv.fm._beside .places.<letter>`,
  `readonly` when `CFGRO` is set. rc 1: no session (`__FV_FM_APP` is empty: tests call `_go` without one), or it cannot be made.
* **`fv.fm._rcAdd N TEXT ENTRY`** — `Add TEXT '' ENTRY` to panel N's list. Its rc is not looked at: what keeps a list from its file is told by H3's window (`reason`), never while the user moves about.
* **`fv.fm._rcAt N`** — `_pull`, then REPLY = the name in the focused row (`_dn`, as `_refresh` takes it), `''` for `..` and for no row.
* **`fv.fm._did N`** — the first thing done in the place panel N shows: nothing when `RCD[N]` is 1 already, without a session, or when the folder could not be listed (`INC[N]` = 2); else `RCD[N]=1` and `_rcAdd` with
  `_place N` and `_rcAt N`. This test is the first line: it runs at each mark.
* **`fv.fm._rcLeft N OLD ENTRY`** — panel N has left OLD (its focus was on ENTRY) for the place it shows now. The way by the two texts; recorded or not by the table; then `RCP=OLD RCE=ENTRY`, `RCW` = the way, `RCD=''`.
* **`fv.fm._rcRows N ARRAY`** — ARRAY = value, label, extra of each row H3 shows, RESULT = the rows: first `RCP[N]` with `RCE[N]` when it is not `''` and not the place shown, then the list (`List`) without that one and without the
  place shown now. The place shown is never a row. rc 0 also without an object (the held place alone).
* **`fv.fm._rcEnd`** — the session's end, called in `_main` right before `_cfgEnd`: for both panels, unless the lists have no file or are read only, the place shown is added with its focus; then `Close` of both. The objects are deleted
  where `BK`'s is.
* **`fv.fm._beside SUFFIX`** — RESULT = the settings' name + SUFFIX, `''` in the three cases of `fv.fm.bookmarkFile`, which now uses it.
* **`fv.fm.recentFile NAME`** — for a plugin's own list: `SETTINGS.recent.NAME`. NAME is needed; the rules, the message and rc 2 as in `bookmarkFile` (one check for both).

**The way**, by the texts alone: the new place lies below the old one: `down`; above: `up`; else `jump`. `/` and `C:/` hold everything below them, but on the Windows runtimes `//host/x` is not below `/`; `/a/bc` is not below `/a/b`.
Compared with quoted patterns; under a caller's `nocasematch` still letter for letter (cut a prefix and use `[ = ]`).

**The table** (PLAN §6.2), OLD recorded when: something was done; or it is left by a `jump`; or it is left `up` and the panel had come there by `down` or `jump`.

## Where they are called

| place | change |
|---|---|
| `_go` | before `_load`: `_place`, `_rcAt`. After a good one, when the place is another one: `_rcLeft`. The same place, or a failed load: nothing changes |
| `_reread` | the climb to a parent (its `_load`): `RCW=jump`, `RCD=''`; nothing recorded, `RCP` stays |
| `_pSel`, `_space`, the right click in `_pAct` | `_did` after a `_markAt` that has worked |
| `_sel` | `_did` before its last `_push`, when a row is marked now (`MCN`) |
| `_exec` | `_did` in the branch that runs the command, **before** `_shell` (typed commands, `./NAME`, F3, F4, Shift+F4) |
| `_mkdir` | `_did` once the folder is made, before the panels are read again |
| `_delete` | `_did` after the last question, before `delItems` |
| `_cpKey` | `_did` before `copyItems` / `moveItems`; for `copy` and `mv` also for the other panel when `__fvmc_to` is the folder it shows |

A box that was cancelled, `cd`, Ctrl+R, Ctrl+L, a sort: nothing done. A mark taken away counts as a mark (it was set there).

**The settings file.** `left.places=a`, `right.places=b`, each after its `folder` line, no rows of the table `CFGT` (PLAN F19): written by `_cfgSave` (`256 - 6`), read by `_cfgRead` into `KP` (only `a` or `b`, letter for letter; not with
`again`; never one of the unknown lines), compared in `_cfgEnd`'s early return. `_main` sets `RCK` from `KP` after its `_cfgRead`: `b` and `a` when the file says just that, else `a` and `b`. The end's read never changes `RCK`. For the comparison
a file without the two keys, or with a pair that makes no sense, says `a`, `b`: it is not rewritten for them alone.

**`_goPlace N TEXT [ENTRY]`**

* ENTRY is given to `_go` as its third word; when the panel shows the place already, `_pull` and `_focus`; not shown: no change. `''`: as without.
* rc 1 leaves a word in REPLY (today REPLY is its local: `_books` has its own). `text`: no absolute path. After a failed `_go`: `gone` when the path is not a folder and its nearest parent that exists is one that can be listed (`-r`, `-x`); in every other case
  `denied`: a folder that cannot be listed, a parent that cannot, a drive or a share whose root is not there (the climb ends at `tpath.isRoot`), `_tooLong`. The word `plugin` comes with P2c. The messages stay as they are.

## Tests

New `fv.fm/tests/046_Places.sh` on `fm_steplib.sh` (its `run` with steps; the settings file `$S`, so the lists are `$S.places.a` / `.b`); a second file where one takes longer than a minute on Git-bash.

* Every row of the thinning table, both examples under it (`/work` → `src` → `lib` → `core`, `cd /tmp`; the same with a file viewed in `src`), the ways told from texts (`/a/b` and `/a/bc`, `/`, `C:/`, `//host`, letters under nocasematch) — the last by calling the function.
* The table of rows (three lines), the present place never a row, the held place that the thinning did not keep, both with their entries. Alt+Down is not there yet: drive with `_goPlace` in a `run` step.
* Each trigger of `_did`, seen in the file **while the session runs** and, for a command, **from within the command** (the file is read by the command itself: it was written before). Each cancelled box: nothing in the file.
* `_goPlace` with ENTRY (another folder; the place shown already; an entry that is not there; `..`), each word of REPLY; a parent without rights is skipped as root and where rights do nothing.
* Ctrl+U, then a restart: each folder still has its own places. **A swap in a second kfm that ends before the first**: write the file by hand between two steps. A settings file without the keys, with `a` `a`, `x`, `B`: not kept as unknown lines, `a` and `b` used.
* `recentFile` and the files of the places with the settings off, `/dev/null`, read only (nothing written, still remembered in the session), a foreign file at the list's name (untouched, no message, the session goes on).
* A start and an end with F10 without any move: no fork beyond today's but for the first files (001 has `PATH=''` with the settings off: stays green), nothing of the lists read at the start; the time of a move (below).
* A folder removed under the panel: the climb records nothing, `RCP` stays.

Tests that pin today's file or list of units (030, 041, 001, 005, 038, ...) are changed only where this card changes the text or the list; say which lines and why. Mutants with `mutants.sh`, each killed by a named test: each row of the thinning table; `down` and `up`
exchanged; `_did` after the command; the present place as a row; the held place left out; `RCK` not swapped; the save only when a setting differs; the end's read changing `RCK`; `gone` for a parent without rights; `/a/bc` below `/a/b`.

## Rules

* Touch only `fv.fm/fv.fm.sh`, `fv.fm/tests/`, `fv.fm/README.md` (the settings' section: the two keys, the two files, what is in them, that they are read only when needed; the API row of `recentFile`; two sentences in "Internals"). Not `docs/`, `CHANGELOG.md`, `kcl_units.sh`,
  `trecentlist`, other units: other sessions work in this tree. A fault elsewhere: report it. No commit, push, stash, checkout, reset, add.
* The unit's own conventions: locals `__fvm_*` (none that a caller's nameref already has), `[ "$a" = "$b" ]` for names, no fork and no `$( )`, no process substitution, `set -eu` clean, comments in the file's style. Bash 5.1 to 5.3. `local -a x=("$v")` loses a CR
  on Git-bash: declare first, assign after. Foreign text never as a subscript.
* Run after each change `fv.fm/tests/001_Contract.sh`; at the end, one file after another, all of `fv.fm/tests` on Git-bash, on Cygwin (`C:\bin\cygwin64\bin\bash.exe`, `PATH=/usr/bin:/bin` set inside) 001, 012, 016, 030, 043, 045, 046. `kcl/tests` lints 002, 016, 017. Not
  `fileops/tests` except `ls` of them for those that touch what you changed. A single test file prints little when it passes: count with `--verbosity info`. ShellCheck as CI does it.
* No live terminal, windows, VM. No job outlives its call; `timeout -k 30 N` on every run; kill only your own pids. Python only as `python -I file.py`, never from stdin or `-c`. Scratch files under the session's scratchpad.

## Done when

1. All that is named above is green, with counts.
2. The mutants are killed, a table with their tests.
3. Times on Git-bash, median of 5, before (the unit of e7843eb: `git show`) and after: Enter into a folder of 5 entries and Backspace, the first move of a session and a later one; Ins on a row (first and later); loading the unit without an image. A later move at most 3 ms longer, a later Ins
   not measurably.
4. A report: what was changed where (line numbers), counts, mutants, times, every deviation from the card with its reason, points where the card was unclear and how they were settled.
