# P3 — `Open` and `Read` as jobs

Compared with the code after P2c and K0 (kcl ab0705f), 2026-12-31.
Plan: [PLAN.md](PLAN.md) §3.3 (`Job`, `Open`, `Read`), §3.6, facts F20, F26, F27. Base: P2c, K0 ([K0_CARD.md](K0_CARD.md)). Where this card is more exact, the card counts.

## What is there already (P1b, tests 053 and 055)

`TFmPlugin.Job` opens `fv.fm.jobNew`; the box, its Esc and Ctrl+C are those of kfm's own jobs; `_plCall` ends a job that a member has left open and takes the box away; rc 2 of `Open` and `Read` shows no reason.
So a plugin can run tools today. What is missing is what a slow or a failing one needs.

## 1. `Job [TITLE]`

* The job has no terminal: `fv.fm.jobNew` takes `-t` beside `-s` and hands it to `tjob.new`; only `Job` gives it. kfm's own jobs stay as they are.
* TITLE is foreign text: control characters as `?`, cut to the box (`_nm`). Empty: `Reading`.
* **The box comes late**, after 0.3 s: `fv.fm._jblate 300000`, as the counts have it (`_jquiet`): a listing of 50 ms must not flash a box. An Esc before that brings the box and cancels on it; a key typed meanwhile goes to the panel afterwards.
* What the box shows for a plugin's job (`JB[plug]`): the first line the tool's name, or what the plugin says (`fv.fm._jbsay TEXT`, named in the class comment; control characters as `?`); with **one** batch in the job the second line is the time that has passed (`12 s`) and there is no bar, for nobody knows the end; with more, `N of M` and the bar as now.
* rc 1 also when the user has cancelled a job of this very call (below): no second box after an Esc.

## 2. The user's Esc is never a good answer

`__FV_FM_PLX`, a global: `_plCall` empties it, `_jdlg` sets it to 1 where it cancels a running job because the box was ended (Esc, Ctrl+C, the button, the end of input). It outlives `tjob.end` (F27) and a further job.
**Not** for a cancel of the plugin's own (`tjob.cancel` in a function of `tjob.add -l`, a listing over its limit): there the member's rc 1 and its reason count.

With the mark set the call's status is 2, whatever the member returned: rc 0 with half a listing, or rc 1 with a reason that is only the kill. For every member, `Pick` too.
`Open` that returned 0 all the same has opened something: `_plOpen` has to know it (`_plCall` leaves the member's own status in `__FV_FM_PLX`, `0` or `1`, when it makes a 2 of it): `Close` is called once, then the object is deleted. After its own rc 1 or 2: no `Close`, as now.
A job that ended by itself in the moment of the Esc was not running any more: no mark, the listing is whole.

## 3. The reason of a failed tool

`$this.Why`, not to be overridden: RESULT = one line for the user from the last job, for a member that gives up:

1. the first line in `TJOB_LINES` of the first batch whose status is not 0 (its number is in `TJOB_LINES_BATCH`), without the leading `TOOL: `;
2. no such line: `TOOL ended with status N`; 126, 127: `TOOL cannot be run`; 125: `TOOL was not started`; 128+N: `TOOL was killed (signal N)`; 254: `TOOL: its status was lost`;
3. nothing failed: `''`.

At most 1000 characters, control characters as `?`. The rule for messages with a password in them is the plugin's (§3.3, `Title`): the class comment says so.
An error of bash's own in a **subshell** of a member (a `$( )`, the function of `tjob.add -P / -p / -q`) is not held by `_plDo`: bash ends the subshell with rc 1. In a batch that is status 125 and bash's message is among the batch's lines, so `Why` gives it; in a `$( )` the member sees rc 1 and an empty text. The class comment says both.

## 4. What must hold while the box is up

The box runs kfm's event loop inside the member, inside `_plDo`'s `eval`. While it does:

* no other action starts: the box is modal; the menu, the F keys, the mouse outside it do nothing;
* the terminal's size changes: the box and the panels are drawn anew, the panel shows its old rows;
* the end of input: the job is cancelled, the call's status is 2, kfm ends as it does from any box;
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
* quick (0.05 s): the box was never drawn; slow: it was; Esc before 0.3 s;
* one batch, three batches: the lines of the box; at 80x25 and 40x12; a long title, one with a line feed and an escape sequence;
* `Why`: every case of §3, two failed batches (the first counts), a message of 5000 characters, a job without a failure;
* §4: each point; after each no process of the tool's, no folder `.kfm-job-*`, no job open, the next key reaches the panel;
* the tool opens `/dev/tty`: the screen stays as it was (where K0 has a way to a session);
* two `Read` in a row (`Open`, then `Read`, each with a job); a job open before the call is not touched (053 has it);
* a copy, a delete and a count of kfm's own: their box as before, their batches without the session's prefix.

Mutants: `-t` not given, given to kfm's own jobs; no late box; the cancel's mark lost at `tjob.end`; status 2 not forced for rc 0, for rc 1; the mark set by the plugin's own cancel, not emptied before the next call; `Close` missing or twice in each row; `Why` taking the last batch, a good one's line; the box left on the desktop; the arrays taken over after a cancel; the history written.

## Documents

The class comment (`Job`, `Why`, the late box, subshells), `fv.fm/README.md`; PLAN §3.3 (`Why`), §3.6 (the sketch run as a real plugin, with a good and a missing archive), the row P3.

## Rules

As in [P2A_CARD.md](P2A_CARD.md), "Rules".

## Done when

1. The new tests, 001, 051 to 060, 062 to 064, 068, 069, 031, the tests of the counts (named in the report) and fileops 021 are green on Git-bash, one at a time; the new ones and 001 on Cygwin; counts. ShellCheck; lints 002, 016, 017.
2. The mutants are killed, a table with their tests.
3. Times, median of 3 on Git-bash: a `Read` with a job of one quick tool, beside the same tool run by `$( )`; F5 of one file before and after.
4. A report: changes with line numbers, counts, mutants, times, deviations with reasons, unclear points.
