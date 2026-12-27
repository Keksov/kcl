#!/usr/bin/env bash
# 006_Menu.sh - Execute (plan §5): what the menu shows, how an item is chosen, the
# levels and every way to close them, letters, the two fixed items, the program's
# own code that runs meanwhile, the states of the file, malformed calls. After
# each run (run_menu) the screen is a full repaint's, the event source the old
# one, and no instance or name is left. Pages: 007; the caller's shell: 008.

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fvb_menulib.sh"
fvbm_init "$(basename "$0" .sh)" "$@"
fvbm_app

kt_test_section "006: what is shown, and choosing"
LIST=(line= 'item=PROGRA~1' letter=p value=/x 'item=No value' letter=n sub=Projects letter=s
    item=Inner letter=i 'value= v  w ' line= sub=Deep letter=d item=Bottom letter=b value=/bottom end= item=Inner2 'value=$(echo x)' end=
    line= line= item= value=/no/title line= 'sub=' end= item=Temp letter=t 'value=~/%25' line=)
file "${LIST[@]}"
ALL='p  PROGRA~1;s  Projects   >;-;/no/title;-;(no name)   >;t  Temp;-;Add this Place...   Ins;Edit the list...   F4;'
AT=(10 2 /new Place)
m.noun = 'Place'
run_menu 'run cap' 'key kbEsc'; ck "Esc: nothing chosen" '1[]'
box 0; ck "no separator at an end or beside another, no item without a value, the letters' column, the fixed items below a line" "$ALL"
REPLY=${HL[0]}; ck "the first bookmark is highlighted, its ~ is there" 'p  PROGRA~1'
REPLY="${CAP[0]}"; REPLY=$([[ $REPLY == *' ┌'* ]] && { a=${REPLY%%' ┌'*}; a=${a//[!|]/}; echo "${#a}"; }); ck "it is at the corner that was asked for (row 2)" 2
run_menu 'key kbEnter'; ck "Enter: the value" '0[/x]'
run_menu 'key kbEnd' 'key kbUp' 'key kbUp' 'key kbEnter'; ck "arrows; a value is not expanded" '0[~/%]'
t() { click 'no/title'; }
run_menu 'run t'; ck "a click" '0[/no/title]'
run_menu 'key kbDown' 'key kbRight' 'run cap' 'key kbEnter'; ck "Right opens a submenu, blanks of a value stay" '0[ v  w ]'
REPLY="${HL[0]}"; ck "... beside its item, which stays highlighted" 's  Projects   >;i  Inner'
t() { click 'Inner2'; }
run_menu 'key kbDown' 'key kbEnter' 'run t'; ck "Enter opens one too; a click in it; the value is not run" '0[$(echo x)]'
t() { click 'Projects'; }
run_menu 'run t' 'run cap' 'key kbChar b' 'key kbChar i'; ck "a click opens one" '0[ v  w ]'
REPLY="${HL[0]}"; ck "... with its item highlighted" 's  Projects   >;i  Inner'
run_menu 'key kbChar s' 'run cap' 'key kbChar D' 'run cap' 'key kbChar b'; ck "letters through two submenus, folded" '0[/bottom]'
REPLY="${HL[*]}"; ck "... each with its item highlighted" 's  Projects   >;i  Inner s  Projects   >;d  Deep   >;b  Bottom'
run_menu 'key kbChar s' 'key kbChar t' 'key kbChar q' 'key kbChar ' 'key kbEsc' 'key kbChar t'; ck "a letter counts on its own level only, others do nothing" '0[~/%]'
run_menu 'key kbRight' 'key kbEnd' 'key kbRight' 'key kbUp' 'key kbUp' 'key kbEnter'; ck "Right on a bookmark or a fixed item does nothing" '0[~/%]'
run_menu 'key kbChar n' 'key kbEnter'; ck "the letter of an item without a value does nothing" '0[/x]'
run_menu 'key kbEnd' 'key kbUp' 'key kbUp' 'key kbUp' 'key kbRight' 'run cap' 'key kbEnter' 'run cap' 'key kbEsc'
ck "an empty submenu: one line that says so, Enter closes it" '1[]'
REPLY="${HL[*]}"; ck "... and is back on its item" '(no name)   >;(empty) (no name)   >'

kt_test_section "006: closing"
# (the source of a second level: Projects; then a third)
two=('key kbChar s' 'run cap') three=('key kbChar s' 'key kbChar d' 'run cap')
for k in kbEsc kbLeft kbCtrlC kbCtrlS; do
    run_menu "${three[@]}" "key $k" 'run cap' "key $k" 'run cap' 'key kbEnter' 'run cap' "key $k" "key $k" 'key kbEnter'
    REPLY+=" ${HL[1]}/${HL[2]}/${HL[3]} $(( ${#FVA_Q[@]} ))"
    ck "$k closes one level: three, two, one; then the menu" '1[] s  Projects   >;d  Deep   >/s  Projects   >/s  Projects   >;i  Inner 1'
done
run_menu "${three[@]}" 'key kbF10' 'key kbEnter'; REPLY+=${#FVA_Q[@]}; ck "F10 closes all" '1[]1'
run_menu 'key kbF10' 'key kbEnter'; REPLY+=${#FVA_Q[@]}; ck "... also from the first level" '1[]1'
run_menu "${three[@]}" 'down 0 0' 'key kbEnter'; REPLY+=${#FVA_Q[@]}; ck "a click outside all levels closes all" '1[]1'
run_menu 'down 79 22' 'key kbEnter'; REPLY+=${#FVA_Q[@]}; ck "... also from the first level" '1[]1'
run_menu "${three[@]}" 'fail 1' 'key kbEnter'; REPLY+=${#FVA_Q[@]}; ck "the end of input closes all" '1[]1'
run_menu "${three[@]}"; ck "... by an empty queue" '1[]'
VERBOSE_KKLASS=quiet run_menu "${three[@]}" 'fail 7' 'key kbEnter'; REPLY+=${#FVA_Q[@]}; ck "an error of the event source, too" '1[]1'
run_menu "${three[@]}" 'cmd cmFoo 5' 'key kbEnter'
REPLY+="${#FVA_Q[@]} $(( ${#__FV_DR_PEND[@]} > 0 ))"; fv.drivers.getEvent 0; REPLY+=" $FV_EV_WHAT $FV_EV_COMMAND $FV_EV_INFO"
ck "a command of the program closes all, and is still there for it" '1[]1 1 evCommand cmFoo 5'
run_menu 'cmd cmMenu' 'nothing' 'bc cmX' 'moveup 5 5' 'wheel 12 4' 'key kbF7' 'key kbAltF3' 'key kbTab' 'key kbDel' 'key kbEnter'; ck "events the menu has no use for change nothing" '0[/x]'
fv.drivers.clearEvent
FV_EV_WHAT=evKeyDown FV_EV_KEY=kbCtrlD FV_EV_CHAR=q FV_EV_BASE=w FV_EV_INFO=zz
run_menu "${two[@]}" 'key kbF10'
REPLY+=" $FV_EV_WHAT $FV_EV_KEY $FV_EV_CHAR $FV_EV_BASE $FV_EV_INFO"; ck "the caller's event is as it was" '1[] evKeyDown kbCtrlD q w zz'
t() { click '/no/title'; }
run_menu "${three[@]}" 'run t'; ck "a click on an item of a level below: that one is chosen" '0[/no/title]'
t() { click '/no/title'; FVA_Q=("${FVA_Q[0]}" "${FVA_Q[@]:2}"); }
run_menu "${three[@]}" 'run t' 'run cap' 'key kbF10'; REPLY+=" ${HL[1]}"; ck "... pressed there and not let go: highlighted" '1[] /no/title'
# (a place in the popup that is open)
at() { local -n d=${__fvb_ln[__fvb_n]}_data; FVA_Q=("$1 $(( d[OriginX] + $2 )) $(( d[OriginY] + $3 ))" "${FVA_Q[@]}"); }
t() { at up 1 0; at down 1 0; }
run_menu "${two[@]}" 'run t' 'run cap' 'run t' 'key kbEnter'; REPLY+="${#FVA_Q[@]} ${HL[1]}"; ck "a click on the frame closes one level" '1[]1 s  Projects   >'
t() { at up 5 2; at down 5 2; }
run_menu "${two[@]}" 'run t' 'run cap' 'key kbF10'; REPLY+=" ${HL[1]}"; ck "... on a separator too" '1[] s  Projects   >'
t() { at up 5 4; at move 5 4; at move 5 3; at down 5 1; }
run_menu "${two[@]}" 'run t'; ck "pressed on one item, let go on another: that one" '0[$(echo x)]'
t() { click Projects; }
run_menu "${three[@]}" 'run t' 'run cap' 'key kbF10'; REPLY+=" ${HL[1]}"; ck "... on its submenu: opened anew" '1[] s  Projects   >;i  Inner'
t() { click 'Edit the'; }
run_menu "${two[@]}" 'run t'; ck "... on a fixed item" '1[]'
run_menu "${three[@]}" 'resize 100 30' 'key kbEnter'; REPLY+="${#FVA_Q[@]} $FV_SCREEN_W"; ck "a resize closes all" '1[]1 100'
run_menu 'resize 60 20' 'key kbEnter'; REPLY+="${#FVA_Q[@]} $FV_SCREEN_W"; ck "... also from the first level" '1[]1 60'
run_menu 'key kbEnter'; ck "... and the next menu works" '0[/x]'
fvbm_app 40 12
run_menu "${three[@]}" 'run cap' 'key kbF10'; REPLY+=" ${HL[1]##*;}"; ck "three levels on 40x12" '1[] b  Bottom'
file 'sub=Projects and other things' item=Inner value=/i1 item=Second value=/i2 end= item=Temp value=/t
AT=(0 0 /new Place)
t() { click Inner; }
run_menu 'key kbEnter' 'run t'; ck "a click on a submenu where it lies over the level below" '0[/i1]'
for k in '' t; do
    t() { dclick 'things' $k; }; u() { click Second; }
    run_menu 'run t' 'run cap' 'key kbF10'; REPLY+=" ${HL[0]}"; ck "a double${k:+ and triple} click on a submenu opens it, and chooses nothing in it" '1[] Projects and other;Inner'
    run_menu 'run t' 'run u' 'key kbF10'; ck "... a click after that counts" '0[/i2]'
done
t() { local x; dclick 'things'; x=${FVA_Q[3]#up }; FVA_Q=("${FVA_Q[@]:0:3}" "move ${x% *} 3" "up ${x% *} 3" "${FVA_Q[@]:4}"); }
run_menu 'run t' 'run cap' 'key kbF10'; REPLY+=" ${HL[0]}"; ck "... the second press dragged to an item and let go there: nothing" '1[] Projects and other;Inner'
t() { dclick Temp; }
run_menu 'run t'; REPLY+=" ${#FVA_Q[@]}"; ck "a double click on a bookmark: chosen, the second press is the program's (README)" '0[/t] 2'
run_menu 'key kbCtrlD' 'key kbCtrlD' 'run cap' 'key kbF10'; REPLY+=" ${HL[0]}"; ck "Ctrl+D held down opens no submenu" '1[] Projects and other things   >'
fvbm_app

kt_test_section "006: letters"
file item=A letter=a value=/a item=A2 letter=a value=/a2 item=K letter=K value=/k item=El $'letter=\xd0\xbb' value=/el item=Zhe $'letter=\xd0\x96' value=/zh \
    item=Kan $'letter=\xe4\xb8\xad' value=/kan item=Comb $'letter=\xcc\x81' value=/comb item=Que 'letter=*' value=/star item=Q 'letter=[' value=/br item=O letter=j value=/j sub=S letter=j item=x letter=x value=/x end=
AT=(1 1 /new Place)
run_menu 'run cap' 'key kbChar a'; ck "a letter twice: the first one counts" '0[/a]'
box 0; ck "the titles stand in one column, a letter without a cell is a ?" $'a  A;a  A2;K  K;\xd0\xbb  El;\xd0\x96  Zhe;\xe4\xb8\xad Kan;?  Comb;*  Que;[  Q;j  O;j  S   >;-;Add this place...   Ins;Edit the list...   F4;'
run_menu 'key kbChar j'; ck "... also when the second one is a submenu" '0[/j]'
run_menu 'key kbChar k'; ck "folded" '0[/k]'
run_menu $'key kbChar \xd0\xb6'; ck "folded, Cyrillic" '0[/zh]'
run_menu $'key kbChar \xe4\xb8\xad'; ck "a wide one" '0[/kan]'
run_menu 'key kbChar *'; ck "a * is itself" '0[/star]'
run_menu 'key kbChar [' ; ck "a [ too" '0[/br]'
run_menu 'key kbChar ?' 'key kbEsc'; ck "the ? on the screen is no letter" '1[]'
run_menu $'key kbChar \xd0\xbb'; ck "typed in another layout: the character itself comes first" '0[/el]'
run_menu $'key kbChar \xd1\x84'; ck "... then the key's place (Russian on the A key)" '0[/a]'
run_menu $'key kbChar \xcf\x89 k'; ck "... or the base the terminal tells" '0[/k]'
run_menu 'key kbAltK k'; ck "Alt+letter, as in all fv menus" '0[/k]'
run_menu 'key kbAltQ q' 'key kbEsc'; ck "another Alt+letter does nothing" '1[]'

kt_test_section "006: Add and Edit"
eval "orig_add() $(declare -f fv.bookmarks._boxAdd | tail -n +2)"; eval "orig_edit() $(declare -f fv.bookmarks._boxEdit | tail -n +2)"
BOX=''
fv.bookmarks._boxAdd() { BOX+="add($#:$1:$2)$__FV_VW_GETEVENT$(names | grep fvbk)"; }
fv.bookmarks._boxEdit() { BOX+="edit($#)$__FV_VW_GETEVENT$(names | grep fvbk)"; }
file "${LIST[@]}"
m.noun = $'~q~ \t\xe4\xb8\xad'
AT=(5 3 ' v ~' 't i')
bx() { BOX=''; run_menu "$@"; REPLY+=$BOX; }
A='1[]add(2: v ~:t i)fv.app._getEvent' E='1[]edit(0)fv.app._getEvent'
bx 'run cap' 'key kbIns'; ck "Ins: the box is called with VALUE and TITLE, the menu closed, the old event source in place" "$A"
box 0; ck "the noun is shown whole and safe" $'p  PROGRA~1;s  Projects   >;-;/no/title;-;(no name)   >;t  Temp;-;Add this ~q~ ?\xe4\xb8\xad...   Ins;Edit the list...   F4;'
bx 'key kbF4'; ck "F4" "$E"
bx "${three[@]}" 'key kbIns'; ck "Ins in a submenu" "$A"
bx "${three[@]}" 'key kbF4'; ck "F4 in a submenu" "$E"
bx 'key kbEnd' 'key kbEnter'; ck "their items, by Enter" "$E"
t() { click 'Add this'; }
bx 'run t'; ck "... by a click" "$A"
AT=(5 3)
bx 'run cap' 'key kbIns' 'key kbEnd' 'key kbEnter'; ck "without VALUE TITLE: no Add, Ins does nothing" "$E"
box 0; REPLY=${REPLY#*Temp;}; ck "... and no item" '-;Edit the list...   F4;'
AT=(5 3 '' t)
bx 'key kbIns' 'key kbF4'; ck "an empty VALUE: the same" "$E"
fv.bookmarks._boxAdd() { orig_add "$@"; }; fv.bookmarks._boxEdit() { orig_edit "$@"; }
AT=(5 3 /v t)
bx 'key kbIns' 'run cap' 'key kbEsc'; REPLY+=${#CAP[@]}; ck "the box itself, left by Esc (009): rc 1" '1[]1'
bx 'key kbF4' 'run cap' 'key kbEsc'; REPLY+=${#CAP[@]}; ck "the box of F4 itself, left by Esc (012): rc 1" '1[]1'
m.noun = place

kt_test_section "006: the program's code while the menu is open"
AT=(5 3 /v t)
SEEN='' dirty=mine reason=ours RUNS=0
look() { SEEN+="$__FV_VW_GETEVENT $dirty $reason;"; }
run_menu 'run look' 'key kbChar s' 'run look' 'key kbF10'; REPLY+=" $SEEN"
ck "it sees the old event source and its own variables" '1[] fv.app._getEvent mine ours;fv.app._getEvent mine ours;'
unset dirty reason
chg() { m.Remove 0; m.Remove 0; m.Change 0 other x /other; }
run_menu 'run chg' 'key kbDown' 'key kbDown' 'key kbEnter'; ck "it changes the list: the item on the screen is the one chosen" '0[/no/title]'
file "${LIST[@]}"
fr() { m.delete; }
run_menu 'run fr' 'key kbEnter'; ck "it frees the instance: the same" '0[/x]'
file "${LIST[@]}"
printf '%s\n' "$HEAD" item=other value=/o > "$TMP/l2"
TBookmarks.new m2 "$TMP/l2"
nest() { m2.Execute "$FV_DESKTOP" 30 5; SEEN+="$?$RESULT $__FV_VW_GETEVENT;"; }
SEEN=''; run_menu 'key kbChar s' 'run nest' 'key kbEnter' 'run nest' 'key kbLeft' 'key kbDown' 'key kbEnter' 'key kbChar b'; REPLY+=" $SEEN"
ck "it runs another menu inside: both work" '0[/bottom] 0/o fv.app._getEvent;1 fv.app._getEvent;'
nest() { m.Execute "$FV_DESKTOP" 30 5; SEEN+="$?$RESULT;"; }
SEEN=''; run_menu 'run nest' 'key kbChar t' 'key kbEnter'; REPLY+=" $SEEN"; ck "... or this one" '0[/x] 0~/%;'
m2.delete
kill_top() { local -n l=${FV_DESKTOP}_views; "${l[-1]}.delete"; }
run_menu "${two[@]}" 'run kill_top' 'key kbEnter' 'key kbEnter'; REPLY+=${#FVA_Q[@]}; ck "it frees a popup: all is closed" '1[]1'

kt_test_section "006: the file"
st() { REPLY+=" ${m_data[reason]} ${m_data[dirty]}"; }
AT=(5 3 /v t)
two='Add this place...   Ins;Edit the list...   F4;'
file item=One value=/1
run_menu 'key kbEnter'; ck "read at the first run" '0[/1]'
printf '%s\n' "$HEAD" item=Two value=/2 > "$TMP/list"
run_menu 'key kbEnter'; st; ck "read again at each run" '0[/2] none 0'
m.Change 0 Mine '' /mine; m_data[reason]=changed
run_menu 'key kbEnter'; st; ck "not while there is a change of one's own" '0[/mine] none 1'
printf 'something else\n' > "$TMP/f"
m.delete; TBookmarks.new m "$TMP/f"
run_menu 'run cap' 'key kbEsc'; st; box 0; ck "a foreign file: the menu opens, two items" "$two"
run_menu 'key kbEnter'; st; REPLY+=" $(<"$TMP/f")"; ck "... reason says why, the file is as it was" '1[] foreign 0 something else'
rm "$TMP/f"
run_menu 'run cap' 'key kbEsc'; st; ck "no file" '1[] missing 0'
m.delete; TBookmarks.new m "$TMP/list" readonly
run_menu 'key kbEnter'; ck "a list that may not be written is shown" '0[/2]'
rm "$TMP/list"
run_menu 'key kbEnter'; st; ck "the file is gone: the list in memory" '0[/2] missing 0'
mkdir "$TMP/list"
run_menu 'key kbEnter'; st; ck "... or a folder now" '0[/2] notfile 0'
rmdir "$TMP/list"
m.delete; TBookmarks.new m ''
run_menu 'run cap' 'key kbEsc'; box 0; ck "a list for this session: empty" "$two"
m.Insert 0 item S '' /s; m.noun = server
run_menu 'run cap' 'key kbEnter'; ck "... and with a bookmark" '0[/s]'
box 0; ck "the noun" 'S;-;Add this server...   Ins;Edit the list...   F4;'

kt_test_section "006: malformed calls"
file item=One value=/1
bad=''
try() {
    local r
    RESULT=old m_data[reason]=old
    fva_events 'key kbEnter'
    m.Execute "$@" 2>/dev/null; r=$?
    if [[ $r != 2 || -n $RESULT || ${#FVA_Q[@]} != 1 || ${m_data[reason]} != none ]]; then bad+=" ($*:$r:$RESULT:${#FVA_Q[@]}:${m_data[reason]})"; fi
    __FV_VW_EOF=0
}
D=$FV_DESKTOP
try; try "$D"; try "$D" 1; try "$D" 1 2 3; try "$D" 1 2 3 4 5; try '' 1 2; try nosuch 1 2; try w1l 1 2; try 'a b' 1 2; try 'x[$(echo 1 >&2)]' 1 2
for x in '' a 1.5 - --1 '1 2' 0x10 123456789 '$(ls)' 'a[1]'; do try "$D" "$x" 1; try "$D" 1 "$x"; done
REPLY="$bad$(names)"; ck "a wrong count, an owner that is no live group, X Y that are no numbers: rc 2, RESULT '', no event read" ''
kt_test_start "in a subshell: rc 2, nothing printed, drawn or read"
fvw_snap; a=$REPLY
o=$(m.Execute "$D" 1 1 2>&1); r=$?
fvw_snap
if [[ $r == 2 && -z $o && $a == "$REPLY" && ${#FVA_Q[@]} == 1 ]]; then kt_test_pass ok; else kt_test_fail "$r [$o]"; fi
AT=(-5 -3 /v t); run_menu 'run cap' 'key kbEnter'; REPLY+=" ${CAP[0]%%|*}"; REPLY=${REPLY%%─*}; ck "a corner left of and above the owner: moved in" '0[/1]  ┌'
AT=(08 09 /v t); run_menu 'key kbEnter'; ck "numbers with a zero before are decimal" '0[/1]'
AT=(500 500 /v t); run_menu 'run cap' 'key kbEnter'; ck "a corner far outside" '0[/1]'
REPLY=${HL[0]}; ck "... moved in" One

kt_test_section "006: the application goes away"
boom() { readonly BOOM=1; BOOM=2; }
s0=$__FV_VW_GETEVENT
fva_events 'key kbChar s' 'run boom' 'key kbEnter'
eval 'm.Execute "$D" 1 1' 2>/dev/null
REPLY=$([[ $__FV_VW_GETEVENT == "$s0" ]] && echo old); ck "bash itself breaks off the program's code: the old event source is in place" old
fvbm_app; D=$FV_DESKTOP
REPLY=$(names); ck "... and the popup goes with the application" ''
gone() { app.delete; }
fva_events 'key kbEnd' 'run gone' 'key kbEnter'
m.Execute "$D" 1 1; r=$?
REPLY="$r[$RESULT]$(names) $__FV_VW_GETEVENT"
ck "the program ends itself while the menu is open: rc 1, its event source stays released" '1[] fv.drivers.getEvent'

kt_test_log "006_Menu.sh completed"
