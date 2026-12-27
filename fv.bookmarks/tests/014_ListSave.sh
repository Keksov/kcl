#!/usr/bin/env bash
# 014_ListSave.sh - `Edit the list...` and the file (plan §6, §7): nothing is written before
# OK, OK writes it whole, a move through two levels and back gives the same bytes, a
# second session or a file that is gone meanwhile with each answer, a write that fails and
# the good one after it, changes from before the box; files that an editor has made:
# unknown lines, nine levels, 600 records, a second letter, a text after `line=`.

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fvb_menulib.sh"
fvbm_init "$(basename "$0" .sh)" "$@"
fvbm_app 40 12
dn='key kbCtrlDown' up='key kbCtrlUp'
# eds SPEC... — as ed; REPLY = run_menu's, `reason dirty`; RL the list, RF the file
eds() { ed "$@"; REPLY+=" $WHY ${m_data[dirty]}"; inf; }

kt_test_section "014: OK"
L=(item=A letter=a value=/a sub=S item=B value=/b end= item=C value=/c)
F0='item=A|letter=a|value=/a|sub=S|item=B|value=/b|end=|item=C|value=/c|'
file "${L[@]}"
b4() { inf; B4=$RF; cp -- "$TMP/list" "$TMP/list0"; }
eds "$q" 'text X' "$q" 'key kbDown' "$dn" 'key kbIns' 'key kbChar p' 'key kbDel' 'run b4' "$ok"; REPLY+=" $RF"
ck "OK writes all the changes at once" '1[] none 0 item=X|letter=a|value=/a|item=C|value=/c|sub=S|item=B|value=/b|end=|'
REPLY=$B4; ck "... nothing before it" "$F0"
odd=('# head' x=1 '' '# c1' item=A x=2 letter=a value=/a letter=second '' '# c2' 'sub=S more' y=1 '#c3' item=B value=/b 'line= text' '#c4' end= item=C 'value=%25' '# tail')
crlf() { { printf '%s\r\n' "$HEAD"; printf '%s\r\n' "${odd[@]}"; } > "$TMP/list"; m.delete; TBookmarks.new m "$TMP/list"; b4; }
crlf
for k in '' "$dn|$up" "$q|$q"; do
    IFS='|' read -r -a ev <<< "$k"
    eds "${ev[@]}" "$ok"; cmp -s -- "$TMP/list" "$TMP/list0" || REPLY+=" $RF"
    ck "OK without a change [$k]: the file is not touched" '1[] none 0'
done
file "${odd[@]}"; inf; a2=${RF/"x=2|letter=a|value=/a|"/"letter=a|value=/a|x=2|"}   # (a record's own fields go first)
eds 'key kbEnd' 'key kbDel' "$ok"; REPLY=$RF; ck "a record goes with its lines, all the others stay" "${a2/'item=C|value=%25|'}"
file "${odd[@]}"
eds 'key kbDown' 'key kbDown' "$q" 'text new' 'key kbAltL l' 'text n' "$q" "$ok"; REPLY=$RF; ck "an edit leaves the lines around it" "${a2/'item=B|'/'item=new|letter=n|'}"

kt_test_section "014: through two levels and back"
two=('# head' item=A letter=a value=/a letter=z '#s' sub=S letter=s '#t' sub=T x=1 'line= text' '#e' end= item=B value=/b '#f' end= item=C value=/c '# tail')
file "${two[@]}"; m.Load; m.Change 0 A '' /a; m.Change 0 A a /a; m.Save; inf; a=$RF; b4; st; x=$ST
ev=(); for (( i = 0; i < 7; i++ )); do ev+=("$dn" 'run po'); done
eds "${ev[@]}" "$ok"; REPLY="$PO $RL"; ck "down: through each place" 'A;A;A;A;A;A;A; S{ T{ - } B,,/b } C,,/c A,a,/a'
ev=(); for (( i = 0; i < 7; i++ )); do ev+=("$up"); done
eds 'key kbEnd' "${ev[@]}" "$ok"; cmp -s -- "$TMP/list" "$TMP/list0" || REPLY+=" $RF"; ck "and up again: the file has the same bytes" '1[] none 0'
ev=("$dn" "$dn" "$dn" "$dn" "$dn" "$dn" "$up" "$up" "$up" "$up" "$up" "$up")
eds "${ev[@]}" "$ok"; cmp -s -- "$TMP/list" "$TMP/list0" || REPLY+=" $RF"; ck "in one go too" '1[] none 0'
eds 'key kbDown' 'key kbDown' "$up" "$dn" "$dn" "$dn" "$up" "$up" "$ok"; cmp -s -- "$TMP/list" "$TMP/list0" || REPLY+=" $RF"; ck "a submenu, out of the one around it on both sides and back" '1[] none 0'

kt_test_section "014: another session"
QC='Bookmarks|Another session has changed the;list. Write mine drops its changes,;taking it drops yours. After Cancel;yours hold for this session only.;Write mine   Take the other one;Cancel;'
oth() { other "$TMP/list" 'o.Load; o.Add /o Other o'; }
MR='S{ A,a,/a B,,/b } C,,/c' MF='sub=S|item=A|letter=a|value=/a|item=B|value=/b|end=|item=C|value=/c|'
OF="${F0}item=Other|letter=o|value=/o|"
ses() { file "${L[@]}"; eds "$dn" 'run oth' "$ok" 'run cap' "$@"; REPLY+=" $RL $RF"; }
ses "$q"; ck "Enter is Cancel: the change is kept in memory, the file is the other one's" "1[] changed 1 $MR $OF"
said 0; ck "... the question" "$QC"
eds 'run cap' "$ok" 'run cap' "$esc"; REPLY+=" $RL $RF"; said 0; nb; ck "... the box again: it is there" 'Edit the list|S >;a   A;B;C;Edit   New   Delete;Up   Down   OK   Cancel;'
said 1; ck "... OK asks again" "$QC"
eds "$dn" "$dn" "$esc" "$yes"; REPLY+=" $RL"; ck "... Cancel in the box brings back what it had, not the file" "1[] none 1 $MR"
eds "$ok" 'key kbChar w'; REPLY+=" $RF"; ck "... Write mine then" "1[] none 0 $MF"
ses 'key kbChar w'; ck "Write mine" "1[] none 0 $MR $MF"
ses 'key kbChar t'; ck "Take the other one" "1[] none 0 A,a,/a S{ B,,/b } C,,/c Other,o,/o $OF"
ses "$esc"; ck "Esc" "1[] changed 1 $MR $OF"
ses; ck "the end of input in the question" "1[] changed 1 $MR $OF"
file "${L[@]}"; eds "$dn" 'run oth' "$esc" "$yes" ; REPLY+=" $RL $RF"; ck "Cancel in the box: nothing is asked about the other one" "1[] none 0 A,a,/a S{ B,,/b } C,,/c $OF"
eds "$ok"; REPLY="$RL"; ck "... the next menu shows it" 'A,a,/a S{ B,,/b } C,,/c Other,o,/o'
t() { rm -- "$TMP/list"; }
file "${L[@]}"; eds "$dn" 'run t' "$ok" 'run cap' "$q"; REPLY+=" $RL $([[ -e $TMP/list ]] || echo none)"; ck "the file is gone: Enter is Cancel" "1[] missing 1 $MR none"
said 0; ck "... the question" 'Bookmarks|The file with the list is gone.;After Cancel the list is kept for;this session only.;Write mine   Cancel;'
eds "$ok" 'key kbChar w'; REPLY+=" $RF"; ck "... Write mine" "1[] none 0 $MF"
file "${L[@]}"
fr() { m.delete; }
ed "$dn" 'run oth' "$ok" 'run fr' 'key kbChar w' 2>/dev/null; x=$REPLY; inf; file "${L[@]}"; REPLY="$x $RF"; ck "the program frees the list in the question: nothing is written" "1[] $OF"

file "${L[@]}"; m.Load; rm -- "$TMP/list"
gone() { REPLY+=" $RL $([[ -e $TMP/list ]] || echo none)"; }
eds "$esc"; gone; ck "gone, seen by the menu, nothing changed: Esc" "1[] missing 0 A,a,/a S{ B,,/b } C,,/c none"
eds "$ok" 'run cap' "$q"; gone; ck "... OK asks all the same; Enter is Cancel" "1[] missing 0 A,a,/a S{ B,,/b } C,,/c none"
said 0; ck "... the question" 'Bookmarks|The file with the list is gone.;After Cancel the list is kept for;this session only.;Write mine   Cancel;'
eds "$dn" "$up" "$ok" 'key kbChar w'; REPLY+=" $RF"; ck "... after a move there and back too; Write mine: the list is a file again" "1[] none 0 $F0"
m.Load; rm -- "$TMP/list"
bk() { other "$TMP/list" 'o.Add /o Other o'; }
eds 'run bk' "$ok" 'run cap' "$q"; REPLY+=" $RL $RF${#CAP[@]}"; ck "... it is there again meanwhile, nothing changed here: nothing to ask" "1[] changed 0 A,a,/a S{ B,,/b } C,,/c item=Other|letter=o|value=/o|0"
file; rm -- "$TMP/list"
eds "$ok" 'run cap'; REPLY+="${#CAP[@]} $([[ -e $TMP/list ]] || echo none)"; ck "there has never been one: OK writes and asks nothing" '1[] missing 00 none'

kt_test_section "014: a list that has not been shown"
QN='Bookmarks|The file holds a list that was not;shown here. Write mine replaces it,;taking it drops your changes. After;Cancel they hold for this session.;Write mine   Take the other one;Cancel;'
N=('key kbIns' "$q" 'text N' 'key kbTab' 'key kbTab' 'text /n' "$q")
late() { printf '%s\n' "$HEAD" "${L[@]}" > "$TMP/list"; }
file; rm -- "$TMP/list"
eds "${N[@]}" 'run late' "$ok" 'run cap' "$q"; REPLY+=" $RL $RF"; ck "it came after the menu was opened: a question, Enter is Cancel" "1[] changed 1 N,,/n $F0"
said 0; ck "... that says so" "$QN"
eds "$ok" 'key kbChar t'; REPLY+=" $RL"; ck "... Take the other one" "1[] none 0 A,a,/a S{ B,,/b } C,,/c"
file; printf 'text\n' > "$TMP/list"
eds 'run cap' "$q" 'run cap' "${N[@]}" 'run late' "$ok" 'run cap' "$q"; REPLY+=" $RL $RF"; ck "the file was no list then: the same" "1[] changed 1 N,,/n $F0"
said 2; ck "... the question" "$QN"
said 0; ck "... and before the box opens it is said that there is no list to be had" 'Bookmarks|The file holds something else, no;list of bookmarks.;OK;'
said 1; REPLY=${REPLY%%|*}; ck "... then it opens" 'Edit the list'
{ printf '%s\n' "$HEAD" item=Big value=/b; printf '#%.0s\n' {1..4100}; } > "$TMP/list"; m.delete; TBookmarks.new m "$TMP/list"; b4
eds 'run cap' "$q" 'run cap' "$ok"; cmp -s -- "$TMP/list" "$TMP/list0" || REPLY+=" $RF"; ck "a file that is too long: OK without a change leaves it" '1[] toolong 0'
said 0; ck "... it is said that not all of it is there" 'Bookmarks|The file is too long. Only its;beginning is shown, and no change;can be written.;OK;'
eds "$q" "${N[@]}" "$ok" 'run cap' "$q"; cmp -s -- "$TMP/list" "$TMP/list0" || REPLY+=" $RF"; ck "... a change is not written" '1[] toolong 1'
said 0; ck "... said" 'Bookmarks|The list or its file is too long.;Your changes hold for this session;only.;OK;'

kt_test_section "014: what cannot be written"
file "${L[@]}"; __FV_BK_FAILMV=1
eds "$dn" "$ok" 'run cap' "$q"; REPLY+=" $RL $RF"; ck "a write that fails: the changes are kept in memory" "1[] write 1 $MR $F0"
said 0; ck "... said" 'Bookmarks|The file could not be written.;Your changes hold for this session;only.;OK;'
__FV_BK_FAILMV=''
st; a=$ST; eds "$dn" 'key kbDel' "$esc" "$yes"; st; REPLY=$([[ $ST == "$a" ]] && echo same); ck "... Cancel leaves them, and that they are not in the file" same
eds "$dn" "$up" "$ok"; REPLY+=" $RF"; ck "... OK writes them, also without a new change" "1[] none 0 $MF"
file "${L[@]}"; m.delete; TBookmarks.new m "$TMP/list" readonly
eds "$dn" "$ok" 'run cap' "$q"; REPLY+=" $RL $RF"; ck "readonly" "1[] readonly 1 $MR $F0"
m.delete; TBookmarks.new m ''
ed 'key kbIns' "$q" 'text N' 'key kbAltP' 'key kbTab' 'key kbTab' 'text /n' "$q" "$ok" 'run cap' "$q"; said 0; REPLY=${REPLY#*|}; ck "no file at all" 'There is no file for the list.;Your changes hold for this session;only.;OK;'
REPLY=$RL; ck "... kept" 'N,,/n'

kt_test_section "014: files that an editor has made"
l=() e=() x='' y=''; for (( i = 1; i <= 9; i++ )); do l+=("sub=L$i"); e+=(end=); x+="L$i{ " y+=' }'; done
file "${l[@]}" item=Deep value=/deep "${e[@]}" item=Z value=/z
eds 'key kbEnd' 'key kbUp' "$q" 'run cap' 'text New' "$q" "$ok"; REPLY+=" $RL"; ck "nine levels: the deepest one can be seen and changed" "1[] none 0 ${x}New,,/deep$y Z,,/z"
eds 'key kbEnd' 'key kbUp' "$dn" "$ok"; REPLY+=" $RL"; ck "... and moved" "1[] none 0 ${x}} New,,/deep${y# \}} Z,,/z"
eds 'key kbEnd' 'key kbUp' 'key kbUp' 'key kbIns' 'key kbChar s' 'text T' "$q" 'run cap' "$q" "$esc"; x=$REPLY; said 0; REPLY="$x ${REPLY#*|}"; ck "... a submenu in the ninth: said" '1[] full 0 No more than 8 submenus, one in;the other.;OK;'
file "${two[@]}"; eds 'key kbDown' 'key kbDown' 'key kbDown' "$dn" "$dn" "$up" "$ok"; ck "a text after line= : its record moves" '1[] none 0'
REPLY=$RF; ck "... with the text" '# head|item=A|letter=a|value=/a|letter=z|#s|sub=S|letter=s|#t|sub=T|x=1|#e|end=|line= text|item=B|value=/b|#f|end=|item=C|value=/c|# tail|'
numbered 600; b4
eds 'run po' 'key kbEnd' 'run po' "$ok"; cmp -s -- "$TMP/list" "$TMP/list0" || REPLY+=' other'; REPLY+=" $PO"; ck "600 records: all are there" '1[] none 0 Item 0;Item 599;'
eds 'key kbEnd' "$q" 'text last' "$q" "$up" "$up" 'key kbHome' 'key kbDel' 'key kbIns' 'run cap' "$q" "$ok"; m.List a; REPLY+=" $RESULT ${a[596 * 4 + 1]} ${a[598 * 4 + 1]}"; ck "... changed, moved, deleted; saved whole" '1[] none 0 599 last Item 598'
said 0; ck "... no new one: said before anything is asked" 'Bookmarks|The list is full: 500 records.;OK;'
numbered 499
eds 'key kbIns' 'key kbChar s' 'text T' "$q" 'run cap' "$q" 'key kbIns' 'key kbChar p' 'key kbIns' 'run cap' "$q" "$ok"; m.List a; said 0; x=$REPLY; said 1; REPLY="$RESULT ${a[4]} $x $REPLY"; ck "499: a submenu needs two, a separator is the last one" '500 line Bookmarks|The list is full: 500 records.;OK; Bookmarks|The list is full: 500 records.;OK;'

kt_test_log "014_ListSave.sh completed"
