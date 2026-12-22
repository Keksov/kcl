#!/usr/bin/env bash
# 025_Conflicts.sh - what a copy does with a name its target has (stage 19;
# PLAN §6.4, §6.5, FM-D4 D5 D13 D15, Q15), with the unit loaded in this shell
# (mutants.sh reaches every assertion), on fm_copylib.sh's fixtures, fake tools
# and seams (J/s, J/t, KFM_JAIL = J, the canary outside checked last). The
# questions of the engine tests are answered by ANS (fv.fm._cfDlg and
# fv.fm._ui replaced: what each asked into ASK), the last section presses the
# real buttons in kfm.
#   * every row of the kinds' table, for an item and inside a merge: the same
#     file, folder / folder, files, FIFOs, links of any kind, folder / link to a
#     folder; what a link names is never touched; what only T has stays;
#   * POLICY: '' and each without an application (listed as they are), all,
#     skip, older (a link on either side, the same date: skipped), a bad one;
#   * the question: its text, counts, buttons, default; one with nothing to
#     ask is not asked; Cancel: T byte for byte; each, with its two `all`; Q15's;
#   * a folder of T that is not writable, that is on another device; modes kept;
#   * late conflicts: written, replaced by a file with an old date, of the same size
#     and date, dated in the future, appeared, kind changed, a folder of T
#     become a link, before the finish and in the batch's own process;
#   * names: T folds what S does not, a short / `.exe` name, hard links, odd
#     names, a name that is no ASCII;
#   * a copy cut short never replaces; cancel in the scan, in cp, in the finish:
#     each file old or new; Retry: the policy carried, an incomplete folder is a merge;
#   * the batches (mv -n / -f, never a process per file);
#   * kfm: F5, the question's box, its keys, the marks after a skip.

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fm_testlib.sh"
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fm_navlib.sh"
fm_init "$(basename "$0" .sh)" "$@"
fmn_init

# FM_FIRSTFAIL=1 in the environment: the first failed test ends the file (rc 1) - mutants.sh
if [[ -n ${FM_FIRSTFAIL-} ]]; then
    eval "fmmk_ff_$(declare -f kt_test_fail)"
    kt_test_fail() { fmmk_ff_kt_test_fail "$@"; exit 1; }
fi
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fm_copylib.sh"

EXIST='already exists in the target'
FOLDER='the target has a folder of that name' FILE='the target has a file (or a link) of that name, not a folder'
LATE='appeared in the target during the copy' CHANGED='changed in the target during the copy'
# fxt SPEC… — t filled (fx made it empty); TB its manifest
fxt() {
    local x r
    local -a a=() l=()
    for x; do if [[ $x == l:* ]]; then l+=("${x#l:}"); else a+=("$x"); fi; done
    fmt_tree "$T" ${a[@]+"${a[@]}"}
    r=$?
    for x in ${l[@]+"${l[@]}"}; do lnk "${x#*->}" "$T/${x%%->*}" || r=3; done
    fmt_manifest "$T" TB
    return "$r"
}
# was — t is byte for byte what fxt left
was() { if ! fmt_tree_diff "$T" TB; then WHY="t: $FMT_DIFF"; return 1; fi; }
# em PATH TEXT… — PATH is in the error list, its text holds each TEXT
em() {
    local i p=$1 x
    shift
    for i in ${EP[@]+"${!EP[@]}"}; do
        if [[ ${EP[i]} == "$p" ]]; then for x; do if [[ ${EM[i]} != *"$x"* ]]; then WHY="em[${EM[i]}] no [$x]"; return 1; fi; done; return 0; fi
    done
    WHY="$p not listed"
    return 1
}
# pol POLICY — IT copied into T with it
pol() { cpy IT "$T" '' '' "$1"; }
isl() { [[ -L $1 ]]; }
no() { ! [[ -e $1 || -L $1 ]]; }
# ANS: the buttons, one a question (none left: ''); UIF 1: an application is there. ASK: TEXT DEF BUTTONS
UIF='' ANS=() ASK=()
eval "t_cd_$(declare -f fv.fm._cfDlg)"
eval "t_ui_$(declare -f fv.fm._ui)"
eval "t_mg_$(declare -f fv.fm._msg)"
fv.fm._ui() { [[ -n $UIF ]] || t_ui_fv.fm._ui; }
fv.fm._msg() { if [[ -z $UIF ]]; then t_mg_fv.fm._msg "$@"; fi; }
fv.fm._cfDlg() {
    if [[ -z $UIF ]]; then t_cd_fv.fm._cfDlg "$@"; return; fi
    ASK+=("$*")
    REPLY=${ANS[0]-}
    ANS=("${ANS[@]:1}")
}
# asks ANSWER… — IT copied with those answers
asks() { UIF=1 ASK=() ANS=("$@"); cpy IT "$T"; UIF=''; }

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
nm=$T; if (( ${#nm} > 100 )); then nm=''; fi
ok "one question: '2 of 5 files exist in T (1 inside folder m):', Skip all the default of five" \
    '[[ ${#ASK[@]} == 1 && ${ASK[0]} == "2 of 5 files exist in "*"$nm"*" (1 inside folder m): 2 ~O~verwrite all ~S~kip all Overwrite o~l~der ~A~sk for each ~C~ancel" ]] && [[ $RC == 0 && ${#EP[@]} == 0 ]] && cont "$T/a" old && cont "$T/m/x" old && cont "$T/m/y" 1 && cont "$T/b" 1 && clean' "${ASK[*]-} $WHY"
rm -rf -- "$T"; mkdir "$T"; fxt f:a=old f:m/x=old; asks 1
ok "… Overwrite all" '[[ ${#ASK[@]} == 1 && ${#EP[@]} == 0 ]] && cont "$T/a" new && cont "$T/m/x" new && clean' "$WHY"
for f in 5 ''; do
    rm -rf -- "$T"; mkdir "$T"; fxt f:a=old f:m/x=old; asks "$f"
    ok "… ${f:+Cancel}${f:-Esc}: rc 1, T as it was, every item 'not copied (cancelled)'" '[[ $RC == 1 && ${#EP[@]} == 4 && ${EM[0]} == "not copied (cancelled)" ]] && was && clean' "$WHY"
done
fx f:m/x=1 f:m/s/y=1 f:b=1; fxt f:m/z=old f:m/s/w=old; all; asks
ok "a merge without a conflict inside: nothing asked" '[[ ${#ASK[@]} == 0 && $RC == 0 && ${#EP[@]} == 0 ]] && cont "$T/m/x" 1 && cont "$T/m/s/y" 1 && cont "$T/m/z" old && cont "$T/m/s/w" old && clean' "$WHY"
fx f:a=1 f:m/x=1 f:n/x=1; fxt f:m/x=old f:n/x=old; all; asks 2
ok "… 'inside 2 folders'" '[[ ${ASK[0]-} == "2 of 3 files exist in "*"(2 inside 2 folders):"* ]]' "${ASK[*]-}"
fx f:a=1; fxt f:a=old; all; asks 2
ok "… one: '1 of 1 files exists', nothing inside" '[[ ${ASK[0]-} == "1 of 1 files exists in "* && ${ASK[0]} != *inside* ]] && was' "${ASK[*]-} $WHY"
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
    fx f:m/x=new f:m/y=new f:m/s/x=new f:b=1; fxt f:m/x=old f:m/s/x=old; chmod 0555 "$T/m"; all; pol all; mode "$T/m"
    ok "a folder of T that is not writable: its entries 'cannot replace: folder not writable', a writable one in it still merged; its mode kept" \
        '[[ $REPLY == dr-xr-xr-x && ${#EP[@]} == 1 ]] && em "$S/m" "copied without 2 entries" "x (cannot replace: folder not writable)" "y (cannot replace: folder not writable)" && cont "$T/m/x" old && cont "$T/m/s/x" new && [[ ! -e $T/m/y ]] && cont "$T/b" 1 && clean' "$REPLY $WHY"
    chmod 0755 "$T/m"
    fx f:m/x=new f:m/y=new f:m/s/n=1 f:m/t/x=new; fxt f:m/x=old f:m/t/x=old; chmod 0555 "$S/m" "$S/m/s" "$S/m/t"; fmt_manifest "$S" SB; all
    fbon real; : > "$FB/mvro"; pol all; rm -f -- "$FB/mvro"; fboff
    mode "$T/m"; w=$REPLY; mode "$T/m/s"; w+=" $REPLY"; mode "$T/m/t"; w+=" $REPLY"
    ok "0555 folders in the source: merged and placed, T's folders keep their mode, a new one has the source's" \
        '[[ $w == "drwx"*" dr-xr-xr-x drwx"* && ${#EP[@]} == 0 ]] && cont "$T/m/x" new && cont "$T/m/y" new && cont "$T/m/s/n" 1 && cont "$T/m/t/x" new && clean' "$w $WHY"
else skip "read-only targets and folders" "no modes here"; fi

kt_test_section "025: late conflicts"
# late NAME CODE TEXT ITEMTEXT — a, m/x and m/y changed by CODE right before the finish: kept, listed with TEXT
fx f:a=newnew f:m/x=newnew f:m/y=new f:b=new f:m/s/k=new
lt() {
    chmod -R -- u+rwx "$T"; rm -rf -- "$T"; mkdir "$T"; fxt f:a=old f:m/x=old f:m/z=old f:b=old f:m/s/k=old
    all; BFIN=$2; pol all
    ok "$1" "$3 && cont \"\$T/b\" new && cont \"\$T/m/s/k\" new && cont \"\$T/m/z\" old && clean" "$WHY"
}
lt "a target written after the question: kept, listed; the rest replaced" 'printf theirs > "$T/a"; printf theirs > "$T/m/x"' \
    '[[ ${#EP[@]} == 2 ]] && em "$S/a" "$CHANGED" && em "$S/m" "copied without 1 entry: x ($CHANGED)" && cont "$T/a" theirs && cont "$T/m/x" theirs && cont "$T/m/y" new'
lt "… replaced by another file with an old date" 'for f in "$T/a" "$T/m/x"; do rm -f -- "$f"; printf theirs > "$f"; touch -t 200001010101 -- "$f"; done' \
    '[[ ${#EP[@]} == 2 ]] && em "$S/a" "$CHANGED" && cont "$T/a" theirs && cont "$T/m/x" theirs'
lt "… by one of the same size and date" 'for f in "$T/a" "$T/m/x"; do printf OLD > "$f-"; touch -r "$f" -- "$f-"; mv -f -- "$f-" "$f"; done' \
    '[[ ${#EP[@]} == 2 ]] && em "$S/a" "$CHANGED" && cont "$T/a" OLD && cont "$T/m/x" OLD'
lt "… written in place, the same size, its date put back" 'for f in "$T/a" "$T/m/x"; do touch -r "$f" -- "$TMP/ref"; printf OLD > "$f"; touch -r "$TMP/ref" -- "$f"; done' \
    '[[ ${#EP[@]} == 2 ]] && em "$S/a" "$CHANGED" && cont "$T/a" OLD && cont "$T/m/x" OLD'
lt "… appeared: a new name taken by then" 'printf theirs > "$T/m/y"' \
    '[[ ${#EP[@]} == 1 ]] && em "$S/m" "y ($LATE)" && cont "$T/m/y" theirs && cont "$T/a" newnew && cont "$T/m/x" newnew'
lt "… a file become a folder" 'rm -f -- "$T/a" "$T/m/x"; mkdir "$T/a" "$T/m/x"; printf theirs > "$T/a/i"' \
    '[[ ${#EP[@]} == 2 ]] && em "$S/a" "$CHANGED" && cont "$T/a/i" theirs && [[ -d $T/m/x && ! -e $T/m/x/x && ! -e $T/a/a ]]'
lt "… gone: placed as a new one" 'rm -f -- "$T/a" "$T/m/x"' '[[ ${#EP[@]} == 0 ]] && cont "$T/a" newnew && cont "$T/m/x" newnew'
fx f:a=new f:m/x=new f:c=new; fxt f:a=old f:m/x=old f:c=old; fmt_touch 203001010101 "$T/a" "$T/m/x" "$T/c"
all; BFIN='printf theirs > "$T/a"; touch -t 203001010101 -- "$T/a"'; pol all
ok "targets dated in the future: replaced; one of them written meanwhile and dated the same: kept" '[[ ${#EP[@]} == 1 ]] && em "$S/a" "$CHANGED" && cont "$T/a" theirs && cont "$T/m/x" new && cont "$T/c" new && clean' "$WHY"
fx f:m/x=new f:m/s/x=new f:b=1; fxt f:m/x=old f:m/s/x=old; all
BFIN='rm -rf -- "$T/m"; printf theirs > "$T/m"'; pol all
ok "a folder of T become a file: listed, the file kept" '[[ ${#EP[@]} == 1 ]] && em "$S/m" "$CHANGED" && cont "$T/m" theirs && cont "$T/b" 1 && clean' "$WHY"
fx f:n/x=new f:n/s/x=new; all; BFIN='mkdir "$T/n"; printf theirs > "$T/n/x"'; pol all
ok "a folder that appeared where there was none: not merged into, listed" '[[ ${#EP[@]} == 1 ]] && em "$S/n" "$LATE" && cont "$T/n/x" theirs && [[ ! -e $T/n/s ]] && clean' "$WHY"
# in the batch's own process: fv.fm._jcd's seam, after its first check
GAP=''
fv.fm._jcdgap() { if [[ -n $GAP && ${__FV_FM_JR[fin]} == 1 ]]; then eval "$GAP"; fi; }
if (( LNK )); then
    for f in before "in the batch, before"; do
        fx f:m/x=new f:m/y=new f:m/s/x=new f:m/s/y=new f:b=1; mkdir "$J/other"; printf keep > "$J/other/x"; fxt f:m/x=old f:m/s/x=old f:b=old; all
        relnkc "$J/other" "$T/m/s"; w="mv -- \"\$T/m/s\" \"\$J/moved\" && $REPLY"
        if [[ $f == before ]]; then BFIN=$w; else GAP='if [[ ! -L $T/m/s && ! -e $J/moved ]]; then '"$w"'; fi'; fi
        pol all; GAP=''
        fmt__ls "$J/other"
        ok "a folder of T become a link to another $f the finish's mv: nothing goes through it" \
            '[[ ${#EP[@]} == 1 && ${#FMT__HAVE[@]} == 1 ]] && em "$S/m" "copied without " && cont "$J/other/x" keep && cont "$J/moved/x" old && [[ ! -e $J/moved/y ]] && isl "$T/m/s" && cont "$T/b" 1 && clean' "$WHY"
    done
    fx f:m/s/x=new f:m/s/y=new; mkdir -p -- "$J/other/m/s"; printf keep > "$J/other/m/s/x"; fxt f:m/s/x=old; all
    relnkc "$J/other/m" "$T/m"; GAP='if [[ ! -L $T/m && ! -e $J/moved ]]; then mv -- "$T/m" "$J/moved" && '"$REPLY"'; fi'; pol all; GAP=''
    ok "… its parent, to one of the same names outside the target" '[[ ${#EP[@]} == 1 ]] && cont "$J/other/m/s/x" keep && [[ ! -e $J/other/m/s/y ]] && cont "$J/moved/s/x" old && clean' "$WHY"
    # (a link in T to a folder of T itself, as deep: only the names on the way tell)
    fx f:m/s/x=new f:m/s/y=new; fxt f:m/s/x=old f:n/own/x=old; all
    relnkc "$T/n/own" "$T/m/s"; GAP='if [[ ! -L $T/m/s ]]; then mv -- "$T/m/s" "$J/moved" && '"$REPLY"'; fi'; pol all; GAP=''
    ok "… to a folder of the target itself" '[[ ${#EP[@]} == 1 ]] && cont "$T/n/own/x" old && [[ ! -e $T/n/own/y ]] && cont "$J/moved/x" old && clean' "$WHY"
fi
if (( LNK )); then
    fx f:m/x=new; mkdir "$J/other"; printf keep > "$J/other/x"; fxt f:m/x=old; all
    relnkc "$J/other" "$T/m"; fbon real; printf '%q -- %q %q && %s\n' "$REALMV" "$T/m" "$J/moved" "$REPLY" > "$FB/mvpost"; pol all; fboff; rm -f -- "$FB/mvpost"
    ok "a folder of T become a link right after the mv: what is there now is not taken for the copy" '[[ ${#EP[@]} == 1 ]] && em "$S/m" "x (perhaps not copied" && cont "$J/other/x" keep && cont "$J/moved/x" new && clean' "$WHY"
fi
fx f:a=new f:m/x=new; fxt f:a=old f:m/x=old; all
GAP='printf theirs > "$T/a"; printf theirs > "$T/m/x"'; pol all; GAP=''
ok "written in the last moment, after the batch began: kept" '[[ ${#EP[@]} == 2 ]] && em "$S/a" "$CHANGED" && cont "$T/a" theirs && cont "$T/m/x" theirs && clean' "$WHY"
fx f:a=new f:m/y=new; fxt f:m/x=old; all
GAP='printf theirs > "$T/a"; printf theirs > "$T/m/y"'; fbon real; : > "$FB/mvover"; pol all; GAP=''; fboff; rm -f -- "$FB/mvover"
ok "… appeared then: kept, not even given to mv (one that knows no -n)" '[[ ${#EP[@]} == 2 ]] && em "$S/a" "$LATE" && em "$S/m" "y ($LATE)" && cont "$T/a" theirs && cont "$T/m/y" theirs && clean' "$WHY"
fx f:a=new f:m/x=new; fxt f:a=old f:m/x=old; all
GAP='if [[ ! -e $TMP/gapped ]]; then : > "$TMP/gapped"; rm -f -- "$T/a"; fi'; pol all; GAP=''
ok "… gone then: placed as a new one" '[[ ${#EP[@]} == 0 ]] && cont "$T/a" new && cont "$T/m/x" new && clean' "$WHY"
fx f:m/y=new; fxt f:m/x=old; all
fbon real; printf '%s\n' "$T/m/y" > "$FB/mvmode"; pol all; fboff
ok "… right before mv's own rename: mv -n keeps it" '[[ ${#EP[@]} == 1 ]] && em "$S/m" "y ($LATE)" && cont "$T/m/y" theirs && clean' "$WHY"
fx f:a=new f:m/x=new; fxt f:a=old f:m/x=old; all; mv0=$J/t-old
BFIN='if mv -- "$T" "$mv0" 2>/dev/null; then mkdir -p -- "$T/m"; printf 2 > "$T/a"; printf 2 > "$T/m/x"; MOVED=1; fi'; MOVED=0; pol all
if (( MOVED && FDTELLS )); then ok "T itself renamed and replaced before the finish: the new one untouched" 'cont "$T/a" 2 && cont "$T/m/x" 2 && [[ ${#EP[@]} == 2 ]] && clean' "$WHY"; fi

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
    fi
fi
fx d:m; fmt_oddnames "$S/m"; fmt_oddnames "$T/m"; fmt__gl; for f in "$S/m"/*; do printf new > "$f"; done; fmt__gl_off; mkdir "$T/m/.dot"; printf old > "$T/m/.dot/.x"; mkdir "$S/m/.dot"; printf new > "$S/m/.dot/.x"; fmt_manifest "$S" SB
all; set -fC; pol all; set +fC
ok "every odd name, a dot folder, the caller's set -f and noclobber: replaced" '[[ $RC == 0 && ${#EP[@]} == 0 ]] && same && clean' "$FMT_DIFF $WHY"

kt_test_section "025: whole or not at all"
fx f:trunc=0123456789 f:a=new f:m/trunc2=0123456789 f:m/x=new f:m/s/trunc3=0123456789
fxt f:trunc=old f:a=old f:m/trunc2=old f:m/x=old; all; fbon half; pol all; fboff
ok "a copy cut short never replaces: T's files there, listed; the whole ones replaced" \
    '[[ ${#EP[@]} == 2 ]] && em "$S/trunc" "not copied whole" && em "$S/m" "copied without 2 entries" trunc2 trunc3 && cont "$T/trunc" old && cont "$T/m/trunc2" old && [[ ! -e $T/m/s/trunc3 ]] && cont "$T/a" new && cont "$T/m/x" new && clean' "$WHY"
fx f:trunc=0123456789 f:a=new f:m/trunc2=0123456789 f:m/x=new
fxt f:trunc=old f:m/trunc2=old f:m/z=old; all; EERETRY='fboff'; fbon half; pol all; fboff
ok "Retry carries 'all': the two replaced now, nothing asked, the folder run again as a merge" '[[ ${#EP1[@]} == 2 && ${#EP[@]} == 0 ]] && cont "$T/trunc" 0123456789 && cont "$T/m/trunc2" 0123456789 && cont "$T/m/z" old && clean' "${EP1[*]-} $WHY"
rm -rf -- "$T"; mkdir "$T"; fxt f:a=old f:m/x=old; EERETRY='fboff'; fbon half; pol skip; fboff
ok "… 'skip': the cut ones copied, T's own as they were" '[[ ${#EP1[@]} == 2 && ${#EP[@]} == 0 ]] && cont "$T/trunc" 0123456789 && cont "$T/m/trunc2" 0123456789 && cont "$T/a" old && cont "$T/m/x" old && clean' "${EP1[*]-} $WHY"
rm -rf -- "$T"; mkdir "$T"; fxt f:a=old f:m/x=old; BFIN='printf theirs > "$T/a"'; EERETRY=:; pol all
ok "Retry after a late conflict asks again (here: listed): never over what nobody was asked about" '[[ ${#EP1[@]} == 1 && ${#EP[@]} == 1 ]] && em "$S/a" "$EXIST" && cont "$T/a" theirs && clean' "${EM1[*]-} / ${EM[*]-} $WHY"
rm -rf -- "$T"; mkdir "$T"; fxt f:a/k=old; IT=("$S/a" "$S/m"); EERETRY='rm -rf -- "$T/a"'; pol all
ok "… a folder in the way gone by then: the file copied" '[[ ${#EP1[@]} == 1 && ${#EP[@]} == 0 ]] && cont "$T/a" new && clean' "$WHY"
fx f:a1=new f:a2=new f:a3=new f:m/x=new f:m/y=new f:n1=new; fxt f:a1=old f:a2=old f:a3=old f:m/x=old; all
TICK='if [[ ${__FV_FM_JR[q]} == 1 ]]; then fv.fm._jcancel; fi'; pol all; TICK=''
ok "cancelled in the scan: T as it was" '[[ $RC == 1 && ${#EP[@]} == ${#IT[@]} ]] && was && clean' "$WHY"
hold cp 3; pol all; TICK=''; fboff
ok "… in cp" '[[ $RC == 3 && ${#EP[@]} == ${#IT[@]} && ${EM[0]} == "not copied (cancelled)" ]] && was && clean' "$WHY"
eval "t_jm_$(declare -f fv.fm.jobManifest)"
fv.fm.jobManifest() { if [[ ${__fvmw_md-} == f ]]; then fv.fm._jcancel; return 1; fi; t_jm_fv.fm.jobManifest "$@"; }
pol all
unset -f fv.fm.jobManifest; eval "$(declare -f t_jm_fv.fm.jobManifest | sed '1s/t_jm_//')"
ok "… in the finish's own look at the staging folder" '[[ $RC == 3 && ${#EP[@]} == ${#IT[@]} ]] && was && clean' "$WHY"
for k in 1 2 3; do
    chmod -R u+rwx "$T"; rm -rf -- "$T"; mkdir "$T"; fxt f:a1=old f:a2=old f:a3=old f:m/x=old
    hold mv "$k"; pol all; TICK=''; fboff
    w=0; o=0
    for f in a1 a2 a3 m/x; do if cont "$T/$f" new; then w=$(( w + 1 )); elif cont "$T/$f" old; then o=$(( o + 1 )); fi; done
    ok "… in the finish after $k of a batch: each file old or new, none missing or cut, the rest listed" '[[ $RC == 3 ]] && (( w + o == 4 && w >= k && ${#EP[@]} >= 1 )) && clean' "$w $o $WHY"
done
fx f:m/x1=new f:m/x2=new f:m/x3=new; fxt f:m/x1=old f:m/x2=old f:m/x3=old; all; EERETRY='fboff; TICK=""'; hold mv 1; pol all; TICK=''; fboff
ok "… inside a merge: 'copied in part (cancelled)'; Retry does the rest" '[[ ${EM1[0]-} == "copied in part (cancelled)" && ${#EP[@]} == 0 ]] && cont "$T/m/x1" new && cont "$T/m/x2" new && cont "$T/m/x3" new && clean' "${EM1[*]-} $WHY"

kt_test_section "025: the batches"
fx f:a=n f:b=n f:c=n f:d=n f:e=n f:m/a=n f:m/b=n f:m/c=n f:m/d=n f:m/s/a=n; fxt f:a=old f:b=old f:c=old f:m/a=old f:m/b=old f:m/s/z=old; all
fbon real; pol all; mapfile -d '' -t MV < "$FB/mv.log"; fboff
n=0 k='' x=''
for f in "${MV[@]}"; do case $f in @@) n=$(( n + 1 )) ;; -n|-f) k+=$f ;; --|./) ;; ./.kfm-job-*/?|../.kfm-job-*/m/?|../../.kfm-job-*/m/s/a) ;; *) x+=" $f" ;; esac; done
ok "a process per folder and kind: five mv, -n or -f, the operands of S from inside the folder, into ./" '[[ $n == 5 && -z $x && ${#EP[@]} == 0 ]] && [[ ${k//-n/} == -f-f && ${k//-f/} == -n-n-n ]] && cont "$T/m/a" n && cont "$T/m/s/a" n && cont "$T/m/s/z" old && clean' "$n $k [$x] ${MV[*]} $WHY"
JMN0=$__FV_FM_JMN; __FV_FM_JMN=2; rm -rf -- "$T"; mkdir "$T"; fxt f:a=old f:b=old f:c=old f:m/a=old f:m/b=old f:m/c=old; BFIN='printf theirs > "$T/m/b"; printf theirs > "$T/c"'; pol all; __FV_FM_JMN=$JMN0
ok "… more than a batch holds: several; what each left out is told from the others" '[[ ${#EP[@]} == 2 ]] && em "$S/c" "$CHANGED" && em "$S/m" "copied without 1 entry: b ($CHANGED)" && cont "$T/a" n && cont "$T/b" n && cont "$T/m/a" n && cont "$T/m/c" n && cont "$T/m/b" theirs && clean' "$WHY"
eval "t_st_$(declare -f fv.fm._cfStat)"
fv.fm._cfStat() {
    t_st_fv.fm._cfStat "$@" || return
    local -n t_a=$1 t_o=$2
    local i
    if [[ -n $DEV ]]; then for i in "${!t_a[@]}"; do if [[ ${t_a[i]} == "$T/m"* ]]; then t_o[i]="$DEV${t_o[i]}"; fi; done; fi
    if [[ -n $LOSTL ]]; then for i in "${!t_a[@]}"; do if [[ ${t_a[i]} == "$T/a" ]]; then t_o[i]=''; fi; done; fi
}
DEV=9 LOSTL=1; rm -rf -- "$T"; mkdir "$T"; fxt f:a=old f:m/a=old; pol all; DEV='' LOSTL=''
unset -f fv.fm._cfStat; eval "$(declare -f t_st_fv.fm._cfStat | sed '1s/t_st_//')"
ok "another file system on a folder of T: not merged into (a rename would be a copy there); a target that could not be read before: not replaced" \
    '[[ ${#EP[@]} == 2 ]] && em "$S/m" "another file system" && em "$S/a" "could not be checked" && cont "$T/a" old && cont "$T/m/a" old && [[ ! -e $T/m/b ]] && cont "$T/b" n && clean' "$WHY"
JPV0=$__FV_FM_JPV JSF0=$__FV_FM_JSF
x=''; if [[ $(stat -c %d "$T" 2>/dev/null) == [0-9]* ]]; then x=1; elif [[ $(stat -f %d "$T" 2>/dev/null) == [0-9]* ]]; then x=2; fi
if [[ -n $x ]]; then
    rm -rf -- "$T"; mkdir "$T"; fxt f:a=old f:m/a=old f:m/b=old; BFIN='printf theirs > "$T/m/b"'; __FV_FM_JPV=0 __FV_FM_JSF=$x; pol all; __FV_FM_JPV=$JPV0 __FV_FM_JSF=$JSF0
    ok "a find without -printf: stat tells the same" '[[ ${#EP[@]} == 1 ]] && em "$S/m" "b ($CHANGED)" && cont "$T/a" n && cont "$T/m/a" n && cont "$T/m/b" theirs && clean' "$WHY"
fi

# FM_NOUI=1 in the environment: without the F5 section - mutants.sh over the engine
if [[ -n ${FM_NOUI-} ]]; then fmt_assert_untouched "$TMP/canary"; exit; fi
kt_test_section "025: F5 in kfm (fm_run, the keys, their end)"
fmc_ui
eval "t_ge2_$(declare -f fv.drivers.getEvent)"
fv.drivers.getEvent() {
    if [[ ${__FV_VW_TOPVIEW-} == *fmconf* && ! -e $R/cf.out ]]; then cp -- "$FVW_TMP/fm.out" "$R/cf.out"; fi
    t_ge2_fv.drivers.getEvent "$@"
}
fx f:a.txt=new f:b.txt=new f:c.txt=new f:m/in=new
rt() { rm -rf -- "$T"; mkdir "$T"; fxt f:a.txt=old f:b.txt=old f:m/in=old f:m/z=old; }
# rows: .. m/ a.txt b.txt c.txt
rt; rm -f -- "$R/cf.out"; kui down ins ins ins ins f5 enter enter
ku "four marked, three taken; Enter in the question: skipped, no error list; the skipped keep their mark, c.txt loses it (m: skipped inside: keeps it)" \
    '[[ ${#XP[@]} == 0 && ${#MSG[@]} == 0 && ${DUMP[8]-} == *a.txt* && ${DUMP[8]-} == *b.txt* && ${DUMP[8]-} == *m* && ${DUMP[8]-} != *c.txt* ]] && cont "$T/a.txt" old && cont "$T/m/in" old && cont "$T/c.txt" new && clean'
if [[ -f $R/cf.out ]]; then
    fm_screen "$R/cf.out" 80 24
    ok "… the box: the text, the five buttons" '[[ $FM_SCR == *"3 of 4 files exist in"* && $FM_SCR == *"Overwrite all"*"Skip all"* && $FM_SCR == *"Overwrite older"* && $FM_SCR == *"Ask for each"* && $FM_SCR == *Cancel* ]]' "${FM_SCR//|/$'\n'}"
else ok "… the box was there" false; fi
rt; kui down ins ins ins ins f5 enter raw:o
ku "O: Overwrite all: every mark gone" '[[ ${#XP[@]} == 0 && -z ${DUMP[8]-} ]] && cont "$T/a.txt" new && cont "$T/b.txt" new && cont "$T/m/in" new && cont "$T/m/z" old && clean'
rt; kui down ins ins ins ins f5 enter raw:c
ku "C: Cancel" '[[ ${DUMP[8]-} == *a.txt*c.txt* || ${DUMP[8]-} == *c.txt*a.txt* ]] && was && clean'
rt; kui down ins ins ins ins f5 enter raw:$'\e[27u'
ku "Esc: the same" 'was && clean'
rt; kui down down f5 enter raw:a raw:o
ku "a.txt alone, Ask for each, Overwrite" '[[ ${#XP[@]} == 0 ]] && cont "$T/a.txt" new && cont "$T/b.txt" old && clean'
rt; kui down down f5 enter ctrl:c
ku "Ctrl+C in the question: nothing copied" 'was && clean'

fmt_assert_untouched "$TMP/canary"
chmod -R -- u+rwx "$J" 2>/dev/null
kt_test_log "025_Conflicts.sh completed"
