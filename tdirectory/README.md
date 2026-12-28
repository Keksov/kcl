# kcl/tdirectory — TDirectory for bash

A bash port of Free Pascal's `TDirectory` / .NET `System.IO.Directory` as a
kklass **static** class: no per-instance state, every member reached as
`tdirectory.<member>`.

```bash
source /path/to/kbool/kbool.sh
kk.uses tdirectory

tdirectory.createDirectory /tmp/work/sub
tdirectory.getFiles /tmp/work                 # RESULT = newline-joined paths
declare -a files
tdirectory.getFiles /tmp/work '*.txt' AllDirectories files   # RESULT = count
if tdirectory.isEmpty /tmp/work; then ... fi  # predicates answer with rc
tdirectory.copy /tmp/work /tmp/backup         # existing dest -> CONTENTS merge
tdirectory.setLastWriteTimeUtc /tmp/work "2024-01-01 12:00:00"
tdirectory.delete /tmp/work                   # on a symlink: only the link
```

The unit sources [`tpath`](../tpath/README.md), which carries the path parsers
(both separators, decision D5), the return helper and the shared timestamp and
attribute helpers it uses together with [`tfile`](../tfile/README.md).

## Contract

This unit follows the [kcl contract](../README.md#1-the-kcl-contract):

- **Values come back in `RESULT`.** A direct call prints nothing;
  `$(tdirectory.x)` prints the value exactly once but forks.
- **Predicates answer with `rc`** (default R8) *and* leave `true`/`false` in
  `RESULT`: `exists`, `isEmpty`, `isRelativePath`. Under `set -e` call them
  from an `if`, a `&&`/`||` or a `!`.
- **Errors are `rc 1` + `RESULT=''`** and print **nothing** — the old bodies
  wrote `Error: …` to stderr on every miss; a diagnostic now appears only under
  `VERBOSE_KKLASS=debug`. A bad output-array name is **`rc 2`**.
- **`set -eu` clean**, loadable and re-loadable.
- **`--` before every user path**, and `setCurrentDirectory -` means the
  DIRECTORY named `-` (bash's `cd` reads a lone `-` as `$OLDPWD` even after
  `--`, so the member spells it `./-`).
- **No forks**: the listings and `isEmpty` are glob loops, `getLogicalDrives`
  reads a load-time constant. `cp`, `mv`, `rm`, `rmdir`, `mkdir`, `stat`,
  `touch` and `chmod` are external tools, once per call.
- **UTF-8**: the unit exports `LC_CTYPE=C.UTF-8` when `LC_ALL`, `LC_CTYPE` and
  `LANG` are all empty.

Members are `static proc` rather than `static func` for the reason documented
in [tpath's README](../tpath/README.md#members-are-static-proc-not-static-func).

`setCurrentDirectory` really does `cd` in the **caller's** shell: the thin
static dispatcher does not run the body in a subshell.

## Listings

```
getFiles DIR [PATTERN] [TopDirectoryOnly|AllDirectories] [OUTARRAY]
getDirectories  … same shape
getFileSystemEntries … same shape
```

* **Dot-entries are included** (FPC/.NET parity, default R13) — and `isEmpty`
  and the non-recursive `delete` agree with them.
* **Recursion does not descend into a directory symlink**, so a link that
  points back up its own tree cannot produce a cycle.
* **`OUTARRAY` is the newline-safe form**: the array is filled one entry per
  element and `RESULT` is the COUNT. Without it the entries come back
  newline-joined in `RESULT`, which is ambiguous for a name that contains a
  newline. Call the array form **directly** — `$( )` throws the fill away. The
  name is validated (kcl/README.md §1.7): reserved or malformed → rc 2.
* Ordering is the shell's glob order in the **ambient** locale (the test
  runners pin `LC_ALL=C.UTF-8`, i.e. codepoint order). The unit no longer
  forces `LC_COLLATE=en_US.UTF-8` behind the caller's back.
* A caller's `failglob` cannot break a listing, and `dotglob`/`failglob`/
  `extglob` are restored exactly as they were found.

### Entries with their details: `getEntriesInfo` (a kcl extension)

```
getEntriesInfo DIR PREFIX [PATTERN]
```

One directory, not recursive, with the details of every entry in five
parallel arrays named after `PREFIX`; `RESULT` is the count:

| Array | Holds |
|---|---|
| `PREFIX_name` | the entry name, without the directory |
| `PREFIX_kind` | `f` regular file, `d` directory, `l` symlink, `o` other (FIFO, socket, device) |
| `PREFIX_size` | bytes |
| `PREFIX_mtime` | the write time in epoch seconds |
| `PREFIX_mode` | the permission bits in octal: `644`, `755`, `4755` |

```bash
tdirectory.getEntriesInfo /var/log e
for (( i = 0; i < RESULT; i++ )); do
    printf -v when '%(%Y-%m-%d %H:%M)T' "${e_mtime[i]}"   # no fork
    printf '%s %8d %s %s\n' "${e_kind[i]}" "${e_size[i]}" "$when" "${e_name[i]}"
done
```

* **One `stat` call for a directory of a few thousand entries**, run in the
  directory with the bare names (one call per 64 Ki name characters; 1 Mi
  on the Windows runtimes, which pass long argument lists and where a fork
  costs most), and the answer taken whole, by array-wide expansions: no
  command per entry — with more than two different modes in it (`/etc`,
  `/dev`), a look-up of each entry's mode. An answer that is not plain (a
  missing line, a field that is no number …) or has fewer than 64 lines goes
  through one loop over its fields, which decides entry by entry; the arrays
  are the same either way. Stage 0 of kfm measured one call and that loop on CI:
  **3–4.5× faster** than the per-entry parser they replaced on Linux,
  **2.4–3.3×** on macOS, FreeBSD and Windows
  ([STAGE0.md](../docs/dev/fm/STAGE0.md), 0-1). An empty directory costs no
  call.
* The `stat` run is the one the old body ran: found through the caller's
  `PATH` **from the caller's directory**, resolved before the `cd`, so a
  `PATH` with an empty or `.` entry never runs a `stat` that sits in `DIR`.
  With hashing off (`set +h`) the names go to `stat` as `DIR/NAME` paths,
  without the `cd` (slower, the same arrays).
* **Name order** is the glob's, in the caller's locale; on bash 5.3 also by
  `GLOBSORT`. Measured on 5.3.15 and 5.3.9, `GLOBSORT` acts like this:
  * an exported `GLOBSORT=mtime` that bash imports at start-up sorts
    nothing **until the shell first assigns the variable**;
  * any assignment switches it on, the restore of a function's `local
    GLOBSORT=` on return included. So the obvious wrapper is **wrong**: its
    own call lists in name order, but on return the caller's imported
    `mtime` comes back *active*, and every later glob of the program sorts
    by time;
  * a global `GLOBSORT=` (or `unset GLOBSORT`) is name order from then on,
    and a later `local GLOBSORT=` changes nothing.

  For byte order whatever the caller has set, the program sets `GLOBSORT`
  once at the top level, and a wrapper pins only the collation (dynamic
  scope carries `LC_ALL` into the unit):

  ```bash
  # once, at the top of the program (5.3: name order; 5.1/5.2: a plain variable)
  [[ ${GLOBSORT[@]@a} == *r* ]] || GLOBSORT=
  lsBytes() {
      [[ ${LC_ALL[@]@a} == *r* ]] || local LC_ALL=C   # kcl/README.md §1.6
      tdirectory.getEntriesInfo "$1" e
  }
  ```

  Under a readonly `LC_ALL` the guard keeps the caller's locale (a readonly
  `C` is byte order already). The unit makes no `LC_ALL` assignment of its
  own, so a caller's `local LC_ALL=C` or readonly `LC_ALL` cannot break it.
* Under **`set -f`** (noglob) the glob does not run, as before stage 1: the
  listing holds at most an entry literally named `*`. Turn `set -f` off
  around the call.
* The details are the entry's **own**, as `ls -l` shows them: a symlink is
  kind `l` with the size of the link text; `[[ -d DIR/NAME ]]` tells a link to
  a directory without a fork.
* **Every entry** is listed, a broken link, a FIFO or a socket too, which
  `getFileSystemEntries` leaves out. Dot-entries are included, `.` and `..`
  are not. The order is that of `getFileSystemEntries`.
* `PATTERN` filters by name, as in the other listings (`extglob` on).
* An entry that disappears between the directory read and the `stat` is
  dropped; the rest stay aligned. It costs one more call for its slice, however
  many are gone (with a newline in one of the slice's names: ~2·log2(n) calls).
* An entry that is there but got no answer (its call was ended or could not
  run) **stays**, with its kind and empty details.
* **Windows, long names:** Windows allows 255 characters in a name, Cygwin, MSYS2 and Git-bash 255
  bytes of UTF-8 (127 Cyrillic letters). An entry with a longer name is listed under the first 255
  bytes, with its kind (from `ls`, which opens nothing) and empty details, a folder too. Nothing can
  be opened by that name, and two entries may have the same one. `entriesSizes` tells the size and
  the time of such files, `entriesFull` the whole names, for Windows' own programs.
* On Windows (Git-bash, MSYS2, Cygwin) the names go to `find -files0-from -`
  (GNU find 4.9 or later), not on a command line: Microsoft Defender took a
  `stat` with some hundred names of `C:/Windows/System32` for an attack, ended it
  and reported a trojan. An older find: `stat`, as elsewhere.
* An empty `DIR` or a missing one is rc 1; a `PREFIX` whose array names are
  reserved or malformed is rc 2 (kcl/README.md §1.7). Call it **directly**:
  `$( )` throws the arrays away.

### Whole trees counted: `getStatistics` (a kcl extension)

```
getStatistics PREFIX PATH...
```

Everything at and below the paths (files or directories), added up in the caller's variables;
`RESULT` is `PREFIX_size`:

| Variable | Holds |
|---|---|
| `PREFIX_files` | regular files |
| `PREFIX_dirs` | directories, a `PATH` that is one included |
| `PREFIX_others` | symlinks (never followed), FIFOs, sockets, devices |
| `PREFIX_size` | the bytes of the regular files |
| `PREFIX_disk` | the bytes all entries take on the disk; `''` = not known (only on Windows, below) |
| `PREFIX_partial` | `1`: a part could not be read and is not in the sums; else `0` |

```bash
if tdirectory.getStatistics s ~/projects /etc/hosts; then
    echo "$s_files files, $s_dirs folders, $s_size bytes"
    if (( s_partial )); then echo 'some of it could not be read'; fi
fi
```

* rc 1: no path, an empty one, nothing there to count, or no `find` / `awk` / `sh`. One path of
  several that is not there is not an error: the rest is counted and `PREFIX_partial` is 1. rc 2: a
  bad `PREFIX`. Call it **directly**: `$( )` keeps only the bytes.
* A file with several hard links is counted at each of them (as `du -l` does), and so is an entry
  that two of the paths both hold.
* **One pipeline** (`sh`, `find`, `awk`) counts all the paths. A walk with `getEntriesInfo` takes a
  `stat` fork per directory: a tree of 1624 directories and 8635 files took it more than 60 s on
  Git-bash, and `getStatistics` about 1 s.
* No GNU `find` is needed: where `find` has no `-printf`, `stat` (GNU, busybox or BSD) runs through
  its `-exec`; on macOS and FreeBSD `find -ls` answers, which also counts what lies deeper than their
  limit of 1024 bytes for a path. busybox (Alpine): what lies deeper than 4096 bytes is not counted
  and `PREFIX_partial` is 1. Windows' own `find.exe` is passed over, wherever `System32` stands on `PATH`. No name
  is in the pipeline's output, so no name can break it.
* **Windows, files nobody has opened lately:** `find` opens a file for its size, and a virus scanner
  then reads the file: 1415 files took more than a minute. With `TDIRECTORY_STATS_WAIT=2` a count
  that `find` has not ended after 2 seconds is made another way: the kinds from a `find` that opens
  no file, the bytes from the directories by Windows' `robocopy /L`, which only lists. The same 1415
  files: 0.2 s. `PREFIX_disk` is `''` then. Not set, or on another system: `find` is waited for.
* **Windows, long names:** Windows allows 255 characters in a name, Cygwin, MSYS2 and Git-bash 255
  bytes of UTF-8 (127 Cyrillic letters, 85 Chinese ones): their tools cannot open a file with a longer
  name, nor a folder and what it holds. When `find` misses a name, the count is made again from the
  directories by `robocopy /L`, with the variable or without: every file, folder and byte is in the
  sums, `PREFIX_disk` is `''`. It needs `gawk` and two temporary files. A `PATH` that ends in such a
  name, cut to 255 bytes as a glob gives it, is looked up in its folder; where several names begin
  with the same 255 bytes and only some of them are asked for, it is not known which are meant:
  they are left out and `PREFIX_partial` is 1. Links inside a folder with such a name are not counted.

A caller that must stay responsive (a progress, a cancel) runs the command itself:

```bash
tdirectory.statisticsBegin s                  # the variables at 0
tdirectory.statisticsCommand cmd "$dir"       # cmd = the command's words
while IFS= read -r line; do                   # its stdout, line by line
    tdirectory.statisticsRead s "$line" || continue
    printf '\r%s entries' "$s_seen"           # a line every 500 entries
done < <("${cmd[@]}" </dev/null)
```

`statisticsRead` adds to the sums, so one `PREFIX` can take the output of several commands;
`PREFIX_answers` counts those that ended (one that was killed gives no sums). rc 1: a line that is
not one of the command's. kfm's Space and Ctrl+L are made of these three.

### Listing in slices: `entriesBegin` / `entriesStat` / `entriesEnd`

```
entriesBegin DIR PREFIX [PATTERN]   # the glob only; RESULT = the count
entriesKinds PREFIX                 # optional: every kind at once, no entry read
entriesSizes PREFIX                 # optional, Windows: every file's size and time, no file read
entriesFull PREFIX                  # optional, Windows: whole names of more than 255 bytes
entriesStat PREFIX FROM COUNT       # the details of entries FROM … FROM+COUNT-1
entriesEnd PREFIX                   # the arrays as getEntriesInfo leaves them
```

The same listing as `getEntriesInfo`, cut so that a caller can stay
responsive between slices (an fv app polls its events there):

```bash
tdirectory.entriesBegin "$dir" P || return; n=$RESULT
for (( f = 0; f < n; f += 2000 )); do
    tdirectory.entriesStat P "$f" 2000 || break    # rc 1: the directory is gone
    # … poll events; on Esc, stop here …
done
tdirectory.entriesEnd P
```

* `entriesBegin` fills `PREFIX_name`, **empties** the four detail arrays (a
  second `entriesBegin` with the same `PREFIX` starts over) and sets
  `PREFIX_dir`: `DIR` without trailing separators (a drive's root `C:/` or
  `C:\` stays `C:/` on the Windows runtimes, as `getEntriesInfo` lists it
  too), a relative `DIR` made
  absolute with `$PWD`, so a `cd` before `entriesStat` changes nothing. This
  scalar is the state between the calls; it lives where the arrays live, so
  a caller that declares the five arrays and `PREFIX_dir` `local` keeps the
  whole listing local.
* `entriesKinds` fills `PREFIX_kind` for all names from the directory itself
  (one `find`, no entry is read) and makes the other three arrays `''`, for a
  caller that shows the names first and asks for details later. On Windows the
  first `stat` of a file since the start of the system costs 2 to 7 ms (the
  virus scanner reads it): 5 000 files took 34 s, their kinds 0.1 s. rc 1, and
  nothing changed, where `find` has no `-printf` (macOS, the BSDs, busybox).
* `entriesSizes`, after `entriesKinds`, fills `PREFIX_size` and `PREFIX_mtime` of all files (kind `f`)
  from the directory itself, on the Windows runtimes: Windows' `robocopy /L` lists them (nothing is
  copied) and no file is opened, so the virus scanner has nothing to read. 9 906 files: about 1.5 s,
  in a folder nobody has opened lately too. `RESULT` = the files told; one that is not keeps `''`, and
  so do folders, links and all modes: `entriesStat` has them. A directory may tell an old size of a
  file that is open for writing or has several hard links. The list goes through a temporary file. rc
  1, and nothing changed, on another system and without `robocopy` or `gawk`.
* `entriesFull`, once the kinds are known, on the Windows runtimes: `PREFIX_full[i]` is the whole
  name of an entry whose name was cut to 255 bytes, for a Windows program (`cmd`, `robocopy`); the
  other indices have no element. Entries that are the same when cut are told apart by their order in the
  directory, and only when it holds as many of that kind as the listing: call it again on a new listing if
  one is missing. `RESULT` = the names told. rc 1, `PREFIX_full` empty, on another system.
* `entriesStat` puts the details at the **same indices** as the names. The
  range is cut at the end of the list (a `FROM` past it does nothing,
  `RESULT` 0); slices may come in any order, and an overlap reads again.
  An entry gone since `entriesBegin` gets kind `-` and empty details, so the
  arrays stay aligned. `RESULT` = the entries of the range that got details.
  The slice's names are taken by index: its cost does not grow with `FROM`
  (`${a[@]:off:n}` walks the array from its start: stage 0's slices of 2 000
  at 100 000 names cost 1.7–2.4× one call that way).
* `entriesEnd` drops the `-` entries: the five arrays are dense and
  parallel, as `getEntriesInfo` leaves them; `RESULT` = the count. An entry
  no `entriesStat` reached **stays**, with empty details (kind `''`): a
  caller that stopped early keeps every name. `PREFIX_dir` stays.
* Errors print nothing (kcl/README.md §1.2): rc 2 = a bad `PREFIX` (all
  three); rc 1 + `RESULT` `''` = a bad `DIR` (nothing changed), no
  `entriesBegin` for `PREFIX`, a `FROM` or `COUNT` that is not a decimal of
  1–18 digits (`08` is 8), or `PREFIX_dir` no longer a directory (the range
  is then `-` from the `stat` call that found it gone; entries an earlier
  call of the range read keep their details). A directory without its `x`
  bit lists its names, and `entriesStat` marks them `-` (on Cygwin with
  ACLs Windows lets `stat` through, and they get their details, as
  `getEntriesInfo` gives them).

## Names and their case (a kcl extension)

What to ask before a name is written into a folder. A wrong "does not fold"
writes one file over another, so "not known" is an answer of its own.

```
foldsCase DIR [NAMES]   rc 0 two spellings that differ by case are one name in DIR
                        rc 1 they are two
                        rc 3 not known: RESULT notdir (DIR is no folder) or
                             noname (no name there to try it with)
hasEntry PATH           rc 0 PATH's folder lists an entry of exactly this spelling
                        (a broken link too), rc 1 it does not
sameEntry P Q           rc 0 Q is there but is no entry of its own: it is the entry
                        P under another spelling (case, a Unicode form, a short
                        name, `prog` for `prog.exe`); rc 1 it is not
```

```bash
if tdirectory.foldsCase "$dir"; then folds=1
elif (( $? == 1 )); then folds=0
else folds=1; fi                            # not known: the careful side
```

* Nothing is printed, in `$( )` neither, and there is no `true` / `false`:
  `RESULT` is `''` but for the reason of an rc 3. A bad call (an empty
  argument, their number, `NAMES` that is no array) is rc 2.
* `foldsCase` writes nothing: it takes a name of DIR, changes its case and asks
  whether that other name is there **and is the same file** (`-e` and `-ef`).
  `NAMES` is the name of an array with names of entries of DIR that the caller
  has already (without it DIR is listed, hidden entries too, without a fork).
  A name that is gone, a broken link, or one whose other spelling is another
  file that the names do not have is passed over, 16 at most. A name with an
  ASCII letter changes in ASCII only (a Turkish locale makes another letter of
  `i`), a name without one by the locale.
* `hasEntry` and `sameEntry` take a PATH that names an entry: `/`, `.`, `..` and
  a slash at the end are rc 2; on the Windows runtimes `\` is a slash. The
  folder must be readable: one that cannot be listed lists no entry.
* The caller's glob options, `set -f`, `GLOBIGNORE` and `IFS` change no answer
  and are as before. Under a readonly `GLOBIGNORE` that hides the name,
  `hasEntry` and `sameEntry` answer rc 3, `RESULT` `globignore`.
* Inode numbers that are made up (Cygwin on FAT, exFAT and some SMB shares) make
  `-ef` false for two spellings of one file: `foldsCase` then answers rc 3, and
  two hard links are not told from one entry where the numbers collide.

## API

| Member | Result | Notes |
|---|---|---|
| `createDirectory d` | — | `mkdir -p`; an existing directory is not an error |
| `delete d [recursive]` | — | trailing separators stripped; a SYMLINK loses only the link; `recursive=false` needs the directory to be empty (dot-entries count); a path that is nothing but separators is refused |
| `exists d [followLink]` | rc + `true`/`false` | `followLink=false` does not accept a symlink |
| `isEmpty d` | rc + `true`/`false` | dot-entries count; a missing path is `false` |
| `copy src dst` | — | existing `dst` receives the **contents** (dot-entries included); `dst` an existing FILE → rc 1 |
| `move src dst` | — | existing `dst` → **rc 1**, source untouched |
| `isRelativePath p` / `getDirectoryRoot p` / `getParent p` | rc+bool / root / directory | `tpath` semantics; `getParent .` uses `$PWD` |
| `getCurrentDirectory` / `setCurrentDirectory d` | `$PWD` | the `cd` happens in the caller's shell |
| `getLogicalDrives` | `C: D: …` / `/` | the mounted drives (`/proc/cygdrive/x`: `/x` on MSYS2, `/cygdrive/x` on Cygwin); no `uname` fork |
| `getFiles` / `getDirectories` / `getFileSystemEntries` | see **Listings** | |
| `getEntriesInfo d PREFIX [pattern]` | the count | a kcl extension: five arrays of name, kind, size, mtime, mode; see **Listings** |
| `entriesBegin d PREFIX [pattern]` / `entriesStat PREFIX from count` / `entriesEnd PREFIX` | the count / the entries with details / the count | a kcl extension: `getEntriesInfo` in slices; see **Listings** |
| `entriesFull PREFIX` | the names told | a kcl extension: whole names that the Windows runtimes cut; see **Listings** |
| `entriesKinds PREFIX` / `entriesSizes PREFIX` | the count / the files told | a kcl extension: all kinds, all files' sizes and times at once from the directory itself; see **Listings** |
| `foldsCase d [NAMES]` / `hasEntry p` / `sameEntry p q` | rc | a kcl extension, see **Names and their case** |
| `getStatistics PREFIX p...` | the bytes | a kcl extension: whole trees counted; see **Listings** |
| `statisticsBegin PREFIX` / `statisticsCommand OUTARRAY p...` / `statisticsRead PREFIX line` | — / the words / — | a kcl extension: the parts of `getStatistics`, for a caller that runs the command itself |
| `getAttributes p [followLink]` | FPC token list | delegates to `tpath.getAttributes` |
| `setAttributes p '[fa…]'` | — | `faReadOnly` → `chmod a-w`, anything else → `chmod u+w` |
| `getCreationTime[Utc] d` | `YYYY-MM-DD HH:MM:SS` | `stat %W`, falling back to `%Y` |
| `getLastAccessTime[Utc] d` / `getLastWriteTime[Utc] d` | same | `%X` / `%Y` |
| `setLastAccessTime[Utc] d v` / `setLastWriteTime[Utc] d v` | — | `v` = epoch seconds or a date string (`YYYY-MM-DD HH:MM:SS` everywhere; other forms only where `date -d` parses them: GNU, busybox); the `Utc` form reads a STRING as UTC. `touch -t` under `TZ=UTC0`, so a value round-trips exactly |
| `setCreationTime[Utc] d v` | — | **rc 1** — not settable here (the old body silently set the WRITE time) |

Per-member upstream reference (and the map of what is *not* ported):
[docs/TDirectory.md](docs/TDirectory.md).

## Divergences from FPC/.NET (all tested)

| Topic | upstream | here |
|---|---|---|
| `SetCreationTime` | sets the creation time on Windows | rc 1 (no POSIX API; .NET throws on Unix) |
| `Copy` into an existing directory | .NET throws `IOException` | merges the CONTENTS (default R13) |
| `Move` into an existing directory | .NET throws | rc 1, source untouched |
| listing result | `TStringDynArray` | newline-joined `RESULT`, or a caller array via `OUTARRAY` |
| `SearchOption` | enum | the strings `TopDirectoryOnly` (default) and anything else = `AllDirectories` |
| recursion into directory links | follows | does not (default R13) |
| directory `faReadOnly` | a real attribute | unreachable: `chmod` on a directory is a no-op on MSYS/NTFS (measured), so `setAttributes` answers rc 0 and the mode does not move |

## Tests

`bash kcl/tdirectory/tests/tests.sh` — 599 cases on bash 5.3.15 (Git-bash).
`032_Contract.sh` holds the kcl contract (`set -eu`, the return contract, the
silent error path, the locale self-heal); `033`–`036` hold the 2026-09-06
review regressions: the listings (G6-09/17/24/25 and the output array), the
lifecycle (G6-04 symlink delete, G6-10 existing destination, G6-16 forks,
G6-24 FollowLink), the timestamps (G6-08 and R13) and the D3/R8 return
contract. `037_GetEntriesInfo.sh` holds `getEntriesInfo`: alignment, kinds,
the per-entry `stat` as the oracle, one call per directory, a vanished entry.
`038_EntriesDiff.sh` holds `getEntriesInfo` and the slice API equal, array by
array, to the body they replaced (kept in the test verbatim) on odd names,
links, a FIFO, call chunks, patterns, DIR forms, stat answers the real stat
never gives, every file-type nibble under both stat formats, a vanished entry,
a directory removed mid-listing, a `stat` planted in `DIR` under a `PATH` that
searches `.`, a function named `cd`, the README's byte-order form and a
readonly `LC_ALL`. `039_EntriesChunks.sh` holds the slice API: slices of
every size, out-of-range and malformed `FROM` / `COUNT`, vanished entries and
directories, re-`entriesBegin`, stat calls counted, and 100 000 names in
slices of 2 000 (Linux rows only). `042_EntriesKinds.sh` holds `entriesKinds`, `entriesSizes`,
the cost of vanished entries, the entries that stay without an answer and names of more than 255
bytes. `040_StatAll.sh` holds the whole-answer
path equal to the loop: listed odd answers and 3 000 damaged ones under both
stat formats, arrays with holes, ranges in any order, with and without it.
`041_Statistics.sh` holds `getStatistics` and its three parts: the sums of a
known tree by every form of `find`'s line the system has, odd paths, missing
and unreadable ones, several commands, Windows' `find.exe` first on `PATH`,
a `find` too slow for the sizes (`TDIRECTORY_STATS_WAIT`), names of more than 255
bytes (`tests/longname_helper.sh` makes them, through `cmd` on Windows) and
paths of more than 1024.
`043_NameCase.sh` holds `foldsCase`, `hasEntry` and `sameEntry`: both kinds of
folder (the one the system has not through a seam), names that a glob reads in
its own way, the caller's shell options, a readonly `LC_ALL` and `GLOBIGNORE`.
`tests/symlink_helper.sh` is the shared probe that asks for a NATIVE
symlink and verifies it with `[[ -L ]]`.
