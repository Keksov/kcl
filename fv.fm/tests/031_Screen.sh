#!/usr/bin/env bash
# 031_Screen.sh - kfm on the screen (stage 22): the minimum size and the
# cover, resizes, menus on few rows, ASCII mode, 16 colours, wide names.
# A run of kfm is driven by a script of STEPS, one taken at each read of the
# event source (in a box, the menu or the panels): an event, a resize, or a
# snapshot of the screen buffer into a file.
#
#   key NAME [CHAR]   a key          type TEXT   its characters, one a read
#   rsz W H           cmResizeApp    click X Y   a press on cell X Y
#   snap NAME         the screen     run CODE    eval'd in the running kfm
#   wait              empty reads until no job runs
#   until TEXT        empty reads until TEXT is on the screen (a job's question), at most 60 s

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fm_testlib.sh"
fm_init "$(basename "$0" .sh)" "$@"

STEPS=() SI=0 TQ='' UN=''
eval "t_ge_$(declare -f fv.drivers.getEvent)"
fv.drivers.getEvent() {
    if (( ${#__FV_DR_PEND[@]} )); then t_ge_fv.drivers.getEvent "$@"; return; fi
    local s a b
    while [[ -n $TQ ]] || (( SI < ${#STEPS[@]} )); do
        fv.drivers.clearEvent
        if [[ -n $TQ ]]; then
            FV_EV_WHAT=evKeyDown FV_EV_KEY=kbChar FV_EV_CHAR=${TQ:0:1} RESULT=evKeyDown
            TQ=${TQ:1}
            return 0
        fi
        s=${STEPS[SI]} SI=$(( SI + 1 ))
        a=${s#* }
        case ${s%% *} in
            snap) snap_ "$a" ;;
            run) eval "$a" ;;
            type) TQ=$a ;;
            key) b=''; if [[ $a == *' '* ]]; then b=${a#* }; fi
                FV_EV_WHAT=evKeyDown FV_EV_KEY=${a%% *} FV_EV_CHAR=$b RESULT=evKeyDown
                return 0 ;;
            rsz) FV_EV_WHAT=evCommand FV_EV_COMMAND=cmResizeApp FV_EV_ID=${a% *} FV_EV_INFO=${a#* } RESULT=evCommand
                return 0 ;;
            click) FV_EV_WHAT=evMouseDown FV_EV_MOUSE_X=${a% *} FV_EV_MOUSE_Y=${a#* } FV_EV_MOUSE_BUTTONS=1 RESULT=evMouseDown
                return 0 ;;
            until) b="${__FV_VS_CH[*]}"
                if [[ -z $UN ]]; then UN=$(( SECONDS + 60 )); fi
                if [[ $b != *"$a"* ]] && (( SECONDS < UN )); then SI=$(( SI - 1 )) RESULT=evNothing; return 0; fi
                UN='' ;;
            wait) if [ "${__FV_FM_JR[st]-}" = run ]; then SI=$(( SI - 1 )) RESULT=evNothing; return 0; fi ;;
        esac
    done
    t_ge_fv.drivers.getEvent "$@"
}

# snap_ NAME — file s.NAME: `W H cursor x y`, H rows of characters, H rows of
# attribute symbols, a line per open box `x y w h`, `SYM SGR` per symbol
snap_() {
    local y v k
    {
        printf '%s %s %s %s %s\n' "$__FV_VS_W" "$__FV_VS_H" "$__FV_VS_CURT" "$__FV_VS_CURX" "$__FV_VS_CURY"
        for (( y = 0; y < __FV_VS_H; y++ )); do printf '%s\n' "${__FV_VS_CH[y]}"; done
        for (( y = 0; y < __FV_VS_H; y++ )); do printf '%s\n' "${__FV_VS_AT[y]}"; done
        local -n dl=${FV_DESKTOP}_views
        for v in "${dl[@]}"; do
            local -n vd=${v}_data
            if (( ${vd[State]:-0} & FV_SF_MODAL )); then printf 'box %s %s %s %s\n' "${vd[OriginX]}" "${vd[OriginY]}" "${vd[SizeX]}" "${vd[SizeY]}"; fi
        done
        for k in "${!__FV_VS_SGR[@]}"; do printf 'sgr %s %s\n' "$k" "${__FV_VS_SGR[$k]//$'\e'/}"; done
    } > "$FVW_TMP/s.$1"
}

# load NAME — W H CUR CX CY, ROW[], AT[], BOXES[], SGR[], TXT (the rows)
declare -A SGR=()
load() {
    local -a l=()
    local k
    W=0 H=0 CUR=0 CX=0 CY=0 ROW=() AT=() BOXES=() SGR=() TXT=''
    [[ -f $FVW_TMP/s.$1 ]] || return 1
    mapfile -t l < "$FVW_TMP/s.$1"
    read -r W H CUR CX CY <<< "${l[0]}"
    ROW=("${l[@]:1:H}") AT=("${l[@]:1+H:H}")
    for (( k = 1 + 2 * H; k < ${#l[@]}; k++ )); do
        if [[ ${l[k]} == 'box '* ]]; then BOXES+=("${l[k]#box }")
        else set -- ${l[k]}; SGR[$2]=$3; fi
    done
    printf -v TXT '%s\n' "${ROW[@]}"
}

# framed NAME — the snapshot's top box whole on the screen: its four corners
# and both sides where its bounds say; BAD says what is not
framed() {
    local x y w h i r
    BAD=''
    load "$1" || { BAD='no snapshot'; return 1; }
    if (( ! ${#BOXES[@]} )); then BAD='no box'; return 1; fi
    read -r x y w h <<< "${BOXES[0]}"
    if (( x < 0 || y < 0 || x + w > W || y + h > H - 2 )); then BAD="box $x,$y ${w}x$h on ${W}x$H"; return 1; fi
    r=${ROW[y]}
    [[ ${r:x:1} == [╔+] && ${r:x+w-1:1} == [╗+] ]] || BAD="top [$r]"
    r=${ROW[y+h-1]}
    [[ ${r:x:1} == [╚+] ]] || BAD+=" bottom [$r]"
    for (( i = y + 1; i < y + h - 1; i++ )); do
        r=${ROW[i]}
        [[ ${r:x:1} == [║\|] && ${r:x+w-1:1} == [║\|▲▼■▒#:\^v] ]] || { BAD+=" side $i [$r]"; break; }
    done
    [[ -z $BAD ]]
}

# run SIZE STEP... — kfm on the fixture's two folders
run() {
    local size=$1
    shift
    STEPS=("$@") SI=0 TQ='' UN=''
    rm -f -- "$FVW_TMP"/s.*
    fm_keys "$FVW_TMP/k.keys" f10
    # (an editor by name: without one Shift+F4 is an error message)
    fm_run HOME=/nonexistent VISUAL=true PAGER=true "${RUNENV[@]}" -- --fv-keys "$FVW_TMP/k.keys" --fv-size "$size" "$L" "$R"
}
RUNENV=(TZ=UTC0)

check() {   # NAME CONDITION-rc [DETAIL]
    kt_test_start "$1"
    if (( $2 == 0 )); then kt_test_pass ok; else kt_test_fail "$1: ${3-} rc $FM_RC err [$FM_ERR]"; fi
}

L=$FVW_TMP/l R=$FVW_TMP/r
LONG='a very long file name that does not fit.txt'
mk() { fm_mk "$L" sub/ a.txt b.sh "$LONG"; : > "$L/sub/in"; fm_mk "$R" a.txt "$LONG"; }
mk

# boxes FILE-PREFIX — the steps that open every box once and snap it
# (rows: .. sub a-very-long a.txt b.sh)
BOXNAMES=(mkdir newfile copy copyerr rename delete folder select help f2 about settings hist bkadd bklist conflict each errors)
boxsteps() {
    local -a drive=()
    # (the drive box: the Windows runtimes only)
    if [[ $OSTYPE == cygwin* || $OSTYPE == msys* ]]; then drive=('key kbAltF1' 'snap drive' 'key kbEsc'); BOXNAMES+=(drive); fi
    STEPS_B=('key kbF7' 'snap mkdir' 'key kbEsc'
        'key kbShiftF4' 'snap newfile' 'key kbEsc'
        'key kbDown' 'key kbDown' 'key kbF5' 'snap copy' 'type /no/such/folder/anywhere/at/all/with/a/path/much/longer/than/the/box/can/show/in/its/few/rows/of/text/on/a/narrow/screen' 'key kbEnter' 'snap copyerr' 'key kbEsc'
        'key kbShiftF6' 'snap rename' 'key kbEsc'
        'key kbF8' 'snap delete' 'key kbEsc'
        'key kbUp' 'key kbF8' 'key kbChar y' 'snap folder' 'key kbEsc'
        'key kbChar +' 'snap select' 'key kbEsc'
        'key kbF1' 'snap help' 'key kbEsc'
        'key kbF2' 'snap f2' 'key kbEsc'
        'key kbF9' 'key kbChar h' 'key kbChar a' 'snap about' 'key kbEsc'
        'key kbF9' 'key kbChar o' 'key kbChar v' 'snap settings' 'key kbEsc'
        'run fv.histlist.historyAdd "$__FV_FM_HLI" "echo a very long command that is wider than the screen" || :' 'key kbAltH' 'snap hist' 'key kbEsc'
        'key kbCtrlD' 'key kbIns' 'snap bkadd' 'key kbEsc' 'key kbCtrlD' 'key kbF4' 'snap bklist' 'key kbEsc'
        'key kbDown' 'key kbF5' 'key kbEnter' 'until Overwrite' 'snap conflict' 'key kbChar a' 'until Target:' 'snap each' 'key kbEsc'
        'run KFM_JAIL=$FVW_TMP/r; export KFM_JAIL' 'key kbF8' 'key kbChar y' 'until Close' 'snap errors' 'key kbEsc'
        'run unset KFM_JAIL' ${drive[@]+"${drive[@]}"})
}
boxsteps

kt_test_section "031: every box at 40x12"
run 40x12 "${STEPS_B[@]}"
bad=''
for n in "${BOXNAMES[@]}"; do framed "$n" || bad+=" $n:$BAD"; done
check "each box whole on the screen with its frame ($FM_RC)" "$([[ $FM_RC == 0 && -z $FM_ERR && -z $bad ]]; echo $?)" "$bad"
# has NAME WORD... — every word is on snapshot NAME
has() {
    local n=$1 w
    load "$n" || { bad+=" $n:none"; return; }
    shift
    for w; do [[ $TXT == *"$w"* ]] || bad+=" $n:[$w]"; done
}
bad=''
has mkdir 'Folder name' OK Cancel
has newfile 'File name' OK Cancel
has copy ' to:' OK Cancel 'Copy a very long'
has copyerr 'no such' Ok
has rename 'Rename a very' ' to:' OK Cancel
has delete 'Delete a very' '?' 'It cannot be undone' Yes No
has folder 'Folder sub is not empty' 'everything in it?' Yes No
has select 'Mask:' OK Cancel
has help Keys OK
has bkadd Title Letter 'top level' OK Cancel
has bklist 'Edit the list' Delete OK Cancel
has f2 'There is no user menu yet.' 'F9 opens the menu.'
has about 'kfm 0' Ok
has settings 'Viewer and editor' 'Viewer; empty:' 'Editor; empty:' OK Cancel
has hist 'echo a very long'
has conflict 'exist' 'Cancel'
has each 'Overwrite' 'Skip' 'Cancel' 'Target:'
has errors 'failed' Close
check "their buttons, the questions' verb and end; F2's two lines" "$([[ -z $bad ]]; echo $?)" "$bad"
check "nothing was changed by the boxes left with Esc" "$([[ -f $L/$LONG && -f $L/sub/in && -f $L/a.txt ]]; echo $?)"

kt_test_section "031: ASCII mode"
RUNENV=(TZ=UTC0 FV_ASCII=1)
run 40x12 "${STEPS_B[@]}" 'key kbF9' 'key kbChar l' 'snap menu' 'key kbEsc' 'key kbEsc' 'snap panels' 'rsz 30 8' 'snap cover' 'rsz 40 12'
RUNENV=(TZ=UTC0)
bad=''
for n in "${BOXNAMES[@]}" menu panels cover; do
    load "$n" || { bad+=" $n:none"; continue; }
    t=${TXT//[$' \n'-~]/}
    [[ -z $t ]] || bad+=" $n:[$t]"
done
check "no character beyond ASCII on any screen" "$([[ $FM_RC == 0 && -z $bad ]]; echo $?)" "$bad"
bad=''
load copy; [[ $TXT == *'~ to:'* ]] || bad+=" copy"
load delete; [[ $TXT == *'~?'* ]] || bad+=" delete"
load panels; [[ $TXT == *'~'*'$ '* ]] || bad+=" panels"
check "a cut is marked with ~" "$([[ -z $bad ]]; echo $?)" "$bad [$TXT]"

kt_test_section "031: the cover"
mk
run 1x1 'snap one' 'rsz 39 12' 'snap w39' 'rsz 40 11' 'snap h11' 'key kbChar x' 'key kbF9' 'key kbF7' 'rsz 40 12' 'snap ok'
bad=''
load one || bad+=' one'
[[ $TXT == T* ]] || bad+=" one:[$TXT]"
has w39 'The window is too small' '39x12, needs 40x12'
has h11 '40x11, needs 40x12'
load w39; (( ! CUR )) || bad+=' cursor shown under the cover'
load ok; [[ $TXT != *'too small'* && ${ROW[0]:0:1} == '╔' && $TXT != *' Left  File'* && ${ROW[10]} == *'$ '* && ${ROW[10]} != *'$ x'* && ${#BOXES[@]} == 0 && $CUR != 0 ]] || bad+=" ok:[$TXT]"
check "started at 1x1, 39x12, 40x11: the cover and its two lines; keys under it lost, then the panels" "$([[ $FM_RC == 0 && -z $FM_ERR && -z $bad ]]; echo $?)" "$bad"

run 80x24 'key kbDown' 'key kbDown' 'key kbDown' 'key kbF8' 'snap q' 'rsz 30 8' 'snap c' 'key kbEnter' 'key kbChar y' 'key kbChar  ' 'click 10 5' \
    'key kbTab' 'key kbF10' 'rsz 80 24' 'snap back' 'key kbEsc' 'snap after'
bad=''
has c 'The window is too small' '30x8, needs' 'Esc closes the box'
load c; [[ $TXT != *Delete* ]] || bad+=' question seen'
if load q; then a=$TXT; load back; [[ $TXT == "$a" && ${#BOXES[@]} == 1 ]] || bad+=' not as before'; fi
check "a Delete question under the cover: Enter, y, Space, a click, F10 do nothing; then it is there as before" \
    "$([[ $FM_RC == 0 && -z $bad && -f $L/a.txt && -f $FVW_TMP/s.after ]]; echo $?)" "$bad"

# the key list is wider and higher than the questions: Esc / Ctrl+C close it
# under the cover, else only a larger window would let go of it
for k in kbEsc kbCtrlC; do
    run 100x40 'key kbF1' 'snap help' 'rsz 60 16' 'snap c' 'key kbF10' "key $k" 'snap z'
    bad=''
    has c 'The window is too small' '60x16, needs' 'Esc closes the box'
    load z; [[ $TXT != *'too small'* && ${#BOXES[@]} == 0 ]] || bad+=" z:[$TXT]"
    check "the key list under the cover: F10 does nothing, $k closes it, the panels are back" "$([[ $FM_RC == 0 && -z $FM_ERR && -z $bad ]]; echo $?)" "$bad"
done
run 80x24 'key kbF8' 'key kbEsc' 'key kbDown' 'key kbDown' 'key kbDown' 'key kbF8' 'rsz 30 8' 'key kbCtrlC' 'snap c' 'rsz 80 24' 'snap z'
bad=''
load c; [[ $TXT == *'too small'* && $TXT != *'Esc closes'* ]] || bad+=" c:[$TXT]"
load z; (( ! ${#BOXES[@]} )) || bad+=' box'
check "a Delete question closed by Ctrl+C under the cover: nothing deleted, the cover's Esc line gone" "$([[ $FM_RC == 0 && -z $bad && -f $L/a.txt ]]; echo $?)" "$bad"

run 30x8 'key kbF10' 'snap no'
check "F10 under the cover with no box quits" "$([[ $FM_RC == 0 && ! -f $FVW_TMP/s.no ]]; echo $?)"
run 80x24 'rsz 30 8' 'key kbCtrlC' 'snap no'
check "Ctrl+C too" "$([[ $FM_RC == 0 && ! -f $FVW_TMP/s.no ]]; echo $?)"

# a box wider than the screen (the minimum kept), and a question that comes up
# while the cover is up
run 80x24 'key kbF7' 'rsz 50 14' 'snap wide' 'rsz 80 24' 'snap z' 'key kbEsc' \
    'key kbDown' 'key kbDown' 'key kbDown' 'key kbF5' 'key kbEnter' 'rsz 30 8' 'until small' 'key kbEnter' 'key kbChar o' 'snap under' 'rsz 40 12' \
    'until Overwrite' 'snap q' 'key kbEsc' 'wait' 'key kbEsc'
bad=''
has wide 'The window is too small' '50x14, needs 60x12'
framed z || bad+=" z:$BAD"
load under; [[ $TXT != *Overwrite* ]] || bad+=' question seen'
framed q || bad+=" q:$BAD"
check "a box wider than the screen: the cover; a copy's question under it waits, whole when large again" "$([[ $FM_RC == 0 && -z $FM_ERR && -z $bad ]]; echo $?)" "$bad"

# a copy under the cover: cp slowed by a shim
mk; rm -f -- "$R/a.txt"
fmt_slow_tools "$FVW_TMP/shim" 1 cp
RUNENV=(TZ=UTC0 "PATH=$FVW_TMP/shim:$PATH")
run 80x24 'key kbDown' 'key kbDown' 'key kbDown' 'key kbF5' 'key kbEnter' 'rsz 30 8' 'snap c' 'key kbEsc' 'key kbCtrlC' 'key kbF10' 'wait' 'snap done' 'rsz 80 24' 'snap back'
RUNENV=(TZ=UTC0)
bad=''
has c 'The window is too small'
load done; [[ $TXT == *'too small'* || ${#BOXES[@]} == 0 ]] || bad+=' done'
load back; [[ $TXT != *'too small'* && ${#BOXES[@]} == 0 ]] || bad+=" back:[$TXT]"
check "a copy job runs to its end under the cover, Esc / Ctrl+C / F10 lost" "$([[ $FM_RC == 0 && -z $bad && -f $R/a.txt ]]; echo $?)" "$bad"
mk

# (the read's own poll ends the scan and brings the Esc: st is no longer run)
for k in kbEsc kbCtrlC; do
    a=$(
        fv.fm._cover() { :; }
        fv.fm._modal() { return 0; }
        fv.fm._appRead() { __FV_FM_JR[st]=$next FV_EV_WHAT=evKeyDown FV_EV_KEY=$k; }
        __FV_FM_COVER=1
        for x in run:done run:run done:done; do
            __FV_FM_JR[st]=${x%:*} next=${x#*:}
            fv.fm._covGet
            printf '%s ' "$FV_EV_WHAT"
        done
    )
    check "$k that comes with the end of a job's phase is lost under the cover, too (it would cancel the job)" "$([[ $a == 'evNothing evNothing evKeyDown ' ]]; echo $?)" "[$a]"
done

kt_test_section "031: resizes"
# centred NAME W H — the top box in the middle of a W x H screen
centred() {
    local x y w h
    framed "$1" || return 1
    read -r x y w h <<< "${BOXES[0]}"
    if (( W != $2 || H != $3 || x != ($2 - w) / 2 || y != ($3 - 2 - h) / 2 )); then BAD="box $x,$y ${w}x$h on ${W}x$H"; return 1; fi
}
run 80x24 'key kbF7' 'type newdir' 'rsz 100 30' 'snap mkdir' 'rsz 72 20' 'rsz 90 26' 'snap two' 'key kbEnter' \
    'key kbDown' 'key kbDown' 'key kbDown' 'key kbF5' 'rsz 100 30' 'snap copy' 'key kbEsc' \
    'key kbF8' 'key kbTab' 'key kbTab' 'key kbTab' 'key kbLeft' 'rsz 80 24' 'snap ask' 'key kbEsc' \
    'key kbF1' 'key kbPgDn' 'snap h1' 'rsz 100 24' 'snap help' 'key kbEsc' \
    'key kbF2' 'rsz 120 40' 'snap f2' 'key kbEsc' \
    'rsz 80 24' 'key kbCtrlD' 'key kbIns' 'rsz 40 12' 'snap bkadd' 'key kbEsc' 'key kbCtrlD' 'key kbF4' 'rsz 100 30' 'snap bklist' 'rsz 40 12' 'snap bksmall' 'key kbEsc' 'rsz 120 40' \
    'run fv.histlist.historyAdd "$__FV_FM_HLI" "echo one" || :' 'key kbAltH' 'rsz 80 24' 'snap hist' 'key kbEsc' \
    'key kbF5' 'key kbEnter' 'until Overwrite' 'rsz 100 30' 'snap conflict' 'key kbEsc' 'wait' 'key kbEsc'
bad=''
centred mkdir 100 30 || bad+=" mkdir:$BAD"; [[ $TXT == *newdir* ]] || bad+=' text lost'
centred two 90 26 || bad+=" two:$BAD"
centred copy 100 30 || bad+=" copy:$BAD"
centred ask 80 24 || bad+=" ask:$BAD"
centred f2 120 40 || bad+=" f2:$BAD"
framed bkadd || bad+=" bkadd:$BAD"
centred bklist 100 30 || bad+=" bklist:$BAD"
framed bksmall || bad+=" bksmall:$BAD"
centred conflict 100 30 || bad+=" conflict:$BAD"
framed hist || bad+=" hist:$BAD"
check "open boxes centred after a resize, typed text kept; Enter then made the folder" "$([[ $FM_RC == 0 && -z $FM_ERR && -z $bad && -d $L/newdir ]]; echo $?)" "$bad"
bad=''
# inner N — REPLY = the text of the first rows inside snapshot N's box
inner() { local x y w h i; load "$1"; read -r x y w h <<< "${BOXES[0]}"; REPLY=''; for i in 1 2 3 4 5; do REPLY+=${ROW[y+i]:x+1:40}'|'; done; REPLY=${REPLY//[^a-zA-Z+|]/}; }
inner h1; a=$REPLY
inner help; b=$REPLY
framed help || bad+=" $BAD"
[[ $a == "$b" ]] || bad+=" [$a] [$b]"
check "the key list's place in the list kept" "$([[ -z $bad ]]; echo $?)" "$bad"
rm -rf -- "$L/newdir"

# the focus of a button: Yes, then a resize, then Enter
mk
run 80x24 'key kbDown' 'key kbDown' 'key kbDown' 'key kbF8' 'key kbTab' 'rsz 70 16' 'key kbEnter' 'wait' 'snap z'
check "the focused button kept: Tab to Yes, a resize, Enter deletes" "$([[ $FM_RC == 0 && ! -e $L/a.txt ]]; echo $?)"
mk

run 80x24 'key kbF9' 'key kbChar l' 'rsz 100 30' 'snap a' 'key kbF9' 'key kbChar f' 'rsz 30 8' 'rsz 100 30' 'snap b' 'type cd' 'snap c'
bad=''
load a; [[ $W == 100 && $TXT != *'Full list'* && $TXT != *' Left  File'* ]] || bad+=" a:[$TXT]"
load b; [[ $TXT != *'Edit'*'F4'* && $TXT != *' Left  File'* && $TXT != *'too small'* ]] || bad+=" b:[$TXT]"
load c; [[ $TXT == *'$ cd'* ]] || bad+=" c"
check "a resize closes an open menu with nothing chosen, and kfm goes on" "$([[ $FM_RC == 0 && -z $FM_ERR && -z $bad ]]; echo $?)" "$bad"

mk
for (( i = 0; i < 40; i++ )); do : > "$L/f$(( 100 + i )).dat"; done
run 80x24 'snap first' 'rsz 200 50' 'rsz 80 24' 'snap again' \
    'key kbEnd' 'key kbUp' 'key kbUp' 'key kbIns' 'snap deep' 'type echo 123456789 123456789 123456789 123456789 123456789 end' \
    'rsz 40 12' 'snap small' 'rsz 200 60' 'snap big' 'rsz 30 8' 'rsz 80 24'
bad=''
if load first; then a="$TXT$(printf '%s' "${AT[@]}") $CUR $CX $CY"; load again; [[ "$TXT$(printf '%s' "${AT[@]}") $CUR $CX $CY" == "$a" ]] || bad+=' round trip'; else bad+=' none'; fi
check "80x24 to 200x50 and back: the first screen, byte for byte, colours and cursor" "$([[ -z $bad ]]; echo $?)" "$bad"
bad=''
load deep; [[ $TXT == *f139.dat* ]] || bad+=' deep'
load small; [[ $TXT == *f138.dat* && $CUR != 0 ]] && (( CX < 40 && CY == 10 )) && [[ ${ROW[10]} == *'end '* ]] || bad+=" small:[$TXT] $CUR $CX"
# (no blank row under a list longer than the panel: the last item row is used)
load big; [[ ${ROW[55]:0:20} == *f[0-9]* || ${ROW[55]:0:20} == *'..'* || ${ROW[10]:0:20} == *f1* ]] || bad+=" big"
[[ $TXT == *'1 file'* ]] || bad+=' mark lost'
check "a long list: focus kept in sight, the mark kept, the command line's cursor visible" "$([[ $FM_RC == 0 && -z $bad ]]; echo $?)" "$bad"
mk

# (Ctrl+O and a command hand the new size to the application the same way:
# fv.app.dosShell calls HandleEvent with cmResizeApp outside the loop)
run 80x24 'run fv.drivers.clearEvent; FV_EV_WHAT=evCommand FV_EV_COMMAND=cmResizeApp FV_EV_ID=60 FV_EV_INFO=16; fv.views._virt "$__FV_FM_APP" HandleEvent' 'snap z'
load z
check "a size handed to HandleEvent after the shell: the panels follow" "$([[ $W == 60 && ${ROW[0]:29:2} == '╗┌' && ${ROW[15]} == *10Quit* || ${ROW[15]} == *Quit* || ${ROW[15]} == *8Dele* ]] && [[ ${ROW[0]:29:2} == '╗┌' ]]; echo $?)" "[$TXT]"

kt_test_section "031: the menus"
# the bar's model: CMDS the commands, BAD the boxes too high / wide or with a
# hot letter twice
t_model() {
    local b=__fvfmapp__fvfmmenu s i t h n w p hot
    local -n T=${b}_mtext C=${b}_mcmd F=${b}_mfirst E=${b}_mlast P=${b}_mparam
    {
        for i in "${!C[@]}"; do if [[ -n ${C[i]} ]]; then printf '%s\n' "${C[i]}"; fi; done
        for (( s = 1; s < ${#F[@]}; s++ )); do
            n=0 w=0 hot=' '
            for (( i = F[s]; i <= E[s]; i++ )); do
                n=$(( n + 1 )) t=${T[i]} p=${P[i]-}
                [[ -n $t ]] || continue
                if [[ $t == *'~'* ]]; then h=${t#*'~'} h=${h:0:1} h=${h,,}
                    if [[ $hot == *" $h "* ]]; then printf 'BAD hot %s %s\n' "$s" "$t"; fi
                    hot+="$h "
                fi
                t=${t//'~'/}
                if (( ${#t} + ${#p} + (${#p} ? 3 : 0) + 5 > w )); then w=$(( ${#t} + ${#p} + (${#p} ? 3 : 0) + 5 )); fi
            done
            if (( n + 2 > __FV_VS_H - 2 || w > __FV_VS_W )); then printf 'BAD box %s %sx%s\n' "$s" "$w" "$(( n + 2 ))"; fi
        done
    } > "$FVW_TMP/m.$__FV_VS_H"
}
cmds() { local -a l=(); local x; declare -gA SET=(); BAD=''; mapfile -t l < "$FVW_TMP/m.$1"; for x in "${l[@]}"; do if [[ $x == BAD* ]]; then BAD+="$x; "; else SET[$x]=1; fi; done; }
run 80x24 'key kbF9' 'run t_model' 'key kbEsc' 'rsz 40 12' 'key kbF9' 'snap bar' 'run t_model' 'key kbEsc' \
    'key kbF9' 'key kbChar l' 'key kbChar o' 'snap order' 'key kbEsc' 'key kbEsc' 'key kbEsc' \
    'key kbF9' 'key kbChar l' 'key kbChar p' 'key kbChar d' 'snap z' \
    'key kbF9' 'key kbChar c' 'key kbChar i' 'snap ins' 'key kbEsc' 'key kbEsc' 'key kbEsc' \
    'key kbF9' 'key kbChar f' 'key kbChar s' 'snap sel' 'key kbChar i' 'snap inv'
cmds 24; bad=$BAD; a="${!SET[*]}"; n=${#SET[@]}
declare -A BIG=(); for x in "${!SET[@]}"; do BIG[$x]=1; done
cmds 12; bad+=$BAD
for x in "${!BIG[@]}"; do [[ -n ${SET[$x]+x} ]] || bad+=" lost $x"; done
(( ${#SET[@]} == n )) || bad+=" $n vs ${#SET[@]}"
load bar; [[ ${ROW[0]} == ' Left  File  Cmd  Options  Help  Right '* ]] || bad+=" bar [${ROW[0]}]"
check "at 40x12 every box fits, hot letters distinct, the same commands as at 80x24" "$([[ $FM_RC == 0 && -z $FM_ERR && -z $bad && $n -gt 30 ]]; echo $?)" "$bad"
bad=''
has order 'Name order' 'Time order' 'Extension order'
has sel 'Invert selection' 'Select group'
has ins 'Insert name' 'Insert marked names' 'Insert other name' 'Insert its marked'
load order; [[ ${ROW[10]} == *'$ '* && ${ROW[11]} == *Quit* || ${ROW[11]} == *' 1Help'* ]] || bad+=' bars covered'
load inv; [[ $TXT == *'bytes in '* || $TXT == *'file'* ]] || bad+=' inv'
check "the submenus open and their items act" "$([[ -z $bad ]]; echo $?)" "$bad [$TXT]"

kt_test_section "031: 16 colours"
mk; printf '#!/bin/sh\n' > "$L/b.sh"; chmod +x "$L/b.sh"
RUNENV=(TZ=UTC0 FV_COLORS=16)
run 80x24 'key kbDown' 'key kbIns' 'snap a' 'key kbUp' 'snap b'
RUNENV=(TZ=UTC0)
# sgr X Y — REPLY = the colours of the cell (from snapshot), without bold
cell() { REPLY=${SGR[${AT[$2]:$1:1}]-}; }
bad=''
load a
# (rows: 2 `..`, 3 sub marked, 4 the long name focused, 5 a.txt, 6 b.sh)
cell 2 2; dir=$REPLY; cell 2 3; mark=$REPLY; cell 2 4; foc=$REPLY; cell 2 5; file=$REPLY; cell 2 6; exe=$REPLY
cell 10 0; ta=$REPLY; cell 50 0; tp=$REPLY
load b; cell 2 3; fm=$REPLY
declare -A seen=()
for n in dir mark foc file exe fm; do
    v=${!n}
    [[ -z ${seen[$v]-} ]] || bad+=" $n=${seen[$v]}:$v"
    seen[$v]=$n
done
for v in "$dir" "$mark" "$foc" "$file" "$exe" "$fm" "$ta" "$tp"; do
    if [[ $v =~ \;(3[0-7]|9[0-7])\;(4[0-7]|10[0-7])m$ ]]; then
        f=${BASH_REMATCH[1]} g=${BASH_REMATCH[2]}
        (( (f >= 90 ? f - 82 : f - 30) != (g >= 100 ? g - 92 : g - 40) )) || bad+=" unreadable $v"
    else bad+=" not16 [$v]"; fi
done
load a
[[ ${ROW[0]:0:1} == '╔' && ${ROW[0]:40:1} == '┌' ]] || bad+=' titles'
check "FV_COLORS=16: the panel's pairs differ where they must and all are readable" "$([[ -z $bad ]]; echo $?)" "$bad"

mk; chmod a-w "$R/$LONG"
if ! [[ -w $R/$LONG ]]; then   # (root writes anyway: no question)
run 40x12 'key kbDown' 'key kbDown' 'key kbF5' 'key kbEnter' 'until Overwrite' 'key kbChar o' 'until read-only' 'snap ro' 'key kbEsc' 'wait' 'key kbEsc'
chmod u+w "$R/$LONG"
bad=''
framed ro || bad+=" $BAD"; [[ $TXT == *'Overwrite?'* && $TXT == *'read-only'* ]] || bad+=" [$TXT]"
check "the read-only question at 40x12: the box whole, its verb and end" "$([[ $FM_RC == 0 && -z $bad ]]; echo $?)" "$bad"
else kt_test_log "the read-only question at 40x12: skipped, the file stays writable"; fi
mk

kt_test_section "031: wide names"
# whole TEXT W — TEXT takes at most W cells
whole() { fv.video.strWidth "$1" && (( RESULT <= $2 )); }
W_NAMES=('漢字漢字漢字' 'a漢字漢字漢' '😀😀😀😀😀' $'e\xcc\x81e\xcc\x81e\xcc\x81e\xcc\x81e\xcc\x81e\xcc\x81e\xcc\x81e\xcc\x81e\xcc\x81e\xcc\x81e\xcc\x81e\xcc\x81' $'bad\xff\xfebad\xffbad')
bad='' k=0
for n in "${W_NAMES[@]}"; do
    fv.video.strWidth "$n" || RESULT=${#n}
    c=$RESULT
    for w in $(( c - 3 )) $(( c - 1 )) "$c" $(( c + 1 )); do
        (( w >= 4 )) || continue
        k=$(( k + 1 ))
        fv.fm._nm "$n" "$w"; whole "$REPLY" "$w" || bad+=" nm:$k:$w"
        if (( w >= c )); then [[ $REPLY != *…* ]] || bad+=" nm-cut:$k:$w"; fi
        fv.fm._nmid "dir/$n" "$w"; whole "$REPLY" "$w" || bad+=" nmid:$k:$w"
        fv.fm._lcut "$n" "$w"; whole "$REPLY" "$w" || bad+=" lcut:$k:$w"
        fv.fm._cut "$n" "$w"; fv.video.strWidth "${REPLY#*/}"; (( RESULT == w )) || bad+=" cut:$k:$w=$RESULT"
    done
done
fv.fm._rows '漢字漢字漢字 漢字漢字漢字' 14; [[ $REPLY == 2 ]] || bad+=" rows=$REPLY"
check "each cut at the widths around the name's: never wider, never half a character; rows counted in cells" "$([[ -z $bad && $k -gt 10 ]]; echo $?)" "$bad"

WIDE='漢字漢字漢字漢字漢字漢字漢字漢字漢字漢字漢字😀.txt'
L=$FVW_TMP/漢字漢字漢字漢字漢字漢字漢字漢字漢字漢字 R=$FVW_TMP/wr
fm_mk "$L" "$WIDE"; fm_mk "$R" "$WIDE"
run 40x12 'key kbDown' 'snap panels' 'key kbF8' 'snap delete' 'key kbEsc' 'key kbF5' 'snap copy' 'key kbEnter' 'until Overwrite' 'snap conflict' 'key kbChar a' 'until Target:' 'snap each' 'key kbEsc' \
    'key kbShiftF6' 'snap rename' 'key kbEsc' 'run KFM_JAIL=$FVW_TMP/wr; export KFM_JAIL' 'key kbF8' 'key kbChar y' 'until Close' 'snap errors' 'key kbEsc' 'run unset KFM_JAIL' \
    'type echo 漢字漢字漢字漢字漢字漢字漢字漢字漢字漢字漢字漢字' 'snap cmd' 'rsz 41 12' 'snap cmd2'
bad=''
for n in delete copy conflict each rename errors; do framed "$n" || bad+=" $n:$BAD"; done
for n in panels delete copy conflict each rename errors cmd cmd2; do
    load "$n" || continue
    for r in "${ROW[@]}"; do
        t=${r//$'\x02\x01'/漢} t=${t//$'\x01'/} t=${t//$'\x02'/x}
        fv.video.strWidth "$t"
        (( ${#r} == W && RESULT == W )) || { bad+=" $n: half [$r]"; break; }
    done
done
load delete; [[ $TXT == *'?'* ]] || bad+=' no ?'
load copy; [[ $TXT == *' to:'* ]] || bad+=" no to: [$TXT]"
load cmd2; (( CUR && CX < 41 )) || bad+=" cursor $CUR $CX"
check "wide names at 40x12: titles, prompt, questions, conflict and error boxes, command line: frames whole, no half character" \
    "$([[ $FM_RC == 0 && -z $FM_ERR && -z $bad && -f $L/$WIDE ]]; echo $?)" "$bad"

kt_test_log "031_Screen.sh completed"
