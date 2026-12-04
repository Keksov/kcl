#!/usr/bin/env bash
# 043_G6_ReturnContract.sh — decision D3 + default R8 for tfile.
#
# Before P3 every member answered by printing, so reading one cost a fork and
# a member that wrote to stdout could not double as a predicate. The contract
# is now kcl/README.md 1.1-1.3:
#
#   * a DIRECT call prints NOTHING and leaves the value in RESULT;
#   * inside `$( )` the value is printed exactly ONCE (old callers keep working);
#   * a predicate answers with its exit status as well (R8), with true/false
#     still in RESULT;
#   * an error is rc 1 + RESULT='' and prints nothing.

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
KTESTS_LIB_DIR="$SCRIPT_DIR/../../../ktests"
source "$KTESTS_LIB_DIR/ktest.sh"

TFILE_DIR="$SCRIPT_DIR/.."
UNIT="$TFILE_DIR/tfile.sh"
source "$UNIT"

kt_test_init "G6_ReturnContract" "$SCRIPT_DIR" "$@"

W="$(cd "$(kt_fixture_tmpdir)" && pwd)"
OUT="$W/stdout.txt"
F="$W/rc.txt"
printf 'hello' > "$F"

silent_direct() {   # TITLE EXPECTED-RESULT MEMBER ARGS...
    local title="$1" want="$2"; shift 2
    kt_test_start "$title"
    RESULT="__unset__"
    : > "$OUT"
    "$@" > "$OUT" 2>&1 || :
    local printed; printed="$(<"$OUT")"
    if [[ -n "$printed" ]]; then
        kt_test_fail "$title: a direct call printed '$printed'"
    elif [[ "$RESULT" != "$want" ]]; then
        kt_test_fail "$title: RESULT='$RESULT', expected '$want'"
    else
        kt_test_pass "$title"
    fi
}

capture_once() {   # TITLE EXPECTED MEMBER ARGS...
    local title="$1" want="$2"; shift 2
    kt_test_start "$title"
    local got; got="$("$@")" || :
    if [[ "$got" == "$want" ]]; then
        kt_test_pass "$title"
    else
        kt_test_fail "$title (expected '$want', got '$got')"
    fi
}

rc_is() {   # TITLE EXPECTED-RC MEMBER ARGS...
    local title="$1" want="$2"; shift 2
    kt_test_start "$title"
    local rc=0
    "$@" >/dev/null 2>&1 || rc=$?
    if (( rc == want )); then
        kt_test_pass "$title (rc $rc)"
    else
        kt_test_fail "$title (rc $rc, expected $want)"
    fi
}

# --- direct calls are silent -----------------------------------------------
silent_direct "readAllText: direct call is silent and sets RESULT [D3]" \
    "hello" tfile.readAllText "$F"
silent_direct "readAllLines: direct call is silent and sets RESULT [D3]" \
    "hello" tfile.readAllLines "$F"
silent_direct "readAllBytes: direct call is silent and sets RESULT [D3]" \
    "hello" tfile.readAllBytes "$F"
silent_direct "exists: direct call is silent and sets RESULT [D3, R8]" \
    "true" tfile.exists "$F"
silent_direct "getAttributes: direct call is silent and sets RESULT [D3]" \
    "faNormal" tfile.getAttributes "$F"
silent_direct "fileAttributesToInteger: direct call is silent [D3]" \
    "1" tfile.fileAttributesToInteger "[faReadOnly]"
silent_direct "integerToFileAttributes: direct call is silent [D3]" \
    "[ReadOnly]" tfile.integerToFileAttributes 1
silent_direct "openRead: direct call is silent and RESULTs the handle [D3]" \
    "$F" tfile.openRead "$F"
silent_direct "createText: direct call is silent and RESULTs the handle [D3]" \
    "$W/ct.txt" tfile.createText "$W/ct.txt"

# --- $( ) still prints exactly once ----------------------------------------
capture_once "\$( ) prints readAllText exactly once [D3]" "hello" \
    tfile.readAllText "$F"
capture_once "\$( ) prints exists exactly once [D3, R8]" "true" \
    tfile.exists "$F"
capture_once "\$( ) prints 'false' for a missing file [D3, R8]" "false" \
    tfile.exists "$W/nosuch.txt"
capture_once "\$( ) prints integerToFileAttributes exactly once [D3]" "[ReadOnly, Archive]" \
    tfile.integerToFileAttributes 33

# X-ECHO: an appended value that looks like an echo option must be written.
kt_test_start "appendAllText writes '-neE' verbatim [X-ECHO, G6-03]"
A="$W/ap.txt"; : > "$A"
tfile.appendAllText "$A" "-neE"
if [[ "$(( $(wc -c < "$A") ))" == "4" ]]; then
    kt_test_pass "4 bytes"
else
    kt_test_fail "$(( $(wc -c < "$A") )) bytes"
fi

kt_test_start "readAllText round-trips a value that looks like an echo option [X-ECHO]"
RESULT="__unset__"
tfile.readAllText "$A" >/dev/null
if [[ "$RESULT" == "-neE" ]]; then
    kt_test_pass "RESULT=-neE"
else
    kt_test_fail "RESULT=$(printf '%q' "$RESULT")"
fi

# --- predicates answer with rc (R8) ----------------------------------------
rc_is "exists on a file -> rc 0 [R8]"        0 tfile.exists "$F"
rc_is "exists on a missing file -> rc 1 [R8]" 1 tfile.exists "$W/nosuch.txt"
rc_is "exists on a directory -> rc 1 [R8]"   1 tfile.exists "$W"

# --- the error contract ----------------------------------------------------
kt_test_start "readAllText of a missing file: rc 1, RESULT empty, silent [1.2]"
RESULT="__unset__"
: > "$OUT"
rc=0
tfile.readAllText "$W/nosuch.txt" > "$OUT" 2>&1 || rc=$?
printed="$(<"$OUT")"
if (( rc == 1 )) && [[ -z "$RESULT" && -z "$printed" ]]; then
    kt_test_pass "rc 1, RESULT empty, silent"
else
    kt_test_fail "rc=$rc RESULT='$RESULT' printed='$printed'"
fi

kt_test_start "getAttributes of a missing file: rc 1, RESULT empty, silent [1.2]"
RESULT="__unset__"
: > "$OUT"
rc=0
tfile.getAttributes "$W/nosuch.txt" > "$OUT" 2>&1 || rc=$?
printed="$(<"$OUT")"
if (( rc == 1 )) && [[ -z "$RESULT" && -z "$printed" ]]; then
    kt_test_pass "rc 1, RESULT empty, silent"
else
    kt_test_fail "rc=$rc RESULT='$RESULT' printed='$printed'"
fi

# --- the locale self-heal (D6) ---------------------------------------------
kt_test_start "the unit exports a UTF-8 LC_CTYPE into a bare environment [D6]"
out="$(env -u LC_ALL -u LC_CTYPE -u LANG bash -c "
source '$UNIT'
d=\$(mktemp -d '$W/locale.XXXXXX')
printf 'дом' > \"\$d/f.txt\"
tfile.readAllText \"\$d/f.txt\" >/dev/null
printf '%s|%s' \"\${LC_CTYPE:-}\" \"\${#RESULT}\"
rm -rf -- \"\$d\"" 2>&1)"
if [[ "$out" == "C.UTF-8|3" ]]; then
    kt_test_pass "$out"
else
    kt_test_fail "got '$out', expected 'C.UTF-8|3'"
fi

# --- booleans under set -e -------------------------------------------------
kt_test_start "a false predicate under set -e reaches the caller through if/|| [1.3, D7]"
out="$(bash -c "set -eu
source '$UNIT'
if tfile.exists /no/such/file; then printf 'yes'; else printf 'no'; fi
tfile.exists /no/such/file || printf ' or-ok'
printf ' end'" 2>&1)"
if [[ "$out" == "no or-ok end" ]]; then
    kt_test_pass "$out"
else
    kt_test_fail "got '$out'"
fi

# --- readAllText / readAllBytes / readAllLines FILE read straight into RESULT --
# The text is read into RESULT itself (no local copy, no `tpath._ret "$big"`):
# the contract above must hold for a file longer than the size floor too, in
# every read mode (auto, fast path forced, old byte-wise path forced).
RBIG="$W/rbig.txt"
RPAD="$(printf 'q%.0s' {1..6000})"
printf '%s\nsecond line\r\n\n' "$RPAD" > "$RBIG"
RWANT="${RPAD}"$'\nsecond line\r\n\n'
rd_members=(tfile.readAllText tfile.readAllBytes tfile.readAllLines)

_rd_local() {   # MEMBER FILE: a caller's own `local RESULT` receives the value
    local RESULT="__mine__"
    "$1" "$2" > /dev/null
    printf '%sx' "$RESULT"
}

for mode in "" fast slow; do
    __TFILE_READ_MODE="$mode"
    for m in "${rd_members[@]}"; do
        tag="${m#tfile.} [${mode:-auto}]"

        kt_test_start "$tag: a direct call on a big file prints nothing, RESULT holds every byte"
        RESULT="__unset__"; : > "$OUT"; rc=0
        "$m" "$RBIG" > "$OUT" 2>&1 || rc=$?
        printed="$(<"$OUT")"
        if (( rc == 0 )) && [[ -z "$printed" && "$RESULT" == "$RWANT" ]]; then
            kt_test_pass "rc 0, silent, ${#RESULT} chars"
        else
            kt_test_fail "rc=$rc printed=${#printed} chars, RESULT=${#RESULT} chars (want ${#RWANT})"
        fi

        kt_test_start "$tag: inside \$( ) the text is printed exactly once, newlines kept"
        out="$("$m" "$RBIG"; printf x)"
        if [[ "$out" == "${RWANT}x" ]]; then
            kt_test_pass "printed once"
        else
            kt_test_fail "printed ${#out} chars (want $(( ${#RWANT} + 1 )))"
        fi

        kt_test_start "$tag: a caller's local RESULT receives the value, the global one is untouched"
        RESULT="__global__"
        got="$(_rd_local "$m" "$RBIG")"
        if [[ "$got" == "${RWANT}x" && "$RESULT" == "__global__" ]]; then
            kt_test_pass "value in the caller's local"
        else
            kt_test_fail "local got ${#got} chars, global RESULT='${RESULT:0:20}'"
        fi

        kt_test_start "$tag: a caller's own __tf_r survives"
        __tf_r="__keep__"
        "$m" "$RBIG" > /dev/null
        if [[ "$__tf_r" == "__keep__" ]]; then
            kt_test_pass "__tf_r untouched"
        else
            kt_test_fail "__tf_r='${__tf_r:0:20}'"
        fi
        unset __tf_r

        kt_test_start "$tag: a missing file after a successful read: rc 1, RESULT empty, silent"
        "$m" "$RBIG" > /dev/null
        : > "$OUT"; rc=0
        "$m" "$W/no_such_big.txt" > "$OUT" 2>&1 || rc=$?
        printed="$(<"$OUT")"
        out="$("$m" "$W/no_such_big.txt"; printf x)"
        if (( rc == 1 )) && [[ -z "$RESULT" && -z "$printed" && "$out" == x ]]; then
            kt_test_pass "rc 1, RESULT '', nothing printed"
        else
            kt_test_fail "rc=$rc RESULT=${#RESULT} chars printed=${#printed} chars out='${out:0:20}'"
        fi

        kt_test_start "$tag: set -eu and an ERR trap do not fire on a good or a missing file"
        out="$(__TFILE_READ_MODE="$mode" bash -c "set -eu; set -E
source '$UNIT'
trap 'printf ERRTRAP' ERR
$m '$RBIG'; n=\${#RESULT}
$m '$W/no_such_big.txt' || printf ' miss-rc=%s' \"\$?\"
printf ' n=%s end' \"\$n\"" 2>&1)"
        if [[ "$out" == " miss-rc=1 n=${#RWANT} end" ]]; then
            kt_test_pass "$out"
        else
            kt_test_fail "got '$out'"
        fi
    done
done
__TFILE_READ_MODE=""
