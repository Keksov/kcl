#!/usr/bin/env bash
# fm_navlib.sh — what the navigation tests (011_Nav, 012_NavKeys) share, on top
# of fm_testlib.sh. Not a test file. Source it after fm_init, then call
# fmn_init (it wraps the unit's functions in this shell: a test run through
# fm_run, mutants.sh included, sees the wrappers around whichever unit
# fm_init loaded).
#
#   HK[KEY]     code eval'd in the running kfm's application each time the key
#               KEY (kbF2 … kbF8: posts a command nothing handles) is
#               taken, before the application sees it; a hook that must run
#               once clears itself (HK[kbF2]=''). The code runs in fm_run's
#               subshell: results come back through files
#   dump FILE   (a hook's tool) the model's state into FILE, NUL-separated:
#               D0 D1 FOC0 FOC1 TOP0 TOP1 MK0 MK1 MA0 MA1 SORT0 SORT1 REV0
#               REV1 HID0 HID1 MODE0 MODE1 NAME0 NAME1 DF0 DF1 (MK the mirror's rows,
#               MA the marked names, NAME the focused name, comma-joined);
#               getd FILE reads it into DUMP[]
#   INJ[NAME]   "KIND LD": after the listing is read, entry NAME gets this
#               kind (d f l o) and _ld (1 a link to a folder, 2 to nothing,
#               '-' none): the links this runtime cannot make
#   NOREAD      a folder fv.fm._read refuses (rc 1: entriesBegin failing)
#   SNAP        a path: the first time a modal box (a message box, the drive
#               dialog, the history list) waits for a key the frames so far are copied to
#               SNAP.N (N = 1, 2 …); nsnap counts them, boxtext N renders one
#   POST        code eval'd after fv.fm._panels (before the first paint)
#   go KEYS...  fm_keys + F10, a run on the folders DIRS[0] DIRS[1] with the
#               options RUNENV (VAR=V …)
#   lnames / rnames [N]   REPLY = the names of the left / right panel's item
#               rows, '|' after each, blank rows left out
#   mini0 / mini1  REPLY = the focused name in the left / right mini status
#   ttl0 / ttl1 REPLY = the window title with the frame and blanks removed
#               (a long one is cut from the left: compare a suffix)
#   boxtext N   REPLY = the text of snapshot N's message box, blanks removed
#   FMN_OPEN    set before fmn_init: F3 / F4 / Shift+F4 do their work (018); else fv.fm._open is
#               a no-op (011-017 take F3 / F4 as hook keys)

declare -gA HK=() INJ=()
NOREAD='' SNAP='' POST='' RUNENV=() DIRS=()
DUMP=()

fmn_init() {
    # (stage 12: F3 / F4 view and edit the focused file; the tests that use those keys as hooks
    # keep the old behaviour - nothing handles them - unless FMN_OPEN is set before fmn_init)
    if [[ -z ${FMN_OPEN-} ]]; then fv.fm._open() { :; }; fi
    eval "fmn_ae_$(declare -f fv.fm._appEvent)"
    fv.fm._appEvent() {
        if [[ ${FV_EV_WHAT-} == evKeyDown && -n ${HK[${FV_EV_KEY-}]-} ]]; then
            local fmn_c=${HK[$FV_EV_KEY]}
            eval "$fmn_c"
        fi
        fmn_ae_fv.fm._appEvent "$@"
    }
    eval "fmn_rd_$(declare -f fv.fm._read)"
    fv.fm._read() {
        if [[ -n $NOREAD && $2 == "$NOREAD" && ${3-} != 0 ]]; then return 1; fi
        fmn_rd_fv.fm._read "$@" || return
        local -n fmn_nm=__FMFV_${1}_name fmn_kd=__FMFV_${1}_kind fmn_ld=__FMFV_${1}_ld
        local fmn_i fmn_v
        for fmn_i in "${!fmn_nm[@]}"; do
            [[ -n ${INJ[${fmn_nm[fmn_i]}]+x} ]] || continue
            fmn_v=${INJ[${fmn_nm[fmn_i]}]}
            fmn_kd[fmn_i]=${fmn_v% *}
            if [[ ${fmn_v#* } == - ]]; then unset 'fmn_ld[fmn_i]'; else fmn_ld[fmn_i]=${fmn_v#* }; fi
        done
    }
    eval "fmn_pn_$(declare -f fv.fm._panels)"
    fv.fm._panels() { fmn_pn_fv.fm._panels "$@" || return; if [[ -n $POST ]]; then eval "$POST"; fi; }
    eval "fmn_ge_$(declare -f fv.drivers.getEvent)"
    fv.drivers.getEvent() {
        if [[ -n $SNAP && ( ${__FV_VW_TOPVIEW-} == *__fvmsgbox* || ${__FV_VW_TOPVIEW-} == *__fvfmdrive* || ${__FV_VW_TOPVIEW-} == *fvfmhist* ) ]]; then
            if [[ $__FV_VW_TOPVIEW != "${fmn_seen-}" ]]; then
                fmn_seen=$__FV_VW_TOPVIEW fmn_n=$(( ${fmn_n:-0} + 1 ))
                cp -- "$FVW_TMP/fm.out" "$SNAP.$fmn_n"
            fi
        else fmn_seen=''; fi
        fmn_ge_fv.drivers.getEvent "$@"
    }
}

dump() {
    local IFS=, k a0='' a1='' m0 m1 f0 f1
    fv.fm._pull 0
    fv.fm._pull 1
    for k in "${!__FMFV_0_marks[@]}"; do if [[ ${__FMFV_0_marks[$k]} == 1 ]]; then a0+=${a0:+,}$k; fi; done
    for k in "${!__FMFV_1_marks[@]}"; do if [[ ${__FMFV_1_marks[$k]} == 1 ]]; then a1+=${a1:+,}$k; fi; done
    m0="${!__FMFV_0_mk[*]}" m1="${!__FMFV_1_mk[*]}"
    f0=${__FMFV_0_dn[${__FV_FM_FOC[0]}]-} f1=${__FMFV_1_dn[${__FV_FM_FOC[1]}]-}
    printf '%s\0' "${__FV_FM_D[0]}" "${__FV_FM_D[1]}" "${__FV_FM_FOC[0]}" "${__FV_FM_FOC[1]}" "${__FV_FM_TOP[0]}" "${__FV_FM_TOP[1]}" \
        "$m0" "$m1" "$a0" "$a1" "${__FV_FM_SORT[0]}" "${__FV_FM_SORT[1]}" "${__FV_FM_REV[0]}" "${__FV_FM_REV[1]}" \
        "${__FV_FM_HID[0]}" "${__FV_FM_HID[1]}" "${__FV_FM_MODE[0]}" "${__FV_FM_MODE[1]}" "$f0" "$f1" \
        "${__FV_FM_DF[0]}" "${__FV_FM_DF[1]}" > "$1"
}
getd() { DUMP=(); mapfile -d '' -t DUMP < "$1" 2>/dev/null || :; }

go() {
    fm_keys "$FVW_TMP/k.keys" "$@" f10 || return
    rm -f -- "$FVW_TMP"/snap.*
    fm_run HOME=/nonexistent "${RUNENV[@]}" -- --fv-keys "$FVW_TMP/k.keys" "${DIRS[@]}"
}

nsnap() {
    local f
    REPLY=0
    for f in "$FVW_TMP"/snap.*; do if [[ -e $f ]]; then REPLY=$(( REPLY + 1 )); fi; done
}

lnames() {
    local i s=''
    for (( i = 1; i <= ${1:-17}; i++ )); do fm_left "$i"; if [[ -n $REPLY ]]; then s+=$REPLY'|'; fi; done
    REPLY=$s
}
rnames() {
    local i s=''
    for (( i = 1; i <= ${1:-17}; i++ )); do fm_right "$i"; if [[ -n $REPLY ]]; then s+=$REPLY'|'; fi; done
    REPLY=$s
}
mini0() { REPLY=${FM_ROW[20]:1:38}; REPLY=${REPLY%% *}; }
mini1() { REPLY=${FM_ROW[20]:41:38}; REPLY=${REPLY%% *}; }
ttl0() { REPLY=${FM_ROW[0]:0:40}; REPLY=${REPLY//[═─╔╗┌┐ ]/}; }
ttl1() { REPLY=${FM_ROW[0]:40:40}; REPLY=${REPLY//[═─╔╗┌┐ ]/}; }

# boxtext N — REPLY = snapshot N's box text rows (8-11 at 80x24, the 64-wide
# box (columns 8-71, frame included), blanks removed, joined; the caller's screen
# (FM_ROW, FM_GRID) kept
boxtext() {
    local -a sv=("${FM_ROW[@]}")
    local sg=$FM_GRID y t=''
    fm_screen "$FVW_TMP/snap.$1" 80 24
    for y in 8 9 10 11; do t+=${FM_ROW[y]:9:62}; done
    FM_ROW=("${sv[@]}") FM_GRID=$sg
    REPLY=${t//[ ║]/}
}
