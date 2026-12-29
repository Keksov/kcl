#!/usr/bin/env bash
# 040_LongOps.sh - Shift+F6, F6, F5, F8 and F3 on entries whose name is longer
# than the Windows runtimes' 255 bytes (fv.fm._lg*: Windows' own programs do the
# work, by the whole name). Elsewhere such names are ordinary: one SKIP.
#   * each key on a file and on a folder, by the panel; of two rows that look alike the one
#     under the highlight is meant, also a name of 255 bytes beside a longer one;
#   * the question shows the whole name; No changes nothing; marked rows that look
#     alike are asked about one by one; a twin that came since the listing: nothing is done;
#   * a name the target has stays, and so does the item (a move, a rename, a copy); Retry;
#   * read-only files are deleted, one open in a program is not, and that is told;
#   * a link and a hidden file are refused, a folder with a link in it is copied without it;
#   * a move to another drive (the test forces that way): copied, compared, deleted; a source
#     written to meanwhile (as many bytes too) stays, one that cannot be deleted is told, as is
#     what a cancel leaves;
#   * a name that ends in a dot is refused; other letters; a network path; a mark on one of two
#     rows that look alike does not go to the other;
#   * a cancel: no staging folder stays, with such names in it too; the source is whole;
#   * KFM_JAIL; names with %, &, !, ^; F4 opens nothing.

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fm_testlib.sh"
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fm_navlib.sh"
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/../../../tdirectory/tests/longname_helper.sh"
fm_init "$(basename "$0" .sh)" "$@"
fmn_init
TMP=$FVW_TMP
S=$TMP/lo/s T=$TMP/lo/t
mkdir -p "$TMP/lo"
yes() { kt_test_start "$1"; if [[ $2 == "$3" ]]; then kt_test_pass ok; else kt_test_fail "expected [$2] got [$3]"; fi; }

# ls_ DIR — REPLY = what is in DIR by the whole names, folders first: NAME without
# the 漢, #their count, and :SIZE or / after it
ls_() {
    local i n h f=''
    local -a L_full=()
    REPLY=''
    tdirectory.entriesBegin "$1" L || { REPLY=none; return 0; }
    if (( ! ${#L_name[@]} )); then return 0; fi
    tdirectory.entriesKinds L; tdirectory.entriesSizes L; tdirectory.entriesFull L
    for i in "${!L_name[@]}"; do
        n=${L_full[i]:-${L_name[i]}} h=${n//[!漢]/}
        n=${n//漢/}${h:+#${#h}}
        if [[ ${L_kind[i]} == f ]]; then f+="$n:${L_size[i]} "; else REPLY+="$n/ "; fi
    done
    REPLY+=$f
    REPLY=${REPLY% }
}
tree() { tdirectory.getStatistics C "$1" >/dev/null; REPLY="$C_files $C_dirs $C_size $C_partial"; }
fresh() { ln_remove "$S"; ln_remove "$T"; mkdir -p "$T"; ln_tree "$S"; }
all='D#90/ e/ a#90:5 a2#90:7 short:10 #85:3'

eval "t_ae_$(declare -f fv.fm._appEvent)"
fv.fm._appEvent() {
    local t_r=0
    t_ae_fv.fm._appEvent "$@" || t_r=$?
    dump "$TMP/d.1"
    return $t_r
}
eval "t_ed_$(declare -f fv.fm._edlg)"
fv.fm._edlg() { printf '%s\0' ${__FV_FM_EM[@]+"${__FV_FM_EM[@]}"} >> "$TMP/em"; t_ed_fv.fm._edlg "$@"; }
eval "t_ms_$(declare -f fv.fm._msg)"
fv.fm._msg() { printf -- "$@" >> "$TMP/msg"; t_ms_fv.fm._msg "$@"; }
eval "t_as_$(declare -f fv.fm._ask)"
fv.fm._ask() { printf '%s|' "$2" >> "$TMP/ask"; t_as_fv.fm._ask "$@"; }
# do_ KEYS... — a run (the keys' end ends it, rc 255: the job's box would take an F10); R = the source's listing, U = the target's, ASK, MSG, ERR_ = the
# question's names, a message box, the error list; FOC the highlighted name
SF6=$'raw:\e[17;2~'
do_() {
    local -a m=()
    rm -f -- "$TMP/ask" "$TMP/msg" "$TMP/em" "$TMP/d.1"
    DIRS=("$S" "$T")
    fm_keys "$TMP/k.keys" "$@"
    fm_run HOME=/nonexistent ${RUNENV[@]+"${RUNENV[@]}"} -- --fv-keys "$TMP/k.keys" "${DIRS[@]}"
    ls_ "$S"; R=$REPLY; ls_ "$T"; U=$REPLY
    ASK='' MSG='' FOC=''
    if [[ -f $TMP/ask ]]; then ASK=$(<"$TMP/ask"); fi
    if [[ -f $TMP/msg ]]; then MSG=$(<"$TMP/msg"); fi
    if [[ -f $TMP/em ]]; then mapfile -d '' -t m < "$TMP/em"; fi
    if (( ${#m[@]} )); then printf -v ERR_ '%s|' "${m[@]}"; else ERR_=''; fi
    ERR_=${ERR_%'|'}
    if [[ $FM_RC != 255 || -n $FM_ERR ]]; then ERR_+=" rc $FM_RC [$FM_ERR]"; fi
    getd "$TMP/d.1"; FOC=${DUMP[18]-}
}

if ! ln_windows || ! fresh; then
    kt_test_start "names longer than 255 bytes"; kt_test_pass "SKIP: ENV not a Windows runtime"
else
fmt_jail "$TMP/lo"

kt_test_section "040: rename and move"
ls_ "$S"; yes "the fixture" "$all" "$REPLY"
do_ down down down "$SF6" raw:r.txt enter
yes "Shift+F6 on the first of two rows that look alike: that one, the highlight on it" "D#90/ e/ a2#90:7 r.txt:5 short:10 #85:3||r.txt" "$R|$ERR_$MSG|$FOC"
fresh; do_ down down down down "$SF6" raw:r.txt enter
yes "... on the second: that one" "D#90/ e/ a#90:5 r.txt:7 short:10 #85:3|" "$R|$ERR_$MSG"
fresh; do_ down down down "$SF6" raw:$'\e[F'x enter
yes "the box holds the whole name: one letter more at its end" "D#90/ e/ a2#90:7 ax#90:5 short:10 #85:3|" "$R|$ERR_$MSG"
fresh; do_ down "$SF6" raw:dir enter
tree "$S/dir"
yes "Shift+F6 on a folder: all it holds is there" "dir/ e/ a#90:5 a2#90:7 short:10 #85:3||2 2 24 0" "$R|$ERR_$MSG|$REPLY"
fresh; do_ down down down "$SF6" raw:short enter
yes "a name that is there: both stay" "$all|already exists in the target" "$R|$ERR_$MSG"
do_ down down down "$SF6" raw:'a?b' enter
yes "a name Windows does not allow: refused" "$all|refused: Windows allows no such name" "$R|$ERR_$MSG"
do_ down down down f6 enter
yes "F6 on a file" "D#90/ e/ a2#90:7 short:10 #85:3|a#90:5|" "$R|$U|$ERR_$MSG"
do_ down f6 enter
tree "$T"
yes "F6 on a folder" "e/ a2#90:7 short:10 #85:3|D#90/ a#90:5||3 3 29 0" "$R|$U|$ERR_$MSG|$REPLY"

kt_test_section "040: copy"
fresh; do_ down down down down f5 enter
yes "F5 on a file: the second of the two" "$all|a2#90:7|" "$R|$U|$ERR_$MSG"
do_ down f5 enter
a=$U; tree "$S"; a+="|$REPLY"; tree "$T"; a+="|$REPLY"
yes "F5 on a folder: whole, the source as it was" "$all|D#90/ a2#90:7|7 4 51 0|3 3 31 0" "$R|$a"
do_ down down down down f5 enter
yes "F5 again: the target has it, nothing is written over" "$all|already exists in the target" "$R|$ERR_$MSG"
fresh; printf 'the other' > "$T/n.txt"; do_ down down down f5 ctrl:y raw:"$T/n.txt" enter
yes "F5 to a name that is there" "n.txt:9|already exists in the target" "$U|$ERR_$MSG"
do_ down down down f5 ctrl:y raw:"$T/m.txt" enter
yes "F5 with a new, short name: an ordinary file" "m.txt:5 n.txt:9|12345|" "$U|$(<"$T/m.txt")|$ERR_$MSG"
fresh; do_ down ins ins ins ins ins ins f5 enter
a=$U; tree "$T"
yes "F5 on all, marked: every file and folder" "$all||7 4 51 0" "$a|$ERR_$MSG|$REPLY"
yes "no folder of kfm's stays" "" "$(ls -A "$S" "$T" | grep -a kfm)"

kt_test_section "040: delete"
fresh; do_ down down down down f8 raw:n
yes "F8, No: nothing; the question shows the whole name" "$all|1|" "$R|$([[ $ASK == "Delete a${LN_90}2?|" ]] && echo 1)|$ERR_$MSG"
do_ down down down down f8 raw:y
yes "F8, Yes: that one of the two" "D#90/ e/ a#90:5 short:10 #85:3|" "$R|$ERR_$MSG"
do_ down f8 raw:y raw:n
yes "F8 on a folder: asked once more, No: nothing" "D#90/ e/ a#90:5 short:10 #85:3|Delete the folder D$LN_90 with everything in it?|" "$R|${ASK#*|}"
do_ down f8 raw:y raw:y
yes "... Yes: gone with all it holds" "e/ a#90:5 short:10 #85:3|" "$R|$ERR_$MSG"
( cd "$S" && ln_cmd "$SYSTEMROOT\\System32\\attrib.exe" +r "a$LN_90" )
do_ down down f8 raw:y
yes "a read-only file: gone too" "e/ short:10 #85:3|" "$R|$ERR_$MSG"
fresh; do_ down down down ins ins ins f8 raw:y raw:n raw:y
yes "three files marked, two look alike: each of these is asked about, No to the first" "D#90/ e/ a#90:5 #85:3||Delete 3 files?|Delete a$LN_90?|Delete a${LN_90}2?|" "$R|$ERR_$MSG|$ASK"
fresh
# (cmd holds it until its stdin ends; no ping: System32 may not be on PATH. A rename tells when)
exec {hf}> >( cd "$S" && exec env LC_ALL=C.UTF-8 MSYS2_ARG_CONV_EXCL='*' "${SYSTEMROOT//\\//}/System32/cmd.exe" /d /c "(set /p x=) >> a$LN_90" >/dev/null 2>&1 )
hp=$!
for (( i = 0; i < 100; i++ )); do if ! ( cd "$S" && ln_cmd ren "a$LN_90" "a$LN_90" ); then break; fi; sleep 0.1; done
yes "(a program has the file open)" 1 "$(( i < 100 ))"
do_ down down down f8 raw:y
yes "a file open in a program: it stays, and that is told" "$all|not deleted: Windows could not do it (open in a program, no right to it, or no room?)" "$R|$ERR_"
exec {hf}>&-
wait "$hp" 2>/dev/null

kt_test_section "040: rows that look alike"
# (LN_85 has 255 bytes, so it is the cut name of LN_85 + 2 as well)
fresh; ( cd "$S" && printf 1234 > t && ln_cmd copy t "${LN_85}2" && rm -f t )
fv.fm._load 0 "$S"; a=''
for i in "${!__FMFV_0_name[@]}"; do if [[ ${__FMFV_0_name[i]} == "$LN_85" ]]; then a+=" ${__FMFV_0_size[i]}"; fi; done
yes "a name of 255 bytes and a longer one that begins so: each its size" " 3 4" "$a"
__FV_FM_LAZ=1; fv.fm._load 0 "$S"; a=${__FV_FM_LZ[0]}
fv.fm._det 0 "${!__FMFV_0_name[@]}"
for i in "${!__FMFV_0_name[@]}"; do if [[ ${__FMFV_0_name[i]} == "$LN_85" ]]; then a+=" ${__FMFV_0_size[i]}"; fi; done
__FV_FM_LAZ=''
yes "... in a quick listing too" "1 3 4" "$a"
do_ down down down down down down down f8 raw:y
yes "F8 on the longer one: not the other" "$all|" "$R|$ERR_$MSG"
( cd "$S" && printf 1234 > t && ln_cmd copy t "${LN_85}2" && rm -f t )
do_ down down down down down down f8 raw:y
yes "F8 on the short one: not the other" "D#90/ e/ a#90:5 a2#90:7 short:10 2#85:4|" "$R|$ERR_$MSG"
fresh
HK[kbF11]='( cd "$S" && printf 1 > t && ln_cmd copy t "a${LN_90}1" && rm -f t )'
for k in "f8 raw:y" "f5 enter" "f6 enter" "$SF6 raw:zz enter" f3; do
    IFS=' ' read -r -a kk <<< "$k"
    do_ down down down f11 "${kk[@]}"
    yes "one more of them came after the listing, $([[ $k == raw* ]] && echo shift+f6 || echo "${kk[0]}"): nothing done, a box" "D#90/ e/ a#90:5 a1#90:1 a2#90:7 short:10 #85:3||1" "$R|$U|$([[ $MSG == *'read the folder again'* ]] && echo 1)"
    ( cd "$S" && ln_cmd del "a${LN_90}1" )
done
HK[kbF11]=''

kt_test_section "040: links, hidden files, odd names"
fresh; mkdir "$TMP/lo/real"; echo keep > "$TMP/lo/real/f"
( cd "$S" && ln_cmd mklink /j "J$LN_90" "$(cygpath -w "$TMP/lo/real")" )
ls_ "$S"
if [[ $REPLY == *'J#90/'* ]]; then
    lg() { local i; it=(); for i in "$@"; do it+=("$S/$i"); done; }   # the engines, by the whole names
    em() { local IFS='|'; REPLY="${__FV_FM_EM[*]}"; }
    lg "J$LN_90"; kd=(f); fv.fm.delItems it "$S" kd; em; a=$REPLY
    fv.fm.copyItems it "$T"; em; a+="|$REPLY"; fv.fm.moveItems it "$T"; em; a+="|$REPLY"
    ls_ "$T"; w='a link, and its name is too long'
    yes "a link: refused by F8, F5 and F6, what it leads to is there" "$w|$w|$w||keep" "$a|$REPLY|$(<"$TMP/lo/real/f")"
    ( cd "$S" && ln_cmd rd "J$LN_90"; ln_cmd mklink /j "D$LN_90\\j" "$(cygpath -w "$TMP/lo/real")" )
    lg "D$LN_90"; fv.fm.copyItems it "$T"; em; a=$REPLY; tree "$T"
    yes "a folder with a link in it: copied without it, told" "copied without the links in it|2 3 24 0" "$a|$REPLY"
    kd=(d); fv.fm.delItems it "$S" kd; em; a=$REPLY; ls_ "$S"
    yes "... deleted: the link goes, not what it leads to" "|e/ a#90:5 a2#90:7 short:10 #85:3|keep" "$a|$REPLY|$(<"$TMP/lo/real/f")"
else
    kt_test_start "a link with such a name"; kt_test_pass "SKIP: ENV mklink /j made none"
    lg() { local i; it=(); for i in "$@"; do it+=("$S/$i"); done; }
    em() { local IFS='|'; REPLY="${__FV_FM_EM[*]}"; }
fi
fresh; ( cd "$S" && ln_cmd "$SYSTEMROOT\\System32\\attrib.exe" +h "a$LN_90" )
lg "a$LN_90"; fv.fm.copyItems it "$T"; em; a=$REPLY; ls_ "$T"; a+="|$REPLY"
kd=(f); fv.fm.delItems it "$S" kd; em; a+="|$REPLY"; ls_ "$S"
yes "a hidden file: not copied, told; deleted" "a hidden or system file, and its name is too long|||D#90/ e/ a2#90:7 short:10 #85:3" "$a|$REPLY"
o="b %PATH% ^& !x! (1) $LN_90"
( cd "$S" && ln_cmd ren "a${LN_90}2" "tmp1" && env LC_ALL=C.UTF-8 KA=tmp1 KB="\"$o\"" MSYS2_ARG_CONV_EXCL='*' MSYS2_ENV_CONV_EXCL='*' "${SYSTEMROOT//\\//}/System32/cmd.exe" /d /v:on /c 'ren !KA! !KB!' </dev/null >/dev/null )
mkdir "$T/x %OS% & !y!"
lg "$o"; fv.fm.copyItems it "$T/x %OS% & !y!"; em; a=$REPLY; ls_ "$T/x %OS% & !y!"; a+="|$REPLY"
fv.fm.delItems it "$S" kd; em; a+="|$REPLY"; ls_ "$S"
yes "%, &, !, ^ and brackets in the names: copied, deleted" "|b %PATH% ^& !x! (1) #90:7||D#90/ e/ short:10 #85:3" "$a|$REPLY"

kt_test_section "040: another drive"
sv=$__FV_FM_LGS
# (the way of a move to another drive)
XD=${sv/'if [ "$op" = mv ] && [ "$("'/'if [ "$op" = no ] && [ "$("'}
yes "(the text is changed)" 1 "$([[ $XD != "$sv" ]] && echo 1)"
# patch FROM TO — LGS = XD with FROM replaced; a FROM that is not there is a failure
patch() { __FV_FM_LGS=${XD/"$1"/"$2"}; if [[ $__FV_FM_LGS == "$XD" ]]; then yes "(patched: $1)" 1 0; fi; }
__FV_FM_LGS=$XD
fresh; lg "a${LN_90}2" "D$LN_90" short
fv.fm.moveItems it "$T"; em; a=$REPLY; ls_ "$S"; a+="|$REPLY"; ls_ "$T"; a+="|$REPLY"; tree "$T"
yes "a file, a folder and an ordinary file moved: copied, then deleted" "|e/ a#90:5 #85:3|D#90/ a2#90:7 short:10|4 3 41 0" "$a|$REPLY"
fresh; lg "a$LN_90"; fv.fm.moveItems it "$T" new.txt; em; a=$REPLY; ls_ "$S"; a+="|$REPLY"; ls_ "$T"
yes "a file moved so and renamed" "|D#90/ e/ a2#90:7 short:10 #85:3|new.txt:5" "$a|$REPLY"
kept='copied; source kept: it changed after that'
# (somebody writes to the source, as many bytes, after its copy; EDIT NAME)
edit='printf 54321 > "$1/ed"; KA="\"$d\\ed\"" KB="\"$s\""; run "copy /y /b !KA! !KB!"; "$b/rm" "$1/ed"; put "$o" "$t" || exit'
for n in '' new.txt; do
    fresh; lg "a$LN_90"; patch 'put "$o" "$t" || exit' "$edit"
    fv.fm.moveItems it "$T" $n; em; a=$REPLY; ls_ "$S"; a+="|$REPLY"; ls_ "$T"
    ( cd "$S" && ln_cmd ren "a$LN_90" now )
    yes "a file written to meanwhile, of the same size${n:+, a new name}: it stays with what was written" "$kept|$all|${n:-a#90}:5|54321" "$a|$REPLY|$(<"$S/now")"
done
# (no hard links there: exFAT)
__FV_FM_LGS=${XD//'mklink /h !KB! !KC!'/exit 1}
fresh; lg "a$LN_90"; fv.fm.moveItems it "$T" new.txt; em; a=$REPLY; ls_ "$S"; a+="|$REPLY"; ls_ "$T"
yes "a new name on a drive without hard links" "|D#90/ e/ a2#90:7 short:10 #85:3|new.txt:5" "$a|$REPLY"
fresh; lg "D$LN_90"; patch 'put "$o" "$t" || exit' 'put "$o" "$t" || exit; KA="\"$s\\in\"" KB="\"$s\\new\""; run "copy /b !KA! !KB!"'
fv.fm.moveItems it "$T"; em; a=$REPLY; tree "$T"; a+="|$REPLY"; tree "$S"
yes "a folder that got a file meanwhile: it stays, told" "$kept|2 3 24 0|8 4 62 0" "$a|$REPLY"
fresh; lg "D$LN_90"; patch 'put "$o" "$t" || exit' 'put "$o" "$t" || exit; KA="\"$s\\new\""; run "mkdir !KA!"'
fv.fm.moveItems it "$T"; em; a=$REPLY; tree "$S"
yes "... an empty folder: so too" "$kept|7 5 51 0" "$a|$REPLY"
# (deleting fails: as a file that is open in a program)
fresh; lg "D$LN_90"; patch 'zap "$s" "$k" || exit 23' 'exit 23'
fv.fm.moveItems it "$T"; em; a=$REPLY; tree "$S"
yes "the source cannot be deleted: told, both are there" "copied; the source is not deleted, or only in part (open in a program, no right to it?)|7 4 51 0" "$a|$REPLY"
# (Esc while the source is deleted)
t_tick() { if [[ -e $TMP/lo/going ]]; then rm -f "$TMP/lo/going"; CX=1; tjob.cancel; fi; }
fresh; lg "D$LN_90" "a$LN_90"; patch 'zap "$s" "$k" || exit 23' 'KA="\"$s\\in\""; run "del !KA!"; : > "$1/../going"; "$b/sleep" 5'
__FV_FM_JTICK=t_tick; fv.fm.moveItems it "$T"; r=$?; __FV_FM_JTICK=''; em; a=$REPLY; ls_ "$T"
yes "cancelled while a source is deleted: the copies are whole, told so" "3|copied; deleting the source was cancelled: a part of it may be gone|copied; source kept (cancelled)|D#90/ a#90:5" "$r|$a|$REPLY"
# (Esc right after the copy got its name)
fresh; lg "a$LN_90"; patch 'put "$o" "$t" || exit' 'put "$o" "$t" || exit; : > "$1/../going"; "$b/sleep" 5'
__FV_FM_JTICK=t_tick; fv.fm.moveItems it "$T"; r=$?; em; a="$r|$REPLY"; ls_ "$S"; a+="|$REPLY"
fresh; lg "a$LN_90"; fv.fm.copyItems it "$T"; r=$?; __FV_FM_JTICK=''; em; a+="|$r|$REPLY"; ls_ "$T"
yes "cancelled right after the copy got its name: a move says copied, a copy is done" "3|copied; source kept (cancelled)|$all|3||a#90:5" "$a|$REPLY"
rm -f "$TMP/lo/going"
__FV_FM_LGS=$sv; patch 'robo "$s" "$o" /E /L $g || exit 16' 'false || exit 16'
__FV_FM_LGS=${__FV_FM_LGS/'robo "$s" "$o" /E /L ||'/'false ||'}
fresh; lg "D$LN_90"; fv.fm.copyItems it "$T"; em; a=$REPLY; ls_ "$T"
yes "a copy that is not whole is not put in place" "not copied: the copy was not whole|" "$a|$REPLY"
yes "... and nothing of it stays" "" "$(ls -A "$T")"
__FV_FM_LGS=$sv

kt_test_section "040: other names, marks, a network path"
# (`X.` beside `X`: robocopy and `if exist` take the first for the second)
fresh; O=$(cygpath -w "$S")
( cd "$S" && MSYS2_ARG_CONV_EXCL='*' MSYS2_ENV_CONV_EXCL='*' LC_ALL=C.UTF-8 KA="\"\\\\?\\$O\\D$LN_90.\"" "${SYSTEMROOT//\\//}/System32/cmd.exe" /d /v:on /c 'mkdir !KA!' </dev/null >/dev/null )
lg "D$LN_90."; kd=(d); fv.fm.copyItems it "$T"; em; a=$REPLY; fv.fm.moveItems it "$T"; em; a+="|$REPLY"; fv.fm.delItems it "$S" kd; em; a+="|$REPLY"
w='its name is too long, and it ends in a dot or a space (or that of a folder it is in does)'
tree "$S"
yes "a folder whose name ends in a dot, beside one without: refused, both stay" "$w|$w|$w|7 5 51 0|" "$a|$REPLY|$(ls -A "$T")"
# (Windows Server's rd /s leaves it when it is told only the folder above)
( MSYS2_ARG_CONV_EXCL='*' MSYS2_ENV_CONV_EXCL='*' LC_ALL=C.UTF-8 KA="\"\\\\?\\$O\\D$LN_90.\"" "${SYSTEMROOT//\\//}/System32/cmd.exe" /d /v:on /c 'rd !KA!' </dev/null >/dev/null )
fresh; lg "a$LN_90"; fv.fm.moveItems it "$S" "A$LN_90"; em; a=$REPLY; ls_ "$S"
yes "a rename to the same name in other letters" "|D#90/ e/ A#90:5 a2#90:7 short:10 #85:3" "$a|$REPLY"
fresh; ( cd "$S" && ln_cmd "$SYSTEMROOT\\System32\\attrib.exe" +h "D$LN_90" ); lg "D$LN_90"; kd=(d)
fv.fm.copyItems it "$T"; em; a=$REPLY; fv.fm.delItems it "$S" kd; em; a+="|$REPLY"; ls_ "$S"
yes "a hidden folder: not copied, told; deleted" "a hidden or system file, and its name is too long||e/ a#90:5 a2#90:7 short:10 #85:3" "$a|$REPLY"
fresh; fv.fm._load 0 "$S"; tg=()
fv.fm._markAt 0 3 1; fv.fm._reread 0; fv.fm._targets 0 tg; a=${__FV_FM_MCN[0]}
fv.fm._markAt 0 3 1; fv.fm._markAt 0 4 1; fv.fm._reread 0; fv.fm._targets 0 tg; a+="|${__FV_FM_MCN[0]}|${tg[*]}"
yes "one of two alike marked, the folder read again: the other does not get the mark; both marked: both keep it" "0|2|1 2" "$a"
fv.fm._markAll 0 0
O=${O/:/$}; O=//localhost/${O//\\//}
if [[ -f $O/short ]]; then
    it=("$O/a$LN_90" "$O/D$LN_90"); fv.fm.copyItems it "$T"; em; a=$REPLY; ls_ "$S"; a+="|$REPLY"; ls_ "$T"
    yes "from a network path (where \`if exist FILE\\\` is true for a file): a file and a folder copied" "|$all|D#90/ a#90:5" "$a|$REPLY"
else kt_test_start "from a network path"; kt_test_pass "SKIP: ENV no //localhost/C\$ here"; fi

kt_test_section "040: Retry, a cancel, the jail"
fresh; echo x > "$T/n"; lg "a$LN_90"
fv.fm.copyItems it "$T" n; em; a=$REPLY; rm -f "$T/n"
# (as the box' Retry does, while the engine's fd is open)
tjob.hold "$T"; f=$RESULT
echo x > "$T/n"; fv.fm.copyItems it "$T" n "$__TJ_FDP/$f"; rm -f "$T/n"; fv.fm._eretry; em; a+="|$REPLY"; exec {f}<&-; ls_ "$T"
yes "Retry after the name in the target has gone: copied" "already exists in the target||n:5" "$a|$REPLY"

# (a folder of many bytes: cancelled when robocopy has made the first of it)
fresh; ( cd "$S" && head -c 6000000 /dev/zero > big && ln_cmd move big "D$LN_90\\big" )
t_tick() { if [[ -d ${__TJ_JOB[stage]-}/l0 ]]; then CX=1; tjob.cancel; fi; }
__FV_FM_LGS=${sv/'robo "$s" "$o" /E
'/'robo "$s" "$o" /E; "$b/sleep" 3
'}
CX=0; lg "D$LN_90" "a$LN_90"
__FV_FM_JTICK=t_tick; fv.fm.copyItems it "$T"; r=$?; __FV_FM_JTICK='' __FV_FM_LGS=$sv; em; a=$REPLY
tree "$S"
yes "cancelled while a folder is copied: nothing in the target, the source whole" "3|not copied (cancelled)|not copied (cancelled)||8 4 6000051 0" "$r|$a|$(ls -A "$T")|$REPLY"
fresh
fv.fm.jobNew X; fv.fm.jobStage "$T"; st=$REPLY
( cd "$st" && printf 1 > t && ln_cmd mkdir "D$LN_90" && ln_cmd copy t "D$LN_90\\a$LN_90" )
a=$(ls -A "$st" | wc -l); fv.fm.jobEnd; r=$?
yes "the staging folder goes with such names in it" "2|0|" "$((a))|$r|$(ls -A "$T")"

fmt_jail "$T"; lg "a$LN_90"; kd=(f)
fv.fm.delItems it "$S" kd; em; a=$REPLY; fv.fm.moveItems it "$T"; em; a+="|$REPLY"; ls_ "$S"
w='refused: it is outside the jail (KFM_JAIL)'
yes "outside the jail: refused" "$w|$w|$all" "$a|$REPLY"
fmt_jail "$TMP/lo"

kt_test_section "040: F3 and F4"
printf '#!/bin/sh\nprintf "%%s|" "${1##*/}" >> "%s"\ncat "$1" >> "%s"\nls -d "${1%%/*}" >> "%s"\n' "$TMP/pg" "$TMP/pg" "$TMP/pd" > "$TMP/pager"; chmod +x "$TMP/pager"
( cd "$S" && ln_cmd ren "a${LN_90}2" "a${LN_90}2.txt" )
RUNENV=("PAGER=$TMP/pager" "EDITOR=$TMP/pager" VISUAL=); rm -f "$TMP/pg" "$TMP/pd"
do_ down down down down f3
yes "F3 shows a copy of the right file, with its extension" "long-name.txt|1234567|" "$(<"$TMP/pg")|$ERR_$MSG"
d=$(<"$TMP/pd")
yes "... which is gone afterwards" "1" "$([[ -n $d && ! -e $d ]] && echo 1)"
rm -f "$TMP/pg"; do_ down down down f4
yes "F4: no editor, a box; no new file" "|1|D#90/ e/ a#90:5 a2.txt#90:7 short:10 #85:3" "$([[ -e $TMP/pg ]] && echo ran)|$([[ $MSG == 'Cannot edit a'*'its name is too long. Shift+F6'* ]] && echo 1)|$R"
RUNENV=()
fi


# ---- a batch the runner refuses (every platform) ----------------------------------
# Real engines; which names are long (fv.fm._lgIs: here those that begin with L)
# and the commands (fv.fm._lgCmd: sh ones that note `OP NAME` in LGLOG; mv ends
# 30, the source then to delete; del and src delete the file) are the test's own.
# tjob.add refuses (rc 2) the batch whose command is LGNO (`OP NAME`)
kt_test_section "040: a batch the job runner refuses"
LR=$TMP/lr LGLOG=$TMP/lr.log
mkdir -p "$LR/s" "$LR/t"
fmt_jail "$LR"
eval "t_li_$(declare -f fv.fm._lgIs)"
eval "t_lc_$(declare -f fv.fm._lgCmd)"
eval "t_ta_$(declare -f tjob.add)"
fv.fm._lgIs() { [[ ${1##*/} == L* ]]; }
fv.fm._lgCmd() {
    local -n t_c=$1
    local t_d=$3 t_n=$4
    if [ "$2" = del ]; then t_d=$4 t_n=$5; fi
    t_c=(sh -c 'echo "$1 $2" >> "$3"; case $1 in mv) exit 30 ;; del | src) rm -f -- "$4" ;; esac' kfm "$2" "$t_n" "$LGLOG" "$t_d$t_n")
}
LGNO=''
tjob.add() { if [[ -n $LGNO && " $* " == *" kfm $LGNO "* ]]; then RESULT=''; return 2; fi; t_ta_tjob.add "$@"; }
# lr_new NO — three files L0 L1 L2 in s (`it`), nothing logged, LGNO=NO
lr_new() {
    rm -f -- "$LR"/s/L? "$LR"/t/L? "$LGLOG"
    : > "$LGLOG"
    printf 0 > "$LR/s/L0"; printf 1 > "$LR/s/L1"; printf 2 > "$LR/s/L2"
    it=("$LR/s/L0" "$LR/s/L1" "$LR/s/L2")
    fv.fm.errNew
    LGNO=$1
}
# lr_got RC — REPLY = RC | the error list NAME=TEXT; | the commands run | the files left in s
lr_got() {
    local i e='' f l=''
    for i in "${!__FV_FM_EP[@]}"; do e+="${__FV_FM_EP[i]##*/}=${__FV_FM_EM[i]};"; done
    for f in "$LR"/s/L?; do if [[ -e $f ]]; then l+="${f##*/} "; fi; done
    REPLY="$1|$e|$(tr '\n' ',' < "$LGLOG")|${l% }"
}
n=$__FV_FM_LONGNM
lr_new 'mv L1'; fv.fm.moveItems it "$LR/t"; lr_got $?
yes "a move, the second item's batch refused: the source step runs for the first and third only, the second is told and stays" "0|L1=$n;|mv L0,mv L2,src L0,src L2,|L1" "$REPLY"
lr_new 'src L1'; fv.fm.moveItems it "$LR/t"; lr_got $?
yes "... the source step of the second refused: its source is kept and told" "0|L1=copied; source kept;|mv L0,mv L1,mv L2,src L0,src L2,|L1" "$REPLY"
lr_new 'cp L1'; fv.fm.copyItems it "$LR/t"; lr_got $?
yes "a copy, the second item's batch refused: told, the others copied" "0|L1=$n;|cp L0,cp L2,|L0 L1 L2" "$REPLY"
lr_new 'del L1'; kd=(f f f); fv.fm.delItems it '' kd; lr_got $?
yes "a delete, the second item's batch refused: told and not deleted, the others are" "0|L1=$n;|del L0,del L2,|L1" "$REPLY"
LGNO=''
fv.fm.errNew
eval "$(declare -f t_li_fv.fm._lgIs | sed '1s/t_li_//')"
eval "$(declare -f t_lc_fv.fm._lgCmd | sed '1s/t_lc_//')"
eval "$(declare -f t_ta_tjob.add | sed '1s/t_ta_//')"
ln_remove "$TMP/lo"
kt_test_log "040_LongOps.sh completed"
