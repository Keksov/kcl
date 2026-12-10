#!/usr/bin/env bash
# 006_ReadonlyLocale.sh - a caller whose LC_ALL is readonly (RA-1): decode
# cannot pin LC_ALL=C (bash refuses a `local LC_ALL` there with "readonly
# variable") and runs in the locale as it is. In a child "$BASH" that
# makes LC_ALL readonly itself (readonly does not cross exec), against the
# same LC_ALL not readonly: SGR reports (press, release, wheel, Ctrl+drag,
# a coordinate past 223) and X10 reports with ASCII bytes (columns and rows
# up to 94) give the same fields, under readonly C.UTF-8 and readonly C, and
# under a readonly unset LC_ALL with LC_CTYPE C.UTF-8 or C; no
# "readonly variable" line on stderr. (An X10 byte past 0x7F under a
# readonly UTF-8 LC_ALL: README, Decoding.)

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/../../../ktests/ktest.sh"
source "$SCRIPT_DIR/../fv.mouse.sh"
kt_test_init "$(basename "$0" .sh)" "$SCRIPT_DIR" "$@"

kt_test_section "006: a readonly LC_ALL"

UNIT="$SCRIPT_DIR/../fv.mouse.sh"
BODY='for r in $'"'"'\e[<0;10;5M'"'"' $'"'"'\e[<0;10;5m'"'"' $'"'"'\e[<64;3;4M'"'"' $'"'"'\e[<48;300;2M'"'"' $'"'"'\e[M !!'"'"' $'"'"'\e[M#~~'"'"'; do
    fv.mouse.decode "$r"; printf "%s:%s %s %s %s %s\n" "$?" "$FV_MOUSE_WHAT" "$FV_MOUSE_BUTTON" "$FV_MOUSE_X" "$FV_MOUSE_Y" "$FV_MOUSE_MODS"
done'
child() {
    "$BASH" -c "unset LC_ALL LC_CTYPE LANG
$1
export KBOOL_IMAGE=off
source '$UNIT'
$BODY" 2>&1
}
for L in C.UTF-8 C; do
    ref=$(child "export LC_ALL=$L")
    r=$(child "readonly LC_ALL=$L")
    kt_test_start "readonly LC_ALL=$L: SGR and ASCII X10 reports decode as under LC_ALL=$L; no message"
    if [[ -n $ref && $ref != *readonly* && $r == "$ref" ]]; then kt_test_pass ok
    else kt_test_fail "got [${r//$'\n'/ ; }] want [${ref//$'\n'/ ; }]"; fi
done
for L in C.UTF-8 C; do
    ref=$(child "export LC_CTYPE=$L")
    r=$(child "export LC_CTYPE=$L; readonly LC_ALL")
    kt_test_start "readonly unset LC_ALL (\`readonly LC_ALL\`), LC_CTYPE=$L: the reports decode as under LC_CTYPE=$L alone; no message"
    if [[ -n $ref && $ref != *readonly* && $r == "$ref" ]]; then kt_test_pass ok
    else kt_test_fail "got [${r//$'\n'/ ; }] want [${ref//$'\n'/ ; }]"; fi
done
kt_test_start "the reference: six reports, rc 0 each"
ref=$(child "export LC_ALL=C.UTF-8")
n=0; while IFS= read -r l; do if [[ $l == 0:?* ]]; then n=$(( n + 1 )); fi; done <<< "$ref"
if (( n == 6 )); then kt_test_pass ok; else kt_test_fail "got [${ref//$'\n'/ ; }]"; fi

kt_test_log "006_ReadonlyLocale.sh completed"
