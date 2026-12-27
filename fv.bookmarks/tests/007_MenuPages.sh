#!/usr/bin/env bash
# 007_MenuPages.sh - Execute's pages and texts (plan §5): lists of 0, 1, 60 and 500
# bookmarks on 80x24 and 40x12, walked page by page down and up: one highlight on
# every screen, each bookmark on exactly one page and in order, the frame whole; the
# room of a page; separators at page edges in lists made at random; letters and
# submenus of other pages; titles that are too wide, wide, broken or empty.

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fvb_menulib.sh"
fvbm_init "$(basename "$0" .sh)" "$@"
fvbm_app
AT=(3 1 /v t)
FIX='Add this place...   Ins;Edit the list...   F4;'

# check of all captures: one popup's box whole on the screen, one highlight, no
# separator beside another, at the top or at the end. PAGES = the boxes
pages() {
    local i r
    BAD='' PAGES=()
    for i in "${!CAP[@]}"; do
        box "$i"
        PAGES[i]=$REPLY
        [[ -n $REPLY && -n ${HL[i]} && ${HL[i]} != *';'* ]] || BAD+=" capture $i: highlight [${HL[i]}]"
        r=${CAP[i]}
        [[ $r == *' ┌'*'┐ '*' └'*'┘ '* ]] || BAD+=" capture $i: the frame"
        r=";$REPLY"
        [[ $r != *';-;-;'* && $r != ';-;'* && $r != *';-;' && $r != *'Back...   PgUp;-;'* && $r != *';-;More...'* ]] || BAD+=" capture $i: $REPLY"
        [[ $REPLY == *"${HL[i]};"* ]] || BAD+=" capture $i: [${HL[i]}] is no item"
    done
}
# walk N — m's list of N items, all pages by PgDn and back by PgUp; checks them
# against the list; ROOM = the bookmarks of each page
walk() {
    local i j w='' g='' k=0 up h
    local -a sp=('run cap')
    numbered "$1"
    i="${FV_DESKTOP}_data[SizeY]"; j=$(( ${!i} - 2 ))   # (the rows in the frame)
    if (( $1 + 2 + ($1 > 0) > j )); then k=$(( ($1 - (j - 4) + (j - 2) - 1) / (j - 2) )); fi
    if (( k > 1 && ($1 - (j - 4)) % (j - 2) == 1 )); then k=$(( k - 1 )); fi
    for (( i = 0; i < k; i++ )); do sp+=('key kbPgDn' 'run cap'); done
    sp+=('key kbPgDn' 'run cap')
    for (( i = 0; i < k; i++ )); do sp+=('key kbPgUp' 'run cap'); done
    run_menu "${sp[@]}" 'key kbPgUp' 'run cap' 'key kbEsc'
    ANS=$REPLY
    pages
    [[ $ANS == '1[]' ]] || BAD+=" answer $ANS"
    for (( i = 0; i < $1; i++ )); do w+="Item $i;"; done
    ROOM=''
    for (( i = 0; i <= k; i++ )); do
        h=${PAGES[i]}
        h=${h#'Back...   PgUp;'} h=${h/"$FIX"/} h=${h%'-;'} h=${h%'More...   PgDn;'}
        g+=$h
        h=${h//[!;]/}; ROOM+=" ${#h}"
        # (the first bookmark of a page is highlighted; on the way back the last one)
        if (( $1 )); then
            h=${PAGES[i]#'Back...   PgUp;'}; [[ ${HL[i]} == "${h%%;*}" ]] || BAD+=" page $i starts at ${HL[i]}"
        fi
        up=$(( 2 * k + 1 - i ))
        [[ ${PAGES[up]} == "${PAGES[i]}" ]] || BAD+=" page $i back: ${PAGES[up]}"
        if (( i < k )); then h=${PAGES[i]%'More...'*}; h=${h%;}; [[ ${HL[up]} == "${h##*;}" ]] || BAD+=" page $i back at ${HL[up]}"; fi
    done
    # (PgDn on the last page and PgUp on the first one do nothing)
    [[ ${HL[k + 1]} == "${HL[k]}" && ${HL[2 * k + 2]} == "${HL[2 * k + 1]}" ]] || BAD+=" past the end"
    # (ROOM of the last page counts nothing of the fixed part)
    [[ $g == "$w" ]] || BAD+=" items [${g:0:300}]"
    NP=$(( k + 1 ))
}

kt_test_section "007: 0, 1, 60, 500 bookmarks"
for s in '80 24' '40 12'; do
    fvbm_app $s
    for n in 0 1 60 500; do
        walk "$n"
        REPLY="$BAD"; ck "$n on $s: $NP pages, one highlight on each, every bookmark once" ''
        if (( n == 60 )); then
            case $s in
                80*) REPLY=$NP$ROOM; ck "... the room on 80x24" '4 17 19 19 5' ;;
                40*) REPLY="$NP${ROOM:0:8}"; ck "... 4 on the first page of 40x12, then 6 (plan)" '11 4 6 6 6' ;;
            esac
        fi
    done
done
# (40x12: 8 rows in the frame; the last page has no More, the only one no Back)
for n in 5 6 11 12; do
    numbered "$n"; run_menu 'run cap' 'key kbPgDn' 'run cap' 'key kbPgDn' 'run cap' 'key kbEsc'; pages; REPLY="$REPLY$BAD"
    # (the page after the second one: the same, when there are two)
    i=0; if [[ ${PAGES[1]} == "${PAGES[2]}" ]]; then i=1; fi
    case $n in
        5) w="Item 0;Item 1;Item 2;Item 3;Item 4;-;$FIX" ;;
        *) w="Item 0;Item 1;Item 2;Item 3;More...   PgDn;-;$FIX" ;;
    esac
    REPLY="${PAGES[0]} $i ${PAGES[2]##*Item }"
    if (( n == 5 )); then ck "5 on 40x12: one page" "$w 1 4;-;$FIX"
    elif (( n == 12 )); then ck "12 on 40x12: three pages" "$w 0 11;"
    else ck "$n on 40x12: two pages, the second one full to the last row" "$w 1 $(( n - 1 ));"; fi
done
numbered 500
run_menu 'key kbDown' 'key kbDown' 'key kbDown' 'key kbDown' 'key kbEnter' 'key kbEnd' 'key kbEnter' 'key kbDown' 'key kbEnter'; ck "More... by Enter, twice, then the second item there" '0[/v11]'
run_menu 'key kbPgDn' 'key kbUp' 'key kbEnter' 'key kbEnter'; ck "Back... by Enter: the last bookmark of the page before" '0[/v3]'
run_menu 'key kbPgDn' 'key kbPgDn' 'key kbLeft'; ck "Left on another page closes the menu" '1[]'

kt_test_section "007: letters and submenus on other pages"
L=()
for (( i = 0; i < 60; i++ )); do L+=("item=Item $i" "value=/v$i"); done
# (records: 60 items, then a submenu with 30, then more)
L+=(sub=Far letter=f)
for (( i = 0; i < 30; i++ )); do L+=("item=Sub $i"); if (( i == 28 )); then L+=(letter=q); fi; L+=("value=/s$i"); done
L+=(end= item=K letter=k value=/k item=Ka $'letter=\xd0\xbb' value=/cyr item=K2 letter=k value=/k2)
file "${L[@]}"
run_menu 'key kbChar k'; ck "a letter on another page, the first of two" '0[/k]'
run_menu $'key kbChar \xd0\xbb'; ck "typed in another layout: the character on a later record is before the key's place" '0[/cyr]'
file "${L[@]/$'letter=\xd0\xbb'/letter=z}"
run_menu $'key kbChar \xd0\xbb'; ck "... without it the key's place, on another page" '0[/k]'
run_menu 'key kbAltK k'; ck "Alt+letter too" '0[/k]'
run_menu 'key kbChar f' 'run cap' 'key kbLeft' 'run cap' 'key kbRight' 'key kbChar Q'; ck "a submenu on another page, by its letter; in it a letter of another page" '0[/s28]'
REPLY="${HL[0]}|${HL[1]}"; ck "... the page with it is shown, it is highlighted" 'Sub 0;f  Far|f  Far   >'
# (it is on the last one)
s=(); for (( i = 0; i < 12; i++ )); do s+=('key kbPgDn'); done
run_menu "${s[@]}" 'key kbChar f' 'key kbLeft' 'run cap' 'key kbEsc'; REPLY+=" ${HL[0]}"; ck "... also when that page is on the screen" '1[] f  Far   >'
run_menu 'key kbPgDn' 'key kbChar f' 'key kbPgDn' 'key kbPgDn' 'key kbEsc' 'key kbUp' 'key kbEnter'; ck "a paged submenu closed by one Esc" '0[/v59]'
run_menu 'key kbChar f' 'key kbPgDn' 'run cap' 'key kbF10'; REPLY="$REPLY ${CAP[0]//[!│]/}"; REPLY=${REPLY:0:3}; ck "F10 on its second page" '1[]'

numbered 60
t() { dclick 'More...'; }
run_menu 'run t' 'run cap' 'key kbF10'; REPLY+=" ${HL[0]}"; ck "a double click on More... turns one page and chooses nothing" '1[] Item 4'
t() { dclick 'Back...'; }
run_menu 'key kbPgDn' 'run t' 'run cap' 'key kbF10'; REPLY+=" ${HL[0]}"; ck "... on Back... too" '1[] Item 3'

kt_test_section "007: lists made at random"
fvbm_app 40 12
RANDOM=4711
bad='' runs=0
for (( r = 0; r < 12; r++ )); do
    L=() w=''
    for (( i = 0; i < 26; i++ )); do
        case $(( RANDOM % 8 )) in
            0|1|2) L+=(line=) ;;
            3) L+=(sub=S$i item=no value=/n line= sub=T end= end=); w+="S$i   >;" ;;
            4) L+=("item=novalue") ;;
            *) L+=("item=I$i" "value=/$i"); w+="I$i;" ;;
        esac
    done
    file "${L[@]}"
    s=()
    for (( i = 0; i < 6; i++ )); do s+=('run cap' 'key kbPgDn'); done
    run_menu "${s[@]}" 'key kbEsc'
    a=$REPLY; pages
    g=''
    for (( i = 0; i < ${#PAGES[@]}; i++ )); do
        if (( i )) && [[ ${PAGES[i]} == "${PAGES[i - 1]}" ]]; then continue; fi
        h=";${PAGES[i]}"; h=${h/"$FIX"/} h=${h//';-;'/;} h=${h//';-;'/;} h=${h/'Back...   PgUp;'/} h=${h/'More...   PgDn;'/}
        g+=${h#;} runs=$(( runs + 1 ))
    done
    [[ $a == '1[]' && -z $BAD && $g == "$w" ]] || bad+=" list $r: $a$BAD [$g] want [$w]"
done
REPLY="$bad"; ck "12 lists, $runs pages on 40x12: every item once, no separator at an edge or beside another" ''
file item=a value=/a line= item=b value=/b item=c value=/c item=d value=/d item=e value=/e item=f value=/f
run_menu 'run cap' 'key kbPgDn' 'run cap' 'key kbEsc'; pages; REPLY="${PAGES[0]}|${PAGES[1]}$BAD"
ck "a separator inside a page counts as a row" "a;-;b;c;More...   PgDn;-;$FIX|Back...   PgUp;d;e;f;"
file item=a value=/a item=b value=/b item=c value=/c line= item=d value=/d line= item=e value=/e
run_menu 'run cap' 'key kbPgDn' 'run cap' 'key kbEsc'; pages; REPLY="${PAGES[0]}|${PAGES[1]}$BAD"
ck "... at the end of one it is left out" "a;b;c;More...   PgDn;-;$FIX|Back...   PgUp;d;-;e;"
file item=a value=/a item=b value=/b item=c value=/c item=d value=/d line= item=e value=/e
run_menu 'run cap' 'key kbPgDn' 'run cap' 'key kbEsc'; pages; REPLY="${PAGES[1]}$BAD"
ck "... at the top of one too" "Back...   PgUp;e;"

kt_test_section "007: texts"
# the row of the first item as it stands on the screen
row() { REPLY=${CAP[0]#*' ┌'} REPLY=${REPLY#*|} REPLY=${REPLY%%|*}; }
for w in 40 80; do
    if (( w == 80 )); then fvbm_app; fi
    printf -v a '%*s' "$(( w - 10 ))" ''; a=${a// /x}
    file "item=$a" letter=l value=/a sub=S end=
    AT=(0 0 /v t)
    run_menu 'run cap' 'key kbEnter'; row; ck "a title of $(( w - 10 )) cells on $w columns: whole, the frame touches both sides" " │ l  $a  │ "
    file "item=${a}y" letter=l value=/a
    run_menu 'run cap' 'key kbEnter'; row; k=$(( (w - 10) / 2 ))
    ck "one cell more: cut in the middle" " │ l  ${a:0:k}…${a:0:w - 12 - k}y  │ "
    file "sub=${a:4}" letter=s item=x value=/x end=
    run_menu 'run cap' 'key kbEsc'; row; ck "a submenu's title of $(( w - 14 )) cells" " │ s  ${a:4}    > │ "
    file "sub=${a:3}" item=x value=/x end= "item=" "value=/$a$a$a"
    run_menu 'run cap' 'key kbEsc'; row; ck "one more" " │    ${a:0:k - 2}…${a:0:w - 15 - (k - 2)}    > │ "
    REPLY=${CAP[0]//[!…]/}; ck "a value in place of a title is cut too" '……'
done
W=$'\xe4\xb8\xad'
fvbm_app 40 12
file "item=$W$W$W$W$W$W$W$W$W$W$W$W$W$W$W" value=/a "item=x$W$W$W$W$W$W$W$W$W$W$W$W$W${W}y" value=/b "item=$W$W$W$W$W$W$W$W$W$W$W$W$W$W${W}y" value=/c "item=$W$W$W$W$W$W$W$W$W$W$W$W$W$W$W$W" value=/d
run_menu 'run cap' 'key kbEnter'
ck "wide characters: 30 cells fit" '0[/a]'
row; ck "... whole" " │    $W$W$W$W$W$W$W$W$W$W$W$W$W$W$W  │ "
box 0; REPLY=${REPLY#*;}; ck "31 and 32 cells: cut, 30 and 29 cells are left, no half of a character" "x$W$W$W$W$W$W$W$W$W$W$W$W$W${W}y;$W$W$W$W$W$W$W…$W$W$W$W$W$W${W}y;$W$W$W$W$W$W$W…$W$W$W$W$W$W$W;-;$FIX"
file $'item=a\x01b%09c%0Ad%0De\x7ff' value=/a $'item=\xff\xc3(\xe2\x82' value=/b $'item=\xc2\x85\xe2\x80\xaeR\xe2\x80\x8b\xef\xbb\xbfz' value=/c \
    $'item=\xcc\x81e\xcc\x81' value=/d $'item=a\xd8\x9cb\xe2\x81\xa0c\xe2\x81\xa9\xd8\xa8' value=/e
run_menu 'run cap' 'key kbEsc'; box 0
ck "control characters, broken UTF-8, characters without a cell or that turn the line: ?, an accent stays on its letter" $'a?b?c?d?e?f;??(?;??R??z;?e\xcc\x81;a?b?c?\xd8\xa8;-;'"$FIX"
file 'item=~a~~b~' value=/a 'item=~' 'letter=x' value=/b 'sub=~~~' end= 'item=' 'value=~/~x~'
run_menu 'run cap' 'key kbDown' 'key kbEnter'; ck "tildes" '0[/b]'
box 0; ck "... all of them are drawn" "~a~~b~;x  ~;~~~   >;~/~x~;-;$FIX"
printf -v a '%*s' 16000 ''; a=${a// /z}
file "item=$a" value=/a "item=${a//zz/$'\xd0\xb6'}" value=/b
t0=${EPOCHREALTIME//[!0-9]/}
run_menu 'run cap' 'key kbEnter'; t0=$(( (${EPOCHREALTIME//[!0-9]/} - t0) / 1000 ))
box 0; REPLY="${REPLY:0:4}"; ck "titles of 16000 bytes ($t0 ms)" zzzz
file item=x value=/a; m.noun = 'a very long noun that does not fit, by far, on 40 columns'
run_menu 'run cap' 'key kbEnter'; row; REPLY=${CAP[0]}; [[ $REPLY == *'Add this a very…lumns...    Ins'* ]] && REPLY=yes; ck "a long noun is cut" yes
fvbm_app 80 24
FV_VIDEO_ASCII=1; fvw_full app
file "item=$W Folder" $'letter=\xd0\xb6' value=/a sub=S end=
run_menu 'run cap' $'key kbChar \xd0\xb6'; ck "in ASCII mode a Cyrillic letter is still a letter" '0[/a]'
FV_VIDEO_ASCII=0

kt_test_section "007: owners smaller than the least screen"
fvbm_app 30 7
numbered 9
run_menu 'key kbPgDn' 'key kbPgDn' 'key kbEnter'; ck "30x7: it still pages and answers" '0[/v3]'
fvbm_app 12 4
run_menu 'key kbEnter'; ck "12x4: something can still be chosen, nothing is left" '0[/v0]'

kt_test_log "007_MenuPages.sh completed"
