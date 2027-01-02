#!/usr/bin/env bash
# 089_PluginConnect.sh - Ctrl+F and the menu's item (sftp SB1, docs/dev/fm/sftp/SB_CARD.md, C5): a plugin with a row in PLN is
# asked what to open (its Connect), by an object made for this alone, and the active panel goes there as by `cd NAME:DATA`.
# Without such a plugin: nothing, and neither the menu nor F1 speaks of it.

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fm_testlib.sh"
fm_init "$(basename "$0" .sh)" "$@"
source "$FM_TESTS_DIR/fm_steplib.sh"
source "$FM_TESTS_DIR/fm_pluglib.sh"
source "$FM_TESTS_DIR/fm_tstlib.sh"

MSG0=1
# (only the test plugin's row: kfm has one for `sftp`, kcl/fv.fmsftp)
unset '__FV_FM_PLN[sftp]'
CF='key kbCtrlF' PO='run po 0 tst x' IN='Open1 x|Read1 x|Title1 x|'
ON='run __FV_FM_PLN[tst]="~C~onnect to a server..." T_CON_RC=0 T_CON=y'
# (its boxes, the next ones of the menu: where a `C` and an `o` lead to)
shows() { loadd "$1"; [[ ${A0[I_PL]} == tst && ${A0[I_PD]} == "$2" ]]; }

kt_test_section "089: no plugin has it"
fresh
runp "$CF" 'run all a' "$PO" 'run all b' "$CF" 'cmd cmFmConnect' 'run all c' 'key kbF1' 'snap f1' "$ESC" 'run fv.fm._mlist; printf "%s|" "${__fvm_l[@]}" > "$TMP/menu"'
load f1
rd m "$TMP/menu"
ok 'the key does nothing, in a folder and in a plugin' '[[ $CALLS == "${IN}Close1|" && -z $Q ]] && same_all b c'
ok 'the menu and F1 do not have it' '[[ $TXT != *Ctrl+F* && -n $m && $m != *onnect* ]]'

kt_test_section "089: one has it"
fresh
runp "$ON" "$CF" 'run dump a' 'run plo a' 'run peek a'
rd p "$TMP/plo.a"
loadp a
pa=$PA
ok 'rc 0: the panel goes there by an object of its own; the one that was asked gets no Close' \
    '[[ $CALLS == "Connect1|Open2 y|Read2 y|Title2 y|Close2|" && $p == "2:tst " && -z $Q ]] && shows a y'
fresh
runp 'type cd tst:y' "$ENTER" 'run dump b' 'run peek b'
loadp b
ok '... with the history of a `cd tst:y`' '[[ -n $pa && $pa == "$PA" ]]'
fresh
runp "$ON" 'run T_CON_RC=1' "$CF" 'run T_CON=' "$CF" 'run T_CON_RC=2 T_CON=stopped' "$CF" 'run T_CON_RC=0; T_CON=$'"'a\nb'" "$CF" 'run dump a' 'run plo a; { compgen -v __fvfmplug; compgen -A function __fvfmplug; } > "$TMP/objs" || :'
loadd a
rd p "$TMP/plo.a"
rd o "$TMP/objs"
ok 'rc 1: a box with the reason, without a reason none; rc 2: none; two lines: a box. The panel stays' \
    '[[ $Q == "msg Cannot connect: y|msg Cannot go to tst: its place is not one line of text|" ]]'
ok '... nothing is open, and no object is left' '[[ $CALLS == "Connect1|Connect2|Connect3|Connect4|" && -z $p$o ]] && is_files A0'
# (in this shell, as 071 does it: in a subshell an error of bash's own ends that one)
: > "$ASKED"
TLOG=$TMP/calls2 __FV_FM_PLN[tst]=t T_CON_BAD=1
fv.fm._connect 0
unset '__FV_FM_PLN[tst]' T_CON_BAD
TLOG=$TMP/calls __FV_FM_PLK=0
rd q "$ASKED"
kt_test_start "an error of bash's own in Connect: the box says so"
if [[ $q == 'msg Cannot connect: an error in the plugin|' ]]; then kt_test_pass ok; else kt_test_fail "[$q]"; fi
fresh
runp "$ON" "$PO" "$CF" 'run dump a' 'run T_HAS_RC=0 T_CON=z' "$CF" 'run dump b'
ok "in the plugin's own panel: another object, or the same one where it serves the place" \
    '[[ $CALLS == "${IN}Connect2|Has1 y|Open3 y|Read3 y|Title3 y|Close1|Connect4|Has3 z|Read3 z|Title3 z|Close3|" && -z $Q ]] && shows a y && shows b z'
fresh
runp "$ON" 'key kbTab' "$CF" 'run dump a'
loadd a
ok 'the right panel, when it is the active one' '[[ ${A1[I_PL]} == tst && ${A1[I_PD]} == y && -z $Q ]] && is_files A0'
fresh
rm -f -- "$TMP/ans"
runp "$ON" 'run T_CON_DO='\''$this.AskSecret "Password:" "Login"; printf "%s:%s|" "$?" "$RESULT" > "$TMP/ans"; $this.Ask "Sure?" "Login"; printf "%s|" "$?" >> "$TMP/ans"'\' "$CF" idle 'type pq' "$ENTER" idle 'key kbChar y' 'run dump a'
rd a "$TMP/ans"
ok 'it asks the user by both boxes' '[[ $a == "0:pq|0|" && -z $Q ]] && shows a y'
fresh
runp 'run __FV_FM_PLN[tst]=t __FV_FM_PLN[a1]=a __FV_FM_PLN[ab]=b __FV_FM_PLU[a1]=$TU __FV_FM_PLC[a1]=TTstPlugin T_CON_RC=0 T_CON=y' "$CF" 'run dump a'
loadd a
ok 'of three the first in byte order is asked' '[[ ${A0[I_PL]} == a1 && $CALLS == "Connect1|Open2 y|"* && -z $Q ]]'
fresh
runp "$PO" 'run __FV_FM_PLN[brk]=x __FV_FM_PLU[brk]=$TU __FV_FM_PLC[brk]=TTstBroken' "$CF" 'run __FV_FM_PLN=([gone]=x) __FV_FM_PLU[gone]=$TMP/no.sh __FV_FM_PLC[gone]=TGone' "$CF" 'run dump a'
ok 'its object cannot be made, its unit is not there: a box each' \
    '[[ $Q == "msg Cannot connect: the plugin cannot be made|msg Cannot load the plugin gone ($TMP/no.sh)|" ]] && shows a x'

kt_test_section "089: the menu and F1"
MC=('key kbF9' 'key kbChar c')
fresh
runp "$ON" "${MC[@]}" 'snap m' 'key kbChar c' 'run dump a' 'key kbF1' 'run __fvm_l=(); fv.fm._klist; printf "%s\n" "${__FMFV_keys[@]}" > "$TMP/keys"' "$ESC"
load m
rd m "$TMP/keys"
ok 'the item with its key in Command; its hot letter starts it' '[[ $TXT == *"Connect to a server..."*Ctrl+F* ]] && shows a y'
ok 'F1 has the key' '[[ $m == *$'"'\n'"'"  Ctrl+F                  connect to a server"$'"'\n'"'* ]]'
# (every item of Command on a row of the screen, above the key bar, at the heights where its rows just fit and just do not)
bad=''
for h in 12 13 14 15 16 24; do
    SIZE=80x$h runp "$ON" "${MC[@]}" 'snap m' "$ESC" "$ESC"
    load m
    c=0 b=0 r=${ROW[1]%%┌*}
    for (( i = 2; i < h - 1; i++ )); do if [[ ${ROW[i]:${#r}:1} == └ ]]; then b=1; fi; done
    for r in "${ROW[@]}"; do case $r in *'Swap panels'*|*Bookmarks*|*'Connect to a server'*) c=$(( c + 1 )) ;; esac; done
    if [[ $TXT == *Insert* ]]; then c=$(( c + 1 )); fi
    (( c == 4 && b )) || bad+=" $h:$c$b"
done
ok 'the menu fits on a low screen with it' '[[ -z $bad ]]'
kt_test_log "089_PluginConnect.sh completed"
