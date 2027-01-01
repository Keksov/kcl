#!/usr/bin/env bash
# States - the contract's second half: the same answers, and the shell left as it was, under more states
# of the caller's shell (the first ones: 001).
source "$(dirname "${BASH_SOURCE[0]}")/trm_testlib.sh"
t_init States "$0" "$@"
mkdir "$TMP/d" "$TMP/d/sub"; printf abc > "$TMP/d/a b"; : > "$TMP/d/"$'\303\251'

kt_test_section "007: the caller's shell"
source "$TRM_TESTS/trm_states.sh"
st "IFS empty" "IFS=''"
st "IFS=x" 'IFS=x'
st "IFS of signs and letters" "IFS='%/.#:|abcdefprt~0123456789'"
st "an ERR, a RETURN and a DEBUG trap" "set -ET; trap ': err' ERR; trap ': ret' RETURN; trap ': dbg' DEBUG"
st "the C locale" '' LC_ALL=C
st "no locale at all" '' -u LC_ALL
st "a readonly LC_ALL=C" 'readonly LC_ALL' LC_ALL=C
st "a readonly LC_ALL=C.UTF-8, set -eu, nocasematch" 'readonly LC_ALL=C.UTF-8; set -eu; shopt -s nocasematch'
st "a readonly LC_ALL that is unset" 'readonly LC_ALL' -u LC_ALL LANG=C.UTF-8
t_done
