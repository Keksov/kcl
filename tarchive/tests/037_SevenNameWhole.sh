#!/usr/bin/env bash
# SevenNameWhole - renameJob, renamed and verify with the 7-Zip that is here, for a zip: files, folders, names of all sorts,
# what stays by its bytes. More: 040_SevenNameMore. The times: 038_SevenNameTimes.
source "$(dirname "${BASH_SOURCE[0]}")/tar_testlib.sh"
t_init SevenNameWhole "$0" "$@"
source "$(dirname "${BASH_SOURCE[0]}")/../../ttreecmp/ttreecmp.sh"
cd "$TMP" || exit 1
mkdir -p l out
L=$TMP/l

if tool 7z "all of it"; then
kt_test_log "7-Zip: $HOW ${__TAR_7Z[path]}, times: [${__TAR_7Z[time]}]"

T=1782907202
xut $T; UT=$R; xnt $T; NT=$R; les 2 $(( 0x9999 )) 2 3; ODD=$R'\001\002\003'
zinit
ze a d=aa; ze b d=bb os=3 mode=104711; ze d/ os=3 mode=40711; ze d/f d=df "x=$NT"; ze d/none/; ze d/s/x os=3 mode=100600 d=dsx; ze dd d=dd; ze d.x d=dx
ze v/w/y d=vwy; ze keep d=k "x=$UT$ODD" "xl=$ODD" c=remark; ze 'é я' fl=2048 d=e; ze "a'b;\$&[x]" d=q; ze sl os=3 mode=120777 d=a; ze home/z d=z
ze 'st*r?' d=5; ze 'end. ' d=6; ze behind dd=1 d=behind
zend c='the remark' > z.zip

kt_test_section "037: a zip"
renOk "a file" z.zip a z; has z aa
renOk "a file with its rights" z.zip b 'ü ё'; has 'ü ё' bb
renOk "a folder: nothing beside it" z.zip d k; is "... so many" "${#B_name[@]}" "${#A_name[@]}"; has k/s/x dsx
renOk "a folder without an entry" z.zip v/w v/q; has v/q/y vwy
renOk "into a folder" z.zip a d/s/a; has d/s/a aa
renOk "... a folder, into one that is not there" z.zip d n/m/d; has n/m/d/f df
renOk "out of its folder" z.zip d/f f; renOk "to a name that begins with its own" z.zip d dd2; renOk "in other letters" z.zip d D; renOk "... a file" z.zip dd DD
renOk "a name with odd signs" z.zip "a'b;\$&[x]" "-x,@'\$()"; renOk "to an odd one" z.zip 'é я' "[é]'; b"; renOk "a link" z.zip sl k
ren z.zip behind k; kt_test_start "sizes behind the data: right, or a failure"; case $R in "0 0 0 "*[0-9]|"2 "*) kt_test_pass "$R" ;; *) kt_test_fail "$R" ;; esac
fi
kt_test_log "037_SevenNameWhole.sh completed"
