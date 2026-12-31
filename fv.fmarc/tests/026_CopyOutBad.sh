#!/usr/bin/env bash
# 026_CopyOutBad.sh - F5 out of a zip: a bad and an encrypted entry, the question for a folder that may not
# be whole, names that are one here, names that lead out of the archive. The rest: 025_CopyOut.sh.
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fma_testlib.sh"
fma_init "$(basename "$0" .sh)" "$@"
source "$FM_SUITE_DIR/fma_cplib.sh"
arcs "$L" <<'ARCS'
zinit; ze docs/ mode=40755 os=3; ze docs/b d=in-docs; ze a.txt d=text; ze -x d=dash; ze bad d=12345 crc=7; ze f/ok d=1; ze f/bad d=2 crc=7; ze g/bad d=3 crc=7; ze s fl=1 d=1234567890123; ze ../up d=up; ze "/abs" d=abs; zend > m.zip
zinit; ze README d=1; ze Readme d=22; ze other d=333; zend > fold.zip
ARCS

obj
if ! tarchive.can zip extract; then skip "zips" "$RESULT"; else
kt_test_section "026: not whole"
F bad s a.txt
ON_T='echo good > bad; echo good > s'
cp_ "${ZIP[@]}" "${STEPS_[@]}" "${F5[@]}" "$ESC" 'run pan 1'
on 1; c5 "a wrong check sum, an encrypted one: rows, the good files of the target stay, the marks too" '[[ $T_ == "a.txt=text bad=good keep=keep s=good " && $MARKS == 2 && $ERR == "Copied 3 "*"bad="*CRC*"|"*"s=encrypted|"*";" && -z $ASK ]]'
F f g
cp_ "${ZIP[@]}" "${STEPS_[@]}" "${F5[@]}" "$ENTER" "$W" "$ESC" 'run pan 1'
on 1; c5 "two folders with a bad file: one question, Enter is No" '[[ $T_ == "keep=keep " && $MARKS == 2 && $ASK == "The tool reported an error for 2 folders: "*CRC*". Copy them all the same?|" && $ERR == "Copied 2 "*f=*g=*";" ]]'
cp_ "${ZIP[@]}" "${STEPS_[@]}" "${F5[@]}" 'key kbChar y' "$W" "$ESC" 'run pan 1'
on 1; c5 "... Yes: they are there, and the rows" '[[ $T_ == "f/ "*"f/ok=1 g/ "* && $MARKS == 2 && $ERR == "Copied 2 "*f=*g=*";" ]]'

kt_test_section "026: names"
cp_ 'run fv.fm._focus 0 fold.zip' "$ENTER" "$W" 'run fv.fm._markAll 0 1' "${F5[@]}" "$ESC"
if [[ $WIN == 1 || $OSTYPE == darwin* ]]; then
    c5 "two that are one here: neither, and told" '[[ $T_ == "keep=keep other=333 " && $ERR == "Copied 3 README=another name here differs only in its letters|Readme=another name here differs only in its letters|"*";" ]]'
else c5 "two that differ in their letters" '[[ $T_ == "README=1 Readme=22 keep=keep other=333 " && -z $ERR ]]'; fi
cp_ "${ZIP[@]}" 'run pan 0' 'run fv.fm._markAll 0 1' "${F5[@]}" 'key kbChar n' "$W" "$ESC"
on 0; c5 "all of the archive, with names that lead out of it: nothing beside the target" '[[ $T_ == "-x=dash a.txt=text"*" docs/ "*" keep=keep " && $T_ != *up* && ! -e $TMP/o/up && ! -e $TMP/up && ! -e /abs ]]'

fi
kt_test_log "026_CopyOutBad.sh completed"
