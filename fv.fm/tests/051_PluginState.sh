#!/usr/bin/env bash
# 051_PluginState.sh - the panel's state for a plugin (stage P1a; plan
# docs/dev/fm/plugins/PLAN.md §3.2), headless through fm_run with the unit
# loaded in this shell (the driver: fm_steplib.sh; the state put in place by
# hand: fm_pluglib.sh, for no plugin exists yet):
#   * what needs a real folder takes the base folder: the prompt, the cwd file,
#     the settings, a typed command, `cd`, a relative copy target;
#   * Ctrl+U, leaving (`cd`, a list of places, fv.fm._leave), no reading behind
#     the user's back, what `..` and Ctrl+R do without an object, nothing of the
#     plugin's place in the history.
# The keys that work on files: 052_PluginNoGate.sh.

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fm_testlib.sh"
fm_init "$(basename "$0" .sh)" "$@"
source "$FM_TESTS_DIR/fm_steplib.sh"
source "$FM_TESTS_DIR/fm_pluglib.sh"
mk_fx
# (fv.fm._read: the reads noted, the panel's number each; REFUSE a folder, or
# `all`, is one that cannot be read)
REFUSE=''
eval "t_rd_$(declare -f fv.fm._read)"
fv.fm._read() {
    printf '%s' "$1" >> "$TMP/reads"
    if [[ $REFUSE == all || ( -n $REFUSE && $2 == "$REFUSE" ) ]]; then return 1; fi
    t_rd_fv.fm._read "$@"
}
# five_of N — REPLY = the five variables of panel N's state as dumped
NONE='||||'
is_plugin() { five "$1"; [[ $REPLY == "tst|obj${1#A}|x|Test: x|$P" ]]; }
is_files() { five "$1"; [[ $REPLY == "$NONE" ]]; }
# focused A0|A1 — REPLY = the focused row's name
focused() {
    local -n __pa=$1
    local -a r
    IFS=' ' read -r -a r <<< "${__pa[I_ROWS]}"
    REPLY=${r[__pa[I_FOC]]-}
}
# run0 STEP... — kfm with no folders: they come from the settings
run0() {
    STEPS=("$@" 'st end') SI=0 TQ=''
    rm -f -- "$TMP"/s.* "$TMP"/t.* "$ASKED" "$TMP/bad"
    fm_keys "$TMP/k.keys" f10
    fm_run HOME=/nonexistent "KFM_SETTINGS=$S" -- --fv-keys "$TMP/k.keys" --fv-size "$SIZE" > "$TMP/stdout"
    OUT='' BAD='' Q=''
    { IFS= read -r -d '' OUT < "$TMP/stdout" || :; } 2>/dev/null
    state end
}
# runc STEP... — kfm on L and R with a --cwd-file; CWF its text at the end
runc() {
    STEPS=("$@" 'st end') SI=0 TQ=''
    rm -f -- "$TMP"/s.* "$TMP"/t.* "$ASKED" "$TMP/bad" "$TMP/cwd.out"
    fm_keys "$TMP/k.keys" f10
    fm_run HOME=/nonexistent "KFM_SETTINGS=" -- --fv-keys "$TMP/k.keys" --fv-size "$SIZE" --cwd-file "$TMP/cwd.out" "$L" "$R" > "$TMP/stdout"
    OUT='' BAD='' Q=''
    { IFS= read -r -d '' OUT < "$TMP/stdout" || :; } 2>/dev/null
    state end
    CWF=''
    { IFS= read -r -d '' CWF < "$TMP/cwd.out" || :; } 2>/dev/null
}
# L is not the base folder P: what takes the panel's own path is told apart
L=$D2 R=$D2

kt_test_section "051: the title, the prompt, the cwd file, the settings"
fresh
runc 'run plug 0' 'snap 1' 'run dump x'
load 1
loadd x
ok 'the title on the screen, the window Title and the panel Dir' \
    '[[ ${ROW[0]} == *" Test: x "* && ${A0[I_TITLE]} == "Test: x" && ${A0[I_PDIR]} == /dev/null/tst && ${A0[I_DIR]} == /dev/null/tst ]]'
ok 'the prompt and the --cwd-file say the base folder' '[[ ${ROW[-2]} == *"/base\$"* && ${ROW[-2]} != */dev/null* && $CWF == "$P" ]]'
ok 'no plugin in the other panel' 'is_files A1 && [[ ${A1[I_TITLE]} == "$D2" && ${A1[I_PDIR]} == "$D2" ]]'
runc 'run plug 0 "$D2"' 'run dump x'
loadd x
ok "a title that is the folder's own text: the panel Dir follows all the same" '[[ ${A0[I_TITLE]} == "$D2" && ${A0[I_PDIR]} == /dev/null/tst ]]'
runc 'run plug 0' 'run __FV_FM_PT[0]="Test: y"; fv.fm._push 0' 'snap 1' 'run dump x'
load 1
loadd x
ok 'another title, the same Dir (from place to place in a plugin): drawn' '[[ ${ROW[0]} == *" Test: y "* && ${A0[I_TITLE]} == "Test: y" ]]'
fresh
run 'run plug 0' 'run fv.fm._place 0; printf %s "$REPLY" > "$TMP/place"'
a=$(< "$S") b=$(< "$TMP/place")
ok 'the settings say the base folder; _place says NAME:PLACE' \
    '[[ $a == *$'"'"'\nleft.folder='"'"'"$P"$'"'"'\n'"'"'* && $a != */dev/null* && $b == tst:x ]]'
run0 'st 1'
state 1
ok '... and the next start shows it' '[[ ${ST[0]} == "$P" && ${ST[1]} == "$D2" ]]'
fresh
printf '%s\n' left.places=a right.places=b "left.folder=$P" "right.folder=$D2" active=left > "$S"
before=$(< "$S")
run 'run plug 0'
a=$(< "$S")
ok 'a settings file that says the base folders, the letters and the side stays byte for byte' '[[ $a == "$before" ]]'
fresh
printf '%s\n' left.places=a right.places=b "left.folder=$D2" "right.folder=$P" active=left > "$S"
before=$(< "$S")
run 'run plug 1'
a=$(< "$S")
ok '... the plugin in the right panel' '[[ $a == "$before" ]]'
fresh
run 'run plug 0' 'run REPLY=keep; __FV_FM_PK=; fv.fm._clShow; printf "%s|" "$REPLY" > "$TMP/reply"; fv.fm._prompt 0 80; printf "%s|" "$REPLY" >> "$TMP/reply"'
a=$(< "$TMP/reply")
ok "_clShow and _prompt keep the caller's REPLY" '[[ $a == "keep|keep|" ]]'

kt_test_section "051: a typed command, cd"
run 'run plug 0' "type pwd > $TMP/pwd.out" "$ENTER" 'type exit 3' "$ENTER" 'snap 1' 'run dump x'
a=$(< "$TMP/pwd.out")
load 1
loadd x
ok 'a typed command runs in the base folder; the panel stays a plugin' '[[ $a == "$P" && -z $Q ]] && is_plugin A0'
ok "its status shows in the plugin's panel" '[[ $TXT == *"Exit status 3"* ]]'
MSG0=1
run 'run plug 0 "Test: x" "$P/gone"' 'type true' "$ENTER" 'run dump x'
MSG0=''
loadd x
ok 'the base folder is gone: the box names it, the panel stays a plugin' '[[ $Q == "msg Cannot read folder $P/gone: "* && ${A0[I_PL]} == tst && ${A0[I_D]} == /dev/null/tst ]]'
mkdir -p -- "$TMP/alt/zq_dir"
# cdto TITLE TEXT WANT — `TEXT` typed in the plugin's panel: the folder WANT
cdto() {
    local want=$3
    run 'run plug 0' "type $2" "$ENTER" 'run dump x'
    loadd x
    ok "$1" '[[ ${A0[I_D]} == "$want" && -z $Q ]] && is_files A0'
}
cdto 'cd sub: from the base folder' 'cd zq_dir' "$P/zq_dir"
cdto 'cd ..: from the base folder' 'cd ..' "$FX"
PRE="CDPATH=:$TMP/alt"
cdto 'cd with an empty entry of CDPATH: from the base folder' 'cd zq_dir' "$P/zq_dir"
PRE=''
run 'run plug 0' "type cd $FX" "$ENTER" 'type cd -' "$ENTER"
ok 'cd - after leaving: the base folder' '[[ ${ST[0]} == "$P" && -z $Q ]]'

kt_test_section "051: the target of F5 typed in a plugin's panel"
(
    __FV_FM_PL=(tst '') __FV_FM_BASE=("$P" '') __FV_FM_D=(/dev/null/tst '')
    __fvmc_to='' __fvmc_as=''
    for t in ../zq_new zq_dir ./zq_new; do
        rc=0
        fv.fm._cpTo 0 "$t" 1 || rc=$?
        printf '%s:%s:%s:%s;' "$t" "$rc" "$__fvmc_to" "$__fvmc_as"
    done
) > "$TMP/cpto"
a=$(< "$TMP/cpto")
kt_test_start '../x, sub, ./new are joined to the base folder'
if [[ $a == "../zq_new:0:$FX:zq_new;zq_dir:0:$P/zq_dir:;./zq_new:0:$P:zq_new;" ]]; then kt_test_pass ok; else kt_test_fail "$a"; fi

kt_test_section "051: Ctrl+U"
fresh
L=$P
run 'run plug 0' 'run fv.fm._focus 0 zq_notes' 'run dump a' 'key kbCtrlU' 'run dump b' 'key kbCtrlU' 'run dump c'
loadd a
w0=("${A0[@]}")
loadd b
# (all of the panel but OLD and what "places" knows; the letter goes with it)
same() { local -n __x=$1 __y=$2; local i; for i in $I_PL $I_PO $I_PD $I_PT $I_BASE $I_D $I_DIR $I_PDIR $I_TITLE $I_FOC $I_ROWS; do [[ ${__x[i]} == "${__y[i]}" ]] || return 1; done; }
ok 'once: all of the state is in the other panel' 'same A1 w0 && is_files A0 && [[ ${A0[I_D]} == "$D2" && ${w0[I_PL]} == tst ]]'
loadd c
ok 'twice: back' 'same A0 w0 && is_files A1'
fresh
run 'run plug 0' 'key kbCtrlU'
a=$(< "$S")
ok 'Ctrl+U, the end: the base folder and the letters of the lists' \
    '[[ $a == *$'"'"'\nleft.folder='"'"'"$D2"$'"'"'\nleft.places=b\n'"'"'* && $a == *$'"'"'\nright.folder='"'"'"$P"$'"'"'\nright.places=a\n'"'"'* ]]'
run0 'st 1'
state 1
ok '... and the start after it' '[[ ${ST[0]} == "$D2" && ${ST[1]} == "$P" ]]'
L=$D2

kt_test_section "051: a place gone to from a plugin's panel"
run 'run plug 0' 'run fv.fm._goPlace 0 "$P" zq_notes' 'run dump x'
loadd x
focused A0
a=$REPLY
ok "to the base folder's own path: a move, the focus on the entry" '[[ ${A0[I_D]} == "$P" && $a == zq_notes && ${A0[I_TITLE]} == "$P" && ${A0[I_PDIR]} == "$P" ]] && is_files A0'
run 'run plug 0' 'run fv.fm._goPlace 0 "$FX"' 'run dump x'
loadd x
ok 'to another folder' '[[ ${A0[I_D]} == "$FX" ]] && is_files A0'
MSG0=1
run 'run plug 0' 'run fv.fm._goPlace 0 "$TMP/nowhere" || printf %s "$REPLY" > "$TMP/why"' 'run dump x'
MSG0=''
loadd x
a=$(< "$TMP/why")
ok 'to one that is gone: the panel stays a plugin' '[[ $a == gone && ${A0[I_D]} == /dev/null/tst && $Q == "msg Cannot read folder "* ]] && is_plugin A0'

kt_test_section "051: fv.fm._leave"
fresh
run 'run plug 0' 'key kbIns' 'run fv.fm._leave 0 zq_run.sh' 'run dump x'
loadd x
focused A0
a=$REPLY
ok 'the base folder, the focus on the entry, no marks, the way is a jump' \
    '[[ ${A0[I_D]} == "$P" && $a == zq_run.sh && -z ${A0[I_MARKS]} && ${A0[I_RC]} == "jump||tst:x|zq_dir|a" && -z $Q ]] && is_files A0'
# (UPW: the panel came to the base folder by `up`, and something is done)
UPW=('run fv.fm._go 0 "$P/zq_dir"' 'run fv.fm._go 0 "$P"' 'run dump w' 'run plug 0' 'run __FV_FM_RCD[0]=1')
run "${UPW[@]}" 'run fv.fm._leave 0' 'run dump x'
loadd w
a=${A0[I_RC]}
loadd x
ok '... also when the panel came there by `up`, and something was done' '[[ $a == "up|"* && ${A0[I_RC]} == "jump||"* && ${A0[I_D]} == "$P" ]]'
run 'run plug 0 "Test: x" "$P/zq_dir/gone"' 'run fv.fm._leave 0' 'run dump x'
loadd x
ok 'the base folder is gone: its nearest parent' '[[ ${A0[I_D]} == "$P/zq_dir" && -z $Q ]] && is_files A0'
run 'run plug 0 "Test: x" "$P/zq_dir"' 'run REFUSE=$P/zq_dir; fv.fm._leave 0; REFUSE=' 'run dump x'
loadd x
focused A0
a=$REPLY
ok '... the focus on the folder we came from' '[[ ${A0[I_D]} == "$P" && $a == zq_dir && ${A0[I_OLD]} == "$P/zq_dir" ]] && is_files A0'
MSG0=1
run 'run plug 0' 'run REFUSE=all; r=0; fv.fm._leave 0 || r=$?; printf %s "$r" > "$TMP/rc"; REFUSE=' 'run dump x'
MSG0=''
loadd x
a=$(< "$TMP/rc")
ok 'no folder can be read: the box, rc 1, the panel as it was' '[[ $a == 1 && $Q == "msg Cannot read folder "* && ${A0[I_D]} == /dev/null/tst ]] && is_plugin A0'
run 'run : > "$TMP/reads"; r=0; fv.fm._leave 1 || r=$?; printf %s "$r" > "$TMP/rc"'
a=$(< "$TMP/rc") b=$(< "$TMP/reads")
ok 'a panel that shows files: nothing' '[[ $a == 0 && -z $b && ${ST[1]} == "$D2" ]]'

kt_test_section "051: \`..\` and Ctrl+R without an object (the plugin's members: 055)"
# (MSG0: a box would be in Q)
MSG0=1
for k in kbBack kbCtrlPgUp kbEnter; do
    run 'run plug 0' 'run fv.fm._focus 0 ..' "key $k" 'run dump b'
    loadd b
    ok "$k on \`..\`: out to the base folder, no box" '[[ -z $Q && ${A0[I_D]} == "$P" ]] && is_files A0'
done
for k in kbCtrlPgDn kbCtrlR; do
    run 'run plug 0' 'run fv.fm._focus 0 ..' 'run dump a' 'run : > "$TMP/reads"' "key $k" 'snap 1' 'run dump b'
    r=$(< "$TMP/reads") a=1
    cmp -s "$TMP/d.a" "$TMP/d.b" || a=0
    load 1
    loadd b
    w=''
    if [[ $k == kbCtrlR ]]; then w='msg Cannot read tst:x: no reason given|'; fi
    ok "$k on \`..\`: the panel stays as it is" '[[ $a == 1 && -z $r && $Q == "$w" && $TXT != *"[■]"* ]] && is_plugin A0'
done
MSG0=''

kt_test_section "051: work in the other panel"
run 'run plug 0' 'run fv.fm._focus 0 zq_notes' 'key kbIns' 'run dump a' 'run : > "$TMP/reads"' 'key kbTab' 'type true' "$ENTER" \
    'key kbF7' 'type zq_made' "$ENTER" 'wait x' 'run fv.fm._focus 1 zq_made' 'key kbF8' 'key kbChar y' 'wait x' 'run dump b'
r=$(< "$TMP/reads")
loadd a
w0=("${A0[@]}")
loadd b
ok "a command, F7, F8: the plugin's panel keeps rows, focus, marks, and is not read" \
    '[[ $r == *1* && -z ${r//1/} && ! -e $D2/zq_made && ${A0[I_MARKS]} == zq_notes && ${A0[I_D]} == /dev/null/tst ]] && same A0 w0'

kt_test_section "051: a plugin's place in the history"
fresh
run 'run plug 0' 'key kbIns' 'type true' "$ENTER" 'run peek 1'
loadp 1
a=$PA
places a
b=$PL
ok "a mark, a command, the end: the plugin's place, never the folder's stand-in" '[[ $a == "tst:x:zq_dir|" && $b == *"tst:x:zq_dir|"* && $b != */dev/null* ]]'
fresh
# (a move before, so that a place is held for the first row)
run 'run fv.fm._go 0 "$P"' 'run plug 0' 'key kbIns' "type cd $FX" "$ENTER" 'run peek 1' 'run rows 0 0' 'run dump x'
loadp 1
a=$PA
loadr 0
b=$ROWS_
loadd x
places a
ok '... after cd it is held for the first row, with its title; the way is a jump' \
    '[[ $a == *tst:x:* && $b == *": tst:x>Test: x>zq_dir;"* && ${A0[I_RC]} == "jump||tst:x|zq_dir|a" && $b == *fx/other* && ${A0[I_D]} == "$FX" ]]'
run "${UPW[@]}" 'type cd zq_dir' "$ENTER" 'run dump x'
loadd w
a=${A0[I_RC]}
loadd x
ok '... the way is a jump, nothing done, also after `up`' '[[ $a == "up|"* && ${A0[I_RC]} == "jump||"* && ${A0[I_D]} == "$P/zq_dir" ]]'

kt_test_section "051: two sessions in one shell"
ten='printf "%s." "${__FV_FM_PL[@]}" "${__FV_FM_PO[@]}" "${__FV_FM_PD[@]}" "${__FV_FM_PT[@]}" "${__FV_FM_BASE[@]}" > "$TMP/after"'
AFTER=$ten
run 'key kbDown'
a=$(< "$TMP/after")
ok 'a session without a plugin: the five variables empty at its end' '[[ $a == .......... ]]'
AFTER="$ten"'
STEPS=("run dump two") SI=0
t_o_fv.fm.main --fv-headless --fv-keys "$TMP/k.keys" --fv-size 80x24 "$L" "$R" || printf "rc %s" "$?" >&2'
run 'run plug 0' 'run plug 1'
a=$(< "$TMP/after")
loadd two
ok 'after one with plugins in both: empty, and nothing of it in the next' \
    '[[ $a == .......... && ${A0[I_D]} == "$D2" && ${A0[I_TITLE]} == "$D2" && ${A1[I_D]} == "$D2" ]] && is_files A0 && is_files A1'
AFTER=''
