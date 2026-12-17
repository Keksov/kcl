# fv.fm — kfm, a two-panel file manager on the fv.* text UI

> Work in progress. The plan, its decisions and its stages:
> [docs/dev/fm/PLAN.md](../docs/dev/fm/PLAN.md) (the ledger
> `docs/dev/fm/fm_ledger.json`). What follows is what exists now (stage 2,
> the skeleton); nothing here copies, moves or deletes a file yet.

```bash
bin/kfm                 # both panels on the current folder
bin/kfm DIR1 DIR2       # the left panel on DIR1, the right one on DIR2
bin/kfm --help          # usage (no load); --version the same
```

## What it does now

* Two panels side by side, each a framed window with a folder's path as the
  title and its names in a list (names only: no sizes, dates or sort keys
  yet). The names come from `tdirectory.getEntriesInfo` in byte order
  (`LC_ALL=C` around the call; `GLOBSORT=` set for the process by
  `fv.fm.main`, as bash 5.3 would else sort by its value). A control
  character in a name shows as `?` (fv.video).
* The command line above the key bar: only its prompt for now, the active
  panel's folder and `$ ` (`~` for `$HOME`; a long one is cut from the left
  with `…`).
* The key bar `1Help 2Menu 3View 4Edit 5Copy 6RenMov 7Mkdir 8Delete 9PullDn
  10Quit` (a `TStatusLine`); no menu bar.

## Keys

| Key | Does |
|---|---|
| Tab | the other panel (a click on a panel too) |
| ↑ ↓ PgUp PgDn Home End | move in the list |
| F10, Alt+X, a click on `10Quit` | quit (status 0) |
| Ctrl+C | a key (FM-D14): it does nothing yet and never quits |
| F1–F9 | nothing yet |

How Ctrl+C is a key: kfm sets fv.video's option `FV_VIDEO_CTRLC=key` for its
start, so the terminal's interrupt character is undefined while kfm runs (the
saved terminal settings put it back on every exit). A typed Ctrl+C is then
the byte 0x03, not a signal. A signal from outside still quits with the
terminal restored: `kill -INT` (130), `kill -TERM` (143), `kill -HUP` (129).
kfm sets no trap of its own: a caller's INT / TERM / HUP handlers run as
fv.video's exit table says and are its own again after kfm.

Not probed yet: the Windows console runtimes without a pty (a native console
under conhost or Windows Terminal). A VM probe is due before stage L; if the
console sends SIGINT there anyway, counting SIGINT as the key is the fallback
for those runtimes only.

## Status

0 a quit by the user; 255 a refusal (one `kfm: …` line on stderr: an unknown
option, a missing folder, no terminal, more than two folders, a call inside a
running fv application) or the end of the key input without a quit
(`--fv-headless`); 130 / 129 / 143 SIGINT / SIGHUP / SIGTERM from outside.

## Headless runs (tests)

`--fv-headless` runs without a terminal: `--fv-keys FILE` the key bytes,
`--fv-out FILE` the frames, `--fv-size WxH` the screen (80x24), as
`bin/fvdlg`'s. The tests in `tests/` drive kfm this way; `006_Pty` runs it on a
real pty under util-linux `script(1)` where the runtime has one (Linux,
Cygwin, MSYS2; a SKIP elsewhere).

## The unit

`fv.fm.main ARG…` is the command's face. Classes: `TFmApp` (TApplication:
the key bar, the desktop, Tab, the Ctrl+C key), `TFilePanel` (TListViewer,
`Dir`), `TCmdLine` (TView, the prompt). `bin/kfm` starts from a load image
(`kk.image --background fv.fm`) with the start set eager (`kk.lazy --eager`).

```bash
bash kcl/fv.fm/tests/tests.sh
```
