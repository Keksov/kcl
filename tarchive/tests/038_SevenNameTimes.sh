#!/usr/bin/env bash
# SevenNameTimes - what the 7-Zip that is here makes of the time of a renamed entry of a zip: DOS, Unix, NTFS, in winter and in
# summer, in two zones; and that verify takes it, by the listing of `renamed`.
source "$(dirname "${BASH_SOURCE[0]}")/tar_testlib.sh"
t_init SevenNameTimes "$0" "$@"
cd "$TMP" || exit 1
mkdir -p l out
L=$TMP/l O=$TMP/out/new.zip

if tool 7z "all of it"; then
kt_test_log "7-Zip: $HOW ${__TAR_7Z[path]}, times: [${__TAR_7Z[time]}]"
# ren NAME: it gets the name k; R = the status, what testJob and verify say
ren() {
    unset -v ${!A_*} ${!N_*}; call list t.zip A; sel "$1"
    rm -f "$O" "${L:?}"/tarchive.*; goes renameJob t.zip A "${S[0]}" k "$L" "$O"
    if [[ $R != 0 ]]; then R+=" $(<told.err)"; return; fi
    call renamed A zip "${S[0]}" k N; whole "$O" N '' '' ''; R="0 $R"
}
kt_test_section "038: times"
# J: January, U: July, both with an odd second where there is one; of DOS, of Unix and of NTFS
zinit; J=$(( (2025 - 1980) << 9 | 1 << 5 | 15 )) U=$(( (2025 - 1980) << 9 | 7 << 5 | 15 )); ze j y=$J; ze u y=$U
for i in 1736942401 1752580801 1752580802; do xut $i; ze "ut$i" "x=$R" y=$U; xnt $i; ze "nt$i" "x=$R" y=$U; done; zend > t.zip
for z in UTC0 CET-1CEST,M3.5.0,M10.5.0/3; do
    export TZ=$z
    for i in j u ut1736942401 ut1752580801 ut1752580802 nt1752580801; do
        ren $i; a=()
        if [[ $R == "0 0 "* ]]; then for n in "${!B_name[@]}"; do if [[ ${B_name[n]} == k ]]; then a=("${B_mtime[n]}"); fi; done; for n in "${!A_name[@]}"; do if [[ ${A_name[n]} == "$i" ]]; then a+=("${A_mtime[n]}"); fi; done; fi
        x="$R, $(( ${a[0]-0} - ${a[1]-0} )) s later"
        # (what a 7-Zip up to 21.07, and p7zip, makes of a time of Unix in a zone with a summer is only shown)
        if [[ $i == ut* && ${__TAR_7Z[time]} != zone && $z != UTC0 || -z ${__TAR_7Z[time]} ]]; then kt_test_start "$z, $i: shown"; case $R in "0 0 0 8"|"0 0 1 k: another time") kt_test_pass "$x" ;; *) kt_test_fail "$x" ;; esac
        else kt_test_log "$z, $i: $x"; is "$z, $i" "$R" "0 0 0 8"; fi
    done
    unset -v TZ
done
kt_test_section "038: no time at all"
# (the time of DOS is 0, which is no day: Go's archive/zip writes that)
zinit; ze q; ze j y=0 t=0; ze o/ os=3 mode=40755 y=0 t=0; ze o/x y=0 t=0; ze bad y=$(( 45 << 9 | 13 << 5 | 1 )); zend > t.zip
for i in j o bad; do
    ren $i; x=''; if [[ $R == "0 0 "* ]]; then for n in "${!B_name[@]}"; do case ${B_name[n]} in k|k/*) x+=" [${B_mtime[n]}]" ;; esac; done; fi
    if [[ $HOW == native ]]; then kt_test_log "$i:$x"; is "$i" "$R" "0 0 0 5"
    # (what the others make of it is only shown)
    else kt_test_start "$i: shown"; case $R in "0 0 0 5"|"0 0 1 k: another time"|"0 0 1 k/x: another time") kt_test_pass "$R,$x" ;; *) kt_test_fail "$R,$x" ;; esac; fi
done
call list t.zip A; for i in "${!A_name[@]}"; do if [[ ${A_name[i]} != q ]]; then x=${A_mtime[i]}; if [[ $HOW == native ]]; then is "... before: ${A_name[i]}" "$x" ''; else kt_test_log "before: ${A_name[i]} [$x]"; fi; fi; done
fi
kt_test_log "038_SevenNameTimes.sh completed"
