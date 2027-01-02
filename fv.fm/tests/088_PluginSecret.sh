#!/usr/bin/env bash
# 088_PluginSecret.sh - a secret a plugin asks for (sftp SB1, docs/dev/fm/sftp/SB_CARD.md, C1): TFmPlugin.AskSecret:
# RESULT as it was typed or pasted, stars on the screen, and where it is not left: `declare -p`, the
# environment, the screen, the bytes sent to the terminal, the history. Ask, and when no box comes: 087_PluginAsk.sh.
# (The secrets here are made up, and stand nowhere whole: not in a variable, not in this file.)

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fm_testlib.sh"
fm_init "$(basename "$0" .sh)" "$@"
source "$FM_TESTS_DIR/fm_steplib.sh"
source "$FM_TESTS_DIR/fm_pluglib.sh"
source "$FM_TESTS_DIR/fm_tstlib.sh"
source "$FM_TESTS_DIR/fm_joblib.sh"
source "$FM_TESTS_DIR/fm_asklib.sh"

kt_test_section "088: AskSecret"
# the secret: blanks at both ends, quotes, `$( )`, a backslash, a letter that no other text here has, then a word for the
# search in `declare -p`, which writes the rest with backslashes
K1='  a"b' K2="'\$(x)\\" X1=$'\xd1' X2=$'\xab' C1=Qz7K C2=w9xJ N_=21
# scan WHERE — a step's or a member's: `word` and `letter` when one of them is in a variable (an array's elements joined; not
# in those of this test's driver), `env` when the word is in the environment
scan() {
    local v e=''
    v=$(declare -p 2>/dev/null | LC_ALL=C sed -E -e '/^declare -a (STEPS|TYPED)=/d' -e 's/" \[[0-9]+\]="//g')
    if [[ $v == *"$C1$C2"* ]]; then e+=word; fi
    if [[ $v == *"$X1$X2"* ]]; then e+=letter; fi
    v=$(env)
    if [[ $v == *"$C1$C2"* ]]; then e+=env; fi
    printf '%s' "${e:-none}" > "$TMP/leak.$1"
}
leak() { rd REPLY "$TMP/leak.$1"; [[ $REPLY == "$2" ]]; }
SEC='export RESULT; $this.AskSecret "$T_TXT" "$T_TTL"; r=$?
    if [[ $RESULT == "$K1$X1$X2$K2$C1$C2 " ]]; then printf "%s:right|" "$r" >> "$TMP/ans"; else printf "%s:%s|" "$r" "${#RESULT}" >> "$TMP/ans"; fi
    scan kept; RESULT=; scan after'
DO_=$SEC
TYPED=("type $K1" "type $X1$X2$K2" "type $C1" "type $C2")
asks idle "${TYPED[@]}" 'key kbChar  ' 'run scan open' 'snap 1' "$ENTER"
bx 1
stars=${BTXT//[!*]/}
ok 'typed: rc 0 and RESULT as it was typed' '[[ $ANS == "0:right|" && $RCS == 0 && -z $Q && $BT == "Login at me@h" && $BTXT == *"|Go on?|"*OK*Cancel* ]]'
ok 'on the screen: a star for each character, and nothing else of it' '(( ${#stars} == N_ )) && [[ $TXT != *"$C1"* && $TXT != *"$X1$X2"* && $FM_FRAMES != *"$C1$C2"* ]]'
ok 'the search finds it in the input line while the box is open' 'leak open wordletter'
ok '... and in RESULT alone after it, never in the environment' 'leak kept wordletter'
ok 'RESULT emptied: in no variable' 'leak after none'
# (the real keyboard and its buffers: the keys from the file that kfm reads, which is never quiet, so after the steps)
eval "t_k_$(declare -f fm_keys)"
fm_keys() {
    if [[ -z $RAW || $1 != */k.keys ]]; then t_k_fm_keys "$@"; return; fi
    { eval "$RAW"; printf '%s' "$RAWEND"; } > "$1"
}
RAWEND=$'\e[21~'
RAW='printf "%s" "$K1$X1$X2$K2$C1"; printf "%s \r" "$C2"'
fresh; rm -f -- "$TMP/ans"
jrun 'run T_READ_DO=$SEC' "$PO" idle
rd ANS "$TMP/ans"
ok 'through the keyboard: the same' '[[ $ANS == "0:right|" && $RCS == 0 ]] && leak kept wordletter'
ok '... and the bytes read are forgotten' 'leak after none'
RAW='printf "%s" "$K1$X1$X2"; printf "\e[200~%s\e[201~" "$K2$C1$C2 "; printf "\r"'
jrun 'run : > "$TMP/ans"; T_READ_DO=$SEC' "$PO" idle
rd ANS "$TMP/ans"
ok 'a part of it pasted: as typing' '[[ $ANS == "0:right|" && $RCS == *0 ]] && leak after none'
RAW='printf "%s" "$K1$X1$X2$K2$C1$C2"; printf "\e[200~%s\e[201~" "$C1$C2"; printf "\x03"'
jrun 'run : > "$TMP/ans"; T_READ_DO=$SEC' "$PO" idle
rd ANS "$TMP/ans"
ok 'typed and pasted, then Ctrl+C: rc 1, RESULT empty, nothing left of it' '[[ $ANS == "1:0|" ]] && leak kept none && leak after none'
# (bytes that wait in the keyboard's buffer at once, a key behind them; the letter is an accent that joins the one before it: fv.video
# keeps its class)
X1=$'\xcc' X2=$'\x81' RAW='printf "x"'
jrun 'run : > "$TMP/ans"; T_READ_DO=$SEC' "$PO" idle 'run fv.keyboard.feed "$K1$X1$X2$K2$C1$C2 "$'"'\\r'"'z'
rd ANS "$TMP/ans"
ok 'read from the buffer, a joining accent in it: the same' '[[ $ANS == "0:right|" ]] && leak kept wordletter && leak after none'
# (no key, no click ends this one: the last event is the paste's, a letter the last of it)
RAW='printf "%s" "$K1"; printf "\e[200~%s\e[201~" "$C1$C2$X1$X2"' RAWEND=''
jrun 'run : > "$TMP/ans"; T_READ_DO=$SEC' "$PO" idle
rd ANS "$TMP/ans"
if [[ $FM_RC == 255 ]]; then FM_RC=0; fi   # (the end of the input is kfm's end, by this status)
ok 'the input ends after a paste: rc 1, RESULT empty, nothing left of it' '[[ $ANS == "1:0|" ]] && leak kept none && leak after none'
RAW='' RAWEND=$'\e[21~'
asks idle 'run FV_CLIPBOARD=$C1$C2' 'key kbShiftIns' 'type  more' 'key kbCtrlIns' "$ENTER" 'run printf %s "${#FV_CLIPBOARD}" > "$TMP/clip"'
rd c1 "$TMP/clip"
a1=$ANS
asks idle 'run FV_CLIPBOARD=$C1$C2' 'key kbShiftIns' "$ENTER" 'run printf %s "${#FV_CLIPBOARD}" > "$TMP/clip"'
rd c2 "$TMP/clip"
asks idle 'run FV_CLIPBOARD=other' 'type abc' 'key kbCtrlIns' "$ENTER" 'run printf %s "$FV_CLIPBOARD" > "$TMP/clip"'
rd c3 "$TMP/clip"
ok "from kfm's clipboard: goes in, and is taken out of it; nothing is copied into it, and what is no part of the secret stays there" \
    '[[ $a1 == "0:13|" && $ANS == "0:3|" && $c1$c2 == 00 && $c3 == other ]] && leak after none'
DO_='$this.AskSecret "$T_TXT" "$T_TTL"; printf "%s:%s|" "$?" "$RESULT" >> "$TMP/ans"'
asks idle "$ENTER"; a1=$ANS
asks idle 'type abc' 'key kbTab' 'key kbTab' "$ENTER"; a2=$ANS
asks 'type abc' "$ENTER" "$ESC" idle 'type d' "$ENTER"; a3=$ANS
ok 'nothing typed and Enter: rc 0, empty; Cancel: rc 1, empty; what was typed before the box came: dropped' '[[ $a1 == "0:|" && $a2 == "1:|" && $a3 == "0:d|" ]]'
printf -v long '%1000s' ''; long=${long// /z}
# (the history of commands: one typed first)
asks idle "cmd cmPasteText $long"$'\n\t' "$ENTER"; a1=${#ANS}
ok 'a paste of 1000 characters, without the line end and the Tab behind it' '(( a1 == 1003 )) && [[ $ANS == 0:z*z\| ]]'
fresh; rm -f -- "$TMP/ans"
jrun 'type cd .' "$ENTER" 'run T_READ_DO=$DO_' "$PO" idle 'type e' 'key kbAltP' 'key kbAltN' 'key kbUp' 'key kbDown' 'snap 2' "$ENTER" 'key kbAltH' 'snap 1' "$ESC"
rd ANS "$TMP/ans"
bx 1
ok "Up, Down, Alt+P and Alt+N bring nothing into it, and kfm's history has nothing of it" '[[ $ANS == "0:e|" && $BTXT == *"cd ."* && $BTXT != *"|e|"* ]]'
bx 2
ok '... still one star' '[[ $BTXT == *"|*||"* ]]'
FP=SHA256:uNiVztksCsDhcc0u9e8BgrJXVGDT8ZqeuNPWzzWHs5Y t=''
for i in {1..30}; do t+="line $i of the text"$'\n'; done
SIZE=40x12 T_TXT="The key is $FP"$'\n'$t asks idle 'snap 1' 'type ab' 'snap 2' "$ENTER"
bx 2
ok '40x12 and a long text: the line and the buttons are there, a sign in the text' '[[ $BTXT == *…*"|**"*OK*Cancel* && $ANS == "0:ab|" ]]'
kt_test_log "088_PluginSecret.sh completed"
