# fv.fm — kfm, a two-panel file manager on the fv.* text UI

> Work in progress. The plan, its decisions and its stages:
> [docs/dev/fm/PLAN.md](../docs/dev/fm/PLAN.md) (the ledger
> `docs/dev/fm/fm_ledger.json`). What follows is what exists now (stage 2,
> the skeleton, and stage 4, the panel model); nothing here copies, moves or
> deletes a file yet.

```bash
bin/kfm                 # both panels on the current folder
bin/kfm DIR1 DIR2       # the left panel on DIR1, the right one on DIR2
bin/kfm --help          # usage (no load); --version the same
```

## What it does now

* Two panels side by side, each a framed window with a folder's path as the
  title and its names in a list (names only: no sizes or dates yet): `..`
  first (not in `/`, nor in a drive's or a UNC share's root on the Windows
  runtimes), then the folders, then the rest, each in byte order. The
  listing comes from tdirectory's chunk API (`entriesBegin` /
  `entriesStat` / `entriesEnd`) with `LC_ALL=C` around the calls and
  `GLOBSORT=` set for the process by `fv.fm.main` (bash 5.3 would else sort
  by an imported value). Esc while a large folder is read stops the read;
  the panel keeps what was read. A control character in a name shows as `?`
  (fv.video).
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
| Ctrl+C | a key (FM-D14): it stops a folder read in progress, nothing else yet, and never quits |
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

### The panel model (stage 4)

Each panel N (0 left, 1 right) is plain data, with no class call per row:
the five arrays of `tdirectory.getEntriesInfo` (`__FMFV_<N>_name`, `_kind`,
`_size`, `_mtime`, `_mode`, with `..` appended last), the display order
`_ord`, the display names `_dn` (the panel's `List`), the marks `_marks`
(keyed by name) and their mirror `_mk` (by row: the panel's `Marks`). The
unit's own functions (`fv.fm._load`, `_refresh`, `_set`, `_mark`,
`_markAt`, `_markAll`, `_find`, `_focus`; contracts in `fv.fm.sh`) keep
the focus and the marks on their names across a sort, the hidden filter
and a re-read. Not on keys yet (stages 7–9).

| Setting | Values | Default |
|---|---|---|
| sort | `name`, `ext`, `size`, `mtime`, `unsorted` (= the read's order, the same as `name` here) | `name` |
| reverse | 0, 1 (folders stay first, `..` stays on top) | 0 |
| dirs first | 0, 1 (a link to a folder counts as one) | 1 (X2) |
| dot names shown | 0, 1 | 1 (X1) |

Costs: a sort is O(entries) in bash; a size or date sort of more than
20 000 entries (40 000 on Git-bash, MSYS2 and Cygwin) runs one `sort -z`,
as does one whose keys are not all plain integers (the first `sort` on
`PATH` outside a `System32` or `SysWOW64` folder: Windows' own `sort.exe`
has no `-z`). A folder is read in slices of 2 000 entries (tdirectory's
`stat` per slice), Esc or Ctrl+C checked between two slices: either stops
the read and keeps what was read. A folder that cannot be listed (no read
or search permission) leaves the panel as it was; at start-up such a
folder shows only `..`. Kfm starts with every setting at its default.

```bash
bash kcl/fv.fm/tests/tests.sh
```
