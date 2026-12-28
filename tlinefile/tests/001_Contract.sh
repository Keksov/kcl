#!/usr/bin/env bash
# Contract - the kcl-wide contract for this unit (kcl/README.md section 1):
# it loads, and re-loads, under `set -eu`, and loads no fv.* unit; the hooks of
# the tests are not taken from the environment; a direct call is silent and
# answers through RESULT; inside `$( )` the value is printed once; a malformed
# call is rc 2; the caller's shell is the same after each member, the answers
# do not depend on it, and no name is left behind.

KTESTS_LIB_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../../../ktests" && pwd)"
source "$KTESTS_LIB_DIR/ktest.sh"

kt_test_init "Contract" "$(dirname "$0")" "$@"

UNIT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)/tlinefile.sh"
source "$UNIT"
TMP="$(cd "$(kt_fixture_tmpdir)" && pwd)"

kt_test_start "the unit source parses"
if err="$(bash -n "$UNIT" 2>&1)"; then kt_test_pass ok; else kt_test_fail "$err"; fi

expect_clean() {   # TITLE SNIPPET
    local out rc err errf="$TMP/setu.err"
    kt_test_start "$1"
    out="$(cd "$TMP" && "$BASH" -c "set -eu
source '$UNIT'
$2
printf OK" 2>"$errf")"; rc=$?
    err="$(<"$errf")"
    if [[ $rc -eq 0 && $out == OK && -z $err ]]; then kt_test_pass ok; else kt_test_fail "rc=$rc out='$out' stderr='$err'"; fi
}
expect_clean "the unit loads under set -eu" ":"
expect_clean "loading it twice is a no-op" "source '$UNIT'"
expect_clean "every member under set -eu, set -C and set -f" '
set -Cf
tlinefile.encode "#a" >/dev/null
tlinefile.decode "%23a" >/dev/null
tlinefile._enc x; tlinefile._dec "%09"
f() { :; }
tlinefile.replace seu/dir/f one
tlinefile.replace seu/dir/f two f
tlinefile._replace seu/dir/f three'
expect_clean "a failing call returns to the caller under set -e" '
no() { return 1; }
tlinefile.encode >/dev/null || [ "$?" = 2 ]
tlinefile.replace "" x || [ "$?" = 2 ]
tlinefile.replace f1 x no || [ "$?:$REPLY" = 1:check ]
tlinefile._replace . x || [ "$?:$REPLY" = 1:notfile ]'

kt_test_start "it loads no fv.* unit"
out="$("$BASH" -c "source '$UNIT'; printf '%s ' \"\${!__KK_UNITS[@]}\"; declare -F TView.new TBookmarks.new" 2>&1)"
if [[ " $out " == *" tlinefile "* && $out != *fv.* && $out != *TView* && $out != *TBookmarks* ]]; then kt_test_pass "$out"; else kt_test_fail "$out"; fi

kt_test_start "the hooks for tests are empty after the load, whatever the environment says"
out="$(__TLF_FAILW=1 __TLF_FAILMV=1 __TLF_ROOT=other "$BASH" -c "source '$UNIT'; printf '%s' \"[\$__TLF_FAILW\$__TLF_FAILMV\$__TLF_ROOT]\"" 2>&1)"
if [[ $out == '[]' ]]; then kt_test_pass ok; else kt_test_fail "$out"; fi

kt_test_start "a bare environment gets a UTF-8 LC_CTYPE at load"
out="$(env -u LC_ALL -u LC_CTYPE -u LANG "$BASH" -c "source '$UNIT'; printf %s \"\${LC_CTYPE:-}\"" 2>&1)"
if [[ $out == C.UTF-8 ]]; then kt_test_pass ok; else kt_test_fail "[$out]"; fi

OUT="$TMP/out"
kt_test_start "a direct call is silent and answers through RESULT; the caller's REPLY is left alone by encode and decode"
bad='' REPLY=mine
RESULT=__unset__; tlinefile.encode '#%' > "$OUT" 2>&1; [[ $? == 0 && ! -s $OUT && $RESULT == '%23%25' && $REPLY == mine ]] || bad+=" encode:[$RESULT][$REPLY]"
RESULT=__unset__; tlinefile.decode '%23%25' > "$OUT" 2>&1; [[ $? == 0 && ! -s $OUT && $RESULT == '#%' && $REPLY == mine ]] || bad+=" decode:[$RESULT][$REPLY]"
RESULT=__unset__; tlinefile.replace "$TMP/direct" abc > "$OUT" 2>&1; [[ $? == 0 && ! -s $OUT && -z $RESULT && -z $REPLY && $(<"$TMP/direct") == abc ]] || bad+=" replace:[$RESULT][$REPLY]"
RESULT=__unset__; tlinefile.replace "$TMP" abc > "$OUT" 2>&1; [[ $? == 1 && ! -s $OUT && -z $RESULT && $REPLY == notfile ]] || bad+=" refused:[$RESULT][$REPLY]"
if [[ -z $bad ]]; then kt_test_pass ok; else kt_test_fail "$bad"; fi

kt_test_start "\$( ) prints the value exactly once, and nothing for replace"
a="$(tlinefile.encode '#a'; printf .)" b="$(tlinefile.decode '%23a'; printf .)" c="$(tlinefile.replace "$TMP/sub" x; printf .)"
if [[ $a == '%23a.' && $b == '#a.' && $c == . ]]; then kt_test_pass ok; else kt_test_fail "[$a] [$b] [$c]"; fi

kt_test_start "the plain functions answer in REPLY and leave RESULT alone"
bad='' RESULT=mine
tlinefile._enc $'a\tb' > "$OUT"; [[ $REPLY == a%09b ]] || bad+=" enc:$REPLY"
tlinefile._dec a%09b >> "$OUT"; [[ $REPLY == $'a\tb' ]] || bad+=" dec:$REPLY"
tlinefile._replace "$TMP/plain" x >> "$OUT"; [[ $? == 0 && -z $REPLY ]] || bad+=" replace:$REPLY"
tlinefile._replace "$TMP" x >> "$OUT"; [[ $? == 1 && $REPLY == notfile ]] || bad+=" refused:$REPLY"
tlinefile._replace '' x >> "$OUT"; [[ $? == 1 && $REPLY == notfile ]] || bad+=" empty:$REPLY"
[[ $RESULT == mine && ! -s $OUT ]] || bad+=" [$RESULT][$(<"$OUT")]"
if [[ -z $bad ]]; then kt_test_pass ok; else kt_test_fail "$bad"; fi

kt_test_start "a malformed call: rc 2, RESULT='', nothing printed or written, in the shell and in a subshell"
bad=''
mkdir -- "$TMP/mal"
chk() {   # MEMBER ARG...
    local rc=0 o
    RESULT=__unset__
    "tlinefile.$1" "${@:2}" > "$OUT" 2>&1 || rc=$?
    [[ $rc == 2 && -z $RESULT && ! -s $OUT ]] || bad+=" [$*]:rc$rc[$RESULT][$(<"$OUT")]"
    rc=0
    o="$("tlinefile.$1" "${@:2}" 2>&1)" || rc=$?
    [[ $rc == 2 && -z $o ]] || bad+=" \$([$*]):rc$rc[$o]"
}
chk encode
chk encode a b
chk decode
chk decode a b
chk replace
chk replace "$TMP/mal/f"
chk replace '' x
chk replace "$TMP/mal/f" x no_such_function
chk replace "$TMP/mal/f" x ''
chk replace "$TMP/mal/f" x true
chk replace "$TMP/mal/f" x cp
chk replace "$TMP/mal/f" x : extra
shopt -s nocasematch
chk replace "$TMP/mal/f" x NO_SUCH
shopt -u nocasematch
if [[ -z $bad && -z $(ls -A -- "$TMP/mal") ]]; then kt_test_pass ok; else kt_test_fail "${bad:-written: $(ls -A -- "$TMP/mal")}"; fi

kt_test_section "001: the caller's shell"
# One body: every member, a refusal and a failure of each kind; after each one
# the shell is looked at. Its answers must be the same under every state.
cat > "$TMP/body.sh" <<'BODY'
state() { ST="[$IFS] $- $BASHOPTS $SHELLOPTS [${LC_ALL-unset}] ${LC_ALL[@]@a} $(umask) [$PWD] RESULT"; }
out='' n=0 v0='' v1='' f0='' f1=''
yes_() { return 0; }
no_() { return 1; }
state; s0=$ST
one() {   # MEMBER ARG...
    local r=0
    n=$(( n + 1 ))
    v0=$(compgen -v) f0=$(compgen -A function)
    "tlinefile.$1" "${@:2}" || r=$?
    v1=$(compgen -v) f1=$(compgen -A function)
    # (the bytes themselves: %q would write them by the caller's locale)
    out+="$n:$r:$RESULT:${REPLY-}|"
    state; [ "$s0" = "$ST" ] || { out+="STATE $1: $s0 -> $ST|"; }
    [ "$f0" = "$f1" ] || out+="FUNCTIONS $1|"
    [ "$v0" = "$v1" ] || out+="NAMES $1|"
}
RESULT='' REPLY='' q=''
one encode $'#a%\t\n\r%0a'
one decode '%23%25%09%0A%0D%0a%41'
one decode $'%2509\xff\xc3'
one encode $'\xc3\xa9\xff'
one encode
one replace d/f $'x\n'
one replace d/f $'y\n' yes_
one replace d/f z no_
one replace d x
one replace d/f z nobody
__TLF_FAILW=short; one replace d/f zz; __TLF_FAILW=''
__TLF_FAILMV=1; one replace d/f zz; __TLF_FAILMV=''
IFS= read -r q < d/f; out+="file:$q"
# the plain helpers, which have no dispatcher: under digits too
IFS_=$IFS IFS=0123456789
tlinefile._enc 'a%0b'; a=$REPLY; tlinefile._replace d/f "$a" yes_; a+=$?; tlinefile._replace d x || a+=$?$REPLY
IFS=$IFS_
out+="|$a"
v=$(compgen -v | command grep '^__tlf' || :); out+=$v
printf '%s\n' "$out"
BODY
# run NAME PRE [VAR=VALUE...]
run() {
    local d=$TMP/$1 pre=$2
    shift 2
    mkdir -- "$d"
    ( cd "$d" && env -u LANG -u LC_CTYPE "$@" "$BASH" -c "source '$UNIT' || exit 9
$pre
source '$TMP/body.sh'" ) > "$d.out" 2> "$d.err" < /dev/null
}
run base '' LC_ALL=C.UTF-8
kt_test_start "the body itself"
a=$(<"$TMP/base.out")
w=$'1:0:%23a%25%09%0A%0D%250a:|2:0:#%\t\n\r%0a%41:|'
if [[ $a == "$w"* && $a == *'|5:2::|6:0::|7:0::|8:1::check|9:1::notfile|10:2::|11:1::write|12:1::write|file:y|a%250b01notfile' && ! -s $TMP/base.err ]]; then kt_test_pass "$a"; else kt_test_fail "$a [$(<"$TMP/base.err")]"; fi

m=0
# st WHAT PRE [VAR=VALUE...]
st() {
    local k=s$(( ++m )) e=''
    if (( $# < 3 )); then run "$k" "$2" LC_ALL=C.UTF-8; else run "$k" "${@:2}"; fi
    kt_test_start "$1"
    cmp -s -- "$TMP/$k.out" "$TMP/base.out" || e+=" answers [$(cat -v "$TMP/$k.out")]"
    [[ ! -s $TMP/$k.err ]] || e+=" stderr [$(<"$TMP/$k.err")]"
    [[ $(ls -A "$TMP/$k/d") == f ]] || e+=" files [$(ls -A "$TMP/$k/d")]"
    if [[ -z $e ]]; then kt_test_pass ok; else kt_test_fail "$e"; fi
}
st "nocasematch" 'shopt -s nocasematch'
st "failglob, nullglob, dotglob, extglob" 'shopt -s failglob nullglob dotglob extglob'
st "-u" 'set -u'
st "-e" 'set -e'
st "-f" 'set -f'
st "-C" 'set -C'
st "-a" 'set -a'
st "set -eu, pipefail, inherit_errexit, nocasematch" 'set -euo pipefail; shopt -s inherit_errexit nocasematch'
st "IFS empty" "IFS=''"
# (digits in IFS break every static member of kcl: kklass's dispatcher returns
# `$__kk_status` unquoted. The body has them for the helpers)
st "IFS of signs and letters" "IFS='%/.#:|abcdefprt~'"
st "umask 000" 'umask 000'
st "umask 077" 'umask 077'
st "the C locale" '' LC_ALL=C
st "no locale at all" '' -u LC_ALL
st "a readonly LC_ALL=C" 'readonly LC_ALL' LC_ALL=C
st "a readonly LC_ALL=C.UTF-8" 'readonly LC_ALL=C.UTF-8'
st "... under set -eu and nocasematch" 'readonly LC_ALL=C.UTF-8; set -eu; shopt -s nocasematch'
st "a readonly LC_ALL that is unset" 'readonly LC_ALL' -u LC_ALL LANG=C.UTF-8
