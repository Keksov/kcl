# The second probe: adding into a folder, times after `rn`, `-sae`, a full disk (F100 to F112)

From CI run 52905626133 (13 rows, the same 16 programs), 2026-12-31, by [probes/changeprobe2.sh](probes/changeprobe2.sh). **(local)** = 7zW 23.01 and 25.01 on Git-bash only. Words as in [A4_FACTS.md](A4_FACTS.md): 7zU, 7zW, p7, all; (1) = one row only. **L** = the long name of a source: the physical path of DIR without the root (`home/u/dir/a`; 7zW: without the drive).

## 1. Facts

| # | fact |
|---|---|
| F100 | **F80 holds** (`d`, `a` by L from the root, `rn` L to INTO): zip and 7z, INTO there or new, two deep, odd names; links to a file, a folder, nothing; empty folder, rights 4755 and 600: each entry as `a` in DIR stores it, no entry of a parent folder left. All 7zU and 7zW. (FreeBSD: my reader stopped at a name; what it showed was right, statuses and `t` 0) |
| F101 | **p7: the same, but for F102** (seen: another drive, a path over 260, the root; the big tree always had such a name in it, so p7 with odd names in F80 is not seen by itself) |
| F102 | **p7, a name that is no UTF-8 below DIR, the path having Cyrillic: `a` cannot open the file. 7z: status 1, it is missing. zip: `a` HANGS**, after "No such file". The socket of F68 hung it too. So I suppose: p7 hangs in a zip on any file that it has found and cannot open |
| F103 | Own entries of the archive: one named as the first part of L (file `home`), or beside L in the same folders, stays untouched. **One that is just L is replaced and lost; one below L goes to INTO with it** (status 0). All |
| F104 | **A folder put over one that is there: `rn` makes two entries** of each folder that both have, status 0, test 0 (F84). By F80 nothing merges as it does in F82 (local; F84 is from all) |
| F105 | DIR below a link: right by `pwd -P`; by the link's name 7zU says 1 (as F78). DIR below a folder that may be entered but not read (311, not root): right. DIR = the root: right on Unix (a link or an empty folder). DIR on another drive than OUT: right, 7zW and p7 (one folder differed by 2 ms of its time, 1 row: a fault of the probe) |
| F106 | DIR over 260 characters: p7 right. 7zW cannot be **started** in it (status 126), but F80 works (local, LongPathsEnabled 1). The "status 1" in `ci2` is a fault of the probe: **`cygpath -m` puts `//?/` in front of a long path**, and that must be taken off L. As the path of OUT it does no harm (local) |
| F107 | Time of an entry with DOS time only, after `rn`, 7zU 23.01 and later: the NTFS time is worked out with **the offset that the zone has now**, not that of the day. Berlin, in December: right for January, **one hour late for July**. 7-Zip's own listing hides that. 7zW: not seen, its rows are in UTC; I suppose the same. 21.07 and p7: no NTFS field, clock unchanged |
| F108 | `-sae`: known to `a`, `d`, `rn`, `t`, `l` of all. Without it, a name with no dot in its last part: `a` writes `new.zip`, `d` makes a second, empty archive and says 0, `rn` says 2. **`-sae` without `-t`: a 7z called `new.zip` (a zip called `new.7z`): `d`, `rn` say 2. With `-tzip`/`-t7z` and `-sae` all four names were right in all calls. All** |
| F109 | It works in just `OUT.tmp` (`new.tmp.tmp` for `new.tmp`); ended by a signal it leaves that, and OUT whole. All |
| F110 | Full disk, zip, 21.07 and p7 16.02 (one row): status 0 at each of 8 limits, `a` and `d`, OUT cut off at the limit; **`t` says 2 each time**: break in an entry, between two, in the directory. 23.01 and later: status 2, nothing left, or OUT as it was. Windows: not asked |
| F111 | OUT after a change is a **new file**: rights by the umask (600 became 644), owner the caller (root's, not the old one's). All Unix; on Windows by the ACL of the folder |
| F112 | Links stored by 7zW with `-snl` are listed with `AL` (file) and `DL` (folder), by all; so the unit's look for `L` holds |

## 2. What changes in F48 to F93 and §4

* F80: no longer open. **"Refuse anything under the first part of the path" is too much**: only L itself and what is below it (F103).
* F82/F83 and "the same name and kind needs no `d`": not with F80. There **all** files and links of the same name must go by `d` too, and folders need step 4 below (F104).
* F57 "right": only when the zone's offset now is that of the day (F107). F87: `testJob` finds it (F110). "Rights of OUT" and "`L` of Windows' links" are answered (F111, F112).

## 3. The recipe for A4c

**Refused before the call**, with the name: (a) an entry that stays and is `e`; one asked for with `n`. (b) An own entry that is L of a source, or below it (`L/…`), exact letters. (c) In the manifest: no file, folder or link; with p7 a link, **and any name that is no UTF-8**; with 7zW names that Windows cannot have. (d) INTO not `''`: a part of DIR's physical path that `_7zName` refuses; 7zW: a path without a drive (`//server/…`: not asked). (e) `OUT.tmp` is there.

Options S = `-spd -ssc -sae -scsUTF-8 -sccUTF-8 -y -bso0 -bsp0 -bse1`; T = `-tzip` or `-t7z`; U = `-mcu=on` with a zip, else nothing. The same for 7zU, 7zW, p7. stdin `/dev/null`, UTF-8 locale, zone as the caller has it.

1. `cat OLD > OUT`, not over a file; sizes equal.
2. `d T S OUT @GOES`: all that gives way but folders under folders. Left out when that is nothing.
3. INTO `''`: in DIR `a T U S -snl OUT @NAMES`, and done: it merges by itself (F82). With 7zW and a DIR over 259 characters: refuse (F106).
4. INTO else: the list of what is packed. From the top of the manifest: a source, or a folder, is named as a whole **when none of the folders in it, nor itself, has an entry of its own in what stays**. Else it is not named, but each thing in it, by the same rule. So no folder comes twice, and entries that stay are not touched.
5. In the root (`cd /`; 7zW `cd D:/`): `a T U S -snl OUT @LONG`, each L of step 4. L: `pwd -P` of DIR; 7zW: `cygpath -m` of it, without `//?/`, then without `D:/`.
6. `rn T U S OUT @PAIRS`: a line L, a line INTO/NAME. When both are the same name, left out.

* Each step only after status 0 of the one before. If one fails: stop, OUT is worthless; the caller removes OUT and `OUT.tmp`. OLD was only read.
* The one gap of step 4: a folder without an entry of its own (`v`) that has such a folder below it. Its things are named, so it stays `v`, and `verify` says "it is missing". Let `verify` take that for a zip and 7z when it was `v` in OLD; what is lost is only the time and rights of that folder. (A second `a` for it with `-x@` of what is in it gives the entry, too: local.)
* p7 cannot: links, names that are no UTF-8. Nothing else fell out. Is F80 needed there? It is one code for all, so yes.
* DIR below a link, unreadable parents, another drive, the root: nothing special (F105). DIR = root: L is the name itself, so (b) refuses when the archive has it on top.

## 4. The rule for `verify` after `rn`

Only for a **zip**, only for the entry that was renamed and all below it. T0 = its time before, T1 = after, o = the zone's offset at T0, n = its offset now. T1 is right when

* T1 = T0; or
* 23.01 and later, 7zW: T1 = T0 + o − n (F107; an hour for most zones, none without summer time); or
* 21.07, p7: T1 = T0 + 1 when T0 is odd (F58). I suppose also T0 + n − o, and that + 1 when T0 is odd: a `UT` time turned into a clock by the offset of now; the first probe had `TZ=UTC0`, so it did not show.

Any other time is a difference. A 7z: T1 = T0. Entries that stay, or were only added: no tolerance. README: such a time may be an hour off for good.

## 5. `find` before `createJob`

Right on all rows (GNU, FreeBSD, macOS; busybox on the Alpine rows and the host), names `-x ! ( )`, blanks, quotes, `*`, `\` in it:
`sed 's,^"\(.*\)"$,./\1,' LIST | tr '\n' '\0' | xargs -0 sh -c 'exec find "$@" ! \( -type f -o -type d -o -type l \) -print' sh`
With p7 without `-o -type l`. It prints all of them, so take the first line. `-print -quit` is known to all too, but stops only its own `find`: with 3000 names, BSD and Windows gave two lines. The one that kills its parent stops at once everywhere, but on Alpine 5.3 xargs crashed at it: not that one.

## 6. Still open

| question | smallest probe |
|---|---|
| F102: does p7 hang in a zip on a file without the right to read it, and does `-mmt=1` cure it? | not root, `chmod 000 f`, `7z a x.zip f` with and without `-mmt=1`, on Ubuntu 22.04 |
| Step 4 and F104 with 7zU and p7; F80 with p7 and odd names that are UTF-8 | `merge.sh` in this folder, and R1 without the bad name, on the rows |
| §4 for 21.07 and p7 with a `UT` time and a zone; F107 for 7zW | an entry of July with `UT`, `rn` with `TZ=CET-1CEST,M3.5.0,M10.5.0/3`; 7zW needs a machine whose zone has summer time |
