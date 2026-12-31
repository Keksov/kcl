#!/usr/bin/env bash
# 074_PluginCopyWhy.sh - F5 out of a plugin's panel, what the plugin says of an entry (WHY of its
# `Get`): the rows of the error box and its words, the marks, the question for a `?`. The rest:
# 073_PluginCopy.sh.

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fm_testlib.sh"
fm_init "$(basename "$0" .sh)" "$@"
source "$FM_TESTS_DIR/fm_steplib.sh"
source "$FM_TESTS_DIR/fm_pluglib.sh"
source "$FM_TESTS_DIR/fm_tstlib.sh"
source "$FM_TESTS_DIR/fm_cplib.sh"

kt_test_section "074: what the plugin says of an entry"
MARKS='run fv.fm._markAll 0 1'
go "${PO[@]}" "$(gd "__tw[1]=encrypted; printf r > \"\$3/zq_run.sh\"; mkdir \"\$3/zq_dir\"; __tw[0]='without 2 entries: x'; return 0")" "$MARKS" "$V" "$ENTER" "$W" 'snap 1' "$ESC" 'run mk a'
box 1; rd m "$TMP/mk.a"
k 'one not there, a folder that lacks something: rows of the error box, and both keep their marks' \
    '[[ $E == "Copied 3 zq_dir=without 2 entries: x|zq_notes=encrypted| retry;" && $m == "2/2:zq_dir zq_notes " && $TXT == *"Copied 1 of 3; 2 failed"* ]] && tree "zq_dir/ zq_other=other zq_run.sh=r zq_sub/"'
go "${PO[@]}" "$(gd '__tw[0]=$'"'"'che\nsum'"'"'; return 0')" "$V" "$ENTER" "$W" 'snap 1' "$ESC" 'run mk a'
load 1; k 'nothing to place: the same box, without a Retry' '[[ $E == "Copied 1 zq_notes=che"?"sum|;" && $TXT == *"Copied 0 of 1; 1 failed"*"che?sum"* && $TXT != *Retry* ]] && tree "zq_other=other zq_sub/"'
go "${PO[@]}" "$(gd "__tw[0]='bad crc'; printf half > \"\$3/zq_notes\"; return 0")" "$V" "type $D2/zq_other" "$ENTER" "$W" "$ESC"
k 'a file that has a word is not placed, though it is there: never over a good one' '[[ $E == "Copied 1 zq_notes=bad crc|;" ]] && tree "zq_other=other zq_sub/"'
go "${PO[@]}" "$(gd 'return 0')" "$V" "$ENTER" "$W" "$ESC"
k 'nothing given and nothing said' '[[ $E == "Copied 1 zq_notes=the plugin did not give it|;" ]] && tree "zq_other=other zq_sub/"'
go "${PO[@]}" 'run T_GET_RC=1 T_GET=$'"'no\\nway'" "$V" "$ENTER" "$W"
k 'rc 1: a box with the reason' '[[ $Q == "msg Cannot copy from tst: no?way|" && -z $E ]] && tree "zq_other=other zq_sub/"'
go "${PO[@]}" 'run T_GET_RC=2 T_GET=no' "$(gd ': > "$3/zq_notes"')" "$V" "$ENTER" "$W"
k 'rc 2: no word' '[[ -z $E ]] && tree "zq_other=other zq_sub/"'

kt_test_section "074: a folder that may not be whole"
D='run fv.fm._focus 0 zq_dir'
BAD_F="mkdir \"\$3/zq_dir\"; echo a > \"\$3/zq_dir/a\"; __tw[0]='?check sum of zq_dir/b'; return 0"
ASK='The tool reported an error for 1 folder: check sum of zq_dir/b. Copy it all the same?'
go "${PO[@]}" "$(gd "$BAD_F")" "$D" 'key kbIns' "$V" "$ENTER" "$W" 'snap 1' "$ENTER" "$W" 'snap 2' "$ESC" 'run mk a'
box 1; asked 1; rd m "$TMP/mk.a"; load 2
k 'one question, and Enter is No: it is not there, and a row says why' '[[ $REPLY == "$ASK"*Yes*No* && $E == "Copied 1 zq_dir=check sum of zq_dir/b|;" && $m == "1/1:zq_dir " ]] && tree "zq_other=other zq_sub/"'
go "${PO[@]}" "$(gd "$BAD_F")" "$D" 'key kbIns' "$V" "$ENTER" "$W" 'key kbChar y' "$W" 'snap 2' "$ESC" 'run mk a'
rd m "$TMP/mk.a"
k 'Yes: it is there, the row all the same, and the mark stays' '[[ $E == "Copied 1 zq_dir=check sum of zq_dir/b| retry;" && $m == "1/1:zq_dir " ]] && tree "zq_dir/ zq_dir/a=a zq_other=other zq_sub/"'
go "${PO[@]}" "$(gd "$BAD_F")" "$D" "$V" "$ENTER" "$W" "$ESC" "$W"
k 'Esc: nothing placed, no box' '[[ -z $E ]] && tree "zq_other=other zq_sub/"'
TWO_F="mkdir \"\$3/zq_dir\" \"\$3/zq_run.sh\"; printf n > \"\$3/zq_notes\"; __tw=('?one.' '' '?two'); return 0"
go "${PO[@]}" "$(gd "$TWO_F")" "run mkdir -p $D2/zq_dir; echo o > $D2/zq_notes" "$MARKS" "$V" "$ENTER" "$W" 'snap 1' 'key kbChar y' "$W" 'snap 2' 'key kbChar o' "$W" "$ESC"
box 1; asked 1; load 2
k 'two of three: one question for both, before the one about a file that is there' '[[ $REPLY == "The tool reported an error for 2 folders: one. Copy them all the same?"* && $TXT == *"1 file exists in"* ]] &&
    [[ $E == "Copied 3 zq_dir=one.|zq_run.sh=two| retry;" ]] && tree "zq_dir/ zq_notes=n zq_other=other zq_run.sh/ zq_sub/"'
go "${PO[@]}" "$(gd "__tw[0]='?a file'; printf half > \"\$3/zq_notes\"; return 0")" "$V" "$ENTER" "$W" "$ESC"
k 'a `?` before a file: no question, not placed' '[[ $E == "Copied 1 zq_notes=a file|;" ]] && tree "zq_other=other zq_sub/"'

kt_test_log "074_PluginCopyWhy.sh completed"
