#!/usr/bin/env bash
# 021_ReadonlyLocale.sh — the float engine for a caller whose LC_ALL is
# readonly (kcl docs/dev/archive/ro-lcall/PLAN.md, rows 3-4). The engine runs awk
# in the C locale (M15: gawk would print `2,5` in a comma locale): `export
# LC_ALL=C` in the co-process and an `LC_ALL=C` prefix on the `-W version`
# probe. Under a readonly LC_ALL both fail — the co-process is a subshell
# and keeps the attribute — with "readonly variable", and under `set -e`
# (+ inherit_errexit) the probe's substitution and the co-process end
# before awk runs. There awk is started as `env LC_ALL=C awk` instead. In a
# child "$BASH" with `set -e` + inherit_errexit that makes LC_ALL readonly
# itself (readonly does not cross exec), the awk forced by a wrapper as the
# only awk on PATH (it notes its LC_ALL, then runs the real awk; gawk
# hidden, so the `-W version` probe runs too):
#   * readonly C, C.UTF-8: math.feStart, sin and ln give what an LC_ALL=C
#     caller gets, the shell goes on, nothing on stderr;
#   * every awk the engine started (the probe, the co-process) had
#     LC_ALL=C.

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/_mathtest.sh"

kt_test_init "ReadonlyLocale" "$SCRIPT_DIR" "$@"

UNIT="$(cd "$SCRIPT_DIR/.." && pwd)/math.sh"
TMP="$(cd "$(kt_fixture_tmpdir)" && pwd)"

kt_test_section "021: the float engine under a readonly LC_ALL"

REAL_AWK="$(command -v awk)"
W="$TMP/w"
mkdir -p "$W"
printf '#!/bin/sh\nprintf "%%s\\n" "${LC_ALL-unset}" >> "%s/awklc"\nexec "%s" "$@"\n' "$TMP" "$REAL_AWK" > "$W/awk"
for t in rm env; do printf '#!/bin/sh\nexec "%s" "$@"\n' "$(command -v "$t")" > "$W/$t"; done
chmod +x "$W/awk" "$W/rm" "$W/env"

BODY='PATH="$1/w"
__MATH_FE_TIMEOUT=10
math.feStart; printf "start=%s " "$?"
math.sin 1; printf "sin=%s " "$RESULT"
math.ln 2.5; printf "ln=%s " "$RESULT"
math.feStop 2>/dev/null || :
echo END'
child() {
    rm -f "$TMP/awklc"
    "$BASH" -c "unset LC_ALL LC_CTYPE LC_NUMERIC LANG
export KBOOL_IMAGE=off
$1
set -e; shopt -s inherit_errexit
source '$UNIT'
$BODY" _ "$TMP" 2>"$TMP/err"
}
ref=$(child "export LC_ALL=C")
kt_test_start "the reference (LC_ALL=C, not readonly): the engine starts on the wrapper awk and answers sin 1, ln 2.5"
if [[ $ref == 'start=0 sin=0.84'*' ln=0.91'*' END' ]]; then kt_test_pass ok; else kt_test_fail "got [$ref] stderr [$(head -c 300 "$TMP/err")]"; fi

for L in C C.UTF-8; do
    kt_test_start "readonly LC_ALL=$L + set -e + inherit_errexit: the reference answers; the shell goes on; stderr empty"
    r=$(child "readonly LC_ALL=$L")
    err=$(<"$TMP/err")
    if [[ $r == "$ref" && -z $err ]]; then kt_test_pass ok
    else kt_test_fail "got [$r] want [$ref] stderr [${err:0:300}]"; fi
    kt_test_start "readonly LC_ALL=$L: every awk the engine started (the -W version probe, the co-process) had LC_ALL=C"
    lc=$(tr '\n' ' ' < "$TMP/awklc" 2>/dev/null)
    if [[ $lc =~ ^(C )+$ && $lc == 'C C'* ]]; then kt_test_pass "${lc}"; else kt_test_fail "the awks' LC_ALL: [$lc]"; fi
done

kt_test_log "021_ReadonlyLocale.sh completed"
