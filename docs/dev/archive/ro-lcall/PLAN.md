# kcl under a readonly LC_ALL: the LC_ALL prefixes and unguarded locals (card KCL-RO)

Status: CLOSED 2026-12-14 (kcl 9fa9a19 readonly-LC_ALL pass, 81c9580 thttp option (c); in main).
Started 2026-12-11. Follow-up of the kbool core read audit (kbool
docs/dev/archive/read-audit-core/PLAN.md §6 R2-C, "Hazard list for a follow-up").

## 1. The facts (proved on 5.3.15 + 5.2.21 in the core audit; reused here)

- A plain `LC_ALL=x` over a readonly LC_ALL aborts up to the nearest eval or top level.
- `local LC_ALL=x` fails (rc 1, a message); under `set -e` the shell ends.
- A prefix `LC_ALL=C cmd` prints a message and runs the command; under `set -e` it ENDS
  THE SHELL, even inside `{ ...; } 2>/dev/null`, inside an `if`, before `|| :`. With
  `inherit_errexit`, `$(LC_ALL=C tool)` dies before the tool runs.
- Guard: `[[ ${LC_ALL[@]@a} == *r* ]]` (set -u safe, sees an unset readonly). Never `${LC_ALL@a}`.
- kkore pattern: non-readonly keeps today's prefix / local; readonly: no prefix, no local;
  an external tool gets C through `$(export LC_ALL; exec env LC_ALL=C tool)` or plain
  `env LC_ALL=C tool` (no shell assignment at all).

Probed here (scratchpad kclro/p1.sh, p2.sh; Git-bash 5.3.15 and Cygwin 5.2.21):
- P1 `[ "$a" \< "$b" ]` (the test builtin) compares with strcmp: byte order under a
  readonly en_US.UTF-8 / ru_RU.UTF-8 (`[ B \< a ]` true) where `[[ B < a ]]` collates (false).
  Not in posix mode on bash 5.3 (critic, p_posix2.sh): there the test builtin's `<` / `>`
  collate (5.2 keeps strcmp); the sites turn posix off for the call (`local -; set +o
  posix`, restored on return).
- P2 `printf -v t '%*s' W "$s"`: the field width counts BYTES in every locale (libc's
  `%*s`): under readonly C.UTF-8, `h é llo € \xff` (7 characters, 10 bytes) padded to 40
  gets 30 spaces; `%.3s` keeps 3 bytes. So bytes = W - (${#t} - ${#s}) for any W >= bytes.
- P3 `( )`, `<( )` and `coproc` keep the readonly attribute; an exec'd bash does not (not
  even after `export LC_ALL`: the value crosses, the attribute does not). So the
  `export LC_ALL=C` lines in a process substitution (thttpserver) and a coproc (math)
  fail like any assignment in the readonly shell.

## 2. Decision table

C/POSIX = a readonly `LC_ALL=C` or `POSIX` caller; non-C = a readonly `C.UTF-8`,
`ru_RU.UTF-8`, ... caller (or a readonly empty / unset LC_ALL with a UTF-8 LC_CTYPE).
Today (old code) every row below prints `LC_ALL: readonly variable` (unless under
2>/dev/null) and, under `set -e`, ends the shell. "Non-readonly" = unchanged everywhere.

| # | Site (old line) | What C is for | Readonly C/POSIX after | Readonly non-C after | Choice |
|---|---|---|---|---|---|
| 1 | fv.dlg.sh:1731 `_gPoll` line read | bash's UTF-8 read bugs (bug 1 merge, bug 2 timed loss); `-n` byte counts | read without prefix: in C, as today (no message, no death) | read in the caller's locale: the two bash limits come back (as the old note said; the message was hidden by the loop's `2>/dev/null`, the set -e death was not) | (ii), the fv.serve form `if readonly; then read; else LC_ALL=C read; fi` |
| 2 | fv.dlg.sh:1786, 1794 `_gSplit` byte / slice reads | as 1 (`-n 1`, `-n 4096` bytes) | as 1 | as 1 (`-n` counts characters; the cap's SLACK note) | (ii) as 1 |
| 3 | math.sh:935 `math._fe_awk_id` | the awk's `-W version` text, matched on `mawk*` and a version regex | `$(exec env LC_ALL=C AWK -W version)`: same text, same one fork | the same: awk gets C by env | (i) env (the fork exists; `exec` keeps it one); a test's awk FUNCTION runs as it is |
| 4 | math.sh:843, 869 coproc `export LC_ALL=C` | the decimal point of awk's numbers (gawk honours LC_NUMERIC under POSIXLY_CORRECT: `2,5`) | the coproc execs `env LC_ALL=C AWK ...`: awk in C, same pid (env execs awk) | the same (a comma locale would otherwise answer `2,5`: silent and harmful) | (i) env, no new fork (one exec more, readonly only) |
| 5 | thttpmessage.sh:846 SendContent Date | English day / month names (`%a`, `%b`) | numbers from `%(%w|%m|%d %Y %H:%M:%S)T` mapped to Sun..Sat / Jan..Dec: the same text | the same, English (today: a localized `Пт, 11 дек` = an invalid Date header) | (i) locale-free, no fork |
| 6 | thttpmessage.sh:860 SendContent `local LC_ALL=C` | Content-Length = the body's BYTES | guarded; Content-Length `${#body}` (bytes already) | Content-Length through ths._bytes (printf width, P2) = bytes (today: characters, a truncated response: silent and harmful) | (i); the non-readonly path keeps `${#body}` (+ the one `[[ ]]`) |
| 7 | thttpmessage.sh:266 GetContentLength | the request body's BYTE length | `${#c}` bytes | ths._bytes: bytes | (i) |
| 8 | thttpserver.sh:68 ths._bytes (the access-log byte count) | bytes | `${#1}` (a single-byte locale) | printf width (P2): bytes | (i); moved to thttpmessage.sh (the owner of ths.*) so 6 and 7 share it |
| 9 | thttpmessage.sh:421 ReadFrom `local LC_ALL=C` | `read -n` / `${#}` count bytes: the 8192-byte line cap, the body read of Content-Length bytes | guarded: C, the same parse | guarded, the caller's locale: an ASCII request is parsed the same; caps count characters (lenient); a body with non-ASCII bytes makes `read -n NEED` wait for NEED characters: 408 at the deadline (visible, never a wrong body) | (ii) = today's behaviour without set -e, minus the message (no refusal: see §3) |
| 10 | thttpserver.sh:1020 Accept `local LC_ALL=C` | the request line's 8194-byte read cap | guarded: C | the cap counts characters (lenient); the line's bytes are the same | (ii) |
| 11 | thttpserver.sh:903 _closeSlot drain | `read -n 8192` of bytes that are dropped | guarded | no difference (the value is never used) | (ii) |
| 12 | thttprouter.sh:245 ths._decodeParams | "the exact bytes" of `%XX` decoding | guarded | the same bytes: `%b` of `\xHH` is a byte in any locale; `${s:0:2}` / `[0-9A-Fa-f]` see the same non-hex for a raw multibyte or invalid byte after `%` | (ii) (in effect locale-free) |
| 13 | thttpserver.sh:839, 850 `export LC_ALL=C` in the listener's `<( )` | nc's `-vv` lines are classified by their (English) text | the `<( )` execs `env LC_ALL=C nc ...` (or relays to it): same pid, C | the same (today: the export fails, nc runs in the caller's locale: GNU netcat's translated lines would not classify) | (i) env, readonly only |
| 14 | tutil.sh:294 `_sedOpts` probe | a byte-transparent sed | `command env LC_ALL=C sed -u ...` | the same | (i) env (the fork exists) |
| 15 | tutil.sh:310 `_crStdin`, :622 TUtil.run filter | sed `s/\r$//` on bytes (invalid UTF-8 untouched) | `command env LC_ALL=C sed ...` in the pipeline | the same | (i) env: one exec more, readonly only, no fork more |
| 16 | tarray.sh:174 sort, :305 binarySearch, :340 firstIndexOf, :363 lastIndexOf, :385 min, :404 max (str mode) | BYTE order of `[[ < ]]` (the contract: "Default comparator = BYTE order"; collation a NON-goal) | readonly C / POSIX: `[[ < ]]` is byte order already (str mode kept) | an internal mode `sb`: `[ a \> b ]` / `[ a = b ]` (strcmp, P1) = byte order, the same result as C | (i), no fork; the str path unchanged; `sb` only under readonly non-C |
| 17 | tstringhelper.sh:399 compareTo | ordinal byte compare (owner P5-F1) | `[ \< ]` (strcmp): the same result | the same, bytes | (i) |
| 18 | fv.serve.sh:312; tpipe.sh:1468, 1559, 1607, 1643 (tpipe._rdc); tfile.sh:231 (`case ${LC_ALL[@]@a}` return) | — | already guarded: re-proved (§4) | unchanged | none (lint: GALLOW / exact form) |
| 19 | the fv.video, fv.histlist, fv.keyboard, fv.mouse swaps (and fv.dlg/fv.serve guarded locals) | — | head guards return / branch before any swap: re-proved with set -e (§4) | unchanged | none (lint: GALLOW with the guard named) |

No site needs an owner decision: every readonly C/POSIX row is today's result minus the
message; every readonly non-C row is either correct now (i) or today's behaviour without
the message and the set -e death (ii). The only candidate for a refusal (iii), thttp's
request parse (9), is not "silent": a non-ASCII body ends in a visible 408, and the
response side (5-8) is now correct. A refusal would be a visible change; it stays an
option for the owner (§3).

## 3. The owner's decision (2026-12-11): option (c); implemented, see §5

The options as they were put to the owner:

- thttp under a readonly non-C LC_ALL, request side (9/10): (a) as now: ASCII requests
  work, a non-ASCII body ends in 408 after RequestTimeout; (b) refuse: THttpServer.Serve /
  ReadFrom rc 2 with LastError `LC_ALL is readonly (C.UTF-8): HTTP is parsed in bytes`.
  Example: `readonly LC_ALL=C.UTF-8; ...; curl -d 'имя=Ж' URL` -> (a) 408 after 10 s,
  (b) the server does not start, (c) the body is read whole and answered.
  **Chosen: (c).** (a) stays only as the fallback when no child can run.
- (c), the critic's proposal (prototype: scratchpad critic_kclro/p_c.sh): in the
  readonly non-C branch only, read the body in a child that runs in C:
  `$(exec env LC_ALL=C "$BASH" -c 'IFS= read -r -d "" -n "$1" -t "$2" -u 0 x; ...' _ LEN
  LEFT <&FD)`. Facts: the headers are read by the caller's bash as now and the fd sits
  exactly at the body, so the child reads LEN bytes and the parent still sees what
  follows (p_c.sh: 13 bytes with an invalid lead and \x01, `rest=[TRAILER]`); it costs
  one fork and a bash exec per request with a body, only in that branch (about 50 ms on
  Windows; 589 ms in one run here under a parallel lint load); the ServeOne fork-free
  contract (thttpserver test 008) would need a documented exception for it. Not
  implemented then; the owner chose (c) on 2026-12-11 (§5). The request line and the
  headers (rows 10/11 and ReadFrom's line reads) stay in the caller's locale: lenient
  caps in characters, documented.

## 4. Results (2026-12-11, not committed)

Code (current lines):

- fv.dlg.sh 1732 (_gPoll), 1791 and 1803 (_gSplit): the fv.serve read form (rows 1-2).
- math.sh 847 / 875 (the coprocs: guarded export, then `exec env LC_ALL=C awk` when
  readonly, 867 / 878), 946 math._fe_awk_id (an awk function as is, else
  `$(exec env LC_ALL=C awk -W version)`) (rows 3-4).
- thttpmessage.sh 148 ths._bytes (moved from thttpserver.sh), 290 GetContentLength,
  452 ReadFrom, 877 the Date (day / month tables), 900-902 Content-Length (rows 5-9);
  thttpserver.sh 833 / 847 the listener `<( )` (`env LC_ALL=C nc`), 903 _closeSlot,
  1020 Accept; thttprouter.sh 249 ths._decodeParams (rows 10-13).
- tutil.sh 297 _sedOpts, 315 _crStdin, 632 the run filter: `command env LC_ALL=C sed`
  (rows 14-15).
- tarray.sh 181 / 326 / 362 / 386 / 409 / 429 and TArray._sb, the `sb` arms of the
  merge loop and _cmp3 (row 16); tstringhelper.sh 401-403 compareTo (row 17).

Tests (`*_ReadonlyLocale.sh`, set -e + inherit_errexit in every child): tarray/010 (6),
tstringhelper/068 (7), tutil/006 (5), math/021 (5), fv.dlg/020 (6), thttpserver/011
(15). Fail on old (a HEAD copy, scratchpad kclro/old): every row except the not-readonly
reference fails on Git-bash 5.3.15 and Cygwin 5.2.21 (thttp 011 section 3 on Git-bash;
Cygwin has only OpenBSD nc and no socat, so section 3 SKIPs there, old and new). The old
thttp server never listens (the listener's `export LC_ALL=C`); it also ignores its
`timeout 180` TERM, so the old-code proof ran with `timeout -s KILL 40` in the scratch
copy of the socket helper. The old fv.dlg dies with an empty stderr (the prefix's
message is under the loop's `2>/dev/null`).

Rows 18-19 re-proved: set -e + inherit_errexit variants of fv.mouse 006, fv.keyboard
016, fv.video 027, fv.histlist 005, fv.serve 015 / 001, tpipe 008 and a tfile probe all
pass, except one fv.video row whose not-readonly REFERENCE setup ends in
`fv.video._findloc` (rc 1 when no UTF-8 locale is found), which set -e ends before the
body; the readonly rows pass.

Lint (tests/016): rule G with 24 GALLOW entries (each with its guard named), PINOK 6;
86 read sites, 38 ALLOW, 90 lines with LC_ALL assignments. On the HEAD files G flags 22
functions (every row 1-17 site). Plants: 18 that must fail fail (unguarded local, plain,
prefix in and out of a group, export, `${LC_ALL@a}`, unset, eval, printf -v, +=, a
removed guard, a wrong-indent nested else, an `== *r* &&` guard, a stale GALLOW, a stale
PINOK, a guarded pin not on PINOK, an unpinned read); 4 that must pass pass (guarded
local, env tool, elif, a grouped prefix inside the guarded branch).

Suites (tests.sh -n, split under 5 minutes), Git-bash 5.3.15 / Cygwin 5.2.21, 0 failed:
tarray 110 / 110, tstringhelper 929 / 929, math 206 / 206, tutil 240 / 240, fv.dlg
829 / 827 (014's two line-read rows exist only on 5.3), thttpserver 560 / 560 (the
socket rows SKIP on Cygwin), kcl/tests 536 / 536. ShellCheck (`.github/ci/shellcheck.sh`,
0.11.0): clean.

### Critic fixes (2026-12-11; critic ACCEPT, probes in scratchpad critic_kclro)

- M1, lint false negatives: rule G now also flags `declare` / `typeset LC_ALL` without a
  value (not -p / -f / -F), a prefix after a backtick, `coproc` or `time -p`, an
  arithmetic assignment (`(( LC_ALL = 1 ))`, `++`, `let`), a read into LC_ALL, and, on the
  raw line wherever they are, a default `${LC_ALL:=x}` / `${LC_ALL=x}` and a nameref
  (`local|declare|typeset -n r=LC_ALL`). 84 sample lines (was 55). The critic's 23 plants
  against the new lint: all 22 bad ones flagged (readvar now by G too, not only by the
  read check), the clean control passes; kcl itself: no new flag.
- N1, posix mode: bash 5.3's test builtin collates in posix mode. tarray.sh 185 / 332 /
  370 / 396 / 421 / 443 (after TArray._sb picks sb) and tstringhelper.sh 406 (compareTo's
  readonly branch) run `local -; set +o posix` when `$SHELLOPTS` holds posix; the option is
  back on return. New rows tarray/010 and tstringhelper/068 (en_US.UTF-8, `set -o posix`
  after the load, posix still on after): fail on the pre-fix units on Git-bash 5.3
  (collation order), pass there on Cygwin 5.2 (strcmp), fail on HEAD on both.
- N2: ths._bytes starts at characters + 1 and doubles (thttpmessage.sh 157): the padded
  copy stays under about twice the bytes. p_bytes.sh gives the previous version's numbers
  under readonly C.UTF-8; p_bytes2.sh: bytes = file size (59746) on Git-bash and Cygwin.
- N3: README §7 limit: a readonly TZ is not handled (the `TZ=UTC0` prefix of the Date).
- N4: GetContentLength (thttpmessage.sh 290) is one guarded if / else.
- §3 gains option (c) (the critic's C child for the body); not implemented.

Reruns, Git-bash 5.3.15 / Cygwin 5.2.21, 0 failed (no flake seen): tarray 111 / 111,
tstringhelper 930 / 930, thttpserver 560 / 560, math/021, tutil/006, fv.dlg/020 and
kcl/tests/016 green. ShellCheck guard: clean.

## 5. Option (c) implemented: the request body in a C child (card THTTP-C, 2026-12-11, not committed)

Worktree: scratchpad thc/{kcl,kkore,kklass,ktests}; patch thc/thc_kcl.patch (kcl only).

Premises checked against the code: the body path is one `read -d '' -n NEED` loop, and
in the C path it runs once (a full chunk ends the loop, a short chunk with rc 0 is a NUL
-> 400, rc > 128 -> 408, rc 1 -> gone); there is no other body path: `Transfer-Encoding`
is 501 (no chunked), `Expect: 100-continue` is not handled (README §7 limit), no keep-alive
(one request per connection; a pipelined request exists only for a direct ReadFrom caller).
Nothing false that changes the design.

Change (kcl/thttpserver/thttpmessage.sh): `ths._cbody FD DEADLINE_US LEN` (after
`ths._bytes`) and in `THttpRequest.ReadFrom`, before the body loop, a block that runs only
when `__ths_len > 0` and `[[ ${LC_ALL[@]@a} == *r* ]]`. ths._cbody returns 1 at once for a
single-byte locale (the probe é is 2 bytes: C / POSIX keep today's loop) and when `$BASH`
is unset or not executable. Otherwise `$(exec env -u BASH_ENV LC_ALL=C "$BASH" -c SCRIPT _ LEN
DEADLINE <&FD 2>/dev/null)`: one fork, two execs. The child gets the ABSOLUTE deadline and
measures the rest itself (the fork + exec time counts), reads `-d '' -n LEN -t REST -u 0`,
and prints ONE tag: `B<body>.` (the `.` sentinel keeps trailing LFs through the command
substitution), `T` deadline / timeout, `E` EOF or read error, `N` a NUL (rc 0 and a short
chunk: the C path's own test); exit status 0 whenever a tag was printed. Parent: B -> body
(the sentinel and tag stripped), T -> 408, E -> gone, N -> 400, no tag (no child ran: bad
`$BASH`, no env on PATH, an env without -u, a non-bash `$BASH`) -> rc 1: the old loop runs in
the caller's locale = option (a), no message. Non-readonly and readonly C / POSIX: the code
path is today's, the only addition is the one `[[ ]]` guard test when `Content-Length` > 0.
`-u BASH_ENV`: a bash -c child would otherwise source the caller's BASH_ENV into the protocol.
The request line and the headers stay lenient (characters), documented.

Contract 008: row (e) counts distinct subshell pids a DEBUG trap sees during one ServeOne
of the replay POST (xyz): non-readonly C.UTF-8 caller 0, readonly C 0, readonly C.UTF-8 1.

Tests: 011 gains 2b (a reference + readonly C.UTF-8 + ru_RU.UTF-8, 13 body shapes, the 413
cap, the 408 deadline, a pipelined second request, a FIFO) and 4 fallback rows (unset BASH,
BASH=/nonexistent/bash, BASH=/bin/true, PATH=/nonexistent), a socket row (POST имя=Ж ->
200, X-Len 9, access log 9); section 2's C.UTF-8 want is now the whole body. 011: 15 -> 24,
008: 148 -> 149. On HEAD (thttpmessage.sh from HEAD, the new tests): section 2 C.UTF-8
(gone), both 2b readonly rows, the socket POST (408) and the access-log row fail.
tests/016: one ALLOW entry (ths._cbody's quoted read) and the ReadFrom PINOK reason text.
Bash 5.1 hazard test 002 caught `<&"$1"` (quoted redirect target): written `<&$1`.

Results: thttpserver 570 / 570 on Git-bash 5.3 (the socket rows run), 570 / 570 on Cygwin
5.2.21 (the socket rows SKIP: OpenBSD nc, no socat); kcl/tests 001, 002, 016 100 / 100 both.
ShellCheck guard lists (0.11.0, the changed files): clean. Cost: about 86 ms per request
with a body on this Windows box (both runtimes; 4 ms in C).
