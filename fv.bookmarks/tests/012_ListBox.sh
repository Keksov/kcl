#!/usr/bin/env bash
# 012_ListBox.sh - `Edit the list...` (plan §7): what the list shows, every key and button
# with the record that it works on, where a new record goes, what is asked, moves. After
# each run (run_menu) the screen is a full repaint's, the event source the old one, and no
# name is left. Cancel, ways out, sizes: 013; OK and the file, odd files: 014; the
# caller's shell: 015.

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fvb_menulib.sh"
fvbm_init "$(basename "$0" .sh)" "$@"
fvbm_app 40 12

dn='key kbCtrlDown' up='key kbCtrlUp'

kt_test_section "012: what is shown"
L=(item=Temp letter=t value=/tmp 'sub=Wo~rk~' letter=W 'item=k ~b~' letter=$'\xd0\x96' value=/k sub=Deep letter=d item= value=/deep/one end= line= 'item=No value' item= end= sub= end= $'item=\xe4\xb8\xad\x01%0Ax' value=/z)
R0=$'Temp,t,/tmp Wo~rk~{ k ~b~,\xd0\x96,/k Deep{ ,,/deep/one } - No value,, ,, } { } \xe4\xb8\xad\x01\nx,,/z'
file "${L[@]}"
SRC=''
see() { SRC+="$__FV_VW_GETEVENT;"; cap; }
ed 'run see' 'key kbEnd' 'run cap' "$esc"; REPLY+="$RL"; ck "Esc: rc 1, RESULT '', the list as it was" "1[]$R0"
REPLY=$SRC; ck "the event source is the program's old one" 'fv.app._getEvent;'
dlg 0; ck "40x12: 10 rows, 4 of them the list's, two rows of buttons" $'0,1,40x10|Edit the list|t  Temp   ▲;W  Wo~rk~ >   ■;\xd0\x96   k ~b~   ▒;d   Deep >   ▼;Edit   New   Delete;Up   Down   OK   Cancel;'
fvbm_app
ed 'run cap' "$esc"
dlg 0; REPLY=${REPLY#*|}; nb; ck "80x24: all records but end, a value without a title, no value, no name, control characters" $'Edit the list|t  Temp;W  Wo~rk~ >;\xd0\x96   k ~b~;d   Deep >;/deep/one;-----;No value (no value);(no value);(no name) >;\xe4\xb8\xad??x;Edit   New   Delete;Up   Down   OK   Cancel;'
kt_test_start "... submenus are indented, by two a level"
if [[ ${CAP[0]} == *'║  W  Wo~rk~ >'*$'║  \xd0\x96    k ~b~'*'║  d    Deep >'*'║         /deep/one'*'║       -----'*'║       No value'*'║     (no name) >'* ]]; then kt_test_pass ok; else kt_test_fail "${CAP[0]}"; fi

kt_test_section "012: which record"
T0='Temp;Wo~rk~;k ~b~;Deep;item;line;No value;item;sub;'
ev=(); for (( i = 0; i < 9; i++ )); do ev+=('run po' 'key kbDown'); done
ed "${ev[@]}" "$esc"; REPLY=$PO; ck "each row has its record" "$T0"
ch() { dlg "$1"; REPLY=${REPLY#*|}; }
ed 'key kbDown' 'key kbDown' "$q" 'run cap' "$esc" 'run po' "$esc"; ch 0; REPLY+=" $PO"; ck "Enter edits the highlighted one, Esc leaves it" $'Change this place|Title   k ~b~;Letter  \xd0\x96;The place:;/k;OK   Cancel; k ~b~;'
t() { dclick 'Deep >'; }
ed 'run t' 'run cap' "$esc" "$esc"; ch 0; ck "a double click too; a submenu: no value" 'Change this submenu|Title   Deep;Letter  d;OK   Cancel;'
t() { click 'Deep >'; }; t2() { click 'Edit ▄'; }
ed 'run t' 'run t2' 'run cap' "$esc" 'run po' "$esc"; ch 0; REPLY+=" $PO"; ck "a click, and [Edit]" 'Change this submenu|Title   Deep;Letter  d;OK   Cancel; Deep;'
ed 'key kbDown' 'key kbAltE e' 'run cap' "$esc" "$esc"; ch 0; REPLY=${REPLY%%;*}; ck "Alt+E" 'Change this submenu|Title   Wo~rk~'
t() { click '-----'; }
ed 'run t' "$q" 'run cap' "$esc" "$esc"; dlg 0; REPLY="${REPLY#*|}"; REPLY="${REPLY%%|*} ${#FVA_Q[@]}"; ck "a separator has nothing to edit" 'Edit the list 1'
ed 'key kbDown' 'key kbDown' "$q" 'text new' 'key kbAltL l' 'text n' 'key kbTab' 'text /v' "$q" 'run po' "$ok"; REPLY="$PO $RL"; ck "an item is changed: title, letter, value; it stays highlighted" "new; ${R0/$'k ~b~,\xd0\x96,/k'/new,n,/v}"
file "${L[@]}"
ed 'key kbDown' "$q" 'text Sub' 'key kbTab' 'text T' "$q" 'run cap' "$esc" 'text S' "$q" "$ok"; ch 0; REPLY="${REPLY%%;*} $RL"; ck "a submenu; its letter is asked about on the level it is in" "Bookmarks|The letter T is used here already, ${R0/'Wo~rk~{'/'Sub{'}"
REPLY=${m_bk_l[1]}; ck "... the letter" S
file "${L[@]}"
t() { click 'No value'; }
ed 'run t' "$q" 'key kbEnd' 'text !' "$q" 'run po' "$q" 'key kbTab' 'key kbTab' 'text /now' "$q" "$q" 'key kbTab' 'key kbTab' 'key kbDel' "$q" 'run cap' "$esc" "$esc" "$ok"; REPLY="$PO $RL"
ck "an item without a value may stay so; one with a value may not lose it" "No value!; ${R0/'No value,,'/'No value!,,/now'}"
said 0; ck "... that is said" 'Bookmarks|The place is empty.;OK;'
file item=A letter=x value=/a item=B letter=x value=/b
ed "$q" 'text AA' "$q" "$ok"; REPLY=$RL; ck "a letter that is there twice already is not asked about again" 'AA,x,/a B,x,/b'
printf -v long '%*s' 6000 ''; long=${long// /'%'}
ed "$q" "text $long" "$q" 'run cap' "$q" 'run cap' 'key kbAltT t' 'text short' "$q" "$ok"; said 0; said 1; REPLY="${REPLY%%|*} $RL"; ck "a title that is too long for the file: said, the box is there again with it" 'Change this place short,x,/a B,x,/b'
said 0; ck "... the words" 'Bookmarks|The title or the text below it is;too long.;OK;'

file "${L[@]}"
ed 'key kbTab' "$q" 'run cap' "$esc" 'key kbDown' 'run po' "$esc"; ch 0; REPLY="${REPLY%%|*} $PO"; ck "after [Edit] the list has the focus again" 'Change this place Wo~rk~;'

kt_test_section "012: a new record"
LL=(item=A value=/a sub=S item=B value=/b end= item=C value=/c)
F0='A,,/a S{ B,,/b } C,,/c'
n=('key kbIns' "$q" 'text N' 'key kbAltL l' 'text n' 'key kbTab' 'text /n' "$q" 'run po')
new() { file "${LL[@]}"; ed "$@" "$ok"; REPLY="$PO $RL"; }
new 'key kbIns' 'run cap' "$q" 'run cap' 'text N' 'key kbAltL l' 'text n' 'key kbTab' 'text /n' "$q" 'run po'; ck "Ins, a bookmark: after an item; it is highlighted" 'N; A,,/a N,n,/n S{ B,,/b } C,,/c'
said 0; x=$REPLY; said 1; REPLY="$x $REPLY"; ck "... the question and the box" 'Bookmarks|What is to be put below this row?;Bookmark   Submenu   Separator;Cancel; New place|Title;Letter;The place:;OK   Cancel;'
new 'key kbDown' "${n[@]}"; ck "on a submenu: inside, at its start" 'N; A,,/a S{ N,n,/n B,,/b } C,,/c'
new 'key kbDown' "${n[@]}" 'key kbCtrlUp' 'run po'; ck "... one step up and it is before the submenu" 'N;N; A,,/a N,n,/n S{ B,,/b } C,,/c'
new 'key kbDown' 'key kbDown' "${n[@]}" 'key kbCtrlDown' 'run po'; ck "on the last one inside: inside; one step down and it is behind the submenu" 'N;N; A,,/a S{ B,,/b } N,n,/n C,,/c'
new 'key kbEnd' "${n[@]}"; ck "on the last row: at the end" 'N; A,,/a S{ B,,/b } C,,/c N,n,/n'
new 'key kbAltN n' 'key kbAltS s' 'run cap' 'text N' 'key kbTab' 'text n' "$q" 'run po' "${n[@]}"; ck "[New], a submenu; then a bookmark in it" 'N;N; A,,/a N{ N,n,/n } S{ B,,/b } C,,/c'
said 0; ck "... its box" 'New submenu|Title;Letter;OK   Cancel;'
new 'key kbIns' 'key kbChar p' 'run po'; ck "a separator" 'line; A,,/a - S{ B,,/b } C,,/c'
new 'key kbIns' "$esc" 'key kbIns' "$q" "$esc" 'run po'; ck "Esc in the question, Esc in the box: nothing" "A; $F0"
t() { click Cancel; }
new 'key kbIns' "$esc" 'run cap' 'key kbIns' 'run t' 'run cap'; ch 0; x=${REPLY%%|*}; ch 1; REPLY="$x ${REPLY%%|*}"; ck "... no box after Esc or [Cancel] in the question" 'Edit the list Edit the list'
new 'key kbIns' "$q" 'text N' "$q" 'run cap' "$q" 'text /n' "$q"; ck "a new one needs a value" ' A,,/a N,,/n S{ B,,/b } C,,/c'
file; ed 'run po' 'run cap' "$q" 'key kbDel' 'key kbCtrlUp' 'key kbCtrlDown' "${n[@]}" "$ok"; REPLY="$PO $RL"; ck "in an empty list: the first one; the other keys do nothing" 'none;N; N,n,/n'
file item=A letter=a value=/a sub=S item=B letter=b value=/b end=
ed 'key kbDown' 'key kbIns' "$q" 'text N' 'key kbAltL l' 'text B' 'key kbTab' 'text /a' 'run cap' "$q" 'run cap' "$yes" "$ok"
said 0; x=${REPLY#*place:;}; said 1; REPLY="$x ${REPLY%%;*} $RL"; ck "its letter is looked for on its own level, its value in all of the list" '/a;This place is in the list already.;OK   Cancel; Bookmarks|The letter B is used here already, A,a,/a S{ N,B,/a B,b,/b }'

file item=A letter=a value=/a sub=S item=B letter=b value=/b end=
ed 'key kbDown' 'key kbDown' 'key kbIns' "$q" 'text N' 'key kbAltL l' 'text A' 'key kbTab' 'text /n' "$q" 'run cap' "$dn" "$ok"; ch 0; REPLY="${REPLY%%|*} $RL"; ck "... that of the row above it: a letter of another level is free" 'Edit the list A,a,/a S{ B,b,/b } N,A,/n'
file item=A value=/a
ed 'key kbIns' "$q" "text $long" 'key kbTab' 'key kbTab' 'text /n' "$q" 'run cap' "$q" 'run cap' 'key kbAltT t' 'text N' "$q" "$ok"; ch 0; x=$REPLY; ch 1; REPLY="$x ${REPLY%%|*} $RL"; ck "a title that is too long: said, the box is there again" 'Bookmarks|The title or the text below it is;too long.;OK; New place A,,/a N,,/n'

kt_test_section "012: delete"
del() { file "${LL[@]}"; ed "$@" "$ok"; REPLY="$PO $RL"; }
del 'key kbDel' 'run po'; ck "Del: the highlight goes to the next one" 'S; S{ B,,/b } C,,/c'
del 'key kbEnd' 'key kbAltD d' 'run po'; ck "[Delete] on the last row: to the one before it" 'B; A,,/a S{ B,,/b }'
del 'key kbDown' 'key kbDel' 'run cap' "$q" 'run po'; ck "a submenu with something in it: asked; Enter is No" "S; $F0"
said 0; ck "... the question" 'Bookmarks|Delete this submenu and all in it?;S;Bookmarks in it: 1;Yes   No;'
del 'key kbDown' 'key kbDel' "$yes" 'run po'; ck "... Yes: with all that is in it" 'C; A,,/a C,,/c'
del 'key kbDown' 'key kbDown' 'key kbDel' 'key kbUp' 'run po' 'key kbDel' 'run po'; ck "an empty one is not asked about" 'S;C; A,,/a C,,/c'
file sub=~n~ sub=Q item=1 value=/1 item=2 end= line= item=3 value=/3 end= sub=Z line= end=
ed 'key kbDel' 'run cap' "$esc" 'key kbEnd' 'key kbUp' 'key kbDel' 'run cap' "$esc" "$esc"
said 0; x=$REPLY; said 1; REPLY="$x $REPLY"; ck "all bookmarks on all levels in it are counted; one with a separator only" 'Bookmarks|Delete this submenu and all in it?;~n~;Bookmarks in it: 3;Yes   No; Bookmarks|Delete this submenu and all in it?;Z;Bookmarks in it: 0;Yes   No;'
file item=A value=/a; ed 'run cap' 'key kbDel' 'run po' 'run cap' "$ok"; ch 0; nb; x=$REPLY; ch 1; nb; REPLY="$PO$RL $x $REPLY"; ck "the only record; its row is empty then" 'none; Edit the list|A;Edit   New   Delete;Up   Down   OK   Cancel; Edit the list|Edit   New   Delete;Up   Down   OK   Cancel;'

kt_test_section "012: move"
mv_() { file "${LL[@]}"; ed "$@" "$ok"; REPLY="$PO $RL"; }
mv_ "$dn" 'run po' "$dn" 'run po'; ck "Ctrl+Down: into a submenu, past what is in it; the highlight goes along" 'A;A; S{ B,,/b A,,/a } C,,/c'
mv_ "$dn" "$dn" "$dn" 'run po' "$dn" "$dn" 'run po'; ck "... out of it, to the end, and no farther" 'A;A; S{ B,,/b } C,,/c A,,/a'
mv_ 'key kbEnd' "$up" "$up" "$up" "$up" "$up" 'run po'; ck "Ctrl+Up: to the top" 'C; C,,/c A,,/a S{ B,,/b }'
mv_ 'key kbDown' "$dn" 'run po' "$up" "$up" 'run po'; ck "a submenu goes with all it holds" 'S;S; S{ B,,/b } A,,/a C,,/c'
t() { click ' Down '; }; t2() { click ' Up '; }
mv_ 'run t' 'run po' 'run t2' 'run po'; ck "a click on [Down], on [Up]" 'A;A; A,,/a S{ B,,/b } C,,/c'
tab='key kbTab'
mv_ "$tab" "$tab" "$tab" "$tab" "$tab" "$q" "$q" "$q" 'run po' 'key kbShiftTab' "$q" 'run po'; ck "a button that has the focus keeps it: Enter goes on" 'A;A; S{ B,,/b A,,/a } C,,/c'
mv_ 'key kbAltW w' 'key kbAltU u' 'key kbAltW w' 'key kbDown' 'run po'; ck "Alt+W, Alt+U: the list keeps the focus" 'B; S{ A,,/a B,,/b } C,,/c'
file sub=1 sub=2 sub=3 sub=4 sub=5 sub=6 sub=7 sub=8 end= end= end= end= end= end= end= end= sub=X end=
ed 'key kbEnd' "$up" "$up" 'run cap' "$esc" 'run po' "$esc"; x=$REPLY$PO; said 0; nb; REPLY="$x ${REPLY%;*} ${#CAP[@]}"
ck "into a submenu too deep: said, nothing is changed" '1[]X; Edit the list|1 >;2 >;3 >;4 >;5 >;6 >;7 >;8 >;X >;Edit   New   Delete;Up   Down   OK   Cancel 1'
ed 'key kbEnd' "$up" "$up" "$up" "$up" "$up" "$up" "$up" "$up" 'run cap' "$q" 'run po' 'key kbEnd' "$esc" "$yes"; x=$PO; said 0; REPLY="$x $REPLY"; ck "... the words" 'X; Bookmarks|No more than 8 submenus, one in;the other.;OK;'

kt_test_section "012: nothing that nobody meant"
# a double click on the menu's item: its first press opens the box, the second one is not for it
W=(item=A value=/a item=B value=/b item=C value=/c item=D value=/d item=E value=/e item=F value=/f)
all='A,,/a B,,/b C,,/c D,,/d E,,/e F,,/f'
AT0=("${AT[@]}")
for sz in '80 24' '40 12'; do
    fvbm_app $sz
    for it in 'Edit the list...' 'Add this place...'; do
        e=''
        for pos in '0 0' '10 5' '20 9' '30 3' '45 7' '50 12' '3 13'; do
            for t3 in '' t; do
                file "${W[@]}"; AT=($pos /new Place)
                t() { dclick "$it" $t3; }
                run_menu 'run t' 'run cap' "$esc" 'key kbF1'; rows; dlg 0; x=${REPLY#*|}
                [[ ${x%%|*} == "${it%...}" && $RL == "$all" && ${#FVA_Q[@]} == 1 && $x != *'(no value)'* ]] || e+=" $pos$t3: $x $RL ${#FVA_Q[@]};"
            done
        done
        REPLY=$e; ck "$sz: a double click on $it at seven places: the box is as a click opens it" ''
    done
done
AT=("${AT0[@]}")
fvbm_app
tab5=("$tab" "$tab" "$tab" "$tab" "$tab")
two() { file "${W[@]}"; ed "$@" "$ok"; REPLY="$PO $RL"; }
t() { dclick 'Delete ▄'; }
two 'run t' 'run po'; ck "a double click on [Delete]: one is deleted" "B; ${all#* }"
two 'run t' 'run t' 'run po'; ck "... another one: the next" "C; C,,/c D,,/d E,,/e F,,/f"
t() { dclick ' Down ' t; }
two 'run t' 'run po' 'key kbDown' 'run po'; ck "three quick clicks on [Down] are three steps, and the arrow keys are the list's then" 'A;E; B,,/b C,,/c D,,/d A,,/a E,,/e F,,/f'
two 'key kbTab' 'run t' 'run po' 'key kbDown' 'run po'; ck "... also when a button had the focus" 'A;E; B,,/b C,,/c D,,/d A,,/a E,,/e F,,/f'
t() { click ' Down '; }; t2() { dclick 'Delete ▄'; }
two 'run t' 'run t2'; ck "a click on [Down], a double one on [Delete]: one is deleted" " B,,/b ${all#* * }"
two 'run t' "${tab5[@]}" "$q" "$q" "$q" 'run po'; ck "a click on [Down], then Enter on it: it keeps the focus" 'A; B,,/b C,,/c D,,/d E,,/e A,,/a F,,/f'
t() { dclick 'OK '; }
two "$q" 'text X' 'run t' 'run cap' 'run po'; ch 0; REPLY="${REPLY%%|*} $PO $RL"; ck "a double click on [OK] of the box over the list ends that one only" "Edit the list X; X${all#A}"
t() { dclick 'E '; }
two 'run t' 'run cap' "$esc" 'run po'; ch 0; REPLY="${REPLY%%;*} $PO"; ck "a double click on a row edits it" 'Change this place|Title   E E;'
fvbm_app 40 12
# letters without Alt
e=''
for k in e n d u w k E N D U W K; do
    for f in '' 'key kbTab'; do
        two 'key kbDown' ${f:+"$f"} "key kbChar $k" 'run cap' 'run po'; ch 0; x="${REPLY%%|*} $PO$RL"
        [[ $x == "Edit the list B;$all" ]] || e+=" $k: $x"
    done
done
two 'key kbDown' $'key kbChar \xd0\xb2 d' $'key kbChar \xd0\xbb k' 'run po'; x="$PO $RL"
[[ $x == "B; $all" ]] || e+=" Cyrillic: $x"
REPLY=$e; ck "letters without Alt do nothing: who types a name deletes, moves and saves nothing" ''
two space 'run cap' "$esc" 'key kbTab' space 'run cap' "$esc"; ch 0; x=${REPLY%%|*}; ch 1; REPLY="$x ${REPLY%%|*}"; ck "Space in the list and on [Edit] works" 'Change this place Change this place'
# a highlight that is out of sight
numbered 30
wh() { FVA_Q=('wheel 10 4' 'wheel 10 4' 'wheel 10 4' 'wheel 10 4' "${FVA_Q[@]}"); }
ed 'run wh' 'run cap' 'key kbDel' 'run cap' 'run po' 'key kbDel' 'run po' "$ok"
dlg 0; [[ $REPLY != *'Item 0 '* ]] || PO+=' seen'; dlg 1; [[ $REPLY == *'Item 0 '* ]] || PO+=' not seen'; m.List a; REPLY="$PO $RESULT"; ck "Del for a record that is out of sight: first it is shown, the next Del deletes it" 'Item 0;Item 1; 29'
numbered 30
t() { click '▲'; }
ed 'key kbEnd' 'run t' 'run t' 'run cap' 'key kbDel' 'run cap' 'run po' 'key kbDel' 'run po' "$ok"
dlg 0; [[ $REPLY != *'Item 29'* ]] || PO+=' seen'; dlg 1; [[ $REPLY == *'Item 29'* ]] || PO+=' not seen'; m.List a; REPLY="$PO $RESULT"; ck "... below the rows that are seen too" 'Item 29;Item 28; 29'
numbered 30
ed 'run wh' "$q" 'run cap' "$esc" 'run wh' "$dn" 'run cap' "$esc" "$yes"; ch 0; x=${REPLY%%;*}; dlg 1; [[ $REPLY == *'Item 0 '* ]] || x+=" $REPLY"; REPLY=$x; ck "... Enter and a move work on it, and show it" 'Change this place|Title   Item 0'
# the program changes the list
LL=(item=A letter=a value=/a sub=S letter=s item=B value=/b end= item=C value=/c)
F0='A,a,/a S{ B,,/b } C,,/c'
own() { m.Insert 0 item Own '' /own; }
file "${LL[@]}"; ed 'key kbDown' 'key kbDel' 'run own' "$yes" 'run cap' "$q" "$ok"; said 0; REPLY="${REPLY%%;*} $RL"; ck "the program changes the list while the question of Del is open: nothing is deleted" "Bookmarks|The list is another one meanwhile. Own,,/own $F0"
own() { m.Change 0 A z /a; }
file "${LL[@]}"; ed "$q" 'text X' 'run own' "$q" 'run cap' "$q" "$ok"; said 0; REPLY="${REPLY%%;*} $RL"; ck "... only a letter: said too" "Bookmarks|The list is another one meanwhile. A,z,/a${F0#A,a,/a}"
own() { m.Change 0 A a /new; }
file "${LL[@]}"; ed "$q" 'text X' 'run own' "$q" 'run cap' "$q" "$ok"; said 0; REPLY="${REPLY%%;*} $RL"; ck "... only a value" "Bookmarks|The list is another one meanwhile. A,a,/new${F0#A,a,/a}"
own() { m.Change 0 Z a /a; }
file "${LL[@]}"; ed "$q" 'text X' 'run own' "$q" 'run cap' "$q" "$ok"; said 0; REPLY="${REPLY%%;*} $RL"; ck "... only a title" "Bookmarks|The list is another one meanwhile. Z,a,/a${F0#A,a,/a}"

kt_test_log "012_ListBox.sh completed"
