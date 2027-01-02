# Card SB: the plugin `sftp` for looking and fetching

Compared with the code of kcl ad0df94, 2027-01-02. Read first, **not repeated here**: [PLAN.md](PLAN.md) §2 (the facts), §3.1 to §3.5, §4, §6; the contract, [../plugins/PLAN.md](../plugins/PLAN.md) §3.2 to §3.4 and the comment above
`class TFmPlugin` in `fv.fm/fv.fm.sh`; [tremote/README.md](../../../../tremote/README.md). Where this card is more exact, the card counts.

After this stage the user goes to a server by Ctrl+F, `cd sftp:me@host`, a bookmark or the history, walks there, looks at files (F3), counts (Space, Ctrl+L) and copies them here (F5). Nothing at the server can be changed yet: the gate says so.

Three parts, each reviewed and committed by the supervisor. SB1 and SB2 touch different folders and may go at the same time; SB3 comes after both.

| part | content | folders |
|---|---|---|
| **SB1** | kfm: C1, C4, C5, C6 of the contract; what a program started from kfm does not inherit | `fv.fm`, `fv.app` |
| **SB2** | `tremote`: fetching | `tremote` |
| **SB3** | `fv.fmsftp`, its row in the registry, texts | `fv.fmsftp`, a few lines of `fv.fm` |

## SB1: kfm

### C1: `Ask` and `AskSecret`, of `TFmPlugin` itself, not to be overridden

* `Ask TEXT [TITLE]`: rc 0 yes; rc 1 no, Esc or the window's end. Buttons Yes and No, **No is the default**. TEXT has several lines (host, kind of key, fingerprint): the lines stay lines, a long one is wrapped and never cut without a sign: a fingerprint is always seen whole, on a screen of 80 x 24 too.
* `AskSecret TEXT [TITLE]`: rc 0 and `RESULT` = what was typed, as it was typed (blanks at both ends, quotes, UTF-8, empty too); rc 1 Esc or Cancel, `RESULT` empty. The line shows one star for each character, never the text. 1000 characters are enough.
  A paste goes in like typing. Up, Down and the history of kfm do not know it.
* TEXT and TITLE may be a server's: control characters become `?`, and what is too long for the screen is cut with a sign. TITLE is the plugin's own word for who asks (`Login at me@host`), so a server cannot pretend to be somebody else.
* **Where the typed text is**: in the input line's object while the box is open, in `RESULT` after it. Not in a file, not in a process's words or environment, not in `__FV_*` afterwards (paste buffers, the draw buffer's history, the last event), not on the screen.
  A test looks through `declare -p` after the box is closed and `RESULT` is emptied.
* Allowed only when no job is open (rc 1 at once otherwise), and only in a member that may open a job, `Connect` and `Pick` included. After an Esc in a job's box of the same call too: then rc 1 at once, as `Job` does.
* The box comes up over the panels; afterwards the job's box may come again (`Job` in the same call). The member's IFS and `set` options are as `fv.fm._plDo` says.
* A mouse press or a key typed before the box was there must not answer it: as the job's box does it (`fv.fm.sh`, "Job"). A Yes by a typed-ahead Enter is impossible anyway, for No is the default; a secret must not begin with keys meant for the panel. Say in the report what you did.

### C4: `Count` may open a job

`Count` may answer rc 2 (Esc): nothing is said, nothing is marked wrongly: on Space the mark that the key has set stays, without a size. The rest of its answer as it is. What is written about it in the contract and in the class comment ("at once, no job") is changed. Space keeps its speed for archives.

### C5: `Connect`, and the key Ctrl+F

* A member `Connect`, asked of an object that is made and not opened, and deleted after the call without a `Close` (as `Pack`): the plugin's own box for a new connection. rc 0 and `RESULT` = DATA for `Open`; rc 1 with a reason: a box; rc 1 without one and rc 2: nothing. Default: rc 1, `the plugin cannot do this`. It may open modal boxes (`fv.msgbox`), no job.
* Then the active panel goes there as by `cd NAME:DATA`: the same function, the same history.
* The registry gets one more table, NAME → the text of the menu item (`Connect to a server...`, with its hot letter). Ctrl+F and the item work with the plugins in it: none, the key does nothing, as today; one, it is asked; more, a list to choose from is not built: the first in byte order, and a comment says so.
  The key is an action of the group `go` in the table of the gate, so it works in a plugin's panel too. Ctrl+F leaves the list of dropped keys.
* F1, the menu, the key list of the README.

### C6: `away`

`Read` with rc 1 and the word `away` in `REPLY`: the place cannot be reached now. `fv.fm._plStill` does not climb then: the panel keeps its rows, its marks and its place, and one box says the reason. `_plFresh` and `_plGo` do that already; a test for each. rc 1 with anything else in `REPLY` is as today.
`fv.fm._plCall` and `_plRead` have to let the word through without mixing it up with a reason. F5 into a folder, a command line that ends, and Ctrl+U never read a plugin's panel: look whether that is so, with a test.

### What a program started from kfm does not get

`fv.app.dosShell` closes, in the child, the descriptors that somebody has put into a new table of `fv.app`, by number (PLAN §3.2, 8): `FV_APP_SHELL_CLOSE[KEY]="10 11"`. Empty: nothing changes. The kept descriptors of kfm itself stay as they are. A number that is not open, or no number, does no harm.
Look for other ways by which kfm starts something that lives on without `kproc.closeFds` (F3, F4, a command with `&`), and say what you have found.

### Texts

The contract becomes revision 9: the table of the members, the class comment, README. `Get` for a plugin over a network: the box of F5 and the reasons must not say `archive` or `Unpack` where a plugin is not one. Only the texts that this stage shows; those of F6 and F8 come with SC.

### Tests and mutants of SB1

In `fv.fm/tests`, a file or two more, with the test plugin of `fm_tstplug.sh`. Mutants: Yes the default; the secret drawn; the secret left in a variable; `away` climbs; a `Count` with rc 2 marks a size of 0; Ctrl+F refused in a plugin's panel; the descriptors not closed.

## SB2: `tremote`, fetching

What is wanted from PATH and the names NAMES (empty: all) comes into an empty local folder, and the caller learns for each name whether it is whole. One connection, in turns, as all else there (PLAN §3.2, §3.5). You design the members; they follow the pattern of the others: a pair for somebody's job (`GetJob` / `GetRead`, more steps if it needs them,
as `ttreecmp.read` works in the job that is open) and one call that does it all for a script (`Get PATH NAMES DIR WHY`). What has to hold:

1. **The list first**: all that is wanted, with everything below it: path, kind, size, time, file number. Names with any byte. A name that is not there gets a reason and the others come.
2. **The transfer**: one regular file by `cat`; else `tar` there and `tar` here, with the options of F13 and F29, names never as options, in groups without a limit by the length of a command line (`-T` is not everywhere the same; look at what `find`, `tar` and `sh` of the rows can do). Pieces as in F23, each in a turn.
   **No byte of a piece goes on before the piece is known to be right** (its number, its length, its end mark), for a text of somebody else's in the middle would be in the user's file.
3. **The command at the other end is a child that ends with the connection** (F24, F25); its private folder there, if it needs one, goes by a `trap`. Esc here ends it all: no process, no file left at either end. Afterwards `away`, and the next `Connect` connects again.
4. **The other end is not trusted**: nothing is written outside of the empty folder, whatever the stream says: `..`, absolute paths, a link and then a file through it, names that were not asked for, a hard link to a file outside, devices. What `tarchive` does for its tars is the measure; use it where it fits.
   On Windows names that the disk cannot hold, and two names that are one there (`A`, `a`).
5. **What came is compared with the list**: name, kind, size, time. **The list is read again at the end**: what has changed there meanwhile (size, time, file number) gets a WHY. Missing, shorter, changed: a WHY that the user understands, never a silent gap. A folder that is not whole: as `Get` of the contract wants it, with `?` in front.
   What is not whole does not stand in DIR.
6. Times of files are kept, rights as `tar` gives them without root, no owner. Links come as links; where the local system makes none, as `fv.fmarc` does it.
7. **Progress**: how many MB of how many, in a form that the job's box shows (`tjob`'s progress lines), a few times a second at most.
8. A full local disk, no right to read there, a file that vanished, a folder that cannot be entered: a reason in words, and the rest still comes.
9. A file of 4 GB: no step that reads it into bash, and no second copy of it on the disk. Speed: measure 200 MB in one file, and 5000 small ones, on Git-bash and on a Linux row of CI.

Tests with the stand-in: a break after N bytes in the list, in a piece, between two pieces, in the last one; a foreign text in a piece; a wrong size; a list that lies; a hostile tar for each line of (4), made by hand; a file that grows, shrinks or is replaced while it is read; Esc, and what runs at the other end then.
With a real sshd: every odd name of F12, 9 MB, 3000 files, an empty file and an empty folder, links.
**Mutants** (data can be lost): the piece not looked at; the size not compared; the list not read again; the last piece missing and not noticed; a foreign name accepted; what is not whole left in DIR.

## SB3: `fv.fmsftp`, class `TFmSftp : TFmPlugin`

* `kk.uses kklass_pascal tremote`, as `fv.fmarc` does it. Start of kfm loads neither and forks no more than before. Model for style, globals, `_do` / `_c` and answers: `fv.fmarc`.
* **Places**: PLAN §3.4, every rule with a test. DATA as typed: `me@host`, `host:/srv`, `me@host:2222:/srv`, `[::1]:/srv`, with `~` not known. `Open` gives the full form, with the path that the server tells.
* **`Open`**: checks the text, starts nothing when it is wrong; then the login. **Login**: the steps of PLAN §3.3 by the halves of `tremote`: `Job`, `Start`, `WaitJob`, run, `WaitRead`; a question: the job ended, `Ask` / `AskSecret`, `Answer`, a new `Job`. A No or an Esc: rc 2, the connection closed. Title `Login at USER@HOST`.
  The secret: `KeepSecret` on (SF-D2), gone with `Close`. A wrong password: the reason of ssh, in a box; the user begins again.
* **Every member that needs the server connects again when the connection has gone**, with the same login, once, and repeats nothing else by itself.
* `Read`: `List`; `away` of `tremote` is `away` in `REPLY`; a folder that is not there or not readable is an ordinary rc 1. `fresh` means nothing: there is no cache. The names that kfm would refuse do not come from `tremote`; look.
* `Enter` and `Up` without a process, from the listing of the last `Read` and from the text. A link to a folder is entered by its own name. F3 on a link that leads to nothing: where it leads.
* `Title`: `sftp:USER@HOST:/PATH` readable, `%XX` only where it has to be. `Source`: none. `Has`: the same user, host and port.
* `Can`: yes for `view`, `copyout`, `count`; everything else `files at a server can only be looked at and copied from it yet`. `view` of a link to a file: as `fv.fmarc` decides.
* `Count`: `CountJob` in a `Job`. `Get`: SB2's members in a `Job` `Copying from HOST`.
* `Connect`: one input line, `Server: [user@]name[:port][:/folder]`, the last one typed in this session offered again; what it refuses it says in a box, and the line comes again.
* `FV_APP_SHELL_CLOSE` is kept right at each connect, reconnect and `Close`.
* `Close` ends ssh, leaves no variable, no process, no folder. Two panels on one server: two objects, each its own.
* A suite `fv.fmsftp/tests`, with the stand-in and with an sshd of its own where there is one (`tremote/tests` has both; do not copy them, source them); rows in `tests/kcl_units.sh`, the stub, `CHANGELOG.md`, `kcl/README.md`, `docs/fv.md`, both READMEs (for the user: how to connect, what ssh's own settings do, questions, passwords and who can read them (SF-D2), what does not work yet), F1.
* Steps with keys as for archives: Ctrl+F to a file copied here and looked at; a bookmark; Alt+Down; Ctrl+U; a dead connection and then Ctrl+R; Esc in the login, in a listing, in F5; quitting kfm with a connection open; kfm killed.
* The terminal is ended by Windows while F3 or an editor is open and the connection lives (kcl dfd3a31: `fv.video._hwon` in dosShell ends kfm and the program): no ssh, no process of ours and no private folder stays. ssh is in a group of its own, so the signal does not reach it. Model: `fv.app/tests/019_TerminalGone.sh`.
* Mutants: a place with a password accepted; an option in a host name; a changed host key taken; the answer No goes on; the secret kept after `Close`.

## Rules

* The tree is shared with the other part's builder and the supervisor. Only the files of your part. Commit nothing, stage nothing; no `git stash`, `checkout`, `restore`, `clean`. No agents of your own.
* **The laptop is small, and its bash runtimes stall under load**: one test file at a time, at least 8 GB of free commit first, every call under about a minute, longer ones in the background with a limit. A time-out here proves nothing; what depends on time goes to CI by the supervisor. No window on the screen, no live kfm, no VM. Stop only what you have started.
* **Never the owner's `~/.ssh`**: not read, not written, no key, no host of it, no `known_hosts`. Only 127.0.0.1, a high port, own keys and own settings in a temporary folder, stopped at the end. Nothing is installed, no Windows service touched.
* Never a secret in a file, a process's words, an environment variable or a message: also not in tests' output.
* `python -I file.py` only (no `-c`, no stdin). The Bash tool makes one of two backslashes: such text goes through Write. LF ends of lines. Scratch files in a folder of your own below `C:/Users/1/AppData/Local/Temp/claude/s/780856407904/scratchpad`.
* Delete only your own scratch folder, or paths you created yourself, each by its full name: no wide globs in `/tmp`. What is not yours: look, leave it, and name it in the report.
* bash 5.1 to 5.3, Linux (GNU, busybox), macOS, FreeBSD, Git-bash, MSYS2, Cygwin. No GNU-only option without a way for the others; no `grep -r` over a folder with a FIFO. The lints of `kcl/tests` (002, 016, 017) and the CI's ShellCheck lists. `fv.fm/tests/001` counts every fork of kfm: a new one is named there with its reason.
* Comments short: why, not what. Code as the files around it. No text for users that says more than is true.
* What changes the contract beyond this card, or what the user sees: stop and report, no guess.

## Done when

The new tests and those that the change can touch are green on Git-bash, and the new ones on Cygwin; each mutant is killed by a named test; ShellCheck and the lints are clean. Report: what changed, with lines; counts; mutants; times; deviations with reasons; what was **not** checked; what is left behind.
