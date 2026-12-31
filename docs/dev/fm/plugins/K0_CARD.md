# K0 — the job runner for plugins' tools: no terminal, a private folder, an honest cancel

Plans: [PLAN.md](PLAN.md) §3.6 (the table of needs), [../archives/PLAN.md](../archives/PLAN.md) §4.7 and stage K0, [../tokcl/PLAN.md](../tokcl/PLAN.md) "Later users".
Unit: `kcl/tjob`. `kcl/fv.fm` is not touched: kfm uses what is made here in P3.
Where this card is more exact than the plans, the card counts.
This card has been through a critic (2026-12-31: no S1, 6 S2, 8 S3, all taken over); he ran the two prefixes on Git-bash, MSYS2 and Cygwin: pid, status, words, mark, inherited fds and a cancel are kept.

## What is there already, and is not built again

* A listing into a file: `tjob.sink`, `tjob.add -o` (F13 of the archives).
* A cancel that ends the whole tree before the folder is removed (`tjob._kill`, the mark in the environment).
* The status of each batch (`TJOB_STATUS[b]`), also after others have failed; `tjob.run` rc 1 when cancelled.
* A tool's own locale: `env LC_ALL=…` as the tool.
* FM-N23 (kfm ended by a Hangup near a cancel) is closed since 2026-12-28: cause found, fixed.
* **A second folder is dropped**: the archives need none (§4.7: the staging folder beside the target, and `tjob.folder` in it for the lists), and nobody else has asked for one.

## 1. `tjob.new -t`: the job's tools have no terminal

stdin from `/dev/null` does not stop a tool that opens `/dev/tty`: ssh, an `unzip` without `-P` ask there, over kfm's screen, and take its keys.
With `-t` every tool of the job runs in a session of its own, without a controlling terminal: opening `/dev/tty` fails, the tool gives up or says so on stderr.

For the whole job, not for one batch: what opens the job (in P3 the plugin's `Job`) decides once, and no `add` can forget it. The options of `tjob.new` in any order.
Without `-t` nothing changes, not a word of the command that is run.

It holds for every batch of `tjob.add` and `tjob.batches`, those with `-i` too (a plugin can give any tool there). Only the scan's own batches and `tjob.tool` stay as they are.

**How**: a prefix before the tool's words in `tjob._start`, after `env …` and before `stdbuf`. The first that **works**, asked once a session by running it (`PREFIX true`, status 0; a perl without POSIX, or a `PERL5OPT` with a module that is not there, would end every batch with 2):

1. `setsid` (Linux, busybox, MSYS2, Cygwin);
2. perl (Git-bash, macOS, FreeBSD with perl), which has to say why it could not start the tool, and with the status a shell gives:

   ```perl
   use POSIX (); POSIX::setsid(); exec { $ARGV[0] } @ARGV; my $e = $! + 0; print STDERR "$ARGV[0]: $!\n"; exit($e == POSIX::ENOENT() ? 127 : 126)
   ```
3. nothing: the tool runs as without `-t`.

On the Windows runtimes both are taken from the runtime's own folder, never a native `perl.exe` that comes first on `PATH` (its `setsid` is not implemented). `kk._imgbg_tool` in `kkore/kimgbg.sh` is the pattern for the search, `ktests/tools/gate.sh` for the trial run.
The words of the prefix stand in one array of the unit (`__TJ_…`), which a test can set.

`tjob.get session` says which: `setsid`, `perl`, or `''` (no way here, or a job without `-t`). A plugin whose tool asks (ssh) still gives it its own switch (`BatchMode=yes`): the third case, and native Windows programs, which ask the console, not `/dev/tty`.

The pid must stay the tool's: status, watchdog and cancel go by it. The process of the substitution leads no process group, so neither program forks (run on Git-bash, MSYS2 and Cygwin, with and without `set -m`, in `bash -i`, in a background subshell; 20 ms more a batch). Not run on Linux, macOS, FreeBSD, busybox: a test says so on each row.

## 2. `tjob.stage -p [T]`: a private staging folder

`( umask 077; exec mkdir -m 700 -- P )` instead of plain `mkdir`: a listing in `/tmp` shows the names of a folder others may not read.
Both are needed: `-m` alone ends with 1 on Git-bash and MSYS2 **after** it has made the folder (16 folders were left behind), umask alone gives 770 under Cygwin's inherited ACLs. On a mount without ACLs (Git-bash) the mode stays 755: the README says so.
Without T: the folder for temporary files, `$TMPDIR` when it is an absolute path of a folder that can be written (`C:\…` is none for `tjob._abs`), else `/tmp`. An empty T is rc 2, as today.
All the rest (name, guard, watchdog, `folder`, `sink`, removal, the words of `why`) as for `tjob.stage T`. `tjob.stage T` without `-p` keeps its mode: what is copied beside a target may inherit from it (ACLs).

## 3. A cancelled batch never has status 0

On the Windows runtimes a tool ended by `kill -f` reads as status 0 (README, "Cancel"), and an archive command that was cut off must not look whole.
On every platform a tool can have `trap 'exit 0' TERM`.
In `tjob.cancel`, before `tjob._done`, **and in `tjob._cutAt`** (a `-l FUNC` that cancels at a line read after the tool was waited for): a status 0 of the batch that was running becomes 137. Also when the tool ended by itself in that moment: its output was not read to the end.
Batches that had ended before keep theirs; one a cancel could not kill stays `''`. Tests 011 (line 70) and 014 (lines 71, 138, and the patterns of `by_lf`) allow 0 there today: they no longer do.
In kfm this changes `_lgRun`, which takes a 0 for "done" and will look at the disk instead.

## Tests

New `tjob/tests/022_NoTerminal.sh`, `tjob/tests/023_Private.sh`; one longer than a minute on Git-bash is split. Texts and arrays compared whole.

* `-t`: the tool's session is its own (`/proc/PID/stat` or Cygwin's `/proc/PID/sid`; macOS, FreeBSD: `ps -o pgid= -p PID` is the pid); its pid is `$!`, on every row, with and without `set -m`; the control without `-t`: the caller's session. The same with `-i`; not for a scan.
* On a real pseudo-terminal: `kcl/fv.video/tests/fvv_pty.sh` knows both kinds of `script`; Git-bash has none, there a small perl (`/dev/ptmx`, `setsid`, the slave opened; the critic's `critic-k0/pty.pl` works). A tool that opens `/dev/tty` fails with `-t`, and the control without it succeeds. Elsewhere `skip` with its word.
* The words arrive as given: blanks, an empty one, a line feed, `*`, a leading `-` after the tool's name, a name in UTF-8. Status 0, 3, 127 (no such tool: the same message as today; a script whose interpreter is missing: the status and a line with the tool's name, its wording is the program's), 126, a signal's.
* With `-o`, `-c DIR FD`, `-p`, `-q`, `tjob.live`: as without `-t`.
* Cancel with a tree as the archives have it (`env` → `sh` → two in a pipe, one of them deaf to TERM): all gone, then the folder. The caller killed with KILL: the watchdog ends it all.
* Each of the two programs and none, by the array of the prefix: what `tjob.get session` says and what runs. A fake prefix that writes down its words and its environment: they begin with `stdbuf` or the tool, and `__TJOB` is in the environment. `PERL5OPT=-MNoSuch`: the next way is taken. Asked once: a second job looks for nothing.
* `-t -s -m x`, `-s -t`; `-t` twice; another word: rc 2, nothing opened.
* `-p`: mode 700 under umask 000 and 077 (where the file system has modes); without T: `TMPDIR` set, empty, relative, `C:\…`, missing, not writable; an empty T: rc 2; one with a blank and with a `/` at its end; refused and removed as the other kind; `tjob.sink` in it; the watchdog removes it. Without `-p`: the mode as before.
* A cancel: `TJOB_STATUS` of the running batch is not 0, those before as they were; a tool with `trap 'exit 0' TERM`; a `-l FUNC` that cancels at a line read after the tool's end (`tjob.live`).
* A job without `-t`: the command line of the tool, word for word as before this stage.

Mutants, each killed by a named test: `-t` ignored; the prefix put on without `-t`, before `env`, after `stdbuf`; `setsid` tried with a fork (`-f`); perl's `exec` through a shell (dies with one word that has a blank, with `-i`); perl's message, its 127 left out; the trial run left out; the native perl taken; the choice asked again each time; `-m 700` left out (Cygwin, below `/cygdrive`), umask left out (Git-bash), both put on without `-p`; `TMPDIR` relative taken; the 137 left out in each of the two places, put on an earlier batch.

## Documents

`tjob/README.md`: the calls, "A batch" (the prefix), "Cancel" and "Limits" (status 0 gone; no way to a session; native Windows programs; with `-t` Ctrl+C, Ctrl+Z and a closed terminal do not reach the tool, only a cancel and the watchdog end it, so in the known window before the watchdog's first line it is left running; ssh may open `ssh-askpass` where `DISPLAY` is set; a terminal opened by its own name is not blocked). The headers in `tjob.sh`. `kcl/CHANGELOG.md`: the supervisor.
PLAN §3.6: the row of the second folder, the sketch with `tjob.stage -p` (the supervisor).

## Rules

As in [P2A_CARD.md](P2A_CARD.md), "Rules": one test file at a time, 8 GB of free commit first, a limit on every wait, results with failed forks do not count. No bare `timeout` in tests, no GNU-only options.

## Done when

1. All of `tjob/tests` green on Git-bash, one file at a time; the new ones, 001, 011, 014, 015 on Cygwin; fv.fm's fileops tests that cancel a job (named in the report). ShellCheck on the changed files; `kcl/tests` lints 002, 016, 017.
2. The mutants are killed, a table with their tests.
3. Times, median of 3 on Git-bash: ten `true` batches without `-t` before and after, and with `-t`.
4. A report: changes with line numbers, counts, mutants, times, deviations with reasons, unclear points.
