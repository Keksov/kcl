#!/usr/bin/env bash
# 005_CallerState.sh - the caller's shell neither changes what fv.bookmarks does
# nor is changed by it. One body (every member, a read with unknown lines and
# bytes that are not UTF-8, refusals, a failed and a good write) runs in a child
# bash under each state: nocasematch, failglob, nullglob, noglob, extglob, an odd
# IFS, set -eu, noclobber, the C, a UTF-8 and no locale, a readonly LC_ALL (C,
# UTF-8, set -e too). Wanted each time: the same answers, the same file byte for
# byte, nothing on stderr, and options, IFS and locale as before.

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fvb_testlib.sh"
fvb_init "$(basename "$0" .sh)" "$@"

kt_test_section "005: the caller's state"

cat > "$TMP/body.sh" <<'BODY'
zh=$'\xd0\xb6'
state() { ST="[$IFS] $- $BASHOPTS ${#zh} [${LC_ALL-unset}]"; }
out=''
say() { out+="$1:$r:${b_data[reason]}:${b_data[dirty]}|"; }
state; s0=$ST RESULT=mine REPLY=mine
TBookmarks.new b f && r=0 || r=$?; say new
b.Load && r=0 || r=$?; say load
b.Add $'\xff a*?\t' $'T \xd0\xb6\xc3' $'\xd0\xb6' && r=0 || r=$?; say add
b.Insert 0 sub 'K%0a[a]' K && r=0 || r=$?; say sub
b.Insert 1 item '*' '*' '%0a%09' && r=0 || r=$?; say item
b.Insert 0 ITEM x && r=0 || r=$?; say ITEM
b.Insert 0 item x ab && r=0 || r=$?; say letter
b.Insert 0 item x $'\xff' && r=0 || r=$?; say badletter
b.Insert 10 line && r=0 || r=$?; say line10
b.Move 0 1 && r=0 || r=$?; say move
b.Move 0 -1 && r=0 || r=$?; say edge
b.Change 4 "$zh" z ' x ' && r=0 || r=$?; say change
b.Change 4 "$zh" Z ' x ' && r=0 || r=$?; say changecase
b.Remove 5 && r=0 || r=$?; say remove
__FV_BK_FAILMV=1
b.Save && r=0 || r=$?; say fail
__FV_BK_FAILMV=''
b.Save && r=0 || r=$?; say save
b.Save FORCE && r=0 || r=$?; say FORCE
b.Load && r=0 || r=$?; say again
[ "$RESULT$REPLY" = minemine ] || out+=RESULT
b.List arr; say "list$RESULT"
state; [ "$s0" = "$ST" ] || out+="STATE $s0 -> $ST"
for (( i = 0; i < ${#arr[@]}; i++ )); do printf -v q '%s' "${arr[i]}"; out+="<$q>"; done
b.delete
printf '%s' "$out"
BODY
{
    printf '%s\n' "$HEAD" 'columns=2' 'item=0' 'letter=a' 'ITEM=0' 'value=%0A%0a' '# *' 'item=second' $'x=\xff\xc3' 'end=' '* ?' 'sub=0' $'value=\xc3'
} > "$TMP/f0"
# run NAME PRE [VAR=VALUE...]: the body in a child after PRE; $TMP/out.NAME and
# the file $TMP/NAME/f
run() {
    local d=$TMP/$1 pre=$2
    shift 2
    mkdir -- "$d"; : > "$d/0"; : > "$d/a"; cp -- "$TMP/f0" "$d/f"
    ( cd "$d" && env "$@" "$BASH" -c "source '$UNIT' || exit 9
$pre
source '$TMP/body.sh'" ) > "$d.out" 2> "$d.err" < /dev/null
}
run base '' LC_ALL=C.UTF-8
kt_test_start "the body itself"
a=$(tr '\n' '~' < "$TMP/base.out")
w='new:0:none:0|load:0:none:0|add:0:none:0|sub:0:none:1|item:0:none:1|ITEM:2:none:1|letter:2:none:1|badletter:2:none:1|line10:2:none:1|move:0:none:1|edge:1:none:1|change:'
if [[ $a == "$w"*'fail:1:write:1|save:0:none:0|FORCE:2:none:0|again:0:none:0|list'* && $a != *STATE* && $a != *RESULT* && ! -s $TMP/base.err ]]; then kt_test_pass "$a"; else kt_test_fail "$a [$(<"$TMP/base.err")]"; fi
kt_test_start "... and its file: unknown lines kept, ITEM= and %0a are not item= and %0A"
if grep -qx 'ITEM=0' "$TMP/base/f" && grep -qx 'value=%0A%250a' "$TMP/base/f" && [[ $(sed -n 2p "$TMP/base/f") == columns=2 ]]; then kt_test_pass ok; else kt_test_fail "$(cat -v "$TMP/base/f")"; fi

n=0
# st WHAT PRE [VAR=VALUE...]
st() {
    local k=s$(( ++n )) e=''
    if (( $# < 3 )); then run "$k" "$2" LC_ALL=C.UTF-8; else run "$k" "${@:2}"; fi
    kt_test_start "$1"
    cmp -s -- "$TMP/$k.out" "$TMP/base.out" || e+=" answers [$(cat -v "$TMP/$k.out")]"
    cmp -s -- "$TMP/$k/f" "$TMP/base/f" || e+=" file [$(cat -v "$TMP/$k/f")]"
    [[ ! -s $TMP/$k.err ]] || e+=" stderr [$(<"$TMP/$k.err")]"
    [[ $(ls -A "$TMP/$k" | wc -l) -eq 3 ]] || e+=" files [$(ls -A "$TMP/$k")]"
    if [[ -z $e ]]; then kt_test_pass ok; else kt_test_fail "$e"; fi
}
st "nocasematch" 'shopt -s nocasematch'
st "failglob" 'shopt -s failglob'
st "nullglob, dotglob, extglob" 'shopt -s nullglob dotglob extglob'
st "noglob" 'set -f'
st "noclobber" 'set -C'
st "set -eu" 'set -eu'
st "allexport" 'set -a'
st "set -eu, pipefail, inherit_errexit, nocasematch" 'set -euo pipefail; shopt -s inherit_errexit nocasematch'
st "IFS empty" "IFS=''"
st "IFS of digits" 'IFS=0123456789'
st "IFS of the format's letters" 'IFS=$'"'"'=aeiklmtu/._'"'"
st "IFS of a blank only" "IFS=' '"
st "the C locale" '' LC_ALL=C
st "no locale at all" '' -u LC_ALL -u LANG -u LC_CTYPE
st "LANG=C.UTF-8 only" '' -u LC_ALL LANG=C.UTF-8
st "a readonly LC_ALL=C" 'readonly LC_ALL' LC_ALL=C
st "a readonly LC_ALL=C.UTF-8" 'readonly LC_ALL=C.UTF-8'
st "... under set -eu" 'readonly LC_ALL=C.UTF-8; set -eu'
st "a readonly LC_ALL that is unset" 'readonly LC_ALL' -u LC_ALL LANG=C.UTF-8
st "umask 000" 'umask 000'

kt_test_section "005: a readonly UTF-8 LC_ALL and the limits"
printf -v x '%*s' 8000 ''; x=${x// /$'\xd0\xb6'}
r=$(cd "$TMP" && "$BASH" -c "readonly LC_ALL=C.UTF-8; source '$UNIT'; x=\$1; TBookmarks.new b long
b.Insert 0 item t \$'\xd0\xb6' \"\$x\"; printf '%s ' \$?; b.Insert 0 item t '' \"\$x\$x\"; printf '%s %s ' \$? \$(b.reason)
b.Insert 0 item t '' \"\${x:0:7989}\"\$'\xff'; printf '%s ' \$?; b.Save; printf '%s ' \$?
for l in \$'\xff' \$'\xd0' \$'\xd0\xb6\xd0\xb6' '~' ' ' \$'\t' \$'\xc2\x85' \$'\xe3\x80\x80'; do b.Insert 0 item t \"\$l\"; printf '%s' \$?; done" _ "$x" 2>&1)
REPLY=$r; is "a line's limit is in bytes there too, a letter is one character" '0 1 toolong 0 0 22222222'
fresh "$TMP/long"; call Load; REPLY="$REPLY $(LC_ALL=C; [ "${m_bk_v[1]}" = "$x" ] && echo same)"
is "... and another session reads that file" '0 none 0 same'

# (10 that are a letter, then 22 that are none)
cat > "$TMP/letters.sh" <<'BODY'
TBookmarks.new b ''
for l in a '%' $'\xc2\xa1' $'\xc3\xbf' $'\xd0\xb6' $'\xe1\x9a\x81' $'\xe2\x80\x90' $'\xe4\xb8\xad' $'\xef\xbf\xbd' $'\xf0\x9f\x98\x80' \
    '~' ' ' $'\x1f' $'\x7f' $'\xc2\x80' $'\xc2\xa0' $'\xe1\x9a\x80' $'\xe2\x80\x80' $'\xe2\x80\x8f' $'\xe2\x80\xa8' $'\xe2\x80\xaf' $'\xe2\x81\x9f' $'\xe2\x81\xaf' \
    $'\xe3\x80\x80' $'\xef\xbb\xbf' $'\xed\xa0\x80' $'\xed\xa0\x80a' $'\xf4\x90\x80\x80' $'\xc0\xaf' $'\xf0\x9f\x98' $'\xff' $'\xd0\xb6a'; do
    b.Insert 0 item t "$l" 2>/dev/null; printf '%s' $?
done
BODY
for a in '' 'readonly LC_ALL=C' 'readonly LC_ALL=C.UTF-8' 'readonly LC_ALL=C.UTF-8; shopt -s nocasematch'; do
    REPLY=$("$BASH" -c "$a
source '$UNIT'; source '$TMP/letters.sh'" 2>&1 </dev/null)
    is "the same characters are letters: ${a:-as usual}" 00000000002222222222222222222222
done
REPLY=$("$BASH" -c "source '$UNIT'; set -a; printf -v x '%*s' 16000 ''; TBookmarks.new b '$TMP/big'
for i in {1..12}; do b.Insert 0 item \$i '' \"\$x\"; done; b.Save; printf '%s ' \$?; b.Insert 0 line; b.Save; echo \$? \${b_data[reason]}" 2>&1 </dev/null)
is "allexport and a list of 190 KB: the commands of a write can still be started" '0 0 none'

kt_test_log "005_CallerState.sh completed"
