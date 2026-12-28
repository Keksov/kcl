# FM-N24 stage N3: names and their case go from kfm into `tdirectory`

Repo: C:\projects\kkbot\kbool (kcl is a submodule at kcl/). kfm is a two-panel file manager in pure bash, `kcl/fv.fm/fv.fm.sh`. Before a copy or a move it has to know whether a
folder takes `readme` and `README` for one name. **A wrong "no, it does not" writes one file over another.** The user of kfm must see no difference.

## Read first
- `kcl/docs/dev/fm/tokcl/PLAN.md` §1, §2 (group 4 and "Why so"), §5, §6. `kcl/README.md` §1 (return values, locale, unit shape).
- `kcl/fv.fm/fv.fm.sh`: `_fold`, `jobFolds`, `_mvCase`, `_cfEnt`, and `_cfAs`, `_cfIs` (these two stay); every caller (`grep -nE '_fold|jobFolds|_mvCase|_cfEnt'`).
- `kcl/tpath/tpath.sh`, the section "Physical paths": the newest members, the style to follow (`isInside`: rc 3, nothing printed).
- `kcl/tdirectory/tdirectory.sh`: the header, how a static member is declared, its README.

## Part A: three members of `tdirectory`

| call | from | answer |
|---|---|---|
| `tdirectory.foldsCase DIR [NAMES]` | `_fold`, `jobFolds` | rc 0: DIR takes two spellings of a name that differ by case for one; rc 1: it does not; rc 3: not known, `RESULT` = `notdir` (DIR is no folder), `noname` (no name there to try it with) |
| `tdirectory.hasEntry PATH` | `_cfEnt` | rc 0: PATH's folder lists an entry of exactly this spelling (a broken link too); rc 1: it does not |
| `tdirectory.sameEntry P Q` | `_mvCase` | rc 0: Q is there, but is no entry of its own: it is the entry P under another spelling (case, a Unicode form, a short name, `prog` for `prog.exe`); rc 1: it is not (two hard links are two entries) |

Rules for all three:
- Empty argument, wrong number of arguments, a bad array name: rc 2, `RESULT=''`. **They never print**, in a subshell either, and never say `true` / `false`. `RESULT=''` on 0 and 1.
- `foldsCase`: NAMES is the name of an array with names of entries of DIR that the caller has already; without it the unit lists DIR itself (hidden entries too, a glob, no fork).
  The first name with a letter that has another case and that is still there decides. The other spelling in the list as well: rc 1. Else rc 0 when `DIR/OTHER` is there **and** is the same file (`-e` and `-ef`), rc 1 when
  it is not there. A name that is gone, a broken link, a name whose other spelling is there but is another file and not listed: try the next one (at most 16, then rc 3 `noname`). Never rc 1 out of doubt.
- Case is changed in ASCII only where the name has an ASCII letter (a Turkish locale makes another letter of `i`); a name with none (`ж`) by the caller's locale. A readonly `LC_ALL` must not end the call.
- `hasEntry`: today's way (a glob whose last character is a bracket expression, in the C locale) reads the folder's real names. Mind names ending in `]`, `\`, `^`, `!`, `-`, a newline, a multibyte character; PATH `/`, `.`, `..`, with a slash at the end:
  such a PATH names no entry of a folder: rc 2. Folder parts with glob characters are literal.
- The caller's `set -f`, `nocasematch`, `nocaseglob`, `nullglob`, `dotglob`, `failglob`, `extglob`, `globskipdots`, `GLOBIGNORE`, `IFS`, `set -eu` neither change the answer nor are changed (`local -` does not restore `shopt`; bash 5.1 to 5.3).
- `sameEntry`: both conditions of `_mvCase`, the pair of links included.

## Part B: kfm goes over (**only after the supervisor's word**: another session holds `fv.fm.sh`)
- `_fold` stays as kfm's own store (`FOLD[N]`, once per read) but asks `foldsCase` with the panel's names; rc 1, 2 and 3 are `0` as today. Its 0 without a probe for an incomplete read stays.
- `jobFolds`, `_mvCase`, `_cfEnt` go; no wrapper of the old names. `jobFolds`' callers: **only rc 1 means "does not fold"**; 2 and 3 are taken for "folds" (today every other status was "does not": this is the one intended change, it refuses more).
- kfm's functions answered in `REPLY` or by status and left `RESULT` alone; the new members set `RESULT`. For each call site: what `RESULT` holds before and after and why it is right (`local RESULT` where the function has no result of its own). This table is part of the report.
- `fv.fm/tests/001_Contract.sh`: none of the old names is defined.

## Tests
- `tdirectory/tests/043_NameCase.sh`, all three members, on every system: a folding and a not folding folder (whichever the system has; the other one through a seam or a skip that says so), the cases above, each under `set -eu` and in a subshell with nothing on stdout.
- What kfm's tests check of the old functions alone moves there; no expected value of 013, 019, 021, 024, 025, 026, 033 changes. If one would have to: stop and report.
- Mutants, each must make a test fail (on a copy in your scratch folder): rc 3 given as 1; `-ef` left out; the list not looked at; the C locale left out in `hasEntry`; the shopt not put back; in kfm the caller taking 3 for "does not fold".

## Rules
- bash 5.1 to 5.3 on Linux, macOS (folds), FreeBSD, Git-bash, MSYS2, Cygwin. No `local x=($(…))` or `local -a x=("$v")` (it loses CRs). A `read` needs the C locale (`tests/016_ReadLocale.sh`).
- Do not touch: any other unit, `kkore`, `kklass`, `docs/dev/**`, `CHANGELOG.md`, `kcl/README.md` (propose the texts). Never commit, push, stash, checkout or reset; other sessions work in this tree.
- Never run python with its program on stdin or `-c`: write a file. No `tail -f`. Delete nothing outside your scratch folder and the tests' own temporary folders. `bash ktests/tools/strays.sh list` at the end.
- The Bash tool collapses doubled backslashes: write such content with the Write tool.
- Tests here: tdirectory's new one, 038, 040, 042; with part B also `fv.fm/tests` 001, 013; `fv.fm/fileops/tests` 019, 021, 024, 025, 026, 033; `kcl/tests` 001, 015, 016, 017. At most two at a time, each under `timeout`, long ones in the background. Read the
  real rc of each. The new test also on MSYS2 (`C:\bin\msys64`) and Cygwin (`C:\bin\cygwin64`). No timings.
- ShellCheck as CI runs it: from the kbool root `eval "$(grep -E '^(BASE|STRICT)=' .github/ci/shellcheck.sh)"`, then `shellcheck -s bash -f gcc -i "$BASE,$STRICT" UNIT` (tests: `-i "$BASE"`); the program is
  `/c/Users/1/AppData/Local/Microsoft/WinGet/Packages/koalaman.shellcheck_Microsoft.Winget.Source_8wekyb3d8bbwe/shellcheck`.
- Something unclear or wrong here: take the reading that refuses more and changes kfm least, and say so.

## Report
Files; the call-site table; tests with their real results (a timeout is not a pass); mutants; where kfm's answer can differ from before; what is left.
