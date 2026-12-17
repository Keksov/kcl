#!/usr/bin/env bash
[[ ${__KK_UNITS[@]@a} == A* ]] || source "${BASH_SOURCE%fv.fm.sh}../../kbool.sh" || return
kk.unit fv.fm || return $__kk_unit_rc

# fv.fm — kfm, a two-panel file manager on the fv.* text UI (plan
# kcl/docs/dev/fm/PLAN.md, owner decisions FM-D1..FM-D18; work in progress).
# Stage 2, the skeleton: the application TFmApp (§4.2) with two panels side
# by side, a one-row command line and the function-key bar (the NC / MC
# layout, no menu bar: X6), `fv.fm.main` (the face bin/kfm calls) with the
# headless options, Tab, F10 / Alt+X and Ctrl+C as a key (FM-D14).
#
#   fv.fm.main [--fv-headless [--fv-keys FILE] [--fv-size WxH] [--fv-out FILE]]
#              [--] [DIR1 [DIR2]]
#
# The layout (H rows): rows 0 … H-3 the desktop with the two panels (TWindow
# frames titled with their folder, each holding a TFilePanel), row H-2 the
# command line (TCmdLine: the prompt `DIR$ ` of the active panel, empty),
# row H-1 the key bar (a TStatusLine: `1Help 2Menu 3View 4Edit 5Copy
# 6RenMov 7Mkdir 8Delete 9PullDn 10Quit`; F1-F9 post the commands cmFmHelp
# cmFmUserMenu cmFmView cmFmEdit cmFmCopy cmFmRenMov cmFmMkdir cmFmDelete
# cmMenu, which nothing handles yet; F10 and Alt+X post cmQuit).
#
# The panels (X9): the left one shows DIR1 (default $PWD), the right one
# DIR2 (default DIR1). A panel is a TListViewer whose List is the folder's
# names from tdirectory.getEntriesInfo — names only, drawn by TListViewer's
# own Draw, so a control character or an invalid UTF-8 byte in a name
# reaches the terminal only through fv.video's checked path (as `?`). The
# model (sizes, sort modes, `..`, marks) is stage 4, the painter stage 6.
#
# Name order (§5.3, FM-D6): the glob's, in bytes. fv.fm.main sets a global
# `GLOBSORT=` once (bash 5.3 imports GLOBSORT from the environment and an
# imported value sorts only after the shell's first assignment of it — so
# never a `local GLOBSORT=`, whose restore on return would switch the
# imported value on) and fv.fm._read pins the collation with a guarded
# `local LC_ALL=C` around the lister call (a readonly LC_ALL is left alone:
# kcl README §1.6).
#
# Ctrl+C (FM-D14, §7.3) is a key, as in Midnight Commander: fv.fm._main sets
# FV_VIDEO_CTRLC=key (a local; a readonly one is left alone), so fv.video's
# initVideo undefines the tty's intr character in its raw-mode stty (no fork
# of ours; the saved stty -g puts it back on every exit path): a typed Ctrl+C
# is the byte 0x03 = kbCtrlC, no SIGINT, ISIG on or not, and under the kitty
# protocol its report is the key too. TFmApp.HandleEvent takes it (NCC
# counts it); it does nothing yet (stage 11: the command line cleared, a
# dialog closed, a job cancelled) and never quits. A SIGINT from outside
# (`kill -INT`) still quits with the terminal restored (130), as SIGTERM and
# SIGHUP do (143 / 129): fv.video's traps, which also run the caller's own
# INT / TERM / HUP handlers and put them back — kfm sets no trap. Headless
# (--fv-headless) a 0x03 in the key file is the key; a SIGINT is the
# caller's business (its trap, else the default: 130). Not probed yet: the
# Windows console runtimes without a pty (a native console under conhost or
# Windows Terminal; a VM probe is due before stage L, with "count SIGINT as
# the key" as the fallback for those runtimes only). With a TUI already on
# when fv.fm.main is called (FV_VIDEO_ON) the option cannot apply: Ctrl+C
# then stays that TUI's interrupt.
#
# Status (fv.fm.main's rc, bin/kfm's exit): 0 quit (F10, Alt+X); 255 bad
# options, a DIR that is not a folder, no terminal, a running fv application,
# or the key input ended before a quit (one line on stderr but for the
# last); 130 / 129 / 143 SIGINT / SIGHUP / SIGTERM (fv.video's, the terminal
# restored).
#
# Conventions (as the other fv units): locals `__fvm_*`, globals `__FV_FM_*`,
# the panels' arrays `__FMFV_<N>_*` (fv.views refuses List names that start
# with _fv / __fv); the views by reserved names (fv.views._newReserved:
# `__fvfmapp`, `__fvfmapp__fvfmw0`, …), so fv.fm.main in a bash of yours
# never meets a view of yours; fork-free on every path; set -eu clean; names
# and options compared with `[ "$a" = "$b" ]` (nocasematch). Friend uses (the
# same framework): fv.views' __FV_VW_IMPL (the elision table: TFmApp's and
# TCmdLine's bodies are registered there, as fv.dlg's and fv.serve's),
# __FV_VW_LIVE, __FV_VW_EOF, _newReserved, _virt; fv.app's _appEvent;
# fv.video's _gu (the locale scope of the entry point).

kk.uses kklass_pascal fv.app tdirectory || return
# lazy image: in kfm's own image (`kk.image fv.fm`) the classes every start
# loads (kklass LAZY_PLAN §7.9, option (c))
kk.lazy --eager --own TFmApp TFilePanel TCmdLine TApplication TDesktop TBackground TWindow TFrame TListViewer TStatusLine || return

# ---- state ----------------------------------------------------------------------
# NCC       the kbCtrlC keys TFmApp.HandleEvent took (a test's view)
# APP       the application while fv.fm.main runs ('' otherwise)
# CMD       the command line view; W[] / P[] the panels' windows / panels
#           (index 0 left, 1 right)
# ACT       the window whose folder the prompt shows (TCmdLine's last draw)
# __FMFV_<N>_name/_kind/_size/_mtime/_mode  panel N's listing (getEntriesInfo)
declare -g __FV_FM_NCC=0 __FV_FM_APP='' __FV_FM_CMD='' __FV_FM_ACT=''
declare -ga __FV_FM_W __FV_FM_P __FMFV_0_name __FMFV_0_kind __FMFV_0_size __FMFV_0_mtime __FMFV_0_mode \
    __FMFV_1_name __FMFV_1_kind __FMFV_1_size __FMFV_1_mtime __FMFV_1_mode
__FV_FM_W+=() __FV_FM_P+=() __FMFV_0_name+=() __FMFV_0_kind+=() __FMFV_0_size+=() __FMFV_0_mtime+=() __FMFV_0_mode+=()
__FMFV_1_name+=() __FMFV_1_kind+=() __FMFV_1_size+=() __FMFV_1_mtime+=() __FMFV_1_mode+=()

# ---- the classes ------------------------------------------------------------------
# TFmApp : TApplication — kfm's application (§4.2). InitStatusLine: the key
# bar. InitDesktop: the extent less the command line's row and the key
# bar's. HandleEvent: Tab and Ctrl+C first, then TApplication's; the prompt
# drawn again when the active panel changed. The bodies are registered in
# fv.views' __FV_VW_IMPL (fv.dlg's TDlgApp does the same): no kklass
# dispatch per event
class TFmApp : TApplication
    public
        nofields override proc InitStatusLine
        nofields override proc InitDesktop
        nofields override proc HandleEvent
end
TFmApp.InitStatusLine() { fv.fm._initStatus "$this" || return; }
TFmApp.InitDesktop() { fv.fm._initDesktop "$this" || return; }
TFmApp.HandleEvent() { fv.fm._appEvent "$this" "$@" || return; }
build TFmApp

# TFilePanel : TListViewer — a panel (§4.2): Dir its folder; its List the
# names (stage 2: TListViewer's own Draw; the model is stage 4)
class TFilePanel : TListViewer
    public
        var Dir
end
build TFilePanel

# TCmdLine : TView — the command line's row (§7.1): the active panel's
# prompt `DIR$ ` and blanks, in colour 8 (TView has no palette: the app
# palette's entry 8). Stage 11 makes it the input line
class TCmdLine : TView
    public
        nofields override proc Draw
end
TCmdLine.Draw() { fv.fm._clDraw "$this" || return; }
build TCmdLine

# fv.fm._register — the bodies into fv.views' elision table (at load, and
# again by fv.fm.main when an entry is missing)
fv.fm._register() {
    __FV_VW_IMPL[TFmApp.InitStatusLine]=fv.fm._initStatus
    __FV_VW_IMPL[TFmApp.InitDesktop]=fv.fm._initDesktop
    __FV_VW_IMPL[TFmApp.HandleEvent]=fv.fm._appEvent
    __FV_VW_IMPL[TCmdLine.Draw]=fv.fm._clDraw
}
fv.fm._register

# ---- the bodies ---------------------------------------------------------------------
# TFmApp.InitStatusLine — the key bar on the last row (MC's labels, F1-F10,
# Alt+X a key-only binding of cmQuit); FV_STATUSLINE = it
fv.fm._initStatus() {
    local -n __fvm_d=${1}_data
    local __fvm_r=${RESULT-} __fvm_w=${__fvm_d[SizeX]:-0} __fvm_h=${__fvm_d[SizeY]:-0}
    if fv.views._newReserved "$1" fmkeys TStatusLine 0 "$(( __fvm_h - 1 ))" "$__fvm_w" "$__fvm_h" \
        '~1~Help' kbF1 cmFmHelp '~2~Menu' kbF2 cmFmUserMenu '~3~View' kbF3 cmFmView '~4~Edit' kbF4 cmFmEdit \
        '~5~Copy' kbF5 cmFmCopy '~6~RenMov' kbF6 cmFmRenMov '~7~Mkdir' kbF7 cmFmMkdir '~8~Delete' kbF8 cmFmDelete \
        '~9~PullDn' kbF9 cmMenu '~10~Quit' kbF10 cmQuit '' kbAltX cmQuit; then
        FV_STATUSLINE=$RESULT
    fi
    RESULT=$__fvm_r
}

# TFmApp.InitDesktop — rows 0 … H-3 (TProgram's leaves out the key bar's
# row; kfm the command line's too); FV_DESKTOP = it
fv.fm._initDesktop() {
    local -n __fvm_d=${1}_data
    local __fvm_r=${RESULT-} __fvm_by=$(( ${__fvm_d[SizeY]:-0} - 2 ))
    if (( __fvm_by < 0 )); then __fvm_by=0; fi
    if fv.views._newReserved "$1" desktop TDesktop 0 0 "${__fvm_d[SizeX]:-0}" "$__fvm_by"; then FV_DESKTOP=$RESULT; fi
    RESULT=$__fvm_r
}

# TFmApp.HandleEvent — Tab: the other panel (the desktop's FocusNext; a
# panel's window would take Tab for its own controls). Ctrl+C: a key
# (FM-D14) that nothing uses yet — taken here, before the panel's WordStar
# map makes it PgDn; counted in NCC. Then TApplication's (the key bar's
# commands, cmQuit, a resize). After the event: the prompt drawn again when
# the desktop's current window is not the one it shows (Tab, a click)
fv.fm._appEvent() {
    if [ "$FV_EV_WHAT" = evKeyDown ]; then
        if [ "$FV_EV_KEY" = kbTab ]; then
            if [[ -n $FV_DESKTOP ]]; then fv.views.focusNext "$FV_DESKTOP" 0 || :; fi
            fv.views.clearEvent "$1"
        elif [ "$FV_EV_KEY" = kbCtrlC ]; then
            __FV_FM_NCC=$(( __FV_FM_NCC + 1 ))
            fv.views.clearEvent "$1"
        fi
    fi
    if ! [ "$FV_EV_WHAT" = evNothing ]; then fv.app._appEvent "$1"; fi
    if [[ -n $FV_DESKTOP && -n ${__FV_VW_LIVE[$FV_DESKTOP]-} && -n $__FV_FM_CMD && -n ${__FV_VW_LIVE[$__FV_FM_CMD]-} ]]; then
        local -n __fvm_k=${FV_DESKTOP}_data
        if ! [ "${__fvm_k[Current]-}" = "$__FV_FM_ACT" ]; then fv.views.drawView "$__FV_FM_CMD" || :; fi
    fi
    return 0
}

# TCmdLine.Draw — the prompt of the active panel (fv.fm._prompt) and blanks
# to the row's end; ACT = the window it belongs to. RESULT and REPLY kept
fv.fm._clDraw() {
    local -n __fvm_v=${1}_data
    local __fvm_w=${__fvm_v[SizeX]:-0} __fvm_r=${RESULT-} __fvm_y=${REPLY-}
    fv.fm._prompt "$__fvm_w"
    fv.views.fill 0 0 "$__fvm_w" 1 ' ' 8 || :
    fv.views.writeStr 0 0 "$REPLY" 8 || :
    RESULT=$__fvm_r REPLY=$__fvm_y
}

# fv.fm._prompt WIDTH — REPLY = `DIR$ ` for the panel of the desktop's
# current window (ACT = that window): $HOME shown as `~`, a prompt wider than
# two thirds of WIDTH cut from the left with `…` (by characters; stage 11
# cuts by cells)
fv.fm._prompt() {
    local __fvm_d='' __fvm_i __fvm_m=$(( $1 * 2 / 3 )) __fvm_h=${HOME-}
    __FV_FM_ACT=''
    if [[ -n $FV_DESKTOP && -n ${__FV_VW_LIVE[$FV_DESKTOP]-} ]]; then
        local -n __fvm_k=${FV_DESKTOP}_data
        __FV_FM_ACT=${__fvm_k[Current]-}
    fi
    for __fvm_i in "${!__FV_FM_W[@]}"; do
        if [ "${__FV_FM_W[__fvm_i]}" = "$__FV_FM_ACT" ]; then
            __fvm_d="${__FV_FM_P[__fvm_i]}_data[Dir]"
            __fvm_d=${!__fvm_d-}
        fi
    done
    if [[ -n $__fvm_h && $__fvm_h != / ]]; then __fvm_h=${__fvm_h%/}; fi
    if [[ -n $__fvm_h && $__fvm_h != / ]] && { [ "$__fvm_d" = "$__fvm_h" ] || [[ $__fvm_d == "$__fvm_h"/* ]]; }; then
        __fvm_d="~${__fvm_d:${#__fvm_h}}"
    fi
    REPLY="$__fvm_d\$ "
    if (( __fvm_m < 2 )); then __fvm_m=2; fi
    if (( ${#REPLY} > __fvm_m )); then REPLY="…${REPLY:${#REPLY}-__fvm_m+1}"; fi
}

# ---- the panels ------------------------------------------------------------------------
# fv.fm._read N DIR — panel N's listing: the five __FMFV_<N>_* arrays (empty
# for a folder that cannot be listed), the names in byte order (the global
# GLOBSORT='' of fv.fm.main, LC_ALL=C here unless readonly); RESULT = the
# count. (stdout to /dev/null: tdirectory answers on stdout too inside $( ),
# the kcl contract's subshell rule)
fv.fm._read() {
    [[ ${LC_ALL[@]@a} == *r* ]] || local LC_ALL=C
    if ! tdirectory.getEntriesInfo "$2" "__FMFV_$1" >/dev/null 2>&1; then
        local -n __fvm_n=__FMFV_${1}_name __fvm_k=__FMFV_${1}_kind __fvm_s=__FMFV_${1}_size \
            __fvm_t=__FMFV_${1}_mtime __fvm_o=__FMFV_${1}_mode
        __fvm_n=() __fvm_k=() __fvm_s=() __fvm_t=() __fvm_o=()
        RESULT=0
    fi
}

# fv.fm._abs DIR — REPLY = DIR as an absolute path, logically (as `cd -L`
# reads it, no fork, symlinks not resolved): relative to $PWD, `.` and empty
# components dropped, `..` taking the component before it, no trailing `/`
# (`/` stays). On the Windows runtimes (OSTYPE cygwin* / msys*) a drive path
# (C:/x, C:\x; a bare C: is the drive's root, C:/) and a UNC path (//host/x,
# \\host\x: the leading `//` kept; `//` alone and `///x` are POSIX paths)
# are absolute as they are, `\` read as `/`
fv.fm._abs() {
    local __fvm_p=$1 __fvm_c __fvm_o='' __fvm_r=''
    local -a __fvm_s=()
    local __fvm_l=ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz __fvm_wr=0
    if [[ $OSTYPE == cygwin* || $OSTYPE == msys* ]]; then __fvm_wr=1; fi
    if (( __fvm_wr )) && [[ $__fvm_p == ["$__fvm_l"]: || $__fvm_p == ["$__fvm_l"]:[/\\]* ]]; then
        __fvm_r=${__fvm_p:0:2} __fvm_p=${__fvm_p:2}
        __fvm_p=${__fvm_p//\\//}
    elif (( __fvm_wr )) && [[ $__fvm_p == [/\\][/\\][!/\\]* ]]; then
        __fvm_r=/ __fvm_p=${__fvm_p//\\//}
    elif ! [[ $__fvm_p == /* ]]; then
        __fvm_p=$PWD/$__fvm_p
    fi
    # (one component per round, cut at its `/`: no word split, no glob)
    __fvm_p+=/
    while [[ -n $__fvm_p ]]; do
        __fvm_c=${__fvm_p%%/*} __fvm_p=${__fvm_p#*/}
        if [[ -z $__fvm_c ]] || [ "$__fvm_c" = . ]; then continue; fi
        if [ "$__fvm_c" = .. ]; then
            if (( ${#__fvm_s[@]} )); then unset -v '__fvm_s[${#__fvm_s[@]}-1]'; fi
            continue
        fi
        __fvm_s+=("$__fvm_c")
    done
    for __fvm_c in ${__fvm_s[@]+"${__fvm_s[@]}"}; do __fvm_o+=/$__fvm_c; done
    REPLY=$__fvm_r${__fvm_o:-/}
}

# fv.fm._panels APP DIR0 DIR1 — the two panels on the desktop: a TWindow
# each (titled DIR, no number, no icons: Flags 0; FV's GrowMode), holding a
# TFilePanel over the window's inside (List = the names, Dir = DIR); the
# left one selected. W[] / P[] = their names
fv.fm._panels() {
    local -n __fvm_dd=${FV_DESKTOP}_data
    local __fvm_w=${__fvm_dd[SizeX]:-0} __fvm_h=${__fvm_dd[SizeY]:-0} __fvm_i __fvm_ax __fvm_bx __fvm_n __fvm_wn __fvm_pn __fvm_iw __fvm_ih
    local -a __fvm_dir=("$2" "$3")
    __FV_FM_W=() __FV_FM_P=()
    for __fvm_i in 0 1; do
        __fvm_ax=$(( __fvm_i * (__fvm_w / 2) )) __fvm_bx=$(( __fvm_w / 2 + __fvm_i * (__fvm_w - __fvm_w / 2) ))
        fv.fm._read "$__fvm_i" "${__fvm_dir[__fvm_i]}"
        __fvm_n=$RESULT
        fv.views._newReserved "$1" "fmw$__fvm_i" TWindow "$__fvm_ax" 0 "$__fvm_bx" "$__fvm_h" "${__fvm_dir[__fvm_i]}" 0 || return
        __fvm_wn=$RESULT
        printf -v "${__fvm_wn}_data[Flags]" '%s' 0
        __fvm_iw=$(( __fvm_bx - __fvm_ax - 1 )) __fvm_ih=$(( __fvm_h - 1 ))
        if (( __fvm_iw < 1 )); then __fvm_iw=1; fi
        if (( __fvm_ih < 1 )); then __fvm_ih=1; fi
        if ! fv.views._newReserved "$1" "fmp$__fvm_i" TFilePanel 1 1 "$__fvm_iw" "$__fvm_ih" 1 '' ''; then
            "$__fvm_wn.delete" || :
            return 1
        fi
        __fvm_pn=$RESULT
        printf -v "${__fvm_pn}_data[GrowMode]" '%s' "$(( FV_GF_GROWHIX | FV_GF_GROWHIY ))"
        printf -v "${__fvm_pn}_data[List]" '%s' "__FMFV_${__fvm_i}_name"
        printf -v "${__fvm_pn}_data[Dir]" '%s' "${__fvm_dir[__fvm_i]}"
        fv.views.listSetRange "$__fvm_pn" "$__fvm_n" || :
        # (a view not in the tree is freed here: app.delete frees the tree only)
        if ! fv.views.insert "$__fvm_wn" "$__fvm_pn"; then
            "$__fvm_pn.delete" || :
            "$__fvm_wn.delete" || :
            return 1
        fi
        if ! fv.views.insert "$FV_DESKTOP" "$__fvm_wn"; then
            "$__fvm_wn.delete" || :
            return 1
        fi
        __FV_FM_W+=("$__fvm_wn") __FV_FM_P+=("$__fvm_pn")
    done
    fv.views.select "${__FV_FM_W[0]}" || :
}

# ---- the face -----------------------------------------------------------------------------
# fv.fm._say MSG — one `kfm: MSG` line on stderr
fv.fm._say() { printf 'kfm: %s\n' "$1" >&2; }

# fv.fm.main [--fv-headless [--fv-keys FILE] [--fv-size WxH] [--fv-out FILE]]
#     [--] [DIR1 [DIR2]] — one kfm session (bin/kfm's face): the global
# GLOBSORT='' (§5.3: a readonly one is left alone), then the session in the
# locale scope of fv.video._gu (fv.serve's way). --fv-headless as fvdlg's: no
# terminal, the size (80x24), the frames to FILE (/dev/null), the keys from
# FILE (/dev/null; their end quits with 255). rc: the header's "Status"
fv.fm.main() {
    local __fvm_s=0
    [[ ${GLOBSORT[@]@a} == *r* ]] || GLOBSORT=
    fv.video._gu fv.fm._main "$@" || __fvm_s=$?
    return "$__fvm_s"
}

# fv.fm._opt OPTION — rc 0 for one of the headless options' names (the
# caller's __fvm_t = its key in __fvm_o)
fv.fm._opt() {
    if [ "$1" = --fv-keys ]; then __fvm_t=keys
    elif [ "$1" = --fv-out ]; then __fvm_t=out
    elif [ "$1" = --fv-size ]; then __fvm_t=size
    else return 1; fi
}

# fv.fm._main — fv.fm.main's body
fv.fm._main() {
    local __fvm_hl=0 __fvm_kfd='' __fvm_ofd='' __fvm_x __fvm_y __fvm_t __fvm_v __fvm_a __fvm_rc=0 __fvm_eof=0
    local -a __fvm_d=()
    local -A __fvm_o=([size]=80x24 [out]=/dev/null [keys]=/dev/null) __fvm_set=()
    local FV_APP_HEADLESS=${FV_APP_HEADLESS-} FV_SCREEN_W=$FV_SCREEN_W FV_SCREEN_H=$FV_SCREEN_H
    local FV_VIDEO_OUT_FD=${FV_VIDEO_OUT_FD-} FV_KEY_FD=${FV_KEY_FD-}
    while (( $# )); do
        __fvm_a=$1
        shift
        if [ "$__fvm_a" = -- ]; then __fvm_d+=("$@"); break; fi
        if [ "$__fvm_a" = --fv-headless ]; then __fvm_hl=1; continue; fi
        if fv.fm._opt "${__fvm_a%%=*}"; then
            if [[ $__fvm_a == *=* ]]; then __fvm_v=${__fvm_a#*=}
            elif (( $# )); then __fvm_v=$1; shift
            else fv.fm._say "$__fvm_a needs a value"; return 255; fi
            __fvm_o[$__fvm_t]=$__fvm_v __fvm_set[$__fvm_t]=1
            continue
        fi
        if [[ $__fvm_a == -?* ]]; then fv.fm._say "unknown option '$__fvm_a' (see kfm --help)"; return 255; fi
        __fvm_d+=("$__fvm_a")
    done
    if (( ${#__fvm_set[@]} && ! __fvm_hl )); then fv.fm._say '--fv-keys, --fv-size and --fv-out are for --fv-headless'; return 255; fi
    __fvm_t=${__fvm_o[size]}
    __fvm_x=${__fvm_t%%x*} __fvm_y=${__fvm_t#*x}
    if [[ $__fvm_t != *x* || -z $__fvm_x || -z $__fvm_y || $__fvm_x$__fvm_y == *[!0123456789]* || ${#__fvm_x} -gt 4 || ${#__fvm_y} -gt 4 ]] \
        || (( 10#$__fvm_x < 1 || 10#$__fvm_x > 1000 || 10#$__fvm_y < 1 || 10#$__fvm_y > 1000 )); then
        fv.fm._say "--fv-size must be WxH, 1..1000 each (got '$__fvm_t')"
        return 255
    fi
    if (( ${#__fvm_d[@]} > 2 )); then fv.fm._say "too many folders (at most two: DIR1 DIR2; got ${#__fvm_d[@]})"; return 255; fi
    if (( ! ${#__fvm_d[@]} )); then __fvm_d=("$PWD"); fi
    if (( ${#__fvm_d[@]} == 1 )); then __fvm_d+=("${__fvm_d[0]}"); fi
    for __fvm_t in 0 1; do
        if [[ -z ${__fvm_d[__fvm_t]} || ! -d ${__fvm_d[__fvm_t]} ]]; then fv.fm._say "not a folder: '${__fvm_d[__fvm_t]}'"; return 255; fi
        fv.fm._abs "${__fvm_d[__fvm_t]}"
        __fvm_d[__fvm_t]=$REPLY
    done
    if [[ -n ${FV_APP-} && -n ${__FV_VW_LIVE[$FV_APP]-} ]]; then
        fv.fm._say "cannot start inside a running fv application ('$FV_APP'): one application at a time"
        return 255
    fi
    if (( __fvm_hl )); then
        if ! { exec {__fvm_kfd}<"${__fvm_o[keys]}"; } 2>/dev/null; then
            fv.fm._say "cannot read the key file '${__fvm_o[keys]}'"
            return 255
        fi
        if ! { exec {__fvm_ofd}>"${__fvm_o[out]}"; } 2>/dev/null; then
            exec {__fvm_kfd}<&-
            fv.fm._say "cannot write the frame file '${__fvm_o[out]}'"
            return 255
        fi
        FV_APP_HEADLESS=1 FV_SCREEN_W=$(( 10#$__fvm_x )) FV_SCREEN_H=$(( 10#$__fvm_y )) FV_VIDEO_OUT_FD=$__fvm_ofd FV_KEY_FD=$__fvm_kfd
    fi
    # (FM-D14: Ctrl+C a key — fv.video's option, read by the initVideo of the
    # application's constructor below; a readonly one is left alone)
    [[ ${FV_VIDEO_CTRLC[@]@a} == *r* ]] || local FV_VIDEO_CTRLC=key
    if [[ -z ${__FV_VW_IMPL[TFmApp.HandleEvent]-} || -z ${__FV_VW_IMPL[TCmdLine.Draw]-} ]]; then fv.fm._register; fi
    __FV_FM_NCC=0 __FV_FM_ACT='' __FV_FM_CMD=''
    if fv.views._newReserved '' fmapp TFmApp; then
        __FV_FM_APP=$RESULT
        local -n __fvm_ad=${__FV_FM_APP}_data
        __fvm_x=${__fvm_ad[SizeX]:-0} __fvm_y=$(( ${__fvm_ad[SizeY]:-0} - 2 ))
        if (( __fvm_y < 0 )); then __fvm_y=0; fi
        if fv.fm._panels "$__FV_FM_APP" "${__fvm_d[0]}" "${__fvm_d[1]}" \
            && fv.views._newReserved "$__FV_FM_APP" fmcmd TCmdLine 0 "$__fvm_y" "$__fvm_x" "$(( __fvm_y + 1 ))"; then
            __FV_FM_CMD=$RESULT
            printf -v "${__FV_FM_CMD}_data[GrowMode]" '%s' "$(( FV_GF_GROWLOY | FV_GF_GROWHIX | FV_GF_GROWHIY ))"
            if ! fv.views.insert "$__FV_FM_APP" "$__FV_FM_CMD"; then "$__FV_FM_CMD.delete" || :; __FV_FM_CMD=''; fi
            fv.views._virt "$__FV_FM_APP" Run || :
            __fvm_eof=${__FV_VW_EOF:-0}
        else
            fv.fm._say 'cannot build the panels'
            __fvm_rc=255
        fi
        "$__FV_FM_APP.delete" || :
        if (( __fvm_eof && ! __fvm_rc )); then __fvm_rc=255; fi
    else
        fv.fm._say "no terminal (${FV_TTY:-/dev/tty})"
        __fvm_rc=255
    fi
    __FV_FM_APP='' __FV_FM_CMD='' __FV_FM_ACT='' __FV_FM_W=() __FV_FM_P=()
    if [[ -n $__fvm_kfd ]]; then exec {__fvm_kfd}<&- {__fvm_ofd}>&-; fi
    return "$__fvm_rc"
}
