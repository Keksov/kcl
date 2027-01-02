#!/usr/bin/env bash
# fm_longlib.sh - what the tests of names longer than the Windows runtimes' 255 bytes
# (040_LongOps, 099_LongNet) share: the folders S and T, their listings by the whole names, a
# run by the panel, calls of the engines. Not a test file. Source it after fm_init and fmn_init.

source "$FM_SUITE_DIR/../../../tdirectory/tests/longname_helper.sh"
TMP=$FVW_TMP
S=$TMP/lo/s T=$TMP/lo/t
mkdir -p "$TMP/lo"
yes() { kt_test_start "$1"; if [[ $2 == "$3" ]]; then kt_test_pass ok; else kt_test_fail "expected [$2] got [$3]"; fi; }

# ls_ DIR — REPLY = what is in DIR by the whole names, folders first: NAME without
# the 漢, #their count, and :SIZE or / after it
ls_() {
    local i n h f=''
    local -a L_full=()
    REPLY=''
    tdirectory.entriesBegin "$1" L || { REPLY=none; return 0; }
    if (( ! ${#L_name[@]} )); then return 0; fi
    tdirectory.entriesKinds L; tdirectory.entriesSizes L; tdirectory.entriesFull L
    for i in "${!L_name[@]}"; do
        n=${L_full[i]:-${L_name[i]}} h=${n//[!漢]/}
        n=${n//漢/}${h:+#${#h}}
        if [[ ${L_kind[i]} == f ]]; then f+="$n:${L_size[i]} "; else REPLY+="$n/ "; fi
    done
    REPLY+=$f
    REPLY=${REPLY% }
}
tree() { tdirectory.getStatistics C "$1" >/dev/null; REPLY="$C_files $C_dirs $C_size $C_partial"; }
fresh() { ln_remove "$S"; ln_remove "$T"; mkdir -p "$T"; ln_tree "$S"; }
all='D#90/ e/ a#90:5 a2#90:7 short:10 #85:3'

eval "t_ae_$(declare -f fv.fm._appEvent)"
fv.fm._appEvent() {
    local t_r=0
    t_ae_fv.fm._appEvent "$@" || t_r=$?
    dump "$TMP/d.1"
    return $t_r
}
eval "t_ed_$(declare -f fv.fm._edlg)"
fv.fm._edlg() { printf '%s\0' ${__FV_FM_EM[@]+"${__FV_FM_EM[@]}"} >> "$TMP/em"; t_ed_fv.fm._edlg "$@"; }
eval "t_ms_$(declare -f fv.fm._msg)"
fv.fm._msg() { printf -- "$@" >> "$TMP/msg"; t_ms_fv.fm._msg "$@"; }
eval "t_as_$(declare -f fv.fm._ask)"
fv.fm._ask() { printf '%s|' "$2" >> "$TMP/ask"; t_as_fv.fm._ask "$@"; }
# do_ KEYS... — a run (the keys' end ends it, rc 255: the job's box would take an F10); R = the source's listing, U = the target's, ASK, MSG, ERR_ = the
# question's names, a message box, the error list; FOC the highlighted name. DS: another path to S for the
# panel ('': S)
DS=''
SF6=$'raw:\e[17;2~'
do_() {
    local -a m=()
    rm -f -- "$TMP/ask" "$TMP/msg" "$TMP/em" "$TMP/d.1"
    DIRS=("${DS:-$S}" "$T")
    fm_keys "$TMP/k.keys" "$@"
    fm_run HOME=/nonexistent ${RUNENV[@]+"${RUNENV[@]}"} -- --fv-keys "$TMP/k.keys" "${DIRS[@]}"
    ls_ "$S"; R=$REPLY; ls_ "$T"; U=$REPLY
    ASK='' MSG='' FOC=''
    if [[ -f $TMP/ask ]]; then ASK=$(<"$TMP/ask"); fi
    if [[ -f $TMP/msg ]]; then MSG=$(<"$TMP/msg"); fi
    if [[ -f $TMP/em ]]; then mapfile -d '' -t m < "$TMP/em"; fi
    if (( ${#m[@]} )); then printf -v ERR_ '%s|' "${m[@]}"; else ERR_=''; fi
    ERR_=${ERR_%'|'}
    if [[ $FM_RC != 255 || -n $FM_ERR ]]; then ERR_+=" rc $FM_RC [$FM_ERR]"; fi
    getd "$TMP/d.1"; FOC=${DUMP[18]-}
}

# lg NAMES... - it = these of S, for the engines; em - REPLY = their error list
lg() { local i; it=(); for i in "$@"; do it+=("$S/$i"); done; }
em() { local IFS='|'; REPLY="${__FV_FM_EM[*]}"; }
# wcmd TEXT [A [B]] - cmd's command line TEXT (delayed expansion) in S, !KA! and !KB! the quoted A and B
wcmd() {
    ( cd "$S" && MSYS2_ARG_CONV_EXCL='*' MSYS2_ENV_CONV_EXCL='*' LC_ALL=C.UTF-8 KA="\"${2-}\"" KB="\"${3-}\"" \
        "${SYSTEMROOT//\\//}/System32/cmd.exe" /d /v:on /c "$1" </dev/null >/dev/null 2>&1 )
}
