#!/usr/bin/env bash
# 048_MoveInLink.sh - F6 into a zip on Windows, and a link to a folder among the sources (a junction: no right is needed for it): 7-Zip would keep
# its name only, so it is refused, and nothing is changed or deleted. What tarchive says: tarchive/tests/045_SevenLinks.sh.
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fma_testlib.sh"
fma_init "$(basename "$0" .sh)" "$@"
source "$FM_SUITE_DIR/fma_getlib.sh"
source "$FM_SUITE_DIR/fma_steplib.sh"
obj
source "$FM_SUITE_DIR/fma_chglib.sh"
source "$FM_SUITE_DIR/fma_mvlib.sh"

# junction: q/j and j in the folder of the sources, both to $TMP/real
junction() {
    local d
    for d in "$TMP/two" "$TMP/two/q"; do
        ( cd "$d" && MSYS2_ARG_CONV_EXCL='*' "$(cygpath -u "$SYSTEMROOT")/System32/cmd.exe" /c mklink /J j "$(cygpath -w "$TMP/real")" ) < /dev/null > /dev/null 2>&1
    done
    [[ -L $TMP/two/j && -L $TMP/two/q/j ]]
}
mkdir -p "$TMP/real" "$TMP/two/q"; echo in > "$TMP/real/x"
kt_test_section "048: a junction"
if ! tarchive.can zip add || [[ ${__TAR_7Z[how]-} != native ]]; then skip "a junction" "only with 7-Zip for Windows itself"
elif ! junction; then skip "a junction" "none can be made here"
else
    mka zip; fx_ zip
    INTO='mkdir q; echo o > q/o; echo a > a; junction'
    there() { [[ $SAME == 1 && -L $TMP/two/j && -L $TMP/two/q/j && $(<"$TMP/two/q/j/x") == in && $(<"$TMP/real/x") == in && -f $TMP/two/a && -f $TMP/two/q/o && -z $ERR ]]; }
    go_ 'key kbTab' 'run fv.fm._focus 1 a' 'key kbIns' 'run fv.fm._focus 1 j' 'key kbIns' "${F6_[@]}"
    kc "F6: the archive is the old one to the byte, and the link stays, and the file beside it" 'there && [[ $Q == "msg Cannot move to "*": j: 7-Zip has not kept where this link leads|" ]]'
    kt_test_log "the box: $Q"
    go_ 'run fv.fm._focus 0 docs' "$ENTER" "$W" 'key kbTab' 'run fv.fm._focus 1 q' "${F6_[@]}"
    kc "... in a folder, into a folder" 'there && [[ $Q == "msg Cannot move to "*": docs/q/j: 7-Zip has not kept where this link leads|" ]]'
    go_ 'key kbTab' 'run fv.fm._focus 1 q' 'key kbF5' "$ENTER" "$W"
    kc "F5" 'there && [[ $Q == "msg Cannot copy to "*": q/j: 7-Zip has not kept where this link leads|" ]]'
fi
rm -f "$TMP/two/j" "$TMP/two/q/j"
kt_test_log "048_MoveInLink.sh completed"
