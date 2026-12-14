# kcl/fv.serve — the fv protocol utility

Part of the `fv.*` text UI ([plan](../docs/dev/fv/PLAN.md), design
[P5_DESIGN.md](../docs/dev/fv/P5_DESIGN.md), D42 / D43): a server that
builds fv views from command lines on stdin and writes event lines on
stdout, the UI on the terminal — so that a program in any language (a
bash script, python) can drive Free Vision's dialogs. The command is
`bin/fvserve`.

**Status: P5 stage 5c-3** — the wire (below), the id table, the number
guard, `hello` / `sync` / `quit`, the event loop (`fv.serve.main`,
"The loop" below), the commands that build views ("The views" below),
the events with the injected input ("The events" below), modal views
("Modal views" below), one-command dialogs ("One-command dialogs"
below), the status line and the menu bar ("The status line and the
menu bar" below), the command `bin/fvserve` ("The command" below) and
the session's lifetime ("The lifetime" below: a failed write, the
signals, Ctrl+C, the stderr buffer, `resize`), the client helpers for
bash and python ("Clients" below), the example form in both
("Examples" below), the process model ("The process model" below) and
the bench rows ("Cost" below). The unit loads `fv.dlg` (and with it
`fv.app`, `fv.dialogs`).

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
  A line whose last byte before the LF is a lone lead byte is one line
  (bash 5.2's `read` in UTF-8 takes that LF into the character and reads
  on: the server reads such lines in bytes on bash < 5.3).
* **A readonly `LC_ALL`** (RA-1; possible only for the sourced face
  `fv.serve.main`: readonly does not cross the command's exec): the reads
  cannot be put in the C locale and run in the locale as it is, with no
  message; under a readonly UTF-8 `LC_ALL` the two bash limits above come
  back (and a timed read that ends inside a character can lose its last
  bytes). Sessions of valid UTF-8 are not affected (`tests/001`).
* **A caller locale bash cannot restore** (L-2; the sourced face, or a
  command started with a rejected `LC_ALL`: its `LC_ALL`, or with `LC_ALL`
  empty its `LANG` / an `LC_*`, names a locale setlocale rejects): the
  server's C scopes and its split read's `LC_ALL=C` prefix would warn on
  each restore and leave C behind. `fv.serve.main` runs the session
  through `fv.video._gu`, which gives such a caller an `LC_ALL` every
  restore takes (the UTF-8 locale, else C: the one of its probe) and puts
  the caller's back silently after it; the same events, no message,
  `LC_ALL`'s value and export state kept (`tests/015`). Limit: an abort
  inside the session (an interactive Ctrl+C in the sourced face, an
  arithmetic error) under a rejected `LC_ALL` leaves `LC_ALL` set to the
  session's locale, still exported if it was; the others are fv.video's
  (its README, L-1 and L-2).
* **Note for bash clients**: §1.6's one-line reader `IFS=$'\t' read -r -a`
  keeps every field (none is empty on the wire), but in a UTF-8 locale
  bash 5.2 runs two events together after a lone lead byte, and after an
  invalid lead byte a following byte 0x01 or 0x7f may be lost or changed.
  A client that must pass arbitrary bytes reads in the C locale, as
  `examples/fvclient.sh` does ("Clients" below).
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
| `window` `dialog` `text` `label` `input` `button` `check` `radio` `list` `items` `set` `get` `getall` `title` `enable` `focus` `show` `hide` `close` `dump` | | "The views" below |
| `press` `type` `click` | | "The events" below |
| `exec` | | "Modal views" below |
| `dlg` | | "One-command dialogs" below |
| `status` `menubar` | | "The status line and the menu bar" below |

The server's first line is the hello line, its last `bye⇥REASON`.

### Events so far

Every line the server writes (P5_DESIGN.md §5.1); the sections below
have the details.

| event | fields | written |
|---|---|---|
| `hello` | `fvserve⇥1⇥W⇥H` | first, once (and as the reply to `hello`) |
| `sync` | `TOKEN` | the reply to `sync`, after everything the commands before it caused, the frame shown |
| `value` / `values` | `ID⇥VALUE` / `WIN⇥ID⇥VALUE⇥…` | the replies to `get` / `getall` ("The views") |
| `row`, `dump⇥end` | `N⇥TEXT` | the reply to `dump`, one per screen row |
| `key` | `WIN⇥VIEW⇥KEY⇥CHAR` | a key no view took ("The events") |
| `command` | `WIN⇥COMMAND⇥SOURCE` | a command nobody handled: a button, a menu item, a status key |
| `click` | `WIN⇥VIEW⇥X⇥Y⇥BUTTONS⇥DOUBLE` | a mouse press nobody took |
| `changed` | `WIN⇥ID⇥VALUE` | a value the user changed, once per burst |
| `result` | `DLG⇥COMMAND⇥ID⇥VALUE⇥…` | an `exec` ended ("Modal views") |
| `closed` | `WIN⇥cmClose⇥ID⇥VALUE⇥…` | a window destroyed (`close`, its close icon, Alt+F3) |
| `answer` | `ID⇥RC⇥TEXT⇥TAG⇥…` | a `dlg` ended ("One-command dialogs") |
| `blocked` | `SEQ⇥VERB⇥LOOP` | line SEQ waits for a foreign loop to end, once ("The loop") |
| `resize` | `W⇥H` | the terminal was resized |
| `error` | `SEQ⇥CODE⇥DETAIL` | a command refused (below); `error⇥0⇥…` a session error |
| `bye` | `quit` \| `eof` \| `error` \| `signal` | last, once ("The lifetime"; none when the event output is gone) |

### Errors

`error⇥SEQ⇥CODE⇥DETAIL` — the command has no effect, the server goes on.
Codes so far: `bad-escape`, `line-too-long`, `unknown-command`, `bad-args`, `bad-text`,
`bad-number` (DETAIL: the field's name and value, or the range it missed:
`W -5 not in 4..80`), `bad-id`, `id-in-use`, `unknown-id`, `bad-kind`
(DETAIL `VERB ID: KIND`, e.g. `items b1: button`), `bad-command`, `bad-key`,
`refused` (DETAIL the reason), the modal rules' `already-modal`, `modal`,
`not-in-modal`, `not-top-modal` (DETAIL the id), and the session error `version`. The full
list is P5_DESIGN.md §1.5.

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
  | a window's NUMBER | 0 … 9 |
  | a list's W (with its bar) | 2 … 999 |
  | `enable` | 0 … 1 |
  | a radio's / list's index (`set`) | 0 … its items − 1 |

## The views

The client builds fv's own views (P5_DESIGN.md §2) and names each with an
id. A window's X / Y empty = centred on the desktop; a control's X / Y are
inside its window's frame (0 0 = the first cell inside; the server adds
1). Every field is checked before anything is made; texts are data only,
control characters dropped from display texts (a static text keeps LF).

| command | fields | builds / does |
|---|---|---|
| `window` | `ID X Y W H TITLE [NUMBER]` | a `TWindow`, shown by `show` |
| `dialog` | `ID X Y W H TITLE [PALETTE]` | a `TDialog`, grey, shown by `show`; PALETTE `blue` / `cyan` / `gray` (empty or absent: `gray`; another word: `bad-args`) |
| `text` | `ID WIN X Y W H TEXT` | a `TStaticText` (`\n` a new line; wraps) |
| `label` | `ID WIN X Y W TEXT [LINK]` | a `TLabel` (`~h~`: its hot key focuses LINK, a control of WIN made before it) |
| `input` | `ID WIN X Y W MAXLEN [VALUE] [password]` | a `TInputLine` (`password`: shown as `*`) |
| `button` | `ID WIN X Y W LABEL [COMMAND] [default]` | a `TButton`, 2 rows (its shadow); COMMAND default `cmOK` |
| `check` / `radio` | `ID WIN X Y W H ITEM…` | `TCheckBoxes` (32 items at most) / `TRadioButtons` |
| `list` | `ID WIN X Y W H [multi]` | a `TListBox`, its `TScrollBar` the last column; `multi`: items marked (Ins) |
| `items` | `ID set\|add ITEM…` | a list's, radio's or check's items replaced / appended (a list keeps its focus on `add`) |
| `set` | `ID VALUE…` | the value (below); no event for it |
| `get` | `ID` | `value⇥ID⇥VALUE` |
| `getall` | `WIN` | `values⇥WIN⇥ID⇥VALUE⇥…` (the controls with a value, in their order) |
| `title` | `ID TEXT` | a window's title; a text's / label's / button's text (as `set`) |
| `enable` | `ID 0\|1` | a control's sfDisabled |
| `focus` | `ID` | the control focused (its window brought up when shown); a window brought up |
| `show` | `WIN` | inserted on the desktop (modeless), brought up; the first time, its first selectable, visible, enabled control focused |
| `hide` | `ID` | hidden (a list with its bar) |
| `close` | `WIN` | destroyed with its controls, their ids free again: `closed⇥WIN⇥cmClose⇥ID⇥VALUE⇥…`; a running modal: "Modal views" below |
| `dump` | — | `row⇥N⇥TEXT` per screen row, then `dump⇥end` (tests) |

**Dialog controls in a `window`.** A label, input, button, check, radio or
list in a `window` is drawn as Free Vision draws it there: TWindow's palette
has no entries for them, so they get scroller colours or FV's error colour
(a grey box for a label, pink for an input line). Put them in a `dialog`
(PALETTE `blue` for a blue look); `text` is fine in a window.

**Values** (`set`, `value`, `values`, `closed`): an input's text; a check's
`0` / `1` per item (`101`); a radio's index; a list's focused index, then
its marked indexes (multi), **one field**, blank-separated (`3 1 4`) — so
`values` stays ID / VALUE pairs; `set` takes them as one field or several;
a text's, label's or button's text (`set` / `get` only).

**One frame per batch.** The commands drained in one go draw into the
screen buffer with the terminal update held (as fv.views holds it over one
event); the frame goes out once after the batch, or at a `sync`. 25
drawing commands between two syncs: 3 frames instead of 27.

## The events

What the user does comes back as event lines (P5_DESIGN.md §5); `\-` is
"none" (no server window, no source).

| event | fields | when |
|---|---|---|
| `key` | `WIN VIEW KEY CHAR` | a key no view took (a key a view handles — Tab, a character in an input — writes none); WIN the selected server window, VIEW its focused control; KEY FV's name (`kbF5`, `kbAltX`), CHAR the character or `\-` |
| `command` | `WIN COMMAND SOURCE` | a command nobody handled: a button (SOURCE its id, WIN its window), a menu item, a status key (no source, no window), Esc on a modeless dialog (`cmCancel`; no source). `cmQuit` too: it ends no session, the client decides (`quit`) |
| `click` | `WIN VIEW X Y BUTTONS DOUBLE` | a mouse press nobody took: WIN the selected server window when the cell is in it, VIEW its control there; X Y in VIEW, else in WIN, else the screen's; BUTTONS FV's bits (1 left, 2 right, 4 middle), DOUBLE 0 / 1 |
| `changed` | `WIN ID VALUE` | a value the user changed (input, check, radio, list; the value as `get` gives it), **once per burst**: checked when no key is queued (none injected, none buffered or waiting on the key fd), for every control that had the focus while the burst's events were handed out — a typed word or a paste gives one line, a slow typist one per key, a burst that moves the focus one per field. The client's own `set` / `items` give none |
| `closed` | `WIN cmClose ID VALUE …` | the user closed a window (its close icon; Alt+F3 when the status line has `kbAltF3 cmClose`); its ids are free again — the same line as `close`'s |
| `resize` | `W H` | the terminal was resized; written when the server sees the new size: after an event wake, or before the next command runs (a resize not yet handled is settled first, the desktop re-laid, so the command sees the new size) |

**Ordering** (§5.3): lines are written in the order things happen; a
command runs only once the UI is quiescent, so all that a command causes —
the consequences of its injected keys too (`press⇥kbEnter` on a dialog
with a default button → `command⇥d⇥cmOK⇥ok`) — comes before the next
command's reply; a window's `changed` comes before its `command` /
`closed` of the same dispatch; `sync⇥T` (which checks the values first)
comes after everything the commands before it caused. Keys, the mouse and
resizes of the user can come between any two replies. In practice the lines
a client has already written go first (a slow read of a line already in the
pipe is retried before a key's turn), but a client must not rely on it
across a pause: a key typed meanwhile can come before its next command.

**Injected input** (tests, a client that drives the UI; in the foreign-loop
list, "The loop" below):

| command | fields | does |
|---|---|---|
| `press` | `KEY…` | key events: FV's key names, `kb` + `Ctrl` / `Alt` / `Shift` (in this order, each optional) + a base (`A`–`Z`, `0`–`9`, `F1`–`F35`, `Up Down Left Right Home End PgUp PgDn Ins Del Center Esc Enter Tab Back Space` and the punctuation names: `Minus Equal LftBrack RgtBrack SemiCol Quote OpQuote BkSlash Comma Period Slash Backslash RBracket Caret Underscore`); every name is checked before any key is queued (`error SEQ bad-key KEY`); an `Alt` + letter / digit carries its character (hot keys) |
| `type` | `TEXT` | one character key (`kbChar`) per character; a control character → `bad-text` (`press⇥kbTab` instead) |
| `click` | `X Y [BUTTONS] [double]` | a mouse press at the screen cell (BUTTONS 1–7, default 1 = left; `double`: a double click), then its release |

The marks behind `key` / `command` / `click` are kept per server loop (the
application's, each `exec`'s): what a dispatch of that loop left unhandled
is read at that loop's next event read, so a key is reported once, and
nothing from a menu box, a drag or mouse tracking (their keys are theirs).
No dispatch is added per key or per idle wake.

## Modal views

`exec⇥DLG` runs a dialog modal (FV's `ExecView`; P5_DESIGN.md P5-8; a
`window` is refused, `bad-kind`: only `close` or `quit` would end it): the
keys go to it until it ends, then `result⇥DLG⇥COMMAND⇥ID⇥VALUE⇥…` (the
command that ended it, then its controls' values as `values` gives them;
a value the user changed is reported by `changed` first). It ends by a
button whose command is `cmOK`, `cmCancel`, `cmYes` or `cmNo` (Enter on a
`default` button), by Esc or its close icon (`cmCancel`); a button with
another command comes back as `command⇥DLG⇥COMMAND⇥ID` while it goes on.
The client's commands go on running inside the modal (they are queued and
run by the modal's own loop), so a client can `set`, `get`, `type` or
`press` while it runs, and `exec` again inside it (nested, 32 at most:
then `refused`).

* The first time, its first selectable control is focused (as `show`). A
  dialog already on the desktop is brought up (and shown) for its `exec`;
  when a nested `exec` ends, the outer modal is brought back in front.
* **The view stays alive** after its `result`: `get` its values, `exec` it
  again (a form that failed the client's check), `close` it at the end.
* `close⇥DLG` of the running (top) modal ends it: `result⇥DLG⇥cmCancel⇥…`,
  then `closed⇥DLG⇥cmClose⇥…`, both before the reply of the next command
  (the queue waits until the modal's loop has ended).
* While a modal runs: `exec` of a running modal → `error SEQ
  already-modal DLG`; `show` or `hide` of it → `modal`; `close` of one that
  is not the top → `not-top-modal`; `focus` takes only a control of the top
  modal (else `not-in-modal`); `show` of another window puts it **behind
  every window, not selected** (a `show` after the modal brings it up and
  focuses it); `hide` / `close` of another window leave the modal its
  focus (and when the window focused before the modal is gone or hidden by
  then, the next one takes the focus after it); `set`, `get`, `items`,
  `title`, `enable` work on any view.
* `quit` and stdin's end: every running `exec` writes its
  `result⇥DLG⇥cmCancel⇥…`, the innermost first, then `bye`.

## One-command dialogs

`dlg⇥ID⇥ARG⇥…` runs `fv.dlg.run ARG…` in the server's application
(P5_DESIGN.md P5-9; fv.dlg's host mode — [fv.dlg's README](../fv.dlg/README.md)
has the flags): a message box, yes / no, an input or password box, a
menu, a checklist, a radiolist, a text file, an infobox, with fvdlg's
argv. When it ends: `answer⇥ID⇥RC⇥TEXT⇥TAG⇥…` — fv.dlg's status (0 OK /
Yes, 1 Cancel / No, 255 Esc, the close icon, the end of input, a
refusal), its `RESULT` (the input
text, a menu's tag, a checklist's answer in its output form; empty for 1
/ 255 and the boxes) and a list's chosen tags, one field each
(`FV_DLG_TAGS`). Example — a menu, Down, Enter:

```
dlg⇥pick⇥--menu⇥Pick⇥0⇥0⇥0⇥a⇥Apple⇥b⇥Banana
press⇥kbDown⇥kbEnter
                         → answer⇥pick⇥0⇥b⇥b
```

* **ARG… are fvdlg's words, passed as they are** (an empty field `\-` is an
  empty word; nothing is evaluated): fv.dlg's parser decides what is an
  option and what is text. The server parses them first with that parser,
  so these never get to the screen: a malformed call and `--help` /
  `--version` → `error⇥SEQ⇥bad-args⇥…` (fv.dlg's words); `--gauge` →
  `refused` (the server's loop reads no percentages); `--stdout`,
  `--stderr`, `--output-fd` → `refused` (the result is the answer line;
  stdout is the protocol's); the terminal's options (`--fv-headless`,
  `--fv-keys`, `--fv-size`, `--fv-out`, `--fv-times`, `--fv-screen`,
  `--fv-mouse`, `--fv-ascii` / `--ascii-lines`) → `refused` (they are the
  server's). Without an application (the in-process driver): `refused no
  desktop`.
* **ID** is checked and taken as a view's id while the dialog runs (`bad-id`,
  `id-in-use`) and free again after its answer; it names no view.
* fv.dlg's own refusals after that (a textbox's file missing or binary, a
  desktop too small for the dialog): `answer⇥ID⇥255⇥\-`, fv.dlg's line on
  the server's stderr.
* **While it runs** the dialog's loop is foreign (P5-15, "The loop"):
  `press type click get getall dump sync hello quit` run inside it (keys
  go to the dialog), any other line — a second `dlg` too — waits,
  `blocked⇥SEQ⇥VERB⇥modal`, and runs after the answer. No `key` / `command`
  / `click` events come from the dialog. A `dlg` from inside an `exec`'d
  dialog runs on top of it; the `exec` goes on after the answer.
* `quit` / stdin's end while it runs: `answer⇥ID⇥255⇥\-` first, then every
  running `exec`'s `result`, then `bye`.
* An infobox answers at once (0) and stays on the desktop until the next
  `dlg` (fv.dlg's host rule).

## The status line and the menu bar

P5_DESIGN.md Q3 (b): the word lists fv.menus takes, no grammar of the
protocol's own.

| command | fields | builds |
|---|---|---|
| `status` | `TEXT KEY COMMAND …` | the status line on the last row: TStatusLine over the triples (as `TStatusLine.new`'s; `def` groups are not taken: the server's views have no help contexts). An empty TEXT is a key-only item, an empty KEY a click-only one |
| `menubar` | `WORD…` | the menu bar on row 0: `fv.menus.menuBar` with exactly the word list — `item TEXT PARAM KEY COMMAND HELPCTX`, `line`, `sub TEXT [HELPCTX] … end` ([fv.menus' README](../fv.menus/README.md#the-bar-on-request-d23)) |

```
status⇥~F2~ Save⇥kbF2⇥cmSave⇥~Alt-X~ Exit⇥kbAltX⇥cmQuit
menubar⇥sub⇥~F~ile⇥item⇥~O~pen⇥F3⇥kbF3⇥cmOpen⇥0⇥end
press⇥kbF2               → command⇥\-⇥cmSave⇥\-
press⇥kbAltF⇥kbEnter     → command⇥\-⇥cmOpen⇥\-
```

* **Again** replaces it; **with no fields** removes it. The desktop is
  re-laid between them (below the bar, above the line); the windows keep
  their bounds (desktop-relative: with a bar they are one row lower on
  the screen; FV would grow them with the desktop), a window made after
  it is centred on the new desktop.
* **Checked before anything changes**: the triples' count and the menu
  list's shape (fv.menus' own parser; its reason as
  `error⇥SEQ⇥bad-args⇥…`, nothing on stderr); every KEY is a key name of
  `press` (`bad-key`), every COMMAND a command name as a button's
  (`bad-command`); control characters are dropped from the texts. Without
  an application (the in-process driver): `refused`.
* **Their commands** (a status key, a click on a status item, a menu
  item, a mapped key) come back as `command⇥\-⇥COMMAND⇥\-` when no view
  handles them. Commands a view handles do their work and write nothing:
  `cmClose` closes the selected window (`closed`), `cmZoom`, `cmResize`
  (a drag by keys), `cmNext`, `cmPrev`, `cmMenu` (opens the bar),
  `cmTile`, `cmCascade`. **`cmQuit` ends no session**: it comes back as
  `command⇥…⇥cmQuit⇥…` (from a button too) and the client sends `quit`
  when it agrees.
* **While a menu box is open** (Alt + a hot letter, F10 with `kbF10
  cmMenu` in the status line) the loop is foreign: `status` / `menubar`
  wait (`blocked⇥SEQ⇥VERB⇥menu`) and run after it closed.
* The status line works in the application's loop: inside an `exec`'d
  dialog its keys are plain keys (fv.app routes no event to it there, as
  Free Vision; only Turbo Vision routes them).

## The loop

`fv.serve.main [--fv-headless] [--fv-size WxH] [--fv-out FILE]
[--fv-keys FILE|&N] [--fv-idle ACTIVE,QUIET] [--fv-ctrl-c int|key]` runs one session
(P5_DESIGN.md §4): the application (`TServeApp`, no status line until `status`), the
hello line, the loop, `bye⇥REASON`. `--fv-headless` and its flags are
fvdlg's (frames to FILE, default `/dev/null`; keys from FILE or the fd N;
without keys the wait is a blocking read of stdin); `--fv-ctrl-c` is
"The lifetime" below. rc 0; 2 after a session error; 3 after a failed
event write; 255 for bad options or no terminal (one line on stderr).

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
  line is `bye⇥quit`, `bye⇥eof` or `bye⇥error`. Headless, the end of the key
  input (fv.keyboard's end-of-file flag) only moves the wait to stdin; on a
  terminal it is a session error, as any other failure of the event
  source: `error⇥0⇥terminal⇥…`, `bye⇥error`, rc 2.

## The command

`bin/fvserve [--in PATH|&N] [--out PATH|&N] [fv.serve.main's options]`
(P5_DESIGN.md P5-2, P5-13, §3, §7) — what a client starts:
`coproc FV { trap - INT; exec fvserve; }` in a bash script (the coproc
starts with SIGINT ignored: the lifetime below), `subprocess.Popen(['fvserve'],
stdin=PIPE, stdout=PIPE)` in python, `fvserve --in ui.in --out ui.out`
with named pipes. Commands on stdin, events on stdout, the UI on the
terminal (`FV_TTY`, default `/dev/tty`). In order, as `bin/fvdlg`:

1. the bash check in POSIX syntax (bash 3.2 / sh: one line, 255);
2. kbool's root from the file's own path (a symlink followed);
3. `--help` / `--version` as the first argument: printed, no load;
4. the guards, before the load (each refusal one line on stderr, 255):
   * no terminal for the UI — `FV_TTY` missing or not openable, `TERM`
     empty or `dumb` unless `FVSERVE_FORCE=1`; not checked with
     `--fv-headless` (anywhere in the line) or `FV_APP_HEADLESS=1`;
   * `--in PATH|&N` opened first, then `--out PATH|&N` (a FIFO's open
     waits for its peer: the client opens its ends in the same order).
     `&N` is an inherited fd, checked by a dup (`[[ -e /dev/fd/N ]]` is
     false for a FIFO on Git-bash, MSYS2 and Cygwin); a PATH must exist
     (`--out` is never created; a regular file is truncated); not
     openable → `cannot read --in 'X'` / `cannot write --out 'X'`;
   * the protocol's input or output (stdin / stdout, or `--in` /
     `--out`) a terminal: refused (both the protocol and the UI would
     read it; a timed read of a console tty hangs on ConPTY);
5. `kk.image --background fv.serve` (fvdlg's load image: the first call a
   plain load and a short background writer, then the image; with
   a lazy image by default (`KBOOL_IMAGE_LAZY=on`; `off` gives v1), kkore README "Lazy classes":
   fv.serve.sh's `kk.lazy --eager TServeApp TDesktop TBackground` keeps the
   classes every session loads at the start — with their ancestors
   TApplication, TProgram, TGroup, TView, the seven a `hello` needs —, the
   other 27 are evaluated at their first use, a `dlg` msgbox's 5 at its
   first call; test 016), the fds
   handed to the unit (`__FVS_IFD` / `__FVS_OFD`), `fv.serve.traps`
   (SIGPIPE ignored, the INT / TERM / HUP traps), then two top-level
   lines: `fv.serve.main "$@"` and `fv.serve._net`.

**The net** (P5-16): an arithmetic error anywhere in fv drops the rest of
the top-level line it happens in, so `fv.serve.main` would stop half way
with the terminal raw. Main clears a flag at its start and sets it at its
end; the next line, `fv.serve._net`, finds it clear, restores the
terminal (fv.video's exit path), writes `error⇥0⇥internal⇥…` and
`bye⇥error` (a failed write ignored) and exits 70. The test hook
`__FVS_TARITH=1` forces such an error right after the hello line.

| status | when |
|---|---|
| 0 | `quit`, or stdin's end (`bye⇥quit` / `bye⇥eof`) |
| 2 | a session error: a `hello` version mismatch, the terminal lost (`bye⇥error`) |
| 3 | the event output gone: a write failed (no `bye`) |
| 70 | the net: an internal arithmetic error (`bye⇥error`) |
| 129 / 130 / 143 | SIGHUP / SIGINT (Ctrl+C) / SIGTERM: the terminal restored, `bye⇥signal` |
| 255 | bad options, no terminal for the UI, stdin / stdout / `--in` / `--out` a terminal or not openable, kbool not found or not loadable (one line on stderr, no event) |

## The lifetime

How a session ends besides `quit` and stdin's end (P5_DESIGN.md P5-11,
§6.1):

* **A failed write.** `bin/fvserve` ignores SIGPIPE, so a write to a
  client that is gone fails instead of killing the server. The first
  failed event write ends the session: nothing more is written (no `bye`),
  every loop unwinds (the end-of-input latch, as for `quit`: inside nested
  `exec`s and `dlg`s too), the terminal is restored, exit 3, and the
  server says `fvserve: the event output is gone (a write failed)` on
  stderr (bash's own `printf: write error` line is not shown). A write
  that a trapped signal interrupts (EINTR: bash's traps do not restart
  it) is retried when the signal did not end the session (`--fv-ctrl-c
  key`'s SIGINT): the line goes out whole, or, for a line longer than the
  pipe's atomic size (PIPE_BUF) cut by the signal, its written part may
  come twice. On FreeBSD and macOS the C library keeps the unwritten bytes
  and bash flushes them once more right after the failed `printf` (that
  flush waits for the client to read): there the line is not retried, it
  has gone out once — unless a second signal cut that flush too (bash then
  drops the rest: the line lost, or cut without its LF), which ends the
  session as a failed write (exit 3). `bin/fvserve` started with stdout closed
  holds fd 1 on `/dev/null` opened read-only (so no file opened later
  takes it): the hello's write fails, exit 3 as above; a closed stdin is
  held the same way and reads as its end (`bye⇥eof`).
* **Signals.** `bin/fvserve` traps INT, TERM and HUP with
  `fv.serve._sig` (`fv.serve.traps`, which also ignores SIGPIPE); while the UI is up fv.video's handler restores the
  terminal first and runs it as the caller's. It replays the stderr
  buffer, writes `bye⇥signal` and the process dies of the signal: 130 /
  143 / 129. The bye comes only after the hello and once (a signal after
  the last `bye`, or before the hello, writes none), and never when
  stdout is gone or the signal came during a blocked event write (the
  bye would block too). No `result` lines are written for running
  `exec`s. Headless the same, without a terminal. (`fv.serve.main` called
  from your own bash sets no traps: call `fv.serve.traps` first, as
  `bin/fvserve` does; a trap you put over one of them later takes that
  signal out of `__FVS_OWNSIG`.) A signal ignored when the process
  started cannot be trapped by bash at all (POSIX; trap.c): a script's
  `coproc` or `&` child starts with SIGINT ignored, so start the server as
  `coproc FV { trap - INT; exec fvserve; }`; otherwise its INT trap is
  silently missing (no `kbCtrlC` in key mode, Ctrl+C never stops it in int
  mode). On FreeBSD and macOS bash's second flush
  (above) holds every trap until the client reads: headless, INT / TERM /
  HUP therefore keep their default action while an event write is under
  way — such a signal kills at once (128 + N, no bye); with the UI up the
  server's death waits until the client reads or closes its end (the
  terminal is restored then). A client that stops the server should close
  the server's stdout pipe or keep reading it (Python: `communicate()`, or
  `p.stdout.close()` before `p.terminate(); p.wait()`).
* **Ctrl+C** (owner decision D43 Q5 (c)): an interrupt by default, as in
  every fv program (the server restores and exits 130; the client gets
  SIGINT too when it is in the terminal's foreground group).
  `--fv-ctrl-c key` makes it a key: the terminal's signal keys are off
  (`stty -isig`, back at the restore), Ctrl+C comes as
  `key⇥WIN⇥VIEW⇥kbCtrlC⇥\-`, and the client decides. The Cygwin-family ptys
  (MSYS2, Cygwin: probed) send SIGINT for a typed Ctrl+C whatever the
  terminal settings, so in this mode the server also turns a SIGINT into
  that key (a `kill -INT` from elsewhere too). A typed Ctrl+C is a SIGINT
  on Linux, FreeBSD and macOS too, most of the time: bash's `read -n` of
  the terminal turns ISIG on while it waits (lib/sh/shtty.c,
  tt_setonechar), and the server's key reads wait so. The tty sends that
  SIGINT to its whole foreground process group: the server makes it the
  key, but a client in the same group gets it as well — a Python client a
  `KeyboardInterrupt`, a bash caller without an INT trap dies, a process
  substitution's children on bash 5.1 / 5.2 die. In key mode the client
  catches SIGINT while the session runs — catches, never ignores: an
  ignored SIGINT is inherited by the server, which then cannot trap it
  (above), while a caught one is reset to the default for the program the
  client starts. Python: `signal.signal(signal.SIGINT, lambda *a: None)`
  (or `SIG_IGN` only after the `Popen`); bash: `trap : INT`. A server in a
  process group of its own does not help without `tcsetpgrp`: it would be
  a background job of the terminal (SIGTTIN on its key reads) unless the
  client makes its group the foreground one (Python 3.11
  `process_group=0`, then `os.tcsetpgrp` while ignoring SIGTTOU). A hung
  client is then stopped from another window (SIGTERM).
* **The stderr buffer** (P4-6, fv.dlg's): when the server's stderr is
  the terminal, what the server writes there while the UI is up (a
  kklass error, fv.dlg's late refusals) is held in a private file and
  replayed after the restore (also after a signal or the net). A file or
  a pipe is never buffered, nor anything headless.
* **The terminal's end.** The key input's end on a terminal is a session
  error (rc 2, above); a hang-up is SIGHUP (129).
* When the client dies, the server sees stdin's end at its next poll and
  ends (`bye⇥eof` when it can still write, else exit 3) — measured on a
  pty: 0.2–0.5 s from the client's SIGKILL to the server gone, the
  terminal restored. In a real terminal the shell's prompt may appear in
  that window and is then covered by the switch back from the alternate
  screen. In the inbox conhost (Windows 11 10.0.26100) with cmd.exe as
  the shell this crashes conhost: cmd has started its line read in the
  alternate buffer, and after the switch back the next key ends conhost
  (0xC0000005); the window closes. A conhost defect (shown without fvserve:
  any process leaving the alternate screen under a pending cmd read); the
  server cannot avoid it after an outside kill. Windows Terminal is not
  affected.

## The process model

Where things go (P5_DESIGN.md §3):

| fd | the server's use |
|---|---|
| stdin (or `--in`) | the commands — must not be a terminal |
| stdout (or `--out`) | the events — must not be a terminal |
| stderr | the server's messages; held and replayed after the restore when it is the terminal ("The lifetime") |
| `FV_TTY` (default `/dev/tty`) | the UI: drawing and keys (fv.video; on the Cygwin-family runtimes through its reader process) |

* fv.video's reader and watchdog close every other fd, so the client's
  pipes reach their end exactly when the server exits, and the server
  sees the client's death as stdin's end.
* **bash** starts it from a **script** (`coproc`, "The command"): the
  coprocess stays in the terminal's foreground process group and may read
  the terminal. At an interactive prompt a coprocess is a background job:
  it stops (SIGTTOU) at its first `stty`, as `fvdlg … &` does.
* **python**: `subprocess.Popen` with pipes (the same process group);
  binary pipes recommended, text pipes work (the CR of CR LF is dropped);
  the events read on a thread (R-FLOW, "Clients").
* **Which python reaches the terminal** (probed on ptys; Windows: owner
  check L1, 2026-12-08):

  | client | the UI |
  |---|---|
  | Linux / macOS python | works |
  | MSYS2's (Cygwin's) python3 on a pty of its own runtime | works |
  | native Windows python in Windows Terminal or conhost (Git-bash, MSYS2 or Cygwin bash) | works, with stderr left on the console (the server's stdin and stdout are pipes, so stderr is the only console handle bash inherits: with `2> file` it exits 255 "no terminal"); conhost sets no `TERM`: `fvclient.py` gives the server `xterm-256color` |
  | native Windows python under mintty (Git-bash's window), or on any Cygwin-family pty | no controlling terminal across the native process: exit 255 "no terminal" before `hello` (`FvNoTerminal`) |
  | MSYS2's python3 under Git's mintty (another runtime's pty) | the same, 255 |

* **Headless** (tests, CI, the bench): `--fv-headless [--fv-size WxH]
  [--fv-out FILE]`, the keys from `press` / `type` / `click`, or `--fv-keys
  FILE|&N` through the real decoder; with no key source the server waits
  on stdin with a blocking read.
* **The client must not write to the terminal while the UI runs** (it
  would land on the screen); the server holds only its own stderr.

## Clients

Two helpers in `examples/` (P5_DESIGN.md §1.6, §1.7), copied or sourced by
a client; neither needs kbool itself, only `bin/fvserve`:

* **`examples/fvclient.sh`** (bash 4.4+, `source` it): `fv_start [ARG…]`
  (the server as `coproc FV { trap - INT; exec fvserve ARG…; }`, its hello in
  `FV_HELLO`; rc 1 and `FV_RC` when it ends first), `fv_send FIELD…` (one
  escaped command line), `fv_batch` (ends a batch: `sync`, the lines up to its
  answer appended to `FV_EVENTS`), `fv_read` (`EV` = the next event's
  fields), `fv_split LINE`, `fv_unesc FIELD`, `fv_stop` (`quit`, the rest of
  the events, the status in `FV_RC`). `FVSERVE` names the command (default
  `fvserve` on `PATH`), `FVSERVE_BASH` the bash that runs it.
* **`examples/fvclient.py`** (python 3.8+, the standard library):
  `FvClient(args=(), bash=None, fvserve=None, env=None, timeout=60)` starts
  the server and reads its hello (`hello`, `size`); `send(*fields)`,
  `send_raw(bytes)`, `wait(kind=None, timeout=10)` → `(event, the events
  before it)` (`kind` a name, a tuple or `None`; `TimeoutError` keeps the
  events for the next call), `close()` → the status; a `with` block closes.
  Events are read on a thread from the first line; fields are `str`, bytes
  that are not UTF-8 come and go as surrogate escapes. `TERM` unset or empty
  becomes `xterm-256color`. **`FvNoTerminal`** when the server exits 255
  before its hello: no terminal for the UI (or a bad option). Native Windows
  python gets the terminal in Windows Terminal or conhost with its stderr
  left on the console (no `2> file`), not under mintty
  (Git-bash's window): use MSYS2's python3 there. A server killed by SIGINT
  (Ctrl+C in the terminal) ends `wait()` (and a start before the hello) with
  `KeyboardInterrupt`, not `FvError`: python's `-SIGINT` status, or 512 on
  Windows (the Cygwin-family runtime's report to a native parent). On Windows the default
  bash is Git's `usr/bin/bash.exe` (`FVSERVE_BASH` or `bash=` override).

**Rule R-FLOW** (P5_DESIGN.md §5.4, Q9): the server blocks on a full event
pipe and then stops reading, so a client that writes a long burst before it
reads hangs with it (native Windows python's pipes hold 4 KiB, the others
64 KiB). A client reads events concurrently with its writes (a thread, an
event loop: `fvclient.py`), or sends one batch, then reads up to that
batch's `sync` before the next (`fv_batch`; `fv_send` syncs by itself when
a batch passes `FV_BATCH_MAX`, 16 384 bytes). A write-only client:
`fvserve < cmds > /dev/null`. Test 011 shows the hang (a naive client, a
10 s watchdog) and both helpers passing the same burst.

## Examples

`examples/form.sh` (on `fvclient.sh`) and `examples/form.py` (on
`fvclient.py`) build the same "new user" form (P5_DESIGN.md §10.2, Q8):
a name, a password (`input … password`), a role (`radio`: User / Admin /
Guest), a check box ("Send a welcome mail"), OK (`default`) / Cancel.

```
bash examples/form.sh            python3 examples/form.py
  → user=bob role=admin mail=yes password=6 chars     (status 0)
  → cancelled                                         (Cancel / Esc: status 1)
```

* The form runs by `exec`; the client checks the answer itself: OK with an
  empty name shows a `dlg` message box, then `focus name` and `exec` again
  (the dialog stays alive after its `result`); at the end it is `close`d.
  The password itself is never printed, only its length.
* The server's failure: a line on stderr and its status (255: no terminal
  for the UI, or a bad option; 2 when there is no status above 1 to give;
  python: 255 for `FvNoTerminal`, else 2).
* Extra arguments go to `fvserve` (`--fv-headless`, `--fv-size WxH`);
  `FVSERVE` / `FVSERVE_BASH` as for the helpers (default kbool's
  `bin/fvserve` next to the example).
* **Where `form.py` gets a terminal**: Linux, macOS, MSYS2's or Cygwin's
  python3 on their own terminals; native Windows python in Windows Terminal
  or conhost with stderr left on the console (no `2> file`), not under
  mintty (Git-bash's window): use MSYS2's python3 there. Elsewhere
  `FvNoTerminal` says so (owner check L1, §3.2). Ctrl+C ends it with 130
  (`KeyboardInterrupt`, also when only the server got the SIGINT).
* **The test hook** (a real form needs none): `FVFORM_SCRIPT` names a file
  of command lines as on the wire (TAB between fields), one block per
  `exec` / `dlg`, blocks split by an empty line; each block is sent right
  after its `exec` / `dlg` — the keys a user would type, for
  `--fv-headless` runs (test 013):

  ```
  press⇥kbEnter                 (exec 1: OK with the name empty)

  press⇥kbEnter                 (the message box)

  type⇥bob                      (exec 2)
  press⇥kbTab
  type⇥s3cret
  press⇥kbTab⇥kbDown⇥kbTab
  type⇥␣                        (␣ a blank: the check box on)
  press⇥kbEnter
  ```

  → `user=bob role=admin mail=yes password=6 chars`.

## Cost

P5_DESIGN.md §9. **Counts** (test 012, fixed): no kklass dispatch per
idle wake (the hook is in fv.views' elision table), none added per key,
none per `sync` / `hello`, at most 1 per `exec` (measured 0); no fork per
command, key or wake; one frame per drained batch (25 drawing commands: at
most a few frames, 27 without the hold). Idle on a terminal: about 20 wakes
a second while active (0.05 s), 4 when quiet (0.25 s); without a key source
a blocking read, no wake.

**Times**: the `fvserve` bench suite (`tools/bench`, its README "The
fvserve suite"; headless, the server as a coprocess). The targets are for
CI Linux (the Windows runtimes as ratios to the stand-in, D20), fixed from
the bench run of stage 5c-3 (2026-12-09, kbool f688f6f, ROUNDS 5): the CI
Linux column is the range of the seven Linux rows' medians (ubuntu host,
ubuntu 22.04, debian 13, fedora 44, alpine bash 5.1 / 5.2 / 5.3).

| row | what | target | CI Linux | macOS / Windows (Git-bash, MSYS2, Cygwin) |
|---|---|---|---|---|
| `srv.start.hello` | launch → `hello`, through the load image | ≤ 0.3 s | 100–244 ms | 198 / 180, 297, 316 ms |
| `srv.cmd.frame.active` | `set` of a text + `sync` → its reply, the key input open, the server active (½ the 0.05 s poll + the work) | median ≤ 50 ms (proposed 40: four Linux rows had 42–46) | 30–46 ms | 66 / 34, 34, 48 ms |
| `srv.cmd.frame.quiet` | the same after 3 s of quiet (the 0.25 s poll) | median ≤ 160 ms (the max logged) | 100–150 ms | 141 / 123, 93, 155 ms |
| `srv.key.event` | a key into the key pipe → its `key` line | ≤ 2× `80x24.standin.down` | 0.46–0.54× (1.6–3.6 ms) | 0.90× / 1.85×, 1.87×, 1.95× |
| `srv.batch.1000` | 1000 `set` + `sync` in one write, per command | ≤ 0.6× `80x24.standin.down` | 0.44–0.48× (1.4–3.1 ms) | 0.60× / 0.56×, 0.65×, 0.57× |
| `srv.cmd.nop` | 1000 `sync` in one write, per command (the parse + dispatch floor) | logged | 0.09–0.11× (0.28–0.67 ms) | 0.14× / 0.17×, 0.22×, 0.17× |
| `srv.idle.cpu` | the server's CPU per 10 s of quiet, the key input open | ≤ 120 ms (1.2 % of a core; proposed 150) | 40–80 ms | 69 / 15 (a 15.6 ms tick: 0–250), 79, 126 ms |
| `srv.python.sync` | `fvclient.py`: `sync` → its reply (rows with a python 3.8+) | logged | 0.58 ms (ubuntu host; the containers have none) | 1.00 / 1.37 ms (Git-bash's native python; MSYS2, Cygwin: none on CI) |

The latency rows are wall time, dominated by the poll interval and the
runner's timer: absolute targets (the tests' limits are ×2–3 of them);
the work rows are ratios to fv.views' list stand-in of the same run, as
for P3 and P4. The Windows key latency is the runtimes' pipe and timer
tick (about 1.9× the stand-in on all three), not the server's work.

## Tests

`tests/001_Contract.sh` (the kcl contract, fork-free, the safety scan, the
elision registration, a session under `set -eu` and `PATH=''`, the sourced
face under a readonly `LC_ALL`, the split read's readonly branch),
`tests/002_Wire.sh` (the wire, the cap, the injection and number corpora,
the bash and python clients of the design as round trips),
`tests/003_Build.sh` (every building command → `dump` against the
expected rows, coordinates, centring, `show`'s focus, values, close, bad
args, ids, kinds, every range bound, texts that look like code),
`tests/004_Events.sh` (key, command, click, changed, closed from
`press` / `type` / `click`, the scripted terminal and a key file; one
`changed` per burst, a focus move inside a burst, a slow typist; the
ordering rules; the marks per loop depth, none in a foreign loop; the
injected input's checks),
`tests/005_Modal.sh` (exec, close of a modal, the modal rules, quit /
stdin's end inside nested execs, the critic's probes as golden outputs,
an exec's frames; the foreign-loop rule with a menu box, a drag by keys,
mouse tracking with a held button and a handler's modal),
`tests/014_Dlg.sh` (`dlg`: each fv.dlg widget driven by `press` /
`type`, the `answer` fields, the refusals, ARGV as data, the foreign
loop, a `dlg` while a `dlg` runs, quit / stdin's end, a `dlg` inside an
`exec`; the design's row 005b: the runner takes `NNN_*.sh` only),
`tests/015_CallerLocale.sh` (L-2: the sourced face under every caller
kind of a locale bash cannot restore — a rejected `LC_ALL` over a UTF-8
`LANG` or a C shell, plain and exported, a rejected `LANG` in a UTF-8 /
C shell, `set -u`, readonly C — and the plain ones: the events of a
plain UTF-8 caller in the native and the split read, no message, the
caller's probe kept),
`tests/008_Menus.sh` (`status` / `menubar`: the rows, the desktop's
bounds, windows keeping theirs, keys / clicks / menu items → `command`,
cmQuit, Alt+F3, replace / remove, the checks, a menu box open →
`blocked`),
`tests/007_Loop.sh` (the loop: ordering, quiescence, quit / stdin's end,
the server's loop depths, a blocked line over many wakes, partial lines, a
flood, the adaptive timeout), `tests/012_Budget.sh`
(dispatches per idle wake, per command and per exec, wakes per second,
fork-free, frames per drained batch),
`tests/009_Guards.sh` (`bin/fvserve`: the guards before the load,
`--help` / `--version`, `--in` / `--out` as files, fds and FIFOs, a
headless session through the command, the net, the 3.2-safe prologue),
`tests/006_Lifetime.sh` (the ends through the command: stdin's end, quit
with stdin held open, quit in nested execs, a hello mismatch, stdout
closed and a broken pipe → 3; the signals headless; a signal during a
blocked write; one bye, none without a hello; a failed write inside
nested execs and after a dlg; the terminal's key EOF; `resize`; the
settle of a resize; `--fv-ctrl-c`; on a pty: the stderr buffer, the net
and SIGTERM with the buffer replayed, Ctrl+C both ways, a bash caller's
INT trap back after key mode), `tests/010_Pty.sh` (on a pty: a coprocess
client, keys typed, events read, the client SIGKILLed → the server gone
and the terminal restored, no process left; the same four rows through
fvclient.py where a python 3.8+ runs that is not a native Windows one —
MSYS2's python3 runs them —, else SKIP: ENV), `tests/011_Python.sh` (the
clients of "Clients": fvclient.py where a python 3.8+ runs — round trips,
invalid UTF-8, bad escapes, `TERM`, `FvNoTerminal`, `wait()`, the R-FLOW
deadlock of a naive client and the threaded client passing it; else SKIP:
ENV —, and fvclient.sh on every row), `tests/013_Example.sh` ("Examples":
form.sh and form.py headless through `FVFORM_SCRIPT` — an empty name, the
message box, the name typed, OK: the exact line, status 0; Cancel and Esc:
`cancelled`, status 1; the role, check box and password length in the
line; no terminal: 255; the bash and python outputs identical; the python
rows SKIP: ENV without a python 3.8+), `tests/016_LazyImage.sh` (lazy
classes, `KBOOL_IMAGE_LAZY=on`: each image written once, every start a hit;
hello, a `dlg` of every widget kind and the builder's dialog, window and
menu bar give the same status, event lines, stderr and frames from the v2
image as from the v1 image, the plain load as the reference for two; the
eager hints — exactly the seven classes hello needs loaded at the start,
TDlgApp, TDialog, TFrame and TWindow lazy (fv.dlg's `--own` hint holds only
in fv.dlg's own image) —; the sourced face under `set -e`, `set -u` and a readonly
`LC_ALL=C`; last, the negative control: TDialog's lazy text damaged, the dlg
msgbox answers 255 and stderr names the image; fv.dlg's `tests/lazyimg_lib.sh`).
The pty rows need util-linux script(1) (MSYS2, Cygwin, Linux; SKIP
elsewhere); `FVSV_PTY_DIR` keeps the pty cases' folders for a look.
