#!/usr/bin/env bash
# 068_ReadonlyLocale.sh — compareTo (P5-F1: ordinal byte order) for a
# caller whose LC_ALL is readonly (kcl docs/dev/archive/ro-lcall/PLAN.md, row 17):
# its `local LC_ALL=C` cannot be made there (bash refuses it with "readonly
# variable", and under `set -e` the shell ends). In a child "$BASH" with
# `set -e` and inherit_errexit that makes LC_ALL readonly itself (readonly
# does not cross exec), before the unit is loaded:
#   * readonly C / POSIX: the same answers as an LC_ALL=C caller;
#   * readonly C.UTF-8, en_US.UTF-8, de_DE.UTF-8 (SKIP where setlocale
#     refuses it) and a readonly unset LC_ALL with LANG=en_US.UTF-8: byte
#     order still (the test builtin's strcmp), never the collation
#     (en_US / de_DE: a < B);
#   * a subshell caller ($( )) gets the answer on stdout as before;
#   * posix mode set after the load (bash 5.3's test builtin collates
#     there): byte order still, the caller's posix option kept;
#   * the shell survives, nothing on stderr.

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/../../../ktests/ktest.sh"
kt_test_init "ReadonlyLocale" "$SCRIPT_DIR" "$@"
UNIT="$(cd "$SCRIPT_DIR/.." && pwd)/tstringhelper.sh"
TMP="$(cd "$(kt_fixture_tmpdir)" && pwd)"

kt_test_section "068: compareTo under a readonly LC_ALL"

BODY='for p in "a B" "B a" "a a" "é f" "f é" "ab a" "Z ~" "ж é"; do
    string.compareTo ${p% *} ${p#* }; printf "%s " "$RESULT"
done
printf "sub=%s " "$(string.compareTo a B)"
echo END'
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
ref=$(child "export LC_ALL=C")
kt_test_start "the reference (LC_ALL=C, not readonly): byte order"
if [[ $ref == '1 -1 0 1 -1 1 -1 1 sub=1 END' ]]; then kt_test_pass ok; else kt_test_fail "got [$ref]"; fi

usable() { [[ -z $("$BASH" -c "LC_ALL=$1; :" 2>&1) ]]; }
for setup in 'readonly LC_ALL=C' 'readonly LC_ALL=POSIX' 'readonly LC_ALL=C.UTF-8' 'readonly LC_ALL=en_US.UTF-8' \
             'readonly LC_ALL=de_DE.UTF-8' 'export LANG=en_US.UTF-8; readonly LC_ALL'; do
    kt_test_start "$setup + set -e: compareTo in byte order, as LC_ALL=C; the shell goes on; stderr empty"
    loc=${setup#*LC_ALL=} loc=${loc#*LANG=} loc=${loc%%;*}
    if [[ $loc == *.UTF-8 ]] && ! usable "$loc"; then kt_test_pass "SKIP: setlocale refuses $loc here"; continue; fi
    r=$(child "$setup")
    err=$(<"$TMP/err")
    if [[ $r == "$ref" && -z $err ]]; then kt_test_pass ok
    else kt_test_fail "got [$r] want [$ref] stderr [${err:0:300}]"; fi
done

# posix mode (bash 5.3: the test builtin's < > collate there; 5.2 keeps
# strcmp): set after the load, under a readonly en_US.UTF-8
kt_test_start "readonly LC_ALL=en_US.UTF-8, set -o posix after the load: compareTo in byte order, as LC_ALL=C; posix still on; stderr empty"
if ! usable en_US.UTF-8; then kt_test_pass "SKIP: setlocale refuses en_US.UTF-8 here"
elif ! "$BASH" -c 'set -o posix' 2>/dev/null; then kt_test_pass "SKIP: no set -o posix in this bash"
else
    r=$(child 'readonly LC_ALL=en_US.UTF-8' 'set -o posix' 'case :$SHELLOPTS: in *:posix:*) echo posix=on ;; *) echo posix=off ;; esac')
    err=$(<"$TMP/err")
    if [[ $r == "$ref"$'\n'"posix=on" && -z $err ]]; then kt_test_pass ok
    else kt_test_fail "got [$r] want [$ref posix=on] stderr [${err:0:300}]"; fi
fi

kt_test_log "068_ReadonlyLocale.sh completed"
