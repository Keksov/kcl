#!/usr/bin/env bash
# fm_asklib.sh - what 087_PluginAsk.sh and 088_PluginSecret.sh share: a panel opened by a plugin that asks the user.
# Not a test file. Sourced after fm_joblib.sh.

MSG0=1
__FV_FM_PLL=1
W='wait w' Y='key kbChar y' PO='run po 0 tst x'
# (asked in Read; the answer of each call as `RC:RESULT|`, what the caller had in RESULT is kept)
ASK='RESULT=mine; $this.Ask "$T_TXT" "$T_TTL"; printf "%s:%s|" "$?" "$RESULT" >> "$TMP/ans"'
T_TXT='Go on?' T_TTL='Login at me@h'
# asks STEP... — a panel opened by a plugin whose Read runs T_READ_DO (ASK): ANS
asks() {
    fresh
    rm -f -- "$TMP/ans"
    jrun 'run T_READ_DO=${DO_:-$ASK}' "$PO" "$@" 'run jb x' 'run dump x'
    rd ANS "$TMP/ans"; rd JB_ "$TMP/jb.x"
    loadd x
}
# bx NAME — BTXT: the box's rows, a `|` between them, blanks at their ends gone; BFLAT: without any blank
bx() { box "$1" || :; BTXT=''; local r; for r in "${BR[@]}"; do BTXT+="${r#"${r%%[! ]*}"}|"; done; BFLAT=${BTXT//[ |]/}; }
