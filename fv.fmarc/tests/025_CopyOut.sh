#!/usr/bin/env bash
# 025_CopyOut.sh - F5 out of a zip, by keys: what stands in the target, a new name, the archive itself
# as the target, the marks; and that nothing is written around the target or left. What is
# not whole, names: 026_CopyOutBad.sh; tars and a cancel: 027_CopyOutTar.sh. What is unpacked:
# 020-023; what kfm does with it: fv.fm/tests/073 to 075. Keys: fma_steplib.sh.
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fma_testlib.sh"
fma_init "$(basename "$0" .sh)" "$@"
source "$FM_SUITE_DIR/fma_cplib.sh"
arcs "$L" <<'ARCS'
zinit; ze docs/ mode=40755 os=3; ze docs/b d=in-docs; ze docs/in/c d=c; ze a.txt d=text; ze -x d=dash; zend > m.zip
ARCS

obj
if ! tarchive.can zip extract; then skip "zips" "$RESULT"; else
kt_test_section "025: files and folders"
F a.txt -x docs
cp_ "${ZIP[@]}" "${STEPS_[@]}" 'run pan 0' "${F5[@]}" 'run pan 1'
on 0; m=$MARKS; on 1
c5 "a file, a name like an option, a folder: they are there, the marks are gone, the other panel shows them" '[[ $T_ == "-x=dash a.txt=text docs/ docs/b=in-docs docs/in/ docs/in/c=c keep=keep " && $m$MARKS == 30 && -z $ERR$Q$ASK ]] && on 1 1 && [[ $NAMES == *"docs|"*"-x|"*"a.txt|"* ]]'
F docs in
cp_ "${ZIP[@]}" "${STEPS_[0]}" "$ENTER" "$W" "${STEPS_[2]}" "${F5[@]}"
c5 "a folder below the top" '[[ $T_ == "in/ in/c=c keep=keep " && -z $ERR$Q ]]'
F a.txt
ON_T='echo old > new'
cp_ "${ZIP[@]}" "${STEPS_[@]}" "$V" "type $TMP/o/t/x.txt" "$ENTER" "$W" "$V" "type $TMP/o/t/new" "$ENTER" "$W" 'key kbChar o' "$W"
c5 "a new name, and one that is there: overwritten" '[[ $T_ == "keep=keep new=text x.txt=text " && -z $ERR$Q ]]'

kt_test_section "025: the archive itself"
F a.txt
cp_ "${ZIP[@]}" "${STEPS_[@]}" "$V" "type $L/m.zip" "$ENTER" "$W" 'key kbChar o' "$W" "$ESC" 'run pan 1'
on 1; c5 "as the target: refused, it is as it was" '[[ $T_ == "keep=keep " && -n $ERR$Q ]] && arc_at z/m.zip// a.txt'
fi
kt_test_log "025_CopyOut.sh completed"
