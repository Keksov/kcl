#!/usr/bin/env bash
[[ ${__KK_UNITS[@]@a} == A* ]] || source "${BASH_SOURCE%fv.fm.plug.sh}../../kbool.sh" || return
kk.unit fv.fm.plug || return $__kk_unit_rc

# A part of fv.fm, loaded by fv.fm.sh: `kk.uses fv.fm`, never this unit alone
# (that gives its functions without the rest of kfm). In it:
# plugins, the file a plugin stands on, the gate, out of a plugin,
# whole archives, a new archive, the test

# ---- plugins (stage P1b, plan docs/dev/fm/plugins/PLAN.md §3.3, §3.5) -----------------
# A panel is given to a plugin (fv.fm._plOpen) and taken back (fv.fm._load, by
# which every way to a folder goes). A failure on the way leaves the panel as it
# was and nothing open behind.

# fv.fm._plDo CMD ARG... — a plugin's code run: IFS as at the start, its `set`
# options its own, stdin, stdout and stderr /dev/null (kfm reads and draws by
# descriptors of its own), a func read by `$( )` as well as by $RESULT
# (__kk_return_silent=0, whatever the callers have set). rc, RESULT and REPLY are
# CMD's. An expansion error or a readonly variable set makes bash leave every
# function up to the nearest eval, which is here (without it: up to the top level,
# the end of kfm): rc 1, RESULT says so, the frames of the members left are taken
# off kklass's stack, and the top view is put back (the box of a job that was up
# is deleted by then, and execView had not come to restore it)
fv.fm._plDo() {
    local -
    local __fvm_ds='' __fvm_df=${#__KLIB_FRAME_STACK[@]} __fvm_tv=${__FV_VW_TOPVIEW-} IFS=$' \t\n' __kk_return_silent=0
    eval '"$@" </dev/null >/dev/null 2>&1 && __fvm_ds=0 || __fvm_ds=$?' || :
    # (also with rc 0: what the member holds bash's own error in)
    __FV_VW_TOPVIEW=$__fvm_tv
    if [[ -n $__fvm_ds ]]; then return "$__fvm_ds"; fi
    if (( ! __fvm_df )); then kk.frameReset; fi
    while (( ${#__KLIB_FRAME_STACK[@]} > __fvm_df )); do kv.framePop >/dev/null; done
    RESULT='an error in the plugin' REPLY=''
    return 1
}

# fv.fm._plCall OBJECT MEMBER ARG... — the only way kfm calls a member
# (fv.fm._plDo): RESULT and REPLY emptied before. rc the member's 0 or 2, a 3 of Put and Pack, else 1;
# its RESULT and REPLY, but a RESULT with rc not 0 (a reason, for a box) cut to
# 1000 characters. When no job was open before, what the member has left of
# one is ended, its box too. The user has cancelled a job of the call (PLX): rc 2
# whatever the member returned, and PLR says whether that was 0 (`0`, else `1`;
# '' no such cancel). PLX (the call's cancel) and PLJ (the number of its job) are
# the caller's again at its end, and so is PLM (the member that runs)
fv.fm._plCall() {
    local __fvm_o=$1 __fvm_m=$2 __fvm_s=0 __fvm_j=0 __fvm_r __fvm_y IFS=$' \t\n'
    shift 2
    if ! tjob.isOpen; then __fvm_j=1; fi
    # (the marks are a call's own: a call inside a member gives the outer one's back)
    local __fvm_px=$__FV_FM_PLX __fvm_pj=$__FV_FM_PLJ __fvm_pm=$__FV_FM_PLM
    RESULT='' REPLY='' __FV_FM_PLX='' __FV_FM_PLJ='' __FV_FM_PLM=$__fvm_m
    fv.fm._plDo "$__fvm_o.$__fvm_m" "$@" || __fvm_s=$?
    if (( __fvm_j )); then
        __fvm_r=${RESULT-} __fvm_y=${REPLY-}
        fv.fm.jobEnd || :
        # (the member's own tjob.end leaves the box on the desktop, where it takes
        # the keys; jobEnd does nothing then)
        fv.fm._jbox0
        RESULT=$__fvm_r REPLY=$__fvm_y
    fi
    __FV_FM_PLR=''
    if [[ -n $__FV_FM_PLX ]]; then __FV_FM_PLR=$(( __fvm_s != 0 )) __fvm_s=2; fi
    __FV_FM_PLX=$__fvm_px __FV_FM_PLJ=$__fvm_pj __FV_FM_PLM=$__fvm_pm
    if (( __fvm_s && __fvm_s != 2 )) && ! [ "$__fvm_m$__fvm_s" = Put3 ] && ! [ "$__fvm_m$__fvm_s" = Pack3 ]; then __fvm_s=1; fi
    # (a box of 20 KB takes seconds)
    if (( __fvm_s )); then __fvm_r=${RESULT-}; RESULT=${__fvm_r:0:1000}; fi
    return "$__fvm_s"
}

# ---- a plugin's questions (TFmPlugin.Ask, .AskSecret; docs/dev/fm/sftp/SB_CARD.md) ------------------------
# The box is kfm's own, so it comes over the panels and no job's box is up beside it. What was typed or pressed before it
# was there does not answer it: fv.fm._ahead. TEXT and TITLE may be a server's words: no control character, nothing
# cut without a sign. What was typed for AskSecret is in the input line's object while the box is open, then in the
# caller's variable; fv.fm._plWipe empties every other place it came through.

# fv.fm._plAskOk — rc 0: the member that runs may ask now: one that may open a job; none is open; the user has pressed no
# Esc in this call; kfm's screen is there, and this is its process
fv.fm._plAskOk() {
    [[ -z $__FV_FM_PLX && ' Open Read Get Test Remove MakeDir Rename Put Pack Count Pick Connect ' == *" ${__FV_FM_PLM:-?} "* ]] || return 1
    if tjob.isOpen || (( __FV_VW_EOF )); then return 1; fi
    [[ -n ${FV_DESKTOP-} && -n ${__FV_VW_LIVE[$FV_DESKTOP]-} && $BASHPID == "$__FV_VW_OWNER" ]]
}

# fv.fm._plText TEXT W H — REPLY = TEXT for a box with H rows of W cells. Its lines stay lines. Too much: the longest lines
# are cut first, to 3 rows at least (a fingerprint is whole in them on the narrowest screen), then lines in the middle give way to a `…`
fv.fm._plText() {
    local __fvm_s=${1//$'\r\n'/$'\n'} __fvm_h='' __fvm_t='' __fvm_i __fvm_j __fvm_n __fvm_c __fvm_l
    local -a __fvm_a=() __fvm_b=() __fvm_k=()
    # (a box of 20 KB takes seconds)
    if (( ${#__fvm_s} > 4000 )); then __fvm_s=${__fvm_s:0:2000}$__FV_FM_ELL$'\n'$__FV_FM_ELL${__fvm_s: -2000}; fi
    while :; do
        __fvm_a+=("${__fvm_s%%$'\n'*}")
        if [[ $__fvm_s != *$'\n'* ]]; then break; fi
        __fvm_s=${__fvm_s#*$'\n'}
    done
    __fvm_n=${#__fvm_a[@]}
    if (( __fvm_n > 2 * $3 )); then __fvm_a=("${__fvm_a[@]:0:$3}" "${__fvm_a[@]:__fvm_n-$3}") __fvm_n=$(( 2 * $3 )); fi
    for (( __fvm_l = 9; __fvm_l >= 3; __fvm_l-- )); do
        __fvm_c=0
        for (( __fvm_i = 0; __fvm_i < __fvm_n; __fvm_i++ )); do
            if (( __fvm_l == 9 || __fvm_k[__fvm_i] > __fvm_l )); then
                fv.fm._nm "${__fvm_a[__fvm_i]}" "$(( __fvm_l * $2 ))"
                __fvm_b[__fvm_i]=$REPLY
                fv.fm._rows "$REPLY" "$2"
                __fvm_k[__fvm_i]=$REPLY
            fi
            __fvm_c=$(( __fvm_c + __fvm_k[__fvm_i] ))
        done
        if (( __fvm_c <= $3 )); then
            printf -v REPLY '%s\n' "${__fvm_b[@]}"
            REPLY=${REPLY%$'\n'}
            return 0
        fi
    done
    __fvm_i=0 __fvm_j=$(( __fvm_n - 1 )) __fvm_c=1
    while (( __fvm_i <= __fvm_j && __fvm_c + __fvm_k[__fvm_i] <= $3 )); do
        __fvm_h+=${__fvm_b[__fvm_i]}$'\n' __fvm_c=$(( __fvm_c + __fvm_k[__fvm_i] )) __fvm_i=$(( __fvm_i + 1 ))
        if (( __fvm_i > __fvm_j || __fvm_c + __fvm_k[__fvm_j] > $3 )); then break; fi
        __fvm_t=$'\n'${__fvm_b[__fvm_j]}$__fvm_t __fvm_c=$(( __fvm_c + __fvm_k[__fvm_j] )) __fvm_j=$(( __fvm_j - 1 ))
    done
    if [[ -z $__fvm_h ]]; then fv.fm._nm "${__fvm_a[0]}" "$(( $2 - 1 ))"; __fvm_h=$REPLY$'\n'; fi
    REPLY=$__fvm_h$__FV_FM_ELL$__fvm_t
}

# fv.fm._plYes TEXT TITLE — Ask's box (fv.fm._ask: No is the default). rc 0: Yes
fv.fm._plYes() {
    local __fvm_sw __fvm_sh __fvm_w __fvm_t __fvm_s=0
    fv.fm._scr
    __fvm_w=$(( __fvm_sw > 64 ? 64 : __fvm_sw ))
    fv.fm._plText "$1" "$(( __fvm_w - 5 ))" "$(( __fvm_sh - 5 ))"
    __fvm_t=$REPLY
    fv.fm._nm "${2:-Question}" "$(( __fvm_w - 16 ))"
    __FV_FM_AHD=1 __FV_FM_LZP=0
    fv.fm._ask "$REPLY" "$__fvm_t" || __fvm_s=$?
    __FV_FM_AHD=''
    return "$__fvm_s"
}

# fv.fm._plSecret TEXT TITLE — AskSecret's box: TEXT, FV's input line with a star for each character (its PasswordChar: no
# copy, no cut, no history), OK, the default, and Cancel. rc 0: the caller's __fvm_x = what was typed
fv.fm._plSecret() {
    local __fvm_sw __fvm_sh __fvm_w __fvm_h __fvm_b __fvm_y __fvm_d __fvm_i __fvm_t __fvm_s=1 RESULT=''
    fv.fm._jbox0
    fv.fm._scr
    __fvm_w=$(( __fvm_sw > 64 ? 64 : __fvm_sw ))
    fv.fm._plText "$1" "$(( __fvm_w - 5 ))" "$(( __fvm_sh - 7 ))"
    __fvm_t=$REPLY
    fv.fm._rows "$__fvm_t" "$(( __fvm_w - 5 ))"
    __fvm_h=$(( REPLY + 7 )) __fvm_b=$(( (__fvm_sw - __fvm_w) / 2 ))
    __fvm_y=$(( (__fvm_sh - __fvm_h) / 2 ))
    if (( __fvm_y < 0 )); then __fvm_y=0; fi
    fv.fm._nm "${2:-Question}" "$(( __fvm_w - 16 ))"
    fv.views._newReserved "$FV_DESKTOP" fmsecret TDialog "$__fvm_b" "$__fvm_y" "$(( __fvm_b + __fvm_w ))" "$(( __fvm_y + __fvm_h ))" "$REPLY" || return 1
    __fvm_d=$RESULT
    fv.views._newReserved "$__fvm_d" text TStaticText 3 2 "$(( __fvm_w - 2 ))" "$(( __fvm_h - 5 ))" "$__fvm_t" || :
    fv.views.insert "$__fvm_d" "$RESULT" || :
    if fv.views._newReserved "$__fvm_d" input TInputLine 3 "$(( __fvm_h - 5 ))" "$(( __fvm_w - 3 ))" "$(( __fvm_h - 4 ))" 1000; then
        __fvm_i=$RESULT
        printf -v "${__fvm_i}_data[PasswordChar]" '%s' '*'
        fv.views.insert "$__fvm_d" "$__fvm_i" || :
        __fvm_b=$(( (__fvm_w - 22) / 2 ))
        fv.views._newReserved "$__fvm_d" ok TButton "$__fvm_b" "$(( __fvm_h - 3 ))" "$(( __fvm_b + 10 ))" "$(( __fvm_h - 1 ))" 'O~K~' cmOK "$FV_BF_DEFAULT" || :
        fv.views.insert "$__fvm_d" "$RESULT" || :
        fv.views._newReserved "$__fvm_d" cancel TButton "$(( __fvm_b + 12 ))" "$(( __fvm_h - 3 ))" "$(( __fvm_b + 22 ))" "$(( __fvm_h - 1 ))" Cancel cmCancel "$FV_BF_NORMAL" || :
        fv.views.insert "$__fvm_d" "$RESULT" || :
        fv.views.selectNext "$__fvm_d" 0 || :
        __FV_FM_AHD=1 __FV_FM_LZP=0
        fv.views.execView "$FV_DESKTOP" "$__fvm_d" || :
        __FV_FM_AHD=''
        if [ "${RESULT-}" = cmOK ]; then __fvm_s=0; fi
        fv.dialogs.getText "$__fvm_i" && __fvm_x=$RESULT || __fvm_s=1
    fi
    if [[ -n ${__FV_VW_LIVE[$__fvm_d]-} ]]; then "$__fvm_d.delete" || :; fi
    fv.keyboard._inC fv.fm._plWipe
    if (( __fvm_s )); then __fvm_x=''; fi
    return "$__fvm_s"
}

# fv.fm._plWipe — in fv.fm._plSecret, in the C locale: the bytes read and used, the texts and the characters that fv.video
# keeps the widths of, and the clipboard when a part of the secret may have come from it, do not hold __fvm_x any more. What is not read yet
# stays. (The last key and event are those that closed the box, or none at the end of the input)
fv.fm._plWipe() {
    if (( __FV_KB_POS )); then
        if (( __FV_KB_NULP >= 0 )); then __FV_KB_NULP=$(( __FV_KB_NULP - __FV_KB_POS )); fi
        __FV_KB_BUF=${__FV_KB_BUF:__FV_KB_POS} __FV_KB_POS=0
    fi
    fv.video._tcclear
    __FV_VS_CC=() __FV_VS_V=''
    if [[ $__fvm_x == *"${FV_CLIPBOARD//[[:cntrl:]]/}"* ]]; then FV_CLIPBOARD=''; fi
}

# fv.fm._cnWho — REPLY = the plugin that Ctrl+F asks: the one with a row in PLN, of several the first in byte order; '' none
fv.fm._cnWho() {
    [[ ${LC_ALL[@]@a} == *r* ]] || local LC_ALL=C
    local __fvm_k
    REPLY=''
    for __fvm_k in ${__FV_FM_PLN[@]+"${!__FV_FM_PLN[@]}"}; do if [[ -z $REPLY || $__fvm_k < $REPLY ]]; then REPLY=$__fvm_k; fi; done
}

# fv.fm._connect N — Ctrl+F and the menu's item: the plugin of fv.fm._cnWho asks the user what to open (its Connect), and panel
# N goes there as by `cd NAME:DATA`. No such plugin: nothing. Its object is made for this alone and not opened, so it gets no Close
fv.fm._connect() {
    local __fvm_g __fvm_o __fvm_t __fvm_s=0 RESULT='' REPLY='' IFS=$' \t\n'
    fv.fm._cnWho
    __fvm_g=$REPLY
    if [[ -z $__fvm_g ]] || ! fv.fm._plLoad "$__fvm_g"; then return 0; fi
    if ! fv.fm._plMake "$__fvm_g"; then fv.fm._msg 'Cannot connect: %s' "$REPLY"; return 0; fi
    fv.fm._plCall "$__fvm_o" Connect || __fvm_s=$?
    __fvm_t=$RESULT
    fv.fm._plDo "$__fvm_o.delete" || :
    # (a plugin that has said it in a box of its own gives no reason)
    if (( __fvm_s == 1 )) && [[ -n $__fvm_t ]]; then fv.fm._msg 'Cannot connect: %s' "$__fvm_t"; fi
    if (( __fvm_s )); then return 0; fi
    fv.fm._goPlace "$1" "$__fvm_g:$__fvm_t" || :
}

# fv.fm._plLoad NAME [quiet] — rc 0: the class of the plugin NAME is there, its unit
# loaded now when it was not (the loader's messages kept off the screen); rc 1: a
# message box (quiet: none). The loader is asked each time: the class alone may be what a unit
# left that failed after it
fv.fm._plLoad() {
    local __fvm_u=${__FV_FM_PLU[$1]-} __fvm_c=${__FV_FM_PLC[$1]-} IFS=$' \t\n'
    local __kk_return_silent=1
    if [[ -n $__fvm_u && -n $__fvm_c ]] && fv.fm._plDo kk.uses "$__fvm_u" && declare -F -- "$__fvm_c.new" >/dev/null; then return 0; fi
    if [[ -z ${2-} ]]; then fv.fm._msg 'Cannot load the plugin %s (%s)' "$1" "$__fvm_u"; fi
    return 1
}

# fv.fm._plOf NAME IN — rc 0, REPLY = the plugin that opens a file called NAME: with IN 1
# (Enter) by the ending, in any letters (PLE), else the one that looks at contents
# (PLA). rc 1: none
fv.fm._plOf() {
    if ! [ "$2" = 1 ]; then REPLY=$__FV_FM_PLA; [[ -n $REPLY ]]; return; fi
    [[ ${LC_ALL[@]@a} == *r* ]] || local LC_ALL=C
    local __fvm_g __fvm_x __fvm_n=${1,,} IFS=' '
    for __fvm_g in "${!__FV_FM_PLE[@]}"; do
        for __fvm_x in ${__FV_FM_PLE[$__fvm_g]}; do
            if [[ $__fvm_n == *"$__fvm_x" ]]; then REPLY=$__fvm_g; return 0; fi
        done
    done
    return 1
}

# fv.fm._plLine TEXT — rc 0: TEXT holds no control character
fv.fm._plLine() {
    [[ ${LC_ALL[@]@a} == *r* ]] || local LC_ALL=C
    [[ $1 != *[[:cntrl:]]* ]]
}

# fv.fm._plOpen N NAME DATA [ENTRY] — panel N shows what the plugin NAME gives
# for DATA, the focus on ENTRY: a new object, Open, fv.fm._plShow; then the
# place left is recorded (by a jump) and the panel's old object closed. rc 0; 1 (a message
# box said why), 2 (the user's Esc): the panel as it was, the new object gone
fv.fm._plOpen() {
    local __fvm_n=$1 __fvm_g=$2 __fvm_dt=$3 __fvm_ds=${3//[[:cntrl:]]/?} __fvm_en=${4-} __fvm_o __fvm_oo __fvm_ow __fvm_oe __fvm_ol __fvm_pl __fvm_b \
        __fvm_s=0 REPLY IFS=$' \t\n'
    local __kk_return_silent=1
    # (what the panel shows, asked before anything changes it)
    __fvm_oo=${__FV_FM_PO[__fvm_n]-} __fvm_ol=${__FV_FM_PT[__fvm_n]-}
    fv.fm._place "$__fvm_n"
    __fvm_ow=$REPLY
    fv.fm._rcAt "$__fvm_n"
    __fvm_oe=$REPLY
    fv.fm._plLoad "$__fvm_g" || return 1
    fv.fm._plNew "$__fvm_g" "$__fvm_dt" || __fvm_s=$?
    if (( __fvm_s )); then
        if (( __fvm_s == 1 )); then fv.fm._msg 'Cannot open %s:%s: %s' "$__fvm_g" "$__fvm_ds" "$REPLY"; fi
        return "$__fvm_s"
    fi
    if fv.fm._isAbs "$__fvm_b" && [[ -d $__fvm_b ]]; then fv.fm._abs "$__fvm_b"
    else fv.fm._base "$__fvm_n"; fi
    __fvm_b=$REPLY
    fv.fm._plShow "$__fvm_n" "$__fvm_o" "$__fvm_pl" "$__fvm_b" "$__fvm_en" || __fvm_s=$?
    if (( __fvm_s )); then
        fv.fm._plClose "$__fvm_o"
        if (( __fvm_s == 1 )); then fv.fm._msg 'Cannot read %s:%s: %s' "$__fvm_g" "$__fvm_pl" "${REPLY:-no reason given}"; fi
        return "$__fvm_s"
    fi
    fv.fm._place "$__fvm_n"
    if [[ -n $__fvm_ow ]] && ! [ "$__fvm_ow" = "$REPLY" ]; then fv.fm._rcLeft "$__fvm_n" "$__fvm_ow" "$__fvm_oe" "$__fvm_ol" jump; fi
    if [[ -n $__fvm_oo ]]; then fv.fm._plClose "$__fvm_oo"; fi
    return 0
}

# fv.fm._plMake NAME — the caller's __fvm_o = a new object of the plugin NAME, loaded; not opened. rc 1, REPLY = the reason
fv.fm._plMake() {
    # (K only grows: there are two objects of a panel for a while, Ctrl+U moves
    # them, and a name used twice would take the first one's place)
    __FV_FM_PLK=$(( __FV_FM_PLK + 1 ))
    if ! fv.fm._plDo fv.views._newReserved '' "fmplug$__FV_FM_PLK" "${__FV_FM_PLC[$1]}"; then REPLY='the plugin cannot be made'; return 1; fi
    __fvm_o=$RESULT
}

# fv.fm._plNew NAME DATA — a new object of the plugin NAME (fv.fm._plLoad: loaded) opened for DATA, its Source's rows
# made; the caller's __fvm_o = the object, _pl = its place, _b = the REPLY of `Open`. Shown nowhere:
# fv.fm._plClose ends it. rc 1 and REPLY = the reason, 2 the user's Esc: the object is gone
fv.fm._plNew() {
    local __fvm_s=0 __fvm_r
    fv.fm._plMake "$1" || return 1
    fv.fm._plCall "$__fvm_o" Open "$2" || __fvm_s=$?
    if (( __fvm_s )); then
        # (never opened: no Close. But an Esc in the job of an Open that returned 0:
        # something is open then)
        if (( __fvm_s == 2 )) && [ "$__FV_FM_PLR" = 0 ]; then
            __FV_FM_PLO[$__fvm_o]=$1
            fv.fm._plClose "$__fvm_o"
            return 2
        fi
        __fvm_r=$RESULT
        fv.fm._plDo "$__fvm_o.delete" || :
        REPLY=${__fvm_r:-no reason given}
        return "$__fvm_s"
    fi
    __fvm_pl=${RESULT:-$2} __fvm_b=$REPLY
    __FV_FM_PLO[$__fvm_o]=$1
    if ! fv.fm._plLine "$__fvm_pl"; then
        fv.fm._plClose "$__fvm_o"
        REPLY='its place is not one line of text'
        return 1
    fi
    fv.fm._srcSet "$__fvm_o" || __fvm_s=$?
    if (( __fvm_s )); then fv.fm._plClose "$__fvm_o"; fi
    return "$__fvm_s"
}

# fv.fm._plRead OBJECT PLACE [fresh] — the listing of PLACE read into kfm's own arrays __FMPL_... and looked at. rc 1 and
# REPLY = the reason ('' none given), 2 the user's Esc; the caller unsets the arrays in any case. PLW = `away` when the
# plugin has said with its rc 1 that it does not reach the other end, which says nothing about PLACE
fv.fm._plRead() {
    local -
    set +u   # (a plugin may unset an array it does not fill)
    local __fvm_s=0
    unset __FMPL_name __FMPL_kind __FMPL_size __FMPL_mtime __FMPL_mode __FMPL_ld
    declare -ga __FMPL_name=() __FMPL_kind=() __FMPL_size=() __FMPL_mtime=() __FMPL_mode=() __FMPL_ld=()
    __FV_FM_PLW=''
    fv.fm._plCall "$1" Read "$2" __FMPL ${3:+"$3"} || __fvm_s=$?
    if (( __fvm_s == 1 )); then
        if [ "$REPLY" = away ]; then __FV_FM_PLW=away; fi
        REPLY=$RESULT
    elif (( ! __fvm_s )) && fv.fm._plBad __FMPL; then __fvm_s=1; fi
    return "$__fvm_s"
}

# fv.fm._plShow N OBJECT PLACE BASE [ENTRY [fresh|keep]] — panel N shows PLACE of the
# open OBJECT, BASE its real folder: Read into arrays of kfm's own, the look at
# them, Title, and only then is the panel taken over. Closes nothing. rc 1 and
# REPLY = the reason, 2 the user's Esc: the panel as it was. `fresh` (ENTRY is
# not looked at): the same place read again, Read is told so; as fv.fm._refresh
# does, the marks stay on the names still shown, the focus on its name (gone:
# the same row, clamped), the top row at the same distance above it. `keep`: the same, but
# Read is not told so (the plugin itself has changed the place)
fv.fm._plShow() {
    local -
    set +u   # (a plugin may unset an array it does not fill)
    local __fvm_n=$1 __fvm_o=$2 __fvm_pl=$3 __fvm_b=$4 __fvm_en=${5-} __fvm_g __fvm_t='' __fvm_why='' __fvm_s=0 __fvm_i IFS=$' \t\n'
    local __fvm_fr=''
    if [[ ${6-} == fresh || ${6-} == keep ]]; then __fvm_fr=$6; fi
    __fvm_g=${__FV_FM_PLO[$__fvm_o]-}
    fv.fm._plRead "$__fvm_o" "$__fvm_pl" "${__fvm_fr#keep}" || __fvm_s=$?
    if (( __fvm_s )); then __fvm_why=$REPLY
    else
        fv.fm._plCall "$__fvm_o" Title "$__fvm_pl" || __fvm_s=$?
        if (( __fvm_s )); then __fvm_why=$RESULT; else __fvm_t=${RESULT:-$__fvm_g:$__fvm_pl}; fi
    fi
    if (( __fvm_s )); then
        unset __FMPL_name __FMPL_kind __FMPL_size __FMPL_mtime __FMPL_mode __FMPL_ld
        REPLY=$__fvm_why
        return "$__fvm_s"
    fi
    local __fvm_p=__FMFV_$__fvm_n
    local -n __fvm_nm=${__fvm_p}_name __fvm_kd=${__fvm_p}_kind __fvm_sz=${__fvm_p}_size __fvm_tm=${__fvm_p}_mtime \
        __fvm_md=${__fvm_p}_mode __fvm_ld=${__fvm_p}_ld __fvm_or=${__fvm_p}_ord __fvm_dn=${__fvm_p}_dn __fvm_mk=${__fvm_p}_mk \
        __fvm_fs=${__fvm_p}_fsz __fvm_fd=${__fvm_p}_fdt __fvm_fn=${__fvm_p}_fnm __fvm_ds=${__fvm_p}_dsz __fvm_ma=${__fvm_p}_marks
    if [[ -n $__fvm_fr ]]; then
        # (the focused name, before the rows go)
        fv.fm._pull "$__fvm_n"
        __fvm_en=${__fvm_dn[${__FV_FM_FOC[__fvm_n]:-0}]-}
    fi
    __fvm_nm=("${__FMPL_name[@]}") __fvm_kd=("${__FMPL_kind[@]}") __fvm_sz=("${__FMPL_size[@]}") __fvm_tm=("${__FMPL_mtime[@]}")
    __fvm_md=("${__FMPL_mode[@]}") __fvm_ld=()
    for __fvm_i in "${!__FMPL_ld[@]}"; do __fvm_ld[__fvm_i]=${__FMPL_ld[__fvm_i]}; done
    unset __FMPL_name __FMPL_kind __FMPL_size __FMPL_mtime __FMPL_mode __FMPL_ld
    __FV_FM_UP[__fvm_n]=${#__fvm_nm[@]}
    __fvm_nm+=(..) __fvm_kd+=(d) __fvm_sz+=('') __fvm_tm+=('') __fvm_md+=('')
    __fvm_or=() __fvm_dn=() __fvm_mk=() __fvm_fs=() __fvm_fd=() __fvm_fn=() __fvm_ds=()
    fv.fm._base "$__fvm_n"
    if [[ -n ${__FV_FM_D[__fvm_n]-} ]] && ! [ "$REPLY" = "$__fvm_b" ]; then __FV_FM_OLD[__fvm_n]=$REPLY; fi
    __FV_FM_PL[__fvm_n]=$__fvm_g __FV_FM_PO[__fvm_n]=$__fvm_o __FV_FM_PD[__fvm_n]=$__fvm_pl __FV_FM_PT[__fvm_n]=$__fvm_t
    __FV_FM_BASE[__fvm_n]=$__fvm_b __FV_FM_D[__fvm_n]=/dev/null/$__fvm_g
    printf -v "${__fvm_p}_dir" '%s' "/dev/null/$__fvm_g"
    # (never a quick listing, nothing of a folder's)
    __FV_FM_LZ[__fvm_n]=0 __FV_FM_LZK[__fvm_n]='' __FV_FM_LZS[__fvm_n]=0 __FV_FM_LNG[__fvm_n]=1
    __FV_FM_INC[__fvm_n]=0 __FV_FM_FOLD[__fvm_n]=0 __FV_FM_KK[__fvm_n]=''
    if [[ -z $__fvm_fr ]]; then __fvm_ma=(); __FV_FM_FOC[__fvm_n]=0 __FV_FM_TOP[__fvm_n]=0; fi
    fv.fm._view "$__fvm_n" "$__fvm_en"
    if [[ -z $__fvm_fr && -n $__fvm_en ]]; then fv.fm._center "$__fvm_n"; fi
    fv.fm._push "$__fvm_n"
}

# fv.fm._plGo N PLACE [ENTRY [WAY]] — panel N, a plugin's, shows another PLACE of
# the object it has, the focus on ENTRY (fv.fm._plShow; the base folder stays);
# the place left is recorded, come from by WAY: down (the plugin's Enter), up
# (its Up), else jump (the texts of a plugin's places say nothing). rc 0; 1 (a
# box said why), 2 (the user's Esc, no box): the panel as it was, nothing
# recorded. Nothing is closed in either case
fv.fm._plGo() {
    local __fvm_n=$1 __fvm_pl=$2 __fvm_en=${3-} __fvm_wy=${4:-jump} __fvm_g __fvm_ow __fvm_oe __fvm_ol __fvm_s=0 REPLY IFS=$' \t\n'
    local __kk_return_silent=1
    __fvm_g=${__FV_FM_PL[__fvm_n]}
    if ! fv.fm._plLine "$__fvm_pl"; then
        fv.fm._msg 'Cannot read %s: its place is not one line of text' "$__fvm_g"
        return 1
    fi
    fv.fm._place "$__fvm_n"
    __fvm_ow=$REPLY __fvm_ol=${__FV_FM_PT[__fvm_n]-}
    fv.fm._rcAt "$__fvm_n"
    __fvm_oe=$REPLY
    fv.fm._plShow "$__fvm_n" "${__FV_FM_PO[__fvm_n]}" "$__fvm_pl" "${__FV_FM_BASE[__fvm_n]}" "$__fvm_en" || __fvm_s=$?
    if (( __fvm_s )); then
        if (( __fvm_s == 1 )); then fv.fm._msg 'Cannot read %s:%s: %s' "$__fvm_g" "$__fvm_pl" "${REPLY:-no reason given}"; fi
        return "$__fvm_s"
    fi
    fv.fm._place "$__fvm_n"
    if ! [ "$__fvm_ow" = "$REPLY" ]; then fv.fm._rcLeft "$__fvm_n" "$__fvm_ow" "$__fvm_oe" "$__fvm_ol" "$__fvm_wy"; fi
    return 0
}

# fv.fm._plFresh N — panel N, a plugin's, reads its place again (`fresh`:
# fv.fm._plShow). It cannot: a box; the user's Esc: none; in both the rows, the
# focus and the marks stay. The place is the same: nothing is recorded
fv.fm._plFresh() {
    local __fvm_s=0 REPLY IFS=$' \t\n'
    local __kk_return_silent=1
    fv.fm._plShow "$1" "${__FV_FM_PO[$1]}" "${__FV_FM_PD[$1]-}" "${__FV_FM_BASE[$1]}" '' fresh || __fvm_s=$?
    if (( __fvm_s == 1 )); then fv.fm._msg 'Cannot read %s:%s: %s' "${__FV_FM_PL[$1]}" "${__FV_FM_PD[$1]-}" "${REPLY:-no reason given}"; fi
    return 0
}

# fv.fm._plDone N — the plugin of panel N has changed something in its place (fv.fm._plAct): panel N is
# read again, and the other one, when it shows the same file or is a folder's (the file has another
# size now). The user has asked for nothing else, so no place is recorded
fv.fm._plDone() {
    fv.fm._plStill "$1" keep
    if [[ -z ${__FV_FM_PL[1 - $1]-} ]]; then fv.fm._reread "$(( 1 - $1 ))"
    elif fv.fm._plSame "$1"; then fv.fm._plStill "$(( 1 - $1 ))" fresh; fi
}

# fv.fm._plSame N — rc 0: the plugins of the two panels stand on one file (the rows of fv.fm._srcSet), or the
# other one serves panel N's place too
fv.fm._plSame() {
    local __fvm_a=${__FV_FM_PO[$1]} __fvm_b=${__FV_FM_PO[1 - $1]} __fvm_i __fvm_j RESULT REPLY
    for __fvm_i in "${!__FV_FM_SRO[@]}"; do
        if ! [ "${__FV_FM_SRO[__fvm_i]}${__FV_FM_SRK[__fvm_i]}" = "${__fvm_a}f" ]; then continue; fi
        for __fvm_j in "${!__FV_FM_SRO[@]}"; do
            if [ "${__FV_FM_SRO[__fvm_j]}${__FV_FM_SRK[__fvm_j]}" = "${__fvm_b}f" ] && [[ ${__FV_FM_SRP[__fvm_i]} -ef ${__FV_FM_SRP[__fvm_j]} ]]; then return 0; fi
        done
    done
    [ "${__FV_FM_PL[0]}" = "${__FV_FM_PL[1]}" ] && fv.fm._plCall "$__fvm_b" Has "${__FV_FM_PD[$1]-}"
}

# fv.fm._plStill N WAY — panel N, a plugin's, reads its place again (fv.fm._plShow's `fresh` or `keep`); the
# place is gone: the nearest one above it that is there (the plugin's Up), as fv.fm._climb does for
# folders. None, or the other end is not reached (PLW): a box, the panel as it was; the user's Esc: no box
fv.fm._plStill() {
    local __fvm_o=${__FV_FM_PO[$1]} __fvm_p=${__FV_FM_PD[$1]-} __fvm_w __fvm_s=0 __fvm_e='' __fvm_i RESULT REPLY IFS=$' \t\n'
    local __kk_return_silent=1
    fv.fm._plShow "$1" "$__fvm_o" "$__fvm_p" "${__FV_FM_BASE[$1]}" '' "$2" || __fvm_s=$?
    if (( __fvm_s != 1 )); then return 0; fi
    __fvm_w=$REPLY
    # (a plugin whose Up never ends ends here)
    for (( __fvm_i = 0; __fvm_i < 1000; __fvm_i++ )); do
        if [[ -n $__FV_FM_PLW ]]; then break; fi
        __fvm_s=0
        fv.fm._plCall "$__fvm_o" Up "$__fvm_p" || break
        __fvm_p=$RESULT __fvm_e=$REPLY
        fv.fm._plLine "$__fvm_p" || break
        fv.fm._plShow "$1" "$__fvm_o" "$__fvm_p" "${__FV_FM_BASE[$1]}" "$__fvm_e" || __fvm_s=$?
        if (( __fvm_s == 2 )); then return 0; fi
        if (( ! __fvm_s )); then __FV_FM_RCW[$1]=jump __FV_FM_RCD[$1]=''; return 0; fi
        if [[ -n $__FV_FM_PLW ]]; then __fvm_w=$REPLY; fi
    done
    fv.fm._msg 'Cannot read %s:%s: %s' "${__FV_FM_PL[$1]}" "${__FV_FM_PD[$1]-}" "${__fvm_w:-no reason given}"
}

# fv.fm._plName TEXT — rc 0 and REPLY = NAME: TEXT begins with `NAME:` and NAME
# is a plugin of the registry. Else rc 1, REPLY as it was
fv.fm._plName() {
    local __fvm_g=${1%%:*}
    [[ $1 == *:* ]] || return 1
    # (only a name of the right shape becomes a subscript)
    fv.fm._nameOk "$__fvm_g" && [[ -n ${__FV_FM_PLC[$__fvm_g]-} ]] || return 1
    REPLY=$__fvm_g
}

# fv.fm._plBad PREFIX — rc 0: the listing in PREFIX_name ... PREFIX_ld is
# refused, REPLY = why (the first kind of fault, never a name); rc 1: it is right.
# name kind size mtime mode: as many, without holes. A name is not '', `.` or
# `..` and has no `/`; a kind is f d l o; a size is '' or up to 18 digits without
# a leading 0, a time the same with a `-` in front allowed; a mode is '' or 1 to 6
# octal digits; ld: '', 1 or 2, set for links only. No loop over the entries: the
# elements joined are tested as one text (one walk over the links, for ld); no
# `${x//...}` over such a text, which takes seconds for 20000 entries
fv.fm._plBad() {
    # (a `[[ == ]]` under the caller's nocasematch would take F for f)
    if shopt -q nocasematch; then
        local __fvm_c=0
        shopt -u nocasematch
        fv.fm._plBad "$1" || __fvm_c=$?
        shopt -s nocasematch
        return "$__fvm_c"
    fi
    local -
    set +u
    [[ ${LC_ALL[@]@a} == *r* ]] || local LC_ALL=C
    local -n __fvm_nm=${1}_name __fvm_kd=${1}_kind __fvm_sz=${1}_size __fvm_tm=${1}_mtime __fvm_md=${1}_mode __fvm_ld=${1}_ld
    local __fvm_n=${#__fvm_nm[@]} __fvm_k __fvm_j __fvm_i __fvm_x IFS=' '
    local __fvm_d='[0123456789]'
    __fvm_k=${!__fvm_nm[*]}
    REPLY='the lists of its entries do not fit each other'
    if (( __fvm_n )) && [[ ${__fvm_k##* } != "$(( __fvm_n - 1 ))" ]]; then return 0; fi
    [[ ${!__fvm_kd[*]} == "$__fvm_k" && ${!__fvm_sz[*]} == "$__fvm_k" && ${!__fvm_tm[*]} == "$__fvm_k" && ${!__fvm_md[*]} == "$__fvm_k" ]] || return 0
    __fvm_x=${!__fvm_ld[*]}
    if [[ -n $__fvm_x ]] && (( ${__fvm_x##* } >= __fvm_n )); then return 0; fi
    REPLY=''
    (( __fvm_n )) || return 1
    IFS=''
    if [[ ${__fvm_nm[*]} == */* ]]; then REPLY="an entry's name has a /"; return 0; fi
    IFS=/
    __fvm_j="/${__fvm_nm[*]}/"
    if [[ $__fvm_j == *//* ]]; then REPLY='an entry has no name'; return 0; fi
    if [[ $__fvm_j == */./* || $__fvm_j == */../* ]]; then REPLY='an entry is called . or ..'; return 0; fi
    # (one letter each: as long as that, and no two `/` side by side)
    __fvm_j="/${__fvm_kd[*]}/"
    if (( ${#__fvm_j} != 2 * __fvm_n + 1 )) || [[ $__fvm_j == *[!/fdlo]* || $__fvm_j == *//* ]]; then
        REPLY="an entry's kind is not f, d, l or o"
        return 0
    fi
    printf -v __fvm_x '%19s' ''
    __fvm_x=${__fvm_x// /$__fvm_d}   # (19 digits in a row)
    IFS=''
    __fvm_j=${__fvm_sz[*]}
    IFS=/
    __fvm_k="/${__fvm_sz[*]}/"
    if [[ $__fvm_j == *[!0123456789]* || $__fvm_k == */0[0123456789]* || $__fvm_k == *$__fvm_x* ]]; then
        REPLY="an entry's size is not a number"
        return 0
    fi
    IFS=''
    __fvm_j=${__fvm_tm[*]}
    IFS=/
    __fvm_k="/${__fvm_tm[*]}/"
    # (a `-` only in front, and a digit behind it)
    if [[ $__fvm_j == *[!-0123456789]* || $__fvm_k == *[!/]-* || $__fvm_k == *-/* || $__fvm_k == */0[0123456789]* \
        || $__fvm_k == */-0[0123456789]* || $__fvm_k == *$__fvm_x* ]]; then
        REPLY="an entry's time is not a number"
        return 0
    fi
    IFS=''
    __fvm_j=${__fvm_md[*]}
    IFS=/
    __fvm_k="/${__fvm_md[*]}/"
    if [[ $__fvm_j == *[!01234567]* || $__fvm_k == *[!/][!/][!/][!/][!/][!/][!/]* ]]; then
        REPLY="an entry's mode is not octal"
        return 0
    fi
    for __fvm_i in "${!__fvm_ld[@]}"; do
        __fvm_j=${__fvm_ld[__fvm_i]}
        if [[ -z $__fvm_j ]] || { [[ $__fvm_j == [12] && ${__fvm_kd[__fvm_i]} == l ]]; }; then continue; fi
        REPLY="an entry's link mark is wrong"
        return 0
    done
    return 1
}

# fv.fm._plClose OBJECT — Close of an open object, which is then forgotten and
# deleted; any other OBJECT: nothing. RESULT and REPLY kept
fv.fm._plClose() {
    [[ -n ${1-} && -n ${__FV_FM_PLO[$1]+x} ]] || return 0
    local __fvm_o=$1 __fvm_r=${RESULT-} __fvm_y=${REPLY-} IFS=$' \t\n'
    local __kk_return_silent=1
    fv.fm._srcDrop "$__fvm_o"
    fv.fm._plCall "$__fvm_o" Close || :
    unset '__FV_FM_PLO[$__fvm_o]'
    fv.fm._plDo "$__fvm_o.delete" || :
    RESULT=$__fvm_r REPLY=$__fvm_y
}

# ---- the file a plugin stands on (stage P2b, plan docs/dev/fm/plugins/PLAN.md §3.4) -----
# An open object may stand on a real file (`Source`). While it is open, kfm's
# own copy, move, rename and delete never replace, move or remove that file
# (by any of its names), a folder that holds it, or a folder or link of the
# text of its path or of a link that names it. The rows, for all open objects:
#   __FV_FM_SRP  a path to protect; '': not everything above the file is known
#   __FV_FM_SRK  f the file or a link that leads to it, d a folder above, or a
#                link to one
#   __FV_FM_SRO  the object
# Made by fv.fm._srcSet after `Open`, taken by fv.fm._srcDrop at the close;
# asked by fv.fm._srcHit (fv.fm._delChk, _mvChk, _cfQ, _srcStop)

# fv.fm._srcSet OBJECT — asks OBJECT for its Source and makes the rows of that
# file: rc 0 ('': none). rc 1, REPLY = why not, and no row; rc 2 (the user's Esc,
# or Source says 2): no row, nothing to say. The path is taken as
# given, not by fv.fm._abs (which takes `..` by the text where the system takes
# it physically after a link), and followed while it is a link: one fork for
# each link, none for a plain file
fv.fm._srcSet() {
    local __fvm_o=$1 __fvm_t __fvm_p __fvm_x __fvm_n=0 __fvm_s=0 RESULT='' IFS=$' \t\n'
    local __kk_return_silent=1
    local -a __fvm_c=()
    fv.fm._plCall "$__fvm_o" Source || __fvm_s=$?
    if (( __fvm_s == 2 )); then REPLY=''; return 2; fi
    if (( __fvm_s )); then REPLY=${RESULT:-the plugin does not name its file}; return 1; fi
    __fvm_t=$RESULT REPLY=''
    if [[ -z $__fvm_t ]]; then return 0; fi
    if ! fv.fm._isAbs "$__fvm_t"; then REPLY='it does not name its file by a full path'; return 1; fi
    if ! [[ -f $__fvm_t ]]; then REPLY='its file is not there'; return 1; fi
    __fvm_p=$__fvm_t
    __fvm_c[0]=$__fvm_p
    while [[ -L $__fvm_p ]]; do
        __fvm_n=$(( __fvm_n + 1 )) __fvm_x=''
        if (( __fvm_n <= 40 )); then
            # (-n, as tlinefile._put: a line feed at the end of a target is kept)
            __fvm_x=$(command readlink -n -- "$__fvm_p" </dev/null 2>/dev/null && printf x) || __fvm_x=''
            __fvm_x=${__fvm_x%x}
        fi
        if [[ -z $__fvm_x ]]; then REPLY='its file is not there'; return 1; fi
        if ! fv.fm._isAbs "$__fvm_x"; then __fvm_x=${__fvm_p%/*}/$__fvm_x; fi
        __fvm_p=$__fvm_x
        __fvm_c+=("$__fvm_p")
    done
    for __fvm_p in "${__fvm_c[@]}"; do
        # (not the same file: bash takes `..` by the text on a `C:/` path)
        if [[ $__fvm_p -ef $__fvm_t ]]; then fv.fm._srcFile "$__fvm_o" "$__fvm_p"
        else fv.fm._srcRow '' d "$__fvm_o"; fi
    done
    REPLY=''
}

# fv.fm._srcFile OBJECT PATH — the rows of PATH, one name of OBJECT's file: it,
# every folder of its text but the root, and the physical ancestors of its
# folder but the root (not reached: what was walked, and the row ''). No fork
fv.fm._srcFile() {
    local __fvm_f __fvm_d __fvm_r=0 RESULT=''
    local -a __fvm_a=()
    fv.fm._srcRow "$2" f "$1"
    fv.fm._mvDir "${2%/*}"
    __fvm_f=$REPLY __fvm_d=$REPLY
    # (a part that ends in `..` is a row like any other)
    while ! tpath.isRoot "$__fvm_d"; do
        __fvm_d=${__fvm_d%"${__fvm_d##*[!/]}"}
        fv.fm._srcRow "$__fvm_d" d "$1"
        fv.fm._mvDir "${__fvm_d%/*}"
        __fvm_d=$REPLY
    done
    tpath.physicalAncestors "$__fvm_f" __fvm_a || __fvm_r=$?
    # (the last one is the root: a link to it stays removable)
    if (( ! __fvm_r )); then unset '__fvm_a[${#__fvm_a[@]}-1]'; fi
    for __fvm_d in ${__fvm_a[@]+"${__fvm_a[@]}"}; do fv.fm._srcRow "$__fvm_d" d "$1"; done
    if (( __fvm_r )); then fv.fm._srcRow '' d "$1"; fi
}

# fv.fm._srcRow PATH KIND OBJECT — a row more; a folder that is no link and that
# OBJECT has a row of already (-ef) is not added, nor a second ''
fv.fm._srcRow() {
    local __fvm_i
    if [[ $2 == d && ! -L $1 ]]; then
        for __fvm_i in "${!__FV_FM_SRP[@]}"; do
            [[ ${__FV_FM_SRO[__fvm_i]} == "$3" && ${__FV_FM_SRK[__fvm_i]} == d ]] || continue
            if [[ $1 -ef ${__FV_FM_SRP[__fvm_i]} || -z $1 && -z ${__FV_FM_SRP[__fvm_i]} ]]; then return 0; fi
        done
    fi
    __FV_FM_SRP+=("$1") __FV_FM_SRK+=("$2") __FV_FM_SRO+=("$3")
}

# fv.fm._srcDrop OBJECT — its rows out, the arrays dense again
fv.fm._srcDrop() {
    local __fvm_i __fvm_n=0 __fvm_m=${#__FV_FM_SRO[@]}
    for (( __fvm_i = 0; __fvm_i < __fvm_m; __fvm_i++ )); do
        [[ ${__FV_FM_SRO[__fvm_i]} != "$1" ]] || continue
        __FV_FM_SRP[__fvm_n]=${__FV_FM_SRP[__fvm_i]} __FV_FM_SRK[__fvm_n]=${__FV_FM_SRK[__fvm_i]} __FV_FM_SRO[__fvm_n]=${__FV_FM_SRO[__fvm_i]}
        __fvm_n=$(( __fvm_n + 1 ))
    done
    for (( __fvm_i = __fvm_n; __fvm_i < __fvm_m; __fvm_i++ )); do
        unset "__FV_FM_SRP[$__fvm_i]" "__FV_FM_SRK[$__fvm_i]" "__FV_FM_SRO[$__fvm_i]"
    done
}

# fv.fm._srcHit PATH — rc 0: PATH must not be replaced, moved or removed, REPLY =
# the word (fv.fm._delWhy's): isopen, leads, hasopen, mayopen. rc 1: it may,
# REPLY kept. RESULT kept. No fork. Without rows one test of an empty array
fv.fm._srcHit() { (( ${#__FV_FM_SRP[@]} )) && fv.fm._srcFind "$1"; }

# fv.fm._srcFind PATH — fv.fm._srcHit's work. A link PATH loses only itself:
# only a row that is that very link (the folder and the name, for -ef follows
# links). Else the f rows, and for a folder the d rows and ''
fv.fm._srcFind() {
    local __fvm_i __fvm_p __fvm_a __fvm_b __fvm_m=''
    if [[ -L $1 ]]; then
        __fvm_a=${1##*/}
        for __fvm_i in "${!__FV_FM_SRP[@]}"; do
            __fvm_p=${__FV_FM_SRP[__fvm_i]} __fvm_b=${__FV_FM_SRP[__fvm_i]##*/}
            if [[ -L $__fvm_p && $1 -ef $__fvm_p && ${1%/*}/ -ef ${__fvm_p%/*}/ && ${__fvm_a,,} == "${__fvm_b,,}" ]]; then REPLY=leads; return 0; fi
        done
        return 1
    fi
    for __fvm_i in "${!__FV_FM_SRP[@]}"; do
        if [[ ${__FV_FM_SRK[__fvm_i]} == f && $1 -ef ${__FV_FM_SRP[__fvm_i]} ]]; then REPLY=isopen; return 0; fi
    done
    [[ -d $1 ]] || return 1
    for __fvm_i in "${!__FV_FM_SRP[@]}"; do
        [[ ${__FV_FM_SRK[__fvm_i]} == d ]] || continue
        if [[ -z ${__FV_FM_SRP[__fvm_i]} ]]; then __fvm_m=mayopen
        elif [[ $1 -ef ${__FV_FM_SRP[__fvm_i]} ]]; then REPLY=hasopen; return 0; fi
    done
    [[ -n $__fvm_m ]] || return 1
    REPLY=$__fvm_m
}

# fv.fm._srcStop N ENTRY VERB — F8, F6, Shift+F6 with one target, the entry of
# panel N, before any question: a plugin stands on it: rc 0, a box said why.
# Else rc 1
fv.fm._srcStop() {
    local __fvm_p __fvm_w
    fv.fm._epath "$1" "$2" || return 1
    __fvm_p=$REPLY
    fv.fm._srcHit "$__fvm_p" || return 1
    fv.fm._delWhy "$REPLY"
    __fvm_w=${REPLY#refused: }
    fv.fm._nm "${__fvm_p##*/}" 40
    fv.fm._msg 'Cannot %s %s: %s' "$3" "$REPLY" "$__fvm_w"
    return 0
}

# ---- the gate (stage P2a, plan docs/dev/fm/plugins/PLAN.md §3.4) ------------------------
# In a plugin's panel kfm's own code for view, edit, new file, new folder,
# delete, rename, count, copy, move and names on the command line never runs.
# GATE: what an event can turn into -> the action word, `skip` for what is no
# action. p: fv.fm._pAct's words, l: fv.fm._clRoute's, c: the commands (cut at
# the first `_`), a: the keys TFmApp.HandleEvent and fv.fm._qs take themselves
# (never asked; 057_Gate.sh). A new key, command or menu item needs its row: an
# event without one is refused in a plugin's panel
declare -gA __FV_FM_GATE=(
    [p:enter]=enter [p:into]=enter [p:dbl]=enter [p:up]=up
    [p:sel0]=mark [p:sel1]=mark [p:inv]=mark [p:space]=mark [p:rclick]=mark
    [p:reread]=list [p:swap]=list [p:dot]=list
    [p:drive0]=go [p:drive1]=go [p:book]=go [p:places]=go
    [p:stat]=count [p:connect]=go [p:drop]=skip
    [l:key]=line [l:paste]=line [l:clip]=line [l:cx]=line [l:old]=line [l:new]=line [l:list]=line [l:run]=line
    [l:p]=names [l:t]=names [l:P]=names [l:T]=names [l:drop]=skip [l:bad]=skip
    [c:cmFmView]=view [c:cmFmEdit]=edit [c:cmFmNew]=new [c:cmFmMkdir]=mkdir [c:cmFmDelete]=delete
    [c:cmFmCopy]=copyout [c:cmFmRenMov]=moveout [c:cmFmRename]=rename [c:cmFmUnpack]=unpack [c:cmFmPack]=pack [c:cmFmTest]=test [c:cmFmStat]=count
    [c:cmFmNamesp]=names [c:cmFmNamest]=names [c:cmFmOtherp]=names [c:cmFmOthert]=names
    [c:cmFmSel0]=mark [c:cmFmSel1]=mark [c:cmFmSeli]=mark
    [c:cmFmSet0]=list [c:cmFmSet1]=list [c:cmFmRead0]=list [c:cmFmRead1]=list [c:cmFmSwap]=list [c:cmFmSearch]=list
    [c:cmFmDrive0]=go [c:cmFmDrive1]=go [c:cmFmPlaces]=go [c:cmFmBook]=go [c:cmFmConnect]=go [c:cmFmHist]=line
    [c:cmMenu]=app [c:cmFmHelp]=app [c:cmFmAbout]=app [c:cmFmOpt]=app [c:cmFmUserMenu]=app [c:cmFmScreen]=app
    [c:cmFmMenuOff]=skip [c:cmFmNext]=skip
    [c:cmFmConf1]=skip [c:cmFmConf2]=skip [c:cmFmConf3]=skip [c:cmFmConf4]=skip [c:cmFmConf5]=skip
    [c:cmQuit]=skip [c:cmResizeApp]=skip [c:cmPasteText]=skip
    [a:kbTab]=move [a:kbCtrlC]=line [a:kbCtrlO]=app [a:kbCtrlS]=list [a:kbAlt]=list
)

# fv.fm._can N WORD — rc 0: kfm's own code may do WORD in panel N. In a folder's
# panel always; in a plugin's the words that only move, mark, sort, search or go
# somewhere. Else rc 1, REPLY = why ('': the plugin says 2, so nothing is to be
# said). The plugin is asked (`Can`) about its own
# actions; its yes is a refusal too, but for a word whose member kfm calls then
# (__fvm_cm). No box. RESULT kept
fv.fm._can() {
    [[ -n ${__FV_FM_PL[$1]-} ]] || return 0
    # (lists in a text, not `case` patterns: 001's scan takes a `|` for a pipe)
    [[ ' move enter up mark list go line app skip ' != *" $2 "* ]] || return 0
    if [ "$2" = names ]; then REPLY='its names are no files'
    elif [ "$2" = unpack ]; then
        REPLY='F5 copies out of an archive'
        # (a plugin without an ending of its own is none)
        if [[ -z ${__FV_FM_PLE[${__FV_FM_PL[$1]}]-} ]]; then REPLY='this is no archive, F5 copies from it'; fi
    elif [ "$2" = pack ]; then REPLY='copy it to a folder first (F5)'
    elif [[ ' view edit new mkdir delete rename count copyout moveout copyin movein test ' == *" $2 "* ]]; then
        local RESULT='' __fvm_cs=0 __fvm_cm=' count view copyout moveout test delete mkdir rename copyin movein '
        fv.fm._plCall "${__FV_FM_PO[$1]}" Can "$2" "${__FV_FM_PD[$1]-}" || __fvm_cs=$?
        if (( ! __fvm_cs )) && [[ $__fvm_cm == *" $2 "* ]]; then return 0; fi
        if (( ! __fvm_cs )); then REPLY='kfm cannot do this in a plugin yet'
        elif (( __fvm_cs == 2 )); then REPLY=''
        else REPLY=${RESULT:-the plugin cannot do this}; fi
    else REPLY='kfm does not know this action'; fi
    return 1
}

# fv.fm._gate N KEY — rc 0: the event KEY (a row of GATE) may go on in panel N;
# rc 1: it may not, and a box has said why. F3 (view) on `..`, a folder or a link
# to one is `enter`. RESULT and REPLY kept
fv.fm._gate() {
    [[ -n ${__FV_FM_PL[0]-}${__FV_FM_PL[1]-} ]] || return 0
    local __fvm_gw=${__FV_FM_GATE[$2]-} __fvm_gp='do this in' RESULT='' REPLY=''
    if [ "$__fvm_gw" = view ]; then
        local -n __fvm_go=__FMFV_${1}_ord __fvm_gk=__FMFV_${1}_kind __fvm_gl=__FMFV_${1}_ld
        fv.fm._pull "$1"
        local __fvm_ge=${__fvm_go[${__FV_FM_FOC[$1]:-0}]-}
        if [[ -n $__fvm_ge ]] && { [ "${__fvm_gk[__fvm_ge]-}" = d ] || [ "${__fvm_gl[__fvm_ge]-}" = 1 ]; }; then __fvm_gw=enter; fi
    fi
    if fv.fm._can "$1" "$__fvm_gw"; then return 0; fi
    if [[ -z $REPLY ]]; then return 1; fi
    case $__fvm_gw in
        view) __fvm_gp='view in' ;;
        edit) __fvm_gp='edit in' ;;
        new) __fvm_gp='make a file in' ;;
        mkdir) __fvm_gp='make a folder in' ;;
        delete) __fvm_gp='delete in' ;;
        rename) __fvm_gp='rename in' ;;
        count) __fvm_gp='count in' ;;
        copyout) __fvm_gp='copy from' ;;
        moveout) __fvm_gp='move from' ;;
        names) __fvm_gp='insert names from' ;;
        unpack) __fvm_gp='unpack in' ;;
        pack) __fvm_gp='pack from' ;;
        test) __fvm_gp=test ;;
    esac
    fv.fm._msg 'Cannot %s %s: %s' "$__fvm_gp" "${__FV_FM_PL[$1]}" "$REPLY"
    return 1
}

# fv.fm._cmdGate CMD — fv.fm._gate for a command of TFmApp.HandleEvent: the
# panel it works on is told by its name, else it is the active one. No active one
# (a dialog is open): not asked, the functions do nothing then
fv.fm._cmdGate() {
    [[ -n ${__FV_FM_PL[0]-}${__FV_FM_PL[1]-} ]] || return 0
    local __fvm_an __fvm_gc=${1%%_*}
    fv.fm._act
    [[ -n $__fvm_an ]] || return 0
    case $__fvm_gc in
        cmFmSet[01]) __fvm_an=${__fvm_gc: -1} ;;
        cmFmRead[01]) __fvm_an=${__fvm_gc: -1} ;;
        cmFmDrive[01]) __fvm_an=${__fvm_gc: -1} ;;
        cmFmOther[pt]) __fvm_an=$(( 1 - __fvm_an )) ;;
    esac
    fv.fm._gate "$__fvm_an" "c:$__fvm_gc"
}

# fv.fm._xchg A B — the arrays named A and B (both indexed, sparse or not, or
# both associative) exchanged
fv.fm._xchg() {
    # (the attribute of an empty array under the caller's set -u: `local -` puts it back)
    local -
    set +u
    local -n __fvm_a=$1 __fvm_b=$2
    local __fvm_k
    if [[ ${__fvm_a@a} == *A* ]]; then local -A __fvm_t=(); else local -a __fvm_t=(); fi
    for __fvm_k in "${!__fvm_a[@]}"; do __fvm_t["$__fvm_k"]=${__fvm_a["$__fvm_k"]}; done
    __fvm_a=()
    for __fvm_k in "${!__fvm_b[@]}"; do __fvm_a["$__fvm_k"]=${__fvm_b["$__fvm_k"]}; done
    __fvm_b=()
    for __fvm_k in "${!__fvm_t[@]}"; do __fvm_b["$__fvm_k"]=${__fvm_t["$__fvm_k"]}; done
}

# fv.fm._swap — Ctrl+U: panel 0 and panel 1 exchange their listing, display,
# marks, caches and settings (sort, reverse, dirs first, dot names, mode,
# incomplete, folder, focus, top row, the list of its places and what "places"
# knows of it), no read; both pushed, so the titles and the prompt follow. The
# views and the active side stay. The settings are written: they say which panel
# has which list
fv.fm._swap() {
    local __fvm_s __fvm_a __fvm_b __fvm_t
    fv.fm._pull 0
    fv.fm._pull 1
    for __fvm_s in name kind size mtime mode ld ord dn mk fsz fdt fnm dsz marks; do fv.fm._xchg "__FMFV_0_$__fvm_s" "__FMFV_1_$__fvm_s"; done
    # (_dir: the folder the names are stat-ed in, on demand)
    __fvm_t=$__FMFV_0_dir __FMFV_0_dir=$__FMFV_1_dir __FMFV_1_dir=$__fvm_t
    for __fvm_s in SORT REV DF HID INC UP D FOC TOP MODE FOLD MCN MSZ OLD LZ LZK LZS LNG RCK RCW RCD RCP RCE RCL PL PO PD PT BASE; do
        __fvm_a="__FV_FM_$__fvm_s[0]" __fvm_b="__FV_FM_$__fvm_s[1]" __fvm_t=${!__fvm_a-}
        printf -v "$__fvm_a" '%s' "${!__fvm_b-}"
        printf -v "$__fvm_b" '%s' "$__fvm_t"
    done
    fv.fm._push 0
    fv.fm._push 1
    fv.fm._cfgSave || :
}

# fv.fm._drive N — the drive dialog of the Windows runtimes (fv.fm._pAct calls it
# only on those): a TDialog "Left drive" / "Right drive" with a TListBox of
# tdirectory.getLogicalDrives (C: D: …) and OK / Cancel; Enter or OK loads
# the focused drive's root (C:/) into panel N through fv.fm._go (a drive that
# cannot be read, no media: the message box). The active panel stays
fv.fm._drive() {
    local __fvm_d __fvm_l __fvm_h __fvm_x __fvm_y __fvm_s __fvm_sw __fvm_sh IFS=' '
    tdirectory.getLogicalDrives >/dev/null 2>&1 || return 0
    __FMFV_drv=($RESULT)
    if (( ! ${#__FMFV_drv[@]} )); then return 0; fi
    __fvm_h=$(( (${#__FMFV_drv[@]} > 10 ? 10 : ${#__FMFV_drv[@]}) + 6 ))
    fv.fm._scr
    if (( __fvm_h > __fvm_sh && __fvm_sh >= 6 )); then __fvm_h=$__fvm_sh; fi
    __fvm_x=$(( (__fvm_sw - 30) / 2 )) __fvm_y=$(( (__fvm_sh - __fvm_h) / 2 ))
    __fvm_s='Right drive'
    if [ "$1" = 0 ]; then __fvm_s='Left drive'; fi
    fv.views._newReserved "$FV_DESKTOP" fmdrive TDialog "$__fvm_x" "$__fvm_y" "$(( __fvm_x + 30 ))" "$(( __fvm_y + __fvm_h ))" "$__fvm_s" || return 0
    __fvm_d=$RESULT
    fv.views._newReserved "$__fvm_d" list TListBox 2 2 28 "$(( __fvm_h - 4 ))" 1 '' || :
    __fvm_l=$RESULT
    fv.views.insert "$__fvm_d" "$__fvm_l" || :
    fv.dialogs.newList "$__fvm_l" __FMFV_drv || :
    fv.views._newReserved "$__fvm_d" ok TButton 4 "$(( __fvm_h - 3 ))" 14 "$(( __fvm_h - 1 ))" 'O~K~' cmOK "$FV_BF_DEFAULT" || :
    fv.views.insert "$__fvm_d" "$RESULT" || :
    fv.views._newReserved "$__fvm_d" cancel TButton 16 "$(( __fvm_h - 3 ))" 26 "$(( __fvm_h - 1 ))" 'Cancel' cmCancel 0 || :
    fv.views.insert "$__fvm_d" "$RESULT" || :
    fv.views.selectNext "$__fvm_d" 0 || :
    fv.views.execView "$FV_DESKTOP" "$__fvm_d" || :
    __fvm_s=${RESULT-}
    local -n __fvm_ld=${__fvm_l}_data
    __fvm_x=${__fvm_ld[Focused]:-0}
    if [[ -n ${__FV_VW_LIVE[$__fvm_d]-} ]]; then "$__fvm_d.delete" || :; fi
    if [ "$__fvm_s" = cmOK ]; then
        fv.fm._abs "${__FMFV_drv[__fvm_x]-}"
        fv.fm._go "$1" "$REPLY" || :
    fi
    return 0
}

# fv.fm._pAct V — the panel's own keys (§8.1) and its double click, before
# TListViewer's (the table in "navigation", fv.fm.panel.sh). The event is cleared when taken. rc 0
# taken, the panel and the bars drawn; 2 taken, the focus may have moved
# (fv.fm._pEvent draws the mini status); 1 not the panel's
fv.fm._pAct() {
    local -n __fvm_d=${1}_data
    local __fvm_n=${__fvm_d[Num]:-0} __fvm_f=${__fvm_d[Focused]:-0} __fvm_a='' __fvm_m __fvm_x __fvm_y __fvm_h __fvm_c __fvm_hit=0
    local -n __fvm_or=__FMFV_${__fvm_n}_ord
    if [ "$FV_EV_WHAT" = evKeyDown ]; then
        case $FV_EV_KEY in
            kbEnter) __fvm_a=enter ;;
            kbCtrlPgDn) __fvm_a=into ;;
            kbCtrlPgUp) __fvm_a=up ;;
            kbCtrlR) __fvm_a=reread ;;
            kbCtrlU) __fvm_a=swap ;;
            kbCtrlL) __fvm_a=stat ;;
            kbBack) __fvm_a=up ;;
            kbAltPeriod) __fvm_a=dot ;;
            kbAltF1) __fvm_a=drive0 ;;
            kbAltF2) __fvm_a=drive1 ;;
            kbCtrlD) __fvm_a=book ;;
            kbAltDown) __fvm_a=places ;;
            kbCtrlF) __fvm_a=connect ;;
            kbCtrl[EXAGV]) __fvm_a=drop ;;
            kbChar) case $FV_EV_CHAR in '+') __fvm_a=sel1 ;; -) __fvm_a=sel0 ;; '*') __fvm_a=inv ;; ' ') __fvm_a=space ;; esac ;;   # (with the quick search on TFmApp.HandleEvent has taken the key: fv.fm._qs)
        esac
        if [[ $__fvm_a == drive? && $OSTYPE != cygwin* && $OSTYPE != msys* ]]; then __fvm_a=''; fi
    elif [ "$FV_EV_WHAT" = evMouseDown ]; then
        if (( ${FV_EV_MOUSE_BUTTONS:-0} & 2 )); then __fvm_a=rclick
        elif [ "${FV_EV_MOUSE_DOUBLE:-0}" = 1 ]; then __fvm_a=dbl; fi
    fi
    if [[ -z $__fvm_a ]]; then return 1; fi
    # (the gate: a press before it focuses or marks, then every action)
    if [[ $__fvm_a == dbl || $__fvm_a == rclick ]] && ! fv.fm._gate "$__fvm_n" "p:$__fvm_a"; then fv.views.clearEvent "$1"; return 2; fi
    if [ "$__fvm_a" = dbl ] || [ "$__fvm_a" = rclick ]; then
        # (FV's mouse-down on the item under the mouse, TListViewer's SelectItem
        # without its mark toggle; a click past the last row only focuses. A right
        # click: the panel made current as a left click does, the row under it
        # marked and the focus on the row below it, as Ins does)
        __fvm_h=${__fvm_d[SizeY]:-1} __fvm_c=${__fvm_d[NumCols]:-1} __fvm_x=$(( FV_EV_MOUSE_X - __FV_VW_AX[$1] )) __fvm_y=$(( FV_EV_MOUSE_Y - __FV_VW_AY[$1] ))
        if (( __fvm_h < 1 )); then __fvm_h=1; fi
        if (( __fvm_c < 1 )); then __fvm_c=1; fi
        __fvm_f=$(( __fvm_y + __fvm_h * (__fvm_x / (${__fvm_d[SizeX]:-0} / __fvm_c + 1)) + ${__fvm_d[TopItem]:-0} ))
        if (( __fvm_f < ${__fvm_d[Range]:-0} )); then __fvm_hit=1; fi   # (the click is inside the panel: positional events go to the view under the mouse)
        if [ "$__fvm_a" = rclick ]; then
            fv.views._viewEvent "$1"
            if (( __fvm_hit )) && [[ -n ${__FV_VW_LIVE[$1]-} ]]; then
                __fvm_m=$__fvm_f __fvm_c=${__fvm_d[Focused]:-0} __fvm_x=$(( __fvm_f + 1 )) __fvm_y=0
                if (( __fvm_x >= ${__fvm_d[Range]:-0} )); then __fvm_x=$__fvm_f; fi
                if fv.fm._markAt "$__fvm_n" "$__fvm_m" t; then __fvm_y=1; fv.fm._did "$__fvm_n"; fi
                if (( __fvm_y && __fvm_c != __fvm_m && __fvm_x != __fvm_m )); then fv.views._lvRows "$1" "$__fvm_m" "$__fvm_m"; fi
                fv.views.listFocusItem "$1" "$__fvm_x" || :
            fi
            fv.views.clearEvent "$1"
            return 2
        fi
        __fvm_m=${__fvm_d[Marks]-} __fvm_d[Marks]=''
        fv.views._lvEvent "$1"
        __fvm_d[Marks]=$__fvm_m
        if (( ! __fvm_hit )); then return 2; fi
        __fvm_a=enter
    else
        fv.views.clearEvent "$1"
    fi
    if ! fv.fm._gate "$__fvm_n" "p:$__fvm_a"; then fv.views.clearEvent "$1"; return 2; fi
    case $__fvm_a in
        enter) fv.fm._enter "$__fvm_n" 1 ;;
        into) fv.fm._enter "$__fvm_n" 0 ;;
        up) fv.fm._up "$__fvm_n" ;;
        reread) fv.fm._again "$__fvm_n" ;;
        swap) fv.fm._swap ;;
        dot) fv.fm._set "$__fvm_n" hid "$(( ${__FV_FM_HID[$__fvm_n]:-1} == 1 ? 0 : 1 ))" ;;
        drive?) fv.fm._drive "${__fvm_a#drive}" || : ;;
        sel?) fv.fm._sel "$__fvm_n" "${__fvm_a#sel}" ;;
        inv) fv.fm._sel "$__fvm_n" i ;;
        stat) fv.fm._stats "$__fvm_n" ;;
        book) fv.fm._books "$__fvm_n" ;;
        places) fv.fm._recents "$__fvm_n" places ;;
        connect) fv.fm._connect "$__fvm_n" ;;
        space) fv.fm._space "$__fvm_n" "$1" "$__fvm_f"; return 2 ;;
        *) return 2 ;;
    esac
    return 0
}

# ---- out of a plugin (archives KA2, docs/dev/fm/archives/KA_CARD.md "F5") -------------------------
# F5 in a plugin's panel: fv.fm._cpKey's box and target line, then fv.fm._unOut:
#
# 1. U, a new folder `.kfm-un-PID-K` in the target folder T, for nobody else, held open like
#    T, with an empty folder `new` in it; `Get` puts the entries there. So the device is T's, and
#    a file goes to its place by a rename.
# 2. fv.fm._unSort: what is not in U/new, and a file or a link that has a WHY, is not placed; for the
#    folders whose WHY begins with a `?` one question, before any other.
# 3. The placing is fv.fm.moveItems of U/new/NAME: its questions, merges, errors and Retry.
#    By dynamic scope it knows: _un U/new, '' or not set in every other copy and move; _ut the text
#    that stands for it on the screen, the panel's title (fv.fm._unTx); _uw[k PATH] the WHY of an item;
#    _ua the paths of those not placed. It speaks of a copy then, looks after no
#    source (no manifest, nothing deleted, no word that it is kept), may change the mode of a
#    folder in U, and leaves the panels' reading to fv.fm._unOut, for U is in T.
# 4. A WHY is a row of the error list, which a Retry only lists again. The mark goes from what was placed
#    whole and without a WHY.
# 5. U is removed once the error box is closed (a Retry takes from it). A kfm that ends before that: by
#    fv.fm._unDog, a process of its own (the job's watchdog lives as long as one job).
# 6. F6 (fv.fm._unOut's `move`): the same, `Get` and `Remove` know that it is one, and then fv.fm._unGone: one `Remove` of the
#    entries that are whole in T (_ok[k NAME], by fv.fm._cpUnmark: those whose mark goes), and nothing else. _mv: it is a move, _x why
#    nothing is removed.

# fv.fm._unTx TEXT — REPLY = TEXT, with the plugin's place in the place of U/new
fv.fm._unTx() {
    REPLY=$1
    if [[ -n ${__fvmc_un-} ]]; then REPLY=${REPLY//"$__fvmc_un"/"$__fvmc_ut"}; fi
}

# fv.fm._unOut N NAMES T [NAME [move]] — the entries of panel N, a plugin's, whose names the array
# NAMES holds, copied into the folder T, one also as NAME; move: moved
fv.fm._unOut() {
    # (fv.fm.moveItems lets go of the folders it holds: U could not be removed on Windows)
    local __fvmc_so='' __fvmu_mv=${5-} __fvmu_x=''
    local -A __fvmu_ok=()
    local __fvmc_t=$3 __fvmc_fd='' __fvmc_s='' __fvmc_un='' __fvmc_ut=${__FV_FM_PT[$1]-} __fvm_uf='' __fvm_ud='' __fvm_w __fvm_c=0 __fvm_p RESULT='' REPLY=''
    local -n __fvm_in=$2
    local -a fmun_nm=() fmun_why=() fmun_it=() __fvmc_ua=()
    local -A __fvmc_uw=()
    if tjob.isOpen; then return 0; fi
    fmun_nm=("${__fvm_in[@]}")
    fv.fm._unBeg
    if [[ -n $__fvm_w ]]; then fv.fm._unNone "$__fvm_w"
    else
        __fvmc_un=$__fvmc_s/new
        fv.fm._plCall "${__FV_FM_PO[$1]}" Get "${__FV_FM_PD[$1]-}" fmun_nm "$__fvmc_un" fmun_why ${5:+move} || __fvm_c=$?
        if (( __fvm_c == 1 )); then __fvm_w=${RESULT:-no reason given}
        elif (( ! __fvm_c )); then fv.fm._unPut "${4-}" || :; fi
        if [ "${__FV_FM_EH[0]-}" = fv.fm._mvRetry ]; then __FV_FM_EH=(); fi
        fv.fm._unRm
        # (no panel is read before that: the plugin has to have what `Get` read)
        if (( ! ${#__fvmu_ok[@]} )) || ! fv.fm._unGone "$1" "${4-}"; then
            for __fvm_c in 0 1; do if [[ -n ${__FV_FM_D[__fvm_c]-} ]]; then fv.fm._reread "$__fvm_c"; fi; done
        fi
        if [[ -n $__fvm_w ]]; then fv.fm._msg 'Cannot %s from %s: %s' "${5:-copy}" "${__FV_FM_PL[$1]}" "${__fvm_w//[[:cntrl:]]/?}"; fi
    fi
    if [[ -n $__fvmc_fd ]]; then exec {__fvmc_fd}<&-; fi
}

# fv.fm._unGone N [NAME] — in fv.fm._unOut, all is placed: the entries of _ok, each of them there in T (one as NAME), removed from
# panel N's place. rc 0: they are, and the panels are read again. rc 1: none is, and a box says why
fv.fm._unGone() {
    local __fvm_p __fvm_s=0 __fvm_x=$__fvmu_x RESULT='' REPLY=''
    local -a fmpd_n=()
    if [[ -z $__fvm_x ]]; then fv.fm._cpTw; __fvm_x=$REPLY; fi
    for __fvm_p in "${fmun_nm[@]}"; do
        if [[ -z ${__fvmu_ok[k$__fvm_p]-} ]]; then continue; fi
        fmpd_n+=("$__fvm_p")
        __fvm_p=${2:-$__fvm_p}
        fv.fm._join "$__fvmc_t" "$__fvm_p"
        if [[ -n $__fvm_x || -e $REPLY || -L $REPLY ]]; then continue; fi
        fv.fm._nm "$__fvm_p" 60
        __fvm_x="$REPLY is not in the target any more"
    done
    if [[ -z $__fvm_x ]]; then
        fv.fm._plCall "${__FV_FM_PO[$1]}" Remove "${__FV_FM_PD[$1]-}" fmpd_n moved || __fvm_s=$?
        if (( ! __fvm_s )) || { (( __fvm_s == 2 )) && [ "$__FV_FM_PLR" = 0 ]; }; then
            fv.fm._did "$1"
            fv.fm._plDone "$1"
            return 0
        fi
        __fvm_x=${RESULT:-no reason given}
        if (( __fvm_s == 2 )); then __fvm_x=cancelled; fi
    fi
    fv.fm._msg 'The files are copied. They are still in the archive: %s' "${__fvm_x//[[:cntrl:]]/?}"
    return 1
}

# fv.fm._unBeg — the caller's T (_t) held (_fd) and looked at, U in it made; the error list and the notes emptied.
# __fvm_w = why it cannot be ('' it is)
fv.fm._unBeg() {
    local RESULT='' REPLY=''
    fv.fm.errNew
    __FV_FM_CPN=()
    if [[ -d $__fvmc_t ]] && tjob.hold "$__fvmc_t"; then __fvmc_fd=$RESULT; fi
    fv.fm._cpTw
    __fvm_w=$REPLY
    if [[ -z $__fvm_w && -z $__fvmc_fd ]]; then fv.fm._delWhy nofd; __fvm_w=$REPLY
    elif [[ -z $__fvm_w ]] && ! fv.fm._unNew; then __fvm_w='not copied: the target folder cannot be written'; fi
}

# fv.fm._unPut [NAME] — what `Get` has put into the caller's _un (its names fmun_nm, their WHY fmun_why) placed in T,
# one also as NAME; the error box. rc 1: Esc in the question of fv.fm._unSort
fv.fm._unPut() {
    local RESULT='' REPLY=''
    fv.fm._cpTw
    if [[ -n $REPLY ]]; then fv.fm._unNone "$REPLY"; return 0; fi
    fv.fm._unSort || return 1
    if (( ${#fmun_it[@]} )); then
        tjob.heldRef "$__fvmc_fd"
        fv.fm.moveItems fmun_it "$__fvmc_t" "${1-}" "$RESULT" || :
    else
        fv.fm._unRows
        fv.fm.errEnd Copied "${#fmun_nm[@]}"
    fi
}

# fv.fm._unNone WHY — nothing can be copied, the box says it of each entry
fv.fm._unNone() {
    local __fvm_p
    for __fvm_p in "${fmun_nm[@]}"; do fv.fm.errAdd "$__fvmc_ut/$__fvm_p" "$1"; done
    fv.fm.errEnd Copied "${#fmun_nm[@]}"
}

# fv.fm._unNew — in fv.fm._unBeg: U made (_s), held (__fvm_uf), its watchdog started (__fvm_ud the
# end of its pipe). Both words for the mode: as tjob.stage's. rc 1: it cannot be
fv.fm._unNew() {
    local RESULT=''
    __FV_FM_NK=$(( __FV_FM_NK + 1 ))
    fv.fm._join "$__fvmc_t" ".kfm-un-$BASHPID-$__FV_FM_NK"
    # (one that is there is not kfm's: mkdir fails)
    ( umask 077; tjob.tool /dev/null mkdir -m 700 -- "$REPLY" "$REPLY/new" ) || return 1
    __fvmc_s=$REPLY
    if ! tjob.hold "$__fvmc_s"; then
        tjob.tool /dev/null rmdir -- "$__fvmc_s/new" "$__fvmc_s" || :
        return 1
    fi
    __fvm_uf=$RESULT
    # (none: kfm removes U itself all the same)
    { exec {__fvm_ud}>| >(fv.fm._unDog "$__fvmc_s" "$__fvm_uf"); } 2>/dev/null || __fvm_ud=''
}

# fv.fm._unDog U FD — U's watchdog: at the end of its input, which kfm alone holds open, U is gone, or
# kfm is. Then: a second for the job's own watchdog to end the tools, and U removed, a few tries
fv.fm._unDog() {
    set +efuvx +o pipefail; trap - ERR DEBUG RETURN
    trap '' INT TERM HUP QUIT TSTP WINCH PIPE
    exec 1>/dev/null 2>/dev/null
    kproc.closeFds "$2"
    local __fvm_l
    local -a __fvm_x
    # (nothing is ever written there: it waits for the end)
    mapfile -t __fvm_x
    for __fvm_l in 1 2 3 4 5 6; do
        if [[ ! -e $1 && ! -L $1 ]] || ! tjob.held "$1" "$2"; then break; fi
        tjob.tool /dev/null sleep 1 || :
        if fv.fm._unDel "$1" "$2"; then break; fi
    done
    exit 0
}

# fv.fm._unDel U FD — U and all that is in it removed, while it is the folder FD holds and, for
# where a hold is by the path (tjob.heldTells), has kfm's `new` in it: never another one's that has its name. What an archive
# gave may be folders without `w` and, on a Mac, files with a flag. rc 1: something is there still
fv.fm._unDel() {
    if [[ ! -e $1 && ! -L $1 ]]; then return 0; fi
    if [[ -L $1 || -L $1/new || ! -d $1/new ]] || ! tjob.held "$1" "$2"; then return 1; fi
    tjob.tool /dev/null rm -rf -- "$1" || :
    if [[ -d $1 && ! -L $1 ]] && tjob.held "$1" "$2"; then
        if type -P chflags >/dev/null; then tjob.tool /dev/null chflags -R -- nouchg,nouappnd,noschg,nosappnd "$1" || :; fi
        tjob.tool /dev/null chmod -R -- u+rwx "$1" || :
        tjob.tool /dev/null rm -rf -- "$1" || :
        if [[ -d $1 && ! -L $1 ]] && tjob.held "$1" "$2"; then fv.fm._jonrm "$1"; fi
    fi
    [[ ! -e $1 && ! -L $1 ]]
}

# fv.fm._unRm — at the end: U removed, where T is now (fv.fm._cpFind), and let go; a
# box when it stays. The watchdog ends by itself, its input closed after that
fv.fm._unRm() {
    local __fvm_u=$__fvmc_s
    if ! tjob.held "$__fvmc_t" "$__fvmc_fd" && fv.fm._cpFind; then fv.fm._join "$REPLY" "${__fvmc_s##*/}"; __fvm_u=$REPLY; fi
    if ! fv.fm._unDel "$__fvm_u" "$__fvm_uf"; then
        fv.fm._nmid "$__fvm_u" 100
        fv.fm._msg "The copy's temporary folder could not be removed: %s" "$REPLY"
    fi
    exec {__fvm_uf}<&-
    if [[ -n $__fvm_ud ]]; then exec {__fvm_ud}>&-; fi
}

# fv.fm._unSort — in fv.fm._unPut: what `Get` has left in _un told by the disk and its WHY: the items to
# place into fmun_it, the others into _ua, each WHY into _uw. The question for the `?` folders: No, they are
# not placed. rc 1: Esc there, nothing is
fv.fm._unSort() {
    local __fvm_i __fvm_p __fvm_w __fvm_n=0 __fvm_l='' __fvm_a=0
    for __fvm_i in "${!fmun_nm[@]}"; do
        __fvm_p=$__fvmc_un/${fmun_nm[__fvm_i]} __fvm_w=${fmun_why[__fvm_i]-}
        if [[ $__fvm_w == '?'* && -d $__fvm_p && ! -L $__fvm_p ]]; then
            if (( ! __fvm_n )); then __fvm_l=${__fvm_w:1}; fi
            __fvm_n=$(( __fvm_n + 1 ))
        fi
    done
    if (( __fvm_n )); then
        fv.fm._unTx "${__fvm_l:-no reason given}"
        fv.fm._nm "$REPLY" 300
        __fvm_l="$__fvm_n folders: ${REPLY%.}. Copy them all the same?"
        if (( __fvm_n == 1 )); then __fvm_l="1 folder: ${REPLY%.}. Copy it all the same?"; fi
        # (Alt+F9: which archive it is)
        __fvm_w=Copy
        if [[ -n ${__fvmc_ug-} ]]; then fv.fm._nm "${__fvmc_ut##*/}" 40; __fvm_w="Unpack $REPLY"; fi
        fv.fm._ask "$__fvm_w" "The tool reported an error for $__fvm_l" || __fvm_a=$?
        if (( __fvm_a > 1 )); then return 1; fi
    fi
    for __fvm_i in "${!fmun_nm[@]}"; do
        __fvm_p=$__fvmc_un/${fmun_nm[__fvm_i]} __fvm_w=${fmun_why[__fvm_i]-}
        if [[ -e $__fvm_p || -L $__fvm_p ]] && { [[ -z $__fvm_w ]] || { [[ -d $__fvm_p && ! -L $__fvm_p ]] && { [[ $__fvm_w != '?'* ]] || (( ! __fvm_a )); }; }; }; then fmun_it+=("$__fvm_p")
        else __fvmc_ua+=("$__fvm_p") __fvm_w=${__fvm_w:-the plugin did not give it}; fi
        if [[ $__fvm_w == '?'* ]]; then __fvm_w=${__fvm_w:1} __fvm_w=${__fvm_w:-no reason given}; fi
        if [[ -n $__fvm_w ]]; then __fvmc_uw[k$__fvm_p]=${__fvm_w:0:1000}; fi
    done
}

# fv.fm._unRows — the entries that are not placed (_ua) listed, each with its WHY
fv.fm._unRows() {
    local __fvm_p __fvm_e
    for __fvm_p in ${__fvmc_ua[@]+"${__fvmc_ua[@]}"}; do
        fv.fm.errAdd "$__fvm_p" "${__fvmc_uw[k$__fvm_p]}"
        # (no tool's line in its place)
        __fvm_e=${__FV_FM_EPX[k$__fvm_p]}
        __FV_FM_ET[__fvm_e]=''
    done
}

# fv.fm._unMarks — the marks that fv.fm._cpUnmark has taken from the plugin's panel, off its rows
fv.fm._unMarks() {
    local __fvm_n=${__fvmc_pn-} RESULT=''
    if [[ -z $__fvm_n ]] || (( ! ${__FV_FM_MCN[__fvm_n]:-0} )); then return 0; fi
    fv.fm._pull "$__fvm_n"
    fv.fm._view "$__fvm_n"
    fv.fm._push "$__fvm_n"
}

# ---- whole archives (archives KA3, docs/dev/fm/archives/KA_CARD.md "Alt+F9") ------------------------
# Alt+F9 and `File`, `Unpack...` in a folder's panel (fv.fm._unpack; in a plugin's the gate refuses it): the marked
# files, else the focused one, each opened by an object of a plugin that no panel shows (fv.fm._ufOne, also for "the test"
# below), and all that is in it placed as F5 out of a plugin's panel does it ("out of a plugin" above), one archive after the other:
#
# 1. One U for all. An archive K has U/new/K, which is the _un of its placing, and _ut its path. Into a folder of its
#    own: `Get` fills U/new/K/NAME, and that folder is the one item; what is not whole in it is
#    its WHY with a `?`, so it is asked about.
# 2. The rows of all go into one error box at the end. __fvmc_ug, set by fv.fm._ufPut and _ufRetry alone, makes the engine
#    show none: fv.fm.errEnd leaves its total there; _us not 0: something was skipped, an item or what is in a merged folder, _ux 1 the user
#    ended it, which ends all. fmuf_p _m _t the rows gathered (as EP EM ET), _k[k PATH] _w[k PATH] KIND
#    and WHY for a Retry (as fv.fm._cpRetry has them), _po[K] its policy, _n the total.
# 3. A row with the archive's own path (or one below it) is one for all of it (it cannot be opened, or lacks what no panel shows); a
#    Retry only lists it again.
# 4. While this runs no entry of any archive replaces one of the archives (rows of SRP, the object `fmunpack`).
# 5. The mark goes from an archive of which all was placed: no row, no skip (fmuf_bad[K], fmuf_ok[K]).

# fv.fm._unpack — Alt+F9 in the active panel
fv.fm._unpack() {
    local __fvm_an __fvm_e __fvm_o __fvm_lb __fvm_nt='' __fvmc_to='' __fvmc_as='' __fvmc_own=0 RESULT='' REPLY=''
    local -a fmuf_it=() fmuf_nm=()
    fv.fm._act
    if [[ -z $__fvm_an || -n ${__FV_FM_PL[$__fvm_an]-} ]]; then return 0; fi
    fv.fm._ufSel "$__fvm_an" unpack || return 0
    if (( ${#fmuf_it[@]} > 1 )); then __fvmc_own=1; fi
    __fvm_o=$(( 1 - __fvm_an ))
    __fvm_e=${__FV_FM_D[__fvm_o]-}
    if [[ -n ${__FV_FM_PL[__fvm_o]-} ]]; then __fvm_e='' __fvm_nt="Not into ${__FV_FM_PL[__fvm_o]}: only into a folder"; fi
    fv.fm._cpDlg "Unpack $__fvm_lb to:" "$__fvm_e" Unpack "$__fvm_nt" 'Each into a folder of its ~o~wn' || return 0
    __fvm_e=$REPLY
    # (2: a name that is not there is no new name for an archive)
    if ! fv.fm._cpTo "$__fvm_an" "$__fvm_e" 2; then fv.fm._msg 'Cannot unpack to %s: %s' "$__fvm_e" "$REPLY"; return 0; fi
    fv.fm._did "$__fvm_an"
    if [[ $__fvmc_to -ef ${__FV_FM_D[__fvm_o]-} ]]; then fv.fm._did "$__fvm_o"; fi
    fv.fm._ufAll "$__fvm_an" "$__fvmc_to"
}

# fv.fm._ufSel N VERB — the caller's fmuf_it = the paths of the marked entries of panel N, a folder's, else of the focused one,
# fmuf_nm their names there, __fvm_lb what a box calls them. rc 1: none, or one that is no file (a box: `Cannot VERB`)
fv.fm._ufSel() {
    local __fvm_e __fvm_sw __fvm_sh
    local -a __fvm_tg=() __fvml_fn=() __fvml_du=()
    fv.fm._targets "$1" __fvm_tg all || return 1
    local -n __fvm_yn=__FMFV_${1}_name
    fv.fm._lgNames "$1" __fvm_tg
    for __fvm_e in "${__fvm_tg[@]}"; do
        if fv.fm._lgPath "$1" "$__fvm_e"; then fmuf_it+=("$REPLY") fmuf_nm+=("${__fvm_yn[__fvm_e]}"); fi
    done
    if (( ! ${#fmuf_it[@]} )); then return 1; fi
    __fvm_lb="${#fmuf_it[@]} archives"
    if (( ${#fmuf_it[@]} > 1 )); then return 0; fi
    fv.fm._scr
    fv.fm._nm "${fmuf_nm[0]}" "$(( (__fvm_sw > 64 ? 64 : __fvm_sw) - 17 ))"
    __fvm_lb=$REPLY
    if ! [[ -f ${fmuf_it[0]} ]]; then fv.fm._msg 'Cannot %s %s: it is not a file' "$2" "$__fvm_lb"; return 1; fi
}

# fv.fm._ufAll N T — in fv.fm._unpack: the archives fmuf_it (their names in panel N: fmuf_nm) into the folder T
fv.fm._ufAll() {
    local __fvmc_t=$2 __fvmc_fd='' __fvmc_s='' __fvmc_un='' __fvmc_ut='' __fvm_uf='' __fvm_ud='' __fvmc_pn='' __fvm_w='' __fvm_k __fvm_p
    local __fvmc_ug='' __fvmc_us=0 __fvmc_ux=0 fmuf_n=0
    local -a fmuf_p=() fmuf_m=() fmuf_t=() fmuf_po=() fmuf_bad=() fmuf_ok=() fmuf_cpn=() __fvmc_ua=()
    local -A fmuf_k=() fmuf_w=() __fvmc_uw=()
    if tjob.isOpen; then return 0; fi
    fv.fm._unBeg
    if [[ -n $__fvm_w ]]; then
        for __fvm_p in "${fmuf_it[@]}"; do fv.fm.errAdd "$__fvm_p" "$__fvm_w"; done
        fv.fm.errEnd Unpacked "${#fmuf_it[@]}"
    else
        for __fvm_p in "${fmuf_it[@]}"; do fv.fm._srcRow "$__fvm_p" f fmunpack; done
        for __fvm_k in "${!fmuf_it[@]}"; do fv.fm._ufOne "$__fvm_k" || break; done
        fv.fm._ufNote
        fv.fm._ufList
        fv.fm.errEnd Unpacked "$fmuf_n"
        for __fvm_p in ${__FV_FM_EP[@]+"${__FV_FM_EP[@]}"}; do
            if [[ $__fvm_p == "$__fvmc_s/new/"* ]]; then __fvm_p=${__fvm_p#"$__fvmc_s/new/"}; fmuf_bad[${__fvm_p%%/*}]=1; fi
        done
        local -n __fvm_mk=__FMFV_${1}_marks
        for __fvm_k in ${fmuf_ok[@]+"${!fmuf_ok[@]}"}; do
            __fvm_p=${fmuf_nm[__fvm_k]}
            if [[ -z ${fmuf_bad[__fvm_k]-} && -n ${__fvm_mk[$__fvm_p]-} ]]; then __fvm_mk["$__fvm_p"]=''; fi
        done
        fv.fm._srcDrop fmunpack
        if [ "${__FV_FM_EH[0]-}" = fv.fm._ufRetry ]; then __FV_FM_EH=(); fi
        fv.fm._unRm
        for __fvm_k in 0 1; do if [[ -n ${__FV_FM_D[__fvm_k]-} ]]; then fv.fm._reread "$__fvm_k"; fi; done
    fi
    if [[ -n $__fvmc_fd ]]; then exec {__fvmc_fd}<&-; fi
}

# fv.fm._ufOne K [test] — the archive K: opened, unpacked and placed (test: tested), closed. rc 1: the user's Esc
fv.fm._ufOne() {
    local __fvm_f=${fmuf_it[$1]} __fvm_g __fvm_o='' __fvm_pl='' __fvm_b='' __fvm_s=0 RESULT='' REPLY=''
    local __kk_return_silent=1
    if [[ -z ${2-} ]]; then
        __fvmc_un=$__fvmc_s/new/$1 __fvmc_ut=$__fvm_f __fvmc_ua=()
        fv.fm._cpTw
        if [[ -n $REPLY ]]; then fv.fm._ufRow "$1" "$REPLY"; return 0; fi
    fi
    if ! [[ -f $__fvm_f ]]; then fv.fm._ufRow "$1" 'it is not a file'; return 0; fi
    if ! fv.fm._plOf "${__fvm_f##*/}" 1 && ! fv.fm._plOf '' 0; then fv.fm._ufRow "$1" 'no plugin opens it'; return 0; fi
    __fvm_g=$REPLY
    if ! fv.fm._plLoad "$__fvm_g" quiet; then fv.fm._ufRow "$1" "its plugin cannot be loaded: $__fvm_g"; return 0; fi
    fv.fm._plNew "$__fvm_g" "$__fvm_f" || __fvm_s=$?
    if (( __fvm_s == 2 )); then return 1; fi
    if (( __fvm_s )); then fv.fm._ufRow "$1" "$REPLY"; return 0; fi
    if [[ -n ${2-} ]]; then fv.fm._ufTest "$1" "$__fvm_o" "$__fvm_pl" || __fvm_s=1
    else fv.fm._ufGet "$1" || __fvm_s=1; fi
    fv.fm._plClose "$__fvm_o"
    return "$__fvm_s"
}

# fv.fm._ufGet K — in fv.fm._ufOne, its object _o open at the place _pl: all that is in it unpacked and placed. rc as there
fv.fm._ufGet() {
    local __fvm_s=0 __fvm_d=$__fvmc_un __fvm_n=''
    local -a fmun_nm=() fmun_why=() fmun_it=() fmuf_all=() __fvm_dd=()
    fv.fm._plCall "$__fvm_o" Can copyout "$__fvm_pl" || __fvm_s=$?
    if (( __fvm_s == 1 )); then fv.fm._ufRow "$1" "${RESULT:-the plugin cannot do this}"; return 0; fi
    if (( ! __fvm_s )); then fv.fm._plRead "$__fvm_o" "$__fvm_pl" || __fvm_s=$?; fi
    fmun_nm=(${__FMPL_name[@]+"${__FMPL_name[@]}"})
    unset __FMPL_name __FMPL_kind __FMPL_size __FMPL_mtime __FMPL_mode __FMPL_ld
    if (( __fvm_s == 1 )); then fv.fm._ufRow "$1" "${REPLY:-no reason given}"; return 0; fi
    if (( __fvm_s )); then return 1; fi
    __fvm_dd=("$__fvmc_un")
    if (( __fvmc_own )); then fv.fm._ufOwn "${__fvm_f##*/}"; __fvm_n=$REPLY __fvm_d+=/$REPLY; __fvm_dd+=("$__fvm_d"); fi
    # (by the user's own umask: the second one is what the target gets)
    if ! tjob.tool /dev/null mkdir -- "${__fvm_dd[@]}"; then fv.fm._ufRow "$1" 'no temporary folder can be made'; return 0; fi
    fv.fm._plCall "$__fvm_o" Get "$__fvm_pl" fmuf_all "$__fvm_d" fmun_why || __fvm_s=$?
    if (( __fvm_s == 1 )); then fv.fm._ufRow "$1" "${RESULT:-no reason given}"; return 0; fi
    if (( __fvm_s )); then return 1; fi
    if [[ -n $__fvm_n ]]; then
        fv.fm._ufWhy
        fmun_nm=("$__fvm_n") fmun_why=()
        if [[ -n $REPLY ]]; then
            fmuf_bad[$1]=1 fmun_why[0]="?$REPLY"
            # (nothing came out of it: no empty folder in its place, and no question)
            if fv.fm._mt "$__fvm_d"; then tjob.tool /dev/null rmdir -- "$__fvm_d" || :; fi
        fi
    elif [[ -n ${fmun_why[${#fmun_nm[@]}]-} ]]; then
        __fvm_d=${fmun_why[${#fmun_nm[@]}]}
        fv.fm._ufRow "$1" "${__fvm_d#'?'}"
    fi
    if (( ${#fmun_nm[@]} )); then fv.fm._ufPut "$1" || return 1; fi
    fmuf_ok[$1]=1
}

# fv.fm._ufPut K — in fv.fm._ufGet: what is unpacked placed, the engine's rows gathered. rc 1: the user's Esc
fv.fm._ufPut() {
    fv.fm._cpTw
    if [[ -n $REPLY ]]; then fv.fm._ufRow "$1" "$REPLY"; return 0; fi
    __fvmc_ug=- __fvmc_us=0 __fvmc_ux=0
    fv.fm.errNew
    __FV_FM_CPN=()
    fv.fm._unPut '' || __fvmc_ux=1
    # (Esc in a question: nothing is placed, and nothing is told)
    if ! [ "$__fvmc_ug" = - ]; then fmuf_n=$(( fmuf_n + __fvmc_ug )); fv.fm._ufTake "$1"; fi
    __fvmc_ug=''
    if (( __fvmc_us )); then fmuf_bad[$1]=1; fi
    (( ! __fvmc_ux ))
}

# fv.fm._ufTake K — the engine's rows (EP EM ET, its hook EH) and notes (CPN) more in fmuf_…: the archive's
# path for _un in the texts, and its name before them when there are more archives than one
fv.fm._ufTake() {
    local __fvm_i __fvm_p __fvm_a='' REPLY
    if (( ${#fmuf_it[@]} > 1 && ! __fvmc_own )); then __fvm_a="${__fvmc_ut##*/}: "; fi
    fmuf_cpn+=(${__FV_FM_CPN[@]+"${__FV_FM_CPN[@]}"})
    __FV_FM_CPN=()
    fmuf_po[$1]=${__FV_FM_EH[4]-}
    for (( __fvm_i = 5; __fvm_i + 2 < ${#__FV_FM_EH[@]}; __fvm_i += 3 )); do
        fmuf_k[k${__FV_FM_EH[__fvm_i]}]=${__FV_FM_EH[__fvm_i + 1]} fmuf_w[k${__FV_FM_EH[__fvm_i]}]=${__FV_FM_EH[__fvm_i + 2]}
    done
    for __fvm_i in "${!__FV_FM_EP[@]}"; do
        __fvm_p=${__FV_FM_EP[__fvm_i]}
        fmuf_p+=("$__fvm_p")
        # (no hook: nothing of it could be placed)
        if (( ! ${#__FV_FM_EH[@]} )); then fmuf_k[k$__fvm_p]=x fmuf_w[k$__fvm_p]=${__FV_FM_EM[__fvm_i]} fmuf_bad[$1]=1; fi
        fv.fm._unTx "${__FV_FM_EM[__fvm_i]:-failed}"
        fmuf_m+=("$__fvm_a$REPLY")
        fv.fm._unTx "${__FV_FM_ET[__fvm_i]}"
        fmuf_t+=("${REPLY:+$__fvm_a$REPLY}")
    done
}

# fv.fm._ufRow K WHY — a row for the archive K itself
fv.fm._ufRow() {
    local __fvm_p=${fmuf_it[$1]}
    fmuf_p+=("$__fvm_p") fmuf_m+=("$2") fmuf_t+=('') fmuf_k[k$__fvm_p]=x fmuf_w[k$__fvm_p]=$2 fmuf_bad[$1]=1
    fmuf_n=$(( fmuf_n + 1 ))
}

# fv.fm._ufList — the error list = the rows gathered; the hook when one of them can be tried again
fv.fm._ufList() {
    local __fvm_i
    fv.fm.errNew
    for __fvm_i in ${fmuf_p[@]+"${!fmuf_p[@]}"}; do
        __FV_FM_EPX[k${fmuf_p[__fvm_i]}]=$__fvm_i
        if [[ -z ${fmuf_k[k${fmuf_p[__fvm_i]}]-} ]]; then __FV_FM_EH=(fv.fm._ufRetry); fi
    done
    __FV_FM_EP=(${fmuf_p[@]+"${fmuf_p[@]}"}) __FV_FM_EM=(${fmuf_m[@]+"${fmuf_m[@]}"}) __FV_FM_ET=(${fmuf_t[@]+"${fmuf_t[@]}"})
}

# fv.fm._ufRetry LIST — the Retry hook: archive by archive, the rows of its own path listed again, the others by
# fv.fm._mvRetry, from U. rc 1: the user's Esc (what is not listed by then comes back: fv.fm._eretry)
fv.fm._ufRetry() {
    local __fvm_k __fvm_p __fvm_f __fvm_r=0 RESULT=''
    local -n __fvm_li=$1
    local -a fmuf_sub=() __fvm_h=()
    fmuf_p=() fmuf_m=() fmuf_t=()
    tjob.heldRef "$__fvmc_fd"
    __fvm_f=$RESULT
    for __fvm_k in "${!fmuf_it[@]}"; do
        fmuf_sub=() __fvm_h=() __fvmc_un=$__fvmc_s/new/$__fvm_k __fvmc_ut=${fmuf_it[__fvm_k]}
        for __fvm_p in "${__fvm_li[@]}"; do
            if [[ $__fvm_p/ == "$__fvmc_ut"/* ]]; then fmuf_p+=("$__fvm_p") fmuf_m+=("${fmuf_w[k$__fvm_p]}") fmuf_t+=('')
            elif [[ $__fvm_p == "$__fvmc_un"/* ]]; then fmuf_sub+=("$__fvm_p") __fvm_h+=("$__fvm_p" "${fmuf_k[k$__fvm_p]-}" "${fmuf_w[k$__fvm_p]-}"); fi
        done
        if (( ! ${#fmuf_sub[@]} )); then continue; fi
        __fvmc_ug=- __fvmc_us=0 __fvmc_ux=0
        fv.fm.errNew
        fv.fm._mvRetry "$__fvmc_t" "$__fvm_f" '' "${fmuf_po[__fvm_k]-}" "${__fvm_h[@]}" fmuf_sub || __fvm_r=1
        fv.fm._ufTake "$__fvm_k"
        __fvmc_ug=''
        if (( __fvmc_us )); then fmuf_bad[__fvm_k]=1; fi
        if (( __fvmc_ux )); then __fvm_r=1; break; fi
    done
    fv.fm._ufNote
    fv.fm._ufList
    return "$__fvm_r"
}

# fv.fm._ufNote — the engine's notes of all archives (CPN: a time not kept, ...) in one box
fv.fm._ufNote() {
    __FV_FM_CPN=(${fmuf_cpn[@]+"${fmuf_cpn[@]}"})
    fmuf_cpn=()
    fv.fm._cpNotes
}

# fv.fm._ufOwn NAME — REPLY = the folder of its own of an archive NAME: without the longest ending that a plugin has;
# none, or nothing left: NAME.unpacked
fv.fm._ufOwn() {
    [[ ${LC_ALL[@]@a} == *r* ]] || local LC_ALL=C
    local __fvm_g __fvm_x __fvm_n=${1,,} __fvm_l=0 IFS=' '
    for __fvm_g in "${!__FV_FM_PLE[@]}"; do
        for __fvm_x in ${__FV_FM_PLE[$__fvm_g]}; do
            if [[ $__fvm_n == *"$__fvm_x" ]] && (( ${#__fvm_x} > __fvm_l )); then __fvm_l=${#__fvm_x}; fi
        done
    done
    REPLY=${1:0:${#1} - __fvm_l}
    if (( ! __fvm_l )) || [[ -z $REPLY || $REPLY == . || $REPLY == .. ]]; then REPLY=$1.unpacked; fi
}

# fv.fm._ufWhy — in fv.fm._ufGet: REPLY = what `Get` says against the entries fmun_nm, in one text ('' nothing)
fv.fm._ufWhy() {
    local __fvm_i __fvm_n=0 __fvm_t='' __fvm_w
    for __fvm_i in "${!fmun_why[@]}"; do
        __fvm_w=${fmun_why[__fvm_i]#'?'}
        if [[ -z ${fmun_why[__fvm_i]} ]]; then continue; fi
        __fvm_n=$(( __fvm_n + 1 ))
        if (( __fvm_n <= 5 )); then __fvm_t+="${__fvm_t:+; }${fmun_nm[__fvm_i]+${fmun_nm[__fvm_i]}: }${__fvm_w:-no reason given}"; fi
    done
    if (( __fvm_n > 5 )); then __fvm_t+="; and $(( __fvm_n - 5 )) more"; fi
    REPLY=$__fvm_t
}

# ---- a new archive (archives KB3, docs/dev/fm/archives/KB_CARD.md "Alt+F5") ----------------------------
# Alt+F5 and `File`, `Pack...` in a folder's panel (in a plugin's the gate refuses it): the marked entries, else the focused one, by
# the member Pack of an object that no panel shows. The ending of the typed name says which plugin, and to it which format.

# fv.fm._pack — Alt+F5 in the active panel
fv.fm._pack() {
    local __fvm_an __fvm_e __fvm_o __fvm_n __fvm_lb __fvm_x __fvm_sw __fvm_sh __fvmc_to='' __fvmc_as='' RESULT='' REPLY='' IFS=$' \t\n'
    local __kk_return_silent=1
    local -a __fvm_tg=() fmcp_it=() fmpd_n=() fmpk_x=() __fvml_fn=() __fvml_du=()
    fv.fm._act
    if [[ -z $__fvm_an || -n ${__FV_FM_PL[$__fvm_an]-} ]] || tjob.isOpen; then return 0; fi
    fv.fm._targets "$__fvm_an" __fvm_tg all || return 0
    fv.fm._lgNames "$__fvm_an" __fvm_tg
    for __fvm_e in "${__fvm_tg[@]}"; do if fv.fm._lgPath "$__fvm_an" "$__fvm_e"; then fmcp_it+=("$REPLY"); fi; done
    if (( ! ${#fmcp_it[@]} )); then return 0; fi
    if ! fv.fm._pkEnds; then fv.fm._msg 'Cannot pack: %s' "$REPLY"; return 0; fi
    # (the offer: the entry's name, of several that of their folder)
    __fvm_n=${__FV_FM_D[$__fvm_an]} __fvm_x=$__fvm_n
    if [[ -n ${__FV_FM_D[1 - __fvm_an]-} && -z ${__FV_FM_PL[1 - __fvm_an]-} ]]; then __fvm_x=${__FV_FM_D[1 - __fvm_an]}; fi
    __fvm_n=${__fvm_n%"${__fvm_n##*[!/]}"} __fvm_n=${__fvm_n##*/} __fvm_lb="${#fmcp_it[@]} entries"
    if [[ -z $__fvm_n || $__fvm_n == [A-Za-z]: ]]; then __fvm_n=archive; fi
    if (( ${#fmcp_it[@]} == 1 )); then
        __fvm_n=${fmcp_it[0]##*/}
        fv.fm._scr
        fv.fm._nm "$__fvm_n" "$(( (__fvm_sw > 64 ? 64 : __fvm_sw) - 15 ))"
        __fvm_lb=$REPLY
    fi
    fv.fm._join "$__fvm_x" "$__fvm_n${fmpk_x[0]}"
    fv.fm._cpDlg "Pack $__fvm_lb to:" "$REPLY" Pack "Endings: ${fmpk_x[*]}" || return 0
    __fvm_x=$REPLY
    if fv.fm._cpTo "$__fvm_an" "$__fvm_x" 1; then
        REPLY='it is a folder, and the name of a new archive is wanted'
        if [[ -n $__fvmc_as ]]; then
            REPLY="its ending has to say the format: ${fmpk_x[*]}"
            if fv.fm._plOf "$__fvmc_as" 1; then __fvm_n=$REPLY; fv.fm._join "$__fvmc_to" "$__fvmc_as"; fv.fm._pkTo "$__fvm_n" "$REPLY" || return 0; fi
        fi
    fi
    if [[ -n $REPLY ]]; then
        __fvm_lb=$REPLY
        fv.fm._nm "$__fvm_x" 300
        fv.fm._msg 'Cannot pack to %s: %s' "$REPLY" "$__fvm_lb"
        return 0
    fi
    fv.fm._did "$__fvm_an"
    if [[ $__fvmc_to -ef ${__FV_FM_D[1 - __fvm_an]-} ]]; then fv.fm._did "$(( 1 - __fvm_an ))"; fi
    fv.fm._plTaken "$__fvm_an"
    fv.fm._reread 0
    fv.fm._reread 1
}

# fv.fm._pkEnds — the caller's fmpk_x = the endings of the archives that can be made here, the one to offer first. rc 1: none, REPLY = why
fv.fm._pkEnds() {
    local __fvm_g __fvm_o __fvm_w='no plugin does it' __fvm_s __fvm_y
    for __fvm_g in "${!__FV_FM_PLE[@]}"; do
        fv.fm._plLoad "$__fvm_g" quiet || { __fvm_w="its plugin cannot be loaded: $__fvm_g"; continue; }
        fv.fm._plMake "$__fvm_g" || { __fvm_w=$REPLY; continue; }
        __fvm_s=0
        fv.fm._plCall "$__fvm_o" Can pack '' || __fvm_s=$?
        if (( __fvm_s )); then __fvm_w=${RESULT:-the plugin cannot do this}
        else
            fv.fm._nm "$RESULT" 300
            # (a word each; no split by bash, which would expand a `*`)
            __fvm_y=$REPLY
            while [[ -n $__fvm_y ]]; do
                if [[ $__fvm_y != ' '* ]]; then fmpk_x+=("${__fvm_y%% *}") __fvm_y=${__fvm_y#"${__fvm_y%% *}"}; fi
                __fvm_y=${__fvm_y# }
            done
        fi
        fv.fm._plDo "$__fvm_o.delete" || :
    done
    REPLY=$__fvm_w
    (( ${#fmpk_x[@]} ))
}

# fv.fm._pkTo NAME FILE — in fv.fm._pack: FILE made by the plugin NAME. rc 0: REPLY = the reason why not, '' it is; rc 1: a box
# has said why not, or the user has said No or Esc
fv.fm._pkTo() {
    local __fvm_o __fvm_i __fvm_s=0
    local -a __fvm_r=()
    for __fvm_i in "${!__FV_FM_SRP[@]}"; do
        if [[ ${__FV_FM_SRK[__fvm_i]} == f && $2 -ef ${__FV_FM_SRP[__fvm_i]} ]]; then REPLY='a panel has this file open'; return 0; fi
    done
    fv.fm._plSrcs || return 1
    fv.fm._plMake "$1" || return 0
    fv.fm._plCall "$__fvm_o" Can pack "$2" || __fvm_s=$?
    if (( ! __fvm_s )); then
        while :; do
            __fvm_s=0
            fv.fm._plCall "$__fvm_o" Pack "$2" "${__FV_FM_D[__fvm_an]}" fmpd_n ${__fvm_r[@]+"${__fvm_r[@]}"} || __fvm_s=$?
            if (( __fvm_s != 3 )); then break; fi
            __fvm_r=(replace "$REPLY")
            fv.fm._nm "${2##*/}" 48
            fv.fm._ask Pack "$REPLY is there already. Replace it?" || { __fvm_s=4; break; }
        done
    fi
    __fvm_i=$RESULT
    fv.fm._plDo "$__fvm_o.delete" || :
    REPLY=''
    if (( __fvm_s == 1 )); then REPLY=${__fvm_i:-no reason given}; return 0; fi
    # (an Esc, and the member says that it is done all the same)
    (( ! __fvm_s )) || { (( __fvm_s == 2 )) && [ "$__FV_FM_PLR" = 0 ]; }
}

# ---- the test (archives KA4, KA_CARD.md "The test") -------------------------------------------------
# `File`, `Test archive`, no key: in a folder's panel the files of Alt+F9, one after the other by fv.fm._ufOne; in a
# plugin's what it stands on, by the panel's object (the gate has asked `Can test`). One box at the end: whole, or a row
# with the reason for each that is not, or could not be tested. Esc ends it without a box. Nothing is
# written, no mark changes. `Whole` is said only after rc 0 of each `Test`.

# fv.fm._test — `Test archive` in the active panel
fv.fm._test() {
    local __fvm_an __fvm_lb='' __fvm_k __fvm_sw __fvm_sh fmuf_n=0 RESULT='' REPLY=''
    local -a fmuf_it=() fmuf_nm=() fmuf_p=() fmuf_m=() fmuf_t=() fmuf_bad=()
    local -A fmuf_k=() fmuf_w=()
    fv.fm._act
    if [[ -z $__fvm_an ]] || tjob.isOpen; then return 0; fi
    if [[ -n ${__FV_FM_PL[$__fvm_an]-} ]]; then
        __fvm_k=${__FV_FM_PO[$__fvm_an]}
        fv.fm._plCall "$__fvm_k" Source || RESULT=''
        fmuf_it=("${RESULT:-${__FV_FM_PT[$__fvm_an]}}")
        fv.fm._scr
        fv.fm._nm "${fmuf_it[0]##*/}" "$(( (__fvm_sw > 64 ? 64 : __fvm_sw) - 17 ))"
        __fvm_lb=$REPLY
        fv.fm._ufTest 0 "$__fvm_k" || return 0
    else
        fv.fm._ufSel "$__fvm_an" test || return 0
        for __fvm_k in "${!fmuf_it[@]}"; do fv.fm._ufOne "$__fvm_k" test || return 0; done
    fi
    if (( ${#fmuf_p[@]} )); then
        fv.fm._ufList
        fv.fm.errEnd Whole: "${#fmuf_it[@]}"
    elif (( ${#fmuf_it[@]} == 1 )); then fv.fm._msg -i 64 '%s is whole.' "$__fvm_lb"
    else fv.fm._msg -i 64 '%s are whole.' "$__fvm_lb"; fi
}

# fv.fm._ufTest K OBJECT [PLACE] — the archive K tested by its OBJECT, open; with PLACE `Can test` is asked before. A row
# when it is not whole. rc 1: the user's Esc
fv.fm._ufTest() {
    local __fvm_s=0
    if [[ -n ${3-} ]]; then fv.fm._plCall "$2" Can test "$3" || __fvm_s=$?; fi
    if (( ! __fvm_s )); then fv.fm._plCall "$2" Test || __fvm_s=$?; fi
    if (( __fvm_s == 1 )); then fv.fm._ufRow "$1" "${RESULT:-no reason given}"; fi
    (( __fvm_s < 2 ))
}
