#!/usr/bin/env bash
# 082_Pack.sh - Alt+F5 with the tests' plugin (fm_tstplug.sh): the box and what it offers, what is asked of the plugin, the
# question about a file that is there, its No and its Yes, the reasons, the marks and the panels. Real archives:
# fv.fmarc/tests/039 to 041. The key in a plugin's panel: 057_Gate.sh.

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fm_testlib.sh"
fm_init "$(basename "$0" .sh)" "$@"
source "$FM_TESTS_DIR/fm_steplib.sh"
source "$FM_TESTS_DIR/fm_pluglib.sh"
source "$FM_TESTS_DIR/fm_tstlib.sh"
source "$FM_TESTS_DIR/fm_cplib.sh"

eval "t_ask_$(declare -f fv.fm._ask)"
fv.fm._ask() { printf '%s=%s=%s|' "$1" "$2" "${3-}" >> "$TMP/ask"; t_ask_fv.fm._ask "$@"; }
# row NAME N: the rows, the focus and the marks of panel N
row() {
    local r=$RESULT k
    local -n __rd=__FMFV_${2}_dn __rm=__FMFV_${2}_marks
    { printf '%s ' "${__rd[@]}"; printf '>%s [' "${__rd[__FV_FM_FOC[$2]]}"
    for k in "${__rd[@]}"; do if [[ ${__rm[$k]-} == 1 ]]; then printf '%s ' "$k"; fi; done
    printf ']'; } > "$TMP/row.$1"
    RESULT=$r
}
# pk STEP... - panel 0 is the folder P, the active one, the focus on zq_notes; AS the questions, RW0 panel 0, RW1 the other one, in
# CALLS P is @ and the other folder D2 is =
KN='run __FV_FM_PLE=([tst]=".tst .tar.tst") __FV_FM_PLA=tst T_CAN_RC=0 T_CAN=".tst .tar.tst" T_PAK_RC=0'
pk() {
    rm -f -- "$TMP/ask" "$TMP"/row.*
    go "$KN" 'run fv.fm._focus 0 zq_notes' "$@" 'run row e 0' 'run row f 1'
    rd AS "$TMP/ask"; rd RW0 "$TMP/row.e"; rd RW1 "$TMP/row.f"
    CALLS=${CALLS//"$D2"/=} CALLS=${CALLS//"$P"/@} Q=${Q//"$D2"/=} Q=${Q//"$P"/@}
}
A5='key kbAltF5' Y='key kbChar y'
M2=('run fv.fm._focus 0 zq_notes' 'key kbIns' 'run fv.fm._focus 0 zq_dir' 'key kbIns')
ASK1='Can1 pack |'

kt_test_section "082: the box"
pk "$A5" 'snap b' "$ENTER" "$W"
asked b; k 'one entry: its name, in the other folder; the endings' \
    '[[ $REPLY == *"Pack zq_notes to: "*" Endings: .tst .tar.tst "* ]]'
k '... an object that is not opened asks, another one packs' '[[ $CALLS == "${ASK1}Can2 pack =/zq_notes.tst|Pack2 =/zq_notes.tst @ zq_notes|" && -z $AS$Q$E ]]'
pk "${M2[@]}" 'run T_PAK_DO='\''echo new > "$1"'\' "$A5" 'snap b' "$ENTER" "$W"
asked b; k 'several: their folder'\''s name' '[[ $REPLY == *"Pack 2 entries to: "* ]]'
k '... the marks go, both panels are read again' "[[ \$CALLS == *'|Pack2 =/${P##*/}.tst @ zq_dir|zq_notes|' && \$RW0 == *' []' && \$RW1 == *'${P##*/}.tst '* && -z \$AS\$Q\$E ]]"
pk 'run T_PAK_DO='\''echo new > "$1"'\' "$A5" 'type aa.TAR.TST' "$ENTER" "$W" 'run echo "$(<$P/aa.TAR.TST)" > "$TMP/got"'
k 'a relative name is of this folder; the focus stays' '[[ $CALLS == *"|Pack2 @/aa.TAR.TST @ zq_notes|" && $RW0 == *"aa.TAR.TST "*">zq_notes []" && $(<"$TMP/got") == new && -z $AS$Q$E ]]'
pk 'run po 1 tst x' "$A5" "$ENTER" "$W" 'run fv.fm._go 0 /' 'run __FV_FM_FOC[0]=1' 'key kbIns' 'key kbIns' "$A5" 'snap c' "$ESC"
k 'the other panel is a plugin'\''s: this folder' '[[ $CALLS == *"|Can3 pack @/zq_notes.tst|Pack3 @/zq_notes.tst @ zq_notes|"* && -z $Q ]]'
asked c; k '... a root has no name; Esc: nothing is asked to pack' '[[ $REPLY == *"Pack 2 entries to: /archive.tst "* && $CALLS != *Pack*Pack* ]]'
pk 'run fv.fm._focus 0 ..' "$A5" 'run fv.fm._focus 0 zq_notes; T_CAN_RC=1 T_CAN="no tool"' "$A5" "$W" 'run T_CAN_RC=1 T_CAN=' "$A5" "$W"
k 'on ..: nothing; no ending that works here: why' '[[ $Q == "msg Cannot pack: no tool|msg Cannot pack: the plugin cannot do this|" && $CALLS != *Pack* ]]'

kt_test_section "082: a file is there"
# (the plugin as the contract has it: a yes counts for what was asked)
T3='run T_SEE=A; T_PAK_DO='\''if [[ ${5-} == "$T_SEE" ]]; then T_PAK_RC=0; else T_PAK_RC=3 T_PAK= T_PAKR=$T_SEE; fi'\'
PA='Pack2 =/zq_notes.tst @ zq_notes' CA="${ASK1}Can2 pack =/zq_notes.tst|" A1='Pack=zq_notes.tst is there already. Replace it?=|'
pk "$T3" 'key kbIns' 'run fv.fm._focus 0 zq_notes' "$A5" "$ENTER" "$ENTER" "$W" "$A5" "$ENTER" "$ESC" "$W"
k 'Enter is No, and Esc: one call each, nothing else, the mark stays' '[[ $CALLS == "$CA$PA|Can3 pack |Can4 pack =/zq_notes.tst|Pack4${PA#Pack2}|" && $AS == "$A1$A1" && $RW0 == *" [zq_notes ]" && -z $Q$E ]]'
pk "$T3" "$A5" "$ENTER" 'run T_SEE=B' "$Y" "$Y" "$W"
k 'Yes: again, with the answer; it is another one by then: asked again' '[[ $CALLS == "$CA$PA|$PA replace A|$PA replace B|" && $AS == "$A1$A1" && -z $Q$E ]]'

kt_test_section "082: reasons"
pk "$A5" 'type new' "$ENTER" "$W" "$A5" 'type zq_dir' "$ENTER" "$W" "$A5" 'type no/x.tst' "$ENTER" "$W" "$A5" 'type n.tst' 'run T_CAN_RC=1 T_CAN="no tst here"' "$ENTER" "$W"
k 'no ending, a folder, in no folder, an ending without its tool: nothing is asked to pack' \
    '[[ $CALLS != *Pack* && $Q == "msg Cannot pack to new: its ending has to say the format: .tst .tar.tst|msg Cannot pack to zq_dir: it is a folder, and the name of a new archive is wanted|msg Cannot pack to no/x.tst: no such folder (F7 makes one)|msg Cannot pack to n.tst: no tst here|" ]]'
pk 'key kbIns' 'run fv.fm._focus 0 zq_notes; T_PAK_RC=1 T_PAK="bad day"' "$A5" "$ENTER" "$W" 'run T_PAK_RC=2' "$A5" "$ENTER" "$W"
k 'the plugin'\''s reason: a box; its rc 2: no word; the mark stays' '[[ $Q == "msg Cannot pack to =/zq_notes.tst: bad day|" && $RW0 == *" [zq_notes ]" && -z $AS$E ]]'
pk 'run echo z > "$D2/a.tst"; ln "$D2/a.tst" "$D2/b.tst"; T_SRC=$D2/a.tst; fv.fm._reread 1; po 1 tst x' "$A5" "type $D2/b.tst" "$ENTER" "$W" \
    'run export KFM_JAIL=$D2' "$A5" "$ENTER" "$W" 'run unset KFM_JAIL'
k 'a file that a panel stands on, by another name; a source outside the jail' \
    '[[ $CALLS != *Pack* && $Q == "msg Cannot pack to =/b.tst: a panel has this file open|msg Cannot pack zq_notes: it is outside the jail (KFM_JAIL)|" ]]'
kt_test_log "082_Pack.sh completed"
