#!/usr/bin/env bash
# 003_Launcher.sh - the command bin/kfm (stage 2; PLAN §4.5: bin/fvdlg's
# prologue). The test shell has no terminal; FV_TTY=$TMP/none/tty (a folder
# that does not exist: nothing can create it) makes that sure on every
# runtime:
#   * the steps before the load, proved by a copy of bin/kfm in a fake kbool
#     tree whose kbool.sh only leaves a marker and fails: --help / --version
#     as the first argument print without the load (rc 0, stdout); no
#     terminal (FV_TTY missing; TERM unset or dumb) refuses with 255 and one
#     line, no load; KFM_FORCE=1 lifts the TERM rule; --fv-headless anywhere
#     in the line or FV_APP_HEADLESS=1 skips the guard (the load runs: the
#     fake one fails with "cannot load", 255); the unit file missing named
#     with the submodule hint;
#   * the bash-3.2-safe prologue: POSIX mode (--posix, POSIXLY_CORRECT)
#     refused with one line and 255; the prologue's lines parse under
#     `bash --posix -n`;
#   * the real tree: an unknown option (255, the unit's words), a missing
#     folder (255), a headless start that quits with F10 (rc 0, the key bar
#     in the frames; --fv-times: the marks loaded, frame, exit in this order),
#     the end of the keys without a quit (255), --help and
#     --version the same bytes from the real tree; the root found through a
#     relative path and a symlink (where ln -s makes one).

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fm_testlib.sh"
fm_init "$(basename "$0" .sh)" "$@"
TMP=$FVW_TMP
ROOT="$(cd "$FM_TESTS_DIR/../../.." && pwd)"
CMD=$ROOT/bin/kfm
NOTTY=$TMP/none/tty
export FV_TTY=$NOTTY
fm_mk "$TMP/fix" a b/
fm_keys "$TMP/f10.keys" f10
fm_keys "$TMP/tab.keys" tab

# ---- the fake tree: bin/kfm's copy, the unit file, a kbool.sh that marks and fails ----
FAKE=$TMP/fake
mkdir -p "$FAKE/bin" "$FAKE/kcl/fv.fm"
cp "$CMD" "$FAKE/bin/kfm"
: > "$FAKE/kcl/fv.fm/fv.fm.sh"
printf ': > "%s/loaded"\nreturn 3\n' "$FAKE" > "$FAKE/kbool.sh"
# fake [ENV=V...] -- ARG... : the copy in a child; F_RC, F_ERR, F_OUT, F_LOAD
# (1 = kbool.sh was sourced)
fake() {
    local -a env=()
    while (( $# )) && [ "$1" != -- ]; do env+=("$1"); shift; done
    shift
    rm -f "$FAKE/loaded"
    env ${env[@]+"${env[@]}"} "$BASH" "$FAKE/bin/kfm" "$@" </dev/null >"$TMP/f.out" 2>"$TMP/f.err"
    F_RC=$? F_LOAD=0 F_OUT='' F_ERR=''
    if [[ -e $FAKE/loaded ]]; then F_LOAD=1; fi
    { IFS= read -r -d '' F_OUT || :; } < "$TMP/f.out"
    { IFS= read -r -d '' F_ERR || :; } < "$TMP/f.err"
}
CANNOT="kfm: cannot load kbool fv.fm ($FAKE/bin/../kbool.sh)"$'\n'

kt_test_section "003: the steps before the load (the fake tree)"

fake -- --help
kt_test_start "--help: rc 0, the usage on stdout, nothing on stderr, no load"
if [[ $F_RC == 0 && $F_LOAD == 0 && -z $F_ERR && $F_OUT == 'Usage: kfm [--cwd-file FILE] [DIR1 [DIR2]]'$'\n'* && $F_OUT == *'F10, Alt+X'* && $F_OUT == *'--fv-headless'* ]]; then kt_test_pass ok
else kt_test_fail "rc $F_RC load $F_LOAD err [$F_ERR] out [${F_OUT:0:120}]"; fi

fake -- --version
kt_test_start "--version: rc 0, 'kfm 0.1 (kbool fv.fm)', no load"
if [[ $F_RC == 0 && $F_LOAD == 0 && -z $F_ERR && $F_OUT == $'kfm 0.1 (kbool fv.fm)\n' ]]; then kt_test_pass ok; else kt_test_fail "rc $F_RC load $F_LOAD [$F_OUT] [$F_ERR]"; fi

fake -- "$TMP/fix"
kt_test_start "no terminal (FV_TTY in a missing folder): 255, one line 'kfm: no terminal (PATH)', kbool.sh never sourced"
if [[ $F_RC == 255 && $F_LOAD == 0 && $F_ERR == "kfm: no terminal ($NOTTY)"$'\n' && -z $F_OUT ]]; then kt_test_pass ok
else kt_test_fail "rc $F_RC load $F_LOAD [$F_ERR]"; fi

: > "$TMP/tty"
fake TERM= FV_TTY="$TMP/tty" -- "$TMP/fix"
a="$F_RC|$F_LOAD|$F_ERR"
fake TERM=dumb FV_TTY="$TMP/tty" -- "$TMP/fix"
b="$F_RC|$F_LOAD|$F_ERR"
fake TERM=dumb KFM_FORCE=1 FV_TTY="$TMP/tty" -- "$TMP/fix"
c="$F_RC|$F_LOAD|$F_ERR"
kt_test_start "TERM empty / dumb: no terminal (255, the reason named, no load); KFM_FORCE=1 lifts it (the load runs)"
if [[ $a == "255|0|kfm: no terminal (TERM is empty; KFM_FORCE=1 overrides)"$'\n' && $b == "255|0|kfm: no terminal (TERM is dumb; KFM_FORCE=1 overrides)"$'\n' \
    && $c == "255|1|$CANNOT" ]]; then kt_test_pass ok; else kt_test_fail "[$a] [$b] [$c]"; fi
fake -u TERM FV_TTY="$TMP/tty" -- "$TMP/fix"
kt_test_start "TERM unset: 255, no load (bash itself sets TERM=dumb when the environment has none: 'TERM is dumb')"
if [[ $F_RC == 255 && $F_LOAD == 0 && ( $F_ERR == $'kfm: no terminal (TERM is empty; KFM_FORCE=1 overrides)\n' || $F_ERR == $'kfm: no terminal (TERM is dumb; KFM_FORCE=1 overrides)\n' ) ]]; then kt_test_pass "${F_ERR%$'\n'}"
else kt_test_fail "rc $F_RC load $F_LOAD [$F_ERR]"; fi

fake -- "$TMP/fix" --fv-headless
a="$F_RC|$F_LOAD|$F_ERR"
fake FV_APP_HEADLESS=1 -- "$TMP/fix"
b="$F_RC|$F_LOAD|$F_ERR"
fake -- --title --help
c="$F_RC|$F_LOAD|$F_ERR"
kt_test_start "--fv-headless anywhere, FV_APP_HEADLESS=1: no guard, the load runs (the fake fails: 'cannot load', 255); --help not first: the guard"
if [[ $a == "255|1|$CANNOT" && $b == "255|1|$CANNOT" && $c == "255|0|kfm: no terminal ($NOTTY)"$'\n' ]]; then kt_test_pass ok; else kt_test_fail "[$a] [$b] [$c]"; fi

rm -f "$FAKE/kcl/fv.fm/fv.fm.sh"
fake -- --help
kt_test_start "the unit file missing: 255, named, with the submodule hint (before --help)"
if [[ $F_RC == 255 && $F_LOAD == 0 && $F_ERR == "kfm: cannot find kbool next to $FAKE/bin/kfm (no $FAKE/bin/../kcl/fv.fm/fv.fm.sh; kcl/ is a git submodule: run git submodule update --init in $FAKE/bin/..)"$'\n' ]]; then kt_test_pass ok
else kt_test_fail "rc $F_RC [$F_ERR]"; fi
: > "$FAKE/kcl/fv.fm/fv.fm.sh"

kt_test_section "003: the bash-3.2-safe prologue"
"$BASH" --posix "$CMD" --version >"$TMP/p.out" 2>"$TMP/p.err"; a=$?
env POSIXLY_CORRECT=1 "$BASH" "$CMD" --version >"$TMP/q.out" 2>"$TMP/q.err"; b=$?
kt_test_start "POSIX mode (--posix, POSIXLY_CORRECT): 255, one line, nothing on stdout"
want='kfm: bash in POSIX mode (sh, --posix, POSIXLY_CORRECT) is not supported; run it as bash'
if [[ $a == 255 && $b == 255 && ! -s $TMP/p.out && ! -s $TMP/q.out && $(<"$TMP/p.err") == "$want" && $(<"$TMP/q.err") == "$want" ]]; then kt_test_pass ok
else kt_test_fail "$a $b [$(<"$TMP/p.err")]"; fi

kt_test_start "the prologue (up to its end mark) parses under bash --posix -n"
pro=''
while IFS= read -r l || [[ -n $l ]]; do
    pro+=$l$'\n'
    [[ $l == '# ---- the end of the bash-3.2-safe prologue ----' ]] && break
done < "$CMD"
if [[ $pro == *'end of the bash-3.2-safe prologue'* ]] && err=$(printf '%s' "$pro" | "$BASH" --posix -n 2>&1); then kt_test_pass ok; else kt_test_fail "[$err]"; fi

kt_test_section "003: the real tree"
fm_cmd -- --fv-headless --bogus
a="$FM_RC|$FM_ERR"
fm_cmd -- --fv-headless "$TMP/none"
b="$FM_RC|$FM_ERR"
kt_test_start "an unknown option, a missing folder: 255, the unit's words"
if [[ $a == "255|kfm: unknown option '--bogus' (see kfm --help)"$'\n' && $b == "255|kfm: not a folder: '$TMP/none'"$'\n' ]]; then kt_test_pass ok; else kt_test_fail "[$a] [$b]"; fi

fm_cmd -- --fv-headless --fv-keys "$TMP/f10.keys" --fv-out "$TMP/k.out" "$TMP/fix"
fm_screen "$TMP/k.out" 80 24
kt_test_start "a headless start: F10 quits (rc 0), nothing on stdout or stderr, the key bar in the frames"
if [[ $FM_RC == 0 && -z $FM_OUT && -z $FM_ERR && ${FM_ROW[23]} == ' 1Help  2Menu '* ]]; then kt_test_pass ok; else kt_test_fail "rc $FM_RC [$FM_OUT] [$FM_ERR] [${FM_ROW[23]}]"; fi

t0=${EPOCHREALTIME/[.,]/}
fm_cmd -- --fv-headless --fv-keys "$TMP/f10.keys" --fv-times "$TMP/k.times" "$TMP/fix"
t1=${EPOCHREALTIME/[.,]/} n='' p=$t0 bad=''
while read -r a b; do n+="$a "; b=${b/[.,]/}; if [[ -z $b || $b == *[!0-9]* ]] || (( b < p )); then bad+=" $a:$b"; else p=$b; fi; done < "$TMP/k.times"
kt_test_start "--fv-times FILE: loaded, frame, exit, each once and not before the one above it, all within the command's run"
if [[ $FM_RC == 0 && -z $FM_ERR && $n == 'loaded frame exit ' && -z $bad ]] && (( p <= t1 )); then kt_test_pass ok; else kt_test_fail "rc $FM_RC [$FM_ERR] [$n] bad [$bad] $t0..$t1"; fi

fm_cmd -- --fv-headless --fv-keys "$TMP/tab.keys" "$TMP/fix"
kt_test_start "the keys end without a quit: 255, nothing on stderr"
if [[ $FM_RC == 255 && -z $FM_ERR ]]; then kt_test_pass ok; else kt_test_fail "rc $FM_RC [$FM_ERR]"; fi

fm_cmd -- --help
a=$FM_OUT
fake -- --help
kt_test_start "--help from the real tree: the same bytes as the fake's (no load either way)"
if [[ $FM_RC == 0 && -n $a && $a == "$F_OUT" ]]; then kt_test_pass ok; else kt_test_fail "rc $FM_RC"; fi

kt_test_start "the root through a relative path (bin/kfm from the kbool root)"
( cd "$ROOT" && "$BASH" bin/kfm --fv-headless --fv-keys "$TMP/f10.keys" "$TMP/fix" ) >"$TMP/r.out" 2>"$TMP/r.err"; r=$?
if [[ $r == 0 && ! -s $TMP/r.out && ! -s $TMP/r.err ]]; then kt_test_pass ok; else kt_test_fail "rc $r [$(<"$TMP/r.err")]"; fi

kt_test_start "the root through a symlink to bin/kfm (readlink -f)"
mkdir -p "$TMP/lnk"
if ln -s "$CMD" "$TMP/lnk/kfm" 2>/dev/null && [[ -L $TMP/lnk/kfm ]]; then
    "$BASH" "$TMP/lnk/kfm" --fv-headless --fv-keys "$TMP/f10.keys" "$TMP/fix" >"$TMP/l.out" 2>"$TMP/l.err"; r=$?
    if [[ $r == 0 && ! -s $TMP/l.err ]]; then kt_test_pass ok; else kt_test_fail "rc $r [$(<"$TMP/l.err")]"; fi
else
    kt_test_pass "SKIP: ENV, no symbolic links here (ln -s made none)"
fi

kt_test_log "003_Launcher.sh completed"
