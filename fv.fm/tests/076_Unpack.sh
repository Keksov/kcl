#!/usr/bin/env bash
# 076_Unpack.sh - Alt+F9 with the tests' plugin (fm_tstplug.sh): the box, one archive and three, a folder of its
# own, one that cannot be opened, read or unpacked between two good ones, what is no archive, the marks, and that
# nothing is left. Questions: 077_UnpackAsk.sh; cancels, a Retry, the archives themselves: 078_UnpackMore.sh. Real
# archives: fv.fmarc/tests/028. The key in a plugin's panel: 057_Gate.sh.

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fm_testlib.sh"
fm_init "$(basename "$0" .sh)" "$@"
source "$FM_TESTS_DIR/fm_steplib.sh"
source "$FM_TESTS_DIR/fm_pluglib.sh"
source "$FM_TESTS_DIR/fm_tstlib.sh"
source "$FM_TESTS_DIR/fm_cplib.sh"
source "$FM_TESTS_DIR/fm_unlib.sh"
T0='zq_other=other zq_sub/'

kt_test_section "076: one archive"
un "$(f9 a.tar.tst)" "$A9" 'snap 1' "$ENTER" "$W"
load 1
u 'the box: its name, the other folder, the check box off; all of it is in the target' \
    '[[ $TXT == *"Unpack a.tar.tst to:"* && $TXT == *"/fx/other"* && $TXT == *"[ ] Each into a folder of its own"* && -z $E$Q ]] && tree "one=one of a.tar.tst two=two of a.tar.tst $T0"'
a=$P/a.tar.tst
u '... opened by an object of its own, closed at the end' '[[ $CALLS == "Open1 $a|Can1 copyout $a|Read1 $a|Get1 $a|Close1|" ]]'
un "$(f9 a.tar.tst)" "$A9" 'key kbAltO o' "$ENTER" "$W"
u 'Alt+O: into a folder of its own, called as the archive without its longest ending' '[[ -z $E$Q ]] && tree "a/ a/one=one of a.tar.tst a/two=two of a.tar.tst $T0"'
mode() { stat -c %a "$1" 2>/dev/null || stat -f %Lp "$1"; }
kt_test_start "... with the mode of any new folder"
mkdir "$TMP/any"
if (( WIN )); then kt_test_pass 'SKIP: ENV no modes here'; elif [[ $(mode "$D2/a") == "$(mode "$TMP/any")" ]]; then kt_test_pass ok; else kt_test_fail "mode [$(mode "$D2/a")]"; fi
un "$(f9 b.tst)" "$A9" "type $D2/no" "$ENTER" "$A9" "$ESC" "$(f9 zq_dir)" "$A9" 'run fv.fm._focus 0 ..' "$A9"
u 'a target that is not there, Esc, a folder, `..`: nothing' \
    '[[ -z $E$CALLS && $Q == "msg Cannot unpack to $D2/no: no such folder (F7 makes one)|msg Cannot unpack zq_dir: it is not a file|" ]] && tree "$T0"'

kt_test_section "076: three archives"
un "$ALL3" "$A9" 'snap 1' "$ENTER" "$W"
load 1
OWN='a/ a/one=one of a.tar.tst a/two=two of a.tar.tst b/ b/one=one of b.tst b/two=two of b.tst c/ c/one=one of c.tst c/two=two of c.tst'
u 'the check box is on: each in its folder, the marks are gone' '[[ $TXT == *"Unpack 3 archives to:"* && $TXT == *"[X] Each into"* && -z $E$Q$M ]] && tree "$OWN $T0"'
AC='a/ a/one=one of a.tar.tst a/two=two of a.tar.tst c/ c/one=one of c.tst c/two=two of c.tst'
# (N ARCHIVE WHY: the member T_N_DO says no to that archive)
no() { local c; printf -v c 'if [[ $1 == *%s ]]; then kk._return %q; return 1; fi; %s' "$2" "$3" "${4-}"; printf 'run T_%s_DO=%q' "$1" "$c"; }
un "$ALL3" "$(no READ b.tst 'a bad list')" "${G9[@]}" "$ESC"
u "the second one cannot be read: the others are there, one box, its mark stays" '[[ $E == "Unpacked 3 b.tst=a bad list|;" && -z $Q && $M == "b.tst " ]] && tree "$AC $T0"'
un "$ALL3" "$(no OPEN a.tar.tst 'no archive')" "$(no GET c.tst 'no space' "$GETS; return 0")" "${G9[@]}" "$ESC"
u "the first cannot be opened, the third not unpacked: one box for both" '[[ $E == "Unpacked 3 a.tar.tst=no archive|c.tst=no space|;" && -z $Q && $M == "a.tar.tst c.tst " ]] && tree "b/ b/one=one of b.tst b/two=two of b.tst $T0"'
un "$ALL3" 'run fv.fm._mark 0 1 zq_dir; T_CAN_RC=1 T_CAN="no tool here"' "${G9[@]}" "$ESC"
u 'a folder among the marks, and a plugin that cannot: a row each, one box' \
    '[[ $E == "Unpacked 4 "*"zq_dir=it is not a file|"* && $E == *"a.tar.tst=no tool here|b.tst=no tool here|c.tst=no tool here|"* && $E != *";"*";"* && $CALLS != *Get* && $M == "a.tar.tst b.tst c.tst zq_dir " ]] && tree "$T0"'
un "$ALL3" "$(gd 'if [[ $1 == *b.tst ]]; then printf 1 > "$3/one"; __tw[1]="bad crc"; __tw[2]="a name that leads out"; else '"$GETS"'; fi; return 0')" "$A9" 'key kbAltO o' "$ENTER" "$W" 'key kbChar o' "$W" 'key kbChar o' "$W" "$ESC"
u 'without folders: what the second one lacks, by its name; the archive itself where no entry is shown' \
    '[[ $E == "Unpacked "*"b.tst=a name that leads out|"* && $E == *"two=b.tst: bad crc|"* && $E != *";"*";"* && $M == "b.tst " ]] && tree "one=one of c.tst two=two of c.tst $T0"'

kt_test_log "076_Unpack.sh completed"
