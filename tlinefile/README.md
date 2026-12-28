# kcl/tlinefile — a line of a small file, and a file replaced safely

A kklass **static** class without a screen: the encoding that lets any text stand
in one line of a file, and a write that replaces a file as a whole or leaves it
as it was. A kcl unit of its own (no FPC class);
[fv.bookmarks](../fv.bookmarks/README.md) keeps its list with it.

```bash
source /path/to/kbool/kbool.sh
kk.uses tlinefile

tlinefile.encode $'a\tb'                 # RESULT=a%09b
tlinefile.decode 'a%09b'                 # RESULT=a<TAB>b
tlinefile.replace "$file" $'one\ntwo\n'  # rc 0, or rc 1 and $REPLY says why
```

| Member | Does |
|---|---|
| `encode TEXT` | `RESULT` = TEXT as one line may hold it: `%` TAB LF CR as `%25 %09 %0A %0D`, a `#` at the beginning as `%23` |
| `decode TEXT` | `RESULT` = the way back: `%09 %0A %0D %23 %25`; any other `%xx` stays as it is |
| `replace FILE TEXT [FUNC]` | TEXT becomes the content of FILE: rc 0; rc 1: FILE is as it was, `REPLY` = the reason word; rc 2: a malformed call (not two or three arguments, FILE empty, FUNC is no function) |

TEXT is written as it is, nothing is added: a file that is to end in a LF has one
in TEXT. A NUL byte cannot be in a bash variable, so there is none.

## replace

1. A relative FILE is taken from `PWD`; on the Windows runtimes `\` counts as `/`.
2. A symlink stays, the real file behind it is written (40 links at most).
3. The folder is made (mode 700) when it is missing and FILE is no link.
4. A new file `.tlinefile.tmp.PID.RANDOM` is made beside the real one, mode 600,
   never over one that is there; `cp -p` gives it the mode of the old file; the
   text is written, read back and compared.
5. FUNC, when given, is called without arguments, in this shell, right before the
   rename: the caller's last look at the old file. Its rc other than 0 stops the
   write.
6. `mv -f` puts the new file in the place of the old one.

On every failure the new file is removed and the old one is as it was.

| `REPLY` | why |
|---|---|
| `notfile` | FILE ends in `/`, is there and is no regular file, or its links do not end |
| `readonly` | the file is not writable, or, as root, not root's (the file, or the nearest folder that is there) |
| `folder` | the folder cannot be made or written |
| `write` | the new file could not be made, written, read back or renamed |
| `check` | FUNC said no |

**FUNC** sees its caller's variables; every name of the unit's own has the prefix
`__tlf_` (`REPLY` excepted, which FUNC may use). It runs in the caller's locale with
`-a -e -u -f -C -E -T` and `nocasematch` off, and what it changes of the `set`
options does not outlive the call.

From inside a method of an instance, a static member hides the instance's fields
from what it calls, as every kklass static call does: a FUNC that reads fields
needs the plain function `tlinefile._replace` below.

## For other kcl units

Plain functions without the dispatcher. They answer in `REPLY`, leave `RESULT`
alone and expect what the public members set up for themselves: no `nocasematch`,
none of `-a -e -u -f -C -E -T`; `_enc` and `_dec` the C locale (or a readonly `LC_ALL`
as it is). A caller of `_replace` that sets `LC_ALL` exports it: on the Windows
runtimes a file's name depends on the locale, and `cp` and `mv` have to mean the
same file by it as bash.

| Function | |
|---|---|
| `tlinefile._enc TEXT` | `REPLY` = the encoded text |
| `tlinefile._dec TEXT` | `REPLY` = the decoded text |
| `tlinefile._replace FILE TEXT [FUNC]` | as `replace`: rc, `REPLY` = the reason word, `''` with rc 0 |

## Contract

This unit follows the [kcl contract](../README.md#1-the-kcl-contract): `encode`
and `decode` answer in `RESULT`, a direct call prints nothing; a malformed call
is rc 2 and `RESULT=''`; `set -eu` clean; the caller's options, locale, IFS and
umask neither change the result nor are changed. `encode` and `decode` start no
process; `replace` does.

**Known limitation** (of kklass's static call, so of every static unit): with
digits in `IFS`, also when FUNC leaves them there, a member that succeeded can answer
rc 2 and print a line on stderr. The plain functions do not.

## Limits

* No lock: of two writes in the same instant one can be lost. FUNC narrows the
  time in which another writer goes unseen, it does not close it.
* A hard link is cut: the other name keeps the old content.
* A file that you can write but do not own is yours after a write, when the
  system does not let you give it back.
* A process that is killed in the middle of a write can leave the
  `.tlinefile.tmp.` file behind.
* The disk is not told to flush (no fsync): after a power cut the last write can
  be missing.
* On Windows the rights of the folder show through: a new file is not always 600.
  With Git-bash a write loses rights given to the file itself (its ACL) and the
  Hidden attribute.
* The text is held in memory twice while it is checked: meant for small files.

## Tests

`bash kcl/tlinefile/tests/tests.sh`

| file | what |
|---|---|
| 001_Contract | loads under `set -eu`, no fv.* unit; silence and `RESULT`; malformed calls; the caller's shell and locale; no names left |
| 002_Encode | there and back, also under nocasematch and in every locale |
| 003_Replace | new and old files, folders, links, what is no file, readonly and root, FUNC, every write that fails, the new file's name, texts |

Hooks for tests, empty by default and never taken from the environment:
`__TLF_FAILW` (the write fails; `short`: half of it is written), `__TLF_FAILMV`
(the rename fails), `__TLF_ROOT` (`own` / `other`: as root, every file is root's /
is not).
