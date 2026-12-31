#!/usr/bin/env bash
# 071_PluginCount.sh - Space on a folder and Ctrl+L in a plugin's panel (archives K1b;
# plan docs/dev/fm/plugins/PLAN.md §3.3, `Count`): what the plugin is asked, where its
# answer goes, what is no answer; kfm's own count never runs there. When the plugin
# says no to `Can count`: 057_Gate.sh, 058_GateBox.sh. kfm's own count: 037_Count.sh.

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fm_testlib.sh"
fm_init "$(basename "$0" .sh)" "$@"
source "$FM_TESTS_DIR/fm_steplib.sh"
source "$FM_TESTS_DIR/fm_pluglib.sh"
source "$FM_TESTS_DIR/fm_tstlib.sh"
MSG0=1
for f in fv.fm._count fv.fm._exec fv.fm.jobNew tjob.add; do
    eval "t_$(declare -f "$f")"
    eval "$f() { printf '%s|' $f >> \"\$TMP/started\"; t_$f \"\$@\"; }"
done
IN='Open1 x|Read1 x|Title1 x|'
PO=('run T_BASE=$P T_CAN_RC=0 T_CAN= T_COUNT_RC=0' 'run po 0 tst x' 'run fv.fm._focus 0 zq_dir')
SP='key kbChar  ' CL='key kbCtrlL'
# sz NAME — a step's: the counted sizes of panel 0, the marks' number and sum, SZ, SZD
sz() {
    local -n __d=__FMFV_0_dsz
    printf '%s/%s:%s' "${__d[*]}" "${__FV_FM_MCN[0]}" "${__FV_FM_MSZ[0]}" > "$TMP/sz.$1"
}
# go STEP... — runp; STARTED, SZ_ (NAME): the `sz` of that name
go() { fresh; rm -f -- "$TMP/started" "$TMP"/sz.*; runp "$@"; rd STARTED "$TMP/started"; }
szv() { rd REPLY "$TMP/sz.$1"; [[ $REPLY == "$2" ]]; }
row() { local r; load "$1"; REPLY=''; for r in "${ROW[@]}"; do if [[ $r == *zq_dir* ]]; then REPLY=${r:0:40}; return; fi; done; }

kt_test_section "071: Space on a folder"
go "${PO[@]}" "run T_COUNT='2 1 0 4321 0'" "$SP" 'run sz a' 'snap 1' "$SP" 'run sz b' "$SP" 'run sz c' 'run fv.fm._focus 0 zq_notes' "$SP" 'run sz d' 'key kbCtrlR' 'run sz e'
row 1
ok 'its size in the column and in the sum of what is marked' \
    '[[ $CALLS == "${IN}Can1 count x|Count1 x zq_dir|"* && $REPLY == *zq_dir*4321* && $TXT == *"4,321 bytes in 1 file"* && -z $Q$STARTED ]] && szv a 4321/1:4321'
ok 'the mark taken off: the size stays, the plugin not asked' 'szv b 4321/0:0'
ok 'marked again: counted again; a file is only marked' '[[ $CALLS == "${IN}Can1 count x|Count1 x zq_dir|Can1 count x|Count1 x zq_dir|Read1 x fresh|Title1 x|Close1|" ]] && szv c 4321/1:4321 && szv d 4321/2:4326'
ok 'Ctrl+R: the size is gone, the marks stay' 'szv e /2:5'
go "${PO[@]}" "run T_COUNT='2 1 0 4321 1'" "$SP" 'run sz a' 'snap 1'
row 1; r=$REPLY
ok 'a part is missing: a `+`' '[[ $r == *">4321"* || $r == *"4321+"* ]] && szv a 4321+/1:4321 && [[ -z $Q$STARTED ]]'
go "${PO[@]}" "run T_COUNT='999999999999999999 999999999999999999 999999999999999999 999999999999999999 0'" "$SP" 'run sz a'
ok '18 digits' 'szv a 999999999999999999/1:1000000000000000 && [[ -z $Q ]]'
go "${PO[@]}" "run T_COUNT_RC=1 T_COUNT='no way'" "$SP" 'run sz a' 'run T_COUNT=' "$CL" 'run T_COUNT_RC=2 T_COUNT=not' "$SP" "$SP" "$CL" 'run sz b'
ok 'rc 1: a box with the reason; rc 2: nothing said; no size, the mark stays' \
    '[[ $Q == "msg Cannot count in tst: no way|msg Cannot count in tst: no reason given|" && -z $STARTED ]] && szv a /1:0 && szv b /1:0'
steps=()
BAD_=('' '1 2 3 4' '1 2 3 4 0 5' '1 2 3 4 2' '1 2 3 4 ' ' 1 2 3 4 0' '01 2 3 4 0' '1 2 3 -4 0' '1 2 3 1000000000000000000 0' '1 2 3 a[$(touch hit)] 0' $'1 2 3 4 0\n' $'1\t2 3 4 0' '1 2 3 4 0 ')
for t in "${BAD_[@]}"; do printf -v t 'run T_COUNT=%q' "$t"; steps+=("$t" "$SP" "$SP"); done
go "${PO[@]}" "${steps[@]}" "$CL" 'run sz a'
q='msg Cannot count in tst: a wrong answer|' n=0
while [[ $Q == "$q"* ]]; do Q=${Q#"$q"} n=$(( n + 1 )); done
ok "what is no answer (${#BAD_[@]}, and Ctrl+L): a box each, no size" '(( n == ${#BAD_[@]} + 1 )) && [[ -z $Q$STARTED ]] && szv a /0:0'
ok '... nothing of it was run' '[[ ! -e $TMP/cwd/hit && ! -e hit ]]'

# (in this shell, as 058 does it for `Can`: in a subshell bash's own error ends the subshell)
ASKED=$TMP/asked
: > "$ASKED"
r=0 q=''
if fv.fm._plLoad tst && TTstPlugin.new t071obj; then
    __FV_FM_PL[0]=tst __FV_FM_PO[0]=t071obj __FV_FM_PD[0]=x a=(zq_dir) T_COUNT_BAD=1
    fv.fm._plCount 0 a || r=$?
    unset T_COUNT_BAD
    __FV_FM_PL[0]='' __FV_FM_PO[0]='' __FV_FM_PD[0]=''
    t071obj.delete
fi
rd q "$ASKED"
kt_test_start "an error of bash's own in Count: the box says so"
if [[ $r == 1 && $q == "msg Cannot count in tst: an error in the plugin|" ]]; then kt_test_pass ok; else kt_test_fail "rc [$r] box [$q]"; fi

kt_test_section "071: Ctrl+L"
go "${PO[@]}" "run T_COUNT='12345 1 0 1536 0' T_TITLE='The title'" "$CL" "run T_COUNT='1 0 2 0 1'" 'run fv.fm._focus 0 zq_notes' "$CL"
ok 'one entry: its name; no line about a disk' \
    '[[ $CALLS == "${IN}Can1 count x|Count1 x zq_dir|Can1 count x|Count1 x zq_notes|Close1|" && $Q == "msg zq_dir"*"Files:   12,345"*"Folders: 1"*"Size: "*"1,536"* && ${Q%%|*} != *@(Others|disk|Free|"not counted")* ]]'
ok '... links and the like are others, a part missing is said' \
    '[[ ${Q#*|} == "msg zq_notes"*"Files:   1"*"Folders: 0"*"Others:  2"*"A part could not be read: it is not counted.|" && -z $STARTED ]]'
go "${PO[@]}" "run T_COUNT='1 1 0 5 0'" 'key kbIns' 'key kbIns' "$CL" 'key kbChar *' 'key kbChar *' 'run T_TITLE="The title"' 'key kbCtrlR' 'run fv.fm._markAll 0 0; fv.fm._push 0; fv.fm._focus 0 ..' "$CL"
ok 'several: how many, all their names' '[[ $CALLS == *"|Count1 x zq_dir zq_notes|"* && $Q == "msg 1 file and 1 folder"* ]]'
ok 'at `..`: the whole place, by its title; no folder is taken off' \
    '[[ $CALLS == *"|Count1 x|Close1|" && ${Q#*|} == "msg The title"*"Folders: 1"* && -z $STARTED ]]'
kt_test_log "071_PluginCount.sh completed"
