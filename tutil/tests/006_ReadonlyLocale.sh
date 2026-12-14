#!/usr/bin/env bash
# 006_ReadonlyLocale.sh — TUtil's CR filter for a caller whose LC_ALL is
# readonly (kcl docs/dev/archive/ro-lcall/PLAN.md, rows 14-15). The filter's sed
# runs under an `LC_ALL=C` prefix; a prefix assignment to a readonly LC_ALL
# prints "readonly variable" and, under `set -e`, ends the shell (inside an
# `if` too). There the sed is started as `env LC_ALL=C sed` instead. In a
# child "$BASH" with `set -e` + inherit_errexit that makes LC_ALL readonly
# itself (readonly does not cross exec), the strip path forced (the 005
# seams: `__TUTIL_TOOLS_STRIP_CR=0`, `_textMode = 1`, a bash function as
# the tool that writes the CRs):
#   * readonly C, C.UTF-8: `run` (with the `sed -u` probe of
#     tutil._sedOpts) and tutil._crStdin give the bytes an LC_ALL=C caller
#     gets (one line-end CR off, a Latin-1 byte kept), rc 0, the shell goes
#     on, nothing on stderr;
#   * every sed of the filter (a stand-in first on PATH that notes its
#     LC_ALL and runs the real sed) ran with LC_ALL=C.

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
KTESTS_LIB_DIR="$SCRIPT_DIR/../../../ktests"
source "$KTESTS_LIB_DIR/ktest.sh"

UNIT="$(cd "$SCRIPT_DIR/.." && pwd)/tutil.sh"

TEST_NAME="$(basename "$0" .sh)"
kt_test_init "$TEST_NAME" "$SCRIPT_DIR" "$@"

TMP="$(cd "$(kt_fixture_tmpdir)" && pwd)"

kt_test_section "006: the CR filter under a readonly LC_ALL"

# a sed stand-in: notes the LC_ALL it got, then runs the real sed
REAL_SED=$(command -v sed)
mkdir -p "$TMP/bin"
printf '#!/bin/sh\nprintf "%%s\\n" "${LC_ALL-unset}" >> "%s/sedlc"\nexec "%s" "$@"\n' "$TMP" "$REAL_SED" > "$TMP/bin/sed"
chmod +x "$TMP/bin/sed"

BODY='cr_tool() { printf "a 1\r\nb\351\r\nc\r\r\n"; }
TUtil.new u cr_tool
u._textMode = 1
__TUTIL_TOOLS_STRIP_CR=0
u.run > "$1/run.out"; printf "run=%s " "$?"
printf "x\r\ny\351\r\n" | tutil._crStdin cat > "$1/cr.out"; printf "cr=%s " "$?"
printf "opts=%s " "${__TUTIL_SED_OPTS[*]}"
od -An -tx1 "$1/run.out" "$1/cr.out" | tr -s " \n" " "
echo END'
child() {
    rm -f "$TMP/sedlc"
    PATH="$TMP/bin:$PATH" "$BASH" -c "unset LC_ALL LC_CTYPE LANG
export KBOOL_IMAGE=off
$1
set -e; shopt -s inherit_errexit
source '$UNIT'
$BODY" _ "$TMP" 2>"$TMP/err"
}
ref=$(child "export LC_ALL=C")
kt_test_start "the reference (LC_ALL=C, not readonly): the line-end CR off, the Latin-1 byte kept, rc 0 (the CR before it on the c line is the platform sed's)"
if [[ $ref == 'run=0 cr=0 opts='*' 61 20 31 0a 62 e9 0a 63 '*'0a 78 0a 79 e9 0a END' ]]; then kt_test_pass ok
else kt_test_fail "got [$ref]"; fi

for L in C C.UTF-8; do
    kt_test_start "readonly LC_ALL=$L + set -e: run and tutil._crStdin give the reference bytes, rc 0; the shell goes on; stderr empty"
    r=$(child "readonly LC_ALL=$L")
    err=$(<"$TMP/err")
    if [[ $r == "$ref" && -z $err ]]; then kt_test_pass ok
    else kt_test_fail "got [$r] want [$ref] stderr [${err:0:300}]"; fi
    kt_test_start "readonly LC_ALL=$L: every sed of the filter (the -u probe, run, _crStdin) ran with LC_ALL=C"
    lc=$(tr '\n' ' ' < "$TMP/sedlc" 2>/dev/null)
    if [[ $lc == 'C C C ' ]]; then kt_test_pass ok; else kt_test_fail "the seds' LC_ALL: [$lc]"; fi
done

kt_test_log "006_ReadonlyLocale.sh completed"
