#!/usr/bin/env bash
# 028_Menu.sh - the F9 menu (stage 21), headless through fm_run with the unit
# loaded in this shell:
#   * F9 then Esc (from the bar and from a box, either panel active) leaves the
#     screen as it was, attributes and cursor included, with marks, a scrolled
#     list and text on the line; the bar over row 0 while it is open;
#   * Left and Right change their own panel only, whichever is active; the
#     stars at the next opening;
#   * every item reaches the function its key reaches (stubs); Copy, Insert
#     name, Quick search, the masks and the invert for real;
#   * F9, F10, Ctrl+C, Esc close the menu and kfm goes on; Quit quits; an F-key
#     in the open menu; a resize; the mouse; a dialog; hot letters, the boxes'
#     height, the version.

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fm_testlib.sh"
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fm_navlib.sh"
fm_init "$(basename "$0" .sh)" "$@"
fmn_init

TMP=$FVW_TMP
FIX=$TMP/fix OTHER=$TMP/other
names=(sub/ .hid z.c)
for (( i = 1; i <= 30; i++ )); do printf -v n 'f%02d' "$i"; names+=("$n"); done
fm_mk "$FIX" "${names[@]}"
fm_mk "$OTHER" o1 o2 .od os/
DIRS=("$FIX" "$OTHER")
K_ESC=raw:$'\e[27u'

# (a snapshot of the frames at each read of the menu (MSNAP) and of a box
# (BSNAP): the last one stays; RSZ: sizes the menu's first reads are answered
# with, as cmResizeApp, the ones after the first at any read (the resize
# closes the menu); INBOX: code run at the first read inside a box)
MSNAP='' BSNAP='' RSZ=() INBOX='' RSZGO=0
eval "t028_ge_$(declare -f fv.drivers.getEvent)"
fv.drivers.getEvent() {
    if [[ $__FV_FM_KM == menu ]]; then
        if [[ -n $MSNAP ]] && (( ! ${#__FV_DR_PEND[@]} )); then cp -- "$FVW_TMP/fm.out" "$MSNAP"; fi
        # (not on a read of a put-back event: GetEvent hands that one on as it is)
        if (( ${#RSZ[@]} && ! ${#__FV_DR_PEND[@]} )); then
            RSZGO=1
            FV_EV_WHAT=evCommand FV_EV_COMMAND=cmResizeApp FV_EV_ID=${RSZ[0]% *} FV_EV_INFO=${RSZ[0]#* }
            RSZ=("${RSZ[@]:1}")
            return 0
        fi
    elif (( RSZGO && ${#RSZ[@]} && ! ${#__FV_DR_PEND[@]} )); then
        FV_EV_WHAT=evCommand FV_EV_COMMAND=cmResizeApp FV_EV_ID=${RSZ[0]% *} FV_EV_INFO=${RSZ[0]#* }
        RSZ=("${RSZ[@]:1}")
        return 0
    elif [[ -n ${__FV_VW_TOPVIEW-} && ${__FV_VW_TOPVIEW-} != __fvfmapp ]]; then
        if [[ -n $BSNAP ]]; then cp -- "$FVW_TMP/fm.out" "$BSNAP"; fi
        if [[ -n $INBOX ]]; then local c=$INBOX; INBOX=''; eval "$c"; fi
    fi
    t028_ge_fv.drivers.getEvent "$@"
}
# snap FILE: its screen into FM_ROW (the run's screen is gone then)
snap() { fm_screen "$1" 80 24; }
# state: the line's text and the quick search, then the model
state() { fv.dialogs.getText "$__FV_FM_CMD"; printf '%s\0%s\0%s\0' "$RESULT" "$__FV_FM_QN" "$__FV_FM_QP" > "$1"; }

kt_test_section "028: F9 and Esc leave the screen as it was"
HK[kbF11]='fv.fm._mark 0 1 f03; fv.fm._focus 0 f28; HK[kbF11]=""'
go f11 raw:ab
G=$FM_GRID
r=$FM_RC
go f11 raw:ab f9 "$K_ESC"
a=$FM_GRID r+=$FM_RC
go f11 raw:ab f9 down down "$K_ESC"
b=$FM_GRID r+=$FM_RC
go f11 tab raw:ab
H=$FM_GRID
go f11 tab raw:ab f9 down "$K_ESC"
c=$FM_GRID r+=$FM_RC
kt_test_start "marks, a scrolled list, text on the line: F9 Esc from the bar, from a box, on the right panel: byte for byte (grid, attributes, cursor)"
if [[ $r == 0000 && -z $FM_ERR && $G == "$a" && $G == "$b" && $H == "$c" && $G != "$H" ]]; then kt_test_pass ok
else kt_test_fail "rc $r err [$FM_ERR] $([[ $G == "$a" ]]; echo $?)$([[ $G == "$b" ]]; echo $?)$([[ $H == "$c" ]]; echo $?)"; fi

MSNAP=$TMP/m
go f11 raw:ab f9
snap "$MSNAP"
kt_test_start "the open menu: the bar over row 0 (Left File Command Options Help Right), the panels not moved"
if [[ ${FM_ROW[0]} == ' Left  File  Command  Options  Help  Right '* && ${FM_ROW[23]} == *'9PullDn'* && ${FM_ROW[22]} == *'$ ab'* ]]; then kt_test_pass ok; else kt_test_fail "[${FM_ROW[0]}]"; fi
MSNAP=''

RSZ=('100 30' '80 24')
go f11 raw:ab f9
RSZ=() RSZGO=0
kt_test_start "a resize to 100x30 and back while the menu is open: the menu closes, nothing chosen, kfm goes on, the screen as before"
if [[ $FM_RC == 0 && -z $FM_ERR && $FM_GRID == "$G" ]]; then kt_test_pass ok; else kt_test_fail "rc $FM_RC err [$FM_ERR] same $([[ $FM_GRID == "$G" ]]; echo $?)"; fi

kt_test_section "028: Left and Right"
# set KEYS...: F9 KEYS for each word of letters
HK[kbF11]='' HK[kbF12]='dump "$TMP/d.1"; cp -- "$MSNAP" "$TMP/m.r"'
MSNAP=$TMP/m
set_() { SK=(); local w; for w; do SK+=(f9 "raw:$w"); done; }
set_ rb rx rr ri rd
go "${SK[@]}" f12
getd "$TMP/d.1"
s=${DUMP[10]}/${DUMP[11]}/${DUMP[12]}/${DUMP[13]}/${DUMP[14]}/${DUMP[15]}/${DUMP[16]}/${DUMP[17]}/${DUMP[20]}/${DUMP[21]}
kt_test_start "left active, Right's items (brief, extension, reverse, dirs first off, no dot files): the right panel only"
if [[ $FM_RC == 0 && $s == name/ext/0/1/1/0/full/brief/1/0 ]]; then kt_test_pass ok; else kt_test_fail "rc $FM_RC [$s]"; fi

set_ lb lt lr li ld
go tab "${SK[@]}" f12
getd "$TMP/d.1"
s=${DUMP[10]}/${DUMP[11]}/${DUMP[12]}/${DUMP[13]}/${DUMP[14]}/${DUMP[15]}/${DUMP[16]}/${DUMP[17]}/${DUMP[20]}/${DUMP[21]}
kt_test_start "right active, Left's items (brief, time, reverse, dirs first off, no dot files): the left panel only"
if [[ $FM_RC == 0 && $s == mtime/name/1/0/0/1/brief/full/0/1 ]]; then kt_test_pass ok; else kt_test_fail "rc $FM_RC [$s]"; fi

go f9 down raw:b f12
getd "$TMP/d.1"
a=${DUMP[16]}/${DUMP[17]} r=$FM_RC
go tab f9 down raw:b f12
getd "$TMP/d.1"
b=${DUMP[16]}/${DUMP[17]} r+=$FM_RC
kt_test_start "F9 opens on the active panel's side: Down, Brief list changes that panel"
if [[ $r == 00 && $a == brief/full && $b == full/brief ]]; then kt_test_pass ok; else kt_test_fail "rc $r left active [$a] right active [$b]"; fi

# stars_of KEYS...: the open box's starred items (FM_ROW) as one word
stars_of() {
    local y t s=''
    snap "$1"
    for (( y = 2; y < 18; y++ )); do
        t=${FM_ROW[y]}
        if [[ $t == *'* '* ]]; then t=${t#*'* '}; t=${t%% *}; s+=$t,; fi
    done
    REPLY=$s
}
set_ rb rs rr ri rd
go "${SK[@]}" f9 raw:r "$K_ESC" f12 f9 raw:l "$K_ESC"
stars_of "$TMP/m.r"
a=$REPLY
stars_of "$MSNAP"
b=$REPLY
kt_test_start "the next opening shows them: Right's Brief, Size, Reverse (dirs first and dot files off); Left's Full, Name, Folders, Show"
if [[ $a == 'Brief,Size,Reverse,' && $b == 'Full,Name,Folders,Show,' ]]; then kt_test_pass ok; else kt_test_fail "[$a] [$b]"; fi

# (the values back through the menu: each item carries its target; `unsorted`
# has Name's star)
set_ lb ls lr li ld lf ln lr li ld
HK[kbF11]='fv.fm._set 1 sort unsorted; HK[kbF11]=""'
go "${SK[@]}" f11 f12 f9 raw:r "$K_ESC"
getd "$TMP/d.1"
s=${DUMP[10]}/${DUMP[12]}/${DUMP[14]}/${DUMP[16]}/${DUMP[20]}/${DUMP[11]}
stars_of "$MSNAP"
kt_test_start "off and on again: each item sets its value; the right panel set unsorted: Name order has the star"
if [[ $FM_RC == 0 && $s == name/0/1/full/1/unsorted && $REPLY == 'Full,Name,Folders,Show,' ]]; then kt_test_pass ok; else kt_test_fail "rc $FM_RC [$s] [$REPLY]"; fi
MSNAP='' HK[kbF11]='' HK[kbF12]=''

kt_test_section "028: every item calls what its key calls"
# menu letters | the key's bytes (- none) | the call
CSX=$'\e[' TAB_=(
    "fv|$(printf '\eOR')|_open view"
    "fe|$(printf '\eOS')|_open edit"
    "fw|${CSX}1;2S|_open new"
    "fc|${CSX}15~|_copy "
    "fr|${CSX}17~|_copy mv"
    "fn|${CSX}17;2~|_copy ren"
    "ff|${CSX}18~|_mkdir "
    "fd|${CSX}19~|_delete "
    "fp|${CSX}20;3~|_unpack "
    "fh|-|_test "
    "fs|+|_sel 0 1"
    "fu|-|_sel 0 0"
    "fi|*|_sel 0 i"
    "ft|$(printf '\x0c')|_stats 0"
    "cw|$(printf '\x15')|_swap "
    "cq|$(printf '\x13')|_qs search"
    "cm|$(printf '\x0f')|screen "
    "ch|$(printf '\eh')|_recents 0 cmds"
    "cp|${CSX}1;3B|_recents 0 places"
    "cb|$(printf '\x04')|_books 0"
    "cn|$(printf '\x18p')|_names 0 p"
    "ck|$(printf '\x18t')|_names 0 t"
    "co|$(printf '\x18\x10')|_names 1 p"
    "ci|$(printf '\x18\x14')|_names 1 t"
    "hk|$(printf '\eOP')|_keys "
    "ha|-|_about "
    "ov|-|_sbox programs"
    "ld|$(printf '\e.')|_set 0 hid 0"
    "lg|$(printf '\x12')|_reread 0"
    "rg|-|_reread 1"
)
if [[ $OSTYPE == cygwin* || $OSTYPE == msys* ]]; then TAB_+=("lv|${CSX}1;3P|_drive 0" "rv|-|_drive 1"); fi
STUBS=(_open _copy _mkdir _delete _sel _stats _swap _recents _names _keys _about _set _reread _drive _qs _sbox _books _unpack _test)
for f in "${STUBS[@]}"; do eval "t028_o_$(declare -f "fv.fm.$f")"; eval "fv.fm.$f() { printf '%s %s\n' $f \"\$*\" >> \"\$TMP/log\"; }"; done
eval "t028_o_$(declare -f fv.app.showMainScreen)"
fv.app.showMainScreen() { printf 'screen %s\n' "$*" >> "$TMP/log"; }
# (the search: only its start is the action)
fv.fm._qs() { if [ "$FV_EV_KEY" = kbCtrlS ]; then printf '_qs search\n' >> "$TMP/log"; fi; }
mk_=() kk_=() wantm='' wantk=''
for row in "${TAB_[@]}"; do
    IFS='|' read -r m k w <<< "$row"
    mk_+=(f9 "raw:$m")
    wantm+=$w$'\n'
    if [[ $k != - ]]; then kk_+=("raw:$k"); wantk+=$w$'\n'; fi
done
: > "$TMP/log"
go "${mk_[@]}"
gm=$(< "$TMP/log")
r=$FM_RC
: > "$TMP/log"
go "${kk_[@]}"
gk=$(< "$TMP/log")
r+=$FM_RC
for f in "${STUBS[@]}"; do eval "$(declare -f "t028_o_fv.fm.$f" | sed '1s/^t028_o_//')"; done
eval "$(declare -f t028_o_fv.app.showMainScreen | sed '1s/^t028_o_//')"
kt_test_start "from the menu: each of the ${#TAB_[@]} items reaches its function with its words"
if [[ $r == 00 && $gm$'\n' == "$wantm" ]]; then kt_test_pass ok; else kt_test_fail "rc $r: $(diff <(printf '%s' "$wantm") <(printf '%s\n' "$gm") | head -20)"; fi
kt_test_start "from the keys: the same function with the same words"
if [[ $gk$'\n' == "$wantk" ]]; then kt_test_pass ok; else kt_test_fail "$(diff <(printf '%s' "$wantk") <(printf '%s\n' "$gk") | head -20)"; fi

kt_test_section "028: real runs"
BSNAP=$TMP/b
# (the box's title is on its frame)
title() { local y; snap "$BSNAP"; REPLY=''; for (( y = 0; y < 23; y++ )); do REPLY+=${FM_ROW[y]}'|'; done; }
rm -f -- "$BSNAP"
go down f9 raw:fc
title; a=$REPLY
rm -f -- "$BSNAP"
go down f9 f5
title; b=$REPLY
rm -f -- "$BSNAP"
go down f9 down f5
title; c=$REPLY
kt_test_start "Copy from the File menu, F5 on the open bar, F5 in an open box: the copy box"
if [[ $a == *'Copy '*Cancel* && $b == *'Copy '*Cancel* && $c == *'Copy '*Cancel* && $a == *'/other'* ]]; then kt_test_pass ok; else kt_test_fail "[${a:0:600}] [${b:0:100}]"; fi
HK[kbF12]='state "$TMP/s.1"; dump "$TMP/d.1"'
go down down raw:'xy' raw:$'\e[D' f9 raw:cn f12
{ read -r -d '' line; } < "$TMP/s.1"
kt_test_start "Insert name: the focused name at the cursor's place in the line"
if [[ $FM_RC == 0 && $line == 'x.hid y' ]]; then kt_test_pass ok; else kt_test_fail "rc $FM_RC [$line]"; fi
go f9 raw:cq raw:z f12
{ read -r -d '' line; read -r -d '' qn; read -r -d '' qp; } < "$TMP/s.1"
getd "$TMP/d.1"
kt_test_start "Quick search from the menu: the active panel's, the next letters are its"
if [[ $FM_RC == 0 && -z $line && $qn == 0 && $qp == z && ${DUMP[18]} == z.c ]]; then kt_test_pass ok; else kt_test_fail "rc $FM_RC [$line] [$qn] [$qp] [${DUMP[18]}]"; fi
go raw:ab f9 raw:fs enter f12
getd "$TMP/d.1"
m=${DUMP[8]}
go raw:ab f9 raw:fi f12
getd "$TMP/d.1"
n=${DUMP[8]}
kt_test_start "Select group and Invert from the menu work with text on the line: the files marked"
if [[ $m == *f01* && $m == *z.c* && $m != *sub* && $n == *f30* ]]; then kt_test_pass ok; else kt_test_fail "[$m] [$n]"; fi
go raw:$'\x13' raw:f f9 "$K_ESC" f12
{ read -r -d '' line; read -r -d '' qn; read -r -d '' qp; } < "$TMP/s.1"
kt_test_start "F9 ends a quick search first"
if [[ $FM_RC == 0 && -z $qn && -z $qp ]]; then kt_test_pass ok; else kt_test_fail "rc $FM_RC [$qn] [$qp]"; fi
BSNAP=''

kt_test_section "028: closing, quit"
go tab
H=$FM_GRID
go f9 f10 f9 down f10 f9 f9 f9 down f9 f9 ctrlc f9 down ctrlc tab
kt_test_start "F10, F9, Ctrl+C from the bar and from an open box close the whole menu and nothing else: kfm goes on (Tab, F10: rc 0), Ctrl+C counted twice"
if [[ $FM_RC == 0 && $FM_NCC == 2 && -z $FM_ERR && $FM_GRID == "$H" ]]; then kt_test_pass ok; else kt_test_fail "rc $FM_RC ncc $FM_NCC err [$FM_ERR] same $([[ $FM_GRID == "$H" ]]; echo $?)"; fi
fm_keys "$TMP/q.keys" f9 raw:fq tab
fm_run HOME=/nonexistent -- --fv-keys "$TMP/q.keys" "$FIX" "$OTHER"
kt_test_start "Quit in the File menu: rc 0, the Tab after it never read"
if [[ $FM_RC == 0 && ${FM_ROW[0]:0:1} == '╔' && -z $FM_ERR ]]; then kt_test_pass ok; else kt_test_fail "rc $FM_RC [${FM_ROW[0]}]"; fi

kt_test_section "028: the mouse, a dialog"
# (9PullDn on row 24; `Right` on the bar; `Brief list`, the box's 2nd item)
go f9 "$K_ESC"
x=${FM_ROW[23]%%9PullDn*}
go "click:$(( ${#x} + 3 )):24" click:39:1 click:45:4 f12
getd "$TMP/d.1"
kt_test_start "a click on 9PullDn, on Right, on Brief list: the right panel brief"
if [[ $FM_RC == 0 && ${DUMP[16]} == full && ${DUMP[17]} == brief ]]; then kt_test_pass ok; else kt_test_fail "rc $FM_RC [${DUMP[16]}] [${DUMP[17]}]"; fi
MSNAP=$TMP/m BSNAP=$TMP/b
rm -f -- "$MSNAP" "$BSNAP"
INBOX='fv.fm._menu; fv.fm._mcmd "$__FV_FM_APP" cmFmHelp; printf "%s\n" "${__FV_VW_TOPVIEW-}" > "$TMP/top"'
go f7 f9 f1 "$K_ESC"
title; a=$REPLY
kt_test_start "F9 and F1 while the F7 box is open, and the two commands called then: nothing (no menu, no key list)"
if [[ $FM_RC == 0 && -z $FM_ERR && ! -e $MSNAP && $(< "$TMP/top") != *fmhelp* && $a != *Keys* && $a != *' Left  File '* && $a == *'folder'* ]]; then kt_test_pass ok
else kt_test_fail "rc $FM_RC err [$FM_ERR] menu=$([[ -e $MSNAP ]]; echo $?) [${a:0:500}]"; fi
MSNAP='' BSNAP=''

kt_test_section "028: Ctrl+C closes every box (FM-D14), as Esc does"
# (KEYS…|NAME: the box is up (INBOX ran), Ctrl+C, F10: rc 0 = the box was gone, the panels as before, nothing made)
boxes=("f7|F7" "f8|F8" "f5|F5" "f6|F6" $'raw:\e[17;2~|Shift+F6' $'raw:\e[1;2S|Shift+F4' "raw:+|+" "raw:-|-" "f2|F2's message"
    "f7 raw:abc|F7 with a name typed" "f9 raw:h down enter|Help, About"
    "ctrl:d|the bookmarks" "ctrl:d f4|the bookmarks' list" "ctrl:d ins|a new bookmark")
if [[ $OSTYPE == cygwin* || $OSTYPE == msys* ]]; then boxes+=("altf1|the drive list"); fi
export EDITOR=true
go down down
H=$FM_GRID bad=''
for b in "${boxes[@]}"; do
    rm -f -- "$TMP/up"
    INBOX=': > "$TMP/up"'
    k=()
    read -ra k <<< "${b%|*}"
    go down down "${k[@]}" ctrlc
    if ! [[ $FM_RC == 0 && $FM_NCC == 0 && -z $FM_ERR && -e $TMP/up && $FM_GRID == "$H" && ! -e $FIX/abc ]]; then
        bad+=" ${b#*|}(rc $FM_RC ncc $FM_NCC up $([[ -e $TMP/up ]]; echo $?) same $([[ $FM_GRID == "$H" ]]; echo $?) [$FM_ERR])"
    fi
done
INBOX=''
unset EDITOR
kt_test_start "F5-F8, Shift+F4, Shift+F6, + and -, the messages, the bookmarks (and the drive list): Ctrl+C closes the box, kfm goes on, nothing done (${#boxes[@]} boxes)"
if [[ -z $bad ]]; then kt_test_pass ok; else kt_test_fail "$bad"; fi

kt_test_section "028: the list"
__FV_FM_SORT=(name name) __FV_FM_REV=(0 0) __FV_FM_DF=(1 1) __FV_FM_HID=(1 1) __FV_FM_MODE=(full full)
ost=$OSTYPE
OSTYPE=msys
__fvm_l=()
fv.fm._mlist
OSTYPE=$ost
# (the words: item TEXT PARAM KEY CMD HELPCTX | sub TEXT | line | end)
letters='' top='' dup='' h=2 max=0 i=0 lv=0
while (( i < ${#__fvm_l[@]} )); do
    case ${__fvm_l[i]} in
        item|sub)
            t=${__fvm_l[i + 1]} t=${t#*\~} t=${t:0:1} t=${t,,}
            if [[ ${__fvm_l[i]} == sub ]]; then
                [[ $top != *$t* ]] || dup+=" top:$t"
                top+=$t lv=1 letters='' h=2 i=$(( i + 2 ))
            else
                [[ $letters != *$t* ]] || dup+=" $t:${__fvm_l[i + 1]}"
                letters+=$t h=$(( h + 1 )) i=$(( i + 6 ))
            fi ;;
        line) h=$(( h + 1 )) i=$(( i + 1 )) ;;
        end) if (( h > max )); then max=$h; fi; i=$(( i + 1 )) ;;
    esac
done
kt_test_start "distinct hot letters in the bar and in each box; the longest box fits in 24 rows below the bar"
if [[ -z $dup && $top == lfcohr ]] && (( max >= 10 && max <= 23 )); then kt_test_pass "rows $max"; else kt_test_fail "dup [$dup] top $top rows $max"; fi
v=''
while IFS= read -r l; do
    if [[ $l == *"--version"*"'kfm "* ]]; then v=${l#*\'kfm } v=${v%% *}; fi
done < "$FM_CMD"
kt_test_start "the unit's version is the one bin/kfm --version prints"
if [[ -n $v && $v == "$__FV_FM_VER" ]]; then kt_test_pass "$v"; else kt_test_fail "bin/kfm [$v] unit [$__FV_FM_VER]"; fi

kt_test_log "028_Menu.sh completed"
