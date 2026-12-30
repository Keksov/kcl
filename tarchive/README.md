# kcl/tarchive — what is in an archive

A kklass **static** class without a screen: the kind of an archive, whether something can be
done with it here, and its entries as arrays: zip, 7z, rar, tar and the compressed tars. The
work is done by the programs that are there: GNU tar, 7-Zip; a zip is listed without any.
A kcl unit of its own (no FPC class). So far it **reads**: unpacking and changing come later.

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

An entry that is there twice is listed once, the last one. In a zip, a 7z and a rar two entries whose
names in the archive differ can be shown under one name (`./a` and `a`; a line feed and `_`): the last
one is listed, with the flag `n`, for it is not known which of them the tool would take.

An archive is refused (`its names are too long or too many to be listed`) when a name or a link's
target has more than 4096 bytes, all names together more than 64 MiB (each folder in them counts as a
name), or when there are more than 1 000 000 entries: a small file can hold more than the memory does.

## Who does it

One driver per program; the first one of a kind that can do the action does it.

| kind | drivers |
|---|---|
| tar, `tar.*` | GNU tar (found by kkore's `ktool`, `KCL_GNU_TAR`) and the program of the compression |
| zip | 7-Zip; without it the zip's own directory, read with `tail`, `od` and `awk`: always possible |
| 7z, rar | 7-Zip (some packages of it have no rar in them) |

**7-Zip** is `7zz`, `7z` or `7za` in an absolute folder of `PATH`, on Windows last the one of its
setup. `KCL_7Z` names another one (a path, or a name in `PATH`), and then only that is tried. `7zr` is not enough: it knows no
zip. Checked are 7-Zip 21.07 and later, and p7zip 15 to 17; with an older 7-Zip for Windows a remark
could forge an entry. **unzip** (`KCL_UNZIP`) will unpack where there is no 7-Zip; it never
lists.

The flag `n` with 7-Zip: a name with a line feed (it is shown as `_`; p7zip shows it as it is), or
one that is no UTF-8, or has U+FFFD in it (what 7-Zip shows for half a pair, on macOS; a true one has
the flag too). With a zip's own
directory it goes by what `unzip` can be asked for: no control character, no `\`, on Windows none
of `"*?<>|:`, and beyond ASCII only UTF-8 in a zip made on Unix.

**Times.** tar, 7z, new rars and some zips have exact times. An old rar and most zips have the time
of the clock where they were made, without a word about the zone: it is taken for one of the zone
here (`TZ`, when it is exported), with the summer time of that day. The hour that a clock shows
twice in autumn is the first one.

## A zip with something in front

A self-extracting zip is one for `kindOf` when the file begins as a program of Windows or of Unix
or as a script (`#!`), and a zip's end is at its end. A 7z or rar behind a program is not known.

Of two zips one behind the other 7-Zip lists the first; without 7-Zip such a file is refused.

## Foreign data

Names, remarks and numbers of an archive are never run or expanded, and no line that a name or
a remark forges is taken for one of the tool's: such a listing is refused (`the tool listed something
that is not understood`). A zip's own directory is read with every length held against the file.
When a tool fails, or ends early, nothing is listed: rc 1 with the reason, and the arrays stay as
they were.

## What it does not see

* A tar that is cut off exactly between two entries looks whole to GNU tar: the entries up to
  there are listed.
* A name in a zip with a NUL byte: 7-Zip shows it up to there, without a flag. (The own directory
  shows `?` and the flag `n`.)
* A name in a zip that is no UTF-8: p7zip takes its bytes for Latin letters (it shows the byte 255
  as `ÿ`). It is listed, and can be asked for, as p7zip reads it, without a flag.
* In names from 7-Zip for Windows a character U+F001 to U+F07F stands for the one 61440 lower, also
  when the archive really has U+F0xx.
* A link's target in a zip, a 7z and an old rar: `_link` and `_ld` are empty.
* An entry below a link or a file (flag `u`) is in the arrays, but `folder` never leads to it:
  what it is in is no folder. An absolute name is below the folder `/`, one with `..` below `..`.
* An entry whose name is empty or only `.` is left out.
* That `l/x` is below the link `L` is seen for the letters A to Z only, not for others (`é`, `É`).
* An archive whose own name has a `*` or `?` may be refused by 7-Zip, or its entries get the flag `n`,
  because of other files beside it that the name fits as a pattern.
* `kindOf` wants a tar for a compressed file with a name that says tar: a plain compressed file
  named `x.tar.gz` is one for it, and `list` then fails.
* Local times after 2039 have the offset of the end of 2039. A change of the clock that lasts less than
  30 days is not seen. p7zip before 16 does not say which times
  of a zip are exact: with it they can be wrong by the hour of the summer time.
  7-Zip 21.07 and p7zip 16 and 17 only say that there is a field of Unix times (`UT`): in the rare zip
  where that has no time of the last change, a local time is taken for an exact one.
* A `tar` that is ended from outside and yet reports status 0 (seen of bash on the Windows runtimes
  under heavy load, not of tar) would leave a shorter listing that looks whole.

## Speed

The output of the tool is parsed by one `awk`; `listRead` takes the arrays in as a whole, without a
command per entry. The first zip or rar in a time zone costs some thousand calls of bash's `printf`,
for the changes of its clock; they are kept for the next one.

## Contract

This unit follows the [kcl contract](../README.md#1-the-kcl-contract): a direct call prints
nothing and answers in `RESULT`, inside `$( )` the value is printed once; `set -eu` clean; the
caller's options, locale, IFS and traps neither change the result nor are changed. `kindOf` and
`list` start processes; `listRead` and `folder` do not. The awk is any awk.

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

`TARCHIVE_FILE=FILE` runs them on another copy of the unit. The archives are written byte by byte;
what needs a program that is missing says `SKIP`.
