#!/usr/bin/env bash
# SevenTwice - changing a zip that has names twice, with the 7-Zip that is here: what stays, and what verify says when a second one
# comes. What the listing makes of them: 005, 008, 011; verify alone: 022_Verify.
source "$(dirname "${BASH_SOURCE[0]}")/tar_testlib.sh"
t_init SevenTwice "$0" "$@"
source "$(dirname "${BASH_SOURCE[0]}")/../../ttreecmp/ttreecmp.sh"
cd "$TMP" || exit 1
mkdir -p l out
L=$TMP/l

if tool 7z "all of it"; then
kt_test_log "7-Zip: $HOW ${__TAR_7Z[path]}"
mkdir s; Q=$(cd s && pwd -P); echo new > s/f
# del NAME...: R = the status, testJob, verify, and what is left
del() {
    local i
    O=$TMP/out/o.zip; rm -f "$O" "${L:?}"/tarchive.*; sel "$@"
    goes deleteJob c.zip A S "$L" "$O"; if [[ $R != 0 ]]; then return; fi
    whole "$O" A S '' ''; R="0 $R:"; for i in "${!B_name[@]}"; do if [[ ${B_flag[i]} != *v* ]]; then R+=" ${B_name[i]}"; fi; done
}

kt_test_section "044: twice in the archive"
zinit; ze f d=1; ze f d=22; ze d/ os=3 mode=40755; ze d/ os=3 mode=40755; ze d/f d=3; ze k d=4; ze x/f d=1; ze x/f d=2; ze x/k d=1; zend > c.zip
listing "the listing says so" c.zip $'d|t\nf|t\nk|\nx|v\nd/f|\nx/f|t\nx/k|' flag
del k; is "another one goes: they stay, and that is right" "$R" "0 0 0 6: d f d/f x/f x/k"
del f d; is "they go" "$R" "0 0 0 4: k x/f x/k"
renOk "one gets another name: all of that name" c.zip f m; renOk "... a folder" c.zip d m; renOk "... one without an entry" c.zip x m
KEEP=''; GONE=(f); bringOk "a new one in their place" c.zip '' f; GONE=(x/f); bringOk "... in a folder" c.zip x f; came "... out again" x/f s/f
# (a 7-Zip that leaves the old one, and calls that a success)
zinit; ze x/ os=3 mode=40755; ze x/f d='old\012'; ze k; zend > c.zip
# shellcheck disable=SC2016 # not here
over v; echo '[ "$1" = d ] && exit 0' > v/act; T=${KCL_7Z-}; KCL_7Z=$TMP/v/7z
GONE=(); bring c.zip x f; is "the old one is there still, of the same size: verify sees it" "${R% bytes}" "0 0 1 x/f: it is there more than once"
if [[ -n $T ]]; then KCL_7Z=$T; else unset -v KCL_7Z; fi
fi
kt_test_log "044_SevenTwice.sh completed"
