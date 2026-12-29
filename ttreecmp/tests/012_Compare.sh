#!/usr/bin/env bash
# Compare - ttreecmp.compare and ttreecmp.why: an exact copy placed whole (all complete,
# TTREECMP_FILES every non-folder entry, TTREECMP_FOLDERS every folder bottom-up), the same with an
# empty P (all kept), with `-` (all of B placed), without one (refused), -a MAX, each kind of
# mismatch keeping its whole item out of TTREECMP_FILES / TTREECMP_FOLDERS, extras information only
# (TTREECMP_EXTRA), H1: a late conflict, a merge's skipped or kept target (placed paths, a prefix that
# is not a folder), case folding (README / Readme one file), the copy the source or a hard link to it,
# a link copied as a link; `?` and `-` never equal, counts that differ, bad names; a big compare in a
# job cancelled between its parts. FM_TTREECMP_FILE=FILE: that copy of the unit.

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/tc_testlib.sh"
tc_init "$0" "$@"
tc_fixture

kt_test_section "012: the compare (S3)"
tc_clean
rm -rf -- "$DST"; mkdir -p -- "$DST"
if (( LNKN )); then MSYS=winsymlinks:nativestrict CYGWIN=winsymlinks:nativestrict cp -R -P -p -- "$SRC/d" "$SRC/top" "$DST/" 2>/dev/null
else env -u MSYS -u CYGWIN cp -R -P -p -- "$SRC/d" "$SRC/top" "$DST/" 2>/dev/null; fi
# (cp -R -P makes each link as it meets it, in its own order: under
# nativestrict one whose target is not copied yet fails on MSYS2 / Cygwin
# — the copy's links made again here, after their targets,
# the way the source's were)
if (( LNK )); then
    for l in lnk:a sub/up:../a dl:sub; do
        p=$DST/d/${l%%:*}
        [[ -L $p ]] && continue
        rm -rf -- "$p"
        if (( LNKN )); then MSYS=winsymlinks:nativestrict CYGWIN=winsymlinks:nativestrict ln -s -- "${l#*:}" "$p" 2>/dev/null
        else env -u MSYS -u CYGWIN ln -s -- "${l#*:}" "$p" 2>/dev/null; fi
    done
fi
ID=("$DST/d" "$DST/top" "$DST/missing")
# (P: what the job placed — here each item whole, `.`)
PW_i=(0 1 2) PW_p=(. . .)
t_job
tc_read IS MA
tc_read ID MB
ttreecmp.compare MA MB PW; rc=$?; n=$RESULT
nf=0 nd=0 fbad='' dbad=''
for j in "${!MA_i[@]}"; do
    [[ ${MA_i[j]} == 2 ]] && continue
    p=${MA_r[MA_i[j]]}${MA_p[j]:+/${MA_p[j]}}
    if [[ ${MA_k[j]} == d ]]; then nd=$(( nd + 1 )); inarr TTREECMP_FOLDERS "$p" || dbad+="[$p]"; else nf=$(( nf + 1 )); inarr TTREECMP_FILES "$p" || fbad+="[$p]"; fi
done
# (cbad: what the copy lacks, by bash's own tests: a test-side check)
cbad=''
for j in "${!MA_i[@]}"; do
    [[ ${MA_i[j]} == 2 ]] && continue
    p=${ID[MA_i[j]]}${MA_p[j]:+/${MA_p[j]}}
    [[ -e $p || -L $p ]] || cbad+="[$p]"
done
ok "an exact copy (cp -R -P -p), each item placed whole: items 0 and 1 complete, the missing item gone (RESULT 2), nothing extra (TTREECMP_EXTRA 0 0 0)" '[[ $rc == 0 && $n == 2 && -z ${TTREECMP_VERDICT[0]} && -z ${TTREECMP_VERDICT[1]} && ${TTREECMP_VERDICT[2]} == gone && "${TTREECMP_EXTRA[*]}" == "0 0 0" ]]' "rc $rc n $n TTREECMP_VERDICT [${TTREECMP_VERDICT[*]}] TTREECMP_EXTRA [${TTREECMP_EXTRA[*]}] copy lacks [$cbad]"
ok "… TTREECMP_FILES = every non-folder source entry (the LF names whole), TTREECMP_FOLDERS = every source folder, nothing else" '[[ -z $fbad && -z $dbad && ${#TTREECMP_FILES[@]} == "$nf" && ${#TTREECMP_FOLDERS[@]} == "$nd" ]]' "TTREECMP_FILES ${#TTREECMP_FILES[@]}/$nf TTREECMP_FOLDERS ${#TTREECMP_FOLDERS[@]}/$nd miss F $fbad D $dbad"
ok "… TTREECMP_FOLDERS bottom-up (no folder before one inside it), the item's own folder last of its item" 'bottomup TTREECMP_FOLDERS && (( ${#TTREECMP_FOLDERS[@]} )) && [[ ${TTREECMP_FOLDERS[${#TTREECMP_FOLDERS[@]}-1]} == "$SRC/d" ]]'
bad=''; for p in "${TTREECMP_FILES[@]}"; do if [[ $p != "$SRC/"* ]]; then bad+="[$p]"; fi; done
ok "… only source paths" '[[ -z $bad ]]' "$bad"
P0_i=() P0_p=()
ttreecmp.compare MA MB P0; rc=$?; n=$RESULT
ok "the same copy with no P (nothing placed by the job): nothing verified — every item kept=N (the gone one gone), TTREECMP_FILES TTREECMP_FOLDERS empty" '[[ $rc == 0 && $n == 0 && ${TTREECMP_VERDICT[0]} == kept=* && ${TTREECMP_VERDICT[1]} == kept=1 && ${TTREECMP_VERDICT[2]} == gone && ${#TTREECMP_FILES[@]} == 0 && ${#TTREECMP_FOLDERS[@]} == 0 ]]' "rc $rc n $n TTREECMP_VERDICT [${TTREECMP_VERDICT[*]}]"
tj_end
# (the mismatches, one per item)
tc_clean
M=$T/m
rm -rf -- "$M"
tc_tree "$M" f:s/i0/a=aa f:s/i0/b=bb f:s/i1/a=aa f:s/i2/a=aa d:s/i2/k f:s/i3/a=aa f:s/i4/a=aa f:s/i5/a=aa >/dev/null
cp -R -p -- "$M/s" "$M/c"
rm -f -- "$M/c/i0/b"
printf 'aaa' > "$M/c/i1/a"
rm -rf -- "$M/c/i2/k"; : > "$M/c/i2/k"
: > "$M/c/i3/new"
rm -rf -- "$M/c/i5"
IA=("$M/s/i0" "$M/s/i1" "$M/s/i2" "$M/s/i3" "$M/s/i4" "$M/s/i5")
IB=("$M/c/i0" "$M/c/i1" "$M/c/i2" "$M/c/i3" "$M/c/i4" "$M/c/i5")
PM_i=(0 1 2 3 4 5) PM_p=(. . . . . .)
t_job
tc_read IA MA
tc_read IB MB
ttreecmp.compare MA MB PM; rc=$?; n=$RESULT
ok "one mismatch per item: missing=1, size=1, kind=1, an extra entry (complete: TTREECMP_EXTRA 1, M2), complete, the copy gone (missing=2); RESULT 2" \
    '[[ $rc == 0 && $n == 2 && "${TTREECMP_VERDICT[*]}" == "missing=1 size=1 kind=1   missing=2" && "${TTREECMP_EXTRA[*]}" == "0 0 0 1 0 0" ]]' "rc $rc n $n TTREECMP_VERDICT [${TTREECMP_VERDICT[*]}] TTREECMP_EXTRA [${TTREECMP_EXTRA[*]}]"
ok "… TTREECMP_FILES and TTREECMP_FOLDERS hold items 3 and 4's entries only: a mismatch anywhere keeps the whole item's source" '[[ "${TTREECMP_FILES[*]}" == "$M/s/i3/a $M/s/i4/a" && "${TTREECMP_FOLDERS[*]}" == "$M/s/i4 $M/s/i3" ]]' "TTREECMP_FILES [${TTREECMP_FILES[*]}] TTREECMP_FOLDERS [${TTREECMP_FOLDERS[*]}]"
w=''
for k in 0 1 2 3 4 5; do ttreecmp.why "$k"; w+="$RESULT|"; done
ok "ttreecmp.why in words" '[[ $w == "1 missing in the copy|1 of another size in the copy|1 of another kind in the copy|||2 missing in the copy|" ]]' "$w"
ttreecmp.why x; rc=$?
ok "ttreecmp.why of a word that is not an item number: rc 2, RESULT ''" '[[ $rc == 2 && -z $RESULT ]]'
tj_end
# (H1: what the job placed decides. a: a late conflict — mv -n left the
# staged copy, the target y1 was there before, the same size; b: a merge
# that skipped a (or kept an older target), placed b and sub; c: two items
# copied to names equal ignoring case — one file where the case is folded;
# d: the copy the source itself, or a hard link to it; e: a link item copied
# as a link — the same name, another folder, its target the same file)
tc_clean
H=$T/h
rm -rf -- "$H"
tc_tree "$H" f:s/y0=yy f:s/y1=yy f:t/y0=yy f:t/y1=yy f:s/d/a=1 f:s/d/b=22 f:s/d/sub/c=333 f:s/d/sub/cd=4444 f:t/d/a=9 f:t/d/b=22 f:t/d/sub/c=333 f:t/d/sub/cd=4444 \
    f:s1/README=aa f:s2/Readme=bb d:t2 f:x=xx f:s/h=hh >/dev/null
cp -p -- "$H/s1/README" "$H/t2/README"
cp -p -- "$H/s2/Readme" "$H/t2/Readme"
CF=0; if [[ $H/t2/README -ef $H/t2/Readme ]]; then CF=1; fi
# (H1': folding needs no locale — Unicode case (Été / été), NFC / NFD,
# two folders — each pair one file only where the file system folds it)
NFC=$'\xc3\xa9' NFD=$'e\xcc\x81'
mkdir -p -- "$H/s3" "$H/s4" "$H/s5" "$H/s6" "$H/t3" "$H/t4" "$H/s7/DIR" "$H/s8/dir" "$H/t5/DIR" "$H/t5/dir"
printf cc > "$H/s3/Été"; printf dd > "$H/s4/été"
cp -p -- "$H/s3/Été" "$H/t3/Été"; cp -p -- "$H/s4/été" "$H/t3/été"
printf ee > "$H/s5/x$NFC"; printf ff > "$H/s6/x$NFD"
cp -p -- "$H/s5/x$NFC" "$H/t4/x$NFC"; cp -p -- "$H/s6/x$NFD" "$H/t4/x$NFD"
printf 1 > "$H/s7/DIR/a"; printf 22 > "$H/s7/DIR/b"; printf 1 > "$H/s8/dir/a"; printf 22 > "$H/s8/dir/b"
cp -p -- "$H/s7/DIR/a" "$H/s7/DIR/b" "$H/t5/DIR/"; cp -p -- "$H/s8/dir/a" "$H/s8/dir/b" "$H/t5/dir/"
CU=0; if [[ $H/t3/Été -ef $H/t3/été ]]; then CU=1; fi
CN=0; if [[ $H/t4/x$NFC -ef $H/t4/x$NFD ]]; then CN=1; fi
CD=0; if [[ $H/t5/DIR -ef $H/t5/dir ]]; then CD=1; fi
mkdir -p -- "$H/s9"; printf zz > "$H/s9/mid"; cp -p -- "$H/s9/mid" "$H/t2/mid"
HL=0; if ln -- "$H/s/h" "$H/t/h" 2>/dev/null && [[ $H/s/h -ef $H/t/h ]]; then HL=1; fi
AL=0
if ln -s -- "$H/x" "$H/s/la" 2>/dev/null &&
    ln -s -- "$H/x" "$H/t/la" 2>/dev/null &&
    [[ -L $H/s/la && -L $H/t/la && $H/s/la -ef $H/t/la ]]; then AL=1; fi
JA=("$H/s/y0" "$H/s/y1") JB=("$H/t/y0" "$H/t/y1")
KA=("$H/s/d") KB=("$H/t/d")
CA=("$H/s1/README" "$H/s2/Readme") CB=("$H/t2/README" "$H/t2/Readme")
DA=("$H/s/y0" "$H/s/h") DB=("$H/s/y0" "$H/t/h")
EA=("$H/s/la") EB=("$H/t/la")
UA=("$H/s3/Été" "$H/s4/été") UB=("$H/t3/Été" "$H/t3/été")
NA=("$H/s5/x$NFC" "$H/s6/x$NFD") NB=("$H/t4/x$NFC" "$H/t4/x$NFD")
GA=("$H/s7/DIR" "$H/s8/dir") GB=("$H/t5/DIR" "$H/t5/dir")
C3A=("$H/s1/README" "$H/s9/mid" "$H/s2/Readme") C3B=("$H/t2/README" "$H/t2/mid" "$H/t2/Readme")
t_job
for m in J K C D E U N G C3; do tc_read "${m}A" "M${m}A"; tc_read "${m}B" "M${m}B"; done
tj_end
P1_i=(0) P1_p=(.)
ttreecmp.compare MJA MJB P1; rc=$?; n=$RESULT
ok "H1 a: a late conflict (item 1 not in P, its target there before, the same size): kept=1, its source out of TTREECMP_FILES; item 0 placed whole: complete" \
    '[[ $rc == 0 && $n == 1 && "${TTREECMP_VERDICT[*]}" == " kept=1" && "${TTREECMP_FILES[*]}" == "$H/s/y0" ]]' "rc $rc n $n TTREECMP_VERDICT [${TTREECMP_VERDICT[*]}] TTREECMP_FILES [${TTREECMP_FILES[*]}]"
ttreecmp.why 1
ok "… ttreecmp.why: '1 in the copy not put there by this job'" '[[ $RESULT == "1 in the copy not put there by this job" ]]' "$RESULT"
w=''
for pp in 'b sub' 'a b sub' 'a b su' 'a b sub/c' ''; do
    P2_i=() P2_p=()
    for p in $pp; do P2_i+=(0) P2_p+=("$p"); done
    ttreecmp.compare MKA MKB P2; w+="${TTREECMP_VERDICT[0]}|"
done
ok "H1 b: a merge, the target's a there before (the same size) — placed b and sub: a kept (kept=1); a b sub: complete; a b su (a prefix that is not a folder): sub/c and sub/cd kept; a b sub/c: sub/cd kept (a path covers what is inside it, not a longer name); nothing placed: kept=4" \
    '[[ $w == "kept=1||kept=2|kept=1|kept=4|" ]]' "$w"
PD_i=(0 1) PD_p=(. .)
ttreecmp.compare MCA MCB PD; rc=$?
if (( CF )); then
    ok "H1 c: two items copied to README and Readme where the case is folded (one file): both alias, nothing in TTREECMP_FILES" '[[ $rc == 0 && "${TTREECMP_VERDICT[*]}" == "alias alias" && ${#TTREECMP_FILES[@]} == 0 ]]' "TTREECMP_VERDICT [${TTREECMP_VERDICT[*]}]"
    ttreecmp.why 1
    ok "… ttreecmp.why names the alias" '[[ $RESULT == *"its copy is the same file as another"* ]]' "$RESULT"
else
    ok "H1 c: README and Readme two files here (the case kept): complete, no alias" '[[ $rc == 0 && "${TTREECMP_VERDICT[*]}" == " " && ${#TTREECMP_FILES[@]} == 2 ]]' "TTREECMP_VERDICT [${TTREECMP_VERDICT[*]}]"
fi
# (H1': the compare in the C locale — no case folding there: the groups and
# -ef find them all the same)
w='' want=''
for m in C U N G; do
    LC_ALL=C ttreecmp.compare "M${m}A" "M${m}B" PD
    w+="$m:${TTREECMP_VERDICT[*]}|"
    f=CF; case $m in U) f=CU ;; N) f=CN ;; G) f=CD ;; esac
    if (( $f )); then want+="$m:alias alias|"; else want+="$m: |"; fi
done
ok "H1': under LC_ALL=C, README / Readme, Été / été, NFC / NFD é, DIR / dir (files then folders): alias where the file system made each pair one (here $CF$CU$CN$CD), else complete" '[[ $w == "$want" ]]' "[$w] want [$want]"
# (a group of three: the pair that is one file the first and the last)
P3_i=(0 1 2) P3_p=(. . .)
LC_ALL=C ttreecmp.compare MC3A MC3B P3
w=${TTREECMP_VERDICT[*]} want='  '
(( ! CF )) || want='alias  alias'
ok "… a group of three of one size (README, mid, Readme): every pair checked — the first and the last alias where folded, the middle complete" '[[ $w == "$want" ]]' "[$w] want [$want]"
# (-a MAX: the checks a compare makes at most; a group past them is alike)
PJ_i=(0 1) PJ_p=(. .)
ttreecmp.compare -a 0 MJA MJB PJ; w="${TTREECMP_VERDICT[*]}|"; ttreecmp.why 0; w+="$RESULT|${#TTREECMP_FILES[@]}|"
ttreecmp.compare -a 1 MJA MJB PJ; w+="${TTREECMP_VERDICT[*]}|"
ok "-a 0: a group (two files of one size) not checked — both alike (fail-safe), ttreecmp.why says so, TTREECMP_FILES empty; -a 1: its one check made, complete" '[[ $w == "alike alike|too many copies alike to check|0| |" ]]' "$w"
ttreecmp.compare -a -1 MJA MJB PJ; w="${TTREECMP_VERDICT[*]}|$RESULT|"; ttreecmp.compare MJA MJB PJ; w+="${TTREECMP_VERDICT[*]}|$RESULT"
ok "-a -1: nobody looks, no item is alike; without -a the default, enough for two" '[[ $w == " |2| |2" ]]' "$w"
# (P has to be said: `-` all of B placed by the job)
ttreecmp.compare MJA MJB -; w="$?${TTREECMP_VERDICT[*]}|$RESULT|${#TTREECMP_FILES[@]}"
ttreecmp.compare -a 0 MJA MJB -; w+="/$?${TTREECMP_VERDICT[*]}"
ttreecmp.compare MJA MJB; w+="/$?${#TTREECMP_VERDICT[@]}${#TTREECMP_FILES[@]}"
ttreecmp.compare MJA MJB ''; w+="/$?"
ttreecmp.compare MJA MJB - PJ; w+="/$?"
ok "P '-': every item placed whole; no P, an empty name, a word too many: rc 2, TTREECMP_VERDICT TTREECMP_FILES empty" '[[ $w == "0 |2|2/0alike alike/200/2/2" ]]' "$w"
w=''
for x in '' x 1x +1 01 -; do ttreecmp.compare -a "$x" MJA MJB PJ; w+=$?; done
ttreecmp.compare -a; w+=$?
ok "ttreecmp.compare -a without a number: rc 2" '[[ $w == 2222222 ]]' "$w"
ttreecmp.compare MDA MDB PD; rc=$?
if (( HL )); then
    ok "H1 d: the copy the source itself, the copy a hard link to the source: both alias" '[[ $rc == 0 && "${TTREECMP_VERDICT[*]}" == "alias alias" && ${#TTREECMP_FILES[@]} == 0 ]]' "TTREECMP_VERDICT [${TTREECMP_VERDICT[*]}]"
else
    ok "H1 d: the copy the source itself: alias (SKIP the hard link: ENV no ln here)" '[[ $rc == 0 && ${TTREECMP_VERDICT[0]} == alias* ]]' "TTREECMP_VERDICT [${TTREECMP_VERDICT[*]}]"
fi
if (( AL )); then
    ttreecmp.compare MEA MEB P1; rc=$?
    ok "H1 e: a link copied as a link, both to the same file: not an alias (the link itself compared, never its target): complete" '[[ $rc == 0 && -z ${TTREECMP_VERDICT[0]} && "${TTREECMP_FILES[*]}" == "$H/s/la" ]]' "TTREECMP_VERDICT [${TTREECMP_VERDICT[*]}] TTREECMP_FILES [${TTREECMP_FILES[*]}]"
else
    kt_test_start "H1 e: a link copied as a link"; kt_test_pass "SKIP: ENV no symbolic links here"
fi
# (made by hand: sizes `?`, kinds `-`, flags; paths that are nowhere)
hand() { HA_r=(/tc-no/a /tc-no/b /tc-no/c /tc-no/d /tc-no/e) HA_x=('' '' unreadable error '') HA_i=(0 1 2 3 4) HA_p=('' '' '' '' '') HA_k=(f - f f f) HA_z=('?' '' 1 1 1)
    HB_r=(/tc-no/A1 /tc-no/B1 /tc-no/C1 /tc-no/D1 /tc-no/E1) HB_x=('' '' '' '' error) HB_i=(0 1 2 3 4) HB_p=('' '' '' '' '') HB_k=(f - f f f) HB_z=('?' '' 1 1 1)
    HP_i=(0 1 2 3 4) HP_p=(. . . . .); }
hand
ttreecmp.compare HA HB HP; rc=$?
ok "never equal: a size ? on both sides, a kind - on both; the source's flags and the copy's (copy-…) keep their items; TTREECMP_FILES empty" \
    '[[ $rc == 0 && "${TTREECMP_VERDICT[*]}" == "size=1 kind=1 unreadable error copy-error" && ${#TTREECMP_FILES[@]} == 0 ]]' "rc $rc TTREECMP_VERDICT [${TTREECMP_VERDICT[*]}] TTREECMP_FILES [${TTREECMP_FILES[*]-}]"
hand
HB_r=(/A /B /C /D)
ttreecmp.compare HA HB HP; r=$?
hand
ttreecmp.compare HA __tc_x HP; r+=$?
ttreecmp.compare '' HB HP; r+=$?
ttreecmp.compare HA HB 1x; r+=$?
ok "ttreecmp.compare refuses: item counts that differ, a bad name, a bad P name (rc 2), TTREECMP_VERDICT TTREECMP_FILES TTREECMP_FOLDERS empty" '[[ $r == 2222 && ${#TTREECMP_VERDICT[@]} == 0 && ${#TTREECMP_FILES[@]} == 0 ]]' "$r"
# (M-a: a P that is not whole and dense, or one with a bad entry: rc 2 — never
# read as more than it says)
qp() { ttreecmp.compare HA HB Q; r+=$?; }
hand
r=''
Q_i=(0 1) Q_p=(.); qp
Q_i=(0) Q_p=(. .); qp
Q_i=([1]=0) Q_p=([1]=.); qp
Q_i=(0 1) Q_p=([0]=. [2]=.); qp
Q_i=(5) Q_p=(.); qp
Q_i=(00) Q_p=(.); qp
Q_i=(-1) Q_p=(.); qp
for p in '' /a a/ a//b ./a a/.. .. a/./b; do Q_i=(0) Q_p=("$p"); qp; done
n=${#TTREECMP_VERDICT[@]}
Q_i=(0 1) Q_p=(. a/b); ttreecmp.compare HA HB Q; r+=$?
ok "a bad P: rc 2, TTREECMP_VERDICT empty — P_i and P_p of other lengths, either sparse, an item number out of range or not plain (00, -1), a path empty, with a / at an end, //, a . or .. part; a P in normal form: rc 0" '[[ $r == 2222222222222220 && $n == 0 ]]' "$r"
# (M3: a big compare in a job is a work batch: cancel between its parts)
big() {
    local i
    BA_r=(/tc-no/a) BA_x=('') BA_i=() BA_p=() BA_k=() BA_z=()
    for (( i = 0; i < 12000; i++ )); do BA_i[i]=0 BA_p[i]=f$i BA_k[i]=f BA_z[i]=1; done
    BB_r=(/tc-no/b) BB_x=('') BB_i=("${BA_i[@]}") BB_p=("${BA_p[@]}") BB_k=("${BA_k[@]}") BB_z=("${BA_z[@]}")
    BP_i=(0) BP_p=(.)
}
big
tc_clean
t_job
TICK='if [[ ${__TJ_JOB[q]-} == 3 ]]; then QS+="${__TJ_JOB[wn]}/${__TJ_JOB[wm]} "; tjob.cancel; fi'
QS=''
ttreecmp.compare BA BB BP; rc=$?
TICK=''
ok "… in a job: a work batch (__TJ_Q 3), polled in parts (its progress n of N), cancel between them: rc 1, TTREECMP_VERDICT TTREECMP_FILES empty, the staging folder gone" \
    '[[ $rc == 1 && $QS =~ ^([0-9]+)/([0-9]+)\ $ ]] && (( BASH_REMATCH[1] > 0 && BASH_REMATCH[1] < BASH_REMATCH[2] )) && [[ ${#TTREECMP_VERDICT[@]} == 0 && ${#TTREECMP_FILES[@]} == 0 && ! -e $S && -z ${__TJ_JOB[wk]} ]]' "rc $rc QS [$QS] TTREECMP_VERDICT ${#TTREECMP_VERDICT[@]} TTREECMP_FILES ${#TTREECMP_FILES[@]}"
tj_end
unset BA_i BA_p BA_k BA_z BB_i BB_p BB_k BB_z


tc_clean
tj_nostage
tj_untouched
