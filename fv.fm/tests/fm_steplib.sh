#!/usr/bin/env bash
# fm_steplib.sh - what 043_Bookmarks.sh, 044_Clicks.sh and
# 045_BookmarkFile.sh share: a run of kfm
# in this shell, headless, driven by STEPS, one taken at each read of the event
# source (042's driver, with a mouse whose presses are single, double or triple
# ones); the folders, the bookmarks' file and the checks. Not a test file.
# Sourced after fm_init.

TMP=$FVW_TMP
mkdir -p -- "$TMP/cwd"
cd "$TMP/cwd" || exit 1
A=$TMP/one B=$TMP/two E=$TMP/exe O=$TMP/odd S=$TMP/settings LOGF=$TMP/prog.log ASKED=$TMP/asked
BM=$S.bookmarks
WIN=0
if [[ $OSTYPE == cygwin* || $OSTYPE == msys* ]]; then WIN=1; fi
fmt_tree "$A" d:beta d:other f:a.txt f:b.txt f:c.txt >/dev/null
fmt_tree "$B" d:sub f:z.txt >/dev/null
# (a folder with a program on every row of the panel but the first)
mkdir -p -- "$E"
for (( i = 10; i < 34; i++ )); do printf '%s\n' '#!/usr/bin/env bash' 'printf "%s|" "${0##*/}" >> "$FAKE_LOG"' > "$E/p$i"; done
chmod +x "$E"/p*

# ---- the driver ----------------------------------------------------------------
STEPS=() SI=0 TQ='' MX=0 MY=0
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
            st) st_ "$a" ;;
            run) eval "$a" ;;
            type) TQ=$a ;;
            at) at_ "$a" ;;   # the mouse on the first cell of this text
            idle) RESULT=evNothing; return 0 ;;   # a read that finds nothing (a plugin's question takes keys only after one)
            wait) if [ "${__TJ_JOB[st]-}" = run ]; then SI=$(( SI - 1 )) RESULT=evNothing; return 0; fi ;;   # until the job ends
            key) b=''; if [[ $a == *' '* ]]; then b=${a#* }; fi
                FV_EV_WHAT=evKeyDown FV_EV_KEY=${a%% *} FV_EV_CHAR=$b RESULT=evKeyDown
                return 0 ;;
            down) FV_EV_WHAT=evMouseDown FV_EV_MOUSE_X=$MX FV_EV_MOUSE_Y=$MY FV_EV_MOUSE_BUTTONS=1 RESULT=evMouseDown
                if [[ $a == right ]]; then FV_EV_MOUSE_BUTTONS=2; fi
                if [[ $a == 2 ]]; then FV_EV_MOUSE_DOUBLE=1; elif [[ $a == 3 ]]; then FV_EV_MOUSE_TRIPLE=1; fi
                return 0 ;;
            up) FV_EV_WHAT=evMouseUp FV_EV_MOUSE_X=$MX FV_EV_MOUSE_Y=$MY RESULT=evMouseUp
                return 0 ;;
            rsz) FV_EV_WHAT=evCommand FV_EV_COMMAND=cmResizeApp FV_EV_ID=${a% *} FV_EV_INFO=${a#* } RESULT=evCommand
                return 0 ;;
            cmd) FV_EV_WHAT=evCommand FV_EV_COMMAND=${a%% *} RESULT=evCommand   # a command, as the menu puts it
                if [[ $a == *' '* ]]; then FV_EV_INFO=${a#* }; fi   # (`cmd cmPasteText TEXT`)
                return 0 ;;
        esac
    done
    t_ge_fv.drivers.getEvent "$@"
}
at_() {
    local y r
    MX=0 MY=0
    for (( y = 0; y < __FV_VS_H; y++ )); do
        if [[ ${__FV_VS_CH[y]} == *"$1"* ]]; then r=${__FV_VS_CH[y]%%"$1"*} MX=${#r} MY=$y; return 0; fi
    done
    printf 'no [%s] on the screen|' "$1" >> "$TMP/bad"
}
snap_() {
    local y
    for (( y = 0; y < __FV_VS_H; y++ )); do printf '%s\n' "${__FV_VS_CH[y]}"; done > "$TMP/s.$1"
}
# st_ NAME: the panels' folders, the command line, the quick search's panel, the
# left panel's focus, whether the unit is loaded
st_() {
    local l=- r=$RESULT
    local -n vd=${__FV_FM_P[0]}_data
    if [[ -n ${__KK_UNITS[fv.bookmarks]+x} ]]; then l=loaded; fi
    fv.dialogs.getText "$__FV_FM_CMD"
    printf '%s\0' "${__FV_FM_D[0]}" "${__FV_FM_D[1]}" "$RESULT" "$__FV_FM_QN" "${vd[Focused]}" "$l" > "$TMP/t.$1"
    RESULT=$r
}
# state NAME — ST[] left right line search focus unit
state() { ST=(- - - - - -); mapfile -d '' -t ST < "$TMP/t.$1" 2>/dev/null || :; }
# load NAME — ROW[] TXT (the rows) FLAT (without blanks and frames)
load() {
    ROW=() TXT='' FLAT=''
    [[ -f $TMP/s.$1 ]] || return 1
    mapfile -t ROW < "$TMP/s.$1"
    printf -v TXT '%s\n' "${ROW[@]}"
    FLAT=${TXT//[$' \n'║│]/}
}
eval "t_o_$(declare -f fv.fm._msg)"
fv.fm._msg() { local m; if [[ $1 == -i ]]; then printf -v m "${@:3}"; else printf -v m "$@"; fi; printf 'msg %s|' "$m" >> "$ASKED"; [[ -n $MSG0 ]] || t_o_fv.fm._msg "$@"; }
eval "t_o_$(declare -f fv.fm._load)"
fv.fm._load() { printf 'load|' >> "$TMP/loads"; if [[ -n $SLOW && $2 == "$E" && $1 == 0 && -n $__FV_FM_BK ]]; then sleep "$SLOW"; fi; t_o_fv.fm._load "$@"; }
eval "t_o_$(declare -f fv.msgbox.messageBox)"
fv.msgbox.messageBox() { t_o_fv.msgbox.messageBox "$@"; if [[ -n $TWICE ]]; then t_o_fv.msgbox.messageBox "$@"; fi; }
# (MSG0: kfm's messages noted, not shown; TWICE: every box of a message twice;
# SLOW: seconds that the left panel needs for the folder of programs)
MSG0='' TWICE='' SLOW=''
# (PRE and AFTER run round a session, RO makes it a read only one)
PRE='' AFTER='' RO=''
eval "t_o_$(declare -f fv.fm.main)"
fv.fm.main() {
    eval "$PRE"
    t_o_fv.fm.main "$@"
    local r=$?
    eval "$AFTER"
    return "$r"
}
eval "t_o_$(declare -f fv.fm._cfgPath)"
fv.fm._cfgPath() { t_o_fv.fm._cfgPath "$@"; if [[ -n $RO ]]; then __FV_FM_CFGRO=1; fi; }

SIZE=80x24 L=$A R=$B
# run STEP... — kfm on L and R; then LOG (the programs run), Q (the messages),
# BAD (what the driver did not find), ST at the end
run() {
    STEPS=("$@" 'st end') SI=0 TQ=''
    rm -f -- "$TMP"/s.* "$TMP"/t.* "$LOGF" "$ASKED" "$TMP/bad" "$TMP/after" "$TMP/loads"
    fm_keys "$TMP/k.keys" f10
    fm_run HOME=/nonexistent "FAKE_LOG=$LOGF" "KFM_SETTINGS=$S" -- --fv-keys "$TMP/k.keys" --fv-size "$SIZE" "$L" "$R" > "$TMP/stdout"
    LOG='' Q='' BAD='' OUT=''
    { IFS= read -r -d '' OUT < "$TMP/stdout" || :; } 2>/dev/null
    { IFS= read -r -d '' LOG < "$LOGF" || :; } 2>/dev/null
    { IFS= read -r -d '' Q < "$ASKED" || :; } 2>/dev/null
    { IFS= read -r -d '' BAD < "$TMP/bad" || :; } 2>/dev/null
    state end
}
# ok TITLE 'CONDITION' — pass when the condition holds and the run was clean
ok() {
    kt_test_start "$1"
    if eval "$2" && [[ $FM_RC == 0 && -z $FM_ERR$OUT && -z $BAD ]]; then kt_test_pass ok
    else infile; kt_test_fail "$2 rc [$FM_RC] err [$FM_ERR] out [$OUT] bad [$BAD] state [${ST[*]}] asked [$Q] log [$LOG] file [$FILE]"; fi
}
# marks [TITLE LETTER VALUE]... — the bookmarks' file; infile — FILE its text
marks() {
    printf '%s\n' '# kbool bookmarks 1' > "$BM"
    while (( $# )); do printf 'item=%s\nletter=%s\nvalue=%s\n' "$1" "$2" "${3//'%'/%25}" >> "$BM"; shift 3; done
}
infile() { FILE=''; { IFS= read -r -d '' FILE < "$BM" || :; } 2>/dev/null; }
CD='key kbCtrlD' ENTER='key kbEnter' ESC='key kbEsc'
add=("$CD" 'key kbIns' "$ENTER")
dbl=('down 1' 'up' 'down 2' 'up')

# ---- the places (046, 047) -----------------------------------------------------
# fresh — no settings, no files of places
fresh() { rm -f -- "$S" "$S".places.* "$TMP"/p.* "$TMP"/r.*; }
# places a|b — PL = the records of that file of places in file order (a record a
# line that was appended), `VALUE:ENTRY|` each, without $TMP/; none: no file
places() {
    local l v
    local -a r=()
    PL=none
    [[ -f $S.places.$1 ]] || return 0
    PL=''
    mapfile -t r < "$S.places.$1"
    for l in "${r[@]}"; do
        if [[ -z $l || $l == '#'* ]]; then continue; fi
        v=${l%%$'\t'*}
        PL+="${v#"$TMP"/}:${l##*$'\t'}|"
    done
}
# peek NAME — a step's: both files as they are now; loadp NAME: PA, PB
peek() { { places a; printf '%s\n' "$PL"; places b; printf '%s\n' "$PL"; } > "$TMP/p.$1"; }
loadp() { PA=- PB=-; { IFS= read -r PA; IFS= read -r PB; } 2>/dev/null < "$TMP/p.$1" || :; }
# rows N NAME — a step's: what fv.fm._rcRows says of panel N; loadr NAME: ROWS_,
# `COUNT: VALUE>LABEL>ENTRY;...` without $TMP/
rows() {
    local -a a=()
    local i s rc=0 keep=$RESULT
    fv.fm._rcRows "$1" a || rc=$?
    s="$rc/$RESULT:"
    for (( i = 0; i < ${#a[@]}; i += 3 )); do s+=" ${a[i]#"$TMP"/}>${a[i+1]#"$TMP"/}>${a[i+2]};"; done
    printf '%s\n' "$s" > "$TMP/r.$2"
    RESULT=$keep
}
loadr() { ROWS_=-; { IFS= read -r ROWS_ < "$TMP/r.$1"; } 2>/dev/null || :; }
# (the tree of the places' tests: w/src/lib/core with a file in src, p/sub, q, t)
places_tree() {
    W=$TMP/w P=$TMP/p Q_=$TMP/q T=$TMP/t
    fmt_tree "$W" d:src/lib/core f:src/x.txt >/dev/null
    fmt_tree "$P" d:sub >/dev/null
    mkdir -p -- "$Q_" "$T"
    printf '%s\n' '#!/usr/bin/env bash' 'cp -- "$PF" "$PO" 2>/dev/null || printf none > "$PO"' > "$TMP/pg.sh"
    chmod +x "$TMP/pg.sh"
}

# ---- the window of the places and commands (048, 049) --------------------------
# seed a|b VALUE ENTRY... — that file of places written by hand, the last pair
# the newest (VALUE and ENTRY without TAB, LF, CR, `%`, `#` at the start)
seed() {
    local k=$1
    shift
    printf '%s\n' '# kbool recent list 1' > "$S.places.$k"
    while (( $# )); do printf '\n%s\t\t%s\n' "$1" "$2" >> "$S.places.$k"; shift 2; done
}
# box NAME — the dialog with a close mark on snapshot NAME: BX BY BW BH its
# place (BW 0: none), BT its title, BR[] its inner rows, blanks trimmed
box() {
    local y r i
    BX=0 BY=0 BW=0 BH=0 BT='' BR=()
    load "$1" || return 1
    for (( y = 0; y < ${#ROW[@]}; y++ )); do
        [[ ${ROW[y]} == *'╔═[■]'* ]] || continue
        r=${ROW[y]%%'╔═[■]'*}
        BX=${#r} BY=$y
        r=${ROW[y]:BX}
        r=${r%%╗*}
        BW=$(( ${#r} + 1 ))
        BT=${r:5}
        BT=${BT//═/} BT=${BT# } BT=${BT% }
        break
    done
    (( BW )) || return 1
    for (( y = BY + 1; y < ${#ROW[@]}; y++ )); do
        if [[ ${ROW[y]:BX:1} == ╚ ]]; then break; fi
        r=${ROW[y]:BX+1:BW-2}
        r=${r# } r=${r%"${r##*[! ]}"}
        BR+=("$r")
    done
    BH=$(( y - BY + 1 ))
}
# brows NAME — ROWS_: the box's rows that are not empty, each with a `|`
brows() {
    local i
    box "$1" || :
    ROWS_=''
    for (( i = 0; i < ${#BR[@]}; i++ )); do if [[ -n ${BR[i]} ]]; then ROWS_+="${BR[i]}|"; fi; done
}
AD='key kbAltDown' AH='key kbAltH' TAB_K='key kbTab' BS_K='key kbBack'
