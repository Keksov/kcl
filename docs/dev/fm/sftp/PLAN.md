# Files on a remote computer in kfm: the plugin `sftp`

Status: **revision 3, 2027-01-01: the owner has answered (§8). Stage SA is closed since 2027-01-02, SB is next.** Revision 2 took in the critic's round (§9). The owner chose sftp as
the next function of kfm on 2027-01-01 (relayed by the coordinating session). It is a list plugin of the contract ([../plugins/PLAN.md](../plugins/PLAN.md),
revision 8); the pattern is [../archives/PLAN.md](../archives/PLAN.md). Measured facts are marked F, design points that follow from them say so.

## 0. In short

1. **One `ssh` is kept alive for each connection**, with a plain shell at the other end that kfm asks questions. A folder then costs one
   round trip: 50 ms at a server 50 ms away, where a new connection costs 660 to 760 ms. This works on every platform of ours, with the `ssh.exe` of
   Windows too. ssh's own way to share a connection (ControlMaster) does not work on any Windows runtime (F1, F2).
2. **Files travel over the same connection**, in pieces with their length in front, strictly in turns (F21 to F24). So there is one login, everywhere.
   They go into a private folder first; a file gets its name only when it has arrived whole and was compared.
3. **The program `sftp` is needed only for servers without a shell** (web hosting, Windows, some NAS). Its listing is not exact (F6), so it is a
   second way with limits, built last: looking and fetching, then sending files there (SE).
4. ssh does the login: its keys, its agent, its `~/.ssh/config`. kfm adds two boxes: an unknown host key, and a password.
5. The contract gets six small additions (§6), approved by the owner.
6. Four stages, 20 to 26 hours of work in all, and a fifth, SE, whose time its probe will tell (§7).

## 1. What the user gets

| action | key | result |
|---|---|---|
| connect | Ctrl+F (as in Total Commander), or F9, Command, `Connect...` | a box: `[user@]host[:port]`, the last connections, the names from `~/.ssh/config` |
| go to a known place | Ctrl+D, Alt+Down, `cd sftp:me@host:/srv` | the same panel, no box; a password is asked for when it is needed |
| walk about | Enter, `..`, sort, search, marks, Ctrl+R | as in a folder. The title reads `me@host:/srv/www` |
| look at a file | F3 | fetched to a private temporary folder, then shown |
| copy here / there | F5 | with questions, progress and Esc |
| edit | F4 | fetched, edited, sent back if it was changed, and only if nobody else has changed it meanwhile |
| move | F6 | as F5; then the source is deleted, and only what was compared |
| new folder, rename, delete | F7, Shift+F6, F8 | at the other end; the question of F8 names the host and the folder |
| sizes | Space on a folder, Ctrl+L | counted at the other end |

Not in this plan: two plugins at once (F5 from an archive straight to a server), an archive on a server opened by Enter, commands typed in kfm run at the other end
(they run in the base folder here, as with archives), a transfer continued inside one file after a break (SF-D7), changing rights and owners.

## 2. Facts

Measured 2027-01-01 with an `sshd` of the current user on 127.0.0.1, own keys and settings in a temporary folder:
[probes/sftpprobe.sh](probes/sftpprobe.sh) and [probes/turnsprobe.sh](probes/turnsprobe.sh) on the laptop (Cygwin's sshd; Cygwin's ssh and the `ssh.exe` of Windows
from Git-bash), [probes/tarprobe.sh](probes/tarprobe.sh) for F29, and on CI (runs 53179786411, 53180348924, 53181780866, 53182256396, 53182454374, 53182816086 on a branch of its own: Debian 13, Ubuntu 22.04, Fedora, Alpine, macOS, FreeBSD 15.1, MSYS2, Cygwin,
Git-bash). Times are single runs or three. "50 ms away" is a delay of 25 ms in each direction put on the Linux rows by `tc netem`. What only the critic's probes on the laptop showed is marked (c).

### 2.1 The connection

| # | fact |
|---|---|
| F1 | **ControlMaster works on Linux, macOS and FreeBSD, and on no Windows runtime.** Cygwin and MSYS2: `mux_client_request_session: read from master failed`, then a connection of its own. `ssh.exe` of Windows: `getsockname failed: Not a socket`, and the call fails altogether (255, 127) |
| F2 | One folder, 50 ms away: new connection 660 to 760 ms; over a ControlMaster 108 ms (two round trips); **a kept shell 52 ms** (one). On the local machine: 80 to 260 ms, 6 to 76 ms, 2 to 9 ms on Linux and macOS (FreeBSD: 180 to 240, 160 to 250, 3), and 30 to 130 ms for the kept shell on Windows |
| F3 | The kept shell is `ssh HOST 'exec sh'` with both ends as pipes of kfm's bash. It works with `ssh.exe` from Git-bash as well. When kfm closes its end, or dies, ssh and the shell end by themselves (1 to 50 ms), **if no other process holds that end**: one that inherited the pipe keeps ssh alive (c) |
| F4 | A kept `sftp -b -` works in Cygwin; with the `sftp.exe` of Windows the third listing never came. So no kept `sftp` |
| F5 | Which ssh there is: Git for Windows has its own on CI, and **none on the laptop**, where Git-bash finds `C:\Windows\System32\OpenSSH\ssh.exe` (9.5). MSYS2 has none until its package `openssh` is installed. macOS and FreeBSD have it, Alpine needs the package. Versions seen: 8.9 to 10.6 |

### 2.2 Listings and names

| # | fact |
|---|---|
| F6 | **`sftp ls -lan` is not exact**: a line feed in a name gives a line of its own, which anybody can make look like a file; bytes that are no UTF-8, and control characters, come as `\377`, the same as a name that has a backslash and digits; times to the minute, older ones to the day; a link does not say where it leads. The `sftp.exe` of Windows shows the rights of group and others as `******` |
| F7 | `find -printf` is GNU's only (not on Alpine, macOS, FreeBSD) |
| F8 | **A portable listing**: the names from the shell's own globs, put out with a `/` between them (no name has one), and one `stat` for all without the names (`stat -c` of GNU and busybox, `stat -f` of the BSDs). Names, sizes, seconds and modes come exactly, from dash, bash, busybox and the sh of macOS and FreeBSD. 3000 files: 29 to 68 ms, 340 to 600 ms on Windows |
| F9 | The end of an answer: `sed '/END/q'` waits for ever with busybox (it reads one line ahead), and in Git-bash sed removes CR from CR LF (49 bytes of 3 MB gone). **A length in front** works everywhere: `read` for the first line, `head -c N` for the rest |
| F10 | dash, and the sh of busybox and FreeBSD, read ahead: what stands behind a command in the same pipe is taken for the next command |

### 2.3 Transfers

| # | fact |
|---|---|
| F11 | The output of `ssh.exe` is the same byte for byte (3 MB, check sum). Commands go in by stdin, not as arguments: Git-bash rewrites `/srv` in an argument to `C:/bin/Git/srv`, and the arguments of a native Windows program are text, not bytes (not tried) |
| F12 | A `tar` stream brought every odd name over unchanged: blanks at both ends, quotes, `*`, a line feed, a tab, an escape sequence, bytes that are no UTF-8, a leading `-`; links and seconds too. What the local disk cannot hold is another matter (Windows). The bsdtar of FreeBSD warns about a name that is no UTF-8 and writes it right |
| F13 | **GNU tar reads `\303` in an argument as one byte**: a file called `b\303s` was not found. `--no-unquote` cures it (only GNU's has it) |
| F29 | **bsdtar loses names without a word**: a tar made in a UTF-8 locale and unpacked with `LC_ALL=C` on FreeBSD had `??????` for `Привет`, status 0; two names of the same length would be one file. Format `ustar` left a long name out, status 0. `--format=gnutar` was right in every combination on macOS and FreeBSD; GNU tar's own default is that format |
| F14 | **An upload that is cut off looks whole to the other end**: `cat` ends with 0 |
| F15 | The client killed in the middle of an upload: within 2 s the script at the other end had removed its folder, by a `trap`, on every row (with `ssh.exe` not tried). A network that is simply gone was not tried: there the server notices only after its own time limit |
| F21 | **Everything works over the one kept connection**, in turns: 9 MB up and down the same byte for byte, tar both ways with the odd names, an empty file, a command that fails at its end gives its status, a tar that fails at the other end leaves the connection usable. 9 MB take 20 to 600 ms on Linux, macOS and FreeBSD, 300 to 1400 ms on Windows, 2 s up through `ssh.exe`. Right on all nine systems and with `ssh.exe`, but for the names of F29 |
| F22 | `head -c N` of macOS, FreeBSD and busybox takes more from a pipe than it was asked for, and what it took too much is lost. Seen twice: a tar cut into pieces by `head` was not the same on macOS; on Alpine the second of two answers in a row never came. So **never two messages in a row in one direction**: between them the other side says a line or sends its data |
| F23 | A stream of unknown length is cut by `dd bs=65536 count=64`: it takes what is there and never more, so the pieces differ in size and nothing is lost |
| F24 | A watcher that reads the shell's stdin beside it and is then killed ends the connection on MSYS2 and Cygwin. The right way round works on every row: the **command** is the child, gives the answer itself, and the shell waits in `read` for the client's next line. The end of input ends the command (client killed: 3 steps then, 3 steps 3 s later) |
| F25 | **Without that a command goes on after its client is gone** (c): a loop of 10 steps ran to its end |
| F26 | **`ln n x` and `mv n x` go into x when it has become a folder, with status 0.** `-T` refuses (GNU, busybox); macOS and FreeBSD have no `mv -T` (64), and their `mv -h` still goes into a real folder with status 0. So only a look afterwards is sure |

### 2.4 Login

| # | fact |
|---|---|
| F16 | `ssh -v` with `BatchMode=yes` and strict checking names the key of an unknown host (`Server host key: ssh-ed25519 SHA256:...`) and goes no further |
| F17 | **The question about the host key can be answered with that very fingerprint**, by `SSH_ASKPASS` with `SSH_ASKPASS_REQUIRE=force`. ssh compares it itself; with another fingerprint nothing is accepted and nothing is written. Every row, and `ssh.exe` |
| F18 | `ssh.exe` of Windows starts only a real program or a `.cmd` as `SSH_ASKPASS` (a script: `CreateProcessW failed error:193`), and a `.cmd` gets only the **first** line of a question, and `cmd.exe` replaces `%NAME%` in it (corrected in SA2: the plan said the last line). So `SSH_ASKPASS` is bash itself, which finds its script by `BASH_ENV` and gets the whole question. The answer is handed back whole, also a pass phrase with blanks, `%`, `&`, `"`, `^`, a backslash and Cyrillic |
| F19 | The secret can go to that helper through a FIFO: it is in no file, no argument and no environment variable |
| F20 | A changed host key: ssh refuses, whatever the answer |
| F27 | **With `ProxyJump` there is a second ssh, and it asks by itself**: `BatchMode=yes` of the command line is not handed on to it, the environment is; `-v` then shows two `Server host key:` lines (c) |
| F28 | Settings of the user can break the kept shell: with `RemoteCommand` ssh refuses (`Cannot execute command-line and remote command`), `RequestTTY` changes line ends. The fixed list of §3.2 overrides them. The options `StdinNull`, `SessionType`, `ForkAfterAuthentication` were taken by all versions seen (8.9 and later); an older ssh refuses an unknown one |
| F30 | **The sh of macOS (bash 3.2) aborts when it has a copy of the stdin it reads its script from** (`exec 3<&0`): it frees the buffer twice, in a child that closes the copy and at a `read <&3` (CI 2027-01-02, 40 of 40; libmalloc: `not an allocated block`). Reading the plain stdin is right everywhere, for the turns are strict. No text for the other end may copy fd 0 |

Not measured: a login by password (the sshd of an ordinary user cannot check one; on CI a container can, stage SA), one-time codes,
a Windows server, real servers far away, `tc` delays on other systems than Linux.

## 3. How it works

### 3.1 The parts

* **`kcl/tremote`**, a unit that knows nothing of kfm (as `tarchive` for archives): a connection, its questions, listing, counting, transfers, changes.
  It is useful to scripts, and testable without a screen. The name is provisional.
* **`kcl/fv.fmsftp`**, class `TFmSftp : TFmPlugin`: places, titles, `Can`, and the calls of the contract. Loaded at the first connection.
* `fv.fm`: a row in the registry, the key and the menu item, the additions of §6.
* **Two small changes of other units**, both in SA: `tjob` can leave two open descriptors of the caller to a tool (today `kproc.closeFds` closes them all, so a tool could not use the
  kept ssh); `kproc.closeFds` takes more than one to keep.

### 3.2 The kept connection

1. `Open` starts `ssh ... 'exec sh'`, its stdin and stdout pipes of kfm, its stderr a file in a private folder (`tjob.stage -p`'s kind). That folder has a watchdog of its own, as the
   folder of the archives' F5 has, so that it goes with a killed kfm too. The functions kfm needs are sent as a script (about 4 KB).
2. **kfm's own shell never writes to the connection and never reads from it**: a write to a dead ssh is a SIGPIPE, a full pipe blocks the screen. The question is put into a file, and a tool of a job
   sends it and takes the answer. So every call has the box and Esc.
3. **The turns** (F22): a question is one line with quoted words, `'...'`, a quote as `'\''`; nothing of a name is ever expanded. An answer is `KFM NUMBER STATUS LENGTH`, then so many bytes.
   NUMBER is that of the question: an answer with another one ends the connection. Behind each answer inside an action the client says `more`, or sends the data that was asked for.
4. **A long command** (copying, deleting, placing, counting) is a child at the other end, and the shell waits for the client's line (F24). The end of the connection ends the child.
   The first answer tells the process number of the remote shell. After a break in a change the next connection looks whether that shell or its child is still there, and says so: `the earlier command is still running on HOST`. It does not kill it.
5. Anything a login script prints before the first answer is skipped, up to a limit of 64 KB; more is a reason.
6. An Esc, a time-out or a wrong answer ends this ssh. The object stays, the panel keeps its rows, and **the next call connects again**; nothing is repeated by itself, above all no change.
   With keys nobody sees the new login; a password see SF-D2; a one-time code is asked for again.
7. `ServerAliveInterval=15`, `ServerAliveCountMax=3`: a dead network is noticed after 45 s. Esc works at once.
8. **Nobody else holds the pipes** (F3): `tremote` knows its descriptors, and closes them in every ssh it starts; `fv.app.dosShell` closes kfm's descriptors in what the user starts. By number, for on a
   FreeBSD without fdescfs `kproc.closeFds` finds nothing to close. `Close` closes the pipe, waits a second, then ends ssh by its process number.
9. ssh has a process group of its own, so that Ctrl+C in a program the user has started from kfm does not reach it.
10. **The fixed options**, over whatever the user's settings say: `-T`, `RemoteCommand=none`, `PermitLocalCommand=no`, `ControlMaster=no`, `ControlPath=none`, `ForwardAgent=no`, `ForwardX11=no`,
    `ClearAllForwardings=yes`, `Tunnel=no`, `EscapeChar=none`, `StdinNull=no`, `SessionType=default`, `ForkAfterAuthentication=no`; the last three are left out for an ssh that does not know them. A test for each.

Two panels on one server are two connections: simple, and no panel waits for the other. The size of a listing's answer is limited as in `tarchive` (64 MiB).

### 3.3 Login

ssh is called with what the user gave and `~/.ssh/config` decides the rest (names, ports, keys, `ProxyJump`). kfm never reads a private key. Steps:

1. `BatchMode=yes`, `StrictHostKeyChecking=yes`. Most logins are done here. **The helper for questions is set from this step on and answers nothing**: the ssh of a jump host asks in spite of `BatchMode` (F27), and without the helper it would write on kfm's screen.
2. The host is unknown: once more with `-v`, only for the key; then a box with the host, the kind of key and the fingerprint, `No` the default. The host is the one ssh names in `No ... host key is known for HOST`:
   with a jump host that may be the jump host, and there may be two boxes, one after the other. After a yes ssh is started again and given **that** fingerprint (F17); ssh itself writes `known_hosts`. Another key in the second call is refused.
3. A password, a pass phrase or a code is asked for: **the helper first hands kfm the text of the question** (one FIFO), kfm shows a box with these words, the host and a line of stars, and the answer goes back by a second FIFO (F19).
   With a `.cmd` the question would be cut (F18), so bash itself is started. `NumberOfPasswordPrompts=1`.
4. A kept secret (SF-D2) answers only the same question, word for word, of the same connection, and **once for each login**: a wrong one is forgotten, and nobody else's question gets it.
5. **A changed host key is refused**, with ssh's text and the line of `known_hosts`. No button to go on: the user has to look.

kfm puts `StrictHostKeyChecking=yes` also over a `no` in the user's settings. Checking is never switched off.

### 3.4 A place

`sftp:[USER@]HOST[:PORT]:/PATH`, `sftp:me@host:/srv` as BM-D1 has it; `sftp:me@host:2222:/srv`; `sftp:[::1]:/srv`. In PATH `%` and control bytes, and bytes that are no UTF-8, are `%XX`, as in `arc`.

* USER has only letters, digits and `. _ + @ = -`, HOST letters, digits and `. _ -` (or an address in `[ ]`), neither begins with `-`; they go to ssh as `-l USER -p PORT -- HOST`. So no option and no piece of a
  `ProxyCommand` can come in by a bookmark.
* `user:password@host` is refused, with a word why: a place is stored in the history and in bookmarks.
* `Open` of `me@host` gives the full form with the home folder. Going to a place changes nothing at the other end.
* The base folder (for typed commands) is the folder the panel was in before.

### 3.5 Listing and copying here (F5, F3, F4)

1. `stat` gets the names in groups of some hundred, so that no command line gets too long. **A group that fails is asked again name by name**: a file that vanished between the glob and the `stat` costs its own row, not the folder. No `stat` at all: a reason. `tar` and the deleting take their names in groups too.
2. For a copy the list of all that is wanted is read first, with all below it: names, kinds, sizes, times, file numbers.
3. `tar -cf -` there (bsdtar with `--format=gnutar`, GNU tar with `--no-unquote`: F29, F13), cut into pieces of up to 4 MB by `dd` (F23), a piece waiting for its `more`; `tar -xf -` here, into `Get`'s empty folder. One regular file goes by `cat`: no tar needed. At 50 ms away a piece's turn limits the speed to some 80 MB/s. The piece is a file
   in a private folder at the other end, removed by a `trap`.
4. What came is compared with the list: name, kind, size. What is missing, shorter, or was changed while it was read gets a `WHY` and is not placed. kfm then asks and places as it does for archives.

**The other end is not trusted**: names with `..` or an absolute path, a link inside that leads out and a file written through it, entries that were not asked for. What `tarchive` already does
against such tars is taken over: `tremote` unpacks by the same rules, and nothing is unpacked but into the empty folder.

### 3.6 Copying there (F5, F6, F4)

1. The list of the target is read. Files that would be replaced: rc 3 of `Put`, with size, time and file number of each as `SEEN`. So all questions come before the first byte.
2. What is to be sent is cut into **portions**, some 64 MB of whole files each (a bigger file is a portion of its own); 500 photos of 5 MB are 42 portions. For each:
3. the data goes, in pieces, into a new folder `.kfm-up-XXXXXX` **beside the target** (the same disk), made with mode 700. The last piece has the length 0: without it the portion is `cut` and never placed (F14);
4. **names**, kinds and sizes are compared with the local list: tar's status says nothing about names (F29);
5. only then the files get their places, one after another, each by one step; the old file or the new one is there, never a half:
   * a name that was not there: `ln` (a link: `ln -s`, a folder: `mkdir`), which refuse a name that is taken; on a disk without hard links a look and `mv`;
   * a file that is replaced: a look whether it is still the one of `SEEN`, then `mv`;
   * **after each step a look at the file number under that name** (F26). Is it another one, the new file went into a folder that somebody made in that moment: it is taken out again, and the name gets a `WHY`.
   * Between a look and its `mv` another program can still come in: a split second, named in the manual.
6. The folder is removed, by the `trap` also after a break (F15). One that stays (power, a dead network) has a name that says what it is.

**An Esc ends the placing between two files**, as it ends every long command (§3.2, 4): files already in place stay, and the panel is read again. The portion that was on its way is lost, those before it are in place,
and the answer says which (C2).

An existing file keeps its rights and, where the user may do that, its owner; access lists and extended attributes are not kept (named in the manual). A link is followed and its target replaced, the link stays; then the folder
`.kfm-up-...` is made beside the **real** file, for that may be on another disk. Where that is not possible: a reason. No room, no right to write: a reason before anything of the portion was placed.

### 3.7 Changes there

* F7: `mkdir`, which refuses a name that is taken. Shift+F6: a look, `mv`, a look at the file number; the gap of §3.6 holds here too.
* F8: `rm -rf`, the names in groups, in the folder that was read, after a look that it is still that folder. It cannot be one step: a folder with a part that may not be deleted stays with that part. So kfm needs the addition C2.
* **F6 out deletes from the list that `Get ... move` has read, file by file**, each after a look at size, time and file number; then the folders, deepest first, by `rmdir`. Never `rm -rf`: a file that came after the listing was not copied, and stays with its folder and a `WHY`.
* F6 in: kfm deletes the sources that `Put` has placed.
* F4: an editor that comes back at once (`code`, `notepad++`) has not finished. When the file is unchanged and the editor was back within two seconds, kfm asks `Still editing? [Send when done] [Forget it]`. **When the sending is refused or breaks, the edited copy stays here and the box names its path.**
* **A change is never sent twice.** When the connection breaks before the answer, the reason says that it is not known whether it was done, and the panel is read again.

### 3.8 Servers without a shell

The second way, `sftp -b` with one connection per action, is taken **only on a definite sign**: the server's text (`This service allows sftp connections only`) or the end of the connection after a good login, and `sftp` then works. Never after a time-out: a slow server is not one without a shell.

**SD gives looking and fetching only** (walk, F3, F5 here, F6 not): times to the minute, names with a line feed or a backslash and digits shown but not touched, no counting. Whether links lead to a folder is asked one by one.
Each refusal has its reason.

**SE, sending files there** (the owner, 2027-01-01: looking and fetching alone is not enough). It begins with a probe and a design of its own. What is settled:
the file goes under a name of its own beside the target, its size is compared, then it is renamed. A new name can be sent to every such server. An existing file is replaced only where the server renames over it in one step;
elsewhere kfm refuses with the reason, for deleting first would leave a moment without any file. That OpenSSH's `sftp` asks for such a rename, and that others may lack it, is to be measured. Deleting, renaming, F4 and F6 there stay out.

### 3.9 Rejected

* **ControlMaster**: nothing on Windows (F1). Revision 1 used it for transfers on the other systems; one way for all is simpler, and the path of its socket is too long for the temporary folder of macOS (c).
* **An ssh of its own for each transfer** (revision 1): a second login on Windows, for every portion, which could not ask anything.
* **`sftp` for everything**: an inexact listing (F6), a connection per folder (F4).
* **The protocol of SFTP spoken by kcl itself** (`ssh -s HOST sftp`): exact, and right for every server, but binary with zero bytes: in bash a read per byte, or perl, which Alpine and FreeBSD lack. It could replace §3.8 later.
* **`sshfs`, `rsync`, `curl`**: not there by default on most of our systems.
* **A helper program copied to the server**: nothing of kfm's stays at the other end.

## 4. What can go wrong, and what happens

| case | what the user sees | what is kept |
|---|---|---|
| network gone while a folder is read | a box after 45 s, or Esc | the old rows; the panel stays in its place and does not climb (C6); Ctrl+R connects again |
| gone during F5 here | what is missing, by name | nothing half in the target folder |
| gone during F5 there | `the connection was lost`, and what was not sent, by name | whole files only, those of the portions before; maybe `.kfm-up-...` |
| gone while the files get their places (§3.6, 5) | which ones are in place as far as is known; the panel is read again | each file whole, old or new; no source is deleted |
| gone during F8 | `not known how far it went`; the next connection says whether the command still runs | – |
| Esc during F5 there, F8, F6 | what was done and what was not; the command at the other end is ended too | as above |
| disk full at the other end | tar's reason, and what was not sent | nothing of this portion is placed |
| somebody else changed the file (F4, F5 over it, F6 out) | a question, or a reason | both versions: the edited copy stays here, and the box names it |
| a file came into the folder during F6 out | the folder stays, with a reason | the new file |
| the host key has changed | refused | – |
| kfm's window closed | ssh ends with it | as with a lost connection |

An Esc reaches the other end through the connection. Where the network is dead at that moment, the command there goes on until the server notices.

## 5. Tests

* **Most tests need no server**: a small script stands in for `ssh` (`KCL_SSH`) and runs the command in a local `sh`, with a delay, a break after N bytes, a wrong answer, a login text, a changed key as the test wants.
  So they run everywhere, on the laptop too, and say what happens on a break at each step of §3.5 to §3.7.
* **A real sshd** on 127.0.0.1, as in the probe: own keys and settings in a temporary folder, a high port, stopped at the end. It is possible on every row of CI:

| row | sshd |
|---|---|
| Linux | package `openssh-server` / `openssh`, in the row's package list |
| macOS, FreeBSD | there already |
| MSYS2, Cygwin | package `openssh` |
| Git-bash | no sshd of its own: that of the runner's MSYS2, with Git's ssh and with `ssh.exe` |

  A row where it must run and does not is red, as with the archive tools. The laptop has Cygwin's; otherwise `skip` with its word.
* With the real sshd: an Esc in the middle of a deletion and of the placing, and what runs at the other end afterwards; a jump host (the same sshd twice) with an unknown key; each of the fixed options against a bad setting; the end of ssh while another panel and a background program of the user live.
* A login by password in one Linux container with a user made for it; a server with `internal-sftp` only, by settings, on every row that has an sshd.
* Listings: a name that vanishes between glob and `stat`, a folder of 60,000 files, no `stat`.
* The user's own `~/.ssh` is never read by a test: `-F` with a file of the test, and a check that `known_hosts` is as before.
* Shells at the other end: dash, bash, busybox, the sh of macOS and FreeBSD, by the rows themselves; a login shell fish or csh by the stand-in.
* Mutants only where the user's data can be lost: the last piece not looked at, names and sizes not compared, `SEEN` not compared, no look after `ln` / `mv`, **a file that came after the listing deleted by F6**, the source deleted without a yes, a change sent twice, a wrong fingerprint taken, a secret given to another question.

## 6. What the contract needs

Revision 8 is enough for open, list, enter, up, title, F3, F5 here, F7 and Shift+F6 as long as nothing breaks. Six additions, each small; **all six approved by the owner on 2027-01-01 (SF-D6)**; each is written into the contract by the stage that builds it:

| # | addition | why | without it |
|---|---|---|---|
| C1 | `Ask TEXT` (yes / no, `No` the default) and `AskSecret TEXT` (a line with stars), of `TFmPlugin` itself as `Job` is; allowed only between jobs, in `Open` and wherever a connection may be made again | host keys, passwords | logins with keys to known hosts only |
| C2 | `Remove`, `Put`, `MakeDir` and `Rename` may be done in part, or not known to be done: rc 4, and an array `WHY` as `Get` has it, **after an Esc too**. kfm lists what was not done, reads the panel again, and F6 deletes only sources without a `WHY`. In kfm `_plCall` has to let the 4 through (today it makes 2 of it after an Esc, else 1) | `nothing is changed` cannot be promised over a network | kfm would say `nothing is changed` after a break, and that may be false: then no F8, F6 and F5 there |
| C3 | F4: kfm itself does it, by `Get`, the editor and `Put ... replace`; `Get` of one file gives `SEEN` in `REPLY` for that. **Archives get F4 by the same code** | no member for `edit` today | no F4 on a server |
| C4 | `Count` may open a job (rc 2 Esc) | a folder's size costs a round trip and a walk at the other end | Space only marks, Ctrl+L gives a reason |
| C5 | `Connect`, asked of an object that is made and not opened (as `Pack`): the plugin's box for a new connection; `RESULT` the place. The registry names its key and menu item | nothing starts a plugin without a file today | only `cd sftp:...` and bookmarks |
| C6 | `Read` with rc 1 and the word `away` in `REPLY`: the place cannot be **reached** now, which is not "gone". The panel keeps its rows | kfm takes each failed `Read` for a place that is gone and climbs to the nearest one above, with a new connection for each level | with a dead network the panel tries every folder up to the root, 45 s each |

C2 also changes what is written at the four members for archives: they stay as they are, all or nothing, and never answer 4.

## 7. Stages

One card, one critic for the finished code and one closing run each, as with archives since K2; all rows once before main. The times come from the archives' stages K1, KA and KB (5, 5 and 5.5 hours from
the card to the closed stage, with CI) and from what the critic's round has added: they are hours of a session's run, not of the owner.

| stage | content | hours |
|---|---|---|
| **SA** | the changes of `tjob` and `kproc`; `tremote`: the kept connection in turns, long commands that end with it, the fixed options, login with its questions (a jump host too), listing, counting; the stand-in for ssh, sshd on CI | 6 to 8 |
| **SB** | C1, C4, C5, C6; the plugin: connect, walk, places, F3, F5 here; `dosShell` closes kfm's descriptors; kfm can be used for looking and fetching | 5 to 6 |
| **SC** | C2, C3; F5 there, F7, Shift+F6, F8, F6 both ways, F4 (for archives too); texts that today say `in the archive`, F8's question with host and folder | 6 to 8 |
| **SD** | servers without a shell, looking and fetching (SF-D1); manual, key list, speed rows, the live check's list | 3 to 4 |
| **SE** | sending files to a server without a shell (§3.8): probe, design, code | after its probe |

**SA closed 2027-01-02**: the unit [tremote](../../../../tremote/README.md), card [SA_CARD.md](SA_CARD.md), one critic (9 findings, all taken), CI runs 53226789808 (all rows) and 53229361499 (the stage run; its one
red test, kfm's list of forks, was corrected after it). What SB and SC have to know from it: ssh's own time limit runs while a jump host's question is open, so it is 20 s only where nobody can be asked; an answer ends with its
number again; a folder of more than 500,000 entries is refused; what a script starts in the background keeps the connection's pipes unless it closes them (`kproc.closeFds`).

After SB there is something to use. The code goes into the copy `kbool-sftp` ([../SPLIT_PLAN.md](../SPLIT_PLAN.md) §3); SB and SC touch `fv.fm.sh`, so they begin after the division S1 has landed. SA does not touch kfm and can begin at once.
Order of landing: `update`, tests, `land`, as `docs/dev/SESSION_COPIES.md` of kbool says.

## 8. Questions to the owner: answered 2027-01-01

| # | answer |
|---|---|
| SF-D1 | (a), **and sending files there too**: stage SE |
| SF-D2 | (a): kept in memory until the panel leaves the server. The owner asked who can read it there: an administrator, and on Windows a program of the same user; another ordinary user cannot. The manual says so, and that a key with ssh-agent avoids it |
| SF-D3 | (a) |
| SF-D4 | (a) |
| SF-D5 | (a) |
| SF-D6 | (a): C1 to C6 |
| SF-D7 | (b) |

The questions as they were asked:

| # | question | choices, each with an example | recommended |
|---|---|---|---|
| SF-D1 | **Servers without a shell** | (a) They come last, in stage SD, for looking and fetching: your own Linux server works after SB, from a web hosting that gives only sftp you can copy here after SD, not upload to it. (b) Not at all: kfm says `this server has no shell`, about 2 hours less. (c) First of all: everything by the program `sftp`, for every server alike; then a file called `a<line feed>b` shows as two rows, and each folder takes 0.7 s instead of 0.05 | (a) |
| SF-D2 | **Passwords** | One login serves the whole panel, so a password is asked for once. The question is what happens after an Esc or a break, when kfm has to log in again. (a) kfm keeps the password in its memory until the panel leaves the server, never in a file: you press Esc in a slow folder, and the next Enter goes on without a question. (b) Forgotten at once: after that Esc the box comes again. (c) No passwords: keys only, kfm says `this server wants a password: set up a key`. A one-time code is asked for again in any case | (a) |
| SF-D3 | **A server seen for the first time** | (a) A box: `host: ED25519 SHA256:k9Ou... Connect?`, `No` the default; after a yes ssh remembers it in `~/.ssh/known_hosts`, as in a terminal. (b) kfm refuses and says: run `ssh host` once in a terminal | (a) |
| SF-D4 | **How far the first version goes** | (a) All of §1, F4, F6 and F8 included. (b) Looking and copying only (SA, SB and F5 there): about 4 hours less; to delete a file at the server you open a terminal | (a) |
| SF-D5 | **The key for a new connection** | (a) Ctrl+F, as in Total Commander, and a menu item; kfm does nothing on Ctrl+F today. (b) The menu item only | (a) |
| SF-D6 | **The contract**: C1 to C6 of §6 | (a) All six. (b) Some of them. What goes with each: without C1 no passwords and no new servers; without C2 no F8, F6 and F5 to the server; without C3 no F4; without C4 Space on a folder shows no size; without C5 no Ctrl+F, only `cd sftp:...` and bookmarks; without C6 kfm hangs for minutes when the network is gone | (a) |
| SF-D7 | **A big F5 to a server breaks off**: 500 photos, 2.5 GB, the line is cut at 400 | (a) All travel first and are placed at the end: after the cut nothing is there, you start again; the server needs room for 2.5 GB more than now, also when old photos are replaced; and a cut in the short time of placing still leaves a part. (b) The photos go in portions of some 64 MB and get their places portion by portion: about 390 are there, a second F5 with `Skip all` brings the rest; but after an Esc too the folder holds a part. To go on inside one big file (a film of 4 GB at 90 %) is neither, and would be a stage of its own | (b) |

## 9. The critic's round

One critic, 2027-01-01, on revision 1, with own probes on the laptop: 15 findings, all taken.

| # | finding | where now |
|---|---|---|
| 1 | F6 out deleted by `rm -rf` what came after the listing | §3.7, mutant in §5 |
| 2 | an Esc or a break did not stop the command at the other end | §3.2 (4), §3.6, F24, F25 |
| 3 | `ln` and `mv` go into a folder that took the name; a link's target on another disk | §3.6 (5), F26 |
| 4 | F4 with an editor that comes back at once; the edited copy after a refusal | §3.7 |
| 5 | kfm's own shell wrote to the connection | §3.2 (2) |
| 6 | secrets and questions with a jump host | §3.3, F27 |
| 7 | inherited pipes keep ssh alive | §3.2 (8), F3 |
| 8 | the user's settings against the kept shell | §3.2 (10), F28 |
| 9 | C2 too narrow; a dead network took the panel to the root | §6 C2, C6 |
| 10, 11 | transfers had an ssh of their own that could not ask, and a stream without lengths | §3.2 (3), §3.5, §3.9, F21 to F23 |
| 12 | `stat` for all names at once | §3.5 (1) |
| 13 | socket path on macOS; the private folder without a watchdog; `-v` in every login | §3.9, §3.2 (1), §3.3 (2) |
| 14 | changes by `sftp` were not designed | §3.8: stage SE, with a probe of its own |
| 15 | texts of SF-D2, SF-D6, SF-D7 | §8 |

The one-connection design of revision 2 came after the critic; the probe of F21 to F24 is its check, and the critic of stage SA's code reads it again.
