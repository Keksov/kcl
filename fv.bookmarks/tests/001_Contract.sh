#!/usr/bin/env bash
# 001_Contract.sh - the kcl-wide contract for fv.bookmarks (kcl/README.md §1):
# source integrity; loads, re-loads, loads by name and runs its main path under
# `set -eu`; a failing member returns to the caller; the test hooks do not come
# from the environment; nothing but the instance's own names is left behind,
# and nothing of the instance after its delete; List's answer and the array
# names it refuses; no fork outside the writing.

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fvb_testlib.sh"
fvb_init "$(basename "$0" .sh)" "$@"

kt_test_section "001: the kcl contract"

kt_test_start "the unit source parses"
if err="$(bash -n "$UNIT" 2>&1)"; then kt_test_pass "bash -n clean"; else kt_test_fail "bash -n: $err"; fi

expect_clean() {
    local out rc err
    kt_test_start "$1"
    out="$(cd "$TMP" && "$BASH" -c "set -eu
$2
printf OK" 2>"$TMP/setu.err")"; rc=$?
    err="$(<"$TMP/setu.err")"
    if [[ $rc -eq 0 && $out == OK && -z $err ]]; then kt_test_pass "clean under set -eu"; else kt_test_fail "rc=$rc out='$out' stderr='$err'"; fi
}
expect_clean "the unit loads under set -eu, twice" "source '$UNIT'; source '$UNIT'"
expect_clean "kk.uses fv.bookmarks by name under set -eu" "source '$KBOOL'; kk.uses fv.bookmarks; declare -F TBookmarks.new >/dev/null"
expect_clean "every member under set -eu, set -C and set -f" "set -Cf
source '$UNIT'
TBookmarks.new b seu/list
b.Load || [[ \$(b.reason) == missing ]]
b.Add /tmp Temp t
b.Insert 0 sub Projects p; b.Insert 1 item kbool '' /c/x; b.Insert 0 line
b.Change 2 kcl k /c/y; b.Move 2 -1; b.Move 1 1; b.Remove 0
b.Add /q Q '' 0
b.Save; b.Save force; b.Load
declare -a out
b.List out; [[ \$RESULT == 5 && \${out[5]} == kcl && \${out[9]} == Q && \${out[17]} == Temp ]]
if b.Insert 99 line; then exit 9; else [[ \$? == 2 ]]; fi
if b.Move 0 -1; then exit 9; else [[ \$? == 1 ]]; fi
b.Remove x || :
b.delete"

kt_test_start "the hooks for tests are empty after the load, whatever the environment says"
out="$(__TLF_FAILW=1 __TLF_FAILMV=1 __TLF_ROOT=other "$BASH" -c "source '$UNIT'; printf '%s' \"[\$__TLF_FAILW\$__TLF_FAILMV\$__TLF_ROOT]\"" 2>&1)"
if [[ $out == '[]' ]]; then kt_test_pass ok; else kt_test_fail "$out"; fi

kt_test_start "a debug line under VERBOSE_KKLASS=debug, else silence"
fresh
a=$({ m.Insert 7 line; m.Remove 0; m.Load; } 2>&1)
b=$(VERBOSE_KKLASS=debug; { m.Insert 7 line; m.Load; } 2>&1)
if [[ -z $a && $b == *"Insert: no position '7'"*missing* ]]; then kt_test_pass ok; else kt_test_fail "[$a] [$b]"; fi

kt_test_start "only fv.bookmarks.*, TBookmarks, TBkBox and __FV_BK_* stay after the use; nothing of the instance"
out="$(cd "$TMP" && "$BASH" -c "
source '$KBOOL'; kk.uses kklass_pascal fv.menus fv.dialogs tlinefile
class TZz
    public
        var a
        constructor Create
        destructor Destroy
        func F
end
TZz.Create() { a=1; }; TZz.Destroy() { :; }; TZz.F() { RESULT=1; }
build TZz; TZz.new z; z.F; z.delete
compgen -v | LC_ALL=C sort > v0; compgen -A function | LC_ALL=C sort > f0
source '$UNIT'
TBookmarks.new inst own/list; inst.Load; inst.Add a b c; inst.Insert 0 sub S; inst.Move 1 1; inst.Move 0 1
inst.Save; inst.List arr; inst.Remove 0; inst.Load; inst.delete; unset arr
compgen -v | LC_ALL=C sort > v1; compgen -A function | LC_ALL=C sort > f1" 2>&1)"
v="$(cd "$TMP" && comm -13 v0 v1 | grep -vE '^(__FV_BK_[A-Z]+|(TBookmarks|TBkBox)_.*|__kk_.*|__KK_.*|RESULT|KK_UNIT_DIR)$' | tr '\n' ' ')"
f="$(cd "$TMP" && comm -13 f0 f1 | grep -vE '^(fv\.bookmarks\.|(TBookmarks|TBkBox)\.|__kk[mc]\.(TBookmarks|TBkBox))' | tr '\n' ' ')"
if [[ -z $out && -z $v && -z $f ]]; then kt_test_pass ok; else kt_test_fail "vars [$v] functions [$f] output [$out]"; fi

kt_test_section "001: List and the names of arrays"
fresh
m.Insert 0 item 'a b' x 'v w'
kt_test_start "RESULT = the count, no output on a direct call; printed once under \$( )"
RESULT=old
out=$TMP/direct
m.List arr > "$out"; r=$?
if [[ $r == 0 && $RESULT == 1 && ! -s $out && $(m.List arr) == 1 && ${#arr[@]} == 4 ]]; then kt_test_pass ok; else kt_test_fail "$r $RESULT ${#arr[@]}"; fi
bad=''
for n in '' '1x' 'a b' 'a[0]' RESULT REPLY IFS this state __kk_x __fvb_K __fvb_out m_bk_k m_bk_t m_bk_l m_bk_v m_bk_b m_bk_a m_data m_class LC_ALL other_bk_k other_bk_a; do
    RESULT=old
    m.List "$n" 2>/dev/null; r=$?
    if [[ $r != 2 || -n $RESULT ]]; then bad+=" $n:$r:$RESULT"; fi
done
RESULT=old; m.List; bad+=${?#2}$RESULT
RESULT=old; m.List a b; bad+=${?#2}$RESULT
rows; REPLY+=$bad
is "a name that is none, a reserved one, the arrays of an instance's records, no name, two: rc 2, RESULT '', the list whole" 'item(a b,x,v w)'
declare -A assoc=([k]=v); declare -A assoc0=(); declare -ai ints=(1); readonly rarr=(1); declare -u upper; declare -l lower
bad=''
for n in assoc assoc0 ints rarr upper lower; do m.List "$n" 2>/dev/null; r=$?; [[ $r == 2 ]] || bad+=" $n:$r"; done
REPLY="$bad ${assoc[k]} ${ints[0]}"
is "an associative, integer, readonly, -u or -l variable: rc 2, unchanged" ' v 1'
f() {
    local -a reason=(1 2 3 4 5) dirty noun _file
    local x=scalar
    m.List reason && m.List dirty && m.List noun && m.List _file && m.List x || return
    REPLY="${#reason[@]} ${dirty[1]} ${noun[3]} ${_file[2]} ${x[0]} $(m.reason) $(m.dirty) $(m.noun)"
}
f
is "arrays named as the fields, a local scalar: filled, the fields untouched" '4 a b v w x item none 1 place'

kt_test_section "001: forks"
kt_test_start "without PATH every member but Save works, and says nothing"
printf '%s\nitem=%%25\nvalue=/x\n' "$HEAD" > "$TMP/list"
fresh "$TMP/list"
saved=$PATH
PATH=''
{
    m.Load; r=$?
    m.Insert 0 sub S s; r+=$?; m.Insert 1 item I i 'v%	'; r+=$?; m.Change 1 J j w; r+=$?
    m.Move 1 1; r+=$?; m.Remove 2; r+=$?; m.List arr; r+=$?
} 2>"$TMP/p.err"
PATH=$saved
rows
if [[ $r == 0000000 && ! -s $TMP/p.err && $REPLY == 'sub(S,s,) end item(%,,/x)' ]]; then kt_test_pass ok; else kt_test_fail "$r [$REPLY] [$(<"$TMP/p.err")]"; fi
kt_test_start "only tlinefile._replace and _fill have a \$( ), <( ), ( ) subshell, pipe, & or an external command"
bad='' fn='' n=0 k=0
FORK='(\$\([^(]|`|[<>]\(|(^|[;!&|]|then|do|else)[[:space:]]*\([[:space:]][a-z{]|[[:space:]]\|[[:space:]]|[^&]&[[:space:]]*$|command[[:space:]])'
while IFS= read -r l || [[ -n $l ]]; do
    n=$(( n + 1 ))
    if [[ $l =~ ^([A-Za-z_.]+)\(\) ]]; then fn=${BASH_REMATCH[1]}; fi
    if [[ $l =~ ^[[:space:]]*# ]] || ! [[ $l =~ $FORK ]]; then continue; fi
    case $fn in tlinefile._replace|tlinefile._fill) k=$(( k + 1 )) ;; *) bad+=" $n:$fn" ;; esac
done < <(cat -- "$UNIT" "$FVB_TESTS_DIR/../../tlinefile/tlinefile.sh")
if [[ -z $bad && $k -ge 6 ]]; then kt_test_pass "$n lines"; else kt_test_fail "$k $bad"; fi

kt_test_log "001_Contract.sh completed"
