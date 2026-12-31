# Card A4: `kcl/tarchive` — zip and 7z created, added to, deleted from, renamed in

Read first: [PLAN.md](PLAN.md) §2 (above all F4, F6, F9, F12, F15, F18 to F20, F23 to F27, F35, F37, F43, F44), §3, §3.1, §4.4, §4.7; [A3_CARD.md](A3_CARD.md) ("The rule over all", "The members", "`verify`",
"Tests", "Limits": they hold here word for word); `kcl/tarchive` as it is, above all what A3's critic changed.

7-Zip only (`7zz`, `7z`, `7za`, p7zip, the native one of Windows). Without it `can` gives the reason and the package, also where `unzip` lists and unpacks. A rar is only read. No Info-ZIP `zip`.

Three parts, each reviewed and committed by the supervisor before the next one starts:

* **A4a** (done) the probe: the questions below, on every CI row. No code in the unit.
* **A4b** `createJob`, `deleteJob` for zip and 7z.
* **A4c** `addJob`, `renameJob`, `renamed`; README.

## The rule over all

As in A3: **the archive that is there is never written to**, OUT is a new file, complete = status 0 AND `testJob` AND `verify`. For 7-Zip one thing more: **it is never given the name of the old
archive for a changing command.** F25: `rn` with `-u- -u!NEW` changed the original on one system. So: the old archive is copied into OUT (made without overwriting, as `put` does it), and 7-Zip changes OUT in
place. That costs the room of three archives for a while (F90); the README says so.

7-Zip writes `OUT.tmp` or the like beside OUT and renames it: what is left of that when it fails or is killed? The README says what the caller has to remove.

## Part A4a: questions, each answered by a run on every row, not from memory

A script for the throwaway workflow (`arcprobe.sh`, as in A0 and A3): one short verdict line per question and row, the words of the tool where it fails; the versions of 7-Zip (and of p7zip) first.
Each archive in the probe is made by 7-Zip itself **and**, for zip, byte by byte by our own writer as Info-ZIP, Windows and Java make them (`tar_testlib.sh` has the makers of A1 and A2).

1. **What a change does to the entries that stay.** Delete one entry (first, middle, last) of a copy: which of name bytes, flag UTF-8, times (DOS, `UT`, NTFS), mode and "made by", links, comment of an
   entry, comment of the archive, extra fields that 7-Zip does not know, stored and deflated bytes, methods it cannot unpack, encrypted entries, a stub in front, bytes behind the end, zip64, two entries of one name
   are not the same afterwards? By our own reading of the bytes, not only by `7z l`. The same for a 7z: times, attributes, links, empty folders, anti-items, encrypted and solid blocks without a password.
2. **Names that cannot be asked for** (flag `n`): does `d` of another entry leave them alone, in name and in bytes? This is the most dangerous one: 7-Zip reads every name and writes the whole directory anew.
3. `d` and `rn` with `-spd -ssc`, names from a list in double quotes (F15): `*`, `?`, `[`, a blank or a dot at the end, `-dash`, `@at`, `!x`, a `"` in it, a `\`, a folder without an entry of its own, a folder (does everything below go,
   and nothing else: `d` beside `dd`, `d.txt`), a name twice in the archive. What happens when a name of the list is not there: status?
4. `a`: a folder from the list with all below it, empty ones too; odd names; one name that is no UTF-8 (F18) or beyond U+FFFF (F43) on top and deep in a folder: status, and what is in the archive. Links with `-snl` (F23), to
   files, folders and nothing; hard links; a pipe or a socket in a folder (does it hang? is it left out silently?); a file that cannot be read, that is gone; modes and times to the second in zip and 7z; `-mcu`; a file over 4 GB is not to be probed.
5. **INTO.** 7-Zip stores the path as it is asked for. Which way puts `DIR/a` into the folder `x/y` of the archive on every row, with odd names in both? (i) `rn` afterwards; what if the top has an `a` already;
   (ii) a folder `x` with a link `y` to DIR in a folder of our own (F23: who follows it? links need rights on Windows, a junction does not); (iii) something else. What does `a` do with an entry of the same name: replace it, by `-ssc` in the exact letters only?
   A file over a folder and a folder over a file?
6. `rn` of a folder: do all below it move? A chain or a swap in one list (`a` → `b`, `b` → `a`)? A new name that is there already: two entries, or an error?
7. A new empty archive, and one whose last entry is deleted: what is left (for zip and 7z), can it be listed, tested, added to?
8. The statuses: a full disk (`ulimit -f` or a small file system), a wrong option, killed: which are not 0? What of a warning (status 1) with a source that could not be read?
9. The native 7-Zip on Windows: a `\` or a `/` in lists; names that Windows cannot have; `OUT.tmp` and a file that is open.

Where the answer to 1 or 2 is "something of an entry that stays is changed or lost", say what `list` and `verify` see of it. **What they cannot see decides the design**: then the change is refused for such archives, or a zip is changed by
copying its parts ourselves, as the tar is (F30: we read its directory already; what would be written anew is the directory at the end).

## After A4a (2026-12-31): what holds, over everything else in this card

The answers are in [A4_FACTS.md](A4_FACTS.md) (F48 to F93); its §4 is accepted with the notes below. **A zip and a 7z are changed by 7-Zip in the copy OUT; no copying of parts of our own** (F48 to F51).

* **Never `-p`** with a changing command (F55); stdin from `/dev/null` is enough. **No `--` in front of `@LIST`** (OUT is absolute). `-mcu=on` for a zip only.
* The room is that of **three** archives at the peak (F90); after a failure or a kill the caller removes OUT and `OUT.tmp` (F91), once no process of the tree is left (F92). README.
* The copy is made by `cat` without overwriting and is held against the size of the old one before 7-Zip runs (F86). An `OUT.tmp` that is there: rc 1.
* Refused beforehand (rc 1, the name in the reason): an entry that stays and is encrypted, for no test of the new archive can be 0 (F54); an entry asked for with the flag `n` (F52, F62, F63, F75).
* A name with a NUL (F51): refused where our own reading of the zip's directory shows it. For a 7z, where nothing does: a line in the README.
* Only status 0 of each step is good. Then `testJob` and `verify`, as with a tar.
* `createJob`: its command looks at the sources itself **before** 7-Zip starts, all below them too: anything but file, folder and link ends it with that name (a pipe hangs 7-Zip on Unix, F67); a link too where 7-Zip is p7zip (F70).
  `addJob` sees that in the manifest, before the command.
* What only 7-Zip for Windows cannot store (F74, F76) is refused on top by name; below a folder `verify` finds it, `addJob` refuses it by the manifest.
* `addJob`: `cat`, `d` of all that gives way (F83), `a`, `rn`: INTO by way F80.
* `renameJob`: a name that is there already, or that something lies below, is refused (F84). `verify` gets the one rule of F58 (a time one second later, only of what was renamed, only in a zip), marked by `renamed`.
* **Since the second probe** ([A4_FACTS2.md](A4_FACTS2.md), F100 to F112; where it differs from the first it holds): F80 holds on every row. Every call has `-tzip`/`-t7z` and `-sae`. **A4c follows the recipe of its §3**, with its step 4 for
  folders that are on both sides, and `verify` the rule of its §4. What is marked "local" or "I suppose" there is asked by the tests of A4c on CI, before anything relies on it. With p7zip a source whose name is no UTF-8 is refused at any depth (F102: it hangs).

## Parts A4b and A4c: the members

As in A3's table. The names of sources that 7-Zip would store wrongly are refused **before** (rc 1, the first such name in the reason), where the listing or the manifest shows them; what only the disk shows must fail or be found by `verify`.

| member | answer |
|---|---|
| `renameJob FILE PREFIX I NAME LISTS OUT WORDS` | WORDS = the words of one command that writes FILE, with the entry of index I (a folder: with all below it) called NAME, into OUT. NAME: the whole new name in the archive, so that an entry can move into another folder; nothing of that name may be there (rc 1) |
| `renamed PREFIX KIND I NAME OUT` | the arrays OUT: the listing as it must be after it, for `verify OUT '' NEW '' ''`. No process |

`verify` learns nothing new, unless A4a shows that 7-Zip rightly changes a field (say, a time that a zip cannot keep to the second): then one rule per case, named in the README.

* A tar: `can tar rename` stays rc 1 with its reason.
* Encrypted archives: no password is ever asked for or passed on. What cannot be changed without one is refused before the command, with that reason.
* No option from the environment or a config file of 7-Zip; stdin from `/dev/null`, `-y`, and no `-p` (F55).

## Limits

About 300 lines of code for A4b and A4c each, the probe as short as it can be. Stop and report after A4a in any case.
