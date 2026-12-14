#!/usr/bin/env bash
# 010_ReadonlyLocale.sh — a caller whose LC_ALL is readonly (kcl
# docs/dev/archive/ro-lcall/PLAN.md, rows 16): str mode cannot pin `local LC_ALL=C`
# there (bash refuses it with "readonly variable", and under `set -e` the
# shell ends). Each case in a child "$BASH" with `set -e` and
# inherit_errexit that makes LC_ALL readonly itself (readonly does not
# cross exec), before the unit is loaded:
#   * readonly LC_ALL=C: sort, binarySearch, firstIndexOf, lastIndexOf, min
#     and max in str mode give what an LC_ALL=C caller gets (byte order);
#   * readonly C.UTF-8, en_US.UTF-8 (SKIP where setlocale refuses it) and a
#     readonly unset LC_ALL with LANG=en_US.UTF-8: the same BYTE order (the
#     internal mode sb: the test builtin's strcmp), not the collation;
#   * posix mode set after the load (bash 5.3's test builtin collates
#     there): the same byte order, the caller's posix option kept;
#   * the shell survives every call, and nothing reaches stderr.

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
KTESTS_LIB_DIR="$SCRIPT_DIR/../../../ktests"
source "$KTESTS_LIB_DIR/ktest.sh"

UNIT="$(cd "$SCRIPT_DIR/.." && pwd)/tarray.sh"

TEST_NAME="$(basename "$0" .sh)"
kt_test_init "$TEST_NAME" "$SCRIPT_DIR" "$@"

TMP="$(cd "$(kt_fixture_tmpdir)" && pwd)"

kt_test_section "010: a readonly LC_ALL (str mode in byte order, no message, set -e survives)"

# the body: every str-mode member on a case-mixed, non-ASCII array
BODY='a=(b B a A "é" e "a b" Z "ж" "~")
TArray.sort a; printf "sort=%s|" "${a[*]}"
TArray.binarySearch a e; printf "bs=%s/%s|" "$?" "$RESULT"
TArray.binarySearch a c || :; printf "bsc=%s|" "$RESULT_CANDIDATE"
TArray.firstIndexOf a "a b"; printf "first=%s|" "$RESULT"
TArray.lastIndexOf a Z; printf "last=%s|" "$RESULT"
TArray.min a; printf "min=%s|" "$RESULT"
TArray.max a; printf "max=%s|" "$RESULT"
b=(Q "é" q R); TArray.sort b 1 2; printf "range=%s|" "${b[*]}"
echo END'
# child SETUP [AFTER [TAIL]] — the body after SETUP, `set -e` + inherit_errexit,
# the unit loaded after SETUP, AFTER run after the load, TAIL after the body;
# stderr into $TMP/err
child() {
    "$BASH" -c "unset LC_ALL LC_CTYPE LC_COLLATE LANG
export KBOOL_IMAGE=off
$1
set -e; shopt -s inherit_errexit
source '$UNIT'
${2-}
$BODY
${3-}" 2>"$TMP/err"
}
# the byte order as an LC_ALL=C caller (not readonly) gets it
ref=$(child "export LC_ALL=C")
kt_test_start "the reference (LC_ALL=C, not readonly): byte order, every member answered"
if [[ $ref == 'sort=A B Z a a b b e ~ é ж|bs=0/6|bsc=6|first=4|last=2|min=A|max=ж|range=Q q é R|END' ]]; then kt_test_pass ok
else kt_test_fail "got [$ref]"; fi

# usable LOCALE — rc 0 when bash takes LC_ALL=LOCALE without a warning
usable() { [[ -z $("$BASH" -c "LC_ALL=$1; :" 2>&1) ]]; }

for setup in 'readonly LC_ALL=C' 'readonly LC_ALL=POSIX' 'readonly LC_ALL=C.UTF-8' 'readonly LC_ALL=en_US.UTF-8' \
             'export LANG=en_US.UTF-8; readonly LC_ALL'; do
    kt_test_start "$setup + set -e: the str members in byte order, as LC_ALL=C; the shell goes on; stderr empty"
    loc=${setup#*LC_ALL=} loc=${loc#*LANG=} loc=${loc%%;*}
    if [[ $loc == *.UTF-8 ]] && ! usable "$loc"; then kt_test_pass "SKIP: setlocale refuses $loc here"; continue; fi
    r=$(child "$setup")
    err=$(<"$TMP/err")
    if [[ $r == "$ref" && -z $err ]]; then kt_test_pass ok
    else kt_test_fail "got [$r] want [$ref] stderr [${err:0:300}]"; fi
done

# posix mode (bash 5.3: the test builtin's < > collate there; 5.2 keeps
# strcmp): set after the load, under a readonly en_US.UTF-8 — the byte order
# still, and the caller's posix option still on after the calls
kt_test_start "readonly LC_ALL=en_US.UTF-8, set -o posix after the load: the str members in byte order, as LC_ALL=C; posix still on; stderr empty"
if ! usable en_US.UTF-8; then kt_test_pass "SKIP: setlocale refuses en_US.UTF-8 here"
elif ! "$BASH" -c 'set -o posix' 2>/dev/null; then kt_test_pass "SKIP: no set -o posix in this bash"
else
    r=$(child 'readonly LC_ALL=en_US.UTF-8' 'set -o posix' 'case :$SHELLOPTS: in *:posix:*) echo posix=on ;; *) echo posix=off ;; esac')
    err=$(<"$TMP/err")
    if [[ $r == "$ref"$'\n'"posix=on" && -z $err ]]; then kt_test_pass ok
    else kt_test_fail "got [$r] want [$ref posix=on] stderr [${err:0:300}]"; fi
fi

kt_test_log "010_ReadonlyLocale.sh completed"
