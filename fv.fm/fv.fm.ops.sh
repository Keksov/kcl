#!/usr/bin/env bash
[[ ${__KK_UNITS[@]@a} == A* ]] || source "${BASH_SOURCE%fv.fm.ops.sh}../../kbool.sh" || return
kk.unit fv.fm.ops || return $__kk_unit_rc

# A part of fv.fm, loaded by fv.fm.sh: `kk.uses fv.fm`, never this unit alone
# (that gives its functions without the rest of kfm). In it:
# the path checks, F7 and F8's questions, the jobs, verify and errors,
# delete

# ---- physical path checks (stage 13, PLAN §5.4, §5.5, §6.2 S1 S6 S7 S8) -------------------
# What every writing operation (mkdir, delete, copy, move: stages 14-20) asks
# before it touches a path. Paths come from the panel arrays only (S1:
# fv.fm._join, fv.fm._epath). The checks are PHYSICAL — a panel enters a
# link to a folder logically (§5.5), so its folder's path may run through
# links. What a path really names and what lies above it is tpath's: isInside
# and physicalAncestors walk X, X/.., X/../.. (never by dirname: a link in the
# middle fools it), getRuntimePath gives the form in which the Windows
# runtimes take `..` physically, driveRoots and isRoot the roots, all by stats,
# no fork (why so, and the limits: tpath.sh, "Physical paths"). Here are the
# questions and their words.
#
# FAIL CLOSED: tpath answers "not known" (rc 3: `path`, `notdir`, `deep`) apart
# from "no" (rc 1). Each check goes on only on the one answer that allows it: the
# jail on isInside's 0, "into itself" and S7 on 1, a list of ancestors on
# physicalAncestors' 0, a delete or a move on isRoot's 1. tpath answers in
# RESULT, these functions in REPLY: they keep the caller's RESULT (`local
# RESULT`). getRuntimePath and getPhysicalPath print their value in a subshell
# (a batch's process: among the tool's messages): always `>/dev/null`. An empty
# path is a malformed call to tpath: it is `dots` for a source, `notdir` for a
# folder here. Where inode numbers are made up (FAT, exFAT, some SMB shares) two
# spellings of one folder are two for `-ef`: the jail then refuses (fails
# closed), into itself, the same file and S7 miss (fail open). The answer: the rc,
# and REPLY = a reason word ('' with rc 0) for a dialog (a caller that keeps
# its REPLY says `local REPLY`):
#   outside   not physically inside the jail (S8)
#   jail      KFM_JAIL set but not an absolute path (`/…`; C:/…, C:\… on the
#             Windows runtimes) of a folder, or one that cannot be
#             placed: every path refused (fail closed). KFM_JAIL unset: no
#             jail, every path allowed
#   jailroot  the jail itself as a source (S8)
#   dots      a source whose last component is empty, `.` or `..`
#   notdir    a folder to walk (a target, a source's folder) is no folder
#   deep      the step limit of a walk reached without an answer
#   path      a path tpath.getRuntimePath cannot place (refused)
#   itself    a folder into itself or below itself (S6)
#   same      the source already in the target folder: the item onto
#             itself (stage 19's policy)
#   keep      never a delete target (S7)

# fv.fm._join DIR NAME — REPLY = NAME in the folder DIR (S1, §5.4): DIR's
# trailing `/`s dropped, then `/` and NAME: `/` + NAME is `/NAME`, never
# `//NAME` (a UNC path on the Windows runtimes); C:/ + NAME is C:/NAME. NAME
# is one name as listed (not empty, no `/`: no trailing `/` in REPLY), taken
# as it is: never split, never a pattern (a leading `-`: callers put `--`
# before a path, S1)
fv.fm._join() { REPLY=${1%"${1##*[!/]}"}/$2; }

# fv.fm._epath N E — REPLY = the path of entry E of panel N (an index into
# the five arrays, as _ord holds): fv.fm._join of D[N] and _name[E], from
# the panel arrays only, never from display text (_dn, _fnm). rc 1, REPLY
# '': E is no entry's index, or the panel has no folder
fv.fm._epath() {
    local -n __fvm_nm=__FMFV_${1}_name
    REPLY=''
    if [[ -z $2 || $2 == *[!0123456789]* || ${#2} -gt 9 || -z ${__FV_FM_D[$1]-} ]]; then return 1; fi
    if [[ -z ${__fvm_nm[10#$2]+x} ]]; then return 1; fi
    fv.fm._join "${__FV_FM_D[$1]}" "${__fvm_nm[10#$2]}"
}

# fv.fm._jailOk — rc 0, REPLY = the jail (tpath.getRuntimePath's form), when
# KFM_JAIL is an absolute path of a folder (/…; C:/…, C:\…, \\host\share\…
# on the Windows runtimes) that can be placed; else REPLY jail, rc 1
fv.fm._jailOk() {
    local __fvm_l=ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz __fvm_j=$KFM_JAIL RESULT
    if [[ $OSTYPE == cygwin* || $OSTYPE == msys* ]]; then
        __fvm_j=${__fvm_j//\\//}
        if [[ $__fvm_j == ["$__fvm_l"]:/* ]]; then __fvm_j=/$__fvm_j; fi
    fi
    if [[ $__fvm_j == /* ]] && tpath.getRuntimePath "$KFM_JAIL" >/dev/null && [[ -d $RESULT ]]; then REPLY=$RESULT; return 0; fi
    REPLY=jail
    return 1
}

# fv.fm._jail PATH — S8 for a source (an entry copied, moved, renamed or
# deleted): rc 0 when KFM_JAIL is unset, or PATH lies physically inside the
# jail. Its last component is never followed (a link `out` in the jail
# pointing out is an entry inside: a copy copies the link, a delete removes
# it): PATH's folder — tpath.getRuntimePath's PATH less its last component, textually
# (`/` for a top-level name, `.` for a bare one) — is walked to the jail.
# rc 1, REPLY jail, path, dots, jailroot (PATH, not a link, is the jail),
# outside, notdir (PATH's folder is gone), deep. A selection shares its
# folder: fv.fm._jailD of the folder once, then the dots test per name, gives
# the same answers
fv.fm._jail() {
    local __fvm_d __fvm_j __fvm_p='' RESULT
    REPLY=''
    if [[ -z ${KFM_JAIL+x} ]]; then return 0; fi
    fv.fm._jailOk || return 1
    __fvm_j=$REPLY
    if [[ -n $1 ]]; then
        tpath.getRuntimePath "$1" >/dev/null || { REPLY=path; return 1; }
        __fvm_p=$RESULT
    fi
    __fvm_d=${__fvm_p##*/} REPLY=''
    if [[ -z $__fvm_d ]] || [ "$__fvm_d" = . ] || [ "$__fvm_d" = .. ]; then REPLY=dots; return 1; fi
    if ! [[ -L $__fvm_p ]] && [[ $__fvm_p -ef $__fvm_j ]]; then REPLY=jailroot; return 1; fi
    __fvm_d=.
    if [[ $__fvm_p == */* ]]; then __fvm_d=${__fvm_p%/*}/; fi
    fv.fm._jailD "$__fvm_d"
}

# fv.fm._jailD DIR — S8 for a folder written into (a target folder, a
# selection's folder): followed, it is where items land. rc 0 when KFM_JAIL
# is unset, or DIR is the jail or lies physically inside it (tpath.isInside:
# its 0 only; not known is refused). rc 1, REPLY jail, path, outside, notdir, deep
fv.fm._jailD() {
    local __fvm_r=0 __fvm_j RESULT
    REPLY=''
    if [[ -z ${KFM_JAIL+x} ]]; then return 0; fi
    fv.fm._jailOk || return 1
    __fvm_j=$REPLY REPLY=''
    tpath.isInside "$1" "$__fvm_j" || __fvm_r=$?
    case $__fvm_r in 0) return 0 ;; 1) REPLY=outside ;; 3) REPLY=${RESULT:-notdir} ;; *) REPLY=notdir ;; esac
    return 1
}

# fv.fm._into SRC DIR — S6 for a copy or move of the entry SRC into the
# folder DIR (the jail is fv.fm._jail's; both by tpath.getRuntimePath): rc 1,
# REPLY itself, when SRC is a real folder (a link is copied as a link, never
# followed) and DIR is SRC or lies physically inside it (tpath.isInside:
# only its 1 goes on); rc 2, REPLY same, when SRC's folder (as fv.fm._jail takes it)
# is DIR: the item onto itself. rc 1 also with REPLY path (either cannot be
# placed: refused), dots, notdir (DIR is no folder), deep. rc 0, REPLY ''
fv.fm._into() {
    local __fvm_s='' __fvm_t='' __fvm_d __fvm_r=0 RESULT
    if [[ -n $1 ]]; then
        tpath.getRuntimePath "$1" >/dev/null || { REPLY=path; return 1; }
        __fvm_s=$RESULT
    fi
    if [[ -n $2 ]]; then
        tpath.getRuntimePath "$2" >/dev/null || { REPLY=path; return 1; }
        __fvm_t=$RESULT
    fi
    __fvm_d=${__fvm_s##*/} REPLY=''
    if [[ -z $__fvm_d ]] || [ "$__fvm_d" = . ] || [ "$__fvm_d" = .. ]; then REPLY=dots; return 1; fi
    if ! [[ -d $__fvm_t ]]; then REPLY=notdir; return 1; fi
    if [[ -d $__fvm_s && ! -L $__fvm_s ]]; then
        tpath.isInside "$__fvm_t" "$__fvm_s" || __fvm_r=$?
        case $__fvm_r in 0) REPLY=itself ;; 1) ;; 3) REPLY=${RESULT:-notdir} ;; *) REPLY=notdir ;; esac
        if [[ -n $REPLY ]]; then return 1; fi
    fi
    __fvm_d=.
    if [[ $__fvm_s == */* ]]; then __fvm_d=${__fvm_s%/*}/; fi
    if [[ $__fvm_d -ef $__fvm_t ]]; then REPLY=same; return 2; fi
    return 0
}

# fv.fm._kc N — panel N's S7 list __FMFV_<N>_kc: its folder D[N] and the
# folder's physical ancestors (tpath.physicalAncestors, walked once), the
# drive roots (tpath.driveRoots) and `/`; kept while KK[N] (k + D[N]) holds (a
# read empties it). rc 1 (KR[N]): the walk did not reach a root (D[N] gone or
# unplaceable, the step limit): every folder entry is kept
fv.fm._kc() {
    local __fvm_k="k${__FV_FM_D[$1]-}" __fvm_r=0 RESULT
    local -a __fvm_dr=()
    local -n __fvm_kc=__FMFV_${1}_kc
    if [ "${__FV_FM_KK[$1]-}" = "$__fvm_k" ]; then return "${__FV_FM_KR[$1]:-1}"; fi
    __fvm_kc=()
    __FV_FM_KK[$1]=$__fvm_k __FV_FM_KR[$1]=1
    tpath.physicalAncestors "${__FV_FM_D[$1]-}" "__FMFV_${1}_kc" || __fvm_r=$?
    tpath.driveRoots __fvm_dr || __fvm_r=$?
    __fvm_kc+=(${__fvm_dr[@]+"${__fvm_dr[@]}"} /)
    if (( __fvm_r == 0 )); then __FV_FM_KR[$1]=0; fi
    return "${__FV_FM_KR[$1]}"
}

# fv.fm._keep N E — S7: rc 0, REPLY keep, when entry E of panel N may never
# be a delete target: no such entry, `..` (fv.fm._isUp), a name `.` or `..`,
# a root by its spelling (tpath.isRoot; a UNC share: //host + share), a path
# that cannot be placed, or a real folder (a link is removed as a link:
# S2) that is -ef one of fv.fm._kc's list — the panel's folder or one of its
# ancestors, a drive's root (/proc/cygdrive/a … z on the Windows runtimes),
# `/` (the runtime's own folder there) — or whose panel walk did not finish.
# Per entry: about 2 stats per list item (the walk and the drive scan are
# the panel's, once). rc 1, REPLY '': S7 has nothing against it
fv.fm._keep() {
    local __fvm_p __fvm_a __fvm_r=0 RESULT
    fv.fm._epath "$1" "$2" || { REPLY=keep; return 0; }
    __fvm_p=$REPLY REPLY=keep
    if fv.fm._isUp "$1" "$2" || [ "${__fvm_p##*/}" = . ] || [ "${__fvm_p##*/}" = .. ]; then return 0; fi
    tpath.isRoot "$__fvm_p" || __fvm_r=$?
    if (( __fvm_r != 1 )); then return 0; fi
    tpath.getRuntimePath "$__fvm_p" >/dev/null || return 0
    __fvm_p=$RESULT
    if [[ -L $__fvm_p || ! -d $__fvm_p ]]; then REPLY=''; return 1; fi
    fv.fm._kc "$1" || { REPLY=keep; return 0; }
    local -n __fvm_kc=__FMFV_${1}_kc
    REPLY=keep
    for __fvm_a in "${__fvm_kc[@]}"; do if [[ $__fvm_p -ef $__fvm_a ]]; then return 0; fi; done
    REPLY=''
    return 1
}

# ---- F7 mkdir and F8 delete's questions (stage 14, PLAN §6.1, §6.2, §6.9, X10) ------------
# F7 (cmFmMkdir): an input box `Create a new folder`, EMPTY at the start (MC's
# is too: Enter on it does nothing; a default name would make Enter Enter
# a folder nobody asked for). Empty, Cancel, Esc: nothing. The name is a name
# in the active panel's folder (fv.fm._join; a `\` is a `/` on the Windows
# runtimes), or an absolute path (`/…`; C:/…, C:\…, //host/… there) as it is;
# no `~` expansion (S1: a path is text). fv.fm._mkd makes it — see there —
# and the panels are read again (§6.9: the focus and the marks kept), the
# active one focusing the new folder: the first component of the name when it
# lies in this panel's folder (`a` for `a/b/c`), else the panel stays as it
# was. A folder that exists is an error box (MC's: Cannot create directory …
# File exists), not a focus change. F8 (cmFmDelete): fv.fm._targets, then
# fv.fm._confirm, then (stage 17) the engine fv.fm.delItems ("delete"
# below): fv.fm._delete

# fv.fm._nm TEXT W — REPLY = TEXT safe to show in a box: fv.fm._cut's
# clusters (a control character, an invalid sequence, a format character each
# `?`), cut to W cells with `…` at the end of a cut one, trailing blanks
# dropped. RESULT is fv.video.strWidth's
fv.fm._nm() {
    local __fvm_t
    # (printable ASCII: a character a cell, no clusters to look for; the way
    # below takes 14 ms a path on Git-bash, a list of places has 50)
    if [[ $1 != $__FV_VS_PNA ]] && (( ${#1} <= 1000 )); then
        __fvm_t=${1%"${1##*[! ]}"}
        RESULT=${#__fvm_t} REPLY=$__fvm_t
        if (( RESULT > $2 )); then
            __fvm_t=${1:0:$(( $2 > 1 ? $2 - 1 : 0 ))}
            REPLY=${__fvm_t%"${__fvm_t##*[! ]}"}$__FV_FM_ELL
        fi
        return 0
    fi
    fv.fm._cut "$1" 1000
    __fvm_t=${REPLY#*/} __fvm_t=${__fvm_t%"${__fvm_t##*[! ]}"}
    fv.video.strWidth "$__fvm_t" || RESULT=${#__fvm_t}
    local __fvm_n=$RESULT
    if (( __fvm_n > $2 )); then
        fv.fm._cut "$1" "$(( $2 - 1 ))"
        __fvm_t=${REPLY#*/} __fvm_t=${__fvm_t%"${__fvm_t##*[! ]}"}$__FV_FM_ELL
    fi
    REPLY=$__fvm_t RESULT=$__fvm_n   # (the whole name's cells: the cut's own calls set RESULT)
}

# fv.fm._nmid PATH W — fv.fm._nm's text of a path: one too wide is cut in the
# middle (`a/b…/name`), its last component whole; that one, at its end, only
# when it does not fit alone
fv.fm._nmid() {
    local __fvm_b __fvm_w
    fv.fm._nm "$1" "$2"
    if [[ $1 != */* ]] || (( RESULT <= $2 )); then return 0; fi
    fv.fm._nm "${1##*/}" "$2"
    __fvm_b=$REPLY __fvm_w=$(( $2 - RESULT - 2 ))
    if (( __fvm_w < 0 )); then return 0; fi
    fv.fm._cut "${1%/*}" "$__fvm_w"
    REPLY=${REPLY#*/} REPLY=${REPLY%"${REPLY##*[! ]}"}$__FV_FM_ELL/$__fvm_b
}

# fv.fm._mkd N NAME — F7's work, no dialog: NAME made in panel N's folder
# (`mkdir -p --`, so `a/b/c` makes the chain). rc 0, REPLY = the path made
# (fv.fm._abs's form). rc 1, REPLY = why not, a sentence for a message box,
# nothing made: a name with a `.` or `..` component; the path exists (a
# folder: "it already exists"; anything else there: "a file of that name
# already exists"); the deepest folder of the path that exists is not inside
# the jail (S8: fv.fm._jailD on it, the last component never made through a
# link out; KFM_JAIL unset: allowed); or mkdir failed — its message, in the C
# locale (S10: `env LC_ALL=C` for the child, whatever LC_ALL is here), last
# `: ` part only, sanitized (fv.fm._nm). The one fork of F7: stdin /dev/null
# (S9), stderr captured
fv.fm._mkd() {
    local __fvm_n=$2 __fvm_p __fvm_x __fvm_y __fvm_e __fvm_r=0
    if [[ $OSTYPE == cygwin* || $OSTYPE == msys* ]]; then __fvm_n=${__fvm_n//\\//}; fi
    if [[ -z $__fvm_n ]]; then REPLY='the name is empty'; return 1; fi
    __fvm_p=/$__fvm_n/
    if [[ $__fvm_p == */./* || $__fvm_p == */../* ]]; then REPLY='a name with "." or ".." in it is refused'; return 1; fi
    if [[ $__fvm_n == /* || ( ( $OSTYPE == cygwin* || $OSTYPE == msys* ) && ( $__fvm_n == [A-Za-z]: || $__fvm_n == [A-Za-z]:/* ) ) ]]; then __fvm_p=$__fvm_n
    else fv.fm._join "${__FV_FM_D[$1]-}" "$__fvm_n"; __fvm_p=$REPLY; fi
    fv.fm._abs "$__fvm_p"
    __fvm_p=$REPLY
    if [[ -d $__fvm_p ]]; then REPLY='it already exists'; return 1; fi
    if [[ -e $__fvm_p || -L $__fvm_p ]]; then REPLY='a file of that name already exists'; return 1; fi
    # (the deepest folder that exists: where mkdir -p starts writing)
    __fvm_x=$__fvm_p
    while ! [[ -d $__fvm_x ]]; do
        __fvm_y=${__fvm_x%/*}
        if [ "$__fvm_y" = "$__fvm_x" ]; then __fvm_x=''; break; fi
        __fvm_x=${__fvm_y:-/}
        if [[ $__fvm_x == [A-Za-z]: ]]; then __fvm_x+=/; fi
    done
    if [[ -z $__fvm_x ]]; then REPLY='no folder to make it in'; return 1; fi
    if ! fv.fm._jailD "$__fvm_x"; then
        case $REPLY in
            outside) REPLY='it is outside the jail (KFM_JAIL)' ;;
            jail) REPLY='KFM_JAIL is not an absolute path of a folder' ;;
            *) REPLY="the jail check refused it ($REPLY)" ;;
        esac
        return 1
    fi
    __fvm_e=$(exec env LC_ALL=C mkdir -p -- "$__fvm_p" 2>&1 </dev/null) || __fvm_r=$?
    if (( __fvm_r )) || ! [[ -d $__fvm_p ]]; then
        __fvm_e=${__fvm_e%%$'\n'*} __fvm_e=${__fvm_e##*: }
        fv.fm._nm "${__fvm_e:-mkdir failed, status $__fvm_r}" 50
        return 1
    fi
    REPLY=$__fvm_p
}

# fv.fm._mkdir — F7 in the active panel (see above). In a plugin's its member MakeDir makes it, and the
# box says where (the end of the panel's title)
fv.fm._mkdir() {
    local __fvm_an __fvm_p __fvm_d __fvm_w __fvm_f='' fmmk_name='' __fvm_sw __fvm_sh
    fv.fm._act
    if [[ -z $__fvm_an ]]; then return 0; fi
    __fvm_w='Create a new folder'
    if [[ -n ${__FV_FM_PL[$__fvm_an]-} ]]; then
        # (a frame has its title less 10 cells)
        fv.fm._scr
        fv.fm._lcut "${__FV_FM_PT[$__fvm_an]-}" "$(( (__fvm_sw > 60 ? 60 : __fvm_sw) - 29 ))"
        __fvm_w="Create a folder in $REPLY"
    fi
    fv.fm._input "$__fvm_w" '~F~older name' fmmk_name || return 0
    if ! [ "$RESULT" = cmOK ] || [[ -z $fmmk_name ]]; then return 0; fi
    if [[ -n ${__FV_FM_PL[$__fvm_an]-} ]]; then
        fv.fm._nm "$fmmk_name" 40
        if fv.fm._plAct "$__fvm_an" "Cannot create folder $REPLY" MakeDir "$fmmk_name"; then fv.fm._focus "$__fvm_an" "$fmmk_name" || :; fi
        return 0
    fi
    if ! fv.fm._mkd "$__fvm_an" "$fmmk_name"; then
        __fvm_w=$REPLY
        fv.fm._nm "$fmmk_name" 40
        fv.fm._msg 'Cannot create folder %s: %s' "$REPLY" "$__fvm_w"
        return 0
    fi
    __fvm_p=$REPLY __fvm_d=${__FV_FM_D[$__fvm_an]%/}/
    fv.fm._did "$__fvm_an"
    if [[ $__fvm_p == "$__fvm_d"?* ]]; then __fvm_f=${__fvm_p#"$__fvm_d"} __fvm_f=${__fvm_f%%/*}; fi
    fv.fm._reread 0
    fv.fm._reread 1
    if [[ -n $__fvm_f ]]; then fv.fm._focus "$__fvm_an" "$__fvm_f" || :; fi
}

# fv.fm._targets N ARR — F8's targets (stage 17's too): ARR, an indexed array
# of the caller's (by name), = the entries of panel N to delete, as indexes
# into the five arrays (what _ord holds), in display order: the marked rows,
# or the focused row when none is marked, without the entries S7 keeps
# (fv.fm._keep: `..` — never a target, not counted —, the panel's own folder
# and its parents, a root). REPLY = how many S7 left out (`..` not counted).
# rc 1: ARR is empty. The jail (S8) is the engine's: fv.fm._jail per target.
# A third word `all` (F5, stage 18): what S7 keeps is taken too (a copy
# leaves its source as it is)
fv.fm._targets() {
    local -n __fvm_tl=$2 __fvm_or=__FMFV_${1}_ord __fvm_mk=__FMFV_${1}_mk
    local __fvm_k __fvm_e __fvm_x=0
    local -a __fvm_c=()
    fv.fm._pull "$1"
    __fvm_tl=()
    for __fvm_k in "${!__fvm_mk[@]}"; do
        if [ "${__fvm_mk[__fvm_k]}" = 1 ] && [[ -n ${__fvm_or[__fvm_k]-} ]]; then __fvm_c+=("${__fvm_or[__fvm_k]}"); fi
    done
    if (( ! ${#__fvm_c[@]} )) && [[ -n ${__fvm_or[${__FV_FM_FOC[$1]:-0}]-} ]]; then __fvm_c=("${__fvm_or[${__FV_FM_FOC[$1]:-0}]}"); fi
    for __fvm_e in ${__fvm_c[@]+"${__fvm_c[@]}"}; do
        if fv.fm._isUp "$1" "$__fvm_e"; then continue; fi
        if ! [ "${3-}" = all ] && fv.fm._keep "$1" "$__fvm_e"; then __fvm_x=$(( __fvm_x + 1 )); else __fvm_tl+=("$__fvm_e"); fi
    done
    REPLY=$__fvm_x
    (( ${#__fvm_tl[@]} ))
}

# fv.fm._full N E — rc 0 when entry E of panel N is a real folder (kind d: a
# link to one is removed as a link, S2) that holds anything, a dot name too,
# or cannot be listed (not empty as far as anyone knows); rc 1 otherwise.
# The folder's own glob, no fork; dotglob / nullglob / failglob set for the
# glob and put back as they were (`local -` keeps set options only, not shopt)
fv.fm._full() {
    local -n __fvm_kd=__FMFV_${1}_kind
    local __fvm_f __fvm_s='' __fvm_r=1
    if ! [ "${__fvm_kd[$2]-}" = d ]; then return 1; fi
    fv.fm._epath "$1" "$2" || return 0
    if [[ -L $REPLY ]]; then return 1; fi
    if [[ -n ${GLOBIGNORE-} ]] || ! [[ -d $REPLY && -r $REPLY && -x $REPLY ]]; then return 0; fi   # (GLOBIGNORE would hide names: not known to be empty)
    if shopt -q dotglob; then __fvm_s+=d; fi
    if shopt -q nullglob; then __fvm_s+=n; fi
    if shopt -q failglob; then __fvm_s+=f; fi
    shopt -s dotglob nullglob
    shopt -u failglob
    for __fvm_f in "$REPLY"/*; do __fvm_r=0; break; done
    if ! [[ $__fvm_s == *d* ]]; then shopt -u dotglob; fi
    if ! [[ $__fvm_s == *n* ]]; then shopt -u nullglob; fi
    if [[ $__fvm_s == *f* ]]; then shopt -s failglob; fi
    return "$__fvm_r"
}

# fv.fm._ask TITLE TEXT [NOTE] — a Yes / No box for a question that destroys, over
# the middle of the desktop (64 wide, the whole desktop where it is
# narrower: fv.fm._msg's frame; 9 high, higher when the text wraps to more
# than 4 rows: fv.fm._rows, at most the desktop), TEXT shown as it is (a
# caller passes names through fv.fm._nm), NOTE (stage 17: what a cancel
# does) on the lines after it. No is the default and has the focus: Enter is No (a
# permanent delete, Q10, is not one key away; MC's own default is not
# checked). Y and N answer; Esc, and the end of the keys, are
# a third answer. On a desktop too low for NOTE its short form. rc 0 Yes, 1
# No, 2 Esc or no box
fv.fm._ask() {
    local __fvm_w __fvm_x __fvm_y __fvm_h=9 __fvm_d __fvm_r=2 __fvm_t __fvm_sw __fvm_sh
    fv.fm._jbox0
    fv.fm._scr
    __fvm_w=$(( __fvm_sw > 64 ? 64 : __fvm_sw ))
    __fvm_t=$2
    if [[ -n ${3-} ]]; then __fvm_t+=$'\n'$3; fi
    fv.fm._rows "$__fvm_t" "$(( __fvm_w - 5 ))"
    if (( REPLY + 5 > __fvm_sh )) && [[ -n ${3-} ]]; then
        __fvm_t=$2$'\n''No undo. A cancel keeps the rest.'
        if [[ $3 == *"$__FV_FM_DNOX"* ]]; then __fvm_t+=$'\n''A mounted disk inside goes too.'; fi
        fv.fm._rows "$__fvm_t" "$(( __fvm_w - 5 ))"
    fi
    if (( REPLY > 4 )); then __fvm_h=$(( REPLY + 5 )); fi
    if (( __fvm_h > __fvm_sh && __fvm_sh >= 9 )); then __fvm_h=$__fvm_sh; fi
    __fvm_x=$(( (__fvm_sw - __fvm_w) / 2 )) __fvm_y=$(( (__fvm_sh - __fvm_h) / 2 ))
    if (( __fvm_y < 0 )); then __fvm_y=0; fi
    fv.views._newReserved "$FV_DESKTOP" fmask TDialog "$__fvm_x" "$__fvm_y" "$(( __fvm_x + __fvm_w ))" "$(( __fvm_y + __fvm_h ))" "$1" || return 2
    __fvm_d=$RESULT
    fv.views._newReserved "$__fvm_d" text TStaticText 3 2 "$(( __fvm_w - 2 ))" "$(( __fvm_h - 3 ))" "$__fvm_t" || :
    fv.views.insert "$__fvm_d" "$RESULT" || :
    __fvm_x=$(( (__fvm_w - 22) / 2 ))
    fv.views._newReserved "$__fvm_d" yes TButton "$__fvm_x" "$(( __fvm_h - 3 ))" "$(( __fvm_x + 10 ))" "$(( __fvm_h - 1 ))" '~Y~es' cmYes 0 || :
    fv.views.insert "$__fvm_d" "$RESULT" || :
    fv.views._newReserved "$__fvm_d" no TButton "$(( __fvm_x + 12 ))" "$(( __fvm_h - 3 ))" "$(( __fvm_x + 22 ))" "$(( __fvm_h - 1 ))" '~N~o' cmNo "$FV_BF_DEFAULT" || :
    fv.views.insert "$__fvm_d" "$RESULT" || :
    fv.views.selectNext "$__fvm_d" 0 || :
    fv.views.selectNext "$__fvm_d" 0 || :
    fv.views.execView "$FV_DESKTOP" "$__fvm_d" || :
    case ${RESULT-} in cmYes) __fvm_r=0 ;; cmNo) __fvm_r=1 ;; esac
    if [[ -n ${__FV_VW_LIVE[$__fvm_d]-} ]]; then "$__fvm_d.delete" || :; fi
    return "$__fvm_r"
}

# fv.fm._rows TEXT W — REPLY = the rows TEXT takes word-wrapped at W cells
# (TStaticText's wrap, estimated: by cells, a break at the last
# blank — which starts the next row — else inside the word; LF ends a row).
# No fork
fv.fm._rows() {
    local __fvm_s=$1 __fvm_p __fvm_q __fvm_c __fvm_n=0 __fvm_w=$2 __fvm_l __fvm_r=${RESULT-}
    local -a __fvm_a=()
    if (( __fvm_w < 2 )); then __fvm_w=2; fi  # (at 1 a long word would never end)
    while :; do
        __fvm_p=${__fvm_s%%$'\n'*} __fvm_c=0
        # (the row's words, blanks apart: no read, so no locale in it)
        __fvm_a=() __fvm_q=$__fvm_p
        while :; do
            __fvm_q=${__fvm_q#"${__fvm_q%%[! ]*}"}
            [[ -n $__fvm_q ]] || break
            __fvm_a+=("${__fvm_q%% *}")
            __fvm_q=${__fvm_q:${#__fvm_a[${#__fvm_a[@]} - 1]}}
        done
        __fvm_n=$(( __fvm_n + 1 ))
        for __fvm_p in ${__fvm_a[@]+"${__fvm_a[@]}"}; do
            __fvm_l=${#__fvm_p}
            if [[ $__fvm_p == $__FV_VS_PNA ]] && fv.video.strWidth "$__fvm_p"; then __fvm_l=$RESULT; fi
            if (( __fvm_c && __fvm_c + 1 + __fvm_l >= __fvm_w )); then __fvm_n=$(( __fvm_n + 1 )) __fvm_c=0; fi
            if (( __fvm_c )); then __fvm_c=$(( __fvm_c + 1 )); fi
            __fvm_c=$(( __fvm_c + __fvm_l ))
            while (( __fvm_c >= __fvm_w )); do __fvm_n=$(( __fvm_n + 1 )) __fvm_c=$(( __fvm_c - __fvm_w + 1 )); done
        done
        [[ $__fvm_s == *$'\n'* ]] || break
        __fvm_s=${__fvm_s#*$'\n'}
    done
    REPLY=$__fvm_n RESULT=$__fvm_r
}

# fv.fm._many N ARR [W] — REPLY = the entries ARR (an array by name of indexes, as
# fv.fm._targets gives them; at least one) of panel N in words: one, its name
# (fv.fm._nm, W cells, at most 48); several, `3 files and 2 folders` (a real folder is a
# folder; a link, a file or anything else is a file)
fv.fm._many() {
    local -n __fvm_yl=$2 __fvm_yn=__FMFV_${1}_name __fvm_yk=__FMFV_${1}_kind
    local __fvm_e __fvm_f=0 __fvm_d=0 __fvm_t='' __fvm_m=${3:-48}
    if (( __fvm_m > 48 )); then __fvm_m=48; elif (( __fvm_m < 4 )); then __fvm_m=4; fi
    if (( ${#__fvm_yl[@]} == 1 )); then fv.fm._nm "${__fvm_yn[${__fvm_yl[0]}]}" "$__fvm_m"; return 0; fi
    for __fvm_e in "${__fvm_yl[@]}"; do
        if [ "${__fvm_yk[__fvm_e]-}" = d ]; then __fvm_d=$(( __fvm_d + 1 )); else __fvm_f=$(( __fvm_f + 1 )); fi
    done
    if (( __fvm_f )); then __fvm_t="$__fvm_f file"; if (( __fvm_f > 1 )); then __fvm_t+=s; fi; fi
    if (( __fvm_d )); then
        if (( __fvm_f )); then __fvm_t+=' and '; fi
        __fvm_t+="$__fvm_d folder"; if (( __fvm_d > 1 )); then __fvm_t+=s; fi
    fi
    REPLY=$__fvm_t
}

# fv.fm._confirm N ARR [NOTE [KINDS]] — F8's questions over ARR (fv.fm._targets' list of
# panel N; fv.fm._delete asks them before the engine). 1. one target:
# `Delete NAME?` (the name through fv.fm._nm); several: counts, `Delete 3
# files and 2 folders?` (a real folder is a folder; a link, a file or
# anything else is a file: a link to a folder is removed as a link) — a Yes
# / No box (fv.fm._ask, No the default), NOTE under it (default DNOTE: it
# cannot be undone, and what a cancel does, §6.7: what is deleted by then is
# gone, the rest stays). 2. (X10, MC) for each target that is a non-empty real
# folder (fv.fm._full: a link is never one) another box, `Folder NAME is not
# empty. Delete it with everything in it?`: Yes keeps it in the list, No
# takes it out of ARR (that folder is skipped, the others go on), Esc ends
# the whole question. rc 0: ARR is what to delete (at least one entry), REPLY
# = the folders skipped; rc 1: nothing to delete — No or Esc on the first
# box, Esc on a second, or every target skipped. Nothing is deleted here and
# ARR holds indexes only (as fv.fm._targets). KINDS (an array by name) gets,
# aligned with ARR, what the question saw of each (fv.fm.delItems' KINDS): d a
# folder the X10 question was asked about, e a folder it was not (empty), l
# a link, f anything else — the panel's kind, never re-read here
fv.fm._confirm() {
    local -n __fvm_cl=$2 __fvm_nm=__FMFV_${1}_name __fvm_kd=__FMFV_${1}_kind
    local __fvm_e __fvm_a __fvm_s=0
    local -a __fvm_k=()
    local -a __fvm_q=()
    REPLY=0
    if (( ! ${#__fvm_cl[@]} )); then return 1; fi
    # (the question's end stays: the name is cut to the box's first row)
    local __fvm_sw __fvm_sh __fvm_tw
    fv.fm._scr
    __fvm_tw=$(( (__fvm_sw > 64 ? 64 : __fvm_sw) - 5 ))
    fv.fm._many "$1" "$2" "$(( __fvm_tw - 9 ))"
    # (a name longer than the runtime's, __fvml_fn: whole, however many rows it takes)
    if (( ${#__fvm_cl[@]} == 1 )) && [[ -n ${__fvml_fn[${__fvm_cl[0]}]-} ]]; then fv.fm._nm "${__fvml_fn[${__fvm_cl[0]}]}" 600; fi
    fv.fm._ask Delete "Delete $REPLY?" "${3-$__FV_FM_DNOTE}" || return 1
    for __fvm_e in "${__fvm_cl[@]}"; do
        if [[ -n ${__fvml_fn[__fvm_e]-}${__fvml_du[__fvm_e]-} ]] && { [ "${__fvm_kd[__fvm_e]-}" = d ] || { [[ -n ${__fvml_du[__fvm_e]-} ]] && (( ${#__fvm_cl[@]} > 1 )); }; }; then
            # (a folder of such a name: not looked into, so always asked about; one of several files
            # with a row that looks like another: which one is it?)
            fv.fm._nm "${__fvml_fn[__fvm_e]:-${__fvm_nm[__fvm_e]}}" 600
            __fvm_a=0
            if [ "${__fvm_kd[__fvm_e]-}" = d ]; then fv.fm._ask Delete "Delete the folder $REPLY with everything in it?" || __fvm_a=$?
            else fv.fm._ask Delete "Delete $REPLY?" || __fvm_a=$?; fi
            if (( __fvm_a == 2 )); then REPLY=0; return 1; fi
            if (( __fvm_a )); then __fvm_s=$(( __fvm_s + 1 )); continue; fi
            if [ "${__fvm_kd[__fvm_e]-}" = d ]; then __fvm_q+=(d); else __fvm_q+=(f); fi
        elif fv.fm._full "$1" "$__fvm_e"; then
            fv.fm._nm "${__fvm_nm[__fvm_e]}" "$(( __fvm_tw > 48 ? 40 : __fvm_tw - 8 ))"
            __fvm_a=0
            fv.fm._ask Delete "Folder $REPLY is not empty. Delete it with everything in it?" || __fvm_a=$?
            if (( __fvm_a == 2 )); then REPLY=0; return 1; fi
            if (( __fvm_a )); then __fvm_s=$(( __fvm_s + 1 )); continue; fi
            __fvm_q+=(d)
        elif [ "${__fvm_kd[__fvm_e]-}" = d ]; then __fvm_q+=(e)
        elif [ "${__fvm_kd[__fvm_e]-}" = l ]; then __fvm_q+=(l)
        else __fvm_q+=(f); fi
        __fvm_k+=("$__fvm_e")
    done
    __fvm_cl=(${__fvm_k[@]+"${__fvm_k[@]}"})
    REPLY=$__fvm_s
    if [[ -n ${4-} ]]; then local -n __fvm_ko=$4; __fvm_ko=(${__fvm_q[@]+"${__fvm_q[@]}"}); fi
    (( ${#__fvm_cl[@]} ))
}

# fv.fm._plAct N WHAT MEMBER ARG... — fv.fm._plAsk; done, rc 0 and the panels read again; else rc 1
fv.fm._plAct() {
    local __fvm_s=0
    fv.fm._plAsk "$@" || __fvm_s=$?
    if (( __fvm_s == 1 )); then return 1; fi
    fv.fm._did "$1"
    fv.fm._plDone "$1"
}

# fv.fm._plAsk N WHAT MEMBER ARG... — a member that changes something in the place of panel N, called with the place
# and the ARGs: done, rc 0, or rc 2 when it says so after an Esc; else rc 1: a box with WHAT and the reason, no box after an Esc.
# Put's rc 3: the user is asked, and a Yes stands for what was in the question and for nothing more: with another
# answer of the second call (what is there, or the files, have changed meanwhile) the question comes again
fv.fm._plAsk() {
    local __fvm_s __fvm_t __fvm_n RESULT='' REPLY=''
    local -a __fvm_r=()
    while :; do
        __fvm_s=0
        fv.fm._plCall "${__FV_FM_PO[$1]}" "$3" "${__FV_FM_PD[$1]-}" "${@:4}" ${__fvm_r[@]+"${__fvm_r[@]}"} || __fvm_s=$?
        if (( __fvm_s != 3 )); then break; fi
        __fvm_r=(replace "$REPLY")
        __fvm_t=$RESULT
        if [[ $__fvm_t != *?': '?* ]]; then __fvm_t='files: no names given'; fi
        fv.fm._nm "${__fvm_t#*: }" 300
        __fvm_n=$REPLY
        fv.fm._nm "${__fvm_t%%: *}" 40
        if [[ $REPLY == '1 '* ]]; then __fvm_t="$REPLY is in the archive already: $__fvm_n. Replace it?"
        else __fvm_t="$REPLY are in the archive already: $__fvm_n. Replace them?"; fi
        fv.fm._ask "${__fvmp_t:-Copy}" "$__fvm_t" || return 1
    done
    if (( __fvm_s == 1 )); then fv.fm._msg '%s: %s' "$2" "${RESULT:-no reason given}"; return 1; fi
    # (an Esc, and the member says that it has done it all the same)
    if (( __fvm_s )) && ! [ "$__FV_FM_PLR" = 0 ]; then return 1; fi
    return "$__fvm_s"
}

# fv.fm._plDelete N — F8 in panel N, a plugin's: the marked entries, else the focused one, by its member Remove after one
# question, which says how much is in them where the plugin counts
fv.fm._plDelete() {
    local __fvm_t __fvm_w='' __fvm_f __fvm_d RESULT='' REPLY=''
    local -a __fvm_tg=() fmpd_n=()
    local -n __fvm_nn=__FMFV_${1}_name __fvm_kk=__FMFV_${1}_kind
    fv.fm._targets "$1" __fvm_tg all || return 0
    for __fvm_t in "${__fvm_tg[@]}"; do fmpd_n+=("${__fvm_nn[__fvm_t]}"); done
    if (( ${#__fvm_tg[@]} > 1 )) || [ "${__fvm_kk[__fvm_tg[0]]}" = d ]; then
        if fv.fm._can "$1" count; then
            fv.fm._plCount "$1" fmpd_n || return 0
            __fvm_f=$(( __FV_FM_SZ[0] + __FV_FM_SZ[2] )) __fvm_d=$(( __FV_FM_SZ[1] ))
            # (a folder is one of those counted itself)
            if (( ${#__fvm_tg[@]} == 1 )); then __fvm_d=$(( __fvm_d - 1 )); fi
            if (( __fvm_f )); then
                tformat.fileSize "${__FV_FM_SZ[3]}" >/dev/null || :
                __fvm_w="$__fvm_f files, $RESULT"
                if (( __fvm_f == 1 )); then __fvm_w="1 file, $RESULT"; fi
            elif (( __fvm_d == 1 )); then __fvm_w='1 folder'
            elif (( __fvm_d > 1 )); then __fvm_w="$__fvm_d folders"
            else __fvm_w=empty; fi
            if [ "${__FV_FM_SZ[5]}" = 1 ] && ! [ "$__fvm_w" = empty ]; then __fvm_w="at least $__fvm_w"; fi
            __fvm_w=" ($__fvm_w)"
        else __fvm_w=' with everything in it'; fi
    fi
    fv.fm._plCall "${__FV_FM_PO[$1]}" Source || RESULT=''
    __fvm_t=${RESULT##*/}
    fv.fm._nm "${__fvm_t:-${__FV_FM_PL[$1]}}" 40
    __fvm_t=$REPLY
    if (( ${#fmpd_n[@]} == 1 )); then fv.fm._nm "${fmpd_n[0]}" 48; else REPLY="${#fmpd_n[@]} entries"; fi
    fv.fm._ask Delete "Delete $REPLY$__fvm_w from $__fvm_t?" 'No undo.' || return 0
    fv.fm._plAct "$1" "Cannot delete from $__fvm_t" Remove fmpd_n || :
}

# fv.fm._plRename N — Shift+F6 in panel N, a plugin's: the focused entry, by its member Rename
fv.fm._plRename() {
    local __fvm_e __fvm_o __fvm_x __fvm_sw __fvm_sh RESULT='' REPLY=''
    local -n __fvm_or=__FMFV_${1}_ord __fvm_nn=__FMFV_${1}_name
    fv.fm._pull "$1"
    __fvm_e=${__fvm_or[${__FV_FM_FOC[$1]:-0}]-}
    if [[ -z $__fvm_e ]] || fv.fm._isUp "$1" "$__fvm_e"; then return 0; fi
    __fvm_o=${__fvm_nn[__fvm_e]}
    fv.fm._scr
    fv.fm._nm "$__fvm_o" "$(( __fvm_sw > 64 ? 47 : __fvm_sw - 17 ))"
    fv.fm._cpDlg "Rename $REPLY to:" "$__fvm_o" Rename || return 0
    __fvm_x=$REPLY
    if [ "$__fvm_x" = "$__fvm_o" ]; then return 0; fi
    fv.fm._nm "$__fvm_x" 40
    if fv.fm._plAct "$1" "Cannot rename to $REPLY" Rename "$__fvm_o" "$__fvm_x"; then fv.fm._focus "$1" "$__fvm_x" || :; fi
}

# fv.fm._plPut N O — F5 from panel O, a folder's, into panel N, a plugin's: the caller's fmcp_it, paths of entries of O, by the
# member Put. Refused is the file that the plugin stands on (by what it is, not by its name), what holds it, and what a copy
# into a folder refuses, too: a name that is too long here, a source outside the jail. Done: their marks go
fv.fm._plPut() {
    local RESULT='' REPLY=''
    local -a fmpd_n=()
    fv.fm._plSrcs "${__FV_FM_PT[$1]}" || return 0
    fv.fm._plAct "$1" "Cannot copy to ${__FV_FM_PT[$1]}" Put "${__FV_FM_D[$2]}" fmpd_n || return 0
    fv.fm._did "$2"
    fv.fm._plTaken "$2"
}

# fv.fm._plMove N O — F6 from panel O, a folder's, into panel N, a plugin's: fv.fm._plPut, and then the sources go, as a move to
# another disk deletes them ("move" in fv.fm.copy.sh, 5.): what they are is read before the plugin sees them (fv.fm._plBase), and only
# after the member's own 0, without an Esc, what is still that is deleted (fv.fm._plGone). What kfm could not delete, and
# what no archive gives back, is refused before anything is done. What stays is listed, without a Retry: that would
# copy it again. The caller holds the folder of O (_sh)
fv.fm._plMove() {
    local __fvmp_t=Move __fvm_t=${__FV_FM_PT[$1]} __fvm_s=0 RESULT='' REPLY=''
    local __fvmc_mv=1 __fvmc_w=move __fvmc_fd=-
    local -a fmpd_n=() __fvmc_it=() __fvmc_ok=() __fvmc_rt=() __fvmc_kp=() __fvmc_mk=() __fvmc_dk=() __fvmc_dp=()
    local -a fmmv_a=() fmmv_am_r=() fmmv_am_x=() fmmv_am_i=() fmmv_am_p=() fmmv_am_k=() fmmv_am_z=()
    local -A __fvmc_sd=() __fvmc_pd=()
    fv.fm._plSrcs "$__fvm_t" move || return 0
    fv.fm._plBase "$__fvm_t" || return 0
    fv.fm._plAsk "$1" "Cannot move to $__fvm_t" Put "${__FV_FM_D[$2]}" fmpd_n || __fvm_s=$?
    if (( __fvm_s == 1 )); then return 0; fi
    fv.fm.errNew
    fv.fm._plGone "$1" "$__fvm_s"
    fv.fm._did "$2"
    fv.fm._did "$1"
    fv.fm._plDone "$1"
    fv.fm.errEnd Moved "${#__fvmc_it[@]}"
}

# fv.fm._plBase TITLE — in fv.fm._plMove: its fmcp_it looked at, their manifest and identity lines read (fv.fm._mvBase). rc 1: an
# Esc, or a box: one of them cannot be moved, and why
fv.fm._plBase() {
    local __fvm_k __fvm_j __fvm_p='' __fvm_w='' __fvm_ds=0 __fvm_r=0 RESULT='' REPLY=''
    local -a __fvm_dr=() __fvm_m=()
    __fvmc_it=("${fmcp_it[@]}") __fvmc_ok=("${!fmcp_it[@]}")
    tpath.driveRoots __fvm_dr || __fvm_ds=$?
    if [[ $OSTYPE == linux* ]]; then { mapfile -t __fvm_m < "$__FV_FM_MNI"; } 2>/dev/null || :; fi
    for __fvm_k in "${__fvmc_ok[@]}"; do
        __fvm_p=${__fvmc_it[__fvm_k]} __fvmc_rt[__fvm_k]=c __fvmc_kp[__fvm_k]=''
        fv.fm._mvChk "$__fvm_p"
        if [[ -n $REPLY ]]; then fv.fm._delWhy "$REPLY" "$__fvm_p"; __fvm_w=${REPLY#refused: }
        elif [[ -d $__fvm_p && ! -L $__fvm_p ]] && fv.fm._mvMnt "$__fvm_p"; then __fvm_w='it holds a mount point'; fi
        if [[ -n $__fvm_w ]]; then break; fi
    done
    if [[ -z $__fvm_w ]]; then
        if ! fv.fm.jobNew Move; then return 1; fi
        fv.fm._jbsay Reading
        if ! tjob.stage -p; then __fvm_w='no temporary folder can be made'
        elif ! fv.fm._mvBase; then __fvm_r=1; fi
        if tjob.isCancelled; then __fvm_r=1; fi
        fv.fm.jobEnd || :
        if (( __fvm_r )); then return 1; fi
    fi
    if [[ -z $__fvm_w ]]; then
        for __fvm_j in "${!fmmv_am_k[@]}"; do
            if [[ ${fmmv_am_k[__fvm_j]} == [fdl] ]]; then continue; fi
            __fvm_p=${__fvmc_it[fmmv_am_i[__fvm_j]]} __fvm_w='a pipe, a socket or a device does not come out of an archive again'
            if [[ -n ${fmmv_am_p[__fvm_j]} ]]; then fv.fm._nm "${fmmv_am_p[__fvm_j]}" 60; __fvm_w="$REPLY: $__fvm_w"; fi
            break
        done
    fi
    if [[ -z $__fvm_w ]]; then
        for __fvm_k in "${__fvmc_ok[@]}"; do
            __fvm_p=${__fvmc_it[__fvm_k]} __fvm_w=${__fvmc_kp[__fvm_k]}
            fv.fm._mvDir "${__fvm_p%/*}"
            __fvm_j=${__fvmc_pd[k$REPLY]-}
            if [[ -n $__fvm_w ]]; then break
            elif [[ -n ${fmmv_am_x[__fvm_k]-} ]]; then __fvm_w='it cannot be read whole'; break
            elif [[ -z $__fvm_j ]]; then __fvm_w='kfm cannot tell its files from others here'; break; fi
            REPLY=${__fvmc_sd[k$__fvm_p]-}
            if ! [ "${REPLY%% *}" = "${__fvm_j%% *}" ]; then __fvm_w='it is a mount point'; break; fi
        done
    fi
    if [[ -z $__fvm_w ]]; then return 0; fi
    fv.fm._nm "${__fvm_p##*/}" 40
    fv.fm._msg 'Cannot move %s to %s: %s' "$REPLY" "$1" "$__fvm_w"
    return 1
}

# fv.fm._plGone N ESC — in fv.fm._plMove, what it moves is in the place of panel N now: the sources deleted, as fv.fm._mvDel does
# it; the copy that a source must have is the file the plugin stands on. ESC not 0, or anything that is not known: they
# stay. Each that is there still is listed
fv.fm._plGone() {
    local __fvm_k __fvm_j __fvm_w='' __fvm_r=0 __fvmw_i=0 __fvmw_ph=0 __fvmw_g=0 __fvmw_ar RESULT='' REPLY=''
    local -a __fvm_ix=() __fvmw_go=() __fvmw_gl=() __fvmw_dl=() fmmv_bm_r=() fmmv_bm_x=() fmmv_bm_i=() fmmv_bm_p=() fmmv_bm_k=() fmmv_bm_z=()
    local -A __fvmw_gr=() __fvmw_tp=()
    fv.fm._plCall "${__FV_FM_PO[$1]}" Source || RESULT=''
    __fvmw_ar=${RESULT:-/}
    __fvm_ix=("${!__fvmc_mk[@]}")
    if (( $2 )); then __fvm_w=cancelled
    elif ! fv.fm.jobNew Move; then __fvm_w='another job is open'
    else
        fv.fm._jbsay "Deleting the source$__FV_FM_DOTS"
        if ! tjob.stage -p; then __fvm_w='no temporary folder can be made'
        elif ! fv.fm._mvFold; then __fvm_w=cancelled
        else
            # (the manifest against itself, in places that are nowhere, for an item that is its own copy is refused: the files and
            # folders of the items that fv.fm._mvFold has passed)
            fmmv_bm_r=("${!fmmv_am_r[@]}"); fmmv_bm_r=("${fmmv_bm_r[@]/#//dev/null/}")
            fmmv_bm_x=("${fmmv_am_x[@]}") fmmv_bm_i=("${fmmv_am_i[@]}") fmmv_bm_p=("${fmmv_am_p[@]}") fmmv_bm_k=("${fmmv_am_k[@]}") fmmv_bm_z=("${fmmv_am_z[@]}")
            ttreecmp.compare -a -1 fmmv_am fmmv_bm - || __fvm_r=$?
        fi
        if [[ -n $__fvm_w ]]; then :
        elif (( __fvm_r )); then
            __fvm_w='what it holds could not be listed'
            if (( __fvm_r == 1 )); then __fvm_w=cancelled; fi
        else
            __fvmw_dl=(${TTREECMP_FOLDERS[@]+"${TTREECMP_FOLDERS[@]}"})
            { tjob.work fv.fm._mvDw && fv.fm._mvRmd && ! tjob.isCancelled; } || __fvm_r=1
        fi
        fv.fm.jobEnd || :
    fi
    for __fvm_k in "${__fvmc_ok[@]}"; do
        __fvm_j=${__fvmc_it[__fvm_k]}
        # (what the source folder holds now decides)
        if ! fv.fm._cfIs "$__fvm_j"; then continue; fi
        REPLY=${__fvmc_kp[__fvm_k]:-$__fvm_w}
        if [[ -n $REPLY ]]; then REPLY="source kept: $REPLY"
        elif (( __fvm_r )); then REPLY='the source may be deleted in part (cancelled)'
        elif [[ -d $__fvm_j && ! -L $__fvm_j ]]; then REPLY='a part of the source is left: it changed or came during the move, or could not be deleted'
        else REPLY='source kept: it changed during the move, or could not be deleted'; fi
        fv.fm.errAdd "$__fvm_j" "it is in the archive now; $REPLY"
    done
}

# fv.fm._plSrcs [TITLE [move]] — the caller's fmcp_it, paths of entries of one folder, can be copied into the plugin's panel TITLE (refused is
# also what a panel has open), or packed: its fmpd_n = their names. rc 1: a box with a name and the reason
fv.fm._plSrcs() {
    local __fvm_p __fvm_w=''
    for __fvm_p in "${fmcp_it[@]}"; do
        if fv.fm._lgIs "$__fvm_p"; then __fvm_w=$__FV_FM_LONGNM
        elif ! fv.fm._jail "$__fvm_p" || { [[ -n ${1-} && ! -L $__fvm_p ]] && fv.fm._srcHit "$__fvm_p"; }; then fv.fm._delWhy "$REPLY"; __fvm_w=${REPLY#refused: }; fi
        if [[ -n $__fvm_w ]]; then
            fv.fm._nm "${__fvm_p##*/}" 40
            if [[ -n ${1-} ]]; then fv.fm._msg 'Cannot %s %s to %s: %s' "${2:-copy}" "$REPLY" "$1" "$__fvm_w"
            else fv.fm._msg 'Cannot pack %s: %s' "$REPLY" "$__fvm_w"; fi
            return 1
        fi
        fmpd_n+=("${__fvm_p##*/}")
    done
}

# fv.fm._plTaken N — the marks go from the entries fmpd_n of panel N
fv.fm._plTaken() {
    local __fvm_p __fvmc_pn=$1
    local -n __fvm_mk=__FMFV_${1}_marks
    for __fvm_p in "${fmpd_n[@]}"; do if [[ -n ${__fvm_mk[$__fvm_p]-} ]]; then __fvm_mk["$__fvm_p"]=''; fi; done
    fv.fm._unMarks
}

# fv.fm._delete — F8 in the active panel (stage 17; in a plugin's: fv.fm._plDelete): fv.fm._targets, then
# fv.fm._confirm, then the engine, fv.fm.delItems (the job, the error list,
# both panels read again), over the confirmed entries as paths (fv.fm._epath:
# the panel's folder joined with each name, never a trailing `/`), each
# with the kind the question saw — the panel's, and for a folder whether
# the X10 question was asked (fv.fm._confirm's KINDS) —: an entry that is
# something else by then is refused (critic M2: a stale panel never skips
# the X10 question). Before the question the panel's folder is held open
# (tjob.hold, no fork) and its /dev/fd/FD (tjob.heldRef) is the engine's reference (-ef: a
# folder renamed or replaced by another of the same path while the box waits
# is not the reference; the batches run in it); where that cannot be (no
# read right) the reference is the path, a weaker check; where /dev/fd/FD
# does not name the folder (tjob.heldTells: macOS) tjob.hold keeps its physical path
# with the fd (tjob.held). The fd is closed when the engine
# returns (its Retry runs inside, before that), and a Retry hook naming it
# is dropped (critic L5). A flag probe that ended `?` (unproven) runs again
# (critic L5, round 2). Where kfm cannot read devices (find without -printf,
# tjob.findPrints, and no stat that reads one, JSD not 1 or 2) the first question says
# so (DNOX), whatever the flag (BSD -x does not stop at an operand that is
# itself a mount point). No target (`..`): nothing, silently; targets that S7 keeps and
# none other: a message box saying so
fv.fm._delete() {
    local __fvm_an __fvm_d __fvm_e __fvm_f='' __fvm_ref __fvm_n=$__FV_FM_DNOTE RESULT=''
    local -a __fvm_tg=() fmdl_kk=() fmdl_it=() fmdl_kd=() __fvml_fn=() __fvml_du=()
    fv.fm._act
    if [[ -z $__fvm_an ]]; then return 0; fi
    if [[ -n ${__FV_FM_PL[$__fvm_an]-} ]]; then fv.fm._plDelete "$__fvm_an"; return 0; fi
    if ! fv.fm._targets "$__fvm_an" __fvm_tg; then
        if (( REPLY )); then fv.fm._msg '%s' 'Cannot delete: a folder that holds this panel, or a root'; fi
        return 0
    fi
    fv.fm._lgNames "$__fvm_an" __fvm_tg
    if (( ! ${#__fvm_tg[@]} )); then return 0; fi
    # (one target a plugin stands on: one box, no question, no hold)
    if (( ${#__fvm_tg[@]} == 1 )) && fv.fm._srcStop "$__fvm_an" "${__fvm_tg[@]}" delete; then return 0; fi
    __fvm_d=${__FV_FM_D[$__fvm_an]} __fvm_ref=${__FV_FM_D[$__fvm_an]}
    tjob.hold "$__fvm_d" || :
    __fvm_f=$RESULT
    if [[ -n $__fvm_f ]]; then tjob.heldRef "$__fvm_f"; __fvm_ref=$RESULT; fi
    # (a probe that ended `?` — unproven — is run again at each F8: critic L5)
    if [ "$__FV_FM_JRX" = "?" ]; then __FV_FM_JRX='' __FV_FM_JRP=''; fi
    fv.fm._delRx || :
    # (no device source — find without -printf, no stat that reads one —: the scan cannot tell a mount point, whatever the flag)
    if ! tjob.findPrints && ! [[ $__FV_FM_JSD == [12] ]]; then __fvm_n+=$'\n'$__FV_FM_DNOX; fi
    if fv.fm._confirm "$__fvm_an" __fvm_tg "$__fvm_n" fmdl_kk; then
        for __fvm_e in "${!__fvm_tg[@]}"; do
            fv.fm._lgPath "$__fvm_an" "${__fvm_tg[__fvm_e]}" || continue
            fmdl_it+=("$REPLY") fmdl_kd+=("${fmdl_kk[__fvm_e]-}")
        done
        fv.fm._did "$__fvm_an"
        fv.fm.delItems fmdl_it "$__fvm_ref" fmdl_kd || :
    fi
    if [[ -n $__fvm_f ]]; then
        exec {__fvm_f}<&-
        if [ "${__FV_FM_EH[0]-}" = fv.fm._delRetry ] && [ "${__FV_FM_EH[1]-}" = "$__fvm_ref" ]; then __FV_FM_EH=(); fi
    fi
    return 0
}

# ---- kfm's jobs: the runner with a box, a jail and long names ------------------------------
# What kfm adds to the job runner (kcl/tjob), by its calls alone: the names its engines
# use (fv.fm.jobNew, jobStage, jobRun, jobEnd: they answer in REPLY, as all of kfm's own do, and keep
# RESULT, in which the runner answers), the box that shows a job
# (TFmProgress) and the polls. With an application live those come from TFmApp.Idle
# and, after an event when one is due (a held key, D40), from TFmApp.GetEvent,
# behind the modal TFmProgress (fv.fm._jdlg: one box a job, executed again by each
# jobRun, drawn at most 10 times a second); without one (headless: the tests' path)
# from fv.fm._jonw itself.
#
# How the stages call it: delete (17, fv.fm.delItems): jobNew Delete;
# tjob.scan items (rc 1: cancelled; the TJOB_MOUNTS mount check); tjob.split + tjob.add -w
# (rm -rf [--one-file-system | -x] -- items…); jobRun; the `-e` check per
# item; jobEnd. Copy (18, fv.fm.copyItems): jobNew Copy; jobStage T (REPLY =
# S); tjob.scan; tjob.split + tjob.add -w -c T FD -k (cp -R -P -p [-v] -- /SRC… ./S/);
# jobRun (rc 1: cancelled, staging gone: done); ttreecmp.read and ttreecmp.compare
# over the items of failed batches; the finish as more batches of the same
# job (tjob.keep: a cancel leaves S to jobEnd; mv -n -- ./S/NAME… ./;
# jobRun); jobEnd; its conflicts (19): fv.fm._cfAll after the scan, and
# the finish's batches in T's folders (BTF, BLF). Move (20) runs its tools the same way.

# fv.fm.jobNew [-s] [-t] [--] TITLE — a job of kfm's (tjob.new -m kfm: the names `.kfm-job-…` on the disk, `kfm: …` in
# the messages; -s, -t as tjob.new's; rc 1 one is open, nothing changed), TITLE its box's title. The options end at
# the first other word or at `--`. Emptied with it: the box (one that a job ended without kfm has left is deleted
# first), what kfm notes of a batch by its number, the index of the job's messages (fv.fm._eidx)
fv.fm.jobNew() {
    local RESULT='' __fvm_s='' __fvm_t=''
    while :; do
        if [ "${1-}" = -s ]; then __fvm_s=-s; shift
        elif [ "${1-}" = -t ]; then __fvm_t=-t; shift
        else
            if [ "${1-}" = -- ]; then shift; fi
            break
        fi
    done
    tjob.new ${__fvm_s:+"$__fvm_s"} ${__fvm_t:+"$__fvm_t"} -m kfm || return 1
    if ! tjob.onWait fv.fm._jonw || ! tjob.onRemove fv.fm._jonrm; then tjob.end || :; return 1; fi
    __FV_FM_JSEQ=$(( __FV_FM_JSEQ + 1 ))
    fv.fm._jbox0
    __FV_FM_JB=([title]=${1-} [dlg]='' [late]=0 [say]='' [lines]=0 [pcur]='' [last]=0 [drawn]=0 [epolls]=0 [plug]='' [born]='')
    __FV_FM_BTX=() __FV_FM_BTF=() __FV_FM_BLF=() __FV_FM_BSH=() __FV_FM_BSF=() __FV_FM_EX=() __FV_FM_EXN=0 __FV_FM_EXL=''
}

# fv.fm.jobStage T — the staging folder in T (tjob.stage), where the jail allows it:
# rc 0, REPLY its path; rc 1, REPLY: busy, notdir (none there, or no absolute path), then fv.fm._jailD's word (S8 for T, once per job: FM-N2), mkdir
fv.fm.jobStage() {
    local RESULT=''
    tjob.get stage
    if [[ -n $RESULT ]] || ! tjob.isOpen || tjob.isRunning || tjob.isCancelled; then REPLY=busy; return 1; fi
    if ! [[ -d ${1-} ]]; then REPLY=notdir; return 1; fi
    REPLY=busy
    fv.fm._jailD "$1" || return 1
    if tjob.stage "$1"; then REPLY=$RESULT; return 0; fi
    # (rc 2, a T that is no absolute path, has no word)
    tjob.get why
    REPLY=${RESULT:-notdir}
    return 1
}

# fv.fm.jobRun — the batches not run yet (tjob.run: rc; REPLY how many of the job's tools failed, kept
# with rc 3); fv.fm._jonw drives the polls. (Its own local is no __fvm_ name: a work function under it
# writes into those of its caller)
fv.fm.jobRun() {
    local RESULT='' __fvmj_r=0
    tjob.run || __fvmj_r=$?
    if (( __fvmj_r != 3 )); then tjob.get fail; REPLY=$RESULT; fi
    return "$__fvmj_r"
}

# fv.fm.jobEnd — the job closed (tjob.end: rc; REPLY its word, '' with rc 0): a job that runs cancelled
# first, then its box deleted, then the staging folder
fv.fm.jobEnd() {
    local RESULT=''
    tjob.isOpen || return 0
    if tjob.isRunning; then tjob.cancel; fi
    fv.fm._jbox0
    if tjob.end; then REPLY=''; return 0; fi
    tjob.get why
    REPLY=$RESULT
    return 1
}

# fv.fm._jbsay TEXT — the item row of the job's box, for a tool's batch without a text of
# its own (BTX): TEXT, until a progress line comes that is newer than this
# call. REPLY and RESULT kept
fv.fm._jbsay() {
    local RESULT=''
    tjob.get lines
    __FV_FM_JB[say]=$1 __FV_FM_JB[pcur]='' __FV_FM_JB[lines]=$RESULT
}
# fv.fm._jblate US — the job's box comes only when it runs for longer than US (fv.fm._jquiet)
fv.fm._jblate() { __FV_FM_JB[late]=$1; }

# fv.fm._jonw — the polls of a run (tjob.onWait): with an application live behind
# TFmProgress (fv.fm._jdlg), a job with JB[late] and no box yet first without it
# (fv.fm._jquiet: with a box on the desktop, from an earlier run, an idle tick of a
# quiet one would end that box, not modal, and kfm with it); else here (tjob.poll 1,
# JTICK after each poll). JB[born]: when the job first ran. A plugin's job is run by
# its member: its IFS and set options are not the box's
fv.fm._jonw() {
    __FV_FM_JB[last]=0
    if [[ -z ${__FV_FM_JB[born]-} ]]; then __FV_FM_JB[born]=${EPOCHREALTIME//[!0123456789]/}; fi
    if [[ -n ${__FV_FM_JB[plug]-} ]]; then
        local - IFS=$' \t\n'
        set +e +u +f +C +a +o pipefail +o posix
    fi
    if [[ -n ${FV_APP-} && -n ${__FV_VW_LIVE[$FV_APP]-} && -n ${FV_DESKTOP-} && -n ${__FV_VW_LIVE[$FV_DESKTOP]-} ]]; then
        if [[ -z ${__FV_FM_JB[dlg]-} ]] && (( ${__FV_FM_JB[late]:-0} )); then fv.fm._jquiet "${__FV_FM_JB[late]}"; fi
        if tjob.isRunning; then fv.fm._jdlg; fi
        return 0
    fi
    while tjob.isRunning; do
        tjob.poll 1
        if [[ -n $__FV_FM_JTICK ]]; then "$__FV_FM_JTICK" || :; fi
    done
}

# fv.fm._jonrm PATH — what is left of a staging folder (tjob.onRemove; here and in the
# watchdog): names in it that are longer than the runtime's, by Windows' rd
fv.fm._jonrm() {
    local -a __fvml_c=()
    if [[ $OSTYPE == cygwin* || $OSTYPE == msys* ]] && fv.fm._lgCmd __fvml_c rd "$1"; then tjob.tool /dev/null "${__fvml_c[@]}" || :; fi
}

# fv.fm._late T US — rc 0: US microseconds have gone since T, or T is still
# to come (the clock was set back: what waits for a time must not wait for
# that one)
fv.fm._late() {
    local __fvm_d=$(( ${EPOCHREALTIME//[!0123456789]/} - $1 ))
    (( __fvm_d >= $2 || __fvm_d < 0 ))
}

# fv.fm._jquiet US — the running job polled without its box for at most US
# (JB[late]; a count, "counting" in fv.fm.panel.sh: a short one must not flash a box).
# The waits are reads of a key: the first event ends them — it goes back to
# fv.drivers' slot, for the panel when the job ends in time; the box would
# swallow it (Space, Down, Space typed fast), so with a key waiting it comes
# only after 4 times US — and an Esc or Ctrl+C brings the box at once (which cancels on it).
# A plugin's job counts US from its first run (JB[born]), a key typed for all its runs
# (JB[typed]), and drops a mouse press
fv.fm._jquiet() {
    local __fvm_0=${EPOCHREALTIME//[!0123456789]/} __fvm_k=0 __fvm_z
    # (a plugin's job: the time of the job, not of a run, and a key counts for all its runs)
    if [[ -n ${__FV_FM_JB[plug]-} ]]; then __fvm_0=${__FV_FM_JB[born]:-$__fvm_0} __fvm_k=${__FV_FM_JB[typed]:-0}; fi
    printf -v __fvm_z '0.%06d' "$(( __FV_FM_JTF < 20000 ? 20000 : __FV_FM_JTF ))"
    while tjob.isRunning && ! fv.fm._late "$__fvm_0" "$(( $1 * (__fvm_k ? 4 : 1) ))"; do
        tjob.poll 0
        if (( __fvm_k )) || ! tjob.isRunning; then continue; fi
        tjob.guard "$__fvm_z"
        fv.app._progGetEvent "$FV_APP" "$__fvm_z" || { tjob.guard; return 0; }
        tjob.guard
        # (put back, it does not come to fv.fm._press again: here)
        if [ "$FV_EV_WHAT" = evMouseDown ]; then
            # (a plugin's job: dropped — put back, it pressed Cancel where the box came up)
            if [[ -n ${__FV_FM_JB[plug]-} ]]; then continue; fi
            fv.fm._press
        fi
        if [ "${FV_EV_WHAT:-evNothing}" = evNothing ]; then continue; fi
        fv.drivers.putEvent
        if [ "$FV_EV_WHAT" = evKeyDown ] && [[ $FV_EV_KEY == kbEsc || $FV_EV_KEY == kbCtrlC ]]; then return 0; fi
        __fvm_k=1 __FV_FM_JB[typed]=1
    done
}

# fv.fm._jdlg — the TUI run: TFmProgress over the middle of the desktop (64
# wide, 9 high: fv.fm._msg's frame; the title, the current item, `n of N`,
# the bar, [Cancel] — not the default button: Enter does nothing, L5),
# inserted on the desktop (it shows while a run goes on without keys) and
# executed: the polls come from TFmApp.Idle / GetEvent, the job's end closes
# it (cmOK). Closed with the job running: by Esc, Ctrl+C, [Cancel] (a click,
# Alt+C) — the job cancelled (tjob.cancel); by the end of the key input
# (headless) — the job runs on to its end without keys (tjob.poll 1,
# each change shown: fv.dlg's gauge's rule), as it does when the dialog
# cannot be made. A plugin's job (JB[plug]) is cancelled at the end of the input
# too, and every cancel here marks PLX; its title is foreign text: cut to the box. One dialog a job: it stays on the desktop (not modal, no
# event is read) when the batches are done, the job's next fv.fm.jobRun
# executes it again, with the rows of the new phase; fv.fm._jbox0 deletes it.
# One that does not fit the screen any more, or is narrower than a new one
# (fv.fm._jfit: a resize), is replaced by a new one: before it is executed,
# and in the middle of a run (fv.fm._jtick ends it with JB[redo] 1). Wider
# than the screen it would be under the cover, where Esc does not reach it
fv.fm._jdlg() {
    local __fvm_w __fvm_x __fvm_y __fvm_d __fvm_i __fvm_sw __fvm_sh __fvm_t
    while :; do
        __fvm_d='' __FV_FM_JB[redo]=''
        if ! fv.fm._jfit; then fv.fm._jbox0; fi
        if [[ -n ${__FV_FM_JB[dlg]} && -n ${__FV_VW_LIVE[${__FV_FM_JB[dlg]}]-} ]]; then
            __fvm_d=${__FV_FM_JB[dlg]}
            fv.fm._jshow
            fv.views.execView "$FV_DESKTOP" "$__fvm_d" || :
        else
            __fvm_t=${__FV_FM_JB[title]-}
            if [[ -n ${__FV_FM_JB[plug]-} ]]; then fv.fm._nm "$__fvm_t" "$(( __fvm_w - 16 ))"; __fvm_t=$REPLY; fi
            if fv.views._newReserved "$FV_DESKTOP" fmjob TFmProgress "$__fvm_x" "$__fvm_y" "$(( __fvm_x + __fvm_w ))" "$(( __fvm_y + 9 ))" "$__fvm_t"; then
                __fvm_d=$RESULT
                for __fvm_i in 0 1 2; do
                    fv.views._newReserved "$__fvm_d" "t$__fvm_i" TStaticText 2 "$(( __fvm_i + 2 ))" "$(( __fvm_w - 2 ))" "$(( __fvm_i + 3 ))" '' || :
                    fv.views.insert "$__fvm_d" "$RESULT" || :
                    __FV_FM_JB[t$__fvm_i]=$RESULT __FV_FM_JB[s$__fvm_i]=''
                done
                __fvm_x=$(( (__fvm_w - 12) / 2 ))
                fv.views._newReserved "$__fvm_d" cancel TButton "$__fvm_x" 6 "$(( __fvm_x + 12 ))" 8 '~C~ancel' cmCancel "$FV_BF_NORMAL" || :
                fv.views.insert "$__fvm_d" "$RESULT" || :
                __FV_FM_JB[dlg]=$__fvm_d __FV_FM_JB[pcur]=''
                fv.fm._jshow
                fv.views.insert "$FV_DESKTOP" "$__fvm_d" || :
                fv.views.execView "$FV_DESKTOP" "$__fvm_d" || :
            fi
        fi
        if [[ -z $__fvm_d || -z ${__FV_FM_JB[redo]} ]] || (( __FV_VW_EOF )) || ! tjob.isRunning; then break; fi
    done
    if tjob.isRunning; then
        if [[ -n ${__FV_FM_JB[plug]-} ]] && { [[ -n $__fvm_d ]] || (( __FV_VW_EOF )); }; then
            tjob.cancel
            __FV_FM_PLX=1
        elif [[ -z $__fvm_d ]] || (( __FV_VW_EOF )); then
            while tjob.isRunning; do tjob.poll 1; fv.fm._jshow; fv.views._showNow; done
        else tjob.cancel; fi
    fi
    tjob.get state
    if ! [ "$RESULT" = done ]; then fv.fm._jbox0; fi
}

# fv.fm._jfit — the caller's __fvm_w / __fvm_x / __fvm_y = the width and place
# of a new dialog of the job's on this screen; rc 1: there is one, not that
# wide or partly off the screen
fv.fm._jfit() {
    fv.fm._scr
    __fvm_w=$(( __fvm_sw > 64 ? 64 : __fvm_sw )) __fvm_y=$(( (__fvm_sh - 9) / 2 ))
    __fvm_x=$(( (__fvm_sw - __fvm_w) / 2 ))
    if (( __fvm_y < 0 )); then __fvm_y=0; fi
    if [[ -z ${__FV_FM_JB[dlg]-} || -z ${__FV_VW_LIVE[${__FV_FM_JB[dlg]}]-} ]]; then return 0; fi
    local -n __fvm_dd=${__FV_FM_JB[dlg]}_data
    local __fvm_bx=${__fvm_dd[OriginX]:-0} __fvm_by=${__fvm_dd[OriginY]:-0}
    (( ${__fvm_dd[SizeX]:-0} == __fvm_w && __fvm_bx >= 0 && __fvm_by >= 0 && __fvm_bx + __fvm_w <= __fvm_sw && (__fvm_by + 9 <= __fvm_sh || ! __fvm_by) ))
}

# fv.fm._jbox0 — the job's dialog deleted, when there is one: before a
# question of the job's own (it stands alone on the panels), at a cancel, a
# stop and the job's end; the next fv.fm._jdlg makes a new one
fv.fm._jbox0() {
    local __fvm_d=${__FV_FM_JB[dlg]-} __fvm_r=${RESULT-}
    if [[ -z $__fvm_d ]]; then return 0; fi
    __FV_FM_JB[dlg]=''
    if [[ -n ${__FV_VW_LIVE[$__fvm_d]-} ]]; then "$__fvm_d.delete" || :; fi
    RESULT=$__fvm_r
}

# fv.fm._jshow — the dialog's rows from the job (tjob.state), each drawn only when its
# text changed (fv.fm._jset). A scan's batch: `Scanning…`, `E entries` (the
# count so far), the bar by the items reached. A tool's: the current item —
# fv.fm._jsrc of the last progress line cut from the left to the row
# (fv.fm._lcut: the name's end shows), `…` when it gives none — before any
# progress line, or any since fv.fm._jbsay, BTX[b], the running batch's own text (stage 18: a cp without
# -v), else JB[say], when set (stage 17: `Deleting…`, rm has no -v);
# `n of N`; a manifest's (stage 16), a work batch's: `Verifying…`, `n of N`; a
# count's: `Counting…`, `E entries`, no bar; the
# bar (fv.dlg's TDlgGauge's look; ASCII mode # and :).
# A plugin's job (JB[plug]): a scan as above, every other batch alike (-i and -l
# too): the first row the progress line, else what the plugin said, else the
# tool's name (fv.fm._jwho); with one batch in the job the seconds since its first
# run and no bar, with more — or a work batch that says how many — `n of N` and the bar
fv.fm._jshow() {
    local __fvm_d=${__FV_FM_JB[dlg]-} __fvm_n __fvm_m __fvm_w __fvm_t __fvm_f __fvm_p=0 RESULT='' REPLY=''
    local __fvm_a='█' __fvm_e='░'
    local -A __fvm_st=()
    if [[ -z $__fvm_d || -z ${__FV_VW_LIVE[$__fvm_d]-} ]]; then return 0; fi
    local -n __fvm_dd=${__fvm_d}_data
    __fvm_w=$(( ${__fvm_dd[SizeX]:-4} - 4 ))
    tjob.state __fvm_st
    __fvm_n=${__fvm_st[n]} __fvm_m=${__fvm_st[of]}
    if [ "${__fvm_st[kind]}" = scan ]; then
        fv.fm._jset 0 "Scanning$__FV_FM_DOTS"
        fv.fm._jset 1 "${__fvm_st[ents]} entries"
    elif [[ -n ${__FV_FM_JB[plug]-} ]]; then
        if (( __fvm_st[lines] == ${__FV_FM_JB[lines]:-0} )); then __fvm_st[cur]=''; fi
        if [[ -z ${__fvm_st[cur]} ]]; then
            fv.fm._jwho "${__fvm_st[b]}" "$__fvm_w"
            fv.fm._jset 0 "$REPLY"
            __FV_FM_JB[pcur]=''
        elif ! [ "${__fvm_st[cur]}" = "${__FV_FM_JB[pcur]-}" ]; then
            __FV_FM_JB[pcur]=${__fvm_st[cur]} __fvm_t=$__FV_FM_ELL
            if fv.fm._jsrc "${__fvm_st[cur]}"; then fv.fm._lcut "$REPLY" "$__fvm_w"; __fvm_t=$REPLY; fi
            fv.fm._jset 0 "$__fvm_t"
        fi
        tjob.count
        # (one batch: the seconds, but a work batch that says how many: `n of N`)
        if (( RESULT == 1 )) && ! { [ "${__fvm_st[kind]}" = work ] && (( __fvm_m > 0 )); }; then
            __fvm_t=${EPOCHREALTIME//[!0123456789]/}
            __fvm_t=$(( (__fvm_t - ${__FV_FM_JB[born]:-$__fvm_t}) / 1000000 ))
            fv.fm._jset 1 "$(( __fvm_t > 0 ? __fvm_t : 0 )) s"
            fv.fm._jset 2 ''
            return 0
        fi
        # (-i with -l: n counts progress lines alone, the batches done are b)
        if [ "${__fvm_st[kind]}" = own ]; then
            if (( __fvm_n < __fvm_st[b] )); then __fvm_n=${__fvm_st[b]}; fi
            if (( __fvm_n > __fvm_m )); then __fvm_n=$__fvm_m; fi
        fi
        fv.fm._jset 1 "$__fvm_n of $__fvm_m"
    elif [ "${__fvm_st[kind]}" = inner ] || [ "${__fvm_st[kind]}" = work ]; then
        fv.fm._jset 0 "Verifying$__FV_FM_DOTS"
        fv.fm._jset 1 "$__fvm_n of $__fvm_m"
    elif [ "${__fvm_st[kind]}" = own ]; then
        # (a count: nobody knows the end, so no bar)
        fv.fm._jset 0 "Counting$__FV_FM_DOTS"
        fv.fm._jset 1 "$__FV_FM_SZN entries"
        return 0
    else
        # (a progress line from before fv.fm._jbsay shows nothing)
        if (( __fvm_st[lines] == ${__FV_FM_JB[lines]:-0} )); then __fvm_st[cur]=''; fi
        __fvm_t=${__FV_FM_BTX[__fvm_st[b]]-${__FV_FM_JB[say]-}}
        if [[ -z ${__fvm_st[cur]} && -n $__fvm_t ]]; then fv.fm._jset 0 "$__fvm_t"
        elif ! [ "${__fvm_st[cur]}" = "${__FV_FM_JB[pcur]-}" ]; then
            __FV_FM_JB[pcur]=${__fvm_st[cur]} __fvm_t=$__FV_FM_ELL
            if fv.fm._jsrc "${__fvm_st[cur]}"; then fv.fm._unTx "$REPLY"; fv.fm._lcut "$REPLY" "$__fvm_w"; __fvm_t=$REPLY; fi
            fv.fm._jset 0 "$__fvm_t"
        fi
        fv.fm._jset 1 "$__fvm_n of $__fvm_m"
    fi
    if (( FV_VIDEO_ASCII )); then __fvm_a='#' __fvm_e=':'; fi
    # (6, not 5: a static text breaks a line that reaches its width, and the percent was lost)
    __fvm_w=$(( __fvm_w - 6 ))
    if (( __fvm_w < 0 )); then __fvm_w=0; fi
    if (( __fvm_m > 0 )); then __fvm_p=$(( 100 * __fvm_n / __fvm_m )); fi
    __fvm_f=$(( __fvm_w * __fvm_p / 100 ))
    printf -v __fvm_t '%*s' "$__fvm_f" ''
    printf -v __fvm_m '%*s' "$(( __fvm_w - __fvm_f ))" ''
    printf -v __fvm_f ' %3d%%' "$__fvm_p"
    fv.fm._jset 2 "${__fvm_t// /$__fvm_a}${__fvm_m// /$__fvm_e}$__fvm_f"
}

# fv.fm._jset K TEXT — the dialog's row K (its TStaticText JB[tK]) shows
# TEXT; drawn only when TEXT is not what it shows (JB[sK])
fv.fm._jset() {
    local __fvm_v=${__FV_FM_JB[t$1]-}
    if [ "${__FV_FM_JB[s$1]-}" = "$2" ] || [[ -z $__fvm_v || -z ${__FV_VW_LIVE[$__fvm_v]-} ]]; then return 0; fi
    __FV_FM_JB[s$1]=$2
    printf -v "${__fvm_v}_data[Text]" '%s' "$2"
    fv.views.drawView "$__fvm_v" || :
}

# fv.fm._jwho B W — REPLY = the first row of a plugin's box while it has no
# progress line, cut to W cells: what the plugin said (fv.fm._jbsay), else the name
# of batch B's tool (B past the last: of the last), '' for `sh` and a work batch
fv.fm._jwho() {
    local RESULT='' __fvm_b=$1 __fvm_t=${__FV_FM_JB[say]-}
    if [[ -z $__fvm_t ]]; then
        tjob.count
        if (( __fvm_b >= RESULT )); then __fvm_b=$(( RESULT - 1 )); fi
        if tjob.toolOf "$__fvm_b" && ! [ "$RESULT" = sh ]; then __fvm_t=$RESULT; fi
    fi
    fv.fm._nm "$__fvm_t" "$2"
}

# fv.fm._jwhy — the caller's __fvm_w = one line for the user about the job of this
# call (TFmPlugin.Why), '' when no tool failed or there was no job: of the first
# batch whose status is not 0 and that is no -i one, else of the first such -i one:
# status 126 or 127 its first line whole; else its first line without `TOOL: `;
# else what the status says. At most 1000 characters, control characters `?`
fv.fm._jwhy() {
    __fvm_w=''
    # (the job of this call, and no newer one since: kfm's, or a nested call's)
    [[ -n $__FV_FM_PLJ && $__FV_FM_PLJ == "$__FV_FM_JSEQ" ]] || return 0
    local RESULT='' REPLY='' __fvm_n __fvm_b __fvm_x='' __fvm_i='' __fvm_t __fvm_s __fvm_l=''
    tjob.count
    __fvm_n=$RESULT
    for (( __fvm_b = 0; __fvm_b < __fvm_n; __fvm_b++ )); do
        # (a batch that never ran has no status; '' is a tool that could not be killed)
        [[ -n ${TJOB_STATUS[__fvm_b]+x} ]] || continue
        if [ "${TJOB_STATUS[__fvm_b]}" = 0 ]; then continue; fi
        tjob.toolOf "$__fvm_b" || :
        if [ "$REPLY" = info ]; then __fvm_i=${__fvm_i:-$__fvm_b}; continue; fi
        __fvm_x=$__fvm_b
        break
    done
    __fvm_x=${__fvm_x:-$__fvm_i}
    [[ -n $__fvm_x ]] || return 0
    tjob.toolOf "$__fvm_x" || :
    __fvm_t=$RESULT
    if [[ -z $__fvm_t ]] || [ "$__fvm_t" = sh ]; then __fvm_t='the tool'; fi
    __fvm_s=${TJOB_STATUS[__fvm_x]}
    for __fvm_b in "${!TJOB_LINES[@]}"; do
        if [ "${TJOB_LINES_BATCH[__fvm_b]}" = "$__fvm_x" ]; then __fvm_l=${TJOB_LINES[__fvm_b]}; break; fi
    done
    if [ "$__fvm_s" = 126 ] || [ "$__fvm_s" = 127 ]; then __fvm_w=${__fvm_l:-"$__fvm_t cannot be run"}
    elif [[ -n $__fvm_l ]]; then __fvm_w=${__fvm_l#"$__fvm_t: "}
    elif [[ -z $__fvm_s ]]; then __fvm_w="$__fvm_t could not be stopped"
    elif (( __fvm_s == 125 )); then __fvm_w="$__fvm_t was not started"
    elif (( __fvm_s == 254 )); then __fvm_w="$__fvm_t: its status was lost"
    elif (( __fvm_s >= 129 && __fvm_s <= 192 )); then __fvm_w="$__fvm_t was killed (signal $(( __fvm_s - 128 )))"
    else __fvm_w="$__fvm_t ended with status $__fvm_s"; fi
    __fvm_w=${__fvm_w//[[:cntrl:]]/?}
    __fvm_w=${__fvm_w:0:1000}
}

# fv.fm._jsrc LINE — REPLY = the item a progress line names, for the dialog
# only (§6.3: nothing decides by it), crude and bounded (M3): in the C
# locale, of LINE's last 256 bytes the text after the last ` -> ` there
# (the destination, or its end), its quotes (`$'`, `'`, `"`) dropped, its
# last component; there \NNN (octal) is the byte, another \X `?`. rc 1: no
# ` -> ` in LINE, or nothing left (`…`)
fv.fm._jsrc() {
    [[ ${LC_ALL[@]@a} == *r* ]] || local LC_ALL=C
    local __fvm_s=$1 __fvm_c
    [[ $__fvm_s == *' -> '* ]] || return 1
    if (( ${#__fvm_s} > 256 )); then __fvm_s=${__fvm_s:${#__fvm_s}-256}; fi
    __fvm_s=${__fvm_s##* -> } __fvm_s=${__fvm_s//\$\'/} __fvm_s=${__fvm_s//[\'\"]/}
    __fvm_s=${__fvm_s%/} __fvm_s=${__fvm_s##*/}
    while [[ $__fvm_s =~ \\([01234567]{3}) ]]; do
        printf -v __fvm_c "\\${BASH_REMATCH[1]}"
        __fvm_s=${__fvm_s/"${BASH_REMATCH[0]}"/"$__fvm_c"}
    done
    REPLY=${__fvm_s//\\?/?}
    [[ -n $REPLY ]]
}

# TFmApp.Idle — TProgram's when something may have changed (the first idle
# tick after an event or a resize, a changed command set, a running job: the
# status line's Update walks the view chain and kfm has no help context),
# then a running job's poll (fv.fm._jtick) while its dialog runs, or with no
# job the details a quick listing still lacks (fv.fm._lzTick)
fv.fm._appIdle() {
    tjob.guard
    if (( ! __FV_FM_IDL || FV_COMMANDSETCHANGED )) || tjob.isRunning; then fv.app._progIdle "$1" || :; fi
    if tjob.isRunning; then
        if [[ -n ${__FV_FM_JB[dlg]-} ]]; then fv.fm._jtick; fi
    elif [[ ${__FV_FM_LZ[*]} == *1* ]] && (( ! __FV_FM_COVER )); then fv.fm._lzTick
    else __FV_FM_LZP=0; fi
    return 0
}
# TFmApp.GetEvent [TIMEOUT] (func) — TProgram's (in the menu and the key list
# a key may be changed: fv.fm._kmap); while a job's dialog runs
# (fv.dlg's gauge's way, D40: the application's GetEvent, no swap of the
# event source): when the last poll stopped on its budget (tjob.silent '') the
# read does not wait; else it waits a quarter of the time the job has been
# silent (its last output, start or end of a batch), JTF at least
# (5 ms; on bash 5.1 always the usual wait: its `read -t` can miss an alarm
# that comes before it blocks, and then waits for a key),
# from 0.2 s on the usual FV_IDLE_TIMEOUT: a batch that ends soon does not
# leave the job idle, a long one is not polled all the time; after an event a poll when the last is 0.1 s old or
# more (a held key keeps the job moving; JB[epolls] counts them), the
# event's FV_EV_*, RESULT and REPLY kept.
# Quiet (no job running): after TQN reads in a row without an event a read
# with no TIMEOUT of the caller's waits TQ instead of fv.drivers' 0.05 s; an
# event or a resize brings the short wait back. A key and a signal end a read
# at once; a resize only sets a flag, so it is seen up to TQ later. A set
# FV_IDLE_TIMEOUT stays the wait
# A Ctrl+C read while a box is open is an Esc (§7.3, Q14), so every box closes on
# it as on Esc; not counted in NCC (the handlers of kfm's own boxes take a Ctrl+C
# too: one that did not come through here). A mouse press goes through
# fv.fm._press, but not one a view has put back (it has been there).
# A plugin's question has just come up (AHD): fv.fm._ahead, before all of that
fv.fm._appGetEvent() {
    local __fvm_n=${#__FV_DR_PEND[@]} __fvm_t=''
    if [[ -n $__FV_FM_PRW ]]; then __fvm_t=${EPOCHREALTIME//[!0123456789]/}; fi
    if (( __FV_FM_COVER )); then fv.fm._covGet "$@"; else fv.fm._appRead "$@"; fi || return
    if [[ -n $__fvm_t ]]; then
        __fvm_t=$(( ${EPOCHREALTIME//[!0123456789]/} - __fvm_t ))
        __FV_FM_PRW=$(( __FV_FM_PRW + (__fvm_t > 0 ? __fvm_t : 0) ))
        if (( __FV_FM_PRW > __FV_DR_DD )); then __FV_FM_PRW=''; fi
    fi
    if [[ -n $__FV_FM_AHD ]]; then fv.fm._ahead; fi
    if [ "$FV_EV_WHAT" = evMouseDown ] && (( ! __fvm_n )); then fv.fm._press; fi
    if [ "$FV_EV_KEY" = kbCtrlC ] && [ "$FV_EV_WHAT" = evKeyDown ] && fv.fm._modal; then FV_EV_KEY=kbEsc FV_EV_CHAR='' FV_EV_BASE=''; fi
    return 0
}
# fv.fm._ahead — a plugin's question is on the screen, and nothing of what was read was typed for it yet: every key, press,
# paste and command is dropped, one put back too, until a read has waited and found nothing (IDL: a resize is not counted).
# So what was typed before the box was there, and is read only now, does not answer it
fv.fm._ahead() {
    if [ "${FV_EV_WHAT:-evNothing}" = evNothing ]; then
        if (( __FV_FM_IDL )); then __FV_FM_AHD=''; fi
        return 0
    fi
    if [ "$FV_EV_WHAT" = evCommand ] && [ "$FV_EV_COMMAND" = cmResizeApp ]; then return 0; fi
    # (the second press of a double click may come after the wait: fv.fm._press drops it then)
    if [ "$FV_EV_WHAT" = evMouseDown ]; then
        __FV_FM_PRV=- __FV_FM_PRC="$FV_EV_MOUSE_X $FV_EV_MOUSE_Y $FV_EV_MOUSE_BUTTONS" __FV_FM_PRW=0
    fi
    fv.drivers.clearEvent
    RESULT=evNothing
}
# fv.fm._press — a mouse press just read: the second and third press of a double
# or triple click whose first one came to another window (a box or a menu it has
# closed or opened) is dropped, or a double click on a box's Ok would run the
# program under it. The second press is one fv.drivers calls double or triple,
# or one on the same cell for which kfm has waited no longer than the double
# click's time: presses that came while kfm was busy (a long folder) are read
# late, and fv.drivers counts that time. The window is the modal view that runs
# now, else the application; its data get a mark (FmPr), as the next box may have
# the name of the last one
fv.fm._press() {
    local __fvm_v=${__FV_VW_TOPVIEW:-$__FV_FM_APP} __fvm_c="$FV_EV_MOUSE_X $FV_EV_MOUSE_Y $FV_EV_MOUSE_BUTTONS"
    [[ -n $__fvm_v ]] || return 0
    local -n __fvm_d=${__fvm_v}_data
    if { (( FV_EV_MOUSE_DOUBLE || FV_EV_MOUSE_TRIPLE )) || { [[ -n $__FV_FM_PRW ]] && [ "$__fvm_c" = "$__FV_FM_PRC" ]; }; } \
        && [[ -n $__FV_FM_PRV ]] && ! { [ "$__fvm_v" = "$__FV_FM_PRV" ] && [[ -n ${__fvm_d[FmPr]-} ]]; }; then
        fv.drivers.clearEvent
        RESULT=evNothing
    else __FV_FM_PRV=$__fvm_v __FV_FM_PRC=$__fvm_c __fvm_d[FmPr]=1; fi
    __FV_FM_PRW=0
}
# fv.fm._modal — rc 0 while a box is open (a modal view on the desktop)
fv.fm._modal() {
    local -n __fvm_dl=${FV_DESKTOP}_views
    local __fvm_v
    for __fvm_v in ${__fvm_dl[@]+"${__fvm_dl[@]}"}; do
        local -n __fvm_vd=${__fvm_v}_data
        if (( ${__fvm_vd[State]:-0} & FV_SF_MODAL )); then return 0; fi
    done
    return 1
}
fv.fm._appRead() {
    if ! tjob.isRunning || [[ -z ${__FV_FM_JB[dlg]-} ]]; then
        local __fvm_rz=${__FV_VW_RESIZES:-0}
        if (( $# == 1 && __FV_FM_LZP )); then set -- "$1" 0
        elif (( $# == 1 && __FV_FM_IDL >= __FV_FM_TQN && ! FV_VIDEO_RESIZED )) && ! tjob.isRunning \
            && [[ -z ${FV_IDLE_TIMEOUT-} ]]; then set -- "$1" "$__FV_FM_TQ"; fi
        fv.app._progGetEvent "$@" || return
        # (a resize handled by the read leaves evNothing: known by the count)
        if [ "${FV_EV_WHAT:-evNothing}" = evNothing ] && (( ${__FV_VW_RESIZES:-0} == __fvm_rz )); then
            __FV_FM_IDL=$(( __FV_FM_IDL + 1 ))
        else __FV_FM_IDL=0; fi
        if [[ -z $__FV_FM_KM ]]; then return 0; fi
        if [[ $__FV_FM_KM == menu ]] && (( __FV_FM_MOFF )); then
            # (a resize came: the menu closes, nothing chosen; fv.fm._kmap's command)
            __FV_FM_MOFF=0
            fv.drivers.clearEvent
            FV_EV_WHAT=evCommand FV_EV_COMMAND=cmFmMenuOff RESULT=evCommand
        elif [ "$FV_EV_WHAT" = evKeyDown ]; then fv.fm._kmap; fi
        return 0
    fi
    local __fvm_r=0 __fvm_y __fvm_z=${RESULT-}
    # (no answer: the last poll stopped on its budget, there may be more at once)
    tjob.silent || :
    __fvm_y=$RESULT RESULT=$__fvm_z
    # (bash 5.1: a read whose timeout is lost as a tool ends is ended by the watchdog; over again at the idle tick)
    tjob.guard "${2:-${FV_IDLE_TIMEOUT:-1}}" || tjob.guard 1
    if [[ -z $__fvm_y ]]; then fv.app._progGetEvent "$1" 0 || __fvm_r=$?
    else
        __fvm_y=$(( __fvm_y / 4 ))
        if (( $# > 1 || __fvm_y >= 50000 || __fvm_y < 0 || __FV_FM_JTF >= 50000 )); then fv.app._progGetEvent "$@" || __fvm_r=$?
        else
            printf -v __fvm_z '0.%06d' "$(( __fvm_y < __FV_FM_JTF ? __FV_FM_JTF : __fvm_y ))"
            fv.app._progGetEvent "$1" "$__fvm_z" || __fvm_r=$?
        fi
    fi
    tjob.guard
    if (( __fvm_r )); then return "$__fvm_r"; fi
    if [ "${FV_EV_WHAT:-evNothing}" = evNothing ] || ! tjob.isRunning; then return 0; fi
    if ! fv.fm._late "${__FV_FM_JB[last]}" 100000; then return 0; fi
    __fvm_y=${RESULT-} __fvm_z=${REPLY-} __FV_FM_JB[epolls]=$(( __FV_FM_JB[epolls] + 1 ))
    fv.fm._jtick
    RESULT=$__fvm_y REPLY=$__fvm_z
    return 0
}
# fv.fm._jtick — a poll from the UI: tjob.poll 0, the dialog's rows
# (fv.fm._jshow: at most 10 times a second, JB[drawn], and once the job no
# longer runs), the time noted (JB[last]); the job no longer running ends
# the dialog (cmOK), and so does a resize it does not fit (JB[redo] 1:
# fv.fm._jdlg makes a new one)
fv.fm._jtick() {
    local __fvm_w __fvm_x __fvm_y __fvm_sw __fvm_sh
    tjob.poll 0
    __FV_FM_JB[last]=${EPOCHREALTIME//[!0123456789]/}
    if ! tjob.isRunning || fv.fm._late "${__FV_FM_JB[drawn]}" 100000; then
        fv.fm._jshow
        __FV_FM_JB[drawn]=${__FV_FM_JB[last]}
    fi
    if ! tjob.isRunning && [[ -n ${__FV_FM_JB[dlg]} && -n ${__FV_VW_LIVE[${__FV_FM_JB[dlg]}]-} ]]; then
        fv.views.endModal "${__FV_FM_JB[dlg]}" cmOK || :
    elif ! [ "${__FV_FM_JB[rsz]-}" = "${__FV_VW_RESIZES:-0}" ]; then
        __FV_FM_JB[rsz]=${__FV_VW_RESIZES:-0}
        if ! fv.fm._jfit; then __FV_FM_JB[redo]=1; fv.views.endModal "${__FV_FM_JB[dlg]}" cmOK || :; fi
    fi
}
# TFmProgress.HandleEvent — Ctrl+C ends the dialog with cmCancel, as Esc
# (during a job Ctrl+C is cancel: §7.3, FM-D14); Enter does nothing (a key
# typed ahead of the box must not cancel the job: L5), in a plugin's job no plain
# character (typed for the panel, `c` or Space would press Cancel); else TDialog's
fv.fm._jEvent() {
    if [ "$FV_EV_WHAT" = evKeyDown ] && { [ "$FV_EV_KEY" = kbCtrlC ] || [ "$FV_EV_KEY" = kbEnter ] \
        || { [[ -n ${__FV_FM_JB[plug]-} ]] && [ "$FV_EV_KEY" = kbChar ]; }; }; then
        if [ "$FV_EV_KEY" = kbCtrlC ]; then fv.views._virt "$1" EndModal cmCancel || :; fi
        fv.views.clearEvent "$1"
        return 0
    fi
    fv.dialogs._dlgEvent "$@"
}

# ---- verify and errors (stage 16, PLAN §6.6, §6.8, S3, S4, FM-D4) -------------------------
# What move's verify (stage 20) and the end of every engine (17-20) build on. The
# manifests of a source and its copy and their compare are kcl/ttreecmp; here is the
# error list.
#
# The error list (§6.8, FM-D4): the items that are not complete, one row per
# path, each with kfm's reason (from the file system) and, best effort and
# for display only, the message of a tool line in TJOB_LINES that names it (FM-N3: a
# name can fake such a line; it decides nothing; TJOB_LINES indexed once per job,
# fv.fm._eidx). The end-of-job dialog TFmErrors: "Copied 117 of 120; 3
# failed", a list of "name — message" (fv.fm._nm: the sanitizer of names on
# screen), [Retry failed] (only with a hook) and [Close], the default. Retry
# runs the engine's registered hook again over the failed items, with the
# words (the answers) it was registered with; the counts stay those of the
# whole operation.
#
# The API (each returns, none exits):
#   fv.fm.errNew               the error list emptied, no hook
#   fv.fm.errRetry FN ARG…     the hook: Retry calls `FN ARG… LIST` (LIST the
#                name of the array of the failed items' paths). FN's status
#                0: it ran every item and listed (errAdd) each that failed
#                again; not 0 (cancelled, stopped): the paths it did not
#                list come back. rc 2: FN is not a function
#   fv.fm.errAdd PATH [TEXT]   an item not complete: PATH (as the engine ran
#                it: what Retry gets back), TEXT kfm's reason; PATH listed
#                already: TEXT joined to its row's (`; `)
#   fv.fm.errEnd VERB TOTAL    the dialog while the list is not empty: Close,
#                Esc, Ctrl+C: done; Retry: the hook over the failed items (its
#                own errEnd returns at once: this one shows what it left;
#                a hook that fails keeps every path it did not list).
#                Without a live application: no dialog, the list
#                kept. rc 0. With __fvmc_ug (Alt+F9): nothing, but TOTAL is left there
# How the stages call it (README "Verify and errors"): move (20) after the
# finish: ttreecmp.read SRC A; ttreecmp.read PLACED B; P from the finish (per
# item: `.` when its staged copy was moved into place whole, else the paths
# a merge placed); ttreecmp.compare A B P; `rm -f --` batches of TTREECMP_FILES (each checked
# right before it: no folder on its paths become a link — README's TOCTOU
# note), `rmdir --` of TTREECMP_FOLDERS;
# per item with TTREECMP_VERDICT: ttreecmp.why, errAdd. Every engine: errNew and errRetry FN
# ANSWERS… before its job, errAdd per failed item, jobEnd, errEnd.

# fv.fm._mname M — rc 0: M can name a manifest or a list (an identifier; not
# __fvm…, which this unit's namerefs and work state would meet as their own)
fv.fm._mname() {
    [[ $1 =~ ^[ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz_][ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789_]*$ ]] && ! [ "${1:0:5}" = __fvm ]
}

# fv.fm.errNew — see above (EIN is left alone: a retry's engine calls it)
fv.fm.errNew() { __FV_FM_EP=() __FV_FM_EM=() __FV_FM_ET=() __FV_FM_EH=() __FV_FM_EPX=(); }

# fv.fm.errRetry FN ARG… — see above
fv.fm.errRetry() {
    if [[ -z ${1-} ]] || ! declare -F -- "$1" >/dev/null; then return 2; fi
    __FV_FM_EH=("$@")
}

# fv.fm._eidx — TJOB_LINES indexed for fv.fm.errAdd (EX: `k` + a path a line names →
# the first such line): per line its candidates — the text after each quote
# (' "), and after its first `: ` (BSD's `TOOL: PATH: …`) —, each cut at a
# quote or a `: ` (or the line's end), and its folders too (cut at each `/`).
# Grown as TJOB_LINES grows (EXN the lines in it, EXL the last one's text: a TJOB_LINES that
# is not the one indexed — a new job's — starts it over)
fv.fm._eidx() {
    [[ ${LC_ALL[@]@a} == *r* ]] || local LC_ALL=C
    local __fvm_i __fvm_l __fvm_c __fvm_p __fvm_k __fvm_b
    local -a __fvm_cs=()
    if (( __FV_FM_EXN > ${#TJOB_LINES[@]} )) || { (( __FV_FM_EXN )) && ! [ "${TJOB_LINES[__FV_FM_EXN - 1]}" = "$__FV_FM_EXL" ]; }; then
        __FV_FM_EX=() __FV_FM_EXN=0
    fi
    for (( __fvm_i = __FV_FM_EXN; __fvm_i < ${#TJOB_LINES[@]}; __fvm_i++ )); do
        __fvm_l=${TJOB_LINES[__fvm_i]} __fvm_cs=()
        if [[ $__fvm_l == *': '* ]]; then __fvm_cs+=("${__fvm_l#*': '}"); fi
        __fvm_c=$__fvm_l
        while [[ $__fvm_c == *[\'\"]* ]]; do __fvm_c=${__fvm_c#*[\'\"]}; __fvm_cs+=("$__fvm_c"); done
        for __fvm_c in ${__fvm_cs[@]+"${__fvm_cs[@]}"}; do
            __fvm_k=''
            while :; do
                __fvm_p=${__fvm_c%%[/\'\"]*} __fvm_b=${__fvm_c:${#__fvm_p}:1}
                if [[ $__fvm_p == *': '* ]]; then __fvm_p=${__fvm_p%%': '*} __fvm_b=:; fi
                __fvm_k+=$__fvm_p
                if [[ -n $__fvm_k && -z ${__FV_FM_EX[k$__fvm_k]+x} ]]; then __FV_FM_EX[k$__fvm_k]=$__fvm_i; fi
                if ! [ "$__fvm_b" = / ]; then break; fi
                __fvm_k+=/ __fvm_c=${__fvm_c:${#__fvm_p}+1}
            done
        done
    done
    __FV_FM_EXN=${#TJOB_LINES[@]} __FV_FM_EXL=''
    if (( __FV_FM_EXN )); then __FV_FM_EXL=${TJOB_LINES[__FV_FM_EXN - 1]}; fi
}

# fv.fm.errAdd PATH [TEXT] — see above. The tool's message: the part after
# the last `: ` of the first TJOB_LINES line that names PATH (its control characters
# `?`, as TJOB_LINES has them: fv.fm._eidx); '' none. ET keeps it, EM the TEXT;
# EPX the row of each path (one row a path: each new TEXT joined by `; `, the
# first message kept)
fv.fm.errAdd() {
    [[ ${LC_ALL[@]@a} == *r* ]] || local LC_ALL=C
    local __fvm_s=${1-} __fvm_t='' __fvm_i
    __fvm_s=${__fvm_s//[[:cntrl:]]/?}
    if [[ -n $__fvm_s ]]; then
        fv.fm._eidx
        __fvm_i=${__FV_FM_EX[k$__fvm_s]-}
        if [[ -n $__fvm_i ]]; then __fvm_t=${TJOB_LINES[__fvm_i]} __fvm_t=${__fvm_t##*': '}; fi
    fi
    __fvm_i=${__FV_FM_EPX[k${1-}]-}
    if [[ -n $__fvm_i ]]; then
        if [[ -n ${2-} && "; ${__FV_FM_EM[__fvm_i]}; " != *"; $2; "* ]]; then __FV_FM_EM[__fvm_i]+=${__FV_FM_EM[__fvm_i]:+; }$2; fi
        if [[ -z ${__FV_FM_ET[__fvm_i]} ]]; then __FV_FM_ET[__fvm_i]=$__fvm_t; fi
        return 0
    fi
    __FV_FM_EPX[k${1-}]=${#__FV_FM_EP[@]}
    __FV_FM_EP+=("${1-}") __FV_FM_EM+=("${2-}") __FV_FM_ET+=("$__fvm_t")
}

# fv.fm.errEnd VERB TOTAL — see above
fv.fm.errEnd() {
    local __fvm_r
    if [[ -n ${__fvmc_ug-} ]]; then __fvmc_ug=${2:-0}; return 0; fi
    if (( __FV_FM_EIN )); then return 0; fi
    while (( ${#__FV_FM_EP[@]} )); do
        if [[ -z ${FV_APP-} || -z ${__FV_VW_LIVE[$FV_APP]-} || -z ${FV_DESKTOP-} || -z ${__FV_VW_LIVE[$FV_DESKTOP]-} ]]; then return 0; fi
        __fvm_r=0
        fv.fm._edlg "${1-}" "${2:-0}" || __fvm_r=$?
        if (( __fvm_r != 1 )); then return 0; fi
        fv.fm._eretry || return 0
    done
}

# fv.fm._eretry — one Retry: the failed items' paths into ERI (one each: the
# list has a row a path), the hook taken, the list emptied (errNew), then
# `FN ARG… __FV_FM_ERI` with EIN 1 (the engine's own errEnd returns at once).
# The hook's status says whether it ran every item (0: its list is the
# whole truth — what it listed failed again, the rest went through) or not
# (not 0: cancelled, stopped, refused): then every path it did not list
# again comes back with its row's texts, after its own rows, and its hook
# too when it set none (L5). rc 1: no hook (nothing run)
fv.fm._eretry() {
    local -a __fvm_h=() __fvm_m=() __fvm_t=()
    __fvm_h=(${__FV_FM_EH[@]+"${__FV_FM_EH[@]}"})
    local __fvm_r=0 __fvm_k
    if (( ! ${#__fvm_h[@]} )); then return 1; fi
    __FV_FM_ERI=(${__FV_FM_EP[@]+"${__FV_FM_EP[@]}"})
    __fvm_m=(${__FV_FM_EM[@]+"${__FV_FM_EM[@]}"}) __fvm_t=(${__FV_FM_ET[@]+"${__FV_FM_ET[@]}"})
    fv.fm.errNew
    __FV_FM_EIN=1
    "${__fvm_h[@]}" __FV_FM_ERI || __fvm_r=$?
    __FV_FM_EIN=0
    if (( __fvm_r )); then
        for (( __fvm_k = 0; __fvm_k < ${#__FV_FM_ERI[@]}; __fvm_k++ )); do
            if [[ -n ${__FV_FM_EPX[k${__FV_FM_ERI[__fvm_k]}]-} ]]; then continue; fi
            __FV_FM_EPX[k${__FV_FM_ERI[__fvm_k]}]=${#__FV_FM_EP[@]}
            __FV_FM_EP+=("${__FV_FM_ERI[__fvm_k]}") __FV_FM_EM+=("${__fvm_m[__fvm_k]-}") __FV_FM_ET+=("${__fvm_t[__fvm_k]-}")
        done
        if (( ! ${#__FV_FM_EH[@]} )); then __FV_FM_EH=("${__fvm_h[@]}"); fi
    fi
    return 0
}

# fv.fm._edlg VERB TOTAL — TFmErrors over the middle of the desktop (64 wide,
# up to 100 where a row needs it and the screen has it, fv.fm._msg's frame;
# L + 8 high, L the list's rows: the errors, at most 10 and what the desktop leaves; never past the desktop): `VERB D of
# TOTAL; F failed` (F the list's length, D = TOTAL - F, at least 0), a TListBox of `name — message`
# (__FMFV_err: the path's last component, then ET, else EM, else `failed`;
# each through fv.fm._nm, the sanitizer of names on screen, the name in 3/5
# of the row at most; ` - ` in ASCII mode) with a scroll bar when they do not
# fit, then [Retry failed] (cmYes; only with a hook) and [Close] (cmOK, the
# default). The list has the focus (arrows scroll it; Enter is Close). rc 0
# Close, 1 Retry, 2 Esc, Ctrl+C, the end of the keys, or no dialog
fv.fm._edlg() {
    local __fvm_sw __fvm_sh
    fv.fm._scr
    local __fvm_w=$__fvm_sw __fvm_n=${#__FV_FM_EP[@]} __fvm_l __fvm_h __fvm_x __fvm_y __fvm_d __fvm_b='' __fvm_r=2
    local __fvm_k __fvm_s __fvm_c __fvm_lw __fvm_nw __fvm_bar=0 __fvm_m=—
    # (a row's length: name, ` — `, message; the bar and the frame are 5)
    __fvm_x=$(( __fvm_w > 104 ? 100 : __fvm_w - 4 )) __fvm_c=64
    for (( __fvm_k = 0; __fvm_k < __fvm_n && __fvm_c < __fvm_x; __fvm_k++ )); do
        __fvm_s=${__FV_FM_EP[__fvm_k]##*/} __fvm_d=${__FV_FM_ET[__fvm_k]-}
        if [[ -z $__fvm_d ]]; then __fvm_d=${__FV_FM_EM[__fvm_k]-}; fi
        if (( ${#__fvm_s} + ${#__fvm_d} + 8 > __fvm_c )); then __fvm_c=$(( ${#__fvm_s} + ${#__fvm_d} + 8 )); fi
    done
    if (( __fvm_c > __fvm_x )); then __fvm_c=$__fvm_x; fi
    if (( __fvm_c < 64 )); then __fvm_c=64; fi
    if (( __fvm_w > __fvm_c )); then __fvm_w=$__fvm_c; fi
    __fvm_l=$(( __fvm_sh - 8 ))
    if (( __fvm_l > 10 )); then __fvm_l=10; fi
    if (( __fvm_l > __fvm_n )); then __fvm_l=$__fvm_n; fi
    if (( __fvm_l < 1 )); then __fvm_l=1; fi
    if (( __fvm_n > __fvm_l )); then __fvm_bar=1; fi
    if (( FV_VIDEO_ASCII )); then __fvm_m=-; fi
    __fvm_h=$(( __fvm_l + 8 )) __fvm_lw=$(( __fvm_w - 4 - __fvm_bar ))
    # (a desktop lower than that: the dialog its height, the rows past it cut)
    if (( __fvm_h > __fvm_sh && __fvm_sh > 0 )); then __fvm_h=$__fvm_sh; fi
    __fvm_x=$(( (__fvm_sw - __fvm_w) / 2 )) __fvm_y=$(( (__fvm_sh - __fvm_h) / 2 ))
    if (( __fvm_y < 0 )); then __fvm_y=0; fi
    if (( __fvm_x < 0 )); then __fvm_x=0; fi
    __fvm_nw=$(( __fvm_lw * 3 / 5 ))
    if (( __fvm_nw < 2 )); then __fvm_nw=2; fi
    __FMFV_err=()
    for (( __fvm_k = 0; __fvm_k < __fvm_n; __fvm_k++ )); do
        __fvm_s=${__FV_FM_EP[__fvm_k]##*/}
        fv.fm._nm "${__fvm_s:-${__FV_FM_EP[__fvm_k]}}" "$__fvm_nw"
        __fvm_s=$REPLY __fvm_c=$RESULT
        if (( __fvm_c > __fvm_nw )); then __fvm_c=$__fvm_nw; fi
        __fvm_c=$(( __fvm_lw - __fvm_c - 3 ))
        if (( __fvm_c < 2 )); then __fvm_c=2; fi
        __fvm_d=${__FV_FM_ET[__fvm_k]-}
        fv.fm._unTx "${__fvm_d:-${__FV_FM_EM[__fvm_k]:-failed}}"
        fv.fm._nm "$REPLY" "$__fvm_c"
        __FMFV_err+=("$__fvm_s $__fvm_m $REPLY")
    done
    __fvm_c=$(( ${2:-0} - __fvm_n ))
    if (( __fvm_c < 0 )); then __fvm_c=0; fi
    printf -v __fvm_s '%s %d of %d; %d failed' "$1" "$__fvm_c" "${2:-0}" "$__fvm_n"
    fv.views._newReserved "$FV_DESKTOP" fmerr TFmErrors "$__fvm_x" "$__fvm_y" "$(( __fvm_x + __fvm_w ))" "$(( __fvm_y + __fvm_h ))" Errors || return 2
    __fvm_d=$RESULT
    fv.views._newReserved "$__fvm_d" sum TStaticText 2 2 "$(( __fvm_w - 2 ))" 3 "$__fvm_s" || :
    fv.views.insert "$__fvm_d" "$RESULT" || :
    if (( __fvm_bar )); then
        fv.views._newReserved "$__fvm_d" listbar TScrollBar "$(( __fvm_w - 3 ))" 4 "$(( __fvm_w - 2 ))" "$(( 4 + __fvm_l ))" || :
        __fvm_b=$RESULT
        fv.views.insert "$__fvm_d" "$__fvm_b" || :
    fi
    fv.views._newReserved "$__fvm_d" list TListBox 2 4 "$(( __fvm_w - 2 - __fvm_bar ))" "$(( 4 + __fvm_l ))" 1 "$__fvm_b" || :
    __fvm_b=$RESULT
    fv.views.insert "$__fvm_d" "$__fvm_b" || :
    fv.dialogs.newList "$__fvm_b" __FMFV_err || :
    __fvm_x=$(( (__fvm_w - 10) / 2 )) __fvm_y=$(( __fvm_l + 5 ))
    if (( ${#__FV_FM_EH[@]} )); then
        __fvm_x=$(( (__fvm_w - 28) / 2 ))
        fv.views._newReserved "$__fvm_d" retry TButton "$__fvm_x" "$__fvm_y" "$(( __fvm_x + 16 ))" "$(( __fvm_y + 2 ))" '~R~etry failed' cmYes "$FV_BF_NORMAL" || :
        fv.views.insert "$__fvm_d" "$RESULT" || :
        __fvm_x=$(( __fvm_x + 18 ))
    fi
    fv.views._newReserved "$__fvm_d" close TButton "$__fvm_x" "$__fvm_y" "$(( __fvm_x + 10 ))" "$(( __fvm_y + 2 ))" '~C~lose' cmOK "$FV_BF_DEFAULT" || :
    fv.views.insert "$__fvm_d" "$RESULT" || :
    fv.views.selectNext "$__fvm_d" 0 || :
    fv.views.execView "$FV_DESKTOP" "$__fvm_d" || :
    case ${RESULT-} in cmOK) __fvm_r=0 ;; cmYes) __fvm_r=1 ;; esac
    if [[ -n ${__FV_VW_LIVE[$__fvm_d]-} ]]; then "$__fvm_d.delete" || :; fi
    return "$__fvm_r"
}

# TFmErrors.HandleEvent — Ctrl+C closes it as Esc does (EndModal cmCancel:
# §7.3, Q14), else TDialog's (Enter is the default button, Close)
fv.fm._eEvent() {
    if [ "$FV_EV_WHAT" = evKeyDown ] && [ "$FV_EV_KEY" = kbCtrlC ]; then
        fv.views._virt "$1" EndModal cmCancel || :
        fv.views.clearEvent "$1"
        return 0
    fi
    fv.dialogs._dlgEvent "$@"
}

# ---- delete (stage 17, PLAN §6.2 S1 S2 S7 S8, §6.7, §6.8, §6.9, §5.5) -------------------------
# F8's engine (fv.fm._delete calls it after the questions), on the job runner
# (stage 15) and the error list (stage 16):
#
#   fv.fm.delItems ITEMS [REF [KINDS [YES]]]
#
# ITEMS (an array by name; not __fvm…: fv.fm._mname) the absolute paths to
# delete, each an entry of a folder: the panel's folder joined with a name
# (fv.fm._join, S1), never a trailing `/` (S2). REF the folder they must lie
# in: a path, or /dev/fd/FD (tjob.heldRef) of one the caller holds open
# (fv.fm._delete: the folder as it was when the question was asked); '' no
# such check (and no pinning: 4.). KINDS (an array by name, ITEMS' indexes):
# each item's kind as the question saw it (the panel's) — d a real folder
# (non-empty, or not readable: the X10 question was asked), e a real folder
# that was empty (no X10 question: it must still be empty), l a link, f
# anything else; '' not checked. YES (an array by name, ITEMS' indexes): ''
# or tjob.heldRef's word, a folder held open whose mount question (3.) was answered Yes —
# it holds only while the item is still that very folder (`-ef`).
#
# 1. The re-check (fv.fm._delChk), per item: a path of an entry (absolute,
#    no trailing `/`, its name not `.` or `..`); still there (-e or -L; gone:
#    "it is no longer there", §5.5); its folder (the path less its last
#    component, textually) -ef REF — a folder renamed and replaced, or a link
#    on the path retargeted, is not; inside the jail (S8: fv.fm._jail's
#    answers, the folder walked once per folder, FM-N2); not a root
#    (tpath.isRoot) and, a real folder, not REF's folder nor one of its
#    physical ancestors (S7, fv.fm._kc's list); the kind KINDS says (an item
#    swapped for a link, a link or a file for a folder, an empty folder
#    filled, after the question). Refused: never run, errAdd with the reason,
#    and never retried (the Retry hook lists it again, 6.). Run before the
#    scan and again right before the batches (a swap while the scan or a
#    question ran).
# 2. The pre-scan (tjob.scan with the items' folder as TOP: the counts; TJOB_MOUNTS 1
#    another device under an item, 2 the item itself on another device than
#    its folder — a mount point —, '' not known: a scan whose TOP batch
#    failed, a batch whose item records do not match its items, no device
#    source), the box `Scanning…`. Cancelled: rc 1, every item not refused
#    listed `not deleted (cancelled)` (critic L2: the box counts none
#    deleted). The devices: find's -printf %D, else (macOS, FreeBSD,
#    busybox) per item `find -P PATH -exec stat -c|-f %d {} +` — the stat
#    fv.fm._delRx proved (JSD) —, else none.
# 3. The mount question (§6.7, critic H2): each item TJOB_MOUNTS marks asks
#    (fv.fm._ask, No the default) `Folder D holds a mount point (another file
#    system): what is on it may be deleted too. Delete it?` (`is a mount
#    point` for TJOB_MOUNTS 2), whatever the flag below: an rm that takes the flag
#    may ignore it (uutils), and BSD's -x does not stop at an operand that is
#    itself a mount point. TJOB_MOUNTS '' asks `kfm cannot tell whether folder D is or
#    holds a mount point …` for an item that is a real folder (not an `e`
#    one: rmdir below), whatever the flag; fv.fm._delete puts the same note
#    under the first question when there is no device source. No skips it
#    (not listed, not counted), Yes deletes it, Esc ends the delete (rc 1,
#    the rest listed `not deleted (cancelled)`). Then the flags, probed
#    once a session (fv.fm._delRx; one that ended `?` again at the next F8):
#    `--one-file-system` (GNU) or `-x` (BSD), which keep rm on the item's
#    file system, and GNU's `--preserve-root=all`, which refuses an item that
#    is itself a mount point: a second belt. Not detected (a known limit): a
#    bind mount of the same file system (the same device).
# 4. The batches: `rm -rf [FLAG] [--preserve-root=all] -- NAMES…`, and
#    `rmdir -- NAMES…` for the `e` items (empty at the question: one filled
#    since stays, critic L1), through tjob.split and tjob.add -w (the scan's
#    entries) and jobRun: the box `Deleting…`, `n of N` (entries, a batch at
#    a time: no -v, whose output the Windows runtimes would read a byte a
#    syscall). With REF each batch runs in the held folder (tjob.add -c:
#    cd -P to the folder's path, `-ef` the held fd, else the
#    batch is not run) over `./NAME` operands (critic M1: the folder's path
#    swapped between batches deletes nothing elsewhere); the Windows
#    runtimes resolve `./NAME` through the working folder's path, so there
#    the batch holds its operands open, which makes Windows refuse to rename
#    the folder, and an operand that cannot be held (a link, no read right)
#    runs in a batch of its own (critic H1), checked right before it. What
#    is left there (a known limit): the time between that check and the
#    unlink of such an operand, or of a batch's last held one. No staging
#    folder: nothing is written. Cancel (Esc, Ctrl+C, [Cancel]: stage 15)
#    kills the running rm: what it deleted is gone, the rest stays (DNOTE).
# 5. The file system decides (§6.7): while the folder's path is still the
#    held folder, each item still there after the job (-e or -L) is
#    errAdd-ed — `not deleted (cancelled)` after a cancel, else `is a mount
#    point` / `holds a mount point` where TJOB_MOUNTS marked it, else `not deleted` —,
#    rm's message attached for display only (FM-N3: errAdd's TJOB_LINES index,
#    `./NAME` too). Once the path is not the held folder no status says an
#    item went (critic H1): each is `not checked: its folder moved during the
#    delete`, or `not deleted: its folder is no longer the one it was asked
#    in` where its batch was refused (125). jobEnd always.
# 6. Both panels read again (§6.9; fv.fm._reread, as F7 and the command line
#    do: the focus on the same name, else on the row it was on — the next
#    name —, the marks on the names still there), then errEnd `Deleted D of
#    T` (T: the items less those a No skipped) — after a cancelled scan or an
#    Esc too, for the refusals — with the Retry hook `fv.fm._delRetry REF
#    (PATH KIND YES)…`: per failed item its kind (KINDS') and its Yes, or for
#    a refused one `x` and the reason (listed again, not retried). A retry is
#    the delete again, every check again; a Yes still holds while its fd is
#    open: the outermost delItems (EIN 0) closes the fds of its Yes answers
#    (DYF) at its end and drops them from the hook (a later retry asks).
#
# rc 0 it ran (the list holds every failure); 1 nothing deleted — the scan
# cancelled, Esc on a mount question (the refusals listed); 2 a bad call,
# nothing run (ITEMS, KINDS or YES not a name, a job open); 3 cancelled while
# deleting (the list holds every item still there). Without a live
# application (tests) the same, but no box and no question (fv.fm._ask: Esc)
# and errEnd keeping the list. Forks: the runner's (the scan's finds, the
# batches' rm), fv.fm._delRx's once a session (tjob.tool)

# fv.fm.delItems ITEMS [REF [KINDS [YES]]] — see above. Its __fvmd_* locals
# are fv.fm._delChk's input and output (dynamic scope)
fv.fm.delItems() {
    local __fvmd_ref=${2-} __fvm_r=0 __fvm_k __fvm_j __fvm_i __fvm_w __fvm_p __fvm_t __fvm_q __fvm_g='' __fvm_cx=0 __fvm_s=0
    local __fvm_hf='' __fvm_own=0 __fvm_out=0 __fvm_d='' __fvm_top='' __fvm_y __fvm_fs=1 __fvm_n RESULT=''
    local -a __fvmd_it=() __fvmd_kd=() __fvmd_ok=() __fvm_sc=() __fvm_jx=() __fvm_je=() __fvm_yr=() __fvm_pre=() __fvm_a=() __fvm_o=()
    local -a __fvm_bi=() __fvm_hk=() __fvm_gr=() __fvm_sk=() __fvm_ss=()
    local -A __fvmd_rf=() __fvm_ix=()
    local __fvm_wr=0
    if [[ $OSTYPE == cygwin* || $OSTYPE == msys* ]]; then __fvm_wr=1; fi
    if ! fv.fm._mname "${1-}" || { [[ -n ${3-} ]] && ! fv.fm._mname "$3"; } || { [[ -n ${4-} ]] && ! fv.fm._mname "$4"; }; then return 2; fi
    if tjob.isOpen; then return 2; fi
    local -n __fvm_ia=$1
    if [[ -n ${3-} ]]; then local -n __fvm_ka=$3; else local -a __fvm_ka=(); fi
    if [[ -n ${4-} ]]; then local -n __fvm_ya=$4; else local -a __fvm_ya=(); fi
    for __fvm_k in "${!__fvm_ia[@]}"; do __fvmd_it+=("${__fvm_ia[__fvm_k]}") __fvmd_kd+=("${__fvm_ka[__fvm_k]-}") __fvm_yr+=("${__fvm_ya[__fvm_k]-}"); done
    # (a retry runs inside the outermost call's errEnd: that call owns DYF)
    if (( ! __FV_FM_EIN )); then __fvm_out=1; fi
    __fvm_t=${#__fvmd_it[@]}
    fv.fm.errNew
    # (REF held: an fd of the caller's, else one of ours, -ef REF or none)
    if [[ -n $__fvmd_ref ]]; then
        if tjob.heldNum "$__fvmd_ref"; then __fvm_hf=$RESULT
        elif tjob.hold "$__fvmd_ref"; then __fvm_hf=$RESULT __fvm_own=1; fi
    fi
    __fvmd_ok=(${__fvmd_it[@]+"${!__fvmd_it[@]}"})
    fv.fm._delChk
    # (names longer than the runtime's: after the others, fv.fm._lgDel)
    local -a __fvml_k=()
    for __fvm_k in ${__fvmd_ok[@]+"${__fvmd_ok[@]}"}; do if fv.fm._lgIs "${__fvmd_it[__fvm_k]}"; then __fvml_k+=("$__fvm_k"); else __fvm_o+=("$__fvm_k"); fi; done
    __fvmd_ok=(${__fvm_o[@]+"${__fvm_o[@]}"}) __fvm_o=()
    if (( ${#__fvmd_ok[@]} )); then
        # (the flags and the device reader, probed once a session: before the job, never in a poll)
        fv.fm._delRx || :
        fv.fm.jobNew Delete || return 2
        fv.fm._jbsay "Deleting$__FV_FM_DOTS"
        for __fvm_k in "${__fvmd_ok[@]}"; do __fvm_sc+=("${__fvmd_it[__fvm_k]}"); done
        # (the items' folder — one with REF: they all are its entries — for the batches and TOP)
        if [[ -n $__fvmd_ref ]]; then
            __fvm_d=${__fvmd_it[__fvmd_ok[0]]%/*}
            if [[ -z $__fvm_d ]]; then __fvm_d=/; elif [[ $__fvm_d == [ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz]: ]]; then __fvm_d+=/; fi
            __fvm_top=${__fvm_d%/}/.
        fi
        __fvm_q=0
        tjob.scan -d "$__FV_FM_JSD" __fvm_sc "$__fvm_top" || __fvm_q=$?
        if (( __fvm_q )); then fv.fm.jobEnd || :; __fvm_r=1; fi
        # (the scan's answers by item, ITEMS' index: the list shrinks below)
        for (( __fvm_j = 0; __fvm_r == 0 && __fvm_j < ${#__fvmd_ok[@]}; __fvm_j++ )); do
            __fvm_k=${__fvmd_ok[__fvm_j]}
            __fvm_jx[__fvm_k]=${TJOB_MOUNTS[__fvm_j]-} __fvm_je[__fvm_k]=${TJOB_ENTRIES[__fvm_j]:-1}
        done
        # (the mount question, flag or not: a Yes held by its fd while the item is that folder;
        # TJOB_MOUNTS '' — not known — asks for a real folder rm -rf would go into, not for an `e` one: rmdir)
        for (( __fvm_j = 0; __fvm_r == 0 && __fvm_j < ${#__fvmd_ok[@]}; __fvm_j++ )); do
            __fvm_k=${__fvmd_ok[__fvm_j]} __fvm_p=${__fvmd_it[__fvmd_ok[__fvm_j]]}
            if [ "${__fvm_jx[__fvm_k]}" = 0 ]; then __fvm_o+=("$__fvm_k"); continue; fi
            if [[ -z ${__fvm_jx[__fvm_k]} ]] && { [ "${__fvmd_kd[__fvm_k]}" = e ] || [[ -L $__fvm_p || ! -d $__fvm_p ]]; }; then __fvm_o+=("$__fvm_k"); continue; fi
            if [[ -n ${__fvm_yr[__fvm_k]} ]] && tjob.heldPath "$__fvm_p" "${__fvm_yr[__fvm_k]}"; then __fvm_o+=("$__fvm_k"); continue; fi
            __fvm_yr[__fvm_k]=''
            fv.fm._nm "${__fvm_p##*/}" 40
            case ${__fvm_jx[__fvm_k]} in
                2) __fvm_w="Folder $REPLY is a mount point (another file system): what is on it may be deleted too. Delete it?" ;;
                1) __fvm_w="Folder $REPLY holds a mount point (another file system): what is on it may be deleted too. Delete it?" ;;
                *) __fvm_w="kfm cannot tell whether folder $REPLY is or holds a mount point (another file system): what is on it would be deleted too. Delete it?" ;;
            esac
            __fvm_q=0
            fv.fm._ask Delete "$__fvm_w" || __fvm_q=$?
            if (( __fvm_q == 2 )); then fv.fm.jobEnd || :; __fvm_r=1; break; fi
            if (( __fvm_q )); then __fvm_s=$(( __fvm_s + 1 )) __fvm_sk[__fvm_k]=1; continue; fi
            if tjob.hold "$__fvm_p"; then __FV_FM_DYF+=("$RESULT"); tjob.heldRef "$RESULT"; __fvm_yr[__fvm_k]=$RESULT; fi
            __fvm_o+=("$__fvm_k")
        done
        # (nothing run — the scan cancelled, Esc —: what passed the re-check and was not skipped by No is listed, for a Retry: critic L2)
        if (( __fvm_r )); then
            for __fvm_k in "${__fvmd_ok[@]}"; do
                __fvm_p=${__fvmd_it[__fvm_k]}
                if [[ -n ${__fvm_sk[__fvm_k]-} ]] || ! [[ -e $__fvm_p || -L $__fvm_p ]]; then continue; fi
                fv.fm.errAdd "$__fvm_p" 'not deleted (cancelled)'
            done
        else
            __fvmd_ok=(${__fvm_o[@]+"${__fvm_o[@]}"})
            fv.fm._delRx || :
            __fvm_g=$__FV_FM_JRX
            if [[ $__fvm_g == [-?] ]]; then __fvm_g=''; fi
            fv.fm._delChk
        fi
        if (( ! __fvm_r && ${#__fvmd_ok[@]} )); then
            __fvm_pre=(rm -rf)
            if [[ -n $__fvm_g ]]; then __fvm_pre+=("$__fvm_g"); fi
            if [[ -n $__FV_FM_JRP && $__FV_FM_JRP != - ]]; then __fvm_pre+=("$__FV_FM_JRP"); fi
            __fvm_pre+=(--)
            # (the groups: 0 rm, 1 rmdir — an `e` item, a folder empty at the question: rmdir leaves it
            # if it was filled since (critic L1) —, batched; pinned on the Windows runtimes, an operand
            # that cannot be held open runs alone, 2 rm, 3 rmdir (critic H1: a batch of operands none of
            # which is held would not stop a rename of the folder halfway))
            for __fvm_k in "${__fvmd_ok[@]}"; do
                __fvm_p=${__fvmd_it[__fvm_k]} __fvm_n=0
                if [ "${__fvmd_kd[__fvm_k]}" = e ]; then __fvm_n=1; fi
                if [[ -n $__fvm_hf ]] && (( __fvm_wr )) && ! { [[ ! -L $__fvm_p && -r $__fvm_p ]] && [[ -f $__fvm_p || ( -d $__fvm_p && -x $__fvm_p ) ]]; }; then __fvm_n=$(( __fvm_n + 2 )); fi
                __fvm_gr[__fvm_k]=$__fvm_n
            done
            for __fvm_i in 0 1 2 3; do
                __fvm_sc=() __fvm_o=()
                for __fvm_k in "${__fvmd_ok[@]}"; do
                    if ! [ "${__fvm_gr[__fvm_k]}" = "$__fvm_i" ]; then continue; fi
                    __fvm_p=${__fvmd_it[__fvm_k]}
                    if [[ -n $__fvm_hf ]]; then __fvm_p=./${__fvm_p##*/}; fi
                    __fvm_sc+=("$__fvm_p") __fvm_o+=("$__fvm_k")
                done
                if (( ! ${#__fvm_o[@]} )); then continue; fi
                # (each batch's first index into _o, then its length)
                if (( __fvm_i < 2 )); then tjob.split __fvm_sc; __fvm_ss=("${TJOB_SPLIT[@]}")
                else __fvm_ss=("${!__fvm_o[@]}" "${#__fvm_o[@]}"); fi
                for (( __fvm_j = 0; __fvm_j + 1 < ${#__fvm_ss[@]}; __fvm_j++ )); do
                    __fvm_a=("${__fvm_pre[@]}") __fvm_w=0
                    if (( __fvm_i % 2 )); then __fvm_a=(rmdir --); fi
                    for (( __fvm_y = __fvm_ss[__fvm_j]; __fvm_y < __fvm_ss[__fvm_j + 1]; __fvm_y++ )); do
                        __fvm_a+=("${__fvm_sc[__fvm_y]}") __fvm_w=$(( __fvm_w + __fvm_je[__fvm_o[__fvm_y]] ))
                    done
                    if [[ -n $__fvm_hf ]]; then tjob.add -w "$__fvm_w" -c "$__fvm_d" "$__fvm_hf" -- "${__fvm_a[@]}" || continue
                    else tjob.add -w "$__fvm_w" -- "${__fvm_a[@]}" || continue; fi
                    # (its number, for each of its items; one refused, not run, has none)
                    for (( __fvm_y = __fvm_ss[__fvm_j]; __fvm_y < __fvm_ss[__fvm_j + 1]; __fvm_y++ )); do __fvm_bi[__fvm_o[__fvm_y]]=$RESULT; done
                done
            done
            __fvm_q=0
            fv.fm.jobRun || __fvm_q=$?
            if (( __fvm_q == 1 )); then __fvm_cx=1; fi
            # (the file system says what is left: through the folder's path while it is the held one;
            # once it is not, no status says an item went: each is `not checked` (critic H1), or, its
            # batch refused (125, or not even taken), `not deleted`)
            if [[ -n $__fvm_hf ]] && ! tjob.held "$__fvm_d" "$__fvm_hf"; then __fvm_fs=0; fi
            for __fvm_k in "${__fvmd_ok[@]}"; do
                __fvm_p=${__fvmd_it[__fvm_k]}
                if (( ! __fvm_fs )); then
                    __fvm_w='not checked: its folder moved during the delete'
                    if [[ -z ${__fvm_bi[__fvm_k]-} ]] || [ "${TJOB_STATUS[${__fvm_bi[__fvm_k]}]-}" = 125 ]; then __fvm_w='not deleted: its folder is no longer the one it was asked in'; fi
                elif ! [[ -e $__fvm_p || -L $__fvm_p ]]; then continue
                elif (( __fvm_cx )); then __fvm_w='not deleted (cancelled)'
                elif [ "${__fvm_jx[__fvm_k]-}" = 2 ]; then __fvm_w='is a mount point'
                elif [ "${__fvm_jx[__fvm_k]-}" = 1 ]; then __fvm_w='holds a mount point'
                else __fvm_w='not deleted'; fi
                fv.fm.errAdd "$__fvm_p" "$__fvm_w"
                fv.fm._delEt "$__fvm_p"
            done
        fi
        if (( ! __fvm_r )); then fv.fm.jobEnd || :; fi
    fi
    if (( ${#__fvml_k[@]} )); then
        if (( __fvm_r || __fvm_cx )); then for __fvm_k in "${__fvml_k[@]}"; do fv.fm.errAdd "${__fvmd_it[__fvm_k]}" 'not deleted (cancelled)'; done
        else fv.fm._lgDel || __fvm_cx=1; fi
    fi
    # (the hook: per row its kind and Yes, a refusal `x` and its reason)
    for __fvm_k in "${!__fvmd_it[@]}"; do if [[ -z ${__fvm_ix[k${__fvmd_it[__fvm_k]}]+x} ]]; then __fvm_ix[k${__fvmd_it[__fvm_k]}]=$__fvm_k; fi; done
    for __fvm_p in ${__FV_FM_EP[@]+"${__FV_FM_EP[@]}"}; do
        if [[ -n ${__fvmd_rf[k$__fvm_p]+x} ]]; then __fvm_hk+=("$__fvm_p" x "${__fvmd_rf[k$__fvm_p]}"); continue; fi
        __fvm_n=${__fvm_ix[k$__fvm_p]-}
        if [[ -z $__fvm_n ]]; then continue; fi
        __fvm_hk+=("$__fvm_p" "${__fvmd_kd[__fvm_n]}" "${__fvm_yr[__fvm_n]}")
    done
    fv.fm.errRetry fv.fm._delRetry "$__fvmd_ref" ${__fvm_hk[@]+"${__fvm_hk[@]}"} || :
    for __fvm_i in 0 1; do if [[ -n ${__FV_FM_D[__fvm_i]-} ]]; then fv.fm._reread "$__fvm_i"; fi; done
    fv.fm.errEnd Deleted "$(( __fvm_t - __fvm_s ))"
    if (( __fvm_out )); then fv.fm._delYdrop; fi
    if (( __fvm_own )); then exec {__fvm_hf}<&-; fi
    if (( __fvm_cx )); then __fvm_r=3; fi
    return "$__fvm_r"
}

# fv.fm._delYdrop — the end of the outermost delete: the fds DYF holds (its
# Yes answers) closed, and the Retry hook's Yes fields emptied (/dev/fd/FD would
# name whatever that fd is next): a later retry asks again
fv.fm._delYdrop() {
    local __fvm_f __fvm_k
    for __fvm_f in ${__FV_FM_DYF[@]+"${__FV_FM_DYF[@]}"}; do exec {__fvm_f}<&-; done
    __FV_FM_DYF=()
    if [ "${__FV_FM_EH[0]-}" = fv.fm._delRetry ]; then
        for (( __fvm_k = 2; __fvm_k + 2 < ${#__FV_FM_EH[@]}; __fvm_k += 3 )); do
            if ! [ "${__FV_FM_EH[__fvm_k + 1]}" = x ]; then __FV_FM_EH[__fvm_k + 2]=''; fi
        done
    fi
}

# fv.fm._delEt PATH — the row of PATH without a tool's message: the message
# that names `./NAME` (a pinned batch's operand) taken (fv.fm.errAdd's rule)
fv.fm._delEt() {
    [[ ${LC_ALL[@]@a} == *r* ]] || local LC_ALL=C
    local __fvm_i=${__FV_FM_EPX[k$1]-} __fvm_n=./${1##*/} __fvm_j
    if [[ -z $__fvm_i || -n ${__FV_FM_ET[__fvm_i]} ]]; then return 0; fi
    __fvm_n=${__fvm_n//[[:cntrl:]]/?}
    __fvm_j=${__FV_FM_EX[k$__fvm_n]-}
    if [[ -n $__fvm_j ]]; then __FV_FM_ET[__fvm_i]=${TJOB_LINES[__fvm_j]##*': '}; fi
}

# fv.fm._delChk — the re-check (1. above) of the items __fvmd_ok lists
# (indexes into __fvmd_it; __fvmd_kd, __fvmd_ref: fv.fm.delItems' locals, by
# dynamic scope): those that pass stay in __fvmd_ok, in order; each other is
# errAdd-ed with its reason (fv.fm._delWhy) and noted in __fvmd_rf (`k` +
# its path). Once per folder (an item's path less its last component): the
# -ef REF, the jail's walk (FM-N2), the S7 list (the folder's physical
# ancestors, the drive roots, `/`: as fv.fm._kc; a walk that
# does not reach a root keeps every real folder). Per item a few stats (a
# glob for an `e` kind). No fork
fv.fm._delChk() {
    local __fvm_k __fvm_p __fvm_n __fvm_f __fvm_w __fvm_x __fvm_e __fvm_j='' __fvm_cf='' __fvm_cr=0
    local __fvm_l=ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz __fvm_wr=0 __fvm_r __fvm_ds='' RESULT
    local -a __fvm_o=() __fvm_an=() __fvm_dr=()
    local -A __fvm_fe=() __fvm_jd=()
    if [[ $OSTYPE == cygwin* || $OSTYPE == msys* ]]; then __fvm_wr=1; fi
    if [[ -n ${KFM_JAIL+x} ]] && fv.fm._jailOk; then __fvm_j=$REPLY; fi
    for __fvm_k in ${__fvmd_ok[@]+"${__fvmd_ok[@]}"}; do
        __fvm_p=${__fvmd_it[__fvm_k]} __fvm_w=''
        __fvm_n=${__fvm_p##*/}
        if ! [[ $__fvm_p == /* ]] && ! { (( __fvm_wr )) && [[ $__fvm_p == ["$__fvm_l"]:/* ]]; }; then __fvm_w=path
        elif [[ $__fvm_p == */ ]]; then __fvm_w=slash
        elif [ "$__fvm_n" = . ] || [ "$__fvm_n" = .. ]; then __fvm_w=dots
        elif ! [[ -e $__fvm_p || -L $__fvm_p ]] && ! fv.fm._lgIs "$__fvm_p"; then __fvm_w=gone
        else
            __fvm_f=${__fvm_p%/*}
            if [[ -z $__fvm_f ]]; then __fvm_f=/; elif [[ $__fvm_f == ["$__fvm_l"]: ]]; then __fvm_f+=/; fi
            # (still in the folder the question was asked in)
            if [[ -n $__fvmd_ref ]]; then
                if [[ -z ${__fvm_fe[k$__fvm_f]+x} ]]; then
                    __fvm_fe[k$__fvm_f]=0
                    if tjob.heldPath "$__fvm_f" "$__fvmd_ref"; then __fvm_fe[k$__fvm_f]=1; fi
                fi
                if [ "${__fvm_fe[k$__fvm_f]}" = 0 ]; then __fvm_w=moved; fi
            fi
            # (S8: fv.fm._jail's answers — the last component never followed —, the walk once a folder)
            if [[ -z $__fvm_w && -n ${KFM_JAIL+x} ]]; then
                fv.fm._jailc "$__fvm_p"
                __fvm_w=$REPLY
            fi
            # (S7: a root; a real folder that holds the folder the items are in)
            if [[ -z $__fvm_w ]]; then
                __fvm_r=0
                tpath.isRoot "$__fvm_p" || __fvm_r=$?
                if (( __fvm_r != 1 )); then __fvm_w=keep; fi
            fi
            if [[ -z $__fvm_w && -d $__fvm_p && ! -L $__fvm_p ]]; then
                if [[ -z $__fvm_ds ]]; then
                    __fvm_ds=0
                    tpath.driveRoots __fvm_dr || __fvm_ds=$?
                fi
                if ! [ "$__fvm_cf" = "k$__fvm_f" ]; then
                    __fvm_cf=k$__fvm_f __fvm_an=() __fvm_cr=$__fvm_ds
                    tpath.physicalAncestors "$__fvm_f" __fvm_an || __fvm_cr=$?
                    __fvm_an+=(${__fvm_dr[@]+"${__fvm_dr[@]}"} /)
                fi
                if (( __fvm_cr != 0 )); then __fvm_w=keep
                else
                    for __fvm_e in "${__fvm_an[@]}"; do if [[ $__fvm_p -ef $__fvm_e ]]; then __fvm_w=keep; break; fi; done
                fi
            fi
            # (the file a plugin stands on, and what leads to it)
            if [[ -z $__fvm_w ]] && fv.fm._srcHit "$__fvm_p"; then __fvm_w=$REPLY; fi
            # (the kind the question saw: d a real folder, e one that was empty, l a link, f anything else)
            if [[ -z $__fvm_w && -n ${__fvmd_kd[__fvm_k]-} ]] && ! fv.fm._lgIs "$__fvm_p"; then
                if [[ -L $__fvm_p ]]; then __fvm_x=l; elif [[ -d $__fvm_p ]]; then __fvm_x=d; else __fvm_x=f; fi
                if [ "$__fvm_x" = d ] && [ "${__fvmd_kd[__fvm_k]}" = e ] && fv.fm._mt "$__fvm_p"; then __fvm_x=e; fi
                if ! [ "$__fvm_x" = "${__fvmd_kd[__fvm_k]}" ]; then __fvm_w=kind; fi
            fi
        fi
        if [[ -z $__fvm_w ]]; then __fvm_o+=("$__fvm_k"); continue; fi
        fv.fm._delWhy "$__fvm_w" "$__fvm_p"
        fv.fm.errAdd "$__fvm_p" "$REPLY"
        __fvmd_rf[k$__fvm_p]=$REPLY
    done
    __fvmd_ok=(${__fvm_o[@]+"${__fvm_o[@]}"})
}

# fv.fm._jailc PATH — fv.fm._jail's answer for many PATHs, the walk once a
# folder (FM-N2): REPLY '' inside, else its word. The caller's __fvm_j is the
# jail (fv.fm._jailOk's REPLY; '' a bad one: fv.fm._jailD says so) and its
# assoc __fvm_jd the folders walked. KFM_JAIL is set
fv.fm._jailc() {
    local __fvm_c='' __fvm_x RESULT
    if [[ -n $1 ]]; then
        tpath.getRuntimePath "$1" >/dev/null || { REPLY=path; return 0; }
        __fvm_c=$RESULT
    fi
    __fvm_x=${__fvm_c##*/}
    if [[ -z $__fvm_x ]] || [ "$__fvm_x" = . ] || [ "$__fvm_x" = .. ]; then REPLY=dots; return 0; fi
    if [[ -n $__fvm_j ]] && ! [[ -L $__fvm_c ]] && [[ $__fvm_c -ef $__fvm_j ]]; then REPLY=jailroot; return 0; fi
    __fvm_x=.
    if [[ $__fvm_c == */* ]]; then __fvm_x=${__fvm_c%/*}/; fi
    if [[ -z ${__fvm_jd[k$__fvm_x]+x} ]]; then
        if fv.fm._jailD "$__fvm_x"; then __fvm_jd[k$__fvm_x]=''; else __fvm_jd[k$__fvm_x]=${REPLY:-outside}; fi
    fi
    REPLY=${__fvm_jd[k$__fvm_x]}
}

# fv.fm._mt DIR — rc 0: DIR is a folder that can be listed and holds
# nothing (dot names count; GLOBIGNORE set: not known, rc 1). A glob, no fork
fv.fm._mt() {
    local __fvm_f __fvm_s='' __fvm_r=0
    if [[ -n ${GLOBIGNORE-} ]] || ! [[ -d $1 && -r $1 && -x $1 ]]; then return 1; fi
    if shopt -q dotglob; then __fvm_s+=d; fi
    if shopt -q nullglob; then __fvm_s+=n; fi
    if shopt -q failglob; then __fvm_s+=f; fi
    shopt -s dotglob nullglob
    shopt -u failglob
    for __fvm_f in "$1"/*; do __fvm_r=1; break; done
    if ! [[ $__fvm_s == *d* ]]; then shopt -u dotglob; fi
    if ! [[ $__fvm_s == *n* ]]; then shopt -u nullglob; fi
    if [[ $__fvm_s == *f* ]]; then shopt -s failglob; fi
    return "$__fvm_r"
}

# fv.fm._delWhy WORD [PATH] — REPLY = the error list's text for a refusal's word
# (fv.fm._delChk, fv.fm._cpChk; the path checks' words, stage 13), a move's
# own way (fv.fm._cpTxt); with the item's PATH a `gone` that is there, but under
# a name the Windows runtimes have cut, is told as that
fv.fm._delWhy() {
    case $1 in
        gone)
            REPLY='it is no longer there'
            if [[ -n ${2-} ]] && fv.fm._tooLong "$2"; then REPLY=$__FV_FM_LONGNM; fi ;;
        moved) REPLY='refused: its folder is no longer the one it was asked in' ;;
        kind) REPLY='refused: it changed after the question' ;;
        slash) REPLY='refused: a path that ends in /' ;;
        dots) REPLY='refused: . or ..' ;;
        keep) REPLY='refused: a folder that holds this panel, or a root' ;;
        outside) REPLY='refused: it is outside the jail (KFM_JAIL)' ;;
        jail) REPLY='refused: KFM_JAIL is not an absolute path of a folder' ;;
        jailroot) REPLY='refused: it is the jail (KFM_JAIL)' ;;
        isopen) REPLY='refused: a panel has this file open' ;;
        leads) REPLY='refused: it leads to a file that a panel has open' ;;
        hasopen) REPLY='refused: it holds a file that a panel has open' ;;
        mayopen) REPLY='refused: kfm cannot tell whether it holds a file that a panel has open' ;;
        topen) REPLY='refused: a panel has the file of that name in the target open' ;;
        tleads) REPLY='refused: what the target has under that name leads to a file that a panel has open' ;;
        notdir) REPLY='refused: its folder is gone' ;;
        itself) REPLY='refused: a folder cannot be copied into itself' ;;
        same) REPLY='refused: a copy onto itself' ;;
        exists) REPLY='already exists in the target' ;;
        file) REPLY='the target has a file (or a link) of that name, not a folder' ;;
        folder) REPLY='the target has a folder of that name' ;;
        other) REPLY='the target has it under another name' ;;
        noread) REPLY='cannot replace: the folder in the target cannot be read' ;;
        nowrite) REPLY='cannot replace: folder not writable' ;;
        device) REPLY='another file system is there in the target: copy into it by itself' ;;
        unknown) REPLY='cannot replace: what is in the target could not be checked' ;;
        many) REPLY='cannot replace: its name in the target could not be checked (too many there that are not ASCII)' ;;
        unsure) REPLY='perhaps not copied: what is in the target now could not be checked' ;;
        readonly) REPLY='it is read-only in the target' ;;
        walk) REPLY='not copied: what it holds could not be read whole' ;;
        late) REPLY='appeared in the target during the copy' ;;
        changed) REPLY='changed in the target during the copy' ;;
        gonedir) REPLY='perhaps not copied: its folder in the target moved in the last step; check it' ;;
        lost) REPLY='not copied: its copy went from the staging folder' ;;
        own) REPLY='refused: a name kfm uses itself while it copies' ;;
        twice) REPLY='not copied: another item has the same name in the target' ;;
        away) REPLY='not copied: the target folder moved during the copy' ;;
        names) REPLY="not copied: its name could not be checked against the other items' names" ;;
        deep) REPLY='refused: too deep to check' ;;
        nofd) REPLY='refused: the target folder cannot be held open' ;;
        nohold) REPLY='refused: its folder cannot be held open' ;;
        rosrc) REPLY='not copied: its folder is not writable' ;;
        holds) REPLY='refused: the folder of that name in the target holds it' ;;
        went) REPLY='it is neither in its folder nor in the target now' ;;
        both) REPLY='perhaps cut short: a part of it may be in its folder only, another in the target only; delete neither before you looked' ;;
        bothf) REPLY='perhaps cut short: its source is whole; what the target has under its name may be a part of it, or another one' ;;
        *) REPLY='refused: a path that cannot be checked' ;;
    esac
    # (out of a plugin: there is no source to look at)
    if [[ -n ${__fvmc_un-} ]]; then
        if [ "$1" = went ] || [ "$1" = moved ]; then REPLY='not copied: what the plugin gave has gone from the temporary folder'
        elif [ "$1" = both ] || [ "$1" = bothf ]; then REPLY='perhaps cut short: look at what the target has under its name'
        elif [ "$1" = nohold ]; then REPLY='not copied: the temporary folder cannot be held open'
        elif [[ -n ${__fvmc_ug-} ]]; then
            if [ "$1" = topen ]; then REPLY='refused: the file of that name in the target is an archive to unpack, or a panel has it open'
            elif [ "$1" = tleads ]; then REPLY='refused: what the target has under that name leads to an archive to unpack, or to a file that a panel has open'; fi
        fi
    fi
    fv.fm._cpTxt '' "$REPLY"
}

# fv.fm._delRetry REF (PATH KIND YES)… LIST — the Retry hook (errRetry;
# stage 16's contract), never weaker than the first run: the paths of LIST
# whose triple has a KIND (`''`, d, e, l, f) are deleted again by
# fv.fm.delItems with REF, their KINDS and their YES (/dev/fd/FD: the Yes holds
# while the item is that folder); a refused one (KIND `x`, YES its reason)
# and one the hook does not know are listed again, never run (a run that
# deleted nothing lists itself what it did not run: fv.fm.delItems). The
# hook it leaves covers every row.
# rc 0 (its list is the whole truth); 1 a bad call (nothing run)
fv.fm._delRetry() {
    local __fvm_k __fvm_p __fvm_n=$#
    if (( __fvm_n < 2 || (__fvm_n - 2) % 3 )); then return 1; fi
    local -n __fvm_rl=${!__fvm_n}
    local -a __fvm_h=() fmdr_i=() fmdr_k=() fmdr_y=() __fvm_x=()
    __fvm_h=("${@:2:__fvm_n - 2}")
    local -A __fvm_ki=()
    for (( __fvm_k = 0; __fvm_k + 2 < ${#__fvm_h[@]}; __fvm_k += 3 )); do __fvm_ki[k${__fvm_h[__fvm_k]}]=$__fvm_k; done
    for __fvm_p in ${__fvm_rl[@]+"${__fvm_rl[@]}"}; do
        __fvm_k=${__fvm_ki[k$__fvm_p]-}
        if [[ -z $__fvm_k ]]; then __fvm_x+=("$__fvm_p" x 'refused: not one this delete asked about')
        elif [ "${__fvm_h[__fvm_k + 1]}" = x ]; then __fvm_x+=("$__fvm_p" x "${__fvm_h[__fvm_k + 2]}")
        else fmdr_i+=("$__fvm_p") fmdr_k+=("${__fvm_h[__fvm_k + 1]}") fmdr_y+=("${__fvm_h[__fvm_k + 2]}"); fi
    done
    if (( ${#fmdr_i[@]} )); then
        fv.fm.delItems fmdr_i "$1" fmdr_k fmdr_y || :
    fi
    if ! [ "${__FV_FM_EH[0]-}" = fv.fm._delRetry ]; then fv.fm.errRetry fv.fm._delRetry "$1" || :; fi
    for (( __fvm_k = 0; __fvm_k + 2 < ${#__fvm_x[@]}; __fvm_k += 3 )); do
        __fvm_p=${__fvm_x[__fvm_k]}
        if [ "${__fvm_x[__fvm_k + 1]}" = x ]; then fv.fm.errAdd "$__fvm_p" "${__fvm_x[__fvm_k + 2]}"; fi
        __FV_FM_EH+=("$__fvm_p" "${__fvm_x[__fvm_k + 1]}" "${__fvm_x[__fvm_k + 2]}")
    done
    return 0
}

# fv.fm._delRx [VAR] — the rm flags (JRX, JRP) and, where find has no -printf
# (tjob.findPrints), the stat that reads a device (JSD), probed once a session, before the
# job, never in a poll: in a folder of kfm's own (`.kfm-rx-PID-K`, made by
# mkdir without -p in TMPDIR — an absolute folder — else /tmp, and held
# open, tjob.hold: only that very folder is removed at the end — rm -rf,
# else find -depth -delete —, whatever the probe ended with, while it holds
# the mark kfm put in it (`.kfm-id-…`: where the hold is by physical path,
# tjob.heldTells, a folder swapped in at that path has none); one made but not held
# is removed at once by rmdir: none left behind — but one someone else moved
# away, which kfm cannot find), each tool run as a
# batch runs it (tjob.tool: env, never a shell function; the fds closed;
# its output into a file of that folder). JSD: `stat -c %d -- F` (GNU), then
# `stat -f %d -- F` (BSD) on that folder: the first whose status is 0 and
# whose output is one line of digits (1, 2), else 0. JRX: S a folder with a
# file in it, `rm -rf FLAG -- S` for FLAG `--one-file-system` (GNU), then
# `-x` (BSD): the first whose status is 0, whose output is empty and after
# which S is gone; none: `-`. Then the same for `[JRX]
# --preserve-root=all` (GNU: an operand that is itself a mount point is
# refused): JRP, else `-`. rc 1, JRX `?` (unproven: the delete then runs
# without a flag; fv.fm._delete probes again at the next F8, critic L5): no
# folder could be made, or S not (JSD then stays '': not known). VAR given: that
# variable of the caller's in JSD's place ('' to be probed; a move's: fv.fm._cpRun)
fv.fm._delRx() {
    local -n __fvm_dv=${1:-__FV_FM_JSD}
    local __fvm_t=${TMPDIR-} __fvm_p='' __fvm_i __fvm_f __fvm_r __fvm_n=0 __fvm_h='' __fvm_x=0 __fvm_v __fvm_w __fvm_m=.kfm-id-$RANDOM$RANDOM$RANDOM __fvm_pf=0 RESULT=''
    if tjob.findPrints; then __fvm_pf=1; fi
    if [[ -z $__FV_FM_JRX ]]; then __fvm_x=1; fi
    if (( ! __fvm_x )) && { (( __fvm_pf )) || [[ -n $__fvm_dv ]]; }; then [[ $__FV_FM_JRX != '?' ]]; return; fi
    if ! [[ $__fvm_t == /* && -d $__fvm_t ]]; then __fvm_t=/tmp; fi
    for (( __fvm_i = 0; __fvm_i < 16; __fvm_i++ )); do
        if ! [[ -d $__fvm_t ]]; then break; fi
        __FV_FM_NK=$(( __FV_FM_NK + 1 ))
        fv.fm._join "$__fvm_t" ".kfm-rx-$BASHPID-$__FV_FM_NK"
        __fvm_p=$REPLY
        if [[ -e $__fvm_p || -L $__fvm_p ]]; then __fvm_p=''; continue; fi
        if tjob.tool /dev/null mkdir -- "$__fvm_p" && [[ -d $__fvm_p && ! -L $__fvm_p ]]; then
            tjob.hold "$__fvm_p" || :
            __fvm_h=$RESULT
            # (made but not held: removed again — rmdir: an empty folder only, never through a link)
            if [[ -z $__fvm_h ]]; then tjob.tool /dev/null rmdir -- "$__fvm_p" || :; fi
            # (a mark of its own inside: where the hold is by physical path — tjob.heldTells — another folder put at that path has none)
            if [[ -n $__fvm_h ]]; then { : > "$__fvm_p/$__fvm_m"; } 2>/dev/null || :; fi
        fi
        if [[ -z $__fvm_h ]]; then __fvm_p=''; fi
        break
    done
    if [[ -z $__fvm_p ]]; then
        if (( __fvm_x )); then __FV_FM_JRX='?' __FV_FM_JRP=-; fi
        [[ $__FV_FM_JRX != '?' ]]
        return
    fi
    if (( ! __fvm_pf )) && [[ -z $__fvm_dv ]]; then
        __fvm_dv=0
        for __fvm_i in 1 2; do
            __fvm_f=-c __fvm_v='' __fvm_w=''
            if (( __fvm_i == 2 )); then __fvm_f=-f; fi
            if tjob.tool "$__fvm_p/d$__fvm_i" stat "$__fvm_f" %d -- "$__fvm_p" \
                && { IFS= read -r __fvm_v && ! IFS= read -r -d '' __fvm_w; } < "$__fvm_p/d$__fvm_i" \
                && [[ -n $__fvm_v && $__fvm_v != *[!0123456789]* && -z $__fvm_w ]]; then __fvm_dv=$__fvm_i; break; fi
        done
    fi
    for __fvm_f in --one-file-system -x '' --preserve-root=all; do
        if (( ! __fvm_x )); then break; fi
        if [[ -z $__fvm_f ]]; then
            # (the flag known: now --preserve-root=all, after it)
            if [[ -z $__FV_FM_JRX ]] && (( __fvm_n == 2 )); then __FV_FM_JRX=-; fi
            if [[ -z $__FV_FM_JRX ]]; then break; fi
            continue
        fi
        if [[ $__fvm_f != --preserve-root=all && -n $__FV_FM_JRX ]]; then continue; fi
        if ! { tjob.tool /dev/null mkdir -- "$__fvm_p/s" && : > "$__fvm_p/s/f"; } 2>/dev/null; then break; fi
        __fvm_r=0 __fvm_n=$(( __fvm_n + 1 ))
        if [ "$__fvm_f" = --preserve-root=all ] && [[ $__FV_FM_JRX != - ]]; then
            tjob.tool "$__fvm_p/o$__fvm_n" rm -rf "$__FV_FM_JRX" "$__fvm_f" -- "$__fvm_p/s" || __fvm_r=$?
        else tjob.tool "$__fvm_p/o$__fvm_n" rm -rf "$__fvm_f" -- "$__fvm_p/s" || __fvm_r=$?; fi
        if (( ! __fvm_r )) && ! [[ -e $__fvm_p/s || -L $__fvm_p/s || -s $__fvm_p/o$__fvm_n ]]; then
            if [ "$__fvm_f" = --preserve-root=all ]; then __FV_FM_JRP=$__fvm_f; else __FV_FM_JRX=$__fvm_f; fi
        else tjob.tool /dev/null rm -rf -- "$__fvm_p/s" || :; fi
    done
    if (( __fvm_x )); then
        if [[ -z $__FV_FM_JRX ]]; then __FV_FM_JRX='?'; fi
        if [[ -z $__FV_FM_JRP ]]; then __FV_FM_JRP=-; fi
    fi
    if [[ ${__fvm_p##*/} == .kfm-rx-* && -d $__fvm_p && ! -L $__fvm_p && -f $__fvm_p/$__fvm_m && ! -L $__fvm_p/$__fvm_m ]] && tjob.held "$__fvm_p" "$__fvm_h"; then tjob.tool /dev/null rm -rf -- "$__fvm_p" || tjob.tool /dev/null find -P "$__fvm_p" -depth -delete || :; fi
    exec {__fvm_h}<&-
    [[ $__FV_FM_JRX != '?' ]]
}

# fv.fm._cdw N TEXT — rc 0 when TEXT (blanks around it ignored) is a lone
# `cd` (Q2: it moves the panel, a child's cd would not): REPLY = the folder
# for panel N, absolute (fv.fm._abs), or '' (`cd -` before any change:
# nothing), or the word itself, as it is, when it begins with a plugin's `NAME:`
# (fv.fm._plName: a place, not a folder; `./NAME:x` is the folder). The words
# after `cd` are split and quote-removed first (as bash
# reads them: blanks between words; 'single quoted', "double quoted" with
# \" \\ \$ \` escaped, \X for X outside quotes), then bash's cd rules apply
# to the values: a first word `--` is skipped; no word: $HOME; `-` (quoted
# or not, after `--` too): OLD[N]; a `~` first and unquoted, alone or before
# an unquoted `/`: $HOME there. A relative folder (not `/`, `.`, `..`,
# `./…`, `../…`) is looked up in CDPATH as bash does (each entry, `:`
# apart: an empty one is panel N's folder, a relative one from it; the
# first that is a folder), then from panel N's folder — never from kfm's
# own $PWD. On the Windows runtimes `\` is `/`, and a drive path (C:, C:/…,
# C:\…) or a UNC path (//host…, \\host…) is absolute as it is.
# rc 1 (run as a command): anything else — an option (a value starting with
# `-` before `--`), two words, an expansion or a substitution (an unquoted
# or double-quoted $ or `), a pattern (* ? [ ] { } unquoted), an operator
# (; & | < > ( ) unquoted), a comment (`#` starting a word), `~user`, a `~`
# unquoted elsewhere (bash expands `a=~/x`), `cd ''`, a quote left open,
# $HOME unset or empty where it is needed, a drive-relative C:x
fv.fm._cdw() {
    local __fvm_s=$2 __fvm_w='' __fvm_c __fvm_q='' __fvm_i=0 __fvm_n __fvm_in=0 __fvm_o=0 __fvm_wr=0 __fvm_d __fvm_p
    local __fvm_x=$';&|<>()$`*?[]{}' __fvm_l=ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz __fvm_e='"\$`'
    local -a __fvm_a=()
    __fvm_s=${__fvm_s#"${__fvm_s%%[![:blank:]]*}"} __fvm_s=${__fvm_s%"${__fvm_s##*[![:blank:]]}"}
    if ! [ "${__fvm_s:0:2}" = cd ] || [[ -n ${__fvm_s:2:1} && ${__fvm_s:2:1} != [[:blank:]] ]]; then return 1; fi
    __fvm_s=${__fvm_s:2} __fvm_n=${#__fvm_s}
    # (the words: quote removal, a character at a time)
    while (( __fvm_i < __fvm_n )); do
        __fvm_c=${__fvm_s:__fvm_i:1} __fvm_i=$(( __fvm_i + 1 ))
        if [ "$__fvm_q" = "'" ]; then
            if [ "$__fvm_c" = "'" ]; then __fvm_q=''; else __fvm_w+=$__fvm_c; fi
        elif [ "$__fvm_q" = '"' ]; then
            if [ "$__fvm_c" = '"' ]; then __fvm_q=''
            elif [ "$__fvm_c" = '$' ] || [ "$__fvm_c" = '`' ]; then return 1
            elif [ "$__fvm_c" = '\' ] && [[ -n ${__fvm_s:__fvm_i:1} && $__fvm_e == *"${__fvm_s:__fvm_i:1}"* ]]; then
                __fvm_w+=${__fvm_s:__fvm_i:1} __fvm_i=$(( __fvm_i + 1 ))
            else __fvm_w+=$__fvm_c; fi
        elif [[ $__fvm_c == [[:blank:]] ]]; then
            if (( __fvm_in )); then __fvm_a+=("$__fvm_w"); __fvm_w='' __fvm_in=0; fi
        else
            if (( ! __fvm_in )); then
                __fvm_in=1
                if [ "$__fvm_c" = '#' ]; then return 1; fi
                if [ "$__fvm_c" = '~' ]; then
                    # (a tilde prefix: `~` alone or before `/`; ~user, ~+, ~- run as a command)
                    __fvm_p=${__fvm_s:__fvm_i:1}
                    if [[ -n $__fvm_p && $__fvm_p != / && $__fvm_p != [[:blank:]] ]]; then return 1; fi
                    [[ -n ${HOME-} ]] || return 1
                    __fvm_w=${HOME%/}
                    if [[ -z $__fvm_w && $__fvm_p != / ]]; then __fvm_w=/; fi
                    continue
                fi
            fi
            if [ "$__fvm_c" = "'" ] || [ "$__fvm_c" = '"' ]; then __fvm_q=$__fvm_c
            elif [ "$__fvm_c" = '\' ]; then
                if (( __fvm_i >= __fvm_n )); then return 1; fi
                __fvm_w+=${__fvm_s:__fvm_i:1} __fvm_i=$(( __fvm_i + 1 ))
            elif [ "$__fvm_c" = '~' ] || [[ $__fvm_x == *"$__fvm_c"* ]]; then return 1
            else __fvm_w+=$__fvm_c; fi
        fi
    done
    if [[ -n $__fvm_q ]]; then return 1; fi
    if (( __fvm_in )); then __fvm_a+=("$__fvm_w"); fi
    # (the values: bash's cd)
    if (( ${#__fvm_a[@]} )) && [ "${__fvm_a[0]}" = -- ]; then __fvm_o=1 __fvm_a=("${__fvm_a[@]:1}"); fi
    if (( ${#__fvm_a[@]} > 1 )); then return 1; fi
    if (( ! ${#__fvm_a[@]} )); then
        [[ -n ${HOME-} ]] || return 1
        __fvm_w=$HOME
    else
        __fvm_w=${__fvm_a[0]}
        if [ "$__fvm_w" = - ]; then REPLY=${__FV_FM_OLD[$1]-}; return 0; fi
        if [[ -z $__fvm_w ]] || { (( ! __fvm_o )) && [[ $__fvm_w == -* ]]; }; then return 1; fi
        # (before `\` is turned, CDPATH and the panel's folder)
        if fv.fm._plName "$__fvm_w"; then REPLY=$__fvm_w; return 0; fi
    fi
    if [[ $OSTYPE == cygwin* || $OSTYPE == msys* ]]; then
        __fvm_wr=1
        # (a lone `//`: Cygwin's list of the network's hosts, not a folder)
        if [[ $__fvm_w == [/\\][/\\] ]]; then return 1; fi
        if [[ $__fvm_w == ["$__fvm_l"]: || $__fvm_w == ["$__fvm_l"]:[/\\]* || $__fvm_w == [/\\][/\\][!/\\]* ]]; then
            fv.fm._abs "$__fvm_w"
            return 0
        fi
        if [[ $__fvm_w == ["$__fvm_l"]:* ]]; then return 1; fi
        __fvm_w=${__fvm_w//\\//}
    fi
    if [[ $__fvm_w == /* ]]; then fv.fm._abs "$__fvm_w"; return 0; fi
    fv.fm._base "$1"
    __fvm_d=${REPLY%/}
    if [[ -n ${CDPATH-} ]] && ! [[ $__fvm_w == . || $__fvm_w == .. || $__fvm_w == ./* || $__fvm_w == ../* ]]; then
        __fvm_s=${CDPATH}:
        while [[ -n $__fvm_s ]]; do
            __fvm_p=${__fvm_s%%:*} __fvm_s=${__fvm_s#*:}
            # (an empty entry: from the panel's folder, as a relative one)
            if ! [[ $__fvm_p == /* ]] && ! { (( __fvm_wr )) && [[ $__fvm_p == ["$__fvm_l"]:[/\\]* ]]; }; then __fvm_p=$__fvm_d/$__fvm_p; fi
            if [[ -d ${__fvm_p%/}/$__fvm_w ]]; then fv.fm._abs "${__fvm_p%/}/$__fvm_w"; return 0; fi
        done
    fi
    fv.fm._abs "$__fvm_d/$__fvm_w"
}

# TFmWindow.GetPalette / TFilePanel.GetPalette, TFmBar.GetPalette (funcs)
fv.fm._wPal() { RESULT='8 9 10 11 12 13 14 15 16 17 18 19 20 21 22 23'; }
fv.fm._pPal() { RESULT='9 10 11 12 13 14 15 16 8'; }

# TFmWindow.GetTitle MAXSIZE (func) — the Title through fv.fm._lcut (a
# MAXSIZE that is not digits: the Title as it is). REPLY kept
fv.fm._wTitle() {
    local -n __fvm_d=${1}_data
    local __fvm_m=${2-} __fvm_y=${REPLY-}
    RESULT=${__fvm_d[Title]-}
    if [[ -z $__fvm_m || $__fvm_m == *[!0123456789]* || ${#__fvm_m} -gt 9 ]]; then return 0; fi
    fv.fm._lcut "$RESULT" "$(( 10#$__fvm_m ))"
    RESULT=$REPLY REPLY=$__fvm_y
}

# fv.fm._lcut TEXT M — REPLY = TEXT in at most M cells (M >= 0), LW = its
# cells: TEXT as it is when it fits; wider, `…` and its last characters
# that fit in M-1 (M 1 or 0: its first M). Any other than printable ASCII
# goes by fv.fm._cl's clusters (a control or format character, an invalid
# byte each `?`); clusters refusing TEXT: TEXT as it is, LW its characters
fv.fm._lcut() {
    local __fvm_m=$2 __fmc_k __fmc_n=0 __fmc_o=0 __fmc_s='' IFS=''
    local -a __fmc_l=() __fmc_c=()
    REPLY=$1 __FV_FM_LW=${#1}
    if [[ $1 != $__FV_VS_PNA ]]; then
        if (( ${#1} > __fvm_m )); then
            if (( __fvm_m > 1 )); then REPLY=$__FV_FM_ELL${1:${#1}-__fvm_m+1}; else REPLY=${1:0:__fvm_m}; fi
            __FV_FM_LW=$__fvm_m
        fi
        return 0
    fi
    fv.fm._cl "$1" || return 0
    for __fmc_k in "${__fmc_c[@]}"; do __fmc_n=$(( __fmc_n + __fmc_k )); done
    REPLY=${__fmc_l[*]} __FV_FM_LW=$__fmc_n
    if (( __fmc_n <= __fvm_m )); then return 0; fi
    __fmc_n=0
    for (( __fmc_k = ${#__fmc_l[@]} - 1; __fmc_k >= 0; __fmc_k-- )); do
        if (( __fmc_n + __fmc_c[__fmc_k] > __fvm_m - 1 )); then break; fi
        __fmc_s=${__fmc_l[__fmc_k]}$__fmc_s __fmc_n=$(( __fmc_n + __fmc_c[__fmc_k] ))
    done
    REPLY='' __FV_FM_LW=0
    if (( __fvm_m >= 1 )); then REPLY=$__FV_FM_ELL$__fmc_s __FV_FM_LW=$(( __fmc_n + 1 )); fi
}

# fv.fm._colors — the panel colours into the app palette's entries 16-23
# (FV's cyan window, which kfm does not use) and 15 (the blue window's
# reserved one), MC's default skin but for the marks (X8, FM-D21; FG BG BOLD,
# the 256-colour indices): file and link lightgray, folder bright white, an
# executable bright green, a link to nothing bright magenta, marked bright
# red, the focused row black on cyan (marked: bright white on red, red on
# cyan could not be read), the titles, totals and labels (15) yellow. One fv.app.setAppPalettes before the first paint (FV_APP '' for
# the call: no redraw); the application's Done puts the colours back
fv.fm._colors() {
    local FV_APP=''
    fv.app.setAppPalettes '15 11 4 1' '16 7 4 0' '17 15 4 1' '18 10 4 1' '19 7 4 0' '20 9 4 1' '21 0 6 0' '22 15 1 1' '23 13 4 0' || :
}
