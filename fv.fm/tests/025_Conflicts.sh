#!/usr/bin/env bash
# 025_Conflicts.sh - what a copy does with a name its target has (stage 19;
# PLAN §6.4, §6.5, FM-D4 D5 D13 D15, Q15): the engine's answers to what is there
# before it starts, with the unit loaded in this shell (mutants.sh reaches every
# assertion), on fm_copylib.sh's fixtures, fake tools and seams (J/s, J/t,
# KFM_JAIL = J, the canary outside checked last) and fm_conflictlib.sh's answers
# (ANS, ASK). The rest: 032_ConflictsLate.sh (what changes during the copy, the
# batches), 033_ConflictsUi.sh (cut short, cancel, Retry; kfm).
#   * every row of the kinds' table, for an item and inside a merge: the same
#     file, folder / folder, files, FIFOs, links of any kind, folder / link to a
#     folder; what a link names is never touched; what only T has stays;
#   * POLICY: '' and each without an application (listed as they are), all,
#     skip, older (a link on either side, the same date: skipped), a bad one;
#   * the question: its text, counts, buttons, default; one with nothing to
#     ask is not asked; Cancel: T byte for byte; each, with its two `all`; Q15's;
#   * a folder of T that is not writable, or cannot be listed; modes kept;
#   * names: T folds what S does not, a short / `.exe` name, hard links, odd
#     names, a name that is no ASCII.

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fm_testlib.sh"
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fm_navlib.sh"
fm_init "$(basename "$0" .sh)" "$@"
fmn_init
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fm_copylib.sh"
source "$FM_TESTS_DIR/fm_conflictlib.sh"   # (fm_copylib.sh changed the folder: BASH_SOURCE may be relative)

kt_test_section "025: the kinds"
fx f:a=new d:dir f:dir/in=1 f:fil=new f:f2=new d:dl f:dl/in=1 f:m/x=new f:m/y=new f:m/sub/x=new f:m/sub/deep/n=1 f:other=1
fxt f:a=old f:dir=old f:fil/keep=old f:f2=old f:dl=old f:m/x=old f:m/z=old f:m/sub/x=old f:m/sub/k=old f:only=old
all; pol all
ok "files replaced, a folder merged: x and y the new ones, z and k T's own; folder / file and file / folder refused, untouched" \
    '[[ $RC == 0 && ${#EP[@]} == 3 ]] && em "$S/dir" "$FILE" && em "$S/fil" "$FOLDER" && em "$S/dl" "$FILE" && tis a dir fil f2 dl m only other && cont "$T/a" new && cont "$T/dir" old && cont "$T/fil/keep" old && cont "$T/dl" old && cont "$T/m/x" new && cont "$T/m/y" new && cont "$T/m/z" old && cont "$T/m/sub/x" new && cont "$T/m/sub/k" old && cont "$T/m/sub/deep/n" 1 && cont "$T/only" old && clean' "$WHY"
fx f:m/x=new f:m/dir/in=1 f:m/fil=new f:m/z=new
fxt f:m/x=old f:m/dir=old f:m/fil/keep=old
all; pol all
ok "… inside a merge: 'copied without 2 entries', their reasons, the rest there" \
    '[[ $RC == 0 && ${#EP[@]} == 1 ]] && em "$S/m" "copied without 2 entries: " "dir ($FILE)" "fil ($FOLDER)" && cont "$T/m/x" new && cont "$T/m/z" new && cont "$T/m/dir" old && cont "$T/m/fil/keep" old && clean' "$WHY"
if (( LNK )); then
    fx f:a=new f:dl/in=1 f:m/a=new f:m/dl/in=1 f:m/b=new l:lk-\>a l:m/lk-\>a
    mkdir "$J/other"; printf keep > "$J/other/in"; printf keep > "$J/of"
    fxt d:m f:lk=old f:m/lk=old "l:a->$J/other" "l:dl->$J/other" "l:m/a->$J/of" "l:m/dl->$J/other"
    all; pol all
    ok "a link in T is replaced by the file, a link by a link; a folder never goes into a link to one: what the links name is untouched" \
        '[[ ${#EP[@]} == 2 ]] && em "$S/dl" "$FILE" && em "$S/m" "copied without 1 entry" "dl ($FILE)" && ! isl "$T/a" && cont "$T/a" new && ! isl "$T/m/a" && cont "$T/m/a" new && isl "$T/dl" && isl "$T/m/dl" && isl "$T/lk" && isl "$T/m/lk" && cont "$T/m/b" new && cont "$J/of" keep && cont "$J/other/in" keep && [[ ! -e $J/other/a ]] && clean' "$WHY"
    if (( DANG )); then
        fx f:a=new f:m/a=new; fxt d:m "l:a->$J/nothing" "l:m/a->$J/nothing"; all; pol ''
        ok "a link to nothing in T is there: listed" '[[ ${#EP[@]} == 2 ]] && em "$S/a" "$EXIST" && isl "$T/a" && no "$J/nothing" && clean' "$WHY"
        pol all
        ok "… and replaced when told so" '[[ ${#EP[@]} == 0 ]] && ! isl "$T/a" && cont "$T/a" new && ! isl "$T/m/a" && cont "$T/m/a" new && no "$J/nothing" && clean' "$WHY"
    fi
    fx f:x/in=1 l:d-\>x f:m/x/in=1 l:m/d-\>x; fxt f:d/keep=old f:m/d/keep=old; IT=("$S/d" "$S/m"); pol all
    ok "a source link to a folder, a real folder in T: refused, not merged, for an item and inside a merge" \
        '[[ ${#EP[@]} == 2 ]] && em "$S/d" "$FOLDER" && em "$S/m" "copied without 1 entry: d ($FOLDER)" && cont "$T/d/keep" old && no "$T/d/in" && cont "$T/m/d/keep" old && no "$T/m/d/in" && clean' "$WHY"
    fx f:a=1 f:m/a=1 f:m/b=new; mkdir "$T/m"; lnk "$S/a" "$T/a"; lnk "$S/m/a" "$T/m/a"; printf old > "$T/m/b"; all; pol all
    ok "the source itself, by a link in T: refused, for an item and inside a merge" '[[ ${#EP[@]} == 2 ]] && isl "$T/a" && isl "$T/m/a" && cont "$S/a" 1 && cont "$T/m/b" new && em "$S/m" "copied without 1 entry: a (" && clean' "$WHY"
else skip "links in the target" "no links here"; fi
fx f:a=1 f:m/a=1; mkdir "$T/m"
if ln -- "$S/m/a" "$T/m/a" 2>/dev/null && [[ $S/m/a -ef $T/m/a ]]; then
    all; pol all
    ok "… by a hard link: refused, both names whole" '[[ ${#EP[@]} == 1 ]] && em "$S/m" "a (" && cont "$S/m/a" 1 && [[ $S/m/a -ef $T/m/a ]] && cont "$T/a" 1 && clean' "$WHY"
fi
fx f:a=new f:m/a=new; fxt d:m; r=0; fmt_tree "$T" p:a p:m/a 2>/dev/null || r=$?
if (( ! r )); then
    # (MSYS2's rename refuses to replace one: listed then, the FIFO there)
    mkfifo "$TMP/pp"; : > "$TMP/pf"; PIPER=1; mv -f -- "$TMP/pf" "$TMP/pp" 2>/dev/null || PIPER=0
    all; pol all
    if (( ! PIPER )); then ok "a FIFO in T that this runtime cannot replace: listed, there as it was" '[[ ${#EP[@]} == 2 && -p $T/a && -p $T/m/a ]] && em "$S/a" "could not be replaced" && clean' "$WHY"
    else ok "a FIFO in T is replaced, not opened" '[[ ${#EP[@]} == 0 && -f $T/a && -f $T/m/a ]] && cont "$T/a" new && clean' "$WHY"; fi
else skip "a FIFO in T" "no FIFO here"; fi
fx f:d/x=new f:d/y=new; fxt f:e/x=old f:e/z=old
IT=("$S/d"); cpy IT "$T" e '' all
ok "under a new name that is a folder in T: a merge into that one" '[[ $RC == 0 && ${#EP[@]} == 0 ]] && tis e && cont "$T/e/x" new && cont "$T/e/y" new && cont "$T/e/z" old && clean' "$WHY"

fx f:a=new f:d/x=new f:n=new; fxt f:a=old f:d/y=old; all
FDP0=$__FV_FM_FDP JFD0=$__FV_FM_JFD; __FV_FM_FDP=$TMP/nofd __FV_FM_JFD=1; pol all; __FV_FM_FDP=$FDP0 __FV_FM_JFD=$JFD0
ok "T that no fd holds: no merge, nothing replaced (listed), the new one copied" '[[ ${#EP[@]} == 2 ]] && em "$S/a" "$EXIST" && em "$S/d" "$EXIST" && cont "$T/a" old && cont "$T/d/y" old && no "$T/d/x" && cont "$T/n" new && clean' "$WHY"

kt_test_section "025: the policy"
fx f:a=new f:b=new f:m/x=new f:m/y=new f:m/s/n=new; fxt f:a=old f:m/x=old f:m/s/q=old
all; pol ''; r=$RC w=1; { em "$S/a" "$EXIST" && em "$S/m" "copied without 1 entry: x ($EXIST)" && cont "$T/a" old && cont "$T/m/x" old && cont "$T/m/y" new && cont "$T/m/s/n" new && cont "$T/b" new; } || w=0
ok "'' without an application: the conflicts listed as they are, the rest copied, the folder merged" '[[ $r == 0 && $w == 1 && ${#EP[@]} == 2 ]] && clean' "$WHY"
rm -rf -- "$T"; mkdir "$T"; fxt f:a=old f:m/x=old; pol each
ok "each, without one: the same" '[[ ${#EP[@]} == 2 ]] && em "$S/a" "$EXIST" && cont "$T/m/x" old && cont "$T/m/y" new && clean' "$WHY"
rm -rf -- "$T"; mkdir "$T"; fxt f:a=old f:m/x=old f:m/s/n=old; pol skip
ok "skip: no error, 'Copied' counts the rest, T's own files as they were, the new ones there" '[[ $RC == 0 && ${#EP[@]} == 0 && "${EE[*]-}" == "Copied 2" ]] && cont "$T/a" old && cont "$T/m/x" old && cont "$T/m/s/n" old && cont "$T/m/y" new && cont "$T/b" new && clean' "${EE[*]-} $WHY"
r=''; for f in ALL 'all ' x 'all|skip' 1; do pol "$f"; r+=$RC; done
ok "a bad POLICY: rc 2, nothing done" '[[ $r == 22222 ]] && cont "$T/a" old'
fx f:new=new f:old=new f:same=new f:m/new=new f:m/old=new; fxt f:new=old f:old=old f:same=old f:m/new=old f:m/old=old
fmt_touch 200101010101 "$S/old" "$S/m/old" "$T/new" "$T/m/new"; touch -r "$S/same" -- "$T/same"; fmt_manifest "$S" SB
all; pol older
ok "older: only where the source is strictly newer" '[[ $RC == 0 && ${#EP[@]} == 0 && "${EE[*]-}" == "Copied 2" ]] && cont "$T/new" new && cont "$T/m/new" new && cont "$T/old" old && cont "$T/m/old" old && cont "$T/same" old && clean' "${EE[*]-} $WHY"
if (( LNK )); then
    fx f:a=new f:t=1 l:lk-\>t; printf k > "$J/of"; fxt f:lk=old "l:a->$J/of"; fmt_touch 200101010101 "$J/of" "$T/lk"
    IT=("$S/a" "$S/lk"); pol older
    ok "… a link on either side: skipped" '[[ ${#EP[@]} == 0 ]] && isl "$T/a" && cont "$T/lk" old && ! isl "$T/lk" && cont "$J/of" k && clean' "$WHY"
fi

kt_test_section "025: the question"
fx f:a=new f:b=1 f:c=1 f:m/x=new f:m/y=1; fxt f:a=old f:m/x=old; all; asks 2
nm=$T; if (( ${#nm} > 100 )); then nm=''; fi; cnt 2 5
ok "one question: '$REPLY exist in T (1 inside folder m):', Skip all the default of five" \
    '[[ ${#ASK[@]} == 1 && ${ASK[0]} == "$REPLY exist in "*"$nm"*" (1 inside folder m): 2 ~O~verwrite all ~S~kip all Overwrite o~l~der ~A~sk for each ~C~ancel" ]] && [[ $RC == 0 && ${#EP[@]} == 0 ]] && cont "$T/a" old && cont "$T/m/x" old && cont "$T/m/y" 1 && cont "$T/b" 1 && clean' "${ASK[*]-} $WHY"
rm -rf -- "$T"; mkdir "$T"; fxt f:a=old f:m/x=old; asks 1
ok "… Overwrite all" '[[ ${#ASK[@]} == 1 && ${#EP[@]} == 0 ]] && cont "$T/a" new && cont "$T/m/x" new && clean' "$WHY"
for f in 5 ''; do
    rm -rf -- "$T"; mkdir "$T"; fxt f:a=old f:m/x=old; asks "$f"
    ok "… ${f:+Cancel}${f:-Esc}: rc 1, T as it was, every item 'not copied (cancelled)', no error box" '[[ $RC == 1 && ${#EP[@]} == 4 && ${EM[0]} == "not copied (cancelled)" && ${#EE[@]} == 0 ]] && was && clean' "${EE[*]-} $WHY"
done
rm -rf -- "$T"; mkdir "$T"; fxt f:a=old f:m/x=old; asks 4 1 5
ok "… Ask for each, Cancel at the second: the same, no error box" '[[ $RC == 1 && ${#ASK[@]} == 3 && ${#EP[@]} == 4 && ${#EE[@]} == 0 ]] && was && clean' "${EE[*]-} $WHY"
rm -rf -- "$T"; mkdir "$T"; fxt f:a=old f:m=old; asks 5
ok "… Cancel, one item refused before the question: the box is shown, all four in it" '[[ $RC == 1 && ${#ASK[@]} == 1 && ${#EP[@]} == 4 && "${EE[*]-}" == "Copied 4" ]] && em "$S/m" "$FILE" && em "$S/a" "not copied (cancelled)" && was && clean' "${EE[*]-} $WHY"
fx f:m/x=1 f:m/s/y=1 f:b=1; fxt f:m/z=old f:m/s/w=old; all; asks
ok "a merge without a conflict inside: nothing asked" '[[ ${#ASK[@]} == 0 && $RC == 0 && ${#EP[@]} == 0 ]] && cont "$T/m/x" 1 && cont "$T/m/s/y" 1 && cont "$T/m/z" old && cont "$T/m/s/w" old && clean' "$WHY"
fx f:a=1 f:m/x=1 f:n/x=1; fxt f:m/x=old f:n/x=old; all; asks 2; cnt 2 3
ok "… 'inside 2 folders'" '[[ ${ASK[0]-} == "$REPLY exist in "*"(2 inside 2 folders):"* ]]' "${ASK[*]-}"
fx f:a=1; fxt f:a=old; all; asks 2; cnt 1 1
ok "… one: '$REPLY exists', nothing inside" '[[ ${ASK[0]-} == "$REPLY exists in "* && ${ASK[0]} != *inside* ]] && was' "${ASK[*]-} $WHY"
JPF0=$__FV_FM_JPF
if fv.fm._jpf && [[ $__FV_FM_JPF == 1 ]]; then
    __FV_FM_JPF=0; asks 2; x=${ASK[0]-}; fx f:a=new f:b=1 f:m/x=new f:m/y=1; fxt f:a=old f:m/x=old; all; asks 2; __FV_FM_JPF=$JPF0
    ok "… a find without -printf (macOS): no kinds, so no 'of N'" '[[ $x == "1 file exists in "* && ${ASK[0]-} == "2 files exist in "*" (1 inside folder m): 2 "* ]] && cont "$T/a" old && cont "$T/m/x" old && clean' "$x / ${ASK[*]-} $WHY"
fi
# (P at most 150 cells, T at most 100: cut in the middle, the last component there)
x=a_rather_long_folder_name_number_one y=another_long_folder_name_inside_it_two f1=quarterly_report_final_version_of_the_northern_region_and_all_its_subsidiaries_2026.pdf
fv.fm._nmid "$x/$y/$x/$f1" 150; w=${#REPLY}$REPLY; fv.fm._nmid "$x/$f1" 150; w+="|$REPLY"; fv.fm._nmid "$x/$y" 20; w+="|$REPLY"; fv.fm._nmid "a/b/c/d/${y:0:18}" 20; w+="|$REPLY"; fv.fm._nmid "abc/d/${y:0:17}" 21; w+="|$REPLY"
ok "a path too wide: cut in the middle, the last component whole; that one at its end, when it does not fit alone" '[[ $w == "150$x/another_"*"…/$f1|$x/$f1|${y:0:19}…|…/${y:0:18}|ab…/${y:0:17}" ]]' "$w"
fx "f:$x/$y/$x/$f1=new" f:b=new; fxt "f:$x/$y/$x/$f1=old" f:b=old; IT=("$S/$x" "$S/b"); asks 4 1 1
ok "… so in the question about a file" '[[ ${#ASK[@]} == 3 &&  ${ASK[2]} == "$x/"*"…/$f1 exists in the target (2 of 2)."* && ${CTS[2]} == " (2 of 2)" && ${CTS[0]} == " (1 inside folder $x)" ]] && cont "$T/$x/$y/$x/$f1" new && clean' "${ASK[*]-} [${CTS[*]-}] $WHY"
if (( MODES )); then
    rm -rf -- "$T"; mkdir "$T"; fxt "f:$x/$y/$x/$f1=old" f:b=old; chmod a-w "$T/$x/$y/$x/$f1"; IT=("$S/$x"); asks 1 1
    ok "… and in the one about a read-only file" '[[ ${#ASK[@]} == 2 && ${ASK[1]} == "$x/"*"…/$f1 is read-only. Overwrite? 3 "* ]] && cont "$T/$x/$y/$x/$f1" new && clean' "${ASK[*]-} $WHY"
fi
fx f:a=new1 f:b=new f:c=new f:m/x=new f:m/y=new
fxt f:a=old f:b=old f:c=old f:m/x=old f:m/y=old; fmt_touch 200102030405.06 "$T/a"
all; asks 4 1 2 1 2 1; x=${ASK[4]-} y=x; if [[ $x == m/x* ]]; then x=x y=y; else x=y; fi
# (the two in m come in find's order)
ok "each: five questions with size and date of both sides, Skip the default; what was answered" \
    '[[ ${#ASK[@]} == 6 && ${ASK[1]} == "a exists in the target (1 of 5)."*"To copy: 4 bytes, "*"Target: 3 bytes, 2001-02-03 04:05:06 2 ~O~verwrite ~S~kip O~v~erwrite all S~k~ip all ~C~ancel" && ${ASK[4]} == "m/$x exists"*"(4 of 5)"* && ${ASK[5]} == "m/$y exists"* ]] && [[ ${#EP[@]} == 0 ]] && cont "$T/a" new1 && cont "$T/b" old && cont "$T/c" new && cont "$T/m/$x" old && cont "$T/m/$y" new && clean' "${ASK[*]-} $WHY"
rm -rf -- "$T"; mkdir "$T"; fxt f:a=old f:b=old f:c=old f:m/x=old f:m/y=old; asks 4 2 3
ok "… Overwrite all is for the rest" '[[ ${#ASK[@]} == 3 ]] && cont "$T/a" old && cont "$T/b" new && cont "$T/c" new && cont "$T/m/x" new && cont "$T/m/y" new && clean' "$WHY"
rm -rf -- "$T"; mkdir "$T"; fxt f:a=old f:b=old f:c=old f:m/x=old f:m/y=old; asks 4 1 4
ok "… Skip all too" '[[ ${#ASK[@]} == 3 ]] && cont "$T/a" new1 && cont "$T/b" old && cont "$T/c" old && cont "$T/m/y" old && clean' "$WHY"
for f in 5 ''; do
    rm -rf -- "$T"; mkdir "$T"; fxt f:a=old f:b=old f:c=old f:m/x=old f:m/y=old; asks 4 1 1 "$f"
    ok "… ${f:+Cancel}${f:-Esc} at the third: nothing copied, T as it was" '[[ $RC == 1 && ${#ASK[@]} == 4 && ${#EP[@]} == 4 ]] && was && clean' "$WHY"
done
if (( MODES )); then
    fx f:a=new f:b=new f:c=new f:w=new; fxt f:a=old f:b=old f:c=old f:w=old; chmod a-w "$T/a" "$T/b" "$T/c"
    all; asks 1 1 3 3
    ok "read-only targets: 'a is read-only. Overwrite?' Yes, All, Skip the default; w is not asked about" \
        '[[ ${#ASK[@]} == 4 && ${ASK[1]} == "a is read-only. Overwrite? 3 ~Y~es ~A~ll ~S~kip" && ${ASK[2]} == "b is read-only"* && ${#EP[@]} == 0 ]] && cont "$T/a" new && cont "$T/b" old && cont "$T/c" old && cont "$T/w" new && clean' "${ASK[*]-} $WHY"
    asks 1 3 2
    ok "… All" '[[ ${#ASK[@]} == 3 && ${ASK[1]} == "b is"* ]] && cont "$T/b" old && cont "$T/c" new && clean' "${ASK[*]-} $WHY"
    chmod u+w "$T/b"; printf old > "$T/b"; chmod a-w "$T/b"; fmt_manifest "$T" TB; asks 1 ''
    ok "… Esc there: nothing copied" '[[ $RC == 1 ]] && was && clean' "$WHY"
    pol all
    ok "… without an application: listed 'read-only', not touched" '[[ ${#EP[@]} == 1 ]] && em "$S/b" "read-only" && cont "$T/b" old && clean' "$WHY"
    asks 2
    ok "… a skipped one is not asked about" '[[ ${#ASK[@]} == 1 ]] && cont "$T/b" old'
    if (( LNK )); then
        fx f:a=new; printf keep > "$J/ro"; chmod a-w "$J/ro"; fxt "l:a->$J/ro"; all; asks 1
        ok "… a link to a read-only file: no question, the link replaced, the file as it was" '[[ ${#ASK[@]} == 1 && ${#EP[@]} == 0 ]] && ! isl "$T/a" && cont "$T/a" new && cont "$J/ro" keep && clean' "${ASK[*]-} $WHY"
    fi
    if (( LNK )); then
        fx f:x=1 l:a-\>x; fxt f:a=old; chmod a-w "$T/a"; IT=("$S/a"); asks 1 3; r=${#ASK[@]} w=${ASK[1]-}; x=0; if cont "$T/a" old; then x=1; fi; asks 1 1
        ok "… a link over a read-only file: asked too" '[[ $r == 2 && $w == "a is read-only"* && $x == 1 && ${#ASK[@]} == 2 && ${#EP[@]} == 0 ]] && isl "$T/a" && clean' "$r $w ${ASK[*]-} $WHY"
    fi
    if (( NOREAD_ )); then
        fx f:m/x=new f:m/s/x=new f:b=1; fxt f:m/x=old f:m/s/x=old; chmod 0333 "$T/m"; all; pol all; chmod 0755 "$T/m"
        ok "a folder of T that cannot be listed: nothing in it replaced, its names cannot be told" '[[ ${#EP[@]} == 1 ]] && em "$S/m" "copied without " "x (cannot replace: the folder in the target cannot be read)" && cont "$T/m/x" old && cont "$T/m/s/x" old && cont "$T/b" 1 && clean' "$WHY"
    fi
    fx f:m/x=new f:m/y=new f:m/s/x=new f:b=1; fxt f:m/x=old f:m/s/x=old; chmod 0555 "$T/m"; all; pol all; mode "$T/m"
    ok "a folder of T that is not writable: its entries 'cannot replace: folder not writable', a writable one in it still merged; its mode kept" \
        '[[ $REPLY == dr-xr-xr-x && ${#EP[@]} == 1 ]] && em "$S/m" "copied without 2 entries" "x (cannot replace: folder not writable)" "y (cannot replace: folder not writable)" && cont "$T/m/x" old && cont "$T/m/s/x" new && [[ ! -e $T/m/y ]] && cont "$T/b" 1 && clean' "$REPLY $WHY"
    chmod 0755 "$T/m"
    fx f:m/x=new f:m/y=new f:m/s/n=1 f:m/t/x=new; fxt f:m/x=old f:m/t/x=old; chmod 0555 "$S/m" "$S/m/s" "$S/m/t"; fmt_manifest "$S" SB; all
    fbon real; : > "$FB/mvro"; pol all; rm -f -- "$FB/mvro"; fboff
    mode "$T/m"; w=$REPLY; mode "$T/m/s"; w+=" $REPLY"; mode "$T/m/t"; w+=" $REPLY"
    ok "0555 folders in the source: merged and placed, T's folders keep their mode, a new one has the source's" \
        '[[ $w == "drwx"*" dr-xr-xr-x drwx"* && ${#EP[@]} == 0 ]] && cont "$T/m/x" new && cont "$T/m/y" new && cont "$T/m/s/n" 1 && cont "$T/m/t/x" new && clean' "$w $WHY"
    if (( NOREAD_ )); then
        # (Linux: cp fails there, the item is refused whole; Cygwin: cp copies it, the finish cannot look into the copy)
        fx f:m/s/x=new f:m/s/y=new f:m/z=1; fxt f:m/s/x=old; chmod 0444 "$S/m/s"; all; NOSB=1; pol all; w=0; if clean; then w=1; fi; NOSB=''; chmod 0755 "$S/m/s"
        ok "a folder of the source that cannot be entered: its copy is not merged, listed" '[[ $w == 1 && ${#EP[@]} == 1 && ${EM[0]} == *"could not be read whole"* && ${EM[0]} != *"s/x"* ]] && cont "$T/m/s/x" old && no "$T/m/s/y"' "$w $WHY"
    fi
else skip "read-only targets and folders" "no modes here"; fi

kt_test_section "025: names"
fx f:a=new f:b=new f:m/c=new; printf old > "$T/a"; mkdir "$T/m"
if ln -- "$T/a" "$T/b" 2>/dev/null && ln -- "$T/a" "$T/m/c" && ln -- "$T/a" "$J/third" && [[ $T/a -ef $T/b ]]; then
    all; pol all
    ok "three names of one file in T, all replaced, in two batches: all new, another name of it as it was" '[[ ${#EP[@]} == 0 ]] && cont "$T/a" new && cont "$T/b" new && cont "$T/m/c" new && cont "$J/third" old && clean' "$WHY"
fi
fx f:m/Name=new f:m/other=1; fxt f:m/nAME=old
if [[ -e $T/m/Name ]]; then
    all; pol ''; w=0; if em "$S/m" "copied without 1 entry: Name ($EXIST)" && cont "$T/m/nAME" old; then w=1; fi
    pol all; fmt__ls "$T/m"
    ok "a name T folds is the one it has: listed, replaced when told so" '[[ $w == 1 && ${#EP[@]} == 0 && ${#FMT__HAVE[@]} == 2 ]] && cont "$T/m/nAME" new && clean' "$w $WHY"
    u1=$'\xd0\x98\xd0\xbc\xd1\x8f' u2=$'\xd0\xb8\xd0\xbc\xd1\x8f'
    fx d:m; mkdir "$T/m"; printf new > "$S/m/$u1"; printf 1 > "$S/m/z"; printf old > "$T/m/$u2"; fmt_manifest "$S" SB
    if [[ -e $T/m/$u1 ]]; then
        all; pol all; fmt__ls "$T/m"
        ok "… not ASCII only" '[[ ${#EP[@]} == 0 && ${#FMT__HAVE[@]} == 2 ]] && cont "$T/m/$u2" new && clean' "$WHY"
        rm -f -- "$T/m/$u2"; printf old > "$T/m/$u2"
        if ln -- "$T/m/$u2" "$T/m/$u2-2" 2>/dev/null; then
            pol all
            ok "… two such names of one file there: which of them it is cannot be told, not replaced" '[[ ${#EP[@]} == 1 ]] && em "$S/m" "$u1 (the target has it under another name)" && cont "$T/m/$u2" old && cont "$T/m/$u2-2" old && clean' "$WHY"
            rm -f -- "$T/m/$u2-2"
        fi
        rm -f -- "$T/m/$u2"; printf old > "$T/m/$u2"; for (( k = 0; k < 2047; k++ )); do : > "$T/m/$u2$k"; done; pol all; x=${#EP[@]}
        if ! cont "$T/m/$u2" new; then x="$x not replaced"; fi
        rm -f -- "$T/m/$u2"; printf old > "$T/m/$u2"; : > "$T/m/$u2-"; pol all
        ok "… among 2048 such names; with one more it is not looked for: 'could not be checked', not 'under another name'" '[[ $x == 0 && ${#EP[@]} == 1 ]] && em "$S/m" "$u1 (cannot replace: its name in the target could not be checked" && cont "$T/m/$u2" old && clean' "$x $WHY"
    fi
fi
if (( WIN )); then
    # (T tells case apart, so does S made in it; T/m does not)
    fx d:m; cs "$S"; cs "$T"; cs "$S/m"
    if printf 1 > "$S/m/n" && printf 2 > "$S/m/N" && two "$S/m"; then
        mkdir "$S/m/sub" "$S/m/SUB"; printf 1 > "$S/m/sub/p"; printf 2 > "$S/m/SUB/p"; printf 3 > "$S/m/SUB/r"; printf 1 > "$S/m/new"; printf 2 > "$S/m/NEW"; fmt_manifest "$S" SB
        mkdir "$T/m" "$T/m/x"; "$(cygpath -S)/fsutil.exe" file setCaseSensitiveInfo "$(cygpath -w "$T/m/x")" disable </dev/null >/dev/null 2>&1
        rmdir "$T/m/x"; "$(cygpath -S)/fsutil.exe" file setCaseSensitiveInfo "$(cygpath -w "$T/m")" disable </dev/null >/dev/null 2>&1
        mkdir "$T/m/sub"; printf old > "$T/m/n"; printf old > "$T/m/sub/p"
        if [[ -e $T/m/N && ! -e $T/M ]]; then
            all; pol all; fmt__ls "$T/m"
            # (find's order says which of the two comes first: one of them whole, the other listed)
            ok "a folder of T folds names S and the staging folder keep apart: one of each pair there, the other listed, none over the other" \
                '[[ ${#EP[@]} == 1 && ${#FMT__HAVE[@]} == 3 && ${EM[0]} == "copied without "* && ${EM[0]} == *"same name"* ]] && { cont "$T/m/n" 1 || cont "$T/m/n" 2; } && { { cont "$T/m/sub/p" 1 && [[ ! -e $T/m/sub/r ]]; } || { cont "$T/m/sub/p" 2 && cont "$T/m/sub/r" 3; }; } && { cont "$T/m/new" 1 || cont "$T/m/new" 2; } && clean' "${!FMT__HAVE[*]} ${EM[*]-} $WHY"
        else skip "a folder of T that folds in one that does not" "fsutil"; fi
    else skip "a folder of T that folds in one that does not" "no case-sensitive folder here"; fi
    fx f:m/prog=new f:m/b=1; mkdir "$T/m"; printf 'MZold' > "$T/m/prog.exe"; fmt_manifest "$S" SB
    if [[ -e $T/m/prog ]]; then
        all; pol all
        ok "'prog' where T has 'prog.exe' (one name to this runtime): refused, the program untouched" '[[ ${#EP[@]} == 1 ]] && em "$S/m" "prog (the target has it under another name)" && cont "$T/m/prog.exe" MZold && cont "$T/m/b" 1 && clean' "$WHY"
        rm -rf -- "$T/m"; mkdir "$T/m"; cs "$T/m"; printf old > "$T/m/PROG"; printf 'MZold' > "$T/m/prog.exe"
        if [[ -e $T/m/prog && ! -e $T/m/PROG.EXE ]]; then
            pol all
            ok "… 'PROG' there too, where case counts: that is not it either" '[[ ${#EP[@]} == 1 ]] && em "$S/m" "prog (the target has it under another name)" && cont "$T/m/PROG" old && cont "$T/m/prog.exe" MZold && clean' "$WHY"
        else skip "'PROG' and 'prog.exe' in the target" "no case-sensitive folder here"; fi
        # both names on both sides; `older`: prog is replaced, prog.exe skipped. (prog first: a write to it with prog.exe there goes into that)
        ex() {
            local f
            fx d:m; mkdir "$T/m"
            for f in prog prog.exe; do printf 'new%s' "$f" > "$S/m/$f"; printf 'old%s' "$f" > "$T/m/$f"; done
            printf old > "$T/m/z"; printf new > "$S/m/z"; printf 1 > "$S/m/b"
            fmt_touch 200101010101 "$T/m/prog" "$S/m/prog.exe" "$T/m/z"; fmt_manifest "$S" SB; all
        }
        # (cp takes the names of a folder by their inodes, and makes no prog once prog.exe is there: here prog comes first)
        mkdir "$TMP/pe"
        printf '#!%s\nif [[ ${1-} == --version ]]; then exec %q "$@"; fi\n%q "$@" 2>/dev/null\nd=${@: -1}\nif [[ -d $d/m ]]; then d=$d/m; fi\nrm -f -- "$d/prog"; rm -f -- "$d/prog.exe"\n%q -p -- %q "$d/prog" && %q -p -- %q "$d/prog.exe"\nif [[ -e %q ]]; then printf cut > "$d/prog"; exit 1; fi\n' \
            "$BASH" "$REALCP" "$REALCP" "$REALCP" "$S/m/prog" "$REALCP" "$S/m/prog.exe" "$TMP/pe/cut" > "$TMP/pe/cp"; chmod +x "$TMP/pe/cp"
        PATH=$TMP/pe:$PATH0; hash -r
        # exact NAME TEXT — T/m/NAME by its real name
        exact() { fmt__ls "$T/m"; [[ -n ${FMT__HAVE["$1"]+x} ]] && cont "$T/m/$1" "$2"; }
        ex; pol older
        ok "'prog' replaced, 'prog.exe' skipped: nothing listed, though 'prog.exe' stays in the staging folder" '[[ ${#EP[@]} == 0 ]] && exact prog newprog && exact prog.exe oldprog.exe && cont "$T/m/z" new && cont "$T/m/b" 1 && clean' "${EM[*]-} $WHY"
        ex; GAP='rm -f -- "$T"/.kfm-job-*/m/prog'; pol older; GAP=''
        ok "… the staged 'prog' gone in the last moment: listed; 'prog.exe' does not go for it" '[[ ${#EP[@]} == 1 ]] && em "$S/m" "copied without 1 entry: prog (not copied: $LOST)" && exact prog oldprog && exact prog.exe oldprog.exe && cont "$T/m/z" new && cont "$T/m/b" 1 && clean' "$WHY"
        ex; BFIN='rm -f -- "$T"/.kfm-job-*/m/prog'; pol older
        ok "… gone before the finish: the same" '[[ ${#EP[@]} == 1 ]] && em "$S/m" "copied without 1 entry: prog (not copied: $LOST)" && exact prog oldprog && exact prog.exe oldprog.exe && cont "$T/m/z" new && clean' "$WHY"
        ex; IT=("$S/m/prog" "$S/m/prog.exe" "$S/m/z"); mv -- "$T/m/"* "$T"; BFIN='rm -f -- "$T"/.kfm-job-*/prog'; pol older
        ok "… the items themselves" '[[ ${#EP[@]} == 1 && ${EM[0]} == "not copied" ]] && em "$S/m/prog" && cont "$T/prog" oldprog && cont "$T/prog.exe" oldprog.exe && cont "$T/z" new && clean' "$WHY"
        ex; GAP='for f in "$T"/.kfm-job-*/m; do if [[ ! -e $TMP/hl ]]; then rm -f -- "$f/prog.exe"; ln -- "$f/prog" "$f/prog.exe"; : > "$TMP/hl"; fi; done'; pol older; GAP=''
        ok "… two names of one file there (mv takes 'prog.exe' for either): 'prog' is not given to it" '[[ ${#EP[@]} == 1 ]] && em "$S/m" "prog (not copied: $LOST)" && exact prog oldprog && exact prog.exe oldprog.exe && clean' "${EM[*]-} $WHY"
        ex; rm -f -- "$T/m/prog"; mv -- "$T/m/prog.exe" "$T/m/p"; GAP='rm -f -- "$T"/.kfm-job-*/m/prog'; pol all; GAP=''
        ok "… both new, 'prog' gone: 'prog.exe' placed under its name, 'prog' listed" '[[ ${#EP[@]} == 1 ]] && em "$S/m" "copied without 1 entry: prog (not copied: $LOST)" && fmt__ls "$T/m" && [[ -z ${FMT__HAVE[prog]+x} ]] && exact prog.exe newprog.exe && clean' "$WHY"
        ex; IT=("$S/m"); GAP='if [[ ! -e $TMP/pg ]]; then : > "$TMP/pg"; rm -f -- "$T/m/prog"; fi'; pol older; GAP=''
        ok "… the target's 'prog' gone, its 'prog.exe' there: that is not taken for it; listed" '[[ ${#EP[@]} == 1 ]] && em "$S/m" "copied without 1 entry: prog (the target has it under another name)" && exact prog.exe oldprog.exe && cont "$T/m/z" new && clean' "$WHY"
        ex; : > "$TMP/pe/cut"; pol older; rm -f -- "$TMP/pe/cut"
        ok "… 'prog' cut short by cp: it alone is left out" '[[ ${#EP[@]} == 1 ]] && em "$S/m" "copied without 1 entry: prog" && exact prog oldprog && exact prog.exe oldprog.exe && cont "$T/m/z" new && cont "$T/m/b" 1 && clean' "$WHY"
        rm -f -- "$T/m/prog"; shopt -s failglob; set -f; r=0; fv.fm._cfIs "$T/m/prog" || r=$?; w=0; fv.fm._cfIs "$T/m/prog.exe" || w=$?; ln -- "$T/m/prog.exe" "$T/m/pr2.exe"; ln -- "$T/m/pr2.exe" "$T/m/pr2-"; rm -f -- "$T/m/pr2.exe"; mv -- "$T/m/pr2-" "$T/m/pr2"; ln -- "$T/m/pr2" "$T/m/pr2.exe"
        x=0; fv.fm._cfIs "$T/m/pr2" || x=$?; if [[ $- == *f* ]] && shopt -q failglob && ! shopt -q nullglob && ! shopt -q dotglob; then r=$r$w$x; fi; set +f; shopt -u failglob
        ok "… fv.fm._cfIs: by the real name, two names of one file are two; the caller's glob options as they were" '[[ $r == 100 && $T/m/pr2 -ef $T/m/pr2.exe ]]' "$r"
        fboff
    fi
fi
fx d:m; fmt_oddnames "$S/m"; fmt_oddnames "$T/m"; fmt__gl; for f in "$S/m"/*; do printf new > "$f"; done; fmt__gl_off; mkdir "$T/m/.dot"; printf old > "$T/m/.dot/.x"; mkdir "$S/m/.dot"; printf new > "$S/m/.dot/.x"; fmt_manifest "$S" SB
all; set -fC; pol all; set +fC
ok "every odd name, a dot folder, the caller's set -f and noclobber: replaced" '[[ $RC == 0 && ${#EP[@]} == 0 ]] && same && clean' "$FMT_DIFF $WHY"

fx f:m/x=new f:m/y=1; fxt f:m/x=old; all; GLOBIGNORE='*x'; pol all; unset GLOBIGNORE; shopt -u dotglob
ok "the caller's GLOBIGNORE hides names from the listing: not taken for a name that is not there" '[[ ${#EP[@]} == 1 ]] && em "$S/m" "cannot replace: the folder in the target cannot be read" && cont "$T/m/x" old && no "$T/m/y" && clean' "$WHY"

fmt_assert_untouched "$TMP/canary"
chmod -R -- u+rwx "$J" 2>/dev/null
kt_test_log "025_Conflicts.sh completed"
