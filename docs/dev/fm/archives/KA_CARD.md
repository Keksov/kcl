# KA — out of an archive: F3, test, F5, Alt+F9

Stages K2, K3 and K4 of [PLAN.md](PLAN.md) §5 in one (owner, 2026-12-31: bigger stages, one critic, for the finished code). On the code after K1 (kcl 36d84ef).
Read first, not repeated here: PLAN.md §4.3 and §4.7; the comment above `class TFmPlugin` in `fv.fm/fv.fm.sh`; the comments above `fv.fm.copyItems` and `fv.fm.moveItems`; [tarchive/README.md](../../../../tarchive/README.md), "Unpacking".
Where this card is more exact, the card counts.

## Goal

| the user | gets |
|---|---|
| F3 on a file in an archive | that one file is unpacked into a private temporary folder and shown; the folder is gone afterwards |
| F5 in an archive | the marked entries, else the focused one, are in the target folder, with the questions, the errors and the Retry of an ordinary copy |
| Alt+F9 on archives in a folder (marked, else the focused one), and `File`, `Unpack...` | each is unpacked whole to the folder typed, each into a folder of its own or not |
| `File`, `Test archive` | on the same archives, or on the one the panel is in: whole, or damaged with the tool's line |

F6 from an archive, everything into an archive and every change stay refused by the gate (KB). F4 inside: later.

Four commits, each after a review of mine: **KA1** the member `Get` and F3; **KA2** F5; **KA3** Alt+F9; **KA4** the test and the texts. CI only at the end, but for a try on two rows after KA1.

## The members (contract §3.3, revision 7)

* **`Get PLACE NAMES DIR WHY`**: the plugin puts the entries NAMES (an array of names in PLACE; empty: all that is in it) into DIR, an empty folder of kfm's, absolute, under their own names. It opens its job itself (`Job`). It is the only way out of a plugin: F3, F5 and Alt+F9
  call nothing else, so a later sftp needs no other.
  * rc 0: done. **What stands in DIR directly may be placed or shown; nothing else does.** An entry that is not whole is not left there: the plugin removes it. WHY, an array of the caller's: `WHY[i]` for NAMES[i] (for an empty NAMES: for the order of the panel's rows) is why it is not there, or, when it is there, what is missing in it (`without 2 entries: ...`). Not set: whole.
  * rc 1 and a reason: nothing at all. rc 2: Esc. In both cases kfm removes DIR.
* **`Test`**: reads all of what `Open` stands on, writes nothing. rc 0: whole; rc 1 and the reason; rc 2: Esc. Default: rc 1, `the plugin cannot test`.
* The actions of `Can`: `view` and `copyout` get into the small table of `fv.fm._can`, and the word `test` is new, with its row in the gate. A plugin that says yes and has no `Get` gets the default's reason, `the plugin cannot copy out`.
* The test plugin (`fm_tstplug.sh`) gets both, so that the tests of kfm need no archive.

## `TFmArchive.Get`

1. The listing must be the one of the rows (`shown` = `no`, as for `Enter`), and the file still the one that was listed (its identity, taken again): else rc 1, `the archive has changed: Ctrl+R`.
2. The names to indexes, by the arrays of the folder shown. An empty NAMES: all of PLACE. `tarchive.pick`, `extractJob` into a folder `x` below the job's own (or DIR itself when PLACE is the top), `manifest`, run, `ttreecmp.read` and `compare`, as in the example of tarchive's README. For a PLACE below the top the
   tool makes `docs/img/NAME`; the entries are then renamed into DIR, on one device, so `x` lies in DIR's folder and is gone before `Get` returns. A folder over them with a mode without `w` or `x` (0555) must not stop that.
3. **What is whole**: status 0 and no word of the comparison. The verdict `alias` between two entries that the listing knows as hard links of one file (`h`, `_link`) is no fault here.
4. **What was left out by `pick`**: an entry asked for: WHY says it in words (`encrypted`, `an unsafe name`, `a device or a pipe`, ...), one text for each letter. Below a folder asked for: the folder stays, WHY `without N entries: NAME (encrypted), ...`, at most five names.
5. **A status that is not 0**: it does not say which entry is bad, and a file with a wrong check sum has its right size.
   * more than one entry asked for, and at most 64: they are unpacked again one by one, each with a command of its own, into empty folders; each then has its own status. More than 64: all have the fault.
   * a file or a link that still has the fault: removed, WHY = the tool's line. Never placed.
   * a folder that still has the fault: it stays in DIR, and WHY begins with `?` and has the tool's line. kfm asks before it places such a one (below).
   * a full disk is no such case: rc 1 with that reason, nothing is tried again.
6. An Esc between any two steps: rc 2, nothing left but DIR itself.
7. `P_help` (first names of hard links that nobody asked for) never gets into DIR.

**As built** (KA1, reviewed), where it differs from the points above; what is said here counts:

* Everything is unpacked and compared beside DIR, also at the top, and only what may be there is renamed into DIR.
* The file's identity is looked at again after the unpacking: written to meanwhile, rc 1, `the archive has changed: Ctrl+R`.
* The `?` also stands before a folder of status 0 in which something is missing or has another size.
* With an empty NAMES, WHY can have one more element behind the rows: what no panel shows (`without 2 entries: ../x (an unsafe name), ...`).
* `Enter PLACE NAME view`: the third word comes from F3 on a link, so that each link says where it leads.
* A tar that is cut off gives an error for every entry, also for those in front of the cut: nothing comes out of it but folders with a `?`.

## F3

`fv.fm._open view` in a plugin's panel, after `..` and folders (they are entered, as today), with `Can view`:

* a link: nothing is unpacked; the box of `Enter`, `it is a link to TARGET`; where the target is not known, `it is a link`.
* the folder as `fv.fm._lgView` makes it (`umask 077`, `.kfm-vw-...`), `Get PLACE (NAME) DIR WHY`, then the viewer on `DIR/NAME` by the code that is there; it runs in the base folder. The folder is removed when the viewer has ended, and after every failure.
* WHY for a file: a box, `Cannot view NAME: WHY`; no viewer.
* The panel is not read again, focus and marks stay. A command's screen is shown as for a real file.

## F5

`fv.fm._copy` with a plugin's panel as the source goes to a function of its own; the box, the reading of the target line (`_cpTo`: a new name for one entry works too, a relative path is one of the base folder) and `_did` are those of today. Then:

1. `U` = a new folder `.kfm-un-PID-N` in the target folder, mode 700, held like a target; a target that cannot be written: the box of an ordinary copy. The device is the target's, so everything after this is a rename.
2. `Get PLACE NAMES U/new WHY`.
3. Folders with a `?`: one question for all of them, `The tool reported an error for N folders: LINE. Copy them all the same?`, `Yes` and `No`, the default No. No: they are treated as not there.
4. **The placing is the move that is there**: `fv.fm.moveItems` with the items `U/new/NAME`, so the conflicts, the merges, `Source`, names that fold together, short names, the retries on Windows, the errors and Retry are not written a second time. It has to speak of a copy, though: the words `copied`, `Copied`, `Copy`,
   and **no path of U ever on the screen**: an item is shown as `PLACE-TITLE/NAME` (`/x/a.zip/docs/NAME`). One variable that maps the prefix is enough. No question about a source that is kept.
5. What is in WHY goes into the same error box as rows (a Retry only lists them: `REF`), also when nothing is to be placed. Nothing in WHY and nothing failed: no box.
6. The mark of an entry goes when it is placed whole, in the plugin's panel (`_cpUnmark` compares real paths today); the other panel is read again.
7. U is removed when the error box has been closed (a Retry needs it), and never while it holds something the user was told to look for. `rm -rf` on U only when it is still the folder that was made (the held one).
   When the window is closed meanwhile: see how the job's watchdog removes `.kfm-job-...`; if it can be given U with some 30 lines in `tjob`, do it, else say so in the report.

**As built** (KA2, reviewed), where it differs from the points above; what is said here counts:

* U's watchdog is a process of its own in `fv.fm` (`_unDog`), not in `tjob`: the job's lives only as long as one job.
* A target folder that cannot be held open is refused; an ordinary copy goes on without.
* A file with any WHY is never placed, also with a `?`: only folders are asked about.
* No Retry when nothing could be placed, or when the target cannot be written.
* The panels are read again only after U is gone, so after the error box is closed.
* The archive itself as the target is refused by the engine: a panel has that file open.
* `Get` found names that are one here by comparing each pair of files of one size: 200 files took 5 s, more were refused. Now `_alone` tells them by the folder's list.
* Git-bash, from Enter in the box: one small file 1.8 s from a zip, 1.5 s from a tar (ordinary copy 0.7 s); 200 files 4.3 s and 4.0 s (1.9 s).

**Order of the questions** (AR-D4): after unpacking. An Esc in a question: as in a copy, what is placed by then stays, U goes.

## Alt+F9

* The key and the item `File`, `Unpack...` (mintty sends no Alt+F keys), in a folder's panel; gate word `skip` is wrong here: a new command of the panel, in a plugin's panel refused with `F5 copies out of an archive`. Which files: the marks, else the focused entry; each must be a file. Whether it is an archive is said by `Open`.
* The box: F5's, `Unpack NAME to:` or `Unpack N archives to:`, the other panel's folder in it, and a check box `Each into a folder of its own`: set when there is more than one, else not set. A folder that is not there is not made, as with F5.
* One after the other: an object of the plugin without a panel (`new`, `Open`, `Read` of the top, `Get` of all, `Close`, `delete`; by `fv.fm._plCall` as always). The name of the folder of its own: the archive's without the ending that the registry knows (`a.tar.gz` gives `a`); no such ending, or nothing left: the
  name and `.unpacked`. `Get` then fills `U/new/a`, and the one item is `U/new/a`: a folder `a` that is there is merged with questions, by the move.
* A reason of `Open` or `Read` is a row of the error box for that archive, and the next one goes on. An Esc ends all of it. "All" in a question is for one archive.
* The mark goes from an archive that was unpacked whole.

**As built** (KA3, reviewed), where it differs from the points above; what is said here counts:

* One U for all archives, `U/new/K` for each; one error box at the end, and its Retry works over several archives from what is unpacked already.
* In a folder of its own all that `Get` says against an archive is one question (default No) and one row: `one: reason; two: reason`, five at most, then `and N more`. Nothing came out: a row, no question, no empty folder.
* After that Yes a damaged file inside the folder comes along, as with a folder of F5; over a file that is there only after the question about that file.
* No entry replaces one of the marked archives, also in a Retry.
* Without folders of their own the rows of several archives begin with the archive's name.
* An Esc ends all: the archives not reached are not listed and keep their marks.
* The File menu is one row longer: its lines need 18 rows, the split into submenus starts below 16.
* macOS: when the target has been moved meanwhile, U stays there and a box says where (F5 too).

## The test

`File`, `Test archive`, no key: in a folder's panel on the same files as Alt+F9; in a plugin's panel on what it stands on, by the panel's object, when `Can test`. One box at the end: `NAME is whole.`, `3 archives are whole.`, or the damaged ones as rows of the error box with the tool's line. An encrypted one: `testJob`'s answer, not `whole`.

**As built** (KA4, reviewed):

* The error box reads `Whole: 2 of 3; 1 failed`; an encrypted archive is a row in it with its reason. An Esc ends the test without a box, also when one was found damaged before.
* `Whole` is said only when the tool's status is 0 and the file is the same after it.

**After the critic**: a file skipped inside a merged folder keeps the archive's mark; on Windows what a scanner has open right after the unpacking is tried again, 4 times, half a second apart.

## Safety: what must hold

* No key and no failure ever puts a file that is not whole in the place of a good one. A file is replaced only after a question, by the move's own rules.
* Nothing is written outside U and the target's own names: `..`, `/x`, links on the way (`l -> /tmp`, then `l/x`) and `X:` are out by `pick`; a test shows it with the tree around the target.
* Nothing named in an archive is run, expanded or taken for an option (`-rf`, `$(touch hit)`, a LF).
* Nothing is left behind: `.kfm-un-*`, `.kfm-vw-*`, `.kfm-job-*`, variables, processes; after success, a failure, an Esc in each step.

## Tests

In `fv.fmarc/tests` new files from 020 on, each at most about 40 s on Git-bash; for what is kfm's (the gate, the words, the folder U, the questions) `fv.fm/tests` with the test plugin. Zip and 7z from fixed bytes as in K1, tar by the test's own.

* `Get`: a file, a folder, several, all, from the top and below it, in zip, tar, tar.gz, 7z; a hard link with and without its first name; a folder of 0555; encrypted, unsafe, a device; a wrong check sum in a file alone, among three (the two others whole), in a folder; cut off in the middle; changed since the listing; Esc in the unpacking, in the comparison; names with `%`, `$( )`, a LF, `-x`, a byte that is no UTF-8.
* F3: a text, a file named `-x`, a link, a folder, a damaged one, Esc, the viewer that fails; the folder is gone.
* F5: a new target, a new name, a conflict with each answer, a merge, two names that fold together, the target is the archive itself (`Source`), a target that cannot be written, Retry, a `?` with yes and no, marks.
* Alt+F9: one, three with one damaged in the middle, a folder of its own that is there already, no archive, Esc.
* **Mutants** (only where data can be lost; about ten in all): the status ignored; the verdict ignored; a file with the fault placed; `?` without a question; `P_skip` not told; the identity not looked at; U removed though it is another folder; the default answer Yes; the mark taken from what was not placed.
* bash 5.1 is Alpine's and has no test of its own here: never a key in a nested subscript, `read` only in the C locale (lints 002, 016, 017).

## Times to report (Git-bash, median of 5)

F3 on a small file in a zip and in a tar; F5 of one small file and of 200 files, beside an ordinary copy of the same. Above 3 s for one small file: say what it goes into.

## Rules

* The tree is shared. Commit nothing, stage nothing; no `git stash`, `checkout`, `restore`. No processes left, no agents of your own.
* One test file at a time, at least 8 GB free commit, no loops under load, each call under about a minute. No window on the screen, no live kfm, no VM. The full suites run on CI.
* `python -I file.py` only. The Bash tool makes one of two backslashes: such text goes through Write or a quoted here-document. LF ends of lines. No GNU-only option in the unit or a test, no bare `timeout`.
* **Fix at once**: loss of data, a hang, security, faults in everyday use. Everything rarer: one line in the report's list for the ledger, no code for it.
* A question that changes what the user sees or the contract beyond this card: stop and report.
* After each of KA1 to KA4 a short report: what was changed, the tests that ran with their counts, deviations, open points.
