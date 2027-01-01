#!/usr/bin/env bash
[[ ${__KK_UNITS[@]@a} == A* ]] || source "${BASH_SOURCE%fv.fmarc.sh}../../kbool.sh" || return
kk.unit fv.fmarc || return $__kk_unit_rc

# (its parent class TFmPlugin is kfm's, kcl/fv.fm, which loads this unit at the first
# archive: an archive is no reason to load a file manager)
kk.uses kklass_pascal tarchive ttreecmp || return

# ---------------------------------------------------------------------------
# fv.fmarc — TFmArchive: kfm's plugin `arc`, archives in the panels (plan
# kcl/docs/dev/fm/archives/PLAN.md §4.1; what each member has to do: the comment
# above `class TFmPlugin` in fv.fm.sh). What is in an archive tells kcl/tarchive.
# What is changed in one is written into a new file, which takes the old one's place when it is right.
#
# A place is `FILE//FOLDER`: FILE the archive's full path, FOLDER the folder in it, ''
# at the top. The last `//` that is not at the very beginning parts the two, for
# no name in a listing holds one. In both `%` and the control bytes are `%XX`, so a
# place is one line. A text without such a `//` is the plain path of a file.
#
# An object O keeps, by $this:
#   __FV_FA_O_$this    file, kind, how (tarchive.kindOf: by its name or its content); id: what the file was when it was listed; at: which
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
        nofields override func Get
        nofields override func Test
        nofields override func Remove
        nofields override func MakeDir
        nofields override func Rename
        nofields override func Put
        nofields override func Pack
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
declare -g __FV_FA_DOC='it is a document or a program, not only an archive'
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
    local __fa_f __fa_d __fa_k __fa_h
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
    __fa_k=$RESULT __fa_h=$REPLY
    tarchive.can "$__fa_k" list || { __fa_r=$RESULT; return 1; }
    fv.fmarc._place "$__fa_f" "$__fa_d"
    __fa_r=$REPLY __fa_y=${__fa_f%/*}
    # (a root with its slash: `C:` would be no full path)
    if [[ -z $__fa_y || $__fa_y == [A-Za-z]: ]]; then __fa_y+=/; fi
    # (last: a failed Open gets no Close)
    declare -gA "__FV_FA_O_$this=()"
    local -n __fa_o=__FV_FA_O_$this
    __fa_o[file]=$__fa_f __fa_o[kind]=$__fa_k __fa_o[id]='' __fa_o[at]='' __fa_o[no]=0 __fa_o[bad]='' __fa_o[esc]=''
    __fa_o[how]=$__fa_h __fa_o[dir]='' __fa_o[shown]='' __fa_o[part]='' __fa_o[over]=''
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
            __fa_k=$RESULT __fa_o[how]=$REPLY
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

# (with a third word: F3 on a link, and any link has its reason)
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
        if [ "${__fa_l[__fa_i]}" = 1 ] || [[ -n ${3-} && ${__fa_k[__fa_i]} == l && -n ${__fa_t[__fa_i]} ]]; then __fa_r="it is a link to ${__fa_t[__fa_i]//["$__FV_FA_CTL"]/?}"; fi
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

# (is there a program for it. For a change the file must be an archive by its name too, and whole in itself)
fv.fmarc._can() {
    local __fa_a __fa_f
    local -n __fa_o=__FV_FA_O_$this
    case $1 in
        count) return 0 ;;
        view|copyout) __fa_a=extract ;;
        test) __fa_a=test ;;
        delete) __fa_a=delete ;;
        mkdir|copyin|movein) __fa_a=add ;;
        moveout) tarchive.can "${__fa_o[kind]}" extract || { __fa_r=$RESULT; return 1; }
            __fa_a=delete ;;
        rename) __fa_a=rename
            if [[ ${__fa_o[kind]} == tar* ]]; then __fa_r='a tar cannot have an entry renamed: copy it out and in again'; return 1; fi ;;
        pack) fv.fmarc._news "${2-}"; return ;;
        *) __fa_r='this cannot be done in an archive yet'; return 1 ;;
    esac
    tarchive.can "${__fa_o[kind]}" "$__fa_a" || { __fa_r=$RESULT; return 1; }
    if [[ $__fa_a == extract || $__fa_a == test ]]; then return 0; fi
    __fa_f=${__fa_o[file]}
    if [[ $__fa_f == *.[0123456789][0123456789][0123456789] || $__fa_f == *.[zZ][0123456789][0123456789] ]] || [[ ${__fa_o[kind]} == zip && ( -e ${__fa_f%.*}.z01 || -e ${__fa_f%.*}.Z01 ) ]]; then
        __fa_r='it is one part of several'
        return 1
    fi
    if ! [ "${__fa_o[how]}" = name ]; then __fa_r=$__FV_FA_DOC; return 1; fi
}

# _here PLACE — rc 0: PLACE is the folder that the panel shows, and its rows are of the listing that is kept (of an
# older one they are when a Read has not found their folder); the caller's __fa_f, __fa_d. rc 1: __fa_r = the reason
fv.fmarc._here() {
    __fa_r='this is no place in the archive'
    fv.fmarc._parts "$1" && [ "$__fa_f" = "${__fa_o[file]}" ] || return 1
    __fa_r='the archive has changed: Ctrl+R'
    [ "${__fa_o[shown]}" = "${__fa_o[no]}" ] && [ "$__fa_d" = "${__fa_o[dir]}" ]
}

# (FILES FOLDERS OTHERS BYTES PARTIAL of NAMES, entries of the folder shown, and of all below them.
# What it costs goes with what is counted: only for many folders at once the listing is walked)
fv.fmarc._count() {
    local __fa_f __fa_d __fa_i __fa_n __fa_x __fa_nf=0 __fa_nd=0 __fa_no=0 __fa_sum=0 __fa_part=0
    local -A __fa_w=()
    local -a __fa_l=()
    local -n __fa_o=__FV_FA_O_$this __fa_want=$2
    fv.fmarc._here "$1" || return 1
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

# ---- out of the archive ------------------------------------------------------
# _same — rc 0: the file is the one that was listed. (Not known: it is not)
fv.fmarc._same() {
    fv.fmarc._ident "${__fa_o[file]}"
    [[ -n $REPLY ]] && [ "$REPLY" = "${__fa_o[id]}" ]
}
# _index NAME — REPLY = the index of NAME, a whole name of the listing (the caller's __fa_a); rc 1: none
fv.fmarc._index() {
    local a b d=''
    if [[ $1 == */* ]]; then d=${1%/*}; fi
    fv.fmarc._at "$d"; a=$REPLY
    fv.fmarc._at "$d"$'\001'; b=$REPLY
    while (( a < b )); do
        REPLY=$(( (a + b) / 2 ))
        if [ "${__fa_a[REPLY]}" \< "$1" ]; then a=$(( REPLY + 1 )); else b=$REPLY; fi
    done
    REPLY=$a
    [ "${__fa_a[a]-}" = "$1" ]
}
# _first I — REPLY = the entry that the hard link I is another name of; I when it is none
fv.fmarc._first() {
    local i=$1 k
    for (( k = 0; k < 17; k++ )); do
        if [[ ${__fa_g[i]} != *h* ]] || ! fv.fmarc._index "${__fa_t[i]}"; then break; fi
        i=$REPLY
    done
    REPLY=$i
}
# _without CUT LETTER I ... — REPLY = `without N entries: NAME (WHY), ...`, five of them; the names from the character CUT on
fv.fmarc._without() {
    local c=$1 n=$(( $# / 2 )) t
    shift
    t="without $n entries: "
    if (( n == 1 )); then t='without 1 entry: '; fi
    for (( n = 0; $# && n < 5; n++ )); do
        fv.fmarc._letter "$1"
        t+="${__fa_a[$2]:c} ($REPLY), "
        shift 2
    done
    if (( $# )); then t+=...; else t=${t%, }; fi
    REPLY=${t//["$__FV_FA_CTL"]/?}
}
# _letter X — REPLY = why `pick` has left an entry out
fv.fmarc._letter() {
    case $1 in
        u) REPLY='an unsafe name' ;;
        e) REPLY='encrypted' ;;
        n) REPLY='a name that the tool cannot be asked for' ;;
        o) REPLY='a device, a pipe or a socket' ;;
        h) REPLY='a hard link whose file is not here' ;;
        l) REPLY='a link: where it leads cannot be compared' ;;
        t) REPLY='there is more than one of this name' ;;
        b) REPLY='what is below it cannot be unpacked' ;;
        *) REPLY='left out' ;;
    esac
}
# _said B — REPLY = what the tool of the batch B has said about its failure, one line
fv.fmarc._said() {
    local i
    REPLY=''
    for i in "${!TJOB_LINES[@]}"; do
        if [ "${TJOB_LINES_BATCH[i]}" = "$1" ] && [[ ${TJOB_LINES[i]} == *[![:space:]]* ]]; then REPLY=${TJOB_LINES[i]}; break; fi
    done
    if [[ -z $REPLY ]]; then REPLY="the tool ended with status ${TJOB_STATUS[$1]:-that is not known}"; fi
    REPLY=${REPLY//["$__FV_FA_CTL"]/?}
    REPLY=${REPLY:0:500}
}
# _full — rc 0: a tool has said that the disk is full
fv.fmarc._full() {
    local l
    for l in "${TJOB_LINES[@]}"; do
        case ${l,,} in *'no space left on device'*|*'not enough space on the disk'*|*'disk full'*|*'quota exceeded'*) return 0 ;; esac
    done
    return 1
}
# _alone — __fa_al[K] = 1 for each selected entry K that shares its file with another one: two names that are one here
# (letters, short names). The comparison would look at each pair of one size, and no further than at the first 20000.
# rc 1: the folder cannot be listed
fv.fmarc._alone() {
    local d=${__fa_c[0]%/*} f k j o=''
    local -a l
    local -A h=()
    if [[ -n ${GLOBIGNORE-} ]] || ! [[ -d $d && -r $d && -x $d ]]; then return 1; fi
    for f in dotglob nullglob failglob; do if shopt -q "$f"; then o+=" $f"; fi; done
    shopt -s dotglob nullglob
    shopt -u failglob
    set +f
    l=("$d"/*)
    set -f
    shopt -u dotglob nullglob
    if [[ -n $o ]]; then shopt -s $o; fi
    for f in "${l[@]}"; do h["x${f##*/}"]=1; done
    for k in "${!__fa_c[@]}"; do
        f=${__fa_c[k]}
        if [[ -n ${h["x${f##*/}"]-}${__fa_m_x[k]-} ]] || ! [[ -e $f || -L $f ]]; then continue; fi
        # (its name is not in the list, and yet it is there: whose is it?)
        for j in "${!__fa_c[@]}"; do
            if (( j != k )) && [[ $f -ef ${__fa_c[j]} || ${f,,} == "${__fa_c[j],,}" ]]; then __fa_al[k]=1 __fa_al[j]=1; fi
        done
    done
}
# _differs K FOLDER — REPLY = what the comparison has against the item K, '' nothing. Two names of one file, as
# the listing has them, are no fault
fv.fmarc._differs() {
    local w n t='' i j x=''
    local -a m=()
    for w in ${TTREECMP_VERDICT[$1]-unknown} ${__fa_al[$1]:+alias}; do
        n=${w#*=}
        case $w in
            alias)
                fv.fmarc._first "${__fa_sel[$1]}"; i=$REPLY
                for j in "${!__fa_sel[@]}"; do
                    if (( j == $1 )); then continue; fi
                    fv.fmarc._first "${__fa_sel[j]}"
                    if (( REPLY == i )); then continue 2; fi
                done
                t+='; it came out as one file with another entry' ;;
            error) REPLY='another name here differs only in its letters'; return 0 ;;
            missing=*) t+="; $n missing" ;;
            kind=*) t+="; $n of another kind" ;;
            size=*) t+="; $n of another size" ;;
            copy-*) t+='; it cannot be read here' ;;
            *) t+='; it could not be compared' ;;
        esac
    done
    REPLY=${t#; }
    if [[ -z $t ]]; then return 0; fi
    if [[ -z $2 ]]; then
        case $REPLY in
            '1 missing') REPLY='the tool did not unpack it' ;;
            '1 of another kind') REPLY='the tool made something else of it' ;;
            '1 of another size') REPLY='it has another size than the archive says' ;;
        esac
        return 0
    fi
    for i in "${!TTREECMP_DIFF_ITEM[@]}"; do
        if (( TTREECMP_DIFF_ITEM[i] == $1 )) && ! [ "${TTREECMP_DIFF_KIND[i]}" = x ]; then m+=("${TTREECMP_DIFF_PATH[i]}"); fi
        if (( ${#m[@]} > 5 )); then break; fi
    done
    for n in "${m[@]:0:5}"; do x+=", ${n:-the folder itself}"; done
    if (( ${#m[@]} > 5 )); then x+=', ...'; fi
    REPLY+=${x:+": ${x#, }"}
    REPLY=${REPLY//["$__FV_FA_CTL"]/?}
}
# _wanted PLACE NAMES — the caller's __fa_sel = the entries asked for, their indexes in the listing, __fa_to the
# places of their reasons, __fa_all: all of the folder. rc 1: __fa_r = the reason
fv.fmarc._wanted() {
    local __fa_f __fa_i=-1 __fa_n __fa_x __fa_z __fa_w=0
    local -A __fa_h=()
    local -n __fa_v=$2 __fa_c=__FV_FA_D_${this}_name
    local -a __fa_l=()
    __fa_l=("${__fa_v[@]}")
    fv.fmarc._here "$1" || return 1
    if (( ! ${#__fa_l[@]} )); then __fa_all=1 __fa_l=("${__fa_c[@]}"); fi
    fv.fmarc._at "$__fa_d"; __fa_z=$REPLY
    for __fa_n in "${__fa_l[@]}"; do
        __fa_w=$(( __fa_w + 1 )) __fa_i=$(( __fa_i + 1 ))
        if [[ -n ${__fa_h["n$__fa_n"]-} ]]; then continue; fi
        __fa_h["n$__fa_n"]=1
        if [[ -n $__fa_n ]] && [ "${__fa_c[__fa_i]-}" = "$__fa_n" ]; then REPLY=$__fa_i
        else fv.fmarc._find "$__fa_n" || return 1; fi
        # (the listing has the same order, and some entries that no panel shows)
        __fa_i=$REPLY __fa_x=$(( __fa_z + REPLY )) __fa_n=${__fa_d:+$__fa_d/}$__fa_n
        while (( __fa_x < ${#__fa_a[@]} )) && ! [ "${__fa_a[__fa_x]}" = "$__fa_n" ]; do __fa_x=$(( __fa_x + 1 )); done
        if (( __fa_x >= ${#__fa_a[@]} )); then return 1; fi
        __fa_sel+=("$__fa_x") __fa_to+=("$(( __fa_w - 1 ))")
    done
    __fa_rows=$__fa_w __fa_r=''
}
# _left — what `pick` has left out, told: into the caller's __fa_why; those left out themselves go from __fa_sel and
# __fa_to, and __fa_less[K] = what the item K is without
fv.fmarc._left() {
    local __fa_i __fa_k __fa_n __fa_x __fa_z=${__fa_d:+$__fa_d/}
    local -A __fa_h=() __fa_s=()
    local -a __fa_l=() __fa_u=() __fa_e=() __fa_j=()
    for __fa_i in "${!__fa_p_skip[@]}"; do __fa_e[__fa_p_skip[__fa_i]]=${__fa_p_why[__fa_i]}; done
    for __fa_k in "${!__fa_sel[@]}"; do
        __fa_n=${__fa_a[__fa_sel[__fa_k]]}
        __fa_h["n${__fa_n:${#__fa_z}}"]=$__fa_k
    done
    for __fa_i in "${__fa_p_skip[@]}"; do
        __fa_n=${__fa_a[__fa_i]:${#__fa_z}}
        # (of a folder that is only a part of names, or of which nothing is taken, what is in it is told)
        if [[ $__fa_n != */* || ${__fa_g[__fa_i]} == *v* ]] || [ "${__fa_kind[__fa_i]}${__fa_e[__fa_i]}" = db ]; then continue; fi
        __fa_k=${__fa_h["n${__fa_n%%/*}"]-}
        if [[ -n $__fa_k ]]; then __fa_s[$__fa_k]+=" ${__fa_e[__fa_i]} $__fa_i"; fi
    done
    for __fa_k in "${!__fa_s[@]}"; do
        __fa_l=(${__fa_s[$__fa_k]}) __fa_n=${__fa_a[__fa_sel[__fa_k]]}
        fv.fmarc._without "$(( ${#__fa_n} + 1 ))" "${__fa_l[@]}"
        __fa_less[__fa_k]=$REPLY
    done
    # (what no panel shows, when all is asked for: nothing says else that it was left out)
    if [[ -n $__fa_all && "${__fa_g[*]}" == *u* ]]; then
        for __fa_i in "${!__fa_g[@]}"; do
            if [[ ${__fa_g[__fa_i]} != *u* || -n ${__fa_e[__fa_i]-} || ${__fa_g[__fa_i]} == *v* || ${__fa_a[__fa_i]} != "$__fa_z"* ]]; then continue; fi
            __fa_u+=(u "$__fa_i")
        done
        if (( ${#__fa_u[@]} )); then fv.fmarc._without "${#__fa_z}" "${__fa_u[@]}"; __fa_why[__fa_rows]=$REPLY; fi
    fi
    __fa_l=() __fa_u=()
    for __fa_k in "${!__fa_sel[@]}"; do
        __fa_i=${__fa_sel[__fa_k]}
        if [[ -z ${__fa_e[__fa_i]-} ]]; then
            __fa_j+=("${__fa_less[__fa_k]-}") __fa_l+=("$__fa_i") __fa_u+=("${__fa_to[__fa_k]}")
            continue
        fi
        fv.fmarc._letter "${__fa_e[__fa_i]}"
        if [ "${__fa_kind[__fa_i]}" = d ] && [[ -n ${__fa_less[__fa_k]-} ]]; then REPLY="nothing of it can be unpacked: ${__fa_less[__fa_k]}"; fi
        __fa_why[__fa_to[__fa_k]]=$REPLY
    done
    __fa_sel=("${__fa_l[@]}") __fa_to=("${__fa_u[@]}") __fa_less=("${__fa_j[@]}")
}
# _stays — for a move, after _left: what would go from the archive and is not known to be in what comes out stays there. The entry
# itself: not unpacked; a folder that holds it: into its __fa_less. So a link, when the listing does not know where it leads (7-Zip
# may write another target); an entry that is there more than once, for only the last comes out; what is below a file
fv.fmarc._stays() {
    local i k n t x=${__fa_d:+$__fa_d/} y=''
    local -A h=() s=()
    local -a l=() u=() e=()
    if [[ ${__fa_o[kind]} != tar* && ${__fa_kind[*]} == *l* ]]; then y=l; fi
    if [[ -z $y && ${__fa_g[*]} != *[tu]* ]]; then return 0; fi
    for k in "${!__fa_sel[@]}"; do n=${__fa_a[__fa_sel[k]]}; h["n${n:${#x}}"]=$k; done
    for i in "${!__fa_a[@]}"; do
        if [[ ${__fa_g[i]} == *u* ]]; then t=u
        elif [ "${__fa_kind[i]}" = d ]; then continue
        elif [[ ${__fa_g[i]} == *t* ]]; then t=t
        elif [[ -n $y && ${__fa_kind[i]} == l ]]; then t=l
        else continue; fi
        if [[ ${__fa_a[i]} != "$x"* ]]; then continue; fi
        n=${__fa_a[i]:${#x}}
        k=${h["n${n%%/*}"]-}
        if [[ -n $k ]]; then s[$k]+=" $t $i"; fi
    done
    for k in "${!__fa_sel[@]}"; do
        if [[ -n ${s[$k]-} && -z ${__fa_less[k]-} ]]; then
            fv.fmarc._without "${#x}" ${s[$k]}
            n="it stays in the archive: ${REPLY#*: }"
            if ! [ "${__fa_kind[__fa_sel[k]]}" = d ]; then __fa_why[__fa_to[k]]=$n; continue; fi
            __fa_less[k]=$n
        fi
        l+=("${__fa_sel[k]}") u+=("${__fa_to[k]}") e+=("${__fa_less[k]-}")
    done
    __fa_sel=("${l[@]}") __fa_to=("${u[@]}") __fa_less=("${e[@]}")
}
# _unpack DIR P — a batch that unpacks what `pick` gave as P into the new folder DIR; REPLY = its number. rc 1: __fa_r = why not
fv.fmarc._unpack() {
    local __fa_u
    local -a __fa_c=()
    __fa_r='no temporary folder can be made'
    tjob.tool /dev/null mkdir -- "$1" || return 1
    tarchive.extractJob "${__fa_o[file]}" "$__fa_x" "$2" "$1" "$__fa_lists" __fa_c || { __fa_r=${RESULT:-the tool cannot be asked for it}; return 1; }
    # (its stdout is a line per name, and would be taken for what it says of a failure)
    tjob.sink || return 1
    __fa_u=$RESULT
    __fa_r='the tool cannot be started'
    tjob.add -o "$__fa_u" -- "${__fa_c[@]}" || return 1
    REPLY=$RESULT __fa_r=''
}
# _run — the batches run; rc 2 cancelled, rc 1 it could not be done: __fa_r = why
fv.fmarc._run() {
    local s=0
    tjob.run || s=$?
    if (( ! s )); then return 0; fi
    __fa_r='the job was not run'
    if (( s == 1 )); then return 2; fi
    return 1
}
# _got DIR — the work of Get in its job: what is asked for (__fa_sel, picked as __fa_p) unpacked beside DIR, looked at, and
# only what is whole brought into DIR, and folders with a fault, their reason with a `?` in front. rc as _run's
fv.fmarc._got() {
    local __fa_i __fa_j __fa_k __fa_n __fa_s __fa_y __fa_lists
    local -a __fa_b=() __fa_e=() __fa_c=() __fa_al=() __fa_h=() __fa_l=() __fa_u=() __fa_v=() __fa_one=()
    local -a __fa_q_take __fa_q_skip __fa_q_why __fa_q_help
    local -a __fa_m_r __fa_m_x __fa_m_i __fa_m_p __fa_m_k __fa_m_z __fa_w_r __fa_w_x __fa_w_i __fa_w_p __fa_w_k __fa_w_z
    __fa_r='no temporary folder can be made'
    __fa_s=${1%/*}
    tjob.stage -p "${__fa_s:-/}" || return 1
    __fa_s=$RESULT
    tjob.folder || return 1
    __fa_lists=$RESULT
    fv.fmarc._unpack "$__fa_s/x" __fa_p || return 1
    __fa_j=$REPLY
    fv.fmarc._run || return
    for __fa_k in "${!__fa_sel[@]}"; do __fa_b[__fa_k]=$__fa_j __fa_e[__fa_k]=$__fa_s/x; done
    if ! [ "${TJOB_STATUS[__fa_j]}" = 0 ]; then
        if fv.fmarc._full; then __fa_r='the disk is full'; return 1; fi
        # (the status does not say which entry is bad: each by itself then)
        if (( ${#__fa_sel[@]} > 1 && ${#__fa_sel[@]} <= 64 )); then
            tjob.add -i -- rm -rf -- "$__fa_s/x" || :
            for __fa_k in "${!__fa_sel[@]}"; do
                __fa_one=("${__fa_sel[__fa_k]}")
                tarchive.pick "$__fa_x" "${__fa_o[kind]}" __fa_one __fa_q || { __fa_r='the archive has changed: Ctrl+R'; return 1; }
                fv.fmarc._unpack "$__fa_s/x$__fa_k" __fa_q || return 1
                __fa_b[__fa_k]=$REPLY __fa_e[__fa_k]=$__fa_s/x$__fa_k
            done
            fv.fmarc._run || return
            if fv.fmarc._full; then __fa_r='the disk is full'; return 1; fi
        fi
    fi
    __fa_r='what was unpacked cannot be compared with the list'
    tarchive.manifest "$__fa_x" __fa_p __fa_sel "${__fa_o[file]}" __fa_m || return 1
    for __fa_k in "${!__fa_sel[@]}"; do __fa_c+=("${__fa_e[__fa_k]}/${__fa_a[__fa_sel[__fa_k]]}"); done
    __fa_y=0
    __fa_j='-a -1'
    # (each unpacked by itself is in a folder of its own)
    if [[ ${__fa_e[0]} == "$__fa_s/x" ]] && ! fv.fmarc._alone; then __fa_j=''; fi
    ttreecmp.read __fa_c __fa_w && ttreecmp.compare $__fa_j __fa_m __fa_w - || __fa_y=$?
    if tjob.isCancelled; then return 2; fi
    if (( __fa_y )) || (( ${#TTREECMP_VERDICT[@]} != ${#__fa_sel[@]} )); then return 1; fi
    # (once more: it may have been written to while the tool read it)
    if ! fv.fmarc._same; then __fa_r='the archive has changed: Ctrl+R'; return 1; fi
    for __fa_k in "${!__fa_sel[@]}"; do
        __fa_i=${__fa_sel[__fa_k]} __fa_j=${__fa_b[__fa_k]} __fa_n=''
        if [ "${__fa_kind[__fa_i]}" = d ]; then __fa_n=1; fi
        fv.fmarc._differs "$__fa_k" "$__fa_n"
        if ! [ "${TJOB_STATUS[__fa_j]}" = 0 ]; then fv.fmarc._said "$__fa_j"; fi
        __fa_y=$REPLY __fa_j=${__fa_less[__fa_k]-}
        if [[ -n $__fa_y ]]; then
            __fa_why[__fa_to[__fa_k]]=$__fa_y
            if [[ -z $__fa_n || ! -d ${__fa_c[__fa_k]} || -L ${__fa_c[__fa_k]} ]]; then continue; fi
            __fa_y="?$__fa_y${__fa_j:+; $__fa_j}"
        else __fa_y=$__fa_j; fi
        if [[ -n $__fa_y ]]; then __fa_why[__fa_to[__fa_k]]=$__fa_y; fi
        __fa_h+=("$__fa_k") __fa_l+=("${__fa_c[__fa_k]}")
        # (on Unix a folder that nobody may write to cannot be moved to another one, nor what is in it)
        if [[ -n $__fa_n && ! -w ${__fa_c[__fa_k]} ]]; then __fa_u+=("${__fa_c[__fa_k]}") __fa_v+=("$1/${__fa_c[__fa_k]##*/}"); fi
        __fa_y=${__fa_c[__fa_k]%/*}
        if [[ ! -w $__fa_y ]]; then __fa_u+=("$__fa_y"); fi
    done
    if (( ! ${#__fa_l[@]} )); then __fa_r=''; return 0; fi
    __fa_r='it cannot be brought into the folder'
    __fa_c=(chmod u+w) __fa_e=()
    tjob.batches __fa_c __fa_e __fa_u || return 1
    # (-n: where two names are one, the second does not go over the first)
    __fa_one=("${__fa_l[@]}")
    for (( __fa_j = 0; ; __fa_j++ )); do
        __fa_c=(mv -n --) __fa_e=("$1/")
        tjob.batches __fa_c __fa_e __fa_one || return 1
        __fa_c=(chmod u-w) __fa_e=()
        tjob.batches __fa_c __fa_e __fa_v || return 1
        fv.fmarc._run || return
        if (( __fa_j == 4 || ! __FV_FA_WIN )); then break; fi
        # (Windows moves nothing that a program has open: a scanner looks at each new file for a moment. What has
        # not moved, and not for its name, is tried again, 4 times, half a second apart, as fv.fm._cpFinish does)
        __fa_one=()
        for __fa_n in "${__fa_l[@]}"; do
            __fa_y=$1/${__fa_n##*/}
            if [[ ( -e $__fa_n || -L $__fa_n ) && ! -e $__fa_y && ! -L $__fa_y ]]; then __fa_one+=("$__fa_n"); fi
        done
        if (( ! ${#__fa_one[@]} )); then break; fi
        tjob.add -- sleep 0.5 || break
        fv.fmarc._run || return
    done
    for __fa_i in "${!__fa_l[@]}"; do
        __fa_n=${__fa_l[__fa_i]} __fa_y=$1/${__fa_l[__fa_i]##*/} __fa_k=${__fa_h[__fa_i]}
        __fa_r='it cannot be brought into the folder'
        if [[ -e $__fa_y || -L $__fa_y ]]; then
            if [[ ! -e $__fa_n && ! -L $__fa_n ]]; then continue; fi
            __fa_r+='; another entry may have its name here'
        elif (( __FV_FA_WIN )) && [[ -e $__fa_n || -L $__fa_n ]]; then __fa_r+=': another program may have it open'; fi
        __fa_why[__fa_to[__fa_k]]=$__fa_r
    done
    __fa_r=''
}
# (the entries of __fa_x, the kept listing: names __fa_a, kinds __fa_kind, flags __fa_g, targets __fa_t)
fv.fmarc._get() {
    local __fa_d='' __fa_all='' __fa_rows=0 __fa_x __fa_z=0
    local -a __fa_sel=() __fa_to=() __fa_less=() __fa_p_take=() __fa_p_skip=() __fa_p_why=() __fa_p_help=()
    local -n __fa_o=__FV_FA_O_$this __fa_why=$4
    __fa_why=()
    __fa_x=__FV_FA_L${__fa_o[at]}_$this
    local -n __fa_a=${__fa_x}_name __fa_kind=${__fa_x}_kind __fa_g=${__fa_x}_flag __fa_t=${__fa_x}_link
    fv.fmarc._c _wanted "$1" "$2" || return 1
    if ! fv.fmarc._same; then __fa_r='the archive has changed: Ctrl+R'; return 1; fi
    if (( ${#__fa_sel[@]} )); then
        tarchive.pick "$__fa_x" "${__fa_o[kind]}" __fa_sel __fa_p || { __fa_r='the archive has changed: Ctrl+R'; return 1; }
    fi
    fv.fmarc._c _left
    # (Remove then wants this very listing: _remove)
    if [ "${5-}" = move ]; then
        __fa_o[got]=${__fa_o[no]} __fa_z=${#__fa_sel[@]}
        fv.fmarc._c _stays
        if (( ${#__fa_sel[@]} && __fa_z != ${#__fa_sel[@]} )); then
            tarchive.pick "$__fa_x" "${__fa_o[kind]}" __fa_sel __fa_p || { __fa_r='the archive has changed: Ctrl+R'; return 1; }
        fi
        __fa_z=0
    fi
    if (( ! ${#__fa_sel[@]} )); then return 0; fi
    __fa_r='another job is open'
    "$this.Job" "Unpacking ${__fa_o[file]##*/}" || return 1
    fv.fmarc._got "$3" || __fa_z=$?
    if tjob.isCancelled; then __fa_z=2; fi
    if (( __fa_z == 2 )); then __fa_r=''; fi
    tjob.end || :
    return "$__fa_z"
}

# (Test: the tool reads all of the archive. Its status alone says whole, and the file has to be the same after it)
fv.fmarc._test() {
    local __fa_f __fa_i __fa_b='' __fa_z=1
    local -a __fa_w=()
    local -n __fa_o=__FV_FA_O_$this
    __fa_f=${__fa_o[file]}
    if ! fv.fmarc._there "$__fa_f"; then __fa_r=$REPLY; return 1; fi
    fv.fmarc._ident "$__fa_f"; __fa_i=$REPLY
    tarchive.testJob "$__fa_f" __fa_w || { __fa_r=${RESULT:-the tool cannot be asked for it}; return 1; }
    __fa_r='another job is open'
    "$this.Job" "Testing ${__fa_f##*/}" || return 1
    __fa_r='no temporary folder can be made'
    # (its stdout is a line per name, and would be taken for what it says of a failure)
    if tjob.stage -p && tjob.sink; then
        __fa_r='the tool cannot be started'
        if tjob.add -o "$RESULT" -- "${__fa_w[@]}"; then
            __fa_b=$RESULT __fa_z=0
            fv.fmarc._run || __fa_z=$?
        fi
    fi
    if (( ! __fa_z )); then
        __fa_r=''
        if ! [ "${TJOB_STATUS[__fa_b]-}" = 0 ]; then fv.fmarc._said "$__fa_b"; __fa_r=$REPLY __fa_z=1; fi
    fi
    if tjob.isCancelled; then __fa_z=2; fi
    tjob.end || :
    if (( __fa_z == 2 )); then __fa_r=''; fi
    if (( __fa_z )); then return "$__fa_z"; fi
    fv.fmarc._ident "$__fa_f"
    if ! [ "$REPLY" = "$__fa_i" ]; then __fa_r='the archive has changed while it was tested'; return 1; fi
}

# ---- changing it -------------------------------------------------------------
# (docs/dev/fm/archives/KB_CARD.md, "The change": the file that the user has is not touched until the last step,
# and that is one rename. A failure before it leaves the old one, to the byte)
# _real FILE — REPLY = the file that FILE is: its links followed, its folder's too; rc 1: it cannot be told
fv.fmarc._real() {
    local f=$1 n x
    for (( n = 0; n < 40; n++ )); do
        if ! [[ -L $f ]]; then break; fi
        # (-n and the x: a target can end in a line feed)
        x=$(command readlink -n -- "$f" </dev/null 2>/dev/null && printf x) || return 1
        x=${x%x}
        if [[ $x != /* ]] && ! { (( __FV_FA_WIN )) && [[ $x == [A-Za-z]:/* ]]; }; then x=${f%/*}/$x; fi
        f=$x
    done
    fv.fmarc._beside "$f" && [[ -f $REPLY && ! -L $REPLY && $REPLY -ef $1 ]]
}
# _beside PATH — REPLY = PATH, the links of its folder followed; rc 1: that folder is not there
fv.fmarc._beside() {
    local x
    # (on Cygwin a path like `C:/x` shows no rights)
    x=$(builtin cd -P -- "${1%/*}/" >/dev/null 2>&1 && builtin pwd -P && printf x) || return 1
    x=${x%$'\n'x}
    REPLY=${x%/}/${1##*/}
}
# _modeless FILE — rc 0: on Windows, where the runtime does not show the rights of FILE (Git-bash, MSYS2), or it cannot
# be told whether it does; REPLY = the kind of its file system, '' not known
fv.fmarc._modeless() {
    local m l d o k='' n=-1
    REPLY=''
    (( __FV_FA_WIN )) || return 1
    # (a share is in no line there)
    if [[ $1 == //* ]]; then return 0; fi
    mapfile -t m < /proc/mounts || :
    # (`DEVICE FOLDER TYPE OPTIONS 1 1`, blanks in the first two as they are)
    for l in "${m[@]}"; do
        l=${l% * *} o=${l##* } l=${l% *}
        d=/${l#* /} d=${d% *} d=${d//'\040'/ }
        if [[ ${1,,}/ != "${d,,}"/* && $d != / ]] || (( ${#d} <= n )); then continue; fi
        n=${#d} REPLY=${l##* } k=,$o,
    done
    [[ -z $k || $k == *,noacl,* ]]
}
# _foreign FILE — rc 0: FILE has rights of Windows that are not all inherited from its folder, or they cannot be read;
# REPLY = the reason
fv.fmarc._foreign() {
    local x r=${SYSTEMROOT:-${WINDIR-}} l n=0
    local -a a=()
    REPLY='its Windows rights cannot be read'
    [[ -n $r ]] || return 0
    x=$(command cygpath -w -- "$1" 2>/dev/null </dev/null && printf x) || return 0
    x=$(MSYS_NO_PATHCONV=1 MSYS2_ARG_CONV_EXCL='*' command "${r//\\//}/System32/icacls.exe" "${x%$'\n'x}" 2>/dev/null </dev/null) || return 0
    mapfile -t a <<< "${x:0:15000}"
    # (`PATH ACCOUNT:(I)(F)`, a line for each other account, an empty one. (I): inherited)
    for l in "${a[@]}"; do
        l=${l%$'\r'}
        if [[ $l != *[![:space:]]* ]]; then break; fi
        n=$(( n + 1 ))
        if [[ ${l##*:} != '(I)('* ]]; then REPLY='it has Windows rights of its own, which a change would lose'; return 0; fi
    done
    (( ! n ))
}
# _acl FILE — rc 0: FILE has an ACL
fv.fmarc._acl() {
    local x
    if [[ $OSTYPE == darwin* ]]; then
        x=$(command /bin/ls -lde -- "$1" 2>/dev/null)
        [[ $x == *$'\n'' 0: '* ]]
        return
    fi
    x=$(command ls -ld -- "$1" 2>/dev/null)
    if [[ ${x:10:1} == + ]]; then return 0; fi
    # (the ls of busybox does not show one)
    [[ $OSTYPE == linux-musl* ]] && type -P getfacl >/dev/null || return 1
    x=$(command getfacl -s -- "$1" 2>/dev/null </dev/null)
    [[ -n $x ]]
}
# _rights FILE — REPLY = `NAMES MODE OWNER GROUP`, a `+` behind it when there is an ACL; rc 1: not known
fv.fmarc._rights() {
    local x=''
    case $__FV_FA_STAT in
        gnu) x=$(command stat -L -c '%h %a %u %g' -- "$1" 2>/dev/null </dev/null) || x='' ;;
        bsd) x=$(command stat -L -f '%l %Mp%Lp %u %g' -- "$1" 2>/dev/null </dev/null) || x='' ;;
    esac
    REPLY=$x
    [[ $x == [0123456789]*' '[0123456789]*' '[0123456789]*' '[0123456789]* && $x != *[!0123456789\ ]* ]] || return 1
    if [[ -z $__fa_modeless ]] && fv.fmarc._acl "$1"; then REPLY+=+; fi
}
# _may — may the file of the archive be changed here; the caller's __fa_real = the file itself, __fa_modeless = 1 where
# the runtime does not show its rights. What can be known is asked before the work. rc 1: __fa_r = why not
fv.fmarc._may() {
    __fa_r='the archive has changed: Ctrl+R'
    fv.fmarc._same || return 1
    __fa_r='the file that it is cannot be found'
    fv.fmarc._real "${__fa_o[file]}" || return 1
    __fa_real=$REPLY
    # (a link of another name)
    if ! tarchive.kindOf "$__fa_real" || ! [ "$RESULT $REPLY" = "${__fa_o[kind]} name" ]; then __fa_r=$__FV_FA_DOC; return 1; fi
    fv.fmarc._mayin && fv.fmarc._mayon
}
# _mayin — may a file come into the folder of __fa_real. rc 1: __fa_r = why not
fv.fmarc._mayin() {
    local d=${__fa_real%/*}
    d=${d:-/}
    if ! fv.fm._jailD "$d"; then
        __fa_r="the jail check refused it ($REPLY)"
        if [ "$REPLY" = outside ]; then __fa_r='it is outside the jail (KFM_JAIL)'; fi
        return 1
    fi
    if ! [[ -w $d && -x $d ]]; then __fa_r='its folder cannot be written'; return 1; fi
}
# _mayon — may another file take the place of __fa_real, with its rights. rc 1: __fa_r = why not
fv.fmarc._mayon() {
    local d=${__fa_real%/*} g=''
    local -a a=()
    d=${d:-/}
    if ! [[ -w $__fa_real ]]; then __fa_r='it is write-protected'; return 1; fi
    if fv.fmarc._modeless "$__fa_real"; then __fa_modeless=1 g=$REPLY; fi
    __fa_r='its rights cannot be read'
    fv.fmarc._rights "$__fa_real" || return 1
    a=(${REPLY/+/ +})
    if (( a[0] != 1 )); then __fa_r="it has ${a[0]} names (hard links): a change would part them"; return 1; fi
    if [[ -n $__fa_modeless ]]; then
        # (a FAT has no rights)
        if [[ $g == vfat || $g == exfat ]] || ! fv.fmarc._foreign "$__fa_real"; then return 0; fi
        __fa_r=$REPLY
        return 1
    fi
    if (( EUID )); then
        if (( a[2] != EUID )); then __fa_r='it belongs to another user'; return 1; fi
        # (the new file may have the group of the folder by itself: then the comparison tells)
        if [[ " ${GROUPS[*]} " != *" ${a[3]} "* ]]; then
            __fa_r='it belongs to a group that you are not in'
            fv.fmarc._rights "$d" || return 1
            d=${REPLY%+}
            if ! [ "${d##* }" = "${a[3]}" ]; then return 1; fi
        fi
    fi
    # (only the cp of GNU can give an ACL to another file)
    if [[ -n ${a[4]-} ]]; then
        g=$(command cp --version 2>/dev/null) || g=''
        if [[ $OSTYPE == darwin* || $g != *coreutils* ]]; then __fa_r='it has rights of its own (an ACL), which a change would lose'; return 1; fi
    fi
    __fa_r=''
}
# _alike OLD NEW — the new file gets the rights, the owner and the group of the old one; rc 1, __fa_r = why: not the very same
fv.fmarc._alike() {
    local a b
    if [[ -n $__fa_modeless ]]; then return 0; fi
    __fa_r='the new archive cannot be given its rights, owner and group'
    fv.fmarc._rights "$1" || return 1
    a=${REPLY#* }
    # (another cp does not know the option, and does nothing. `chmod` to the old mode alone would widen an ACL)
    if ! tjob.tool /dev/null cp --attributes-only --preserve=mode,ownership -- "$1" "$2"; then
        if [[ $a == *+ ]]; then return 1; fi
        fv.fmarc._rights "$2" || return 1
        b=${a#* }
        if ! [ "${REPLY#* * }" = "$b" ]; then
            if (( EUID )); then tjob.tool /dev/null chgrp "${b#* }" "$2" || return 1
            else tjob.tool /dev/null chown "${b/ /:}" "$2" || return 1; fi
        fi
        tjob.tool /dev/null chmod "${a%% *}" "$2" || return 1
    fi
    fv.fmarc._rights "$2" && [ "${REPLY#* }" = "$a" ] || return 1
    if [[ $a == *+ ]] && type -P getfacl >/dev/null; then
        a=$(command getfacl -c -- "$1" 2>/dev/null </dev/null) || a=''
        b=$(command getfacl -c -- "$2" 2>/dev/null </dev/null) || b=''
        [ "$a" = "$b" ] || return 1
    fi
    __fa_r=''
}
# _step WHAT WHY WORDS... — one command of the job, the box says WHAT; its stdout is in the caller's __fa_t.
# rc 0: its status was 0; else as _run's, a failure of the tool in __fa_r with WHY in front
fv.fmarc._step() {
    local b
    fv.fm._jbsay "$1"
    __fa_r='no temporary file can be made'
    tjob.sink || return 1
    __fa_t=$RESULT
    __fa_r='the tool cannot be started'
    # (nobody else reads the new archive before it has the rights of the old one. Where there is none it has those of any
    # new file of the user's: _pack)
    tjob.add -o "$__fa_t" -- sh -c 'if [ -z "$1" ]; then umask 077; fi; shift; exec "$@"' sh "$__fa_any" "${@:3}" || return 1
    b=$RESULT
    fv.fmarc._run || return
    if tjob.isCancelled; then return 2; fi
    __fa_r=''
    if [ "${TJOB_STATUS[b]-}" = 0 ]; then return 0; fi
    if fv.fmarc._full; then __fa_r='the disk is full'
    else fv.fmarc._said "$b"; __fa_r=$2$REPLY; fi
    return 1
}
# _made MAKE — in the job: the new archive, the caller's __fa_out, in a folder beside __fa_real; tested, listed into
# the arrays __fa_new and compared with what it has to be. MAKE gives the command, __fa_w, and the arguments of
# tarchive.verify, __fa_v: OLD GONE ADDED INTO; its rc 1 and 3 are also this one's. rc as _run's; only 0 says that it is right
fv.fmarc._made() {
    local __fa_s=${__fa_real%/*} __fa_t __fa_p=-p
    local -a __fa_w=() __fa_v=()
    __fa_r='no folder can be made beside the archive'
    # (where _alike gives no rights the new file would keep those of a private one)
    if [[ -n $__fa_modeless$__fa_any ]]; then __fa_p=''; fi
    tjob.stage $__fa_p "${__fa_s:-/}" || return 1
    # (a compressed tar is known only by its ending)
    __fa_out=$RESULT/new.${__fa_o[kind]}
    tjob.folder || return 1
    __fa_lists=$RESULT
    __fa_r='the tool cannot be asked for it'
    "$1" || return
    fv.fmarc._step Packing '' "${__fa_w[@]}" || return
    __fa_s='the new archive is not whole: '
    tarchive.testJob "$__fa_out" __fa_w || { __fa_r=$__fa_s${RESULT:-it cannot be tested}; return 1; }
    fv.fmarc._step Testing "$__fa_s" "${__fa_w[@]}" || return
    tarchive.listJob "$__fa_out" __fa_w || { __fa_r=$__fa_s${RESULT:-it cannot be listed}; return 1; }
    fv.fmarc._step Comparing "$__fa_s" "${__fa_w[@]}" || return
    tarchive.listRead "$__fa_t" "$__fa_new" || { __fa_r=$__fa_s${RESULT:-it cannot be listed}; return 1; }
    tarchive.verify "${__fa_v[0]}" "${__fa_v[1]}" "$__fa_new" "${__fa_v[2]}" "${__fa_v[3]}" \
        || { __fa_r="the new archive is not right: ${RESULT:-it cannot be compared}"; return 1; }
}
# _placed — the new archive in the place of the old one by one rename, if that is still the one that was listed;
# __fa_id = what it is now. rc 1, __fa_r = why: the old one is there. No Esc reaches this
fv.fmarc._placed() {
    local i t w='another program may have it open'
    local -a l=()
    fv.fmarc._alike "$__fa_real" "$__fa_out" || return 1
    __fa_r='no temporary file can be made'
    tjob.sink || return 1
    t=$RESULT
    # (Windows replaces nothing that a program has open, as a scanner has for a moment: 4 times, half a second apart)
    for i in 1 2 3 4; do
        if ! fv.fmarc._same || ! [[ $__fa_real -ef ${__fa_o[file]} ]]; then __fa_r='the archive has changed meanwhile'; return 1; fi
        tjob.tool "$t" mv -f -- "$__fa_out" "$__fa_real" || :
        if [[ ! -e $__fa_out && ! -L $__fa_out ]] || (( i == 4 || ! __FV_FA_WIN )); then break; fi
        tjob.tool /dev/null sleep 0.5 || :
    done
    fv.fmarc._ident "${__fa_o[file]}"
    __fa_id=$REPLY
    if [[ ! -e $__fa_out && ! -L $__fa_out && -f $__fa_real ]] && ! [ "$__fa_id" = "${__fa_o[id]}" ]; then __fa_r=''; return 0; fi
    if (( ! __FV_FA_WIN )); then
        mapfile -t -n 1 l < "$t" || :
        w=${l[0]-} w=${w##*: }
    fi
    __fa_r="the new archive cannot take its place: ${w:-the rename has failed}"
    return 1
}
# _work TITLE MAKE PLACE — a job of its own: _made by MAKE, and then PLACE. rc 0: both are done; else nothing is changed, and the
# listing __fa_new is gone: rc 1, __fa_r = the reason, rc 2, an Esc, and rc 3, of MAKE. The caller has __fa_o, __fa_real,
# __fa_modeless, __fa_new and __fa_any
fv.fmarc._work() {
    local __fa_z=0 __fa_lists='' __fa_out=''
    __fa_r='another job is open'
    "$this.Job" "$1" || return 1
    fv.fmarc._made "$2" || __fa_z=$?
    if tjob.isCancelled; then __fa_z=2; fi
    if (( ! __fa_z )); then "$3" || __fa_z=$?; fi
    tjob.end || :
    if (( ! __fa_z )); then return 0; fi
    fv.fmarc._drop "$__fa_new"
    if (( __fa_z == 2 )); then __fa_r=''; fi
    __fa_r=${__fa_r//["$__FV_FA_CTL"]/?}
    return "$__fa_z"
}
# _change TITLE MAKE — the archive changed by what MAKE says. rc 0: it is, and the listing is the new one's; else
# nothing is, rc and __fa_r as _work's. The caller has __fa_o and __fa_x, and looked whether its rows are of this listing
fv.fmarc._change() {
    local __fa_real='' __fa_modeless='' __fa_any='' __fa_id='' __fa_at=$(( ! ${__fa_o[at]} ))
    local __fa_new=__FV_FA_L${__fa_at}_$this
    fv.fmarc._may || return 1
    fv.fmarc._work "$1" "$2" fv.fmarc._placed || return
    fv.fmarc._drop "$__fa_x"
    __fa_o[at]=$__fa_at __fa_o[id]=$__fa_id __fa_o[no]=$(( __fa_o[no] + 1 )) __fa_o[bad]='' __fa_o[esc]=''
    fv.fmarc._c _hide
}

# (Remove: what goes)
fv.fmarc._gone() {
    tarchive.deleteJob "$__fa_real" "$__fa_x" __fa_sel "$__fa_lists" "$__fa_out" __fa_w || { __fa_r=${RESULT:-$__fa_r}; return 1; }
    __fa_v=("$__fa_x" __fa_sel '' '')
}
fv.fmarc._remove() {
    local __fa_d='' __fa_all='' __fa_rows=0 __fa_x
    local -a __fa_sel=() __fa_to=()
    local -n __fa_o=__FV_FA_O_$this __fa_n=$2
    # (never `all of it` by an empty array)
    if (( ! ${#__fa_n[@]} )); then __fa_r='nothing is named'; return 1; fi
    if [ "${3-}" = moved ] && ! [ "${__fa_o[got]-}" = "${__fa_o[no]}" ]; then __fa_r='the archive has changed: Ctrl+R'; return 1; fi
    __fa_x=__FV_FA_L${__fa_o[at]}_$this
    local -n __fa_a=${__fa_x}_name
    fv.fmarc._c _wanted "$1" "$2" || return 1
    fv.fmarc._change "Deleting from ${__fa_o[file]##*/}" fv.fmarc._gone
}

# _fold — rc 0: here two names that differ only in their letters are one
fv.fmarc._fold() { [[ $__FV_FA_WIN == 1 || $OSTYPE == darwin* ]]; }
# _free NAME [BUT] — rc 0: NAME is a name, and nothing in the folder shown has it, but for its entry BUT; rc 1: __fa_r = the reason
fv.fmarc._free() {
    local i f=''
    local -n c=__FV_FA_D_${this}_name
    __fa_r='one name is wanted, without a /'
    if [[ -z $1 || $1 == */* || $1 == . || $1 == .. ]] || { (( __FV_FA_WIN )) && [[ $1 == *\\* ]]; }; then return 1; fi
    if fv.fmarc._fold; then f=1; fi
    for i in "${c[@]}"; do
        if [[ -n ${2-} ]] && [ "$i" = "$2" ]; then continue; fi
        # (where the letters do not count it would be unpacked into the other one)
        if [ "$i" = "$1" ] || { [[ -n $f ]] && [ "${i,,}" = "${1,,}" ]; }; then __fa_r="$i is there already"; return 1; fi
    done
}

# (MakeDir: the folder is made beside the lists and packed from there)
fv.fmarc._comes() {
    __fa_r='no temporary folder can be made'
    tjob.tool /dev/null mkdir -- "$__fa_lists/s" "$__fa_lists/s/${__fa_n[0]}" || return 1
    __fa_to=("$__fa_lists/s/${__fa_n[0]}")
    __fa_r='the new folder cannot be read'
    ttreecmp.read __fa_to __fa_m || return 1
    tarchive.addJob "$__fa_real" "$__fa_x" "$__fa_lists/s" __fa_n "$__fa_d" __fa_m "$__fa_lists" "$__fa_out" __fa_w \
        || { __fa_r=${RESULT:-the tool cannot be asked for it}; return 1; }
    __fa_v=("$__fa_x" '' __fa_m "$__fa_d")
}
fv.fmarc._makedir() {
    local __fa_f __fa_d='' __fa_x __fa_i
    local -a __fa_n=() __fa_to=() __fa_m_r __fa_m_x __fa_m_i __fa_m_p __fa_m_k __fa_m_z
    local -n __fa_o=__FV_FA_O_$this
    __fa_n=("$2")
    fv.fmarc._c _here "$1" || return 1
    fv.fmarc._free "$2" || return 1
    __fa_x=__FV_FA_L${__fa_o[at]}_$this
    fv.fmarc._change "Changing ${__fa_o[file]##*/}" fv.fmarc._comes
}

# (Rename)
fv.fmarc._named() {
    tarchive.renameJob "$__fa_real" "$__fa_x" "$__fa_i" "$__fa_to" "$__fa_lists" "$__fa_out" __fa_w && tarchive.renamed "$__fa_x" "${__fa_o[kind]}" "$__fa_i" "$__fa_to" __FV_FA_T \
        || { __fa_r=${RESULT:-$__fa_r}; return 1; }
    __fa_v=(__FV_FA_T '' '' '')
}
fv.fmarc._rename() {
    local __fa_f __fa_d='' __fa_x __fa_i __fa_to __fa_z=0
    local -n __fa_o=__FV_FA_O_$this
    fv.fmarc._c _here "$1" || return 1
    fv.fmarc._free "$3" "$2" || return 1
    __fa_x=__FV_FA_L${__fa_o[at]}_$this __fa_to=${__fa_d:+$__fa_d/}$3
    local -n __fa_a=${__fa_x}_name
    if ! fv.fmarc._c _index "${__fa_d:+$__fa_d/}$2"; then __fa_r='the archive has changed: Ctrl+R'; return 1; fi
    __fa_i=$REPLY
    fv.fmarc._change "Changing ${__fa_o[file]##*/}" fv.fmarc._named || __fa_z=$?
    fv.fmarc._drop __FV_FA_T
    return "$__fa_z"
}

# (Put: what the sources are is read before the tool sees them, and the new archive is held against that. So one that
# is changed, comes or goes before it is packed is a difference, but not when it keeps its size)
fv.fmarc._puts() {
    fv.fm._jbsay Reading
    __fa_r='the files cannot be read'
    ttreecmp.read __fa_to __fa_m || return 1
    tarchive.addJob "$__fa_real" "$__fa_x" "$__fa_from" __fa_n "$__fa_d" __fa_m "$__fa_lists" "$__fa_out" __fa_w \
        || { __fa_r=${RESULT:-the tool cannot be asked for it}; return 1; }
    fv.fmarc._met || return
    __fa_v=("$__fa_x" '' __fa_m "$__fa_d")
}
# _met — what of the sources, __fa_m, is in the archive already. rc 1: __fa_r = what is never replaced; rc 3: files that the user
# has not been asked about: __fa_r = these for a question, __fa_y = all of them, for `Put ... replace SEEN`
fv.fmarc._met() {
    local i k x y f='' p=${__fa_d:+$__fa_d/} n=0 t='' s=''
    local -A w=()
    local -a m=()
    local -n a=${__fa_x}_name b=${__fa_x}_kind
    if fv.fmarc._fold; then f=1; fi
    for i in "${!__fa_m_i[@]}"; do
        x=${__fa_n[__fa_m_i[i]]}${__fa_m_p[i]:+/${__fa_m_p[i]}}
        m[i]=$x y=$x
        if [[ -n $f ]]; then y=${x,,}; fi
        if [[ -n ${w["/$y"]-} ]]; then __fa_r="$x and ${m[${w["/$y"]}]} are one name here"; return 1; fi
        w["/$y"]=$i
    done
    for i in "${!a[@]}"; do
        x=${a[i]}
        if [[ -n $p ]]; then
            if [[ $x != "$p"* ]]; then continue; fi
            x=${x#"$p"}
        fi
        y=$x
        if [[ -n $f ]]; then y=${x,,}; fi
        k=${w["/$y"]-}
        if [[ -z $k ]]; then continue; fi
        if ! [ "$x" = "${m[k]}" ]; then __fa_r="$x is there already"; return 1; fi
        case ${b[i]}${__fa_m_k[k]} in
            dd) continue ;;
            d*) __fa_r="$x is a folder in the archive, and a folder is not replaced by a file"; return 1 ;;
            *d) __fa_r="$x is a file in the archive, and a file is not replaced by a folder"; return 1 ;;
        esac
        n=$(( n + 1 )) s+=/$x/
        if (( n <= 5 )); then t+=", $x"; elif (( n == 6 )); then t+=', ...'; fi
    done
    if (( ! n )) || { [[ -n $__fa_yes ]] && [ "$__fa_seen" = "$s" ]; }; then return 0; fi
    __fa_y=$s __fa_r="$n files: ${t#, }"
    if (( n == 1 )); then __fa_r="1 file: ${t#, }"; fi
    return 3
}
fv.fmarc._put() {
    local __fa_f __fa_d='' __fa_x __fa_i __fa_from=$2 __fa_yes='' __fa_seen=${5-}
    local -a __fa_n=() __fa_to=() __fa_m_r __fa_m_x __fa_m_i __fa_m_p __fa_m_k __fa_m_z
    local -n __fa_o=__FV_FA_O_$this __fa_q=$3
    if [ "${4-}" = replace ]; then __fa_yes=1; fi
    fv.fmarc._c _here "$1" || return 1
    if (( ! ${#__fa_q[@]} )); then __fa_r='nothing is named'; return 1; fi
    for __fa_i in "${__fa_q[@]}"; do
        __fa_f=${__fa_from%/}/$__fa_i
        # (a folder that holds it: tarchive.addJob, for the new archive is made in there too)
        if [[ ! -L $__fa_f && $__fa_f -ef ${__fa_o[file]} ]]; then __fa_r="$__fa_i is the archive itself"; return 1; fi
        __fa_n+=("$__fa_i") __fa_to+=("$__fa_f")
    done
    __fa_x=__FV_FA_L${__fa_o[at]}_$this
    fv.fmarc._change "Copying into ${__fa_o[file]##*/}" fv.fmarc._puts
}

# ---- a new one -----------------------------------------------------------------
# (Pack, on an object without an archive of its own: what _change has in __FV_FA_O is in a local __fa_o)
# _ending NAME — REPLY = the kind of archive that a file called NAME is to be, '' none; the endings are kfm's (PLE[arc])
fv.fmarc._ending() {
    case ${1,,} in
        ?*.zip) REPLY=zip ;;
        ?*.7z) REPLY=7z ;;
        ?*.rar) REPLY=rar ;;
        ?*.tar) REPLY=tar ;;
        ?*.tar.gz|?*.tgz) REPLY=tar.gz ;;
        ?*.tar.bz2|?*.tbz2|?*.tbz) REPLY=tar.bz2 ;;
        ?*.tar.xz|?*.txz) REPLY=tar.xz ;;
        ?*.tar.zst|?*.tzst) REPLY=tar.zst ;;
        *) REPLY='' ;;
    esac
}
# _news FILE — can FILE be made here (Can pack): rc 1: __fa_r = why not. FILE '': __fa_r = the endings of all that can be, the
# one to offer first
fv.fmarc._news() {
    local k y=''
    if [[ -n $1 ]]; then
        fv.fmarc._ending "${1##*/}"
        __fa_r='its name does not say what kind of archive it is to be'
        [[ -n $REPLY ]] || return 1
        __fa_r='a rar can only be read'
        if [ "$REPLY" = rar ]; then return 1; fi
        __fa_r=''
        tarchive.can "$REPLY" create || { __fa_r=$RESULT; return 1; }
        return 0
    fi
    for k in zip 7z tar.gz tar.xz tar.zst tar.bz2 tar; do
        if tarchive.can "$k" create; then __fa_r+="${__fa_r:+ }.$k"; else y=${y:-$RESULT}; fi
    done
    if [[ -z $__fa_r ]]; then __fa_r=$y; return 1; fi
}
# _holds FROM — __fa_real lies below one of __fa_n, entries of the folder FROM: REPLY = that; rc 1: no
fv.fmarc._holds() {
    local a=${__fa_real%/*} b
    while [[ -n $a ]]; do
        b=${a%/*}
        if [[ ${b:-/} -ef $1 ]]; then
            for REPLY in "${__fa_n[@]}"; do if [[ $a -ef ${1%/}/$REPLY && ! -L ${1%/}/$REPLY ]]; then return 0; fi; done
        fi
        a=$b
    done
    return 1
}
# (the command: what the sources are is read before, as by _puts)
fv.fmarc._packs() {
    fv.fm._jbsay Reading
    __fa_r='the files cannot be read'
    ttreecmp.read __fa_to __fa_m || return 1
    tarchive.createJob "${__fa_o[kind]}" "$__fa_from" __fa_n "$__fa_lists" "$__fa_out" __fa_w \
        || { __fa_r=${RESULT:-the tool cannot be asked for it}; return 1; }
    __fa_v=('' '' __fa_m '')
}
# _fresh — the new archive gets the name __fa_real, which nothing had when it was asked for. Nothing that has it by now is
# replaced: `mv -n`, and into the folder, so that it does not go into a folder of that name either. rc 1: __fa_r = why not
fv.fmarc._fresh() {
    local i t o='' n=${__fa_out%/*}/${__fa_real##*/} w='another program may have it open'
    local -a l=()
    __fa_r='no temporary file can be made'
    tjob.sink || return 1
    t=$RESULT
    # (Windows renames nothing that a program has open: as in _placed)
    for i in 1 2 3 4; do
        if [[ -z $o ]] && { [ "$n" = "$__fa_out" ] || tjob.tool "$t" mv -f -- "$__fa_out" "$n"; } && [[ -f $n ]]; then o=$n; fi
        if [[ -n $o ]]; then
            tjob.tool "$t" mv -n -- "$o" "${__fa_real%/*}/" || :
            if [[ ! -e $o && ! -L $o && -f $__fa_real ]]; then __fa_r=''; return 0; fi
        fi
        if [[ -e $__fa_real || -L $__fa_real ]]; then __fa_r='something has this name by now, and it is not replaced'; return 1; fi
        if (( i == 4 || ! __FV_FA_WIN )); then break; fi
        tjob.tool /dev/null sleep 0.5 || :
    done
    if (( ! __FV_FA_WIN )); then
        mapfile -t -n 1 l < "$t" || :
        w=${l[0]-} w=${w##*: }
    fi
    __fa_r="the new archive cannot get its name: ${w:-the rename has failed}"
    return 1
}
# _pack FILE DIR NAMES [replace SEEN] — FILE is there: rc 3 and __fa_y = what it is, by _ident, and only that is replaced, as _placed
# replaces an archive that was changed. It is not: then it is not replaced, should it be there at the end
fv.fmarc._pack() {
    local __fa_real='' __fa_modeless='' __fa_any='' __fa_id='' __fa_new=__FV_FA_L0_$this __fa_i __fa_from=$2 __fa_f=$1
    local -a __fa_n=() __fa_to=() __fa_m_r __fa_m_x __fa_m_i __fa_m_p __fa_m_k __fa_m_z
    local -A __fa_o=()
    local -n __fa_q=$3
    if (( __FV_FA_WIN )); then __fa_f=${__fa_f//\\//}; fi
    fv.fmarc._news "$__fa_f" || return 1
    fv.fmarc._ending "${__fa_f##*/}"
    __fa_o[file]=$__fa_f __fa_o[kind]=$REPLY __fa_o[id]=''
    if (( ! ${#__fa_q[@]} )); then __fa_r='nothing is named'; return 1; fi
    for __fa_i in "${__fa_q[@]}"; do __fa_n+=("$__fa_i") __fa_to+=("${__fa_from%/}/$__fa_i"); done
    if [[ -e $__fa_f || -L $__fa_f ]]; then
        if [[ -d $__fa_f ]]; then __fa_r='a folder has this name'; return 1; fi
        if ! [[ -e $__fa_f ]]; then __fa_r='a link that leads to nothing has this name'; return 1; fi
        if ! [[ -f $__fa_f ]]; then __fa_r='it is no regular file'; return 1; fi
        __fa_r='it cannot be told what it is'
        fv.fmarc._ident "$__fa_f"
        __fa_o[id]=$REPLY
        [[ -n $REPLY ]] && fv.fmarc._real "$__fa_f" || return 1
        __fa_real=$REPLY
        # (what is replaced is the file, and that by one of its kind)
        fv.fmarc._ending "${__fa_real##*/}"
        if ! [ "$REPLY" = "${__fa_o[kind]}" ]; then __fa_r="it is a link to ${__fa_real##*/}, a file of another kind"; return 1; fi
    else
        __fa_r='its folder is not there'
        fv.fmarc._beside "$__fa_f" || return 1
        __fa_real=$REPLY __fa_any=1
    fi
    fv.fmarc._mayin || return 1
    for __fa_i in "${!__fa_n[@]}"; do
        if [[ ! -L ${__fa_to[__fa_i]} && ${__fa_to[__fa_i]} -ef $__fa_real ]]; then __fa_r="${__fa_n[__fa_i]} is what is to be replaced"; return 1; fi
    done
    if fv.fmarc._holds "$__fa_from"; then __fa_r="it would lie in $REPLY, which is packed"; return 1; fi
    if [[ -z $__fa_any ]]; then
        fv.fmarc._mayon || return 1
        if ! { [ "${4-}" = replace ] && [ "${5-}" = "${__fa_o[id]}" ]; }; then __fa_y=${__fa_o[id]} __fa_r=''; return 3; fi
        fv.fmarc._work "Packing ${__fa_f##*/}" fv.fmarc._packs fv.fmarc._placed || return
    else fv.fmarc._work "Packing ${__fa_f##*/}" fv.fmarc._packs fv.fmarc._fresh || return; fi
    fv.fmarc._drop "$__fa_new"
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
TFmArchive.Can() { fv.fmarc._answer _can "$@"; }
TFmArchive.Count() { fv.fmarc._answer _c _count "$@"; }
TFmArchive.Get() { fv.fmarc._answer _get "$@"; }
TFmArchive.Test() { fv.fmarc._answer _test; }
TFmArchive.Remove() { fv.fmarc._answer _remove "$@"; }
TFmArchive.MakeDir() { fv.fmarc._answer _makedir "$1" "${2-}"; }
TFmArchive.Rename() { fv.fmarc._answer _rename "$1" "${2-}" "${3-}"; }
TFmArchive.Put() { fv.fmarc._answer _put "$@"; }
TFmArchive.Pack() { fv.fmarc._answer _pack "$@"; }
TFmArchive.Close() { fv.fmarc._do _close; }
build TFmArchive
