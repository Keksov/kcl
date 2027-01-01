# KB — changing an archive: F8, F7, Shift+F6, F5 into it, Alt+F5, F6

Stages K5, K6 and K7 of [PLAN.md](PLAN.md) §5 in one (owner, 2026-12-31). On the code after KA (kcl b5e5ee4).
Read first, not repeated here: PLAN.md §4.4, §4.5, §4.7; [tarchive/README.md](../../../../tarchive/README.md) from "Changing" on, all of it; the comment above `class TFmPlugin` in `fv.fm/fv.fm.sh`; [KA_CARD.md](KA_CARD.md), the "As built" parts.
Where this card is more exact, the card counts.

## Goal

| the user | gets |
|---|---|
| F8 in an archive | the marked entries, else the focused one, are gone from it, after one question (default No) |
| F7 in an archive | a new empty folder in it |
| Shift+F6 in an archive | another name for the focused entry (zip and 7z; a tar: the reason) |
| F5, the other panel in an archive | the entries are in the folder shown there |
| Alt+F5, and `File`, `Pack...` | the marked entries, else the focused one, in a new archive |
| F6 out of an archive | as F5, then what was placed whole is deleted from the archive |
| F6 into an archive | as F5, then the sources are deleted, by the rules of a move to another disk |

Not in KB, refused with a reason: F4 inside; from one archive straight into another (`copy it to a folder first`); a rar; a password.

Parts, each committed after a review: **KB1** the change itself (below), F8 and F7; **KB2** F5 into an archive, Shift+F6; **KB3** Alt+F5; **KB4** F6 both ways, the texts. A CI try on `linux-debian-13 macos-bsd windows-git-bash` after KB1. At the end one critic, one closing run.
KB4 is cut off, and said so, when it turns out that it cannot be built safely.

## The change (`fv.fmarc._change`), one way for all

**The archive the user has is not touched until the last step, and the last step is one rename.**

1. **May it be changed** (`Can`, quick, no process): the kind by `tarchive.can KIND add|delete|rename`; opened by its name, not only by its content (`.docx`, `.jar`, a program that unpacks itself: `it is a document or a program, not only an archive`); not a part of several volumes.
2. Before the work: the listing is that of the rows and the file still the one that was listed (identity as in `Get`), else `the archive has changed: Ctrl+R`. The real file (a link stays a link, its target is changed) is writable, has one name only (`it has N names (hard links): a change would part them`) and belongs to the user, unless that is root, who gives the new one the old owner and
   group; the folder it is in can be written. Each a reason of its own.
3. A job (`Job`), its staging folder **in the folder of the real file**, made as that of an ordinary copy, not private: on Windows the new archive would keep the rights of a private one. OUT has the ending of its kind, and its rights are narrow until step 6.
4. The command of `tarchive`; then `testJob` on OUT; then `listJob` and `listRead` of OUT; then `verify` of the old list, the new one and what was asked (for a rename through `renamed`). **All four have to say yes**: every status 0, `verify` rc 0. Else nothing is changed and the user gets the reason.
5. The identity of the real file once more, right before the rename. Another one: `the archive has changed meanwhile`, nothing is done.
6. The rights of the old file on OUT, **never wider ones** (2027-01-01, after a probe: the old mode alone widens them where there is an ACL, and says nothing on Git-bash): GNU `cp --attributes-only --preserve=mode,ownership`, else chown / chgrp and chmod and an ACL refused; then mode, owner, group and the `+` of `ls` compared, a difference refuses.
   Git-bash and MSYS2: rights of its own (`icacls`) refuse, asked in step 2. What can be known beforehand is asked there. Then OUT over the real file by one rename: `mv -f`, no copy across devices is possible here. On the Windows runtimes 4 tries, 0.5 s apart, when a scanner has one of them open. It fails: the old one is there, and the reason.
7. An Esc up to step 5: nothing is changed, no word. From step 6 on it does nothing.
8. The new list is that of the object now (no second listing); its identity is taken from OUT **after** the rename. The panel is read again from it; the focus by F8's rule for folders; when its folder is gone, the nearest one above that is there. The other panel, when it stands on the same archive, is read anew too.

What goes with the staging folder after every failure: OUT, `OUT.tmp`, the lists; first the whole tree of processes. A kfm that is killed: the job's watchdog, as it is.

## The members (contract §3.3, revision 8)

A plugin that says yes to the word gets the call; the defaults are rc 1 with `the plugin cannot do this`. Each opens its job itself. rc 0: done; rc 1 and a reason: **nothing is changed**; rc 2: Esc, nothing is changed.

* **`Remove PLACE NAMES`** (word `delete`; F8, and F6 out).
* **`MakeDir PLACE NAME`** (word `mkdir`): one name, no `/`; one that is there: a reason.
* **`Rename PLACE NAME NEW`** (word `rename`): NEW one name, no `/`. Something that has it: a reason, never replaced; other letters of the same name are allowed.
* **`Put PLACE DIR NAMES [replace]`** (word `copyin`; F5 and F6 into it): NAMES of the real folder DIR. Something in PLACE would be replaced and the word `replace` is not there: **rc 3**, and RESULT says what, `3 files: a, docs/b, docs/c`, five names at most; nothing is done. kfm asks then, and calls again with the word.
* **`Pack FILE DIR NAMES`** (Alt+F5): a new archive FILE, by its ending; on an object that was made and not opened, and is deleted after it. FILE is there already: a reason; kfm asks before that, below.
* `Can moveout` needs `copyout` and `delete`, `Can movein` `copyin`.

The gate (057), the words in `fv.fm._can`, the test plugin (`fm_tstplug.sh`) and the comment above the class come with each member, so that kfm's tests need no archive.

## What the user sees

* **F8**: `Delete NAME from a.zip?`, `Delete 3 entries (12 files, 340 KB) from a.zip?` by `Count`, `No undo.`; one question, default No, also for a folder that is not empty: the text says how much is in it.
* **F7**: today's box, the title of the panel in it.
* **Shift+F6**: today's box. A tar: `a tar cannot have an entry renamed: copy it out and in again`.
* **F5 into**: today's box; the line shows the panel's title (`/x/a.zip/docs`), and left as it came it means the plugin's place; another text means a folder, as always. Something is there already: one question, `3 files are in the archive already: a, docs/b, docs/c. Replace them?`, default No, which does nothing at all.
  There is no answer for single files, the README says so. A source that cannot be read or packed (a pipe, a name Windows cannot have): the reason of `tarchive`, nothing is changed.
  The archive among its own sources, or a folder that holds it: refused.
* **Alt+F5**: the box `Pack NAME to:` or `Pack N entries to:` with `OTHER/NAME.zip`, one entry: its name; several: the name of their folder. The ending is the format, and a row under the line names those that work here (`.zip .7z .tar .tar.gz .tar.xz ...`); no or another ending: a box, nothing is made. Without 7-Zip the offer is `.tar.gz`. FILE is there: `Replace it?`, default No; Yes: the new one is made and tested beside it and then takes its place by the rename of step 6, never by deleting first; but an
  archive that a panel stands on is refused. A mark goes after success. The sources are compared with the new list by `verify` with their manifest.
* **The progress**: the box of the job with the step in words: `Packing`, `Testing`, `Comparing`.

## F6 (KB4)

* **Out**: F5's way with its questions; the names whose mark F5 would take (placed whole, no WHY, nothing skipped, no `?`) go to one `Remove` at the end. Never an entry with a word against it. `Remove` says no (a hard link that stays needs one): the box says that the files are copied and are in the archive still, and why.
* **In**: the manifest of a move between disks (`fv.fm._mvBase`) is taken before `Put`; after rc 0 the sources go by `fv.fm._mvDel`, which deletes only what is still as it was. What changed meanwhile stays and is told. Never before rc 0.

## Safety: what must hold

* The user's archive is either the old one, to the byte, or the new one that passed all of step 4; at no moment neither, whatever fails: a full disk, a tool that is killed or lies with status 0, an Esc, a kfm that is killed.
* A source on the disk is deleted only after the archive that holds it has taken its place; an entry of an archive only after its file is whole in the target.
* Names from an archive or the disk are never run, expanded, options or subscripts (nested ones: bash 5.1, kcl tests 002).
* Nothing stays behind: folders, lists, processes, variables.

## Tests

`fv.fmarc/tests` from 031 on, `fv.fm/tests` from 080 on with the test plugin; each at most about 30 s on Git-bash, as few as prove the rules above (the suites of kfm are the longest of the CI).

* Real archives (tar, tar.gz, zip, 7z; skipped without the tool): each member once, a folder below the top, names with a blank, `%`, `$( )`, a LF where it can be; the archive unpacked by its tool afterwards has what it should.
* A tool of the test's own in the place of the real one: fails at each step; status 0 with a broken archive, with one entry missing, with one too many; the archive is the old one to the byte (check sum) each time, and nothing is left.
* The file changes before step 5; Esc in each step; the folder read-only; a link; two names; a mode of 640; the rename that fails twice and then works.
* The two panels on one archive; the last entry of a folder; of the archive.
* kfm's side: the question's No and Yes, rc 3, the marks, the refusals with their texts, the other panel a folder and a plugin.
* **Mutants**, at most eight, all where data can be lost: the status of the command ignored; that of the test; `verify` ignored; the identity before the rename not looked at; the original removed before the rename; `Remove` of an entry that was not placed whole; the sources deleted after rc 1 of `Put`; `replace` without the question.

## Times to report (Git-bash, median of 5)

F8 of one file and F5 of one file into a zip of 1 MB with 50 entries, and into a tar.gz of the same. Above 4 s: say what it goes into.

## Rules

Those of KA_CARD.md, "Rules". In a word: commit and stage nothing; one test file at a time, at least 8 GB free commit, each call under a minute, no window, no live kfm, no VM, no process left; `python -I file.py` only; text with doubled backslashes by Write; LF; fix at once only loss of data, a hang, security and faults in everyday use, everything rarer is a line for the ledger; stop and report when something changes what the user sees or the contract beyond this card.
Look whether a name is taken before you give it to a function.

## As built: KB1 (2027-01-01)

`fv.fmarc._change TITLE MAKE` = `_may` (step 2), `_made` (3, 4; MAKE gives only the command and the arguments of `verify`), `_alike` and `_placed` (5, 6). Kfm's side: `fv.fm._plDelete`, `_plAct`, `_plDone`, `_plStill`, `_plSame`.

* The staging folder is private (700) where the runtime shows rights, and plain on Git-bash and MSYS2; on Cygwin a umask alone left the new file writable for its group. `_alike` gives the old rights before the rename.
* The order is rights, identity, rename; the identity is looked at again before each of the 4 tries.
* Whether rights are shown is told per file by `noacl` in `/proc/mounts`, not by the runtime's name. A share counts as "not shown" and `icacls` is asked; FAT has no rights and is not asked.
* A group that is not the user's is refused beforehand only when the folder has another one (on BSD and macOS a new file takes that of the folder); else the comparison decides.
* A link whose target has no name of an archive is refused as a document.
* What is not there yet says `this cannot be done in an archive yet`. F7 refuses a name that differs only in its letters, on Windows and macOS.
* Times (Git-bash, median of 5, one of 50 entries, 1 MB): tar.gz 2.2 s, zip 2.3 s. Five mutants of the list and two for the rights are caught (033, 034).
* No test sets a right of Windows by `icacls`; 034 gives kfm a list of its own instead.

## As built: KB2 (2027-01-01)

`Put` and `Rename` are each a MAKE for `_change`; `_made` gives a rc 3 of MAKE through. Kfm's side: `fv.fm._plPut`, `_plRename`, the question in `_plAct`.

* **`Put PLACE DIR NAMES [replace SEEN]`**: with rc 3 REPLY is all that would be replaced, and kfm gives it back as SEEN. The plugin works it out anew; any difference is rc 3 again, so a Yes stands only for what was in the question.
* What is there already is looked at after the sources were read, in the job, before the tool runs. A name that differs from one in the archive only in its letters is refused on Windows and macOS.
* Two source names that are one name here are refused too. Another size, a file more or less after the reading: `verify` refuses. **Not seen**: a source that is written to while it is packed and keeps its size (the manifest has names, kinds and sizes). For F6 into an archive (KB4) that is not enough: there the times count too.
* A plugin's place typed into the line of F5 is refused: `a plugin's place is not typed here: show it in the other panel; ./ before it makes it a file name`.
* Times (F5 of a file of 20 KB into 50 entries, 1 MB): tar.gz 2.4 s, zip 2.8 s.

## As built: KB3 (2027-01-01)

`Pack FILE DIR NAMES [replace SEEN]`, and `Can pack ''` (the endings that work here) and `Can pack FILE`. Kfm's side: `fv.fm._pack`, `_pkEnds`, `_pkTo`. The job part of `_change` is now `_work TITLE MAKE PLACE`, which `Pack` uses too; `_may` = `_mayin` (the folder) and `_mayon` (the file that is replaced).

* A new name: `_fresh`, `mv -n` into the folder, then a look whether it has moved. What has come under that name meanwhile is never replaced, and a folder of that name takes nothing in. Made with the user's umask in a plain job folder, so it has the rights of any new file there.
* A file that is there: rc 3 and its identity as SEEN, asked by kfm, then `_placed` and `_alike` as for a change; what `_may` refuses is refused before the question. It need not be an archive.
* The box has no history list (names of archives would come into that of F5). The name is literal: `a.txt` is offered as `a.txt.zip`.
* The File menu has one row more: its separators need 22 rows, the short form with `New` begins below 20.
* Times (50 files, 1 MB): zip 1.7 s, tar.gz 1.3 s.

## As built: KB4 (2027-01-01)

Nothing was cut off. Kfm's side: `fv.fm._plMove`, `_plBase`, `_plGone` (into), `_unOut … move` and `_unGone` (out); `_plAct` is now `_plAsk` and the reading of the panels. The plugin's: `_stays`, and the words `move` and `moved`.

* **Into**: `_mvBase` reads what the sources are before `Put`; after a true rc 0 without an Esc `_mvFold`, `_mvDw` and `_mvRmd` delete them, which look at each batch once more right before its `rm`. An Esc that `Put` answered with 0: the archive is changed, all sources stay, and the list says so. A source written to while it was packed stays, also when its size is the same.
* Refused before `Put`: a pipe, a socket or a device, also deep inside; a mount point; a folder that cannot be written or read whole; whatever F6 refuses today.
* **Out**: one `Remove` of the names that are whole in the target, each looked up there again. No panel is read between `Get` and `Remove`; the plugin refuses when its listing is not the one of that `Get`. `Remove` refuses or is stopped: `The files are copied. They are still in the archive: REASON`, and the marks go as after F5.
* Stays in the archive and is told: a link in a zip or 7z (the listing does not say where it leads), an entry that is there twice (only the last comes out, `Remove` would take all).
* No Retry for sources that are left: it would copy them again. ACLs, extended attributes, streams and owners are not kept by an archive, the README says so; no question.
* Mutants, all caught: the sources deleted after rc 1 of `Put` (083), an entry removed that was not placed whole (085, 086), the identity not looked at before the deletion (084).
* Times (Git-bash, 20 KB, an archive of 50 entries and 1 MB): into tar.gz 3.6 s, zip 3.9 s; out of tar.gz 4.1 s, zip 4.4 s. Out is above 4 s because the archive is written and tested anew for `Remove` after everything F5 does.

## The critic (2027-01-01)

One, for the finished code of KB1 to KB4. One finding that had to be fixed: a junction into a zip or 7z on Windows lost where it leads, and F6 deleted it then. `verify` refuses it now (flag `x` of a listing by 7-Zip: a link without data; tarchive 045, fv.fmarc 048). No hang, no security fault. The rare ones are in ledger FM-N66.

## Closed (2027-01-01)

Runs: 53088333913 (KB1 to KB3, with both FreeBSD rows), 53097098031 (all suites of the closing list; red only in kfm test 052, which waited for an F6 that does nothing), 53102080326 (after the critic: Debian, Alpine, macOS, FreeBSD with GNU tools, Git-bash; green). Second tries on Git-bash: 077 and 073, each the runtime's own death (`died:4`).
