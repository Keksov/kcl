#!/usr/bin/env bash
# fm_pluglib.sh - what 051_PluginState.sh and 052_PluginNoGate.sh share: a
# panel put into a plugin's state by hand (no plugin exists yet; stage P1a) and
# the state written down. Not a test file. Sourced after fm_steplib.sh.

FX=$TMP/fx P=$TMP/fx/base D2=$TMP/fx/other
PLN=tst
# (a panel's folder is /dev/null/NAME: without a name it would be /dev/null)
if [[ -z $PLN ]]; then echo 'fm_pluglib: the plugin has no name' >&2; exit 1; fi

# mk_fx — the fixture anew: the base folder (a folder with a file, a program
# that writes, a text) and another folder
mk_fx() {
    if [[ -z $TMP || $FX != "$TMP"/* ]]; then echo 'mk_fx: no folder' >&2; exit 1; fi
    rm -rf -- "$FX"
    fmt_tree "$P" d:zq_dir f:zq_dir/zq_inner=inner f:zq_notes=notes \
        "x:zq_run.sh=#!/usr/bin/env bash"$'\n'"printf ran > by_run"$'\n' >/dev/null
    fmt_tree "$D2" f:zq_other=other d:zq_sub >/dev/null
}

# plug N [TITLE [BASE]] — panel N shows the plugin tst at the place x: entries
# with the names of real files and folders of the base folder, `..` at the end
plug() {
    local n=$1 i
    local -n __pn=__FMFV_${n}_name __pk=__FMFV_${n}_kind __ps=__FMFV_${n}_size __pt=__FMFV_${n}_mtime __pm=__FMFV_${n}_mode \
        __pl=__FMFV_${n}_ld __pfs=__FMFV_${n}_fsz __pfd=__FMFV_${n}_fdt __pfn=__FMFV_${n}_fnm __pds=__FMFV_${n}_dsz \
        __pmk=__FMFV_${n}_mk __pma=__FMFV_${n}_marks
    __pn=(zq_dir zq_notes zq_run.sh ..)
    __pk=(d f f d)
    __ps=(4096 5 40 4096)
    __pt=(1700000000 1700000000 1700000000 1700000000)
    __pm=(755 644 755 755)
    __pl=() __pfs=() __pfd=() __pfn=() __pds=() __pmk=() __pma=()
    __FV_FM_UP[n]=3 __FV_FM_INC[n]=0 __FV_FM_LZ[n]=0 __FV_FM_LZK[n]='' __FV_FM_LZS[n]=0 __FV_FM_LNG[n]=1
    __FV_FM_FOLD[n]=0 __FV_FM_KK[n]=''
    __FV_FM_PL[n]=$PLN __FV_FM_PO[n]=obj$n __FV_FM_PD[n]=x __FV_FM_PT[n]=${2-Test: x} __FV_FM_BASE[n]=${3-$P}
    __FV_FM_D[n]=/dev/null/$PLN
    printf -v "__FMFV_${n}_dir" '%s' "/dev/null/$PLN"
    __FV_FM_FOC[n]=0 __FV_FM_TOP[n]=0 __FV_FM_RCD[n]=''
    fv.fm._view "$n"
    fv.fm._push "$n"
}

# dump NAME — a step's: both panels' variables of the state, what "places"
# knows, the folder, its second one, the panel's Dir, the window's title, OLD,
# the focus, the rows and the marks
dump() {
    local n v r=${RESULT-} y=${REPLY-}
    for n in 0 1; do
        local -n __pd=${__FV_FM_P[n]}_data __pw=${__FV_FM_W[n]}_data __pdn=__FMFV_${n}_dn __pma=__FMFV_${n}_marks
        v=__FMFV_${n}_dir
        printf '%s\0' "${__FV_FM_PL[n]}" "${__FV_FM_PO[n]}" "${__FV_FM_PD[n]}" "${__FV_FM_PT[n]}" "${__FV_FM_BASE[n]}" \
            "${__FV_FM_D[n]}" "${!v}" "${__pd[Dir]}" "${__pw[Title]}" "${__FV_FM_OLD[n]}" "${__pd[Focused]}" \
            "${__pdn[*]}" "${!__pma[*]}" "${__FV_FM_RCW[n]}|${__FV_FM_RCD[n]}|${__FV_FM_RCP[n]}|${__FV_FM_RCE[n]}|${__FV_FM_RCK[n]}"
    done > "$TMP/d.$1"
    RESULT=$r REPLY=$y
}
# loadd NAME — A0[] A1[]: panel 0's and 1's values in dump's order, named
# by the indexes below
I_PL=0 I_PO=1 I_PD=2 I_PT=3 I_BASE=4 I_D=5 I_DIR=6 I_PDIR=7 I_TITLE=8 I_OLD=9 I_FOC=10 I_ROWS=11 I_MARKS=12 I_RC=13
loadd() {
    local -a a=()
    mapfile -d '' -t a < "$TMP/d.$1" 2>/dev/null || :
    A0=("${a[@]:0:14}") A1=("${a[@]:14:14}")
}
# five A0|A1 — REPLY = the five variables of the state, `|` between them
five() {
    local -n __pa=$1
    REPLY="${__pa[I_PL]-?}|${__pa[I_PO]-?}|${__pa[I_PD]-?}|${__pa[I_PT]-?}|${__pa[I_BASE]-?}"
}
