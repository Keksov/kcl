#!/usr/bin/env bash
# 087_PluginAsk.sh - a plugin's question (sftp SB1, docs/dev/fm/sftp/SB_CARD.md, C1): TFmPlugin.Ask: the
# answers, No the default, what is shown of a long or a bad text, what was typed or pressed before the
# box was there, when no box comes at all (AskSecret's too), a job before and after one. AskSecret: 088_PluginSecret.sh.

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fm_testlib.sh"
fm_init "$(basename "$0" .sh)" "$@"
source "$FM_TESTS_DIR/fm_steplib.sh"
source "$FM_TESTS_DIR/fm_pluglib.sh"
source "$FM_TESTS_DIR/fm_tstlib.sh"
source "$FM_TESTS_DIR/fm_joblib.sh"
source "$FM_TESTS_DIR/fm_asklib.sh"

kt_test_section "087: Ask"
asks idle 'snap 1' "$ENTER"
bx 1
ok 'a box with the title and the text, Yes and No; Enter is No; then the listing' \
    '[[ $BT == "Login at me@h" && $BTXT == *"|Go on?|"* && $BTXT == *Yes*No* && $ANS == "1:mine|" && $RCS == 0 && ${A0[I_PL]} == tst && $JB_ == $CLEAN && -z $Q ]]'
an=''
for s in "$Y" 'key kbChar Y' 'key kbChar n' "$ESC" 'key kbCtrlC' 'key kbTab;key kbEnter'; do
    IFS=';' read -r -a st <<< "$s"
    asks idle "${st[@]}"
    an+=$ANS
done
ok 'y, Y: yes; n, Esc, Ctrl+C: no; Tab and Enter: Yes' '[[ $an == "0:mine|0:mine|1:mine|1:mine|1:mine|0:mine|" ]]'
asks idle 'at Yes' 'down 1' 'up'
ok 'a click on Yes' '[[ $ANS == "0:mine|" && -z $Q ]]'
T_TTL='' asks idle 'snap 1' "$Y"
bx 1
ok 'no title: a word of kfm'"'"'s' '[[ $BT == Question && $ANS == "0:mine|" ]]'
# (the input ends while the box is there)
fresh
rm -f -- "$TMP/ans"
jrun 'run T_READ_DO=$ASK' "$PO"
rd ANS "$TMP/ans"
ok 'the end of the input: no, and kfm ends' '[[ $ANS == "1:mine|" ]] || [[ $ANS == "1:mine|"* && $FM_RC == 255 ]] && FM_RC=0'

kt_test_section "087: what was typed before the box was there"
asks "$Y" "$Y" 'key kbTab' "$ENTER" "$ESC" idle 'snap 1' "$ENTER"
bx 1
ok 'keys: dropped, the box stays, and a key after the first quiet read answers it' '[[ $ANS == "1:mine|" && $BTXT == *"Go on?"* ]]'
asks 'run MX=32 MY=13' 'down 1' 'up' 'down 2' 'up' 'cmd cmYes' 'cmd cmPasteText y' idle 'snap 1' "$Y"
bx 1
ok 'presses, a command and a paste too' '[[ $ANS == "0:mine|" && $BTXT == *"Go on?"* ]]'
asks idle 'snap 1' "$ESC"
bx 1
# (where Yes is: the cell a press of the next run is for)
yx=$(( BX + 1 )) yy=$BY
for (( i = 0; i < ${#ROW[@]}; i++ )); do if [[ ${ROW[i]:BX:BW} == *' Yes '* ]]; then r=${ROW[i]:BX}; r=${r%%Yes*}; yx=$(( BX + ${#r} )) yy=$i; break; fi; done
asks "run MX=$yx MY=$yy" 'down 1' 'up' idle 'snap 1' 'down 2' 'up' 'snap 2' "$ESC"
bx 2
ok 'the second press of a double click whose first one was early is dropped after the wait as well' '[[ $ANS == "1:mine|" && $BTXT == *"Go on?"* ]]'
asks "run MX=$yx MY=$yy" 'down 1' 'up' idle "run MX=$(( yx + 1 ))" 'down 1' 'up'
ok '... a press of its own there is Yes' '[[ $ANS == "0:mine|" ]]'
asks 'rsz 80x24' "$Y" idle "$ENTER"
ok 'a resize is no quiet read' '[[ $ANS == "1:mine|" ]]'
# (a key typed for the panel while a job has no box yet goes back into fv.drivers' slot)
__FV_FM_PLL=60000000
DO_='T_WAIT=0.3; tst_job; '$ASK
asks "$Y" "$W" idle "$ENTER"
ok 'a key put back in the quiet time of a job before it is dropped too' '[[ $ANS == "1:mine|" && $JB_ == $CLEAN ]]'
__FV_FM_PLL=1

kt_test_section "087: the text"
DO_=''
FP='ED25519 key fingerprint is SHA256:uNiVztksCsDhcc0u9e8BgrJXVGDT8ZqeuNPWzzWHs5Y.'
T_TXT=$'The server h is not known yet.\n\n'$FP$'\nGo on?' asks idle 'snap 1' "$Y"
bx 1
ok 'lines stay lines, an empty one too; the fingerprint is whole' '[[ $BTXT == *"|The server h is not known yet.||ED25519 key"* && $BTXT == *"|Go on?|"* && $BFLAT == *"${FP// /}"* && $ANS == "0:mine|" ]]'
T_TXT=$'a\tb\e[31mred\a\r\nnext\rover\x9b \xff end' asks idle 'snap 1' "$Y"
bx 1
ok 'control characters and bad bytes are `?`, CR LF is one line end' '[[ $BTXT == *"|a?b?[31mred?|next?over?"* ]]'
T_TTL=$'very long \e title '"${FP}" asks idle 'snap 1' "$Y"
bx 1
ok 'a title too long: cut with a sign, its control characters too' '[[ $BT == "very long ? title ED25519"*… && $BW == 64 ]]'
# (more than fits: 30 lines, one of them 3000 characters)
printf -v long 'word%.0s ' {1..600}
t=''
for i in {1..30}; do t+="line $i of the text"$'\n'; done
for size in 80x24 40x12; do
    SIZE=$size T_TXT=$FP$'\n'$long$'\n'$t'Go on with this?' asks idle 'snap 1' "$Y"
    bx 1
    ok "$size: too long: the first line and the last one whole, a sign for the rest, the buttons there" \
        '[[ $BFLAT == "${FP// /}"*…* && $BTXT == *"|Go on with this?|"*Yes*No* && $ANS == "0:mine|" && $BTXT != *"line 15 "* ]]'
done
printf -v long 'x%.0s' {1..3000}
SIZE=40x12 T_TXT=$long asks idle 'snap 1' "$Y"
bx 1
ok 'one line of 3000 characters: cut with a sign' '[[ $BTXT == *"|xxxxx"*…* && $ANS == "0:mine|" ]]'
T_TXT='' asks idle "$Y"
ok 'no text: a box all the same' '[[ $ANS == "0:mine|" ]]'

kt_test_section "087: when no box comes"
# (each of these would wait for a key: the step after it is taken by the panel)
T_TXT='Go on?'
DO_='$this.Job a; '$ASK'; tjob.end; '$ASK
asks idle "$Y"
ok 'a job is open: rc 1 at once; ended: the box' '[[ $ANS == "1:mine|0:mine|" && $JB_ == $CLEAN ]]'
DO_='T_WAIT=@$FLAG; tst_job || :; '$ASK'; $this.AskSecret a b; printf "%s:%s|" "$?" "$RESULT" >> "$TMP/ans"'
asks "$ESC"
ok "after the user's Esc in a job of the call" '[[ $ANS == "1:mine|1:|" && $RCS == 2 && $JB_ == $CLEAN ]]'
DO_='x=$($this.Ask a b; printf %s $?); printf "%s|" "$x" >> "$TMP/ans"; x=$($this.AskSecret a b; printf %s $?); printf "%s|" "$x" >> "$TMP/ans"'
asks
ok 'in a subshell, which has no screen' '[[ $ANS == "1|1|" && $RCS == 0 ]]'
DO_=''
A2='$this.Ask a b; printf "%s," "$?" >> "$TMP/ans"; $this.AskSecret a b; printf "%s:%s|" "$?" "$RESULT" >> "$TMP/ans"'
fresh; rm -f -- "$TMP/ans"
jrun 'run T_TITLE_DO=$A2 T_ENTER_DO=$A2 T_CLOSE_DO=$A2' "$PO" 'run fv.fm._focus 0 zq_dir' "$ENTER"
rd ANS "$TMP/ans"
ok 'Title, Enter, Close may open no job, so none of these' '[[ $ANS == "1,1:|1,1:|1,1:|1,1:|" && -z $Q ]]'
fresh; rm -f -- "$TMP/ans"
A3='$this.Ask a b; printf %s $? >> "$TMP/ans"'
MEM=("fv.fm._plCall \$o Open x" "fv.fm._plCall \$o Get x n d w" "fv.fm._plCall \$o Count x n" "fv.fm._plCall \$o Pick a b" "fv.fm._plCall \$o Connect" "fv.fm._plCall \$o Pack f d n" "fv.fm._plDo \$o.Open x")
st=()
for s in "${MEM[@]}"; do st+=("run o=\${__FV_FM_PO[0]}; n=(a); w=(); $s || :" idle "$Y"); done
jrun "$PO" 'run printf "%s" "-" > "$TMP/ans"; T_OPEN_DO=$A3 T_GET_DO=$A3 T_COUNT_DO=$A3 T_PICK_DO=$A3 T_CON_DO=$A3 T_PAK_DO=$A3' "${st[@]}"
rd ANS "$TMP/ans"
ok 'Open, Get, Count, Pick, Connect and Pack may ask; a member called past kfm may not' '[[ $ANS == "-0000001" && -z $Q ]]'

kt_test_section "087: a job before and after, the member's options"
DO_='tst_job && '$ASK' && tst_job; printf "%s|" "$?" >> "$TMP/ans"'
asks "$W" idle 'run jb in' "$Y" "$W"
rd JI "$TMP/jb.in"
nbox
ok 'a job, the question over the panels without its box, a job with its box again' '[[ $ANS == "0:mine|0|" && $REPLY == 2 && $JI == "$CLEAN" && $JB_ == $CLEAN && ${A0[I_PL]} == tst ]]'
DO_='set -euf -o posix -o pipefail; IFS=" ,:"; r=0; $this.Ask "$T_TXT" || r=$?; s=0; $this.AskSecret "$T_TXT" || s=$?; printf "%s|%s|%s|%s|%s" "$r" "$s" "$RESULT" "$-" "$IFS" > "$TMP/ans"; [[ -o posix && -o pipefail ]] && printf "|on" >> "$TMP/ans"; IFS=; set +euf +o posix +o pipefail'
asks idle "$Y" idle 'type a, x' "$ENTER"
ok 'a member with set -euf, posix and an IFS of its own: the same, and it has them afterwards' '[[ $ANS == "0|0|a, x|"*e*f*u*"| ,:|on" && $RCS == 0 ]]'

kt_test_log "087_PluginAsk.sh completed"
