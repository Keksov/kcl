#!/usr/bin/env bash
# SevenNameMore - renameJob, renamed and verify with the 7-Zip that is here: a swap, names in a zip that are none for a file, a
# 7z. The rest: 037_SevenNameWhole.
source "$(dirname "${BASH_SOURCE[0]}")/tar_testlib.sh"
t_init SevenNameMore "$0" "$@"
source "$(dirname "${BASH_SOURCE[0]}")/../../ttreecmp/ttreecmp.sh"
cd "$TMP" || exit 1
mkdir -p l out
L=$TMP/l

if tool 7z "all of it"; then
kt_test_log "7-Zip: $HOW ${__TAR_7Z[path]}, times: [${__TAR_7Z[time]}]"

kt_test_section "040: a zip"
zinit; ze a d=aa; ze b d=bb os=3 mode=104711; ze d/f d=df; zend > z.zip
# (a name between: two calls)
ren z.zip a t; cp "$O" one.zip; ren one.zip b a; r=$R; cp "$O" two.zip; ren two.zip t b; is "a swap, by three" "$r $R" "0 0 0 ${#A_name[@]} 0 0 0 ${#A_name[@]}"; has a bb; has b aa
# (names that `d` cannot be asked for: `rn` takes them as they are)
zinit; ze ./r d=r; ze b//c d=c; ze s/ os=3 mode=40755; ze q d=q; zend > dot.zip
renOk "a name with ./" dot.zip r t; has t r; renOk "a name with //" dot.zip b/c t; renOk "... it stays" dot.zip q t

kt_test_section "040: a 7z"
mkdir -p s/d/e s/none; echo a > s/a; echo f > s/d/f; echo x > s/d/e/x; N=(a d none); man M "$TMP/s/a" "$TMP/s/d" "$TMP/s/none"
O=$TMP/a.7z; rm -f "${L:?}"/tarchive.*; goes createJob 7z "$TMP/s" N "$L" "$O"; is "(an archive)" "$R" 0
renOk "a file" a.7z a 'ü ё'; has 'ü ё' a; renOk "a folder into another one" a.7z d none/k; has none/k/e/x x; renOk "a file to a new folder" a.7z d/e/x q/w; has q/w x
if [[ $HOW == p7zip ]]; then skip "beside odd names" "p7zip cannot list it"; else b64 odd.7z > names.7z; renOk "beside odd names" names.7z a_b k; fi
b64 e.7z > enc.7z; call list enc.7z A; ren enc.7z "${A_name[0]}" y; is "an encrypted one" "${R#*: 1 *: }" "it is encrypted and stays, and nobody could test the new archive without its password "
fi
kt_test_log "040_SevenNameMore.sh completed"
