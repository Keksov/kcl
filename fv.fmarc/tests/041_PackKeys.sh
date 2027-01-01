#!/usr/bin/env bash
# 041_PackKeys.sh - Alt+F5 with the real plugin, by keys: a new archive in the other panel, one in this, which is then opened; the
# question with its No and its Yes; an archive that a panel stands on; from an archive. What is in it: 039_Pack.sh.
# The box and the offers: fv.fm/tests/082_Pack.sh. Keys: fma_steplib.sh.
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fma_testlib.sh"
fma_init "$(basename "$0" .sh)" "$@"
source "$FM_SUITE_DIR/fma_steplib.sh"
obj
c Can pack ''
if [[ $R != 0* ]]; then skip "all of it" "$R"; else
E=${R#0 } E=${E%% *}
L=$TMP/z R=$TMP/two
mkdir -p "$L/sub" "$R"
echo 1 > "$L/a"; echo 2 > "$L/sub/b"; echo 3 > "$L/c"
eval "t_ask_$(declare -f fv.fm._ask)"
fv.fm._ask() { printf '%s|' "$2" >> "$TMP/asks"; t_ask_fv.fm._ask "$@"; }
A5='key kbAltF5' TO="run fv.fm._focus 0 a" MARK=('run fv.fm._focus 0 sub' 'key kbIns' 'run fv.fm._focus 0 a' 'key kbIns' 'run fv.fm._focus 0 c')
# gp STEP... - go; ASK the questions, BES what the two folders hold
gp() { : > "$TMP/asks"; go "$@"; ASK=$(<"$TMP/asks") BES=$(cd "$TMP" && ls -A z two | LC_ALL=C grep -vx z.txt | LC_ALL=C tr '\n' ' '); }
kc() { k "$1" "{ $2; } && [[ -z \$EX ]] || { BOX=\"asked [\$ASK] there [\$BES]\"; false; }"; }

kt_test_section "041: Alt+F5 ($E)"
gp "${MARK[@]}" "$A5" "$ENTER" "$W" 'run pan 0' 'key kbTab' "run fv.fm._focus 1 z$E" "$ENTER" "$W" 'run pan 1'
on 0; r="$FOC_ $MARKS"; on 0 1; r+="|$NAMES"; on 1 1
kc "two into the other panel's folder: the marks go, it is shown there, and opens" '[[ $r == "c 0|"*"|z$E|"* && $PLG == arc && $NAMES == "..|sub|a|" && -z $Q$ASK && $BES == "two: sub z$E  z: a c sub " ]]'
was=$(cksum < "$R/z$E")
gp "$TO" "$A5" "type n$E" "$ENTER" "$W" 'run pan 0' "$TO" "$A5" "type $R/z$E" "$ENTER" "$W" "$ENTER" "$W" "$A5" "type $R/z$E" "$ENTER" "$W" "$ESC" "$W"
on 0; k2=$(cksum < "$R/z$E")
kc "one into this folder; a file is there: No and Esc change nothing" '[[ $FOC_ == a && $NAMES == *"|n$E|"* && $ASK == "z$E is there already. Replace it?|z$E is there already. Replace it?|" && $k2 == "$was" && $BES == "two: sub z$E  z: a c n$E sub " ]]'
gp "$TO" "$A5" "type $R/z$E" "$ENTER" "$W" 'key kbChar y' "$W" 'key kbTab' "run fv.fm._focus 1 z$E" "$ENTER" "$W" 'run pan 1' "$A5" "$W" 'key kbTab' "$A5" "type $R/z$E" "$ENTER" "$W" 'run pan 2'
on 1 1; r=$NAMES; on 2 1
kc "Yes: replaced. From an archive, and over one that is open: why not" '[[ $r == "..|a|" && $NAMES == "$r" && $Q == "msg Cannot pack from arc: copy it to a folder first (F5)|msg Cannot pack to @/two/z$E: a panel has this file open|" && $ASK == "z$E is there already. Replace it?|" ]]'
fi
kt_test_log "041_PackKeys.sh completed"
