#!/usr/bin/env bash
# 029_Help.sh - F1's key list, About and F2 (stage 21), headless through
# fm_run with the unit loaded in this shell:
#   * F1, Help > Keys and a click on `1Help` open the list; it scrolls (End,
#     Home, PgDn, the wheel); Esc, Enter, F1, F10, Ctrl+C and OK close it, and
#     the screen is as before;
#   * its rows: at most 70 cells, ASCII, the drive keys on the Windows runtimes
#     only; every key it names is handled; every binding of the key bar is in it;
#   * the About box and F2's message.

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fm_testlib.sh"
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fm_navlib.sh"
fm_init "$(basename "$0" .sh)" "$@"
fmn_init

TMP=$FVW_TMP
FIX=$TMP/fix OTHER=$TMP/other
names=(sub/ b.txt)
for (( i = 1; i <= 60; i++ )); do printf -v n 'f%02d' "$i"; names+=("$n"); done
fm_mk "$FIX" "${names[@]}"
fm_mk "$OTHER" o1
DIRS=("$FIX" "$OTHER")
K_ESC=raw:$'\e[27u'

# (a snapshot of the frames at the last read inside a box)
BSNAP=''
eval "t029_ge_$(declare -f fv.drivers.getEvent)"
fv.drivers.getEvent() {
    if [[ -n $BSNAP && -n ${__FV_VW_TOPVIEW-} && ${__FV_VW_TOPVIEW-} != __fvfmapp ]] && (( ! ${#__FV_DR_PEND[@]} )); then cp -- "$FVW_TMP/fm.out" "$BSNAP"; fi
    t029_ge_fv.drivers.getEvent "$@"
}
# shot KEY...: the screen of the box KEY... leave open (REPLY: its rows)
BSNAP_F=$TMP/b
shot() {
    local y
    rm -f -- "$BSNAP_F"
    BSNAP=$BSNAP_F
    go "$@" "$K_ESC"
    BSNAP=''
    REPLY=''
    if [[ -f $BSNAP_F ]]; then
        fm_screen "$BSNAP_F" 80 24
        for (( y = 0; y < 24; y++ )); do REPLY+=${FM_ROW[y]}'|'; done
    fi
}

kt_test_section "029: the key list"
END=raw:$'\e[F' HOMEK=raw:$'\e[H' PGDN=raw:$'\e[6~'
shot f1; a=$REPLY
shot f1 "$END"; b=$REPLY
shot f1 "$END" "$HOMEK"; c=$REPLY
kt_test_start "F1: the dialog 'Keys' with the headings and Tab's row; End shows the facts at the end; Home the start again"
if [[ $a == *' Keys '*'Panels'*'Tab                     the other panel'* && $a != *'Good to know'* \
    && $b == *'Good to know'*'hard-linked'*'Delete is permanent.'*'names, kinds and sizes'*'the menu Options'*'$PAGER or less'*'~/.config/kfm/settings'*'and .bookmarks after it.'* && $b != *'the other panel'$' '* && $c == "$a" ]]; then kt_test_pass ok
else kt_test_fail "a=[${a:0:600}] b=[${b:0:900}] same $([[ $c == "$a" ]]; echo $?)"; fi
shot f1 "$PGDN" "$PGDN"; b=$REPLY
shot f1 wheeld:20:8; c=$REPLY
x=$a
shot f9 raw:hk; d=$REPLY
shot "click:4:24"; e=$REPLY
kt_test_start "PgDn and the wheel scroll; Help > Keys and a click on 1Help open the same list"
if [[ $b != "$x" && $b == *' Keys '* && $c != "$x" && $c == *' Keys '* && $d == "$x" && $e == "$x" ]]; then kt_test_pass ok
else kt_test_fail "pgdn $([[ $b != "$x" ]]; echo $?) wheel $([[ $c != "$x" ]]; echo $?) menu $([[ $d == "$x" ]]; echo $?) click $([[ $e == "$x" ]]; echo $?)"; fi

# (the OK button's place, from the box's screen)
fm_screen "$BSNAP_F" 80 24
okx=0 oky=0
for (( y = 0; y < 24; y++ )); do
    if [[ ${FM_ROW[y]} == *' OK '* ]]; then t=${FM_ROW[y]%%OK*}; okx=$(( ${#t} + 1 )) oky=$(( y + 1 )); fi
done
go
G=$FM_GRID
HK[kbF12]='printf "x" >> "$TMP/closed"'
: > "$TMP/closed"
go f1 "$K_ESC" f12 f1 enter f12 f1 f1 f12 f1 f10 f12 f1 ctrlc f12 f1 "click:$okx:$oky" f12
HK[kbF12]=''
n=$(< "$TMP/closed")
kt_test_start "Esc, Enter, F1, F10, Ctrl+C and OK close it: kfm goes on each time, the screen as before (Ctrl+C counted)"
if [[ $FM_RC == 0 && -z $FM_ERR && ${#n} == 6 && $FM_NCC == 1 && $FM_GRID == "$G" ]]; then kt_test_pass ok
else kt_test_fail "rc $FM_RC ncc $FM_NCC closed ${#n} err [$FM_ERR] same $([[ $FM_GRID == "$G" ]]; echo $?) ok at $okx,$oky"; fi

kt_test_section "029: its rows"
ost=$OSTYPE
OSTYPE=linux-gnu
fv.fm._klist
posix=("${__FMFV_keys[@]}")
OSTYPE=msys
fv.fm._klist
OSTYPE=$ost
bad='' p="${posix[*]}" w="${__FMFV_keys[*]}"
for l in "${__FMFV_keys[@]}"; do
    if (( ${#l} > 70 )) || [[ $l == *[!\ -~]* ]]; then bad+=" [$l]"; fi
done
kt_test_start "at most 70 cells, plain ASCII; Alt+F1 / Alt+F2 only on the Windows runtimes"
if [[ -z $bad && $p != *Alt+F1* && $w == *'Alt+F1, Alt+F2'* && ${#__FMFV_keys[@]} == $(( ${#posix[@]} + 1 )) ]]; then kt_test_pass ok; else kt_test_fail "$bad"; fi

# (this system's list again)
fv.fm._klist
# the key names of the list: SEC.NAME per name (a row indented by two, its
# names in the first 24 columns after that)
TOK=() sec=''
for l in "${__FMFV_keys[@]}"; do
    if [[ $l != ' '* ]]; then sec=${l%% *}; continue; fi
    t=${l:2:24}
    t=${t%"${t##*[! ]}"}
    [[ -n $t && $t != ' '* ]] || continue
    while [[ $t == *', '* ]]; do TOK+=("$sec|${t%%, *}"); t=${t#*, }; done
    TOK+=("$sec|$t")
done

kt_test_start "every binding of the key bar is named in the list"
miss='' n=0
for k in $(declare -f fv.fm._initStatus); do
    [[ $k == kb* ]] || continue
    n=$(( n + 1 ))
    k=${k#kb} k=${k//Alt/Alt+} k=${k//Shift/Shift+}
    [[ " ${TOK[*]/#*|/} " == *" $k "* ]] || miss+=" $k"
done
if [[ -z $miss ]] && (( n >= 13 )); then kt_test_pass "$n bindings"; else kt_test_fail "$n bindings, missing:$miss"; fi

# each name: the bytes a terminal sends; PRE is run first (hook), then the
# state is taken before and after the key. A key is handled when the state or
# the call log differs
ESCB=$'\e' CSX=$'\e['
declare -A BY=([Tab]=$'\t' [Up]=${CSX}A [Down]=${CSX}B [Right]=${CSX}C [Left]=${CSX}D [Home]=${CSX}H [End]=${CSX}F
    [PgUp]=${CSX}5~ [PgDn]=${CSX}6~ [Ctrl+PgDn]="${CSX}6;5~" [Ctrl+PgUp]="${CSX}5;5~" [Backspace]=$'\x7f'
    [Ctrl+R]=$'\x12' [Ctrl+U]=$'\x15' [Ctrl+L]=$'\x0c' [Alt+.]=$ESCB. [Alt+F1]="${CSX}1;3P" [Alt+F2]="${CSX}1;3Q" [Ctrl+S]=$'\x13'
    [Alt+letter]=${ESCB}f [Esc]=$'\x13'"${CSX}27u" [Ins]=${CSX}2~ [+]=+ [-]=- ['*']='*' [F1]=${ESCB}OP [F2]=${ESCB}OQ
    [F3]=${ESCB}OR [F4]=${ESCB}OS [Shift+F4]="${CSX}1;2S" [F5]=${CSX}15~ [F6]=${CSX}17~ [Shift+F6]="${CSX}17;2~"
    [F7]=${CSX}18~ [F8]=${CSX}19~ [F9]=${CSX}20~ [Alt+F9]="${CSX}20;3~" [Alt+F5]="${CSX}15;3~" [letters]=q [Space]=' ' [Ctrl+Left]="${CSX}1;5D" [Ctrl+Right]="${CSX}1;5C"
    [Del]=${CSX}3~ [Ctrl+Y]=$'\x19' [Ctrl+C]=$'\x03' [Shift+Ins]="${CSX}2;2~" ['Ctrl+X p']=$'\x18p' 
    ['Ctrl+X t']=$'\x18t' ['Ctrl+X Ctrl+P']=$'\x18\x10' ['Ctrl+X Ctrl+T']=$'\x18\x14' [Alt+P]=${ESCB}p [Alt+N]=${ESCB}n
    [Alt+H]=${ESCB}h [Ctrl+O]=$'\x0f' [Ctrl+D]=$'\x04' [Ctrl+F]=$'\x06' [Alt+Down]="${CSX}1;3B")
# (a CR in a compound assignment is lost on the Windows runtimes: one element at a time)
BY[Enter]=$'\x0d' BY[Alt+Enter]=$ESCB$'\x0d'
PRE=() SEQ=() NM=() quits=() unknown=''
for t in "${TOK[@]}"; do
    s=${t%%|*} k=${t#*|}
    # (the mouse is 012's and 028's; a progress box's keys are 021's)
    if [[ $s == Good ]] || [[ $k == Mouse ]] || [[ $s == Files && ( $k == Esc || $k == Ctrl+C ) ]]; then continue; fi
    if [[ $k == F10 || $k == Alt+X ]]; then quits+=("$k"); continue; fi
    if [[ -z ${BY[$k]+x} ]]; then unknown+=" $k"; continue; fi
    pre='fv.fm._act; if [[ $__fvm_an == 1 ]]; then fv.views.focusNext "$FV_DESKTOP" 0; fi; fv.fm._set 0 mode full; fv.fm._go 0 "$FIX"; fv.fm._focus 0 f30; fv.fm._clSet ""' keys=()
    if [[ $s == Command ]]; then
        pre+='; fv.fm._clSet "ab cd"; FV_CLIPBOARD=zz'
        keys=(raw:"${CSX}D" raw:"${CSX}D")
        if [[ $k == End || $k == Right || $k == Ctrl+Right ]]; then keys=(raw:"${CSX}H"); fi
    elif [[ $k == Left || $k == Right ]]; then pre+='; fv.fm._set 0 mode brief'
    elif [[ $k == Enter || $k == Ctrl+PgDn ]]; then pre+='; fv.fm._focus 0 sub'
    fi
    PRE+=("$pre")
    SEQ+=(f11 "${keys[@]}" f12 "raw:${BY[$k]}" f12)
    NM+=("$s $k")
done

STUBS=(_open _copy _mkdir _delete _sel _space _stats _swap _recents _names _set _reread _drive _hist _run _menu _mcmd _up _enter _books _unpack _pack _connect)
NM_=${#NM[@]}
HK[kbF11]='local __fvm_an; set +u; eval "${PRE[PN]}"; PN=$(( PN + 1 ))'
HK[kbF12]='rec'
rec() {
    local x="${__FV_FM_CMD}_data[CurPos]"
    fv.dialogs.getText "$__FV_FM_CMD"
    local __fvm_an
    fv.fm._act
    fv.fm._pull 0
    printf '%s|%s|%s|%s|%s|%s|%s|%s|%s\n' "$RESULT" "${!x-}" "$__fvm_an" "${__FV_FM_FOC[0]}" "${__FV_FM_D[0]}" "${!__FMFV_0_mk[*]}" \
        "$__FV_FM_QN" "$__FV_FM_NCC" "$(wc_)" >> "$TMP/st"
}
wc_() { local -a a=(); mapfile -t a < "$TMP/log"; printf '%s' "${#a[@]}"; }
# (stubs of what a key starts, but the model calls the hook itself makes)
for f in "${STUBS[@]}"; do eval "t029_o_$(declare -f "fv.fm.$f")"; eval "fv.fm.$f() { echo $f >> \"\$TMP/log\"; }"; done
fv.fm._set() { if [[ ${FUNCNAME[1]} == _pAct || ${FUNCNAME[1]} == fv.fm._pAct ]]; then echo _set >> "$TMP/log"; else t029_o_fv.fm._set "$@"; fi; }
eval "t029_o_$(declare -f fv.app.showMainScreen)"
fv.app.showMainScreen() { echo screen >> "$TMP/log"; }
eval "t029_o_$(declare -f fv.fm._qs)"
fv.fm._qs() { if [[ -n $__FV_FM_QN && $FV_EV_KEY == kbEsc ]]; then echo qsesc >> "$TMP/log"; fi; t029_o_fv.fm._qs "$@"; }
: > "$TMP/log"; : > "$TMP/st"
PN=0
go "${SEQ[@]}"
for f in "${STUBS[@]}" _qs; do eval "$(declare -f "t029_o_fv.fm.$f" | sed '1s/^t029_o_//')"; done
eval "$(declare -f t029_o_fv.app.showMainScreen | sed '1s/^t029_o_//')"
HK[kbF11]='' HK[kbF12]=''
mapfile -t st < "$TMP/st"
dead=''
for (( i = 0; i < NM_; i++ )); do
    if [[ ${st[2 * i]-} == "${st[2 * i + 1]-}" ]]; then dead+=" [${NM[i]}: ${st[2 * i]-}]"; fi
done
kt_test_start "every key named in the list is handled (${NM_} names: the state or the call log changes)"
if [[ $FM_RC == 0 && -z $unknown && -z $dead && ${#st[@]} == $(( 2 * NM_ )) ]] && (( NM_ > 55 )); then kt_test_pass ok
else kt_test_fail "rc $FM_RC err [$FM_ERR] unknown [$unknown] states ${#st[@]}/$(( 2 * NM_ )) dead:${dead:0:900}"; fi

r=''
for k in "${quits[@]}"; do
    if [[ $k == F10 ]]; then fm_keys "$TMP/q.keys" f10 tab; else fm_keys "$TMP/q.keys" altx tab; fi
    fm_run HOME=/nonexistent -- --fv-keys "$TMP/q.keys" "$FIX" "$OTHER"
    r+="$k=$FM_RC "
done
kt_test_start "... and the two that quit do (F10, Alt+X: rc 0)"
if [[ $r == 'F10=0 Alt+X=0 ' ]]; then kt_test_pass ok; else kt_test_fail "[$r]"; fi

kt_test_section "029: About and F2"
shot f9 raw:ha; a=$REPLY
shot f2; b=$REPLY
kt_test_start "About: kfm and the version, what it is, kbool's address; F2: there is no user menu yet"
if [[ $a == *"kfm $__FV_FM_VER"*'A two-panel file manager in bash'*'https://github.com/Keksov/kbool'* && $b == *'There is no user menu yet.'*'F9'*'opens the'* ]]; then kt_test_pass ok
else kt_test_fail "[${a:0:900}] [${b:0:900}]"; fi

kt_test_log "029_Help.sh completed"
