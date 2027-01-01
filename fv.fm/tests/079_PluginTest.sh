#!/usr/bin/env bash
# 079_PluginTest.sh - `File`, `Test archive` with the tests' plugin (fm_tstplug.sh): one archive, three, one that is not
# whole, what cannot be tested, the plugin's own panel, Esc. Real archives: fv.fmarc/tests/029.

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fm_testlib.sh"
fm_init "$(basename "$0" .sh)" "$@"
source "$FM_TESTS_DIR/fm_steplib.sh"
source "$FM_TESTS_DIR/fm_pluglib.sh"
source "$FM_TESTS_DIR/fm_tstlib.sh"
source "$FM_TESTS_DIR/fm_joblib.sh"
source "$FM_TESTS_DIR/fm_cplib.sh"
source "$FM_TESTS_DIR/fm_unlib.sh"
T0='zq_other=other zq_sub/' T='cmd cmFmTest' YES='run T_TEST_RC=0 T_TEST='
# td CODE - a step's: what `Test` does; TL the archive it stands on
td() { printf 'run T_OPEN_DO=%q T_TEST_DO=%q' 'TL=$1' "$1"; }

kt_test_section "079: a folder's panel"
un "$YES" "$(f9 a.tar.tst)" 'key kbF9' 'type fh' "$W"
a=$P/a.tar.tst
u 'one, by the menu: whole; nothing is listed, unpacked or written' '[[ -z $E && $Q == "msg a.tar.tst is whole.|" && $CALLS == "Open1 $a|Can1 test $a|Test1|Close1|" ]] && tree "$T0"'
un "$YES" "$ALL3" "$T" "$W" "$(td 'if [[ $TL == *b.tst ]]; then kk._return "bad crc"; return 1; fi')" "$T" "$W" 'snap 1' "$ESC"
load 1; u 'three; then one of them damaged: one box, the third is tested too; the marks stay' \
    '[[ $Q == "msg 3 archives are whole.|" && $E == "Whole: 3 b.tst=bad crc|;" && $TXT == *"Whole: 2 of 3; 1 failed"* && $CALLS == *"Test6|Close6|" && $M == "a.tar.tst b.tst c.tst " ]] && tree "$T0"'
un "$YES" "$(f9 zq_dir)" "$T" 'run fv.fm._focus 0 ..' "$T" "$ALL3" 'run fv.fm._mark 0 1 zq_dir' \
    'run T_OPEN_DO='\''if [[ $1 == *b.tst ]]; then kk._return "no archive"; return 1; fi'\''; T_CAN_RC=1 T_CAN="no tool"' "$T" "$W" "$ESC"
u 'a folder, `..`, one that does not open, no tool: never whole, never tested' \
    '[[ $Q == "msg Cannot test zq_dir: it is not a file|" && $E == "Whole: 4 "*"zq_dir=it is not a file|"* && $E == *"a.tar.tst=no tool|b.tst=no archive|c.tst=no tool|"* && $CALLS != *"|Test"* ]] && tree "$T0"'
un "$YES" "$ALL3" "run rm -f $FLAG; $HOLD" "$(td 'if [[ $TL == *b.tst ]]; then INB=1; tst_job; return 0; fi')" "$T" \
    'run if [[ -z ${INB-} || ${__TJ_JOB[st]-} != run ]]; then SI=$(( SI - 1 )) RESULT=evNothing; return 0; fi' "$ESC" "$W"
u 'Esc while the second is tested: no box, though its Test says yes, and no third' '[[ -z $E$Q && $CALLS == *"Test2|Close2|" ]] && tree "$T0"'

kt_test_section "079: the plugin's panel"
IN='run po 0 tst x; T_OPEN_DO='
un "$YES" "run T_SRC=\$P/b.tst T_BASE=\$P" "$IN" "$T" "$W" "$(td 'kk._return "bad crc"; return 1')" "$T" "$W" "$ESC" 'run T_CAN_RC=1 T_CAN="no tool"' "$T"
u 'what it stands on, by its own object: whole, damaged, no tool; the panel stays' \
    '[[ $Q == "msg b.tst is whole.|msg Cannot test tst: no tool|" && $E == "Whole: 1 b.tst=bad crc|;" && $CALLS != *Open2* && $CALLS == *"Can1 test x|Src1|Test1|Can1 test x|Src1|Test1|Can1 test x|Close1|" ]] && tree "$T0"'

kt_test_log "079_PluginTest.sh completed"
