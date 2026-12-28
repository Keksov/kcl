# Stage N5a: the engines call the runner, they no longer write into it

Part of FM-N24 ([PLAN.md](PLAN.md) §3, §4). Everything stays **inside** `fv.fm/fv.fm.sh`. Nothing moves to another file here. No behaviour of kfm
changes: no line on the screen, no file on the disk, no tool's arguments, no order of steps. Line numbers: kcl ad5ebbb.

**Why.** N6 cuts the runner out as `tjob`, N7 the compare as `ttreecmp`. Today copy, move, delete, conflicts, long names and count read and write the
runner's arrays in some 240 places, and pass it options through dynamic scope. After N5a they do it by calls with a contract; N5b then does the hooks and the
screen part.

## Who is who
- **Runner**: `job*`, `_j*` but for the screen part and the hooks below; `_hold`, `_held`, `_heldp`, `_jfd`, `_jtool`, `_jsink`, `_jmfd`, `_jwork`.
- **Compare**: `jobManifest`, `_mfw`, `mfCompare`, `_mcw`, `mfWhy`, `_alias`, `_mname`, `_jprobe`.
- **Screen part** (N5b): `_jdlg`, `_jfit`, `_jbox0`, `_jshow`, `_jset`, `_jsrc`, `_jtick`, `_jEvent`, `_jquiet`; `_appIdle`, `_appRead`, `_cover`, `_covGet`.
- **Hooks** (N5b): `_jmsrc`, `_jmsrd`, `_jcdin`, `_jup`, and their arrays by batch number `JCR`, `JCF`, `JCS`, `JCU`.
- **Engines**: all others: `_cp*`, `_mv*`, `_cf*`, `_lg*`, `_del*`, `delItems`, `_count`, `_czl`, `errAdd`, `_eidx`.

## The calls (names inside kfm; `tjob`'s names of PLAN §3 come in N6)

| what is written or read directly today | becomes |
|---|---|
| `JR[fin]=1` (`_cpFinish`), its readers (`_cfStat`, `_cpRun`) | `fv.fm._jkeep [0\|1]`: a cancel leaves the staging folder to `jobEnd`; who asks "are we in the finish" asks a variable of the copy's own, not the runner |
| `JR[T]`, `JR[stage]` (`_cpRun` 7535-7544) | `fv.fm._jmoved DIR`: the target folder has a new path; the staging folder is followed only if it is the same one. All that `_cpRun` / `_cpFind` check today is still checked, the watchdog is told as today (look: is it told at all? if not, say so, do not change it silently) |
| `JOF[…]=` (`_cpNames`, `_cpFix`, `_cfStat`, `jobManifest`, `_mfw`) | `jobAdd -o FILE` |
| `_jadd 1 …`, `_jadd 2 …` from engines and compare | `jobAdd -i`: an inner batch: failure not counted, does not stop a `-s` job, no `stdbuf`. What tells Q 1 from Q 2 in `_jline` / `_jlines` / the box stays inside the runner (scan) or becomes `-l` |
| the count's Q 4 and `_czl` in `_jline` | `jobAdd -l FUNC`: its lines go to FUNC; rc 1 of FUNC: not one of its lines, kept in `JL` as today |
| `JCD` / `JCH` / `JCK` written by `_cfB`, `_mvAdd` | `jobAdd -c DIR FD -k`. They add from inside a work function while the job runs: `jobAdd` takes a call from there (a flag that only `_jread` sets round the call of the work function), and refuses it (rc 2) elsewhere while the job runs, as today |
| `JR[wn]`, `JR[wm]` | `fv.fm._jprog N M` (N or M may be an increment only if today's code needs it) |
| `${#JO[@]}` "the number of the next batch" | `REPLY` of `jobAdd`? Look at each site for what `REPLY` holds there; else `fv.fm._jcount`. One way everywhere |
| `JRC[b]` | `fv.fm._jstatus B`, or the array documented as read-only for others (PLAN §3: `TJOB_STATUS`): **reads** of `JRC`, `JL`, `JLB`, `JSP`, `JE`, `JZ`, `JX` by engines stay direct, writes go |
| `JSP=()` built by `delItems` 6340 | an array of its own |
| `JR[st]`, `JR[stage]`, `JR[mfd]`, `JR[lost]`, `JR[ents]`, `JR[dirs]`, `JR[sm]` read | `fv.fm._jget KEY` (answers in one way everywhere; no fork; keys listed in its comment, another one: rc 2). State questions: "is a job open", "was it cancelled" get one function each if that reads better |
| `JR[ents]=` in `_count` / `_czl` | the count's own variable; the box's number for it stays as it is (say how) |
| `__FV_FM_VAC=0` / `-1` by dynamic scope (`_cpVerify`, `_mvDel`) | `mfCompare -a MAX`; 20000 the default |
| `__FV_FM_JSD=0` / `''` by dynamic scope or reset (`_cpItems`, `_cpRun`), read by `jobScan` | an option of `jobScan` that says how devices are read, or that they are not. What `_delRx` found out stays the delete's |
| `mfCompare` without P | P is required; `-` says "all of B". Each call site looked at: one that leaves it out on purpose today gets what it means today |
| `JK` used by engines for names of their own (`_delRx`, `_cpProbe`, `_lgView`, `_mvProbe`, `_mvRen`) | a counter of kfm's own (`NK`) |
| `HP[h]-FDP/h` (`_jcdin`, `_jmsrc`), `JFD` (`_cpFind`) | calls of the hold group: the path to compare a held folder with; "does the fd's path name it here" |
| `JR[say]`, `JR[late]`, `JR[cur]`, `JR[pcur]`, `JSY[b]` | **not now**: N5b (the box's texts) |
| `trap - USR1` (`_jwdon`, `_jwdoff`) | the caller's own USR1 trap is put back at the end |

A call the table does not foresee: add it by the same pattern and say so. If a row cannot be done without changing what happens: leave the site, say why.

## Watch
- **`REPLY` / `RESULT`**: every new call writes what its comment says and nothing else. Table of the call sites: what each variable held before the call and who reads it after. A lost
  `REPLY` is the likeliest fault here.
- **Dynamic scope**: work functions use their caller's `__fvmw_*`; no new local of the runner may have such a name, nor `__fvmc_*`, `__fvml_*`, `__fvms_*`, `__fvmd_*`.
- **The polls stay fork-free**: no `$( )` in anything a poll reaches.
- **Speed**: `_jline`, `_jlines`, `_jread`, `_jtail`, `_mfw`, `_mcw` run per line or per entry: no new call inside their loops that was none before.
- `jobAdd`'s options are parsed in one place, in any order, before `--`. A malformed call is rc 2 and leaves no half batch.
- **Safety**: `_jsafe`, `_jrm`, `_jail*`, `_jcd`, `_jkill` keep each condition. `_jkeep` and `_jmoved` get mutants: without them a late entry in the target passes for a placed one, or a wrong folder is removed.
- Tests: 019 to 027, 032, 033, 040 name the inside many times. A name that goes is replaced in the tests by the call; **no expected value changes**. One that would have to: stop and report.
- Comments: the runner's head comment and each changed function's say how it is now, not how it was.

## New test
`fv.fm/tests/001_Contract.sh`: a list of the runner's private names (`JR`, `JA`, `JO`, `JN`, `JQ`, `JW`, `JST`, `JEN`, `JOF`, `JLV`, `JCD`, `JCH`, `JCK`, `HP`, `JFD`, `JK`, `VAC`) and the functions that may use them; an engine that uses
one fails it. What N5b still has to take away stands in a short list there, by function and name, with "N5b".
In 021: each new option and call by itself (`-o`, `-i`, `-l`, `-c` from a work function, `_jkeep`, `_jmoved` with the same folder and with another one, `_jget` of an unknown key, the USR1 trap put back, a malformed `jobAdd`).

## Mutants (on a copy, `fv.fm/tests/mutants.sh LISTFILE`)
`_jkeep` does nothing; `_jmoved` follows without the check; `_jmoved` does not change the staging path; `-i` counts a failure; `-l`'s rc 1 swallowed; `-c` from a work function loses `-k`; `mfCompare -a 0` ignored; P `-` taken for "nothing placed"; the flag "in a work function" left set after it;
`jobAdd` accepted from outside while the job runs; USR1 not put back.

## Rules
As in [N3_CARD.md](N3_CARD.md), "Rules", but these files are yours: `kcl/fv.fm/**` only. Not `docs/dev/**`, not `CHANGELOG.md` (propose the texts). The commits up to kcl ad5ebbb must not be touched: they may go to
`main` as they are.
Tests here: `fv.fm/tests` 001, 007, 013; `fileops` all (019 to 027, 032, 033, 040), 021 also on MSYS2 and Cygwin; `kcl/tests` 001, 015, 016, 017. `KBOOL_IMAGE=off`, at most two at a time, each under `timeout`. A first full pass of `fileops` **before** you change anything, so that a
failure of the laptop is known as one.
Work in steps (one row or two of the table), the tests of that step after each; a step that cannot be finished is taken back by hand, not left half done.

## Report
Files; the table of call sites (`REPLY` / `RESULT`); rows done, rows left and why; tests with their real rc; mutants; anything found on the way that is wrong today (not changed, only told); what N5b has to know.
