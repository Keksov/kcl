# fv P5 Stage 0: the protocol utility (face B)

> **Status (2026-12-05): design, revision 2 — after the critic, for the owner's answers.** Owner
> questions: §12 (Q1–Q9; Q9 is new, Q4 and Q8 changed). Decisions taken without a question: §0.2.
> Probes and the prototype: Appendix A (the scratch folder `p5/proto/`, revision 2 in `p5/proto/r2/`).
> The line format is the owner's decision D42 (2026-12-05); this design gives its exact grammar (§1)
> and one correction found by a probe (F-P5-1, Q2).

## R. Revision 2: what changed, per finding

The critic's report (H1–H4, M1–M6, LOW) against revision 1. Every finding is accepted; the
prototype was fixed and the critic's own probe files re-run against it (Appendix A.2).

| finding | what was wrong in rev 1 | what rev 2 does | where |
|---|---|---|---|
| **H1** numbers | `^-?[0-9]{1,6}$` then `$(( 10#$x ))` fails for every negative (`10#-5` is an error on bash 5.2 / 5.3); an arithmetic error **drops the whole top-level command** (the critic's `abort.sh`: the rest of the line skipped, no `bye`); W = 0 / H = 0 reach fv's divisions | **the sign split** `$(( ${x%%[0-9]*}10#${x#-} ))` after the pattern, then **a range per field** (table in §6.3: W ≥ 4, H ≥ 3, control W ≥ 1, MAXLEN 1–65535, X / Y 0–998, FLAGS 0–15); every check runs before the first object of the command is made; `cm…` / `kb…` names by pattern; `type` refuses control characters. **Defence in depth**: `bin/fvserve`'s next top-level line after `fv.serve.main` is a safety net that restores the terminal, writes `bye error` and exits 70 when main did not finish. Prototype: `num.cmds` (Appendix A.2), no file created, every field refused with its name | P5-7, P5-16, §6.3, test 002 / 006 |
| **H2** marks, quit | the "pending" marks were keyed on `__FV_VW_EH`, a per-event hold count (0 in both loops when `exec` runs from the hook): `key kbF5` twice; after `quit` the queued lines still ran, `result d1 cmQuit`, the server hung (no `bye`) | marks **per server loop depth** (one slot per entry of the server's exec stack, cleared at `exec`'s entry and exit; none in a foreign loop); `quit` and stdin's end **drop the queue and answer the event source's rc 1 for every later read** — fv.views' end-of-input latch `__FV_VW_EOF`: every loop ends, the inner first, each `exec` writes its `result … cmCancel`, then `bye`; nothing is read after `quit`. Re-run: `dup.cmds` one `key kbF5`; `q.cmds` `result d1 cmCancel`, `bye`; `q2.cmds` `bye` only | P5-6, P5-8, P5-11, §4.2, §6.1, A.2 |
| **H3** foreign loops | the hook is the event source of **every** loop (menu boxes, dragView, mouse tracking, fv.dlg.run's modal), so client commands ran inside them (`close` of the window being dragged, a `dlg` inside a `dlg`, `menubar` while a menu is open); dragView's arrow keys left marks → spurious `key` lines | **commands run only when the innermost loop is the server's** (the application's or a view the server `exec`'d). Elsewhere every line is read into the queue, only a FIFO prefix of **read-only / key commands** runs (`press type click get getall dump sync hello quit`); the first other command waits for the loop to end (`blocked SEQ VERB LOOP` once); a `quit` later in the queue is honoured at once; no marks there. **How the server knows** (§4.5): the first frame above the event-source chain in `FUNCNAME` is the loop; it is the server's when it is `fv.views._groupExecute` and the number of `_groupExecute` frames equals the server's exec stack. Prototyped: `menu.cmds` (F10, a submenu, `sync` / `get` inside, `set` after → `command cmOne`), `drag2.cmds` (Ctrl+F5 resize), `blocked.cmds` | P5-15, §4.5, test 005 |
| **H4** pipes | "~12–16 KB on the Windows runtimes" was a slow-writer artefact; the deadlock of two full pipes was not discussed | re-measured: **64 KiB** for bash pipes on Git-bash and Cygwin and for MSYS2 python3 ↔ MSYS2 bash; **4 096 bytes** both ways for native Windows python `subprocess.PIPE` ↔ Git-bash (Linux: 64 KiB, pipe(7), not re-measured). The deadlock reproduced: a client that writes 2 000 `get` lines before reading hangs both sides after 4.6 KB (native) / 66 KB (MSYS2, 20 000 lines); the same burst through `fvclient.py` (a reader thread) answers in 0.94 s / 18.5 s. **Protocol rule R-FLOW** (§5.4): read events concurrently (a thread, an event loop) or read up to the `sync` of each batch before the next; test 011 has a deadlock case with a timeout. New owner question **Q9** (block / spool with a cap / an overflow event) | P5-12, §5.4, Q9, test 011, A.2 |
| **M1** line cap | the cap was not enforced (each timed read restarted at 65 536; a client without LF grew memory without limit); a partial read did not set `more` | `read -n $(( CAP + 1 - ${#PART} ))`: PART never exceeds the cap; a line over it is discarded up to its LF and answered `error SEQ line-too-long`; the cap counts **characters** (bash's `-n` in a UTF-8 locale; ≤ 256 KiB of bytes), documented; a partial read sets `more`; the blocking headless read has the same cap. Prototype: `cap.cmds` (a 70 000-character line refused, the next lines served; `FVS_CAP=100` for the edge cases), `part_probe.sh` | §1.1, §4.2, 007 |
| **M2** fv.dlg FIFO | "harmless today" was wrong: `fvdlg --gauge … < fifo` was refused | **fixed in P4 (kcl fv.dlg, 2026-12-05)**; §10.4 keeps fv.keyboard's half of F-P5-3 | §10.4 |
| **M3** modal + show | `show` / `focus` during a modal raised a window over the modal (`select` → `putInFrontOf`) | during a server modal `show` inserts the window **behind every window, not selected** (shown, focused by a `show` after the modal); `focus` accepts only a control of the running modal (`error … not-in-modal`); `exec` of a view already modal → `already-modal`; `show` of a modal view → `modal`; `close` of a modal that is not the top → `not-top-modal`. Prototype: `nest.cmds` | §2.1, §6.2 |
| **M4** python + tty | python was tried headless only | **probed on script(1) ptys**: MSYS2 python3 → MSYS2 bash: `/dev/tty` works, the non-headless prototype draws (100×30), `sync` / `bye`, `stty -g` equal. **Native Windows python → MSYS2 or Cygwin bash on a pty: no controlling terminal** (`/dev/tty`: "No such device or address"; opening the pty by name works but `stty` raw mode is refused) → the server exits 255 "no terminal" before `hello`. A Windows **console** (Windows Terminal, conhost) cannot be probed without a live terminal: item **L1** of an early owner check (before 5c, §10.3). Q8 says what happens if L1 fails | §3.2, §10.3, Q8, A.2 |
| **M5** stages | 5a ~500 lines over five concerns, 5b ~350 over five, 5c undercounted | re-cut into **12 stages of ≤ ~250 lines and one concern each** (5a-1 … 5c-3) + the early owner check L1 + the final live check | §10.3 |
| **M6** Q4's cost | "the prototype already runs" the re-entrant queue — H2 / H3 showed it broken | Q4's cost restated: the server's exec stack, marks per loop, the end-of-input unwinding and the foreign-loop rule (~120 lines in 5b-1, a critic), now prototyped and re-run | Q4 |
| LOW `unset` | `unset "A[$k]"` expands `$k` again (`unset_inj.sh` ran it) | §6.3 requires `unset -v 'A[$k]'`; the prototype uses it everywhere | §6.3 |
| LOW §1.5 / §1.4 | "never fatal" vs the `version` error that exits 2; a garbled sentence | §1.5 splits command errors (never fatal) from session errors (`error 0 …`, `bye error`, exit 2); §1.4 rewritten | §1.4, §1.5 |
| LOW `close` | a modal's `close`: destroyed or only ended? | **ended, then destroyed**: `result ID cmCancel`, then `closed ID`; an `exec` that ends by itself leaves the view alive (the example's "`exec` again" works); prototype `close.cmds` | §2.1 |
| LOW `srv.idle.cpu` | the 100 ms limit equalled the VM estimate | target ≤ 150 ms per 10 s on CI Linux (the VM estimate ~100 ms at 0.2 s, ~80 ms at 0.25 s), logged first, fixed from CI in 5c-3 | §9.2 |
| LOW printf | "one `printf` per line = one write" is untrue past stdio's buffer | dropped: one `printf` per line, the server the only writer, so lines never interleave; a long line may take several writes | P5-5, §5.3 |
| LOW python | `decode()` strict (the server passes invalid UTF-8); a lone trailing `\` raised `StopIteration` | §1.7: `errors='surrogateescape'`; the unescape raises `ValueError` for every bad escape, a lone trailing backslash included; the reader runs on a thread | §1.7 |
| LOW CR | a CR at the end of the last field is dropped silently; no escape for CR | documented in §1.1: a field cannot end in CR on the wire (a CR inside a field passes; a value that must end in CR is not representable in v1) | §1.1 |

Also new in rev 2, found while fixing: a command after a `close` of the running modal ran inside the
ending loop (its reply came before `result`) — the queue now stops after a command that ended the
server's top modal and the hook returns at once, so `result` / `closed` precede the next reply
(`close.cmds`); `exec` focuses the dialog's first control as `show` does (rev 1's `t2.cmds` typed into
nothing); `get` of a static text answers its text.

Inputs:
* PLAN.md (D1, D4, D13 / D13a, D20, D40, D41, D42; §3 the `fv.serve` row; §4 P5) and
  fv_ledger.json (P4 stages 4a-1 … 4e);
* P4_DESIGN.md (the structure followed here; P4-5 / P4-6 / P4-12, §11 the image) and the fv.dlg
  README ("Cost", the gauge's stdin poll), `bin/fvdlg`;
* the code: `fv.drivers.getEvent`, `fv.app._progGetEvent` / `_progIdle`, `fv.views._groupExecute`
  / `execView`, `fv.dialogs._btnPress` / `_dlgEvent` / `_post`, `fv.dlg._appGetEvent` / `_gPoll`
  (the 4d gauge: the same "stdin while the UI runs" problem, solved and reviewed), fv.video's reader
  and watchdog (D13a), fv.keyboard's `_ready` / `_getc`.

To check the numbers I built a **scratch prototype** `p5/proto/fvserve.sh` (~440 lines in rev 2):
a long-running server on the real kcl units (loaded through `kk.image --background fv.dlg`) that
reads D42 lines on stdin and writes events on stdout — `dialog`, `text`, `input`, `button`, `show`,
`exec` (modal, nested), `set`, `get`, `focus`, `close`, `press`, `type`, `sync`, `quit`; events
`hello`, `key`, `command`, `changed`, `result`, `closed`, `value`, `blocked`, `error`, `sync`, `bye`.
It runs on a real terminal and headless; `FVS_STATUS=1` / `FVS_MENU=1` give it the default status
line and a one-item menu for the foreign-loop probes. Drivers: a bash coprocess client
(`lat_probe.sh`), a script(1) pty client (`pty_probe.sh`), python clients (`client.py`, the threaded
`fvclient.py` with `deadlock_probe.py`, `tty_client.py` on a pty), the splitter probe
(`split_probe.sh`), and command files (the critic's `dup` / `q` / `q2` / `drag`, rev 2's `num`,
`cap`, `menu`, `drag2`, `blocked`, `nest`, `close`).

**How to read the times.** Laptop, **on battery** (the owner's rule: laptop timings are rough),
Git-bash 5.3.15, MSYS2 5.3.9, Cygwin 5.2.21; Linux = the lab VM kb-debian (Debian 13, bash 5.2.37,
VirtualBox — about 2× slower than a host, PLAN §2.1). Medians (min–max) of 20–30 samples unless
marked. The **real numbers come from CI** (§9 lists the bench rows that settle them); the design
uses the splits and the ratios.

---

## 0. Summary

### 0.1 What the probes say (details §4, §5, Appendix A)

1. **The loop with two inputs works with the existing pattern** — the 4d gauge's stdin poll,
   moved into one hook: the application's `GetEvent` override. Before each event read it (a) turns
   what the previous dispatch left unhandled into event lines, (b) emits coalesced value changes,
   (c) reads the command lines that wait on stdin (`read -t 0`, then timed reads, a 20 ms budget)
   and runs them, then (d) reads the next terminal event with the usual timeout. No busy wait: the
   wait stays the keyboard's timed read. Measured (prototype, keys through a pipe as on the
   Cygwin-family runtimes):

   | | Git-bash laptop | Linux VM |
   |---|---|---|
   | command → frame (`set` + `sync` round trip), poll 0.05 s | **16–34 ms** median (max ~63) | 37–46 ms |
   | the same, poll 0.2 s | 140–190 ms | 219 ms |
   | key → event line (an unhandled F5) | **14–17 ms** (the Windows timer tick) | **5–6 ms** |
   | typed key → `changed` line | 16–19 ms | 7–8.5 ms |
   | idle CPU, poll 0.05 s | 375 ms per 8 s (**~4.7 %** of a core) | 150–270 ms per 8 s (2–3 %) |
   | idle CPU, poll 0.2 s | 47 ms per 8 s (**~0.6 %**) | 81 ms per 8 s (1 %) |
   | a bare bash loop of the same timed reads, 0.05 s | 30 ms per 8 s | 17 ms per 8 s |

   So the idle cost is fv's per-wake work (TProgram's path 0.39 ms, the prototype's kklass
   override +0.84 ms per wake), not the wait. Hence P5-3: an **adaptive poll** (0.05 s while the
   client is active, 0.25 s after 2 s of quiet) and the override registered in the elision table.
2. **On a real pty (script(1): MSYS2, Cygwin, Linux VM) the process model holds**: the client runs
   the server as a coprocess, the protocol on pipes, the UI on `/dev/tty`. Key → event line: MSYS2
   **6.6–13.9 ms** (median ~9), Cygwin 8.2–15.5 ms (~12.5), Linux VM 5.2–10.7 ms (~8); rc 0, `stty
   -g` equal before / after, one `?1049h` / `?1049l`. **The client killed with SIGKILL**: the server
   sees stdin's end, restores the terminal and exits — MSYS2 301–357 ms, Cygwin 552 ms, Linux VM
   163 ms; restored, no survivor.
3. **Both clients are small.** Python 3.13 (native Windows → Git-bash `bash.exe`, and Linux):
   ~90 lines with the reader thread R-FLOW needs (`fvclient.py`), binary and text pipes (Windows
   text mode writes CR LF: the server drops the CR); `sync` round trip **0.7 ms** Windows / 1.1 ms
   Linux VM headless; 2 000 `get` replies in 0.94 s. Bash: ~15 lines (§1.6) plus the batch rule.
4. **Finding F-P5-1 (D42's reader sentence):** `IFS=$'\t' read -r -a` **collapses empty fields and
   drops a leading one** — TAB is IFS white space in bash: the line `set⇥w1⇥⇥x⇥` reads as 3 fields
   (`set w1 x`), not 5. Every bash version, every runtime (the bash manual's rule). Q2 offers the fix
   (recommended: the empty string is written `\-`, so the one-liner stays exact).
5. **Finding F-P5-2 (injection through arithmetic):** the prototype took `W` of `dialog` into
   `$(( (FV_SCREEN_W - w) / 2 ))`; the field `a[$(touch PWNED)]` **ran `touch`** (reproduced). Text
   fields are safe by construction (never evaluated, fv.video stores a control character as `?`),
   but every numeric field must be checked by pattern, converted with the sign split and checked
   against its range before any arithmetic (P5-7, test 002) — and an arithmetic *error* is fatal in
   its own way: bash drops the rest of the top-level command (H1), hence the net of P5-16.
6. **Finding F-P5-3 (FIFOs on the Windows runtimes):** `[[ -e /dev/fd/N ]]` is **false for an fd
   open on a named FIFO** on Git-bash, MSYS2 and Cygwin (a dup of the same fd works). fv.keyboard's
   `_ready` uses that test, so a FIFO given as `FV_KEY_FD` is refused there. P5's named-pipe mode
   checks fds by a dup (P5-2); fv.keyboard's test is noted for its owner (§10.4).
7. **Ordering needs three rules** (prototype bugs and the critic showed them): a command runs only
   while the UI is **quiescent** — no injected key queued and no FV event pending (`PutEvent`) — so
   everything a command causes (a `press kbEnter` → `cmDefault` → the default button → `cmOK`) is
   written before the next command's replies (P5-5); a command runs only when the **innermost loop
   is the server's** (P5-15: not inside a menu box, dragView, mouse tracking or fv.dlg's modal); and
   `quit` / stdin's end **unwind through fv.views' end-of-input latch** (P5-11: every loop ends, the
   inner first, each `exec` writes its `result`, then `bye`, nothing read after `quit`).
8. **Pipes are 64 KiB, except native Windows python's 4 KiB** (re-measured, H4): a client that writes
   a burst without reading deadlocks with the server once both pipes are full — reproduced with
   2 000 `get` lines from native python (both hang after 4.6 KB written); a reader thread removes it
   (0.94 s for the same burst). Protocol rule R-FLOW and Q9 (§5.4).
9. **Python and the terminal** (M4, script(1) ptys): MSYS2's python3 → MSYS2 bash works like a bash
   coprocess (the UI on `/dev/tty`); **native Windows python → MSYS2 / Cygwin bash on a pty gets no
   controlling terminal** (the server exits 255 "no terminal" before `hello`). A Windows console
   needs the owner's check L1 (§10.3).
10. **Costs per command** (Git-bash laptop, in-process): parse + dispatch ~0.2 ms; `set` a static
   text 1.3 ms, an input line 1.9 ms (the draw); a batch of 1000 `set` commands **2.3–2.8 s**
   (~2.5 ms each; holding the screen update over a batch saves ~10 %). Launch → `hello` headless
   through the load image **218–236 ms** (5 runs).

### 0.2 Decisions (proposed in this design; questions are §12)

| # | Decision | Why |
|---|---|---|
| P5-1 | **One new unit `fv.serve`** (PLAN §3's row; the name per Q1) with the server: the wire, the command table, the id table, the event hook, `TServeApp : TApplication`; **the command `bin/fvserve`** next to `bin/fvdlg` (same prologue and guards). | One folder on `PATH` (P4-1's reason). |
| P5-2 | **The protocol on stdin / stdout, the UI on `FV_TTY`** (fv.video's default `/dev/tty`). **stdin or stdout a terminal → refused** (255, one line, before the load). `--in PATH|&N` / `--out PATH|&N` for a named-pipe mode or given fds; fds checked by a dup, never `-e /dev/fd/N` (F-P5-3). | §3. A terminal stdin would be read by both the protocol and the UI, and a timed read of a console tty is the ConPTY hang (D13a). |
| P5-3 | **The event loop: option A, the command poll in the `GetEvent` hook** (+ the same poll from `Idle`), **adaptive**: the read timeout 0.05 s while there was input (a command or a key) in the last 2 s, 0.25 s after that, 0 while commands are queued or the last poll stopped on its budget; `--fv-idle ACTIVE,QUIET` overrides. The hook's body registered in `__FV_VW_IMPL` (no kklass dispatch per wake), TProgram's body called directly. Option B (one merged, record-framed pipe) is documented and left for later (§4.3). | §4: the gauge's reviewed pattern (D40); idle ~0.6 % (Git-bash) / ~1 % (VM) when quiet; an active exchange stays at ~16–35 ms per command. |
| P5-4 | **The wire grammar of §1**: one line = fields joined by TAB, LF-terminated; `\t` `\n` `\\` inside a field (and `\-` = the empty string, Q2); any other backslash pair → `error … bad-escape`; a trailing CR dropped; a line over 65 536 characters refused (the cap enforced across partial reads, M1); NUL dropped (bash cannot hold it); readers ignore unknown events and extra trailing fields. | D42 made exact; Windows text-mode clients write CR LF. |
| P5-5 | **Ordering**: events in the order they happen, one `printf` per line, the server the only writer (lines never interleave; a long line may take several writes); a command runs only while the UI is quiescent (no injected key, no pending FV event) and the innermost loop is the server's (P5-15); after a command that ended the server's top modal (`close`) the queue stops until that loop has ended, so `result` / `closed` come first; `changed` of a window before that window's `command` / `result` / `closed` of the same dispatch; **`sync T`** answers after every event caused by the earlier commands and after the frame is on the terminal. | §5.3; the prototype's ordering bugs (rev 1 and rev 2). |
| P5-6 | **Events from the hook, zero dispatches**: what the previous dispatch **of the same server loop** left unhandled — an `evCommand` (a button, a menu item, a status key) → `command`, an `evKeyDown` → `key`, an `evMouseDown` → `click` — read from `FV_EV_*` at that loop's next `GetEvent` (FV's EventError point). The marks are **one slot per server loop depth** (the application = 1, each `exec` one more), cleared at `exec`'s entry and exit; a foreign loop sets none (H2, H3). Value changes coalesced per burst (Q7). | FV semantics, no per-key dispatch (P3's budgets kept). Rev 1 keyed the marks on `__FV_VW_EH`, a per-event hold count: duplicates. |
| P5-7 | **Ids are the client's names** (`[A-Za-z_][A-Za-z0-9_.-]{0,63}`), kept in a table id → instance name (`__fvs_N`); no client text ever becomes a variable name, a pattern, an `eval`, a `printf` format or an arithmetic operand; **every number**: the pattern `^-?[0-9]{1,6}$`, the **sign split** `$(( ${x%%[0-9]*}10#${x#-} ))`, then **its field's range** (§6.3), all before the command makes anything; key names `kb[A-Za-z0-9]{1,24}`, command names `cm[A-Za-z0-9_]{1,40}`; `type` refuses control characters; associative entries removed with `unset -v 'A[$k]'`. | F-P5-2, H1; §6.3. |
| P5-8 | **Modal = FV's stack, owned by the server**: `exec ID` pushes ID on the server's exec stack and runs `execView` inside the command (the queue is global and re-entrant: the inner loop's hook keeps reading); the first control is focused as `show` does; an `exec` that ends leaves the view alive (`exec` again works). `close` of the top modal ends it (`result ID cmCancel`) and then destroys it (`closed ID`); `close` of a lower modal → `error … not-top-modal`; `exec` of a view already modal → `already-modal`; 32 levels at most. During a server modal: `set` / `get` / `items` … on any view stay allowed (they redraw underneath), `show` inserts behind every window without selecting, `focus` only inside the running modal (M3). | Prototype rev 2: `dup`, `q`, `q2`, `nest`, `close`, `t2` (Appendix A.2). |
| P5-9 | **One-command dialogs reuse fv.dlg**: `dlg ID ARGV…` runs `fv.dlg.run ARGV…` in the server's application (fv.dlg's host mode) and answers `answer ID RC TEXT TAG…` — msgbox, yes/no, input, password, menu, checklist, radiolist, textbox for free; the gauge is refused there (4d's host-mode rule). | The whole P4 parser and its golden table, unchanged. |
| P5-10 | **Headless for tests**: `--fv-headless --fv-size WxH --fv-out FILE` as fvdlg; keys come from the protocol (`press KEY…`, `type TEXT`, `click X Y [BUTTONS] [double]`) — deterministic, in order with the commands; `--fv-keys FILE` also accepted (timing against commands undefined); `dump` writes the screen as `row N TEXT` lines. Without a key source the wait moves to stdin (a blocking read: 0.7 ms `sync` round trips). | §8; the prototype's test files. |
| P5-11 | **Lifetime**: `quit`, and stdin's end once nothing queued can run, **drop the queue** and make the hook answer **rc 1 (the end of input) for every later read**, through fv.views' latch `__FV_VW_EOF`: every loop ends, the inner first (menus close with no command, dragView ends, each `exec` writes `result ID cmCancel`), then the application's loop, every window closed (no `closed` lines), the terminal restored, `bye quit` / `bye eof`, exit 0; **nothing is read after `quit`**. SIGPIPE ignored, a failed write = the client is gone → restore, exit 3; INT / TERM / HUP as fv.video (130 / 143 / 129). The server's own stderr buffered and replayed while the UI runs, only when it is the terminal (P4-6's code). | §6; H2's probes. |
| P5-12 | **Flow control: blocking writes, no drops** (Q9 (a)). Pipes hold **64 KiB** (Git-bash, MSYS2, Cygwin, Linux) but **4 KiB** between native Windows python and bash: a client that writes while not reading can deadlock with the server (both writes blocked). **Rule R-FLOW** for clients: read events concurrently (a thread, an event loop), or read up to the `sync` of each batch before sending the next; `fvclient.py` reads on a thread, `fvclient.sh` sends in batches; test 011 has a deadlock case with a timeout. A write-only client sends stdout to `/dev/null`. | A dropped event would be a silent bug; bash cannot write without blocking; a spool needs a process per session (Q9). |
| P5-13 | **Start-up**: `bin/fvserve` = fvdlg's bash-3.2-safe prologue, the root from its path, `--help` / `--version` without a load, the guards of P5-2 before the load, then `kk.image --background fv.serve`, `fv.serve.main "$@"`. | D35 / D41: the first frame through the image ≤ 0.3 s on CI Linux. |
| P5-14 | **No client-side drawing in v1**: the client builds views from the P3 classes and sets their values; a draw never waits for the client (a round trip per `Draw` would make every repaint client-bound and deadlock a client that blocks). A canvas command is Q3 (c), after v1. | §2.4. |
| P5-15 | **Commands run only in the server's own loops** (H3): the hook runs a queued command only when the innermost loop reading events is the application's or one the server `exec`'d. Inside a foreign loop (a menu box, dragView, mouse tracking, `dlg`'s modal, a modal a handler runs) it still reads every line into the queue but runs only a FIFO prefix of **`press type click get getall dump sync hello quit`** (keys, reads, the barrier, the end — they change no view); the first other command waits for that loop to end, announced once as `blocked SEQ VERB LOOP` (LOOP `menu` / `drag` / `modal` / `mouse`); a `quit` anywhere in the queue is honoured at once (the lines before it dropped, as after any `quit`); stdin's end with a blocked head quits. How the loop is known: §4.5. | Not an owner question: the whitelist follows from "a foreign loop owns its views"; the keys are needed to drive it (open a menu with `press kbF10`, choose with `press kbEnter`). |
| P5-16 | **The arithmetic net** (H1): an arithmetic error anywhere in fv drops the rest of the top-level command, which would leave `fv.serve.main` half way with the terminal raw. `bin/fvserve` runs `fv.serve.main "$@"` as one top-level line and `fv.serve._net` as the next: when main did not reach its end (a flag), the net restores the terminal (fv.video's exit path), writes `bye error`, exits 70. Test 006 forces an error through a test hook and checks `stty -g` and the exit code on a pty. | P5-7 makes the client's numbers safe; the net covers fv's own bugs. |

### 0.3 Owner questions (§12, each with examples)

Q1 the name · Q2 empty fields on the wire (F-P5-1) · Q3 the scope of the v1 command set · Q4 modal
and modeless (cost restated) · Q5 Ctrl+C · Q6 which keys become `key` events · Q7 when `changed` is
written · Q8 the examples shipped with P5 (what happens if native Windows python has no terminal) ·
**Q9 flow control (new)**.

---

## 1. The wire (D42 made exact)

### 1.1 Lines and fields

* **A line** is a sequence of fields joined by one TAB (0x09), ended by LF (0x0A). Both directions.
  A CR right before the LF is dropped (Python's text-mode pipes on Windows write CR LF: measured,
  §0.1 item 3) — so **the last field of a line cannot end in CR**: a CR inside a field passes as
  it is, a value that must end in CR is not representable in v1 (there is no `\r` escape; a client
  that needs one is a reason for protocol 2). Blank lines and lines starting with `#` are ignored
  in commands (test files carry comments).
* **A field** is any text without TAB, LF and NUL. Inside a field a backslash starts one of:

  | written | means |
  |---|---|
  | `\t` | TAB |
  | `\n` | LF |
  | `\\` | one backslash |
  | `\-` (the whole field) | the empty string (Q2 (b); with Q2 (a) not used) |

  Any other pair (`\q`, `\r`, a lone trailing `\`) → `error SEQ bad-escape …`, the command is not
  run. Strict on purpose: a writer that forgot to escape `C:\data` gets an error instead of a silent
  `\d`. **A reader unescapes only the fields that hold a backslash** (one `[[ $f == *\\* ]]` test per
  field; most fields have none).
* **Encoding**: UTF-8 expected; invalid sequences pass through and are drawn as `?` (fv.video's
  rule); NUL bytes are dropped by bash's `read` (documented: a field cannot hold NUL); other control
  characters are kept in values and drawn as `?`, and **dropped from texts that fv's widgets
  interpret** (TStaticText's `\x03` centring, `\x02`) — the server strips C0 controls except LF from
  display texts, so a client's text cannot switch formatting by accident.
* **Limits**: a command line ≤ **65 536 characters** (M1). Every read is `read -r -n $(( CAP + 1 -
  ${#PART} ))`, so the partial line kept between polls never grows past the cap; a line that
  reaches CAP + 1 characters without its LF is discarded up to its LF and answered `error SEQ
  line-too-long` (one SEQ for the whole line), the next line is served normally. bash's `-n`
  counts **characters** in a UTF-8 locale, so the cap is ≤ 256 KiB of bytes (documented; switching
  the locale per read to count bytes costs more than it saves). An id ≤ 64 characters, a number
  1–6 digits with an optional `-` and a range per field (§6.3), list items added in pieces (`items
  ID add …`, §2.1) so no single line has to hold a 10 000-row list. A field echoed in an error is
  cut to 64 characters.

### 1.2 Commands and events: the shape

```
VERB  ⇥ FIELD ⇥ FIELD …        a command (stdin)
EVENT ⇥ FIELD ⇥ FIELD …        an event  (stdout)
```

* The first field names the command / the event; the fields after it are positional (§2.1, §5.1).
* **An empty field** means the empty string for a text, and "the default" for an optional field (a
  position, a flag, a command name). Trailing fields may be omitted: an omitted field = an empty one.
* **SEQ**: every line the server reads (comments and blanks included) has a number, from 1; errors
  name it (`error⇥17⇥unknown-id⇥nope`), so a client correlates without tags.

### 1.3 Ids

The client names every window and control (`dialog⇥login⇥…`, `input⇥user⇥login⇥…`). Rules: the
pattern of P5-7; unique while the view lives (a second `dialog⇥login` → `error … id-in-use`); freed
when the view is closed. The server keeps `ID → __fvs_N` and `__fvs_N → ID`; an id is only ever an
associative-array key, never part of a name, a pattern or code. Events name views by these ids;
the empty id (`\-`) means "none" (a key typed while no server view has the focus).

### 1.4 Versioning: `hello`

* The server's **first line** is `hello⇥fvserve⇥1⇥W⇥H` (the program, protocol version 1, the screen
  size). Then it reads commands.
* A client **may** send `hello⇥V` as its first command, V = the protocol major it was written for.
  When V differs from the server's major, the server answers `error⇥1⇥version⇥server speaks 1`
  (its own major), then `bye⇥error`, and exits 2 — a session error (§1.5), not a command error.
  When V matches, it answers its `hello` line again. Without `hello⇥V` the client reads the
  server's first line and decides itself.
* **Compatible growth** keeps version 1: new commands, new events, new trailing fields. Clients
  therefore **ignore unknown events and extra trailing fields**; the server answers an unknown command
  with `error … unknown-command` (not fatal). A change of meaning of an existing field = version 2.

### 1.5 Errors

Two kinds:

* **Command errors** `error⇥SEQ⇥CODE⇥DETAIL` — the command has no effect, the server goes on with
  the next one. Codes (v1): `bad-escape`, `line-too-long`, `unknown-command`, `bad-args` (the field
  count, an item list of the wrong shape), `bad-number` (DETAIL = the field's name and value, or the
  range it missed: `W -5 not in 4..80`), `bad-key`, `bad-command`, `bad-text` (a control character in
  `type`), `bad-id`, `id-in-use`, `unknown-id`, `bad-kind` (a value that does not fit the view: `set`
  on a button), `modal` (`show` of a view that runs modal), `already-modal`, `not-top-modal`,
  `not-in-modal` (M3), `refused` (with the reason: a gauge in `dlg`, more than 32 modal levels).
* **Session errors** end the session: a `hello` version mismatch (§1.4), stdin unreadable, the
  terminal lost, the arithmetic net (P5-16) → `error⇥0⇥CODE⇥DETAIL` (SEQ 0; `version` keeps the SEQ
  of its `hello`) if stdout still works, `bye⇥error`, exit 2 / 70 (§6.1).

`blocked⇥SEQ⇥VERB⇥LOOP` (P5-15) is not an error: the command waits and runs later.

### 1.6 The bash side (proof that it is small)

```bash
coproc FV { fvserve; }                     # protocol on FV[0] / FV[1], the UI on the terminal
fv_send() {                                # fv_send FIELD... — one command line
    local f l=''
    for f; do
        f=${f//\\/\\\\}; f=${f//$'\t'/\\t}; f=${f//$'\n'/\\n}
        l+=${l:+$'\t'}${f:-'\-'}
    done
    printf '%s\n' "$l" >&"${FV[1]}"
}
fv_unesc() {                               # REPLY = the field $1 unescaped; rc 1 = a bad escape
    local s=$1 o=''
    [[ $s == '\-' ]] && { REPLY=''; return 0; }
    while [[ $s == *\\* ]]; do
        o+=${s%%\\*} s=${s#*\\}
        case ${s:0:1} in t) o+=$'\t' ;; n) o+=$'\n' ;; \\) o+='\' ;; *) return 1 ;; esac
        s=${s:1}
    done
    REPLY=$o$s
}
fv_read() {                                # EV = the next event's fields
    IFS=$'\t' read -r -a EV -u "${FV[0]}" || return
    local i
    for i in "${!EV[@]}"; do [[ ${EV[i]} == *\\* ]] && fv_unesc "${EV[i]}" && EV[i]=$REPLY; done
    return 0
}
fv_send dialog login '' '' 40 9 Login
fv_send input user login 2 1 30 64
fv_send exec login
while fv_read; do case ${EV[0]} in result) echo "user=${EV[4]-}"; break ;; esac; done
```

`IFS=$'\t' read -r -a` is exact **only because no field is empty on the wire** (Q2 (b)). The
server reads its own commands with a split that keeps empty fields anyway (a parameter-expansion
loop, 56–61 µs per 6-field line on Git-bash, 73 µs in the VM; `read -a <<<` would cost 124–146 µs
on Git-bash because of the here-string), so a client that sends a real empty field is still
understood.

**A bash client cannot read and write at once** (R-FLOW, §5.4): it sends at most one batch — a
form's commands, up to ~200 lines and well under 64 KiB of replies — and then reads up to that
batch's `sync` before it sends the next. `fvclient.sh`'s `fv_batch` does exactly that. (A reader
in a background subshell would work too, but then the events live in another process.)

### 1.7 The python side

```python
import queue, subprocess, threading
_UN = {'t': '\t', 'n': '\n', '\\': '\\'}
def esc(f):
    f = str(f)
    return '\\-' if f == '' else f.replace('\\', '\\\\').replace('\t', '\\t').replace('\n', '\\n')
def unesc(f):                                  # ValueError on every bad escape
    if f == '\\-': return ''
    out, i = [], 0
    while i < len(f):
        if f[i] != '\\': out.append(f[i]); i += 1; continue
        if i + 1 >= len(f) or f[i + 1] not in _UN:     # a lone trailing backslash too
            raise ValueError('bad escape in %r' % f)
        out.append(_UN[f[i + 1]]); i += 2
    return ''.join(out)
p = subprocess.Popen(['fvserve'], stdin=subprocess.PIPE, stdout=subprocess.PIPE, bufsize=0)
events = queue.Queue()
def reader():                                  # R-FLOW: read on a thread from the start
    for raw in p.stdout:
        line = raw.decode('utf-8', 'surrogateescape').rstrip('\n')
        events.put([unesc(x) for x in line.split('\t')])
    events.put(None)                           # the server is gone
threading.Thread(target=reader, daemon=True).start()
def send(*f): p.stdin.write(('\t'.join(map(esc, f)) + '\n').encode('utf-8', 'surrogateescape'))
```

The server passes bytes that are not UTF-8 through unchanged (fv.video draws them as `?`), so the
client decodes with `surrogateescape` and encodes back the same way: a value read and sent back
keeps its bytes. The probes' `fvclient.py` is this as a class (`send`, `wait(kind)`, `close`) —
~90 lines; on Windows the argv is `[cygpath -w "$BASH", 'C:\\…\\bin\\fvserve']`.

---

## 2. The command set (question 1; scope per Q3)

### 2.1 v1 commands (Q3 (b), recommended)

Coordinates of a control are **relative to its window's interior** (0,0 = the first cell inside the
frame; the server adds FV's frame offset). A window's X / Y empty = centred on the desktop. W / H
are sizes.

| command | fields | builds / does (reused code) | answer |
|---|---|---|---|
| `hello` | `[VERSION]` | §1.4 | (error on a mismatch) |
| `sync` | `TOKEN` | values flushed, the frame shown | `sync TOKEN` |
| `quit` | — | P5-11 | `bye quit` |
| `window` | `ID X Y W H TITLE [NUMBER]` | `TWindow` (FV's blue window; move, resize, zoom, close icon) | — |
| `dialog` | `ID X Y W H TITLE [PALETTE]` | `TDialog` (grey; PALETTE `blue` / `cyan` / `gray`, added 2026-12-10, owner) | — |
| `text` | `ID PARENT X Y W H TEXT` | `TStaticText` (`\n` = a new line; wraps) | — |
| `label` | `ID PARENT X Y W TEXT LINK` | `TLabel` (`~h~` hot key focuses LINK) | — |
| `input` | `ID PARENT X Y W MAXLEN [VALUE] [password]` | `TInputLine` (+ `PasswordChar *`) | — |
| `button` | `ID PARENT X Y W LABEL [COMMAND] [default]` | `TButton` (COMMAND default `cmOK`; `default` = `bfDefault`) | — |
| `check` | `ID PARENT X Y W H ITEM…` | `TCheckBoxes` | — |
| `radio` | `ID PARENT X Y W H ITEM…` | `TRadioButtons` | — |
| `list` | `ID PARENT X Y W H [multi]` | `TListBox` + `TScrollBar` (multi: `Marks`, D26) | — |
| `items` | `ID set\|add ITEM…` | the list's / the radio's items (`fv.dialogs.newList`, `setItems`) | — |
| `set` | `ID VALUE…` | the value (§2.2); no `changed` for it | — |
| `get` | `ID` | | `value ID VALUE…` |
| `getall` | `WIN` | every control of WIN | `values WIN ID VALUE ID VALUE …` |
| `title` | `ID TEXT` | a window's title, a button's / label's text (`setTitle`, `setLabel`) | — |
| `enable` | `ID 0\|1` | sfDisabled (a button: `setButtonState`) | — |
| `focus` | `ID` | `fv.views.select`; during a server modal only a control of the running modal (`not-in-modal`, M3) | — |
| `show` | `ID` | modeless: inserted on the desktop, selected, **its first selectable control focused** the first time (FV's `SelectNext`); `show` of a shown window brings it up. During a server modal: inserted **behind every window, not selected** (M3); a modal view → `error … modal` | — |
| `hide` | `ID` | sfVisible off | — |
| `exec` | `ID` | modal (P5-8): pushed on the server's exec stack, the first control focused the first time; the view stays alive after its `result` (`exec` again works); a view already modal → `already-modal` | `result ID COMMAND ID VALUE …` |
| `close` | `ID` | destroyed; **a modal**: the top one only (else `not-top-modal`) — ended with `cmCancel`, then destroyed when its `exec` returns | `closed ID cmClose ID VALUE …`; a modal: `result ID cmCancel …`, then `closed ID cmClose` |
| `dlg` | `ID ARGV…` | `fv.dlg.run ARGV…` in the server's application (P5-9) | `answer ID RC TEXT TAG…` |
| `status` | `TEXT KEY COMMAND …` | the status line: `TStatusLine` over the same triples as `TStatusLine.new` | — |
| `menubar` | `WORD…` | `fv.menus.menuBar` with exactly its word list (`sub '~F~ile' item '~O~pen' F3 kbF3 cmOpen 1001 … end`) | — |
| `press` | `KEY…` | injected `evKeyDown` events (P5-10) | (their events) |
| `type` | `TEXT` | one `kbChar` per character | (their events) |
| `click` | `X Y [BUTTONS] [double]` | an injected mouse down + up at the screen cell | (their events) |
| `dump` | — | the screen (`fv.video.getRow`) | `row N TEXT` × H, then `dump end` |

`status` and `menubar` take the argument lists their fv functions take today (fv.menus.menuBar's
words, TStatusLine's triples), so the protocol adds no grammar of its own for them; their commands
come back as `command` events like a button's. Every number in the table (X Y W H MAXLEN N, the
click's cell) goes through P5-7's check with the range of §6.3; `press` checks every key name
before it injects any; `type` refuses control characters (`press kbTab` instead).

**In a foreign loop** (a menu box, dragView, mouse tracking, `dlg`'s modal: P5-15) only `press
type click get getall dump sync hello quit` run; any other command waits for the loop to end
(`blocked SEQ VERB LOOP` once). Example — open the File menu, look, choose, then change a label:

```
press⇥kbF10              → the menu bar's loop (foreign)
sync⇥a                   → sync⇥a          (runs inside the menu)
press⇥kbEnter⇥kbEnter    → the submenu opens, One is chosen
set⇥lbl⇥done             → runs after the menu closed
                         → command⇥\-⇥cmOne⇥\-   (written before the set ran)
```

### 2.2 Values

| view | `set` / `value` fields | `changed` written when |
|---|---|---|
| input | the text | the text differs from the last one written (Q7) |
| check | one `0` / `1` per item (`101`) | a box toggled |
| radio | the index | another button chosen |
| list | the focused index, then the marked indexes (multi) | the focus or a mark moved |
| text, label, button | the text (`set` only) | never |

### 2.3 What is reused as is

* **fv.app**: `TApplication` (`TServeApp` overrides `GetEvent`, `Idle`, `InitStatusLine` — no status
  line until `status`), `Run`, the desktop, the resize handling (`cmResizeApp` → `resize W H` event).
* **fv.views**: `TWindow`, `insert`, `delete`, `select`, `selectNext`, `execView`, `endModal`,
  `drawView`, `lockScreenUpdate` / `unlockScreenUpdate` (held over a drained batch), the elision
  table, the end-of-input latch `__FV_VW_EOF` (how `quit` unwinds every loop, P5-11). Not
  `__FV_VW_EH`: it is a per-event hold count, not a loop depth (rev 1's error, H2) — the server
  counts its own loops (P5-6).
* **fv.dialogs**: every constructor of §2.1, `getText` / `setText`, `getData` / `setData`,
  `newList`, `setTitle`, `setLabel`, `setItems`, `setButtonState`, `makeDefault`; `_post`'s
  `FV_EV_INFO` = the button that pressed (the `command` event's source).
* **fv.menus**: `menuBar`, `TStatusLine`.
* **fv.dlg**: `fv.dlg.run` (host mode), the P4-6 buffer (`_bufOn` / `_bufOff`) for the server's own
  stderr, `_isTerm`, the gauge's poll (`_gPoll`: `read -t 0` + timed reads + the partial-line rule +
  the budget + `more`) — generalised into `fv.serve._poll`.
* **fv.video**: the terminal and every exit path, `getRow` for `dump`; **kkore**: `kk.image`.

### 2.4 What the client cannot do in v1

No `Draw` code and no `HandleEvent` code on the client side: a draw never waits for the client
(P5-14). No palettes per view (the application's palette and `--fv-palette` as fvdlg). No timers
(the client sends commands when it wants). No files or processes on the server's side. A **canvas**
(a view whose cells the client writes: `draw ID X Y TEXT [COLOUR]`) is Q3 (c), after v1.

---

## 3. The process model (question 2)

### 3.1 Where things go

| fd | the server's use |
|---|---|
| 0 (stdin) | commands — **must not be a terminal** (refused before the load: fork-free `[[ -t 0 ]]`) |
| 1 (stdout) | events — must not be a terminal (`[[ -t 1 ]]`) |
| 2 (stderr) | the server's messages; buffered and replayed after the restore when it is the terminal (P4-6) |
| `FV_TTY` (default `/dev/tty`) | drawing and keys (fv.video), the reader process on the Cygwin-family runtimes (D13) |

The reader and the watchdog close every other fd and put their 0 / 2 on `/dev/null` (fv.video
`_fdclose`), so the client's pipes reach end of file exactly when the server exits — measured: the
client sees EOF, and the server sees the client's death as stdin's end (§0.1 item 2).

### 3.2 How clients start it

* **bash**: `coproc FV { fvserve; }` in a **script** (job control off: the coprocess stays in the
  foreground process group, so it may read the terminal). At an interactive prompt a coprocess is a
  background job: it stops with SIGTTOU at its first `stty`, as P4-12 documents for `fvdlg … &`.
* **python**: `subprocess.Popen([...], stdin=PIPE, stdout=PIPE)` (same process group: fine);
  binary pipes recommended, text pipes work (CR LF dropped); events read on a thread (R-FLOW).
  **Which python reaches the terminal** (M4, probed on script(1) ptys, `pty_py.sh`):

  | python → bash | `/dev/tty` in the bash child | the non-headless server |
  |---|---|---|
  | Linux / macOS python → bash | inherited (one session, POSIX) | works (not re-probed: the bash coprocess runs of §0.1 item 2 are the same model) |
  | MSYS2 python3 → MSYS2 bash, MSYS2 pty | **works** (`/dev/pty0`) | **works**: `hello` 100×30 in 557 ms, `sync`, `bye`, `stty -g` equal, one `?1049h` |
  | native Windows python 3.13 → MSYS2 bash, MSYS2 pty | **no** ("No such device or address": the Cygwin-family runtime finds no controlling terminal across a native process) | exits 255 "no terminal" before `hello`; opening the pty **by name** works but `stty` cannot set raw mode on it |
  | native Windows python → Cygwin bash, Cygwin pty | **no** (the same) | the same |
  | native Windows python 3.13 → Git-bash / MSYS2 bash / Cygwin bash in **Windows Terminal** (Command Prompt tab, ConPTY) | **works** (owner check L1, 2026-12-08, live/RESULTS_2026-12-08.md) | **works**: dialog, keys, mouse, exit 0, clean screen, full log. Ctrl+C: the terminal is restored, and python dies too (KeyboardInterrupt). A kill of python by pid: the terminal is restored at once. A resize is reported |
  | native Windows python 3.13 → Git-bash in **conhost** (TERM unset: the client sets xterm-256color) | **works** (L1) | **works** in 5 of 6 runs; 1 run read a mouse click as Esc + `[`. The MSYS runtime hands an SGR report over one byte per read, and under CPU load a gap passes FV_ESC_TIMEOUT's 0.02 s (RESULTS finding A; 0.1 s fixed it in the probe) |
  | native Windows python 3.13 → Git-bash, Git's **mintty** | **no** (L1, as above) | exits 255 "no terminal (/dev/tty)" |
  | MSYS2 python3 → MSYS2 bash in **Git's** mintty (another runtime's pty) | **no** (L1) | exits 255 "no terminal (/dev/tty)"; mixed runtimes, so it says nothing about the MSYS2-pty row above |

  mintty (Git-bash's default window) is a pty like script(1)'s, so native python under mintty is
  the "no" row. `fvclient.py` turns the server's 255 before `hello` into an error that names the
  ways out (Q8).
* **named pipes**: `fvserve --in /run/user/1000/ui.in --out /run/user/1000/ui.out`; the server
  opens `--in` first, then `--out` (a FIFO's open blocks until its peer opens: the client opens in
  the same order). `--in &N` / `--out &N` take inherited fds. All checked by a dup (`{ : <&N; }`),
  not by `-e /dev/fd/N` (F-P5-3).
* **The client must not write to the terminal while the UI runs** (it would land on the screen):
  documented; the server can buffer only its own stderr.

### 3.3 Headless (tests, CI, the bench)

`--fv-headless --fv-size WxH --fv-out FILE` (fvdlg's flags; frames to FILE, default `/dev/null`).
Keys come from `press` / `type` / `click` in the command stream, so a test is one command file and
one expected event file — byte-for-byte deterministic (prototype: `t1.cmds` → the same 15 lines on
Git-bash and on Linux). `--fv-keys FILE` feeds a file through the real decoder for decoder-level
cases (its timing against the commands is undefined: read as a terminal would deliver it). With no
key source the server's wait is a blocking read of stdin.

---

## 4. The event loop with two inputs (question 3, probed)

### 4.1 Options

| | how | idle wakes | command latency | cost |
|---|---|---|---|---|
| **A (chosen)** | the `GetEvent` hook polls stdin (`read -t 0`, timed reads, budget), the keyboard's timed read is the wait | 1 per read timeout | ~½ timeout + work | ~120 lines; the gauge's pattern (D40), reviewed |
| B | one pipe carries both: the terminal reader writes **records** (`k` + byte, `z` for NUL, one write each), a second forwarder writes `c` + command line; the loop blocks on that pipe | none (but the watchdog's) | ~1 ms | a reader on every runtime (Linux too: +1 process, +1 hop per key), fv.keyboard reading records, lines > PIPE_BUF (4096) split and interleaved; ~300 lines in fv.video / fv.keyboard + a critic |
| C | a wake byte into the key pipe | none | ~1 ms | rejected: any byte can be a key, a wake byte may land inside an escape sequence, Linux has no key pipe |

`PutEvent` alone does not help (it needs someone to wake up first). bash has no `select` on two fds.

### 4.2 A in detail (the hook, in order)

```
TServeApp.GetEvent [TIMEOUT]                 (registered in __FV_VW_IMPL: no dispatch)
  0. quitting (P5-11)?  → the end of input: FV_EV_EOF=1, __FV_VW_EOF=1, rc 1 (every loop unwinds)
     which loop reads?  → OWN (the server's loop, depth D = the exec stack's size) or a foreign
                          one, and its kind (§4.5)
  1. OWN and mark[D] set? → the previous event of THIS loop, after its dispatch:
        evCommand left  → `command WIN CMD SOURCE`   (values of WIN first: P5-5)
        evKeyDown left  → `key WIN VIEW KEY CHAR`    (Q6)
        evMouseDown left→ `click WIN VIEW X Y BUTTONS DOUBLE`
        a server window no longer live (closed by its icon / Alt+F3) → `closed WIN cmClose …`
  2. no key queued (no injected key, nothing waiting on the key fd) → `changed` for the controls
     touched since the last check (Q7)
  3. poll stdin into the queue (always: lines are read in every loop); then, while the UI is
     quiescent (no injected key, no FV pending event): run the head of the queue —
        OWN: any command; stop after a command that ended the top server modal (`close`)
        foreign: only P5-15's list; the first other command waits (`blocked` once), a later
                 `quit` is honoured at once
     (screen update held over the batch, released at the end and around a nested `exec` / `sync`)
     stdin's end and nothing more can run → quitting; quitting → step 0's answer now
     the top server modal's EndState set → evNothing at once (its loop ends without a wait)
  4. the event: an injected key, else fv.app._progGetEvent APP T with
        T = 0 while commands are queued or the poll stopped on its budget or a partial line,
            ACTIVE (0.05) if any input came in the last 2 s, else QUIET (0.25)
     a non-evNothing event → OWN: mark[D] = 1; the focused control marked "touched"
exec ID (a command): push ID; clear mark[D+1]; execView; clear mark[D+1]; pop; `result`
TServeApp.Idle → TProgram's, then step 3 (a quiet application still answers commands)
```

The poll is fv.dlg's `_gPoll` made general: `read -t 0 -u 0` (nothing waits → done), then `IFS=
read -r -n $(( CAP + 1 - ${#PART} )) -t 0.01` per line (M1); a timed-out read keeps its partial
text for the next poll (a writer that flushes `se` and later `t⇥a⇥b⏎` gives one line) and sets
`more` (the next read does not wait: the rest is usually already in the pipe); every 16 lines a
20 ms budget check (a flood is drained in slices, keys keep their turn; `more` again). A read that
timed out while `read -t 0` still sees data is taken again while the poll's retries are at most its
lines taken + 1, or within the budget (D45: under load the 0.01 s ran out on lines already in the
pipe and a key went first; the budget alone was too short for a loaded reader, whose lines all
waited; a line trickled in costs at most the budget and one more take, each whole line buys one
retry and the 16-line slice bounds them; §5.3 rule 7 still allows a key first across a pause).
Measured (`part_probe.sh`, a line in two halves 0.5 s apart): the reply 1–3 ms after the second half
headless, 16–49 ms with a key fd (the idle wait, as for any line). End of file → P5-11. After
`quit` the poll reads nothing more.

### 4.3 Measured, and why A with an adaptive timeout

* Latencies and idle CPU: the table of §0.1 item 1. A key reaches its event line in one key read
  (the read returns as the byte arrives): the poll interval does not touch the key path.
* **The idle cost is fv's own per-wake work**, not the wait: a bare loop of the same timed reads
  costs 30 ms per 8 s on Git-bash, the server 375 ms. Per wake (in-process, timeout 0): fv.keyboard
  0.16 ms, fv.drivers 0.26, TProgram's GetEvent 0.39, **through the prototype's kklass override
  1.23 ms** (Linux VM 0.45 / 1.50). P5-3's elision registration removes the dispatch and the
  `inherited` hop (~0.8 ms per wake).
* **Adaptive**: while a client talks (it answers events, sends updates) the server polls every 0.05 s
  (median command → frame ~16–35 ms Git-bash); after 2 s without input, every 0.25 s (idle ~0.6 % of
  a core on Git-bash, ~1 % in the VM; the first command after a quiet period waits ≤ 0.25 s, median
  ~0.13 s). Any key or command switches back at once.
* B would remove the idle wakes and the poll latency, at the price of changing the key path of every
  fv program on every runtime. **Trigger to revisit**: CI shows the quiet server above 1 % of a core
  on Linux, or the owner wants commands answered within a few ms while idle.
* The 1000-command batch (2.3–2.8 s Git-bash laptop) is the commands' own work (§0.1 item 10), not
  the loop: an early prototype that waited a full timeout after each poll budget took 3.5–10.7 s —
  hence the `more` rule. Rev 2's prototype (the loop check, the number checks): 2.74–2.96 s, the
  same within the battery's noise; command → frame 33 ms median at 0.05 s (15–66), key → event
  15 ms — unchanged.

### 4.4 The ConPTY rule (D13a) holds

The server never does a timed read of a terminal: keys come through fv.video (the reader on the
Cygwin-family runtimes), commands from a pipe or file — **a terminal stdin is refused** (P5-2)
because `read -t` on it is exactly D13a's hang.

### 4.5 Whose loop reads the event (P5-15, H3)

The hook is the event source of every loop while the application lives (`__FV_VW_GETEVENT =
fv.app._getEvent`): the application's and each `exec`'s `fv.views._groupExecute`, but also
`fv.menus._mvExecute` (menu bar and boxes), `fv.views.dragView` / `_dragNext` (move / resize by
keys or mouse), `fv.views.mouseEvent` / `_track` / `_trackDrain` (mouse tracking), and any modal a
handler runs (fv.dlg.run's, a message box). Those loops own their views and their globals (fv.dlg.run
resets `FV_DLG_TAGS`, `__FV_DL_LAY`, … around its execView); a client command run inside them can
destroy the view being dragged or nest a `dlg` in a `dlg`.

**How the server knows.** At each call the hook walks `FUNCNAME` from its caller upwards, skips the
event-source chain (`kk._exec`, `*.GetEvent`, `fv.views._virt`, `fv.app._getEvent`), and takes the
first other frame as **the loop**; while walking it counts the `fv.views._groupExecute` frames.
The loop is the server's (OWN) when it is `fv.views._groupExecute` **and** that count equals the
server's exec stack (the application + one per running `exec`): a modal some handler started adds
a `_groupExecute` frame the stack does not have, so it is foreign; a menu box or dragView is never
`_groupExecute`, so it is foreign. Only the server's own `exec` pushes on the stack, and `exec`
runs only from an OWN hook, so the count cannot drift. Cost: 48 µs per wake (Git-bash, prototype),
~4 % of the per-wake work; 0 forks.

The frame names are private names of fv.views / fv.menus / kkore; test 001 pins them (a renamed
loop function fails the contract test, not a user). If the cost or the coupling ever matters, the
clean alternative is a loop stack kept by fv.views itself (`__FV_VW_LOOPS`: one entry per running
loop, its kind and view, pushed and popped by each loop function: ~10 lines over five functions in
fv.views / fv.menus and a test) — noted, not needed for P5.

**What runs where** (prototype, `FVS_STATUS=1 FVS_MENU=1`, Appendix A.2):

| loop | detected as | commands run there |
|---|---|---|
| the application's, an `exec`'s | `server` (OWN) | all |
| F10 → the menu bar, Enter → a submenu box | `menu` | `press type click get getall dump sync hello quit` |
| Ctrl+F5 → dragView by keys (resize) | `drag` | the same |
| a modal a handler runs, `dlg`'s fv.dlg.run | `modal` | the same |
| mouse tracking | `mouse` | the same |

No marks are set in a foreign loop, so dragView's arrow keys and a menu's Enter never come back as
`key` lines; the menu's chosen command reaches the server's loop through `PutEvent` and comes back
as `command⇥\-⇥cmOne⇥\-` there.

---

## 5. Events out (question 4)

### 5.1 The events (v1)

| event | fields | when |
|---|---|---|
| `hello` | `fvserve PROTO W H` | first line |
| `key` | `WIN VIEW KEY CHAR` | a key no view took (Q6); `KEY` is FV's name (`kbF5`, `kbCtrlA`, `kbChar`), `CHAR` the character or `\-` |
| `command` | `WIN COMMAND SOURCE` | an `evCommand` nobody handled: a button (SOURCE its id), a menu item, a status key (SOURCE `\-`) |
| `click` | `WIN VIEW X Y BUTTONS DOUBLE` | a mouse press nobody took (X Y in the view, BUTTONS FV's bits) |
| `changed` | `WIN ID VALUE…` | §2.2, Q7 |
| `result` | `ID COMMAND ID VALUE …` | an `exec` ended (the command, then every control's value); `cmCancel` when `close` or `quit` ended it |
| `closed` | `ID COMMAND ID VALUE …` | a window was destroyed (the user's close icon / Alt+F3, or `close`; a modal's `close`: after its `result`) |
| `blocked` | `SEQ VERB LOOP` | the command of line SEQ waits until a foreign loop ends (P5-15); once per waiting command |
| `answer` | `ID RC TEXT TAG…` | a `dlg` ended (fv.dlg's rc 0 / 1 / 255, `RESULT`, `FV_DLG_TAGS`) |
| `value` / `values` | §2.1 | replies to `get` / `getall` |
| `resize` | `W H` | the terminal was resized (after fv.app re-laid the desktop) |
| `sync` | `TOKEN` | reply to `sync` |
| `row` | `N TEXT` | `dump` |
| `error` | `SEQ CODE DETAIL` | §1.5 |
| `bye` | `quit\|eof\|error\|signal` | the last line the server writes (none when stdout is gone) |

Example: the user types `bob` into `user`, presses Enter on the login dialog run by `exec`:

```
changed⇥login⇥user⇥bob
result⇥login⇥cmOK⇥user⇥bob⇥pass⇥s3cret⇥remember⇥1
```

### 5.2 Coalescing (Q7, recommended (a))

A value is checked when the event source has **nothing queued** (no injected key, no byte waiting
on the key fd): a typed word, a paste, key repeat give one `changed` with the final text; a slow typist
gets one per key. The controls checked are those that had the focus when an event was handed out
("touched"), so a burst that moves the focus (`type John`, `press kbTab`, `type secret`) still reports
both fields — the prototype first checked only the focused control and lost the first one. Values set
by the client (`set`) produce no `changed`.

### 5.3 Ordering guarantees (P5-5)

1. Lines are written in the order things happen, one `printf` per line; the server is the only
   writer, so lines never interleave (a line longer than stdio's buffer may take several `write`s;
   nothing else writes in between).
2. A command runs only while the UI is quiescent, so every event a command causes (including its
   injected keys' consequences: `press kbEnter` → `cmDefault` → `cmOK`) is written before the next
   command's replies.
3. `changed` of a window precedes that window's `command`, `result` or `closed` from the same
   dispatch.
4. `sync T` follows every event caused by the commands before it, and the frame is on the terminal.
5. A `close` of the running modal: its `result … cmCancel` and `closed` precede the reply of the
   next command (the queue stops until that loop has ended).
6. **`quit` / stdin's end**: the `result … cmCancel` of every running `exec`, the innermost first,
   then `bye` — the last line. Queued lines after `quit` are dropped without a reply; lines not yet
   read are never read. Re-run of the critic's `q.cmds` (`exec d1`, `quit`, two more lines):
   `hello`, `result⇥d1⇥cmCancel`, `bye`.
7. Events caused by the user (keys, mouse, resize) can come at any time between replies: a client is
   an event loop that dispatches on the first field.

### 5.4 Buffering and flow control (P5-12, Q9)

No buffering in the server (one `printf` per line, blocking). **Pipe capacities, re-measured (H4)**
— bytes a writer puts into a pipe nobody reads before it blocks:

| pipe | capacity | probe |
|---|---|---|
| bash → bash, Git-bash 5.3.15 and Cygwin 5.2.21 | **64 KiB** (63 / 64 KiB in 4 ms, 65 KiB blocks) | `critic/pipecap.sh` |
| MSYS2 python3 ↔ MSYS2 bash, both directions | **64 KiB** | `proto/pycap2.py` |
| native Windows python 3.13 `subprocess.PIPE` ↔ Git-bash bash, both directions | **4 096 bytes** | `critic/pycap.py`, `proto/pycap2.py` |
| Linux | 64 KiB (the default of pipe(7)) | not re-measured |

(Rev 1's 11–16 KB came from a slow writer that reopened the pipe per line and stopped after 3 s.)

**The deadlock.** The server writes its replies while it reads the client's lines; a client that
writes a long burst before it reads fills the server → client pipe, the server blocks in `printf`
and stops reading, the client → server pipe fills, the client blocks in `write`: both hang, nothing
on the screen says why. Reproduced (`deadlock_probe.py`: a 200-character text, then N `get` of it
before any read, a 10 s watchdog):

| client | N | naive client (writes all, then reads) | `fvclient.py` (reader thread) |
|---|---|---|---|
| native python → Git-bash | 2 000 | **deadlock**: 4 608 of 12 009 bytes written | 2 000 replies + `sync` in 0.94 s (0.47 ms per `get`) |
| MSYS2 python3 → MSYS2 bash | 2 000 | no deadlock (12 KB fits a 64 KiB pipe; 418 KB back in 0.97 s) | 1.84 s |
| MSYS2 python3 → MSYS2 bash | 20 000 | **deadlock**: 67 584 of 120 009 bytes written | 18.5 s (0.93 ms per `get`) |

**Rule R-FLOW** (documented in the protocol reference, enforced by the shipped helpers): *a client
reads the server's events concurrently with its writes (a reader thread, an event loop), or it
sends one batch at a time and reads up to that batch's `sync` before the next.* A batch of up to
~200 commands is safe even with 4 KiB pipes, because the server answers `set` / `focus` / `show`
with nothing. `fvclient.py` reads on a thread from the first line; `fvclient.sh`'s `fv_batch` sends
a batch then `sync` and reads to it. Test 011 runs the naive burst under a 10 s timeout and expects
the threaded client to pass and the naive one to be detected (the test kills the server and records
"deadlock as documented"); 011 checks `fv_batch` too (stage 5c-1). A write-only client: `fvserve < cmds > /dev/null`.

Q9 asks whether the server should instead never block (a spool) — with the costs.

---

## 6. Lifetime and safety (question 5)

### 6.1 Ends

| what | the server does | exit |
|---|---|---|
| `quit` | drops the queue, reads nothing more; the hook answers the end of input (rc 1, the latch `__FV_VW_EOF`) to every loop: menus and dragView end, each `exec` writes `result ID cmCancel` (innermost first), the application's loop ends; every window closed (no `closed` lines), the terminal restored, `bye quit` | 0 |
| stdin's end (the client exited, closed its end, or died) | the queued lines still run; once none can (the queue empty, or its head blocked in a foreign loop), the same as `quit`, `bye eof` | 0 |
| a write fails (stdout gone; SIGPIPE ignored, P5-11) | the terminal restored | 3 |
| Ctrl+C (Q5), SIGTERM, SIGHUP | fv.video's exit path: restored, then dies of the signal | 130 / 143 / 129 |
| `hello` version mismatch, `--in` / `--out` not openable | `error 0 …`, `bye error` | 2 |
| an arithmetic error inside fv (a bug: P5-16's net) | the terminal restored, `error 0 internal …`, `bye error` | 70 |
| stdin / stdout a terminal, no terminal for the UI (not headless), bad options | one line on stderr, before the load | 255 |

Re-run of the critic's probes on the fixed prototype (Appendix A.2): `q.cmds` (`exec d1`, `quit`,
`dialog after`, `sync afterquit`) → `hello`, `result⇥d1⇥cmCancel`, `bye`, exit 0 (rev 1: the two
lines after `quit` ran, `result d1 cmQuit`, then a hang); `q2.cmds` (`quit` with no modal, two
more lines) → `hello`, `bye`; stdin's end during an `exec` (`eof.cmds`) → `result⇥d1⇥cmCancel`,
`bye`.

Measured (prototype, §0.1 item 2): SIGKILL of the client → server gone after 163 ms (Linux VM) to
552 ms (Cygwin), terminal restored in every run. The time is the poll interval + fv.video's restore
(the 0.05 s drain, the reader stop on Windows). In a real terminal the shell's prompt may appear in
that window and is then covered by the switch back from the alternate screen (documented).

### 6.2 A command that names an unknown id, bad input

Command errors (§1.5); the command has no effect. Limits: §1.1. A client that floods commands is
drained in 20 ms slices (§4.2), so the keys keep working. Commands that would break the modal
stack are refused (M3, prototype `nest.cmds`: `exec` of a running modal → `already-modal`, `show`
of it → `modal`, `focus` outside the top modal → `not-in-modal`, `close` of a lower modal →
`not-top-modal`; then `quit` unwinds `result d2`, `result d1`, `bye`).

### 6.3 Injection is impossible by construction — how

* **Fields are data only**: they are passed as arguments to fv functions (`TStaticText.new "$V" …
  "$text"`), stored as associative-array values, compared with `[[ $a == "$b" ]]` (quoted right side)
  — never `eval`, never a `printf` format, never a variable or function name, never an unquoted
  pattern.
* **Names come from the server**: instance names are `__fvs_N`; the client's id is a key of the id
  table only, after the pattern check. Entries are removed with **`unset -v 'A[$k]'`** (single
  quotes: the subscript is expanded once, by `unset` itself) — never `unset "A[$k]"`, which expands
  `$k` a second time: the critic's `unset_inj.sh` made it run `$(touch …)`. Reading `${A[$k]}` is
  safe.
* **Numbers: pattern, sign split, range — before any arithmetic** (F-P5-2, H1). bash evaluates the
  *value* of a variable inside `$(( ))` (`a[$(cmd)]` runs `cmd`), so an unchecked field in any
  `(( ))`, `$(( ))`, `[[ -lt ]]` or array index is code execution — the prototype reproduced it.
  `$(( 10#$x ))` alone is wrong too: `10#` takes no sign (`10#-5` is an error on bash 5.2 and 5.3).
  And **an arithmetic error is not a local failure**: bash drops the rest of the top-level command
  (the critic's `abort.sh`: `f; echo after` — `after` never printed, the script goes on with the
  next line), which would leave `fv.serve.main` half way. So every number goes through one helper:

  ```bash
  # fv.serve._num NAME VALUE LO HI FIELD — NAME = the number, or rc 1 (__FVS_BAD says why)
  local -n __n=$1                              # NAME is the server's, never the client's
  [[ $2 =~ ^-?[0-9]{1,6}$ ]] || { __FVS_BAD="$5 '$2'"; return 1; }
  __n=$(( ${2%%[0-9]*}10#${2#-} ))            # the sign split: "-0012" -> -10#0012 = -12
  (( __n >= $3 && __n <= $4 )) || { __FVS_BAD="$5 $2 not in $3..$4"; return 1; }
  ```

  and the ranges are part of the command table, checked **before the command makes anything**:

  | field | range |
  |---|---|
  | a window's W / H | 4 … screen W / 3 … screen H (a centred window fits) |
  | a window's X / Y (given) | 0 … screen W − 1 / 0 … screen H − 1 |
  | a control's X / Y | 0 … 998 (relative; FV clips) |
  | a control's W / H | 1 … 999 / 1 … 99 |
  | MAXLEN | 1 … 65 535 |
  | FLAGS, a list's / radio's index | 0 … 15 / 0 … 999 999 |
  | `click` X Y | 0 … screen W − 1 / 0 … screen H − 1 |

  No range has 0 where fv divides or allocates by it (W = 0 / H = 0 reach fv's divisions: the
  critic's case). P5-16's net catches what remains (an fv bug).
* **Key and command names** match `kb[A-Za-z0-9]{1,24}` / `cm[A-Za-z0-9_]{1,40}`, every key of a
  `press` before any is injected; `type` refuses control characters; `menubar` / `status` words
  are checked by fv.menus' own parsers, which refuse bad shapes.
* **The terminal**: texts reach the screen through fv.video's cells (a control character is stored
  as `?`), so no client text can emit an escape sequence.
* **Test 002** sends an injection corpus (`$(touch P)`, `` `touch P` ``, `a[$(touch P)]`, `x;touch
  P`, `%n%s`, `*`, `-n`, `--`, `]`, a 70 KiB line) as every field of every command, and the number
  corpus (`-5`, `-0`, `0`, `000000`, `0012`, `-0012`, `+5`, `1000000`, `1e3`, ` 5`, the bounds ± 1)
  as every numeric field; it asserts that `P` never appears, each bad number is answered
  `bad-number` with its field's name, and the server still answers `sync`. **Test 006** forces an
  arithmetic error inside a command through a test hook (`__FVS_TEST_ARITH`) on a pty and checks
  `bye error`, exit 70 and `stty -g` equal. The prototype's `num.cmds` (Appendix A.2): 15 bad
  fields refused by name, no file created, `0010` read as 10.

---

## 7. Start-up (question 6)

`bin/fvserve` (P5-13): the prologue, the guards (`[[ -t 0 ]]`, `[[ -t 1 ]]`, the terminal and `TERM`
checks of fvdlg's step 4 unless `--fv-headless`), then `source kbool.sh`, `kk.image --background
fv.serve`, then two top-level lines: `fv.serve.main "$@"` and `fv.serve._net` (P5-16: it does
nothing when main finished, else restores the terminal and exits 70). The first call (and the first
after kbool changed) is a plain load and starts the short-lived image writer, as fvdlg.

| | estimate | from |
|---|---|---|
| launch → `hello`, headless, image hit | Git-bash laptop **218–236 ms** (measured, 5 runs); CI Linux ~0.12–0.18 s | fvdlg's image hit 0.11–0.12 s Linux + the application (~10–15 ms) |
| launch → first frame on a terminal | + fv.video's init: Linux ~15 ms + the kitty query, Windows ~280–320 ms (F-P4-1) | P4 §1.2 |
| plain load (`KBOOL_IMAGE=off`, first call) | CI Linux ~0.5 s, Git-bash ~1.3 s | D41 |

The server starts once per session, so its start matters less than fvdlg's; the targets in §9 keep it
within fvdlg's (≤ 0.3 s through the image on CI Linux).

---

## 8. Tests (question 8)

### 8.1 Files (`kcl/fv.serve/tests/`)

| file | stage | what |
|---|---|---|
| 001_Contract | 5a-1 | `bash -n`; the API; loads under `set -eu`; no stray names; fork-free per key and per command (static scan + `PATH=''`); the elision registrations; nothing on stdout but events; **the frame names §4.5 relies on** exist (`fv.views._groupExecute`, `fv.menus._mvExecute`, `fv.views.dragView`, `_dragNext`, `mouseEvent`, `_track*`, `fv.app._getEvent`, `fv.views._virt`, `kk._exec`) |
| 002_Wire | 5a-1 | §1: fields, escapes, `\-`, CR (also a CR ending the last field: dropped, as documented), comments, blank lines, **the cap** (CAP ± 1 characters, a line without LF fed in slices: memory stays ≤ CAP, `line-too-long` once, the next line served), NUL, bad escapes, unknown commands, SEQ numbers; **the injection corpus and the number corpus** (§6.3); the bash and python snippets of §1.6 / §1.7 as round-trip checks (bash always; python per §8.2); `fv_batch` |
| 003_Build | 5a-3 | each command of §2.1 → `dump` compared with expected rows; coordinates, centring, `show` focusing the first control, bad args, every range bound |
| 004_Events | 5a-4 | `key` / `command` / `click` / `changed` / `closed` from scripted keys; coalescing (a burst, a focus move inside a burst); the ordering rules of §5.3; `sync` |
| 005_Modal | 5b-1 | `exec` nesting with marks: **the critic's `dup.cmds`** (one `key kbF5`), `q.cmds`, `q2.cmds` as golden files; `close` of the top modal (`result` then `closed` before the next reply), of a lower one (`not-top-modal`); `already-modal`, `modal`, `not-in-modal` (M3); `show` behind a modal; 33 levels refused; **one case per foreign loop** (H3): a menu bar + box (`press kbF10` … → `command`), dragView by keys (`press kbCtrlF5` …), mouse tracking (`click` with a held button), a modal a handler runs — each with a whitelisted command inside (answered there), a `set` inside (`blocked`, run after), a `quit` behind a blocked head (honoured), stdin's end with a blocked head (`bye eof`) |
| 005b_Dlg | 5b-2 | `dlg` (each fv.dlg widget, `answer` fields, the gauge refused, a `dlg` sent while a `dlg` runs → `blocked`) |
| 006_Lifetime | 5b-5 | stdin's end, `quit` with stdin kept open (no hang; nothing read after it), `quit` inside nested `exec`s (the order of the `result` lines, then `bye`), stdout closed (exit 3, no SIGPIPE death), `hello` mismatch (exit 2), signals in headless mode, the stderr buffer; **the arithmetic net** (P5-16: `__FVS_TEST_ARITH` on a pty, `bye error`, 70, `stty -g` equal) |
| 007_Loop | 5a-2 | the poll: partial lines across polls (`more` set), a 1000-line flood (keys still served between slices), the adaptive timeout's switch (a clock hook, as fv.drivers' `__FV_DR_NOW`), the loop detection's unit cases (§4.5) |
| 008_Menus | 5b-3 | `status`, `menubar` → `command` events (with Q3 (b)); `menubar` while a menu is open → `blocked` |
| 009_Guards | 5b-4 | `bin/fvserve`: the 3.2 prologue, stdin / stdout a terminal refused before the load (a pty in 010), no terminal, `--in` / `--out` with FIFOs (F-P5-3) and `&N` |
| 010_Pty | 5b-5 | script(1) (util-linux; BSD `script` → SKIP ENV, as fvv_pty): a coprocess client, keys typed, events read, `stty -g` equal, one `?1049h` / `?1049l`, the client SIGKILLed → restored within 2 s, no survivor (pids recorded); latency logged; where python3 exists, the same through `fvclient.py` (M4's matrix; 5c-2: four rows, the client a python 3.8+ exec'd in the pty; a native Windows python `os.name == nt` cannot reach the pty: SKIP ENV — MSYS2's python3 runs them) |
| 011_Python | 5c-1 | the python client (§8.2): the round trips, invalid UTF-8 kept (surrogateescape), bad escapes → `ValueError`; **the deadlock case** (H4): the naive burst under a 10 s watchdog (the server killed, "deadlock as documented"), the threaded client's burst passes; the "no terminal" error of Q8 (the server's 255 before `hello`) |
| 012_Budget | 5a-2 / 5b-1 | §9.1's counts |
| 013_Example | 5c-2 | the examples run headless (§10) |

Test files are command files (`*.cmds`) with their expected events (`*.events`), run through
`--fv-headless`; `tests/fvserve_testlib.sh` builds on fvdlg's.

### 8.2 Which rows have python3 (for 011)

| CI row | python3 | 011 |
|---|---|---|
| linux: ubuntu host (runner image) | yes | runs |
| linux: alpine bash 5.1 / 5.2 / 5.3 images | no | SKIP |
| linux: debian 13, ubuntu 22.04 / 24.04 containers | no (minimal images) | SKIP |
| linux: fedora 44 container | to be checked (dnf5 no longer needs python) | runs if found |
| macOS (both rows) | yes (system python3) | runs |
| FreeBSD (both rows; `pkgs` has no python) | no | SKIP |
| Windows: Git-bash | native Python on `PATH` (`python`; the argv takes `cygpath -w` paths) | runs |
| Windows: MSYS2 (`path-type: minimal`, no python package), Cygwin (git netcat openssl) | no | SKIP |

(From ci.yml and the images' contents as known; stage 5c-1 adds a one-line probe to the CI log and
fixes the table: `.github/ci/pyprobe.sh` prints `python probe: python3=PATH (VERSION) python=…`
before each row's gate — ci.yml's ubuntu host, macOS, FreeBSD, Git-bash and MSYS2 steps,
`linux.sh` for the containers, `cygwin.sh` — and the table above is to be checked against the
first CI run's lines.) **How 011 skips**: it looks for `python3`, then `python`, writes a version check to
a file and runs `python -I check.py` (3.8 or later; never `-c`), and on failure records every case as
`kt_test_pass "SKIP: ENV: no python 3.8+"` (fvv_skip's form), so the row stays green and the log says
why. (5c-2: the finder is `fvsv_python` in `fvserve_testlib.sh`, shared by 010, 011 and 013; `FVSV_PYTHON=none` shows the SKIP path by hand.)

### 8.3 Locally

Git-bash (native Python 3.13, probed), MSYS2 (its own python3 3.12 is installed locally, probed:
the pty case works; the CI row has none: SKIP), Cygwin SKIP, the lab VMs (Debian has python3
3.13.5).

---

## 9. Budgets and bench (question 7)

### 9.1 Counts (012)

| what | limit |
|---|---|
| kklass dispatches per idle wake (the hook) | **0** (elision) |
| dispatches the server adds per key | 0 (events read from `FV_EV_*`) |
| dispatches per command | the constructors' own (`TButton.new` …); `set` / `get` / `sync` / `focus` 0 |
| forks per command, per key, per wake | 0 (`dump`, `--in` FIFO open: 0 too) |
| writes per `set` of a static text (one frame per batch) | ≤ 1 per drained batch |

### 9.2 Bench rows (`tools/bench`, suite `fvserve`; CI Linux targets, Windows as ratios, D20)

| row | what | target (proposal) | estimate |
|---|---|---|---|
| `srv.start.hello` | launch → `hello`, headless, through the image | **≤ 0.3 s** | ~0.12–0.18 s (Git-bash laptop 0.22–0.24) |
| `srv.cmd.frame.active` | `set` text + `sync` round trip, keys idle, the server active | **median ≤ 40 ms** (wall time: ½ poll + work) | VM 37–46 ms; host est. 25–35 |
| `srv.cmd.frame.quiet` | the same after 3 s of quiet | median ≤ 160 ms (logged max) | ~0.13 s |
| `srv.key.event` | a key byte into the key pipe → its `key` line | **≤ 2× `80x24.standin.down`** | VM 5–6 ms ≈ 1.2× its scale; laptop 15 ms (the Windows tick) |
| `srv.batch.1000` | 1000 `set` text lines + `sync`, per command | **≤ 0.6× `standin.down`** | laptop 2.5 ms ≈ 0.45× (stand-in 5.5–6.0) |
| `srv.cmd.nop` | 1000 `sync` lines, per command (the parse + dispatch floor) | logged | ~0.2 ms |
| `srv.idle.cpu` | CPU ms per 10 s quiet (`times` around a quiet period) | **≤ 150 ms (1.5 %)**, logged first, fixed from CI in 5c-3 | VM ~100 ms at 0.2 s, ~80 ms at 0.25 s (the quiet timeout); a CI host lower (the VM is ~2× slower) — the margin is ~1.5–3× |
| `srv.python.sync` | python client `sync` round trip (rows with python) | logged | 0.7 ms Windows, 1.1 ms VM |

The latency rows are wall time dominated by the poll interval and the runner's timer, so they use
absolute targets with generous limits in the tests (×2–3, PLAN §5.2); the work rows use the
stand-in ratio as P3 / P4 do. Interleaving and the same-run stand-in as fvdlg's suite.

**Fixed from CI (5c-3, bench run of kbool f688f6f, 2026-12-09; the numbers in fv.serve README
"Cost")**: every proposal held on the seven CI Linux rows but two. `srv.cmd.frame.active` is
**median ≤ 50 ms** (four Linux rows had 42–46 ms: the ½-poll estimate was low); `srv.idle.cpu` is
**≤ 120 ms per 10 s** (Linux 40–80 ms). The others as proposed: start 100–244 ms, frame quiet
100–150 ms, key 0.46–0.54×, batch 0.44–0.48×, nop 0.09–0.11×, python sync 0.58 ms.

---

## 10. Units, files, examples (question 9)

### 10.1 Files

| path | content | est. lines |
|---|---|---|
| `kcl/fv.serve/fv.serve.sh` | the wire, the number guard, the poll, the queue and the loop rule, the command table, the id table, values, the hook, `TServeApp`, `fv.serve.main`, the net | ~900 |
| `kbool/bin/fvserve` | the command (P5-13, P5-16's second line) | ~90 |
| `kcl/fv.serve/README.md`, `docs/` | the protocol reference (§1, §2, §5 as tables; R-FLOW; the foreign-loop rule; which python reaches the terminal), the process model, ends, Cost | docs |
| `kcl/fv.serve/examples/fvclient.sh` | the bash client helper of §1.6 (pure bash, no kbool needed: a client script sources it), with `fv_batch` | ~60 |
| `kcl/fv.serve/examples/fvclient.py` | the python helper of §1.7: a class with the reader thread (`send`, `wait(kind)`, `close`; the "no terminal" error) | ~90 |
| `kcl/fv.serve/examples/form.sh`, `form.py` | the example (Q8) | ~80 each |
| `kcl/fv.serve/tests/` | §8 | ~1 300 |
| `kcl/tests/kcl_units.sh`, `kcl/tests/613_fv.serve.sh` | the unit row, the runtime stub | ~10 |
| `tools/bench` | the `fvserve` suite (§9.2) | ~150 |
| `kcl/README.md`, kbool `README.md` | the unit row; `bin/` on PATH (already said for fvdlg) | docs |

### 10.2 The example (Q8 (a), recommended)

`form.sh` and `form.py` build the same "new user" form — name, password, a role radio group, a
check box, OK / Cancel — with `exec`, validate in the client (an empty name → a `dlg` message box,
then `exec` again: an `exec` that ends leaves the dialog alive, P5-8), and print the result; the
form is `close`d at the end. Both run headless (`--fv-headless` + a scripted `press` / `type`
prelude) for test 013; the python one SKIPs like 011. `form.py`'s header says where it reaches a
terminal (§3.2's table, after L1). The two-panel viewer stays in P6. (5c-2: the prelude is one hook both examples share, `FVFORM_SCRIPT` — a file of wire lines, one block per `exec` / `dlg`, sent right after it; the output line is `user=NAME role=ROLE mail=yes|no password=N chars`, status 0, `cancelled` status 1; the server's failure its status, 255 for no terminal.)

### 10.3 Stage split (Stage 1), in order

Each stage: Opus worker → supervisor review → critic where marked → fixes → targeted suites locally,
`gate.sh all` on CI (the memory rules) → commit; perf rows on the perf branches.

Twelve stages, each **one concern and ≤ ~250 lines of unit code** (tests on top), in dependency
order (M5; the critic's split, with the clients and the bench cut too):

| stage | one concern: content | size | review |
|---|---|---|---|
| **5a-1** wire + ids | the unit skeleton; §1 (the split, escapes, `\-`, CR, SEQ, the cap of M1), `esc` / `out`, the id table (`unset -v`), **the number guard** `_num` and the range table (P5-7, H1), `hello` / `sync` / `quit` (the flag only); tests 001, 002 | ~200 | **critic** (injection, numbers) |
| **5a-2** the loop | `TServeApp`, the hook in the elision table (P5-3), the poll (partial lines, `more`, budget, adaptive timeout), the queue with the quiescence rule, **the loop detection and the foreign-loop rule** (P5-15, §4.5), the end-of-input answer for `quit` / EOF (P5-11's mechanism); tests 007, 012 (wake counts) | ~220 | **critic** (ordering, the loop) |
| **5a-3** building | `window` `dialog` `text` `label` `input` `button` `check` `radio` `list` `items` `set` `get` `getall` `title` `enable` `focus` `show` `hide` `close` (modeless), `dump`; test 003 | ~250 | supervisor |
| **5a-4** events | the marks per server loop (P5-6), `key` / `command` / `click` / `changed` (coalescing, Q7) / `closed` by the user, `press` / `type` / `click` injection; test 004 | ~180 | supervisor |
| **5b-1** modal | `exec` and the server's exec stack (marks cleared at entry / exit), `close` of the top modal (stop the queue, `result` then `closed`), the M3 refusals, `quit` / EOF unwinding order (H2), the foreign-loop cases (H3); test 005, 012 (per-command counts) | ~150 | **critic** (re-entrancy) |
| **5b-2** `dlg` | `fv.dlg.run` in the server's application (P5-9), `answer`, the gauge refused; test 005b | ~80 | supervisor |
| **5b-3** menus | `status`, `menubar` (Q3 (b)); test 008 | ~80 | supervisor |
| **5b-4** the command | `bin/fvserve` (P5-13): prologue, guards, `--in` / `--out` (F-P5-3's dup check), the net (P5-16); test 009 | ~150 | supervisor |
| **5b-5** lifetime + terminal | SIGPIPE / write failure (exit 3), signals, the stderr buffer (P4-6), the pty paths; tests 006, 010 on the pty runtimes and the Linux VM | ~120 | **critic** (terminal paths, signals) |
| **L1** early owner check | an English checklist, **before 5c**: `fvserve` driven by native Windows python (a 20-line script given with the checklist) in **Windows Terminal**, **conhost** and **mintty** — does the dialog draw, do keys and the mouse work, is the terminal restored; and the same with MSYS2's python3 in mintty. The result fills §3.2's table and decides `form.py`'s Windows note (Q8) | checklist | owner |
| **5c-1** clients | `fvclient.sh` (`fv_batch`), `fvclient.py` (the reader thread, the "no terminal" error); test 011 (with the deadlock case) | ~150 | supervisor |
| **5c-2** examples | `form.sh`, `form.py` (Q8); test 013 | ~160 | supervisor |
| **5c-3** bench + docs | the `fvserve` bench suite (§9.2) → the targets fixed from CI; the README (protocol reference, R-FLOW, Cost), PLAN / ledger | ~150 + docs | supervisor; CI bench |
| **5-L** final owner live check | the bash and python examples in Windows Terminal, mintty, conhost (and a Linux terminal when convenient): typing, mouse, resize, menus, a drag, Ctrl+C (Q5), killing the client from another window | checklist | owner |

Sizes add up to ~1 890 lines of unit, command, helper and example code (the unit itself ~900–1 000
over 5a-1 … 5b-5), plus ~1 300 lines of tests and the bench suite.

### 10.4 Findings for other units (not P5 stages)

* **F-P5-1** (D42's text in PLAN.md): the reader sentence corrected after Q2.
* **F-P5-3** (`-e /dev/fd/N` is false for a FIFO fd on the three Windows runtimes; a dup test `{ :
  <&N; } 2>/dev/null` is the portable, fork-free check):
  * fv.dlg's half — `fvdlg --gauge … < fifo` was refused ("stdin, which is not open"; the critic's
    `gauge_fifo.sh`, M2) — **fixed in P4 (kcl fv.dlg, 2026-12-05)**;
  * fv.keyboard's `_ready`: a FIFO given as `FV_KEY_FD` is refused on the Windows runtimes (the
    prototype's key probes went through a process substitution instead). Not hit by fv programs
    today (the key fd is a terminal or the reader's anonymous pipe); P5 does not depend on it. A
    one-line fix with a test when fv.keyboard is next touched.
* **Per-wake cost of an application `GetEvent` override** (0.84 ms of dispatch + `inherited` on
  Git-bash): fv.app's README could say "register the body in `__FV_VW_IMPL`" as fv.dlg does.

---

## 11. Risks

| # | risk | mitigation |
|---|---|---|
| R1 | Idle CPU on battery (~4.7 % of a core at a fixed 0.05 s poll on Git-bash) | P5-3's adaptive poll (~0.6 %); option B documented with its trigger; `srv.idle.cpu` on CI |
| R2 | Command latency of the poll (½ the timeout) feels slow for animations | the active timeout 0.05 s; `--fv-idle`; batching (one frame per drained batch); B later |
| R3 | Code execution through a numeric field (F-P5-2); an arithmetic error dropping the rest of main (H1) | P5-7's pattern + sign split + ranges before any arithmetic; the corpora in 002; P5-16's net (006); the critic in 5a-1 |
| R4 | A client that stops reading freezes the UI; a client that writes a burst without reading **deadlocks** with the server (4 KiB pipes for native Windows python) | R-FLOW documented; `fvclient.py` reads on a thread, `fv_batch` in bash; the deadlock case in 011; Q9 for a non-blocking server; `/dev/null` for write-only clients |
| R5 | The client writes to the terminal and garbles the UI | documented; the server's own stderr buffered (P4-6) |
| R6 | Ctrl+C kills the client too | Q5; python / bash clients can trap it |
| R7 | Re-entrancy: a command inside a nested or foreign loop changes state that loop relies on | the server's exec stack and marks per loop (P5-6, P5-8), commands only in the server's own loops (P5-15), only at quiescent points, `close` only of the top modal, the queue stopped after it; 005 + the critic in 5b-1 |
| R8 | A coprocess started from an interactive prompt stops on SIGTTOU | documented (P4-12) |
| R9 | Windows timer granularity (15.6 ms) in key → event and in every timed wait | measured; Windows tracked as ratios (D20) |
| R10 | The orphaned server after the client's death briefly owns the terminal next to the shell's prompt | ≤ one quiet poll + the restore (0.16–0.55 s measured); documented |
| R11 | Python on Windows: text pipes, paths | CR dropped; binary pipes recommended; `cygpath -w` in the example |
| R12 | Values of very long lists in one line exceed the 65 536-character cap | `items ID add` in pieces; `value` of a list is indexes, not texts |
| R13 | A scripted client deadlocks itself on the foreign-loop rule: `press kbF10` then `set …` then `press kbEsc` — the `set` waits for the menu, the `kbEsc` waits behind the `set` | `blocked SEQ set menu` tells it at once; a later `quit` and stdin's end still work; the reference shows the right order (keys that end a loop before other commands); a terminal user can close the menu |
| R14 | The loop detection reads private frame names (`FUNCNAME`): a rename in fv.views / fv.menus breaks it silently | test 001 pins the names; the fv.views loop stack of §4.5 is the fallback |
| R15 | Native Windows python cannot give the server a terminal under mintty (probed) and maybe not in a console (L1) | headless works everywhere; MSYS2 / Cygwin python works on their ptys; `fvclient.py` names the ways out; Q8 |

---

## 12. Owner questions

### Q1 — The command's name

A python program starts the UI:

* **(a) `fvserve`** (unit `fv.serve`, PLAN §3's placeholder): `subprocess.Popen(['fvserve'], …)`;
  a bash script: `coproc FV { fvserve; }`.
* **(b) `fvui`** (unit `fv.ui`): `coproc FV { fvui; }` — shorter, says "a UI"; `fv.ui` as a unit
  name reads like "the UI unit" of the family, which it is not.
* **(c) `fvctl`** (unit `fv.ctl`): "control"; next to `systemctl` / `kubectl` it suggests a
  controller of a running service, the opposite direction.

A web search found no command or package named `fvserve` or `fvui`. **Recommendation: (a)
`fvserve`** — the name PLAN already uses, the `fv*` family next to `fvdlg`, and "serve" says it waits
for requests.

### Q2 — Empty fields on the wire (finding F-P5-1)

D42 says bash reads a line with `IFS=$'\t' read -r -a`. A probe shows that this **drops empty
fields** (TAB is IFS white space): the user clears the name field, the server writes
`changed⇥login⇥user⇥` and a bash client reads `changed login user` — fine at the end — but
`set⇥title⇥⇥5` (an empty title, then a number) reads as `set title 5`.

* **(a) Empty fields allowed; bash readers use a split loop.** The wire stays exactly D42; the bash
  helper (`fvclient.sh`) splits with a 4-line parameter-expansion loop instead of the one-liner;
  python's `split('\t')` is exact anyway. A bash client that uses the one-liner by itself gets
  shifted fields whenever a value is empty.
* **(b) The empty string is written `\-` (recommended).** One more escape: no field is ever empty
  on the wire, so `IFS=$'\t' read -r -a` is exact in both directions; `\-` is a field holding a
  backslash, so it goes through the same unescape as `\t` (`changed⇥login⇥user⇥\-`). The server
  also understands a real empty field in a command (it splits with the loop), so a client that
  forgets it still works.
* **(c) A placeholder only from the server**: events use `\-`, commands may hold real empty
  fields. Asymmetric: two rules to document.

**Recommendation: (b)** — it keeps D42's promise (any language joins on TAB, bash reads with one
`read`) for the cost of one escape that every reader already handles.

### Q3 — The scope of the v1 command set

* **(a) Minimal**: windows, dialogs, text, label, input, button, check, radio, list; values;
  show / exec / close; `dlg`; `sync` / `quit` and the test commands. A client wanting an F-key
  bar draws its own hint text.
* **(b) (a) + the status line and the menu bar (recommended)**: `status '~F2~ Save' kbF2 cmSave
  '~Alt+X~ Exit' kbAltX cmQuit` and `menubar sub '~F~ile' item '~O~pen' F3 kbF3 cmOpen 1001 end …`
  — the word lists fv.menus already takes; each item comes back as `command⇥\-⇥cmOpen⇥\-`.
  ~60 lines more.
* **(c) (b) + a canvas**: `canvas ID PARENT X Y W H` and `draw ID X Y TEXT [COLOUR]` — the client
  paints a view cell by cell (a chart, a custom list). ~150 lines more and a palette grammar; the
  first thing that makes the protocol a drawing API.

**Recommendation: (b)** — menus and the status line are D22 / D23's v1 classes and the P6
two-panel viewer wants them; the canvas waits for a user who needs it.

### Q4 — Modal and modeless

A login dialog with OK / Cancel:

* **(a) Modal only** (`exec`): the client sends `exec⇥login` and waits for one line
  `result⇥login⇥cmOK⇥user⇥bob⇥…`; while it runs, the keys go only to it (FV's ExecView). No
  side-by-side windows the user can switch between.
* **(b) Modeless only** (`show`): OK arrives as `command⇥login⇥cmOK⇥ok`; the client reads the values
  (`getall⇥login`) and sends `close⇥login`. Several windows at once (F6 switches), but every form
  needs the extra round trip.
* **(c) Both (recommended)**: `exec` for forms and questions, `show` for panels and tool windows;
  the examples use `exec`.

**Recommendation: (c)** — both are FV's (D1 keeps both loop styles). **The cost, restated (M6)**:
rev 1 said "the prototype already runs" the re-entrant queue; the critic showed that run was wrong
(duplicate `key` lines, commands after `quit`, a hang, commands inside menus and drags). What (c)
really costs is everything modal needs on top of modeless: the server's exec stack, the marks per
server loop (P5-6), the end-of-input unwinding of `quit` / EOF (P5-11), the `close` / `show` /
`focus` rules under a modal (M3), and the foreign-loop rule (P5-15, which modeless needs too: menus
and drags exist without any `exec`) — about 120 lines in stage 5b-1 with its own critic, plus 005.
Rev 2's prototype now does all of it and passes the critic's probes (Appendix A.2). (b) alone
would save ~80 of those lines but make every form a two-step exchange; (a) alone saves nothing of
the foreign-loop rule.

### Q5 — Ctrl+C

The user presses Ctrl+C while a python client's form is shown:

* **(a) An interrupt for everyone** (every fv program and fvdlg today: `intr` stays on): the terminal
  sends SIGINT to the foreground group — the server restores the terminal and exits 130, the python
  client gets `KeyboardInterrupt` (a bash client dies unless it traps INT).
* **(b) A key**: the server turns `intr` off; the client gets `key⇥login⇥user⇥kbCtrlC⇥\-` and
  decides (quit, ask "really?"). A client that hangs can then be stopped only from another window.
* **(c) (a) by default + `--fv-ctrl-c key`** for clients that want (b).

**Recommendation: (c)** — the same behaviour as every other fv program by default, and the option
for applications that use Ctrl+C themselves.

### Q6 — Which keys become `key` events

The user presses F5 (nobody takes it) and types `abc` into an input line:

* **(a) Only keys no view took** (recommended default): `key⇥main⇥\-⇥kbF5⇥\-`; the letters go into
  the line and produce `changed⇥main⇥q⇥abc`. Quiet; F-keys and shortcuts reach the client.
* **(b) Every key**: four `key` lines plus the `changed` — a line per keystroke, the client sees
  everything (a key logger view), but every client has to filter.
* **(c) (a) + an opt-in per window**: `keys⇥main⇥all` gives (b) for that window only.

**Recommendation: (a), with (c)'s opt-in if it stays under ~20 lines in 5a-4** — the default fits FV
(a handled key is consumed), the opt-in serves the rare client that wants raw keys.

### Q7 — When `changed` is written

The user types `secret` quickly into the password line:

* **(a) Once per burst (recommended)**: when no key is queued — one `changed⇥…⇥secret` for a fast
  typist or a paste, one per key for a slow one; always before that window's `command` / `result`.
* **(b) After every key**: six lines (`s`, `se`, … `secret`); simplest to explain, the most lines.
* **(c) Never by itself**: values only in `result` / `closed` / `getall` (and `get`); no live
  updates (a live search field cannot work).

**Recommendation: (a)** — the latest value is never missed, live updates work, and bursts do not
flood a slow client (P5-12).

### Q8 — The examples shipped with P5

* **(a) A form in bash and in python (recommended)**: `form.sh` / `form.py` (§10.2), both headless in
  test 013 (the python one SKIPs without python).
* **(b) The form in bash only**: python stays in the docs as the §1.7 snippet.
* **(c) (a) + the two-panel viewer** (P6's other example) now: a viewer of two lists with a menu and
  a status line — more to build in P5 (~200 lines), less in P6.

**Recommendation: (a)** — the point of face B is "any language", so one non-bash client ships with
it; the viewer stays in P6 as PLAN says.

**What happens with python on Windows** (M4, §3.2): `form.py` works headless everywhere (test 013,
CI), on Linux and macOS with a terminal, and with MSYS2's / Cygwin's own python on their terminals
(probed: MSYS2 python3 drew the form on an MSYS2 pty). **Native Windows python under mintty cannot
give the server a terminal** (probed: no controlling terminal across a native process; the server
exits 255 before `hello`). For a Windows console (Windows Terminal, conhost) the owner's check L1
decides, before 5c:

* **L1 passes** (the form draws in Windows Terminal / conhost with native python): `form.py`'s
  header says "Windows: in Windows Terminal or conhost; not under mintty — use MSYS2's python
  there"; nothing else changes.
* **L1 fails**: (a) still ships, unchanged in code. `form.py`'s header and the README say "on
  Windows use MSYS2's or Cygwin's python3 (or WSL); native Windows python works headless only";
  `fvclient.py` turns the server's exit 255 before `hello` into `FvNoTerminal` with exactly that
  message (tested in 011); the Git-bash CI row still runs 011 / 013 headless with native python.
  Making native python work would need the server to open the console itself (a different
  terminal path in fv.video) — out of P5's scope, noted for later.

So the choice between (a), (b), (c) does not depend on L1; only `form.py`'s Windows note does.

### Q9 — Flow control: what the server does when the client does not read (new, H4)

The situation: a python client on native Windows (pipes of 4 096 bytes) shows a list and, before
it reads anything, sends 300 `get` lines to read every row's value; the replies (300 × ~60 bytes =
18 KB) do not fit the server → client pipe. A second case: a client that reads events only every
few seconds while the user types fast (a `changed` and a `key` line per burst).

* **(a) Block (recommended; rev 1's P5-12)**: the server's `printf` waits until the client reads.
  In the first case, after ~4 KB of replies the server stops (the UI freezes too: no keys are
  read), the client's `write` of the remaining `get` lines then fills the other pipe and blocks:
  **both hang** (reproduced, §5.4) — unless the client follows R-FLOW (a reader thread: the
  shipped `fvclient.py` does; 2 000 `get`s in 0.94 s). In the second case the UI pauses while
  the pipe is full and resumes when the client reads; nothing is lost. Cost: 0 lines, 0
  processes; the rule must be documented and the helpers must follow it.
* **(b) Spool with a cap**: the server never blocks on stdout. bash has no non-blocking write and
  no way to know a pipe is full, so the server writes into a file and a **forwarder process**
  (started at launch; `tail -c +1 -f`-like, ~40 lines of bash or one `cat` loop) copies it to the
  client; past a cap (say 8 MiB) the server stops writing and treats the client as gone (exit 3).
  First case: no hang, the replies wait in the file until the client reads them. Second case: the
  UI never pauses. Cost: +1 process per session (on Windows ~30–60 ms to start, ~5–15 ms more
  per event batch through the file), a temporary file and its cleanup on every exit path
  (SIGKILL leaves it), a forwarder that must die with the server, ~120 lines + tests.
* **(c) Overflow event**: (b), but past the cap the server drops `key` / `changed` / `click`
  lines (never `result`, `closed`, `answer`, `value`, `sync`, `error`, `bye`) and, when the
  client catches up, writes `overflow⇥N` (N lines dropped) so it can re-read with `getall`.
  First case: as (b). Second case: a client 10 s behind gets `overflow⇥37`, then current events.
  Cost: (b) + ~40 lines + a rule about which events may be dropped; breaks "no event is ever
  dropped".

**Recommendation: (a)** — every bash-to-bash pipe already holds 64 KiB, only native Windows python
has 4 KiB, and the deadlock is a client mistake that the shipped helpers cannot make (thread /
batches) and test 011 demonstrates. (b) / (c) add a process and a temporary file to every session
to protect clients that ignore a one-sentence rule. **Revisit** if a real client hits it: (b) can
be added later as an option (`--fv-spool`) without changing the protocol.

---

## Appendix A. Probes and prototype (`scratchpad/p5/proto/`)

### A.1 Revision 1's probes

| file | what |
|---|---|
| `fvserve.sh` | the prototype server (§0 intro; rev 2 since 2026-12-05); `FVS_LOCK=1` holds the screen update over a batch, `FVS_BENCH=N` times the per-wake / per-command parts, `FVS_DEBUG=1` traces the hook (with the loop kind), `FVS_STATUS=1` / `FVS_MENU=1` the status line and a menu, `FVS_CAP=N` the line cap |
| `t1.cmds`, `t2.cmds`, `t0.cmds` | headless command files (a form with typed keys; a nested `exec`; errors) |
| `split_probe.sh [N]` | §1.6 / F-P5-1: five ways bash splits a line, with empty fields, and their cost |
| `lat_probe.sh IDLE N SECS` | §4.3: a coprocess client, keys through a FIFO → `cat` → a pipe; command → frame, key → event, key → changed, 1000 commands, idle CPU |
| `idle_ref.sh TIMEOUT SECS` | the idle cost of the bare timed reads |
| `pty_probe.sh keys\|kill [N]` | §0.1 item 2: script(1) runs on MSYS2, Cygwin, Linux (the client killed: `kill`) |
| `client.py BASH SERVER [text]` | §1.7: the python client, binary and text pipes |
| `start_probe.sh` | launch → `hello`, the pipe capacity |
| `fdtest.sh` | F-P5-3: `-e /dev/fd/N` on a FIFO, a process substitution, a file |

Raw numbers not in the tables:

* **F-P5-1**, `split_probe.sh`: the line `set⇥w1⇥⇥x⇥` → `IFS=$'\t' read -a`: 3 fields `[set][w1][x]`;
  the loop and `mapfile -d` 5 fields; TAB→US + array assignment 4 (the trailing empty lost); a
  leading empty field lost by `read -a`. Cost per 6-field line, Git-bash: `read -a <<<` 124–146 µs,
  loop 56–61, `mapfile <<<` 131–147, TAB→US 18–20, loop + unescape 90–92; Linux VM: 52, 73, 59, 24, 118.
* **F-P5-2**: `dialog⇥d9⇥a[$(touch PWNED)]⇥10⇥T` → the file `PWNED` created by the prototype (it
  computed `$(( (FV_SCREEN_W - w) / 2 ))` with the field unchecked).
* **F-P5-3**, `fdtest.sh`, all three Windows runtimes: FIFO fd `-e` no / dup yes; process substitution
  `-e` yes; file `-e` yes.
* Per-wake / per-command parts (`FVS_BENCH=200..300`, in-process, µs, Git-bash / Linux VM):
  `fv.keyboard.getKeyEvent 0` 143–161 / 151, `fv.drivers.getEvent 0` 257–264 / 309,
  `fv.app._progGetEvent app 0` 386 / 451, through the override 1226–1244 / 1504, `read -t 0` 15–23 /
  17, the value check 21–28 / 25, `_showNow` 21–31 / 31, `split` 51 / 78, an event `out` 55 / 89,
  `set` text 1302 / 1792, `set` input 1899 / 2646, `get` 241 / 310, an unknown command 202 / 248.
* The 1000-command batch, Git-bash laptop: 2.68 / 2.80 s (poll 0.05 / 0.2), with the screen held over
  the batch 2.34 / 2.50 s; before the `more` rule 3.5 / 6.3 / 10.7 s (poll 0.05 / 0.2 / 0.5). Linux VM
  (before the `more` rule): 3.38–3.59 s.
* pty runs (script(1)): MSYS2 key → event 6.6, 13.9, 12.9, 10.9, 9.5, 7.4, 8.1, 8.4 ms; Cygwin 11.1,
  15.5, 14.7, 12.8, 11.1, 9.3, 8.2, 14.1 ms; Linux VM 8.8, 10.7, 8.5, 8.5, 7.5, 8.5, 5.9, 5.5, 5.2,
  5.7 ms; the client SIGKILLed → the server gone: MSYS2 301 / 357 ms, Cygwin 552 ms, Linux VM 163 ms;
  every run: client rc 0 (keys) / 137 (kill), server rc 0, `stty -g` equal, one `?1049h` and one
  `?1049l`. Environment note: MSYS2 and Cygwin must run with their own `PATH` (`env PATH=/usr/bin`)
  — with Git-bash's `PATH` their bash finds Git's `stty`, which cannot drive their pty
  ("'/dev/tty' is not a terminal stty can drive"); Cygwin's `env.exe` started from Git-bash needs
  `MSYS_NO_PATHCONV=1`, or Git-bash rewrites `/usr/bin/bash` to its own bash.
* Python: Windows 3.13.7 → `C:\bin\Git\usr\bin\bash.exe`: `sync` round trip 0.7 (0.7–2.4) ms binary,
  0.7 (0.7–2.2) text; `quit` → `bye` 15–16 ms. Linux VM 3.13.5: 1.1 (1.0–2.0) / 1.1 (0.7–2.0) ms,
  `bye` 23 ms. The prototype's first version hung there for 100 s: after `quit` its stdin wait was
  a blocking read, and python kept stdin open (P5-11's "no further read").
* ~~Pipe capacity 11–16 KB~~ — wrong (a slow writer that reopened the pipe per line); corrected in
  A.2 / §5.4: 64 KiB, 4 KiB for native Windows python.
* Launch → `hello` (headless, image hit, Git-bash laptop): 236, 234, 218, 226, 224 ms.
* No stray processes after the probes: `ktests/tools/strays.sh list --all` (Git-bash, MSYS2) and
  `strays_win.ps1` clean; the lab VM checked with `pgrep` and powered off.

### A.2 Revision 2: the critic's probes re-run, and the new probes

Files: the critic's `p5/critic/` (`dup.cmds`, `q.cmds`, `q2.cmds`, `drag.cmds`, `pipecap.sh`,
`pycap.py`, `abort.sh`, `neg.sh`, `unset_inj.sh`); rev 2's `p5/proto/r2/` (`num.cmds`, `cap.cmds`,
`part_probe.sh`, `menu.cmds`, `drag2.cmds`, `blocked.cmds`, `nest.cmds`, `close.cmds`, `eof.cmds`)
and `p5/proto/` (`pycap2.py`, `fvclient.py`, `deadlock_probe.py`, `tty_client.py`, `pty_py.sh`). All
headless with `bash fvserve.sh --fv-headless < FILE` on Git-bash 5.3.15 unless marked; ⇥ = TAB.

**The critic's command files against the fixed prototype** (rev 1's output in brackets):

```
== dup.cmds  (dialog d1, dialog d2, press kbF5, exec d1, press kbEsc, exec d2, press kbEsc, sync s1, quit)
hello⇥fvserve⇥1⇥80⇥24
key⇥kbF5⇥\-                 [rev 1: this line twice, the second before result d2]
result⇥d1⇥cmCancel
result⇥d2⇥cmCancel
sync⇥s1
bye
== q.cmds  (dialog d1, exec d1, quit, dialog after, sync afterquit)
hello⇥fvserve⇥1⇥80⇥24
result⇥d1⇥cmCancel          [rev 1: sync afterquit answered, result d1 cmQuit, then a hang, no bye]
bye
== q2.cmds  (dialog d1, quit, dialog d1 X, sync afterquit)
hello⇥fvserve⇥1⇥80⇥24
bye                         [rev 1: error 3 id-in-use d1, sync afterquit, bye]
== drag.cmds  (dialog d1, show d1, press kbCtrlF5, press kbLeft kbLeft kbEnter, sync s, quit)
hello⇥fvserve⇥1⇥80⇥24
key⇥kbCtrlF5⇥\-             (no status line in this run: Ctrl+F5 is nobody's key; with
sync⇥s                       FVS_STATUS=1 it starts dragView, see drag2 below)
bye
```

**Foreign loops** (`FVS_STATUS=1 FVS_MENU=1`; the loop kinds from `FVS_DEBUG`'s trace):

```
== menu.cmds  (dialog d1, text lbl, show d1, press kbF10, sync in-menu, get lbl,
               press kbEnter kbEnter, set lbl after, sync b, get lbl, quit)
hello⇥fvserve⇥1⇥80⇥24
sync⇥in-menu                (ran in the menu bar's loop: loop=menu)
value⇥lbl⇥hi                (ran in the menu's loop)
command⇥\-⇥cmOne⇥\-          (the submenu's choice, back in the server's loop)
sync⇥b                      (the set ran after the menu closed)
value⇥lbl⇥after
bye
== drag2.cmds (… show d1, press kbCtrlF5, sync in-drag, get lbl, press kbLeft kbLeft kbEnter,
               set lbl after, sync b, get lbl, quit)
hello⇥fvserve⇥1⇥80⇥24
sync⇥in-drag                (loop=drag: fv.views._dragNext)
value⇥lbl⇥hi
sync⇥b                      (no key lines for the arrows: no marks in a foreign loop)
value⇥lbl⇥after
bye
== blocked.cmds (… show d1, press kbCtrlF5, set lbl x, press kbEnter; then stdin's end)
hello⇥fvserve⇥1⇥80⇥24
blocked⇥5⇥set⇥drag          (the set waits; kbEnter is behind it — R13)
bye                         (stdin's end with a blocked head: quit)
```

**Modal rules, `close`, stdin's end:**

```
== nest.cmds (dialog d1, dialog d2, input in d1, exec d1, exec d2, exec d1, show d1, focus in,
              close d1, sync x, quit, sync never)
hello⇥fvserve⇥1⇥80⇥24
error⇥6⇥already-modal⇥d1
error⇥7⇥modal⇥d1
error⇥8⇥not-in-modal⇥in
error⇥9⇥not-top-modal⇥d1
sync⇥x
result⇥d2⇥cmCancel          (quit: the innermost first)
result⇥d1⇥cmCancel
bye                         (sync never: dropped)
== close.cmds (dialog d1, exec d1, close d1, sync after, get d1, quit)
hello⇥fvserve⇥1⇥80⇥24
result⇥d1⇥cmCancel
closed⇥d1                   (before the next reply; the first rev 2 run answered sync after
sync⇥after                   and get d1 inside the ending loop, before result: fixed)
error⇥5⇥unknown-id⇥d1
bye
== eof.cmds (dialog d1, exec d1; then stdin's end)
hello⇥fvserve⇥1⇥80⇥24
result⇥d1⇥cmCancel
bye
```

**Numbers (H1)** — `num.cmds`, every line a bad field except the `0010`; no `PWN*` file afterwards:

```
error⇥1⇥bad-number⇥W 'a[$(touch PWN1)]'      error⇥9⇥bad-command⇥$(touch PWN3)
error⇥2⇥bad-number⇥W -5 not in 4..80         error⇥10⇥bad-number⇥FLAGS 99 not in 0..15
error⇥3⇥bad-number⇥W '1000000'               error⇥11⇥bad-key⇥kb$(touch PWN4)
error⇥5⇥bad-number⇥X -1 not in 0..998        error⇥12⇥bad-text⇥a control character: use press
error⇥6⇥bad-number⇥W 0 not in 1..999         error⇥13⇥bad-id⇥$(touch PWN5)
error⇥7⇥bad-number⇥MAXLEN 0 not in 1..65535  error⇥14⇥bad-id⇥a[$(touch PWN6)]
error⇥8⇥bad-number⇥MAXLEN 'a[$(touch PWN2)]' error⇥15⇥bad-number⇥MAXLEN -0 not in 1..65535
                                             error⇥16⇥bad-number⇥MAXLEN '+5'
(line 4, `dialog d 0030 08`, and line 17, MAXLEN `0010`, built normally; `get i` → value⇥i⇥\-)
```

The critic's `abort.sh` (`f() { y=$(( 10#$x )) … }; f; echo "after f on same line"` with `x=-5`):
the error line, then `next top-level line`, then the EXIT trap — "after f on same line" never
printed. `neg.sh`: `10#-5` and `10#-0012` are errors, the sign split gives `-12`.
`unset_inj.sh`: `unset "A[$k]"` created its file, `unset 'A[$k]'` and `${A[$k]}` did not.

**The line cap (M1)** — `cap.cmds` = a 150-character line, `sync a`, a 100-character line, `sync b`,
a 70 000-character line, `sync c`: with `FVS_CAP=100` → `line-too-long` (1), `sync a`,
`unknown-command` (3: exactly 100 characters pass), `sync b`, `line-too-long` (5), `sync c`, `bye`;
with the default 65 536 → only line 5 refused; the whole file in 371 ms (launch included).
`part_probe.sh` (a line in two halves 0.5 s apart, 5 rounds): reply 1–3 ms after the second half
headless (the blocking read); 16–203 ms with a live key fd at a 0.25 s timeout and 32–49 ms at
0.05 s (the idle wait, as any line).

**Pipes (H4)** — `critic/pipecap.sh` (bash → bash, 1 KiB chunks): 63 and 64 KiB written in 4 ms,
65 KiB blocks ~2 s, on Git-bash 5.3.15 and Cygwin 5.2.21. `pycap2.py` (128-byte lines, 2 s / 1 s
without reading): native Windows python 3.13 ↔ Git-bash bash **4 096 / 4 096** bytes (child →
python, python → child); MSYS2 python3 3.12 ↔ MSYS2 bash **65 536 / 65 536**. `critic/pycap.py`:
4 096. `deadlock_probe.py`: the table of §5.4 (native N = 2 000: deadlock after 4 608 bytes, threaded
0.94 s; MSYS2 N = 2 000: no deadlock, threaded 1.84 s; MSYS2 N = 20 000: deadlock after 67 584
bytes, threaded 18.52 s).

**Python on a pty (M4)** — `pty_py.sh PY` runs `tty_client.py` inside script(1) (100×30): it
starts `bash -c 'exec 3<>/dev/tty'` as a probe, then the non-headless prototype through
`fvclient.py` (dialog, input, show, `sync`, `quit`).

```
MSYS2 python3 → MSYS2 bash (MSYS2 pty):   probe: tty ok | /dev/pty0 | OSTYPE=cygwin
                                          hello 100 30 after 557 ms, sync built, bye, server rc 0
                                          stty_same=yes, ?1049h=1, typescript 10 724 bytes
native python 3.13 → MSYS2 bash (MSYS2):  probe: /dev/tty: No such device or address | tty FAIL
                                          the server: "fvserve: no terminal", rc 255, no hello
native python 3.13 → Cygwin bash (Cygwin): the same
native python, FV_TTY=/dev/pty0 given:    the pty opens by name ("named-ok", stty size 30 100),
                                          but fv.video: "stty cannot set raw mode on '/dev/pty0'",
                                          rc 255
```

**Costs** (`FVS_BENCH=300`, Git-bash, µs): the loop detection `loopinfo` 48, the number check 37,
`split` 69, `out` 61, `set` text 1 427, `set` input 1 932, `get` 350 (battery; rev 1's 1 302 /
1 899 / 241 on another run). `lat_probe.sh` with rev 2's prototype: command → frame 33 ms median at
0.05 s (15–66; 47 in a noisy run), 190 ms at 0.25 s; key → event 15 ms; 1000 commands 2.74–2.96 s;
idle CPU 63–423 ms per 4 s at 0.05 s (the battery's noise: rev 1's 8 s figure stands), 16 ms per
4 s at 0.25 s.

Strays: at the end `strays.sh list --all` (Git-bash and MSYS2) and `strays_win.ps1` clean. Three
kinds of my own leftovers were found and killed on the way: a hung MSYS2 `pycap2.py` and a hung
MSYS2 `deadlock_probe.py` (the same bug in their first versions: the child's stdin never closed),
and the `sleep` keepers of `part_probe.sh`'s key fd. The VM was not used in rev 2.
