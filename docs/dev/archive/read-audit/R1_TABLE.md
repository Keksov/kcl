# kcl read audit R1: inventory and classification (read-only, 2026-12-10)

Scope: every `read` / `mapfile` / `readarray` call in `kcl/<unit>/*.sh` (not tests, examples, bench, docs).
86 call sites (rows below; a `read` and the mapfile/read pair on neighbouring lines of one `if/else` count as one row).
fpjson has no unit file (bench, docs, tests only). fv.views, fv.drivers, fv.app, fv.dialogs, fv.histlist, fv.menus, fv.mouse,
dateutils, tarray, tawk, tfind, tgrep, thead, ttail, tlist, ... have no read call (only prose, `property X read Y`, messages).
Method: strict grep of calls, plus a loose grep of every `read|mapfile|readarray` word outside comments; the loose set minus the
strict set is one message string (tfile.sh:494).

Count: A 76, B 5, C 3 (one C, two "C (bug 2)"), D 2.

Rules used (PLAN §6, R0): bug 1 = `read` with delimiter LF or a printable byte, on 5.1/5.2 (not `-d ''`, mapfile, `-N`, EOF, IFS splits,
and not a lead byte in the middle of a line: only a lone lead byte right before the delimiter); bug 2 = any timed read of text that can hold
multibyte characters, every bash.

Locale legend. "pinned(f)" = `local LC_ALL=C` in the function itself; "pinned(caller X:line)" = in a caller's scope, quoted. "UTF-8" = the
caller's locale (kcl assumes UTF-8, README 1.6).

## 1. The table

### tpipe/tpipe.sh

| Site | Function | Form | Source | Locale at the read | Counts | Class | Why |
|---|---|---|---|---|---|---|---|
| 573 | tpipe._stOpen | `read -r -t 10 -u FD`, LF | `builtin enable` list (builtin names) | caller's | none | A | ASCII: names of bash builtins, written by tpipe's own `<( builtin enable )` |
| 618 | tpipe._stClaim | `read -t 0 -u` probe | status pipe | caller's | none | A | `-t 0` reads nothing |
| 619 | tpipe._stClaim | `read -r -u`, LF, untimed | status pipe | caller's | none | A | the pipe holds only `\n__TPST PID RC\n` (printf at 767/769); nothing else is written to that fd; ASCII |
| 961 | tpipe._ptScan (cygwin) | `read -r`, LF | /proc/PID/ppid | caller's | none | A | a number |
| 970 | tpipe._ptScan (linux) | `read -r`, LF | /proc/PID/stat | caller's | none | A | the line ends with digits (comm sits mid-line; a lead byte inside a line is not hit) |
| 980 | tpipe._ptScan (ps) | `read -r a b`, LF | `ps -A -o pid= -o ppid=` | caller's | none | A | numbers |
| 999 | tpipe._ptParent | `read -r`, LF | /proc/PID/stat | caller's | none | A | as 970 |
| 1027 | tpipe._ptDesc | `read -r`, LF | /proc/PID/task/*/children | caller's | none | A | pids |
| 1071 | tpipe._ptOrphans | `mapfile -d '' -t` | /proc/PID/environ | caller's | none | A | mapfile is not hit; the content is only compared with `__TPIPE_TREE=` |
| 1102 | tpipe._nap | `read -r -t 0.01` on /dev/ptmx | nothing (a delay) | caller's | none | A | the read never gets data; value unused |
| 1119 | tpipe._ptFrozen | `read -r p s`, LF | `ps -o pid= -o state=` | caller's | none | A | ASCII |
| 1128 | tpipe._ptFrozen | `read -r`, LF | /proc/PID/stat | caller's | none | A | as 970 |
| 1205 | tpipe._ptAlive | `read -r`, LF | /proc/PID/stat | caller's | none | A | as 970 |
| **1422** | TPipe.each | `read -r -d "$d" -u FD`, d = LF (or NUL with `-0`), untimed | producer stdout (user data) | caller's (UTF-8). Callback `"$__tpi_cb"` runs in the same frame | none; line goes to the callback unchanged | **B** | LF delimiter, any text. `-0` (NUL) is not hit |
| 1473 | TPipe.toArray | `mapfile -t -d "$d" -u FD` | producer stdout | caller's | none | A | R0: mapfile is not hit |
| **1498** | TPipe.toList | `read -r -d "$d" -u FD`, untimed | producer stdout | caller's. `"$__tpi_add"` (INST.Add) runs in the same frame | none | **B** | as 1422 |
| **1531** | TPipe.first | `read -r -d "$d" -u FD`, untimed | producer stdout | caller's | none | **B** | as 1422; RESULT = the merged text |
| **1561** | TPipe.count | `read -r -d "$d" -u FD`, untimed | producer stdout | caller's | the record COUNT is the result | **B** | a lead byte before LF merges two records: the count is short |

All of TPipe is reachable from TUtil wrappers (TGrep, TSed, TAwk, TFind, THead, TTail sinks, `tutil.sh:753..900`), so B rows reach their users.

### tinifile, tsed, tfile, tutil, tdictionary, tcustomapplication, math

| Site | Function | Form | Source | Locale at the read | Counts | Class | Why |
|---|---|---|---|---|---|---|---|
| **tinifile.sh:443** | TIniFile._load (called from the ctor at 665 and TMemIniFile.Rename at 1289) | `while IFS= read -r line \|\| [[ -n ]]`, LF, untimed | user ini file | caller's. `TIniFile._fill` runs after the loop in the same function and must stay in the caller's locale (case folding) | none | **B** | a Latin-1 / lead-byte line merges with the next line |
| tsed.sh:653 | TSed.buildArgv | `read -r first < scriptFile`, LF | line 1 of the user's sed script | caller's | none | A | only `== "#n"` is tested. A line 1 that is `#n` has no lead byte, so it is never merged; a merged line is `!= "#n"` just as before. No wrong decision is possible (the plan had "B low") |
| tfile.sh:155 | tfile._slurp | `read -r -d ''` whole file | user file | caller's | RESULT used whole | A | `-d ''` is not hit (R0 dNUL, eofd) |
| tfile.sh:204 | tfile._readFast | `read -r -N 2147483647`, untimed | user file | caller's | `${#v} < 512` only picks the path | A | `-N` is not hit; 5.3 on Cygwin/MSYS2 only; untimed |
| tfile.sh:239 | tfile._linesFast | `read -r -N 4096`, untimed | user file | pinned(f): `local LC_ALL=C` at 231 | chunks of 4096 bytes | A | pinned |
| tfile.sh:727 | tfile.fileAttributesToInteger | `IFS=, read -ra <<<` | attr names | caller's | none | A | one-line here-string; the here-string's own LF is not hit (R0 `here`) |
| tfile.sh:992 | tfile.readAllLines fallback | `mapfile -t` | user file | caller's | none | A | mapfile is not hit |
| tfile.sh:1015 | tfile.readAllTextVar | `read -r -d ''` | user file | caller's | `${#}` is the result character count | A | `-d ''` is not hit |
| tutil.sh:47 | tutil._settings (load time) | `read -r < /proc/version` | /proc | caller's | none | A | ASCII |
| tdictionary.sh:613 | TObjectDictionary.Create | `read -ra <<<` | ownership tokens (doOwnsKeys, ...) | caller's | none | A | one-line here-string |
| tcustomapplication.sh:799 | TCustomApplication.GetEnvironmentList | `readarray -t < <(compgen -e)` | variable names | caller's | none | A | mapfile not hit; names |
| math.sh:770 | math._fe_sweep | `read -r f` loop | `find` output of .math_fe_*.awk | caller's | none | A | every line ends in `.awk`: never a lone lead byte before LF |
| math.sh:900 | math._fe_start | `read -r -t T -u` | the awk engine's answer to `pi` | caller's | none | A | numeric ASCII (awk runs under `LC_ALL=C`, math.sh:843) |
| math.sh:1110 | math._fe | `read -r -t T -u` (STRICT only) | awk answer | caller's | none | A | numeric / `ERR` |
| math.sh:1113 | math._fe | `read -r -u`, LF | awk answer | caller's | none | A | numeric / `ERR`; the reply is checked `*[!0-9.eE+-]*` |

### thttpserver (all network reads are pinned)

| Site | Function | Form | Source | Locale at the read | Counts | Class | Why |
|---|---|---|---|---|---|---|---|
| thttpmessage.sh:149 | ths._readLine | `read -r -n 8194 -t T -u` | network | callers: only THttpRequest.ReadFrom (lines 443, 491), pinned(caller thttpmessage.sh:421 `local LC_ALL=C`) | `${#line} > 8192` = bytes (C) | A | pinned by every caller; `-n` and `${#}` are bytes by design |
| thttpmessage.sh:584 | THttpRequest.ReadFrom | `read -r -d '' -n NEED -t T -u` | network body | pinned(f) at 421 | bytes | A | pinned |
| thttpserver.sh:139 | ths._stopPid | `read -r -t 0.01 -u ptmx` | nothing (a delay) | caller's | none | A | value unused |
| thttpserver.sh:662 | ths._line | `read -r -n 1 -d '' -t T -u` | network request line | only caller TNetcatTransport.Accept (line 1050), pinned(caller thttpserver.sh:1020 `local LC_ALL=C`) | `${#acc}` bytes | A | pinned |
| thttpserver.sh:796 | TNetcatTransport._newFifo | `read -r e < mkfifo.err` | mkfifo's message | caller's | none | A | one message; ends in a strerror text, not a lone lead byte; `LC_ALL=C` is exported to the tools at 839/850 |
| thttpserver.sh:906 | TNetcatTransport._closeSlot | `read -r -d '' -n 8192 -t T -u` | network drain, value dropped | pinned(f): `local LC_ALL=C` at 903 | none | A | pinned |
| thttpserver.sh:946 | TNetcatTransport._state | `read -r l \|\| [[ -n ]]`, LF | nc `-vv` stderr file | callers: Accept (1055, pinned at 1020) and Shutdown (1172, caller's) | none | A | nc's own messages ("Listening on", "Connection from IP:PORT"); nc runs under `export LC_ALL=C` (839/850); lines end ASCII |
| thttpserver.sh:1052 | TNetcatTransport.Accept | `read -r -n $((8194-${#acc})) -t T -u` | network | pinned(f): 1020 | bytes | A | pinned |
| thttpserver.sh:1244 | ths._v6short | `IFS=: read -r -a <<<` | IPv6 text, regex-checked to hex | caller's | none | A | `^[0-9A-Fa-f]{1,4}(:...){7}$` guard |
| thttpserver.sh:1406 | TSocatTransport._state | `read -r l \|\| [[ -n ]]`, LF | socat `-d -d` stderr file | same as 946 | none | A | only ` socat[PID] X text` lines are used; socat messages end in a strerror text |

### fv.keyboard, fv.video, fv.serve (terminal, wire)

| Site | Function | Form | Source | Locale at the read | Counts | Class | Why |
|---|---|---|---|---|---|---|---|
| fv.keyboard.sh:188, 952, 974, 993 | _getc, getKeyEvent, _again, pollKeyEvent | `read -t 0 -u` probes | key fd | pinned (see below) | none | A | `-t 0` reads nothing |
| fv.keyboard.sh:189, 191 | fv.keyboard._getc | `read -r -n1 -d '' [-t T] -u FD` | terminal | pinned(caller): every route goes through `_parse` from getKeyEvent (934), pollKeyEvent (984) or decode (1010), each `local LC_ALL=C`; `_again` runs inside them | one byte | A | pinned: bytes by design |
| fv.keyboard.sh:481, 483 | fv.keyboard._paste | `read -r -d '' -n N -t PT`, `-d $'\e' -t PT` | terminal | pinned(caller): via `_csi` <- `_parse` <- the same three entry points | bytes | A | pinned |
| fv.keyboard.sh:538 | fv.keyboard._pspl | `read -r -d '' -n 4096 -t 0.02` | terminal | pinned(caller): `_paste` | bytes | A | pinned |
| fv.keyboard.sh:899 | fv.keyboard._cons | `read -r n < /proc/self/ctty` | /proc | caller's | none | A | a device path `/dev/cons*` |
| fv.video.sh:138 | fv.video.updateSize | `read -r r c x <<< $RESULT` | terminal size reply "R C" | caller's (UTF-8 from the D11 scope) | none | A | digits |
| fv.video.sh:165 | fv.video._drain (its read is in _drain1) | `read -r -n1 -d '' -t 0.05 -u` | terminal, value dropped | pinned(f): `local LC_ALL=C` at 164 (the function is _drain1) | n | A | pinned |
| fv.video.sh:194, 207, 208, 302, 408 | _alive, _ppid, _wdstop, _rkill | `read -r v < /proc/...` | /proc (stat, ppid, winpid) | caller's | none | A | numbers; stat's last field |
| fv.video.sh:249 | fv.video._reader | `read -r -n1 -d '' -u FD` | terminal | pinned(f): `local LC_ALL=C` at 242 | one byte | A | pinned (subshell) |
| fv.video.sh:282 | fv.video._watchdog | `read -r -n1 -d '' -t T -u 0` | watchdog pipe | pinned(f): 275 | one byte | A | pinned |
| fv.video.sh:382 | fv.video._rwait | `read -r -d '' -n 4096 -t 0.02 -u` | the reader's pipe | caller's | only `rc==1 && -z c` (EOF test) | A | the bytes are dropped; used only as a delay and an EOF test; `-d ''` is not hit by bug 1, bug 2 only loses bytes nobody uses |
| fv.serve.sh:301, 1455, 1463 | _take, _drain | `read -r -t 0 -u` probes | wire | caller's | none | A | `-t 0` |
| fv.serve.sh:308 | fv.serve._take (split) | `LC_ALL=C IFS= read -r -t T -d '' -n 4096` | wire | prefix (b) | SLACK rule | A | the R0 fix |
| fv.serve.sh:358 | fv.serve._readb | `read -r [-t T] -n N`, LF | wire | pinned(f): `local LC_ALL=C` at 357 | SLACK rule | A | the R0 fix |

### fv.dlg

| Site | Function | Form | Source | Locale at the read | Counts | Class | Why |
|---|---|---|---|---|---|---|---|
| 404 | fv.dlg._parse | `read -r x y z <<< $kind` | the unit's own option table | caller's | none | A | kcl's own strings (`__FV_DL_OPT`) |
| 535-536 | fv.dlg._fit | `mapfile -t <<< "$1"` (printf form >= 16384) | dialog text | UTF-8 (fv.dlg._call: D11 scope, 2031) | `${#}` / strWidth | A | mapfile is not hit |
| 549-550 | fv.dlg._fit | `read -r -a wd <<< line` | one line of dialog text | UTF-8 | none | A | a single line + the here-string's own LF (R0 `here`) |
| 588-589, 599-600 | fv.dlg._wrap | `mapfile -t`, `mapfile -t -d ' '` | dialog text | UTF-8 | none | A | mapfile is not hit |
| 655 | fv.dlg._wcutIn (ASCII branch) | `read -r -N W` loop, untimed | one token of dialog text on stdin of the function | UTF-8 | W CHARACTERS on purpose (a piece = W characters, cells = chars) | **D** | see section 2 |
| 663 | fv.dlg._wcutIn (cluster branch) | `read -r -N 1024`, untimed | same | UTF-8 | 1024 characters per block, the last cluster carried | **D** | see section 2 |
| 926 | fv.dlg._bufOn | `read -r u < file.u` | `umask` output | caller's | none | A | an octal number |
| 982 | fv.dlg._bufEnd | `read -r -N 65536 -u` loop, untimed | its own temp file (the dialog's output, replayed with printf `%s`) | caller's | none | A | `-N`, untimed: not hit |
| 1705, 1755 | _gPoll, _gSplit | `read -t 0 -u 0` probes | stdin | UTF-8 | none | A | `-t 0` |
| **1709** | fv.dlg._gPoll (line mode: bash >= 5.3 pipe; any bash with a regular-file stdin, then untimed) | `IFS= read -r [-t T] -u 0`, LF | gauge stdin (percentages and prompt text, any language) | UTF-8: fv.dlg._call runs the whole call in the caller's UTF-8 locale or in fv.video._g's. `fv.dlg._gLine` runs inside the loop, in that locale | `${#part} > 4096` (characters) | **C** | bug 2 on a pipe (timed); bug 1 on a regular file on 5.1/5.2 (untimed) |
| **1761** | fv.dlg._gSplit (bash < 5.3 pipe/FIFO/socket) | `read -r -t T -d '' -n 1 -u 0` | gauge stdin | UTF-8 | 1 character (should be 1 byte) | **C (bug 2)** | `-d ''`: bug 1 not hit; timed: bug 2. `-n 1` takes a whole character: a lead byte waits for the rest |
| **1769** | fv.dlg._gSplit | `read -r -t T -d '' -n 4096 -u 0` | gauge stdin | UTF-8 | `-n 4096` = characters; `__fvl_b += ${#l}` | **C (bug 2)** | as 1761 |
| 1945 | fv.dlg._fread | `read -r -d '' -n 4096 -u fd` | user text file | pinned(f): `local LC_ALL=C` at 1943 | bytes | A | pinned |
| 1951 | fv.dlg._fread | `read -r -N K -u fd`, untimed | user text file | pinned(f) | bytes | A | pinned |
| 1966 | fv.dlg._fnul (only called from _fread) | `read -r -d '' -n K -u fd` | user file / pipe | pinned(caller fv.dlg.sh:1943) | bytes | A | pinned |
| 2295 | fv.dlg._call (gauge, no-screen path) | `read -r -N 65536` loop, value dropped | stdin | caller's | none | A | `-N`, untimed, discarded |

Locale of fv.dlg: `fv.dlg._call` (2030-2033) sends a caller that is not UTF-8 through `fv.video._g`, so the gauge code always runs in a
UTF-8 locale; there is no pinned case for it. The gauge's `_gLine` / `_gShow` run inside the read loops, so the fix must be the prefix form.

## 2. B / C / D rows, the failing input, what the user sees, the fix (grouped for R2)

### R2 group 1: tpipe sinks (4 rows)

Rows: tpipe.sh:1422 (each), 1498 (toList), 1531 (first), 1561 (count).
Failing input: the producer prints `a\xc3\nb\nc\n` (a lone lead byte before LF: Latin-1 `é` is `\xe9`, also `\xc3`, `\xe2`...) on bash 5.1/5.2 in a UTF-8 locale.
Probe (Cygwin 5.2.21, LC_ALL=C.UTF-8, real unit):
`TPipe.count -- printf 'a\xc3\nb\nc\n'` gives RESULT=2 (3 expected); `TPipe.each rec -- ...` calls the callback twice, the first record is `a\xc3\nb`;
`TPipe.first` returns `a\xc3\nb`. On Git-bash 5.3.15 the same code gives 3, 3 and `a\xc3`.
User sees: `TGrep`/`TFind`/... counts one record too few for each merged pair; `each` hands a record that holds an LF; `first` returns two lines.
Fix: prefix `LC_ALL=C IFS= read -r -d "$__tpi_d" ...` on each of the four reads. For `each` and `toList` the prefix form is required (the callback and `INST.Add` run in the
same frame; a `local LC_ALL=C` would put them in C). For `first` and `count` no caller code runs in the loop, but `local LC_ALL=C` there would cover `tpipe._open/_close/_ret`;
prefer the prefix everywhere for one rule, unless the bench shows `count` matters (then `local` for `count` only). Cost measured, 20000 records, 5.2.21: 225 ms plain, 365 ms
prefix (about +7 us a record); Git-bash 5.3: 200 vs 328 ms. The bytes the callback gets are the same, no cap changes (`-d` read; no `-n`).
Under a caller's `readonly LC_ALL` the prefix prints `LC_ALL: readonly variable` to stderr on every record but the read still runs (probe, both bashes): R2 should
add one row with a readonly LC_ALL (tfile._linesFast guards it with `case ${LC_ALL@a} in *r*`).
Regression row: a Latin-1 line `x\xe9`/`a\xc3` followed by a line must come back as two records from each/toList/first/count/toArray on a producer `printf`, bytes compared with od.
No timed read here: no bug 2 row.

### R2 group 2: tinifile._load (1 row; tsed and tfile need nothing)

Row: tinifile.sh:443. Failing input: a Latin-1 ini `[main]\nname=Jos\xe9\nrole=admin\n`.
Probe (Cygwin 5.2.21, real unit): `ReadString main role MISSING` gives `MISSING`; `ReadString main name` gives `Jos\xe9\nrole=admin` (one value with an embedded LF). Git-bash 5.3.15: `admin` and `Jos\xe9`.
User sees: a key after any line that ends in a lone lead byte disappears into the previous value (silently); also a stray LF inside a value is written back on the next UpdateFile.
Fix: `local LC_ALL=C` cannot cover the whole function (`TIniFile._fill` follows the loop and does case folding in the caller's locale). Either the prefix form
`LC_ALL=C IFS= read -r ...` (the loop body is pure byte operations: `%$'\r'`, `#$'\xef\xbb\xbf'`, array append; no caller code), or move the loop into a small helper that has `local LC_ALL=C`
and fills the array (no per-line setlocale). No `-n`/`${#}` cap is involved. The BOM pattern and CR strip work the same in C (bytes).
Regression row: load the Latin-1 file above, `ReadString main role` = `admin`, the `name` value has no LF; plus a UTF-8 BOM + a Cyrillic section name still folding case-insensitively.
tsed.sh:653 needs nothing (class A, reason in the table). tfile rows are all A (mapfile, `-d ''`, `-N`, pinned).

### R2 group 3: fv.dlg gauge readers (3 rows)

Rows: fv.dlg.sh:1709 (C), 1761, 1769 (C, bug 2 only).
Failing input (bug 2): the writer sends `XXX\n50\nEuro \xe2\x82` then pauses more than the read timeout (0.01 s per poll, 0.25 s in the BLIND run), then `\xac\n`. The poll's read
ends by timeout inside the euro sign and the bytes after `\xe2` are lost: the prompt shows `Euro ?` or loses the sign (and in `-n 1` the poll's single-byte "found byte" read blocks for the whole character).
Failing input (bug 1, 1709 only): stdin is a regular file (`fvdlg --gauge ... < gauge.txt`, the untimed `file` mode) on 5.1/5.2 with a prompt line ending in a lone lead byte: it merges with the next line.
User sees: a garbled character in the gauge's prompt, or a prompt joined to the next protocol line (`XXX` or the next percentage is swallowed, the bar skips or the block never closes).
Fix: C-locale reads with the prefix form `LC_ALL=C IFS= read -r ...` on the three reads (`fv.dlg._gLine`, `_gShow` run inside the loops and need the UTF-8 locale; the tail of the
function must not move into C), as fv.serve._readb/_take did. The caps then count bytes: `-n 1` is one byte (what the comment at 1761 assumes), `-n 4096` is 4096 bytes, `__fvl_b += ${#l}` counts
characters of the bytes read, which in UTF-8 is at most the byte count (still gates the 256-byte phase; harmless but use the C-pinned length if exactness matters).
The `${#__FV_DL_G[part]} > 4096` partial-line cap (in `_gPoll` and `_gSplit`) is evaluated in the UTF-8 locale over bytes that are not necessarily whole characters: apply fv.serve's rule (SLACK on the
partial line, exact check on the whole line).
Regression rows: bug 2 with a bounded wait loop (as fv.serve 002 `takew`): writer sends `\xe2\x82`, waits until the reader has polled, sends `\xac`; the prompt must hold the euro sign. Bug 1: a regular-file stdin with
a lone lead byte before LF on 5.1/5.2.

### D rows (kept, nothing to fix)

fv.dlg.sh:655 and 663 (`fv.dlg._wcutIn`, `read -N W` and `-N 1024`, untimed). Text: dialog text from a here-string or a printf pipe, delimiter ignored by `-N`.
Counting characters is the purpose: a piece is W characters (cells = characters for printable ASCII on 655) or 1024 characters for the cluster walk; a switch to C would turn them into bytes and break
the cell widths. Neither bug applies: `-N` is not hit by bug 1 (R0), it is untimed (no bug 2). Keep them out of the lint's allowlist reasons as "counts characters on purpose".

### R2 group 4: leftovers

None. Every thttp / fv.keyboard / fv.video / fv.serve site is pinned or has an ASCII source (table above); no thttp caller is unpinned.

## 3. What the plan got wrong or missed

1. tsed.sh:653 is A, not B: the only use is `== "#n"`, and a `#n` line can never end in a lead byte, so a merge cannot change the decision.
2. fv.dlg:1761 and 1769 are `-d ''` reads: bug 1 does not apply; they are "C (bug 2)" only. 1709 has bug 2 on pipes (5.3+ line mode) and bug 1 only in the untimed regular-file path on 5.1/5.2
   (on 5.1/5.2 pipes the split mode is used). So 1709 is C, but each bug lives on a different path.
3. fv.dlg: the gauge's locale is never "maybe C": `fv.dlg._call` guarantees UTF-8 (`fv.video._g` for a non-UTF-8 caller), so the plan's "C if the locale is the caller's" is always true.
4. thttpmessage:149/584 and thttpserver:662/906/1052 are confirmed pinned; every caller checked (ths._readLine is called only from ReadFrom: 443, 491; ths._line only from Accept 1050).
   thttpserver:946/1406 are read from files that nc/socat wrote under `LC_ALL=C` (839/850): confirmed ASCII.
5. The plan's tpipe row is right: 4 sinks B, toArray A. `tpipe.sh:619` (the status pipe) could look like a risk (a line of a function producer in front of the report) but only `\n__TPST PID RC\n` is ever
   written to that fd, so it is A.
6. fv.video:382 (`_rwait`) is an unpinned timed read the plan did not list: A (the bytes are dropped; only an EOF test uses rc and emptiness).
7. Sites the plan's table does not name (all A): fv.dlg 404, 535/588/599 (mapfile), 926, 1705/1755 (probes), fv.keyboard 188/899/952/974/993, fv.video 138/165/194/207/208/302/408, math 770/900/1110/1113,
   tfile 727, thttpserver 139/796/1244, tpipe 573/618/619.
   The plan's per-unit counts (fv.dlg 25, tpipe 21, ...) come from a grep that also counted prose and `property read`; the real calls are 18 rows for fv.dlg (22 lines) and 18 for tpipe.
8. A new edge for R2: a caller with a `readonly LC_ALL` (prefix and `local` both print `LC_ALL: readonly variable`; the prefixed read still runs, the `local` form fails with rc 1).

## 4. Probes (all bounded, no process left)

- `probe_unit.sh` (Cygwin 5.2.21 and Git-bash 5.3.15, LC_ALL=C.UTF-8, real units): TPipe.count 2 vs 3 on 5.2, 3 on 5.3; TPipe.each 2 records vs 3; TPipe.first `a\xc3\nb` vs `a\xc3`; TIniFile role MISSING vs admin.
- `probe_fix.sh`: prefix `LC_ALL=C IFS= read -r -d $'\n'` on `a\xc3\nb\ncaf\xc3\xa9` gives 3 records on 5.2, body still in C.UTF-8 (`${#line}` = 2, 1, 4); cost +7 us a record.
- `probe_ro.sh`: under `readonly LC_ALL` the prefix read prints `LC_ALL: readonly variable`, runs anyway (rc 0); `local LC_ALL=C` returns rc 1.
