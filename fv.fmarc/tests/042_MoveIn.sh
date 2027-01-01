#!/usr/bin/env bash
# 042_MoveIn.sh - F6 from a folder into a real archive: the sources are in it, whole, and then gone; one that is written to while it is
# packed, and keeps its size, stays and is told. What kfm does with each answer: fv.fm/tests/083_PluginMoveIn.sh; the rest: 043_MoveInFault.sh, 047_MoveInMore.sh.
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fma_testlib.sh"
fma_init "$(basename "$0" .sh)" "$@"
source "$FM_SUITE_DIR/fma_getlib.sh"
source "$FM_SUITE_DIR/fma_steplib.sh"
obj
source "$FM_SUITE_DIR/fma_chglib.sh"
source "$FM_SUITE_DIR/fma_mvlib.sh"

mka zip tar.gz
for K in "${KINDS[@]}"; do
fx_ "$K"
kt_test_section "042: $K"
gp "${MARK[@]}" "${F6_[@]}" 'run pan 0'
on 0; r="$PLG $TIT $NAMES"; on 0 1
kc "they are in it, and gone from the folder" \
    '[[ $HAS == "${OLD}docs/\$(touch ran)=n docs/a=new docs/in=5 docs/sub/ docs/sub/deep=6 docs/sub/empty/ docs/sub/it'\''s %41=z docs/sub/x=xx docs/sub/y=yy keep=4 " && -z $FILES$ERR$Q && $MARKS == 0 && $r == "arc @/a/x.$K/docs ..|sub|\$(touch ran)|a|in|" ]]'
AFT_='echo XX > sub/x; echo NEW > a'
gp "${MARK[@]}" "${F6_[@]}" "$ESC" "$W"
kc "written to right behind the tool, the size is the same: these stay, and are told" \
    '[[ $HAS == *"docs/a=new "*"docs/sub/x=xx "* && $FILES == "a=NEW sub/ sub/x=XX " && $ERR == "Moved 3 sub=${NOW}a part of the source is left: it changed or came during the move, or could not be deleted|a=${NOW}source kept: it changed during the move, or could not be deleted|;" ]]'
AFT_=''
done
kt_test_log "042_MoveIn.sh completed"
