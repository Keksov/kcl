#!/usr/bin/env bash
# 080_PluginChange.sh - F8 and F7 in a plugin's panel, with the tests' plugin (fm_tstplug.sh): the question, its No and
# its Yes, what is asked of the plugin, a reason, an Esc, the focus and the marks after it, a place that is gone,
# and the other panel: the same file, another one, a folder. Real archives: fv.fmarc/tests/031 to 035.

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fm_testlib.sh"
fm_init "$(basename "$0" .sh)" "$@"
source "$FM_TESTS_DIR/fm_steplib.sh"
source "$FM_TESTS_DIR/fm_pluglib.sh"
source "$FM_TESTS_DIR/fm_tstlib.sh"
source "$FM_TESTS_DIR/fm_cplib.sh"

# ch STEP... - `go`, the plugin at x in panel 0, its file a.zip, all it is asked for a yes; AS the questions, CALLS
# without the opening and the end; row NAME: the rows, the focus and the marks of panel 0
eval "t_ask_$(declare -f fv.fm._ask)"
fv.fm._ask() { printf '%s=%s=%s|' "$1" "$2" "${3-}" >> "$TMP/ask"; t_ask_fv.fm._ask "$@"; }
eval "t_ch_$(declare -f mk_fx)"
mk_fx() { t_ch_mk_fx; echo zip > "$P/a.zip"; echo zip > "$P/b.zip"; }
row() {
    local r=$RESULT k
    local -n __rd=__FMFV_${2-0}_dn __rm=__FMFV_${2-0}_marks
    { printf '%s >%s [' "${__rd[*]}" "${__rd[__FV_FM_FOC[${2-0}]]}"
    for k in "${__rd[@]}"; do if [[ ${__rm[$k]-} == 1 ]]; then printf '%s ' "$k"; fi; done
    printf '] %s' "${__FV_FM_PD[${2-0}]}"; } > "$TMP/row.$1"
    RESULT=$r
}
OPN='Open1 x|Src1|Read1 x|Title1 x|'
ch() {
    rm -f -- "$TMP/ask" "$TMP"/row.*
    go "${PO[0]}" 'run T_SRC=$P/a.zip T_DEL_RC=0 T_MKD_RC=0 T_COUNT_RC=0 T_COUNT="12 3 0 348160 0"' "${PO[@]:1}" "$@" 'run row e'
    rd AS "$TMP/ask"; rd ROW "$TMP/row.e"
    CALLS=${CALLS#"$OPN"} CALLS=${CALLS%'Close1|'}
}
at() { printf 'run fv.fm._focus 0 %s' "$1"; }
# (what is there afterwards, by the names of the rows)
t_l() {
    local p=$1 n
    shift
    eval "${p}_name=() ${p}_kind=() ${p}_size=() ${p}_mtime=() ${p}_mode=() ${p}_ld=()"
    local -n a=${p}_name b=${p}_kind c=${p}_size d=${p}_mtime e=${p}_mode
    for n; do a+=("$n") c+=(1) d+=(1700000000) e+=(644); if [[ $n == *dir* ]]; then b+=(d); else b+=(f); fi; done
}
t_less() { t_l "$1" zq_dir zq_run.sh; }
t_one() { t_l "$1" zq_notes; }
t_new() { t_l "$1" zq_dir zq_made zq_notes zq_run.sh; }
Y='key kbChar y'
AGAIN='Read1 x|Title1 x|'

kt_test_section "080: F8"
ch 'key kbF8' "$ENTER" "$W"
k 'Enter is No: nothing is asked for' '[[ $AS == "Delete=Delete zq_notes from a.zip?=No undo.|" && $CALLS == "Can1 delete x|Src1|" && -z $Q$E ]]'
ch "run T_DEL_DO='T_LIST=t_less'" 'key kbF8' "$Y" "$W"
k 'Yes: it is gone, the place is read again, the focus on the same row' \
    '[[ $CALLS == "Can1 delete x|Src1|Remove1 x zq_notes|$AGAIN" && $ROW == ".. zq_dir zq_run.sh >zq_run.sh [] x" && -z $Q$E ]]'
ch "run T_DEL_DO='T_LIST=t_one'" "$(at zq_dir)" 'key kbIns' "$(at zq_run.sh)" 'key kbIns' 'key kbF8' "$Y" "$W"
k 'two marked: one question, with what is in them' \
    '[[ $AS == "Delete=Delete 2 entries (12 files, 340.0 KB) from a.zip?=No undo.|" && $CALLS == "Can1 delete x|Can1 count x|Count1 x zq_dir zq_run.sh|Src1|Remove1 x zq_dir|zq_run.sh|$AGAIN" && $ROW == ".. zq_notes >zq_notes [] x" ]]'
for c in '0 1 0 0 0=empty' '0 4 0 0 0=3 folders' '1 1 0 5 0=1 file, 5 bytes' '2 1 1 5 1=at least 3 files, 5 bytes'; do
    ch "run T_COUNT='${c%=*}'" "$(at zq_dir)" 'key kbF8' "$ESC"
    k "a folder: ${c#*=}" '[[ $AS == "Delete=Delete zq_dir (${c#*=}) from a.zip?=No undo.|" && $CALLS != *Remove* ]]'
done
ch 'run T_DEL_RC=1 T_DEL="bad day"' 'key kbIns' "$(at zq_dir)" 'key kbIns' 'key kbF8' "$Y" "$W"
k 'a reason: a box, the marks stay, nothing is read' \
    '[[ $Q == "msg Cannot delete from a.zip: bad day|" && $CALLS == *"Remove1 x zq_dir|zq_notes|" && $ROW == *"[zq_dir zq_notes ] x" ]]'
ch 'run T_DEL_RC=2 T_DEL="bad day"' 'key kbF8' "$Y" "$W"
k 'rc 2: no word' '[[ -z $Q$E && $CALLS == *"Remove1 x zq_notes|" ]]'
ch "$(at ..)" 'key kbF8' "$W"
k 'on ..: nothing' '[[ -z $AS$Q && $CALLS == "Can1 delete x|" ]]'

kt_test_section "080: F7"
ch "run T_MKD_DO='T_LIST=t_new'" 'key kbF7' 'snap 1' 'type zq_made' "$ENTER" "$W"
k 'a folder: the box says where, the focus is on it' \
    '[[ $CALLS == "Can1 mkdir x|MakeDir1 x zq_made|$AGAIN" && $ROW == ".. zq_dir zq_made zq_notes zq_run.sh >zq_made [] x" && -z $Q ]]'
load 1; k '... its title' '[[ $TXT == *"Create a folder in /a.zip/docs"* ]]'
ch 'run T_MKD_RC=1 T_MKD="it is there"' 'key kbF7' 'type a/b' "$ENTER" "$W" 'key kbF7' "$ENTER" 'key kbF7' 'type x' "$ESC" "$W"
k 'a reason; no name, Esc: nothing' '[[ $Q == "msg Cannot create folder a/b: it is there|" && $CALLS == "Can1 mkdir x|MakeDir1 x a/b|Can1 mkdir x|Can1 mkdir x|" ]]'

kt_test_section "080: the place is gone, and the other panel"
ch "run T_READ_DO='if [[ -n \${GONE-} && \$1 == */* ]]; then kk._return gone; return 1; fi' T_DEL_DO='GONE=1'" \
    "run fv.fm._plGo 0 x/zq_dir/zq_dir" 'run fv.fm._focus 0 zq_notes' 'key kbF8' "$Y" "$W"
k 'the nearest one above it, without a box' '[[ -z $Q && $ROW == *" >zq_dir [] x" && $CALLS == *"Remove1 x/zq_dir/zq_dir zq_notes|Read1 x/zq_dir/zq_dir|Up1 x/zq_dir/zq_dir|Read1 x/zq_dir|Up1 x/zq_dir|Read1 x|Title1 x|" ]]'
ch "run T_DEL_DO='echo > \"\$D2/zq_late\"'" 'key kbF8' "$Y" "$W" 'run row o 1'
rd o "$TMP/row.o"
k 'a folder there: read again' '[[ $o == *zq_late* && -z $Q ]]'
for c in a.zip b.zip; do
    ch "run T_SRC=\$P/$c" 'run po 1 tst y' 'run fv.fm._focus 0 zq_notes' "run T_DEL_DO='T_LIST=t_less'" 'key kbF8' "$Y" "$W" 'run row o 1'
    rd o "$TMP/row.o"
    w='.. zq_dir zq_run.sh' r='Read2 y fresh|Title2 y|'
    if [[ $c == b.zip ]]; then w='.. zq_dir zq_notes' r='Has2 x|'; fi
    k "the plugin there, on $c: read again only when it is the same file" \
        '[[ $CALLS == *"Remove1 x zq_notes|$AGAIN$r"* && $CALLS != *"fresh|"*"fresh|"* && $o == "$w "* ]]'
done
kt_test_log "080_PluginChange.sh completed"
