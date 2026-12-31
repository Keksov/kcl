#!/usr/bin/env bash
# 060_GateMore.sh - the gate of a plugin's panel, more of it (stage P2a; plan
# docs/dev/fm/plugins/PLAN.md §3.4): under a caller's nocasematch; the mark of
# Space shown before the plugin is asked; F3 where the arrows have gone; what
# fv.fm._gate and _can keep; a refused event goes no further; long reasons and
# long places. The table and its rows: 057_Gate.sh; F3, Space and the box of
# F5 / F6: 058_GateBox.sh.

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fm_testlib.sh"
fm_init "$(basename "$0" .sh)" "$@"
source "$FM_TESTS_DIR/fm_steplib.sh"
source "$FM_TESTS_DIR/fm_pluglib.sh"
source "$FM_TESTS_DIR/fm_tstlib.sh"

MSG0=1
IN='Open1 x|Read1 x|Title1 x|'
PO=('run T_BASE=$P' 'run po 0 tst x')
PO1=('run T_BASE=$P' 'run po 1 tst x' 'run fv.fm._focus 0 zq_other')
NOCASE='run shopt -s nocasematch' CASE='run shopt -u nocasematch'
LINE='run fv.dialogs.getText "$__FV_FM_CMD"; printf %s "$RESULT" > "$TMP/line"'
# go STEP... — runp on a fresh fixture, L and R as set; SAME 0/1: the fixture is
# as it was; LN the command line at the LINE step
go() {
    local before after
    fresh
    mk_fx
    rm -f -- "$TMP/line" "$TMP/c.1" "$TMP/c.2"
    fmt_manifest "$FX" before
    runp "$@"
    fmt_manifest "$FX" after
    SAME=0
    if [[ $before == "$after" ]]; then SAME=1; fi
    rd LN "$TMP/line"
    rd C1 "$TMP/c.1"
}
NAMES="msg Cannot insert names from tst: its names are no files|"

kt_test_section "060: under nocasematch"
# (the plugin's panel is the active one: `p` asks it, `P` takes the other one's)
L=$P R=$D2
go "${PO[@]}" 'run fv.fm._focus 1 zq_other' 'run fv.fm._focus 0 zq_notes' "$NOCASE" 'key kbCtrlX' 'key kbCtrlP' "$CASE" "$LINE"
ok 'Ctrl+X Ctrl+P, the plugin active: the other panel'"'"'s name, none of the plugin'"'"'s' \
    '[[ -z $Q && $LN == "zq_other " ]]'
go "${PO[@]}" 'run fv.fm._focus 1 zq_other' 'run fv.fm._focus 0 zq_notes' "$NOCASE" 'key kbCtrlX' 'key kbCtrlT' "$CASE" "$LINE"
ok 'Ctrl+X Ctrl+T, the plugin active: the same' '[[ -z $Q && $LN == "zq_other " ]]'
go "${PO[@]}" 'run fv.fm._focus 0 zq_notes' "$NOCASE" 'key kbCtrlX' 'key kbChar p' 'key kbCtrlX' 'key kbChar t' "$CASE" "$LINE"
ok 'Ctrl+X p and t, the plugin active: refused' '[[ $Q == "$NAMES$NAMES" && -z $LN ]]'
L=$D2 R=$P
go "${PO1[@]}" "$NOCASE" 'key kbCtrlX' 'key kbCtrlP' 'key kbCtrlX' 'key kbCtrlT' "$CASE" "$LINE"
ok 'Ctrl+X Ctrl+P and Ctrl+T, the plugin in the other panel: refused' '[[ $Q == "$NAMES$NAMES" && -z $LN ]]'
go "${PO1[@]}" "$NOCASE" 'key kbCtrlX' 'key kbChar p' "$CASE" "$LINE"
ok 'Ctrl+X p, the plugin in the other panel: the active panel'"'"'s name' '[[ -z $Q && $LN == "zq_other " ]]'
L=$P R=$D2
go "${PO[@]}" 'run fv.fm._focus 0 zq_notes' "$NOCASE" 'key kbF8' 'cmd cmFmDelete' 'key kbCtrlU' "$CASE" 'run printf %s "${__FV_FM_PL[1]}" > "$TMP/c.1"'
DEL='msg Cannot delete in tst: the plugin cannot do this|'
ok 'a refused key, a refused command, an allowed key: `Can`, the table' \
    '[[ $Q == "$DEL$DEL" && $CALLS == "${IN}Can1 delete x|Can1 delete x|Close1|" && $SAME == 1 && $C1 == tst ]]'

kt_test_section "060: Space shows the mark, then asks"
# (the bytes on the screen's file before the key and when Can is asked)
SPY='run eval "t_c_$(declare -f fv.fm._can)"; fv.fm._can() { if [[ $2 == count ]]; then cp -- "$FVW_TMP/fm.out" "$TMP/c.2"; fi; t_c_fv.fm._can "$@"; }'
go "${PO[@]}" 'run fv.fm._focus 0 zq_dir' 'snap 1' "$SPY" 'run cp -- "$FVW_TMP/fm.out" "$TMP/c.1"' 'key kbChar  '
before='' at=''
{ IFS= read -r -d '' before < "$TMP/c.1" || :; } 2>/dev/null
{ IFS= read -r -d '' at < "$TMP/c.2" || :; } 2>/dev/null
kt_test_start 'the marked row is on the screen when Can is called'
if [[ -n $before && ${#at} -gt ${#before} && ${at:${#before}} == *zq_dir* && $CALLS == "${IN}Can1 count x|Close1|" ]]; then kt_test_pass ok
else kt_test_fail "before ${#before}, at Can ${#at}, calls [$CALLS]"; fi

kt_test_section "060: F3 where the arrows have gone"
go "${PO[@]}" 'key kbHome' 'key kbDown' 'key kbDown' 'key kbF3' 'key kbUp' 'key kbF3'
ok 'F3 on a file is refused, on the folder above it is Enter' \
    '[[ $Q == "msg Cannot view in tst: the plugin cannot do this|" && $CALLS == "${IN}Can1 view x|Enter1 x zq_dir|Read1 x/zq_dir|Title1 x/zq_dir|Close1|" ]]'

kt_test_section "060: what the gate keeps, and the default reason"
go "${PO[@]}" 'run T_CAN=; RESULT=keep REPLY=too; r=0; fv.fm._gate 0 c:cmFmDelete || r=$?; printf "%s|%s|%s" "$r" "$RESULT" "$REPLY" > "$TMP/c.1"' \
    'run T_CAN=why; RESULT=keep; r=0; fv.fm._can 0 delete || r=$?; printf "%s|%s|%s" "$r" "$RESULT" "$REPLY" > "$TMP/c.2"'
rd c2 "$TMP/c.2"
ok 'RESULT and REPLY kept by _gate, RESULT by _can; an empty reason is the default one' \
    '[[ $C1 == "1|keep|too" && $c2 == "1|keep|why" && $Q == "msg Cannot delete in tst: the plugin cannot do this|" ]]'

kt_test_section "060: a refused event goes no further"
# (what reaches the panel's keys and clicks)
PACT='run eval "t_p_$(declare -f fv.fm._pAct)"; fv.fm._pAct() { printf "%s " "$FV_EV_WHAT" >> "$TMP/c.1"; t_p_fv.fm._pAct "$@"; }'
FOC='run local -n vv=${__FV_FM_P[0]}_data; printf %s "${vv[Focused]}" >> "$TMP/c.2"'
go "${PO[@]}" 'run fv.fm._focus 0 zq_notes' 'key kbCtrlX' "$PACT" 'key kbChar p'
ok 'a refused key of the command line: the panel does not get it' '[[ $Q == "$NAMES" && $C1 != *evKeyDown* ]]'
go "${PO[@]}" 'run fv.fm._focus 0 zq_notes' 'run unset "__FV_FM_GATE[p:rclick]"' "$FOC" "$PACT" 'at zq_run.sh' 'down right' "$FOC" 'up'
rd c2 "$TMP/c.2"
ok 'a refused right click: the focus stays, the views do not get it' \
    '[[ $c2 == 22 && $C1 == "evMouseDown "* && $Q == "msg Cannot do this in tst: kfm does not know this action|" ]]'

kt_test_section "060: long reasons and long places"
big=$(printf 'word %.0s' {1..4000})
MSG0=''
go 'run T_CAN=$big' "${PO[@]}" 'run fv.fm._focus 0 zq_notes' 'key kbF8' 'snap b' "$ESC"
MSG0=1
box b || :
ok 'a reason of 20 KB: the box comes, the reason cut to 1000 characters' \
    '[[ $Q == "msg Cannot delete in tst: "* && ${#Q} == $(( 26 + 1000 + 1 )) && ${BR[*]} == *"Cannot delete in tst: word word"* ]]'
long=$(printf 'd%.0s' {1..1500})
go 'run T_PLACE=$long' "${PO[@]}" 'run printf %s "${#__FV_FM_PD[0]}" > "$TMP/c.1"'
ok 'a place of 1500 characters, rc 0, is not cut' '[[ $C1 == 1500 && $CALLS == *"Read1 $long|"* && -z $Q ]]'

kt_test_section "060: a folder of the name of a place"
L=$D2 R=$P
# (where the system allows the name)
if mkdir -- "$TMP/pr:obe" 2>/dev/null && compgen -G "$TMP/pr:obe" > /dev/null; then
    # (and kfm started in that folder: the text is one of its names there too)
    MK='run mkdir -- "$D2/tst:x"; cd -- "$D2"'
    go "${PO1[@]}" "$MK" 'key kbF5' 'type tst:x' "$ENTER" 'wait x'
    ok 'typed, it is refused: nothing is copied into it' \
        '[[ $Q == "msg Cannot copy to tst:x: kfm cannot copy or move into a plugin yet; ./ before it makes it a file name|" && -d $D2/tst:x && ! -e $D2/tst:x/zq_other ]]'
    go "${PO1[@]}" "$MK" 'key kbF5' 'type ./tst:x' "$ENTER" 'wait x'
    ok '`./tst:x` goes into it' '[[ -z $Q && -f $D2/tst:x/zq_other ]]'
fi
