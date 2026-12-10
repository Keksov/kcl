#!/usr/bin/env bash
# 028_CallerLocale.sh - fv.video._gu (L-2), the guard fv.dlg and fv.serve
# run their entry points through: a unit's own C scopes (`local LC_ALL=C`)
# and `LC_ALL=C read` prefixes run in a UTF-8 caller's locale as it is, and
# where the caller's LC_ALL (or, with LC_ALL empty, its LANG) names a locale
# setlocale rejects, each restore warns and leaves C. Under _gu every such
# restore comes back. In a child "$BASH" per caller kind a scene runs
# through _gu twice (the second time an entry point that runs itself
# through it, __fvv_gu stopping the second round): the probe (${#ж}) at the
# start of the scene, in a C scope, after it, after a prefixed read, after
# a nested C scope; wanted: the scene sees the caller's probe everywhere
# but inside the C scopes (2), the caller's probe after each _gu call is
# the one before, the read gets its line, nothing on stderr, rc passed on.
# Caller kinds: LC_ALL empty with LANG C.UTF-8 / C; LC_ALL C; LC_ALL
# C.UTF-8; POSIX; LC_ALL a rejected name over a UTF-8 LANG (plain and
# exported) and over a C shell; LC_ALL empty with a rejected LANG and the
# shell in UTF-8 / in C; the same under set -u and nocasematch; a readonly
# LC_ALL C / C.UTF-8 (RA-1: nothing swapped, the scene in it as it is).
# Each child also checks LC_ALL's declaration and exported value (declare -p,
# printenv) after the body: the same as before the unit loaded (LS=ok).
# The probe a row wants is the child shell's own, taken before the unit
# loads (sent back on the LS line): PROBE in the table is what glibc,
# Git-bash and Cygwin give; musl accepts any locale name (UTF-8) and macOS
# may too, so there a "rejected" name leaves the shell in UTF-8.

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fvv_testlib.sh"
fvv_init "$(basename "$0" .sh)" "$@"

kt_test_section "028: fv.video._gu, a caller locale bash cannot restore"

UNIT="$FVV_TESTS_DIR/../fv.video.sh"
printf 'a line\n' > "$FVV_TMP/l.txt"
cat > "$FVV_TMP/l_body.sh" <<'EOF'
p=$'\xd0\xb6'
cs() { if [[ ${LC_ALL[@]@a} != *r* ]]; then local LC_ALL=C; fi; r+=${#p}; if (( $# )); then cs; r+=${#p}; fi; }
scene() {
    r+="[${#p}"
    cs; r+=${#p}
    if [[ ${LC_ALL[@]@a} == *r* ]]; then IFS= read -r l < "$1"; else LC_ALL=C IFS= read -r l < "$1"; fi
    r+="${#p}:$l:"
    cs 1; r+="${#p}]"
    return 3
}
entry() {
    if [[ -z ${__fvv_gu-} ]]; then fv.video._gu entry "$@"; return; fi
    scene "$@"
}
r='' k=${#p}
fv.video._gu scene "$1"; r+="rc$?"; k+=${#p}
entry "$1"; r+="rc$?"; k+=${#p}
printf '%s\nK=%s\n' "$r" "$k"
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
source '$FVV_TMP/l_body.sh'
__ls1=\"\$(declare -p LC_ALL 2>/dev/null)|\$(printenv LC_ALL || :)\"; if [[ \$__ls1 == \"\$__ls0\" ]]; then echo LS=ok/\$__p0; else echo \"LS=[\$__ls1] was [\$__ls0]/\$__p0\"; fi" _ "$FVV_TMP/l.txt" 2>&1
}

xx=xx_YY.UTF-8 no=xx_NOPE.UTF-8
# ENV|SETUP|PROBE (the caller's ${#ж}, 1 = UTF-8)|C scopes in C (0: a readonly UTF-8, as it is)
for cfg in "LANG=C.UTF-8||1|1" "LANG=C||2|1" "LC_ALL=C||2|1" "LC_ALL=C.UTF-8||1|1" "LC_ALL=POSIX||2|1" \
    "LANG=C.UTF-8|LC_ALL=$no|1|1" "LANG=C.UTF-8|export LC_ALL=$no|1|1" "LANG=C|LC_ALL=$no|2|1" \
    "LANG=$xx|LC_ALL=C.UTF-8; unset LC_ALL|1|1" "LANG=$xx||2|1" \
    "LANG=C.UTF-8|LC_ALL=$no; set -u|1|1" "LANG=$xx|LC_ALL=C.UTF-8; unset LC_ALL; set -u|1|1" \
    "LANG=C.UTF-8|LC_ALL=$no; shopt -s nocasematch|1|1" \
    "LANG=C|readonly LC_ALL=C|2|1" "LANG=C|readonly LC_ALL=C.UTF-8|1|0"; do
    IFS='|' read -r env setup pr cc <<< "$cfg"
    out=$(child "$env" "$setup")
    ls=${out##*$'\n'LS=} out=${out%$'\n'LS=*}; p0=${ls##*/} ls=${ls%/*}; if [[ $p0 == [12] ]]; then pr=$p0; fi
    c=2; if (( ! cc )); then c=$pr; fi
    w="[$pr$c$pr$pr:a line:$c$c$c$pr]"
    want="${w}rc3${w}rc3"$'\n'"K=$pr$pr$pr"
    kt_test_start "env [$env] setup [$setup]: the scene sees $pr, its C scopes $c, the read its line, rc 3; the probe $pr after each call; nothing on stderr"
    if [[ $out == "$want" && $ls == ok ]]; then kt_test_pass ok
    else kt_test_fail "got [${out//$'\n'/ ; }] want [${want//$'\n'/ ; }], LC_ALL kept: [$ls]"; fi
done

kt_test_log "028_CallerLocale.sh completed"
