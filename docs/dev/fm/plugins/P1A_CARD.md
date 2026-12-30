# P1a — the panel's state for a plugin

Plan: [PLAN.md](PLAN.md) §3.2, facts F3 to F5, F17, F18, F24. Where this card is more exact, the card counts. The contract was approved by the owner on 2026-12-30 (PL-D11).
Base: kcl b675999 (fv.fm.sh of c3bda84). The card has been through a critic (2026-12-30: no S1, 4 S2, 9 S3, all taken over), who built it once for a trial: the design holds.

## Goal

A panel can show something that is no folder, and every function of kfm that reads the panel's folder does the right thing then. **There is no plugin yet**: no class, no registry, no gate, no key.
The tests put the variables in place by hand. For a user nothing changes, on the screen, in the files, in speed.

## The state

One block beside `RCK...`, emptied in `_main` beside `RCK`, before `_panels`, and again at its end where `APP` is emptied; exchanged in `_swap`'s second loop:

| variable | files | a plugin's panel |
|---|---|---|
| `__FV_FM_PL[N]`, `PO[N]`, `PD[N]`, `PT[N]` | `''` | the plugin's name, its object (P1b), the place, the title |
| `__FV_FM_BASE[N]` | `''` | the real folder; never empty when `PL[N]` is not |
| `__FV_FM_D[N]`, `__FMFV_N_dir` | the folder | `/dev/null/NAME` |

**`fv.fm._base N`** — REPLY = `BASE[N]`, or `D[N]` when that is `''`. No fork, one line. Mind who holds something in REPLY: `_clShow` and `_prompt` keep the caller's as today (a test);
`_cfgEnd` asks `_base` before `_kpFirst`, whose letter it compares.

## Who changes

| function | change |
|---|---|
| `_exec N DIR TEXT [Q]`, `_shell N DIR TEXT` | `Q` is the fourth now. The folder is an argument (the test `-d`, `dosShell -C`, the message of `_cannot`); neither reads `D[N]` or asks `_base`. `PWD` from `OLD[N]` stays |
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
| `_reread` | `PL[N]` set: nothing is read, rows, focus and marks stay, rc 0; **only the mini status is drawn** (`_qsBar N`): `_exec` leaves `Exit status 3` and `Not run` to this call (PLAN §3.3: no reading behind the user's back; Ctrl+R comes with P1c) |
| `_up` | `PL[N]` set: nothing, rc 0 (P1c) |
| **new `_leave N [ENTRY]`** | out of a plugin: `_base` is loaded with the focus on ENTRY; gone: its nearest parent that can be read, as `_reread` climbs (one function for both, `_climb`), the focus on the folder it came from. `RCW=jump`, `RCD=''`. None can be read: `_cannot`, rc 1, the panel stays as it was. Without `PL[N]`: nothing |
| `_rcAdd`'s callers | nothing of a plugin's place is recorded before P2c: `_did` and `_rcEnd` skip a panel with `PL[N]`; `_rcLeft` with a plugin's place as OLD records nothing and leaves `RCP`, `RCE` as they are, `RCW=jump`, `RCD=''`. `_go` tells it which it was (before `_load`, afterwards `PL[N]` is empty) |

Everything else keeps `D[N]`. Known and left: `_books` offers `tst:x` for a bookmark (P2c). Any other reader of `D[N]`, of `__FMFV_N_dir` or caller of `_exec` that you find and that is not named here: into the report, not changed.

`_xchg` and the listing: nothing. What a plugin's listing sets (`LZ`, `LZS` 0, `LNG` 1, `INC` 0, `FOLD` 0, `KK` '') is P1b's; the tests set it.

## Tests

New `fv.fm/tests/051_PluginState.sh` (052 when it takes longer than a minute on Git-bash), on `fm_steplib.sh`. A step function of the test file puts a panel into the state: `tst`, place `x`, title `Test: x`, base `$P` (a
folder of the fixture), entries **with the names of real files and folders of the base folder**, an executable and a folder among them, `..` at the end. It sets the whole of it: `name kind size mtime mode`, `UP[N]` = the index of `..`
(`_isUp` goes by it), `ld fsz fdt fnm dsz` and the marks emptied, `FOC`, `TOP`, `RCD[N]=''` (else `_did` returns at once), then `_view` and `_push`. It stops the test when NAME is empty: the panel's folder must never be `/dev/null` itself.
`fm_steplib.sh`'s `run` always gives two folders and no cwd file, and each run is a subshell: own runners for a start from the settings (`run0` of 046), for `--cwd-file`, and for two sessions in one shell (045 with `AFTER`).

* The title on the screen; the prompt, the cwd file, the settings' `folder` and the start after it: the base folder. A settings file written by hand that already says the base folders, the letters and the side: byte for byte the same after a session with the state set. `cd -` after leaving: what the base was.
* A typed command runs in the base folder (`pwd` into a file outside), and `exit 3` shows `Exit status 3` in the plugin's panel; `cd sub`, `cd ..`, `cd` with a `CDPATH` that has an empty entry; each leaves the state empty.
* `../x`, `sub`, `./new` as the target of F5 in a plugin's panel's box meet the base folder: only the function `_cpTo` is called, no key, no engine (PLAN fact F5: `../..` of `/dev/null/NAME` is `/`).
* Ctrl+U with a plugin in one panel, twice; Ctrl+U, F10, a start: the folders and the letters of the lists as they should be.
* `_goPlace` to the base folder's own path, with an ENTRY; to another folder; one that is gone (the state stays).
* `_leave`: the entry; the base gone: the nearest parent; nothing readable: `_read` wrapped to refuse every folder (by rights it cannot be reached: the climb ends at `/`).
* Backspace, Ctrl+PgUp and Enter on `..`: nothing, no box.
* A command, F7 and F8 in the **other** panel: the plugin's panel keeps rows, focus, marks (counter on `_read`).
* The history: nothing of `tst:x` in the file or the rows, after `cd`, a mark, a command, the end.
* **The second protection** (PLAN fact F5), which this stage gives to all later ones: with no gate at all, each of Enter on the executable and on the folder, Ctrl+PgDn on the folder, F3, F4, Shift+F4 with a name, F5 and F6 out of
  the panel and into it (the target the box offers, Enter), F7 with a name, F8 on a file and on a folder with Yes, Shift+F6 with a name, Ctrl+L, Space on a folder.
  * **Each key script runs twice: on the plugin's panel, and as a control on the base folder shown as files.** The control must change the tree (F3 and F4 with a program that writes into the file it is given, Enter on a program that writes, Shift+F4, F5, F6, F7,
    F8, Shift+F6) or `D[N]` (Enter and Ctrl+PgDn on the folder). Without it a script that never came to its work looks like a protection.
  * On the plugin's panel, after each: the whole fixture tree byte for byte the same, `D[N]` the same, kfm lives, and the message or error box that key gives, by its text.
  * Yes is `key kbChar y` (Enter is No); on a folder F8 asks twice. The focus is set by name, never by counting rows.
  * It runs on every system of CI: `/dev/null/NAME` has been tried on Git-bash and Cygwin only. The rows run as a plain user: as root it stays untested, say so in the test's head. When a key does change something, do not mend it in passing: it is the first line of your report.
* Files as ever: a session without a plugin has the five variables empty at its end; two sessions one after the other in one shell: nothing left from the first.

Mutants, each killed by a named test: `_enter` and `_open` with the base folder; `_run` with `D[N]`; `_cpTo`, `_cdw`, `_cfgSave`, `_cfgEnd`, `_prompt`, the cwd file with `D[N]`; `_goPlace` comparing `D[N]`; `_push` comparing the title alone; a variable not in `_swap` (one by one, five);
not emptied by `_read`; `_reread` and `_up` without their test; `_reread` without the mini status; `_leave` without the climb; `_did`, `_rcEnd`, `_rcLeft` recording the place. `PO` and the panel's `Dir` have no reader yet: their mutants are killed by comparing
the variables themselves (`${__FV_FM_P[N]}_data[Dir]`). The one of `_cfgEnd` shows only in the file written by hand.

Tests that pin today's code (038, line 220: `$2` becomes `$3`) are changed only for the new argument; say which lines.

## Rules

As in [H2_CARD.md](H2_CARD.md), "Rules", and: touch only `fv.fm/fv.fm.sh`, `fv.fm/README.md` ("Internals", two or three sentences) and `fv.fm/tests/`. A temp folder is checked before a path is built from it. No test ever has `rm`, `mv` or `chmod` with a path under `/dev`
in its own text. Single test files, one after another: it is the owner's laptop, everything on every system runs in CI after the review.

## Done when

1. The new tests, 001, 005, 012, 016, 030, 038, 041, 043, 046, 047, 048, 050 are green on Git-bash; the new ones, 001, 016 and 046 on Cygwin; counts. ShellCheck as CI does it; `kcl/tests` lints 002, 016, 017.
2. The mutants are killed, a table with their tests.
3. Times on Git-bash, median of 5, before (`git show b675999:fv.fm/fv.fm.sh`) and after: the start, Enter and Backspace, Ins, a key that only moves the focus. More than 2 ms on any: say where it goes.
4. A report: changes with line numbers, counts, mutants, times, deviations with reasons, unclear points, and every reader of `D[N]` that is not in the table with one word why it is right (gated later, a listing, a message).
