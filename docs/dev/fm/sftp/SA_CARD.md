# Card SA: `kcl/tremote` — a kept ssh, login, listing, counting

Read first: [PLAN.md](PLAN.md) §2 (the facts F1–F29: a rule below that looks odd has its reason there), §3.1 to §3.5, §5; **not repeated here**. The probes [probes/turnsprobe.sh](probes/turnsprobe.sh) and
[probes/sftpprobe.sh](probes/sftpprobe.sh) hold working code for most of it. [kcl/README.md §1](../../../../README.md) (the contract of every unit); [tjob](../../../../tjob/README.md); as the model for "the words of a job, then the reading of its output"
[tarchive](../../../../tarchive/README.md) (`listJob` / `listRead`). Where this card is more exact, the card counts.

kfm is not touched: no file of `fv.fm`, `fv.fmarc`, `fv.app`. Nothing of transfers or changes at the other end (SB, SC). Two parts, each reviewed and committed by the supervisor before the next one starts.

## SA1: the connection in turns, listing, counting

### `kkore/kproc.sh`, `kcl/tjob`

* `kproc.closeFds [KEEP...]`: any number of descriptors to keep. Callers and behaviour as before with none or one.
* `tjob.add -f FD`, up to two times, a tool's batch only: the open descriptors FD of the caller are the tool's 3 (the first) and 4 (the second), everything else closed as today. Not an open descriptor, not a number, a third one: rc 2 and nothing changed.
  Mind a caller whose own 3 or 4 is the other one's number. The watchdog and every other batch of the job do not hold them. `tjob`'s README, the comment "The API", tests.

### `kcl/tremote/tremote.sh`

`kk.uses kklass_pascal tpath kproc tjob`. An instance class `TRemote` (one object = one server; two objects at once work). Private functions `tremote._*`, globals `__TRM_*`; the object's private folder by `tjob.stage`'s kind of names and **a watchdog of its own** that removes it when this shell is gone.
No screen, nothing printed, `set -eu` clean, the caller's locale, IFS, options, traps and the `REPLY` rules as the contract says. Nothing of the object stays behind after its `Free`.

| member | answer |
|---|---|
| `Init [USER@]HOST[:PORT]` | checks the three parts by PLAN §3.4 (a password in it: refused with a word why; `[::1]` allowed); starts nothing. rc 1 and the reason |
| `IsReady` | rc 0: connected, and no answer is outstanding. rc 1: a `connect` is needed first |
| `Start` | starts ssh (PLAN §3.2) and returns at once. An earlier one is ended first. rc 1 and the reason: no ssh here (with the package to install, as `tarchive.can` words it) |
| `WaitJob WORDS`, `WaitRead OUT` | the words of the tool that sends the functions and waits for the first answer, and the reading of what it wrote. `WaitRead`: rc 0 connected; rc 1 and the reason in words for the user (refused, no such host, no route, time-out, login failed, no shell there); SA2 adds rc 3, a question |
| `ListJob PATH WORDS`, `ListRead OUT PREFIX` | the folder PATH, absolute, or empty for the home folder, into `PREFIX_name _kind _size _mtime _mode _ld _link`, as `Read` of [../plugins/PLAN.md](../plugins/PLAN.md) §3.3 wants them: byte order, no `.` and `..`. `RESULT` how many, `REPLY` the folder's true path. rc 1 and the reason; the word in `REPLY`: `gone`, `denied`, or `away` (the connection) |
| `CountJob PATH NAMES WORDS`, `CountRead OUT` | `FILES FOLDERS OTHERS BYTES PARTIAL` of these entries of PATH and all below (NAMES an empty array: all of it); links are others, not followed; what cannot be read makes PARTIAL 1 |
| `Connect`, `List PATH PREFIX`, `Count PATH NAMES` | the three without a job of the caller's own, for scripts |
| `Close` | ends the connection, within about a second, and is right at any time |

* Every `...Job` adds `-f` for the two descriptors: give the caller the descriptors too (`RESULT` = the options for `tjob.add`, or a better way: say which). **The caller's shell neither reads nor writes the connection, ever.**
* The protocol of PLAN §3.2 (3), (4): a number for each question, a length in front, never two answers in a row, long commands as the child. From the moment a job's words are made until its answer was read whole the object counts as busy; a busy object, an Esc, a wrong number, a cut answer: the connection is ended, `IsReady` says no.
  Nothing is sent a second time by itself.
* A question goes from a file to the connection: names never stand in the argument list of a program, never in `/proc`. Names are foreign data here as there: a name with a line feed, a quote, a leading `-`, `b\303s`.
* The functions at the other end: POSIX sh, right in dash, bash, busybox, the sh of macOS and FreeBSD; about 4 KB. The user's login shell there may be csh or fish: what ssh is told to run is `exec sh`, nothing more.
* `stat` in groups, a failed group name by name (PLAN §3.5, 1). No bash command per entry on this side: 10 000 entries in `ListRead` under 0.2 s on the laptop.
* **The fixed options** of PLAN §3.2 (10), and `BatchMode=yes`, `StrictHostKeyChecking=yes`, `ServerAliveInterval=15`, `ServerAliveCountMax=3`, `ConnectTimeout=20`, `LogLevel=ERROR` (**found in SA1**: Windows' ssh says nothing of a refused connection at that level, it gets `INFO`). Which ssh knows `StdinNull`, `SessionType`, `ForkAfterAuthentication`: asked once in a way that connects to nothing (`ssh -G`, or the version).
* ssh in a process group of its own (`tjob` has the way: `tjob.get session`), every descriptor of every other object closed in it. Two `coproc`s at once make bash complain on stderr in some versions, and a caller may have one of its own: measure on 5.1, 5.2, 5.3, and take another way if need be.
* `Close`: the pipe, then a second, then `kill` of that one process number, and only while it is still that process.
* Seams for tests: `KCL_SSH` the ssh program (then the only candidate). Tests put a wrapper there that runs the real ssh with `-F FILE`, so the unit needs no option for it. **The unit never reads anything in `~/.ssh`; ssh does.**
* `ssh.exe` of Windows is known by `-V` (`for_Windows`): what it needs is in F4, F5, F11, F18.

### Tests of SA1: `kcl/tremote/tests`, all with a stand-in, no server

`tests.sh`, a library, files 001..., each under a minute on Git-bash. The stand-in (`KCL_SSH`, a small script of the library) runs the command in a local `sh`, chosen by a variable, with: a delay before each answer; an end after N bytes, or after N answers; a login text in front (also 70 KB); a wrong number;
a stall for ever; an exit with a text of ssh's own (`Connection refused`, `Permission denied (publickey).`, `Host key verification failed.`). What must be covered:

* odd names (as in `turnsprobe.sh`) in the listing, as a folder that is entered, as a counted entry; links to a folder, to a file, to nothing, to themselves; a folder without the right to read; a folder that is a file; an empty one; 3000 entries; a name that vanishes between the glob and `stat` (a seam in the remote function, or a stub `stat` in PATH);
* a cut at each point: in the head line, in the names, before the last byte; then `IsReady` no, `Connect` again good, the arrays of the caller as before;
* an Esc (`tjob.cancel`) while an answer is awaited: back within a second, and nothing of it runs at the other end afterwards;
* two objects at once; `Close` of one while the other lives; a background program of the caller that lives on does not keep ssh alive when the caller used `kproc.closeFds`, and `Close` ends ssh within about a second when it did not;
* the shell killed with -9: ssh gone, the private folder gone;
* a caller with `set -eu`, `nocasematch`, `nullglob`, `IFS=x`, a readonly `LC_ALL`, a `coproc` of its own, 3 and 4 in use.

Each rule that, taken out, would pass a wrong listing for a right one has a test that fails then. Mutants by hand are not wanted in SA1 (nothing can be lost there).

## SA2: login with its questions, and the real sshd

* **Where it goes** (decided after SA1, whose file has 650 lines of code): all of the login in a file of its own, `kcl/tremote/tremote.login.sh`, a part of the unit, loaded by `kk.uses` of `tremote.sh` as `fv.fm.sh` loads `fv.fm.box` (row `tremote.login||after:tremote|tremote`);
  the class, the connection and the questions stay in `tremote.sh`. About 400 lines of code for the new file; stop and report above 600.
* `WaitRead` rc 3: `RESULT` = `hostkey` or `secret`, `REPLY` = the text for the user: for `hostkey` HOST, the kind of key and the fingerprint, one a line; for `secret` ssh's own words. Then `Answer VALUE` (for `hostkey` the word `yes`), and `WaitJob` again. `Close` instead of an answer: nothing was accepted, nothing written.
* PLAN §3.3 in all points: the helper from the first step on; two FIFOs; the question's text first; the answer never in a file, an argument, an environment variable, a message, nor in `set -x` output; the fingerprint given back to ssh; the jump host; one prompt. An opening of a FIFO is bounded on both sides (an ssh that has gone must not hang the shell; macOS: a reader's open can hang after a quick writer).
* `KeepSecret`: with it the object remembers the last secret that led to a login, for the same question of this object, and uses it once for each login without asking; a wrong one is forgotten. Without it: forgotten at once. `Free` and `ForgetSecret` unset it. (SF-D2: kfm will use it.)
* `Connect [ASK]`: ASK a function of the caller, called with the kind and the text, its `RESULT` the answer, rc 1 for no.
* A changed host key: rc 1 with a reason that says so and names the file and line; never rc 3.
* **The real sshd** in the library, as in `turnsprobe.sh`: 127.0.0.1, own keys and settings in a temporary folder, a port that is free (tried, not fixed), ended at the end of the file whatever happens. Nothing of `~/.ssh` is read or written: a check before and after on `known_hosts` by time and size only, when it exists, without reading it.
  `KT_SSHD_MUST=1` in the environment: no sshd is a failure, not a skip (the CI rows set it, `.github/ci/sshtools.sh`). `KT_SSHD` names the program when it is not in the usual places: on the Git-bash row it is the sshd.exe of another MSYS2, whose `/tmp` is another folder, so its files go by paths that mean the same to both (`/c/...`).
* Tests with it: the whole of SA1's listing test once over the real thing; an unknown key, yes and no; a key that is not the one shown; a changed key; a key with a pass phrase, right and wrong, kept and not kept; **a jump host** (the same sshd twice) with an unknown key at the jump, and with a pass phrase; each fixed option against a bad setting of the user;
  an Esc during a long count, and what runs at the other end a second later. On Git-bash with its own ssh, and with `ssh.exe` where it is there.
* A login by password: a file of its own, which runs only where `KT_SSHD_USER` names a user made for it, with `KT_SSHD_PASS`, on 127.0.0.1:`KT_SSHD_PORT`, the host key's public half in `/etc/ssh/kt_host.pub` (the apt containers on CI have it, `.github/ci/sshtools.sh -u`).
* Mutants, by the supervisor's order: a wrong fingerprint taken; a secret given to another question; the host key checking off.
* `tremote/README.md`; the rows in `tests/kcl_units.sh`, `kcl/README.md`; `CHANGELOG.md` under Unreleased.

## Rules

* Work only in `C:/projects/kkbot/kbool-sftp`. Commit nothing, stage nothing; no `git stash`, `checkout`, `restore`. The main folder `C:/projects/kkbot/kbool` is not touched. Other sessions work on this computer: stop only processes you have started, by number; no agents of your own.
* The owner's `~/.ssh`, keys, hosts and `known_hosts` are not read. No connection to any other computer. Nothing is installed, no service of Windows changed. An sshd only on 127.0.0.1, as this user, on a high port, stopped afterwards.
* One test file at a time, at least 8 GB free commit first, each call under about a minute (longer ones in parts). No window on the screen, no live kfm, no VM. The full suites run on CI, not here.
* Scripts of yours: `set -u`, `${T:?}` for the base folder in each write, everything in a folder of your own, never a write under `/`, `/usr`, `/bin`. `python -I file.py` only (no `-c`, no stdin). The Bash tool makes one of two backslashes: such text goes through Write. LF ends of lines.
* bash 5.1 to 5.3. In the unit `a|b)` in a `case`; no GNU-only option in the unit or a test; no bare `timeout` in a test (`$KT_TIMEOUT`). Comments short, why and not what.
* About 450 lines of code for each part. Stop and report when it would become more than 650, when a rule here contradicts what a tool does, or when a fact of PLAN §2 does not hold.

## Done when

1. The new tests and those of `tjob` and `kproc` that touch the change are green on Git-bash, the new ones also in Cygwin (`C:/bin/cygwin64`), one at a time. ShellCheck with the lists of `.github/ci/shellcheck.sh`; the lints of `kcl/tests` (002, 016, 017) and the units' contract test.
2. Times on Git-bash: `Start` to the first answer, one folder, 3000 entries, over the stand-in (and in SA2 over sshd).
3. A report: what is built, where the code differs from this card and why, test counts, what was not checked. No process and no folder of yours is left.
