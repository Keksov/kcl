#!/usr/bin/env bash
# fm_tstplug.sh - the plugin of 053_Plugin.sh to 056_PluginPlace.sh: a unit of
# its own, without fv.fm (a mutant's copy of kfm's unit is loaded from another
# folder), which kfm brings by kk.uses at the first use. Not a test file.
# Every call is written to $TLOG as `Member<K> ARG|`, K the object's number.
# Knobs (unset: as said):
#   T_OPEN_RC 0, T_OPEN_WHY none, T_PLACE '' (the place), T_BASE '' (the base)
#   T_READ_RC 0, T_READ_WHY none, T_READR its REPLY with that rc, T_LIST tst_files (PREFIX: fills the arrays)
#   T_TITLE_RC 0, T_TITLE_WHY none, T_TITLE `Tst PLACE`
#   T_HAS_RC 1
#   T_ENTER_RC unset: the tree (Enter PLACE zq_dir is PLACE/zq_dir, any other
#     entry rc 1); set: that status, T_ENTER the RESULT
#   T_UP_RC unset: the tree (Up A/B is A, REPLY B; Up of a place without a `/`
#     is rc 1, REPLY zq_notes); set: that status, T_UP the RESULT, T_UPR the REPLY
#   T_CAN_RC 1, T_CAN `the plugin cannot do this`; T_CAN_BAD: set, `Can` makes an
#     error of bash's own
#   T_COUNT_RC 1, T_COUNT `the plugin cannot count` (the answer or the reason);
#     logged as `CountK PLACE NAME...`; T_COUNT_DO: run first; T_COUNT_BAD (as T_CAN_BAD)
#   T_GET_RC 1, T_GET `the plugin cannot copy out`; with 0 each of the NAMES becomes a file in DIR
#     that holds `copy of NAME`; T_GET_DO: run first, DIR in $3, the caller's WHY as __tw; logged as
#     `GetK PLACE NAME...[ [move]]`
#   T_TEST_RC 1, T_TEST `the plugin cannot test`; T_TEST_DO: run first; logged as `TestK`
#   T_DEL_RC 1, T_DEL `the plugin cannot do this`; T_DEL_DO: run first, NAMES as __tn; logged as `RemoveK PLACE
#     NAME|NAME...[ [moved]]`. T_MKD_RC, T_MKD, T_MKD_DO the same for MakeDir, its NAME in $2; `MakeDirK PLACE NAME`
#   T_REN_RC, T_REN, T_REN_DO the same for Rename, its names in $2 and $3; `RenameK PLACE NAME|NEW`
#   T_PUT_RC, T_PUT, T_PUT_DO the same for Put, NAMES as __tn, `replace` and SEEN in $4 and $5; T_PUTR its REPLY;
#     `PutK PLACE DIR NAME|NAME...[ replace SEEN]`
#   T_PAK_RC, T_PAK, T_PAK_DO, T_PAKR the same for Pack, the new file in $1; `PackK FILE DIR NAME|NAME...[ replace SEEN]`
#   T_CON_RC 1, T_CON `no server` (the DATA or the reason of Connect), T_CON_DO: run first; T_CON_BAD (as T_CAN_BAD); logged as `ConnectK`
#   T_SRC '' (Source), T_SRC_RC 0, T_SRC_BAD (as T_CAN_BAD); `Source` is logged
#     only when one of the three is set
#   T_OPEN_DO, T_READ_DO, T_TITLE_DO, T_CLOSE_DO, T_PICK_DO: run by the member
#     (T_PICK_DO's `return` is Pick's), T_ENTER_DO by Enter
#   T_LISTS unset: no lists of its own; else code of `Lists` that fills the
#     array `__tl`; only then are `ListsK` and `PickK LIST VALUE` logged
#   T_LISTS_BAD, T_PICK_BAD: set, the member makes an error of bash's own
# A real job (065_PluginJob.sh, 066_PluginJobEnd.sh): `tst_job` called by a member
# (in its T_..._DO): the job opened by Job, the tool T_TOOL (a small one of the
# test's, `WAIT STATUS MESSAGE`) with its listing into tjob.sink, read by mapfile
# into TSTL. T_WAIT (0) what the tool waits for, T_STATUS (0) its status, T_MSG
# what it says on stderr, T_JTITLE (`Tst list`) the job's title. rc 0, or 1 with
# REPLY = the reason (of Why)
kk.unit fm_tstplug || return $__kk_unit_rc
kk.uses kklass_pascal || return

tst_job() {
    local __o
    REPLY='another job is open'
    declare -ga TSTL=()
    $this.Job "${T_JTITLE-Tst list}" || return 1
    if tjob.stage -p && tjob.sink; then
        __o=$RESULT
        tjob.add -o "$__o" -- "$T_TOOL" "${T_WAIT-0}" "${T_STATUS-0}" "${T_MSG-}" || :
        if tjob.run && (( RESULT == 0 )); then mapfile -t TSTL < "$__o"; tjob.end; return 0; fi
    fi
    tjob.end
    $this.Why
    REPLY=$RESULT
    return 1
}

class TTstPlugin : TFmPlugin
    public
        nofields override func Open
        nofields override func Read
        nofields override func Title
        nofields override func Has
        nofields override func Enter
        nofields override func Up
        nofields override func Can
        nofields override func Count
        nofields override func Get
        nofields override func Test
        nofields override func Remove
        nofields override func MakeDir
        nofields override func Rename
        nofields override func Put
        nofields override func Pack
        nofields override func Connect
        nofields override func Source
        nofields override proc Close
        nofields override proc Pick
        nofields override proc Lists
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
    tst_log Read "$this" "$1${3+ $3}"
    eval "${T_READ_DO-}"
    if (( ${T_READ_RC-0} )); then
        if [[ -n ${T_READ_WHY-} ]]; then kk._return "$T_READ_WHY"; fi
        REPLY=${T_READR-}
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
TTstPlugin.Has() { tst_log Has "$this" "$1"; kk._return ''; return "${T_HAS_RC-1}"; }
TTstPlugin.Enter() {
    tst_log Enter "$this" "$1 $2"
    eval "${T_ENTER_DO-}"
    if [[ -n ${T_ENTER_RC+x} ]]; then kk._return "${T_ENTER-}"; return "$T_ENTER_RC"; fi
    if [ "$2" = zq_dir ]; then kk._return "$1/zq_dir"; return 0; fi
    kk._return ''
    return 1
}
TTstPlugin.Up() {
    tst_log Up "$this" "$1"
    if [[ -n ${T_UP_RC+x} ]]; then REPLY=${T_UPR-}; kk._return "${T_UP-}"; return "$T_UP_RC"; fi
    if [[ $1 == */* ]]; then REPLY=${1##*/}; kk._return "${1%/*}"; return 0; fi
    REPLY=zq_notes
    kk._return ''
    return 1
}
TTstPlugin.Can() {
    tst_log Can "$this" "$1 ${2-}"
    if [[ -n ${T_CAN_BAD-} ]]; then local v=08 x; x=$(( v + 1 )); fi
    kk._return "${T_CAN-the plugin cannot do this}"
    return "${T_CAN_RC-1}"
}
TTstPlugin.Count() {
    local -n __tn=$2
    local IFS=' '
    tst_log Count "$this" "$1${__tn[*]:+ ${__tn[*]}}"
    eval "${T_COUNT_DO-}"
    if [[ -n ${T_COUNT_BAD-} ]]; then local v=08 x; x=$(( v + 1 )); fi
    kk._return "${T_COUNT-the plugin cannot count}"
    return "${T_COUNT_RC-1}"
}
TTstPlugin.Get() {
    local -n __tn=$2 __tw=$4
    local IFS=' ' n
    tst_log Get "$this" "$1${__tn[*]:+ ${__tn[*]}}${5:+ [$5]}"
    __tw=()
    eval "${T_GET_DO-}"
    if (( ${T_GET_RC-1} )); then kk._return "${T_GET-the plugin cannot copy out}"; return "${T_GET_RC-1}"; fi
    for n in "${__tn[@]}"; do printf 'copy of %s' "$n" > "$3/$n"; done
}
TTstPlugin.Test() { tst_log Test "$this"; eval "${T_TEST_DO-}"; kk._return "${T_TEST-the plugin cannot test}"; return "${T_TEST_RC-1}"; }
TTstPlugin.Remove() {
    local -n __tn=$2
    local IFS='|'
    tst_log Remove "$this" "$1 ${__tn[*]}${3:+ [$3]}"
    eval "${T_DEL_DO-}"
    kk._return "${T_DEL-the plugin cannot do this}"
    return "${T_DEL_RC-1}"
}
TTstPlugin.MakeDir() {
    tst_log MakeDir "$this" "$1 $2"
    eval "${T_MKD_DO-}"
    kk._return "${T_MKD-the plugin cannot do this}"
    return "${T_MKD_RC-1}"
}
TTstPlugin.Rename() {
    tst_log Rename "$this" "$1 $2|$3"
    eval "${T_REN_DO-}"
    kk._return "${T_REN-the plugin cannot do this}"
    return "${T_REN_RC-1}"
}
TTstPlugin.Put() {
    local -n __tn=$3
    local IFS='|'
    tst_log Put "$this" "$1 $2 ${__tn[*]}${4:+ $4 ${5-}}"
    eval "${T_PUT_DO-}"
    REPLY=${T_PUTR-}
    kk._return "${T_PUT-the plugin cannot do this}"
    return "${T_PUT_RC-1}"
}
TTstPlugin.Pack() {
    local -n __tn=$3
    local IFS='|'
    tst_log Pack "$this" "$1 $2 ${__tn[*]}${4:+ $4 ${5-}}"
    eval "${T_PAK_DO-}"
    REPLY=${T_PAKR-}
    kk._return "${T_PAK-the plugin cannot do this}"
    return "${T_PAK_RC-1}"
}
TTstPlugin.Connect() {
    tst_log Connect "$this"
    eval "${T_CON_DO-}"
    if [[ -n ${T_CON_BAD-} ]]; then local v=08 x; x=$(( v + 1 )); fi
    kk._return "${T_CON-no server}"
    return "${T_CON_RC-1}"
}
TTstPlugin.Source() {
    if [[ -n ${T_SRC+x}${T_SRC_RC+x}${T_SRC_BAD+x} ]]; then tst_log Src "$this"; fi
    if [[ -n ${T_SRC_BAD-} ]]; then local v=08 x; x=$(( v + 1 )); fi
    kk._return "${T_SRC-}"
    return "${T_SRC_RC-0}"
}
TTstPlugin.Close() { tst_log Close "$this"; eval "${T_CLOSE_DO-}"; }
TTstPlugin.Pick() {
    if [[ -n ${T_LISTS-} ]]; then tst_log Pick "$this" "$1 $2"; fi
    if [[ -n ${T_PICK_BAD-} ]]; then local v=08 x; x=$(( v + 1 )); fi
    eval "${T_PICK_DO-}"
}
TTstPlugin.Lists() {
    local -n __tl=$1
    __tl=()
    if [[ -z ${T_LISTS-} ]]; then return 0; fi
    tst_log Lists "$this"
    eval "$T_LISTS"
    if [[ -n ${T_LISTS_BAD-} ]]; then local v=08 x; x=$(( v + 1 )); fi
}
build TTstPlugin

# (members without an eval around their text, as a real plugin's are: T_RAW says
# what goes wrong, T_RAWIN in which member; its class has both of its own)
class TTstRaw : TFmPlugin
    public
        constructor Create
        destructor Destroy
        nofields override func Read
        nofields override proc Close
end
tst_raw() {
    local v=08 x
    if [[ ${T_RAWIN-Read} != "$1" ]]; then return 0; fi
    case ${T_RAW-} in
        arith) x=$(( v + 1 )) ;;
        ro) BASH_VERSINFO=5 ;;
        fn) "$T_RAWFN" ;;
        opts) set -f; IFS=:; IFS= read -r x; printf '%s' "in[$x]" >> "$TMP/raw" ;;
    esac
    printf '%s.' "$1" >> "$TMP/raw"
}
TTstRaw.Create() { tst_raw Create; }
TTstRaw.Destroy() { tst_raw Destroy; }
TTstRaw.Close() { tst_log Close "$this"; tst_raw Close; }
TTstRaw.Read() { tst_raw Read; tst_files "$2"; }
build TTstRaw

# (a plugin whose object cannot be made)
class TTstBroken : TFmPlugin
    public
        constructor Create
end
TTstBroken.Create() { return 1; }
build TTstBroken
