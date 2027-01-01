#!/usr/bin/env bash
# 029_Test.sh - `Test archive` on real archives: whole ones, a wrong check sum, a cut one, an encrypted one, no archive;
# in the archive's own panel; one that changes meanwhile. What the box does: fv.fm/tests/079; what the
# tools find: tarchive's tests 017 to 019. Keys: fma_steplib.sh.
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fma_testlib.sh"
fma_init "$(basename "$0" .sh)" "$@"
source "$FM_SUITE_DIR/fma_cplib.sh"
arcs "$L" <<'ARCS'
zinit; ze docs/ mode=40755 os=3; ze docs/b d=in-docs; ze -x d=dash; zend > m.zip
zinit; ze a.txt d=text; ze bad d=12345 crc=7; zend > crc.zip
zinit; ze a.txt d=text; ze s fl=1 d=1234567890123; zend > enc.zip
{ th d/ 5 '' '' 755; th d/f 0 '' 1234 644; tend; } > t.tar
{ th d/f 0 '' 1234 644; } > cut.tar
zinit; ze d/f d=1234; zend > t.zip
ARCS
head -c 40 "$L/t.zip" > "$L/cut.zip"
echo text > "$L/plain"
T='cmd cmFmTest'

obj
if ! tarchive.can zip test; then skip "zips" "$RESULT"; else
kt_test_section "029: archives as they are"
# (X: zips in the place of the tars where there is no GNU tar)
X=tar; if ! ktool.gnu tar; then X=zip; fi
F m.zip "t.$X"
cp_ "${STEPS_[@]}" "$T" "$W" 'run pan 1'
on 1; c5 "a zip and a $X: whole, the marks stay" '[[ $Q == "msg 2 archives are whole.|" && -z $ERR && $T_ == "keep=keep " && $MARKS == 2 ]]'
F m.zip crc.zip enc.zip "cut.$X" plain
cp_ "${STEPS_[@]}" "$T" "$W" "$ESC"
c5 "a wrong check sum, an encrypted one, a cut $X, a text: a row each, the whole one has none" \
    '[[ -z $Q && $ERR == "Whole: 5 "*";" && $ERR != *";"*";" && $ERR != *m.zip=* && $ERR == *crc.zip=*"|"* && $ERR == *enc.zip=*"|"* && $ERR == *cut.$X=*"|"* && $ERR == *plain=*"|"* && $T_ == "keep=keep " ]]'

kt_test_section "029: in the archive's own panel"
cp_ "${ZIP[@]}" 'run fv.fm._focus 0 docs' "$ENTER" "$W" "$T" "$W" 'key kbF4' 'run pan 1'
on 1; c5 "from a folder in it: the archive is told, the panel stays; F4 says why not" \
    '[[ $Q == "msg m.zip is whole.|msg Cannot edit in arc: this cannot be done in an archive yet|" && -z $ERR && $NAMES == *"b|"* ]]'

kt_test_section "029: the member"
arcs "$L" <<'ARCS'
zinit; ze docs/b d=in-docs; ze -x d=dash; zend > m.zip
ARCS
eval "t_id_$(declare -f fv.fmarc._ident)"
N=0
fv.fmarc._ident() { N=$(( N + 1 )); t_id_fv.fmarc._ident "$@"; if (( N == 2 )); then REPLY+=x; fi; }
c Open "$L/m.zip"; c Test
is "written to while it is tested: not whole" "$R" "1 the archive has changed while it was tested"
c Test
is "... and again: whole" "$R" 0
fi
kt_test_log "029_Test.sh completed"
