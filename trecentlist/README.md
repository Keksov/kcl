# kcl/trecentlist — a list of recent things that keeps itself in a file

`TRecentList` is a kklass class without a screen: places, commands, queries. A
program adds a value, asks for the newest ones, and finds them again in its next
session. The file is a log that several processes may append to at the same
time. A kcl unit of its own (no FPC class), on
[tlinefile](../tlinefile/README.md).

```bash
source /path/to/kbool/kbool.sh
kk.uses trecentlist

dir=$(mktemp -d)
TRecentList.new sql "$dir/sql"          # reads nothing, makes nothing
sql.Add 'select * from t'               # one line appended
sql.Add 'select 1' 'the check'          # VALUE [LABEL [EXTRA]]
sql.Add 'select * from t'               # the newest again, once in the list
sql.Count; echo "$RESULT"               # 2
sql.Get 0; echo "$RESULT"               # select * from t
sql.Get 1 label; echo "$RESULT"         # the check
declare -a a
sql.List a; echo "$RESULT ${#a[@]}"     # 2 6   (value label extra, newest first)
sql.Close
sql.delete
rm -r -- "$dir"
```

A record is a **value** (compared byte for byte, one record a value), a **label**
(what a list shows; empty: the value) and an **extra** (whatever goes with it).

| Member | Does | rc |
|---|---|---|
| `TRecentList.new L FILE [readonly]` | FILE is made absolute, `\` counts as `/` on the Windows runtimes; `''`: this session only | 2: a malformed call |
| `L.Add VALUE [LABEL [EXTRA]]` | the record becomes the newest, an older one of the value goes; one line into the file | 0: in the file, or FILE is `''`; 1: in memory only, `reason` says why; 2: VALUE empty, argument count |
| `L.Count` | `RESULT` = the number of records, `Max` at most | 0 |
| `L.Get INDEX [value\|label\|extra]` | 0 is the newest; `value` when none is named; an empty label gives the value | 1, `RESULT=''`: no such record; 2: malformed |
| `L.List ARRAY` | value, label, extra of each record, the newest first; `RESULT` = the number of records | 2: a name that cannot take them |
| `L.Remove VALUE` | gone from memory and from the file | as `Add`; a value that is nowhere: 0, nothing written |
| `L.Clear` | all of it gone, the file keeps its first line only | as `Add` |
| `L.Load` | reads the file (again) | as `Add` |
| `L.Close` | compacts the file when this session has added to it and it is long; the object can be used further | as `Add` |
| `L.delete` | frees the object; the file is not touched | |

`Count`, `Get`, `List`, `Remove` and `Clear` load first when nothing has been
loaded yet. They answer from memory also when that fails, and their rc speaks of
their own question. Nothing is printed, nobody is asked, nothing of the file is
run or expanded.

Fields: `L.Max` — records kept, 50 (not a number from 1 to 9999: 50); set it
**before** the first call that reads the file, for a long file is cut down to
`Max` records of the one who reads it. `L.reason` — set by every member that
touches the file:

| `reason` | why the file is not used, or the last change is not in it |
|---|---|
| `none` | all is well |
| `foreign` | the file is not such a list: its first line is another one. It is never written |
| `unreadable` | the file cannot be read |
| `notfile` | there and no regular file (a FIFO and `/dev/null` are never opened), or FILE ends in `/` |
| `readonly` | asked for at `new`; the file is not writable; as root, the file, or for a new one the nearest folder, is not root's |
| `folder` | the folder cannot be made |
| `write` | the append, or the replacement of the file, failed |
| `toolong` | this record is too long for the file; it is in memory |

`foreign`, `unreadable` and `notfile` stay as they were found until the next
`Load`; the others are tried anew each time.

## The file

```
# kbool recent list 1

VALUE<TAB>LABEL<TAB>EXTRA

VALUE<TAB><TAB>
```

* The first line, then for each record a LF, the record, a LF. So a line that a
  full disk has cut stays a line of its own, and the empty lines mean nothing.
* Fields are encoded by `tlinefile`: `%` TAB LF CR as `%25 %09 %0A %0D`, a `#`
  at the beginning as `%23`. A label equal to the value is written empty. Always
  two TABs. The last record of a value counts.
* A record with both its LFs has at most **900 bytes**, encoded, counted in bytes
  in every locale: longer ones are not written in one piece, and two processes
  would mix them. A longer record is written without its extra, then without its
  label too; still longer, it is not written (rc 1, `toolong`). Memory keeps the
  whole record.
* One `printf >> FILE` a record, never `>`. No process is started, but for the
  one that makes a missing file (mode 600) and its folder (mode 700).

**Reading.** A BOM before the first line and CRs at the end of a line are
dropped. Skipped: an empty line, one that begins with `#`, one with fewer than
two TABs (cut in its value or label), one with an empty value. More than two
TABs: the rest belongs to the extra. The newest `Max` different values are taken.

**Whose file it is**, by its first line: ours when it is `# kbool recent list 1`,
or a beginning of that, at least `# kbool r`. An empty file is ours. Anything
else is `foreign` and stays byte for byte as it is. The first line is looked at
before **every** append, so a file that another program has put there while the
session ran is not written either.

**Memory and file.** `Load` gives what the file holds, with this session's `Add`s
on top: they are the newest ones, whatever other sessions wrote, and one that
never reached the file is not lost before the end.

**Compacting**: at `Load` and at `Close` when the file has more than 4 × `Max`
records, and at every `Remove` and `Clear` that changes the file. The file is
read, the newest `Max` of the file (not of memory: another session may have
removed something) are written to a new file that takes its place
(`tlinefile._replace`). Just before that the file is read once more: changed in
the meantime, the whole step begins again, five times at most (`write`). Comments
and cut lines do not survive it. A failed compaction at `Load` or `Close` loses
nothing; `Load` does not report it.

## Limits

* No lock. A record that another process appends between the last look at the
  file and the rename of a compaction is lost. A value that another process
  removes in that instant comes back, and a foreign file put in the place of the
  list is overwritten.
* All users of a file should set the same `Max`. A compaction (a `Remove`, or a
  `Load` or `Close` that finds the file long) keeps the `Max` records of the
  session that does it, whatever the others have.
* A record of more than 900 bytes is not kept whole in the file (see above).
* A line that a full disk has cut inside its extra looks whole: the record comes
  back with a short extra.
* A line of more than 64 KB in the file is no record: it is passed over, and gone
  after the next compaction.
* A NUL byte cannot be in a bash variable: NUL bytes in the file are dropped as
  it is read.
* The unit works in the C locale. On the Windows runtimes with a `LANG` that is
  not UTF-8, a FILE with characters outside ASCII names, for the unit, another
  file than for the script that calls it.
* Bash 5.1 and 5.2 on musl (Alpine) under a readonly UTF-8 `LC_ALL`: a value, label
  or extra with a broken character right before a backslash is read wrong (a fault
  of `${x%%...}` in that bash).
* A trap of the caller's that assigns `REPLY` (on `CHLD`, `DEBUG`) and fires in
  the instant between an encoding and its use can change what is stored.
* A hard link is cut by a compaction; a symlink stays, the real file behind it is
  written.
* A process killed in a compaction can leave a `.tlinefile.tmp.` file behind.
* The disk is not told to flush: after a power cut the last record can be
  missing.
* On Windows the rights of the folder show through: a new file is not always 600.
* Meant for lists of some thousand records: `Add` looks through the list in
  memory, and a `List` copies it.

## Contract

This unit follows the [kcl contract](../README.md#1-the-kcl-contract): `Count`,
`Get` and `List` answer in `RESULT`, a direct call prints nothing; a malformed
call is rc 2; `set -eu` clean; the caller's options, locale, IFS, traps and umask
neither change the result nor are changed. Under a readonly `LC_ALL` the unit
works in that locale; bytes are still counted as bytes, but reading takes
a subshell and longer (400 KB: 2.5 s on Windows, not 0.1 s).

## Tests

`bash kcl/trecentlist/tests/tests.sh`

| file | what |
|---|---|
| 001_Contract | loads under `set -eu`, no fv.* unit; silence and `RESULT`; malformed calls; no names left; two instances; what forks |
| 002_List | order, one record a value, `Max`, labels and extras, `Get`, `List` and array names, this session only, values of every kind |
| 003_File | the bytes, a second session, the reading, whose file it is, 900 bytes, a file changed while the session runs, compaction, mode and name |
| 004_Failures | every word of `reason`, foreign files, writes that fail, readonly and root, what is no file, links |
| 005_TwoSessions | two processes appending, both making the file, an append while another compacts, a removed value |
| 006_CallerState | shell options, IFS, traps and locales of the caller |

For the tests, the hooks of `tlinefile` (`__TLF_FAILW`, `__TLF_FAILMV`,
`__TLF_ROOT`) work here too.
