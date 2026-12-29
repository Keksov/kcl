# kcl/tjob — a list of tools run in the background, safely

Runs external tools one after the other while the script goes on: the job is polled, never waited for in a
way that holds the script up. A cancel kills the running tool and everything it started, and removes the private staging
folder; a watchdog process does both when the script itself is killed. Plain functions, no class, no screen. A kcl
unit of its own (no FPC class); [kfm](../fv.fm/README.md) deletes, copies and moves with it.

A copy that is whole or not there:

```bash
source /path/to/kbool/kbool.sh
kk.uses tjob

if [[ -e /backup/tree || -L /backup/tree ]]; then echo "/backup/tree is there" >&2; exit 1; fi
tjob.new || exit
if ! tjob.stage /backup; then tjob.get why; echo "no staging folder: $RESULT" >&2; tjob.end; exit 1; fi
S=$RESULT                           # /backup/.kcl-job-PID-K, on the target's own file system
tjob.add -- cp -R -- /data/tree "$S/"
r=1
if tjob.run && (( RESULT == 0 )); then mv -- "$S/tree" /backup/ && r=0; fi
if (( ${#TJOB_LINES[@]} )); then printf '%s\n' "${TJOB_LINES[@]}" >&2; fi
tjob.end                            # the staging folder removed
exit "$r"
```

## Calls

One job at a time, open from `tjob.new` to `tjob.end`. Every call returns, none exits, none prints anything.

A value is in `RESULT`, with status 0. Status 1: there is none, `RESULT` is `''`. Status 2: a malformed call, `RESULT`
is `''` and nothing has changed. A failure leaves no word in `RESULT` that could be taken for a path: the word is
`tjob.get why`. **`REPLY` is kept by every call**, and `RESULT` too by a call that has nothing to answer (`—` below), at
any status. Without an open job `cancel`, `poll`, `progress`, `progressBase` and `end` do nothing and say 0, so that a clean-up
may call them at any time.

| Call | What | `RESULT` | Else |
|---|---|---|---|
| `tjob.new [-s] [-m MARK]` | a job; `-s`: a failing tool's batch stops the job; MARK (`kcl`): below | — (`''` when it fails) | 1 one is open; 2 another word, a MARK that cannot be |
| `tjob.stage T` | the staging folder `T/.MARK-job-PID-K` (plain `mkdir`, on T's file system), the watchdog started; T an absolute path: a relative one would be another folder's after a `cd` | its path | 1, `why`: `busy` (there is one, or no job that could have one), `notdir`, `mkdir`; 2 T is not absolute |
| `tjob.scan [-d HOW] ITEMS [TOP]` | the pre-scan of the absolute paths in the array ITEMS: scan batches of `find -P`, run at once like any batch (a cancel works); per item `TJOB_ENTRIES` entries, `TJOB_BYTES` bytes and `TJOB_MOUNTS` where devices can be read — `find -printf`, else a `stat` per item batch (`find -P ITEM -exec stat -c\|-f %d {} +`: HOW 1 GNU's, 2 BSD's, 0 or `''` none) — (`''` without, or not trusted: a failed TOP batch, a batch whose item records are not one each): 1 a mount point inside (an entry on another device), 2 the item itself on another device than TOP (an absolute folder, the items' own: one more batch, `find -P TOP -maxdepth 0` or `stat … -- TOP`, first); the total: `tjob.get ents` | the first scan batch's status that is not 0, or 0 | 1 cancelled; 2 no such array, a path that is not absolute, another HOW; 3 no open job, or batches waiting |
| `tjob.split ITEMS [N [B]]` | `TJOB_SPLIT` = each batch's first index, then the count: at most N items (200) and B bytes (65536, C-locale bytes + 1 each); an item is never split | how many batches | 2 no such array, an N or B that is no number |
| `tjob.batches [-s] PRE POST ITEMS` | a batch per split: the words of PRE, the items, the words of POST (arrays by name); weight the item count, `-s` the scan's entries | the first one's number; with no item none is made and it is the next one's | 2, none added |
| `tjob.add [-w W] [-c DIR FD] [-k] [-o FILE] [-i] [-l FUNC] [-P FUNC] [-p FUNC] [-q FUNC] [--] TOOL ARG…` | one batch, of an open job that does not run or, from the job's own work function (`tjob.work`), of the running one; `-w`: its weight in `n of N`; `-o`: its stdout into FILE, a plain file that is there (`tjob.sink` makes one), by its absolute path; `-i`: an inner batch, a question of the job's own: its status is no failure of the job; `-l`: `FUNC LINE` gets each of its lines (rc 1: kept as a message); `-k`: with `-c`, its operands are left as they are (none held or taken out: a copy's); `-c`: run in DIR, which must be `-ef /dev/fd/FD` after `cd -P` (or, where `tjob.hold` kept its physical path, be that path; else status 125, nothing run; on the Windows runtimes its `./NAME` operands that are real folders or regular files held open, in a batch of more than one those that cannot be held not run, and the check made again); `-P`, `-p`, `-q`: functions called in the batch's own process (below) | its number | 2, nothing added: a W that is no number, an FD that is not open or not on a folder, an option without its word, no function FUNC, `-q` without `-c`, TOOL empty, `-…`, `…=…`; no open job, a cancelled one, one that runs (but for its work function) |
| `tjob.workAdd FN` | a work batch: FN, a function of this process, a part of the work a poll (`tjob.work`) | its number | 2 no function FN, or as `add` |
| `tjob.get KEY` | what the job knows; the last one's when none is open: the staging folder (`stage`), the job's own folder in it (`mfd`), the message lines that had no room (`lost`), the progress lines so far (`lines`), the scan's `ents`, `dirs` and `sm` (how it was read), `state` (idle, new, run, done, stop, cancel), how many tools have failed (`fail`), the word of the last `stage` or `end` when that failed (`why`) | the value, which can be `''` | 2 another KEY |
| `tjob.count` | the number of batches, of the last job when none is open | the number | |
| `tjob.isOpen`, `tjob.isReady`, `tjob.isRunning`, `tjob.isCancelled` | is there a job; is it open with nothing running or waiting; does it run; was it cancelled | — | 1 no |
| `tjob.state ARR` | all that one drawing of the job needs, into the associative array ARR: what the batch is (`kind`), `n` of `of`, its number (`b`), the last progress line (`cur`), `lines`, `ents` | — | 2 no such array |
| `tjob.silent` | how long the batch has been silent | the microseconds | 1 the last poll had to stop, there may be more; no job |
| `tjob.keep [0\|1]` | 1 (or none): a cancel leaves the staging folder to `tjob.end`; 0: it removes it, as in a new job | — | 2 another word, no job |
| `tjob.moved DIR` | the target folder has the absolute path DIR by now; the staging folder is followed when it is there | — | 1 not followed: nothing is removed then, `tjob.end` says `refused`; 2 no such DIR, no target folder |
| `tjob.run` | the batches not run yet | how many of the job's tools failed | 1 cancelled; 2 stopped (`-s`: `tjob.get fail`); 3 no open job |
| `tjob.cancel` | the running tool and its tree killed, the staging folder removed | — | |
| `tjob.end` | the staging folder removed, the watchdog stopped | — (`''` when it fails) | 1 the folder is still there, `why`: `kept`, `refused`, `stuck` |
| `tjob.onWait [FUNC]` | FUNC is called when a run's first batch runs, polls the job (`tjob.poll 0`, again and again) and returns when it is over; without one, or when it returns early, the runner polls by itself | — | 2 no such function, no job, one that runs |
| `tjob.onRemove [FUNC]` | `FUNC PATH` is called, by the watchdog too, for a staging folder that `rm` could not remove whole | — | 2 as `onWait`; the staging folder is there already |

Also there, described in the comments of `tjob.sh`: `poll`, `work`, `progress`, `progressBase`, `live`, `tool`,
`findPrints`, `isStage`, `isHere`, `held`, `heldTells` and `heldPath` (`RESULT` kept); `sink`, `folder` and the folders held
open by an fd, `hold`, `heldAt`, `heldRef`, `heldNum` (the value in `RESULT`).

**MARK**: 1 to 32 ASCII letters, digits, `_` and `-`, the first no `-`. It is in the names on the disk —
`.MARK-job-PID-K`, in it `.MARK-mf-PID-K` for the job's own files — and in the runner's messages (`MARK: …`). A folder is
removed only when it is this job's and has its MARK. The entry of the tools' environment by which a cancel
finds them, `__TJOB=…`, is the same whatever the MARK.

**An array by name**: its name must not begin with `__tj`, `__TJ_`, `TJOB_` or `__kk`, nor be `RESULT`, `REPLY` or `IFS`:
the unit's own (status 2). ITEMS is indexed from 0 without a hole.

Results, read-only for the caller: `TJOB_STATUS[b]` the status of batch b, `TJOB_LINES` the tools' messages,
`TJOB_LINES_BATCH` their batches, `TJOB_SPLIT`, `TJOB_ENTRIES`, `TJOB_BYTES`, `TJOB_MOUNTS`. Every other variable
is private.

The functions of a batch (`tjob.add -P`, `-p`, `-q`) are called in its process as `FUNC B ARGV [FD]`: the batch's
number, the name of the array with the tool's words (FUNC may take operands out), for `-q` the fd of `-c`. The order there: the
watchdog is told; `-P`, with every fd of the caller's still open (stdin is `/dev/null`); the fds are closed but the one of `-c`; stderr joins the batch's lines, stdin is
`/dev/null`; `-p`: an fd opened by it reaches the tool; the folder of `-c` is entered and its operands held;
`-q`; the output file; the tool. When one returns a status that is not 0, leaves no word, or does not return (`exit`, with
any status, `set -e`, `${x?}`), the tool is not run
and the batch's status is 125; what it prints is among the batch's lines. It sets no EXIT trap of its own: that one is the runner's.

How a batch runs, how its output is read, what a cancel does and what the watchdog does:
[kfm's README](../fv.fm/README.md#the-job-runner).

## Tests

`bash kcl/tjob/tests/tests.sh` (`FM_TJOB_FILE=FILE`: a copy of `tjob.sh` in its place, for mutants); the runner's own large test is still in kfm's suite
(`kcl/fv.fm/fileops/tests/021_Jobs.sh`).
