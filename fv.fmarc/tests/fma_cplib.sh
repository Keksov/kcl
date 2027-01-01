#!/usr/bin/env bash
# fma_cplib.sh - what the files about F5 out of an archive share. Not a test file. Sourced after
# fma_init. The archives are in L (@/z); the target folder R (@/o/t) with `keep`; beside it `@/o/near`.
#
#   cp_ STEP...   `go` with an empty target but for what ON_T (shell text, run in it) makes. T_ what is in
#                 the target, as TREE of fma_getlib.sh has it; ERR the error boxes: `VERB TOTAL NAME=TEXT|...
#                 retry;`; ASK the texts of the questions (fv.fm._ask), each with a `|`; OUTS what is another in
#                 the tree around the target ('' nothing); ONS 1: a name of kfm's folder was shown
#   F NAME...     STEPS_: the focus on NAME; more than one: each marked
#   c5 TITLE CONDITION   as `k`, and nothing is written around the target, no name of kfm's is shown
source "$FM_SUITE_DIR/fma_steplib.sh"
L=$TMP/z R=$TMP/o/t
V='key kbF5' ZIP=('run fv.fm._focus 0 m.zip' "$ENTER" "$W") TAR=('run fv.fm._focus 0 t.tar' "$ENTER" "$W")
F5=("$V" "$ENTER" "$W")
ON_T=''
eval "t_e_$(declare -f fv.fm._edlg)"
fv.fm._edlg() {
    local i s="$1 $2 "
    for i in "${!__FV_FM_EP[@]}"; do s+="${__FV_FM_EP[i]##*/}=${__FV_FM_ET[i]:-${__FV_FM_EM[i]}}|"; done
    if (( ${#__FV_FM_EH[@]} )); then s+=' retry'; fi
    printf '%s;' "$s" >> "$TMP/errs"
    t_e_fv.fm._edlg "$@"
}
eval "t_a_$(declare -f fv.fm._ask)"
fv.fm._ask() { printf '%s|' "$2" >> "$TMP/asks"; t_a_fv.fm._ask "$@"; }
tree_() {
    local f t=''
    while IFS= read -r f; do
        f=${f#./} f=${f//$'\001'/$'\n'}
        if [[ -L $1/$f ]]; then t+="$f@ "
        elif [[ -d $1/$f ]]; then t+="$f/ "
        else t+="$f=$(<"$1/$f") "; fi
    done < <(cd -- "$1" && find . ! -name . -print0 | LC_ALL=C tr '\n\0' '\001\n' | LC_ALL=C sort)
    REPLY=$t
}
around_() {
    REPLY=$(cd "$TMP" && { find z o cwd -path o/t -prune -o -type f -exec cksum {} +; find z o cwd -path o/t -prune -o -print; } | LC_ALL=C sort)
}
mkdir -p "$TMP/o/near" "$TMP/cwd"; echo near > "$TMP/o/near/f"
cd "$TMP/cwd" || exit 1
cp_() {
    local a s
    R=$TMP/o/t
    if [[ -d $R ]]; then chmod -R u+rwx "$R"; find "$R" -depth ! -path "$R" -delete; fi
    mkdir -p "$R"; echo keep > "$R/keep"
    ( cd "$R" && eval "$ON_T" )
    : > "$TMP/errs"; : > "$TMP/asks"; : > "$TMP/exec"; : > "$TMP/left"
    around_; a=$REPLY
    go "$@"
    R=$TMP/o/t
    : > "$TMP/exec"; : > "$TMP/left"
    # (files and no `<(…)`: on FreeBSD that is a FIFO in TMPDIR, and bash leaves it there)
    around_; printf '%s\n' "$a" > "$TMP/ar0"; printf '%s\n' "$REPLY" > "$TMP/ar1"
    OUTS=$(diff "$TMP/ar0" "$TMP/ar1" | grep '^[<>]')
    tree_ "$R"; T_=$REPLY
    ERR=$(<"$TMP/errs") ASK=$(<"$TMP/asks") ONS=0
    s=$(LC_ALL=C tr -d '\000' < "$FVW_TMP/fm.out")
    if [[ $s$Q$ERR$ASK == *kfm-un* ]]; then ONS=1; fi
    ON_T=''
}
F() {
    local n
    STEPS_=()
    for n; do
        foc "$n"; STEPS_+=("$STEP")
        if (( $# > 1 )); then STEPS_+=('key kbIns'); fi
    done
}
c5() { k "$1" "{ $2; } && [[ -z \$OUTS && \$ONS == 0 ]] || { BOX=\"T [\$T_] errors [\$ERR] asked [\$ASK] around [\$OUTS] shown [\$ONS]\"; false; }"; }
