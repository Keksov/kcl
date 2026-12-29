# Stage N6b: `tjob` becomes a unit of the library (draft)

After [N6A_CARD.md](N6A_CARD.md) is committed and green. To be read again then; the report of N6a may add to it.

1. **Answers in `RESULT`** by the kcl README §1: a miss rc 1 and `RESULT=''`, a malformed call rc 2, nothing printed. `REPLY` is kept by every call. Each call site in kfm by hand: many keep `RESULT` alive over a call that answered in `REPLY` until now. The predicates (`is…`, `held`, `heldTells`, `findPrints`) answer by rc and keep both.
   The table of sites (call, what was in `RESULT` before, who reads it after) is the report's main part and the critic's first task.
2. **`tjob.new [-s] [-m MARK]`**: `.MARK-job-PID-N`, the folder in it, `MARK: …` in the messages; letters, digits, `_`, `-`, not first a `-`, at most 32; else rc 2. Default `kcl`; kfm gives `kfm`, so that no name on the disk and no message of kfm's changes. The removal guard asks for the name with the job's own MARK.
   The entry of the environment that marks the tools is the unit's own (`__TJOB=…`), not made of MARK.
3. **Malformed calls**: a name that is no array, an ITEMS with holes, a DIR that is relative, an FD that is not open, names with LF, a caller's array called like one of the unit's locals (`__tj_…`: rc 2). A call in a wrong state (`add` without a job) keeps its rc.
   FM-N43 (c): `add` tells the batch's number, so that nobody has to ask for it before (`count`): `RESULT` = the number at rc 0. kfm's engines go over to it: what they note of a batch, they note only at rc 0.
   A hook that exits instead of returning (critic of N5b): `exit 0` in a `-P` or `-p` gives the batch status 0 and the tool never ran. The process has to know that it is inside a hook and end with 125 then. `state ARR`: ARR must not be the name of any of its locals, not of the nameref's alone.
4. **The tests' core moves** to `tjob/tests`: of 021 every section that is not about the box, the dialog or kfm leaving; its mutants with it. What tests kfm's box, `jobStage`'s jail and the scripted terminal stays. `tjob/tests` loads no `fv.*`. No case is lost: the numbers before and after, by name.
5. **A manual** (`tjob/README.md`): what it is for, a script that copies a tree with progress and can be cancelled, each call with its rc, the order in a batch's process, what is written where, what happens when the caller is killed, the limits (one job a shell, bash's trap for USR1, Windows). The script is a test too.
6. The rows of the bench before and after (`only=linux macos windows`, suites `kfm`), as PLAN §5 says.
