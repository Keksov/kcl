#!/usr/bin/env bash
# 039_LongNames.sh - names of more than 255 bytes in UTF-8 in a panel (127
# Cyrillic letters are 254). NTFS, APFS and exFAT hold them, ext4 and UFS do not (one
# SKIP there). The Windows runtimes cut such a name to 255 bytes and can open
# nothing by it; the panel shows the entry all the same:
#   * a full listing and a quick one: every entry, folders as folders, the
#     sizes and dates of the files, of two whose names are the same when cut too;
#   * the totals of the marks, a sort by size and by time;
#   * one folder with such a name does not make a large listing a full read;
#   * the rows on the screen, without and with idle ticks;
#   * Enter, F5, F6, F8 on such rows (Windows): a refusal with the reason, every
#     file is there afterwards; elsewhere Enter goes in;
#   * a name of 255 bytes that is really gone is told as gone.

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fm_testlib.sh"
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fm_navlib.sh"
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/../../tdirectory/tests/longname_helper.sh"
fm_init "$(basename "$0" .sh)" "$@"
fmn_init
TMP=$FVW_TMP
S=$TMP/ln/long T=$TMP/to
yes() { kt_test_start "$1"; if [[ $2 == 0 ]]; then kt_test_pass ok; else kt_test_fail "$3"; fi; }
mkdir -p "$TMP/ln" "$T"
if ! ln_tree "$S"; then
    kt_test_start "names of more than 255 bytes"; kt_test_pass "SKIP: ENV no such names on this file system"
    kt_test_log "039_LongNames.sh completed"
    exit 0
fi
GLOBSORT=
# the listing of panel 0 in display order: MARK SIZE, a time as +
rows() {
    local i e
    REPLY=''
    for i in "${!__FMFV_0_ord[@]}"; do
        e=${__FMFV_0_ord[i]}
        case ${__FMFV_0_name[e]} in D*) REPLY+=D ;; a*) REPLY+=a ;; ..) continue ;; e|short) REPLY+=${__FMFV_0_name[e]} ;; *) REPLY+=x ;; esac
        REPLY+=:${__FMFV_0_kind[e]}:
        if [[ ${__FMFV_0_kind[e]} == f ]]; then REPLY+=${__FMFV_0_size[e]}${__FMFV_0_mtime[e]:++}; fi
        REPLY+=' '
    done
}
all='D:d: e:d: a:f:5+ a:f:7+ short:f:10+ x:f:3+ '
tot() { REPLY="${__FV_FM_MCN[0]}/${__FV_FM_MSZ[0]}"; }
QUICK=0
tdirectory.entriesBegin "$TMP" Q; if tdirectory.entriesKinds Q; then QUICK=1; fi

kt_test_section "039: the listing"
for l in 0 1; do
    if (( l > QUICK )); then continue; fi
    t='a full read'; if (( l )); then t='a quick listing'; fi
    __FV_FM_LAZ=$l
    fv.fm._load 0 "$S"; r=$?; rows; a=$REPLY
    if (( l )); then
        yes "$t: every entry, the folders as folders, no file looked at" "$([[ $r == 0 && ${__FV_FM_LZ[0]} == 1 && $a == 'D:d: e:d: a:f: a:f: short:f: x:f: ' ]]; echo $?)" "rc $r ${__FV_FM_LZ[0]} [$a]"
        fv.fm._det 0 "${!__FMFV_0_name[@]}"; rows; a=$REPLY
    fi
    yes "$t: the sizes and the dates of all files" "$([[ $r == 0 && ${__FV_FM_LZ[0]} == "$l" && $a == "$all" ]]; echo $?)" "rc $r ${__FV_FM_LZ[0]} [$a]"
    fv.fm._load 0 "$S"
    fv.fm._markAt 0 3 1; tot; a=$REPLY; fv.fm._markAt 0 4 1; tot; a+=" $REPLY"; fv.fm._markAt 0 3 0; tot; a+=" $REPLY"
    yes "$t: the marks' totals" "$([[ $a == '1/5 2/12 1/7' ]]; echo $?)" "[$a]"
    fv.fm._markAll 0 0; fv.fm._load 0 "$S"; fv.fm._markAll 0 1; tot; a=$REPLY; fv.fm._markAll 0 0
    # (the files alone: a folder has a size of its own where it can be read)
    fv.fm._load 0 "$S"; fv.fm._set 0 sort size; rows; a+=" ${REPLY#*:d: *:d: }"
    # (read again in that order)
    fv.fm._refresh 0; rows; a+="${REPLY#*:d: *:d: }"
    __FV_FM_SORT[0]=mtime; fv.fm._load 0 "$S"; b=''
    for i in "${__FMFV_0_ord[@]}"; do if [[ ${__FMFV_0_kind[i]} == f ]]; then b+=${__FMFV_0_mtime[i]:++}; fi; done
    __FV_FM_SORT[0]=name
    w='x:f:3+ a:f:5+ a:f:7+ short:f:10+ '
    yes "$t: all marked, sorted by size, read again so, by time" "$([[ $a == "6/25 $w$w" && $b == ++++ ]]; echo $?)" "[$a] [$b]"
done
__FV_FM_LAZ=''
if (( __TPATH_IS_WINDOWS && QUICK )); then
    for (( i = 0; i < 70; i++ )); do : > "$S/p$i"; done
    STN=0
    eval "t_es_$(declare -f tdirectory.entriesStat)"
    tdirectory.entriesStat() { STN=$(( STN + 1 )); t_es_tdirectory.entriesStat "$@"; }
    fv.fm._load 0 "$S"
    k=''; for i in "${__FMFV_0_ord[@]}"; do if [[ ${__FMFV_0_name[i]} == [Da]* ]]; then k+=${__FMFV_0_kind[i]}; fi; done
    yes "a folder of 76 entries, one of them a folder with such a name: a quick listing still" "$([[ ${__FV_FM_LZ[0]} == 1 && $STN == 0 && ${#__FMFV_0_name[@]} == 77 && $k == dff ]]; echo $?)" "${__FV_FM_LZ[0]} stat $STN n ${#__FMFV_0_name[@]} [$k]"
    unset -f tdirectory.entriesStat; eval "$(declare -f t_es_tdirectory.entriesStat | sed '1s/^t_es_//')"
    rm -f -- "$S"/p*
fi

kt_test_section "039: the screen and the keys"
DIRS=("$S" "$T")
HK[kbF12]='SN_=$(( ${SN_:-0} + 1 )); cp -- "$TMP/fm.out" "$TMP/z.$SN_"; dump "$TMP/d.$SN_"; printf "%s\0" "${__FV_FM_EM[@]}" > "$TMP/em.$SN_"'
# (the size column of the first six rows)
sizes() { local y; fm_screen "$1" 80 24; REPLY=''; for y in 3 4 5 6 7 8; do REPLY+="${FM_ROW[y]:15:7}|"; done; }
count() { tdirectory.getStatistics C "$S" >/dev/null; REPLY="${C_files} ${C_dirs} ${C_size} ${C_partial}"; }
rm -f -- "$TMP"/z.*
go f12
fm_screen "$TMP/z.1" 80 24
# (a wide character is a cell and a blank one here: the marks and the first letters)
a=''; for y in 3 4 5 6 7 8; do a+="${FM_ROW[y]:1:2}|"; done
b=''; for y in 3 4 5 6 7 8; do b+="$(sed 's/^[^│]*│ *\([^│ ]*\) *│.*/\1/' <<< "${FM_ROW[y]}")|"; done
yes "the rows: a folder's mark on the folder, the sizes of the files" "$([[ $FM_RC == 0 && -z $FM_ERR && $a == '/D|/e| a| a| s| 漢|' && $b == '<DIR>|<DIR>|5|7|10|3|' ]]; echo $?)" "rc $FM_RC [$FM_ERR] [$a] [$b]"
count; n0=$REPLY
yes "the tree before the keys: 7 files, 4 folders, 51 bytes" "$([[ $n0 == '7 4 51 0' ]]; echo $?)" "[$n0]"
if (( __TPATH_IS_WINDOWS )); then
    eval "t_ms_$(declare -f fv.fm._msg)"
    fv.fm._msg() { printf '%s|' "$@" >> "$TMP/msg"; t_ms_fv.fm._msg "$@"; }
    go down enter enter f12; REPLY=$(<"$TMP/msg"); getd "$TMP/d.1"
    yes "Enter on the folder: a box with the reason, the panel stays" "$([[ $FM_RC == 0 && $REPLY == "Cannot read folder %s: %s|$S/D漢"*'|its name is too long|' && ${DUMP[0]} == "$S" ]]; echo $?)" "rc $FM_RC [$REPLY] [${DUMP[0]-}]"
    # (the last Esc closes the Errors box)
    E=raw:$'\e[27u'
    for q in "F8, Yes, on a file/down down down f8 raw:y $E f12" "F8, Yes, Yes, on the folder/down f8 raw:y raw:y $E f12" \
        "F5 on a file/down down down f5 enter $E f12" "F5 on the folder/down f5 enter $E f12" \
        "F6 on a file/down down down f6 enter $E f12" "F6 on the folder/down f6 enter $E f12"; do
        rm -f -- "$TMP"/em.*
        IFS=' ' read -r -a k <<< "${q#*/}"
        go "${k[@]}"
        mapfile -d '' -t m < "$TMP/em.1"
        count; b=$(ls -A "$T")
        yes "${q%%/*}: refused with the reason, nothing changed" "$([[ $FM_RC == 0 && ${#m[@]} == 1 && ${m[0]} == 'its name is too long' && $REPLY == "$n0" && -z $b ]]; echo $?)" "rc $FM_RC [${m[*]-}] [$REPLY] to [$b]"
    done
    # (the two are one path: told once. The engine itself: a copy that runs has a box, which takes keys typed ahead)
    fv.fm._load 0 "$S"; it=()
    for i in "${!__FMFV_0_name[@]}"; do if [[ ${__FMFV_0_name[i]} == a* || ${__FMFV_0_name[i]} == short ]]; then it+=("$S/${__FMFV_0_name[i]}"); fi; done
    fv.fm.copyItems it "$T" >/dev/null; m=("${__FV_FM_EM[@]}"); count; b=$(ls -A "$T")
    yes "F5's engine on them and a file with a short name: that one is copied, the others told" "$([[ ${#it[@]} == 3 && ${#m[@]} == 1 && ${m[0]} == 'its name is too long' && $REPLY == "$n0" && $b == short ]]; echo $?)" "${#it[@]} [${m[*]-}] [$REPLY] to [$b]"
else
    go down enter f12; getd "$TMP/d.1"
    yes "Enter on the folder goes in" "$([[ $FM_RC == 0 && ${DUMP[0]} == "$S/D$LN_90" ]]; echo $?)" "rc $FM_RC [${DUMP[0]-}]"
fi

kt_test_section "039: the reason"
e=''
if fv.fm._tooLong "$S/$LN_85"; then e+=' there'; fi
if fv.fm._tooLong "$S/${LN_85//漢/字}"; then e+=' gone'; fi
if fv.fm._tooLong "$S/short" || fv.fm._tooLong "$S/no"; then e+=' short'; fi
fv.fm._delWhy gone "$S/${LN_85//漢/字}"; if [[ $REPLY != 'it is no longer there' ]]; then e+=" [$REPLY]"; fi
yes "a name of 255 bytes that can be opened, or is gone, is not one" "$([[ -z $e ]]; echo $?)" "$e"

ln_remove "$S"
kt_test_log "039_LongNames.sh completed"
