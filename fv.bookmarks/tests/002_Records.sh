#!/usr/bin/env bash
# 002_Records.sh - the records in memory: Insert, Change, Remove, Move, List,
# without a file. Every refusal leaves the records and `dirty` as they were
# and says why; a sub is inserted with its end, removed and moved with all it
# holds; Move goes through two levels and back; 8 levels; 500 records and one
# more; letters; values of any bytes.

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fvb_testlib.sh"
fvb_init "$(basename "$0" .sh)" "$@"

kt_test_section "002: Insert, Change, Remove"
fresh ''
REPLY="$(m.noun) $(m.reason) $(m.dirty)"
is "a new list: noun place, reason none, not dirty" 'place none 0'
rows
is "... and empty" ''
m.noun = 'data base'
REPLY=$(m.noun)
is "noun is set with blanks" 'data base'
call Insert 0 item One o 1; a=$REPLY
call Insert 0 sub Sub s; a+=/$REPLY
call Insert 1 line; a+=/$REPLY
call Insert 1 item Two '' 2; a+=/$REPLY
call Insert 5 item Last; a+=/$REPLY
REPLY=$a
is "Insert: at the front, inside, at the end: rc 0, dirty" '0 none 1/0 none 1/0 none 1/0 none 1/0 none 1'
rows
is "... the sub came with its end" 'sub(Sub,s,) item(Two,,2) line end item(One,o,1) item(Last,,)'
call Change 1 Zwei z 22; a=$REPLY
call Change 0 '' ''  ''; a+=/$REPLY
rows
is "Change: title, letter, value; a sub without a title or letter" 'sub item(Zwei,z,22) line end item(One,o,1) item(Last,,)'
REPLY=$a
is "... rc 0" '0 none 1/0 none 1'
W='sub item(Zwei,z,22) line end item(One,o,1) item(Last,,)'
# bad MEMBER ARG...: rc 2, reason none, nothing changed
BAD=''
bad() {
    call "$@" 2>/dev/null
    if [[ $REPLY != "2 none 0" ]]; then BAD+=" [$*: $REPLY]"; fi
    rows
    if [ "$REPLY" != "$W" ]; then BAD+=" [$*: $REPLY]"; fi
}
m_data[dirty]=0
for i in '' -1 +1 7 x 1x 1.0 ' 1' '1 ' 0x1 99999999999 'a[$(: > "$TMP/evil")]'; do bad Insert "$i" line; bad Change "$i" t l v; bad Remove "$i"; bad Move "$i" 1; done
bad Insert; bad Insert 0; bad Insert 0 item a b c d; bad Insert 0 end; bad Insert 0 Item; bad Insert 0 ''; bad Insert 0 'item '
bad Insert 0 line t; bad Insert 0 line '' l; bad Insert 0 line '' '' v; bad Insert 0 sub t l v
bad Change; bad Change 1; bad Change 1 a b; bad Change 1 a b c d; bad Change 6 a b c; bad Change 2 a '' ''; bad Change 3 a '' ''; bad Change 0 a b c
bad Remove; bad Remove 3; bad Remove 6; bad Remove 1 2; bad Move 1; bad Move 1 2; bad Move 1 0; bad Move 1 +1; bad Move 3 1; bad Move 3 -1; bad Move 1 1 1
REPLY=$BAD
is "malformed: no such index, kind or field, an end alone, a wrong count: rc 2, nothing changed" ''
kt_test_start "... and no index is evaluated"
if [[ ! -e $TMP/evil ]]; then kt_test_pass ok; else kt_test_fail evil; fi
call Insert 007 line 2>/dev/null; a=$REPLY; call Insert 006 line; REPLY="$a/$REPLY"
is "an index with zeros is decimal" '2 none 0/0 none 1'
m.Remove 6
m_data[dirty]=0
call Change 1 Zwei z 22
is "a Change to the same texts is none: not dirty" '0 none 0'
call Remove 0; a=$REPLY; rows; REPLY="$a: $REPLY"
is "Remove a sub: with all it holds" '0 none 1: item(One,o,1) item(Last,,)'
m.Remove 1; m.Remove 0; rows; a=$REPLY; call Remove 0 2>/dev/null; REPLY="$a|$REPLY"
is "... down to nothing" '|2 none 1'

kt_test_section "002: Move"
# the way of the item X through `A sub{ B sub{ } line } C`, down and up
fresh ''
m.Insert 0 item X; m.Insert 1 item A; m.Insert 2 sub S; m.Insert 3 item B; m.Insert 4 sub T; m.Insert 6 line; m.Insert 8 item C
S0='item(X,,) item(A,,) sub(S,,) item(B,,) sub(T,,) end line end item(C,,)'
rows; is "the list" "$S0"
way=() n=0 r=''
for (( i = 0; i < 8; i++ )); do rows; way+=("$REPLY"); call Move "$i" 1; r+=${REPLY%% *}; done
rows; REPLY="$r $REPLY"
is "down through two levels to the end, a step a record" '00000000 item(A,,) sub(S,,) item(B,,) sub(T,,) end line end item(C,,) item(X,,)'
call Move 8 1; a=$REPLY; rows; REPLY="$a $REPLY"
is "one more: rc 1, nothing changed" '1 none 1 item(A,,) sub(S,,) item(B,,) sub(T,,) end line end item(C,,) item(X,,)'
REPLY="${way[2]} | ${way[4]} | ${way[5]}"
is "into a sub from above, into the inner one, out of it" 'item(A,,) sub(S,,) item(X,,) item(B,,) sub(T,,) end line end item(C,,) | item(A,,) sub(S,,) item(B,,) sub(T,,) item(X,,) end line end item(C,,) | item(A,,) sub(S,,) item(B,,) sub(T,,) end item(X,,) line end item(C,,)'
b=''
for (( i = 8; i > 0; i-- )); do m.Move "$i" -1 || b+=" rc:$i"; rows; [ "$REPLY" = "${way[i - 1]}" ] || b+=" $i:[$REPLY]"; done
REPLY=$b; is "and back up by the same steps" ''
call Move 0 -1; is "at the top: rc 1" '1 none 1'
r=''
for i in 2 1; do m.Move "$i" -1; r+=$?; done
rows; REPLY="$r $REPLY"
is "a sub moves as a block" '00 sub(S,,) item(B,,) sub(T,,) end line end item(X,,) item(A,,) item(C,,)'
m.Move 0 1; m.Move 1 1; m.Move 3 -1; m.Insert 1 sub U; r=''
for i in 3 4 5; do m.Move "$i" -1 || r+=$i; done
rows
b=$REPLY; m.Move 3 -1; a=$?; rows
kt_test_start "blocks and items keep every sub balanced"
d=0 w=''
for x in $REPLY; do case $x in sub*) d=$(( d + 1 )) ;; end) d=$(( d - 1 )) ;; esac; (( d >= 0 )) || w=bad; done
if [[ -z $w && $d == 0 ]]; then kt_test_pass ok; else kt_test_fail "[$b] $a [$REPLY]"; fi

kt_test_section "002: the limits"
fresh ''
r=''
for (( i = 0; i < 8; i++ )); do m.Insert "$i" sub "L$i"; r+=$?; done
m.Insert 16 sub M; m.Insert 17 sub N
rows; W=$REPLY; m_data[dirty]=0
call Insert 8 sub no; a=$REPLY
call Insert 8 item yes; a+=/$REPLY; m.Remove 8; m_data[dirty]=0
rows; [ "$REPLY" = "$W" ] || a+="[$REPLY]"
REPLY=$r/$a
is "8 levels; a ninth is refused with full, an item there is not" '00000000/1 full 0/0 none 1'
# M (2 levels) up into the outermost: 7 more steps fit until 6 are around it
r=''
for (( i = 16; i > 8; i-- )); do call Move "$i" -1; r+=${REPLY%% *}; [[ ${REPLY%% *} == 0 ]] || break; done
REPLY="$r $i ${REPLY#* }"
is "a block of two levels goes into 6 levels and not into a 7th: full" '0000001 10 full 1'
fresh ''
for i in 0 1 2 3 4 5 6 7; do m.Insert "$i" sub "$i"; done
m.Insert 0 sub M; r=''
for i in 0 1 2 3 4 5 6 7; do call Move "$i" 1; r+=${REPLY%% *}; done
a=$REPLY; rows; REPLY="$r ${a#* }|${REPLY%%M*}"
is "a sub from above goes down into 7 levels and not into the 8th: full" '00000001 full 1|sub(0,,) sub(1,,) sub(2,,) sub(3,,) sub(4,,) sub(5,,) sub(6,,) sub('
fresh ''
m.Insert 0 sub S
for (( i = 0; i < 497; i++ )); do m.Insert 1 item "$i" || break; done
m_data[dirty]=0
call Insert 0 sub X; a=$i/$REPLY
call Insert 0 item last; a+=/$REPLY
call Insert 0 item over; a+=/$REPLY; m_data[dirty]=0
call Insert 0 line; a+=/$REPLY
m.List arr; REPLY=$a/$RESULT
is "500 records, an end counted; a sub needs two places" '497/1 full 0/0 none 1/1 full 1/1 full 0/500'

kt_test_section "002: letters and texts"
fresh ''
bad=''
for l in a Z 0 '%' '#' '=' '\' '*' '$' '"' $'\xd0\xb6' $'\xe4\xb8\xad' $'\xf0\x9f\x98\x80' $'\xc3\xa9'; do m.Insert 0 item t "$l" v && [ "${m_bk_l[0]}" = "$l" ] || bad+=" $l"; done
rows; W=$REPLY; m_data[dirty]=0
for l in '~' ' ' $'\t' $'\n' $'\r' $'\x01' $'\x7f' ab $'\xd0\xb6\xd0\xb6' $'\xff' $'\xd0' $'\xb6' $'\xc2\x85' $'\xc2\xa0' $'\xe3\x80\x80' $'\xe2\x80\x8b' $'\xef\xbb\xbf' $'\xed\xa0\x80' $'\xe0\x80\x80' $'\xf4\x90\x80\x80' $'\xd0\xb6a' 'a '; do
    call Insert 0 item t "$l" v 2>/dev/null; [[ $REPLY == '2 none 0' ]] || bad+=$(printf ' %q:%s' "$l" "$REPLY")
    call Change 0 t "$l" v 2>/dev/null; [[ $REPLY == '2 none 0' ]] || bad+=$(printf ' c%q:%s' "$l" "$REPLY")
    call Add v t "$l" 2>/dev/null; [[ $REPLY == '2 none 0' ]] || bad+=$(printf ' a%q:%s' "$l" "$REPLY")
done
rows; [ "$REPLY" = "$W" ] || bad+=" changed"
REPLY=$bad
is "one character, not a blank, a control character, ~ or broken UTF-8; else rc 2" ''
fresh ''
v=$' \t$(: > evil)`x`~%09%%25\r\n#\xff\xc3 & \\ "\x27 '
m.Insert 0 item "$v" '' "$v"; m.Insert 0 sub "$v"; m.Change 2 "$v$v" x "$v$v"
m.List arr
kt_test_start "a title and a value of any bytes come back as they are"
if [[ ${#arr[@]} == 12 ]] && [ "${arr[1]}" = "$v" ] && [ "${arr[9]}" = "$v$v" ] && [ "${arr[11]}" = "$v$v" ]; then kt_test_pass ok; else kt_test_fail "$(printf '%q ' "${arr[@]}")"; fi
fresh ''; m.Insert 0 item v
g() {
    local -a arr=(1 2 3) whole=(1 2)
    local -n el='arr[1]' all=whole
    m.List el 2>/dev/null; REPLY="$? ${arr[*]}"
    m.List all; REPLY+=" $? ${#whole[@]}"
}
g
is "a nameref to one element: rc 2, unchanged; to an array: filled" '2 1 2 3 0 4'
printf -v x '%*s' 16378 ''; x=${x// /x}
m_data[dirty]=0
call Insert 0 item t '' "$x"; a=$REPLY; m_data[dirty]=0
call Insert 0 item t '' "x$x"; a+=/$REPLY; call Insert 0 item "xx$x"; a+=/$REPLY
call Insert 0 item t '' "${x:3}"$'\t'; a+=/$REPLY; m_data[dirty]=0; call Insert 0 item t '' "${x:2}"$'\t'; a+=/$REPLY; call Change 1 "xx$x" '' ''; a+=/$REPLY
call Add "x$x" t; REPLY=$a/$REPLY
is "a text whose line in the file would be over 16384 bytes: toolong, nothing changed" '0 none 1/1 toolong 0/1 toolong 0/0 none 1/1 toolong 0/1 toolong 0/1 toolong 0'

kt_test_section "002: two lists, and the end of one"
fresh ''
m.Insert 0 item mine; TBookmarks.new n ''; n.Insert 0 line; rows; a=$REPLY; rows n; REPLY="$a|$REPLY"
is "two instances do not mix" 'item(mine,,)|line'
n.delete; TBookmarks.new n ''; rows n; a=$REPLY; n.delete
REPLY="$a|$(compgen -v n_)"
is "delete frees the arrays; the name starts empty again" '|'
r=''
for args in '' 'f readwrite' 'f readonly x'; do
    TBookmarks.new n $args 2>/dev/null; r+=$?; n.Insert 0 line; call Load >/dev/null 2>&1; n.Save; r+=$?$(n.reason)' '; n.delete
done
REPLY=$r
is "a malformed Create: rc 2, a list without a file" '21notfile 21notfile 21notfile '

kt_test_log "002_Records.sh completed"
