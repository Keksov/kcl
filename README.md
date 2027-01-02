# kcl — Free Pascal RTL/FCL classes, ported to bash

> Part of [kbool](https://github.com/Keksov/kbool): installation, quick start and the other components are there.

kcl is a set of bash ports of Free Pascal RTL/FCL units, built on the
[kklass](https://github.com/Keksov/kklass/tree/main) OOP framework and the [kkore](https://github.com/Keksov/kkore/tree/main) helpers. Every
file is a kbool **unit** (section 1.10): 50 units in 47 folders — each folder
`kcl/<unit>/` holds `<unit>.sh`, except the thttpserver package, whose folder
holds four (`thttpmessage`, `thttprouter`, `thttpserver`, `thttpapplication`).
Each folder has its own test suite (`kcl/<unit>/tests/tests.sh`); development
notes (plans, phase logs, test-coverage notes) live under [`docs/dev/`](docs/dev/).

```bash
source /path/to/kbool/kbool.sh     # once per script (see the kbool README)
kk.uses tlist                      # a unit by NAME; it loads kklass itself
TList.new L
L.Add alpha
L.Get 0; printf '%s\n' "$RESULT"   # -> alpha
L.delete
```

`source kcl/tlist/tlist.sh` works too: the unit's header loads `kbool.sh` when
it is not loaded yet, and a unit is loaded once however it is reached. The
header shapes, the loader and the search path are described in the
[kbool reference](https://github.com/Keksov/kbool/blob/main/docs/reference.md#units),
the configuration in its
[Configuration](https://github.com/Keksov/kbool/blob/main/docs/reference.md#configuration)
section, and the loader's internals in the [kkore reference](https://github.com/Keksov/kkore/blob/main/README.md).

---

## 1. The kcl contract

This section is the contract every unit is held to. It is **normative, not
descriptive**: it replaced the three different error conventions and five
different boolean conventions the units had grown. **Every implemented unit
meets it**, bar a handful of deviations that are meant to stay: each one is
named in the table in section 2 and spelled out in that unit's own README.

### 1.1 Returning a value

A member returns through **`RESULT`**, never through stdout:

```bash
L.Get 3            # direct call: prints NOTHING, sets RESULT
use "$RESULT"
v="$(L.Get 3)"     # inside $( ): prints the value exactly once
```

`$( )` forks a subshell — 1–16 ms on a large shell against 0.2–0.7 ms for the
direct call — and any mutation the member makes is lost with the subshell. Use
the direct form in hot paths and reach for `$( )` only when a subshell is what
you actually want.

Values are **data**: they round-trip verbatim, including values that look like
`echo` options (`-e`, `-n`, `-neE`), embedded newlines and backslashes. Emit
them with `printf '%s'`, never `echo`.

Static (class) methods that mutate static properties leave their value in
`REPLY` as well, because `$(Class.m)` would run them in a subshell and throw the
mutation away: call them as `Class.m >/dev/null` and read `$REPLY`.

**A static unit reaches this contract through `static proc`, not `static
func`.** kklass's *thin* static dispatcher — the one a class without static
variables receives — re-prints `kk._return`'s value **unconditionally**, i.e.
on a direct call too, so a `static func` echoes on every call. The pattern the
static units use (tpath, tfile, tdirectory; `tregex` records the same
measurement) is a `static proc` plus a two-line unit-local helper that is
`kk._return`'s contract without the dispatcher's printf:

```bash
unit._ret() {                       # $1 = value, $2 = exit status (default 0)
    RESULT="$1"
    if (( BASH_SUBSHELL > 0 )); then printf '%s' "$1"; fi
    return "${2:-0}"
}
```

An instance `func` needs none of this — `kk._return` is already correct there.
(Since kklass round 7 a `static func` answers by the same rule as an instance
func — `RESULT` as its body leaves it on rc 0, the caller's `RESULT` on a
failure — but it still prints on every call, so the advice stands.)

### 1.2 Errors

* **rc 1** and **`RESULT=""`** — nothing is printed on stdout or stderr.
* A diagnostic goes to stderr **only** under `VERBOSE_KKLASS=debug`.
* rc 2 is reserved for a malformed *call* (a bad output-array name, a name that
  is not an identifier), as opposed to a value the caller may legitimately try.

The caller decides whether a miss is an error; the unit never exits, never
prints, and never leaves partial state behind.

The diagnostic goes through the shared helper in
[`kkore/klib.sh`](https://github.com/Keksov/kkore/blob/main/klib.sh), so the switch is spelled one way and the
message is data:

```bash
kk.debug "Error: TList.Get: index out of bounds"   # stderr only under the switch
```

`kk.debug` **always returns 0**. The hand-written `[[ "${VERBOSE_KKLASS:-}" ==
"debug" ]] && echo … >&2` it replaces returns 1 with the switch off, which
silently becomes the member's own exit status when it is the last statement of
a function (section 1.4).

`VERBOSE_KKLASS` has **three levels** — `quiet`, unset (the default) and
`debug` — because a unit has two things to say. An **error** is `kk.debug`:
the call did not work (rc 1 + `RESULT=""`, or rc 2 for a malformed call), and
the reason is printed only under `debug`. A **warning** is `kk.warn`: the call
*worked* — rc and `RESULT` are exactly what the contract promises — but it very
likely did not do what the caller meant, and neither the rc nor the value can
say so, so the line is printed **always except under `quiet`** and changes
nothing else. A unit that warns documents the exact line and the **per-call**
way to silence it (tpipe's subshell warning: the `-s` flag, or
`KK_SUBSHELL_OK=1`).

```bash
kk.warn "Warning: TPipe.toArray: the array A is filled inside a subshell …"
VERBOSE_KKLASS=quiet   # the corpus-wide off switch for every warning
```

### 1.3 Boolean answers

A predicate answers with its **exit status**, not with a printed word and not
with `RESULT`:

```bash
if D.ContainsKey "$k"; then ... fi
h.Contains x || h.Add x
```

Under `set -e` a plain `Obj.Pred` with a false answer aborts the script, so a
boolean member is always called from an `if`, a `&&`/`||`, or a `!` — that is
bash's rule for every command, and it is the price of rc-based booleans.

### 1.4 `set -e` and `set -u`

Every unit is sourceable and usable from a script that runs `set -eu`:

* the unit header (section 1.10) is `set -eu` safe: a first load runs the
  unit, every later `source` or `kk.uses` returns 0 without running it;
* indirect reads of optional metadata use `${!var:-}`;
* optional positional parameters use `${2:-}`;
* a bare arithmetic statement ends with `|| :` — **any** `(( … ))` used as a
  statement returns 1 when the expression evaluates to 0, which aborts the
  caller: `(( i -= 1 ))` on the last step, `(( x++ ))` when `x` was 0,
  `(( n = 0 ))` always. Inside `if`/`while`/`for` the status is the point and
  no `|| :` belongs there;
* a conditional action is `if (( c )); then a; fi`, not `(( c )) && a` — the
  `&&` form returns 1 whenever the condition is false;
* no member ends on a trailing `cmd && cmd` list whose last command may be false.

Every unit suite carries a `NNN_Contract.sh` that loads the unit and exercises
its main path under `set -eu`.

### 1.5 Numeric arguments

Any index, count or number that comes from the caller goes through the shared
guard in [`kkore/klib.sh`](https://github.com/Keksov/kkore/blob/main/klib.sh) **before** it reaches `(( ))`,
`${!x}` or an external tool:

```bash
kk.isInt "$1" || return 1          # normalised value in $__KK_INT
kk.isInt "$1" idx || return 1      # ... and in $idx
kk.isNum "$2" || return 1          # floats: value in $__KK_NUM
```

* `kk.isInt` accepts an optional sign and decimal digits only, strips a leading
  `+` and leading zeros (`08` → `8`, the `10#` problem behind `encodeDate 2011
  08 09`), and rejects anything outside int64, which `(( ))` would wrap
  silently.
* `kk.isNum` additionally accepts a fraction and an exponent (`.5`, `-2.5E-10`)
  and leaves the digits verbatim for the float engine. `inf`/`nan` are *not*
  numbers here; the math unit normalises those tokens itself.
* Both are silent on every path, fork-free, and never expand or evaluate their
  argument. rc 1 = rejected value, rc 2 = malformed output-variable name.
* `OUTVAR` must be a plain identifier outside the reserved `__kk_`/`__KK_` space.
  bash scopes locals *dynamically*, so an `OUTVAR` that collides with one of the
  guard's own locals would write that local and still report success; the guards'
  locals therefore all carry the `__kk_` prefix and that prefix is refused (rc 2).

This is not a style rule. Without the guard `L.Get 'x[$(touch pwn)]'` *executes*
the command substitution inside the arithmetic evaluation, and `L.Get abc`
silently resolves to element 0.

### 1.6 Locale

kcl assumes a **UTF-8** locale: `${#s}` counts characters, `${s,,}` does not
corrupt multi-byte text, `.` in an ERE matches one character. The test runners
pin `LC_ALL=C.UTF-8` (in `ktests/ktest.sh`), and each unit self-heals a bare
environment at load time:

```bash
# Character semantics are part of this unit's contract; an empty environment
# means the C locale, where ${#s} counts bytes and ${s,,} corrupts UTF-8.
if [[ -z "${LC_ALL:-}${LC_CTYPE:-}${LANG:-}" ]]; then
    export LC_CTYPE=C.UTF-8
fi
```

A unit that deliberately needs byte semantics (a lexer, a byte-exact file
reader) pins `LC_ALL=C` **locally**, around the smallest possible region.

**A caller's `LC_ALL` may be readonly** (`readonly LC_ALL=C.UTF-8`). Bash then
refuses every change of it:
- a plain `LC_ALL=x` aborts up to the nearest `eval` or the top level;
- `local LC_ALL=C` fails with `readonly variable`;
- a prefix `LC_ALL=C cmd` prints `readonly variable`, still runs the
  command, and under `set -e` **ends the shell**. That holds inside
  `{ …; } 2>/dev/null` (the death is only silent there), inside an `if`, and
  before `|| :`. With `inherit_errexit`, `$(LC_ALL=C tool)` ends before the
  tool runs.

`( )`, `<( )` and `coproc` keep the attribute, so an `export LC_ALL=C` there
fails too. An exec'd bash does not keep it. So a unit makes no LC_ALL
assignment under a readonly `LC_ALL`, and every pin or prefix sits in the
non-readonly branch of the guard `[[ ${LC_ALL[@]@a} == *r* ]]`. The guard is
`set -u` safe and also sees a readonly `LC_ALL` that is unset. Never write
`${LC_ALL@a}`: it exits a `set -u` shell when `LC_ALL` is unset. The forms:

```bash
[[ ${LC_ALL[@]@a} == *r* ]] || local LC_ALL=C      # bytes, or the locale as it is
if [[ ${LC_ALL[@]@a} != *r* ]]; then
    x=$(LC_ALL=C tool ...)                         # today's prefix
else
    x=$(exec env LC_ALL=C tool ...)                # no shell assignment; no fork more
fi
```

In the readonly branch, an external tool gets C through `env LC_ALL=C tool`,
or `$(export LC_ALL; exec tool)` gets the readonly value. Bash's own byte
work needs a locale-free form there:
- the test builtin `[ "$a" \< "$b" ]` compares with strcmp in every locale
  outside posix mode — bash 5.3's posix mode makes it collate, so the call
  turns posix off for itself with `local -; set +o posix` (tarray,
  `string.compareTo`);
- printf's field width counts bytes in every locale (`ths._bytes`);
- a byte read of a stream needs a child that runs in C:
  `$(exec env LC_ALL=C "$BASH" -c '… read -n N -u 0 …' _ N <&FD)` reads exactly
  N bytes of the caller's fd (one fork, two execs; thttpserver's request body,
  only when the caller's `LC_ALL` is readonly and multibyte);
- otherwise the unit runs in the caller's locale, and its README says what
  differs.

A readonly C or POSIX caller gets exactly the result of an `LC_ALL=C` caller.
`tests/016_ReadLocale.sh` rule G checks every LC_ALL assignment
(`docs/dev/archive/ro-lcall/PLAN.md`).

**A `read` of arbitrary text runs in the C locale.** In a UTF-8 locale, bash's
`read` has two bugs (the read audit, `docs/dev/archive/read-audit/PLAN.md`):

1. Every bash 5.1 / 5.2 takes a lone UTF-8 lead byte and the delimiter after
   it as one character, so the line runs on into the next. A Latin-1 `é`
   (`\xe9`) is such a byte. This hits `read` with an LF or another printable
   delimiter, timed or not. It does not hit:
   - `-d ''`;
   - `-N`;
   - a read that ends at EOF right after the lead byte (no delimiter follows);
   - IFS word splits;
   - `mapfile` with any delimiter.

   The **last line is hit too** when its delimiter follows the lead byte (the
   kbool core read audit, `docs/dev/archive/read-audit-core/PLAN.md` §1.3): the read
   returns 1, so a plain `while read` loop drops that line, and the LF stays in
   the value when IFS holds no LF. That covers every here-string and
   `< <(printf '%s\n' …)`, e.g. `IFS=: read -r a b <<< "1:Jos"$'\xe9'` gives
   `b=Jos\xe9` plus an LF on 5.1 / 5.2.
2. On every bash, a timed `read` that times out inside a multibyte character
   loses the bytes after its first.

The fix for both is an `LC_ALL=C` prefix on the `read`, or a
`local LC_ALL=C` in a function that runs no caller code. The bytes delivered
are the same as before, but `-n` / `-N` then count bytes. A line cap meant
in characters keeps a slack of 2 on a partial line and makes an exact check
on the whole line (`fv.serve._take`). Where a callback runs inside the read
loop, use the prefix, so the callback keeps the caller's locale. Use
`mapfile` where it fits; it needs neither.

`tests/016_ReadLocale.sh` checks every `read` in the unit files. A read
passes when one of these holds:
- it has the prefix;
- its function pins `local LC_ALL=C`. A pin behind the readonly guard
  counts only when the function is on the test's `PINOK` list, with the
  reason the read is fine in a readonly caller's locale;
- it is untimed and reads with `-d ''` or `-N`;
- it is a `-t 0` probe;
- its function is on the test's `ALLOW` list, with the reason (an ASCII
  source, a caller that pins C, a value never used).

Its rule G flags every LC_ALL assignment (a local, a plain or `+=` one, a
prefix — after a backtick, `coproc` and `time -p` too —, `export` /
`declare` / `readonly` with a value, `declare` / `typeset` without one,
`unset`, `printf -v`, an arithmetic one, a read into it) unless it is the
only one in the non-readonly branch of an exact guard form; an `eval`
string that assigns it, a `${LC_ALL:=x}` default and a nameref to it are
flagged wherever they are. The forms are `[[ ${LC_ALL[@]@a} == *r* ]] || …`,
`if [[ ${LC_ALL[@]@a} != *r* ]]; then …`, and the `else` / `elif` of
`if [[ ${LC_ALL[@]@a} == *r* ]]; then` at the same indentation. A function
guarded in another way is on its `GALLOW` list, with the reason.

### 1.7 Output arrays

A member that returns a sequence takes the **name** of a caller array and writes
into it by nameref, returning the element count in `RESULT`:

```bash
declare -a parts
str.split "$s" ',' parts       # RESULT = number of parts
```

The name is validated **before** the nameref is bound: it must be a plain
identifier, and it must not be one of the framework's reserved names — `this`,
`__inst__`, `__class__`, `RESULT`, `REPLY`, `IFS`, `state`, anything starting
with `__kk_`/`__KK_`, or the receiving instance's own `<inst>_data` /
`<inst>_class` / `<inst>_items`. A bad name is rc 2, and nothing is written.

`state` is on that list because kklass binds it as a nameref onto
`${inst}_data` in **every** member frame, so an output array called `state`
could never reach the caller from inside an instance member.

That rule is the shared helper in [`kkore/klib.sh`](https://github.com/Keksov/kkore/blob/main/klib.sh); a unit
passes its own local-variable prefixes, because bash scopes locals
**dynamically** and an output name equal to one of them would bind the caller's
array to the unit's own scratch:

```bash
kk._outName "$1" __tqs_ || { kk._return ""; return 2; }
```

A unit with more per-instance arrays than the three above (`tqueuestack`'s
`_qhead`/`_nhook`, `tinifile`'s twelve), or with extra reserved names of its own
(`tregex`'s `RESULT_INDEX`…, `tinifile`'s `state`), checks those itself and
delegates the rest. `local -n out="$1"` on an unchecked name prints a bash
diagnostic and carries on with rc 0 — that is what this exists to prevent.

### 1.8 No forks in hot paths

A fork copies the whole shell: 1–16 ms once a few hundred objects exist, against
0.2–0.7 ms for a direct call. Inside a member there is therefore no `$( )`, no
pipe, and no external command on a path that runs per element — `${var//…}`,
`${var%%…}`, `printf -v`, `read -r`, `[[ ]]` and `(( ))` cover almost everything.
`printf '%(%s)T'` replaces `date`, and a nameref replaces `eval`. External tools
are for what bash genuinely cannot do (`stat`, `realpath`, the awk float
engine), and then once per call, not once per element.

### 1.9 Lifecycle

An instance is `<inst>_data` + `<inst>_class` + the `<inst>.<member>()` wrappers;
`obj.delete` frees exactly those. **Any extra per-instance array a unit creates
itself** (`${inst}_items`, `${inst}_names`, …) is the unit's own responsibility
and must be released in its destructor — otherwise the storage leaks and a new
instance that reuses the name starts out pre-filled.

Temporary files are removed on the path that created them and, for anything that
outlives a call, by an `EXIT` trap.

### 1.10 Every unit is a kbool unit

A kcl unit file is a kbool unit (the header shapes:
[kbool reference](https://github.com/Keksov/kbool/blob/main/docs/reference.md#units);
the loader's rules: [kkore/README.md](https://github.com/Keksov/kkore/blob/main/README.md)). Its shape, checked
for every unit by `kcl/tests` (section 3):

1. **Header.** Line 1 `#!/usr/bin/env bash`; lines 2–3 exactly the in-tree
   header, with the file stem as the unit name:

   ```bash
   #!/usr/bin/env bash
   [[ ${__KK_UNITS[@]@a} == A* ]] || source "${BASH_SOURCE%tlist.sh}../../kbool.sh" || return
   kk.unit tlist || return $__kk_unit_rc
   ```

   then the unit's own comment block. `../../kbool.sh` is the unit's ONLY
   relative path. A unit is loaded once per shell, by a direct `source`, by
   `kk.uses` or as a dependency.
2. **No guard of its own.** The header is the guard: no `_X_SOURCED` variable.
3. **Dependencies through `kk.uses`, by name.** The kklass module the unit
   needs — `kk.uses kklass_pascal || return` (or `kklass`, `kklass_decl`) —
   and every other kcl unit by NAME, one `kk.uses NAME || return` line each,
   where the code needs it (`kk.uses tpath || return`). Never a path, never a
   kkore unit (`kbool.sh` always loads `klib`, `kerr`, `kvar`, `kcfg`).
   `kk.uses --optional X || fallback` only for a dependency the unit handles
   itself (and the row flag `optional` in `kcl/tests`). A name the unit uses —
   another unit's class, namespace or function — must come through its
   `kk.uses` closure.
4. **Helper namespaces are declared.** A file-scope function `X.name` whose X
   is neither a class of the unit nor the unit's name (`TDict.*`, `ths.*`,
   `tca.*`) needs `kk.namespace X || return` on the code line right after the
   `kk.uses` lines, with a short comment saying so; then no class or
   instance may take X. A namespace shared by a package (thttpserver's `ths`)
   is declared in every file of the package that defines `ths.*`; only files of
   one folder may share one. Lowercase helpers named like the unit (`tpipe.*`,
   `tawk.*`) are declared by the header.
5. **No folder variable, no fork.** No `X_DIR=$(cd "$(dirname …)" && pwd)`.
   While the unit loads, its folder is `KK_UNIT_DIR`; code that needs the folder
   at run time keeps a fork-free copy taken before the first `kk.uses`
   (`MATH_DIR=$KK_UNIT_DIR`; row flag `rundir`).
6. **No file-scope `local` / `declare` without `-g`.** A unit loaded by
   `kk.uses` runs inside a function: they would become the loader's locals
   (the unit lint rejects them).
7. **`readonly` once per process.** A unit that assigns readonly globals
   wraps the assignments AND the `readonly` statement, keyed on one of its own
   names, so `kk.unit --forget U` + a re-source (the development hatch) does not
   fail with `readonly variable` — which under `set -e` exits the caller:

   ```bash
   if [[ -z ${__TPATH_BS+x} || ${__TPATH_BS@a} != *r* ]]; then
       __TPATH_BS='\'
       ...
       readonly __TPATH_BS ...
   fi
   ```

   (`${X@a}` of an unset name aborts under `set -u`, hence `${X+x}` first.)
   Mutable process state that must survive such a reload — a running
   co-process's pid and fds (math), a registry other units extend at their
   load (tutil's `TUTIL_OUT_PREFIXES`) — is set once per process too:
   `if [[ -z ${X+x} ]]; then … fi` (row flags `readonly`, `state`).
8. **Tests may keep plain `source`.** A unit suite sources its unit by path
   (`source "$TLIST_DIR/tlist.sh"`); that loads kbool and registers the
   unit like any other load.
9. **Imageable: what can differ between starts goes into a settings hook.**
   A script may load units with `kk.image` (kkore README, "load images"): a
   later start sources a saved image of the load and runs only the units'
   settings hooks again. So every load-time statement whose result can differ
   between two starts with the same files lives in ONE file-scope function
   that the unit passes to `kk.settings FN VAR...`, listing the variables it
   sets: a public default a caller may preset (`: "${FV_X:=1}"`), an append
   to another unit's registry (that unit's variable is listed too, and its
   owner is loaded by `kk.uses` before this `kk.settings` line), the locale
   (`kk.localeDefault` — then `LC_CTYPE` is listed), a `PATH` probe, a pid
   or descriptor, the clock, a random value, a terminal test, a `/proc` read.
   The hook ends with `return 0` (or an assignment), sets globals with
   `declare -g`, may run any number of times, and loads no unit. Internal
   `__` self-defaults stay at file scope. Nothing outside the hook writes or
   reads a variable some hook lists. `kcl/tests/001_UnitFiles` checks this
   for every unit file and the kklass units (the hook lint,
   `kcl/tests/hook_lint.sh`, rules R1–R7: no such statement outside a hook,
   no write of another unit's listed variable, no read of a listed variable
   outside the hooks, the hook's last line, `LC_CTYPE` listed with
   `kk.localeDefault`, the registry owner loaded first, and no unit file
   exempt); the image tests in `kcl/tests` (008–015) load every unit through
   an image under a changed environment and compare the state with a normal
   load. A unit that keeps pid state outside its hooks, or prints a function
   text the image cannot keep (see the kkore README's limits), simply gets no
   image: `kk.image` then loads it normally.

---

## 2. Units

Fifty units in forty-seven folders are implemented — one row per folder
below; the thttpserver row is a package of four units — and `fpjson` is
planned. **Kind** is how the unit is called: a *static* unit has one class
whose members are called on the class (`tpath.getFileName x`), an *instance*
unit is constructed (`TList.new L`) and freed (`L.delete`). **Contract** says
how the unit meets section 1: "§1 in full" means 1.1–1.9 with no exception;
"§1; deviations: …" names every deviation — from section 1 or from the ported
class — that is meant to stay; a "known limitation" is a gap that is
documented, not designed. Every unit meets 1.10 (checked by `kcl/tests`).

The sixteen `fv.*` units make one text user interface after Free Vision. Start from
[the fv overview](docs/fv.md): which unit or command fits a task, how the units stack,
and the rules they share.

| Unit | Ported class(es) | Kind | Contract |
|---|---|---|---|
| [dateutils](dateutils/README.md) | `DateUtils` (185 members) | static | §1; deviations, all FPC-checked: `TryISOStrToDateTime` rejects `2011` / `20110326` / `T19:25` because FPC splits ISO strings **by position** (`dateutil.inc:2849`); `tryISO8601ToDate` still accepts a date-only string, which FPC rejects; a boolean member reports a non-numeric argument as rc 1 + `RESULT=''`, not as `false` |
| [fv.app](fv.app/README.md) | FV `App` (`app.inc`): `TBackground`, `TDesktop` (`cmNext` / `cmPrev`, `Tile` / `Cascade` with FV's tiling maths), `TProgram` / `TApplication` (`Init` / `Done`, `Run`, `GetEvent` with the resize handled at once and `Idle`, `PutEvent`, Alt+1…9, `cmQuit`, `cmTile` / `cmCascade` / `cmResizeApp`), the app palette (`fv.app.setAppPalette`, `setAppPalettes` for several entries in one call); headless mode `FV_APP_HEADLESS=1` (tests, the bench); a runnable demo `examples/demo.sh` (live, or `--headless`); the views layer of the `fv.*` text UI | instance | §1; deviations: kklass classes with FV field names, other instances' fields under the kklass friend contract, friend entries into fv.views (event hooks, elision tables); the globals `FV_APP` `FV_DESKTOP` `FV_STATUSLINE` `FV_MENUBAR`; one application at a time (a second one: rc 1, one `Error:` line); `Run` refuses in a subshell (rc 2). From FV: the menu bar only on request (an `InitMenuBar` override or `fv.menus.menuBar`; without one the desktop takes row 0; FV always makes an empty bar); `Run` is a procedure (the end of input shows as `__FV_VW_EOF=1`); `Init` draws nothing (the first paint is `Run`'s); no `Alt+F12`, `ExecuteDialog`, `InsertWindow`, `ValidView`, `CanMoveFocus`, `DosShell`, `SetScreenMode` |
| [fv.bookmarks](fv.bookmarks/README.md) | a list of bookmarks with submenus and separators, the file it is kept in, the menu that shows it and the boxes that add to it and change it: `TBookmarks` with `Execute OWNER X Y [VALUE TITLE]` (levels, pages, letters), `Load`, `Save [force]`, `Add`, `Insert`, `Change`, `Remove`, `Move`, `List`; a value is any text, never run or expanded; two sessions, failed writes, links, unknown lines and comments are taken care of; on fv.menus, fv.dialogs and tlinefile | instance | §1; deviations: forks only when the file is written; `Load` of a file that is not there is rc 1 (`reason` = `missing`); friend uses of fv.views, fv.menus, fv.dialogs and fv.video |
| [fv.dialogs](fv.dialogs/README.md) | FV `Dialogs` (`dialogs.inc`; a showcase `examples/widgets.sh`, live or `--headless`): `TDialog` (Esc / Ctrl+F4 → `cmCancel`, Enter → the default button, `cmOK cmCancel cmYes cmNo` end the modal state, FPC's `CalcBounds`), `TButton` (default grab / release, hot keys, Space / Enter, press tracking, `bfBroadcast` / `bfGrabFocus` / `bfLeftJust`), `TStaticText` (FV_UNICODE's wrap, `^C` / `^B`), `TParamText` (`printf -v`), `TLabel`, `TCluster` / `TCheckBoxes` / `TRadioButtons` (FV's columns, keys, mouse, `EnableMask`, `Id`); `TInputLine` (clusters, FV's keys, selection, password mode, the clipboard, bracketed paste) and `TListBox`; `THistory` / `THistoryViewer` / `THistoryWindow` (the input history over [fv.histlist](fv.histlist/README.md): Down or a click opens FV's history window, `cmRecordHistory`, a password line never recorded); `fv.dialogs.getData` / `setData` / `dataSize` over the `GetData` / `SetData` / `DataSize` virtuals; the setters and FV's `NewButton` / `NewLabel`; hot keys with any keyboard layout through fv.views' hot-key map; the widgets layer of the `fv.*` text UI | instance | §1; deviations: as fv.views (kklass classes with FV field names, the friend contract); FV's `var Rec` is an array name and an index; the widgets redraw only a changed picture; README "Deviations from FV" |
| [fv.dlg](fv.dlg/README.md) | whiptail- and dialog-compatible one-shot dialogs on FV's classes (the command `bin/fvdlg` starts from a load image): `fv.dlg.main ARG…` (the command's face: the answer on stderr, `--stdout`, `--output-fd N`, stderr / stdout buffered while the UI runs when they are the terminal) and `fv.dlg.run ARG…` (the bash face: `RESULT`, `FV_DLG_TAGS`, `FV_DLG_CMD`), sessions `fv.dlg.begin` / `fv.dlg.end` (one screen for several dialogs) and the host-application mode (inside a running fv application: its desktop); `--msgbox`, `--yesno`, `--infobox` (drawn once, no loop), `--inputbox`, `--passwordbox`, `--gauge` (stdin protocol), `--textbox` (text files up to 1 MiB, binary refused), `--menu`, `--checklist`, `--radiolist` (whiptail's quoted answer, `--separate-output`, dialog's `--single-quoted`, `--fv-output`); sizes 0 / -1 / clamped with each widget's minimum, resize, scrolling text; both tools' flag spellings, exit codes 0 / 1 / 255 (readonly `FV_DLG_OK` / `_CANCEL` / `_ESC`), `NO_COLOR`, the fv extras `--fv-palette` / `--fv-mouse` / `--fv-echo` / `--fv-headless` / `--fv-times`; on top of the `fv.*` text UI | functions | §1; deviations: classes `TDlgApp` / `TDlgTitle` / `TDlgList` / `TDlgText` built at load, their bodies in fv.views' elision table; friend uses of fv.views, fv.app, fv.video, fv.mouse (README "Contract and deviations"); the command's face returns its status; unknown options 255 (whiptail: 1), extra or in-between positionals refused, INIT selected; README "What differs from whiptail / dialog" |
| [fv.drivers](fv.drivers/README.md) | FV `Drivers` in spirit (`TEvent`, `GetMouseEvent`'s double/triple clicks) + `TProgram.GetEvent` / `PutEvent`: keys, mouse, resize and idle as one event in `FV_EV_*` (FV names as values, commands by name: `cmResizeApp`); idle timeout `FV_IDLE_TIMEOUT` (0.05 s), `FV_DOUBLE_DELAY` (0.44 s); `evMouseAuto` while a button is held (`FV_REPEAT_DELAY` 0.44 s, then one per idle timeout), a bracketed paste as one `evCommand cmPasteText`, the base-layout key `FV_EV_BASE`; the terminal layer of the `fv.*` text UI | functions | §1; deviations: plain functions; the answer is the `FV_EV_*` globals (`RESULT` = `FV_EV_WHAT`); `getEvent` never prints, also under `$( )`; its rc 1 is end of input (`evNothing` is rc 0); a bad `FV_IDLE_TIMEOUT` / `FV_DOUBLE_DELAY` falls back to the default. From FV: the resize flag is checked before keys; `evMouseAuto` ends on any key, press or buttonless report (a 0.01 s floor); the paste text is a string capped at `FV_PASTE_MAX` |
| [fv.fm](fv.fm/README.md) | the two-panel file manager `kfm` in the style of Midnight Commander (the command `bin/kfm`; new after kbool 0.2.0): two panels with sort orders, quick search and marks, a command line, view and edit through your pager and editor, copy, move, rename, new folder and delete with progress, cancel, conflicts and merges, a menu, a key list, bookmarks (Ctrl+D), a look into archives, servers by ssh (Ctrl+F), kept settings; `KFM_JAIL` keeps its changes in one folder; `--fv-headless` for tests | classes | §1; deviations: `fv.fm.main` is the command's face (its status as the rc); it sets `GLOBSORT=` for the process (bash 5.3: the panels' name order) |
| [fv.fmarc](fv.fmarc/README.md) | archives in the panels of [kfm](fv.fm/README.md#archives), its plugin `arc`: `TFmArchive`; a zip, 7z, rar, tar or compressed tar is shown like a folder; view a file, copy and move out and in, unpack, test, rename and delete entries, make a folder, make a new archive; on tarchive | instance | §1; deviation: does not load alone, its parent class `TFmPlugin` is fv.fm's; kfm loads it at the first archive. No use for other programs: they take tarchive |
| [fv.fmsftp](fv.fmsftp/README.md) | the files of a server in the panels of [kfm](fv.fm/README.md#servers-ctrlf), its plugin `sftp`: `TFmSftp`; the login by ssh with its questions in boxes, folders shown, files viewed, counted and copied from there; on tremote | instance | §1; deviation: does not load alone, its parent class `TFmPlugin` is fv.fm's; kfm loads it at the first server. No use for other programs: they take tremote |
| [fv.histlist](fv.histlist/README.md) | FV `HistList` (`histlist.inc`): `fv.histlist.historyAdd ID TEXT` (newest first, a repeated string moves to the front, `''` not added), `historyCount ID`, `historyStr ID INDEX`, `clearHistory`; ids 0–255; one store of `FV_HISTORY_SIZE` bytes (FV `HistorySize`, 64 KiB, FV_UNICODE's records) for all lists, dropping the oldest strings; per process, not saved; the store `THistory` (fv.dialogs) records into; the widgets layer of the `fv.*` text UI | functions | §1; deviations: plain arrays per list instead of FV's byte block (the same order, dedupe and drop rule); the getters answer in `RESULT`, `historyStr` past the end rc 1 + `''`, a malformed call rc 2; a string larger than the whole store is not added (FV_UNICODE would loop); no `HistoryRemove`, `LoadHistory` / `StoreHistory` |
| [fv.keyboard](fv.keyboard/README.md) | FPC rtl-console `Keyboard` in spirit (`GetKeyEvent`, `PollKeyEvent`): terminal bytes → Free Vision key names (`kbCtrlLeft`, `kbF5`, …), UTF-8 characters, raw mouse reports; Esc timeout `FV_ESC_TIMEOUT` (0.02 s); the kitty keyboard protocol (CSI u), the base-layout key `FV_KEY_BASE` from generated xkeyboard-config tables (`fv.keyboard.layoutBase`, hot keys with any layout), bracketed paste as one `kbPaste` (64 KiB cap), terminal replies swallowed; the terminal layer of the `fv.*` text UI | functions | §1; deviations: plain functions; the answer is the `FV_KEY*` globals (`RESULT` = the name); `getKeyEvent`/`pollKeyEvent` never print, also under `$( )`; their rc 1 is "no key", not an error; a bad `FV_ESC_TIMEOUT` falls back to the default; `FV_KEY_FD` is checked once per value (closed later: bash's read error, then rc 2; write-only: bash's read error, rc 1 + `FV_KEY_EOF=1`). The polls wait the Esc timeout for each missing byte of a started sequence |
| [fv.menus](fv.menus/README.md) | FV `Menus`: `TStatusLine` (FV's `NewStatusDef` / `NewStatusKey` chain as a `def MIN MAX` + `TEXT KEY CMD` list and `fv.menus.addDef` / `addItem`; a one-write `Draw` with disabled items greyed; keys → commands; mouse press tracking; `Hint` with a hint table `fv.menus.setHint`; `Update` by the focused view's `HelpCtx`); the menus: `TMenuView` (FV's `Execute` loop with the mouse, the keys, hot letters in any script and layout, HotKey, `GetHelpCtx` up the parent menus), `TMenuBar` (pre-processed keys, F10 / `cmMenu`, DoSelect through its owner), `TMenuBox` (made by `fv.menus.newSubView`, run by the bar's owner, destroyed per drop), `TMenuPopup`; the items as a flat `item` / `line` / `sub … end` list; the bar on request `fv.menus.menuBar` (row 0, the desktop from row 1); the views layer of the `fv.*` text UI | instance | §1; deviations: as fv.views (kklass classes with FV field names, the friend contract); defs and items are per-instance arrays, not pointer chains (menus: `Menu` = `OWNER:S`, items by index); no `Hint` field (it would clash with the `Hint` method); `Update` is a virtual method; the hit test is inside the line only; a line taller than one row blanks its other rows with one fill; menus: no bar by default; `Execute` answers `''` for none (execView's `cmCancel`); Esc in a box under the bar closes the bar too (FV's code); redraws only on a change; README "Contract and deviations" |
| [fv.msgbox](fv.msgbox/README.md) | FV `MsgBox` (`msgbox.inc`): `fv.msgbox.messageBox MSG OPTIONS [-- PARAMS…]` (FV's 40×9 box centred on the desktop, on the application with `FV_MF_INSERTINAPP`; the title by `OPTIONS & 3`; the Yes / No / OK / Cancel buttons of `OPTIONS` placed as FV, the first selected; `MSG` through `printf -v` with `PARAMS`: FV's `FormatStr`), `messageBoxRect`, `inputBox [-p] TITLE LABEL VARNAME LIMIT` (FV's 60×8 box, a label, an input line of `LIMIT` clusters holding `VARNAME`'s value, `-p` = password mode; `VARNAME` set unless cancelled), `inputBoxRect`; `RESULT` = the command (`cmCancel` on Esc and at the end of input); the readonly `FV_MF_*` flags; translations in `FV_MSGBOX_TITLES` / `FV_MSGBOX_BUTTONS`; each call builds, runs and destroys its dialog (nested boxes work: from a `Valid`, from an event source); the widgets layer of the `fv.*` text UI | functions | §1; deviations: plain functions over fv.dialogs' classes; `OPTIONS` is one integer; without `--` `MSG` is shown as it is (FV formats it always); a surplus parameter is ignored; `LIMIT` counts clusters and is not capped at 255; refused in a subshell (rc 2, one `Error:` line) and without an application (rc 2); the dialogs' names are reserved (`${FV_DESKTOP}__fvmsgbox`, `…2` when nested); README "Deviations from FV" |
| [fv.mouse](fv.mouse/README.md) | FPC rtl-console `Mouse` in spirit: SGR 1006 and X10 reports → what / button / 0-based cell / modifiers (X10 clamped at column 223); the enable / disable sequences | functions | §1; deviations: plain functions; the answer is the `FV_MOUSE_*` globals; `enable`/`disable` print by definition (to an fd open for writing, else rc 2 with nothing printed) |
| [fv.serve](fv.serve/README.md) | the fv protocol utility (the command `bin/fvserve`): a server that builds fv views from TAB-separated command lines on stdin and writes event lines on stdout, the UI on the terminal, so that a program in any language drives Free Vision's dialogs: windows and dialogs with text, labels, input lines, buttons, check boxes, radio buttons and lists, modal dialogs, whiptail-style one-command dialogs (`dlg`), the status line and the menu bar; events for keys, clicks, commands, changed values, results and resizes; the wire (TAB-separated fields, the escapes `\t` `\n` `\\` and `\-` for the empty string, CR LF, comments, SEQ numbers, a 65 536-character line cap); client helpers for bash and python (`examples/fvclient.sh`, `examples/fvclient.py`) and an example form in both; on top of the `fv.*` text UI | functions | §1; deviations: plain functions; `fv.serve.main` is the command's face: commands on stdin, events on stdout, the UI on `FV_TTY`, its status as the rc; a client reads the events while it writes (README "Clients"); README "The process model" |
| [fv.unicode](fv.unicode/README.md) | FPC rtl-unicode `eastasianwidth` + the width part of rtl-console `video.pp` in spirit: the display width (0/1/2) and the cluster role (`z n w x y m r`) of every code point; Unicode 16.0.0 with the glibc 2.41 width rules, a generated table (kbool `tools/unicode`, sources and sha256 in its header) checked against glibc's `wcwidth()`; the text-width layer of the `fv.*` text UI | functions | §1; deviations: plain functions taking code points; nothing is printed, also under `$( )` (the answer is `RESULT`); a malformed argument is rc 2, a code point above U+10FFFF rc 1 |
| [fv.video](fv.video/README.md) | FPC rtl-console `Video` in spirit (`InitVideo`, `DoneVideo`, `ScreenWidth`/`ScreenHeight`, `VideoBuf`, `UpdateScreen`) + FV `TDrawBuffer` writes. Terminal: `/dev/tty` on its own fd, raw mode with Ctrl+C kept as an interrupt (susp/quit/lnext undefined; Ctrl+C a key instead with `FV_VIDEO_CTRLC=key`), alternate screen, hidden cursor, autowrap off, all restored on every exit path; screen size and the SIGWINCH flag; on Git-bash, MSYS2 and Cygwin a reader process (blocking reads) forwards the terminal's input through a pipe, with a watchdog that stops it when the owner is gone (a timed `read -t` on the terminal can hang under ConPTY; `FV_TTY_READER=0|1` forces it off/on). Screen buffer: rows of characters + palette symbols, `writeStr`/`writeChar`/`writeBuf` (with FV WriteLine's repeat count)/`writeCStr`/`fillRect` with clipping, `shadeRect` (FV shadows, attribute only), `getRow`/`getClip` (read back), a 256-colour palette with nearest-16 fallback, a damage diff against the shown copy in one `printf` per frame, ASCII mode; wide characters, emoji and clusters (CJK and emoji 2 cells, marks 0, through [fv.unicode](fv.unicode/README.md)); `fv.video.clusters` (the input line's model), uniform-symbol rows and fresh non-ASCII pages in one batch, the cursor shape by DECSCUSR, bracketed paste on / off, `setClipboard` (OSC 52), the kitty keyboard protocol pushed / popped; the terminal and text-width layers of the `fv.*` text UI | functions | §1; deviations: plain functions; the answer is the globals (`FV_SCREEN_*`, `FV_VIDEO_*`, `FV_TTY_FD`) and, for writes, `RESULT` = cells advanced (`getRow`: `RESULT` + `REPLY`); nothing is printed to stdout, also under `$( )` (terminal output goes to `FV_TTY_FD` or `FV_VIDEO_OUT_FD`); the unit sets EXIT/INT/TERM/HUP/WINCH traps between init and done, chaining the caller's; where the reader runs, two extra processes while the TUI is on (`$!` changes, a bare `wait` never returns until done); init and resize fork (`stty`), the colour detection may fork once (`tput colors`); writes and updates are fork-free |
| [fv.views](fv.views/README.md) | FV `Views` (`views.inc`): `TView`, `TGroup`, `TFrame`, `TWindow` as kklass classes with FV's field names; FV corner bounds, `GrowMode`, the subview tree, palettes, the drawing context and writers, a painter's-algorithm redraw with an overlap test, shadows and both lock counters, `drawPart` (partial redraws without a dispatch), the event dispatch (phases, positional events, broadcasts filtered by FV's `EventMask`s), the focus chain, command sets, modal views (`execView` / `endModal`, the end-of-input latch), window zoom and drag (keyboard and mouse); **virtual elision**: a built-in virtual runs as a plain function unless a class of yours overrides it; `TScrollBar` and `TListViewer` (a data array + formatter, `Marks` multi-select, the bar redrawn only where its picture changes), `standardScrollBar`, the broadcast table and the hot-key map (keys reach only the views they name), `hotKeyIs` (any keyboard layout), the wide-row edge test; the views layer of the `fv.*` text UI | instance + functions | §1; deviations: kklass classes with FV field names, other instances' fields under the kklass friend contract; FV's non-virtual methods are plain functions `fv.views.*` with thin method aliases for set-up (no `Delete` alias); the geometry's `var` parameters answer in `FV_RECT_*` / `FV_POINT_*` / `FV_MIN_*` / `FV_MAX_*`; loud refusals (one `Error:` line) for re-creating a live view, a reserved name or a constructor that skipped `inherited`; quiet broadcasts. From FV: the framework's own focus, z-order and bounds changes redraw only what changed, border-only frame redraws, no `HandleEvent` on `evNothing`, the owner-process rule, a drag step without an owner lock; the full list in its README |
| [math](math/README.md) | `Math` (123 members) | static (+ awk float engine) | §1; deviations: `sumInt` answers the Double on overflow where FPC's Int64 `SumInt` wraps (`math.pp:1224`); FPU/precision control is not ported — getters report the default mode, setters rc 1; the engine is not called through `read -t` on the hot path (see the unit README) |
| [tarchive](tarchive/README.md) | what is in an archive (a kcl unit without a screen, no FPC class): zip, 7z, rar, tar and the compressed tars through GNU tar and 7-Zip, a zip without 7-Zip too (unzip unpacks it): `kindOf`, `can` (does it work here, else the reason and the package), `list` (names, kinds, sizes, times, modes, links, what is unsafe or encrypted, into arrays), in two halves for a tjob `listJob`, `listRead`; `folder`; `pick`, `extractJob`, `testJob` (commands for a tjob) and `manifest` (what must be there then, for ttreecmp); `createJob`, `deleteJob` (a new tar, zip or 7z, or one without some entries), `addJob` (one with more), `renameJob` (a zip or 7z with another name for an entry), `renamed` and `verify` (is it what it must be) | static | §1 in full; never writes to an archive that is there; renames nothing in a tar; the entries come in arrays whose names begin with the caller's PREFIX; a reason is in `RESULT` with rc 1 (`kindOf`: in `REPLY`) |
| [tarray](tarray/README.md) | `TArray` (`TArrayHelper<T>`) | static | §1; deviation: `min`/`max` are deliberately not strict about the comparator slot — the positional after it is a free-form default value, so a non-function token there is data |
| [tawk](tawk/README.md) | **GNU Awk wrapper over [`TUtil`](tutil/README.md) (gawk 5.0.0 / 5.4.0)** — no FPC/Delphi source: `TAwk : TUtil`, typed options into a pinned argv, `program` + `addProgram` + `programFile`, verbatim `setVar` — the tool is resolved by `ktool` to an absolute path (`gawk` on FreeBSD), and with no usable tool every sink is rc 2 with `ktool`'s reason | instance (+ static `apply`) | §1; deviations: the family's inherited (a) and **named ones of its own**: (a) `run` **streams to stdout by definition** — a stream member prints, and the tool's bytes pass through untouched in every position; (b) **the sandbox is on by default and fails closed** — `--sandbox` is dropped only for the exact string `0`, so `system()`, every output redirection (`> "/dev/stderr"` and `> "/dev/stdout"` included), pipes, `\|&`, **input** redirection `getline < f` and extensions are gawk's fatal error (rc 1) unless the caller says `sandbox = 0`; (c) **a missing input file stops there** — gawk's FATAL rc 2: the earlier files' records are kept (`RESULT` = their count, rc 1, raw 2 in `lastRc`) and the later files are never read or edited, while **a directory operand is skipped** with gawk's warning and rc 0; (d) **gawk's own stderr passes through unconditionally**, its text differing between the two versions; (e) **a program's `exit N` is rc 1 silent**, the raw value (N mod 256) in `lastRc` (`exit 1`/`exit 2` get the one debug line, worded to say they may be the program's); (f) **`inPlace` and `nullData` derive `-v BINMODE=3`**, because text mode rewrites CRLF to LF on disk under in-place and strips a CR inside a NUL record — the `binary` property is never written; (g) **`setVar` is verbatim, unlike `-v`**: it emits `-v NAME=enc(VALUE)` (every `\` doubled, a newline `\n`, a leading `@` `\100`), byte-exact on both versions, while plain `-v` — still available through `addArg` — processes escapes and differs between 5.0 and 5.4; `backupSuffix` is encoded the same way; (h) **`print` terminates an unterminated last line** (it appends ORS; also under `nullData`); and `programFile` is resolved through AWKPATH (`-` is rc 2). Also: **in-place is `run` only and needs `sandbox = 0`** (the sandbox refuses the extension, so `inPlace` with the default sandbox is rc 2) — the five sinks are rc 2 with `inPlace = 1`, the extension is loaded by its **absolute** path (`-i inplace` would load a planted `./inplace.awk`), END output goes to stdout and `exit` mid-file truncates that file; **no program at all is rc 2** and an empty chunk is never emitted (gawk drops `-e ''` and compiles the first path as the program — `TAwk.apply ''` is rc 2 too); a path gawk reads as an assignment (`k=v`, `a::b=v`) is rc 2 (pass `./k=v`); the **`addArg` deny-list** follows gawk's getopt on both versions — every option that is modelled, skips the program, writes files under the sandbox, reads stdin or loses the input (`-e -f -i -l -E -F -S -o -g -h -V -C -d -p -D -M`), in short, attached, bundled and long form, **any prefix** of a long name and every **`-W long-option`** spelling, plus `-P`/`-c` while BINMODE is derived, `--`, a non-option word (it would become THE program) and a dangling `-v`/`-W`; a `setVar` name that is not an identifier, a keyword, a builtin or a gawk array is rc 2; a callback that assigns a bare `sandbox=0` or `program=` writes the instance's property, so callbacks declare `local`. `__taw_` and `_progs`/`_vnames`/`_vvals` are appended to the two out-name registries |
| [tcustomapplication](tcustomapplication/README.md) | `TCustomApplication` (FCL `custapp`) | instance | §1; the option parser is a line-by-line port of FPC 3.2.2 `custapp.pp`; deviations: the constructor defaults `StopOnException=true`, `ExceptionExitCode=1`, `Title='Application'` where FPC leaves `False`, `0`, `''`; `GetNonOptions` answers rc 1 + `RESULT=''` where FPC raises `EListError`; `Log` writes to stderr; `GetOptionValues` returns FPC's order, which is reverse command-line order |
| [tdictionary](tdictionary/README.md) | `TDictionary`, `TObjectDictionary` | instance | §1 in full. Note: `AddOrSetValue k <same owned handle>` frees the handle, as FPC does |
| [tdirectory](tdirectory/README.md) | `TDirectory` (Delphi `System.IOUtils`) | static | §1; deviations, the platform ones shared with tpath/tfile: `/` is the separator, listings include dot-entries and recursion does not descend into a directory symlink. Names and their case: `foldsCase` (rc 3 "not known"), `hasEntry`, `sameEntry` |
| [tfile](tfile/README.md) | `TFile` (Delphi `System.IOUtils`) | static | §1; deviations: creation time is rc 1 (no POSIX setter); `readAllTextVar NAME` is a kcl addition — the fork-free reader that keeps trailing newlines; `encrypt`/`decrypt` use the KBTF1 format (HMAC-SHA256: a wrong password and tampering are detected, and the pre-KBTF1 format is refused) |
| [tfind](tfind/README.md) | **GNU findutils 4.10.0 `find` wrapper over [`TUtil`](tutil/README.md)** — no FPC/Delphi source: `TFind : TUtil`, eight typed options into a pinned argv, and `quoteGlob`, which turns text into a literal `-name` pattern — the tool is resolved by `ktool` to an absolute path (`gfind` on FreeBSD), and with no usable tool every sink is rc 2 with `ktool`'s reason | instance (+ statics `byName`, `quoteGlob`) | §1; deviations: the family's **two inherited ones** and **four notes of its own**: (a) `run` **streams to stdout by definition** — a stream member prints, and the tool's bytes pass through untouched in every position; (b) **a partial failure keeps the records**: a missing start point among good ones still prints the good ones' records, so the sink answers rc 1 with `RESULT` = the **real count** and `lastRc` 1 — check the rc before using the data (a **missing `newer` file is the other case**: fatal, zero records); (c) **find's own stderr passes through unconditionally**, gated by nothing and quoted per the locale, because it is the tool's stream and not ours; and (d) **`-exec CMD {} \;` whose command fails or is missing leaves find at rc 0** (stderr only) — the `{} +` form propagates it as rc 1, so a caller who needs the child's status in `lastRc` uses `+`. Also: find's grammar is the **reverse** of grep's and head's, so **start points are positional** and come first — `--` ends the *option* list only and cannot rescue one, which is why an empty start point or one matching `^[-!(]` is **rc 2** (`./-weird` works) and why `followSymlinks` is typed (`-L` is accepted only *before* the start points); **`print0 = 1` derives the sinks' `-0` and excludes every other action** — any action word among the `addArg` extras is then rc 2, because two actions interleave into one corrupted NUL record and a failing `-exec` short-circuits `-print0` away entirely; the depths go through `kk.isInt` and are emitted **normalised** (`+1` verbatim is the tool's rc 1), the opposite decision from thead/ttail where the sign is meaning; `-quit`/`-prune`/`-delete` are order-incompatible with the fixed action position and stay hand-built (`print0 = 0` plus a manual `nul`); and `-name` is **case-sensitive** on NTFS under msys. This unit also turned `tutil._badOut`'s hard-coded prefix list into the **`TUTIL_OUT_PREFIXES` registry**, with the registry's own name reserved as an out-name and a fail-closed empty registry |
| [tgrep](tgrep/README.md) | **GNU grep 3.0 wrapper over [`TUtil`](tutil/README.md)** — no FPC/Delphi source: `TGrep : TUtil`, 23 typed options into a pinned argv, and the literal-text helpers `contains` (rc only) and `countMatching` (RESULT through the `count` sink) — the tool is resolved by `ktool` to an absolute path (`ggrep` on FreeBSD), and with no usable tool every sink is rc 2 with `ktool`'s reason | instance (+ statics `search`, `contains`, `countMatching`) | §1; deviations: **three named ones**, two inherited and one its own: (a) `run` **streams to stdout by definition** — a stream member prints, and the tool's bytes pass through untouched in every position; (b) for the counting sinks **rc 1 means the tool exited non-zero** and `RESULT` still carries the record count (arrays and lists keep what was read) — check the rc, or `lastRc`, before using the data; (c) **a per-file grep failure keeps the records**: grep answers raw 2 while still delivering matches when one operand of several is unreadable, and the sink then has `RESULT` = the real count with rc 1 and `lastRc` 2. Also: **`search` implies `-r` and needs ≥ 1 path** (`grep -r` with none would search the current directory), while an instance **never** implies `-r`; `recursive` is `-r` and never `-R`, so a directory symlink found during the walk is not descended. The `-Z` + `-l/-L` → `-0` derivation never clears a `nul` the caller has set (pinned by `tests/004_Argv.sh` §G) |
| [thashset](thashset/README.md) | `THashSet` | instance | §1; deviations, all deliberate and FPC-checked: `Add` and `Remove` are FPC Booleans (`:2559`/`:2566`), so the **exit status is the answer** and rc 1 is **silent** — the loud difference from `TDictionary`, whose `Add` treats a duplicate as an error; `Extract` on a miss is `RESULT=''` with **rc 0** (`Default(T)`, `:2582`), indistinguishable from extracting the `''` element — ask `Contains` first; an algebra operand that is not a live `THashSet` is rc 1 **checked by class before any mutation**, so the set is left byte-identical; a malformed **call** — an `AddRangeFromArray`/`ToArray` array name that is not usable, or an `onNotify` argument that is not a function — is rc 2. FPC declares no `TObjectHashSet`, and the sorted family (`TSortedSet`/`TSortedHashSet`) is not ported: ordered iteration is `ToArray` + `TArray.sort` at the boundary |
| [thead](thead/README.md) | **GNU coreutils 8.32 `head` wrapper over [`TUtil`](tutil/README.md)** — no FPC/Delphi source: `THead : TUtil`, typed options into a pinned argv — the tool is resolved by `ktool` to an absolute path (`ghead` on FreeBSD; uutils >= 0.2.2 is accepted too), and with no usable tool every sink is rc 2 with `ktool`'s reason | instance (+ static `take`) | §1; deviations: the family's **two inherited ones** and three notes of its own: (a) `run` **streams to stdout by definition** — a stream member prints, and the tool's bytes pass through untouched in every position; (b) **a partial failure keeps the records**: `head -n 1 good missing` prints good's line and exits 1, so the sink answers rc 1 with `RESULT` = the **real count** and `lastRc` 1 — check the rc before using the data; and **head's own stderr passes through unconditionally**, gated by nothing and quoted per the locale (`'…'` under C, `‘…’` under the unit's `C.UTF-8` self-heal), because it is the tool's stream and not ours. Also: the `==> NAME <==` **headers are records** — with two or more operands they arrive through the sinks like any other line, and the leading `\n` of a later header is an empty record only when the previous file's last line was terminated (two terminated 3-line files under `-n 5` are 9 records, the same pair with the first unterminated is 8); **`zeroTerminated` with ≥ 2 paths or with `verbose` is rc 2**, because those headers stay newline-terminated under `-z` and the derived `-0` would frame a header and its whole file into one record; the count is validated by regex + a 19-digit guard and passed **verbatim** (never `kk.isInt`: `-0` means *everything* to head and `0` means *nothing*), so a suffix like `1K` is rc 2 and `addArg -n 1K` is the documented hatch — and because extras come last and head is last-flag-wins, an `addArg -n`/`-c` silently replaces `lines`/`bytes` |
| [thttpserver](thttpserver/README.md) | **kcl addition — no FPC/Delphi source** (fcl-web is a design reference only): `THttpRequest`, `THttpResponse`, `THttpRouteObject`, `THttpRouter`, `THttpTransport`, `TReplayTransport`, `TNetcatTransport`, `TSocatTransport`, `THttpServer`, `THttpApplication : TCustomApplication` — a minimal HTTP/1.0-style server on GNU netcat 0.7.1 or socat >= 1.7.4 (detected: GNU netcat first, socat where the distro's nc is another flavour) whose handlers run **in the server's own shell**, so objects live across requests; a kklass showcase | instance classes | §1; deviations: **five named ones**: (a) `Active = true`, `Serve` and `App.Run` **block** until the server stops; (b) a handler's **stdout goes to the server's console**, not to the client — the handler writes through the response; (c) **one request at a time, no keep-alive** — one further client waits in the pre-spawned listener, a burst gets resets (GNU nc drops its accept backlog; socat's burst behaviour is not measured yet); (d) a **KILLed** server leaves its temp dir and listeners until `ListenerTTL` (the unit installs no EXIT trap; TERM/INT are clean); (e) a write to a read-only property prints kklass's own `Error: Property 'X' is read-only`. Also: `ReadFrom` answers a parser status as **rc 0 + a value**; a failed validation at send becomes a 500 with the default head; handlers declare every variable `local` and register a method of the running instance as `"$this.M"` or `"$__inst__.M"` (both are plain data: kklass never rewrites body text). Text bodies only (a NUL is 400), 64 KiB default limit, ≈ 10 requests/s sequentially |
| [tformat](tformat/README.md) | numbers for people (a kcl unit, no FPC class): `thousands`, `fileSize`, `fileSizeFull` | static | §1 in full |
| [tinifile](tinifile/README.md) | `TIniFile`, `TMemIniFile` | instance | §1; deviations: `\` in a path is normalised to `/` for **every** file operation, not only for the directory calculation (cygwin's bash does not translate it); write-side validation is hybrid — the loader stays FPC-verbatim, the writer rejects what an FPC reader would re-interpret |
| [tjob](tjob/README.md) | external tools run one after the other in the background of the script (a kcl unit without a screen, no FPC class; moved out of kfm): `new`, `stage` (a private staging folder), `add`, `scan`, `run`, `poll`, `cancel`, `end`, `get`, `state` …; a cancel kills the tool with all it started, a watchdog does so when the script is killed; on tpath and kkore's kproc | functions | §1; `REPLY` kept by every call; one job at a time; the names on the disk and the messages have the caller's MARK (`tjob.new -m`, `kcl`); starts external tools |
| [ttreecmp](ttreecmp/README.md) | is the copy of a tree whole, may its source be deleted (a kcl unit without a screen, no FPC class; moved out of kfm): `read` (what is in a list of files and folders), `compare` (a verdict per item, what differs, the source files and folders of the complete ones), `why`; copies and deletes nothing itself; on tjob | functions | §1; `REPLY` kept by every call; a manifest may be filled by the caller; every doubt answers "not complete"; does not see contents that differ in one size, times, rights; starts `find` and `stat` |
| [tlinefile](tlinefile/README.md) | a line of a small file and a file replaced safely (a kcl unit without a screen, no FPC class): `encode`, `decode`, `replace FILE TEXT [FUNC]` (behind links, a new file beside it, mode kept, read back, the caller's last look, rename) | static | §1 in full; `replace` starts external tools and answers a refusal with `REPLY` = the reason word |
| [tlist](tlist/README.md) | `TList` | instance | §1 in full. Known limitation: `BatchInsert`/`BatchDelete` report only an rc; `RESULT` is not set (read `count` instead) |
| [tobjectlist](tobjectlist/README.md) | `TObjectList` | instance | §1 in full. Known limitation, inherited from tlist: `BatchInsert`/`BatchDelete` report only an rc; `RESULT` is not set |
| [tpath](tpath/README.md) | `TPath` (Delphi `System.IOUtils`) | static | §1; deviation: `DirectorySeparatorChar='/'` on MSYS/cygwin; the parsers accept `\` on input. Port-only: tools on `PATH` (`findTool`, `toolPath`); physical paths (`getPhysicalPath`, `getRuntimePath`, `isInside`, `physicalAncestors`, `driveRoots`, `isRoot`): `isInside` and `physicalAncestors` answer rc 3 for "not known", never "no"; the last four never print |
| [tpipe](tpipe/README.md) | **kcl addition — no FPC/Delphi source**: `TPipe`, a stream-to-callback adaptor; on Linux every producer reports its own exit status (bash can lose it under load), external producers included | static | §1; deviations: **two named ones**: (a) for `each`/`toArray`/`toList`/`count` **rc 1 means the producer exited non-zero**, not "no answer" — `RESULT` still carries the record count, and the array/list keep everything read before the failure (check the member's rc, or `TPipe.lastRc`, before using the data); (b) **`each` never prints `RESULT`** under `$( )` or on the LHS of a pipe — its stdout is the **callback's**, byte for byte, and the count is read from `RESULT` after a direct call. A sink in a subshell is **never refused**; where the loss is certain (`each` with an instance-member callback, `toArray`, `toList`) it prints one **subshell warning** through `kk.warn`, silenced per call by `-s` or `KK_SUBSHELL_OK=1` and corpus-wide by `VERBOSE_KKLASS=quiet` |
| [tqueuestack](tqueuestack/README.md) | `TQueue`, `TStack`, `TObjectQueue`, `TObjectStack` | instance | §1 in full. Note: a rejected constructor token creates the instance **with defaults** and answers rc 1, the same in both owning classes |
| [trecentlist](trecentlist/README.md) | a list of recent values that keeps itself in an append-only log file several processes may write at once (a kcl unit without a screen, no FPC class): `TRecentList` with `Add`, `Count`, `Get`, `List`, `Remove`, `Clear`, `Load`, `Close`, `Max`, `reason`; on tlinefile | instance | §1; forks only to make a missing file and to compact; a change that is in memory only is rc 1, the word in `reason` |
| [tremote](tremote/README.md) | one ssh to a server that is kept, and folders there listed, counted and fetched over it (a kcl unit without a screen, no FPC class): `Init`, `Connect` (an unknown host key, a pass phrase, a password come to a function of yours), `List` (names with any bytes, kinds, sizes, times, modes, links, into arrays), `Count`, `Get` (files and folders from there, compared with its list), `Close`; in halves for a tjob `Start`, `WaitJob`, `WaitRead`, `Answer`, `ListJob`, `ListRead`, `CountJob`, `CountRead`, `GetJob`, `GetRead`; `KeepSecret`, `ForgetSecret`; on tjob and kkore's kproc | instance | §1 in full; rc 1: `RESULT` = the reason, `REPLY` = its kind; starts `ssh`; changes nothing at the other end |
| [tregex](tregex/README.md) | `TRegEx` (Delphi `System.RegularExpressions`) | static | §1; deviations: one named exception to §1.1 — the three scalar members (`escape`, `replace`, `replaceCb`) set `RESULT` **and** echo their result, so `$( )` stays ergonomic — §1.1 otherwise holds and the four silent members are call-direct. Deviation by construction: the **engine is bash POSIX ERE**, not PCRE — no lazy quantifiers, no lookaround, no named groups (`\<` `\>` `\b` work everywhere: on FreeBSD/macOS TRegEx rewrites them; on macOS a `\b` must stand next to a word-only atom, else the pattern is rc 2); the full delta is [`docs/ERE-vs-PCRE.md`](tregex/docs/ERE-vs-PCRE.md). An anchored zero-length match is documented and pinned by tests, not changed |
| [tsed](tsed/README.md) | **GNU sed 4.9 wrapper over [`TUtil`](tutil/README.md)** — no FPC/Delphi source: `TSed : TUtil`, typed options into a pinned argv, `expr` + `addExpr` + `scriptFile`, and the literal replace `addReplace FROM TO [FLAGS]` with the escapers `quoteRe` / `quoteRepl` — the tool is resolved by `ktool` to an absolute path (`gsed` on FreeBSD), and with no usable tool every sink is rc 2 with `ktool`'s reason | instance (+ statics `edit`, `editInFile`, `replace`, `replaceInFile`, `quoteRe`, `quoteRepl`) | §1; deviations: the family's inherited (a) and **five named ones of its own**, (b)–(f): (a) `run` **streams to stdout by definition** — a stream member prints, and the tool's bytes pass through untouched in every position; (b) **the sandbox is on by default and fails closed** — `--sandbox` is dropped only for the exact string `0` (every other value keeps it, the one deliberate exception to the family's "on only for `1`" rule), so `e`, `s///e`, `r`, `R`, `w`, `W` and `s///w` — the idiom `s/a/A/w /dev/stdout` included — are sed's rc 1 unless the caller says `sandbox = 0`; (c) **a missing input file keeps the other files' records**: the sink answers rc 1 with `RESULT` = the **real count** (raw 2 in `lastRc`), while an **I/O error** (raw 4 — a directory operand, a missing `-f` script, a failed backup rename) **stops at that operand**, earlier records kept and later files never read or edited; (d) **sed's own stderr passes through unconditionally**, gated by nothing and quoted per the locale; (e) **a script's `q N` / `Q N` status is rc 1 silent**, the raw value in `lastRc` (a `q1`/`q2`/`q4` gets the one debug line, worded to say it may be the script's); and (f) **`inPlace` and `nullData` derive `-b`**, because text mode rewrites CRLF to LF on disk under `-i` (even the identity) and strips a CR inside a NUL record under `-z` — the `binary` property is never written, so the wrapper has no text-mode in-place path. Also: every option is emitted **before the first `-e`** (sed compiles each `-e` as it reads it); **no script at all is rc 2** (sed would read the first path as the script; the identity is `addExpr ''`, and `TSed.edit '' f` is the identity too); **in-place is `run` only** — with `inPlace = 1`, or `--debug` among the extras, the five sinks are rc 2 and nothing runs, and `q`/`Q`/`quiet` without `p` truncate the file silently under `-i`; `backupSuffix` is attached to `-i`, `*` alone is rc 2 and `*` elsewhere is the operand **as given**, directory included; the **`addArg` deny-list** refuses, with rc 2 and a line naming the property to use, every extra sed's getopt reads as a modelled option — bundles (`-ni`), attached arguments (`-i.bak`, `-es/a/b/`), unambiguous long abbreviations (`--in=.bak`, `--expr=p`, `--sand`), the `--zero-terminated` alias — and a bare `--`, which would turn the expressions into operands; a callback that assigns a bare `sandbox=0` writes the instance's property, so callbacks declare `local`. This unit also turned `tutil._badOut`'s hard-coded suffix list into the **`TUTIL_OUT_SUFFIXES` registry** (tsed adds `_exprs _rfrom _rto _rflags`), with the registry's own name reserved and a fail-closed empty registry |
| [tstopwatch](tstopwatch/README.md) | `TStopwatch` (Delphi `System.Diagnostics`) | instance | §1; deviation: no `TTimeSpan` — the numeric getters (µs/ms/s/ticks) are the whole surface |
| [tstringhelper](tstringhelper/README.md) | `TStringHelper` (57 members) | static | §1; deviations (all in the unit README §3): `compare` and `compareOrdinal` deliberately compare the **whole** strings, where FPC's `Compare` is a prefix comparison over `min(Length(A),Length(B))`, and `compareTo` is FPC's ordinal `StrComp`; `format` is bash `printf`, `parse` is the identity, integer range checks reject instead of truncating |
| [tstringlist](tstringlist/README.md) | `TStringList` | instance | §1 in full. Known limitation, inherited from tlist: `BatchInsert`/`BatchDelete` report only an rc; `RESULT` is not set |
| [ttail](ttail/README.md) | **GNU coreutils 8.32 `tail` wrapper over [`TUtil`](tutil/README.md)** — no FPC/Delphi source: `TTail : TUtil`, typed options into a pinned argv, plus `follow` — the tool is resolved by `ktool` to an absolute path (`gtail` on FreeBSD; uutils >= 0.2.2 is accepted too), and with no usable tool every sink is rc 2 with `ktool`'s reason | instance (+ static `take`) | §1; deviations: **everything [thead](thead/README.md) carries** — `run` streams by definition; a partial failure keeps the records with `RESULT` = the real count and rc 1; the tool's own stderr passes through unconditionally and locale-quoted; the `==> NAME <==` headers are records (9 / 8 records for two 3-line files under `-n 5`, depending on termination); `zeroTerminated` with ≥ 2 paths or with `verbose` is rc 2; the count is regex-validated and passed verbatim (for tail `kk.isInt` would turn `+2`, *from line 2*, into `2`, *the last two*) — **plus one deviation of its own**: with `follow = 1` the sinks that can only finish at EOF are **rc 2 in the overriding member and nothing runs** (`toArray`, `count`, `toList` — the last because no kcl list's `.Add` calls `TPipe.stop`), while `each` and `first` **stream until the consumer calls `TPipe.stop`** (the stop path then ends tail with raw 143 → member rc 0, `lastRc` 143) and `run` streams until the caller kills it. There is no timeout and no cancellation from outside: a caller who cannot guarantee a stop uses `run` under an external `timeout`, and `addArg --pid=PID` is the only shape in which `-f` ends by itself |
| [tutil](tutil/README.md) | **kcl addition — FPC `fcl-process` `TProcess` kinship, no line-by-line source**: `TUtil`, the CLI-tool wrapper base and a concrete generic argv runner; `tutil._gnu FAMILY` hands the wrappers the absolute path `ktool` resolved (g-names on FreeBSD), and with no usable tool their sinks are rc 2 with `ktool`'s reason | instance | §1; deviations: **two named ones**: (a) `run` **streams to stdout by definition** — every other member answers in `RESULT` and prints nothing, but a stream member prints, and the tool's stdout is inherited byte-for-byte in every position (`$( )`, `<( )`, the LHS of a pipe) with no framework bytes leaked; (b) for the counting sinks `each`/`toArray`/`toList`/`count`, **rc 1 means the tool exited non-zero** and `RESULT` still carries the record count — arrays and lists keep everything that was read, so a caller who wants all-or-nothing tests the rc first (inherited from [tpipe](tpipe/README.md); `first` does **not** deviate — its rc 1 means "there was no record", whatever the tool's own status). The member-by-member `TProcess` comparison, with everything that is not ported and why, is [tutil/docs/TUtil.md](tutil/docs/TUtil.md) |
| fpjson | `fpjson` | **planned** | planned, not implemented |

### How to read a unit

Every unit directory holds a `README.md` and a `tests/` suite, most of them a
`docs/` folder, many a `bench.sh`; they answer different questions:

* **`README.md` — the API and the contract.** The normative description of what
  this unit actually implements, how each member is called, and every deviation
  from section 1 or from FPC. This is the file to read and the file to trust.
* **`docs/*.md` — upstream reference material** (where present). A scrape or
  transcription of the FPC/Delphi documentation for the class being ported, kept
  so the port can be checked against it. Each one opens with a header saying
  what is **ported**, what is **planned**, and what will **not** be ported,
  because these pages describe members the port may not have. Where the page
  and the port disagree, the port's README wins — and where the page and FPC
  3.2.2 disagree, FPC wins.
* **`tests/` — the unit's suite.** `tests/tests.sh` runs it (section 3); its
  `NNN_Contract.sh` checks the unit under `set -eu`.
* **`bench.sh` — timings** (where present): the micro-benchmark behind the
  numbers the unit's README quotes.

Development notes — each unit's plan, its machine-readable phase log
(`<unit>_ledger.json`) and, where one exists, `TEST_COVERAGE_NOTES.md` (which
assertions pin which member, and the known, deliberate gaps) — live under
[`docs/dev/<unit>/`](docs/dev/), next to the kcl-wide plan and review.

Paths on MSYS/cygwin use `/` as the separator (`DirectorySeparatorChar='/'`);
the tpath parsers accept `\` on input as well.

---

## 3. Running the tests

```bash
bash kcl/<unit>/tests/tests.sh                    # one unit
bash kcl/<unit>/tests/tests.sh --verbosity info   # ... showing each assertion
bash tests/tests.sh                               # the whole kbool corpus
```

Suites must be run **one at a time** — they share `tests/.ckk` and `/tmp` names.
Read the result by grepping **all** `[FAIL]` lines, not by looking at the tail of
the output. To run under a second bash, put its folder first on `PATH` and start
the runner with it:

```bash
PATH="/opt/bash53/bin:$PATH" /opt/bash53/bin/bash kcl/tlist/tests/tests.sh
```

— without the `PATH` prefix the runner's child `bash` is the other build (see
the [kbool README](https://github.com/Keksov/kbool/blob/main/README.md#running-the-tests)).

The runner gives every test file an empty `HOME` and no kbool configuration
(`KBOOL_CONFIG`, `KBOOL_HOME`, `USERPROFILE`, `ProgramData` unset, `BASH_ENV`
emptied, the `/etc/kbool` level pointed at a missing folder): a developer's
`~/.kbool/config` cannot change a result.

Unit READMEs record the runtimes their tests were run on. On Windows that was Git-bash 5.2.37
and MSYS2 5.3.9 until 2026-10-26; Git-bash is 5.3.15 since. The current matrix — Linux, macOS,
FreeBSD and Windows, bash 5.1 to 5.3 — is [the CI in the kbool repo](https://github.com/Keksov/kbool/blob/main/.github/workflows/ci.yml).

### `kcl/tests` — the unit shape of every unit

```bash
bash kcl/tests/tests.sh                           # 768 tests, 5 to 8 minutes on the CI
```

One kcl-level suite checks section 1.10 for all 50 units, so the unit suites
keep their own concerns and totals:

* `kcl_units.sh` — the table `KCL_UNITS`, one row per unit
  `UNIT|NAMESPACES|FLAGS|DIR` (the `kk.namespace` names; flags `rundir`,
  `readonly`, `state`, `optional`; the folder when it is not `UNIT`), and the
  shared checks. Not a test file.
* `001_UnitFiles.sh` — every row statically: the header on lines 2–3, no old
  guard / folder variable / hard path / fork / `source` statement, the
  `kk.uses … || return` and `kk.namespace … || return` forms and place, a
  census of file-scope `X.name` functions against the classes, the unit name
  and the row's namespaces, the lint, `--optional` only with its flag, every
  cross-unit reference inside the `kk.uses` closure, rows ↔ stubs.
* `016_ReadLocale.sh` — the §1.6 read rule. Every `read` in a unit file is in
  the C locale, untimed with `-d ''`/`-N`, a `-t 0` probe, or in a function on
  its `ALLOW` list with the reason. A stale `ALLOW` entry fails too.
* `017_CompoundCr.sh` — no unit file declares an array with values from variables
  (`local -a x=("$v")`): bash 5.3 of Git-bash and MSYS2 drops their CRs. Declare
  first, assign after. It also passes a value with a CR through the public calls
  that once lost it.
* `NNN_<UNIT>.sh` — one runtime stub per row (101–109, 201–204, 301–308,
  401–408, 501–505: the migration groups; 601–622 the dotted `fv.*` units,
  whose `UNIT.*` functions the censuses count as the unit's own — kk.unit
  declares no namespace for a dotted name; 001 accepts a dotted name in
  `kk.uses` lines and reads `fv.keyboard.getKeyEvent` as a reference to the unit
  fv.keyboard), copies of `101_tstopwatch.sh`;
  the unit is the stem after `NNN_`; a stub may add checks of its own unit
  after the shared ones (102 tpath, 202 math, 402 tutil, 502 thttpmessage).
  Each loads its unit once in a fresh shell under `set -eu` and checks: loaded once by an absolute,
  a relative and a by-name load (a sentinel function stays), its classes filed
  under it, `kk.unit --forget` + reload clean for `readonly` / `state` rows, a
  runtime census of function prefixes, no old globals, its name and namespaces
  taken (`.new` / `defineClass` refused), a refused `kk.namespace` fails the
  load, and — for units that use another unit of the table — a mixed load
  behind a plain-sourced dependency.

### Adding a unit

1. `kcl/<unit>/<unit>.sh` with the section 1.10 shape: shebang, the two
   header lines, the comment block, `kk.uses kklass_pascal || return` and the
   kcl units it needs by name, `kk.namespace` for helper prefixes; the §1.6
   locale self-heal; no `X_DIR`, no fork, no path, no file-scope `local`;
   readonly constants and reload-surviving state once per process.
2. Its suite `kcl/<unit>/tests/tests.sh` (a copy of a sibling's runner) with
   a `NNN_Contract.sh` that loads the unit under `set -eu` (§1.4).
3. A row in `kcl/tests/kcl_units.sh` `KCL_UNITS` and a stub
   `kcl/tests/NNN_<unit>.sh` (a copy of `101_tstopwatch.sh`, a new number);
   `001` fails while one exists without the other.
4. `bash kcl/tests/tests.sh` and the unit's own suite on both bashes; a row in
   the section 2 table; its README, and its development notes under
   `docs/dev/<unit>/`.
5. A unit outside `kcl/` (your own project) uses the user header with
   `KBOOL_HOME` instead and a `unitpath` entry in its project file — see the
   [kbool reference](https://github.com/Keksov/kbool/blob/main/docs/reference.md#units).

---

## 4. Development notes

The 2026-09-06 deep review of all units, the plan that brought them to the
section 1 contract, its machine-readable log and the eight full reviewer
reports (with `file:line`, repro commands and their scripts) live under
[`docs/dev/`](docs/dev/) (`REVIEW.md`, `PLAN.md`, `kcl_ledger.json`,
`review-2026-09-06/`).
