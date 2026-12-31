#!/usr/bin/env bash
# 059_PluginSource.sh - the file a plugin stands on, by kfm's keys (stage P2b;
# plan docs/dev/fm/plugins/PLAN.md §3.4): while the plugin is open in the other
# panel, F8, F6 and Shift+F6 on the file, or a folder above it, are one box and
# no question; F5 onto it is refused; F4 on it and F5 of it go on. After
# the plugin is left, and a Source that is not taken: 062_PluginSourceLeft.sh.
# The engines: ../fileops/tests/061_Source.sh.

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fm_testlib.sh"
fm_init "$(basename "$0" .sh)" "$@"
source "$FM_TESTS_DIR/fm_steplib.sh"
source "$FM_TESTS_DIR/fm_pluglib.sh"
source "$FM_TESTS_DIR/fm_tstlib.sh"
source "$FM_TESTS_DIR/fm_srclib.sh"

kt_test_section "059: the order of the calls"
op "$X/a.zip"
go "${OP[@]}" "$ROWSNOW"
ok 'Open, Source, Read, Title; rows while it is open' '[[ $CALLS == "Open1 x|Src1|Read1 x|Title1 x|Close1|" && $ROWSN -gt 0 && -z $Q ]]'

kt_test_section "059: F5 towards a file of the open one's name"
op "$X/t/a.zip"
go "${OP[@]}" "$(f0 a.zip)" 'key kbF5' "type $X/t" "$ENTER" 'wait x' 'snap b' "$ESC"
box b || :
ok 'that file alone: no question, the list box at once, the file as it was' \
    '[[ $STARTED != *ask* && $ERRS == "a.zip=$TOPEN|" && ${BR[*]} == *a.zip* ]] && cont "$X/t/a.zip" OLD'
go "${NOSRC[@]}" "$(f0 a.zip)" 'key kbF5' "type $X/t" "$ENTER" 'wait x'
ok '… without the Source: asked, replaced' '[[ $STARTED == *ask* && -z $ERRS$Q ]] && cont "$X/t/a.zip" ZIP'
op "$X/t/a.zip"
go "${OP[@]}" "$(f0 a.zip)" 'key kbIns' 'key kbIns' 'key kbIns' 'key kbF5' "type $X/t" "$ENTER" 'wait x' 'snap b' "$ESC"
ok 'three marked: the question says 2, Overwrite all: two replaced, one listed' \
    '[[ $STARTED == *"ask 2 "* && $ERRS == "a.zip=$TOPEN|" ]] && cont "$X/t/a.zip" OLD && cont "$X/t/b" B && cont "$X/t/c" C'

kt_test_section "059: F8, F6, Shift+F6 on the file and on a folder above it"
# one VERB NAME WHY STEP... — the box, no question, no hold, nothing moved
one() {
    local verb=$1 name=$2 why=$3 src=$4
    shift 4
    op "$src"
    go "${OP[@]}" "$(f0 "$name")" "$@"
    ok "$verb of $name: one box, no question, no hold" \
        '[[ $Q == "msg Cannot $verb $name: $why|" && -z $STARTED$ERRS ]] && cont "$X/a.zip" ZIP && cont "$X/d/e/y.zip" Y && cont "$src" "$(if [[ $src == *y.zip ]]; then printf Y; else printf ZIP; fi)"'
}
one delete a.zip "$ISOPEN" "$X/a.zip" 'key kbF8'
one delete d "$HAS" "$X/d/e/y.zip" 'key kbF8'
one move a.zip "$ISOPEN" "$X/a.zip" 'key kbF6' "type $X/t2" "$ENTER" 'wait x'
one move d "$HAS" "$X/d/e/y.zip" 'key kbF6' "type $X/t2" "$ENTER" 'wait x'
one rename a.zip "$ISOPEN" "$X/a.zip" 'cmd cmFmRename' 'type new' "$ENTER" 'wait x'
one rename d "$HAS" "$X/d/e/y.zip" 'cmd cmFmRename' 'type new' "$ENTER" 'wait x'
go "${NOSRC[@]}" "$(f0 a.zip)" 'key kbF8' 'key kbChar y' 'wait x'
ok 'without the Source: F8 removes it' '[[ -z $Q$ERRS && $STARTED == *_confirm* && ! -e $X/a.zip ]]'
go "${NOSRC[@]}" "$(f0 a.zip)" 'key kbF6' "type $X/t2" "$ENTER" 'wait x'
ok '… F6 moves it' '[[ -z $Q$ERRS && ! -e $X/a.zip ]] && cont "$X/t2/a.zip" ZIP'
go "${NOSRC[@]}" "$(f0 a.zip)" 'cmd cmFmRename' 'type new' "$ENTER" 'wait x'
ok '… Shift+F6 renames it' '[[ -z $Q$ERRS && ! -e $X/a.zip ]] && cont "$X/new" ZIP'
go "${NOSRC[@]}" "$(f0 d)" 'key kbF8' 'key kbChar y' 'key kbChar y' 'wait x'
ok '… F8 removes the folder above' '[[ -z $Q$ERRS && ! -e $X/d ]]'

kt_test_section "059: several targets"
op "$X/a.zip"
go "${OP[@]}" "$(f0 a.zip)" 'key kbIns' 'key kbIns' 'key kbIns' 'key kbF8' 'key kbChar y' 'wait x' 'snap b' "$ESC"
box b || :
ok 'F8 on three marked, Yes: two gone, the open one listed' \
    '[[ -z $Q && $STARTED == *_confirm* && $ERRS == "a.zip=refused: $ISOPEN|" && ${BR[*]} == *a.zip* && ! -e $X/b && ! -e $X/c ]] && cont "$X/a.zip" ZIP'

kt_test_section "059: F4 and F5 of it"
go "${OP[@]}" "$(f0 a.zip)" 'key kbF4'
ok 'F4 on it from the other panel starts the editor' '[[ -z $Q && $EXEC == *a.zip* ]]'
go "${OP[@]}" "$(f0 a.zip)" 'key kbF5' "type $X/t2" "$ENTER" 'wait x'
ok 'F5 of it copies' '[[ -z $Q$ERRS ]] && cont "$X/t2/a.zip" ZIP && cont "$X/a.zip" ZIP'

kt_test_log "059_PluginSource.sh completed"
