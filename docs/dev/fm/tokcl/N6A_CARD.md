# Stage N6a: the runner moves to `kcl/tjob`, as it is

Part of FM-N24 ([PLAN.md](PLAN.md) §3, §4), after [N5B_CARD.md](N5B_CARD.md). **Only the place and the names change.** No line of a moved body is improved, shortened or corrected on the
way; a fault found is told, not fixed. What makes a library of it (RESULT, `-m MARK`, malformed calls, a manual, tests of its own) is N6b.

**What must be true at the end**
1. `kcl/tjob/tjob.sh` holds the functions of the list `rn` in `fv.fm/tests/001_Contract.sh` and their variables (`rv`); `fv.fm.sh` holds none of them, and no copy.
2. A machine says that nothing else changed: the script below, given the `fv.fm.sh` of before, makes the bodies in `tjob.sh` and in the new `fv.fm.sh`, byte for byte (but for the exceptions of §2, which it lists).
3. `tjob` loads without any `fv.*` unit.

## 1. The move is made by a script

Write it to scratch (awk or bash; a python file is allowed, `python FILE </dev/null`, never `-c` or stdin) and keep it: it is the proof. It takes the old `fv.fm.sh` and one table (old name, new name), cuts the
runner's functions with the comments that belong to them, renames in them, renames the calls and names in what stays, and does the same to the tests. What cannot be made by the table is a patch of
its own, a few lines, shown in the report. Then a second, independent check: each function of the old unit (`declare -f` in a shell that has loaded it), renamed by the table, against `declare -f` of
the new two units: equal, or on the list of §2.

**The table.** Public (functions `tjob.NAME`):

| now | then | now | then |
|---|---|---|---|
| `_jnew` | `new` | `_jbusy` | `isOpen` |
| `_jstage` | `stage` | `_jready` | `isReady` |
| `_jrun` | `run` | `_jrunning` | `isRunning` |
| `_jend` | `end` | `_jcut` | `isCancelled` |
| `_jread` | `poll` | `_jget` | `get` |
| `_jcancel` | `cancel` | `_jcount` | `count` |
| `jobAdd` | `add` | `_jstate` | `state` |
| `jobSplit` | `split` | `_jsilent` | `silent` |
| `jobBatches` | `batches` | `_jprog` | `progress` |
| `jobScan` | `scan` | `_jbase` | `progressBase` |
| `_jwork` | `work` | `_jworkAdd` | `workAdd` |
| `_jkeep` | `keep` | `_jmoved` | `moved` |
| `_jonwait` | `onWait` | `_jonremove` | `onRemove` |
| `_jsink` | `sink` | `_jmfd` | `folder` |
| `_jlive` | `live` | `_jtool` | `tool` |
| `_jsafe` | `isStage` | `_jpf` | `findPrints` |
| `_hold` | `hold` | `_held` | `held` |
| `_heldAt` | `heldAt` | `_heldFd` | `heldTells` |
| `_heldRef` | `heldRef` | `_heldNum` | `heldNum` |
| `_heldp` | `heldPath` | `_jcdok` | `isHere` |

Everything else private: `fv.fm._jXYZ` → `tjob._XYZ` (`_jdog` → `tjob._dog`). kfm's `jobNew`, `jobStage`, `jobRun`, `jobEnd` keep their names and call `tjob.new` …; every other call goes to `tjob.*` directly, no wrapper left.

Variables: read by others, `JRC` → `TJOB_STATUS`, `JL` → `TJOB_LINES`, `JLB` → `TJOB_LINES_BATCH`, `JSP` → `TJOB_SPLIT`, `JE` → `TJOB_ENTRIES`, `JZ` → `TJOB_BYTES`, `JX` → `TJOB_MOUNTS`. Private: `__FV_FM_JR` → `__TJ_JOB`, the others `__FV_FM_J…` → `__TJ_…` (the `J` goes),
`__FV_FM_FDP`, `_HP` → `__TJ_FDP`, `__TJ_HP`. Locals `__fvm_…` → `__tj_…` in the moved functions only. First let the script look for collisions: two old names with one new name; a new name that is anywhere in kcl, kkore or kklass already.

## 2. The exceptions, all of them

* `fv.fm._join` in `_jstage`: a private `tjob._join` with the same line.
* `_jlate` is used by the runner and by kfm's box: `tjob._late`, and kfm keeps its own, `fv.fm._late`.
* The unit's head: `kk.unit`, `kk.settings` (the locale, as `fv.fm.sh` and `tformat` have it), `kk.uses kklass_pascal tpath kproc` as needed; the declarations in the form they have (`declare -g…` and `X+=()`: a second `source` changes nothing, an image holds them).
* `kk.uses … tjob` in `fv.fm.sh`, at the start. (Loading it at the first job is not done: a unit that cannot be loaded in the middle of a session would be one more way to fail.)

Names on the disk and in the messages (`.kfm-job-`, `.kfm-mf-`, `kfm: …`, `__KFM_JOB`) stay in this stage. Anything more: stop and report.

## Watch
* **Dynamic scope is the risk of this stage.** A runner's local that is `__tj_x` now hides nothing of kfm's any more, and is seen by nobody who asked for `__fvm_x`. By a rough scan (`scratchpad/rnuse.awk`, 2026-12-29) only `_jfrz`, `_jgone`, `_jrecs` and `_jsweep` use a name they do not declare, each its
  caller's in the runner. Do that scan again, by a script that understands `local -n`, `for` and `read`, in **both** directions: no function of kfm's uses a `__fvm_` name that only a runner's function up the stack declared (hooks, `onWait`, `-l` functions, work functions, `_jcdin` through `_jcd` above all).
* **Names given by name.** `jobAdd`'s hooks get `ARGV` = the name of the runner's local array (`__tj_a` now): the comments say so, kfm's hooks have no local of that name. `jobScan ITEMS`, `_jstate ARR`, `jobSplit`: a caller's array may be called `__fvm_…` now, no longer `__tj_…`.
* **Order in the file.** The watchdog and the batch's process are forks: a function defined later than the fork is not there. Images on, off and lazy: `KBOOL_IMAGE` and `KBOOL_IMAGE_LAZY` (never into the user's cache: a folder of your own).
* `RESULT` / `REPLY`: nothing changes in this stage, `REPLY` stays the runner's answer.
* `kcl/tests` have lists of units and lints (`kcl_units.sh`, 001, 015–017), the kcl README a table of units, `ktests` and CI lists of suites: a unit has to be in all of them; look at what commit of `tformat` touched (`git -C kcl log -- tformat`).

## Tests
* The tests' names go by the same table and script. **No expected value changes.** 021 stays in `fv.fm/fileops/tests` in this stage; so do 019, 022, 023. A mutant list with old names goes by the table too.
* 001 of `fv.fm`: the two scans become scans over two files: `fv.fm.sh` names no `__TJ_` and no `tjob._…`, writes no `TJOB_…`; `tjob.sh` names nothing of `fv.*`. None of the old names is defined any more.
* `tjob/tests/001_Contract.sh`, like the other units' (`set -eu`, a second `source`, readonly `LC_ALL`, nothing printed at load), and one test that loads only `tjob`: new, stage, add, run, end, a tree copied, the folder gone.
* `tjob/README.md`: a page that says what it is, that its contract is being made (N6b), and the table of calls from kfm's README, which points here now.
* Mutants of 021 again on the new unit (`fv.fm/tests/mutants.sh`; it changes one unit file by a hook, `FM_UNIT_FILE`: find out how it can change `tjob.sh`, and say so).
* At the end: all of `fileops`, `fv.fm/tests` 001, 007, 013, 031, 034, 037, `tjob`, `kcl/tests`, and 021 on Git-bash, MSYS2 and Cygwin.

## Rules
As in [N5A_CARD.md](N5A_CARD.md), "Rules"; files: `kcl/tjob/**`, `kcl/fv.fm/**`, the lists of units named above.

## Report
The script and the table (where they are), the patch beside them, the result of the second check, both directions of the scope scan, what the lists of units needed, tests with their real rc, mutants, whatever was found wrong and not changed.
