# kfm stage 23, speed steps 2-4: idle, big folders, keys (design note)

Design only; no code was changed. Measured on kcl eca7c4e / kbool 838d0f9 (the committed state, a copy). Baseline: the table of STAGE23_SPEED_CARD.md
(CI bench run 51607840421). "Host" is its ubuntu column, the one the targets are for.

How it was measured: tools/bench/kfmcases.sh cut into a harness (same fixtures, same `kb_run`), headless, on one laptop with Git-bash 5.3, Cygwin 5.2.21 and
MSYS2 5.3. The laptop is noisy: read the **ratios**, not the ms. Host figures below marked "est." are the CI baseline times the ratio, not measurements.
Command counts (`set -x`) are exact and repeat.

Every prototype was compared with the original on the same data ("same result" below says how). They are patches against eca7c4e in
`C:\Users\1\AppData\Local\Temp\claude\8c220eaa7a554047\8082b103-8f36-47d6-bbd1-abcddc236f14\scratchpad\design23\patches\`: `A_idle`, `B_folders`, `C_keys`
(a temp folder: copy them before it is cleaned). The three together apply to one tree (one trivial reject: two `SZT` lines) and give the same screens.

## 0. A bug found on the way (fix it first)

`fv.fm._barDraw`, line 1441: `REPLY=${__fvm_t:0:__fvm_q}${__FV_FM_PAD:0:__fvm_q-${#__fvm_t}}`. For a printable-ASCII name **longer** than the name column the
length is negative, which bash reads as "up to N from the end": a pad of about 1,000 blanks. `writeBuf` then refuses the row (attributes shorter than text), so the
**mini status keeps showing the previous entry**. Seen at 80x24 with `report00001.txt`: three Downs, the line still says `..`. Fix:

    REPLY=${__fvm_t:0:__fvm_q}; REPLY+=${__FV_FM_PAD:0:__fvm_q-${#REPLY}}

010_Paint does not notice it: it needs an ASCII name longer than the column in the full mode, with the mini status checked. The other pads of that shape (lines 1225,
1226, 1255, 1359, 1455) cut their text first or cannot be longer. After the fix Down writes one row more, so the baseline of `fm.down` is a little too good.

## 1. Targets and what can be reached

| row (host) | now | target | est. after | verdict |
|---|---|---|---|---|
| idle, CPU per 10 s | 305 | 120 | 75-80 | reached |
| open 1k / 10k | 116 / 914 | 150 / 1000 | 80-90 / 400-500 | already met, better |
| open 10k on MSYS2 | 3160 | - | about 1800 | the floor is `stat` + the glob |
| sort by size 10k | 578 | 200 | 120-200 | reached or close |
| Esc in 100k / open 100k | 2475 / 8919 | 500 / 10000 | 330-400 / about 4000 | reached |
| Down | 6.1 | 4 | 4.8-5.0 | **not reached**; realistic 5 |
| Tab | 24.7 | 20 | 21.5-22 | **not reached** by this note alone; 20 needs `_quiet` too (end of section 4) |
| PgDn ASCII / Cyrillic / CJK | 15 / 30 / 69 | 8 | 9-10 / 13 / 20 | **not reached**; realistic 10 / 14 / 21 |

8 ms for a page is what the bare list of fv.views needs on the host with no size, no date and no dividers (3v-1: 7.99 ASCII, 9.12 Cyrillic, 14.12 CJK).

## 2. Area A: idle

### What runs

An idle tick is one wait of 0.05 s in `fv.keyboard.getKeyEvent` plus the way there and back: 188-191 ticks per 10 s, 251 commands each, about 3 ms of CPU on the laptop.

| part of a tick | commands | us |
|---|---|---|
| `Execute` loop, `_virt`, `_appGetEvent`, `_appRead`, `_progGetEvent` | about 60 | about 700 |
| `fv.drivers.getEvent` (of it `getKeyEvent`: the C-locale scope 40 us, a `read -t 0` probe, the timed read 178 us) | about 60 | 990-1207 |
| `fv.app._progIdle`: `TStatusLine.Update` walks the view chain for the help context | about 120 | 990-1220 |
| `_showNow` | 9 | 26-38 |

- Nothing of the panels runs in a tick: no folder check, no timer. The resize check is one arithmetic test. The watchdog and the reader exist only on Windows
  terminals, are processes of their own (0.5 s poll) and are not in this row.
- The help-context walk is of no use in kfm: one status definition, no HelpCtx anywhere.
- fvserve is cheaper for one reason only: after 2 s without an event it waits 0.25 s instead of 0.05 s.

### Changes (fv.fm.sh only: `_appRead`, `_appIdle`, three globals; about 6 lines)

- **A1. A longer wait when quiet.** After 20 reads in a row without an event (about 1 s) `_appRead` passes 0.25 s; any event, a pending resize, a running job or a set
  `FV_IDLE_TIMEOUT` brings 0.05 s back. CPU x0.36 (173, 250 ms against 623, 547).
- **A2. The status line's Update only when something may have changed**: `_progIdle` in the first idle tick after an event, when `FV_COMMANDSETCHANGED` is set, or
  while a job runs. Alone x0.8 (499, 437).
- Both: 55 ticks per 10 s, CPU x0.25 (141, 157 ms). Host est. 75-80; A1 alone 110-117, too near to 120.

      # _appRead, no job running
      if (( $# == 1 && __FV_FM_IDL >= __FV_FM_TQN && ! FV_VIDEO_RESIZED )) && [[ -z ${FV_IDLE_TIMEOUT-} ]]; then set -- "$1" "$__FV_FM_TQ"; fi
      fv.app._progGetEvent "$@" || return
      if ! [ "${FV_EV_WHAT:-evNothing}" = evNothing ]; then __FV_FM_IDL=0; else __FV_FM_IDL=$(( __FV_FM_IDL + 1 )); fi

### What stays quick (checked on the three Windows runtimes; Linux and macOS still to do)

- A key ends the read at once. TERM, HUP and INT: the trap runs 0-1 ms after the signal, inside the read.
- **A resize is different**: its trap sets a flag, but the read then goes on to its timeout. So a quiet kfm sees a resize up to 0.25 s later (0.05 s today). Set
  `IDL=0` when `__FV_VW_RESIZES` changes, so that a drag of the window edge pays this once (not in the prototype yet).
- A held mouse button: `_autoWait` caps the wait, as today. Fewer timed reads also mean fewer chances for the bash traps of README 1.6.

Tests that would notice: 004_Keys, 021_Jobs, 028_Menu (command set), 031_Screen; fv.app 004_Resize, 009_ZeroFork, 014_CallBudget are not touched (fv.app is not changed).

## 3. Area B: big folders

### Where a 10k open goes (Git-bash, about 2.2 s)

| part | s | note |
|---|---|---|
| `entriesBegin` (glob) | 0.14-0.18 | |
| `entriesStat` | 1.3-1.45 | `stat` itself 0.64 in 5 slices; argument lists by index 0.15-0.19; the rest is the loop over the answer |
| link loop in `_read` | 0.11 | also when no link is there |
| `_view` | 0.5-0.6 | one loop per question; random `${a[i]}` walks bash's linked list |
| `_push` | 0.02-0.04 | |

`stat` alone for 10k names by slice size 500 / 2000 / 10000: Git-bash 1050 / 645 / 500 ms, Cygwin 690 / 343 / 250, MSYS2 1000 / 640 / 490. That is the floor on Windows.

### Changes

- **B1. `_view` and `_read` with whole arrays** (fv.fm.sh). The entry list and the name list are built together, by slices when nothing is hidden, no folder is there and
  the order is not reversed; the marks loop only with marks; the focused name looked for only when the joined names hold it; the link loop only when a kind is `l`;
  the tail cut by a slice, not by an `unset` loop. `_view` by name x0.13 (495-675 -> 61-90 ms).
- **B2. `tdirectory._statAll`**: the whole `stat` answer checked and split by array operations; one mode for all entries in one step, up to 8 different modes by one
  replacement each. Any doubt (line count, character set, an empty field, the total length) returns 1 and today's loop runs. `_statRange` takes a range that fits one
  call by one slice. With B1: load x0.46-0.56 (Git-bash 2120-2575 -> 1230-1440, Cygwin 1940-1985 -> 911, MSYS2 2064-2227 -> 1190).
- **B3. Sort by size / time**: the keys checked as one string; up to 4,000 entries the sparse-array sort, one command an entry, names carried along; above it one external
  `sort` of records that carry the names, read by `$( )` and split by IFS (`mapfile -d ''` on a pipe reads byte by byte: 430 ms against 144 ms).
  Folders-first and reverse are sort keys. `__FV_FM_SZT` 20000 / 40000 -> 4000. Size sort x0.17-0.36 (Cygwin 939-1089 -> 341-350, MSYS2 978-1002 -> 347-358).
- **Esc needs no poll of its own**: with B1 the part that looks at no key falls from about 4 s to 0.53 s for 50k of 100k entries read (x0.13); host est. 330-400 ms.
  If CI shows more than 500, add one `__FV_FM_POLL` call between `_read` and `_view`, not inside it: a half-built order is worse than a late Esc.

A folder with 150 folders and 180 links among 2,095 entries: load x0.77.

### Same result

`entriesStat`, whole and in slices, on 10,000 files, on the mixed folder, and on 21 kinds of odd `stat` answers (missing line, extra blank, `-` size, negative time, wrong
base, NUL ...): every array the same, the fast path taken 61 times. `_view`: 5 sorts x reverse x folders first x hidden x marks x a focus name, both sorters forced, odd, negative
and huge keys, a name with a newline, an empty panel, a stopped read: 1,380 lines of dumps the same.

### What could break; tests

- A name with a newline (records of B3): then the names stay out of the sort. The `&` of patsub_replacement: no replacement text comes from a name.
- Bash 5.1 / 5.2 on Linux has not run B2 and B3; Cygwin 5.2.21 has.
- 009_Sort: three assertions **count the external sorts** ("3 sort calls", "forks 1", "forks 1 2 1 1"); the orders are right, the counts need new values. 008_Model passes.
- 001_Contract scans for `_sortz` as an allowed fork: a `$( )` there must be in its list. tdirectory 037-039 are the tests for B2.
- Compare the slice's length in bytes with `__TD_STAT_CHUNK` (argument limit on Windows), as the loop does.

## 4. Area C: keys

### Where it goes: commands per key (exact), before and after the prototype

| | Down | Tab | PgDn ASCII | Cyrillic | CJK |
|---|---|---|---|---|---|
| now | 1333 | 5823 | 3775 | 7446 | 31397 |
| prototype | 1058 | 5085 | 2447 | 2964 | 5178 |

- **PgDn ASCII**, 17 rows: `_paint` 45 commands a row, `_fill` 20, `_ent` 15, `_wrows` 28, `_wrb1` 19 (the `│` dividers make every row a "new non-ASCII text" that goes
  through fv.video's checks and its text cache), `updateScreen` 28; about 1,100 for the event and the frame.
- **Cyrillic** adds the name cut by clusters (`_cut` -> `_cl` -> `fv.video.clusters`): about 3,700 commands, half of the page.
- **CJK** adds the character walk, twice: for the name cut, and for the whole row. The row holds `│`, `_wfb` (the wide fast path) refuses any narrow non-ASCII character, so the
  whole row takes `_walk1`: 15,351 commands of 31,397. **This is the main cause of the 69 ms.** `_lead` then copies colours cell by cell.
- **Tab**: `updateScreen` 1,432 (each row's damage runs from the left frame of one panel to the right frame of the other, some ten colour runs a row), the frames' columns 432,
  z-order work about 1,000 (`_overList`, `_frontList`, `_uncover`, `_idx`: the window is raised at every Tab), `_quiet` 390 (is anyone listening to this broadcast?).
- **Down**: `_dispatch` + `_groupEvent` 207 (the key goes through menu bar, desktop, window), `_overList` 116 (nothing overlaps), two rows and the mini status.

### The deferred levers 3v-2 ... 3v-5

- The scroll bar's column write (10.13): kfm's panels have no bar. **0** on these rows.
- The whole-screen write (R9): only Tab, and there only through `updateScreen`; C5 below takes that part (1,432 -> 830 commands). A page's row is one colour run already: 0.
- The wide put path: yes, for CJK. C1 and C2 below are its useful half.

So resuming 3v as planned is not worth it for kfm; C1, C2, C5 and C6 are what it needs of fv.video. They change the core: their own critic, as PLAN 9 asks.

### Changes, by gain per risk

| | what | where | gain |
|---|---|---|---|
| C1 | `_wfb` accepts, beside wide characters, those of the narrow fast path (box drawing, Cyrillic ...) | fv.video `_wfb`, `_wfbl`, `_wrb1`, `W3` | with C2: CJK x0.53 |
| C2 | a plain wide row spliced in place; `_lead` returns early when one colour covers the wide text | fv.video `_wrw`, `_wrw5`, `_lead` | with C1 |
| C3 | the page's non-ASCII names cut in one pass; an odd one through `_cut` as now | fv.fm `_cutn`, new friend `fv.video._cellsof` | Cyrillic x0.55, CJK x0.6 |
| C4 | the full mode in passes: one `printf` for all dates, one for all rows, one attribute string a colour | fv.fm `_paint` -> `_paintf`, `_paintb`, `_fills` | ASCII x0.8 |
| C5 | a row's colour runs compiled once per (column, colours) into one assignment and `eval`ed; runs of the same SGR joined | fv.video `updateScreen`, new `_runc` | Tab -10 % |
| C6 | `_wrows`: when the whole batch holds only ASCII and a listed set of narrow characters, no per-row check and no cache | fv.video `_wrows` | ASCII x0.9 |
| C7 | `_frontList` takes a view's front views by one string cut (`" ${list[*]} "` behind the name), not by `_idx` and a loop | fv.views `_frontList` | Tab -6 % |
| C8 | the moving keys go from `_clRoute` straight to the current panel's HandleEvent | fv.fm `_clRoute` | Down -12 % |
| C9 | a per-view list of the front views that can touch it (`__FV_VW_FRN`), used by `_over` / `_uncover` | fv.views | Down -4 %, Tab -5 % |

All together, medians of 7 batches of 4 keys, three rounds:

| laptop, ms | Down | Tab | PgDn ASCII | Cyrillic | CJK |
|---|---|---|---|---|---|
| Git-bash, now | 9.8-11.5 | 30-34 | 22-25 | 45-48 | 102-118 |
| Git-bash, C1-C9 | 8.0-9.5 | 28-31 | 14-19 | 18-22 | 26-33 |
| Cygwin 5.2, now | 9.9-11.7 | 34-42 | 24-31 | 43-58 | 108-130 |
| Cygwin 5.2, C1-C9 | 8.2-8.9 | 30-37 | 16-21 | 18-24 | 32-40 |
| ratio | 0.8 | 0.9 | 0.62 | 0.42 | 0.27-0.30 |

### Same result

- Screens (CH, AT, shown copies, wide flags, marker contents) after each of 18 keys (Down, PgDn, PgUp, End, Home, Ins, Tab, arrows), full and brief, for 53 difficult names
  (combining, ZWJ, flags, VS16, format characters, Hangul, half-width, jamo, mixes) and the mixed folder, at 80x24, 60x20, 132x30, 50x16, 30x12: the same as the original
  with the fix of section 0. Cyrillic, CJK, links, marks and executables included. Cygwin 5.2 at 80x24: the same.
- C1: every code point U+00A0-052F and U+2000-2BFF beside a wide character, and mixed batches: cells, markers and flags the same as the walk's; also with the
  bash 5.1 loop (`__FV_VS_AMP=0`).
- The frames' bytes over 11 keys in each of four folders (names, mixed, Cyrillic, CJK): equal (90,396 bytes), so C5 sends exactly what was sent before.

### Existing tests run on the prototype

- Pass: fv.fm 008, 010, 012; fv.video 014, 017, 021; fv.views 001, 005, 008, 010, 013, 020, 021, 026, 030.
- fv.video 022 and 023 fail as they must: 022 wants `_wfb` to refuse U+00A9, U+00E9, U+0416, U+2500; 023 counts the checks of a Cyrillic page (now 0, was 1).
- fv.video 025 fails with C6 only: it compares the text cache, which C6 does not fill. Buffers equal. Without C6 it passes. Decide: change the test's key list, or leave C6 out.
- **fv.views 005 found a real fault in the first C9**: in rows with wide text `_bands` widens the rectangles beyond the view, so the short list is wrong there. Now it is used only
  while `__FV_VW_WROW` is empty (CJK pages gain nothing from C9). C9 also breaks the rule at line 193 of fv.views.sh ("caches hold the tree's shape, never a field's value"):
  it must be dropped in `_calc` as well, and a SizeX written past `_calc` would not be seen. Lowest gain, highest risk: do it last or not at all.
- **fv.fm 031 found a dangerous idea**: panel windows without `ofTopSelect` (Tab then costs some 10 % less, nothing is raised). But when a dialog closes, `resetCurrent` takes the
  topmost selectable view: **the other panel became the active one, and the next F8 worked there**. Dropped. Do not take that way without restoring Current after every box.
- fv.fm 011 fails in the scratch copy with the original too (long path in the messages).
- With the final set (C7 as in the table): fv.fm 001, 010, 014, 031; fv.video 007, 010, 012, 014, 018; fv.views 005, 010, 020 pass. Idle prototype: fv.fm 001, 008, 021 pass.
  Folders prototype: fv.fm 001, 008, 014, tdirectory 037 pass, 009 as said in section 3. Not run: the copy, move and pty suites, tdirectory 038 and 039, the rest of fv.*.

### What could break

- C1 / C6: a narrow character that some terminal draws 2 wide is treated as today (the narrow fast path has the same set).
- C3: a readonly LC_ALL that is not C, or a non-UTF-8 locale: `_cellsof` refuses, the old way runs.
- C4: a name holding a newline must not reach the row `printf`; it cannot (`_cut` makes it `?`), 010_Paint has such names. For one or two rows the old loop is faster: kept.
- C5: `eval` of a string made of numbers and the palette's SGR only. The cache must be emptied wherever `__FV_VS_SGR` is written (`_sgr`, two places in `initScreen`), or a
  palette or depth change keeps old colours; add a test for it (010_Palette). At most 256 entries.
- C7: relies on view names without blanks (they are identifiers).
- C8: a menu or a dialog is modal and takes its keys itself; the group's Phase is not touched for these keys.

### Next, if Tab or Down must go lower

- `_quiet` (390 commands of a Tab): its answer cached per view and command, dropped by `_restruct`; about -7 % (not prototyped). Needs care: EventMask and the handlers can
  change at run time.
- `_fcw`: the two frame columns in one splice with fewer tests; about -3 %.
- Down below about 4.8 ms needs a shorter event loop (`Execute`, `_resetCursor`, `_showNow`: about 200 commands a key), i.e. fv.views' core; not for this stage.

## 5. Tried, did not pay

- Zipping arrays by `@K` / `@A` and `${//}`: quadratic (318 ms at 10k, 4 s at 40k). Gathering by `eval`: as slow as the loop. `${long//[!x]/}` on a long string: quadratic.
- The sparse-array sort at 10k with the names carried: 0.6-2.7 s, it walks lists when keys come at random; hence the limit of 4,000.
- `stat` slices of 10,000: saves 0.13 s on Windows only and makes Esc coarser. 4,000 on Windows would give about 6 %: optional.
- C5 for pages: nothing, a page's row is one run. C4 for one row: slower.

## 6. Order of work

After step 1 is committed (it edits fv.fm.sh now), each step with its own bench run on a perf branch:

1. Section 0's fix with a test. Small, visible to users, moves the baseline of `fm.down`.
2. **A1 + A2** (6 lines, one unit). Add tests: a resize while quiet; a signal while quiet; the key bar after a command is disabled.
3. **B1 + B2 + B3** (fv.fm, tdirectory). Keep the odd-answer comparison of `_statAll` as a test of tdirectory; new counts in 009_Sort.
4. **C1 + C2, then C5** (fv.video), with a critic: CJK and Tab. C1 comes first because C3 uses its `_wfb`.
5. **C3 + C4 + C8** (fv.fm, plus `_cellsof` in fv.video), then **C7** (fv.views): Cyrillic, ASCII, Down, Tab.
6. Bench. C6, C9 and `_quiet` only if a target is still missed by what they give. The estimates of section 1 include C6 and C9: without them Down is about 5.2 and PgDn ASCII 10-11.

Before 4 and 5: Linux bash 5.1 and 5.2, Alpine and macOS have run none of these prototypes; the ratios come from Windows, where a fork is dear and a command costs about the same.
Proposed new targets for the bench: Down 5, Tab 22, PgDn 10 / 14 / 21.
