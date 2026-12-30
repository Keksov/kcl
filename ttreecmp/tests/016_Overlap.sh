#!/usr/bin/env bash
# Overlap - what must not count as complete though each entry has a match: a source that lies in its own
# copy, items twice or in one another, a link and itself in another letter case; a compare made while
# another one waits for the job; a find that ends without a word of an item that is there (error, not
# gone); a readonly IFS; an output file that is gone, nothing printed; functions named find and stat;
# a dangling link and a C:/ path as items; a find and a stat that write more than their one record.
# FM_TTREECMP_FILE=FILE: that copy of the unit.

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/tc_testlib.sh"
tc_init "$0" "$@"
tc_clean

kt_test_section "016: a copy that is no second one"
# (n/s was to be copied over n: s/f of the copy is the source's own f)
tc_tree "$T/n" f:f=out f:s/f=in! f:s/s/f=in! >/dev/null
rm -f -- "$T/n/f"; printf 'in!' > "$T/n/f"
AI=("$T/n/s") BI=("$T/n")
t_job; tc_read AI A; r=$?; tc_read BI B || r=9; tj_end
ttreecmp.compare A B -; rc=$?
ok "a source that lies in its own copy: alias, nothing of it to delete" '[[ $r == 0 && $rc == 0 && $RESULT == 0 && ${TTREECMP_VERDICT[0]} == *alias* && ${#TTREECMP_FILES[@]}${#TTREECMP_FOLDERS[@]} == 00 ]]' "$r $rc [${TTREECMP_VERDICT[*]-}] ${TTREECMP_FILES[*]-}"
cd "$T" || exit 1
A_r=(n/s) B_r=(n); ttreecmp.compare A B -; a=${TTREECMP_VERDICT[0]-}
cd n || exit 1
A_r=(s) B_r=("$T/n"); ttreecmp.compare A B -; b=${TTREECMP_VERDICT[0]-}
cd "$TMP/cwd" || exit 1
ok "… with relative paths too" '[[ $a == *alias* && $b == *alias* ]]' "[$a] [$b]"
tc_tree "$T/k" f:s/f=1 f:s/b/f=1 >/dev/null
AI=("$T/k/s") BI=("$T/k/s/b")
t_job; tc_read AI A; tc_read BI B; tj_end
# (the source as it was before its copy came into it)
A_i=(0 0) A_p=('' f) A_k=(d f) A_z=('' 1)
ttreecmp.compare A B -; rc=$?
ok "a copy that lies in its source: complete, only what the source had is listed" '[[ $rc == 0 && $RESULT == 1 && ${TTREECMP_FILES[*]} == "$T/k/s/f" ]]' "$rc [${TTREECMP_VERDICT[*]-}]"

# two REL REL - A and B of two files each, the side W with these paths
two() {
    A_r=(/tc-no/a /tc-no/b) B_r=(/tc-no/c /tc-no/d) A_x=('' '') B_x=('' '')
    A_i=(0 1) A_p=('' '') A_k=(f f) A_z=(1 1) B_i=(0 1) B_p=('' '') B_k=(f f) B_z=(1 1)
    if [[ $1 == A ]]; then A_r=("$2" "$3"); else B_r=("$2" "$3"); fi
    TTREECMP_FILES=(stale)
    ttreecmp.compare A B -; r+="$?$RESULT${#TTREECMP_FILES[@]} "
}
r=''
for w in A B; do two $w /tc-no/x /tc-no/x; two $w /tc-no/x /tc-no/x/y; two $w x/y/z x; two $w /tc-no/x /tc-no/xy; done
ok "an item twice or in another one, in either manifest: rc 2; one whose name only begins so: compared" '[[ $r == "20 20 20 022 20 20 20 022 " ]]' "$r"

kt_test_section "016: a link and its own name in another letter case"
mkdir -p -- "$T/l"; printf t > "$T/l/t"
if [[ -e $T/l/T ]] && tc_link t "$T/l/Link" && [[ -L $T/l/Link ]]; then
    A_r=("$T/l/Link" "$T/l/Dang") B_r=("$T/l/LINK" "$T/l/DANG") A_x=('' '') B_x=('' '')
    A_i=(0 1) A_p=('' '') A_k=(l l) A_z=('' '') B_i=(0 1) B_p=('' '') B_k=(l l) B_z=('' '')
    # (MSYS2 makes no link to nothing)
    w='alias alias'
    if ! tc_link nothere "$T/l/Dang"; then
        w=alias A_r=("$T/l/Link") B_r=("$T/l/LINK") A_x=('') B_x=('') A_i=(0) A_p=('') A_k=(l) A_z=('') B_i=(0) B_p=('') B_k=(l) B_z=('')
    fi
    ttreecmp.compare A B -
    ok "a link and itself in another letter case, one to nothing too: alias" '[[ "${TTREECMP_VERDICT[*]}" == "$w" && ${#TTREECMP_FILES[@]} == 0 ]]' "[${TTREECMP_VERDICT[*]-}]"
else
    kt_test_start "a link in another letter case"; kt_test_pass "SKIP: ENV no links here, or a file system that tells cases apart"
fi

kt_test_section "016: a compare while another one waits"
A_r=(/tc-no/a0 /tc-no/a1) B_r=(/tc-no/b0 /tc-no/b1) A_x=('' '') B_x=('' '')
A_i=() A_p=() A_k=() A_z=() B_i=() B_p=() B_k=() B_z=()
for (( i = 0; i < 1500; i++ )); do A_i+=(0) A_p+=("f$i") A_k+=(f) A_z+=(1) B_i+=(0) B_p+=("f$i") B_k+=(f) B_z+=(1); done
A_i+=(0 1) A_p+=('' '') A_k+=(d f) A_z+=('' 1) B_i+=(0 1) B_p+=('' '') B_k+=(d f) B_z+=('' 1)
B_z[7]=2
C_r=(/tc-no/c) C_x=('') C_i=(0) C_p=('') C_k=(f) C_z=(1)
D_r=(/tc-no/d) D_x=('') D_i=(0) D_p=('') D_k=(f) D_z=(1)
ttreecmp.compare A B -; w="$?$RESULT ${TTREECMP_VERDICT[*]@Q} ${TTREECMP_FILES[*]} ${TTREECMP_DIFF_PATH[*]}"
t_job
N=0 bad=''
# (only while it runs: after its last part the job is free, and the compare would wait for itself)
TICK='if tjob.isRunning; then N=$(( N + 1 )); ttreecmp.compare C D -; if [[ $? != 0 || ${TTREECMP_FILES[*]} != /tc-no/c ]]; then bad+=" $N"; fi; fi'
# (each part a poll of its own)
eval "t_late0_$(declare -f tjob._late)"; tjob._late() { return 0; }
ttreecmp.compare A B -; g="$?$RESULT ${TTREECMP_VERDICT[*]@Q} ${TTREECMP_FILES[*]} ${TTREECMP_DIFF_PATH[*]}"
eval "$(declare -f t_late0_tjob._late | sed '1s/t_late0_//')"
TICK=''
tj_end
ok "another compare at each poll of one in the job: both answers right" '[[ $g == "$w" && $w == "01 '"'size=1' ''"' /tc-no/a1 f7" && -z $bad ]] && (( N > 20 ))' "polls $N bad [$bad] got [${g:0:200}] want [${w:0:200}]"

kt_test_section "016: a find without a word, a stat without its file"
FX=$TMP/fx
mkdir -p -- "$FX/none" "$FX/more" "$FX/rm"
printf '#!/bin/sh\nexit 1\n' > "$FX/none/find"
printf '#!/bin/sh\nrm -f -- "$TCRM"/.tj-mf-*/m-*\nexit 0\n' > "$FX/rm/stat"
cat > "$FX/more/find" <<'EOF'
#!/usr/bin/env bash
"$TCFIND" "$@"; r=$?
if [[ ${*: -2:1} == -printf ]]; then printf 'f1 more\0'; fi
exit "$r"
EOF
cat > "$FX/more/stat" <<'EOF'
#!/usr/bin/env bash
printf '4\nmore\n'
EOF
chmod +x "$FX"/*/*
tc_tree "$T/i" f:a=1 f:d/b=22 >/dev/null
IT=("$T/i/a" "$T/i/no" "$T/i/d")
for pf in 1 0; do
    tc_clean; __TC_JPV=$pf __TC_JSF=1
    t_job; PATH="$FX/none:$PATH" ttreecmp.read IT M; rc=$?; tj_end
    ok "a find that fails without a record (JPV $pf): what is there is error, what is not gone" '[[ $rc == 0 && "${M_x[*]}" == "error gone error" ]]' "$rc [${M_x[*]-}]"
done
tc_clean; __TC_JPV=0 __TC_JSF=1
t_job
{ TCRM=$S PATH="$FX/rm:$PATH" ttreecmp.read IT M; rc=$?; } 2>"$TMP/e" >"$TMP/out16"
tj_end
ok "a stat whose output file is gone: every size ?, nothing printed" '[[ $rc == 0 && "${M_z[*]}" == *"?"*"?"* && "${M_z[*]}" != *[0-9]* && ! -s $TMP/e && ! -s $TMP/out16 ]]' "$rc [${M_z[*]-}] $(head -c 200 "$TMP/e")"

kt_test_section "016: the probes"
export TCFIND; TCFIND=$(type -P find)
tc_clean; __TC_JPV=''
t_job; PATH="$FX/more:$PATH" ttreecmp.findPrints; a=$?; b=$__TC_JPV$__TC_JSF; tj_end
ok "a find and a stat that write more than their one record: neither is taken" '[[ $a == 1 && $b == 00 ]]' "$a $b"
( find() { : > "$TMP/asked"; }; stat() { : > "$TMP/asked"; }
  tc_clean; __TC_JPV=''; t_job; ttreecmp.read IT M; r=$?; tj_end; tc_clean; __TC_JPV=0; t_job; ttreecmp.read IT N; r+=$?; tj_end
  printf '%s' "$r ${M_x[*]} ${N_x[*]}" ) > "$TMP/out16"
ok "functions named find and stat are not asked" '[[ ! -e $TMP/asked && $(<"$TMP/out16") == "00  gone   gone " ]]' "$(<"$TMP/out16")"

kt_test_section "016: items"
if tc_link nothere "$T/i/dang" && [[ -L $T/i/dang ]]; then
    IL=("$T/i/dang")
    tc_clean; t_job; tc_read IL M; rc=$?; tj_end
    ok "a link to nothing as an item: there, a link" '[[ $rc == 0 && "${M_x[*]}|${M_k[*]}|${M_p[*]}" == "|l|" ]]' "$rc [${M_x[*]-}] [${M_k[*]-}]"
else kt_test_start "a link to nothing as an item"; kt_test_pass "SKIP: ENV no links here"; fi
if (( WIN )); then
    IL=("$(cygpath -m -- "$T/i/d")")
    tc_clean; t_job; tc_read IL M; rc=$?; tj_end
    ok "an item as C:/…" '[[ $rc == 0 && -z ${M_x[0]} && "${M_p[*]}" == " b" && ${M_z[1]} == 2 ]]' "$rc [${M_x[*]-}] [${M_p[*]-}] ${IL[0]}"
fi
two A /tc-no/a /tc-no/b
( readonly IFS; { ttreecmp.compare A B -; a=$?$RESULT; ttreecmp.why 0; a+=$?$RESULT; } 2>&1; printf '%s' "$a" ) > "$TMP/out16"
ok "a readonly IFS: compare and why rc 2, nothing printed" '[[ $(<"$TMP/out16") == 22 ]]' "$(<"$TMP/out16")"

tc_clean
rm -rf -- "$T/n" "$T/k" "$T/l" "$T/i"
tj_nostage
tj_untouched
