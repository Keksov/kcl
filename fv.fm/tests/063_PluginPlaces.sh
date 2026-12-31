#!/usr/bin/env bash
# 063_PluginPlaces.sh - a plugin's place in the history of places (stage P2c;
# plan docs/dev/fm/plugins/PLAN.md §6): what is recorded, by which way, with
# which label (the plugin's title); the rows, the file, the window, Ctrl+D. The
# plugin is the tests' own (fm_tstplug.sh). Its own lists: 064_PluginLists.sh.

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fm_testlib.sh"
fm_init "$(basename "$0" .sh)" "$@"
source "$FM_TESTS_DIR/fm_steplib.sh"
source "$FM_TESTS_DIR/fm_pluglib.sh"
source "$FM_TESTS_DIR/fm_tstlib.sh"

ZQ='run fv.fm._focus 0 zq_dir' NOTES='run fv.fm._focus 0 zq_notes' RUNSH='run fv.fm._focus 0 zq_run.sh'
# bytes a|b — FB = the records of that file, a line each as it is written
# there (value, label, entry), TAB as `^`, without $TMP/
bytes() {
    local l
    local -a r=()
    FB=''
    [[ -f $S.places.$1 ]] || return 0
    mapfile -t r < "$S.places.$1"
    for l in "${r[@]}"; do
        if [[ -z $l || $l == '#'* ]]; then continue; fi
        l=${l//"$TMP"\//}
        FB+="${l//$'\t'/^}|"
    done
}
# peekb NAME — a step's: the bytes of a's file as they are now
peekb() { bytes a; printf '%s' "$FB" > "$TMP/c.$1"; }
# (REFUSE: no folder can be read)
eval "t_r_$(declare -f fv.fm._load)"
fv.fm._load() { if [[ -n ${REFUSE-} ]]; then return 1; fi; t_r_fv.fm._load "$@"; }
REFUSE=''

kt_test_section "063: what is recorded, by the keys"
fresh
runp 'run po 0 tst x' 'run peek 0' "$ZQ" "$ENTER" 'run peek 1' "$ZQ" "$ENTER" 'run peek 2' "$BS_K" 'run peek 3' \
    "$BS_K" 'run peek 4' "$BS_K" 'run peek 5'
for i in 0 1 2 3 4 5; do loadp $i; p[i]=$PA; done
ok 'down, not done: not kept (twice)' '[[ ${p[0]} == "fx/other:|" && ${p[1]} == "${p[0]}" && ${p[2]} == "${p[0]}" ]]'
ok 'came down, left up: kept; came up, left up: not' '[[ ${p[3]} == "fx/other:|tst:x/zq_dir/zq_dir:|" && ${p[4]} == "${p[3]}" ]]'
ok 'left by a jump (`..` at the top): kept, with its entry' '[[ ${p[5]} == "${p[3]}tst:x:zq_dir|" ]]'
fresh
runp 'run po 0 tst x/zq_dir' "$BS_K" 'run peek 1' "$ZQ" "$ENTER" 'run peek 2'
loadp 1
a=$PA
loadp 2
ok 'came by a jump, left up: kept; came up, left down: not' '[[ $a == "fx/other:|tst:x/zq_dir:|" && $PA == "$a" ]]'
fresh
runp 'run po 0 tst x' "$ZQ" "$ENTER" "$NOTES" 'key kbIns' 'run peek m; peekb m' "$ZQ" "$ENTER" 'run peek n'
loadp m
a=$PA
rd b "$TMP/c.m"
loadp n
ok 'a mark: in the file at once, with the title' '[[ $a == "fx/other:|tst:x/zq_dir:zq_notes|" && $b == *"|tst:x/zq_dir^Tst x/zq_dir^zq_notes|" ]]'
ok '... and kept when it is left downwards' '[[ $PA == "${a}tst:x/zq_dir:zq_dir|" ]]'
fresh
runp 'run po 0 tst x' "$ZQ" "$ENTER" "$ZQ" "$ENTER" "type cd $D2" "$ENTER" 'run peek 1'
loadp 1
ok 'down, down, then cd out: of the places of the plugin the last one only' '[[ $PA == "fx/other:|tst:x/zq_dir/zq_dir:|" ]]'

kt_test_section "063: the way is the caller's word, not the texts'"
fresh
# (Enter goes to a shorter place, Up to a longer one)
runp 'run po 0 tst x/a/b' 'run T_ENTER_RC=0 T_ENTER=x' "$ZQ" "$ENTER" 'run peek e; dump e' \
    'run T_UP_RC=0 T_UP=x/long/er' "$BS_K" 'run peek u; dump u' 'run T_UP=x/long/er/more' "$BS_K" 'run peek v; dump v'
unset T_ENTER_RC T_ENTER T_UP_RC T_UP
loadp e; a=$PA
loadd e; wa=${A0[I_RC]}
loadp u; b=$PA
loadd u; wb=${A0[I_RC]}
loadp v; c=$PA
loadd v; wc=${A0[I_RC]}
ok "Enter is down, whatever the texts say" '[[ $a == "fx/other:|" && $wa == "down||tst:x/a/b|"* ]]'
ok "Up is up: left upwards after down it is kept, after up it is not" \
    '[[ $b == "fx/other:|tst:x:|" && $wb == "up||tst:x|"* && $c == "$b" && $wc == "up||tst:x/long/er|"* ]]'
fresh
runp 'run po 0 tst x' 'type cd tst:x' "$ENTER" 'type cd tst:x/zq_dir' "$ENTER" 'run peek 1; dump 1'
loadp 1
loadd 1
ok 'a typed place opened anew (Has no): a jump, the place left is kept' '[[ $PA == "fx/other:|tst:x:|" && ${A0[I_RC]} == "jump||tst:x|"* && $CALLS == *"Has"*"Open"*" x/zq_dir|"* ]]'
fresh
runp 'run po 0 tst x' 'run T_HAS_RC=0; fv.fm._goPlace 0 tst:x/zq_dir' 'run peek 1; dump 1'
unset T_HAS_RC
loadp 1
loadd 1
ok '... served by the same object (Has): a jump too' '[[ $PA == "fx/other:|tst:x:|" && ${A0[I_RC]} == "jump||tst:x|"* ]]'

kt_test_section "063: into a plugin and out of it, the title as the label"
fresh
runp 'run po 0 tst x' "$RUNSH" "$BS_K" 'run rows 0 0; peekb 0; dump x'
loadr 0; a=$ROWS_
rd b "$TMP/c.0"
loadd x
ok '`..` at the top: recorded with title and entry' \
    '[[ $a == "0/1: tst:x>Tst x>zq_run.sh;" && $b == "fx/other^^|tst:x^Tst x^zq_run.sh|" && ${A0[I_D]} == "$D2" ]] && is_files A0'
fresh
runp 'run po 0 tst x' "$RUNSH" 'run __FV_FM_BASE[0]=$P/zq_dir/gone' "$BS_K" 'run rows 0 0; peekb 0; dump x'
loadr 0; a=$ROWS_
rd b "$TMP/c.0"
loadd x
ok '... the base folder gone, its parent shown: the same' \
    '[[ $a == "0/2: tst:x>Tst x>zq_run.sh; fx/other>fx/other>;" && $b == *"|tst:x^Tst x^zq_run.sh|" && ${A0[I_D]} == "$P/zq_dir" && ${A0[I_RC]} == "jump||tst:x|zq_run.sh|a" ]]'
fresh
runp 'run po 0 tst x' "$RUNSH" 'run REFUSE=1; MSG0=1; fv.fm._leave 0 || :; REFUSE= MSG0=; peek 0; rows 0 0'
loadp 0
loadr 0
ok '... no folder can be read: nothing recorded' '[[ $PA == "fx/other:|" && $ROWS_ == "0/1: fx/other>fx/other>;" ]]'
fresh
runp 'run po 0 tst x' "$RUNSH" "type cd $FX" "$ENTER" 'run rows 0 0; peekb 0'
loadr 0
rd b "$TMP/c.0"
ok 'out by cd' '[[ $ROWS_ == "0/2: tst:x>Tst x>zq_run.sh; "* && $b == *"|tst:x^Tst x^zq_run.sh|" ]]'
fresh
marks bk b "$FX"
runp 'run po 0 tst x' "$RUNSH" "$CD" 'key kbChar b' 'run rows 0 0; peekb 0; dump x'
loadr 0
rd b "$TMP/c.0"
loadd x
ok 'out by a bookmark' '[[ $ROWS_ == "0/2: tst:x>Tst x>zq_run.sh; "* && $b == *"|tst:x^Tst x^zq_run.sh|" && ${A0[I_D]} == "$FX" ]]'
rm -f -- "$BM"
fresh
runp 'run po 0 tst x' "$NOTES" 'run po 0 tst y' 'run rows 0 0; peekb 0'
loadr 0
rd b "$TMP/c.0"
ok 'one plugin in place of another: the title of the one left' '[[ $ROWS_ == "0/2: tst:x>Tst x>zq_notes; "* && $b == *"|tst:x^Tst x^zq_notes|" ]]'
fresh
runp 'run po 0 tst x' "$ZQ" "$ENTER" 'run rows 0 0'
loadr 0
ok 'inside one object: the title of the place left' '[[ $ROWS_ == "0/2: tst:x>Tst x>zq_dir; "* ]]'

kt_test_section "063: Alt+Down leads back"
fresh
runp 'run po 0 tst x' "$NOTES" "$BS_K" "$AD" 'snap 1' "$ENTER" 'run dump a' "$AD" "$ENTER" 'run dump b'
brows 1
loadd a; focused A0; f=$REPLY
a=${A0[I_D]}
loadd b
ok 'the first row is the title; Enter: the plugin, the focus on the entry; again: the folder' \
    '[[ $ROWS_ == "Tst x|"* && $a == /dev/null/tst && $f == zq_notes && ${A0[I_D]} == "$D2" && -z $Q && $CALLS == "Open1 x|Read1 x|Title1 x|Up1 x|Close1|Open2 x|Read2 x|Title2 x|Close2|" ]]'
fresh
runp 'run po 0 tst x' "$ZQ" "$ENTER" 'run T_HAS_RC=0' "$AD" "$ENTER" 'run dump a'
unset T_HAS_RC
loadd a
ok 'in one object: Has, no second Open' '[[ ${A0[I_PD]} == x && $CALLS == *"Has1 x|Read1 x|Title1 x|Close1|" && $CALLS != *Open2* ]]'

kt_test_section "063: the file"
fresh
runp 'run T_TITLE=tst:x; po 0 tst x' "$NOTES" "$BS_K" 'run peekb 0'
rd b "$TMP/c.0"
ok 'a title equal to the text: an empty label' '[[ $b == *"|tst:x^^zq_notes|" ]]'
fresh
runp 'run T_TITLE=$'"'"'a\tb%c'"'"'; po 0 tst x' "$NOTES" "$BS_K" 'run peekb 0; rows 0 0'
rd b "$TMP/c.0"
loadr 0
ok 'a title with a TAB and %' '[[ $b == *"|tst:x^a%09b%25c^zq_notes|" && $ROWS_ == *" tst:x>a"$'"'"'\t'"'"'"b%c>zq_notes;"* ]]'
fresh
printf -v long '%950s' ''
long=${long// /T}
runp 'run T_TITLE=$long; po 0 tst x' "$NOTES" 'key kbIns' 'run peekb m' "$BS_K" 'run peekb 0'
unset T_TITLE
printf -v t200 '%200s' ''
t200=${t200// /T}
rd a "$TMP/c.m"
rd b "$TMP/c.0"
ok 'a title of 950 characters: cut to 200, the entry is there' '[[ $a == *"|tst:x^$t200^zq_notes|" && $b == *"^$t200^"* && $b != *"T$t200"* ]]'
fresh
runp 'run po 0 tst x' "$NOTES"
bytes a
ok 'the end of kfm: the place shown, with its title' '[[ $FB == *"|tst:x^Tst x^|" || $FB == *"|tst:x^Tst x^zq_notes|" ]]'
fresh
printf '%s\n' '# kbool recent list 1' '' $'/other\t/work\t' '' $'zzz:x\tTitle\t' '' $'T:x\tBad\t' '' $'ab:\tShort\t' > "$S.places.a"
runp 'run rows 0 0'
loadr 0
ok 'by hand: a label counts for `NAME:...` only, a plugin there or not' \
    '[[ $ROWS_ == "0/4: ab:>Short>; T:x>T:x>; zzz:x>Title>; /other>/other>;" ]]'

kt_test_section "063: kfm ended in a plugin's place"
fresh
L=$P
runp "run T_BASE=$P; po 0 tst x" "$NOTES"
unset T_BASE
a=$(grep -a '^left\.folder=' "$S")
runp 'run rows 0 0; dump a' "$AD" "$ENTER" 'run dump b'
L=$D2
loadr 0
loadd a; d=${A0[I_D]}
loadd b
ok 'started again: in the base folder, the place is the first row, Enter opens it' \
    '[[ $a == "left.folder=$P" && $d == "$P" && $ROWS_ == "0/"*": tst:x>Tst x>"* && ${A0[I_PL]} == tst && ${A0[I_PD]} == x ]]'

kt_test_section "063: Ctrl+U, a new session"
fresh
runp 'run po 0 tst x' "$NOTES" "$BS_K" 'key kbCtrlU' 'run rows 1 1; rows 0 0; dump a'
loadr 1; a=$ROWS_
loadr 0
loadd a
ok 'the letters, the held row and its label go with the panel' \
    '[[ $a == "0/"*": tst:x>Tst x>zq_notes;"* && $ROWS_ != *tst:x* && ${A1[I_RC]} == *"|tst:x|zq_notes|a" && ${A0[I_RC]} == *"|b" ]]'
# (kfm is in a subshell here: what an earlier session of this shell would leave
# is put there by hand)
__FV_FM_RCL=(left over)
runp 'run printf "[%s]" "${__FV_FM_RCL[@]}" > "$TMP/state"'
__FV_FM_RCL=('' '')
rd a "$TMP/state"
ok 'a new session holds no label' '[[ $a == "[][]" ]]'

kt_test_section "063: a place of no plugin, Del"
fresh
seed a zzz:x ''
MSG0=1
run "$AD" "$ENTER" 'snap 1' 'run rows 0 0' 'run peek 1'
MSG0=''
load 1
loadr 0
loadp 1
ok 'kfm says it has no such plugin; no question, the row stays' \
    '[[ $Q == "msg Cannot go to zzz:x: this kfm has no plugin zzz|" && $TXT != *"from the list"* && $ROWS_ == "0/1: zzz:x>zzz:x>;" && $PA == "zzz:x:|" ]]'
fresh
runp 'run po 0 tst x' "$BS_K" "$AD" 'snap 1' 'key kbDel' "$ESC" 'run rows 0 0; peek 1' 'run printf "%s|%s" "${__FV_FM_RCP[0]}" "${__FV_FM_RCL[0]}" > "$TMP/state"'
brows 1
w=$ROWS_
loadr 0
loadp 1
rd a "$TMP/state"
ok "Del takes a plugin's row out: the file, the held row, its label" \
    '[[ $w == "Tst x|" && $a == "|" && $PA == "fx/other:|" && $ROWS_ == "0/0:" ]]'

kt_test_section "063: what records nothing"
fresh
MSG0=1
runp 'run po 0 tst x' 'key kbCtrlR' 'run peek r' \
    'run T_ENTER_RC=1 T_ENTER=no' "$ZQ" "$ENTER" 'run unset T_ENTER_RC T_ENTER; T_READ_RC=1' "$ZQ" "$ENTER" \
    'run fv.fm._goPlace 0 tst:y || :' 'run T_READ_RC=0 T_OPEN_RC=1' 'run fv.fm._goPlace 0 tst:y || :' \
    'run unset T_OPEN_RC T_READ_RC; T_UP_RC=2' "$BS_K" 'run peek f; rows 0 0; dump f'
unset T_UP_RC
MSG0=''
loadp r; a=$PA
loadp f
loadr 0
loadd f
ok 'Ctrl+R' '[[ $a == "fx/other:|" ]]'
ok 'a failed Enter, Read, Open, and a cancelled Up' '[[ $PA == "fx/other:|" && $ROWS_ == "0/1: fx/other>fx/other>;" && ${A0[I_PD]} == x ]]'
fresh
MSG0=1
runp 'run po 0 tst x' "$ZQ" "$ENTER" 'run T_READ_RC=1' "$BS_K" 'run peek f; dump f'
unset T_READ_RC
MSG0=''
loadp f
loadd f
ok 'an Up whose place cannot be read' '[[ $PA == "fx/other:|" && ${A0[I_PD]} == x/zq_dir ]]'

kt_test_section "063: Ctrl+D"
fresh
rm -f -- "$BM"
runp 'run po 0 tst x' "${add[@]}"
infile
ok 'the name proposed is the title, the value the text' '[[ $FILE == *"item=Tst x"$'"'"'\n'"'"'* && $FILE == *"value=tst:x"* ]]'
rm -f -- "$BM"

kt_test_log "063_PluginPlaces.sh completed"
