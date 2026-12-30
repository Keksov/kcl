#!/usr/bin/env bash
# 047_PlaceMarks.sh - what counts as something done in a place (stage H2; the
# thinning and the rows: 046), headless through fm_run (the driver:
# fm_steplib.sh): each trigger is seen in the file of places while the session
# runs, and by a command from within itself; a cancelled box is nothing.

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fm_testlib.sh"
fm_init "$(basename "$0" .sh)" "$@"
source "$FM_TESTS_DIR/fm_steplib.sh"
places_tree
A3=('key kbDown' 'key kbDown' 'key kbDown')   # (the focus on a.txt)
# done_ TITLE WANT_A WANT_B STEP... — the STEPs on fresh files, then both files
done_() {
    local title=$1 wa=$2 wb=$3
    shift 3
    fresh
    run "$@" 'run peek d'
    loadp d
    ok "$title" "[[ \$PA == $(printf %q "$wa") && \$PB == $(printf %q "$wb") ]]"
}

kt_test_section "047: marks"
done_ 'Ins on a row' 'one:a.txt|' none "${A3[@]}" 'key kbIns'
done_ 'two marks: recorded at the first only' 'one:a.txt|' none "${A3[@]}" 'key kbIns' 'key kbIns'
done_ 'a mark taken away counts' 'one:a.txt|' none "${A3[@]}" 'run fv.fm._markAt 0 3 1' 'key kbIns'
done_ 'Ins on `..`: nothing' none none 'key kbIns'
done_ 'Space' 'one:a.txt|' none "${A3[@]}" 'key kbChar  '
done_ 'a right click' 'one:|' none 'at b.txt' 'down right' 'up'
done_ '`+` with its mask' 'one:|' none 'key kbChar +' 'key kbEnter'
done_ '`+` cancelled: nothing' none none 'key kbChar +' 'key kbEsc'
done_ '`-` with nothing marked: nothing' none none 'key kbChar -' 'key kbEnter'
done_ '`*`' 'one:|' none 'key kbChar *'
done_ 'the right panel: its own list' none 'two:sub|' 'key kbTab' 'key kbDown' 'key kbIns'
done_ 'a folder that could not be listed: nothing' none none 'run __FV_FM_INC[0]=2' "${A3[@]}" 'key kbIns'

kt_test_section "047: nothing done"
done_ 'a lone cd to the same place, Ctrl+R, a sort: nothing' none none 'type cd .' 'key kbEnter' 'key kbCtrlR' 'run fv.fm._set 0 sort ext'
# (the box's count prints its total when kfm runs in a subshell, as here: not looked at)
fresh
run 'key kbCtrlL' 'key kbEsc' 'run peek d'
loadp d
OUT=''
ok 'Ctrl+L and its box closed: nothing' '[[ $PA == none && $PB == none ]]'

kt_test_section "047: a command, F3, F4"
# from TITLE ENTRY STEP... — the STEPs run a program that copies the left
# list's file to PO: the record was written before the program ran
export PF=$S.places.a PO=$TMP/pg.out
from() {
    local title=$1 want=$2
    shift 2
    fresh
    rm -f -- "$PO"
    run "$@" 'run peek d'
    loadp d
    GOT=none
    if [[ -f $PO ]]; then GOT=$(< "$PO"); fi
    ok "$title" "[[ \$GOT == *$(printf %q "$want")* && \$PA == *\\|* && \$PB == none ]]"
}
T_=$'\t\t'
from 'a typed command reads the record from within' "$A$T_" 'type cp "$PF" "$PO"' 'key kbEnter'
mkdir -p -- "$TMP/x"
cp -- "$TMP/pg.sh" "$TMP/x/run.sh"
L=$TMP/x
from './NAME by Enter' "$TMP/x${T_}run.sh" 'key kbDown' 'key kbEnter'
L=$A
export PAGER=$TMP/pg.sh VISUAL=$TMP/pg.sh
from 'F3' "$A${T_}a.txt" "${A3[@]}" 'key kbF3'
from 'F4' "$A${T_}a.txt" "${A3[@]}" 'key kbF4'
from 'Shift+F4, a name given' "$A$T_" 'key kbShiftF4' 'type new.txt' 'key kbEnter'
done_ 'Shift+F4 cancelled: nothing' none none 'key kbShiftF4' 'key kbEsc'
unset PAGER VISUAL PF PO

kt_test_section "047: F7 and F8"
# (a tree of its own for what changes files)
job_tree() {
    rm -rf -- "$TMP/c1" "$TMP/c2" "$TMP/c3"
    fmt_tree "$TMP/c1" f:one.txt=1 f:two.txt=2 >/dev/null
    mkdir -p -- "$TMP/c2" "$TMP/c3"
}
L=$TMP/c1 R=$TMP/c2
job_tree
done_ 'F7, a folder made' 'c1:|' none 'key kbF7' 'type made' 'key kbEnter'
ok '... it is there' '[[ -d $TMP/c1/made ]]'
done_ 'F7 cancelled: nothing' none none 'key kbF7' 'key kbEsc'
done_ 'F7 that cannot make it: nothing' none none 'key kbF7' 'type made' 'key kbEnter' 'key kbEnter'
job_tree
done_ 'F8, answered yes' 'c1:one.txt|' none 'key kbDown' 'key kbF8' 'key kbChar y' 'wait x'
ok '... the file is gone' '[[ ! -e $TMP/c1/one.txt ]]'
job_tree
done_ 'F8 cancelled: nothing' none none 'key kbDown' 'key kbF8' 'key kbEsc'

kt_test_section "047: F5, F6, Shift+F6"
job_tree
done_ 'F5 into the folder the other panel shows: both' 'c1:one.txt|' 'c2:|' 'key kbDown' 'key kbF5' 'key kbEnter' 'wait x'
ok '... copied' '[[ -f $TMP/c2/one.txt && -f $TMP/c1/one.txt ]]'
job_tree
done_ 'F5 into another folder: this panel only' 'c1:one.txt|' none 'key kbDown' 'key kbF5' "type $TMP/c3" 'key kbEnter' 'wait x'
ok '... copied' '[[ -f $TMP/c3/one.txt ]]'
job_tree
done_ 'F5 cancelled: nothing' none none 'key kbDown' 'key kbF5' 'key kbEsc'
done_ 'F6 into the folder the other panel shows: both' 'c1:one.txt|' 'c2:|' 'key kbDown' 'key kbF6' 'key kbEnter' 'wait x'
job_tree
done_ 'F6 cancelled: nothing' none none 'key kbDown' 'key kbF6' 'key kbEsc'
done_ 'Shift+F6, a new name: this panel only' 'c1:one.txt|' none 'key kbDown' 'key kbShiftF6' "type renamed" 'key kbEnter' 'wait x'
ok '... renamed' '[[ -f $TMP/c1/renamed && ! -e $TMP/c1/one.txt ]]'
job_tree
done_ 'Shift+F6 cancelled: nothing' none none 'key kbDown' 'key kbShiftF6' 'key kbEsc'

kt_test_log "047_PlaceMarks.sh completed"
