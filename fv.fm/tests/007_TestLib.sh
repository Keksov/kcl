#!/usr/bin/env bash
# 007_TestLib.sh - the fmt_* helpers of fm_testlib.sh (stage 3; PLAN §10, §6.2
# S8 / S11) exercised on their own, every fixture under the test's temp folder:
#   * fmt_tree: each kind (file, folder, executable, fifo, link, dangling link,
#     sized file, fixed mtimes); a link or fifo the runtime cannot make is
#     rc 3 and FMT_SKIP, never a deep copy (a fake `ln` that makes a plain
#     file proves it); bad specs and roots outside $FVW_TMP are rc 2;
#   * fmt_oddnames: space, leading '-', newline, TAB, ESC, '* ? [', trailing
#     space, UTF-8, an invalid byte: each made verbatim or left out (SKIP: ENV
#     for the part that needs one), no mangled twin left behind;
#   * fmt_manifest: byte order ('a' 'a.b' 'a/c'), the round trip (a changed
#     byte is exactly one '~' line; a removed and an added entry are '-' and
#     '+'), odd names (one line per entry), ONE cksum call for 50 files, a
#     cksum that escapes names (the per-file fallback, never '? ?');
#   * fmt_jail / fmt_assert_untouched (a changed outside tree is caught);
#   * fmt_slow_tools: cp, mv and rm shims (markers in order, the real tool
#     ran, the status kept, -t DIR, no recursion through a shim dir on PATH),
#     fmt_slow_count / fmt_slow_wait;
#   * fmt_mutate and mutants.sh: a mutant that removes fv.fm.main is KILLED
#     by 001, a no-op one SURVIVES a small test file; the real unit unchanged;
#     the same with a mutant of the job runner's unit (-u …/tjob.sh) and of the
#     tree compare's (-u …/ttreecmp.sh).

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fm_testlib.sh"
fm_init "$(basename "$0" .sh)" "$@"

TMP=$FVW_TMP
TAB=$'\t' NL=$'\n'

kt_test_section "007: fm_testlib's fixture, manifest, jail, shim and mutant helpers"

kt_test_start "fmt_tree: every kind of entry, fixed mtimes"
fmt_tree "$TMP/t1" f:a/b.txt=hello d:empty x:exe.sh p:fifo size:big.bin=1048576 f:old=o f:new=n \
    m:old=200001010000 m:new=200101010000 'l:ln.txt->a/b.txt' 'l:dang->nowhere' f:sub/z=z
rc=$? miss=''
[[ $rc == 0 || $rc == 3 ]] || miss+=" rc=$rc"
[[ -f $TMP/t1/a/b.txt && $(<"$TMP/t1/a/b.txt") == hello ]] || miss+=' f'
[[ -d $TMP/t1/empty && -d $TMP/t1/sub ]] || miss+=' d'
[[ -x $TMP/t1/exe.sh && -s $TMP/t1/exe.sh ]] || miss+=' x'
[[ $TMP/t1/new -nt $TMP/t1/old ]] || miss+=' m'
fmt_manifest "$TMP/t1" M1
[[ $M1 == *"big.bin${TAB}f${TAB}1048576${TAB}-${TAB}"* ]] || miss+=' size'
sk=''
for s in "${FMT_SKIP[@]}"; do sk+=" $s"; [[ $s == [lp]:* ]] || miss+=" skip[$s]"; done
if [[ $sk != *p:fifo* ]]; then [[ -p $TMP/t1/fifo ]] || miss+=' p'; fi
if [[ $sk != *ln.txt* ]]; then [[ -L $TMP/t1/ln.txt && $(readlink "$TMP/t1/ln.txt") == a/b.txt ]] || miss+=' l'; fi
if [[ $sk == *dang* ]]; then [[ ! -e $TMP/t1/dang && ! -L $TMP/t1/dang ]] || miss+=' dang-left'
else [[ -L $TMP/t1/dang && ! -e $TMP/t1/dang ]] || miss+=' dang'; fi
if [[ -z $miss ]]; then kt_test_pass "ok${sk:+ (SKIP: ENV, not made here:$sk)}"; else kt_test_fail "wrong:$miss"; fi

kt_test_start "fmt_tree: a link made as a plain file is removed and rc 3; bad specs and roots refused"
mkdir -p "$TMP/fakebin"
printf '#!%s\n: > "${@: -1}"\nexit 0\n' "$BASH" > "$TMP/fakebin/ln"
chmod +x "$TMP/fakebin/ln"
PATH="$TMP/fakebin:$PATH" fmt_tree "$TMP/t2" f:keep 'l:ln->keep'
r1=$? sk1=${FMT_SKIP[*]-}
[[ -e $TMP/t2/ln || -L $TMP/t2/ln ]] && l1=left || l1=gone
fmt_tree "$TMP/t2" bogus 2>/dev/null; r2=$?
fmt_tree "$TMP/t2" f:../up 2>/dev/null; r3=$?
fmt_tree "$TMP/t2" f:/abs 2>/dev/null; r4=$?
fmt_tree "$TMP/../x" f:a 2>/dev/null; r5=$?
if [[ $r1 == 3 && $l1 == gone && $sk1 == 'l:ln->keep' && $r2 == 2 && $r3 == 2 && $r4 == 2 && $r5 == 2 && -f $TMP/t2/keep ]]; then
    kt_test_pass ok
else kt_test_fail "rc $r1 $l1 skip[$sk1] bad $r2 $r3 $r4 $r5"; fi

kt_test_start "fmt_oddnames: each name verbatim or left out, no twin left behind"
fmt_oddnames "$TMP/odd"; rc=$?
fmt__ls "$TMP/odd"
miss=''
(( ${#FMT_ODD[@]} + ${#FMT_ODD_SKIP[@]} == 9 )) || miss+=" counts ${#FMT_ODD[@]}+${#FMT_ODD_SKIP[@]}"
(( ${#FMT__HAVE[@]} == ${#FMT_ODD[@]} )) || miss+=" listing ${#FMT__HAVE[@]}"
for n in "${FMT_ODD[@]}"; do [[ -f $TMP/odd/$n ]] || miss+=" gone[$n]"; done
for n in 'with space' '-leading dash'; do [[ -f $TMP/odd/$n ]] || miss+=" lost[$n]"; done
[[ $rc == 0 ]] || miss+=" rc=$rc"
if [[ -z $miss ]]; then kt_test_pass "ok (${#FMT_ODD[@]} made, ${#FMT_ODD_SKIP[@]} left out here)"; else kt_test_fail "wrong:$miss"; fi

kt_test_start "fmt_manifest: byte order, one line per entry, no newline or TAB in a path"
fmt_tree "$TMP/m1" f:a.b=1 f:a/c=22 d:a/e f:Z=3 f:_u=4 f:b=5 || :
fmt_manifest "$TMP/m1" M
mapfile -t L <<< "$M"
paths=''
for l in "${L[@]}"; do paths+=" ${l%%"$TAB"*}"; done
if [[ $paths == ' Z _u a a.b a/c a/e b' && ${L[2]} == "a${TAB}d${TAB}-${TAB}-${TAB}-" ]]; then kt_test_pass ok
else kt_test_fail "order[$paths] a-line[${L[2]-}]"; fi

kt_test_start "fmt_manifest: the round trip; a changed byte is exactly one '~' line"
printf '%s' 23 > "$TMP/m1/a/c"
fmt_manifest "$TMP/m1" M2
fmt_manifest_diff "$M" "$M2" > "$TMP/diff.txt"; rc=$?
d=$FMT_DIFF
printf '%s' 22 > "$TMP/m1/a/c"
fmt_manifest "$TMP/m1" M3
fmt_manifest_diff "$M" "$M3" >/dev/null; r3=$?
if [[ $rc == 1 && $d == '~ a/c:'* && $d != *"$NL"* && $r3 == 0 && -z $FMT_DIFF && $M == "$M3" ]]; then kt_test_pass ok
else kt_test_fail "rc $rc diff[$d] again $r3"; fi

kt_test_start "fmt_manifest_diff: a removed entry is '-', an added one '+', a kind change '~'"
rm "$TMP/m1/b"
fmt_tree "$TMP/m1" f:new=n
rm "$TMP/m1/_u"
fmt_tree "$TMP/m1" d:_u
fmt_manifest "$TMP/m1" M4
fmt_manifest_diff "$M" "$M4" >/dev/null
mapfile -t L <<< "$FMT_DIFF"
if [[ ${#L[@]} == 3 && $FMT_DIFF == *"- b${TAB}f"* && $FMT_DIFF == *"+ new${TAB}f"* && $FMT_DIFF == *"~ _u: f"* ]]; then kt_test_pass ok
else kt_test_fail "diff[$FMT_DIFF]"; fi

kt_test_start "fmt_same_tree is the assert: the same tree passes"
fmt_manifest "$TMP/m1" M5
fmt_same_tree "$TMP/m1" M5 "the tree is as it was"

kt_test_start "fmt_manifest: odd names, one line each, stable; a removed name is the one '-' line"
fmt_tree "$TMP/odd" f:plain=p
fmt_manifest "$TMP/odd" O1
fmt_manifest "$TMP/odd" O2
mapfile -t L <<< "$O1"
miss=''
(( ${#L[@]} == ${#FMT_ODD[@]} + 1 )) || miss+=" lines ${#L[@]}"
[[ $O1 == "$O2" ]] || miss+=' unstable'
for l in "${L[@]}"; do
    t=${l//[!$'\t']/}
    (( ${#t} == 4 )) || miss+=" tabs[${#t}]"
done
if (( ${#FMT_ODD[@]} )); then
    rm -f -- "$TMP/odd/${FMT_ODD[0]}"
    fmt_manifest "$TMP/odd" O3
    fmt_manifest_diff "$O1" "$O3" >/dev/null
    [[ $FMT_DIFF == '- '* && $FMT_DIFF != *"$NL"* ]] || miss+=" removed[$FMT_DIFF]"
fi
nl=''
for n in "${FMT_ODD[@]}"; do [[ $n == *$'\n'* ]] && nl=1; done
if [[ -n $miss ]]; then kt_test_fail "wrong:$miss"
elif [[ -z $nl ]]; then kt_test_pass "SKIP: ENV, no newline name here; the rest ok"
else kt_test_pass ok; fi

kt_test_start "fmt_manifest: one cksum call for 50 files"
specs=()
for (( i = 0; i < 50; i++ )); do specs+=("f:d$((i % 5))/file$i=content $i"); done
fmt_tree "$TMP/m50" "${specs[@]}"
mkdir -p "$TMP/ckbin"
fmt__which cksum "$TMP/ckbin" && real=$REPLY
printf '#!%s\nprintf x >> %q\nexec %q "$@"\n' "$BASH" "$TMP/ck.log" "$real" > "$TMP/ckbin/cksum"
chmod +x "$TMP/ckbin/cksum"
: > "$TMP/ck.log"
PATH="$TMP/ckbin:$PATH" fmt_manifest "$TMP/m50" M50
mapfile -t L <<< "$M50"
n=$(<"$TMP/ck.log")
if [[ ${#n} == 1 && ${#L[@]} == 55 && $M50 == *"file49${TAB}f${TAB}10${TAB}-${TAB}"* ]]; then kt_test_pass ok
else kt_test_fail "cksum calls ${#n}, lines ${#L[@]}"; fi

kt_test_start "fmt_manifest: a cksum that escapes the names it prints costs 'cksum < FILE', the same manifest"
mkdir -p "$TMP/escbin"
{
    printf '#!%s\nREAL=%q\n' "$BASH" "$real"
    cat <<'EOF'
if (( $# )); then "$REAL" "$@" | while IFS= read -r l; do printf '\\%s\n' "$l"; done; else exec "$REAL"; fi
EOF
} > "$TMP/escbin/cksum"
chmod +x "$TMP/escbin/cksum"
fmt_manifest "$TMP/m1" E0
PATH="$TMP/escbin:$PATH" fmt_manifest "$TMP/m1" E1
if [[ -n $E0 && $E0 == "$E1" && $E1 != *'?'* ]]; then kt_test_pass ok
else kt_test_fail "plain[$E0] escaped[$E1]"; fi

kt_test_start "fmt_jail exports KFM_JAIL; fmt_assert_untouched passes while the outside is as it was"
fmt_jail "$TMP/jail" "$TMP/outside"; rc=$?
: > "$TMP/jail/inside.txt"
mapfile -t L <<< "$FMT_OUTSIDE_BEFORE"
if [[ $rc == 0 && $KFM_JAIL == "$(cd -P "$TMP/jail" && pwd)" && ${#L[@]} == 3 ]]; then
    fmt_assert_untouched "$TMP/outside" FMT_OUTSIDE_BEFORE
else kt_test_fail "rc $rc jail[${KFM_JAIL-}] outside ${#L[@]}"; fi

kt_test_start "fmt_assert_untouched fails on a changed, an added and a removed outside entry"
miss=''
_KTEST_QUIET_MODE=quiet
printf '%s' changed > "$TMP/outside/keep.txt"; fmt_assert_untouched "$TMP/outside" FMT_OUTSIDE_BEFORE; r1=$?
[[ $FMT_DIFF == '~ keep.txt:'* ]] || miss+=" changed[$FMT_DIFF]"
printf '%s' outside > "$TMP/outside/keep.txt"
: > "$TMP/outside/extra"; fmt_assert_untouched "$TMP/outside" FMT_OUTSIDE_BEFORE; r2=$?
[[ $FMT_DIFF == '+ extra'* ]] || miss+=" added[$FMT_DIFF]"
rm "$TMP/outside/extra" "$TMP/outside/sub/deep"; fmt_assert_untouched "$TMP/outside" FMT_OUTSIDE_BEFORE; r3=$?
[[ $FMT_DIFF == '- sub/deep'* ]] || miss+=" removed[$FMT_DIFF]"
_KTEST_QUIET_MODE=normal
fmt_jail "$TMP/jail2" "$TMP/jail2/in" 2>/dev/null; r4=$?
fmt_jail "/nowhere-$$" 2>/dev/null; r5=$?
fmt_unjail
if [[ -z $miss && $r1 == 1 && $r2 == 1 && $r3 == 1 && $r4 == 2 && $r5 == 2 && -z ${KFM_JAIL-} ]]; then kt_test_pass ok
else kt_test_fail "rc $r1 $r2 $r3 jail-inside $r4 outside-tmp $r5 unjail[${KFM_JAIL-}]$miss"; fi

kt_test_start "fmt_slow_tools cp: a marker per item in order, the real cp ran, the status kept"
fmt_tree "$TMP/s1" f:a=A f:b=B f:c=C d:dst d:dst2
fmt_slow_tools "$TMP/shim" 0.1 cp mv rm; rc=$?
t0=$EPOCHREALTIME
env PATH="$TMP/shim:$PATH" cp -- "$TMP/s1/a" "$TMP/s1/b" "$TMP/s1/c" "$TMP/s1/dst/"; r1=$?
t1=$EPOCHREALTIME
mapfile -t L < "$TMP/shim/slow.log"
miss=''
exp=("start cp 1 " "done cp 1 " "start cp 2 " "done cp 2 " "start cp 3 " "done cp 3 ")
for i in 0 1 2 3 4 5; do [[ ${L[i]-} == "${exp[i]}"* ]] || miss+=" line$i[${L[i]-}]"; done
[[ ${L[1]-} == *" rc=0" && ${#L[@]} == 6 ]] || miss+=" lines ${#L[@]}"
[[ $(<"$TMP/s1/dst/c") == C && $(<"$TMP/s1/dst/a") == A ]] || miss+=' copy'
(( ${t1//[.,]/} - ${t0//[.,]/} >= 250000 )) || miss+=" fast $t0 $t1"
fmt_slow_wait "$TMP/shim/slow.log" 3 1; w1=$?
fmt_slow_wait "$TMP/shim/slow.log" 4 1; w2=$?
env PATH="$TMP/shim:$PATH" cp -- "$TMP/s1/nonesuch" "$TMP/s1/dst/" 2>/dev/null; r2=$?
if [[ $rc == 0 && $r1 == 0 && $r2 != 0 && $w1 == 0 && $w2 == 1 && -z $miss ]]; then kt_test_pass ok
else kt_test_fail "rc $rc $r1 $r2 wait $w1 $w2:$miss"; fi

kt_test_start "fmt_slow_tools: cp -t DIR, mv and rm per item; no recursion through a shim dir on PATH"
# (BSD cp has no -t: there the shim is fed the plain form, SKIP: ENV for -t)
mkdir -p "$TMP/tprobe"
if cp -t "$TMP/tprobe" -- "$TMP/s1/a" 2>/dev/null; then hast=1; else hast=0; fi
if (( hast )); then env PATH="$TMP/shim:$PATH" cp -t "$TMP/s1/dst2" -- "$TMP/s1/a" "$TMP/s1/b"; r1=$?
else env PATH="$TMP/shim:$PATH" cp -- "$TMP/s1/a" "$TMP/s1/b" "$TMP/s1/dst2/"; r1=$?; fi
fmt_tree "$TMP/s2" f:x f:y f:z d:out
env PATH="$TMP/shim:$PATH" mv -- "$TMP/s2/x" "$TMP/s2/y" "$TMP/s2/out/"; r2=$?
env PATH="$TMP/shim:$PATH" rm -rf -- "$TMP/s2/z" "$TMP/s2/out/y"; r3=$?
PATH="$TMP/shim:$PATH" fmt_slow_tools "$TMP/shim3" 0 cp; r4=$?
mapfile -t R < "$TMP/shim3/cp"
mapfile -t L < "$TMP/shim/slow.log"
log=''
for l in "${L[@]}"; do [[ $l == start\ * ]] && log+=" ${l%% /*}"; done
if [[ $r1 == 0 && $r2 == 0 && $r3 == 0 && $r4 == 0 && -f $TMP/s1/dst2/b && -f $TMP/s2/out/x && ! -e $TMP/s2/out/y && ! -e $TMP/s2/z && ! -e $TMP/s2/x \
    && ${R[1]} != *"$TMP/shim/"* && ${R[1]} == REAL=* && $log == *' start mv 1 start mv 2 start rm 1 start rm 2' ]]; then
    if (( hast )); then kt_test_pass ok; else kt_test_pass "ok (SKIP: ENV, this cp has no -t)"; fi
else kt_test_fail "rc $r1 $r2 $r3 $r4 real[${R[1]-}] log[$log]"; fi

kt_test_start "fmt_mutate: changed, unchanged (rc 3), a failing sed (rc 1)"
printf 'abc\n' > "$TMP/mu.in"
fmt_mutate "$TMP/mu.in" 's/b/X/' "$TMP/mu.out"; r1=$?
fmt_mutate "$TMP/mu.in" 's/Q/Z/' "$TMP/mu.out2"; r2=$?
fmt_mutate "$TMP/mu.in" 'q;(' "$TMP/mu.out3" 2>/dev/null; r3=$?
if [[ $r1 == 0 && $r2 == 3 && $r3 == 1 && $(<"$TMP/mu.out") == aXc ]]; then kt_test_pass ok; else kt_test_fail "rc $r1 $r2 $r3"; fi

kt_test_start "mutants.sh: a mutant without fv.fm.main is KILLED by 001, a no-op one SURVIVES a small test; one of a part (-u fv.fm.box.sh) is loaded with the other files; the real unit untouched"
mkdir -p "$TMP/mini"
printf '#!/usr/bin/env bash\nsource %q\n' "$FM_TESTS_DIR/fm_testlib.sh" > "$TMP/mini/001_Mini.sh"
cat >> "$TMP/mini/001_Mini.sh" <<'EOF'
fm_init mini "$@"
kt_test_start "the unit loads"
if declare -F fv.fm.main >/dev/null; then kt_test_pass ok; else kt_test_fail "no fv.fm.main"; fi
EOF
printf '%s\t%s\t%s\n' '# a comment' x y \
    broke 's/^fv\.fm\.main()/fv.fm.mainx()/' 001_Mini.sh \
    noop 's/ZZZ-no-such-text//' 001_Mini.sh > "$TMP/mini.list"
printf '%s\t%s\t%s\n' broke 's/^fv\.fm\.main()/fv.fm.mainx()/' 001_Contract.sh > "$TMP/real.list"
printf '#!/usr/bin/env bash\nsource %q\n' "$FM_TESTS_DIR/fm_testlib.sh" > "$TMP/mini/004_Mini.sh"
cat >> "$TMP/mini/004_Mini.sh" <<'EOF'
fm_init mini "$@"
kt_test_start "a part loads"
if declare -F fv.fm.main fv.fm._copy fv.fm._menu >/dev/null; then kt_test_pass ok; else kt_test_fail "a part lost fv.fm._menu"; fi
EOF
printf '%s\t%s\t%s\n' pbroke 's/^fv\.fm\._menu()/fv.fm._menux()/' 004_Mini.sh \
    pnoop 's/ZZZ-no-such-text//' 004_Mini.sh > "$TMP/pmini.list"
cp -- "$FM_UNIT" "$TMP/unit.before"
out3=$("$BASH" "$FM_TESTS_DIR/mutants.sh" -u "${FM_UNIT%/*}/fv.fm.box.sh" -t "$TMP/mini" "$TMP/pmini.list" 2>&1); r3=$?
out1=$("$BASH" "$FM_TESTS_DIR/mutants.sh" -t "$TMP/mini" "$TMP/mini.list" 2>&1); r1=$?
out2=$("$BASH" "$FM_TESTS_DIR/mutants.sh" "$TMP/real.list" 2>&1); r2=$?
cmp -s "$FM_UNIT" "$TMP/unit.before" && same=1 || same=0
if [[ $r1 == 0 && $r2 == 0 && $same == 1 && $out1 == *"KILLED   broke"* && $out1 == *"SURVIVED noop"*"[no change]"* \
    && $r3 == 0 && $out3 == *"KILLED   pbroke"*"a part lost"* && $out3 == *"SURVIVED pnoop"*"[no change]"* \
    && $out1 == *"mutants: 2, killed 1, survived 1"* && $out2 == *"KILLED   broke  (001_Contract.sh rc"* ]]; then kt_test_pass ok
else kt_test_fail "rc $r1 $r2 same $same [$out1] [$out2] $r3 [$out3]"; fi

kt_test_start "mutants.sh -u tjob.sh: a mutant of the job runner's unit is loaded in place of the real one, with the real fv.fm.sh; one that changes only the head, which is not loaded there, is marked; the real one untouched"
printf '#!/usr/bin/env bash\nsource %q\n' "$FM_TESTS_DIR/fm_testlib.sh" > "$TMP/mini/002_Mini.sh"
cat >> "$TMP/mini/002_Mini.sh" <<'EOF'
fm_init mini "$@"
kt_test_start "both units load"
if declare -F fv.fm.main tjob.add >/dev/null; then kt_test_pass ok; else kt_test_fail "no fv.fm.main or no tjob.add"; fi
EOF
printf '%s\t%s\t%s\n' jbroke 's/^tjob\.add()/tjob.addx()/' 002_Mini.sh \
    jnoop 's/ZZZ-no-such-text//' 002_Mini.sh \
    jhead 's/^kk\.uses tpath kproc/kk.uses tpath/' 002_Mini.sh > "$TMP/jmini.list"
cp -- "$FM_TJOB" "$TMP/tjob.before"
out1=$("$BASH" "$FM_TESTS_DIR/mutants.sh" -u "$FM_TJOB" -t "$TMP/mini" "$TMP/jmini.list" 2>&1); r1=$?
cmp -s "$FM_TJOB" "$TMP/tjob.before" && same=1 || same=0
if [[ $r1 == 0 && $same == 1 && $out1 == *"KILLED   jbroke"*"no tjob.add"* && $out1 == *"SURVIVED jnoop"*"[no change]"* \
    && $out1 == *"SURVIVED jhead [head: not loaded]"* && $out1 == *"mutants: 3, killed 1, survived 2"* ]]; then kt_test_pass ok
else kt_test_fail "rc $r1 same $same [$out1]"; fi

kt_test_start "mutants.sh -u ttreecmp.sh: the same with the tree compare's unit"
sed 's/tjob\.add/ttreecmp.why/g' "$TMP/mini/002_Mini.sh" > "$TMP/mini/003_Mini.sh"
printf '%s\t%s\t%s\n' tbroke 's/^ttreecmp\.why()/ttreecmp.whyx()/' 003_Mini.sh \
    tnoop 's/ZZZ-no-such-text//' 003_Mini.sh \
    thead 's/^kk\.uses tjob/kk.uses tjob tpath/' 003_Mini.sh > "$TMP/tmini.list"
cp -- "$FM_TTREECMP" "$TMP/ttreecmp.before"
out1=$("$BASH" "$FM_TESTS_DIR/mutants.sh" -u "$FM_TTREECMP" -t "$TMP/mini" "$TMP/tmini.list" 2>&1); r1=$?
cmp -s "$FM_TTREECMP" "$TMP/ttreecmp.before" && same=1 || same=0
if [[ $r1 == 0 && $same == 1 && $out1 == *"KILLED   tbroke"*"no ttreecmp.why"* && $out1 == *"SURVIVED tnoop"*"[no change]"* \
    && $out1 == *"SURVIVED thead [head: not loaded]"* && $out1 == *"mutants: 3, killed 1, survived 2"* ]]; then kt_test_pass ok
else kt_test_fail "rc $r1 same $same [$out1]"; fi

kt_test_log "007_TestLib.sh completed"
