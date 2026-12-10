#!/usr/bin/env bash
# 015_CallerLocale.sh - a caller locale bash cannot restore (L-2): the
# server's own C scopes (fv.serve._readb, _lf, _split) and its split read's
# `LC_ALL=C read` prefix run in a UTF-8 caller's locale as it is; when the
# caller's LC_ALL (or, with LC_ALL empty, its LANG) names a locale setlocale
# rejects, each of their restores would warn and leave C. fv.serve.main runs
# the session through fv.video._gu, which gives such a caller a locale that
# restores for the session. One session per caller kind in a child "$BASH"
# (the sourced face, headless): lines with an escaped field and a UTF-8
# field, a window with a UTF-8 title and a get, in the native read and with
# the split read forced (a pipe in two pieces); wanted: the events of a
# plain LANG=C.UTF-8 caller, nothing on stderr, the caller's probe (${#ж}: 1
# in UTF-8, 2 in C) after each session equal to the one before. Caller
# kinds: LC_ALL empty with LANG C.UTF-8 / C; LC_ALL C; LC_ALL C.UTF-8;
# LC_ALL a rejected name over a UTF-8 LANG (plain and exported) and over a C
# shell; LC_ALL empty with a rejected LANG and the shell in UTF-8 / in C;
# the same under set -u; a readonly LC_ALL C.
# Each child also checks LC_ALL's declaration and exported value (declare -p,
# printenv) after the body: the same as before the unit loaded (LS=ok).
# The probe a row wants is the child shell's own, taken before the unit
# loads (sent back on the LS line): PROBE in the table is what glibc,
# Git-bash and Cygwin give; musl accepts any locale name (UTF-8) and macOS
# may too, so there a "rejected" name leaves the shell in UTF-8.

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fvserve_testlib.sh"
fvsv_init "$(basename "$0" .sh)" "$@"

kt_test_section "015: a caller locale bash cannot restore"

UNIT="$(cd "$FVSV_TESTS_DIR/.." && pwd)/fv.serve.sh"
TMP=$FVW_TMP
T=$'\t'
printf 'sync\ta\\tb\nsync\t\xd0\x96\xe2\x82\xac\nwindow\tw\t0\t0\t20\t6\t\xd0\x96\xd1\x83\xd0\xba\t1\ninput\ti\tw\t0\t0\t10\t5\tv\nset\ti\t\xd0\x96\xd1\x83\xd0\xba\nget\ti\nclose\tw\nquit\n' > "$TMP/l.cmds"
cat > "$TMP/l_body.sh" <<'EOF'
p=$'\xd0\xb6'
k=${#p}
fv.serve.main --fv-headless --fv-size 40x12 --fv-idle 0.02,0.1 < "$1/l.cmds" > "$1/l1.ev"
o="rc=$?"; k+=${#p}
__FVS_NSPLIT=1
fv.serve.main --fv-headless --fv-size 40x12 --fv-idle 0.02,0.1 < <(printf 'sync\ta\n'; sleep 0.2; printf 'sync\t\xd0\x96\xe2\x82\xac\nquit\n') > "$1/l2.ev"
o+=" rc=$?"; k+=${#p}
printf '%s\n' "$o"
cat "$1/l1.ev" "$1/l2.ev"
printf 'K=%s\n' "$k"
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
__ls1=\"\$(declare -p LC_ALL 2>/dev/null)|\$(printenv LC_ALL || :)\"; if [[ \$__ls1 == \"\$__ls0\" ]]; then echo LS=ok/\$__p0; else echo \"LS=[\$__ls1] was [\$__ls0]/\$__p0\"; fi" _ "$TMP" 2>&1
}

ref=$(child 'LANG=C.UTF-8' '')
refls=${ref##*$'\n'LS=} ref=${ref%$'\n'LS=*}
kt_test_start "the reference (LANG=C.UTF-8): rc 0 twice; hello, the synced fields (an escaped TAB echoed escaped, 'Ж€' whole), the window's events, bye quit; the split session the same fields"
if [[ $ref == "rc=0 rc=0"$'\n'"hello${T}fvserve${T}1${T}40${T}12"$'\n'"sync${T}a\\tb"$'\n'"sync${T}Ж€"$'\n'*"bye${T}quit"$'\n'"hello${T}fvserve${T}1${T}40${T}12"$'\n'"sync${T}a"$'\n'"sync${T}Ж€"$'\n'"bye${T}quit"$'\n'"K="* ]]; then kt_test_pass ok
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
    kt_test_start "env [$env] setup [$setup]: the events of the reference, the probe stays $pr after each session, nothing on stderr"
    if [[ $out == *setlocale* || $out == *readonly* || $out == *warning* ]]; then kt_test_fail "a message: [${out//$'\n'/ ; }]"
    elif [[ $k != "$kw" ]]; then kt_test_fail "probe per session [$k], want [$kw]"
    elif [[ $ls != ok ]]; then kt_test_fail "LC_ALL not kept: [$ls]"
    elif [[ $e != "$refe" ]]; then kt_test_fail "events [${e//$'\n'/ ; }] want [${refe//$'\n'/ ; }]"
    else kt_test_pass "ok"; fi
done

kt_test_log "015_CallerLocale.sh completed"
