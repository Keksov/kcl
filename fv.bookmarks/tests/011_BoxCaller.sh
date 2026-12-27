#!/usr/bin/env bash
# 011_BoxCaller.sh - the boxes of `Add this ...` and the caller's shell: one body (a
# submenu from the list, a letter used twice, small and capital in UTF-8, an empty
# value, a write that fails, another session's change with each answer, odd texts) in a
# child bash under each state of 008 (fvb_statelib.sh). Wanted each time: the same
# answers, screens and files, nothing on stderr, options, IFS and locale as before; under a
# readonly LC_ALL=C (ASCII) the answers only. And: no fork before OK.

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fvb_statelib.sh"
fvbm_init "$(basename "$0" .sh)" "$@"

kt_test_section "011: the caller's state"
cat > "$TMP/part.sh" <<'BODY'
K0=kbIns E=kbEnter
k cap "$E";                                                                          ex '/a * ? [ $x' $'\xd0\x96* ?[a]'
k cap kbAltS cap kbDown kbDown "$E" cap "$E";                                          ex $'/\xff\t\n\xd0' $'b~\t\xd0\xb6 \xe4\xb8\xad'
k kbAltL "paste $CH" "$E" cap y;                                                     ex /twice t
k kbTab kbTab kbTab kbDel "$E" cap "$E" 'paste /late *' cap "$E";                        ex /v $' \xd0\x97 v '
__FV_BK_FAILMV=1; k "$E" cap "$E";                                                     ex /x X; __FV_BK_FAILMV=''
k filelist2 "$E" cap "$E";                                                             ex /y Y
k "$E" w;                                                                            ex /z Z
k kbAltS kbDown "$E" filelist2 "$E" cap "$E" cap kbEsc;                                  ex /z Z
__FV_BK_FAILMV=1; k "$E" "$E"; ex /x X; __FV_BK_FAILMV=''; k file"$PWD"/list3 "$E" t;    ex /y Y
k kbAltS;                                                                          ex /eof eof; __FV_VW_EOF=0
BODY
L=("$HEAD" item=One letter=$'\xd0\x96' value=/1 'sub=S * [' letter=s $'item=\xd0\xb1' letter=b value=/b sub= end= end= '# kept')
printf '%s\n' "${L[@]}" > "$TMP/f0"
printf '%s\n' "$HEAD" sub=New end= "${L[@]:1}" > "$TMP/f2"
printf '%s\n' "$HEAD" item=Three value=/3 > "$TMP/f3"
fvbs_base
kt_test_start "the body itself"
if [[ $a == '1<>none0|1<>none0|1<>none0|1<>none0|1<>write1|1<>changed1|1<>none0|1<>changed0|1<>write1|1<>none0|1<>none0|' && ! -s $TMP/base.err ]]; then kt_test_pass "$a"; else kt_test_fail "$a [$(<"$TMP/base.err")]"; fi
kt_test_start "... its files"
s=$(<"$TMP/base/files")
if [[ $s == *$'\nitem=\xd0\x96* ?[a]\nletter=a\nvalue=/a * ? [ $x\n'* && $s == *$'\nitem=b~%09\xd0\xb6 \xe4\xb8\xad\nletter=b\nvalue=/\xff%09%0A\xd0\nend=\nend=\n'* \
    && $s == *$'\nitem=t\nletter=\xd0\xb6\nvalue=/twice\n'* && $s == *$'\nitem= \xd0\x97 v \nletter=\xd0\xb7\nvalue=/late *\n'* ]]; then kt_test_pass ok; else kt_test_fail "$(cat -v <<< "$s")"; fi
kt_test_start "... its screens"
s=$(<"$TMP/base/screens")
if [[ $s == *'Add this pl*ce~ ═'*'║    S * ['*'║      (no name)'*'The letter '$'\xd0\xb6'' is used here already,'*'The pl*ce~ is empty.'*'could not be written.'*'has changed the'*'choose the'* ]]; then kt_test_pass ok; else kt_test_fail "$s"; fi

fvbs_states

kt_test_section "011: forks"
fvbm_app
file item=A letter=a value=/a sub=S letter=s end=
kt_test_start "without PATH the boxes work until OK, and say nothing"
saved=$PATH
PATH=''
fva_events 'key kbIns' 'key kbAltS s' 'key kbDown' 'key kbEnter' 'key kbAltL l' 'text ~' 'key kbEnter' 'key kbEsc' 'key kbEsc'
m.Execute "$FV_DESKTOP" 1 1 v t 2>"$TMP/p.err"; r=$?
PATH=$saved
if [[ $r$RESULT == 1 && ! -s $TMP/p.err && ${#FVA_Q[@]} == 0 && $__FV_VW_EOF == 0 ]]; then kt_test_pass ok; else kt_test_fail "$r$RESULT [$(<"$TMP/p.err")]"; fi

kt_test_log "011_BoxCaller.sh completed"
