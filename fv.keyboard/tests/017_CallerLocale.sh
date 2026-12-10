#!/usr/bin/env bash
# 017_CallerLocale.sh - a caller locale bash cannot restore (L-2): when a
# caller's LC_ALL (or, with LC_ALL empty, its LANG) names a locale setlocale
# rejects, bash cannot put it back after a `local LC_ALL`: the C of the scope
# just left stays and, for a non-empty LC_ALL, bash warns on each restore.
# Every entry point (decode, getKeyEvent from a file fd and its poll form,
# pollKeyEvent, layoutBase, decode inside $( )) runs in a child "$BASH" per
# caller kind; wanted: the keys (FV_KEY, FV_KEY_CHAR, FV_KEY_LEN in bytes,
# FV_KEY_BASE; an arrow, ж, Alt+ф, a CSI u key, an SGR and an X10 mouse
# report, an emoji) equal those of a plain LANG=C.UTF-8 caller, nothing on
# stderr, and the caller's probe (${#ж}: 1 in UTF-8, 2 in C) after EVERY
# call equal to the one before (each key decoded twice: the first call
# learns the caller, the second takes the cache). Caller kinds: LC_ALL empty
# with LANG C.UTF-8 / C; LC_ALL C; LC_ALL C.UTF-8; LC_ALL a rejected name
# over a UTF-8 LANG (plain and exported) and over a C shell; LC_ALL empty
# with a rejected LANG and the shell in UTF-8 / in C; the same under set -u
# and under nocasematch; a rejected LC_ALL under set -e; a readonly LC_ALL
# C / C.UTF-8 (RA-1: as it is, no message; the UTF-8 one counts characters,
# so only its probe and stderr are checked). Last, a locale variable changed
# between calls: LC_CTYPE=C.UTF-8 alone, then a rejected LC_MESSAGES set,
# exported, unset, a rejected LC_TIME exported (the cache key sees each).
# Each child also checks LC_ALL's declaration and exported value (declare -p,
# printenv) after the body: the same as before the unit loaded (LS=ok).
# The probe a row wants is the child shell's own, taken before the unit
# loads (sent back on the LS line): PROBE in the table is what glibc,
# Git-bash and Cygwin give; musl accepts any locale name (UTF-8) and macOS
# may too, so there a "rejected" name leaves the shell in UTF-8.

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fvk_testlib.sh"
fvk_init "$(basename "$0" .sh)" "$@"

kt_test_section "017: a caller locale bash cannot restore"

UNIT="$FVK_TESTS_DIR/../fv.keyboard.sh"
cat > "$FVK_TMP/body.sh" <<'EOF'
p=$'\xd0\xb6'
k=${#p}
keys=($'\e[A' $'\xd0\xb6' $'\e\xd1\x84' $'\e[97;5u' $'\e[<0;10;5M' $'\e[M\xc3\xa9!' $'\xf0\x9f\x98\x80')
for key in "${keys[@]}"; do
    fv.keyboard.decode "$key"; k+=${#p}
    fv.keyboard.decode "$key"; k+=${#p}
    printf '%s|%s|%s|%s\n' "$FV_KEY" "$FV_KEY_CHAR" "$FV_KEY_LEN" "$FV_KEY_BASE"
done
s=''
for key in "${keys[@]}"; do s+=$key; done
printf '%s' "$s" > "$1"
exec {FV_KEY_FD}< "$1"
o='reader:'
fv.keyboard.pollKeyEvent; k+=${#p}; o+="poll=$FV_KEY "
while fv.keyboard.getKeyEvent 0; do k+=${#p}; o+="$FV_KEY/$FV_KEY_CHAR/$FV_KEY_LEN "; done
k+=${#p}
exec {FV_KEY_FD}<&-
printf '%s\n' "$o"
fv.keyboard.layoutBase $'\xd1\x84'; k+=${#p}
r=$(fv.keyboard.decode $'\e[B'); k+=${#p}
printf 'base=%s sub=%s\n' "$RESULT" "$r"
printf 'K=%s\n' "$k"
EOF
# child ENV SETUP TAG — the body in a fresh bash started with ENV (the
# locale variables cleared first); SETUP runs before the unit loads, its
# own messages dropped (the rejected assignment warns once there); the
# body's stdout and stderr
child() {
    local -a envs=()
    read -r -a envs <<< "$1"
    env -u LC_ALL -u LC_CTYPE -u LANG -u LC_MESSAGES "${envs[@]}" "$BASH" -c "{ :
$2
} 2>/dev/null
__pp=\$'\xd0\xb6'; __p0=\${#__pp}; __ls0=\"\$(declare -p LC_ALL 2>/dev/null)|\$(printenv LC_ALL || :)\"
export KBOOL_IMAGE=off
source '$UNIT'
source '$FVK_TMP/${BODY:-body}.sh'
__ls1=\"\$(declare -p LC_ALL 2>/dev/null)|\$(printenv LC_ALL || :)\"; if [[ \$__ls1 == \"\$__ls0\" ]]; then echo LS=ok/\$__p0; else echo \"LS=[\$__ls1] was [\$__ls0]/\$__p0\"; fi" _ "$FVK_TMP/in.$3" 2>&1
}

ref=$(child 'LANG=C.UTF-8' '' ref)
refls=${ref##*$'\n'LS=} ref=${ref%$'\n'LS=*}
kt_test_start "the reference (LANG=C.UTF-8): kbUp, kbChar ж (2 bytes), kbAltA (base a), kbCtrlA, kbMouse twice, an emoji; the reader the same; layoutBase ф = a"
if [[ $ref == $'kbUp||3|\nkbChar|\xd0\xb6|2|\nkbAltA|\xd1\x84|3|a\nkbCtrlA|a|7|a\nkbMouse||10|\nkbMouse||6|\nkbChar|\xf0\x9f\x98\x80|4|\nreader:poll=kbUp '*$'\nbase=a sub=kbDown\nK='* ]]; then kt_test_pass ok
else kt_test_fail "got [${ref//$'\n'/ ; }]"; fi
refk=${ref##*K=} refe=${ref%K=*}

xx=xx_YY.UTF-8 no=xx_NOPE.UTF-8 i=0
# ENV|SETUP|PROBE (the caller's ${#ж}, 1 = UTF-8)|EVENTS (1: compared with the reference)
for cfg in "LANG=C.UTF-8||1|1" "LANG=C||2|1" "LC_ALL=C||2|1" "LC_ALL=C.UTF-8||1|1" \
    "LANG=C.UTF-8|LC_ALL=$no|1|1" "LANG=C.UTF-8|export LC_ALL=$no|1|1" "LANG=C|LC_ALL=$no|2|1" \
    "LANG=$xx|LC_ALL=C.UTF-8; unset LC_ALL|1|1" "LANG=$xx||2|1" \
    "LANG=C.UTF-8|LC_ALL=$no; set -u|1|1" "LANG=$xx|LC_ALL=C.UTF-8; unset LC_ALL; set -u|1|1" \
    "LANG=C.UTF-8|LC_ALL=$no; set -e|1|1" \
    "LANG=C.UTF-8|LC_ALL=$no; shopt -s nocasematch|1|1" "LANG=$xx|LC_ALL=C.UTF-8; unset LC_ALL; shopt -s nocasematch|1|1" \
    "LANG=C|readonly LC_ALL=C|2|1" "LANG=C|readonly LC_ALL=C.UTF-8|1|0"; do
    IFS='|' read -r env setup pr ev <<< "$cfg"
    i=$(( i + 1 ))
    out=$(child "$env" "$setup" "$i")
    ls=${out##*$'\n'LS=} out=${out%$'\n'LS=*}; p0=${ls##*/} ls=${ls%/*}; if [[ $p0 == [12] ]]; then pr=$p0; fi
    k=${out##*K=} e=${out%K=*}
    # (a readonly UTF-8 LC_ALL, ev 0: the reader takes characters there, so
    # how many keys it returns, and probes, is the platform's: any count)
    kn=${#refk} kd=', the keys of the reference'
    if (( ! ev )); then kn=${#k} kd=' (keys as characters: any count)'; fi
    printf -v kw '%*s' "$kn" ''; kw=${kw// /$pr}
    kt_test_start "env [$env] setup [$setup]: the probe stays $pr after every call, nothing on stderr$kd"
    if [[ $out == *setlocale* || $out == *readonly* || $out == *warning* ]]; then kt_test_fail "a message: [${out//$'\n'/ ; }]"
    elif [[ $k != "$kw" ]]; then kt_test_fail "probe per call [$k], want [$kw]"
    elif [[ $ls != ok ]]; then kt_test_fail "LC_ALL not kept: [$ls]"
    elif (( ev )) && [[ $e != "$refe" ]]; then kt_test_fail "keys [${e//$'\n'/ ; }] want [${refe//$'\n'/ ; }]"
    elif (( ! ev )) && [[ $e != *'reader:poll=kbUp '* ]]; then kt_test_fail "got [${e//$'\n'/ ; }]"
    else kt_test_pass "ok"; fi
done

# a locale variable changed between calls (critic p1): LANG and LC_ALL empty,
# LC_CTYPE=C.UTF-8, so a restore runs setlocale(LC_ALL, "") over the
# environment. LC_MESSAGES set to a rejected name (not exported: no effect),
# then exported (that setlocale now fails: a cached "restores" would leak
# C), unset, then an exported rejected LC_TIME; each key decoded twice
cat > "$FVK_TMP/body2.sh" <<'EOF'
p=$'\xd0\xb6'
k=${#p} o=''
d() {
    fv.keyboard.decode $'\e[A'; k+=${#p}; o+="$FV_KEY "
    fv.keyboard.decode $'\xd0\xb6'; k+=${#p}; o+="$FV_KEY_LEN "
}
d; d
{ LC_MESSAGES=xx_NOPE.UTF-8; } 2>/dev/null; d; d
{ export LC_MESSAGES; } 2>/dev/null; d; d
{ unset LC_MESSAGES; } 2>/dev/null; d
{ export LC_TIME=xx_NOPE.UTF-8; } 2>/dev/null; d; d
printf '%s\nK=%s\n' "$o" "$k"
EOF
out=$(BODY=body2 child 'LC_CTYPE=C.UTF-8' '' p1)
ls=${out##*$'\n'LS=} out=${out%$'\n'LS=*}; p0=${ls##*/} ls=${ls%/*}; if [[ $p0 == [12] ]]; then pr=$p0; fi
printf -v kw '%19s' ''; kw=${kw// /$pr}
printf -v ew '%9s' ''; ew=${ew// /kbUp 2 }
kt_test_start "LC_CTYPE=C.UTF-8 only, LC_MESSAGES set, exported, unset, LC_TIME exported (rejected names): the probe stays 1 after every call, the keys right, nothing on stderr, LC_ALL kept"
if [[ $out == *setlocale* || $out == *warning* ]]; then kt_test_fail "a message: [${out//$'\n'/ ; }]"
elif [[ $out != "$ew"$'\nK='"$kw" ]]; then kt_test_fail "got [${out//$'\n'/ ; }] want [$ew ; K=$kw]"
elif [[ $ls != ok ]]; then kt_test_fail "LC_ALL not kept: [$ls]"
else kt_test_pass "ok"; fi

kt_test_log "017_CallerLocale.sh completed"
