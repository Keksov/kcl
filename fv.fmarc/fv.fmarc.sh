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
#                      of the two L is the listing ('' none yet); bad: why the archive could
#                      not be read last time ('' it could); dir, part: the folder in D, and
#                      1 when it has entries that no panel can show
#   __FV_FA_L0_$this_name ..., __FV_FA_L1_...   the whole listing, as tarchive has it
#   __FV_FA_D_$this_name ...                    the folder that the panel shows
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

# _folder DIR — D = what is in the folder DIR of the listing as kfm takes it (fv.fm._plBad
# refuses a whole listing for one entry): without `/` (at the top: an absolute name) and
# `..`, a size or time of more than 18 digits not known. rc 1: no such folder, D as it was
fv.fmarc._folder() {
    local __fa_l=__FV_FA_L${__fa_o[at]}_$this __fa_p=__FV_FA_D_$this __fa_i __fa_j __fa_s
    tarchive.folder "$__fa_l" "$1" "$__fa_p" || return 1
    __fa_o[dir]=$1 __fa_o[part]=''
    local -n __fa_n=${__fa_p}_name
    # (looked for in all as one text first: a walk over 100 000 takes its time)
    local IFS=/
    for __fa_s in size mtime; do
        local -n __fa_a=${__fa_p}_$__fa_s
        if [[ ${__fa_a[*]} != *$__FV_FA_D19* ]]; then continue; fi
        for __fa_i in "${!__fa_a[@]}"; do if (( ${#__fa_a[__fa_i]} > 18 )); then __fa_a[__fa_i]=''; fi; done
    done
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

# ---- the members' work --------------------------------------------------------
fv.fmarc._open() {
    local __fa_f __fa_d __fa_k
    __fa_r='this is no place in an archive'
    fv.fmarc._parts "$1" || return 1
    __fa_r='the full path of an archive is wanted'
    [[ $__fa_f == /* ]] || { (( __FV_FA_WIN )) && [[ $__fa_f == [A-Za-z]:/* ]]; } || return 1
    fv.fmarc._there "$__fa_f" && tarchive.kindOf "$__fa_f" || { __fa_r=$REPLY; return 1; }
    __fa_k=$RESULT
    tarchive.can "$__fa_k" list || { __fa_r=$RESULT; return 1; }
    fv.fmarc._place "$__fa_f" "$__fa_d"
    __fa_r=$REPLY __fa_y=${__fa_f%/*}
    # (a root with its slash: `C:` would be no full path)
    if [[ -z $__fa_y || $__fa_y == [A-Za-z]: ]]; then __fa_y+=/; fi
    # (last: a failed Open gets no Close)
    declare -gA "__FV_FA_O_$this=()"
    local -n __fa_o=__FV_FA_O_$this
    __fa_o[file]=$__fa_f __fa_o[kind]=$__fa_k __fa_o[id]='' __fa_o[at]='' __fa_o[bad]='' __fa_o[dir]='' __fa_o[part]=''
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
            if (( __fa_s == 1 )); then __fa_o[bad]=$REPLY; fi
            return 1
        fi
        if [[ -n ${__fa_o[at]} ]]; then fv.fmarc._drop "__FV_FA_L${__fa_o[at]}_$this"; fi
        __fa_o[at]=$__fa_new __fa_o[id]=$__fa_id __fa_o[kind]=$__fa_k
    fi
    __fa_o[bad]=''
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

# (FILES FOLDERS OTHERS BYTES PARTIAL of NAMES and all below them, by the listing: a
# folder without an entry of its own is in it too. Left out as in the panel: what is `/` or
# `..` or below one, and a size of more than 18 digits)
fv.fmarc._count() {
    local __fa_f __fa_d __fa_i __fa_n __fa_h __fa_nf=0 __fa_nd=0 __fa_no=0 __fa_sum=0 __fa_part=0 __fa_all=1 __fa_in=''
    local -A __fa_w=()
    local -n __fa_o=__FV_FA_O_$this __fa_want=$2
    __fa_r='this is no place in the archive'
    fv.fmarc._parts "$1" && [ "$__fa_f" = "${__fa_o[file]}" ] || return 1
    __fa_r='the archive has changed: Ctrl+R'
    if [[ -z ${__fa_o[at]} ]]; then return 1; fi
    for __fa_n in "${__fa_want[@]}"; do
        __fa_all=0 __fa_w["n$__fa_n"]=1   # (`n`: a name can be `@`)
    done
    if [[ -z $__fa_d ]]; then __fa_in=1; fi
    local -n __fa_a=__FV_FA_L${__fa_o[at]}_${this}_name __fa_k=__FV_FA_L${__fa_o[at]}_${this}_kind __fa_z=__FV_FA_L${__fa_o[at]}_${this}_size
    for __fa_i in "${!__fa_a[@]}"; do
        __fa_n=${__fa_a[__fa_i]}
        if [[ -n $__fa_d ]]; then
            if [[ $__fa_n != "$__fa_d"/* ]]; then
                if [[ $__fa_n == "$__fa_d" && ${__fa_k[__fa_i]} == d ]]; then __fa_in=1; fi
                continue
            fi
            __fa_n=${__fa_n:${#__fa_d} + 1}
        fi
        if (( ! __fa_all )); then
            __fa_h=${__fa_n%%/*}
            if [[ -z ${__fa_w["n$__fa_h"]-} ]]; then continue; fi
            __fa_w["n$__fa_h"]=2
        fi
        if [[ $__fa_n == /* || /$__fa_n/ == */../* ]]; then __fa_part=1; continue; fi
        case ${__fa_k[__fa_i]} in
            f) __fa_nf=$(( __fa_nf + 1 )) __fa_h=${__fa_z[__fa_i]}
                if [[ -z $__fa_h || $__fa_h == *[!0123456789]* || ${#__fa_h} -gt 18 ]] || (( (__fa_h = __fa_sum + 10#$__fa_h) > 999999999999999999 )); then __fa_part=1
                else __fa_sum=$__fa_h; fi ;;
            d) __fa_nd=$(( __fa_nd + 1 )) ;;
            *) __fa_no=$(( __fa_no + 1 )) ;;
        esac
    done
    # (a listing read since, by a Ctrl+R that kfm did not take over)
    if [[ -z $__fa_in ]]; then return 1; fi
    for __fa_n in "${__fa_w[@]}"; do if [[ $__fa_n == 1 ]]; then return 1; fi; done
    __fa_r="$__fa_nf $__fa_nd $__fa_no $__fa_sum $__fa_part"
}

fv.fmarc._close() {
    fv.fmarc._drop "__FV_FA_L0_$this"
    fv.fmarc._drop "__FV_FA_L1_$this"
    fv.fmarc._drop "__FV_FA_D_$this"
    unset -v "__FV_FA_O_$this"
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
