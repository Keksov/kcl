# Card A1: `kcl/tarchive` — kind, tools, listing

Read first: [PLAN.md](PLAN.md) §2 (the facts F1–F31: every rule below that looks odd has its reason there), §3, §3.1;
[kcl/README.md §1](../../../../README.md) (the contract of every unit); as models `tlinefile` (a small static unit, its tests and README),
`tdirectory.getStatistics` (words for a caller plus a reading half), [tjob](../../../../tjob/README.md) (`stage`, `sink`, `add -o`, `run`),
`kkore/ktool.sh` (`ktool.gnu tar`). The arrays are those of `Read` in [../plugins/PLAN.md §3.3](../plugins/PLAN.md).

Two parts, each reviewed and committed by the supervisor before the next one starts:

* **A1a** the unit, `kindOf`, `can`, the abstract driver, `TTarDriver`'s listing, `listJob` / `listRead` / `list`, `folder`.
* **A1b** `TSevenZipDriver`'s listing, the zip's own directory (`TUnzipDriver`), README.

## The unit

`kcl/tarchive/tarchive.sh`, class `tarchive` (static, `static proc` members answering through a `_ret` helper), in the same file the
classes `TArchiveDriver` (abstract), `TTarDriver`, `TSevenZipDriver`, `TUnzipDriver`. One object per driver, made at its first use.
Private names: `tarchive._*`, variables `__tar_*`, `__TAR_*`. A row in `tests/kcl_units.sh` with its stub in `kcl/tests` (see how `tlinefile` has it).
No screen, nothing printed, `set -eu` clean, the caller's locale, IFS, options, traps and `REPLY` rules as the contract says.
kfm is not touched, nor any file of `fv.fm`, `docs/dev/fm/plugins`, `CHANGELOG.md`.

| member | answer |
|---|---|
| `kindOf FILE` | rc 0, `RESULT` = `zip` `7z` `rar` `tar` `tar.gz` `tar.bz2` `tar.xz` `tar.zst`; `REPLY` = `name` when the file's name says so too, `content` when only the bytes do (`.docx`, `.jar`). rc 1, `RESULT` empty, `REPLY` = the reason: no regular file, not readable, not an archive this unit knows. A compressed file whose name does not say tar (`a.gz`) is rc 1: one file, no archive. The content decides over the name; a file named `.tar` without a known beginning is `tar` (the old format has no mark) |
| `can KIND ACTION` | rc 0; rc 1 and `RESULT` = a reason of one line that names the package to install here (Debian, Fedora, Alpine, macOS, FreeBSD, Windows; `ktool.lastError` has it for tar); rc 2 a KIND or ACTION that is none. In A1 `list` is real; the drivers answer for the other actions what they will be able to do (PLAN §3.1), with the tools that are there |
| `listJob FILE WORDS` | the array WORDS = the words of one command that writes the parsed listing to its stdout: for `tjob.add -o "$sink" -- "${WORDS[@]}"`. rc 1 and `RESULT` = the reason (no tool, no archive). FILE absolute or relative; the command does not depend on the folder it runs in |
| `listRead OUT PREFIX` | OUT, the file that command wrote, into the arrays below; `RESULT` = the number of entries. rc 1 and `RESULT` = the reason: the tool failed (its status), the archive's names are encrypted, OUT is cut off |
| `list FILE PREFIX` | the two together, without a job |
| `folder PREFIX DIR OUT` | what DIR (`''` = the top) holds, from arrays that `listRead` made: the same arrays under the name OUT, names without the folder, in byte order; `RESULT` = how many; rc 1: DIR is not a folder there |

**The arrays** `PREFIX_name` (no `./` in front, no `/` at the end), `_kind` (`f d l o`), `_size`, `_mtime` (seconds since 1970), `_mode` (octal), `_ld` (`1` a link to
a folder of this archive, `2` to something that is not in it, else empty; one level, no chains), `_raw` (the name as the archive has it, for the later stages), `_link`
(a link's target; for a hard link its first name, with kind `f`), `_flag` (letters: `u` unsafe, `e` encrypted, `n` cannot be named to the tool, `h` hard link, `v` a folder without an
entry of its own). What is not known is empty. PREFIX and OUT are checked as identifiers, a name of the unit's own is refused (rc 2).

* Unsafe: absolute, a `..` as a part, on the Windows runtimes also `X:` in front and a `\`; an entry below a name that is itself no folder in this archive (a link, a file).
  An unsafe entry is listed, never hidden.
* Folders that only exist as parts of names get an entry (`v`). An entry stored twice is there once, the last one. Entry `./` itself is left out.
* A name that cannot be shown truly (F24) is `n`.

## The parsed listing

One format for all drivers, written by each driver's `awk`, read by one function. **No bash command per entry** in `listRead`: a head line (version, count, the tool's
status, which entries have a local time), then a block of N lines per array, taken by `mapfile -s -n`; then an end line, without which the file is cut off. In names `\`, TAB, LF, CR are
escaped, and the indexes of the names that hold an escape are listed, so only these are decoded. The measure: 10 000 entries in `listRead` under 0.15 s on the laptop.

The words are `sh -c SCRIPT sh ARG...`, as `getStatistics` has them; the tool's status must get into the file although it stands in a pipe
(`{ tool; printf …"$?"; } | awk …`; a line of the tool must not be able to pass for it: only the last one counts). `awk` is any awk (gawk, mawk, BWK's of macOS / FreeBSD,
busybox), in the C locale, no gawk function. No `eval`, no name inside SCRIPT: names and paths are arguments.

**Times.** tar: `TZ=UTC0`, `--full-time`. 7-Zip and the zip's directory: local time, for a zip entry often has nothing else, and under `TZ=UTC0` 7z would show that one wrong
by the zone; `awk` computes the seconds as if UTC and marks them, `listRead` takes the zone's offset off (`printf '%(%z)T'`, one call per different day, not per entry). A zip entry with the `UT` extra field has
its own seconds since 1970.

## A1a: tar

`tar --force-local --full-time --numeric-owner --quoting-style=escape --quote-chars=' ' -tvf FILE`: spaces inside names are escaped, so ` -> ` and ` link to ` are found without a guess, also in a name like `a -> b`.
Compression: tar finds it itself (measured); a missing `zstd` / `xz` program is a reason in words. Kinds: `-` and `C` f, `d` d, `l` l, `h` f with flag `h`, the rest o (`b`, `c` have `MAJOR,MINOR` for a size: empty). `s S t T` in the mode.

## A1b: 7-Zip and zip

* **Finding 7-Zip**: `KCL_7Z` when set (then the only candidate, as `KCL_GNU_TAR`), else `7zz`, `7z`, `7za` in absolute PATH folders, on the Windows runtimes last `Program Files/7-Zip/7z.exe`. `7zr` is none (it knows no zip).
  Asked once per process: is it native Windows (its output ends in CR LF; then F20: paths as `C:/…` and `MSYS2_ARG_CONV_EXCL='*'` for the call), is it the old p7zip (17 or older).
* `l -slt -ba -sccUTF-8 -p`, a UTF-8 locale (F19), the archive's path never as an option (`--`). Blocks begin with `Path = `. A key counts only once per block and in its place; a line that is no `Key = value` belongs to a name with
  a line feed: flag `n`. `Folder = +` or `D` in `Attributes`; links: the attribute `l…`, or on Windows `L`; what the link leads to is not in the listing: `_link` empty, `_ld` empty. U+F000 + code back to the character on native Windows (F24).
  A name that is no UTF-8: flag `n` (F18).
* **The zip's directory** (no 7-Zip): `tail`, `od`, `awk`, found from the file's end; something in front of the archive (an `.exe`) and a comment at the end are fine; the extra fields `0x7075` (the real name) and `0x5455`
  (the time); flag bit 0 = encrypted. Zip64 is read, or refused with a reason. Foreign data: every length is checked against what is there, nothing loops on a bad one. Flag `n` by PLAN §3 "unzip never lists".
* **The choice for a zip**: 7-Zip when it is there, else this. `can zip list` never fails for want of a tool. The same archive through both gives the same arrays (a test), but for what 7z does not tell.
* `KCL_UNZIP` names the `unzip` (as `KCL_7Z`); `can zip extract` asks for it.

## Tests

`kcl/tarchive/tests`, 001… , `tests.sh`, a library for the fixtures. Archives of odd names: made by the tools, and a few **small binary ones as base64** in the library (a zip by python "made on DOS" and "on Unix" with UTF-8 names: in `probes/arcprobe.sh`; a rar cannot be made: one small
rar 5, if you can write its bytes by hand from the format's description, else say so and leave the rar row to `kindOf`).
A missing tool: `kt_test_skip` with the reason, never a silent pass; which tools a CI row must have is checked by the workflow (the supervisor's part).
Every rule in PLAN §3 and here has a test that fails when the rule is taken out; name the mutant you tried in your report.
Names in the fixtures: leading space, `-dash`, `@at`, `a[1].txt` beside `a1.txt`, Cyrillic, TAB, LF, `a -> b`, `x link to y`, `"`, `*?`, `\` and a byte that is no UTF-8 (not on Windows / macOS), `CASE` / `case`.
Hostile listings: absolute, `..`, a file under a link, an entry twice, a name that looks like the format's own end line or like `Size = 5`, a cut-off archive, an empty archive, a zip with lying lengths.

## Checks and limits

* Locally only the files of `tarchive/tests` and the stub in `kcl/tests`, each file under a minute, independent ones side by side; ShellCheck clean as `kcl` has it. No other suite, no gate, no CI: that is the supervisor's.
* Scripts of yours: `set -u`, `${T:?}` for the base folder in each write, everything in a folder of your own, never a write under `/`, `/usr`, `/bin`. Python: a file, run with `-I`; never from stdin or `-c`.
  A doubled backslash in a command typed into the Bash tool collapses: write such text with the Write tool. After each run no process of yours is left.
* Do not commit, do not push, do not touch the index. Other sessions work in this tree (`fv.fm/*`, `plugins/*`): leave their files alone.
* About 300 lines of code per part; stop and report when a part would become more than 450, when a rule here contradicts what a tool does, or when a fact of PLAN §2 does not hold.
* The report: what is built, what was measured, mutants tried, what differs from this card and why, what you did not check.
