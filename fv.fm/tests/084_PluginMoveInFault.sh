#!/usr/bin/env bash
# 084_PluginMoveInFault.sh - F6 from a folder into a plugin's panel, with the tests' plugin: a source that has
# changed since it was looked at stays, an Esc, and what is refused before the plugin is asked. The rest: 083_PluginMoveIn.sh.
# Everything is below $TMP.

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fm_testlib.sh"
fm_init "$(basename "$0" .sh)" "$@"
source "$FM_TESTS_DIR/fm_steplib.sh"
source "$FM_TESTS_DIR/fm_pluglib.sh"
source "$FM_TESTS_DIR/fm_tstlib.sh"
source "$FM_TESTS_DIR/fm_cplib.sh"
source "$FM_TESTS_DIR/fm_mvinlib.sh"

kt_test_section "084: changed meanwhile"
LEFT_="a part of the source is left: it changed or came during the move, or could not be deleted"
pt "$(pd 'echo OTHER > "$D2/zq_other"; echo IN > "$D2/zq_sub/in"')" "${F6E[@]}"
k 'written to, the size is the same: that file stays, and is told' \
    '[[ $E == "Moved 2 zq_sub=$NOW$LEFT_|zq_other=${NOW}source kept: it changed during the move, or could not be deleted|;" ]] && tree "a.zip=zip zq_other=OTHER zq_sub/ zq_sub/in=IN"'
pt "$(pd 'echo new > "$D2/zq_sub/new"')" "${F6E[@]}"
k 'a file came into the folder: all of it stays, the other source goes' \
    '[[ $E == "Moved 2 zq_sub=${NOW}source kept: it changed during the move|;" ]] && tree "a.zip=zip zq_sub/ zq_sub/d=d zq_sub/in=in zq_sub/new=new"'
pt "$(pd 'mv "$D2/zq_sub" "$D2/was"; mkdir "$D2/zq_sub"; echo x > "$D2/zq_sub/in"; rm -f -- "$D2/zq_other"')" "${F6E[@]}"
k 'another folder in its place stays; one that is gone by itself is no fault' \
    '[[ $E == "Moved 2 zq_sub=${NOW}source kept: it changed during the move|;" ]] && tree "a.zip=zip was/ was/d=d was/in=in zq_sub/ zq_sub/in=x"'
pt 'run eval "t_r_$(declare -f fv.fm._mvRmd)"; fv.fm._mvRmd() { tjob.cancel; t_r_fv.fm._mvRmd; }' "${F6E[@]}"
k 'Esc while they are deleted: what is left is told' '[[ $E == "Moved 2 zq_sub=${NOW}the source may be deleted in part (cancelled)|"*";" && $CALLS == "$PUT|$AGAIN" && -d $D2/zq_sub ]]'

kt_test_section "084: refused before the plugin is asked"
ONE=('run fv.fm._focus 1 zq_sub')
PRE_=('key kbTab')
FX_DO='mkfifo "$D2/zq_sub/p"'
pt "${ONE[@]}" "${F6_[@]}"
k 'a pipe in a folder' '[[ $CALLS == "$CI" && $Q == "msg Cannot move zq_sub to /a.zip/docs: p: a pipe, a socket or a device does not come out of an archive again|" && -p $D2/zq_sub/p && -f $D2/zq_sub/in ]]'
FX_DO='ln "$D2/a.zip" "$D2/zz"; ln "$D2/zq_sub/in" "$D2/zq_sub/two"; ln "$D2/zq_sub/in" "$D2/third"'
pt 'run fv.fm._focus 1 a.zip' "${F6_[@]}" 'run fv.fm._focus 1 zz' "${F6_[@]}" 'run fv.fm._focus 1 zq_other; export KFM_JAIL=$P' "${F6_[@]}" 'run unset KFM_JAIL' "${ONE[@]}" "${F6_[@]}"
k 'its own file, another name of it, a source outside the jail; a file with more names: these two go' \
    '[[ $Q == *"Cannot move a.zip: "*"|msg Cannot move zz: "*"|msg Cannot move zq_other to /a.zip/docs: it is outside the jail (KFM_JAIL)|" && $CALLS == "$CI${CI}Put1 x @ zq_sub|$AGAIN" ]] && tree "a.zip=zip third=in zq_other=other zz=zip"'
FX_DO='MSYS=winsymlinks:nativestrict CYGWIN=winsymlinks:native ln -s zq_sub "$D2/l" 2>/dev/null || :'
pt 'run fv.fm._focus 1 l' "${F6_[@]}"
if [[ $CALLS != *"@ l|"* ]]; then kt_test_start 'a link goes, what it leads to stays'; kt_test_pass 'SKIP: no link can be made here'
else k 'a link goes, what it leads to stays' '[[ $CALLS == "${CI}Put1 x @ l|$AGAIN" && -z $Q$E ]] && tree "$ALL"'; fi
if (( WIN || ! EUID )); then kt_test_start 'a folder in it nobody may write to'; kt_test_pass 'SKIP: everybody may here'
else
FX_DO='mkdir "$D2/zq_sub/ro"; echo r > "$D2/zq_sub/ro/r"; chmod 555 "$D2/zq_sub/ro"'
pt "${ONE[@]}" "${F6_[@]}" 'run chmod 755 "$D2/zq_sub/ro"'
k 'a folder in it nobody may write to' '[[ $CALLS == "$CI" && $Q == "msg Cannot move zq_sub to /a.zip/docs: a folder in it is not writable|" && -f $D2/zq_sub/ro/r ]]'
fi
kt_test_log "084_PluginMoveInFault.sh completed"
