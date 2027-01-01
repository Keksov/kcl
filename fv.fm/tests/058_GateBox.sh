#!/usr/bin/env bash
# 058_GateBox.sh - the gate of a plugin's panel where one action turns into
# another (stage P2a; plan docs/dev/fm/plugins/PLAN.md §3.4): F3 on a folder is
# Enter, Space marks but does not count, the box of F5 / F6 takes no place of a
# plugin; and what the gate does with what it does not know. The table and every
# row of it: 057_Gate.sh.

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fm_testlib.sh"
fm_init "$(basename "$0" .sh)" "$@"
source "$FM_TESTS_DIR/fm_steplib.sh"
source "$FM_TESTS_DIR/fm_pluglib.sh"
source "$FM_TESTS_DIR/fm_tstlib.sh"

MSG0=1
IN='Open1 x|Read1 x|Title1 x|'
PO=('run T_BASE=$P' 'run po 0 tst x')

# (a listing with a link to a folder and one to nothing)
tst_links() {
    eval "${1}_name=(lk_dir lk_none) ${1}_kind=(l l) ${1}_size=(4 4)
        ${1}_mtime=(1700000000 1700000001) ${1}_mode=(777 777) ${1}_ld=([0]=1 [1]=2)"
}
# (what F3 to F8 open or count: each call is noted)
for f in fv.fm._cpDlg fv.fm._count fv.fm._exec fv.fm._input fv.fm._confirm fv.fm.jobNew; do
    eval "t_$(declare -f "$f")"
    eval "$f() { printf '%s|' $f >> \"\$TMP/started\"; t_$f \"\$@\"; }"
done
# go STEP... — runp on a fresh fixture, L and R as set; STARTED, and whether the
# fixture is as it was (SAME 0/1)
go() {
    local before after
    fresh
    mk_fx
    rm -f -- "$TMP/started"
    fmt_manifest "$FX" before
    runp "$@"
    fmt_manifest "$FX" after
    SAME=0
    if [[ $before == "$after" ]]; then SAME=1; fi
    rd STARTED "$TMP/started"
}

kt_test_section "058: F3 in a plugin's panel"
L=$P R=$D2
go "${PO[@]}" 'run fv.fm._focus 0 zq_dir' 'key kbF3' 'run dump a' 'run fv.fm._focus 0 ..' 'key kbF3' 'run dump b'
loadd a; a=("${A0[@]}")
loadd b
ok 'F3 on a folder is Enter; on `..` nothing; no box, the plugin not asked' \
    '[[ $CALLS == "${IN}Enter1 x zq_dir|Read1 x/zq_dir|Title1 x/zq_dir|Close1|" && -z $Q$STARTED && $SAME == 1 && ${a[I_PD]} == x/zq_dir && ${A0[I_PD]} == x/zq_dir ]]'
go 'run T_LIST=tst_links' "${PO[@]}" 'run fv.fm._focus 0 lk_dir' 'key kbF3' 'run : > "$TMP/c.1"; cp "$TLOG" "$TMP/c.1"' \
    'run fv.fm._focus 0 lk_none' 'key kbF3'
rd c "$TMP/c.1"
ok 'a link to a folder is Enter too; a link to nothing is not: refused' \
    '[[ $c == "${IN}Enter1 x lk_dir|" && $CALLS == "${IN}Enter1 x lk_dir|Can1 view x|Close1|" && $Q == "msg Cannot view in tst: the plugin cannot do this|" && -z $STARTED ]]'

kt_test_section "058: marks in a plugin's panel"
# mk NAME — a step's: the marked names of panel 0, in name order; rdm NAME —
# REPLY = them (`|` after each)
mk() {
    local k
    local -n __mm=__FMFV_0_marks __mn=__FMFV_0_name
    : > "$TMP/mk.$1"
    for k in "${__mn[@]}"; do if [[ ${__mm["$k"]-} == 1 ]]; then printf '%s|' "$k" >> "$TMP/mk.$1"; fi; done
}
rdm() { rd REPLY "$TMP/mk.$1"; }
go "${PO[@]}" 'run fv.fm._focus 0 zq_dir' 'snap 1' 'key kbChar  ' 'snap 2' 'run mk a' 'run printf %s "${__FMFV_0_dsz[*]}" > "$TMP/dsz"'
rdm a; a=$REPLY
rd d "$TMP/dsz"
load 1; r1=''
for r in "${ROW[@]}"; do if [[ $r == *zq_dir* ]]; then r1=${r:0:40}; break; fi; done
load 2; r2=''
for r in "${ROW[@]}"; do if [[ $r == *zq_dir* ]]; then r2=${r:0:40}; break; fi; done
ok 'Space on a folder: marked, no size, no box' \
    '[[ $a == "zq_dir|" && -z $d$Q$STARTED && -n $r1 && $r1 == "$r2" && $CALLS == "${IN}Can1 count x|Close1|" ]]'
go "${PO[@]}" 'run fv.fm._focus 0 zq_notes' 'key kbChar  ' 'run mk a' 'run fv.fm._focus 0 zq_notes' 'key kbChar  ' 'run mk b' \
    'run fv.fm._focus 0 zq_dir' 'key kbIns' 'run mk c' 'run fv.fm._focus 0 zq_dir' 'key kbChar  ' 'run mk d'
rdm a; a=$REPLY
rdm b; b=$REPLY
rdm c; c=$REPLY
rdm d; d=$REPLY
ok 'Space on a file, Ins, and Space that takes a mark off a folder: not asked' \
    '[[ $a == "zq_notes|" && -z $b$d && $c == "zq_dir|" && -z $Q$STARTED && $CALLS == "${IN}Close1|" ]]'
go "${PO[@]}" 'key kbChar *' 'run mk a' 'key kbChar -' "$ENTER" 'run mk b' 'key kbChar +' "$ENTER" 'run mk c' \
    'key kbChar -' "$ENTER" 'at zq_run.sh' 'down right' 'up' 'run mk d'
rdm a; a=$REPLY
rdm b; b=$REPLY
rdm c; c=$REPLY
rdm d; d=$REPLY
ok '`*`, `-`, `+` and a right click mark; no box, the plugin not asked' \
    '[[ $a == "zq_notes|zq_run.sh|" && -z $b && $c == "zq_notes|zq_run.sh|" && $d == "zq_run.sh|" && -z $Q && $STARTED == "fv.fm._input|fv.fm._input|fv.fm._input|" && $CALLS == "${IN}Close1|" ]]'

kt_test_section "058: F5 / F6 from files into a plugin's panel"
L=$D2 R=$P
NOTYP="a plugin's place is not typed here: show it in the other panel; ./ before it makes it a file name"
PO1=('run T_BASE=$P' 'run po 1 tst x' 'run fv.fm._focus 0 zq_other')
# thebox KEY — the box of KEY as it is, then Esc; BR[] its rows
thebox() {
    go "${PO1[@]}" "key $1" 'snap b' "$ESC"
    box b || :
}
for k in 'kbF5 Copy copyin' 'kbF6 Move movein'; do
    read -r key verb word <<< "$k"
    thebox "$key"
    ok "$verb: the label as ever, an empty line, why under it" \
        '[[ $BT == "$verb" && ${BR[1]} == " $verb zq_other to:" && ${BR[2]// /} == ▐?▌ && ${BR[3]} == " Not into tst: the plugin cannot do this" && $CALLS == "${IN}Can1 $word x|Close1|" && $SAME == 1 && -z $Q ]]'
    go "${PO1[@]}" "key $key" "$ENTER" 'wait x'
    ok "$verb: Enter on the empty line does nothing" '[[ $SAME == 1 && -z $Q && $STARTED == "fv.fm._cpDlg|" ]]'
    go "${PO1[@]}" "key $key" "type $D2/zq_sub" "$ENTER" 'wait x'
    if [[ $verb == Copy ]]; then
        ok 'Copy: a real folder typed there is copied to' '[[ -z $Q && -f $D2/zq_sub/zq_other && -f $D2/zq_other ]]'
    else
        ok 'Move: a real folder typed there is moved to' '[[ -z $Q && -f $D2/zq_sub/zq_other && ! -e $D2/zq_other ]]'
    fi
    low=${verb,,}
    go "${PO1[@]}" "key $key" 'type tst:x' "$ENTER" 'wait x'
    ok "$verb: a place of the plugin typed is refused, no file of that name" \
        '[[ $Q == "msg Cannot $low to tst:x: $NOTYP|" && $SAME == 1 ]]'
done
# (a name with a `:`, where the system allows one)
can=0
if { : > "$TMP/pr:obe"; } 2>/dev/null; then
    for f in "$TMP"/pr*; do if [[ $f == "$TMP/pr:obe" ]]; then can=1; fi; done
fi
if (( can )); then
    go "${PO1[@]}" 'key kbF5' 'type ./tst:x' "$ENTER" 'wait x'
    ok '`./tst:x` is a file of that name' '[[ -z $Q && -f $D2/tst:x ]]'
    go "${PO1[@]}" 'key kbF5' 'type nope:x' "$ENTER" 'wait x'
    ok '`nope:x`, no plugin, is a name as ever' '[[ -z $Q && -f $D2/nope:x ]]'
else
    go "${PO1[@]}" 'key kbF5' 'type ./tst:x' "$ENTER" 'wait x'
    ok '`./tst:x` is not taken for a place' '[[ $Q != *"into a plugin"* ]]'
fi
long=$(printf 'x%.0s' {1..100})
go 'run T_CAN=$long' "${PO1[@]}" 'key kbF5' 'snap b' "$ESC"
box b || :
ok 'a long reason of one word is cut with `…`, on its own row' \
    '[[ ${BR[3]} == " Not into tst: xxxx"*x[…~] && ${BR[4]} == *OK*Cancel* ]]'
go "run T_CAN=\$'one\\ntwo'" "${PO1[@]}" 'key kbF5' 'snap b' "$ESC"
box b || :
ok 'a reason with a line break: one row' '[[ ${BR[3]} == " Not into tst: one?two" && ${BR[4]} == *OK*Cancel* ]]'
go "${PO1[@]}" 'run fv.fm._can() { return 0; }' 'key kbF5' 'snap b' "$ESC"
box b || :
ok "when kfm can copy in, the line holds the panel's title" '[[ ${BR[2]} == *"Tst x "*▐?▌ && ${BR[3]} != *"Not into"* && $SAME == 1 ]]'

kt_test_section "058: what the gate does not know"
L=$P R=$D2
go "${PO[@]}" 'run unset "__FV_FM_GATE[p:rclick]"' 'at zq_notes' 'down right' 'up' 'run dump a'
loadd a
ok 'a row taken out: a right click marks nothing and brings the box' \
    '[[ -z ${A0[I_MARKS]} && $Q == "msg Cannot do this in tst: kfm does not know this action|" && $CALLS == "${IN}Close1|" ]]'
go "${PO[@]}" 'run r=0; fv.fm._gate 0 c:cmFmNoSuch || r=$?; printf "%s " "$r" > "$TMP/c.1"' \
    'run r=0; fv.fm._gate 1 c:cmFmNoSuch || r=$?; printf "%s" "$r" >> "$TMP/c.1"'
rd c "$TMP/c.1"
ok 'an unknown word: refused in the plugin panel, not in the folder beside it' \
    '[[ $c == "1 0" && $Q == "msg Cannot do this in tst: kfm does not know this action|" ]]'
SPY='run eval "t_c_$(declare -f fv.fm._can)"; eval "t_p_$(declare -f fv.fm._pull)"; fv.fm._can() { printf "can|" >> "$TMP/spy"; t_c_fv.fm._can "$@"; }; fv.fm._pull() { printf "pull|" >> "$TMP/spy"; t_p_fv.fm._pull "$@"; }'
rm -f -- "$TMP/spy"
go "$SPY" 'run : > "$TMP/spy"; r=0; fv.fm._gate 0 c:cmFmView || r=$?; printf "%s" "$r" > "$TMP/c.1"; cp "$TMP/spy" "$TMP/c.2"'
rd c "$TMP/c.1"
rd s "$TMP/c.2"
ok 'no plugin: the gate asks nothing' '[[ $c == 0 && -z $s$Q ]]'

kt_test_section "058: the gate after a swap, and a plugin that fails"
go "${PO[@]}" 'key kbCtrlU' 'run printf "%s" "${__FV_FM_PL[0]}|${__FV_FM_PL[1]}" > "$TMP/c.1"' \
    'key kbF7' "$ESC" 'run cp "$TMP/asked" "$TMP/c.2" 2>/dev/null || : > "$TMP/c.2"' 'key kbTab' 'key kbF7'
rd c "$TMP/c.1"
rd q "$TMP/c.2"
ok 'after Ctrl+U the gate stands with the panel the plugin came to' \
    '[[ $c == "|tst" && -z $q && $Q == "msg Cannot make a folder in tst: the plugin cannot do this|" && $STARTED == "fv.fm._input|" && $SAME == 1 ]]'
# (an error of bash's own ends a subshell, where `run` has kfm: asked here, in
# the main shell, as kfm runs)
: > "$TMP/asked"
ASKED=$TMP/asked
r=0 q=''
if fv.fm._plLoad tst && TTstPlugin.new t058obj; then
    __FV_FM_PL[0]=tst __FV_FM_PO[0]=t058obj __FV_FM_PD[0]=x
    T_CAN_BAD=1
    fv.fm._gate 0 c:cmFmDelete || r=$?
    unset T_CAN_BAD
    __FV_FM_PL[0]='' __FV_FM_PO[0]='' __FV_FM_PD[0]=''
    t058obj.delete
fi
rd q "$TMP/asked"
kt_test_start "an error of bash's own in Can: refused, the box says so"
if [[ $r == 1 && $q == "msg Cannot delete in tst: an error in the plugin|" ]]; then kt_test_pass ok; else kt_test_fail "rc [$r] box [$q]"; fi
