# fv.* — a text user interface for bash

The `fv.*` units of kcl port [Free Vision](https://wiki.freepascal.org/Free_Vision), the Turbo
Vision clone of Free Pascal, to bash: windows, dialogs, menus, a status line, message boxes,
keyboard and mouse, wide characters and 256 colours. Every unit has a long README that goes
into detail. This page is the map: which way in fits a task, how the units stack, the rules
that hold across all of them, and where each topic lives.

Status: complete for v1, released in kbool 0.2.0 (the file manager `kfm` is newer and not yet in a
release). Needs bash 5.1 or later.

## Contents

* [Pick a way in](#pick-a-way-in)
* [One-shot dialogs: `fvdlg` and `fv.dlg.run`](#one-shot-dialogs-fvdlg-and-fvdlgrun)
* [Any language: `fvserve`](#any-language-fvserve)
* [An application](#an-application)
* [The units](#the-units)
* [From Free Vision to bash](#from-free-vision-to-bash)
* [Rules that hold everywhere](#rules-that-hold-everywhere)
* [Without a terminal: headless runs](#without-a-terminal-headless-runs)
* [Terminals and platforms](#terminals-and-platforms)
* [Cost](#cost)
* [Not ported](#not-ported)
* [Further reading](#further-reading)

## Pick a way in

| You want | Use | Loads kbool in your script |
|---|---|---|
| a yes/no question, an input, a menu or a checklist from any shell script, with whiptail's or dialog's flags | the command [`bin/fvdlg`](../fv.dlg/README.md#the-command-binfvdlg) | no |
| the same dialogs from a bash script without a process per dialog, several dialogs on one screen | [`fv.dlg.run`](../fv.dlg/README.md#the-faces), `fv.dlg.begin` / `fv.dlg.end` | yes |
| forms and windows driven from Python or any other language | the command [`bin/fvserve`](../fv.serve/README.md): commands on its stdin, events on its stdout | no |
| a full-screen application: your own views, menus, dialogs, keys | the classes of [fv.app](../fv.app/README.md), [fv.dialogs](../fv.dialogs/README.md), [fv.menus](../fv.menus/README.md), [fv.msgbox](../fv.msgbox/README.md) | yes |
| your own full-screen loop without the view tree: a terminal, a screen buffer, key and mouse events | [fv.video](../fv.video/README.md) and [fv.drivers](../fv.drivers/README.md) | yes |

Nothing is installed: the commands live in kbool's `bin/`. Put it on the path
(`export PATH=/path/to/kbool/bin:$PATH`) or call the file by its path. A script that loads kbool
does it once and then names the units it needs:

```bash
source /path/to/kbool/kbool.sh
kk.uses fv.app fv.dialogs fv.msgbox
```

## One-shot dialogs: `fvdlg` and `fv.dlg.run`

`fvdlg` accepts the flags of whiptail and of dialog, in both tools' spellings, and answers the
same way: the text on stderr, the exit status 0 (OK, Yes), 1 (Cancel, No) or 255 (Esc, an
error). Ctrl+C, SIGTERM and SIGHUP end it with 130, 143 and 129.

```bash
fvdlg --title Disk --yesno 'Format /dev/sdb1?' 0 0 && format_it
name=$(fvdlg --stdout --inputbox 'Your name:' 0 0 "$USER") || exit
pick=$(fvdlg --menu 'Pick' 0 0 0 a Apple b Banana 3>&1 1>&2 2>&3)   # whiptail's idiom
for i in 10 40 70 100; do echo $i; sleep 1; done | fvdlg --gauge 'Copying...' 0 0 0
```

Widgets: `--msgbox`, `--yesno`, `--infobox`, `--inputbox`, `--passwordbox`, `--gauge`,
`--textbox`, `--menu`, `--checklist`, `--radiolist`.

A bash script that loads kbool calls the same parser as a function and gets the answer in
variables instead of on stderr. A session keeps one screen for several dialogs, so nothing
flashes between them:

```bash
kk.uses fv.dlg

fv.dlg.begin --backtitle 'Setup'
fv.dlg.run --inputbox 'Host:' 0 0 localhost && host=$RESULT
fv.dlg.run --checklist 'Packages' 0 0 0 git Git on vim Vim off curl curl on
case $? in 0) printf 'chosen: %s\n' "${FV_DLG_TAGS[@]}" ;; 1) echo cancelled ;; 255) echo 'Esc, or an error' ;; esac
fv.dlg.end
```

Inside a running fv application, `fv.dlg.run` shows its dialog on the application's desktop.
A complete script to copy: [fv.dlg/examples/setup.sh](../fv.dlg/examples/setup.sh). The flags,
the answers and every difference from whiptail and dialog are in the
[fv.dlg README](../fv.dlg/README.md).

## Any language: `fvserve`

`fvserve` builds Free Vision views from command lines that it reads on stdin and writes event
lines to stdout. The UI itself goes to the terminal. A line is a list of fields separated by
TABs. Inside a field, `\\`, `\t` and `\n` stand for a backslash, a TAB and a LF, and the
empty string is written `\-`. Any other backslash pair is refused (`bad-escape`), so
`C:\data` has to be sent as `C:\\data`. Two client helpers ship as examples and need nothing
but `bin/fvserve`: [fvclient.sh](../fv.serve/examples/fvclient.sh) for bash and
[fvclient.py](../fv.serve/examples/fvclient.py) for Python 3.8+.

```python
from fvclient import FvClient          # kcl/fv.serve/examples/fvclient.py

with FvClient() as fv:
    fv.send('dialog', 'd', '', '', 40, 9, 'Hello')          # X / Y empty: centred
    fv.send('input', 'name', 'd', 10, 1, 26, 40)
    fv.send('label', 'lname', 'd', 2, 1, 8, '~N~ame', 'name')
    fv.send('button', 'ok', 'd', 8, 4, 10, 'OK', 'cmOK', 'default')
    fv.send('button', 'cancel', 'd', 20, 4, 10, 'Cancel', 'cmCancel')
    fv.send('exec', 'd')                                    # modal
    ev = fv.wait('result', timeout=None)[0]                 # ['result', 'd', 'cmOK', 'name', 'bob']
    fv.send('close', 'd')
```

The views: windows, dialogs, static text, labels, input lines (also password lines), buttons,
check boxes, radio buttons, lists, the status line, the menu bar, and `dlg`, which runs an
fvdlg dialog with one command. The events: keys that no view took, commands, clicks, changed
values, the result of a modal dialog, a closed window, the answer of a `dlg`, resizes.

One rule matters for any client of your own. The server stops reading when its event pipe
is full, so a client that writes a long burst before it reads anything hangs. Read the events
while you write (as `fvclient.py` does on a thread), or send one batch and read up to its
`sync` before the next (as `fv_batch` in `fvclient.sh` does). This is rule R-FLOW in
[Clients](../fv.serve/README.md#clients).

The same "new user" form in both languages:
[form.sh](../fv.serve/examples/form.sh), [form.py](../fv.serve/examples/form.py). The protocol,
the exit codes and which Python can reach which terminal on Windows are in the
[fv.serve README](../fv.serve/README.md).

## An application

An application is a [kklass](../../kklass/README.md) class derived from `TApplication`. It
overrides Free Vision's virtual methods, just as a Pascal program does. Here is a menu bar,
a status line and one command of your own that opens an input box and then a message box:

```bash
#!/usr/bin/env bash
source /path/to/kbool/kbool.sh || exit 1
kk.uses fv.app fv.dialogs fv.msgbox || exit 1

class THello : TApplication
    public
        override proc InitMenuBar
        override proc InitStatusLine
        override proc HandleEvent
end
THello.InitMenuBar() {                    # without this override there is no menu bar
    fv.menus.menuBar \
        sub '~F~ile' \
            item '~N~ame...' F2 kbF2 cmName 0 \
            line \
            item 'E~x~it' Alt+X kbAltX cmQuit 0 \
        end
}
THello.InitStatusLine() {
    TStatusLine.new hello_status 0 $(( SizeY - 1 )) "$SizeX" "$SizeY" \
        '~Alt+X~ Exit' kbAltX cmQuit  '~F2~ Name' kbF2 cmName  '~F10~ Menu' kbF10 cmMenu
    FV_STATUSLINE=hello_status
}
THello.HandleEvent() {
    inherited HandleEvent "$@"
    [[ $FV_EV_WHAT == evCommand && $FV_EV_COMMAND == cmName ]] || return 0
    fv.views.clearEvent "$this"
    local who=${USER:-}
    fv.msgbox.inputBox 'Hello' '~N~ame' who 40
    [[ $RESULT == cmOK ]] || return 0
    fv.msgbox.messageBox 'Hello, %s!' $(( FV_MF_INFORMATION | FV_MF_OKBUTTON )) -- "$who"
}
build THello

THello.new app || exit 1     # the terminal on, the views made, nothing drawn yet
app.Run                      # the first paint, then the event loop until cmQuit (Alt+X)
app.delete                   # the views gone, the terminal restored
```

`cmName` is a new command: commands are names (letters, digits and `_`), and there is
nothing to register. F2 sends it
from the status line, and so does the menu item. The application's `HandleEvent` receives
it after `inherited` has done the built-in work.

A dialog of your own is built from controls and run modally with `fv.views.execView`, inside
a running application (`FV_DESKTOP` set). Its values go in and out through one array:

```bash
TDialog.new dlg 10 4 70 18 'Find'
TInputLine.new find 15 2 57 3 255
TLabel.new lf 2 2 14 3 '~F~ind' find
TCheckBoxes.new opts 3 4 30 7 '~C~ase sensitive' '~W~hole words'
TButton.new ok 14 10 24 12 'O~K~' cmOK "$FV_BF_DEFAULT"
TButton.new cn 26 10 38 12 'Cancel' cmCancel
for v in find lf opts ok cn; do fv.views.insert dlg "$v"; done
fv.views.select find

REC=('needle' 1); fv.dialogs.setData dlg REC
fv.views.execView "$FV_DESKTOP" dlg
[[ $RESULT == cmOK ]] && fv.dialogs.getData dlg REC     # REC[0] the text, REC[1] the boxes as bits (1 = the first)
dlg.delete                                              # with its controls
```

These demos are worth reading as code, and all of them also run without a terminal. The larger example of
an application is the file manager [`kfm`](../fv.fm/README.md) (`fv.fm/fv.fm.sh` and its parts).

* [fv.app/examples/demo.sh](../fv.app/examples/demo.sh): two windows, the status line, and
  Free Vision's window keys and mouse (move, grow, zoom, tile, cascade).
* [fv.dialogs/examples/widgets.sh](../fv.dialogs/examples/widgets.sh): a menu bar with
  submenus and hints, two file panels with real lists, a dialog with every kind of control,
  input history, message and input boxes.
* [fv.bookmarks/examples/queries.sh](../fv.bookmarks/examples/queries.sh): a short program with a list of
  SQL queries in a menu.

## The units

A unit uses only units on its own row or below. `kk.uses` loads a unit together with
everything it needs, so a script names only the top units it calls.

```
 commands  fv.dlg (bin/fvdlg)            fv.serve (bin/fvserve, uses fv.dlg)
           fv.fm (bin/kfm; uses fv.app and kcl's tdirectory)
 L3        fv.dialogs   fv.msgbox   fv.histlist
 L2        fv.app   fv.menus   fv.views
 L1        fv.video: the screen buffer
 L0        fv.video: the terminal    fv.drivers    fv.keyboard    fv.mouse
 text      fv.unicode
```

| Unit | What it is | Free Vision / FPC counterpart |
|---|---|---|
| [fv.unicode](../fv.unicode/README.md) | the width (0, 1, 2 cells) of every code point: Unicode 16.0, glibc 2.41 rules | `eastasianwidth` |
| [fv.keyboard](../fv.keyboard/README.md) | terminal bytes to key names (`kbCtrlLeft`, `kbF5`), the kitty keyboard protocol, hot keys in any keyboard layout, bracketed paste | rtl-console `Keyboard` |
| [fv.mouse](../fv.mouse/README.md) | SGR 1006 and X10 mouse reports | rtl-console `Mouse` |
| [fv.video](../fv.video/README.md) | the terminal (raw mode, alternate screen, restore on every exit path) and the screen buffer (256 colours, wide characters, a diff sent in one write per frame) | rtl-console `Video`, `TDrawBuffer` |
| [fv.drivers](../fv.drivers/README.md) | keys, mouse, resize and idle time as one event in `FV_EV_*`; double clicks, auto-repeat | `Drivers`, `TProgram.GetEvent` |
| [fv.views](../fv.views/README.md) | `TView`, `TGroup`, `TFrame`, `TWindow`, `TScrollBar`, `TListViewer`: the view tree, drawing, the event dispatch, focus, commands, modal views, zoom and drag | `Views` |
| [fv.menus](../fv.menus/README.md) | `TStatusLine` with hints; `TMenuBar`, `TMenuBox`, `TMenuPopup` | `Menus` |
| [fv.app](../fv.app/README.md) | `TApplication`, `TDesktop` (tile, cascade, next window), `Run`, resize, the app palette | `App` |
| [fv.histlist](../fv.histlist/README.md) | the input history store | `HistList` |
| [fv.dialogs](../fv.dialogs/README.md) | `TDialog`, `TButton`, `TStaticText`, `TParamText`, `TLabel`, `TCheckBoxes`, `TRadioButtons`, `TInputLine`, `TListBox`, `THistory`; `getData` / `setData` | `Dialogs` |
| [fv.bookmarks](../fv.bookmarks/README.md) | `TBookmarks`: a list of bookmarks with submenus, its file, its menu and the boxes that add to it and change it | — |
| [fv.msgbox](../fv.msgbox/README.md) | `messageBox`, `inputBox` and their `…Rect` forms | `MsgBox` |
| [fv.dlg](../fv.dlg/README.md) | whiptail- and dialog-compatible dialogs: `fv.dlg.run`, sessions, the command `bin/fvdlg` | — |
| [fv.serve](../fv.serve/README.md) | the dialog server `bin/fvserve` and its line protocol | — |
| [fv.fm](../fv.fm/README.md) | the two-panel file manager `bin/kfm` (Midnight Commander's layout and keys): navigation, marks, quick search, a command line, view and edit, copy, move, delete, a menu, bookmarks, a look into archives, servers by ssh, kept settings | — |
| [fv.fmarc](../fv.fmarc/README.md) | `TFmArchive`, kfm's plugin for archives: loaded by `kfm` at the first one, not by a program of yours | — |
| [fv.fmsftp](../fv.fmsftp/README.md) | `TFmSftp`, kfm's plugin for servers by ssh: loaded by `kfm` at the first one, not by a program of yours | — |

## From Free Vision to bash

A Free Vision program reads almost the same in bash. These are the translations that every
unit uses:

* **Objects are kklass instances, named by you.** `TWindow.new win1 5 2 45 15 'Notes' 1` makes
  a window called `win1`. That name is what other calls take (`fv.views.insert "$FV_DESKTOP"
  win1`), and what FV keeps as a pointer is a name here (`Owner`, `Current`, `FV_DESKTOP`),
  with `''` for `nil`. `win1.delete` is `Dispose`.
* **Fields keep FV's names.** `Origin.X` becomes `OriginX`. A method body reads `$SizeX`,
  `$State`; outside a method it is `${view}_data[SizeX]`. Change the bounds only through
  `fv.views.locate`, `moveTo`, `growTo` and `changeBounds`.
* **Bounds are FV's corners**, with the B corner exclusive: `TView.new v 0 0 10 2` is 10 × 2,
  as `R.Assign(0, 0, 10, 2)`.
* **Virtual methods are overridden in a class of yours** (`override proc Draw`) and reach the
  built-in with `inherited NAME "$@"`. A constructor of yours calls `inherited` first.
* **Non-virtual methods are plain functions**: FV's `Insert`, `Select` and `ExecView` are
  `fv.views.insert`, `fv.views.select` and `fv.views.execView`. A few set-up ones also have
  method aliases (`win1.Insert label`).
* **Commands, events, keys and phases are names, not numbers**: `cmQuit`, `evKeyDown`,
  `kbAltX`, `phFocused`. The current event is in the `FV_EV_*` globals.
* **Constants are upper-case with a prefix**: `sfShadow` → `FV_SF_SHADOW`, `gfGrowAll` →
  `FV_GF_GROWALL`, `mfError` → `FV_MF_ERROR`.
* **Answers come in `RESULT`** (kcl's contract, [kcl README §1](../README.md#1-the-kcl-contract)):
  a modal view's command, an input box's command, a list's text. FV's `var` parameters
  become globals or an array that you name.
* **Virtual elision.** When no class of yours overrides a built-in virtual, the framework
  runs it as a plain function. An application pays for a kklass dispatch only where it
  overrides something.
* **Names with `__fv` are reserved** for the views the framework makes (`win1__fvframe`). A
  name of yours must not contain it.

## Rules that hold everywhere

* **Set your traps before the terminal goes on**, that is, before `TApplication.new`,
  `fv.dlg.begin`, a lone `fv.dlg.run` or `fv.video.initVideo`. fv.video saves the caller's EXIT, INT, TERM, HUP and WINCH traps,
  installs its own and puts the caller's back at the end. It restores the terminal on every
  exit path: a normal end, `exit`, a `set -e` failure, Ctrl+C, SIGTERM, SIGHUP.
* **Ctrl+C is the emergency exit**: the terminal comes back and the status is 130. The
  orderly way out is `cmQuit` (Alt+X in the examples). Only `fvserve --fv-ctrl-c key` and
  fv.video's `FV_VIDEO_CTRLC=key` (which `kfm` sets: the tty's interrupt character undefined,
  so `kill -INT` from outside still restores and ends with 130) turn
  Ctrl+C into an ordinary key.
* **The UI is drawn on `/dev/tty`, not on stdout.** That is why `name=$(fvdlg --stdout
  --inputbox …)` works, as does a script whose stdin or stdout is redirected.
* **The process that started the UI owns it.** `app.Run`, a modal dialog and a message box
  refuse to run in a subshell (`$( … )`, a pipeline element). Run event loops in the shell
  that turned the terminal on, and feed a loop with `while …; done < <(…)` rather than `… |
  while …`. A lone `fv.dlg.run` (no session, no application) is the exception: in `$( … )`
  it starts a UI of its own, and `--stdout` carries the answer out.
* **One application per process.** A second `TApplication.new` while one is live is refused.
* **The end of the key input ends the loops**: when the end of a key file comes or a
  terminal read fails, every modal view closes with `cmCancel` and the application with
  `cmQuit`, so nothing spins. A hang-up (SIGHUP) is a signal instead: the terminal is
  restored and the process ends with 129. `fvserve` has rules of its own here (its README,
  "The loop").
* **In the bash API, errors are quiet by kcl's contract**: a miss answers rc 1 and a
  malformed call rc 2, both with `RESULT=''` and nothing printed. The exceptions are misuses
  that a program has to fix, such as a reserved name, a re-created live view, a second
  application, a malformed constructor or menu list, or a box asked in a subshell. Those print
  one `Error:` line. `VERBOSE_KKLASS=debug` shows the quiet ones as well. The commands and
  `fv.dlg.run` answer 0, 1 or 255 instead and print one line on a refusal.

## Without a terminal: headless runs

Every layer can run without a terminal, for tests, CI and benchmarks. Keys come from a file
that holds the bytes a terminal would send, frames go to a file, and the screen can be read
back as text:

```bash
printf '\eOQbob\r\r\ex' > keys.bin      # F2, "bob", Enter, Enter, Alt+X: the bytes a terminal sends
exec {keys}<keys.bin {out}>frames.bin
FV_APP_HEADLESS=1 FV_SCREEN_W=80 FV_SCREEN_H=24 FV_VIDEO_OUT_FD=$out FV_KEY_FD=$keys
THello.new app && app.Run
for (( y = 0; y < FV_SCREEN_H; y++ )); do fv.video.getRow "$y"; printf '%s\n' "$RESULT"; done
app.delete
```

The commands take `--fv-headless` (with `--fv-keys`, `--fv-size WxH`, `--fv-out`, and in `fvdlg` and `kfm` `--fv-times`). A
headless `fvserve` client types with the protocol's `press`, `type` and `click` commands,
which inject input in any mode. The demos take `--headless [--keys FILE] [--size WxH]
[--out FILE]` and print the final screen.

## Terminals and platforms

* **Systems.** The units run where kbool runs (bash 5.1–5.3 on Linux with glibc or musl,
  FreeBSD, macOS, and Git-bash, MSYS2 and Cygwin on Windows; see
  [portability](../../docs/portability.md)).
* **Windows.** On Git-bash, MSYS2 and Cygwin a timed read on a console terminal can hang for
  good when the window is resized. fv.video therefore starts a small reader process that
  makes blocking reads and forwards the input through a pipe. A watchdog stops the reader
  when its owner is gone ([the reader process](../fv.video/README.md#the-reader-process-git-bash-msys2-cygwin)).
* **Colours.** 256 colours, with a fallback to the nearest of 16. `fvdlg` and `fv.dlg`
  honour `NO_COLOR`.
* **Text.** Wide characters, emoji and combining marks are measured in cells. When the
  system has no UTF-8 locale (or with `FV_ASCII=1`), the screen falls back to an ASCII mode
  ([text, locale and ASCII mode](../fv.video/README.md#text-locale-and-ascii-mode-d11)).
* **Keys.** The kitty keyboard protocol is used where the terminal has it. Hot keys (`~F~ile`)
  also work in another keyboard layout: in a Russian layout, Alt with the F key (which types
  `а` there) opens `~F~ile`
  ([layout-independent keys](../fv.keyboard/README.md#layout-independent-keys-p3-3l)). A lone
  Esc is recognised after `FV_ESC_TIMEOUT`: 0.02 s by default, 0.1 s on a Windows console;
  0.1 suits ssh.
* **Mouse.** Clicks, double and triple clicks, drags, the wheel and auto-repeat while a button
  is held.

## Cost

These are rough numbers from the CI bench on GitHub runners, with a headless 80 × 24 screen.
Most unit READMEs have a "Cost" section with the full tables (fv.app calls it
"Performance").

| | Linux | macOS | Windows (Git-bash, MSYS2, Cygwin) |
|---|---|---|---|
| `fvdlg --msgbox`, start to the first frame (through the load image) | 0.15 s | 0.20 s | 0.26–0.31 s |
| the same without the image (`KBOOL_IMAGE=off`, or the first call) | 0.56 s | 1.0 s | 1.0–1.3 s |
| a message box from a bash script that has kbool loaded (`fv.dlg.run`) | ~50 ms | | ~80–100 ms |
| the same inside a session | ~32 ms | | |

The load image is a saved load of the unit that `fvdlg` and `fvserve` write on their first
call ([fv.dlg "Cost"](../fv.dlg/README.md#cost)). In a running application an idle tick
costs no dispatch at all. On a Windows laptop with Git-bash, a key that a view handles costs
from about 4 ms (Down in a list) to about 20 ms (a focus change between windows); the
per-action tables are in [fv.views "Cost"](../fv.views/README.md#cost).

## Not ported

* Free Vision units with no port yet: `Editors` (`TEditor`, `TMemo`), `StdDlg` (file and
  directory dialogs), `Validate`, `Outline`, `ColorSel`, `ColorTxt`, `InpLong`, `Statuses`,
  `Tabs`, `Gadgets`, `TimedDlg`, `AsciiTab`, `Resource`.
* Missing from the ported units, among others: `TMultiCheckBoxes` and `ShowMarkers`;
  validators are a plain function on `TInputLine` (`Validator`) instead of the `TValidator`
  classes; streams (`Load` / `Store`); saving the input history; the black-and-white and
  monochrome palettes; FV's `DosShell`, `SetScreenMode`, `ExecuteDialog`, `InsertWindow`,
  `ValidView`, `CanMoveFocus`, `MessageBoxRectDlg`. Each README lists its deviations from
  Free Vision under "Deviations" or "Contract and deviations".

## Further reading

* The unit READMEs (table above). Each one starts with a quick start, except fv.serve's, whose
  examples are [form.sh](../fv.serve/examples/form.sh) and
  [form.py](../fv.serve/examples/form.py).
* [kcl README §1](../README.md#1-the-kcl-contract): the contract that every kcl unit follows
  (`RESULT`, errors, `set -e` / `set -u`, locale, forks).
* [The kklass book](../../kklass/docs/kklass_book.md): classes, `override`, `inherited`, and
  the friend tables that the fv units read.
* The design and the decisions behind the library: [docs/dev/fv/PLAN.md](dev/fv/PLAN.md)
  and the phase designs next to it (development notes, not user documentation).
