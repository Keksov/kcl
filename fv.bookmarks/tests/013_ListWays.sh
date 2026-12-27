#!/usr/bin/env bash
# 013_ListWays.sh - `Edit the list...`: Cancel after each kind of change (the records, the
# fields and the kept lines are as before, byte for byte), every way out of the box and of
# those over it, what the program does meanwhile, sizes. After each run (run_menu) the screen
# is a full repaint's, the event source the old one, and no name is left.

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fvb_menulib.sh"
fvbm_init "$(basename "$0" .sh)" "$@"
fvbm_app 40 12

dn='key kbCtrlDown' up='key kbCtrlUp'
LL=(item=A value=/a sub=S item=B value=/b end= item=C value=/c)
F0='A,,/a S{ B,,/b } C,,/c'
n=('key kbIns' "$q" 'text N' 'key kbAltL l' 'text n' 'key kbTab' 'text /n' "$q" 'run po')

kt_test_section "013: Cancel"
# keep WHAT SPEC... — these changes, then Esc and Yes: all is as it was, for a list that is
# in the file and for one that is not
KL=('# head' x=1 '# c1' item=A x=2 letter=a value=/a letter=second '' '# c2' 'sub=S more' y=1 '#c3' item=B value=/b 'line= text' '#c4' end= item=C 'value=%25' '# tail')
keep() {
    local e='' w=$1 b
    shift
    for b in 0 1; do
        { printf '%s\r\n' "$HEAD"; printf '%s\n' "${KL[@]}"; } > "$TMP/list"
        m.delete; TBookmarks.new m "$TMP/list"; m.Load
        if (( b )); then m.Change 0 Mine a /a; fi
        st; a=$ST; cp -- "$TMP/list" "$TMP/list0"
        ed "$@" 'run chk' "$esc" 'run cap' "$yes"
        st
        [[ $REPLY == '1[]' ]] || e+=" $REPLY"
        [[ $CHK == other ]] || e+=" not changed"
        said 0; [[ $REPLY == 'Bookmarks|Drop all that you have changed in;this list?;Yes   No;' ]] || e+=" [$REPLY]"
        [[ $ST == "$a" ]] || e+=" $b: $(diff <(printf '%s\n' "${a// [/$'\n'}") <(printf '%s\n' "${ST// [/$'\n'}"))"
        cmp -s -- "$TMP/list" "$TMP/list0" || e+=" the file"
    done
    kt_test_start "$w"
    if [[ -z $e ]]; then kt_test_pass ok; else kt_test_fail "$e"; fi
}
chk() { st; CHK=same; if [[ $ST != "$a" ]]; then CHK=other; fi; }
keep "after an edit" "$q" 'text Other' "$q"
keep "after a letter only" "$q" 'key kbTab' 'text z' "$q"
keep "after a value only" "$q" 'key kbTab' 'key kbTab' 'text z' "$q"
keep "after New" "${n[@]}"
keep "after a new submenu" 'key kbIns' 'key kbChar s' "$q"
keep "after a new separator" 'key kbIns' 'key kbChar p'
keep "after Delete: the lines that went with it are back too" 'key kbDel'
keep "after a submenu was deleted" 'key kbDown' 'key kbDel' "$yes"
keep "after a separator was deleted" 'key kbEnd' 'key kbUp' 'key kbDel'
keep "after all were" 'key kbDel' 'key kbDel' "$yes" 'key kbDel'
keep "after a move" "$dn"
keep "after all of it" 'key kbEnd' "$up" "$up" 'key kbHome' 'key kbDel' "${n[@]}" "$q" 'text Q' "$q"
file "${LL[@]}"; m.Load; st; a=$ST
ed "$dn" "$esc" "$q" 'run po' "$esc" "$esc" "$esc" "$yes"; st; REPLY="$PO $RL"; ck "the question: Enter and Esc are No, the box goes on" "A; $F0"
ed "$dn" "$dn" "$up" "$up" "$esc" "$q"; st; REPLY="${#FVA_Q[@]} $([[ $ST == "$a" ]] && echo same)"; ck "moved there and back: nothing to ask, and nothing is changed" '1 same'
ed "$q" "$q" 'key kbIns' "$esc" "$up" "$esc" "$q"; st; REPLY="${#FVA_Q[@]} $([[ $ST == "$a" ]] && echo same)"; ck "OK in the box without a change, a move that goes nowhere: the same" '1 same'
# (what differs may be one thing only)
asks() { m.Load; ed "$@" "$esc" 'run cap' "$yes"; said 0; REPLY=${REPLY%%;*}; }
Q1='Bookmarks|Drop all that you have changed in'
file '#a' line= '#b' line=; asks "$dn"; ck "asked too when only a comment has another place" "$Q1"
file line= x=1 line= x=2; asks "$dn"; ck "... a line that belongs to a record" "$Q1"
file item=; asks 'key kbDel' 'key kbIns' 'key kbChar p'; ck "... when only the kind is another" "$Q1"
file "${LL[@]}"; m.Load; rm -- "$TMP/list"
ed "$dn" "$esc" "$yes"; REPLY=$WHY; ck "reason is that of the menu again" missing
# (the program reads another session's list while the box is open)
file "${LL[@]}"; m.Load; st; a=$ST
rd() { other "$TMP/list" 'o.Load; o.Change 0 AA a /a; o.Save'; { printf '%s\n' "$HEAD" y=1 '#h'; tail -n +2 -- "$TMP/list"; printf '#t\n'; } > "$TMP/list3"; cp -- "$TMP/list3" "$TMP/list"; m.Load; }
run_menu 'key kbF4' "$dn" 'run rd' "$dn" "$q" 'key kbDel' 'run chk' "$esc" "$yes"; st; REPLY+=" $CHK"; [[ $ST == "$a" ]] || REPLY+=" $(diff <(printf '%s\n' "${a// [/$'\n'}") <(printf '%s\n' "${ST// [/$'\n'}"))"
ck "... all that is known of the file too, when the program has read it meanwhile" '1[] other'
file; rm -- "$TMP/list"; m.Load; st; a=$ST
sv() { m.Save; }
run_menu 'key kbF4' "${n[@]}" 'run sv' "$dn" 'key kbIns' 'key kbChar p' 'run chk' "$esc" "$yes"; st; REPLY+=" $CHK"; [[ $ST == "$a" ]] || REPLY+=" $(diff <(printf '%s\n' "${a// [/$'\n'}") <(printf '%s\n' "${ST// [/$'\n'}"))"
ck "... or has written the first one" '1[] other'

kt_test_section "013: every way out"
file "${LL[@]}"; m.Load; st; a=$ST
out() { st; [[ $ST == "$a" ]] || REPLY+=" $(diff <(printf '%s\n' "${a// [/$'\n'}") <(printf '%s\n' "${ST// [/$'\n'}"))"; }
for k in "$esc" 'key kbCtrlC'; do
    ed "$k" "$q"; REPLY+=${#FVA_Q[@]}; out; ck "$k without a change" '1[]1'
    ed "$dn" "$k" "$yes" "$q"; REPLY+=${#FVA_Q[@]}; out; ck "... after one" '1[]1'
done
t() { click Cancel; }; ed "$dn" 'run t' "$yes" "$q"; REPLY+=${#FVA_Q[@]}; out; ck "[Cancel]" '1[]1'
t() { click '■]'; }; ed "$dn" 'run t' "$yes" "$q"; REPLY+=${#FVA_Q[@]}; out; ck "the button on the frame" '1[]1'
ev() { REPLY+=${#FVA_Q[@]}; if (( ${#__FV_DR_PEND[@]} )); then fv.drivers.getEvent 0; REPLY+="$FV_EV_COMMAND$FV_EV_INFO"; fi; out; }
for k in 'fail 1' 'cmd cmFoo 5'; do
    w='1[]1'; if [[ $k == cmd* ]]; then w+=cmFoo5; fi
    ed "$k" "$q"; ev; ck "$k" "$w"
    ed "$dn" "$k" "$q"; ev; ck "... after a change: without OK nothing is taken, nobody is asked" "$w"
    ed "$dn" "$esc" "$k" "$q"; ev; ck "... in the question" "$w"
    ed "$dn" "$q" "$k" "$q"; ev; ck "... in the box of a bookmark" "$w"
    ed "$dn" 'key kbIns' "$k" "$q"; ev; ck "... in the question what is new" "$w"
done
kill_top() { local -n l=${FV_DESKTOP}_views; "${l[-1]}.delete"; }
under() { local -n l=${FV_DESKTOP}_views; "${l[-2]}.delete"; }
# (fv.views gives the next event to the box that is gone: a line on stderr)
ed "$dn" 'run kill_top' "$q" "$q" 2>/dev/null; REPLY+=${#FVA_Q[@]}; out; ck "the program frees the box: as Cancel" '1[]1'
ed "$dn" "$q" 'run under' 'text x' "$q" "$q"; REPLY+=${#FVA_Q[@]}; out; ck "... below the box of a bookmark" '1[]1'
fr() { m.delete; }
for k in "$q" "$q $q"; do
    ev=("$dn"); if [[ $k != "$q" ]]; then ev+=("$q"); fi
    run_menu 'key kbF4' "${ev[@]}" 'run fr' "$q" "$q" "$q"; x=$REPLY; file "${LL[@]}"; REPLY=$x; ck "it frees the instance$([[ $k == "$q" ]] || echo ' (a box over the list)'): all is closed" '1[]'
done
own() { m.Insert 0 item Own '' /own; }
ed 'run own' 'key kbDel' 'run cap' "$q" 'run cap' 'run po' "$esc" "$q"; said 0; REPLY+=" $PO$RL"; ck "it changes the list: said, nothing is done, the new list is shown" "Bookmarks|The list is another one meanwhile.;Nothing is done: look at it again.;OK; Own;Own,,/own $F0"
file "${LL[@]}"
ed "$q" 'text X' 'run own' "$q" "$q" "$esc"; REPLY=$RL; ck "... while a box is open over it" "Own,,/own $F0"
file "${LL[@]}"
ed 'key kbIns' "$q" 'text X' 'key kbTab' 'key kbTab' 'text /x' 'run own' "$q" 'run cap' "$q" "$esc"; said 0; REPLY="${REPLY%%;*} $RL"; ck "... the box of a new one" "Bookmarks|The list is another one meanwhile. Own,,/own $F0"
file "${LL[@]}"; TBookmarks.new m2 "$TMP/l2"; m2.Insert 0 item Inner '' /in; m2.Insert 1 sub IS
nest() { m2.Execute "$FV_DESKTOP" 1 1; SEEN+="$?[$RESULT]"; }
SEEN=''
ed "$dn" 'run nest' 'key kbF4' 'key kbCtrlDown' 'resize 60 20' 'run cap' "$esc" "$yes" 'run cap' "$dn" "$ok" ; fvbm_app
said 0; x=$REPLY; said 1; REPLY="$SEEN $x $REPLY $RL"; ck "it opens another list over ours: both are whole" '1[] Edit the list|IS >   ▲;Inner   ▓;▓;▓;▓;▓;▓;▓;▓;▼;Edit   New   Delete;Up   Down   OK   Cancel; Edit the list|S >   ▲;A   ▓;B   ▓;C   ▓;▓;▓;▓;▓;▓;▼;Edit   New   Delete;Up   Down   OK   Cancel; S{ B,,/b A,,/a } C,,/c'
m2.delete
gone() { app.delete; }
file "${LL[@]}"; m.Load; st; a=$ST; D=$FV_DESKTOP
fva_events 'key kbF4' "$dn" "$q" 'run gone' "$q"
m.Execute "$D" 1 1 /v t 2>/dev/null; REPLY="$?$RESULT$(names)"; __FV_VW_EOF=0; out; ck "the owner goes away with the program" 1

# (an application whose name is a reserved one, as kfm's: its views' names begin with __fv)
fv.views._newReserved '' rsv TApplication; rsv=$RESULT
fv.app._firstPaint "$rsv"; __FV_AP_SHOWN=1
file "${LL[@]}"; CAP=()
fva_events 'key kbF4' 'run cap' 'key kbDown' 'key kbDown' 'run po' 'key kbDel' "$ok"; PO=''
m.Execute "$FV_DESKTOP" 0 0 /new New; dlg 0; nb; rows; REPLY="${REPLY#*|} $PO $RL"; __FV_VW_EOF=0
ck "an application with a reserved name: the list shows its rows, Del takes the highlighted one" 'Edit the list|A;S >;B;C;Edit   New   Delete;Up   Down   OK   Cancel; B; A,,/a S{ } C,,/c'
CAP=()
fva_events 'key kbIns' 'key kbAltS s' 'run cap' 'key kbDown' "$q" "$q"
m.Execute "$FV_DESKTOP" 0 0 /new New; dlg 0; nb; rows; REPLY="${REPLY#*|} $RL"; __FV_VW_EOF=0
ck "... the list of the submenus too" 'Submenu|(top level);S;OK   Cancel; A,,/a S{ New,n,/new } C,,/c'
"$rsv.delete"

kt_test_section "013: sizes"
fvbm_app
l=(); for (( i = 0; i < 40; i++ )); do l+=("item=Item $i" "value=/$i"); done; file "${l[@]}"
bz() { dlg "$1"; x=${REPLY%%|*}; REPLY=${REPLY#*|*|}; x+=" ${REPLY%%   *}"; [[ $REPLY == *';Edit   New   Delete;Up   Down   OK   Cancel;' ]] || x+=' buttons'; r+="$x;"; }
r=''
ed 'run cap' 'key kbEnd' 'key kbUp' 'key kbUp' 'run cap' 'resize 40 12' 'run cap' 'run po' 'resize 100 60' 'run cap' 'run po' "$dn" 'resize 40 12' "$q" 'resize 80 24' 'text X' "$q" 'resize 70 20' 'run po' 'run cap' "$ok"
for i in 0 1 2 3 4; do bz "$i"; done; REPLY="$r $PO"
ck "the box is as large as the desktop lets it; a resize keeps the highlighted row in sight" '5,0,70x23 Item 0;5,0,70x23 Item 23;0,0,40x11 Item 33;15,9,70x40 Item 6;0,0,70x19 Item 26; Item 37;Item 37;X;'
fvbm_app 40 12
printf -v long '%*s' 90 ''; long=${long// /0123456789}
l=(); for (( i = 1; i <= 8; i++ )); do l+=("sub=L$i $long" letter=l); done; l+=("item=I $long" letter=i value=/i "item=J$long" "line=$long"); for (( i = 0; i < 8; i++ )); do l+=(end=); done
file "${l[@]}"
ed 'key kbEnd' 'run cap' "$esc"; dlg 0; x=$REPLY
kt_test_start "long texts on the eighth level are cut, the marks stay"
if [[ $x == '0,1,40x10|Edit the list|l   L8 012'*…*'89 > ▲;i   I 01'*…*'89 ▒;J0'*…*'9 (no value) ■;-----   ▼;'* ]]; then kt_test_pass ok; else kt_test_fail "$x"; fi

kt_test_log "013_ListWays.sh completed"
