# P3 — `Open` and `Read` as jobs

Compared with the code after P2c and K0 (kcl ab0705f), 2026-12-31; the findings of the card's critic are taken over.
Plan: [PLAN.md](PLAN.md) §3.3 (`Job`, `Open`, `Read`), §3.6, facts F20, F26, F27. Base: P2c, K0 ([K0_CARD.md](K0_CARD.md)). Where this card is more exact, the card counts.

## What is there already (P1b, tests 053 and 055)

`TFmPlugin.Job` opens `fv.fm.jobNew`; the box, its Esc and Ctrl+C are those of kfm's own jobs; `_plCall` ends a job that a member has left open and takes the box away; rc 2 of `Open` and `Read` shows no reason.
So a plugin can run tools today. What is missing is what a slow or a failing one needs.

## 1. `Job [TITLE]`

* The job has no terminal: `fv.fm.jobNew` takes `-t` beside `-s` and hands it to `tjob.new`; only `Job` gives it. kfm's own jobs stay as they are. Options of `jobNew` end at the first other word or at `--`; `Job` passes its title after `--` (a title `-s` is a title).
* TITLE is foreign text: control characters as `?`, cut to the box (`_nm`). Empty: `Reading`.
* `JB[plug]` marks a plugin's job. All that is said below of a plugin's job hangs on it; kfm's own boxes do not change.
* rc 1, no box, also when the user has cancelled a job of this very call (section 2).

### The box comes late

After 0.3 s: `fv.fm._jblate`, as the counts have it (`_jquiet`): a listing of 50 ms must not flash a box. The time is a variable, `__FV_FM_PLL=300000`, so that tests can set 60 s or 1 us, as 037 does.

* **`_jonw` calls `_jquiet` only while the job has no box** (`JB[dlg]` empty). Today a second `tjob.run` of one job is quiet again while the first run's box is on the desktop, not modal: its idle tick calls `endModal`, which finds no modal view and ends kfm.
* An event in the quiet time (a key, a mouse release) delays the box to 4 x the time (1.2 s), as now. If the job ends before that, the event goes to the panel; if not, the box takes it.
* The box of a plugin's job drops every plain character as it drops Enter: a Space or a `c` typed for the panel (`cd ..` typed ahead) must not press `Cancel`. Alt+C, a click, Esc and Ctrl+C cancel.
* An Esc or Ctrl+C as the first event brings the box at once and cancels; after another key it counts when the box comes.

### What it shows

* First line: what the plugin said by `fv.fm._jbsay TEXT` (named in the class comment; control characters as `?`), else the tool's name (`tjob.toolOf`, below), else, for a tool `sh`, nothing.
* One batch in the job (`tjob.count`, not the sum of weights): second line the time since the job's first run (`12 s`; `JB[t0]`, microseconds), no bar, for nobody knows the end. `_jtick` draws at idle ticks, so it moves without a line of the tool's.
* More: `N of M` and the bar as now.
* A batch with `-i` or `-i -l` in a plugin's job: the same as any other (not kfm's `Verifying...`, `Counting...`). Lines with ` -> ` are progress to tjob, as now.

### `tjob.toolOf B` (built with K0's fixes: not this stage's work, only used here)

RESULT = the name (no folder) of the tool of batch B, with `env` and its options and `NAME=VALUE` words passed over; REPLY = `info` for a batch added with `-i`, else `''`. Good also after `tjob.end`, until the next `tjob.new`. B no number of a batch: rc 2; a work batch of tjob's own, which runs no tool: rc 1 (`Why` says `the tool` then). (`001_Contract.sh` forbids `__TJ_` in fv.fm, and `tjob.get` does not give it.)

## 2. The user's Esc is never a good answer

`__FV_FM_PLX`, a global: `_plCall` empties it, `_jdlg` sets it to 1 where it cancels a running job because the box was ended (Esc, Ctrl+C, the button, the end of input). It outlives `tjob.end` (F27) and a further job.
**Not** for a cancel of the plugin's own (`tjob.cancel` in a function of `tjob.add -l`, a listing over its limit): there the member's rc 1 and its reason count.
A job that ended by itself in the moment of the Esc was not running any more: no mark, the listing is whole.

**The end of input**: today `_jdlg` lets the job run on without keys. With `JB[plug]` it cancels at `__FV_VW_EOF` and sets the mark; kfm's own jobs run on as now.

With the mark set the call's status is 2, whatever the member returned: rc 0 with half a listing, or rc 1 with a reason that is only the kill. For every member. `_plCall` then leaves the member's own answer in `__FV_FM_PLX`: `0` if it returned 0, else `1`.

What the callers do with a 2:

* `Open`: `0` in `__FV_FM_PLX` means that something is open: `_plOpen` registers the object (`PLO`) and calls `_plClose`, which calls `Close` once and deletes it. Else no `Close`, the object is deleted, as now. No box.
* `Source` in `_srcSet`: no box; `Close`, `_plOpen` returns 2. (Today: `Cannot open`.)
* `Has` in `_goPlace`: `_goPlace` returns 1, nothing is opened, no box. (Today a 2 counts as "no", and an Esc starts a new connection.)
* `Can` in `_can`: refused without a box. (Today a box with a refusal.)
* `Read`, `Pick`, `Lists`, `List`, `Remove`, `Title`: as their callers have a 2 today; the worker goes through **every** caller of `_plCall` and lists them in the report with what a 2 does there.

## 3. The reason of a failed tool

`$this.Why`, not to be overridden: RESULT = one line for the user from the job of this call, for a member that gives up. `''` unless `Job` was rc 0 in this call: `TJOB_*` may still hold kfm's last copy.

The batch that is blamed: the first whose status is not 0 and that was not added with `-i`; only if there is none, the first `-i` batch that failed. TOOL is `tjob.toolOf`; for `sh` it is `the tool`.

1. status 126 or 127: the batch's first line whole (tjob writes `X: command not found`), without one `TOOL cannot be run`;
2. else the batch's first line in `TJOB_LINES` (by `TJOB_LINES_BATCH`), without a leading `TOOL: `;
3. no line: 125 `TOOL was not started`; 129 to 192 `TOOL was killed (signal N)`; 254 `TOOL: its status was lost`; `''` (it could not be killed) `TOOL could not be stopped`; any other `TOOL ended with status N` (255 is ssh's own failure, no signal);
4. nothing failed: `''`.

At most 1000 characters, control characters as `?`. The class comment says:

* a message with a password in it is the plugin's to keep back (PLAN 3.3, `Title`);
* the listing goes to a sink (`-o`): without it the first line may be a line of the listing;
* a line with ` -> ` is progress to tjob and not among the lines;
* a parser's own reason (`tarchive.listRead`) goes before `Why`;
* what starts processes before the job (`tarchive.listJob`) is not reached by an Esc.

An error of bash's own in a **subshell** of a member (a `$( )`, the function of `tjob.add -P / -p / -q`) is not held by `_plDo`: bash ends the subshell with rc 1. In a batch that is status 125 and bash's message is among the batch's lines, so `Why` gives it; in a `$( )` the member sees rc 1 and an empty text. The class comment says both.

## 4. What must hold while the box is up

The box runs kfm's event loop inside the member, inside `_plDo`'s `eval`. While it does:

* no other action starts: the box is modal; the menu, the F keys, the mouse outside it do nothing;
* the terminal's size changes: the box and the panels are drawn anew, the panel shows its old rows;
* the end of input: section 2; kfm ends as it does from any box;
* an error of bash's own in a function of `tjob.add -l` **while the box is up**: today kfm goes on, but `__FV_VW_TOPVIEW` keeps the deleted box. `_plDo` puts it back;
* TERM or HUP: kfm ends in fv.video's trap (143, 129) inside the member; the watchdog ends the tool and removes the folder. `Close` does not run then (F14, as when the window is closed);
* an error of bash's own in the member after the job: job ended, box away, `an error in the plugin`, the panel as it was;
* the member's own `IFS`, `set` options, stdin, stdout and stderr (`/dev/null`) do not change what the box draws or reads.

## 5. After a failure or an Esc

| when | the panel | said | `Close` |
|---|---|---|---|
| `Open`: a tool fails | as it was | `Cannot open NAME:DATA: REASON` once | none |
| `Open`: Esc | as it was | nothing | only if it returned 0 |
| `Open` good, `Read`: a tool fails | as it was | `Cannot read NAME:PLACE: REASON` once | once |
| `Open` good, `Read`: Esc | as it was | nothing | once |
| Enter, Up, a place of the history, `Read` fails / Esc | rows, focus, marks, place as they were | once / nothing | none |
| Ctrl+R, `Read` fails / Esc | the same | once / nothing | none |

In none of them a record in the history, and with P2b no row of `Source` is left when the object goes.

## Tests

New `fv.fm/tests/065_PluginJob.sh` (keys and boxes) and `066_PluginJobEnd.sh` (the ends: signals, end of input). `fm_tstplug.sh` gets a knob for a real job: a listing by a small tool of the test into `tjob.sink`, read by `mapfile`, with a time to wait and a status.

* the table of §5, each row, with the calls written down by the test plugin, the texts whole, the panel's rows, focus, marks, title and history before and after;
* a plugin that cancels its own job and returns 1 with a reason: the box with the reason; a second `Job` after the user's Esc: rc 1, no box;
* a member that ignores the cancel: returns 0 with arrays filled, returns 1 with a reason, ends the job itself or not: always as Esc;
* the late box by `__FV_FM_PLL`: 60 s, the box was never drawn; 1 us, it was; Esc as the first event, after Down; a Space and an Enter do not cancel; Down in the quiet time reaches the panel;
* two runs in one job, the second quiet and short, with the box of the first up: kfm lives, several times over;
* a 2 of `Has`, `Source`, `Can`: no box, nothing opened;
* one batch, three batches: the lines of the box; at 80x25 and 40x12; a long title, one with a line feed and an escape sequence;
* `Why`: every case of §3, two failed batches (the first counts), an `-i` batch before a real one, `env A=b TOOL`, `sh`, 255, a message of 5000 characters, a job without a failure, no job in this call after a copy of kfm's;
* §4: each point; after each no process of the tool's, no folder `.kfm-job-*`, no job open, the next key reaches the panel;
* the member's job has a way to a session (`tjob.get session` in the member) where K0 has one, kfm's own jobs have none;
* two `Read` in a row (`Open`, then `Read`, each with a job); a job open before the call is not touched (053 has it);
* a copy, a delete and a count of kfm's own: their box as before, their batches without the session's prefix.

**How the tests run.** An error of bash's own ends the shell that has it: those cases run in the main shell with a member without `eval`, as 058, 062 and 064 do, not through `fm_run`. TERM and HUP need a terminal: as 006, which skips on Git-bash. No check may hang on a tool being quicker than a time: `true` took 85 to 145 ms here.

Mutants: `_jquiet` with a box up; Space cancels; the end of input lets the job run on; `Has` 2 taken for no; an `-i` batch blamed; `Why` without a job of this call; `__FV_VW_TOPVIEW` not put back; `-t` not given, given to kfm's own jobs; no late box; the cancel's mark lost at `tjob.end`; status 2 not forced for rc 0, for rc 1; the mark set by the plugin's own cancel, not emptied before the next call; `Close` missing or twice in each row; `Why` taking the last batch, a good one's line; the box left on the desktop; the arrays taken over after a cancel; the history written.

## Documents

The class comment (`Job`, `Why`, the late box, subshells), `fv.fm/README.md`; PLAN §3.3 (`Why`), §3.6 (the sketch run as a real plugin, with a good and a missing archive), the row P3.

## Rules

As in [P2A_CARD.md](P2A_CARD.md), "Rules".

## Done when

1. The new tests, 001, 037, 051 to 060, 062 to 064, 068, 069, 031, the tests of the counts (named in the report) and fileops 021 are green on Git-bash, one at a time; the new ones and 001 on Cygwin; counts. ShellCheck; lints 002, 016, 017.
2. The mutants are killed, a table with their tests.
3. Times, median of 3 on Git-bash: a `Read` with a job of one quick tool, beside the same tool run by `$( )`; F5 of one file before and after.
4. A report: changes with line numbers, counts, mutants, times, deviations with reasons, unclear points.
