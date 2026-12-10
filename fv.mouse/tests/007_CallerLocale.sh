#!/usr/bin/env bash
# 007_CallerLocale.sh - a caller locale bash cannot restore (L-2): when a
# caller's LC_ALL (or, with LC_ALL empty, its LANG) names a locale setlocale
# rejects, bash cannot put it back after decode's `local LC_ALL`: the C of
# the scope stays and, for a non-empty LC_ALL, bash warns on each restore.
# decode runs in a child "$BASH" per caller kind over SGR reports (press,
# release, wheel, Ctrl+drag past column 223), X10 reports (ASCII bytes and
# bytes past 0x7F), a malformed report, and once inside $( ); wanted: the
# fields of a plain LANG=C.UTF-8 caller, nothing on stderr, and the caller's
# probe (${#ж}: 1 in UTF-8, 2 in C) after EVERY call equal to the one before
# (each report decoded twice: the first call learns the caller, the second
# takes the cache). Caller kinds: LC_ALL empty with LANG C.UTF-8 / C; LC_ALL
# C; LC_ALL C.UTF-8; LC_ALL a rejected name over a UTF-8 LANG (plain and
# exported) and over a C shell; LC_ALL empty with a rejected LANG and the
# shell in UTF-8 / in C; the same under set -u and under nocasematch; a
# readonly LC_ALL C (RA-1: as it is, no message). Last, a locale variable
# changed between calls: LC_CTYPE=C.UTF-8 alone, then a rejected LC_MESSAGES
# set, exported, unset, a rejected LC_TIME exported (the cache key sees each).
# Each child also checks LC_ALL's declaration and exported value (declare -p,
# printenv) after the body: the same as before the unit loaded (LS=ok).
# The probe a row wants is the child shell's own, taken before the unit
# loads (sent back on the LS line): PROBE in the table is what glibc,
# Git-bash and Cygwin give; musl accepts any locale name (UTF-8) and macOS
# may too, so there a "rejected" name leaves the shell in UTF-8.

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/../../../ktests/ktest.sh"
source "$SCRIPT_DIR/../fv.mouse.sh"
kt_test_init "$(basename "$0" .sh)" "$SCRIPT_DIR" "$@"

kt_test_section "007: a caller locale bash cannot restore"

UNIT="$SCRIPT_DIR/../fv.mouse.sh"
TMP="$(cd "$(kt_fixture_tmpdir)" && pwd)"
cat > "$TMP/body.sh" <<'EOF'
p=$'\xd0\xb6'
k=${#p}
for r in $'\e[<0;10;5M' $'\e[<0;10;5m' $'\e[<64;3;4M' $'\e[<48;300;2M' $'\e[M !!' $'\e[M#\xc0\xff' bad; do
    fv.mouse.decode "$r" 2>/dev/null; k+=${#p}
    fv.mouse.decode "$r" 2>/dev/null; printf '%s:%s %s %s %s %s\n' "$?" "$FV_MOUSE_WHAT" "$FV_MOUSE_BUTTON" "$FV_MOUSE_X" "$FV_MOUSE_Y" "$FV_MOUSE_MODS"; k+=${#p}
done
w=$(fv.mouse.decode $'\e[<2;1;1M'); k+=${#p}
printf 'sub=%s\nK=%s\n' "$w" "$k"
EOF
# child ENV SETUP — the body in a fresh bash started with ENV (the locale
# variables cleared first); SETUP runs before the unit loads, its own
# messages dropped; the body's stdout and stderr (decode's own debug lines
# for the malformed report go to /dev/null in the body)
child() {
    local -a envs=()
    read -r -a envs <<< "$1"
    env -u LC_ALL -u LC_CTYPE -u LANG -u LC_MESSAGES "${envs[@]}" "$BASH" -c "{ :
$2
} 2>/dev/null
__pp=\$'\xd0\xb6'; __p0=\${#__pp}; __ls0=\"\$(declare -p LC_ALL 2>/dev/null)|\$(printenv LC_ALL || :)\"
export KBOOL_IMAGE=off
source '$UNIT'
source '$TMP/${BODY:-body}.sh'
__ls1=\"\$(declare -p LC_ALL 2>/dev/null)|\$(printenv LC_ALL || :)\"; if [[ \$__ls1 == \"\$__ls0\" ]]; then echo LS=ok/\$__p0; else echo \"LS=[\$__ls1] was [\$__ls0]/\$__p0\"; fi" 2>&1
}

ref=$(child 'LANG=C.UTF-8' '')
refls=${ref##*$'\n'LS=} ref=${ref%$'\n'LS=*}
kt_test_start "the reference (LANG=C.UTF-8): press, release, wheel, Ctrl+drag at 299, X10 at 0 0 and a release past 0x7F, a malformed report rc 1, a right press in \$( )"
if [[ $ref == $'0:down 1 9 4 0\n0:up 1 9 4 0\n0:wheel 4 2 3 0\n0:move 1 299 1 4\n0:down 1 0 0 0\n0:up 0 159 222 0\n1: 0 0 0 0\nsub=down\nK='* ]]; then kt_test_pass ok
else kt_test_fail "got [${ref//$'\n'/ ; }]"; fi
refk=${ref##*K=} refe=${ref%K=*}

xx=xx_YY.UTF-8 no=xx_NOPE.UTF-8
# ENV|SETUP|PROBE (the caller's ${#ж}, 1 = UTF-8)
for cfg in "LANG=C.UTF-8||1" "LANG=C||2" "LC_ALL=C||2" "LC_ALL=C.UTF-8||1" \
    "LANG=C.UTF-8|LC_ALL=$no|1" "LANG=C.UTF-8|export LC_ALL=$no|1" "LANG=C|LC_ALL=$no|2" \
    "LANG=$xx|LC_ALL=C.UTF-8; unset LC_ALL|1" "LANG=$xx||2" \
    "LANG=C.UTF-8|LC_ALL=$no; set -u|1" "LANG=$xx|LC_ALL=C.UTF-8; unset LC_ALL; set -u|1" \
    "LANG=C.UTF-8|LC_ALL=$no; shopt -s nocasematch|1" "LANG=C|readonly LC_ALL=C|2"; do
    IFS='|' read -r env setup pr <<< "$cfg"
    out=$(child "$env" "$setup")
    ls=${out##*$'\n'LS=} out=${out%$'\n'LS=*}; p0=${ls##*/} ls=${ls%/*}; if [[ $p0 == [12] ]]; then pr=$p0; fi
    k=${out##*K=} e=${out%K=*}
    printf -v kw '%*s' "${#refk}" ''; kw=${kw// /$pr}
    kt_test_start "env [$env] setup [$setup]: the fields of the reference, the probe stays $pr after every call, nothing on stderr"
    if [[ $out == *setlocale* || $out == *readonly* || $out == *warning* ]]; then kt_test_fail "a message: [${out//$'\n'/ ; }]"
    elif [[ $k != "$kw" ]]; then kt_test_fail "probe per call [$k], want [$kw]"
    elif [[ $ls != ok ]]; then kt_test_fail "LC_ALL not kept: [$ls]"
    elif [[ $e != "$refe" ]]; then kt_test_fail "fields [${e//$'\n'/ ; }] want [${refe//$'\n'/ ; }]"
    else kt_test_pass "ok"; fi
done

# a locale variable changed between calls (critic p1): LANG and LC_ALL empty,
# LC_CTYPE=C.UTF-8, so a restore runs setlocale(LC_ALL, "") over the
# environment. LC_MESSAGES set to a rejected name (not exported: no effect),
# then exported (that setlocale now fails: a cached "restores" would leak
# C), unset, then an exported rejected LC_TIME; each report decoded twice
cat > "$TMP/body2.sh" <<'EOF'
p=$'\xd0\xb6'
k=${#p} o=''
d() {
    fv.mouse.decode $'\e[<0;10;5M'; k+=${#p}; o+="$FV_MOUSE_WHAT,$FV_MOUSE_X "
    fv.mouse.decode $'\e[M#\xc0\xff'; k+=${#p}; o+="$FV_MOUSE_WHAT,$FV_MOUSE_X "
}
d; d
{ LC_MESSAGES=xx_NOPE.UTF-8; } 2>/dev/null; d; d
{ export LC_MESSAGES; } 2>/dev/null; d; d
{ unset LC_MESSAGES; } 2>/dev/null; d
{ export LC_TIME=xx_NOPE.UTF-8; } 2>/dev/null; d; d
printf '%s\nK=%s\n' "$o" "$k"
EOF
out=$(BODY=body2 child 'LC_CTYPE=C.UTF-8' '')
ls=${out##*$'\n'LS=} out=${out%$'\n'LS=*}; p0=${ls##*/} ls=${ls%/*}; if [[ $p0 == [12] ]]; then pr=$p0; fi
printf -v kw '%19s' ''; kw=${kw// /$pr}
printf -v ew '%9s' ''; ew=${ew// /down,9 up,159 }
kt_test_start "LC_CTYPE=C.UTF-8 only, LC_MESSAGES set, exported, unset, LC_TIME exported (rejected names): the probe stays 1 after every call, the fields right, nothing on stderr, LC_ALL kept"
if [[ $out == *setlocale* || $out == *warning* ]]; then kt_test_fail "a message: [${out//$'\n'/ ; }]"
elif [[ $out != "$ew"$'\nK='"$kw" ]]; then kt_test_fail "got [${out//$'\n'/ ; }] want [$ew ; K=$kw]"
elif [[ $ls != ok ]]; then kt_test_fail "LC_ALL not kept: [$ls]"
else kt_test_pass "ok"; fi

kt_test_log "007_CallerLocale.sh completed"
