#!/usr/bin/env bash
# 001_Contract.sh - the kcl-wide contract for trecentlist (kcl/README.md §1):
# source integrity; loads, re-loads, loads by name and runs every member under
# `set -eu`, with no fv.* unit; a direct call is silent and answers through
# RESULT, inside `$( )` once; a malformed call is rc 2; nothing but the unit's
# own names is left, and nothing of an instance after its delete; two instances
# side by side; only the named functions fork.

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/trl_testlib.sh"
trl_init "$(basename "$0" .sh)" "$@"

kt_test_section "001: loading"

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
if [[ -z ${TRL_UNIT_FILE-} ]]; then
    expect_clean "the unit loads by itself under set -eu, twice" "source '$UNIT'; source '$UNIT'"
    expect_clean "kk.uses trecentlist by name under set -eu" "source '$KBOOL'; kk.uses trecentlist; declare -F TRecentList.new >/dev/null"
fi
expect_clean "every member under set -eu, set -C and set -f" "set -Cf
source '$KBOOL'; source '$UNIT'
TRecentList.new l seu/a/list
l.Count >/dev/null; l.Load; l.Add /tmp Temp f; l.Add /usr; l.Get 0 >/dev/null; l.Get 1 label >/dev/null
declare -a out; l.List out; [[ \$RESULT == 2 && \${out[3]} == /tmp && \${out[4]} == Temp ]]
l.Max = 1; l.Add /a; l.Add /b; l.Add /c; l.Add /d; l.Add /e; l.Close; l.Load; l.Remove /e; l.Clear; l.delete
TRecentList.new r seu/a/list readonly; r.Load; if r.Add x; then exit 9; else [[ \$? == 1 && \$(r.reason) == readonly ]]; fi; r.delete
TRecentList.new s ''; s.Add x; s.Close; s.delete"
expect_clean "a failing member returns to the caller under set -e" "source '$KBOOL'; source '$UNIT'
TRecentList.new l seu/list
if l.Get 5 >/dev/null; then exit 9; else [[ \$? == 1 ]]; fi
if l.Get x; then exit 9; else [[ \$? == 2 ]]; fi
if l.Add ''; then exit 9; else [[ \$? == 2 ]]; fi
if l.List '1x'; then exit 9; else [[ \$? == 2 ]]; fi
echo other > seu/foreign
TRecentList.new f seu/foreign
if f.Add x; then exit 9; else [[ \$? == 1 ]]; fi
if f.Load; then exit 9; else [[ \$? == 1 ]]; fi
if f.Remove x; then exit 9; else [[ \$? == 1 ]]; fi
if f.Clear; then exit 9; else [[ \$? == 1 ]]; fi
f.Close
[[ \$(<seu/foreign) == other ]]"

kt_test_start "it loads tlinefile and no fv.* unit"
out="$("$BASH" -c "source '$KBOOL'; source '$UNIT'; printf '%s ' \"\${!__KK_UNITS[@]}\"; declare -F TView.new TBookmarks.new" 2>&1)"
if [[ " $out " == *" trecentlist "* && " $out " == *" tlinefile "* && $out != *fv.* && $out != *TView* && $out != *TBookmarks* ]]; then kt_test_pass "$out"; else kt_test_fail "$out"; fi

kt_test_start "a bare environment gets a UTF-8 LC_CTYPE at load"
out="$(env -u LC_ALL -u LC_CTYPE -u LANG "$BASH" -c "source '$KBOOL'; source '$UNIT'; printf %s \"\${LC_CTYPE:-}\"" 2>&1)"
if [[ $out == C.UTF-8 ]]; then kt_test_pass ok; else kt_test_fail "[$out]"; fi

kt_test_section "001: silence and RESULT"
OUT=$TMP/out
kt_test_start "direct calls print nothing; Count, Get, List answer through RESULT"
bad=''
fresh
RESULT=old; m.Count > "$OUT" 2>&1; [[ $? == 0 && ! -s $OUT && $RESULT == 0 ]] || bad+=" count0:$RESULT"
m.Add a A e > "$OUT" 2>&1; [[ $? == 0 && ! -s $OUT ]] || bad+=" add"
m.Add b >> "$OUT" 2>&1
RESULT=old; m.Count >> "$OUT" 2>&1; [[ $RESULT == 2 ]] || bad+=" count:$RESULT"
RESULT=old; m.Get 1 >> "$OUT" 2>&1; [[ $RESULT == a ]] || bad+=" get:$RESULT"
RESULT=old; m.Get 1 label >> "$OUT" 2>&1; [[ $RESULT == A ]] || bad+=" label:$RESULT"
RESULT=old; m.List arr >> "$OUT" 2>&1; [[ $RESULT == 2 && ${#arr[@]} == 6 ]] || bad+=" list:$RESULT"
RESULT=old; m.Get 2 >> "$OUT" 2>&1; [[ $? == 1 && -z $RESULT ]] || bad+=" none:$RESULT"
m.Remove b >> "$OUT" 2>&1; m.Load >> "$OUT" 2>&1; m.Close >> "$OUT" 2>&1; m.Clear >> "$OUT" 2>&1
[[ ! -s $OUT ]] || bad+=" printed:$(<"$OUT")"
if [[ -z $bad ]]; then kt_test_pass ok; else kt_test_fail "$bad"; fi

kt_test_start "\$( ) prints the value exactly once, and nothing for the others"
fresh
m.Add $'-n' $'-e'
a="$(m.Count; printf .)" b="$(m.Get 0; printf .)" c="$(m.Get 0 label; printf .)" d="$(m.List arr; printf .)"
e="$(m.Get 7; printf .)" f="$(m.Add x; printf .)" g="$(m.Remove x; printf .)" h="$(m.Load; m.Close; m.Clear; printf .)"
if [[ $a == 1. && $b == -n. && $c == -e. && $d == 1. && $e == . && $f == . && $g == . && $h == . ]]; then kt_test_pass ok; else kt_test_fail "[$a] [$b] [$c] [$d] [$e] [$f] [$g] [$h]"; fi

kt_test_start "a malformed call: rc 2, nothing printed or written, RESULT '' from a func"
bad=''
fresh
m.Add keep; cp -- "$TMP/list" "$TMP/mal"
chk() {   # MEMBER ARG...
    local rc=0 o
    RESULT=__unset__
    "m.$1" "${@:2}" > "$OUT" 2>&1 || rc=$?
    [[ $rc == 2 && ! -s $OUT ]] || bad+=" [$*]:rc$rc[$(<"$OUT")]"
    case $1 in Count|Get|List) [[ -z $RESULT ]] || bad+=" [$*]:RESULT=$RESULT" ;; esac
    rc=0
    o="$("m.$1" "${@:2}" 2>&1)" || rc=$?
    [[ $rc == 2 && -z $o ]] || bad+=" \$([$*]):rc$rc[$o]"
}
chk Add
chk Add ''
chk Add a b c d
chk Count x
chk Get
chk Get ''
chk Get x
chk Get 1.5
chk Get 0 nothing
chk Get 0 ''
chk Get 0 value x
chk Get 99999999999999999999
chk List
chk List a b
chk Remove
chk Remove ''
chk Remove a b
chk Clear x
chk Load x
chk Close x
shopt -s nocasematch
chk Get 0 VALUE
shopt -u nocasematch
rows; [[ $REPLY == keep ]] || bad+=" memory:$REPLY"
cmp -s -- "$TMP/list" "$TMP/mal" || bad+=" written"
if [[ -z $bad ]]; then kt_test_pass ok; else kt_test_fail "$bad"; fi

kt_test_start "Create: a wrong second word, a wrong count: rc 2"
bad=''
r=0; TRecentList.new x1 || r=$?; [[ $r == 2 ]] || bad+=" none:$r"
r=0; TRecentList.new x2 f READONLY || r=$?; [[ $r == 2 ]] || bad+=" case:$r"
r=0; TRecentList.new x3 f readonly more || r=$?; [[ $r == 2 ]] || bad+=" three:$r"
r=0; shopt -s nocasematch; TRecentList.new x4 f Readonly || r=$?; shopt -u nocasematch; [[ $r == 2 ]] || bad+=" nocase:$r"
for n in x1 x2 x3 x4; do if declare -F "$n.delete" >/dev/null; then "$n.delete"; fi; done
if [[ -z $bad ]]; then kt_test_pass ok; else kt_test_fail "$bad"; fi

kt_test_start "a debug line under VERBOSE_KKLASS=debug, else silence"
fresh
a=$({ m.Get 7; m.Add ''; m.List 1x; } 2>&1)
b=$(VERBOSE_KKLASS=debug; { m.Get 7; m.Add ''; } 2>&1)
if [[ -z $a && $b == *"Get: no record 7"*"Add:"* ]]; then kt_test_pass ok; else kt_test_fail "[$a] [$b]"; fi

kt_test_section "001: names and instances"
kt_test_start "two instances side by side"
rm -f -- "$TMP/one" "$TMP/two"
TRecentList.new one "$TMP/one"; TRecentList.new two "$TMP/two"
one.Max = 2
one.Add a; two.Add x; one.Add b; two.Add y; one.Add c; two.Add z
rows one; a=$REPLY; rows two; a+="|$REPLY"
one.delete
two.Add w; rows two; a+="|$REPLY"
two.delete
if [[ $a == 'c b|z y x|w z y x' ]]; then kt_test_pass ok; else kt_test_fail "$a"; fi

kt_test_start "only trecentlist.*, TRecentList and __TRL_* stay after the use; nothing of the instance"
out="$(cd "$TMP" && "$BASH" -c "
source '$KBOOL'; kk.uses kklass_pascal tlinefile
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
TRecentList.new inst own/list; inst.Load; inst.Add a b c; inst.Add d; inst.Max = 1; inst.Add e; inst.Add f; inst.Add g; inst.Add h; inst.Close
inst.Count; inst.Get 0; inst.List arr; inst.Remove h; inst.Clear; inst.delete; unset arr
compgen -v | LC_ALL=C sort > v1; compgen -A function | LC_ALL=C sort > f1" 2>&1)"
v="$(cd "$TMP" && comm -13 v0 v1 | grep -vE '^(__TRL_[A-Z]+|TRecentList_.*|__kk_.*|__KK_.*|RESULT|KK_UNIT_DIR)$' | tr '\n' ' ')"
f="$(cd "$TMP" && comm -13 f0 f1 | grep -vE '^(trecentlist\.|TRecentList\.|__kk[mc]\.TRecentList)' | tr '\n' ' ')"
if [[ -z $out && -z $v && -z $f ]]; then kt_test_pass ok; else kt_test_fail "vars [$v] functions [$f] output [$out]"; fi

kt_test_section "001: forks, writes"
kt_test_start "without PATH: every member on a file that is there and short, and Add of a missing value"
fresh
m.Add seed
saved=$PATH
PATH=''
{
    m.Load; r=$?
    m.Add a; r+=$?; m.Add b lb eb; r+=$?; m.Count; r+=$?; m.Get 0; r+=$?; m.List arr; r+=$?
    m.Close; r+=$?; m.Load; r+=$?
    : > "$TMP/list"; m.Add after; r+=$?
} 2>"$TMP/p.err"
PATH=$saved
rows
if [[ $r == 000000000 && ! -s $TMP/p.err && $REPLY == 'after b(lb,eb) a seed' ]]; then kt_test_pass ok
else kt_test_fail "$r [$REPLY] [$(<"$TMP/p.err")]"; fi

kt_test_start "in the unit only trecentlist._make has a subshell, pipe, & or an external command, and _scan one < <( )"
bad='' fn='' n=0 mk=0
FORK='(\$\([^(]|`|[<>]\(|(^|[;!&|]|then|do|else)[[:space:]]*\([[:space:]]*($|[a-z{])|[[:space:]]\|[[:space:]]|[^&]&[[:space:]]*$|command[[:space:]])'
while IFS= read -r l || [[ -n $l ]]; do
    n=$(( n + 1 ))
    if [[ $l =~ ^([A-Za-z_.]+)\(\) ]]; then fn=${BASH_REMATCH[1]}; fi
    if [[ $l =~ ^[[:space:]]*# ]] || ! [[ $l =~ $FORK ]]; then continue; fi
    if [[ $fn == trecentlist._make || $fn == trecentlist._scan && $l == *"mapfile -t __trl_r < <(printf "* ]]; then mk=$(( mk + 1 )); else bad+=" $n:$fn"; fi
done < "$UNIT"
if [[ -z $bad && $mk -ge 2 ]]; then kt_test_pass "$n lines"; else kt_test_fail "$mk $bad"; fi

kt_test_start "the file is never written with >"
bad=$(grep -nE '(^|[^>])>\|?[[:space:]]*"?\$\{?__trl_F' "$UNIT")
if [[ -z $bad && $(grep -c '>> "\$__trl_F"' "$UNIT") -ge 3 ]]; then kt_test_pass ok; else kt_test_fail "$bad"; fi

kt_test_log "001_Contract.sh completed"
