# Dividing `fv.fm.sh` into files

Revision 3, 2027-01-01. **The owner said yes to questions 1 and 2; S0 and S1 are done (§11).** S2 and S3 are not
begun: the owner decides after S1. §0 to §10 are the plan as it was approved, measured on kcl 64709d2. Its
scripts are in `docs/dev/fm/split/`.

## 0. Answer

1. Dividing the file is safe and not dear: 2.5 to 3.5 h to local main, the text moved by a script. A probe
   passed the kfm tests on four CI rows but for 7 checks in two files, which read `fv.fm.sh` as text (§5).
2. **It does not by itself let two sessions build at once.** kfm loads all its parts, so in a shared tree the
   half-finished work of one session still breaks the other's tests. 22 of the last 27 commits touched two or
   more of the proposed parts, and git's merge conflicts stay the same: they depend on lines, not on files (§3).
3. What lets two sessions build at once is **a copy of the repositories for each**: made in 16 s, no change
   of kfm, the recipe is tried (§3).
4. The normal start of kfm does not change (§4). The division does not make the test run shorter; other parts
   of the run on CI do, by up to 4 minutes a stage now (§7).

Recommended, in this order: (a) a copy per session, now; (b) the division into six files, once, between two
features; (c) better parts of the CI run, when somebody works there anyway. What (b) brings: files that an agent
can read and a session can commit whole (the largest 179 KB, not 688), and a clear place for new code.
If that is not worth the time, (a) alone is the simpler way, and it solves the larger part of the problem.

## 1. The file today

12,751 lines, 688 KB, 477 functions (423 `fv.fm.*`, the rest class methods and the functions of one embedded
`sh` script), the head and 37 sections with a `# ---- title` line. The map is made by a script (`callmap.py`): each
`fv.fm.*` or class method named in a function's code, comments left out.

- 35 of the 38 pieces call each other in a circle, so none can become a unit that stands alone. In bash this
  does no harm: a name is looked up when it is called. Only code that runs at load has an order.
- No function name is built at run time. No `readonly` variable, no `kk.settings`, no use of `BASH_SOURCE` or
  `LINENO` after the header.
- Outside functions, after the classes, only variables are set (`__FV_FM_LONGNM`, `_GATE`, `_SZ…`, `_LGS`, `_CFGT`,
  `_CFGG`). Nothing there calls a function.
- 182 global names appear in function bodies. With the six files below, 95 of them are used in one file only.

## 2. The division

Six files in `kcl/fv.fm/`, cut at the section titles:

| file | sections | KB | functions |
|---|---|---|---|
| `fv.fm.sh` | the head, the state, the classes and their bodies, the panels, the screen, the face | 86 | 69 |
| `fv.fm.panel.sh` | the model, details on demand, the painter, selection, counting, quick search, navigation, the command line, F3 / F4 | 128 | 87 |
| `fv.fm.ops.sh` | path checks, F7 and F8's questions, jobs, verify and errors, delete | 133 | 78 |
| `fv.fm.copy.sh` | copy, conflicts, move and rename, long names | 179 | 119 |
| `fv.fm.plug.sh` | plugins, the file a plugin stands on, the gate, out of a plugin, whole archives, a new archive, the test | 73 | 63 |
| `fv.fm.box.sh` | the menu and the key list, the settings and their box, bookmarks, places and their window | 73 | 61 |

Five files would leave one of 312 KB. With eight, a commit touches more of them (four or more beside the core: 12 of
27 commits with eight files, 8 of 27 with six). The boundary between `ops` and `copy` is the weakest:
`copy` calls into `ops` 90 times, `ops` into `copy` 17 times.

**How they are loaded.** Each part has the two header lines of a unit. `fv.fm.sh` loads them by one line after its
other units: `kk.uses fv.fm.panel fv.fm.ops … || return`. A part does not load `fv.fm`: that would be a circle, which the
loader refuses. Not `source`: the saved load image checks the files it was made from, and it knows only
those that came through `kk.uses` (tried: after a change of a part the image counts as old). No class lives in a part,
so the list of classes loaded at once stays as it is.

Names stay: `fv.fm._copy` lives in `fv.fm.copy.sh` and is still called `fv.fm._copy`.

Two traps, both seen in the probe:
- `kk.uses fv.fm.box` alone succeeds and gives a kfm without `fv.fm.main`. The first comment of each part has to say so;
  for the kcl tests there is the flag `after:fv.fm` in `kcl_units.sh`, made for `fv.fmarc`.
- `kk.unit --forget fv.fm` and a new load do not load the parts again: their variables keep their values.
  Only tests do that; they have to forget the parts too.

The price for the history: `git blame` shows the cut commit for the moved text (88 % of the file) unless it is called
with `-C`; `git log` of a part begins at the cut.

## 3. Two sessions at once

The commits that touched `fv.fm.sh` since 2026-12-30 10:00 (27), by the number of parts touched beside the core:
one part 5, two 5, three 9, four 8. 22 touched the core too. So two sessions would meet in the same files anyway.
Replaying neighbouring commits since 2026-12-28, the later without the earlier, 22 of 40 pairs conflict: an upper bound,
since neighbours are often stages of one feature. Merging part by part gave, in both cases tried, the same
conflicts and the same text as merging the whole file.

**The recipe for a copy** (tried: 16 s, test 042 of kfm passes in it, a commit taken over without GitHub):

1. Clone kbool from the local folder, then kkore, kklass, kcl and ktests **from the local folders** into it, each
   on the commit that kbool names. Not `--recurse-submodules`: that asks GitHub, which does not have local commits.
2. In each: a branch with the session's own name (`perf-sftp`); the remote `main` is the local folder, `origin` is GitHub.
3. Whoever finishes second fetches the first one's commits from the local folder, merges, runs the tests again. Then the
   main folder takes the branch by `git fetch FOLDER BRANCH` and `git merge --ff-only`, kcl first, then kbool.

Rules that go with it:
- Git does not carry `.claude/settings.local.json`, the announce texts and the `.tmp` folders: copy what is needed.
- The memory of Claude Code is kept by project folder, so a session started in the copy probably does not see the owner's
  rules (not tried). Start it in the main folder and let it work in the copy, or copy the memory too.
- No `strays_win.ps1 -Stop` while another session runs: it stops every old test process, whatever the folder.
- A CI branch each: a new run on a branch cancels the one before it. One VM and the laptop's load stay shared.
- GitHub runs 20 jobs of an account at once; a stage runs 12 side by side. Two stages wait for each other in part.
- Two sessions take features that differ (a new plugin and the settings, say).

## 4. The start of kfm

`bin/kfm`, headless, to the first frame, on the laptop (Git-bash 5.3), runs interleaved, medians. "Divided" is the
probe with eight files; six were not timed.

| | one file | divided | copy and archives not loaded at all |
|---|---|---|---|
| from the saved image, 18 runs each | 619 ms | 618 ms | 600 ms |
| no image, 8 runs each | 1,652 ms | 1,730 ms (+5 %) | – |

A normal start reads one image of 2.7 MB with all functions, so it does not see how many files there were. Without
an image start the first one after an update, and root's (which uses an image only with `KBOOL_IMAGE_DIR`). The last column is
the most that loading on demand could save: about 20 ms, for stubs and a second way for errors to happen.
**Not worth it: load everything.** Other systems were not measured.

## 5. What breaks

The probe (the file cut in eight by the script, nothing else changed) ran on the four stage rows with kcl, kcl/fv.fm, its
fileops and kcl/fv.fmarc: run 53165545311.

| what | how it shows | what to do |
|---|---|---|
| `fv.fm/tests/001_Contract.sh` | 6 scans of the text red on every row | scan all parts as one text |
| the same file, 4 more scans: `bash -n`, double definitions, `local x=($…)`, `local GLOBSORT` | **stay green and see only the core** | the same |
| `fv.fm/tests/057_Gate.sh` | 1 check red: it looks for the commands in the text | the same |
| `tests/mutants.sh`, `fm_testlib.sh` (`FM_UNIT_FILE`) | not on CI: a mutant of a part is not loaded | put all six files into the mutant's folder, change one, load that folder's `fv.fm.sh`: the loader looks there first (tried by the critic) |
| `tools/bench/kfmcases.sh` | **silent**: it looks for `fv.fm._unOut` in `fv.fm.sh`; the archive cases give no rows | look in the unit's folder; old trees are measured too, so accept both |
| `kcl/tests/kcl_units.sh`, `001_UnitFiles.sh` | nothing asks for a row for a new unit | five rows, five stubs; `001` refuses `fv.fm._x` in a unit called `fv.fm.box` and has to learn it |
| `kk.unit --forget fv.fm` in tests | §2 | forget the parts |
| README (Internals), `docs/fv.md`, comments that say "in `fv.fm.sh`" (fv.fmarc, 072, 073) | the wrong file is named | correct the names |

Not affected: `bin/kfm` (it asks only for `fv.fm.sh`; if a part is missing the loader says which), test 003, `parts.sh`,
ShellCheck. On Git-bash three tests (077, and 043, 045 of fv.fmarc) died with status 4 and passed on their second try: the
known fault of the Windows runtime, also in four of six earlier Git-bash runs. Old cards keep their line numbers.

## 6. How to prove that nothing changed

1. The script cuts and adds only the headers and one line. Joined again in the old order without them, the parts
   are the old file, byte for byte (`rejoin.py`; true for the six files).
2. The whole state of the shell after loading (kkore's `kk._img_state`: variables, functions, options, traps) is the same
   before and after but for the loader's own tables of files, the line numbers of the classes and one process number
   (`state.sh`; true for the six files on Git-bash 5.3). S1 repeats it on bash 5.1.
3. The tests: the same checks as before on each row, none removed or made weaker. The scans of `001` report the old
   numbers (477 functions, 12,751 lines and the added ones) and are first shown to fail on a fault planted in a part.
   Only kcl/tests gets more checks, those of the five new rows.
4. A start without an image is at most 10 % slower than before, one from the image not measurably.
5. Before main: the full run on all rows.

No improvement on the way: what is noticed goes into the ledger.

## 7. The tests

`kcl/fv.fm` cannot simply follow the parts. Its 72 test files drive the whole of kfm by keys: 15 name no function of a part,
20 name functions of three or more. A rule "changed `box`, run only the tests of `box`" would, in our judgement, miss faults.

CI already cuts the suite by test files (`parts.sh`), taking every second one. Where time is lost differs by run:

| run | the longest job | what would help |
|---|---|---|
| 53124298498 | Git-bash, half of fv.fm, 1,397 s (the halves 888 and 1,344 s) | evener halves, about 4 min |
| 53165545311 | Git-bash, fileops with fv.fmarc, 1,502 s | a job for each, about 3 min; then the halves |
| 53063645340 | Alpine 5.1, 1,626 s | neither |

So first `fileops` and `fv.fmarc` get a job each (`MAX=4` in `parts.sh` has to rise), then the slices are weighed by the time of
each test file, which the runner does not write down yet. The division changes nothing in this.

## 8. Stages

| stage | what | closes on | time |
|---|---|---|---|
| S0, done | the recipe of §3 as a script, its rules in the working rules | one trial by a second session | about 0.5 h |
| S1, done | the six files, and everything in §5 | `rows=stage`, one critic | 2.5 to 3.5 h to local main |
| S2, optional | each part takes its own state and its part of the head's comment | `rows=stage` | about 1.5 h |
| S3, optional | the parts of the CI run (§7) | `rows=stage` | about 1.5 h |

Basis: a stage run takes 23 to 27 min when nothing waits; S1 is reckoned with three of them, one critic and local tests, one file
at a time. The cut itself takes seconds. **Before GitHub main comes the full run, 2 h 10 to 2 h 20 min more** (the last two took
131 and 140 min); it can go together with the next feature's.

S2 aims at the head and the state, where 22 of 65 conflicts of the replay since 2026-12-30 lay (14 in comments only). It moves
code that runs at load; the state compare is its proof. Without it the head and the state stay the place where sessions meet.

**S1, step by step.**
1. Commit the scripts, with the sections named by title, not by number: a new section shifts the numbers.
2. Between two features, on the newest local main, in a copy: the script's cut as one commit, nothing edited by hand, its message
   saying that 001 and 057 are red in it. The repairs are the next commit; the green run is on that one.
3. Take both to local main together and tell the other sessions.
4. Work that is open then is not lost: the script runs on the branch's base and on the branch as well, then the parts are merged
   one by one. `carry.py` shows that this gives the same result (two cases made from real commits); it does not write the files
   yet, S1 adds that.

## 9. Questions for the owner

1. **May each session have its own copy?** Example: one builds sftp in `c:\projects\kkbot\kbool-sftp`, another the settings in
   `kbool`. The second to finish takes in the first one's commits and runs the tests again. The price: a merge by hand
   when both changed the same lines. *Recommended: yes; this is what makes parallel work possible.*
2. **Is the division worth about 3 hours, and a full run before main?** Example: for moving files into and out of an archive a session
   changed the core, plugins, deletes, copy and the menu. After the division it would still open five of the six files; but for a new
   setting it would open `fv.fm.box.sh` (73 KB) and the core (86 KB) instead of 688 KB. *Recommended: yes, between two
   features; not urgent once question 1 is a yes.*
3. **S2 as well?** Example: today a new setting means a line in the state at the top of `fv.fm.sh` and code in the settings. After S2 both
   are in `fv.fm.box.sh`. *Recommended: decide after S1, when it is seen how often sessions still meet in the core.*

## 10. The critic's round

One critic, 2027-01-01, on revision 1, read only. Confirmed: the numbers of §1 to §5, and that the division alone does not
let two sessions build at once. Corrected after it: the copy had no recipe that works without GitHub; the scripts were not to be
in git; the gain of evener halves was stated for one run of five; the full run was missing from the time; one silent scan
was named wrongly; a mutant of a part cannot be loaded the way one of `tjob.sh` is; the order of the two commits; points 3 and 4 of §6.

## 11. Done

**S0** (kbool 64ac39c): `tools/sessioncopy.sh make | update | land NAME`, the rules in `docs/dev/SESSION_COPIES.md`. Other than
in §3, a copy starts from the end of each repository's local `main`, not from the commit kbool names.

**S1**, in a copy made by that script: afeb247 the cut, by the script alone; 5dbad12 the repairs of §5.

| proof of §6 | result |
|---|---|
| 1. joined again | the old file, byte for byte (`split.py check`) |
| 2. the shell's state | the same but for the loader's tables, line numbers of classes, process numbers, `OLDPWD` (`state.sh --cmp`): Git-bash 5.3, bash 5.1.16 on Ubuntu 22.04 and Alpine, 5.2.37 on Debian 13 (run 53181364964) |
| 3. the tests | run 53181301049, `rows=stage`, on 5dbad12: green on all four rows. Against the last full run (53136572493) the same number of checks in kcl/fv.fm, fileops and kcl/fv.fmarc on the three rows without a retry; kcl/tests 823, before 788, from the five new rows. Git-bash: 068, 076 and 044 of fv.fmarc died with status 4 and passed on their second try (the known fault of the runtime, §5). After it only comments, documents and the scripts changed; 001 of kfm and of kcl/tests ran again |
| the scans of `001` | the old numbers and 53 added lines (12,804); each was red on a fault planted in a part |
| 4. the start | 581 and 583 ms against 604 from the image, 1,606 and 1,685 ms against 1,701 without one: not slower (Git-bash, 5 starts each) |
| 5. the full run | open, before GitHub main |

Work begun on the one file is taken over by `split.py carry`: in 10 of 10 replays of real commits it gave the text that
merging the whole file and cutting it gives.

One critic read the finished code: no fault in the division. What it found in the scripts and one comment is corrected:
`land` now refuses a file never added to git, an unfinished merge and a file ignored in the main folder; `carry` refuses a
base the branch did not begin at, which had undone newer work without a word.

Noticed, not changed: a part that was missing at the first load stays "not found" in the same shell after it is put back (the
loader's own lookup cache, as for every unit).
