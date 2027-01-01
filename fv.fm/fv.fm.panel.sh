#!/usr/bin/env bash
[[ ${__KK_UNITS[@]@a} == A* ]] || source "${BASH_SOURCE%fv.fm.panel.sh}../../kbool.sh" || return
kk.unit fv.fm.panel || return $__kk_unit_rc

# A part of fv.fm, loaded by fv.fm.sh: `kk.uses fv.fm`, never this unit alone
# (that gives its functions without the rest of kfm). In it:
# the panel's model and painter, details on demand, navigation, selection,
# counting, quick search, the command line, F3 / F4

# ---- the panel model (stage 4, PLAN §5) ------------------------------------------------
# The state is described under "state" in fv.fm.sh. N is 0 or 1 (the callers'
# word: not checked). No kklass call and no fork per row (fv rule 2); every
# rebuild is O(entries) once per read, sort or filter, never per key.

# fv.fm._read N DIR [0] — panel N's listing read again (DIR absolute, as
# fv.fm._abs gives it; D[N] = DIR): entriesBegin (the glob), entriesStat in
# slices of SLICE entries by index, the hook POLL between two slices — its
# rc 0 stops the read (INC[N]=1): the entries stat-ed so far are kept, the
# rest dropped (a failing entriesStat, DIR gone or no stat, the same from
# that slice on) — then entriesEnd (vanished entries dropped: no kind `-`
# left). A long listing on a Windows runtime is a quick one instead: the kinds
# from entriesKinds, no entry read (fv.fm._lazy; LZ[N] 1).
# _ld set for the links to folders; `..` appended unless DIR is a
# root (UP[N]); _ord, _dn, _mk, _fsz, _fdt, _fnm, _dsz emptied before the first slice
# (the display is rebuilt by fv.fm._view). Names in byte order: the global
# GLOBSORT='' of fv.fm.main, LC_ALL=C here unless readonly. RESULT = the
# entries (`..` not counted). rc 1, nothing changed (arrays, settings,
# RESULT): DIR not a folder this user may list (`-r` and `-x`, no fork) or
# entriesBegin refused it. With 0: DIR is not listed (no entries, INC[N]=2;
# `..` as above), rc 0. (stdout to /dev/null: tdirectory answers on stdout
# too inside $( ), the kcl contract's subshell rule)
fv.fm._read() {
    local __fvm_lc=${LC_ALL-}   # (fv.fm._rdshow draws in it)
    [[ ${LC_ALL[@]@a} == *r* ]] || local LC_ALL=C
    local __fvm_p=__FMFV_$1 __fvm_f=0 __fvm_n=0 __fvm_i __fvm_x=0 __fvm_z=1 REPLY
    local -n __fvm_nm=${__fvm_p}_name __fvm_kd=${__fvm_p}_kind __fvm_sz=${__fvm_p}_size __fvm_tm=${__fvm_p}_mtime \
        __fvm_md=${__fvm_p}_mode __fvm_fs=${__fvm_p}_fsz __fvm_fd=${__fvm_p}_fdt __fvm_ld=${__fvm_p}_ld \
        __fvm_or=${__fvm_p}_ord __fvm_dn=${__fvm_p}_dn __fvm_mk=${__fvm_p}_mk __fvm_dr=${__fvm_p}_dir __fvm_fn=${__fvm_p}_fnm __fvm_ds=${__fvm_p}_dsz
    if [ "${3-}" = 0 ]; then
        __fvm_nm=() __fvm_kd=() __fvm_sz=() __fvm_tm=() __fvm_md=() __fvm_x=2
    elif ! [[ -d $2 && -r $2 && -x $2 ]] || ! tdirectory.entriesBegin "$2" "$__fvm_p" >/dev/null 2>&1; then
        return 1
    else
        __fvm_n=$RESULT
    fi
    __fvm_or=() __fvm_dn=() __fvm_mk=() __fvm_fs=() __fvm_fd=() __fvm_ld=() __fvm_fn=() __fvm_ds=()
    fv.fm._base "$1"
    if [[ -n ${__FV_FM_D[$1]-} ]] && ! [ "$REPLY" = "$2" ]; then __FV_FM_OLD[$1]=$REPLY
    elif [[ -z ${__FV_FM_PL[$1]-} ]]; then
        # (the same folder again: its marks stay, and their totals need the
        # sizes; so does a sort by size or time. Out of a plugin is never that)
        local -n __fvm_ma=${__fvm_p}_marks
        if [[ "${__fvm_ma[*]}" == *1* ]]; then __fvm_z=0; fi
    fi
    if [ "${__FV_FM_SORT[$1]-}" = size ] || [ "${__FV_FM_SORT[$1]-}" = mtime ]; then __fvm_z=0; fi
    __FV_FM_LZ[$1]=0 __FV_FM_LZK[$1]='' __FV_FM_LZS[$1]=0 __FV_FM_LNG[$1]=0
    __FV_FM_INC[$1]=$__fvm_x __FV_FM_UP[$1]='' __FV_FM_D[$1]=$2 __FV_FM_FOLD[$1]='' __FV_FM_KK[$1]=''
    __FV_FM_PL[$1]='' __FV_FM_PO[$1]='' __FV_FM_PD[$1]='' __FV_FM_PT[$1]='' __FV_FM_BASE[$1]=''
    if (( ! __fvm_x )) && fv.fm._lazy "$1" "$__fvm_n" && { (( __fvm_z )) || fv.fm._quick "$1"; }; then __fvm_f=$__fvm_n
    elif (( ! __fvm_x )); then
        __FV_FM_LZ[$1]=0 __fvm_kd=() __fvm_sz=() __fvm_tm=() __fvm_md=()
        fv.fm._slices "$1" "$__fvm_p" "$__fvm_n" || __FV_FM_INC[$1]=1
        __fvm_f=$REPLY
    fi
    if (( ! __fvm_x )); then
        # (the names not reached, dropped from the end, 16 a command: a slice
        # of the array would expand every name of it, whatever it keeps)
        for (( __fvm_i = __fvm_n - __fvm_f; __fvm_i >= 16; __fvm_i -= 16 )); do
            unset '__fvm_nm[-1]' '__fvm_nm[-1]' '__fvm_nm[-1]' '__fvm_nm[-1]' '__fvm_nm[-1]' '__fvm_nm[-1]' '__fvm_nm[-1]' '__fvm_nm[-1]' \
                  '__fvm_nm[-1]' '__fvm_nm[-1]' '__fvm_nm[-1]' '__fvm_nm[-1]' '__fvm_nm[-1]' '__fvm_nm[-1]' '__fvm_nm[-1]' '__fvm_nm[-1]'
        done
        for (( ; __fvm_i > 0; __fvm_i-- )); do unset '__fvm_nm[-1]'; done
        tdirectory.entriesEnd "$__fvm_p" >/dev/null 2>&1 || :
        __fvm_n=${#__fvm_nm[@]}
        if ! [ "${__FV_FM_LZ[$1]}" = 1 ]; then fv.fm._long "$1"; fi
        if [[ "${__fvm_kd[*]}" == *l* ]]; then   # (most folders hold no link: no walk)
            for (( __fvm_i = 0; __fvm_i < __fvm_n; __fvm_i++ )); do
                if ! [ "${__fvm_kd[__fvm_i]}" = l ]; then continue; fi
                fv.fm._join "$__fvm_dr" "${__fvm_nm[__fvm_i]}"
                if [[ -d $REPLY ]]; then __fvm_ld[__fvm_i]=1; elif ! [[ -e $REPLY ]]; then __fvm_ld[__fvm_i]=2; fi
            done
        fi
    fi
    tpath.isRoot "$2" || {
        __FV_FM_UP[$1]=$__fvm_n
        __fvm_nm+=(..) __fvm_kd+=(d) __fvm_sz+=('') __fvm_tm+=('') __fvm_md+=('')
    }
    RESULT=$__fvm_n
}

# fv.fm._slices N PREFIX COUNT — entriesStat over the first COUNT entries of
# PREFIX in slices (SLICE), between two of them POLL with N, its rc 0 stops,
# and once RDW has passed the count shown (fv.fm._rdshow). REPLY = the entries
# read; rc 1 not all: stopped, or a slice that failed (DIR gone, no stat)
fv.fm._slices() {
    local __fvm_f=0 __fvm_s=${__FV_FM_SLICE-} __fvm_a=0 __fvm_b __fvm_t __fvm_u __fvm_rc=0
    if [[ -z $__fvm_s || $__fvm_s == *[!0-9]* || ${#__fvm_s} -gt 9 ]] || (( 10#$__fvm_s < 1 )); then __fvm_s=64 __fvm_a=1; fi
    __fvm_s=$(( 10#$__fvm_s )) __fvm_b=${EPOCHREALTIME//[!0123456789]/}
    __fvm_t=$__fvm_b
    while (( __fvm_f < $3 )); do
        if ! tdirectory.entriesStat "$2" "$__fvm_f" "$__fvm_s" >/dev/null 2>&1; then __fvm_rc=1; break; fi
        __fvm_f=$(( __fvm_f + __fvm_s ))
        if (( __fvm_f >= $3 )); then break; fi
        __fvm_u=${EPOCHREALTIME//[!0123456789]/}
        if (( __fvm_a )); then
            # (a clock set back, or a slice too quick to measure: eight times as many)
            __fvm_t=$(( __fvm_u - __fvm_t ))
            if (( __fvm_t <= __FV_FM_SLT / 8 )); then __fvm_s=$(( __fvm_s * 8 )); else __fvm_s=$(( __fvm_s * __FV_FM_SLT / __fvm_t )); fi
            __fvm_s=$(( __fvm_s < 16 ? 16 : __fvm_s > 20000 ? 20000 : __fvm_s ))
        fi
        if (( __fvm_u - __fvm_b >= __FV_FM_RDW )); then fv.fm._rdshow "$1" "$__fvm_f" "$3"; fi
        if [[ -n ${__FV_FM_POLL-} ]] && "$__FV_FM_POLL" "$1"; then __fvm_rc=1; break; fi
        __fvm_t=${EPOCHREALTIME//[!0123456789]/}
    done
    __FV_FM_RDT=''
    REPLY=$(( __fvm_f > $3 ? $3 : __fvm_f ))
    return "$__fvm_rc"
}

# fv.fm._rdshow N K TOTAL — `Reading K of TOTAL, Esc stops` on the screen now:
# panel N's entry row; before the panels are made (the start), the screen's
# first row, which the first paint covers. In the session's locale (the
# caller's __fvm_lc: a read runs in C). RESULT kept
fv.fm._rdshow() {
    [[ -n ${FV_APP-} && -n ${__FV_VW_LIVE[$FV_APP]-} ]] || return 0
    [[ ${LC_ALL[@]@a} == *r* ]] || local LC_ALL=$__fvm_lc
    local RESULT='' REPLY='' __fvm_v=${__FV_FM_S[$1]-} __fvm_o=$__FV_FM_SO
    __FV_FM_RDT="Reading $2 of $3, Esc stops" __FV_FM_RDN=$1
    if [[ -n $__fvm_v && -n ${__FV_VW_LIVE[$__fvm_v]-} ]]; then
        __FV_FM_SO=1
        fv.views.drawView "$__fvm_v" || :
        __FV_FM_SO=$__fvm_o
        fv.views._showNow
    elif [[ -z $__fvm_v ]]; then
        fv.video.writeStr 0 0 "$__FV_FM_RDT " "${__FV_VW_APAL:0:1}" || :
        fv.video.updateScreen || :
    fi
}

# ---- details on demand (FM-D23) --------------------------------------------------------
# On the Windows runtimes the first `stat` of a file since the start of the
# system costs 2 to 7 ms (it opens the file, and the virus scanner reads it):
# up to a minute for 10 000 files, where the names and the kinds take 0.1 s. So
# a listing of LAZ entries or more is shown from those (fv.fm._lazy), and the
# size, the time and the mode are read
#   * for the rows of the page and the page after it, when kfm is idle, a few
#     at a time (fv.fm._lzTick from fv.fm._appIdle): a row shows no size and no
#     date until then, an executable file no `*`;
#   * for one entry, before it is marked (the totals) or run (its x bit);
#   * for all of them before a sort by size or time and before a group is
#     marked (fv.fm._need): the sizes and the times at once from the folder
#     itself (fv.fm._quick, LZS[N] 1; the modes are still read as above), else
#     by stat, with the count shown and Esc to give up.
# An entry that stat cannot read stays, without a size and a date; a file whose
# name is too long for the runtime (more than 255 bytes in UTF-8, cut to them in
# the listing) gets them from the folder: fv.fm._long, short listings too.

# fv.fm._long N — the sizes and times of panel N's files with a name of 253 to 255
# bytes (what is left of a longer one) that stat gave none for, all at once, from tdirectory.entriesSizes; once
# a listing (LNG[N] 1). RESULT kept
fv.fm._long() {
    if [ "${__FV_FM_LNG[$1]-}" = 1 ] || ! [[ $OSTYPE == cygwin* || $OSTYPE == msys* ]]; then return 0; fi
    [[ ${LC_ALL[@]@a} == *r* ]] || local LC_ALL=C
    local -n __fvm_nm=__FMFV_${1}_name __fvm_kd=__FMFV_${1}_kind __fvm_sz=__FMFV_${1}_size __fvm_tm=__FMFV_${1}_mtime \
        __fvm_fs=__FMFV_${1}_fsz __fvm_fd=__FMFV_${1}_fdt __fvm_dr=__FMFV_${1}_dir
    local __fvm_e __fvm_k RESULT fmlg_dir=$__fvm_dr
    local -a __fvm_y=() fmlg_name=() fmlg_kind=() fmlg_size=() fmlg_mtime=() fmlg_mode=()
    for __fvm_e in "${!__fvm_nm[@]}"; do
        if (( ${#__fvm_nm[__fvm_e]} < 253 )); then continue; fi
        if [ "${__fvm_kd[__fvm_e]-}" = f ]; then
            # (a quick listing: the ones stat can read are asked by their row; of two
            # that look alike stat reads the short one, whichever row it is)
            __fvm_k=0
            if fv.fm._lgTwin "$1" "$__fvm_e"; then __fvm_k=1; fi
            if (( ! __fvm_k )) && [[ -n ${__fvm_sz[__fvm_e]-} ]]; then continue; fi
            fv.fm._join "$__fvm_dr" "${__fvm_nm[__fvm_e]}"
            if (( __fvm_k )) || ! [[ -e $REPLY ]]; then __fvm_y+=("$__fvm_e") fmlg_name+=("${__fvm_nm[__fvm_e]}") fmlg_kind+=(f) fmlg_size+=('') fmlg_mtime+=(''); fi
        fi
    done
    __FV_FM_LNG[$1]=1
    if (( ! ${#__fvm_y[@]} )); then return 0; fi
    tdirectory.entriesSizes fmlg >/dev/null 2>&1 || return 0
    for __fvm_k in "${!__fvm_y[@]}"; do
        __fvm_e=${__fvm_y[__fvm_k]}
        __fvm_sz[__fvm_e]=${fmlg_size[__fvm_k]} __fvm_tm[__fvm_e]=${fmlg_mtime[__fvm_k]}
        unset '__fvm_fs[__fvm_e]' '__fvm_fd[__fvm_e]'
    done
}

# fv.fm._lazy N COUNT — panel N's listing (after entriesBegin) made a quick
# one: rc 0, LZ[N] 1, every mode `?`. rc 1, nothing changed: too short (LAZ),
# or tdirectory.entriesKinds cannot tell the kinds
fv.fm._lazy() {
    local __fvm_l=${__FV_FM_LAZ-}
    if [[ -z $__fvm_l || $__fvm_l == *[!0123456789]* || ${#__fvm_l} -gt 9 ]]; then
        __fvm_l=0
        if [[ $OSTYPE == cygwin* || $OSTYPE == msys* ]]; then __fvm_l=64; fi
    fi
    if (( ! 10#$__fvm_l || $2 < 10#$__fvm_l )); then return 1; fi
    tdirectory.entriesKinds "__FMFV_$1" >/dev/null 2>&1 || return 1
    local -n __fvm_nm=__FMFV_${1}_name __fvm_md=__FMFV_${1}_mode
    __fvm_md=("${__fvm_nm[@]/*/?}")
    __FV_FM_LZ[$1]=1 __FV_FM_LZK[$1]=''
}

# fv.fm._quick N — the sizes and times of panel N's quick listing: the files'
# from tdirectory.entriesSizes, which opens none, those of the others (folders,
# links: no file is opened for them) and of up to 64 files it did not tell by
# one stat. rc 0, LZS[N] 1. rc 1: not to be had that way here (another system,
# too many files not told). RESULT kept
fv.fm._quick() {
    if [ "${__FV_FM_LZS[$1]-}" = 1 ]; then return 0; fi
    local -n __fvm_nm=__FMFV_${1}_name __fvm_kd=__FMFV_${1}_kind __fvm_sz=__FMFV_${1}_size
    local RESULT __fvm_e __fvm_c=0
    local -a __fvm_y=()
    tdirectory.entriesSizes "__FMFV_$1" >/dev/null 2>&1 || return 1
    for __fvm_e in "${!__fvm_nm[@]}"; do
        if [[ -n ${__fvm_sz[__fvm_e]} ]] || [ "$__fvm_e" = "${__FV_FM_UP[$1]-}" ]; then continue; fi
        __fvm_y+=("$__fvm_e")
        if [ "${__fvm_kd[__fvm_e]}" = f ]; then __fvm_c=$(( __fvm_c + 1 )); fi
    done
    if (( __fvm_c > 64 )); then return 1; fi
    fv.fm._det "$1" ${__fvm_y[@]+"${__fvm_y[@]}"}
    __FV_FM_LZS[$1]=1
}

# fv.fm._det N E... — the details of panel N's entries E (indices into the
# five arrays) read, those that have them left out; one stat for all. The
# kinds stay: the display order was made from them; so do a size and a time
# that are there (fv.fm._quick): an order or the totals may be. RESULT kept
fv.fm._det() {
    if ! [ "${__FV_FM_LZ[$1]-}" = 1 ]; then return 0; fi
    [[ ${LC_ALL[@]@a} == *r* ]] || local LC_ALL=C
    local -n __fvm_nm=__FMFV_${1}_name __fvm_sz=__FMFV_${1}_size __fvm_tm=__FMFV_${1}_mtime __fvm_md=__FMFV_${1}_mode \
        __fvm_fs=__FMFV_${1}_fsz __fvm_fd=__FMFV_${1}_fdt __fvm_dr=__FMFV_${1}_dir
    local __fvm_e __fvm_k __fvm_l=0 RESULT fmlz_dir=$__fvm_dr
    local -a __fvm_x=() fmlz_name=() fmlz_kind=() fmlz_size=() fmlz_mtime=() fmlz_mode=()
    for __fvm_e in "${@:2}"; do
        if [ "${__fvm_md[__fvm_e]-}" = '?' ]; then __fvm_x+=("$__fvm_e") fmlz_name+=("${__fvm_nm[__fvm_e]}"); fi
    done
    if (( ! ${#__fvm_x[@]} )); then return 0; fi
    tdirectory.entriesStat fmlz 0 "${#__fvm_x[@]}" >/dev/null 2>&1 || :
    for __fvm_k in "${!__fvm_x[@]}"; do
        __fvm_e=${__fvm_x[__fvm_k]}
        __fvm_md[__fvm_e]=${fmlz_mode[__fvm_k]-}
        if (( ${#fmlz_name[__fvm_k]} >= 253 )) && fv.fm._lgTwin "$1" "$__fvm_e"; then __fvm_l=1; fi
        if [[ -n ${__fvm_sz[__fvm_e]-} ]]; then continue; fi
        __fvm_sz[__fvm_e]=${fmlz_size[__fvm_k]-} __fvm_tm[__fvm_e]=${fmlz_mtime[__fvm_k]-}
        unset '__fvm_fs[__fvm_e]' '__fvm_fd[__fvm_e]'
        if [[ -z ${__fvm_sz[__fvm_e]} ]] && (( ${#fmlz_name[__fvm_k]} >= 253 )); then __fvm_l=1; fi
    done
    if (( __fvm_l )); then fv.fm._long "$1"; fi
}

# fv.fm._need N — all sizes and times of panel N there: read now if the listing
# is a quick one, by fv.fm._quick, else by stat with all the other details, the
# count shown. rc 1, nothing changed: stopped by Esc, or the
# folder is gone. RESULT and REPLY kept
fv.fm._need() {
    if ! [ "${__FV_FM_LZ[$1]-}" = 1 ] || [ "${__FV_FM_LZS[$1]-}" = 1 ]; then return 0; fi
    if fv.fm._quick "$1"; then
        local -n __fvm_qs=__FMFV_${1}_fsz __fvm_qd=__FMFV_${1}_fdt
        __fvm_qs=() __fvm_qd=()
        return 0
    fi
    local __fvm_lc=${LC_ALL-}
    [[ ${LC_ALL[@]@a} == *r* ]] || local LC_ALL=C
    local -n __fvm_nm=__FMFV_${1}_name __fvm_sz=__FMFV_${1}_size __fvm_tm=__FMFV_${1}_mtime __fvm_md=__FMFV_${1}_mode \
        __fvm_fs=__FMFV_${1}_fsz __fvm_fd=__FMFV_${1}_fdt __fvm_dr=__FMFV_${1}_dir
    local RESULT REPLY __fvm_rc=0 __fvm_v=${__FV_FM_S[$1]-} fmlz_dir=$__fvm_dr
    local -a fmlz_name=() fmlz_kind=() fmlz_size=() fmlz_mtime=() fmlz_mode=()
    fmlz_name=("${__fvm_nm[@]}")
    if [[ -n ${__FV_FM_UP[$1]-} ]]; then unset 'fmlz_name[-1]'; fi
    if fv.fm._slices "$1" fmlz "${#fmlz_name[@]}"; then
        __fvm_sz=("${fmlz_size[@]}") __fvm_tm=("${fmlz_mtime[@]}") __fvm_md=("${fmlz_mode[@]}")
        if [[ -n ${__FV_FM_UP[$1]-} ]]; then __fvm_sz+=('') __fvm_tm+=('') __fvm_md+=(''); fi
        __fvm_fs=() __fvm_fd=() __FV_FM_LZ[$1]=0 __FV_FM_LNG[$1]=0
        fv.fm._long "$1"
    else __fvm_rc=1; fi
    if [[ -n $__fvm_v && -n ${__FV_VW_LIVE[$__fvm_v]-} ]]; then
        [[ ${LC_ALL[@]@a} == *r* ]] || LC_ALL=$__fvm_lc
        fv.views.drawView "$__fvm_v" || :
    fi
    return "$__fvm_rc"
}

# fv.fm._lzTick — an idle tick's share: up to LZB entries of the first page
# (the active panel's, then the other one's, then the page below each) that
# has rows without details; the rows of the page drawn. LZB follows the time
# they take: about 0.1 s, so that a key never waits longer. LZP = 1 when it
# read some
fv.fm._lzTick() {
    local __fvm_an='' __fvm_n __fvm_g __fvm_v __fvm_h __fvm_k __fvm_e __fvm_t __fvm_a __fvm_b
    local -a __fvm_x=()
    __FV_FM_LZP=0
    fv.fm._act
    __fvm_a=${__fvm_an:-0}
    for __fvm_g in 0 1; do for __fvm_n in "$__fvm_a" "$(( ! __fvm_a ))"; do
        __fvm_v=${__FV_FM_P[__fvm_n]-}
        if ! [ "${__FV_FM_LZ[__fvm_n]-}" = 1 ] || [[ -z $__fvm_v || -z ${__FV_VW_LIVE[$__fvm_v]-} ]]; then continue; fi
        local -n __fvm_d=${__fvm_v}_data __fvm_or=__FMFV_${__fvm_n}_ord __fvm_md=__FMFV_${__fvm_n}_mode
        __fvm_h=$(( ${__fvm_d[SizeY]:-1} * ${__fvm_d[NumCols]:-1} )) __fvm_k=${__fvm_d[TopItem]:-0}
        if [[ ${__FV_FM_LZK[__fvm_n]} == "$__fvm_k/$__fvm_h" ]]; then continue; fi
        __fvm_b=$(( __fvm_k + __fvm_h * (__fvm_g + 1) ))
        for (( __fvm_k += __fvm_h * __fvm_g; __fvm_k < __fvm_b && ${#__fvm_x[@]} < __FV_FM_LZB; __fvm_k++ )); do
            __fvm_e=${__fvm_or[__fvm_k]-}
            if [[ -n $__fvm_e ]] && [ "${__fvm_md[__fvm_e]-}" = '?' ]; then __fvm_x+=("$__fvm_e"); fi
        done
        if (( ! ${#__fvm_x[@]} )); then
            if (( __fvm_g )); then __FV_FM_LZK[__fvm_n]=${__fvm_d[TopItem]:-0}/$__fvm_h; fi
            continue
        fi
        __fvm_t=${EPOCHREALTIME//[!0123456789]/}
        fv.fm._det "$__fvm_n" "${__fvm_x[@]}"
        __fvm_t=$(( ${EPOCHREALTIME//[!0123456789]/} - __fvm_t ))
        if (( __fvm_t > 0 )); then __FV_FM_LZB=$(( ${#__fvm_x[@]} * 100000 / __fvm_t )); fi
        __FV_FM_LZB=$(( __FV_FM_LZB < 8 ? 8 : __FV_FM_LZB > 200 ? 200 : __FV_FM_LZB )) __FV_FM_LZP=1
        if (( ! __fvm_g )); then
            fv.views.drawView "$__fvm_v" || :
            fv.fm._qsBar "$__fvm_n"
        fi
        return 0
    done; done
}

# fv.fm._isUp N I — rc 0 when entry I of panel N (an index into the five
# arrays, as _ord holds) is the `..` row: what every command that must
# refuse `..` (stages 13-20: copy, move, delete, mark) asks
fv.fm._isUp() {
    [[ -n ${__FV_FM_UP[$1]-} ]] && [ "$2" = "${__FV_FM_UP[$1]}" ]
}

# fv.fm._pollEsc N — POLL's default: rc 0 (stop) when the next key of the
# running fv application is Esc or Ctrl+C (a key: FM-D14)
# (fv.keyboard.pollKeyEvent: a `read -t 0` probe, no fork; the key is
# taken). Any other key stays queued for the application — and hides an
# Esc typed after it until the read ends. No application: rc 1. RESULT kept
fv.fm._pollEsc() {
    [[ -n ${FV_APP-} && -n ${__FV_VW_LIVE[$FV_APP]-} ]] || return 1
    local __fvm_r=${RESULT-} __fvm_rc=1
    if fv.keyboard.pollKeyEvent 2>/dev/null && { [ "$FV_KEY" = kbEsc ] || [ "$FV_KEY" = kbCtrlC ]; }; then
        fv.keyboard.getKeyEvent 0 2>/dev/null || :
        __fvm_rc=0
    fi
    RESULT=$__fvm_r
    return "$__fvm_rc"
}

# fv.fm._view N [NAME] — panel N's display rebuilt from its listing and
# settings (§5.3): the entries (dot names left out unless HID[N]) in
# SORT[N]'s order — name, unsorted: the read's (the glob's bytes: GLOBSORT
# is pinned, so the two are one order here); ext: fv.fm._ext; size, mtime:
# fv.fm._byKey — ties in name order; read backwards for REV[N]; then for
# DF[N] the directories (kind d, or a link to one: _ld) before the rest, a
# stable partition; `..` first, always. _ord, _dn and the mirror _mk
# rebuilt; _marks keeps the marked names shown, nothing else. The focus
# follows its name (NAME, else the focused row's before): FOC[N] = that
# name's row, else the old row clamped; TOP[N] keeps its distance above the
# focus. RESULT = the rows.
# Whole arrays where the listing is shown as it was read (each copy of an
# array counts: a folder of 100 000 entries, and no key is looked at here), a
# loop only for what is there: dot names to leave out, a folder to put first,
# a mark, the focused name. Else the rows below `..` are __fvm_c (entry
# indices) and __fvm_d (their names, so that no name is looked up at a random
# index, which walks bash's array): fv.fm._byKey fills both, reversed and
# folders first already; __fvm_d empty: __fvm_c is in the mode's plain order.
# In the C locale (unless readonly) and with IFS '': names are joined and
# searched as bytes
fv.fm._view() {
    [[ ${LC_ALL[@]@a} == *r* ]] || local LC_ALL=C
    local __fvm_p=__FMFV_$1 __fvm_i __fvm_k __fvm_up=${__FV_FM_UP[$1]-} __fvm_s=${__FV_FM_SORT[$1]-} IFS=''
    local -n __fvm_nm=${__fvm_p}_name __fvm_kd=${__fvm_p}_kind __fvm_or=${__fvm_p}_ord __fvm_dn=${__fvm_p}_dn \
        __fvm_mk=${__fvm_p}_mk __fvm_ma=${__fvm_p}_marks __fvm_ld=${__fvm_p}_ld
    local -a __fvm_c=() __fvm_d=() __fvm_e=() __fvm_r=() __fvm_q=()
    local -A __fvm_m2=()
    local __fvm_n=${__fvm_up:-${#__fvm_nm[@]}} __fvm_f=${__FV_FM_FOC[$1]-} __fvm_t=${__FV_FM_TOP[$1]-} __fvm_fn __fvm_nf=-1 __fvm_rv=0 __fvm_df=0 __fvm_hd=0 __fvm_so=0
    if [[ -z $__fvm_f || $__fvm_f == *[!0-9]* || ${#__fvm_f} -gt 9 ]]; then __fvm_f=0; fi
    if [[ -z $__fvm_t || $__fvm_t == *[!0-9]* || ${#__fvm_t} -gt 9 ]]; then __fvm_t=$__fvm_f; fi
    __fvm_f=$(( 10#$__fvm_f )) __fvm_t=$(( 10#$__fvm_t ))
    __fvm_fn=${2-${__fvm_dn[__fvm_f]-}}
    if [ "${__FV_FM_REV[$1]-}" = 1 ]; then __fvm_rv=1; fi
    if [ "$__fvm_s" = ext ] || [ "$__fvm_s" = size ] || [ "$__fvm_s" = mtime ]; then __fvm_so=1; fi
    # (so 1: another order than the read's; rv 1: read backwards; df 1: folders
    # first, and there is one below `..`; hd 1: a dot name to leave out)
    if ! [ "${__FV_FM_DF[$1]-}" = 0 ]; then
        __fvm_k="${__fvm_kd[*]}"
        if [[ -n $__fvm_up ]]; then __fvm_k=${__fvm_k%d}; fi
        if [[ $__fvm_k == *d* || "${__fvm_ld[*]}" == *1* ]]; then __fvm_df=1; fi
    fi
    if [ "${__FV_FM_HID[$1]-}" = 0 ]; then
        IFS=/
        __fvm_k="/${__fvm_nm[*]}"
        IFS=''
        if [[ -n $__fvm_up ]]; then __fvm_k=${__fvm_k%/*}; fi
        if [[ $__fvm_k == */.* ]]; then __fvm_hd=1; fi
    fi
    __fvm_or=() __fvm_dn=() __fvm_mk=()
    if (( ! (__fvm_so || __fvm_rv || __fvm_df || __fvm_hd) )); then
        if [[ -n $__fvm_up ]]; then   # (`..`, the listing's last entry, is the first row)
            __fvm_or=("$__fvm_up" "${!__fvm_nm[@]}") __fvm_dn=("${__fvm_nm[__fvm_up]}" "${__fvm_nm[@]}")
            unset '__fvm_or[-1]' '__fvm_dn[-1]'
        else __fvm_or=("${!__fvm_nm[@]}") __fvm_dn=("${__fvm_nm[@]}"); fi
    else
        __fvm_c=("${!__fvm_nm[@]}")
        if [[ -n $__fvm_up ]]; then unset '__fvm_c[-1]'; fi
        if (( __fvm_hd )); then
            for __fvm_i in "${__fvm_c[@]}"; do
                if [[ ${__fvm_nm[__fvm_i]} != .* ]]; then __fvm_r+=("$__fvm_i"); fi
            done
            __fvm_c=("${__fvm_r[@]}") __fvm_r=()
        fi
        if [ "$__fvm_s" = ext ]; then fv.fm._ext
        elif (( __fvm_so )); then fv.fm._byKey "${__fvm_p}_$__fvm_s"; fi
        if (( ! ${#__fvm_d[@]} && __fvm_rv )); then
            __fvm_k=${#__fvm_c[@]}
            for __fvm_i in "${__fvm_c[@]}"; do __fvm_r[--__fvm_k]=$__fvm_i; done
            __fvm_c=("${__fvm_r[@]}") __fvm_r=()
        fi
        if (( ! ${#__fvm_d[@]} && __fvm_df )); then
            for __fvm_i in "${__fvm_c[@]}"; do
                if [ "${__fvm_kd[__fvm_i]-}" = d ] || [ "${__fvm_ld[__fvm_i]-}" = 1 ]; then __fvm_e+=("$__fvm_i") __fvm_d+=("${__fvm_nm[__fvm_i]}")
                else __fvm_r+=("$__fvm_i") __fvm_q+=("${__fvm_nm[__fvm_i]}"); fi
            done
            __fvm_c=("${__fvm_e[@]}" "${__fvm_r[@]}") __fvm_d+=("${__fvm_q[@]}")
        elif (( ! ${#__fvm_d[@]} )); then
            for __fvm_i in "${__fvm_c[@]}"; do __fvm_d+=("${__fvm_nm[__fvm_i]}"); done
        fi
        if [[ -n $__fvm_up ]]; then __fvm_or=("$__fvm_up" "${__fvm_c[@]}") __fvm_dn=("${__fvm_nm[__fvm_up]}" "${__fvm_d[@]}")
        else __fvm_or=("${__fvm_c[@]}") __fvm_dn=("${__fvm_d[@]}"); fi
    fi
    __FV_FM_MCN[$1]=0 __FV_FM_MSZ[$1]=0
    if [[ "${__fvm_ma[*]}" == *1* ]]; then   # (a marked name; an unmarked one may be kept: '')
        for __fvm_k in "${!__fvm_dn[@]}"; do
            if [ "${__fvm_ma["${__fvm_dn[__fvm_k]}"]-}" = 1 ] && ! [ "${__fvm_or[__fvm_k]}" = "$__fvm_up" ]; then
                __fvm_mk[__fvm_k]=1 __fvm_m2["${__fvm_dn[__fvm_k]}"]=1
                fv.fm._mdelta "$1" "${__fvm_or[__fvm_k]}" 1
            fi
        done
    fi
    __fvm_ma=()
    for __fvm_i in "${!__fvm_m2[@]}"; do __fvm_ma["$__fvm_i"]=1; done
    # the focused name's row, looked for only when the name is there (no name holds a `/`)
    IFS=/
    if [[ -n $__fvm_fn && "/${__fvm_dn[*]}/" == *"/$__fvm_fn/"* ]]; then
        for __fvm_k in "${!__fvm_dn[@]}"; do
            if [ "${__fvm_dn[__fvm_k]}" = "$__fvm_fn" ]; then __fvm_nf=$__fvm_k; break; fi
        done
    fi
    if (( __fvm_nf < 0 )); then __fvm_nf=$__fvm_f; fi
    if (( __fvm_nf >= ${#__fvm_or[@]} )); then __fvm_nf=$(( ${#__fvm_or[@]} - 1 )); fi
    if (( __fvm_nf < 0 )); then __fvm_nf=0; fi
    __fvm_t=$(( __fvm_nf - (__fvm_f > __fvm_t ? __fvm_f - __fvm_t : 0) ))
    __FV_FM_FOC[$1]=$__fvm_nf __FV_FM_TOP[$1]=$(( __fvm_t < 0 ? 0 : __fvm_t ))
    RESULT=${#__fvm_or[@]}
}

# fv.fm._byKey ARRAY — the caller's (fv.fm._view's) __fvm_c, entry indices in
# name order, sorted by ARRAY[i] (_size or _mtime), ties in name order; with
# __fvm_rv the whole order backwards, with __fvm_df the folders before the
# rest; __fvm_d = the names in that order. Up to SZT entries, every key a
# plain integer (no leading zero) of so few digits that |KEY * M + i| < 10^18,
# M the power of ten above the entry count: the sparse index sort (§5.3),
# s[2^60 + KEY * M + i] = i, read back in key order (reversed: 2^60 - …;
# folders first: every other entry 2^61 higher). One simple command an entry,
# so the keys are checked FIRST, as one string: a bad subscript would unwind
# the caller (critic M2). Anything else: fv.fm._sortz
fv.fm._byKey() {
    local -n __fvm_kv=$1
    local -a __fvm_s=() __fvm_w=()
    local __fvm_i __fvm_v __fvm_j __fvm_m=10 __fvm_z=${__FV_FM_SZT-} __fvm_g=1 __fvm_o=1 IFS=/
    if (( ! ${#__fvm_c[@]} )); then return 0; fi
    if [[ -z $__fvm_z || $__fvm_z == *[!0-9]* || ${#__fvm_z} -gt 9 ]]; then __fvm_z=4000; fi
    if (( ${#__fvm_c[@]} == __fvm_n )); then __fvm_s=("${__fvm_kv[@]:0:__fvm_n}")
    else for __fvm_i in "${__fvm_c[@]}"; do __fvm_s+=("${__fvm_kv[__fvm_i]-}"); done; fi
    __fvm_v=/${__fvm_s[*]}/
    if [[ $__fvm_v == *-* ]]; then __fvm_s=("${__fvm_s[@]#-}") __fvm_v=/${__fvm_s[*]}/; fi   # (times before 1970)
    # g 1: every key an integer; fv.fm._sortz takes a record's flag from it
    if (( ${#__fvm_s[@]} != ${#__fvm_c[@]} )) || [[ $__fvm_v == *[!0-9/]* || $__fvm_v == *//* ]]; then __fvm_g=0; fi
    while (( __fvm_m <= ${#__fvm_nm[@]} )); do __fvm_m=$(( __fvm_m * 10 )); done
    printf -v __fvm_j '%*s' "$(( 20 - ${#__fvm_m} ))" ''
    __fvm_j=${__fvm_j// /[0-9]}   # (a key of 20 - LENGTH(M) digits is too long)
    if (( ! __fvm_g || ${#__fvm_c[@]} > 10#$__fvm_z )) || [[ $__fvm_v == */0[0-9]* || $__fvm_v == *$__fvm_j* ]]; then fv.fm._sortz; return 0; fi
    __fvm_s=()
    if (( __fvm_rv )); then __fvm_o=-1; fi
    if (( __fvm_df )); then
        for __fvm_i in "${__fvm_c[@]}"; do
            __fvm_v=$(( (1 << 60) + __fvm_o * (__fvm_kv[__fvm_i] * __fvm_m + __fvm_i) ))
            if ! [ "${__fvm_kd[__fvm_i]-}" = d ] && ! [ "${__fvm_ld[__fvm_i]-}" = 1 ]; then __fvm_v=$(( __fvm_v + (1 << 61) )); fi
            __fvm_s[__fvm_v]=$__fvm_i __fvm_w[__fvm_v]=${__fvm_nm[__fvm_i]}
        done
    else
        for __fvm_i in "${__fvm_c[@]}"; do
            __fvm_v=$(( (1 << 60) + __fvm_o * (__fvm_kv[__fvm_i] * __fvm_m + __fvm_i) )) __fvm_s[__fvm_v]=$__fvm_i __fvm_w[__fvm_v]=${__fvm_nm[__fvm_i]}
        done
    fi
    __fvm_c=("${__fvm_s[@]}") __fvm_d=("${__fvm_w[@]}")
}

# fv.fm._sortz — fv.fm._byKey's work with one construct: `env LC_ALL=C SORT`
# of the lines i<TAB>D<TAB>F<TAB>KEY<TAB>NAME (D 0 for a folder that goes
# first, else 1; F 0 for an integer key of any length — sort -n reads it as
# digits, no overflow — 1 for any other key, after the numbers) by D, F, KEY,
# i, all numeric, all but D backwards for a reversed order: ties keep name
# order, as the sparse sort's. D and F are left out when they would be one
# value for all (no folder to put first, integer keys only). The name goes
# along, so that none is looked up afterwards — not when a name holds a
# control character (a newline ends a line, a TAB a field, a CR may be lost in
# `$( )` on the Windows runtimes): then by index. Its cost: three forks (the
# substitution, the pipe's two sides) and env's exec of SORT; `$( )`, not
# mapfile from a pipe, which reads byte by byte. SORT is tpath.findTool's
# `sort`, the first on PATH outside a folder named System32 or SysWOW64
# (Windows' sort.exe has none of these options; a PATH walk per call, no fork;
# only absolute entries of PATH are searched). No SORT,
# a sort that fails or answers short: __fvm_c as it was, __fvm_d empty (name
# order; the caller reverses it and puts the folders first). A SORT that ends
# its lines with CR LF (a Windows build in text mode): no name that goes along
# holds a CR, so the one at a line's end is SORT's, and goes. A SORT whose -n
# compares floating-point numbers (busybox's) may put sizes above 2^53, which
# it cannot tell apart, in the wrong order. The model's one fork construct
# (001's static scan knows this function)
fv.fm._sortz() {
    local -
    set -f   # (the answer is split unquoted)
    local __fvm_i __fvm_v __fvm_u __fvm_k __fvm_l='' __fvm_tb=$'\t' __fvm_x='' __fvm_h=1 __fvm_rk='' RESULT IFS=/
    local -a __fvm_s=() __fvm_o=() __fvm_a=()
    tpath.findTool sort >/dev/null || return 0
    __fvm_x=$RESULT
    if [[ "${__fvm_nm[*]}" == *[[:cntrl:]]* ]]; then __fvm_h=0; fi
    if (( __fvm_rv )); then __fvm_rk=r; fi
    if (( __fvm_g && __fvm_h && ! __fvm_df )); then
        __fvm_a=(-k"2,2n$__fvm_rk" -k"1,1n$__fvm_rk")
        for __fvm_i in "${__fvm_c[@]}"; do __fvm_s+=("$__fvm_i$__fvm_tb${__fvm_kv[__fvm_i]}$__fvm_tb${__fvm_nm[__fvm_i]}"); done
    else
        for __fvm_i in "${__fvm_c[@]}"; do
            __fvm_v=${__fvm_kv[__fvm_i]-} __fvm_u=0 __fvm_k=1
            if (( ! __fvm_g )); then
                __fvm_l=${__fvm_v#-}
                if [[ -z $__fvm_l || $__fvm_l == *[!0-9]* ]]; then __fvm_v=0 __fvm_u=1; fi
            fi
            if (( __fvm_df )) && { [ "${__fvm_kd[__fvm_i]-}" = d ] || [ "${__fvm_ld[__fvm_i]-}" = 1 ]; }; then __fvm_k=0; fi
            __fvm_l=''
            if (( __fvm_h )); then __fvm_l=${__fvm_nm[__fvm_i]}; fi
            __fvm_s+=("$__fvm_i$__fvm_tb$__fvm_k$__fvm_tb$__fvm_u$__fvm_tb$__fvm_v$__fvm_tb$__fvm_l")
        done
        __fvm_a=("-k2,2n" -k"3,3n$__fvm_rk" -k"4,4n$__fvm_rk" -k"1,1n$__fvm_rk")
    fi
    IFS=$'\n'
    __fvm_v=$(printf '%s\n' "${__fvm_s[@]}" | env LC_ALL=C "$__fvm_x" -t "$__fvm_tb" "${__fvm_a[@]}" 2>/dev/null) || :
    __fvm_o=($__fvm_v)
    __fvm_l=$'\r'   # (a variable: Git-bash drops a $'\r' written inside `a=( )`)
    if [[ $__fvm_v == *"$__fvm_l"* ]]; then __fvm_o=("${__fvm_o[@]%"$__fvm_l"}"); fi
    if (( ${#__fvm_o[@]} != ${#__fvm_c[@]} )); then return 0; fi
    __fvm_c=("${__fvm_o[@]%%"$__fvm_tb"*}")
    if (( __fvm_h )); then __fvm_d=("${__fvm_o[@]##*"$__fvm_tb"}")
    else for __fvm_i in "${__fvm_c[@]}"; do __fvm_d+=("${__fvm_nm[__fvm_i]}"); done; fi
}

# fv.fm._ext — the caller's __fvm_c by extension (§5.3): the part after the
# last `.` that is not the name's first character ('' for none: first);
# one bucket per extension in name order, the extensions in bytes
# (fv.fm._ssort), the buckets concatenated. O(1) per entry: a bucket is its
# size (b[.EXT]) and its members g[K/EXT] (K its K-th entry; hashed, no
# string grown per entry)
fv.fm._ext() {
    local __fvm_i __fvm_e __fvm_x __fvm_o
    local -a __fvm_l=() __fvm_r=()
    local -A __fvm_b=() __fvm_g=()
    for __fvm_i in ${__fvm_c[@]+"${__fvm_c[@]}"}; do
        __fvm_x=${__fvm_nm[__fvm_i]:1} __fvm_e=''
        if [[ $__fvm_x == *.* ]]; then __fvm_e=${__fvm_x##*.}; fi
        __fvm_o=${__fvm_b[".$__fvm_e"]-}
        if [[ -z $__fvm_o ]]; then __fvm_o=0 __fvm_l+=("$__fvm_e"); fi
        __fvm_g["$__fvm_o/$__fvm_e"]=$__fvm_i __fvm_b[".$__fvm_e"]=$(( __fvm_o + 1 ))
    done
    fv.fm._ssort __fvm_l
    for __fvm_e in ${__fvm_l[@]+"${__fvm_l[@]}"}; do
        __fvm_x=${__fvm_b[".$__fvm_e"]}
        for (( __fvm_o = 0; __fvm_o < __fvm_x; __fvm_o++ )); do __fvm_r+=("${__fvm_g["$__fvm_o/$__fvm_e"]}"); done
    done
    __fvm_c=(${__fvm_r[@]+"${__fvm_r[@]}"})
}

# fv.fm._ssort ARRAY — ARRAY's strings in byte order: a bottom-up merge
# sort on the test builtin's `\<` (strcmp in every locale outside posix
# mode, which is turned off here: kcl README §1.6), no fork
fv.fm._ssort() {
    local -
    set +o posix
    local -n __fvm_a=$1
    local -a __fvm_t=()
    local __fvm_n=${#__fvm_a[@]} __fvm_w=1 __fvm_lo __fvm_md __fvm_hi __fvm_i __fvm_j
    while (( __fvm_w < __fvm_n )); do
        __fvm_t=()
        for (( __fvm_lo = 0; __fvm_lo < __fvm_n; __fvm_lo += 2 * __fvm_w )); do
            __fvm_i=$__fvm_lo __fvm_md=$(( __fvm_lo + __fvm_w )) __fvm_hi=$(( __fvm_lo + 2 * __fvm_w ))
            if (( __fvm_md > __fvm_n )); then __fvm_md=$__fvm_n; fi
            if (( __fvm_hi > __fvm_n )); then __fvm_hi=$__fvm_n; fi
            __fvm_j=$__fvm_md
            while (( __fvm_i < __fvm_md || __fvm_j < __fvm_hi )); do
                if (( __fvm_j >= __fvm_hi )) || { (( __fvm_i < __fvm_md )) && ! [ "${__fvm_a[__fvm_j]}" \< "${__fvm_a[__fvm_i]}" ]; }; then
                    __fvm_t+=("${__fvm_a[__fvm_i]}") __fvm_i=$(( __fvm_i + 1 ))
                else
                    __fvm_t+=("${__fvm_a[__fvm_j]}") __fvm_j=$(( __fvm_j + 1 ))
                fi
            done
        done
        __fvm_a=("${__fvm_t[@]}") __fvm_w=$(( __fvm_w * 2 ))
    done
}

# fv.fm._find N NAME — RESULT = NAME's row in panel N (display index; exact
# bytes: `[ = ]`, which nocasematch cannot widen), rc 1 and -1 when it is
# not shown. O(rows)
fv.fm._find() {
    local -n __fvm_dn=__FMFV_${1}_dn
    local __fvm_k
    for (( __fvm_k = 0; __fvm_k < ${#__fvm_dn[@]}; __fvm_k++ )); do
        if [ "${__fvm_dn[__fvm_k]}" = "$2" ]; then RESULT=$__fvm_k; return 0; fi
    done
    RESULT=-1
    return 1
}

# fv.fm._markAt N K [1|0|t] — row K of panel N marked (1, the default),
# unmarked (0) or toggled (t), in the truth (_marks, by name) and in the
# mirror (_mk[K]); O(1) (in a quick listing one stat, once an entry). rc 1,
# nothing changed: `..`, K not a row
fv.fm._markAt() {
    local __fvm_p=__FMFV_$1 __fvm_s=${3:-1} __fvm_k=$2
    local -n __fvm_or=${__fvm_p}_ord __fvm_dn=${__fvm_p}_dn __fvm_mk=${__fvm_p}_mk __fvm_ma=${__fvm_p}_marks
    if [[ -z $__fvm_k || $__fvm_k == *[!0-9]* || ${#__fvm_k} -gt 9 ]] || (( 10#$__fvm_k >= ${#__fvm_or[@]} )); then return 1; fi
    __fvm_k=$(( 10#$__fvm_k ))
    if fv.fm._isUp "$1" "${__fvm_or[__fvm_k]}"; then return 1; fi
    if ! [ "${__FV_FM_LZS[$1]-}" = 1 ]; then fv.fm._det "$1" "${__fvm_or[__fvm_k]}"; fi
    if [ "$__fvm_s" = t ]; then
        if [ "${__fvm_mk[__fvm_k]-}" = 1 ]; then __fvm_s=0; else __fvm_s=1; fi
    fi
    if [ "$__fvm_s" = 1 ]; then
        if ! [ "${__fvm_mk[__fvm_k]-}" = 1 ]; then fv.fm._mdelta "$1" "${__fvm_or[__fvm_k]}" 1; fi
        __fvm_mk[__fvm_k]=1 __fvm_ma["${__fvm_dn[__fvm_k]}"]=1
        # (rows that look alike, FM-N31: the name stands for all of them, so it is kept only when all
        # are marked: else a listing read again would mark one that was not)
        if (( ${#__fvm_dn[__fvm_k]} > 62 )) && fv.fm._lgTwin "$1" "${__fvm_or[__fvm_k]}"; then
            for __fvm_s in "${!__fvm_dn[@]}"; do
                if [ "${__fvm_dn[__fvm_s]}" = "${__fvm_dn[__fvm_k]}" ] && ! [ "${__fvm_mk[__fvm_s]-}" = 1 ]; then __fvm_ma["${__fvm_dn[__fvm_k]}"]=''; break; fi
            done
        fi
    else
        if [ "${__fvm_mk[__fvm_k]-}" = 1 ]; then fv.fm._mdelta "$1" "${__fvm_or[__fvm_k]}" -1; fi
        unset '__fvm_mk[__fvm_k]'
        __fvm_ma["${__fvm_dn[__fvm_k]}"]=''
    fi
}

# fv.fm._mdelta N I SIGN — panel N's running totals (MCN, MSZ) after entry I
# (an index into the five arrays) was marked (SIGN 1) or unmarked (-1): the
# count by one; the bytes by its size, a folder's by its counted one (_dsz),
# but not for a size that is not plain digits (a size of 16 digits or more counts as
# 10^15, so a sum of any number of entries stays far below 2^63). No
# nameref: it is called from loops that hold their own
fv.fm._mdelta() {
    local __fvm_mr="__FMFV_${1}_kind[$2]" __fvm_ms="__FMFV_${1}_ld[$2]" __fvm_mz="__FMFV_${1}_size[$2]"
    __FV_FM_MCN[$1]=$(( ${__FV_FM_MCN[$1]:-0} + $3 ))
    if [ "${!__fvm_mr-}" = d ] || [ "${!__fvm_ms-}" = 1 ]; then __fvm_mz="__FMFV_${1}_dsz[$2]"; fi
    __fvm_mz=${!__fvm_mz-} __fvm_mz=${__fvm_mz%+}
    if [[ -z $__fvm_mz || $__fvm_mz == *[!0123456789]* ]]; then return 0; fi
    if (( ${#__fvm_mz} > 15 )); then __fvm_mz=1000000000000000; fi
    __FV_FM_MSZ[$1]=$(( ${__FV_FM_MSZ[$1]:-0} + $3 * 10#$__fvm_mz ))
}

# fv.fm._mark N STATE NAME... — by name: each NAME's row marked (1),
# unmarked (0) or toggled (t) through fv.fm._markAt; rc 1 when a NAME is
# not shown or is `..` (the others are done). O(rows) per NAME
fv.fm._mark() {
    local __fvm_n=$1 __fvm_s=$2 __fvm_rc=0 __fvm_x
    shift 2
    for __fvm_x; do
        if ! fv.fm._find "$__fvm_n" "$__fvm_x" || ! fv.fm._markAt "$__fvm_n" "$RESULT" "$__fvm_s"; then __fvm_rc=1; fi
    done
    return "$__fvm_rc"
}

# fv.fm._markAll N 1|0 — every row of panel N but `..` marked (1; nothing
# when the read of their sizes is stopped), or no mark left (0)
fv.fm._markAll() {
    local -n __fvm_or=__FMFV_${1}_ord __fvm_dn=__FMFV_${1}_dn __fvm_mk=__FMFV_${1}_mk __fvm_ma=__FMFV_${1}_marks
    local __fvm_k
    if [ "$2" = 1 ]; then fv.fm._need "$1" || return 0; fi
    __fvm_mk=() __fvm_ma=()
    __FV_FM_MCN[$1]=0 __FV_FM_MSZ[$1]=0
    if ! [ "$2" = 1 ]; then return 0; fi
    for (( __fvm_k = 0; __fvm_k < ${#__fvm_or[@]}; __fvm_k++ )); do
        if [ "${__fvm_or[__fvm_k]}" = "${__FV_FM_UP[$1]-}" ]; then continue; fi
        __fvm_mk[__fvm_k]=1 __fvm_ma["${__fvm_dn[__fvm_k]}"]=1
        fv.fm._mdelta "$1" "${__fvm_or[__fvm_k]}" 1
    done
}

# fv.fm._focus N NAME — the focus on NAME's row (FOC[N]; the view follows:
# fv.fm._push); rc 1, nothing changed, when NAME is not shown
fv.fm._focus() {
    fv.fm._find "$1" "$2" || return 1
    __FV_FM_FOC[$1]=$RESULT
    fv.fm._push "$1"
}

# fv.fm._load N DIR [0 [NAME]] — panel N on DIR, fresh (a plugin's panel: the
# plugin's object is closed afterwards, fv.fm._plClose): fv.fm._read (0: DIR
# not listed, `..` only), then no marks, the focus on row 0 (on NAME's row
# when NAME is given and shown, the page centred on it: fv.fm._center),
# fv.fm._view, fv.fm._push. RESULT = the entries. rc 1, the panel as it was:
# DIR cannot be listed (fv.fm._read's rc 1)
fv.fm._load() {
    local -n __fvm_ma=__FMFV_${1}_marks
    local __fvm_c __fvm_po=${__FV_FM_PO[$1]-}   # (asked now: a good read empties it)
    fv.fm._read "$1" "$2" "${3-}" || return 1
    __fvm_c=$RESULT __fvm_ma=() __FV_FM_FOC[$1]=0 __FV_FM_TOP[$1]=0
    fv.fm._view "$1" "${4-}"
    if [[ -n ${4-} ]]; then fv.fm._center "$1"; fi
    fv.fm._push "$1"
    # (out of a plugin: its object is closed once the folder is shown)
    if [[ -n $__fvm_po ]]; then fv.fm._plClose "$__fvm_po"; fi
    RESULT=$__fvm_c
}

# fv.fm._center N — TOP[N] so that the focused row (FOC[N]) shows in the
# middle of the page, the page full when the list allows (brief mode: its
# column first); nothing without a live view. fv.fm._push then keeps it
fv.fm._center() {
    local __fvm_v=${__FV_FM_P[$1]-} __fvm_f=${__FV_FM_FOC[$1]:-0} __fvm_h __fvm_t
    if [[ -z $__fvm_v || -z ${__FV_VW_LIVE[$__fvm_v]-} ]]; then return 0; fi
    local -n __fvm_d=${__fvm_v}_data
    __fvm_h=${__fvm_d[SizeY]:-1}
    if (( __fvm_h < 1 )); then __fvm_h=1; fi
    if [ "${__FV_FM_MODE[$1]-}" = brief ]; then __fvm_t=$(( __fvm_f - __fvm_f % __fvm_h ))
    else __fvm_t=$(( __fvm_f - __fvm_h / 2 )); fi   # (fv.fm._push clamps the page to the list's end)
    __FV_FM_TOP[$1]=$(( __fvm_t < 0 ? 0 : __fvm_t ))
}

# fv.fm._refresh N — panel N's folder read again (§6.9): the focus stays on
# its name (gone: the same row, clamped), the top row keeps its distance
# above it, the marks stay on the names still shown, the settings as they
# are. RESULT = the entries. rc 1, the panel as it was: the folder cannot be
# listed now
fv.fm._refresh() {
    local -n __fvm_dn=__FMFV_${1}_dn
    local __fvm_c __fvm_f
    fv.fm._pull "$1"
    __fvm_f=${__FV_FM_FOC[$1]-}
    if [[ -z $__fvm_f || $__fvm_f == *[!0-9]* || ${#__fvm_f} -gt 9 ]]; then __fvm_f=0; fi
    __fvm_f=${__fvm_dn[10#$__fvm_f]-}
    fv.fm._read "$1" "${__FV_FM_D[$1]}" || return 1
    __fvm_c=$RESULT
    fv.fm._view "$1" "$__fvm_f"
    fv.fm._push "$1"
    RESULT=$__fvm_c
}

# fv.fm._set N KEY VALUE — one setting of panel N: sort (name ext size
# mtime unsorted), rev / df / hid (0 1), mode (full brief); then the display
# rebuilt, the focus kept by name. Nothing changed: rc 2 for another KEY or
# VALUE, rc 0 when the read a sort by size or time needs is stopped
fv.fm._set() {
    local __fvm_k __fvm_v __fvm_ok=0
    if [ "$2" = sort ]; then
        __fvm_k=SORT
        for __fvm_v in name ext size mtime unsorted; do if [ "$3" = "$__fvm_v" ]; then __fvm_ok=1; fi; done
    elif [ "$2" = mode ]; then
        __fvm_k=MODE
        if [ "$3" = full ] || [ "$3" = brief ]; then __fvm_ok=1; fi
    else
        if [ "$2" = rev ]; then __fvm_k=REV; elif [ "$2" = df ]; then __fvm_k=DF; elif [ "$2" = hid ]; then __fvm_k=HID; fi
        if [[ -n ${__fvm_k-} ]] && { [ "$3" = 0 ] || [ "$3" = 1 ]; }; then __fvm_ok=1; fi
    fi
    if (( ! __fvm_ok )); then return 2; fi
    if [ "$3" = size ] || [ "$3" = mtime ]; then fv.fm._need "$1" || return 0; fi
    fv.fm._pull "$1"
    __fvm_v="__FV_FM_${__fvm_k}[$1]" __fvm_v=${!__fvm_v-}
    printf -v "__FV_FM_${__fvm_k}[$1]" '%s' "$3"
    fv.fm._view "$1"
    fv.fm._push "$1"
    if ! [ "$__fvm_v" = "$3" ]; then fv.fm._cfgSave || :; fi
}

# fv.fm._pull N / fv.fm._push N — FOC[N] / TOP[N] from / to panel N's view
# (P[N], when it is live). _push also names the model's lists (List _dn,
# Marks _mk), sets NumCols by MODE[N] (full 1, brief 2), moves the top row
# so that the focused row shows (TListViewer.FocusItem's rule), sets the
# range (fv.views.listSetRange: clamped, drawn) and draws the column titles
# and the mini status (fv.fm._bars). The panel's Dir follows D[N], the
# window's title too, PT[N] in a plugin's panel (one of the two changed: the
# frame and the command line's prompt drawn again). RESULT kept
fv.fm._pull() {
    local __fvm_v=${__FV_FM_P[$1]-}
    if [[ -z $__fvm_v || -z ${__FV_VW_LIVE[$__fvm_v]-} ]]; then return 0; fi
    local -n __fvm_d=${__fvm_v}_data
    __FV_FM_FOC[$1]=${__fvm_d[Focused]:-0} __FV_FM_TOP[$1]=${__fvm_d[TopItem]:-0}
}
fv.fm._push() {
    local __fvm_v=${__FV_FM_P[$1]-} __fvm_r=${RESULT-} __fvm_c=1 __fvm_h __fvm_f=$(( ${__FV_FM_FOC[$1]:-0} )) __fvm_t=$(( ${__FV_FM_TOP[$1]:-0} ))
    if [[ -z $__fvm_v || -z ${__FV_VW_LIVE[$__fvm_v]-} ]]; then return 0; fi
    local -n __fvm_d=${__fvm_v}_data __fvm_or=__FMFV_${1}_ord
    if [ "${__FV_FM_MODE[$1]-}" = brief ]; then __fvm_c=2; fi
    __fvm_h=${__fvm_d[SizeY]:-1}
    if (( __fvm_h < 1 )); then __fvm_h=1; fi
    if (( __fvm_f < __fvm_t )); then __fvm_t=$(( __fvm_c == 1 ? __fvm_f : __fvm_f - __fvm_f % __fvm_h ))
    elif (( __fvm_f >= __fvm_t + __fvm_h * __fvm_c )); then
        __fvm_t=$(( __fvm_c == 1 ? __fvm_f - __fvm_h + 1 : __fvm_f - __fvm_f % __fvm_h - __fvm_h * (__fvm_c - 1) ))
    fi
    if (( __fvm_t > ${#__fvm_or[@]} - __fvm_h * __fvm_c )); then   # a list that fits has no top row scrolled off
        if (( __fvm_c == 1 )); then __fvm_t=$(( ${#__fvm_or[@]} - __fvm_h )); elif (( ${#__fvm_or[@]} <= __fvm_h * __fvm_c )); then __fvm_t=0; fi
    fi
    __fvm_d[List]=__FMFV_${1}_dn __fvm_d[Marks]=__FMFV_${1}_mk __fvm_d[NumCols]=$__fvm_c
    __fvm_d[Focused]=$__fvm_f __fvm_d[TopItem]=$(( __fvm_t < 0 ? 0 : __fvm_t ))
    fv.views.listSetRange "$__fvm_v" "${#__fvm_or[@]}" || :
    fv.fm._bars "$1"
    __fvm_h=${__FV_FM_W[$1]-}
    if [[ -n $__fvm_h && -n ${__FV_VW_LIVE[$__fvm_h]-} ]]; then
        local -n __fvm_w=${__fvm_h}_data
        local __fvm_s=${__FV_FM_D[$1]-}
        if [[ -n ${__FV_FM_PL[$1]-} ]]; then __fvm_s=${__FV_FM_PT[$1]-}; fi
        if ! [ "${__fvm_w[Title]-}" = "$__fvm_s" ] || ! [ "${__fvm_d[Dir]-}" = "${__FV_FM_D[$1]-}" ]; then
            __fvm_w[Title]=$__fvm_s __fvm_d[Dir]=${__FV_FM_D[$1]-}
            if [[ -n ${__fvm_w[Frame]-} && -n ${__FV_VW_LIVE[${__fvm_w[Frame]}]-} ]]; then fv.views.drawView "${__fvm_w[Frame]}" || :; fi
            fv.fm._clShow
        fi
    fi
    RESULT=$__fvm_r
}

# ---- the panel painter (stage 6, PLAN §4.3, §5.4, X3-X5, X8) ---------------------------
# The layout (fv.fm._panels): a panel's window holds the column titles (a
# TFmBar, its first inside row), the item rows (the TFilePanel: its SizeY is
# the page, TopItem / Focused / Range are TListViewer's, the cursor its own)
# and the mini status (a TFmBar: a divider line, then the focused entry).
# Columns (fv.fm._geo): full (X3, MC's "full") `T NAME│   SIZE│MODIFY TIME`,
# size 7 cells, date 16, the name the rest; under 9 name cells the date
# column goes, then the size column. Brief: names in 2 columns (NumCols 2,
# TListViewer's column geometry). T, MC's type mark: `/` folder (and `..`),
# `~` link to a folder, `!` link to nothing, `@` other link, `*` executable
# file (an x bit), `|` other (tdirectory's kind o: FIFO, socket, device),
# blank file. Size: `UP--DIR` for `..`, `<DIR>` for a folder (until Space
# has counted it) or a link to one, bytes up to 9 999 999, then K M G T P with one decimal (X5); date
# `YYYY-MM-DD HH:MM` by printf %(…)T (X4: local time, TZ's). Both cached per
# entry (_fsz / _fdt, filled for the rows drawn). Names: printable ASCII cut
# by characters, any other name by cells (fv.fm._cut, fv.fm._cl: the format
# characters fv.fm._fmt lists, fv.video's control characters and invalid
# sequences, a combining or zero-width start each `?`; a wide character the
# cut halves a blank), cached per entry and width (_fnm). Colours: the panel
# palette (fv.fm._pPal; app entries 16-23 set by fv.fm._colors, MC's blue
# look, X8): 1 file (and a link), 2 folder, 3 executable, 4 link, 5 marked
# (and the titles), 6 the focused row of the active panel, 7 the same
# marked, 8 a link to nothing; the other panel shows no focus bar (MC);
# dividers in 1, inside the focused row its colour

# fv.fm._geo N W — the caller's __fvm_nc (columns), __fvm_cw (a column's
# cells + its divider), __fvm_sw / __fvm_dw (size / date cells, 0 = none)
# for panel N's mode and the width W
fv.fm._geo() {
    __fvm_nc=1 __fvm_cw=$(( $2 + 1 )) __fvm_sw=7 __fvm_dw=16
    if [ "${__FV_FM_MODE[$1]-}" = brief ]; then __fvm_nc=2 __fvm_cw=$(( $2 / 2 + 1 )) __fvm_sw=0 __fvm_dw=0
    elif (( $2 - 25 < 9 )); then
        __fvm_dw=0
        if (( $2 - 8 < 9 )); then __fvm_sw=0; fi
    fi
}

# fv.fm._paint V Y1 Y2 — TFilePanel's Painter (fv.views' contract: the
# item rows Y1 <= y < Y2 of V, view-local): per row each column's type mark
# and name (fv.fm._ent), size and date (fv.fm._fill), the dividers, and one
# attribute run per piece; then ONE writeLines (refused — a row whose cells
# and attributes disagree —: row by row, a refused one as `?` and blanks).
# The rows come from fv.fm._paintf (full mode, a page in passes) or
# fv.fm._paintr (brief mode, or one or two rows: a loop costs less there),
# both the same rows. REPLY kept
fv.fm._paint() {
    local -n __fvm_v=${1}_data
    local __fvm_n=${__fvm_v[Num]:-0} __fvm_rp=${REPLY-}
    local -n __fvm_or=__FMFV_${__fvm_n}_ord __fvm_mk=__FMFV_${__fvm_n}_mk __fvm_nm=__FMFV_${__fvm_n}_name __fvm_kd=__FMFV_${__fvm_n}_kind \
        __fvm_md=__FMFV_${__fvm_n}_mode __fvm_ld=__FMFV_${__fvm_n}_ld __fvm_fs=__FMFV_${__fvm_n}_fsz __fvm_fd=__FMFV_${__fvm_n}_fdt
    local __fvm_w=${__fvm_v[SizeX]:-0} __fvm_h=${__fvm_v[SizeY]:-0} __fvm_t=${__fvm_v[TopItem]:-0} __fvm_f=${__fvm_v[Focused]:-0}
    local __fvm_r=${__fvm_v[Range]:-0} __fvm_up=${__FV_FM_UP[$__fvm_n]-} __fvm_d=${FV_DRAW_PAL:0:1} __fvm_act=0 __fvm_nc __fvm_cw __fvm_sw __fvm_dw
    local __fvm_y __fvm_j __fvm_x __fvm_k __fvm_i __fvm_e __fvm_c __fvm_s __fvm_q __fvm_z __fvm_rt __fvm_ra __fvm_dv __fvm_a __fvm_o=0
    local -a __fmr_t=() __fmr_a=()
    if (( (${__fvm_v[State]:-0} & (FV_SF_SELECTED | FV_SF_ACTIVE)) == (FV_SF_SELECTED | FV_SF_ACTIVE) )); then __fvm_act=1; fi
    __fvm_d=${__fvm_d:-$__FV_VW_ERRSYM}
    if [[ -z ${__FV_FM_AT[$__fvm_d]+x} ]]; then __FV_FM_AT[$__fvm_d]=${__FV_FM_PAD// /"$__fvm_d"}; fi
    fv.fm._geo "$__fvm_n" "$__fvm_w"
    if (( __fvm_nc == 1 && $3 - $2 > 2 && __fvm_w > 0 && __fvm_t >= 0 )) && fv.fm._paintf "$2" "$3"; then __fvm_o=$2
    else fv.fm._paintr "$2" "$3"; fi
    if ! fv.views.writeLines 0 "$__fvm_o" __fmr_t __fmr_a; then
        for (( __fvm_y = $2; __fvm_y < $3; __fvm_y++ )); do
            fv.views.writeLine 0 "$__fvm_y" 1 "${__fmr_t[__fvm_y-__fvm_o]}" "${__fmr_a[__fvm_y-__fvm_o]}" \
                || fv.views.writeLine 0 "$__fvm_y" 1 "?${__FV_FM_PAD:0:__fvm_w-1}" "${__FV_FM_AT[$__fvm_d]:0:__fvm_w}" || :
        done
    fi
    REPLY=$__fvm_rp
}

# fv.fm._paintf Y1 Y2 — fv.fm._paint's rows (its locals) in full mode, TopItem
# >= 0, a width of at least one cell, in passes: the names cut
# (fv.fm._cutn), the sizes and dates (fv.fm._fills), then one printf for all
# rows and one attribute string per colour. Into __fmr_t / __fmr_a from
# index 0 (row Y1). rc 1 with both empty: not one line a row (a newline in a
# name, which fv.fm._cut leaves for writeLine's `?` in ASCII mode)
fv.fm._paintf() {
    local - IFS=$'\n' __fvm_l __fvm_m
    local -a __fmr_e=() __fmr_s=() __fmr_v=()
    set -f
    __fvm_k=$(( __fvm_w - (__fvm_sw ? __fvm_sw + 1 : 0) - (__fvm_dw ? __fvm_dw + 1 : 0) )) __fvm_l=$(( __fvm_k - 1 ))
    __fvm_i=$(( $1 + __fvm_t )) __fvm_m=$(( $2 + __fvm_t < __fvm_r ? $2 + __fvm_t : __fvm_r )) __fvm_q=''
    if (( __fvm_i < __fvm_m )); then __fmr_e=("${__fvm_or[@]:__fvm_i:__fvm_m-__fvm_i}"); fi
    for __fvm_e in "${__fmr_e[@]}"; do
        if [[ ${__fvm_nm[__fvm_e]-} == $__FV_VS_PNA ]]; then __fvm_q=1; fi
        if (( __fvm_sw )) && [[ -z ${__fvm_fs[__fvm_e]+x} ]]; then __fmr_v+=("$__fvm_e"); fi
    done
    if [[ -n $__fvm_q ]]; then fv.fm._cutn "${__fmr_e[@]}" || :; fi
    if (( ${#__fmr_v[@]} )); then fv.fm._fills "${__fmr_v[@]}"; fi
    __fmr_v=()
    for (( __fvm_y = 0; __fvm_y < $2 - $1; __fvm_y++, __fvm_i++ )); do
        __fvm_e=${__fmr_e[__fvm_y]-} __fvm_c=1 __fvm_q='' __fvm_z=''
        if [[ -z $__fvm_e ]]; then __fvm_s=${__FV_FM_PAD:0:__fvm_k}
        else
            __fvm_x=${__fvm_nm[__fvm_e]-}
            # (a file without an x bit, its name printable ASCII: fv.fm._ent's answer here)
            if [ "${__fvm_kd[__fvm_e]-}" = f ] && [[ $__fvm_x != $__FV_VS_PNA && ${__fvm_md[__fvm_e]-} != *[1357]* && $__fvm_e != "$__fvm_up" ]]; then
                __fvm_x=" ${__fvm_x:0:__fvm_l}" __fvm_s=$__fvm_x${__FV_FM_PAD:0:__fvm_k-${#__fvm_x}}
            else fv.fm._ent; fi
            if (( __fvm_sw )); then __fvm_q=${__fvm_fs[__fvm_e]} __fvm_z=${__fvm_fd[__fvm_e]-}; fi
            if (( __fvm_i == __fvm_f && __fvm_act )); then
                if [[ -n ${__fvm_mk[__fvm_i]-} ]]; then __fvm_c=7; else __fvm_c=6; fi
            elif [[ -n ${__fvm_mk[__fvm_i]-} ]]; then __fvm_c=5; fi
        fi
        if [[ -z ${__fmr_s[__fvm_c]-} ]]; then
            __fvm_a=${FV_DRAW_PAL:__fvm_c-1:1} __fvm_a=${__fvm_a:-$__FV_VW_ERRSYM} __fvm_dv=$__fvm_d
            if [[ -z ${__FV_FM_AT[$__fvm_a]+x} ]]; then __FV_FM_AT[$__fvm_a]=${__FV_FM_PAD// /"$__fvm_a"}; fi
            if (( __fvm_c == 6 || __fvm_c == 7 )); then __fvm_dv=$__fvm_a; fi
            __fvm_ra=${__FV_FM_AT[$__fvm_a]:0:__fvm_k}
            if (( __fvm_sw )); then __fvm_ra+=$__fvm_dv${__FV_FM_AT[$__fvm_a]:0:__fvm_sw}; fi
            if (( __fvm_dw )); then __fvm_ra+=$__fvm_dv${__FV_FM_AT[$__fvm_a]:0:__fvm_dw}; fi
            __fmr_s[__fvm_c]=$__fvm_ra
        fi
        __fmr_a[__fvm_y]=${__fmr_s[__fvm_c]}
        if (( __fvm_dw )); then __fmr_v+=("$__fvm_s" "$__fvm_q" "$__fvm_z")
        elif (( __fvm_sw )); then __fmr_v+=("$__fvm_s" "$__fvm_q")
        else __fmr_t[__fvm_y]=$__fvm_s; fi
    done
    if (( __fvm_dw )); then printf -v __fvm_x '%s│%7s│%-16s\n' "${__fmr_v[@]}"; __fmr_t=($__fvm_x)
    elif (( __fvm_sw )); then printf -v __fvm_x '%s│%7s\n' "${__fmr_v[@]}"; __fmr_t=($__fvm_x); fi
    if (( ${#__fmr_t[@]} != $2 - $1 )); then __fmr_t=() __fmr_a=(); return 1; fi
}

# fv.fm._cutn ENTRY... — fv.fm._paint's entries (its locals; the name column
# __fvm_l cells, the caller's) whose names are not printable ASCII and not
# yet cut to __fvm_l cells: cut into _fnm in one pass when fv.video._cellsof
# takes them all (no odd character, fv.fm._fmt's among them), else one at a
# time (rc 1: refused alone), until three on end are refused (a folder of
# emoji names); what is not cut here is left to fv.fm._ent's fv.fm._cut
fv.fm._cutn() {
    if (( FV_VIDEO_ASCII )); then return 0; fi
    local -n __fvm_cn=__FMFV_${__fvm_n}_fnm
    local __fvm_e __fvm_x __fvm_i
    local -a __fmr_i=() __fmr_c=() __fmr_n=()
    for __fvm_e; do
        __fvm_x=${__fvm_nm[__fvm_e]-}
        if [[ $__fvm_x == $__FV_VS_PNA && ${__fvm_cn[__fvm_e]-} != "$__fvm_l/"* ]]; then __fmr_i+=("$__fvm_e") __fmr_n+=("$__fvm_x"); fi
    done
    if (( ! ${#__fmr_i[@]} )); then return 0; fi
    if ! fv.video._cellsof __fmr_n __fmr_c; then
        if (( ${#__fmr_i[@]} == 1 )); then return 1; fi
        __fvm_x=0
        for __fvm_e in "${__fmr_i[@]}"; do
            if fv.fm._cutn "$__fvm_e"; then __fvm_x=0; else __fvm_x=$(( __fvm_x + 1 )); fi
            if (( __fvm_x == 3 )); then break; fi
        done
        return 0
    fi
    for __fvm_i in "${!__fmr_i[@]}"; do
        __fvm_x=${__fmr_c[__fvm_i]}
        # (\x01 is a wide one's second cell: a character the cut halves goes, the pad's blank stands there)
        if [[ ${__fvm_x:__fvm_l:1} == $'\x01' ]]; then __fvm_x=${__fvm_x:0:__fvm_l-1}; else __fvm_x=${__fvm_x:0:__fvm_l}; fi
        __fvm_x+=${__FV_FM_PAD:0:__fvm_l-${#__fvm_x}}
        __fvm_cn[__fmr_i[__fvm_i]]=$__fvm_l/0/${__fvm_x//$'\x01'/}
    done
}

# fv.fm._fills ENTRY... — fv.fm._fill for fv.fm._paint's entries (its
# locals): the plain ones (a file, a size of at most 7 digits, an mtime of 1
# to 11 digits after 1970) in one pass, one printf for their dates
fv.fm._fills() {
    local -n __fvm_zs=__FMFV_${__fvm_n}_size __fvm_zt=__FMFV_${__fvm_n}_mtime
    local - __fvm_e __fvm_x __fvm_b IFS=$'\n'
    local -a __fmr_i=() __fmr_c=()
    set -f
    for __fvm_e; do
        __fvm_x=${__fvm_zs[__fvm_e]-} __fvm_b=${__fvm_zt[__fvm_e]-}
        if [ "${__fvm_kd[__fvm_e]-}" = f ] && [[ $__fvm_e != "$__fvm_up" && ${__fvm_ld[__fvm_e]-} != 1 \
            && $__fvm_x == [0123456789]* && $__fvm_x != *[!0123456789]* && ${#__fvm_x} -le 7 && $__fvm_x != 0?* \
            && $__fvm_b == [123456789]* && $__fvm_b != *[!0123456789]* && ${#__fvm_b} -le 11 ]]; then
            __fvm_fs[__fvm_e]=$__fvm_x __fmr_i+=("$__fvm_e") __fmr_c+=("$__fvm_b")
        else fv.fm._fill "$__fvm_n" "$__fvm_e"; fi
    done
    if (( ! ${#__fmr_i[@]} )); then return 0; fi
    printf -v __fvm_x '%(%Y-%m-%d %H:%M)T\n' "${__fmr_c[@]}"
    __fmr_c=($__fvm_x) __fvm_x=0
    for __fvm_e in "${__fmr_i[@]}"; do __fvm_fd[__fvm_e]=${__fmr_c[__fvm_x]:0:16} __fvm_x=$(( __fvm_x + 1 )); done
}

# fv.fm._paintr Y1 Y2 — fv.fm._paint's rows (its locals), one after the
# other, any mode; into __fmr_t / __fmr_a at their row numbers. Brief mode
# with a page to draw: the names of each column cut in one pass first
# (fv.fm._cutn)
fv.fm._paintr() {
    if (( __fvm_nc > 1 && $2 - $1 > 2 )); then
        local __fvm_l
        for (( __fvm_j = 0; __fvm_j < __fvm_nc; __fvm_j++ )); do
            # (the column's name cells, as the loop below counts them)
            __fvm_i=$(( __fvm_j * __fvm_h + $1 + __fvm_t )) __fvm_x=$(( __fvm_j * __fvm_cw ))
            __fvm_l=$(( __fvm_x + __fvm_cw - 1 > __fvm_w ? __fvm_w - __fvm_x - 1 : __fvm_cw - 2 ))
            if (( __fvm_i >= 0 && __fvm_i < __fvm_r && __fvm_l > 0 )); then fv.fm._cutn "${__fvm_or[@]:__fvm_i:$2-$1}" || :; fi
        done
    fi
    for (( __fvm_y = $1; __fvm_y < $2; __fvm_y++ )); do
        __fvm_rt='' __fvm_ra=''
        for (( __fvm_j = 0; __fvm_j < __fvm_nc; __fvm_j++ )); do
            __fvm_x=$(( __fvm_j * __fvm_cw ))
            if (( __fvm_x >= __fvm_w )); then break; fi
            __fvm_k=$(( __fvm_cw - 1 ))
            if (( __fvm_x + __fvm_k > __fvm_w )); then __fvm_k=$(( __fvm_w - __fvm_x )); fi
            __fvm_k=$(( __fvm_k - (__fvm_sw ? __fvm_sw + 1 : 0) - (__fvm_dw ? __fvm_dw + 1 : 0) ))
            __fvm_i=$(( __fvm_j * __fvm_h + __fvm_y + __fvm_t )) __fvm_c=1 __fvm_dv=$__fvm_d __fvm_q='' __fvm_z=''
            if (( __fvm_i >= 0 && __fvm_i < __fvm_r )) && [[ -n ${__fvm_or[__fvm_i]-} ]]; then
                __fvm_e=${__fvm_or[__fvm_i]}
                fv.fm._ent
                if (( __fvm_sw )); then
                    if [[ -z ${__fvm_fs[__fvm_e]+x} ]]; then fv.fm._fill "$__fvm_n" "$__fvm_e"; fi
                    __fvm_q=${__fvm_fs[__fvm_e]} __fvm_z=${__fvm_fd[__fvm_e]-}
                fi
                if (( __fvm_i == __fvm_f && __fvm_act )); then
                    if [[ -n ${__fvm_mk[__fvm_i]-} ]]; then __fvm_c=7; else __fvm_c=6; fi
                elif [[ -n ${__fvm_mk[__fvm_i]-} ]]; then __fvm_c=5; fi
            else
                __fvm_s=${__FV_FM_PAD:0:__fvm_k}
            fi
            __fvm_a=${FV_DRAW_PAL:__fvm_c-1:1}
            __fvm_a=${__fvm_a:-$__FV_VW_ERRSYM}
            if [[ -z ${__FV_FM_AT[$__fvm_a]+x} ]]; then __FV_FM_AT[$__fvm_a]=${__FV_FM_PAD// /"$__fvm_a"}; fi
            if (( __fvm_c == 6 || __fvm_c == 7 )); then __fvm_dv=$__fvm_a; fi
            __fvm_rt+=$__fvm_s __fvm_ra+=${__FV_FM_AT[$__fvm_a]:0:__fvm_k}
            if (( __fvm_sw )); then __fvm_rt+="│${__FV_FM_PAD:0:__fvm_sw-${#__fvm_q}}$__fvm_q" __fvm_ra+=$__fvm_dv${__FV_FM_AT[$__fvm_a]:0:__fvm_sw}; fi
            if (( __fvm_dw )); then __fvm_rt+="│$__fvm_z${__FV_FM_PAD:0:__fvm_dw-${#__fvm_z}}" __fvm_ra+=$__fvm_dv${__FV_FM_AT[$__fvm_a]:0:__fvm_dw}; fi
            if (( __fvm_x + __fvm_cw - 1 < __fvm_w )); then __fvm_rt+='│' __fvm_ra+=$__fvm_d; fi
        done
        __fmr_t[__fvm_y]=$__fvm_rt __fmr_a[__fvm_y]=$__fvm_ra
    done
}

# fv.fm._ent — fv.fm._paint's entry __fvm_e in __fvm_k cells (its locals):
# __fvm_s = the type mark + the name cut and padded, __fvm_c = its kind's
# colour (2 folder, 3 executable, 4 link, 8 link to nothing, else 1)
fv.fm._ent() {
    local __fvm_m=${__fvm_kd[__fvm_e]-} __fvm_o=' ' __fvm_l=$(( __fvm_k - 1 )) __fvm_x=${__fvm_nm[__fvm_e]-} __fvm_b=${__fvm_md[__fvm_e]-}
    if [ "$__fvm_e" = "$__fvm_up" ] || [ "$__fvm_m" = d ]; then __fvm_o=/ __fvm_c=2
    elif [ "$__fvm_m" = l ]; then
        __fvm_o=@ __fvm_c=4
        if [ "${__fvm_ld[__fvm_e]-}" = 1 ]; then __fvm_o='~'; elif [ "${__fvm_ld[__fvm_e]-}" = 2 ]; then __fvm_o='!' __fvm_c=8; fi
    elif [ "$__fvm_m" = o ]; then __fvm_o='|'
    elif [ "$__fvm_m" = f ] && [[ -n $__fvm_b && $__fvm_b != *[!01234567]* && ${#__fvm_b} -le 6 ]] && (( 8#$__fvm_b & 8#111 )); then __fvm_o='*' __fvm_c=3
    fi
    if (( __fvm_l < 0 )); then __fvm_s=''; return 0; fi
    if [[ $__fvm_x != $__FV_VS_PNA ]]; then
        __fvm_x=${__fvm_x:0:__fvm_l}
        __fvm_s=$__fvm_o$__fvm_x${__FV_FM_PAD:0:__fvm_l-${#__fvm_x}}
        return 0
    fi
    local -n __fvm_cn=__FMFV_${__fvm_n}_fnm
    if [[ ${__fvm_cn[__fvm_e]-} != "$__fvm_l/"* ]]; then fv.fm._cut "$__fvm_x" "$__fvm_l"; __fvm_cn[__fvm_e]=$__fvm_l/$REPLY; fi
    __fvm_s=$__fvm_o${__fvm_cn[__fvm_e]#*/*/}
}

# fv.fm._fmt NAME — REPLY = NAME with each format character `?`: U+200B-200F
# (zero-width, marks), U+2028-202E (separators, embeddings, overrides),
# U+2066-2069 (isolates), U+FEFF, U+F000-F0FF (Cygwin's stand-ins for bytes
# a name cannot hold): a terminal draws none of them as a cell. Bytes, in C
# (a readonly LC_ALL that is not C: as it reads them, maybe none mapped)
fv.fm._fmt() {
    [[ ${LC_ALL[@]@a} == *r* ]] || local LC_ALL=C
    local __fmc_x=$1
    if [[ $__fmc_x == *[$'\xe2\xef']* ]]; then
        __fmc_x=${__fmc_x//$'\xe2\x80'[$'\x8b'-$'\x8f'$'\xa8'-$'\xae']/?}
        __fmc_x=${__fmc_x//$'\xe2\x81'[$'\xa6'-$'\xa9']/?}
        __fmc_x=${__fmc_x//$'\xef'[$'\x80'-$'\x83'][$'\x80'-$'\xbf']/?}
        __fmc_x=${__fmc_x//$'\xef\xbb\xbf'/?}
    fi
    REPLY=$__fmc_x
}

# fv.fm._cl NAME — the caller's __fmc_l / __fmc_c (locals): NAME's clusters
# and their cells, safe to draw: fv.fm._fmt's characters, fv.video's control
# characters and invalid sequences, and a first cluster that a blank before
# it would take in (a combining or zero-width start) each `?`; the caller's
# __fmc_o 1 when any of these was there, else 0. rc 1: clusters refused NAME
fv.fm._cl() {
    local __fmc_s IFS=''
    local -a __fmc_y=() __fmc_z=()
    fv.fm._fmt "$1"
    __fmc_s=$REPLY __fmc_l=() __fmc_c=() __fmc_o=0
    if ! [ "$__fmc_s" = "$1" ]; then __fmc_o=1; fi
    fv.video.clusters "$__fmc_s" __fmc_l __fmc_c || return 1
    if ! [ "${__fmc_l[*]}" = "$__fmc_s" ]; then __fmc_o=1; fi
    if (( ${#__fmc_l[@]} )) && [[ ${__fmc_l[0]} == $__FV_VS_PNA ]] && fv.video.clusters " ${__fmc_l[0]}" __fmc_y __fmc_z \
        && (( ${#__fmc_y[@]} == 1 )); then
        __fmc_l[0]='?' __fmc_c[0]=1 __fmc_o=1
    fi
    return 0
}

# fv.fm._cut NAME W — REPLY = O/ + NAME in exactly W cells (W >= 0; O 1 when
# fv.fm._odd): fv.fm._cl's clusters while they fit, then blanks (a wide one
# the cut would halve leaves a blank). The locals are __fmc_*: clusters
# refuses array names starting with __fv
fv.fm._cut() {
    local __fmc_k=0 __fmc_n=0 __fmc_t='' __fmc_o=0 __fmc_w=$(( $2 < 0 ? 0 : $2 ))
    local -a __fmc_l=() __fmc_c=()
    if fv.fm._cl "$1"; then
        for (( ; __fmc_k < ${#__fmc_l[@]}; __fmc_k++ )); do
            if (( __fmc_n + __fmc_c[__fmc_k] > __fmc_w )); then break; fi
            __fmc_t+=${__fmc_l[__fmc_k]} __fmc_n=$(( __fmc_n + __fmc_c[__fmc_k] ))
        done
    fi
    REPLY=$__fmc_o/$__fmc_t${__FV_FM_PAD:0:__fmc_w-__fmc_n}
}

# fv.fm._odd NAME — rc 0 when fv.fm._cl changes NAME (a control or format
# character, an invalid UTF-8 sequence, a combining or zero-width start):
# the mini status then shows it %q-escaped (PLAN §5.4)
fv.fm._odd() {
    [[ $1 == $__FV_VS_PNA ]] || return 1
    local __fmc_o=0
    local -a __fmc_l=() __fmc_c=()
    fv.fm._cl "$1" || return 1
    (( __fmc_o ))
}

# fv.fm._fill N E — panel N's size and date strings of entry E into _fsz[E]
# / _fdt[E] (the formats above; '' for a size or an mtime that is not a
# plain integer, a size of 19 digits or more; the date cut to 16)
fv.fm._fill() {
    local -n __fvm_zf=__FMFV_${1}_fsz __fvm_zd=__FMFV_${1}_fdt __fvm_zk=__FMFV_${1}_kind __fvm_zs=__FMFV_${1}_size \
        __fvm_zt=__FMFV_${1}_mtime __fvm_zl=__FMFV_${1}_ld
    local __fvm_v=${__fvm_zs[$2]-} __fvm_m=${__fvm_zt[$2]-} __fvm_u=0 __fvm_b=1024 __fvm_x=KMGTPE __fvm_g='' __fvm_w=1
    if [ "${__fvm_zk[$2]-}" = d ] || [ "${__fvm_zl[$2]-}" = 1 ]; then
        # (a folder: its counted size, `>` before one that could not all be read: a cell less for the number)
        __fvm_v="__FMFV_${1}_dsz[$2]" __fvm_v=${!__fvm_v-} __fvm_g='<DIR>'
        if [[ $__fvm_v == *+ ]]; then __fvm_v=${__fvm_v%+} __fvm_w=10; fi
    fi
    if fv.fm._isUp "$1" "$2"; then __fvm_x=UP--DIR
    elif [[ -z $__fvm_v || $__fvm_v == *[!0123456789]* || ${#__fvm_v} -gt 18 ]]; then __fvm_x=$__fvm_g
    else
        __fvm_v=$(( 10#$__fvm_v )) __fvm_g=''
        if (( __fvm_w > 1 )); then __fvm_g='>'; fi
        if (( __fvm_v < 10000000 / __fvm_w )); then __fvm_x=$__fvm_g$__fvm_v
        else
            while (( __fvm_v / __fvm_b >= 10000 / __fvm_w )); do __fvm_b=$(( __fvm_b * 1024 )) __fvm_u=$(( __fvm_u + 1 )); done
            __fvm_x=$__fvm_g$(( __fvm_v / __fvm_b )).$(( __fvm_v % __fvm_b * 10 / __fvm_b ))${__fvm_x:__fvm_u:1}
        fi
    fi
    __fvm_zf[$2]=$__fvm_x __fvm_x=''
    if [[ -n ${__fvm_m#-} && ${__fvm_m#-} != *[!0123456789]* && ${#__fvm_m} -le 15 ]]; then
        __fvm_v=$(( 10#${__fvm_m#-} ))
        if [[ $__fvm_m == -* ]]; then __fvm_v=$(( -__fvm_v )); fi
        # (-1 / -2 are printf's "now" / "the shell's start": -59, the same minute)
        if (( __fvm_v == -1 || __fvm_v == -2 )); then __fvm_v=-59; fi
        printf -v __fvm_x '%(%Y-%m-%d %H:%M)T' "$__fvm_v"
    fi
    __fvm_zd[$2]=${__fvm_x:0:16}
}

# fv.fm._ctr TEXT W — REPLY = TEXT (ASCII) centred in W cells, cut to W
fv.fm._ctr() {
    if (( $2 < 1 )); then REPLY=''; return 0; fi
    local __fvm_t=${1:0:$2} __fvm_l
    __fvm_l=$(( ($2 - ${#__fvm_t}) / 2 ))
    REPLY=${__FV_FM_PAD:0:__fvm_l}$__fvm_t${__FV_FM_PAD:0:$2-__fvm_l-${#__fvm_t}}
}

# fv.fm._line N — REPLY = N cells of `─`
fv.fm._line() { printf -v REPLY '%*s' "$1" ''; REPLY=${REPLY// /─}; }

# TFmBar.Draw — Part h: the column titles (`Name`, `Size`, `Modify time`
# centred, colour 9; the dividers 1), one writeLine. Part s: the divider line
# (`┴` under the dividers; at its start, colour 9, ` incomplete ` for INC[N]
# 1, ` cannot read ` for 2, when the first name column has room) and the
# focused entry: its name (%q-escaped when fv.fm._odd; the cut _fnm holds
# when it fits), MC's brief size (UP--DIR, SUB-DIR for a folder without a
# counted size or a link to one, SYMLINK for another link, else the size
# column's) and the date; one
# writeLines of the two rows, the entry row alone while SO is 1. REPLY kept
fv.fm._barDraw() {
    if ! [ "${FV_DRAW_VIEW-}" = "$1" ]; then return 0; fi
    local -n __fvm_b=${1}_data
    local __fvm_n=${__fvm_b[Num]:-0} __fvm_w=${__fvm_b[SizeX]:-0} __fvm_rp=${REPLY-} __fvm_c=${FV_DRAW_PAL:0:1} __fvm_hc=${FV_DRAW_PAL:8:1}
    local __fvm_h=${__fvm_b[Part]-} __fvm_nc __fvm_cw __fvm_sw __fvm_dw __fvm_j __fvm_x __fvm_k __fvm_t='' __fvm_a='' __fvm_v __fvm_e __fvm_s __fvm_q __fvm_tt='' __fvm_dv=''
    local -a __fmr_t=() __fmr_a=()
    __fvm_c=${__fvm_c:-$__FV_VW_ERRSYM} __fvm_hc=${__fvm_hc:-$__FV_VW_ERRSYM}
    for __fvm_v in "$__fvm_c" "$__fvm_hc"; do
        if [[ -z ${__FV_FM_AT[$__fvm_v]+x} ]]; then __FV_FM_AT[$__fvm_v]=${__FV_FM_PAD// /"$__fvm_v"}; fi
    done
    fv.fm._geo "$__fvm_n" "$__fvm_w"
    if [ "$__fvm_h" = s ] && ! [ "$__FV_FM_SO" = 1 ] && [ "${__FV_FM_INC[$__fvm_n]-}" = 0 ] && fv.fm._tot "$__fvm_n" "$__fvm_w"; then __fvm_tt=$REPLY; fi
    for (( __fvm_j = 0; __fvm_j < __fvm_nc; __fvm_j++ )); do
        if [ "$__FV_FM_SO" = 1 ] && [ "$__fvm_h" = s ]; then break; fi
        __fvm_x=$(( __fvm_j * __fvm_cw ))
        if (( __fvm_x >= __fvm_w )); then break; fi
        __fvm_k=$(( __fvm_cw - 1 ))
        if (( __fvm_x + __fvm_k > __fvm_w )); then __fvm_k=$(( __fvm_w - __fvm_x )); fi
        __fvm_k=$(( __fvm_k - (__fvm_sw ? __fvm_sw + 1 : 0) - (__fvm_dw ? __fvm_dw + 1 : 0) ))
        if [ "$__fvm_h" = h ]; then
            fv.fm._ctr Name "$__fvm_k"; __fvm_t+=$REPLY __fvm_a+=${__FV_FM_AT[$__fvm_hc]:0:__fvm_k}
            if (( __fvm_sw )); then fv.fm._ctr Size "$__fvm_sw"; __fvm_t+="│$REPLY" __fvm_a+=$__fvm_c${__FV_FM_AT[$__fvm_hc]:0:__fvm_sw}; fi
            if (( __fvm_dw )); then fv.fm._ctr 'Modify time' "$__fvm_dw"; __fvm_t+="│$REPLY" __fvm_a+=$__fvm_c${__FV_FM_AT[$__fvm_hc]:0:__fvm_dw}; fi
            if (( __fvm_x + __fvm_cw - 1 < __fvm_w )); then __fvm_t+='│' __fvm_a+=$__fvm_c; fi
            continue
        fi
        if [[ -n $__fvm_tt ]]; then   # (the totals: the line is built below, over the dividers' cells)
            if (( __fvm_sw )); then __fvm_dv+=" $(( __fvm_x + __fvm_k ))"; fi
            if (( __fvm_dw )); then __fvm_dv+=" $(( __fvm_x + __fvm_k + (__fvm_sw ? __fvm_sw + 1 : 0) ))"; fi
            if (( __fvm_x + __fvm_cw - 1 < __fvm_w )); then __fvm_dv+=" $(( __fvm_x + __fvm_cw - 1 ))"; fi
            continue
        fi
        __fvm_v=''
        if (( ! __fvm_j )); then
            if [ "${__FV_FM_INC[$__fvm_n]-}" = 1 ]; then __fvm_v=' incomplete '; elif [ "${__FV_FM_INC[$__fvm_n]-}" = 2 ]; then __fvm_v=' cannot read '; fi
        fi
        if [[ -n $__fvm_v ]] && (( ${#__fvm_v} <= __fvm_k )); then
            # (a `─` before the label when there is room)
            __fvm_x=$(( __fvm_k > ${#__fvm_v} ))
            fv.fm._line "$(( __fvm_k - ${#__fvm_v} - __fvm_x ))"
            if (( __fvm_x )); then __fvm_t+='─'; fi
            __fvm_t+=$__fvm_v$REPLY __fvm_a+=${__FV_FM_AT[$__fvm_c]:0:__fvm_x}${__FV_FM_AT[$__fvm_hc]:0:${#__fvm_v}}${__FV_FM_AT[$__fvm_c]:0:__fvm_k-${#__fvm_v}-__fvm_x}
        else
            fv.fm._line "$__fvm_k"; __fvm_t+=$REPLY __fvm_a+=${__FV_FM_AT[$__fvm_c]:0:__fvm_k}
        fi
        if (( __fvm_sw )); then fv.fm._line "$__fvm_sw"; __fvm_t+="┴$REPLY" __fvm_a+=${__FV_FM_AT[$__fvm_c]:0:__fvm_sw+1}; fi
        if (( __fvm_dw )); then fv.fm._line "$__fvm_dw"; __fvm_t+="┴$REPLY" __fvm_a+=${__FV_FM_AT[$__fvm_c]:0:__fvm_dw+1}; fi
        if (( __fvm_x + __fvm_cw - 1 < __fvm_w )); then __fvm_t+='┴' __fvm_a+=$__fvm_c; fi
    done
    if [[ -n $__fvm_tt ]]; then   # (a cell at a time: the label in the titles' colour from cell 1, `┴` on the dividers, `─` else)
        __fvm_dv+=' '
        for (( __fvm_j = 0; __fvm_j < __fvm_w; __fvm_j++ )); do
            if (( __fvm_j >= 1 && __fvm_j <= ${#__fvm_tt} )); then __fvm_t+=${__fvm_tt:__fvm_j-1:1} __fvm_a+=$__fvm_hc
            elif [[ $__fvm_dv == *" $__fvm_j "* ]]; then __fvm_t+=┴ __fvm_a+=$__fvm_c
            else __fvm_t+=─ __fvm_a+=$__fvm_c; fi
        done
    fi
    if [ "$__fvm_h" = h ]; then fv.views.writeLine 0 0 1 "$__fvm_t" "$__fvm_a" || :; REPLY=$__fvm_rp; return 0; fi
    __fmr_t[0]=$__fvm_t __fmr_a[0]=$__fvm_a __fmr_t[1]=${__FV_FM_PAD:0:__fvm_w} __fmr_a[1]=${__FV_FM_AT[$__fvm_c]:0:__fvm_w}
    __fvm_v=${__FV_FM_P[$__fvm_n]-}
    if [[ -n $__fvm_v && -n ${__FV_VW_LIVE[$__fvm_v]-} ]]; then
        local -n __fvm_pd=${__fvm_v}_data __fvm_or=__FMFV_${__fvm_n}_ord __fvm_nm=__FMFV_${__fvm_n}_name __fvm_kd=__FMFV_${__fvm_n}_kind \
            __fvm_ld=__FMFV_${__fvm_n}_ld __fvm_fs=__FMFV_${__fvm_n}_fsz __fvm_fd=__FMFV_${__fvm_n}_fdt __fvm_cn=__FMFV_${__fvm_n}_fnm
        __fvm_e=${__fvm_or[${__fvm_pd[Focused]:-0}]-}
    fi
    if [[ -n ${__fvm_e-} ]]; then
        # (the name's cells: the full mode's name column, or the whole row)
        __fvm_t=${__fvm_nm[__fvm_e]-} __fvm_q=$(( __fvm_w - 25 < 1 ? __fvm_w : __fvm_w - 26 ))
        if [[ $__fvm_t != $__FV_VS_PNA ]]; then REPLY=${__fvm_t:0:__fvm_q}; REPLY+=${__FV_FM_PAD:0:__fvm_q-${#REPLY}}   # (padded by the cut's length: a negative one counts from the end)
        elif [[ ${__fvm_cn[__fvm_e]-} == "$__fvm_q/0/"* ]]; then REPLY=${__fvm_cn[__fvm_e]#*/*/}
        else
            fv.fm._cut "$__fvm_t" "$__fvm_q"
            if [[ $REPLY == 1/* ]]; then printf -v __fvm_t '%q' "$__fvm_t"; fv.fm._cut "$__fvm_t" "$__fvm_q"; fi
            REPLY=${REPLY#*/}
        fi
        __fmr_t[1]=$REPLY
        if (( __fvm_w - 25 >= 1 )); then
            if [[ -z ${__fvm_fs[__fvm_e]+x} ]]; then fv.fm._fill "$__fvm_n" "$__fvm_e"; fi
            __fvm_s=${__fvm_fs[__fvm_e]} __fvm_t=${__fvm_fd[__fvm_e]-}
            if fv.fm._isUp "$__fvm_n" "$__fvm_e"; then :
            elif [ "$__fvm_s" = '<DIR>' ]; then __fvm_s=SUB-DIR
            elif [ "${__fvm_kd[__fvm_e]-}" = d ]; then :   # (its counted size)
            elif [ "${__fvm_kd[__fvm_e]-}" = l ]; then __fvm_s=SYMLINK; fi
            __fmr_t[1]+="  ${__FV_FM_PAD:0:7-${#__fvm_s}}$__fvm_s $__fvm_t${__FV_FM_PAD:0:16-${#__fvm_t}}"
        fi
    fi
    if [[ -n $__FV_FM_ST ]] && [ "$__FV_FM_SN" = "$__fvm_n" ]; then fv.fm._cut "$__FV_FM_ST" "$__fvm_w"; __fmr_t[1]=${REPLY#*/}; fi   # (a command's status, stage 11)
    if [ "$__FV_FM_QN" = "$__fvm_n" ]; then fv.fm._cut "Search: $__FV_FM_QP" "$__fvm_w"; __fmr_t[1]=${REPLY#*/}; fi   # (the quick search's prefix, in place of the entry)
    if [[ -n $__FV_FM_RDT ]] && [ "$__FV_FM_RDN" = "$__fvm_n" ]; then fv.fm._cut "$__FV_FM_RDT" "$__fvm_w"; __fmr_t[1]=${REPLY#*/}; fi   # (a read that takes long)
    if [ "$__FV_FM_SO" = 1 ]; then fv.views.writeLine 0 1 1 "${__fmr_t[1]}" "${__fmr_a[1]}" || :
    else fv.views.writeLines 0 0 __fmr_t __fmr_a || :; fi
    REPLY=$__fvm_rp
}

# fv.fm._bars N — panel N's column titles and mini status drawn (live ones)
fv.fm._bars() {
    local __fvm_v
    for __fvm_v in "${__FV_FM_H[$1]-}" "${__FV_FM_S[$1]-}"; do
        if [[ -n $__fvm_v && -n ${__FV_VW_LIVE[$__fvm_v]-} ]]; then fv.views.drawView "$__fvm_v" || :; fi
    done
}

# ---- navigation (stage 7, PLAN §5.5, §8.1, §8.3) ----------------------------------------
# A folder is entered through one door, fv.fm._go: the path by fv.fm._abs and
# the join rule (never from display text), fv.fm._load, and a folder that
# cannot be read is a message box (fv.fm._cannot) with the panel as it was.
# A link to a folder is entered logically (`cd -L`: its name stays in the
# path, `..` returns to the parent in the path). Every model call pulls the
# view first (fv.fm._pull) and pushes after (fv.fm._push): the keys move the
# view's Focused / TopItem, the model's FOC / TOP follow at the next call.
#
#   Enter         a folder (kind d, or a link to one: _ld 1): in; `..`: up,
#                 the focus on the folder we came from; an executable file:
#                 `./NAME` run (stage 11); a link to nothing: a message box
#   Ctrl+PgDn     in, as Enter, but `..` does nothing (MC); a file: a plugin's, by its content
#   Ctrl+PgUp     up, as Enter on `..` (nothing in a root); Backspace too
#                 while the command line is empty (stage 11, §8.1)
#   Ctrl+R        the panel read again; a folder gone (or unreadable): the
#                 nearest parent that can be read, the focus on the folder
#   Ctrl+U        the panels swapped (folders, settings, marks, focus; the
#                 active side stays)
#   Alt+.         dot names shown / hidden (HID)
#   Alt+F1 / F2   the drive dialog for the left / right panel (Windows
#                 runtimes only; MC has no drive menu on POSIX: the key is
#                 left alone there)
#   double click  Enter on the row under the mouse (a click below the last
#                 row only focuses)
#   Ins           on `..`: nothing is marked (Ins moves down, as MC); on any
#                 other row TListViewer's, for stage 9
#   Space         with an empty command line: marks, the focus stays, a
#                 folder's size counted; Ctrl+L the statistics ("counting"
#                 below)
#   Ctrl+D        the bookmarks ("bookmarks" in fv.fm.box.sh)
#   Ctrl+E X A F G V   taken and dropped: TListViewer maps them to
#                 cursor keys and marks (Ctrl+X: TFmApp takes it first);
#                 Ctrl+C is TFmApp's, Ctrl+H is Backspace. Ctrl+S is the
#                 quick search (stage 8, "quick search" below), taken by
#                 TFmApp.HandleEvent before it gets here

# fv.fm._msg FORMAT PARAM... — an error message box (one OK button, FV's
# message box) 64 cells wide, the whole desktop where it is narrower: a path
# fits in it. FORMAT through printf with the PARAMs (a name is a PARAM, never
# in FORMAT); returns when it is closed. A text of more rows than the box has
# makes it higher; more than the desktop has, the PARAMs are cut in their
# middle, so that what follows them (the reason) stays. `-i W` first: an
# information box, W cells wide
fv.fm._msg() {
    local __fvm_f __fvm_sw __fvm_sh __fvm_w __fvm_x __fvm_y __fvm_h=9 __fvm_t __fvm_n __fvm_i __fvm_k=$FV_MF_ERROR __fvm_m=64
    local -a __fvm_p=()
    if [ "$1" = -i ]; then __fvm_k=$FV_MF_INFORMATION __fvm_m=$2; shift 2; fi
    __fvm_f=$1
    shift
    __fvm_p=("$@")
    fv.fm._jbox0
    fv.fm._scr
    __fvm_w=$(( __fvm_sw > __fvm_m ? __fvm_m : __fvm_sw ))
    for (( __fvm_n = 100; ; __fvm_n -= 8 )); do
        printf -v __fvm_t "$__fvm_f" ${__fvm_p[@]+"${__fvm_p[@]}"}
        fv.fm._rows "$__fvm_t" "$(( __fvm_w - 5 ))"
        if (( REPLY + 5 <= __fvm_h || REPLY + 5 <= __fvm_sh || __fvm_n < 12 )); then break; fi
        for __fvm_i in "${!__fvm_p[@]}"; do fv.fm._nmid "${__fvm_p[__fvm_i]}" "$__fvm_n"; __fvm_p[__fvm_i]=$REPLY; done
    done
    if (( REPLY + 5 > __fvm_h )); then __fvm_h=$(( REPLY + 5 > __fvm_sh && __fvm_sh >= 9 ? __fvm_sh : REPLY + 5 )); fi
    __fvm_x=$(( (__fvm_sw - __fvm_w) / 2 )) __fvm_y=$(( (__fvm_sh - __fvm_h) / 2 ))
    if (( __fvm_y < 0 )); then __fvm_y=0; fi
    fv.msgbox.messageBoxRect "$__fvm_x" "$__fvm_y" "$(( __fvm_x + __fvm_w ))" "$(( __fvm_y + __fvm_h ))" "$__fvm_f" "$(( __fvm_k | FV_MF_OKBUTTON ))" -- ${__fvm_p[@]+"${__fvm_p[@]}"} || :
}

# fv.fm._cannot DIR — a message box: Cannot read folder DIR: why (does not
# exist, is not a folder, permission denied, cannot be listed, a name that the
# Windows runtimes cut)
fv.fm._cannot() {
    local __fvm_w='permission denied'
    if fv.fm._tooLong "$1"; then __fvm_w=$__FV_FM_LONGNM
    elif ! [[ -e $1 ]]; then __fvm_w='does not exist'
    elif ! [[ -d $1 ]]; then __fvm_w='is not a folder'
    elif [[ -r $1 && -x $1 ]]; then __fvm_w='cannot be listed'; fi
    fv.fm._msg 'Cannot read folder %s: %s' "$1" "$__fvm_w"
}

# fv.fm._tooLong PATH — rc 0: PATH is an entry its folder lists, but its name is
# one the Windows runtimes have cut (to 253 to 255 bytes), so nothing can be opened by
# it. No fork
__FV_FM_LONGNM='its name is too long'
fv.fm._tooLong() {
    [[ $OSTYPE == cygwin* || $OSTYPE == msys* ]] || return 1
    [[ ${LC_ALL[@]@a} == *r* ]] || local LC_ALL=C
    local __fvm_c=${1##*/} __fvm_g __fvm_f='' __fvm_r=1
    if (( ${#__fvm_c} < 253 || ${#__fvm_c} > 255 )) || [[ -e $1 || -L $1 ]]; then return 1; fi
    if shopt -q failglob; then __fvm_f=1; shopt -u failglob; fi
    for __fvm_g in "${1%?}"*; do if [ "$__fvm_g" = "$1" ]; then __fvm_r=0; break; fi; done
    if [[ -n $__fvm_f ]]; then shopt -s failglob; fi
    return "$__fvm_r"
}

# fv.fm._go N DIR [NAME] — panel N on DIR (fv.fm._abs's form), the focus on
# NAME's row when it is shown (the folder we came from). The place left is
# recorded ("places" in fv.fm.box.sh). rc 1: DIR cannot be read, the message box shown,
# the panel as it was
fv.fm._go() {
    local __fvm_o __fvm_w __fvm_l=${__FV_FM_PT[$1]-} __fvm_y='' REPLY
    # (out of a plugin the texts say nothing about the way)
    if [[ -n ${__FV_FM_PL[$1]-} ]]; then __fvm_y=jump; fi
    fv.fm._place "$1"
    __fvm_o=$REPLY
    fv.fm._rcAt "$1"
    __fvm_w=$REPLY
    if fv.fm._load "$1" "$2" '' "${3-}"; then
        fv.fm._place "$1"
        if [[ -n $__fvm_o ]] && ! [ "$__fvm_o" = "$REPLY" ]; then fv.fm._rcLeft "$1" "$__fvm_o" "$__fvm_w" "$__fvm_l" "$__fvm_y"; fi
        return 0
    fi
    fv.fm._cannot "$2"
    return 1
}

# fv.fm._enter N IN — the focused row of panel N: a folder or a link to one
# is entered (the path joined as §5.4 says: `/` + NAME at the root); `..` goes
# up when IN is 1 (Enter), else nothing (Ctrl+PgDn); a link to nothing: with
# IN 1 a message box; a file, or a link to one, that a plugin opens (with IN 1 by the
# ending of its name, else by its content: fv.fm._plOf): the panel shows it, or
# a box says why not; with IN 1 an executable file (an x bit): `./NAME` run as a
# command (fv.fm._exec, stage 11); another file: nothing. (The plugin first: on a
# drive where every file has the x bit Enter would run ./a.zip)
# A plugin's panel: `..` as above, any other row, whatever its kind, is asked of
# the plugin (Enter, with the entry's own name): rc 0 it shows the place of
# RESULT (fv.fm._plGo); rc 1 with a RESULT: a box says it; else nothing. Nothing
# is ever run there
fv.fm._enter() {
    local -n __fvm_or=__FMFV_${1}_ord __fvm_nm=__FMFV_${1}_name __fvm_kd=__FMFV_${1}_kind __fvm_ld=__FMFV_${1}_ld __fvm_md=__FMFV_${1}_mode
    local __fvm_e __fvm_x __fvm_d REPLY
    fv.fm._pull "$1"
    __fvm_e=${__fvm_or[${__FV_FM_FOC[$1]:-0}]-}
    if [[ -z $__fvm_e ]]; then return 0; fi   # (a root whose entries are all hidden: no row, and kd[] would read entry 0)
    if [[ -n ${__FV_FM_PL[$1]-} ]]; then
        # (before anything that stats a name or looks at a kind)
        if fv.fm._isUp "$1" "$__fvm_e"; then
            if [ "$2" = 1 ]; then fv.fm._up "$1"; fi
            return 0
        fi
        local __fvm_s=0 RESULT REPLY
        __fvm_x=${__fvm_nm[__fvm_e]-}
        fv.fm._plCall "${__FV_FM_PO[$1]}" Enter "${__FV_FM_PD[$1]-}" "$__fvm_x" || __fvm_s=$?
        __fvm_d=$RESULT
        if (( ! __fvm_s )); then fv.fm._plGo "$1" "$__fvm_d" '' down || :
        elif (( __fvm_s == 1 )) && [[ -n $__fvm_d ]]; then fv.fm._msg 'Cannot enter %s: %s' "${__fvm_x//[[:cntrl:]]/?}" "$__fvm_d"; fi
        return 0
    fi
    if [ "$2" = 1 ] && [ "${__fvm_kd[__fvm_e]-}" = f ]; then fv.fm._det "$1" "$__fvm_e"; fi
    __fvm_x=${__fvm_md[__fvm_e]-}
    if fv.fm._isUp "$1" "$__fvm_e"; then
        if [ "$2" = 1 ]; then fv.fm._up "$1"; fi
    elif [ "${__fvm_kd[__fvm_e]-}" = d ] || [ "${__fvm_ld[__fvm_e]-}" = 1 ]; then
        fv.fm._epath "$1" "$__fvm_e" || return 0
        fv.fm._abs "$REPLY"
        fv.fm._go "$1" "$REPLY" || :
    elif [ "${__fvm_ld[__fvm_e]-}" = 2 ]; then
        if [ "$2" = 1 ]; then fv.fm._msg 'Cannot open %s: the link points to nothing' "${__fvm_nm[__fvm_e]}"; fi
    elif [[ ${__fvm_kd[__fvm_e]-} == [fl] ]] && fv.fm._plOf "${__fvm_nm[__fvm_e]}" "$2"; then
        __fvm_d=$REPLY
        fv.fm._epath "$1" "$__fvm_e" || return 0
        # (a link to a fifo is no file either)
        if [ "${__fvm_kd[__fvm_e]}" = l ] && ! [[ -f $REPLY ]]; then return 0; fi
        fv.fm._abs "$REPLY"
        fv.fm._plOpen "$1" "$__fvm_d" "$REPLY" || :
    elif [ "$2" = 1 ] && [ "${__fvm_kd[__fvm_e]-}" = f ] && [[ $__fvm_x != *[!01234567]* && ${#__fvm_x} -le 6 ]] && (( 8#${__fvm_x:-0} & 8#111 )); then
        # (an executable, stage 11: `./NAME` run as a command, into the history)
        printf -v __fvm_d './%q' "${__fvm_nm[__fvm_e]}"
        fv.fm._cmAdd "$__fvm_d"
        fv.fm._exec "$1" "${__FV_FM_D[$1]}" "$__fvm_d"
    fi
    return 0
}

# fv.fm._up N — panel N one folder up (in the path: a link's parent is the
# folder that holds the link), the focus on the folder we came from; nothing
# in a root. A plugin's panel: the plugin's Up says where: rc 0 the place of
# RESULT (fv.fm._plGo); rc 1 out to the base folder (fv.fm._leave), after a box
# when there is a RESULT; in both the focus on the entry of REPLY; rc 2: nothing
fv.fm._up() {
    local __fvm_d=${__FV_FM_D[$1]} __fvm_n
    if [[ -n ${__FV_FM_PL[$1]-} ]]; then
        local __fvm_s=0 RESULT REPLY
        fv.fm._plCall "${__FV_FM_PO[$1]}" Up "${__FV_FM_PD[$1]-}" || __fvm_s=$?
        __fvm_d=$RESULT __fvm_n=$REPLY
        if (( ! __fvm_s )); then fv.fm._plGo "$1" "$__fvm_d" "$__fvm_n" up || :
        elif (( __fvm_s == 1 )); then
            if [[ -n $__fvm_d ]]; then fv.fm._msg 'Leaving %s: %s' "${__FV_FM_PL[$1]}" "$__fvm_d"; fi
            fv.fm._leave "$1" "$__fvm_n" || :
        fi
        return 0
    fi
    if tpath.isRoot "$__fvm_d"; then return 0; fi
    __fvm_n=${__fvm_d##*/}
    __fvm_d=${__fvm_d%/*}
    fv.fm._abs "${__fvm_d:-/}"
    fv.fm._go "$1" "$REPLY" "$__fvm_n" || :
}

# fv.fm._climb N DIR — DIR cannot be read: panel N goes to its nearest parent
# that can be, the focus on the folder we came from; none (not even the root):
# the message box, the panel as it was, rc 1
fv.fm._climb() {
    local __fvm_d=$2 __fvm_n
    until tpath.isRoot "$__fvm_d"; do
        __fvm_n=${__fvm_d##*/}
        __fvm_d=${__fvm_d%/*}
        fv.fm._abs "${__fvm_d:-/}"
        __fvm_d=$REPLY
        # (not gone there by the user: nothing recorded, the place held stays)
        if fv.fm._load "$1" "$__fvm_d" '' "$__fvm_n"; then __FV_FM_RCW[$1]=jump __FV_FM_RCD[$1]=''; return 0; fi
    done
    fv.fm._cannot "$__fvm_d"
    return 1
}

# fv.fm._leave N [ENTRY] — out of a plugin: the base folder is loaded, the focus
# on ENTRY; it cannot be read: fv.fm._climb. The plugin's place left is recorded
# with its title, by a jump ("places" in fv.fm.box.sh). rc 1: no folder can be read, the
# panel as it was, nothing recorded. Not a plugin's panel: nothing
fv.fm._leave() {
    local __fvm_b __fvm_o __fvm_w __fvm_l REPLY
    if [[ -z ${__FV_FM_PL[$1]-} ]]; then return 0; fi
    # (all of the place, before the load takes it)
    fv.fm._place "$1"
    __fvm_o=$REPLY __fvm_l=${__FV_FM_PT[$1]-}
    fv.fm._rcAt "$1"
    __fvm_w=$REPLY
    fv.fm._base "$1"
    __fvm_b=$REPLY
    fv.fm._load "$1" "$__fvm_b" '' "${2-}" || fv.fm._climb "$1" "$__fvm_b" || return 1
    fv.fm._rcLeft "$1" "$__fvm_o" "$__fvm_w" "$__fvm_l" jump
}

# fv.fm._reread N — Ctrl+R: fv.fm._refresh; the folder cannot be read now
# (gone, or no permission): fv.fm._climb. A plugin's panel is not read (no
# reading behind the user's back: a command, F5 to F8 and the end of a job call
# this; what the user asks for is fv.fm._again): rows, focus and marks stay, the
# mini status is drawn (it may hold a command's status)
fv.fm._reread() {
    if [[ -n ${__FV_FM_PL[$1]-} ]]; then fv.fm._qsBar "$1"; return 0; fi
    if fv.fm._refresh "$1"; then return 0; fi
    fv.fm._climb "$1" "${__FV_FM_D[$1]}" || :
}

# fv.fm._again N — the user asks for panel N to be read again (Ctrl+R, the
# menu's Read again): a plugin's panel by fv.fm._plFresh, else fv.fm._reread
fv.fm._again() {
    if [[ -n ${__FV_FM_PL[$1]-} ]]; then fv.fm._plFresh "$1"
    else fv.fm._reread "$1"; fi
}

# ---- selection (stage 9, PLAN §8.1, §8.3; MC's Insert, right click, `+` `-` `*`) ----------
# The marks' truth is _marks (by name), its mirror _mk (by row); every change
# goes through fv.fm._markAt / _markAll, which keep both and the totals
# (MCN, MSZ). Ins (mark, focus down) is TListViewer's own key (its Space
# never reaches it: fv.fm._pAct takes it, "counting" below), whose SelectItem is fv.fm._pSel; a right click marks the row under it and moves
# the focus below it (fv.fm._pAct); `..` is never marked (Ins on it just moves
# down). `+` / `-` ask for a mask (an input box, default `*`), `*` inverts the
# files: fv.fm._sel. They act only while the quick search is off (with it on
# the characters are the search's, fv.fm._qs) and, from stage 11, while the
# command line is empty. The divider line shows the totals (fv.fm._tot)

# fv.fm._pSel V ITEM — TFilePanel's SelectItem: with a Marks list (the panel's;
# the double click clears it for its own call) row ITEM toggled in the model;
# the row's paint is left to FocusItem when TListViewer's key handler asked
# (its __fvw_lvsk = V:ITEM: rule 4, the old and the new focus row only), else
# drawn here; then the inherited part (the cmListItemSelected broadcast)
fv.fm._pSel() {
    local -n __fvm_d=${1}_data
    local __fvm_i=${2-} __fvm_m=${__fvm_d[Marks]-}
    if [[ -n $__fvm_m && -n $__fvm_i && $__fvm_i != *[!0123456789]* && ${#__fvm_i} -le 9 ]]; then
        __fvm_i=$(( 10#$__fvm_i ))
        if fv.fm._markAt "${__fvm_d[Num]:-0}" "$__fvm_i" t; then
            if [ "${__fvw_lvsk-}" = "$1:$__fvm_i" ]; then __fvw_lvsk=1; else fv.views._lvRows "$1" "$__fvm_i" "$__fvm_i"; fi
            fv.fm._did "${__fvm_d[Num]:-0}"
        fi
    fi
    __fvm_d[Marks]=''
    fv.views._lvSelectItem "$1" "$__fvm_i"
    __fvm_d[Marks]=$__fvm_m
}

# fv.fm._sel N MODE — `+` (MODE 1), `-` (0) or `*` (i) on panel N. 1 / 0 ask
# for a mask (Select group / Unselect group; Cancel, Esc, an empty mask: nothing
# done). A mask is a shell glob matched against the shown names by `case NAME in
# $MASK)`: the value is a pattern and nothing else (no expansion, no command
# substitution; `\*` is a star), with the caller's extglob switched off for the
# loop (`[[ == ]]` would match extended patterns whatever the option says) and
# nocasematch on only when the folder folds case (FOLD[N], fv.fm._fold); both
# put back. Files only, unless the mask ends in `/`: then folders (and links to
# folders) only, the `/` dropped (`/` alone: every folder). `..` is never marked
# (fv.fm._markAt refuses it). `*` toggles every shown file, not a folder (MC's
# default `reverse_files_only`). The panel and the bars drawn at the end
fv.fm._sel() {
    local __fvm_n=$1 __fvm_m=$2 __fvm_k __fvm_e __fvm_r=0 __fvm_s='' __fvm_t fmsel_mask='*'
    local -n __fvm_or=__FMFV_${1}_ord __fvm_dn=__FMFV_${1}_dn __fvm_kd=__FMFV_${1}_kind __fvm_ld=__FMFV_${1}_ld __fvm_mk=__FMFV_${1}_mk
    if ! [ "$__fvm_m" = i ]; then
        if [ "$__fvm_m" = 1 ]; then __fvm_t='Select group'; else __fvm_t='Unselect group'; fi
        fv.fm._input "$__fvm_t" 'Mask:' fmsel_mask || return 0
        if ! [ "$RESULT" = cmOK ]; then return 0; fi
        if [[ $fmsel_mask == */ ]]; then __fvm_r=1 fmsel_mask=${fmsel_mask%/} fmsel_mask=${fmsel_mask:-*}; fi
    fi
    if ! [ "$__fvm_m" = 0 ]; then fv.fm._need "$__fvm_n" || return 0; fi   # (stopped by Esc: nothing marked)
    fv.fm._pull "$__fvm_n"
    fv.fm._fold "$__fvm_n"
    if shopt -q extglob; then __fvm_s+=e; fi
    if shopt -q nocasematch; then __fvm_s+=c; fi
    shopt -u extglob
    if [ "${__FV_FM_FOLD[$__fvm_n]-}" = 1 ]; then shopt -s nocasematch; else shopt -u nocasematch; fi
    for (( __fvm_k = 0; __fvm_k < ${#__fvm_or[@]}; __fvm_k++ )); do
        __fvm_e=${__fvm_or[__fvm_k]}
        __fvm_t=0
        if [ "${__fvm_kd[__fvm_e]-}" = d ] || [ "${__fvm_ld[__fvm_e]-}" = 1 ]; then __fvm_t=1; fi
        if [ "$__fvm_m" = i ]; then
            if (( ! __fvm_t )); then fv.fm._markAt "$__fvm_n" "$__fvm_k" t || :; fi
        elif (( __fvm_t == __fvm_r )); then
            case ${__fvm_dn[__fvm_k]} in
                $fmsel_mask) if [ "$__fvm_m" = 1 ] || [ "${__fvm_mk[__fvm_k]-}" = 1 ]; then fv.fm._markAt "$__fvm_n" "$__fvm_k" "$__fvm_m" || :; fi ;;
            esac
        fi
    done
    if [[ $__fvm_s == *e* ]]; then shopt -s extglob; fi
    if [[ $__fvm_s == *c* ]]; then shopt -s nocasematch; else shopt -u nocasematch; fi
    if (( ${__FV_FM_MCN[$__fvm_n]:-0} > 0 )); then fv.fm._did "$__fvm_n"; fi
    fv.fm._push "$__fvm_n"
}

# ---- counting: Space and Ctrl+L (Total Commander's keys, FM-D21) ------------------------
# Space, with an empty command line: the focused row marked or unmarked, the
# focus stays on it; a folder that gets the mark is counted, and the size of
# what is in it shown in place of `<DIR>` and added to the totals (`>` before
# it: a part could not be read). A mark taken off leaves the size where it
# stands; every read of the folder drops it. A link to a folder is only
# marked. Ins, a right click, `+` and `*` mark without counting. Ctrl+L
# (Statistics in the menu): the marked rows, else the focused one, on `..`
# the panel's folder: files, folders, bytes, the space they take and the
# free space, in a box.
# The count is a job of its own kind of batch (tjob.add -i -l) that runs tdirectory's
# statisticsCommand; its lines go to statisticsRead, which adds them up in
# __FMFV_c_*. One more batch asks for the disk: `sh` runs SZS, whose awk (SZF)
# reads df's answer. SZL the time without a box (_jquiet). The result: SZ[]
# files, folders, others, bytes, bytes on disk ('' not known: find took more
# than SZW seconds, TDIRECTORY_STATS_WAIT, or missed a long name), 1 when a part could not be
# read, the batches that answered; SZD[] the disk's KB and the free ones; SZN the
# entries met so far (the box's row, fv.fm._jshow)
declare -g __FV_FM_SZL=500000 __FV_FM_SZW=2 __FV_FM_SZF='
NR > 1 && match($0, / [0-9]+ +-?[0-9]+ +-?[0-9]+ +([0-9]+%|-) /) {
    split(substr($0, RSTART, RLENGTH), v, " ")
    if (v[3] !~ /^-/) printf "F %s %s\n", v[1], v[3]
    exit
}
' __FV_FM_SZS='df -P -k "$1" 2>/dev/null | awk "$2"'
declare -ga __FV_FM_SZ=() __FV_FM_SZD=()
declare -g __FV_FM_SZN=0

# fv.fm._czl LINE — a line of a count's batch: tdirectory.statisticsRead's, or
# `F KB FREE`, the disk. rc 1: another line (a message: the runner keeps it)
fv.fm._czl() {
    local RESULT=''
    if [[ $1 =~ ^F\ ([0123456789]+)\ ([0123456789]+)$ ]]; then __FV_FM_SZD=("${BASH_REMATCH[1]}" "${BASH_REMATCH[2]}"); return 0; fi
    tdirectory.statisticsRead __FMFV_c "$1" || return 1
    __FV_FM_SZN=$__FMFV_c_seen
}

# fv.fm._count TITLE DISK PATHS — the paths of the array PATHS (absolute, by
# name) counted into SZ / SZD (DISK a path on the disk to ask about, '' none)
# as a job of its own, TITLE its box's. rc 1 cancelled; 2 not counted: a
# message box has said why
fv.fm._count() {
    local -n __fvm_ci=$3
    local __fvm_d=$2 __fvm_j __fvm_k __fvm_r=0 __fvm_n=0 __fvm_w='no answer from find and awk' TDIRECTORY_STATS_WAIT=$__FV_FM_SZW RESULT=''
    local -a __fvm_a=()
    __FV_FM_SZ=(0 0 0 0 0 0 0) __FV_FM_SZD=()
    tdirectory.statisticsBegin __FMFV_c
    if (( ! ${#__fvm_ci[@]} )) || ! fv.fm.jobNew "$1"; then return 2; fi
    __FV_FM_SZN=0
    fv.fm._jblate "$__FV_FM_SZL"
    tjob.split "$3" "${#__fvm_ci[@]}"
    for (( __fvm_j = 0; __fvm_j + 1 < ${#TJOB_SPLIT[@]}; __fvm_j++ )); do
        __fvm_a=()
        for (( __fvm_k = TJOB_SPLIT[__fvm_j]; __fvm_k < TJOB_SPLIT[__fvm_j + 1]; __fvm_k++ )); do __fvm_a+=("${__fvm_ci[__fvm_k]}"); done
        tdirectory.statisticsCommand __FMFV_cw "${__fvm_a[@]}" || :
        tjob.add -i -l fv.fm._czl -w 0 -- "${__FMFV_cw[@]}" || :
        __fvm_n=$(( __fvm_n + 1 ))
    done
    if [[ -n $__fvm_d ]]; then tjob.add -i -l fv.fm._czl -w 0 -- sh -c "$__FV_FM_SZS" kfm "$__fvm_d" "$__FV_FM_SZF" || :; fi
    fv.fm.jobRun || __fvm_r=$?
    if (( ${#TJOB_LINES[@]} )); then __fvm_w=${TJOB_LINES[0]}; fi
    fv.fm.jobEnd || :
    __FV_FM_SZ=("$__FMFV_c_files" "$__FMFV_c_dirs" "$__FMFV_c_others" "$__FMFV_c_size" "$__FMFV_c_disk" "$__FMFV_c_partial" "$__FMFV_c_answers")
    if (( __fvm_r == 1 )); then return 1; fi
    if (( __fvm_r || __FV_FM_SZ[6] != __fvm_n )); then fv.fm._msg 'Cannot count: %s' "$__fvm_w"; return 2; fi
    return 0
}

# fv.fm._plCount N NAMES — the entries of the array NAMES (by name; empty: the whole
# place) of the plugin's panel N counted into SZ by its member Count; never
# fv.fm._count there. rc 1: not counted, a box has said why, or the plugin says 2
fv.fm._plCount() {
    local __fvm_s=0 __fvm_w='(0|[123456789][0123456789]{0,17})' RESULT='' REPLY=''
    __FV_FM_SZ=(0 0 0 0 '' 0 0) __FV_FM_SZD=()
    fv.fm._plCall "${__FV_FM_PO[$1]}" Count "${__FV_FM_PD[$1]-}" "$2" || __fvm_s=$?
    if (( __fvm_s == 2 )); then return 1; fi
    if (( ! __fvm_s )); then
        if [[ $RESULT =~ ^$__fvm_w\ $__fvm_w\ $__fvm_w\ $__fvm_w\ ([01])$ ]]; then
            __FV_FM_SZ=("${BASH_REMATCH[@]:1:4}" '' "${BASH_REMATCH[5]}" 1)
            return 0
        fi
        RESULT='a wrong answer'
    fi
    fv.fm._msg 'Cannot count in %s: %s' "${__FV_FM_PL[$1]}" "${RESULT:-no reason given}"
    return 1
}

# fv.fm._dset N K BYTES — the counted size of the folder on row K of panel N
# (BYTES with a `+` after it: a part could not be read): its column, and the
# totals when the row is marked
fv.fm._dset() {
    local -n __fvm_dz=__FMFV_${1}_dsz __fvm_fz=__FMFV_${1}_fsz __fvm_or=__FMFV_${1}_ord __fvm_mk=__FMFV_${1}_mk
    local __fvm_e=${__fvm_or[$2]-} __fvm_m=0
    if [[ -z $__fvm_e ]]; then return 0; fi
    if [ "${__fvm_mk[$2]-}" = 1 ]; then __fvm_m=1; fv.fm._mdelta "$1" "$__fvm_e" -1; fi
    __fvm_dz[__fvm_e]=$3
    unset '__fvm_fz[__fvm_e]'
    if (( __fvm_m )); then fv.fm._mdelta "$1" "$__fvm_e" 1; fi
}

# fv.fm._space N VIEW K — Space on row K of panel N, VIEW its panel: the mark
# is drawn before the count begins, the size after it (a cancelled count: a
# mark without a size). In a plugin's panel the plugin counts (fv.fm._plCount).
# The mini status after it is fv.fm._pEvent's
fv.fm._space() {
    local -n __fvm_or=__FMFV_${1}_ord __fvm_mk=__FMFV_${1}_mk __fvm_kd=__FMFV_${1}_kind
    local __fvm_e=${__fvm_or[$3]-} __fvm_s=${__FV_FM_S[$1]-}
    local -a fmsp_it=()
    if ! fv.fm._markAt "$1" "$3" t; then return 0; fi
    fv.fm._did "$1"
    fv.views._lvRows "$2" "$3" "$3"
    if ! [ "${__fvm_mk[$3]-}" = 1 ] || ! [ "${__fvm_kd[__fvm_e]-}" = d ]; then return 0; fi
    if [[ -n ${__FV_FM_PL[$1]-} ]]; then
        local -n __fvm_nm=__FMFV_${1}_name
        fmsp_it=("${__fvm_nm[__fvm_e]}")
    else
        fv.fm._epath "$1" "$__fvm_e" || return 0
        fmsp_it=("$REPLY")
    fi
    if [[ -n $__fvm_s && -n ${__FV_VW_LIVE[$__fvm_s]-} ]]; then fv.views.drawView "$__fvm_s" || :; fi
    fv.views._showNow
    # (asked after the mark is on the screen: a plugin may take its time)
    fv.fm._can "$1" count || return 0
    if [[ -n ${__FV_FM_PL[$1]-} ]]; then fv.fm._plCount "$1" fmsp_it || return 0
    else fv.fm._count 'Folder size' '' fmsp_it || return 0; fi
    __fvm_s=${__FV_FM_SZ[3]}
    if (( __FV_FM_SZ[5] )); then __fvm_s+=+; fi
    fv.fm._dset "$1" "$3" "$__fvm_s"
    if [[ -n ${__FV_VW_LIVE[$2]-} ]]; then fv.views._lvRows "$2" "$3" "$3"; fi
}

# fv.fm._stats N — Ctrl+L in panel N: the box. In a plugin's panel the plugin counts
# (fv.fm._plCount); nothing is said about a disk, and at `..` the place goes by its title
fv.fm._stats() {
    local __fvm_w __fvm_t __fvm_u=0
    local -a __fvm_tg=() fmst_it=()
    if fv.fm._targets "$1" __fvm_tg all; then
        fv.fm._many "$1" __fvm_tg 44
        __fvm_w=$REPLY
        if [[ -n ${__FV_FM_PL[$1]-} ]]; then
            local -n __fvm_nm=__FMFV_${1}_name
            for __fvm_t in "${__fvm_tg[@]}"; do fmst_it+=("${__fvm_nm[__fvm_t]}"); done
        else
            for __fvm_t in "${__fvm_tg[@]}"; do if fv.fm._epath "$1" "$__fvm_t"; then fmst_it+=("$REPLY"); fi; done
        fi
    elif [[ -n ${__FV_FM_PL[$1]-} ]]; then
        fv.fm._lcut "${__FV_FM_PT[$1]}" 44
        fv.fm._nm "$REPLY" 44
        __fvm_w=$REPLY
    else
        # (`..`: the panel's folder, itself not one of the folders in it)
        fmst_it=("${__FV_FM_D[$1]}") __fvm_u=1
        fv.fm._lcut "${__FV_FM_D[$1]}" 44
        fv.fm._nm "$REPLY" 44
        __fvm_w=$REPLY
    fi
    if [[ -n ${__FV_FM_PL[$1]-} ]]; then fv.fm._plCount "$1" fmst_it || return 0
    else fv.fm._count Statistics "${__FV_FM_D[$1]}" fmst_it || return 0; fi
    if (( __fvm_u && __FV_FM_SZ[1] )); then __FV_FM_SZ[1]=$(( __FV_FM_SZ[1] - 1 )); fi
    __fvm_t=$__fvm_w$'\n'
    # (tformat answers in RESULT, which is the caller's here: put back below.
    # Redirected: in a subshell a member prints its value)
    local __fvm_rs=${RESULT-}
    tformat.thousands "${__FV_FM_SZ[0]}" >/dev/null || :; __fvm_t+=$'\n'"Files:   $RESULT"
    tformat.thousands "${__FV_FM_SZ[1]}" >/dev/null || :; __fvm_t+=$'\n'"Folders: $RESULT"
    if (( __FV_FM_SZ[2] )); then tformat.thousands "${__FV_FM_SZ[2]}" >/dev/null || :; __fvm_t+=$'\n'"Others:  $RESULT"; fi
    tformat.fileSizeFull "${__FV_FM_SZ[3]}" >/dev/null || :; __fvm_t+=$'\n'"Size:    $RESULT"
    if [[ -n ${__FV_FM_SZ[4]} ]]; then tformat.fileSizeFull "${__FV_FM_SZ[4]}" >/dev/null || :; __fvm_t+=$'\n'"On disk: $RESULT"; fi
    if (( ${#__FV_FM_SZD[@]} == 2 )); then
        tformat.fileSize "$(( __FV_FM_SZD[1] * 1024 ))" >/dev/null || :; __fvm_t+=$'\n'"Free:    $RESULT"
        tformat.fileSize "$(( __FV_FM_SZD[0] * 1024 ))" >/dev/null || :; __fvm_t+=" of $RESULT"
    fi
    RESULT=$__fvm_rs
    if (( __FV_FM_SZ[5] )); then __fvm_t+=$'\n\nA part could not be read: it is not counted.'; fi
    fv.fm._msg -i 54 '%s' "$__fvm_t"
}

# fv.fm._tot N W — REPLY = panel N's totals for the divider line, MC's ` 123,456
# bytes in 3 files ` (the sum with thousands commas; `byte` / `file` for 1),
# or ` 3 files ` when that is wider than W - 2 cells; '' (rc 1) when nothing is
# marked or even that does not fit
fv.fm._tot() {
    local __fvm_c=${__FV_FM_MCN[$1]:-0} __fvm_u=${__FV_FM_MSZ[$1]:-0} __fvm_b=bytes __fvm_f=files RESULT
    REPLY=''
    if (( __fvm_c <= 0 )); then return 1; fi
    if (( __fvm_c == 1 )); then __fvm_f=file; fi
    if (( __fvm_u == 1 )); then __fvm_b=byte; fi
    tformat.thousands "$__fvm_u" >/dev/null || :
    REPLY=" $RESULT $__fvm_b in $__fvm_c $__fvm_f "
    if (( ${#REPLY} <= $2 - 2 )); then return 0; fi
    REPLY=" $__fvm_c $__fvm_f "
    if (( ${#REPLY} <= $2 - 2 )); then return 0; fi
    REPLY=''
    return 1
}

# TFilePanel.HandleEvent — the panel's own keys first (fv.fm._pAct: the
# navigation above), else TListViewer's; then, when the marks changed, the
# mini status drawn whole (the divider line's totals and the entry row: one
# write), else when the focus moved its entry row (SO). Rule 4 keeps the item
# rows to the ones that changed; the status is one more write
fv.fm._pEvent() {
    local -n __fvm_d=${1}_data
    local __fvm_f=${__fvm_d[Focused]:-0} __fvm_a=0 __fvm_n=${__fvm_d[Num]:-0} __fvm_t
    __fvm_t=${__FV_FM_MCN[$__fvm_n]:-0}/${__FV_FM_MSZ[$__fvm_n]:-0}
    fv.fm._pAct "$1" || __fvm_a=$?
    if (( __fvm_a == 1 )); then fv.views._lvEvent "$@"; fi
    if (( __fvm_a == 0 )) || [[ -z ${__FV_VW_LIVE[$1]-} ]]; then return 0; fi
    if ! [ "${__FV_FM_MCN[$__fvm_n]:-0}/${__FV_FM_MSZ[$__fvm_n]:-0}" = "$__fvm_t" ]; then
        __fvm_t=${__FV_FM_S[$__fvm_n]-}
        if [[ -n $__fvm_t && -n ${__FV_VW_LIVE[$__fvm_t]-} ]]; then fv.views.drawView "$__fvm_t" || :; fi
    elif ! [ "${__fvm_d[Focused]:-0}" = "$__fvm_f" ]; then
        fv.fm._qsBar "$__fvm_n"
    fi
    return 0
}

# ---- quick search (stage 8, PLAN §8.2) -----------------------------------------------------
# Ctrl+S, or Alt+<a typable character> (Alt+X quits and Alt+. toggles the dot
# names, Alt+P / N / H are the command line's history: none starts it)
# starts it in the active panel (QN = its number, QP = the prefix, ''):
# the mini status's entry row shows `Search: PREFIX` in place of the focused
# entry (fv.fm._barDraw), and the keys go here first — TFmApp.HandleEvent
# calls fv.fm._qs before anything else, so the F-keys, Tab and the other
# panel's keys see a search that already ended. While it runs, a typable
# character (kbChar: printable ASCII, a space, UTF-8; or an Alt key's) extends
# the prefix — nothing else gets it: stage 11's command line must not take
# typed characters while QN is set. The focus goes to the FIRST row in display
# order whose name starts with the prefix (not `..`), bytes compared, folded
# to lower case when the folder folds case (fv.fm._fold); a prefix no row
# matches is not taken (the focus and the prefix stay: MC beeps). Backspace
# shortens it (the first match for the shorter prefix; an empty prefix leaves
# the focus), Ctrl+S goes to the next match after the focus (wrapping), Esc
# ends it (focus stays), Ctrl+C too (counted in NCC; the command line keeps
# its text). Any other key, and a mouse click, ends it and then
# does what it does (Enter enters, Down moves, F5 acts, Tab switches). Moves
# go through the list's FocusItem: rule 4 (the old and the new row, the
# page only when the match is off it), then the status row

# fv.fm._fold N — FOLD[N] decided once per read: tdirectory.foldsCase with the
# panel's names (the first one with a letter that has another case decides).
# Only its rc 0 is 1; not known, and an incomplete read: 0
fv.fm._fold() {
    if [[ -n ${__FV_FM_FOLD[$1]-} ]]; then return 0; fi
    local RESULT
    __FV_FM_FOLD[$1]=0
    if ! [ "${__FV_FM_INC[$1]-}" = 0 ]; then return 0; fi
    if tdirectory.foldsCase "${__FV_FM_D[$1]-}" "__FMFV_${1}_name"; then __FV_FM_FOLD[$1]=1; fi
}

# fv.fm._qsFind N PREFIX FROM WRAP — RESULT = the first display row of panel
# N at or after FROM (WRAP 1: then from the top up to FROM) whose name starts
# with PREFIX (`[ = ]` on the cut name: no pattern, no nocasematch; lower
# case on both sides when FOLD[N]); -1 and rc 1 for none. `..` never matches
fv.fm._qsFind() {
    local -n __fvm_dn=__FMFV_${1}_dn __fvm_or=__FMFV_${1}_ord
    local __fvm_p=$2 __fvm_l=${#2} __fvm_m=${#__fvm_dn[@]} __fvm_k __fvm_i __fvm_s __fvm_e=$(( $3 < 0 ? 0 : $3 ))
    if [ "${__FV_FM_FOLD[$1]-}" = 1 ]; then __fvm_p=${__fvm_p,,}; fi
    for (( __fvm_i = 0; __fvm_i < (${4:-0} ? __fvm_m : __fvm_m - __fvm_e); __fvm_i++ )); do
        __fvm_k=$(( (__fvm_e + __fvm_i) % __fvm_m )) __fvm_s=${__fvm_dn[__fvm_k]:0:__fvm_l}
        if [ "${__FV_FM_FOLD[$1]-}" = 1 ]; then __fvm_s=${__fvm_s,,}; fi
        if [ "$__fvm_s" = "$__fvm_p" ] && ! fv.fm._isUp "$1" "${__fvm_or[__fvm_k]}"; then RESULT=$__fvm_k; return 0; fi
    done
    RESULT=-1
    return 1
}

# fv.fm._qsBar N — panel N's mini status entry row drawn (SO: that row only)
fv.fm._qsBar() {
    local __fvm_v=${__FV_FM_S[$1]-}
    if [[ -n $__fvm_v && -n ${__FV_VW_LIVE[$__fvm_v]-} ]]; then __FV_FM_SO=1; fv.views.drawView "$__fvm_v" || :; __FV_FM_SO=''; fi
}

# fv.fm._qs APP — TFmApp.HandleEvent's quick search step (the table above):
# a key or a mouse press, with QN set or Ctrl+S / an Alt key; a taken key is
# cleared, an ending one is left to the application
fv.fm._qs() {
    local __fvm_k=${FV_EV_KEY-} __fvm_c=${FV_EV_CHAR-} __fvm_n=${__FV_FM_QN-} __fvm_p=${__FV_FM_QP-} __fvm_u='' __fvm_a='' __fvm_t=0 __fvm_r=-1 __fvm_s=0 __fvm_v __fvm_o
    if [[ -n ${FV_DESKTOP-} && -n ${__FV_VW_LIVE[$FV_DESKTOP]-} ]]; then
        local -n __fvm_g=${FV_DESKTOP}_data
        if [[ -n ${__FV_FM_W[0]-} && ${__fvm_g[Current]-} == "${__FV_FM_W[0]}" ]]; then __fvm_u=0
        elif [[ -n ${__FV_FM_W[1]-} && ${__fvm_g[Current]-} == "${__FV_FM_W[1]}" ]]; then __fvm_u=1; fi
    fi
    if [[ $__fvm_c == ? ]]; then
        if [ "$__fvm_k" = kbChar ]; then __fvm_t=1
        elif [[ $__fvm_k == kbAlt* ]] && ! [ "$__fvm_k" = kbAltX ] && ! [ "$__fvm_k" = kbAltPeriod ] && [[ $__fvm_k != kbAlt[PNH] ]]; then __fvm_t=2; fi
    fi
    if [ "$FV_EV_WHAT" = evMouseDown ] || { [[ -n $__fvm_n ]] && ! [ "$__fvm_u" = "$__fvm_n" ]; }; then __fvm_a=end
    elif [[ -n $__fvm_n ]]; then
        if [ "$__fvm_k" = kbCtrlS ]; then __fvm_a=next
        elif [ "$__fvm_k" = kbBack ]; then __fvm_a=back
        elif [ "$__fvm_k" = kbEsc ]; then __fvm_a=esc
        elif [ "$__fvm_k" = kbCtrlC ]; then __fvm_a=esc __FV_FM_NCC=$(( __FV_FM_NCC + 1 ))
        elif (( __fvm_t )); then __fvm_a=add
        else __fvm_a=end; fi
    elif [[ -n $__fvm_u ]]; then
        if [ "$__fvm_k" = kbCtrlS ]; then __fvm_a=start
        elif (( __fvm_t == 2 )); then __fvm_a=add; fi
    fi
    if [[ -z $__fvm_a ]]; then return 0; fi
    if [ "$__fvm_a" = end ] || [ "$__fvm_a" = esc ]; then
        __FV_FM_QN='' __FV_FM_QP=''
        if [[ -n $__fvm_n ]]; then fv.fm._qsBar "$__fvm_n"; fi
        if [ "$__fvm_a" = esc ]; then fv.views.clearEvent "$1"; fi
        return 0
    fi
    fv.views.clearEvent "$1"
    if [[ -z $__fvm_n ]]; then __fvm_n=$__fvm_u __FV_FM_QN=$__fvm_u __FV_FM_QP='' __fvm_p='' __fvm_s=1; fv.fm._fold "$__fvm_n"; fi
    __fvm_v=${__FV_FM_P[$__fvm_n]-}
    if [[ -z $__fvm_v || -z ${__FV_VW_LIVE[$__fvm_v]-} ]]; then return 0; fi
    local -n __fvm_d=${__fvm_v}_data
    __fvm_o=${__fvm_d[Focused]:-0}
    case $__fvm_a in
        add) if fv.fm._qsFind "$__fvm_n" "$__fvm_p$__fvm_c" 0; then __fvm_r=$RESULT __FV_FM_QP=$__fvm_p$__fvm_c; fi ;;
        back) __FV_FM_QP=${__fvm_p%?}
            if [[ -n $__FV_FM_QP ]] && fv.fm._qsFind "$__fvm_n" "$__FV_FM_QP" 0; then __fvm_r=$RESULT; fi ;;
        next) if [[ -n $__fvm_p ]] && fv.fm._qsFind "$__fvm_n" "$__fvm_p" "$(( __fvm_o + 1 ))" 1; then __fvm_r=$RESULT; fi ;;
    esac
    if (( __fvm_r >= 0 && __fvm_r != __fvm_o )); then fv.views.listFocusItem "$__fvm_v" "$__fvm_r" || :; fi
    if (( __fvm_s )) || ! [ "$__FV_FM_QP" = "$__fvm_p" ]; then fv.fm._qsBar "$__fvm_n"; fi
}

# ---- the command line (stage 11, PLAN §7.1-§7.3, §7.5, Q2, Q9, Q14) ---------------------
# TCmdLine (a TInputLine) right of the prompt; the panels keep the focus and
# TFmApp routes the keys (fv.fm._clRoute, after the quick search), E = the
# line holds text:
#   a typed character  the line's, Space too (PLAN §8, Q9: Ins and a right
#                 click mark); but `+` `-` `*` while not E: the panel's (the
#                 masks, stage 9); a typed byte that is not UTF-8 (kbUnknown
#                 of a non-ESC sequence): refused with a message box
#   Left Right Home End Backspace Del Ctrl+Left Ctrl+Right Ctrl+Y   the
#                 line's while E, else the panel's (Backspace: `..`, §8.1)
#   Up Down PgUp PgDn Ins, the F keys, Tab ...   always the panel's / the app's
#   Shift+Ins, a bracketed paste   the line's (fv.fm._clPaste: a TAB a blank;
#                 a line break or a byte that is not UTF-8: refused whole)
#   Enter         E: run (fv.fm._run; blanks only: emptied, then the panel's
#                 Enter); else the panel's (a folder in, an executable run)
#   Ctrl+X p / t  the focused name / the marked names (none: the focused one)
#                 inserted, each `printf %q` + a blank (MC; refused whole
#                 when they do not fit in MaxLen); Ctrl+X Ctrl+P / Ctrl+T the
#                 other panel's; Ctrl+X + any other key: nothing
#   Alt+Enter     the focused name (as Ctrl+X p)
#   Alt+P / Alt+N the history back / forth (the line's own text comes back
#                 after the newest); Alt+H the list of commands (fv.fm._recents)
#   Ctrl+C        the line emptied (TFmApp.HandleEvent, counted in NCC)
# The history is the TRecentList CH, in memory only (never a file: a command
# may hold a password), 200 of them: each command run, each `cd` and each
# executable run by Enter. The terminal cursor stays at the
# line's edit position while a panel has the focus (MC): fv.fm.main names
# the line fv.views' cursor view (fv.views.cursorView) and fv.fm._clCur keeps
# its CursorX.

# TCmdLine.GetPalette (func) — FM-O3: the app palette's entry 8 for all five
fv.fm._clPal() { RESULT='8 8 8 8 8'; }

# TCmdLine.HandleEvent — fv.dialogs' TInputLine body with sfSelected on
# for the call only (set for good, an sfActive change would SelectAll it),
# then the cursor's place (fv.fm._clCur)
fv.fm._clEvent() {
    local -n __fvm_cd=${1}_data
    __fvm_cd[State]=$(( ${__fvm_cd[State]:-0} | FV_SF_SELECTED ))
    fv.dialogs._ilEvent "$1"
    if [[ -n ${__FV_VW_LIVE[$1]-} ]]; then
        __fvm_cd[State]=$(( ${__fvm_cd[State]:-0} & ~FV_SF_SELECTED ))
        fv.fm._clCur "$1"
    fi
}
# fv.fm._clCur V — V's CursorX as TInputLine sets it for a focused line (1 +
# the cells from FirstPos to CurPos; -1 when CurPos lies before FirstPos:
# hidden), CursorY 0: TInputLine places it only while focused, and the
# panels keep the focus
fv.fm._clCur() {
    local -n __fvm_cd=${1}_data __fvm_cw=${1}_cw
    local __fvm_i=${__fvm_cd[FirstPos]:-0} __fvm_p=${__fvm_cd[CurPos]:-0} __fvm_x=1
    if (( __fvm_p < __fvm_i )); then __fvm_x=-1; fi
    for (( ; __fvm_i < __fvm_p; __fvm_i++ )); do __fvm_x=$(( __fvm_x + ${__fvm_cw[__fvm_i]:-1} )); done
    __fvm_cd[CursorX]=$__fvm_x __fvm_cd[CursorY]=0
}

# fv.fm._clSet TEXT — the line's text := TEXT (fv.dialogs.setText), then End
# (the cursor after it, nothing selected); fv.fm._clIns TEXT — TEXT inserted
# at the cursor as a paste (cmPasteText). Both through TCmdLine.HandleEvent,
# the caller's event put back
fv.fm._clSet() {
    local FV_EV_WHAT=evKeyDown FV_EV_KEY=kbEnd FV_EV_CHAR=''
    fv.dialogs.setText "$__FV_FM_CMD" "$1" || return 0
    fv.views._virt "$__FV_FM_CMD" HandleEvent || :
}
fv.fm._clIns() {
    local FV_EV_WHAT=evCommand FV_EV_COMMAND=cmPasteText FV_EV_INFO=$1
    fv.views._virt "$__FV_FM_CMD" HandleEvent || :
}
# fv.fm._clPaste TEXT — a paste into the line (a bracketed paste, Shift+Ins):
# each TAB a blank; a CR or an LF (a second command the run would start
# unseen) or a byte that is not UTF-8 / a character the line shows as `?`
# (fv.video's clusters do not join back to the text): the paste refused
# whole, a message box; the other control characters dropped (TInputLine's
# paste rule); the rest inserted at the cursor (fv.fm._clIns). The locals
# are __fmc_*: clusters refuses array names starting with __fv
fv.fm._clPaste() {
    local __fmc_s=$1 IFS=''
    local -a __fmc_l=() __fmc_c=()
    __fmc_s=${__fmc_s//$'\t'/' '}
    if [[ $__fmc_s == *[$'\r\n']* ]]; then
        fv.fm._msg '%s' 'Not pasted: the text holds a line break (the command line takes one line)'
        return 0
    fi
    __fmc_s=${__fmc_s//[$'\001'-$'\037\177']/}
    if [[ -z $__fmc_s ]]; then return 0; fi
    if [[ $__fmc_s == $__FV_VS_PNA ]]; then
        fv.video.clusters "$__fmc_s" __fmc_l __fmc_c || return 0
        if ! [ "${__fmc_l[*]}" = "$__fmc_s" ]; then
            fv.fm._msg '%s' 'Not pasted: the text holds a byte that is not UTF-8 or a character the command line cannot show'
            return 0
        fi
    fi
    fv.fm._clIns "$__fmc_s"
}

# fv.fm._clRoute APP — the command line's keys (the table above); a key
# taken is cleared. Only while a panel is the desktop's current window. The
# keys that move the focus go from here straight to that panel (the window's
# current view): the menu bar, the status line and the windows on the way
# take none of them (a menu or a box that is open takes its keys itself). One
# the panel leaves (Left and Right in full mode) goes the usual way after it
fv.fm._clRoute() {
    local __fvm_an __fvm_k=${FV_EV_KEY-} __fvm_c=${FV_EV_CHAR-} __fvm_a='' __fvm_e=0
    [[ -n $__FV_FM_CMD && -n ${__FV_VW_LIVE[$__FV_FM_CMD]-} ]] || return 0
    fv.fm._act
    [[ -n $__fvm_an ]] || return 0
    local -n __fvm_cl=${__FV_FM_CMD}_cl
    if (( ${#__fvm_cl[@]} )); then __fvm_e=1; fi
    if [ "$FV_EV_WHAT" = evCommand ]; then __fvm_a=paste
    elif [[ -n $__FV_FM_CX ]] && ! [ "$__fvm_k" = kbCtrlC ]; then
        __FV_FM_CX='' __fvm_a=drop
        if [ "$__fvm_k" = kbChar ] && { [ "$__fvm_c" = p ] || [ "$__fvm_c" = P ]; }; then __fvm_a=p
        elif [ "$__fvm_k" = kbChar ] && { [ "$__fvm_c" = t ] || [ "$__fvm_c" = T ]; }; then __fvm_a=t
        elif [ "$__fvm_k" = kbCtrlP ]; then __fvm_a=P
        elif [ "$__fvm_k" = kbCtrlT ]; then __fvm_a=T; fi
    else
        case $__fvm_k in
            kbCtrlX) __fvm_a=cx ;;
            kbAltEnter) __fvm_a=p ;;
            kbAltP) __fvm_a=old ;;
            kbAltN) __fvm_a=new ;;
            kbAltH) __fvm_a=list ;;
            kbShiftIns) __fvm_a=clip ;;
            kbChar) if (( __fvm_e )) || ! [[ $__fvm_c == [-+*' '] ]]; then __fvm_a=key; fi ;;
            # (a byte that is not UTF-8: fv.keyboard's kbUnknown with the raw bytes; an unknown ESC sequence is a key)
            kbUnknown) if [[ -n ${FV_KEY_SEQ-} && ${FV_KEY_SEQ:0:1} != $'\e' ]]; then __fvm_a=bad; fi ;;
            kbEnter)
                if (( __fvm_e )); then
                    fv.dialogs.getText "$__FV_FM_CMD"
                    if [[ $RESULT == *[![:blank:]]* ]]; then __fvm_a=run; else fv.fm._clSet ''; fi
                fi ;;
            *) if (( __fvm_e )) && [[ ' kbLeft kbRight kbHome kbEnd kbBack kbDel kbCtrlLeft kbCtrlRight kbCtrlY ' == *" $__fvm_k "* ]]; then __fvm_a=key; fi ;;
        esac
    fi
    # (the gate; `P` and `T` take the other panel's names. `[ = ]` tells them from
    # `p` and `t` under a caller's nocasematch too, which `case` does not: the
    # names are taken from the very panel the gate was asked for)
    local __fvm_n=$__fvm_an
    if [[ -n $__fvm_a ]]; then
        if [ "$__fvm_a" = P ] || [ "$__fvm_a" = T ]; then __fvm_n=$(( 1 - __fvm_an )); fi
        if ! fv.fm._gate "$__fvm_n" "l:$__fvm_a"; then fv.views.clearEvent "$1"; return 0; fi
    fi
    case $__fvm_a in
        '')
            if [[ ' kbDown kbUp kbPgDn kbPgUp kbHome kbEnd kbLeft kbRight ' == *" $__fvm_k "* ]]; then
                __fvm_a=${__FV_FM_P[__fvm_an]-}
                if [[ -n $__fvm_a && -n ${__FV_VW_LIVE[$__fvm_a]-} ]]; then fv.views._virt "$__fvm_a" HandleEvent || :; fi
            fi
            return 0 ;;
        key) fv.views._virt "$__FV_FM_CMD" HandleEvent || : ;;
        paste) fv.fm._clPaste "${FV_EV_INFO-}" ;;
        clip) fv.fm._clPaste "${FV_CLIPBOARD-}" ;;
        bad) fv.fm._msg '%s' 'Not typed: a byte that is not UTF-8 (the command line takes UTF-8 text only)' ;;
        cx) __FV_FM_CX=1 ;;
        [ptPT]) fv.fm._names "$__fvm_n" "${__fvm_a,}" ;;
        old) fv.fm._hist 1 ;;
        new) fv.fm._hist -1 ;;
        list) fv.fm._recents "$__fvm_an" cmds ;;
        run) fv.fm._run "$__fvm_an" ;;
    esac
    fv.views.clearEvent "$1"
}

# fv.fm._names N p|t — panel N's focused name (p), or its marked names in
# display order (t; none marked: the focused one), each `printf %q` and a
# blank, inserted at the cursor (no fork: printf -v). Text whose clusters
# do not fit in the room MaxLen leaves: refused whole (a message box), never
# a cut name
fv.fm._names() {
    local -n __fvm_dn=__FMFV_${1}_dn __fvm_mk=__FMFV_${1}_mk __fvm_cd=${__FV_FM_CMD}_data __fvm_cl=${__FV_FM_CMD}_cl
    local __fvm_k __fvm_q __fvm_s='' __fvm_f __fvm_n
    local -a __fvm_r=() __fmc_l=() __fmc_c=()
    fv.fm._pull "$1"
    __fvm_f=${__FV_FM_FOC[$1]:-0}
    if [ "$2" = t ]; then for __fvm_k in "${!__fvm_mk[@]}"; do __fvm_r+=("${__fvm_dn[__fvm_k]}"); done; fi
    if (( ! ${#__fvm_r[@]} )) && [[ -n ${__fvm_dn[__fvm_f]+x} ]]; then __fvm_r=("${__fvm_dn[__fvm_f]}"); fi
    for __fvm_k in ${__fvm_r[@]+"${__fvm_r[@]}"}; do printf -v __fvm_q '%q ' "$__fvm_k"; __fvm_s+=$__fvm_q; done
    if [[ -z $__fvm_s ]]; then return 0; fi
    __fvm_n=${#__fvm_s}
    if [[ $__fvm_s == $__FV_VS_PNA ]] && fv.video.clusters "$__fvm_s" __fmc_l __fmc_c; then __fvm_n=${#__fmc_l[@]}; fi
    if (( __fvm_n > ${__fvm_cd[MaxLen]:-0} - ${#__fvm_cl[@]} )); then
        fv.fm._msg 'Not inserted: the names take %s characters, the command line has room for %s' "$__fvm_n" "$(( ${__fvm_cd[MaxLen]:-0} - ${#__fvm_cl[@]} ))"
        return 0
    fi
    fv.fm._clIns "$__fvm_s"
}

# fv.fm._cmAdd TEXT — TEXT is the newest command of the session; the list is
# made at the first one. It cannot be made: no history
fv.fm._cmAdd() {
    local RESULT='' REPLY='' IFS=$' \t\n' __kk_return_silent=1
    if [[ -z $__FV_FM_CH ]]; then
        fv.views._newReserved '' fmcmds TRecentList '' >/dev/null 2>&1 || return 0
        __FV_FM_CH=$RESULT
        "$__FV_FM_CH.Max" = 200 >/dev/null 2>&1 || :
    fi
    "$__FV_FM_CH.Add" "$1" >/dev/null 2>&1 || :
}

# fv.fm._cmRows ARRAY — ARRAY = value, label, extra of each command, the newest
# first (empty before the first one)
fv.fm._cmRows() {
    local __fvm_n=$1 RESULT='' REPLY='' IFS=$' \t\n' __kk_return_silent=1
    local -n __fvm_cr=$__fvm_n
    __fvm_cr=()
    if [[ -n $__FV_FM_CH ]]; then "$__FV_FM_CH.List" "$__fvm_n" >/dev/null 2>&1 || :; fi
}

# fv.fm._hist STEP — Alt+P (1: older) / Alt+N (-1: newer): the command HI + STEP
# on the line; past the newest the line's own text (HD, kept when Alt+P first
# left it); past either end: nothing
fv.fm._hist() {
    local __fvm_i=$(( __FV_FM_HI + $1 )) RESULT='' REPLY='' IFS=$' \t\n' __kk_return_silent=1
    [[ -n $__FV_FM_CH ]] || return 0
    "$__FV_FM_CH.Count" >/dev/null 2>&1 || return 0
    if (( __fvm_i < -1 || __fvm_i >= RESULT )); then return 0; fi
    if (( __FV_FM_HI < 0 )); then fv.dialogs.getText "$__FV_FM_CMD"; __FV_FM_HD=$RESULT; fi
    __FV_FM_HI=$__fvm_i
    if (( __fvm_i < 0 )); then fv.fm._clSet "$__FV_FM_HD"
    elif "$__FV_FM_CH.Get" "$__fvm_i" >/dev/null 2>&1; then fv.fm._clSet "$RESULT"; fi
}

# fv.fm._run N — Enter with text: the text into the history, the line
# emptied; a lone `cd` (fv.fm._cdw) moves panel N (fv.fm._go: a folder that
# cannot be read is the message box; a plugin's `NAME:DATA`: fv.fm._goPlace),
# anything else runs (fv.fm._exec)
fv.fm._run() {
    local __fvm_t __fvm_d
    fv.dialogs.getText "$__FV_FM_CMD"
    __fvm_t=$RESULT __FV_FM_HI=-1
    fv.fm._cmAdd "$__fvm_t"
    fv.fm._clSet ''
    if fv.fm._cdw "$1" "$__fvm_t"; then
        __fvm_d=$REPLY   # (fv.fm._plName answers in REPLY too)
        if [[ -z $__fvm_d ]]; then return 0; fi
        if fv.fm._plName "$__fvm_d"; then fv.fm._goPlace "$1" "$__fvm_d" || :
        else fv.fm._go "$1" "$__fvm_d" || :; fi
        return 0
    fi
    fv.fm._base "$1"
    fv.fm._exec "$1" "$REPLY" "$__fvm_t"
}

# fv.fm._exec N DIR CMD [Q] — CMD run in DIR for panel N (the caller says which
# folder: _base for a typed line, D[N] for what names an entry) by fv.app.dosShell (§7.2:
# the terminal handed over, `bash -c CMD` in the foreground, Ctrl+C its
# own; fv.fm._shell); panel N's mini status shows `Exit status RC` (`Not
# run`: the folder is gone — the message box, nothing run — or dosShell
# refused) until the next key or press (ST, SN); both panels read again
# (fv.fm._reread: the focus and the marks kept by name, a folder gone: its
# nearest parent). The terminal not back (dosShell's 1): nothing more, the
# loops end
fv.fm._exec() {
    local __fvm_r=0
    if [[ -d $2 ]]; then
        # (before the command: a window closed while it runs does not lose the place)
        fv.fm._did "$1"
        # (the user's own PATH for the command: fv.fm.main's tpath.toolPath)
        if [[ -n $__FV_FM_UPT ]]; then PATH=$__FV_FM_UPT fv.fm._shell "$1" "$2" "$3" || __fvm_r=$?
        else fv.fm._shell "$1" "$2" "$3" || __fvm_r=$?; fi
    else fv.fm._cannot "$2"; __fvm_r=2; fi
    if (( __fvm_r == 1 )); then return 0; fi
    __FV_FM_ST='Not run' __FV_FM_SN=$1
    if (( ! __fvm_r )); then __FV_FM_ST="Exit status $FV_APP_SHELL_RC"; fi
    # (stage 12, a fourth word Q: `0` shows no status for status 0, `a` none at all)
    if [[ ${4-} == a || ( ${4-} == 0 && $FV_APP_SHELL_RC == 0 ) ]] && (( ! __fvm_r )); then __FV_FM_ST=''; fi
    fv.fm._reread 0
    fv.fm._reread 1
}
# fv.fm._shell N DIR CMD — fv.app.dosShell -C DIR -- CMD with the child's
# environment as kfm's caller gave it: KBOOL_HOME (kbool.sh's export) and an
# LC_CTYPE=C.UTF-8 that kk.localeDefault exported (LC_ALL and LANG empty)
# not exported for the call; PWD = OLD[N] for the call, so the child's
# OLDPWD is the panel's previous folder (cd sets it from PWD), unset when
# there is none. rc dosShell's
fv.fm._shell() {
    local __fvm_r=0 __fvm_h=0 __fvm_l=0 PWD=${__FV_FM_OLD[$1]-}
    local -x OLDPWD
    if [[ -z $PWD ]]; then unset PWD OLDPWD; fi
    if [[ ${KBOOL_HOME[@]@a} == *x* ]]; then __fvm_h=1; export -n KBOOL_HOME; fi
    if [[ ${LC_CTYPE[@]@a} == *x* && ${LC_CTYPE-} == C.UTF-8 && -z ${LC_ALL-}${LANG-} ]]; then __fvm_l=1; export -n LC_CTYPE; fi
    fv.app.dosShell -C "$2" -- "$3" || __fvm_r=$?
    fv.fm._ell   # (initVideo ran again: it decides the ASCII mode)
    if (( __fvm_h )); then export KBOOL_HOME; fi
    if (( __fvm_l )); then export LC_CTYPE; fi
    return "$__fvm_r"
}

# ---- F3 / F4 / Shift+F4 (stage 12, PLAN §7.4) ------------------------------------------
# fv.fm._tool TEXT — the caller's __fvm_tw = the words of TEXT (a $PAGER /
# $EDITOR value: split at blanks, no quote removal and no expansion, never
# eval'd; TEXT that is itself an executable file is one word, a path with
# blanks in it). rc 0 when the first word is a command that can run: a path
# (a `/` in it) an executable file, else found by `type -P` (no fork)
fv.fm._tool() {
    local IFS=$' \t\n'
    __fvm_tw=()
    if [[ -f $1 && -x $1 ]]; then __fvm_tw=("$1"); else read -r -d '' -a __fvm_tw <<< "$1" || :; fi
    if (( ! ${#__fvm_tw[@]} )); then return 1; fi
    if [[ ${__fvm_tw[0]} == */* ]]; then [[ -f ${__fvm_tw[0]} && -x ${__fvm_tw[0]} ]]
    else type -P -- "${__fvm_tw[0]}" >/dev/null; fi
}

# fv.fm._pgSplit TEXT — the caller's __fvm_tw = TEXT split at blanks, `"`
# switching quoting anywhere in a word and dropped (`""` alone: an empty word),
# everything else as it is: nothing is expanded or eval'd. rc 2: a `"` is not
# closed
fv.fm._pgSplit() {
    [[ ${LC_ALL[@]@a} == *r* ]] || local LC_ALL=C
    local __fvm_r=$1 __fvm_c __fvm_w='' __fvm_q=0 __fvm_s=0
    __fvm_tw=()
    while [[ -n $__fvm_r ]]; do
        if (( __fvm_q )); then __fvm_c=${__fvm_r%%'"'*}
        else __fvm_c=${__fvm_r%%[$' \t\n"']*}; fi
        if [[ -n $__fvm_c ]]; then
            __fvm_w+=$__fvm_c __fvm_s=1 __fvm_r=${__fvm_r:${#__fvm_c}}
            continue
        fi
        __fvm_c=${__fvm_r:0:1} __fvm_r=${__fvm_r:1}
        if [ "$__fvm_c" = '"' ]; then __fvm_q=$(( ! __fvm_q )) __fvm_s=1
        elif (( __fvm_s )); then __fvm_tw+=("$__fvm_w"); __fvm_w='' __fvm_s=0; fi
    done
    if (( __fvm_q )); then return 2; fi
    if (( __fvm_s )); then __fvm_tw+=("$__fvm_w"); fi
}

# fv.fm._pgm TEXT — the caller's __fvm_tw = the words of a program set in kfm
# (programs.*, PLAN §8.7). TEXT that is itself an executable file is one word,
# else fv.fm._pgSplit's. The first word is a command on PATH or an absolute
# path to an executable file: `/…`, on the Windows runtimes also `X:/…`,
# `X:\…` and `\\…`, and there its `\` become `/` (also in what is run). A
# relative path: not found, kfm and the panel may be in different folders.
# rc 0 it can run, 1 not found, 2 a `"` is not closed
fv.fm._pgm() {
    local __fvm_w __fvm_p __fvm_win='' __fvm_b='\'
    if [[ $OSTYPE == cygwin* || $OSTYPE == msys* ]]; then __fvm_win=1; fi
    __fvm_w=$1
    if [[ -n $__fvm_win ]]; then __fvm_w=${__fvm_w//"$__fvm_b"/'/'}; fi
    if [[ -f $__fvm_w && -x $__fvm_w ]]; then __fvm_tw=("$1")
    else fv.fm._pgSplit "$1" || return; fi
    if (( ! ${#__fvm_tw[@]} )); then return 1; fi
    __fvm_w=${__fvm_tw[0]} __fvm_p=${__fvm_tw[0]}
    if [[ -n $__fvm_win ]]; then __fvm_w=${__fvm_w//"$__fvm_b"/'/'}; fi
    if [[ $__fvm_w != */* ]]; then
        [[ -n $__fvm_w ]] && type -P -- "$__fvm_w" >/dev/null || return 1
        return 0
    fi
    if [[ $__fvm_p != /* ]] && ! [[ -n $__fvm_win && ( $__fvm_p == [ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz]:[/\\]* || $__fvm_p == "$__fvm_b$__fvm_b"* ) ]]; then return 1; fi
    [[ -f $__fvm_w && -x $__fvm_w ]] || return 1
    __fvm_tw[0]=$__fvm_w
}

# fv.fm._pgBad view|edit TEXT RC — the box for a program set in kfm that
# cannot run (RC: fv.fm._pgm's): the text, and the menu item where it is set
fv.fm._pgBad() {
    local __fvm_f='Cannot %s: %s was not found' REPLY
    if (( $3 == 2 )); then __fvm_f='Cannot %s: a " is not closed in %s'; fi
    fv.fm._nm "$2" 200
    fv.fm._msg "$__fvm_f (F9, Options, Viewer and editor)" "$1" "$REPLY"
}

# fv.fm._open MODE — F3 (view), F4 (edit) or Shift+F4 (new) in the active
# panel; the command is in the panel's folder (fv.fm._exec: dosShell, both
# panels read again, the focus and the marks kept; no status shown when the
# program ended with 0). The file name is ONE word `printf %q`-quoted into the
# `bash -c` text (never split again, never a glob), as `./NAME` when it
# starts with `-` or `+` (an option, vi's `+cmd`). view: `${PAGER:-less}`;
# nothing found: kbool's `bin/fvdlg --textbox NAME 0 0` (a separate process,
# fv.dlg is not loaded here: $KBOOL_HOME/bin, else PATH); a folder (or a link
# to one): entered (MC: F3 on a folder is a chdir); `..`, a device / pipe /
# socket: nothing; a link to nothing: a message box. edit:
# `${VISUAL:-${EDITOR:-vi}}`, a folder: nothing, none found: a message box.
# new: an input box for the name (empty, Cancel, `.`, `..` or a folder
# name with a trailing `/`: nothing), then the editor on it (it makes the file).
# A program set in kfm (PGV, PGE: not blanks only) goes before all of these,
# split by fv.fm._pgm; one that cannot run: a box, and never another program
# (edit and new: at once; view: for a file only, before any copy of it). In a
# plugin's panel view shows the plugin's copy (fv.fm._plView), in the panel's real folder
fv.fm._open() {
    local __fvm_an __fvm_e __fvm_a __fvm_c __fvm_d __fvm_t __fvm_ok=0 fmnew_name='' __fvm_vw='' __fvm_pg __fvm_pr=0
    local -a __fvm_tw=() __fvml_fn=() __fvml_du=() __fvm_tg=()
    fv.fm._act
    if [[ -z $__fvm_an ]]; then return 0; fi
    __fvm_d=${__FV_FM_D[__fvm_an]}
    local -n __fvm_or=__FMFV_${__fvm_an}_ord __fvm_nm=__FMFV_${__fvm_an}_name __fvm_kd=__FMFV_${__fvm_an}_kind __fvm_ld=__FMFV_${__fvm_an}_ld
    if [ "$1" = view ]; then __fvm_pg=$__FV_FM_PGV __fvm_t=${PAGER:-less}; else __fvm_pg=$__FV_FM_PGE __fvm_t=${VISUAL:-${EDITOR:-vi}}; fi
    if [[ $__fvm_pg == *[!$' \t\n']* ]]; then
        fv.fm._pgm "$__fvm_pg" || __fvm_pr=$?
        if (( ! __fvm_pr )); then __fvm_ok=1
        elif ! [ "$1" = view ]; then fv.fm._pgBad edit "$__fvm_pg" "$__fvm_pr"; return 0; fi
    elif fv.fm._tool "$__fvm_t"; then __fvm_ok=1
    elif ! [ "$1" = view ]; then
        fv.fm._msg 'Cannot edit: %s was not found (set $VISUAL or $EDITOR)' "${__fvm_tw[0]:-$__fvm_t}"
        return 0
    fi
    if [ "$1" = new ]; then
        fv.fm._input 'New file' '~F~ile name' fmnew_name || return 0
        __fvm_a=$fmnew_name
        if ! [ "$RESULT" = cmOK ] || [[ -z $__fvm_a || $__fvm_a == */ || ${__fvm_a##*/} == . || ${__fvm_a##*/} == .. ]]; then return 0; fi
    else
        fv.fm._pull "$__fvm_an"
        __fvm_e=${__fvm_or[${__FV_FM_FOC[$__fvm_an]:-0}]-}
        if [[ -z $__fvm_e ]] || fv.fm._isUp "$__fvm_an" "$__fvm_e"; then return 0; fi
        if [ "${__fvm_kd[__fvm_e]-}" = d ] || [ "${__fvm_ld[__fvm_e]-}" = 1 ]; then
            if [ "$1" = view ]; then fv.fm._enter "$__fvm_an" 0; fi
            return 0
        elif [[ -n ${__FV_FM_PL[__fvm_an]-} ]] && [ "$1" = view ]; then
            if [[ ${__fvm_kd[__fvm_e]-} != [fl] ]]; then return 0; fi
            if (( __fvm_pr )) && [ "${__fvm_kd[__fvm_e]}" = f ]; then fv.fm._pgBad view "$__fvm_pg" "$__fvm_pr"; return 0; fi
            fv.fm._plView "$__fvm_an" "${__fvm_nm[__fvm_e]}" "${__fvm_kd[__fvm_e]}" || return 0
            __fvm_a=$REPLY __fvm_vw=${REPLY%/*}
            fv.fm._base "$__fvm_an"
            __fvm_d=$REPLY
        elif [ "${__fvm_ld[__fvm_e]-}" = 2 ]; then
            fv.fm._msg 'Cannot open %s: the link points to nothing' "${__fvm_nm[__fvm_e]}"
            return 0
        elif ! [ "${__fvm_kd[__fvm_e]-}" = f ] && ! [ "${__fvm_kd[__fvm_e]-}" = l ]; then return 0; fi
        if [[ -z $__fvm_vw ]]; then
            if (( __fvm_pr )); then fv.fm._pgBad view "$__fvm_pg" "$__fvm_pr"; return 0; fi
            __fvm_a=${__fvm_nm[__fvm_e]} __fvm_tg=("$__fvm_e")
            # (a name longer than the runtime's: a copy is shown, "names longer than the runtime's" in fv.fm.copy.sh)
            fv.fm._lgNames "$__fvm_an" __fvm_tg
            if (( ! ${#__fvm_tg[@]} )); then return 0; fi
            if [[ -n ${__fvml_fn[__fvm_e]-} ]]; then
                if ! [ "$1" = view ]; then
                    fv.fm._nm "${__fvml_fn[__fvm_e]}" 300
                    fv.fm._msg 'Cannot edit %s: %s' "$REPLY" "$__FV_FM_LONGNM. Shift+F6 gives it a shorter one"
                    return 0
                fi
                fv.fm._lgView "${__FV_FM_D[__fvm_an]}" "${__fvml_fn[__fvm_e]}" || return 0
                __fvm_a=$REPLY __fvm_vw=${REPLY%/*}
            fi
        fi
    fi
    if [[ $__fvm_a == [-+]* ]]; then __fvm_a=./$__fvm_a; fi
    if (( __fvm_ok )); then
        printf -v __fvm_c '%q ' "${__fvm_tw[@]}" "$__fvm_a"
        fv.fm._exec "$__fvm_an" "$__fvm_d" "$__fvm_c" 0
        if [[ -n $__fvm_vw ]]; then tjob.tool /dev/null rm -rf -- "$__fvm_vw" || :; fi
        return 0
    fi
    if [[ -f ${KBOOL_HOME-}/bin/fvdlg ]]; then __fvm_tw=("${BASH:-bash}" "$KBOOL_HOME/bin/fvdlg")
    elif type -P -- fvdlg > /dev/null; then __fvm_tw=(fvdlg)
    else fv.fm._msg '%s' 'Cannot view: no pager ($PAGER, less) and no fvdlg found'; __fvm_tw=(); fi
    if (( ${#__fvm_tw[@]} )); then
        printf -v __fvm_c '%q ' "${__fvm_tw[@]}" --textbox "$__fvm_a" 0 0
        fv.fm._exec "$__fvm_an" "$__fvm_d" "$__fvm_c" a
    fi
    if [[ -n $__fvm_vw ]]; then tjob.tool /dev/null rm -rf -- "$__fvm_vw" || :; fi
}
