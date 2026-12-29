# Stage N5b: the hooks, the screen part and the jail leave the runner

Part of FM-N24 ([PLAN.md](PLAN.md) §3, §4), after [N5A_CARD.md](N5A_CARD.md). Everything stays **inside** `fv.fm/fv.fm.sh`; N6 then cuts the runner out as it stands. No behaviour of kfm
changes: no line on the screen, no file on the disk, no tool's arguments, no order of steps. One exception, the last step below (FM-N42), is a step of its own.

**What must be true at the end.**
1. No function outside the runner names one of its private arrays: the list `n5` in `fv.fm/tests/001_Contract.sh` is empty and goes, the screen functions are out of the runner's list `rn`.
2. No function of the runner calls anything of kfm's: neither the screen, nor the jail, nor long names, nor an engine. A second scan in 001 says so (below).

## 1. Core and kfm's own around it

| the core (goes to `tjob` in N6) | kfm's own (stays; the name the engines and tests use) |
|---|---|
| `_jnew [-s]` | `fv.fm.jobNew TITLE [-s]`: the box's state emptied, the hooks' arrays emptied, the title kept, then the core |
| `_jstage DIR` | `fv.fm.jobStage DIR`: the jail (`_jailD`) first, once per job as today, its `REPLY` words as today, then the core |
| `_jrun` | `fv.fm.jobRun`: the same rc and `REPLY` |
| `_jend` | `fv.fm.jobEnd`: the box closed where it is closed today (after a cancel of a running job, before the staging folder goes) |
| `jobAdd`, `jobSplit`, `jobScan`, the `_j*` calls of N5a | unchanged |

The order in `jobStage` today: `busy`, no open job, `notdir`, then the jail, then `mkdir`. A folder outside the jail that is busy or no folder gives the same word as before: look at who reads the word.

**`onWait`** (`_jonwait FUNC`, '' none). `_jrun` starts the first batch; if the job runs then and a function is set, it is called once and returns when the job is over; without one the core polls by itself (`_jread 1`). After the call the core looks at
its own state: a job that still runs is polled to its end by the core. kfm's function is today's branch of `jobRun`: an application that lives → `_jquiet`, `_jdlg`; else the loop with `JTICK` (a seam of the tests; it is kfm's, not the core's). It polls by a call of the core's
(today's `_jread 0` / `1`; keep the name).

**`onRemove`** (`_jonremove FUNC`, '' none), set before the staging folder is made, because the watchdog is forked there. `_jrm` calls `FUNC PATH` exactly where it calls `_lgCmd … rd` today: after `rm`, `chflags` / `chmod` and the second `rm`, only when something is still
there, and only after `_jsafe` said yes again. The watchdog must have it too. (PLAN §3 says "first"; today's order stays, the plan will be corrected.)

## 2. The screen part

`_jdlg`, `_jfit`, `_jbox0`, `_jshow`, `_jset`, `_jsrc`, `_jtick`, `_jquiet`, `_appIdle`, `_appRead`, `_cover`, `_covGet` use calls of the core and state of kfm's own (`__FV_FM_JB`, an associative array):

* **The box's own**: `dlg`, `t0`…`t2`, `s0`…`s2`, `redo`, `rsz`, `drawn`, `last`, `epolls`, `pcur`, `title`, `late`, `say`, and `JSY` by batch number. Look at each other key of `JR` whether the core or the box writes it: what only the box reads and writes goes, what the core writes
  (`more`, `act`, `n`, `dw`, `tw`, `sj`, `m0`, `wn`, `wm`, `q`, `b`, `ents`, `cur`) stays and is asked.
* **What the box asks**: one call that gives all it needs for one drawing (`_jstate`: the values into variables of the caller named in its comment, or a documented set of `RESULT…`), not ten `_jget` in a row: `_jshow` runs up to ten times a second, `_jtick`, `_appIdle` and
  `_appRead` at each poll. `_appIdle` and `_appRead` run also when there is **no** job, at every idle tick: there one cheap question (`_jrunning`), no loop, no fork.
* **`_cpFinish`** empties `JR[cur]` and `JR[pcur]` so that `Placing…` shows although cp's last line still stands: it becomes one call of kfm's (`_jbsay TEXT`): the text is shown until a progress line comes that is newer than the call.
* `delItems`, `_mvDel` (`say`), `_count`, `_lgView` (`late`): the same call or one beside it.
* The words `Scanning…`, `Verifying…`, `Counting…` are the box's, by the kind of the batch the core tells.

## 3. Three hooks in the batch's process

`jobAdd` takes `-P FUNC`, `-p FUNC`, `-q FUNC` (no such function: rc 2; `-q` without `-c`: rc 2). `_jstart` calls them, in this order, which is part of the contract:

`_jtell` → **`-P`** (every fd of kfm still open) → the fds closed but `-c`'s → stderr and stdin set → **`-p`** (an fd opened here reaches the tool) → `-c`'s folder entered, its operands held (`_jcd`) → **`-q`** → the output → the tool.

Each is called `FUNC B ARGV [FD]`: the number of the batch, the operands' array by name (it may take some out), for `-q` the fd of the folder. A status that is not 0: the tool is not run, 125, as today. What it prints is the batch's message, as today.

* `_jmsrc` is a `-P`, `_jmsrd` a `-p`, `_jcdin` a `-q`. Which batches get which: those for which they do something today (`JCS`, `JCU`, `JCR` set), no other. Today `_jmsrc` and `_jmsrd` run for **every** batch and return at once: make sure of the "at once", then give them to the others no more.
* `_jcd` no longer knows `JCR`; `_jcdin` no longer reads `JR`: B is its argument, the staging folder's name comes from `_jget stage` (in the batch's process: no fork).
* `__fvm_sp`, which `_jmsrd` sets and `_jcdin` reads through `_jstart`'s local, becomes a variable of kfm's own, set in the batch's process only.
* `JCR`, `JCF`, `JCS`, `JCU` are kfm's by batch number, written after `jobAdd` as now: **before the batch can start**. A work function adds batches while the job runs: is the array always written before `_jgo` reaches that batch? Show it for `_cfB`, `_mvAdd`, `_mvDw`, `_mvRw`.
  They get names that do not look like the runner's.
* `__fvmc_sh`, `__fvmc_id` (read by the hooks from the engine's locals): the batch's process is forked under them, so they are there. Say it in the hooks' comments; no new name of the core may hide them.

## 4. What the engines still read of the runner's settings

`JPF`, `JPV`, `JMN`, `JMB`, `FDP`: each site looked at. "Has find `-printf`" and "has stat …" become questions with an rc; a limit an engine only borrows becomes its own constant with the same value; a path made of `FDP` and a held fd is `_heldAt`. The tests' seams that set them stay.

## 5. Last, by itself: FM-N42

`_jmoved`, when it has followed the staging folder, tells the watchdog (`s PATH`), so that a kfm that dies then leaves no `.kfm-job-…` behind. Not followed: nothing is told. The watchdog takes the folder of PATH for the target folder: say in the comment why that is safe (`_jmoved` has looked at the
folder, no link, with the job's own in it). A test: the folder moved, `_jmoved`, kfm killed outright, the staging folder gone from the new place; and a mutant.

## Watch
As in N5a: `REPLY` / `RESULT` of every changed call (the table of sites), dynamic scope, no fork in a poll, no new call per line or entry, every safety condition kept (`_jsafe`, `_jrm`, `_jail*`, `_jcd*`, `_jcdin`, `_jup`, `_jmsrc`, `_jmsrd`, `_jkill`). And:
* **The hooks decide what is deleted and replaced.** A hook that is not called, called too late, with another batch's number, or whose rc is lost, is data loss that no screen shows. For each of the three: a test that the tool is not run when it says no, and that it is called for the right batch when batches are added by a work function.
* **`set -e` and `local -`**: `_jrun` calls a function given by name; its rc must not end the shell.
* A cancel inside the box, a resize in the middle of a run, a box that cannot be made, the end of the keys (`__FV_VW_EOF`), the job that ends within `late`: the paths of `_jdlg` / `_jquiet` stay as they are, step by step.
* No expected value in a test changes, but for tests that name the inside. One that would have to: stop and report.

## Tests
* 001: the list `n5` gone; `rn` without the screen. **The second scan**: in the body of each function of `rn`, every `fv.fm.` name is one of `rn`, and every `__FV_FM_` name belongs to the core; what N6 has to replace (`_join`, `_jlate`, a mark, …) stands in a short list there by name, with "N6". Nothing in that list that is no more.
* 021: `-P`, `-p`, `-q` each by itself: order, fds (one open in `-P`, closed in `-p`; one opened in `-p` that the tool has), an operand taken out, rc not 0, without the function; `onWait` that returns early (the core finishes), `onWait` for a job that is over at once (not called); `onRemove` called only when `rm` left something, not when `_jsafe`
  says no, and in the watchdog; the jail asked once.
* Mutants (on a copy, `fv.fm/tests/mutants.sh LISTFILE`): each hook not called; `-P` after the fds are closed; `-q` before the operands are held; a hook's rc lost; B off by one; `onRemove` before `_jsafe`; `onRemove` not known to the watchdog; the jail not asked, asked twice; `onWait`'s early return taken for the end; `_jbsay` never replaced by a newer
  line; `_jmoved` does not tell the watchdog, tells it when it did not follow.

## Rules
As in N5a, "Rules". Files: `kcl/fv.fm/**` only. A first full pass of `fileops` before the change, targeted tests after each step (order of the sections: 3, 1, 2, 4, 5), all of `fileops`, `fv.fm/tests` 001, 007, 013, 037 and 021 on three runtimes at the end.

## Report
Files; the table of sites; what is left for N6 (the short list); tests with their real rc; mutants; anything found on the way that is wrong today (told, not changed).
