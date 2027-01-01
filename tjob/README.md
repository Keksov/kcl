# kcl/tjob — a list of tools run in the background, safely

`tjob` runs external tools (`cp`, `rm`, `find`, `tar`, any program on `PATH`) one after the other while your script
goes on: the job is polled, never waited for in a way that holds the script up. So a script can show progress, look at
the keyboard or a signal, and cancel.

* A **cancel** kills the running tool and everything it started.
* The tools can be run **without a terminal** (`tjob.new -t`), so that none of them asks on the screen or takes keys.
* A job can have a private **staging folder** next to the target: the tools write there, the script moves the result
  into place at the end. A cancel removes it.
* A **watchdog** process does both, the kill and the removal, when the script itself is gone, `kill -9` included (not
  a KILL of its whole process group: "When the script is killed").

Plain functions: no class, no screen, nothing printed. A kcl unit of its own (no FPC class). Needs bash 5.1 or later
and runs on Linux, macOS, FreeBSD and the Windows runtimes (Git-bash, MSYS2, Cygwin).

## A copy with progress that can be cancelled

The folder SRC is copied into the folder DIR, whole or not at all. Ctrl+C, SIGTERM or SIGHUP cancels.

<!-- example: tests/020_Readme.sh runs this script as it is here, with /path/to/kbool replaced -->
```bash
#!/usr/bin/env bash
# copytree.sh SRC DIR - the folder SRC copied into the folder DIR, whole or not at all
source /path/to/kbool/kbool.sh
kk.uses tjob

if (( $# != 2 )) || [[ $1 != /* || $2 != /* || ! -d $1 || ! -d $2 ]]; then
    echo "usage: copytree.sh SRC DIR (two folders, absolute paths)" >&2
    exit 2
fi
src=("${1%/}") dir=$2
name=${src[0]##*/}
if [[ -e $dir/$name || -L $dir/$name ]]; then echo "$dir/$name is there" >&2; exit 1; fi

stop=0
trap 'stop=1' INT TERM HUP

# the polls of the job, ours while a run is on: progress, and a cancel when a signal came
watch() {
    local -A now=()
    local shown=''
    while tjob.isRunning; do
        if (( stop )); then tjob.cancel; return; fi
        tjob.poll 1
        tjob.state now
        if [[ ${now[kind]} == tool && ${now[n]} != "$shown" ]]; then
            shown=${now[n]}
            echo "$shown of ${now[of]}"
        fi
    done
}

tjob.new || exit 1
tjob.onWait watch
r=1 stage=''
if ! tjob.stage "$dir"; then
    tjob.get why
    echo "no staging folder in $dir: $RESULT" >&2
else
    stage=$RESULT
    tjob.scan src                       # how many entries, for "N of M"
    pre=(cp -R -P -p -v --) post=("$stage/")
    tjob.batches -s pre post src        # cp -R -P -p -v -- SRC STAGE/
    tjob.live "$RESULT"                 # cp's lines through a file: faster to read
    if (( ! stop )) && tjob.run && (( RESULT == 0 )); then
        mv -- "$stage/$name" "$dir/" && r=0
    fi
fi
if (( ${#TJOB_LINES[@]} )); then printf '%s\n' "${TJOB_LINES[@]}" >&2; fi
if (( stop && r )); then echo cancelled >&2; r=130; fi
if ! tjob.end; then                     # the staging folder removed
    tjob.get why
    echo "the staging folder $stage is still there: $RESULT" >&2
    r=1
fi
if (( r == 0 )); then echo "copied to $dir/$name"; fi
exit "$r"
```

## A job, step by step

1. `tjob.new` opens a job. One at a time.
2. `tjob.stage T` (when the tools write something) makes the staging folder in T.
3. `tjob.add`, `tjob.batches` queue **batches**. A batch is one run of one tool.
4. `tjob.run` runs the batches that have not run, one after the other. More can be added and run again.
5. `tjob.end` removes the staging folder and closes the job. The results stay until the next `tjob.new`.

`tjob.run` polls the job by itself. A script that wants to do something meanwhile gives `tjob.onWait` a function:
it is called once a run's first batch runs, and calls `tjob.poll` until the job stops running (the example above).

## Calls

Every call returns, none exits, none prints anything.

A value is in `RESULT`, with status 0. Status 1: there is none, `RESULT` is `''`. Status 2: a malformed call, `RESULT`
is `''` and nothing has changed. A failure leaves no word in `RESULT` that could be taken for a path: the word is
`tjob.get why`. **`REPLY` is kept by every call**, and `RESULT` too by a call that has nothing to answer (`—` below), at
any status. Without an open job `cancel`, `poll`, `progress`, `progressBase` and `end` do nothing and say 0, so that a
clean-up may call them at any time.

| Call | What | `RESULT` | Else |
|---|---|---|---|
| `tjob.new [-s] [-t] [-m MARK]` | a job, the options in any order; `-s`: a failing tool's batch stops the job; `-t`: the tools have no terminal ("No terminal" below); MARK (`kcl`): below | — (`''` when it fails) | 1 one is open; 2 another word, `-t` twice, a MARK that cannot be |
| `tjob.stage T` | the staging folder `T/.MARK-job-PID-K` (plain `mkdir`, on T's file system), the watchdog started; T an absolute path: a relative one would be another folder's after a `cd` | its path | 1, `why`: `busy` (there is one, or no job that could have one), `notdir`, `mkdir`; 2 T is not absolute |
| `tjob.stage -p [T]` | the same, a **private** folder: made with mode 700, where the file system has modes (a mount without ACLs, Git-bash, keeps 755). Without T: in `$TMPDIR` when that is an absolute path (`C:\…` is none) of a folder that can be written, else in `/tmp`. For what others may not read, names included | its path | as `stage`; 2 also an empty T, a word after it |
| `tjob.scan [-d HOW] ITEMS [TOP]` | the pre-scan of the absolute paths in the array ITEMS: batches of `find -P`, run at once like any batch (a cancel works). Per item k: `TJOB_ENTRIES[k]` its entries (itself too; 0 not there), `TJOB_BYTES[k]` the bytes of its files (only where find has `-printf`, else `''`), `TJOB_MOUNTS[k]` 1 a mount point inside (an entry on another device), 2 the item itself on another device than TOP (an absolute folder, the items' own), 0 neither, `''` not known. Devices are read by `find -printf`, else by the `stat` HOW names: 1 GNU's `-c %d`, 2 BSD's `-f %d`, 0 or none: not read. The total: `tjob.get ents` | the first scan batch's status that is not 0, or 0 | 1 cancelled; 2 no such array, a hole in it, a path that is not absolute, another HOW; 3 no open job, one cancelled before, one that runs, or batches waiting |
| `tjob.split ITEMS [N [B]]` | `TJOB_SPLIT` = each batch's first index, then the count: at most N items (200) and B bytes (65536, C-locale bytes + 1 each); an item is never split, one over B is a batch alone | how many batches | 2 no such array, an N or B that is no number |
| `tjob.batches [-s] PRE POST ITEMS` | a batch per split: the words of PRE, the items, the words of POST (arrays by name); weight the item count, `-s` the scan's entries | the first one's number; with no item none is made and it is the next one's | 2, none added |
| `tjob.add [-w W] [-c DIR FD] [-k] [-o FILE] [-f FD [-f FD]] [-i] [-l FUNC] [-P FUNC] [-p FUNC] [-q FUNC] [--] TOOL ARG…` | one batch, of an open job that does not run or, from the job's own work function (`tjob.work`), of the running one; the options: below | its number | 2, nothing added: a W that is no number, an FD that is not open or not on a folder (where `tjob.heldTells` says no, macOS: any FD that is not `tjob.hold`'s), a FILE that is no absolute path, an FD of `-f` that is no number or not open, a third `-f`, an option without its word, no function FUNC, `-q` without `-c`, TOOL empty, `-…`, `…=…`; no open job, a cancelled one, one that runs (but for its work function) |
| `tjob.workAdd FN` | a work batch: FN, a function of this shell, a part of the work a poll (`tjob.work`) | its number | 2 no function FN, or as `add` |
| `tjob.run` | the batches not run yet | how many of the job's tools failed | 1 cancelled; 2 stopped (`-s`: how many, `tjob.get fail`); 3 no open job, or one that runs |
| `tjob.poll [0\|1]` | one poll of the running batch: its output read, at its end the next batch started. 0 (or none): does not wait for output, about 30 ms at most; 1: waits up to 0.25 s for it | — | 2 another word |
| `tjob.onWait [FUNC]` | FUNC is called once a run's first batch runs, polls the job (`tjob.poll`) and returns when it is over; without one, or when it returns early, the runner polls by itself | — | 2 no such function, no job, one that runs |
| `tjob.onRemove [FUNC]` | `FUNC PATH` is called, by the watchdog too, for a staging folder that could not be removed whole | — | 2 as `onWait`; the watchdog runs already (after `stage` or a run) |
| `tjob.cancel` | the running tool and its tree killed, the staging folder removed (not after `tjob.keep`, nor while a process the kill left alive remains) | — | |
| `tjob.keep [0\|1]` | 1 (or none): a cancel leaves the staging folder to `tjob.end`; 0: it removes it, as in a new job | — | 2 another word, no job |
| `tjob.moved DIR` | the target folder has the absolute path DIR by now; the staging folder is followed when it is there | — | 1 not followed: nothing is removed then, `tjob.end` says `refused`; 2 DIR is not absolute, no open job that has had a staging folder |
| `tjob.end` | a running job cancelled, the staging folder removed, the watchdog stopped | — (`''` when it fails) | 1 the folder is still there, `why`: `kept` (it could not be removed), `refused` (it is not the job's folder any more), `stuck` (a process could not be killed) |
| `tjob.get KEY` | what the job knows; the last one's when none is open: the staging folder (`stage`), the job's own folder in it (`mfd`), the message lines that had no room (`lost`), the progress lines so far (`lines`), the scan's `ents`, `dirs` and `sm` (how it was read: 1 `-printf`, 2 `stat`, 0 names only), `state` (`idle`, `new`, `run`, `done`, `stop`, `cancel`), how many tools have failed (`fail`), the word of the last `stage` or `end` when that failed (`why`), how the tools lose the terminal (`session`: `setsid`, `perl`, `''` they do not) | the value, which can be `''` | 2 another KEY |
| `tjob.state ARR` | all that one drawing of the job needs, into the associative array ARR: what the batch is (`kind`: `tool`, `scan`, `inner`, `work`, `own`), `n` of `of`, its number (`b`), the last progress line (`cur`), `lines`, `ents` | — | 2 no such array, or a readonly one |
| `tjob.count` | the number of batches, of the last job when none is open | the number | |
| `tjob.toolOf B` | what batch B runs, also after `tjob.end`, until the next `tjob.new`: the tool's name without its folder. `env` is passed over with `-i`, `-`, `-u NAME`, `--` and `NAME=VALUE` words; before another option (`-S`), or with nothing after it, `env` is the name. **This call answers in `REPLY` too**: `info` for a batch of `add -i`, else `''` | the name | 1 a work batch (no tool); 2 B is no number of a batch (both: `RESULT` and `REPLY` `''`) |
| `tjob.isOpen`, `tjob.isReady`, `tjob.isRunning`, `tjob.isCancelled` | is there a job; is it open with nothing running or waiting (not a cancelled one); does it run; was it cancelled | — | 1 no |
| `tjob.guard [SECONDS]` | a read of yours with a timeout of SECONDS (as `read -t` takes it) comes next; without a word: it is over. For bash before 5.2: "A lost timeout" below | — | 2 no such number |
| `tjob.silent` | how long the batch has been silent | the microseconds | 1 the last poll had to stop, there may be more; no job |

Work done by your own function, a part a poll (so that progress and cancel work for it too):

| Call | What | `RESULT` | Else |
|---|---|---|---|
| `tjob.work FN` | FN is called again and again while it returns 0; 1: it is done. In an open job with nothing waiting it is a work batch of it, run at once; else a plain loop | — | 1 cancelled (or a `-s` job stopped by a batch FN added); 2 no function FN |
| `tjob.progress N [M]` | the `N of M` a work batch shows; N may be `+Q`, Q more than now | — | 2 an N or M that is no number |
| `tjob.progressBase` | what the inner batches added next show counts from the weight done now | — | |

A job's files and programs:

| Call | What | `RESULT` | Else |
|---|---|---|---|
| `tjob.folder` | the job's own folder in the staging folder, made once | its path | 1 no staging folder, or not made |
| `tjob.sink` | a new empty file there, for `add -o` | its path | 1 as `folder` |
| `tjob.live B` | batch B's stdout through such a file, read while it grows (a job without a staging folder keeps the pipe: status 0 all the same) | — | 2 not the number of a batch that waits |
| `tjob.tool OUT TOOL ARG…` | TOOL run once now, outside the job: locale, links, stdin and fds as a batch's; no mark, a cancel does not reach it. stdout and stderr into the file OUT | — | the tool's status; 2 no OUT, or a TOOL that `add` refuses (nothing run) |
| `tjob.findPrints` | does `find` take `-printf` (asked once) | — | 1 no |
| `tjob.isStage P` | may P be removed: it is this job's staging folder, a folder, no link, still in T | — | 1 no |

Held folders (for `add -c`): a folder is opened once, and later asked whether a path is still that folder.

| Call | What | `RESULT` | Else |
|---|---|---|---|
| `tjob.hold PATH` | an fd open on PATH; the caller closes it (`exec {fd}<&-`) | the fd | 1 not opened; 2 no PATH |
| `tjob.held PATH FD` | is PATH the folder the fd holds | — | 1 no; 2 FD is no number |
| `tjob.heldAt FD` | the path to compare with `-ef` | it | 2 |
| `tjob.heldRef FD` | the word that stands for the fd where a path goes | `/dev/fd/FD` | 2 |
| `tjob.heldNum REF` | the fd of such a word | the fd | 1 REF is no such word |
| `tjob.heldPath PATH REF` | as `held` for such a word, else PATH `-ef` REF | — | 1 no |
| `tjob.isHere FD` | is the working folder the one the fd holds | — | 1 no; 2 |
| `tjob.heldTells` | does `/dev/fd/FD` name what the fd holds here (not on macOS, nor on FreeBSD without fdescfs) | — | 1 no |

**MARK**: 1 to 32 ASCII letters, digits, `_` and `-`, the first no `-`. It is in the names on the disk —
`.MARK-job-PID-K`, in it `.MARK-mf-PID-K` for the job's own files — and in the runner's messages about a folder
(`MARK: …`). A folder is removed only when it has the name this job gave it and stands in T. The entry of the tools' environment by
which a cancel finds them, `__TJOB=…`, is the same whatever the MARK.

**An array by name**: its name must not begin with `__tj`, `__TJ_`, `TJOB_` or `__kk`, nor be `RESULT`, `REPLY` or
`IFS`: the unit's own (status 2). ITEMS is indexed from 0 without a hole.

## Results

Read-only for the caller; every other variable of the unit is private.

| Variable | What |
|---|---|
| `TJOB_STATUS[b]` | the status of batch b: the tool's own, but never 0 for a batch a cancel found running (137 then: "Cancel"); 128+N killed by signal N; 125 not run (a `-c` folder or a `-P`/`-p`/`-q` function said no); 126 could not start; 127 no TOOL on `PATH`; 254 the status was lost by bash; `''` a tool a cancel could not kill |
| `TJOB_LINES`, `TJOB_LINES_BATCH` | the tools' messages (stdout and stderr lines that are not progress lines, control characters as `?`), and their batches; at most 1000, the rest counted (`tjob.get lost`) |
| `TJOB_SPLIT` | `tjob.split`'s indexes |
| `TJOB_ENTRIES`, `TJOB_BYTES`, `TJOB_MOUNTS` | `tjob.scan`'s, per item |

A **progress line** is a line of a tool's batch with ` -> ` in it that does not begin with `TOOL: ` — what `cp -v` and
`mv -v` print. It is counted and the last one kept; nothing is decided by it.

A batch whose status is not 0 is recorded and the job goes on (`-s`: it stops; `tjob.run` again goes on from the next
batch). A tool that cannot be found (`type -P`, before anything is started) has status 127 and the message
`TOOL: command not found` on every platform (env and stdbuf word it each their own way, some without the name or with
status 2).

## A batch

Each batch is one tool run, `exec env __TJOB=TAG LC_ALL=C MSYS=winsymlinks:nativestrict
CYGWIN=winsymlinks:nativestrict [PREFIX] [stdbuf -oL] TOOL ARG… 2>&1 </dev/null` in a process substitution (PREFIX: in a
job of `tjob.new -t`, below). It has no fd of the
script's but 0–2 and those given by `-f`; stdin is `/dev/null`; the C locale; on the Windows runtimes a link it cannot make as a link is a
failure, not a copy. `stdbuf -oL` is for a tool's batch where `type -P` finds it, not on macOS and not for an inner
batch: GNU cp's `-v` line then comes before the copy, not after it. Where `stdbuf` is that of uutils (Ubuntu since
25.10), which leaves a folder in `$TMPDIR` at each call, it is `env LD_PRELOAD=ITS-LIBRARY _STDBUF_O=L`. TOOL is a program on
`PATH`, never a shell function.

### No terminal

stdin from `/dev/null` does not stop a tool that opens `/dev/tty`: ssh, or an `unzip` without `-P`, asks there, over
your screen, and takes your keys. In a job of `tjob.new -t` every batch of `tjob.add` and `tjob.batches`, those with
`-i` too, runs in a session of its own, without a controlling terminal: opening `/dev/tty` fails, and the tool gives up
or says so on stderr. The scan's own batches and `tjob.tool` run as they do without `-t`.

The first of these that works is used, found once a session by running it (`PREFIX true`, status 0 and not a word of
output):

1. `setsid` (Linux, busybox, MSYS2, Cygwin);
2. `perl` with `POSIX` (Git-bash, macOS, FreeBSD with perl): `setsid`, then the tool, never through a shell; a tool it
   cannot start is the line `TOOL: reason` and status 127 (not there) or 126;
3. neither: the tool runs as without `-t`.

On the Windows runtimes both are taken from the runtime's own folder (that of `$BASH`, else `/usr/bin`), never a native
`perl.exe` that comes first on
`PATH`. `tjob.get session` says which. Neither forks: the pid stays the tool's, so status, watchdog and cancel are as
without `-t`. A tool that asks by itself (ssh) still wants its own switch (`ssh -o BatchMode=yes`): for the third case,
and for native Windows programs.

The options of `tjob.add`, in any order:

| Option | What |
|---|---|
| `-w W` | its weight in `n of N`, at most 18 digits (default 1) |
| `-c DIR FD` | run in DIR, which must be the folder the fd FD holds (`tjob.hold`), else status 125 and nothing run; give the operands relative to it (`./NAME`) |
| `-k` | with `-c`: the operands are left as they are, none held or taken out (a copy's) |
| `-o FILE` | stdout into FILE, a plain file that is there (`tjob.sink` makes one; else the batch is status 126), by its absolute path; stderr still is the job's messages |
| `-f FD` | the script's open fd FD is the tool's fd 3, that of a second `-f` its fd 4, whatever numbers they have in the script: both ends of a program the script keeps, say. No other batch has them, nor the watchdog. Taken when the batch starts: one closed by then is status 125, nothing run |
| `-i` | an inner batch, a question of the job's own (a `find`, a `stat`): its status is no failure of the job |
| `-l FUNC` | `FUNC LINE` gets each of its lines; where it returns 1 the line is kept as a message. It may cancel the job (`tjob.cancel`): it gets no more lines then and no other batch starts; it must not end the job or open another |
| `-P`, `-p`, `-q FUNC` | FUNC called in the batch's own process, before the tool (below) |

On the Windows runtimes a relative path is resolved through the working folder's path, so there the `./NAME` operands
(after `--`) of a `-c` batch that are real folders or regular files are held open for the tool, which keeps the folder
from being renamed; in a batch of more than one, an operand that cannot be held is not run; and the folder is checked
again.

### The functions of a batch, and their order

The functions of `-P`, `-p`, `-q` are called in the batch's process as `FUNC B ARGV [FD]`: the batch's number, the name
of the array with the tool's words (FUNC may take operands out), for `-q` the fd of `-c`. The order there:

1. the watchdog is told of the process;
2. `-P`, with every fd of the script's still open (stdin is `/dev/null`);
3. the fds are closed but those of `-c` and `-f`; stderr joins the batch's lines, stdin is `/dev/null`;
4. `-p`: an fd opened by it reaches the tool;
5. the folder of `-c` is entered and its operands held;
6. `-q`;
7. the output file is opened;
8. the fds of `-f` become 3 and 4;
9. the tool.

When a function returns a status that is not 0, leaves no word, or does not return (`exit`, with any status, `set -e`,
`${x?}`), the tool is not run and the batch's status is 125; what it prints is among the batch's lines. It must set no
EXIT trap of its own (that one is the runner's) and must not `exec` a program: its status would be taken for the
tool's. (`exec {fd}<FILE` is fine.) No trap of the script's runs in a batch's process.

## What is written where

The runner itself writes nothing outside the staging folder.

| Where | What | Gone |
|---|---|---|
| `T/.MARK-job-PID-K/` | the staging folder (`tjob.stage`); what the tools are told to write there | `tjob.end`, a cancel, the watchdog |
| `…/.MARK-mf-PID-K/` | the job's own folder in it (`tjob.folder`) | with it |
| `…/m-K` | a `tjob.sink` file, a live output file (emptied when its batch ends) | with it |

A job without a staging folder writes no file. Where a tool writes is up to its arguments, and `add -o` to the FILE you
give. The staging folder is the only thing the runner removes: the path the job's own `mkdir` made, named
`.MARK-job-*`, a folder and not a link, inside T; anything else is refused and left. A folder in it that its owner
cannot write (a `cp -p` copy) gets `chmod -R u+rwx` (and `chflags` where there is one) and a second `rm`.

## When the script is killed

Every job has a watchdog process, started by `tjob.stage` or the first `tjob.run`. It ignores INT, TERM, HUP and the
like, and is told of each tool by the tool's own process before it becomes the tool, and by the script. When the script
ends with a job open — it returns, exits or is killed, SIGKILL too — the watchdog's pipe closes: it kills the running
tool's tree (the marked processes too), each stuck process a cancel told it of, and removes the staging folder,
`tjob.keep` or not. Nothing is moved into place or undone: what a tool wrote outside the staging folder stays.

The watchdog is in the script's process group. A **KILL of the whole group** (`timeout -s KILL`, `kill -9 -- -PGID`)
ends it with the script, and the staging folder stays. The tools of a job without `-t` are in that group and die too;
those of a `tjob.new -t` job have a session of their own and **keep running**.

A pid it was told of is taken only while it is still that process: where the start time is known (`/proc`: Linux, the
Windows runtimes) it must be the one noted — a reused pid, even an orphan of 1 or the next tool, is spared; elsewhere
(macOS, FreeBSD) its parent must be the script or 1. On the Windows runtimes an exec changes the start time: a pid with
another one is killed only when the job's mark shows in its environment, looked for for 3 s at most.

A watchdog still at its kills when `tjob.end` stops waiting (3 s) is waited for by the next job's `tjob.stage` or
`tjob.run` (up to 6 s, and 6 s more per stuck process) before a tool of that job starts.

## How a job runs

**Reading.** A tool's output is read in the C locale in 4 KiB slices that cut their own lines (an LF is stored before a
timeout is seen; the rules for bash < 5.3 on every bash). A line past 16 KiB without an LF is run as it is. At the
pipe's end the tool is waited for **by pid** — never a bare `wait`, and again when a trapped signal cut the wait short —
(a tool that closed its output and runs on is looked at again by the next `tjob.poll 0`, not waited for in one;
`tjob.poll 1` waits), and the next batch starts in the same poll. A poll forks only to start the next batch (and on
macOS and FreeBSD now and then to have an ended tool reaped).

**A lost status.** bash can lose the status of a process that ends in the moment bash notes it, and its `wait` then
never returns while another child lives: the watchdog is told of each wait and its pid, and ends the wait with USR1 once
that process has been gone for two looks, 0.2 s apart. It never signals while the tool runs or just ends: a trapped
signal that comes as `wait` takes a status makes bash throw that status away. A status that a second `wait` does not
give either is 254, really unknown, and a failure like any other.

**A lost timeout.** On bash before 5.2 a `read -t` can lose its timeout when a child ends at that moment (seen on 5.1.16),
and then waits until there is input. A tool of the job is such a child, so a `tjob.onWait` function that reads keys with a
timeout can stand still though the tool has ended. `tjob.guard SECONDS` before such a read and `tjob.guard` after it: on
Linux the watchdog ends a read that is 1 to 2 s over its time with USR1. It costs a fork every 0.2 s while a read is on.
Write to the terminal and `wait` only after the second call: a signal would cut either short. `tjob.poll` does the same
around its own timed read, and `tjob.run` makes the second call when the function returns. On bash 5.2 and later, and on
other systems, the two calls do nothing.

**Live output files.** bash reads a pipe a byte a system call (about 15 KB/s on the Windows runtimes; on Linux too
10,000 long `cp -v` lines take seconds), a file in blocks. So in a job with a staging folder the stdout of a scan's
`find` batches (GNU's `-printf`, or `-print`), and of a batch given to `tjob.live`, goes to a file in the job's own folder there, which every poll
reads on from where it stopped, `mapfile` 256 lines at a time within the poll's 30 ms (its elements joined and cut again at the LFs: a line
written while it reads comes in two of them, anywhere in the array); a line not ended yet waits for its rest, and what
the tool wrote last is read after it has been waited for. Its stderr still comes through the pipe, and the pipe's end is
still the tool's end; a message may so be listed before a line written earlier to stdout. A job without a staging
folder, or a file that cannot be made or opened: all of it through the pipe. A full disk can cut such a file. For a
`cp` that is a failed batch, or only a count that is short. A scan decides (`TJOB_MOUNTS`), so when a `find` that wrote
to a file ends with a status that is not 0, the whole scan is made again through the pipe. FreeBSD's find can end with
0 although a write failed: a find with `-printf` that does not call itself GNU's (one `find --version` a session) always
writes to the pipe.

What still comes through a pipe is read slower than it is written on the Windows runtimes (messages, a scan without a
staging folder), and a tool with a lot of it waits on its pipe.

**The scan.** Its batches are `find -P ITEMS… -printf '%d %D %y%s\n'`: one record per entry, no name in it, so a name
with a newline is safe. Where find has no `-printf` (macOS): with HOW, a `find -P ITEM -exec stat … %d {} +` per item;
without, `-print`, and there a name with a newline counts as more than one entry. The counts are for display;
`TJOB_MOUNTS` is what may be decided by, and it is `''` where it cannot be trusted (a batch whose item records are not
one each, a failed look at TOP).

**Cancel.** First the tool's tree is frozen: SIGSTOP to the tool, then rounds that read every process's parent (`/proc`;
macOS and FreeBSD: `ps -A -o pid= -o ppid=`) and stop the new children, until two rounds find none and every one shows
stopped. Each tool also runs with `__TJOB=TAG` in its environment (TAG: the script's pid, the time and three random
numbers, one per job), which everything it starts inherits. Where `/proc/PID/environ` can be read (Linux, Cygwin, MSYS2)
a sweep of it adds every process with that exact entry to the tree: an orphan whose parent died before it was seen (now
a child of 1), or a child that showed up late. The sweep runs once the parent rounds are quiet, and again 3 times, 0.1 s
apart, after the whole tree is gone. It (kkore's `kproc.findEnv`) reads `/proc` without forking (on Cygwin and MSYS2
programs from outside the runtime's own `/usr/bin` are read in a child: there the `environ` of a native Windows program
with more than 1.5 MB of memory at its environment, a php after some `putenv` for one, ends the process that reads it
with status 129, "Hangup"; that program is passed over and a new child reads the rest), and only at a cancel and in the
watchdog, never in a poll. On macOS and FreeBSD, or for a tool that clears its environment, only the tree of parents
counts.

Then SIGTERM and SIGCONT to the tree; 0.5 s later, rounds of: the tree stopped and frozen again (a tool that ignores
SIGTERM and forks meanwhile does not get away; each round's freeze at most 0.5 s), SIGKILL, for up to 1.5 s more (3.5 s
on the Windows runtimes). On the Windows runtimes a SIGSTOP that meets an exec under way can leave the new image stopped
for good, deaf to every signal: from the second KILL round on, the members still alive there also get the runtime's own
`kill -f -KILL` (TerminateProcess; their status then reads 0). The tool is waited for by pid, the staging folder
removed, and `tjob.run` returns 1. The first signal goes only to a pid that is still the tool (a child of the script, or
of 1) or carries the mark.

A cancelled batch never has status 0: a tool can catch TERM and end well (`trap 'exit 0' TERM`), `kill -f` reads as 0,
and a tool may end by itself in the moment of the cancel, with its output not read to the end. The batch that was
running, or whose lines were being run, then has 137. Batches that had ended before keep theirs; one a cancel could not
kill stays `''`. So 0 means: this batch was run to its end and read to its end.

A process of the tree that still runs after all that (a D-state one) is **stuck**: the tool, if it is one, is not waited
for (`TJOB_STATUS` empty); each is told to the watchdog (its start time with it), and the staging folder is left to the
watchdog (`tjob.end` says `stuck`).

## Limits

* **One job a shell** at a time: the state is the shell's globals.
* **USR1 is the runner's** from `tjob.stage` or the first `tjob.run` to `tjob.end`: your own trap for it is set again
  after that. Do not send or trap USR1 meanwhile.
* A trapped signal of yours that arrives just as a tool ends can cost its status (254, above).
* A **KILL of the script's process group** ends the watchdog with the script: the staging folder stays, and the tools
  of a `tjob.new -t` job run on.
* **A signal to the script's process group** in the moment between the watchdog's fork and its first line (right after
  `tjob.stage` or a job's first run) ends the watchdog; a group signal then also ends the script, and the job's tool and
  staging folder are left behind. Closing that window would take the signals ignored in the script itself around the
  fork, and the script would lose its own signals (a TERM, a window's resize) instead.
* A process you start yourself in the background while a job is open inherits the watchdog's pipe: if the script is
  killed, the clean-up waits until that process ends too.
* **Windows runtimes** (Git-bash, MSYS2, Cygwin): slow pipes (above); a cancel may need `kill -f`, whose status reads 0;
  a loaded one takes longer to kill; the `-c` batches hold their operands (above).
* On macOS and FreeBSD an orphan of a tool (its parent gone before the cancel saw it) is not found.
* **`tjob.new -t`**: with neither `setsid` nor a usable perl there is no way, and the tool runs with the terminal
  (`tjob.get session` is `''`). Native Windows programs ask the console, not `/dev/tty`: they are not stopped. A
  terminal opened by its own name (`/dev/pts/3`) is not blocked. ssh may open `ssh-askpass` where `DISPLAY` is set.
  Ctrl+C, Ctrl+Z and a closed terminal do not reach the tool any more: only a cancel and the watchdog end it, so a tool
  started in the known window before the watchdog's first line (above) is left running. The way is looked for once a
  session: where the trial run fails for a moment (no fork to be had), the session goes without it.

## Tests

`bash kcl/tjob/tests/tests.sh`. `FM_TJOB_FILE=FILE` loads a copy of `tjob.sh` in its place (for mutants:
`kcl/fv.fm/tests/mutants.sh -u kcl/tjob/tjob.sh -t kcl/tjob/tests LIST`). `020_Readme.sh` runs the script above.
[kfm](../fv.fm/README.md#the-job-runner), a two-panel file manager, deletes, copies and moves with this unit.
