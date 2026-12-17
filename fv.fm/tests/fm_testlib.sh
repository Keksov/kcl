#!/usr/bin/env bash
# fm_testlib.sh — what the fv.fm test files share. Not a test file (the
# ktests runner picks up NNN_*.sh only). It reuses fv.app's test lib (and so
# fv.menus' and fv.views': fvw_errcheck, fvw_forks, the scripted terminal
# fva_events) and fv.video's VT model (fvv_vt.sh), and adds (stage 2; stage 3
# grows it: the fixture builder, the manifest, the jail, the slow-cp shim):
#
#   fm_init NAME "$@"     ktest init + fv.fm (KBOOL_IMAGE=off exported, as
#                         fvdlg_testlib's: no image in the real cache, no
#                         background writer) + $FVW_TMP; the file's stderr is
#                         captured as in fvw_init: anything on it fails one
#                         test at exit. FM_UNIT, FM_KBOOL, FM_CMD (bin/kfm)
#   fm_mk DIR NAME...     the fixture folder DIR (under $FVW_TMP only) with
#                         an empty file per NAME; a NAME ending in / is a
#                         folder. DIR is made empty first
#   fm_keys FILE KEY...   the bytes a terminal sends for KEY (tab f1 … f10
#                         altx ctrlc down pgdn enter, or raw:BYTES) into FILE
#   fm_run [VAR=V...] -- ARG...
#                         fv.fm.main --fv-headless --fv-out $FVW_TMP/fm.out
#                         ARG... in this shell (the VARs set for the call);
#                         FM_RC, FM_NCC (__FV_FM_NCC), FM_ERR (its stderr);
#                         then fm_screen of the frames (80x24 unless an ARG
#                         --fv-size WxH says another)
#   fm_cmd [VAR=V...] -- ARG...
#                         bin/kfm ARG... in a child (env VAR=V... first,
#                         stdin /dev/null); FM_RC, FM_OUT, FM_ERR (the bytes)
#   fm_screen FILE W H    the frames in FILE through the VT model: FM_SCR the
#                         rows ('|' after each), FM_ROW[y] row y, FM_GRID the
#                         grid with attributes (vt_grid), FM_FRAMES the bytes;
#                         FM_VT = the model's error ('' when it read them all)
#   fm_left Y / fm_right Y
#                         REPLY = the inside of the left / right panel's row Y
#                         (80 columns: cells 2-38 / 42-78, after the blank TListViewer leads a
#                         row with), blanks trimmed at
#                         the end

FM_TESTS_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$FM_TESTS_DIR/../../fv.app/tests/fva_testlib.sh"
source "$FM_TESTS_DIR/../../fv.video/tests/fvv_vt.sh"

fm_init() {
    local name=$1
    shift
    export KBOOL_IMAGE=off
    source "$FM_TESTS_DIR/../fv.fm.sh"
    kt_test_init "$name" "$FM_TESTS_DIR" "$@"
    FVW_TMP="$(cd "$(kt_fixture_tmpdir)" && pwd)"
    FVW_ERR=$FVW_TMP/stderr.txt
    exec {FVW_ERRFD}>&2 2>"$FVW_ERR"
    local t
    t=$(trap -p EXIT)
    eval "set -- $t"
    trap "fvw_errcheck; ${3-}" EXIT
    FM_UNIT="$(cd "$FM_TESTS_DIR/.." && pwd)/fv.fm.sh"
    FM_KBOOL="$(cd "$FM_TESTS_DIR/../../.." && pwd)/kbool.sh"
    FM_CMD="$(cd "$FM_TESTS_DIR/../../.." && pwd)/bin/kfm"
}

fm_mk() {
    local d=$1 n
    shift
    if [[ $d != "$FVW_TMP"/* ]]; then echo "fm_mk: $d is not under \$FVW_TMP" >&2; return 2; fi
    rm -rf -- "$d"
    mkdir -p -- "$d" || return
    for n; do
        if [[ $n == */ ]]; then mkdir -p -- "$d/$n" || return
        else : > "$d/$n" || return; fi
    done
}

fm_keys() {
    local f=$1 k s=''
    shift
    for k; do
        case $k in
            tab) s+=$'\t' ;;
            enter) s+=$'\r' ;;
            ctrlc) s+=$'\x03' ;;
            altx) s+=$'\ex' ;;
            down) s+=$'\e[B' ;;
            pgdn) s+=$'\e[6~' ;;
            f1) s+=$'\eOP' ;;
            f2) s+=$'\eOQ' ;;
            f3) s+=$'\eOR' ;;
            f4) s+=$'\eOS' ;;
            f5) s+=$'\e[15~' ;;
            f6) s+=$'\e[17~' ;;
            f7) s+=$'\e[18~' ;;
            f8) s+=$'\e[19~' ;;
            f9) s+=$'\e[20~' ;;
            f10) s+=$'\e[21~' ;;
            raw:*) s+=${k#raw:} ;;
            *) echo "fm_keys: unknown key $k" >&2; return 2 ;;
        esac
    done
    printf '%s' "$s" > "$f"
}

FM_RC='' FM_NCC='' FM_ERR='' FM_OUT='' FM_SCR='' FM_GRID='' FM_FRAMES='' FM_VT=''
FM_ROW=()
fm_screen() {
    local s='' y x r
    FM_FRAMES=''
    { IFS= read -r -d '' FM_FRAMES || :; } < "$1"
    vt_init "$2" "$3"
    FM_VT=''
    vt_feed "$FM_FRAMES" || FM_VT=$VT_ERR
    FM_SCR='' FM_ROW=()
    for (( y = 0; y < $3; y++ )); do
        r=''
        for (( x = 0; x < $2; x++ )); do r+=${VT_C[y * $2 + x]}; done
        FM_ROW[y]=$r FM_SCR+="$r|"
    done
    vt_grid
    FM_GRID=$VT_GRID
}

fm_run() {
    local -a env=() args=()
    local w=80 h=24 a prev='' v
    while (( $# )) && [ "$1" != -- ]; do env+=("$1"); shift; done
    shift
    for a; do
        if [ "$prev" = --fv-size ]; then w=${a%x*} h=${a#*x}; fi
        prev=$a
    done
    rm -f "$FVW_TMP/fm.out"
    (
        # (a subshell: the VARs and the call's globals go with it; the
        # results come back through files)
        for v in "${env[@]}"; do export "${v%%=*}=${v#*=}"; done
        fv.fm.main --fv-headless --fv-out "$FVW_TMP/fm.out" "$@" 2>"$FVW_TMP/fm.err"
        r=$?
        printf '%s %s\n' "$r" "$__FV_FM_NCC" > "$FVW_TMP/fm.rc"
    )
    FM_RC='' FM_NCC='' FM_ERR=''
    { read -r FM_RC FM_NCC || :; } < "$FVW_TMP/fm.rc"
    { IFS= read -r -d '' FM_ERR || :; } < "$FVW_TMP/fm.err"
    if [[ -f $FVW_TMP/fm.out ]]; then fm_screen "$FVW_TMP/fm.out" "$w" "$h"; else FM_SCR='' FM_ROW=() FM_GRID='' FM_FRAMES=''; fi
}

fm_cmd() {
    local -a env=()
    while (( $# )) && [ "$1" != -- ]; do env+=("$1"); shift; done
    shift
    env ${env[@]+"${env[@]}"} "$BASH" "$FM_CMD" "$@" </dev/null >"$FVW_TMP/c.out" 2>"$FVW_TMP/c.err"
    FM_RC=$?
    FM_OUT='' FM_ERR=''
    { IFS= read -r -d '' FM_OUT || :; } < "$FVW_TMP/c.out"
    { IFS= read -r -d '' FM_ERR || :; } < "$FVW_TMP/c.err"
}

fm_left() { REPLY=${FM_ROW[$1]:2:37}; REPLY=${REPLY%"${REPLY##*[! ]}"}; }
fm_right() { REPLY=${FM_ROW[$1]:42:37}; REPLY=${REPLY%"${REPLY##*[! ]}"}; }
