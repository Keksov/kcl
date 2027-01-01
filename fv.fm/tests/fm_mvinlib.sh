#!/usr/bin/env bash
# fm_mvinlib.sh - what 083_PluginMoveIn.sh and 084_PluginMoveInFault.sh share: F6 from a folder into the panel of the
# tests' plugin (fm_tstplug.sh). Not a test file. Sourced after fm_cplib.sh.

eval "t_ask_$(declare -f fv.fm._ask)"
fv.fm._ask() { printf '%s=%s=%s|' "$1" "$2" "${3-}" >> "$TMP/ask"; t_ask_fv.fm._ask "$@"; }
eval "t_ch_$(declare -f mk_fx)"
mk_fx() { t_ch_mk_fx; echo zip > "$D2/a.zip"; echo in > "$D2/zq_sub/in"; echo d > "$D2/zq_sub/d"; eval "${FX_DO-}"; }
# pt STEP... - the plugin at x in panel 0, its file a.zip of the folder in panel 1, which is active, two marked there; AS the questions;
# MK the marks there at the end; CALLS without the opening and the end
OPN='Open1 x|Src1|Read1 x|Title1 x|'
mks() { local k; local -n __rm=__FMFV_1_marks; for k in "${!__rm[@]}"; do if [[ ${__rm[$k]} == 1 ]]; then printf '%s\n' "$k"; fi; done | LC_ALL=C sort | LC_ALL=C tr '\n' ' ' > "$TMP/row"; }
pt() {
    rm -f -- "$TMP/ask" "$TMP/row"
    go "${PO[0]}" 'run T_SRC=$D2/a.zip T_PUT_RC=0' "${PO[@]:1}" "${PRE_[@]}" "$@" 'run mks'
    rd AS "$TMP/ask"; rd MK "$TMP/row"
    CALLS=${CALLS#"$OPN"} CALLS=${CALLS%'Close1|'} CALLS=${CALLS//"$D2"/@}
}
PRE_=('key kbTab' 'run fv.fm._focus 1 zq_other' 'key kbIns' 'run fv.fm._focus 1 zq_sub' 'key kbIns')
Y='key kbChar y' CI='Can1 movein x|' PUT='Can1 movein x|Put1 x @ zq_sub|zq_other' AGAIN='Src1|Read1 x|Title1 x|'
ALL='a.zip=zip zq_other=other zq_sub/ zq_sub/d=d zq_sub/in=in'
F6_=('key kbF6' "$ENTER" "$W") F6E=('key kbF6' "$ENTER" "$W" "$ESC" "$W")
NOW='it is in the archive now; '
# pd CODE - a step: what `Put` does
pd() { printf 'run T_PUT_DO=%q' "$1"; }
