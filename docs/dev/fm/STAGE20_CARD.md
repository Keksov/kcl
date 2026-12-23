# kfm stage 20: move and rename (F6, Shift+F6)

Repo: C:\projects\kkbot\kbool (kcl is a submodule at kcl/). kfm is a pure-bash two-panel file manager;
the unit is kcl/fv.fm/fv.fm.sh. Stages 18 and 19 (copy, its conflicts) are committed. This stage adds the
move. It is a CORE stage: it is the first one that removes files it has just copied. An independent
critic will attack your work with data-loss scenarios and mutants.

## Read first
- kcl/docs/dev/fm/PLAN.md: §1, §6.2-§6.8 with every "As built" part (§6.6 is this stage), §8.1, §10.
- kcl/fv.fm/README.md: "Path checks", "The job runner", "Verify and errors", "Delete", "Copy", "Conflicts".
- kcl/fv.fm/fv.fm.sh: the header comments "copy (stage 18 ...)" and "conflicts (stage 19 ...)" and their
  functions (fv.fm._cp*, fv.fm._cf*, fv.fm._jcdin); jobManifest / mfCompare (VF, VD); delItems and
  fv.fm._hold / _held / _jcd (batches inside a held folder); fv.fm._copy / _cpTo / _cpDlg.
- kcl/fv.fm/tests/024_Copy.sh, 025_Conflicts.sh, 023_Delete.sh, fm_testlib.sh: fixtures, shims, seams.
- kcl/docs/dev/fm/fm_ledger.json: safety_rules, open_items FM-N1, FM-N3, FM-N5, FM-N8.

## What it does
1. API `fv.fm.moveItems ITEMS T [NAME [REF [POLICY]]]`, same argument rules and rc as copyItems. Share the
   item checks (S1, S6, S8, not T itself, two items one name), the question (TFmConflict, Q15) and the
   placing functions with the copy; do not write them a second time. Also S7: never move `..`, a root, the
   jail's root, or an ancestor of T.
2. Route, per item: SAME (rename) or CROSS (copy, verify, delete).
   - Not decided by the device number alone. A bind mount, a btrfs subvolume, an overlayfs lower folder
     give one number and still EXDEV, and then `mv` silently becomes copy + delete. Decide with an exact
     probe where one is possible, use `mv --no-copy` where the tool has it (probed exactly, not by version),
     and make the rest harmless: what a cut `mv` leaves must be told from the file system and listed
     (source still whole: listed as not moved, the partial copy named), never counted as moved.
   - One function decides, so that a test can force CROSS on a single file system.
3. SAME: no copy. New names `mv -n`, answered overwrites `mv -f` with stage 19's look at the target right before
   it, in batches per source folder and target folder; merges walk down; source folders emptied by a
   merge are `rmdir`-ed bottom-up (rmdir only, never rm: what is left there stays). A skipped file stays in the source
   with the folders above it. The source side is checked in the batch's process too: the folder it runs from
   must physically be the one that was scanned, and no operand may be reached through a link.
4. CROSS: the copy as it is (staging, compare, finish), then delete the source:
   - only for an item with no skip, no error, no late conflict, no cancel inside; any of these keeps the
     item's WHOLE source and lists it: `copied; source kept: ...` with the reason;
   - only files in a verified manifest of source against PLACED copy (jobManifest, mfCompare: VF, VD);
   - only when the source file is still the one that was copied: identity (fv.fm._cfStat) noted before cp,
     read again in the batch's process right before `rm`. A file written to during the copy is kept. A file
     that came into the source folder meanwhile is kept (it is in no list; its folder's rmdir fails);
   - FM-N5: the batches run inside the item's real folder, reached as fv.fm._jcdin does it (every step up
     compared, no link), `rm -f -- ./NAME...`, then `rmdir` bottom-up. Never `rm -r`. Say in the report which window is left;
   - an item with a mount point inside: copied, source kept, listed.
5. Rename: Shift+F6 = the focused entry (marks ignored), dialog with its present name, same folder; F6
   = marked entries or the focused one, dialog as F5's with the other panel's folder; F6 with one item and
   a new name works as the copy's NAME. A `/` in Shift+F6's line: refused with a message.
   - Only the case changes (`readme` to `README`) where the folder folds case: SRC -ef DST, but one entry: it is
     a rename and must work on macOS and Windows. Two hard links of one file are NOT that: refused as `same`
     (rename(2) does nothing there, and GNU mv would remove one). The folder's real entries tell.
   - After a rename the focus goes to the new name.
6. Cancel / Ctrl+C: SAME: what moved is moved, the rest is untouched and listed. CROSS before the finish: T
   and the source as they were. In the finish or the delete: every file exists whole in at least one place, and the list says
   what is where. At no moment is the only whole copy of a file in S when S is removed.
7. Errors, Retry, marks, both panels reread: as the copy; the verb is Moved. Retry carries only `skip`. A panel
   whose own folder was moved or renamed goes to the nearest folder that still exists (or follows a rename: your choice, simple).
8. Key bar: F6 lights up. README: the Keys table, a "Move: F6" section, limits (hard links, ACL / xattr on CROSS, relative
   links that break), the API row.
9. Small, in passing (ledger FM-N10): in jobManifest a find batch whose status was lost (254, fv.fm._jwait) is run once more
   before its items are called `error`. If that is not a few lines, leave it and say so.

## Constraints
- Pure bash 5.1 to 5.3 on 16 CI rows: Linux glibc and musl/busybox, macOS, FreeBSD, Git-bash, MSYS2, Cygwin.
  `set -u`-safe; locals `__fvm_*`; name refs checked; no process per file; a UI poll stays under 30 ms (fv.fm._jwork
  steps of at most about 256 entries).
- `wait PID` only through fv.fm._jwait. No `read -t N` with N > 0 on a pipe (it can block for ever on MSYS2).
  No bare `source`, `.` or unguarded `read` (lints kcl/tests 001, 016).
- Windows: `prog` answers for `prog.exe` (fv.fm._cfAs / _cfIs), on the source side too: `mv prog` with only
  `prog.exe` there must not take it.
- FreeBSD's find gives whole seconds; macOS has no usable /dev/fd for folders.
- Unit code about 300 lines; say so if it needs more than 450. Match the style and comment form around it.
- Tests: kcl/fv.fm/tests/026_Move.sh (SAME, rename, keys) and 027_MoveAcross.sh (CROSS). Two files because the suite
  is near its time limit on the Windows CI rows: keep each under about 60 assertions, put several rules on one fixture, no
  sleeps. CROSS runs forced by the seam everywhere, and once for real where a second writable device
  is found (/dev/shm, another drive); otherwise skipped with a word. Every rule above has a test that a mutant breaks.
- README yes; PLAN and ledger no (mine).
- Run only targeted files, from C:/projects/kkbot/kbool:
  `timeout 900 bash ktests/ktests.sh kcl/fv.fm/tests fvfm '/0NN_' </dev/null`; on Cygwin
  `MSYS_NO_PATHCONV=1 env PATH='C:\bin\cygwin64\bin' timeout 900 C:/bin/cygwin64/bin/bash.exe ktests/ktests.sh ...`.
  At most two at a time. At the end: 001, 023-027 on Git-bash; 001, 024-027 on Cygwin; lints kcl/tests 001 and
  016; `bash .github/ci/shellcheck.sh`. New test files: LF; I set the executable bit.
- Your own mutants: at least one per rule in 2-6, all killed.
- Never commit, push, stash, checkout or reset. Never touch files outside kcl/fv.fm and your scratch folder. Another
  session may work in this tree: leave its files and processes alone. Stop only programs you started.
- Work only on fixtures under a temp folder with KFM_JAIL set (the second device: a private folder there, removed
  at the end). Never a real user folder.
- No python from stdin or -c. No `tail -f`. Every command `</dev/null` with a timeout. End with
  `bash ktests/tools/strays.sh list --all`.
- No timing measurements on this laptop; CI measures.
- If something in this card contradicts the code or loses data, say so and take the safe way.

## Report (at most 40 lines)
What was built (functions, one line each), decisions where the card was open, data-loss cases considered and how each is
stopped, windows left, test counts per runtime, mutants, known limits, line count, strays.
