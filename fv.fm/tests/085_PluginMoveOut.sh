#!/usr/bin/env bash
# 085_PluginMoveOut.sh - F6 out of a plugin's panel into a folder, with the tests' plugin (fm_tstplug.sh): one `Remove` of the
# entries that are whole in the target, and of no other one. Everything is below $TMP. F5: 073_PluginCopy.sh to
# 075_PluginCopyMore.sh; what stops it: 086_PluginMoveOutFault.sh; real archives: fv.fmarc/tests/043_MoveOut.sh.

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fm_testlib.sh"
fm_init "$(basename "$0" .sh)" "$@"
source "$FM_TESTS_DIR/fm_steplib.sh"
source "$FM_TESTS_DIR/fm_pluglib.sh"
source "$FM_TESTS_DIR/fm_tstlib.sh"
source "$FM_TESTS_DIR/fm_cplib.sh"
source "$FM_TESTS_DIR/fm_mvoutlib.sh"

kt_test_section "085: whole, and gone from there"
mo "${F6_[@]}"
k 'one file: no panel is read before it is removed' '[[ $CALLS == "$CO zq_notes [move]|Remove1 x zq_notes [moved]|$AGAIN" && -z $Q$E ]] && tree "zq_notes=copy of zq_notes $HAS"'
mo 'key kbF6' 'snap b' "type $D2/new" "$ENTER" "$W"
k 'a new name' '[[ $CALLS == "$CO zq_notes [move]|Remove1 x zq_notes [moved]|$AGAIN" && -z $Q$E ]] && tree "new=copy of zq_notes $HAS"'
asked b; k '... the box of kfm' '[[ $REPLY == *"Move zq_notes to: "* ]]'
mo "$(gd "$FOLD")" "run mkdir -p $D2/zq_dir/in; echo o > $D2/zq_dir/in/o" "$ALL3" "${F6_[@]}" 'run mk a'
rd m "$TMP/mk.a"
k 'three, a folder comes to one that is there' '[[ $CALLS == "$CO zq_dir zq_notes zq_run.sh [move]|Remove1 x zq_dir|zq_notes|zq_run.sh [moved]|$AGAIN" && $m == "0/0:" && -z $Q$E ]] &&
    tree "zq_dir/ zq_dir/a=a zq_dir/in/ zq_dir/in/i=i zq_dir/in/o=o zq_notes=n $HR=r zq_sub/"'

kt_test_section "085: what is not whole stays there"
mo "$(gd "$FOLD0"'__tw[0]="?1 missing: b"; __tw[1]="without 1 entry: x"; return 0')" "$ALL3" "${F6_[@]}" "$Y" "$W" "$ESC" "$W"
k 'a WHY: a file is not placed; a folder with a `?` is, after a Yes; both stay' \
    '[[ $CALLS == "$CO zq_dir zq_notes zq_run.sh [move]|Remove1 x zq_run.sh [moved]|$AGAIN" && $E == "Copied 3 "*"zq_dir=1 missing: b|"* && $E == *"zq_notes=without 1 entry: x|"* && ! -e $D2/zq_notes && -f $D2/zq_dir/a ]]'
mo "$(gd "$FOLD0"'__tw[0]="without 1 entry: x"; return 0')" "$ALL3" "${F6_[@]}" "$ESC" "$W" 'run mk a'
rd m "$TMP/mk.a"
k 'a folder that lacks something, without a `?`' '[[ $CALLS == *"|Remove1 x zq_notes|zq_run.sh [moved]|$AGAIN" && -f $D2/zq_dir/a && $E == "Copied 3 zq_dir=without 1 entry: x| retry;" && $m == "1/1:zq_dir " ]]'
mo "run echo old > $D2/zq_notes" "$ALL3" "${F6_[@]}" 'key kbChar s' "$W"
k 'skipped' '[[ $CALLS == *"|Remove1 x zq_dir|zq_run.sh [moved]|$AGAIN" && -z $Q$E ]] && tree "zq_dir=copy of zq_dir zq_notes=old $HR=copy of zq_run.sh zq_sub/"'
mo "$(gd "$FOLD")" "run mkdir -p $D2/zq_dir/in; echo o > $D2/zq_dir/in/i" "$ALL3" "${F6_[@]}" 'key kbChar s' "$W"
k 'skipped deep inside a folder: all of that folder stays' '[[ $CALLS == *"|Remove1 x zq_notes|zq_run.sh [moved]|$AGAIN" && -z $Q$E ]] && tree "zq_dir/ zq_dir/a=a zq_dir/in/ zq_dir/in/i=o zq_notes=n $HR=r zq_sub/"'
mo "$(gd "$FOLD")" "run mkdir -p $D2/zq_dir/in; echo o > $D2/zq_dir/in/i" "$ALL3" "${F6_[@]}" 'key kbChar o' "$W"
k '... overwritten: it goes' '[[ $CALLS == *"|Remove1 x zq_dir|zq_notes|zq_run.sh [moved]|$AGAIN" && -z $Q$E && $(<"$D2/zq_dir/in/i") == i ]]'
kt_test_log "085_PluginMoveOut.sh completed"
