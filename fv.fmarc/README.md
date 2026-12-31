# kcl/fv.fmarc — archives in the panels of kfm

`TFmArchive` is the plugin `arc` of the file manager [kfm](../fv.fm/README.md): it shows a zip, 7z, rar, tar or compressed tar in a panel
like a folder. How it is used: [Archives](../fv.fm/README.md#archives) in kfm's manual. What is in an archive tells [tarchive](../tarchive/README.md).
Archives can only be looked at so far: nothing is unpacked or changed.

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
| `Can WORD` | yes for `count`, and for `view` and `copyout` when there is a program that unpacks it |
| `Count PLACE NAMES` | files, folders, others and bytes of these entries and all below them, from the kept list, no job. PARTIAL is 1 when a size is not known or an entry was left out |
| `Close` | frees all |

**Is it still the same file**: device, inode, size and the times of change, with their fractions where `stat` has them. A file that
is written while it is listed is listed again next time.

**When it cannot be read** the box has tarchive's reason, or that of the tool. The list that was there stays, so the panel does too.

**When the new list does not have the folder**, the panel keeps the rows of the old one. `Enter` and `Count` are then refused, `the archive has changed: Ctrl+R`: the rows and the
list would not be of one archive.

## Limits

* A name with `/` at its beginning, or `..` in it, is in no panel, and nothing leads to an entry below a file or a link: ` (part)` says so, and `Count` leaves them out.
* A link is never followed. In a zip, a 7z and an old rar it is not known where it leads.
* An archive in an archive cannot be opened yet: a panel shows one plugin's place, and this one opens files.
* What `Count` takes follows what is counted. On a Windows laptop, of 100 000 entries: a folder of 1000 about 0.07 s, all 0.3 s (of 10 000: 0.01 and 0.03 s). It is slower,
  up to about 3 s for 100 000, when many but not all folders are marked, or when what is counted has names that no panel can show.

## Contract (kcl README §1)

Functions `fv.fmarc._*`, locals `__fa_*`, globals `__FV_FA_*`; an object's data in arrays with its name in theirs, gone after `Close`. A member answers by
`RESULT` and `REPLY` and prints nothing. The caller's IFS, `nocasematch`, `nullglob`, `failglob`, `noglob`, `set -eu`, posix mode and locale neither change the result nor are changed.
Names in an archive are foreign data: never run, never expanded, never a subscript. Processes: `stat` at each look at the file, and those of
tarchive when it lists.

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

`fma_testlib.sh` and `fma_steplib.sh` are shared by them.
