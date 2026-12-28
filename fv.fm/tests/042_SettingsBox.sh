#!/usr/bin/env bash
# 042_SettingsBox.sh - the menu `Options` and the box of a group of settings
# (stage 25b; PLAN §8.7), headless through fm_run with the unit loaded in this
# shell. A run of kfm is driven by STEPS, one taken at each read of the event
# source (031's driver):
#   * nothing changes before OK; Cancel, Esc, Ctrl+C; OK with no change writes
#     nothing; a line left as it was keeps its value byte for byte;
#   * at OK a program that is not found or an open quote, from the top;
#   * what another kfm set meanwhile stays;
#   * `this session only` and a write that fails are told;
#   * check box and radio buttons, with a group only this test adds;
#   * the box and the bar on 40x12 and 80x24, hot letters, a resize.

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fm_testlib.sh"
fm_init "$(basename "$0" .sh)" "$@"

TMP=$FVW_TMP
mkdir -p -- "$TMP/cwd"
cd "$TMP/cwd" || exit 1
BIN=$TMP/bin D=$TMP/d S=$TMP/settings LOGF=$TMP/prog.log ASKED=$TMP/asked
mkdir -p -- "$BIN"
for f in fakepager fakevisual fakeeditor setviewer seteditor bedit; do
    printf '%s\n' '#!/usr/bin/env bash' 'printf "%s %s|" "${0##*/}" "$*" >> "$FAKE_LOG"' > "$BIN/$f"
    chmod +x "$BIN/$f"
done
fmt_tree "$D" f:a.txt >/dev/null

# ---- the driver ----------------------------------------------------------------
STEPS=() SI=0 TQ=''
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
        esac
    done
    t_ge_fv.drivers.getEvent "$@"
}
# snap_ NAME — file s.NAME: `W H`, the screen's rows, a line `box x y w h` per
# open box, the last one the top
snap_() {
    local y v
    {
        printf '%s %s\n' "$__FV_VS_W" "$__FV_VS_H"
        for (( y = 0; y < __FV_VS_H; y++ )); do printf '%s\n' "${__FV_VS_CH[y]}"; done
        local -n dl=${FV_DESKTOP}_views
        for v in "${dl[@]}"; do
            local -n vd=${v}_data
            if (( ${vd[State]:-0} & FV_SF_MODAL )); then printf 'box %s %s %s %s\n' "${vd[OriginX]}" "${vd[OriginY]}" "${vd[SizeX]}" "${vd[SizeY]}"; fi
        done
    } > "$TMP/s.$1"
}
# load NAME — W H ROW[] BOXES[] TXT (the rows) FLAT (without blanks)
load() {
    local -a l=()
    local k
    W=0 H=0 ROW=() BOXES=() TXT='' FLAT=''
    [[ -f $TMP/s.$1 ]] || return 1
    mapfile -t l < "$TMP/s.$1"
    read -r W H <<< "${l[0]}"
    ROW=("${l[@]:1:H}")
    for (( k = 1 + H; k < ${#l[@]}; k++ )); do BOXES+=("${l[k]#box }"); done
    printf -v TXT '%s\n' "${ROW[@]}"
    FLAT=${TXT//[$' \n'║]/}
}
# whole NAME W H — the only box of the snapshot is on a W x H screen with its
# four corners
whole() {
    local x y w h
    load "$1" || return 1
    (( W == $2 && H == $3 && ${#BOXES[@]} == 1 )) || return 1
    read -r x y w h <<< "${BOXES[0]}"
    (( x >= 0 && y >= 0 && x + w <= W && y + h <= H - 2 )) || return 1
    [[ ${ROW[y]:x:1} == '╔' && ${ROW[y]:x+w-1:1} == '╗' && ${ROW[y+h-1]:x:1} == '╚' && ${ROW[y+h-1]:x+w-1:1} == '╝' ]]
}

# the questions and messages, as they are called
eval "t_o_$(declare -f fv.fm._ask)"
fv.fm._ask() { printf 'ask %s\n' "$2" >> "$ASKED"; t_o_fv.fm._ask "$@"; }
eval "t_o_$(declare -f fv.fm._msg)"
fv.fm._msg() { local m; if [[ $1 == -i ]]; then m=${*:3}; else m="$*"; fi; printf 'msg %s\n' "$m" >> "$ASKED"; t_o_fv.fm._msg "$@"; }

RUNENV=()
# run SIZE STEP... — kfm on the fixture's folder; then LOG (the programs run),
# Q (the questions and messages)
run() {
    local size=$1
    shift
    STEPS=("$@") SI=0 TQ=''
    rm -f -- "$TMP"/s.* "$LOGF" "$ASKED"
    fm_keys "$TMP/k.keys" f10
    fm_run HOME=/nonexistent PAGER=fakepager VISUAL=fakevisual "PATH=$BIN:$PATH" "FAKE_LOG=$LOGF" "KFM_SETTINGS=$S" \
        ${RUNENV[@]+"${RUNENV[@]}"} -- --fv-keys "$TMP/k.keys" --fv-size "$size" "$D" "$D"
    LOG='' Q=''
    { IFS= read -r -d '' LOG < "$LOGF" || :; } 2>/dev/null
    { IFS= read -r -d '' Q < "$ASKED" || :; } 2>/dev/null
}
# cfg LINE... — the settings file with the folders as the run has them, a
# comment (kfm's next write drops it) and the end mark
cfg() { printf '%s\n' "$@" "left.folder=$D" "right.folder=$D" '# mine' active=left > "$S"; }
has() {
    local -a a=()
    local l
    mapfile -t a < "${2-$S}" 2>/dev/null || :
    for l in ${a[@]+"${a[@]}"}; do if [[ $l == "$1" ]]; then return 0; fi; done
    return 1
}
# same FILE1 FILE2 — byte for byte
same() {
    local a='' b=''
    { IFS= read -r -d '' a < "$1" || :; IFS= read -r -d '' b < "$2" || :; } 2>/dev/null
    [[ -n $a && $a == "$b" ]]
}
# ok TITLE 'CONDITION' — pass when the condition holds and the run was clean
ok() {
    kt_test_start "$1"
    if eval "$2" && [[ $FM_RC == 0 && -z $FM_ERR ]]; then kt_test_pass ok
    else kt_test_fail "$2 rc [$FM_RC] err [$FM_ERR] asked [$Q] log [$LOG] file [$(< "$S")]"; fi
}
OPEN=('key kbF9' 'key kbChar o' 'key kbChar v')
CLR='key kbCtrlY' NEXT='key kbTab' OK='key kbEnter' ESC='key kbEsc'

kt_test_section "042: nothing before OK"
cfg 'programs.viewer=setviewer' 'programs.editor=seteditor'
cp -- "$S" "$TMP/orig"
run 80x24 "${OPEN[@]}" 'snap a' "$CLR" 'type zz1' "$NEXT" "$CLR" 'type zz2' "$ESC" 'run cp -- "$S" "$TMP/esc"' \
    "${OPEN[@]}" "$CLR" 'type zz3' 'key kbCtrlC' 'run cp -- "$S" "$TMP/ctrlc"' \
    "${OPEN[@]}" "$CLR" 'type zz4' "$NEXT" "$NEXT" "$NEXT" 'key kbChar  ' 'run cp -- "$S" "$TMP/cancel"' \
    "${OPEN[@]}" 'snap b' "$ESC" 'run REPLY="$__FV_FM_PGV/$__FV_FM_PGE"; printf %s "$REPLY" > "$TMP/mem"' 'key kbDown' 'key kbF3' 'key kbF4'
load a; a=$FLAT
load b
ok 'Esc, Ctrl+C, [Cancel]: the file as it was, byte for byte; no question' 'same "$TMP/orig" "$TMP/esc" && same "$TMP/orig" "$TMP/ctrlc" && same "$TMP/orig" "$TMP/cancel" && [[ -z $Q ]]'
ok '... the values in memory too: F3 and F4 run what was set; the box shows it again' '[[ $(< "$TMP/mem") == setviewer/seteditor && $LOG == "setviewer a.txt|seteditor a.txt|" && $FLAT == "$a" && $a == *setviewer*seteditor* ]]'
cfg 'programs.viewer=nosuch1' 'programs.editor=seteditor "x'
cp -- "$S" "$TMP/orig"
run 80x24 "${OPEN[@]}" "$OK" 'run cp -- "$S" "$TMP/after"'
ok 'OK with no change: no write, nothing asked about a line left as it was (not found, open quote)' 'same "$TMP/orig" "$TMP/after" && [[ -z $Q ]]'

kt_test_section "042: OK"
cfg 'programs.viewer=' 'programs.editor='
run 80x24 "${OPEN[@]}" 'type setviewer -R' "$NEXT" 'type bedit' "$OK" 'run cp -- "$S" "$TMP/after"' 'key kbDown' 'key kbF3' 'key kbF4' "${OPEN[@]}" 'snap a' "$ESC"
load a
ok 'both lines typed, OK: written at once, F3 and F4 run them, the box shows them when reopened' 'has programs.viewer="setviewer -R" "$TMP/after" && has programs.editor=bedit "$TMP/after" && ! has "# mine" "$TMP/after" && [[ $LOG == "setviewer -R a.txt|bedit a.txt|" && $FLAT == *setviewer-R*bedit* && -z $Q ]]'
# (a line the input line cannot show whole: a LF, a byte that is not UTF-8, more
# than 1024 characters)
printf -v long '%1100s' ''
long="nosuch%0A"$'\xff'${long// /x}
cfg "programs.viewer=$long" 'programs.editor=seteditor'
run 80x24 "${OPEN[@]}" "$NEXT" "$CLR" 'type bedit' "$OK"
ok 'a line left as it was keeps its value byte for byte, also one the line cannot show whole; it is not asked about' 'has "programs.viewer=$long" && has programs.editor=bedit && [[ -z $Q ]]'
cfg 'programs.viewer=setviewer' 'programs.editor=seteditor'
run 80x24 "${OPEN[@]}" "$CLR" 'type    ' "$NEXT" "$CLR" "$OK" 'key kbDown' 'key kbF3'
ok 'blanks only, and empty: kept without a question; F3 runs $PAGER again' 'has "programs.viewer=   " && has programs.editor= && [[ $LOG == "fakepager a.txt|" && -z $Q ]]'

kt_test_section "042: a program that cannot run"
cfg 'programs.viewer=' 'programs.editor=seteditor'
cp -- "$S" "$TMP/orig"
run 80x24 "${OPEN[@]}" "$NEXT" "$CLR" 'type nosuch2 -x' "$OK" 'snap q' 'key kbChar n' 'run cp -- "$S" "$TMP/no"' 'snap box' "$CLR" 'type bedit' "$OK"
load q; q=$FLAT
load box
ok 'not found: the question names the text; No keeps the box open, nothing stored' '[[ $q == *nosuch2-xwasnotfound*Yes*No* && $FLAT == *Viewerandeditor*nosuch2-x* && ${#BOXES[@]} == 1 ]] && same "$TMP/orig" "$TMP/no"'
ok '... on that line: what is typed then replaces it' 'has programs.editor=bedit && has programs.viewer='
cfg 'programs.viewer=' 'programs.editor='
cp -- "$S" "$TMP/orig"
run 80x24 "${OPEN[@]}" 'type nosuch3' "$OK" "$ESC" 'run cp -- "$S" "$TMP/no"' 'snap box' "$OK" 'key kbChar y'
load box
ok 'Esc at the question is No; asked again at the next OK, Yes stores it' '[[ ${#BOXES[@]} == 1 && $Q == "ask nosuch3 was not found. Keep it anyway?"$'\''\n'\''"ask nosuch3 was not found. Keep it anyway?"$'\''\n'\'' ]] && same "$TMP/orig" "$TMP/no" && has programs.viewer=nosuch3'
cfg 'programs.viewer=' 'programs.editor='
cp -- "$S" "$TMP/orig"
run 80x24 "${OPEN[@]}" 'type nosuch4' "$NEXT" 'type nosuch5' "$OK" 'key kbChar y' 'key kbChar n' 'run cp -- "$S" "$TMP/no"' "$OK" 'key kbChar y' 'run cp -- "$S" "$TMP/yes"' \
    "${OPEN[@]}" "$CLR" 'type nosuch5' "$OK" 'key kbChar n' "$ESC"
a='ask nosuch4 was not found. Keep it anyway?' b='ask nosuch5 was not found. Keep it anyway?'
ok 'two bad lines: the upper one first; Yes for it and No for the lower, then OK again: only the lower' '[[ $Q == "$a"$'\''\n'\''"$b"$'\''\n'\''"$b"$'\''\n'\''* ]] && same "$TMP/orig" "$TMP/no" && has programs.viewer=nosuch4 "$TMP/yes" && has programs.editor=nosuch5 "$TMP/yes"'
ok 'a Yes holds only while that box is open: the next one asks again' '[[ $Q == "$a"$'\''\n'\''"$b"$'\''\n'\''"$b"$'\''\n'\''"$b"$'\''\n'\'' ]] && has programs.viewer=nosuch4'
cfg 'programs.viewer=' 'programs.editor=seteditor'
cp -- "$S" "$TMP/orig"
run 80x24 "${OPEN[@]}" 'type setviewer "a' "$OK" 'snap m' "$OK" 'run cp -- "$S" "$TMP/no"' 'snap box' "$CLR" 'type setviewer "a b"' "$OK"
load m; q=$FLAT
load box
ok 'an open quote: a message, the box open, nothing stored; then the closed one is taken' '[[ $q == *isnotclosedinsetviewer\"a* && ${#BOXES[@]} == 1 && $Q == "msg A \" is not closed in %s setviewer \"a"$'\''\n'\'' ]] && same "$TMP/orig" "$TMP/no" && has "programs.viewer=setviewer \"a b\""'

kt_test_section "042: two kfm"
# other KEY VALUE — a second kfm, in a shell of its own: reads the file, sets
# one value and writes
other() {
    env -u KBOOL_HOME "$BASH" -c 'export KBOOL_IMAGE=off; source "$1" || exit 1; KFM_SETTINGS=$4; fv.fm._cfgPath 1; fv.fm._cfgInit; fv.fm._cfgRead
        __FV_FM_D=("${__FV_FM_KF[@]}"); fv.fm._cfgSet "$2" "$3" && fv.fm._cfgSave' _ "$FM_UNIT" "$1" "$2" "$S" </dev/null
}
cfg 'programs.viewer=' 'programs.editor=seteditor'
run 80x24 'run other programs.viewer setviewer' "${OPEN[@]}" 'snap a' "$NEXT" 'run other programs.viewer "setviewer -B"' "$CLR" 'type bedit' "$OK" 'key kbDown' 'key kbF3'
load a
ok 'what B set before the box opened is in it' '[[ $FLAT == *Viewer*setviewer*Editor*seteditor* ]]'
ok 'B changes the other field while A'\''s box is open: after A'\''s OK both changes are in the file and in use' 'has "programs.viewer=setviewer -B" && has programs.editor=bedit && [[ $LOG == "setviewer -B a.txt|" ]]'

kt_test_section "042: what is not written is told"
RUNENV=(KFM_SETTINGS=)
rm -f -- "$S"
run 80x24 "${OPEN[@]}" 'type setviewer' "$OK" 'snap m' "$OK" 'key kbDown' 'key kbF3'
RUNENV=()
load m
ok 'settings off: OK says this session only, F3 uses the value' '[[ $FLAT == *thissessiononly* && $LOG == "setviewer a.txt|" && ! -e $S ]]'
cfg 'programs.editor='
cp -- "$S" "$TMP/orig"
run 80x24 'run __FV_FM_CFGRO=1' "${OPEN[@]}" "$NEXT" 'type bedit' "$OK" "$OK" 'run cp -- "$S" "$TMP/after"; __FV_FM_CFGRO=' 'key kbDown' 'key kbF4' 'run __FV_FM_CFGRO=1'
ok 'read only: this session only, the file as it was, F4 uses the value' '[[ $Q == "msg These values hold for this session only"* && $LOG == "bedit a.txt|" ]] && same "$TMP/orig" "$TMP/after"'
# (root, and a file that is not root's: the ownership test says so)
ORIG_OWN=$(declare -f fv.fm._cfgOwn)
fv.fm._cfgOwn() { return 1; }
__FV_FM_UID=0
cfg 'programs.viewer=setviewer'
run 80x24 "${OPEN[@]}" "$NEXT" 'type bedit' "$OK" "$OK" 'key kbDown' 'key kbF4' 'key kbF3'
__FV_FM_UID=''
eval "$ORIG_OWN"
ok 'root, another'\''s file: this session only; its program line stays, F4 uses the value set' '[[ $Q == "msg These values hold for this session only"* && $LOG == "bedit a.txt|fakepager a.txt|" ]] && has programs.viewer=setviewer && ! has programs.editor=bedit'
cfg 'programs.editor=seteditor'
run 80x24 'run rm -f -- "$S"; mkdir -- "$S"' "${OPEN[@]}" "$NEXT" "$CLR" 'type bedit' "$OK" 'snap m1' "$OK" \
    "${OPEN[@]}" "$OK" 'snap m2' "$OK" \
    'run rmdir -- "$S"' "${OPEN[@]}" "$OK" 'run cp -- "$S" "$TMP/after"'
load m1; a=$FLAT
load m2
ok 'a write that fails is told at OK, and at the next OK too while the value waits' '[[ $a == *Thesettingsarenotsaved:itisnotaregularfile* && $FLAT == *Thesettingsarenotsaved* ]]'
ok '... an OK with no change then writes the waiting value' 'has programs.editor=bedit "$TMP/after" && [[ $(printf %s "$Q" | grep -c "^msg ") == 2 ]]'

kt_test_section "042: check box, radio buttons (a group of the test's)"
ORIG_T=("${__FV_FM_CFGT[@]}") ORIG_G=("${__FV_FM_CFGG[@]}")
__FV_FM_CFGT+=('t.flag|bool|0|0;1|__T_FLAG|tg|~S~witch it on|~S~witch'
    't.pick|list|b|a=~A~lpha;b=~B~eta;c=Gamma|__T_PICK|tg|~P~ick one|~P~ick'
    't.wide|list|x|x=the first of the choices;y=the second of the choices|__T_WIDE|tg|Wide|Wide')
__FV_FM_CFGG+=('tg|~T~est group...|The test group')
TG=('key kbF9' 'key kbChar o' 'key kbChar t')
cfg
run 80x24 "${TG[@]}" 'snap a' 'key kbChar  ' "$NEXT" 'key kbDown' "$OK" 'run cp -- "$S" "$TMP/after"' "${TG[@]}" 'snap b' "$OK" 'run cp -- "$S" "$TMP/again"'
load a; a=$TXT
load b
ok 'the group is an item of Options; its box: a check box, radio buttons with their labels, the value marked' '[[ $a == *"The test group"*"[ ] Switch it on"*"Pick one"*"( ) Alpha"*"(*) Beta"*"( ) Gamma"*Wide*"(*) the first of the choices"* ]]'
ok 'Space and Down, OK: both written; reopened they show it; OK again changes nothing' 'has t.flag=1 "$TMP/after" && has t.pick=c "$TMP/after" && has t.wide=x "$TMP/after" && [[ $TXT == *"[X] Switch it on"*"(*) Gamma"* ]] && same "$TMP/after" "$TMP/again"'
cfg t.flag=1 t.pick=a t.wide=y
run 40x12 "${TG[@]}" 'snap a' 'key kbChar  ' "$NEXT" "$NEXT" 'key kbDown' "$ESC"
a=$(whole a 40 12; echo $?)
load a
ok 'the same group at 40x12: the box whole, the marks as the file has them; Esc keeps them' '[[ $a == 0 && $TXT == *"[X] Switch"*"(*) Alpha"*"(*) the second of the choices"*OK*Cancel* ]] && has t.flag=1 && has t.pick=a && has t.wide=y && has "# mine"'
__FV_FM_CFGT=("${ORIG_T[@]}") __FV_FM_CFGG=("${ORIG_G[@]}")

kt_test_section "042: the screen"
cfg 'programs.viewer=' 'programs.editor='
run 80x24 'key kbF9' 'snap bar' "$ESC" "${OPEN[@]}" 'snap box' "$ESC" 'rsz 43 14' 'key kbF9' 'snap b43' "$ESC" 'rsz 42 14' 'key kbF9' 'snap b42' "$ESC" \
    'rsz 40 12' 'key kbF9' 'snap b40' 'key kbChar o' 'snap opt' "$ESC" "$ESC" "${OPEN[@]}" 'snap small' "$ESC"
a=$(whole box 80 24; echo $?) b=$(whole small 40 12; echo $?)
load box; box=$TXT
load small
ok 'the box at 80x24 with the long labels, at 40x12 with the short ones: whole, both lines and both buttons' '[[ $a == 0 && $b == 0 && $box == *"Viewer (F3), empty: \$PAGER or less"*"Editor (F4), empty: \$VISUAL, \$EDITOR or vi"*OK*Cancel* && $TXT == *"Viewer; empty: \$PAGER or less"*"Editor; empty: \$VISUAL, \$EDITOR, vi"*OK*Cancel* ]]'
load bar; a=${ROW[0]}
load b43; b=${ROW[0]}
load b42; c=${ROW[0]}
load b40; d=${ROW[0]}
load opt
ok 'the bar: Command from 43 columns, Cmd below; Right in sight; Options has the group' '[[ $a == " Left  File  Command  Options  Help  Right "* && $b == " Left  File  Command  Options  Help  Right " && $c == " Left  File  Cmd  Options  Help  Right "* && $d == " Left  File  Cmd  Options  Help  Right "* && $TXT == *"Viewer and editor..."* ]]'
run 80x24 "${OPEN[@]}" 'key kbAltE e' 'type bedit' 'key kbAltV v' 'type setviewer' "$OK"
ok 'hot letters: Alt+E and Alt+V go to their lines' 'has programs.viewer=setviewer && has programs.editor=bedit'
cfg 'programs.viewer=' 'programs.editor='
run 80x24 'snap p80' "${OPEN[@]}" 'type setviewer' 'rsz 100 30' 'snap big' 'rsz 40 12' 'snap cover' 'rsz 80 24' 'snap back' "$NEXT" 'type bedit' "$OK" \
    'rsz 100 30' 'snap p100' 'key kbTab' "${OPEN[@]}" 'rsz 80 24' 'snap t80' "$ESC" 'snap u80'
x=0 y=0 w=0 h=0
load big
read -r x y w h <<< "${BOXES[0]-0 0 0 0}"
a="$W $x $y $FLAT"
load cover; b=$FLAT
a2=$(whole back 80 24; echo $?)
ok 'a resize while the box is open: centred; larger than the window: the cover; back: whole, the text kept, OK stores it' '[[ $a == "100 $(( (100 - w) / 2 )) $(( (28 - h) / 2 )) "*setviewer* && $b == *Thewindowistoosmall* && $a2 == 0 ]] && has programs.viewer=setviewer && has programs.editor=bedit'
# (the prompt's row, `DIR$`, is the last but one)
load p80; a=${ROW[H-2]}
load p100; b=${ROW[H-2]}
load big; c=${ROW[H-2]}
load back; d=${ROW[H-2]}
load t80; e=${ROW[H-2]}
load u80
ok 'the prompt too is cut for the new width while a box is open (L-11), for either panel' '[[ $a == *"$"* && $b == *"$"* && ${a%%\$*} != "${b%%\$*}" && $c == "$b" && $d == "$a" && $e == "${ROW[H-2]}" && $e == "$a" ]]'

kt_test_log "042_SettingsBox.sh completed"
