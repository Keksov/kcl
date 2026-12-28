# FM-N24 stage N1: numbers for people (`tformat`), the real tool on PATH (`tpath`)

Repo: C:\projects\kkbot\kbool (kcl is a submodule at kcl/). kfm is a two-panel file manager in pure bash, unit `kcl/fv.fm/fv.fm.sh`.
Two groups of its general functions move into the class library; kfm, and tdirectory's own copy, go over to them. The user of kfm
must see no difference but the one of "The PATH rule".

## Read first
- `kcl/docs/dev/fm/tokcl/PLAN.md` §1, §2 (groups 1 and 2, "Why so"), §5. It binds.
- `kcl/README.md` §1 (return values, locale, unit shape), "Adding a unit" (each step is asked of you).
- `kcl/fv.fm/fv.fm.sh`: `_short`, `_bytes`, `_commas`, `_tot`, `_toolPath`, `_sortz`, and every call of them (about 15).
- `kcl/tdirectory/tdirectory.sh`: `_statsFind`. `kcl/tpath/tpath.sh` and its README: how a member is made there.
- Tests: `fv.fm/tests/037_Count.sh` (lines about `_bytes`, `_toolPath`), `009_Sort.sh`, `001_Contract.sh`; `tdirectory/tests/041_Statistics.sh`.

## Part A: the unit `kcl/tformat`
Static members, made the way tpath makes its own (the value in `RESULT`, printed only in a subshell). No fork, no external tool.

| call | RESULT |
|---|---|
| `tformat.thousands N` | `1,234,567`; a negative `-1,234`; `0` stays `0` |
| `tformat.fileSize BYTES` | `1 byte`, `12 bytes`, `1.2 KB` … `EB`: 1024 a step, one decimal, cut and not rounded: 1048575 is `1023.9 KB` |
| `tformat.fileSizeFull BYTES` | `1,234,567 bytes (1.1 MB)`; under 1024 as `fileSize` |

- N: an optional `-` and ASCII digits. BYTES: ASCII digits. Leading zeros are dropped (`007` is `7`, never octal). Anything else, an empty
  argument, or a wrong number of arguments: rc 2, `RESULT=""`, nothing printed.
- `thousands` works on the digits as text, so any length is right. `fileSize` and `fileSizeFull` take 0 … 9223372036854775807; more is rc 2.
- `kfm`'s results for 0 … 2^63-1 are the reference: compare the old functions with the new ones for some hundred values (each border
  1023, 1024, 1024^k - 1, 1024^k, 2^63-1 among them) before the old ones go, and say so in the report.

## Part B: two members of `tpath`
**The PATH rule** (one for all three places of today): an entry is searched only when it starts with `/`; an empty or relative one never is
(no program out of the current folder). Slashes at the end do not count. A folder whose last part is `system32` or `syswow64` in any
letter case is one of Windows'. A tool is a file that is executable and not a directory. No fork.

- `tpath.findTool NAME [PATHLIST]`: `RESULT` = `FOLDER/NAME` of the first folder that has the tool and is not one of Windows'; rc 1 and `RESULT=""`
  for none. PATHLIST defaults to `$PATH` (unset: nothing found); separated by `:` on every system. NAME empty or with a `/`: rc 2.
  One slash between folder and name, also for the folder `/`.
- `tpath.toolPath [PATHLIST]`: `RESULT` = the list as it is; but when the first `find` of the searched entries lies in one of Windows' folders, those
  folders after all the others, each group in its order. Entries that are not searched (empty, relative) keep their place among the
  others. Always rc 0. With no `find` anywhere, the list as it is.
- Watch `~`, spaces, glob characters and a trailing `:` in PATH: nothing may be expanded or lost.

## Part C: the users go over
- kfm: every call site by hand. **The fault to look for:** kfm's functions answered in `REPLY` and left `RESULT` alone; many callers hold a value in
  `RESULT` (or one of their caller's) across the call. Protect it (`local RESULT` where the function has no result of its own), and list in
  the report, for each call site, what `RESULT` and `REPLY` hold before and after and why it is right.
- `_short`, `_bytes`, `_commas`, `_toolPath` are deleted from `fv.fm.sh`, the PATH walk in `_sortz` too. No wrapper of the old name stays.
- `tdirectory._statsFind` keeps its cache and its answer `find` when there is none; its walk goes.
- kfm's texts (README, comments) that name the old functions are brought up to date.

## Tests
- `kcl/tformat/tests/` with `tests.sh` (a sibling's runner), a contract test under `set -eu`, a test of the values, one with a readonly `LC_ALL` and a
  decimal-comma locale where there is one.
- `tpath/tests/022_FindTool.sh`: folders of a fixture with small executable scripts; Windows-like folders named `System32`, `SysWOW64`; the rules above one by one; the
  answer in a subshell and in the shell; nothing on stdout but the value in a subshell.
- `037`'s cases of `_toolPath` and `_bytes` move to these units if kfm keeps nothing to test there; otherwise they call kfm's real path.
- The row in `kcl/tests/kcl_units.sh`, the stub `kcl/tests/NNN_tformat.sh`, the rows in `kcl/README.md`; look at how the last small unit was added
  (`git log --stat -- kcl/fv.bookmarks` in kcl) and add `tformat` wherever a list of units is checked by a test.
- A mutant for each rule of part B (searched relative entry, Windows' folder taken, a directory taken): the test must fail. Restore after.

## Rules
- bash 5.1 to 5.3 on Linux, macOS, FreeBSD, Git-bash, MSYS2, Cygwin; clean under `set -eu`. No `local x=($(…))` or `local -a x=("$v")` (it loses CRs).
- Do not touch: `fv.video`, `kkore`, `kklass`, `docs/dev/**`, the ledger, `CHANGELOG.md` (the supervisor writes it).
- Never commit, push, stash, checkout or reset; other sessions work in this tree. If a file you need has changes you did not make, stop and report.
- Never run python with its program on stdin or `-c`: write a file. No `tail -f`. No background process left: `bash ktests/tools/strays.sh list` at the end.
- Run only the test files named here, `tformat`'s own, `kcl/tests/001`, `016`, `017` and your stub; at most two at a time, each under `timeout`. No timings: they come from CI.
- If something here is unclear or wrong, take the reading that changes kfm least and say so in the report. Stop if kfm would behave differently
  beyond the PATH rule.

## Report
Files changed; the call-site table; the comparison of old and new values; tests run with their real results (a timeout is not a pass); mutants;
what you found unclear; what is left.
