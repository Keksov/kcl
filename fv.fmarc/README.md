# kcl/fv.fmarc — archives in the panels of kfm

`TFmArchive` is the plugin `arc` of the file manager [kfm](../fv.fm/README.md): it shows a zip, 7z, rar, tar or compressed tar in a panel
like a folder. How it is used: [Archives](../fv.fm/README.md#archives) in kfm's manual. What is in an archive tells [tarchive](../tarchive/README.md).
It can view a file, copy and move out, unpack, test, copy and move files in, rename and delete entries, make a folder, and make a new archive; an entry cannot be edited yet.

The unit does not load alone: its parent class `TFmPlugin` is in `fv.fm`, and kfm loads this unit at the first archive. It has no
functions for other programs; to list an archive in a script use tarchive.

## A place

`FILE//FOLDER`: the full path of the archive, `//`, the folder in it, nothing at the top: `/home/me/a.zip//docs/img`. kfm writes `arc:` before it
(`cd arc:/home/me/a.zip`, the history, bookmarks).

* The last `//` that is not at the very beginning parts the two. A text without one is the plain path of a file, as it is.
* A typed path with a `//` too many, `/x//a.zip`, is read as the plain path when what is in front of the `//` is a folder and the whole text a file.
* `/x/a.zip/docs` is refused with the way to write it: `write it as /x/a.zip//docs`.
* In the form with `//`, `%` and the control characters are `%XX`; so a place is one line. All other bytes are themselves.
* A folder with an empty part, `.` or `..` is refused before the archive is read. On Windows `\` in FILE is read as `/`.

## Members

What each has to answer is written above `class TFmPlugin` in `fv.fm.sh`.

| member | does |
|---|---|
| `Open TEXT` | looks at the file, its kind, and whether there is a program that can list it. Lists nothing |
| `Has PLACE` | is it a place in this archive |
| `Read PLACE ARRAYS [fresh]` | the folder's entries. The archive is listed (a job of kfm, Esc ends it) at the first call, with `fresh`, and when the file is no longer the one that was listed |
| `Enter PLACE NAME` | the place of a folder; for a link to a folder, and for a file named like an archive, the reason why not; for anything else nothing |
| `Up PLACE` | the nearest folder above that the archive has; at the top out, and so when the archive cannot be read any more, or has changed and an Esc ended its new listing |
| `Title PLACE` | `FILE/FOLDER`, with ` (part)` when the folder has entries that no panel can show |
| `Source` | the archive: kfm does not delete, move or replace it meanwhile |
| `Can WORD` | yes for `count`; for `view` and `copyout` when there is a program that unpacks this kind; for `test` when there is one that tests it; for `delete`, `mkdir`, `copyin`, `movein` and `rename` (not in a tar) when there is one that changes it, the file has the name of its kind and is not one part of several; for `moveout` when both `copyout` and `delete` are a yes. Else the reason |
| `Count PLACE NAMES` | files, folders, others and bytes of these entries and all below them, from the kept list, no job. PARTIAL is 1 when a size is not known or an entry was left out |
| `Get PLACE NAMES DIR WHY [move]` | these entries of the folder, or all of it, unpacked into DIR by a job. Each one is compared with the list, and only a whole one is brought into DIR; WHY has the reason for the others. With `move` more has one, [below](#moving-out) |
| `Test` | the whole archive read by its tool in a job, nothing written, no list needed. Whole only when the tool's status is 0 and the file is the same after it |
| `Remove PLACE NAMES [moved]` | these entries of the folder, and all below them, deleted from the archive: [Changing](#changing). With `moved` only when the list is still the one of the last `Get` with `move` |
| `MakeDir PLACE NAME` | an empty folder in the folder |
| `Rename PLACE NAME NEW` | another name for an entry of the folder, which nothing there has yet; zip and 7z |
| `Put PLACE DIR NAMES [replace SEEN]` | these entries of the real folder DIR packed into the folder. Files of it that would be replaced: rc 3 with their names, nothing is packed; with `replace` and what was told then, they are, and no others |
| `Pack FILE DIR NAMES [replace SEEN]` | on an object that is not opened: a new archive FILE of these entries of the real folder DIR, [below](#a-new-archive). `Can pack FILE` says whether its ending is one that can be made here, `Can pack ''` which these are |
| `Close` | frees all |

**Is it still the same file**: device, inode, size and the times of change, with their fractions where `stat` has them. A file that
is written while it is listed is listed again next time.

**When it cannot be read** the box has tarchive's reason, or that of the tool. The list that was there stays, so the panel does too.

**What `Get` leaves out**: unsafe names, encrypted entries, devices, pipes and sockets, a hard link whose file is not among what is asked for, a name that the
tool cannot be asked for. In a folder they are its WHY. When the tool fails, up to 64 entries are unpacked again one by one, so that the good ones are found. A folder with a damaged file is brought into DIR with a WHY that
begins with `?`: kfm asks before it places it. The place for unpacking is a folder beside DIR.
On Windows what another program (a virus scanner) has open at that moment is tried again, 4 times, half a second apart.

**When the new list does not have the folder**, the panel keeps the rows of the old one. `Enter`, `Count` and `Get` are then refused, `the archive has changed: Ctrl+R`: the rows and the
list would not be of one archive.

### Moving out

F6 is `Get` with `move`, and when kfm has placed the files `Remove` with `moved`. What `Remove` would take away and nobody has compared gets a WHY, `it stays in the archive: NAME (REASON)`, so that kfm does not ask for it:

* a link in a zip or a 7z: the list does not say where it leads, and some versions of 7-Zip write another target than the archive has;
* an entry that is there more than once: only the last one comes out, and all would go;
* what is below a file or a link, and everything else that `Get` leaves out.

Such a file is not unpacked; a folder that holds such a thing is, and stays in the archive whole. Before, in between and after that the file has to be the one that was listed: `Get` looks at it when it has unpacked, `Remove` before it
begins and right before the rename.

## Changing

One way for all changes, `fv.fmarc._change`: **the file is not touched until the last step, and that is one rename.**

1. The file is the one that was listed, its name is that of an archive, it can be written, its folder too, it has one name, and it is the user's own. A link stays one, its file is changed.
2. In a folder of the job beside it tarchive's command writes the new archive. It is tested by its tool, listed, and compared with the old list (`tarchive.verify`). One `no`, and nothing is changed.
3. The new file gets the rights of the old one (below). The old one is looked at once more: changed meanwhile, nothing is done. Then `mv -f`; on Windows 4 tries, half a second apart.
4. The list of the new archive is the object's list from then on.

`Put` reads the sources before the tool does, and step 2 holds the new archive against that: a file more or less, or one of another size, and nothing is changed. What it does not see: a file that is written to
while it is packed and keeps its size.

An Esc before step 3 ends it, and nothing is changed. **Rights**: the new file never has wider ones than the old one had. `cp --attributes-only` of GNU gives it mode, owner, group and ACL;
elsewhere `chgrp` or `chown` and `chmod`, and an ACL is refused. Both files are compared afterwards, a difference refuses. In Git-bash and MSYS2, which do not show rights, `icacls` must list none
but inherited ones. What is not kept: extended attributes, alternate data streams and attributes of Windows like `hidden`.

### A new archive

`Pack` goes the same way, by the steps 2 and 3 above (`fv.fmarc._work`), with the sources read before as by `Put`, and everything in the archive has to be one of them.

* **FILE is not there**: the new one gets its name by `mv -n`, and what has come under that name meanwhile stays, with a reason. It is made with the user's own umask, so it has the rights of any new file there.
* **FILE is there**: rc 3, and nothing is done; REPLY says what it is. With `replace` and that, and the file still the same, it is replaced like an archive that is changed: looked at once more right before the one rename, the same rights.
  It need not be an archive. What a change refuses (two names, rights of its own, another user's, outside the jail) is refused here, before the question. A link stays one, and its file must have an ending of the same kind.

## Limits

* A name with `/` at its beginning, or `..` in it, is in no panel, and nothing leads to an entry below a file or a link: ` (part)` says so, and `Count` leaves them out.
* A link is never followed. In a zip, a 7z and an old rar it is not known where it leads.
* On Windows a link to a folder (a junction) cannot be put into a zip or a 7z, nor a folder that holds one: 7-Zip keeps its name only. F5, F6 and Alt+F5 say
  `docs/j: 7-Zip has not kept where this link leads`, the archive stays as it was and the sources where they are. A tar takes it.
* An archive in an archive cannot be opened yet: a panel shows one plugin's place, and this one opens files.
* What `Count` takes follows what is counted. On a Windows laptop, of 100 000 entries: a folder of 1000 about 0.07 s, all 0.3 s (of 10 000: 0.01 and 0.03 s). It is slower,
  up to about 3 s for 100 000, when many but not all folders are marked, or when what is counted has names that no panel can show.

## Contract (kcl README §1)

Functions `fv.fmarc._*`, locals `__fa_*`, globals `__FV_FA_*`; an object's data in arrays with its name in theirs, gone after `Close`. A member answers by
`RESULT` and `REPLY` and prints nothing. The caller's IFS, `nocasematch`, `nullglob`, `failglob`, `noglob`, `set -eu`, posix mode and locale neither change the result nor are changed.
Names in an archive are foreign data: never run, never expanded, never a subscript. Processes: `stat` at each look at the file, those of
tarchive when it lists, unpacks, tests or changes, for `Get` `mkdir`, `chmod`, `mv`, `rm` and those of ttreecmp, for a change also `readlink`, `ls`, `cp`, `chown`, `chgrp`, `getfacl`, on Windows `cygpath` and `icacls`.

## Tests

`bash kcl/fv.fmarc/tests/tests.sh`

| file | what |
|---|---|
| 001_Contract | the class, its row in kfm's registry, the endings against tarchive's, nothing loaded at kfm's start |
| 002_Place | a place as text, there and back with any byte; what is refused |
| 003_Members | every member on archives of each kind that can be made here; two objects; names that no panel can show |
| 004_Reasons | why an archive cannot be opened or read |
| 005_Changed | archives that are changed, replaced, cut off or gone between two calls |
| 006_Caller | the members under many states of the caller's shell; nothing left behind |
| 007_Count | `Count`: numbers, what makes them a part, what is no longer there |
| 010_Open to 013_Leave | in kfm, by keys: what opens, moving around, places, the ways out |
| 014_Esc | Esc in a listing |
| 015_Gate | what kfm refuses in an archive, and with its file |
| 016_Count | Space on a folder and Ctrl+L |
| 020_Get to 023_GetStop | `Get`: from a zip and a 7z, from tars, with faults, stopped |
| 024_View | F3 in an archive |
| 025_CopyOut to 027_CopyOutTar | F5 out of an archive |
| 028_Unpack | Alt+F9 |
| 029_Test | `Test archive` |
| 030_GetHeld | `Get` when another program has a new file open |
| 031_Change, 032_ChangeEmpty | `Remove` and `MakeDir` on real archives; all of it deleted; what cannot be changed |
| 033_ChangeFault | a change that fails or is stopped at each step: the archive is the old one, to the byte |
| 034_ChangePlace | links, rights, groups, ACLs, the jail |
| 035_ChangeKeys | F8 and F7 in kfm, by keys; both panels on one archive |
| 036_Put | `Put` on real archives; what would be replaced; what is refused |
| 037_PutFault | `Put` when the sources, the archive or the answer change meanwhile, and on Esc; `Rename` |
| 038_PutKeys | F5 into an archive and Shift+F6 in kfm, by keys |
| 039_Pack | `Pack` with real tools: what is in it, its rights, what it replaces, what is refused; the endings |
| 040_PackFault | `Pack` that fails or is stopped; a file that gets the name meanwhile |
| 041_PackKeys | Alt+F5 in kfm, by keys |
| 042_MoveIn, 043_MoveInFault, 047_MoveInMore | F6 into an archive, by keys: the sources are in it and gone; sources and archives that change meanwhile |
| 044_MoveOut, 045_MoveOutFault | F6 out of an archive, by keys: what goes from it and what stays; an archive that changes meanwhile or says no |
| 046_MoveOutMore | `Get` with `move` and `Remove` with `moved` |
| 048_MoveInLink | F6 and F5 into a zip on Windows with a junction among the sources: refused, nothing is changed |

`fma_testlib.sh`, `fma_steplib.sh`, `fma_getlib.sh`, `fma_cplib.sh`, `fma_chglib.sh` and `fma_mvlib.sh` are shared by them.
