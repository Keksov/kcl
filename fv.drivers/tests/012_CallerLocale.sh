#!/usr/bin/env bash
# 012_CallerLocale.sh - a caller locale bash cannot restore (L-2): getEvent
# over keys, a mouse report and bracketed pastes (FV_EV_ID = the paste's
# bytes, counted in the C locale through fv.keyboard._inC) in a child
# "$BASH" per caller kind; wanted: the events of a plain LANG=C.UTF-8
# caller, nothing on stderr, the caller's probe (${#ж}: 1 in UTF-8, 2 in C)
# after EVERY getEvent equal to the one before. Caller kinds: LC_ALL empty
# with LANG C.UTF-8 / C; LC_ALL C; LC_ALL C.UTF-8; LC_ALL a rejected name
# over a UTF-8 LANG (plain and exported) and over a C shell; LC_ALL empty
# with a rejected LANG and the shell in UTF-8 / in C; the same under set -u;
# a readonly LC_ALL C.
# Each child also checks LC_ALL's declaration and exported value (declare -p,
# printenv) after the body: the same as before the unit loaded (LS=ok).
# The probe a row wants is the child shell's own, taken before the unit
# loads (sent back on the LS line): PROBE in the table is what glibc,
# Git-bash and Cygwin give; musl accepts any locale name (UTF-8) and macOS
# may too, so there a "rejected" name leaves the shell in UTF-8.

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fvd_testlib.sh"
fvd_init "$(basename "$0" .sh)" "$@"

kt_test_section "012: a caller locale bash cannot restore"

UNIT="$FVD_TESTS_DIR/../fv.drivers.sh"
cat > "$FVD_TMP/body.sh" <<'EOF'
p=$'\xd0\xb6'
k=${#p}
printf '%s' $'\e[200~\xd0\xb6\xd0\xb8\xe4\xb8\xad\e[201~x\e[A\e[200~ab\xf0\x9f\x98\x80\e[201~\xd0\xb6\e[<0;3;4M' > "$1"
exec {FV_KEY_FD}< "$1"
o=''
while fv.drivers.getEvent 0; do
    k+=${#p}
    [[ $FV_EV_WHAT == evNothing ]] && break
    if [[ $FV_EV_WHAT == evCommand ]]; then o+="$FV_EV_COMMAND:$FV_EV_INFO:$FV_EV_ID|"
    elif [[ $FV_EV_WHAT == evKeyDown ]]; then o+="$FV_EV_KEY:$FV_EV_CHAR|"
    else o+="$FV_EV_WHAT|"; fi
done
exec {FV_KEY_FD}<&-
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
source '$FVD_TMP/body.sh'
__ls1=\"\$(declare -p LC_ALL 2>/dev/null)|\$(printenv LC_ALL || :)\"; if [[ \$__ls1 == \"\$__ls0\" ]]; then echo LS=ok/\$__p0; else echo \"LS=[\$__ls1] was [\$__ls0]/\$__p0\"; fi" _ "$FVD_TMP/in.$3" 2>&1
}

ref=$(child 'LANG=C.UTF-8' '' ref)
refls=${ref##*$'\n'LS=} ref=${ref%$'\n'LS=*}
kt_test_start "the reference (LANG=C.UTF-8): a paste of жи中 (7 bytes), x, Up, a paste with an emoji (6 bytes), ж, a mouse press"
if [[ $ref == $'cmPasteText:\xd0\xb6\xd0\xb8\xe4\xb8\xad:7|kbChar:x|kbUp:|cmPasteText:ab\xf0\x9f\x98\x80:6|kbChar:\xd0\xb6|evMouseDown|\nK='* ]]; then kt_test_pass ok
else kt_test_fail "got [${ref//$'\n'/ ; }]"; fi
refk=${ref##*K=} refe=${ref%K=*}

xx=xx_YY.UTF-8 no=xx_NOPE.UTF-8 i=0
for cfg in "LANG=C.UTF-8||1" "LANG=C||2" "LC_ALL=C||2" "LC_ALL=C.UTF-8||1" \
    "LANG=C.UTF-8|LC_ALL=$no|1" "LANG=C.UTF-8|export LC_ALL=$no|1" "LANG=C|LC_ALL=$no|2" \
    "LANG=$xx|LC_ALL=C.UTF-8; unset LC_ALL|1" "LANG=$xx||2" \
    "LANG=C.UTF-8|LC_ALL=$no; set -u|1" "LANG=$xx|LC_ALL=C.UTF-8; unset LC_ALL; set -u|1" "LANG=C|readonly LC_ALL=C|2"; do
    IFS='|' read -r env setup pr <<< "$cfg"
    i=$(( i + 1 ))
    out=$(child "$env" "$setup" "$i")
    ls=${out##*$'\n'LS=} out=${out%$'\n'LS=*}; p0=${ls##*/} ls=${ls%/*}; if [[ $p0 == [12] ]]; then pr=$p0; fi
    k=${out##*K=} e=${out%K=*}
    printf -v kw '%*s' "${#refk}" ''; kw=${kw// /$pr}
    kt_test_start "env [$env] setup [$setup]: the events of the reference, the probe stays $pr after every getEvent, nothing on stderr"
    if [[ $out == *setlocale* || $out == *readonly* || $out == *warning* ]]; then kt_test_fail "a message: [${out//$'\n'/ ; }]"
    elif [[ $k != "$kw" ]]; then kt_test_fail "probe per call [$k], want [$kw]"
    elif [[ $ls != ok ]]; then kt_test_fail "LC_ALL not kept: [$ls]"
    elif [[ $e != "$refe" ]]; then kt_test_fail "events [${e//$'\n'/ ; }] want [${refe//$'\n'/ ; }]"
    else kt_test_pass "ok"; fi
done

kt_test_log "012_CallerLocale.sh completed"
