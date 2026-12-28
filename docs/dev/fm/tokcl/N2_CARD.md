# FM-N24 stage N2: physical paths go from kfm into `tpath`

Repo: C:\projects\kkbot\kbool (kcl is a submodule at kcl/). kfm is a two-panel file manager in pure bash, unit `kcl/fv.fm/fv.fm.sh`.
Its physical path checks keep a copy, move or delete from destroying the user's files: the jail (S8), "a folder into itself" (S6), "never a
delete target" (S7). Their general part moves into the class `tpath`; the checks themselves, with their words, stay in kfm and call it.
**A wrong "no" is data loss.** The user of kfm must see no difference.

## Read first
- `kcl/docs/dev/fm/tokcl/PLAN.md` §1, §2 (group 3 and "Why so"), §5, §6. It binds.
- `kcl/README.md` §1 (return values, locale, unit shape).
- `kcl/fv.fm/fv.fm.sh`: the section "physical path checks" whole (from its header comment to `_keep`), `_root`, `_phys`, and every caller:
  `_load` (the `..` row), `_up`, `_reread`, `_hold`, `_held`, `_delChk`, `_jailc`, `_cpChk`, `_cpFind`, `_mvChk`, `_mvMnt`, the start folders, the bookmarks' menu.
- `kcl/tpath/tpath.sh` (the header, `_ret`, `_badOutName`, `findTool` as the newest member), its README and `docs/TPath.md`.
- Tests: `fv.fm/fileops/tests/019_Paths.sh`, and the places that set `__FV_FM_WMAX`, `__FV_FM_DRV`, `__FV_FM_MOK`, `__FV_FM_MTAB` in 019, 023, 024, 026; `fv.fm/tests/008_Model.sh`.

## Part A: six members of `tpath`

| call | from | answer |
|---|---|---|
| `tpath.getPhysicalPath DIR` | `_phys` | `RESULT` = the folder's physical path, absolute; rc 1 and `''` when it cannot be entered |
| `tpath.getRuntimePath PATH` | `_canon` + `_mnt` | `RESULT` = PATH in the form whose `..` is physical (Windows runtimes); elsewhere PATH as it is; rc 1 and `''` when it cannot be placed |
| `tpath.isInside DIR BASE` | `_walk` | rc 0: DIR is BASE or lies physically below it; rc 1: it does not; rc 3: not known, `RESULT` = `path`, `notdir` or `deep` |
| `tpath.physicalAncestors DIR ARR` | `_walk … '' ARR` | ARR = DIR and its physical ancestors up to the root; rc 0 the root was reached; rc 3 as above. `RESULT` = the number on rc 0 |
| `tpath.driveRoots ARR` | `DRV` | ARR = `/proc/cygdrive/x` of each drive there is, empty elsewhere; `RESULT` = the number |
| `tpath.isRoot DIR` | `_root` | rc 0: DIR is written as a root: `/`; on the Windows runtimes also `C:`, `C:/`, `//host`, `//host/share` |

Rules for all six:
- Empty argument, wrong number of arguments, an ARR name that `tpath._badOutName` refuses: rc 2, `RESULT=''`, nothing printed.
- `getPhysicalPath` and `getRuntimePath` give a value and follow the unit's contract (`tpath._ret`: printed in a subshell only). The other four **never print**, also in
  a subshell, and never answer `true` / `false`.
- rc 3 is never rc 1. `isInside` and `physicalAncestors` put their paths through `getRuntimePath`'s work themselves, BASE too. BASE that is no folder: rc 3 `notdir`.
- `physicalAncestors` empties ARR first; on rc 3 ARR holds what was walked (kfm's `_cpChk` looks for "itself" in it).
- `getPhysicalPath`: a DIR named `-` is a folder of that name, not `OLDPWD`. The caller's working folder, `PWD`, `OLDPWD` are as before, **also when the caller's
  working folder has been deleted or renamed**: today's way back (`cd "$PWD"`) then fails or lands elsewhere. When `$PWD` is not `.` (`-ef`), take the answer from a subshell instead
  (mind a newline at the end of the path). No fork otherwise. A caller with `set -P`, `CDPATH`, `set -u`, `set -e` in force.
- `isRoot` is about the spelling only (no file system). A path of slashes only is a root. `\` counts as `/` on the Windows runtimes.
- The mount table and the drives are read once per shell, as now; private state `__TPATH_*`, declared at load with its "unread" value, so that it is right in a load image.
  The table's path and the step limit (256) stay knobs for tests: `__TPATH_MTAB`, `__TPATH_WALK_MAX` (a bad value: 256).
- Nothing depends on the caller's `IFS`, `nocasematch`, `extglob`, `set -f`, `nullglob`, locale (a Turkish one lowers `I` to another letter: the drive letter), a readonly `LC_ALL`.
- The comments that say *why* (the junction and drive path probes, `//..`, synthetic inode numbers, bind mounts, Cygwin links) move with the code. The limits go into tpath's README.

## Part B: kfm goes over
- `_canon`, `_mnt`, `_walk`, `_phys`, `_root` and the state `MTAB MOK CYP MP MS DRV WMAX` leave `fv.fm.sh`. No wrapper of an old name stays.
- `_jailOk`, `_jail`, `_jailD`, `_jailc`, `_into`, `_kc`, `_keep`, `_hold`, `_held` and the others stay and answer as before: the same rc, the same word in `REPLY`.
- **Fail closed**: each check goes on only on the one answer that allows it: the jail on 0; "into itself", S7 and the merge check in `_cpChk` on 1 (for `physicalAncestors` on 0). Never `if ! …`, never `|| :`
  without looking at the status. An empty path must keep today's word (019 has the cases).
- **The fault to look for:** kfm's functions answered in `REPLY` and left `RESULT` alone; callers hold a value in `RESULT` (or in one of their caller's) across the call. Protect it
  (`local RESULT` where the function has no result of its own). For each call site: what `RESULT` and `REPLY` hold before and after, and why it is right. This table is part of the report.
- `getPhysicalPath` and `getRuntimePath` are called with `>/dev/null`: kfm can run in a subshell, and inside a batch's process the text would land among the tool's messages. Add to `fv.fm/tests/001_Contract.sh`
  a check that no call of these two in `fv.fm.sh` lacks it, and that none of the five old names is defined.
- `_kc`'s key holds WMAX today: tests that change `__TPATH_WALK_MAX` empty `__FV_FM_KK` themselves.
- README and comments of kfm that name the old functions are brought up to date.

## Tests
- `tpath/tests/023_PhysicalPath.sh` (all six, everywhere) and `024_RuntimePath.sh` (spellings, the made-up mount table, the unreadable one). What 019 tests of `_canon`, `_mnt`, `_walk` alone moves there; what it tests of the jail, S6, S7 stays, with the
  same expected values. Not one expected value of 019, 023, 024, 026 is changed; if one would have to be, stop and report.
- Cases to have: a link in the middle of the path; a folder behind a junction (Windows runtimes); `..` after a link; `/`; DIR equal to BASE; a sibling with BASE's name as a prefix (`/a/b` and `/a/bc`); BASE a link to a folder; BASE missing;
  DIR a file; the limit reached; names with a newline, a blank, `*`, a leading `-`; a relative DIR and BASE; the working folder deleted, renamed; `set -eu`; a readonly `LC_ALL`; a call in a subshell with nothing on stdout; ARR named like a local of the unit.
- Mutants, each must make a test fail (work on a copy in your scratch folder or restore at once and compare with a checksum): rc 3 given as 1; the stop at the root left out; BASE not put through the runtime form; a textual `dirname` walk instead of `..`;
  the way back in `getPhysicalPath` left out; in kfm the jail taking rc 3 for "inside", S6 taking rc 3 for "outside", `_kc` taking rc 3 for finished.

## Rules
- bash 5.1 to 5.3 on Linux, macOS, FreeBSD, Git-bash, MSYS2, Cygwin; clean under `set -eu`. No `local x=($(…))` or `local -a x=("$v")` (it loses CRs). A `read` needs the C locale (`tests/016_ReadLocale.sh`).
- Do not touch: any other unit, `kkore`, `kklass`, `docs/dev/**`, `CHANGELOG.md`, `kcl/README.md` (propose the text of its tpath row in the report: the supervisor writes them; another session holds these files).
- Never commit, push, stash, checkout or reset; other sessions work in this tree (`fv.bookmarks`, `tlinefile` are theirs). If a file you need has changes you did not make, stop and report.
- Never run python with its program on stdin or `-c`: write a file. No `tail -f`. Never delete outside your scratch folder and the tests' own temporary folders. No background process left: `bash ktests/tools/strays.sh list` at the end.
- Tests here: `tpath`'s new ones, 016, 022; `fv.fm/tests` 001, 005, 008; `fv.fm/fileops/tests` 019, 023, 024, 026; `kcl/tests` 001, 014 to 017. At most two at a time, each under `timeout`, long ones in the background. No timings: they come from CI.
- ShellCheck must be clean, as CI runs it: from the kbool root `eval "$(grep -E '^(BASE|STRICT)=' .github/ci/shellcheck.sh)"`, then `shellcheck -s bash -f gcc -i "$BASE,$STRICT" UNIT` (tests: `-i "$BASE"`); the program is
  `/c/Users/1/AppData/Local/Microsoft/WinGet/Packages/koalaman.shellcheck_Microsoft.Winget.Source_8wekyb3d8bbwe/shellcheck`.
- If something here is unclear or wrong, take the reading that refuses more and changes kfm least, and say so in the report.

## Report
Files changed; the call-site table; tests run with their real results (a timeout is not a pass); mutants; each place where kfm's answer could differ from before, with the reason; what you found unclear; what is left.
