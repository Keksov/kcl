#!/usr/bin/env bash
# 072_PluginView.sh - F3 on a file of a plugin's panel (archives KA1; the comment above
# `class TFmPlugin` in fv.fm.sh, `Get`): what the plugin is asked, what the viewer gets and in
# which folder, when there is a box and no viewer; and the folder made for it is gone each
# time. Folders and a `Can` that says no: 058_GateBox.sh. F3 of kfm's own: 018_ViewEdit.sh.

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fm_testlib.sh"
fm_init "$(basename "$0" .sh)" "$@"
source "$FM_TESTS_DIR/fm_steplib.sh"
source "$FM_TESTS_DIR/fm_pluglib.sh"
source "$FM_TESTS_DIR/fm_tstlib.sh"
MSG0=1
mkdir -p -- "$TMP/jt" "$TMP/kh/bin"
export TMPDIR=$TMP/jt
# (how many words, the last one, whether its folder is one of kfm's, the working folder, the text)
cat > "$TMP/vw" <<'VW'
#!/usr/bin/env bash
f=${@: -3:1}; if (( $# == 1 )); then f=$1; fi
d=${f%/*}; case ${d##*/} in .kfm-vw-*) d=own ;; esac
printf '%s:%s:%s:%s:%s|' "$#" "$d" "${f##*/}" "${PWD##*/}" "$(<"$f")" >> "$FAKE_LOG"
exit "${VWRC:-0}"
VW
chmod +x "$TMP/vw"; cp "$TMP/vw" "$TMP/kh/bin/fvdlg"
export PAGER=$TMP/vw
IN='Open1 x|Read1 x|Title1 x|'
F() { printf -v REPLY 'run fv.fm._focus 0 %q' "$1"; }
PO=('run T_BASE=$P T_CAN_RC=0 T_CAN= T_GET_RC=0' 'run po 0 tst x' 'run fv.fm._focus 0 zq_notes')
V='key kbF3'
# go STEP... - runp; LEFT: what is in the folder for temporary ones
go() { fresh; runp "$@"; LEFT=$(ls -A "$TMP/jt"); }
odd_() {
    eval "${1}_name=(-x 'a b' '\$(touch hit)' lk lk_none dev) ${1}_kind=(f f f l l o) ${1}_size=(1 1 1 4 4 0)
        ${1}_mtime=('' '' '' '' '' '') ${1}_mode=('' '' '' '' '' '') ${1}_ld=([4]=2)"
}

kt_test_section "072: a file"
go "${PO[@]}" 'key kbIns' 'run fv.fm._focus 0 zq_notes' 'run dump a' "$V" 'run dump b'
loadd a; a=${A0[*]}; loadd b
ok 'the plugin is asked for that one file; the viewer has it, in the real folder; the panel is not read again' \
    '[[ $CALLS == "${IN}Can1 view x|Get1 x zq_notes|Close1|" && $LOG == "1:own:zq_notes:base:copy of zq_notes|" && $a == "${A0[*]}" && ${A0[I_MARKS]} == zq_notes ]]'
ok 'nothing is left, no box' '[[ -z $LEFT$Q ]]'
F -x; a=$REPLY; F 'a b'; b=$REPLY; F '$(touch hit)'; c=$REPLY
go 'run T_LIST=odd_' "${PO[@]}" "$a" "$V" "$b" "$V" "$c" "$V"
ok 'names that a shell or a program could take for something else' \
    '[[ $LOG == "1:own:-x:base:copy of -x|1:own:a b:base:copy of a b|1:own:\$(touch hit):base:copy of \$(touch hit)|" && -z $LEFT$Q ]]'
ok '... nothing of them was run' '[[ -z $(find "$TMP" -name hit) ]]'
go 'run export VWRC=3' "${PO[@]}" "$V" 'snap 1'
load 1
ok 'the viewer has failed: its status, nothing is left' '[[ $LOG == "1:own:zq_notes:"* && $TXT == *"Exit status 3"* && -z $LEFT$Q ]]'
go 'run PAGER=/nowhere/pager KBOOL_HOME=$TMP/kh' "${PO[@]}" "$V"
ok 'no pager: fvdlg' '[[ $LOG == "4:own:zq_notes:base:copy of zq_notes|" && -z $LEFT$Q ]]'

kt_test_section "072: a box and no viewer"
one() { local t=$1 w=$2; shift 2; go "${PO[@]}" "$@" "$V"; ok "$t" "[[ \$Q == '$w' && \$CALLS == *'|Get1 x zq_notes|Close1|' && -z \$LOG\$LEFT ]]"; }
one 'a reason for the file, though something is there' 'msg Cannot view zq_notes: check?sum|' "run T_GET_DO='__tw[0]=\$'\\''check\\nsum'\\'"
one 'rc 1 and a reason' 'msg Cannot view zq_notes: no way out|' "run T_GET_RC=1 T_GET='no way out'"
one 'rc 1 without one' 'msg Cannot view zq_notes: no reason given|' 'run T_GET_RC=1 T_GET='
one 'rc 2: nothing said' '' 'run T_GET_RC=2 T_GET=not'
one 'rc 1 with a file in the folder' 'msg Cannot view zq_notes: no|' "run T_GET_RC=1 T_GET=no T_GET_DO=': > \"\$3/zq_notes\"'"
one 'rc 0, and no file' 'msg Cannot view zq_notes: the plugin gave no file|' "run T_GET_DO='return 0'"
one '... a folder' 'msg Cannot view zq_notes: the plugin gave no file|' "run T_GET_DO='mkdir \"\$3/zq_notes\"; return 0'"
go "${PO[@]}" 'run fv.fm._vwDir() { return 1; }' "$V"
ok 'no folder can be made: the plugin is not asked' '[[ $Q == "msg Cannot view zq_notes: no temporary folder can be made|" && $CALLS != *Get* && -z $LOG ]]'
go "${PO[@]}" 'run __FV_FM_PGV=/nowhere/viewer' "$V"
ok 'the viewer set in kfm is not there: nor here' '[[ $Q == "msg Cannot view: /nowhere/viewer was not found"* && $CALLS != *Get* && -z $LOG$LEFT ]]'

kt_test_section "072: what is no file"
F lk; a=$REPLY; F lk_none; b=$REPLY; F dev; c=$REPLY
go 'run T_LIST=odd_ T_ENTER_RC=1 T_ENTER="it is a link to there"' "${PO[@]}" "$a" "$V" 'run T_ENTER=' "$b" "$V" "$c" "$V"
ok 'a link: where it leads, when the plugin knows; a device: nothing' \
    '[[ $Q == "msg Cannot view lk: it is a link to there|msg Cannot view lk_none: it is a link|" && $CALLS == "${IN}Can1 view x|Enter1 x lk|Can1 view x|Enter1 x lk_none|Can1 view x|Close1|" && -z $LOG$LEFT ]]'

kt_test_section "072: the members of a plugin that has none"
fv.fm._plLoad tst
TFmPlugin.new p072
r=0; fv.fm._plCall p072 Get x a "$TMP" b || r=$?; q="$r $RESULT"
r=0; fv.fm._plCall p072 Test || r=$?
kt_test_start 'Get and Test: a reason'
if [[ $q == '1 the plugin cannot copy out' && "$r $RESULT" == '1 the plugin cannot test' ]]; then kt_test_pass ok; else kt_test_fail "[$q] [$r $RESULT]"; fi
kt_test_log "072_PluginView.sh completed"
