#!/usr/bin/env bash
# 069_PluginListsMore.sh - more of stage P2c (063_PluginPlaces.sh,
# 064_PluginLists.sh): a `_data` that is no associative array, a List with
# holes, what List and Remove leave open, a place record at the class's byte
# limit, a Pick that leaves; the right panel's own plugin and title. The plugin
# is the tests' own (fm_tstplug.sh).

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fm_testlib.sh"
fm_init "$(basename "$0" .sh)" "$@"
source "$FM_TESTS_DIR/fm_steplib.sh"
source "$FM_TESTS_DIR/fm_pluglib.sh"
source "$FM_TESTS_DIR/fm_tstlib.sh"

# (a list that is not a TRecentList: fake.List runs T_LIST_DO on the array $1,
# fake.Remove runs T_REMOVE_DO)
fake.List() { eval "${T_LIST_DO-}"; }
fake.Remove() { printf '%s|' "$1" >> "$TMP/removed"; eval "${T_REMOVE_DO-}"; }
# titles NAME... — T_ = the title of each snapshot, `|` after each
titles() {
    local n
    T_=''
    for n in "$@"; do box "$n" || BT=-; T_+="$BT|"; done
}
# cnt FILE — REPLY = the file's text, '' when none
cnt() { rd REPLY "$TMP/$1"; }
# mkl — tlA with `va` (labelled `La`), tlB with `vb`
mkl() {
    local o
    for o in tlA tlB; do if declare -F "$o.delete" >/dev/null; then "$o.delete"; fi; done
    rm -f -- "$TMP/list.a" "$TMP/list.b"
    TRecentList.new tlA "$TMP/list.a"
    TRecentList.new tlB "$TMP/list.b"
    tlA.Add va La
    tlB.Add vb Lb
}
# runl STEP... — runp with fresh places, lists and records
runl() {
    fresh
    rm -f -- "$TMP/removed" "$TMP/pick" "$TMP/state"
    runp 'run mkl' "$@"
}
# bytes a|b — FB = the records of that file of places, `|` after each, TAB as
# `^`, without $TMP/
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
# peek2 NAME — a step's: the bytes of both files as they are now; load2 NAME:
# FA, FB_
peek2() { { bytes a; printf '%s\n' "$FB"; bytes b; printf '%s\n' "$FB"; } > "$TMP/c.$1"; }
load2() { FA=- FB_=-; { IFS= read -r FA; IFS= read -r FB_; } 2>/dev/null < "$TMP/c.$1" || :; }
# rep N TEXT — REPLY = TEXT N times
rep() {
    printf -v REPLY '%*s' "$1" ''
    REPLY=${REPLY// /"$2"}
}
TWO='__tl=(SQL tlA Hosts tlB)'
FAKE='__tl=(Fake fake)'
ROW3='local -n __o=$1; __o=(v L e)'

kt_test_section "069: a \`_data\` that is no associative array"
# reason_of KIND — the question asked in a shell of its own, with a `reason`
# variable that runs a command when it is taken for arithmetic
reason_of() {
    rm -f -- "$TMP/ran" "$TMP/state"
    (
        unset t_od_data
        case $1 in
            indexed) t_od_data=(zero one) ;;
            scalar) t_od_data=text ;;
            assoc) declare -A t_od_data=([reason]=write) ;;
        esac
        export reason='b[$(printf x >> "$TMP/ran")0]'
        REPLY=old rc=0
        fv.fm._plReason t_od || rc=$?
        printf '%s[%s]' "$rc" "$REPLY" > "$TMP/state"
    ) >/dev/null 2>&1
    cnt state
    local got=$REPLY
    kt_test_start "... $1: $2, nothing is run"
    if [[ $got == "$2" && ! -e $TMP/ran ]]; then kt_test_pass ok; else kt_test_fail "[$got]"; fi
}
reason_of absent '0[]'
reason_of indexed '0[]'
reason_of scalar '0[]'
reason_of assoc '0[write]'
T_LISTS=$FAKE T_LIST_DO=$ROW3
runl 'run unset fake_data; export reason="please look"' 'run po 0 tst x' "$AD" 'snap 1' "$ESC"
titles 1
brows 1
ok 'Alt+Down with `export reason=`: the window, kfm lives, Close' \
    '[[ $T_ == "Fake|" && $ROWS_ == "L|" && -z $Q && $CALLS == *"Close1|" ]]'

kt_test_section "069: a List with holes"
T_LISTS=$FAKE T_LIST_DO='local -n __o=$1; __o=([0]=v0 [1]=l0 [3]=v1 [4]=l1 [6]=v2 [7]=l2)'
runl 'run po 0 tst x' "$AD" 'snap 1' 'key kbDel' "$ESC"
brows 1
cnt removed
ok 'six elements with holes: no rows, Del removes nothing' '[[ $ROWS_ == "No entries yet|" && -z $REPLY ]]'

kt_test_section "069: what List and Remove leave open"
left='run tjob.isOpen && printf "job|" >> "$TMP/state" || :; printf "[%s]" "${__FV_FM_JB[dlg]-}" >> "$TMP/state"'
T_LISTS=$FAKE T_LIST_DO="fv.fm.jobNew mine; $ROW3"
runl 'run po 0 tst x' "$AD" "$ESC" "$left"
cnt state
ok 'a job of List: ended, no box' '[[ $REPLY == "[]" && $CALLS == *"Close1|" ]]'
T_LIST_DO=$ROW3 T_REMOVE_DO='fv.fm.jobNew mine'
runl 'run po 0 tst x' "$AD" 'key kbDel' "$ESC" "$left"
cnt state
a=$REPLY
cnt removed
ok 'a job of Remove: ended, no box' '[[ $a == "[]" && $REPLY == "v|" ]]'
T_REMOVE_DO=''
# (in the main shell, as kfm runs: a subshell ends at such an error)
T_REMOVE_DO='local v=08 x; x=$(( v + 1 ))'
got=no
fv.fm._plForget fake v && got=$?
T_REMOVE_DO=''
kt_test_start "a Remove with an error of bash's own: kfm goes on, rc 0"
if [[ $got == 0 ]]; then kt_test_pass ok; else kt_test_fail "[$got]"; fi

kt_test_section "069: a record at the class's limit"
# limit TITLE DATA LABEL-OF-THE-PLUGIN WANT-LABEL WANT-ENTRY — a mark in the
# place tst:DATA; the bytes of its record
limit() {
    local data=$2 want="tst:$2^$4^$5|"
    T_TITLE=$3
    runl "run po 0 tst $data" 'run fv.fm._focus 0 zq_notes' 'key kbIns' 'run peek2 m'
    unset T_TITLE
    load2 m
    ok "$1" '[[ $FA == *"|$want" ]]'
}
T_LISTS=''
rep 342 x; d346=$REPLY
rep 200 '€'; euro200=$REPLY
rep 180 '€'; euro180=$REPLY
limit 'a place of 346 bytes, a label of 600: cut to whole characters, the entry stays' \
    "$d346" "$euro200" "$euro180" zq_notes
rep 200 '%'; pc=$REPLY
rep 180 '%25'; pc180=$REPLY
limit '... a `%` is three bytes there' "$d346" "$pc" "$pc180" zq_notes
rep 696 x; d700=$REPLY
rep 200 T; t200=$REPLY
rep 188 T; t188=$REPLY
limit 'exactly to the limit' "$d700" "$t200" "$t188" zq_notes
rep 886 x; d890=$REPLY
limit 'no room for the entry even without a label: the entry goes' "$d890" "$t200" TTTTTT ''
rm -f -- "$TMP/state"
( LC_ALL=C; fv.fm._rcCut "tst:$d700" "$euro200" zq_notes; printf %s "$REPLY" > "$TMP/state" ) >/dev/null 2>&1
cnt state
rep 62 '€'
kt_test_start 'a shell that counts bytes: not inside a character'
if [[ $REPLY == "$(cat "$TMP/state")" ]]; then kt_test_pass ok; else kt_test_fail "[$(cat "$TMP/state")]"; fi

kt_test_section "069: Pick and the lists"
MSG0=1
T_LISTS=$TWO T_PICK_DO='fv.fm._leave 0; kk._return why; return 1'
runl 'run po 0 tst x' "$AD" "$ENTER"
ok 'a Pick that leaves the panel and says why: the box names the plugin' \
    '[[ $Q == "msg Cannot use this entry in tst: why|" ]]'
T_PICK_DO='kk._return why; return 2'
runl 'run po 0 tst x' "$AD" "$ENTER"
ok 'a Pick with rc 2: no box' '[[ -z $Q && $CALLS == *"Pick1 SQL va|"* ]]'
T_PICK_DO=''
MSG0=''
runl 'run po 0 tst x' "$AD" "$TAB_K" "$ENTER"
ok 'a row of the second list: Pick gets its name' '[[ $CALLS == *"Pick1 Hosts vb|"* && $CALLS != *"Pick1 SQL"* ]]'
runl "run mkdir -p -- \"\$TMP/seed\"" "run seed a \"\$D2\" ''" 'run po 0 tst x' "$AD" "$TAB_K" "$TAB_K" "$ENTER" 'st 1'
state 1
ok 'a place chosen while there are lists: gone to, not put on the line' \
    '[[ ${ST[0]} == "$D2" && -z ${ST[2]} && $CALLS != *Pick* ]]'
runl "run seed a \"\$D2\" ''" 'run po 0 tst x' "$AD" "$TAB_K" "$TAB_K" 'key kbDel' "$ESC" 'run rows 0 0; tlB.Count >/dev/null; printf %s "$RESULT" > "$TMP/state"; tlA.Count >/dev/null; printf %s "$RESULT" >> "$TMP/state"'
loadr 0
cnt state
ok 'Del in Places, after the lists: the place goes, the lists keep theirs' '[[ $ROWS_ == "0/0:" && $REPLY == 11 ]]'
printf 'x' > "$TMP/afile"
T_LISTS='__tl=(N tlN)'
runl 'run TRecentList.new tlN "$TMP/afile/sub/l"; tlN.Add v' 'run po 0 tst x' "$AD" 'snap 1' "$ESC" 'run tlN.delete'
brows 1
ok 'an Add that failed before the first List: its note' '[[ $ROWS_ == "v|Not saved: "* ]]'
a-b.List() { :; }
T_LISTS='__tl=(Good nosuch Good tlB)'
runl 'run po 0 tst x' "$AD" 'snap 1' "$ESC"
titles 1
ok 'a pair that is left out takes its name' '[[ $T_ == "Places|" ]]'
rep 60 a
long=aa/$REPLY/zz_end
T_LISTS=$FAKE T_LIST_DO='local -n __o=$1; __o=(v "$long" e)'
runl 'run po 0 tst x' "$AD" 'snap 1' "$ESC"
brows 1
ok "a long label of a plugin's row: cut at its end" '[[ $ROWS_ == "aa/aaa"* && $ROWS_ != *zz_end* ]]'
T_LISTS='' T_LIST_DO=''

kt_test_section "069: the plugin in the right panel only"
T_LISTS=$TWO T_PICK_DO='kk._return why; return 1'
MSG0=1
runl 'key kbTab' 'run po 1 tst x' "$AD" 'snap 1' "$ENTER"
titles 1
ok 'its lists, its Pick, its name in the box' \
    '[[ $T_ == "SQL|" && $CALLS == *"Pick1 SQL va|"* && $Q == "msg Cannot use this entry in tst: why|" ]]'
MSG0='' T_LISTS='' T_PICK_DO=''

kt_test_section "069: each panel's own title"
BOTH=('run T_TITLE=LeftT; po 0 tst x' 'run T_TITLE=RightT; po 1 tst y' 'key kbTab')
NOTES1='run fv.fm._focus 1 zq_notes'
runl "${BOTH[@]}" "$NOTES1" 'key kbIns' 'run peek2 m'
load2 m
ok 'something done (a mark)' '[[ $FA != *RightT* && $FB_ == *"|tst:y^RightT^zq_notes|" ]]'
runl "${BOTH[@]}" "$NOTES1"
bytes a; a=$FB
bytes b
ok "the session's end" '[[ $a == *"tst:x^LeftT^"* && $a != *RightT* && $FB == *"tst:y^RightT^zq_notes|" && $FB != *LeftT* ]]'
runl "${BOTH[@]}" "$NOTES1" "type cd $D2" "$ENTER" 'run peek2 m'
load2 m
ok 'left by cd' '[[ $FA != *RightT* && $FB_ == *"|tst:y^RightT^zq_notes|" ]]'
runl "${BOTH[@]}" "$NOTES1" "$BS_K" 'run peek2 m'
load2 m
ok 'left by `..` at the top' '[[ $FA != *RightT* && $FB_ == *"|tst:y^RightT^zq_notes|" ]]'
runl "${BOTH[@]}" "$NOTES1" 'run T_TITLE=NewT; po 1 tst z' 'run peek2 m'
load2 m
ok 'another object in its place' '[[ $FB_ == *"|tst:y^RightT^zq_notes|" ]]'
runl "${BOTH[@]}" 'run fv.fm._focus 1 zq_dir' 'run T_TITLE=NewT' "$ENTER" 'run rows 1 1; rows 0 0'
loadr 1; a=$ROWS_
loadr 0
ok 'another place of one object; the label held for that panel' \
    '[[ $a == *"0/"*": tst:y>RightT>zq_dir;"* && $ROWS_ != *RightT* ]]'
rm -f -- "$BM"
runl "${BOTH[@]}" "${add[@]}"
infile
ok 'Ctrl+D: the name proposed' '[[ $FILE == *"item=RightT"* && $FILE == *"value=tst:y"* ]]'
rm -f -- "$BM"

kt_test_section "069: a move inside a plugin ends what was done"
runl 'run po 0 tst x' 'run fv.fm._focus 0 zq_notes' 'key kbIns' 'run fv.fm._focus 0 zq_dir' "$ENTER" \
    'run fv.fm._focus 0 zq_dir' "$ENTER" 'run peek2 m'
load2 m
ok 'a mark, Enter, Enter: the middle place is not kept' \
    '[[ $FA == *"|tst:x^Tst x^zq_dir|" && $FA != *"tst:x/zq_dir^"* ]]'

kt_test_section "069: kfm's own"
MSG0=1
runl 'run fv.fm._goPlace 0 zzz: || :'
ok '`zzz:` with no data: the box that names the plugin' '[[ $Q == "msg Cannot go to zzz:: this kfm has no plugin zzz|" ]]'
MSG0=''
rm -f -- "$TMP/state"
(
    REPLY=old RESULT=old rc=0
    fv.fm.recentFile 'No Name' || rc=$?
    printf '%s[%s][%s]' "$rc" "$RESULT" "$REPLY" > "$TMP/state"
) >/dev/null 2>&1
cnt state
kt_test_start 'recentFile at rc 2: RESULT and REPLY empty'
if [[ $REPLY == '2[][]' ]]; then kt_test_pass ok; else kt_test_fail "[$REPLY]"; fi

kt_test_log "069_PluginListsMore.sh completed"
