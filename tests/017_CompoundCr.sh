#!/usr/bin/env bash
# CompoundCr — a carriage return in a value survives kcl's own arrays
# (FM-N13). bash 5.3 of Git-bash and MSYS2 drops every CR from the words of a
# compound assignment that is an ARGUMENT of a declaration command:
#
#     v=$'a\rb'
#     local -a x=("$v")      # x[0] is `ab`: another value
#     local -a x=(); x=("$v")   # x[0] is `a\rb`
#
# (also declare / typeset / readonly, `+=`, `-A h=([k]="$v")`); a `\r` written
# inside any compound, `x=($'a\rb')`, is lost there as well. Elsewhere the two
# forms are equal, so nothing but this check notices the first one.
#
#   section 1  static: no unit file has either form (comments are skipped; an
#              arithmetic `$(( ))` cannot hold a CR and is allowed);
#   section 2  the public calls that passed such an array: a value with a CR
#              in, the same value out.
#
# The values are made by a plain assignment and passed as arguments, never
# written inside a compound: the test itself would lose them.

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
KTESTS_LIB_DIR="$SCRIPT_DIR/../../ktests"
source "$KTESTS_LIB_DIR/ktest.sh"

kt_test_init "CompoundCr" "$SCRIPT_DIR" "$@"

ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"

# ccr_bad LINE — rc 0 when the code line LINE has one of the two forms
DECL_PAT='(^|[;&|({[:space:]])(local|declare|typeset|readonly|export)[[:space:]]([^;]*[[:space:]])?[A-Za-z_][A-Za-z0-9_]*[+]?=\((.*)$'
LIT_PAT='[A-Za-z_][A-Za-z0-9_]*[+]?=\([^)]*[$]'"'"'[^'"'"']*\\(r|x0[dD]|015|cM)'
VAR_PAT='[$][A-Za-z_0-9{@*#?!(-]|`'
ccr_bad() {
    local l=$1 r
    [[ $l =~ ^[[:space:]]*(#|$) ]] && return 1
    [[ $l =~ $LIT_PAT ]] && return 0
    [[ $l =~ $DECL_PAT ]] || return 1
    # every compound of the command, not only the last one
    r=${l#"${l%%=\(*}"}
    while [[ $r == *'=('* ]]; do
        r=${r#*=\(}
        r=${r//'$(('/}
        # (a quoted literal `$'...'` holds no variable; its \r is LIT_PAT's)
        [[ ${r%%)*} =~ $VAR_PAT ]] && return 0
    done
    return 1
}

kt_test_section "017: the forms that lose a CR are not used"

kt_test_start "the check finds the lossy forms and passes the safe ones"
out=''
while IFS= read -r l; do
    [[ -n $l ]] || continue
    if [[ $l == '+'* ]]; then ccr_bad "${l:1}" || out+="missed: ${l:1}"$'\n'
    else ! ccr_bad "${l:1}" || out+="false hit: ${l:1}"$'\n'; fi
done <<'SAMPLES'
+    local -a x=("$v")
+    local x=( "$@" )
+    local -a x=() y=("${s[@]}")
+    local -a x=("$v") y=()
+    local -A h=([k]="$v")
+    f() { local -a x=($v); }
+    if a; then declare -ga d+=("$v"); fi
+readonly -a r=("${s[@]}")
+    local -a x=(`cmd`)
+    x=($'a\rb')
+    x+=(1 $'\x0d')
-    local -a x=()
-    local -a x=() y=()
-    x=("$v")
-    local p="$v"
-    local -a x=(1 2 name)
-    local -a x=($(( n + 1 )) 0)
-    # local -a x=("$v")
-    declare -ga C=($'\xc2[\x80-\xbf]' 'a')
-    local - IFS=' '; set -f; ws=( $1 )
-    local -n r=$1; r=("$@")
SAMPLES
if [[ -z $out ]]; then kt_test_pass "21 samples"; else kt_test_fail "${out%$'\n'}"; fi

kt_test_start "no unit file declares an array with values from variables, or writes a CR inside a compound"
out='' nf=0 nc=0
for f in "$ROOT"/*/*.sh; do
    rel=${f#"$ROOT/"}
    case $rel in tests/*|docs/*|examples/*|experimental/*|bench/*|*/bench.sh) continue ;; esac
    nf=$(( nf + 1 ))
    while IFS= read -r l; do
        nc=$(( nc + 1 ))
        if ccr_bad "${l#*:}"; then out+="$rel:$l"$'\n'; fi
    done < <(grep -nF '=(' "$f")
done
if [[ -z $out ]] && (( nf > 25 && nc > 300 )); then
    kt_test_pass "$nc lines of $nf files"
elif [[ -z $out ]]; then
    kt_test_fail "only $nc lines of $nf files were looked at"
else
    kt_test_fail "bash 5.3 on Git-bash / MSYS2 drops the CRs of these values; declare first, assign after (local -a x=(); x=(\"\$v\")):"$'\n'"${out%$'\n'}"
fi

kt_test_section "017: a value with a CR comes back whole"

source "$ROOT/tlist/tlist.sh"
source "$ROOT/tdictionary/tdictionary.sh"
source "$ROOT/thashset/thashset.sh"
source "$ROOT/math/math.sh"
source "$ROOT/tawk/tawk.sh"

V=$'a\rb'
W=$'\rx\r'
# same NAME GOT WANT — compared; a CR is shown as ␍
same() {
    kt_test_start "$1"
    if [[ $2 == "$3" ]]; then kt_test_pass "${2//$'\r'/␍}"; else kt_test_fail "got [${2//$'\r'/␍}], want [${3//$'\r'/␍}]"; fi
}
SEEN=''
rec1() { SEEN+="<$1>"; }
rec2() { SEEN+="<$1=$2>"; }

TList.new ccl
ccl.BatchInsert 0 "$V" "$W"
same "TList.BatchInsert" "${#ccl_items[@]}:${ccl_items[0]}:${ccl_items[1]}" "2:$V:$W"
ccl.delete

TDictionary.new ccd
ccd.Add "$V" "$W"
ccd.ForEach rec2
same "TDictionary.ForEach: the callback's key and value" "$SEEN" "<$V=$W>"
# (a notification: SENDER ITEM ACTION)
rec_n() { SEEN+="<$2>"; }
SEEN=''
ccd.onKeyNotify = rec_n
ccd.onValueNotify = rec_n
ccd.Clear
same "TDictionary.Clear: the notified key and value" "$SEEN" "<$V><$W>"
ccd.delete

THashSet.new cca
THashSet.new ccb
cca.Add "$V"
SEEN=''
cca.ForEach rec1
same "THashSet.ForEach" "$SEEN" "<$V>"
ccb.Assign cca
same "THashSet.Assign" "${!ccb_items[*]}" "k$V"
ccb.Clear
ccb.UnionWith cca
same "THashSet.UnionWith" "${!ccb_items[*]}" "k$V"
ccb.ExceptWith cca
same "THashSet.ExceptWith" "${#ccb_items[@]}" 0
ccb.SymmetricExceptWith cca
same "THashSet.SymmetricExceptWith: the operand's element added" "${!ccb_items[*]}" "k$V"
ccb.SymmetricExceptWith cca
same "THashSet.SymmetricExceptWith: the common element removed" "${#ccb_items[@]}" 0
SEEN=''
cca.onNotify rec_n
cca.Clear
same "THashSet.Clear: the notified element" "$SEEN" "<$V>"
cca.delete
ccb.delete

math.randomFrom "$V" >/dev/null
same "math.randomFrom" "$RESULT" "$V"

# (an option that is refused is quoted in the message)
X=$'-f\r'
__taw_msg=''
tawk._scanExtras 0 "$X"
same "tawk: a refused extra is named as given" "$?:${__taw_msg:0:15}" "1:the extra '$X'"

kt_test_log "017_CompoundCr.sh completed"
