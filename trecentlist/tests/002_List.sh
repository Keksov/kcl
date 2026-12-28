#!/usr/bin/env bash
# 002_List.sh - the list itself: order, one record a value, Max, labels and
# extras, Get out of range, List and the names of arrays, FILE '' = this session
# only, and values of every kind, in memory and after the way through the file.

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/trl_testlib.sh"
trl_init "$(basename "$0" .sh)" "$@"

kt_test_section "002: order and one record a value"
fresh
m.Add a; m.Add b; m.Add c
rows; is "the newest first" 'c b a'
m.Add a
rows; is "an older record of the value goes" 'a c b'
m.Add a; rows; is "... the newest one added again" 'a c b'
m.Add b B1 x; m.Add b; rows; is "... its label and extra go with it" 'b a c'
m.Add A; rows; is "values are compared byte for byte" 'A b a c'
shopt -s nocasematch; m.Add C; shopt -u nocasematch
rows; is "... also under nocasematch" 'C A b a c'
call Count; is "Count: rc 0" '0 none'
m.Count; REPLY=$RESULT; is "... the number" 5
call Remove b; is "Remove: rc 0" '0 none'
rows; is "... gone" 'C A a c'
call Remove nothing; is "... what is not there: rc 0" '0 none'
rows; is "... nothing else went" 'C A a c'
call Clear; rows; REPLY+="|$m_reason$(m.Count)"
is "Clear" '|0'
call Get 0; m.Get 0; REPLY="$? [$RESULT]"; is "Get of an empty list: rc 1 and ''" '1 []'

kt_test_section "002: Max"
fresh
m.Count; REPLY=${m_data[Max]}; is "50 by default" 50
for (( i = 1; i <= 55; i++ )); do m.Add "v$i"; done
m.Count; a=$RESULT; m.Get 49; a+=" $RESULT"; m.Get 50; a+=" $?"; REPLY=$a
is "the oldest go after 50" '50 v6 1'
m.Max = 3; m.Count; a=$RESULT; m.Get 3; a+=" $?"; rows; REPLY="$a $REPLY"
is "Max made smaller: seen at once" '3 1 v55 v54 v53'
m.Add v99; m.Max = 10; rows
is "... and kept at the next Add" 'v99 v55 v54'
for x in 0 -1 '' abc 10000 1.5 ' 3' '3 ' 0x10; do
    fresh; m.Max = "$x"
    for (( i = 1; i <= 52; i++ )); do m.Add "$i"; done
    m.Count
    if [[ $RESULT != 50 ]]; then break; fi
done
REPLY="$RESULT:$x"; is "a Max that is no number from 1 to 9999 is 50" '50:0x10'
fresh; m.Max = 9999; for (( i = 1; i <= 60; i++ )); do m.Add "$i"; done; m.Count; REPLY=$RESULT; is "Max 9999" 60
fresh; m.Max = 1; m.Add a; m.Add b; rows; is "Max 1" b
fresh; m.Max = 08; for i in 1 2 3 4 5 6 7 8 9; do m.Add $i; done; m.Count; REPLY=$RESULT; is "Max 08 is 8" 8
fresh; m.Max = +2; m.Add a; m.Add b; m.Add c; rows; is "Max +2 is 2" 'c b'

kt_test_section "002: labels, extras, Get"
fresh
m.Add /a; m.Add /b 'the B' ; m.Add /c '' 'the focus'; m.Add /d /d 'x y'
m.Get 0; a=$RESULT; m.Get 0 value; a+=",$RESULT"; m.Get 0 label; a+=",$RESULT"; m.Get 0 extra; REPLY="$a,$RESULT"
is "Get: value by default; a label that is the value" '/d,/d,/d,x y'
m.Get 1 label; a=$RESULT; m.Get 1 extra; REPLY="$a,$RESULT"; is "an empty label gives the value" '/c,the focus'
m.Get 2 label; a=$RESULT; m.Get 2 extra; REPLY="$a,[$RESULT]"; is "a label, no extra" 'the B,[]'
m.Get 3 extra; REPLY="$? [$RESULT]"; is "an empty extra: rc 0" '0 []'
rows; is "List: labels as Get gives them" '/d(/d,x y) /c(/c,the focus) /b(the B,) /a'
bad=''
for i in 4 100 -1 -5; do m.Get "$i"; r=$?; [[ $r == 1 && -z $RESULT ]] || bad+=" $i:$r:$RESULT"; done
REPLY=$bad; is "Get out of range: rc 1 and ''" ''
m.Get 00; a=$RESULT; m.Get +1; REPLY="$a $RESULT"; is "indexes as numbers are written" '/d /c'
m.Add /a new; rows; is "a new label takes the old one's place" '/a(new,) /d(/d,x y) /c(/c,the focus) /b(the B,)'
m.Add /a; rows; is "... and none takes it away" '/a /d(/d,x y) /c(/c,the focus) /b(the B,)'

kt_test_section "002: List and the names of arrays"
fresh
m.Add 'a b' x 'v w'
RESULT=old; m.List arr > "$TMP/direct"; r=$?
REPLY="$r $RESULT $(wc -c < "$TMP/direct" | tr -d ' ') ${#arr[@]} $(m.List arr)"
is "RESULT = the count, no output on a direct call; printed once under \$( )" '0 1 0 3 1'
bad=''
for n in '' '1x' 'a b' 'a[0]' RESULT REPLY IFS this state __kk_x __trl_V __trl_out m_rl_v m_rl_l m_rl_e m_data m_class LC_ALL other_rl_v other_rl_e; do
    RESULT=old
    m.List "$n" 2>/dev/null; r=$?
    if [[ $r != 2 || -n $RESULT ]]; then bad+=" $n:$r:$RESULT"; fi
done
rows; REPLY+=$bad
is "a name that is none, a reserved one, the arrays of a list: rc 2, RESULT '', the list whole" 'a b(x,v w)'
declare -A assoc=([k]=v); declare -A assoc0=(); declare -ai ints=(1); readonly rarr=(1); declare -u upper; declare -l lower
bad=''
for n in assoc assoc0 ints rarr upper lower; do m.List "$n" 2>/dev/null; r=$?; [[ $r == 2 ]] || bad+=" $n:$r"; done
REPLY="$bad ${assoc[k]} ${ints[0]}"
is "an associative, integer, readonly, -u or -l variable: rc 2, unchanged" ' v 1'
g() {
    local -a arr=(1 2 3) whole=(1 2)
    local -n el='arr[1]' all=whole
    m.List el 2>/dev/null; REPLY="$? ${arr[*]}"
    m.List all; REPLY+=" $? ${#whole[@]}"
}
g
is "a nameref to one element: rc 2, unchanged; to an array: filled" '2 1 2 3 0 3'
f() {
    local -a Max=(1 2 3 4 5) reason _file _mine
    local x=scalar
    m.List Max && m.List reason && m.List _file && m.List _mine && m.List x || return
    REPLY="${#Max[@]} ${reason[1]} ${_file[2]} ${_mine[0]} ${x[0]} $(m.reason) $(m.Max)"
}
f
is "arrays named as the fields, a local scalar: filled, the fields untouched" '3 x v w a b a b none 50'
m.Clear; arr=(1 2 3); m.List arr; REPLY="$RESULT ${#arr[@]}"; is "an empty list empties the array" '0 0'

kt_test_section "002: this session only"
mkdir -- "$TMP/none"
( cd "$TMP/none" && TRecentList.new s '' && s.Add a && s.Add b && s.Load && s.Add c && s.Remove a && s.Close && rows s >/dev/null && printf '%s|' "$REPLY" \
    && s.Clear && s.Count >/dev/null && printf '%s %s' "$RESULT" "$(s.reason)" ) > "$TMP/session" 2>&1
REPLY=$(<"$TMP/session"); is "FILE '': every member rc 0, reason none" 'c b|0 none'
left "$TMP/none"; is "... nothing written" ''

kt_test_section "002: values"
i=0
# (one by one: a CR written inside `( )` is lost on MSYS2's bash)
vals=()
for v in $'a\tb' $'a\nb' $'a\rb' $'end\n' $'end\r' $'\n' $'\t' $'\r'; do vals+=("$v"); done
vals+=( '%09' '%0A%25%23' '%' '#x' '#' '*' '?' '[a]' ']' 'a]b' '[' '$(echo no)' '`echo no`' '${x}' '-n' '-e' '--' ' lead' 'trail ' ' ' '=' '!' '(' ')' '@' 'a b  c' '\n' '\' '"' "'" $'\xff' $'a\xc3' $'\xd0\xb6\xd0\xb6' $'\xf0\x9f\x98\x80' $'\xef\xbb\xbf' $'\x01\x7f' '~' 'x[$(echo no >&2)]' 'a=b' '&&' ';' '|' '>' 'name with % and	tab' )
fresh; m.Max = 200
for v in "${vals[@]}"; do m.Add "$v" "L$v" "E$v" 2>>"$TMP/v.err"; done
bad='' n=${#vals[@]}
chk() {   # INSTANCE: every value there once, newest first, byte for byte
    local i k
    "$1.Count"; [[ $RESULT == "$n" ]] || bad+=" count:$RESULT"
    for (( i = 0; i < n; i++ )); do
        k=$(( n - 1 - i ))
        "$1.Get" "$i"; [ "$RESULT" = "${vals[k]}" ] || bad+=" v$k"
        "$1.Get" "$i" label; [ "$RESULT" = "L${vals[k]}" ] || bad+=" l$k"
        "$1.Get" "$i" extra; [ "$RESULT" = "E${vals[k]}" ] || bad+=" e$k"
    done
}
chk m
REPLY="$bad$(cat "$TMP/v.err" 2>/dev/null)"; is "${#vals[@]} values of every kind, in memory" ''
TRecentList.new o "$TMP/list"; o.Max = 200; bad=''; chk o
REPLY=$bad; is "... and after the way through the file" ''
# (LC_ALL=C: bytes that are no characters are no text to the BSDs' tools)
a=$(LC_ALL=C grep -c . "$TMP/list")
REPLY="$a $(LC_ALL=C tr -cd '\r' < "$TMP/list" | wc -c | tr -d ' ')"
is "... one line a record there, no CR" "$(( n + 1 )) 0"
bad=''
for v in "${vals[@]}"; do o.Remove "$v" || bad+=" rm"; done
o.Count; REPLY="$bad $RESULT"; is "each removed by its value" ' 0'
want "$TMP/want"; same "... the file holds the first line only" "$TMP/list" "$TMP/want"
o.delete
bad=''
fresh; m.Add x; for v in "${vals[@]}"; do m.Add "$v"; m.Add "$v"; m.Remove "$v"; rows; [[ $REPLY == x ]] || bad+=" [$v]"; done
REPLY=$bad; is "added twice, removed once: nothing of it left" ''
fresh; m.Add v v; TRecentList.new o "$TMP/list"; rows o; a=$REPLY; o.delete
want "$TMP/want" "v$TAB$TAB"
REPLY=$a; is "a label equal to the value" v
same "... is written empty" "$TMP/list" "$TMP/want"

kt_test_section "002: a long list of values that look alike"
fresh; m.Max = 500
for (( i = 0; i < 300; i++ )); do m.Add "k$i" || break; done
m.Add k0; m.Add k150
m.Count; a=$RESULT; m.Get 0; a+=" $RESULT"; m.Get 1; a+=" $RESULT"; m.Get 299; a+=" $RESULT"; REPLY=$a
is "300 values, two of them again" '300 k150 k0 k1'

kt_test_log "002_List.sh completed"
