# H0 — `tlinefile`: a line of a small file, and a file replaced safely

Plan: [PLAN.md](PLAN.md) §5, §8. Core stage: a critic after the review. Base: kcl 065041b.

## Goal

The encoder of a line and the writer of `fv.bookmarks` go into a kcl unit **without a screen**, so that `trecentlist` (H1) can use them.
`fv.bookmarks` goes over to the unit and behaves as before, to the byte and to the reason word. This is a move, not a redesign.

## The unit `kcl/tlinefile/tlinefile.sh`

Shape, settings block, `_ret`, contract: as `tformat` (kcl README §1). `kk.uses kklass_pascal`, nothing else: above all no `fv.*`. Local names `__tlf_*`.

| public (static proc) | does |
|---|---|
| `tlinefile.encode TEXT` | `RESULT` = TEXT as one line may hold it: `%` TAB LF CR as `%25 %09 %0A %0D`, a `#` at the beginning as `%23` |
| `tlinefile.decode TEXT` | the way back; any other `%xx` stays as it is |
| `tlinefile.replace FILE TEXT [FUNC]` | TEXT becomes the content of FILE. rc 0; rc 1: FILE is as it was, `RESULT=''`, `REPLY` = the reason word; rc 2: a malformed call (count, FILE empty, FUNC is no function) |

Under each stands a plain function for other kcl units, without the dispatcher: `tlinefile._enc`, `tlinefile._dec` (`REPLY`), `tlinefile._replace` (rc,
`REPLY` = the reason word, `''` with rc 0). They leave `RESULT` alone and expect what `fv.bookmarks._do` gives: C locale, no nocasematch, calm options.
The public members provide that themselves, in the way of `fv.bookmarks._do` (a readonly `LC_ALL` included), and put the caller's state back.

`replace` is today's `_write` from "the real file behind the links" on, plus `_replace`, `_own`, `_abs`:

1. a relative FILE is taken from `PWD`; on the Windows runtimes `\` counts as `/`; one that ends in `/`, or is there and is no regular file: `notfile`;
2. the links followed, 40 at most, else `notfile`; the link itself stays;
3. not writable, or, as root, not root's (the file, or the nearest folder that is there): `readonly`;
4. the folder made (700) when it is missing and FILE is no link; it cannot be made or written: `folder`;
5. a new file beside the real one, `.tlinefile.tmp.$BASHPID.$RANDOM`, mode 600, never over one that is there; `cp -p` of the old file for its mode; the text; read
   back and compared; any failure: `write`, the new file removed;
6. FUNC, without arguments, in this shell, right before the rename; its rc other than 0: reason `check`, the new file removed;
7. `mv -f`; a folder that came in between is `write`, and what `mv` put into it is removed.

FUNC sees its caller's locals (dynamic scope): no local of the unit may have a name without the prefix, `REPLY` excepted. Hooks for tests as today:
`__TLF_FAILW` (`short` too), `__TLF_FAILMV`, `__TLF_ROOT`, empty at load whatever the environment says.

## fv.bookmarks

* `kk.uses` gets `tlinefile`. `_enc`, `_dec`, `_own`, `_replace` and the moved part of `_write` go; `_abs` stays if `_create` still needs it. No copy is left behind.
* `_write` keeps: the checks of `_file`, `_ro`, `toolong`, `_text`, `_check`, "the file says it already", `_seen`. FUNC is a function that calls
  `_check` with `_write`'s own argument (`force` or none). The reason `check` leaves the word that `_check` has set; the other words go through unchanged.
* The tests: only the names of the three hooks, of the temporary file, and in 001 the list of functions that may fork. **No expected value changes.** The search for
  left-over temporary files must look for the new name (a search for the old one passes on nothing).
* README: the name of the temporary file, the hooks, one sentence that names the unit.

## Tests of the unit (`tlinefile/tests/`, `tests.sh` as tformat's; `kcl/tests/109_tlinefile.sh` as `108_tformat.sh`)

* `001_Contract`: as tformat's; loads no `fv.*` unit; the hooks are not taken from the environment; a caller's nocasematch, `-u -e -f -C -a`, `LC_ALL` (readonly
  UTF-8 too), `IFS`, `umask` are the same after each member; no names left.
* `002_Encode`: there and back for TAB, LF, CR, `%`, `%09` as text, `%2509`, `#` first and later, empty, a byte that is not UTF-8, `$(...)`, blanks at the ends;
  the result never holds TAB, LF, CR; also under nocasematch (`%0a` is not `%0A`) and in a UTF-8 locale.
* `003_Replace`: a new file (600), an old one (mode kept), no folder (700), a link, a chain, a loop, a dangling link, `/dev/null`, a folder as FILE, a readonly file and folder, FUNC
  rc 0 / rc 1 / that sees a local of its caller, each hook, a temporary name that is taken, a text without a LF at its end, an empty one, one of 300 KB, nothing left beside
  the file after every failure and the old content byte for byte.

A case that a system cannot show (Windows modes, root) is skipped with a reason, as 004_Writing does.

## Rules

* Do **not** edit: `fv.fm/`, `kcl/README.md`, `CHANGELOG.md`, `kcl/tests/kcl_units.sh`, `docs/` : other sessions work in this tree, the supervisor does these at the
  commit. If a test of `fv.fm` needs a change, say so in the report. No `git stash`, `checkout`, `reset`, `commit`, `push`.
* Run only the new unit's tests and `fv.bookmarks/tests` files, one at a time, on Git-bash, and 003 and 004_Writing on `C:\bin\cygwin64\bin\bash.exe`. ShellCheck of the changed files as CI does it.
* Bash 5.1 to 5.3. `local -a x=("$v")` loses a CR on Git-bash: declare first, assign after. A here-string of 64 KB can hang: `< <(printf ...)`. Write files that
  hold a doubled backslash with the Write tool. Python only as `python -I file.py`; a hook blocks it from stdin.
* No live terminal, no windows, no VM. No background job outlives its call; `timeout -k 30 N`; kill only your own pids; at the end list your processes.

## Done when

1. All files of `tlinefile/tests` and `fv.bookmarks/tests` are green on Git-bash; the two named ones on Cygwin.
2. Mutants, each caught by a named test, then undone: no read back; `mv` over a link; no FUNC; FUNC's rc ignored; `%25` decoded first; the temporary file left after a failure; `>` in
   place of the exclusive creation.
3. `git diff fv.bookmarks/tests` shows changed names only.
4. `Save` and `Load` of 500 records are not slower than before by more than 5 % (median of 5, both versions in turn).
5. Report: what was done, test results as counted, the mutants with their tests, the times, deviations from this card with the reason, and the texts proposed for README (the row of the
   unit table), CHANGELOG and `kcl_units.sh`.
