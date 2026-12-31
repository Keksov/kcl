#!/usr/bin/env bash
# 056_PluginPlace.sh - a plugin's place written as text, `NAME:DATA` (stage P1c;
# plan docs/dev/fm/plugins/PLAN.md §4): fv.fm._goPlace, the typed `cd NAME:DATA`
# and the window of places. The plugin is the tests' own (fm_tstplug.sh), under
# two names. Moving about inside a plugin: 055_PluginGo.sh.

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fm_testlib.sh"
fm_init "$(basename "$0" .sh)" "$@"
source "$FM_TESTS_DIR/fm_steplib.sh"
source "$FM_TESTS_DIR/fm_pluglib.sh"
source "$FM_TESTS_DIR/fm_tstlib.sh"
# (a second name of the same class)
__FV_FM_PLU[two]=$TU __FV_FM_PLC[two]=TTstPlugin

IN='Open1 x|Read1 x|Title1 x|'
# gp N TEXT [ENTRY] — a step's: fv.fm._goPlace; `RC REPLY;` into $TMP/why
gp() {
    local r=0 keep=${RESULT-}
    REPLY=''
    fv.fm._goPlace "$@" || r=$?
    if (( ! r )); then REPLY=''; fi
    printf '%s %s;' "$r" "$REPLY" >> "$TMP/why"
    RESULT=$keep
    unset T_HAS_RC T_OPEN_RC T_OPEN_WHY T_READ_RC T_READ_WHY
}
# runw STEP... — runp; WHY the words of gp
runw() {
    rm -f -- "$TMP/why" "$TMP/loads"
    runp "$@"
    rd WHY "$TMP/why"
}
opened() { local -n __op=$1; [[ ${__op[I_PL]} == "$2" && ${__op[I_PD]} == "$3" && ${__op[I_D]} == "/dev/null/$2" ]]; }

kt_test_section "056: fv.fm._goPlace"
fresh
runw 'run po 0 tst x' 'run fv.fm._focus 0 zq_run.sh; : > "$TMP/loads"' 'run gp 0 tst:x zq_notes' 'run dump a' 'run gp 0 tst:x' 'run dump b'
loadd a; focused A0; f=$REPLY
loadd b; focused A0; g=$REPLY
rd l "$TMP/loads"
ok 'the place the panel shows: nothing is read; ENTRY gets the focus' \
    '[[ $WHY == "0 ;0 ;" && $CALLS == "${IN}Close1|" && -z $Q$l && $f == zq_notes && $g == zq_notes ]]'
runw 'run po 0 tst x' 'run T_HAS_RC=0; gp 0 tst:x/zq_dir zq_notes' 'run dump a' 'run plo 1'
loadd a; focused A0; f=$REPLY
rd p "$TMP/plo.1"
ok 'Has yes: the same object reads, the focus on ENTRY' \
    '[[ $WHY == "0 ;" && $CALLS == "${IN}Has1 x/zq_dir|Read1 x/zq_dir|Title1 x/zq_dir|Close1|" && $p == "1:tst " && -z $Q && $f == zq_notes && ${A0[I_RC]} == "jump||"* ]] && opened A0 tst x/zq_dir'
runw 'run po 0 tst x' 'run gp 0 tst:y zq_notes' 'run dump a' 'run plo 1'
loadd a; focused A0; f=$REPLY
rd p "$TMP/plo.1"
ok 'Has no: a new object, the old one closed after' \
    '[[ $WHY == "0 ;" && $CALLS == "${IN}Has1 y|Open2 y|Read2 y|Title2 y|Close1|Close2|" && $p == "2:tst " && -z $Q && $f == zq_notes ]] && opened A0 tst y'
runw 'run po 0 tst x' 'run T_HAS_RC=0; gp 0 two:z' 'run dump a'
loadd a
ok "another plugin's name: a new object; Has is not asked of this one" \
    '[[ $WHY == "0 ;" && $CALLS == "${IN}Open2 z|Read2 z|Title2 z|Close1|Close2|" && -z $Q ]] && opened A0 two z'
runw 'run po 0 tst x' 'run T_HAS_RC=0; gp 1 tst:q' 'run dump a'
loadd a
ok "from files: a new object; the other panel's is not asked" \
    '[[ $WHY == "0 ;" && $CALLS == "${IN}Open2 q|Read2 q|Title2 q|Close"?\|Close?\| && -z $Q ]] && opened A1 tst q && opened A0 tst x'
MSG0=1
runw 'run po 0 tst x' 'run all b' 'run T_OPEN_RC=1 T_OPEN_WHY=bad; gp 0 tst:y' 'run T_OPEN_RC=2; gp 0 tst:y' \
    'run T_HAS_RC=0 T_READ_RC=1 T_READ_WHY=why; gp 0 tst:y' 'run T_HAS_RC=0 T_READ_RC=2; gp 0 tst:y' 'run all a'
ok 'a failure and Esc: `plugin`, no box of its own, the panel as it was' \
    '[[ $WHY == "1 plugin;1 plugin;1 plugin;1 plugin;" && $Q == "msg Cannot open tst:y: bad|msg Cannot read tst:y: why|" && $CALLS == "${IN}Has1 y|Open2 y|Has1 y|Open3 y|Has1 y|Read1 y|Has1 y|Read1 y|Close1|" ]] && same_all b a'
runw 'run po 0 tst x' 'run all b; : > "$TMP/loads"' 'run T_HAS_RC=0; gp 0 $'"'"'tst:a\nb'"'" 'run all a'
rd l "$TMP/loads"
MSG0=''
ok 'a DATA that is not one line of text: `text`, the box, nothing asked' \
    '[[ $WHY == "1 text;" && $Q == "msg Cannot go to tst: its place is not one line of text|" && $CALLS == "${IN}Close1|" && -z $l ]] && same_all b a'
runw "run gp 0 'tst:a\\b'" 'run dump a' "run T_HAS_RC=0; gp 0 'tst:a:b'" 'run dump b'
loadd a; a=("${A0[@]}")
loadd b
ok 'a `\` stays as it is; only the first `:` parts NAME from DATA' \
    '[[ $WHY == "0 ;0 ;" && $CALLS == "Open1 a\\b|Read1 a\\b|Title1 a\\b|Has1 a:b|Read1 a:b|Title1 a:b|Close1|" && -z $Q ]] && opened a tst "a\\b" && opened A0 tst a:b'
MSG0=1
BADS=(nope:x T:x t:x :x 'a]b:x' '$(touch F):x' TST:x)
steps=()
for t in "${BADS[@]}"; do steps+=("run gp 0 $(printf %q "$t")"); done
rm -f -- F "$TMP/cwd/F"
runw "${steps[@]}" 'run dump a'
MSG0=''
loadd a
w='' q=''
for t in "${BADS[@]}"; do
    w+='1 text;'
    # (`nope:` has the shape of a plugin's name: the box says kfm has none)
    if [[ $t == nope:x ]]; then q+="msg Cannot go to $t: this kfm has no plugin nope|"
    else q+="msg Cannot go to $t: this is not the full path of a folder|"; fi
done
ok 'what is no plugin of the registry is no place: `text`, nothing run' \
    '[[ $WHY == "$w" && $Q == "$q" && -z $CALLS && ! -e F && ! -e $TMP/cwd/F && ${A0[I_D]} == "$D2" ]]'

kt_test_section "056: cd NAME:DATA"
eval "t_ex_$(declare -f fv.fm._exec)"
fv.fm._exec() { printf '%s|' "$3" >> "$TMP/exec"; if [[ -n $NOEXEC ]]; then return 0; fi; t_ex_fv.fm._exec "$@"; }
NOEXEC=''
# (a folder of the name of a place, where the system allows one, and CDPATH to it)
mkdir -p -- "$TMP/cdp/tst:x" "$D2/tst:x" 2>/dev/null || :
CM='run fv.fm._cmRows CMR; printf "%s|" "${CMR[@]}" > "$TMP/state"'
PRE="CDPATH=$TMP/cdp"
rm -f -- "$TMP/exec"
runw 'type cd tst:x' "$ENTER" 'run dump a' "type cd 'tst:a b'" "$ENTER" 'run dump b' 'type cd "tst:a\b"' "$ENTER" 'run dump c' \
    'type cd -- tst:x' "$ENTER" 'run dump d' "$CM"
PRE=''
loadd a; a=("${A0[@]}")
loadd b; b=("${A0[@]}")
loadd c; c=("${A0[@]}")
loadd d
rd h "$TMP/state"
rd x "$TMP/exec"
ok 'the plugin is gone to, DATA as it is, before CDPATH and the folder' \
    'opened a tst x && opened b tst "a b" && opened c tst "a\\b" && opened A0 tst x && [[ -z $Q$x && $CALLS == "${IN}Has1 a b|Open2 a b|Read2 a b|Title2 a b|Close1|Has2 a\\b|Open3 a\\b|"* ]]'
ok 'each line is in the history of the commands as it was typed' \
    '[[ $h == *"cd tst:x|"* && $h == *"cd '"'"'tst:a b'"'"'|"* && $h == *'"'"'cd "tst:a\b"|'"'"'* && $h == *"cd -- tst:x|"* ]]'
if [[ -d $D2/tst:x ]]; then
    runw 'type cd ./tst:x' "$ENTER" 'run dump a'
    loadd a
    ok '`cd ./tst:x` is the folder of that name' '[[ ${A0[I_D]} == "$D2/tst:x" && -z $CALLS$Q ]] && is_files A0'
fi
NOEXEC=1
rm -f -- "$TMP/exec"
runw 'type cd tst:x y' "$ENTER" 'type cd tst:$HOME' "$ENTER" 'type cd tst:a*' "$ENTER" 'run dump a'
NOEXEC=''
loadd a
rd x "$TMP/exec"
ok 'two words, an expansion, a pattern: a command as for any cd' \
    '[[ $x == '"'"'cd tst:x y|cd tst:$HOME|cd tst:a*|'"'"' && -z $CALLS$Q && ${A0[I_D]} == "$D2" ]]'

kt_test_section "056: the window of places"
fresh
seed a tst:x zq_notes
runw "$AD" "$ENTER" 'run dump a'
loadd a; focused A0; f=$REPLY
ok 'Enter on a row of a plugin: it is opened, the focus on the entry' '[[ $CALLS == "${IN}Close1|" && -z $Q && $f == zq_notes ]] && opened A0 tst x'
fresh
seed a tst:x zq_notes
MSG0=1
runw 'run T_OPEN_RC=1' "$AD" "$ENTER" 'snap 1' 'key kbChar y' 'run dump a'
MSG0=''
load 1
loadd a
places a
ok 'it cannot be opened: the row is not asked about and stays' \
    '[[ $Q == "msg Cannot open tst:x: no reason given|" && $TXT != *"from the list"* && $PL == *tst:x:zq_notes* && ${A0[I_D]} == "$D2" ]]'
fresh
runw 'run po 0 tst x' 'run T_HAS_RC=0; gp 0 tst:x/zq_dir' 'run fv.fm._enter 0 1' 'key kbBack' 'type cd '"$FX" "$ENTER"
places a
h=$PL
places b
ok "after all this the panel's history holds the plugin's places, the other panel's none" \
    '[[ $h == *"tst:x/zq_dir:|tst:x:zq_dir|"* && $PL != *tst:* && $h == *fx/other* ]]'
