# P1a — the panel's state for a plugin

Plan: [PLAN.md](PLAN.md) §3.2, facts F3 to F5, F17, F18, F24. Where this card is more exact, the card counts. The contract was approved by the owner on 2026-12-30 (PL-D11).
Base: kcl b675999 (fv.fm.sh of c3bda84).

## Goal

A panel can show something that is no folder, and every function of kfm that reads the panel's folder does the right thing then. **There is no plugin yet**: no class, no registry, no gate, no key.
The tests put the variables in place by hand. For a user nothing changes, on the screen, in the files, in speed.

## The state

One block beside `RCK...`, emptied in `_main` at both places where its neighbours are, exchanged in `_swap`'s second loop:

| variable | files | a plugin's panel |
|---|---|---|
| `__FV_FM_PL[N]`, `PO[N]`, `PD[N]`, `PT[N]` | `''` | the plugin's name, its object (P1b), the place, the title |
| `__FV_FM_BASE[N]` | `''` | the real folder; never empty when `PL[N]` is not |
| `__FV_FM_D[N]`, `__FMFV_N_dir` | the folder | `/dev/null/NAME` |

**`fv.fm._base N`** — REPLY = `BASE[N]`, or `D[N]` when that is `''`. No fork, one line.

## Who changes

| function | change |
|---|---|
| `_exec N DIR TEXT [Q]`, `_shell N DIR TEXT` | the folder is an argument now (the test `-d`, `dosShell -C`, the message of `_cannot`); neither reads `D[N]` or asks `_base`. `PWD` from `OLD[N]` stays |
| `_run` | gives `_exec` the folder of `_base` |
| `_enter` (`./NAME`), `_open` (F3, F4, Shift+F4, fvdlg) | give `_exec` **`D[N]`** (F17: with the base folder F4 on an entry would change a real file of the same name) |
| `_cdw` | a relative path and an empty entry of `CDPATH`: from `_base` |
| `_cpTo` | a relative target: joined to `_base` |
| `_prompt`, `_clShow` (cwd file, the cache key) | `_base` |
| `_cfgSave`, `_cfgEnd` (the early return) | `_base` |
| `_push` | the window's title is `PT[N]` when `PL[N]` is set, else `D[N]`; `Dir` stays `D[N]`. Drawn anew when the title **or** `Dir` differs: a plugin's title may be the text of a folder |
| `_read`, a folder read well | `OLD[N]` = the `_base` of before, when that is another folder; `PL PO PD PT BASE` emptied where `D[N]` is set. A failed read changes nothing, as today. Leaving a plugin is never "the same folder again" (its marks do not stay), also when the folder is the base |
| `_place` | `PL[N]:PD[N]` when `PL[N]` is set |
| `_goPlace` | "the panel shows it already" is asked by `_place`, not by `D[N]`: to the base folder's path from a plugin's panel is a real move |
| `_reread` | `PL[N]` set: nothing, rc 0 (PLAN §3.3: no reading behind the user's back; Ctrl+R comes with P1c) |
| `_up` | `PL[N]` set: nothing, rc 0 (P1c) |
| **new `_leave N [ENTRY]`** | out of a plugin: `_base` is loaded with the focus on ENTRY; gone: its nearest parent that can be read, as `_reread` climbs (one function for both, `_climb`), the focus on the folder it came from. `RCW=jump`, `RCD=''`. None can be read: `_cannot`, rc 1, the panel stays as it was. Without `PL[N]`: nothing |
| `_rcAdd`'s callers | nothing of a plugin's place is recorded before P2c: `_did` and `_rcEnd` skip a panel with `PL[N]`; `_rcLeft` with a plugin's place as OLD records nothing and leaves `RCP`, `RCE` as they are, `RCW=jump`, `RCD=''`. `_go` tells it which it was (before `_load`, afterwards `PL[N]` is empty) |

Everything else keeps `D[N]`. Any other reader of `D[N]`, of `__FMFV_N_dir` or caller of `_exec` that you find and that is not named here: into the report, not changed.

`_xchg` and the listing: nothing. What a plugin's listing sets (`LZ`, `LZS` 0, `LNG` 1, `INC` 0, `FOLD` 0, `KK` '') is P1b's; the tests set it.

## Tests

New `fv.fm/tests/051_PluginState.sh` (052 when it takes longer than a minute on Git-bash), on `fm_steplib.sh`. A step function of the test file puts a panel into the state: `tst`, place `x`, title `Test: x`, base `$P` (a
folder of the fixture), entries **with the names of real files and folders of the base folder**, an executable and a folder among them, `..` at the end.

* The title on the screen; the prompt, the cwd file, the settings' `folder` and the start after it: the base folder. `cd -` after leaving: what the base was.
* A typed command runs in the base folder (`pwd` into a file outside); `cd sub`, `cd ..`, `cd` with a `CDPATH` that has an empty entry; each leaves the state empty.
* `../x`, `sub`, `./new` as the target of F5 in a plugin's panel's box meet the base folder (call `_cpTo`, F5: `../..` of `/dev/null/NAME` is `/`).
* Ctrl+U with a plugin in one panel, twice; Ctrl+U, F10, a start: the folders and the letters of the lists as they should be.
* `_goPlace` to the base folder's own path, with an ENTRY; to another folder; one that is gone (the state stays).
* `_leave`: the entry; the base gone: the nearest parent; nothing readable (as far as rights tell; not as root).
* A command, F7 and F8 in the **other** panel: the plugin's panel keeps rows, focus, marks (counter on `_read`).
* The history: nothing of `tst:x` in the file or the rows, after `cd`, a mark, a command, the end.
* **The second protection** (F5), which this stage gives to all later ones: with no gate at all, each of Enter on the executable and on the folder, F3, F4, Shift+F4 with a name, F5 and F6 out of the panel and into it (the
  target the box offers, Enter), F7 with a name, F8 with Yes, Shift+F6 with a name, Ctrl+L, Space on a folder. After each: **the whole fixture tree byte for byte the same**, kfm lives, the panel stays or a message says why. This runs on every system of
  CI: `/dev/null/NAME` has been tried on Git-bash and Cygwin only. When a key does change something, do not mend it in passing: it is the most important line of your report. Shift+F4 and F4 use an editor that writes into the file it is given.
* Files as ever: a session without a plugin has the five variables empty at its end; two sessions one after the other in one shell: nothing left from the first.

Mutants, each killed by a named test: `_enter` and `_open` with the base folder; `_run` with `D[N]`; `_cpTo`, `_cdw`, `_cfgSave`, `_cfgEnd`, `_prompt`, the cwd file with `D[N]`; `_goPlace` comparing `D[N]`; `_push` comparing the title alone; a variable not in `_swap` (one by one, five);
not emptied by `_read`; `_reread` without its test; `_leave` without the climb; `_did`, `_rcEnd`, `_rcLeft` recording the place.

Tests that pin today's code (038 has `_exec` or `_shell`) are changed only for the new argument; say which lines.

## Rules

As in [H2_CARD.md](H2_CARD.md), "Rules", and: touch only `fv.fm/fv.fm.sh`, `fv.fm/README.md` ("Internals", two or three sentences) and `fv.fm/tests/`. A temp folder is checked before a path is built from it. No test ever has `rm`, `mv` or `chmod` with a path under `/dev`
in its own text. Single test files, one after another: it is the owner's laptop, everything on every system runs in CI after the review.

## Done when

1. The new tests, 001, 005, 012, 016, 030, 038, 041, 043, 046, 047, 048, 050 are green on Git-bash; the new ones, 001, 016 and 046 on Cygwin; counts. ShellCheck as CI does it; `kcl/tests` lints 002, 016, 017.
2. The mutants are killed, a table with their tests.
3. Times on Git-bash, median of 5, before (`git show b675999:fv.fm/fv.fm.sh`) and after: the start, Enter and Backspace, Ins, a key that only moves the focus. More than 2 ms on any: say where it goes.
4. A report: changes with line numbers, counts, mutants, times, deviations with reasons, unclear points, and every reader of `D[N]` that is not in the table with one word why it is right (gated later, a listing, a message).
