# fv — a Free Vision-style text UI library for bash (kcl/fv.*)

**Status:** P0–P2 done and on main (2026-11-18); D21 done; **P3 done** (stages 3a-1 … 3g,
2026-11-22) except the deferred speed stages 3v-2…3v-5 (owner, 2026-11-21); **P4 in progress**
(design [`P4_DESIGN.md`](P4_DESIGN.md), owner answers D32–D39 2026-11-22; stages 4a-1 → 4a-2 →
4b → 4b-L → image plan → 4d → 4e). **P5** (face B, `bin/fvserve`; design [`P5_DESIGN.md`](P5_DESIGN.md),
D43): stages 5a-1 … 5c-3 done (2026-12-09); the live check 5-L done 2026-12-10 ([`live/RESULTS_2026-12-10.md`](live/RESULTS_2026-12-10.md): 17 OK, 2 conhost FAIL (findings D fixed, E a conhost defect, documented), step 48 Linux over ssh OK; findings C-G closed). **Ledger:** [`fv_ledger.json`](fv_ledger.json)
(single source of truth for status).

Owner request (2026-11-07): a set of windowing classes that other scripts can use, with
the API modelled on Free Vision. Before the plan, the owner asked for measurements on a
prototype. The spike (2026-11-08) answered GO under five design rules. Then kklass round K
made a method call 1.8× faster (kklass 0.1.1). This plan uses the numbers from both.

Sources:

* Free Vision: `C:/projects/fpc-trunk/packages/fv/src` (code in the `.inc` files).
* FPC console RTL (Video, Keyboard, Mouse): `C:/projects/fpc-trunk/packages/rtl-console/src/inc`.
* Spike: session scratchpad `tui_spike/`, which holds REPORT.md, the prototype layers, the
  bench and the key table. Copy whatever a phase needs into the repository; the scratchpad
  is temporary.

## 1. Owner decisions

| # | Date | Decision |
|---|---|---|
| D1 | 2026-11-08 | **API model = Free Vision**: TView/TGroup/TWindow/TProgram, `HandleEvent` with phases, commands, `Draw`/`DrawView`, `Execute` for modal views. FV has both loop styles: `TProgram.Run` with overridden `HandleEvent`, and a public `GetEvent`. Both are kept. |
| D2 | 2026-11-08 | **Measure on a prototype before the plan.** Done: the spike, then kklass round K. |
| D3 | 2026-11-08 | **Lives in kcl units.** |
| D4 | 2026-11-08 | **v1** = L0–L3 + one-shot dialogs (face C) + the protocol utility (face B). The file manager comes after v1. |
| D5 | 2026-11-08 | **Wide characters are supported in v1**: CJK and emoji take 2 columns, combining marks 0. |
| D6 | 2026-11-08 | kklass call-path round first (K0–K4 done, K5 dropped, K6 rejected). It ran in parallel; L2 waited for it. Merged and released in 0.1.1. |
| D7 | 2026-11-09 | **Unit names carry the prefix `fv.`**: `uses fv.views, fv.dialogs`. Generic names such as `app` or `views` stay free for user units. |
| D8 | 2026-11-09 | **Mouse in v1**: a click focuses a window, selects a list row or presses a button; the wheel scrolls. |
| D9 | 2026-11-09 | **P0 starts without the owner's real-terminal runs.** A ready terminal-check script with English instructions is part of P0; the owner runs it when convenient. |
| D10 | 2026-11-09 | **256 colours from v1** (open item O6): a palette entry holds a foreground and a background index 0–255 (SGR `38;5;N` / `48;5;N`); terminals with fewer colours (Linux console, `TERM` without 256) get the nearest of the 16. |
| D11 | 2026-11-09 | **Non-UTF-8 locale** (open item O4, choice a): unit functions switch to `C.UTF-8` locally; when the system has no UTF-8 locale at all, ASCII mode (`+-|` frames, `?` for non-ASCII) is the fallback. |
| D12 | 2026-11-09 | **Terminal check automated on Windows** (owner request): a driver injects real keyboard/mouse input (`SendInput`) into each terminal window and syncs with termcheck; live runs only in a slot the owner agrees to. |
| D13 | 2026-11-10 | **Reader process on Cygwin-family runtimes** (finding W-1, owner choice a): on Git-bash, MSYS2 and Cygwin, fv.video starts a background reader without a WINCH trap that reads the tty and forwards bytes through a pipe; fv.keyboard reads the pipe. Under ConPTY a WINCH trap + `read -t` on the tty hangs intermittently on resize. Linux, macOS and BSD read the tty directly. The reader ends with the TUI on every exit path. |
| D13a | 2026-11-10 | **D13 amendment (live check, Windows Terminal + conhost, 30 rapid resizes, Git-bash 5.3.15):** a reader that does a timed `read -t 0.5` on the tty while ignoring WINCH hung 5/5 in Windows Terminal (its timeout counter froze mid-resize, then the main shell hung too) — the hang is the timed tty read itself (most likely the MSYS console select() with resize records), not the trap. A **blocking** one-byte reader plus a **watchdog** process that does timed reads only on a pipe from the owner (end of file or owner gone → it kills the reader) ran clean: WT 5/5, conhost 3/3, all 30 WINCH delivered, the watchdog polled throughout; at close the watchdog got end of file and stopped the reader; kill -9 of the owner mid-resize 2/2: everything gone within 2 s. fv.video: the reader never does a timed tty read; the watchdog (`__FV_VI_POLL`, default 0.5 s) ends it; two extra processes while the TUI is on. |
| D14 | 2026-11-11 | **VS16 after a narrow base = 2 cells** (P1b question Q3, owner choice a): `❤️` (U+2764 U+FE0F) and keycaps such as `1️⃣` take 2 cells, as Windows Terminal and mintty draw them (glibc says 1). A terminal that draws such a cell narrow shows one blank cell after it; the rest of the row stays aligned. Scope (1b): only an Extended_Pictographic narrow base or a keycap base widens; a letter + VS16 stays 1 cell. |
| D15 | 2026-11-11 | **Full resync in the frame** (P1b question Q4, owner choice a): after every wide or cluster cell the frame sends the cursor column (CHA `ESC [ n G`), and emoji-like cells (wide markers, class y) are pre-blanked, so a terminal whose width table disagrees garbles only that cell and never leaves stale text (a 40-character CJK line: about +200 bytes, +0.1 ms). |
| D16 | 2026-11-16 | **FV non-virtual methods: both spellings** (P2 Q1, owner choice): plain functions `fv.views.*` are the implementation (fast paths, Draw/HandleEvent bodies); TView/TGroup get thin kklass method aliases for set-up code (`desk.Insert win1`, `$this.DrawView`), but **no `Delete` alias** (FV `Delete` vs kklass `.delete` would differ only in case): removal is `fv.views.delete G V`. |
| D17 | 2026-11-16 | **Redraw only what changed** (P2 Q2, owner choice): the framework's own focus, z-order and bounds changes redraw only the changed parts (Tab 12.0 ms vs 25.3 ms FV-exact at 80x24); user `fv.views.lock`/`unlock` keep FV's meaning (a group marked while locked is redrawn once at 0); `lockScreenUpdate`/`unlockScreenUpdate` only hold back the terminal update. |
| D18 | 2026-11-16 | **First paint counted from `Run`** (P2 Q3, owner choice): `initScreen` belongs to start-up; P2 gate = P2's own scene <= 15 ms on Git-bash 80x24; the bench prints `paint` and `paint+init`; the two-panel list scene (~16-17 ms) and the native rows stay under F-1 for P3 and a later fv.video step; palette caching goes into stage 2a. |
| D19 | 2026-11-16 | **kklass friend contract** (P2 Q4, owner choice): the kklass book documents `${inst}_class`, `${inst}_data[F]` (reads and the allowed writes), `${CLASS}_class_method_owner` and the dispatcher names as friend tables (format, set -u behaviour), pinned by one kklass test; no helper functions, no runtime cost. |
| D20 | 2026-11-18 | **P2 timing gate on Linux CI** (owner): measured on the GitHub CI Linux rows with the `fvviews` bench; first paint with cold palettes; Tab = the full F6 path (key, status line, cmNext); Windows rows tracked as ratios to Linux, not blocking. Supersedes D18's "Git-bash 80×24". |
| D21 | 2026-11-18 | **Deep performance round before P3** (owner): the per-event path (read, routing, the app's HandleEvent override), flush splitting (R2) and fv.video's write path for big screens (R9). Design stage first, then implementation with a critic; numbers on CI. |
| D22 | 2026-11-20 | **Menus in v1, full** (P3 Q1 = O3): TMenuBar + TMenuBox + submenus (+ TMenuPopup), F10 / Alt+letter, the status line shows the current item's hint. |
| D23 | 2026-11-20 | **The menu bar only on request**: without a menu nothing changes (no top row); an application that wants one overrides `InitMenuBar` or calls `fv.menus.menuBar`, then row 0 is the bar. Documented deviation from FV (app.inc:958-964 always creates an empty bar). |
| D24 | 2026-11-20 | **Paste and clipboard**: bracketed paste (one `cmPasteText` event) + an internal clipboard + copy to the system clipboard via OSC 52; the terminal key table in P3_DESIGN §4.5. |
| D25 | 2026-11-20 | **Lists in a plain window get a friendly built-in default** (yellow on blue, focused row blue on grey); in a dialog CListViewer as FV. Documented deviation. |
| D26 | 2026-11-20 | **A `Marks` field for multi-select** (an associative array the built-in Draw reads; no per-row IsSelected dispatch). |
| D27 | 2026-11-20 | **Cursor shape by mode** (underline insert, block overwrite; `ESC [ 0 q` at exit restores the terminal's default shape, not a shape the shell set). |
| D28 | 2026-11-20 | **Input history (FV THistory) in v1**: its own stage 3h, new unit fv.histlist. |
| D29 | 2026-11-20 | **For P4, in P3**: password mode (a mask character in TInputLine) and long checklists through a list with `Marks`. |
| D30 | 2026-11-20 | **Hot keys with any keyboard layout, option (c)** (P3 Q7): typed character first, then the base-layout key from the kitty keyboard protocol, then layout tables generated from xkeyboard-config (`FV_KBD_LAYOUT` / locale / per-script default); stage 3L. win32-input-mode only later, as an opt-in after a live check. |
| D31 | 2026-11-20 | **One list speed target for every kind of text** (P3 Q8 = a): PgDn <= 8 ms CI Linux 80x24 on fresh pages for ASCII, Cyrillic and CJK names; the two-panel list scene's first paint (F-1) <= 15 ms CI with real lists; an extra fv.video speed stage 3v after 3b. All P3 timing on GitHub CI (perf branches, same-run A/B); laptop numbers are estimates only. |
| D32 | 2026-11-22 | **Flag set = compatible flags + extras** (P4 Q1 = c, closes O2): whiptail's and dialog's spellings of the common widgets and options, dialog's `0` (fit) / `-1` (whole screen) sizes, own options under `--fv-*` (`--fv-palette`, `--fv-ascii`, `--fv-mouse`, …); unknown flags refused, never silently ignored. |
| D33 | 2026-11-22 | **Name: the command `fvdlg`, the unit `fv.dlg`** (P4 Q2); the command is `bin/fvdlg` at the kbool root. |
| D34 | 2026-11-22 | **Screen mode by flag, the alternate screen by default** (P4 Q3 = c): `--fv-screen alt|main`, dialog's `--keep-tite` / `--erase-on-exit` understood; `--infobox` always on the main screen; a session (`fv.dlg.begin` / `end`) never flashes. |
| D35 | 2026-11-22 | **Start-up: a general kbool load image** (P4 Q4 = b): `kk.image` in kkore / kklass as its own plan + critic right after 4b, `fvdlg` its first user; units declare their load-time env / locale reads (settings hooks) so nothing is frozen; per-user cache dir (`~/.cache/kbool`, `%LOCALAPPDATA%\kbool`), self-invalidating; no fv.dlg-private cache. Requirements: P4_DESIGN §11. |
| D36 | 2026-11-22 | **No terminal: refuse with 255, opt-in default answers** (P4 Q5 = b): `--no-tty=default` / `FVDLG_NOTTY=default` answer as Enter would; the variable's inheritance by child scripts documented. |
| D37 | 2026-11-22 | **List output: whiptail's quoted format + dialog's flags** (P4 Q6 = c): `"git" "curl"`, radiolist bare, `--separate-output`, `--single-quoted`, `--fv-output lines|quoted|single`; bash scripts get the `FV_DLG_TAGS` array; exact formats checked against the real tools on the Debian VM. |
| D38 | 2026-11-22 | **Password echo: `*` by default, `--fv-echo none`** (P4 Q7 = c). |
| D39 | 2026-11-22 | **`--gauge` and `--textbox` in P4** (P4 Q8 = a), stage 4d with a critic. |
| D40 | 2026-12-04 | **4d critic round 1, two owner answers.** (1) Textbox NUL bytes: a **head probe + a text / binary split** — one NUL-delimited `read -n 4096`; a NUL in the head = not a text file, refused at once (`/dev/zero` too); a regular file's rest with the fast `read -N` (later NULs dropped, not counted); a pipe's / device's rest by counted NUL-delimited reads (counted for the cap, more than 4096 refused) — instead of counting NULs in every file (1 MiB load 0.37 → 1.9 s). (2) The gauge's poll during a held key (L7): **a `TDlgApp.GetEvent` override** (FV's way), not a swap of the `__FV_VW_GETEVENT` seam; the same 0.1 s throttle; registered in the elision table. |
| D41 | 2026-12-05 | **4e: the bench targets fixed from CI** (bench run 47495716020; owner answer to question 3 = a: the image-body split measured inside 4e). Met as designed: first frame through the image <= 0.3 s Linux (0.15 s ubuntu host), plain <= 0.8 s (0.56 s), in-process msgbox <= 14x 80x24.standin.down (12.3), session msgbox <= 9x (7.9), first call / plain ~1 (1.10). Fixed from the measurement (the design's estimates missed by 3-5%): in-process input / lists <= 19x (15.1-17.6 on all rows), session <= 13.5x (11.0-12.6). Logged: first frame -> exit, the 1 MB textbox (+0.41 s over a msgbox on Linux), the image-body parts. The body split: class tables 53% and function texts 37% of the body; a compound-array format would save ~5-13 ms per start (see kklass image_ledger). |
| D42 | 2026-12-05 | **P5 protocol line format (O5) = (d): tab-separated fields** with `\t`, `\n` and `\\` escaped inside a field, both directions (commands on stdin, events on stdout): any language writes it with a join on TAB, bash reads it with `IFS=$'\t' read -r -a` (no `eval`, no parser; only a field holding a backslash is unescaped). Rejected: `%q` words (bash-only quoting, no safe reader without `eval`), `key=value` (everything escaped, hard to read), JSON lines (no JSON reader in bash: jq is not allowed, fpjson at P0). Owner, after a worked example of each. |
| D43 | 2026-12-05 | **P5 owner answers** (P5_DESIGN.md §12, rev 2, all as recommended): Q1 (a) the command `bin/fvserve`, the unit `fv.serve`; Q2 (b) the empty string is written `\-` on the wire (no field is ever empty, so `IFS=$'\t' read -r -a` is exact; the server also accepts a real empty field in a command); Q3 (b) v1 = the minimal set + the status line + the menu bar (no canvas); Q4 (c) both modal `exec` and modeless `show`; Q5 (c) Ctrl+C an interrupt by default, `--fv-ctrl-c key` makes it a key; Q6 (a) `key` events only for keys no view took (a per-window all-keys opt-in only if <= ~20 lines in 5a-4); Q7 (a) `changed` once per burst, before that window's `command` / `result`; Q8 (a) examples: a form in bash and in python (L1 decides form.py's Windows note); Q9 (a) the server blocks on a full pipe: protocol rule R-FLOW, the shipped helpers read concurrently, test 011's deadlock case (a spool can come later as `--fv-spool`). |
| D44 | 2026-12-07 | **fv.video 014_Perf full-repaint limits doubled** (owner answer 1a): 80x24 45 -> 90 ms, 200x50 90 -> 180 ms (targets 15 / 30 unchanged; the 2-row partial stays 12 ms). Shared CI runners went past 45 / 90 on most rows of every run (47-122 ms); the test now catches only gross regressions, the bench (same-run sides) watches the real numbers. |
| D45 | 2026-12-07 | **fv.serve: client lines already in the pipe go before terminal keys** (owner answer 2a). Under load a poll's 0.01 s timed take of a waiting line could time out (MORE set) and a key be handled before lines the client had already written - allowed by P5_DESIGN §5.3 rule 7, but a first key typed into a just-built dialog could go out as `key`. `fv.serve._poll` retries a take that timed out while `read -t 0` still sees data, while its retries are at most the lines it took + 1, or within the poll's budget (the budget alone barely helped under load: a loaded reader takes lines already there slower than 20 ms - 004's race 16 of 40 rounds vs 0 of 42; a trickling writer still costs at most the budget and one 0.01 s take, the 16-line slice bounds the rest); the protocol text keeps rule 7 (a client must still not rely on the order across a pause). |

## 2. What the measurements say

### 2.1 Numbers (Git-bash 5.3.15, the spike's two-panel scene, median ms)

| action, 80×24 | spike, old kklass | old → new kklass, A/B ratio | expected now |
|---|---|---|---|
| Down, whole list redrawn | 7.0 | 0.74 | ~5.2 |
| Down, 2 rows redrawn (partial) | 4.4 | 0.67 | ~3.0 |
| Down, virtual `GetText` per row | 17.3 | 0.58 | ~10 |
| PgDn | 8.6 | 0.68 | ~5.9 |
| Tab (two windows repainted) | 22.5 | 0.74 | ~17 |
| first paint | 17.6 | 0.87 | ~15 |
| plain functions, Down partial | 0.9 | — | 0.9 |

How these were measured:

* The A/B ran on 2026-11-08 with sides interleaved, 4 rounds, on a machine under outside load.
  The plain-function control came out at 0.88–1.05, which is the noise.
* "Expected now" = the spike's absolute number × the ratio. These are estimates.
* kklass calls per action did not change: 8 per Down, 8 per PgDn, 18 per Tab, 9 per first paint.
* The 200×50 repaints (Tab, first paint, resize) take 35–50 ms, more than the 30 ms target.
  Plain rendering dominates there: plain functions alone take ~28 ms. This is an L1 problem,
  not a kklass one.
* The only Linux numbers come from a VirtualBox guest, about 2× slower than the host. Native
  Linux is measured by the bench workflow (§5.3).

### 2.2 Design rules (spike rules, revised after round K)

1. **No fork on the per-key path.** Forks happen only at start, on resize (`stty size`) and in
   actions that need one, such as a directory listing.
2. **About 15–20 kklass calls per key at most. No call per row or per cell.** A call now costs
   ~0.1 ms alone and ~0.25 ms in a real chain. A virtual call per row still makes a list key 3×
   dearer than without kklass. Lists take a data array plus an optional plain formatter
   function, not a virtual `GetText`.
3. **One screen buffer of row strings with damage tracking.**
   * Per row: a character string and an attribute string of equal length. Each attribute is
     one ASCII symbol indexing a palette, as FV's `GetColor` does.
   * Per row, the leftmost and rightmost written column are recorded.
   * The update emits only damaged ranges, as colour runs, in one `printf` per frame.
   * No FV z-order clip walk and no per-group buffers: views are drawn back to front and
     clipped to their bounds.
4. **Partial redraw for lists and editors.** When the top item does not move, `FocusItem`
   redraws only the old and the new focused row. This is the biggest measured win.
5. **~~Loops in plain helpers~~ — dropped.** Since round K a body is a real function and its
   fields are bound once per call, so a `Draw` with a loop inside is an ordinary method.
   What remains: copy fields that a hot loop reads into locals, because every field access
   goes through a nameref.

### 2.3 What the spike settled

* **Key decoding**
  * One key costs 0.1–0.3 ms.
  * 67 sequences are covered: xterm, mintty, ConPTY, Linux console, rxvt, VT220.
  * The Esc timeout is 0.02 s. On Windows `read -t` waits in 15.6 ms steps, so a lone Esc takes
    ≥ 15.6 ms there.
  * Bug fixed in the spike: a `read -t` that times out may still have read a byte. The byte is
    kept.
* **Diff strategy**: the damage diff beats FV's per-cell binary search by 2× on a scroll, and
  whole-row writes by 2.5× in bytes.
* **Locale**: a UTF-8 locale is needed. In the C locale Cyrillic column counting breaks. The
  cost is +5–10% on Windows and +30–45% in the Linux VM.
* **Free Vision mechanisms**
  * Kept: the view tree, `Insert`, `Current`, the focus chain, `HandleEvent` phases,
    `ClearEvent`, commands, `Draw`/`DrawView`/`Lock`/`Unlock`.
  * Cached: absolute coordinates.
  * Dropped: per-span clipping and group buffers.

## 3. Units (D7)

Each unit is a folder `kcl/fv.NAME/` with `fv.NAME.sh`, `tests/`, `README.md` and `docs/`, the
same shape as every kcl unit. The loader finds `kcl/*/NAME.sh` by stem, and a dotted stem works.
This was checked 2026-11-09: `kk.uses fv.views` loads the unit, its classes build, and
`fv.views.*` functions run.

**Finding K-1 (kkore):** for a dotted unit name, kk.unit declares no namespace. The kklass
guard against a class or instance named like a unit is therefore not applied to `fv.*` names.
This is harmless (a class name cannot contain a dot), but it is undocumented. P0 records it in
the kkore README, or extends the guard if that is cheap.

| unit | FPC/FV source | content | layer |
|---|---|---|---|
| fv.video | rtl-console Video | terminal init/done (raw mode, alternate screen, cursor, autowrap, restore on every exit path), screen size, resize flag; the screen buffer, palette, `UpdateScreen` damage diff, wide characters | L0 + L1 |
| fv.keyboard | rtl-console Keyboard | byte reader with the Esc timeout; sequence → FV key code (`kbUp`, `kbF5`, `kbCtrlLeft`, `kbAltX`, …) and UTF-8 characters | L0 |
| fv.mouse | rtl-console Mouse | SGR 1006 (and X10 fallback) reports → button, wheel, position; enable/disable sequences | L0 |
| fv.drivers | FV Drivers | the event (`FV_EV_WHAT FV_EV_KEY FV_EV_CHAR FV_EV_COMMAND FV_EV_MOUSE_*` globals, string values with FV names, as the spike did with `EV_*`), `GetEvent` = keyboard + mouse + idle + resize; commands are names (`cmQuit`, `cmResizeApp`), no constants table | L0/L2 |
| fv.views | FV Views | TView, TGroup, TFrame, TScrollBar, TListViewer, TWindow | L2/L3 |
| fv.menus | FV Menus | TStatusLine (key table, hints); TMenuView/TMenuBar/TMenuBox/TMenuPopup (D22; the bar on request, D23) | L3 |
| fv.dialogs | FV Dialogs | TDialog, TButton, TStaticText, TParamText, TLabel, TInputLine, TCheckBoxes, TRadioButtons, TListBox, THistory / THistoryViewer / THistoryWindow (P3 added the history, D28) | L3 |
| fv.histlist | FV HistList | the input history store (P3 stage 3h, D28) | L3 |
| fv.app | FV App | TProgram, TApplication, TDesktop, TBackground; `Run`, `Execute`, `EndModal`, `cmQuit` | L2 |
| fv.msgbox | FV MsgBox | `MessageBox`, `InputBox` inside a running application | L3 |
| fv.dlg (name per O2) | — (kcl addition) | face C: one-shot dialogs from any script — message, yes/no, input, menu, checklist, radio list | face C |
| fv.serve (name per O5) | — (kcl addition) | face B: a utility that reads commands and writes UI events, the same event stream as `GetEvent` | face B |

Rules for every unit:

* the kcl contract (`kcl/README.md` §1);
* a fork-free per-key path (rule 1);
* every global under the unit's own prefix;
* hot loops in method bodies follow rule 5's remainder.

## 4. Phases

A phase runs as: Opus worker → I review against the live tree → independent critic for
P0–P3 → fixes → local gate → commit. CI runs on the push the owner allows. Nothing is pushed
without the owner's word. The hygiene block (no stray processes, `ktests/tools/strays.sh list --all` in Git-bash and MSYS2 after every
agent) goes into every brief.

### P0 — terminal, keys, mouse, events (L0)

* **fv.video, terminal part:**
  * save `stty -g` once and restore it from EXIT/INT/TERM/HUP, and on `TProgram.Done`;
  * Ctrl-C keeps working;
  * alternate screen, hidden cursor and autowrap off, each undone on exit;
  * size from `stty size` at init and on the resize flag (SIGWINCH sets a flag, the idle
    loop polls it);
  * ASCII frames (`TUI_ASCII=1` in the spike) belong to drawing and move to P1.
* **fv.keyboard:**
  * the spike decoder made a unit, its 67 checks (66 byte strings + one stream case) extended;
  * the Esc timeout and its environment override (open item O1);
  * the partial-read fix.
* **fv.mouse:**
  * SGR 1006 press/release/wheel with modifiers;
  * X10 parsed; it cannot express a column past 223, and xterm's NUL for a past-the-end
    position is read as that clamp;
  * mouse reporting is enabled at init and disabled on every exit path.
* **fv.drivers:** the event globals, `GetEvent` (key, mouse, resize, idle); commands are names,
  not constants.
* **Tests:**
  * decoder tables (byte strings in, codes out, no tty);
  * terminal restore under `script(1)` on every exit path, on Linux, MSYS2 and Cygwin; a
    runtime without `script` is reported as ENV.
* **`tools/termcheck/`** in kbool (`termcheck.sh` + an English `README.md`, D9). The owner opens the
  script in each terminal (Windows Terminal, mintty, VS Code, conhost) and presses the listed
  keys and mouse actions. The script writes a log the owner sends back. The decoder table grows
  from those logs.
* **Finding K-1** handled (§3).
* **Gate:** the new suites green on bash 5.1/5.2/5.3 (local gate on Git-bash, MSYS2, Cygwin,
  and the lab VMs for 5.1 and Linux); no strays.
* **Task split** (delegation rules: one subsystem × one concern, ~≤300 lines, own gate):
  * P0a: fv.keyboard + fv.mouse decoders, pure, table tests;
  * P0b: fv.video terminal part + fv.drivers `GetEvent`, `script(1)` restore tests;
  * P0c: `tools/termcheck/` (termcheck.sh + README.md) + finding K-1.
* **Requirements on P0b from the P0a review (2026-11-09):**
  * on a tty, bash's `read -n1` puts the terminal into "one char" mode for each read and turns
    ISIG, ICRNL and IEXTEN back on (bash `tt_setonechar`), so `stty raw` alone does not make
    Ctrl+Z / Ctrl+\ arrive as keys: fv.video undefines `susp`, `quit`, `lnext` (and `dsusp`,
    `discard`, `status` where they exist) at init and restores them on every exit path; `intr`
    stays, so Ctrl+C remains an interrupt that restores the terminal (decided 2026-11-09, "Ctrl-C
    keeps working"); CR arrives as LF (both are kbEnter);
  * measure the per-byte cost of `read -n1` on a real pty (`script(1)` on Linux, MSYS2,
    Cygwin) and put it next to the file-fd numbers; if the mode switch costs too much on the
    hot path, report before working around it;
  * fv.video never sends DECKPAM (`ESC =`): keypad application keys `ESC O p..y` clash with
    the vt100 F5–F12 entries (`ESC O t` = F5);
  * a cursor-position query (`ESC [ 6 n`, a later wide-character probe) must read its reply
    with its own reader: `ESC [ r ; c R` decodes as a modified F3;
  * the idle / SIGWINCH loop uses `getKeyEvent 0.05`-style timeouts, not `pollKeyEvent`
    (which peeks, as in FPC); a trap handler only sets a flag.

### P1 — screen buffer (L1)

* **Buffer** (rule 3): row strings plus palette symbols, `SCR_DX1/DX2` damage, colour runs,
  one `printf` per frame. Palette entries with 256-colour indices (D10), nearest-16 fallback.
* **Writes:** `fv.video` writes (`WriteStr`, `WriteChar`, `FillRect` equivalents of
  `TDrawBuffer` + `WriteLine`) with clipping to a rectangle.
* **Wide characters (D5):**
  * a built-in width table generated from Unicode `EastAsianWidth.txt` + `emoji-data.txt` +
    general categories Mn/Me/Cf, as range lists in a generated file;
  * the generator lives under `tools/` and its output is committed;
  * fast path: a string with only ASCII, Latin-1, Cyrillic and box drawing skips the table;
  * a wide character takes its cell plus a continuation cell that the update never emits;
  * a write that covers half of a wide character blanks both halves, as ncurses does.
  * **P1b notes (design 2026-11-11; where it differs from the lines above):**
    * the table is the new unit **`fv.unicode`** (kcl 001 forbids `source` inside a unit, so the
      data cannot be a separate file of fv.video), generated by kbool `tools/unicode/gen_width.sh`
      into a marked block of `fv.unicode.sh`; fv.video loads it with `kk.uses` (1b). No
      terminal/buffer split of fv.video: the public names stay `fv.video.*`;
    * **Unicode 16.0.0 with the glibc 2.41 width rules** instead of "Mn/Me/Cf": marks and
      Default_Ignorable_Code_Point 0, Hangul V/T jamo 0, East_Asian_Width W/F 2, the glibc
      exceptions U+00AD 1, U+115F 2, U+3248..324F 2 (inputs: also `DerivedCoreProperties.txt` and
      `HangulSyllableType.txt`); a test compares every code point with glibc's `wcwidth()` (lab VM);
    * one **class letter** per code point: width plus cluster role — `z` zero width, `n`/`w`
      narrow/wide, `x`/`y` Extended_Pictographic narrow/wide, `m` emoji modifier, `r` regional
      indicator; a page table (68 strings of 64 page letters + run-length coded mixed pages), not
      range lists;
    * **every character past U+FFFF is a marker cell on every runtime** (its content in a side map),
      so row strings stay one bash character per cell also on Cygwin-based bash, where such a
      character is two bash characters;
    * VS16 after a narrow base: 2 cells (D14); the frame re-positions the cursor after every
      wide / cluster cell and pre-blanks emoji-like cells (D15).
* **Locale:** at init, check that the locale is UTF-8; without it, local `C.UTF-8`, else ASCII mode (D11).
* **Tests:** a pure-bash VT model of exactly the sequences fv.video emits (cursor moves, SGR,
  text) replays every frame and compares with the buffer. The spike used Python for this; CI
  rows do not all have Python.
* **Bench:** `tools/bench` gets an `fv` suite: first paint, Down, Down+scroll, Tab and resize at
  80×24 and 200×50. bench.yml then gives the native numbers on all 11 rows (§5.3).
* **Target:**
  * a full 80×24 repaint ≤ 15 ms on Git-bash;
  * 200×50 ≤ 30 ms (today ~28 plain), the stretch goal of this phase.

### P2 — views core and application (L2)

* **Classes:**
  * TView: bounds, state, options, `Draw`, `DrawView`, `HandleEvent`, `GetColor`, `MakeLocal`;
  * TGroup: `Insert`, `Delete`, `Current`, `SelectNext`, phases, `Lock`/`Unlock`, back-to-front
    redraw with an overlap test;
  * TFrame, TWindow (move and resize by keyboard and mouse drag), TDesktop, TBackground;
  * TProgram/TApplication: `Run`, `GetEvent`, `Idle`, `Execute` and `EndModal` for modal views;
  * TStatusLine with a key table.
* **Mouse routing (D8):** hit test by cached absolute bounds, front to back; click to focus;
  wheel to the view under the pointer.
* **Call budget:** a test counts kklass dispatches per Down, PgDn, Tab, click and repaint, and
  fails above the budget (rule 2).

### P3 — widgets (L3)

* **Lists:**
  * TScrollBar;
  * TListViewer/TListBox with partial redraw (rule 4), a data array plus an optional plain
    formatter (rule 2), mouse selection and the wheel.
* **Dialog widgets:**
  * TButton (default, cancel, keyboard and mouse);
  * TStaticText, TLabel (hot key);
  * TInputLine (editing, wide characters, scrolling, selection);
  * TCheckBoxes, TRadioButtons, TDialog.
* **fv.msgbox**: `MessageBox` and `InputBox`.
* **Menus:** TMenuBar/TMenuBox/TMenuPopup in v1 (D22), the bar only on request (D23).
* **Also in P3** (D24-D31): bracketed paste + clipboard, Marks, cursor shape, THistory, password
  mode, layout-independent hot keys, the fv.video speed stage 3v.
* **Design**: [P3_DESIGN.md](P3_DESIGN.md) (revision 2). Stages, in order: 3a-1 fv.video ->
  3a-2 fv.views/fv.drivers -> 3L layouts -> 3b lists -> 3v fv.video speed -> 3c dialogs I ->
  3d input line -> 3h history -> 3e fv.msgbox -> 3f menus -> 3g budget, bench, docs.
* **Result (2026-11-22)**: every stage done but the speed work —
  * **done**: 3a-1 (fv.video clusters, uniform rows, fresh-row batch, wide fast path), 3a-2
    (broadcast table, wide-row edge test, `evMouseAuto`), 3L (hot keys with any layout, option
    (c)), 3b (TScrollBar, TListViewer, the list targets measured on CI), 3v-1 (the first fv.video
    speed levers), 3c (fv.dialogs I + the hot-key map), 3d (TInputLine, password, clipboard,
    cursor shape, TListBox), 3h (fv.histlist, THistory), 3e (fv.msgbox), 3f (the menus, the bar
    on request), 3g (budgets incl. row / item / kind independence and the 20-control dialog,
    bench rows `dlg.tab-20` / `dlg.type-20`, the READMEs, the showcase
    `fv.dialogs/examples/widgets.sh` with its headless test, the owner's live checklist);
  * **deferred by the owner (2026-11-21)**: **3v-2…3v-5**, the rest of the fv.video speed stage
    (D31's targets: list PgDn ≤ 8 ms CI for every kind of text, F-1 ≤ 15 ms; today ASCII 7.99 /
    Cyrillic 9.12 / CJK 14.12 ms against the stand-in's 6.45, F-1 20.79). The dialog, history,
    msgbox and menu times that came out 10–50 % over their design targets on slow runners are
    parked with it. To be resumed after the widget stages / on a real application (the file
    manager), measured there. The per-stage results, reviews and CI numbers:
    [`fv_ledger.json`](fv_ledger.json) (entries 3a-1 … 3g); the measured counts and times per unit:
    the READMEs' "Cost" sections.

### P4 — one-shot dialogs (face C)

A command that any script can call without writing a class:

* message, yes/no, input, password, menu, checklist, radio list;
* the result in an exit status plus stdout or a chosen fd;
* the terminal restored exactly as found.

Flag compatibility with whiptail/dialog per open item O2 — **decided D32–D39 (2026-11-22)**; the
design, the budgets and the stage split: [`P4_DESIGN.md`](P4_DESIGN.md) (§8).

### P5 — protocol utility (face B)

A long-running process:

* commands on stdin (create a window, add a widget, set a value, show, close);
* UI events on stdout (`key`, `click`, `command`, `value-changed`);
* the event stream is the one `GetEvent` produces.

Line format per open item O5. Tests drive it with scripted command files.

### P6 — release work

* docs (units' README and docs, a tutorial in the kcl README, the kbool README platform note);
* examples: a two-panel viewer, a form, and a one-shot dialog script;
* the bench report;
* CHANGELOG entries.

After v1, the file manager gets its own plan (on `tdirectory.getEntriesInfo`).

## 5. Testing and performance

### 5.1 Headless first

* Every layer above L0 is tested without a terminal:
  * events are injected as globals or byte strings;
  * frames go to a file descriptor;
  * the VT model checks them.
* Only the terminal-restore tests need a pty (`script(1)`).

### 5.2 Limits in tests

Limits in tests are generous, about 2–3× the target, so CI runner noise cannot fail them. The
real targets are read from the bench reports.

### 5.3 Native numbers

Native numbers come from `tools/bench` (fv suite, from P1) on bench.yml's 11 rows: Linux with
bash 5.1/5.2/5.3 on musl and glibc, macOS, Git-bash, MSYS2 and Cygwin. This replaces the VM-only
Linux numbers of the spike.

### 5.4 Targets (Git-bash, 80×24, from §2.1)

| action | target |
|---|---|
| Down (partial) | ≤ 4 ms |
| PgDn | ≤ 8 ms |
| Tab | ≤ 20 ms |
| first paint | ≤ 15 ms |

Linux targets are set after the first native numbers.

## 6. Open items (asked at the phase that needs them, with examples and a recommendation)

| # | Phase | Question | Recommendation |
|---|---|---|---|
| O1 | P0 | Esc timeout default | 0.02 s, override `FV_ESC_TIMEOUT` (0.1 over ssh) |
| O2 | P4 | **DECIDED D32/D33: compatible flags + `--fv-*` extras; `fvdlg`** — One-shot dialogs: whiptail/dialog-compatible flags (`--msgbox TEXT H W`) or own syntax? Also the command name | compatible subset: scripts can switch with one word |
| O3 | P3 | **DECIDED D22/D23: yes, full; the bar only on request** — TMenuBar/TMenuBox in v1? | (was: yes if P2 lands within budget) |
| O4 | P1 | **DECIDED D11 (a)** — Not a UTF-8 locale | try `C.UTF-8` locally in the unit's functions; else ASCII mode with `?` for non-ASCII |
| O5 | P5 | **DECIDED D42 (d): tab-separated fields, `\t \n \\` escaped** — Protocol line format: words with shell quoting, `key=value`, JSON lines, or tab-separated fields | (was: `%q` words — but bash cannot read them safely without `eval`) |
| O6 | P1 | **DECIDED D10: 256 colours from v1** — Colours: FV's 16-colour palette only, or 256/true colour too | (was: 16 in v1) |

## 7. Risks

* **Terminals:**
  * Alt needs "Alt as Meta";
  * some terminals capture F10/F11/Alt-Enter;
  * classic conhost needs a TrueType font for box characters (`TUI_ASCII=1`);
  * these are answered by the terminal check (D9).
* **Windows timer:** Esc latency ≥ 15.6 ms.
* **Whole-screen repaints** at 200×50 are over target until P1's work lands.
* **bash 5.1** was not run in the spike; P0's gate includes it.
* **Wide characters:** the width table must match the terminal's. Terminals differ on emoji and
  some symbols. The table follows Unicode 16.0.0 (the glibc 2.41 rules), and the terminal
  check logs a sample line so the differences can be seen.
