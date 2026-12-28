#!/usr/bin/env bash
# 006_CallerState.sh - the caller's shell neither changes what trecentlist does
# nor is changed by it. One body (every member; a file with comments, CRs, a cut
# line and bytes that are not UTF-8; a compaction at Load; refusals; a failed
# and a good write; a link where one can be made) runs in a child bash under
# each state: nocasematch, failglob, nullglob, noglob, extglob, an odd IFS, set
# -eu, noclobber, allexport, a CHLD trap that sets REPLY and RESULT, a DEBUG
# trap that prints under set -T, the C, a UTF-8 and no locale, a readonly
# LC_ALL (C, UTF-8, set -e too). Wanted each time: the same answers, the same
# files byte for byte, nothing on stderr, and options, IFS and locale as before.

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/trl_testlib.sh"
trl_init "$(basename "$0" .sh)" "$@"

kt_test_section "006: the caller's state"

cat > "$TMP/body.sh" <<'BODY'
zh=$'\xd0\xb6'
state() { ST="[$IFS] $- $BASHOPTS $SHELLOPTS ${#zh} [${LC_ALL-unset}] ${LC_ALL[@]@a} $(umask) [$PWD]"; }
out=''
say() { out+="$1:$r:${b_data[reason]}|"; }
# (RESULT of the funcs only; a trap of the caller's may set it any other time)
res() { out+="$1:$r:$RESULT:${b_data[reason]}|"; }
state; s0=$ST
TRecentList.new b f && r=0 || r=$?; say new
b.Max = 3
b.Count >/dev/null && r=0 || r=$?; res count
b.Get 0 >/dev/null && r=0 || r=$?; res get0
b.Get 1 label >/dev/null && r=0 || r=$?; res label
b.Get 2 extra >/dev/null && r=0 || r=$?; res extra
b.Get 9 >/dev/null && r=0 || r=$?; res get9
b.Get 0 VALUE >/dev/null && r=0 || r=$?; res VALUE
b.Add $'\xff a*?\t' $'T \xd0\xb6\xc3' $'\xd0\xb6' && r=0 || r=$?; say add
b.Add '%0a[a]' '*' '$(echo x)' && r=0 || r=$?; say add2
b.Add '#K' && r=0 || r=$?; say add3
b.Add '#k' && r=0 || r=$?; say addcase
b.Add '' && r=0 || r=$?; say empty
b.Add "${zh}x" '' $'a\rb\nc' && r=0 || r=$?; say add4
printf -v q '%*s' 950 ''; q=${q// /q}
b.Add "$q" && r=0 || r=$?; say toolong
b.Add v "$q" e && r=0 || r=$?; say cut
b.Max = 9
__TLF_FAILMV=1
b.Remove '#K' && r=0 || r=$?; say fail
__TLF_FAILMV=''
b.Remove '#k' && r=0 || r=$?; say remove
b.Remove NOTHING && r=0 || r=$?; say nothing
b.Load && r=0 || r=$?; say load
declare -a arr
b.List arr >/dev/null && r=0 || r=$?; res list
b.List '1x' >/dev/null && r=0 || r=$?; res badname
for (( i = 0; i < ${#arr[@]}; i++ )); do printf -v q '%s' "${arr[i]}"; out+="<$q>"; done
b.Max = 1; b.Add last && r=0 || r=$?; say last
b.Close && r=0 || r=$?; say close
cp -- f closed
b.Add one && r=0 || r=$?; say one
b.Clear && r=0 || r=$?; say clear
b.Add two && r=0 || r=$?; say two
TRecentList.new n new/deeper/g && r=0 || r=$?; say new2
n.Add made && r=0 || r=$?; say made
if [[ -L ln ]]; then
    TRecentList.new k ln; k.Add p; k.Add q; k.Remove p && r=0 || r=$?; say link
    [[ -L ln ]] || out+='LINK CUT|'
    k.delete
fi
state; [ "$s0" = "$ST" ] || out+="STATE $s0 -> $ST"
b.delete; n.delete
printf '%s' "$out" > "$TRL_OUT"
BODY
{
    printf '\xef\xbb\xbf%s\r\n' "$HEAD"
    printf '%s\n' "" "old1$TAB$TAB" "" "dup${TAB}A$TAB"$'\r' "# comment$TAB$TAB" "cut" "" "%23k${TAB}K$TAB%0A%250a" $'\xff\xc3\t\xd0\t\xe9' "" "dup${TAB}B${TAB}x${TAB}y"
    for i in 1 2 3 4 5 6 7 8 9 10 11 12; do printf '\nn%s\t\t\n' "$i"; done
} > "$TMP/f0"
printf '%s\n\nz\t\t\n' "$HEAD" > "$TMP/z0"
# (can a link be made here)
can=''
if link z0 "$TMP/lnprobe"; then can=1; fi
# run NAME PRE [VAR=VALUE...]: the body in a child after PRE; $TMP/out.NAME and
# the files in $TMP/NAME
run() {
    local d=$TMP/$1 pre=$2
    shift 2
    mkdir -- "$d"; : > "$d/0"; : > "$d/a"; cp -- "$TMP/f0" "$d/f"; cp -- "$TMP/z0" "$d/z"
    if [[ -n $can ]]; then link z "$d/ln" || :; fi
    ( cd "$d" && env -u LANG -u LC_CTYPE "$@" TRL_D="$TMP" TRL_OUT="$d.out" KBOOL_IMAGE=off "$BASH" -c "source '$KBOOL'; source '$UNIT' || exit 9
$pre
source '$TMP/body.sh'" ) > /dev/null 2> "$d.err" < /dev/null
}
run base '' LC_ALL=C.UTF-8
kt_test_start "the body itself"
a=$(<"$TMP/base.out")
w='new:0:none|count:0:3:none|get0:0:n12:none|label:0:n11:none|extra:0::none|get9:1::none|VALUE:2::none|add:0:none|add2:0:none|add3:0:none|addcase:0:none|empty:2:none|add4:0:none|toolong:1:toolong|cut:0:none|fail:1:write|remove:0:none|nothing:0:none|load:0:none|list:0:9:'
if [[ $a == "$w"* && $a == *'last:0:none|close:0:none|one:0:none|clear:0:none|two:0:none|new2:0:none|made:0:none|'* && $a != *STATE* && $a != *CUT* && ! -s $TMP/base.err ]]; then kt_test_pass "$a"; else kt_test_fail "$a [$(<"$TMP/base.err")]"; fi
kt_test_start "... and its files"
printf '%s\n\nlast\t\t\n' "$HEAD" > "$TMP/w1"; printf '%s\n\ntwo\t\t\n' "$HEAD" > "$TMP/w2"; printf '%s\n\nmade\t\t\n' "$HEAD" > "$TMP/w3"
if cmp -s "$TMP/base/closed" "$TMP/w1" && cmp -s "$TMP/base/f" "$TMP/w2" && cmp -s "$TMP/base/new/deeper/g" "$TMP/w3"; then kt_test_pass ok
else kt_test_fail "$(cat -v "$TMP/base/closed" "$TMP/base/f")"; fi

# the cases, four at a time
ST_W=() ST_P=() ST_V=()
st() { ST_W+=("$1") ST_P+=("$2"); if (( $# > 2 )); then shift 2; ST_V+=("$*"); else ST_V+=(LC_ALL=C.UTF-8); fi; }
st "nocasematch" 'shopt -s nocasematch'
st "failglob" 'shopt -s failglob'
st "nullglob, dotglob, extglob" 'shopt -s nullglob dotglob extglob'
st "noglob" 'set -f'
st "noclobber" 'set -C'
st "set -eu" 'set -eu'
st "allexport" 'set -a'
st "set -eu, pipefail, inherit_errexit, nocasematch, failglob" 'set -euo pipefail; shopt -s inherit_errexit nocasematch failglob'
st "IFS empty" "IFS=''"
st "IFS of digits" 'IFS=0123456789'
st "IFS of the format's letters" 'IFS=$'"'"'#%klnotx._'"'"
st "IFS of a blank only" "IFS=' '"
st "a CHLD trap that sets REPLY and RESULT" 'trap '"'"'REPLY=trapped RESULT=trapped; : >> "$TRL_D/chld"'"'"' CHLD'
# (what it prints goes to stdout, which is thrown away: it must not get into what
# the unit reads through a `$( )`, the target of a link)
st "a DEBUG trap that prints, set -T" 'set -T; trap '"'"'printf trapped'"'"' DEBUG'
st "the C locale" '' LC_ALL=C
st "no locale at all" '' -u LC_ALL
st "LANG=C.UTF-8 only" '' -u LC_ALL LANG=C.UTF-8
st "a readonly LC_ALL=C" 'readonly LC_ALL' LC_ALL=C
st "a readonly LC_ALL=C.UTF-8" 'readonly LC_ALL=C.UTF-8'
st "... under set -eu" 'readonly LC_ALL=C.UTF-8; set -eu'
st "a readonly LC_ALL that is unset" 'readonly LC_ALL' -u LC_ALL LANG=C.UTF-8
st "a readonly IFS" 'readonly IFS'
st "umask 000" 'umask 000'
for i in "${!ST_W[@]}"; do
    read -r -a v <<< "${ST_V[i]}"
    run "s$i" "${ST_P[i]}" "${v[@]}" &
    if (( i % 4 == 3 )); then wait; fi
done
wait
# (the state differs by what the case sets: it is compared inside the body)
for i in "${!ST_W[@]}"; do
    e=''
    kt_test_start "${ST_W[i]}"
    cmp -s -- "$TMP/s$i.out" "$TMP/base.out" || e+=" answers [$(cat -v "$TMP/s$i.out")]"
    for f in closed f new/deeper/g z; do cmp -s -- "$TMP/s$i/$f" "$TMP/base/$f" || e+=" $f [$(cat -v "$TMP/s$i/$f" 2>&1)]"; done
    [[ ! -s $TMP/s$i.err ]] || e+=" stderr [$(<"$TMP/s$i.err")]"
    [[ $(ls -A "$TMP/s$i" | tr '\n' ' ') == "$(ls -A "$TMP/base" | tr '\n' ' ')" ]] || e+=" files [$(ls -A "$TMP/s$i")]"
    if [[ -z $e ]]; then kt_test_pass ok; else kt_test_fail "$e"; fi
done
kt_test_start "... and the CHLD trap did run"
if [[ -e $TMP/chld ]]; then kt_test_pass ok; else kt_test_fail "it never ran"; fi

kt_test_section "006: a readonly UTF-8 LC_ALL and the values"
printf -v x '%*s' 300 ''; x=${x// /$'\xd0\xb6'}
r=$(cd "$TMP" && "$BASH" -c "readonly LC_ALL=C.UTF-8; source '$KBOOL'; source '$UNIT'; x=\$1
TRecentList.new b long; b.Add \"\$x\" '' \$'\xff'; printf '%s ' \$?; b.Add \$'a\xc3' \"\$x\"; printf '%s ' \$?
TRecentList.new c long; c.Get 1 >/dev/null; [ \"\$RESULT\" = \"\$x\" ] && printf same; c.Get 0 >/dev/null; [ \"\$RESULT\" = \$'a\xc3' ] && printf ' same'" _ "$x" 2>&1)
REPLY=$r; is "another session reads them as they were" '0 0 same same'

# (bash 5.1 and 5.2 on musl, in a UTF-8 locale: `%%` on a broken character before a
# `\` gives what lies in the memory. README, Limits)
musl=''
if [[ $MACHTYPE == *musl* ]] && (( BASH_VERSINFO[0] * 100 + BASH_VERSINFO[1] < 503 )); then musl=1; fi
for l in 'readonly LC_ALL=C.UTF-8;' 'LC_ALL=C.UTF-8;' 'LC_ALL=C;' ':; readonly IFS'; do
    d=$TMP/bytes.${l//[!A-Za-z]/} b=$'\xe2\\b'
    if [[ -n $musl && $l == readonly* ]]; then skip "bash $BASH_VERSION on musl" 'a broken character before a backslash'; b=b; fi
    REPLY=$("$BASH" -c "${l%%;*}; source '$KBOOL'; source '$UNIT'; ${l#*;}
i=0 b=''
v=(\"\$1\" \$'\\xf0\\x9f\\x01' \$'\\xe2\\x82\\x01x' \$'\\xc3' \$'\\xd0\\xb6\\\\' \$'\\x01\\x7f\\xff')
TRecentList.new a '$d'; for x in \"\${v[@]}\"; do a.Add \"\$x\" '' \"\$x\"; done
TRecentList.new c '$d'
for x in \"\${v[@]}\"; do
    i=\$((i+1)); c.Get \$((6-i)) >/dev/null; [ \"\$RESULT\" = \"\$x\" ] || b+=\" v\$i\"
    c.Get \$((6-i)) extra >/dev/null; [ \"\$RESULT\" = \"\$x\" ] || b+=\" e\$i\"
done
for x in \"\${v[@]}\"; do c.Remove \"\$x\" || b+=' rc'; done
TRecentList.new e '$d'; e.Count >/dev/null; printf '%s left%s' \"\$RESULT\" \"\$b\"" _ "$b" 2>&1 </dev/null)
    is "bytes that are no characters, $l: read as they were, and removed" '0 left'
done

kt_test_section "006: a LANG that is not UTF-8, a name outside ASCII"
# (the Windows runtimes: bash, cp and mv have to mean one file by the name, or a
# rewriting takes another file than the one that was read)
mkdir -- "$TMP/lang"
for l in ru_RU.CP1251 de_DE.ISO-8859-1; do
    mkdir -- "$TMP/lang/$l"
    REPLY=$(env -u LC_ALL -u LC_CTYPE LANG=$l "$BASH" -c "source '$KBOOL'; source '$UNIT'; f='$TMP/lang/$l/'\$'n\\xc3\\xa4me/list'
TRecentList.new a \"\$f\"; a.Add one; a.Add two; a.Add three; a.Remove two; printf '%s %s|' \$? \${a_data[reason]}
TRecentList.new b \"\$f\"; declare -a r; b.List r >/dev/null; printf '%s %s %s' \$? \"\${r[0]-}\" \"\${r[3]-}\"" 2>&1 </dev/null)
    REPLY+="|$(ls -A -- "$TMP/lang/$l" | wc -l | tr -d ' ')"
    is "LANG=$l: the same file for every step" '0 none|0 three one|1'
done

kt_test_log "006_CallerState.sh completed"
