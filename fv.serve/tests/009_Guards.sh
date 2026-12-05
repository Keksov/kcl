#!/usr/bin/env bash
# 009_Guards.sh - the command bin/fvserve (P5_DESIGN.md P5-2, P5-13, P5-16,
# §3, §7, §8 row 009; stage 5b-4). The test shell has no terminal;
# FV_TTY=$TMP/none/tty (a folder that does not exist) makes that sure:
#   * the guards run BEFORE the load: a copy of bin/fvserve in a fake kbool
#     tree whose kbool.sh only leaves a marker (no terminal, TERM dumb,
#     stdin / stdout / --in / --out a terminal — /dev/ptmx's master is one,
#     SKIP where it is not —, --in / --out missing, unreadable or a closed
#     &N, --in without a value, --help / --version: no marker; --fv-headless,
#     FV_APP_HEADLESS=1, FVSERVE_FORCE=1: the marker); --out never created;
#     an option's value is not read as --in;
#   * --help / --version: the text, rc 0, a failed write not 0;
#   * the real command: a headless session through stdin / stdout (hello …
#     bye, rc 0; stdin's end: bye eof; a hello mismatch: rc 2; a bad option
#     after the load: 255), --in / --out as files, as inherited fds (&N), as
#     named FIFOs (mkfifo; under timeout; SKIP: ENV where missing) — F-P5-3:
#     the server's checks dup the fd;
#   * the net (P5-16): the test hook __FVS_TARITH=1 forces an arithmetic
#     error inside main: rc 70, `error 0 internal …` and `bye error` last;
#     stdout closed: still 70 (the write's failure ignored). The pty half
#     (stty -g equal) is 010's (5b-5);
#   * the bash-3.2-safe prologue (as fv.dlg's 009): parses under bash
#     --posix -n, nothing bash 3.2 lacks, old bash / sh / POSIX mode → one
#     line and 255.

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fvserve_testlib.sh"
fvsv_init "$(basename "$0" .sh)" "$@"
TMP=$FVW_TMP
ROOT="$(cd "$FVSV_TESTS_DIR/../../.." && pwd)"
CMD=$ROOT/bin/fvserve
NOTTY=$TMP/none/tty
export FV_TTY=$NOTTY
H='hello⇥fvserve⇥1⇥80⇥24'
printf 'sync\nquit\n' > "$TMP/q.cmds"
printf 'sync\n' > "$TMP/eof.cmds"
# a master of /dev/ptmx is a terminal ([[ -t ]]) on Linux, macOS and the
# three Windows runtimes: stdin / stdout "a terminal" without a live one
PTY=0
# (2>/dev/null first: FreeBSD refuses the open — "Operation not supported" —
# and a redirection's error is printed before the later redirections apply)
if { [[ -t 3 ]]; } 2>/dev/null 3<>/dev/ptmx; then PTY=1; fi

# lines FILE -> R_OUT: its lines joined by '|' (TAB shown as ⇥)
lines() {
    local l
    R_OUT=''
    while IFS= read -r l; do R_OUT+=${R_OUT:+|}${l//$'\t'/⇥}; done < "$1"
}
# run [ENV=V...] -- ARG... : bin/fvserve in a child (stdin from $RIN,
# default q.cmds); R_RC, R_OUT (the lines), R_ERR (the bytes)
RIN=$TMP/q.cmds
run() {
    local -a env=() to=()
    while (( $# )) && [ "$1" != -- ]; do env+=("$1"); shift; done
    shift
    if kt_need_timeout; then to=("$KT_TIMEOUT" -k 5 60); fi
    "${to[@]}" env "${env[@]}" "$BASH" "$CMD" "$@" <"$RIN" >"$TMP/r.out" 2>"$TMP/r.err"
    R_RC=$?
    lines "$TMP/r.out"
    R_ERR=''
    { IFS= read -r -d '' R_ERR || :; } < "$TMP/r.err"
}

# ---- the fake tree: bin/fvserve's copy, a kbool.sh that marks and fails ----
FAKE=$TMP/fake
mkdir -p "$FAKE/bin" "$FAKE/kcl/fv.serve"
cp "$CMD" "$FAKE/bin/fvserve"
: > "$FAKE/kcl/fv.serve/fv.serve.sh"
printf ': > "%s/loaded"\nreturn 3\n' "$FAKE" > "$FAKE/kbool.sh"
# fake [ENV=V...] -- ARG... : the copy in a child (stdin q.cmds unless the
# call redirects); F_RC, F_ERR, F_OUT, F_LOAD (1 = kbool.sh was sourced)
fake() {
    local -a env=()
    while (( $# )) && [ "$1" != -- ]; do env+=("$1"); shift; done
    shift
    rm -f "$FAKE/loaded"
    env "${env[@]}" "$BASH" "$FAKE/bin/fvserve" "$@" >"${FOUT:-$TMP/f.out}" 2>"$TMP/f.err"
    F_RC=$? F_LOAD=0 F_OUT='' F_ERR=''
    if [[ -e $FAKE/loaded ]]; then F_LOAD=1; fi
    if [[ -z ${FOUT-} ]]; then { IFS= read -r -d '' F_OUT || :; } < "$TMP/f.out"; fi
    { IFS= read -r -d '' F_ERR || :; } < "$TMP/f.err"
}
LOADFAIL="fvserve: cannot load kbool fv.serve ($FAKE/bin/../kbool.sh)"$'\n'

kt_test_section "009: the guards run before the load"

fake -- < "$TMP/q.cmds"
kt_test_start "no terminal (FV_TTY in a missing folder): 255, one line 'fvserve: no terminal (PATH)', kbool.sh never sourced, nothing on stdout"
if [[ $F_RC == 255 && $F_LOAD == 0 && $F_ERR == "fvserve: no terminal ($NOTTY)"$'\n' && -z $F_OUT ]]; then kt_test_pass ok
else kt_test_fail "rc $F_RC load $F_LOAD err [$F_ERR] out [$F_OUT]"; fi

fake TERM=dumb FV_TTY=/dev/null -- < "$TMP/q.cmds"
a="$F_RC $F_LOAD $F_ERR"
fake TERM=dumb FV_TTY=/dev/null FVSERVE_FORCE=1 -- < "$TMP/q.cmds"
b="$F_RC $F_LOAD $F_ERR"
kt_test_start "TERM=dumb (the terminal opens): 255 'no terminal (TERM is dumb; FVSERVE_FORCE=1 overrides)', not loaded; FVSERVE_FORCE=1: loaded"
if [[ $a == $'255 0 fvserve: no terminal (TERM is dumb; FVSERVE_FORCE=1 overrides)\n' && $b == "255 1 $LOADFAIL" ]]; then kt_test_pass ok
else kt_test_fail "[$a] [$b]"; fi

fake -- --fv-headless < "$TMP/q.cmds"
a=$F_LOAD
fake FV_APP_HEADLESS=1 -- < "$TMP/q.cmds"
b=$F_LOAD
fake -- --fv-size 40x12 --fv-headless < "$TMP/q.cmds"
c="$F_RC $F_LOAD $F_ERR"
kt_test_start "no terminal guard with --fv-headless (anywhere) or FV_APP_HEADLESS=1: loaded (the load's failure: 255, its line)"
if [[ $a$b == 11 && $c == "255 1 $LOADFAIL" ]]; then kt_test_pass ok; else kt_test_fail "$a$b [$c]"; fi

fake -- --fv-headless --in "$TMP/missing.cmds"
a="$F_RC $F_LOAD $F_ERR"
fake -- --fv-headless --out "$TMP/missing.ev" < "$TMP/q.cmds"
b="$F_RC $F_LOAD $F_ERR"
kt_test_start "--in / --out a missing path: 255, 'cannot read --in' / 'cannot write --out', not loaded; --out is never created"
if [[ $a == "255 0 fvserve: cannot read --in '$TMP/missing.cmds'"$'\n' && $b == "255 0 fvserve: cannot write --out '$TMP/missing.ev'"$'\n' \
      && ! -e $TMP/missing.ev ]]; then kt_test_pass ok
else kt_test_fail "[$a] [$b] created: $([[ -e $TMP/missing.ev ]] && echo yes)"; fi

s=''
for v in '&' '&x' '&3x' '&7'; do
    fake -- --fv-headless --in "$v" < "$TMP/q.cmds"
    s+="$F_RC$F_LOAD "
    fake -- --fv-headless --out "$v" < "$TMP/q.cmds"
    s+="$F_RC$F_LOAD|"
done
fake -- --fv-headless --in
s+=" $F_RC$F_LOAD ${F_ERR%$'\n'}"
kt_test_start "--in / --out &N not a number or a closed fd (the dup fails): 255, not loaded; --in without a value: 255"
if [[ $s == '2550 2550|2550 2550|2550 2550|2550 2550| 2550 fvserve: --in needs a value' ]]; then kt_test_pass ok; else kt_test_fail "$s"; fi

kt_test_start "--in a file that cannot be read (chmod 000): 255, not loaded (SKIP where it stays readable: root, the Windows runtimes)"
printf 'quit\n' > "$TMP/locked.cmds"
chmod 000 "$TMP/locked.cmds" 2>/dev/null
if [[ -r $TMP/locked.cmds ]]; then
    kt_test_pass "SKIP: ENV: chmod 000 leaves the file readable here"
else
    fake -- --fv-headless --in "$TMP/locked.cmds"
    if [[ $F_RC == 255 && $F_LOAD == 0 && $F_ERR == *"cannot read --in"* ]]; then kt_test_pass ok; else kt_test_fail "rc $F_RC load $F_LOAD err [$F_ERR]"; fi
fi
chmod 600 "$TMP/locked.cmds" 2>/dev/null

fake -- --fv-size --in --fv-headless < "$TMP/q.cmds"
kt_test_start "an option's value is not an option here: '--fv-size --in' is the size (the unit refuses it after the load), no --in opened"
if [[ $F_LOAD == 1 && $F_ERR == "$LOADFAIL" ]]; then kt_test_pass ok; else kt_test_fail "rc $F_RC load $F_LOAD err [$F_ERR]"; fi

kt_test_start "stdin / stdout / --in / --out a terminal (a /dev/ptmx master): 255, one line naming it, not loaded (SKIP where it is no terminal)"
if (( PTY )); then
    fake -- --fv-headless 0<>/dev/ptmx
    a="$F_RC$F_LOAD ${F_ERR%%(*}"
    FOUT=/dev/ptmx fake -- --fv-headless < "$TMP/q.cmds"
    b="$F_RC$F_LOAD ${F_ERR%%(*}"
    fake -- --fv-headless --in /dev/ptmx
    c="$F_RC$F_LOAD ${F_ERR%%(*}"
    fake -- --fv-headless --out /dev/ptmx < "$TMP/q.cmds"
    d="$F_RC$F_LOAD ${F_ERR%%(*}"
    if [[ $a == '2550 fvserve: stdin is a terminal ' && $b == '2550 fvserve: stdout is a terminal ' \
          && $c == '2550 fvserve: /dev/ptmx is a terminal ' && $d == '2550 fvserve: /dev/ptmx is a terminal ' ]]; then kt_test_pass ok
    else kt_test_fail "[$a] [$b] [$c] [$d]"; fi
else
    kt_test_pass "SKIP: ENV: a /dev/ptmx fd is not a terminal here"
fi

kt_test_start "the message for a terminal stdin names the way out"
if (( PTY )); then
    fake -- --fv-headless 0<>/dev/ptmx
    if [[ $F_ERR == $'fvserve: stdin is a terminal (commands come from a pipe, a FIFO or a file; see --help)\n' ]]; then kt_test_pass ok; else kt_test_fail "[$F_ERR]"; fi
else
    kt_test_pass "SKIP: ENV: a /dev/ptmx fd is not a terminal here"
fi

fake -- --help
a=$F_RC$F_LOAD h=$F_OUT
fake -- --version
b=$F_RC$F_LOAD v=$F_OUT
kt_test_start "--help / --version first: rc 0, the text on stdout, no load (no kklass / fv name defined), no terminal needed"
if [[ $a$b == 0000 && $h == 'Usage: fvserve '* && $h == *'--in PATH|&N'* && $h == *FVSERVE_FORCE* && $v == $'fvserve 0.1 (kbool fv.serve)\n' ]]; then kt_test_pass ok
else kt_test_fail "help $a [${h:0:40}] version $b [$v]"; fi

"$BASH" "$CMD" --help >&- 2>/dev/null; a=$?
"$BASH" "$CMD" --version >&- 2>/dev/null; b=$?
kt_test_start "--help / --version with stdout closed: printf's status (1), not 0"
if [[ $a$b == 11 ]]; then kt_test_pass ok; else kt_test_fail "$a $b"; fi

FAKE2=$TMP/fake2
mkdir -p "$FAKE2/bin" "$FAKE2/kcl"
cp "$CMD" "$FAKE2/bin/fvserve"
printf 'return 3\n' > "$FAKE2/kbool.sh"
"$BASH" "$FAKE2/bin/fvserve" --version >/dev/null 2>"$TMP/m.err"; r=$?
e=$(<"$TMP/m.err")
kt_test_start "the unit's file missing: 255, named, with the submodule hint"
if [[ $r == 255 && $e == "fvserve: cannot find kbool next to $FAKE2/bin/fvserve (no $FAKE2/bin/../kcl/fv.serve/fv.serve.sh; kcl/ is a git submodule: run git submodule update --init in $FAKE2/bin/..)" ]]; then kt_test_pass ok
else kt_test_fail "$r [$e]"; fi

kt_test_section "009: the real command"

run -- --fv-headless
kt_test_start "a headless session through stdin / stdout: hello, the replies, bye quit; rc 0, stderr empty"
if [[ $R_RC == 0 && $R_OUT == "$H|sync⇥\\-|bye⇥quit" && -z $R_ERR ]]; then kt_test_pass "$R_OUT"; else kt_test_fail "rc $R_RC out [$R_OUT] err [$R_ERR]"; fi

RIN=$TMP/eof.cmds run -- --fv-headless --fv-size 40x12
kt_test_start "stdin's end: bye eof, rc 0; --fv-size reaches the unit (hello 40 12)"
if [[ $R_RC == 0 && $R_OUT == 'hello⇥fvserve⇥1⇥40⇥12|sync⇥\-|bye⇥eof' ]]; then kt_test_pass ok; else kt_test_fail "rc $R_RC out [$R_OUT] err [$R_ERR]"; fi

printf 'hello\t2\nsync\n' > "$TMP/v2.cmds"
RIN=$TMP/v2.cmds run -- --fv-headless
kt_test_start "a hello version mismatch: a session error, bye error, rc 2"
if [[ $R_RC == 2 && $R_OUT == "$H|"*'|bye⇥error' && $R_OUT != *sync* ]]; then kt_test_pass ok; else kt_test_fail "rc $R_RC out [$R_OUT]"; fi

run -- --fv-headless --bogus
kt_test_start "an option the unit does not know: 255 after the load, its line, nothing on stdout"
if [[ $R_RC == 255 && -z $R_OUT && $R_ERR == $'fvserve: unknown option \'--bogus\'\n' ]]; then kt_test_pass ok; else kt_test_fail "rc $R_RC out [$R_OUT] err [$R_ERR]"; fi

kt_test_start "no terminal without --fv-headless (FV_TTY missing): 255 before the load (the real command)"
run --
if [[ $R_RC == 255 && $R_ERR == "fvserve: no terminal ($NOTTY)"$'\n' && -z $R_OUT ]]; then kt_test_pass ok; else kt_test_fail "rc $R_RC err [$R_ERR]"; fi

printf 'stale\n' > "$TMP/f.ev"
RIN=/dev/null run -- --fv-headless --in "$TMP/q.cmds" --out "$TMP/f.ev"
lines "$TMP/f.ev"
kt_test_start "--in FILE / --out FILE (an existing file, truncated): the session there, stdin unread, nothing on stdout"
if [[ $R_RC == 0 && $R_OUT == "$H|sync⇥\\-|bye⇥quit" ]] && [[ ! -s $TMP/r.out ]]; then kt_test_pass ok; else kt_test_fail "rc $R_RC out [$R_OUT] err [$R_ERR]"; fi

RIN=/dev/null run -- --fv-headless --in '&5' --out '&6' 5<"$TMP/q.cmds" 6>"$TMP/fd.ev"
lines "$TMP/fd.ev"
kt_test_start "--in &5 / --out &6 (inherited fds, dup-checked): the session on them, nothing on stdout"
if [[ $R_RC == 0 && $R_OUT == "$H|sync⇥\\-|bye⇥quit" ]] && [[ ! -s $TMP/r.out ]]; then kt_test_pass ok; else kt_test_fail "rc $R_RC out [$R_OUT] err [$R_ERR]"; fi

kt_test_start "--in / --out named FIFOs: the server opens --in, then --out; a client in that order gets hello … bye, rc 0 (under timeout; F-P5-3)"
fin=$TMP/s.in fout=$TMP/s.out
rm -f -- "$fin" "$fout"
if ! kt_need_timeout; then
    kt_test_pass "SKIP: ENV: $KT_TIMEOUT_WHY"
elif ! mkfifo "$fin" 2>/dev/null || ! mkfifo "$fout" 2>/dev/null; then
    kt_test_pass "SKIP: ENV: no mkfifo"
else
    # the client: --in's write end first, then --out's read end
    printf '%s\n' 'exec 3>"$1" 4<"$2" || exit 9' "printf 'sync\\nquit\\n' >&3" 'while IFS= read -r l <&4; do printf "%s\n" "$l"; done' > "$TMP/client.sh"
    "$KT_TIMEOUT" -k 5 60 "$BASH" "$CMD" --fv-headless --in "$fin" --out "$fout" </dev/null >"$TMP/sv.out" 2>"$TMP/sv.err" &
    spid=$!
    "$KT_TIMEOUT" -k 5 60 "$BASH" "$TMP/client.sh" "$fin" "$fout" >"$TMP/cl.out" 2>"$TMP/cl.err"
    crc=$?
    wait "$spid"; src=$?
    lines "$TMP/cl.out"
    if [[ $src == 0 && $crc == 0 && $R_OUT == "$H|sync⇥\\-|bye⇥quit" && ! -s $TMP/sv.out && ! -s $TMP/sv.err ]]; then kt_test_pass ok
    else kt_test_fail "server $src client $crc out [$R_OUT] err [$(<"$TMP/sv.err")] [$(<"$TMP/cl.err")]"; fi
fi
rm -f -- "$fin" "$fout"

kt_test_section "009: the net (P5-16)"

run __FVS_TARITH=1 -- --fv-headless
kt_test_start "an arithmetic error inside main (the test hook): rc 70, 'error 0 internal …' then 'bye error' last, the rest of main skipped"
if [[ $R_RC == 70 && $R_OUT == "$H|error⇥0⇥internal⇥"*'|bye⇥error' && $R_OUT != *sync* && $R_ERR == *'division by 0'* ]]; then kt_test_pass "$R_OUT"
else kt_test_fail "rc $R_RC out [$R_OUT] err [$R_ERR]"; fi

kt_test_start "the net with stdout closed: still 70 (the failed write ignored, no SIGPIPE death)"
if kt_need_timeout; then
    "$KT_TIMEOUT" -k 5 60 env __FVS_TARITH=1 "$BASH" "$CMD" --fv-headless <"$TMP/q.cmds" >&- 2>/dev/null; r=$?
else
    env __FVS_TARITH=1 "$BASH" "$CMD" --fv-headless <"$TMP/q.cmds" >&- 2>/dev/null; r=$?
fi
if [[ $r == 70 ]]; then kt_test_pass ok; else kt_test_fail "rc $r"; fi

kt_test_start "main finished: the net returns main's status (in this shell: fv.serve._net after a session, after a refused option)"
fvsv_main "$TMP/q.cmds"
fv.serve._net; a=$?
fv.serve.main --bogus 2>/dev/null
fv.serve._net; b=$?
if [[ $a == 0 && $b == 255 && $__FVS_DONE == 1 ]]; then kt_test_pass ok; else kt_test_fail "$a $b done=$__FVS_DONE"; fi

kt_test_section "009: the bash-3.2-safe prologue"

# the prologue: from line 2 to its end mark
pro=$TMP/prologue.sh
{
    n=0
    while IFS= read -r l; do
        n=$(( n + 1 ))
        (( n == 1 )) && continue
        printf '%s\n' "$l"
        if [[ $l == '# ---- the end of the bash-3.2-safe prologue ----' ]]; then break; fi
    done < "$CMD"
    printf 'echo PASSED\n'
} > "$pro"
kt_test_start "the prologue has its end mark and parses under bash --posix -n"
if grep -q 'the end of the bash-3.2-safe prologue' "$pro" && "$BASH" --posix -n "$pro" 2>"$TMP/p.err"; then kt_test_pass ok; else kt_test_fail "$(<"$TMP/p.err")"; fi

kt_test_start "the prologue's code lines hold nothing bash 3.2 lacks"
bad=''
while IFS= read -r l; do
    [[ $l =~ ^[[:space:]]*# ]] && continue
    if [[ $l =~ \{[A-Za-z_][A-Za-z0-9_]*\}[\<\>] || $l == *',,}'* || $l == *'^^}'* || $l == *'[[ -v'* || $l == *'local -n'* \
          || $l =~ declare\ -[a-zA-Z]*[Ag] || $l == *mapfile* || $l == *readarray* || $l == *';&'* || $l =~ \$\{[A-Za-z_0-9]+@ \
          || $l == *'|&'* || $l == *'&>>'* || $l == *'[['* ]]; then bad+=" [$l]"; fi
done < "$pro"
if [[ -z $bad ]]; then kt_test_pass ok; else kt_test_fail "$bad"; fi

sed -e 's/\[1234\]\.\*|5\.0\*)/*)/' "$pro" > "$TMP/pro_any.sh"
o=$("$BASH" "$TMP/pro_any.sh" 2>&1); r=$?
kt_test_start "the refusal's words (the version row widened in a copy): 255, 'fvserve: needs bash 5.1 or later (this is X.Y.Z)'"
if [[ $r == 255 && $o == "fvserve: needs bash 5.1 or later (this is ${BASH_VERSION%%(*})" ]]; then kt_test_pass "$o"; else kt_test_fail "rc $r [$o]"; fi

o=$("$BASH" "$pro" 2>&1); r=$?
o2=$("$BASH" --posix "$CMD" --fv-headless < "$TMP/q.cmds" 2>&1); r2=$?
kt_test_start "this bash passes the prologue; bash --posix is refused with one line and 255"
if [[ $r == 0 && $o == PASSED && $r2 == 255 && $o2 == 'fvserve: bash in POSIX mode (sh, --posix, POSIXLY_CORRECT) is not supported; run it as bash' ]]; then kt_test_pass ok
else kt_test_fail "[$o] $r / [$o2] $r2"; fi

kt_test_start "sh fvserve: one line and 255"
if command -v sh >/dev/null 2>&1; then
    o=$(sh "$CMD" --fv-headless < "$TMP/q.cmds" 2>&1); r=$?
    if [[ $r == 255 && ( $o == 'fvserve: needs bash 5.1 or later (this shell is not bash)' || $o == 'fvserve: bash in POSIX mode'* || $o == 'fvserve: needs bash 5.1 or later (this is '* ) ]]; then kt_test_pass "$o"
    else kt_test_fail "rc $r [$o]"; fi
else
    kt_test_pass "SKIP: no sh"
fi

kt_test_start "a real bash 3.2 (/bin/bash where it is one, macOS): 255, 'needs bash 5.1 or later (this is 3.2.x)' (SKIP elsewhere)"
v32=''
if [[ -x /bin/bash ]]; then v32=$(/bin/bash -c 'printf %s "$BASH_VERSION"' 2>/dev/null); fi
if [[ $v32 == 3.* || $v32 == 4.* || $v32 == 5.0* ]]; then
    o=$(/bin/bash "$CMD" --fv-headless < "$TMP/q.cmds" 2>&1); r=$?
    if [[ $r == 255 && $o == "fvserve: needs bash 5.1 or later (this is ${v32%%(*})" ]]; then kt_test_pass "$o"; else kt_test_fail "rc $r [$o]"; fi
else
    kt_test_pass "SKIP: /bin/bash is ${v32:-absent} here"
fi

kt_test_log "009_Guards.sh completed"
