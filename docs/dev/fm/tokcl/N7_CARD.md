# Stage N7: the tree compare moves to `kcl/ttreecmp`

Part of FM-N24 ([PLAN.md](PLAN.md) §2 group 5, §3 last paragraph), after [N6C_CARD.md](N6C_CARD.md). Two parts, **each its own commit** (the orchestrator commits between them): N7a the place, N7b the
contract, tests and manual. A change of the design and a change of the place are never in one diff.

Read first: kcl/README.md 1.1–1.10; [N6A_CARD.md](N6A_CARD.md) and [N6B_CARD.md](N6B_CARD.md) (this is the same work on a smaller piece: what they say holds here, unless this card says otherwise);
`tjob/README.md`; the section "verify and errors" of `fv.fm.sh`; how `tjob/tjob.sh` did its head, its names checks and its API comment.

**Why care**: a move across file systems deletes what the compare calls complete (`VF`, `VD`). A wrong "complete" is data loss. Every doubt answers "not complete".

## N7a. The place, by a script

As N6a: a script and a table make the move, a second independent check compares `declare -f` of every function of the old unit, renamed by the table, with the new two units. The old scripts are in the scratch folder (`n6a/`).

| now | then |
|---|---|
| `fv.fm.jobManifest` | `ttreecmp.read` |
| `fv.fm.mfCompare` | `ttreecmp.compare` |
| `fv.fm.mfWhy` | `ttreecmp.why` |
| `fv.fm._jpv` | `ttreecmp.findPrints` (kfm asks it too, for the links' targets) |
| `fv.fm._mfw`, `_mcw`, `_alias`, `_jprobe` | `ttreecmp._mfw`, `_mcw`, `_alias`, `_probe` |
| `__FV_FM_VR` `VE` `VF` `VD` | `TTREECMP_VERDICT` `TTREECMP_EXTRA` `TTREECMP_FILES` `TTREECMP_FOLDERS` |
| `__FV_FM_VI` `VP` `VC` | `TTREECMP_DIFF_ITEM` `TTREECMP_DIFF_PATH` `TTREECMP_DIFF_KIND` |
| `__FV_FM_JPV`, `JSF` | `__TC_JPV`, `__TC_JSF` |
| locals `__fvm_…`, `__fvmw_…` in the moved functions | `__tc_…`, `__tcw_…` |

* `fv.fm._mname` is asked by kfm's engines too: it stays, and the unit has its own `ttreecmp._mname` (refuses `__tc…`, no longer `__fvm…`).
* `fv.fm.jobRun` in the moved code → `tjob.run`. kfm's box still comes, by `onWait`. Say what else `fv.fm.jobRun` did there (REPLY) and that nobody needed it.
* `errNew … errEnd`, `_eidx`, the dialog stay in kfm. The section's long comment is divided: what is about the manifest and the compare goes with them.
* The unit's head as `tjob`'s; `kk.uses … tjob ttreecmp` in `fv.fm.sh`. No `fv.*` in the unit. Lists of units (`kcl/tests`, the kcl README's table, CI's suites): as for `tjob` (`git log -- tjob`).
* **Dynamic scope, in both directions**, by N6a's scan: the work functions run under `tjob.work`, `tjob.run`, kfm's `onWait` and box, and read the locals of `read` / `compare` up the stack. No local of tjob's, kfm's
  or kklass' on that way may have one of their names, nor one of theirs hide kfm's.
* `REPLY` stays the answer in this part. No expected value of a test changes; test 022 goes by the table.
* `fv.fm/tests/001_Contract.sh`: none of the old names is defined any more; `fv.fm.sh` names no `__TC_`, no `ttreecmp._…`, writes no `TTREECMP_…`.

Tests at the end of N7a: `fileops` 022, 024, 025, 026, 027, 033, 040; `fv.fm/tests` 001, 007; `tjob/tests` 001; `kcl/tests` all. Then **stop and report**; go on with N7b when told.

## N7b. The contract

`RESULT`, and `REPLY` kept by every public call; nothing printed; rc 2 for a malformed call.

| Call | rc 0: `RESULT` | else, `RESULT=''` |
|---|---|---|
| `ttreecmp.read ITEMS M` | the number of entries | 1 cancelled; 2 malformed; 3 no open job, batches waiting, no staging folder, no file made there. M empty each time |
| `ttreecmp.compare [-a MAX] A B P` | the number of complete items | 1 cancelled; 2 malformed; the `TTREECMP_…` arrays empty each time |
| `ttreecmp.why K` | the verdict in words, `''` when complete | 2 K is no number, or no item of the last compare |
| `ttreecmp.findPrints` | kept | 1 no (or it cannot be asked here: no job with a staging folder) |

* **Call sites by hand**, a table `sites.tsv` as in N6b §1: what was in `RESULT` / `REPLY` before, who reads it after. The critic's first task.
* **An open question for the code to answer**: `why` says 1 today for a K that is no number and 0 with `''` for a K that is no item: "complete". Nobody may take a K out of range for a complete item: rc 2.
* **M's shape is public**: `M_r`, `M_x`, `M_i`, `M_p`, `M_k`, `M_z`. `compare` works without a job and on arrays a caller filled itself (archives: a listing against an unpacked tree). So it checks them, before anything is
  compared: the six are there and are indexed arrays without a hole; `_i _p _k _z` of one length; each item number a plain number in range; `_k` one character; each relative path in normal form as P's (`''` the item itself);
  one entry twice in an item: rc 2. A size that is no plain number is `?`: never equal, no malformed call. What the check costs with 10,000 entries: count forks (0) and say how the work is parted; it runs inside the polls like the rest, not before them.
* Names: identifiers, none of `__tc*`, `__TC_*`, `TTREECMP_*`, those of tjob (`__tj*`, `__TJ_*`, `TJOB_*`), `__kk*`, `RESULT`, `REPLY`, `IFS`. **M is six names**: `M_r` … must not be reserved either (M = `__TC`), nor two of
  A, B, P the same where one is written. `-` for P only.
* `P` is required; `-` means "all of B". Left out: rc 2. Never "nothing placed" or "all" in silence.
* Relative paths with LF, a leading `-`, `*`, `[`, `]`, `@`, `$(…)`, a CR, no UTF-8: data everywhere, above all as keys of associative arrays and in `(( ))`. A test for each, on both ways to read (`-printf` and `-print0`).
* `set -eu` in the caller, `nullglob`, `nocasematch`, `noclobber`, an odd `IFS`, a readonly `LC_ALL`: the same answers.
* A second `source` changes nothing; images on, off and lazy.

**Tests.** `ttreecmp/tests`: `001_Contract.sh`; the calls row by row; malformed; the reading; the compare; hostile names. They load no `fv.*`. The core of `022_Verify.sh` moves there (what is about `errAdd`, the dialog and the box stays),
by N6c's rule: no case is lost, a table old title → where it is now. What `tj_testlib.sh` has is used from there, not copied. The sink and `-o` cases of 022 are tjob's: look whether `tjob/tests/013_Output.sh` has each already, else move it there.
Each file at most 2 to 4 minutes on Git-bash.

**Random trees**, the old kfm (kcl before N7) against the new one: moves across and copies with failures; the same trees, statuses and messages; and compare alone: random A, B, P against a slow plain checker written in the test's own way (not from the unit's code), at least 300 cases.

**Mutants**: every condition by which an entry or an item becomes "not complete", each check above, one `RESULT` / `REPLY` slip at each call site. One that survives: a test, or a sentence why there can be none.

**The manual** `ttreecmp/README.md`: what it is for (is a copy whole, may the source be deleted), a small script that copies a tree by `tjob`, compares and says what differs, run by a test as the README has it; the calls; the arrays; the verdict's words;
what it does **not** see (contents of equal size, times, rights, owners); the limits. kfm's README points there. Propose the texts for CHANGELOG and the kcl README's table; they are the orchestrator's files.

Tests at the end: `ttreecmp/tests` on Git-bash, MSYS2, Cygwin and with macOS imitated (`/dev/fd` names no folder; a find without `-printf`, a BSD stat); all of `fileops`; `fv.fm/tests` 001, 007, 031, 034, 037; `tjob/tests` 001, 003, 013; `kcl/tests`. ShellCheck as CI does it.

## Rules

* Your files: `kcl/ttreecmp/**`, `kcl/fv.fm/**`, `kcl/tests/**` (lists of units), `kcl/tjob/tests/**` (moved cases). Not `tjob.sh`: a fault there is reported. Not `docs/dev/**`, `CHANGELOG.md`.
* No commit, no push, no git that changes the tree. `git status` first: a change that is not yours is left alone and reported.
* Scratch files only in the scratch folder. **Never write or remove outside it and the tests' own `.tmp`**; a variable in a path of `rm` or of a redirect is checked not to be empty first.
* `KBOOL_IMAGE=off`, `KFM_SETTINGS=`. No python from stdin or `-c`. No timings on this laptop, no windows on its screen. At most two test files at a time, each under `timeout`, stdin `/dev/null`.
* No process left: `bash ktests/tools/strays.sh list --all` at the end.

## Report

English, short: files; the script, the table, the second check; `sites.tsv` and what it found; the choices this card leaves open; tests with their real rc and counts; mutants; what was not checked; faults found and not changed.
