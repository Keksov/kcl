# Card A3: `kcl/tarchive` — a tar created, added to, deleted from

Read first: [PLAN.md](PLAN.md) §2 (F10, F11, F16, F21, F22, F32), §3, §3.1, §4.4, §4.5; `kcl/tarchive` as it is (unit, README, tests: what A2 built and what its critic changed);
[A2_CARD.md](A2_CARD.md) ("Checks and limits" there holds here word for word); [ttreecmp](../../../../ttreecmp/README.md) (the manifest); [tjob](../../../../tjob/README.md).

GNU tar and the programs of the compressions only. 7-Zip is stage A4: the members must fit it, but its driver answers "not there yet". Two parts, each reviewed and committed by the
supervisor before the next one starts:

* **A3a** `createJob`, `deleteJob`, `verify`.
* **A3b** `addJob`; README.

## The rule over all

**The archive that is there is never written to.** Each command writes a **new** file OUT; the caller compares, and only then puts it in the place of the old one (kfm's stage, not this one).
What may not happen, worst first: an entry that was not asked for is lost or changed; a source is reported as packed and is not in OUT whole; OUT looks good and is not.

## The members

All static, answering as the others do (`RESULT`, rc 1 with the reason, rc 2 malformed). None starts the tool. KIND, PREFIX, SEL, LISTS, WORDS as in A2. OUT: an absolute path, nothing is there yet, its folder is.

| member | answer |
|---|---|
| `createJob KIND DIR NAMES LISTS OUT WORDS` | WORDS = the words of one command that packs NAMES (an array: names in DIR, plain ones without a `/`) with all that is below them into the new archive OUT |
| `deleteJob FILE PREFIX SEL LISTS OUT WORDS` | the same for FILE without the entries of SEL (indexes into the arrays PREFIX of `list`; a folder stands for all that is below it) |
| `addJob FILE PREFIX DIR NAMES INTO M LISTS OUT WORDS` | the same for FILE with NAMES of DIR put into its folder INTO (`''`: its top); M: the manifest (`ttreecmp.read`) of these sources, in the order of NAMES. An entry of FILE that has the name of a new one is replaced, not stored twice |
| `verify OLD GONE NEW ADDED INTO` | rc 0: the listing NEW is the listing OLD without the entries GONE (indexes, as SEL) and with ADDED, a manifest of `ttreecmp` of the sources (`''`: none), below INTO. rc 1: RESULT names the first difference. No process |

`can KIND create`, `add`, `delete` must be true now for the kinds of tar.

**Complete** is: the command's status is 0, **and** `testJob` of OUT has status 0, **and** `verify` has rc 0. The README says so, with an example as the one of "Unpacking".

## Reading and packing

* Names by `--null -T` with `--verbatim-files-from --no-unquote`, never as arguments; `--force-local`; no options out of the environment; `LC_ALL=C`; stdin left alone; no question.
* **A link is packed as a link** (no `-h`), a folder with all that is in it, an empty one too. Name the format (`--format=gnu`) and say in the README what it loses.
* A source that cannot be read, is gone, or changes while it is read: status not 0. **A socket is left out with status 0**: `verify` must find that; show it.
* OUT below one of NAMES: refused before (compare folders by `-ef`, not by their names).
* A name twice in NAMES, an empty array, a `/`, `.` or `..`: rc 2.
* The compression runs in our sh text as in A2 (`__TAR_SH_ARC`): tar's status, the program's status and the writing of OUT all count. A full disk must be a failure: test with a small limit (`ulimit -f`, where it works) or a fake program.
* OUT is made without overwriting anything (what appears there in the meantime is a failure, not lost). A command that fails or is ended may leave a part of OUT: the README says that the caller removes it.
* Windows' runtimes: what do links, names with the private characters U+F0xx, and modes become in the tar? Report.

## Deleting

Not by `tar --delete` (changed 2026-12-31, F47): our own reading of the tar's blocks finds where each entry begins and ends, `tar -tR` must agree on every one of them, and the kept parts
are copied byte for byte. For a compressed one no file on the disk between, where the system can read an exact number of bytes from a pipe.

* **Exactly the entries of SEL and what is below them**; `./a` and `a`, one in the listing, both go; no folder standing for more than the listing has below it. An entry stored twice: all of its copies go.
* **A hard link whose first name is deleted would lose its data.** Where a link outside of SEL needs an entry of SEL, `deleteJob` is rc 1 with the reason and both names. No attempt to repair it.
* An unsafe entry (`../x`, an absolute one) can be deleted. What `list` leaves out (an empty name, `.`) stays as it is.
* All entries deleted: what is OUT then, can it be listed and tested, can one be added to it?
* Test with entries of 0, 511, 512, 513 and 10240 bytes, long names (`././@LongLink`), pax headers before an entry, a sparse file, global headers (kept), tars whose blocking factor is not 20, data behind the end (dropped), cut-off and damaged ones (refused), and an entry deleted at the front, in the middle and at the end.
  **The kept entries must be the same bytes, headers too**: compare by `cmp` of the parts, not only by listing.
* The time of a name list that is long: 5 000 of 10 000 names, on CI.

## Adding

(Changed 2026-12-31, after A3a.) No `-r`, and no uncompressed copy on the disk: **the parts that stay, copied as in `deleteJob` but without an end, and right behind them what
`tar -c` writes** (the format, the list and the words of `createJob`), all through one program of the compression into OUT. Each status counts: the map, the copying, `tar -c`, the program, the writing.

* What is replaced is worked out from M, not from the disk: `addJob` starts no process for it, and `verify` must expect the same. One function for both. What appears in a source after M was read
  is then found by `verify`; show it. M that does not fit NAMES (another number, other last parts of the paths), or that says a source is gone or was not read whole: rc 2, rc 1.
* INTO by `--transform` (flags: names and targets of hard links, not those of links), or another way: whichever puts odd names (`[`, `&`, `\`, `,`, `|`, a line feed) right. INTO is a folder in the
  listing, with an entry of its own or without one; anything else, and an unsafe one: rc 1. `./d` in the archive: the listing must show one folder `d` afterwards.
* A global header of pax in the old part holds for what comes behind it, so also for new entries. Measure what GNU tar and 7-Zip make of a `mtime`, `path` or `uid` in one; where it changes a new
  entry, the command refuses (a `comment`, as of `git archive`, is harmless and must work).
* An empty archive (only its end) can be added to; nothing replaced is the common case, and then no list of 10 000 names is searched.
* **Replacing**: a new file over an old file, a folder over a folder (the entries below are merged: one of the same name is replaced, the others stay), a file over a folder and a folder over a file (the old one goes with all below it), a new one over the first name of a hard link: as in "Deleting", rc 1.
  Where the file system takes `A` and `a` for one name the archive does not: they stay two; README.
* New entries are placed at the end; what was there keeps its order.

## `verify`

* Of the kept entries every field of the listing must be the same (name, kind, size, time, mode, link, flags, raw name); of the added ones the name, the kind and a file's size, as ttreecmp compares them. Nothing more in NEW, nothing less.
* A folder without an entry of its own is there only for what is below it: it may come and go with that.
* Reads the arrays only; 100 000 entries without a fork, no loop of the square. Two listings that differ only in what a mutant of tar would do (one entry less, one byte less, another mode) are told apart: a test for each field.
* Say in the README what it cannot see: the contents. A changed byte in a file of the right size: only `testJob` of a compressed one, and the byte comparison of our tests.

## Tests

* Round trip for each compression the row has: a tree of the odd names of `tar_testlib.sh`, links, hard links, modes, empty folders and files; created, tested, listed, verified; unpacked with A2's members and compared by `ttreecmp` and `cmp`. Deleted from and added to, the same.
* Each rule above has a test that fails when the rule is taken out; name the mutants. The fake programs of A2 for the statuses (tar fails, the program fails, both, neither).
* Archives of others: made byte by byte by `th` (ustar, gnu, pax), as in A2.
* bash 5.1, dash and busybox `sh`, mawk and BSD awk will run it on CI: write for them.

## Limits

About 300 lines of code per part; stop and report above 450, when a rule here contradicts what a tool does, or when a fact of PLAN §2 does not hold. "Checks and limits" of A2_CARD: the laptop's memory, one test file at a time, no git, no files of other sessions, no process left.
The report: what is built, what was measured, mutants, what differs from this card and why, what was not checked, what CI has to run.
