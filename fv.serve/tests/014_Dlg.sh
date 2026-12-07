#!/usr/bin/env bash
# 014_Dlg.sh - one-command dialogs (P5_DESIGN.md P5-9, §2.1 row dlg, §5.1
# row answer, §4.5, §6.3; stage 5b-2; the design's row 005b — ktests picks
# up NNN_*.sh only): headless sessions in this shell (fv.serve.main) over
# command files:
#   * each fv.dlg widget (msgbox, yesno, inputbox, passwordbox, menu,
#     checklist, radiolist, textbox; the infobox) driven by press / type
#     inside the dialog's loop, the answer's fields (RC, RESULT, one field
#     per tag, escaped on the wire), the id taken while it runs and freed
#     after;
#   * the refusals before any screen change: the gauge (`refused`), a
#     malformed call / --help (`bad-args`, fv.dlg's words), the result fd
#     options and the terminal options (`refused`: --stdout, --output-fd 1,
#     --fv-headless, --fv-keys …), the id checks; fv.dlg's own refusal after
#     the parse (a textbox's missing file): `answer ID 255`, its line on
#     stderr, nothing more on stdout;
#   * ARGV as data: code-looking words shown and answered verbatim, nothing
#     run; an empty field an empty word;
#   * the foreign loop (P5-15): `loop modal 0 D`, the whitelisted verbs
#     answered inside (sync, get, dump), others `blocked` and run after; a
#     `dlg` sent while a `dlg` runs is blocked; no marks from the dialog's
#     loop; quit / stdin's end inside a dlg (`answer ID 255` first, then an
#     exec's `result`, then bye); a dlg inside an exec'd dialog.

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fvserve_testlib.sh"
fvsv_init "$(basename "$0" .sh)" "$@"

TMP=$FVW_TMP
T=$'\t'
H='hello⇥fvserve⇥1⇥80⇥24'
Q='bye⇥quit'
L1='loop⇥server⇥1⇥1' L2='loop⇥server⇥1⇥2'
D1="dialog${T}d1${T}${T}${T}40${T}10${T}One"

# case_ TITLE WANT LINE... — one session over LINE... (stdin a file), FVSV_OUT == WANT
case_() {
    local t=$1 w=$2
    shift 2
    printf '%s\n' "$@" > "$TMP/c.cmds"
    fvsv_main "$TMP/c.cmds"
    fvsv_check "$t" "$w"
}
# held / unheld / hcase — stdin held open after LINE... (the writer's end
# mark awaited), the scripted terminal EVS once the lines are read (fvsv_events:
# the gate; its 'run t_quit' ends the session)
HFD='' HPID=''
held() {
    local i
    rm -f "$TMP/held.done"
    exec {HFD}< <(printf '%s\n' "$@"; : > "$TMP/held.done"; exec sleep 30)
    HPID=$!
    for (( i = 0; i < 500; i++ )); do [[ -e $TMP/held.done ]] && break; sleep 0.01; done
}
unheld() {
    exec {HFD}<&-
    kill "$HPID" 2>/dev/null
    HFD='' HPID=''
}
t_quit() { __FVS_QUIT=quit; }
EVS=()
hcase() {
    local t=$1 w=$2
    shift 2
    held "$@"
    fvsv_events $# "${EVS[@]}"
    fvsv_main "&$HFD"
    fva_noevents
    unheld
    fvsv_check "$t" "$w"
}
# t14_xcmd — `tsee N TEXT` → `see N 1|0` (TEXT on the screen's row N);
# `tfind TEXT` → `find 1|0` (TEXT on any row); `tmk` → `mk DEPTHS`; then
# fvsv_xcmd's
t14_xcmd() {
    local i r=0
    case ${__FVS_F[0]} in
        tsee) fv.video.getRow "${__FVS_F[1]}"; if [[ $RESULT == *"${__FVS_F[2]}"* ]]; then r=1; fi; fv.serve._out see "${__FVS_F[1]}" "$r" ;;
        tfind)
            for (( i = 0; i < FV_SCREEN_H; i++ )); do fv.video.getRow "$i"; if [[ $RESULT == *"${__FVS_F[1]}"* ]]; then r=1; fi; done
            fv.serve._out find "$r" ;;
        tmk) fv.serve._out mk "${!__FVS_MK[*]}" ;;
        *) fvsv_xcmd ;;
    esac
}
# tlook on|off — t14_xcmd's commands (and tsee / tfind as foreign-loop
# verbs: they only read the screen, so they run inside the dialog's loop)
tlook() {
    if [ "$1" = on ]; then __FVS_XCMD=t14_xcmd __FVS_FOK[xtsee]=1 __FVS_FOK[xtfind]=1
    else __FVS_XCMD=''; unset -v '__FVS_FOK[xtsee]' '__FVS_FOK[xtfind]'; fi
}

kt_test_section "014: each widget"
case_ "msgbox: Enter -> answer 0, no text; the id free after (the same id again, get -> unknown-id)" \
    "$H|answer⇥m⇥0⇥\-|answer⇥m⇥0⇥\-|error⇥5⇥unknown-id⇥m|$Q" \
    "dlg${T}m${T}--msgbox${T}Hello${T}0${T}0" "press${T}kbEnter" "dlg${T}m${T}--msgbox${T}Again${T}0${T}0" "press${T}kbEnter" \
    "get${T}m" quit
case_ "msgbox: Esc -> 255" "$H|answer⇥m⇥255⇥\-|$Q" "dlg${T}m${T}--msgbox${T}Hello${T}0${T}0" "press${T}kbEsc" quit
case_ "yesno: Enter (Yes) -> 0; Tab Enter (No) -> 1; --defaultno Enter -> 1; Esc -> 255" \
    "$H|answer⇥y⇥0⇥\-|answer⇥y⇥1⇥\-|answer⇥y⇥1⇥\-|answer⇥y⇥255⇥\-|$Q" \
    "dlg${T}y${T}--yesno${T}Sure?${T}0${T}0" "press${T}kbEnter" \
    "dlg${T}y${T}--yesno${T}Sure?${T}0${T}0" "press${T}kbTab${T}kbEnter" \
    "dlg${T}y${T}--defaultno${T}--yesno${T}Sure?${T}0${T}0" "press${T}kbEnter" \
    "dlg${T}y${T}--yesno${T}Sure?${T}0${T}0" "press${T}kbEsc" quit
case_ "inputbox: INIT replaced by the first key, typed text -> answer 0 TEXT; Esc -> 255 and no text" \
    "$H|answer⇥i⇥0⇥bob|answer⇥i⇥255⇥\-|$Q" \
    "dlg${T}i${T}--inputbox${T}Name:${T}0${T}0${T}init" "type${T}bob" "press${T}kbEnter" \
    "dlg${T}i${T}--inputbox${T}Name:${T}0${T}0" "type${T}x" "press${T}kbEsc" quit
tlook on
case_ "passwordbox: the typed text answered, stars on the screen (not the text)" \
    "$H|find⇥1|find⇥0|answer⇥p⇥0⇥s3cret|$Q" \
    "dlg${T}p${T}--passwordbox${T}Password:${T}0${T}0" "type${T}s3cret" "tfind${T}******" "tfind${T}s3cret" "press${T}kbEnter" quit
tlook off
case_ "menu: Down Enter -> answer 0 b, the tag one field; Esc -> 255, no tag" \
    "$H|answer⇥mn⇥0⇥b⇥b|answer⇥mn⇥255⇥\-|$Q" \
    "dlg${T}mn${T}--menu${T}Pick${T}0${T}0${T}0${T}a${T}Apple${T}b${T}Banana" "press${T}kbDown${T}kbEnter" \
    "dlg${T}mn${T}--menu${T}Pick${T}0${T}0${T}0${T}a${T}Apple${T}b${T}Banana" "press${T}kbEsc" quit
case_ "checklist: Down Space toggles vim on -> answer 0 with whiptail's form, each tag one field" \
    "$H|answer⇥c⇥0⇥\"git\" \"vim\" \"curl\"⇥git⇥vim⇥curl|$Q" \
    "dlg${T}c${T}--checklist${T}Pkgs${T}0${T}0${T}0${T}git${T}Git${T}on${T}vim${T}Vim${T}off${T}curl${T}curl${T}on" \
    "press${T}kbDown" "type${T} " "press${T}kbEnter" quit
case_ "checklist --separate-output: the lines form (LF escaped on the wire); tags with a TAB and a backslash escaped, one field each" \
    "$H|answer⇥c⇥0⇥a\\tb\\nc\\\\d\\n⇥a\\tb⇥c\\\\d|$Q" \
    "dlg${T}c${T}--separate-output${T}--checklist${T}Pkgs${T}0${T}0${T}0${T}a\\tb${T}One${T}on${T}c\\\\d${T}Two${T}on" \
    "press${T}kbEnter" quit
case_ "radiolist: Down Space chooses two -> answer 0 two two" \
    "$H|answer⇥r⇥0⇥two⇥two|$Q" \
    "dlg${T}r${T}--radiolist${T}Pick${T}0${T}0${T}0${T}one${T}One${T}on${T}two${T}Two${T}off" "press${T}kbDown" "type${T} " "press${T}kbEnter" quit
printf 'line one\nline zq9\n' > "$TMP/tb.txt"
tlook on
case_ "textbox: the file shown (dump inside the dialog), Enter -> answer 0" \
    "$H|find⇥1|answer⇥t⇥0⇥\-|$Q" "dlg${T}t${T}--textbox${T}$TMP/tb.txt${T}0${T}0" "tfind${T}line zq9" "press${T}kbEnter" quit
case_ "infobox: answered at once (0), left on the desktop until the next dialog" \
    "$H|answer⇥n⇥0⇥\-|find⇥1|answer⇥m⇥0⇥\-|find⇥0|$Q" \
    "dlg${T}n${T}--infobox${T}Waitq7${T}0${T}0" "tfind${T}Waitq7" "dlg${T}m${T}--msgbox${T}Hi${T}0${T}0" "press${T}kbEnter" "tfind${T}Waitq7" quit
tlook off
kt_test_start "textbox of a missing file: answer 255 (fv.dlg's refusal after the parse), its line on stderr, stdout only event lines"
printf '%s\n' "dlg${T}t${T}--textbox${T}$TMP/nope.txt${T}0${T}0" "sync${T}s" quit > "$TMP/c.cmds"
fvsv_main "$TMP/c.cmds" 2> "$TMP/e.txt"
e=$(<"$TMP/e.txt")
if [[ $FVSV_OUT == "$H|answer⇥t⇥255⇥\-|sync⇥s|$Q" && $e == 'fv.dlg.run: '*nope.txt* ]]; then kt_test_pass "$e"; else kt_test_fail "out [$FVSV_OUT] err [$e]"; fi

kt_test_section "014: the refusals (before any screen change)"
case_ "the gauge: refused (§1.5), the id free after it" \
    "$H|error⇥1⇥refused⇥a gauge in dlg (the server reads no percentages)|answer⇥g⇥0⇥\-|$Q" \
    "dlg${T}g${T}--gauge${T}Copying${T}0${T}0${T}10" "dlg${T}g${T}--msgbox${T}ok${T}0${T}0" "press${T}kbEnter" quit
case_ "a malformed call: bad-args with fv.dlg's words (no widget, a missing positional, an unknown option, a bad size, an option without its value)" \
    "$H|error⇥1⇥bad-args⇥no widget (--msgbox, --yesno, --infobox, --inputbox, --passwordbox, --menu, --checklist, --radiolist, --gauge, --textbox)|error⇥2⇥bad-args⇥'--msgbox' needs TEXT HEIGHT WIDTH (got 1 of 3)|error⇥3⇥bad-args⇥unknown option '--bogus'|error⇥4⇥bad-args⇥HEIGHT must be an integer (got 'x')|error⇥5⇥bad-args⇥option '--title' needs a value|$Q" \
    "dlg${T}x" "dlg${T}x${T}--msgbox${T}Hi" "dlg${T}x${T}--bogus" "dlg${T}x${T}--msgbox${T}Hi${T}x${T}0" "dlg${T}x${T}--msgbox${T}Hi${T}0${T}0${T}--title" quit
case_ "--help / --version: bad-args (the command's)" \
    "$H|error⇥1⇥bad-args⇥'--help' is for the command (fvdlg)|error⇥2⇥bad-args⇥'--version' is for the command (fvdlg)|$Q" \
    "dlg${T}x${T}--help" "dlg${T}x${T}--msgbox${T}Hi${T}0${T}0${T}--version" quit
case_ "the result's fd (--stdout, --stderr, --output-fd 1): refused, nothing on stdout but the error lines" \
    "$H|error⇥1⇥refused⇥--stdout / --stderr / --output-fd: the result is the answer line|error⇥2⇥refused⇥--stdout / --stderr / --output-fd: the result is the answer line|error⇥3⇥refused⇥--stdout / --stderr / --output-fd: the result is the answer line|$Q" \
    "dlg${T}x${T}--stdout${T}--inputbox${T}N${T}0${T}0${T}v" "dlg${T}x${T}--stderr${T}--msgbox${T}N${T}0${T}0" "dlg${T}x${T}--output-fd${T}1${T}--msgbox${T}N${T}0${T}0" quit
HL='bad-args⇥--fv-keys, --fv-size, --fv-out and --fv-times are for --fv-headless'
case_ "the terminal's options in ARGV never reach fv.dlg's face: refused (--fv-headless, with --fv-out / --fv-times / --fv-keys too; --fv-screen, --fv-mouse, --ascii-lines, --fv-ascii); alone --fv-keys / --fv-size / --fv-out / --fv-times are fv.dlg's bad-args" \
    "$H|error⇥1⇥refused⇥--fv-headless belongs to the server|error⇥2⇥refused⇥--fv-headless belongs to the server|error⇥3⇥refused⇥--fv-headless belongs to the server|error⇥4⇥$HL|error⇥5⇥$HL|error⇥6⇥$HL|error⇥7⇥$HL|error⇥8⇥refused⇥--fv-screen belongs to the server|error⇥9⇥refused⇥--fv-mouse belongs to the server|error⇥10⇥refused⇥--fv-ascii / --ascii-lines belongs to the server|error⇥11⇥refused⇥--fv-ascii / --ascii-lines belongs to the server|$Q" \
    "dlg${T}x${T}--fv-headless${T}--msgbox${T}N${T}0${T}0" "dlg${T}x${T}--msgbox${T}N${T}0${T}0${T}--fv-headless${T}--fv-out${T}$TMP/o" \
    "dlg${T}x${T}--fv-headless${T}--fv-times${T}$TMP/t${T}--fv-keys${T}$TMP/k${T}--msgbox${T}N${T}0${T}0" \
    "dlg${T}x${T}--fv-keys${T}$TMP/k${T}--msgbox${T}N${T}0${T}0" "dlg${T}x${T}--fv-size=20x5${T}--msgbox${T}N${T}0${T}0" \
    "dlg${T}x${T}--msgbox${T}N${T}0${T}0${T}--fv-out${T}$TMP/o" "dlg${T}x${T}--fv-times${T}$TMP/t${T}--msgbox${T}N${T}0${T}0" \
    "dlg${T}x${T}--fv-screen${T}main${T}--msgbox${T}N${T}0${T}0" "dlg${T}x${T}--fv-mouse${T}off${T}--msgbox${T}N${T}0${T}0" \
    "dlg${T}x${T}--ascii-lines${T}--msgbox${T}N${T}0${T}0" "dlg${T}x${T}--fv-ascii${T}--msgbox${T}N${T}0${T}0" quit
kt_test_start "no file named by a refused option was made (--fv-out, --fv-times)"
if [[ ! -e $TMP/o && ! -e $TMP/t ]]; then kt_test_pass ok; else kt_test_fail "$(ls "$TMP")"; fi
case_ "the id: none, a bad one, one in use by a view (id-in-use); the checks come first (a bad call with a bad id: bad-id)" \
    "$H|error⇥1⇥bad-id⇥\-|error⇥2⇥bad-id⇥a b|error⇥4⇥id-in-use⇥w|error⇥5⇥bad-id⇥1x|$Q" \
    "dlg" "dlg${T}a b${T}--msgbox${T}N${T}0${T}0" "window${T}w${T}0${T}0${T}20${T}6${T}W" "dlg${T}w${T}--msgbox${T}N${T}0${T}0" \
    "dlg${T}1x${T}--gauge" quit

kt_test_section "014: ARGV is data (§6.3)"
rm -f "$TMP/P"
tlook on
case_ "code-looking words: shown and answered verbatim, nothing run (the text, the title, INIT, a menu's tags)" \
    "$H|find⇥1|find⇥1|answer⇥i⇥0⇥\`touch $TMP/P\`|answer⇥mn⇥0⇥a[\$(touch $TMP/P)]⇥a[\$(touch $TMP/P)]|$Q" \
    "dlg${T}i${T}--title${T}\$(touch $TMP/P)${T}--inputbox${T};touch $TMP/P${T}0${T}0${T}\`touch $TMP/P\`" \
    "tfind${T}\$(touch" "tfind${T};touch" "press${T}kbEnter" \
    "dlg${T}mn${T}--menu${T}%n%s${T}0${T}0${T}0${T}a[\$(touch $TMP/P)]${T}*${T}-n${T}--" "press${T}kbEnter" quit
tlook off
kt_test_start "nothing ran: no file P"
if [[ ! -e $TMP/P ]]; then kt_test_pass ok; else kt_test_fail "P exists"; fi
case_ "an empty field (\\-) is an empty word: an empty prompt, an empty INIT, an empty --title" \
    "$H|answer⇥e⇥0⇥\-|answer⇥e⇥0⇥z|$Q" \
    "dlg${T}e${T}--title${T}\\-${T}--inputbox${T}\\-${T}0${T}0${T}\\-" "press${T}kbEnter" \
    "dlg${T}e${T}--inputbox${T}${T}0${T}0${T}" "type${T}z" "press${T}kbEnter" quit
case_ "option words in ARGV follow fv.dlg's parser: a menu tag '--title' after '--', TEXT '--title' (a fixed positional) are data; INIT '--msgbox' is a second widget (bad-args)" \
    "$H|answer⇥mn⇥0⇥--title⇥--title|answer⇥m⇥0⇥\-|error⇥5⇥bad-args⇥one widget per call ('--msgbox' after '--inputbox'); --and-widget is not supported|$Q" \
    "dlg${T}mn${T}--menu${T}P${T}0${T}0${T}0${T}--${T}--title${T}x" "press${T}kbEnter" "dlg${T}m${T}--msgbox${T}--title${T}0${T}0" "press${T}kbEnter" \
    "dlg${T}i${T}--inputbox${T}P${T}0${T}0${T}--msgbox" quit

kt_test_section "014: the foreign loop (P5-15) and the exec stack"
fvsv_hooks on
tlook on
case_ "inside a dlg: 'modal'; sync, get and a look at the screen answered there; a key no view takes (F6) gives no key event, no mark from the dialog's loop; the next line runs after the answer" \
    "$H|$L1|loop⇥modal⇥0⇥1|sync⇥in|value⇥q⇥\-|find⇥1|answer⇥m⇥255⇥\-|note⇥after|mk⇥\-|$Q" \
    "dialog${T}w${T}0${T}0${T}20${T}6${T}W" "input${T}q${T}w${T}1${T}1${T}10${T}20" \
    "dlg${T}m${T}--msgbox${T}Hello${T}0${T}0" "sync${T}in" "get${T}q" "tfind${T}Hello" "press${T}kbF6${T}kbEsc" "note${T}after" tmk quit
fvsv_hooks off
tlook off
case_ "a dlg sent while a dlg runs: blocked (once); stdin's end with that blocked head ends both (answer 255), bye eof" \
    "$H|blocked⇥2⇥dlg⇥modal|answer⇥a⇥255⇥\-|bye⇥eof" \
    "dlg${T}a${T}--msgbox${T}A${T}0${T}0" "dlg${T}b${T}--msgbox${T}B${T}0${T}0" "press${T}kbEnter"
EVS=(nothing nothing 'key kbEnter' nothing 'key kbEnter' 'run t_quit' nothing)
hcase "a dlg sent while a dlg runs: blocked, then run after the first's answer (the terminal's Enter ends each)" \
    "$H|blocked⇥2⇥dlg⇥modal|answer⇥a⇥0⇥\-|answer⇥b⇥0⇥\-|$Q" \
    "dlg${T}a${T}--msgbox${T}A${T}0${T}0" "dlg${T}b${T}--msgbox${T}B${T}0${T}0"
case_ "quit inside a dlg: answer 255 first, then bye; the lines after quit not run" \
    "$H|answer⇥a⇥255⇥\-|$Q" "dlg${T}a${T}--inputbox${T}A${T}0${T}0" "type${T}x" quit "sync${T}never"
case_ "quit behind a blocked line inside a dlg: ends both at once (no blocked line)" \
    "$H|answer⇥a⇥255⇥\-|$Q" "dlg${T}a${T}--msgbox${T}A${T}0${T}0" "window${T}w${T}0${T}0${T}20${T}6${T}W" quit
case_ "stdin's end inside a dlg: answer 255, bye eof" "$H|answer⇥a⇥255⇥\-|bye⇥eof" "dlg${T}a${T}--msgbox${T}A${T}0${T}0"
A=("$D1" "input${T}in${T}d1${T}2${T}1${T}20${T}32" "exec${T}d1")
fvsv_hooks on
case_ "a dlg inside an exec'd dialog: 'modal' at depth 2; answered; the exec goes on (typing reaches its input), then its result" \
    "$H|$L1|$L2|loop⇥modal⇥0⇥2|answer⇥m⇥0⇥b⇥b|changed⇥d1⇥in⇥x|$L2|result⇥d1⇥cmCancel⇥in⇥x|$Q" \
    "${A[@]}" "dlg${T}m${T}--menu${T}P${T}0${T}0${T}0${T}a${T}A${T}b${T}B" "press${T}kbDown${T}kbEnter" "type${T}x" "press${T}kbEsc" quit
fvsv_hooks off
case_ "quit inside a dlg inside an exec: answer 255, then the exec's result cmCancel, then bye" \
    "$H|answer⇥m⇥255⇥\-|result⇥d1⇥cmCancel⇥in⇥\-|$Q" "${A[@]}" "dlg${T}m${T}--msgbox${T}M${T}0${T}0" quit
case_ "stdin's end inside a dlg inside an exec: the same, bye eof" \
    "$H|answer⇥m⇥255⇥\-|result⇥d1⇥cmCancel⇥in⇥\-|bye⇥eof" "${A[@]}" "dlg${T}m${T}--msgbox${T}M${T}0${T}0"
kt_test_start "no application (the in-process driver): dlg refused (no desktop; fv.dlg would start its own on the terminal), the id free"
fvsv_run "dlg${T}m${T}--msgbox${T}M${T}0${T}0"$'\n'"dlg${T}m${T}--bogus"$'\n'
fvsv_state
if [[ $FVSV_OUT == 'error⇥1⇥refused⇥no desktop|error⇥2⇥refused⇥no desktop' && $REPLY == *'ids: v2id:0' ]]; then kt_test_pass ok; else kt_test_fail "$FVSV_OUT / $REPLY"; fi
fv.serve._reset

kt_test_log "014_Dlg.sh completed"
