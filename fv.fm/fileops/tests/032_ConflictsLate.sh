#!/usr/bin/env bash
# 032_ConflictsLate.sh - a copy whose target changes under it (stage 19; PLAN
# §6.4, §6.5), with the unit loaded in this shell (mutants.sh reaches every
# assertion), on fm_copylib.sh's fixtures, fake tools and seams and
# fm_conflictlib.sh's helpers. The rest of the conflicts: 025_Conflicts.sh.
#   * late conflicts: written, replaced by a file with an old date, of the same size
#     and date, dated in the future, appeared, kind changed, a folder of T
#     become a link, before the finish and in the batch's own process;
#   * a staged copy that vanishes, what is there afterwards unreadable, a target gone
#     while they are read: told, never taken for a copy;
#   * the batches (mv -n / -f, never a process per file), a folder of T on another
#     device, a target that cannot be read before, a find without the
#     format.

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fm_testlib.sh"
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fm_navlib.sh"
fm_init "$(basename "$0" .sh)" "$@"
fmn_init
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fm_copylib.sh"
source "$FM_SUITE_DIR/fm_conflictlib.sh"   # (fm_copylib.sh changed the folder: BASH_SOURCE may be relative)

kt_test_section "032: late conflicts"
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
# gmv FROM TO — a folder renamed (Windows refuses while a scanner looks into it: again, up to 5 s)
gmv() { local i; for (( i = 0; i < 50; i++ )); do if mv -- "$1" "$2" 2>/dev/null; then return 0; fi; sleep 0.1; done; return 1; }
if (( LNK )); then
    for f in before "in the batch, before"; do
        fx f:m/x=new f:m/y=new f:m/s/x=new f:m/s/y=new f:b=1; mkdir "$J/other"; printf keep > "$J/other/x"; fxt f:m/x=old f:m/s/x=old f:b=old; all
        relnkc "$J/other" "$T/m/s"; w="gmv \"\$T/m/s\" \"\$J/moved\" && $REPLY"
        if [[ $f == before ]]; then BFIN=$w; else GAP='if [[ ! -L $T/m/s && ! -e $J/moved ]]; then '"$w"'; fi'; fi
        pol all; GAP=''
        fmt__ls "$J/other"
        ok "a folder of T become a link to another $f the finish's mv: nothing goes through it" \
            '[[ ${#EP[@]} == 1 && ${#FMT__HAVE[@]} == 1 ]] && em "$S/m" "copied without " && cont "$J/other/x" keep && cont "$J/moved/x" old && [[ ! -e $J/moved/y ]] && isl "$T/m/s" && cont "$T/b" 1 && clean' "$WHY"
    done
    fx f:m/s/x=new f:m/s/y=new; mkdir -p -- "$J/other/m/s"; printf keep > "$J/other/m/s/x"; fxt f:m/s/x=old; all
    relnkc "$J/other/m" "$T/m"; GAP='if [[ ! -L $T/m && ! -e $J/moved ]]; then gmv "$T/m" "$J/moved" && '"$REPLY"'; fi'; pol all; GAP=''
    ok "… its parent, to one of the same names outside the target" '[[ ${#EP[@]} == 1 ]] && cont "$J/other/m/s/x" keep && [[ ! -e $J/other/m/s/y ]] && cont "$J/moved/s/x" old && clean' "$WHY"
    # (a link in T to a folder of T itself, as deep: only the names on the way tell)
    fx f:m/s/x=new f:m/s/y=new; fxt f:m/s/x=old f:n/own/x=old; all
    relnkc "$T/n/own" "$T/m/s"; GAP='if [[ ! -L $T/m/s ]]; then gmv "$T/m/s" "$J/moved" && '"$REPLY"'; fi'; pol all; GAP=''
    ok "… to a folder of the target itself" '[[ ${#EP[@]} == 1 ]] && cont "$T/n/own/x" old && [[ ! -e $T/n/own/y ]] && cont "$J/moved/x" old && clean' "$WHY"
    fx f:m/s/x=new f:m/s/y=new; fxt f:m/s/x=old f:m/s2/x=old; all
    relnkc "$T/m/s2" "$T/m/s"; GAP='if [[ ! -L $T/m/s ]]; then gmv "$T/m/s" "$J/moved" && '"$REPLY"'; fi'; pol all; GAP=''
    ok "… to its sibling" '[[ ${#EP[@]} == 1 ]] && cont "$T/m/s2/x" old && no "$T/m/s2/y" && cont "$J/moved/x" old && no "$J/moved/y" && clean' "$WHY"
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
fx f:a=new f:b=new f:n=new f:m/x=new f:m/y=new; fxt f:a=old f:b=old f:m/x=old; all
if ln -- "$T/m/x" "$T/m/x2" 2>/dev/null; then printf new > "$S/m/x2"; fmt_manifest "$S" SB; fi
GAP='rm -f -- "$T"/.kfm-job-*/a "$T"/.kfm-job-*/n "$T"/.kfm-job-*/m/x'; pol all; GAP=''
ok "a staged copy vanishes (a virus scanner): the old file is there and listed, not taken for replaced" '[[ ${#EP[@]} == 3 ]] && em "$S/a" "not copied: $LOST" && em "$S/n" "$LOST" && em "$S/m" "copied without 1 entry: x (not copied: $LOST)" && cont "$T/a" old && cont "$T/m/x" old && cont "$T/b" new && cont "$T/m/y" new && no "$T/n" && clean' "$WHY"
rm -rf -- "$T"; mkdir "$T"; fxt f:a=old f:b=old f:m/x=old
GAP='rm -f -- "$T"/.kfm-job-*/a; if [[ ! -e $T/a- ]]; then printf theirs > "$T/a-"; mv -f -- "$T/a-" "$T/a"; fi'; pol all; GAP=''
ok "… and the target is another's file by then: the same" '[[ ${#EP[@]} == 1 ]] && em "$S/a" "$CHANGED" && cont "$T/a" theirs && cont "$T/b" new && clean' "$WHY"
# (before the finish has looked: only what the question's walk met tells)
fx f:a=new f:m/x=new f:m/y=new f:m/z=new f:m/s/x=new f:m/s/n=new f:m/w/i=1 f:m/w/k=1 f:m/v/i=1 f:m/v/d/j=1; fxt f:a=old f:m/x=old f:m/z=old f:m/s/x=old; all
BFIN='rm -rf -- "$T"/.kfm-job-*/m/x "$T"/.kfm-job-*/m/y "$T"/.kfm-job-*/m/s "$T"/.kfm-job-*/m/w/k "$T"/.kfm-job-*/m/v'; pol all
ok "staged copies gone before the finish, cp's status 0: each listed, a folder once, one below a new folder too; the rest placed" '[[ ${#EP[@]} == 1 ]] && em "$S/m" "copied without 5 entries" "x (not copied: $LOST)" "y (not copied: $LOST)" "s (not copied: $LOST)" "w/k (not copied: $LOST)" "v (not copied: $LOST)" && cont "$T/a" new && cont "$T/m/x" old && no "$T/m/y" && cont "$T/m/z" new && cont "$T/m/s/x" old && cont "$T/m/w/i" 1 && no "$T/m/v" && clean' "$WHY"
rm -rf -- "$T"; mkdir "$T"; fxt f:m/x=old f:m/z=old f:m/s/x=old; IT=("$S/m")
BFIN='rm -rf -- "$T"/.kfm-job-*/m/x "$T"/.kfm-job-*/m/s'; pol skip
ok "… one that was to be skipped is not missed" '[[ ${#EP[@]} == 1 ]] && em "$S/m" "copied without 1 entry: s (not copied: $LOST)" && cont "$T/m/x" old && cont "$T/m/y" new && clean' "$WHY"
rm -rf -- "$T"; mkdir "$T"; fxt f:m/x/keep=old f:m/z=old f:m/v=old; IT=("$S/m")
BFIN='rm -rf -- "$T"/.kfm-job-*/m/x "$T"/.kfm-job-*/m/v'; pol all
ok "… one that was refused: listed for that" '[[ ${#EP[@]} == 1 ]] && em "$S/m" "copied without 2 entries: " "x ($FOLDER)" "v ($FILE)" && cont "$T/m/x/keep" old && cont "$T/m/z" new && cont "$T/m/v" old && clean' "$WHY"
fx f:m/x=new f:m/trunc=0123456789 f:m/s/trunc=0123456789 f:m/y=new; fxt f:m/x=old f:m/trunc=old f:m/s/k=old; all; fbon half; pol all; fboff
ok "… one that cp has said something about: listed once" '[[ ${#EP[@]} == 1 ]] && em "$S/m" "copied without 2 entries: " && cont "$T/m/x" new && cont "$T/m/trunc" old && no "$T/m/s/trunc" && clean' "$WHY"
fx f:m/x=new f:m/y=new f:m/w/i=1 f:m/z=new; fxt f:m/x=old f:m/z=old; all; NOSB=1
BHERE='for f in "$S" "$T"/.kfm-job-*; do rm -rf -- "$f/m/x" "$f/m/y" "$f/m/w"; done'; pol all
ok "… gone from the source too: only the one to be replaced is told" '[[ ${#EP[@]} == 1 ]] && em "$S/m" "copied without 1 entry: x (it is no longer there)" && cont "$T/m/x" old && no "$T/m/y" && cont "$T/m/z" new && clean' "$WHY"
unset NOSB
fx f:a=new f:b=new f:c=new; fxt f:a=old f:b=old f:c=old; all
GAP='rm -f -- "$T"/.kfm-job-*/c'; hold mv 1; pol all; TICK=''; GAP=''; fboff
ok "… and the finish is cancelled: the one replaced is known, the other two listed, each for its reason" '[[ $RC == 3 && "${EP[*]-}" == "$S/b $S/c" ]] && em "$S/b" "not copied (cancelled)" && em "$S/c" "$LOST" && cont "$T/a" new && cont "$T/b" old && cont "$T/c" old && clean' "$WHY"
# ST2 CODE: run after what is there after the mv was read (t_o its lines); STC how often that was
eval "t_st2_$(declare -f fv.fm._cfStat)"
STC=0 ST2=''
fv.fm._cfStat() { local r=0; t_st2_fv.fm._cfStat "$@" || r=$?; if [[ $1 == __fvmw_rp ]]; then STC=$(( STC + 1 )); local -n t_o=$2; local i; for i in "${!t_o[@]}"; do if [[ ${__fvmw_rp[i]} == "$T/a" ]]; then eval "$ST2"; fi; done; fi; return "$r"; }
fx f:a=new f:b=new f:c=new f:m/x=new; fxt f:a=old f:b=old f:c=old f:m/x=old; all; pol all; r=$STC
VAN='rm -f -- "$T"/.kfm-job-*/b'
rm -rf -- "$T"; mkdir "$T"; fxt f:a=old f:b=old f:c=old f:m/x=old; ST2='t_o[i]=""' GAP=$VAN; pol all; GAP=''
ok "an mv that failed, and what is there cannot be read: 'could not be checked', not 'copied'; an mv of status 0 is believed" '[[ $r == 0 && $STC == 1 && ${#EP[@]} == 2 ]] && em "$S/a" "$UNSURE" && em "$S/b" "$LOST" && cont "$T/a" new && cont "$T/b" old && cont "$T/c" new && cont "$T/m/x" new && clean' "$r $STC $WHY"
# (Cygwin on a FAT: the inode is made of the path, so it stays; the date does not)
rm -rf -- "$T"; mkdir "$T"; fxt f:a=old f:b=old f:c=old f:m/x=old; fmt_touch 200101010101 "$T/a"; GAP=$VAN
ST2='t_l=${__fvmc_id[ka]}; t_l=${t_l%"${t_l#* * }"}; t_o[i]=$t_l${t_o[i]#* * }'; pol all; GAP='' ST2=''
ok "… the inode of before with another date: not known either" '[[ ${#EP[@]} == 2 ]] && em "$S/a" "$UNSURE" && em "$S/b" "$LOST" && cont "$T/a" new && cont "$T/c" new && clean' "$WHY"
unset -f fv.fm._cfStat; eval "$(declare -f t_st2_fv.fm._cfStat | sed '1s/t_st2_//')"
eval "t_cr_$(declare -f fv.fm._cfR)"
fv.fm._cfR() { if [[ -n $CR ]]; then rm -f -- "$T/a"; CR=''; fi; t_cr_fv.fm._cfR "$@"; }
fx f:a=new f:b=new; fxt f:a=old f:b=old; all; CR=1 GAP='if [[ ! -e $TMP/gap2 ]]; then : > "$TMP/gap2"; printf theirs > "$T/a"; fi'; pol all; GAP=''
unset -f fv.fm._cfR; eval "$(declare -f t_cr_fv.fm._cfR | sed '1s/t_cr_//')"
ok "a target written in the last moment, then deleted: placed as a new one, not listed" '[[ ${#EP[@]} == 0 ]] && cont "$T/a" new && cont "$T/b" new && clean' "$WHY"
# CMDK[K]: run right before the K-th identity command (of the job's own, not of a batch's process)
eval "t_cc_$(declare -f fv.fm._cfCmd)"
CMDN=0 CMDK=()
fv.fm._cfCmd() { if [[ $BASHPID == "$$" && -n ${CMDK[CMDN]-} ]]; then eval "${CMDK[CMDN]}"; fi; CMDN=$(( CMDN + 1 )); t_cc_fv.fm._cfCmd "$@"; }
fx f:a=new f:b=new f:c=new f:m/x=new; fxt f:a=old f:b=old f:c=old f:m/x=old; all
CMDN=0 CMDK=('rm -f -- "$T/b"'); pol all
ok "a target gone while they are read, before the question: only it is not known, and placed as a new one" '[[ ${#EP[@]} == 0 ]] && cont "$T/a" new && cont "$T/b" new && cont "$T/c" new && cont "$T/m/x" new && clean' "$WHY"
rm -rf -- "$T"; mkdir "$T"; fxt f:a=old f:b=old f:c=old f:m/x=old
CMDN=0 CMDK=('rm -f -- "$T/b"' 'rm -f -- "$T/c"'); pol all
ok "… and another at the second look: none of them is known, none replaced" '[[ ${#EP[@]} == 2 ]] && em "$S/a" "could not be checked" && em "$S/m" "" && cont "$T/a" old && cont "$T/m/x" old && cont "$T/b" new && cont "$T/c" new && clean' "$WHY"
rm -rf -- "$T"; mkdir "$T"; fxt f:a=old f:b=old f:c=old f:m/x=old
CMDN=0 CMDK=('' fv.fm._jcancel) GAP=$VAN; pol all; CMDK=() GAP=''
ok "cancelled while what is there after an mv that failed is read: read all the same" '[[ $RC == 3 && ${#EP[@]} == 1 ]] && em "$S/b" "$LOST" && cont "$T/a" new && cont "$T/b" old && cont "$T/c" new && cont "$T/m/x" new && clean' "$WHY"
fx f:a=new f:b=new f:c=new f:d=new; fxt f:b=old f:c=old f:d=old; all
CMDN=0 CMDK=('' 'rm -f -- "$T/c"') GAP=$VAN; pol all; CMDK=() GAP=''
ok "after an mv that failed, a target deleted while they are read: the others told right" '[[ ${#EP[@]} == 2 ]] && em "$S/b" "$LOST" && em "$S/c" "$LOST" && cont "$T/a" new && cont "$T/b" old && cont "$T/d" new && clean' "$WHY"
unset -f fv.fm._cfCmd; eval "$(declare -f t_cc_fv.fm._cfCmd | sed '1s/t_cc_//')"
# (the same in the batch's process, right before its mv: INB the code, INK how often)
INB='' INK=0
fv.fm._cfCmd() { if [[ $BASHPID != "$$" && -n $INB && ! -e $TMP/inb$INK ]]; then : > "$TMP/inb$INK"; INK=$(( INK - 1 )); eval "$INB"; fi; t_cc_fv.fm._cfCmd "$@"; }
fx f:a=new f:b=new f:c=new f:d=new; fxt f:a=old f:b=old f:c=old f:d=old; all; rm -f -- "$TMP"/inb*
INB='rm -f -- "$T/b"' INK=1; GAP='printf theirs > "$T/d"'; pol all; GAP=''
ok "a target that goes between the batch's look and its reading: the others replaced, it is placed as a new one" '[[ ${#EP[@]} == 1 && -e $TMP/inb1 ]] && em "$S/d" "$CHANGED" && cont "$T/a" new && cont "$T/b" new && cont "$T/c" new && cont "$T/d" theirs && clean' "$WHY"
rm -rf -- "$T"; mkdir "$T"; fxt f:a=old f:b=old f:c=old f:d=old; rm -f -- "$TMP"/inb*
INB='if (( INK )); then rm -f -- "$T/b"; else rm -f -- "$T/c"; fi' INK=2; pol all; INB=''
ok "… and another at the second reading: nothing that was not read is replaced" '[[ ${#EP[@]} == 2 ]] && em "$S/a" "$CHANGED" && em "$S/d" "$CHANGED" && cont "$T/a" old && cont "$T/b" new && cont "$T/c" new && cont "$T/d" old && clean' "$WHY"
unset -f fv.fm._cfCmd; eval "$(declare -f t_cc_fv.fm._cfCmd | sed '1s/t_cc_//')"
fx f:m/y=new; fxt f:m/x=old; all
fbon real; printf '%s\n' "$T/m/y" > "$FB/mvmode"; pol all; fboff
ok "… right before mv's own rename: mv -n keeps it" '[[ ${#EP[@]} == 1 ]] && em "$S/m" "y ($LATE)" && cont "$T/m/y" theirs && clean' "$WHY"
fx f:a=new f:m/x=new; fxt f:a=old f:m/x=old; all; mv0=$J/t-old
BFIN='if mv -- "$T" "$mv0" 2>/dev/null; then mkdir -p -- "$T/m"; printf 2 > "$T/a"; printf 2 > "$T/m/x"; MOVED=1; fi'; MOVED=0; pol all
if (( MOVED && FDTELLS )); then ok "T itself renamed and replaced before the finish: the new one untouched" 'cont "$T/a" 2 && cont "$T/m/x" 2 && [[ ${#EP[@]} == 2 ]] && clean' "$WHY"; fi

kt_test_section "032: the batches"
fx f:a=n f:b=n f:c=n f:d=n f:e=n f:m/a=n f:m/b=n f:m/c=n f:m/d=n f:m/s/a=n; fxt f:a=old f:b=old f:c=old f:m/a=old f:m/b=old f:m/s/z=old; all
fbon real; pol all; mapfile -d '' -t MV < "$FB/mv.log"; fboff
n=0 k='' x=''
for f in "${MV[@]}"; do case $f in @@) n=$(( n + 1 )) ;; -n|-f) k+=$f ;; --|./) ;; ./.kfm-job-*/?|../.kfm-job-*/m/?|../../.kfm-job-*/m/s/a) ;; *) x+=" $f" ;; esac; done
ok "a process per folder and kind: five mv, -n or -f, the operands of S from inside the folder, into ./" '[[ $n == 5 && -z $x && ${#EP[@]} == 0 ]] && [[ ${k//-n/} == -f-f && ${k//-f/} == -n-n-n ]] && cont "$T/m/a" n && cont "$T/m/s/a" n && cont "$T/m/s/z" old && clean' "$n $k [$x] ${MV[*]} $WHY"
JMN0=$__FV_FM_JMN; __FV_FM_JMN=2 __FV_FM_BMN=2; rm -rf -- "$T"; mkdir "$T"; fxt f:a=old f:b=old f:c=old f:m/a=old f:m/b=old f:m/c=old; BFIN='printf theirs > "$T/m/b"; printf theirs > "$T/c"'; pol all; __FV_FM_JMN=$JMN0 __FV_FM_BMN=$JMN0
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
x=''; if [[ $(stat -c %d "$T" 2>/dev/null) == [0-9]* ]]; then x=2; elif [[ $(stat -f %d "$T" 2>/dev/null) == [0-9]* ]]; then x=3; fi
if [[ -n $x ]]; then
    rm -rf -- "$T"; mkdir "$T"; fxt f:a=old f:m/a=old f:m/b=old
    mkdir "$TMP/ff"; fmt__which find "$TMP/ff" || exit 1
    printf '#!%s\nfor a; do if [[ $a == *%%C@* ]]; then printf 1 >> %q; printf "find: bad format\\n" >&2; exit 1; fi; done\nexec %q "$@"\n' "$BASH" "$TMP/ff/n" "$REPLY" > "$TMP/ff/find"; chmod +x "$TMP/ff/find"
    PATH=$TMP/ff:$PATH0; hash -r; __FV_FM_JIF=''; pol skip; BFIN='printf theirs > "$T/m/b"'; pol all; fboff; { IFS= read -r w || :; } < "$TMP/ff/n"
    ok "a find without that format: stat tells the same, probed once" '[[ $__FV_FM_JIF == "$x" && $w == 1 && ${#EP[@]} == 1 ]] && em "$S/m" "b ($CHANGED)" && cont "$T/a" n && cont "$T/m/a" n && cont "$T/m/b" theirs && clean' "JIF $__FV_FM_JIF [$x] $w $WHY"
    fmt__which find "$TMP/ff" || exit 1
    printf '#!%s\nfor a; do if [[ $a == *%%C@* ]]; then printf "%%s\\n" "not a 4.2 line|1.5"; exit 0; fi; done\nexec %q "$@"\n' "$BASH" "$REPLY" > "$TMP/ff/find"
    rm -rf -- "$T"; mkdir "$T"; fxt f:a=old f:m/a=old f:m/b=old; PATH=$TMP/ff:$PATH0; hash -r; __FV_FM_JIF=''; pol skip; pol all; fboff
    ok "a find that prints something else with status 0: not taken" '[[ $__FV_FM_JIF == "$x" && ${#EP[@]} == 0 ]] && cont "$T/a" n && cont "$T/m/b" n && clean' "JIF $__FV_FM_JIF [$x] $WHY"
    # (FreeBSD's find: `%T@` is whole seconds)
    fmt__which find "$TMP/ff" || exit 1
    printf '#!%s\nfor a; do shift; set -- "$@" "${a//@/s}"; done\nexec %q "$@"\n' "$BASH" "$REPLY" > "$TMP/ff/find"
    rm -rf -- "$T"; mkdir "$T"; fxt f:a=old f:m/a=old f:m/b=old; PATH=$TMP/ff:$PATH0; hash -r; __FV_FM_JIF=''; pol skip
    BFIN='touch -r "$T/m/b" -- "$TMP/ref"; printf OLD > "$T/m/b"; touch -r "$TMP/ref" -- "$T/m/b"'; pol all; fboff
    ok "a find that gives whole seconds: stat again; a write of the same size in the same second is seen" '[[ $__FV_FM_JIF == "$x" && ${#EP[@]} == 1 ]] && em "$S/m" "b ($CHANGED)" && cont "$T/a" n && cont "$T/m/a" n && cont "$T/m/b" OLD && clean' "JIF $__FV_FM_JIF [$x] $WHY"
fi

fmt_assert_untouched "$TMP/canary"
chmod -R -- u+rwx "$J" 2>/dev/null
kt_test_log "032_ConflictsLate.sh completed"
