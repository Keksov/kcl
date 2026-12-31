#!/usr/bin/env bash
[[ ${__KK_UNITS[@]@a} == A* ]] || source "${BASH_SOURCE%fv.fmarc.sh}../../kbool.sh" || return
kk.unit fv.fmarc || return $__kk_unit_rc

# (its parent class TFmPlugin is kfm's, kcl/fv.fm, which loads this unit at the first
# archive: an archive is no reason to load a file manager)
kk.uses kklass_pascal tarchive || return

# ---------------------------------------------------------------------------
# fv.fmarc — TFmArchive: kfm's plugin `arc`, archives in the panels (plan
# kcl/docs/dev/fm/archives/PLAN.md §4.1; what each member has to do: the comment
# above `class TFmPlugin` in fv.fm.sh). What is in an archive tells kcl/tarchive.
# Nothing is unpacked or changed yet.
#
# A place is `FILE//FOLDER`: FILE the archive's full path, FOLDER the folder in it, ''
# at the top. The last `//` that is not at the very beginning parts the two, for
# no name in a listing holds one. In both `%` and the control bytes are `%XX`, so a
# place is one line. A text without such a `//` is the plain path of a file.
#
# An object O keeps, by $this:
#   __FV_FA_O_$this    file, kind; id: what the file was when it was listed; at: which
#                      of the two L is the listing ('' none yet), no: its number; bad:
#                      why the archive could not be read last time ('' it could); esc: 1, a changed one was
#                      not listed to the end; dir, shown, part: the folder in D, the listing (no) it is
#                      from, and 1 when it has entries that no panel can show; over: 1, there is an H
#   __FV_FA_L0_$this_name ..., __FV_FA_L1_...   the whole listing, as tarchive has it
#   __FV_FA_D_$this_name ...                    the folder that the panel shows
#   __FV_FA_H_$this    of the listing the files and links with something below them, each with
#                      a `/` in front: nothing leads there
# Names in an archive are foreign data: never expanded, never a subscript.
# ---------------------------------------------------------------------------
class TFmArchive : TFmPlugin
    public
        nofields override func Open
        nofields override func Has
        nofields override func Read
        nofields override func Enter
        nofields override func Up
        nofields override func Title
        nofields override func Source
        nofields override func Can
        nofields override func Count
        nofields override proc Close
end

# the form of stat, found at the first archive: gnu (busybox' too), bsd, none
declare -g __FV_FA_STAT=''
# the bytes a place cannot have. (Not [[:cntrl:]]: under a readonly LC_ALL of UTF-8
# U+0085 is one, and its two bytes would not come back)
declare -g __FV_FA_CTL=$'\001\002\003\004\005\006\007\010\011\012\013\014\015\016\017\020\021\022\023\024\025\026\027\030\031\032\033\034\035\036\037\177'
# (19 digits in a row, a pattern)
printf -v __FV_FA_D19 '%19s' ''
declare -g __FV_FA_D19=${__FV_FA_D19// /[0123456789]}
declare -g __FV_FA_WIN=0
if [[ $OSTYPE == cygwin* || $OSTYPE == msys* ]]; then __FV_FA_WIN=1; fi

# ---- helpers ----------------------------------------------------------------
# A member's work is a function `_NAME`; it answers in the member's __fa_r (RESULT)
# and __fa_y (REPLY) and by its rc.

# _do NAME ARG... — function NAME with calm shell options, as tarchive._do. Not the C
# locale: kfm draws the box of a job in the session's own
fv.fmarc._do() {
    if [[ a == A ]]; then
        shopt -u nocasematch
        fv.fmarc._do "$@"
        set -- "$?"
        shopt -s nocasematch
        return "$1"
    fi
    local - IFS=$' \t\n'
    set +aeuCET -f +o posix
    "fv.fmarc.$1" "${@:2}"
}
# _c NAME ARG... — function NAME on bytes; not for one that runs a job
fv.fmarc._c() {
    [[ ${LC_ALL[@]@a} == *r* ]] || local LC_ALL=C
    "fv.fmarc.$1" "${@:2}"
}

# _enc TEXT — REPLY = TEXT with `%` and each control byte as %XX
fv.fmarc._enc() {
    local i c x
    REPLY=${1//'%'/%25}
    [[ $REPLY == *["$__FV_FA_CTL"]* ]] || return 0
    for (( i = 0; i < ${#__FV_FA_CTL}; i++ )); do
        c=${__FV_FA_CTL:i:1}
        if [[ $REPLY != *"$c"* ]]; then continue; fi
        printf -v x '%%%02X' "'$c"
        REPLY=${REPLY//"$c"/"$x"}
    done
}
# _dec TEXT — REPLY = _enc's TEXT back; rc 1: a `%` without two digits, or %00
fv.fmarc._dec() {
    local r=$1 x c
    REPLY=''
    while [[ $r == *'%'* ]]; do
        REPLY+=${r%%'%'*} r=${r#*'%'}
        x=${r:0:2} r=${r:2}
        [[ $x == [0123456789ABCDEF][0123456789ABCDEF] && $x != 00 ]] || return 1
        printf -v c "\\x$x"
        REPLY+=$c
    done
    REPLY+=$r
}
# _place FILE FOLDER — REPLY = the place
fv.fmarc._place() {
    local f
    fv.fmarc._enc "$1"
    f=$REPLY
    fv.fmarc._enc "$2"
    REPLY=$f//$REPLY
}
# _parts PLACE — the caller's __fa_f and __fa_d = its FILE and FOLDER; rc 1: it is none
fv.fmarc._parts() {
    local p=$1 h=''
    if [[ $p == //* ]]; then h=/ p=${p:1}; fi
    __fa_f=$1 __fa_d=''
    if [[ $p == *//* ]]; then
        fv.fmarc._dec "${p##*//}" || return 1
        __fa_d=$REPLY
        fv.fmarc._dec "$h${p%//*}" || return 1
        __fa_f=$REPLY
        if [[ $__fa_f == */ || -n $__fa_d && /$__fa_d/ == @(*//*|*/./*|*/../*) ]]; then return 1; fi
    fi
    if (( __FV_FA_WIN )); then __fa_f=${__fa_f//\\//}; fi
}

# _there FILE — rc 1: REPLY = why it cannot be an archive
fv.fmarc._there() {
    REPLY=''
    if ! [[ -e $1 || -L $1 ]]; then REPLY='the archive is not there'
    elif ! [[ -f $1 ]]; then REPLY='it is no regular file'
    elif ! [[ -r $1 ]]; then REPLY='the archive is not readable'; fi
    [[ -z $REPLY ]]
}
# _ident FILE — REPLY = device, inode, size and times of FILE, links followed; '' not known.
# (The times with their fractions: a tar is padded, a new one of the same second has the same size)
fv.fmarc._ident() {
    local k x
    for k in ${__FV_FA_STAT:-gnu bsd}; do
        case $k in
            gnu) x=$(command stat -L -c '%d %i %s %Y %y %Z %z' -- "$1" 2>/dev/null </dev/null) || x='' ;;
            bsd) x=$(command stat -L -f '%d %i %z %Fm %Fc' -- "$1" 2>/dev/null </dev/null) || x='' ;;
            *) x='' ;;
        esac
        if [[ $x == [-0123456789]*' '[-0123456789]*' '[0123456789]*' '* && $x != *$'\n'* ]]; then
            __FV_FA_STAT=$k REPLY=$x
            return 0
        fi
    done
    if [[ -z $__FV_FA_STAT && -f $1 ]]; then __FV_FA_STAT=none; fi
    REPLY=''
}

# _drop PREFIX — no arrays of a listing with that PREFIX any more
fv.fmarc._drop() {
    local s
    for s in "${__TAR_ARRAYS[@]}"; do unset -v "${1}_$s"; done
}

# _fetch FILE KIND PREFIX — FILE listed into PREFIX_name ... by a job. rc 1: REPLY = why it
# cannot be read; rc 2: REPLY = why it was not tried to the end, or the user's Esc
fv.fmarc._fetch() {
    local __fa_s=2 __fa_t __fa_why='no temporary folder can be made'
    local -a __fa_w=()
    if ! tarchive.listJob "$1" __fa_w; then REPLY=$RESULT; return 1; fi
    if ! "$this.Job" "Reading ${1##*/}"; then REPLY='another job is open'; return 2; fi
    if tjob.stage -p && tjob.sink; then
        __fa_t=$RESULT
        tjob.add -o "$__fa_t" -- "${__fa_w[@]}" || :
        # (the listing says itself whether it is whole: tarchive writes the tool's status
        # into it. After a cancel nothing of it counts, whole or not: the panel stays)
        tjob.run || :
        if tjob.isCancelled; then __fa_why='it was cancelled'
        else
            __fa_s=0
            tarchive.listRead "$__fa_t" "$3" || __fa_s=1
            __fa_why=$RESULT
        fi
    fi
    tjob.end || :
    if (( __fa_s == 1 )) && [[ $__fa_why == 'the tool failed, status '* ]]; then
        "$this.Why"
        __fa_why=$RESULT
        if [[ -z $__fa_why || $__fa_why == 'the tool ended with status '* ]]; then __fa_why="it cannot be read as a $2 archive"; fi
    fi
    REPLY=$__fa_why
    return "$__fa_s"
}

# _hide — H of the listing. (Only what is unsafe can be below a file or a link)
fv.fmarc._hide() {
    local -n __fa_a=__FV_FA_L${__fa_o[at]}_${this}_name __fa_k=__FV_FA_L${__fa_o[at]}_${this}_kind __fa_g=__FV_FA_L${__fa_o[at]}_${this}_flag
    local __fa_i __fa_p __fa_l=''
    local -A __fa_u=()
    unset -v "__FV_FA_H_$this"
    __fa_o[over]=''
    if [[ "${__fa_g[*]}" != *u* ]]; then return 0; fi
    for __fa_i in "${!__fa_g[@]}"; do
        if [[ ${__fa_g[__fa_i]} != *u* || ${__fa_a[__fa_i]} == /* || ${__fa_a[__fa_i]} != */* ]]; then continue; fi
        __fa_p=${__fa_a[__fa_i]%/*}
        if ! [ "$__fa_p" = "$__fa_l" ]; then __fa_l=$__fa_p __fa_u["/$__fa_p"]=1; fi
    done
    if (( ! ${#__fa_u[@]} )); then return 0; fi
    for __fa_i in "${!__fa_k[@]}"; do
        if [ "${__fa_k[__fa_i]}" = d ] || [[ -z ${__fa_u["/${__fa_a[__fa_i]}"]-} ]]; then continue; fi
        if [[ -z ${__fa_o[over]} ]]; then declare -gA "__FV_FA_H_$this=()"; local -n __fa_h=__FV_FA_H_$this; __fa_o[over]=1; fi
        __fa_h["/${__fa_a[__fa_i]}"]=1
    done
}

# _folder DIR — D = what is in the folder DIR of the listing as kfm takes it (fv.fm._plBad
# refuses a whole listing for one entry): without `/` (at the top: an absolute name) and
# `..`, a size or time of more than 18 digits not known. rc 1: no such folder, D as it was
fv.fmarc._folder() {
    local __fa_l=__FV_FA_L${__fa_o[at]}_$this __fa_p=__FV_FA_D_$this __fa_i __fa_j __fa_s
    tarchive.folder "$__fa_l" "$1" "$__fa_p" || return 1
    __fa_o[dir]=$1 __fa_o[shown]=${__fa_o[no]} __fa_o[part]=''
    local -n __fa_n=${__fa_p}_name
    # (looked for in all as one text first: a walk over 100 000 takes its time)
    local IFS=/
    for __fa_s in size mtime; do
        local -n __fa_a=${__fa_p}_$__fa_s
        if [[ ${__fa_a[*]} != *$__FV_FA_D19* ]]; then continue; fi
        for __fa_i in "${!__fa_a[@]}"; do if (( ${#__fa_a[__fa_i]} > 18 )); then __fa_a[__fa_i]=''; fi; done
    done
    if [[ -n ${__fa_o[over]} ]]; then
        local -n __fa_h=__FV_FA_H_$this
        __fa_j=/${1:+$1/}
        for __fa_i in "${__fa_n[@]}"; do if [[ -n ${__fa_h["$__fa_j$__fa_i"]-} ]]; then __fa_o[part]=1; break; fi; done
    fi
    __fa_j="/${__fa_n[*]}/"
    if [[ $__fa_j != *//* && $__fa_j != */../* ]] || (( ! ${#__fa_n[@]} )); then return 0; fi
    __fa_o[part]=1
    for (( __fa_i = ${#__fa_n[@]} - 1; __fa_i >= 0; __fa_i-- )); do
        if [[ ${__fa_n[__fa_i]} != / && ${__fa_n[__fa_i]} != .. ]]; then continue; fi
        for __fa_s in "${__TAR_ARRAYS[@]}"; do
            local -n __fa_a=${__fa_p}_$__fa_s
            __fa_a=("${__fa_a[@]:0:__fa_i}" "${__fa_a[@]:__fa_i + 1}")
        done
    done
}

# _above PATH — a file above PATH, as the title writes a folder of an archive: the caller's
# __fa_r = how to write that
fv.fmarc._above() {
    local __fa_f=${1%/*} __fa_d
    while [[ -n $__fa_f && ! -e $__fa_f ]]; do
        if [[ $__fa_f != */* ]]; then return 0; fi
        __fa_f=${__fa_f%/*}
    done
    [[ -f $__fa_f ]] || return 0
    __fa_d=${1:${#__fa_f} + 1}
    fv.fmarc._place "$__fa_f" "${__fa_d%/}"
    __fa_r=$REPLY
    if fv.fmarc._parts "$REPLY"; then __fa_r="write it as $__fa_r"; else __fa_r='the archive is not there'; fi
}

# ---- the members' work --------------------------------------------------------
fv.fmarc._open() {
    local __fa_f __fa_d __fa_k
    __fa_r='this is no place in an archive'
    # (`/x//a.zip`, `/x///a.zip`: no archive is in front of the `//`)
    if ! fv.fmarc._parts "$1" || [[ -d $__fa_f ]]; then
        if [[ $1 == *//* && /$1/ != */@(.|..)/* && -f $1 ]]; then
            __fa_f=$1 __fa_d=''
            if (( __FV_FA_WIN )); then __fa_f=${__fa_f//\\//}; fi
        elif ! [[ -d $__fa_f ]]; then return 1; fi
    fi
    __fa_r='the full path of an archive is wanted'
    [[ $__fa_f == /* ]] || { (( __FV_FA_WIN )) && [[ $__fa_f == [A-Za-z]:/* ]]; } || return 1
    # (one spelling of a file, or a place would be in the history twice)
    __fa_k=''
    if [[ $__fa_f == //[!/]* ]]; then __fa_k=/ __fa_f=${__fa_f:1}; fi
    while [[ $__fa_f == *//* ]]; do __fa_f=${__fa_f//\/\///}; done
    __fa_f=$__fa_k$__fa_f
    if ! fv.fmarc._there "$__fa_f"; then
        __fa_r=$REPLY
        fv.fmarc._above "$__fa_f${__fa_d:+/$__fa_d}"
        return 1
    fi
    tarchive.kindOf "$__fa_f" || { __fa_r=$REPLY; return 1; }
    __fa_k=$RESULT
    tarchive.can "$__fa_k" list || { __fa_r=$RESULT; return 1; }
    fv.fmarc._place "$__fa_f" "$__fa_d"
    __fa_r=$REPLY __fa_y=${__fa_f%/*}
    # (a root with its slash: `C:` would be no full path)
    if [[ -z $__fa_y || $__fa_y == [A-Za-z]: ]]; then __fa_y+=/; fi
    # (last: a failed Open gets no Close)
    declare -gA "__FV_FA_O_$this=()"
    local -n __fa_o=__FV_FA_O_$this
    __fa_o[file]=$__fa_f __fa_o[kind]=$__fa_k __fa_o[id]='' __fa_o[at]='' __fa_o[no]=0 __fa_o[bad]='' __fa_o[esc]=''
    __fa_o[dir]='' __fa_o[shown]='' __fa_o[part]='' __fa_o[over]=''
}

# (the full form only: any other spelling goes through Open, or one folder would have
# several places in the history)
fv.fmarc._has() {
    local __fa_f __fa_d
    local -n __fa_o=__FV_FA_O_$this
    fv.fmarc._parts "$1" && [ "$__fa_f" = "${__fa_o[file]}" ] || return 1
    fv.fmarc._place "$__fa_f" "$__fa_d"
    [ "$REPLY" = "$1" ]
}

fv.fmarc._read() {
    local __fa_f __fa_d __fa_id __fa_k __fa_new __fa_s=0
    local -n __fa_o=__FV_FA_O_$this
    __fa_r='this is no place in the archive'
    fv.fmarc._c _parts "$1" && [ "$__fa_f" = "${__fa_o[file]}" ] || return 1
    if ! fv.fmarc._there "$__fa_f"; then __fa_r=$REPLY __fa_o[bad]=$REPLY; return 1; fi
    # (before the listing: what changes the file meanwhile is seen by the next Read)
    fv.fmarc._ident "$__fa_f"
    __fa_id=$REPLY
    if [[ ${3-} == fresh || -z ${__fa_o[at]} || -z $__fa_id ]] || ! [ "$__fa_id" = "${__fa_o[id]}" ]; then
        __fa_k=${__fa_o[kind]} __fa_new=$(( ! ${__fa_o[at]:-1} ))
        if [[ -n ${__fa_o[at]} ]]; then
            tarchive.kindOf "$__fa_f" || { __fa_r=$REPLY __fa_o[bad]=$REPLY; return 1; }
            __fa_k=$RESULT
        fi
        fv.fmarc._fetch "$__fa_f" "$__fa_k" "__FV_FA_L${__fa_new}_$this" || __fa_s=$?
        if (( __fa_s )); then
            __fa_r=$REPLY
            if (( __fa_s == 1 )); then __fa_o[bad]=$REPLY
            elif [[ -z $__fa_id ]] || ! [ "$__fa_id" = "${__fa_o[id]}" ]; then __fa_o[esc]=1; fi
            return 1
        fi
        if [[ -n ${__fa_o[at]} ]]; then fv.fmarc._drop "__FV_FA_L${__fa_o[at]}_$this"; fi
        __fa_o[at]=$__fa_new __fa_o[id]=$__fa_id __fa_o[kind]=$__fa_k __fa_o[no]=$(( __fa_o[no] + 1 ))
        fv.fmarc._c _hide
    fi
    __fa_o[bad]='' __fa_o[esc]=''
    fv.fmarc._folder "$__fa_d" || { __fa_r='this folder is not in the archive'; return 1; }
    __fa_r=''
    for __fa_s in name kind size mtime mode ld; do
        local -n __fa_a=__FV_FA_D_${this}_$__fa_s __fa_b=${2}_$__fa_s
        __fa_b=("${__fa_a[@]}")
    done
}

fv.fmarc._enter() {
    local __fa_f __fa_d __fa_i
    local -n __fa_o=__FV_FA_O_$this
    fv.fmarc._parts "$1" || return 1
    if ! [ "${__fa_o[shown]}" = "${__fa_o[no]}" ]; then __fa_r='the archive has changed: Ctrl+R'; return 1; fi
    # (kfm did not take over the last Read: D is another folder's)
    if ! [ "$__fa_d" = "${__fa_o[dir]}" ]; then fv.fmarc._folder "$__fa_d" || return 1; fi
    local -n __fa_n=__FV_FA_D_${this}_name __fa_k=__FV_FA_D_${this}_kind __fa_l=__FV_FA_D_${this}_ld __fa_t=__FV_FA_D_${this}_link
    for __fa_i in "${!__fa_n[@]}"; do
        if ! [ "${__fa_n[__fa_i]}" = "$2" ]; then continue; fi
        if [ "${__fa_k[__fa_i]}" = d ]; then
            fv.fmarc._place "$__fa_f" "${__fa_d:+$__fa_d/}$2"
            __fa_r=$REPLY
            return 0
        fi
        if [ "${__fa_k[__fa_i]}" = f ] && fv.fm._plOf "$2" 1 && [ "$REPLY" = arc ]; then __fa_r='an archive in an archive cannot be opened yet'; fi
        # (not followed: `..` would lead elsewhere than the user came from)
        if [ "${__fa_l[__fa_i]}" = 1 ]; then __fa_r="it is a link to ${__fa_t[__fa_i]//["$__FV_FA_CTL"]/?}"; fi
        return 1
    done
    return 1
}

fv.fmarc._up() {
    local __fa_f __fa_d
    local -n __fa_o=__FV_FA_O_$this
    __fa_f=${__fa_o[file]} __fa_y=${__fa_o[file]##*/}
    if ! fv.fmarc._there "$__fa_f"; then __fa_r=$REPLY; return 1; fi
    if [[ -n ${__fa_o[bad]} ]]; then __fa_r=${__fa_o[bad]}; return 1; fi
    # (it has changed, and the user would not wait for it: above is the same to be listed)
    if [[ -n ${__fa_o[esc]} ]]; then return 1; fi
    fv.fmarc._parts "$1" && [[ -n $__fa_d ]] || return 1
    # (by the listing, not by the text: the folder above may be gone too)
    while :; do
        __fa_y=${__fa_d##*/}
        if [[ $__fa_d != */* ]]; then __fa_d=''; break; fi
        __fa_d=${__fa_d%/*}
        if tarchive.folder "__FV_FA_L${__fa_o[at]}_$this" "$__fa_d" __FV_FA_T; then break; fi
    done
    fv.fmarc._drop __FV_FA_T
    fv.fmarc._place "$__fa_f" "$__fa_d"
    __fa_r=$REPLY
}

fv.fmarc._title() {
    local __fa_f __fa_d
    local -n __fa_o=__FV_FA_O_$this
    fv.fmarc._parts "$1" || { __fa_r='this is no place in the archive'; return 1; }
    __fa_r=$__fa_f${__fa_d:+/$__fa_d}
    # (at the end: a narrow panel cuts the title at its beginning)
    if [[ -n ${__fa_o[part]} ]] && [ "$__fa_d" = "${__fa_o[dir]}" ]; then __fa_r+=' (part)'; fi
}

fv.fmarc._source() {
    local -n __fa_o=__FV_FA_O_$this
    __fa_r=${__fa_o[file]}
}

# _at DIR — REPLY = the first index of the listing (the caller's __fa_a) whose entry is in the
# folder DIR or in a later one. (Its order: the folder of an entry, then its name; `[`: bytes in every locale)
fv.fmarc._at() {
    local a=0 b=${#__fa_a[@]} x
    while (( a < b )); do
        REPLY=$(( (a + b) / 2 ))
        x=${__fa_a[REPLY]}
        case $x in
            /|"${x##*/}") x='' ;;
            *) x=${x%/*}; x=${x:-/} ;;
        esac
        if [ "$x" \< "$1" ]; then a=$(( REPLY + 1 )); else b=$REPLY; fi
    done
    REPLY=$a
}
# _add FROM TO — the entries FROM to TO - 1 of the listing to the caller's sums, all at once
# when none of them is unsafe
fv.fmarc._add() {
    local __fa_m=$(( $2 - $1 )) __fa_x __fa_f __fa_d __fa_s IFS=''
    local -a __fa_y
    # (a part of an array is found by a walk from its beginning: few entries far behind go one by one)
    if (( __fa_m * 9 < $1 )); then fv.fmarc._each "$1" "$2"; return; fi
    if (( __fa_m <= 0 )); then return 0; fi
    __fa_x="${__fa_g[*]:$1:__fa_m}"
    if [[ $__fa_x != *u* ]]; then
        # (words and joined again: `//` takes seconds for 100 000)
        __fa_x="${__fa_k[*]:$1:__fa_m}"
        IFS=f; __fa_y=($__fa_x); IFS=''; __fa_f="${__fa_y[*]}"
        IFS=d; __fa_y=($__fa_f); IFS=''; __fa_d="${__fa_y[*]}"
        IFS=' '; __fa_y=(${__fa_z[*]:$1:__fa_m})   # (without those that are not known, and folders)
        IFS=+
        __fa_x="0+${__fa_y[*]:-0}"
        # (no octal, no sum that goes over)
        if [[ $__fa_x != *[!0123456789+]* && $__fa_x != *+0[0123456789]* && $__fa_x != *${__FV_FA_D19:0:156}* ]] && (( (__fa_s = __fa_sum + $__fa_x) <= 999999999999999999 )); then
            __fa_sum=$__fa_s
            __fa_nf=$(( __fa_nf + __fa_m - ${#__fa_f} )) __fa_nd=$(( __fa_nd + ${#__fa_f} - ${#__fa_d} )) __fa_no=$(( __fa_no + ${#__fa_d} ))
            if (( ${#__fa_y[@]} != __fa_m - ${#__fa_f} )); then __fa_part=1; fi
            return 0
        fi
    fi
    fv.fmarc._each "$1" "$2"
}
# _each FROM TO [CUT] — the same one by one; what no panel shows is left out. With CUT only
# what is below a folder of __fa_w, its name beginning at the byte CUT
fv.fmarc._each() {
    local __fa_i __fa_n __fa_x __fa_p='' __fa_q=''
    for (( __fa_i = $1; __fa_i < $2; __fa_i++ )); do
        __fa_n=${__fa_a[__fa_i]}
        if [[ -n ${3-} ]]; then
            __fa_x=${__fa_n:$3}
            if [[ -z ${__fa_w["n${__fa_x%%/*}"]-} ]]; then continue; fi
        fi
        if [[ ${__fa_g[__fa_i]} == *u* ]]; then
            if [[ $__fa_n == /* || /$__fa_n/ == */../* ]]; then __fa_part=1; continue; fi
            if [[ -n ${__fa_o[over]} && $__fa_n == */* ]]; then
                __fa_x=${__fa_n%/*}
                if ! [ "$__fa_x" = "$__fa_p" ]; then
                    __fa_p=$__fa_x __fa_q=''
                    while [[ -n $__fa_x ]]; do
                        if [[ -n ${__fa_b["/$__fa_x"]-} ]]; then __fa_q=1; break; fi
                        if [[ $__fa_x != */* ]]; then break; fi
                        __fa_x=${__fa_x%/*}
                    done
                fi
                if [[ -n $__fa_q ]]; then __fa_part=1; continue; fi
            fi
        fi
        # (_one, without a call per file)
        __fa_x=${__fa_z[__fa_i]}
        if [[ ${__fa_k[__fa_i]} == f && $__fa_x == [123456789]* && $__fa_x != *[!0123456789]* && ${#__fa_x} -le 18 ]] && (( __fa_sum + __fa_x <= 999999999999999999 )); then
            __fa_sum=$(( __fa_sum + __fa_x )) __fa_nf=$(( __fa_nf + 1 ))
        else fv.fmarc._one "${__fa_k[__fa_i]}" "$__fa_x"; fi
    done
}
# _one KIND SIZE — one entry
fv.fmarc._one() {
    local __fa_s=$2
    case $1 in
        f) __fa_nf=$(( __fa_nf + 1 ))
            if [[ -z $__fa_s || $__fa_s == *[!0123456789]* || ${#__fa_s} -gt 18 ]] || (( (__fa_s = __fa_sum + 10#$__fa_s) > 999999999999999999 )); then __fa_part=1
            else __fa_sum=$__fa_s; fi ;;
        d) __fa_nd=$(( __fa_nd + 1 )) ;;
        *) __fa_no=$(( __fa_no + 1 )) ;;
    esac
}
# _below DIR — all below the folder DIR: what is in it, and in the folders below it, which
# are not always next to it in the listing
fv.fmarc._below() {
    local __fa_i
    fv.fmarc._at "$1"; __fa_i=$REPLY
    fv.fmarc._at "$1"$'\001'; fv.fmarc._add "$__fa_i" "$REPLY"
    fv.fmarc._at "$1/"; __fa_i=$REPLY
    fv.fmarc._at "${1}0"; fv.fmarc._add "$__fa_i" "$REPLY"
}
# _find NAME — REPLY = the index of NAME in the folder shown (the caller's __fa_c); rc 1: none
fv.fmarc._find() {
    local a=0 b=${#__fa_c[@]}
    while (( a < b )); do
        REPLY=$(( (a + b) / 2 ))
        if [ "${__fa_c[REPLY]}" \< "$1" ]; then a=$(( REPLY + 1 )); else b=$REPLY; fi
    done
    REPLY=$a
    [[ -n $1 ]] && [ "${__fa_c[a]-}" = "$1" ]
}

# (FILES FOLDERS OTHERS BYTES PARTIAL of NAMES, entries of the folder shown, and of all below them.
# What it costs goes with what is counted: only for many folders at once the listing is walked)
fv.fmarc._count() {
    local __fa_f __fa_d __fa_i __fa_n __fa_x __fa_nf=0 __fa_nd=0 __fa_no=0 __fa_sum=0 __fa_part=0
    local -A __fa_w=()
    local -a __fa_l=()
    local -n __fa_o=__FV_FA_O_$this __fa_want=$2
    __fa_r='this is no place in the archive'
    fv.fmarc._parts "$1" && [ "$__fa_f" = "${__fa_o[file]}" ] || return 1
    # (the rows on the screen are of an older listing when a Read has not found their folder)
    __fa_r='the archive has changed: Ctrl+R'
    if ! [ "${__fa_o[shown]}" = "${__fa_o[no]}" ] || ! [ "$__fa_d" = "${__fa_o[dir]}" ]; then return 1; fi
    __fa_x=__FV_FA_L${__fa_o[at]}_$this
    local -n __fa_a=${__fa_x}_name __fa_k=${__fa_x}_kind __fa_z=${__fa_x}_size __fa_g=${__fa_x}_flag
    if [[ -n ${__fa_o[over]} ]]; then local -n __fa_b=__FV_FA_H_$this; fi
    if (( ! ${#__fa_want[@]} )); then
        if [[ -n $__fa_d ]]; then fv.fmarc._below "$__fa_d"; else fv.fmarc._add 0 "${#__fa_a[@]}"; fi
    else
        local -n __fa_c=__FV_FA_D_${this}_name __fa_t=__FV_FA_D_${this}_kind __fa_v=__FV_FA_D_${this}_size
        __fa_x=${__fa_d:+$__fa_d/} __fa_i=-1
        for __fa_n in "${__fa_want[@]}"; do
            if [[ -n ${__fa_w["n$__fa_n"]-} ]]; then continue; fi   # (`n`: a name can be `@`)
            # (kfm asks in its own order, as a rule that of the names)
            __fa_i=$(( __fa_i + 1 ))
            if [[ -n $__fa_n ]] && [ "${__fa_c[__fa_i]-}" = "$__fa_n" ]; then REPLY=$__fa_i
            else fv.fmarc._find "$__fa_n" || return 1; fi
            __fa_i=$REPLY __fa_w["n$__fa_n"]=1
            fv.fmarc._one "${__fa_t[REPLY]}" "${__fa_v[REPLY]}"
            if [ "${__fa_t[REPLY]}" = d ]; then __fa_l+=("$__fa_x$__fa_n")
            elif [[ -n ${__fa_o[over]} && -n ${__fa_b["/$__fa_x$__fa_n"]-} ]]; then __fa_part=1; fi
        done
        if (( ${#__fa_l[@]} > 4 )); then
            fv.fmarc._at "${__fa_x:-$'\001'}"; __fa_i=$REPLY
            if [[ -n $__fa_d ]]; then fv.fmarc._at "${__fa_d}0"; else REPLY=${#__fa_a[@]}; fi
            __fa_f=0
            for __fa_n in "${__fa_t[@]}"; do if [ "$__fa_n" = d ]; then __fa_f=$(( __fa_f + 1 )); fi; done
            # (all folders of the place, nothing left out in it: no name has to be looked at)
            if [[ -z ${__fa_o[over]}${__fa_o[part]} ]] && (( ${#__fa_l[@]} == __fa_f )); then fv.fmarc._add "$__fa_i" "$REPLY"; __fa_l=()
            elif (( ${#__fa_l[@]} * ${#__fa_a[@]} > (REPLY - __fa_i) * 50 )); then fv.fmarc._each "$__fa_i" "$REPLY" "${#__fa_x}"; __fa_l=(); fi
        fi
        for __fa_n in "${__fa_l[@]}"; do fv.fmarc._below "$__fa_n"; done
    fi
    __fa_r="$__fa_nf $__fa_nd $__fa_no $__fa_sum $__fa_part"
}

fv.fmarc._close() {
    fv.fmarc._drop "__FV_FA_L0_$this"
    fv.fmarc._drop "__FV_FA_L1_$this"
    fv.fmarc._drop "__FV_FA_D_$this"
    unset -v "__FV_FA_H_$this" "__FV_FA_O_$this"
}

# ---- the members ------------------------------------------------------------
# _answer NAME ARG... — the work of a member, its answer given as kfm wants it
fv.fmarc._answer() {
    local __fa_r='' __fa_y='' __fa_rc=0
    fv.fmarc._do "$@" || __fa_rc=$?
    REPLY=$__fa_y
    kk._return "$__fa_r"
    return "$__fa_rc"
}
TFmArchive.Open() { fv.fmarc._answer _c _open "${1-}"; }
TFmArchive.Has() { fv.fmarc._answer _c _has "${1-}"; }
TFmArchive.Read() { fv.fmarc._answer _read "$@"; }
TFmArchive.Enter() { fv.fmarc._answer _c _enter "$@"; }
TFmArchive.Up() { fv.fmarc._answer _c _up "${1-}"; }
TFmArchive.Title() { fv.fmarc._answer _c _title "${1-}"; }
TFmArchive.Source() { fv.fmarc._answer _source; }
TFmArchive.Can() {
    if [ "${1-}" = count ]; then kk._return ''; return 0; fi
    kk._return 'archives can only be looked at so far'
    return 1
}
TFmArchive.Count() { fv.fmarc._answer _c _count "$@"; }
TFmArchive.Close() { fv.fmarc._do _close; }
build TFmArchive
