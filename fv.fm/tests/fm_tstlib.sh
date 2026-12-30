#!/usr/bin/env bash
# fm_tstlib.sh - what 053_Plugin.sh and 054_PluginOut.sh share: the test plugin
# (fm_tstplug.sh) put into the registry, and the steps that open it and write
# down what is there. Not a test file. Sourced after fm_pluglib.sh.

mk_fx
TU=$FM_TESTS_DIR/fm_tstplug.sh
__FV_FM_PLU[tst]=$TU __FV_FM_PLC[tst]=TTstPlugin
TLOG=$TMP/calls
# (L and R are not the base folder P: what takes the panel's own path is told apart)
L=$D2 R=$D2

# po N NAME DATA [ENTRY] — a step's: the panel given to the plugin; the status
# into $TMP/rc
po() {
    local r=0 keep=${RESULT-}
    fv.fm._plOpen "$@" || r=$?
    printf '%s' "$r" >> "$TMP/rc"
    RESULT=$keep
}
# plo NAME — a step's: the open objects, `K:NAME ` each, by K
plo() {
    local k s=''
    local -a a=()
    for k in ${__FV_FM_PLO[@]+"${!__FV_FM_PLO[@]}"}; do a[${k##*fmplug}]=${__FV_FM_PLO[$k]}; done
    for k in "${!a[@]}"; do s+="$k:${a[k]} "; done
    printf '%s' "$s" > "$TMP/plo.$1"
}
# all NAME — a step's: all that both panels hold
all() {
    local n s
    dump "$1"
    {
        for n in 0 1; do
            for s in name kind size mtime mode ld ord dn mk marks; do declare -p "__FMFV_${n}_$s"; done
        done
        declare -p __FV_FM_LZ __FV_FM_LZK __FV_FM_LZS __FV_FM_LNG __FV_FM_INC __FV_FM_FOLD __FV_FM_KK __FV_FM_UP \
            __FV_FM_PL __FV_FM_PO __FV_FM_PD __FV_FM_PT __FV_FM_BASE __FV_FM_D __FV_FM_OLD
    } > "$TMP/v.$1" 2>&1
}
# same_all A B — rc 0: two `all` are the same, and there
same_all() { [[ -s $TMP/v.$1 && -s $TMP/d.$1 ]] && cmp -s "$TMP/v.$1" "$TMP/v.$2" && cmp -s "$TMP/d.$1" "$TMP/d.$2"; }
# rd VAR FILE — VAR = the file's text, '' when there is none
rd() { local __t=''; { IFS= read -r -d '' __t < "$2" || :; } 2>/dev/null; printf -v "$1" '%s' "$__t"; }
# runp STEP... — run with a fresh log of calls; CALLS, RCS the statuses of po
runp() {
    rm -f -- "$TLOG" "$TMP/rc" "$TMP"/plo.* "$TMP"/v.* "$TMP"/d.* "$TMP"/c.* "$TMP"/q.*
    run "$@"
    rd CALLS "$TLOG"
    rd RCS "$TMP/rc"
}
# (as 051_PluginState.sh has them)
# focused A0|A1 — REPLY = the focused row's name
focused() {
    local -n __pa=$1
    local -a r
    IFS=' ' read -r -a r <<< "${__pa[I_ROWS]}"
    REPLY=${r[__pa[I_FOC]]-}
}
is_files() { five "$1"; [[ $REPLY == '||||' ]]; }
