#!/usr/bin/env bash
# 009_AddBox.sh - `Add this ...` (plan §7): what the box shows on 80x24 and 40x12, the
# list of the submenus, the proposed letter, what OK refuses or asks, the line that
# says that the value is there already, bytes that an input line cannot hold, texts
# with `~`, and every way out. After each run (run_menu) the screen is a full
# repaint's, the event source the old one, and no name is left. Other sessions and
# writes that fail: 010; the caller's shell: 011.

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fvb_menulib.sh"
fvbm_init "$(basename "$0" .sh)" "$@"
fvbm_app

# add SPEC... — the menu, Ins, these events; REPLY as run_menu's, WHY = `reason dirty`,
# RL = the list then
rows() {
    local i r='' IFS=' '
    local -a a=()
    m.List a
    for (( i = 0; i < ${#a[@]}; i += 4 )); do
        case ${a[i]} in
            item) r+="${a[i + 1]},${a[i + 2]},${a[i + 3]} " ;;
            sub) r+="${a[i + 1]}{ " ;;
            end) r+='} ' ;;
            line) r+='- ' ;;
        esac
    done
    RL=${r% }
}
add() { run_menu 'key kbIns' "$@"; WHY="${m_data[reason]} ${m_data[dirty]}"; rows; }
# lt N — REPLY = the letter that box N shows
lt() { dlg "$1"; REPLY=${REPLY#*;Letter} REPLY=${REPLY%%;*} REPLY=${REPLY// }; }

kt_test_section "009: the box"
LIST=(item=Temp letter=t value=/tmp sub=Work letter=w 'item=k ~b~' letter=K value=/k sub=Deep letter=d end= end= sub=Work letter=x item=n letter=n value=/n end=)
R0='Temp,t,/tmp Work{ k ~b~,K,/k Deep{ } } Work{ n,n,/n }'
file "${LIST[@]}"
m.noun = 'pl~ace~'
AT=(10 2 /new 'Knew ~One~')
SRC=''
see() { SRC+="$__FV_VW_GETEVENT;"; cap; }
add 'run see' 'key kbEnter'; ck "Enter adds it: rc 1, RESULT ''" '1[]'
REPLY=$RL; ck "... at the end of the top level" "$R0 Knew ~One~,k,/new"
REPLY=$SRC; ck "the event source is the program's old one while the box is open" 'fv.app._getEvent;'
dlg 0; ck "the box, a ~ in the noun and the title as it is" '8,6,64x10|Add this pl~ace~|Title   Knew ~One~;Letter  k;Submenu...   (top level);The pl~ace~:;/new;OK   Cancel;'
REPLY="$WHY $(tail -n 3 "$TMP/list" | tr '\n' ' ')"; ck "it is in the file" 'none 0 item=Knew ~One~ letter=k value=/new '
file "${LIST[@]}"
add 'key kbAltS s' 'run cap' 'key kbDown' 'key kbDown' 'key kbDown' 'key kbEnter' 'run cap' 'key kbEnter'
REPLY=$RL; ck "into the second of two submenus with one title: by its place" "${R0% \}} Knew ~One~,k,/new }"
dlg 0; ck "the list of the submenus, indented" '15,7,50x8|Submenu|(top level)   ▲;Work   ▓;Deep   ▓;Work   ▼;OK   Cancel;'
a=${CAP[0]}; b=${a#*║  (top level)}; REPLY=$([[ $b != "$a" && $b == *'║    Work '*'║      Deep '*'║    Work '* ]] && echo yes); ck "... two blanks a level" yes
file "${LIST[@]}"
m.noun = 'pl~ace~'
t() { click 'Submenu...'; }
add 'run t' 'key kbDown' 'key kbDown' 'run cap' 'key kbEsc' 'run t' 'key kbDown' 'key kbDown' 'key kbEnter' 'run t' 'run cap' 'key kbEsc' 'run cap' 'key kbEnter'
REPLY=$RL; ck "by the mouse; Esc in the list leaves what was chosen" 'Temp,t,/tmp Work{ k ~b~,K,/k Deep{ Knew ~One~,k,/new } } Work{ n,n,/n }'
dlg 2; REPLY=${REPLY#*Letter  }; ck "... whose name stands beside the button" 'k;Submenu...   Deep;The pl~ace~:;/new;OK   Cancel;'
file "${LIST[@]}"
m.noun = 'pl~ace~'
t2() { dclick 'Deep'; }
add 'run t' 'run t2' 'key kbEnter'; REPLY=$RL; ck "a double click in the list chooses" 'Temp,t,/tmp Work{ k ~b~,K,/k Deep{ Knew ~One~,k,/new } } Work{ n,n,/n }'
file "${LIST[@]}"
add 'key kbAltS s' 'key kbDown' 'key kbDown' 'key kbEnter' 'key kbAltS s' 'key kbEnter' 'key kbEnter'; REPLY=$RL; ck "the list opens at what was chosen" 'Temp,t,/tmp Work{ k ~b~,K,/k Deep{ Knew ~One~,k,/new } } Work{ n,n,/n }'
file "${LIST[@]}"
t2() { click 'Deep'; }; t3() { click 'O''K'; }
add 'run t' 'run t2' 'run t3' 'run t3'; REPLY+=$RL; ck "a click, and OK by the mouse" '1[]Temp,t,/tmp Work{ k ~b~,K,/k Deep{ Knew ~One~,k,/new } } Work{ n,n,/n }'
file "${LIST[@]}"
add 'key kbAltT t' 'text A' 'key kbAltL l' 'text z' 'key kbTab' 'key kbTab' 'text /q' 'run cap' 'key kbTab' 'key kbEnter'
REPLY=$RL; ck "Alt+letter and Tab lead to the fields: title, letter, value" "$R0 A,z,/q"
AT=(1 1 /v '')
file "${LIST[@]}"
add 'run cap' 'key kbEnter'; REPLY=$RL; ck "no title: added without one, no letter" "$R0 ,,/v"

kt_test_section "009: the proposed letter"
prop() { file "${@:2}"; AT=(1 1 /new "$1"); add 'run cap' 'key kbEsc'; lt 0; }
prop Temp item=a letter=T value=/a; ck "the first one of the title that is free, small or capital" e
prop 'Tt- 5' item=a letter=t value=/a; ck "a digit too" 5
prop 'tT~ .' item=a letter=t value=/a; ck "none free: none" ''
prop temp item=a letter=t; ck "the letter of an item without a value counts" e
prop temp sub=a letter=t item=b letter=e end= item=c letter=M value=/c; ck "a submenu's own letter does, not those in it" e
prop $'\xd0\x96\xd0\xb7' $'item=a' $'letter=\xd0\xb6' value=/a; ck "letters that are not ASCII, small and capital" $'\xd0\xb7'
prop $'\xd0\x96\xd0\xb7' $'item=a' value=/a; ck "... the small one is proposed" $'\xd0\xb6'
prop $'\xff\xe4\xb8\n7' item=a value=/a; ck "bytes that are no characters are passed over" 7
L2=(item=T letter=t value=/t sub=S letter=s item=E letter=e value=/e end=)
prop te item=a letter=x value=/a sub=A letter=a end= sub=B letter=t item=c letter=e value=/c end=
add 'key kbAltS s' 'key kbDown' 'key kbEnter' 'run cap' 'key kbEsc'; lt 0; ck "what comes after a submenu is not in it" t
AT=(1 1 /new Test)
file "${L2[@]}"
add 'run cap' 'key kbAltS s' 'key kbDown' 'key kbEnter' 'run cap' 'key kbAltS s' 'key kbHome' 'key kbEnter' 'run cap' 'key kbAltT t' 'text xet' 'key kbAltS s' 'key kbDown' 'key kbEnter' 'run cap' 'key kbEsc'
r=''; for i in 0 1 2 3; do lt "$i"; r+=$REPLY; done; REPLY=$r; ck "again for the level when a submenu is chosen, from the title as it is then" etex
add 'key kbAltL l' 'text q' 'key kbAltS s' 'key kbDown' 'key kbEnter' 'run cap' 'key kbEsc'; lt 0; ck "a letter that was typed stays" q
add 'key kbAltL l' 'key kbDel' 'key kbAltS s' 'key kbDown' 'key kbEnter' 'run cap' 'key kbEnter'; lt 0; REPLY+=$RL; ck "... and so does an empty one" 'T,t,/t S{ E,e,/e Test,,/new }'

kt_test_section "009: what OK refuses or asks"
file "${L2[@]}"
m.noun = 'pl~ace~'
v='key kbAltL l' q='key kbEnter'
add "$v" 'key kbTab' 'key kbTab' 'key kbDel' 'key kbEnter' 'run cap' 'key kbEnter' 'run cap' 'text /later' 'key kbEnter'
REPLY=$RL; ck "an empty value is refused; the box stays, the focus on that line" 'T,t,/t S{ E,e,/e } Test,e,/later'
dlg 0; ck "... the message" '20,7,40x8|Bookmarks|The pl~ace~ is empty.;OK;'
m.noun = place
for k in '~' ' ' $'\xe2\x80\x8b' $'\xc2\xa0'; do
    file "${L2[@]}"
    add "$v" "text $k" 'key kbEnter' 'run cap' 'key kbEnter' 'text z' 'key kbEnter'
    dlg 0; REPLY+=" $RL"; ck "a letter that is not allowed, the focus on it ($(printf '%s' "$k" | od -An -tx1 | tr -d ' \n'))" '20,7,40x8|Bookmarks|The letter must be one character;that can be seen, and not "~".;OK; T,t,/t S{ E,e,/e } Test,z,/new'
done
file "${L2[@]}"
add "$v" 'text T' 'key kbEnter' 'run cap' 'key kbEnter' 'text z' 'key kbEnter'
dlg 0; REPLY+=" $RL"; ck "a letter that is used there: a question; Enter is No, back to the letter" '20,7,40x8|Bookmarks|The letter T is used here already,;and the key finds only the first;one. Use it all the same?;Yes   No; T,t,/t S{ E,e,/e } Test,z,/new'
file "${L2[@]}"
add "$v" 'text T' 'key kbEnter' 'key kbChar y'; REPLY=$RL; ck "... Yes" 'T,t,/t S{ E,e,/e } Test,T,/new'
file "${L2[@]}"
add "$v" 'text S' 'key kbEnter' 'key kbEsc' 'text T' 'key kbAltS s' 'key kbDown' 'key kbEnter' 'key kbEnter'
REPLY=$RL; ck "a submenu's letter too; on another level it is free" 'T,t,/t S{ E,e,/e Test,T,/new }'
file "${L2[@]}" item=N value=/n
add "$v" 'key kbDel' 'key kbEnter'; REPLY=$RL; ck "no letter, as another one there: nothing to ask" 'T,t,/t S{ E,e,/e } N,,/n Test,,/new'

kt_test_section "009: the value is there already"
note() { dlg "$1"; REPLY=${REPLY#*;The place:;} REPLY=${REPLY%OK*}; }
file "${L2[@]}"
AT=(1 1 /e Test)
vl='key kbAltS s'
add 'run cap' 'key kbAltL l' 'key kbTab' 'key kbTab' 'key kbEnd' 'key kbChar x' 'run cap' 'key kbBack' 'run cap' 'text t' 'run cap' 'key kbHome' 'key kbDel' 'run cap' 'key kbEnter'
r=''; for i in 0 1 2 3 4; do note "$i"; r+="$REPLY "; done; REPLY=$r
ck "a line says so, on any level, as the text changes" '/e;This place is in the list already.; /ex; /e;This place is in the list already.; /et; et; '
AT=(1 1 /e Test)
file "${L2[@]}"
add 'key kbEnter'; REPLY=$RL; ck "it is added all the same" 'T,t,/t S{ E,e,/e } Test,e,/e'
AT=(1 1 x Test); file; add 'run cap' 'key kbEsc'; note 0; ck "an empty list: nothing" 'x;'

kt_test_section "009: bytes"
odd=$'/a\tb\n\xff\x01\xd0' oddt=$'t\xfe\t\n~\xe4\xb8\xad'
AT=(1 1 "$odd" "$oddt")
file
add 'run cap' 'key kbEnter'
kt_test_start "an unchanged title and value: the bytes stay, also those an input line cannot hold"
local_a=(); m.List local_a
if [ "${local_a[1]}" = "$oddt" ] && [ "${local_a[3]}" = "$odd" ] && [[ ${local_a[2]} == t ]]; then kt_test_pass ok; else kt_test_fail "${local_a[*]@Q}"; fi
AT=(1 1 "$odd" "$oddt")
add 'run cap' 'key kbEsc'; note 0; REPLY=${REPLY#*;}; ck "... and the value is known for the one in the list" 'This place is in the list already.;'
file
add 'key kbAltT t' 'key kbEnd' 'text x' 'key kbEnter'
kt_test_start "one field changed: that is what was typed, the other one keeps its bytes"
m.List local_a
if [[ ${local_a[1]} == t*$'\xe4\xb8\xadx' && ${local_a[1]} != *$'\t'* ]] && [ "${local_a[3]}" = "$odd" ]; then kt_test_pass ok; else kt_test_fail "${local_a[*]@Q}"; fi
file; m.noun = $'a\nb\x03\t\xe4\xb8\xad'
add 'run cap' 'key kbEsc'; dlg 0; ck "a noun with control characters stays on its line" $'8,6,63x10|Add this a?b??\xe4\xb8\xad|Title   t?~\xe4\xb8\xad;Letter  t;Submenu...   (top level);The a?b??\xe4\xb8\xad:;/ab??;OK   Cancel;'
m.noun = $'a\nb\x03c'
add 'run cap' 'key kbDel' "$q" 'key kbEsc'; dlg 0; x=${REPLY#*|}; x=${x%%|*}/${x#*level);}; REPLY=${REPLY#*|}; REPLY="${REPLY%%|*}/${REPLY#*level);}"; REPLY=${REPLY%%:*}; ck "... one of ASCII too" 'Add this a?b?c/The a?b?c'
m.noun = place

kt_test_section "009: 40x12"
fvbm_app 40 12
printf -v long '%*s' 90 ''; long=${long// /0123456789}
l=(); for (( i = 0; i < 8; i++ )); do l+=("sub=L$i $long"); done; for (( i = 0; i < 8; i++ )); do l+=(end=); done
l+=(sub= end= $'sub=\xe4\xb8\xad\xe4\xb8\xad~%0A' end= item=x value=/new)
file "${l[@]}"
AT=(0 0 /new "New $long")
m.noun = "$long"
add 'run cap' "$vl" 'run cap' 'key kbEnd' 'run cap' 'key kbEnter' 'run cap' "$vl" 'key kbHome' 'key kbDown' 'key kbDown' 'key kbDown' 'key kbDown' 'key kbDown' 'key kbDown' 'key kbDown' 'key kbDown' 'run cap' 'key kbEnter' 'run cap' 'key kbEsc'
dlg 0; x=$REPLY
kt_test_start "the box: 10 rows, all of it seen, long texts cut"
if [[ $x == '0,1,40x10|Add this '*…*'|Title   New 0123'*'>;Letter  n;Submenu...   (top level);The 0123'*…*':;/new;This 0'*…*' is in the list already.;OK   Cancel;' ]]; then kt_test_pass ok; else kt_test_fail "$x"; fi
dlg 1; REPLY=${REPLY%%|*}; ck "the list of the submenus: 10 rows too" 0,1,40x10
dlg 2; REPLY="${REPLY%%|*} ${REPLY: -52}"; x=$REPLY
kt_test_start "... it scrolls to its end"
if [[ $x == *$'(no name)'*$'\xe4\xb8\xad\xe4\xb8\xad~?'*'OK   Cancel;' ]]; then kt_test_pass ok; else kt_test_fail "$x"; fi
dlg 3; REPLY=${REPLY#*Submenu...   } REPLY=${REPLY%%;*}; ck "the chosen one beside the button" $'\xe4\xb8\xad\xe4\xb8\xad~?'
dlg 5; REPLY=${REPLY#*Submenu...   } REPLY=${REPLY%%;*}; x=$REPLY
kt_test_start "... a long one is cut (${#x} cells)"
if [[ $x == 'L7 0'*…*9 ]] && (( ${#x} <= 21 )); then kt_test_pass ok; else kt_test_fail "$x"; fi
kt_test_start "the eighth level is indented by 16, and seen"
if [[ ${CAP[4]} == *'║                  L7 0'*…* ]]; then kt_test_pass ok; else kt_test_fail "${CAP[4]}"; fi
file "${L2[@]}"
AT=(0 0 /new Test)
m.noun = place
add "$v" 'text T' 'key kbEnter' 'run cap' 'key kbEsc' 'key kbEsc'; dlg 0; REPLY=${REPLY%%|*}; ck "the question fits" 0,2,40x8

kt_test_section "009: every way out"
fvbm_app
out() { REPLY+=" $WHY"; [[ $RL == "$W" ]] || REPLY+=" $RL"; }
W='T,t,/t S{ E,e,/e }'
AT=(1 1 /new Test)
file "${L2[@]}"
p="$vl" q='key kbEnter'
for k in 'key kbEsc' 'key kbCtrlC'; do
    add "$k" "$q"; REPLY+=${#FVA_Q[@]}; out; ck "$k in the box: nothing is added" '1[]1 none 0'
    add "$p" "$k" "$k" "$q"; REPLY+=${#FVA_Q[@]}; out; ck "... in the list of the submenus: back in the box" '1[]1 none 0'
    add "$v" 'text t' "$q" "$k" "$k" "$q"; REPLY+=${#FVA_Q[@]}; out; ck "... in the question: the same" '1[]1 none 0'
done
t() { click Cancel; }
add 'run t' "$q"; REPLY+=${#FVA_Q[@]}; out; ck "a click on [Cancel]" '1[]1 none 0'
t() { click '■'; }
add 'run t' "$q"; REPLY+=${#FVA_Q[@]}; out; ck "a click on the frame's button" '1[]1 none 0'
add 'down 0 0' 'up 0 0' 'key kbEsc' "$q"; REPLY+=${#FVA_Q[@]}; out; ck "a click outside does nothing" '1[]1 none 0'
for k in 'fail 1' 'cmd cmFoo 5'; do
    add "$k" "$q"; ev() { REPLY+=${#FVA_Q[@]}; if (( ${#__FV_DR_PEND[@]} )); then fv.drivers.getEvent 0; REPLY+="$FV_EV_COMMAND$FV_EV_INFO"; fi; }
    w='1[]1'; if [[ $k == cmd* ]]; then w+=cmFoo5; fi
    ev; out; ck "$k in the box: all is closed$([[ $k == cmd* ]] && echo ', the command goes on to the program')" "$w none 0"
    add "$p" "$k" "$q"; ev; out; ck "... in the list of the submenus" "$w none 0"
    add "$v" 'text t' "$q" "$k" "$q"; ev; out; ck "... in the question" "$w none 0"
done
add 'cmd cmMenu' "$v" 'key kbTab' 'text zz' 'key kbAltT t' "$q"; REPLY=$RL; ck "a paste on a button and cmMenu are nothing" "$W Test,e,/new"
file "${L2[@]}"
add 'key kbEnd' 'text ed' 'resize 60 14' 'run cap' 'resize 40 12' 'run cap' "$p" 'resize 70 20' 'run cap' 'resize 40 12' 'run cap' 'key kbDown' "$q" 'resize 80 24' 'run cap' "$q"
REPLY=$RL; ck "a new screen size: the boxes stay, with what was typed" 'T,t,/t S{ E,e,/e Tested,t,/new }'
r=''; for i in 0 1 2 3 4; do dlg "$i"; r+="${REPLY%%|*}/${REPLY: -12} "; done; REPLY=$r
ck "... in the middle, no larger than the screen, their buttons seen" '0,1,60x10/OK   Cancel; 0,0,40x10/OK   Cancel; 10,6,50x6/OK   Cancel; 0,2,40x6/OK   Cancel; 8,6,64x10/OK   Cancel; '
fvbm_app
kill_top() { local -n l=${FV_DESKTOP}_views; "${l[-1]}.delete"; }
file "${L2[@]}"
# (fv.views gives the event that came with it to the box that is gone: a line on stderr)
add 'run kill_top' "$q" "$q" 2>/dev/null; REPLY+=${#FVA_Q[@]}; out; ck "the program frees the box: nothing is added" '1[]1 none 0'
add "$p" 'run kill_top' "$q" 'key kbEsc' "$q" 2>/dev/null; REPLY+=${#FVA_Q[@]}; out; ck "... the list of the submenus: back in the box" '1[]1 none 0'
under() { local -n l=${FV_DESKTOP}_views; "${l[-2]}.delete"; }
add "$p" 'run under' "$q" "$q"; REPLY+=${#FVA_Q[@]}; out; ck "... the box below it" '1[]1 none 0'
add "$v" 'text t' "$q" 'run under' "$q" "$q"; REPLY+=${#FVA_Q[@]}; out; ck "... the box below the question" '1[]1 none 0'
fr() { m.delete; }
run_menu 'key kbIns' 'run fr' "$q"; ck "it frees the instance: nothing to add to" '1[]'
file "${L2[@]}"
TBookmarks.new m2 "$TMP/l2"
nest() { m2.Execute "$FV_DESKTOP" 1 1 /in Inner; SEEN+="$?[$RESULT]${m2_data[reason]}"; }
SEEN=''
add "$p" 'run nest' 'key kbIns' 'run cap' "$q" 'key kbDown' "$q" 'run cap' "$q"; dlg 0; REPLY="$SEEN ${REPLY#*|} $RL"; m2.List a; REPLY+=" ${a[*]}"
ck "it opens another list's box over ours: both work" '1[]none Add this place|Title   Inner;Letter  i;Submenu...   (top level);The place:;/in;OK   Cancel; T,t,/t S{ E,e,/e Test,t,/new } item Inner i /in'
m2.delete
cur="${FV_DESKTOP}_data[Current]"
fv.views._setCurrent "$FV_DESKTOP" w1; a=${!cur}
add "$p" "$q" 'key kbEsc'; REPLY=$([[ ${!cur} == "$a" ]] && echo same); REPLY+=" $a"; ck "the view that was current is current again, also when it is not the one on top" 'same w1'

# an owner that is no desktop, and none there is
g=$FV_DESKTOP; FV_DESKTOP=''
fva_events 'key kbIns' 'run cap' "$q"
CAP=(); m.Execute "$g" 1 1 /last Z; r=$?; __FV_VW_EOF=0 FV_DESKTOP=$g
dlg 0; REPLY="$r ${REPLY%%|*}$(names)"; ck "without a desktop the box is OWNER's" '1 8,6,64x10'
gone() { app.delete; }
for k in '' "$p"; do
    fvbm_app; D=$FV_DESKTOP
    fva_events 'key kbIns' ${k:+"$k"} 'run gone' "$q"
    m.Execute "$D" 1 1 /v t 2>/dev/null; r=$?$RESULT
    rows; REPLY="$r$(names) $__FV_VW_GETEVENT ${RL##* }"; ck "the owner goes away with the program${k:+ (from the list of the submenus)}" '1 fv.drivers.getEvent Z,z,/last'
done

kt_test_log "009_AddBox.sh completed"
