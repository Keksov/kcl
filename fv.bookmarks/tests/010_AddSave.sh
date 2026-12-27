#!/usr/bin/env bash
# 010_AddSave.sh - `Add this ...` and the file (plan §6): a second session between the
# box and OK, a submenu of an old list, the question [Write mine] [Take the other one]
# [Cancel] with each answer, a file that is gone, every write that fails and the good
# one after it, a full list, texts that are too long, the program's own changes
# meanwhile; and the box for a record that is there (stage B3 will use it).

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fvb_menulib.sh"
fvbm_init "$(basename "$0" .sh)" "$@"
fvbm_app 40 12

# rows — RL = the list in memory; inf — RF = the file: its lines without the first
# one, `|` after each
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
inf() { RF=$(tail -n +2 -- "${1:-$TMP/list}" 2>/dev/null | tr '\n' '|'); }
# add SPEC... — the menu, Ins, these events: REPLY = run_menu's, then `reason dirty`
add() {
    run_menu 'key kbIns' "$@"
    REPLY+=" ${m_data[reason]} ${m_data[dirty]}"
    rows; inf
}
q='key kbEnter' vl='key kbAltS s'
said() { dlg "$1"; REPLY=${REPLY#*|}; }

kt_test_section "010: another session, between the box and OK"
AT=(0 0 /new Test)
L=(sub=Work letter=w item=E letter=e value=/e end=)
F0='sub=Work|letter=w|item=E|letter=e|value=/e|end=|'
file "${L[@]}"
oth() { other "$TMP/list" 'o.Load; o.Add /o Other o'; }
add 'run oth' "$q"; ck "on the top level: no question" '1[] none 0'
REPLY=$RF; ck "... both are kept" "${F0}item=Other|letter=o|value=/o|item=Test|letter=t|value=/new|"
file "${L[@]}"
oth() { other "$TMP/list" 'o.Load; o.Insert 0 sub First t; o.Insert 1 item T t /t; o.Save'; }
add 'key kbEnd' 'text ed' "$vl" 'key kbDown' "$q" 'run oth' "$q" 'run cap' "$q" 'run cap' 'key kbEsc'
ck "a submenu of the old list: nothing is added, reason says why" '1[] changed 0'
said 0; ck "... it is said" 'Bookmarks|The list is another one meanwhile.;Nothing is added yet: choose the;submenu again.;OK;'
said 1; ck "... the box is there again, with the texts, the top level, a letter for it" 'Add this place|Title   Tested;Letter  e;Submenu...   (top level);The place:;/new;OK   Cancel;'
REPLY="$RL|$RF"; ck "... the list and the file are the other session's" "First{ T,t,/t } Work{ E,e,/e }|sub=First|letter=t|item=T|letter=t|value=/t|end=|$F0"
file "${L[@]}"
add 'key kbAltL l' 'text q' "$vl" 'key kbDown' "$q" 'run oth' "$q" "$q" 'run cap' "$vl" 'run cap' 'key kbDown' "$q" "$q"
said 0; REPLY=${REPLY#*;Letter  }; REPLY=${REPLY%%;*}; ck "a letter that was typed stays" q
said 1; ck "... the list of the submenus is the new one" 'Submenu|(top level)   ▲;First   ▓;Work   ▼;OK   Cancel;'
REPLY=$RL; ck "... and the second OK adds it there" 'First{ T,t,/t Test,q,/new } Work{ E,e,/e }'
file "${L[@]}"
add "$vl" 'key kbDown' "$q" 'run oth' "$q" 'key kbEsc' 'key kbEsc'; REPLY+=" $RL"; ck "Esc for the message, Esc in the box" '1[] changed 0 First{ T,t,/t } Work{ E,e,/e }'
file "${L[@]}"
own() { m.Insert 0 line; }
add "$vl" 'key kbDown' "$q" 'run own' "$q" 'run cap' "$q" "$vl" 'key kbDown' "$q" "$q"
said 0; REPLY="${REPLY%%.*} $RL"; ck "the program itself has changed the list: the same" 'Bookmarks|The list is another one meanwhile - Work{ E,e,/e Test,t,/new }'
file "${L[@]}"
own() { oth; m.Load; }
add "$vl" 'key kbDown' "$q" 'run own' "$q" 'run cap' "$q" 'key kbEsc'
said 0; REPLY="${REPLY%%.*} $RL"; ck "... or read it again" 'Bookmarks|The list is another one meanwhile First{ T,t,/t } Work{ E,e,/e }'

own() { m.Move 0 1; m.Move 1 1; }
file sub=A end= sub=B end=
add "$vl" 'key kbDown' "$q" 'run own' "$q" 'run cap' 'key kbEsc' 'key kbEsc'
said 0; REPLY="${REPLY%%.*} $RL"; ck "... two submenus have changed places" 'Bookmarks|The list is another one meanwhile B{ } A{ }'
own() { m.Remove 2; }
file sub=A end= sub=B end=
add "$vl" 'key kbEnd' "$q" 'run own' "$q" 'run cap' 'key kbEsc' 'key kbEsc'
said 0; REPLY="${REPLY%%.*} $RL"; ck "... the chosen one is gone" 'Bookmarks|The list is another one meanwhile A{ }'

kt_test_section "010: changes of one's own that are not in the file"
QC='Bookmarks|Another session has changed the;list.;After Cancel your change holds for;this session only.;Write mine   Take the other one;Cancel;'
oth() { other "$TMP/list" 'o.Load; o.Add /o Other o'; }
# (mine: One is in memory only, the other session has written Other)
mine() {
    file "${L[@]}"
    __FV_BK_FAILMV=1
    AT=(0 0 /one One); add "$q" 'run cap' "$q"; W1=$REPLY
    __FV_BK_FAILMV=''
    oth
    AT=(0 0 /new Test)
}
mine
REPLY=$W1; ck "a write that fails: added in memory" '1[] write 1'
said 0; REPLY+=" $RL $RF"; ck "... said, the file is as it was" "Bookmarks|The file could not be written.;Your change holds for this session;only.;OK; Work{ E,e,/e } One,o,/one $F0"
ME='item=One|letter=o|value=/one|item=Test|letter=t|value=/new|' OT="${F0}item=Other|letter=o|value=/o|"
ML='Work{ E,e,/e } One,o,/one Test,t,/new' OL='Work{ E,e,/e } Other,o,/o'
add "$q" 'run cap' "$q"; REPLY+=" $([[ $RL == "$ML" && $RF == "$OT" ]] && echo ok)"; ck "the next one meets the other session: a question; Enter is Cancel, all stays" '1[] changed 1 ok'
said 0; ck "... the question" "$QC"
add "$q" 'run cap' 'key kbEsc'; REPLY+=" $([[ $RL == "$ML Test,e,/new" && $RF == "$OT" ]] && echo ok)"; x=$REPLY; said 0; [[ $REPLY == "$QC" ]] || x+=" $REPLY"; REPLY=$x; ck "asked again at the next change; Esc" '1[] changed 1 ok'
mine; add "$q" 'key kbCtrlC'; REPLY+=" $([[ $RL == "$ML" && $RF == "$OT" ]] && echo ok)"; ck "... Ctrl+C" '1[] changed 1 ok'
add "$q" 'key kbChar w'; REPLY+=" $RF"; ck "Write mine: all of memory is the file" "1[] none 0 ${F0}${ME}item=Test|letter=e|value=/new|"
mine; add "$q" 'key kbChar t'; REPLY+=" $([[ $RL == "$OL" && $RF == "$OT" ]] && echo ok)"; ck "Take the other one: memory is the file" '1[] none 0 ok'
mine; t() { click 'Write mine'; }
add "$q" 'run t'; REPLY+=" $([[ $RL == "$ML" && $RF == "$F0$ME" ]] && echo ok)"; ck "... by the mouse" '1[] none 0 ok'
mine; add "$q" 'resize 60 20' 'resize 40 12' 'run cap' 'key kbChar t'; x=$REPLY; said 0; [[ $REPLY == "$QC" ]] || x+=" $REPLY"; REPLY=$x; ck "a new screen size while the question is open" '1[] none 0'
mine; add "$q"; REPLY+=" $([[ $RL == "$ML" && $RF == "$OT" ]] && echo ok)"; ck "the end of input in the question: as Cancel" '1[] changed 1 ok'
mine; add "$q" 'cmd cmFoo 7' "$q"; fv.drivers.getEvent 0; REPLY+="${#FVA_Q[@]} $FV_EV_COMMAND$FV_EV_INFO"; ck "the program's command: as Cancel, and it goes on" '1[] changed 11 cmFoo7'
mine; fr() { m.delete; }
run_menu 'key kbIns' "$q" 'run fr' 'key kbChar w' "$q"; inf; REPLY+="${#FVA_Q[@]} $([[ $RF == "$OT" ]] && echo ok)"; ck "the instance is freed while the question is open: nothing is written" '1[]1 ok'
mine; b() { __FV_BK_FAILMV=1; }
add "$q" 'run b' 'key kbChar w' 'run cap' "$q"; x=$REPLY; __FV_BK_FAILMV=''; said 0; REPLY="$x ${REPLY#*|} $([[ $RL == "$ML" && $RF == "$OT" ]] && echo ok)"
ck "Write mine fails: that is said, the change stays" '1[] write 1 The file could not be written.;Your change holds for this session;only.;OK; ok'
mine; b() { printf 'text\n' > "$TMP/list"; }
add "$q" 'run b' 'key kbChar t' 'run cap' "$q"; x=$REPLY; said 0; REPLY="$x ${REPLY#*|} $([[ $RL == "$ML" && $(<"$TMP/list") == text ]] && echo ok)"
ck "Take the other one, but it is no list any more" '1[] foreign 1 The file holds something else, no;list of bookmarks.;Your change holds for this session;only.;OK; ok'
mine; b() { { printf '%s\n' "$HEAD" item=Big value=/b; printf '#%.0s\n' {1..4100}; } > "$TMP/list"; }
add "$q" 'run b' 'key kbChar t' 'run cap' "$q"; x=$REPLY; said 0; REPLY="$x ${REPLY#*|} $RL"; ck "... or too long: what was read of it, and nothing of one's own is left" '1[] toolong 0 The list or its file is too long.;OK; Big,,/b'

mine; rm -- "$TMP/list"
add "$q" 'run cap' "$q"; REPLY+=" $RL $([[ -e $TMP/list ]] || echo none)"; ck "the file is gone: a question too; Enter is Cancel" "1[] missing 1 $ML none"
said 0; ck "... the question" 'Bookmarks|The file with the list is gone.;After Cancel your change holds for;this session only.;Write mine   Cancel;'
add "$q" 'key kbChar w'; REPLY+=" $RF"; ck "... Write mine" "1[] none 0 ${F0}${ME}item=Test|letter=e|value=/new|"

kt_test_section "010: what cannot be written"
# bad WHAT WORDS — the box of an Add that is not written, for the file as it is
bad() {
    AT=(0 0 /b "B$1"); add "$q" 'run cap' "$q"
    x=$REPLY; said 0; REPLY="$x ${REPLY#*|}"
    ck "$1: said, and kept in memory" "$2;Your change holds for this session;only.;OK;"
    REPLY=$RL
}
file "${L[@]}"; m.delete; TBookmarks.new m "$TMP/list" readonly
bad readonly '1[] readonly 1 The file is read-only.'; inf; REPLY=$RF; ck "... not in the file" "$F0"
bad readonly '1[] readonly 1 The file is read-only.'; REPLY=$RL; ck "... told at each change, both kept" 'Work{ E,e,/e } Breadonly,b,/b Breadonly,r,/b'
m.delete; TBookmarks.new m ''
bad 'no file' '1[] notfile 1 There is no file for the list.'; REPLY=$RL; ck "... kept" 'Bno file,b,/b'
: > "$TMP/x"; m.delete; TBookmarks.new m "$TMP/x/list"
bad folder '1[] folder 1 The folder of the file cannot be;written.'
rm -- "$TMP/x"
AT=(0 0 /g Good); add "$q" 'run cap'; inf "$TMP/x/list"; REPLY+=" $RF ${#CAP[@]}"; ck "the next one that can be written writes all, no message" '1[] none 0 item=Bfolder|letter=b|value=/b|item=Good|letter=g|value=/g| 0'
mkdir "$TMP/dir"; m.delete; TBookmarks.new m "$TMP/dir"
bad notfile '1[] notfile 1 What stands in the place of the;file is no file.'
printf 'text\n' > "$TMP/f"; m.delete; TBookmarks.new m "$TMP/f"
bad foreign '1[] foreign 1 The file holds something else, no;list of bookmarks.'; REPLY=$(<"$TMP/f"); ck "... that file is as it was" text
{ printf '%s\n' "$HEAD" item=Big value=/b; printf '#%.0s\n' {1..4100}; } > "$TMP/f2"; m.delete; TBookmarks.new m "$TMP/f2"
bad toolong '1[] toolong 1 The list or its file is too long.'
# (unreadable: root and Windows read all; the word alone)
word() { m_data[reason]=unreadable m_data[dirty]=1; }
file "${L[@]}"; __FV_BK_FAILMV=1
eval "orig_tell() $(declare -f fv.bookmarks._tell | tail -n +2)"
fv.bookmarks._tell() { word; orig_tell; }
bad unreadable '1[] unreadable 1 The file cannot be read.'
eval "fv.bookmarks._tell() $(declare -f orig_tell | tail -n +2)"
__FV_BK_FAILMV=''

kt_test_section "010: what cannot be added"
numbered 500; AT=(0 0 /new Test)
add "$q" 'run cap' "$q" 'run cap' 'key kbEsc'; x=$REPLY; said 0; m.List a; REPLY="$x ${REPLY#*|} $RESULT"; ck "500 records: said, nothing is added" '1[] full 0 The list is full: 500 records.;OK; 500'
said 1; REPLY=${REPLY%%;*}; ck "... the box is there again" 'Add this place|Title   Test'
m.Change 0 Zero '' /v0
add "$q" 'run cap' "$q" 'run cap' 'key kbEsc'; x=$REPLY; said 0; m.List a; x+=" ${REPLY#*|} $RESULT"; said 1; REPLY="$x ${REPLY%%|*}"; ck "... the same with a change that is not in the file" '1[] full 1 The list is full: 500 records.;OK; 500 Add this place'
file "${L[@]}"
printf -v long '%*s' 17000 ''; long=${long// /x}
AT=(0 0 /new "$long")
add "$q" 'run cap' "$q" 'key kbAltT t' 'text short' "$q"; x=$REPLY; said 0; REPLY="$x ${REPLY#*|} $RL"; ck "a title that no line of the file holds: said; then a short one" '1[] none 0 The title or the text below it is;too long.;OK; Work{ E,e,/e } short,x,/new'
AT=(0 0 "/$long" t); add "$q" 'run cap' "$q" 'key kbEsc'; x=$REPLY; said 0; REPLY="$x ${REPLY#*|} $RL"; ck "... a value" '1[] toolong 0 The title or the text below it is;too long.;OK; Work{ E,e,/e } short,x,/new'

kt_test_section "010: the box for a record that is there"
eval "orig_edit() $(declare -f fv.bookmarks._boxEdit | tail -n +2)"
fv.bookmarks._boxEdit() {
    local __fvb_xt=${__fvb_mt[I]} __fvb_xl=${__fvb_ml[I]} __fvb_xv=${__fvb_mv[I]} __fvb_xs=$SUB __fvb_lp=''
    fv.bookmarks._box "$I"; GOT="$?:$__fvb_xt,$__fvb_xl,$__fvb_xv,$__fvb_xs"
}
chg() { GOT=''; run_menu 'key kbF4' "$@"; REPLY+=" $GOT"; }
file item=A letter=a value=/a sub=S letter=s item=E letter=e value=/e 'item=F%09' letter=f 'value=/f%0A' end=
AT=(0 0)
I=3 SUB=1
chg 'run cap' "$q"; x=$REPLY; said 0; REPLY="$x $REPLY"; ck "no row for the submenu; unchanged fields are the stored bytes" $'1[] 0:F\t,f,/f\n,1 Change this place|Title   F;Letter  f;The place:;/f;OK   Cancel;'
chg 'key kbAltL l' 'text a' "$q"; ck "its level is the one it is in" $'1[] 0:F\t,a,/f\n,1'
chg 'key kbAltL l' 'text E' "$q" 'key kbChar n' 'key kbEsc'; ck "a letter used there: asked; cancelled, the fields are as they were" $'1[] 1:F\t,f,/f\n,1'
chg 'key kbAltL l' 'text F' "$q"; ck "its own letter is free" $'1[] 0:F\t,F,/f\n,1'
chg 'key kbTab' 'key kbTab' 'text /a' 'run cap' "$q"; x=$REPLY; said 0; REPLY="$x ${REPLY#*place:;}"; ck "another one's value is noted" $'1[] 0:F\t,f,/a,1 /a;This place is in the list already.;OK   Cancel;'
eval "fv.bookmarks._boxEdit() $(declare -f orig_edit | tail -n +2)"

kt_test_log "010_AddSave.sh completed"
