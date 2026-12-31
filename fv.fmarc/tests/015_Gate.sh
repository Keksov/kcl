#!/usr/bin/env bash
# 015_Gate.sh - what cannot be done in an archive yet is refused before anything runs: each
# action once on entries that are named like files of the folder over the archive; and
# the open archive cannot be removed or moved from the other panel. The table of the
# actions: fv.fm/tests/057_Gate.sh. Keys: fma_steplib.sh.
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fma_testlib.sh"
fma_init "$(basename "$0" .sh)" "$@"
source "$FM_SUITE_DIR/fma_steplib.sh"
L=$TMP/z/sub R=$TMP/z
arcs "$L" <<'ARCS'
zinit; ze docs/b d=1; ze b.txt d=22; ze run.sh d=333; ze m.zip d=4; zend > m.zip
mkdir docs; echo B > docs/b; echo text > b.txt; echo other > ../o.txt
printf '#!/bin/sh\necho ran >> "$FAKE_LOG"\n' > run.sh; chmod +x run.sh; cp run.sh ../prog
ARCS
export PAGER=$TMP/z/prog VISUAL=$TMP/z/prog
F() { printf -v REPLY 'run fv.fm._focus %q %q' "${2-0}" "$1"; }
F m.zip; ONE=$REPLY; F docs; DOCS=$REPLY; F b.txt; TXT_=$REPLY; F run.sh; RUN_=$REPLY; F o.txt 1; OT=$REPLY; F sub 1; SUB=$REPLY
# gt STEP... - go with the folder over the archive's in the right panel; SAME 1: the tree is as it was
gt() {
    local t_a t_b
    R=$TMP/z
    fmt_manifest "$TMP/z" t_a
    go "$@"
    fmt_manifest "$TMP/z" t_b
    SAME=0
    if [[ $t_a == "$t_b" && $t_a == *sub/docs/b* ]]; then SAME=1; fi
}
NOT='archives can only be looked at so far|'

kt_test_section "015: each action once"
# (what follows a key would say yes to its box; without a box `y` is a command, noted in EX)
steps=("$ONE" "$ENTER" "$W") WANT='' RAN=''
while read -r key what; do
    for x in "$TXT_" "$DOCS"; do
        steps+=("$x" "key $key" 'type y' "$ENTER" "$W")
        WANT+="msg Cannot $what arc: $NOT" RAN+='y|'
    done
done <<'KEYS'
kbF4 edit in
kbShiftF4 make a file in
kbF7 make a folder in
kbF8 delete in
kbF5 copy from
kbF6 move from
kbShiftF6 rename in
KEYS
gt "${steps[@]}" 'run pan 0'
on 0; k "a box each, on a file and on a folder" '[[ $Q == "$WANT" && $EX == "$RAN" ]] && arc_at z/sub/m.zip// docs'
k "the files of the folder are as they were" '[[ $SAME == 1 && -z $LOG ]]'
EXECS=1
gt "$ONE" "$ENTER" "$W" "$TXT_" 'key kbF3' 'key kbF4' "$RUN_" "$ENTER" "$DN" 'key kbF3' "$ONE" "$ENTER" "$DN" 'run pan 0' "$TXT_" 'key kbChar  ' "$DOCS" 'key kbChar  ' 'run pan 1'
IN_='msg Cannot enter m.zip: an archive in an archive cannot be opened yet|'
k "F3, F4 start nothing, Enter runs nothing" '[[ $Q == "msg Cannot view in arc: ${NOT}msg Cannot edit in arc: ${NOT}msg Cannot view in arc: $NOT$IN_$IN_" && $SAME == 1 && -z $EX$LOG ]]'
on 0; k "an archive in it is a file" 'arc_at z/sub/m.zip// m.zip'
on 1; k "Space marks" '[[ $MARKS == 2 ]]'

kt_test_section "015: from the other panel"
OTH=("$ONE" "$ENTER" "$W" 'key kbTab')
EXECS=''
gt "${OTH[@]}" "$OT" 'key kbF5' "type arc:$L/m.zip//docs" "$ENTER" "$W" "$OT" 'key kbF6' "type arc:$L/m.zip//docs" "$ENTER" "$W" 'run pan 0'
on 0; k "F5 and F6 into it: a box each" '[[ $Q == "msg Cannot "*": kfm cannot copy or move into a plugin yet;"*"|msg Cannot "*": kfm cannot copy or move into a plugin yet;"*"|" && $SAME == 1 && -z $EX$LOG ]]'
# rf NAME WHY - F8, F6, Shift+F6 on the focused NAME of the right panel: a box each, no question
# (where one asked, `x` would be its new name; so it is a command, noted in EX)
RF=('key kbF8' 'type y' "$ENTER" "$W" 'key kbF6' 'type x' "$ENTER" "$W" 'cmd cmFmRename' 'type x' "$ENTER" "$W" 'run pan 0')
rf() {
    WANT="msg Cannot delete $1: $2|msg Cannot move $1: $2|msg Cannot rename $1: $2|"
    on 0; k "F8, F6, Shift+F6 on $1: refused" '[[ $Q == "$WANT" && $SAME == 1 && $EX == "y|x|x|" ]] && arc_at z/sub/m.zip//'
}
gt "${OTH[@]}" "$SUB" "${RF[@]}"
rf sub 'it holds a file that a panel has open'
gt "${OTH[@]}" "run fv.fm._go 1 \"\$L\" m.zip" "${RF[@]}"
rf m.zip 'a panel has this file open'
gt "$ONE" "$ENTER" "$W" "$UPK" "$W" 'key kbTab' "$SUB" 'key kbF8' 'snap 1' "$ESC"
load 1; k "left again: F8 asks as ever" '[[ -z $Q && $TXT == *"Delete sub?"* && $SAME == 1 ]]'

kt_test_section "015: no tool for it"
printf '7z\274\257\047\034\000\004' > "$L/x.7z"
F x.7z
PRE='export KCL_7Z=/nowhere/7z'
gt "$REPLY" "$ENTER" "$W" 'run pan 0'
PRE=''
on 0; k "a 7z without 7-Zip: the reason in a box" '[[ $Q == "msg Cannot open arc:@/z/sub/x.7z: "*7-Zip*"|" ]] && file_at z/sub x.7z'
kt_test_log "015_Gate.sh completed"
