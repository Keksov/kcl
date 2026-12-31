#!/usr/bin/env bash
# 055_PluginGo.sh - moving about inside a plugin (stage P1c; plan
# docs/dev/fm/plugins/PLAN.md §3.3): Enter, `..`, Backspace, Ctrl+PgUp / PgDn
# and Ctrl+R ask the plugin; what each of them does when the plugin, or the new
# place, fails. The plugin is the tests' own (fm_tstplug.sh), its Enter and Up
# make a small tree. A place written as text (`NAME:DATA`): 056_PluginPlace.sh.

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fm_testlib.sh"
fm_init "$(basename "$0" .sh)" "$@"
source "$FM_TESTS_DIR/fm_steplib.sh"
source "$FM_TESTS_DIR/fm_pluglib.sh"
source "$FM_TESTS_DIR/fm_tstlib.sh"

IN='Open1 x|Read1 x|Title1 x|'
ZQ='run fv.fm._focus 0 zq_dir'
# (DEEP: the panel at x/zq_dir/zq_dir)
DEEP=('run po 0 tst x' "$ZQ" "$ENTER" "$ZQ" "$ENTER")
D_IN="${IN}Enter1 x zq_dir|Read1 x/zq_dir|Title1 x/zq_dir|Enter1 x/zq_dir zq_dir|Read1 x/zq_dir/zq_dir|Title1 x/zq_dir/zq_dir|"
# at_place A0|A1 PLACE [NAME] — the panel shows PLACE, the focus on NAME
at_place() {
    local -n __pl=$1
    if ! [[ ${__pl[I_PL]} == tst && ${__pl[I_PD]} == "$2" && ${__pl[I_TITLE]} == "Tst $2" && ${__pl[I_D]} == /dev/null/tst ]]; then return 1; fi
    if (( $# > 2 )); then focused "$1"; [[ $REPLY == "$3" ]] || return 1; fi
}

kt_test_section "055: into a folder of the plugin and back"
fresh
runp 'run po 0 tst x' "$ZQ" "$ENTER" 'snap 1' 'run dump a' "$ZQ" "$ENTER" 'run dump b' 'key kbBack' 'run dump c' 'key kbBack' 'run dump d' 'snap 2' 'run plo 1'
loadd a; a=("${A0[@]}")
loadd b; b=("${A0[@]}")
loadd c; c=("${A0[@]}")
loadd d; d=("${A0[@]}")
load 1; t1=${ROW[0]}
load 2; t2=${ROW[0]}
rd p "$TMP/plo.1"
ok 'Enter twice, Backspace twice: the calls; Close only at the end' \
    '[[ $CALLS == "${D_IN}Up1 x/zq_dir/zq_dir|Read1 x/zq_dir|Title1 x/zq_dir|Up1 x/zq_dir|Read1 x|Title1 x|Close1|" && $p == "1:tst " && -z $Q ]]'
ok 'the places, the titles on the screen; after a way up the focus is on zq_dir' \
    'at_place a x/zq_dir .. && at_place b x/zq_dir/zq_dir .. && at_place c x/zq_dir zq_dir && at_place d x zq_dir && [[ $t1 == *" Tst x/zq_dir "* && $t2 == *" Tst x "* ]]'
ok "the same object and base all the way; the last way is up, by the plugin's word" \
    '[[ ${a[I_PO]} == *fmplug1 && ${b[I_PO]} == "${a[I_PO]}" && ${d[I_PO]} == "${a[I_PO]}" && ${b[I_BASE]} == "$D2" && ${d[I_RC]} == "up||tst:x/zq_dir|zq_dir|a" ]]'
places a
ok "of the plugin's places the history keeps what the table keeps" '[[ $PL == "fx/other:|tst:x/zq_dir/zq_dir:|tst:x:zq_dir|" ]]'

fresh
runp 'run po 0 tst x' "$ZQ" 'key kbCtrlPgDn' 'run dump a' 'key kbCtrlPgUp' 'run dump b' "$ZQ" 'key kbF3' 'run dump c' \
    'run fv.fm._focus 0 ..' "$ENTER" 'run dump d' 'at zq_dir' "${dbl[@]}" 'run dump e' 'run fv.fm._focus 0 ..' 'key kbCtrlPgDn' 'run dump f'
loadd a; a=("${A0[@]}")
loadd b; b=("${A0[@]}")
loadd c; c=("${A0[@]}")
loadd d; d=("${A0[@]}")
loadd e; e=("${A0[@]}")
loadd f
X='Read1 x/zq_dir|Title1 x/zq_dir|' Y='Read1 x|Title1 x|'
ok 'Ctrl+PgDn, Ctrl+PgUp, F3, Enter on `..`, a double click; Ctrl+PgDn on `..`: nothing' \
    '[[ $CALLS == "${IN}Enter1 x zq_dir|${X}Up1 x/zq_dir|${Y}Enter1 x zq_dir|${X}Up1 x/zq_dir|${Y}Enter1 x zq_dir|${X}Close1|" && -z $Q ]]'
ok 'where each of them leads' \
    'at_place a x/zq_dir && at_place b x zq_dir && at_place c x/zq_dir && at_place d x zq_dir && at_place e x/zq_dir && at_place A0 x/zq_dir ..'

kt_test_section "055: a file is asked too, and nothing is run"
# (the counters of what runs a command; with NOEXEC nothing is run)
eval "t_ex_$(declare -f fv.fm._exec)"
fv.fm._exec() { printf '%s|' "$3" >> "$TMP/exec"; if [[ -n $NOEXEC ]]; then return 0; fi; t_ex_fv.fm._exec "$@"; }
eval "t_sh_$(declare -f fv.fm._shell)"
fv.fm._shell() { printf 'shell|' >> "$TMP/exec"; t_sh_fv.fm._shell "$@"; }
NOEXEC=''
CM='run fv.fm._cmRows CMR; printf %s "${#CMR[@]}" > "$TMP/state"'
rm -f -- "$TMP/exec"
runp 'run po 0 tst x' 'run fv.fm._focus 0 zq_run.sh' "$ENTER" 'run fv.fm._focus 0 zq_notes' "$ENTER" 'key kbCtrlPgDn' "$CM" 'run dump a'
loadd a
rd a "$TMP/state"
rd x "$TMP/exec"
ok 'Enter on a program and on a file: Enter is asked, and nothing else happens' \
    '[[ $CALLS == "${IN}Enter1 x zq_run.sh|Enter1 x zq_notes|Enter1 x zq_notes|Close1|" && -z $Q$x && $a == 0 ]] && at_place A0 x zq_notes'
rm -f -- "$TMP/exec"
runp 'run po 0 tst x' 'run fv.fm._focus 0 zq_run.sh' 'run T_ENTER_RC=0 T_ENTER=x/run' "$ENTER" 'run dump a'
loadd a
rd x "$TMP/exec"
ok 'the plugin says yes for a file: it is entered' \
    '[[ $CALLS == "${IN}Enter1 x zq_run.sh|Read1 x/run|Title1 x/run|Close1|" && -z $Q$x ]] && at_place A0 x/run'
tst_odd() {
    eval "${1}_name=(\$'a\\nb' \$'c\\001d') ${1}_kind=(f d) ${1}_size=(1 1) ${1}_mtime=(1 1) ${1}_mode=(644 755) ${1}_ld=()"
}
runp 'run T_LIST=tst_odd; po 0 tst x' 'run fv.fm._focus 0 $'"'"'a\nb'"'" "$ENTER" 'run fv.fm._focus 0 $'"'"'c\001d'"'" "$ENTER"
ok 'a name with a LF, one with a control character: Enter gets the real name' \
    '[[ $CALLS == "${IN}Enter1 x a"$'"'"'\n'"'"'"b|Enter1 x c"$'"'"'\001'"'"'"d|Close1|" && -z $Q ]]'

kt_test_section "055: Up says no"
# (the folders read, noted among the plugin's calls)
LOGREAD=''
eval "t_rd_$(declare -f fv.fm._read)"
fv.fm._read() { if [[ -n $LOGREAD ]]; then printf 'read %s|' "$2" >> "$TLOG"; fi; t_rd_fv.fm._read "$@"; }
runp 'run T_BASE=$P; po 0 tst x; LOGREAD=1' 'key kbBack' 'run LOGREAD=; plo 1' 'run dump a'
loadd a
focused A0; f=$REPLY
rd p "$TMP/plo.1"
ok 'rc 1: the base folder is read, then Close, once; the focus on the entry of REPLY' \
    '[[ $CALLS == "${IN}Up1 x|read $P|Close1|" && -z $p$Q && ${A0[I_D]} == "$P" && $f == zq_notes ]] && is_files A0'
mkdir -p -- "$P/zq_tmp"
runp 'run T_BASE=$P/zq_tmp; po 0 tst x; rmdir -- "$P/zq_tmp"; LOGREAD=1' 'run fv.fm._focus 0 ..' "$ENTER" 'run LOGREAD=' 'run dump a'
loadd a
ok '... the base folder gone: the climb' '[[ $CALLS == "${IN}Up1 x|read $P/zq_tmp|read $P|Close1|" && -z $Q && ${A0[I_D]} == "$P" ]] && is_files A0'
runp 'run po 0 tst x' 'run T_UP_RC=2 T_UP=no' 'run all b' 'key kbBack' 'run all a'
ok 'rc 2 of Up: nothing' '[[ $CALLS == "${IN}Up1 x|Close1|" && -z $Q ]] && same_all b a'
runp 'run po 0 tst x' 'run T_ENTER_RC=2 T_ENTER=no' "$ZQ" 'run all b' "$ENTER" 'run all a' 'run T_ENTER_RC=1 T_ENTER=' 'run all c' "$ENTER" 'run all d'
ok 'rc 2 of Enter, rc 1 without a reason: nothing' '[[ $CALLS == "${IN}Enter1 x zq_dir|Enter1 x zq_dir|Close1|" && -z $Q ]] && same_all b a && same_all c d'

kt_test_section "055: an error of bash's own in Enter and Up"
MSG0=1
runp 'run po 0 tst x' 'run T_ENTER_RC=1 T_ENTER="bash said"' 'run fv.fm._focus 0 zq_notes' 'run all b' "$ENTER" 'run all a'
ok 'Enter: the box names the entry; the panel stays' \
    '[[ $CALLS == "${IN}Enter1 x zq_notes|Close1|" && $Q == "msg Cannot enter zq_notes: bash said|" ]] && same_all b a'
runp 'run T_BASE=$P; po 0 tst x' 'run T_UP_RC=1 T_UP=oops T_UPR=zq_dir' 'key kbBack' 'run dump a'
loadd a
focused A0; f=$REPLY
ok 'Up: the box, then the base folder, the focus on the entry of REPLY' \
    '[[ $CALLS == "${IN}Up1 x|Close1|" && $Q == "msg Cannot go up: oops|" && ${A0[I_D]} == "$P" && $f == zq_dir ]] && is_files A0'

# (what a printf format would eat, in the entry's name and in the reasons)
ODD='100%s\n%%' WHY_='50%d done\n%s'
tst_fmt() {
    eval "${1}_name=(\"\$ODD\") ${1}_kind=(f) ${1}_size=(1) ${1}_mtime=(1) ${1}_mode=(644) ${1}_ld=()"
}
runp 'run T_LIST=tst_fmt; po 0 tst x' 'run T_ENTER_RC=1 T_ENTER=$WHY_ T_UP_RC=1 T_UP=$WHY_' 'run fv.fm._focus 0 "$ODD"' "$ENTER" 'key kbBack'
MSG0=''
ok 'a name and a reason with %s, %d and a backslash: the boxes show them as they are' \
    '[[ $Q == "msg Cannot enter $ODD: $WHY_|msg Cannot go up: $WHY_|" ]]'

kt_test_section "055: the new place fails"
tst_slash() { tst_files "$1"; eval "${1}_name[1]=a/b"; }
# tryk LABEL CMD... — a step's: CMD with its own log and box file, the panel
# written down before and after; then the knobs as they were
tryk() {
    local l=$1 keep=$ASKED TLOG=$TMP/c.$1
    shift
    : > "$TLOG"
    ASKED=$TMP/q.$l
    : > "$ASKED"
    all "$l.b"
    "$@"
    all "$l.a"
    ASKED=$keep
    unset T_ENTER_RC T_ENTER T_UP_RC T_UP T_UPR T_READ_RC T_READ_WHY T_LIST T_TITLE_RC T_TITLE_WHY
}
EN='fv.fm._enter 0 1' UP='fv.fm._up 0'
CASES=(
    "run T_ENTER_RC=0 T_ENTER=\$'a\\nb'; tryk e_lf $EN"
    "run T_UP_RC=0 T_UP=\$'a\\nb'; tryk u_lf $UP"
)
for k in e u; do
    if [[ $k == e ]]; then c=$EN; else c=$UP; fi
    CASES+=("run T_READ_RC=1 T_READ_WHY=why; tryk ${k}_r1 $c" "run T_READ_RC=1; tryk ${k}_r1n $c" "run T_READ_RC=2; tryk ${k}_r2 $c"
        "run T_LIST=tst_slash; tryk ${k}_bad $c" "run T_TITLE_RC=1 T_TITLE_WHY=notitle; tryk ${k}_t1 $c")
done
# tried TITLE LABEL CALLS BOX
tried() {
    local c q want=$3 box=$4 l=$2
    rd c "$TMP/c.$l"
    rd q "$TMP/q.$l"
    ok "$1" '[[ $c == "$want" && $q == "$box" ]] && same_all "$l.b" "$l.a"'
}
MSG0=1
runp "${DEEP[@]:0:3}" 'run fv.fm._focus 0 zq_notes' 'key kbIns' "$ZQ" "${CASES[@]}" 'key kbBack' 'run dump z'
MSG0=''
loadd z
ok 'after all of them Backspace works, no Close before the end' \
    '[[ $CALLS == "${IN}Enter1 x zq_dir|Read1 x/zq_dir|Title1 x/zq_dir|Up1 x/zq_dir|Read1 x|Title1 x|Close1|" ]] && at_place A0 x zq_dir'
E='Enter1 x/zq_dir zq_dir|' U='Up1 x/zq_dir|'
P1=x/zq_dir/zq_dir
tried 'Enter: a place with a LF' e_lf "$E" 'msg Cannot read tst: its place is not one line of text|'
tried 'Up: a place with a LF' u_lf "$U" 'msg Cannot read tst: its place is not one line of text|'
for k in e u; do
    if [[ $k == e ]]; then c=$E p=$P1 n=Enter; else c=$U p=x n=Up; fi
    r="${c}Read1 $p|"
    tried "$n: Read fails" ${k}_r1 "$r" "msg Cannot read tst:$p: why|"
    tried "$n: Read fails without a reason" ${k}_r1n "$r" "msg Cannot read tst:$p: no reason given|"
    tried "$n: Esc in Read, no box" ${k}_r2 "$r" ''
    tried "$n: the listing is refused" ${k}_bad "$r" "msg Cannot read tst:$p: an entry's name has a /|"
    tried "$n: Title fails" ${k}_t1 "${r}Title1 $p|" "msg Cannot read tst:$p: notitle|"
done

kt_test_section "055: no place can be read any more"
# (two levels deep, every read fails: `..` and
# Ctrl+R show the box; `cd .` leads out)
MSG0=1
runp 'run T_BASE=$P; po 0 tst x' "$ZQ" "$ENTER" "$ZQ" "$ENTER" 'run T_READ_RC=1 T_READ_WHY=gone' 'key kbBack' 'key kbCtrlR' 'run dump a' \
    'type cd .' "$ENTER" 'run dump b' 'type cd -' "$ENTER" 'run dump c'
loadd a; a=("${A0[@]}")
loadd b; b=("${A0[@]}")
loadd c
ok '`..` and Ctrl+R show the box, the panel stays' \
    '[[ $Q == "msg Cannot read tst:x/zq_dir: gone|msg Cannot read tst:x/zq_dir/zq_dir: gone|" ]] && at_place a x/zq_dir/zq_dir'
ok '`cd .` leads to the base folder, Close once' \
    '[[ $CALLS == "${D_IN}Up1 x/zq_dir/zq_dir|Read1 x/zq_dir|Read1 x/zq_dir/zq_dir fresh|Close1|" && ${b[I_D]} == "$P" ]] && is_files b'
ok '`cd -` with a base of Open'"'"'s own: the folder of before the plugin' '[[ ${A0[I_D]} == "$D2" ]]'
runp 'run fv.fm._go 0 "$FX"; fv.fm._go 0 "$D2"' "${DEEP[@]}" 'run T_READ_RC=1' 'key kbBack' 'type cd .' "$ENTER" 'run dump b' 'type cd -' "$ENTER" 'run dump c'
MSG0=''
loadd b; b=("${A0[@]}")
loadd c
ok '... without one: where it would have led from that folder' '[[ ${b[I_D]} == "$D2" && ${A0[I_D]} == "$FX" ]]'

kt_test_section "055: Ctrl+R"
# (NAMES: the listing, a word each; SIZES beside them)
tst_names() {
    local n i=0
    eval "${1}_name=() ${1}_kind=() ${1}_size=() ${1}_mtime=() ${1}_mode=() ${1}_ld=()"
    for n in $NAMES; do
        i=$(( i + 1 ))
        eval "${1}_name+=($n) ${1}_kind+=(f) ${1}_size+=($i) ${1}_mtime+=($i) ${1}_mode+=(644)"
    done
}
T='run T_LIST=tst_names NAMES="a b c d e"; po 0 tst x'
runp "$T" 'run fv.fm._focus 0 b' 'key kbIns' 'run fv.fm._focus 0 d' 'key kbIns' 'run fv.fm._focus 0 c' 'run NAMES="a0 a b c e"' 'key kbCtrlR' 'run dump a'
loadd a
focused A0; f=$REPLY
ok 'Read gets `fresh`; the marks stay on the names still there; the focus on its name' \
    '[[ $CALLS == "${IN}Read1 x fresh|Title1 x|Close1|" && ${A0[I_ROWS]} == ".. a0 a b c e" && ${A0[I_MARKS]} == b && $f == c && -z $Q ]]'
runp "$T" 'run fv.fm._focus 0 c' 'run NAMES="a b d e"' 'key kbCtrlR' 'run dump a' 'run fv.fm._focus 0 e; NAMES="a b"' 'key kbCtrlR' 'run dump b'
loadd a; focused A0; f=$REPLY
loadd b; focused A0; g=$REPLY
ok 'the focused name gone: the same row, clamped' '[[ $f == d && $g == b ]]'
ST_='printf "%s %s|" "${__FV_FM_FOC[0]}" "${__FV_FM_TOP[0]}" >> "$TMP/state"'
tst_long() {
    local i
    for (( i = 100; i < 160; i++ )); do eval "${1}_name+=(e$i) ${1}_kind+=(f) ${1}_size+=(1) ${1}_mtime+=(1) ${1}_mode+=(644)"; done
}
# (five names fewer above the focus)
tst_short() {
    local i
    for (( i = 105; i < 160; i++ )); do eval "${1}_name+=(e$i) ${1}_kind+=(f) ${1}_size+=(1) ${1}_mtime+=(1) ${1}_mode+=(644)"; done
}
rm -f -- "$TMP/state"
runp 'run T_LIST=tst_long; po 0 tst x' 'run fv.fm._focus 0 e130' "run fv.fm._pull 0; $ST_" 'key kbCtrlR' "run fv.fm._pull 0; $ST_" \
    'run T_LIST=tst_short' 'key kbCtrlR' "run fv.fm._pull 0; $ST_"
rd a "$TMP/state"
IFS='| ' read -r f1 t1 f2 t2 f3 t3 _ <<< "$a"
ok 'the top row stays at the same distance, no centring' \
    '[[ $f1 == 31 && $f2 == 31 && $t2 == "$t1" && $f3 == 26 ]] && (( f1 - t1 > 12 && f3 - t3 == f1 - t1 ))'
# (moved by keys: the view knows the row, the panel's variables not yet)
vw() { local -n __v=${__FV_FM_P[0]}_data; printf '%s %s|' "${__v[Focused]}" "${__v[TopItem]}" >> "$TMP/state"; }
rm -f -- "$TMP/state"
runp 'run T_LIST=tst_long; po 0 tst x' 'key kbPgDn' 'key kbPgDn' 'key kbUp' 'run vw' 'key kbCtrlR' 'run vw'
rd a "$TMP/state"
IFS='| ' read -r f1 t1 f2 t2 _ <<< "$a"
ok 'moved by the keys, then Ctrl+R: the same row, the same top row' '[[ $f1 == "$f2" && $t1 == "$t2" ]] && (( f1 > 20 && t1 > 0 ))'
tst_sizes() {
    eval "${1}_name=($NAMES) ${1}_kind=(f f) ${1}_size=($SIZES) ${1}_mtime=(1700000000 1700000000) ${1}_mode=(644 644) ${1}_ld=()"
}
runp 'run T_LIST=tst_sizes NAMES="zqa zqb" SIZES="331 442"; po 0 tst x' 'snap 1' 'run NAMES="zqa zqc" SIZES="775 886"' 'key kbCtrlR' 'snap 2'
load 1; a=$TXT
load 2
# (between the names: 331 may stand in the test folder's own name, on the screen too)
ok 'the sizes on the screen are those of the new read' \
    '[[ $a == *zqa*331*zqb*442* && $TXT == *zqa*775*zqc*886* && $TXT != *zqa*331*zqc* && $TXT != *zqb* ]]'
runp 'run po 0 tst x; __FV_FM_RCD[0]=1 __FV_FM_RCW[0]=up' 'run dump a' 'key kbCtrlR' 'run dump b' 'run __FV_FM_RCD[0]=""'
loadd a; a=${A0[I_RC]}
loadd b
ok 'what "places" knows of the panel stays' '[[ $a == "up|1|"* && ${A0[I_RC]} == "$a" ]]'
runp "$T" 'run fv.fm._set 0 sort size; fv.fm._set 0 rev 1' 'run fv.fm._focus 0 b' 'key kbCtrlR' 'run dump a' 'run printf %s "${__FV_FM_SORT[0]}${__FV_FM_REV[0]}" > "$TMP/state"'
loadd a; focused A0; f=$REPLY
rd a "$TMP/state"
ok 'the sort stays' '[[ ${A0[I_ROWS]} == ".. e d c b a" && $f == b && $a == size1 ]]'
MSG0=1
runp "$T" 'run fv.fm._focus 0 b' 'key kbIns' 'run all b' 'run NAMES="z"; T_READ_RC=1 T_READ_WHY=why' 'key kbCtrlR' 'run all a' \
    'run T_READ_RC=2; all c' 'key kbCtrlR' 'run all d'
MSG0=''
ok 'a failure: the box; Esc: none; rows, marks and focus as they were' \
    '[[ $CALLS == "${IN}Read1 x fresh|Read1 x fresh|Close1|" && $Q == "msg Cannot read tst:x: why|" ]] && same_all b a && same_all c d'
runp 'run fv.fm._go 0 "$P"; : > "$P/zq_seen"' 'key kbCtrlR' 'run dump a'
loadd a
rm -f -- "$P/zq_seen"
ok "Ctrl+R in a folder's panel: the folder is read, no plugin called" '[[ -z $CALLS$Q && " ${A0[I_ROWS]} " == *" zq_seen "* ]]'
runp 'run po 1 tst y' 'run fv.fm._mcmd "$FV_APP" cmFmRead1' 'run po 0 tst x' 'run fv.fm._mcmd "$FV_APP" cmFmRead0'
ok "the menu's Read again, for the other panel and for this one" \
    '[[ $CALLS == "Open1 y|Read1 y|Title1 y|Read1 y fresh|Title1 y|Open2 x|Read2 x|Title2 x|Read2 x fresh|Title2 x|"Close?\|Close?\| && -z $Q ]]'
runp 'run po 0 tst x' 'key kbTab' 'type true' "$ENTER" 'key kbF7' 'type zq_made' "$ENTER" 'wait x'
ok 'a command and F7 in the other panel: no Read' '[[ $CALLS == "${IN}Close1|" && -d $D2/zq_made && -z $Q ]]'
rmdir -- "$D2/zq_made" 2>/dev/null

kt_test_section "055: Ctrl+U, both panels"
runp 'run po 0 tst x' 'key kbCtrlU' 'key kbTab' 'run fv.fm._focus 1 zq_dir' "$ENTER" 'key kbCtrlR' 'key kbBack' 'run dump a'
loadd a
ok 'after Ctrl+U: Enter, Ctrl+R and Backspace go to the object that came along' \
    '[[ $CALLS == "${IN}Enter1 x zq_dir|Read1 x/zq_dir|Title1 x/zq_dir|Read1 x/zq_dir fresh|Title1 x/zq_dir|Up1 x/zq_dir|Read1 x|Title1 x|Close1|" && ${A1[I_PO]} == *fmplug1 ]] && at_place A1 x zq_dir'
runp 'run po 0 tst x' 'run po 1 tst y' "$ZQ" "$ENTER" 'key kbTab' 'run fv.fm._focus 1 zq_dir' "$ENTER" 'run dump a'
loadd a
ok 'one plugin in both panels: each its own object' \
    '[[ $CALLS == *"Enter1 x zq_dir|Read1 x/zq_dir|Title1 x/zq_dir|Enter2 y zq_dir|Read2 y/zq_dir|Title2 y/zq_dir|"* && ${A0[I_PD]} == x/zq_dir && ${A1[I_PD]} == y/zq_dir ]]'

kt_test_section "055: a job in the Read of Enter and of Ctrl+R"
jb() {
    local v n=0
    for v in "${!__FV_VW_LIVE[@]}"; do if [[ $v == *fmjob* ]]; then n=$(( n + 1 )); fi; done
    if tjob.isOpen; then v=1; else v=0; fi
    printf 'open=%s dlg=%s views=%s;' "$v" "${__FV_FM_JB[dlg]-}" "$n" >> "$TMP/job"
}
TJ='$this.Job "Reading" || return 1; tjob.stage "$TMP" || return 1; tjob.add -- sleep 0.6; tjob.run; printf "box %s;" "${__FV_FM_JB[dlg]:+1}" >> "$TMP/state"'
for how in Enter Ctrl+R; do
    rm -f -- "$TMP/state" "$TMP/job"
    k=$ENTER
    if [[ $how == Ctrl+R ]]; then k='key kbCtrlR'; fi
    runp 'run po 0 tst x' "$ZQ" 'run T_READ_DO=$TJ' "$k" 'wait x' 'run jb' 'key kbDown' 'run dump a'
    loadd a
    rd a "$TMP/state"
    rd b "$TMP/job"
    ok "$how: the box was there; then it is gone, and the keys come to the panel" \
        '[[ $a == "box 1;" && $b == "open=0 dlg= views=0;" && ${A0[I_FOC]} != 0 && -z $Q ]]'
done
