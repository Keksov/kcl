# General functions of kfm into kcl (ledger FM-N24)

**Status:** plan, revision 2 (2026-12-28): a critic's round taken in (§8), the owner's answers in §7. Stages N0 and N1 are written. No code before the split of kfm's test suite is committed
(after bookmarks B4). Then this plan is compared with the `fv.fm.sh` of that day: line numbers here are of the working tree
of 2026-12-27 (11 662 lines) and will move.

**Task** (the owner, 2026-12-26): move all six groups at once; kfm is rewritten onto them and its own copies go. "At once" here:
stages with a commit each, but one release to `main`, on the owner's "go".

**Not in it:** panels, menu, dialogs, copy / move / delete themselves, the names longer than the runtime's (FM-N31), the jail
(`KFM_JAIL`), new abilities of the runner (archives K0). No behaviour of kfm changes: a stage that changes a line on the screen or a
file on the disk is wrong. Two small exceptions, both in §2: which folders of PATH are searched, and quick search's test for case.

## 1. What is there

| group | in kfm today | outside users of it today |
|---|---|---|
| 1 numbers for people | `_commas`, `_short`, `_bytes`: 28 lines | — |
| 2 the real tool on PATH | `_toolPath`; the walk in `_sortz`; `tdirectory._statsFind` | tdirectory |
| 3 physical paths | `_canon` + `_mnt` (mount table), `_phys`, `_walk`, `_root`: about 190 lines | — |
| 4 names and case | `_fold`, `jobFolds`, `_mvCase`, `_cfEnt`. `_cfAs`, `_cfIs` stay in kfm: they are about `prog` answering for `prog.exe`, not about case | — |
| 5 tree compare | `jobManifest`, `_mfw`, `mfCompare`, `_mcw`, `mfWhy`, `_alias`: about 430 lines | — |
| 6 job runner | 45 functions, about 750 lines; also `_jsink`, `_jmfd`, `_jwork`, `_jprobe` (they stand among the compare, but the runner and the copy use them) and `_hold`, `_held`, `_heldp`, `_jfd`, `_jtool` (among the delete); its screen part, about 200 more, stays | fv.video's `_alive`, `_ppid`, `_mine`, `_fdclose` are used 26 times |

Measured in the source (2026-12-27):

* The runner's core calls its screen part in five places only: `jobRun` → `_jdlg`, `_jquiet`; `jobEnd` → `_jbox0`;
  `_jline` → `_czl` (the count's lines); `jobStage` → `_jailD`. `_jrm` calls `_lgCmd` (long names).
* The other way it is tied much more: copy, move, delete, conflicts and count read or write the runner's arrays (`JR`, `JO`, `JRC`, `JL`,
  `JCD` …) in some 240 places.
* The guards of copy and move run **inside the batch's process**, between the fork and the tool: `_jmsrc`, `_jmsrd`, `_jcdin`. They
  take operands out and change folders. They are kfm's and stay there; the runner needs hooks for them, at three points (§3).
* The engines steer the runner: a cancel in a copy's finish must **keep** the staging folder (`JR[fin]`), a target folder that was renamed
  meanwhile is followed (`JR[T]`, `JR[stage]`), a batch's output goes to a file (`JOF`, five places), a dozen callers run work of
  their own in the job's polls (`_jwork`) and add batches from inside it, `VAC` and `JSD` are set through dynamic scope.
* Tests: 021 names the runner's inside 708 times, 022 223 times, 023 202, 019 142.

## 2. Where it goes

| group | unit | members (public) |
|---|---|---|
| 1 | new `tformat` | `tformat.thousands N` `1,234,567`; `tformat.fileSize BYTES` `1.1 MB`; `tformat.fileSizeFull BYTES` `1,234,567 bytes (1.1 MB)` |
| 2 | `tpath` | `tpath.findTool NAME [PATHLIST]`: the first executable NAME, Windows' System32 and SysWOW64 passed over; `tpath.toolPath [PATHLIST]`: the list with those folders last when its first `find` lies in one |
| 3 | `tpath` | `tpath.getPhysicalPath DIR`; `tpath.getRuntimePath PATH` (`_canon`); `tpath.isInside DIR BASE`; `tpath.physicalAncestors DIR ARR`; `tpath.driveRoots ARR`; `tpath.isRoot DIR` |
| 4 | `tdirectory` | `tdirectory.foldsCase DIR [NAMES]`; `tdirectory.hasEntry PATH` (an entry of exactly this spelling); `tdirectory.sameEntry P Q` (Q is P under another spelling) |
| 5 | new `ttreecmp` | `ttreecmp.read ITEMS M`, `ttreecmp.compare [-a MAX] A B P`, `ttreecmp.why` |
| 6 | new `tjob` | §3 |
| helpers | new `kkore/kproc` | `kproc.alive PID`, `kproc.parent PID`, `kproc.isChild PID`, `kproc.closeFds [KEEP]` |

Why so:

* **Group 2 not into `ktool`.** ktool finds a *GNU* build and runs each candidate's `--version` once. Here it is any `find` or
  `sort` that is not Windows', without a fork. tdirectory loads tpath already, so nothing new is loaded.
* **kproc.** `tjob` must not load `fv.video` (4 000 lines of terminal) for four small functions, and a third copy is what this move is to
  end. fv.video goes over to them; its own four go. If its start gets measurably slower, they stay there and kproc is dropped for private
  copies in tjob: decided by the bench, not by taste.
* **Return values** by kcl README §1: `RESULT`, rc 1 and `RESULT=""` for a miss, rc 2 for a malformed call, nothing printed. kfm's functions
  answer in `REPLY` and many callers keep `RESULT` alive over them. Every call site is therefore looked at, not replaced by a pattern:
  a lost `RESULT` is the likeliest fault of this whole work, and the critic is told so.
* **"Not known" is never rc 2** (that is a malformed call) and never looks like "no". `isInside` and `foldsCase`: rc 0 yes, 1 no, 3 not known, with
  the reason in `RESULT` (`deep`, `notdir`, `path`). Every safety check goes on only on the one answer that allows it: the jail on 0,
  "into itself" and "never delete" on 1; and `jobFolds`' caller takes 3 for "folds".
* **The new predicates never print.** tpath's older ones print `true` / `false` in a subshell; in a batch's process that would land among
  the tool's messages. Every moved function is tested in a subshell, with nothing on stdout.
* **One rule for the PATH walk**, where the three of today differ (a trailing slash, an empty entry): slashes at the end do not count; only
  absolute folders are searched, as in ktool (no program out of the current folder). An intended change, recorded in the CHANGELOG.
* **One rule for case**: the other spelling is there **and** is the same file (`-e` and `-ef`). Quick search asks `-e` alone today; where inode
  numbers are made up it may then stop folding. That is the safe side for a search.
* New units meet the kcl contract: `NNN_Contract.sh` under `set -eu`, a README, readonly `LC_ALL`, lints 014–017, no `read` outside the C locale.

What the library adds to the moved code: bad arguments (`thousands` of `x` or of a negative number; sizes past 2^63), names with LF, a
relative BASE. kfm never passes these; a library is asked for them.

## 3. `tjob`, the runner

```
tjob.new [-s] [-m MARK]              tjob.run
tjob.stage DIR                       tjob.poll [BLOCK]        one step
tjob.keep [0|1]                      tjob.cancel
tjob.moved DIR                       tjob.end
tjob.hold PATH / tjob.held PATH FD   tjob.get KEY / tjob.status B
tjob.sink                            tjob.onWait FUNC         who drives the polls of a run
tjob.split / batches / scan          tjob.onRemove FUNC       before the staging folder goes
tjob.work FUNC                       tjob.tool OUT TOOL ARGS… one call outside the list
tjob.add [-w W] [-c DIR FD] [-k] [-o FILE] [-i] [-l FUNC] [-P F] [-p F] [-q F] [--] TOOL ARGS…
```

* **The screen stays in kfm.** `tjob.run` polls by itself (kfm's headless way). With `onWait` it calls the function, which returns
  when the job is over: kfm's is today's `_jquiet` and `_jdlg`, polling with `tjob.poll 0` from Idle and GetEvent. The box's texts
  (`JR[say]`, `JR[late]`, `JR[cur]`, `JSY[b]`) become arrays of kfm's own, by batch number.
* **Three hooks in the batch's process**, since kfm's guards need three different moments. The order is part of the contract:
  `-P` (all fds still open: `_jmsrc`) → fds closed → `-p` (`_jmsrd`; an fd opened here reaches the tool) → `-c`'s folder entered, its operands
  held open → `-q` (`_jcdin`) → output redirected → the tool. Each gets the operands' array by name and may take some out; a status
  other than 0: not run, 125. Their data are kfm's arrays, by batch number (`JCR`, `JCF`, `JCS`, `JCU`).
* **`tjob.hold` / `held`** own the state behind `-c DIR FD`. On macOS an fd of a folder does not name it, and the kept physical path decides.
* **`tjob.keep`**: a cancel leaves the staging folder to `tjob.end` (a copy's finish). **`tjob.moved`**: the target folder has a new path; the
  staging folder is followed only if it is the same one. Both with mutants: without them a late entry in the target passes for a placed one.
* **`-i`**: an inner batch (a scan, a stat): its failure is not counted, does not stop a `-s` job, no `stdbuf`. **`-l FUNC`**: its lines go
  to FUNC (the count). **`tjob.work FUNC`** runs FUNC in parts in the polls; it may add batches. `tjob.add` elsewhere refuses while the job runs.
* **`-o FILE`** with `tjob.sink` (a fresh file in the staging folder) is needed today; K0 adds only a private folder.
* **`tjob.onRemove`**, set before `stage`, because the watchdog forks there: called when `rm` has left something, for kfm's long names (Windows' tools).
* **The jail** is asked by kfm before `tjob.stage`, once per job as now (S8, FM-N2).
* **Names on the disk and in messages** come from `-m` (`kfm`: `.kfm-job-PID-N`, `kfm: …`; default `kcl`). The removal guard (`_jsafe`) keeps
  all its conditions: own `mkdir`, the name, no link, the same parent folder.
* **The caller's USR1 trap** is put back at the end (today it is lost).
* **State**: arrays `__TJ_*`, private. Given out: `tjob.get` (entries, lost lines, number of batches, the staging folder) and the documented
  read-only arrays `TJOB_LINES`, `TJOB_LINES_BATCH`, `TJOB_STATUS`, `TJOB_SPLIT`, `TJOB_ENTRIES`, `TJOB_MOUNTS`.
* **One job at a time** in a shell, as now: question 1.
* **Later users** (plugins PLAN §3.6): `tjob.stage "$TMPDIR"` gives a private folder once the jail is out, one per job; a locale per batch works by
  `env LC_ALL=…` as the tool; K0 has to add a second folder and "no question on the terminal". `tjob.add` parses its options in one
  place: no signature has to change.

`ttreecmp.read` needs an open job **with a staging folder** (its `find` and `stat` write there; its own work runs as `tjob.work`). `ttreecmp.compare` works without one,
also on arrays that a caller filled: archives compare an unpacked tree with an archive's listing this way. P (what was placed) is required; `-` says "all of B": left out, it
would silently mean "nothing placed" and no item would ever be complete, as today. `-a MAX` limits the checks for two names of one
file (kfm: 0 after a copy, none in a move's delete).

## 4. Stages

Each: a commit, the targeted tests on the laptop, CI on `perf`. C: a core stage, a worker (Opus) and an independent critic.

| stage | content | C |
|---|---|---|
| **N0** | FM-N23: **cause found and fixed 2026-12-28** (ledger): a read of `/proc/PID/environ` of a native program with more than 1.5 MB at its environment is a fatal error of the Cygwin runtime in the reader (129, "Hangup"). kfm's sweep and `tpipe._ptOrphans` read programs from outside the runtime's own folder in a child now | — |
| **N1** | **done 2026-12-28** (kcl 1eaf30c, full CI 52289679420 green on 16 rows) ([N1_CARD.md](N1_CARD.md)): group 1 `tformat`; group 2 in tpath; `_sortz`, `tdirectory._statsFind` and kfm's start go over | — |
| **N2** | **done 2026-12-28** (full CI 52397634186 green on 16 rows) ([N2_CARD.md](N2_CARD.md); critic: ledger FM-N36): group 3 in tpath, with the mount table; test 019's part moves. The jail and S6 / S7 (into itself, never delete targets) stand on it: a wrong "no" is data loss | yes |
| **N3** | **done 2026-12-28** (full CI 52397634186 green) ([N3_CARD.md](N3_CARD.md)): group 4 in tdirectory | — |
| **N4** | **done 2026-12-29** (full CI 52397634186 green on 16 rows) ([N4_CARD.md](N4_CARD.md); critic: ledger FM-N39): `kproc` in kkore, with the sweep for an entry of the environment (the one reader of `/proc/*/environ`, in a child on the Windows runtimes: `fv.fm._jsw` and `tpipe._ptOrphans` go over to it); fv.video goes over to it; bench of `fv`, `fvserve`, `kfm` before and after | — |
| **N5a** | **done 2026-12-29** (kcl a653c2e, full CI 52416075435 green on 16 rows) ([N5A_CARD.md](N5A_CARD.md); critic: ledger FM-N43): **inside** `fv.fm.sh`, runner and compare: what the engines do by writing into the runner's arrays becomes calls (`keep`, `moved`, `hold`, `sink`, `work`, `-o`, `-i`, `-l`, the options of scan and compare) | yes |
| **N5b** | **done 2026-12-29** (kcl 15b16c2, full CI 52441323984 green on 16 rows) ([N5B_CARD.md](N5B_CARD.md); critic: ledger FM-N44): inside `fv.fm.sh`: the three hooks, `onWait`, `onRemove`; the jail and the box out of the core. After it nothing outside touches a private array: a test looks for it | yes |
| **N6a** | **done 2026-12-29** (kcl 3d6c2f1, CI 52467861819, the kfm set, green on 16 rows) ([N6A_CARD.md](N6A_CARD.md); critic: ledger FM-N45): `kcl/tjob`: the cut part moves out as it is, by a script; a machine compares the bodies | yes |
| **N6b** | **done 2026-12-30** (kcl 8faca2b, f46e338, 30e8ac9, 1c699e9; CI 52609857134, the kfm set, green on all rows) ([N6B_CARD.md](N6B_CARD.md); critic: ledger FM-N46): `tjob` meets the rules of the library: answers in `RESULT`, `-m MARK`, malformed calls, a hook that exits, `add` tells the number | yes |
| **N6c** | **done 2026-12-30** (kcl e37ce1f, the same run; the bench: §5) ([N6C_CARD.md](N6C_CARD.md)): test 021's core part moves to `tjob/tests`; the manual; the bench | — |
| **N7** | **done 2026-12-30** (full CI 52695414957 green on 16 rows) ([N7_CARD.md](N7_CARD.md)) `kcl/ttreecmp` in the same way, two commits: N7a the place (**done**, kcl b8aafb5), N7b the contract, the tests (022's part) and the manual (**done**, kcl 2b75ffa, a06df07; critic: ledger FM-N47; FM-N48 on the way) | yes |
| **N8** | **done 2026-12-30** (kbool 21af6e9, kcl e59606b; full CI 52695414957 green on 16 rows, the second tries: ledger FM-N55): READMEs, CHANGELOG, kfm's Internals, the bench (§5). On the way, found by the bench: a job stood still on bash 5.1, `tjob.guard` (ledger FM-N52); the common record of `ttreecmp` in place (FM-N49) | — |

Before N5a: ledger FM-N33 (021 hung once on MSYS2, a batch without its process, cause not known).

N5a and N5b before N6 on purpose: a change of the design and a change of the place are never in one diff. N6 can then be checked by a machine: the
moved bodies are equal but for the names.

**Order with other work:** after bookmarks B4 and the test split. While a stage from N2 on is open, no other session edits `fv.fm.sh`:
history H1 (`trecentlist`, a new unit) may run beside it, H2 not.

## 5. Checks

* **Mutants**: tests 019, 021 and 022 have mutants that must fail. They move with the tests and are run again on the new unit.
* **Systems**: the hooks and `hold` on macOS and FreeBSD without fdescfs above all (`-c` works there by the kept path only): all 16 rows after N5b, each
  part of N6 and N7.
* **The order of the CI checks** (owner, 2026-12-29, by the session "Открытые вопросы текущих сессий"; from N6a on):
  1. every fix: only the changed suites, on 5 rows (debian-13, alpine-51, macos bsd, git-bash, msys2; until ci.yml can choose rows, on all);
  2. the end of a stage: the kfm set on all 16 rows: `kcl kcl/fv.fm kcl/fv.fm/fileops kcl/tjob kcl/tpath kcl/tdirectory kcl/tformat kcl/tlinefile
     kcl/trecentlist kcl/fv.bookmarks` (later `kcl/ttreecmp`), with the suites of everything that uses a changed shared unit; a change in kkore or kklass: a full run;
  3. before a push to `main`: a full run. So N8 has one.
* **A user without kfm**: each new unit has tests that load only it; for `tjob` a script that copies a tree with progress and cancels it.
* **No leftovers**: after N8 no function of the table in §1 is defined in `fv.fm.sh`; a contract test looks for the names.
* **Speed**: the rows of FM-D20 (Down 7 ms, Tab 32, PgDn 15 / 18 / 27, copy.1k, copy.10k, size sort) and kfm's start, same CI run,
  before and after. More than 5 % and more than the row's noise: the stage is not done.
  **N2 to N4, measured 2026-12-29** (bench 52397314846, kcl b53d6dd against 92b8d67, 11 rows): `fv` 0.97 to 1.05 but for macOS' noise, kfm's start 0.98 to 1.07
  (median 1.01), its loading 1.03, opens and sorting 1.0, copies 0.93 to 1.02; Down, Tab, PgDn 1.00 to 1.05 on Windows, not measured elsewhere (ledger FM-N40).
  **N5a to N7, measured 2026-12-30** (bench 52665657925, kcl 4a9de65 against 27124b5): kfm's start, opens, sorting about 1.00; copy.10k 1.00 to 1.04;
  copy.1k 1.01 to 1.04, but alpine with bash 5.1 1.07 and Cygwin 1.07. Alpine 5.1 (its keys too: Down 5.5 to 7.0 ms) is musl's allocator, gone with
  another one (ledger FM-N50); Cygwin's ranges overlap. `tjob.guard` came after the bench: it does nothing on bash 5.2 and later.
* **Load**: `tjob` and `ttreecmp` are loaded by kfm at the first job if that is not slower there by more than 50 ms; else at the start.
  A unit that cannot be loaded in the middle of a session must be a message box, not a dead key.
* **Size of the suites**: kfm's shrinks by the moved parts; it stood at up to 1753 of 2100 s on Git-bash.

## 6. Risks

| risk | against it |
|---|---|
| `RESULT` / `REPLY` lost at a call site | each site by hand; the critic's first task; tests with both set before the call |
| Dynamic scope: the moved functions see the callers' locals (`__fvm_*`, `__fvmc_sh`, `_sp`) | N5a and N5b make every such use an argument or a hook's own array; new prefixes `__tj_`, `__tc_`; a lint for foreign names |
| A name of a caller's array collides with a unit's local (`local -n`) | the units' name checks, rc 2 |
| A function defined later than the image (hooks) is missing in the watchdog or in the batch's process | tests with images on, off and lazy |
| `rm -rf` of a wrong folder | `_jsafe` moves unchanged, with its own tests and mutants, in N6 |
| Another session edits the same file | one writer from N2 on; `git status` and `git log` before each stage |

## 7. Questions to the owner

1. **One job at a time, or several?** `tjob` as now: one open job in a shell. A script that wants two at once starts two shells.
   Or a class: `TJob.new a; TJob.new b; a.Run`. That is a rewrite of 750 lines that guard the user's files, and
   every poll gets slower. *Recommended: one, as now.* A class can be put over it later. **Owner, 2026-12-28: one, as now.**
2. **Names of the new units**: `tformat`, `ttreecmp`, `tjob` (and `kproc` in kkore). *Recommended: these.*
3. **FM-N23** (kfm ended by a Hangup near a cancel, cause not known): two CI runs of search, then the move goes on in any case.
   Or the move waits until the cause is found. *Recommended: the first.* **Owner, 2026-12-28: until it is found.** Found the same day.

## 8. Critic round 1 (2026-12-28, read only, Git-bash)

Verdict: the groups and "cut first, move then" are sound; revision 1's API could not carry today's copy and move. 4 findings S1, 9 S2, 5 S3, all taken
over. Repeated by the supervisor in the code or by experiment: the three moments in the batch's process, `HP[]` behind `-c` on macOS, `JR[fin]` and
the renamed target, the ancestor lists, the five `JOF` places, the callers of `_jwork`, `VAC` / `JSD`, `kept=1` without P, `true` printed in a
subshell, the USR1 trap. Not checked by anyone yet: macOS, BSD and Linux behaviour, speed, loading `tjob` in the middle of a session.
