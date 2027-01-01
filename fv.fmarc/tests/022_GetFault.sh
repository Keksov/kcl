#!/usr/bin/env bash
# 022_GetFault.sh - the member Get when something is wrong: a wrong check sum, a tool that
# leaves something out and says nothing. What is not whole never stands in the folder without a
# `?`, and nothing is left beside it.
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fma_testlib.sh"
fma_init "$(basename "$0" .sh)" "$@"
source "$FM_SUITE_DIR/fma_getlib.sh"
arcs "$TMP/a" <<'ARCS'
zinit; ze a d=12345 crc=7; ze b d=123; ze d/bad d=99 crc=7; ze d/ok d=1; ze d/s fl=1 d=1234567890123; ze e/z d=5; zend > bad.zip
zinit; for i in {10..73}; do ze "f$i" d=$i; done; ze x d=1 crc=7; zend > lots.zip
zinit; ze a d=1; ze b d=22; ze d/x d=333; ze d/y d=4; zend > good.zip
ARCS
A=$TMP/a

obj
if ! tarchive.can zip extract; then skip "zips" "$RESULT"; else
kt_test_section "022: a wrong check sum"
opn "$A/bad.zip"; rd "$P"
g "$P" a; t "a file: not there, and the tool's line" "0 / / 0:*CRC*|"
g "$P" a b e; t "among three: the two others are whole" "0 / b=123 e/ e/z=5 / 0:*CRC*|"
# (FreeBSD's own unzip ends at the first wrong sum: what is behind it is not there)
OK_=' d/ok=1'; if tarchive._unzip && [[ -z ${__TAR_UNZIP[info]-} ]]; then OK_=''; fi
g "$P" d; t "in a folder: it stays, with a \`?\`, and what was left out" "0 / d/ d/bad=*$OK_ / 0:[?]*CRC*; without 1 entry: s (encrypted)|"
g "$P" b d; t "... beside a whole one" "0 / b=123 d/ d/bad=*$OK_ / 1:[?]*CRC*; without 1 entry: s (encrypted)|"
rd "${P}d"; g "${P}d" bad ok; t "below the top" "0 / ok=1 / 0:*CRC*|"
opn "$A/lots.zip"; rd "$P"; g "$P"; r=${R//[!:]/}
t "more than 64 entries: none is tried again, all have the fault" "0 / / 0:*CRC*|64:*CRC*|"
is "... each of them" "${#GW[@]} $(( ${#r} >= 65 ))" "65 1"

kt_test_section "022: the tool says 0, and something is not as in the archive"
# (IN: where it was unpacked to)
f_() { REPLY=$(find "$TMP/o/$GNO" -name "$1" ! -path "$D/*" | tail -n 1); }
opn "$A/good.zip"; rd "$P"
AT=1 DO='f_ b; : > "$REPLY"'
g "$P" a b; is "a file of another size" "$R" "0 / a=1 / 1:it has another size than the archive says|"
DO='f_ x; echo longer > "$REPLY"'
g "$P" a d; is "... in a folder" "$R" "0 / a=1 d/ d/x=longer d/y=4 / 1:?1 of another size: x|"
DO='f_ b; mv "$REPLY" "$TMP/gone.$GNO"'
g "$P" a b; is "a file that is missing" "$R" "0 / a=1 / 1:the tool did not unpack it|"
DO='f_ y; mv "$REPLY" "$TMP/gone.$GNO"'
g "$P" d; is "... in a folder" "$R" "0 / d/ d/x=333 / 0:?1 missing: y|"
DO='f_ d; mv "$REPLY" "$TMP/gone.$GNO"'
g "$P" a d; is "a folder that is missing" "$R" "0 / a=1 / 1:3 missing: the folder itself, x, y|"
DO='f_ a; mv "$REPLY" "$TMP/gone.$GNO"; mkdir "$REPLY"'
g "$P" a b; is "something else in its place" "$R" "0 / b=22 / 0:the tool made something else of it|"
DO='TJOB_STATUS[0]=254'
g "$P" a; is "a status that was lost" "$R" "0 / / 0:the tool ended with status 254|"

AT=0
c Close; left "$O"; is "nothing is left" "$R" ''
fi
kt_test_log "022_GetFault.sh completed"
