#!/usr/bin/env bash
# 054_PluginOut.sh - the way out of a plugin (stage P1b; plan
# docs/dev/fm/plugins/PLAN.md §3.3): the folder is read, then the object is
# closed; a folder that cannot be read closes nothing; the end of kfm closes
# what is open, after the places and the settings are written. The plugin is the
# tests' own (fm_tstplug.sh). The way in: 053_Plugin.sh.

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fm_testlib.sh"
fm_init "$(basename "$0" .sh)" "$@"
source "$FM_TESTS_DIR/fm_steplib.sh"
source "$FM_TESTS_DIR/fm_pluglib.sh"
source "$FM_TESTS_DIR/fm_tstlib.sh"

# (fv.fm._read: with LOGREAD set the folders read are noted among the plugin's
# calls; REFUSE a folder, or `all`, is one that cannot be read)
REFUSE='' LOGREAD=''
eval "t_rd_$(declare -f fv.fm._read)"
fv.fm._read() {
    if [[ -n $LOGREAD ]]; then printf 'read %s|' "$2" >> "$TLOG"; fi
    if [[ $REFUSE == all || ( -n $REFUSE && $2 == "$REFUSE" ) ]]; then return 1; fi
    t_rd_fv.fm._read "$@"
}
IN='Open1 x|Read1 x|Title1 x|'

kt_test_section "054: out of a plugin"
# out TITLE WANT STEP... — from the plugin, STEP, to the folder WANT: read, then
# Close, once (the end of kfm has nothing more to close)
out() {
    local title=$1 want=$2
    shift 2
    fresh
    runp 'run po 0 tst x; LOGREAD=1' "$@" 'run LOGREAD=; plo 1' 'run dump x'
    loadd x
    rd p "$TMP/plo.1"
    ok "$title" '[[ $CALLS == "${IN}read $want|Close1|" && -z $p$Q && ${A0[I_D]} == "$want" ]] && is_files A0'
}
out 'cd' "$P" "type cd $P" "$ENTER"
out 'a place gone to' "$FX" 'run fv.fm._goPlace 0 "$FX"'
out 'fv.fm._leave' "$D2" 'run fv.fm._leave 0'
mkdir -p -- "$P/zq_tmp"
fresh
runp 'run T_BASE=$P/zq_tmp; po 0 tst x; rmdir -- "$P/zq_tmp"; LOGREAD=1' 'run fv.fm._leave 0' 'run LOGREAD=; plo 1' 'run dump x'
loadd x
rd p "$TMP/plo.1"
ok 'the base folder is gone: its parent is read, then Close' \
    '[[ $CALLS == "${IN}read $P/zq_tmp|read $P|Close1|" && -z $p$Q && ${A0[I_D]} == "$P" ]] && is_files A0'
# kept TITLE BOX STEP... — nothing can be read: no Close, the plugin stays
kept() {
    local title=$1 box=$2
    shift 2
    MSG0=1
    runp 'run po 0 tst x' "$@" 'run plo 1' 'run dump x'
    MSG0=''
    loadd x
    rd p "$TMP/plo.1"
    ok "$title: no Close, the plugin stays" '[[ $CALLS == "${IN}Close1|" && $p == "1:tst " && ${A0[I_D]} == /dev/null/tst && $Q == $box ]]'
}
kept 'cd to a folder that cannot be read' 'msg Cannot read folder *' 'run REFUSE=$FX' "type cd $FX" "$ENTER" 'run REFUSE='
kept 'fv.fm._leave, no folder can be read' 'msg Cannot read folder *' 'run REFUSE=all; fv.fm._leave 0 || :; REFUSE='
runp 'run plug 0' 'run fv.fm._leave 0'
ok 'an object that is not open (PO set by hand): nothing is called' '[[ -z $CALLS && $RCS$Q == "" ]]'
runp 'run po 0 tst x' 'run T_CLOSE_DO="return 1"; RESULT=r REPLY=y; fv.fm._plClose "${__FV_FM_PO[0]}"; printf %s "$RESULT$REPLY" > "$TMP/state"; fv.fm._plClose "${__FV_FM_PO[0]}"; fv.fm._plClose ""' 'run plo 1'
rd a "$TMP/state"
rd p "$TMP/plo.1"
ok 'fv.fm._plClose: once, also when Close fails; RESULT and REPLY kept' '[[ $a == ry && -z $p && $CALLS == "${IN}Close1|" ]]'

kt_test_section "054: both panels"
runp 'run po 0 tst x' 'run po 1 tst y' 'key kbCtrlU' 'run LOGREAD=1; fv.fm._leave 0; LOGREAD=' 'run plo 1' 'run dump x'
loadd x
rd p "$TMP/plo.1"
ok 'after Ctrl+U a panel that is left closes its own object' \
    '[[ $CALLS == "${IN}Open2 y|Read2 y|Title2 y|read $D2|Close2|Close1|" && $p == "1:tst " && ${A1[I_PO]} == *fmplug1 && -z ${A0[I_PL]} ]]'

kt_test_section "054: the end of kfm"
# (Close: the settings and the files of places copied, as they are then)
T_CLOSE_DO='k=${this##*fmplug}; cp -- "$S" "$TMP/c.set$k" 2>/dev/null; cp -- "$S.places.a" "$TMP/c.a$k" 2>/dev/null; cp -- "$S.places.b" "$TMP/c.b$k" 2>/dev/null'
AFTER='printf %s "${#__FV_FM_PLO[@]}" > "$TMP/state"'
fresh
runp 'run T_BASE=$P; po 0 tst x' 'run T_BASE=$FX; po 1 tst y'
rd n "$TMP/state"
# (the order of the two is nobody's)
c=${CALLS#"${IN}Open2 y|Read2 y|Title2 y|"}
ok 'each object is closed, once; none is left' '[[ $n == 0 && ( $c == "Close1|Close2|" || $c == "Close2|Close1|" ) ]]'
for k in 1 2; do
    rd a "$TMP/c.set$k"
    rd b "$TMP/c.a$k"
    ok "Close $k comes after the settings and the places are written" \
        '[[ $a == *$'"'"'\nleft.folder='"'"'"$P"$'"'"'\n'"'"'* && $a == *$'"'"'\nright.folder='"'"'"$FX"$'"'"'\n'"'"'* && $b == *fx/other* ]]'
done
fresh
runp 'run po 0 tst x'
rd a "$TMP/c.b1"
ok "a plugin in one panel: the other panel's folder is in its places at Close" '[[ $a == *"$D2"* ]]'
T_CLOSE_DO=''
AFTER='printf "%s." "${#__FV_FM_PLO[@]}" "${__FV_FM_PL[@]}" "${__FV_FM_PO[@]}" > "$TMP/state"
STEPS=("run plo two; dump two") SI=0
t_o_fv.fm.main --fv-headless --fv-keys "$TMP/k.keys" --fv-size 80x24 "$L" "$R" || printf "rc %s" "$?" >&2
printf "%s" "${#__FV_FM_PLO[@]}" >> "$TMP/state"'
runp 'run po 0 tst x' 'run po 1 tst y'
AFTER=''
rd a "$TMP/state"
rd p "$TMP/plo.two"
loadd two
ok 'two sessions in one shell: nothing left from the first' '[[ $a == 0.....0 && -z $p && ${A0[I_D]} == "$D2" && ${A1[I_D]} == "$D2" ]] && is_files A0 && is_files A1'

kt_test_section "054: without a plugin"
n=0
for f in fv.fm._plDo fv.fm._plCall fv.fm._plLoad fv.fm._plLine fv.fm._plOpen fv.fm._plShow fv.fm._plBad fv.fm._plClose; do
    n=$(( n + 1 ))
    eval "t_pl_$(declare -f "$f")"
    eval "$f() { printf '%s|' $f >> \"\$TMP/pl\"; t_pl_$f \"\$@\"; }"
done
rm -f -- "$TMP/pl"
L=$P
run 'run fv.fm._focus 0 zq_dir' "$ENTER" 'key kbBack' 'key kbIns' "type cd $FX" "$ENTER" 'key kbCtrlU' 'run fv.fm._goPlace 0 "$P"' 'run dump x'
loadd x
rd a "$TMP/pl"
ok 'no function of the plugins is called' '[[ ${A0[I_D]} == "$P" && -z $a && $n == 8 ]]'
