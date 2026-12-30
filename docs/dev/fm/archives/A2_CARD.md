# Card A2: `kcl/tarchive` — unpacking, testing, the comparison

Read first: [PLAN.md](PLAN.md) §2 (F1–F31), §3, §3.1; `kcl/tarchive` as it is (unit, README, tests); [A1_CARD.md](A1_CARD.md);
[ttreecmp](../../../../ttreecmp/README.md) (the manifest: the comparison is **its** work, not new code here); [tjob](../../../../tjob/README.md) (`add`, `stage`, `folder`).

Two parts, each reviewed and committed by the supervisor before the next one starts:

* **A2a** `pick`, `manifest`, and `extractJob` / `testJob` with GNU tar.
* **A2b** the same two with 7-Zip and `unzip`; README.

## The members

All static, answering as the others do (`RESULT`, rc 1 with the reason, rc 2 malformed). None starts the tool: the caller runs the words, as a job or by itself.

| member | answer |
|---|---|
| `pick PREFIX KIND SEL P` | which entries can be unpacked. PREFIX: the arrays of `list`; SEL: an array of indexes into them, a folder stands for all that is below it; KIND: the archive's. Into `P_take` the indexes to unpack, `P_skip` those left out, `P_why` a letter for each of these, `P_help` the entries that are needed beside them (hard links, below). `RESULT` = how many in `P_take`. No process |
| `extractJob FILE PREFIX P DIR LISTS WORDS` | WORDS = the words of one command that unpacks `P_take` and `P_help` into DIR, with their folders. DIR: an existing **empty** folder, absolute. LISTS: an existing private folder of the caller's, absolute, not in DIR; the name lists are written there, the caller removes them |
| `manifest PREFIX P SEL ROOT M` | the manifest of `ttreecmp` of what must be in ROOT afterwards: item k = SEL[k], `M_r[k]` = ROOT/name, its entries those of `P_take` below it. The caller then runs `ttreecmp.read` over DIR/name of each and `ttreecmp.compare`. (Changed in A2a: ROOT stands for the archive as the source, its own path is good for it; with DIR ttreecmp takes each item for its own copy.) No process |
| `testJob FILE WORDS` | WORDS = the words of one command that reads the whole archive and writes nothing. Status 0: whole; else the tool's words are on stderr |

`can KIND extract` / `can KIND test` already answer; they must be true now.

**Status.** The command's status is the tool's, but it proves nothing (F6): the README says that only the comparison does.

## `pick`

One pass over the arrays (they stand by folder, a folder before what is in it). Left out, first letter that fits:

| letter | |
|---|---|
| `u` | unsafe |
| `e` | encrypted |
| `n` | cannot be asked for by its name with the driver that does it |
| `o` | kind `o` (device, pipe): never made |
| `h` | a hard link whose first name is left out, not there, or no file |
| `b` | a folder of which nothing can be unpacked, where the tool cannot be asked for a folder without what is in it |

* **Never more than asked for**: a tool that is given a folder unpacks what is in it, the refused entries too. tar: every entry by its own name with `--no-recursion` (measure that it holds for `-x`
  with `-T`). 7-Zip and unzip: only entries that have nothing below them; the folders come with them.
* **Hard link** (F22): its first name goes into `P_help` when it is not picked itself. A chain (a hostile archive) is followed with a limit, else `h`.
* An index twice in SEL, or an entry and a folder over it: taken once. For `manifest` such a SEL is rc 2 (ttreecmp wants items apart).

## The tools

* **All**: no question on a terminal, no option out of the user's environment (`TAR_OPTIONS`, `UNZIP`, `UNZIPOPT`, `ZIPOPT`), no name as an option, no pattern. One call per archive (`unzip`: as many as the
  argument list needs, it reads no archive twice for that). **One line per entry on stdout** where the tool can, for a progress "N of M"; what the tool complains about on stderr.
* **tar**: `-x --force-local --null -T LIST` (F10, F21), names from `_raw`, no `-P`, `--no-same-owner --no-same-permissions` (no set-uid file and no foreign owner out of an archive, also for root: measure what each mode becomes),
  `--delay-directory-restore`. A folder of mode 0555 or 0000 in the archive: what is on the disk afterwards, can it be compared and removed? Report.
* **7-Zip**: `x -spd -ssc -p -y`, list file in UTF-8 with each name in double quotes (F15), `-scsUTF-8`, `--`. A name that has a `"` itself: measure; when no form works it is `n` here. Native Windows: F20, for the archive, `-o` and the list.
  The locale as in the listing (F19); **no** `TZ=UTC0` here: a local time in a zip must become that time on the disk.
  **It renames on Windows, status 0** (A1's critic, 23.01): `aux.txt` becomes `_aux.txt`, `e.` `e_`, `d.\x` `d_/x`, `c<01>d` `c_d`; so `aux.txt` and `_aux.txt` meet in one file. Such an entry is `n` in `pick`, by a rule on the name
  (reserved names with any extension, a dot or blank at the end of a part, control characters), for the native 7-Zip only.
* **One program for both**: what lists a zip also unpacks it (two zips one behind the other: 7-Zip sees the first, the own directory refuses). Where 7-Zip has come or gone between the two calls, `extractJob` is rc 1.
* **unzip**: names as arguments by `xargs -0`, escaped by F29, a leading `-` as `[-]`; UTF-8 locale; `-o`, and a dummy password so that it never asks. The archive's own name is a pattern for it too: test `a[1].zip` and `a*.zip`.
  busybox's `unzip` is none: `can` says so, with the package.
* **Links** are made as links. Nothing is written through one: what is below a link is `u`. Test with a tree whose link leads to a folder outside with a file of the same name in it: the outside stays as it was (tar, 7-Zip, unzip; the same entry once as link and once as folder).
* **testJob, tar**: the whole archive read through the decompressor, **and** its last 512 bytes are zeros: so a tar cut off between two entries, which the listing takes for whole, is found here.

## Tests

* The round trip, for every driver and kind the row has: the odd names of `tar_testlib.sh`, packed, listed, a part picked, unpacked, `ttreecmp.compare` says complete, and nothing else is in DIR. Contents compared by `cmp`.
* Each letter of `P_why`; never more than asked for (a folder with a refused entry in it: the refused one is not on the disk).
* Hostile: `..`, absolute, through a link, hard link to an absolute name and to `..`, a chain and a ring of hard links, an entry twice (file, then link; link, then folder), a name that is an option in a tar list (F10) or begins with `@` or `-`, names that fold together (`CASE` / `case`) on Windows and macOS: the comparison must say not complete.
* A lying archive: another size than the listing says, cut off in the data: the comparison finds it, status 0 or not.
* 10 000 entries: `pick` and `manifest` timed on CI only.
* Every rule above has a test that fails when the rule is taken out; name the mutants.

## Checks and limits

* The laptop is short of memory: **one test file at a time**, nothing beside it, no loop under load, a time limit on every run, free commit (`Win32_OperatingSystem.FreeVirtualMemory`) of 8 GB before a batch, small archives only. A result with a failed fork does not count.
  Large archives, loops, other systems: the supervisor puts them on CI; name them in the report.
* Scripts of yours: `set -u`, `${T:?}`, everything in a folder of your own, never a write under `/`, `/usr`, `/bin`. **A test of a hostile archive unpacks into a folder of the test, two levels deep**, so that a hit lands in the test's own folder. Python: a file with `-I`, never stdin or `-c`.
  Doubled backslashes collapse in the Bash tool: use the Write tool. After each run no process of yours is left.
* Do not commit, push or touch the index. Leave `fv.fm/*`, `docs/dev/fm/plugins/*`, `CHANGELOG.md` alone: other sessions work there.
* About 300 lines of code per part; stop and report above 450, when a rule here contradicts what a tool does, or when a fact of PLAN §2 does not hold.
* The report: what is built, what was measured, mutants, what differs from this card and why, what was not checked, what CI has to run.
