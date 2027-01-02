#!/usr/bin/env bash
[[ ${__KK_UNITS[@]@a} == A* ]] || source "${BASH_SOURCE%tremote.sh}../../kbool.sh" || return
kk.unit tremote || return $__kk_unit_rc

# Locale self-heal (decision D6, kcl/README.md 1.6), as every kcl unit has it:
# kk.localeDefault exports LC_CTYPE=C.UTF-8 when none of LC_ALL, LC_CTYPE, LANG
# is set. The unit's own work is done on bytes (tremote._do).
tremote._settings() {
    kk.localeDefault
    return 0
}
kk.settings tremote._settings LC_CTYPE || return

kk.uses kklass_pascal tpath kproc tjob || return
kk.uses tremote.login tremote.get || return

# ---------------------------------------------------------------------------
# tremote: TRemote, one ssh to one server that is kept, and a plain sh at its
# other end that is asked questions. A unit without a screen; nothing is printed.
#
#   TRemote.new R
#   R.Init [USER@]HOST[:PORT]    the server; nothing is started. RESULT = the parts in order
#   R.Connect [ASK]              Start and the first answer. ASK KIND TEXT: a function of the caller's for what ssh asks (below): RESULT =
#                                the answer, rc 1 no. Without it nothing is asked: rc 1
#   R.List PATH PREFIX           the folder PATH ('' the home folder) into PREFIX_name _kind _size _mtime _mode _ld
#                                _link; RESULT = how many, REPLY = the folder's true path
#   R.Count PATH NAMES           RESULT = `FILES FOLDERS OTHERS BYTES PARTIAL` of these entries and all below
#   R.Get PATH NAMES DIR WHY [ALL]   these entries of PATH (none: all) and all below them into DIR, an empty folder of this computer, each only when it
#                                is known to be whole. WHY[i]: why NAMES[i] is not there; with a `?` in front it is a folder that is
#                                there, and what it lacks. ALL, an array: the names, to which WHY belongs when NAMES is empty. RESULT = how many
#                                have a WHY; REPLY = away: the connection was lost, and what has no WHY is there and whole
#   R.IsReady   R.Close
#   R.KeepSecret                 from now on the last secret that led to a login is remembered, and answers the same question, word
#                                for word, once in each later login; a wrong one is forgotten. Not a code, not for an ssh before 8.7
#   R.ForgetSecret               (Init and Free do that too)
#   R.Limit                      a field: how many seconds these wait for an answer, Get for the next part of it (120)
#
# The same in halves, for a caller with a job of its own (kcl/tjob). WORDS = an array with all that tjob.add takes
# behind the caller's own options: the connection's two fds too. OUT = the file the tool's stdout went to.
#   R.Start
#   R.WaitJob WORDS              tjob.add -o OUT "${WORDS[@]}"; tjob.run
#   R.WaitRead OUT               rc 3: a question of ssh's. RESULT = hostkey, REPLY = HOST, the kind of key and the fingerprint, one a
#                                line; or secret, REPLY = ssh's words
#   R.Answer VALUE               for hostkey `yes`; then WaitJob and WaitRead again. Close instead: nothing is taken or written. (A caller
#                                with set -x shows VALUE itself; Connect never does)
#   R.ListJob PATH WORDS         R.ListRead OUT PREFIX
#   R.CountJob PATH NAMES WORDS  R.CountRead OUT
#   R.GetJob PATH NAMES DIR WORDS   R.GetRead OUT WHY [ALL]   (the job is open, and has a staging folder on the disk of DIR: tjob.stage -p)
#
# rc 1: RESULT = the reason in words, and REPLY = gone (no such folder), denied, away (the connection) or '' (none of
# these); no array is touched. rc 2: a malformed call. After a cancelled job (Esc): IsReady or
# Close ends the connection; whatever else is asked then does that too, and says away.
#
# The connection (kcl/docs/dev/fm/sftp/PLAN.md 3.2; the F.. are its facts). Strictly in turns: a question is a line for
# the sh there, out of a file; an answer is `KFM NUMBER STATUS LENGTH`, LF, so many bytes, the last of them LF and NUMBER
# again (a program of the login's may write in between: they would be cut off then); the tool says `more`, and
# only then comes the next question. NUMBER is the question's. This shell itself neither reads nor writes the
# connection: a write to an ssh that has gone would end it, a full pipe would stop it. From the words of a job to
# its answer, read whole, the object is busy; what is not as it has to be ends the connection (_end), and nothing
# is asked a second time.
#
# The fields: _st '' none, new started, asks, busy, ready; _ask what was asked last, _num its number, _path its folder, to
# be shown; _in _out the fds, _pid the ssh, _own the shell that started it, _there the pid of the sh at the other
# end; _dir the private folder, _wf _wp its watchdog's pipe and pid. In it: q the question, a the answer of a job
# of this unit's own, err ssh's words, ask-N the login's (tremote.login.sh: _at it; _q _qt _fifo the question that is
# open; _had those for a secret so far; _yes the host keys taken; _more a secret was given, the same ssh goes on).
# `__trm_*` and `__TRM_*` are the unit's own names.
# ---------------------------------------------------------------------------
class TRemote
    public
        var Limit
        constructor Create
        destructor Destroy
        nofields func Init
        nofields func Start
        nofields proc IsReady
        nofields func WaitJob
        nofields func WaitRead
        nofields func Answer
        nofields func ListJob
        nofields func ListRead
        nofields func CountJob
        nofields func CountRead
        nofields func GetJob
        nofields func GetRead
        nofields func Connect
        nofields func List
        nofields func Count
        nofields func Get
        nofields proc Close
        nofields proc KeepSecret
        nofields proc ForgetSecret
    private
        var _host
        var _user
        var _port
        var _st
        var _ask
        var _num
        var _path
        var _in
        var _out
        var _pid
        var _own
        var _there
        var _dir
        var _wf
        var _wp
        var _at
        var _q
        var _qt
        var _fifo
        var _had
        var _yes
        var _more
end
TRemote.Create() { Limit=120; }
TRemote.Destroy() { tremote._do _close; tremote._do _forgetSecret; unset -v '__TRM_FD[$__inst__]' "__TRM_SEC[$__inst__ on]"; }
TRemote.Init() { tremote._call _init "$@"; }
TRemote.Start() { tremote._call _start "$@"; }
TRemote.IsReady() { tremote._do _isReady; }
TRemote.WaitJob() { tremote._call _waitJob "$@"; }
TRemote.WaitRead() { tremote._call _waitRead "$@"; }
TRemote.Answer() { tremote._call _answer "$@"; }
TRemote.KeepSecret() { tremote._do _keepSecret; }
TRemote.ForgetSecret() { tremote._do _forgetSecret; }
TRemote.ListJob() { tremote._call _listJob "$@"; }
TRemote.ListRead() { tremote._call _listRead "$@"; }
TRemote.CountJob() { tremote._call _countJob "$@"; }
TRemote.CountRead() { tremote._call _countRead "$@"; }
TRemote.GetJob() { tremote._call _getJob "$@"; }
TRemote.GetRead() { tremote._call _getRead "$@"; }
TRemote.Connect() { tremote._connect "$@"; }
TRemote.List() { tremote._call _list "$@"; }
TRemote.Count() { tremote._call _count "$@"; }
TRemote.Get() { tremote._call _get "$@"; }
TRemote.Close() { tremote._do _close; }

build TRemote || return

# __TRM_N the counter of names; __TRM_FD[OBJECT] its open fds; __TRM_SSH the ssh found: key, path, old (1: before
# 8.7, it does not know three of the fixed options), log (its LogLevel: at ERROR that of Windows does not say why it
# could not connect); __TRM_MAX how many entries a listing may have: 1 KB of memory each while it is read
declare -g __TRM_N
: "${__TRM_N:=0}"
declare -gA __TRM_FD __TRM_SSH
__TRM_FD+=() __TRM_SSH+=()
declare -g __TRM_MAX=500000
declare -ga __TRM_ARRAYS=(name kind size mtime mode ld link)
declare -g __TRM_AZ=ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789

# ---- the other end ----------------------------------------------------------
# What the sh there is given first (dash, bash, busybox, the sh of macOS and FreeBSD). Its stdin is the client's lines, its
# fd 4 the answers. (No copy of that stdin: bash 3.2, the sh of macOS, frees its buffer twice then, and aborts)
#   kfm_do N FUNC ARGS  a question. FUNC is a child and answers by itself, while this shell waits for the client's
#                 line (F24): at the end of the connection all of the session's process group is ended, where
#                 this shell leads it (sshd gives it one), else the child alone
#   kfm_cd        STATUS 1 no such folder, 2 may not be entered, 4 no folder; '' the home folder
#   kfm_line TEXT L = `=TEXT`, or `#` and its bytes in hex when there is an LF in it
#   kfm_grp NAMES of a listing: K what a link is (`-` none, 0 a file, 1 a folder, 2 nothing), S stat's rows, T where
#                 links lead, M the names, g the indexes of `.`, `..` and of what has vanished since the
#                 names were read. A group that stat fails for goes name by name; a name that is there and has no
#                 stat (a mount that is broken) has the row `0   `. Which of the two it is takes a look at the whole
#                 folder: after 20 of them a name counts as there, so that none is ever missing
#   kfm_ls PATH   STATUS 0: the line `ENTRIES WITHOUT-A-DOT LINKS HOW BYTES-OF-THE-NAMES [INDEX...]`, the names with a `/` behind each,
#                 LF, K, S, T (a line an entry each; K and T only when there are links), the path's line. STATUS 2 may not be read, 3 there is no stat
#   kfm_count PATH [NAME...]   the line of CountRead
# Names go to the tools in groups of 400. First its own variables are unset: one that the login exports would be in the
# environment of every stat, with all the names in it; and what a bash there would take for other names than we expect
IFS= read -r -d '' __TRM_SH <<'REMOTE' || :
LC_ALL=C; export LC_ALL; exec 4>&1 2>/dev/null
unset CDPATH GLOBIGNORE GLOBSORT kfm_nl kfm_g kfm_a kfm_f kfm_n K L M S T c d e f g h i j k l m n p q r s t w x
if [ -n "${BASH_VERSION-}" ]; then shopt -u dotglob nullglob failglob; fi
kfm_nl="
"
kfm_g= i=0; while [ $i -lt 400 ]; do i=$((i+1)); kfm_g="$kfm_g \"\${$i}\""; done
if stat -c %f / >/dev/null </dev/null; then kfm_a=-c kfm_f="%f %a %s %Y"
elif stat -f %z / >/dev/null </dev/null; then kfm_a=-f kfm_f="%Xp %Mp%03Lp %z %m"; else kfm_a=; fi
kfm_out() { printf "KFM %s %s %s\n%s\n%s" "$kfm_n" "$1" "$((${#2}+1+${#kfm_n}))" "$2" "$kfm_n" >&4; }
kfm_do() {
    kfm_n=$1; shift
    { ( "$@" ) || kfm_out 9 ""; } </dev/null >/dev/null & c=$!
    read -r l && [ "$l" = more ] || { trap "" TERM; { [ "$$" -gt 1 ] && kill -TERM "-$$"; } || kill "$c"; exit; }
    wait "$c"
}
kfm_hello() { echo >&4; kfm_out 0 "$$"; }
kfm_st() { stat "$kfm_a" "$kfm_f" -- "$@"; }
kfm_cd() {
    [ -n "$1" ] || set -- "${HOME:-/}"
    cd -P "$1" && return
    if [ -d "$1" ]; then kfm_out 2 ""; elif [ -e "$1" ] || [ -L "$1" ]; then kfm_out 4 ""
    else
        p=$1; while p=${p%/*}; [ -n "$p" ] && ! [ -d "$p" ]; do :; done
        if [ -x "${p:-/}" ]; then kfm_out 1 ""; else kfm_out 2 ""; fi
    fi
    return 1
}
kfm_some() { [ $# -gt 1 ] || { [ $# = 1 ] && { [ -e "$1" ] || [ -L "$1" ]; }; }; }
kfm_has() { set +f; for h in * .*; do [ "$h" = "$1" ] && { set -f; return 0; }; done; set -f; return 1; }
kfm_line() { case $1 in *"$kfm_nl"*) L="#$(printf %s "$1" | od -An -v -tx1 | tr -d " \n")" ;; *) L="=$1" ;; esac; }
kfm_args() { c=$#; }
kfm_grp() {
    # (`-` is the stdin for a stat)
    case $kfm_nl$*$kfm_nl in *"$kfm_nl-$kfm_nl"*) s= ;; *) s=$(kfm_st "$@") || s= ;; esac
    if [ -n "$s" ]; then s=$s$kfm_nl
    else
        s= j=$i
        for f do
            if [ -e "$f" ] || [ -L "$f" ] && r=$(kfm_st "./$f"); then :; else
                r="0   "; q=$((q+1)); if [ $q -le 20 ] && ! kfm_has "$f"; then g="$g $j"; fi
            fi
            s=$s$r$kfm_nl; j=$((j+1))
        done
    fi
    k= m=
    for f do
        shift; m=$m$f/
        case $f in .|..) g="$g $i" ;; esac
        i=$((i+1))
        if [ ! -L "$f" ]; then k=$k-$kfm_nl; continue; fi
        if [ -d "$f" ]; then k=${k}1$kfm_nl; elif [ -e "$f" ]; then k=${k}0$kfm_nl; else k=${k}2$kfm_nl; fi
        set -- "$@" "$f"
    done
    w=$((w+$#))
    if [ $# != 0 ]; then
        l=$(readlink -- "$@" && echo .) || l=
        case $l in "$kfm_nl"*|*"$kfm_nl$kfm_nl"*) l= ;; esac
        l=${l%"$kfm_nl".}; kfm_args $l
        if [ $c = $# ]; then set -- $l
        else for f do shift; l=$(readlink -n -- "$f"; echo .); set -- "$@" "${l%.}"; done; fi
    fi
    t=; for f in $k; do if [ "$f" = - ]; then t="$t=$kfm_nl"; else kfm_line "$1"; shift; t=$t$L$kfm_nl; fi; done
    K=$K$k S=$S$s T=$T$t M=$M$m
}
kfm_ls() {
    kfm_cd "$1" || return 0
    if [ ! -r . ]; then kfm_out 2 ""; return; fi
    if [ -z "$kfm_a" ]; then kfm_out 3 ""; return; fi
    p=$(pwd -P; echo .); kfm_line "${p%??}"; p=$L
    set -- .*; d=; if kfm_some "$@"; then d='.*'; fi
    set -- *; if [ $# != 0 ] && ! kfm_some "$@"; then shift; fi
    n=$#; set -- "$@" $d; e=$#
    if [ $e = 0 ] && ! ls . >/dev/null; then kfm_out 2 ""; return; fi
    K= S= T= M= g= i=0 q=0 w=0 IFS=$kfm_nl; set -f
    while [ $# -gt 400 ]; do eval "kfm_grp $kfm_g"; shift 400; done
    if [ $# != 0 ]; then kfm_grp "$@"; fi
    if [ $w = 0 ]; then K= T=; fi
    kfm_out 0 "$e $n $w $kfm_a ${#M}$g$kfm_nl$M$kfm_nl$K$S$T$p"
}
kfm_find() { find "$@" -exec stat "$kfm_a" "$kfm_f" {} + || echo E; }
kfm_fg() { for f do shift; set -- "$@" "./$f"; done; kfm_find "$@"; }
kfm_all() {
    if [ $# = 0 ]; then kfm_find . ! -name .; return; fi
    while [ $# -gt 400 ]; do eval "kfm_fg $kfm_g"; shift 400; done
    kfm_fg "$@"
}
kfm_count() {
    kfm_cd "$1" || return 0
    shift
    if [ -z "$kfm_a" ] || ! command -v find || ! command -v awk; then kfm_out 3 ""; return; fi
    x=$(kfm_all "$@" | awk 'NF != 4 { p = 1; next } { k = substr($1, 1, 1) } k == "8" { f++; b += $3; next } k == "4" { d++; next } { o++ }
        END { printf "%d %d %d %.0f %d", f, d, o, b, p }')
    kfm_out 0 "$x"
}
REMOTE

# ---- this end's tool --------------------------------------------------------
# A bash of its own in a job of tjob: fd 3 to the ssh, 4 from it; FILE NUMBER [ASK]. The question out of FILE is sent, the
# answer with its first line goes to stdout, then `more`. ASK, a login: ssh may ask something first (tremote.login.sh): `ASK NUMBER`;
# and what it prints first is passed over, 64 KB of it. No answer: `TEXT BYTES LAST-LINE`. Who reads that file looks whether the answer is whole (_got)
declare -g __TRM_TOOL='exec 5>&2 2>/dev/null; trap "" PIPE
IFS= read -r -N 99999999 q < "$1"; printf %s "$q" >&3
if [[ -n ${3-} ]]; then
    e=
    while :; do
        if read -t 0 <&4; then e=1; fi
        if [[ -e $3.ask ]]; then printf "ASK %s\n" "$2"; exit 0; fi
        if [[ -n $e ]]; then break; fi
        sleep 0.05 || exit 1
    done
fi
a= t= l= s=0
while IFS= read -r -n 65600 l <&4; do
    if [[ $l == "KFM $2 "* ]]; then a=1; break; fi
    s=$(( s + ${#l} + 1 )) t=${l:-$t} l=
    if [[ -z ${3-} || $t == "KFM "* ]] || (( s > 65536 )); then break; fi
done
if [[ -z $a ]]; then t=${l:-$t}; printf "TEXT %s %s\n" "$s" "${t:0:200}"; exit 1; fi
n=${l##* }
if [[ -z $n || $n == *[!0123456789]* || ${#n} -gt 8 ]] || (( 10#$n > 67108864 )); then exit 1; fi
printf "%s\n" "$l"
if (( 10#$n )); then head -c "$n" <&4 || exit 1; fi
echo more >&3'

# ---- helpers ----------------------------------------------------------------
# _call NAME ARG... — helper NAME for a member: its rc, RESULT = its __trm_r, REPLY = its __trm_w if it has set that
tremote._call() {
    local __trm_r='' __trm_w __trm_s=0
    unset -v __trm_w
    tremote._do "$@" || __trm_s=$?
    if (( __trm_s == 2 )); then __trm_r=''; fi
    kk._return "$__trm_r"
    if [[ -n ${__trm_w+x} ]]; then REPLY=$__trm_w; fi
    return "$__trm_s"
}
# _do NAME ARG... — helper NAME: bytes (-x: mkdir and rm mean the same file by a name), words split at blanks, no
# nocasematch (put back after it), none of the caller's -a -e -f -u -C -E -T. The object's data: __trm_D
tremote._do() {
    if [[ a == A ]]; then
        shopt -u nocasematch
        tremote._do "$@"
        set -- "$?"
        shopt -s nocasematch
        return "$1"
    fi
    local - IFS=$' \t\n' RESULT='' REPLY=''
    set +aefuCET +o posix
    [[ ${LC_ALL[@]@a} == *r* ]] || local -x LC_ALL=C
    local -n __trm_D=${__inst__}_data
    "tremote.$1" "${@:2}"
}
# _no WORD REASON — rc 1 with both
tremote._no() { __trm_w=$1 __trm_r=$2; return 1; }
# _out NAME — rc 2: NAME is no array of the caller's that takes any text
tremote._out() {
    kk._outName "${1:-0}" __trm_ __TRM_ || return 2
    local -n __trm_o=$1
    [[ ${__trm_o@a} != *[Acilru]* ]] || return 2
}
# _quote TEXT — REPLY = TEXT as a word of a sh
# (a CR by printf: the bash of Git and MSYS2 drops one in what it reads as a script)
tremote._quote() {
    local __trm_q="'\\''"
    REPLY="'${1//\'/"$__trm_q"}'"
    __trm_q="'\"\$(printf \"\\015\")\"'" REPLY=${REPLY//$'\r'/"$__trm_q"}
}
# _bytes TEXT N — rc 0: TEXT has N bytes. (printf's width counts bytes in every locale: a readonly LC_ALL may be a UTF-8 one)
tremote._bytes() {
    local __trm_x __trm_y
    if [[ ${LC_ALL[@]@a} != *r* ]]; then (( ${#1} == $2 )); return; fi
    printf -v __trm_x '%*s' "$2" "$1"; printf -v __trm_y '%*s' "$(( $2 + 1 ))" "$1"
    (( ${#__trm_x} == ${#1} && ${#__trm_y} == ${#1} + 1 ))
}
tremote._now() { REPLY=${EPOCHREALTIME//[!0123456789]/}; }
# _gone PID US [GROUP] — rc 0: the process PID has ended (and, GROUP not empty, all of the group that it led), looked at for US at
# most. (Without /proc it may be one that bash has not reaped yet: a subshell that ends makes it do that)
tremote._gone() {
    local __trm_a __trm_b
    tremote._now; __trm_a=$REPLY __trm_b=$REPLY
    while kproc.alive "$1" || { [[ -n ${3-} ]] && kill -0 -- "-$1" 2>/dev/null; }; do
        tremote._now
        if (( REPLY - __trm_a >= $2 || REPLY < __trm_a )); then return 1; fi
        if [[ ! -r /proc/$1/stat ]] && (( REPLY - __trm_b > 100000 )); then ( : ) || :; __trm_b=$REPLY; fi
    done
}

# ---- the ssh ----------------------------------------------------------------
# _ssh — __TRM_SSH tells of the ssh here, KCL_SSH's or the first in PATH; rc 1: REPLY = why there is none. Asked
# once, by -V: that reads no settings and connects to nothing
tremote._ssh() {
    local __trm_x __trm_v
    if [[ -n ${__TRM_SSH[path]-} && ${__TRM_SSH[key]} == "${KCL_SSH-}|$PATH" ]]; then return 0; fi
    __TRM_SSH=()
    __trm_x=$(type -P -- "${KCL_SSH:-ssh}") || :
    if [[ -n $__trm_x ]]; then
        if ! tjob._abs "$__trm_x"; then __trm_x=${PWD%/}/$__trm_x; fi
        __trm_v=$(exec "$__trm_x" -V </dev/null 2>&1) || :
        if [[ $__trm_v =~ OpenSSH_(for_Windows_)?([0-9]{1,3})\.([0-9]{1,3}) ]]; then
            __TRM_SSH=([key]="${KCL_SSH-}|$PATH" [path]=$__trm_x [old]=$(( 10#${BASH_REMATCH[2]} * 1000 + 10#${BASH_REMATCH[3]} < 8007 )))
            if [[ -n ${BASH_REMATCH[1]} ]]; then __TRM_SSH[log]=INFO; else __TRM_SSH[log]=ERROR; fi
            return 0
        fi
        REPLY="$__trm_x is not the ssh of OpenSSH"
    elif [[ -n ${KCL_SSH-} ]]; then REPLY="KCL_SSH names no ssh: $KCL_SSH"
    else
        REPLY='ssh is not on PATH; '
        case $OSTYPE in
            freebsd*|darwin*) REPLY+='it is a part of the system, in /usr/bin' ;;
            linux-musl*) REPLY+='Alpine: apk add openssh-client' ;;
            cygwin*|msys*) REPLY+='MSYS2: pacman -S openssh; Cygwin: the package openssh of its setup; Git-bash: the optional feature "OpenSSH Client" of Windows' ;;
            *) REPLY+='Debian/Ubuntu: apt install openssh-client; Fedora: dnf install openssh-clients' ;;
        esac
    fi
    REPLY=${REPLY//[[:cntrl:]]/?}
    return 1
}
# _spawn FUNC ARGS... — FUNC in the background, from tremote._go on: the caller's __trm_p = its pid, __trm_i the fd to its stdin,
# __trm_o that from its stdout ('' it could not be started). (It must not end before: bash takes the pipes of a coproc that
# has ended away, and their numbers are somebody else's then.) A coproc: pipes, for ssh.exe takes no FIFO for its stdin (F3). Its fds
# are copied and closed, so that bash says nothing at the next one, the caller's or ours; its name is used once (bash
# 5.3 removes the names of one that has ended, whoever has them by then); and it is no job of the caller's, whose
# `wait` would wait for it (as it does for a process substitution, before 5.3)
tremote._spawn() {
    local - __trm_n __trm_x
    # (-m: it would lead a process group already, and setsid would fork)
    set +m
    __TRM_N=$(( __TRM_N + 1 ))
    __trm_n=__TRM_K$__TRM_N __trm_i='' __trm_o=''
    { eval "coproc $__trm_n { IFS= read -r -N 1 REPLY && \"\$@\"; }"; } 2>/dev/null
    __trm_p=$!
    local -n __trm_k=$__trm_n
    { exec {__trm_i}>&${__trm_k[1]} {__trm_o}<&${__trm_k[0]}; } 2>/dev/null
    for __trm_x in ${__trm_k[@]+"${__trm_k[@]}"}; do exec {__trm_x}<&-; done
    unset -n __trm_k
    unset -v "$__trm_n" "${__trm_n}_PID"
    # (no child: `$!` is an older one, the caller's)
    if [[ -z $__trm_i || -z $__trm_o ]]; then __trm_p=''; else disown "$__trm_p" 2>/dev/null || :; fi
}
tremote._go() { if [[ -n $__trm_p ]] && kproc.alive "$__trm_p"; then printf . >&$__trm_i 2>/dev/null || :; fi; }
# _folder — the private folder __trm_D[_dir] made, and its watchdog, if there is none; rc 1: REPLY = why not.
# (umask and -m: as tjob.stage -p)
tremote._folder() {
    local __trm_t=${TMPDIR-} __trm_d __trm_n __trm_p __trm_i __trm_o
    if [[ -n ${__trm_D[_dir]} && -d ${__trm_D[_dir]} && ${__trm_D[_own]} == "$BASHPID" ]] && kproc.alive "${__trm_D[_wp]}"; then return 0; fi
    tremote._close
    if ! tjob._abs "$__trm_t" || ! [[ -d $__trm_t && -w $__trm_t && -x $__trm_t ]]; then __trm_t=/tmp; fi
    for (( __trm_n = 0; __trm_n < 16; __trm_n++ )); do
        REPLY="no folder can be made in $__trm_t"
        __TRM_N=$(( __TRM_N + 1 ))
        __trm_d=${__trm_t%/}/.tremote-$BASHPID-$__TRM_N
        if [[ -e $__trm_d || -L $__trm_d ]]; then continue; fi
        if ( umask 077; exec mkdir -m 700 -- "$__trm_d" ) </dev/null 2>/dev/null && [[ -d $__trm_d && ! -L $__trm_d ]]; then
            tremote._spawn tremote._dog "$__trm_d" "$BASHPID"
            if [[ -z $__trm_i || -z $__trm_o ]]; then command rmdir -- "$__trm_d" 2>/dev/null; return 1; fi
            tremote._go
            exec {__trm_o}<&-
            __trm_D[_dir]=$__trm_d __trm_D[_wf]=$__trm_i __trm_D[_wp]=$__trm_p __trm_D[_own]=$BASHPID
            __TRM_FD[$__inst__]=$__trm_i
            return 0
        fi
        [[ -e $__trm_d || -L $__trm_d ]] || return 1
    done
    return 1
}
# _shut — in a process of its own: every fd of this shell closed; those of the objects by number too, for a system
# where kproc.closeFds finds none. And no secret stays in it
tremote._shut() {
    local __trm_n="${__TRM_FD[*]-}"
    unset -v __TRM_SEC
    kproc.closeFds
    for __trm_n in $__trm_n; do exec {__trm_n}<&-; done
}
# _rm DIR — DIR, a folder of _folder's, removed
tremote._rm() {
    if [[ $1 == /*/.tremote-[0123456789]* || $1 == ?:/*/.tremote-[0123456789]* ]] && [[ -d $1 && ! -L $1 ]]; then rm -rf -- "$1" >/dev/null 2>&1 || :; fi
}
# _born PID — REPLY = when it was started, '' not known. Only in the watchdog: `ps` where there is no /proc
tremote._born() {
    REPLY=''
    if ! kproc.alive "$1"; then return 0; fi
    if kproc.startTime "$1"; then REPLY=$RESULT; elif [[ ! -r /proc/$1/stat ]]; then REPLY=$(exec ps -o lstart= -p "$1") || REPLY=''; fi
}
# _dog DIR OWNER — the watchdog of the shell OWNER: told `PID` of the ssh ('' none), a NUL behind it. At `end`, or
# at the end of its pipe, OWNER gone: an ssh that is still there a second later is ended, if it is that process (its start
# time; the Cygwin family changes that in an exec: then a parent that is OWNER or 1), what it has left behind too (_asked), and DIR removed
tremote._dog() {
    trap - ERR DEBUG RETURN
    trap '' INT TERM HUP QUIT TSTP WINCH PIPE
    exec 1>/dev/null 2>/dev/null
    tremote._shut
    cd / || :
    local __trm_p='' __trm_t='' __trm_l __trm_i
    while IFS= read -r -d '' __trm_l && [[ $__trm_l != end ]]; do tremote._born "$__trm_l"; __trm_p=$__trm_l __trm_t=$REPLY; done
    for (( __trm_i = 0; __trm_i < 20; __trm_i++ )); do
        if [[ -z $__trm_p ]] || tremote._gone "$__trm_p" 0 group; then break; fi
        if ! kproc.alive "$__trm_p"; then tremote._kill KILL "$__trm_p"
        elif (( __trm_i >= 10 )); then
            tremote._born "$__trm_p"
            if [[ -z $__trm_t || $REPLY != "$__trm_t" ]]; then
                kproc.parent "$__trm_p" || break
                [[ $RESULT == 1 || $RESULT == "$2" ]] || break
            fi
            if (( __trm_i < 13 )); then tremote._kill TERM "$__trm_p"; else tremote._kill KILL "$__trm_p"; fi
        fi
        sleep 0.1 || break
    done
    shopt -u failglob
    for __trm_l in "$1"/ask-*; do if [[ $__trm_l != *.s-* ]]; then tremote._rmf "$__trm_l"; fi; done
    tremote._asked "$1/ask-"
    tremote._rm "$1"
    exit 0
}
# _kill SIGNAL PID — to an ssh of ours and to all that it has started, a ProxyCommand, a jump host's ssh: it leads a session, so a
# group. (Of one that has gone the group alone is left, and as long as there is one nobody else gets its number)
tremote._kill() {
    kill -s "$1" -- "-$2" 2>/dev/null || :
    if kproc.alive "$2"; then kill -s "$1" "$2" 2>/dev/null || :; fi
}
# _child WORDS... — in the coproc: the ssh, at / (a folder in use cannot be removed on Windows)
tremote._child() {
    trap - ERR DEBUG RETURN
    exec 2>|"${__trm_D[_dir]}/err" || exit 1
    tremote._shut
    cd / || :
    tremote._askEnv
    exec "$@"
    exit 127
}
# _start — the member. The caller's __trm_b not empty: nobody is there to be asked
tremote._start() {
    local __trm_i __trm_o __trm_x __trm_p __trm_m=no __trm_k=ask __trm_t=600
    local -a __trm_c=()
    if (( $# )); then return 2; fi
    if [[ -z ${__trm_D[_host]} ]]; then tremote._no '' 'no server: Init comes first'; return; fi
    # (what was taken a moment ago is for the ssh that comes of an Answer)
    if [[ ${__trm_D[_st]} != asks ]]; then __trm_D[_yes]=''; fi
    tremote._end
    tremote._ssh && tremote._folder || { tremote._no '' "$REPLY"; return; }
    # (ssh's time runs while a jump host's ssh waits for the user's answer: a short one would end that login)
    if [[ -n ${__trm_b-} ]]; then __trm_m=yes __trm_k=yes __trm_t=20; fi
    if ! tremote._login "${__trm_b-}"; then tremote._loginOver; tremote._no '' "${__trm_D[_dir]} cannot be written"; return; fi
    tjob._session
    __trm_c=("${__TJ_SES[@]:1}" "${__TRM_SSH[path]}" -T)
    for __trm_x in "BatchMode=$__trm_m" "StrictHostKeyChecking=$__trm_k" NumberOfPasswordPrompts=1 ServerAliveInterval=15 ServerAliveCountMax=3 "ConnectTimeout=$__trm_t" "LogLevel=${__TRM_SSH[log]}" \
        RemoteCommand=none PermitLocalCommand=no ControlMaster=no ControlPath=none ForwardAgent=no ForwardX11=no \
        ClearAllForwardings=yes Tunnel=no EscapeChar=none StdinNull=no SessionType=default ForkAfterAuthentication=no; do
        if (( __TRM_SSH[old] )) && [[ $__trm_x == StdinNull=* || $__trm_x == SessionType=* || $__trm_x == ForkAfter* ]]; then continue; fi
        __trm_c+=(-o "$__trm_x")
    done
    if [[ -n ${__trm_D[_user]} ]]; then __trm_c+=(-l "${__trm_D[_user]}"); fi
    if [[ -n ${__trm_D[_port]} ]]; then __trm_c+=(-p "${__trm_D[_port]}"); fi
    __trm_c+=(-- "${__trm_D[_host]}" 'exec sh')
    # (the last one's words go: this one may not get as far as its own file)
    { : >| "${__trm_D[_dir]}/err"; } 2>/dev/null || :
    tremote._spawn tremote._child "${__trm_c[@]}"
    __trm_D[_in]=$__trm_i __trm_D[_out]=$__trm_o __trm_D[_pid]=$__trm_p
    __TRM_FD[$__inst__]="${__trm_D[_wf]} $__trm_i $__trm_o"
    tremote._tell "$__trm_p"
    if [[ -z $__trm_i || -z $__trm_o ]]; then tremote._end; tremote._no '' 'ssh could not be started'; return; fi
    tremote._go
    __trm_D[_st]=new
    # (a number that no login text can know)
    __trm_D[_num]=$(( ${SRANDOM:-$RANDOM$RANDOM} % 1000000000 + 1 ))
}
# _tell PID — the watchdog told; only while it runs: a write to one that has gone would end this shell
tremote._tell() { if kproc.alive "${__trm_D[_wp]}"; then printf '%s\0' "$1" >&${__trm_D[_wf]} 2>/dev/null || :; fi; }
# _mine PID — rc 0: it is this shell's child (by `ps` where there is no /proc)
tremote._mine() {
    local __trm_x=$BASHPID __trm_y=0
    kproc.isChild "$1" || __trm_y=$?
    if (( __trm_y != 3 )); then return "$__trm_y"; fi
    __trm_y=$(exec ps -o ppid= -p "$1" 2>/dev/null) || return 1
    [[ ${__trm_y//[!0123456789]/} == "$__trm_x" ]]
}
# _end — the connection ended, if there is one: its pipe closed, a second for it to go by itself (the sh there ends what
# it runs, then itself), then ssh killed, by its number and while it is this shell's child: at once in the middle of a login,
# for it may wait for an answer. And what it has started and left behind. In a subshell only the subshell's copies are closed
tremote._end() {
    local __trm_p=${__trm_D[_pid]} __trm_x REPLY='' __trm_n='' __trm_a=${__trm_D[_at]}
    if [[ ${__trm_D[_st]} == new || ${__trm_D[_st]} == asks || ${__trm_D[_st]} == busy && ${__trm_D[_ask]} == wait ]]; then __trm_n=1; fi
    for __trm_x in ${__trm_D[_in]} ${__trm_D[_out]}; do exec {__trm_x}<&-; done
    __trm_D[_st]='' __trm_D[_ask]='' __trm_D[_in]='' __trm_D[_out]='' __trm_D[_pid]='' __trm_D[_there]=''
    __TRM_FD[$__inst__]=${__trm_D[_wf]}
    if [[ -n ${__trm_D[_own]} && ${__trm_D[_own]} != "$BASHPID" ]]; then return 0; fi
    tremote._loginOver
    if [[ -z $__trm_p ]]; then return 0; fi
    if [[ -z $__trm_n ]]; then tremote._gone "$__trm_p" 1000000 || :; fi
    for __trm_x in TERM KILL KILL KILL KILL KILL; do
        if tremote._gone "$__trm_p" 0 group; then break; fi
        if ! kproc.alive "$__trm_p" || tremote._mine "$__trm_p"; then tremote._kill "$__trm_x" "$__trm_p"; fi
        # (again: a signal can be lost in an exec, kproc.sh)
        if tremote._gone "$__trm_p" 200000 group; then break; fi
    done
    tremote._tell ''
    if [[ -n $__trm_a ]]; then tremote._asked "$__trm_a"; fi
    return 0
}
# _close — and the folder, by its watchdog, waited for; by this shell if that one was killed
tremote._close() {
    local __trm_x=${__trm_D[_wf]} __trm_d=${__trm_D[_dir]}
    tremote._end
    # (told, not only closed: a program of the caller's in the background may hold the pipe)
    if [[ -n $__trm_x ]]; then if [[ ${__trm_D[_own]} == "$BASHPID" ]]; then tremote._tell end; fi; exec {__trm_x}>&-; fi
    __TRM_FD[$__inst__]=''
    if [[ -n $__trm_d && ${__trm_D[_own]} == "$BASHPID" ]]; then
        tremote._gone "${__trm_D[_wp]}" 3000000 || :
        tremote._rm "$__trm_d"
    fi
    __trm_D[_wf]='' __trm_D[_wp]='' __trm_D[_dir]='' __trm_D[_own]=''
}

# ---- questions and answers --------------------------------------------------
# _may STATE — rc 0: the object is in this state (ready, new), so a question may be asked; else rc 1, the
# reason, and a busy one is ended. Another process's connection (a subshell) is left alone: two that ask would get
# each other's answers
tremote._may() {
    local __trm_h=${__trm_D[_host]}
    if [[ -n ${__trm_D[_st]} && ${__trm_D[_own]} != "$BASHPID" ]]; then tremote._no away "the connection to $__trm_h is another process's"; return; fi
    if [[ ${__trm_D[_st]} == "$1" ]] && { [[ $1 == new ]] || kproc.alive "${__trm_D[_pid]}"; }; then return 0; fi
    tremote._end
    tremote._no away "there is no connection to ${__trm_h:-a server}"
}
tremote._isReady() {
    # (new, asks: the first answer is still to come)
    if [[ -z ${__trm_D[_st]} || ${__trm_D[_st]} == new || ${__trm_D[_st]} == asks ]]; then return 1; fi
    # (a job runs, maybe the one with the question: it is not cut off by being looked at)
    if [[ ${__trm_D[_st]} == busy ]] && tjob.isRunning; then return 1; fi
    tremote._may ready
}
# _ask WORDS WHAT TEXT FUNC ARGS... — the array WORDS = the words of the tool for the question FUNC ARGS, TEXT before it
tremote._ask() {
    local __trm_q=${__trm_D[_dir]}/q __trm_x __trm_t=$3
    __trm_D[_num]=$(( __trm_D[_num] + 1 ))
    __trm_t+="kfm_do ${__trm_D[_num]} $4"
    for __trm_x in "${@:5}"; do tremote._quote "$__trm_x"; __trm_t+=" $REPLY"; done
    if ! { printf '%s\n' "$__trm_t" >| "$__trm_q"; } 2>/dev/null; then tremote._no '' "$__trm_q cannot be written"; return; fi
    tremote._words "$1" "$2"
}
# _words WORDS WHAT — the words of the tool, for the question in the file q; the object is busy
tremote._words() {
    local -n __trm_o=$1
    local __trm_b=bash
    if tjob._abs "${BASH-}" && tjob._word "$BASH"; then __trm_b=$BASH; fi
    __trm_o=(-i -f "${__trm_D[_in]}" -f "${__trm_D[_out]}" -- "$__trm_b" -p -c "$__TRM_TOOL" tremote "${__trm_D[_dir]}/q" "${__trm_D[_num]}")
    if [[ $2 == wait ]]; then __trm_o+=("${__trm_D[_at]}"); fi
    __trm_D[_st]=busy __trm_D[_ask]=$2
    __trm_r=${#__trm_o[@]}
}
# _got WHAT OUT — rc 0: the file OUT holds the answer to the question WHAT, whole and with its number: the caller's
# __trm_s = its STATUS, __trm_x = LENGTH bytes. The object is ready then. rc 1: it does not
tremote._got() {
    local __trm_f='' __trm_h __trm_m=$'\n'${__trm_D[_num]}
    if [[ ${__trm_D[_st]} != busy || ${__trm_D[_ask]} != "$1" || ! -f $2 ]]; then return 1; fi
    # (-N: in blocks; mapfile and -d '' take a byte a system call on Windows, 0.6 s for 10 000 entries. A NUL is
    # dropped: then it is too short)
    { IFS= read -r -N 67200000 __trm_f < "$2"; } 2>/dev/null || :
    __trm_h=${__trm_f%%$'\n'*}
    if ! [[ $__trm_h =~ ^KFM\ ([0-9]+)\ ([0-9]{1,3})\ ([0-9]{1,8})$ ]] || [[ ${BASH_REMATCH[1]} != "${__trm_D[_num]}" ]]; then return 1; fi
    __trm_s=${BASH_REMATCH[2]}
    tremote._bytes "$__trm_f" "$(( ${#__trm_h} + 1 + 10#${BASH_REMATCH[3]} ))" || return 1
    __trm_x=${__trm_f:${#__trm_h} + 1}
    if [[ ${__trm_x: -${#__trm_m}} != "$__trm_m" ]]; then return 1; fi
    __trm_x=${__trm_x:0:${#__trm_x} - ${#__trm_m}}
    __trm_D[_st]=ready
}
# _lost — rc 1: an answer that is none; the connection is ended
tremote._lost() {
    tremote._why ''
    tremote._end
    tremote._no away "the connection to ${__trm_D[_host]} is lost${REPLY:+: $REPLY}"
}
# _why TEXT — REPLY = the last line that ssh has said, else of TEXT; __trm_e = all it has said, the last 16 KB of it: a server
# can make ssh say any amount
tremote._why() {
    local -a __trm_l=()
    local __trm_x IFS=$'\n'
    __trm_e=''
    { __trm_e=$(tail -c 16384 "${__trm_D[_dir]}/err" </dev/null); } 2>/dev/null || :
    mapfile -t __trm_l <<< "$__trm_e"
    REPLY=$1
    for __trm_x in ${__trm_l[@]+"${__trm_l[@]}"}; do __trm_x=${__trm_x%$'\r'}; if [[ -n $__trm_x ]]; then REPLY=$__trm_x; fi; done
    REPLY=${REPLY//[[:cntrl:]]/?}
}
# _status S — rc 1: what the STATUS S of an answer means for the folder that was asked for
tremote._status() {
    local __trm_p="${__trm_D[_path]:-the home folder} on ${__trm_D[_host]}"
    case $1 in
        1) tremote._no gone "no such folder: $__trm_p" ;;
        2) tremote._no denied "no right to read $__trm_p" ;;
        3) tremote._no '' "${__trm_D[_host]} has no stat, find or awk that can be used" ;;
        4) tremote._no gone "no folder: $__trm_p" ;;
        *) tremote._no '' "the other end could not read $__trm_p" ;;
    esac
}
# _run — the words __trm_W as a job of this unit's own, its stdout in the folder's file a; after Limit seconds
# the job is cancelled. rc 1: the reason, the connection ended
tremote._run() {
    local __trm_m=120 __trm_t __trm_l='' __trm_f=${__trm_D[_dir]}/a
    kk.isInt "${__trm_D[Limit]}" __trm_m && (( __trm_m > 0 && __trm_m < 1000000000 )) || __trm_m=120
    tremote._now; __trm_t=$REPLY
    { : >| "$__trm_f"; } 2>/dev/null || :
    tjob.new -m tremote && tjob.onWait tremote._tick && tjob.add -o "$__trm_f" "${__trm_W[@]}" && tjob.run || :
    tjob.end || :
    if [[ -z $__trm_l ]]; then return 0; fi
    tremote._end
    tremote._no away "${__trm_D[_host]} has not answered for $__trm_m s"
}
tremote._tick() {
    while tjob.isRunning; do
        tjob.poll 1
        tremote._now
        if tjob.isRunning && (( REPLY - __trm_t >= __trm_m * 1000000 || REPLY < __trm_t )); then __trm_l=1; tjob.cancel; fi
    done
}
# _alone — rc 1: a job is open, so there can be none of this unit's own
tremote._alone() { ! tjob.isOpen || tremote._no '' 'a job of tjob is open: take the Job and Read members'; }

# ---- the members ------------------------------------------------------------
tremote._init() {
    local __trm_u='' __trm_h=${1-} __trm_p=''
    if (( $# != 1 )); then return 2; fi
    if [[ $__trm_h == *@* ]]; then
        __trm_u=${__trm_h%@*} __trm_h=${__trm_h##*@}
        if [[ $__trm_u == *:* ]]; then tremote._no '' 'no password here: this name is kept and shown; ssh asks for it, or takes a key'; return; fi
        if [[ -z $__trm_u || $__trm_u == -* || $__trm_u == *[!"$__TRM_AZ"._+@=-]* ]]; then tremote._no '' 'this user name cannot be used'; return; fi
    fi
    if [[ $__trm_h == '['*']'* ]]; then
        __trm_p=${__trm_h#*']'} __trm_h=${__trm_h%%']'*}
        __trm_h=${__trm_h#'['}
        if [[ $__trm_h != *:* || $__trm_h == *[!0123456789abcdefABCDEF:.]* ]]; then tremote._no '' 'no address in the brackets'; return; fi
        if [[ -n $__trm_p && $__trm_p != :* ]]; then tremote._no '' 'only :PORT can stand behind the brackets'; return; fi
    else
        if [[ $__trm_h == *:*:* ]]; then tremote._no '' 'an address with colons goes into brackets: [::1]'; return; fi
        if [[ $__trm_h == *:* ]]; then __trm_p=:${__trm_h#*:} __trm_h=${__trm_h%%:*}; fi
        if [[ -z $__trm_h || $__trm_h == -* || $__trm_h == *[!"$__TRM_AZ"._-]* ]]; then tremote._no '' 'this host name cannot be used'; return; fi
    fi
    if [[ -n $__trm_p ]]; then
        __trm_p=${__trm_p#:}
        if [[ -z $__trm_p || $__trm_p == *[!0123456789]* || ${#__trm_p} -gt 5 ]] || (( 10#$__trm_p < 1 || 10#$__trm_p > 65535 )); then tremote._no '' 'the port is a number from 1 to 65535'; return; fi
        __trm_p=$(( 10#$__trm_p ))
    fi
    tremote._end
    tremote._forgetSecret
    __trm_D[_host]=$__trm_h __trm_D[_user]=$__trm_u __trm_D[_port]=$__trm_p
    if [[ $__trm_h == *:* ]]; then __trm_h="[$__trm_h]"; fi
    __trm_r=${__trm_u:+$__trm_u@}$__trm_h${__trm_p:+:$__trm_p}
}
tremote._waitJob() {
    if (( $# != 1 )) || ! tremote._out "$1"; then return 2; fi
    tremote._may new && tremote._hello "$1"
}
tremote._waitRead() {
    local __trm_s='' __trm_x='' __trm_e='' __trm_h=${__trm_D[_host]} __trm_l='' __trm_t=''
    if (( $# != 1 )) || [[ -z $1 ]]; then return 2; fi
    if [[ -n ${__trm_D[_st]} && ${__trm_D[_own]} != "$BASHPID" ]]; then tremote._may ready; return; fi
    if tremote._got wait "$1" && [[ $__trm_s == 0 && -n $__trm_x && $__trm_x != *[!0123456789]* ]]; then __trm_D[_there]=$__trm_x; tremote._welcome; return 0; fi
    if [[ ${__trm_D[_ask]} == wait && -f $1 ]]; then { IFS= read -r -N 300 __trm_t < "$1"; } 2>/dev/null || :; __trm_t=${__trm_t%%$'\n'*}; fi
    if [[ ${__trm_D[_st]} == busy && $__trm_t == "ASK ${__trm_D[_num]}" ]]; then tremote._question; return; fi
    if [[ $__trm_t =~ ^TEXT\ ([0123456789]{1,8})\  ]]; then __trm_l=${BASH_REMATCH[1]} __trm_t=${__trm_t#TEXT * }; else __trm_t=''; fi
    tremote._why "$__trm_t"
    tremote._end
    if tremote._whyNot; then tremote._no away "$__trm_x ($REPLY)"; return; fi
    case $__trm_e in
        *'Could not resolve'*|*'not known'*) __trm_x="there is no host $__trm_h" ;;
        *'Connection refused'*) __trm_x="$__trm_h takes no ssh connections there" ;;
        *'timed out'*) __trm_x="$__trm_h does not answer" ;;
        *'o route to host'*|*'unreachable'*) __trm_x="there is no way to $__trm_h" ;;
        *'Permission denied'*|*'Too many authentication failures'*) __trm_x="$__trm_h has refused the login" ;;
        '') if (( 10#${__trm_l:-0} > 65536 )); then __trm_x="$__trm_h sends more than 64 KB of text before its shell is there" REPLY=''
            else __trm_x="$__trm_h has no shell for this login"; fi ;;
        *) __trm_x="no connection to $__trm_h" ;;
    esac
    tremote._no away "$__trm_x${REPLY:+ ($REPLY)}"
}
# _path PATH — rc 2: neither absolute nor empty
tremote._path() {
    [[ -z $1 || $1 == /* ]] || return 2
    __trm_D[_path]=${1//[[:cntrl:]]/?}
}
tremote._listJob() {
    if (( $# != 2 )) || ! tremote._out "$2" || ! tremote._path "$1"; then return 2; fi
    tremote._may ready && tremote._ask "$2" list '' kfm_ls "$1"
}
# _unhex HEX — REPLY = the bytes; rc 1: it is none of kfm_line's. (16 KB: no system has a path of half that length)
tremote._unhex() {
    local __trm_i __trm_y=''
    if (( ${#1} % 2 || ${#1} > 16384 )) || [[ $1 == *[!0123456789abcdef]* ]]; then return 1; fi
    for (( __trm_i = 0; __trm_i < ${#1}; __trm_i += 2 )); do
        if [[ ${1:__trm_i:2} == 00 ]]; then return 1; fi
        __trm_y+="\\x${1:__trm_i:2}"
    done
    printf -v REPLY %b "$__trm_y"
}
# _many TEXT CHAR N — rc 1: CHAR (as tr writes it) is not N times in TEXT. Only for a long one, which would fill the memory
# when it is cut into words; of any other the words are counted
tremote._many() {
    local __trm_c
    if (( ${#1} <= 1048576 )); then return 0; fi
    __trm_c=$(printf %s "$1" | env LC_ALL=C tr -cd "$2" | wc -c) || return 1
    (( 10#0${__trm_c//[!0123456789]/} == $3 ))
}
# (whole arrays at a time: no command of bash's for each entry, but for what is rare)
tremote._listRead() {
    local __trm_s='' __trm_x='' __trm_e='' __trm_i __trm_j __trm_n=0 __trm_m=0 __trm_a __trm_c __trm_d
    local -A __trm_h=()
    local -a __trm_1=() __trm_2=() __trm_3=() __trm_k=() __trm_s4=() __trm_t=() __trm_f=()
    if (( $# != 2 )) || [[ -z $1 ]] || ! kk._outName "${2:-0}" __trm_ __TRM_; then return 2; fi
    for __trm_a in "${__TRM_ARRAYS[@]}"; do tremote._out "${2}_$__trm_a" || return 2; done
    if [[ -n ${__trm_D[_st]} && ${__trm_D[_own]} != "$BASHPID" ]]; then tremote._may ready; return; fi
    if ! tremote._got list "$1"; then tremote._lost; return; fi
    if (( 10#$__trm_s )); then tremote._status "$__trm_s"; return; fi
    __trm_a=${__trm_x%%$'\n'*} __trm_n=${__trm_a%% *}
    if [[ -z $__trm_n || $__trm_n == *[!0123456789]* || ${#__trm_n} -gt 8 || $__trm_a == *[!0123456789cf\ -]* ]]; then tremote._lost; return; fi
    __trm_n=$(( 10#$__trm_n ))
    if (( __trm_n > __TRM_MAX )); then tremote._no '' "more than $__TRM_MAX entries: ${__trm_D[_path]:-the home folder} on ${__trm_D[_host]}"; return; fi
    set -f
    if (( ${#__trm_a} <= 9 * __trm_n + 60 )); then __trm_2=($__trm_a); fi
    __trm_d=${__trm_2[*]:0:5}
    if ! [[ $__trm_d =~ ^[0-9]{1,8}\ [0-9]{1,8}\ [0-9]{1,8}\ -[cf]\ [0-9]{1,8}$ && "${__trm_2[*]:5}" != *[!0123456789\ ]* && $__trm_a != *[0-9][0-9][0-9][0-9][0-9][0-9][0-9][0-9][0-9]* ]]; then
        tremote._lost; return
    fi
    __trm_m=$(( 10#${__trm_2[1]} )) __trm_c=$__trm_n
    if (( 10#${__trm_2[2]} )); then __trm_c=$(( 3 * __trm_n )); fi
    # the names: __trm_e (printf counts bytes in every locale); what is behind them: a line each, the folder's path the last
    __trm_x=${__trm_x:${#__trm_a} + 1}
    printf -v __trm_e '%.*s' "$(( 10#${__trm_2[4]} ))" "$__trm_x"
    __trm_x=${__trm_x:${#__trm_e}}
    if [[ $__trm_x != $'\n'* || $__trm_x == *$'\n\n'* || /$__trm_e == *//* || -n $__trm_e && $__trm_e != */ ]] \
        || ! tremote._many "$__trm_e" / "$__trm_n" || ! tremote._many "$__trm_x" '\n' "$(( __trm_c + 1 ))"; then tremote._lost; return; fi
    IFS=/ __trm_f=($__trm_e)
    IFS=$'\n' __trm_s4=($__trm_x)
    if (( __trm_m > __trm_n || ${#__trm_f[@]} != __trm_n || ${#__trm_s4[@]} != __trm_c + 1 )); then tremote._lost; return; fi
    __trm_a=${__trm_s4[__trm_c]}
    unset -v '__trm_s4[__trm_c]'
    if (( __trm_c != __trm_n )); then __trm_k=("${__trm_s4[@]:0:__trm_n}") __trm_t=("${__trm_s4[@]:2 * __trm_n:__trm_n}") __trm_s4=("${__trm_s4[@]:__trm_n:__trm_n}"); fi
    # the texts, where links lead and the path: those that have an LF in them, in hex, 1 MB of them at most
    __trm_d=$'\n'${__trm_t[*]-}$'\n'$__trm_a __trm_j=0
    if [[ ${__trm_d/#$'\n\n'/$'\n'} == *$'\n'[!=#]* ]]; then tremote._lost; return; fi
    if [[ $__trm_d == *$'\n#'* ]]; then
        __trm_t+=("$__trm_a")
        for __trm_i in "${!__trm_t[@]}"; do
            __trm_d=${__trm_t[__trm_i]}
            if [[ $__trm_d != '#'* ]]; then continue; fi
            __trm_j=$(( __trm_j + ${#__trm_d} ))
            if (( __trm_j > 1048576 )) || ! tremote._unhex "${__trm_d#?}"; then tremote._lost; return; fi
            __trm_t[__trm_i]="=$REPLY"
        done
        __trm_a=${__trm_t[-1]}
        unset -v '__trm_t[-1]'
    fi
    __trm_x=${__trm_a#?}
    # (in the order of bytes, those with a dot behind the others, as the other end reads them; none twice)
    IFS=/ __trm_a=/${__trm_f[*]:0:__trm_m} __trm_e=/${__trm_f[*]:__trm_m}
    if [[ $__trm_x != /* || $__trm_a == */.* || $__trm_m != "$__trm_n" && $__trm_e == */[!.]* ]]; then tremote._lost; return; fi
    for __trm_i in ${__trm_f[@]+"${__trm_f[@]}"}; do __trm_h[/$__trm_i]=; done
    if (( ${#__trm_h[@]} != __trm_n )); then tremote._lost; return; fi
    # what is none of the listing's taken out, then the names with a dot put where a dot belongs (the others: below __trm_m)
    __trm_j=$__trm_m __trm_d=$__trm_m
    for __trm_i in "${__trm_2[@]:5}"; do
        __trm_i=$(( 10#$__trm_i ))
        if [[ -z ${__trm_f[__trm_i]-} ]]; then continue; fi
        unset -v '__trm_k[__trm_i]' '__trm_s4[__trm_i]' '__trm_t[__trm_i]' '__trm_f[__trm_i]'
        if (( __trm_i < __trm_j )); then __trm_m=$(( __trm_m - 1 )); fi
    done
    # (`.` and `..` alone are behind __trm_m: no slice below minds their holes)
    if (( __trm_m < __trm_d )); then __trm_k=("${__trm_k[@]}") __trm_s4=("${__trm_s4[@]}") __trm_t=("${__trm_t[@]}") __trm_f=("${__trm_f[@]}"); fi
    if (( __trm_m < ${#__trm_f[@]} )); then
        __trm_i=0 __trm_j=$__trm_m
        while (( __trm_i < __trm_j )); do
            __trm_n=$(( (__trm_i + __trm_j) / 2 ))
            if [ "${__trm_f[__trm_n]}" \< . ]; then __trm_i=$(( __trm_n + 1 )); else __trm_j=$__trm_n; fi
        done
        __trm_j=$(( __trm_m - __trm_i ))
        __trm_k=("${__trm_k[@]:0:__trm_i}" "${__trm_k[@]:__trm_m}" "${__trm_k[@]:__trm_i:__trm_j}")
        __trm_s4=("${__trm_s4[@]:0:__trm_i}" "${__trm_s4[@]:__trm_m}" "${__trm_s4[@]:__trm_i:__trm_j}")
        __trm_t=("${__trm_t[@]:0:__trm_i}" "${__trm_t[@]:__trm_m}" "${__trm_t[@]:__trm_i:__trm_j}")
        __trm_f=("${__trm_f[@]:0:__trm_i}" "${__trm_f[@]:__trm_m}" "${__trm_f[@]:__trm_i:__trm_j}")
    fi
    IFS=/ __trm_e=/${__trm_f[*]-}/
    if [[ $__trm_e == */./* || $__trm_e == */../* ]]; then tremote._lost; return; fi
    # the rows `RAW-MODE PERMISSIONS SIZE SECONDS`: somebody else's text, and a caller will compute with the numbers
    IFS=$'\n' __trm_e=$'\n'${__trm_s4[*]-}
    __trm_1=("${__trm_s4[@]#* }")
    __trm_3=("${__trm_1[@]%% *}") __trm_a="${__trm_1[*]-}"$'\n'
    if [[ "${__trm_k[*]-}" == *[!012$'\n'-]* || $__trm_a == *[!0123456789$'\n '-]* ]]; then tremote._lost; return; fi
    # (`5-`, `1-2`, `008`, 19 digits are errors, or another number, in a `(( ))`)
    if [[ $__trm_a == *[0-9][0-9][0-9][0-9][0-9][0-9][0-9][0-9][0-9][0-9][0-9][0-9][0-9][0-9][0-9][0-9][0-9][0-9][0-9]* || $__trm_a == *-[!123456789]* || $__trm_a == *[0123456789]-* || $__trm_a == *' 0'[0123456789]* || "${__trm_3[*]-}" == *[!01234567$'\n']* ]]; then tremote._lost; return; fi
    # the caller's arrays. (Each pass over 10 000 entries takes 10 ms: a kind that is not there is not looked for)
    local -n __trm_o1=${2}_name __trm_o2=${2}_kind __trm_o3=${2}_size __trm_o4=${2}_mtime __trm_o5=${2}_mode __trm_o6=${2}_ld __trm_o7=${2}_link
    __trm_o1=("${__trm_f[@]}") __trm_o4=("${__trm_1[@]##* }") __trm_o5=("${__trm_3[@]}")
    if (( ! 10#${__trm_2[2]} )); then __trm_o6=("${__trm_f[@]/*/}"); __trm_o7=("${__trm_o6[@]}")
    else __trm_o6=("${__trm_k[@]#[-0]}") __trm_o7=("${__trm_t[@]#?}"); fi
    # (the BSDs' permissions have four digits always)
    if [[ ${__trm_2[3]} == -f ]]; then for __trm_i in 1 2 3; do __trm_o5=("${__trm_o5[@]#0}"); done; fi
    if [[ $__trm_e == *$'\n'[!8]* ]]; then
        __trm_1=("${__trm_s4[@]/#[!8]*/   }"); __trm_1=("${__trm_1[@]#* }")
        if [[ $__trm_e == *$'\n'[!84aA]* ]]; then __trm_s4=("${__trm_s4[@]/#[!84aA]*/o}"); fi
        __trm_s4=("${__trm_s4[@]/#4*/d}"); __trm_s4=("${__trm_s4[@]/#[aA]*/l}")
    fi
    __trm_o2=("${__trm_s4[@]/#8*/f}")
    __trm_1=("${__trm_1[@]#* }"); __trm_o3=("${__trm_1[@]%% *}")
    # (bash 5.1: when `#` or `%` leaves nothing of an array's only element, that is no word, not an empty one)
    if (( ${#__trm_f[@]} == 1 )); then
        __trm_o3=("${__trm_o3[0]-}") __trm_o4=("${__trm_o4[0]-}") __trm_o5=("${__trm_o5[0]-}") __trm_o6=("${__trm_o6[0]-}") __trm_o7=("${__trm_o7[0]-}")
    fi
    __trm_r=${#__trm_f[@]} __trm_w=$__trm_x
}
# _names NAME — rc 2: no array of the names of entries
tremote._names() {
    kk._outName "${1:-0}" __trm_ __TRM_ || return 2
    local -n __trm_v=$1
    local __trm_x
    for __trm_x in ${__trm_v[@]+"${__trm_v[@]}"}; do if [[ -z $__trm_x || $__trm_x == */* || $__trm_x == . || $__trm_x == .. ]]; then return 2; fi; done
}
tremote._countJob() {
    if (( $# != 3 )) || ! tremote._out "$3" || ! tremote._names "$2" || ! tremote._path "$1"; then return 2; fi
    local -n __trm_v=$2
    tremote._may ready && tremote._ask "$3" count '' kfm_count "$1" ${__trm_v[@]+"${__trm_v[@]}"}
}
tremote._countRead() {
    local __trm_s='' __trm_x='' __trm_e=''
    if (( $# != 1 )) || [[ -z $1 ]]; then return 2; fi
    if [[ -n ${__trm_D[_st]} && ${__trm_D[_own]} != "$BASHPID" ]]; then tremote._may ready; return; fi
    if ! tremote._got count "$1"; then tremote._lost; return; fi
    if (( 10#$__trm_s )); then tremote._status "$__trm_s"; return; fi
    # (a caller computes with them: no number that is another one, or none, in a `(( ))`)
    if ! [[ $__trm_x =~ ^((0|[1-9][0-9]{0,17})\ ){4}[01]$ ]]; then tremote._lost; return; fi
    __trm_r=$__trm_x
}
tremote._list() {
    local __trm_x
    local -a __trm_W=()
    if (( $# != 2 )) || ! kk._outName "${2:-0}" __trm_ __TRM_ || ! tremote._path "$1"; then return 2; fi
    for __trm_x in "${__TRM_ARRAYS[@]}"; do tremote._out "${2}_$__trm_x" || return 2; done
    tremote._alone && tremote._may ready && tremote._ask __trm_W list '' kfm_ls "$1" && tremote._run && tremote._listRead "${__trm_D[_dir]}/a" "$2"
}
tremote._count() {
    local -a __trm_W=()
    if (( $# != 2 )) || ! tremote._names "${2-}" || ! tremote._path "$1"; then return 2; fi
    local -n __trm_v=$2
    tremote._alone && tremote._may ready && tremote._ask __trm_W count '' kfm_count "$1" ${__trm_v[@]+"${__trm_v[@]}"} && tremote._run && tremote._countRead "${__trm_D[_dir]}/a"
}
