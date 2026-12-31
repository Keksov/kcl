# What 7-Zip does when it changes a zip or a 7z (stage A4a, facts F48 to F93)

From CI run 52902540770 (13 rows, 16 programs), 2026-12-31, by [probes/changeprobe.sh](probes/changeprobe.sh). What was decided from it is in [A4_CARD.md](A4_CARD.md).
Words used here: **7zU** = 7-Zip on Unix, all versions; **7zW** = 7-Zip for Windows; **p7** = the three p7zip; **all** = all 16. (1) = seen on one row only. "By the code" = read in `tarchive.sh`, not run.

## 1. Programs, and what was not asked
7zU: FreeBSD 15.1 26.06; Alpine with bash 5.1 and 5.2 24.09, with 5.3 26.01; Debian 13 25.01; Fedora 44 26.07; Ubuntu 22.04 21.07; Ubuntu 24.04 23.01; Ubuntu host 26.00 and macOS 26.06 (these two not root).
p7: Ubuntu 22.04 16.02; Cygwin 15.14.1; MSYS2 17.05. 7zW 26.06: Git-bash, Cygwin, MSYS2.

* For lack of time: nothing. For lack of tools: full disk on Windows; a socket on FreeBSD, Alpine, Fedora, Cygwin, MSYS2; a file that cannot be read anywhere but on the host and macOS (elsewhere root or Windows reads it).
* Faults of the probe, not of the tools: Fedora and MSYS2 have no `cmp`, so "the archive is changed" there (Q8, Q9, some of Q1) says nothing. On Git-bash `7z` is the starter of Chocolatey: the killed one's child wrote on into the next case (`KILL, there`, a stray `o.zip`). `d\in` "not as asked" on Unix is right there. A stub in front with offsets from the zip's own start: `t` knows no archive before and after, `d` says 0; my stub may be too small.
* Local runs beside it: 7zW 23.01 and 25.01, the same answers but where said.

## 2. Facts

| # | fact |
|---|---|
| | **Entries that stay (Q1, Q2)** |
| F48 | zip, `d`, `a`, `rn` of **another** entry, all: every field of an entry that stays is the same: name bytes, flags, versions, times, all extra fields, attributes, comment, method, data, descriptor. Unknown methods, encrypted entries, two entries of one name too. The archive's comment stays |
| F49 | Only this changes, all: the **order** of the entries; a zip64 end record that is not needed goes |
| F50 | 7z, all: names, times, attributes, empty ones, anti-items stay. The order changes; a solid block that loses a part is packed anew with today's method (PPMd became LZMA2) |
| F51 | Odd names of others (no UTF-8, LF, CR, `\`, `*`, a colon, with and without the UTF-8 flag) stay byte for byte, all. **But: a name with a NUL is cut there**, status 0, test 0. 26.07 (1) refuses such a zip with status 2 |
| F52 | p7: asked to delete `xÿ` (UTF-8) it **deletes the entry with the bytes `x\377` too**, status 0. 7zU, 7zW do not |
| F53 | Refused by all, status 2, untouched: a zip with sizes behind the data and no mark; a stub in front with offsets from the file's start; bytes behind the end |
| F54 | Encrypted, no `-p`, stdin `/dev/null`. zip: `d`, `a`, `rn` work. 7z: `rn`, `a`, and `d` when not solid work; solid `d`, or names encrypted: 7-Zip 255, p7 2, untouched. A **test** of such an archive is never 0 |
| F55 | **`-p` with a changing command.** 7-Zip: 255 for each call where a password matters, `a` of a plain file too. **p7: status 0, and `a -p` encrypts the new entry with the empty password** |
| | **The entry that is renamed (zip)** |
| F56 | It loses all extra fields (`UT`, `ux`, unknown ones); mode, "made by", comment, data stay. All |
| F57 | 7-Zip 23.01 and later, 7zW: it gets an NTFS field with the time of change, to the second and right; from an entry with DOS time only, worked out with the zone of the call (seen with `TZ=UTC0`, which 7zW does not heed) |
| F58 | **21.07 and p7: no such field.** A time from `UT` becomes a DOS time: a clock without a zone, 2 s steps, **rounded up** (12:00:01 → :02). An NTFS field that was there stays whole |
| F59 | An entry with sizes behind the data (Java, streams): `rn` is refused by 21.07, 23.01, 24.09, p7 (status 2, untouched). 25.01 and later do it and drop the mark |
| F60 | Entries that 7-Zip itself wrote, zip and 7z: only the name changes. All |
| | **Names in lists (Q3)** (`-spd -ssc`, each in double quotes) |
| F61 | `d`, `rn` from and to: `* ? [ " : , ; '`, blanks and dots at the ends, `-x`, `@x`, `!x`, tab, `aux`: right on all, on Windows too, for a name in the archive is not one on the disk |
| F62 | One name that is no UTF-8 in the list: status 7, nothing done, all. An emoji: the same with 21.07, 23.01; p7 takes it |
| F63 | 7zW takes `\` for `/` in every list, and writes `/` for it, status 0. 7zU, p7: a character like others |
| F64 | A name that is not there, `d` or `rn`: **status 0**, without a word, the rest is done. All |
| F65 | `d` of a folder takes all below it and nothing beside it, with and without an entry of its own. A name that is there twice: both go. All |
| F66 | `rn` to `sl/` in a zip: status 2. In a 7z `rn e/ n/` stores a name `n/` with its slash: folders are named without one |
| | **What `a` takes from the disk (Q4)** |
| F67 | **A pipe in a folder, zip: 7zU and p7 hang for ever**, `-snl` or not, and OUT is broken. 7z: an empty entry with the mode of a pipe, status 0 |
| F68 | A socket. zip: left out, status 1; p7 16.02 hangs (1). 7z: an empty entry, status 0 |
| F69 | Links, `-snl`, 7zU: stored as links, dangling and absolute ones too, status 0. 7zW: as Windows' own reparse data, mode bits none. Without `-snl`: copies, a dangling one is missing, status 1 |
| F70 | **p7 stores a link as a text file with the target in it, a link to a folder as that folder, `-snl` or not.** A dangling one in the list: 15.14 and 16.02 stop, status 2, no archive; 17.05 leaves it out, status 1 |
| F71 | Hard links become two full files. All |
| F72 | Cannot be read (host, macOS): a file is left out, a folder is stored **empty**; status 1. A source that is gone: status 1, the rest is packed; if it was the only one, an empty archive |
| F73 | Modes and times to the second, set-uid too, are stored by 7zU and p7. 7zW stores no Unix mode |
| F74 | Names on the disk that 7zW cannot pack: with `*`, `?` status **0 and nothing packed**; `"`, `:`, tab status 1. Below a folder it packs them as U+F000 + code, status 0. A `\` is a folder then |
| F75 | A name with LF or CR in the list: it is cut into others, status 1; **7zW took the whole current folder** for the rest after a CR |
| F76 | A name that is no UTF-8, below a folder, status 0: zip by 7zU right; **7z by 7zU as U+EFxx; p7 as Latin letters; 7zW on Cygwin, MSYS2 as U+F0xx** |
| F77 | Names beyond ASCII in a zip: 7zU always UTF-8. 7zW only with `-mcu=on`, else some in the DOS code page. `-mcu` with a 7z is an error (status 2) (seen locally). **p7 in the C locale does not find the name and packs the whole folder**, status 1 |
| | **INTO, `a` over what is there, `rn` over what is there (Q5, Q6)** |
| F78 | A folder with a link `x/y` → DIR and the names `x/y/a`. **With `-snl` 7zU refuses (status 1, errno 22, nothing packed); only 26.07 does it (1).** Without `-snl` all do, but links in DIR are copies then. p7 and 7zW do it either way, with a junction too; but 7zW cannot with `*`, `?`, `"`, `\` in INTO |
| F79 | `a`, then `rn a x/y/a`: right on all, but `a` replaces an `a` that is on top of the archive |
| F80 | `a` from the drive's root by the long name (`home/u/dir/a`), then `rn` each to `x/y/a`: right, zip and 7z, time kept, a folder with an empty one in it, Cyrillic, the top's own `a` untouched. **7zW 23.01 only, locally, without links**; each half is seen on all rows |
| F81 | `-si` cannot be used: p7 15, 16 refuse for zip, others lose mode or time |
| F82 | `a` replaces the entry of the very same name, an older file over a newer one too; its comment goes. `A` beside `a` stays. Folder over folder: together. All |
| F83 | **A file over a folder, a folder over a file: both stay, status 0, test 0.** All |
| F84 | `rn`: a folder moves with all below it, into another folder too; swap and chain are right in any order. **Onto a name that is there: two entries of one name, status 0, test 0.** All |
| | **Statuses and what is left (Q7 to Q9)** |
| F85 | The last entry deleted: an empty archive (zip 22 bytes and its comment, 7z 32); listing and test 0, can be added to. All |
| F86 | **`d` on an archive that is not there: status 0, and it makes an empty one.** All |
| F87 | **Full disk (a limit that gives an error), zip: 21.07 and p7 16.02 say 0 and leave a broken OUT** (both on one row). All others, and 7z: status 2, nothing new left |
| F88 | Damaged data in an entry that stays. zip: `d` status 0. Solid 7z: 2 |
| F89 | A read-only archive (444): 7-Zip status 2, for root too; p7, and 7zW under Cygwin, change it all the same, status 0 |
| F90 | 7-Zip works in `OUT.tmp` beside OUT, so OUT and the new one are there together. A file of that name that is somebody else's is not touched |
| F91 | TERM on Unix: status 255, cleans up. KILL, a signal for the file size, and any kill on Windows: `OUT.tmp` stays, OUT is whole; a new OUT is there in part |
| F92 | **p7 on MSYS2 and Cygwin (`7z` is a script) and Chocolatey's starter: killed, the real 7-Zip runs on and writes** |
| F93 | Windows: OUT open elsewhere: status 2, p7 leaves `OUT.tmp`. A source locked: 7zW leaves it out, status 1; p7 packs it |

## 3. What is not as said before
* My first report: "INTO by a link works" holds for Windows only (F78). "`rn` writes an NTFS time" not for 21.07 and p7 (F58). "`-p` only makes it ask" is wrong for p7 (F55). "A read-only archive is refused" not by p7 (F89). "A full disk gives 2" not for 21.07 and p7 16.02 (F87).
* The card: "`-y`, `-p` so that nothing is asked": `-p` must not be there (F55); `</dev/null` does it. "The room of two archives": **three** at the peak, the old one, OUT, `OUT.tmp` (F90). INTO by (ii) fails. "What only the disk shows must fail or be found by `verify`": a pipe does neither, it hangs (F67).
* F25 stands: no `-u-`. A copy, changed in place, was right in every case above.

## 4. Proposals
**The words** (`E` = today's `_toolEnv`, UTF-8 locale: F77; stdin `/dev/null`; never `-p`)

| call | words behind the program |
|---|---|
| `d` | `d -spd -ssc -scsUTF-8 -sccUTF-8 -y -bso0 -bsp0 -bse1 OUT @LIST` |
| `a` | `a -tzip` or `-t7z`, the same switches, `-snl`; zip: `-mcu=on`. In DIR (`cd`), OUT absolute (7zW: `C:/…`) |
| `rn` | `rn`, the same switches; zip: `-mcu=on`. LIST: old and new name in turns, folders without a slash |

The same for all three families, and just what the probe ran (with `-mhc=off` for a 7z, only to read it). **No `--` in front**: behind it `@LIST` is a name; `d` then says **0 and deletes nothing** (7zW 23.01, locally). OUT is absolute, so nothing needs it. No switch for a method: F50 goes into the README.

**All changing members, before the call**
1. The old one is copied into OUT without overwriting, by `cat`, not `cp -p` (F89); when that fails, stop: `d` would make an empty archive (F86). Refuse when `OUT.tmp` is there.
2. Refuse when an entry that **stays** has the flag `e`: the test after it can never be 0 (F54), so it could never be "complete". Reason: needs a password.
3. Refuse when an entry that is **asked for** has the flag `n` (F52, F62, F63, F75). On Windows that is stricter than need be (`aux`, `a:b` would work, F61), but LF looks like `_`, so the arrays cannot tell them apart. Entries `n` that stay do no harm (F51).
4. Only status 0 is good; 1 is a failure (F69, F72, F74, F75, F93). `testJob` is needed for F87, F88.
5. On failure or a kill the caller removes OUT **and `OUT.tmp`**, after the whole tree of processes is gone (F91, F92). On Windows take the setup's `7z.exe` before a starter in PATH.

**A4b**
* `deleteJob`: names as `_raw`, once each. A folder without an entry (`v`) by its name is all right (F65). An absent name is found by `verify` only ("it should not be there" of what should have gone).
* A name with NUL (F51): neither `list` nor `verify` sees it. For a zip, compare our own directory reader (`?` and `n`) before the copy, and refuse; else name it in the README. I would refuse: the reader is there.
* `createJob` has no manifest, so **its command must look itself**: `find` over the names first, before 7-Zip; anything but file, folder, link: stop with its name (F67, F68). With p7 a link too (F70). Not needed with 7zW.
* Refuse names on top: CR, LF, no UTF-8 (all); emoji when `[flat]`; 7zW: `* ? " < > | :`, `\`, control characters (F62, F74, F75). The same below a folder is found by `verify` as another name; `addJob` can say it before, from the manifest.
* An OUT that is there would be added to: `_new` refuses that already.

**A4c**
* `addJob`: what gives way because it is **another kind** must be deleted first by a `d` (F83); the same name and kind needs none (F82), but one `d` for all of `_goes` is simpler and right. If all goes, the archive is empty and still good (F85).
* INTO `''`: `a` in DIR. INTO `x/y`: way F80, one code for all rows: `cd /` (7zW: the drive's root), names by the physical path of DIR, then `rn` to INTO. Refuse when the old archive has anything under the first part of that path (`home`, `Users`), when DIR's path has a name that cannot be in a list, and for DIR = root use `a` then the same `rn`. Four steps in one `sh`: `cat`, `d`, `a`, `rn`, each only after status 0.
  The other choice, a link: only for p7 and 7zW, so two ways to keep. I would not.
* The manifest must have only files, folders and links, else refuse (F67, F68); with p7 no links (F70).
* `renameJob`: refuse a NAME that is there, or below which something is, or that is below a file or link (F84, F83); a NAME into itself is all right; `/` at the end, `//`, `..`, absolute, and what `list` would mark `n` or `u`: refuse. Never `TZ=UTC0` for `rn` of a zip (F57).
* An entry with a descriptor (F59) fails by itself, status 2, untouched. The reason: this 7-Zip cannot, 25.01 and later can.
* `renamed`: all fields as before but the name. One rule for `verify`: a zip changed by 21.07 or p7: the time of what was renamed may be **one second later when it was odd** (F58). It needs a mark from `renamed`, for the listing does not say whether an NTFS field was there. README: on these the time loses its zone, and the other extra fields go everywhere.

**What `verify` finds today** (by the code): any entry too many or missing, F64, F70 (`l` became `f`: "another kind"), F72 but for the folder that could not be read if it is empty in the manifest too, F74 below a folder, F76, F83 when the listing shows it.
**What it does not see:** contents (`testJob`: only that they fit their check sums); modes, times and targets of what was added; NUL (F51); comments and extra fields; the new method; **a pipe in a 7z, which it takes as right** (`p` against `o`: made for tar): refuse before; two entries of one name: `list` shows the last one only, so **F84's double is invisible when kind, size and time fit**: refuse before.

## 5. Still open

| question | smallest probe |
|---|---|
| F80 with 7zU and p7, with links and `-snl`, a DIR on another drive or a UNC path | `into.sh` in this folder (needs only `$z`), on every row; two calls each |
| F87: does `t` fail afterwards? And a full disk on Windows? | the same case and then `7z t`, on Ubuntu 22.04; on Windows a small VHD |
| F57: an hour of difference in summer time, a DOS-only entry of July renamed in winter | `rn` with `TZ=Europe/Berlin`, list before and after, 23.01 and 7zW |
| Does our `list` show 7zW's links (F69) as `l`? The code looks for `L` in the attributes | `a -snl`, then `list`, on Git-bash of the CI |
| Rights of OUT after a change in place | `stat` before and after `d`, one Unix row |
| Names longer than 260 characters with 7zW by F80 | one deep folder on Git-bash |
