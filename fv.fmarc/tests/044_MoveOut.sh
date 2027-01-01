#!/usr/bin/env bash
# 044_MoveOut.sh - F6 out of a real archive into a folder, by keys: what is whole there is gone from the archive, and nothing else.
# What kfm does with each entry: fv.fm/tests/085_PluginMoveOut.sh, 086_PluginMoveOutFault.sh; an archive that says no: 045_MoveOutFault.sh; what `Get`
# holds back: 046_MoveOutMore.sh.
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fma_testlib.sh"
fma_init "$(basename "$0" .sh)" "$@"
source "$FM_SUITE_DIR/fma_getlib.sh"
source "$FM_SUITE_DIR/fma_steplib.sh"
obj
source "$FM_SUITE_DIR/fma_chglib.sh"
source "$FM_SUITE_DIR/fma_mvlib.sh"
M3=('run fv.fm._focus 0 "\$(echo x)"' 'key kbIns' 'run fv.fm._focus 0 docs' 'key kbIns' 'run fv.fm._focus 0 %41x' 'key kbIns')

mka zip tar.gz
for K in "${KINDS[@]}"; do
fx_ "$K"
kt_test_section "044: $K"
INTO=''
go_ "${M3[@]}" "${F6_[@]}" 'run pan 0'
on 0; r="$PLG $NAMES $MARKS"; on 0 1
kc "three: there, and gone from here" '[[ $FILES == "\$(echo x)=3 %41x=2 docs/ docs/in=5 docs/sub/ docs/sub/deep=6 " && $HAS == "a b=1 keep=4 " && -z $ERR$Q && "$r|$NAMES" == "arc ..|a b|keep| 0|..|docs|\$(echo x)|%41x|" ]]'
INTO='mkdir -p docs/sub; echo mine > docs/sub/deep; echo mine > "%41x"'
go_ "${M3[@]}" "${F6_[@]}" 'key kbChar s' "$W"
kc "something is there already, Skip all: that, and the folder it is in, stay here" \
    '[[ $FILES == "\$(echo x)=3 %41x=mine docs/ docs/in=5 docs/sub/ docs/sub/deep=mine " && $HAS == "%41x=2 a b=1 docs/ docs/in=5 docs/sub/ docs/sub/deep=6 keep=4 " && -z $ERR$Q ]]'
done

kt_test_log "044_MoveOut.sh completed"
