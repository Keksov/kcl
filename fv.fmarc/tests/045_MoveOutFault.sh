#!/usr/bin/env bash
# 045_MoveOutFault.sh - F6 out of a real archive that has changed meanwhile, or that says no: the files are there, they are in the archive
# still, and a box says so. The rest: 044_MoveOut.sh.
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fma_testlib.sh"
fma_init "$(basename "$0" .sh)" "$@"
source "$FM_SUITE_DIR/fma_getlib.sh"
source "$FM_SUITE_DIR/fma_steplib.sh"
obj
source "$FM_SUITE_DIR/fma_chglib.sh"
source "$FM_SUITE_DIR/fma_mvlib.sh"
STILL='msg The files are copied. They are still in the archive: '
M3=('run fv.fm._focus 0 "\$(echo x)"' 'key kbIns' 'run fv.fm._focus 0 docs' 'key kbIns' 'run fv.fm._focus 0 %41x' 'key kbIns')

if one_; then
fx_
kt_test_section "045: changed meanwhile"
go_ 'run eval "t_r_$(declare -f fv.fm._unRm)"; fv.fm._unRm() { t_r_fv.fm._unRm; printf x >> "$X"; }' "${M3[@]}" "${F6_[@]}"
kc "the archive is another one behind the unpacking: nothing goes from it" \
    '[[ $FILES == *"docs/sub/deep=6 " && $Q == "${STILL}the archive has changed: Ctrl+R|" && -z $ERR && $(cksum < "$X") == "$({ cat "$X.0"; printf x; } | cksum)" ]]'
fi
if ! tarchive.can tar add; then skip "a hard link" "$RESULT"; else
arcs "$A" <<<'{ th first 0 "" 1; th second 1 first; tend; } > x.tar'
fx_ tar
go_ 'run fv.fm._focus 0 first' "${F6_[@]}"
kc "a hard link that stays needs it: the reason of the plugin" '[[ $SAME == 1 && $FILES == "first=1 " && $Q == "${STILL}"*"second is a hard link to first, which has its data|" && -z $ERR ]]'
go_ 'run fv.fm._focus 0 second' "${F6_[@]}"
kc "the link itself" '[[ $HAS == "first=1 " && $FILES == "second=1 " && -z $Q$ERR ]]'
fi
kt_test_log "045_MoveOutFault.sh completed"
