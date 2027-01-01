#!/usr/bin/env bash
# 043_MoveInFault.sh - F6 from a folder into a real archive: a source, or the archive, that changes meanwhile. The rest: 042_MoveIn.sh,
# 047_MoveInMore.sh.
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fma_testlib.sh"
fma_init "$(basename "$0" .sh)" "$@"
source "$FM_SUITE_DIR/fma_getlib.sh"
source "$FM_SUITE_DIR/fma_steplib.sh"
obj
source "$FM_SUITE_DIR/fma_chglib.sh"
source "$FM_SUITE_DIR/fma_mvlib.sh"

if one_; then
fx_
NL_=$'\nmore'
kt_test_section "043: changed meanwhile"
AFT_='echo more >> sub/y; touch new' BEF_=''
gp "${MARK[@]}" "${F6_[@]}" "$ESC" "$W"
kc "larger by then; a new file beside them is no fault" '[[ $HAS == *"docs/sub/y=yy "* && $FILES == "new= sub/ sub/y=yy"$'\''\n'\''"more " && $ERR == "Moved 3 sub="*"|;" ]]'
AFT_='' BEF_='echo more >> sub/y'
gp "${MARK[@]}" "${F6_[@]}"
kc "before the tool came to it: the archive is the old one, and nothing goes" '[[ $SAME == 1 && $Q == "msg Cannot move to "*"docs/sub/y: another size|" && $FILES == "${SRC/yy/yy$NL_}" && $MARKS != 0 ]]'
BEF_='' AFT_='printf x >> "$FMA_L/x.'$K'"'
gp "${MARK[@]}" "${F6_[@]}"
kc "the archive is another one by then" '[[ $SAME == 0 && $HAS != *docs/a=* && $Q == "msg Cannot move to "*" the archive has changed"*"|" && $FILES == "$SRC" && -z $ERR ]]'
fi
kt_test_log "043_MoveInFault.sh completed"
