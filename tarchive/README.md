# kcl/tarchive — what is in an archive

A kklass **static** class without a screen: the kind of an archive, whether something can be
done with it here, and its entries as arrays: zip, 7z, rar, tar and the compressed tars. The
work is done by the programs that are there: GNU tar, 7-Zip, unzip; a zip is listed without any.
A kcl unit of its own (no FPC class). It **lists, unpacks and tests** all of them. It makes a new tar (compressed or not),
zip or 7z, or one without some of its entries, or with more; and a zip or 7z in which an entry has another name. It never writes to an archive that is there.

```bash
source /path/to/kbool/kbool.sh
kk.uses tarchive

tarchive.kindOf backup.tgz && echo "$RESULT"      # tar.gz
tarchive.list backup.tgz A || echo "$RESULT"      # the entries into A_name, A_kind ...; or why not
for i in "${!A_name[@]}"; do printf '%s %s %s\n' "${A_kind[i]}" "${A_size[i]}" "${A_name[i]}"; done
tarchive.folder A docs D                          # what is in docs, into D_name ...
```

| Member | Does |
|---|---|
| `kindOf FILE` | `RESULT` = `zip` `7z` `rar` `tar` `tar.gz` `tar.bz2` `tar.xz` `tar.zst`; `REPLY` = `name` when the file's name says so too, `content` when only its bytes do (`.docx`, `.jar`). rc 1: `REPLY` = why it is none |
| `can KIND ACTION` | rc 0: ACTION (`list` `extract` `test` `create` `add` `delete` `rename`) can be done here; rc 1: `RESULT` = why not, in one line, with the package to install |
| `list FILE PREFIX` | the entries into the arrays below, `RESULT` = how many; rc 1: `RESULT` = the reason |
| `listJob FILE WORDS` | the same for a caller that runs the command itself, first half: the array WORDS = the words of one command |
| `listRead OUT PREFIX` | second half: OUT is the file with that command's stdout; answers as `list` |
| `folder PREFIX DIR OUT` | what the folder DIR (`''`: the top) holds, from the arrays PREFIX into the same ones of OUT, the names without the folder; starts no process. rc 1: no such folder |
| `pick PREFIX KIND SEL P` | which entries can be unpacked, see [Unpacking](#unpacking); `RESULT` = how many; starts no process |
| `extractJob FILE PREFIX P DIR LISTS WORDS` | the array WORDS = the words of one command that unpacks what was picked into the folder DIR; `RESULT` = how many names it asks for; rc 1: `RESULT` = the reason |
| `manifest PREFIX P SEL ROOT M` | the same entries as a manifest of [ttreecmp](../ttreecmp/README.md), `RESULT` = how many; starts no process |
| `testJob FILE WORDS` | the array WORDS = the words of one command that reads the whole archive and writes nothing |
| `createJob KIND DIR NAMES LISTS OUT WORDS` | the array WORDS = the words of one command that packs NAMES of the folder DIR into the new archive OUT, see [Changing](#changing); `RESULT` = how many names; rc 1: `RESULT` = the reason |
| `deleteJob FILE PREFIX SEL LISTS OUT WORDS` | the same of a command that writes FILE without the entries SEL into the new archive OUT; `RESULT` = how many entries go |
| `addJob FILE PREFIX DIR NAMES INTO M LISTS OUT WORDS` | the same of a command that writes FILE, with NAMES of DIR put into its folder INTO (`''`: the top), into the new archive OUT; M: the manifest of these sources by [ttreecmp](../ttreecmp/README.md); `RESULT` = how many names |
| `renameJob FILE PREFIX I NAME LISTS OUT WORDS` | the same of a command that writes FILE, with the entry I (an index), and all that is below it, called NAME (with its folders), into the new archive OUT; zip and 7z only; `RESULT` = 1 |
| `renamed PREFIX KIND I NAME OUT` | the listing PREFIX of an archive of that KIND as it must be then, into the same arrays of OUT: OLD for `verify`; `RESULT` = how many entries have another name; rc 1: `RESULT` = why it cannot be |
| `verify OLD GONE NEW ADDED INTO` | is a new archive's listing what it must be: rc 0, `RESULT` = how many entries it has; rc 1: `RESULT` = the first difference; starts no process |

rc 2 is a malformed call: a wrong number of arguments, an empty name of a file, no such KIND or
ACTION, a PREFIX that is no name or that has arrays which take no text as it is.

With [tjob](../tjob/README.md), so that the script stays awake:

```bash
tarchive.listJob "$file" W && tjob.add -o "$out" -- "${W[@]}"
...                                               # tjob.run, tjob.poll
tarchive.listRead "$out" A || echo "$RESULT"
```

## The arrays

One element per entry; what is not known is empty.

| array | |
|---|---|
| `_name` | the name with its folders: no `./` in front, no `/` at the end, no part empty or `.` |
| `_kind` | `f` file, `d` folder, `l` link, `o` something else |
| `_size` | bytes, of files only |
| `_mtime` | seconds since 1970 |
| `_mode` | the rights, octal |
| `_link` | what a link leads to (tar, new rar); for a hard link the name of its first one |
| `_ld` | a link: `1` it leads to a folder of this archive, `2` to nothing that is in it; empty: something else, or not known |
| `_raw` | the name as the tool has it. That is what the tool has to be asked for, and it is **not** always the name in the archive: 7-Zip for Windows writes `\` between folders, and U+F000 + the code for a character that Windows cannot have |
| `_flag` | letters, see below |

The order: by the folder an entry is in, then by its name, both in byte order.

| flag | |
|---|---|
| `u` | **unsafe**: an absolute name, `..` as a part, on Windows also `X:` in front or a `\`; and all that is below a link or a file of this archive (on Windows and macOS `l/x` below the link `L`, too). It is listed, but must not be unpacked under that name |
| `e` | encrypted |
| `n` | the tool cannot be asked for it by its name, and the name shown may differ from the true one: see the drivers |
| `h` | a hard link |
| `v` | a folder that has no entry of its own: it is only a part of names |
| `w` | a folder that was a link or a file by an earlier entry of the same name: what is in it is unsafe |
| `t` | there is more than one entry of this name, also of a folder; the last one is shown |
| `x` | a link in a zip or a 7z that has no data: the archive does not say where it leads, and nobody can make it again. 7-Zip for Windows packs a link to a folder like that. Only in a listing by 7-Zip |

An entry that is there twice is listed once, the last one, with the flag `t`. In a zip, a 7z and a rar two entries whose
names in the archive differ can be shown under one name (`./a` and `a`; a line feed and `_`): the last
one is listed, with the flags `n` and `t`, for it is not known which of them the tool would take.

An archive is refused (`its names are too long or too many to be listed`) when a name or a link's
target has more than 4096 bytes, all names together more than 64 MiB (each folder in them counts as a
name), or when there are more than 1 000 000 entries: a small file can hold more than the memory does.

## Unpacking

The unit says what to run and what must be there afterwards; the caller runs it. **An item is complete only when
the status of the command is 0 and the comparison finds nothing.** Neither is enough alone: a tool can leave an entry
out and report 0; and a file with a wrong check sum has its right size, so only the status tells. With
[tjob](../tjob/README.md) and [ttreecmp](../ttreecmp/README.md), into a private folder in `$dir`:

```bash
tarchive.list "$file" A && tarchive.kindOf "$file" && kind=$RESULT
sel=(0 3)                                          # indexes into A_name; a folder: all that is below it
tarchive.pick A "$kind" sel P
for i in "${!P_skip[@]}"; do printf '%s: %s\n' "${P_why[i]}" "${A_name[P_skip[i]]}"; done
tjob.new && tjob.stage "$dir" && stage=$RESULT && tjob.folder && lists=$RESULT
mkdir "$stage/new"
tarchive.extractJob "$file" A P "$stage/new" "$lists" W || echo "$RESULT"
tjob.add -- "${W[@]}" && tjob.run && failed=$RESULT # a line per name on stdout; 0: the command ended with 0
tarchive.manifest A P sel "$file" M                # what must be there
copy=(); for i in "${sel[@]}"; do copy+=("$stage/new/${A_name[i]}"); done
ttreecmp.read copy C && ttreecmp.compare M C -     # (into TTREECMP_VERDICT)
for k in "${!sel[@]}"; do
    if (( failed == 0 )) && [[ -z ${TTREECMP_VERDICT[k]} ]]; then echo "${A_name[sel[k]]}: complete"; fi
done
```

**`pick`**: SEL is an array of indexes into the arrays PREFIX; an index twice, or an entry and a folder
over it, counts once. The answer is four arrays:

| array | |
|---|---|
| `P_take` | the indexes to unpack, in the order of the listing |
| `P_skip` | those that are left out |
| `P_why` | for each of these a letter, the first that fits: |
| | `u` an unsafe name |
| | `e` encrypted |
| | `n` the tool cannot be asked for it by its name |
| | `o` a device, a pipe or the like: never made |
| | `h` a hard link whose first name is left out, not there, no file, or (in a tar) behind it; or one over more than 16 others |
| | `b` the tool cannot be asked for it without what is below it, and something there is left out: a folder of which nothing can be unpacked (in a tar only one that has no entry of its own); in a zip, 7z and rar also a file or a link that has something below it |
| `P_help` | entries that were not asked for but have to be unpacked too: the first names of hard links |

A folder without an entry of its own is in `P_take` as soon as something in it is.

**`extractJob`**: DIR is an empty folder, LISTS another folder of the caller's, both absolute. The names
are written into a new file `tarchive.N` in LISTS; it has to stay until the command has ended, and the
caller removes it. What is in P is unpacked with its folders and nothing else, `P_help` too: that is the
caller's to remove or to leave out. The words do not depend on the folder they run in, and options in the
environment (`TAR_OPTIONS`, `XZ_DEFAULTS`) do not count.

**`manifest`**: item k is SEL[k], with the path ROOT/name and those entries of `P_take` that are below it.
ROOT stands for the archive as the *source* of the comparison: its own path is good for it. Do not take
the folder it was unpacked into: ttreecmp would then find every item to be its own copy. An item of
which nothing is taken has no entry, and is never complete (`gone`); an entry left out of a folder is not in
the manifest: look into `P_skip` for these. On Windows and macOS an item is marked (`M_x`: `error`), and so never
complete, when it may hold what is another entry's: two names of what is unpacked differ only in their letters (`D/a` and
`d/a`; A to Z), one of them in the item, over it, or what a hard link in it leads to. Two folders are none the worse, and
of two in one item the comparison finds that one is missing.
rc 2: an entry twice in SEL, or in another one of SEL, or a P that was
picked for another SEL; rc 1: an unsafe name as an item, which has no path below ROOT.

**`testJob`**: status 0: the archive is whole; else the reason is on stderr. The names go to stdout, a line for
each (as the tool writes them: that is for a progress, not to be read back).

## Changing

As with unpacking: the unit says what to run, the caller runs it, and the caller puts the new archive in the place of
the old one. **The new archive is complete only when the status of the command is 0, and that of `testJob` for it, and `verify`
finds nothing.** With [tjob](../tjob/README.md), an archive without some entries:

```bash
tarchive.list "$file" A && sel=(0 3)               # indexes into A_name; a folder: with all that is below it
tjob.new && tjob.stage "${file%/*}" && stage=$RESULT && tjob.folder && lists=$RESULT
new=$stage/${file##*/}                             # (the same ending: see below)
tarchive.deleteJob "$file" A sel "$lists" "$new" W || echo "$RESULT"
tjob.add -- "${W[@]}" && tjob.run && failed=$RESULT
tarchive.testJob "$new" T && "${T[@]}" >/dev/null && tested=1
if (( failed == 0 && tested )) && tarchive.list "$new" B && tarchive.verify A sel B '' ''; then
    chmod --reference="$file" -- "$new"            # (GNU chmod; elsewhere: stat, chmod)
    mv -f -- "$new" "$file"                        # complete
else echo "$RESULT"; fi
```

The new archive is a new file: its rights come from the caller's umask, and it is the caller's own. When the old one was
`600`, or somebody else's, that is the caller's to put back in front of the `mv`, as in the example (`chown` for the owner).

A new archive out of `a` and `b` in the folder `$dir`:

```bash
names=(a b); paths=("$dir/a" "$dir/b")
ttreecmp.read paths M                              # what is there, in front of the packing
tarchive.createJob tar.gz "$dir" names "$lists" "$stage/new.tar.gz" W || echo "$RESULT"
...                                                # run it, testJob, list into B
tarchive.verify '' '' B M ''
```

The two files `a` and `b` put into the folder `docs` of an archive:

```bash
tarchive.list "$file" A
names=(a b); paths=("$dir/a" "$dir/b")
ttreecmp.read paths M
tarchive.addJob "$file" A "$dir" names docs M "$lists" "$new" W || echo "$RESULT"
...                                                # run it, testJob, list into B
tarchive.verify A '' B M docs
```

**OUT** is an absolute path under which nothing is, in a folder that is there. The command makes it and writes over nothing:
what came there in the meantime stays, and the command fails. When it fails, what it has written of OUT is left, and is the
caller's to remove, as are the lists `tarchive.N` in LISTS (a folder of the caller's; the list has to stay until the command has
ended). Give OUT the ending of its kind: a compressed tar is known only with one (`kindOf`), and so is a tar in which nothing
is left.

What is said below of `createJob`, `deleteJob` and `addJob` is for a tar; for a zip and a 7z see [Changing a zip or 7z](#changing-a-zip-or-7z).

**`createJob`**: KIND is any kind but `rar`. NAMES: an array of names directly in DIR, each once, no `/` in them; a folder is packed
with all that is in it, a link as a link. rc 1, too, when OUT or the list would lie in what is packed. A line per entry on stdout.

* The format is that of GNU tar: names of any length and any bytes. It has no parts of a second, no ACLs and no
  extended attributes. Owners and rights are stored as they are, the set-uid bits too.
* What cannot be read makes the command fail. A socket is left out by tar with status 0; `verify` says so, as of
  a file that has another size than the manifest.
* On Windows the rights and links are those that the runtime shows. A name like `c:x` is refused at the top of an archive there (rc 1):
  `list` takes it for a drive, and it could not be unpacked again. In a folder it keeps its name.

**`deleteJob`**: PREFIX are the arrays of `list` for this FILE as it is now. A folder without an entry of its own goes with
what is in it. All entries go that have the name as `list` shows it: `./a` and `a`, and each copy of an entry that is there
twice.

* What stays is copied as it is, byte for byte, with all headers that belong to it, in the same order. A global header of
  pax stays also when what is behind it goes (`git archive` keeps the commit in one), and so do the label of a volume and entries that the
  listing leaves out. Only what is behind the end of the tar is dropped, and the end is made anew: zeros up to
  the next 10240 bytes.
* `tar --delete` is not used: with GNU tar 1.35 it damaged sparse files and what is behind them, dropped global headers, and
  gave an archive that was cut off a proper end, all with status 0.
* rc 1: `X is a hard link to Y, which has its data`: Y would go and X stay. Delete both, or neither. `/a`, `../a` and `a` are one
  here, for tar unpacks them as one. A link that the listing
  does not show, for another entry of its name comes later, is found by the command, which then fails.
* The command holds its own reading of the tar against that of GNU tar, entry by entry and up to the end: the place of each, and its
  size. It fails when they differ, when the tar is cut off or damaged, when it is one part of several, and when a header is not understood. Over
  8 GB the size of an entry is the one that tar prints; a sparse file with a size like that is refused. So are forms that no `tar`
  writes and that can be read in two ways: a hard link, a folder or a device with data, a sparse file that says it has more parts than it has,
  a size for all entries in a global header.
* A compressed tar is unpacked three times, and packed again with the usual level of its program. So is a stream of several
  parts: it becomes one.
* It needs a `dd` that knows `iflag=fullblock` (all systems of the tests have one); without it the command fails.

**`addJob`**: the entries that stay are copied as by `deleteJob`, and what `createJob`'s command would write comes right behind them, all
in one stream; nothing uncompressed is put on the disk. What is said above of both holds here too.

* INTO is a folder of the listing, by its name there, with an entry of its own or without one. rc 1: there is no such folder, its
  name is unsafe, or it was a link or a file by an earlier entry (flag `w`).
* M has the sources in the order of NAMES. rc 2: it is of others; rc 1: a source was not there or not read whole when it was made.
* **What gives way** is worked out from M: an entry of the name of a new one. A folder comes to a folder: what is in both is
  replaced, the rest stays. When only one of the two is a folder, the old one goes with all that is below it. As with `deleteJob` it is
  rc 1 when a hard link that stays needs an entry that goes.
* The disk is read when the command runs. What has changed there since M was made is a difference for `verify`: another
  size, a file more or less. A new file that has the name of an entry of the archive is then in OUT twice, and `verify`
  says so.
* What was there keeps its order, new entries come at the end; so an entry that is replaced moves there.
* Names that differ in their letters only (`A`, `a`) are two for the archive, also on Windows and macOS, where one of them would be
  written over the other. But a folder beside a link or a file of such a name is rc 1 there: `docs/x: it would be below Docs, which is
  no folder`. What is in it, new or old, could not be unpacked again.
* A global header of pax would hold for the new entries too: GNU tar gives them its `mtime`, `path`, `size` or `uid`. So the command
  fails when there is one with more than a `comment` (that of `git archive` has no more) and a label
  (`tar --format=posix -V`), which does nothing to an entry. 7-Zip does not heed them.

**`verify`**: OLD and NEW are the names of two listings, GONE an array of indexes into OLD (as SEL was), ADDED a manifest of
[ttreecmp](../ttreecmp/README.md) of what was packed, INTO the folder of the archive it is in (`''`: the top). `''` for
OLD, GONE, ADDED: none. NEW must have each entry of OLD but those that go, the same in kind, size, time, rights, target,
flags and spelling; what was added, by name, kind and size; and nothing else. What gives way to it is what `addJob` lets go, so its
entries need not be in GONE. An
entry that was unsafe only for being below a link or a file that has gone may lose the flag `u`. Something added that is unsafe
in NEW is a difference: `it could not be unpacked again`. So is a link with the flag `x`, `7-Zip has not kept where this link leads`, and a name that is in NEW more than once (flag `t`), `it is there more than once`, but for
what stays and was so in OLD.
rc 2: an index, listing or manifest that is none.

What it does not see: what is in the files; times, rights and targets of what was added (but that a link has lost its own: flag `x`); whether a link leads into the archive
(`_ld`: that changes with what goes and comes); headers that are no entries. For what stays the commands of `deleteJob` and `addJob` guard these.

## Changing a zip or 7z

7-Zip does it; without one `can` gives the reason and the package. A rar can only be read, and in a tar nothing can be renamed. The calls, the order of the steps and what makes the new archive complete are the same as for a tar. Here all three are
needed as well: 7-Zip reports 0 when a name is not in the archive, and some versions do on a full disk, with a broken archive. OUT is a new
file here too: its rights come from the umask, and it is the caller's own.

* **`deleteJob`**'s command copies the old archive to OUT, holds the size against it, and lets 7-Zip take the entries out of that copy. 7-Zip
  never hears the name of the old one.
* 7-Zip for Windows takes the names that are to go for those of files where it runs, and gives them the letters that these have on the disk: beside
  a `readme.txt` it does not find the `README.txt` of the archive, and reports 0. So the command lets every 7-Zip take out and rename in an empty folder, which it
  makes beside its list, `tarchive.N.d` in LISTS, and removes again, on a failure too. When the command is ended from outside this empty folder can stay. With
  7-Zip for Windows the path of LISTS may not have more than about 240 characters.
* **Room**: 7-Zip writes the changed archive to `OUT.tmp` beside OUT, so for a moment there are three: the old one, OUT and `OUT.tmp`.
* **What the caller has to remove** when the command fails or is ended: OUT **and `OUT.tmp`**. First the whole tree of processes must be gone: p7zip on MSYS2
  and Cygwin and the `7z` of Chocolatey are starters, and when these are ended the real 7-Zip runs on and writes. rc 1 when
  something is there already under the name `OUT.tmp`.
* OUT may have any name, also one without an ending.
* The command says nothing on stdout, so there are no names for a progress. What 7-Zip has to say is on stderr.
* No password is asked for or passed on, no option is taken from the environment.

**What stays** in a zip is the same to the byte: names, flags, times, extra fields, attributes, remarks, data, and the remark of the archive. The
order of the entries may change, and a zip64 record that is not needed goes. Extra fields of the directory that are malformed, or are only there to fill a gap, are dropped, also from
what stays. Bytes between the entries and the directory go, too: the signing block of an APK, which is then no longer signed. In a 7z names, times and attributes stay; a solid
block that loses a part is packed anew, with the method that 7-Zip uses today (PPMd becomes LZMA2). A program in front of
a zip: 7-Zip keeps it, or fails.

**`deleteJob`** is refused, rc 1 with the first such name:

* `X: it is encrypted and stays, and nobody could test the new archive without its password`. Without encrypted ones that stay it works.
* `X: 7-Zip cannot be asked for it by its name`: the flag `n`; or a name with a part `.` or `..`, or that begins with a `/`:
  for `..` 7-Zip would take **all** entries, for `./x` and `/x` none, with status 0. What is below a folder that is
  asked for goes with it, whatever its name is. For a folder without an entry of its own 7-Zip is asked
  for each thing in it, so one that cannot be asked for is in the way there.

The command looks at the directory of a zip itself, and fails before it writes anything, when that is not understood, and when

* there is a NUL in a name: 7-Zip would cut the name off there, also of an entry that stays. In a 7z nothing shows such a name:
  `list` and `verify` do not see that it is cut;
* the 7-Zip is a p7zip, a name in the zip is no UTF-8, and one that is asked for has letters beyond ASCII: p7zip takes `x` and the byte 255 for `xÿ`, and would delete both.

When the last entry goes the new archive is an empty one, which can be listed and tested.

**`createJob`**: rc 1 for a name in NAMES that 7-Zip would store under another one, or not at all: with the end of a line in it, no UTF-8; with 7-Zip before 24.09 a
character beyond U+FFFF; with 7-Zip for Windows a control character, one of `"*:<>?|`, `aux`, `con`, `nul`, `prn`, `com0` to `lpt9` with any extension, and `conin$` and `conout$`, where it
would wait for a key for ever.
In front of 7-Zip the command goes through all sources with `find`, and fails with the name of the first that is

* neither a file nor a folder nor a link: 7-Zip would wait at a pipe for ever;
* a link, when the 7-Zip is a p7zip: that would store a text file in its place; and with p7zip also a name that is no UTF-8: it cannot open such a
  file, and waits for ever when it makes a zip. It did the same at a file that it may not read, so that is refused, too, and p7zip packs a zip
  with one thread only (`-mmt=1`, which takes about twice the time): then it fails at such a file at once;
* called what Windows cannot have (with one of the signs above, or no UTF-8), for 7-Zip for Windows, below a folder too;
* or that cannot be read as a folder, or is gone.

What `find` has passed and 7-Zip meets otherwise a moment later (a pipe that came in between) is not guarded. With 7-Zip on Unix a name below a
folder that is no UTF-8 is right in a zip; in a 7z it has other characters in it, and is right only for 7-Zip on Unix. 7-Zip for Windows cannot be started in a DIR whose path has more than about 260 characters:
the command fails.

**`addJob`**: what gives way is the same as for a tar; the rest is as with the two above, what is refused and what the command looks at. The steps on the copy of
the old archive: 7-Zip takes out what gives way, packs the sources, and, when INTO is a folder, gives each its name there. A step is done only when the one before ended with 0.

* 7-Zip has no word for a folder to pack into. So for INTO it packs the sources by their whole paths, without the root or the drive in front, and
  renames them. rc 1, therefore, `X: 7-Zip needs this name for a moment, to pack a source`, when the archive has an entry with such a path, or
  below it; when a folder over DIR has a name that 7-Zip does not take; and, with 7-Zip for Windows, when DIR is on no drive. On a drive that
  gives no short names (`LONGNA~1`) DIR has to be called in the very letters that it has on the disk, else `verify` finds `it should not be there`.
* A folder that is there and comes again: with INTO `''` 7-Zip puts the two together, and the folder has the time and the rights of the new one.
  In a folder INTO the one that is there stays as it is, and only what is in it comes.
  When a folder without an entry of its own has such a one below it, it stays without one; `verify` takes that for right.
  A folder that is in the archive twice, and comes again on top, is too much for 7-Zip: it fails, `Duplicate filename in archive`.
* rc 1 also when INTO has the flag `n`; when something stays that is below a file (or a link) of the archive that gives way, for 7-Zip takes it out with that; and by M, before anything runs, when there is a source that is neither a file nor a folder nor a link, a link with p7zip,
  and with p7zip and 7-Zip for Windows a name in M that they do not take.
* Links with 7-Zip for Windows: it packs those that Windows itself knows, but of one to a folder only the name, and `verify` says no to that. One that only the runtime knows (`winsymlinks:lnk` or `sys`, what Cygwin and MSYS2 make without the right to make
  others) is a file for it: the command fails with status 1, or `verify` says `another kind`. The same holds for `createJob`.
* New entries may be anywhere in the archive.

**`renameJob`**: 7-Zip gives the entry I the name NAME, and all that is below it moves along. NAME has all its folders: `a` to `docs/a` puts it into `docs`, which need not
be there. A folder without an entry of its own can be renamed, too. To swap two names takes three calls, by a third name.

```bash
tarchive.list "$file" A && tarchive.kindOf "$file" && kind=$RESULT
tarchive.renameJob "$file" A 3 docs/new "$lists" "$new" W || echo "$RESULT"
...                                                # run it, testJob, list into B
tarchive.renamed A "$kind" 3 docs/new N && tarchive.verify N '' B '' ''
```

* rc 1 for a NAME that is empty or absolute, ends in a `/` or has a part that is empty, `.` or `..`: 7-Zip would write each of these into the archive as it is.
  Also when something has this name, for there would be two of it; when it is below the entry itself, or below something that is no folder. On Windows and macOS
  names in other letters count here: `Docs/x` beside a file `docs`; but `docs` can become `Docs`.
* rc 1 for a NAME that 7-Zip could not pack a file under (as with `createJob`), or could not be asked for by afterwards: with `*` or `?` for p7zip, with a part that ends in a dot or a blank
  for 7-Zip for Windows; with U+FFFD or U+EF80 to U+EFFF, and for 7-Zip for Windows U+F001 to U+F07F, which stand for others in what 7-Zip shows.
* rc 1 when an entry is encrypted, also when it is the one that moves; and for an entry with the flag `n`, or with one below it.
* **What a renamed entry of a zip loses**: all its extra fields, so its times of Unix, its owner, and what nobody knows; a time of NTFS stays, or comes
  anew with 7-Zip from 23.01 on. Its data, remark, attributes and rights stay. In a 7z nothing is lost.
* An entry with its sizes behind the data (Java and streams write such) can only be renamed by 7-Zip 25.01 and later, which then drop that mark. The others fail with status 2.

**The time of a renamed entry of a zip** may change, and that is why there is `renamed`: only what it has marked may have another time in `verify`, and only one of these. It wants the KIND, for
the arrays do not tell a zip from a 7z, where the time stays; and the 7-Zip that is here must be the one that renames.

* 7-Zip from 23.01 on, and that for Windows: an entry that has only a time of DOS gets one of NTFS, worked out with the offset that the zone has **today**. In a zone with a
  summer time an entry of July that is renamed in December is **an hour off for good**. 7-Zip for Windows goes by the zone of Windows.
* An entry without a time (its time of DOS is 0, which is no day: the zip package of Go writes such) gets one from every 7-Zip: 1980-01-01, 0 h, a time of DOS, which has no zone.
  `verify` takes that.
* 7-Zip up to 21.07 and p7zip make a time of DOS out of one of Unix: without a zone, in steps of 2 seconds, so it may be a second later. In a zone with a summer time it may be more: then `verify`
  says `another time`, though nothing else is wrong.
* A 7-Zip between these two was not tried: there any other time is a difference.

`renamed` has the order of the old listing, and `_ld` is empty: it is for `verify`, not for `folder`.

What a zip and a 7z do not keep: hard links become two files; owners; with 7-Zip for Windows also the rights, and **a link to a folder that Windows itself knows**
(a junction, `mklink /J`, or `mklink /D`): only its name gets in, not where it leads. `verify` finds such a one among what was added, `docs/j: 7-Zip has not kept where this link leads`, also when
it leads to nothing; what is in the archive already may stay (flag `x`). Any other link is stored as the data that Windows has about it, which only Windows can use. 7-Zip on Unix stores where every link leads.

## Unpacking a tar

* Files get the rights of the archive less the umask, never the set-uid, set-gid and sticky bits; owners are
  not taken over, for root neither. Times are.
* A folder that nobody may write to (`555`) gets what is in it, and is then as in the archive: whoever
  removes it has to `chmod` it first (`rm -r` alone fails, but for root). One that nobody may read (`000`)
  cannot be compared either: `copy-unreadable`, not complete.
* An entry that is there twice is unpacked twice: the last one stays.
* A link is made as a link, wherever it leads, and nothing is written through it: what is below one is
  unsafe. On Windows with Git-bash and MSYS2 a link needs the right to make one (Windows' developer mode), and
  what it leads to may have to be there already; else it is missing, never a copy.
  The runtime of MSYS2 makes none to nothing: such a link is missing there, and the comparison says so.
* A link, and behind it a file of the same name (no `tar` of now makes such an archive): on Linux it may come out
  as the link; the comparison tells.
* `testJob` finds what the listing does not: a tar that is cut off between two entries, or in the first 512 bytes of one. In a tar
  that is not compressed nothing guards the data of the files: a changed byte there is not found.
* A compressed one is read to its end and its check sum counts, for `extractJob` too: status 2 when that is
  wrong, though every file may be there. The listing stops at the end of the tar and does not check the sum.

## Unpacking a zip, 7z, rar

7-Zip does it, and where there is none unzip does it for a zip.

* Before unpacking: what listed the archive should unpack it too. When 7-Zip comes after a zip's own directory
  was listed, nothing changes, for the names are the same. When it goes, unzip is asked for the names of 7-Zip:
  with a control character or a `\` in one of them `extractJob` refuses (`the listing is one of 7-Zip, which is
  not here now: list it again`); else what it cannot find is missing, and the comparison tells.
* **Folders.** Neither can be asked for a folder without what is in it, so one is asked for only when nothing
  of it is; the others are made on the way. These have the rights that a new folder has (with p7zip 15 and 16
  `700`) and the time of now, not those of the archive; so they can be written to and removed.
* **Rights** of the files: those of the archive, never the set-uid, set-gid and sticky bits. 7-Zip and FreeBSD's
  unzip take the umask off, Info-ZIP's unzip does not: a file with `666` can be written by everybody. The native
  7-Zip on Windows sets none. Owners are not taken over.
* **Times** that are local ones: unzip takes each with the offset of its day, 7-Zip of Unix with that of today:
  an entry of the summer unpacked in the winter is an hour off. 7-Zip for Windows goes by the zone of
  Windows, not by `TZ`. FreeBSD's unzip gives a folder the time of now.
* **Links.** Nothing was written through a link that leads out, by any of the versions below; but not all make each link:
  7-Zip refuses one that leads up (`..`) and fails; in its place is nothing (seen up to 24.09) or an empty file (25.01
  and later ones). An absolute target it refuses too, up to 24.09; the later ones put DIR in front of it. p7zip
  and Info-ZIP's unzip make all, that of macOS none that leads out. p7zip 15 and 16 make of a link or a hard link in a new rar an empty file, and report 0. The comparison
  finds all but the changed target: it does not look at what a link leads to.
* p7zip on macOS writes letters like `ё`, `й` and `ü` taken apart into two characters: such files get other names than the archive has, and the comparison
  finds each missing that is below a folder (one that was picked by itself is found: macOS takes both names for the same). 7-Zip (the package `sevenzip`) does it right.
* On Windows a link needs the right to make one: Windows' developer mode, or the right "Create symbolic links".
  Without it 7-Zip for Windows leaves an empty file and unzip nothing, never a copy; both are not complete.
  The runtime of MSYS2 makes no link to nothing, for unzip and p7zip.
* An encrypted entry is left out (`e`), and no program asks for a password; in `testJob` it is an error.
* Links are asked for last, for unzip may be called more than once, and each call would write through the links of
  those before it, where another name is the same file.
* Status 1 of Info-ZIP's unzip is a warning (something in front of the zip): it counts as 0. In `testJob` only when the last
  line says that no errors were detected, or that the zip is empty. That of FreeBSD's is an error. macOS' unzip ends with 1,
  too, when it has refused a link: only the comparison tells.
* FreeBSD's unzip does not miss the directory at a zip's end: `testJob` reads that first, and fails when it is not there.
* `testJob` with FreeBSD's unzip stops at the first error, and its unpacking prints no names.
* unzip compares each name asked for with each entry: 4 000 names out of 4 000 took 4.5 s, 7-Zip 0.2 s (measured
  on Windows, all in one folder); twice as many names take four times as long.

## Who does it

One driver per program; the first one of a kind that can do the action does it.

| kind | drivers |
|---|---|
| tar, `tar.*` | GNU tar (found by kkore's `ktool`, `KCL_GNU_TAR`) and the program of the compression |
| zip | 7-Zip; without it `list`: the zip's own directory, read with `tail`, `od` and `awk`: always possible; `extract` and `test`: unzip |
| 7z, rar | 7-Zip (some packages of it have no rar in them) |

**7-Zip** is `7zz`, `7z` or `7za` in an absolute folder of `PATH`, on Windows last the one of its
setup. `KCL_7Z` names another one (a path, or a name in `PATH`), and then only that is tried. `7zr` is not enough: it knows no
zip. Checked are 7-Zip 21.07 and later, and p7zip 15 to 17; with an older 7-Zip for Windows a remark
could forge an entry. **unzip** (`KCL_UNZIP`) is that of Info-ZIP (also macOS' own) or FreeBSD's; that of busybox
is passed over: it cannot test and knows no passwords. It never lists.

The flag `n` with 7-Zip: a name with a line feed (it is shown as `_`; p7zip shows it as it is), or
one that is no UTF-8, or has U+FFFD in it (what 7-Zip shows for half a pair, on macOS; a true one has
the flag too). So have, for it cannot find or make them by that name:

* a name with a CR;
* with 7-Zip before 24.09 one with a character beyond U+FFFF (an emoji): one of these in the list and it
  unpacks nothing at all. (21.07 and 23.01 were seen to fail, 24.09 and later ones to take it; those
  between were not tried and are treated as the old ones.) p7zip takes it;
* with p7zip one with a `*` or `?`: it fails when another file there fits that as a pattern;
* with 7-Zip for Windows one that it would write under another name: control characters, `"*<>?|:`, a part with
  a dot or a blank at its end, `aux`, `con`, `nul`, `prn`, `com0` to `com9`, `lpt0` to `lpt9` with any extension.

With a zip's own directory it goes by what `unzip` can be asked for: no control character, no `\`, on Windows none
of `"*?<>|:` and nothing beyond U+FFFF, and beyond ASCII only UTF-8 in a zip made on Unix.

**Times.** tar, 7z, new rars and some zips have exact times. An old rar and most zips have the time
of the clock where they were made, without a word about the zone: it is taken for one of the zone
here (`TZ`, when it is exported), with the summer time of that day. The hour that a clock shows
twice in autumn is the first one.

## A zip with something in front

A self-extracting zip is one for `kindOf` when the file begins as a program of Windows or of Unix
or as a script (`#!`), and a zip's end is at its end. A 7z or rar behind a program is not known.

7-Zip does not read a zip behind a script when the file is called `.zip` (seen with 23.01: `Cannot open the file as [zip]
archive`): `list` is rc 1 then. Under another name (`x.sh`) it does, and without 7-Zip both are listed.

Of two zips one behind the other 7-Zip lists the first; without 7-Zip such a file is refused.

## Foreign data

Names, remarks and numbers of an archive are never run or expanded, and no line that a name or
a remark forges is taken for one of the tool's: such a listing is refused (`the tool listed something
that is not understood`). A zip's own directory is read with every length held against the file.
When a tool fails, or ends early, nothing is listed: rc 1 with the reason, and the arrays stay as
they were.

## What it does not see

* A tar that is cut off between two entries, or in the first 512 bytes of one, looks whole to GNU tar: the entries up to
  there are listed. `testJob` finds it.
* A name in a zip with a NUL byte: 7-Zip shows it up to there, without a flag. (The own directory
  shows `?` and the flag `n`; `deleteJob` looks there.)
* `verify`: a pipe or a device in ADDED is right when NEW has something else that is no file, folder or link. For a tar that is as it should be; the arrays do not
  tell a 7z from it, but there the command of `createJob` refuses such a source.
* A name in a zip that is no UTF-8: p7zip takes its bytes for Latin letters (it shows the byte 255
  as `ÿ`). It is listed, and can be asked for, as p7zip reads it, without a flag.
* In names from 7-Zip for Windows a character U+F001 to U+F07F stands for the one 61440 lower, also
  when the archive really has U+F0xx.
* 7-Zip for Windows shows a CR at the end of a name not at all, and a later one (26.06) each CR as `_`: such an
  entry has no flag, and the comparison finds that it is missing.
* A link's target in a zip, a 7z and an old rar: `_link` and `_ld` are empty.
* An entry below a link or a file (flag `u`) is in the arrays, but `folder` never leads to it:
  what it is in is no folder. An absolute name is below the folder `/`, one with `..` below `..`.
* An entry whose name is empty or only `.` is left out.
* That `l/x` is below the link `L` is seen for the letters A to Z only: not for others (`é`, `É`), and not for the short
  name that Windows gives a file beside its own (`LONGLI~1` for `longlinkname`). Such an entry has no `u`. What the tools
  then do was tried with unzip on Windows: nothing outside of DIR changes.
* An archive whose own name has a `*` or `?` may be refused by 7-Zip, or its entries get the flag `n`,
  because of other files beside it that the name fits as a pattern.
* `kindOf` wants a tar for a compressed file with a name that says tar: a plain compressed file
  named `x.tar.gz` is one for it, and `list` then fails.
* Local times after 2039 have the offset of the end of 2039. A change of the clock that lasts less than
  30 days is not seen. p7zip before 16 does not say which times
  of a zip are exact: with it they can be wrong by the hour of the summer time.
  7-Zip 21.07 and p7zip 16 and 17 only say that there is a field of Unix times (`UT`): in the rare zip
  where that has no time of the last change, a local time is taken for an exact one.
* Two names that the file system takes for one (`CASE`, `case`) are not told apart by `pick`; `manifest` marks them.
  For letters beyond ASCII (`É`, `é`) and short names nothing does: when the two have one size, an item can hold what is
  the other one's and look complete.
  On Windows and macOS a name that is no UTF-8 is written under a like one, or not at all.
* ttreecmp takes two links in one folder that both lead to nothing for one: as two items of one SEL they are not
  complete (`alias`); inside a folder they are.
* So are a hard link and its first name as two items of one SEL: they are one file, and ttreecmp says `alias` of both.
* A `tar` that is ended from outside and yet reports status 0 (seen of bash on the Windows runtimes
  under heavy load, not of tar) would leave a shorter listing that looks whole.

## Speed

The output of the tool is parsed by one `awk`; `listRead` takes the arrays in as a whole, without a
command per entry. The first zip or rar in a time zone costs some thousand calls of bash's `printf`,
for the changes of its clock; they are kept for the next one.

`deleteJob`'s command calls `dd` once or twice for each run of entries that stay. Few or many entries side by side cost next to nothing;
scattered ones cost a process each. Out of 10 000 entries, 1 000 of them scattered: Linux 0.5 to 2.7 s, FreeBSD 1.4 s, macOS 2.9 s, on
Windows about 20 s (125 of them 3 to 4 s, one 0.6 s). `addJob` copies the same way; with nothing replaced it is one run.

## Contract

This unit follows the [kcl contract](../README.md#1-the-kcl-contract): a direct call prints
nothing and answers in `RESULT`, inside `$( )` the value is printed once; `set -eu` clean; the
caller's options, locale, IFS and traps neither change the result nor are changed. `kindOf` and
`list` start processes, `listJob`, `extractJob`, `testJob`, `createJob`, `deleteJob`, `addJob`, `renameJob` and `renamed` to look at the file and for the tools; `listRead`,
`folder`, `pick`, `manifest` and `verify` do not. The awk is any awk.

## Tests

`bash kcl/tarchive/tests/tests.sh`

| file | what |
|---|---|
| 001_Contract | loads under `set -eu`, no fv.* unit; silence and `RESULT`; malformed calls; the caller's shell; no names left |
| 002_KindOf | the kinds, by name and by content; the reasons |
| 003_Can | what can be done, the reasons and the packages |
| 004_Read | the format of a parsed listing, whole, cut off, forged |
| 005_Tar, 006_Folder, 007_Job | tars of all sorts; folders; the two halves |
| 008_Zip, 009_ZipDamage | a zip's own directory; bytes changed at random (`TAR_SEED`: another row of them) |
| 010_SevenZip | the 7-Zip that is here: the same zip through both drivers, 7z, rar |
| 011_Fake7z | which program is taken; the calls; forged lines, p7zip |
| 012_Zones | local times in several zones, over the changes of the clock |
| 013_EachAwk | the awk texts for a zip and for the output of 7-Zip with each awk that is here (for tar: 007) |
| 014_Pick | `pick` and `manifest` on written arrays: each letter, hard links, names of signs |
| 015_Extract | a tar listed, a part of it unpacked and compared, in each compression; links, modes, the words |
| 016_Hostile | names and links that lead out, entries twice, names that fold, archives that have less than they say |
| 017_Test | whole, cut-off and damaged tars, plain and compressed; what tar says |
| 018_ExtractZip | a zip through 7-Zip and through unzip, the same checks: names, folders, links, modes, hostile and lying ones |
| 019_SevenZipOut | the call of 7-Zip; a solid 7z, a rar, encrypted ones; `testJob` of a zip, 7z and rar |
| 020_Unzip | the call of unzip, Info-ZIP's and FreeBSD's; an archive with `*?[\` in its own name; a listing of 7-Zip |
| 021_Create | a tree of odd names packed in each compression, tested, listed, verified, unpacked; links; what cannot be read; the statuses, by false programs; refusals |
| 022_Verify | `verify` on written arrays: each difference, what goes, what is added |
| 023_Delete | tars byte by byte: what stays has the same bytes; all kinds of headers, names, hard links |
| 024_DeleteWhole | each compression; what is cut off, damaged or not understood; the statuses, by false programs; refusals |
| 025_Add | what stays has the same bytes, what is new comes behind it; folders of all names; what gives way |
| 026_AddMore | global headers; links; each compression, and unpacked again |
| 027_AddWhole | the statuses, by false programs; what has changed since the manifest was read; refusals; the words |
| 030_SevenNew | `createJob` for a zip and 7z, by a script in the place of 7-Zip: the words, refused names, the look at the sources, statuses |
| 031_SevenCut | `deleteJob` for them, the same way: the copy, what 7-Zip is asked for, refusals, the directory of a zip |
| 032_SevenWhole | both with the 7-Zip that is here: what is packed against its manifest, a 7z, encrypted ones, links, statuses that lie |
| 033_SevenAdd, 034_SevenAddNo | `addJob` for them, by such a script: the calls and their lists, folders on both sides; refusals, the status of each step |
| 035_SevenAddWhole | the same with the 7-Zip that is here: what stays, byte by byte, folders on both sides, unpacked again |
| 036_SevenName | `renameJob`, the same way: the words, refusals, names in other letters |
| 037_SevenNameWhole, 038_SevenNameTimes | the same with the 7-Zip that is here: names, folders, what stays byte by byte; times of DOS, Unix and NTFS in two zones |
| 039_SevenStays | `deleteJob` for a zip with it: what stays, byte by byte, names, an empty result |
| 040_SevenNameMore | a swap, names that are none for a file, a 7z, with it |
| 041_SevenNamed | `renamed` on written arrays: the listing, the times by version and zone; what `verify` takes then |
| 042_SevenAddMore | `addJob` with the 7-Zip that is here: a 7z, links, a folder in other letters than on the disk |
| 043_SevenLetters | changing a zip with it where the disk has the names of the archive in other letters; `conin$` |
| 044_SevenTwice | the same of a zip that has names twice, and a 7-Zip that leaves an old one |
| 045_SevenLinks | links into a zip and a 7z: a junction is refused, an old one stays, others come out with their target |

`TARCHIVE_FILE=FILE` runs them on another copy of the unit. The archives are written byte by byte;
what needs a program that is missing says `SKIP`.
