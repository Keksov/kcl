#!/usr/bin/env bash
# 016_ReadonlyLocale.sh - a caller whose LC_ALL is readonly (RA-1): the
# entry points cannot pin LC_ALL=C (bash refuses a `local LC_ALL` there
# with "readonly variable"), so they run in the locale as it is. Each case
# in a child "$BASH" that makes LC_ALL readonly itself (readonly does not
# cross exec), against the same LC_ALL not readonly:
#   * readonly LC_ALL=C.UTF-8 and readonly LC_ALL=C: decode and getKeyEvent
#     (from a file fd) give the same FV_KEY, FV_KEY_CHAR, FV_KEY_SEQ (the
#     whole input) and FV_KEY_BASE for an arrow, F5, Alt+x, Ctrl+Left,
#     UTF-8 characters (ж, €), an SGR mouse report, Alt + a Cyrillic letter (the layout
#     tables: kbAltA) and a CSI u key; FV_KEY_LEN the same for the ASCII
#     keys (under a readonly UTF-8 LC_ALL it counts characters, not bytes:
#     README, Decoding rules);
#   * the same for a readonly LC_ALL that is unset (`readonly LC_ALL`), the
#     locale from LC_CTYPE (C.UTF-8, C);
#   * Alt + a letter under a readonly en_US.UTF-8 with globasciiranges
#     off: Alt+é stays kbAltChar (lists, not ranges; SKIP where that
#     locale does not collate é into a-z);
#   * no "readonly variable" line on stderr.

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fvk_testlib.sh"
fvk_init "$(basename "$0" .sh)" "$@"

kt_test_section "016: a readonly LC_ALL"

UNIT="$FVK_TESTS_DIR/../fv.keyboard.sh"
cat > "$FVK_TMP/body.sh" <<'EOF'
keys=($'\e[A' $'\e[15~' $'\ex' $'\e[1;5D' 'ж' '€' $'\e[<0;10;5M' $'\eф' $'\e[97;5u')
ascii=(1 1 1 1 0 0 1 0 1)
for i in "${!keys[@]}"; do
    fv.keyboard.decode "${keys[i]}"
    if [[ $FV_KEY_SEQ == "${keys[i]}" ]]; then q=seq; else printf -v q 'seq?%q' "$FV_KEY_SEQ"; fi
    printf '%s|%s|%s|%s' "$FV_KEY" "$FV_KEY_CHAR" "$q" "$FV_KEY_BASE"
    if (( ascii[i] )); then printf '|%s' "$FV_KEY_LEN"; fi
    printf '\n'
done
s=''
for i in "${!keys[@]}"; do s+=${keys[i]}; done
printf '%s' "$s" > "$1"
exec {FV_KEY_FD}< "$1"
o='reader:'
while fv.keyboard.getKeyEvent 0; do o+="$FV_KEY/$FV_KEY_CHAR "; done
printf '%s\n' "$o"
EOF
# child SETUP — the body after SETUP and the unit (stderr joins stdout)
child() {
    "$BASH" -c "unset LC_ALL LC_CTYPE LANG
$1
export KBOOL_IMAGE=off
source '$UNIT'
source '$FVK_TMP/body.sh'" _ "$FVK_TMP/in.$2" 2>&1
}

for L in C.UTF-8 C; do
    ref=$(child "export LC_ALL=$L" ref)
    r=$(child "readonly LC_ALL=$L" ro)
    kt_test_start "readonly LC_ALL=$L: decode gives what LC_ALL=$L gives (arrow, F5, Alt+x, Ctrl+Left, ж, €, SGR mouse, Alt+ф, CSI u); no message"
    if [[ -n $ref && $r == "$ref" ]]; then kt_test_pass ok
    else kt_test_fail "got [${r//$'\n'/ ; }] want [${ref//$'\n'/ ; }]"; fi
done
# a readonly LC_ALL that is unset (`readonly LC_ALL`: ${LC_ALL@a} would not
# see it), the locale from LC_CTYPE
for L in C.UTF-8 C; do
    ref=$(child "export LC_CTYPE=$L" refu)
    r=$(child "export LC_CTYPE=$L; readonly LC_ALL" rou)
    kt_test_start "readonly unset LC_ALL, LC_CTYPE=$L: decode gives what LC_CTYPE=$L alone gives; no message"
    if [[ -n $ref && $r == "$ref" ]]; then kt_test_pass ok
    else kt_test_fail "got [${r//$'\n'/ ; }] want [${ref//$'\n'/ ; }]"; fi
done
# Alt + a letter: lists, not ranges — under a readonly en_US.UTF-8 with
# globasciiranges off a range [a-z] takes é (and B)
r=$("$BASH" -c "unset LC_CTYPE LANG; readonly LC_ALL=en_US.UTF-8 2>/dev/null; shopt -u globasciiranges
export KBOOL_IMAGE=off; source '$UNIT'
case é in [a-z]) printf 'collates ' ;; esac
for k in \$'\\eé' \$'\\eB' \$'\\eb' \$'\\e7'; do fv.keyboard.decode \"\$k\"; printf '%s:%s ' \"\$FV_KEY\" \"\$FV_KEY_CHAR\"; done" 2>&1)
kt_test_start "readonly LC_ALL=en_US.UTF-8, globasciiranges off: Alt+é is kbAltChar é, Alt+B / Alt+b kbAltB, Alt+7 kbAlt7; no message"
if [[ $r != collates* ]]; then kt_test_pass "SKIP: ENV: no en_US.UTF-8 whose collation puts é inside a-z here [$r]"
elif [[ $r == 'collates kbAltChar:é kbAltB:B kbAltB:b kbAlt7:7 ' ]]; then kt_test_pass ok
else kt_test_fail "got [$r]"; fi
kt_test_start "the reference: kbUp, kbF5, kbAltX, kbCtrlLeft, kbChar ж and €, kbMouse, kbAltA (base a), kbCtrlA; the reader the same nine"
ref=$(child "export LC_ALL=C.UTF-8" ref2)
want=$'kbUp||seq||3\nkbF5||seq||5\nkbAltX|x|seq||2\nkbCtrlLeft||seq||6\nkbChar|ж|seq|\nkbChar|€|seq|\nkbMouse||seq||10\nkbAltA|ф|seq|a\nkbCtrlA|a|seq|a|7\nreader:kbUp/ kbF5/ kbAltX/x kbCtrlLeft/ kbChar/ж kbChar/€ kbMouse/ kbAltA/ф kbCtrlA/a '
if [[ $ref == "$want" ]]; then kt_test_pass ok; else kt_test_fail "got [${ref//$'\n'/ ; }]"; fi

kt_test_log "016_ReadonlyLocale.sh completed"
