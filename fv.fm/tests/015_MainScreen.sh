#!/usr/bin/env bash
# 015_MainScreen.sh - Ctrl+O, the main-screen view (stage 10; PLAN §7.2 item 4,
# §8.1), headless through fm_run with the unit loaded in this shell
# (mutants.sh reaches every assertion). fv.app.showMainScreen itself (the
# wait, a resize meanwhile, the refusals) is fv.app's 017; here the key in
# kfm:
#   * Ctrl+O sends ESC[?1049l (the mouse off, the cursor shown), nothing is
#     drawn while the main screen shows,
#     the next key (a Down) is taken by the view (the focus does not move),
#     then ESC[?1049h and a full repaint (a fresh VT fed only the bytes after
#     it == the run's last screen); the model (folders, focus, marks, sort,
#     modes) is the same before and after; F10 still quits (rc 0);
#   * with the quick search on, Ctrl+O ends it first (QN / QP empty), and the
#     key after it (a letter) does not extend a prefix;
#   * the end of the key input while the main screen shows: ESC[?1049h still
#     sent, then the run ends as at any end of input (rc 255).

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fm_testlib.sh"
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fm_navlib.sh"
fm_init "$(basename "$0" .sh)" "$@"
fmn_init

TMP=$FVW_TMP
A=$TMP/a
fmt_tree "$A" d:sub f:one f:three f:two >/dev/null
DIRS=("$A" "$A")
HK[kbF12]='dump "$TMP/d.1"; printf "%s\0%s\0" "$__FV_FM_QN" "$__FV_FM_QP" > "$TMP/q.1"'
HK[kbShiftF11]='dump "$TMP/d.2"'

ALTL=$'\e[?1049l' ALTH=$'\e[?1049h'
# (the view sends with ESC[?1049l the mouse off and the cursor shown: VIEW; headless the
# events are off, so nothing turns the mouse on again)
VIEW=$ALTL$'\e[?1006l\e[?1003l\e[?1002l\e[?1000l\e[?25h'
# grid STREAM — REPLY = the VT grid after STREAM on a fresh 80 x 24 grid of
# garbage ('' and rc 1 when the model cannot read it)
grid() { vt_init 80 24; REPLY=''; vt_feed "$1" || return 1; vt_grid; REPLY=$VT_GRID; }
# nsub STR SUB — REPLY = how many times SUB is in STR (bytes)
nsub() { local LC_ALL=C s=${1//"$2"/}; REPLY=$(( (${#1} - ${#s}) / ${#2} )); }
run() {
    rm -f -- "$TMP/d.1" "$TMP/d.2" "$TMP/q.1"
    fm_keys "$TMP/k.keys" "$@" || return
    fm_run HOME=/nonexistent -- --fv-keys "$TMP/k.keys" "${DIRS[@]}"
}

kt_test_section "015: Ctrl+O, the main-screen view"

run down down ins f12 ctrl:O down sf11 f10
getd "$TMP/d.1"; d1=("${DUMP[@]}")
getd "$TMP/d.2"; d2=("${DUMP[@]}")
fr=$FM_FRAMES
nsub "$fr" "$ALTL"; nl=$REPLY
nsub "$fr" "$ALTH"; nh=$REPLY
kt_test_start "Ctrl+O: ESC[?1049l then at once (nothing drawn between) ESC[?1049h, once each; F10 still quits (rc 0)"
if [[ $FM_RC == 0 && -z $FM_ERR && $nl == 1 && $nh == 1 && $fr == *"$VIEW$ALTH"* ]]; then kt_test_pass ok
else kt_test_fail "rc $FM_RC err [$FM_ERR] ?1049l $nl ?1049h $nh"; fi

kt_test_start "the key after Ctrl+O is taken by the view; the model is the same before and after (folders, focus, marks, sort, modes)"
if (( ${#d1[@]} > 20 )) && [[ "${d1[*]}" == "${d2[*]}" && ${d1[18]} == three ]]; then kt_test_pass "ok (focus ${d1[18]}, marks [${d1[8]}])"
else kt_test_fail "before [${d1[*]}] after [${d2[*]}]"; fi

kt_test_start "after ESC[?1049h a full repaint: a fresh VT fed only those bytes == the run's last screen"
whole=${fr//"$VIEW"/} whole=${whole//"$ALTH"/}
tail=${fr#*"$ALTH"}
if grid "$whole"; then g1=$REPLY; else g1="ERR $VT_ERR"; fi
if grid "$tail"; then g2=$REPLY; else g2="ERR $VT_ERR"; fi
if [[ $g1 != ERR* && $g1 == "$g2" ]]; then kt_test_pass ok; else kt_test_fail "whole [${g1:0:120}] tail [${g2:0:120}]"; fi

run ctrl:s raw:t ctrl:O raw:w f12 f10
getd "$TMP/d.1"
q=()
mapfile -d '' -t q < "$TMP/q.1" 2>/dev/null || :
nsub "$FM_FRAMES" "$ALTL"; nl=$REPLY
kt_test_start "with the quick search on: Ctrl+O ends it first (QN / QP empty), the letter after it is taken by the view (no new search, the focus stays on the match)"
if [[ $FM_RC == 0 && $nl == 1 && ${#q[@]} == 2 && -z ${q[0]} && -z ${q[1]} && ${DUMP[18]-} == three ]]; then kt_test_pass ok
else kt_test_fail "rc $FM_RC ?1049l $nl QN [${q[0]-x}] QP [${q[1]-x}] focus [${DUMP[18]-}]"; fi

run down ctrl:O
nsub "$FM_FRAMES" "$ALTH"; nh=$REPLY
kt_test_start "the key input ends while the main screen shows: ESC[?1049h still sent after ESC[?1049l, the run ends (rc 255)"
if [[ $FM_RC == 255 && $nh == 1 && ${FM_FRAMES#*"$ALTL"} == "${VIEW#"$ALTL"}$ALTH"* ]]; then kt_test_pass ok; else kt_test_fail "rc $FM_RC ?1049h $nh"; fi

kt_test_log "015_MainScreen.sh completed"
