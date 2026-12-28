# H1 — `trecentlist`: `TRecentList`, a list of recent things that keeps itself in a log file

Plan: [PLAN.md](PLAN.md) §5 (the class), F10 and F11 in §2 (the measurements behind the file's form). Where this card is more exact than §5, the card counts.
Core stage: a critic after the review. Base: kcl 0a46866 (stage H0, `tlinefile`).

## Goal

A kcl unit without a screen: a program adds a value, asks for the newest ones, and finds them again in its next session. It knows nothing of kfm.
Models: `fv.bookmarks` for the shape (one helper `_do` that gives the C locale and calm options, records in arrays of the instance, words for
reasons), `tlinefile` for the encoder and the writer, `tformat` for README and tests.

## The unit `kcl/trecentlist/trecentlist.sh`

`kk.uses kklass_pascal tlinefile`, no `fv.*`. Local names `__trl_*`, the instance's arrays `I_rl_*`. From a method use the **plain** functions `tlinefile._enc`, `_dec`, `_replace`, `_abs`,
`_own`: a static member called in a method hides the instance's fields from the function it calls.

| member | does | rc, `RESULT` |
|---|---|---|
| `Create FILE [readonly]` | reads nothing, makes nothing. FILE is made absolute (a later `cd` changes nothing; `\` as `/` on the Windows runtimes); `''`: this session only | 2: malformed |
| `Add VALUE [LABEL [EXTRA]]` | the record becomes the newest; an older one of the same value goes. One line appended to the file | 0: in the file, or FILE is `''`; 1: in memory only, `reason` says why; 2: VALUE empty, argument count |
| `Count` | | `RESULT` = the number of records, `Max` at most |
| `Get INDEX [value\|label\|extra]` | 0 is the newest; `value` when nothing is named; an empty label gives the value | 0 and `RESULT`; 1 and `''`: no such record; 2: malformed |
| `List ARRAY` | value, label, extra of each record, the newest first; labels as `Get` gives them | `RESULT` = the number of records; 2: a name that cannot take them (the rules of `fv.bookmarks._list`) |
| `Remove VALUE` | gone from memory and from the file | as `Add`; a value that is nowhere: 0, nothing written |
| `Clear` | all of it gone; the file keeps its first line only | as `Add` |
| `Load` | reads the file (again) | as `Add` |
| `Close` | compacts the file when this session has added to it and it is long. The object can be used further | as `Add` |
| `Max` (var) | records kept: 50. Not a number from 1 to 9999: 50 | |
| `reason` (var) | set by every member that touches the file: `none foreign unreadable readonly notfile folder write toolong` | |

`Count`, `Get`, `List`, `Remove`, `Clear` load first when nothing has been loaded yet; they answer from memory also when that fails, and their rc speaks of their own question.
`Destroy` frees the arrays and does not touch the file. Nothing is printed, nobody is asked, nothing of the file is run or expanded.

## The file

```
# kbool recent list 1
<LF>VALUE<TAB>LABEL<TAB>EXTRA<LF>
```

* Fields by `tlinefile._enc`; a label equal to the value is written empty. Always two TABs. The last record of a value counts.
* **A record with both its LFs has at most 900 bytes**, encoded, counted in bytes in every locale (`fv.bookmarks._long` shows how). Longer: without the extra; still longer: without the label too;
  still longer: not written, rc 1, `toolong`. Memory keeps the full record in each case.
* **One `printf ... >> FILE` per record**, no fork. Never `>`.

**Reading.** BOM before the first line and CRs at a line's end are dropped (an editor's; a CR of ours is `%0D`). Skipped: an empty line, one that begins with `#`, one with fewer than
two TABs, one with an empty value. More than two TABs: the rest belongs to the extra. The newest `Max` different values are taken.

**Whose file it is**, by the first line: ours when it is `# kbool recent list 1`, or a beginning of that, at least `# kbool r` (a full disk cut it). An empty file is ours. Anything else:
`foreign`, never written by any member, byte for byte the same.

**When nothing may be written**, `reason` and rc 1: `readonly` (asked for at `Create`; the file is not writable; root, and the file, or for a new one the nearest folder, is not
root's), `notfile` (there and no regular file, or a name that ends in `/`; a FIFO or `/dev/null` is never opened), `unreadable`, `folder` (cannot be made), `write` (the append or the
replacement failed). `foreign`, `notfile`, `unreadable` stay as they were found until the next `Load`; the others are tried anew each time.

**The first append of a session** looks at the first line once. A file that is missing or empty, **at any append** (somebody may delete it while the session runs; `[[ -s ]]`
costs nothing), gets the first line first, with `>>`. A missing one is made with mode 600 and its folder with 700: the only fork of `Add`. Two sessions
that do this at the same time leave the first line twice; that is why `#` lines are skipped.

**Memory and file.** The session's own `Add`s are kept in order. `Load` gives: what the file holds, then these on top. So they are the newest ones, whatever other
sessions wrote, and one that never reached the file is not lost before the end. `Remove` and `Clear` take values out of them as well.

**Compacting**, at `Load` and at `Close` when the file has more than 4 × `Max` records, and at every `Remove` / `Clear` that changes something: the file is read, the newest `Max` of **the file**
(not of memory: another session may have removed something) are written by `tlinefile._replace`. Its FUNC reads the file once more: changed since the reading → rc 1, and the whole
step begins again, five times at most, then `write`. So a record that another session appends is lost only between FUNC and the rename. A failed compaction at `Load` or `Close` loses
nothing and is not reported by `Load`.

## Tests (`trecentlist/tests/`, `tests.sh`; `kcl/tests/306_trecentlist.sh` as the other stubs)

* `001_Contract`: as tformat's and tlinefile's: `set -eu`, silence, `RESULT`, malformed calls, no `fv.*` unit, no names left after `delete`, two instances side by side, only the named functions fork.
* `002_List`: order, one record per value, `Max` (also changed later), labels and extras, `Get` out of range, `List` and bad array names, FILE `''`, values: TAB, LF, CR, `%09`, `#x`, `*`, `$(...)`, `]`, `-n`, blanks
  at the ends, not UTF-8.
* `003_File`: the bytes of the file after a series of `Add`; a second session; each rule of *Reading* and of *Whose file*; 900 and 901 bytes for each of the three steps, also with characters of two
  bytes; the file deleted, emptied, replaced by a foreign one while the session runs; `Add` before `Load`, one of them too long.
* `004_Failures`: every word of `reason`; foreign files untouched by every member; a link that stays one; `__TLF_*` hooks; a failed append (a folder in the file's place, no `-w`), then a good one.
* `005_TwoSessions`: two processes that append 200 records each, of 100 and of 900 bytes: all whole; both make the file at once; one appends while the other compacts (by a shim or a hook, not by timing);
  one removes a value the other has in memory, the other closes: it stays gone.
* `006_CallerState`: as `fv.bookmarks/tests/005`: nocasematch, failglob, nullglob, noglob, odd IFS, `set -eu`, noclobber, allexport, C / UTF-8 / none / readonly `LC_ALL`: the same answers, the same bytes, the same state after.

What a system cannot show is skipped with a reason. No test waits by `sleep` for something to have happened.

## Rules

* Touch only `trecentlist/` and `tests/306_trecentlist.sh`. Not `tlinefile`, `fv.*`, `kcl/README.md`, `CHANGELOG.md`, `kcl_units.sh`, `docs/`: other sessions work in this tree. A fault in `tlinefile`: report it.
  No commit, push, stash, checkout, reset.
* Bash 5.1 to 5.3 (kcl/tests lints 002, 016, 017 apply). `local -a x=("$v")` loses a CR on Git-bash: declare first, assign after. No here-string of about 64 KB. An associative subscript with foreign text only
  in plain assignments and `${a["k$v"]+x}`, never in `(( ))`, `[[ -v ]]` or `unset`.
* On Git-bash all test files, on Cygwin (`C:\bin\cygwin64\bin\bash.exe`, from Git-bash with `MSYS_NO_PATHCONV=1` and `PATH=/usr/bin:/bin` set inside) 003, 004, 005. ShellCheck as CI does it. A single file prints nothing when it
  passes: count with `--verbosity info`.
* No live terminal, windows, VM. No background job outlives its call; children of a test are waited for; `timeout -k 30 N`; kill only your own pids. Python only as `python -I file.py`.

## Done when

1. All files green as above, with counts.
2. Mutants, each caught by a named test: `>` for `>>` with the first line; the LF in front left out; the first line not looked at; the two-TAB rule off; `#` lines not skipped; 900 → 4000; no FUNC; the retry off;
   compaction writes memory instead of the file; `Load` does not put the session's records on top; `[[ -s ]]` before the append left out; FIFO opened.
3. Times on Git-bash (median of 5): `Add` to a file that is there ≤ 2 ms; `Load` of 1000 records with `Max` 50 ≤ 100 ms; loading the unit.
4. A README as `tlinefile`'s, with the file format, the limits (no lock, the window that is left, NUL bytes, 900 bytes) and an example that runs.
5. A report: counts, mutants with their tests, times, every deviation from the card with its reason, ambiguities of the card and how they were settled, the texts proposed for README, CHANGELOG, `kcl_units.sh`.
