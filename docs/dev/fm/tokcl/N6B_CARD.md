# Stage N6b: `tjob` meets the rules of the library

Base: N6a committed (kcl 3d6c2f1) and its critic's findings settled. The tests' move and the manual are a stage of their own,
[N6C_CARD.md](N6C_CARD.md): here the design changes, there the place.

Read first: kcl/README.md 1.1–1.10; `tjob.sh` "The API"; `tjob/README.md`; this card. Files: `tjob/**`, `fv.fm/**`. No other unit changes.

## 1. Answers in `RESULT`

* A value: `RESULT`, rc 0. A miss: rc 1, `RESULT=''`. A malformed call: rc 2, `RESULT=''`, nothing changed. Nothing is ever printed by a call.
* **`REPLY` is kept by every public call.** Private functions may go on answering each other in `REPLY`; then the public one saves it.
* The predicates (`isOpen`, `isReady`, `isRunning`, `isCancelled`, `isStage`, `isHere`, `held`, `heldTells`, `findPrints`) and the calls that have
  nothing to say (`onWait`, `onRemove`, `keep`, `moved`, `state`, `work`, `workAdd` apart from its number, `progress`, `progressBase`, `poll`, `cancel`, `live`, `tool`)
  keep both `RESULT` and `REPLY`.
* **A failure never leaves a word in `RESULT`** that somebody could take for a path (`stage` said `busy`, `notdir`, `mkdir`; `end` said `kept`, `refused`, `stuck`):
  the word is asked for by `tjob.get why`. It is the last failed `stage`'s or `end`'s, `''` after one that worked; it stays after `end` as the results do.

| Call | rc 0: `RESULT` | else |
|---|---|---|
| `new` | kept | 1 a job is open; 2 malformed |
| `stage T` | the staging folder | 1, `why`: `busy`, `notdir`, `mkdir` |
| `add`, `workAdd` | **the batch's number** | 2 |
| `batches` | the first batch's number (none made: the next one's; `count` tells how many) | 2, **nothing added** (all checked before the first) |
| `split` | the number of batches; the starts in `TJOB_SPLIT` | 2 |
| `scan` | the first failed scan batch's status, or 0 | as now, `RESULT=''` |
| `run` | how many tools failed | 1 cancelled, 2 stopped, 3 no open job: `RESULT=''`; for 2 `tjob.get fail` |
| `end` | kept | 1, `why`: `kept`, `refused`, `stuck` |
| `get KEY` | the value (`''` can be one); new KEYs `why`, `fail` | 2 |
| `count`, `silent`, `sink`, `folder`, `hold`, `heldAt`, `heldRef`, `heldNum`, `heldPath` | the value | 1 where there was `REPLY=''` |

If the code shows a row to be wrong, keep the data safe, choose, and say so in the report.

**The call sites in kfm, one by one, by hand.** kfm keeps `RESULT` alive over calls that answered in `REPLY` until now, so a mechanical exchange of
the two words is a fault by itself. For each site of a call that writes `RESULT` now: what was in `RESULT` before, who reads it after, what was done.
This table is the report's main part (a file in scratch, `sites.tsv`) and the critic's first task. The same for a site that relied on the call
to overwrite `REPLY`: it is kept now, so a read of `REPLY` after it gets something old. A scan by a script for both, not by eye alone.
kfm's own `jobNew`, `jobStage`, `jobRun`, `jobEnd` keep their contract (`REPLY`), and so do their callers.

## 2. The caller's MARK

`tjob.new [-s] [-m MARK]`: `.MARK-job-PID-N`, the folder in it `.MARK-mf-…`, `MARK: …` in the messages. ASCII letters, digits, `_`, `-`, not first a `-`,
1 to 32 characters; else rc 2. Default `kcl`. kfm gives `kfm`: **no name on the disk and no message of kfm's changes** (a test compares).
Every guard that lets something be removed (`isStage`, the watchdog's) asks for the name with this job's own MARK, never for `.*-job-*`. The watchdog has it
from its start. The entry of the environment by which the sweep finds the tools is the unit's own: `__TJOB=…` instead of `__KFM_JOB=…`, not made of MARK.

## 3. Malformed calls: rc 2, nothing changed, nothing printed

* An array given by name: no name of a variable; no array; ITEMS with a hole or, for `scan`, a path that is not absolute; a name that is one of the called function's
  (or of a function's below it) own locals. Say in the README which names a caller must not use: all of `__tj*`, `__TJ_*`; so the test is one pattern.
* `state ARR`: ARR no associative array, or such a name (FM-N44 d).
* `stage T`: a relative T is a DIR like any other **if** everything below holds it by an absolute path; else rc 2. Find out which is true today, and test it with a `cd`
  between `stage` and `end` and with the shell killed after a `cd`: nothing may be removed elsewhere, nothing may stay.
* `add -c DIR FD`: an FD that is not open, or not on a folder. `-w` too long for a number. `-o FILE` in a folder that is not there may stay the batch's failure.
* A call in a wrong state keeps its rc. **`cancel`, `poll`, `progress`, `progressBase` and every other call without an open job** do nothing: rc 0 for `cancel`
  (a clean-up may call it at any time), and no phantom job (critic of N6a: `cancel` before the first job ends a shell under `set -u`,
  and without `-u` it leaves the state `cancel`, so that the next `new` says 1). A test calls each public call with no job yet and after `end`, with and without `set -u`.
* `poll` without its argument is `poll 0`; another word than 0 or 1: rc 2.
* Names with LF, a leading `-`, `*`, spaces, a CR, and no UTF-8: they are data everywhere; a test for each of `stage`, `scan`, `add -c`, `add -o`, `sink`.

## 4. A hook that does not return (FM-N44 d)

`exit 0` in a `-P`, `-p` or `-q` gives the batch the status 0 although the tool never ran. The batch's process ends with 125 then, whatever the hook's `exit` said (an EXIT trap round the call, taken
off before the `exec`: a caller's own traps must not come in by it). The same for a function that ends by `set -e` or `${x?}`. The README's sentence "It must return" goes.

## 5. `add` tells the number (FM-N43 c)

kfm's engines take it from there: what they note of a batch (BTF, BLF, BSP, BMN …) they note after an `add` with rc 0, by its number. No `tjob.count` before an `add` is left.

## 6. Tests

* `tjob/tests/001`, `002` and new files there (`003_Calls`: the table of §1 row by row, with both variables before and after; `004_Malformed`; `005_Hooks`; `006_Mark`). They load no `fv.*`.
  The core of 021 stays where it is until N6c; it is only fitted to the new answers.
* kfm: names on the disk and messages as before; every file of `fv.fm/fileops/tests`, and of `fv.fm/tests` 001, 007, 031, 034, 037.
* Random jobs, the old unit's kfm against the new one's, as in N5b: the harness of that stage is in the scratch folder if it is still there; the same trees, rcs, messages.
* First the harness (critic of N6a): `tjob/tests/001`, `002` and the new files read `FM_TJOB_FILE`, else every mutant of `tjob.sh` "survives" there; they load the copy whole
  (`kbool.sh` first, then the copy as the unit: a mutant of its head counts too). In `fm_testlib.sh` the head's lines stay dropped: `mutants.sh` says `[head: not loaded]` for a mutant that changes only those.
* Mutants: at least each guard of §2, each row of §3, the trap of §4, and one `RESULT` / `REPLY` slip in each engine (delete, copy, conflicts, move across, compare).
* ShellCheck as CI does it. Git-bash all of the above; MSYS2 and Cygwin 021 and `tjob/tests`. Only the files named; no timings.

## 7. Report

`sites.tsv` and what was found with it; the choices the card leaves open; tests with their rc; mutants; what was not checked. English, short.
