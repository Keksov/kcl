# kcl/tpath — TPath for bash

A bash port of Free Pascal's `TPath` / .NET `System.IO.Path` as a kklass
**static** class: pure path-string arithmetic (plus the members that ask the
filesystem: `getAttributes`, `driveExists`, `findTool`, `toolPath` and the
members for physical paths), no per-instance state, every member reached as
`tpath.<member>`.

```bash
source /path/to/kbool/kbool.sh
kk.uses tpath

tpath.combine /c/tmp file.txt      # RESULT=/c/tmp/file.txt (direct: prints nothing)
tpath.getFileName "$RESULT"        # RESULT=file.txt
name="$(tpath.getFileName 'C:\Users\me\f.txt')"   # f.txt — $( ) still works
if tpath.isPathRooted "$p"; then ... fi           # predicates answer with rc
tpath.getDirectoryName /home/user/ # RESULT=/home/user   (FPC ExtractFileDir)
tpath.getFullPath nosuch/rel/x     # RESULT=$PWD/nosuch/rel/x
```

It is the shared foundation of [`tfile`](../tfile/README.md) and
[`tdirectory`](../tdirectory/README.md): both source it, both answer through
its return helper, and the timestamp/attribute helpers they need live here so
the code exists exactly once.

## Contract

This unit follows the [kcl contract](../README.md#1-the-kcl-contract):

- **Values come back in `RESULT`.** A direct call prints nothing; `$(tpath.x)`
  prints the value exactly once but forks. Values are data — `-e`, `-n`,
  embedded newlines and backslashes round-trip.
- **Predicates answer with `rc`** (default R8) *and* leave `true`/`false` in
  `RESULT`, so both `if tpath.isPathRooted "$p"` and the older
  `[[ "$(tpath.isPathRooted "$p")" == true ]]` are correct. Under `set -e` call
  a predicate from an `if`, a `&&`/`||` or a `!`. `isInside` and `isRoot`
  answer with `rc` alone and never print ("Physical paths" below).
- **Errors are `rc 1` + `RESULT=''`** and print nothing. Only `getAttributes`,
  `findTool` (rc 2 for a malformed NAME) and the members for physical paths can
  miss; every parsing member answers for every input, empty included.
- **`set -eu` clean**, loadable and re-loadable.
- **No forks** except `realpath` in `getFullPath`, `stat` in `getAttributes`
  and `mktemp`/`uuidgen` in the temp-name members — external tools, once per
  call — and a subshell in `getPhysicalPath` when the way back is not sure. `uname` runs once at load, not per call.
- **UTF-8**: the unit exports `LC_CTYPE=C.UTF-8` when `LC_ALL`, `LC_CTYPE` and
  `LANG` are all empty.

### Members are `static proc`, not `static func`

kklass's *thin* static dispatcher — the one a class without static variables
receives — re-prints `kk._return`'s value **unconditionally**, i.e. on a direct
call too. A `static func` would therefore echo on every call, which is exactly
what decision D3 set out to remove. The members are `static proc` and return
through `tpath._ret`, which is `kk._return`'s contract with the subshell test
kept and the dispatcher's printf avoided. `tregex.sh` records the same
measurement in its header.

## Separators (decision D5)

On MSYS/cygwin the shell, every external tool and every path a caller types use
`/`, so:

| | value |
|---|---|
| `getDirectorySeparatorChar` | `/` on **every** platform |
| `getAltDirectorySeparatorChar` | `\` on Windows, `/` elsewhere — the separator still **accepted on input** |
| `getPathSeparator` | `;` on Windows, `:` elsewhere (this names the `PATH` list separator, not a directory separator) |
| `getVolumeSeparatorChar` | `:` on Windows, `/` elsewhere |
| `getExtensionSeparatorChar` | `.` |

Every parser accepts **both** separators on input, so `C:\Users\me\f.txt`,
`/a/b\c.txt` and `\\srv\share\f.txt` all split correctly, and the output of
`combine` can be parsed back by `getFileName`/`getDirectoryName` — which it
could not before (findings G6-01/G6-15).

A note for anyone editing the parsers: a bracket expression **cannot** carry a
backslash. `${p##*[/\\]}` and `[[ $p == [/\\]* ]]` match neither `/` nor `\` on
bash 5.2/5.3 — that is the mechanism behind G6-01. Use `"$__TPATH_BS"`
(`${p##*"$__TPATH_BS"}`, `[[ $p == *"$__TPATH_BS"* ]]`).

## API

| Member | Result | Notes |
|---|---|---|
| `getDirectorySeparatorChar` / `getAltDirectorySeparatorChar` / `getPathSeparator` / `getVolumeSeparatorChar` / `getExtensionSeparatorChar` | the constant | see the table above |
| `combine a b` | joined path | `b` rooted → `b`; all trailing separators of `a` stripped; joint is `/` |
| `getFileName p` | after the last `/` or `\` | FPC `ExtractFileName`; `""` when `p` ends in a separator |
| `getDirectoryName p` | the directory part | FPC `ExtractFileDir` / .NET `GetDirectoryName`: trailing separators stripped, cut at the last separator of either kind, **root kept** (`/file.txt` → `/`, `C:\f.txt` → `C:\`), `""` when there is no directory part |
| `getExtension p` | `.ext` or `""` | of the FILE NAME only; `.bashrc` → `.bashrc` (FPC `ExtractFileExt`) |
| `getFileNameWithoutExtension p` | name minus extension | |
| `changeExtension p ext` | rewritten path | FPC `ChangeFileExt`: the scan stops at a directory or drive separator, so a dotted DIRECTORY is never touched. A leading `.` is added if missing (.NET behaviour); an empty `ext` drops the extension |
| `hasExtension p` | rc + `true`/`false` | of the file name |
| `getPathRoot p` | root, input characters preserved | FPC `ExtractFileDrive` + the POSIX root: `//server/share`, `C:`, `/`, or `""` |
| `isPathRooted p` / `isRelativePath p` | rc + `true`/`false` | rooted = leading separator or `X:` |
| `getFullPath p` | absolute, normalised | `realpath -m`, else `readlink -m`, else a lexical normaliser (busybox, BSD: `..` and `.` collapse, symlinks are not resolved — so with a symlink in the path the answer differs by platform) — components need **not** exist |
| `isUNCPath p` / `isUNCRooted p` | rc + `true`/`false` | two leading separators of either kind |
| `isDriveRooted p` | rc + `true`/`false` | `X:` prefix |
| `isExtendedPrefixed p` | rc + `true`/`false` | `//?/…` |
| `driveExists p` | rc + `true`/`false` | Windows only, and it asks the filesystem (`/proc/cygdrive/c` for `C:`: `/c` on MSYS2, `/cygdrive/c` on Cygwin), not just the syntax |
| `getTempPath` / `getHomePath` / `getDocumentsPath` / `getDownloadsPath` | a path | `TMPDIR`/`TEMP`/`TMP`/`/tmp`; `$HOME` |
| `getTempFileName` | a NEW empty temp file | `mktemp`; the caller owns (and removes) it |
| `getGUIDFileName [withDashes]` / `getRandomFileName` | a name | `uuidgen` when available |
| `isValidFileNameChar c` / `isValidPathChar c` | rc + `true`/`false` | one character; the Windows-invalid set (`/ \ : * ? " < > |` + control). `~` is **valid** |
| `hasValidFileNameChars s [allowWildcards]` / `hasValidPathChars s [allowWildcards]` | rc + `true`/`false` | separators and the drive colon are legal in a PATH |
| `matchesPattern name pattern [caseSensitive]` | rc + `true`/`false` | bash glob; the caller's `nocasematch` is saved and restored |
| `getAttributes p [followLink]` | FPC token list | `faDirectory`/`faNormal` + `,faReadOnly` + `,faHidden` + `,faSystem`; `followLink=false` describes the LINK. rc 1 for a missing path |

## Tools on PATH

Two members that are not in FPC or .NET: which program a script gets when its
`PATH` was made by Windows, whose `find.exe`, `sort.exe` and `timeout.exe` are
other programs than the GNU / BSD tools of these names.

```bash
tpath.findTool sort               # RESULT=/usr/bin/sort ; rc 1, RESULT='' when there is none
tpath.findTool sort "/a:/b/"      # in this list instead of $PATH
tpath.toolPath                    # RESULT=$PATH, Windows' folders moved to its end when needed
PATH=$RESULT
```

| Member | Result | Notes |
|---|---|---|
| `findTool name [pathlist]` | `folder/name` | the first searched folder that has the tool and is not one of Windows'; rc 1 for none; rc 2 when `name` is empty or holds a `/`; `pathlist` defaults to `$PATH` |
| `toolPath [pathlist]` | a list | the list as it is; when the first `find` of the searched entries lies in one of Windows' folders, those folders after all the others, each group in its order; always rc 0 |

The rule of both: an entry is searched only when it starts with `/` (an empty or
relative one never is: no program out of the current folder; `toolPath` leaves
it in its place); slashes at its end do not count; a folder whose last part is
`System32` or `SysWOW64`, in any letter case, is one of Windows'; a tool is a
file that is executable and not a directory. The list is separated by `:` on
every system (`getPathSeparator` names Windows' own `;`, which a bash `PATH`
does not use). No fork, and nothing in an entry is expanded. An internal caller
that may run in a subshell redirects the call (`tpath.findTool sort >/dev/null`),
as inside `$( )` a member prints its value.

## Physical paths

Which folder a path really names, and what lies above it: what a program asks
before it writes or deletes below a folder. Not in FPC or .NET. Links are
followed and a `..` after a link is taken physically, which the text of a path
cannot tell: the parent of `J/link/x` is not `J/link` when `link` leads
elsewhere.

```bash
tpath.getPhysicalPath ./link       # RESULT=/home/me/target ; rc 1, RESULT='' when it cannot be entered

# before a copy of the folder $src into $dst: go on only on "no"
rc=0; tpath.isInside "$dst" "$src" || rc=$?
case $rc in
    1) cp -R -- "$src" "$dst/" ;;
    0) echo "a folder cannot be copied into itself" ;;
    *) echo "cannot tell ($RESULT): not copied" ;;
esac

declare -a up
tpath.physicalAncestors . up       # RESULT=their number ; on Linux "${up[@]}" = . ./.. ./../.. to the root
```

| Member | Answer |
|---|---|
| `getPhysicalPath dir` | `RESULT` = the folder's physical path, absolute; rc 1 when it cannot be entered. `-` is a folder of that name, `CDPATH` is not searched. The working folder, `PWD` and `OLDPWD` stay as they are, also when the working folder has been deleted or renamed (then in a subshell; no fork otherwise) |
| `getRuntimePath path` | on Git-bash, MSYS2 and Cygwin `RESULT` = `path` in the form whose `..` is physical, `/proc/cygdrive/x/…` (`//host/share/…` for a share); elsewhere `path` as it is. `path` need not exist. rc 1 when it cannot be placed |
| `isInside dir base` | rc 0: the folder `dir` is `base` or lies physically below it; rc 1: it does not; rc 3: **not known**, `RESULT` = `path` (one of them cannot be placed), `notdir` (one of them is no folder) or `deep` (256 steps without an answer) |
| `physicalAncestors dir arr` | `arr` = `dir` and its physical ancestors up to the root, `RESULT` = their number; rc 3 as above, `arr` = what was walked |
| `driveRoots arr` | `arr` = `/proc/cygdrive/x` of each drive there is, `RESULT` = their number; none elsewhere than on the Windows runtimes |
| `isRoot dir` | rc 0 when `dir` is written as a root: slashes only; on the Windows runtimes, where `\` counts as `/`, also `C:`, `C:/`, `//host`, `//host/share`. The spelling alone, no filesystem; `RESULT` stays |

- **"Not known" is never "no".** `if ! tpath.isInside …` takes rc 3 for "outside":
  look at the status, and go on only on the one answer that allows it.
- rc 2 and `RESULT=''`: an empty argument, a wrong number of them, or an `arr` that
  is no plain name, a name of the unit's own, readonly or associative.
- The last four never print, in a subshell either. An internal caller of the first two
  that may run in a subshell redirects the call (`>/dev/null`).
- All by stats (`-ef`, `-d`) and `cd -P`, no fork. The mount table (`/proc/mounts`) is read
  once per shell: a mount made later is not seen. The drives are looked for at each call
  of `driveRoots` (26 stats): call it once per operation, not once per item.

**The Windows runtimes.** There `..` is physical only below `/proc/cygdrive/x`: a
drive path's `C:/…/..` is textual, and a mount point's `..` is the runtime's
namespace parent (`/tmp/..` and `/c/..` are its `/`). So `isInside` and
`physicalAncestors` put their paths through `getRuntimePath` themselves: `\` is
read as `/`, `C:/…` and `/c/…` (`/cygdrive/c/…`) become `/proc/cygdrive/c/…`, a path
below a mount (`/`, `/tmp`, `/usr/bin` …: the longest mount point) its Windows
source. A mount with `posix=0` among its options (Git-bash's `/tmp`) is found in any
letter case, as the runtime does; the others in their own. `//`, the root of the
network, is not `/`. A walk ends at the drive's root, so what lies in the runtime's `/` is what
lies in that folder, not every drive. Not placed (rc 1, rc 3 `path`): a `..` that
climbs above the mount, drive or share the path starts at, or leads into another
mount; a `..` in a `/proc` or `/dev` path; `C:x`; a relative path while `$PWD` is not
the working folder; a POSIX path when the mount table cannot be read, or when it is not
sure which mount it is in (two that differ in case only; letters that are not ASCII in
another case); `\x`, one backslash at the start (the current drive's root to the
runtime, `/x` to a reader), or one among three slashes and more; the Windows forms
`//?/…` and `//./…`.

**Limits.**

- A Linux bind mount is not seen through: its `..` is the mount point's parent, so the
  answer is for the place the path names.
- Made-up inode numbers (Cygwin hashes the path on FAT, exFAT and some SMB shares)
  make two spellings of one folder two for `-ef`: `isInside` may then say "no" for a
  folder that is inside. A hash collision makes it "yes" the other way.
- A Cygwin link whose target is a POSIX path through a mount point (`l -> /tmp`) walks
  up the runtime's namespace there.
- With a digit in `IFS` a static member's status arrives as 2 (kklass's dispatcher): never
  a wrong "no", but no answer.

Per-member upstream reference (and the map of what is *not* ported):
[docs/TPath.md](docs/TPath.md).

## Divergences from FPC/.NET (all tested)

| Topic | upstream | here |
|---|---|---|
| `DirectorySeparatorChar` on Windows | `\` | `/` (decision D5); `\` is the ALT separator and is accepted on input |
| `changeExtension p ""` | .NET keeps the dot (`file.`) | drops the extension (`file`) — pinned by test 002 |
| `changeExtension p "md"` | FPC appends verbatim (`filemd`) | adds the dot (.NET `ChangeExtension`) |
| `getPathRoot 'C:\x'` | .NET `C:\` | `C:` (FPC `ExtractFileDrive`) |
| attribute set | full Windows attribute word | the five tokens above, derived from the POSIX mode |
| `getAttributes` read-only | the FILE_ATTRIBUTE_READONLY bit | the owner write bit of the mode — so the FollowLink answers can differ |

`chmod` on a **directory** is a no-op on MSYS/NTFS (measured: `chmod a-w d`
returns 0 and the mode stays `755`), so a directory can never report
`faReadOnly` here, while a file can.

## Tests

`bash kcl/tpath/tests/tests.sh` (`022_FindTool.sh`: the two members for tools on PATH;
`023_PhysicalPath.sh` and `024_RuntimePath.sh`: physical paths, the second one the
spellings and mounts of the Windows runtimes).
`016_Contract.sh` holds the kcl contract (`set -eu`, the return contract, the
locale self-heal, the failing member under `set -e`); `017`–`020` hold the
2026-09-06 review regressions: separators and UNC roots (G6-01/15/22), the
parsers (G6-02/12/13), the platform members (G6-14/16/20/21) and the D3/R8
return contract.
