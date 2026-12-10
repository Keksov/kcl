#!/usr/bin/env bash
# 019_CallerLocale.sh - a caller locale bash cannot restore (L-2): fv.dlg's
# own C scopes (the gauge's line cut, the textbox's read and line split) and
# `LC_ALL=C read` prefixes (the gauge's reads) run in a UTF-8 caller's
# locale as it is; when the caller's LC_ALL (or, with LC_ALL empty, its
# LANG) names a locale setlocale rejects, each of their restores would warn
# and leave C. fv.dlg._call / fv.dlg.begin run through fv.video._gu, which
# gives such a caller a locale that restores for the call. One scene per
# caller kind in a child "$BASH": a msgbox (Enter), an inputbox (a typed
# 'Ж€'), a gauge (percentages and a UTF-8 prompt, native and split reads),
# a textbox of a UTF-8 file, a begin / run / end session; wanted: the
# answers of a plain LANG=C.UTF-8 caller, nothing on stderr, the caller's
# probe (${#ж}: 1 in UTF-8, 2 in C) after EVERY call equal to the one before.
# Caller kinds: LC_ALL empty with LANG C.UTF-8 / C; LC_ALL C; LC_ALL
# C.UTF-8; LC_ALL a rejected name over a UTF-8 LANG (plain and exported) and
# over a C shell; LC_ALL empty with a rejected LANG and the shell in UTF-8 /
# in C; the same under set -u; a readonly LC_ALL C.
# Each child also checks LC_ALL's declaration and exported value (declare -p,
# printenv) after the body: the same as before the unit loaded (LS=ok).
# The probe a row wants is the child shell's own, taken before the unit
# loads (sent back on the LS line): PROBE in the table is what glibc,
# Git-bash and Cygwin give; musl accepts any locale name (UTF-8) and macOS
# may too, so there a "rejected" name leaves the shell in UTF-8.

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fvdlg_testlib.sh"
fvdl_init "$(basename "$0" .sh)" "$@"

kt_test_section "019: a caller locale bash cannot restore"

UNIT="$FVDL_TESTS_DIR/../fv.dlg.sh"
TMP=$FVW_TMP
printf '\r' > "$TMP/l_enter"
printf '\xd0\x96\xe2\x82\xac\r' > "$TMP/l_typed"
printf 'first line\n\xd0\x96\xd1\x83\xd0\xba \xe6\xbc\xa2\n\nlast\n' > "$TMP/l_text.txt"
cat > "$TMP/l_body.sh" <<'EOF'
p=$'\xd0\xb6'
k=${#p} o=''
fv.dlg.run --fv-headless --fv-keys "$2/l_enter" --fv-out /dev/null --msgbox 'Hi' 6 30
o+="msgbox $?|"; k+=${#p}
fv.dlg.run --fv-headless --fv-keys "$2/l_typed" --fv-out /dev/null --inputbox 'Name:' 8 40 init
o+="inputbox $? [$RESULT]|"; k+=${#p}
for mode in 0 1; do
    __FV_DL_NSPLIT=$mode
    fv.dlg.run --fv-headless --fv-out /dev/null --gauge 'G' 0 0 < <(printf '10\n'; sleep 0.1; printf '40\nXXX\n50\n\xd0\x96\xe2\x82\xac ok\nXXX\n'; sleep 0.1)
    o+="gauge$mode $? ${__FV_DL_G[pct]} ${__FV_DL_G[text]}|"; k+=${#p}
done
fv.dlg.run --fv-headless --fv-keys "$2/l_enter" --fv-out /dev/null --textbox "$2/l_text.txt" 0 0
o+="textbox $?|"; k+=${#p}
fv.dlg.begin --fv-headless --fv-keys "$2/l_enter" --fv-out /dev/null; o+="begin $?|"; k+=${#p}
fv.dlg.run --msgbox 'In a session' 6 30; o+="session msgbox $?|"; k+=${#p}
fv.dlg.end; o+="end $?|"; k+=${#p}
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
__ls1=\"\$(declare -p LC_ALL 2>/dev/null)|\$(printenv LC_ALL || :)\"; if [[ \$__ls1 == \"\$__ls0\" ]]; then echo LS=ok/\$__p0; else echo \"LS=[\$__ls1] was [\$__ls0]/\$__p0\"; fi" _ "$UNIT" "$TMP" 2>&1
}

ref=$(child 'LANG=C.UTF-8' '')
refls=${ref##*$'\n'LS=} ref=${ref%$'\n'LS=*}
kt_test_start "the reference (LANG=C.UTF-8): msgbox 0, inputbox 0 [Ж€], the gauge 0 / 50 / 'Ж€ ok' in both read modes, textbox 0, a session"
if [[ $ref == $'msgbox 0|inputbox 0 [\xd0\x96\xe2\x82\xac]|gauge0 0 50 \xd0\x96\xe2\x82\xac ok|gauge1 0 50 \xd0\x96\xe2\x82\xac ok|textbox 0|begin 0|session msgbox 0|end 0|\nK='* ]]; then kt_test_pass ok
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

kt_test_log "019_CallerLocale.sh completed"
