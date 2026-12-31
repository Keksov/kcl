#!/usr/bin/env bash
# fm_unlib.sh - what 076_Unpack.sh to 078_UnpackMore.sh share: Alt+F9 in panel 0 (the folder P, with the
# archives a.tar.tst, b.tst and c.tst for the tests' plugin), D2 the target. Not a test file. Sourced after
# fm_cplib.sh, whose go, k, tree, gd are used here.

A9='key kbAltF9' G9=('key kbAltF9' "$ENTER" "$W")
# (each archive holds one and two: `two of ARCHIVE`)
GETS='for n in one two; do printf "%s of %s" "$n" "${1##*/}" > "$3/$n"; done'
UP=('run __FV_FM_PLE=([tst]=".tst .tar.tst") __FV_FM_PLA=tst T_CAN_RC=0 T_CAN= T_GET_RC=0 T_LIST=t_two' "$(gd "$GETS; return 0")")
t_two() { eval "${1}_name=(one two) ${1}_kind=(f f) ${1}_size=(5 5) ${1}_mtime=(1700000001 1700000002) ${1}_mode=(644 644) ${1}_ld=()"; }
eval "t_u_$(declare -f mk_fx)"
mk_fx() { local n; t_u_mk_fx; for n in a.tar b c; do echo "$n" > "$P/$n.tst"; done; }
# un STEP... - `go` with the plugin's knobs set; M the marks at the end; AS the
# questions of fv.fm._ask, `TITLE=TEXT|` each; PAR what is another in P ('' nothing)
un() {
    M='' AS=''
    rm -f -- "$TMP/ask"
    go "${UP[@]}" "$@" 'run mz'
    rd M "$TMP/mz"
    rd AS "$TMP/ask"
    PAR=''
    if [[ $(cd "$P" && echo *) != 'a.tar.tst b.tst c.tst zq_dir zq_notes zq_run.sh' || $(cat "$P"/*.tst) != $'a.tar\nb\nc' ]]; then PAR=$(ls -A "$P"); fi
}
mz() { local -n __mm=__FMFV_0_marks; local e r=$RESULT; for e in a.tar.tst b.tst c.tst zq_dir; do if [[ -n ${__mm[$e]-} ]]; then printf '%s ' "$e"; fi; done > "$TMP/mz"; RESULT=$r; }
f9() { printf 'run fv.fm._focus 0 %s' "$1"; }
mark3() { local n; for n in a.tar.tst b.tst c.tst; do fv.fm._mark 0 1 "$n"; done; }
ALL3='run mark3'
eval "t_ask_$(declare -f fv.fm._ask)"
fv.fm._ask() { printf '%s=%s|' "$1" "$2" >> "$TMP/ask"; t_ask_fv.fm._ask "$@"; }
# u TITLE CONDITION - as `k`, and the archives and their folder are as they were
u() { k "$1" "{ $2; } && [[ -z \$PAR ]]"; }
