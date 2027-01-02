#!/usr/bin/env bash
# ListSshd - 003, the whole of it, over a real sshd.
source "$(dirname "${BASH_SOURCE[0]}")/trm_testlib.sh"
t_init ListSshd "$0" "$@"
source "$TRM_TESTS/trm_sshd.sh"
if real any; then
    knows "[127.0.0.1]:$PORT" hk
    kt_test_start "the folder of the test is the same one there"
    a=$("$KCL_SSH" -o BatchMode=yes -- host "cd '$TMP' && echo in; pwd" 2>"$TMP/err" </dev/null | tr -d '\r')
    if [[ $a == "in"$'\n'"$TMP" ]]; then
        kt_test_pass ok
        TRM_REAL=1
        source "$TRM_TESTS/003_List.sh"
    else
        # (an sshd of another runtime than ours: /c/... may not be there)
        if [[ -n ${KT_SSHD-} && $a == /* && $a != *in* ]]; then kt_test_pass "SKIP: the sshd is of a runtime with other paths"; else kt_test_fail "$a $(<"$TMP/err")"; fi
        real_done
    fi
fi
