#!/usr/bin/env bash
# 078_UnpackMore.sh - Alt+F9: Esc in the job of one archive; a Retry; a target that cannot be written; an entry in
# the place of an archive. The rest: 076_Unpack.sh, 077_UnpackAsk.sh.

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fm_testlib.sh"
fm_init "$(basename "$0" .sh)" "$@"
source "$FM_TESTS_DIR/fm_steplib.sh"
source "$FM_TESTS_DIR/fm_pluglib.sh"
source "$FM_TESTS_DIR/fm_tstlib.sh"
source "$FM_TESTS_DIR/fm_joblib.sh"
source "$FM_TESTS_DIR/fm_cplib.sh"
source "$FM_TESTS_DIR/fm_unlib.sh"
T0='zq_other=other zq_sub/'
OA='a/ a/one=one of a.tar.tst a/two=two of a.tar.tst'
# bad CODE - a step's: what `Get` does for b.tst; for the others all is well
bad() { gd "if [[ \$1 == *b.tst ]]; then $1; else $GETS; fi; return 0"; }

kt_test_section "078: an Esc in a job, a Retry"
# (until the second one's job runs)
INJ='run if [[ -z ${INB-} || ${__TJ_JOB[st]-} != run ]]; then SI=$(( SI - 1 )) RESULT=evNothing; return 0; fi'
un "$ALL3" "run rm -f $FLAG; $HOLD" "$(bad ": > \"\$3/one\"; INB=1; tst_job || { if [[ \$REPLY == '' ]]; then return 2; fi; kk._return \"\$REPLY\"; return 1; }")" "$A9" "$ENTER" "$INJ" "$ESC" "$W"
u 'Esc while the second is unpacked: the first stays, no box, no third' '[[ -z $E$Q && $M == "b.tst c.tst " && $CALLS != *Open3* && $CALLS == *"Close2|" ]] && tree "$OA $T0"'
un "$ALL3" "run mkdir $D2/two" "$(printf 'run T_OPEN_DO=%q' 'if [[ $1 == *a.tar.tst ]]; then kk._return "no archive"; return 1; fi')" "$A9" 'key kbAltO o' "$ENTER" "$W" 'key kbChar o' "$W" "run rmdir $D2/two" 'key kbAltR r' "$W" 'key kbChar o' "$W" 'snap 1' "$ESC"
load 1; u 'Retry: what could not be placed of two archives is, with a question, from what was unpacked; the first stays listed' \
    '[[ $E == "Unpacked 5 a.tar.tst=no archive|two=b.tst: "*"|two=c.tst: "*"| retry;Unpacked 5 a.tar.tst=no archive|;" && $TXT == *"Unpacked 4 of 5; 1 failed"* && $CALLS != *Open4* && $M == "a.tar.tst " ]] && tree "one=one of c.tst two=two of c.tst $T0"'

kt_test_section "078: the target"
cat > "$TMP/ro" <<'RO'
chmod 555 "$D2"
if [[ -w $D2 ]]; then fv.fm._unNew() { return 1; }; fi
RO
un "$ALL3" 'run source $TMP/ro' "${G9[@]}" "$ESC" "run chmod 755 $D2"
N='not copied: the target folder cannot be written'
u 'it cannot be written: a row each, nothing is opened' '[[ $E == "Unpacked 3 a.tar.tst=$N|b.tst=$N|c.tst=$N|;" && -z $CALLS && $M == "a.tar.tst b.tst c.tst " ]] && tree "$T0"'
un "$ALL3" "$(bad 'fv.fm._cpTw() { REPLY="the target has gone"; }')" "${G9[@]}" "$ESC"
u 'it goes while the second is unpacked: a row for it and for the third, their marks stay' '[[ $E == "Unpacked "*" b.tst=the target has gone|c.tst=the target has gone|;" && $M == "b.tst c.tst " ]] && tree "$OA $T0"'
# (b.tst gives an entry a.tar.tst, one b.tst and one c.tst)
OWNS='for n in a.tar b c; do printf bad > "$3/$n.tst"; done'
t_own() { t_two "$1"; eval "${1}_name=(a.tar.tst b.tst c.tst) ${1}_kind=(f f f) ${1}_size=(3 3 3) ${1}_mtime=(1 1 1) ${1}_mode=(644 644 644)"; }
un "$ALL3" 'run T_LIST=t_own' "$(gd "$OWNS; return 0")" "$A9" "type $P" 'key kbAltO o' "$ENTER" "$W" 'key kbChar o' "$W" 'key kbChar o' "$W" 'key kbChar o' "$W" "$ESC"
TA='refused: the file of that name in the target is an archive to unpack, or a panel has it open'
u 'an entry with the name of an archive, its folder the target: refused, every time; none of them is touched' '[[ $E == "Unpacked 9 a.tar.tst=a.tar.tst: $TA|"* && $E == *"|c.tst=c.tst: $TA|"* && $E != *";"*";"* && $M == "a.tar.tst b.tst c.tst " ]]'

kt_test_log "078_UnpackMore.sh completed"
