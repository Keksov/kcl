#!/usr/bin/env bash
# 073_PluginCopy.sh - F5 out of a plugin's panel (archives KA2; "out of a plugin" in
# fv.fm.plug.sh): what the plugin is asked, the box and its target line, what stands in the target
# afterwards, the marks; and the folder kfm unpacks into is never on the screen and gone each
# time. What the plugin says of an entry: 074_PluginCopyWhy.sh; conflicts, Retry, a cancel, that
# folder swapped: 075_PluginCopyMore.sh. The gate: 057_Gate.sh.

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fm_testlib.sh"
fm_init "$(basename "$0" .sh)" "$@"
source "$FM_TESTS_DIR/fm_steplib.sh"
source "$FM_TESTS_DIR/fm_pluglib.sh"
source "$FM_TESTS_DIR/fm_tstlib.sh"
source "$FM_TESTS_DIR/fm_cplib.sh"

kt_test_section "073: one file"
go "${PO[@]}" "$V" "$ENTER" "$W"
k 'the box as ever, the other panel in it; the plugin is asked for that file, the target has it' \
    '[[ $CALLS == "${IN}Can1 copyout x|Get1 x zq_notes|Close1|" && $E == "" ]] && tree "zq_notes=copy of zq_notes zq_other=other zq_sub/"'
go "${PO[@]}" "$V" 'snap 1' "$ESC" "$W"
box 1; k '... its label; Esc: nothing asked, nothing made' '[[ $BT == Copy && ${BR[1]} == " Copy zq_notes to:" && $CALLS != *Get* ]] && tree "zq_other=other zq_sub/"'
go "${PO[@]}" "$V" 'type zq_sub' "$ENTER" "$W"
k 'a relative target is one of the base folder: a name there' 'tree "zq_other=other zq_sub/" && cont "$P/zq_sub" "copy of zq_notes"'
go "${PO[@]}" "$V" "type $D2/zq_sub" "$ENTER" "$W"
k 'into a folder' 'tree "zq_other=other zq_sub/ zq_sub/zq_notes=copy of zq_notes"'
go "${PO[@]}" "$V" "type $D2/x.txt" "$ENTER" "$W"
k 'a new name' 'tree "x.txt=copy of zq_notes zq_other=other zq_sub/"'
go "${PO[@]}" "$V" "type $D2/zq_other" "$ENTER" "$W" 'snap 1' 'key kbChar o' "$W"
load 1; k 'a new name that is there: the question of a copy, Overwrite all' '[[ $TXT == *"1 file exists in"* && $TXT == *Copy* ]] && tree "zq_other=copy of zq_notes zq_sub/"'
go "${PO[@]}" "$V" "type $D2/zq_other" "$ENTER" "$W" 'key kbChar s' "$W"
k '... Skip all: as it was, no box more' '[[ -z $E ]] && tree "zq_other=other zq_sub/"'
go "${PO[@]}" "$V" "type $D2/zq_other" "$ENTER" "$W" 'key kbChar a' "$W" 'snap 1' 'key kbEsc' "$W"
load 1; k '... Ask for each: `To copy`; Esc there: as it was, no box more' '[[ $TXT == *"To copy: 16 bytes"* && -z $E ]] && tree "zq_other=other zq_sub/"'

kt_test_section "073: several, and folders"
go "${PO[@]}" 'run fv.fm._markAll 0 1' "$V" 'snap 1' "$ENTER" "$W" 'run mk a'
box 1; rd m "$TMP/mk.a"
k 'three marked: the plugin gives all three at once; the marks are gone' '[[ $CALLS == *"|Get1 x zq_dir zq_notes zq_run.sh|"* && ${BR[1]} == " Copy 2 files and 1 folder to:" && $m == "0/0:" ]] &&
    tree "zq_dir=copy of zq_dir zq_notes=copy of zq_notes zq_other=other zq_run.sh=copy of zq_run.sh zq_sub/"'
FOLD="mkdir -p -- \"\$3/zq_dir/in\"; echo i > \"\$3/zq_dir/in/i\"; echo a > \"\$3/zq_dir/a\"; return 0"
D='run fv.fm._focus 0 zq_dir'
go "${PO[@]}" "$(gd "$FOLD")" "$D" "$V" "$ENTER" "$W"
k 'a folder' 'tree "zq_dir/ zq_dir/a=a zq_dir/in/ zq_dir/in/i=i zq_other=other zq_sub/"'
go "${PO[@]}" "$(gd "${FOLD%; return 0}; chmod 555 \"\$3/zq_dir/in\" \"\$3/zq_dir\"; return 0")" "run mkdir -p $D2/zq_dir/in; echo o > $D2/zq_dir/in/o" "$D" "$V" "$ENTER" "$W"
k 'a merge, out of folders nobody may write to: no question, no word of a folder that is not writable' \
    '[[ -z $E ]] && tree "zq_dir/ zq_dir/a=a zq_dir/in/ zq_dir/in/i=i zq_dir/in/o=o zq_other=other zq_sub/"'

kt_test_log "073_PluginCopy.sh completed"
