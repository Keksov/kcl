#!/usr/bin/env bash
# fvb_menulib.sh — what the menu test files (006 and on) share. Not a test file. It
# reuses fv.app's test lib: a headless application and a scripted terminal
# (fva_events: 'key K [CHAR [BASE]]', 'down X Y', 'up X Y', 'resize W H', 'cmd C',
# 'run FN', 'fail N'; an empty queue is the end of input).
#
#   fvbm_init NAME "$@"   ktest init + fv.app + the unit (FVB_UNIT_FILE: another copy
#                         of it, for mutants), $TMP; stderr is captured, anything on
#                         it fails one test at exit
#   fvbm_app [W H]        the application anew (default 80 24), painted: two windows
#                         on the desktop; with 12 rows a menu bar too, so that the
#                         desktop has 10 rows and begins at row 1
#   file LINE...          the instance m anew on $TMP/list with these lines after the
#                         head; numbered N [EVERY] = N items `Item 0` .. with the
#                         value /v0 .., a letterless list
#   run_menu SPEC...      m.Execute $AT with these events ($AT: "X Y VALUE TITLE" as an
#                         array). REPLY = "rc[RESULT]", and what is wrong after the run:
#                         a screen that is not a full repaint's, another event source,
#                         a name, a view or a hold of the updates left. The end of
#                         input is latched off again. CAP / HL are emptied before
#   cap                   (as `run cap`) the screen into CAP[n] (its rows, `|` after
#                         each) and the highlighted rows into HL[n]: the text of the
#                         item, blanks at the ends off, a wider gap as three; `;` between two
#   box N [CAP]           REPLY = the text rows inside the frame of a capture that
#                         shows one popup: titles without blanks at the ends, `-` for a
#                         separator, `;` after each
#   dlg N [CAP]           REPLY = the topmost box (a double frame) of a capture:
#                         `X,Y,WIDTHxHEIGHT|title|` and its rows as `box` has them, `;` after
#                         each that is not empty, without the buttons' shadows
#   said N                the same without its place and size: `title|rows`
#   rows                  RL = the list of m in memory: `title,letter,value`, a submenu
#                         `title{ .. }`, a separator `-`
#   inf [FILE]            RF = the lines of $TMP/list after the first one, `|` after each
#   text STRING           an event more: STRING as a paste (blanks and all)
#   space                 the key Space ('key kbChar ' would lose the blank)
#   other FILE CODE       a second session: a child bash with the unit and an
#                         instance o on FILE that runs CODE
#   click TEXT            (in a function for `run`) a click on the first place of TEXT
#                         on the screen is put before the waiting events
#   dclick TEXT [t]       the same as a double click (t: a triple one). 'ddown X Y' and
#                         'tdown X Y' are the events: a press that fv.drivers counts
#                         as the second or the third
#   ed SPEC...            the menu, F4, these events: REPLY as run_menu's; RL = the list then,
#                         WHY = `reason`;
#                         PO = what `run po` has seen: the title of the highlighted record, `;`
#   nb                    REPLY without the cells of a list's scroll bar
#   st                    ST = all of the instance m: records, kept lines, fields
#   ck WHAT WANT          one test: REPLY is WANT

FVB_MENU_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$FVB_MENU_DIR/../../fv.app/tests/fva_testlib.sh"
UNIT=${FVB_UNIT_FILE:-$(cd "$FVB_MENU_DIR/.." && pwd)/fv.bookmarks.sh}
KBOOL="$(cd "$FVB_MENU_DIR/../../.." && pwd)/kbool.sh"
HEAD='# kbool bookmarks 1'

fvbm_init() {
    local name=$1 t
    shift
    source "$KBOOL"
    kk.uses fv.app
    source "$UNIT"
    kt_test_init "$name" "$FVB_MENU_DIR" "$@"
    TMP="$(cd "$(kt_fixture_tmpdir)" && pwd)"
    FVW_TMP=$TMP FVW_ERR=$TMP/stderr.txt
    exec {FVW_ERRFD}>&2 2>"$FVW_ERR"
    t=$(trap -p EXIT)
    eval "set -- $t"
    trap "fvw_errcheck; ${3-}" EXIT
    # (an event source that calls itself: an error on stderr, not a bash that dies)
    FUNCNEST=300
}
eval "__fvbm$(declare -f fva_src)"
fva_src() {
    local k r
    if (( ! ${#__FV_DR_PEND[@]} )); then
        while [[ ${FVA_Q[0]-} == 'run '* ]]; do k=${FVA_Q[0]#run }; FVA_Q=("${FVA_Q[@]:1}"); "$k"; done
        if [[ ${FVA_Q[0]-} == 'text '* ]]; then
            k=${FVA_Q[0]#text } FVA_Q=("${FVA_Q[@]:1}")
            fv.drivers.clearEvent
            FV_EV_WHAT=evCommand FV_EV_COMMAND=cmPasteText FV_EV_INFO=$k RESULT=evCommand
            return 0
        fi
        if [[ ${FVA_Q[0]-} == space ]]; then
            FVA_Q=("${FVA_Q[@]:1}")
            fv.drivers.clearEvent
            FV_EV_WHAT=evKeyDown FV_EV_KEY=kbChar FV_EV_CHAR=' ' RESULT=evKeyDown
            return 0
        fi
        if [[ ${FVA_Q[0]-} == [dt]down* ]]; then
            k=${FVA_Q[0]:0:1} FVA_Q[0]=${FVA_Q[0]:1}
            __fvbmfva_src "$@"; r=$?
            if [[ $k == d ]]; then FV_EV_MOUSE_DOUBLE=1; else FV_EV_MOUSE_TRIPLE=1; fi
            return "$r"
        fi
    fi
    __fvbmfva_src "$@"
}
CAP=() HL=() SEL='' AT=(10 2 /new Place)
fvbm_app() {
    if declare -F app.delete >/dev/null; then app.delete; fi
    fva_app "${1:-80}" "${2:-24}" TApplication
    if [[ ${2-} == 12 ]]; then fv.menus.menuBar sub '~F~ile' item '~Q~uit' '' '' cmQuit 0 end; fi
    fva_paint
    __FV_AP_SHOWN=1 __FV_VW_EOF=0
    # (the symbol of a highlighted item: the first blank of the first one)
    if [[ -z $SEL ]]; then
        file
        fva_events 'run cap0'
        m.Execute "$FV_DESKTOP" 0 0 a b
        __FV_VW_EOF=0
    fi
}
cap0() { fv.video.getRow 1; SEL=${REPLY:2:1}; }
file() {
    if declare -F m.delete >/dev/null; then m.delete; fi
    { printf '%s\n' "$HEAD"; if (( $# )); then printf '%s\n' "$@"; fi; } > "$TMP/list"
    TBookmarks.new m "$TMP/list"
}
numbered() {
    local i
    local -a l=()
    for (( i = 0; i < $1; i++ )); do l+=("item=Item $i" "value=/v$i"); done
    file "${l[@]}"
}
trim() {
    x=${1#"${1%%[! ]*}"} x=${x%"${x##*[! ]}"}
    while [[ $x == *'    '* ]]; do x=${x/'    '/'   '}; done
}
cap() {
    local y x n=${#CAP[@]} s='' h=''
    for (( y = 0; y < FV_SCREEN_H; y++ )); do
        fv.video.getRow "$y"
        s+="$RESULT|"
        while [[ $REPLY == *"$SEL"* ]]; do
            x=${REPLY%%"$SEL"*}
            REPLY=${REPLY:${#x}} RESULT=${RESULT:${#x}}
            x=${RESULT%%│*}
            if [[ -z $x ]]; then break; fi   # (a row with wide characters: fewer characters than cells)
            REPLY=${REPLY:${#x}} RESULT=${RESULT:${#x}}
            trim "$x"
            h+="${h:+;}$x"
        done
    done
    CAP[n]=$s HL[n]=$h
}
box() {
    local s=${CAP[$1]} r x IFS='|' o='' on=0
    set -f
    for r in $s; do
        if (( ! on )); then if [[ $r == *' ┌'*'┐ '* && $r != *Files* ]]; then on=1; fi; continue; fi
        if [[ $r == *' └'* ]]; then break; fi
        if [[ $r == *' ├'* ]]; then o+='-;'; continue; fi
        r=${r#*' │'} r=${r%'│ '*}
        trim "$r"
        o+="$x;"
    done
    set +f
    REPLY=$o
}
dlg() {
    local s=${CAP[$1]-} r x a b IFS='|' o='' h=0 y=0
    set -f
    for r in $s; do
        if (( ! h )); then
            if [[ $r == *╔*╗* ]]; then
                a=${r%%╔*} b=${r#*╔} b=${b%%╗*} h=1
                o="${#a},$y,$(( ${#b} + 2 ))x"
                x=${b//═} x=${x#"[■]"}
                trim "$x"
                a=$x b=''
            fi
            y=$(( y + 1 ))
            continue
        fi
        h=$(( h + 1 ))
        if [[ $r == *╚* ]]; then break; fi
        r=${r#*║} r=${r%║*} r=${r//[▄▀]/ }
        trim "$r"
        if [[ -n $x ]]; then b+="$x;"; fi
    done
    set +f
    REPLY="$o$h|$a|$b"
}
said() { dlg "$1"; REPLY=${REPLY#*|}; }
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
names() { compgen -v | grep -E 'fvbk|^__fvb|^__bkc'; compgen -A function | grep -F fvbk; }
run_menu() {
    local r src=$__FV_VW_GETEVENT e='' v
    local -n dl=${FV_DESKTOP}_views
    v="${dl[*]}"
    CAP=() HL=()
    fva_events "$@"
    RESULT=old
    m.Execute "$FV_DESKTOP" "${AT[@]}"; r=$?
    r+="[$RESULT]"
    [[ $__FV_VW_GETEVENT == "$src" ]] || { e+=" source $__FV_VW_GETEVENT"; __FV_VW_GETEVENT=$src; }
    if [[ -n ${__FV_VW_LIVE[$FV_DESKTOP]-} ]]; then
        [[ "${dl[*]}" == "$v" ]] || e+=" views ${dl[*]}"
        fvw_full app || e+=" screen$FVW_DIFF"
    fi
    [[ $__FV_VW_LSU$__FV_VW_EH$__FV_VW_LOCKN == 000 ]] || e+=" held $__FV_VW_LSU $__FV_VW_EH"
    v=$(names)
    [[ -z $v ]] || e+=" left ${v//$'\n'/ }"
    __FV_VW_EOF=0
    REPLY=$r$e
}
click() {
    local y x t=$1
    for (( y = 0; y < FV_SCREEN_H; y++ )); do
        fv.video.getRow "$y"
        if [[ $RESULT == *"$t"* ]]; then
            x=${RESULT%%"$t"*}
            FVA_Q=("down ${#x} $y" "up ${#x} $y" "${FVA_Q[@]}")
            return 0
        fi
    done
    CAP+=("no $t on the screen")
}
dclick() {
    local -a w=("${FVA_Q[@]}")
    FVA_Q=(); click "$1"
    if (( ! ${#FVA_Q[@]} )); then FVA_Q=("${w[@]}"); return; fi
    set -- "${FVA_Q[@]}" "${2-}"
    FVA_Q=("$1" "$2" "d$1" "$2")
    if [[ $3 == t ]]; then FVA_Q+=("t$1" "$2"); fi
    FVA_Q+=("${w[@]}")
}
ck() {
    local got=$REPLY
    kt_test_start "$1"
    if [ "$got" = "$2" ]; then kt_test_pass ok; else kt_test_fail "[$got] want [$2]"; fi
}
other() {
    FVB_F=$1 "$BASH" -c "source '$UNIT' || exit 9
TBookmarks.new o \"\$FVB_F\"
$2" </dev/null
}
# the box of the list (012 and on)
ed() { PO=''; run_menu 'key kbF4' "$@"; WHY=${m_data[reason]-}; rows; }
st() { ST=$(declare -p m_bk_k m_bk_t m_bk_l m_bk_v m_bk_b m_bk_a m_data); }
po() {
    local v i
    for v in "${!__FV_VW_LIVE[@]}"; do if [[ $v == *__fvlist ]]; then break; fi; done
    i="${v}_data[Focused]" i=${!i}; i="fvbk_${v}_bkx[$i]" i=${!i-none}
    if [[ $i == none ]]; then PO+='none;'; else PO+="${m_bk_t[i]:-${m_bk_k[i]}};"; fi
}
ok='key kbAltK k' q='key kbEnter' esc='key kbEsc' yes='key kbChar y'
nb() { REPLY=${REPLY//   [▲■▒▓▼]} REPLY=${REPLY//[▲■▒▓▼];}; }
skip() { kt_test_start "SKIP: ENV ($1): $2"; kt_test_pass skip; }
