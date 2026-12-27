#!/usr/bin/env bash
# 015_ListCaller.sh - the box `Edit the list...` and the caller's shell: one body (edits,
# new records of each kind, a delete that asks, moves, Cancel, OK, a write that fails, another
# session's change with each answer, odd texts) in a child bash under each state of 008
# (fvb_statelib.sh). Wanted each time: the same answers, screens and files, nothing on
# stderr, options, IFS and locale as before; under a readonly LC_ALL=C (ASCII) the answers
# only. And: no fork before OK.

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fvb_statelib.sh"
fvbm_init "$(basename "$0" .sh)" "$@"

kt_test_section "015: the caller's state"
cat > "$TMP/part.sh" <<'BODY'
K0=kbF4 E=kbEnter
k cap "$E" $'paste \xd0\x96* ?[a]~' kbAltL "paste $CH" cap "$E" cap kbAltK;                 ex /v V
k kbDown kbIns "$E" 'paste a b*' kbTab kbTab 'paste /x ~ $y' "$E" kbIns s 'paste [n]' "$E" kbIns p kbCtrlDown kbCtrlUp kbCtrlDown cap kbAltK; ex /v V
k kbDown kbDel cap y cap kbEsc cap y;                                                 ex /v V
k kbIns "$E" 'paste t' kbAltL 'paste S' kbTab "$E" cap "$E" 'paste /t' "$E" cap y kbCtrlUp kbCtrlUp kbAltK; ex /v V
__FV_BK_FAILMV=1; k kbDel kbAltK cap "$E";                                              ex /v V; __FV_BK_FAILMV=''
k filelist2 kbAltK cap kbEsc;                                                         ex /v V
k kbEnd kbCtrlUp kbEsc y;                                                             ex /v V
k kbAltK w;                                                                          ex /v V
k kbCtrlDown filelist3 kbAltK t;                                                      ex /v V
k "$E" 'paste three' "$E" kbEsc cap y;                                                   ex /v V
k "$E" kbTab 'paste ~' "$E" cap "$E" kbEsc kbEnd kbDel cap kbEsc y;                       ex /v V
k kbDel;                                                                            ex /eof V; __FV_VW_EOF=0
BODY
L=("$HEAD" item=One letter=$'\xd0\x96' value=/1 'sub=S * [' letter=s $'item=\xd0\xb1' letter=b value=/b sub= end= end= '# kept')
printf '%s\n' "${L[@]}" > "$TMP/f0"
printf '%s\n' "$HEAD" sub=New end= "${L[@]:1}" > "$TMP/f2"
printf '%s\n' "$HEAD" item=Three value=/3 > "$TMP/f3"
fvbs_base
kt_test_start "the body itself"
if [[ $a == '1<>none0|1<>none0|1<>none0|1<>none0|1<>write1|1<>changed1|1<>none1|1<>none0|1<>none0|1<>none0|1<>none0|1<>none0|' && ! -s $TMP/base.err ]]; then kt_test_pass "$a"; else kt_test_fail "$a [$(<"$TMP/base.err")]"; fi
kt_test_start "... its files"
s=$(<"$TMP/base/files")
w=$'item=\xd0\x96* ?[a]~\nletter=\xd0\xb6\nvalue=/1\nsub=S * [\nletter=s\nitem=a b*\nvalue=/x ~ $y\nsub=[n]\nend=\nline=\nitem=\xd0\xb1\nletter=b\nvalue=/b\nsub=\nend=\nend=\n# kept'
if [[ $s == *$'\n'"$w"$'\n'* && $s == *$'\nitem=t\nletter=S\nvalue=/t\n'"$w"$'\n'* && $s == *$'\nitem=Three\nvalue=/3' ]]; then kt_test_pass ok; else kt_test_fail "$(cat -v <<< "$s")"; fi
kt_test_start "... its screens"
s=$(<"$TMP/base/screens")
if [[ $s == *' Edit the list ═'*'S * [ >'*'(no name) >'*'Delete this submenu'*'S * ['*'Bookmarks in it: '*'Drop all that'*'The pl*ce~ is empty.'*'could not be written.'*'has changed the'* ]]; then kt_test_pass ok; else kt_test_fail "$s"; fi

fvbs_states

kt_test_section "015: forks"
fvbm_app
file item=A letter=a value=/a sub=S letter=s item=B letter=b value=/b end=
m.Load
kt_test_start "without PATH the box works until OK, and says nothing"
saved=$PATH
PATH=''
fva_events 'key kbF4' "$q" 'text ~' "$q" 'key kbDown' "$q" 'text X' "$q" 'key kbDel' "$yes" 'key kbIns' "$q" 'text N' 'key kbTab' 'key kbTab' 'text /n' "$q" 'key kbCtrlUp' "$esc" "$yes"
m.Execute "$FV_DESKTOP" 1 1 v t 2>"$TMP/p.err"; r=$?
PATH=$saved
if [[ $r$RESULT == 1 && ! -s $TMP/p.err && ${#FVA_Q[@]} == 0 && $__FV_VW_EOF == 0 ]]; then kt_test_pass ok; else kt_test_fail "$r$RESULT [$(<"$TMP/p.err")] ${FVA_Q[*]}"; fi

kt_test_log "015_ListCaller.sh completed"
