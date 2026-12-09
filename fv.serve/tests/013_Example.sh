#!/usr/bin/env bash
# 013_Example.sh - the examples form.sh and form.py in kcl/fv.serve/examples
# (P5_DESIGN.md §10.2, Q8; §8 row 013; stage 5c-2), headless: each run is
# `form.sh --fv-headless` / `form.py --fv-headless` with FVFORM_SCRIPT naming
# a file of command lines (one block per exec / dlg, the examples' test
# hook) and bin/fvserve through a wrapper (under timeout, its stderr to a
# file):
#   (a) OK with an empty name → the message box (answered) → the form again,
#       the name typed → OK: the exact line, status 0;
#   (b) the Cancel button, and Esc: `cancelled`, status 1;
#   (c) the role, the check box and the password's length reach the line (a
#       name with a blank and a backslash);
#   (d) no terminal for the UI (FV_TTY a missing file, no --fv-headless):
#       status 255, a line on stderr, nothing on stdout;
#   the python rows where a python 3.8+ runs (fvsv_python; else SKIP: ENV),
#   and the bash and python outputs and statuses identical for every run.
# Every run is under timeout (the example 90 s, its server 120 s).

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fvserve_testlib.sh"
fvsv_init "$(basename "$0" .sh)" "$@"
TMP=$FVW_TMP
ROOT="$(cd "$FVSV_TESTS_DIR/../../.." && pwd)"
EX="$(cd "$FVSV_TESTS_DIR/../examples" && pwd)"
CMD=$ROOT/bin/fvserve
T=$'\t'

# the scripts: (a), (b) the Cancel button / Esc, (c) — the wire's lines
printf '%s\n' "press${T}kbEnter" '' "press${T}kbEnter" '' "type${T}bob" "press${T}kbTab" "type${T}s3cret" \
    "press${T}kbTab${T}kbDown${T}kbTab" "type${T} " "press${T}kbEnter" > "$TMP/a.txt"
printf '%s\n' "press${T}kbTab${T}kbTab${T}kbTab${T}kbTab${T}kbTab${T}kbEnter" > "$TMP/b1.txt"
printf '%s\n' "press${T}kbEsc" > "$TMP/b2.txt"
printf '%s\n' "type${T}A\\\\B Lee" "press${T}kbTab" "type${T}pa ss word" "press${T}kbTab${T}kbDown${T}kbDown${T}kbTab" \
    "press${T}kbEnter" > "$TMP/c.txt"
WANT_A='user=bob role=admin mail=yes password=6 chars'
WANT_C='user=A\B Lee role=guest mail=no password=10 chars'

TITLES=(
    "(a) OK with an empty name → the message box → the name typed → OK: '$WANT_A', status 0"
    "(b) the Cancel button, then Esc: 'cancelled', status 1 (both)"
    "(c) the role, the check box, the password's length reach the line: '$WANT_C', status 0"
    "(d) no terminal for the UI: status 255, the example's line and the server's on stderr, nothing on stdout"
)

# run sh|py SCRIPT [ARG...] — one run: F_OUT (stdout, CR dropped), F_ERR (the
# example's and the server's stderr), F_RC
run() {
    local k=$1 s=$2 e
    shift 2
    : > "$TMP/srv.err"
    if [[ $k == sh ]]; then
        FVFORM_SCRIPT=$s FVSERVE=$TMP/fvs.sh FVSERVE_BASH=$BASH \
            "$KT_TIMEOUT" -k 5 90 "$BASH" "$EX/form.sh" "$@" > "$TMP/out" 2> "$TMP/err"
    else
        fvsv_pypath "$s"
        FVFORM_SCRIPT=$REPLY FVSERVE=$PSRV FVSERVE_BASH=$PBASH \
            "$KT_TIMEOUT" -k 5 90 "$FVSV_PY" -I -B "$PFORM" "$@" > "$TMP/out" 2> "$TMP/err"
    fi
    F_RC=$?
    F_OUT=$(<"$TMP/out") F_ERR=$(<"$TMP/err") e=$(<"$TMP/srv.err")
    F_ERR+=${e:+${F_ERR:+$'\n'}$e}
    F_OUT=${F_OUT//$'\r'/} F_ERR=${F_ERR//$'\r'/}
}
# side sh|py — the four rows for one example; ALL_<k> = every run's status and output
side() {
    local k=$1 a b
    ALL=''
    run "$k" "$TMP/a.txt" --fv-headless
    ALL+="a:$F_RC:$F_OUT|"
    kt_test_start "$k: ${TITLES[0]}"
    if [[ $F_RC == 0 && $F_OUT == "$WANT_A" && -z $F_ERR ]]; then kt_test_pass ok
    else kt_test_fail "rc $F_RC out [$F_OUT] err [${F_ERR:0:400}]"; fi

    run "$k" "$TMP/b1.txt" --fv-headless
    a="$F_RC:$F_OUT:$F_ERR"
    run "$k" "$TMP/b2.txt" --fv-headless
    b="$F_RC:$F_OUT:$F_ERR"
    ALL+="b:$a|$b|"
    kt_test_start "$k: ${TITLES[1]}"
    if [[ $a == '1:cancelled:' && $b == '1:cancelled:' ]]; then kt_test_pass ok
    else kt_test_fail "Cancel [${a:0:300}] Esc [${b:0:300}]"; fi

    run "$k" "$TMP/c.txt" --fv-headless
    ALL+="c:$F_RC:$F_OUT|"
    kt_test_start "$k: ${TITLES[2]}"
    if [[ $F_RC == 0 && $F_OUT == "$WANT_C" && -z $F_ERR ]]; then kt_test_pass ok
    else kt_test_fail "rc $F_RC out [$F_OUT] err [${F_ERR:0:400}]"; fi

    FV_TTY=$TMP/none/tty TERM=xterm-256color run "$k" "$TMP/b2.txt"
    ALL+="d:$F_RC:$F_OUT"
    kt_test_start "$k: ${TITLES[3]}"
    if [[ $F_RC == 255 && -z $F_OUT && $F_ERR == "form.$k: "*'fvserve: no terminal ('*'tty)' ]]; then kt_test_pass "${F_ERR//$'\n'/ | }"
    else kt_test_fail "rc $F_RC out [$F_OUT] err [${F_ERR:0:400}]"; fi
    printf -v "ALL_$k" '%s' "$ALL"
}

if ! kt_need_timeout; then
    for t in "${TITLES[@]}"; do kt_test_start "sh: $t"; kt_test_pass "SKIP: $KT_TIMEOUT_WHY"; done
    for t in "${TITLES[@]}" "the bash and python outputs and statuses identical"; do
        kt_test_start "py: $t"; kt_test_pass "SKIP: $KT_TIMEOUT_WHY"
    done
else
    # the server through a wrapper: under timeout (120 s), its stderr to srv.err
    printf 'exec %q -k 5 120 %q %q "$@" 2>> %q\n' "$KT_TIMEOUT" "$BASH" "$CMD" "$TMP/srv.err" > "$TMP/fvs.sh"
    side sh
    if ! fvsv_python; then
        for t in "${TITLES[@]}" "the bash and python outputs and statuses identical"; do
            kt_test_start "py: $t"; kt_test_pass "SKIP: ENV: no python 3.8+"
        done
    else
        fvsv_pypath "$TMP/fvs.sh"; PSRV=$REPLY
        fvsv_pypath "$BASH"; PBASH=$REPLY
        fvsv_pypath "$EX/form.py"; PFORM=$REPLY
        side py
        kt_test_start "py: the bash and python outputs and statuses identical (every run; FVSV_PY=$FVSV_PY)"
        if [[ $ALL_sh == "$ALL_py" ]]; then kt_test_pass ok; else kt_test_fail "sh [$ALL_sh] py [$ALL_py]"; fi
    fi
fi

kt_test_log "013_Example.sh completed"
