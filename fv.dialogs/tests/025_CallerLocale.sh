#!/usr/bin/env bash
# 025_CallerLocale.sh - a caller locale bash cannot restore (L-2): the input
# line's regional-indicator test (fv.dialogs._ilRI, the flag pairs a cursor
# move or a delete keeps whole) looks at bytes in the C locale, now through
# fv.video._inc's scope; when the caller's LC_ALL (or, with LC_ALL empty,
# its LANG) names a locale setlocale rejects, a plain `local LC_ALL` would
# warn on its restore and leave C. In a child "$BASH" per caller kind: the
# test over a regional indicator (U+1F1E9), a flag pair, ж, é and an emoji,
# twice each; wanted: the answers of a plain LANG=C.UTF-8 caller (1 for the
# indicators only), nothing on stderr, the caller's probe (${#ж}: 1 in
# UTF-8, 2 in C) after every call equal to the one before. Caller kinds:
# LC_ALL empty with LANG C.UTF-8 / C; LC_ALL C; LC_ALL C.UTF-8; LC_ALL a
# rejected name over a UTF-8 LANG (plain and exported) and over a C shell;
# LC_ALL empty with a rejected LANG and the shell in UTF-8 / in C; the same
# under set -u; a readonly LC_ALL C.
# Each child also checks LC_ALL's declaration and exported value (declare -p,
# printenv) after the body: the same as before the unit loaded (LS=ok).
# The probe a row wants is the child shell's own, taken before the unit
# loads (sent back on the LS line): PROBE in the table is what glibc,
# Git-bash and Cygwin give; musl accepts any locale name (UTF-8) and macOS
# may too, so there a "rejected" name leaves the shell in UTF-8.

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fvg_testlib.sh"
fvg_init "$(basename "$0" .sh)" "$@"

kt_test_section "025: a caller locale bash cannot restore"

UNIT="$FVG_TESTS_DIR/../fv.dialogs.sh"
TMP=$(cd "$(kt_fixture_tmpdir)" && pwd)
cat > "$TMP/l_body.sh" <<'EOF'
p=$'\xd0\xb6'
k=${#p} o=''
for s in $'\xf0\x9f\x87\xa9' $'\xf0\x9f\x87\xa9\xf0\x9f\x87\xaa' $'\xd0\xb6' $'\xc3\xa9' $'\xf0\x9f\x98\x80' a; do
    for i in 1 2; do
        if fv.dialogs._ilRI "$s"; then o+=1; else o+=0; fi
        k+=${#p}
    done
done
printf '%s\nK=%s\n' "$o" "$k"
EOF
child() {
    local -a envs=()
    read -r -a envs <<< "$1"
    env -u LC_ALL -u LC_CTYPE -u LANG -u LC_MESSAGES "${envs[@]}" "$BASH" -c "{ :
$2
} 2>/dev/null
__pp=\$'\xd0\xb6'; __p0=\${#__pp}; __ls0=\"\$(declare -p LC_ALL 2>/dev/null)|\$(printenv LC_ALL || :)\"
export KBOOL_IMAGE=off
source '$UNIT' || exit 9
source '$TMP/l_body.sh'
__ls1=\"\$(declare -p LC_ALL 2>/dev/null)|\$(printenv LC_ALL || :)\"; if [[ \$__ls1 == \"\$__ls0\" ]]; then echo LS=ok/\$__p0; else echo \"LS=[\$__ls1] was [\$__ls0]/\$__p0\"; fi" 2>&1
}

ref=$(child 'LANG=C.UTF-8' '')
refls=${ref##*$'\n'LS=} ref=${ref%$'\n'LS=*}
kt_test_start "the reference (LANG=C.UTF-8): a regional indicator and a flag pair yes, ж / é / an emoji / ASCII no"
if [[ $ref == $'111100000000\nK='* ]]; then kt_test_pass ok
else kt_test_fail "got [${ref//$'\n'/ ; }]"; fi
refk=${ref##*K=} refe=${ref%K=*}

xx=xx_YY.UTF-8 no=xx_NOPE.UTF-8
for cfg in "LANG=C.UTF-8||1" "LANG=C||2" "LC_ALL=C||2" "LC_ALL=C.UTF-8||1" \
    "LANG=C.UTF-8|LC_ALL=$no|1" "LANG=C.UTF-8|export LC_ALL=$no|1" "LANG=C|LC_ALL=$no|2" \
    "LANG=$xx|LC_ALL=C.UTF-8; unset LC_ALL|1" "LANG=$xx||2" \
    "LANG=C.UTF-8|LC_ALL=$no; set -u|1" "LANG=$xx|LC_ALL=C.UTF-8; unset LC_ALL; set -u|1" "LANG=C|readonly LC_ALL=C|2"; do
    IFS='|' read -r env setup pr <<< "$cfg"
    out=$(child "$env" "$setup")
    ls=${out##*$'\n'LS=} out=${out%$'\n'LS=*}; p0=${ls##*/} ls=${ls%/*}; if [[ $p0 == [12] ]]; then pr=$p0; fi
    k=${out##*K=} e=${out%K=*}
    printf -v kw '%*s' "${#refk}" ''; kw=${kw// /$pr}
    kt_test_start "env [$env] setup [$setup]: the answers of the reference, the probe stays $pr after every call, nothing on stderr"
    if [[ $out == *setlocale* || $out == *readonly* || $out == *warning* ]]; then kt_test_fail "a message: [${out//$'\n'/ ; }]"
    elif [[ $k != "$kw" ]]; then kt_test_fail "probe per call [$k], want [$kw]"
    elif [[ $ls != ok ]]; then kt_test_fail "LC_ALL not kept: [$ls]"
    elif [[ $e != "$refe" ]]; then kt_test_fail "answers [${e//$'\n'/ ; }] want [${refe//$'\n'/ ; }]"
    else kt_test_pass "ok"; fi
done

kt_test_log "025_CallerLocale.sh completed"
