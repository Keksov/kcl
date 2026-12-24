#!/usr/bin/env bash
[[ ${__KK_UNITS[@]@a} == A* ]] || source "${BASH_SOURCE%tutil.sh}../../kbool.sh" || return
kk.unit tutil || return $__kk_unit_rc

# Locale self-heal (kcl/README.md §1.6). The words of an argv and the bytes a
# tool emits are data and pass through verbatim, so character semantics are part
# of this unit's contract: an empty environment means the C locale, where
# ${#s} counts bytes and ${s,,} corrupts multi-byte text.
#
# TUTIL_OUT_PREFIXES — the local-prefix REGISTRY every descendant extends
# (tfind PLAN §2.6). Three wrappers in a row had edited a hard-coded list inside
# `tutil._badOut`; this is that list, declared once per process and appended to
# by each descendant in ITS settings hook:
#
#     TUTIL_OUT_PREFIXES+=( __tfd_ )     # tfind.sh, only if absent
#
# A second `source` of this file is a no-op (the unit header), and the
# declaration keeps an existing array — also across the `kk.unit --forget
# tutil` + re-source dev hatch (U24', kcl unit pattern rule 10 / amendment l) —
# so a reload cannot reset it and drop a descendant's entry. `tutil/README.md`
# §5 is the instruction for a new wrapper.
#
# TUTIL_OUT_SUFFIXES — the second registry (tsed PLAN §2.1): the per-instance
# arrays this family keeps beyond kklass's `_data`/`_class`/`_items`. It was a
# hard-coded `_args|_argv|_paths` case inside `tutil._badOut` until tsed added a
# fourth, `${inst}_exprs`, and measured that `s.toArray s_exprs` turned the
# records into the NEXT run's script. A descendant appends its own suffix, only
# if absent (tsed adds `_exprs _rfrom _rto _rflags` — the last three hold its
# raw `addReplace` data):
#
#     TUTIL_OUT_SUFFIXES+=( _exprs )     # tsed.sh, likewise _rfrom _rto _rflags
#
# Declared once per process like the prefix registry, and the same two guards
# in `tutil._badOut`.
#
# The settings hook (kkore kk.settings; kklass/docs/dev/archive/IMAGE_PLAN.md §5) holds
# the locale default, both registries and the CR probe __TUTIL_TOOLS_STRIP_CR
# (see "The CR contract" below): an image start runs it (and the descendants'
# hooks, which list the registries too) again.
tutil._settings() {
    local __tutil_v=''
    kk.localeDefault
    if [[ -z ${__TUTIL_TOOLS_STRIP_CR+x} ]]; then
        declare -g __TUTIL_TOOLS_STRIP_CR=0
        case "${OSTYPE:-}" in
            cygwin*|msys*)
                { read -r __tutil_v < /proc/version; } 2>/dev/null
                [[ $__tutil_v == CYGWIN_NT* ]] || __TUTIL_TOOLS_STRIP_CR=1
                ;;
        esac
    fi
    if [[ -z ${TUTIL_OUT_PREFIXES+x} || ${TUTIL_OUT_PREFIXES@a} != *a* ]]; then
        declare -ga TUTIL_OUT_PREFIXES=( __tu_ __tg_ __th_ __tt_ )
    fi
    if [[ -z ${TUTIL_OUT_SUFFIXES+x} || ${TUTIL_OUT_SUFFIXES@a} != *a* ]]; then
        declare -ga TUTIL_OUT_SUFFIXES=( _args _argv _paths )
    fi
    return 0
}
kk.settings tutil._settings LC_CTYPE TUTIL_OUT_PREFIXES TUTIL_OUT_SUFFIXES __TUTIL_TOOLS_STRIP_CR || return

# A unit (kklass/USES_PLAN.md §7.4, phase U4): the two header lines at the
# top load kbool.sh when needed and make a repeated `source` a no-op, also
# under `set -eu` (they replaced the D7 re-source guard). Dependencies come
# through kk.uses.
kk.uses kklass_pascal || return

# TPipe is the engine behind all five sinks (PLAN §2.3): `each`, `toArray`,
# `toList`, `first` and `count` are one `TPipe.<sink> … -- "${argv[@]}"` call
# each. It is loaded ONCE here, at load time and after kklass, because the
# sinks are member bodies and a member body may not source anything; `tpipe` is
# a unit (loaded once per process), so a caller that already loaded it pays
# nothing.
kk.uses tpipe || return

# ktool (kkore, launch L3.4 / design L3_4_design.md G4): the GNU tool resolver
# behind `tutil._gnu`, the one line a wrapper's `Create` adds to find ITS GNU
# tool (sed, gawk, grep, find, head, tail). Loaded here, once, so the six
# wrappers keep `kk.uses tutil` as their only dependency; no fork at load, and
# the generic `TUtil.new u git …` never calls it (C2).
kk.uses ktool || return

# ---------------------------------------------------------------------------
# TUtil — the CLI-tool wrapper base, and a usable generic runner on its own.
#
# Kinship: FPC `fcl-process` TProcess (`Executable`, `Parameters`, `Execute`,
# `ExitStatus`) in spirit — no class is ported line by line (PLAN.md header).
# What a wrapper buys over calling the tool by hand: typed options built into an
# argv ARRAY (no string building, no `eval`, no word splitting — a path with a
# space or a pattern starting with `-` is safe by construction), ONE rc
# convention across tools whose own conventions differ, and one place for the
# platform notes.
#
#     TUtil.new u git log --format=%H     # cmd = git, args = (log --format=%H)
#     u.run                               # runs it, stdout inherited
#     u.lastRc                            # RESULT = the tool's RAW exit status
#
#     TUtil.new g grep; g.addArg -i -e needle -- file
#     declare -a words; g.argv words      # RESULT = 4 — built, NOT run
#
# ---- Surface (PLAN §1.2) ---------------------------------------------------
#   var  cmd        executable / function / builtin name; '' = not runnable
#   var  crlf       1 -> the sinks strip one trailing CR per record (TPipe -c)
#   var  nul        1 -> records are NUL-terminated (TPipe -0)
#   var  _lastRc    raw rc of the last run/sink; -1 until one ran
#   var  subshellOk 1 -> every sink passes `-s` to TPipe, i.e. "the subshell
#                   scope is intended", which silences TPipe's D6 subshell
#                   warning for this instance's calls (D6 final Q9); default 0
#   var  _textMode  1 -> the OUTPUT needs TUtil's line-end CR strip (the CR
#                   contract, README §3, owner DL11): where the platform's tool
#                   keeps the CR, the sinks strip one trailing CR per line
#                   record and `run` filters its stdout. Set by a DESCENDANT's
#                   buildArgv: TGrep in text mode with file operands; TAwk only
#                   in its `--posix` fallback; TSed never (TSed and TAwk strip
#                   the CR on the INPUT side). 0 by default and for the base
#   var  _toolErr   why a wrapper's `Create` found no GNU tool (ktool's text,
#                   set by `tutil._gnu`); '' = none, and always '' for the
#                   base. While `cmd` is empty, buildArgv's rc 2 line prints it
#   Create [CMD [ARG...]]   assigns EVERY var; ARGs become ${inst}_args
#   Destroy                 frees ${inst}_args and ${inst}_argv (§1.9)
#   buildArgv               virtual; fills ${inst}_argv; RESULT = count
#   addArg ARG...           append to ${inst}_args (the un-modelled-option hatch)
#   clearArgs               empty ${inst}_args
#   argv NAME               buildArgv, then COPY into the caller's array;
#                           RESULT = count; runs NOTHING
#   run                     execute in the FOREGROUND, stdout inherited
#   each CB                 TPipe.each    [-0] [-c] CB   -- "${argv[@]}"
#   toArray NAME            TPipe.toArray [-0] [-c] NAME -- "${argv[@]}"
#   toList INST             TPipe.toList  [-0] [-c] INST -- "${argv[@]}"
#   first                   TPipe.first   [-0] [-c]      -- "${argv[@]}"
#   count                   TPipe.count   [-0] [-c]      -- "${argv[@]}"
#   lastRc                  RESULT = _lastRc
#   mapRc RAW               virtual; RESULT = the normalised rc
#
# ---- Reserved member names (PLAN §1.2) -------------------------------------
# TUtil owns `cmd crlf nul _lastRc subshellOk _textMode _toolErr buildArgv
# addArg clearArgs argv run each toArray toList first count lastRc mapRc`; kklass
# owns `property call parent delete` on every instance. A DESCENDANT must never declare a `var` with any of
# those names: the method wrapper is generated after the property wrapper and
# wins silently (kklass.sh:911), so `obj.count = 5` would be accepted and
# discarded. The §7 wrappers use `lines`/`bytes`, never `count`/`first`.
#
# ---- Three per-instance arrays (PLAN §2.1) ---------------------------------
# `${inst}_args` (the caller's extras, persistent) and `${inst}_argv` (built,
# REBUILT on every run/sink) live next to kklass's `${inst}_data`, are created
# with `declare -g -a` in the constructor and are released by the destructor —
# kcl/README.md §1.9: an extra per-instance array is the unit's own
# responsibility. (`${inst}_paths` is TGrep's, from P2; its name is already
# refused as an output name here so the rule never changes under a caller.)
#
# ---- Return contract (kcl/README.md §1.1, §1.2) ----------------------------
# A direct call prints nothing and answers in RESULT; `$( )` prints the value
# once. `run` is the ONE deliberate deviation in this family: a stream member
# prints by definition, so `run`'s stdout is the TOOL's stdout, inherited
# untouched. rc 0 = the tool succeeded; rc 1 = it did not (silent, the raw
# status stays readable through `lastRc`); rc 2 = a malformed CALL (empty `cmd`,
# a bad output-array name) — one `kk.debug` line and NOTHING runs.
#
# Under `$( )` every mutation is lost with the subshell: `$(u.run)` captures the
# bytes but the instance's `_lastRc` is NOT updated — the line every kcl
# instance unit carries.
#
# ---- Traps this unit is written around (PLAN §2.2, §2.3, §6) ---------------
#  * An internal call to another member is `kk.call_silent "$__inst__" NAME …`,
#    NEVER `$this.NAME`. `$this.NAME` is a plain call of the instance's wrapper
#    (until kklass R2_P8 it was rewritten into `$__inst__.call NAME`); neither
#    form sets `__kk_return_silent`; the callee's `kk._return` then PRINTS
#    whenever the outer member runs under `$( )`, on the LHS of a pipe or inside
#    `<( )` — exactly the three positions `run` exists for (measured: `od -c <
#    <(v.run)` showed buildArgv's count and mapRc's value wrapped around the
#    tool's own output). `kk.call_silent` sets and restores the flag, keeps
#    RESULT, and still dispatches VIRTUALLY (kklass test 112).
#  * A `func` that must answer both RESULT and a non-zero rc ends with
#    `kk._return V; return N`: a func that fails WITHOUT kk._return leaves the
#    CALLER's RESULT (kklass rule S2, round 7 — before it, any explicit
#    `return` skipped the compiled func trailer), so a bare `RESULT=V; return N`
#    loses V.
#  * The constructor assigns EVERY declared var. kklass binds a property as a
#    nameref onto `${inst}_data[NAME]`; an unassigned one is an UNBOUND variable
#    under `set -u` (kklass.sh:363), and `.new` over a still-live instance does
#    not clear `_data`, so an unassigned var can also inherit the previous
#    instance's value.
#  * `"${argv[@]}" || rc=$?` in `run`, never bare: under `set -e` a failing
#    external command inside a member aborts the caller before `_lastRc` is
#    stored.
#  * `run` pre-checks `command -v -- "$cmd"` (a builtin, no fork). Without it
#    bash prints its own UNCONDITIONAL `command not found` line on stderr,
#    attributed to kklass.sh, which breaks §1.2's "stderr only under the
#    switch". Deliberately stricter than TPipe, which takes an arbitrary argv
#    and cannot know the command (tpipe PLAN §2.5); TUtil owns `cmd`.
#  * A boolean var is tested as `[[ "$x" == 1 ]]`, never `(( x ))`.
#  * `${inst}_argv` is rebuilt through a nameref (`local -n a=…; a=()`), never
#    with `unset "${inst}_argv[…]"`.
#  * No `$'…'` holding a control character inside a member body: `build`
#    re-creates every body from `declare -f` through `eval`, and a literal CR
#    does not survive that round trip (tpipe README §7 — a kklass-wide trap).
# ---------------------------------------------------------------------------
class TUtil
    public
        var  cmd
        var  crlf
        var  nul
        var  _lastRc
        var  subshellOk
        var  _textMode
        var  _toolErr
        constructor Create
        destructor  Destroy
        func buildArgv
        proc addArg
        proc clearArgs
        func argv
        proc run
        proc each
        func toArray
        func toList
        func first
        func count
        func lastRc
        func mapRc
end

# ===========================================================================
# Internal helpers (plain functions, never class members — `build` does not
# touch them, and they can be shared by a descendant in another file).
# ===========================================================================

# (The two out-name registries TUTIL_OUT_PREFIXES / TUTIL_OUT_SUFFIXES are
# declared by tutil._settings, at the top of this file.)

# The CR contract (README §3 "CRLF: one result on every platform", owner
# DL11, launch L2.7-C). In TEXT mode TGrep/TSed/TAwk deliver records WITHOUT
# the line-end CR on every platform, and the TOOL does not see that CR either
# where it can be arranged. The MSYS2 / Git-bash builds of grep, sed and gawk
# open their input in text mode and drop that CR themselves; the Cygwin builds
# (binary mounts, the default) and the Linux, BSD and macOS builds (GNU or not)
# keep it — measured on all three Windows runtimes. `__TUTIL_TOOLS_STRIP_CR`
# says which kind this platform has:
# 1 = the tool already did it, so the wrappers add NOTHING (no flag, no
# filter, no extra argv word — the Windows hot path is unchanged); 0 = the
# wrappers remove the CR themselves:
#   * TSed: a prelude `s/<CR>$//` before the script (the script never sees it);
#   * TAwk: `-v RS='\r?\n'` (the program never sees it);
#   * TGrep with no path operand: stdin goes through `tutil._crStdin` first;
#   * TGrep with file operands (grep has no input-side switch): the OUTPUT is
#     cleaned — `_textMode = 1`, the sinks' `TPipe -c` and `run`'s filter.
# Decided by tutil._settings (the settings hook at the top of this file: a
# runtime probe, so an image start decides it again), with no fork; a value
# set before the first load is kept, and the tests flip it per case to drive
# the other path. `$OSTYPE` cannot tell the runtimes apart (MSYS2 and Git-bash
# bash report `cygwin` too, MACHTYPE likewise), so on cygwin/msys the first
# word of /proc/version does: `CYGWIN_NT-…` is Cygwin, `MSYS_NT-…` /
# `MINGW64_NT-…` / … is MSYS2. An unreadable /proc/version keeps the MSYS
# answer (no CR prelude).
# The filter runs plain `command sed`, NOT ktool's GNU sed (launch L3.4, D-L34-8,
# rule C1): it is written for BSD and busybox sed too (raw CR, `-u` probed), and
# routing it through ktool would make TGrep and TAwk's `--posix` fallback need
# GNU sed besides their own tool.
# The filter script, `s/<CR>$//`, built here with a RAW carriage return: an
# ANSI-C quoted CR inside a member body does not survive `build` (trap 12), and
# BSD sed does not know the backslash-r escape. Under `LC_ALL=C` it strips
# exactly one CR at the end of every line — the same rule as `TPipe -c` per
# record (an unterminated last line included, and left unterminated). TSed
# uses the same global as the first expression of its prelude.
declare -g __TUTIL_CR_SED
printf -v __TUTIL_CR_SED 's/\r$//'

# tutil._keepsCr — rc 0 when this platform's grep/sed/gawk KEEP the line-end
# CR in text mode, i.e. when a wrapper has to act. Descendants call it from
# buildArgv.
tutil._keepsCr() {
    [[ "$__TUTIL_TOOLS_STRIP_CR" != 1 ]]
}

# tutil._textCr — rc 0 when THIS build's OUTPUT needs TUtil's CR strip: the
# descendant asked for it (`_textMode == 1`), the records are lines
# (`nul != 1` — a NUL record is not a line, and its CRs stay the tool's), and
# this platform's tool keeps the CR. Reads the member frame's `_textMode` and
# `nul` through dynamic scoping, as `tutil._prep` reads `crlf`.
tutil._textCr() {
    [[ "$_textMode" == 1 && "$nul" != 1 && "$__TUTIL_TOOLS_STRIP_CR" != 1 ]]
}

# tutil._sedOpts — fills the global `__TUTIL_SED_OPTS` once per process: `-u`
# (unbuffered) when this platform's sed takes it (GNU and FreeBSD do), so a
# filter in the middle of `tail -f … | g.run` still streams line by line;
# empty otherwise (then the filter adds block-buffering latency). One probe
# fork, on first use of a filter only — never at load, never on cygwin/msys.
# Every sed of the filter runs in the C locale: an `LC_ALL=C` prefix, or —
# under a readonly LC_ALL, where a prefix prints "readonly variable" and
# ends a `set -e` shell — `env LC_ALL=C sed` (env execs sed: no fork more).
tutil._sedOpts() {
    if [[ -n ${__TUTIL_SED_OPTS_DONE+x} ]]; then
        return 0
    fi
    declare -ga __TUTIL_SED_OPTS=()
    if [[ ${LC_ALL[@]@a} != *r* ]]; then
        if LC_ALL=C command sed -u -e '' </dev/null >/dev/null 2>&1; then __TUTIL_SED_OPTS=( -u ); fi
    elif command env LC_ALL=C sed -u -e '' </dev/null >/dev/null 2>&1; then
        __TUTIL_SED_OPTS=( -u )
    fi
    declare -g __TUTIL_SED_OPTS_DONE=1
    return 0
}

# tutil._crStdin CMD [ARG...] — run CMD with the caller's stdin passed through
# the CR filter first (`sed s/<CR>$// | CMD …`), so the tool reads LF lines as
# on cygwin/msys. TGrep puts it in front of its argv when it reads stdin on a
# platform whose grep keeps the CR. rc = CMD's status (PIPESTATUS[1]); a filter
# that failed for any reason other than SIGPIPE (141, CMD stopped reading) is
# one `kk.debug` line, and rc 2 when CMD itself succeeded.
tutil._crStdin() {
    local -a __tu_ps=()
    tutil._sedOpts
    if [[ ${LC_ALL[@]@a} != *r* ]]; then
        LC_ALL=C command sed "${__TUTIL_SED_OPTS[@]}" -e "$__TUTIL_CR_SED" | "$@" \
            && __tu_ps=( "${PIPESTATUS[@]}" ) || __tu_ps=( "${PIPESTATUS[@]}" )
    else
        command env LC_ALL=C sed "${__TUTIL_SED_OPTS[@]}" -e "$__TUTIL_CR_SED" | "$@" \
            && __tu_ps=( "${PIPESTATUS[@]}" ) || __tu_ps=( "${PIPESTATUS[@]}" )
    fi
    if [[ "${__tu_ps[0]}" != 0 && "${__tu_ps[0]}" != 141 ]]; then
        kk.debug "Error: tutil._crStdin: the CR filter (sed) exited ${__tu_ps[0]}"
        if [[ "${__tu_ps[1]}" == 0 ]]; then
            return 2
        fi
    fi
    return "${__tu_ps[1]}"
}

# tutil._badOut NAME — rc 0 when NAME must NOT be used as an output array,
# rc 1 when it is usable. The shape is `TQueueStack._outName`
# (tqueuestack.sh:189) with the polarity the name states and with one
# difference: the CALLER converts the refusal to rc 2 (kcl/README.md §1.2
# reserves rc 2 for a malformed call; that helper answers rc 1 and its caller
# does the same conversion).
#
# Four checks, in this order:
#   0a. the REGISTRY'S OWN NAME is refused outright. Measured (tfind PLAN §8,
#       blocker 1): one `u.argv TUTIL_OUT_PREFIXES` replaced the registry with
#       that call's argv, and from then on every `__tu_`/`__tg_`/… name was
#       fillable process-wide. It is the one name whose refusal cannot be
#       expressed by the registry itself.
#   0b. FAIL CLOSED. bash >= 4.4 does not even fault `"${arr[@]}"` on an unset
#       array under `set -u`, and `kk._outName NAME` with no prefixes accepts
#       everything — so an empty, unset or non-indexed-array registry would
#       silently refuse NOTHING. It refuses EVERYTHING instead. `${x@a}` on a
#       name with no attributes is itself a `nounset` fault, and a fault is not
#       a refusal, so the attribute is read with `nounset` off for this frame
#       only (`local -` restores every option on return).
#   1. `kk._outName NAME "${TUTIL_OUT_PREFIXES[@]}"` — the §1.7 core: identifier
#      shape, the kklass reserved set (`this __inst__ __class__ RESULT REPLY IFS
#      state`), the `__kk_`/`__KK_` space, the receiving instance's own
#      `_data`/`_class`/`_items`, and EVERY local prefix in this family. They
#      are all passed here, in the base, because bash scopes locals DYNAMICALLY:
#      a caller array named `__tu_v`, `__tg_p`, `__th_v`, `__tt_p` or `__tfd_v`
#      would bind the scratch nameref of whichever wrapper is running, and the
#      wrappers share these member bodies by inheritance.
#   2. the extra per-instance arrays this family keeps beyond the kklass three,
#      read from the SECOND registry, `TUTIL_OUT_SUFFIXES` (`_args`, `_argv`,
#      the descendants' `_paths`, tsed's `_exprs _rfrom _rto _rflags`):
#      `${inst}${suffix}` is
#      refused for every suffix. Filling one of those would hand the caller the
#      instance's own storage and then let the next `buildArgv` overwrite it —
#      or, for `_exprs`, turn the records into the next run's script.
#      Guards 0a and 0b apply to this registry exactly as to the prefix one:
#      its own name is refused, and an empty, unset or non-indexed-array
#      suffix registry refuses EVERY name.
tutil._badOut() {
    local __tu_n="${1:-}" __tu_i="${__inst__:-}"
    if [[ "$__tu_n" == "TUTIL_OUT_PREFIXES" || "$__tu_n" == "TUTIL_OUT_SUFFIXES" ]]; then
        return 0
    fi
    local -                         # shell options are restored on return
    set +u
    if [[ "${TUTIL_OUT_PREFIXES@a}" != *a* || "${TUTIL_OUT_SUFFIXES@a}" != *a* ]]; then
        return 0
    fi
    local -a __tu_pf=()
    __tu_pf=( "${TUTIL_OUT_PREFIXES[@]}" )
    local -a __tu_sf=()
    __tu_sf=( "${TUTIL_OUT_SUFFIXES[@]}" )
    if (( ${#__tu_pf[@]} == 0 || ${#__tu_sf[@]} == 0 )); then
        return 0
    fi
    if ! kk._outName "$__tu_n" "${__tu_pf[@]}"; then
        return 0
    fi
    if [[ -n "$__tu_i" ]]; then
        local __tu_s
        for __tu_s in "${__tu_sf[@]}"; do
            if [[ -n "$__tu_s" && "$__tu_n" == "${__tu_i}${__tu_s}" ]]; then
                return 0
            fi
        done
    fi
    return 1
}

# tutil._prep MEMBER — the prologue every sink runs before it hands the argv to
# TPipe. It is the `run` prologue (PLAN §2.3) with the flag words added, in one
# place instead of five copies, so `each` and the four `func` sinks cannot drift
# apart and a descendant inherits ONE order.
#
#   1. `buildArgv` through `kk.call_silent` — VIRTUAL (a TGrep override runs),
#      and silent, so the callee's `kk._return` cannot print when the sink is
#      under `$( )` / `|` / `<( )`. Its rc is passed straight back: the base
#      answers 2 for an empty `cmd`, and nothing may run after it.
#   2. `command -v -- "$cmd"` (a builtin, no fork). A missing command is
#      `_lastRc=127` + ONE `kk.debug` line + rc 1, and NOTHING runs — without it
#      bash prints its own unconditional `command not found`, attributed to
#      kklass.sh. TPipe deliberately does not pre-check (it takes an arbitrary
#      argv); TUtil owns `cmd`, so it can. `_lastRc` IS updated here: the call
#      was well formed, it simply could not be executed.
#   3. the TPipe flag words, from the three properties: `nul == 1` -> `-0`,
#      `crlf == 1` -> `-c`, `subshellOk == 1` -> `-s`. `-c` is ALSO added for
#      the CR contract (`tutil._textCr`: the descendant asked for the output
#      strip, the records are lines — `nul != 1` — and this platform's tool
#      keeps the CR; README §3). One `-c` covers both reasons: TPipe strips
#      exactly one CR either way. The words go into
#      the caller's `__tu_fl` ARRAY, never into an expansion-built option word (`${nul:+-0}`
#      is re-split by the caller's IFS — the bug tpipe PLAN §2.3 records).
#      Booleans are compared as strings: `(( nul ))` on a non-numeric property
#      is 0 in silence, or an arithmetic injection.
#
#      `subshellOk` is the object-style spelling of TPipe's `-s` (D6 final Q9)
#      and does nothing but silence TPipe's subshell warning for this
#      instance's sinks. The dynamically scoped `KK_SUBSHELL_OK=1` is the same
#      switch for one call or one block and needs no code here at all: it
#      reaches TPipe straight through this frame.
#
# `$cmd`, `$nul`, `$crlf`, `$_lastRc` and `$__inst__` are the member frame's
# namerefs/locals, reached through bash's DYNAMIC scoping exactly as the
# `tpipe._*` helpers reach their caller's `__tpi_*` — the assignment to
# `_lastRc` therefore writes through the property nameref into
# `${inst}_data[_lastRc]`. The single OUT parameter is `__tu_fl`, which the
# caller must have declared.
#
# rc 0 = ready to delegate; rc 1 = the command does not exist (diagnostic and
# `_lastRc` already done); anything else = buildArgv's own rc (2 for the base).
tutil._prep() {
    local __tu_m="$1" __tu_rc=0
    kk.call_silent "$__inst__" buildArgv || __tu_rc=$?
    if [[ "$__tu_rc" != "0" ]]; then
        return "$__tu_rc"
    fi
    if ! command -v -- "$cmd" >/dev/null 2>&1; then
        _lastRc=127
        kk.debug "Error: TUtil.$__tu_m: command not found: '$cmd'"
        return 1
    fi
    __tu_fl=()
    if [[ "$nul" == 1 ]]; then
        __tu_fl+=( -0 )
    fi
    if [[ "$crlf" == 1 ]]; then
        __tu_fl+=( -c )
    elif tutil._textCr; then
        __tu_fl+=( -c )
    fi
    if [[ "$subshellOk" == 1 ]]; then
        __tu_fl+=( -s )
    fi
    return 0
}

# tutil._gnu FAMILY — called by a wrapper's Create right after
# `parent.constructor` (launch L3.4, design L3_4_design.md G1, G5): `cmd` = the
# absolute path of a GNU FAMILY (`ktool.gnu`: sed awk grep find head tail; the
# override KCL_GNU_<FAMILY> first), `_toolErr` = ''. With none, `cmd` = '' and
# `_toolErr` = ktool's reason (`no GNU sed: …; FreeBSD: pkg install gsed`, or
# ktool's rc 2 text for an unknown FAMILY) — creation still succeeds (D-L34-3):
# the instance is disarmed, and the first `run`/sink/`argv` answers rc 2 with
# that text from buildArgv's `cmd`-empty branch (N2). rc 0 always, prints
# nothing; RESULT is left set (the path, or the error text). Writes the member frame's `cmd`/`_toolErr` by dynamic scoping (as
# `tutil._prep` writes `_lastRc`). The answer is frozen in `cmd` (G6): a later
# PATH or KCL_GNU_<FAMILY> change reaches the next `.new`, not this instance;
# a `cmd` the caller sets afterwards is used verbatim (G7). The generic
# `TUtil.new u CMD …` never calls it (C2): its `cmd` is what the caller gave.
tutil._gnu() {
    if ktool.gnu "${1-}"; then
        cmd=$RESULT
        _toolErr=''
    else
        ktool.lastError
        cmd=''
        _toolErr=$RESULT
    fi
    return 0
}

# ===========================================================================
# Members
# ===========================================================================

# Create [CMD [ARG...]] — PLAN §2.1.
#
# EVERY declared var is assigned here, no exception (see the header trap list).
# The two per-instance arrays are created with `declare -g -a` so they are real
# globals next to `${inst}_data`, and filled through a nameref: the constructor
# arguments reach this body verbatim, `--format=%H` and a word with a space
# included, because kklass forwards `.new`'s tail unchanged.
TUtil.Create() {
    cmd="${1:-}"
    crlf=0
    nul=0
    _lastRc=-1
    subshellOk=0
    _textMode=0
    _toolErr=''
    declare -ga "${__inst__}_args=()"
    declare -ga "${__inst__}_argv=()"
    local -n __tu_a="${__inst__}_args"
    __tu_a=( "${@:2}" )
    return 0
}

# Destroy — release the two arrays this unit created (kcl/README.md §1.9).
# WHOLE-array unset through the plain names: `unset "${inst}_argv[…]"` (the
# indexed form in double quotes) is the G2-01 trap and is never used here.
# `unset -v` on a name that does not exist is rc 0, so a half-built instance
# tears down cleanly too.
TUtil.Destroy() {
    unset -v "${__inst__}_args" "${__inst__}_argv"
    return 0
}

# buildArgv — VIRTUAL by kklass default, and the single truth about what will
# run: `run` and every P1 sink call it first, and it is the DESCENDANT's
# override that runs. The base builds `cmd` + the caller's extras.
#
# RESULT = the number of words; rc 2 with RESULT='' when `cmd` is empty, and
# then the caller runs NOTHING. The one `kk.debug` line is `_toolErr` when a
# wrapper's `tutil._gnu` found no GNU tool, else "cmd is empty" (N2; every
# descendant's buildArgv carries the same `${_toolErr:-…}` line).
TUtil.buildArgv() {
    local -n __tu_v="${__inst__}_argv"
    __tu_v=()
    if [[ -z "$cmd" ]]; then
        kk.debug "Error: TUtil.buildArgv: ${_toolErr:-cmd is empty; there is nothing to run}"
        kk._return ""
        return 2
    fi
    local -n __tu_a="${__inst__}_args"
    __tu_v=( "$cmd" "${__tu_a[@]}" )
    kk._return "${#__tu_v[@]}"
    return 0
}

# addArg ARG... — append to the persistent extras. This is the documented
# escape hatch for options a wrapper does not model; the words are passed to the
# tool VERBATIM, never re-split and never expanded. No arguments is a no-op.
TUtil.addArg() {
    local -n __tu_a="${__inst__}_args"
    __tu_a+=( "$@" )
    return 0
}

# clearArgs — empty the extras (the built argv is rebuilt on the next call).
TUtil.clearArgs() {
    local -n __tu_a="${__inst__}_args"
    __tu_a=()
    return 0
}

# argv NAME — build the argv and COPY it into the caller's array; RESULT = the
# count. This member RUNS NOTHING: it is how a wrapper's option set is pinned by
# comparing an array instead of executing the tool.
#
# Order (kcl/README.md §1.7): the name is validated BEFORE any nameref is bound
# — `local -n out="$1"` on a bad name prints a bash diagnostic and still returns
# 0 — and `buildArgv` is reached through `kk.call_silent`, which dispatches
# virtually without letting the callee's `kk._return` print under `$( )`.
TUtil.argv() {
    if tutil._badOut "${1:-}"; then
        kk.debug "Error: TUtil.argv: bad output array name '${1:-}'"
        kk._return ""
        return 2
    fi
    local __tu_rc=0
    kk.call_silent "$__inst__" buildArgv || __tu_rc=$?
    if [[ "$__tu_rc" != "0" ]]; then
        kk._return ""
        return "$__tu_rc"
    fi
    local -n __tu_out="$1"
    local -n __tu_v="${__inst__}_argv"
    __tu_out=( "${__tu_v[@]}" )
    kk._return "${#__tu_out[@]}"
    return 0
}

# run — execute the built argv in the FOREGROUND with stdout INHERITED.
#
# PLAN §2.3, in order:
#   1. `buildArgv` (virtual, silent). rc 2 -> return 2, nothing runs.
#   2. `command -v -- "$cmd"`, a builtin with no fork: a missing command is
#      rc 1 + `_lastRc=127` + ONE `kk.debug` line, and nothing runs — otherwise
#      bash prints its own unconditional `command not found` on stderr.
#   3. `"${argv[@]}" || rc=$?` — NEVER bare, or a `set -e` caller dies before
#      `_lastRc` is stored.
#   4. the raw status into the PER-INSTANCE `_lastRc` (two wrappers may
#      interleave), then `mapRc` (virtual, silent) decides the member's own rc.
#
# The CR contract (`tutil._textCr`, README §3): when the descendant asked for
# the OUTPUT strip (`_textMode == 1`, today TGrep with file operands and TAwk's
# `--posix` fallback) on a platform whose tool keeps the line-end CR, the
# tool's stdout goes through `LC_ALL=C sed [-u] 's/<CR>$//'` — one CR off the
# end of every line, nothing else touched — and the tool's OWN status is taken
# from `PIPESTATUS[0]`. A filter that failed for any reason other than SIGPIPE
# (141: the caller stopped reading) is not silent: one `kk.debug` line, and the
# raw status becomes 2 when the tool itself succeeded (then `mapRc` decides).
# The `&& … || …` list keeps a failing pipeline out of a `set -e` caller's
# reach exactly as the `|| rc=$?` form does. On cygwin/msys, and for every
# other build, the argv runs directly as before.
#
# `run` is a `proc`: it has no return channel, and its stdout is the tool's.
TUtil.run() {
    local __tu_rc=0
    kk.call_silent "$__inst__" buildArgv || __tu_rc=$?
    if [[ "$__tu_rc" != "0" ]]; then
        return "$__tu_rc"
    fi
    if ! command -v -- "$cmd" >/dev/null 2>&1; then
        _lastRc=127
        kk.debug "Error: TUtil.run: command not found: '$cmd'"
        return 1
    fi
    local -n __tu_v="${__inst__}_argv"
    __tu_rc=0
    if tutil._textCr; then
        local -a __tu_ps=()
        tutil._sedOpts
        if [[ ${LC_ALL[@]@a} != *r* ]]; then
            "${__tu_v[@]}" | LC_ALL=C command sed "${__TUTIL_SED_OPTS[@]}" -e "$__TUTIL_CR_SED" \
                && __tu_ps=( "${PIPESTATUS[@]}" ) || __tu_ps=( "${PIPESTATUS[@]}" )
        else
            "${__tu_v[@]}" | command env LC_ALL=C sed "${__TUTIL_SED_OPTS[@]}" -e "$__TUTIL_CR_SED" \
                && __tu_ps=( "${PIPESTATUS[@]}" ) || __tu_ps=( "${PIPESTATUS[@]}" )
        fi
        __tu_rc="${__tu_ps[0]}"
        if [[ "${__tu_ps[1]}" != 0 && "${__tu_ps[1]}" != 141 ]]; then
            kk.debug "Error: TUtil.run: the CR filter (sed) exited ${__tu_ps[1]}"
            if [[ "$__tu_rc" == 0 ]]; then
                __tu_rc=2
            fi
        fi
    else
        "${__tu_v[@]}" || __tu_rc=$?
    fi
    _lastRc="$__tu_rc"
    kk.call_silent "$__inst__" mapRc "$_lastRc"
    return "$RESULT"
}

# lastRc — the RAW exit status of the last run/sink; -1 until one ran. The raw
# status is what tells `no match` (grep 1) from `bad regex` (grep 2) apart after
# `mapRc` has flattened both to the kcl rc 1.
TUtil.lastRc() {
    kk._return "$_lastRc"
    return 0
}

# mapRc RAW — VIRTUAL. The one policy, and the one override point: a descendant
# that knows its tool's rc table replaces this body (TGrep: 1 = "no match", an
# answer, silent; >= 2 = a real error with a diagnostic).
#
# Base table: 0 -> 0; 127 -> 1 with one `kk.debug` line; anything else -> 1,
# silent. It is a MAPPER, not a sink: it answers through RESULT with rc 0, and
# the caller uses that value as its own exit status.
TUtil.mapRc() {
    local __tu_raw="${1:-}"
    if [[ "$__tu_raw" == "0" ]]; then
        kk._return "0"
        return 0
    fi
    if [[ "$__tu_raw" == "127" ]]; then
        kk.debug "Error: TUtil.mapRc: command not found (raw rc 127)"
    fi
    kk._return "1"
    return 0
}

# ===========================================================================
# The five sinks (PLAN §2.3, §2.4)
#
# A sink is the wrapper AS A PRODUCER: it builds the argv, then hands it to
# TPipe's `--` form, which reads the records in THIS shell (never in the
# subshell a real `|` would create) so a callback keeps its object's state. The
# whole body of each of the five is
#
#     tutil._prep NAME                     # buildArgv + pre-check + flag words
#     TPipe.<sink> "${__tu_fl[@]}" [OP] -- "${argv[@]}"
#     <the ordered tail>
#
# and TPipe owns the OPERAND rules — `CB` must be a function, `NAME` must be a
# fillable output array, `INST` must have an `.Add` — so they are not repeated
# here (the one thing TPipe cannot know is this family's own local prefixes and
# extra arrays; `toArray` adds that check, see its body).
#
# ---- The ordered tail, and why the order is not negotiable ----------------
# A `func` that fails without kk._return gets the CALLER's RESULT back from the
# kklass dispatcher (rule S2, kklass round 7; before it, any explicit `return`
# skipped the compiled func trailer and did the same, also for rc 0). A `func`
# that must answer both a value and a non-zero rc has exactly one spelling: `kk._return V; return N`, with V captured BEFORE
# anything else can overwrite RESULT. Hence:
#
#     TPipe.<sink> …          || __tu_prc=$?   # never bare: a non-zero rc here
#     local __tu_n="$RESULT"                   #   is normal, and `set -e` would
#     [[ rc == 2 ]] && kk._return ""; return 2 #   abort the caller
#     TPipe.lastRc; _lastRc="$RESULT"
#     [[ rc == 0 ]] && kk._return "$__tu_n"; return 0      # the consumer-stop
#     kk.call_silent … mapRc "$_lastRc"                    # case: NO mapRc
#     kk._return "$__tu_n"; return "$__tu_m"
#
#   * RESULT is saved IMMEDIATELY after the TPipe call — `TPipe.lastRc` and
#     `mapRc` both overwrite it.
#   * rc 2 from TPipe is a malformed CALL: nothing ran, so `_lastRc` is left
#     exactly as it was (a fresh instance still reads -1) and RESULT is ''.
#   * rc 0 from TPipe ALSO covers "the callback called TPipe.stop": the producer
#     was killed, so its raw rc is 141/143 and mapping it would turn the
#     consumer's success into rc 1. `mapRc` is applied only when TPipe itself
#     answered non-zero (PLAN §2.4).
#   * `first` is the exception to the last line: TPipe answering 1 means "there
#     was no record", which is `first`'s OWN answer and does not depend on what
#     the producer's status turned out to be. `mapRc` is still called there, for
#     its diagnostic side effect, but its value is discarded — see that body.
#
# ---- RESULT under `$( )`: `local __TPIPE_QUIET=1` -------------------------
# `tpipe._ret` prints TPipe's RESULT whenever `BASH_SUBSHELL > 0`, which is
# right for a caller that IS the answer and wrong for one that COMPOSES: the
# sink's own `kk._return` would print the same value a second time, and
# `$(u.count)` measured as `22`. `kk.call_silent` cannot help — `tpipe._ret`
# does not know `__kk_return_silent`, and kklass's thin static dispatcher sets
# that flag to 1 for every static body anyway, so it could not be reused.
#
# TPipe therefore carries a dedicated, DYNAMICALLY SCOPED opt-out (tpipe
# README §7): a composing caller declares `local __TPIPE_QUIET=1` in its own
# frame and the setting reaches the sink and ends with the frame, exactly as
# `local __TPIPE_STOP` does. ALL FIVE sinks declare it, `each` included, and no
# TPipe call here is redirected:
#
#   * `$(u.count)` prints `2` once — the member's own value, not TPipe's;
#   * `u.each cb | cat` carries ONLY what `cb` printed (a `>/dev/null` here
#     would have swallowed that, and a redirect on `each` was never possible);
#   * `$(u.toList l)` still shows whatever a printing `.Add` writes;
#   * `TPipe.lastRc`, our own bookkeeping, never reaches the stream either.
#
# The one consequence of dynamic scoping: a CALLBACK invoked by one of these
# sinks also sees the 1, so a callback that itself captures a sink
# (`x=$(TPipe.count -- …)`) must declare `local __TPIPE_QUIET=0` first.
# ===========================================================================

# each CB — call `CB RECORD` once per record, IN THIS SHELL.
#
# A `proc`: the record count is TPipe's RESULT, but the kklass dispatcher restores the
# CALLER's RESULT when a body never calls `kk._return`, so `each` answers with
# its rc ALONE. Use `count` (or `toArray` and `${#arr[@]}`) when the number
# matters.
TUtil.each() {
    local -a __tu_fl=()
    local __TPIPE_QUIET=1
    local __tu_rc=0
    tutil._prep each || __tu_rc=$?
    if [[ "$__tu_rc" != "0" ]]; then
        return "$__tu_rc"
    fi
    local -n __tu_v="${__inst__}_argv"
    local __tu_prc=0
    TPipe.each "${__tu_fl[@]}" "${1:-}" -- "${__tu_v[@]}" || __tu_prc=$?
    if [[ "$__tu_prc" == "2" ]]; then
        return 2
    fi
    TPipe.lastRc
    _lastRc="$RESULT"
    if [[ "$__tu_prc" == "0" ]]; then
        return 0
    fi
    kk.call_silent "$__inst__" mapRc "$_lastRc"
    return "$RESULT"
}

# toArray NAME — REPLACE the caller's array with the records; RESULT = how many.
#
# The out-name is checked HERE as well as in TPipe, and the two checks do not
# overlap: `tpipe._isOutArr` knows kklass's reserved set and its own
# `__tpi_`/`__TPIPE_` space, but it cannot know that `__tu_v` is the nameref
# this very body holds on `${inst}_argv`, or that `${inst}_args`/`_argv` are the
# instance's own storage. Without this line `u.toArray __tu_v -- cmd` mapfiles
# the records straight into the instance's argv and the caller's array stays
# empty while RESULT reports a healthy count — the silent-loss class kcl
# README §1.7 exists to prevent. It runs FIRST, before `buildArgv`, so a refused
# call has still run nothing at all.
TUtil.toArray() {
    if tutil._badOut "${1:-}"; then
        kk.debug "Error: TUtil.toArray: bad output array name '${1:-}'"
        kk._return ""
        return 2
    fi
    local -a __tu_fl=()
    local __TPIPE_QUIET=1
    local __tu_rc=0
    tutil._prep toArray || __tu_rc=$?
    if [[ "$__tu_rc" != "0" ]]; then
        kk._return ""
        return "$__tu_rc"
    fi
    local -n __tu_v="${__inst__}_argv"
    local __tu_prc=0
    TPipe.toArray "${__tu_fl[@]}" "$1" -- "${__tu_v[@]}" || __tu_prc=$?
    local __tu_n="$RESULT"
    if [[ "$__tu_prc" == "2" ]]; then
        kk._return ""
        return 2
    fi
    TPipe.lastRc
    _lastRc="$RESULT"
    if [[ "$__tu_prc" == "0" ]]; then
        kk._return "$__tu_n"
        return 0
    fi
    kk.call_silent "$__inst__" mapRc "$_lastRc"
    local __tu_m="$RESULT"
    kk._return "$__tu_n"
    return "$__tu_m"
}

# toList INST — call `INST.Add RECORD` per record; RESULT = records OFFERED.
#
# Duck-typed by TPipe: anything with an `.Add` qualifies, and `.Add`'s own exit
# status is ignored (THashSet.Add answers 1 for a duplicate, TStringList.Add
# does under `dupError`), so RESULT counts what was offered, not what the list
# chose to keep.
TUtil.toList() {
    local -a __tu_fl=()
    local __TPIPE_QUIET=1
    local __tu_rc=0
    tutil._prep toList || __tu_rc=$?
    if [[ "$__tu_rc" != "0" ]]; then
        kk._return ""
        return "$__tu_rc"
    fi
    local -n __tu_v="${__inst__}_argv"
    local __tu_prc=0
    TPipe.toList "${__tu_fl[@]}" "${1:-}" -- "${__tu_v[@]}" || __tu_prc=$?
    local __tu_n="$RESULT"
    if [[ "$__tu_prc" == "2" ]]; then
        kk._return ""
        return 2
    fi
    TPipe.lastRc
    _lastRc="$RESULT"
    if [[ "$__tu_prc" == "0" ]]; then
        kk._return "$__tu_n"
        return 0
    fi
    kk.call_silent "$__inst__" mapRc "$_lastRc"
    local __tu_m="$RESULT"
    kk._return "$__tu_n"
    return "$__tu_m"
}

# first — RESULT = the FIRST record, then the producer is stopped.
#
# The one sink whose RESULT is a record and not a count, and the one whose rc is
# not `mapRc`'s. A record that was read puts TPipe on its consumer-stop path, so
# TPipe answers rc 0 and the producer's 141/143 never reaches `mapRc`. TPipe
# answering rc 1 means "there was NO record", and that is this member's answer
# too — rc 1 with RESULT='' — whatever the producer's status turned out to be: a
# `grep` that matched nothing (raw 1) and a tool that succeeded silently (raw 0)
# are the same question answered the same way, and `count` is the member to ask
# when the question is "how many". `mapRc` is still CALLED on that path, because
# a descendant's override is where a real tool error gets its `kk.debug` line
# (TGrep: raw >= 2), but its value is discarded.
TUtil.first() {
    local -a __tu_fl=()
    local __TPIPE_QUIET=1
    local __tu_rc=0
    tutil._prep first || __tu_rc=$?
    if [[ "$__tu_rc" != "0" ]]; then
        kk._return ""
        return "$__tu_rc"
    fi
    local -n __tu_v="${__inst__}_argv"
    local __tu_prc=0
    TPipe.first "${__tu_fl[@]}" -- "${__tu_v[@]}" || __tu_prc=$?
    local __tu_n="$RESULT"
    if [[ "$__tu_prc" == "2" ]]; then
        kk._return ""
        return 2
    fi
    TPipe.lastRc
    _lastRc="$RESULT"
    if [[ "$__tu_prc" == "0" ]]; then
        kk._return "$__tu_n"
        return 0
    fi
    # No record. `mapRc` runs for its diagnostic only — the rc below is 1
    # because `first` has no answer, not because the tool failed.
    kk.call_silent "$__inst__" mapRc "$_lastRc"
    kk._return ""
    return 1
}

# count — RESULT = the number of records. No callback, nothing to stop.
TUtil.count() {
    local -a __tu_fl=()
    local __TPIPE_QUIET=1
    local __tu_rc=0
    tutil._prep count || __tu_rc=$?
    if [[ "$__tu_rc" != "0" ]]; then
        kk._return ""
        return "$__tu_rc"
    fi
    local -n __tu_v="${__inst__}_argv"
    local __tu_prc=0
    TPipe.count "${__tu_fl[@]}" -- "${__tu_v[@]}" || __tu_prc=$?
    local __tu_n="$RESULT"
    if [[ "$__tu_prc" == "2" ]]; then
        kk._return ""
        return 2
    fi
    TPipe.lastRc
    _lastRc="$RESULT"
    if [[ "$__tu_prc" == "0" ]]; then
        kk._return "$__tu_n"
        return 0
    fi
    kk.call_silent "$__inst__" mapRc "$_lastRc"
    local __tu_m="$RESULT"
    kk._return "$__tu_n"
    return "$__tu_m"
}

# Finalize: extract the bodies above into the `TUtil` class and generate the
# per-instance wrappers.
build TUtil
