#!/usr/bin/env bash
# 024_View.sh - F3 on a file in an archive, by keys: what the viewer gets and in which folder
# it runs, when there is a box instead, Esc in the job's box; the panel stays as it is and
# nothing is left of the copy. What is unpacked: 020-023; what kfm does with a plugin's answer:
# fv.fm/tests/072_PluginView.sh. Keys: fma_steplib.sh.
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fma_testlib.sh"
fma_init "$(basename "$0" .sh)" "$@"
source "$FM_SUITE_DIR/fma_steplib.sh"
source "$FM_TESTS_DIR/fm_joblib.sh"
L=$TMP/z
arcs "$L" <<'ARCS'
zinit; ze docs/b d=in-docs; ze a.txt d=text; ze -x d=dash; ze bad d=12345 crc=7; ze s fl=1 d=1234567890123; zend > m.zip
{ th a.txt 0 '' tar-text; th ln 2 a.txt; th hard 1 a.txt; tend; } > t.tar
echo real > a.txt
ARCS
# (the viewer: the folder it runs in, its words, the text)
cat > "$TMP/vw" <<'VW'
#!/usr/bin/env bash
f=${1##*/}; d=${1%/*}
case ${d##*/} in .kfm-vw-*) d=own ;; esac
printf '%s:%s:%s:%s:%s|' "${PWD##*/}" "$#" "$d" "$f" "$(<"$1")" >> "$VWLOG"
exit "${VWRC:-0}"
VW
chmod +x "$TMP/vw"
export PAGER=$TMP/vw VWLOG=$TMP/vwlog
EXECS=1
cat > "$TMP/hold" <<'EOT'
#!/usr/bin/env bash
echo "$BASHPID" >> "$T_PIDS"
while [[ ! -e $1 ]] && (( SECONDS < 25 )); do sleep 0.05; done
exec "${@:2}"
EOT
# (HELD: the tool that unpacks waits for FLAG, 25 s at most)
HELD='' PRE='__FV_FM_PLL=60000000'
eval "t_j_$(declare -f tjob.add)"
tjob.add() {
    local -a a=()
    a=("$@")
    if [[ -n $HELD && $1 == -o ]]; then a=("${@:1:3}" bash "$TMP/hold" "$FLAG" "${@:4}"); fi
    t_j_tjob.add "${a[@]}"
}
UP_='run if (( SECONDS < LIM )) && [[ ! -s $TMP/boxes || ${__FV_FM_JB[dlg]-} == "" ]]; then SI=$(( SI - 1 )) RESULT=evNothing; return 0; fi'
V='key kbF3'
ZIP=('run fv.fm._focus 0 m.zip' "$ENTER" "$W") TAR=('run fv.fm._focus 0 t.tar' "$ENTER" "$W")
F() { printf -v REPLY 'run fv.fm._focus 0 %q' "$1"; }
# gv STEP... - go; SAW what the viewer has written
gv() {
    : > "$VWLOG"; rm -f -- "$FLAG" "$TMP/boxes" "$T_PIDS" "$TMP"/jb.*
    LIM=$(( SECONDS + 40 ))
    go "$@" 'run jb x'
    SAW=$(<"$VWLOG") JB_=''
    { IFS= read -r -d '' JB_ < "$TMP/jb.x" || :; } 2>/dev/null
    SAW=${SAW//$'\r'/}
}
same() { local x; on 0; x=$PLC_$FOC_$NAMES$TIT$MARKS$DIR_; on 1; [[ $x == "$PLC_$FOC_$NAMES$TIT$MARKS$DIR_" && $JB_ == "$CLEAN" ]]; }

obj
if ! tarchive.can zip extract; then skip "zips" "$RESULT"; else
kt_test_section "024: a file"
F a.txt; A_=$REPLY; F -x; X_=$REPLY; F docs; D_=$REPLY; F b; B_=$REPLY
gv "${ZIP[@]}" "$A_" 'key kbIns' "$A_" 'run pan 0' "$V" "$W" 'run pan 1' "$X_" "$V" "$W" "$D_" "$V" "$W" "$B_" "$V" "$W" 'run pan 2'
k "a text: the copy, in the folder that holds the archive; mark and focus stay" 'same && [[ $SAW == "z:1:own:a.txt:text|"* && $MARKS == 1 && $FOC_ == a.txt && -z $Q ]]'
k "a name like an option; a folder is entered, and a file in it" '[[ $SAW == "z:1:own:a.txt:text|z:1:own:-x:dash|z:1:own:b:in-docs|" ]] && on 2 && arc_at z/m.zip//docs b'
if ! ktool.gnu tar; then skip "a tar" "no GNU tar"; else
F hard; H_=$REPLY; F ln; N_=$REPLY
gv "${TAR[@]}" "$A_" "$V" "$W" "$H_" "$V" "$W" "$N_" "$V" "$W"
k "a tar: a file, a hard link; a link is not followed, the box says where it leads" '[[ $SAW == "z:1:own:a.txt:tar-text|z:1:own:hard:tar-text|" && $Q == "msg Cannot view ln: it is a link to a.txt|" ]]'
fi
gv 'run export VWRC=3' "${ZIP[@]}" "$A_" "$V" "$W" 'snap v'
load v; k "the viewer has failed: its status" '[[ $SAW == "z:1:own:a.txt:text|" && $TXT == *"Exit status 3"* && -z $Q ]]'

kt_test_section "024: a box and no viewer"
F bad; A1=$REPLY; F s; S_=$REPLY
gv "${ZIP[@]}" "$A1" 'run pan 0' "$V" "$W" 'run pan 1' "$S_" "$V" "$W"
k "a wrong check sum, an encrypted one" 'same && [[ -z $SAW && $Q == "msg Cannot view bad: "*CRC*"|msg Cannot view s: encrypted|" ]]'
gv "${ZIP[@]}" "$A_" 'run pan 0' 'run cp "$TMP/z/t.tar" "$TMP/z/m.zip"' "$V" "$W" 'run pan 1'
k "the archive has changed" 'same && [[ -z $SAW && $Q == "msg Cannot view a.txt: the archive has changed: Ctrl+R|" ]]'
arcs "$L" <<< 'zinit; ze a.txt d=text; zend > m.zip'
gv "${ZIP[@]}" "$A_" 'run pan 0' 'run HELD=1 __FV_FM_PLL=300000' "$V" "$UP_" 'snap box' "$ESC" "$W" 'run pan 1' 'run HELD= __FV_FM_PLL=60000000' "$V" "$W"
nbox; load box; k "Esc in the box of the job: no word, and the panel is as it was; F3 again shows it" 'same && [[ $REPLY == 1 && $TXT == *"Unpacking m.zip"* && $SAW == "z:1:own:a.txt:text|" && -z $Q ]]'
fi
kt_test_log "024_View.sh completed"
