# Archives in kfm, and `tarchive`, the kcl unit under them

Status: **revision 4, 2026-12-31 (§4.1, §4.2 and K1 rewritten for the plugin contract; its critic worked in, §8.1): `tarchive` is complete: stages A0 (§2.2), A1 (§2.3), A2 (§2.4), A3 (§2.5) and A4 (§2.6, §2.7, [A4_CARD.md](A4_CARD.md)) done. The hold of AR-D5 is over for `tarchive`
(A0–A4): the owner approved the plugin contract and "tarchive at once" (AR-D7; [../plugins/PLAN.md](../plugins/PLAN.md) PL-D11, PL-D12).
K0, the plugin stages up to P3, K1 ([K1_CARD.md](K1_CARD.md)), KA ([KA_CARD.md](KA_CARD.md)), KB ([KB_CARD.md](KB_CARD.md)) and KC are done, closed 2027-01-01: the plan is built. Left: the owner's live check, part 11 of [../live/LIVE_FM.md](../live/LIVE_FM.md).** The owner's request (2026-12-26): work with archive files in kfm as in Total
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
in §2.2: stage A0, 2026-12-30.

### 2.1 The laptop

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

### 2.2 Every CI row (stage A0, 2026-12-30)

[probes/arcprobe.sh](probes/arcprobe.sh), 13 rows (8 Linux, macOS, FreeBSD, Git-bash, MSYS2, Cygwin; runs 52733771166, 52734011197,
52734422616). GNU tar 1.34 / 1.35 everywhere (macOS, FreeBSD: `gtar` from the packages). 7-Zip 21.07 to 26.06, and the old **p7zip**:
15.14 Cygwin, 17.05 MSYS2, 16.02 as `7z` on Ubuntu 22.04 beside a `7zz`. F1, F3 to F12 and F16 hold on every row that has the tool.

| # | fact |
|---|---|
| F18 | **7z: one name in the list file that is no UTF-8 fails the whole call**, status 7, nothing unpacked. As an argument the name works on Linux and FreeBSD (Ubuntu's new `env` and `timeout`, uutils, refuse such an argument) |
| F19 | p7zip (MSYS2, Cygwin) needs a UTF-8 locale to **write** names: in the C locale `Пр.txt` became `??.txt`. 7-Zip itself does not care |
| F20 | Git-bash rewrites the arguments of native programs: `-u!/c/dir/new.zip` gave **status 0 and no file**. Works: a relative name, or `MSYS2_ARG_CONV_EXCL='*'` with every path as `C:/…`. MSYS2's and Cygwin's own 7z take `/c/…`, and refuse `D:/…` for `-o` |
| F21 | GNU tar takes `C:/x.tar` and a bare `a:b.tar` for a remote host (status 128); `--force-local` cures it |
| F22 | tar: a hard link asked for alone fails (status 2) when its first name is not there; the listing says it: `h`, `NAME link to FIRST` |
| F23 | 7z packs a link as **a copy of the file** unless `-snl` is given; p7zip packed a link named as an argument as a text file, with `-snl` too |
| F24 | A line feed in a name: 7-Zip shows `_`, p7zip writes it as it is, so the block gets a foreign line. Native 7z on Windows shows the characters Windows cannot have (`"`, `*`, `?`, tab, line feed) as U+F000 + code, and the runtime shows them right on the disk |
| F25 | `7z rn` with `-u- -u!NEW` changes the **original** on MSYS2's p7zip. `d`, `u` and `rn` on a copy, in place: right on every row |
| F26 | Times: 7z honours `TZ=UTC0` but not the native one on Windows (local time) |
| F27 | **`unzip` is four programs**: Info-ZIP, Debian's / Ubuntu's, Apple's, FreeBSD's own (no `-Z`). A name flagged UTF-8 in an archive "made on DOS/Windows" is garbled, **on the disk too**, by all but Fedora's, FreeBSD's and the newest Ubuntu's; Apple's cannot create it. "Made on Unix": right everywhere, with a UTF-8 locale |
| F28 | `unzip` drops control characters and bytes that are no UTF-8 from the names it writes (`tab<TAB>here` becomes `tabhere`, status 0); MSYS2's writes `*`, `?`, `"` as `_`; FreeBSD's makes a folder of a `\` |
| F29 | **`unzip a.zip 'a[1].txt'` unpacks `a1.txt`**, status 0: a name is a pattern. `\[ \] \* \? \\` work everywhere; `-dash` is the option `-d ash`, `[-]dash` is the name |
| F30 | The zip's own directory (its last part), read by `od` and `awk`, gives the exact names, sizes, modes, flags and the system it was made on, on every row |
| F31 | A link that leads out of the folder: 7-Zip does not make it, native 7z on Windows and `unzip` do; no tool wrote through it in the same call |

Listing the tree (10 101 entries), without the runner: the tools alone 0.05–0.16 s; 7z's blocks read
by a bash loop 7.1 s; tar's lines by a bash loop 3.7 s; 7z → `awk` → `mapfile` 1.1 s. The parsing
belongs in `awk`, and its output in a file, not in the runner's pipe (F13). On CI, 5051 entries (1516 on Windows): tar 8 to 81 ms,
7z 18 to 227 ms.

### 2.3 From stage A1 (CI runs 52792830423, 52799193521, 52800629144, 52804020402)

| # | fact |
|---|---|
| F32 | One name of many folders costs its length squared: a `.tar.gz` of 145 bytes listed as 4 MB. So `list` has limits (4096 bytes a name, 64 MiB of names, 1 000 000 entries) and refuses beyond them |
| F33 | 7-Zip 21.07 and p7zip 16, 17 write a bare `UT` in `Characteristics`, newer ones `UT:M…`; p7zip 15.14 has no such line in a zip, so it does not say which times are exact |
| F34 | Bytes behind a zip: `Warnings: 1` stands behind the sum of `7z l`, status 0. Two zips one behind the other: 7-Zip lists the first, a reader of the last directory the second |
| F35 | Names that are no UTF-8: 7-Zip shows U+EF80 and on, macOS' also U+FFFD, p7zip takes the bytes for Latin letters (`ÿ`) |
| F36 | `%z` of macOS' `strftime` is wrong for some years (Lord Howe 1980, Casablanca 1984); the clock's fields are right |
| F37 | Native 7-Zip renames when it unpacks, status 0: `aux.txt` to `_aux.txt`, `e.` to `e_`, a control character to `_` |
| F38 | Six shells side by side on five systems, over 20 000 listings: none incomplete. 10 101 entries: 0.2 to 1.9 s with all; 101 001: Linux 2 to 4 s, macOS 8 to 23 s |

### 2.4 From stage A2 (CI runs 52818263743, 52820092035, 52831442247, 52840053677)

[probes/arcprobe.sh](probes/arcprobe.sh) is that of A0; the one of A2 (what 7-Zip and unzip make of names, links, modes and damage) was not kept in the repository.

| # | fact |
|---|---|
| F39 | **GNU tar lets a damaged compressed tar pass**: it stops at its end mark, and an unpacker that has more behind it never gets to its check sum (400 KB of zeros: always; less: by chance). So the unpacker runs beside tar, not under it |
| F40 | Fedora's GNU tar takes the names of `-x` for patterns: `--no-wildcards` |
| F41 | Info-ZIP's unzip makes its links at the end of a call; a second call (`xargs`) writes through them where two names are one file: links are asked for last |
| F42 | FreeBSD's unzip calls a zip without its directory whole |
| F43 | 7-Zip up to 23.01 unpacks nothing when one name in its list has a character beyond U+FFFF; 24.09 and later do |
| F44 | 7-Zip 25.01 and later put the target folder in front of an absolute link's target; the comparison does not see that |
| F45 | MSYS2's runtime makes no link to nothing (`nativestrict`); tar reports it, unzip only on stderr |
| F46 | A wrong check sum leaves a file of the right size: status not 0, and nothing for the comparison |
| F47 | (A3, GNU tar 1.35 of Git-bash and Cygwin) **`tar --delete` as a filter is not safe**: with pax sparse files it crashes or loses entries with status 0; it always drops a pax global header (the commit id of `git archive`); of a folder with a size it takes the next entry too; a cut-off or damaged archive comes out as a whole one. F11 holds only without these. So `deleteJob` copies the kept parts itself |

### 2.5 From stage A3 (CI runs 52863058384, 52876590050, 52898659046, 52902532088)

| # | fact |
|---|---|
| F94 | **A tar can be read in two ways** (found by the critic): with two pax headers in a row, a size in pax for a hard link, a size in a global header and the like, our reading and GNU tar's parted, and an entry that stays was changed with all three checks saying yes. Now the size of each entry is held against the one tar prints, and what stays unclear is refused. No program is known that writes such a tar |
| F95 | The tar of Ubuntu says 0 as the size of a folder whose header has one, since its security updates of 2026; other tars print the size. No tar takes data for it |
| F96 | A global header of pax holds for entries that are put behind it: GNU tar gives them its `mtime`, `path`, `uid`. So adding is refused there, but for a comment and a label |
| F97 | Ubuntu's `busybox awk` is built without math: `^` ends it. FreeBSD's and macOS' `cmp -n` says 1 when the lengths differ |
| F98 | On Windows a program that writes into a pipe which nobody reads may hang: each text reads its pipe to the end, also when its awk has ended early |
| F99 | A folder `Docs` put beside a file `docs` cannot be unpacked on Windows and macOS: refused beforehand, with both names |

### 2.6 From stage A4a (CI run 52902540770)

F48 to F93, what 7-Zip does when it changes a zip or a 7z, are in [A4_FACTS.md](A4_FACTS.md); F100 to F112, of a second probe (run 52905626133), in [A4_FACTS2.md](A4_FACTS2.md).

### 2.7 From stages A4b and A4c (CI runs 52913533668, 52921113536, 52932663162, 52938262312, 52951355495, 52954770047)

| # | fact |
|---|---|
| F113 | **7-Zip for Windows gives the names in the list of `d` the letters of what is on the disk, seen from where it runs, also with `-ssc`** (found by the critic). With a `C:\Windows` an entry `windows/v` was not found, status 0; `a` and `rn` then put a second one beside it, and all three checks said yes while the old file was unpacked. So `d` and `rn` run in an empty folder of the command's own, and a name that is there more than once has the flag `t`, which `verify` refuses |
| F114 | **bash 5.1 expands the key in `${x[a["$k"]]}` once more**: a source called `$(cmd)` ran cmd (run 52936626866; 5.2 and 5.3 do it right). Written `${x[${a["$k"]}]}` now; check D of kcl/tests/002 looks for it in all units |
| F115 | p7zip waits for ever at a file that it cannot read when it makes a zip; with `-mmt=1` it ends with status 1 at once, and takes about twice the time (run 52923356089). A pipe still holds it. Other 7-Zips never hung |
| F116 | `conin$` on top is the keyboard for 7-Zip for Windows: an endless wait. `conout$` fails |
| F117 | An entry of a zip whose time of DOS is 0 (Go's archive/zip) gets 1980-01-01 0 h from every 7-Zip at `rn`, a time of DOS without a zone (run 52952732826) |
| F118 | p7zip on macOS writes composed letters (`ё`, `й`, `ü`) taken apart when it unpacks; 7-Zip does it right |
| F119 | FreeBSD: `find -readable` is wrong with relative paths, and its sh ends the script at a `<` that fails. bash 3.2 as sh of macOS expands `{a,b}` in a nested `"$( )"`. BSD awk wants parentheses in `print (a == b ? x : y)`. The `timeout` of uutils refuses arguments that are no UTF-8 |
| F120 | 7-Zip deletes with a file what the archive has "below" it: refused beforehand |
| F121 | 7-Zip up to 21.07 and p7zip make a time of DOS out of one of Unix at `rn`; in a zone with a summer time it is an hour off, and `verify` refuses the new archive |

## 3. The unit `kcl/tarchive`

General, usable without kfm. It follows `tdirectory.getStatistics`: a direct call for scripts, and
the command's words for a caller that must stay responsive.

| member | does |
|---|---|
| `kindOf FILE` | the format: the name proposes, the first bytes confirm (`.gz` and `.tgz` begin alike, so do `.zip`, `.docx` and `.jar`) |
| `can KIND ACTION` | rc 0: ACTION (`list`, `extract`, `test`, `create`, `add`, `delete`, `rename`) works here; rc 1 and the reason with the package to install |
| `list FILE PREFIX` | the whole archive into the arrays `PREFIX_name _kind _size _mtime _mode _ld` of the contract's `Read` ([../plugins/PLAN.md](../plugins/PLAN.md) §3.3), names with their folders, plus `_raw`, `_link` and `_flag` (`u` unsafe, `e` encrypted, `n` cannot be named, `h` hard link, `v` a folder without an entry of its own, `w` a folder that was a link or a file by an earlier entry) |
| `listJob`, `listRead` | the same in two halves for a caller with a job of [tjob](../../../../tjob/README.md): the words that write the parsed listing to a file, and the reading of that file |
| `folder PREFIX DIR OUT` | what one folder of a listing holds, without a tool: what a panel shows |
| `extractJob`, `testJob`, `createJob`, `addJob`, `deleteJob`, `renameJob` | the words of the other actions; name lists go into a folder the **caller** gives and removes |

Rules, each with a test that fails on a mutant:

* **Tools**: `ktool` gets a `tar` family (GNU, as its others; `gtar` on macOS and FreeBSD). The rest
  through 7-Zip (`7zz`, `7z`, `7za`), a zip without it through `unzip` (AR-D3). Windows' `tar.exe` is passed over.
* **Paths**: `--force-local` in every tar call (F21); 7z's by F20, through one helper.
* **unzip never lists** (F27): a zip without 7-Zip is listed from its own directory (F30). It unpacks a name only when it is plain: no
  control character, no `\`, on Windows none of `"*?<>|:`, and beyond ASCII only "made on Unix" and valid UTF-8 (F27, F28). Any other
  entry is shown with its right name, flagged `n`, and the reason names 7-Zip.
* **Case**: `-ssc` in every 7z call (F9). **Lists**: tar only `--null -T` (F10); wildcards off;
  nothing through `eval`.
* **Locale**: the words carry a UTF-8 locale for the tools that need one (F2), whatever the caller's is.
* **A hard link** is asked for with its first name (F22).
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

### 4.1 The plugin `arc` (revision 4)

Archives are kfm's first plugin, a **list plugin** of the contract ([../plugins/PLAN.md](../plugins/PLAN.md) §3, §4, approved as PL-D11). What revisions 1 to 3
planned for the panel is there since P1a to P3: the panel's state, `D[N]` = `/dev/null/arc` with the real folder in `BASE[N]`, Ctrl+U, marks, sort, search, the
history, Ctrl+D, the prompt and the settings in the base folder. So K1 is one new unit, a row in the registry and what starts it.

The unit `fv.fmarc`, class `TFmArchive : TFmPlugin` (names provisional), loaded at the first archive. It keeps for each object: the file, its kind, its identity and the
listing (the arrays of `tarchive`, under a name made from `$this`; `Close` unsets them). Two panels on one archive have two objects and two listings.

**A place** is `arc:FILE//FOLDER`, FILE the full path of the archive as the panel had it, FOLDER the folder in it, empty at the top: `arc:/home/u/a.zip//docs/img`.

* **The last `//` that is not at the very beginning parts the two** (`//host/share/a.zip//docs`): a folder's name in a listing never holds one. A place that the plugin gives always
  has it.
* In such a text `%` and every control byte (01 to 1F and 7F, by `LC_ALL=C`: in UTF-8 U+0085 is one too, and would not come back) are `%XX`, in both parts; a `%` that no two capital hex digits follow, and `%00`, are refused. So a place is one line, whatever
  the names are, and nothing in it is ever expanded.
* **A FOLDER that begins or ends with `/`, or has an empty part or a part `.` or `..`, is refused** by `Open` and `Read`: a typed `arc:/x/un.tar//..` would else list what the plugin hides (below).
* **Without such a `//` the text is the plain path of a file, taken as it is**, no `%` decoded (on Windows a `\` in it is read as `/`, as `cd` to a folder does). That is what kfm gives when Enter opens a file, so kfm need not know the form of the
  place; and `cd arc:/home/u/a.zip` can be typed. A path that is not full is refused.
* **Typed with a slash too many or too few** (§8.2): when the FILE in front of the `//` is a folder and the whole text, as it is, a regular file, the text is the plain path (`/x//a.zip`); FILE is kept with single slashes, so that it has one
  spelling. When FILE is not there and a part above it is a regular file, the reason is `write it as FILE//FOLDER`, in the full form.

| member | does |
|---|---|
| `Open DATA` | parts DATA; the file is there and readable; `kindOf`; `can KIND list`, else its reason, which names the package. `RESULT` the place in its full form, `REPLY` the folder that holds FILE (of a link: the link's), **a root with its slash**: `/`, `C:/` (kfm takes `C:` for no full path, and then the folder that the panel was in). Lists nothing |
| `Source` | FILE. kfm then protects it, by all its names, and the folders above it (P2b) |
| `Has PLACE` | the same FILE, by its text, and PLACE **in its full form**: parted and written again it is the same text. Any other spelling (`%2E` for a dot, no `//`) goes through `Open`, for kfm stores the text that it asked with: one folder would have several places in the history |
| `Read PLACE PREFIX [fresh]` | the identity (device, inode, size, mtime and ctime, **with their fractions**, never atime; the links followed) is taken **before** the listing. `fresh`, or another identity than the kept one: the archive is listed again, as a job: `listJob`, `$this.Job`, `tjob.stage -p`, `tjob.sink`, `tjob.add -o`, `tjob.run`, `listRead`. The kept listing is replaced only when all of that was good. Then `folder` out of it, into arrays of the object; the six that the contract names are copied to PREFIX (kfm unsets only these: `_link`, `_raw`, `_flag` would stay behind) |
| `Enter PLACE NAME` | by the arrays of the last good `Read`, the ones on the screen: `tarchive` has no member for a single entry. A folder: its place. A link that leads to a folder: rc 1, `it is a link to TARGET` (not followed: `..` would lead elsewhere than the user came from). A file whose name ends like an archive's (by kfm's registry): rc 1, `an archive in an archive cannot be opened yet`. Anything else: rc 1 without a reason. **When the rows are of an older listing than the kept one** (below): rc 1, `the archive has changed: Ctrl+R` |
| `Up PLACE` | the nearest folder above that the kept listing has, `REPLY` the part of the place just below it; at the top rc 1, `REPLY` the archive's name, so `..` leads to the folder that holds it, the focus on it. **rc 1 with the reason, below the top too, when FILE is gone or the last `Read` failed at the archive itself** (not by an Esc, not for a folder that is not there): kfm shows it, `Leaving arc: REASON`, and leaves. **rc 1 without a reason, so out, when the last listing was ended by an Esc and the file is not the one that is listed**, or its identity is not known; a good `Read` clears that. An Esc of Ctrl+R on an unchanged file changes nothing |
| `Title PLACE` | `FILE/FOLDER`: `/home/u/a.zip/docs`; at the top `FILE` |
| `Can ACTION PLACE` | rc 1 with a reason for each action until its stage has built it |

* **Reasons**: `listRead`'s goes before `Why`, for it knows more (encrypted names, too long or too many names, a tool that failed). A text file or an empty one called `run.tar` is a tar by its name, and all that comes back is `the tool failed, status 2`, `Why` empty:
  the plugin then says `it cannot be read as a tar archive`.
* **Names that a panel cannot show.** The contract refuses a whole listing in which one entry is called `..` or has a `/` in its name, and `folder` gives both: `/` at the top (`/etc/x`), `..` in **any** folder
  (`../up`, `docs/../../x`). The plugin leaves them out in every folder, with all below them; the title of a folder where that happened ends in ` (part)`: short, for a narrow panel cuts the title from the left. They could not be unpacked anyway: all have
  the flag `u`. What works on the whole archive (Alt+F9, a delete) says so again.
  The same for **entries below a file or a link of the archive** (`a` and `a/b`): no key leads to them, so `Count` leaves them out with PARTIAL 1, and the folder that shows the `a` has the ` (part)`.
* **A folder that is no longer there** (an old place of the history, or Ctrl+R after somebody else has changed the archive): `Read` is rc 1, `this folder is not in the archive`; the panel stays as it
  was, with the rows of the listing before. Each listing has a number, and the folder on the screen that of its own; when the two differ, `Enter` and `Count` are refused. `..` then goes by the listing just made, so the second press at the latest leads out; going by the text alone left the user below a folder that is gone, with the same box at every `..` (run). For K6: when a delete takes the last entry out of a folder without an entry of its own, that folder is gone, and the plugin has to go up by itself.
* **What a listing costs** (laptop, Git-bash, single runs of a sketch): 10 000 entries 0.9 s with the job, a change of folder 50 to 110 ms with the `stat` in it, one with 5 000 entries included.
  100 000 entries: the tool 3 s, then `listRead` 0.6 s, `folder` 0.2 s. `listRead` and `folder` run in the shell, without the box and without an Esc: with `tarchive`'s limit of 1 000 000 entries some 6 s and 2 s
  (worked out). Nor does an Esc reach what runs before the job: `kindOf` (60 ms; 260 ms for a big program), the first `can` of a kind (90 ms) and
  `listJob` of a zip (235 ms), all longer on a slow drive.
* **The identity** is one plain call of `stat` (no job: 25 ms), its form probed once a session and only when the first archive is opened: GNU's and busybox' `stat -c`, BSD's `stat -f`, fractions where the tool gives them (kkore's `kimghit.sh` and `_cfCmd` have the
  formats). Whole seconds alone miss a tar rewritten in place within one second: a tar is padded, so its size is often the same.
* **Accepted**: FILE a link that somebody turns to another file while the archive is open. The new content is shown and the new file is protected, the folders above it are not until the archive is opened again.

**The sketch** (2026-12-31, kcl c474299 with P3's work in the tree): the class above in 90 lines, called through `fv.fm._plCall` without a screen, on real tars: `Open`, `Source`, `Read`, `Enter`, `Up`, `Title`, `Has`, a folder's name with a TAB and `%41` in it
there and back, a folder that is not there, a text file called `no.zip`, a relative path. `fv.fm._plBad` takes the listings, but for the two names above. It is older than the table and differs from it: it decodes a plain path,
goes up by the text, gives no reason for a link to a folder and knows whole seconds only. The critic ran it through `_plOpen`, `_goPlace`, `_enter`, `_up`, `_again` and `_plShow` with a row in the registry, on tars and zips. Not run: rar, 7z, a real Esc, a screen, macOS, Linux.

### 4.2 What starts it, and the gate

**The registry** gets the row `arc` and what §3.5 of the contract calls "what starts it", as data, so that a start of kfm loads nothing for it:

| key | on | does |
|---|---|---|
| Enter, double click | a file, or a link to one, whose name ends as `kindOf` knows it: `.zip .7z .rar .tar .tar.gz .tgz .tar.bz2 .tbz2 .tbz .tar.xz .txz .tar.zst .tzst`, in any letters | `fv.fm._plOpen N arc PATH`. **Before the test for an executable**: on a drive where every file is one Enter would run `./a.zip`. When it cannot be opened, a box says why; nothing is run. It is the link's own name that counts, small letters by `LC_ALL=C`. A folder `x.zip` is a folder as before, and a link to nothing keeps its box. What changes: an executable script with such a name no longer runs by Enter |
| Ctrl+PgDn | any file that is no folder | the same, by its content (`.docx`, `.jar`, a program that unpacks itself); today it does nothing there. No archive: a box. A compressed tar without the ending is `one compressed file, no archive`: `tarchive` knows it by its name only |
| `cd arc:...`, the history, a bookmark | | `_goPlace`, done |

F3 on an archive stays the viewer, F4 the editor.

**The gate** is done (P2a) and closed: in this plugin's panel kfm's own view, edit, new, mkdir, delete, rename, count, copy and move never run, and a target that is the archive or a folder above it is refused in the engine (P2b, F14). Each
later stage opens one word of it: it adds the member that does the action, and `Can` says yes for the kinds and places where it works. For the words of K1 see the next paragraph.

**Space on a folder and Ctrl+L** (the word `count`) are in K1 since revision 2 (§1 promises both), and need a member that the contract does not name: its §3.3 leaves members to the stage that builds the first use, but lists K2, K3, K5 and K6 only.

* **The member** (AR-D8): `Count PLACE NAMES`, NAMES an array of entries' names in PLACE, empty for all that is in the place; `RESULT` = `FILES FOLDERS OTHERS BYTES PARTIAL`, the sum of these and all below them; from the kept listing, no job. Links count as others; the
  place's own folder is not counted; PARTIAL is 1 when an entry's size is unknown or one was left out, and kfm then writes the `+` and the line `A part could not be read` as it does for folders. rc 1 and a reason: cannot, the default of `TFmPlugin`.
  The box of Ctrl+L has no lines about the disk, and at `..` the panel's title for a name.
* **What changes for it, all in K1**: the contract (§3.3 of ../plugins/PLAN.md, revision 6), the class and its comment, `fv.fm._can` (today a yes of `Can` is a refusal, for every word), `_space`, `_stats`, and the tests 057, 058 and 060, which hold the refusal.
* **A plugin without it** stays as today: Space marks the folder and says nothing, the folder keeps `<DIR>` and adds nothing to the sum of what is marked; Ctrl+L gives a box with the reason.

**Tests of K1**: `Count` for a file, a folder, several, the whole place, an unknown size, an entry left out, and a plugin without it; the members, as in the sketch, on tar, zip and 7z; the table above, each ending, a name in capitals, an executable `a.zip`, a text file `no.zip`, `x.docx`; a place there and back with `%`, `%41`, a TAB, a LF, a byte that is no UTF-8,
U+0085, `//host`, an archive in the root of a drive; another spelling of an open place (one row in the history); places with `..`, `/etc`, an empty part; the endings held against `kindOf`; a folder `x.zip`, a link to it, a link to nothing, a fifo, an unreadable and an empty `x.zip`, a text file `run.tar`; a name `$(touch hit)` in the archive and as the archive (bash 5.1 too, F114); `..` and `/` in an archive, at the top and deeper; no array of a listing left behind; an archive that is changed, replaced, cut off, deleted behind the panel, before Enter (twice), before Ctrl+R and **before `..` two levels deep, until the user is out**; the same size in the same second; two panels on one archive,
Ctrl+U; Esc in the listing at `Open`, at Ctrl+R and in the one that Enter or `..` starts; no 7-Zip, no GNU tar: the reason in the box; the history and a bookmark lead back into the folder, the focus on the entry; the start of kfm loads no `tarchive` and is not slower (FM-D20).
Mutants: the `//` at the beginning taken for the parting one; the plain path decoded; the identity taken after the listing, not compared; the old listing gone after a failed `fresh`; the executable tested first; `..` let through, at the top, deeper; `Up` by the text; `Has` without the full form; `C:` for a root.

### 4.3 Unpacking

Into the job's staging folder in the target; then kind and size are compared with the listing (F6,
F8), names that fold together in the target are refused before. Then the entries are placed as a move
inside one device. The copy's finish cannot be used as it is: it asks its questions before the copy
and from real source files. So the conflict questions come after unpacking (AR-D4). A hard link is
unpacked with its first name.

From A2's critic (2026-12-30):

* An entry is complete only with status 0 of the command **and** no word against it from the comparison: that
  one does not see contents (a wrong check sum: a status, and yet `whole`). With another status nothing is
  deleted from the archive, whatever the comparison says.
* To decide in K3: a hard link and its first name, both marked, are always `alias` for `ttreecmp`, so never
  complete, though both files are right (`gzip` and `gunzip` in one folder). Either `ttreecmp` takes pairs that the
  caller names as hard links, or kfm unpacks them and does not delete them on a move.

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

### 4.7 What K0 and the plugin have to know (from A0 to A3, 2026-12-31)

* **The commands bring their own surroundings.** The words of `listJob`, `extractJob`, `testJob`, `createJob` and `deleteJob` begin with `env LC_ALL=…` and set the
  locale each tool needs (F2, F19), what keeps Git-bash from rewriting arguments (F20), and stdin. The runner passes them on word for word: `tjob.add -- "${W[@]}"`, no locale
  put on or taken off, no word of theirs changed.
* **Folders**: `extractJob` wants an empty folder for the files and another one for its list of names: `$stage/new` (a `mkdir`) and `tjob.folder`. Both absolute. The list has to stay until
  the command has ended. For a listing alone `tjob.stage -p` and `tjob.sink` do: nothing is written beside the archive.
* **Questions**: no command of `tarchive` asks one; encrypted entries are skipped or an error. `tjob` gives a tool stdin from `/dev/null`, but that does not stop a tool
  that opens `/dev/tty` (ssh, `unzip` called without its `-P`). So this need of the contract is for other plugins; archives do not wait for it.
* **stdout and stderr**: `listJob`'s stdout goes into a file (`-o`), never through the runner's pipe (F13), and only `listRead` reads it. Of the others stdout has a line per name, for the
  progress only, stderr the reasons. A name can hold anything but a line feed there: it is not to be parsed or printed raw.
* **The status alone proves nothing, and neither does a comparison alone** (F6, F39, F46, §4.3): the runner has to hand the status of each command to the caller, also after a run
  with other failures, and a cancelled run must not look like status 0.
* **A cancel** meets a tree of processes (`env`, `sh`, tar, the unpacker, `awk`, `dd`): all of it has to go before the folder is removed. What is left of a new archive (OUT) is in the staging folder and goes with it.
* **Changing** needs room for one more archive in its own folder (for a zip or a 7z two: 7-Zip works in `OUT.tmp` beside OUT, F90), so the staging folder is beside the real file, not in `TMPDIR`. OUT must have the ending of the kind (`x.tar.gz`, not `x.tmp`), or
  `testJob` and `list` do not know it.
* A listing is of the file as it was: identity (device, inode, size, times) is taken **before** `listJob` runs and compared before each later command.
* A listing can be refused (F32: too long or too many names) or need no program at all (a zip); `can KIND ACTION` says beforehand what works here, and which package is missing.

## 5. Stages

As [../PLAN.md §11](../PLAN.md): one subsystem and one concern each, about 300 lines, tests, CI, a critic
after the core ones.

| stage | content | core |
|---|---|---|
| **A0** done | probes on all CI rows in the runner's environment: tools, options, F1–F14, links, old zips with non-UTF-8 names; the packages (7-Zip, unzip, zip, GNU tar) added to CI, with a table of the rows where each format must run and may not skip | — |
| **A1** done | `ktool`'s `tar` family (done, kkore c811ebd); `tarchive`: kind, the abstract driver and the three drivers' `can` and listing (§3.1) | yes |
| **A2** done | `tarchive`: extract, test, the comparison with the listing | yes |
| **A3** done | `tarchive` with tar: create, add, delete | yes |
| **A4** done | `tarchive` with 7-Zip: create, add, delete, rename | yes |
| **K0** | the job runner: a private temporary folder, a listing batch whose output is a file (F13), cancel | yes |
| **K1** done | the plugin `arc` (§4.1): open, list, enter, up, title, source; its row in the registry, Enter by the ending and Ctrl+PgDn by the content (§4.2). The panel state, the gate, `..`, sort, marks and search came with P1a to P2c. Space on a folder and Ctrl+L by the new member `Count` (§4.2, AR-D8), with the contract, `_can`, `_space`, `_stats` and the tests 057, 058, 060 | yes |
| **KA** done | K2 + K3 + K4, out of an archive: F3 inside, F5 out (unpack, compare, place, questions), Alt+F9 and its menu item, the test ([KA_CARD.md](KA_CARD.md)) | yes |
| **KB** done | K5 + K6 + K7, changing: Alt+F5 and its menu item, F5 into an archive, F8, Shift+F6 and F7 inside, F6 in and out ([KB_CARD.md](KB_CARD.md)) | yes |
| **KC** done | K8: key list, manual, speed rows (kbool's `tools/bench/kfmcases.sh`, `fm-arc-open` and `fm-arc-copy`; bench run 53103002308), the live check list (part 11) | — |

**K2 to K8 became three stages** (the owner, 2026-12-31, relayed by the coordinating session; elsewhere in this plan the old names stand): one card, one critic, for the finished code, and one closing run each, on
`linux-debian-13 linux-alpine-51 macos-bsd windows-git-bash`; all rows once, before main. Mutants only for code that can lose or damage the user's data. Fixed at once: loss of data, a hang, security, faults in everyday use;
everything rarer is a line in the ledger. A part of KB that turns out unsafe to build in one piece is cut off.

**K0 is done**, with the plugin stages ([../plugins/K0_CARD.md](../plugins/K0_CARD.md)). P3 is closed (kcl 5aa3290), and so are K1 (kcl c3b9e65, ledger FM-N59), KA (kcl 3f1739d, ledger FM-N60) and KB (kcl f90f2a4, ledger FM-N62 to FM-N66; run 53102080326); what KA built otherwise than its card said stands in the card under "As built".
FM-N24 is done: `tjob`, `ttreecmp` and `tlinefile` are units of kcl.

A0–A4 do not touch kfm. The K stages build on the runner and the tree compare that ledger FM-N24 moves
to kcl. FM-N23 (kfm's shell ended by a Hangup near a cancel) is closed since 2026-12-28: cause found, fixed.

## 6. Defaults (the owner may change any)

* Enter opens zip, 7z, rar and the tar family; other archives by Ctrl+PgDn, read only (§4.4).
* No GNU tar (macOS, FreeBSD, Alpine as installed): the tar family says which package to install, as
  kcl does for its other GNU tools.
* An encrypted archive: names are shown where they can be, unpacking says "encrypted" and does nothing.
  A password box comes later: a password given to 7z as an argument is visible in the process list.
* An archive inside an archive, and F4 inside: later. A link in an archive is not followed.
* Entries called `..` or with an absolute name are not shown; the title says that there are some.

## 7. Owner decisions (2026-12-27: "all as recommended")

| # | decision | not chosen |
|---|---|---|
| AR-D1 | **Replaced by AR-D5 the same day.** Order: `tarchive` (A0–A4) now; the kfm stages (K0–K8) after FM-N24, so after main → 25a → 25b → FM-N24 (FM-D22) | the kfm stages right after main; all of it after FM-N24 |
| AR-D2 | **How far**: unpack, then pack, then change inside, F6 too (K0–K8 all) | no changes inside; reading only |
| AR-D3 | **Zip without 7-Zip**: `unzip` for reading and unpacking; packing and changing need 7-Zip | `zip` for packing too; 7-Zip only |
| AR-D4 | **Conflicts at unpacking** are asked after unpacking to the staging folder, before anything is placed | asked before, from the listing |
| AR-D5 | **Order** (2026-12-27, later than AR-D1): 25a → 25b → FM-N24 → the plugin contract together with the Alt+Down history → archives, `tarchive` (A0–A4) included | the CI probes and `tarchive` now, in parallel with the contract |
| AR-D6 | **Drivers** (2026-12-28): behind the static class `tarchive` one driver class per program, over an abstract `TArchiveDriver` (§3.1) | one flat class; a class per format |
| AR-D7 | `tarchive` (A0–A4) at once, 2026-12-30, with the approval of the plugin contract (PL-D11, PL-D12); replaces AR-D5 for these stages | it waits for the plugin stages |
| AR-D8 | **`Count` joins the plugin contract as part of K1** (2026-12-31, relayed by the coordinating session): `RESULT` = `FILES FOLDERS OTHERS BYTES PARTIAL`, for Space on a folder and Ctrl+L (§4.2) | without it: Space only marks, Ctrl+L gives a reason |
| AR-D9 | **`Pack` in the plugin contract is approved** as built in KB3 (2027-01-01, relayed by the coordinating session): `Pack FILE DIR NAMES [replace SEEN]`, for Alt+F5 ([../plugins/PLAN.md](../plugins/PLAN.md) §3.3, PL-D13) | — |

## 8. Critic round 1 (2026-12-26, read only, Git-bash)

Verdict: the direction is sound, K1, K2 and A3 of revision 1 were not ready. Taken over: all seven S1
findings and the S2 findings; revision 1's K2 and K4 were split and K0 added. Repeated by the
supervisor: F9–F14. Not checked by anyone yet: rar, zstd, solid 7z, old zips with other code pages, a
full disk, a cancel during a change, every system but Git-bash.

### 8.1 The critic of revision 4 (2026-12-31, read only, Git-bash with bash 5.3, kcl with P3's work in the tree)

Verdict: K1 can be built on the contract as it is; nothing by which data is lost or a name is run. Six gaps, all worked into §4.1 and §4.2: `..` that never led out of a folder
that is gone; a second spelling of a place stored by kfm; `..` and `/` below the top and in a typed place; `C:` as the base folder; the identity by whole seconds; the paragraph on `Count`,
which said wrongly that Space gives a reason. Of the small ones all but one are in the text or in the tests; accepted: a link turned to another file while the archive is open.
Not checked by anyone yet: 7z and rar in the panel, a real Esc, a screen, every system but Git-bash.

### 8.2 The critic of K1b (2026-12-31, kcl 3690130)

Worked into the code, §4.1 and the manual: `Count` gave the numbers of a new listing for the rows of an old one, without a word; it walked all entries for each folder (100 000: over 2 s, now it follows what is counted:
0.07 s for a folder of 1000, 0.3 s for all, up to 3 s with many marks or unsafe names in it); entries below a file or a link were counted though nothing leads there; `..` below the top did not lead out after an Esc on a changed archive;
`Cannot go up`, and then kfm left: `Leaving arc`; typed places with a slash too many or too few; Enter on an archive in an archive said nothing. In the manual: `cd` and commands are about the folder that holds the archive.
The tests with links were passed over on Windows; they run there now. Open: macOS and Linux by CI only, a screen.
