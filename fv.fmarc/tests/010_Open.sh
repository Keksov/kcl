#!/usr/bin/env bash
# 010_Open.sh - what opens an archive, and what does not (docs/dev/fm/archives/PLAN.md
# §4.2, the table): Enter by the ending of the name, Ctrl+PgDn by the content, on every
# sort of entry. Nothing is ever run by it. Keys: fma_steplib.sh.
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fma_testlib.sh"
fma_init "$(basename "$0" .sh)" "$@"
source "$FM_SUITE_DIR/fma_steplib.sh"
L=$TMP/z
arcs "$L" <<'ARCS'
zinit; ze docs/b d=1; ze a.txt d=2; zend > a.zip
cp a.zip CAPS.ZIP; cp a.zip x.docx; cp a.zip '100%41 $(touch hit).zip'; cp a.zip $'l\nf.zip' 2>/dev/null
{ printf '#!/bin/sh\necho ran >> "$FAKE_LOG"\nexit\n'; cat a.zip; } > self.zip; cp self.zip selfx
printf '#!/bin/sh\necho ran >> "$FAKE_LOG"\n' > script.zip; cp script.zip prog
chmod +x self.zip selfx script.zip prog
echo text > no.zip; echo text > t.txt; echo text > $'n\no.zip' 2>/dev/null
mkdir dir.zip; echo 1 > dir.zip/in
mkfifo f.zip 2>/dev/null
ARCS
LN=0
if lns a.zip "$L/link.zip" && lns a.zip "$L/plain" && lns dir.zip "$L/ldir.zip"; then LN=1; fi
if ! lns nothing "$L/gone.zip"; then rm -f "$L/gone.zip"; fi
if ! lns f.zip "$L/lfifo.zip" || [[ ! -p $L/f.zip ]]; then rm -f "$L/lfifo.zip"; fi

kt_test_section "010: the start"
UN='run printf "%s" "${__KK_UNITS[fv.fmarc]+arc}${__KK_UNITS[tarchive]+tarchive}"'
go "$UN > \"\$TMP/n.0\"" 'run pan 0' "$UN > \"\$TMP/n.1\"" 'run fv.fm._focus 0 a.zip' "$ENTER" "$W" "$UN > \"\$TMP/n.2\"" 'run pan 1' "$UPK" "$W" 'run pan 2'
on 0
k "a folder with archives in it is shown: neither unit is loaded" '[[ -z $(<"$TMP/n.0")$(<"$TMP/n.1") && $NAMES == *"|a.zip|"* ]]'
on 1
k "Enter on a.zip: its content" '[[ $NAMES == "..|docs|a.txt|" && $TIT == @/z/a.zip && $DIR_ == @/z && -z $Q$EX && $(<"$TMP/n.2") == arctarchive ]] && arc_at z/a.zip//'
on 2
k "Backspace: the folder, the focus on it" 'file_at z a.zip'

# tryk KEY NAME... - each NAME gets KEY in one run, then the way back
steps=()
tryk() {
    local key=$1 n i=0
    shift
    steps=()
    for n; do foc "$n"; steps+=("$STEP" "$key" "$W" "run pan $i" "run fv.fm._leave 0; fv.fm._go 0 \"\$L\""); i=$(( i + 1 )); done
    go "${steps[@]}"
}
# (without 7-Zip: some of its versions do not read self.zip under that name, only as selfx)
NO7='export KCL_7Z=/nowhere/7z; '
for lazy in '' 1; do
    if [[ -n $lazy ]]; then kt_test_section "010: Enter, in a listing without details"; PRE=$NO7'__FV_FM_LAZ=1'; else kt_test_section "010: Enter"; PRE=$NO7; fi
    NM=(CAPS.ZIP self.zip x.docx selfx script.zip prog no.zip t.txt dir.zip '100%41 $(touch hit).zip')
    tryk "$ENTER" "${NM[@]}"
    qq=$Q ee=$EX
    k "the boxes, in their order: one for each that is none" '[[ $Q == "msg Cannot open arc:@/z/script.zip: not an archive that is known here|msg Cannot open arc:@/z/no.zip: not an archive that is known here|" ]]'
    k "run: the two without such an ending, no other" '[[ $EX == "./selfx|./prog|" && -z $LOG ]]'
    on 0; k "in capitals" 'arc_at z/CAPS.ZIP//'
    on 1; k "one with an x bit: opened, not run" 'arc_at z/self.zip//'
    on 2; k "a .docx: nothing" 'file_at z x.docx'
    on 4; k "a script called .zip: the box, not run" 'file_at z script.zip'
    r=$HIST; on 1; k "... nothing in the history of commands" '[[ $r == 1 && $HIST == 0 ]]'
    on 8; k "a folder called .zip: a folder" 'file_at z/dir.zip'
    on 9; k "a name with a % and a command in it" "arc_at 'z/100%2541 \$(touch hit).zip//' && [[ \$TIT == '@/z/100%41 \$(touch hit).zip' ]]"
done
PRE=''
if (( LN )); then
    NM=(link.zip plain ldir.zip)
    tryk "$ENTER" "${NM[@]}"
    on 0; k "a link to an archive: by its own name" 'arc_at z/link.zip// && [[ $TIT == @/z/link.zip && $DIR_ == @/z ]]'
    on 1; k "... whose name says nothing: nothing" 'file_at z plain'
    on 2; k "a link to a folder: the folder" 'file_at z/ldir.zip'
    k "no box, nothing run" '[[ -z $Q$EX ]]'
else skip "links" "none can be made here"; fi
if [[ -L $L/gone.zip ]]; then
    tryk "$ENTER" gone.zip; on 0; k "a link to nothing: its own box" 'file_at z gone.zip && [[ $Q == "msg Cannot open gone.zip: the link points to nothing|" ]]'
else skip "a link to nothing" "none can be made here"; fi
if [[ -p $L/f.zip ]]; then
    NM=(f.zip); if [[ -L $L/lfifo.zip ]]; then NM+=(lfifo.zip); fi
    tryk "$ENTER" "${NM[@]}"; on 0; k "a fifo, a link to one: nothing" 'file_at z f.zip && [[ -z $Q$EX ]]'
    tryk "$DN" "${NM[@]}"; k "... Ctrl+PgDn too" '[[ -z $Q$EX ]]'
else skip "a fifo" "none can be made here"; fi
if [[ -f $L/$'l\nf.zip' ]]; then
    tryk "$ENTER" $'l\nf.zip' $'n\no.zip'
    on 0; k "a name with a line feed: opened, the place is one line" "arc_at 'z/l%0Af.zip//'"
    on 1; k "... the box of one that is none has one line" 'file_at z && [[ $Q == "msg Cannot open arc:@/z/n?o.zip: not an archive that is known here|" ]]'
else skip "a name with a line feed" "none can be made here"; fi

kt_test_section "010: Ctrl+PgDn"
NM=(a.zip x.docx selfx t.txt prog dir.zip ..)
tryk "$DN" "${NM[@]}"
on 1; k "a .docx, by its content" 'arc_at z/x.docx//'
on 2; k "a program with a zip behind it" 'arc_at z/selfx//'
on 0; k "an archive" 'arc_at z/a.zip//'
on 3; k "a text, a program: a box; nothing is run" 'file_at z t.txt && [[ -z $EX && $Q == "msg Cannot open arc:@/z/t.txt: not an archive that is known here|msg Cannot open arc:@/z/prog: not an archive that is known here|" ]]'
on 5; k "a folder" 'file_at z/dir.zip'
on 6; k "\`..\`: nothing" 'file_at z ..'
if (( LN )); then tryk "$DN" plain; on 0; k "a link to one" 'arc_at z/plain//'; fi

kt_test_section "010: the unit cannot be loaded"
PRE='__FV_FM_PLU[arc]=$TMP/none.sh'
tryk "$ENTER" a.zip; on 0; k "a box; the panel stays" 'file_at z a.zip && [[ -z $EX && $Q == "msg Cannot load the plugin arc (@/none.sh)|" ]]'
PRE=''
is "nothing of a name was run" "$(find "$TMP" -name hit)" ''
kt_test_log "010_Open.sh completed"
