# K1 — archives in the panels: open, look, leave

Compared with the code after P3 (kcl 5aa3290), 2026-12-31. The design is [PLAN.md](PLAN.md) §4.1 and §4.2 (a critic has been through them): **read both first, they are not repeated here**. Contract:
[../plugins/PLAN.md](../plugins/PLAN.md) §3.3 and the comment above `class TFmPlugin` in `fv.fm/fv.fm.sh`; jobs: [../plugins/P3_CARD.md](../plugins/P3_CARD.md); [tarchive/README.md](../../../../tarchive/README.md).
Where this card is more exact, the card counts.

## Goal

Enter on `a.zip` shows what is in it, like a folder; `..` leads out, the focus on `a.zip`. Nothing can be unpacked, viewed or changed yet: the gate says so. Two parts, each a commit of its own after a review:

* **K1a**: the unit, its row in the registry, what starts it.
* **K1b**: the member `Count` (Space on a folder, Ctrl+L), and the texts for the user.

## K1a

### The unit `fv.fmarc/fv.fmarc.sh`, class `TFmArchive : TFmPlugin`

`kk.uses kklass_pascal tarchive`, not `fv.fm` (as `fm_tstplug.sh`: kfm brings the class). Internal functions `fv.fmarc._x`, globals `__FV_FA_*`, the arrays of an object under a name made from `$this`. Overrides `Open Has Read Enter Up Title Source Can Close`.
A sketch to take from, older than the plan where PLAN §4.1 says so: `C:/Users/1/AppData/Local/Temp/claude/s/780856407904/scratchpad/k1sketch/fmarcp.sh`.

* **`Open`** lists nothing and starts no job. FILE is tested first (there, a regular file, readable), then `kindOf`, then `can KIND list`.
* **`Read`**: the parser's answer decides, not the tool's status: `tarchive` writes the status into the output that it reads (`tarchive._list` does not look at one either). So `tjob.run`, then `listRead`; only when that fails a reason is looked for:
  its own; `the tool failed, status N` with a `Why` that says more: that one; with an empty `Why`: `it cannot be read as a KIND archive`.
* **What the object holds**: FILE, KIND, the identity, the whole listing, and the arrays of the folder shown last (with `_link`, for `Enter`'s reason). The arrays of the folder are replaced only by a `Read` that is good; the listing by one that was read whole,
  also when the asked folder is not in it. One mark: the last `Read` failed at the archive itself. A good one clears it, an Esc does not set it.
* **`Up`**: the folders of the listing are known without a process; look for the nearest one that is there, the top always is.
* **Names left out**: `..` and `/` as an entry, in the folder shown; the title's ` (part)` belongs to this folder. A place with such a part is refused before anything is read.
* **`Can`**: rc 1, `archives can only be looked at yet`, for every word (K1b opens `count`).
* **`Close`** leaves no variable of the object behind; so does a failed `Open`, which gets no `Close`.
* The caller's `nocasematch`, `extglob`, `nullglob`, `IFS`, `set -u`, `set -f`, a readonly `LC_ALL` and posix mode: as the units of kcl take them (lints 016, 017, 002). bash 5.1: never a key in a nested subscript.

### `fv.fm.sh`

* The registry gets the row: `__FV_FM_PLU[arc]=fv.fmarc`, `__FV_FM_PLC[arc]=TFmArchive`, and a third table, NAME → the endings that start it, as text; the code that asks it knows nothing of archives. A test holds the endings against `tarchive.kindOf`.
* **`_enter N 1`** (Enter, double click) in a folder's panel, after `..`, folders and links to nothing, **before the executable**: a file, or a link to a file, whose name ends so: `_plOpen N NAME PATH`, PATH by `_epath` and `_abs`. Whatever comes back, nothing is run, and the
  command history gets nothing. The kind that `_det` finds late (the quick listing) counts.
* **`_enter N 0`** (Ctrl+PgDn): any file or link to a file: `_plOpen N arc PATH`. Which plugin takes a file by its content is one variable or one more field in the table.
* The start of kfm loads neither `fv.fmarc` nor `tarchive` and forks no more than before.
* The path goes to `_plOpen` as it is. A name with a line feed must open; the boxes stay one line each.

### Tests of K1a

A suite of its own, `fv.fmarc/tests` (kcl/fv.fm takes 1350 to 2010 s on the CI runners, it gets no more than what tests kfm itself), with `tests.sh` as in `tarchive/tests`; it may source `fm_testlib.sh` and `fm_steplib.sh` of `fv.fm/tests`. Archives are made by the test with
`tar` (as `tarchive/tests` finds one), or by small fixed bytes for zip and 7z, so that a missing tool skips as little as can be. Files of about 40 s at most on Git-bash.

The list is in PLAN §4.2, "Tests of K1", with its mutants. In addition:

* members without a screen, through `fv.fm._plCall`; then steps with keys: Enter, `..`, Backspace, Ctrl+PgDn, a double click, Ctrl+R, Ctrl+U, Tab, `cd arc:...`, Alt+Down, a bookmark;
* after each run: no variable `__FV_FA_*` or of an object is left but the unit's own, no job, no folder `.kfm-job-*`;
* each action of the gate once inside an archive whose entries are called like files of the base folder: the tree is the same afterwards;
* F8, F6 and Shift+F6 in the other panel on the open archive and on the folder over it are refused (`Source`);
* a listing longer than 0.3 s shows the box; Esc in it: `Open` leaves the panel, Ctrl+R leaves the rows, Enter and `..` leave the place, and the next `..` still works;
* **no real wait for a second**: identities through a changed fraction or `touch -d`; where the file system or the tool has only whole seconds, the case says skip, with the reason.

## K1b

* `TFmPlugin.Count PLACE NAMES`: default rc 1, `the plugin cannot count`. The class comment, `Can`'s line there (a yes for `count` is a yes now, for all others still a refusal).
* `fv.fm._can`: for a word that has a member (a small table, today `count`), a yes of `Can` is rc 0. kfm's own `_count` still never runs in a plugin's panel: `_space` and `_stats` call a new `fv.fm._plCount N ARRAY` there, which calls `Count` once, looks at the answer (five numbers of at most 18
  digits, no leading zero, PARTIAL 0 or 1, else the box `Cannot count in NAME: a wrong answer`) and fills `__FV_FM_SZ`. rc 2: nothing said. rc 1: a box with the reason.
* `_space`: `+` behind the size for PARTIAL. The size is in the column, in the total of the marked, and goes when the panel is read again, as in a folder.
* `_stats`: one entry its name, several `N entries` as today, at `..` the panel's title, and nothing is taken off the folders. No lines about a disk. PARTIAL: the line that is there for folders.
* `TFmArchive.Count`: from the kept listing in one pass; an entry left out of the panel, or a size that is not known, makes PARTIAL 1. `Can count`: rc 0. A folder and an entry in it are never both among NAMES, but a name that is not there makes rc 1 `the archive has changed: Ctrl+R`.
* Tests: `fv.fm/tests` 057, 058, 060 as they must be now, with the test plugin (`T_COUNT_RC`, `T_COUNT`); in `fv.fmarc/tests` the numbers against `unzip -l` / `tar -tv` or a known tree. Mutants: `_count` runs in a plugin's panel; a yes for `delete` lets kfm delete; PARTIAL lost; one folder
  taken off at `..`; a wrong answer accepted.
* Texts: `fv.fm/README.md` (a section "Archives" for the user: what opens, Enter and Ctrl+PgDn, what cannot be done yet, a link in an archive, ` (part)`, `cd arc:`; the internals: the registry is no longer empty), `fv.fmarc/README.md` (as fv.bookmarks', short), the units' tables in `kcl/README.md` and `docs/fv.md`,
  `tests/kcl_units.sh`, `CHANGELOG.md`; F1: Enter and Ctrl+PgDn on an archive. **From P2c**: README and F1 say of Alt+H `Tab: the places`; true is "Tab: the next list" (a plugin's own lists come in between).

## Rules

* The tree is shared. Commit nothing, stage nothing; no `git stash`, `checkout`, `restore`. Files of others are not touched. Leave no processes; no agents of your own.
* One test file at a time, at least 8 GB free commit, no loops under load, each call under about a minute (longer ones in parts or in the background with a limit). No window on the screen, no live kfm, no VM. The full suites run on CI, not here.
* `python -I file.py` only (no `-c`, no stdin). The Bash tool makes one of two backslashes: such text goes through Write or a quoted here-document. LF ends of lines.
* In the unit `a|b)` in a `case`; no bare `timeout` in a test (`$KT_TIMEOUT`), no GNU-only option in a test or the unit. Comments: short, why and not what, as the files around them.
* A question that changes the contract or what the user sees: stop, report, no guess.

## Done when

1. K1a: the new tests, and of `fv.fm/tests` 001, 012, 016, 028, 043, 051 to 060, 065, one at a time on Git-bash; the new ones on Cygwin (`C:\bin\cygwin64`). K1b: the same for what it changed, and 057, 058, 060, `kcl/tests`. ShellCheck (the CI's lists), lints 002, 016, 017.
2. The mutants are killed, a table with their tests.
3. Times, median of 5 on Git-bash, before and after: the start of kfm (`tools/bench/kfmcases.sh` shows how), Enter in a folder, Enter on a file; new: the first Enter on a small zip and tar, the second one, Enter inside.
4. A report: changes with line numbers, counts, mutants, times, deviations with reasons, unclear points.
