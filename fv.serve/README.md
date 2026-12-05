# kcl/fv.serve — the fv protocol utility

Part of the `fv.*` text UI ([plan](../docs/dev/fv/PLAN.md), design
[P5_DESIGN.md](../docs/dev/fv/P5_DESIGN.md), D42 / D43): a server that
builds fv views from command lines on stdin and writes event lines on
stdout, the UI on the terminal — so that a program in any language (a
bash script, python) can drive Free Vision's dialogs. The command will be
`bin/fvserve`.

**Status: P5 stage 5a-2** — the wire (below), the id table, the number
guard, `hello` / `sync` / `quit`, and the event loop (`fv.serve.main`,
"The loop" below). Not usable yet: the commands that build views (5a-3
on), the events (5a-4) and the command `bin/fvserve` (5b-4) come next.
The unit loads `fv.dlg` (and with it `fv.app`,
`fv.dialogs`).

## The wire

One protocol in both directions (P5_DESIGN.md §1).

### Lines and fields

* **A line** is fields joined by one TAB, ended by LF. A CR right before
  the LF is dropped (Windows text-mode pipes write CR LF), so **the last
  field of a line cannot end in CR**; a CR elsewhere in a field passes.
* **A field** is any text without TAB, LF and NUL. Inside a field a
  backslash starts one of:

  | written | means |
  |---|---|
  | `\t` | TAB |
  | `\n` | LF |
  | `\\` | one backslash |
  | `\-` (the whole field) | the empty string |

  Any other pair (`\q`, `\r`), `\-` inside a longer field and a lone
  trailing `\` are refused: `error SEQ bad-escape FIELD`, the command is not
  run. A writer that forgot to escape `C:\data` gets an error, not a silent
  `\d`.
* **The empty string** is written `\-`, so no field is ever empty on the
  wire and a bash reader may split with `IFS=$'\t' read -r -a` (which drops
  empty fields: TAB is IFS white space). The server also accepts a real
  empty field in a command. An omitted trailing field is an empty one.
* **Commands only**: blank lines and lines starting with `#` are skipped.
  Every line the server reads has a number **SEQ** from 1 (comments and
  blank lines too); errors name it. Blank means empty (after the CR is
  dropped): a line of spaces is a command (`unknown-command`), and a line
  that starts with TAB has an empty verb (`unknown-command \-`).
* **Encoding**: UTF-8 expected; other bytes pass through unchanged (drawn
  as `?`). NUL bytes are dropped (bash cannot hold them). A bash limit: an
  invalid UTF-8 lead byte followed by the byte 0x01 may lose that 0x01
  (`read -n` in a UTF-8 locale drops it); valid UTF-8 is never affected.
* **Note for bash clients** (5c-1's `fvclient.sh`): §1.6's one-line reader
  `IFS=$'\t' read -r -a` keeps every field (none is empty on the wire), but
  after an invalid UTF-8 lead byte a following byte 0x01 or 0x7f may be
  lost or changed — the same bash limit; a client that must pass arbitrary
  bytes reads in the C locale.
* **The line cap**: a command line is at most **65 536 characters** before
  its LF (a CR before the LF counts). bash counts characters in a UTF-8
  locale, so that is at most 256 KiB of bytes. A longer line is discarded up
  to its LF and answered once with `error SEQ line-too-long`; the next line
  is served normally. A line that arrives in pieces is kept between reads,
  never past the cap.
* A field echoed in an error is cut to 64 characters.

### Shape

```
VERB  ⇥ FIELD ⇥ FIELD …        a command (stdin)
EVENT ⇥ FIELD ⇥ FIELD …        an event  (stdout)
```

Readers ignore unknown events and extra trailing fields. The server
answers an unknown command with `error SEQ unknown-command VERB`, and a
command with more fields than it takes with `error SEQ bad-args …` (the
command is not run) — so a newer client that sends a trailing field a
later protocol 1 server added gets `bad-args` from an older server.

### Commands so far

| command | fields | answer |
|---|---|---|
| `hello` | `[VERSION]` | the hello line `hello⇥fvserve⇥1⇥W⇥H`; a VERSION other than 1: `error SEQ version server speaks 1`, the session ends (`bye error`, exit 2) |
| `sync` | `TOKEN` | the frame shown, then `sync⇥TOKEN`; a TOKEN ending in CR (a field cannot end in CR on the wire): `error SEQ bad-text` |
| `quit` | — | the session ends: `bye⇥quit` (below) |

The server's first line is the hello line, its last `bye⇥REASON`.

### Errors

`error⇥SEQ⇥CODE⇥DETAIL` — the command has no effect, the server goes on.
Codes so far: `bad-escape`, `line-too-long`, `unknown-command`, `bad-args`, `bad-text`,
`bad-number` (DETAIL: the field's name and value, or the range it missed:
`W -5 not in 4..80`), `bad-id`, `id-in-use`, `unknown-id`, and the session
error `version`. The full list is P5_DESIGN.md §1.5.

### Ids, names, numbers

* **Ids** are the client's names for windows and controls:
  `[A-Za-z_][A-Za-z0-9_.-]{0,63}`, unique while the view lives. The server
  keeps them in a table (id → its own instance name `__fvs_N`); a client
  id is never part of a variable name, a pattern or code.
* **Key names** `kb[A-Za-z0-9]{1,24}`, **command names**
  `cm[A-Za-z0-9_]{1,40}`.
* **Numbers**: an optional `-` and 1–6 digits (`0012` is 12, `08` is 8,
  `-0` is 0; `+5`, `1e3`, `0x10`, blanks are refused), then the field's
  range:

  | field | range |
  |---|---|
  | a window's W / H | 4 … screen W / 3 … screen H |
  | a window's X / Y | 0 … screen W − 1 / 0 … screen H − 1 |
  | a control's X / Y | 0 … 998 |
  | a control's W / H | 1 … 999 / 1 … 99 |
  | MAXLEN | 1 … 65 535 |
  | FLAGS / an index | 0 … 15 / 0 … 999 999 |
  | `click` X / Y | 0 … screen W − 1 / 0 … screen H − 1 |
  | `hello` VERSION | 1 … 999 999 |

## The loop

`fv.serve.main [--fv-headless] [--fv-size WxH] [--fv-out FILE]
[--fv-keys FILE|&N] [--fv-idle ACTIVE,QUIET]` runs one session
(P5_DESIGN.md §4): the application (`TServeApp`, no status line), the
hello line, the loop, `bye⇥REASON`. `--fv-headless` and its flags are
fvdlg's (frames to FILE, default `/dev/null`; keys from FILE or the fd N;
without keys the wait is a blocking read of stdin). rc 0; 2 after a
session error; 255 for bad options or no terminal (one line on stderr).

* **One hook.** `TServeApp.GetEvent` — registered in fv.views' elision
  table, so an idle wake costs no kklass dispatch — is the event source of
  every loop. Each call: which loop reads; the lines waiting on stdin read
  into a queue (`read -t 0`, then timed reads; a partial line is kept for
  the next poll; a flood is read in 20 ms slices so keys keep their turn);
  the queue run; then the next key with the **adaptive timeout**: 0 while
  a runnable line waits, 0.05 s while there was input (a line or a key) in
  the last 2 s, 0.25 s after that (`--fv-idle`, each 0.01 s or more).
* **Quiescence.** A command runs only when no injected key is queued and no
  FV event is pending, and after a changed command set was broadcast (the
  `cmCommandSetChanged` Idle would send; also before `sync`'s frame), so
  everything a command causes is written before the next command's
  replies.
* **Whose loop.** Commands run only when the innermost loop is the
  server's (the application's, or one the server's `exec` runs). Inside a
  menu box, a drag, mouse tracking or a modal some handler runs, only
  `press type click get getall dump sync hello quit` run; the first other
  line waits for that loop to end and is announced once as
  `blocked⇥SEQ⇥VERB⇥LOOP` (LOOP `menu` / `drag` / `mouse` / `modal` /
  `other` — a loop the server does not know); a `quit` behind it ends the
  session at once.
* **Not supported in v1:** a `TServeApp` subclass whose `GetEvent` calls
  `inherited` puts its own frames in the loop walk: every loop then looks
  foreign and the queue stalls at its first command.
* **The end.** `quit` (and a `hello` version mismatch) drops what is queued
  and reads nothing more; stdin's end does the same once nothing queued can
  run (the queue empty, or its head waiting in a foreign loop). Every loop
  then ends, the inner first (fv.views' end-of-input latch), and the last
  line is `bye⇥quit`, `bye⇥eof` or `bye⇥error`. The end of the key input
  (fv.keyboard's end-of-file flag) only moves the wait to stdin; any other
  failure of the event source is a session error: `error⇥0⇥terminal⇥…`,
  `bye⇥error`, rc 2.

## Tests

`tests/001_Contract.sh` (the kcl contract, fork-free, the safety scan, the
elision registration, a session under `set -eu` and `PATH=''`),
`tests/002_Wire.sh` (the wire, the cap, the injection and number corpora,
the bash and python clients of the design as round trips),
`tests/007_Loop.sh` (the loop: ordering, quiescence, quit / stdin's end,
the foreign-loop rule with a menu box, a drag by keys, mouse tracking and
a handler's modal, partial lines, a flood, the adaptive timeout), `tests/012_Budget.sh`
(dispatches per idle wake and per command, wakes per second, fork-free).
