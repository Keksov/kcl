#!/usr/bin/env bash
# 003_File.sh - reading the file: every state of the plan's table (missing, ok,
# foreign, toolong, notfile, unreadable) with what Load says, what is in
# memory, whether Save may write, and the file byte for byte as it was after a
# refused Save; the round trip of any bytes; lines the class does not know,
# comments, CR LF, a BOM: written back, three writes the same bytes.

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fvb_testlib.sh"
fvb_init "$(basename "$0" .sh)" "$@"
F=$TMP/f WAS=$TMP/was
# file LINE...: the file F of these lines (LF ends)
file() { printf '%s\n' "$@" > "$F"; }
# state WHAT WANT-LOAD ROWS WANT-SAVE: Load, List, a change in memory, Save,
# Save force
state() {
    local a b
    [[ ! -f $F ]] || cp -- "$F" "$WAS" 2>/dev/null
    fresh "$F"
    call Load; a=$REPLY
    rows; b=$REPLY
    m.Insert 0 item new
    call Save; a+=/$REPLY
    if [[ $REPLY != 0* ]]; then call Save force; a+=/$REPLY; fi
    rows
    REPLY="$a|$b|$REPLY"
    is "$1" "$2/$4|$3|item(new,,)${3:+ $3}"
}

kt_test_section "003: the states"
rm -f -- "$F"
state "missing: rc 1, empty, a Save makes it" '1 missing 0' '' '0 none 0'
printf '%s\nitem=new\n' "$HEAD" > "$TMP/want"
same "... the file" "$F" "$TMP/want"
: > "$F"
state "an empty file: ok" '0 none 0' '' '0 none 0'
same "... the same file" "$F" "$TMP/want"
printf '%s' "$HEAD" > "$F"
state "the head only, without its LF: ok" '0 none 0' '' '0 none 0'
printf '\xef\xbb\xbf%s\r\nitem=a\r\nvalue=v\r\n' "$HEAD" > "$F"
state "a BOM and CR LF: ok" '0 none 0' 'item(a,,v)' '0 none 0'
printf '%s\nitem=new\nitem=a\nvalue=v\n' "$HEAD" > "$TMP/want"
same "... gone after a write" "$F" "$TMP/want"
R='1 foreign 1/1 foreign 1'
i=0
for h in "$HEAD " "# kbool bookmarks 2" "${HEAD^^}" 'item=a' '' "$HEAD$HEAD" "$HEAD"$'\r\r' $'\xef\xbb\xbf\xef\xbb\xbf'"$HEAD"; do
    file "$h" item=a
    state "foreign $(( ++i )): $(printf %q "$h")" '1 foreign 0' '' "$R"
    same "... not touched" "$F" "$WAS"
done
printf '%s\nitem=a\nvalue=x\0y\nitem=b\n' "$HEAD" > "$F"
state "a NUL byte: foreign (bash would lose the rest of its line)" '1 foreign 0' '' "$R"
same "... not touched" "$F" "$WAS"
printf '%s\nitem=a\n\0' "$HEAD" > "$F"
state "... a NUL at the end too" '1 foreign 0' '' "$R"
same "... not touched" "$F" "$WAS"

many() { local i; printf '%s\n' "$HEAD"; for (( i = 0; i < $1; i++ )); do echo '#'; done; }
{ many 3997; echo item=a; } > "$F"
state "3999 lines: ok, and one more goes in" '0 none 0' 'item(a,,)' '0 none 0'
{ many 3998; echo item=a; } > "$F"
state "4000 lines: read, a change that makes it 4001 is not written" '0 none 0' 'item(a,,)' '1 toolong 1/1 toolong 1'
same "... not touched" "$F" "$WAS"
{ many 3998; echo item=a; echo item=b; } > "$F"
state "4001 lines: toolong, the first 4000 are shown" '1 toolong 0' 'item(a,,)' '1 toolong 1/1 toolong 1'
same "... not touched" "$F" "$WAS"
file "$HEAD" item=ok
call Load; a=$REPLY; fresh "$F"; m.Load; many 4000 > "$F"; cp -- "$F" "$WAS"; m.Insert 0 line; call Save force
is "a good list over a file that is too long now: toolong" '1 toolong 1'
same "... not touched" "$F" "$WAS"
{ many 4000; echo item=x; } > "$F"; fresh "$F"; m.Load; file "$HEAD" item=short; cp -- "$F" "$WAS"
m.Insert 0 line; call Save; a=$REPLY; call Save force; REPLY=$a/$REPLY
is "a part of a long list over a good file: changed, with force toolong" '1 changed 1/1 toolong 1'
same "... not touched" "$F" "$WAS"
call Load; a=$REPLY; rows; a+=/$REPLY; m.Insert 0 line; call Save; REPLY=$a/$REPLY
is "... Load takes the good one, and all is well again" '0 none 0/item(short,,)/0 none 0'
{ many 4000; echo item=x; } > "$F"; fresh "$F"; m.Load; rm -f -- "$F"; m.Insert 0 line; m.Remove 0; call Save; a=$REPLY; call Save force; REPLY=$a/$REPLY
is "... the long file is gone: missing, with force the part is written" '1 missing 1/0 none 0'
printf -v x '%*s' 16378 ''; x=${x// /x}
file "$HEAD" "value=$x" item=a "value=$x"
state "lines of 16384 bytes: ok" '0 none 0' "item(a,,$x)" '0 none 0'
file "$HEAD" item=a "value=x$x"
state "a line of 16385 bytes: toolong" '1 toolong 0' 'item(a,,)' '1 toolong 1/1 toolong 1'
same "... not touched" "$F" "$WAS"
fresh "$F"; m.Load; file "$HEAD" item=other; cp -- "$F" "$WAS"; m.Insert 0 line; call Save; a=$REPLY; call Save force; REPLY=$a/$REPLY
is "... what was read of it, one record, never goes over a good list" '1 changed 1/1 toolong 1'
same "... not touched" "$F" "$WAS"
y=${x//xx/$'\xd0\xb6'}
file "$HEAD" item=a "value=x$y"
state "... bytes, not characters" '1 toolong 0' 'item(a,,)' '1 toolong 1/1 toolong 1'
file "$HEAD" item=a "value=${x:0:8000}${x//x/$'\t'}"
fresh "$F"; m.Load; a=$?; file "$HEAD" item=a "value=${x//x/$'\t'}"; cp -- "$F" "$WAS"
state "TABs that would be too long as %09: read, not written" '0 none 0' "item(a,,${x//x/$'\t'})" '1 toolong 1/1 toolong 1'
same "... not touched" "$F" "$WAS"

rm -f -- "$F"; mkdir -- "$F"
state "a folder: notfile" '1 notfile 0' '' '1 notfile 1/1 notfile 1'
left "$F"; is "... nothing in it" ''
rmdir -- "$F"
if mkfifo -- "$F" 2>/dev/null && [[ -p $F ]]; then
    state "a FIFO: notfile, never opened" '1 notfile 0' '' '1 notfile 1/1 notfile 1'
else skip 'no FIFO' 'a FIFO'; fi
rm -f -- "$F"
F=/dev/null state "/dev/null: notfile" '1 notfile 0' '' '1 notfile 1/1 notfile 1'
F=$TMP/none/ state "a name that ends in /: notfile" '1 notfile 0' '' '1 notfile 1/1 notfile 1'
file "$HEAD" item=secret
cp -- "$F" "$WAS"
if chmod 000 -- "$F" 2>/dev/null && [[ ! -r $F ]]; then
    fresh "$F"; call Load; a=$REPLY; rows; a+=/$REPLY; m.Insert 0 item new; call Save; a+=/$REPLY; call Save force
    REPLY=$a/$REPLY; is "no permission: unreadable, never an empty list that may be written" '1 unreadable 0//1 unreadable 1/1 unreadable 1'
    chmod 600 -- "$F"
    same "... not touched" "$F" "$WAS"
    call Save; is "... readable again: changed, nobody has seen that list" '1 changed 1'
    same "... not touched" "$F" "$WAS"
else skip 'no file is unreadable here' 'no permission'; fi
chmod 600 -- "$F"
mkdir -p -- "$TMP/shut"; cp -- "$F" "$TMP/shut/f"
# (Windows lets a program through a closed folder to a file it names: Cygwin says
# no to -x and reads the file all the same, so `ok` is the truth there)
if chmod 000 -- "$TMP/shut" 2>/dev/null && [[ ! -e $TMP/shut/f ]]; then
    fresh "$TMP/shut/f"; call Load; a=$REPLY; m.Insert 0 item new; call Save; REPLY=$a/$REPLY
    chmod 700 -- "$TMP/shut"
    is "in a folder that may not be looked into: unreadable, not missing" '1 unreadable 0/1 unreadable 1'
    same "... not touched" "$TMP/shut/f" "$WAS"
else chmod 700 -- "$TMP/shut"; skip 'the file in a closed folder is seen here' 'a folder without x'; fi

kt_test_section "003: a read that fails, with nothing loaded before and with a good list"
printf '%s\n' "$HEAD" 'columns=2' '# c' 'item=old' 'sub=S' 'end=' '# tail' > "$TMP/good"
printf '%s\n' "$HEAD" 'columns=2' '# c' 'item=old' 'sub=S' 'item=new' 'value=/n' 'end=' 'item=two' 'value=/2' '# tail' > "$TMP/both"
# away KIND: something else in the place of F; back: the good file again
away() {
    rm -rf -- "$F"
    case $1 in
        foreign) file 'not a list' ;;
        notfile) mkdir -- "$F" ;;
        unreadable) file "$HEAD"; chmod 000 -- "$F"; [[ ! -r $F ]] ;;
    esac
}
back() { chmod 600 -- "$F" 2>/dev/null; rm -rf -- "$F"; cp -- "$TMP/good" "$F"; }
OLD='item(old,,) sub(S,,) end'
for k in missing foreign notfile unreadable; do
    if ! away "$k"; then back; skip 'every file is readable here' "$k"; continue; fi
    fresh "$F"; call Load; a=$REPLY; rows; a+=/$REPLY; back; m.Insert 0 item new; call Save; REPLY=$a/$REPLY
    is "$k at the first Load: empty; the list that is there later was not seen: changed" "1 $k 0//1 changed 1"
    same "... not touched" "$F" "$TMP/good"
    call Load; a=$REPLY; rows; REPLY=$a/$REPLY
    is "... a Load that works takes it" "0 none 0/$OLD"
    away "$k"; call Load; a=$REPLY; rows; REPLY=$a/$REPLY
    is "$k after a good list: rc 1, the list and dirty as they were" "1 $k 0/$OLD"
    call Add /n new '' 1; a=$REPLY; call Add /2 two; a+=/$REPLY; call Load; a+=/$REPLY; rows; REPLY=$a/$REPLY
    is "... two Adds, one into a sub: old and new are in memory, Load again leaves them" "1 $k 1/1 $k 1/1 $k 1/item(old,,) sub(S,,) item(new,,/n) end item(two,,/2)"
    back; call Save
    is "... the file is back: Save writes both" '0 none 0'
    same "... the kept lines too" "$F" "$TMP/both"
    m.Insert 0 line; m.Save; away "$k"; m.Load; back; call Save; a=$REPLY; m.Insert 0 line; call Save; REPLY=$a/$REPLY
    is "... back, but another list than the one last written: changed" '1 changed 0/1 changed 1'
done
fresh "$F"; away missing; m.Add /x first; away missing; call Load; a=$REPLY; rows; REPLY=$a/$REPLY
is "missing after this session made the file: the list stays" '1 missing 0/item(first,,/x)'
call Save; a=$REPLY; call Save force; REPLY=$a/$REPLY
is "... written again only with force" '1 missing 0/0 none 0'
printf '%s\nitem=first\nvalue=/x\n' "$HEAD" > "$TMP/want"
same "... the file" "$F" "$TMP/want"

kt_test_section "003: a read that breaks off"
# Another program has locked a part of the file, or the disk is bad: mapfile
# gives what it got and says rc 0, `read` says rc 1 and leaves its variable
# alone. Played here; the arguments: what mapfile got.
broken() {
    GOT=("$@")
    mapfile() { __fvb_r=("${GOT[@]}"); }
    read() { return 1; }
}
whole() { unset -f mapfile read; }
for k in nothing half; do
    if [[ $k == half ]]; then set -- "$HEAD" item=old; else set --; fi
    back; fresh "$F"; broken "$@"; call Load; whole; a=$REPLY; rows; a+=/$REPLY; m.Insert 0 item new; call Save; REPLY=$a/$REPLY
    is "$k was read at the first Load: unreadable, and no list that Save would write" '1 unreadable 0//1 changed 1'
    fresh "$F"; m.Load; broken "$@"; call Load; whole; a=$REPLY; rows; REPLY=$a/$REPLY
    is "$k was read after a good list: unreadable, the list stays" "1 unreadable 0/$OLD"
    m.Insert 0 line; broken "$@"; call Save; a=$REPLY; call Save force; whole; REPLY=$a/$REPLY
    is "... Save, also with force: unreadable" '1 unreadable 1/1 unreadable 1'
    same "... not touched" "$F" "$TMP/good"
    call Save; is "... then a read that works: written" '0 none 0'
done
if [[ $OSTYPE == linux* && -r /proc/self/mem ]] && ! head -c 1 /proc/self/mem >/dev/null 2>&1; then
    l=mark
    { IFS= read -r -d '' l < /proc/self/mem; } 2>/dev/null; REPLY="$? $l"
    is "a real read error: read says rc 1 and leaves the variable alone" '1 mark'
else skip 'no file that can be opened and not read' 'a real read error'; fi
back; fresh "$F"; m.Load; : > "$F"; call Load; a=$REPLY; rows; REPLY=$a/$REPLY
is "an empty file where a list was: missing, the list stays" "1 missing 0/$OLD"
m.Insert 3 item new; call Save; a=$REPLY; [[ ! -s $F ]] || a+=written; call Save force; REPLY=$a/$REPLY
is "... written again only with force" '1 missing 1/0 none 0'
printf '%s\n' "$HEAD" 'columns=2' '# c' 'item=old' 'sub=S' 'end=' 'item=new' '# tail' > "$TMP/want"
same "... all of it" "$F" "$TMP/want"

kt_test_section "003: known lines"
printf '%s\r\n' "$HEAD" $'item=a\rb\r\r' $'value=/a\r' $'# c\r\r' $'\r' > "$F"
fresh "$F"; m.Load; m.Insert 0 line; m.Save
printf '%s\n' "$HEAD" line= 'item=a%0Db' value=/a '# c' '' > "$TMP/want"
same "more than one CR at the end of a line: all gone; one inside stays" "$F" "$TMP/want"
file "$HEAD" item=kbool letter=k value=/c/kbool sub=Projects letter=p item= value=/x end= line= item=Temp
fresh "$F"; m.Load; rows
is "items, subs, ends, lines; a title, a letter, a value may be missing" 'item(kbool,k,/c/kbool) sub(Projects,p,) item(,,/x) end line item(Temp,,)'
file "$HEAD" 'item=a=b ' 'value= =%25%2509%09%0A%0D%23%41%zz%' 'item=%23t' 'letter=%25' 'item=%23' 'letter=%23' 'value=#raw'
fresh "$F"; m.Load; m.List arr
v=$' =%%09\t\n\r#%41%zz%'
kt_test_start "the escapes; a % that is none stays"
if [ "${arr[1]}" = 'a=b ' ] && [ "${arr[3]}" = "$v" ] && [ "${arr[5]}${arr[6]}" = '#t%' ] && [ "${arr[9]}${arr[10]}${arr[11]}" = '###raw' ]; then kt_test_pass ok; else kt_test_fail "$(printf '%q ' "${arr[@]}")"; fi
file "$HEAD" 'item=a' 'letter=xy' 'value=v' 'item=b' 'letter=~' 'item=c' 'letter='
fresh "$F"; m.Load; rows
is "a letter= that is not allowed counts as none" 'item(a,,v) item(b,,) item(c,,)'
file "$HEAD" end= item=a sub=S item=b sub=T 'end=' end= end= item=c sub=U sub=V item=d
fresh "$F"; call Load; a=$REPLY; rows; REPLY="$a|$REPLY"
is "an end without a sub is dropped, a missing one added at the end" '0 none 0|item(a,,) sub(S,,) item(b,,) sub(T,,) end end item(c,,) sub(U,,) sub(V,,) item(d,,) end end'
file "$HEAD" sub=1 sub=2 sub=3 sub=4 sub=5 sub=6 sub=7 sub=8 sub=9 item=deep
fresh "$F"; m.Load; rows
kt_test_start "nine levels in a file edited by hand: all kept"
if [[ $REPLY == *'sub(9,,) item(deep,,) end end end end end end end end end' ]]; then kt_test_pass ok; else kt_test_fail "$REPLY"; fi
{ printf '%s\n' "$HEAD"; for (( i = 0; i < 600; i++ )); do echo "item=$i"; done; } > "$F"
fresh "$F"; call Load; a=$REPLY; call Insert 0 line; a+=/$REPLY; m.Remove 5; call Save; REPLY=$a/$REPLY/$(grep -c item= "$F")
is "600 records by hand: read and written, none added" '0 none 0/1 full 0/0 none 0/599'

kt_test_section "003: any bytes, there and back"
fresh "$F"; rm -f -- "$F"
vals=($'a\tb' '%09' '%0A' '#x' ' both ends ' $'two\nlines\n' $'\xff\xfe\xc3' '$(: > "$TMP/evil")`: > "$TMP/evil"`' 'a;b|c&d' '~/x' '~' "'\"\\" '*' '%' '%25' '# kbool bookmarks 1' 'item=x' '&' '\n' $'\x01\x7f\x1b[0m' '%2509' 'end=' $'\xef\xbb\xbf' $'\xc3' '-n' $'x\xc3')
# (a CR written inside a compound is lost by bash 5.3 of Git-bash)
vals[${#vals[@]}]=$'a\r'
vals[${#vals[@]}]=$'\r'
for i in "${!vals[@]}"; do m.Insert "$i" item "${vals[i]}" '' "${vals[i]}"; done
m.Insert 0 sub $'a\tsub\n#' '%'
m.Save; a=$?
cp -- "$F" "$WAS"
fresh "$F"; m.Load; a+=$?; m.List arr; bad=''
for i in "${!vals[@]}"; do
    [ "${arr[i * 4 + 9]}" = "${vals[i]}" ] && [ "${arr[i * 4 + 11]}" = "${vals[i]}" ] || bad+=" $i"
done
REPLY="$a$bad $(printf %q "${arr[1]}${arr[2]}") $(LC_ALL=C grep -c '' "$F")"
is "titles and values of ${#vals[@]} kinds: read back the same" "00 $(printf %q $'a\tsub\n#%') $(( ${#vals[@]} * 2 + 4 ))"
m.Insert 0 line; m.Remove 0; m.Save
same "... and written again: the same bytes" "$F" "$WAS"
kt_test_start "... nothing was run"
if [[ ! -e $TMP/evil && ! -e evil ]]; then kt_test_pass ok; else kt_test_fail evil; fi

kt_test_section "003: lines the class does not know"
printf '%s\r\n' "$HEAD" 'columns=2' '# mine' '' 'item=a' 'letter=a' 'icon=star' 'value=/a' 'letter=z' '  ' 'no equals' ' item=blank' '#item=c' '=x' \
    $'lone\rcr=\xff%zz\t' 'sub=S' 'value=/s' 'color=1' '# in S' 'line=' 'note=l' '# before end' 'end=S' 'x=y' 'item=b' '# split' 'value=/b' 'foo=1' '# tail' 'last=1' > "$F"
cp -- "$F" "$WAS"
fresh "$F"; call Load; a=$REPLY; rows; REPLY="$a|$REPLY"
is "read among them" '0 none 0|item(a,a,/a) sub(S,,) line end item(b,,/b)'
printf '%s\n' "$HEAD" 'columns=2' '# mine' '' 'item=a' 'letter=a' 'value=/a' 'icon=star' 'letter=z' '  ' 'no equals' ' item=blank' '#item=c' '=x' \
    $'lone\rcr=\xff%zz\t' 'sub=S' 'value=/s' 'color=1' '# in S' 'line=' 'note=l' '# before end' 'end=S' 'x=y' 'item=b' 'value=/b' 'foo=1' '# split' '# tail' 'last=1' > "$TMP/want"
m.Save
same "written: every line kept, a KEY= line after its record's own ones, the CRs at the ends gone" "$F" "$TMP/want"
m.Insert 0 line; m.Remove 0; m.Save; fresh "$F"; m.Load; m.Move 1 1; m.Move 2 -1; m.Save force
same "a third and a fourth write: the same bytes" "$F" "$TMP/want"
m.Remove 1; m.Save
printf '%s\n' "$HEAD" 'columns=2' '# mine' '' 'item=a' 'letter=a' 'value=/a' 'icon=star' 'letter=z' 'item=b' 'value=/b' 'foo=1' '# split' '# tail' 'last=1' > "$TMP/want"
same "a record goes with the lines that belong to it, the others stay" "$F" "$TMP/want"
m.Change 0 a '' ''; m.Save
printf '%s\n' "$HEAD" 'columns=2' '# mine' '' 'item=a' 'letter=' 'icon=star' 'letter=z' 'item=b' 'value=/b' 'foo=1' '# split' '# tail' 'last=1' > "$TMP/want"
same "a letter taken away is written empty where a kept second letter= follows" "$F" "$TMP/want"
fresh "$F"; m.Load; rows
is "... and stays away" 'item(a,,) item(b,,/b)'
file "$HEAD" 'value=/stray' 'letter=s' 'columns=2' '# of a' 'late=1' 'item=a' '# of b' 'item=b'
cp -- "$F" "$WAS"
fresh "$F"; m.Load; m.Insert 0 item first; m.Move 1 -1; m.Save; fresh "$F"; m.Load; rows; a=$REPLY; m.Move 1 -1; m.Remove 0; m.Save
REPLY=$a
is "KEY= lines right after the head are nobody's letter or value, whatever record comes first" 'item(a,,) item(first,,) item(b,,)'
same "... they stay there when records are put in, moved and removed" "$F" "$WAS"
file "$HEAD" 'value=/stray' 'letter=s' 'columns=2' '# of b' 'item=b' '# of a' 'late=1' 'item=a'
cp -- "$F" "$TMP/one"; cp -- "$WAS" "$F"; fresh "$F"; m.Load; m.Move 0 1; m.Save
same "... a comment goes with its record" "$F" "$TMP/one"
m.Remove 0; m.Remove 0; m.Save; file2=$TMP/two; printf '%s\n' "$HEAD" 'value=/stray' 'letter=s' 'columns=2' > "$file2"
same "... with every record gone the head keeps them" "$F" "$file2"
file "$HEAD" sub=S '# c' 'k=v'
fresh "$F"; m.Load; m.Save; file "$HEAD" sub=S '# c' 'k=v' 'end='; cp -- "$F" "$WAS"; fresh "$F"; m.Load; m.Save force
same "a missing end is written after everything" "$F" "$WAS"

kt_test_section "003: lists made at random"
# 40 files of random lines: Load, Save, Load: the same records; a second
# write: the same bytes; no kept line lost
RANDOM=4711
pool=(item=A item=B 'item=%23' sub=S sub=T end= end= line= letter=k letter=zz letter= value=/v value= value=/w '# c' '' foo=1 bar=2 junk ' x=1' end=E line=L '=')
bad=''
for (( k = 0; k < 40; k++ )); do
    ls=("$HEAD") want=''
    for (( i = RANDOM % 25; i > 0; i-- )); do ls+=("${pool[RANDOM % ${#pool[@]}]}"); done
    file "${ls[@]}"; cp -- "$F" "$WAS"
    fresh "$F"; m.Load; rows; a=$REPLY
    m.Save force; cp -- "$F" "$TMP/one"
    fresh "$F"; m.Load; rows
    if [ "$REPLY" != "$a" ]; then bad+=" $k:rows"; fi
    if (( ${#m_bk_k[@]} > 1 )); then
        # there and back: a step of a record that can make one
        i=$(( RANDOM % (${#m_bk_k[@]} - 1) ))
        if m.Move "$i" 1 2>/dev/null; then
            rows; a=$REPLY; m.Save; TBookmarks.new n "$F"; n.Load; rows n
            if [ "$REPLY" != "$a" ]; then bad+=" $k:moved[$i]"; fi
            n.delete
            m.Move "$(( i + 1 ))" -1; m.Save
        fi
    fi
    if ! cmp -s -- "$F" "$TMP/one"; then bad+=" $k:bytes"; fi
    for l in '# c' foo=1 bar=2 junk ' x=1' '=' 'end=E' 'letter=zz'; do
        a=$(grep -cxF -- "$l" "$WAS") b=$(grep -cxF -- "$l" "$F")
        if [[ $l == end=E ]]; then (( b <= a )) || bad+=" $k:$l"; elif [[ $a != "$b" ]]; then bad+=" $k:$l:$a:$b"; fi
    done
    if [[ -n $bad ]]; then cp -- "$WAS" "$TMP/bad.$k"; bad+=" $(tr '\n' '|' < "$WAS")"; break; fi
done
REPLY=$bad
is "40 files: the same records and bytes again, no line lost" ''

kt_test_log "003_File.sh completed"
