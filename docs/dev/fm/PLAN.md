# fm — a two-panel file manager on fv (kcl/fv.fm, `bin/kfm`)

**Status:** PLAN, **revision 3** (2026-12-16): stage 0's CI facts applied (§R3, evidence in
[`STAGE0.md`](STAGE0.md)). Revision 2 (2026-12-15) followed critic round 1 (findings H1–H5, M1–M10,
L1–L6; §R). **Accepted**: the owner answered Q1–Q17 on 2026-12-15 (FM-D1–FM-D17, §1). **Q16-b** answered 2026-12-16 (FM-D18: a second pass in staging).
Stages 0–24 are done (2026-12-25); next: L (the owner's live check, [`live/LIVE_FM.md`](live/LIVE_FM.md);
only on their go). What was built stands in the "as built" parts and the ledger.
**Ledger:** [`fm_ledger.json`](fm_ledger.json) (single source of truth for status once work starts).
**Probes:** [`probes/`](probes/) (the scripts of Appendix A, kept as evidence).

Owner request (2026-12-15): a two-panel file manager in the spirit of Midnight Commander and
Norton Commander, in pure bash, on kcl's Free Vision port (the `fv.*` units). fv PLAN D4: "After v1,
the file manager gets its own plan (on `tdirectory.getEntriesInfo`)". fv v1 shipped in kbool 0.2.0
(2026-12-14). This is that plan.

Sources:

* fv plan and decisions D1–D45: [`../fv/PLAN.md`](../fv/PLAN.md); the ledger
  [`../fv/fv_ledger.json`](../fv/fv_ledger.json) (P3 3v: the deferred speed stages; P6: release work).
* Widgets design: [`../fv/P3_DESIGN.md`](../fv/P3_DESIGN.md) §2.2 (lists), §5 (list data model),
  §8.2 / §8.5 (list and two-panel times).
* Unit READMEs: fv.views (TListViewer, Marks, writers), fv.app (Run, GetEvent, Idle), fv.video
  (re-init, reader, control characters, "a bare `wait` never returns while the TUI is on"),
  fv.keyboard (key names a legacy terminal never produces), fv.menus, fv.dialogs, fv.msgbox, fv.dlg
  (the gauge's stdin reader, TDlgText, the image start), fv.serve (`--fv-ctrl-c key`), tdirectory
  (`getEntriesInfo`), tfile, tpath, tarray (sort costs), kcl README §1.6.
* Free Vision: `C:/projects/fpc-trunk/packages/fv/src` (stddlg.inc, editors.inc, outline.inc,
  app.inc `DosShell`, gadgets.inc).
* Probes: Appendix A. Git-bash 5.3.15 on the laptop: **rough numbers, order of magnitude only**; CI
  rows replace them (§9, stage 0).

## R3. Revision 3: what changed, per stage 0 finding (CI)

ci.yml runs 49654006452 (commit 0e0c132) and 49657398309 (re-run, commit 1274017), bench.yml run
49654014639 (`fmpanel`), branch `perf-fm`; the rows are in [`STAGE0.md`](STAGE0.md).

| finding | change in rev 3 | evidence |
|---|---|---|
| FM-P7 a `&` child of a non-interactive bash starts with SIGINT ignored (it never sees Ctrl+C), and a trapped SIGINT returns `wait $pid` early (rc 130) | §7.2 step 2: the shell-out child runs in the **foreground** (gets Ctrl+C, rc 130); a background child only as `( trap - INT; exec CMD ) &` with `wait` looped while the pid lives; S12 reworded | 0-4, 13 pty rows, both runs: `fg=INT`, `bg=noINT bg-wait1=130`, `bgr=INT` |
| FM-P8 `mv -n` over an existing file keeps it on every row, but its rc is 0 or 1 by coreutils version | §6.4, §6.5: the rc of `mv -n` decides nothing; a late conflict is **the staged item still present** after the `mv` (`-e` / `-L` test) | 0-3 tools: rc 1 only on ubuntu 24.04 (coreutils 9.4) |
| FM-P9 the sparse sort's crossover with `sort -z` differs per runtime | §5.3: threshold **20 000** on Linux, FreeBSD, macOS; **40 000** on Git-bash, MSYS2, Cygwin; §15 | 0-2 sort, both runs (Windows 10k–70k in the re-run) |
| FM-P10 slicing an array with `${a[@]:off:n}` walks it from the start each time (slices of 2 000 cost 1.7–2.4× one call at 100k) | §5.2: `entriesStat` slices **by index** (a counted loop over `FROM … FROM+COUNT−1`), never by `${a[@]:off:n}` | 0-1 `fast2k`, 8 Linux rows |
| FM-P11 BSD `cp -R s/ d` copies the contents of `s`; the `-v` line is GNU `'s' -> 'd/s'`, BSD `s -> d/s` | §6.3: sources are passed **without a trailing slash** (the panel's names never carry one; a test pins it); the progress parser reads both line forms | 0-3 tools: macOS, FreeBSD `d/in` |
| FM-P12 when the `-v` line arrives differs per platform: glibc + GNU block-buffered into a pipe, before the data with `stdbuf -oL`; musl + GNU before the data unwrapped; macOS after the data even on a pty (SIP drops `stdbuf`'s preload for `/bin/cp`); FreeBSD unmeasured (4 ms copies) | §6.3 step 3 and the progress note, §5.6 `stdbuf` row: `stdbuf -oL` where it prints, none elsewhere; on macOS the meters move per finished file | 0-3 `cp -v` 128 MiB |
| FM-P13 the row-painter prototype: composed rows in one `writeLines` are 17–20 % cheaper than one `writeRows` per column; neither meets `fm.paint ≤ 15 ms` (host: lines 20.49 ms, F-1 16.70 ms) | §4.3: one `writeLines` of composed rows (names cut by cells first); §9.1: the nearest numbers, `fm.paint` tracked (FM-D17) | 0-5 bench, 11 rows |
| FM-P14 Windows links: Git-bash's nativestrict makes every link; MSYS2's and Cygwin's refuse a link whose target is absent when it is made; a second pass after the data makes them; with the variables unset Git-bash and MSYS2 deep-copy, Cygwin makes junctions | §5.6 links row, S11 and Q16 rewritten with the per-runtime facts; **Q16-b reopened** for the owner; FM-D16 unchanged | 0-3 links (first run), 0-3 xlink (re-run) |
| FM-P15 fv.video restores every flag it sets; on macOS only `pendin` differs after `doneVideo` (the Darwin tty sets it when `icanon` comes back) | §7.2 note and §10 pty tests: macOS stty comparisons ignore `pendin`; no fv.video change | 0-6, 13 pty rows (re-run) |

Not changed by stage 0: the glob pin (`pinned=ok` on 15 rows, also against a real `-mtime`
reorder), stage 1's shape (3–4.5× today on Linux, 2.4–3.3× elsewhere, equal output with the odd
names on 15 rows), Ctrl+S and Ctrl+O arriving as keys on every pty row (§8.4 keeps them "to verify"
for real terminals).

## R. Revision 2: what changed, per finding (critic round 1)

| finding | change in rev 2 |
|---|---|
| H1 directory conflicts, cancel can delete a deeper pre-existing file, `cp -v` used for correctness | §6 rewritten around a **job-private staging directory** `TARGET/.kfm-job-XXXX/` on the target's file system: every tool writes only there; the **finish** renames items into place and walks directory conflicts as a **merge** (inner conflicts found by walking the target side); cancel, failure and Ctrl+C only `rm -rf` the staging directory (S5 by construction). `cp -v` lines are display only, nowhere used for correctness. New Q13 (directory conflicts) |
| H2 cross-device move verify | after the copy a **recursive manifest** of both sides (relative path, kind, size); exactly the verified source files are deleted, then directories `rmdir`-ed bottom-up (anything unlisted survives); a top-level item with any skip or error inside keeps its whole source (§6.6) |
| H3 conflict detection by lower-cased listings | the file system is asked per item: `[[ -e T/n \|\| -L T/n ]]`, `[[ S -ef T/n ]]` (same file), a per-directory fold probe on **every** OS (the staging directory itself is the probe: P9), pairwise folding of source names when the target folds; the finish's no-clobber rename is the last line (§6.4) |
| H4 `cp -P` on Git-bash without `MSYS` | new rule **S11**: every tool runs with `MSYS=winsymlinks:nativestrict CYGWIN=winsymlinks:nativestrict`; probe P9 confirms the critic (unset: an absolute directory link becomes a deep copy with rc 0, relative and broken links fail; nativestrict: all three stay links); stage 0-3 covers the three Windows rows; new Q16 |
| H5 textual jail and into-itself checks | **physical** checks: each path's parents walked upward with `[[ DIR -ef JAIL ]]` (builtin, no fork), the source tested with `-ef` against each ancestor of the target, the last component never followed (S6, S8); its own core stage 13 before any writing operation |
| M1 name order (exported `LC_ALL`, `GLOBSORT`) | rev 3a: a global `GLOBSORT=` at start-up + a guarded `local LC_ALL=C` around the lister call (§5.3; the rev-2 `local GLOBSORT=` switches an imported value on after return) (critic probe c1: a local `LC_COLLATE=C` loses to an exported `LC_ALL`; an imported `GLOBSORT=-mtime` reorders the glob); a test with `LC_ALL=en_US.UTF-8` and `GLOBSORT` on the Linux rows; §5.3, S10 reworded |
| M2 sparse-sort key overflow | keys offset by the minimum, multiplier = the next power of ten above N, a range check before any subscript; out of range → `sort -z` (critic probe c2: a bad subscript unwinds the whole command); a test with 128 TiB sizes and negative mtimes (§5.3) |
| M3 TListViewer: Draw override loses rule 4, marks by index, base key map | new core stage 5 in fv.views: a **`Painter` field** that `_lvDraw` and `_lvRows` use, so a custom row painter keeps rule 4; marks: the name-keyed set is the truth, `Marks` a display-index mirror rebuilt after a sort or refresh; the panel's `HandleEvent` intercepts Ctrl+S/R/E/X/D/A/F/G/C/V, Ctrl+PgUp and Space before `inherited` (§4.3, §8.1) |
| M4 untested keys | Ctrl+X p / Ctrl+X t (MC) plus menu items for inserting names; Alt+Enter only an extra; Ctrl+Enter dropped (never produced by a legacy terminal: fv.keyboard README); every untested key marked "to verify" (§8.4) for termcheck / the live checklist (owner's go only); the claim "every action has a key that arrives" dropped |
| M5 Ctrl+C | stage 10: `trap : INT` (not `''`) around a shell-out child, so the child gets SIGINT and kfm survives; during a job Ctrl+C = cancel (the staging directory makes a killed `cp` harmless); new Q14 (Ctrl+C quits or clears / cancels) |
| M6 FIFOs and the cancel tests | the batch command always has `-R` (a FIFO is recreated as a FIFO, never read; critic c1: without `-R` cp blocks on a FIFO); cancel tests use a test-only slow `cp` shim earlier on `PATH`, not a FIFO source |
| M7 overwrite by rename: cost and side effects | stated in §6.5 and Q5: with staging, one `mv` per target directory per batch, not two forks per file; a rename silently defeats a read-only target (critic c1: `mv` over a 0444 file rc 0, `cp` "Permission denied"), replaces a symlink instead of writing through it, breaks hard links, drops owner and ACL, and fails for a writable file in an unwritable directory; new Q15 |
| M8 resumable listing | stage 1 decides: a **chunk API in tdirectory** (`entriesBegin` / `entriesStat`), resized to ~220 lines (§5.2) |
| M9 copy target unreachable on Linux | batches **chained** (the next starts in the same poll that saw the end of the last), the target split: overhead ≤ `cp -r` + 0.3 s for 1 000 files, ratio ≤ 1.3× for 10 000 files (§9.1) |
| M10 stages | 12 → 15 (runner) + 16 (verify / errors / Retry); 13 → 18 copy, 19 conflicts / merge / overwrite, 20 move; mkdir stage 14 builds no delete engine (delete moves to 17, on the runner); new stage 3 `fm_testlib.sh`; new core stage 13 physical jail; probes copied to `probes/` |
| L1 Q6 example | Q6 uses names where the options differ (`_x`, `é.txt`, `Zed`), with the Git-bash orders from critic probe c1 |
| L2 `//NAME` | join rule in §5.4: `DIR=/` gives `/NAME`, never `//NAME` (UNC on Cygwin / MSYS) |
| L3 `rm -rf` through mounts | delete uses `--one-file-system` (GNU) / `-x` (BSD) where present, else a warning when the pre-scan sees another device (§6.7) |
| L4 stage 0-3 | adds BSD `cp -v` timing, BSD `cp -R src/` trailing-slash semantics, busybox `cp -v`, the Windows link mode |
| L5 newline names in counts | pre-scan counts with `-print0` (§6.3) |
| L6 wording | S9 split (job children read `/dev/null`; shell-out children get the terminal); S10: the readonly guard is moot in the exec'd `kfm` and kept for the unit lint and a sourced use; stage 15 waits **by pid** (a bare `wait` never returns while the TUI is on) |

Disagreements: none. One refinement: H3's NFD/NFC case cannot be tested by bash without
normalisation tables; it is caught at the finish (the no-clobber rename leaves the second item in the
staging directory and reports it as a late conflict), not in the pre-scan (§6.4).

## 1. Owner decisions

| # | Date | Decision |
|---|---|---|
| FM-D1 | 2026-12-15 | Q1: a unit `kcl/fv.fm` and a command **`bin/kfm`** (the owner chose the name `kfm`; the unit keeps the fv family name). The `cd` wrapper `kcl/fv.fm/examples/kfm.bash` defines `fm`. Every `fvfm` of revisions 1–2 now reads `kfm` (`KFM_JAIL`, `.kfm-job-XXXX`, the bench suite `kfm`). |
| FM-D2 | 2026-12-15 | Q2 (c): commands from the command line run as a child `bash -c` in the panel's directory; `cd` follows through the wrapper; running inside the user's shell (`fm --here`) is a later opt-in (§2.4 rank 6). |
| FM-D3 | 2026-12-15 | Q3 (a): file operations run in the kfm process: batched tools in a process substitution, polled from Idle (§6.3). |
| FM-D4 | 2026-12-15 | Q4 (c): one conflict dialog before the start plus [Ask for each]; errors listed at the end with [Retry failed]. |
| FM-D5 | 2026-12-15 | Q5 (b): an overwrite is a staged copy renamed over the target (S4 / S5), with FM-D15. |
| FM-D6 | 2026-12-15 | Q6 (a): byte order (a global `GLOBSORT=` at start-up + a guarded `local LC_ALL=C` per call, §5.3) in v1; case-insensitive order as a later F9 option. |
| FM-D7 | 2026-12-15 | Q7 (a): a directory is read whole, with a counter and Esc (the panel keeps what was read, marked incomplete). |
| FM-D8 | 2026-12-15 | Q8 (a): F3 / F4 through `$PAGER` / `$EDITOR`, fallback `fvdlg --textbox`; the internal viewer is the first item after v1. |
| FM-D9 | 2026-12-15 | Q9 (a): typed letters go to the command line; quick search by Ctrl+S or Alt+letter. |
| FM-D10 | 2026-12-15 | Q10 (a): delete is permanent, after a confirmation; a trash later. |
| FM-D11 | 2026-12-15 | Q11 (a): milestone M1 (stage 9) is fv P6's "two-panel viewer" example; P6's bench report takes the kfm rows (§14). |
| FM-D12 | 2026-12-15 | Q12 (a): refresh after kfm's own actions, after a command and on Ctrl+R; polling later. |
| FM-D13 | 2026-12-15 | Q13 (a): a folder that exists in the target is merged (MC); its inner files follow FM-D4. |
| FM-D14 | 2026-12-15 | Q14 (b): Ctrl+C is a key (clear the command line, close a dialog, cancel a job); F10 / Alt+X quit; inside a child command Ctrl+C reaches only the child (`trap : INT`, §7.2). |
| FM-D15 | 2026-12-15 | Q15: a read-only target asks; a symlink target is replaced by the file (the link's target untouched); hard links: a note in the help. |
| FM-D16 | 2026-12-15 | Q16 (a): every tool runs with `winsymlinks:nativestrict` (S11): a link copies as a link or fails loudly. |
| FM-D17 | 2026-12-15 | Q17 (b): `fm.paint ≤ 15 ms` is tracked, not a gate; 3v levers are resumed only where they move the kfm rows. |
| FM-D18 | 2026-12-16 | Q16-b (b): on MSYS2 / Cygwin, after the last batch and before the finish, kfm re-creates in the staging directory (`ln -s` of the recorded target, under nativestrict) every source link the batches did not make; the links still impossible (dangling, or a target outside the item that is absent in staging) stay loud error items with the reason named. S4 unchanged. ~30 lines in stage 18. |
| FM-D19 | 2026-12-24 | The panels' settings are kept for the user between sessions (before: lost at exit): `$XDG_CONFIG_HOME/kfm/settings`, else `~/.config/kfm/settings`, written at each change; `KFM_SETTINGS=FILE` another file, empty = off. The settings of the F9 `Left` / `Right` menus, and the last folders and the active side (written at the end of the session): `kfm` without a DIR opens there, `kfm .` in the present folder. No command history (it may hold passwords). Stage 21. |
| FM-D20 | 2026-12-25 | Speed targets after stage 23 (§9.1, CI Linux host): the ones a bash program cannot reach are replaced by ceilings near what is measured: Down 7 ms, Tab 32, PgDn 15 / 18 / 27 (ASCII / Cyrillic / CJK), copy of 1 000 files `cp` + 500 ms, of 10 000 files 4 × `cp`, size sort of 10 000 entries 250 ms. Later work must not get slower than these |
| FM-D21 | 2026-12-26 | The owner after the first use: (1) marks bright red (yellow was hardly to be told from white); the focused marked row bright white on red, titles and totals stay yellow, a link to nothing bright magenta (was red). (2) Space as in Total Commander: on an empty command line it marks, the focus stays, a folder is counted and its size shown (overrides Q9's "Space always to the line"). (3) Ctrl+L: the statistics box. README "Selection", "Statistics", "Counting". Counted by `find` and `awk`, not by a walk with kcl's `tdirectory.getEntriesInfo` (a `stat` fork per folder: 0.85 s against more than 60 s for 1624 folders) nor by TFind (GNU find only; no job with progress and cancel). Since then the count itself is kcl's `tdirectory.getStatistics` (the owner: useful outside kfm too); kfm runs its command as a job. |
| FM-D22 | 2026-12-26 | The settings box, made to grow (§8.7). (1) A menu `Options` in the F9 bar, one small box per group of settings, not one window with categories; the first group is `Viewer and editor`: the programs of F3 and F4. (2) A program set in kfm wins over `$PAGER` / `$VISUAL` / `$EDITOR`; an empty one leaves them as FM-D8 has it. (3) No "do not wait" for programs with a window yet. (4) When: kfm goes to main first, then this (stages 25a, 25b), then the general functions move to kcl (ledger FM-N24). |

The owner answered Q2–Q12 and Q15–Q17 "all as recommended", Q1 with the name `kfm`, Q13 merge, Q14
a key (2026-12-15). The design defaults of §12 stand as written unless a later decision changes them.

## 2. Goal and non-goals

### 2.1 Goal

A file manager a person can use every day in a terminal, written in bash on fv, that:

* shows two directory panels side by side, a command line and a function-key bar (the NC / MC
  layout);
* browses with the keyboard and the mouse;
* copies, moves, renames, makes and deletes files, with selection, confirmation, progress, cancel
  and per-file errors, and **never loses data on a failure**;
* runs shell commands from its command line and gives the screen back to them;
* leaves the calling shell in the panel's directory on exit (the `cd` wrapper);
* runs on every kbool CI row: Linux (glibc, musl), macOS, Git-bash, MSYS2, Cygwin, bash 5.1–5.3;
* is the "real application" on which fv's deferred speed work (3v-2…3v-5) is measured (§9.3).

### 2.2 v1 of the file manager

| milestone | stages | what a user gets |
|---|---|---|
| M1 browser | 1–9 | two panels, navigation, sort modes, hidden files, quick search, selection, the mouse |
| M2 shell | 10–12 | the command line, commands run with the screen restored, Ctrl+O shows their output, F3 / F4 through `$PAGER` / `$EDITOR`, `cd` on exit |
| M3 operations | 13–20 | F7 mkdir, F8 delete, F5 copy, F6 move / rename; staging, progress, cancel, conflicts and merges, errors with Retry |

v1 = M1 + M2 + M3, then the menu, the screen work, the bench and the docs (stages 21–24).

### 2.3 Non-goals for v1

* No internal editor and no internal viewer beyond a fallback (F3 / F4 call `$PAGER` / `$EDITOR`).
* No virtual file systems: no archives as directories, no ssh / ftp panels.
* No trash: delete is permanent, with a confirmation (Q10).
* No owner / group / permission editing, no hard or symbolic link creation.
* The settings file (FM-D19) holds the panels' settings and last folders: no colours, no key bindings, no history.
* No running inside the caller's interactive shell (a "sourced face"): v1 is a process (Q2).
* No locale collation for names: byte order (Q6).
* No byte-exact content verification (no checksums): the verify compares kind and size (§6.6).

### 2.4 Later (ranked by value to a daily user ÷ cost)

| rank | feature | basis / cost |
|---|---|---|
| 1 | **Internal viewer** (F3): search, wrap, hex, files over 1 MiB in windows | fv.dlg's `TDlgText` (a TListViewer over lines) promoted to a public class; big files by window (`dd skip=`, one fork per window). ~600 lines |
| 2 | **Find file**: name mask and content (`find`, `grep -l`), results as a panel ("panelize") | one `find` fork; the results are a panel array. ~400 |
| 3 | **More settings** (colours, history; the panels' settings are in v1: FM-D19; the settings box and the programs of F3 / F4: FM-D22, §8.7, stages 25a / 25b) | a row in the settings table + what the setting does |
| 4 | **Compare directories** (Ctrl+X d, marks the differences) | pure bash over the two panels' arrays. ~150 |
| 5 | **User menu** (F2) in MC's `mc.menu` shape | a menu file + `fv.menus`. ~300 |
| 6 | **Sourced face**: run inside the user's shell (aliases, functions, `cd` without a wrapper) | fv.dlg's sourced face is the precedent (Q2). ~250 |
| 7 | **Quick view / info panel** (Ctrl+Q / Ctrl+L) | the viewer in a panel. ~200 |
| 8 | **Directory tree / hotlist**, FV `TChDirDialog`, `TOutline` | a port of FV outline.inc + stddlg's `TDirListBox` (§4.4). ~600 |
| 9 | **Internal editor** (F4) | FV editors.inc (`TEditor`, 146 KB) — its own plan |
| 10 | **Archives as directories** (tar / zip read-only, then write) | `tar -t`, `unzip -l` into panel arrays; a VFS layer. Its own plan: [archives/PLAN.md](archives/PLAN.md) |
| 11 | **Remote panels** (ssh / sftp) | `ssh host` running a lister; a VFS layer. Its own plan: [sftp/PLAN.md](sftp/PLAN.md) |
| 12 | Trash, auto-refresh, chmod / chown / link dialogs, case-insensitive sort (Q6 c), checksum verify, a clock, a right-click menu (`TMenuPopup`), `fvdlg --fselect` / `--dselect` on the fm lister | small items, each ≤ 200 |

## 3. Where it lives and what it is called

Options (Q1):

| option | content | for | against |
|---|---|---|---|
| **(a) a unit + a command** (recommended) | unit `kcl/fv.fm/` (`fv.fm.sh`, tests, README, examples), command `bin/kfm` beside `bin/fvdlg` / `bin/fvserve`, the `cd` wrapper in `kcl/fv.fm/examples/kfm.bash` | the same shape as fvdlg (D33) and fvserve (D43); the image start and the launcher prologue reused | one more unit in kcl |
| (b) an example only | `kcl/fv.app/examples/fm.sh` | small | cannot grow into v1 (no image start, no README, no test contract) |
| (c) a separate repository | `kfm` next to kbool | own releases | a second submodule, CI and release process for one program |

The file operations engine lives inside `fv.fm` as plain functions `fv.fm.op*` (kcl: one `.sh` per
unit, no `source` inside a unit). It moves to its own unit only if fv.fm passes ~3 500 lines
(fv.views is 6 131, fv.dlg 2 663).

## 4. Architecture

### 4.1 What it builds on

| unit | used for |
|---|---|
| fv.app | `TApplication` (`Run`, `GetEvent`, `Idle`, `Execute`); **new: `DosShell`** (§7.2, stage 10) |
| fv.views | `TListViewer` as the panel's base (data array, `Marks` D26, rule 4, multi-column for the brief mode, mouse, wheel); **new: the `Painter` field** (stage 5); `TScrollBar`, `TFrame`, the writers |
| fv.menus | `TStatusLine` as the function-key bar (clickable items), `TMenuBar` on F9 (D23) |
| fv.dialogs | `TDialog`, `TInputLine`, `THistory`, `TButton`, `TCheckBoxes`, `TRadioButtons`, `TListBox` |
| fv.msgbox | confirmations; names go as PARAMS, never into the format (`%` in a name) |
| fv.histlist | command line and target-path history |
| tdirectory / tpath | the listing (stage 1: faster, and a chunk API), `getLogicalDrives`, path parsing |
| tarray | not on the hot path: `TArray.sort` ~0.3 ms per element on Git-bash (P2) |
| kkore `kk.image` | `bin/kfm` starts as `bin/fvdlg` does: `kk.image --background fv.fm`; lazy classes (v2 images) with `kk.lazy --eager --own` hints for the start set |

### 4.2 New classes (all in fv.fm)

| class | base | job |
|---|---|---|
| `TFmApp` | TApplication | layout, routing (typed characters → command line, Q9), global keys, the Ctrl+X prefix, Idle (job polling), the `cd` file at exit |
| `TFilePanel` | TListViewer | a directory: its arrays (§5), the row painter (columns, per-row colours), header, mini status, sort and filter, focus and marks kept by name, the key interceptions of §8.1 |
| `TCmdLine` | TInputLine | prompt, history, insert names (Ctrl+X p / t), `cd` intercepted |
| `TKeyBar` | TStatusLine | `1Help 2Menu 3View 4Edit 5Copy 6RenMov 7Mkdir 8Delete 9PullDn 10Quit`, MC look, clickable |
| `TFmJob` | — (plain functions + one record array) | the running operation: staging directory, batches, children, progress, cancel, finish, verify (§6) |
| `TFmProgress` | TDialog | two meters (items and bytes), the current name (display only), counts, Cancel |
| `TFmConflict` | TDialog | the conflict question (Q4, Q13, Q15) with sizes and dates of both sides |
| `TFmErrors` | TDialog | the end-of-job list (TListBox) with Retry failed / Close |

fv's rule 2 holds: no kklass call per row. The painter is one plain function that loops over the
rows it is asked for; size and date strings are formatted per visible row and cached per entry index
(P2: 22 rows with `%(…)T` cost 1.5–2.3 ms on Git-bash; a cache makes the next paint free).

### 4.3 How the panel draws (rule 3 / rule 4 kept)

* **Rule 4 needs a hook in fv.views** (critic M3): `fv.views._lvRows` falls back to a full
  `drawView` for any class whose `Draw` is not the built-in (fv.views.sh:5747, "A Draw of yours:
  drawView"). Stage 5 adds a **`Painter` field** to `TListViewer`: the name of a plain function
  `FN V Y1 Y2` that draws the rows Y1 … Y2−1; `_lvDraw` calls it for the item rows and `_lvRows`
  uses it as `drawPart`'s painter. A Down inside the page stays a two-row repaint for the fm's rows.
  Without `Painter` nothing changes (a test pins today's output).
* Full mode: `Name │ Size │ Modify time` (MC's "full"); brief mode: names in 2 columns (`NumCols 2`).
* One paint = the frame (3 writes, cached), column titles (1), **one `writeLines` of composed rows**
  (name, size and date joined per row with the dividers, one attribute string per row), mini status
  (1). Stage 0-5 (rev 3, FM-P13): one `writeRows` per column costs 1.2–1.3× more on every CI row
  (host 80×24: cols 25.15 ms, lines 20.49 ms, F-1 16.70 ms). The prototype cut names by characters;
  stage 6 cuts a name by **cells** before composing (a CJK name never pushes the size column), with
  a test on wide names.
* Per-row colour: directory, executable, symlink, other, marked, focused.
* **Names are never sent raw.** Control characters and invalid UTF-8 reach the terminal only through
  fv.video's checked path (stored as `?`). A test feeds `$'esc\e[31mred'` and checks the frame bytes.
* **Marks**: the truth is `P_marks`, an associative array **keyed by name**. TListViewer's `Marks`
  reads by display index (`__fvw_ma[i]`, `_lvSelectItem`), so the panel gives it a mirror `P_mk`
  (display index → 1), rebuilt from `P_marks` after every sort, filter or refresh (O(n) once per
  change, nothing per key). The panel's `SelectItem` override updates both.

### 4.4 Free Vision units: port or not

| FV unit | content | decision | why |
|---|---|---|---|
| app.inc `DosShell` | DoneEvents / DoneVideo, run `$SHELL`, InitVideo / InitScreen / redraw | **port in v1** (stage 10), in fv.app | every fm command needs it; ~60 lines on fv.video's existing re-init (README: after a `doneVideo` → `initVideo` shell-out the next update repaints every cell) |
| stddlg.inc `TFileList`, `TSortedListBox` | a sorted list on `TFileCollection` with a virtual `GetText`; incremental search | **behaviour only** | records in a collection and `GetText` per row are against rule 2; the fm takes the behaviours (incremental search as `TSortedListBox.HandleEvent`, `..` first) on its arrays |
| stddlg.inc `TFileDialog`, `TChDirDialog`, `TDirListBox` | open / save / change-directory dialogs | **later** (§2.4 ranks 8, 12) | useful to every fv app and `fvdlg --fselect`; built on the fm lister once it exists |
| outline.inc `TOutline` | a tree view | **later** | no v1 need |
| editors.inc `TEditor`, `TFileEditor`, `TMemo`, `TIndicator` | the editor (146 KB) | **later, own plan** | per-character editing with a gap buffer needs its own speed design in bash |
| views.inc `TScroller` | a scrolling text view | **not needed** | `TDlgText` (a TListViewer over lines) already scrolls text without a per-row call |
| gadgets.inc `TClockView`, `THeapView` | clock, memory | clock later; heap never | — |

### 4.5 The start

`bin/kfm` copies `bin/fvdlg`'s prologue (the bash 5.1 check in POSIX syntax, kbool's root from its
own path, `--help` / `--version` without a load, no terminal → 255 before the load), then `source
kbool.sh; kk.image --background fv.fm; fv.fm.main "$@"`. fvdlg on CI (D41): a hit 0.11–0.21 s Linux,
~0.25 s Git-bash; the first start ~0.5 s Linux, ~1.3 s Git-bash.

## 5. The data path

### 5.1 One directory = parallel arrays

A panel `P` owns `P_name P_kind P_size P_mtime P_mode` (getEntriesInfo's five), plus `P_ord` (the
display order: indices into the five), `P_marks` (by name) and its mirror `P_mk` (by display index),
`P_fsz` / `P_fdt` (cached size and date strings per entry index). TListViewer's `Range` is `P_ord`'s
length; the rows come from the painter.

### 5.2 Reading a directory

`tdirectory.getEntriesInfo` lists every name the probes tried correctly (P1) but is slow in bash for
large directories (P2 / P3, Git-bash laptop, rough):

| entries | getEntriesInfo today | one `stat` fork (relative names) | parse in one tight loop | fast total |
|---|---|---|---|---|
| 1 050 | 0.44–0.81 s | ~0.12 s | ~0.015 s | ~0.14 s |
| 10 500 | 4.2–5.1 s | ~0.6 s | ~0.15 s | ~0.75 s |

Today's time: a function call per entry (`_infoAdd`, `tpath._isStatMode`, `tpath._modeKind`, a regex,
a `printf -v`), and long absolute paths that split the `stat` argument list into many 64 KB chunks
(each a fork). Rejected (P3): `find -printf` (GNU-only, 1.5 s for 10 500 on Git-bash), `[[ -d ]]` per
entry (1.0 s), a `*/` glob for directories (0.8 s).

**Stage 1 (tdirectory, core) decides the chunk question (critic M8) for a chunk API in tdirectory**,
so any fv app can list without freezing:

* `getEntriesInfo DIR PREFIX [PATTERN]` keeps its contract and output (037 unchanged), and becomes
  fast: `stat` runs inside the `$( )` it already forks with `cd -- DIR` first and relative names
  after `--`; one inlined loop parses the tokens (kind from the hex mode by arithmetic).
* New: `entriesBegin DIR PREFIX [PATTERN]` (the glob: `PREFIX_name`, RESULT = count; ~20 ms for 10 000
  names) and `entriesStat PREFIX FROM COUNT` (stats that range into the other four arrays; a vanished
  entry gets kind `-` so the arrays stay aligned, and `entriesEnd PREFIX` compacts them). The fm calls
  `entriesStat` in slices of ~2 000 between event polls; Esc stops it and the panel keeps what it has,
  marked "incomplete" (Q7).
* **Slices by index** (rev 3, FM-P10): `entriesStat` builds its slice's name list with a counted loop
  over `FROM … FROM+COUNT−1`, never with `${a[@]:off:n}` — bash walks the array from its start for
  each such expansion (stage 0-1: slices of 2 000 cost 1.7–2.4× one call at 100k, 10–20 % at 10k). A
  test lists 100 000 names in slices on the Linux rows.
* Stage 0-1 on CI (rev 3): the shape is 3–4.5× today's speed on Linux, 2.4–3.3× on macOS, FreeBSD
  and Windows, equal output with the odd names on 15 rows; one `stat` of 100 006 relative names gave
  no E2BIG on the 8 Linux rows.

### 5.3 Name order and sorting

* **Name order is the glob's**, in bytes. kfm sets `[[ ${GLOBSORT[@]@a} == *r* ]] || GLOBSORT=`
  **once at start-up** (a global, never a `local`), and the lister call pins only the collation:
  `[[ ${LC_ALL[@]@a} == *r* ]] || local LC_ALL=C` (critic M1, probe c1: a local `LC_COLLATE=C` loses
  to an exported `LC_ALL=en_US.UTF-8`). Inside the exec'd `kfm` a readonly `LC_ALL` is never
  inherited, so the guard is moot there and is kept for kcl's lint rule G and a sourced use.
* **GLOBSORT (rev 3a, stage 1 critic M1; measured 2026-12-16 on Git-bash 5.3.15 and MSYS2 5.3.9).**
  An imported `GLOBSORT` (e.g. `GLOBSORT=mtime` from the environment) sorts nothing until the shell
  first assigns the variable; any assignment switches it on — including the restore of a function's
  `local GLOBSORT=` on return. So the obvious wrapper `f() { local LC_ALL=C GLOBSORT=; …; }` lists
  in name order inside but leaves the imported `mtime` *active* in the caller afterwards, and every
  later glob sorts by time. A global `GLOBSORT=` (or `unset GLOBSORT`) is name order from then on, and
  a later `local GLOBSORT=` changes nothing. Children inherit `GLOBSORT=''` on Git-bash; the MSYS2
  child saw it unset. Stage 0's "unpinned" order result was an artifact of this (its unpinned run
  came after runs that used `local GLOBSORT=`); its speed figures are not affected. kcl/tdirectory's
  README documents the same rule for every caller.
* Directories first: a stable partition of the name order (10 500: ~70 ms on Git-bash).
* Size, time: a **sparse-array index sort**, `s[(v − vmin) · M + i]=i` with M the next power of ten
  above N, then `"${s[@]}"` is in key order (10 500: 0.1–0.16 s on Git-bash). **Keys are checked
  first** (critic M2, probe c2: a bad subscript unwinds the whole command — the event loop with it):
  `(v − vmin)` must be ≤ (2⁶² / M); otherwise, or for a non-number, the sort goes through `sort -z`.
  Negative mtimes are fine after the offset. A test sorts sizes of 128 TiB (`/proc/kcore`'s) and mtimes
  before 1970.
* **Quadratic for random keys** (P4: 10 000 96 ms, 30 000 1.05 s, 100 000 15.6 s; ordered keys stay
  linear): above the threshold one `sort -z` fork (keys `%020d<TAB>index`, NUL-separated), else a
  bucketed sparse sort where `sort` has no `-z` (every CI row has it). **Threshold per runtime** (rev
  3, FM-P9, stage 0-2 on CI, both runs): **20 000** on Linux, FreeBSD and macOS (crossover 10k–30k on
  the 10 Linux / FreeBSD rows; macOS 20k–30k), **40 000** on Git-bash, MSYS2 and Cygwin, where a fork
  costs more (30k: sparse 1.5–1.9 s vs `sort -z` 2.7–3.0 s; 50k: 5.4–6.7 s vs 4.5–5.2 s). The
  runtime is known from `/proc/version` (§5.6).
* Extension: bucket by extension (associative array), sort the distinct extensions, concatenate the
  buckets in name order. Reverse: read `P_ord` backwards.

### 5.4 Names and paths

* The fm **never rebuilds a path from display text**: every operation uses the joined path of the
  panel directory and `P_name[i]` as the glob returned it.
* **Join rule** (critic L2): `DIR=/` joins as `/NAME`, never `//NAME` (a UNC path on Cygwin / MSYS;
  tdirectory special-cases it the same way).
* Control characters and invalid UTF-8 show as `?`; the mini status shows the focused name escaped
  (`%q` style) when it holds such characters.
* **Windows runtimes** (P1): names with newline, TAB, ESC, `*`, `?`, `:` can exist (MSYS maps them to
  private-use characters); a backslash cannot; an invalid byte does **not** round-trip (`bad\xffutf8`
  lists as `badÿutf8`). Only names as listed are used. Stages 4 / 6: on Cygwin a C-locale glob
  (kfm's read) gives the byte 0xFF as U+F0FF (`\xef\x83\xbf`), while a UTF-8 shell's glob gives
  0xFF; both forms open the same file (checked in stage 4), the painter shows `?`. File operations
  (stages 13–20) use the name kfm read, never one rebuilt from another tool's listing.
* Wide names cut by cells through `writeRows`. A leading `-` is always after `--`.

### 5.5 Symlinks, loops, permissions, vanishing entries, mount points

* A link is kind `l`; `[[ -d DIR/NAME ]]` tells a link to a directory without a fork. P1 (native
  NTFS links): a two-link loop is kind `l`, `-d` false; Enter on it: "cannot open".
* Enter on a link to a directory goes into the **logical** path, as MC does. That is why every safety
  check is physical (S6, S8: §6.2).
* Copy keeps a link as a link (`cp -R -P`; on the Windows runtimes only with S11 — P9; on MSYS2 and
  Cygwin only where the link's target exists at the destination when the link is made: §5.6, Q16-b).
* An unreadable directory: a message box, the panel stays. An entry gone before an operation: that
  item's error, the job goes on.
* Device numbers (`stat -c %d`, one fork per operation) tell a cross-device move (P5: `/`, `/c`, `/tmp`
  share a device on Git-bash, `/d` differs).
* Not detected (a known limit, stage 17): a bind mount of a folder of the same file system (the same
  device): find's `%D` and rm's `--one-file-system` see no change of device, so a delete goes into it
  as into any folder (S7 still refuses the panel's own folder and its ancestors by `-ef`).

### 5.6 Windows runtime specifics

| topic | fact (probe / memory) | what the fm does |
|---|---|---|
| fork cost | `cp` / `rm` per file ~52 ms (P5: 100 × `cp` 5.25 s vs one `cp` of 100 files 0.23 s) | batches; the finish renames per target directory, not per file |
| stat cost | one `stat` of 10 500 paths ~0.6 s | one stat per directory read, in slices |
| case and aliases | NTFS lookups fold case (`CaseName` = `casename`, P1); 8.3 aliases resolve (`LONGFO~1` → `Long Folder Name`, P9) | conflicts asked of the file system (`-e`, `-ef`), never of lower-cased lists (§6.4) |
| links, Git-bash | unset: `cp -R -P` deep-copies directory links (rc 0 alone; rc 1 when a dangling link is in the tree) and fails on relative links copied alone (P9, critic w2, stage 0-3). nativestrict: every link copies as a native link, dangling ones as file symlinks (`SYMLINK`), directory links as `SYMLINKD` | S11 |
| links, MSYS2 | unset: deep copies, as Git-bash. nativestrict: a link is made only if its target **exists when it is made**: a dangling link cannot be made at all; a link copied without its target (`rel -> d`, `d` not at the destination) fails rc 1; a tree with its targets inside copied correctly in one pass (`SYMLINKD`, relative). A second pass after the data (`ln -s "$(readlink SRC)"`) made every link whose target was then present (stage 0-3 xlink) | S11; the links nativestrict refuses: **Q16-b** |
| links, Cygwin | nativestrict: as MSYS2. unset: links copy as links that work inside Cygwin, but Windows sees **junctions** (absolute paths) for directory links (stage 0-3 xlink) | S11; Q16-b |
| drives | `/c` (MSYS) vs `/cygdrive/c` (Cygwin); `/proc/cygdrive/x` on both; Git-bash's `/` is the Git folder | a "Drive…" dialog listing `tdirectory.getLogicalDrives` (F9 → Left / Right → Drive) |
| runtime test | `OSTYPE` is `cygwin` on all three; `/proc/version` tells Cygwin from MSYS | as fv.video does |
| console reads | a timed read on the console tty hangs under ConPTY (D13a) | keys only through fv's reader; job children read `</dev/null`; a shell-out child runs only after `doneVideo` stopped the reader |
| here-strings | 64 KiB + 1..128 bytes hang bash | no name list through `<<<` |
| reads on bash 5.1 / 5.2 | a timed read can lose the LF; a lone lead byte merges lines | the job pipe is read as fv.dlg's gauge and fv.serve do (`-d '' -n` slices in `LC_ALL=C`, own split) |
| permissions | `chmod` on NTFS mostly a no-op; the GitHub runner is an elevated admin | no mode column in v1; permission tests ENV-skip where modes are ignored |
| `stdbuf` | present and working on Git-bash, MSYS2 and Cygwin: with `stdbuf -oL` the `cp -v` line comes before the data, without it at the end (P8, stage 0-3 on CI) | used for display progress (§6.3) |
| `sort -z` threshold | a fork costs more: the sparse sort wins up to ~40 000 random keys (stage 0-2) | 40 000 instead of 20 000 (§5.3) |

## 6. File operations

### 6.1 The set

| key | operation | notes |
|---|---|---|
| F5 | copy | target = the other panel's directory, editable (history); a single item may get a new name |
| F6 | move / rename | same device: renames; across devices: copy, manifest verify, then delete verified files (§6.6) |
| Shift+F6 | rename in place | an input box |
| F7 | mkdir | `mkdir -p --`; the panel focuses the new directory |
| F8 | delete | one item names it, several give counts; a non-empty directory asks again (X10) |
| Insert, `+`, `-`, `*` | select / by mask / unselect / invert | operations act on the selection, or the focused item; `..` is never selected |

### 6.2 Safety rules (each has a test that fails on a mutant)

* **S1** Paths come only from the panel arrays (§5.4); `--` before every path; the join rule.
* **S2** Delete never follows a link: `rm -rf -- PATH` with no trailing separator (tdirectory G6-04).
* **S3** A cross-device move deletes only source files listed in the verified manifest, then
  `rmdir`s bottom-up; a top-level item with any skip or error inside keeps its whole source (§6.6).
* **S4** **Every write lands in the job's staging directory** `T/.kfm-job-XXXX/` (on T's file
  system); the only writes outside it are the finish's renames (§6.5).
* **S5** Cancel, a failure before the finish, and Ctrl+C remove only the staging directory
  (`rm -rf` of a directory the job made); nothing that existed before the job is touched.
* **S6** Copy or move into itself is refused by a **physical** test: the source is compared with `-ef`
  against T and each ancestor of T (builtin, no fork).
* **S7** `..`, the panel's own directory, `/` and a drive root are never delete targets.
* **S8** **The jail**: with `KFM_JAIL=DIR` every source and target must lie physically inside DIR: the
  parents of the path are walked upward with `[[ PARENT -ef DIR ]]`, and the last component is never
  followed (a link named `out` inside the jail is an entry, its target outside is not entered). Every
  test sets it to its fixture directory; a user may set it too. Tests touch only trees under
  `kt_fixture_tmpdir`.
* *As built (stage 13, S1 S6 S7 S8):* `fv.fm._join` / `_epath` (S1), `_walk` (X, X/.., X/../.. tested
  with `-ef`, never dirname: a link in the middle fools textual parents), `_jail` (a source; the last
  component never followed; the jail root refused) / `_jailD` (a target folder, followed), `_into`
  (rc 1 `itself`, rc 2 `same` for stage 19), `_keep` (S7, a per-panel cache). `KFM_JAIL` unset: no
  jail; set but not an absolute folder: everything refused. On the Windows runtimes every path is
  first canonicalized (`_canon`): `\` as `/`, `C:/…` (where `..` is **textual**), `/c/…` and the
  mount points of `/proc/mounts` (`/`, `/tmp`, `/usr/bin` …) become `/proc/cygdrive/x/…`, where `..`
  is physical; a POSIX path with the table unreadable is refused. Not covered: Linux bind mounts
  (the walk follows the mount's namespace) and synthetic inode numbers (FAT, some SMB shares: the
  jail fails closed, S6 / S7 open). Reason words: outside, jail, jailroot, dots, notdir, deep, path,
  itself, same, keep.
* **S9** Job children (`cp`, `mv`, `rm`, `find`, `stat`) read `</dev/null` and are killed on every exit
  path; shell-out children (§7) get the terminal, after `doneVideo`.
* **S10** Tool messages are read in the C locale (`LC_ALL=C` for the child; the readonly guard form is
  kept for the unit lint); the message shown is sanitized.
* **S11** Every tool runs with `MSYS=winsymlinks:nativestrict CYGWIN=winsymlinks:nativestrict`, so a
  link is copied as a link or fails loudly, never becomes a silent deep copy (FM-D16). Per runtime
  (rev 3, stage 0-3): on Git-bash every link copies; on MSYS2 and Cygwin a link whose target does not
  exist when it is made fails (a dangling link always, a link copied without its target) — an error
  item, never a copy. What kfm does with those links is Q16-b. A test per Windows row copies a tree
  with sibling links and checks kind, `readlink` and the Windows kind (`cmd /c dir /a:l`).
* **S12** The runner waits **by pid** (`wait "$pid"`): a bare `wait` never returns while the TUI is on
  (fv.video README: the reader and the watchdog are children too); a wait cut short by a trapped
  signal (rc > 128 while the pid lives) is repeated (stage 0-4).

### 6.3 Where the work runs (Q3)

Recommended: **in the UI process, batched external tools in a process substitution, polled from
`Idle`** — the pattern of fv.dlg's `--gauge`.

1. **Pre-scan** (one `find` per job, `-print0`, counted in bash: newline names are safe, critic L5):
   item counts and, where `find -printf` exists, bytes; the device of each source; the conflicts
   (§6.4); the user's answers (Q4, Q13, Q15).
2. **Staging**: `mkdir T/.kfm-job-XXXX` (`XXXX` = pid + a counter). Its case-swapped name tested with
   `-e` tells whether T folds case (P9) — the fold probe of §6.4 for free.
3. **Batches**: one `cp` per ~200 top-level items or ~64 KB of arguments:
   `exec {fd}< <(exec env LC_ALL=C MSYS=… CYGWIN=… [stdbuf -oL] cp -R -P -p -v -- ITEMS… T/.kfm-job-XXXX/ 2>&1 </dev/null)`.
   **Always `-R`** (critic M6: a FIFO is recreated as a FIFO; without `-R` cp blocks reading it).
   **Sources never end in `/`** (rev 3, FM-P11: BSD `cp -R s/ d` copies the contents of `s`, GNU the
   directory; stage 0-3 on macOS and FreeBSD): ITEMS are the joined paths of §5.4, which never carry a
   trailing separator; a test copies a directory on every row and checks `T/s/…`.
   `stdbuf -oL` is used where it prints (glibc rows, the Windows runtimes); on musl the line comes
   before the data without it; on macOS no wrapper helps (stage 0-3, FM-P12).
4. `TFmApp.Idle` (and, during a held key, a `GetEvent` override as fv.dlg does, D40) reads the batch
   output with the bash < 5.3 reader rules; at end of file it **waits by pid** (S12) for the status and
   **starts the next batch in the same poll** (chained, critic M9: no idle tick per batch).
5. **Finish** (§6.5), then **verify** where needed (§6.6), then `rm -rf` of the staging directory.
6. The progress dialog is modal, so the panels do not change under the job; Esc / Cancel cancel.

Why not a worker process with a line protocol (option b): one more process lifetime, the two-pipe
deadlock fv.serve met (P5 H4), nothing gained. Why not blocking (option c): a frozen screen, no cancel.

**Progress is display only** (critic H1): `cp -v` is block-buffered into a pipe unless `stdbuf -oL`
is used (P7, P8); GNU prints a file's line before its data (P8), BSD after (critic). The meters move
from the lines that arrive; no decision reads them. Per platform (rev 3, stage 0-3 on CI, FM-P12):

| platform | when a file's `-v` line arrives | what the meter shows |
|---|---|---|
| GNU cp + glibc (Linux, Windows runtimes) | plain: at the end (buffered); with `stdbuf -oL`: before the data | the current file while it copies |
| GNU cp + musl (alpine) | before the data, with or without `stdbuf` | the same |
| BSD cp (macOS) | after the file's data, also on a pty (`stdbuf`'s preload is dropped for `/bin/cp` by SIP) | the last finished file; a big file shows no movement until it ends |
| BSD cp (FreeBSD) | unmeasured (128 MiB copied in 4 ms: ZFS block cloning) | treated as macOS |

The parser reads both line forms: GNU `'SRC' -> 'DST'` (shell-style quoting) and BSD `SRC -> DST`;
only the item count and the shown name come from it, so a name it cannot split shows as "…".

**As built (stage 15, 2026-12-18; fv.fm README "The job runner").** `jobNew` / `jobAdd` /
`jobSplit` (by bytes) / `jobBatches` / `jobScan` / `jobStage` / `jobFolds` / `jobRun` / `jobEnd`.
The pre-scan is not one blocking `find`: `jobScan` runs `find -P ITEMS -printf '%d %D %y%s\n'` (or
`-print` where there is no `-printf`: macOS) as scan batches through the same runner, so it shows
progress and can be cancelled; records carry no names, so newline names cannot fake a count.
A tool that does not exist is found with `type -P` before the fork (127, `TOOL: command not found`,
the same with or without `stdbuf`). Each job's tools carry `__KFM_JOB=MARK` (kfm's pid, the time,
3 random numbers) in their environment. Cancel (Esc, Ctrl+C, Alt+C, a click on [Cancel]; Enter
does nothing, [Cancel] is not the default): SIGSTOP the tool, freeze its tree (ppid rounds 30 ms
apart until two are quiet; `ps -A -o pid= -o ppid=` once per round where there is no /proc), plus
a sweep of `/proc/*/environ` for the mark (Linux and the Windows runtimes: orphans re-parented to 1
and children that show late); then TERM + CONT, 0.5 s, then KILL rounds that re-freeze and sweep
(deadline 1.5 s, 3.5 s on the Windows runtimes), then 3 grace sweeps. A tool that still lives is
`stuck`: not waited for, left with the staging folder to the watchdog. The watchdog (one process
substitution per job, ignores INT TERM HUP QUIT TSTP WINCH PIPE) kills the tree and removes the
staging folder when its pipe ends: kfm done, gone or killed (known limit: a group signal in the
instant between its fork and its `trap` line ends it with kfm). The staging folder is removed only
through `_jsafe` (`T/.kfm-job-PID-K`, a folder, not a link, its parent `-ef` T). UI polls read at
most 30 ms and never fork; the reader cuts a line at 16 KiB. Measured (stage 15): the Windows
runtimes read a pipe one byte per syscall, ~15–19 KB/s, which caps how fast `cp -v` output is read
(stage 18). Test 021_Jobs (93), 71 + 6 mutants killed.

### 6.4 Conflicts (Q4, Q13, Q15)

Asked of the file system, per item (critic H3):

* `[[ -e T/n || -L T/n ]]` — something is there (8.3 aliases and folded names resolve, P9);
* `[[ S/n -ef T/n ]]` — the same file: a copy onto itself is refused; a move that only changes case is a
  rename;
* **fold probe** on every OS (Linux has folding mounts: vfat, cifs, ext4 casefold): the staging
  directory's case-swapped name (§6.3 step 2); when T folds, the source names are folded pairwise too,
  so `README` and `Readme` from a case-sensitive source are one conflict in T;
* **directories are merges** (Q13): for a source directory `d` with `T/d` present, the pre-scan walks
  `T/d` (one `find -print0`) and reports the inner conflicts; Q4's policy applies to them;
* a kind mismatch (a file onto a directory or back) is an error item, never a replace;
* **the last line is the finish**: renames are no-clobber (`mv -n`, GNU / BSD / busybox), so a conflict
  that appeared after the pre-scan — or an NFD/NFC pair bash cannot detect — leaves the item in the
  staging directory and is reported as a late conflict. **The rc of `mv -n` decides nothing** (rev 3,
  FM-P8: it is 0 on a skip with most coreutils and BSD, 1 with coreutils 9.4 on ubuntu 24.04; the
  target was kept on every row): after the `mv`, a staged item that still exists (`-e` / `-L`) is the
  late conflict, one that is gone was placed.

One dialog for all the conflicts of a job: "3 of 120 files exist in /x/y (2 inside folder d):
[Overwrite all] [Skip all] [Overwrite older] [Ask for each] [Cancel]". Cancel or Esc there: back to the
panels without the error box, as in MC (owner, 2026-12-26); the box is shown when an item was refused
before the question, and in a Retry.

**As built (stage 19, 2026-12-23; fv.fm README "Conflicts").** `fv.fm.copyItems ITEMS T [NAME [REF
[POLICY]]]`, POLICY `''` (ask), `all`, `skip`, `older`, `each`. After the scan and before cp: the
kinds are asked of the file system (new, same, merge, conflict, file over folder, folder over file; a
link is never followed), a merged folder is walked on both sides, each name is tied to one entry of T,
and every file that may be replaced has its identity noted (device, inode, size, times, mode) **before**
the question. The finish is planned from what S holds: per folder of T one `mv -n` (new) and one
`mv -f` (replace), run in that folder after a check that it is physically below the held T; the
identity is read again in the batch's own process right before `mv -f`. What S and T hold after it
decides. Decisions and findings:
* **a Retry asks again**: only Skip is kept. Overwrite all / older would hit files that came into T
  meanwhile and that nobody was asked about (critic H1);
* **status 0 of `mv` is not enough on the Windows runtimes**: with the staged `prog` gone, `mv prog`
  takes `prog.exe`; names there are checked by the folder's real entries (`_cfIs`);
* FreeBSD's `find -printf %T@` gives whole seconds: a tool that gives fractions is preferred (JIF);
* a staged copy that vanishes (a virus scanner) is listed in a merged folder; in a folder new to T only
  when cp said something (README, known limit);
* two faults of the job runner (stage 15) that this stage's CI showed: the watchdog's `read -t 0.3` of
  its pipe could block for ever on MSYS2 / Git-bash and the process stayed after kfm (now `read -t 0`
  and a blocking read); without /proc (macOS, FreeBSD) a tool bash had not reaped kept the progress box
  up for ever (`_jreap`).
Tests 025_Conflicts, 032_ConflictsLate, 033_ConflictsUi (about 120–135 per row).

### 6.5 The finish (renames into place)

After the copy into staging succeeded, per top-level item, in one pass grouped by target directory:

| target | finish |
|---|---|
| nothing there | rename into T: one `mv -n -- staged… T/` per target directory per batch; then each staged item still present is a late conflict (§6.4; the rc is not used) |
| a file, policy overwrite (Q5 b) | one `mv -f -- staged… T/` per target directory, after the Q15 checks: a target that is not writable (`[[ -w ]]`) asks (MC's "target is read-only"); a symlink target follows Q15; a target in an unwritable directory is an error item |
| a file, policy skip | left in staging (removed with it) |
| a directory (merge, Q13) | walked: its new entries renamed in per directory, its inner files by the policy, its inner directories recursed; empty staged directories removed |

Cost (critic M7): with staging, "Overwrite all" on 1 000 files in one directory is one `cp` + one `mv`
(~0.3 s on Windows), not two forks per file (~100 s). A rename loses what the old inode carried: other
hard links keep the old content, owner and ACL come from the job, a 0444 target is replaced without
the permission error `cp` would give (critic c1: `mv` rc 0, `cp` "Permission denied") — hence Q15.
A merge into a directory on another mount (a mount point inside T) renames across devices: `mv` falls
back to copy + delete there (slower, still correct); the staging directory stays on T's device.

Ctrl+C or a cancel **during the finish**: renames already done are complete items (each rename is
atomic); the rest stay in staging, which is removed (copy) or kept and named in the error list (move
with sources not yet deleted: nothing is lost either way).

**As built (stage 18, 2026-12-22; fv.fm README "Copy: F5 (stage 18)").** `fv.fm.copyItems ITEMS T
[NAME [REF]]`. T is held open for the whole copy; every batch runs with T as its folder and only
while that is the held one. Items are checked before the scan and after it (jail, S6, not onto
itself, the name free in T, one name each: T's file system is asked about every name, in a probe
folder in S, since a case-sensitive NTFS folder still resolves 8.3 names). Batches `cp -R -P -p -v`
into S; `-v` dropped above 50 entries on the Windows runtimes. What came out is asked of the file
system: a batch with a status or a message is compared (§6.8), a file that is not whole is never
placed, a folder is placed without the entries it lacks and listed. Links that could not be made in
the first pass are made with `ln -s -n`, again while a round makes any (Q16-b). The finish is
`mv -n`; what S and T hold after it decides. Found on the way:
* **a BSD or busybox cp writes two folded names of one folder over each other with status 0**, through
  the first when it is a link: where T folds case, the names inside folder items are read and tried
  before such a cp runs (`_cpNames`); GNU cp refuses the second itself (`--version` asked once);
* **a 0555 folder cannot be renamed into another folder** on Linux and the BSDs (its `..` changes):
  `u+w` for the rename, taken off after, also on a cancel;
* **bash 5.1–5.3 can lose the status of a process substitution that ends at once**; `wait PID` then
  blocks for ever while another child lives (CI, fedora; 11 of some thousand tries in a probe). The
  runner's watchdog wakes such a wait with USR1; a lost status is 254, a failure like any other.
Known limits: README; the names inside a folder are not read on a T that keeps case but folds Unicode
forms (macOS apart). Test 024_Copy (117–140 per row).

### 6.6 Move

* **Same device**: no staging, no copy: `mv -n` renames per directory batch; directory conflicts merge
  by walking (Q13); source directories emptied by the merge are `rmdir`-ed bottom-up (an `rmdir` fails
  on anything left: nothing unlisted is deleted).
* **Across devices** (critic H2): copy into staging, finish, then **verify**: a recursive manifest of
  the source item and of its placed copy (relative path, kind, size; `find -print0` + chunked `stat`,
  numbers only, so names never need parsing). Deleted are **exactly the source files whose manifest
  entry matches**, one `rm -f --` per batch of files, then directories `rmdir`-ed bottom-up. A
  top-level item with **any** skip, error or mismatch inside keeps its whole source and is listed
  ("moved as a copy; source kept: 1 file could not be read"). An unreadable inner file therefore never
  vanishes (`rm -rf` would have deleted it: unlinking needs only the parent's write bit).
* Shift+F6 / F6 of one item onto a new name in the same directory: one `mv -n`.

**As built (stage 20, 2026-12-23; fv.fm README "Move and rename").** `fv.fm.moveItems ITEMS T [NAME
[REF [POLICY]]]` is the copy's own body (`_cpItems` / `_cpRun`, `_mv 1`): the same checks, questions
and finish; F6 (`cmFmRenMov`) and Shift+F6 (`cmFmRename`) share F5's box. After the scan one place,
`_mvRoute`, says how an item goes:
* **s, renamed**: one device by the identity lines *and* a file of kfm's own that kept its inode over a
  rename from the source folder into S. The finish takes the entries from the held source folder, the
  batch's process checking every step of the way (`_jmsrc`); a merge walks down, the folders it emptied
  go by `rmdir`. `--no-copy` where mv has it.
* **r, the same name spelled another way** (`readme` to `README`): two renames through `.kfm-ren-PID-K`.
* **c, copied, compared, deleted**: another device, anything not known, a folder on an overlayfs. A
  manifest and an identity line of every entry before cp (`_mvBase`); after the finish the placed copy is
  compared, the lines of all folders read again before the first rm (`_mvFold`), then `rm -f -- ./NAME…`
  a folder a batch, each file's identity read again in rm's own process, `rmdir` bottom-up. Never `rm -r`.
  Any doubt keeps the item's whole source: `copied; source kept: WHY`.

Found on the way:
* **a rename onto a link to a folder goes through the link** where mv has neither `-T` nor `-h`: a file in
  another folder was overwritten (critic, FreeBSD). Both flags are probed by the very call; without one the
  item is copied. After a rename the entry at the new name must be the one moved (`_mvNew`);
* **macOS' find gives no device numbers**: a mount point inside is told by the identity lines instead;
* **an overlayfs folder renames by a copy or not at all**, depending on its layer: always by c;
* inode numbers are trusted only where a rename was seen to keep them (Windows runtimes, network mounts).

Known limits: README (sizes compared, not contents; a folder further up swapped away and back during a
copy across devices; a write between the last look and rm). Tests 026_Move (about 60 per row) and
027_MoveAcross (44); `FM_MAC=1` on Linux gives them macOS' tools.

### 6.7 Delete

* Batched `rm -rf -- ITEMS…` (S2, S7), with `--one-file-system` (GNU) / `-x` (BSD) where the tool has it
  (critic L3); where it has not, the pre-scan's device check warns "folder d contains a mount point;
  its contents would be deleted too" and asks.
* Errors: the items still present after the batch (`-e` test) are the error list.
* Delete does not stage (nothing is written); cancel stops after the running batch's tool is killed —
  what was deleted is gone, what was not stays (stated in the confirmation's help text).

**As built (stage 17, 2026-12-20; fv.fm README "Delete: F8 (stage 17)").** `fv.fm.delItems ITEMS
[REF [KINDS [YES]]]`; F8 passes the held panel folder as REF and the kinds the question saw
(`d` asked, `e` empty: must stay empty, `l`, `f`). At the job's start (and after the mount question)
each item is re-checked: absolute, no trailing `/`, not `.` / `..`, its folder still the held one,
the jail, S7 (no root, no ancestor of the panel), the kind unchanged; refused items are listed, never
run. Devices: `find -printf %D`, else `stat -c|-f %d` per item, else none; a mount below an item or
the item itself a mount point (a TOP device record) is **always asked** (default No), whatever rm's
flags (uutils rm accepts `--one-file-system` and ignores it); unknown devices, a failed TOP batch or
a record shift ask "cannot tell" for real folders, and the note is shown when there is no device
source. rm flags (`--one-file-system` / `-x`, `--preserve-root=all`) are probed exactly, once per
session, in a private temp folder that carries a marker and is always removed. Batches run inside the
held folder (`cd -P`, checked) with `./NAME` operands: pinned by the fd (`-ef /dev/fd/N`), or where
`/dev/fd` does not name folder fds (macOS) by the physical path kept at hold time; on the Windows
runtimes the operands are held open so the folder cannot be renamed mid-batch, and an operand that
cannot be held (a link) runs alone; a folder that moved never counts as deleted. Empty folders go to
`rmdir`. What is still there is listed (also after a cancel or Esc: `not deleted (cancelled)`);
Retry is never weaker than the first run (the kinds and Yes answers carried, Yes valid only while the
item is the same folder; refusals listed only). Both panels reread, focus kept. Known limits: on
Windows the window between the last check and one lone link's unlink; on macOS a folder replaced by
another at the same physical path; bind mounts of the same file system (§5.5). Test 023_Delete (111).

### 6.8 Errors and Retry

The end-of-job dialog lists every item that is not complete with the tool's message (sanitized):
"Copied 117 of 120; 3 failed: b.txt — Permission denied … [Retry failed] [Close]". Retry runs a new job
over those items with the same answers.

**As built (stage 16, 2026-12-19; fv.fm README "Verify and errors").** `jobManifest ITEMS M` (needs a
staging folder): find through the runner, stdout into sink files in `S/.kfm-mf-PID-K/` (stages 18–20
leave that folder out); `-printf '%y%s %p\0'` only when an exact probe on a 4-byte file of the job's
gets exactly that NUL-ended record (FreeBSD's find ends the format at `\0`: JPV 0), else `-print0`
plus `stat` batches (`-c %s` / `-f %z`, each probed exactly; none: sizes `?`, which never match).
No name passes the LF reader (FM-N3); the parse and the compare are cooperative work batches
(progress, cancel). `mfCompare A B P`: P (`P_i`, `P_p`; `.` = the whole item) is what this job
placed — an entry not covered is `kept`; a bad P is rc 2; no P verifies nothing. Aliases found
without the locale: B's items grouped by kind and size, `-ef` pairwise (capped: past the cap
`alike`). Reasons: gone, unreadable, error (every unflagged item of a failed or cut batch), copy-*,
missing, kind, size, kept, alias, alike; `extra` is information only (VE). VF / VD (bottom-up) list
only complete items' entries (S3). `errNew` / `errAdd` (one row per path) / `errRetry FN ARG…` /
`errEnd VERB TOTAL` with `TFmErrors` (64 wide, Close default, [Retry failed] only with a hook; a
hook that fails gives back every path it did not list). Runner: every tree member alive after a
cancel is `stuck` and handed to the watchdog (`z PID STIME`); a known start time alone decides a
kill (reused pids spared); a watchdog still running after jobEnd's wait is waited for by the next
job. Open for stage 20: FM-N5 (TOCTOU between the compare and `rm`). Test 022_Verify (88).

### 6.9 Refresh

After a job, a command, F7, F8 and Ctrl+R: both panels are read again, focus kept on the same name (or
the next if gone), marks kept for names that still exist. No polling in v1 (Q12).

## 7. Shell integration

### 7.1 The command line

* Row `H−2`, prompt = the active panel's directory (`~` for `$HOME`, cut from the left with `…`).
* Typing goes to the command line while a panel has the focus (Q9); arrows, PgUp / PgDn, Home / End,
  Insert go to the panel when the line is empty; with text, Left / Right / Home / End edit it.
* Enter with text: run it; on an empty line: the panel's Enter.
* **Ctrl+X p** inserts the focused name, **Ctrl+X t** the marked names (MC), quoted with `printf %q`;
  menu items do the same; Alt+Enter is an extra where it arrives (WT and conhost take it for full
  screen); Ctrl+Enter is not used (fv.keyboard: never produced by a legacy terminal).
* `cd DIR` alone is not run: the panel changes directory (`cd -`, `cd ~`, `cd` work).
* History: Alt+P / Alt+N and a list (fv.histlist); in-session in v1.

**As built (stage 11, 2026-12-17; fv.fm README "The command line").** `TFmPrompt` + `TCmdLine` (never
focused: TFmApp routes keys to it, `fv.fm._clRoute` after the quick search). Space always went to the
line (Q9) until FM-D21: on an empty line it marks; `+` `-` `*` are masks only on an empty line; Up / Down / PgUp / PgDn /
Ins always go to the panel. The line shows the terminal cursor while the panels have the focus
(`fv.views.cursorView`). A lone `cd`: words quote-removed first, then bash's rules (`--`, `-` = the
panel's previous folder, `~`, CDPATH, Windows `X:` / `X:\` / `\\host` forms); anything else runs as a
command. Ctrl+X Ctrl+P / Ctrl+T insert from the other panel; an insert that does not fit is refused
whole. Paste: TAB a blank, CR / LF or bytes the line cannot keep refused with a box. Alt+H: the history
list (`TFmHist`, Ctrl+C closes it). The child's OLDPWD is the panel's previous folder; KBOOL_HOME is
not passed on. A removed active folder: the `_cannot` box, `Not run`.

### 7.2 Running a command (FV `DosShell`, stage 10)

1. `fv.app` gets FV's `DosShell` (cmDosShell) and `fv.app.dosShell [CMD]`: `doneEvents` + `doneVideo`
   (cooked mode, the main screen, the reader and watchdog stopped — or the reader steals keys from
   `less`), run CMD (or `$SHELL` with "type exit to return"), then `initVideo` + `initEvents` and a full
   repaint (fv.video's re-init rule).
2. **Ctrl+C around the child** (critic M5): the child is in kfm's process group, so a tty Ctrl+C
   reaches both. While the child runs, kfm sets `trap : INT` (a handler, not `''`: an ignored SIGINT
   would be inherited ignored by the child) and puts its own handler back after the child ends; the
   child gets SIGINT with its default disposition. **The child runs in the foreground** (rev 3,
   FM-P7, stage 0-4 on 13 pty rows): `bash -c CMD` as a plain command gets Ctrl+C (rc 130) and kfm
   lives on. A `CMD &` child would not: a non-interactive bash starts a background child with SIGINT
   ignored, and the child cannot undo it (`bg=noINT`). Should a background child ever be needed, it is
   `( trap - INT; exec CMD ) & pid=$!` and the wait is looped — `wait "$pid"` returns 130 as soon as
   the trapped SIGINT arrives while the child runs on:
   `wait "$pid"; rc=$?; while (( rc > 128 )) && kill -0 "$pid" 2>/dev/null; do wait "$pid"; rc=$?; done`.
   The foreground form needs no `wait`: the reader and the watchdog are already stopped by `doneVideo`.
3. The command runs in the active panel's directory with the terminal, as `bash -c CMD` (Q2): a child,
   so `cd`, aliases and functions of the user's shell do not apply. Its status shows in the mini status.
4. Its output stays on the **main screen** (the fm draws on the alternate one). **Ctrl+O** switches to
   the main screen and back on any key — two escape sequences, no process.
5. Both panels are refreshed.

**As built (stage 10, 2026-12-17; fv.app README "DosShell and the main-screen view").**
`fv.app.dosShell [-C DIR] [--] [CMD]` (`TApplication.DosShell`, `cmDosShell`); the child's status in
`FV_APP_SHELL_RC`; rc 0 ran, 1 the terminal could not come back, 2 refused. The child runs in the
foreground (no wait by pid); with the TUI live its fds 0 / 1 / 2 that are not a tty come from the
terminal. INT is ignored (`''`) from before `doneVideo` until `initVideo`'s raw `stty` is back
(fv.video `__FV_VI_HOLD`, `_intrap`) and is `:` only while the child runs — stage 10 critic H1: a
typed Ctrl+C in the ~0.2 s re-init window killed kfm. Only INT: bash ignores SIGQUIT itself. The
first `stty -g` save is kept across re-inits (a child's `stty -echo` never reaches the next child or
the exit). A size change meanwhile goes through the application's HandleEvent as `cmResizeApp`. The
main-screen view (`fv.app.showMainScreen`, Ctrl+O): the mouse off and the cursor shown (as MC), only a
key ends it, pending events kept. Limit FM-O4: fv.drivers keeps no record of `initEvents any`. Pty
tests: fv.app 018, also on BSD `script(1)` (macOS, FreeBSD; `stty` compared without `pendin` on
Darwin).

Cost: `initVideo` + `doneVideo` ~0.2 + ~0.14 s with the reader on MSYS2 / Cygwin; `fm.shellout`
measures it.

The terminal state (rev 3, FM-P15, stage 0-4 / 0-6 on 13 pty rows): after `doneVideo` every flag
fv.video set (echo, icanon, ixon, the undefined control characters) is back, during the child and at
the end; raw mode after a re-init equals the first. On macOS one field differs, `pendin` — a status
bit the Darwin tty sets itself when `icanon` comes back on (queued input is retyped at the next
canonical read), which no `stty` restore can keep clear. Not an fv.video bug; stage 10's pty test
compares `stty -a` without `pendin` on macOS.

### 7.3 Ctrl+C in the fm itself (Q14)

fv keeps `intr`, so today Ctrl+C anywhere quits (the terminal restored, status 130) — and through the
wrapper the shell `cd`s to the panel. MC users press Ctrl+C to clear the command line. Q14 decides;
the recommended mode makes Ctrl+C a key: clear the command line, cancel a dialog, cancel a job; F10 /
Alt+X quit; a SIGINT from outside (`kill -INT`) still quits with the restore. During a job, Ctrl+C is
cancel in both modes (S5 makes a killed `cp` harmless).

**How (rev 3b, stage 2 critic H1; FM-D14 kept as approved).** fv.serve's SIGINT counting cannot tell a
typed Ctrl+C from `kill -INT` (bash's `read -n` turns ISIG back on while it waits). Instead kfm runs
fv.video with **`FV_VIDEO_CTRLC=key`**: initVideo's raw-mode `stty` also sets `intr undef` (no extra
fork; the saved `stty -g` restores it on every path), so the terminal sends **no** SIGINT for a typed
Ctrl+C — it arrives as the byte 0x03 = kbCtrlC on every pty, also while `read -n` has ISIG on, and the
kitty report is the same key (`__FV_KB_ISIG=0`). No child in kfm's process group is hit by a typed
Ctrl+C. A SIGINT from outside quits with the terminal restored (130), as SIGTERM (143) and SIGHUP (129)
do; kfm sets no trap, so a caller's INT trap survives. It must be in initVideo's own `stty` (a later
`stty` is undone on the Cygwin-family runtimes by the reader's in-flight read restoring its saved
termios: critic probe 3). **Windows consoles (stage L, 2026-12-26):** in WT and conhost with Git-bash a typed
Ctrl+C is the key and never quits, as in mintty. Only the MSYS2 runtime 3.6.9 loses it (no byte, no SIGINT:
its terminal is read by the reader, a background process); README, Windows notes.
fv.serve's README claim "Cygwin-family ptys send SIGINT whatever the terminal settings" is contradicted
for `intr undef` (fv.video 029, fv.fm 006 on Cygwin); fv.serve's README is reworded (stage 24). **Ctrl+C in a
box** is an Esc, in one place (`fv.fm._appGetEvent`, kcl 2bfb46f): until then only the boxes with a handler of
their own closed on it.

### 7.4 F3 / F4 in v1

* F3 runs `${PAGER:-less}`, F4 `${VISUAL:-${EDITOR:-vi}}` on the focused file through `dosShell`; the
  name is one argument; `$PAGER` / `$EDITOR` with options are split into words, as git does.
* No pager: `bin/fvdlg --textbox FILE 0 0` (a separate process: fv.dlg is not loaded into fv.fm). No
  editor: a message. Shift+F4: a new file name, then the editor.
* As built (stage 12): F3 on a folder (or a link to one) enters it, as MC does; on `..`, a device, a
  pipe: nothing. The value of `$PAGER` / `$VISUAL` / `$EDITOR` is split at blanks with no quote
  removal and no `eval` (a value that is itself an executable file is one word); the first word is
  found by `type -P`. The name is the last word, `./NAME` when it begins with `-` or `+`. fvdlg comes
  from `$KBOOL_HOME/bin` (run by `$BASH`), else `PATH`, else a message. Shift+F4 is `cmFmNew`; the
  editor is looked up before the name is asked. Status 0 shows nothing; fvdlg's status never
  (FM-O5: a file it refuses looks like Esc).

### 7.5 `cd` on exit

`kfm --cwd-file FILE` writes the active panel's directory and a NUL to FILE ~~at exit (also after Ctrl+C,
not after a crash)~~ — **as built (stage 11):** at the start and on every change of the active folder
(kfm sets no traps, so it cannot write at exit); a quit by any path, including a crash, leaves the last
active folder. FILE must be a regular file or `/dev/null` (else 255); it is made only after the folder
and terminal checks; a caller's `noclobber` does not stop it. The wrapper (`kcl/fv.fm/examples/kfm.bash`,
errexit-safe: `rc=0; command kfm … || rc=$?`):

```bash
fm() {
    local f rc=0 d=''
    f=$(mktemp "${TMPDIR:-/tmp}/kfm.XXXXXX") || return
    command kfm --cwd-file "$f" "$@" || rc=$?
    if [[ -s $f ]]; then IFS= read -r -d '' d < "$f" || :; if [[ -d $d ]]; then cd -- "$d" || :; fi; fi
    rm -f -- "$f"; return "$rc"
}
```

## 8. Keys and mouse

### 8.1 Keys (v1)

| key | action | key | action |
|---|---|---|---|
| Up / Down / PgUp / PgDn / Home / End | move | Tab | the other panel |
| Enter | open a directory / run an executable via the command line | Ctrl+PgUp, Backspace on an empty line | `..` (focus on the directory we came from) |
| Insert, right click; Space on an empty line | mark and move down; mark, count a folder's size, stay (FM-D21) | `+` / `-` / `*` on an empty line | select by mask / unselect / invert |
| Ctrl+S, Alt+letter | quick search | Ctrl+R | re-read the panel |
| Ctrl+U; Ctrl+L | swap the panels; the statistics (FM-D21) | Alt+. | dot files on / off |
| F3 / F4 / Shift+F4 | view / edit / new | F5 / F6 / Shift+F6 / F7 / F8 | copy / move / rename / mkdir / delete |
| F9 | the menu bar | F10, Alt+X | quit |
| Ctrl+O | the main screen | Ctrl+X p / Ctrl+X t | the focused / marked names into the command line |
| F1 | the key list | Ctrl+C | Q14 |

**Interceptions** (critic M3): TListViewer maps Ctrl+S/D/E/X/A/F/G/V/R/C/H to cursor keys
(`__FV_VW_C2A`, fv.views.sh:348), takes Ctrl+PgUp as "the page's first item" and Space as
SelectItem. `TFilePanel.HandleEvent` handles Ctrl+S, Ctrl+R, Ctrl+X (prefix), Ctrl+U, Ctrl+PgUp and
Space (a mark on an empty line, FM-D21) **before** `inherited`, and drops the other WordStar mappings (Ctrl+E
/ D / A / F / G / V / C), so no key does two things.

### 8.2 Quick search

`TSortedListBox`'s behaviour on the fm's order: after Ctrl+S (or with Alt) typed characters build a
prefix in the mini status; the focus jumps to the first match (bytes; case-insensitive when the
directory folds case); Backspace shortens; Up / Down / Esc / Enter end it; Ctrl+S again: the next.

### 8.3 Mouse (D8)

Click on a row: focus (and the panel); double click: Enter; right click: mark; wheel: scroll; click on
a key-bar item: its key; click on the command line: focus it.

### 8.4 What the test-matrix terminals send

termcheck run 20261111-015933:

| terminal | does not arrive | consequence |
|---|---|---|
| Windows Terminal | F11, Shift+Click; Alt+Enter is full screen (not tested by termcheck) | Alt+Enter only an extra |
| conhost | Shift+Click; Alt+Enter is full screen | same |
| mintty (Git-bash, MSYS2, Cygwin) | **Alt+F1 … Alt+F12**, Ctrl+Insert; Shift+Insert pastes | the drive menus are F9 items; no Ctrl+Insert use |
| the owner's machine | F12, Shift+F12, Alt+End, Alt+PgUp / PgDn (taken) | none used |

**To verify** (never tested by termcheck): Ctrl+S (`ixon` is off in raw mode; does bash's per-read mode
switch keep it off?), Ctrl+O (`discard` is undefined by fv.video), Ctrl+U, Ctrl+R, Ctrl+X, Alt+.,
Alt+Enter, Alt+P / Alt+N. They go into termcheck's key list and the live checklist (stage 24), run
only after the owner's go. Every action also has an F9 menu item, so a key a terminal swallows costs
speed, not function.

### 8.5 The menu, the key list, the settings — as built (stage 21)

* **F9**: a `TMenuBar` made over row 0 of the application for one run and removed after it (`fv.fm._menu`, not
  `fv.menus.menuBar`: the desktop never moves). `Left File Command Help Right`, the first highlight on the active
  panel's item. The items show the present settings (`* `); a command carries its target value (`cmFmSet0_sort_size`).
  One dispatcher, `fv.fm._mcmd`, calls what the keys call. F9, F10, Ctrl+C and Esc close it (`fv.fm._kmap`, in
  `TFmApp.GetEvent`, only while it runs); F10 never quits from an open menu.
* **F1**: `fv.fm._klist` / `_keys`, a scrollable list; `029_Help` sends every key it names and checks that something
  happens, and that every key-bar binding is named. **F2**: a message (no user menu before §2.4 rank 5).
* **Settings** (FM-D19): `fv.fm._cfgPath / _cfgRead / _cfgOpen / _cfgSave / _cfgEnd`. A text file read as data, written in
  place (a symlink stays), settings at each change, folders and active side at the end of the session. Headless without
  `KFM_SETTINGS`: off, so no test touches the user's file (`fm_init` sets it empty). As root with another user's HOME: read only.
* Case-insensitive name order (FM-D6, Q6 c) is not in the menu: §2.4 rank 12.
* **Found**: bash 5.3 of Git-bash and MSYS2 drops a CR in `local -a x=("$v")` (FM-N13); fixed in fv.fm, 001 refuses the form.

### 8.6 The screen — as built (stage 22)

* **Minimum 40 x 12** (`__FV_FM_MINW / _MINH`; both 0 = off, a hook for tests). Boxes are laid out by `fv.fm._scr`, never for less than that, so
  one that comes up on a smaller screen is right later. Smaller, or a box larger than the screen after a resize: the **cover** (`fv.fm._cover`), a view over
  the application; `fv.fm._covGet` is the one place that drops keys, presses and pastes. F10 / Ctrl+C quit only with no box and no job. Jobs go on.
* **Resize**: `fv.fm._resized` after every cmResizeApp: `_layout` (all bounds computed, no GrowMode sums, so there and back gives the same screen), `_recentre`
  (every modal child of the desktop), an open menu closes with nothing chosen.
* **Menus on few rows**: no separators, then submenus (Order, Options; New, Select). At 80 x 24 as before.
* **ASCII**: `__FV_FM_ELL` / `_DOTS` (`~`, `...`), set by `fv.fm._ell` after the start, a resize and a shell-out. **Wide names**: `_nm` gave the last cluster's width in RESULT; `_rows` counts cells.
* Tried in live terminals 2026-12-26 (`live/RESULTS_2026-12-26.md`): Esc / Ctrl+C now close an open box under the cover. At 40 x 12 the "each" question still cuts the end of its date lines.

### 8.7 The settings box — design (stages 25a and 25b, FM-D22)

Built 2026-12-27 (stages 25a and 25b); revised after two critic's rounds on 2026-12-26. The aim: a new setting in a group that exists is one row in a table
and the code that uses it.

**Menu, table, box**

* **Menu**: `Left File Command Options Help Right`. `Options` holds one item per group (`cmFmOpt_GROUP`, one handler). The
  six names take 43 columns, so on a narrower screen `Command` is `Cmd` (39). The panels' settings stay in `Left` / `Right`; their
  submenu `O~p~tions` on a low screen becomes `Dis~p~lay` (the same hot letter), so that there are not two.
* **Settings table**: key in the file, type (text, yes / no, one of a list), default, the values allowed with their texts, the
  variable that holds the value, group (none for the panels' keys: no box), label, short label for a narrow screen. `folder` (encoded,
  read into `KF`) and `active` (`_side`) stay special cases in the code.
* **Group table**: name, menu text with its hot letter, box title, in the menu's order. Both tables are read at each use, so a test
  can add a group.
* **Box**: made from a group's rows, for one run: an input line, a check box or radio buttons; `[OK]`, `[Cancel]`. It fits 40 x 12
  (10 rows with the frame: three input lines at most); a group that does not fit is split in two. Nothing changes before OK.
* **First group**, `Viewer and editor`: `programs.viewer` (F3) and `programs.editor` (F4, Shift+F4), both text, empty by default.
  Labels: `Viewer (F3), empty: $PAGER or less`, `Editor (F4), empty: $VISUAL, $EDITOR or vi`; narrow: `Viewer; empty: $PAGER or
  less`, `Editor; empty: $VISUAL, $EDITOR, vi` (35 cells, the most that fits at 40 columns).

**A program's text** (`programs.*` only; `$PAGER` / `$VISUAL` / `$EDITOR` keep today's split)

1. Blanks only: the same as empty.
2. A text that is itself an executable file is one word, as today.
3. Else it is split at blanks. `"` switches quoting on and off anywhere in a word and is dropped; `""` alone is an empty word; a `"`
   itself cannot be written. `'`, `$`, `~`, `*` and `\` are themselves; nothing is expanded or `eval`ed.
4. The first word is a command on PATH or an absolute path. Absolute is `/…`; on the Windows runtimes also `X:/…`, `X:\…` and `\\…`,
   and there `\` in the first word becomes `/` for the check and the run (Cygwin's bash 5.2 finds no `C:\…` command, probed; the
   stored text stays as typed). A first word with a `/`, on the Windows runtimes also one with a `\`, is a path; a relative path counts
   as not found, by rule 2 too: kfm and the panel may be in different folders.

* **OK** checks the fields from the top, but not an unchanged one, nor a text already answered Yes while this box is open. An open quote: a
  message. A program not found: a question whether to keep it (one settings file may serve several systems). After the message, No
  or Esc the box stays open on that line and nothing is stored. The box's own `Valid` does this (a small class on TDialog, as
  `TFmConflict` is); a `TInputLine` `Validator` cannot: it gets the text without the line, and a group asks its lines last first.
* **F3 / F4** with a set program that is not found, or an open quote that came from the file: a message box that names the text and the
  menu item, nothing run. No quiet change to `less`, fvdlg or `vi`. F3 on a folder still goes in, whatever the program.

**The file** (the same one, FM-D19)

* **Re-read**: kfm writes the whole file from memory, so another open kfm would undo a program set meanwhile. Right before every
  write, and when a box opens, the keys that have a group and the unknown lines are read again: never the panels' keys, folders or
  side (`_set` has changed the panel already when it calls the write). For the panels it stays "the last change wins".
* **Pending**: a box value changed here and not yet in the file. No re-read touches it, `_cfgEnd`'s included. A write that worked clears
  it; one that failed, or a session that does not write, leaves it for the session. A pending value is reason enough for `_cfgEnd`
  to write. So `_cfgSave` must tell whether it wrote (today: 0 in every case).
* **Missing things**: every known key is always written, an empty one as `key=`. A key that is not in the file leaves the value in
  memory.
* **A cut file**: the file is written in place and in pieces, so another kfm can read a part of it (seen in a probe under stress, once in the
  middle of a program's name), and a full disk can leave one. `active=`, the last line, is the end mark: a re-read of the grouped keys and
  the unknown lines counts only when the file has a line `active=left` or `active=right`; else it changes none of them in memory. Only a
  file that starts with kfm's own first line, or holds a part of it and nothing more, can be cut; one that starts otherwise was written by
  the user and counts without `active=` (the critic of 25a's code: programs typed into a new file from within kfm were lost at its end). At
  the start every valid line counts, and what `_cfgEnd` reads for the panels stays as it is today (030 has a file without `active=`).
* **Unknown lines** are kept: an older kfm must not drop a newer one's settings (from 25a on; the versions before it do). Kept is a line
  that matches `^[A-Za-z0-9_][A-Za-z0-9_.-]*=`, 16384 bytes at most, byte for byte but for a CR at its end, never through `_cfgEnc`
  (its `%25` would grow at each write). Comments are not kept: kfm's own header holds a `=` too and would pile up.
* **Order**: header, the keys with a group, the panels' keys and folders, the unknown lines in their order, `active=` last (two checks of
  030 want `right.folder=` right before `active=`). 256 lines are read, not 64; unknown lines that would push the file past that are dropped. The same key twice: the last
  valid one counts, one line is written. A known key with an unknown value: the value in memory is written.
* **Failures**: a write that fails at OK is told each time (a panel's change: once a session, as today). When the session does not write
  (off, or read only), OK says that the values hold for this session only.
* **Limits**, for the README: no lock, so of two writes at the same instant one can be lost; F3 / F4 use the value in memory until the
  next re-read; a pending value is written at the next chance, also over one that another kfm has stored since.

**Whose program runs**: until now the settings file was harmless data; from here on whoever can write it chooses what F3 and F4 run
(README, "Safety"). As root (EUID 0) an existing file that root does not own (`-O`), whatever named it
(`HOME`, `XDG_CONFIG_HOME` or `KFM_SETTINGS`), leaves `programs.*` out both ways: they are not taken from it, and a write puts their lines
back as they were, or none when there were none (this goes before "every known key is always written"). A value set in the box then stays
pending for the session, is no reason for `_cfgEnd` to write, and OK says "this session only". A file that does not exist yet counts as
root's: root makes it, and owns it.

**Programs with a window**: kfm waits for the command. One that stays until its window is closed holds kfm that long; `code`
normally returns at once. On Git-bash and MSYS2 `start PROGRAM` should be the way round; read from the script, **not tried**. It
goes through `cmd`, so names with `%` or `&` need a look before the README recommends it. A check box "do not wait" is a later decision.

## 9. Performance

All timing on the GitHub CI bench (`tools/bench`, perf branches), as ratios within one run where the
target is relative; laptop numbers are estimates. A new bench suite **`kfm`** (stage 23).

### 9.1 Targets (rev. FM-D20, 2026-12-25; measured: run 51719420290, a slow host runner; the same code is some 20 % faster on others)

| row | target (CI Linux host, 80×24 unless named) | measured after stage 23 (before) |
|---|---|---|
| `fm.start.frame` launch → first frame through the image | tracked (~0.25 s) | 251–303 ms (253–318) |
| `fm.paint` first paint, two real panels | tracked, not a gate (FM-D17) | 38 ms (47) |
| `fm.down` inside the page (rule 4 through `Painter`) | ≤ 7 ms (was 4) | 6.4 (7.9) |
| `fm.pgdn.{ascii,cyr,cjk}` | ≤ 15 / 18 / 27 ms (was 8) | 14.1 / 16.8 / 24.4 (20.6 / 39 / 95) |
| `fm.tab` panel switch | ≤ 32 ms (was 20) | 30.4 (32.5) |
| `fm.open.1k` / `fm.open.10k` read + sort + paint | ≤ 0.15 s / ≤ 1 s | 75 / 362 ms (170 / 1380) |
| `fm.open.100k` (Linux rows) | ≤ 10 s, Esc honoured within 0.5 s | 4.2 s, Esc 307 ms (13.5 s, 3730 ms) |
| `fm.sort.size.10k` | ≤ 0.25 s (was 0.2) | 235 ms; 195 in run 51711427038 (922; 696) |
| `fm.copy.1k` 1 000 small files | ≤ `cp -r` of the same tree + 0.5 s (was 0.3) | 520 ms, `cp` 38 (1918) |
| `fm.copy.10k` 10 000 small files | ≤ 4 × `cp -r` in the same run (was 1.3) | 1303 ms, `cp` 349 (7711) |
| `fm.shellout` `true` round trip | ≤ 0.5 s Linux; Windows as a ratio | no bench row |
| `fm.idle.cpu` | ≤ 120 ms CPU / 10 s (fvserve's idle) | 71 ms (313); Git-bash and Cygwin 125, MSYS2 187 |

Windows and macOS rows: ratios to Linux, tracked, not gating (D20).

### 9.2 Keypress to frame

The per-key path stays fork-free (rule 1): directory reads, `sort -z`, operations and shell-outs are
the only forks. A test runs the key paths with `PATH=''` (fv.app 009's pattern).

### 9.3 The deferred fv speed stages 3v-2 … 3v-5

Deferred by the owner (2026-11-21) "until after the widget stages / the file manager, measured on a
real app". Stage 23 is that point: with `fm.paint` and `fm.pgdn.*` on CI, the remaining 3v levers (the
bar's column write 10.13, the whole-screen write path R9, the wide put path; 3v-1 did V1, V2, V5) are
measured on the fm scene and the ones that move the fm rows are done. A resumed 3v gets its own design
note and critic (it changes fv.video).

### 9.4 As built (stage 23, 2026-12-25)

The bench suite `kfm` (tools/bench/kfmcases.sh) and four speed-ups, each with its own critic; the
design is in [`STAGE23_SPEED_DESIGN.md`](STAGE23_SPEED_DESIGN.md).

1. **Copy, move, delete** (kcl 82349e8, ae52ca0): one progress box a job, drawn at most 10 times a
   second; the scan and `cp -v` write to a file in the staging folder which the polls read in blocks
   (`_jlive`, `_jtail`); the tool's own process tells the watchdog its pid (`_jtell`). S1–S12 are
   untouched: staging, the checks before each rename and the compare are what is left of the time.
2. **Idle** (650debb): 0.25 s waits after 20 quiet reads, the status line drawn only when it changes.
3. **Big folders** (80752cb): tdirectory takes a slice's `stat` answer whole (`_statAll`); `_view`
   copies whole arrays; one sort by key does reversed and folders first, above 4 000 entries by an
   external `sort` that carries the names along.
4. **Keys** (8a06f1b): fv.video's wide fast path takes rows that mix box drawing and wide characters,
   colour runs are compiled once (`_runc`), a page of full mode is composed in passes (`_paintf`),
   moving keys go straight to the panel. Of 3v, only what these rows needed was done; the bar's column
   write moves no kfm row. Left out: C6 (6.6 % on one row, below the 8 % asked for), C9 (a wrong list
   on wide rows, small gain), panels without `ofTopSelect` (the other panel became active after a box).

Found on the way: a kfm killed while a tool starts could leave the tool running (every platform before
`_jtell`; on the Windows runtimes also after it, as an exec changes a process's start time: `_jkill`
now looks for the job's mark, kcl 7a376ae).

What keeps the rest: about 1 100 commands for a Down, most of them fv.views' event loop; Tab redraws
both panels' frames.

## 10. Testing

* **Headless first**: `FV_APP_HEADLESS=1`, keys from a file, frames to an fd, fv.video's VT model
  (`fvv_vt.sh`); `kfm --fv-headless --fv-keys F --fv-out F --fv-size WxH` as fvdlg has.
* **`fm_testlib.sh`** (stage 3): the fixture builder (odd names, nested trees, links where native links
  exist, else SKIP: ENV), the **manifest** (path, kind, size, `cksum` of contents: one fork per tree),
  the jail assertion (S8 set in every test), a **slow `cp` shim** placed first on `PATH` for cancel tests
  (sleeps between items, then runs the real tool; critic M6), and the mutant harness (a list of
  `sed` mutants of `fv.fm.sh` per safety rule, run by the critic).
* **Pure-function tests**: sort (incl. 128 TiB sizes, negative mtimes, `LC_ALL=en_US.UTF-8` and
  `GLOBSORT` set), filter, marks by name and the mirror, focus restore, fold probe, conflict detection,
  batch splitting, the physical jail.
* **Operation tests** compare manifests before and after; every S-rule has a test that fails on its
  mutant. Directory merges: target `d/{x old, y}`, source `d/{x new}` under each Q13 / Q4 answer.
* **Cancel tests**: the slow-`cp` shim; cancel mid-batch and mid-finish; Ctrl+C (SIGINT to the test
  process) mid-batch; assert the target's manifest equals the pre-job manifest plus fully placed items.
* **pty tests** (`script(1)`: util-linux `script -q -c CMD /dev/null` on Linux, MSYS2, Cygwin; BSD
  `script -q /dev/null CMD…` on macOS, FreeBSD; Git-bash and Fedora 44 have none: ENV): the shell-out
  restore (`stty -a` compared, `pendin` ignored on macOS: §7.2), Ctrl+O, Ctrl+C in a foreground
  child. Stage 0-4's `fmprobe.sh` is the working prototype.
* **Gate**: each stage runs its own test files locally (no full suites on the laptop); the full
  `ktests/tools/gate.sh` runs on GitHub CI (16 rows) on a perf push; `kcl/tests` lints pass for the new
  unit.
* **Live checks by the owner only**, after "можно тестировать": `kcl/docs/dev/fm/live/LIVE_FM.md` in
  the style of `../fv/live/LIVE_CHECKS.md` (English, numbered click-level steps, WT / conhost /
  mintty / Linux over ssh, a fixture tree made by a script under `%TEMP%`, never the owner's files),
  with the §8.4 keys to verify.

## 11. Stages

One subsystem × one concern, ~≤ 300 changed lines of unit code (tests extra), own tests, CI gate.
**Core** = an independent critic after the worker. Worker → supervisor review → critic (core) → fixes →
commit; pushes only on the owner's word.

| stage | subsystem × concern | lines | core |
|---|---|---|---|
| **0** | CI probes (perf branch, throwaway): 0-1 listing (today vs stage 1, 1k / 10k / 100k Linux); 0-2 sort strategies and the `sort -z` threshold; 0-3 tools per row: GNU / BSD / busybox `cp -v` timing and buffering, `stdbuf`, `sort -z`, `find -printf`, `mv -n`, `rm --one-file-system` / `-x`, BSD `cp -R src/` trailing-slash semantics, the Windows link mode (S11) on Git-bash, MSYS2, Cygwin; 0-4 shell-out, Ctrl+O, `trap : INT` around a child, Ctrl+S under bash's mode switch, on a pty; 0-5 a row-painter prototype in the bench's two-panel scene; 0-6 (re-run) the stty fields around `doneVideo` — **done 2026-12-16** ([`STAGE0.md`](STAGE0.md), §R3) | ~250 throwaway | — |
| **1** | tdirectory × listing: fast `getEntriesInfo` (relative names, inlined loop; 037 unchanged + a differential test vs the old body) and the chunk API `entriesBegin` / `entriesStat` / `entriesEnd` | 220 | **yes** |
| **2** | fv.fm × skeleton: unit, `TFmApp`, layout, key bar, empty command line, `bin/kfm` (fvdlg prologue, image), headless options, quit | 300 | — |
| **3** | fv.fm tests × `fm_testlib.sh`: fixture builder, manifest, jail assertion, slow-`cp` shim, mutant harness | 250 (test code) | — |
| **4** | fv.fm × panel model: chunked read, `..`, name order (global `GLOBSORT=` + `local LC_ALL=C`, §5.3), sort modes with key checks, dirs first, hidden filter, marks by name + mirror, focus by name, refresh | 300 | **yes** |
| **5** | fv.views × the `Painter` field: `_lvDraw` / `_lvRows` call it, rule 4 kept for custom rows; output without it pinned | 120 | **yes** |
| **6** | fv.fm × panel painter: full / brief modes, header, titles, per-row colours, mini status, sanitized names, caches | 300 | **yes** |
| **7** | fv.fm × navigation: Enter / `..` / Ctrl+PgUp with focus restore, Tab, Ctrl+R, Ctrl+U, Alt+., the §8.1 interceptions, unreadable directories, the drive dialog, the mouse | 300 | — |
| **8** | fv.fm × quick search | 150 | — |
| **9** | fv.fm × selection: Insert, right click, `+` / `-` / `*` masks, totals — **M1 done** (fv P6's two-panel example, Q11) | 220 | — |
| **10** | fv.app × `DosShell`: `fv.app.dosShell [CMD]`, the main-screen view (Ctrl+O), `trap : INT` around the child, wait by pid, pty tests | 220 | **yes** |
| **11** | fv.fm × command line: `TCmdLine`, routing (Q9), run in the panel directory, `cd` intercepted, Ctrl+X p / t, history, Ctrl+C mode (Q14), `--cwd-file` + the wrapper | 300 | **yes** |
| **12** | fv.fm × F3 / F4 / Shift+F4 via `$PAGER` / `$EDITOR`, the fvdlg textbox fallback — **M2 done** | 120 | — |
| **13** | fv.fm × physical path checks: the jail (S8), into-itself (S6), the join rule, no-follow of the last component; used by every later stage | 150 | **yes** |
| **14** | fv.fm × mkdir and the confirmation dialogs (delete's dialog built, no delete engine) | 150 | — |
| **15** | fv.fm × the job runner: staging directory lifecycle, pre-scan (`-print0`), chained batches in a process substitution, Idle / GetEvent polling with the bash < 5.3 rules, wait by pid, `TFmProgress`, cancel and Ctrl+C = remove staging (S4, S5, S9, S11, S12) | 300 | **yes** |
| **16** | fv.fm × verify and errors: recursive manifests, `TFmErrors`, Retry failed | 250 | **yes** |
| **17** | fv.fm × delete on the runner: batched `rm -rf` with `--one-file-system` / `-x` or the mount warning, S2 / S7, errors by `-e` after the batch | 150 | **yes** |
| **18** | fv.fm × copy: the dialog, staging, the finish for targets that do not exist, late conflicts left in staging | 250 | **yes** |
| **19** | fv.fm × conflicts: the `-e` / `-ef` tests, the fold probe and pairwise folding, the merge walk of the target side, Q4 / Q13 / Q15 policies, overwrite by rename with the writability and link checks, `TFmConflict` | 300 | **yes** |
| **20** | fv.fm × move: same-device renames + merges + `rmdir` bottom-up; cross-device copy + finish + manifest verify + delete of verified files only; rename in place — **M3 done = v1 feature-complete** | 300 | **yes** |
| **21** | fv.fm × the F9 menu and options (sort, mode, hidden, drive, swap, name-insert items, about), F1 key list | 250 | — |
| **22** | fv.fm × screen: resize, 200×50, a minimum size, ASCII mode, 16 colours, wide-name cuts | 200 | — |
| **23** | bench × `kfm` suite (§9.1), targets fixed; fv 3v-2 … 3v-5 on the fm rows if the owner agrees | 250 + 3v | **yes** (3v part) |
| **24** | docs × fv.fm README (keys, safety rules, Windows notes, costs), CHANGELOG, `live/LIVE_FM.md` + termcheck items for the §8.4 keys, fv P6 closed | docs | — |
| **25a** | fv.fm × the settings table, the file's rules, the programs of F3 / F4 from the file (§8.7, FM-D22); **after kfm is in main** (card: STAGE25_CARD.md); a critic's round, as it can lose the user's settings | 200 | **yes** |
| **25b** | fv.fm × the `Options` menu and its box `Viewer and editor` (same card) | 200 | — |
| **L** | the owner's live check (only after "можно тестировать"): keys, mouse, resize driven 2026-12-26 (`live/RESULTS_2026-12-26.md`); left for the owner: VS Code, dragging, Part 6 | — | — |

Order: 0 → 1 → 2 → 3 → 4 → 5 → 6 → 7 → 8 → 9 (M1) → 10 → 11 → 12 (M2) → 13 → 14 → 15 → 16 → 17 → 18
→ 19 → 20 (M3) → 21 → 22 → 23 → 24 → L → main → 25a → 25b → ledger FM-N24. Stages 5 and 10 (other units) can run beside 4 and 7–9.
About 5 350 lines of unit and test-library code in stages 1–24; **14 core stages** (1, 4, 5, 6, 10, 11,
13, 15, 16, 17, 18, 19, 20, 23).

## 12. Design defaults (proposals; the owner may change any)

| # | default | alternative |
|---|---|---|
| X1 | dot files shown (MC) | hidden |
| X2 | directories first, then files, both by name | mixed |
| X3 | full mode (name, size, date) in both panels | brief |
| X4 | dates `YYYY-MM-DD HH:MM` (no fork: `%(…)T`) | MC's `Mon DD HH:MM` |
| X5 | sizes in bytes up to 9 999 999, then `K` / `M` / `G` with one decimal | always human |
| X6 | the menu bar hidden, shown on F9 (D23: one more file row) | always shown (MC) |
| X7 | copy keeps links as links (`-P`, with S11) and mode and times (`-p`); ownership only as root | follow links |
| X8 | MC's blue palette | FV's grey |
| X9 | panels start in the last folders (FM-D19), the first time in `$PWD`; `kfm DIR1 DIR2` sets them | — |
| X10 | delete asks once, again for a non-empty directory (MC) | one confirmation |

## 13. Owner questions

Each option with what the user sees, its cost and its risk, and a recommendation.

### Q1 — Shape and name

* **(a) a unit `fv.fm` and a command `bin/kfm`** (recommended). You type `kfm` (or `fm` through the
  wrapper) and get the panels; README, tests on every CI row, the image start (~0.25 s on Linux after
  the first run). Cost: ~5 350 lines over 24 stages.
* (b) an example `bash kcl/fv.app/examples/fm.sh`: no command, no image (every start ~0.6 s Linux,
  ~1.5 s Git-bash), no promise it keeps working; cannot grow into v1 without becoming (a).
* (c) a repository `kfm`: as (a) for the user; a second CI and release process. Risk: version skew.
* Name: `fvfm` (beside `fvdlg`, `fvserve`) or another (`kfm`, `bcm` "bash commander"). **Owner: `kfm`
  (FM-D1).**
  **Recommendation: (a), `kfm` / `fv.fm`.**

### Q2 — Where command-line commands run, and how `cd` follows

* (a) a child process + a `cd` wrapper. You type `make test`: the shell look comes back, `make` runs,
  the panels return; Ctrl+O shows the output. Aliases do not work there (`ll` → `bash: ll: command
  not found`): it is a new `bash -c`. On F10 your shell is in the panel's directory through the
  wrapper `fm` (calling `kfm` directly leaves you where you were). Cost: stage 11. Risk: low.
* (b) sourced into your interactive shell: `ll` works, `export X=1` stays after you quit, `cd` needs no
  wrapper. Cost: +~250 lines. Risk: kbool's globals and traps live in your shell; a bug or an `exit`
  typed on the command line ends your session; your `set -u` or readonly variables meet kbool code.
* **(c) both: (a) in v1, (b) later as an opt-in** (`fm --here`) (recommended).
  **Recommendation: (c).**

### Q3 — Where file operations run

* **(a) in the fm process, batched tools in the background, progress polled** (recommended). F5 on
  1 000 files: "Copying 312 of 1000" with two meters and Cancel; the screen keeps answering; Esc stops
  within ~0.1 s plus the tool's stop. One `cp` per ~200 files: ~1 s on Windows for 1 000 small files
  (P7), not ~52 s with a process per file (P5). Cost: stage 15. Risk: where `stdbuf` is missing (macOS,
  Alpine) the meter moves in steps.
* (b) a worker process with a line protocol: the same screen; +~300 lines; the two-pipe deadlock risk
  fv.serve met; one more process to keep from straying.
* (c) blocking: "Copying…" and a frozen screen until the end; Ctrl+C is the only stop. Risk: a 10 GB
  copy looks like a hang.
  **Recommendation: (a).**

### Q4 — File conflicts and errors

* (a) one question per conflicting file as it is met (MC): "Target file exists: a.txt — Overwrite /
  Skip / All / None". Cost: a process per file for the whole job (Windows: 1 000 files ≈ 50 s).
* (b) everything asked before the start: "3 of 120 files exist in /x/y (2 inside folder d):
  [Overwrite all] [Skip all] [Overwrite older] [Cancel]", then batches; errors at the end: "Copied 117
  of 120; 3 failed: b.txt — Permission denied … [Retry failed] [Close]". Risk: no per-file choice.
* **(c) (b) plus [Ask for each]** (recommended): only the conflicting files are asked one by one; their
  finish renames are grouped after the answers, so the copy itself stays batched.
  **Recommendation: (c).**

### Q5 — How an existing file is overwritten

* (a) written in place (`cp` over the target, as MC does). The target keeps its inode: other hard
  links, owner, ACL and a symlink target are written through. A failure or cancel half-way leaves
  `report.pdf` half new, half gone; a read-only target fails with "Permission denied" (good). Cost: no
  staging for overwrites, but S4 / S5 no longer hold for them.
* **(b) the new copy is made in the job's staging directory and renamed over the target at the end**
  (recommended). The old `report.pdf` stays intact until the new one is complete; cancel removes only
  the staging directory. Cost: one `mv` per target directory per batch (~0.3 s for "Overwrite all" on
  1 000 files on Windows), room for both copies during the job. Risk: the new file is a new inode —
  hard links keep the old content, owner and ACL come from the job, a read-only or symlink target needs
  the Q15 rules.
  **Recommendation: (b), with Q15.**

### Q6 — Name order

Names `Makefile README.md Zed _x a.txt b.txt é.txt` (critic probe c1, Git-bash):

* **(a) bytes (C order)** (recommended): `Makefile README.md Zed _x a.txt b.txt é.txt` — capitals, then
  `_`, then lower case, then non-ASCII; the same on every machine (MC's default "case sensitive" and
  `LC_ALL=C ls`). Cost: free (the glob's own order under `LC_ALL=C`).
* (b) your locale's collation: with `LC_ALL=en_US.UTF-8` on Git-bash `_x a.txt b.txt é.txt Makefile
  README.md Zed`; glibc's `en_US.UTF-8` and macOS give other orders again (stage 0-2 records them).
  Cost: free. Risk: tests and users see different orders per machine.
* (c) case-insensitive, bytes as the tie-break: `_x a.txt b.txt Makefile README.md Zed é.txt` (Explorer,
  Far). Cost: one `sort -z` fork per read (~0.1 s Linux for 10 000, ~1 s Git-bash). Risk: slower opens
  on Windows.
  **Recommendation: (a) in v1, (c) as an F9 option later.**

### Q7 — Large directories

* **(a) read the whole directory with a counter and Esc** (recommended). 10 000 entries open in ~0.75 s
  on Git-bash (estimate after stage 1), well under a second on Linux; 100 000 ~7 s on Git-bash with
  "Reading 40 000…"; Esc keeps what was read and marks the panel "incomplete". Cost: stages 1, 4.
* (b) names at once, sizes and dates later: on Windows hardly faster (kinds need the same `stat`);
  +~250 lines. Risk: the order changes under you when directories are found.
* (c) a cap: the first 5 000 entries and "… 95 000 more". Risk: a file you need is not shown.
  **Recommendation: (a).**

### Q8 — Viewer and editor in v1

* **(a) `$PAGER` / `$EDITOR`, fallback `fvdlg --textbox`** (recommended): F3 on `notes.txt` opens
  `less notes.txt`, `q` returns; F4 opens your `$EDITOR`; without `less` F3 shows fvdlg's text box (≤ 1
  MiB). Cost: stage 12.
* (b) an internal viewer in v1: +~600 lines before v1.
  **Recommendation: (a); the internal viewer is the first stage after v1.**

### Q9 — What typing does

* **(a) letters go to the command line (MC / Far)** (recommended): you type `git st`, it appears after
  `~/src$ `; Enter runs it; quick search is Ctrl+S then letters, or Alt+letter.
* (b) letters search in the panel (FV's file list): typing `rea` jumps to `README.md`; the command line
  needs Ctrl+E or `:` first. Risk: MC users type commands into the search.
  **Recommendation: (a).**

### Q10 — Delete

* **(a) permanent, with a confirmation** (recommended): "Delete 3 files? [Yes] [No]".
* (b) to a trash: Linux `~/.local/share/Trash` (freedesktop), Windows' Recycle Bin only through
  PowerShell (~0.3 s per call). +~250 lines. Risk: a trash on another device means a copy.
  **Recommendation: (a) in v1, (b) later.**

### Q11 — fv P6's "two-panel viewer" example

* **(a) M1 is that example** (recommended): P6's examples become a form, a one-shot dialog script (both
  exist) and `bin/kfm`; P6's bench report takes the `kfm` rows. Risk: P6 closes only after stage 9.
* (b) a separate ~150-line `fv.app/examples/twopanel.sh` now: two programs to keep working.
  **Recommendation: (a).**

### Q12 — Refresh

* **(a) after the fm's own actions, after a command, and on Ctrl+R** (recommended, MC). A file another
  program writes appears after Ctrl+R or the next action.
* (b) also a poll every 2 s of the directory's change time (one `stat`: ~1 ms Linux, ~50 ms Windows,
  ~2.5 % of a core idle on Windows). Risk: a re-read while you scroll.
  **Recommendation: (a) in v1, (b) as an option later.**

### Q13 — A folder that exists in the target

Target `dst/d/` holds `x` (old) and `y`; you copy `src/d/` holding `x` (new).

* **(a) merge (MC)** (recommended): the dialog says "folder d exists; 1 file inside exists"; with
  Overwrite: `dst/d/` = `x` (new), `y`; with Skip: `x` (old), `y`. Inner files follow Q4. Cost: the
  merge walk of the target side (one `find` per conflicting folder). Risk: none beyond Q4's.
* (b) replace: `dst/d/` = `x` (new) only; `y` is gone. Cost: the old folder removed after the new one is
  placed. Risk: `y` is lost — a file the source never had.
* (c) refuse: "folder d exists in the target; nothing copied for it". Cost: least. Risk: you merge by
  hand.
  **Recommendation: (a).**

### Q14 — Ctrl+C

* (a) quit (fv's default today): Ctrl+C on the command line ends kfm, the terminal is restored, and
  through the `fm` wrapper your shell `cd`s to the panel. Risk: MC users clear the command line with
  Ctrl+C and lose the session.
* **(b) a key (MC)** (recommended): Ctrl+C clears the command line, closes a dialog, cancels a job; F10
  / Alt+X quit; `kill -INT` from outside still quits with the restore. Cost: fv.serve's `--fv-ctrl-c
  key` mechanism in fv.fm (~30 lines). Risk: a hung fm needs F10 or another terminal's `kill`.
* In both: inside a command you ran (`less`, `make`), Ctrl+C goes to that command only; kfm stays
  (`trap : INT` around the child, §7.2).
  **Recommendation: (b).**

### Q15 — What an overwrite does to special targets (with Q5 b)

* Read-only target `report.pdf` (0444):
  * **(a) ask** (recommended, MC): "report.pdf is read-only. Overwrite? [Yes] [All] [Skip]";
  * (b) replace silently (what a rename does; critic c1: `mv` over a 0444 file rc 0).
* Symlink target `current -> v1/app.conf`:
  * **(a) replace the link** (recommended): `current` becomes a regular file; `v1/app.conf` is untouched.
    Safe, but the link is gone;
  * (b) write through: `v1/app.conf` gets the new content, `current` stays a link (what `cp` does; MC
    too) — needs an in-place write outside staging, so S5 no longer holds for it.
* Hard-linked target (`a` and `b` the same file, you overwrite `a`): with (b) of Q5 `a` is new, `b` keeps
  the old content (stated in the dialog's help, no choice in v1).
* A writable file in an unwritable folder: an error item ("cannot replace: folder not writable"), where
  an in-place `cp` would have succeeded.
  **Recommendation: ask for read-only, replace the link, the hard-link note.**

### Q16 — Links on the Windows runtimes (answered: FM-D16 = a; part b reopened as Q16-b)

What `cp -R -P` does with a link, per runtime (probe P9 on the laptop; stage 0-3 on CI, rev 3). The
GitHub runner may make native links (elevated), as may a user with Developer Mode:

| runtime | `MSYS` / `CYGWIN` unset (the runtime's default) | `winsymlinks:nativestrict` (S11) |
|---|---|---|
| Git-bash | a link to a folder becomes a **full copy** of it (rc 0, no warning; rc 1 when the tree also holds a dangling link); a relative link copied alone fails | every link copies as a native link: folder links as `SYMLINKD`, a dangling one as a file symlink |
| MSYS2 | as Git-bash: full copies | a link is made **only if its target exists at that moment**: links whose targets are inside the copied tree came out right (`SYMLINKD`, relative); a dangling link cannot be made; a link copied without its target fails (rc 1, "cannot create symbolic link") |
| Cygwin | links stay links that work in Cygwin, but Windows programs see folder links as **junctions** (absolute paths) | as MSYS2 |

* **(a) native links or a loud error** (recommended): every tool runs with `nativestrict`; a link
  copies as a link, or is an error item — without Developer Mode "needs Developer Mode or an elevated
  shell", on MSYS2 / Cygwin also "the link's target does not exist" (Q16-b). Cost: S11.
* (b) the runtime's default: folder links become full copies silently on Git-bash and MSYS2, relative
  ones fail; on Cygwin Windows sees junctions. Risk: a link into a big tree copies gigabytes; the copy
  is not what you selected.
* (c) follow links on Windows only (`cp -L`): every link becomes a copy, consistently. Risk: as (b),
  always.
  **Recommendation: (a). Owner: (a) (FM-D16).**

### Q16-b — Links that `nativestrict` cannot make on MSYS2 / Cygwin (reopened, rev 3) — **Owner: (b) (FM-D18)**

Stage 0-3 (FM-P14): with FM-D16, MSYS2's and Cygwin's runtimes make a native link only when its target
already exists. Git-bash makes every link and is not affected. Example: you copy `proj/` from
`/c/work` to `/d/backup` with F5 on MSYS2:

```
proj/releases/v1/  proj/releases/v2/
proj/current -> releases/v2       (target inside proj)
proj/docs    -> ../shared/docs    (target outside proj; /d/backup/shared/docs exists)
proj/old     -> releases/v0       (dangling: v0 was deleted)
```

The staged copy lives in `/d/backup/.kfm-job-XXXX/proj/` until the finish renames it to
`/d/backup/proj` (§6.5). Seen from the staging directory, `docs`'s target is
`/d/backup/.kfm-job-XXXX/shared/docs`, which does not exist. On CI, links like `current` copied
correctly in one pass on all three runtimes. `cp` decides the order (`a_link -> z_dir` worked, but the
fixture made both folders before the links), so the probe cannot show an order failure; it cannot rule
one out either. A second pass after the data made every such link correctly (`SYMLINKD`, relative,
resolving) on all three runtimes.

* (a) **as decided, one pass** (FM-D16 alone): `current` is a link (as on CI); `docs` and `old` are
  error items "cannot create symbolic link: the target does not exist". [Retry failed] gives the same
  errors. On Git-bash all three are links, `old` dangling as before. Cost: nothing more. Risk: a link
  whose target `cp` has not copied yet would fail; CI never produced that case.
* **(b) a second pass in staging for the links the batches did not make** (recommended): the pre-scan
  already runs `find -print0`; with `-printf` (GNU, all three runtimes) it also records each link's
  target. After the last batch, and before the finish, each source link whose staged copy is missing
  (`! -L`) is made again with `ln -s -- TARGET STAGED` under `nativestrict`. `current` is always a link,
  whatever order `cp` used. `docs` and `old` stay error items, with the reason named: "docs: the
  target ../shared/docs does not exist where the copy is staged; MSYS2 cannot make a native link to a
  missing target". A batch's rc 1 does not decide an item's error before this pass; the error list
  comes from `-L` / `-e` after it. Cost: ~30 lines in stage 18; one `ln` fork per link that failed
  (~50 ms each on Windows), nothing when none failed. Risk: low. A link that leaves the copied item is
  still an error item, even when its target exists at the final place.
* (c) **(b), and the links still missing are made after the finish, at their final place**: `docs` is
  made as `/d/backup/proj/docs -> ../shared/docs`, which exists there, so it becomes a link. Only
  `old` (dangling) stays an error item. Cost: +~20 lines over (b); S4 gets an exception, links made
  outside staging inside items the job has just placed. A cancel during this last pass leaves those
  items placed without some of their links, listed as errors. Risk: the safety rule set gets its first
  write after the finish.
* (d) **Cygwin's own links for what nativestrict refuses** (Cygwin only; MSYS2's default is a full
  copy, so it has no such fallback): `docs` and `old` become links in Cygwin's default mode. They work
  inside Cygwin, but Windows programs see something else: a junction for a folder link (0-3 xlink);
  for a dangling link the kind was not probed. Cost: ~15 lines. Risk: two kinds of link in one copy,
  and a Cygwin-only behaviour to test and document.
  **Recommendation: (b)**: it removes any dependence on `cp`'s order, at a cost only when a link
  failed, and keeps S4 as it is. The remaining failures are links with no target at copy time, and
  they fail loudly, as FM-D16 wants. (c) is the step to take if links that leave the copied folder
  (`docs`) turn out common in practice.

### Q17 — `fm.paint ≤ 15 ms`: a gate or tracking (optional)

F-1 (the two-panel first paint with real lists) is 20.79 ms on CI today; the fm's panels draw more
columns.

* (a) a gate: stage 23 is not done until `fm.paint` ≤ 15 ms on the CI Linux host; that likely needs 3v
  (fv.video work, critic). Cost: unknown, maybe large.
* **(b) tracking** (recommended): the number is reported each run with a ratio to the stand-in scene;
  3v is resumed only for levers that measurably move the fm rows. Risk: the first paint stays ~20 ms
  (one frame at 50 Hz; not visible to a person).
  **Recommendation: (b).**

## 14. Relation to fv P6

fv P6 lists docs, examples ("a two-panel viewer, a form, and a one-shot dialog script"), the bench
report and CHANGELOG entries. 0.2.0 already shipped the docs, a form (fv.serve examples) and a one-shot
dialog script (fv.dlg `examples/setup.sh`). Proposal (Q11 a): fm M1 (stage 9) **is** the two-panel
viewer; P6's bench report is fed by the `kfm` suite (stage 23); P6 closes with fm stage 24.

## 15. Risks

* **Data safety** — the hardest part. Mitigated by staging (S4, S5), the physical jail and into-itself
  checks (S6, S8), manifest-verified moves (S3), S11 links, mutants per S-rule, a critic on stages
  13–20, and cancel tests with a slow-`cp` shim.
* **Windows speed**: a fork costs ~15–50 ms; everything is batched; `fm.copy.*` watches it.
* **Large directories**: 100 000 entries cost seconds even after stage 1 (stage 0-1: 2–4.3 s on
  Linux); sorts above 20 000 (40 000 on the Windows runtimes) need `sort -z`.
* **First paint**: F-1 is 16.7–20.8 ms against 15, the fm painter prototype 20.5 ms (stage 0-5);
  tracked (FM-D17).
* **Tool differences** (GNU / BSD / busybox): `-v` timing, `-n`, `--one-file-system`, `cp -R src/`
  semantics; stage 0-3 maps them per CI row before the engine is written.
* **Names**: NTFS-mapped characters, bytes that do not round-trip on Windows, NFD/NFC pairs bash cannot
  compare (caught at the finish), newline names in tool output (never parsed for decisions).
* **Terminals**: mintty sends no Alt+F keys; WT / conhost take Alt+Enter; several keys are unverified
  (§8.4); every action has an F9 item.
* **Shell-out on ConPTY**: the reader must be stopped before an interactive child (stage 10 test); the
  conhost alternate-buffer crash (fv finding L5-E) is avoided by leaving the alt screen before a child.
* **Scope creep**: VFS, editor, viewer kept out of v1 (§2.3).

## Appendix A. Probes

Scripts in [`probes/`](probes/) (copied from the session scratchpads; they write only under the ROOT
given, or their own `w1/`). Git-bash 5.3.15, laptop, 2026-12-15: rough numbers.

| # | script | what ran | result | settles |
|---|---|---|---|---|
| P1 | `p1_names.sh ROOT` | 16 odd names on NTFS, `getEntriesInfo`, native links (**with** `MSYS=winsymlinks:nativestrict`, critic H4), case test | 15 made (backslash refused); newline, TAB, ESC, `* ? :`, trailing space / dot, CJK, emoji listed exactly; `\xff` → `ÿ`, `\xe9` → `é` (no round trip); `CaseName` = `casename`; `mv abc.txt ABC.txt` works; a directory link `-d` true, a two-link loop kind `l`, `-d` false | §5.4, §5.5 |
| P2 | `p2_cost.sh ROOT N` | 1 050 / 10 500 entries: glob, one `stat`, `getEntriesInfo`, partition, sparse sort, `sort -z`, `TArray.sort`, row formatting | glob 2.7 / 20 ms; getEntriesInfo 0.44–0.81 / 4.2–5.1 s; dirs-first 7–10 / 67–82 ms; sparse sort 6–9 / 105–162 ms; `printf \| sort -z` 0.13 / 0.86 s; `TArray.sort` 1 000: comparator 310–430 ms, bytes 150–196 ms; 22 rows 1.4–2.3 ms | §5.2, §5.3 |
| P3 | `p3_fast.sh DIR` | relative-name `stat`, token split, tight loop; `find -printf`; `[[ -d ]]`; `*/` | 10 500: 0.58–0.61 s + 11 ms + 0.14–0.15 s; find 1.5 s; `-d` 1.0 s; `*/` 0.8–0.9 s | stage 1's shape |
| P4 | `p4_sparse.sh` | sparse sort, 10k / 30k / 100k, random vs ordered keys | random 96 ms / 1.05 s / 15.6 s; ascending 38 / 120 / 408 ms; descending 41 / 123 / 439 ms | the `sort -z` threshold |
| P5 | `p5_ops.sh ROOT` | 100 small files: `cp` / `rm` per file vs one; in-bash copy; `cp -v`; device numbers | 5.25 s vs 0.23 s; `rm` 5.24 s vs 47 ms; in-bash 57 ms (not byte-safe: rejected); `/`, `/c`, `/tmp` one device, `/d` another | batching, cross-device test |
| P6 | `p6_cpv.sh ROOT` | 2 × 400 MB random `cp -v` into a pipe, a kill, `dd status=progress` | 800 MB in 0.54 s (NVMe + cache): inconclusive | → P7, P8 |
| P7 | `p7_cpbuf.sh ROOT` | `cp -rv` of 1 050 entries into a pipe, with / without `stdbuf -oL` | lines 163 → 1 023 ms (block flushes during the copy); one `cp -r` of 1 050 small files ≈ 1 s | progress granularity, Q3 cost |
| P8 | `p8_cpv_order.sh`, `p8b_stdbuf.sh` | a FIFO source with a slow writer, `cp -v a FIFO dst/` (no `-R`: it reads the FIFO) | plain: both lines at 3.19 s; `stdbuf -oL`: lines at 70 / 75 ms, data done at 3.2 s (GNU prints before the data) | progress is display only; why cancel tests use a shim, not a FIFO (critic M6) |
| P9 | `p9_links.sh ROOT` | `cp -R -P -p` of absolute, relative and broken links with `MSYS` / `CYGWIN` unset vs `nativestrict`; `rm -rf` of a link; staging-dir fold probe; `-ef` across case; 8.3 alias | unset: abs → deep copy rc 0, rel and broken fail rc 1; nativestrict: all three links rc 0; `rm -rf` of the link keeps the target; `.KFM-JOB-ABC1` resolves (folds); `Readme -ef README`; `LONGFO~1` resolves | S11, Q16, §6.4 |
| c1 | `critic_c1.sh` | glob order under `LC_ALL` / `LC_COLLATE` / `GLOBSORT`; `$!` of a process substitution; rename over a 0444 file; `cp -R` of a FIFO; a GNU `cp -v` directory merge | (re-run 2026-12-15) C: `Makefile README.md Zed _x a.txt b.txt é.txt`; exported `LC_ALL=en_US.UTF-8` beats a local `LC_COLLATE=C`: `_x a.txt b.txt é.txt Makefile README.md Zed`; `GLOBSORT=-mtime` reorders; exported `GLOBSORT` reaches a child bash; `$!` is the tool's pid with `exec`; `mv` over 0444 rc 0, `cp` "Permission denied"; `cp -R` recreates a FIFO, `cp` without `-R` blocks (124); `cp -R m1/d m2/` overwrote `m2/d/x` in place | M1, M6, M7, H1 |
| c2 | `critic_c2.sh` | a sparse subscript of 128 TiB × 10⁶ inside a function | "bad array subscript"; the function and its caller unwind, the script continues at the next top-level command | M2 |
| w2 | (critic's work dir, not kept) | `cp -R -P` of a directory link with `MSYS` unset | `out/dl` a real directory (deep copy) | H4, confirmed by P9 |

Not settled on paper (stage 0): CI numbers on Linux, macOS, MSYS2, Cygwin; the GNU / BSD / busybox tool
differences (0-3); the shell-out, Ctrl+O, `trap : INT` and Ctrl+S on a pty (0-4: Git-bash has no
`script`); the row painter's cost in the bench scene (0-5); glibc's and macOS's collation orders for
Q6 (0-2). No probe opened a console window or drove the keyboard; every fixture lived in a scratchpad.
**Settled by stage 0 (rev 3)** on GitHub CI, 15 rows: [`STAGE0.md`](STAGE0.md) (the probe
`.github/ci/fmprobe.sh` and the bench suite `fmpanel` on the `perf-fm` branch); busybox `cp` / `mv` /
`rm` stayed untested (no CI row runs them).
