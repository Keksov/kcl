#!/usr/bin/env bash
# 027_MoveAcross.sh - a move to another file system: copied, compared, then the
# source deleted (stage 20; PLAN §6.4, §6.5), with the unit loaded in this
# shell (mutants.sh reaches every assertion), on fm_copylib.sh's fixtures, fake
# tools and seams (fmc_mv; XDEV=1: fv.fm._mvRoute says `copied` for every item,
# one file system or not). After every move `safe`: each file content the source
# had before is whole in s or in t, no `.kfm-*` is left, the job is closed.
#   * files, folders, links, odd names, merges, hard links, many files: in T as
#     they were, the source gone; every rm is `rm -f -- ./NAME…`, never -r;
#   * the item's whole source kept and listed: a cut copy, a cp that reported a
#     problem, a skip, a late conflict, a placed copy that is damaged, a folder that is not
#     writable, a mount point, T moved, a cancel; the lost statuses; a folder in it
#     that is not the one of before cp, or was put away and back;
#   * what was written, replaced or came after that look stays, with its folders;
#     a folder swapped for a link: nothing below that link goes; a file whose copy went;
#   * a cancel in cp (all as it was), in the finish, in rm; a Retry;
#   * once with a real second device, where one is found.

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fm_testlib.sh"
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fm_navlib.sh"
fm_init "$(basename "$0" .sh)" "$@"
fmn_init

# FM_FIRSTFAIL=1 in the environment: the first failed test ends the file (rc 1) - mutants.sh
if [[ -n ${FM_FIRSTFAIL-} ]]; then
    eval "fmmk_ff_$(declare -f kt_test_fail)"
    kt_test_fail() { fmmk_ff_kt_test_fail "$@"; d2rm; exit 1; }
fi
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fm_copylib.sh"
fmc_mv
XDEV=1

# TMP/rmw/rm, on PATH in the whole file: a batch of the source's end (`-f -- ./…`)
# goes into rm.log; TMP/rmw/hold K: after K of its files `held` is made and it waits to be killed
mkdir -p "$TMP/rmw"
fmt__which rm "$TMP/rmw" || exit 1
{
    printf '#!%s\nREAL=%q D=%q\n' "$BASH" "$REPLY" "$TMP/rmw"
    cat <<'EOS'
if [[ ${3-} != ./* ]]; then exec "$REAL" "$@"; fi
printf '@@\0' >> "$D/rm.log"; printf '%s\0' "$@" >> "$D/rm.log"
if [[ ! -f $D/hold ]]; then exec "$REAL" "$@"; fi
IFS= read -r k < "$D/hold"
for a in "${@:3:k}"; do "$REAL" -f -- "$a"; done
: > "$D/held"
sleep 100
EOS
} > "$TMP/rmw/rm" && chmod +x "$TMP/rmw/rm" || exit 1
PATH0=$TMP/rmw:$PATH0; PATH=$PATH0; hash -r
# rms — RMN batches in rm.log, RMF files; rc 1 one that is not `rm -f -- ./NAME…`
rms() {
    local a k=9
    local -a w=()
    RMN=0 RMF=0
    mapfile -d '' -t w < "$TMP/rmw/rm.log"
    rm -f -- "$TMP/rmw/rm.log"
    for a in ${w[@]+"${w[@]}"}; do
        if [[ $a == @@ ]]; then RMN=$(( RMN + 1 )) k=0; continue; fi
        k=$(( k + 1 ))
        case $k in 1) [[ $a == -f ]] || return 1 ;; 2) [[ $a == -- ]] || return 1 ;; *) [[ $a == ./* && ${a:2} != */* ]] || return 1; RMF=$(( RMF + 1 )) ;; esac
    done
}
# BDEL / BDW: eval'd once before the compare of the placed copies / after it, before the first rm
BDEL='' BDW=''
eval "t_md_$(declare -f fv.fm._mvDel)"
fv.fm._mvDel() { if [[ -n $BDEL ]]; then eval "$BDEL"; BDEL=''; fi; t_md_fv.fm._mvDel "$@"; }
eval "t_mw_$(declare -f fv.fm._mvDw)"
fv.fm._mvDw() { if [[ -n $BDW ]]; then eval "$BDW"; BDW=''; fi; t_mw_fv.fm._mvDw "$@"; }
# kept PATH WHY — listed as copied, its source kept, WHY in it; left PATH: a part of it only
kept() { em "$1" "copied; source kept: " "$2"; }
left() { em "$1" "copied; a part of the source is left: "; }
# d2rm — the test's folder on the second device (D2) removed
D2=''
d2rm() { if [[ $D2 == */kfm-test-?????? ]]; then rm -rf -- "$D2"; fi; D2=''; }
# mt A B — one mtime
mt() { [[ ! $1 -nt $2 && ! $1 -ot $2 ]]; }

kt_test_section "027: copied, compared, deleted"
fx f:a=A x:run=R d:e f:d/x=DX f:d/s/y=DSY f:d/s/z=DSZ f:.dot=DOT f:nil=
fmt_oddnames "$S/odd" 2>/dev/null
if (( LNK )); then lnk a "$S/lk"; lnk ../a "$S/d/lk"; lnk ../../canary "$S/d/out"; fi
fmt_touch 200102030405.06 "$S/a" "$S/d/x" "$S/d/s"
fmt_manifest "$S" SB; cp -p -- "$S/a" "$TMP/ref"
all; mov; rms; r=$?
ok "files, folders, links, odd names: in T as they were, mtimes too; the source gone" \
    '[[ $RC == 0 && ${#EP[@]} == 0 && ${EE[0]} == "Moved ${#IT[@]}" && ${RTS[*]} != *s* ]] && same && fmt__ls "$S" && [[ ${#FMT__HAVE[@]} == 0 ]] && mt "$T/a" "$TMP/ref" && mt "$T/d/s" "$TMP/ref" && safe' "$WHY $FMT_DIFF"
ok "… every rm is rm -f -- ./NAME…, a batch a folder" '[[ $r == 0 && $RMN -ge 3 && $RMF -ge 6 ]]' "$r $RMN $RMF"
fx f:a=A f:d/x=DX; IT=("$S/a"); mov '' new; IT=("$S/d"); mov '' nd
ok "one item to a new name" '[[ ${#EP[@]} == 0 ]] && tis new nd && cont "$T/new" A && cont "$T/nd/x" DX && gone a d && safe' "$WHY"
fx f:d/one=HL d:d/s; ln -- "$S/d/one" "$S/d/s/two" 2>/dev/null || printf HL > "$S/d/s/two"; ln -- "$S/d/one" "$J/third" 2>/dev/null || printf HL > "$J/third"
IT=("$S/d"); mov
ok "hard links, one of them elsewhere: each a file in T, the source gone, the other name stays" '[[ ${#EP[@]} == 0 ]] && cont "$T/d/one" HL && cont "$T/d/s/two" HL && cont "$J/third" HL && gone d && safe' "$WHY"
fm1() { fx f:a=nA f:m/x=nX f:m/y=nY f:m/sub/x=nSX f:m/sub/deep/n=nN f:m/em/e=nE d:m/void; fxt f:a=oA f:m/x=oX f:m/z=oZ f:m/sub/x=oSX f:m/sub/k=oK d:m/em; all; }
fm1; mov all
ok "a merge, all: replaced and added, T's own stay, the source gone" \
    '[[ $RC == 0 && ${#EP[@]} == 0 ]] && cont "$T/a" nA && cont "$T/m/x" nX && cont "$T/m/z" oZ && cont "$T/m/sub/x" nSX && cont "$T/m/sub/k" oK && cont "$T/m/sub/deep/n" nN && [[ -d $T/m/void ]] && gone a m && safe oA oX oSX' "$WHY"
fx d:d/p d:d/q; for (( i = 0; i < 130; i++ )); do : > "$S/d/p/e$i"; printf same > "$S/d/q/s$i"; done; fmt_manifest "$S" SB
rm -f -- "$TMP/rmw/rm.log"; JMN0=$__TJ_MN; __TJ_MN=40 __FV_FM_BMN=40; IT=("$S/d"); mov; __TJ_MN=$JMN0 __FV_FM_BMN=$JMN0; rms; r=$?
ok "260 files, empty ones and ones of one content, in batches of 40" '[[ ${#EP[@]} == 0 && $r == 0 && $RMN == 8 && $RMF == 260 ]] && same && gone d && safe' "$WHY $r $RMN $RMF"

kt_test_section "027: the whole source kept"
fx f:ok=1 f:d/trunc=0123456789 f:d/fine=F f:trunc=9876543210; all; fbon half; mov; fboff
ok "a cp cut short: nothing deleted, all listed" '[[ $RC == 0 && ${#EP[@]} == 3 ]] && em "$S/d" "source kept" && em "$S/trunc" "" && wass && safe' "$WHY"
for x in quiet1 warn half125 halfkill; do
    fx f:trunc=0123456789 f:o=O; all; fbon "$x"; mov; fboff; n=${#EP[@]}
    ok "cp: $x: nothing deleted, listed" '[[ $n == 2 ]] && wass && safe' "$WHY"
done
fm1; mov skip
ok "a skip inside: the item's whole source stays, listed; a skipped file is no error" '[[ $RC == 0 && ${#EP[@]} == 1 ]] && kept "$S/m" "something in it was skipped" && wass && cont "$T/a" oA && cont "$T/m/y" nY && cont "$T/m/x" oX && safe' "$WHY"
fm1; mov
ok "a conflict nobody was asked about: the same" '[[ ${#EP[@]} == 2 ]] && em "$S/m" "copied without 2 entries" "source kept" && wass && safe' "$WHY"
fx f:m/x=nX f:m/y=nY f:b=B; fxt f:m/z=oZ; all; fbon late "$T/m/x"; mov; fboff
ok "a name that appears in the merged folder during the copy: it stays, the whole source of that item too; the other item goes" '[[ ${#EP[@]} == 1 ]] && em "$S/m" "x (appeared" "source kept" && cont "$T/m/x" theirs && cont "$S/m/x" nX && cont "$S/m/y" nY && gone b && safe' "$WHY"
fx f:d/x=whole f:d/y=Y f:e=E; all; BDEL='printf cut > "$T/d/x"'; mov
ok "a placed copy that is not the source: compared where it lies, the source kept whole, the compare's words listed" '[[ ${#EP[@]} == 1 ]] && kept "$S/d" "1 of another size in the copy" && cont "$S/d/x" whole && cont "$S/d/y" Y && gone e && safe' "$WHY"
eval "t_mf_$(declare -f ttreecmp.compare)"
ttreecmp.compare() {
    RESULT='' TTREECMP_VERDICT=() TTREECMP_FILES=() TTREECMP_FOLDERS=() TTREECMP_DIFF_ITEM=() TTREECMP_DIFF_PATH=() TTREECMP_DIFF_KIND=()
    return 2
}
fx f:d/x=X f:e=E; all; mov
unset -f ttreecmp.compare; eval "$(declare -f t_mf_ttreecmp.compare | sed '1s/t_mf_//')"
ok "a compare that could not be made (rc 2): copied, every source kept whole, listed so" '[[ ${#EP[@]} == 2 ]] && kept "$S/d" "could not be checked" && kept "$S/e" "could not be checked" && wass && safe' "$WHY"
fx f:a=A f:d/x=X; all; BDEL='rm -f -- "$T/a"'; mov
ok "… or that went" '[[ ${#EP[@]} == 1 ]] && kept "$S/a" "" && cont "$S/a" A && gone d && safe' "$WHY"
fx f:a=A f:d/x=X; all; BDEL='if mv -- "$T" "$T-old" 2>/dev/null; then mkdir -- "$T"; if (( FDTELLS )); then cp -R -p -- "$T-old/." "$T/"; else cp -R -p -- "$T-old/a" "$T-old/d" "$T/"; fi; else MOVED=0; fi'; MOVED=1; mov
if (( MOVED )); then ok "the target folder replaced before the source's end, by one that holds the same: nothing deleted" '[[ ${#EP[@]} == 2 ]] && wass && cont "$T-old/a" A' "$WHY"; else skip "the target folder replaced" "the OS refused to rename it"; fi
if (( MODES )); then
    fx f:d/ro/x=X f:d/y=Y f:a=A; chmod 0555 "$S/d/ro"; all; mov
    mode "$T/d/ro"; ok "a folder in it that is not writable: kept whole, no mode touched; T's as the source's" '[[ ${#EP[@]} == 1 && $REPLY == dr-xr-xr-x ]] && kept "$S/d" "not writable" && cont "$S/d/y" Y && gone a && mode "$S/d/ro" && [[ $REPLY == dr-xr-xr-x ]] && safe' "$WHY $REPLY"
else skip "a folder in it that is not writable" "no modes here"; fi
fx f:d/x=X f:a=A; all
eval "t_sc_$(declare -f tjob.scan)"
JXS=1; tjob.scan() { local r=0; t_sc_tjob.scan "$@" || r=$?; TJOB_MOUNTS[1]=$JXS; return "$r"; }
mov; r1=${EM[0]-}; cont "$S/d/x" X || r1=GONE; IT=("$S/none" "$S/d"); printf Y > "$S/none"; JXS=''; MNI0=$__FV_FM_MNI; __FV_FM_MNI=/nonexistent; mov all; __FV_FM_MNI=$MNI0
unset -f tjob.scan; eval "$(declare -f t_sc_tjob.scan | sed '1s/t_sc_//')"
ok "a mount point in it: copied, the source kept; the scan does not know (macOS), no mount table: every entry's device tells, moved" \
    '[[ $r1 == "copied; source kept: it holds a mount point" && ${#EP[@]} == 0 ]] && gone a none d && safe' "$WHY $r1"
eval "t_cs_$(declare -f fv.fm._cfStat)"
fv.fm._cfStat() { local r=0 i; t_cs_fv.fm._cfStat "$@" || r=$?; local -n t_x=$1 t_o=$2; for i in "${!t_x[@]}"; do if [[ ${t_x[i]} == "$ODEV" ]]; then t_o[i]="77${t_o[i]}"; fi; done; return "$r"; }
fx f:d/x=X f:d/m/y=Y f:a=A; all; ODEV=$S/d/m; mov; r2=${EM[0]-}; gone a && cont "$S/d/x" X && cont "$S/d/m/y" Y || r2=GONE
fx f:d/x=X f:a=A; all; ODEV=$S/d; mov
unset -f fv.fm._cfStat; eval "$(declare -f t_cs_fv.fm._cfStat | sed '1s/t_cs_//')"
ok "a folder in it of another device: a mount point there, that very text" '[[ $r2 == "copied; source kept: it holds a mount point" ]]' "$r2"
ok "an item of another device than its folder: a mount point itself" '[[ ${#EP[@]} == 1 ]] && kept "$S/d" "it is a mount point" && cont "$S/d/x" X && gone a && safe' "$WHY"

kt_test_section "027: what changes meanwhile"
# (a folder that is renamed: does its ctime tell?)
mkdir -p "$TMP/ct/d"; q=("$TMP/ct/d"); o1=() o2=()
fv.fm.jobNew x; fv.fm.jobStage "$J"; fv.fm._cfStat q o1; mv -- "$TMP/ct/d" "$TMP/ct/e"; mv -- "$TMP/ct/e" "$TMP/ct/d"; fv.fm._cfStat q o2; fv.fm.jobEnd
if [[ -n ${o1[0]-} && ${o1[0]} != "${o2[0]-}" ]]; then
    eval "t_mb_$(declare -f fv.fm._mvBase)"; r1=''
    fv.fm._mvBase() { t_mb_fv.fm._mvBase "$@" || return; mv -- "$SW" "$SW-real"; mkdir -p "$S/p/d"; printf BB > "$S/p/d/x"; }
    for SW in "$S/p/d" "$S/p"; do
        fx f:p/d/x=AA f:e=E; IT=("$S/p/d"); BHERE='rm -rf -- "$SW"; mv -- "$SW-real" "$SW"'; mov
        if [[ ${#EP[@]} == 1 ]] && kept "$S/p/d" "it changed during the move" && cont "$S/p/d/x" AA && cont "$T/d/x" BB && safe; then r1+=1; else r1+="[$WHY]"; fi
    done
    unset -f fv.fm._mvBase; eval "$(declare -f t_mb_fv.fm._mvBase | sed '1s/t_mb_//')"
    ok "the folder, or the one it is in, replaced by another during cp and put back: T has the other's files, nothing deleted" '[[ $r1 == 11 ]]' "$r1"
else skip "a folder replaced during cp and put back" "a renamed folder keeps its ctime here"; fi
# (does the identity tell a file written in its place, its mtime put back? not where times are whole seconds)
printf one > "$TMP/id"; cp -p -- "$TMP/id" "$TMP/id0"; q=("$TMP/id"); o1=() o2=()
fv.fm._delRx; fv.fm.jobNew x; fv.fm.jobStage "$J"; fv.fm._cfStat q o1; printf two > "$TMP/id"; touch -r "$TMP/id0" -- "$TMP/id"; fv.fm._cfStat q o2; fv.fm.jobEnd
if [[ -z ${o1[0]-} ]]; then ok "the identity lines" false; fi
fx f:g/w=one f:g/k=GK f:d/r=rrr f:d/k=K f:d/s/z=Z f:e/k=EK f:f=F; all; cp -p -- "$S/g/w" "$TMP/w0"
BHERE='printf late > "$S/d/s/new"; printf RRR > "$S/d/r1"; touch -r "$S/d/r" -- "$S/d/r1"; mv -f -- "$S/d/r1" "$S/d/r"; printf longer > "$S/f"'
if [[ ${o1[0]-} != "${o2[0]-}" ]]; then BHERE+='; printf two > "$S/g/w"; touch -r "$TMP/w0" -- "$S/g/w"'; w=two NEP=3; else w=one NEP=2; fi
mov
ok "a file in it replaced by one of the same size, a new one: its whole source stays; one written in its place (its mtime put back), one grown: these stay; the rest goes" \
    '[[ ${#EP[@]} == $NEP ]] && kept "$S/d" "it changed during the move" && kept "$S/f" "" && { if [[ $w == one ]]; then gone g; else left "$S/g" && cont "$S/g/w" two && gone g/k; fi; } && cont "$S/d/r" RRR && cont "$S/d/s/new" late && cont "$S/d/k" K && cont "$S/d/s/z" Z && cont "$S/f" longer && gone e && cont "$T/d/r" rrr && cont "$T/g/w" one && safe' "$WHY w $w"
if [[ $w == one ]]; then skip "… written in its place" "file times are whole seconds here"; fi
fx f:d/a=A f:d/b=B f:d/s/n=N f:g=G; all
BDW='rm -f -- "$S/d/a"; printf X > "$S/d/a"; printf new > "$S/d/s/late"; printf GG > "$S/g"'; mov
ok "… the same after the compare, right before rm: by file" '[[ ${#EP[@]} == 2 ]] && left "$S/d" && cont "$S/d/a" X && cont "$S/d/s/late" new && cont "$S/g" GG && gone d/b d/s/n && cont "$T/d/a" A && cont "$T/g" G && safe' "$WHY"
fx f:d/x=X f:d/s/y=Y f:a=A f:b=B; all; BDW='rm -f -- "$T/d/s/y" "$T/a"'; mov
ok "a copy that went after the compare: the file it was of stays" '[[ ${#EP[@]} == 2 ]] && left "$S/d" && kept "$S/a" "" && cont "$S/d/s/y" Y && cont "$S/a" A && gone b d/x && safe' "$WHY"
eval "t_rd_$(declare -f fv.fm._jmsrd)"
fv.fm._jmsrd() { local -n t_ia=$2; if [[ ${t_ia[0]} == rm && $PWD == */s/d ]] && mv -- "$S/d" "$J/kept" 2>/dev/null; then : > "$J/away"; fi; t_rd_fv.fm._jmsrd "$@"; }
fx f:d/x=X; all; mov; unset -f fv.fm._jmsrd; eval "$(declare -f t_rd_fv.fm._jmsrd | sed '1s/t_rd_//')"
if [[ -e $J/away ]]; then ok "the folder moved away once rm's process is in it: nothing deleted there" 'cont "$J/kept/x" X && cont "$T/d/x" X && clean' "$WHY"
else skip "a folder moved away under rm" "the OS refused to rename it"; fi
if (( LNK )); then
    oth() { mkdir -p "$J/other/s"; printf N > "$J/other/n"; printf N > "$J/other/s/n"; printf O > "$J/other/keep"; fmt_manifest "$J/other" OB; }
    fx f:d/s/n=N f:d/b=B; oth; all; relnkc "$J/other" "$S/d/s"; BDW="mv -- \"\$S/d/s\" \"\$J/kept\"; $REPLY"; mov
    ok "a folder in it swapped for a link to one with the same names: nothing below the link goes" '[[ ${#EP[@]} == 1 ]] && left "$S/d" && fmt_tree_diff "$J/other" OB && cont "$J/kept/n" N && [[ -L $S/d/s ]] && gone d/b && safe' "$WHY $FMT_DIFF"
    fx f:p/s/n=N f:p/n=N; oth; IT=("$S/p/s" "$S/p/n"); relnkc "$J/other" "$S/p"; BDW="mv -- \"\$S/p\" \"\$J/kept\"; $REPLY"; mov
    ok "… the folder the items are in" '[[ ${#EP[@]} == 2 ]] && fmt_tree_diff "$J/other" OB && cont "$J/kept/s/n" N && cont "$J/kept/n" N && safe' "$WHY $FMT_DIFF"
    # (its identity does not tell, nor does the folder two steps up)
    fx f:d/s/n=N d:o; IT=("$S/d"); relnkc "$S/o/s" "$S/d/s"
    BDW="mv -- \"\$S/d/s\" \"\$S/o/s\"; $REPLY"; mov
    ok "… a link to where the very file was moved, as deep in the same folder: it stays there" 'cont "$S/o/s/n" N && [[ -L $S/d/s && ${#EP[@]} == 1 ]] && safe' "$WHY"
    fx f:d/s/n=N d:d/v/e; mkdir -p "$J/other/e"; IT=("$S/d"); relnkc "$J/other" "$S/d/v"
    BDW="rmdir -- \"\$S/d/v/e\" \"\$S/d/v\"; $REPLY"; mov
    ok "… a folder that held an empty one: no rmdir through the link" '[[ -d $J/other/e && -L $S/d/v && ${#EP[@]} == 1 ]] && gone d/s && safe' "$WHY"
else skip "swapped for a link" "no links here"; fi
if (( WIN )); then
    fx f:d/prog=P f:d/q=Q; IT=("$S/d"); BDW='mv -- "$S/d/prog" "$S/d/prog.exe"'; mov
    ok "rm prog with only prog.exe there by then: it stays" '[[ ${#EP[@]} == 1 ]] && cont "$S/d/prog.exe" P && gone d/q && safe' "$WHY"
fi

kt_test_section "027: cancel, Retry, lost statuses"
fx f:a=A f:b=B f:c=C; all; hold cp 2; mov; TICK=''; fboff
ok "cancel in cp: T and the source as they were, all listed" '[[ $RC == 3 && ${#EP[@]} == 3 ]] && em "$S/a" "not moved (cancelled)" && tis && wass && safe' "$WHY"
fx f:a=A f:b=B f:c=C; all; hold mv 2; mov; TICK=''; fboff
ok "… in the finish: two placed, no source deleted, each listed as it is" '[[ $RC == 3 && ${#EP[@]} == 3 ]] && kept "$S/a" cancelled && kept "$S/b" cancelled && em "$S/c" "not moved (cancelled)" && tis a b && wass && safe' "$WHY"
fx f:d/a=A f:e=E; all; eval "t_fo_$(declare -f fv.fm._mvFold)"; fv.fm._mvFold() { TICK='tjob.cancel'; t_fo_fv.fm._mvFold "$@"; }
mov; TICK=''; unset -f fv.fm._mvFold; eval "$(declare -f t_fo_fv.fm._mvFold | sed '1s/t_fo_//')"
ok "… while the folders are read again: the source whole, listed as cancelled" '[[ $RC == 3 && ${#EP[@]} == 2 ]] && kept "$S/d" cancelled && kept "$S/e" cancelled && same && wass && safe' "$WHY"
fx f:d/a=A f:d/b=B f:d/c=C f:e=E; all; printf '2\n' > "$TMP/rmw/hold"; TICK='if [[ -e $TMP/rmw/held ]]; then tjob.cancel; fi'; mov; TICK=''; rm -f -- "$TMP/rmw/hold" "$TMP/rmw/held"
fmt__ls "$S/d"
ok "… in rm: every file whole in T, the source in part, listed so" '[[ $RC == 3 && ${#EP[@]} == 2 && ${#FMT__HAVE[@]} == 1 ]] && em "$S/d" "copied whole; the source may be deleted in part (cancelled)" && same && safe' "$WHY ${#FMT__HAVE[@]}"
fx f:d/trunc=0123456789 f:d/k=K; all; fbon half; EERETRY='fboff; UIF=1 ASK=() ANS=(1)'; mov; fboff; UIF=''
ok "a Retry after a kept source: asked about the copies there, then moved whole" '[[ ${#EP1[@]} == 1 && ${#ASK[@]} -ge 1 && ${#EP[@]} == 0 ]] && same && gone d && safe' "$WHY ${#ASK[@]} ${EM1[*]-}"
fx f:d/x=X f:d/y=Y; all; EERETRY='NEW=1'; BDEL='printf cut > "$T/d/x"'; mov skip
ok "… skip is kept by it: nothing replaced, the source stays" '[[ ${#EP1[@]} == 1 && ${#EP[@]} == 1 ]] && cont "$T/d/x" cut && wass && safe' "$WHY"
for x in cp find rm rmdir; do
    fx f:d/x=X f:d/s/y=Y; all; BDEL="LOSE=$x LOSEN=1"; if [[ $x == cp ]]; then LOSE=cp LOSEN=1 BDEL=''; fi; mov; LOSE='' LOSEN=0
    ok "a lost status of $x: what is there after it decides, moved" '[[ ${#EP[@]} == 0 ]] && same && gone d && safe' "$WHY"
done
fx f:d/x=X; all; LOSE=find LOSEN=99; mov; LOSE='' LOSEN=0
ok "… of every find: nothing deleted" '[[ ${#EP[@]} == 1 ]] && wass && safe' "$WHY"
if (( LNK )); then
    fx f:d/x=X f:d/s/y=Y l:d/s/l-\>nowhere l:d/l2-\>x f:o=O; r=$?; all
    if (( r == 0 || r == 3 )) && [[ -L $S/d/l2 ]]; then
        fmt_manifest "$S" SB; fbon nolink; mov; fboff
        if (( NUL_ )); then ok "a cp that cannot make links, the unit made them: moved" '[[ ${#EP[@]} == 0 ]] && same && gone d o && safe' "$WHY $FMT_DIFF"
        else ok "a cp that cannot make links, nor can the unit here: the source kept" 'em "$S/d" "source kept" && wass && safe' "$WHY"; fi
    else skip "a cp that cannot make links" "no such links here"; fi
fi

# (an rm batch of the source's end the job runner refuses, tjob.add rc 2: no
# further rm batch is made, what stays is told. rm_refused N: the Nth)
rm_refused() {
    TA_N=$1 TA_C=0
    eval "t_ta_$(declare -f tjob.add)"
    tjob.add() {
        if [[ " $* " == *" -- rm "* ]]; then TA_C=$(( TA_C + 1 )); if (( TA_C == TA_N )); then RESULT=''; return 2; fi; fi
        t_ta_tjob.add "$@"
    }
}
rm_refused_off() { eval "$(declare -f t_ta_tjob.add | sed '1s/t_ta_//')"; }
fx f:d/x=X f:d/s/y=Y f:a=A; all; : > "$TMP/rmw/rm.log"; rm_refused 1; mov; rm_refused_off; rms; r=$?
ok "the first rm batch refused by the runner: no source file deleted, both items listed, T whole" \
    '[[ $TA_C == 1 && $r == 0 && $RMN == 0 && ${#EP[@]} == 2 ]] && left "$S/d" && kept "$S/a" "" && wass && same && safe' "$WHY seen $TA_C rm $RMN"
fx f:d/x=X f:d/s/y=Y f:a=A; all; : > "$TMP/rmw/rm.log"; rm_refused 2; mov; rm_refused_off; rms; r=$?
n=0; for f in a d/x d/s/y; do if [[ -e $S/$f ]]; then n=$(( n + 1 )); fi; done
ok "… the second: the first batch's file deleted, every other source file stays and its item is listed, T whole" \
    '[[ $TA_C == 2 && $r == 0 && $RMN == 1 && $RMF == 1 && $n == 2 && ${#EP[@]} -ge 1 ]] && same && safe' "$WHY seen $TA_C rm $RMN $RMF left $n"

kt_test_section "027: a real second device"
# a folder of the test's own there, removed at the end; both it and J pass as the jail
XDEV='' D2=''
fx f:a=A f:d/x=X f:d/s/y=Y d:d/v
fv.fm.jobNew x; fv.fm.jobStage "$J"
DEV2=(/dev/shm)
# (another drive only on a CI runner: not a user's)
if [[ -n ${GITHUB_ACTIONS-} ]]; then DEV2+=(/mnt /c /cygdrive/c /d /cygdrive/d); fi
for x in "${DEV2[@]}"; do
    if [[ -z $D2 && -d $x && -w $x ]] && D2=$(mktemp -d "$x/kfm-test-XXXXXX" 2>/dev/null) && [[ -n $D2 ]]; then
        q=("$S/." "$D2/.") o1=(); fv.fm._cfStat q o1 || :
        if [[ -z ${o1[0]-} || -z ${o1[1]-} || ${o1[0]%% *} == "${o1[1]%% *}" ]]; then rmdir -- "$D2"; D2=''; fi
    else D2=${D2:-}; fi
done
fv.fm.jobEnd
if [[ -n $D2 ]]; then
    eval "t_jd_$(declare -f fv.fm._jailD)"
    fv.fm._jailD() { t_jd_fv.fm._jailD "$@" || { local KFM_JAIL=$J; t_jd_fv.fm._jailD "$@"; }; }
    T0=$T T=$D2/t KFM_JAIL=$(cd "$D2" && pwd -P); mkdir -- "$T"
    if (( LNK )); then lnk ../d/x "$S/d/l"; fmt_manifest "$S" SB; fi
    all; mov; left=(); fmt__gl; left=("$T"/.kfm-* "$D2"/.kfm-*); fmt__gl_off
    ok "to $D2: by its device, copied, compared, deleted" '[[ ${RTS[*]} == "c c" && ${#EP[@]} == 0 && ${#left[@]} == 0 ]] && same && gone a d && safe' "$WHY ${RTS[*]} $FMT_DIFF"
    T=$T0; fx f:m/x=new f:m/s/y=Y; T=$D2/t
    mkdir -- "$T/m"; printf Z > "$T/m/z"; printf old > "$T/m/x"; IT=("$S/m"); mov all
    ok "… a merge" '[[ ${RTS[*]} == c && ${#EP[@]} == 0 ]] && cont "$T/m/x" new && cont "$T/m/z" Z && cont "$T/m/s/y" Y && gone m && safe old' "$WHY"
    T=$T0 KFM_JAIL=$J
    unset -f fv.fm._jailD; eval "$(declare -f t_jd_fv.fm._jailD | sed '1s/t_jd_//')"
    d2rm
else skip "a real second device" "none that can be written here"; fi

fmt_assert_untouched "$TMP/canary"
chmod -R -- u+rwx "$J" 2>/dev/null
kt_test_log "027_MoveAcross.sh completed"
