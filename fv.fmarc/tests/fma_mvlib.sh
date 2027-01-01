#!/usr/bin/env bash
# fma_mvlib.sh - what 042_MoveIn.sh to 045_MoveOutFault.sh and 047_MoveInMore.sh share: F6 into and out of a real archive, by keys. Not a test file. Sourced after
# fma_init, fma_getlib.sh, fma_steplib.sh, obj and fma_chglib.sh. Everything is below $TMP.
L=$A R=$TMP/two
eval "t_e_$(declare -f fv.fm._edlg)"
fv.fm._edlg() {
    local i
    { printf '%s %s ' "$1" "$2"; for i in "${!__FV_FM_EP[@]}"; do printf '%s=%s|' "${__FV_FM_EP[i]##*/}" "${__FV_FM_EM[i]}"; done; printf '%s;' "${__FV_FM_EH[*]:+ retry}"; } >> "$TMP/errs"
    t_e_fv.fm._edlg "$@"
}
# AFT_, a shell text, is run in the folder of the sources right after the tool has packed them, BEF_ before it
AFT_='' BEF_='' INTO=''
eval "t_w_$(declare -f tarchive.addJob)"
tarchive.addJob() {
    t_w_tarchive.addJob "$@" || return
    local -n __bw=${@: -1}
    if [[ -n $BEF_$AFT_ ]]; then __bw=(sh -c "cd \"\$FMA_S\" && { ${BEF_:-:}; }; cd \"\$FMA_L\"; \"\$@\"; s=\$?; cd \"\$FMA_S\" && { ${AFT_:-:}; }; exit \$s" sh "${__bw[@]}"); fi
}
export FMA_S=$TMP/two FMA_L=$A
# gp STEP... - go in the folder docs of the archive X, the other panel, with the files, active; HAS what the archive has then, FILES what is in the other folder,
# ERR the error boxes, SAME 1: the archive is the old one to the byte
gp() {
    fill_ 'mkdir -p sub/empty; echo new > a; echo n > "\$(touch ran)"; echo xx > sub/x; echo yy > sub/y; echo z > "sub/it'"'"'s %41"'
    go "run fv.fm._focus 0 ${X##*/}" "$ENTER" "$W" 'run fv.fm._focus 0 docs' "$ENTER" "$W" "$@"
    look_
}
# go_ STEP... - go at the top of X, in the active panel; in the other folder is what INTO makes
go_() { fill_ "$INTO"; go "run fv.fm._focus 0 ${X##*/}" "$ENTER" "$W" "$@"; look_; }
fill_() {
    rm -f -- "$TMP/errs"
    if [[ -d $TMP/two ]]; then find "$TMP/two" -depth ! -path "$TMP/two" -delete; fi
    mkdir -p "$TMP/two"
    ( cd "$TMP/two" && eval "$1" )
    cp "$X.0" "$X"
}
look_() {
    un_ "$K" "$X"; HAS=$REPLY
    D=$TMP/two; tree_; FILES=$REPLY SAME=0
    if cmp -s "$X" "$X.0"; then SAME=1; fi
    ERR=''; if [[ -f $TMP/errs ]]; then ERR=$(<"$TMP/errs"); fi
}
kc() { k "$1" "{ $2; } && [[ -z \$EX && \$(ls -A \"\$A\") == \"\$BES\" ]] || { BOX=\"same [\$SAME] errors [\$ERR] has [\$HAS] files [\$FILES] beside [\$(ls -A \"\$A\")]\"; false; }"; }
MARK=('key kbTab' 'run fv.fm._focus 1 a' 'key kbIns' 'run fv.fm._focus 1 sub' 'key kbIns' 'run fv.fm._focus 1 "\$(touch ran)"' 'key kbIns')
F6_=('key kbF6' "$ENTER" "$W")
SRC='$(touch ran)=n a=new sub/ sub/empty/ sub/it'\''s %41=z sub/x=xx sub/y=yy '
OLD='$(echo x)=3 %41x=2 a b=1 docs/ '
NOW='it is in the archive now; '
# fx_ - K, X: the first kind of KINDS and its file, which every gp begins with
fx_() { K=${1-${KINDS[0]}}; X=$A/x.$K; cp "$X" "$X.0"; BES=$(ls -A "$A"); }
