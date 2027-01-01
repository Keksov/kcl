#!/usr/bin/env bash
# 038_PutKeys.sh - F5 into an archive and Shift+F6 in one, by keys: the line of the box, the question with its No, Esc and Yes, the
# panels, the focus and the marks after it. What is in the archive afterwards: 036_Put.sh,
# 037_PutFault.sh. Keys: fma_steplib.sh.
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fma_testlib.sh"
fma_init "$(basename "$0" .sh)" "$@"
source "$FM_SUITE_DIR/fma_steplib.sh"
obj
# (a zip, else a tar)
K=zip
if ! tarchive.can zip add; then skip "a zip" "$RESULT"; K=tar; fi
if [[ $K == tar ]] && ! tarchive.can tar add; then skip "a tar" "$RESULT"; else
L=$TMP/z R=$TMP/two Z=$TMP/z/t.$K
arcs "$L" <<'ARCS'
if [[ $K == zip ]]; then zinit; ze docs/a d=1; ze docs/sub/x d=22; ze b d=333; zend > ../before
else { th docs/a 0 '' 1; th docs/sub/x 0 '' 22; th b 0 '' 333; tend; } > ../before; fi
{ th b 0 '' 333; tend; } > ../tar
ARCS
mkdir -p "$R/sub"
echo new > "$R/a"; echo n > "$R/\$(touch ran)"; echo xx > "$R/sub/x"; echo y > "$R/sub/y"
eval "t_ask_$(declare -f fv.fm._ask)"
fv.fm._ask() { printf '%s|' "$2" >> "$TMP/asks"; t_ask_fv.fm._ask "$@"; }
# gp STEP... - go in the folder docs of the archive, the other panel, with the files, active; SAME 1: the archive is the old one to
# the byte; BES what is beside it; ASK the questions
gp() {
    cp "$TMP/before" "$Z"; cp "$TMP/tar" "$L/u.tar"; : > "$TMP/asks"
    go "run fv.fm._focus 0 t.$K" "$ENTER" "$W" 'run fv.fm._focus 0 docs' "$ENTER" "$W" "$@"
    SAME=0 ASK=$(<"$TMP/asks") BES=$(ls -A "$L")
    if cmp -s "$Z" "$TMP/before"; then SAME=1; fi
}
kc() { k "$1" "{ $2; } && [[ \$BES == t.$K$'\n'u.tar && -z \$EX ]] || { BOX=\"same [\$SAME] asked [\$ASK] beside [\$BES]\"; false; }"; }
MARK=('key kbTab' 'run fv.fm._focus 1 a' 'key kbIns' 'run fv.fm._focus 1 sub' 'key kbIns' 'run fv.fm._focus 1 "\$(touch ran)"' 'key kbIns')
A2='2 files are in the archive already: a, sub/x. Replace them?|'

kt_test_section "038: F5 into it"
gp "${MARK[@]}" 'key kbF5' 'snap b' "$ENTER" "$W" "$ENTER" "$W" 'run pan 0'
load b; on 0 1; kc "No: nothing is changed, the marks stay" '[[ $TXT == *"/t.$K/docs "* && $SAME == 1 && $ASK == "$A2" && -z $Q && $MARKS == 3 ]]'
gp 'run fv.fm._focus 0 sub' "${MARK[@]}" 'key kbF5' "$ENTER" "$W" 'key kbChar y' "$W" 'run pan 0' 'key kbTab' "$ENTER" "$W" 'run pan 1'
on 0; r="$NAMES>$FOC_"; on 0 1; r+=" $MARKS"; on 1; r+=" $NAMES"
kc "Yes: both panels are read again, the marks go, the focus stays" '[[ $SAME == 0 && $ASK == "$A2" && -z $Q && $r == "..|sub|\$(touch ran)|a|>sub 0 ..|x|y|" ]]'
gp "${MARK[@]}" 'key kbF5' "$ENTER" "$W" "$ESC" "$W" 'run pan 0'
on 0 1; kc "Esc in the question" '[[ $SAME == 1 && -z $Q && $MARKS == 3 ]]'

kt_test_section "038: Shift+F6"
if [[ $K == tar ]]; then skip "a zip" "no 7-Zip"; else
gp 'run fv.fm._focus 0 a' 'cmd cmFmRename' 'type $(touch x) %' "$ENTER" "$W" 'run pan 0' 'cmd cmFmRename' 'type sub' "$ENTER" "$W" 'run pan 1'
on 0; r="$NAMES>$FOC_"; on 1; r+=" $NAMES"
kc "a new name has the focus; one that is there: a reason" '[[ $r == "..|sub|\$(touch x) %|>\$(touch x) % ..|sub|\$(touch x) %|" && $Q == "msg Cannot rename to sub: sub is there already|" && -z $ASK ]]'
fi
if ! tarchive.can tar list; then skip "a tar" "$RESULT"; else
gp 'run fv.fm._go 0 "$L" u.tar' "$ENTER" "$W" 'run fv.fm._focus 0 b' 'cmd cmFmRename' "$W"
kc "a tar: why not, and no box" '[[ $SAME == 1 && $Q == "msg Cannot rename in arc: a tar cannot have an entry renamed: copy it out and in again|" ]]'
fi
fi
kt_test_log "038_PutKeys.sh completed"
