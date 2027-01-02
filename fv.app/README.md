# kcl/fv.app — the application of the fv.* text UI

Layer L2 of the `fv.*` text UI ([plan](../docs/dev/fv/PLAN.md), design
[P2_DESIGN.md](../docs/dev/archive/fv/P2_DESIGN.md) §2). Free Vision's `app.inc`:
`TBackground`, `TDesktop`, `TProgram` and `TApplication` as
[kklass](../../kklass/README.md) classes on [`fv.views`](../fv.views/README.md)
(`TView`, `TGroup`, `TWindow`) and [`fv.menus`](../fv.menus/README.md)
(`TStatusLine`): the application object, its event source (FV
`TProgram.GetEvent`: the put event, the terminal, a resize handled at once,
`Idle`), `Run`, the desktop with `Tile` / `Cascade` / `cmNext` / `cmPrev`,
the app palette, FV's `DosShell` and the main-screen view.

The unit loads `kklass_pascal`, `fv.views`, `fv.menus` and
[`fv.drivers`](../fv.drivers/README.md).

**Status: complete, with the menu bar on request.**
Without a menu nothing changes (no bar, the desktop takes row 0 too);
an application that wants one gets FV's layout — "The menu bar on request"
below.

## Quick start

```bash
source /path/to/kbool/kbool.sh
kk.uses fv.app

trap 'echo bye >&2' EXIT                 # your traps: BEFORE the application (fv.video's rule)

class TMyApp : TApplication
    public
        override proc HandleEvent
        override proc InitStatusLine
end
TMyApp.InitStatusLine() {                # FV: StatusLine := New(PStatusLine, Init(R, ...))
    TStatusLine.new mystatus 0 $(( SizeY - 1 )) "$SizeX" "$SizeY" \
        '~Alt+X~ Exit' kbAltX cmQuit  '~F3~ Open' kbF3 cmOpen  '' kbF6 cmNext
    FV_STATUSLINE=mystatus
}
TMyApp.HandleEvent() {
    inherited HandleEvent "$@"
    if [ "$FV_EV_WHAT" = evCommand ] && [ "$FV_EV_COMMAND" = cmOpen ]; then
        TWindow.new "win$(( ++N ))" 5 2 45 15 "File $N" "$N"
        fv.views.insert "$FV_DESKTOP" "win$N"
        fv.views.clearEvent "$this"
    fi
}
build TMyApp

TMyApp.new app || exit 1                 # the terminal on (initVideo, initEvents), the views made, nothing drawn
app.Run                                  # the first paint, then the loop until cmQuit (Alt+X)
app.delete                               # the views gone, the terminal restored
```

Headless (tests, the bench): `FV_APP_HEADLESS=1 FV_SCREEN_W=80 FV_SCREEN_H=24
FV_VIDEO_OUT_FD=$fd FV_KEY_FD=$keys TApplication.new app` — no terminal: the
frames go to `FV_VIDEO_OUT_FD`, the keys come from `FV_KEY_FD`.

## The demo

[`examples/demo.sh`](examples/demo.sh) is a small application: two windows
with some text, the status line, and FV's window keys (F6 / Shift+F6, Alt+1
/ Alt+2, F5 zoom, Ctrl+F5 move and grow, F2 tile, F3 cascade, Alt+F3 close,
the mouse: focus, drag by the top row, grow by the corner, the icons).

```bash
bash kcl/fv.app/examples/demo.sh                     # live, in this terminal; Alt+X quits
bash kcl/fv.app/examples/demo.sh --headless          # no terminal: a built-in key script,
                                                     # the final screen printed as text
bash kcl/fv.app/examples/demo.sh --headless --keys keys.bin --out frames.bin --size 100x30
```

`--headless` (or `FV_APP_HEADLESS=1`) reads the keys from a file (`--keys`:
the bytes a terminal sends; without it a built-in script that goes through
every key above and a mouse drag), writes the frames to `--out` (default
`/dev/null`), ends by itself (Alt+X in the keys, or the end of the file) and
prints the final screen on stdout. `tests/015_Demo.sh` runs it so.

The P3 widgets have a demo of their own, with the same options:
[`fv.dialogs/examples/widgets.sh`](../fv.dialogs/examples/widgets.sh) — a
menu bar, two file panels with real lists, a dialog with every kind of
control, message and input boxes ([fv.dialogs README, "The
demo"](../fv.dialogs/README.md#the-demo)).

## Classes and fields

| class | fields | FV |
|---|---|---|
| `TBackground : TView` | + `Pattern` | `TBackground` |
| `TDesktop : TGroup` | + `Background TileColumnsFirst` | `TDesktop` |
| `TProgram : TGroup` | TGroup's | `TProgram` |
| `TApplication : TProgram` | TGroup's | `TApplication` |

* **`TBackground.new NAME AX AY BX BY [PATTERN]`** (FV `Init(Bounds,
  APattern)`): `GrowMode` = `gfGrowHiX + gfGrowHiY`, `Pattern` (default `░`,
  FV's `#$2591`). `Draw`: one fill of its rect with `Pattern` in colour 1
  (`CBackground` `#1`: CAppColor entry 1, blue on light grey); in ASCII mode a
  non-ASCII pattern is drawn as `#` (fv.video would show `?`).
* **`TDesktop.new NAME AX AY BX BY`** (FV `Init(Bounds)`): `GrowMode` =
  `gfGrowHiX + gfGrowHiY`, then the virtual `InitBackground` (the built-in
  makes the `TBackground` `NAME__fvbg` over the whole desktop and sets
  `Background`), inserted when it is a view without an owner.
* **`TProgram.new NAME`** (FV `TProgram.Init`): the TGroup part over the
  screen (`0 0 FV_SCREEN_W FV_SCREEN_H`, the width at most 1024), FV's
  `Application := @Self` (`FV_APP`), fv.views' event hooks (below), the
  virtual `InitScreen`, `State` = `sfVisible + sfSelected + sfFocused +
  sfModal` (`sfExposed` comes with the first paint), `Options` 0, then
  the virtuals `InitStatusLine`, `InitMenuBar`, `InitDesktop` and the views
  they made (`FV_DESKTOP`, `FV_STATUSLINE`, `FV_MENUBAR`) inserted in FV's
  order: the desktop, then the status line, then the menu bar (in front).
  **Draws nothing.** No terminal: that is `TApplication`'s.
* **`TApplication.new NAME`** (FV `TApplication.Init`): `fv.video.initVideo`
  (rc 1: the constructor fails with rc 1 and a debug line, nothing is made)
  and `fv.drivers.initEvents`, unless `FV_APP_HEADLESS=1`; then TProgram's.
* **One application at a time**: a second `TProgram` / `TApplication` while
  `FV_APP` is live is refused (rc 1, one `Error:` line), before anything is
  touched. Re-creating the live application by name goes through TView's
  guard (the tree repaired, rc 1, one `Error:` line); its hooks, globals and
  terminal then go as at `Done`. When the name was taken over by a view of
  another class (no TProgram code ran), the next application releases the
  dead one's state first.
* **`app.delete`** (FV `Done`): `sfExposed` off (nothing is drawn while the
  views go), the desktop, menu bar and status line destroyed, the rest of
  the subviews (TGroup's), fv.views' hooks, the owner and the end-of-input
  latch put back as they were before `Init`, `FV_APP FV_DESKTOP
  FV_STATUSLINE FV_MENUBAR` `''`, the app palette, ErrorAttr and the colours
  `setAppPalette` redefined back to the defaults; `TApplication` then does
  `doneEvents` when its Init called `initEvents` and `doneVideo` **when its
  Init turned the terminal on** (a terminal the caller turned on before
  stays on; the event driver is turned off either way).

`FV_APP`, `FV_DESKTOP`, `FV_STATUSLINE`, `FV_MENUBAR` are FV's globals
`Application`, `Desktop`, `StatusLine`, `MenuBar`: instance names, `''` =
nil.

### Virtual methods

Every built-in is elided (fv.views README, "Virtual elision"): an override
of yours costs a dispatch each time the framework uses it, a class that
overrides nothing costs none.

| class | method | kind | FV |
|---|---|---|---|
| `TBackground` | `Draw` / `GetPalette` | proc / func | one fill / `1` |
| `TDesktop` | `HandleEvent` | proc | TGroup's, then `evCommand cmNext` → `FocusNext(False)`; `cmPrev` → with a `Background`: `Current` put in front of the background (behind every window) when `Valid(cmReleasedFocus)` agrees; without one `FocusNext(True)`; handled |
| `TDesktop` | `InitBackground` | proc | the background (`Background` = it) |
| `TDesktop` | `TileError` | proc | nothing (FV: abstract); called when `Tile` / `Cascade` cannot lay out |
| `TProgram` | `HandleEvent` | proc | `Alt+1` … `Alt+9` → the broadcast `cmSelectWindowNum` (`FV_EV_INFO` = the digit) to the desktop, the key handled when a window took it; TGroup's; `evCommand cmQuit` → `EndModal(cmQuit)` of the program, handled |
| `TProgram` | `Run` | proc | the first paint (below), then `Execute` (fv.views' modal loop) |
| `TProgram` | `GetEvent [TIMEOUT]` | func | below ("The event source"); answers `FV_EV_WHAT` in `RESULT`, rc 1 at the end of input |
| `TProgram` | `PutEvent` | proc | FV `Pending := Event`: fv.drivers' one slot (`FV_EV_*` is the event) |
| `TProgram` | `Idle` | proc | the status line's `Update`; when `FV_COMMANDSETCHANGED`: the broadcast `cmCommandSetChanged` to the program, then the flag cleared |
| `TProgram` | `InitScreen` | proc | `fv.video.initScreen` (the default palette, the shadow symbol `V`), the app palette back to CAppColor, ErrorAttr's symbol |
| `TProgram` | `InitStatusLine` | proc | the last row: FV's default `def 0 65535` `'~Alt-X~ Exit' kbAltX cmQuit` + `StdStatusKeys` (`kbAltX cmQuit`, `kbF10 cmMenu`, `kbAltF3 cmClose`, `kbF5 cmZoom`, `kbCtrlF5 cmResize`, `kbF6 cmNext`, `kbShiftF6 cmPrev`, key-only): `NAME__fvstatus`; `FV_STATUSLINE` = it |
| `TProgram` | `InitMenuBar` | proc | nothing (the bar only on request, D23: "The menu bar on request") |
| `TProgram` | `InitDesktop` | proc | the extent less the menu bar's row and the status line's: `NAME__fvdesktop`; `FV_DESKTOP` = it |
| `TProgram` | `GetPalette` | func | `''`: the program maps into the app palette as it is (an override answers an index list into it) |
| `TApplication` | `HandleEvent` | proc | TProgram's, then `evCommand cmTile` (`Tile`), `cmCascade` (`Cascade`), `cmResizeApp` (the resize, below), `cmDosShell` (`fv.app.dosShell`: the user's shell, below), handled |
| `TApplication` | `GetTileRect` | proc | the desktop's extent (else the application's) in `FV_RECT_*` (FV's `var` parameter) |

An `Init…` override of yours sets the global itself, as FV's does
(`FV_STATUSLINE=mystatus`); a view it leaves without an owner is inserted
by `Init`.

### The plain API

| Function | FV | Answer |
|---|---|---|
| `fv.app.tile V [AX AY BX BY]` | `TDesktop.Tile(R)` / `TApplication.Tile` | V a desktop (any group) and a rect in its coordinates, or V the application (`FV_APP`) without one (its `GetTileRect`, then its desktop). FV's layout below; `RESULT` kept; rc 2 for a malformed call |
| `fv.app.cascade V [AX AY BX BY]` | `TDesktop.Cascade(R)` / `TApplication.Cascade` | likewise |
| `fv.app.setAppPalette ENTRY FG BG [BOLD]` | — | below ("The app palette") |
| `fv.app.setAppPalettes "ENTRY FG BG [BOLD]"…` | — | several entries in one call (below) |
| `fv.app.dosShell [-C DIR] [--] [CMD]` | `TApplication.DosShell` | a command or the user's shell with the terminal handed over; the status in `FV_APP_SHELL_RC` (below, "DosShell") |
| `fv.app.showMainScreen` | — | the main screen until a key (NC / MC Ctrl+O; below) |

The aliases (D16): `TDesktop.Tile AX AY BX BY`, `TDesktop.Cascade …`,
`TApplication.Tile`, `TApplication.Cascade`, `TApplication.DosShell [-C DIR] [CMD]`.

**Tile** (FV `TDesktop.Tile`): the views with `ofTileable` and `sfVisible`
(FV's `Tileable`; a `TWindow` is not tileable until you set the option, as in
FV), counted front to back; FV's `MostEqualDivisors(N, NumCols, NumRows, NOT
TileColumnsFirst)` and `DividerLoc` place the back-most view first (top
left) and the front-most last; a rect where a column or a row would get 0
cells calls `TileError` and moves nothing. Each view is `locate`d (its
`SizeLimits` apply) with the drawing held, then the desktop is drawn once
(FV hides each view during its `Locate` and draws the desktop at the end).
**Cascade**: the back-most view at R's corner, each next one a cell further
in, each up to R's bottom-right; `TileError` when the back-most view's
`SizeLimits` minimum does not fit (FV's `LastView`).

## Run and the event source

* **`app.Run`** (FV `Run` → `Execute`): refused (rc 2, a debug line) in a
  process other than the one that made the application (inside `$( )`, a
  pipeline: the owner-process rule). The first time: `sfExposed` set, the
  whole application drawn once and the cursor placed (**the first paint**,
  D18; a modal view executed before `Run` — a startup dialog — gets it from
  the first `GetEvent` instead), then fv.views' `TGroup.Execute` — FV's loop, without `HandleEvent`
  for `evNothing` — until `EndModal` (`cmQuit`, also at the end of input).
  `RESULT` kept (FV's `Run` is a procedure); the end of input shows as
  `__FV_VW_EOF` = 1.
* **The hooks**: `Init` sets fv.views' `__FV_VW_GETEVENT` to
  `fv.app._getEvent` and `__FV_VW_PUTEVENT` to `fv.app._putEvent` (the
  application's `GetEvent` / `PutEvent` through the elision: an override is
  dispatched), `__FV_VW_OWNER` to its process, and resets the end-of-input
  latch `__FV_VW_EOF`; `Done` puts the hooks and the owner back. Every loop
  of fv.views (`Execute`, `execView`, `mouseEvent`, `dragView`, the status
  line's press tracking) reads through them.
* **`TProgram.GetEvent [TIMEOUT]`** (FV `TProgram.GetEvent`; first the
  application's first paint when it had none yet):
  1. after the end of input: rc 1 at once (nothing read);
  2. the put event, as it is (no `Idle`, no resize handling);
  3. else `fv.drivers.getEvent TIMEOUT` (default `FV_IDLE_TIMEOUT`, 0.05 s;
     `0` = only what is there: dragView's drain passes it);
  4. **`cmResizeApp`** (FV's system event) is handed to the application's
     `HandleEvent` **at once** and counted in fv.views' `__FV_VW_RESIZES`;
     what is left of the event goes on (normally nothing: TApplication
     handled it, so the loop sees `evNothing` and `Idle` runs, as in FV);
  5. **`evNothing` → `Idle`** (virtual). With built-in views an idle tick
     costs **0 dispatches**;
  6. **the end of input** (fv.drivers' rc 1) latches `__FV_VW_EOF`: every
     running loop ends without asking `Valid` (the modal ones with
     `cmCancel`, the application with `cmQuit`) and a new `execView` answers
     `cmCancel` at once — so a `Valid(cmQuit)` that opens a "save?" box
     cannot spin. fv.drivers' rc 2 (a bad fd or TIMEOUT) goes on as it is
     (the loops take it for the end of input).
  What a resize or `Idle` drew is shown at once (also inside a handler's
  nested loop).

### Resize (design §2.3)

A SIGWINCH sets `FV_VIDEO_RESIZED`; `fv.drivers.getEvent` runs
`fv.video.updateSize` (the `stty size` fork, the only fork on an event path)
and answers `evCommand cmResizeApp` (`FV_EV_ID` = width, `FV_EV_INFO` =
height); GetEvent hands it to the application at once. TApplication's
resize (FV `ResizeApplication`), when the size differs (W, H 1–5 digits,
else ignored with a debug line; the width at most 1024): the drawing held,
`fv.video.resizeScreen`, `ChangeBounds 0 0 W H` through the elision (each
subview by its `GrowMode`: the desktop `gfGrowHiX + HiY`, the status line
`gfGrowLoY + HiX + HiY`, windows `gfGrowAll + gfGrowRel` with their
`ZoomRect`), then one forced full redraw and the cursor. A resize during a
modal view resizes it too; one during a drag ends the drag (fv.views
README, "Dragging": `__FV_VW_RESIZES`).

### Ctrl+C, traps, the terminal

fv.video owns the traps and restores the terminal on every exit path;
**fv.app sets no trap** — set yours before `TApplication.new` (the one
exception: `dosShell`'s INT trap around its child, yours
put back after it). Ctrl+C (`intr` stays on) is the emergency exit: the
terminal restored, status 130, `Done` not run. The orderly exit is `cmQuit`
(Alt+X).

## DosShell and the main-screen view

Design: [fm PLAN §7.2](../docs/dev/fm/PLAN.md); the pty facts behind it:
[fm STAGE0](../docs/dev/fm/STAGE0.md) 0-4 / 0-6.

**`fv.app.dosShell [-C DIR] [--] [CMD]`** (FV `TApplication.DosShell`;
`cmDosShell` and the alias `app.DosShell` call it):

1. When the terminal is on (`FV_VIDEO_ON`): `fv.drivers.doneEvents` +
   `fv.video.doneVideo` — the cooked mode of before the first initVideo,
   the main screen, the reader and its watchdog stopped (or the reader
   would steal the child's keys). On Git-bash, MSYS2 and Cygwin a process
   looks after the terminal meanwhile (`fv.video._hwon`): when Windows ends
   it (mintty killed), the child and this program get `SIGHUP`
   ([fv.video](../fv.video/README.md)).
2. One child **in the foreground**, in DIR when `-C DIR` is given (`CDPATH`
   not used; a DIR starting with `-` is taken as `./DIR`, so `-` is a
   folder, not `OLDPWD`: the folder checked is the one entered): `$BASH -c
   CMD` (CMD is one string; `cd`, aliases and functions of the user's shell
   do not apply), or with no CMD the user's shell — `$SHELL`, else `$BASH`
   — after FV's line `Type EXIT to return...` on its stderr. Its stdin /
   stdout / stderr are this shell's; with the terminal on, one that is not
   a terminal (a log file, a pipe) is the terminal instead (`FV_TTY`, else
   `/dev/tty`): the user talks to the child. Its status →
   **`FV_APP_SHELL_RC`**. It inherits every other descriptor of this shell
   but those in the table **`FV_APP_SHELL_CLOSE`**: one entry for each owner,
   under a key of its own, numbers with blanks between them
   (`FV_APP_SHELL_CLOSE[mine]="10 11"`; `unset` the entry when they are
   closed). A program that lives on would else hold a pipe's end or a lock.
   0, 1, 2, what is no number of at most 9 digits and what is not open are
   passed over; the table is empty unless someone fills it.
3. SIGINT never ends this shell meanwhile. While the child runs INT has the
   handler `:` (a handler, not `''`: an ignored SIGINT is inherited
   ignored), so a Ctrl+C typed for the child reaches it with its default
   action (rc 130). With the terminal on INT is ignored (`''`) from before
   doneVideo until the raw mode is back (fv.video's hook `__FV_VI_HOLD`:
   its restore leaves INT alone, its init keeps the caller's INT entry and
   sets its own INT trap only after the raw-mode `stty`), so a Ctrl+C typed
   just before or after the child — the tty is cooked, `intr` is `^C`, also
   in `FV_VIDEO_CTRLC=key` mode — ends neither this shell nor a `stty` /
   `$( )` child fv.video forks then. Bash ignores SIGQUIT itself, so Ctrl+\
   needs nothing. Then this shell's INT trap is back exactly (none,
   ignored, a handler; a parent's trap text a subshell inherited stays
   inactive, as fv.video does it). A background child would never see
   Ctrl+C (a non-interactive bash starts `&` children with SIGINT ignored):
   stage 0-4 on 13 pty rows.
4. `fv.video.initVideo` (`noalt` when the TUI was on the main screen; the
   **first** stty save is kept, so a child that leaves the tty changed —
   `stty -echo` — changes neither the next child's mode nor the final
   restore) + `fv.drivers.initEvents` when the events were on
   (`fv.app._evon`: a live application's Init turned them on; with no live
   application they are taken to be on — fv.drivers keeps no record of an
   `initEvents any`, which comes back as `initEvents`), then a full repaint
   of the application: `fv.views.redraw` (every cell sent again: fv.video's
   re-init rule) and its cursor — or, when the size changed while the child
   ran (initVideo reads it again), a `cmResizeApp` (`FV_EV_ID` / `_INFO` =
   the size) through the application's `HandleEvent`, counted in
   `__FV_VW_RESIZES` as fv.app's GetEvent does (an override sees it; the
   caller's event variables are put back after it).

rc 0: the child ran, whatever its status. rc 1: the terminal could not be
turned back on — one `Error:` line, the terminal stays restored, the
caller's INT trap is back, the end-of-input latch `__FV_VW_EOF` is set so
the loops end (`Run` returns). rc 2, nothing touched: a malformed call (a
debug line); DIR not a folder, the shell not found, the terminal owned by
another process (a subshell) — one `Error:` line each. `RESULT` kept.
Headless (no terminal on) the child runs all the same with this shell's
fds and the application is repainted. **Forks**: the child, and headless
one `trap -p` (+ `fv.video._drop` in a subshell); this is the one path of
fv.app that forks (009's static scan names it).

**`fv.app.showMainScreen`** (NC / MC Ctrl+O): `ESC [ ? 1049 l` — the main
screen, with what the shell and the shell-outs printed — with the mouse
reporting off and the cursor shown, then `fv.drivers.getEvent` until a
**key** (mouse events are dropped; a resize is caught up afterwards; the
end of input ends the wait); the key is taken, nothing else sees it. A
pending event (`putEvent`) and a command read meanwhile (a paste,
`cmPasteText`) are kept: back in the pending slot after the view — FV's
one slot, so the pending one first. Then `ESC [ ? 1049 h`, the mouse on
again when the events were on (`fv.app._evon`), the cursor state sent
again and the same full repaint. Escape sequences only, no process. They
go where the frames go (`FV_VIDEO_OUT_FD`, else `FV_TTY_FD`). rc 1,
nothing sent: no output fd, or a TUI on the main screen (`initVideo
noalt`: nothing to show). `RESULT` kept.

## The menu bar on request (P3 stage 3f, D23, design P3 §7.1 / 10.10)

* **Default: no bar.** `TProgram.InitMenuBar` makes nothing, `FV_MENUBAR`
  stays `''`, the desktop keeps row 0: P2's tests, the bench scenes and the
  first-paint baselines are unchanged. FV's `InitMenuBar` always makes a
  one-row `TMenuBar` with no items (app.inc:958-964) — a documented
  deviation.
* **FV's way**: an `InitMenuBar` override makes a
  [`TMenuBar`](../fv.menus/README.md#menus-p3-stage-3f) on the extent's first
  row and sets `FV_MENUBAR`; `InitDesktop` then starts the desktop at row 1
  and `TProgram.Init` inserts the bar last (in front: FV's order).
* **The one-call helper** `fv.menus.menuBar LIST` (the flat `item` / `line`
  / `sub … end` list, [fv.menus](../fv.menus/README.md#the-bar-on-request-d23))
  in `InitMenuBar` (it only makes the bar: Init inserts it, InitDesktop
  leaves row 0 to it — fv.app's `__FV_AP_ININIT` tells it Init runs) or any
  time after Init (the bar inserted in front, the desktop moved to row 1 with
  `fv.views.locate`, one terminal update). Called again it replaces the bar;
  with no items it removes it and the desktop gets row 0 back.
* **A resize keeps the layout**: the bar has `gfGrowHiX` (row 0, the new
  width), the desktop `gfGrowHiX + gfGrowHiY` (its top stays at row 1), the
  status line its own grow mode (the last row).
* With a bar, F10 (StdStatusKeys: the status line posts `cmMenu`) opens it,
  Alt+letter opens a submenu, its mapped keys post their commands: the bar
  pre-processes every key the application dispatches (fv.menus).
* `Done` destroys the bar with the desktop and the status line.

## The app palette (design §1.9)

* The app palette is FV's `CAppColor` as a 127-symbol string
  (`__FV_VW_APAL`): fv.video's default palette gives CAppColor's distinct
  bytes the symbols `1`–`9`, `A`–`U` (fv.views README, "Palettes").
  `InitScreen` puts it back to that string.
* **ErrorAttr** (FV `$CF`, an index outside a palette): `InitScreen` gives it
  the first free symbol, `W`, white (15) on bright red (9); before an
  application exists it is the default symbol `0`.
* **`fv.app.setAppPalette ENTRY FG BG [BOLD]`**: entry ENTRY (1–127) gets FG
  / BG (0–255, D10) and BOLD (0 / 1, default 0) without changing the other
  entries that share its symbol:
  1. a symbol only this entry uses is redefined in place
     (`fv.video.definePalette`);
  2. else a symbol the palette already uses with these colours is taken;
  3. else a free one is allocated: `1`–`9`, `A`–`U`, `W`–`Z`, `a`–`z` that the
     palette no longer uses, never `0` (the default), `V` (the shadow) or
     ErrorAttr's;
  then every resolved palette is dropped (`fv.views.resetPalette`) and the
  application redrawn. **All symbols in use** (59 for the palette): rc 1, one
  `Error:` line, nothing changed. rc 2 for a malformed call, rc 1 without a
  screen. `RESULT` kept. The application's `Done` gives every symbol it
  redefined its colours back (one that was undefined before stays defined,
  unused). **The pool belongs to the app palette** (design §1.9, fv.video's
  README): a pool symbol you define for your own fv.video drawing may be
  taken over by `setAppPalette`; use it only while no application runs, or
  not at all.
* **`fv.app.setAppPalettes "ENTRY FG BG [BOLD]"…`**: the same for several
  entries, one word each, applied in order by the same rules (an entry sees
  the palette the earlier ones made; the result equals the calls one by
  one) with one scan of the palette, one `resetPalette` and one redraw.
  Every word is checked first: a malformed one (or none) is rc 2 and
  nothing changes; rc 1 without a screen. An entry that finds every symbol
  in use gets its `Error:` line and stays as it was, the rest still apply:
  rc 1. `RESULT` kept. (fv.dlg's `NO_COLOR`: 32 entries in one call.)
* The shadow attribute is fv.video's symbol `V` (`definePalette V …`
  re-themes every shadow); fv.app does not define it.

## Performance

Stage 2f: dispatches and fv.video writes (the test lib's shims; 80 × 24, the test
scene: two `TWindow`s with a list stand-in each, the default status line):

| action | dispatches | writes |
|---|---|---|
| an idle tick (steady state) | 0 | 0 |
| `Alt+1` selecting the covered window (TMyApp + inherited + its leaf's Draw) | 3 | 24 |
| `kbDown` to the focused leaf through TMyApp | 3 | 2 |
| `cmTile`, two windows (the leaves' Draws) | 3 | 29 |
| one resize 120 × 40 → 80 × 24 (TMyApp + inherited + the leaves' Draws) | 5 | 44 |
| the first paint of the small app (status line, desktop, 2 windows) | 2 | 44 |

**Stage 2g, the design's scene through the application**
(`tests/014_CallBudget.sh`: `TMyApp`, the desktop, two 40 × 23 windows with
a list stand-in each, the status line; every action through `app.Run` and
the real `GetEvent`, a Run without events taken off; the same counts for a
21-row and a 42-row stand-in; limits: the design's §3.2):

| action | dispatches | limit | writes (21 rows) |
|---|---|---|---|
| idle tick | 0 | 1 | 0 |
| the first idle tick after a window switch (`cmCommandSetChanged` to TMyApp: override + `inherited`) | 2 | (logged) | 0 |
| kbDown | 3 | 6 | 2 |
| kbPgDn | 4 | 8 | 21 |
| F6 → the status line → `cmNext`, side by side / back | 5 / 6 | 8 | 11 / 28 |
| F6, overlapping, each way | 6 | 10 | 29–30 |
| click on the inactive window / the covered one | 2 / 3 | 8 | 11 / 30 |
| repaint (`fv.views.redraw app`) | 2 | 6 | 51 |
| resize 80 × 24 → 200 × 50 / back | 5 / 5 | 8 | 103 / 51 |
| the first paint from `Run` | 2 | (6) | 51 |

Times: the `fvviews` bench of `tools/bench` (every action inside `app.Run`,
keys from a file; the table, the targets and where the time goes:
[fv.views "Cost"](../fv.views/README.md#cost)). In short, on a machine
~1.9× slower than the quiet one of the earlier stages (Git-bash 5.3.15,
80 × 24): one key event that nobody takes costs ~5.8 ms (≈ 3 ms quiet:
the key read 1.2, the application's `HandleEvent` routing 4.1), kbDown
12.9 ms, F6 → `cmNext` 61.7 ms, a resize 80 × 24 → 200 × 50 143 ms, the
first paint of the P2 scene from `Run` 40.4 ms (≈ 21 ms quiet against
D18's 15 ms: missed, F-1 stays open). The stage 2f times (a slower machine
still, scripted terminal) are superseded by these.

D21 (the deep performance round, stages A–C; mechanism in
[fv.views "Cost"](../fv.views/README.md#cost), new times from the CI bench):
the dispatch counts above are unchanged; the writes drop where a paint is
covered or cut to its owner — 21 / 42 rows: the first paint 49 / 91, F6 and
the click side by side 9 / 9, back 27 / 48, the repaint 50 / 92, the resize
102 / 50 (92), F6 overlapping 29 / 28 (50 / 49), the click on the covered
window 29 / 50.

## Contract (kcl README §1) and deviations

§1; deviations:

* **instance classes with FV field names**; fields of other instances read
  and written under the kklass friend contract;
* **friend uses of fv.views and fv.video** (the same framework, versioned
  together): fv.views' `__FV_VW_LIVE`, `__FV_VW_CRC`, `__FV_VW_GRP`, the hooks
  `__FV_VW_GETEVENT` / `__FV_VW_PUTEVENT` / `__FV_VW_OWNER` / `__FV_VW_EOF` /
  `__FV_VW_RESIZES`, `__FV_VW_NODRAW`, `__FV_VW_APAL` / `__FV_VW_ERRSYM`,
  entries added to `__FV_VW_IMPL` and
  `__FV_VW_QGRP` (TDesktop's, TProgram's and TApplication's handlers react to
  no broadcast and pass one on as TGroup's: the quiet-broadcast walk goes
  into them); calls of `fv.views._virt`, `_message`, `_groupEvent`,
  `_newReserved`, `_showNow`; fv.drivers' `__FV_DR_PEND`; fv.video's
  `__FV_VS_PAL`, `__FV_VS_DOS`, `__FV_VS_H`, `__FV_VS_SHADOW`, and
  `__FV_VI_PID` / `__FV_VI_ALT` / `__FV_VI_TP` (dosShell, showMainScreen: the TUI's owner
  process, whether it uses the alternate screen, the caller's INT trap); the
  hook `__FV_VI_HOLD`, `fv.video._drop`, `fv.video._hwon` / `_hwoff` and
  `__FV_VI_HFD` (dosShell); `__FV_DR_PEND` /
  `__FV_DR_PENDB` kept (showMainScreen);
* **loud refusals**: a second application prints one `Error:` line (not
  only under `VERBOSE_KKLASS=debug`); so does a full palette;
* from Free Vision: **the menu bar only on request** (D23: `InitMenuBar`
  makes none, so an application without a menu keeps row 0 for its desktop;
  FV's makes an empty one-row `TMenuBar`, app.inc:958-964, which shows as an
  empty top row); **`Init` draws nothing** and
  `sfExposed` comes with the first paint (`Run`, or the first `GetEvent` of
  a modal view executed before it; FV draws each view as it is inserted;
  D18 counts the first paint from `Run`); `Run` and
  `TProgram.Done` refuse / draw nothing as above; **`Done` draws nothing**
  (FV hides each view); `TApplication` turns the terminal off at `Done` only
  when its `Init` turned it on; one application at a time (FV has one
  `Application` but does not check); the owner-process rule; `GetEvent`'s
  order (the put event, the terminal with the resize before keys —
  fv.drivers' deviation —, the resize handled at once, `Idle`) and its
  `TIMEOUT` argument; `cmResizeApp` handed to the application at once is
  counted in `__FV_VW_RESIZES` so that a drag can end on it; `Alt+F12`'s
  redraw (FV `GetEvent`) is not there; `TProgram.GetPalette` answers `''`
  (the app palette as it is), FV's black-and-white and monochrome palettes
  are not in v1 (D10); ErrorAttr gets its own symbol; a non-ASCII background
  pattern is `#` in ASCII mode; `ExecuteDialog`, `InsertWindow`,
  `ValidView`, `CanMoveFocus`, `SetScreenMode` are not in P2;
  **`DosShell`** takes an optional command (`bash -c`) and a
  folder, keeps the child's status, has
  FV's `WriteShellMsg` text fixed (not a virtual) and repaints with a
  resize (a `cmResizeApp` through HandleEvent) when the size changed, gives
  the child the terminal for a stdin / stdout / stderr that is not one and
  keeps SIGINT from this shell around the switch; `showMainScreen` is not
  FV's (NC / MC: mouse off, cursor shown, only a key ends it).

Known kklass limits met by the tests (not this unit's, K-3): `.new` and
`inherited` under an `IFS` holding letters; the tests set such an `IFS`
after the classes and instances exist and replace `inherited` by the
built-in body there.

## Tests

`bash kcl/fv.app/tests/tests.sh` — headless except 008 and 018 (a pty
through script(1); 018 also under BSD script(1) on macOS / FreeBSD). `tests/fva_testlib.sh` builds on fv.menus' and fv.views' test
libs: the scripted terminal (`fva_events`: fv.drivers.getEvent replaced by a
queue, `resize W H` included; the TIMEOUT arguments logged), `TMyApp` (the
design's application with a `HandleEvent` override), `fva_app` (a headless
application with two windows). Each test file's stderr is captured: anything
on it fails one test.

| file | what |
|---|---|
| 001_Contract | `bash -n`; the API, the classes, the elision and QGRP entries; the default app palette = fv.views' string; loads, re-loads and the main path under `set -eu`; `kk.unit --forget` + re-source of fv.app (a live application keeps working) and of fv.views (the merged tables); failing calls under `set -e`; nothing on stdout; no stray names |
| 002_Run | Init (the tree, Current, the globals, State, the hooks, nothing drawn, ErrorAttr); the first paint at Run (== a full repaint) with keys from a file through fv.drivers; the event source (TIMEOUT passed on, the put event first without Idle, a GetEvent override); Idle (the status line's HelpCtx, cmCommandSetChanged); the budgets (idle tick, Alt+1, a key to the leaf, the first paint) and Alt+digit; user InitStatusLine / InitMenuBar / InitDesktop; TProgram alone; one application at a time; re-creation by name; no terminal |
| 003_Modal | dialogs executed by a handler inside Run read through GetEvent (Idle meanwhile), endModal, a modal cmClose (cmCancel posted through PutEvent), a dialog inside a dialog; == a full repaint |
| 004_Resize | cmResizeApp handled inside GetEvent (all bounds by GrowMode, one full redraw, evNothing for the loop, Idle, the override sees it once); the same size / a bad size; the budget; mid-modal; mid-drag (keyboard and mouse: the drag ends clamped, no undo) |
| 005_Desktop | Tile for 2 / 3 / 5 windows and TileColumnsFirst, untileable and hidden views, Cascade, TileError (Tile and Cascade), cmTile / cmCascade / cmNext / cmPrev through the application, cmPrev without a background, a GetTileRect override, the budget of cmTile, TBackground (one fill, its colour and pattern, ASCII mode), refusals |
| 006_Quit | Alt+X through the status line, cmQuit put and sent; a window whose Valid refuses cmQuit; Done (nothing drawn, every view destroyed, hooks / owner / globals / palette back); the caller's hooks put back; a new application after Done |
| 007_Eof | the end of input ends Run without Valid, the latch, GetEvent after it; execView after the latch; the "save?" box (Valid asked once, nothing spins); a failing source; a new application resets the latch; a real end of file through fv.drivers |
| 008_Pty | `script(1)` (SKIP: ENV on Git-bash): init → Run → Alt+X → Done restores the terminal; a real SIGWINCH resize (the pty set to 120 × 40) handled by the application; Ctrl+C: status 130, restored, Done not run |
| 009_ZeroFork | `PATH=''`: the whole path (Init, the first paint, Run with idle ticks, keys, Alt+1, tile, cascade, next, prev, a resize, a modal dialog, a drag, the end of input, setAppPalette, Done), a real fv.drivers.getEvent from a file; the static fork scan of `fv.app.sh` (none but `dosShell`'s two: its `trap -p` and the child's subshell) |
| 010_CallerState | one application scene under nocasematch, failglob, nullglob, noglob, extglob, globasciiranges, odd IFS (digits, `-`, letters, empty), `set -eu` + pipefail, a C locale, all at once: same output, state kept |
| 011_Subshell | Run in `$( )` and in a pipeline refused (rc 2, nothing read or drawn), execView in `$( )` refused, the parent's application untouched, an application made inside a subshell owns its loop there |
| 012_Palette | the default string and ErrorAttr's symbol; setAppPalette in place, by reuse, by allocation (the application redrawn, == a full repaint); all symbols in use (rc 1, one Error line, nothing changed, 0 / V / W never handed out); refusals; setAppPalettes == the entries one by one (random sets with shared symbols, pool exhaustion, repeats, fv.dlg's NO_COLOR set), one resetPalette and one redraw, the colours back at Done, its refusals |
| 013_Edges | the critic round's edges: a dialog executed before Run drawn by the first GetEvent; doneEvents at Done whoever turned the terminal on; tile / cascade of a plain TGroup without TileError; setAppPalette's colours back at Done; the name re-created as a TWindow (the next application releases it); the end-of-input latch put back at Done; Alt+digit does not leak the window into RESULT |
| 014_CallBudget | stage 2g, the design's §3.1 scene through the application: `TMyApp`, the desktop, two 40 × 23 windows with a `TTestList` stand-in each, the status line; every action through `app.Run` and the real `GetEvent` (the scripted terminal), a Run without events taken off: §3.2's limits (Down 6, PgDn 8, Tab = F6 → the status line → cmNext side by side 8 and overlapping 10, click 8, repaint 6, resize 80 × 24 → 200 × 50 8, idle tick 1), the first paint, the idle tick after a window switch (logged); 21-row and 42-row stand-ins give equal dispatch counts; the status line draws with 1 write |
| 015_Demo | `examples/demo.sh --headless`: the built-in script (rc 0, no stderr, frames in `--out`, the final screen), `--keys` (tile), a key file without Alt+X, `--size`, `FV_APP_HEADLESS=1`, the refusals (rc 2). The live mode is never run here |
| 016_MenuBar | P3 3f, the bar on request (10.10): no bar by default (FV_MENUBAR '', the desktop on row 0, only the desktop and the status line); `fv.menus.menuBar` after Init (the bar on row 0 in front, the desktop from row 1, drawn at once, == a full repaint); a resize keeps the layout (100 × 30, 60 × 20); menuBar again replaces the bar; a malformed list changes nothing; no items removes the bar (row 0 back to the desktop); no application: rc 2; an InitMenuBar override that makes a `TMenuBar` (FV's way) and one that calls menuBar: FV's order (desktop, status line, bar in front); Done destroys the bar |

| 017_DosShell | headless: dosShell's status (`FV_APP_SHELL_RC`), stdout, `-C DIR` (PWD kept), `--`, `-C` without CDPATH and with a folder named `-`, the shell (`$SHELL`, else `$BASH`) after "Type EXIT to return...", `RESULT` kept, `app.DosShell` and `cmDosShell`; the descriptors of `FV_APP_SHELL_CLOSE` closed in the child only, what is no number or not open passed over; the refusals (rc 2, nothing run); INT put back exactly (none, a handler, ignored; QUIT untouched) and a SIGINT from the child while it runs (this shell lives, the caller's handler does not run, the child 130); a SIGQUIT does not end this shell; in a subshell a parent's inherited INT text stays inactive; the bytes after the child are a full repaint (a fresh VT == the buffer), a size changed meanwhile → `cmResizeApp` through HandleEvent (counted; the event variables kept); showMainScreen (`ESC[?1049l` + mouse off + cursor shown, only a key ends it and is taken, mouse events dropped, a pending event and a paste kept, `ESC[?1049h`, mouse on only when the events were on, a full repaint with the cursor, a resize meanwhile through HandleEvent, the end of input, rc 1 without an output fd or on a noalt TUI); `PATH=''`; the caller's shell state |
| 018_DosShellPty | `script(1)` (SKIP: ENV on Git-bash; BSD script on macOS / FreeBSD, stty compared without `pendin` on macOS): an application whose keys run dosShell / showMainScreen: a child that leaves `-echo` changes nothing after it; the child in DIR with its status, `RESULT` kept, the stty it reads == before the first initVideo, raw after the re-init == the first raw, its stderr (a file here) is the terminal; Ctrl+C typed into the pty → the foreground child 130, the application lives, the caller's INT handler not run; `$SHELL` + the message on the terminal; a child that resizes the pty → the application resized; Ctrl+O's view takes the key; the alternate screen 7 × on / off and the mouse on 7 ×, the caller's traps as before, the terminal restored; `FV_VIDEO_CTRLC=key`: a SIGINT around doneVideo / the re-init and to every stty then (the process group) changes nothing, the child's `intr` ^C, `<undef>` again after, a typed 0x03 is kbCtrlC; a failing re-init: rc 1, one Error line, Run ends, restored; a noalt TUI |
| 019_TerminalGone | Windows ends the terminal while a child of dosShell has it (the Windows runtimes; the cases on a pty need `script(1)`: SKIP on Git-bash): the watcher on and off, no signal while the terminal is alive, `SIGHUP` to the program, its child and its grandchild; a reading child and an interactive shell end with the program; a native Windows program is left to run |

Run on Git-bash 5.3.15 (008 SKIP), MSYS2 5.3.9, Cygwin 5.2.21 (2026-11-17);
017 / 018 (and 001, 002, 009, 010, 013) on Git-bash 5.3.15 (018 SKIP) and
Cygwin 5.2.21 (2026-12-17).
