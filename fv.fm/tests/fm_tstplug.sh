#!/usr/bin/env bash
# fm_tstplug.sh - the plugin of 053_Plugin.sh and 054_PluginOut.sh: a unit of
# its own, without fv.fm (a mutant's copy of kfm's unit is loaded from another
# folder), which kfm brings by kk.uses at the first use. Not a test file.
# Every call is written to $TLOG as `Member<K> ARG|`, K the object's number.
# Knobs (unset: as said):
#   T_OPEN_RC 0, T_OPEN_WHY none, T_PLACE '' (the place), T_BASE '' (the base)
#   T_READ_RC 0, T_READ_WHY none, T_LIST tst_files (PREFIX: fills the arrays)
#   T_TITLE_RC 0, T_TITLE_WHY none, T_TITLE `Tst PLACE`
#   T_OPEN_DO, T_READ_DO, T_TITLE_DO, T_CLOSE_DO, T_PICK_DO: run by the member
kk.unit fm_tstplug || return $__kk_unit_rc
kk.uses kklass_pascal || return

class TTstPlugin : TFmPlugin
    public
        nofields override func Open
        nofields override func Read
        nofields override func Title
        nofields override proc Close
        nofields override proc Pick
end
# tst_log MEMBER OBJECT [ARG]
tst_log() { if [[ -n ${TLOG-} ]]; then printf '%s%s%s|' "$1" "${2##*fmplug}" "${3+ $3}" >> "$TLOG"; fi; }
# (the entries are named like real files of the base folder of the fixture)
tst_files() {
    eval "${1}_name=(zq_dir zq_notes zq_run.sh) ${1}_kind=(d f f) ${1}_size=(4096 5 40)
        ${1}_mtime=(1700000000 1700000001 1700000002) ${1}_mode=(755 644 755) ${1}_ld=()"
}
TTstPlugin.Open() {
    tst_log Open "$this" "${1-}"
    eval "${T_OPEN_DO-}"
    if (( ${T_OPEN_RC-0} )); then
        if [[ -n ${T_OPEN_WHY-} ]]; then kk._return "$T_OPEN_WHY"; fi
        return "$T_OPEN_RC"
    fi
    REPLY=${T_BASE-}
    kk._return "${T_PLACE-}"
}
TTstPlugin.Read() {
    tst_log Read "$this" "$1"
    eval "${T_READ_DO-}"
    if (( ${T_READ_RC-0} )); then
        if [[ -n ${T_READ_WHY-} ]]; then kk._return "$T_READ_WHY"; fi
        return "$T_READ_RC"
    fi
    "${T_LIST:-tst_files}" "$2"
}
TTstPlugin.Title() {
    tst_log Title "$this" "$1"
    eval "${T_TITLE_DO-}"
    if (( ${T_TITLE_RC-0} )); then
        if [[ -n ${T_TITLE_WHY-} ]]; then kk._return "$T_TITLE_WHY"; fi
        return "$T_TITLE_RC"
    fi
    kk._return "${T_TITLE-Tst $1}"
}
TTstPlugin.Close() { tst_log Close "$this"; eval "${T_CLOSE_DO-}"; }
TTstPlugin.Pick() { eval "${T_PICK_DO-}"; }
build TTstPlugin

# (a plugin whose object cannot be made)
class TTstBroken : TFmPlugin
    public
        constructor Create
end
TTstBroken.Create() { return 1; }
build TTstBroken
