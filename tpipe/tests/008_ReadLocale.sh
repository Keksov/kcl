#!/usr/bin/env bash
# 008_ReadLocale.sh — the read audit (kcl docs/dev/archive/read-audit, R2 group 1).
#
# In a UTF-8 locale every bash 5.1 / 5.2 `read` takes a lone UTF-8 lead byte
# and the delimiter after it as ONE character, so the record runs on into the
# next one: `printf 'a\xc3\nb\nc\n'` was two records, `a\xc3\nb` and `c`. A
# Latin-1 `é` (\xe9) is such a byte. No bash 5.3 does it. On bash < 5.3 the
# sinks now read under an `LC_ALL=C` prefix (tpipe._rdc decides once per
# call); on 5.3 nothing changed. The runner pins LC_ALL=C.UTF-8, the locale
# that shows the bug.
#
#   A  each / toList / first / count / toArray: the records are byte-exact,
#      none merged (lead bytes \xc3, \xe2\x82 and a Latin-1 \xe9)
#   B  the callback and `.Add` run in the CALLER's locale (UTF-8), and the
#      caller's LC_ALL is the same after the call
#   C  a caller whose LC_ALL is readonly, or holds a name setlocale rejects:
#      no message on any record, and the caller's locale is kept (the merge
#      itself is left there on bash < 5.3: the prefix cannot be used)

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
KTESTS_LIB_DIR="$SCRIPT_DIR/../../../ktests"
source "$KTESTS_LIB_DIR/ktest.sh"

TP_DIR="$SCRIPT_DIR/.."
source "$TP_DIR/tpipe.sh"

TEST_NAME="$(basename "$0" .sh)"
kt_test_init "$TEST_NAME" "$SCRIPT_DIR" "$@"

kt_test_section "008: the sinks' reads in a UTF-8 locale (read audit)"

# the producer: 4 records, three of them ending in a lone lead byte
plead() { printf 'a\303\nb\342\202\nJos\351\nlast\n'; }
EXP=( $'a\303' $'b\342\202' $'Jos\351' last )

# same NAME — rc 0 iff the named array holds exactly EXP (byte-exact)
same() {
    local -n __a="$1"
    local __i
    (( ${#__a[@]} == ${#EXP[@]} )) || return 1
    for (( __i = 0; __i < ${#EXP[@]}; __i++ )); do
        [[ "${__a[__i]}" == "${EXP[__i]}" ]] || return 1
    done
}
# show NAME — the array for a failure message
show() {
    local -n __a="$1"
    local __s='' __e
    for __e in "${__a[@]}"; do __s+=" $(printf '%q' "$__e")"; done
    printf '%s' "${#__a[@]}:$__s"
}

U8=$'\303\251'          # é in UTF-8: one character in the caller's locale

LADD=()
LLEN=()
class TCollector
    public
        constructor Create
        proc        Add
end
TCollector.Create() { return 0; }
TCollector.Add()    { LADD+=( "$1" ); LLEN+=( "${#U8}" ); return 0; }
build TCollector

# ===========================================================================
kt_test_section "A. no record merges"
# ===========================================================================

kt_test_start "each: 4 records byte-exact, none merged"
GOT=()
onrec() { GOT+=( "$1" ); }
TPipe.each onrec -- plead
if [[ "$RESULT" == 4 ]] && same GOT; then
    kt_test_pass "4 records (bash $BASH_VERSION)"
else
    kt_test_fail "RESULT='$RESULT' GOT=$(show GOT)"
fi

kt_test_start "toList: 4 records byte-exact"
TCollector.new C1
LADD=() LLEN=()
TPipe.toList C1 -- plead
if [[ "$RESULT" == 4 ]] && same LADD; then
    kt_test_pass "4 offered"
else
    kt_test_fail "RESULT='$RESULT' LADD=$(show LADD)"
fi

kt_test_start "first: the first record alone"
TPipe.first -- plead 2>/dev/null
if [[ "$RESULT" == $'a\303' ]]; then
    kt_test_pass "a\\303"
else
    kt_test_fail "RESULT=$(printf '%q' "$RESULT")"
fi

kt_test_start "count: 4"
TPipe.count -- plead
if [[ "$RESULT" == 4 ]]; then
    kt_test_pass "4"
else
    kt_test_fail "RESULT='$RESULT'"
fi

kt_test_start "toArray (mapfile, never hit): 4 records byte-exact"
ARR=()
TPipe.toArray ARR -- plead
if [[ "$RESULT" == 4 ]] && same ARR; then
    kt_test_pass "4"
else
    kt_test_fail "RESULT='$RESULT' ARR=$(show ARR)"
fi

kt_test_start "each -c: a lead byte before CRLF, the CR stripped, none merged"
GOT=()
TPipe.each -c onrec -- printf 'a\303\r\nb\r\n'
if [[ "$RESULT" == 2 && "${GOT[0]-}" == $'a\303' && "${GOT[1]-}" == b ]]; then
    kt_test_pass "2 records"
else
    kt_test_fail "RESULT='$RESULT' GOT=$(show GOT)"
fi

# ===========================================================================
kt_test_section "B. the caller's locale"
# ===========================================================================

kt_test_start "each and toList: the callback / .Add see the caller's UTF-8 locale"
LENS=()
onlen() { LENS+=( "${#U8}" ); }
TPipe.each onlen -- plead
LADD=() LLEN=()
TPipe.toList C1 -- plead
if [[ "${LENS[*]}" == "1 1 1 1" && "${LLEN[*]}" == "1 1 1 1" ]]; then
    kt_test_pass "\${#é} is 1 in every callback and Add"
else
    kt_test_fail "each: (${LENS[*]}) toList: (${LLEN[*]}) (want 1 for each record)"
fi
C1.delete

kt_test_start "the caller's LC_ALL and character semantics are the same after the calls"
if [[ "$LC_ALL" == C.UTF-8 && ${#U8} == 1 ]]; then
    kt_test_pass "LC_ALL=$LC_ALL, \${#é}=1"
else
    kt_test_fail "LC_ALL='$LC_ALL' \${#é}=${#U8}"
fi

# ===========================================================================
kt_test_section "C. a readonly or a rejected LC_ALL"
# ===========================================================================

# child SETUP — a child bash: SETUP, then the four sinks over plead; stdout
# 'count|each|first|${#é}', stderr of the sink calls alone in $CERR
child() {
    CERR=''
    CHILD=$(bash -c "
$1
source '$TP_DIR/tpipe.sh'
plead() { printf 'a\\303\\nb\\342\\202\\nJos\\351\\nlast\\n'; }
n=0; onrec() { n=\$(( n + 1 )); }
{
    TPipe.count -- plead; c=\$RESULT
    TPipe.each onrec -- plead
    TPipe.first -- plead; f=\${#RESULT}
} 2>'$TMPD/err'
s=\$'\\303\\251'
printf '%s|%s|%s|%s' \"\$c\" \"\$n\" \"\$f\" \"\${#s}\"
" 2>/dev/null)
    CERR=$(<"$TMPD/err")
}
TMPD="$(cd "$(kt_fixture_tmpdir)" && pwd)"
B53=$(( BASH_VERSINFO[0] * 100 + BASH_VERSINFO[1] >= 503 ))

kt_test_start "a readonly LC_ALL=C.UTF-8: no message on any record, the locale kept"
child 'export LC_ALL=C.UTF-8; readonly LC_ALL'
IFS='|' read -r c n f l <<< "$CHILD"
# 5.3: no bug, all 4; < 5.3: the prefix is skipped and the merge stays
# (how many records survive is not this row's point: the count is not checked)
ok=1
if (( B53 )) && [[ "$c" != 4 || "$n" != 4 ]]; then ok=0; fi
if [[ -z "$CERR" && $ok == 1 && "$l" == 1 ]]; then
    kt_test_pass "count=$c each=$n, no stderr, \${#é}=1"
else
    kt_test_fail "child='$CHILD' (want count/each 4 on 5.3, \${#é} 1) stderr='$CERR'"
fi

kt_test_start "a rejected LC_ALL over a UTF-8 LANG: no warning on any record, the locale kept"
child 'export LANG=C.UTF-8; export LC_ALL=xx_NOPE.UTF-8 2>/dev/null'
IFS='|' read -r c n f l <<< "$CHILD"
ok=1
if (( B53 )) && [[ "$c" != 4 || "$n" != 4 ]]; then ok=0; fi
if [[ "$CERR" != *setlocale* && $ok == 1 && "$l" == 1 ]]; then
    kt_test_pass "count=$c each=$n, no setlocale warning, \${#é}=1"
else
    kt_test_fail "child='$CHILD' (want count/each 4 on 5.3, \${#é} 1) stderr='$CERR'"
fi

kt_test_start "set -u, LC_ALL unset, LC_CTYPE=C.UTF-8: the sinks run (no unbound-variable exit), 4 records each"
child 'set -u; unset LC_ALL; export LC_CTYPE=C.UTF-8'
IFS='|' read -r c n f l <<< "$CHILD"
if [[ "$c" == 4 && "$n" == 4 && "$l" == 1 && -z "$CERR" ]]; then
    kt_test_pass "count=$c each=$n, no stderr, \${#é}=1"
else
    kt_test_fail "child='$CHILD' (want 4|4|..|1) stderr='$CERR'"
fi

kt_test_start "set -u, LC_ALL readonly but unset, LC_CTYPE=C.UTF-8: no message, no exit, the locale kept"
child 'set -u; unset LC_ALL; readonly LC_ALL; export LC_CTYPE=C.UTF-8'
IFS='|' read -r c n f l <<< "$CHILD"
ok=1
if (( B53 )) && [[ "$c" != 4 || "$n" != 4 ]]; then ok=0; fi
if [[ -n "$CHILD" && -z "$CERR" && $ok == 1 && "$l" == 1 ]]; then
    kt_test_pass "count=$c each=$n, no stderr, \${#é}=1"
else
    kt_test_fail "child='$CHILD' (want count/each 4 on 5.3, \${#é} 1) stderr='$CERR'"
fi

kt_test_log "008_ReadLocale.sh completed"
