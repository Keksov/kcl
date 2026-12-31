#!/usr/bin/env bash
# 064_PluginLists.sh - a plugin's own lists (stage P2c; plan
# docs/dev/fm/plugins/PLAN.md §3.3, §6.1): Alt+Down, Alt+H, Tab round, Del,
# Pick, bad lists, fv.fm.recentFile. The plugin is the tests' own
# (fm_tstplug.sh); its lists are TRecentList objects made here. The places of a
# plugin: 063_PluginPlaces.sh.

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fm_testlib.sh"
fm_init "$(basename "$0" .sh)" "$@"
source "$FM_TESTS_DIR/fm_steplib.sh"
source "$FM_TESTS_DIR/fm_pluglib.sh"
source "$FM_TESTS_DIR/fm_tstlib.sh"

LA=$TMP/list.a LB=$TMP/list.b
V1=$'line1\nline2' V2=%09 V3='$(touch zq_ran)' V4=-rf V5='trail ' V6=v-of-label
# mkl — the lists anew: tlA with the six values (V6 the newest, with a label of
# its own), tlB empty
mkl() {
    local o v
    for o in tlA tlB; do if declare -F "$o.delete" >/dev/null; then "$o.delete"; fi; done
    rm -f -- "$LA" "$LB"
    TRecentList.new tlA "$LA"
    TRecentList.new tlB "$LB"
    for v in "$V1" "$V2" "$V3" "$V4" "$V5"; do tlA.Add "$v"; done
    tlA.Add "$V6" 'The label'
}
ROWSA='The label|trail|-rf|$(touch zq_ran)|%09|line1?line2|'
TWO='__tl=(SQL tlA Hosts tlB)'
# (how often kfm asks for Lists, object or none)
eval "t_pc_$(declare -f fv.fm._plCall)"
fv.fm._plCall() { if [[ ${2-} == Lists ]]; then printf L >> "$TMP/asked_lists"; fi; t_pc_fv.fm._plCall "$@"; }
# (a list that is not a TRecentList: fake.List runs T_LIST_DO on the array $1)
fake.List() {
    printf . >> "$TMP/nlist"
    eval "${T_LIST_DO-}"
    if [[ -n ${T_LIST_BAD-} ]]; then local v=08 x; x=$(( v + 1 )); fi
}
fake.Remove() { printf '%s|' "$1" >> "$TMP/removed"; }
# titles NAME... — T_ = the title of each snapshot, `|` after each
titles() {
    local n
    T_=''
    for n in "$@"; do box "$n" || BT=-; T_+="$BT|"; done
}
# cnt FILE — REPLY = the file's text, '' when none
cnt() { rd REPLY "$TMP/$1"; }
# runl STEP... — runp with fresh lists and counters
runl() {
    rm -f -- "$TMP/asked_lists" "$TMP/nlist" "$TMP/removed" "$TMP/pick" "$TMP/state" "$TMP/open"
    runp 'run mkl' "$@"
}

kt_test_section "064: no lists"
fresh
T_LISTS=''
runl "$AD" 'snap 1' "$TAB_K" 'snap 2' "$ESC" "$AH" 'snap 3' "$ESC" 'run cp -- "$TMP/asked_lists" "$TMP/state" 2>/dev/null || :'
titles 1 2 3
cnt state
ok "a folder's panel: the places and the commands, Lists never asked" '[[ $T_ == "Places|Commands|Commands|" && -z $REPLY ]]'
runl 'run po 0 tst x' "$AD" 'snap 1' "$TAB_K" 'snap 2' "$TAB_K" 'snap 3' "$ESC" "$AH" 'snap 4' "$ESC"
titles 1 2 3 4
cnt asked_lists
ok 'a plugin without lists: as before; Lists once a window, not at a Tab' '[[ $T_ == "Places|Commands|Places|Commands|" && $REPLY == LL && -z $Q ]]'
runl 'run po 0 tst x' 'key kbTab' "$AD" 'snap 1' "$ESC"
titles 1
cnt asked_lists
ok "the other panel holds files: not asked" '[[ $T_ == "Places|" && -z $REPLY ]]'

kt_test_section "064: two lists, the round"
fresh
T_LISTS=$TWO
runl 'run po 0 tst x' "$AD" 'snap 1' "$TAB_K" 'snap 2' "$TAB_K" 'snap 3' "$TAB_K" 'snap 4' "$TAB_K" 'snap 5' "$ESC"
titles 1 2 3 4 5
brows 1; a=$ROWS_
brows 2
cnt asked_lists
ok 'Alt+Down: the first list; Tab: the second, places, commands, the first' '[[ $T_ == "SQL|Hosts|Places|Commands|SQL|" && $REPLY == L && -z $Q ]]'
ok 'the rows of a list, the newest first, its label; an empty one' '[[ $a == "$ROWSA" && $ROWS_ == "No entries yet|" ]]'
runl 'run po 0 tst x' "$AH" 'snap 1' "$TAB_K" 'snap 2' "$ESC"
titles 1 2
cnt asked_lists
ok 'Alt+H: the commands, Tab: the first list' '[[ $T_ == "Commands|SQL|" && $REPLY == L ]]'
runl 'run po 0 tst x' "$AD" 'type tra' 'snap 1' "$ESC" 'snap 2' 'st 1'
box 1; a=$BT
brows 1; b=$ROWS_
load 2
state 1
ok 'the title has the typed text, the search; Esc: nothing chosen' \
    '[[ $a == "SQL: tra" && $b == "trail|" && $TXT != *"[■]"* && ${ST[2]} == "" && $CALLS == "Open1 x|Read1 x|Title1 x|Lists1|Close1|" ]]'
printf 'x\n' > "$TMP/foreign"
T_LISTS='TRecentList.new tlF "$TMP/foreign"; __tl=(Bad tlF Fake fake)'
T_LIST_DO=''
runl 'run po 0 tst x' "$AD" 'snap 1' "$TAB_K" 'snap 2' "$ESC" 'run tlF.delete'
brows 1; a=$ROWS_
brows 2
ok 'a file that is not ours: a note; a list without `reason`: none' \
    '[[ $a == "No entries yet|Not saved: the file is not a list"* && $ROWS_ == "No entries yet|" ]]'
T_LISTS=$TWO
runl 'run po 0 tst x' "$AD" 'key kbDel' 'snap 1' "$ESC" 'run tlA.Get 0 >/dev/null; printf "%s" "$RESULT" > "$TMP/state"'
brows 1
cnt state
a=$(grep -a -c -e "$V6" "$LA")
ok 'Del: the row goes, from the file too' '[[ $ROWS_ == "trail|-rf|"* && $ROWS_ != *"The label"* && $REPLY == "$V5" && $a == 0 && $CALLS != *Pick* ]]'

kt_test_section "064: Pick"
fresh
T_LISTS=$TWO
T_PICK_DO='printf "%s\0" "$1" "$2" >> "$TMP/pick"; if [[ -n ${__FV_VW_LIVE[${FV_DESKTOP}__fvfmrec]-} ]]; then printf open >> "$TMP/open"; fi'
steps=()
for (( i = 0; i < 6; i++ )); do
    steps+=("$AD")
    for (( j = 0; j < i; j++ )); do steps+=('key kbDown'); done
    steps+=("$ENTER")
done
rm -f -- "$TMP/cwd/zq_ran" "$D2/zq_ran"
runl 'run po 0 tst x' 'run peek 0' "${steps[@]}" 'run peek 1' 'st 1'
T_PICK_DO=''
got=()
mapfile -d '' -t got < "$TMP/pick" 2>/dev/null
want=(SQL "$V6" SQL "$V5" SQL "$V4" SQL "$V3" SQL "$V2" SQL "$V1")
a=$(declare -p got); a=${a#*=}
b=$(declare -p want); b=${b#*=}
loadp 0; h=$PA
loadp 1
state 1
cnt open
ok 'Enter: Pick once, with the name of the list and the value, byte for byte' '[[ $a == "$b" && -z $Q ]]'
ok '... after the window is closed' '[[ -z $REPLY ]]'
ok '... nothing run, nothing on the command line, nothing recorded' \
    '[[ ! -e $TMP/cwd/zq_ran && ! -e $D2/zq_ran && -z ${ST[2]} && $PA == "$h" && ${ST[0]} == /dev/null/tst ]]'
MSG0=1
T_PICK_DO='kk._return "no way"; return 1'
runl 'run po 0 tst x' "$AD" "$ENTER"
ok 'Pick with rc 1 and a reason: a box' '[[ $Q == "msg Cannot use this entry in tst: no way|" ]]'
T_PICK_DO='kk._return fine; return 0'
runl 'run po 0 tst x' "$AD" "$ENTER"
ok '... rc 0: no box' '[[ -z $Q ]]'
T_PICK_DO='return 1'
runl 'run po 0 tst x' "$AD" "$ENTER"
ok '... rc 1 without a reason: no box' '[[ -z $Q ]]'
MSG0=''
T_PICK_DO='fv.msgbox.messageBox "from pick" "$FV_MF_OKBUTTON"'
runl 'run po 0 tst x' "$AD" "$ENTER" 'snap 1' "$ENTER" 'snap 2' 'st 1'
load 1; a=$TXT
load 2
state 1
ok 'a box of its own: shown over the panels, closed, kfm goes on' \
    '[[ $a == *"from pick"* && $a != *"SQL"* && $TXT != *"from pick"* && ${ST[0]} == /dev/null/tst ]]'
T_PICK_DO='"$this.Job" picking; printf %s "$?" > "$TMP/state"'
runl 'run po 0 tst x' "$AD" "$ENTER" 'run tjob.isOpen && printf open >> "$TMP/state" || :' "$AD" 'snap 1' "$ESC"
T_PICK_DO=''
cnt state
titles 1
ok 'a job left open: ended' '[[ $REPLY == 0 && $T_ == "SQL|" ]]'

kt_test_section "064: pairs that are left out"
a-b.List() { :; }; a-b.Remove() { :; }
half.List() { :; }
half2.Remove() { :; }
# pair TITLE ARRAY TITLES — `Lists` gives ARRAY: Alt+Down and two Tabs show TITLES
pair() {
    T_LISTS="__tl=$2"
    runl 'run po 0 tst x' "$AD" 'snap 1' "$TAB_K" 'snap 2' "$TAB_K" 'snap 3' "$ESC"
    titles 1 2 3
    local want=$3
    ok "$1" '[[ $T_ == "$want" && -z $Q ]]'
}
G='Good|Places|Commands|'
pair 'an empty name' '("" tlA Good tlB)' "$G"
pair 'a line break in the name' '($'"'"'a\nb'"'"' tlA Good tlB)' "$G"
pair 'an object that is not there' '(X nosuch Good tlB)' "$G"
pair 'an object with a `;` in it' '(X "a;b" Good tlB)' "$G"
pair 'a text that is no name, with functions of that name' '(X a-b Good tlB)' "$G"
pair 'List without Remove' '(X half Good tlB)' "$G"
pair 'Remove without List' '(X half2 Good tlB)' "$G"
pair 'the same name twice: the first' '(Good tlB Good tlA Other tlA)' 'Good|Other|Places|'
pair 'an odd element' '(Good tlB X)' "$G"
pair 'an array with holes' '([2]=Good [7]=tlB)' "$G"
MSG0=1
T_LISTS='__tl=(Good tlB); return 1'
runl 'run po 0 tst x' "$AD" 'snap 1' "$ESC"
titles 1
ok '... with rc 1: the same' '[[ $T_ == "Places|" && -z $Q ]]'
MSG0=''

kt_test_section "064: a List that does not do"
fresh
T_LISTS='__tl=(Fake fake)'
# rows_of TITLE CODE ROWS
rows_of() {
    T_LIST_DO=$2
    runl 'run po 0 tst x' "$AD" 'snap 1' "$TAB_K" "$TAB_K" "$TAB_K" 'snap 2' "$ESC"
    brows 1
    local a=$ROWS_ want=$3
    brows 2
    cnt nlist
    ok "$1" '[[ $a == "$want" && $ROWS_ == "$want" && $REPLY == .. && -z $Q ]]'
}
NONE='No entries yet|'
rows_of 'three elements: a row; List once a window' 'local -n __o=$1; __o=(v L e)' 'L|'
rows_of 'it fails' 'local -n __o=$1; __o=(v L e); return 1' "$NONE"
rows_of 'four elements' 'local -n __o=$1; __o=(v L e w)' "$NONE"
rows_of 'holes, two elements' 'local -n __o=$1; __o=([0]=v [5]=L)' "$NONE"
rows_of 'holes, three elements: taken as they stand' 'local -n __o=$1; __o=([1]=v [5]=L [9]=e)' 'L|'
T_LIST_DO='local -n __o=$1; __o=(v L e)'
runl 'run po 0 tst x' "$AD" 'key kbDel' 'snap 1' "$ESC"
brows 1
cnt removed
ok 'Del: Remove of the object, with the value' '[[ $REPLY == "v|" && $ROWS_ == "No entries yet|" ]]'

kt_test_section "064: kfm's names, the globals"
T_LISTS='local __fvm_ls=zz __fvm_i=9 __fvm_k=9 __fvm_s=9 __fvm_n=7 __fvm_a=q __fvm_o=q __fvm_rw=q __FMPL=q; __tl=(Fake fake)'
T_LIST_DO='local __fvm_rw=q __fvm_s=9 __fvm_i=9 __fvm_k=9 __fvm_n=7; local -n __o=$1; __o=(v L e)'
runl 'run po 0 tst x' "$AD" 'snap 1' "$ESC" 'run compgen -v __FMPL > "$TMP/state" || :'
titles 1
brows 1
cnt state
ok "members with locals of kfm's names; the globals are gone after the call" '[[ $T_ == "Fake|" && $ROWS_ == "L|" && -z $REPLY && -z $Q ]]'
T_LISTS='' T_LIST_DO=''

# (an error of bash's own ends a subshell, where `run` has kfm: asked here, in
# the main shell, as kfm runs; the window is a stand-in that takes row 0, or
# closes with T_RB=1)
kt_test_section "064: errors of bash's own"
eval "t_rb_$(declare -f fv.fm._rbox)"
fv.fm._rbox() {
    local -n __t_rows=$4
    boxes+="$2:${#__t_rows[@]}|"
    RESULT=0
    return "${T_RB:-0}"
}
mkl
: > "$TMP/asked"
ASKED=$TMP/asked MSG0=1
boxes='' a='' b='' c=''
if fv.fm._plLoad tst && TTstPlugin.new t064obj; then
    __FV_FM_PL[0]=tst __FV_FM_PO[0]=t064obj __FV_FM_PD[0]=x
fi
T_LISTS='__tl=(Good tlA)' T_LISTS_BAD=1 T_RB=1
fv.fm._recents 0 places
a=$boxes boxes=''
T_LISTS='__tl=(Fake fake)' T_LISTS_BAD='' T_LIST_DO='local -n __o=$1; __o=(v L e)' T_LIST_BAD=1
fv.fm._recents 0 places
b=$boxes boxes=''
T_LIST_BAD='' T_PICK_BAD=1 T_RB=0
fv.fm._recents 0 places
c=$boxes boxes=''
rd q "$TMP/asked"
T_LISTS='' T_LIST_DO='' T_PICK_BAD='' MSG0=''
__FV_FM_PL[0]='' __FV_FM_PO[0]='' __FV_FM_PD[0]=''
t064obj.delete
eval "$(declare -f t_rb_fv.fm._rbox | sed '1s/^t_rb_//')"
kt_test_start "Lists with an error of bash's own: the places open"
if [[ $a == 'Places:0|' ]]; then kt_test_pass ok; else kt_test_fail "[$a]"; fi
kt_test_start "... a List with one: no rows"
if [[ $b == 'Fake:0|' ]]; then kt_test_pass ok; else kt_test_fail "[$b]"; fi
kt_test_start "... a Pick with one: the box"
if [[ $c == 'Fake:3|' && $q == 'msg Cannot use this entry in tst: an error in the plugin|' ]]; then kt_test_pass ok; else kt_test_fail "[$c] [$q]"; fi

kt_test_section "064: fv.fm.recentFile"
T_OPEN_DO='fv.fm.recentFile sql; printf "%s|%s" "$RESULT" "$REPLY" > "$TMP/state"'
RO=1
runl 'run po 0 tst x'
RO=''
cnt state
ok 'read only settings: REPLY is readonly' '[[ $REPLY == "$S.recent.sql|readonly" ]]'
runl 'run REPLY=old; po 0 tst x'
cnt state
ok 'else empty' '[[ $REPLY == "$S.recent.sql|" ]]'
T_OPEN_DO=''

kt_test_log "064_PluginLists.sh completed"
