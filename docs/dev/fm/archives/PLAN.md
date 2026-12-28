# Archives in kfm, and `tarchive`, the kcl unit under them

Status: **revision 2, 2026-12-26, after critic round 1 (§8); answered by the owner 2026-12-27 (§7).
ON HOLD since 2026-12-27: no stage, A0–A4 included, starts before kfm's plugin contract is ready
(AR-D5).** The owner's request (2026-12-26): work with archive files in kfm as in Total
Commander, probably over a wrapper in kcl. This is the "own plan" that row 10 of
[../PLAN.md §2.4](../PLAN.md) asks for.

## 1. What the user gets (Total Commander's behaviour)

| action | key | result |
|---|---|---|
| open an archive | Enter on `a.zip` | the panel shows its content; the title reads `/home/u/a.zip/docs`; `..` at its top leads back to the folder, the focus on `a.zip` |
| open a file that is an archive by content only (`.docx`, `.jar`, an `.exe` that unpacks itself) | Ctrl+PgDn | the same, read only; Enter keeps its present meaning for these |
| look at a file inside | F3 | that one file is unpacked to a private temporary folder and shown; on a folder: enters it |
| sizes and statistics inside | Space, Ctrl+L | from the listing, nothing is unpacked |
| unpack a part | F5, the active panel in the archive | the marked entries go to the other panel's folder, with conflict questions, progress and cancel |
| unpack whole archives | Alt+F9 on marked archives | a box: where to, each into its own folder or not |
| pack | Alt+F5 on marked entries | a box: the name and the format of the new archive |
| add to an archive | F5, the other panel in an archive | the entries are added to the folder shown there |
| delete, rename, new folder inside | F8, Shift+F6, F7 | the archive is changed |
| move in or out | F6 | as F5, then the source is deleted by the rules of §4.5 |
| test | F9 menu | whole or damaged, with the tool's message |

mintty (Git-bash) sends no Alt+F keys and some desktops keep them, so Alt+F5 and Alt+F9 get their
menu items in the same stage as the action.

## 2. Facts measured

Git-bash, the laptop, 2026-12-26: 7-Zip 23.01, GNU tar 1.35, unzip 6.00. Single runs, small archives
of odd names and one tree of 100 folders with 100 empty files each. "C" = found by the critic, "C+" =
found by the critic and repeated by the supervisor. Linux, macOS, FreeBSD, MSYS2 and Cygwin are
**not** measured: stage A0.

| # | fact |
|---|---|
| F1 | Windows' `tar.exe` (bsdtar 3.8.9) is not usable: making a zip of the odd names ended in a segmentation fault, listing a 7z or a zip left entries out |
| F2 | `unzip` in the C locale turns Cyrillic into `#U041f#U0440…`, in the listing and (C) in the names of the files it writes. kfm's job runner gives every tool `LC_ALL=C` |
| F3 | GNU tar with `--quoting-style=escape` gives one line per entry, whatever is in the name |
| F4 | `7z l -slt -ba -sccUTF-8` gives `Key = value` blocks, names in UTF-8; on Windows `\` between folders and CR LF ends. (C) A line feed in a name is shown as `_`, and on Windows `aux.txt` as `_aux.txt`: such an entry cannot be asked for by its name |
| F5 | `7z l` of a `.tgz` shows only the `.tar` inside: the tar family needs `tar` |
| F6 | `7z x -spd` with a list file left out a name it had been given, status 0: the status proves nothing |
| F7 | An entry `../up.txt`: GNU tar refuses it (status 2), 7z drops the `..`. Neither wrote outside |
| F8 | An encrypted zip with an empty password: status 2, and (C) an empty file is left behind. A 7z with encrypted names is not listed (255 without a password option, (C) 2 with an empty one) |
| F9 | C+: **7z on Windows ignores case.** `7z d a.zip A.txt` deleted `A.txt` and `a.txt`, status 0. With `-ssc` only `A.txt` |
| F10 | C+: **a line of a tar list file can be an option.** The list `-C../outside`, `Big` unpacked `Big` into `../outside`, status 0. With `--null -T` the line is a name |
| F11 | C+: `gzip -dc \| tar -f - --delete ./c/d.txt \| gzip` changes a `.tgz` with no file on the disk between; the owners of the rest stay |
| F12 | C+: `7z d a.zip NAME -u- '-u!NEW.zip'` writes the changed archive to `NEW.zip`; the original is untouched |
| F13 | C+: the runner's way of reading a pipe (`read -t … -n 4096`) is slow: 52 KB in 0.9 s (the critic: 83 KB in 5.3 s), 0.14 s without `-t`. `mapfile` of a file of that size: 0.06 s |
| F14 | C+: today F5 of one file with `…/a.zip` as the target, answered Overwrite, replaces the archive with that file |
| F15 | The cure for F6 (2026-12-27): names given back exactly as 7z listed them, each in double quotes in the list file, all unpacked, zip and 7z. Without the quotes a name with a leading space was missed |
| F16 | (2026-12-27) GNU tar cannot append as a filter (`-r` with `-f -` is refused), so adding to a compressed tar needs an uncompressed temporary one; F11 holds for deleting only |
| F17 | (2026-12-27) `unzip` takes patterns, not names: `a[1].txt` and `star*q?.txt`, escaped with brackets, were not found, in a UTF-8 locale too |

Listing the tree (10 101 entries), without the runner: the tools alone 0.05–0.16 s; 7z's blocks read
by a bash loop 7.1 s; tar's lines by a bash loop 3.7 s; 7z → `awk` → `mapfile` 1.1 s. The parsing
belongs in `awk`, and its output in a file, not in the runner's pipe (F13).

## 3. The unit `kcl/tarchive`

General, usable without kfm. It follows `tdirectory.getStatistics`: a direct call for scripts, and
the command's words for a caller that must stay responsive.

| member (names provisional) | does |
|---|---|
| `tarchive.kindOf FILE` | the format: the name proposes, the first bytes confirm (`.gz` and `.tgz` begin alike, so do `.zip`, `.docx` and `.jar`) |
| `tarchive.can KIND ACTION` | whether list / extract / create / update is possible here; if not, the reason with the package to install |
| `tarchive.list FILE PREFIX` | arrays as `getEntriesInfo`'s (name, kind, size, mtime in seconds, mode), plus the raw name(s) of each entry and a flag: unsafe, encrypted, cannot be named |
| `tarchive.listCommand` / `listRead` | the same in two halves |
| `extractCommand`, `createCommand`, `updateCommand`, `deleteCommand`, `testCommand` | the words for the other actions; the names go into a list file in a folder the **caller** gives and removes |

Rules, each with a test that fails on a mutant:

* **Tools**: `ktool` gets a `tar` family (GNU, as its others; `gtar` on macOS and FreeBSD). The rest
  through 7-Zip (`7zz`, `7z`, `7za`), a zip without it through `unzip` (AR-D3). Windows' `tar.exe` is passed over.
* **Case**: `-ssc` in every 7z call (F9). **Lists**: tar only `--null -T` (F10); wildcards off;
  nothing through `eval`.
* **Locale**: the words carry a UTF-8 locale for the tools that need one (F2), whatever the caller's is.
* **Raw names**: `./a` is shown as `a`, the tool gets what the archive holds; a folder may stand for
  several raw prefixes. An entry 7z cannot be asked for by name (F4) is listed and refused.
* Folders without an entry of their own are added; an entry stored twice in a tar is shown once, the
  last one. Absolute names and names with `..` are listed as unsafe and not unpacked.
* **One call per archive and action**: a solid archive split into batches is decompressed once per batch.
* An encrypted archive never makes the tool ask on the terminal.

### 3.1 Drivers (AR-D6)

One driver per **program**, not per format: 7-Zip alone serves zip, 7z and rar, and `.tar.gz`,
`.tar.xz` and `.tar.zst` differ only in the compression, which is a parameter of the tar driver.

```
tarchive               static class, all that kfm and scripts see
  └─ picks a driver by format and action

TArchiveDriver         abstract: can, listCommand, listRead, extractCommand, createCommand,
  │                    updateCommand, deleteCommand, testCommand
  ├─ TTarDriver        tar and its compressions (GNU tar through ktool)
  ├─ TSevenZipDriver   zip, 7z, rar (read only) and what else 7-Zip reads
  └─ TUnzipDriver      a zip where there is no 7-Zip: list, extract, test
```

* **`tarchive`** holds what is common: `kindOf`, the choice of the driver, unsafe names, folders
  without an entry, entries stored twice, the one form of the listing.
* **A driver** holds what is its program's own: finding it, options, the list file's form (F10, F15,
  F17), the `awk` that parses its output, locale (F2), case (F9).
* The driver is picked **per action**. No driver can do it: `can` gives the reason and the package.
  Example: deleting from `a.zip` without 7-Zip names 7-Zip, while listing it goes through `unzip`.
* One object per driver, made at its first use. Nothing is called on a driver per entry.
* All in the one unit `tarchive`. Driver names are not public: callers use `tarchive` only.
* Tests: one set of checks run for every driver, plus each driver's own traps.

Provisional until A1: the names, and whether `listRead` is the driver's own or a common one over a
common form that each driver's `awk` writes. This section is newer than critic round 1.

## 4. kfm

### 4.1 The panel

* A state per panel: "in archive X, folder Y". The listing is read once, a folder change inside is a
  filter over it. X's identity (device, inode, size, times) is compared at each action.
* What reads panels again after every action (`_reread`, from copy, delete, F7, a command) would throw
  the panel out of the archive today: `_read`, `_refresh`, `_reread`, `_up`, `_swap` learn the state.
* The command line runs in the folder that holds the archive and its prompt says so; Ctrl+X p / t and
  Alt+Enter do not insert names from an archive (`rm` would meet real files of the same names). The
  settings and `--cwd-file` get that folder too.

### 4.2 The gate

Closed by default: a key that is not adapted refuses with a message. Four places need it: the panel's
keys (`_pAct`), the command line's (`_clRoute`), the F keys' commands (`_appEvent`) and the menu
(`_mcmd`). It looks at **both** panels, and copy and move refuse a target that is, or lies below, an
archive open in a panel (F14). K1 tests every key, and F5 / F6 of one item towards an archive's root.

### 4.3 Unpacking

Into the job's staging folder in the target; then kind and size are compared with the listing (F6,
F8), names that fold together in the target are refused before. Then the entries are placed as a move
inside one device. The copy's finish cannot be used as it is: it asks its questions before the copy
and from real source files. So the conflict questions come after unpacking (AR-D4). A hard link is
unpacked with its first name.

### 4.4 Changing an archive

The original is not touched until the end:

1. The new archive is written to the staging folder beside the real file: 7z by F12, tar by F11. Never
   through unpacked files: owners, modes and names would be lost. Space: about one archive more.
2. It is tested, **and its listing is compared** with the old one plus or minus what was asked (the
   test alone passes in F9's case).
3. The original's identity is checked once more, right before the rename; changed meanwhile: refused.
   The mode is put back.

A link: the real file is changed, the link stays. Read only for kfm: files without write permission,
hard-linked files, archives in volumes, `.docx` / `.jar` / `.apk` / `.exe` and the like, rar.

### 4.5 Move (F6)

* Out: only entries placed and compared are deleted from the archive; never a skipped or failed one.
* In: a source is deleted only after the new archive has replaced the old one, and only if the source
  is still the file that was packed.

### 4.6 Rejected

Unpacking the whole archive at Enter: a look into a 5 GB archive would write 5 GB first, and changes
would not get back into it.

## 5. Stages

As [../PLAN.md §11](../PLAN.md): one subsystem and one concern each, about 300 lines, tests, CI, a critic
after the core ones.

| stage | content | core |
|---|---|---|
| **A0** | probes on all CI rows in the runner's environment: tools, options, F1–F14, links, old zips with non-UTF-8 names; the packages (7-Zip, unzip, zip, GNU tar) added to CI, with a table of the rows where each format must run and may not skip | — |
| **A1** | `ktool`'s `tar` family (done, kkore c811ebd); `tarchive`: kind, the abstract driver and the three drivers' `can` and listing (§3.1) | yes |
| **A2** | `tarchive`: extract, test, the comparison with the listing | yes |
| **A3** | `tarchive` with tar: create, add, delete | yes |
| **A4** | `tarchive` with 7-Zip : create, add, delete, rename | yes |
| **K0** | the job runner: a private temporary folder, a listing batch whose output is a file (F13), cancel | yes |
| **K1** | kfm: the panel state and the gate; Enter, Ctrl+PgDn, `..`, sort, marks, search, Space, Ctrl+L | yes |
| **K2** | F3 inside, test | — |
| **K3** | F5 out: unpack, compare, place, questions | yes |
| **K4** | Alt+F9 and its menu item | — |
| **K5** | Alt+F5 and its menu item; F5 into an archive | yes |
| **K6** | F8, Shift+F6, F7 inside | yes |
| **K7** | F6 in and out | yes |
| **K8** | key list, manual, speed rows, the live check list | — |

**On hold (AR-D5).** Archives become kfm's first plugin, so §4.1, §4.2, K1 and maybe K0 are to be
rewritten for the contract before the first stage starts. A0 has a probe script, but no CI row has
run it yet.

A0–A4 do not touch kfm. The K stages build on the runner and the tree compare that ledger FM-N24 moves
to kcl, and each has a cancel, so FM-N23 (kfm's shell ended by a Hangup near a cancel, cause not known)
is to be looked at before K0.

## 6. Defaults (the owner may change any)

* Enter opens zip, 7z, rar and the tar family; other archives by Ctrl+PgDn, read only (§4.4).
* No GNU tar (macOS, FreeBSD, Alpine as installed): the tar family says which package to install, as
  kcl does for its other GNU tools.
* An encrypted archive: names are shown where they can be, unpacking says "encrypted" and does nothing.
  A password box comes later: a password given to 7z as an argument is visible in the process list.
* An archive inside an archive, and F4 inside: later.

## 7. Owner decisions (2026-12-27: "all as recommended")

| # | decision | not chosen |
|---|---|---|
| AR-D1 | **Replaced by AR-D5 the same day.** Order: `tarchive` (A0–A4) now; the kfm stages (K0–K8) after FM-N24, so after main → 25a → 25b → FM-N24 (FM-D22) | the kfm stages right after main; all of it after FM-N24 |
| AR-D2 | **How far**: unpack, then pack, then change inside, F6 too (K0–K8 all) | no changes inside; reading only |
| AR-D3 | **Zip without 7-Zip**: `unzip` for reading and unpacking; packing and changing need 7-Zip | `zip` for packing too; 7-Zip only |
| AR-D4 | **Conflicts at unpacking** are asked after unpacking to the staging folder, before anything is placed | asked before, from the listing |
| AR-D5 | **Order** (2026-12-27, later than AR-D1): 25a → 25b → FM-N24 → the plugin contract together with the Alt+Down history → archives, `tarchive` (A0–A4) included | the CI probes and `tarchive` now, in parallel with the contract |
| AR-D6 | **Drivers** (2026-12-28): behind the static class `tarchive` one driver class per program, over an abstract `TArchiveDriver` (§3.1) | one flat class; a class per format |

## 8. Critic round 1 (2026-12-26, read only, Git-bash)

Verdict: the direction is sound, K1, K2 and A3 of revision 1 were not ready. Taken over: all seven S1
findings and the S2 findings; revision 1's K2 and K4 were split and K0 added. Repeated by the
supervisor: F9–F14. Not checked by anyone yet: rar, zstd, solid 7z, old zips with other code pages, a
full disk, a cancel during a change, every system but Git-bash.
