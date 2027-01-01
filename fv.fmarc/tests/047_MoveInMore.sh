#!/usr/bin/env bash
# 047_MoveInMore.sh - F6 from a folder into a real archive: a file with several names; sources in the archive's own folder, and the folder
# that holds it. The rest: 042_MoveIn.sh, 043_MoveInFault.sh.
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fma_testlib.sh"
fma_init "$(basename "$0" .sh)" "$@"
source "$FM_SUITE_DIR/fma_getlib.sh"
source "$FM_SUITE_DIR/fma_steplib.sh"
obj
source "$FM_SUITE_DIR/fma_chglib.sh"
source "$FM_SUITE_DIR/fma_mvlib.sh"

if one_; then
fx_
kt_test_section "047: several names"
gp 'run ln "$TMP/two/sub/x" "$TMP/two/sub/x2"; ln "$TMP/two/sub/x" "$TMP/two/third"; fv.fm._reread 1' 'key kbTab' 'run fv.fm._focus 1 sub' "${F6_[@]}"
kc "a file with three names, two of them go" '[[ $HAS == *"docs/sub/x=xx docs/sub/x2=xx "* && $FILES == "\$(touch ran)=n a=new third=xx " && -z $Q$ERR ]]'

kt_test_section "047: beside the archive"
echo s > "$A/src"; BES=$(ls -A "$A"); BES=${BES/$'src\n'}
gp 'run fv.fm._go 1 "$A" src' 'key kbTab' "${F6_[@]}"
kc "a file in the archive's own folder" '[[ $HAS == *"docs/src=s "* && -z $ERR$Q && ! -e $A/src ]]'
BES=$(ls -A "$A")
gp 'run fv.fm._go 1 "$TMP" a' 'key kbTab' "${F6_[@]}"
kc "the folder that holds it" '[[ $SAME == 1 && $Q == "msg Cannot move a: it holds a file that a panel has open|" && -z $ERR ]]'
fi
kt_test_log "047_MoveInMore.sh completed"
