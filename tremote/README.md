# kcl/tremote — a connection by ssh that is kept

A kklass class without a screen: one `ssh` to one server, and a plain `sh` at its other end that is asked
questions: what is in a folder, how much is below it; and files and folders come from there. Everything goes over
the same connection, so a question costs one way there and back, and a login happens once. A kcl unit of its own (no
FPC class). It prints nothing and changes nothing at the other end.

It needs OpenSSH here (any since 8.0; the `ssh.exe` of Windows too), and there `sh`, `stat`, and for `Count`
`find` and `awk`, for `Get` `find`, `dd`, `od` and `tar`: GNU, busybox, macOS or a BSD. `Get` needs a `tar` here too, GNU's or that of
macOS and the BSDs (on Windows GNU's only); without one it brings files, one by one, but no folders and links. A server with sftp only is none for it.

```bash
source /path/to/kbool/kbool.sh
kk.uses tremote

ask() {                                            # KIND TEXT: what ssh wants to know
    case $1 in
        hostkey) read -r -p "$2"$'\n'"Is this the right key? (yes) " RESULT </dev/tty ;;
        secret) read -r -s -p "$2" RESULT </dev/tty ;;
    esac
}
TRemote.new R
R.Init me@example.org || echo "$RESULT"
R.Connect ask || { echo "$RESULT"; exit 1; }
R.List /srv A && echo "$RESULT entries in $REPLY"
for i in "${!A_name[@]}"; do printf '%s %s %s\n' "${A_kind[i]}" "${A_size[i]}" "${A_name[i]}"; done
R.delete
```

| Member | Does |
|---|---|
| `Init [USER@]HOST[:PORT]` | the server; starts nothing. `RESULT` = the parts in order. An address with colons goes into brackets, a password is refused (this name is kept and shown) |
| `Connect [ASK]` | the connection, when there is none yet. ASK: a function of yours for what ssh asks, see [The login](#the-login); without it nothing is asked and such a login fails |
| `List PATH PREFIX` | what is in the folder PATH (`''`: the home folder), into the [arrays](#the-arrays); `RESULT` = how many, `REPLY` = the folder's true path |
| `Count PATH NAMES` | the array NAMES = entries of PATH (empty: all); `RESULT` = `FILES FOLDERS OTHERS BYTES PARTIAL` of these and all below them; PARTIAL 1: something could not be read |
| `Get PATH NAMES DIR WHY [ALL]` | these entries of PATH (none: all) and all below them into DIR, an empty folder here, see [Files from there](#files-from-there) |
| `IsReady` | rc 0: a question can be asked |
| `Close` | the connection ended, its private folder removed |
| `Limit` | a field: how many seconds `Connect`, `List` and `Count` wait for an answer, and `Get` for the next part of it (120) |
| `KeepSecret` | the last secret that led to a login is remembered from now on, see [below](#a-secret) |
| `ForgetSecret` | and forgotten |

rc 1: `RESULT` = the reason in words, `REPLY` = `gone` (no such folder), `denied`, `away` (the connection) or `''`
(something else); no array is touched. rc 2 is a malformed call.

After `away` the next `Connect` connects again. Nothing is asked a second time by itself.

## In halves, for a job of your own

So that a script stays awake, with [tjob](../tjob/README.md):

| Member | Does |
|---|---|
| `Start` | starts ssh, waits for nothing |
| `WaitJob WORDS` | the array WORDS = what `tjob.add` takes behind your own options, for the first answer |
| `WaitRead OUT` | OUT is the file with that tool's stdout. rc 3: ssh asks something, `RESULT` = the kind, `REPLY` = the text |
| `Answer VALUE` | the answer; then `WaitJob` and `WaitRead` once more. `Close` instead: no answer |
| `ListJob PATH WORDS`, `ListRead OUT PREFIX` | the two halves of `List` |
| `CountJob PATH NAMES WORDS`, `CountRead OUT` | those of `Count` |
| `GetJob PATH NAMES DIR WORDS`, `GetRead OUT WHY [ALL]` | those of `Get`. The job has to be open with a staging folder on the disk of DIR: `tjob.new; tjob.stage -p "${DIR%/*}"`, then `GetJob`. Its progress lines are `server -> 12 of 200 MB` |

```bash
R.ListJob /srv W
tjob.new; tjob.add -o "$out" "${W[@]}"; tjob.run; tjob.end      # tjob.onWait, tjob.cancel: an Esc
R.ListRead "$out" A || echo "$RESULT"
```

Each `...Job` needs its `...Read`. After a job that was cancelled `IsReady` or `Close` ends the connection: an
answer that nobody has read would be taken for that of the next question.

## The arrays

One element per entry, in byte order, without `.` and `..`.

| array | |
|---|---|
| `_name` | the name, whatever bytes are in it |
| `_kind` | `f` file, `d` folder, `l` link, `o` something else |
| `_size` | bytes, of files only |
| `_mtime` | seconds since 1970 |
| `_mode` | the rights, octal |
| `_link` | what a link leads to |
| `_ld` | a link: `1` it leads to a folder, `2` to nothing that is there; empty: something else |

## Files from there

```bash
names=(photos notes.txt)
R.Get /srv names /home/me/new WHY || echo "nothing: $RESULT"
for i in "${!WHY[@]}"; do echo "${names[i]}: ${WHY[i]}"; done
```

DIR is an empty folder of this computer, by its full path. **What is in it afterwards is whole**, as far as names, kinds, sizes and times say
it; each other name has its reason in `WHY[i]`, `i` the index in NAMES: `it is not there`, `no right to read it`, `it was changed while it was read`,
`it has not come whole (Input/output error)`, `the disk is full here`. With a `?` in front it is a folder that **is** in DIR and lacks something: `?2 missing: a, b/c`. A
file that is not right is never in it. With NAMES empty the array ALL gets the names that were there, and WHY belongs to
it. `RESULT` = how many names have a reason.

rc 0 says only that it was tried; rc 1 that there is nothing at all. The connection may be lost in the middle: rc 0, `REPLY` = `away`, and what
came before, and was compared, is in DIR. It goes in portions, 400 names of NAMES or 256 MB each. **One folder is never divided**: a big one is one
portion, and after a break nothing of it is in DIR.

1. The list of all that is wanted is read, with everything below it.
2. The files come: `tar` there into `tar` here, one file alone by `cat`.
3. The list is read once more, and compared with the first one and with what is here. A file with another size, time or file number than before was
   changed meanwhile; it may be half the old one and half the new one, and does not come.

A `tar` that cannot read a file puts zeros in its place, as many as the file is long, and says so. Each file that it names does not come. When it fails and names
none, no file of that portion is trusted: up to 200 in one `Get` are fetched once more, each alone, and more than that are told as `may not have come whole`. A
folder that cannot be listed is told too: `?1 that could not be listed: mail (Input/output error)`.

No more is taken than was listed: a file that grows without an end is left at its listed size, `it was changed while it was read`; a `tar` may have 64 MB more.
When there is no room here for the notes that the comparison rests on, nothing comes: rc 1, in words.

Times of files are kept, rights as your `umask` allows them, owners are not. Links come as links; on Windows only where the user may make them (and with the runtime of MSYS2 only when what they lead to is there already), else with a reason. What
is neither a file, a folder nor a link is left out, with a reason. Two names that are one on this disk (`A` and `a` on Windows and macOS): neither comes, and of two such folders nothing that is in them. Windows
can have no backslash in a name.

**The server is not trusted**: a list with `..` or an absolute path in it, or with names that were not asked for, is refused; nothing is written
outside of the staging folder, whatever its `tar` says, and nothing that is not in the list comes into DIR. Each portion is unpacked into an empty
folder of its own, so a link that came with an earlier one leads nothing astray.

There and here a file goes through a temporary one in pieces of 4 MB at most, never as a whole. The one there is in a folder
`$TMPDIR/kfm-PID-N`, which is removed at the end, also when the connection breaks.

## The login

`ssh` itself logs in, with `~/.ssh/config`, the keys and the agent of the user. No key is read here. What it would
ask in a terminal comes to ASK, or as rc 3 of `WaitRead`:

| kind | text | answer |
|---|---|---|
| `hostkey` | three lines: the host, the kind of its key, the fingerprint | `yes`; anything else is a no |
| `secret` | ssh's own words, `me@host's password: ` | one line, 1000 bytes at most |

ASK gets both as arguments, puts the answer into `RESULT`, and says no with rc 1. There may be several questions in one
login: with a jump host (`ProxyJump`) its key comes first, then that of the host itself; a pass phrase for each.

* **The key of a host** is asked for when it is not in `known_hosts`, also when the user's settings say
  `StrictHostKeyChecking no`. ssh ends while somebody thinks. After a yes a new one is started and given that
  fingerprint, not a `yes`: another key than the one that was shown is refused. ssh writes `known_hosts`. (A jump host's
  ssh minds the user's settings alone: with a `no` there it asks nobody.)
* **A key that has changed** is never asked for: rc 1, the reason names the file and the line with the old one.
* A question with `(yes/no)` in any other words is refused.
* A key that has to be touched (FIDO): ssh waits for it, but nobody is told.
* Without ASK ssh runs with `BatchMode`.

### A secret

It is given to the question that it was typed for, by a pipe that only this question's own process reads. It is in no file,
no argument of a process, no environment variable, no message. `Connect` shows nothing of it under `set -x`. With `R.Answer "$x"` the
shell itself would show your line: put `set +x` around it.

Without `KeepSecret` it is forgotten when it has been handed over. With it, it stays in this shell's memory until
`ForgetSecret`, `Init` or `R.delete`, and answers **the same question, word for word, once in each login**. After a login that it
was given to and that did not come through it is forgotten, whatever the cause was, a `Close` or a new `Start` too: a wrong password sent
again and again locks an account. One is kept, the last that was typed, and only when its question came once in that login: ssh names no port, so a
jump host and the host behind it may ask in the same words. What asks for a `code`, `otp` or `token` is not kept, and nothing is given to an ssh before 8.7, which does not say
whose question it is.

Who may look into the memory of this process (root, on Windows any program of the same user) can read it.

## What is fixed

These options are put over the user's settings: they would break the connection, or do more than was asked.
`-T`, `NumberOfPasswordPrompts=1`, `ServerAliveInterval=15`, `ServerAliveCountMax=3`, `ConnectTimeout=20` (600 where somebody is there to be asked: that time runs on while the user types the password of a jump host; `Limit` does not), `RemoteCommand=none`, `PermitLocalCommand=no`,
`ControlMaster=no`, `ControlPath=none`, `ForwardAgent=no`, `ForwardX11=no`, `ClearAllForwardings=yes`, `Tunnel=no`, `EscapeChar=none`, `StdinNull=no`,
`SessionType=default`, `ForkAfterAuthentication=no` (the last three since OpenSSH 8.7), `LogLevel`.

`KCL_SSH` names another ssh than the first one on `PATH`.

## What is left, and when

ssh runs in a session of its own, without a terminal. A private folder (`$TMPDIR/.tremote-PID-N`, mode 700) has the question, the answers
and ssh's words. `Close` and `R.delete` remove it; when the script is killed a watchdog ends ssh and removes it. What ssh has started (a
`ProxyCommand`, the ssh to a jump host) is ended with it. At the other
end nothing is written but the temporary folder of a `Get`, and what runs there ends with the connection.

## Limits

* A connection belongs to the shell that made it: in a subshell every question is rc 1.
* Bash before 5.3 knows one `coproc` at a time: a `Start` while the script has one of its own running makes it forget that one (the
  variables `NAME`, `NAME_PID`), the process goes on.
* `$!` of the script is another one after a `Start`, `Answer` or `Connect`: take it before.
* What the script starts in the background, a subshell or a program, has the script's open files, so the connection's and the watchdog's pipe too. As long as
  it runs `Close` takes a second, and when the script has been killed the watchdog does not see that: ssh and the private
  folder stay until that program ends. `kproc.closeFds` as its first command prevents it (not on FreeBSD without fdescfs).
* Bash before 5.2 can ask nothing where there is no `/proc`: a login that needs an answer fails there.
* The `ssh.exe` of Windows under MSYS2 or Cygwin (not Git-bash): when a login through a jump host is given up, the second `ssh.exe`, which it has
  started for that host, stays as long as the jump host takes the connection and says nothing.
* A folder with more than 500 000 entries is not listed, and no more than that are fetched at once: rc 1, in words.
* `Get` on a disk of the server's that gives a file another number at each look (some network and FUSE file systems do): every file counts as changed, and none comes.
* A program that `ssh.exe` has started for a question, and that hangs (seen once, on Git-bash), is ended a second after the login; when the watchdog was killed too, by nobody.
* A file that is changed during `Get` and has the same size and the same second as before is not noticed.
* GNU's `tar` looks for each name in a list of all: 20 000 files in one folder cost a second here, 50 000 ten, 100 000 forty, each doubling four times as much.
* A server whose `tar` writes names of its own kind (not GNU's, busybox's or that of the BSDs) may lose long ones: they are told as missing.
* An answer is 64 MiB at most; one with a text of somebody else's in it (a program that the login has left in the background) is refused, `away`; and a login may print 64 KB in front of the first one.
* What a server makes ssh say goes into a file without a limit; only its end is read.

## Tests

`tests/` runs over a stand-in for ssh, `fakessh.sh`, and where there is an sshd over a real one on 127.0.0.1, with keys and settings of its own; `~/.ssh` is not
read. `KT_SSHD`: the program, when it is not in the usual places; `KT_SSHD_MUST=1`: no sshd is a failure. `012_Password.sh` needs a user made
for it, see `.github/ci/sshtools.sh`.
