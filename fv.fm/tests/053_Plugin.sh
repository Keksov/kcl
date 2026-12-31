#!/usr/bin/env bash
# 053_Plugin.sh - a panel given to a plugin (stage P1b; plan
# docs/dev/fm/plugins/PLAN.md §3.3, §3.5): the class TFmPlugin, fv.fm._plCall,
# fv.fm._plOpen with every failure on the way, fv.fm._plBad, a plugin's job.
# The plugin is the tests' own (fm_tstplug.sh), the registry is filled here: kfm
# has none. Leaving a plugin and the end of kfm: 054_PluginOut.sh.

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fm_testlib.sh"
fm_init "$(basename "$0" .sh)" "$@"
source "$FM_TESTS_DIR/fm_steplib.sh"
source "$FM_TESTS_DIR/fm_pluglib.sh"
source "$FM_TESTS_DIR/fm_tstlib.sh"

kt_test_section "053: a panel given to a plugin"
fresh
runp 'run po 0 tst x' 'snap 1' 'run dump x' 'run plo 1'
load 1
s1=$TXT
loadd x
rd PLO1 "$TMP/plo.1"
ok 'Open, Read, Title, and Close at the end; the object is open' '[[ $RCS == 0 && $CALLS == "Open1 x|Read1 x|Title1 x|Close1|" && $PLO1 == "1:tst " && -z $Q ]]'
ok 'the rows, `..` first, and the title' \
    '[[ ${A0[I_ROWS]} == ".. zq_dir zq_notes zq_run.sh" && ${ROW[0]} == *" Tst x "* && ${A0[I_TITLE]} == "Tst x" && ${A0[I_PL]} == tst && ${A0[I_PD]} == x && ${A0[I_PT]} == "Tst x" ]]'
ok 'no base from Open: the folder the panel was in; the folder is /dev/null/NAME; no OLD' \
    '[[ ${A0[I_BASE]} == "$D2" && ${A0[I_D]} == /dev/null/tst && ${A0[I_PDIR]} == /dev/null/tst && ${A0[I_DIR]} == /dev/null/tst && -z ${A0[I_OLD]} && ${A0[I_FOC]} == 0 ]]'
places a
ok "the folder left is in the history, the plugin's place shown at the end behind it" '[[ $PL == "fx/other:|tst:x:|" ]]'
fresh
runp 'run T_BASE=$P/zq_dir/.. T_PLACE=x/full; po 0 tst x zq_notes' 'run dump x' 'key kbDown' 'type pwd > '"$TMP"'/pwd.out' "$ENTER" 'type cd -' "$ENTER" 'run dump y'
loadd x
focused A0
a=$REPLY
rd b "$TMP/pwd.out"
ok 'the base of Open (made plain), the focus on ENTRY, the place of Open' \
    '[[ ${A0[I_BASE]} == "$P" && ${A0[I_PD]} == x/full && ${A0[I_TITLE]} == "Tst x/full" && $a == zq_notes && $CALLS == "Open1 x|Read1 x/full|Title1 x/full|"* ]]'
ok 'OLD is the folder of before; a typed command runs in the base folder' '[[ ${A0[I_OLD]} == "$D2" && $b == "$P"$'"'"'\n'"'"' ]]'
loadd y
ok 'cd - from there: the folder of before' '[[ ${A0[I_D]} == "$D2" ]] && is_files A0'
for b in . "$TMP/nowhere" "$P/zq_notes"; do
    runp "run T_BASE='$b'; po 0 tst x" 'run dump x'
    loadd x
    ok "a base that is no full path of a folder (${b#"$TMP"/}): as if none" '[[ $RCS == 0 && ${A0[I_BASE]} == "$D2" ]]'
done
runp 'run T_TITLE=; po 0 tst x' 'run dump x'
loadd x
ok 'an empty title: NAME:PLACE' '[[ ${A0[I_TITLE]} == tst:x ]]'
runp 'run po 0 tst ""' 'run dump x'
loadd x
ok 'an empty DATA and place' '[[ $RCS == 0 && ${A0[I_PL]} == tst && -z ${A0[I_PD]} ]]'
# (what a folder's listing left is not a plugin's)
runp 'run __FV_FM_LZ[0]=1 __FV_FM_LZK[0]=k __FV_FM_LZS[0]=1 __FV_FM_LNG[0]=0 __FV_FM_INC[0]=1 __FV_FM_FOLD[0]=1 __FV_FM_KK[0]=zz; po 0 tst x; printf "%s," "${__FV_FM_LZ[0]}" "${__FV_FM_LZK[0]}" "${__FV_FM_LZS[0]}" "${__FV_FM_LNG[0]}" "${__FV_FM_INC[0]}" "${__FV_FM_FOLD[0]}" "${__FV_FM_KK[0]}" "${__FV_FM_UP[0]}" > "$TMP/state"'
rd a "$TMP/state"
ok 'LZ LZK LZS LNG INC FOLD KK and UP set for a plugin' '[[ $a == 0,,0,1,0,0,,3, ]]'
# (a long listing: ENTRY in the middle of the page; links and their marks)
tst_long() {
    local i
    for (( i = 100; i < 160; i++ )); do
        eval "${1}_name+=(e$i) ${1}_kind+=(f) ${1}_size+=(1) ${1}_mtime+=(1) ${1}_mode+=(644)"
    done
    eval "${1}_kind[1]=l ${1}_kind[3]=l ${1}_ld=([1]=1 [3]=2)"
}
runp 'run T_LIST=tst_long; po 0 tst x e130' 'run printf "%s %s|%s" "${__FV_FM_FOC[0]}" "${__FV_FM_TOP[0]}" "$(declare -p __FMFV_0_ld)" > "$TMP/state"' 'run dump x'
rd a "$TMP/state"
loadd x
focused A0
ok 'ENTRY is focused and centred; ld keeps its places' '[[ $REPLY == e130 && $a == "31 23|"* && $a == *"[1]=\"1\" [3]=\"2\""* && ${A0[I_ROWS]} == ".. e101 "* ]]'
# (kfm's arrays for Read are gone, after a good one and a bad one)
MSG0=1
runp 'run po 0 tst x; compgen -v __FMPL > "$TMP/state"' 'run T_READ_RC=1; po 0 tst y; compgen -v __FMPL >> "$TMP/state"'
MSG0=''
rd a "$TMP/state"
ok "kfm's arrays for Read are unset on each way out" '[[ $RCS == 01 && -z $a ]]'
# (they are empty before Read, whatever was left)
runp 'run __FMPL_name=(left) __FMPL_ld=([0]=1); T_READ_DO="printf %s \"\${#__FMPL_name[@]}\${#__FMPL_ld[@]}\" > \"$TMP/state\""; po 0 tst x'
rd a "$TMP/state"
ok "... and empty before Read" '[[ $RCS == 0 && $a == 00 ]]'
tst_noarrays() { unset "${1}_name" "${1}_kind" "${1}_size" "${1}_mtime" "${1}_mode" "${1}_ld"; }
runp 'run set -u; T_LIST=tst_noarrays po 0 tst x; set +u' 'run dump x'
loadd x
ok 'a plugin that unsets the arrays: a listing without entries, also under set -u' '[[ $RCS == 0 && ${A0[I_ROWS]} == .. && ${A0[I_PL]} == tst ]]'

# (a panel of files, one of them marked and seen, whose names the plugin has too)
fresh
L=$P
runp 'run fv.fm._focus 0 zq_notes' 'key kbIns' 'run fv.fm._focus 0 zq_run.sh; po 0 tst x zq_notes' 'snap 1' 'run dump x'
L=$D2
load 1
loadd x
r1= r2=
while IFS= read -r a; do if [[ $a == *zq_dir* ]]; then r1=${a:0:39}; fi; done <<< "$TXT"
while IFS= read -r a; do if [[ $a == *zq_dir* ]]; then r2=${a:0:39}; fi; done <<< "$s1"
ok 'nothing of the files: no mark, and the sizes and dates are the entries'"'"' own' \
    '[[ -z ${A0[I_MARKS]} && -n $r1 && $r1 == "$r2" && $r1 == *2023-11-1[45]* ]]'
places a
ok 'the folder left is recorded with the entry that was focused there' '[[ $PL == *"fx/base:zq_run.sh|tst:x:zq_notes|" ]]'

kt_test_section "053: every failure leaves the panel as it was"
# try LABEL NAME DATA — one opening, with the panel written down before and after
try() {
    local TLOG=$TMP/c.$1
    local keep=$ASKED
    : > "$TLOG"
    ASKED=$TMP/q.$1
    : > "$ASKED"
    all "$1.b"
    po 0 "$2" "$3"
    all "$1.a"
    plo "$1"
    ASKED=$keep
    T_OPEN_RC=0 T_OPEN_WHY='' T_PLACE='' T_BASE='' T_READ_RC=0 T_READ_WHY='' T_LIST='' T_TITLE_RC=0 T_TITLE_WHY=''
}
tst_slash() { tst_files "$1"; eval "${1}_name[1]=a/b"; }
MSG0=1
__FV_FM_PLU[nou]=$TMP/nothing.sh __FV_FM_PLC[nou]=TNothing
__FV_FM_PLU[noc]=$TU __FV_FM_PLC[noc]=TNoSuch
__FV_FM_PLU[brk]=$TU __FV_FM_PLC[brk]=TTstBroken
CASES=(
    'run try nou nou y'
    'run try noc noc y'
    'run try brk brk y'
    'run T_OPEN_RC=1 T_OPEN_WHY=bad; try o1 tst y'
    'run T_OPEN_RC=1; try o1n tst y'
    'run T_OPEN_RC=2; try o2 tst y'
    'run T_PLACE=$'"'"'a\nb'"'"'; try lf tst y'
    'run T_PLACE=$'"'"'a\tb'"'"'; try tab tst y'
    'run T_READ_RC=1 T_READ_WHY=noread; try r1 tst y'
    'run T_READ_RC=1; try r1n tst y'
    'run T_READ_RC=7 T_READ_WHY=seven; try r7 tst y'
    'run T_READ_RC=2; try r2 tst y'
    'run T_LIST=tst_slash; try bad tst y'
    'run T_TITLE_RC=1 T_TITLE_WHY=notitle; try t1 tst y'
    'run T_TITLE_RC=2; try t2 tst y'
    'run T_BASE=$P T_READ_RC=1 T_READ_WHY=noread; try r1b tst y')
# fail TITLE LABEL K CALLS BOX PLO — CALLS with K for the object's number
fail() {
    local c q p want=${4//K/$3} l=$2 box=$5 objs=$6
    rd c "$TMP/c.$2"
    rd q "$TMP/q.$2"
    rd p "$TMP/plo.$2"
    ok "$FROM: $1" '[[ $c == "$want" && $q == "$box" && $p == "$objs" ]] && same_all "$l.b" "$l.a"'
}
# fails K0 PLO — the table; K0 the number of the objects made before
fails() {
    local k=$1
    fail 'the unit is not there' nou 0 '' "msg Cannot load the plugin nou ($TMP/nothing.sh)|" "$2"
    fail 'the unit has no such class' noc 0 '' "msg Cannot load the plugin noc ($TU)|" "$2"
    fail 'the object cannot be made' brk 0 '' 'msg Cannot open brk:y: the plugin cannot be made|' "$2"
    k=$(( k + 1 ))   # (brk's)
    fail 'Open fails: no Close' o1 $(( k + 1 )) 'OpenK y|' 'msg Cannot open tst:y: bad|' "$2"
    fail 'Open fails without a reason' o1n $(( k + 2 )) 'OpenK y|' 'msg Cannot open tst:y: no reason given|' "$2"
    fail 'Esc in Open: no box' o2 $(( k + 3 )) 'OpenK y|' '' "$2"
    fail 'a place with a LF: Close' lf $(( k + 4 )) 'OpenK y|CloseK|' 'msg Cannot open tst:y: its place is not one line of text|' "$2"
    fail 'a place with a TAB' tab $(( k + 5 )) 'OpenK y|CloseK|' 'msg Cannot open tst:y: its place is not one line of text|' "$2"
    fail 'Read fails: Close' r1 $(( k + 6 )) 'OpenK y|ReadK y|CloseK|' 'msg Cannot read tst:y: noread|' "$2"
    fail 'Read fails without a reason' r1n $(( k + 7 )) 'OpenK y|ReadK y|CloseK|' 'msg Cannot read tst:y: no reason given|' "$2"
    fail 'Read ends with another status' r7 $(( k + 8 )) 'OpenK y|ReadK y|CloseK|' 'msg Cannot read tst:y: seven|' "$2"
    fail 'Esc in Read: no box' r2 $(( k + 9 )) 'OpenK y|ReadK y|CloseK|' '' "$2"
    fail 'the listing is refused' bad $(( k + 10 )) 'OpenK y|ReadK y|CloseK|' "msg Cannot read tst:y: an entry's name has a /|" "$2"
    fail 'Title fails' t1 $(( k + 11 )) 'OpenK y|ReadK y|TitleK y|CloseK|' 'msg Cannot read tst:y: notitle|' "$2"
    fail 'Esc in Title: no box' t2 $(( k + 12 )) 'OpenK y|ReadK y|TitleK y|CloseK|' '' "$2"
    fail 'a base of its own, then Read fails' r1b $(( k + 13 )) 'OpenK y|ReadK y|CloseK|' 'msg Cannot read tst:y: noread|' "$2"
}
FROM='from files'
runp 'run fv.fm._focus 0 zq_other' 'key kbIns' "${CASES[@]}"
ok 'from files: the statuses' '[[ $RCS == 1111121111121121 ]]'
fails 0 ''
FROM='from a plugin'
runp 'run po 0 tst x' 'run fv.fm._focus 0 zq_dir' 'key kbIns' "${CASES[@]}"
rd a "$TMP/q.r1"
ok 'from a plugin: the statuses' '[[ $RCS == 01111121111121121 ]]'
fails 1 '1:tst '
MSG0=''
runp 'run T_OPEN_RC=1 T_OPEN_WHY=shown; po 0 tst y' 'snap 1' "$ENTER" 'run dump x'
load 1
loadd x
ok 'the box is on the screen, and Enter closes it' '[[ $TXT == *"Cannot open tst:y: shown"* && ${A0[I_D]} == "$D2" ]] && is_files A0'

kt_test_section "053: a plugin in place of another"
fresh
runp 'run po 0 tst x' 'run po 0 tst y zq_run.sh' 'run dump x' 'run plo 1'
loadd x
rd PLO1 "$TMP/plo.1"
ok 'the new one is opened and read, then the old one is closed' \
    '[[ $CALLS == "Open1 x|Read1 x|Title1 x|Open2 y|Read2 y|Title2 y|Close1|Close2|" && $PLO1 == "2:tst " && ${A0[I_PD]} == y && ${A0[I_PO]} == *fmplug2 && ${A0[I_BASE]} == "$D2" ]]'
places a
ok "the old plugin's place is recorded, by a jump" '[[ $PL == "fx/other:|tst:x:|tst:y:zq_run.sh|" && ${A0[I_RC]} == "jump||tst:x||a" ]]'

kt_test_section "053: fv.fm._plCall"
cat > "$TMP/call.sh" <<'EOT'
# one — MEMBER: rc, RESULT, REPLY of a call, both set to `old` before
one() {
    local r=0
    RESULT=old REPLY=old
    fv.fm._plCall "${__FV_FM_PO[0]}" "$@" || r=$?
    printf '%s:%s:%s:%s;' "$1" "$r" "$RESULT" "$REPLY" >> "$TMP/state"
}
EOT
source "$TMP/call.sh"
rm -f -- "$TMP/state"
runp 'run po 0 tst x' 'run T_READ_RC=1 T_READ_WHY=why; one Read x __FMPL' 'run T_READ_WHY=; one Read x __FMPL' \
    'run T_READ_RC=2; one Read x __FMPL' 'run T_READ_RC=5; one Read x __FMPL' 'run T_READ_RC=0 T_LIST=true; one Read x __FMPL' \
    'run one Pick a b' 'run one Has x' 'run one Enter x y' 'run one Up x' 'run one Source' 'run one Can view x' 'run one Lists aa' \
    'run one Title x' 'run one Open d'
rd a "$TMP/state"
ok 'a member that fails with a reason, without one, a good one that sets neither: never `old`' \
    '[[ $a == "Read:1:why:;Read:1::;Read:2::;Read:1::;Read:0::;Pick:0::;Has:1::;Enter:1::;Up:1::zq_notes;Source:0::;Can:1:the plugin cannot do this:;Lists:0::;Title:0:Tst x:;Open:0::;" ]]'
# (the defaults of TFmPlugin itself)
(
    TFmPlugin.new p
    for m in Open Has Enter Up Read Title Source Can Count Pick Close; do
        r=0; RESULT=old REPLY=old
        fv.fm._plCall p "$m" d e >/dev/null 2>&1 || r=$?
        printf '%s:%s:%s:%s;' "$m" "$r" "$RESULT" "$REPLY"
    done
    aa=(1 2)
    fv.fm._plCall p Lists aa
    printf '%s' "${#aa[@]}"
) > "$TMP/state" 2>&1
rd a "$TMP/state"
ok 'the defaults of the class' \
    '[[ $a == "Open:0:d:;Has:1::;Enter:1::;Up:1::;Read:1:the plugin cannot read a place:;Title:0:d:;Source:0::;Can:1:the plugin cannot do this:;Count:1:the plugin cannot count:;Pick:0::;Close:0::;0" ]]'
rm -f -- "$TMP/state"
runp 'run po 0 tst x' \
    'run T_PICK_DO="printf out; printf err >&2; IFS=:; set -f"; i=$IFS f=$-; fv.fm._plCall "${__FV_FM_PO[0]}" Pick a b; [[ $IFS == "$i" && $- == "$f" ]] && printf kept >> "$TMP/state"' \
    'run T_PICK_DO="printf %q \"\$IFS\" >> \"\$TMP/state\""; i=$IFS; IFS=:; fv.fm._plCall "${__FV_FM_PO[0]}" Pick a b; IFS=$i'
rd a "$TMP/state"
ok 'what a member prints is not on the screen; its IFS and set -f stay its own; it starts with the usual IFS' \
    '[[ $a == "kept$(printf %q $'"'"' \t\n'"'"')" ]]'
rm -f -- "$TMP/state"
runp 'run T_OPEN_DO="IFS=:; set -f" T_READ_DO="IFS=:; set -f; echo x; echo y >&2" T_TITLE_DO="IFS=:"; f=$-; po 0 tst x; [[ $- == "$f" ]] && printf kept > "$TMP/state"' 'key kbDown' 'run dump x'
rd a "$TMP/state"
loadd x
ok 'members that change IFS or set -f: kfm goes on, `$-` as before' '[[ $RCS == 0 && $a == kept && ${A0[I_FOC]} == 1 && ${A0[I_ROWS]} == ".. zq_dir zq_notes zq_run.sh" ]]'
rm -f -- "$TMP/state"
runp 'run T_OPEN_DO="l=; IFS= read -r l; printf \"%s[%s]\" \$? \"\$l\" >> \"\$TMP/state\""; po 0 tst x <<< leak' 'key kbDown' 'run dump x'
rd a "$TMP/state"
loadd x
ok 'a member that reads its stdin gets nothing; the keys still come to kfm' '[[ $a == "1[]" && ${A0[I_FOC]} == 1 ]]'

rm -f -- "$TMP/state"
runp 'run T_READ_DO="l=\$(\$this.Title in); \$this.Source; printf \"[%s][%s]\" \"\$l\" \"\$RESULT\" >> \"\$TMP/state\""; po 0 tst x'
rd a "$TMP/state"
ok 'a member reads another func by $( ) and by RESULT' '[[ $RCS == 0 && $a == "[Tst in][]" ]]'

kt_test_section "053: an error of bash's own in a plugin"
# (in the main shell of a bash of its own: in a subshell no eval holds such an
# error. frames: a frame below, as when kfm's own handler calls)
cat > "$TMP/raw.sh" <<'EOT'
source "$FM_KBOOL"
source "$FM_UNIT"
kk.uses "$TU"
fv.fm._msg() { local f=$1; shift; printf "box $f;" "$@"; }
# st — the state that has to stay
st() { local l=0; if shopt -q localvar_unset; then l=1; fi; printf '%s,%s,%q,%s' "${#__KLIB_FRAME_STACK[@]}" "$-" "$IFS" "$l"; }
b=$(st)
call() { local r=0; RESULT=old REPLY=old; fv.fm._plCall "$@" || r=$?; printf '%s:%s:%s;' "$r" "$RESULT" "$REPLY"; }
TTstRaw.new p
for T_RAW in arith ro; do call p Read x __FMPL; if [[ $(st) != "$b" ]]; then printf 'state %s, was %s;' "$(st)" "$b"; fi; done
T_RAW=''
call p Read x __FMPL
printf '%s entries;' "${#__FMPL_name[@]}"
class TOuter
    public
        proc Go
end
TOuter.Go() { local k=${#__KLIB_FRAME_STACK[@]}; T_RAW=arith; call p Read x __FMPL; if (( k && ${#__KLIB_FRAME_STACK[@]} == k )); then printf 'frames;'; fi; }
build TOuter
TOuter.new q
q.Go
if [[ $(st) == "$b" ]]; then printf 'state;'; fi
T_RAWIN=Destroy
fv.fm._plDo p.delete || printf 'destroy %s;' "$?"
T_RAWIN=Create
r=0
fv.fm._plDo TTstRaw.new z || r=$?
printf 'create %s;end' "$r"
EOT
export TU TMP FM_KBOOL FM_UNIT
# (no timeout(1), as on macOS without coreutils: run plainly)
b=$(${KT_TIMEOUT:+"$KT_TIMEOUT" 60} bash "$TMP/raw.sh" 2>&1)
kt_test_start 'in a member, a destructor and a constructor: rc 1 and a reason; options, IFS, frames as before; the next call is good'
if [[ $b == '1:an error in the plugin:;1:an error in the plugin:;0::;3 entries;1:an error in the plugin:;frames;state;destroy 1;create 1;end' ]]; then kt_test_pass ok
else kt_test_fail "out [$b]"; fi
__FV_FM_PLU[raw]=$TU __FV_FM_PLC[raw]=TTstRaw
for a in Create Destroy; do
    rm -f -- "$TMP/raw" "$TMP/state"
    runp "run T_RAW=opts T_RAWIN=$a; f=\$-; po 0 raw x; fv.fm._leave 0; [[ \$- == \$f ]] && printf kept > \"\$TMP/state\"" 'key kbDown' 'run dump x'
    rd a "$TMP/state"
    rd b "$TMP/raw"
    loadd x
    ok 'a constructor and a destructor: their options and IFS are their own, no stdin' '[[ $RCS == 0 && $a == kept && $b == "in[]"* && ${A0[I_FOC]} == 1 ]]'
done
# (a unit that fails after its class is there)
cat > "$TMP/half.sh" <<'EOT'
kk.unit half || return $__kk_unit_rc
class THalf : TFmPlugin
end
build THalf
return 1
EOT
__FV_FM_PLU[half]=$TMP/half.sh __FV_FM_PLC[half]=THalf
MSG0=1
runp 'run po 0 half x; po 0 half x'
MSG0=''
a="msg Cannot load the plugin half ($TMP/half.sh)|"
ok 'a unit that fails after its class: refused each time' '[[ $RCS == 11 && $Q == "$a$a" ]]'

kt_test_section "053: a member's job"
# (TJ: what Read does; jb writes what is left of a job after it)
jb() {
    local v n=0 o=0
    for v in "${!__FV_VW_LIVE[@]}"; do if [[ $v == *fmjob* ]]; then n=$(( n + 1 )); fi; done
    for v in "$TMP"/.kfm-job-*; do if [[ -e $v ]]; then o=$(( o + 1 )); fi; done
    if tjob.isOpen; then v=1; else v=0; fi
    printf 'open=%s dlg=%s views=%s dirs=%s' "$v" "${__FV_FM_JB[dlg]-}" "$n" "$o" > "$TMP/job"
}
TJ='$this.Job "Reading" || return 1; tjob.stage "$TMP" || return 1; tjob.add -- sleep 0.6; tjob.run; printf "run %s box %s;" "$RESULT" "${__FV_FM_JB[dlg]:+1}" >> "$TMP/state"'
for how in end left; do
    rm -f -- "$TMP/state" "$TMP/job"
    if [[ $how == end ]]; then job="$TJ; tjob.end"; t='a job the member ends'; else job=$TJ; t='a job the member leaves open'; fi
    runp "run T_READ_DO=\$job; po 0 tst x" 'wait x' 'run jb' 'key kbDown' 'run dump x'
    rd a "$TMP/state"
    rd b "$TMP/job"
    loadd x
    ok "$t: the box was there; after the call nothing is left, and the keys come to the panel" \
        '[[ $RCS == 0 && $a == "run 0 box 1;" && $b == "open=0 dlg= views=0 dirs=0" && ${A0[I_FOC]} == 1 ]]'
done
rm -f -- "$TMP/state" "$TMP/job"
runp 'run T_READ_DO="$TJ; tjob.end; return 2"; po 0 tst x' 'wait x' 'run jb' 'key kbDown' 'run dump x'
rd b "$TMP/job"
loadd x
ok 'a job, then Esc: no box of kfm left' '[[ $RCS == 2 && $b == "open=0 dlg= views=0 dirs=0" && ${A0[I_FOC]} == 1 && -z $Q ]]'
rm -f -- "$TMP/state"
runp 'run T_READ_DO="\$this.Job a; printf %s \$? >> \"\$TMP/state\"; \$this.Job b; printf %s \$? >> \"\$TMP/state\""; po 0 tst x' 'run jb'
rd a "$TMP/state"
rd b "$TMP/job"
ok 'a second Job in an open one: rc 1' '[[ $a == 01 && $b == "open=0 "* ]]'
rm -f -- "$TMP/state"
runp 'run fv.fm.jobNew mine; po 0 tst x; tjob.isOpen && printf open > "$TMP/state"; fv.fm.jobEnd'
rd a "$TMP/state"
ok 'a job that was open before the call is not ended by it' '[[ $RCS == 0 && $a == open ]]'

kt_test_section "053: an unknown size, time and mode"
tst_unknown() { tst_files "$1"; eval "${1}_size=(4096 '' 40) ${1}_mtime=('' -5 17) ${1}_mode=('' '' 755)"; }
runp 'run T_LIST=tst_unknown; po 0 tst x' 'run fv.fm._set 0 sort size' 'run dump a' 'run fv.fm._set 0 sort mtime' 'run dump b' 'key kbIns' 'key kbIns' \
    'run fv.fm._set 0 mode brief' 'snap 1' 'run fv.fm._set 0 mode full' 'snap 2' 'run fv.fm._set 0 sort name'
load 2
loadd a
a=${A0[I_ROWS]}
loadd b
b=${A0[I_ROWS]}
ok 'sorted by size and by time, the unknown one last; marked, brief and full: nothing on stderr' \
    '[[ $RCS == 0 && $TXT == *zq_notes* && $a == ".. zq_dir zq_run.sh zq_notes" && $b == ".. zq_dir zq_notes zq_run.sh" ]]'

kt_test_section "053: fv.fm._plBad"
P_=__FMPL
# reset [N] — a right listing of N entries
reset() {
    local n=${1-5} i
    __FMPL_name=() __FMPL_kind=() __FMPL_size=() __FMPL_mtime=() __FMPL_mode=() __FMPL_ld=()
    for (( i = 0; i < n; i++ )); do
        __FMPL_name[i]="na me$i" __FMPL_kind[i]=f __FMPL_size[i]=12$i __FMPL_mtime[i]=17$i __FMPL_mode[i]=644
    done
}
W='' C=0
# want RC WHY WHAT — the listing as it is: rc 0 refused with WHY in REPLY, 1 right
want() {
    local r=0
    REPLY=''
    fv.fm._plBad "$P_" || r=$?
    C=$(( C + 1 ))
    if [[ $r != "$1" ]] || { (( $1 == 0 )) && [[ $REPLY != *"$2"* ]]; }; then W+=" $3:$r[$REPLY]"; fi
}
checked() {
    kt_test_start "$1 ($C listings)"
    if [[ -z $W ]] && (( C )); then kt_test_pass ok; else infile; kt_test_fail "$W"; fi
    W='' C=0
}
declare -ga __FMPL_name=() __FMPL_kind=() __FMPL_size=() __FMPL_mtime=() __FMPL_mode=() __FMPL_ld=()
reset 0; want 1 '' none
reset 1; want 1 '' one
for i in 0 2 4; do
    for v in $'a\nb' '*' -x $'\xff\xfe' ' ' '$(x)' ... .x x. $'\001' '\' '['; do reset; __FMPL_name[i]=$v; want 1 '' "name[$i]=$v"; done
    for v in d l o; do reset; __FMPL_kind[i]=$v; want 1 '' "kind[$i]=$v"; done
    for a in size mtime; do
        declare -n A=__FMPL_$a
        for v in '' 0 5 100 123456789012345678; do reset; A[i]=$v; want 1 '' "$a[$i]=$v"; done
        unset -n A
    done
    reset; __FMPL_mtime[i]=-5; want 1 '' "mtime[$i]=-5"
    reset; __FMPL_mtime[i]=-123456789012345678; want 1 '' "mtime[$i]=-18 digits"
    for v in '' 0 0644 100644 7; do reset; __FMPL_mode[i]=$v; want 1 '' "mode[$i]=$v"; done
    for v in '' 1 2; do reset; __FMPL_kind[i]=l __FMPL_ld[i]=$v; want 1 '' "ld[$i]=$v"; done
done
checked 'listings that are right'
for i in 0 2 4; do
    reset; __FMPL_name[i]=''; want 0 'has no name' "name[$i] empty"
    for v in . ..; do reset; __FMPL_name[i]=$v; want 0 'is called . or ..' "name[$i]=$v"; done
    for v in a/b / x/ /x; do reset; __FMPL_name[i]=$v; want 0 'name has a /' "name[$i]=$v"; done
done
checked 'names'
for i in 0 2 4; do
    for v in '' x F ff / f/ /f f/f fd; do reset; __FMPL_kind[i]=$v; want 0 'kind is not' "kind[$i]=$v"; done
done
reset; __FMPL_kind[4]=ff __FMPL_kind[3]=''; want 0 'kind is not' 'ff and an empty one'
checked 'kinds'
for i in 0 2 4; do
    for v in x 1/2 / 01 00 -5 - ' ' ' 1' 1234567890123456789 $'1\n' 1.5 +1; do reset; __FMPL_size[i]=$v; want 0 'size is not' "size[$i]=$v"; done
done
checked 'sizes'
for i in 0 2 4; do
    for v in x 1/2 / 01 00 - --5 5- 1-2 -05 -00 -x '- 1' ' ' 1234567890123456789 -1234567890123456789 $'1\n'; do
        reset; __FMPL_mtime[i]=$v; want 0 'time is not' "mtime[$i]=$v"
    done
done
checked 'times'
for i in 0 2 4; do
    for v in 8 9 1234567 1/2 / x 0x1 -1; do reset; __FMPL_mode[i]=$v; want 0 'mode is not' "mode[$i]=$v"; done
done
checked 'modes'
for i in 0 2 4; do
    for v in 3 0 12 x / '1 2'; do reset; __FMPL_kind[i]=l __FMPL_ld[i]=$v; want 0 'link mark' "ld[$i]=$v"; done
    for v in f d o; do reset; __FMPL_kind[i]=$v __FMPL_ld[i]=1; want 0 'link mark' "ld[$i] on a $v"; done
done
checked 'link marks'
for i in 0 2 4; do
    for a in name kind size mtime mode; do reset; unset "__FMPL_$a[$i]"; want 0 'do not fit' "a hole in $a[$i]"; done
done
for a in name kind size mtime mode; do
    reset; declare -n A=__FMPL_$a; A+=(x); unset -n A; want 0 'do not fit' "a longer $a"
    reset 0; declare -n A=__FMPL_$a; A=(x); unset -n A; want 0 'do not fit' "no entry but a $a"
done
reset; __FMPL_kind[5]=f; unset '__FMPL_kind[2]'; want 0 'do not fit' 'as many kinds, other places'
reset; for a in name kind size mtime mode; do declare -n A=__FMPL_$a; A[7]=${A[4]}; unset 'A[4]'; unset -n A; done; want 0 'do not fit' 'the same hole in all'
reset; __FMPL_ld[5]=1; want 0 'do not fit' 'ld at the count'
reset; __FMPL_ld[9]=''; want 0 'do not fit' 'ld past the count'
reset 0; __FMPL_ld[0]=1; want 0 'do not fit' 'ld without an entry'
checked 'the lists fit each other'
# (the caller's shell: nocasematch, set -u, IFS; a readonly LC_ALL)
shopt -s nocasematch
reset; __FMPL_kind[2]=F; want 0 'kind is not' 'F under nocasematch'
reset; want 1 '' 'a right one under nocasematch'
shopt -q nocasematch || W+=' nocasematch lost'
shopt -u nocasematch
keep=$IFS
IFS=a
reset; want 1 '' 'IFS=a'
[[ $IFS == a ]] || W+=' IFS changed'
IFS=$keep
r=$( set -u; reset 2; unset __FMPL_ld; want 1 '' 'no ld, set -u'; printf '%s' "$W" ) || W+=' died under set -u'
W+=$r
r=$( readonly LC_ALL=C.UTF-8; reset; __FMPL_name[2]=a/b; want 0 'name has' 'readonly LC_ALL'; printf '%s' "$W" )
W+=$r
checked "the caller's shell"
