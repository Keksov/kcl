# kcl read audit: two bash `read` bugs in a UTF-8 locale

Status: CLOSED 2026-12-10 (R0–R4). Archived: docs/dev/archive/read-audit/.

## 1. The bugs

Both were found in fv.serve P5 5c-1 and fixed there (fv.serve._take reads in
the C locale; see fv/P5_DESIGN.md §9.2).

**Bug 1, lead byte + LF.** In a UTF-8 locale, `read` takes a lone UTF-8 lead
byte followed by LF as one bad character. The LF is then not the delimiter,
and the read runs on into the next line.
- Hits plain `read`, `read -n` and `read -t`.
- CI readprobe (run 48335799363): every bash 5.1 and 5.2 has it (Linux glibc,
  musl, Cygwin); every 5.3 is fine.
- Example: a Latin-1 file `name=Jos\xe9\nrole=admin\n` read with
  `while IFS= read -r l` gives ONE line `name=Jos\xe9\nrole=admin`, because
  0xE9 is a UTF-8 lead byte.

**Bug 2, timed read mid-character.** A timed `read` that times out inside a
multibyte character loses the bytes after the first one.
- Happens on 5.3 too (Git-bash 5.3.15).
- Example: a writer sends `e2 82`, pauses longer than `-t`, then sends `ac`.
  The reader gets `e2 ac`; the 0x82 is gone.

**The fix for both** is to run the read in the C locale: an `LC_ALL=C` prefix
on the `read`, or a `local LC_ALL=C` in a scope that runs no caller code. The
bytes delivered are the same as before. Only the delimiter search and the
`-n`/`-N` counts change, and the counts then count bytes, not characters.

## 2. Scope

- In scope: the unit files of kcl (`kcl/<unit>/*.sh`), not their tests,
  examples, benches or docs/dev repros.
- Out of scope unless the owner adds it (decision D1): kbool core (kklass,
  kk.*) and ktests.
- A call site counts when it reads text that can hold non-ASCII bytes: a
  user file, command output, network or terminal input. Reads of /proc,
  of a tool's ASCII protocol, or of kcl's own strings are listed and marked
  safe, with the reason.

## 3. Preliminary inventory (from grep, 2026-12-09)

Unit files with `read`/`mapfile` calls: fv.dlg 25, tpipe 21, fv.serve 14,
thttpserver 13, fv.keyboard 13, tfile 12, fv.video 11, thttpmessage 9,
math 8, tinifile 2, then one each in tutil, tsed, tdictionary,
tcustomapplication, fv.views and fv.drivers.

Classes:
- **A**: safe. The source is ASCII, or the read already runs in C.
- **B**: bug 1. An untimed line read of arbitrary text in the caller's locale.
- **C**: bugs 1 and 2. A timed read of arbitrary text in the caller's locale.
- **D**: counts characters on purpose. A switch to C would change behaviour;
  keep it, and show that neither bug applies.
- **?**: depends on a probe in R0.

| Site | Form | Source | Class |
|---|---|---|---|
| tpipe.sh:1422, 1498, 1531, 1561 (each and the other sinks) | `read -d DELIM` loop | command output | **B** (DELIM LF or printable; NUL is not hit) |
| tpipe.sh:1473 | `mapfile -d DELIM` | command output | A (R0: mapfile is not hit) |
| tinifile.sh:443 `_load` | `read` loop | user ini file | **B** |
| tsed.sh:653 | `read` of line 1 | user sed script | **B** (low: the `#n` check only) |
| tfile.sh:155, 1015 | `read -d ''` whole file (5.1/5.2 path) | user file | A (R0: `-d ''` and EOF are not hit) |
| tfile.sh:992 readAllLines fallback | `mapfile -t` | user file | A (R0: mapfile is not hit) |
| tfile.sh:204 fast path | `read -N max`, Cygwin/MSYS2 5.3 only | user file | A (5.3, untimed) |
| tfile.sh:239 | `read -N 4096` under `local LC_ALL=C` | user file | A |
| fv.dlg.sh:1709 (gauge, line mode) | timed `read` | stdin | **C** if the locale is the caller's |
| fv.dlg.sh:1761, 1769 (gauge, split mode) | timed `read -d '' -n` | stdin | **C** if the locale is the caller's |
| fv.dlg.sh:982 | `read -N 65536` copy of its own temp file | own output | A (R0: untimed `-N` is not hit) |
| fv.dlg.sh:549, 599 | `read -a`, `mapfile -d ' '` on a here-string | dialog text | A (R0: the here-string LF, mapfile and IFS splits are not hit) |
| fv.dlg.sh:655, 663 `_wcutIn` | `read -N W` | dialog text | **D** (W characters by design; untimed, no delimiter) |
| fv.dlg.sh:1945–1966 | split reads under `local LC_ALL=C` | file | A |
| fv.dlg.sh:404, 926, 2295 | own strings, own temp file, a drain | own | A |
| thttpmessage.sh:149 `_readLine`, 584 body | timed `-n` / `-d '' -n` | network | A if every caller pins C (header says so); R1 checks each caller |
| thttpserver.sh:662, 906, 1052 | timed reads | network | A (906, 1052 sit in `local LC_ALL=C` scopes); R1 checks 662 |
| thttpserver.sh:946, 1406 | `read` loop | nc / socat stderr | A (ASCII tool messages); R1 confirms |
| fv.keyboard, fv.video readers, fv.serve | reads under `local LC_ALL=C` | terminal, wire | A |
| tpipe /proc and `enable` reads, tutil:47, math, tcustomapplication:799, tdictionary:613, tfile:727, thttpserver:1244, fv.video:138 | ASCII sources or own strings | — | A |

## 4. Stages

Each stage: worker → my review → commit (kcl first, then the kbool bump),
push to perf, CI. Locally run only the changed unit's tests, plus the whole
kcl/tests when a unit changes.

### R0. Probe matrix on CI

Extend `.github/ci/readprobe.sh`; it stays a diagnostic that never fails.
One line per CI row. Each input runs through each form.

Inputs:
1. lead byte + LF (`a\xc3\nb\n`, `a\xe2\x82\nb\n`);
2. lead byte + the custom delimiter (`-d ''` with NUL, `-d ,`);
3. a lone lead byte at EOF;
4. a 3-byte character split across two writes with a pause, read timed and
   untimed.

Forms:
- plain `read`, `-n`, `-N`, `-t`, `-d X`;
- `mapfile -t`, `mapfile -d X`;
- `read -a <<< "$s"`;
- `LC_ALL=C read` as the control.

Output: which forms have which bug on which bash. This settles every "?"
row in §3.

### R1. Inventory and classification

A worker (Sonnet, linted card) fills §3 completely for every call site in
the unit files. Per site it records:
- the form, and whether the read is timed;
- the source of the text;
- the locale in force at the read: a `local LC_ALL=C` in the function, a
  caller's scope (named), or the caller's locale;
- what the code does with counts (`${#v}` checks, `-n` caps);
- the class, with the R0 row that decides it.

Output: §3 rewritten as the final table, with one regression case per B/C
row.

### R2. Fixes, one group per worker

Every fix comes with a regression row in the unit's tests:
- bug 1: a Latin-1 or lead-byte line must not merge with the next;
- bug 2: a writer that pauses mid-character must not lose bytes. The row
  uses a bounded wait loop (as fv.serve 002 `takew` does) so that loaded
  runners do not flake.

Groups:
1. **tpipe sinks.** `LC_ALL=C` prefix on each `read`, so the callback still
   runs in the caller's locale. Cost: two setlocale calls per record. A
   tpipe bench row on CI compares before and after. `mapfile -d` only if R0
   shows it is hit.
2. **tinifile `_load`, tsed line 1, tfile fallbacks** (the last only if R0
   hits them). `_load` runs no caller code, so a `local LC_ALL=C` in its read
   loop is enough.
3. **fv.dlg gauge readers.** Their partial-line cap is `${#part} > 4096` in
   characters: apply fv.serve's rule (C-locale reads, SLACK on partial
   lines, an exact check on the whole line).
4. **Leftovers** from R1 (thttp callers that do not pin C, if any).

Under a caller LC_ALL that bash cannot restore (fv.video L-1, kcl README
§1.6), a `local LC_ALL` warns on scope exit. Fixes use the prefix form or
an existing pinned scope, and R2 checks one row under such a locale.

### R3. Guard

1. Add a rule to kcl README §1.6: a read of arbitrary text runs in the C
   locale.
2. If the owner agrees (decision D2), add a lint to kcl/tests (next to
   002_Bash51Hazards). It flags a `read`/`mapfile` in a unit file that is
   neither in C nor on an allowlist with a reason.

### R4. Close

- Ledger entries and a PLAN status line.
- Update the memory note bash-read-utf8-lead-lf.
- Archive this plan to docs/dev/archive/ when done.

## 5. Owner decisions (2026-12-10)

- **D1, scope: kcl only.** kbool core and ktests get a separate pass later.
- **D2, lint: yes.** R3 adds the README rule and the kcl/tests lint.

## 6. Results

### R0, local run (2026-12-10)

`.github/ci/readprobe.sh` now prints two lines, lead-LF and mid-char (forms
listed in its header). It takes about 5 s.

- **Git-bash 5.3.15.** lead-LF: all ok. mid-char: tline, tn, tn1 and tN all
  LOST when the pause falls after two bytes of the euro sign (e2 82 | ac).
  Every form is ok when the pause falls after one byte (e2 | 82 ac). The
  untimed read and the C control are ok.
- **Cygwin 5.2.21.** lead-LF: plain, n, t and dcomma MERGED. dNUL, mapfile,
  mapNUL, here, eofd, eofl, N and the C control are ok. mid-char: the same as
  5.3.

So far, then:
- `read -d ''` (whole file), `mapfile` (with LF or NUL), untimed `-N` and a
  read that hits EOF are not hit by bug 1.
- A `-d X` with a printable delimiter is hit.
- The `here` row only covers the here-string's own trailing LF. A
  multi-line here-string read line by line is the plain form.

### R0, CI matrix (run 48405723895, kbool 8f9ab47, 15 rows)

The result is the same on every row of the same bash line, whatever the
runtime (glibc, musl, Cygwin, MSYS2, Git-bash, FreeBSD, macOS).

| bash | Rows | lead-LF | mid-char (e2 82 \| ac) |
|---|---|---|---|
| 5.1.16 | alpine 5.1, ubuntu 22.04 | plain, n, t, dcomma MERGED; the rest ok | tline, tn, tn1, tN LOST |
| 5.2.21 / 5.2.37 | alpine 5.2, debian 13, ubuntu 24.04, cygwin | the same as 5.1 | the same |
| 5.3.9 / 5.3.15 / 5.3.20 | alpine 5.3, fedora 44, ubuntu host, freebsd ×2, macos ×2, git-bash, msys2 | all ok | the same |

On every bash, the untimed read and the LC_ALL=C control are ok in both lines.
A pause after one byte (e2 | 82 ac) is ok in every form.

A local check on Git-bash 5.3.15 and Cygwin 5.2.21, with a lead byte before a
space or a comma inside a line, finds no fault in any of these:
- `mapfile -d ' '`;
- `read -a` and `read x y` word splits;
- `IFS=, read -a`;
- the word split of an unquoted variable.

Bug 1 is about where `read` stops, not about IFS splitting.

**Conclusions:**
1. Bug 1 hits only `read` whose delimiter is LF or another printable byte
   (`-d ,`), on bash 5.1 and 5.2. Not hit: `-d ''`, mapfile with any
   delimiter, `-N`, a read that ends at EOF, and IFS splits.
2. Bug 2 hits every timed read of multibyte text on every bash. The fix is
   the C locale, or no timeout.
3. In §3, every "?" row is now A. tpipe's sinks are B when the delimiter is
   LF or printable; with `-d ''` (NUL records) they are not hit.

### R1, inventory (2026-12-10)

The full table is in R1_TABLE.md: 86 call sites in the unit files.
- A: 76
- B: 5
- C: 3
- D: 2

It supersedes the preliminary table in §3. Changes from §3:
- tsed.sh:653 is A. Its only use is `== "#n"`, and a `#n` line cannot end
  in a lead byte.
- fv.dlg 1761 and 1769 are "C (bug 2)" only, because they are `-d ''` reads.
  1709 is C: bug 2 on pipes (line mode on 5.3 and later), and bug 1 only in
  the untimed regular-file mode on 5.1/5.2.
- The gauge always runs in a UTF-8 locale, because `fv.dlg._call` enforces
  it.
- Every thttp read is in a pinned C scope, and every caller was checked.
- New edge: under a caller's `readonly LC_ALL`, the prefix form prints
  "LC_ALL: readonly variable" on every read but still runs, and
  `local LC_ALL=C` fails with rc 1. tfile._linesFast already guards this
  with `${LC_ALL@a}`.

The B/C rows, with probes on the real units (Cygwin 5.2.21, LC_ALL=C.UTF-8):
- `TPipe.count -- printf 'a\xc3\nb\nc\n'` gives 2, not 3.
- `each` gets the record `a\xc3\nb`.
- A Latin-1 ini file loses its `role` key.

### R2 group 2, tinifile (2026-12-10)

`TIniFile._load` now reads with `mapfile -t`, which bug 1 does not hit; no
locale switch is needed, and a readonly LC_ALL does not matter. The CR is
stripped through a variable, because MSYS and Cygwin bashes drop a literal
`$'\r'` inside a compound assignment. A probe shows it on Git-bash 5.3.15
and MSYS2 5.3.9: `a=( $'y\r' )` gives `y`. kklass tests/131 already notes
it. One behaviour change: a NUL now ends its line, where `read` dropped the
NUL and kept the rest.

Test 012_D6_Locale has two new rows: a Latin-1 line, and a cut `\xc3`
before CRLF. They fail on the old code on Cygwin 5.2. The whole tinifile
suite passes 193/193 on Git-bash 5.3 and on Cygwin 5.2, and kcl/tests
passes 530/530.

### R2 group 3, fv.dlg gauge (2026-12-10)

The three gauge reads (`_gPoll`, and `_gSplit` with `-n 1` and `-n 4096`)
carry an `LC_ALL=C` prefix. `_gLine` and `_gShow` stay in the call's UTF-8
locale.

The cap stays in characters, as the README promises:
- a partial line is dropped only past 4096 + 2 (SLACK);
- a whole line is checked exactly at 4096, and so is the last line without
  LF at the end of stdin, which before went through the partial rule;
- line mode still has no whole-line cap, as the README documents.

014_Gauge has 13 new rows:
- bug 2: a euro sign split by a 0.7 s pause, on the split and line reads;
- bug 1: a regular-file stdin;
- the cap at the boundary, on split and line;
- a readonly `LC_ALL=C`.

They fail on the old code where the bug exists (Git-bash 5.3: bug 2;
Cygwin 5.2: bugs 1 and 2). Results:
- fv.dlg suite on Git-bash: 804/804;
- fv.dlg suite on Cygwin 5.2: 801/802. The one failure is an old timing row
  ("gauge ends at stdin's end", 2444 ms against a 2300 ms limit) under an
  8-worker load; 014 alone passes 60/60 twice;
- kcl/tests: 530/530.

Finding outside this audit, for the fv ledger: under a readonly UTF-8
`LC_ALL` (`readonly LC_ALL=C.UTF-8`), `fv.dlg.run` ends with 255 and no
message before it reads anything, for any widget (a msgbox too). The cause
is not traced. Under a readonly `LC_ALL=C` the gauge works; the prefix's
"readonly variable" message goes to the existing `2>/dev/null` around the
read loops.

### R2 group 1, tpipe (2026-12-10, owner: option (b), the prefix only on bash 5.1/5.2)

On bash < 5.3 (`__TPIPE_RDC`) `each`, `toList`, `first` and `count` read
under an `LC_ALL=C` prefix when `tpipe._rdc` says so. It decides once per
call; the prefix is used only if:
- the locale is UTF-8;
- `LC_ALL` is not readonly;
- `LC_ALL` is empty, or holds a name setlocale takes (tested once per value
  in a subshell and cached in `__TPIPE_LCOK`).

The delimiter must not be NUL. On 5.3 the sinks run their old loop and
never test anything. Each sink has two loop headers.

Probe (Cygwin 5.2.21): a rejected `LC_ALL` over a UTF-8 `LANG` makes every
prefixed read warn "setlocale: LC_ALL: cannot change locale", and after
the loop the locale is C. Hence the subshell test.

The new test 008_ReadLocale has 10 rows. On the old tpipe on Cygwin 5.2,
the four records came back as one. Results:
- the tpipe suite passes 249/249 on Git-bash 5.3 and on Cygwin 5.2,
  005_Bench gates included;
- kcl/tests passes 530/530.

### R3, guard (2026-12-10)

- kcl README §1.6 has the rule: a `read` of arbitrary text runs in the C
  locale. It explains the two bugs, the fix, and the slack rule for a line
  cap in characters, and recommends mapfile where it fits.
- `tests/016_ReadLocale.sh` is the lint. It finds every `read` command in
  the unit files and passes it when one of these holds:
  - P: an `LC_ALL=C` prefix;
  - L: the function pins `local LC_ALL=C`;
  - N: untimed with `-d ''` or `-N`;
  - Z: a `-t 0` probe;
  - A: the function is on the `ALLOW` list (38 entries, each with its
    reason from R1_TABLE).
- A stale `ALLOW` entry fails too. The pattern is checked against its own
  samples.
- Proved by a planted `while IFS= read -r l` in tstopwatch: one failure
  naming the file, the line and the function.
- Current result: 3/3.

### R2 group 1, the CI measurement (bench run 48420347591, kbool 3ff0ee0)

`tools/bench` suite `tpipe`, sides `old` (kcl 5c6e45c, before the tpipe
change) and `cur` (kcl 3525690). Microseconds per record, N = 20000, median
of 5. Ratios are cur/old.

| Row | bash | `tp.each` | `tp.count` | prefix alone (`tp.bare.C - tp.bare`) |
|---|---|---|---|---|
| alpine 5.1 | 5.1.16 | 21.7 → 29.1 (1.34) | 13.8 → 21.4 (1.55) | 7.3 |
| ubuntu 22.04 | 5.1.16 | 21.0 → 32.1 (1.53) | 14.3 → 24.9 (1.74) | 10.6 |
| alpine 5.2 | 5.2.37 | 18.4 → 25.0 (1.36) | 9.9 → 16.5 (1.67) | 6.5 |
| debian 13 | 5.2.37 | 11.4 → 17.1 (1.50) | 7.6 → 13.3 (1.75) | 5.5 |
| cygwin | 5.2.21 | 403 → 432 (1.07) | 382 → 425 (1.11) | 63 |
| alpine 5.3 | 5.3.20 | 16.5 → 16.5 (1.00) | 9.1 → 9.1 (1.00) | — |
| fedora 44 | 5.3.9 | 19.5 → 19.5 (1.00) | 12.3 → 12.4 (1.01) | — |
| ubuntu host | 5.3.9 | 18.3 → 18.2 (0.99) | 11.2 → 11.2 (1.00) | — |
| macos (brew) | 5.3.20 | 23.7 → 25.9 (1.09) | 17.6 → 17.8 (1.01) | — |
| git-bash | 5.3.15 | 426 → 442 (1.04) | 374 → 376 (1.01) | — |
| msys2 | 5.3.20 | 298 → 286 (0.96) | 252 → 244 (0.97) | — |

On bash 5.1 and 5.2 the fix costs what the prefix itself costs: 5.5–10.6 µs
per record on Linux and about 30–40 µs on Cygwin. That is 1.3–1.5× for
`each` and 1.5–1.75× for `count` on Linux, and 1.07–1.11× on Cygwin, where
a record already costs about 400 µs.

On bash 5.3 the code path is the old one, and the rows are within noise
(0.96–1.04). macOS `each` at 1.09 sits beside a `count` of 1.01 on the same
path, so it is noise, not cost.

## 7. Closed (2026-12-10)

Fixed units:
- tinifile `_load`: mapfile;
- tpipe sinks: a prefix on 5.1/5.2;
- fv.dlg gauge: C-locale reads, slack.

Guarded by the README §1.6 rule and `kcl/tests/016_ReadLocale.sh`. CI is
green on 16 rows for every change. Open items, all outside this plan:
- fv ledger RA-1: fv.dlg ends with 255 under a readonly UTF-8 `LC_ALL`;
- fv ledger RA-2: fv.serve tests lose `$'\r'` in a compound assignment on
  MSYS/Cygwin;
- the owner's D1: a separate pass over kbool core and ktests later.
