# kcl/fv.bookmarks — a list of bookmarks and its file

`TBookmarks` keeps a list of bookmarks with submenus and separators, and the file
it lives in. It is made for the file manager [kfm](../fv.fm/README.md) and for other
programs that want a list of places, servers or queries: a bookmark's **value** is
any text, and the class never looks into it, runs it or expands it.

**Status: in progress** ([plan](../docs/dev/fm/bookmarks/PLAN.md)). This stage has the
list and the file. The menu that shows it (`Execute`) comes with a later stage, and
kfm does not use the class yet.

## Quick start

```bash
source /path/to/kbool/kbool.sh
kk.uses fv.bookmarks

TBookmarks.new marks "$HOME/.config/mytool/servers"      # nothing is read yet
marks.Add 'me@host:/srv' 'Host' h || echo "not kept: $(marks.reason)"

marks.Load || [[ $(marks.reason) == missing ]]
marks.Insert 0 sub 'Work' w                              # record 0, and its `end`
marks.Insert 1 item 'Build box' b 'me@build:/'           # inside it
marks.Save || echo "not kept: $(marks.reason)"

marks.List a                                             # RESULT = 4 records
for (( i = 0; i < ${#a[@]}; i += 4 )); do
    printf '%s: title=%s letter=%s value=%s\n' "${a[@]:i:4}"
done
marks.delete
```

## The records

A list is a flat row of records. INDEX is a place in this row, from 0.

| kind | what it is |
|---|---|
| `item` | a bookmark: title, letter, value |
| `sub` | a submenu: title, letter; the records up to its `end` are inside, 8 levels at most |
| `end` | the end of a submenu; it is a record too and counts in INDEX |
| `line` | a separator |

A **letter** is one character or nothing: not a blank, a control character or `~`.

## Members

| member | does |
|---|---|
| `TBookmarks.new B FILE [readonly]` | nothing is read yet. FILE `''`: a list for this session only. A relative FILE is taken from the present folder, once. `readonly`: `Save` always refuses |
| `Load` | the file into memory; what was in memory is gone. When there is no list to be had (`unreadable`, `notfile`, `foreign`, or `missing` after this session has had a list there) memory, `dirty` and all that is known of the file stay as they were. With FILE `''` nothing happens |
| `Save [force]` | memory into the file. Refused with `changed` when the file is not what this session last read or wrote, with `missing` when it held a list and is gone; `force` writes in these two cases. A file that says the same already is not written |
| `Add VALUE TITLE [LETTER [SUB]]` | `Load` (not when `dirty`), an item at the end of the top level, or of the submenu with the INDEX `SUB`, then `Save`. So two sessions that each add keep both. rc 1: the item is in memory and `dirty` is 1; but with `full` or `toolong` for the item itself, and with `changed` and `dirty` 0, nothing was added |
| `Insert INDEX KIND [TITLE [LETTER [VALUE]]]` | a new record before INDEX, or at the end; KIND is `item`, `sub` (with its `end`) or `line` |
| `Change INDEX TITLE LETTER VALUE` | an item, or a sub (VALUE `''`) |
| `Remove INDEX` | a sub goes with all it holds |
| `Move INDEX -1\|1` | one step: over an item or a line; over a `sub` or an `end` line, and so into or out of that submenu. A sub moves with all it holds. The record is then at INDEX - 1 or INDEX + 1 |
| `List ARRAY` | four elements a record: kind, title, letter, value; `RESULT` = the number of records |
| `delete` | frees all; an unsaved change is lost |

`Insert`, `Change`, `Remove` and `Move` change memory only: end with `Save`.

**`Add` with a SUB**: INDEX is that of the list you have seen. When the file has changed
since, `Add` refuses with `changed`, `dirty` is 0 and memory holds the new list: call
`List` and choose the submenu again.

**Answers**: rc 0 done; rc 1 refused or failed, and `reason` says why; rc 2 a malformed
call (no such INDEX, a wrong kind, letter or count). Nothing is printed
(`VERBOSE_KKLASS=debug` shows a line). A refused `Insert`, `Change`, `Remove` or `Move`
changes nothing.

| field | |
|---|---|
| `reason` | one word, set by every member; see below |
| `dirty` | 1: memory holds a change that is not in the file. A `Save` that works clears it |
| `noun` | what a bookmark is called in the menu to come (`place`); `marks.noun = 'server'` |

| `reason` | |
|---|---|
| `none` | done; also after rc 2, and when `Move` has nowhere to go (rc 1) |
| `missing` | no such file, or for `Load` a loop of links; also an empty file where this session had a list. For `Save` only when this session had a list there |
| `changed` | the file is not what this session last read or wrote |
| `readonly` | the flag; a file without write permission; as root, a file (or for a new one a folder) that is not root's |
| `notfile` | a folder, a FIFO, a device, for `Save` a loop of links; also `Save` with FILE `''` |
| `unreadable` | no permission, or the read broke off (another program has locked the file, a bad disk) |
| `foreign` | not a bookmarks file: another first line, or a NUL byte in it |
| `toolong` | a file of more than 4000 lines or with a line over 16384 bytes; also a change that would make such a file |
| `full` | more than 500 records, or more than 8 levels |
| `folder` | the file's folder cannot be made or written |
| `write` | the write failed (no space, the file is in use, ...) |

A file that is `foreign`, `notfile`, `unreadable` or `toolong` is never written, also not with
`force`. Nor does a list of which only a part was read (`toolong`) go over a good one: `Save` says
`changed` when the file is good now, and `Load` takes it.

## The file

```
# kbool bookmarks 1
sub=Projects
letter=p
item=kbool
letter=k
value=/c/projects/kkbot/kbool
end=
line=
item=Temp
letter=t
value=/tmp
```

It is data: never sourced, never evaluated. `%`, TAB, LF, CR and a `#` at the beginning of a
title or value are written `%25 %09 %0A %0D %23`; every other byte is itself. It may be
edited by hand; CR LF line ends and a BOM are read, and gone after the next write. An empty file is
an empty list.

What the class does not know is kept byte for byte:

* `KEY=...` lines right after the first line belong to the file and stay there;
* `KEY=...` lines right after a record's own lines belong to that record;
* comments, blank lines and the rest belong to the next record, or to the end of the file.
  They move with the record and go when it is removed.

An `end=` without a `sub=` is dropped, a missing one is added at the end. A file with more
than 500 records is read and written; only `Insert` and `Add` refuse.

**How it is written**: a new file `.bookmarks.tmp.PID.RANDOM` beside the old one, with its mode and
owner; written, read back and compared; the old file is compared once more; then a rename. On
a failure the new file is removed and the old one is as it was. A symlink stays, the real file
behind it is replaced. A missing folder is made with mode 700 and a new file with 600.

## Limits

* No lock: of two writes in the same instant one can be lost.
* A hard link is cut: the other name keeps the old list.
* A file that you can write but do not own is yours after a write, when the system does not let
  you give it back.
* A file with a NUL byte is `foreign`: bash cannot hold that byte.
* A process that is killed in the middle of a write can leave the `.bookmarks.tmp.` file behind.
* The disk is not told to flush (no fsync): after a power cut the last write can be missing.
* On Windows the rights of the folder show through: a new file is not always 600. With Git-bash a
  write loses rights given to the file itself (its ACL) and the Hidden attribute.

## Contract (kcl README §1)

Locals `__fvb_*`, globals `__FV_BK_*`; `set -eu` clean; the caller's IFS, `nocasematch`,
`failglob`, `noglob`, `noclobber` and locale neither change the result nor are changed. Bytes are
compared in the C locale; under a readonly `LC_ALL` in that one, with the same result. Forks:
only in `Save` and `Add`, when something is written. An instance `B` keeps its records in the
arrays `B_bk_*`; `List` refuses such a name of any instance, `LC_ALL`, and a variable that cannot take texts (associative,
integer, readonly, `-u`, `-l`), with rc 2.

500 records on a Windows laptop: `Load` 0.13 s, `List` 0.01 s, `Save` 0.37 s, `Add` 0.42 s.

## Tests

`bash kcl/fv.bookmarks/tests/tests.sh`

| file | what |
|---|---|
| 001_Contract | loads and works under `set -eu`; silence; no names left; `List` and the array names; forks |
| 002_Records | every member, every refusal, `Move` through two levels and back, the limits, letters, any bytes |
| 003_File | every state of the file, with nothing loaded before and with a good list; reads that break off; round trips; unknown lines; lists made at random |
| 004_Writing | two sessions, also in the middle of a write; writes that fail at each step; folder, mode, readonly, root, links, names |
| 005_CallerState | all of it under 20 states of the caller's shell and locale; the same letters in every locale |

Hooks for tests, empty by default and never taken from the environment: `__FV_BK_FAILW` (the write
fails; `short`: half of it is written), `__FV_BK_FAILMV` (the rename fails), `__FV_BK_ROOT` (`own` /
`other`: as root, every file is root's / is not).
