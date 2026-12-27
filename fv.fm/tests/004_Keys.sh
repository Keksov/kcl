#!/usr/bin/env bash
# 004_Keys.sh - kfm's keys at stage 2 (PLAN §7.3, §8.1, FM-D14), headless,
# the keys from a file (the bytes a terminal sends, the real fv.drivers):
#   * Tab: the other panel active (its frame double, the other single) and
#     the prompt its folder; Tab again: back; a click on the other panel
#     does the same (the prompt follows a focus change of any kind);
#   * F10 and Alt+X quit (rc 0) at once: keys after them are never read;
#     a click on the key bar's `10Quit` quits too; the end of the keys
#     without a quit is 255; F1-F9 post commands nothing handles: no quit,
#     the screen as it started; Ctrl+D's menu and Esc leave it so too;
#   * Ctrl+C (FM-D14) is a key: the byte 0x03 is taken by TFmApp (NCC
#     counts it), never quits (the keys' end then: 255) and does nothing
#     visible — not even the panel's WordStar PgDn (a list longer than the
#     panel: the screen equals the one without it);
#   * kfm sets no trap: the caller's INT trap is its own after a quit, the
#     keys' end and a refusal; headless a SIGINT is the caller's (its trap
#     runs, kfm goes on; without one the default kills: 130), a SIGTERM
#     kills (143). On a terminal (FV_VIDEO_CTRLC=key, intr undefined) it is
#     006_Pty's.

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fm_testlib.sh"
fm_init "$(basename "$0" .sh)" "$@"
TMP=$FVW_TMP
FIX=$TMP/fix
OTHER=$TMP/other
names=()
for (( i = 1; i <= 40; i++ )); do printf -v n 'f%02d' "$i"; names+=("$n"); done
fm_mk "$FIX" "${names[@]}"
fm_mk "$OTHER" o1 o2
fm_keys "$TMP/f10.keys" f10
fm_keys "$TMP/start.keys"

# grid_of KEY... : FM_GRID of a run with KEY... then F10 (the screen with attributes)
grid_of() {
    fm_keys "$TMP/g.keys" "$@" f10
    fm_run HOME=/nonexistent VISUAL=true PAGER=true -- --fv-keys "$TMP/g.keys" "$FIX" "$OTHER"
}

kt_test_section "004: Tab"
fm_keys "$TMP/k.keys" tab f10
fm_run HOME=/nonexistent -- --fv-keys "$TMP/k.keys" "$FIX" "$OTHER"
r=${FM_ROW[0]}
kt_test_start "Tab: the right panel active (double frame), the left one not; the prompt its folder; rc 0"
if [[ $FM_RC == 0 && ${r:0:1} == '┌' && ${r:40:1} == '╔' && ${FM_ROW[22]} == *'/other$ '* ]]; then kt_test_pass ok; else kt_test_fail "rc $FM_RC [$r] [${FM_ROW[22]}]"; fi

fm_keys "$TMP/k.keys" tab tab f10
fm_run HOME=/nonexistent -- --fv-keys "$TMP/k.keys" "$FIX" "$OTHER"
r=${FM_ROW[0]}
kt_test_start "Tab Tab: the left panel again, the prompt its folder"
if [[ $FM_RC == 0 && ${r:0:1} == '╔' && ${r:40:1} == '┌' && ${FM_ROW[22]} == *'/fix$ '* ]]; then kt_test_pass ok; else kt_test_fail "rc $FM_RC [$r] [${FM_ROW[22]}]"; fi

# (SGR mouse: a press and its release at column X row Y, 1-based)
fm_keys "$TMP/k.keys" "raw:"$'\e[<0;60;5M\e[<0;60;5m' f10
fm_run HOME=/nonexistent -- --fv-keys "$TMP/k.keys" "$FIX" "$OTHER"
r=${FM_ROW[0]}
kt_test_start "a click into the right panel: it is active, the prompt follows"
if [[ $FM_RC == 0 && ${r:40:1} == '╔' && ${FM_ROW[22]} == *'/other$ '* ]]; then kt_test_pass ok; else kt_test_fail "rc $FM_RC [$r] [${FM_ROW[22]}]"; fi

kt_test_section "004: quit"
fm_keys "$TMP/k.keys" f10 tab
fm_run -- --fv-keys "$TMP/k.keys" "$FIX" "$OTHER"
r=${FM_ROW[0]}
kt_test_start "F10 quits at once: rc 0, the Tab after it never read (the left panel still active)"
if [[ $FM_RC == 0 && ${r:0:1} == '╔' && $FM_NCC == 0 ]]; then kt_test_pass ok; else kt_test_fail "rc $FM_RC [$r]"; fi

fm_keys "$TMP/k.keys" altx tab
fm_run -- --fv-keys "$TMP/k.keys" "$FIX" "$OTHER"
r=${FM_ROW[0]}
kt_test_start "Alt+X quits at once: rc 0, the Tab after it never read"
if [[ $FM_RC == 0 && ${r:0:1} == '╔' ]]; then kt_test_pass ok; else kt_test_fail "rc $FM_RC [$r]"; fi

# ('10Quit' on the key bar, row 24 1-based: its cells start at column 72)
fm_keys "$TMP/k.keys" "raw:"$'\e[<0;75;24M\e[<0;75;24m' tab
fm_run -- --fv-keys "$TMP/k.keys" "$FIX" "$OTHER"
r=${FM_ROW[0]}
kt_test_start "a click on the key bar's '10Quit' quits: rc 0, the Tab after it never read"
if [[ $FM_RC == 0 && ${r:0:1} == '╔' && ${FM_ROW[23]:71:6} == '10Quit' ]]; then kt_test_pass ok; else kt_test_fail "rc $FM_RC [$r] [${FM_ROW[23]:70:9}]"; fi

fm_keys "$TMP/k.keys" tab
fm_run -- --fv-keys "$TMP/k.keys" "$FIX" "$OTHER"
kt_test_start "the keys end without a quit: 255, nothing on stderr"
if [[ $FM_RC == 255 && -z $FM_ERR ]]; then kt_test_pass ok; else kt_test_fail "rc $FM_RC [$FM_ERR]"; fi

grid_of
g0=$FM_GRID
grid_of f11 f12 sf11 sf12
kt_test_start "F11, F12, Shift+F11, Shift+F12 (keys nothing is bound to): no quit (F10 after them quits: rc 0), the screen as it started"
if [[ $FM_RC == 0 && -z $FM_ERR && $FM_GRID == "$g0" ]]; then kt_test_pass ok; else kt_test_fail "rc $FM_RC [$FM_ERR] same=$([[ $FM_GRID == "$g0" ]] && echo 1 || echo 0)"; fi

grid_of ctrl:d raw:$'\e[27u'
kt_test_start "Ctrl+D and Esc: the bookmarks' menu came and went, the screen as it started (043 has the rest)"
if [[ $FM_RC == 0 && -z $FM_ERR && $FM_GRID == "$g0" && $FM_FRAMES == *'Edit the list'* ]]; then kt_test_pass ok; else kt_test_fail "rc $FM_RC [$FM_ERR] same=$([[ $FM_GRID == "$g0" ]] && echo 1 || echo 0)"; fi

kt_test_section "004: Ctrl+C is a key (FM-D14)"
grid_of ctrlc
kt_test_start "Ctrl+C then F10: rc 0, taken as a key once (NCC 1), the screen unchanged — no PgDn in a list of 40"
if [[ $FM_RC == 0 && $FM_NCC == 1 && -z $FM_ERR && $FM_GRID == "$g0" ]]; then kt_test_pass ok; else kt_test_fail "rc $FM_RC ncc $FM_NCC same=$([[ $FM_GRID == "$g0" ]] && echo 1 || echo 0)"; fi

grid_of pgdn
kt_test_start "(the control: PgDn does move the list: its screen differs)"
if [[ $FM_RC == 0 && $FM_GRID != "$g0" ]]; then kt_test_pass ok; else kt_test_fail "rc $FM_RC: PgDn changed nothing"; fi

fm_keys "$TMP/k.keys" ctrlc ctrlc ctrlc
fm_run -- --fv-keys "$TMP/k.keys" "$FIX"
kt_test_start "Ctrl+C alone never quits: the keys run out (255), three keys taken"
if [[ $FM_RC == 255 && $FM_NCC == 3 && -z $FM_ERR ]]; then kt_test_pass ok; else kt_test_fail "rc $FM_RC ncc $FM_NCC [$FM_ERR]"; fi

kt_test_section "004: signals headless, and the caller's INT trap on every path"
# sig.sh UNIT SIG CTRAP KEYS DIR — a child that sources the unit (with its
# own INT trap `echo caller` when CTRAP is 1) and runs kfm headless; SIG (not
# none): its event source sends SIG to the child itself on the first call;
# prints "rc NCC [TRAP]" (TRAP: the INT trap after)
cat > "$TMP/sig.sh" <<'EOS'
source "$1" || exit 9
fm_sig=$2
if [[ $3 == 1 ]]; then trap 'echo caller' INT; fi
eval "fm_orig_$(declare -f fv.drivers.getEvent)"
fm_n=0
fv.drivers.getEvent() {
    fm_n=$(( fm_n + 1 ))
    if (( fm_n == 1 )) && [[ $fm_sig != none ]]; then kill "-$fm_sig" "$BASHPID"; fi
    fm_orig_fv.drivers.getEvent "$@"
}
fv.fm.main --fv-headless --fv-keys "$4" "$5"
r=$?
printf '%s %s [%s]\n' "$r" "$__FV_FM_NCC" "$(trap -p INT)"
EOS
fm_keys "$TMP/sig.keys" tab ctrlc tab f10
fm_keys "$TMP/cc.keys" ctrlc
sig() {
    # (a subshell that cannot exec the child: its "Terminated" note goes to /dev/null)
    ( "$BASH" "$TMP/sig.sh" "$FM_UNIT" "$1" "$2" "${3:-$TMP/sig.keys}" "${4:-$FIX}" >"$TMP/s.out" 2>"$TMP/s.err"; exit "$?" ) 2>/dev/null
    S="$?|$(<"$TMP/s.out")|$(<"$TMP/s.err")"
}
T="[trap -- 'echo caller' SIGINT]"
sig none 1
a=$S
sig none 1 "$TMP/cc.keys"
b=$S
sig none 1 "$TMP/sig.keys" "$TMP/none"
c=$S
kt_test_start "the caller's INT trap is its own after kfm: a quit (Ctrl+C taken as a key: NCC 1), the keys' end (255), a refusal (255)"
if [[ $a == "0|0 1 $T|" && $b == "0|255 1 $T|" && $c == "0|255 0 $T|kfm: not a folder: '$TMP/none'" ]]; then kt_test_pass ok
else kt_test_fail "[$a] [$b] [$c]"; fi

sig INT 1
a=$S
sig INT 0
b=$S
sig TERM 0
c=$S
kt_test_start "headless a SIGINT is the caller's (its trap runs once, kfm goes on, NCC 1 from the key file; no trap: the default, 130); SIGTERM kills (143)"
if [[ $a == "0|caller"$'\n'"0 1 $T|" && $b == '130||' && $c == '143||' ]]; then kt_test_pass ok
else kt_test_fail "[$a] [$b] [$c]"; fi

kt_test_log "004_Keys.sh completed"
