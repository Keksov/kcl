# P2b — `Source`, the file a plugin stands on

Plan: [PLAN.md](PLAN.md) §3.4 ("`Source` is protected"), §3.3 (`Source`, the order of a change), fact F7. Where this card is more exact, the card counts.
Base: P2a ([P2A_CARD.md](P2A_CARD.md)) with what its critic changed. This card has been through a critic (2026-12-31: 1 S1, 9 S2, 17 S3, all taken over); he went through every place in kfm that replaces, renames, removes or truncates and found none that goes round the four askers.

## Goal

A plugin may stand on a real file (an archive). While it is open in a panel, kfm's own copy, move, rename and delete never replace, move or remove

* that file, by any name of it (a second hard link too),
* a folder that holds it,
* a folder or a link in the text of its path, or in the text of a link that names it.

The user gets a reason, in the box each operation has anyway.
Allowed, the user's own doing: F4 on it, a program or a typed `rm`; a copy **of** it; anything beside it. The plugin's next `Read` with `fresh` fails with a reason then.
The registry stays empty in the product; without an open plugin that has a `Source`, each check is one test of an empty array.

**Not protected, said in the README**: a link in the middle of the path that leads through another link: that other one (the file stays, only the plugin's path is dead; following every part of a path would cost a fork a link); on Linux the folders above the original of a bind mount; on the Windows runtimes two spellings on a file system without file numbers (FAT, some shares), and a folder reached by its short 8.3 name when its own name is longer than the runtime's. kfm's own files (settings, bookmarks, places) and those named on its command line are not looked at.
Not here: more than one file (volumes `.001`, `.z01`); a lock against other programs; what a plugin's own actions do (last section).

## State

Three indexed arrays, a row for each path to protect, all of the open objects in one list:

| array | holds |
|---|---|
| `__FV_FM_SRP` | the path; `''`: not everything above the file is known |
| `__FV_FM_SRK` | `f` the file or a link that leads to it, `d` a folder above, or a link to one |
| `__FV_FM_SRO` | the object |

`_main` empties the three where it sets `PL PO PD PT BASE` at its start. `_swap` has nothing to do: the rows belong to an object, not to a panel.

## Functions

| function | does |
|---|---|
| **`fv.fm._srcSet OBJECT`** | `_plCall OBJECT Source`: rc not 0 (2 too): rc 1, REPLY = its RESULT, or `the plugin does not name its file`. `''`: rc 0, no row. Not an absolute path (`_isAbs`; a line break in it is allowed): rc 1, `it does not name its file by a full path`. Not a regular file (`-f`, links followed): rc 1, `its file is not there`. Then the rows, below. rc 1 leaves no row |
| **`fv.fm._srcHit PATH`** | the first line: no rows: rc 1. Else, REPLY = a word at rc 0, REPLY kept at rc 1; RESULT always kept; no fork. First the `f` rows; the `d` rows and `''` **only when `[[ -d PATH ]]`**. PATH is a link: only rows that are links themselves (`-L`) count, and the word is `leads`. Else: `-ef` an `f` row: `isopen`; `-ef` a `d` row: `hasopen`; a row `''`: `mayopen` |
| **`fv.fm._srcDrop OBJECT`** | its rows out, the arrays dense again |

A link PATH counts only when it is the very link of a row: the same folder by `-ef` and the same name, case aside (built so: `-ef` alone follows both links, and every other link to the file would be refused).
A link elsewhere that leads to the file (`latest`) may so be removed: only the link goes. One `-ef` costs 0.2 ms on Git-bash: a file meets the one or two `f` rows, never the thirty of the folders.

**The rows of a file**, made once, after `Open`:

1. **The chain**: the text as given, **not** through `_abs`, which takes `..` by the text where the system takes it physically after a link; and while the last one is a link, what it names: `readlink -n` as `tlinefile._put` does it (`</dev/null`), a line feed at the end kept, a relative target joined to the link's folder, not through `_abs`. 40 steps at most. `readlink` fails or answers nothing, or the steps are used up: rc 1, `its file is not there`. One fork for each link, none for a plain file.
   Each path of the chain has to be `-ef` the text as given; one that is not (bash takes `..` by the text on a `C:/` path) gives no rows of its own, but a row `''`.
2. For each path P of the chain: P, `f`; its folder is `fv.fm._mvDir "${P%/*}"` (so `/a.zip` and `C:/a.zip` have one); every folder in the text upwards until `tpath.isRoot`, `d`, the root itself none; a part that ends in `..` is a row like any other; `tpath.physicalAncestors` of its folder, `d`, with rc 0 without its last element (the root: a link to `/` must stay removable; the root itself is refused by S7); rc not 0: what was walked, and a row `''`.
3. A `d` path that is `-ef` a `d` row of the same object is not added, unless it is a link.

**Where a row is made and goes**: `_plOpen` calls `_srcSet` after the place was found to be one line, before `_plShow`. rc 1: `_plClose`, the box `Cannot open NAME:DATA: REASON`, the panel as it was. `_plClose` calls `_srcDrop` before `Close`: every way out goes through it. Between two objects of one panel both have their rows.

## Who asks

| place | what |
|---|---|
| `_delChk`, after S7 and before the kind | `_srcHit` of each item: the word |
| `_mvChk`, after the root's test | the same. It is asked before `_cpChk` tells another spelling of the name (`_rt` r), so Shift+F6 `a.zip` → `A.zip` is refused too |
| `_cfQ`, for a conflict (`__fvm_j >= 0`), before every other reason and after "gone since the walk" | `_srcHit` of the path **in the target**; its words are `topen` for `isopen`, `tleads` for `leads`, for the list names the source item. A merge itself is no hit: only what it would replace |
| `_delete`, `_cpKey` (F6, Shift+F6), when there is **one** target, before any question | a hit: one box, `Cannot delete NAME: TEXT` / `Cannot move ...` / `Cannot rename ...`, TEXT without `refused: `; no question, no hold. With several targets the engine refuses that one, the others are done, the list says so. Accepted: `_confirm` still asks about a folder that is refused afterwards |

`_delWhy`:

| word | text |
|---|---|
| `isopen` | `refused: a panel has this file open` |
| `leads` | `refused: it leads to a file that a panel has open` |
| `hasopen` | `refused: it holds a file that a panel has open` |
| `mayopen` | `refused: kfm cannot tell whether it holds a file that a panel has open` |
| `topen` | `refused: a panel has the file of that name in the target open` |
| `tleads` | `refused: what the target has under that name leads to a file that a panel has open` |

Neither is run by a Retry (they get into `_rf`; in `_cfQ` the retry asks again and refuses again).

**Checked and left as they are** (say so when you find otherwise): `_lgDel`, `_lgCp` (into a taken name the tool refuses: `if exist`); `mv -n` never replaces; without a held target folder a conflict is refused before (`exists`); a folder is never replaced, only merged; `rmdir` of folders a move has emptied: such an item is refused whole by `_mvChk`; F7, Shift+F4 make nothing over a file.

`README.md`, "Internals": a short paragraph with the limits. The class's comment at `Source`: asked once, after a good `Open`; the full path of a file that is there, with `/` on Windows too; one object stands on one file as long as it lives. At `Has`: rc 1 for a place on another file. The same line in PLAN §3.3 is mine.

## Tests

`fm_tstplug.sh`: `Source` as a member: knobs `T_SRC` (the text), `T_SRC_RC`, `T_SRC_BAD` (an error of bash's own, made as `T_CAN_BAD`); logged (`SrcK`) **only when one of them is set**, so that the logs of 053 to 058 and 060 stay as they are.

New: `fv.fm/fileops/tests/061_Source.sh` (engine, no screen: rows made with `_srcSet` on a function `t1.Source() { kk._return "$SRC"; }`, no class needed; the fixtures of `fm_copylib.sh`), and `fv.fm/tests/059_PluginSource.sh` (the keys, with the plugin in the other panel). A file that takes longer than a minute on Git-bash is split. Every case where the file would be touched has its control: the same without the `Source`, where it **is** replaced, moved, removed. Texts are compared whole.

Engine:

* `copyItems`, `moveItems` with POLICY `all`, `skip`, `older` (the source newer), `each`: of three conflicts, one on the open file: that one refused, the file byte for byte and by inode the same, the other two done; with `each` exactly two questions, `(1 of 2)` and `(2 of 2)`;
* through a merge, two folders deep; through a target folder that is a link; onto a link that leads to the file and is not on the way: replaced, the file as it was; onto the link it was opened through: refused, `tleads`;
* a rename onto the open file (`b.zip` → `a.zip`), a move by the copy way (`XDEV=1`) that meets it: the source is kept;
* Retry of the error box: refused again;
* `moveItems` of the file; of a folder one and three above it (the target not inside that folder, else `itself` answers); of the folder that holds the link it was opened through; with a new name; with only another case of the name; a folder beside it: moved;
* `delItems` of the same list; a second hard link: refused; a link elsewhere to the file, to a folder above it, to `/`: gone, the file as it was; an empty folder beside it: gone;
* **the path `a/l/../y/z.zip` with `l` a link to `real/q`**: the real file and its folder are protected, the unrelated `a/y/z.zip` is not;
* a chain of two links, a relative target with `..` after a link to a folder, a name with a line feed at its end, with a blank, a `*`, a `[`; a loop of links, a link to nothing: rc 1, no row; on the Windows runtimes a Source given by `C:/...` while the items are `/c/...`;
* a file in a root (`/a.zip`; `C:/a.zip`) with `physicalAncestors` wrapped: never called with `''`; no row is a root, no row `//host`;
* `physicalAncestors` stubbed to rc 3 **during `_srcSet` only**: every real folder is refused as `mayopen`, a file beside it is not;
* two objects with a file each, two on the same file; `_srcDrop` of one leaves the other's rows;
* no rows: `_srcHit` under `set -x` with `BASH_XTRACEFD` into a file: one command; REPLY kept at rc 1, RESULT always.

Keys:

* F5 of a file named as the open one into its folder: that file alone: no question (`_cfDlg` not called), the list box at once; three marked: the question says 2, `Overwrite all`, two replaced, one listed;
* F8, F6, Shift+F6 on the file, on the folder above it: one box, no question (counters on `_confirm`, `_cpDlg`); marked with two others, F8, Yes: the two go, the list names it;
* F4 on it from the other panel starts the editor; F5 **of** it copies;
* after leaving the plugin (`..`, `cd`, another plugin in its place, a `Read` and a `Title` that fail at the opening): F8 removes the file. After Ctrl+U it is still protected; both panels on the same file, one left: still protected;
* rows left by hand, then `fv.fm.main` again: none;
* `Source` with rc 1 and a reason, rc 1 without, rc 2, an error of bash's own, relative, a folder, a file that is not there: `Cannot open ...` once, `Close` called once, no row left, the panel as it was;
* the order of the calls: `Open`, `Source`, `Read`, `Title`.

Mutants, each killed by a named test: each of the four askers left out; `_cfQ` asked for the merge folder instead of the file; `-ef` turned into a comparison of text; the link's file, the link itself, the text's folders, the physical folders, the row `''` left out; `_abs` put on the first path, on a link's target; the test of the chain by `-ef` left out; the rule for a PATH that is a link left out; the root kept as a row; the `d` rows asked for a file; `_srcDrop` missing in `_plClose`, dropping all rows; `_srcSet` after `_plShow`; its failure without `Close`; `_main` not emptying; the words exchanged; the early box for several targets.

## Rules

As in [P2A_CARD.md](P2A_CARD.md), "Rules". Links in tests on the Windows runtimes: `lnk` of `fm_copylib.sh`; where a host makes none, `skip` with its word. In the unit no `|` in a `case` pattern or a text that 001 takes for a pipe: see `_can`.
Times, median of 3 on Git-bash: 2000 calls of `_srcHit` on files that do not hit, one `Source` 13 folders deep: at most 0.5 ms each; on a folder that does not hit, the number; F8's start without a plugin before and after; opening a plugin with a plain file.

## For the plugins' own actions (archives K3 to K6)

Only kfm's engine asks. These have to call `fv.fm._srcHit` themselves: packing onto an archive that is there; F5 / F6 into an archive when an item is the archive or a folder above it (its sources are deleted afterwards); unpacking that places files other than through kfm's copy.

## Done when

1. The new tests, 001, 051 to 058, 060 and fileops 023 to 027, 032, 033 are green on Git-bash, one at a time; the two new ones and 001 on Cygwin; counts. ShellCheck (the CI's lists, on the changed files); `kcl/tests` lints 002, 016, 017.
2. The mutants are killed, a table with their tests.
3. The times.
4. A report: changes with line numbers, counts, mutants, times, deviations with reasons, unclear points.
