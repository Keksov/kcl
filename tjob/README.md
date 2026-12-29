# kcl/tjob — a list of tools run in the background, safely

Runs external tools one after the other while the script goes on: the job is polled, never waited for in a
way that holds the script up. A cancel kills the running tool and everything it started, and removes the private staging
folder; a watchdog process does both when the script itself is killed. Plain functions, no class, no screen. A kcl
unit of its own (no FPC class); [kfm](../fv.fm/README.md) deletes, copies and moves with it.

> **The contract is being made.** The code was moved out of kfm as it was. It still answers in `REPLY`
> and not in `RESULT`, there is one job at a time, and the names on the disk (`.kfm-job-…`, `.kfm-mf-…`),
> in the messages (`kfm: …`) and in the tools' environment (`__KFM_JOB`) are kfm's. All of this may change;
> do not build on it yet.

A copy that is whole or not there:

```bash
source /path/to/kbool/kbool.sh
kk.uses tjob

if [[ -e /backup/tree || -L /backup/tree ]]; then echo "/backup/tree is there" >&2; exit 1; fi
tjob.new || exit
if ! tjob.stage /backup; then echo "no staging folder: $REPLY" >&2; tjob.end; exit 1; fi
S=$REPLY                            # /backup/.kfm-job-PID-K, on the target's own file system
tjob.add -- cp -R -- /data/tree "$S/"
r=1
if tjob.run && (( REPLY == 0 )); then mv -- "$S/tree" /backup/ && r=0; fi
if (( ${#TJOB_LINES[@]} )); then printf '%s\n' "${TJOB_LINES[@]}" >&2; fi
tjob.end                            # the staging folder removed
exit "$r"
```

## Calls

One job at a time, open from `tjob.new` to `tjob.end`. Every call returns, none exits.

| Call | What | Status |
|---|---|---|
| `tjob.new [-s]` | a job; `-s`: a failing tool's batch stops the job | 1 one is open |
| `tjob.stage T` | the staging folder `T/.kfm-job-PID-K` (plain `mkdir`, on T's file system), the watchdog started; `REPLY` its path | 1: `REPLY` busy, notdir or mkdir |
| `tjob.scan [-d HOW] ITEMS [TOP]` | the pre-scan of the absolute paths in the array ITEMS: scan batches of `find -P`, run at once like any batch (a cancel works); per item `TJOB_ENTRIES` entries, `TJOB_BYTES` bytes and `TJOB_MOUNTS` where devices can be read — `find -printf`, else a `stat` per item batch (`find -P ITEM -exec stat -c|-f %d {} +`: HOW 1 GNU's, 2 BSD's, 0 or `''` none) — (`''` without, or not trusted: a failed TOP batch, a batch whose item records are not one each): 1 a mount point inside (an entry on another device), 2 the item itself on another device than TOP (an absolute folder, the items' own: one more batch, `find -P TOP -maxdepth 0` or `stat … -- TOP`, first); the total: `tjob.get ents` | 0 (`REPLY` find's status), 1 cancelled, 2 a path that is not absolute, another HOW, 3 no open job or batches waiting |
| `tjob.split ITEMS [N [B]]` | `TJOB_SPLIT` = each batch's first index, then the count: at most N items (200) and B bytes (65536, C-locale bytes + 1 each); an item is never split | 0 |
| `tjob.batches [-s] PRE POST ITEMS` | a batch per split: the words of PRE, the items, the words of POST (arrays by name); weight the item count, `-s` the scan's entries | 2 (tjob.add's) |
| `tjob.add [-w W] [-c DIR FD] [-k] [-o FILE] [-i] [-l FUNC] [-P FUNC] [-p FUNC] [-q FUNC] [--] TOOL ARG…` | one batch, of an open job that does not run or, from the job's own work function (`tjob.work`), of the running one; `-w`: its weight in `n of N`; `-o`: its stdout into FILE (`tjob.sink` makes one); `-i`: an inner batch, a question of the job's own: its status is no failure of the job; `-l`: `FUNC LINE` gets each of its lines (rc 1: kept as a message); `-k`: with `-c`, its operands are left as they are (none held or taken out: a copy's); `-c`: run in DIR, which must be `-ef /dev/fd/FD` after `cd -P` (or, where `tjob.hold` kept its physical path, be that path; else status 125, nothing run; on the Windows runtimes its `./NAME` operands that are real folders or regular files held open, in a batch of more than one those that cannot be held not run, and the check made again); `-P`, `-p`, `-q`: functions called in the batch's own process (below) | 2, nothing added: a W or FD that is no number, an option without its word, no function FUNC, `-q` without `-c`, TOOL empty, `-…`, `…=…`; no open job, a cancelled one, one that runs (but for its work function) |
| `tjob.get KEY` | `REPLY` = the staging folder (`stage`), the job's own folder in it (`mfd`), the message lines that had no room (`lost`), the progress lines so far (`lines`), the scan's `ents`, `dirs` and `sm` (how it was read), `state` (idle, new, run, done, stop, cancel) | 2 another KEY (`REPLY` empty) |
| `tjob.count` | `REPLY` = the number of batches, which is the number of the one added next | 0 |
| `tjob.isOpen`, `tjob.isReady`, `tjob.isRunning`, `tjob.isCancelled` | is there a job; is it open with nothing running or waiting; does it run; was it cancelled | 0 yes, 1 no |
| `tjob.state ARR`, `tjob.silent` | all that one drawing of the job needs, into the associative array ARR (what the batch is, `n` of `of`, its number, the last progress line, the entries); `REPLY` = how long the batch has been silent, in microseconds | 0 |
| `tjob.keep [0\|1]` | 1 (or none): a cancel leaves the staging folder to `tjob.end`; 0: it removes it, as in a new job | 2 another word, no job |
| `tjob.moved DIR` | the target folder has the path DIR by now; the staging folder is followed when it is there | 1 not followed: nothing is removed then, `tjob.end` says `refused`; 2 no DIR, no target folder |
| `tjob.run` | the batches not run yet | 0 all ran (`REPLY` the failed ones), 1 cancelled, 2 stopped (`-s`), 3 no open job |
| `tjob.cancel` | the running tool and its tree killed, the staging folder removed | |
| `tjob.end` | the staging folder removed, the watchdog stopped | 1 the folder is still there (`REPLY` kept / refused / stuck) |
| `tjob.onWait [FUNC]` | FUNC is called when a run's first batch runs, polls the job (`tjob.poll 0`, again and again) and returns when it is over; without one, or when it returns early, the runner polls by itself | 2 no such function, no job, one that runs |
| `tjob.onRemove [FUNC]` | `FUNC PATH` is called, by the watchdog too, for a staging folder that `rm` could not remove whole | 2 as `onWait`; the staging folder is there already |

Also called by kfm, described in the comments of `tjob.sh`: `poll`, `work`, `workAdd`, `progress`,
`progressBase`, `sink`, `folder`, `live`, `tool`, `findPrints`, `isStage`, `isHere`, and the folders held open by an fd
(`hold`, `held`, `heldAt`, `heldRef`, `heldNum`, `heldTells`, `heldPath`).

Results, read-only for the caller: `TJOB_STATUS[b]` the status of batch b, `TJOB_LINES` the tools' messages,
`TJOB_LINES_BATCH` their batches, `TJOB_SPLIT`, `TJOB_ENTRIES`, `TJOB_BYTES`, `TJOB_MOUNTS`. Every other variable
is private.

The functions of a batch (`tjob.add -P`, `-p`, `-q`) are called in its process as `FUNC B ARGV [FD]`: the batch's
number, the name of the array with the tool's words (FUNC may take operands out), for `-q` the fd of `-c`. The order there: the
watchdog is told; `-P`, with every fd of the caller's still open (stdin is `/dev/null`); the fds are closed but the one of `-c`; stderr joins the batch's lines, stdin is
`/dev/null`; `-p`: an fd opened by it reaches the tool; the folder of `-c` is entered and its operands held;
`-q`; the output file; the tool. When one returns a status that is not 0, or leaves no word, the tool is not run
and the batch's status is 125; what it prints is among the batch's lines. It must return: an `exit 0` in it would pass for the tool's.

How a batch runs, how its output is read, what a cancel does and what the watchdog does:
[kfm's README](../fv.fm/README.md#the-job-runner).

## Tests

`bash kcl/tjob/tests/tests.sh`; the runner's own large test is still in kfm's suite
(`kcl/fv.fm/fileops/tests/021_Jobs.sh`).
