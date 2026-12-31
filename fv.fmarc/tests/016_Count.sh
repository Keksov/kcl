#!/usr/bin/env bash
# 016_Count.sh - Space on a folder and Ctrl+L in an archive, by keys: the size in the
# column and in the sum, the box. The numbers: 007_Count.sh; what kfm does with an
# answer: fv.fm/tests/071_PluginCount.sh. Keys: fma_steplib.sh.
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fma_testlib.sh"
fma_init "$(basename "$0" .sh)" "$@"
source "$FM_SUITE_DIR/fma_steplib.sh"
L=$TMP/z
arcs "$L" <<'ARCS'
printf -v big '%1500s' ''
zinit; ze docs/deep/x d="$big"; ze docs/b d=22; ze a.txt d=333; ze ln os=3 mode=120777 d=docs; zend > m.zip
zinit; ze ok d=1; ze ../up d=1; ze docs/a d=22; ze docs/../x d=1; zend > p.zip
zinit; ze other d=1; zend > ../two.zip
mkdir -p docs/sub; echo real > docs/f; echo real > a.txt
ARCS
F() { printf -v REPLY 'run fv.fm._focus 0 %q' "$1"; }
F docs; DOCS=$REPLY; F a.txt; TXT_=$REPLY
ONE=('run fv.fm._focus 0 m.zip' "$ENTER" "$W") PART=('run fv.fm._focus 0 p.zip' "$ENTER" "$W")
SP='key kbChar  ' CL='key kbCtrlL'
for f in fv.fm._count fv.fm.jobNew; do
    eval "t_$(declare -f "$f")"
    eval "$f() { printf '%s|' $f >> \"\$TMP/started\"; t_$f \"\$@\"; }"
done
# (STARTED: kfm's own count, and jobs)
gc() { rm -f -- "$TMP/started" "$TMP"/z.*; go "$@"; STARTED=''; { IFS= read -r -d '' STARTED < "$TMP/started" || :; } 2>/dev/null; }
SZ='run zs' ; zs() { printf '%s/%s:%s ' "${__FMFV_0_dsz[*]}" "${__FV_FM_MCN[0]}" "${__FV_FM_MSZ[0]}" >> "$TMP/z.s"; }

kt_test_section "016: Space on a folder"
gc "${ONE[@]}" "$DOCS" "$SP" "$SZ" 'snap a' "$TXT_" "$SP" "$SZ" "$RR" "$W" "$SZ" "$DOCS" "$ENTER" "$W" 'run fv.fm._focus 0 deep' "$SP" "$SZ"
load a; r=$(<"$TMP/z.s")
k "the size in the column and in the sum, then without the size after Ctrl+R" '[[ $r == "1502/1:1502 1502/2:1505 /2:3 1500/1:1500 " && $TXT == *docs*1502* && $TXT == *"1,502 bytes in 1 file"* && -z $Q ]]'
k "one listing, and one after Ctrl+R; kfm's own count never" '[[ $STARTED == "fv.fm.jobNew|fv.fm.jobNew|" ]]'
gc "${PART[@]}" "$DOCS" "$SP" "$SZ"
r=$(<"$TMP/z.s"); k "an entry left out of the panel: a part" '[[ $r == "2+/1:2 " && -z $Q ]]'

kt_test_section "016: Ctrl+L"
gc "${ONE[@]}" "$DOCS" "$CL" 'run fv.fm._focus 0 ..' "$CL" "$DOCS" "$ENTER" "$W" "$CL"
q1=${Q%%|*} q=${Q#*|} q2=${Q#*|}; q2=${q2%%|*} q3=${q#*|}
k "a folder: its name; the real one of that name is not counted" '[[ $q1 == "msg docs"*"Files:   2"*"Folders: 2"*"Size: "*"1,502"* && $q1 != *@(disk|Free|"not counted")* && $STARTED == "fv.fm.jobNew|" ]]'
k "at \`..\`: the whole archive, by the panel's title" '[[ $q2 == "msg "*"z/m.zip<L>"*"Files:   3"*"Folders: 2"*"Others:  1"*"1,505"* ]]'
k "... in a folder of it: that one" '[[ $q3 == "msg "*"z/m.zip/docs<L>"*"Files:   2"*"Folders: 1"*"1,502"*"|" ]]'
gc "${PART[@]}" "$CL" "$DOCS" "$ENTER" "$W" "$CL"
k "a part: the box says so" '[[ $Q == "msg "*"A part could not be read: it is not counted.|msg "*"A part could not be read: it is not counted.|" ]]'
gc "${ONE[@]}" "$DOCS" "$ENTER" "$W" 'run fv.fm._focus 0 deep' 'run cat "$TMP/two.zip" > "$L/m.zip"' "$SP" "$RR" "$W" "$SP" "$SP" "$SZ" "$CL"
r=$(<"$TMP/z.s")
k "the archive has changed: Ctrl+R could not read it, the panel stays; a box" '[[ $Q == "msg Cannot read arc:@/z/m.zip//docs: this folder is not in the archive|msg Cannot count in arc: the archive has changed: Ctrl+R|msg Cannot count in arc: the archive has changed: Ctrl+R|" && $r == "1500/1:1500 " ]]'
kt_test_log "016_Count.sh completed"
