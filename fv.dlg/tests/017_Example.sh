#!/usr/bin/env bash
# 017_Example.sh - examples/setup.sh run headless as a user (or CI) runs it
# (the live mode is the owner's: never run here):
#   * --headless with the built-in script (host, password, a checklist
#     selection, Yes, OK): rc 0, nothing on stderr, the answers line and the
#     password's length on stdout, frames written to --out;
#   * --keys FILE: all answered (a different checklist selection: the right
#     packages; nothing marked at all; the default marks kept); Cancel
#     (Tab Tab Enter) and Esc / the end of the keys at a question: rc 1, one
#     line on stderr naming the step, no answers line;
#   * the password never appears on stdout, on stderr or in the frame file;
#   * --size; FV_APP_HEADLESS=1 in the environment is --headless; the
#     refusals (an unknown option, a bad --size, --keys without --headless:
#     rc 2, one line on stderr, no terminal touched); --help.
# Each run is under timeout(1) (ktest's KT_TIMEOUT: timeout or gtimeout);
# without one (macOS with Apple's tools only) the cases are SKIP: ENV.

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fvdlg_testlib.sh"
fvdl_init "$(basename "$0" .sh)" "$@"

kt_test_section "017: the headless example"

EXAMPLE=$FVDL_TESTS_DIR/../examples/setup.sh
T=$FVW_TMP
# ex SECONDS ARG... — the example under the test's bash, killed after SECONDS
ex() { "$KT_TIMEOUT" -k 5 "$1" "$BASH" "$EXAMPLE" "${@:2}"; }

# the keys: Down, Space, Enter
D=$'\e[B' S=' ' R=$'\r'

kt_test_start "--headless, the built-in script: rc 0, no stderr, the answers on stdout, frames in --out"
if ! kt_need_timeout; then kt_test_pass "SKIP: ENV: $KT_TIMEOUT_WHY"; else
ex 120 --headless --out "$T/frames" > "$T/stdout" 2> "$T/err"; rc=$?
mapfile -t s < "$T/stdout"
fs=$(wc -c < "$T/frames"); fs=${fs//[!0-9]/}
if [[ $rc == 0 && ! -s $T/err && ${#s[@]} == 2 && ${s[0]} == 'host=example.org packages=nginx,postgresql,git,htop confirmed=yes' && ${s[1]} == 'password_length=6' ]] && (( fs > 1000 )); then
    kt_test_pass "ok ($fs bytes of frames)"
else
    kt_test_fail "rc $rc lines ${#s[@]} frames $fs err [$(head -c 300 "$T/err")] [${s[0]-}] [${s[1]-}]"
fi
fi

kt_test_start "the password is on neither stdout nor stderr nor in the frames (the built-in script's 's3cret')"
if ! kt_need_timeout; then kt_test_pass "SKIP: ENV: $KT_TIMEOUT_WHY"; else
# (the previous test's files: the built-in script types s3cret)
if [[ -s $T/frames && -s $T/stdout ]] && ! grep -q 's3cret' "$T/frames" "$T/stdout" "$T/err" && grep -q '\*\*\*\*\*\*' "$T/frames"; then
    kt_test_pass "ok (the frames show six stars, no text)"
else
    kt_test_fail "frames $(wc -c < "$T/frames") s3cret in: $(grep -l 's3cret' "$T/frames" "$T/stdout" "$T/err" 2>/dev/null | tr '\n' ' ')"
fi
fi

kt_test_start "--keys FILE: a different selection (Down Down Space = redis; nginx and git kept by default): the right packages"
if ! kt_need_timeout; then kt_test_pass "SKIP: ENV: $KT_TIMEOUT_WHY"; else
printf '%s' "my.host$R" "pw$R" "$D$D$S$R" "$R" "$R" > "$T/k1"
ex 120 --headless --keys "$T/k1" > "$T/stdout" 2> "$T/err"; rc=$?
mapfile -t s < "$T/stdout"
if [[ $rc == 0 && ! -s $T/err && ${#s[@]} == 2 && ${s[0]} == 'host=my.host packages=nginx,redis,git confirmed=yes' && ${s[1]} == 'password_length=2' ]]; then kt_test_pass "ok"; else kt_test_fail "rc $rc err [$(head -c 300 "$T/err")] [${s[0]-}] [${s[1]-}]"; fi
fi

kt_test_start "--keys FILE: the default marks as shown (Enter at once) and the default host (Enter on 'localhost'); then every mark off (Space on nginx, Down x3, Space on git): none"
if ! kt_need_timeout; then kt_test_pass "SKIP: ENV: $KT_TIMEOUT_WHY"; else
printf '%s' "$R" "$R" "$R" "$R" "$R" > "$T/k2"
ex 120 --headless --keys "$T/k2" > "$T/stdout" 2> "$T/err"; rc=$?
mapfile -t s < "$T/stdout"
r1="rc $rc [${s[0]-}] [${s[1]-}] err [$(head -c 200 "$T/err")]"
if [[ $rc == 0 && ! -s $T/err && ${s[0]} == 'host=localhost packages=nginx,git confirmed=yes' && ${s[1]} == 'password_length=0' ]]; then
    printf '%s' "$R" "$R" "$S$D$D$D$S$R" "$R" "$R" > "$T/k3"
    ex 120 --headless --keys "$T/k3" > "$T/stdout" 2> "$T/err"; rc=$?
    mapfile -t s < "$T/stdout"
    if [[ $rc == 0 && ! -s $T/err && ${s[0]} == 'host=localhost packages= confirmed=yes' ]]; then kt_test_pass "ok"; else kt_test_fail "none: rc $rc [${s[0]-}] err [$(head -c 200 "$T/err")]"; fi
else
    kt_test_fail "defaults: $r1"
fi
fi

kt_test_start "Esc at the password (a lone Esc ends the key file there), the end of the keys at the host: rc 1, one line naming the step, nothing on stdout"
if ! kt_need_timeout; then kt_test_pass "SKIP: ENV: $KT_TIMEOUT_WHY"; else
r=''
printf '%s' "h$R" $'\e' > "$T/k4"
printf '' > "$T/k5"
for k in k4 k5; do
    ex 120 --headless --keys "$T/$k" > "$T/stdout" 2> "$T/err"; rc=$?
    mapfile -t el < "$T/err"
    r+="$rc/${#el[@]}/$(wc -c < "$T/stdout" | tr -d ' ')/${el[0]-} "
done
if [[ $r == '1/1/0/setup.sh: cancelled at the password question 1/1/0/setup.sh: cancelled at the host question ' ]]; then kt_test_pass "ok"; else kt_test_fail "[$r]"; fi
fi

kt_test_start "Cancel (Tab Tab Enter) at the packages and No (Tab Enter) at the confirmation: rc 1, the step named, no answers line"
if ! kt_need_timeout; then kt_test_pass "SKIP: ENV: $KT_TIMEOUT_WHY"; else
r=''
T3=$'\t\t'
printf '%s' "h$R" "pw$R" "$T3$R" > "$T/k6"
printf '%s' "h$R" "pw$R" "$R" "${T3:0:1}$R" > "$T/k7"
for k in k6 k7; do
    ex 120 --headless --keys "$T/$k" > "$T/stdout" 2> "$T/err"; rc=$?
    mapfile -t el < "$T/err"
    r+="$rc/${#el[@]}/$(wc -c < "$T/stdout" | tr -d ' ')/${el[0]-} "
done
if [[ $r == '1/1/0/setup.sh: cancelled at the packages question 1/1/0/setup.sh: cancelled at the confirmation question ' ]]; then kt_test_pass "ok"; else kt_test_fail "[$r]"; fi
fi

kt_test_start "a cancelled run still keeps the password out of the frames; FV_APP_HEADLESS=1 is --headless; --size 100x30 (frames written)"
if ! kt_need_timeout; then kt_test_pass "SKIP: ENV: $KT_TIMEOUT_WHY"; else
printf '%s' "h$R" "topsecret$R" "$T3$R" > "$T/k8"
FV_APP_HEADLESS=1 ex 120 --keys "$T/k8" --size 100x30 --out "$T/frames8" > "$T/stdout" 2> "$T/err"; rc=$?
mapfile -t el < "$T/err"
if [[ $rc == 1 && ${#el[@]} == 1 && ! -s $T/stdout && -s $T/frames8 ]] && ! grep -q 'topsecret' "$T/frames8" "$T/err" && grep -q '\*\*\*\*\*\*\*\*\*' "$T/frames8"; then kt_test_pass "ok"; else kt_test_fail "rc $rc err [$(head -c 300 "$T/err")] frames $(wc -c < "$T/frames8")"; fi
fi

kt_test_start "the refusals: an unknown option, a bad --size, --keys without --headless: rc 2, one line on stderr; --help prints the header"
if ! kt_need_timeout; then kt_test_pass "SKIP: ENV: $KT_TIMEOUT_WHY"; else
r=''
for a in '--bogus' '--headless --size 80' '--keys x'; do
    # shellcheck disable=SC2086
    FV_APP_HEADLESS='' ex 60 $a > "$T/stdout" 2> "$T/err" < /dev/null; rc=$?
    mapfile -t el < "$T/err"
    r+="$rc/${#el[@]}/$(wc -c < "$T/stdout" | tr -d ' ') "
done
FV_APP_HEADLESS='' ex 60 --help > "$T/stdout" 2> "$T/err" < /dev/null; rc=$?
mapfile -t s < "$T/stdout"
if [[ $r == '2/1/0 2/1/0 2/1/0 ' && $rc == 0 && ! -s $T/err && ${s[0]} == 'setup.sh'* && ${s[${#s[@]}-1]} == *'Esc for the question it ends at.' ]]; then kt_test_pass "ok"; else kt_test_fail "[$r] help rc $rc [${s[0]-}] [${s[${#s[@]}-1]-}]"; fi
fi

kt_test_log "017_Example.sh completed"
