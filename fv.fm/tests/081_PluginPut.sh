#!/usr/bin/env bash
# 081_PluginPut.sh - F5 from a folder into a plugin's panel, and Shift+F6 in one, with the tests' plugin (fm_tstplug.sh): the
# box, what is asked of the plugin, the question about what is there, its No and its Yes, a reason, an Esc, the
# marks, the focus; what never gets to the plugin. Real archives: fv.fmarc/tests/036 to 038.

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fm_testlib.sh"
fm_init "$(basename "$0" .sh)" "$@"
source "$FM_TESTS_DIR/fm_steplib.sh"
source "$FM_TESTS_DIR/fm_pluglib.sh"
source "$FM_TESTS_DIR/fm_tstlib.sh"
source "$FM_TESTS_DIR/fm_cplib.sh"

eval "t_ask_$(declare -f fv.fm._ask)"
fv.fm._ask() { printf '%s=%s=%s|' "$1" "$2" "${3-}" >> "$TMP/ask"; t_ask_fv.fm._ask "$@"; }
eval "t_ch_$(declare -f mk_fx)"
mk_fx() { t_ch_mk_fx; echo zip > "$D2/a.zip"; }
# row NAME N: the focus and the marks of panel N
row() {
    local r=$RESULT k
    local -n __rd=__FMFV_${2}_dn __rm=__FMFV_${2}_marks
    { printf '>%s [' "${__rd[__FV_FM_FOC[$2]]}"
    for k in "${__rd[@]}"; do if [[ ${__rm[$k]-} == 1 ]]; then printf '%s ' "$k"; fi; done
    printf ']'; } > "$TMP/row.$1"
    RESULT=$r
}
# pt STEP... - the plugin at x in panel 0, its file a.zip of the folder in panel 1, two marked there, which is the active one; AS the questions;
# CALLS without the opening and the end; ROW panel 1, ROW0 panel 0
OPN='Open1 x|Src1|Read1 x|Title1 x|'
pt() {
    rm -f -- "$TMP/ask" "$TMP"/row.*
    go "${PO[0]}" 'run T_SRC=$D2/a.zip T_PUT_RC=0 T_REN_RC=0' "${PO[@]:1}" "${PRE_[@]}" "$@" 'run row e 1' 'run row f 0'
    rd AS "$TMP/ask"; rd ROW "$TMP/row.e"; rd ROW0 "$TMP/row.f"
    CALLS=${CALLS#"$OPN"} CALLS=${CALLS%'Close1|'} CALLS=${CALLS//"$D2"/@}
}
PRE_=('key kbTab' 'run fv.fm._focus 1 zq_other' 'key kbIns' 'run fv.fm._focus 1 zq_sub' 'key kbIns')
Y='key kbChar y'
AGAIN='Read1 x|Title1 x|'
PUT='Can1 copyin x|Put1 x @ zq_sub|zq_other'

kt_test_section "081: F5 into it"
pt 'key kbF5' 'snap b' "$ENTER" "$W"
k 'left as it came: the plugin gets them, both panels are read again, the marks go' \
    '[[ $CALLS == "$PUT|$AGAIN" && $ROW == *" []" && $ROW0 == ">zq_notes []" && -z $AS$Q$E ]]'
asked b; k '... the line has the title of its panel' '[[ $REPLY == *"Copy 1 file and 1 folder to: /a.zip/docs "* ]]'
pt 'key kbF5' "type $P" "$ENTER" "$W"
k 'a folder typed there: a copy, and the plugin is not asked' '[[ $CALLS == "Can1 copyin x|" && -f $P/zq_other && -z $AS$Q$E ]]'
F5_=('key kbF5' "$ENTER" "$W")
pt 'key kbF5' "$ESC" 'run T_PUT_RC=1 T_PUT="bad day"' "${F5_[@]}" 'run T_PUT_RC=2' "${F5_[@]}"
k 'Esc: nothing; a reason: a box; rc 2: no word. The marks stay, nothing is read' \
    '[[ $Q == "msg Cannot copy to /a.zip/docs: bad day|" && $CALLS == "Can1 copyin x|$PUT|$PUT|" && $ROW == *" [zq_sub zq_other ]" && -z $AS$E ]]'

kt_test_section "081: something is there"
# (the plugin as the contract has it: a yes counts for what was asked)
T3='run T_SEE=A; T_PUT_DO='\''if [[ ${5-} == "$T_SEE" ]]; then T_PUT_RC=0; else T_PUT_RC=3 T_PUT="2 files: a, d/b" T_PUTR=$T_SEE; fi'\'
A2='Copy=2 files are in the archive already: a, d/b. Replace them?=|'
pt "$T3" 'key kbF5' "$ENTER" "$ENTER" "$W" 'key kbF5' "$ENTER" "$ESC" "$W"
k 'Enter is No, and Esc: one call each, nothing else, the marks stay' '[[ $CALLS == "$PUT|$PUT|" && $AS == "$A2$A2" && $ROW == *" [zq_sub zq_other ]" && -z $Q$E ]]'
pt "$T3" 'key kbF5' "$ENTER" "$Y" "$W"
k 'Yes: again, with the answer' '[[ $CALLS == "$PUT|Put1 x @ zq_sub|zq_other replace A|$AGAIN" && $AS == "$A2" && $ROW == *" []" && -z $Q$E ]]'
pt "$T3" 'key kbF5' "$ENTER" 'run T_SEE=B' "$Y" "$ENTER" "$W"
k 'it is another answer by then: asked again, and No' '[[ $CALLS == "$PUT|Put1 x @ zq_sub|zq_other replace A|" && $AS == "$A2$A2" && $ROW == *" [zq_sub zq_other ]" ]]'
pt "run T_PUT_RC=3 T_PUT=\$'1 file: a\\tb: c'" 'key kbF5' "$ENTER" "$ESC" "$W"
k 'one file, its name as it can be shown' '[[ $AS == "Copy=1 file is in the archive already: a?b: c. Replace it?=|" ]]'
pt 'run T_REN_RC=3 T_REN="1 file: a"' 'key kbTab' 'key kbShiftF6' 'type new' "$ENTER" "$W"
k 'a 3 of another member is a reason' '[[ $Q == "msg Cannot rename to new: 1 file: a|" && -z $AS ]]'

kt_test_section "081: what never gets to the plugin"
PRE_=('key kbTab')
pt 'run ln "$D2/a.zip" "$D2/zz" && fv.fm._reread 1' 'run fv.fm._focus 1 a.zip' "${F5_[@]}" 'run fv.fm._focus 1 zz' "${F5_[@]}" \
    'run fv.fm._focus 1 zq_other; export KFM_JAIL=$P' "${F5_[@]}" 'run unset KFM_JAIL'
CI='Can1 copyin x|' AZ='to /a.zip/docs:'
k 'its own file, another name of it, a source outside the jail' \
    '[[ $CALLS == "$CI$CI$CI" && $Q == "msg Cannot copy a.zip $AZ a panel has this file open|msg Cannot copy zz $AZ a panel has this file open|msg Cannot copy zq_other $AZ it is outside the jail (KFM_JAIL)|" ]]'
pt 'run mv "$D2/a.zip" "$D2/zq_sub/a.zip"; fv.fm._srcDrop "${__FV_FM_PO[0]}"; T_SRC=$D2/zq_sub/a.zip; fv.fm._srcSet "${__FV_FM_PO[0]}"' 'run fv.fm._focus 1 zq_sub' 'key kbF5' "$ENTER" "$W"
k 'a folder that holds it' '[[ $CALLS != *Put* && $Q == "msg Cannot copy zq_sub to /a.zip/docs: it holds a file that a panel has open|" ]]'
pt 'run po 1 tst y' 'run fv.fm._focus 1 zq_notes' 'key kbF5' 'snap b' "$ENTER" "$W"
asked b; k 'from another plugin: to a folder first' '[[ $CALLS != *Put* && $REPLY == *"Not into tst: copy it to a folder first"* && -z $Q ]]'

kt_test_section "081: Shift+F6"
PRE_=()
RD='T_REN_DO='\''tst_l2() { tst_files "$1"; eval "${1}_name[1]=zq_new"; }; T_LIST=tst_l2'\'
pt "run $RD" 'key kbShiftF6' 'snap b' 'type zq_new' "$ENTER" "$W"
k 'the new name has the focus' '[[ $CALLS == "Can1 rename x|Rename1 x zq_notes|zq_new|$AGAIN" && $ROW0 == ">zq_new []" && -z $Q$AS$E ]]'
asked b; k '... the box of kfm' '[[ $REPLY == *"Rename zq_notes to: zq_notes "* ]]'
pt 'key kbShiftF6' "$ENTER" 'key kbShiftF6' 'type x' "$ESC" 'run T_REN_RC=1 T_REN="it is there"' 'key kbShiftF6' 'type x' "$ENTER" "$W" 'run fv.fm._focus 0 ..' 'key kbShiftF6' "$W"
CR_='Can1 rename x|'
k 'the same name, Esc: nothing; a reason; on ..: nothing' '[[ $CALLS == "$CR_$CR_${CR_}Rename1 x zq_notes|x|$CR_" && $Q == "msg Cannot rename to x: it is there|" ]]'
kt_test_log "081_PluginPut.sh completed"
