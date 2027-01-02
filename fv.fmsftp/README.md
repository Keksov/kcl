# kcl/fv.fmsftp — the files of a server in the panels of kfm

`TFmSftp` is the plugin `sftp` of the file manager [kfm](../fv.fm/README.md): it shows the folders of a server in a panel, over ssh.
How it is used: [Servers](../fv.fm/README.md#servers-ctrlf) in kfm's manual. The connection and all that goes over it is
[tremote](../tremote/README.md)'s. In this version files are only looked at and copied from there.

The unit does not load alone: its parent class `TFmPlugin` is in `fv.fm`, and kfm loads this unit at the first server. It has no
functions for other programs; to list a server's folder in a script use tremote.

## A place

`[USER@]HOST[:PORT]:/FOLDER`, as in `me@host:/srv`, `me@host:2222:/srv`, `[::1]:/srv`. kfm writes `sftp:` before it (`cd sftp:me@host:/srv`, the
history, bookmarks).

* The first `:/` parts the two, so a folder may have a `:` or an `@` in its name.
* Without `:/FOLDER` it is the home folder; the place then has the path that the server tells.
* In FOLDER a `%`, the control characters and bytes that are no UTF-8 are `%XX`, in capital letters; so a place is one line of text. All else is itself.
* `//` and a `/` at the end are taken out. A folder with `.` or `..`, a `~`, `host:folder` without the `/`, and `//host/folder` are refused, with the
  way to write it. So are a password (`me:pw@host`: a place is stored), and names of a user or a host that ssh could take for an option.
* The folder is the one that was gone to: a link keeps its own name.

## Members

What each has to answer is written above `class TFmPlugin` in `fv.fm.sh`. Those marked with * need the connection; when it has gone they
make a new one first, once, with the same login.

| member | does |
|---|---|
| `Open TEXT` | looks at the text; a wrong one starts nothing. Then the login: a job `Login at HOST`, between its parts the questions of ssh, by `Ask` (an unknown host key) and `AskSecret` (a password, a pass phrase, a code). A No or an Esc: rc 2, and ssh has ended |
| `Has PLACE` | the same user, host and port, in the form above |
| `Read PLACE ARRAYS` * | the folder's entries, asked of the server each time: there is no cache. No connection: the word `away` |
| `Enter PLACE NAME` | the place of a folder, or of a link to one, out of the last `Read`. For a link to nothing, and for any link with `view` (F3), where it leads |
| `Up PLACE` | the folder above, by the text; at `/` out |
| `Title PLACE` | `sftp:me@host:/srv`; `%XX` only for control characters and bytes that are no UTF-8 |
| `Can WORD` | yes for `view`, `copyout` and `count`; the reason for all else |
| `Count PLACE NAMES` * | files, folders, others and bytes of these entries and all below them: `TRemote.Count`, in a job |
| `Get PLACE NAMES DIR WHY` * | these entries into DIR: `TRemote.Get`, in a job, with its staging folder beside DIR. What is there is whole; the others have their WHY |
| `Connect` | Ctrl+F: one line, the last server taken in this session offered; what is refused is said in a box, and the line comes again |
| `Close` | ends ssh, forgets the password, frees all |

**What belongs to an object**: one `TRemote`, so each panel has a connection of its own. Its descriptors are in `FV_APP_SHELL_CLOSE` while it is
open: a viewer or a command that kfm starts does not get them.

**When the connection goes** in the middle of something, that is not repeated: the member says so, and the next one connects again.

**A terminal that ends** ends kfm, and that ends ssh; so does tremote's watchdog when kfm is killed.

## Tests

`tests/tests.sh`. `001` the unit and its row in kfm's registry; `002` the text of a place; `003` `Open` and the login; `004` `Read`, `Enter`, `Up`, `Title`, `Has`;
`005` `Count` and `Get`; `006` `Connect`; `007`, `008` all of it by keys in kfm; `009` over a real sshd of this user's own on 127.0.0.1 (`KT_SSHD`,
`KT_SSHD_MUST`: as in [tremote](../tremote/README.md)); `010` the terminal ends. The others use tremote's stand-in for ssh. Nothing of `~/.ssh` is read or written.
