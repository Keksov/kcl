# kfm stage 19: conflicts of a copy (overwrite, skip, merge)

Repo: C:\projects\kkbot\kbool (kcl is a submodule at kcl/). kfm is a pure-bash two-panel file manager;
the unit is kcl/fv.fm/fv.fm.sh. Stage 18 (copy, F5) is committed: today a name that is taken in the
target folder T is listed `already exists in the target`, never touched. This stage adds the question
and what follows from it. It is a CORE stage: a bug here destroys user files. An independent critic
will attack your work with data-loss scenarios and mutants.

## Read first
- kcl/docs/dev/fm/PLAN.md: §1 (decisions FM-D4, D5, D13, D15), §6.2-§6.5 with their "As built" parts,
  §6.6 (stage 20 will reuse your code), Q4, Q5, Q13, Q15, §10.
- kcl/fv.fm/README.md: "The job runner", "Verify and errors", "Copy: F5".
- kcl/fv.fm/fv.fm.sh: the header comment "copy (stage 18 ...)" and every fv.fm._cp* function;
  fv.fm.jobAdd (-c), jobStage, jobScan, jobFolds, _jwork, jobManifest, mfCompare; fv.fm._jail / _jailD /
  _into / _canon / _walk / _hold / _held; delItems' question in mid-job (the pattern for a dialog after the scan).
- kcl/fv.fm/tests/024_Copy.sh and fm_testlib.sh: fixtures, shims, seams.
- kcl/docs/dev/fm/fm_ledger.json: safety_rules, open_items FM-N1, FM-N3.

## What it does
1. Classify, per item and, for a merge, per entry inside (kinds never follow a link):
   | source | in T | result |
   |---|---|---|
   | anything | the same file (-ef) | refused, as today |
   | real folder | real folder | merge |
   | not a folder | not a folder (file, FIFO, link of any kind, link to nothing) | conflict: the policy decides |
   | folder | file, or a link even to a folder | error item, nothing touched |
   | not a folder | real folder | error item, nothing touched |
   A merge never enters a link in T (this closes FM-N1 for copy). T's own file system answers (-e / -L on
   T/REL for each source entry REL), so folded and 8.3 names resolve.
2. The question, once, after the scan and before cp, `TFmConflict`:
   "3 of 120 files exist in /x/y (2 inside folder d):" [Overwrite all] [Skip all] [Overwrite older]
   [Ask for each] [Cancel]. Default button: Skip all. Esc = Cancel = nothing copied.
   A merge with no inner conflict asks nothing.
   [Ask for each]: per file, name, size and date of both sides, [Overwrite] [Skip] [Overwrite all]
   [Skip all] [Cancel] (default Skip; the two "all" are for the rest). All asked before cp starts.
   "Overwrite older": only where the source is strictly newer (-nt); where either side is a link: skip.
3. Q15: a target that is going to be overwritten and is not writable (-w, not a link):
   "report.pdf is read-only. Overwrite? [Yes] [All] [Skip]" (default Skip). A link in T is replaced by the
   file, what it names stays untouched. A folder in T that is not writable: error entries
   `cannot replace: folder not writable`.
4. Top-level items skipped are not copied at all. Skipped inner files may be staged and left in S.
   A skip is an answer, not an error: not in the error list; the item keeps its mark.
5. The finish, per target folder, in batches (never a process per file):
   new names `mv -n`; names to replace `mv -f`; real folders in both walked down; the rest stays in S.
   Rules:
   - A write goes into T/REL only when it is physically T/REL: the batch's shell starts in the held T, enters the
     folder and compares the physical path (no link on the way, also one put there during the job).
     Never through a link, never outside the jail.
   - `mv -f` only over a target the user was asked about. One that appeared, changed kind, or was
     written after the question is a late conflict: kept, listed. (Idea without forks: a marker file in S made at the
     question and `-nt`; think about targets dated in the future.)
   - `mv -f` never over something this same job has just placed (T may fold names S does not, per folder).
   - Only entries staged whole are placed (stage 18's compare); a truncated copy never replaces anything.
   - A staged or merged folder without u+w: as stage 18's 0555 handling. T's folder keeps its own mode.
   - What happened is read from the file system after the batch, never from mv's words or status.
     Make sure "replaced" is told from "still the old file" (for example: gone from S and T/REL there).
6. Cancel or Ctrl+C before the finish: T byte for byte as it was. In the finish: each file is either old
   or new, never partial, never missing. S removed.
7. Items: a merged folder with some entries failed is listed `copied without N entries: ...` with reasons
   (stage 18's form). Retry: the policy is carried (all / skip / older; "each" and none ask again), a
   folder placed incomplete can now run again as a merge; refusals are still only listed.
8. API: `fv.fm.copyItems ITEMS T [NAME [REF [POLICY]]]`, POLICY '' (ask) | all | skip | older | each. Without a
   running application and with '' a conflict is listed as today. Put classify and place into functions stage 20
   (move: the same questions, `mv` without staging on one device) can call; do not write stage 20.

## Constraints
- Pure bash, 5.1 to 5.3, on 16 CI rows: Linux glibc and musl/busybox, macOS, FreeBSD, Git-bash, MSYS2, Cygwin.
  `set -u`-safe in the unit's style; locals `__fvm_*`; name refs checked; no fork in a loop per file;
  a UI poll stays under 30 ms (work in fv.fm._jwork steps, at most about 256 entries each).
- Unit code about 300 lines; say so if it needs more than 400. Match the style and comment form around it.
- Test every S-rule and each table row above. New file kcl/fv.fm/tests/025_Conflicts.sh, use the 024 seams
  (move shared ones to fm_testlib.sh only if small). Tests that expect a refusal in 024 change with the behaviour.
- Update kcl/fv.fm/README.md (what the user sees, known limits, the API row). Not PLAN or the ledger (mine).
- Run only targeted files: from C:/projects/kkbot/kbool
  `timeout 900 bash ktests/ktests.sh kcl/fv.fm/tests fvfm '/0NN_' </dev/null`; on Cygwin
  `MSYS_NO_PATHCONV=1 env PATH='C:\bin\cygwin64\bin' timeout 900 C:/bin/cygwin64/bin/bash.exe ktests/ktests.sh ...`.
  Independent files may run two at a time. At the end: 001, 021-025 on Git-bash, 001, 024, 025 on Cygwin,
  the lint kcl/tests 016, and shellcheck as CI does it. New test file: LF, executable is set by me.
- Your own mutants: at least one per rule in 5, all killed.
- Never commit, push, stash, checkout or reset. Never touch files outside kcl/fv.fm and your scratch folder. Another
  session may work in this tree: leave its files and processes alone. Stop only programs you started.
- Work only on fixtures under a temp folder with KFM_JAIL set. Never a real user folder.
- No python from stdin or -c. No `tail -f`. Every command `</dev/null` with a timeout. Leave no process behind: end with
  `bash ktests/tools/strays.sh list --all`.
- No timing measurements on this laptop beyond "it is not slow"; CI measures.
- If something in this card contradicts the code or loses data, say so and take the safe way.

## Report (at most 35 lines)
What was built (functions, one line each), decisions you made where the card was open, data-loss cases you
considered and how each is stopped, test counts per runtime, mutants, known limits, line count, strays.
