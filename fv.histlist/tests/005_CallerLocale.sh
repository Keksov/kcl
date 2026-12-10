#!/usr/bin/env bash
# 005_CallerLocale.sh - a caller locale bash cannot restore (L-2): the byte
# count of a non-ASCII string in a UTF-8 caller (fv.histlist._bytes, the C
# locale) must not leave bash's setlocale warning nor the C locale behind
# when the caller's LC_ALL (or, with LC_ALL empty, its LANG) names a locale
# setlocale rejects. One scene per caller kind in a child "$BASH": adds of
# ASCII, Cyrillic, CJK and emoji strings under a 40-byte store (the record
# sizes decide which strings are dropped), the lists and the bytes in use
# printed; wanted: the answers of a plain LANG=C.UTF-8 caller, nothing on
# stderr, the caller's probe (${#ж}) after EVERY add equal to the one
# before. Caller kinds: LC_ALL empty with LANG C.UTF-8 / C; LC_ALL C;
# LC_ALL C.UTF-8; LC_ALL a rejected name over a UTF-8 LANG (plain and
# exported) and over a C shell; LC_ALL empty with a rejected LANG and the
# shell in UTF-8 / in C; the same under set -u; a readonly LC_ALL C.
# Each child also checks LC_ALL's declaration and exported value (declare -p,
# printenv) after the body: the same as before the unit loaded (LS=ok).
# The probe a row wants is the child shell's own, taken before the unit
# loads (sent back on the LS line): PROBE in the table is what glibc,
# Git-bash and Cygwin give; musl accepts any locale name (UTF-8) and macOS
# may too, so there a "rejected" name leaves the shell in UTF-8.

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fvh_testlib.sh"
fvh_init "$(basename "$0" .sh)" "$@"

kt_test_section "005: a caller locale bash cannot restore"

UNIT="$FVH_TESTS_DIR/../fv.histlist.sh"
cat > "$FVH_TMP/body.sh" <<'EOF'
p=$'\xd0\xb6'
k=${#p}
FV_HISTORY_SIZE=40
for s in 'one two' $'\xd0\xb6\xd1\x83\xd0\xba \xd0\xb6\xd1\x83\xd0\xba' $'\xe4\xb8\xad\xe6\x96\x87' x $'\xf0\x9f\x98\x80 ok' $'\xd0\xb6\xd1\x83\xd0\xba \xd0\xb6\xd1\x83\xd0\xba' 'last one'; do
    fv.histlist.historyAdd 1 "$s"; k+=${#p}
done
fv.histlist.historyCount 1
o="n=$RESULT used=$__FV_HL_USED"
for (( i = 0; i < 6; i++ )); do fv.histlist.historyStr 1 "$i" && o+="|$RESULT"; done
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
source '$UNIT'
source '$FVH_TMP/body.sh'
__ls1=\"\$(declare -p LC_ALL 2>/dev/null)|\$(printenv LC_ALL || :)\"; if [[ \$__ls1 == \"\$__ls0\" ]]; then echo LS=ok/\$__p0; else echo \"LS=[\$__ls1] was [\$__ls0]/\$__p0\"; fi" 2>&1
}

ref=$(child 'LANG=C.UTF-8' '')
refls=${ref##*$'\n'LS=} ref=${ref%$'\n'LS=*}
kt_test_start "the reference (LANG=C.UTF-8): the 40-byte store keeps the newest strings that fit (records of UTF-8 bytes + 3, the empty store 1)"
if [[ $ref == $'n=3 used=38|last one|\xd0\xb6\xd1\x83\xd0\xba \xd0\xb6\xd1\x83\xd0\xba|\xf0\x9f\x98\x80 ok\nK='* ]]; then kt_test_pass ok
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
    kt_test_start "env [$env] setup [$setup]: the answers of the reference, the probe stays $pr after every add, nothing on stderr"
    if [[ $out == *setlocale* || $out == *readonly* || $out == *warning* ]]; then kt_test_fail "a message: [${out//$'\n'/ ; }]"
    elif [[ $k != "$kw" ]]; then kt_test_fail "probe per add [$k], want [$kw]"
    elif [[ $ls != ok ]]; then kt_test_fail "LC_ALL not kept: [$ls]"
    elif [[ $e != "$refe" ]]; then kt_test_fail "answers [${e//$'\n'/ ; }] want [${refe//$'\n'/ ; }]"
    else kt_test_pass "ok"; fi
done

kt_test_log "005_CallerLocale.sh completed"
