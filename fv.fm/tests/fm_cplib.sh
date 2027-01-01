#!/usr/bin/env bash
# fm_cplib.sh - what 073_PluginCopy.sh to 075_PluginCopyMore.sh share: F5 in the
# panel of the tests' plugin (fm_tstplug.sh), what is in the target and what is left. Not a test
# file. Sourced after fm_tstlib.sh.

mkdir -p -- "$TMP/jt"
export TMPDIR=$TMP/jt
L=$P R=$D2
MSG0=1
W='wait x' V='key kbF5'
IN='Open1 x|Read1 x|Title1 x|'
PO=('run T_BASE=$P T_CAN_RC=0 T_CAN= T_GET_RC=0 T_TITLE=/a.zip/docs' 'run po 0 tst x' 'run fv.fm._focus 0 zq_notes')
cont() { local c=''; { IFS= read -r -d '' c < "$1" || :; } 2>/dev/null; [[ ${c%$'\n'} == "$2" ]]; }
# gd CODE - a step: what `Get` does (T_GET_DO: DIR is $3, WHY __tw)
gd() { printf 'run T_GET_DO=%q' "$1"; }
# (the error box: `VERB TOTAL NAME=TEXT|... retry;` each time it is shown, as its rows have it)
eval "t_e_$(declare -f fv.fm._edlg)"
fv.fm._edlg() {
    local i s="$1 $2 "
    for i in "${!__FV_FM_EP[@]}"; do s+="${__FV_FM_EP[i]##*/}=${__FV_FM_ET[i]:-${__FV_FM_EM[i]}}|"; done
    if (( ${#__FV_FM_EH[@]} )); then s+=' retry'; fi
    printf '%s;' "$s" >> "$TMP/errs"
    t_e_fv.fm._edlg "$@"
}
# go STEP... - runp on a fresh fixture. E the error boxes; LEFT what is left of kfm's own; ONS 1:
# a name of kfm's folder was on the screen or in a message
go() {
    local s
    fresh
    if [[ -z ${KEEPFX-} ]]; then mk_fx; fi
    rm -f -- "$TMP/errs"
    runp "$@"
    rd E "$TMP/errs"
    LEFT=$(find "$FX" "$TMP/jt" -name '.kfm-*')
    s=$(LC_ALL=C tr -d '\000' < "$FVW_TMP/fm.out") ONS=0
    if [[ $s$Q$E == *kfm-un* ]]; then ONS=1; fi
}
# mk NAME - a step's: `COUNT/ROWS:` and the marked names of panel 0
mk() {
    local e r=${RESULT-}
    local -n __km=__FMFV_0_marks __kr=__FMFV_0_mk
    printf '%s/%s:' "${__FV_FM_MCN[0]}" "${#__kr[@]}" > "$TMP/mk.$1"
    for e in zq_dir zq_notes zq_run.sh; do if [[ ${__km[$e]-} == 1 ]]; then printf '%s ' "$e" >> "$TMP/mk.$1"; fi; done
    RESULT=$r
}
# asked NAME - REPLY = the text of the box on snapshot NAME in one line
asked() { local r s=''; box "$1" || :; for r in "${BR[@]}"; do r=${r#"${r%%[! ]*}"}; if [[ -n $r ]]; then s+="${s:+ }${r%"${r##*[! ]}"}"; fi; done; REPLY=$s; }
# tree TEXT - rc 0: that is all in the target, by name: `NAME=text`, `NAME/`
tree() {
    local f s='' c
    while IFS= read -r f; do
        s+="${s:+ }${f#./}"
        if [[ -d $D2/$f && ! -L $D2/$f ]]; then s+=/; else c=$(<"$D2/$f"); s+="=$c"; fi
    done < <(cd "$D2" && find . ! -name . | LC_ALL=C sort)
    TREE=$s
    [[ $s == "$1" ]]
}
# k TITLE CONDITION - as `ok`, and nothing is left, and no name of kfm's folder was shown
k() {
    TREE=''
    kt_test_start "$1"
    if eval "$2" && [[ $FM_RC == 0 && -z $FM_ERR$OUT && -z $BAD && -z $LEFT && $ONS == 0 ]]; then kt_test_pass ok
    else kt_test_fail "$2 rc [$FM_RC] err [$FM_ERR] out [$OUT] bad [$BAD] asked [$Q] calls [$CALLS] errors [$E] tree [$TREE] left [$LEFT] shown [$ONS]"; fi
}
