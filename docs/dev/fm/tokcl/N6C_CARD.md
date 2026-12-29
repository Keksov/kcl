# Stage N6c: the runner's tests and its manual

After [N6B_CARD.md](N6B_CARD.md) is committed and green. No line of `tjob.sh` or `fv.fm.sh` changes here; a fault that is found is reported.

1. **The tests' core moves** to `tjob/tests`: of `fv.fm/fileops/tests/021_Jobs.sh` every section that is not about the box, the dialog or kfm leaving; its mutants with it.
   What tests kfm's box, `jobStage`'s jail and the scripted terminal stays. `tjob/tests` loads no `fv.*`: what 021 has from `fm_testlib.sh` and `fm_copylib.sh`
   comes as a small library of its own. No case is lost: the numbers before and after, by name. Files of 2 to 4 minutes at most on Git-bash, so that they run beside each other.
   The mutant harness then loads a copy of `tjob.sh` without `fv.fm.sh`.
2. **More power** where N6a's mutants survived: sfd_kept_on_cancel, jgone_first_look, live_open_fail, jgone_never_after_5s, recs_any_device, nomsgn, P_after_close.
   A test for each, or a sentence why there can be none.
3. **The manual** (`tjob/README.md`): what it is for; a script that copies a tree with progress and can be cancelled; each call with its rc; the order in a batch's process; what is
   written where; what happens when the caller is killed; the limits (one job a shell, bash's trap for USR1, the Windows runtimes). The script is a test too, run as the README has it.
4. **The bench**: suites `kfm`, `fv` on linux, macos and windows, kcl before N5a against now, as PLAN §5 says (the orchestrator starts it).
