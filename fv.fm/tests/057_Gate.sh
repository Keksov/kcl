#!/usr/bin/env bash
# 057_Gate.sh - the gate of a plugin's panel (stage P2a; plan
# docs/dev/fm/plugins/PLAN.md §3.4): the table __FV_FM_GATE is complete (a row
# for every word of the dispatchers, every command and every key, and no other),
# and every row does what it says, with a plugin whose `Can` says no and with one
# that says yes (it counts itself then: 071_PluginCount.sh). The plugin is the tests' own (fm_tstplug.sh), its entries named
# like real files of its base folder. What the single places do (Space, F3, the
# box of F5 / F6): 058_GateBox.sh.

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fm_testlib.sh"
fm_init "$(basename "$0" .sh)" "$@"
source "$FM_TESTS_DIR/fm_steplib.sh"
source "$FM_TESTS_DIR/fm_pluglib.sh"
source "$FM_TESTS_DIR/fm_tstlib.sh"

WINDOWS=$WIN
# (the viewer and the editor write into the file they are given)
printf '%s\n' '#!/usr/bin/env bash' 'printf viewed >> "$1"' > "$TMP/pg.sh"
printf '%s\n' '#!/usr/bin/env bash' 'printf edited >> "$1"' > "$TMP/ed.sh"
chmod +x "$TMP/pg.sh" "$TMP/ed.sh"
export PAGER=$TMP/pg.sh VISUAL=$TMP/ed.sh
MSG0=1
# (what can be packed depends on the tools here: 082_Pack.sh)
fv.fm._pkEnds() { fmpk_x=(.zip); }

# ---- the table as it has to be --------------------------------------------------
declare -A W=()
row() {   # WORD KEY...
    local w=$1 k
    shift
    for k; do W[$k]=$w; done
}
row enter p:enter p:into p:dbl
row up p:up
row mark p:sel0 p:sel1 p:inv p:space p:rclick c:cmFmSel0 c:cmFmSel1 c:cmFmSeli
row list p:reread p:swap p:dot c:cmFmSet0 c:cmFmSet1 c:cmFmRead0 c:cmFmRead1 c:cmFmSwap c:cmFmSearch a:kbCtrlS a:kbAlt
row go p:drive0 p:drive1 p:book p:places p:connect c:cmFmConnect c:cmFmDrive0 c:cmFmDrive1 c:cmFmPlaces c:cmFmBook
row count p:stat c:cmFmStat
row line l:key l:paste l:clip l:cx l:old l:new l:list l:run c:cmFmHist a:kbCtrlC
row names l:p l:t l:P l:T c:cmFmNamesp c:cmFmNamest c:cmFmOtherp c:cmFmOthert
row view c:cmFmView
row edit c:cmFmEdit
row new c:cmFmNew
row mkdir c:cmFmMkdir
row delete c:cmFmDelete
row copyout c:cmFmCopy
row moveout c:cmFmRenMov
row rename c:cmFmRename
row unpack c:cmFmUnpack
row pack c:cmFmPack
row test c:cmFmTest
row app c:cmMenu c:cmFmHelp c:cmFmAbout c:cmFmOpt c:cmFmUserMenu c:cmFmScreen a:kbCtrlO
row move a:kbTab
row skip p:drop l:drop l:bad c:cmQuit c:cmResizeApp c:cmPasteText
# (the commands of a box: no dispatcher names them)
BOX=(cmFmMenuOff cmFmNext cmFmConf1 cmFmConf2 cmFmConf3 cmFmConf4 cmFmConf5)
for k in "${BOX[@]}"; do row skip "c:$k"; done

# sorted NAME... — REPLY = the names, each once, in byte order, blanks between
sorted() {
    local -a a=()
    REPLY=''
    (( $# )) || return 0
    mapfile -t a < <(printf '%s\n' "$@" | LC_ALL=C sort -u)
    REPLY="${a[*]}"
}

# scan PREFIX REGEX TEXT — every match's first group, not before a `*` or `?`,
# a class `[01]` written out, into the array GOT as PREFIX:WORD
scan() {
    local s=$3 m w after c i
    while [[ $s =~ $2 ]]; do
        m=${BASH_REMATCH[0]} w=${BASH_REMATCH[1]}
        s=${s#*"$m"}
        after=${s:0:1}
        if [[ $after == '*' || $after == '?' ]]; then continue; fi
        if [[ $w == *'['*']' ]]; then
            c=${w#*[} c=${c%]}
            for (( i = 0; i < ${#c}; i++ )); do GOT+=("$1:${w%%[*}${c:i:1}"); done
        else GOT+=("$1:$w"); fi
    done
}

# rows_of PREFIX — REPLY = the table's keys with that prefix, sorted
rows_of() {
    local k
    local -a a=()
    for k in "${!__FV_FM_GATE[@]}"; do if [[ $k == "$1":* ]]; then a+=("$k"); fi; done
    sorted "${a[@]}"
}

kt_test_section "057: the table is complete"
# (the menu as it is made, for both panels, on two heights: the submenus differ)
: > "$TMP/menu"
for size in 80x25 80x12; do
    SIZE=$size
    run 'run __fvm_l=(); fv.fm._mlist; printf "%s\n" "${__fvm_l[@]}" >> "$TMP/menu"'
done
SIZE=80x24
mapfile -t menu < "$TMP/menu"
GOT=()
ASSIGN='__fvm_a=["'"'"']?([A-Za-z0-9]+)'
scan p "$ASSIGN" "$(declare -f fv.fm._pAct)"
sorted "${GOT[@]}"; g=$REPLY; rows_of p
ok 'a row for every word of the panel'"'"'s keys, and no other' '[[ -n $g && $g == "$REPLY" ]]'
GOT=()
scan l "$ASSIGN" "$(declare -f fv.fm._clRoute)"
sorted "${GOT[@]}"; g=$REPLY; rows_of l
ok 'a row for every word of the command line, and no other' '[[ -n $g && $g == "$REPLY" ]]'

# (every key the three functions name, written out: a new one is seen here even
# when it assigns no word)
# keys FUNCTION — REPLY = its kb... words, a class as it stands
keys() {
    local s w
    local -a a=()
    s=$(declare -f "$1")
    while [[ $s =~ (kb[A-Za-z0-9]*(\[[A-Z]+\])?) ]]; do
        w=${BASH_REMATCH[1]} s=${s#*"${BASH_REMATCH[0]}"}
        a+=("$w")
    done
    sorted "${a[@]}"
}
keys fv.fm._pAct; g=$REPLY
sorted kbEnter kbCtrlPgDn kbCtrlPgUp kbCtrlR kbCtrlU kbCtrlL kbBack kbAltPeriod kbAltF1 kbAltF2 kbCtrlD kbAltDown \
    kbCtrlF 'kbCtrl[EXAGV]' kbChar
ok "the panel's keys are the ones written out here" '[[ $g == "$REPLY" ]]'
keys fv.fm._clRoute; g=$REPLY
sorted kbCtrlC kbCtrlP kbCtrlT kbCtrlX kbAltEnter kbAltP kbAltN kbAltH kbShiftIns kbChar kbUnknown kbEnter \
    kbDown kbUp kbPgDn kbPgUp kbHome kbEnd kbLeft kbRight kbBack kbDel kbCtrlLeft kbCtrlRight kbCtrlY
ok "the command line's keys are the ones written out here" '[[ $g == "$REPLY" ]]'
keys fv.fm._qs; g=$REPLY
sorted kbAlt kbAltPeriod 'kbAlt[PNH]' kbAltX kbBack kbChar kbCtrlC kbCtrlS kbEsc
ok "the quick search's keys are the ones written out here" '[[ $g == "$REPLY" ]]'

# acting FUNCTION WORD — the arms of `case WORD` (the key case) in FUNCTION that
# do more than assign __fvm_a: ARMS their patterns, SEEN the number of arms
acting() {
    local line t depth=0 want=0 arm=''
    ARMS='' SEEN=0
    while IFS= read -r line; do
        t=${line#"${line%%[![:space:]]*}"} t=${t%"${t##*[![:space:]]}"}
        if (( ! depth )); then
            if [[ $t == "case $2 in" ]]; then depth=1 want=1; fi
            continue
        fi
        if (( want )); then
            want=0
            if [[ $t == esac* ]]; then
                depth=$(( depth - 1 ))
                (( depth )) || break
            elif (( depth == 1 )); then arm=${t%')'} SEEN=$(( SEEN + 1 )); fi
            continue
        fi
        case $t in
            'case '*' in') depth=$(( depth + 1 )) want=1 ;;
            ';;') want=1 ;;
            'if '*'; then'|fi|'fi;'|else) ;;
            __fvm_a=*) if [[ $t == *' '* ]]; then ARMS+="$arm "; fi ;;
            *) if [[ " $ARMS" != *" $arm "* ]]; then ARMS+="$arm "; fi ;;
        esac
    done <<< "$(declare -f "$1")"
}
acting fv.fm._pAct '$FV_EV_KEY'
ok "no arm of the panel's keys acts at once" '(( SEEN == 15 )) && [[ -z $ARMS ]]'
# (kbEnter reads the line, and empties one of blanks: the one exception)
acting fv.fm._clRoute '$__fvm_k'
ok "no arm of the command line's keys acts at once, but Enter's" '(( SEEN == 10 )) && [[ $ARMS == "kbEnter " ]]'

CMRE='(cm[A-Z][A-Za-z0-9]*(\[[01ipt]+\])?)'
GOT=()
scan c "$CMRE" "$(declare -f fv.fm._appEvent)"
scan c "$CMRE" "$(declare -f fv.fm._mcmd)"
scan c "$CMRE" "$(declare -f fv.fm._initStatus)"
for m in "${menu[@]}"; do if [[ $m == cm[A-Z]* ]]; then GOT+=("c:${m%%_*}"); fi; done
for k in "${BOX[@]}"; do GOT+=("c:$k"); done
sorted "${GOT[@]}"; g=$REPLY; rows_of c
ok 'a row for every command of the dispatchers, the menu and the key bar, and no other' \
    '(( ${#menu[@]} > 100 )) && [[ $g == "$REPLY" ]]'
UNIT=''
for f in "${FM_PARTS[@]}"; do { IFS= read -r -d '' s < "$f" || :; } 2>/dev/null; UNIT+=$s; done
gone=''
for k in "${BOX[@]}"; do
    if [[ $UNIT != *"$k"* && $UNIT != *'cmFmConf$'* ]]; then gone+=" $k"; fi
done
ok "the commands of a box are in the unit" '[[ -z $gone && $UNIT == *cmFmConf1* && $UNIT == *cmFmMenuOff* ]]'
GOT=()
scan a '(kb[A-Z][A-Za-z0-9]*)' "$(declare -f fv.fm._appEvent)"
# (here `kbAlt*` is every Alt key: the row kbAlt)
s=$(declare -f fv.fm._appEvent)
if [[ $s == *'kbAlt*'* ]]; then GOT+=(a:kbAlt); fi
sorted "${GOT[@]}"; g=$REPLY; rows_of a
ok 'a row for every key TFmApp.HandleEvent takes itself, and no other' '[[ $g == "$REPLY" ]]'
a=() b=()
for k in "${!W[@]}"; do a+=("$k=${W[$k]}"); done
for k in "${!__FV_FM_GATE[@]}"; do b+=("$k=${__FV_FM_GATE[$k]}"); done
sorted "${a[@]}"; g=$REPLY; sorted "${b[@]}"
ok 'the whole table' '[[ $g == "$REPLY" ]]'

# ---- the steps of every row -------------------------------------------------------
# def ID [SETUP...] @ ACTION... [% AFTER...] — the steps of the row ID (a `#...`
# tells two of one row apart); what the gate is asked counts from the `@`
declare -A S_=() A_=() P_=()
IDS=()
def() {
    local id=$1 part=S x
    local -a s=() a=() p=()
    shift
    for x; do
        case $x in
            @) part=A ;;
            %) part=P ;;
            *) case $part in S) s+=("$x") ;; A) a+=("$x") ;; P) p+=("$x") ;; esac ;;
        esac
    done
    local IFS=$'\n'
    IDS+=("$id") S_[$id]="${s[*]}" A_[$id]="${a[*]}" P_[$id]="${p[*]}"
}
CLR='key kbCtrlC'
def p:enter @ 'key kbEnter'
def p:into @ 'key kbCtrlPgDn'
def p:dbl @ 'at zq_run.sh' "${dbl[@]}"
def p:up 'run T_UP_RC=0 T_UP=x' @ 'key kbBack' % 'run unset T_UP_RC T_UP'
def p:sel0 @ 'key kbChar -' "$ENTER"
def p:sel1 @ 'key kbChar +' "$ENTER"
def p:inv @ 'key kbChar *'
def p:space @ 'key kbChar  '
def p:rclick @ 'at zq_run.sh' 'down right' 'up'
def p:reread @ 'key kbCtrlR'
def p:swap @ 'key kbCtrlU' % 'run fv.fm._swap'
def p:dot @ 'key kbAltPeriod' % 'key kbAltPeriod'
if (( WINDOWS )); then
    def p:drive0 @ 'key kbAltF1' "$ESC"
    def p:drive1 @ 'key kbAltF2' "$ESC"
fi
def p:book @ 'key kbCtrlD' "$ESC"
def p:places @ 'key kbAltDown' "$ESC"
def p:stat @ 'key kbCtrlL' "$ESC"
def p:connect @ 'key kbCtrlF' "$ESC"
def p:drop @ 'key kbCtrlE'
def l:key @ 'type a' % "$CLR"
def l:paste @ 'cmd cmPasteText zz' % "$CLR"
def l:clip 'run FV_CLIPBOARD=zz' @ 'key kbShiftIns' % "$CLR"
def l:cx @ 'key kbCtrlX' % 'key kbChar q'
def l:drop 'key kbCtrlX' @ 'key kbChar q'
def l:old @ 'key kbAltP' % "$CLR"
def l:new @ 'key kbAltN' % "$CLR"
def l:list @ 'key kbAltH' "$ESC"
def l:run 'type :' @ "$ENTER"
def l:bad "run FV_KEY_SEQ=\$'\\xff'" @ 'key kbUnknown'
def l:p 'key kbCtrlX' @ 'key kbChar p' % "$CLR"
def l:t 'key kbCtrlX' @ 'key kbChar t' % "$CLR"
def l:P 'key kbCtrlX' @ 'key kbCtrlP' % "$CLR"
def l:T 'key kbCtrlX' @ 'key kbCtrlT' % "$CLR"
# (the key bar's key and the command)
def 'c:cmFmView#k' @ 'key kbF3'
def c:cmFmView @ 'cmd cmFmView'
def 'c:cmFmEdit#k' @ 'key kbF4'
def c:cmFmEdit @ 'cmd cmFmEdit'
def 'c:cmFmNew#k' @ 'key kbShiftF4' "$ESC"
def c:cmFmNew @ 'cmd cmFmNew' "$ESC"
def 'c:cmFmMkdir#k' @ 'key kbF7' "$ESC"
def c:cmFmMkdir @ 'cmd cmFmMkdir' "$ESC"
def 'c:cmFmDelete#k' @ 'key kbF8' "$ESC"
def c:cmFmDelete @ 'cmd cmFmDelete' "$ESC"
def 'c:cmFmCopy#k' @ 'key kbF5' "$ESC"
def c:cmFmCopy @ 'cmd cmFmCopy' "$ESC"
def 'c:cmFmRenMov#k' @ 'key kbF6' "$ESC"
def c:cmFmRenMov @ 'cmd cmFmRenMov' "$ESC"
def 'c:cmFmRename#k' @ 'key kbShiftF6' "$ESC"
def c:cmFmRename @ 'cmd cmFmRename' "$ESC"
def 'c:cmFmUnpack#k' @ 'key kbAltF9' "$ESC"
def c:cmFmUnpack @ 'cmd cmFmUnpack' "$ESC"
def 'c:cmFmPack#k' @ 'key kbAltF5' "$ESC"
def c:cmFmPack @ 'cmd cmFmPack' "$ESC"
def 'c:cmMenu#k' @ 'key kbF9' "$ESC"
def c:cmMenu @ 'cmd cmMenu' "$ESC"
def 'c:cmFmHelp#k' @ 'key kbF1' "$ESC"
def c:cmFmHelp @ 'cmd cmFmHelp' "$ESC"
def 'c:cmFmUserMenu#k' @ 'key kbF2' "$ESC"
def c:cmFmUserMenu @ 'cmd cmFmUserMenu' "$ESC"
def c:cmFmAbout @ 'cmd cmFmAbout' "$ESC"
fv.fm._cfgRow "${__FV_FM_CFGG[0]}"
def c:cmFmOpt @ "cmd cmFmOpt_${__fvm_rf[0]}" "$ESC"
def c:cmFmScreen @ 'cmd cmFmScreen' "$ESC"
def c:cmFmTest @ 'cmd cmFmTest' "$ESC"
def c:cmFmStat @ 'cmd cmFmStat' "$ESC"
def c:cmFmSel0 @ 'cmd cmFmSel0' "$ENTER"
def c:cmFmSel1 @ 'cmd cmFmSel1' "$ENTER"
def c:cmFmSeli @ 'cmd cmFmSeli'
def c:cmFmSet0 @ 'cmd cmFmSet0_rev_1' % 'run fv.fm._set 0 rev 0'
def c:cmFmSet1 @ 'cmd cmFmSet1_rev_1' % 'run fv.fm._set 1 rev 0'
def c:cmFmRead0 @ 'cmd cmFmRead0'
def c:cmFmRead1 @ 'cmd cmFmRead1'
def c:cmFmSwap @ 'cmd cmFmSwap' % 'run fv.fm._swap'
def c:cmFmSearch @ 'cmd cmFmSearch' "$ESC"
def c:cmFmDrive0 @ 'cmd cmFmDrive0' "$ESC"
def c:cmFmDrive1 @ 'cmd cmFmDrive1' "$ESC"
def c:cmFmPlaces @ 'cmd cmFmPlaces' "$ESC"
def c:cmFmBook @ 'cmd cmFmBook' "$ESC"
def c:cmFmConnect @ 'cmd cmFmConnect' "$ESC"
def c:cmFmHist @ 'cmd cmFmHist' "$ESC"
def c:cmFmNamesp @ 'cmd cmFmNamesp' % "$CLR"
def c:cmFmNamest @ 'cmd cmFmNamest' % "$CLR"
def c:cmFmOtherp @ 'cmd cmFmOtherp' % "$CLR"
def c:cmFmOthert @ 'cmd cmFmOthert' % "$CLR"
for k in "${BOX[@]}"; do def "c:$k" @ "cmd $k"; done
def c:cmResizeApp @ 'rsz 80x24'
def c:cmPasteText @ 'cmd cmPasteText zz' % "$CLR"
def a:kbTab @ 'key kbTab' 'key kbTab'
def a:kbCtrlC @ 'key kbCtrlC'
def a:kbCtrlO @ 'key kbCtrlO' "$ESC"
def a:kbCtrlS @ 'key kbCtrlS' "$ESC"
def a:kbAlt @ 'key kbAltZ z' "$ESC"
# (the last one: kfm ends)
def c:cmQuit @ 'cmd cmQuit'

miss=''
for k in "${!W[@]}"; do
    if [[ $k == p:drive? ]] && (( ! WINDOWS )); then continue; fi
    if [[ -z ${A_[$k]-} ]]; then miss+=" $k"; fi
done
kt_test_start 'every row has its steps'
if [[ -z $miss ]]; then kt_test_pass ok; else kt_test_fail "no steps:$miss"; fi

# ---- the counters ---------------------------------------------------------------
# (what starts something: each call is noted)
for f in fv.fm._exec fv.fm._shell fv.fm.jobNew tjob.add tjob.hold fv.fm._mkd fv.fm._input fv.fm._confirm fv.fm._cpDlg fv.fm._count fv.fm._lgView; do
    eval "t_$(declare -f "$f")"
    eval "$f() { printf '%s|' $f >> \"\$TMP/started\"; t_$f \"\$@\"; }"
done
eval "t_$(declare -f fv.fm._gate)"
fv.fm._gate() { printf '%s %s;' "$1" "$2" >> "$TMP/gate"; t_fv.fm._gate "$@"; }

# (what an allowed row runs: each call is noted)
for f in fv.fm._enter fv.fm._up fv.fm._sel fv.fm._space fv.fm._markAt fv.fm._again fv.fm._swap fv.fm._set \
    fv.fm._drive fv.fm._connect fv.fm._books fv.fm._recents fv.fm._names fv.fm._hist fv.fm._run fv.fm._menu fv.fm._keys \
    fv.fm._about fv.fm._sbox fv.fm._qs fv.app.showMainScreen fv.msgbox.messageBox fv.views.focusNext; do
    eval "r_$(declare -f "$f")"
    eval "$f() { printf '%s|' $f >> \"\$TMP/ran\"; r_$f \"\$@\"; }"
done
# PROOF[ID] — what shows that the row ID was let through: a function that ran,
# `line` (the command line changed), `msg:TEXT`, `cx` (Ctrl+X waits), `ncc` (the
# Ctrl+C count), `-` (the row does nothing)
declare -A PROOF=()
proof() { local w=$1 k; shift; for k; do PROOF[$k]=$w; done; }
proof fv.fm._enter p:enter p:into p:dbl
proof fv.fm._up p:up
proof fv.fm._sel p:sel0 p:sel1 p:inv c:cmFmSel0 c:cmFmSel1 c:cmFmSeli
proof fv.fm._space p:space
proof fv.fm._markAt p:rclick
proof fv.fm._again p:reread c:cmFmRead0 c:cmFmRead1
proof fv.fm._swap p:swap c:cmFmSwap
proof fv.fm._set p:dot c:cmFmSet0 c:cmFmSet1
proof fv.fm._drive p:drive0 p:drive1 c:cmFmDrive0 c:cmFmDrive1
proof fv.fm._books p:book c:cmFmBook
proof fv.fm._connect p:connect c:cmFmConnect
proof fv.fm._recents p:places l:list c:cmFmPlaces c:cmFmHist
proof line l:key l:paste l:clip c:cmPasteText
proof cx l:cx
proof fv.fm._hist l:old l:new
proof fv.fm._run l:run
proof 'msg:Not typed' l:bad
proof fv.fm._names l:p l:t l:P l:T c:cmFmNamesp c:cmFmNamest c:cmFmOtherp c:cmFmOthert
proof fv.fm._menu c:cmMenu 'c:cmMenu#k'
proof fv.fm._keys c:cmFmHelp 'c:cmFmHelp#k'
proof fv.fm._about c:cmFmAbout
proof fv.fm._sbox c:cmFmOpt
proof fv.msgbox.messageBox c:cmFmUserMenu 'c:cmFmUserMenu#k'
proof fv.app.showMainScreen c:cmFmScreen a:kbCtrlO
proof fv.fm._qs c:cmFmSearch a:kbCtrlS a:kbAlt
proof fv.views.focusNext a:kbTab
proof ncc a:kbCtrlC
proof fv.fm._cpDlg c:cmFmCopy 'c:cmFmCopy#k' c:cmFmRenMov 'c:cmFmRenMov#k' c:cmFmUnpack 'c:cmFmUnpack#k' c:cmFmPack 'c:cmFmPack#k'
# (nothing to do: what is dropped, and the commands of a box)
proof - p:drop l:drop c:cmResizeApp c:cmQuit
for k in "${BOX[@]}"; do proof - "c:$k"; done

# chk0 N — a step's: what panel N and the command line show, the notes emptied
chk0() {
    local -n __cd=__FMFV_${1}_dn __cm=__FMFV_${1}_marks
    local keep=$RESULT
    fv.dialogs.getText "$__FV_FM_CMD"
    CSEE="${__FV_FM_D[$1]}|${__cd[*]}|${!__cm[*]}" CLINE=$RESULT
    : > "$TMP/gate"; : > "$TMP/started"; : > "$ASKED"; : > "$TLOG"; : > "$TMP/ran"
    CNCC=$__FV_FM_NCC
    RESULT=$keep
}
# chk1 ID N — a step's: one record: ID, the gate's calls, the messages, the
# plugin's calls, what was started, whether panel N and the line are as before
chk1() {
    local -n __cd=__FMFV_${2}_dn __cm=__FMFV_${2}_marks
    local keep=$RESULT g='' q='' c='' st='' ran='' same=1 line=1 cx=$__FV_FM_CX ncc=0
    fv.dialogs.getText "$__FV_FM_CMD"
    { IFS= read -r -d '' g < "$TMP/gate" || :; } 2>/dev/null
    { IFS= read -r -d '' q < "$ASKED" || :; } 2>/dev/null
    { IFS= read -r -d '' c < "$TLOG" || :; } 2>/dev/null
    { IFS= read -r -d '' st < "$TMP/started" || :; } 2>/dev/null
    { IFS= read -r -d '' ran < "$TMP/ran" || :; } 2>/dev/null
    if (( __FV_FM_NCC != CNCC )); then ncc=1; fi
    if [[ $CSEE != "${__FV_FM_D[$2]}|${__cd[*]}|${!__cm[*]}" ]]; then same=0; fi
    if [[ $CLINE != "$RESULT" ]]; then line=0; fi
    printf '%s\0' "$1" "$g" "$q" "$c" "$st" "$same" "$line" "|$ran$st" "$cx" "$ncc" >> "$TMP/res"
    RESULT=$keep
}

declare -A PHRASE=([view]='view in' [edit]='edit in' [new]='make a file in' [mkdir]='make a folder in' [delete]='delete in'
    [rename]='rename in' [count]='count in' [copyout]='copy from' [moveout]='move from' [names]='insert names from' [unpack]='unpack in' [pack]='pack from' [test]=test)
YES=' move enter up mark list go line app skip '

# rowrun NAME PLUGIN CANRC ID... — the steps of the IDs in one run, the plugin in
# panel PLUGIN (0: active; 1: the other one), `Can` returning CANRC; then a test
# for each ID
rowrun() {
    local name=$1 pp=$2 canrc=$3 id key n word why eg ec want last='' before after w
    shift 3
    local -a steps=("run T_BASE=\$P T_CAN='no way here' T_CAN_RC=$canrc" "run po $pp tst x") s=() r=()
    fresh
    mk_fx
    if (( pp )); then L=$D2 R=$P; else L=$P R=$D2; fi
    fmt_manifest "$FX" before
    for id; do
        if (( pp )); then steps+=('run fv.fm._focus 0 zq_other'); else steps+=('run fv.fm._focus 0 zq_notes'); fi
        mapfile -t s <<< "${S_[$id]}"
        if [[ -n ${S_[$id]} ]]; then steps+=("${s[@]}"); fi
        steps+=("run chk0 $pp")
        # (after cmQuit no step is run: the last state `run` reads is written now)
        if [[ $id == c:cmQuit ]]; then steps+=('run st_ end'); fi
        mapfile -t s <<< "${A_[$id]}"
        steps+=("${s[@]}")
        if [[ $id == c:cmQuit ]]; then last=$id; continue; fi
        steps+=("run chk1 $id $pp")
        mapfile -t s <<< "${P_[$id]}"
        if [[ -n ${P_[$id]} ]]; then steps+=("${s[@]}"); fi
    done
    rm -f -- "$TMP/res" "$TMP/gate" "$TLOG" "$TMP/rc"
    run "${steps[@]}"
    fmt_manifest "$FX" after
    ok "$name: the fixture is as before, nothing was missed" '[[ $before == "$after" ]]'
    local run_rc=$FM_RC run_err=$FM_ERR$OUT run_bad=$BAD
    mapfile -d '' -t r < "$TMP/res"
    local -A got=()
    local i
    for (( i = 0; i + 9 < ${#r[@]}; i += 10 )); do got[${r[i]}]=$i; done
    for id; do
        key=${id%#*} n=0
        case $key in l:[PT]|c:cmFmOther?|c:cmFmSet1|c:cmFmRead1|c:cmFmDrive1) n=1 ;; esac
        word=${W[$key]}
        eg="$n $key;"
        case $key in
            p:dbl) eg='0 p:dbl;0 p:enter;' ;;
            a:*|c:cmQuit|c:cmResizeApp) eg='' ;;
            c:cmPasteText) eg='0 l:paste;' word=line ;;
        esac
        if [[ $id == "$last" ]]; then
            g=''
            { IFS= read -r -d '' g < "$TMP/gate" || :; } 2>/dev/null
            kt_test_start "$name: $id"
            if [[ -z $g && $run_rc == 0 && -z $run_err$run_bad ]]; then kt_test_pass ok; else kt_test_fail "gate [$g] rc [$run_rc] [$run_err]"; fi
            continue
        fi
        i=${got[$id]-}
        kt_test_start "$name: $id"
        if [[ -z $i ]]; then kt_test_fail "no record (rc [$run_rc] err [$run_err] bad [$run_bad])"; continue; fi
        local g=${r[i+1]} q=${r[i+2]} c=${r[i+3]} st=${r[i+4]} same=${r[i+5]} line=${r[i+6]} ran=${r[i+7]} cx=${r[i+8]} ncc=${r[i+9]} why=''
        if [[ $g != "$eg" ]]; then why+=" gate [$g] for [$eg]"; fi
        if (( n == pp )) && [[ $YES != *" $word "* ]]; then
            # (refused: the box, the plugin asked once, nothing started, nothing changed)
            if [[ $word == names ]]; then ec='' want='its names are no files'
            elif [[ $word == unpack ]]; then ec='' want='this is no archive, F5 copies from it'
            elif [[ $word == pack ]]; then ec='' want='copy it to a folder first (F5)'
            else
                ec="Can1 $word x|" want='no way here'
                if (( ! canrc )); then want='kfm cannot do this in a plugin yet'; fi
                # (a yes for count: the plugin's own Count, of what is marked by then; never kfm's)
                # (one for view: its Get)
                if (( ! canrc )) && [[ $word == view ]]; then ec+='Get1 x zq_notes|' want='the plugin cannot copy out'; fi
                if (( ! canrc )) && [[ $word == count ]]; then ec+='Count1 x zq_notes zq_run.sh|' want='the plugin cannot count'; fi
            fi
            if [[ $want == *'copy out' ]]; then want="msg Cannot view zq_notes: $want|"
            else want="msg Cannot ${PHRASE[$word]} tst: $want|"; fi
            # (one for test: its Test, and the reason in the error box)
            if (( ! canrc )) && [[ $word == test ]]; then ec+='Test1|' want=''; fi
            # (one for copyout or moveout: kfm's own box, left by Esc, and nothing asked of the plugin before its Enter)
            if (( ! canrc )) && [[ $word == copyout || $word == moveout ]]; then
                want=''
                if [[ $st == 'fv.fm._cpDlg|' ]]; then st=''; else why+=' no box of F5 or F6'; fi
            fi
            # (one for rename: the box for the new name)
            if (( ! canrc )) && [[ $word == rename ]]; then
                want=''
                if [[ $st == 'fv.fm._cpDlg|' ]]; then st=''; else why+=' no box of Shift+F6'; fi
            fi
            # (one for mkdir: the box for the name; one for delete: what is marked is counted for the question)
            if (( ! canrc )) && [[ $word == mkdir ]]; then
                want=''
                if [[ $st == 'fv.fm._input|' ]]; then st=''; else why+=' no box of F7'; fi
            fi
            if (( ! canrc )) && [[ $word == delete ]]; then
                ec+='Can1 count x|Count1 x zq_notes zq_run.sh|' want='msg Cannot count in tst: the plugin cannot count|'
            fi
            if [[ $q != "$want" ]]; then why+=" box [$q] for [$want]"; fi
            if [[ $c != "$ec" ]]; then why+=" calls [$c] for [$ec]"; fi
            if [[ -n $st ]]; then why+=" started [$st]"; fi
            if [[ $same != 1 ]]; then why+=' the panel changed'; fi
            if [[ $line != 1 ]]; then why+=' the command line changed'; fi
        else
            if [[ $q == *'msg Cannot '*' tst: '* ]]; then why+=" a box of the gate [$q]"; fi
            # (and the row's work was done)
            w=${PROOF[$key]-}
            if [[ -z $w ]]; then w=${PROOF[$id]-}; fi
            case $w in
                '') why+=' no proof for this row' ;;
                -) ;;
                line) if [[ $line != 0 ]]; then why+=' the command line did not change'; fi ;;
                cx) if [[ $cx != 1 ]]; then why+=' no Ctrl+X waits'; fi ;;
                ncc) if [[ $ncc != 1 ]]; then why+=' Ctrl+C not counted'; fi ;;
                msg:*) if [[ $q != *"${w#msg:}"* ]]; then why+=" no message [$q]"; fi ;;
                *) if [[ $ran != *"|$w|"* ]]; then why+=" $w did not run [$ran]"; fi ;;
            esac
            ec=''
            # (F5 / F6 from files with the plugin in the other panel: the box asks it)
            if (( pp )) && [[ $key == c:cmFmCopy ]]; then ec='Can1 copyin x|'; fi
            if (( pp )) && [[ $key == c:cmFmRenMov ]]; then ec='Can1 movein x|'; fi
            if [[ -n $ec ]]; then
                if [[ $c != "$ec" ]]; then why+=" calls [$c] for [$ec]"; fi
            elif [[ $c == *Can* ]]; then why+=" Can asked [$c]"; fi
        fi
        if [[ -z $why && $run_rc == 0 && -z $run_err$run_bad ]]; then kt_test_pass ok
        else kt_test_fail "$why rc [$run_rc] err [$run_err] bad [$run_bad]"; fi
    done
}

OTHERS=(l:P l:T c:cmFmOtherp c:cmFmOthert c:cmFmSet1 c:cmFmRead1 c:cmFmDrive1 'c:cmFmCopy#k' c:cmFmCopy 'c:cmFmRenMov#k' c:cmFmRenMov 'c:cmFmUnpack#k' c:cmFmUnpack 'c:cmFmPack#k' c:cmFmPack)
for can in 1 0; do
    case $can in 1) t='Can says no' ;; 0) t='Can says yes' ;; esac
    kt_test_section "057: every row, $t"
    rowrun "$t, the plugin active" 0 "$can" "${IDS[@]}"
    rowrun "$t, the plugin in the other panel" 1 "$can" "${OTHERS[@]}"
done
