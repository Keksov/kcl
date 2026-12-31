#!/usr/bin/env bash
# 023_GetStop.sh - the member Get that does not come to its end: an archive that changes or is cut
# off, a full disk, no comparison, an Esc after each step. Nothing of it stands in the folder.
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fma_testlib.sh"
fma_init "$(basename "$0" .sh)" "$@"
source "$FM_SUITE_DIR/fma_getlib.sh"
arcs "$TMP/a" <<'ARCS'
zinit; ze a d=12345 crc=7; ze b d=123; ze d/bad d=99 crc=7; ze d/ok d=1; ze d/s fl=1 d=1234567890123; ze e/z d=5; zend > bad.zip
zinit; ze a d=1; ze b d=22; ze d/x d=333; ze d/y d=4; zend > good.zip
zinit; ze a d=9; ze b d=99; ze d/x d=999; ze d/y d=9; zend > other
{ th a 0 '' data; th d/ 5 '' '' 755; th d/f 0 '' more; th z 0 '' "$(printf '%600s' x)"; tend; } > t.tar
ARCS
A=$TMP/a Z=$TMP/a/z.zip

obj
if ! tarchive.can zip extract; then skip "zips" "$RESULT"; else
kt_test_section "023: the archive changes"
AT=0; cp "$A/good.zip" "$Z"; opn "$Z"; rd "$P"
cat "$A/other" > "$Z"; g "$P" a; is "since it was listed: nothing is unpacked" "$R $RUNS" "$CR / /  0"
rd "$P"; g "$P" a; is "... listed again" "$R" "0 / a=9 / "
cat "$A/good.zip" > "$Z"; rd "$P"
AT=1 DO='cat "$A/other" > "$Z"'; g "$P" a d; AT=0; is "while it is unpacked: nothing of it" "$R" "$CR / / "
rd "$P"; mv "$Z" "$Z.away"; g "$P" a; is "it is gone" "$R $RUNS" "$CR / /  0"
if ktool.gnu tar; then
    cp "$A/t.tar" "$A/c.tar"; opn "$A/c.tar"; rd "$P"
    declare -n o=__FV_FA_O_$O
    # (as if it were the same file)
    head -c 3300 "$A/t.tar" > "$A/c.tar"; fv.fmarc._ident "$A/c.tar"; o[id]=$REPLY
    g "$P" a d z; t "a tar that is cut off: tar reads to its end, so no file of it, and a \`?\`" "0 / d/ d/f=more / 0:*tar*|1:[?]*tar*|2:*tar*|"
    head -c 1700 "$A/t.tar" > "$A/c.tar"; fv.fmarc._ident "$A/c.tar"; o[id]=$REPLY
    g "$P" a d z; t "... earlier: what tar finds whole is there, the folder with a \`?\`" "0 / a=data d/ / 1:[?]*tar*|2:*tar*|"
    unset -n o
else skip "a tar that is cut off" "no GNU tar"; fi

kt_test_section "023: it cannot be done at all"
opn "$A/good.zip"; rd "$P"
AT=1 DO='TJOB_STATUS[0]=2 TJOB_LINES=("a: write error: No space left on device") TJOB_LINES_BATCH=(0)'
g "$P" a b; is "the disk is full: nothing is tried again" "$R $RUNS" "1 the disk is full / /  1"; AT=0
nope() { eval "t_n_$(declare -f "$1")"; eval "$1() { RESULT=''; return ${2-1}; }"; g "$P" a; eval "$(declare -f "t_n_$1" | sed '1s/t_n_//')"; }
nope tjob.stage; is "no temporary folder" "$R" "1 no temporary folder can be made / / "
nope ttreecmp.compare 2; is "no comparison: nothing counts as whole" "$R" "1 what was unpacked cannot be compared with the list / / "
nope ttreecmp.read 3; is "... of what is there" "$R" "1 what was unpacked cannot be compared with the list / / "
nope tarchive.extractJob; is "the tool cannot be asked" "$R" "1 the tool cannot be asked for it / / "
g "$P" a; is "... and again as ever" "$R" "0 / a=1 / "; N=$RUNS

kt_test_section "023: Esc"
r='' w=''
DO='tjob.cancel'
for (( i = 1; i < N; i++ )); do AT=$i; g "$P" a d; r+="$R|"; w+='2 / / |'; done
is "after each step but the last one (of $N): rc 2, nothing is there" "$r" "$w"
AT=$N; g "$P" a d; is "... after that" "${R%% *}${R##*/ }" 2
opn "$A/bad.zip"; rd "$P"; AT=2; g "$P" a b d; is "while each is unpacked again" "$R" "2 / / "
AT=0; opn "$A/good.zip"; rd "$P"; g "$P" a; is "then as ever" "$R" "0 / a=1 / "
c Close; left "$O"; is "nothing is left" "$R" ''
fi
kt_test_log "023_GetStop.sh completed"
