#!/usr/bin/env bash
# 033_ConflictsUi.sh - a conflicting copy cut short, cancelled or retried, and
# the question in kfm itself (stage 19; PLAN §6.4, §6.5), with the unit loaded
# in this shell (mutants.sh reaches every assertion), on fm_copylib.sh's
# fixtures, fake tools and seams and fm_conflictlib.sh's answers. The rest of the
# conflicts: 025_Conflicts.sh.
#   * a copy cut short never replaces; cancel in the scan, in cp, in the finish:
#     each file old or new; Retry: asks again whatever was answered, only skip is
#     carried, an incomplete folder is a merge;
#   * kfm: F5, the question's box, its keys, the marks after a skip; long paths and
#     small screens: the file's name and every button show.

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fm_testlib.sh"
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fm_navlib.sh"
fm_init "$(basename "$0" .sh)" "$@"
fmn_init
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fm_copylib.sh"
source "$FM_TESTS_DIR/fm_conflictlib.sh"   # (fm_copylib.sh changed the folder: BASH_SOURCE may be relative)

kt_test_section "033: whole or not at all"
fx f:trunc=0123456789 f:a=new f:m/trunc2=0123456789 f:m/x=new f:m/s/trunc3=0123456789
fxt f:trunc=old f:a=old f:m/trunc2=old f:m/x=old; all; fbon half; pol all; fboff
ok "a copy cut short never replaces: T's files there, listed; the whole ones replaced" \
    '[[ ${#EP[@]} == 2 ]] && em "$S/trunc" "not copied whole" && em "$S/m" "copied without 2 entries" trunc2 trunc3 && cont "$T/trunc" old && cont "$T/m/trunc2" old && [[ ! -e $T/m/s/trunc3 ]] && cont "$T/a" new && cont "$T/m/x" new && clean' "$WHY"
fx f:trunc=0123456789 f:a=new f:m/trunc2=0123456789 f:m/x=new
fxt f:trunc=old f:m/trunc2=old f:m/z=old; all; EERETRY='fboff'; fbon half; pol all; fboff
ok "Retry after 'all': what is there by then listed, not replaced" '[[ ${#EP1[@]} == 2 && ${#EP[@]} == 2 ]] && em "$S/trunc" "$EXIST" && em "$S/m" "trunc2 ($EXIST)" && cont "$T/trunc" old && cont "$T/m/trunc2" old && cont "$T/m/x" new && cont "$T/m/z" old && clean' "${EP1[*]-} $WHY"
rm -rf -- "$T"; mkdir "$T"; fxt f:trunc=old f:m/trunc2=old f:m/z=old; EERETRY='fboff'; fbon half; asks 1 1; fboff
ok "… with an application: asked again, then replaced, the folder run again as a merge" '[[ ${#ASK[@]} == 2 && ${#EP1[@]} == 2 && ${#EP[@]} == 0 ]] && cont "$T/trunc" 0123456789 && cont "$T/m/trunc2" 0123456789 && cont "$T/m/x" new && cont "$T/m/z" old && clean' "${EP1[*]-} ${ASK[*]-} $WHY"
rm -rf -- "$T"; mkdir "$T"; fxt f:a=old; EERETRY='fboff; printf theirs > "$T/trunc"; printf theirs > "$T/m/trunc2"'; fbon half; pol all; fboff
ok "… a file that appeared while the error box was up: listed, theirs" '[[ ${#EP1[@]} == 2 && ${#EP[@]} == 2 ]] && em "$S/trunc" "$EXIST" && em "$S/m" "trunc2 ($EXIST)" && cont "$T/trunc" theirs && cont "$T/m/trunc2" theirs && cont "$T/a" new && clean' "${EP1[*]-} $WHY"
if (( MODES )); then
    fx f:m/x=new f:a=new; fxt f:m/x=old f:a=old; chmod 0555 "$T/m"; all; EERETRY='chmod 0755 "$T/m"'; pol all
    ok "… a file refused in a folder that was not writable, and is by then: listed, as it was" '[[ ${#EP1[@]} == 1 && ${EM1[0]} == *"folder not writable"* && ${#EP[@]} == 1 ]] && em "$S/m" "x ($EXIST)" && cont "$T/m/x" old && cont "$T/a" new && clean' "${EM1[*]-} $WHY"
    fx f:m/ro=new f:m/trunc=0123456789; fxt f:m/ro=old; chmod a-w "$T/m/ro"; all; EERETRY='fboff; chmod u+w "$T/m/ro"; UIF=""'; fbon half; asks 1 3; fboff
    ok "… a read-only file that Skip was said to, writable by then: listed, as it was" '[[ ${#ASK[@]} == 2 && ${#EP1[@]} == 1 && ${#EP[@]} == 1 ]] && em "$S/m" "copied without 1 entry: ro ($EXIST)" && cont "$T/m/ro" old && cont "$T/m/trunc" 0123456789 && clean' "${EM1[*]-} $WHY"
fi
fx f:a=new f:b=new f:c=new; fxt f:a=old f:c=old; fmt_touch 200101010101 "$T/a" "$T/c"; all
BFIN='printf theirs > "$T/a"; printf theirs > "$T/b"; touch -t 200101010101 -- "$T/a" "$T/b"'; EERETRY=:; pol older
ok "… after 'older': one changed, one appeared during the copy: listed, theirs" '[[ ${#EP1[@]} == 2 && ${#EP[@]} == 2 ]] && em "$S/a" "$EXIST" && em "$S/b" "$EXIST" && cont "$T/a" theirs && cont "$T/b" theirs && cont "$T/c" new && clean' "${EM1[*]-} $WHY"
fx f:a=new f:b=new; fxt f:a=old f:b=old; all; hold mv 1; EERETRY='fboff; TICK=""; printf theirs > "$T/b"'; pol all; TICK=''; fboff
ok "… cancelled in the finish, the other written before Retry: listed, theirs" '[[ "${EP1[*]-}" == "$S/b" && ${#EP[@]} == 1 ]] && em "$S/b" "$EXIST" && cont "$T/a" new && cont "$T/b" theirs && clean' "${EM1[*]-} $WHY"
fx f:trunc=0123456789 f:a=new f:m/trunc2=0123456789 f:m/x=new; all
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
fx f:m/x1=new f:m/x2=new f:m/x3=new; fxt f:m/x1=old f:m/x2=old f:m/x3=old; all; EERETRY='fboff; TICK=""'; hold mv 1; asks 1 1; TICK=''; fboff
ok "… inside a merge: 'copied in part (cancelled)'; Retry does the rest" '[[ ${EM1[0]-} == "copied in part (cancelled)" && ${#ASK[@]} == 2 && ${#EP[@]} == 0 ]] && cont "$T/m/x1" new && cont "$T/m/x2" new && cont "$T/m/x3" new && clean' "${EM1[*]-} $WHY"

# FM_NOUI=1 in the environment: without the F5 section - mutants.sh over the engine
if [[ -n ${FM_NOUI-} ]]; then fmt_assert_untouched "$TMP/canary"; exit; fi
kt_test_section "033: F5 in kfm (fm_run, the keys, their end)"
fmc_ui
CFN=0
fv.fm._cfDlg() { CFN=$(( CFN + 1 )); t_cd_fv.fm._cfDlg "$@"; }
# cf N W H — SCR = box N's screen
cf() { SCR=''; if [[ -f $R/cf.$1 ]]; then fm_screen "$R/cf.$1" "$2" "$3"; SCR=$FM_SCR; fi; }
eval "t_ge2_$(declare -f fv.drivers.getEvent)"
fv.drivers.getEvent() {
    if [[ ${__FV_VW_TOPVIEW-} == *fmconf* && ! -e $R/cf.$CFN ]]; then cp -- "$FVW_TMP/fm.out" "$R/cf.$CFN"; fi
    t_ge2_fv.drivers.getEvent "$@"
}
fx f:a.txt=new f:b.txt=new f:c.txt=new f:m/in=new
rt() { rm -rf -- "$T"; mkdir "$T"; fxt f:a.txt=old f:b.txt=old f:m/in=old f:m/z=old; }
# rows: .. m/ a.txt b.txt c.txt
rt; rm -f -- "$R"/cf.*; kui down ins ins ins ins f5 enter enter
ku "four marked, three taken; Enter in the question: skipped, no error list; the skipped keep their mark, c.txt loses it (m: skipped inside: keeps it)" \
    '[[ ${#XP[@]} == 0 && ${#MSG[@]} == 0 && ${DUMP[8]-} == *a.txt* && ${DUMP[8]-} == *b.txt* && ${DUMP[8]-} == *m* && ${DUMP[8]-} != *c.txt* ]] && cont "$T/a.txt" old && cont "$T/m/in" old && cont "$T/c.txt" new && clean'
cnt 3 4; w=$REPLY; if [[ -f $R/cf.1 ]]; then
    fm_screen "$R/cf.1" 80 24
    ok "… the box: the text, the five buttons" '[[ $FM_SCR == *"$w exist in"* && $FM_SCR == *"Overwrite all"*"Skip all"* && $FM_SCR == *"Overwrite older"* && $FM_SCR == *"Ask for each"* && $FM_SCR == *Cancel* ]]' "${FM_SCR//|/$'\n'}"
else ok "… the box was there" false; fi
rt; kui down ins ins ins ins f5 enter raw:o
ku "O: Overwrite all: every mark gone" '[[ -f $R/ee.log && ${#XP[@]} == 0 && -z ${DUMP[8]-} ]] && cont "$T/a.txt" new && cont "$T/b.txt" new && cont "$T/m/in" new && cont "$T/m/z" old && clean'
rt; kui down ins ins ins ins f5 enter raw:c
ku "C: Cancel: no error box, the marks stay" '[[ ! -f $R/ee.log && ( ${DUMP[8]-} == *a.txt*c.txt* || ${DUMP[8]-} == *c.txt*a.txt* ) ]] && was && clean'
rt; kui down ins ins ins ins f5 enter raw:$'\e[27u'
ku "Esc: the same" '[[ ! -f $R/ee.log && ${DUMP[8]-} == *a.txt* && ${DUMP[8]-} == *c.txt* ]] && was && clean'
rt; kui down down f5 enter raw:a raw:o
ku "a.txt alone, Ask for each, Overwrite" '[[ ${#XP[@]} == 0 ]] && cont "$T/a.txt" new && cont "$T/b.txt" old && clean'
rt; kui down down f5 enter ctrl:c
ku "Ctrl+C in the question: nothing copied, no error box" '[[ ! -f $R/ee.log ]] && was && clean'
x=a_rather_long_folder_name_number_one y=another_long_folder_name_inside_it_two f1=report_of_2026.pdf
DIRS0=("${DIRS[@]}")
for z in 80x24 40x12 30x10; do
    fx "f:$x/$y/$x/$f1=new"; fxt "f:$x/$y/$x/$f1=old"; rm -f -- "$R"/cf.*; CFN=0
    DIRS=("$S" "$T" --fv-size "$z"); kui down f5 enter raw:a raw:o; DIRS=("${DIRS0[@]}")
    cf 1 "${z%x*}" "${z#*x}"; s1=$SCR; cf 2 "${z%x*}" "${z#*x}"; s2=$SCR
    ku "$z, a path of 130 characters: every button of both questions, how many files, the file's name, both sizes; the keys work" \
        '[[ $s1 == *"Overwrite all"*"Skip all"*"Overwrite older"*"Ask for each"*Cancel* && $s1 == *" exists"* && $s2 == *" Overwrite "*" Skip "*"Overwrite all"*"Skip all"*Cancel* && ${s2//[ |║│]/} == *"$f1"* && $s2 == *"To copy: 3 bytes"* && $s2 == *"Target: 3 bytes"* ]] && cont "$T/$x/$y/$x/$f1" new && clean'
done

fmt_assert_untouched "$TMP/canary"
chmod -R -- u+rwx "$J" 2>/dev/null
kt_test_log "033_ConflictsUi.sh completed"
