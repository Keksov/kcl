#!/usr/bin/env bash
[[ ${__KK_UNITS[@]@a} == A* ]] || source "${BASH_SOURCE%fv.fmsftp.sh}../../kbool.sh" || return
kk.unit fv.fmsftp || return $__kk_unit_rc

# (its parent class TFmPlugin is kfm's, kcl/fv.fm, which loads this unit at the first
# server: a server is no reason to load a file manager)
kk.uses kklass_pascal tremote || return

# ---------------------------------------------------------------------------
# fv.fmsftp — TFmSftp: kfm's plugin `sftp`, the files of a server in the panels, by ssh (plan
# kcl/docs/dev/fm/sftp/PLAN.md, card SB_CARD.md; what each member has to do: the comment
# above `class TFmPlugin` in fv.fm.sh). The connection and all that goes over it is kcl/tremote's.
# In this version the files there are only looked at and copied from there.
#
# A place is `[USER@]HOST[:PORT]:/PATH`. The first `:/` parts the two: no server has one in its name,
# a path may. In PATH `%`, the control bytes and the bytes that are no UTF-8 are `%XX`, so a place is one
# line of text. The path is as the user went it: a link to a folder keeps its own name.
#
# An object O keeps, by $this:
#   __FV_FS_R_$this    its TRemote, the connection: each panel has its own
#   __FV_FS_O_$this    server: as TRemote.Init writes it; at: the folder whose entries are in D ('' none)
#   __FV_FS_D_$this_name ...    the listing of the last good Read, for Enter: no cache, each Read asks
# A connection that has gone is made again by the next member that needs the server, once (_ready). What was
# going on when it went is not repeated: the user does that.
# What a server says, names too, is foreign data: never expanded, never a subscript.
# ---------------------------------------------------------------------------
class TFmSftp : TFmPlugin
    public
        nofields override func Open
        nofields override func Has
        nofields override func Read
        nofields override func Enter
        nofields override func Up
        nofields override func Title
        nofields override func Can
        nofields override func Count
        nofields override func Get
        nofields override func Connect
        nofields override proc Close
end

# the bytes a place cannot have, and those that need no look (no class and no range: both depend on the locale)
declare -g __FV_FS_CTL=$'\001\002\003\004\005\006\007\010\011\012\013\014\015\016\017\020\021\022\023\024\025\026\027\030\031\032\033\034\035\036\037\177'
declare -g __FV_FS_ASC=' !"#$%&'\''()*+,-./0123456789:;<=>?@ABCDEFGHIJKLMNOPQRSTUVWXYZ[\]^_`abcdefghijklmnopqrstuvwxyz{|}~'
declare -ga __FV_FS_ARRAYS=(name kind size mtime mode ld link)
# (what Ctrl+F was last given in this session, and took)
declare -g __FV_FS_LAST=''

# ---- helpers ----------------------------------------------------------------
# A member's work is a function `_NAME`; it answers in the member's __fs_r (RESULT)
# and __fs_y (REPLY) and by its rc.

# _do NAME ARG... — function NAME with calm shell options, as fv.fmarc._do (no nounset, so a plain "${a[@]}" will do:
# for bash 5.1 an array of one empty element is not set, in `${a[@]+...}` by a nameref). Not the C
# locale: kfm draws the box of a job in the session's own
fv.fmsftp._do() {
    if [[ a == A ]]; then
        shopt -u nocasematch
        fv.fmsftp._do "$@"
        set -- "$?"
        shopt -s nocasematch
        return "$1"
    fi
    local - IFS=$' \t\n'
    set +aeuCET -f +o posix
    "fv.fmsftp.$1" "${@:2}"
}
# _c NAME ARG... — function NAME on bytes; not for one that runs a job or shows a box
fv.fmsftp._c() {
    [[ ${LC_ALL[@]@a} == *r* ]] || local LC_ALL=C
    "fv.fmsftp.$1" "${@:2}"
}

# ---- places -----------------------------------------------------------------
# _utf TEXT I — REPLY = how many characters at TEXT[I], a byte beyond ASCII there, are one of UTF-8; 0 none
fv.fmsftp._utf() {
    local m=$'\303\251' x n k=0 j lo=128 hi=191
    REPLY=0
    # (a readonly LC_ALL of UTF-8: bash has put the bytes together already. printf's width counts bytes)
    if (( ${#m} == 1 )); then printf -v x '%2s' "${1:$2:1}"; if (( ${#x} == 1 )); then REPLY=1; fi; return 0; fi
    printf -v n %d "'${1:$2:1}"
    n=$(( n & 255 ))
    if (( n >= 194 && n <= 223 )); then k=1
    elif (( n >= 224 && n <= 239 )); then k=2
    elif (( n >= 240 && n <= 244 )); then k=3; fi
    # (no longer form than needed, no half of a UTF-16 pair, nothing above U+10FFFF)
    case $n in 224) lo=160 ;; 237) hi=159 ;; 240) lo=144 ;; 244) hi=143 ;; esac
    for (( j = 1; j <= k; j++ )); do
        printf -v n %d "'${1:$2 + j:1}"
        n=$(( n & 255 ))
        if (( n < lo || n > hi )); then return 0; fi
        lo=128 hi=191
    done
    if (( k )); then REPLY=$(( k + 1 )); fi
}
# _enc PATH [show] — REPLY = PATH as a place has it; show: as the title has it, a `%` as it is
fv.fmsftp._enc() {
    local t=$1 r='' c x i n
    if [[ -z ${2-} ]]; then t=${t//'%'/%25}; fi
    REPLY=$t
    [[ $t == *[!"$__FV_FS_ASC"]* ]] || return 0
    for (( i = 0; i < ${#t}; i++ )); do
        c=${t:i:1}
        if [[ $c == ["$__FV_FS_ASC"] ]]; then r+=$c; continue; fi
        if [[ $c != ["$__FV_FS_CTL"] ]]; then
            fv.fmsftp._utf "$t" "$i"
            if (( REPLY )); then r+=${t:i:REPLY}; i=$(( i + REPLY - 1 )); continue; fi
        fi
        printf -v n %d "'$c"
        printf -v x '%%%02X' "$(( n & 255 ))"
        r+=$x
    done
    REPLY=$r
}
# _dec TEXT — REPLY = _enc's TEXT back; rc 1: a `%` without two digits, or %00
fv.fmsftp._dec() {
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
# _parts DATA — the caller's __fs_s = the server as it is written there, not looked at, __fs_p = the folder, '' none
# given. rc 1: REPLY = why it is no place. (No reason shows DATA: there may be a password in it)
fv.fmsftp._parts() {
    __fs_s=${1%%:/*} __fs_p=''
    REPLY='a control character is written with a %, as %0A'
    [[ $1 != *["$__FV_FS_CTL"]* ]] || return 1
    REPLY='it is written as [USER@]HOST[:PORT][:/FOLDER], without //'
    [[ $1 != //* ]] || return 1
    if [[ $1 != *:/* ]]; then return 0; fi
    fv.fmsftp._dec "/${1#*:/}" || { REPLY='a % in the folder is written as %25'; return 1; }
    __fs_p=$REPLY
    while [[ $__fs_p == *//* ]]; do __fs_p=${__fs_p//'//'/'/'}; done
    if [[ $__fs_p != / ]]; then __fs_p=${__fs_p%/}; fi
    REPLY='the folder is written in full, without . and ..'
    [[ $__fs_p/ != */./* && $__fs_p/ != */../* ]]
}
# _place SERVER PATH — REPLY = the place
fv.fmsftp._place() {
    fv.fmsftp._enc "$2"
    REPLY=$1:$REPLY
}
# _mine PLACE — rc 0: it is one of this object, in the one form that a place has: __fs_p = its folder
fv.fmsftp._mine() {
    local __fs_s
    __fs_r='this is no place at the server'
    fv.fmsftp._parts "$1" && [[ -n $__fs_p ]] && [ "$__fs_s" = "${__fs_o[server]}" ] || return 1
    fv.fmsftp._place "$__fs_s" "$__fs_p"
    [ "$REPLY" = "$1" ] || return 1
    __fs_r=''
}
# _server TEXT — the object's TRemote made, and TEXT looked at by it; nothing is started. The caller's __fs_s = the
# server in the one form. rc 1: __fs_r = why not, and the TRemote is gone
fv.fmsftp._server() {
    local x=${1##*@}
    TRemote.new "$__fs_c"
    if "$__fs_c.Init" "$1"; then __fs_s=$RESULT; return 0; fi
    __fs_r=$RESULT
    "$__fs_c.delete"
    # (`host:srv`, `host:~/x`: a port, to Init. Not when it speaks of a password, nor of `fe80::ab`)
    x=${x##*]}
    if [[ $1 == *:*@* || $x != *:* || ${x##*:} != *[!0123456789]* || $x == *:*:* && $x != *[!0123456789abcdefABCDEF:]* ]]; then return 1; fi
    if [[ ${x##*:} == '~'* ]]; then __fs_r='~ is not known here: a folder is written in full, and the home folder is the one without any'
    else __fs_r='a folder begins with a /, as in host:/srv'; fi
    return 1
}

# ---- the connection ---------------------------------------------------------
# _ask TITLE FOLDER WHAT ARGS MORE — one question to the server, in a job with the box TITLE and its staging folder in FOLDER
# ('' TMPDIR): TRemote's halves WHATJob with the array ARGS before its words, WHATRead with the array MORE behind the
# file. rc 0, 1 and 3 are WHATRead's, __fs_r and __fs_y its RESULT and REPLY; rc 2: the user's Esc, which ends the connection
fv.fmsftp._ask() {
    local __fs_f __fs_z=1 __fs_e=''
    local -a __fs_w=()
    local -n __fs_g=$4 __fs_h=$5
    __fs_r='another job is open' __fs_y=''
    "$this.Job" "$1" || return 1
    __fs_r='no temporary folder can be made'
    if tjob.stage -p ${2:+"$2"} && tjob.sink; then
        __fs_f=$RESULT __fs_z=0 REPLY=''
        "$__fs_c.$3Job" "${__fs_g[@]}" __fs_w || __fs_z=$?
        if (( ! __fs_z )); then
            # (the answer says itself whether it is whole)
            tjob.add -o "$__fs_f" "${__fs_w[@]}" || :
            tjob.run || :
            REPLY=''
            if tjob.isCancelled; then __fs_e=1
            else "$__fs_c.$3Read" "$__fs_f" "${__fs_h[@]}" || __fs_z=$?; fi
        fi
        __fs_r=$RESULT __fs_y=$REPLY
    fi
    tjob.end || :
    if [[ -n $__fs_e ]]; then __fs_r='' __fs_y=''; "$__fs_c.IsReady" || :; return 2; fi
    # (its `gone` and `denied` say nothing to kfm; a call that it takes for a wrong one is no Esc)
    if (( __fs_z == 1 )) && [[ $__fs_y != away ]]; then __fs_y=''; fi
    if (( __fs_z == 2 )); then __fs_r='the server cannot be asked that' __fs_y='' __fs_z=1; fi
    return "$__fs_z"
}
# _tell — ssh gets its answer: RESULT, which is empty after it
fv.fmsftp._tell() {
    local - __fs_z=0
    set +x
    "$__fs_c.Answer" "$RESULT" || __fs_z=$?
    __fs_r=$RESULT
    RESULT=''
    return "$__fs_z"
}
# _login — a connection, by the steps of PLAN 3.3; the user is asked between two jobs. rc 1: __fs_r = why there is none, __fs_y =
# away; rc 2: the user does not want it. Both: ssh and its folder are gone
fv.fmsftp._login() {
    local __fs_t="Login at ${__fs_o[server]}" __fs_z=0 __fs_q __fs_x
    local -a __fs_n=()
    "$__fs_c.Start" || { __fs_r=$RESULT __fs_z=1; }
    while (( ! __fs_z )); do
        fv.fmsftp._ask "$__fs_t" '' Wait __fs_n __fs_n || __fs_z=$?
        if (( ! __fs_z )); then __fs_r='' __fs_y=''; return 0; fi
        if (( __fs_z != 3 )); then break; fi
        __fs_z=0 __fs_q=$__fs_y
        if [[ $__fs_r == hostkey ]]; then
            # (HOST, the kind of key, the fingerprint)
            __fs_x=${__fs_q#*$'\n'}
            __fs_q="${__fs_q%%$'\n'*} is not known here yet. Its ${__fs_x%%$'\n'*} key has the fingerprint"$'\n\n'"${__fs_x#*$'\n'}"$'\n\nIs it the right server? After a Yes its key is kept.'
            "$this.Ask" "$__fs_q" "$__fs_t" || { __fs_z=2; break; }
            RESULT=yes
        else "$this.AskSecret" "$__fs_q" "$__fs_t" || { __fs_z=2; break; }; fi
        fv.fmsftp._tell || __fs_z=1
    done
    "$__fs_c.Close"
    __fs_y=away
    if (( __fs_z == 2 )); then __fs_r='' __fs_y=''; fi
    return "$__fs_z"
}
# _ready — a connection that can be asked: the one that is there, or a new one. rc as _login's
fv.fmsftp._ready() { if "$__fs_c.IsReady"; then return 0; fi; fv.fmsftp._login; }
# _list PATH — D = the entries of PATH ('' the home folder), D as it was after every rc but 0
fv.fmsftp._list() {
    local __fs_t=$1
    # (declared first: bash of Git drops a CR in `local -a x=("$v")`)
    local -a __fs_a __fs_b
    __fs_a=("$1") __fs_b=("__FV_FS_D_$this")
    if [[ -z $1 ]]; then __fs_t='the home folder'; elif [[ $1 != / ]]; then __fs_t=${1##*/}; fi
    fv.fmsftp._c _enc "$__fs_t" show
    fv.fmsftp._ask "Reading $REPLY" '' List __fs_a __fs_b || return
    __fs_o[at]=${1:-$__fs_y} __fs_r='' __fs_y=''
}

# ---- the members' work --------------------------------------------------------
fv.fmsftp._open() {
    local __fs_s __fs_p __fs_x __fs_z=0
    fv.fmsftp._c _parts "${1-}" || { __fs_r=$REPLY; return 1; }
    fv.fmsftp._server "$__fs_s" || return 1
    "$__fs_c.KeepSecret"
    declare -gA "__FV_FS_O_$this=()"
    for __fs_x in "${__FV_FS_ARRAYS[@]}"; do declare -ga "__FV_FS_D_${this}_$__fs_x=()"; done
    local -n __fs_o=__FV_FS_O_$this
    __fs_o[server]=$__fs_s __fs_o[at]=''
    fv.fmsftp._login || __fs_z=$?
    if (( ! __fs_z )) && [[ -z $__fs_p ]]; then fv.fmsftp._list '' || __fs_z=$?; __fs_p=${__fs_o[at]}; fi
    # (a failed Open gets no Close)
    if (( __fs_z )); then fv.fmsftp._close; return "$__fs_z"; fi
    fv.fmsftp._c _place "$__fs_s" "$__fs_p"
    __fs_r=$REPLY __fs_y=''
}

fv.fmsftp._has() {
    local __fs_p
    local -n __fs_o=__FV_FS_O_$this
    fv.fmsftp._mine "$1"
}

fv.fmsftp._read() {
    local __fs_p __fs_x
    local -n __fs_o=__FV_FS_O_$this
    fv.fmsftp._c _mine "$1" || return 1
    fv.fmsftp._ready || return
    fv.fmsftp._list "$__fs_p" || return
    for __fs_x in name kind size mtime mode ld; do
        local -n __fs_a=__FV_FS_D_${this}_$__fs_x __fs_b=${2}_$__fs_x
        __fs_b=("${__fs_a[@]}")
    done
}

# (a link to a folder is entered by its own name. Any other link: where it leads, for F3; for Enter only when it leads to nothing)
fv.fmsftp._enter() {
    local __fs_p __fs_i
    local -n __fs_o=__FV_FS_O_$this
    fv.fmsftp._mine "$1" || return 1
    if ! [ "$__fs_p" = "${__fs_o[at]}" ]; then __fs_r='this folder has to be read again: Ctrl+R'; return 1; fi
    local -n __fs_n=__FV_FS_D_${this}_name __fs_k=__FV_FS_D_${this}_kind __fs_l=__FV_FS_D_${this}_ld __fs_t=__FV_FS_D_${this}_link
    for __fs_i in "${!__fs_n[@]}"; do
        if ! [ "${__fs_n[__fs_i]}" = "$2" ]; then continue; fi
        if [[ -z ${3-} ]] && { [ "${__fs_k[__fs_i]}" = d ] || [ "${__fs_l[__fs_i]}" = 1 ]; }; then
            fv.fmsftp._place "${__fs_o[server]}" "${__fs_p%/}/$2"
            __fs_r=$REPLY
            return 0
        fi
        if ! [ "${__fs_k[__fs_i]}" = l ] || [[ -z ${3-} ]] && ! [ "${__fs_l[__fs_i]}" = 2 ]; then return 1; fi
        fv.fmsftp._enc "${__fs_t[__fs_i]}" show
        __fs_r="it is a link to $REPLY"
        if [ "${__fs_l[__fs_i]}" = 2 ]; then __fs_r+=', which leads to nothing'; fi
        return 1
    done
    return 1
}

# (by the text: whether the folder above can be read the next Read says)
fv.fmsftp._up() {
    local __fs_p
    local -n __fs_o=__FV_FS_O_$this
    fv.fmsftp._mine "$1" && [[ $__fs_p != / ]] || return 1
    __fs_y=${__fs_p##*/} __fs_p=${__fs_p%/*}
    fv.fmsftp._place "${__fs_o[server]}" "${__fs_p:-/}"
    __fs_r=$REPLY
}

fv.fmsftp._title() {
    local __fs_p
    local -n __fs_o=__FV_FS_O_$this
    fv.fmsftp._mine "$1" || return 1
    fv.fmsftp._enc "$__fs_p" show
    __fs_r=sftp:${__fs_o[server]}:$REPLY
}

fv.fmsftp._can() {
    case $1 in
        view|copyout|count) return 0 ;;
    esac
    __fs_r='files at a server can only be looked at and copied from it yet'
    return 1
}

fv.fmsftp._count() {
    local __fs_p
    local -a __fs_a __fs_b=()
    local -n __fs_o=__FV_FS_O_$this
    fv.fmsftp._c _mine "$1" || return 1
    fv.fmsftp._ready || return
    __fs_a=("$__fs_p" "$2")
    fv.fmsftp._ask "Counting on ${__fs_o[server]##*@}" '' Count __fs_a __fs_b
}

# (NAMES empty: WHY goes by the order of the last Read, so the names of that are asked for)
fv.fmsftp._get() {
    local __fs_p __fs_d=${3%/}
    local -a __fs_a __fs_b __fs_all=()
    local -n __fs_o=__FV_FS_O_$this __fs_v=$2 __fs_u=$4
    __fs_u=()
    fv.fmsftp._c _mine "$1" || return 1
    fv.fmsftp._ready || return
    __fs_a=("$__fs_p" "$2" "$3") __fs_b=("$4") __fs_d=${__fs_d%/*}
    if (( ! ${#__fs_v[@]} )); then
        if ! [ "$__fs_p" = "${__fs_o[at]}" ]; then fv.fmsftp._list "$__fs_p" || return; fi
        local -n __fs_n=__FV_FS_D_${this}_name
        if (( ! ${#__fs_n[@]} )); then return 0; fi
        __fs_all=("${__fs_n[@]}") __fs_a[1]=__fs_all
    fi
    fv.fmsftp._ask "Copying from ${__fs_o[server]##*@}" "${__fs_d:-/}" Get __fs_a __fs_b || return
    __fs_r='' __fs_y=''
}

# (Ctrl+F. Only what was taken is offered again: never what had a password in it)
fv.fmsftp._connect() {
    local __fs_l=$__FV_FS_LAST __fs_s __fs_p
    while :; do
        fv.fm._input 'Connect to [user@]name[:port][:/folder]' 'Server:' __fs_l
        if ! [ "$RESULT" = cmOK ]; then return 2; fi
        __fs_l=${__fs_l#"${__fs_l%%[! ]*}"} __fs_l=${__fs_l%"${__fs_l##*[! ]}"}
        if [[ -z $__fs_l ]]; then return 2; fi
        if ! fv.fmsftp._c _parts "$__fs_l"; then __fs_r=$REPLY
        elif fv.fmsftp._server "$__fs_s"; then
            "$__fs_c.delete"
            __FV_FS_LAST=$__fs_l __fs_r=$__fs_l
            return 0
        fi
        fv.fm._msg 'Cannot connect: %s' "$__fs_r"
        __fs_r=''
    done
}

fv.fmsftp._close() {
    local __fs_x
    "$__fs_c.delete"
    for __fs_x in "${__FV_FS_ARRAYS[@]}"; do unset -v "__FV_FS_D_${this}_$__fs_x"; done
    unset -v "__FV_FS_O_$this"
}

# ---- the members ------------------------------------------------------------
# _answer NAME ARG... — the work of a member, its answer given as kfm wants it. Then what a program started from
# kfm does not get (FV_APP_SHELL_CLOSE): the descriptors of the connection, as they are now
fv.fmsftp._answer() {
    local __fs_r='' __fs_y='' __fs_rc=0 __fs_c=__FV_FS_R_$this
    fv.fmsftp._do "$@" || __fs_rc=$?
    # (TRemote's own table: it has no member that tells them)
    if [[ -n ${__TRM_FD[$__fs_c]-} ]]; then FV_APP_SHELL_CLOSE[$__fs_c]=${__TRM_FD[$__fs_c]}
    else unset -v "FV_APP_SHELL_CLOSE[$__fs_c]"; fi
    REPLY=$__fs_y
    kk._return "$__fs_r"
    return "$__fs_rc"
}
TFmSftp.Open() { fv.fmsftp._answer _open "${1-}"; }
TFmSftp.Has() { fv.fmsftp._answer _c _has "${1-}"; }
TFmSftp.Read() { fv.fmsftp._answer _read "$@"; }
TFmSftp.Enter() { fv.fmsftp._answer _c _enter "$@"; }
TFmSftp.Up() { fv.fmsftp._answer _c _up "${1-}"; }
TFmSftp.Title() { fv.fmsftp._answer _c _title "${1-}"; }
TFmSftp.Can() { fv.fmsftp._answer _can "$@"; }
TFmSftp.Count() { fv.fmsftp._answer _count "$@"; }
TFmSftp.Get() { fv.fmsftp._answer _get "$@"; }
TFmSftp.Connect() { fv.fmsftp._answer _connect; }
TFmSftp.Close() { fv.fmsftp._answer _close; }
build TFmSftp
