#!/usr/bin/env bash
# 052_PluginNoGate.sh - the second protection of a plugin's panel (stage P1a;
# plan docs/dev/fm/plugins/PLAN.md, fact F5): the gate (stage P2a, 057_Gate.sh)
# stubbed to yes, every key that
# works on a file, on a panel that shows a plugin (fm_pluglib.sh: its folder
# is /dev/null/tst, its entries are named like real files of the base folder).
# Each key script runs twice: on the base folder shown as files, where it must
# change the tree or the panel's folder (else it never came to its work and
# shows nothing), and on the plugin's panel, where the tree and the folder stay
# and kfm says why.
# Run by a plain user: as root it stays untested (/dev/null is still no folder,
# but nothing here has been tried as root).

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fm_testlib.sh"
fm_init "$(basename "$0" .sh)" "$@"
source "$FM_TESTS_DIR/fm_steplib.sh"
source "$FM_TESTS_DIR/fm_pluglib.sh"

# (the viewer and the editor write into the file they are given)
printf '%s\n' '#!/usr/bin/env bash' 'printf viewed >> "$1"' > "$TMP/pg.sh"
printf '%s\n' '#!/usr/bin/env bash' 'printf edited >> "$1"' > "$TMP/ed.sh"
chmod +x "$TMP/pg.sh" "$TMP/ed.sh"
export PAGER=$TMP/pg.sh VISUAL=$TMP/ed.sh
L=$P R=$D2 S=''

# (no gate: every event goes on, and Space counts)
fv.fm._gate() { :; }
eval "t_can_$(declare -f fv.fm._can)"
fv.fm._can() { if [[ $2 == count ]]; then return 0; fi; t_can_fv.fm._can "$@"; }

# both TITLE ROW CHANGE SAYS STEP... — the focus on ROW of the left panel, then
# the STEPs. CHANGE: what the control must change (`tree`, or the folder the
# left panel ends in). SAYS: on the plugin's panel, a condition on Q (kfm's
# messages), ROW[] / TXT (the screen after the STEPs) and A0[] (dump)
both() {
    local title=$1 name=$2 change=$3 says=$4 before after mode want
    shift 4
    for mode in ctl plug; do
        mk_fx
        fmt_manifest "$FX" before
        local -a pre=()
        if [[ $mode == plug ]]; then pre=('run plug 0'); fi
        rm -f -- "$TMP"/d.*
        run ${pre[@]+"${pre[@]}"} "run fv.fm._focus 0 $name" "$@" 'snap a' 'key kbEsc' 'run dump x'
        fmt_manifest "$FX" after
        loadd x
        load a
        if [[ $mode == ctl ]]; then
            if [[ $change == tree ]]; then want='[[ $before != "$after" ]]'
            else want='[[ $before == "$after" && ${A0[I_D]} == "$change" ]]'; fi
            ok "$title: the control, files, does its work" "$want"
        else
            ok "$title: the plugin's panel, nothing changed, and why" \
                '[[ $before == "$after" && ${A0[I_D]} == /dev/null/tst && ${ST[0]} == /dev/null/tst && ${A0[I_PL]} == tst ]] && '"$says"
        fi
    done
}
# (a text in the box on the screen, whose lines are cut where it is narrow)
NODIR='[[ $Q == "msg Cannot read folder /dev/null/tst: "* ]]'
# (Enter asks the plugin, whose object `plug` does not make: nothing happens)
QUIET='[[ -z $Q ]]'
GONE='[[ $TXT == *"it is no longer there"* ]]'

kt_test_section "052: run, enter, view, edit, new"
both 'Enter on a program' zq_run.sh tree "$QUIET" 'key kbEnter'
both 'Enter on a folder' zq_dir "$P/zq_dir" "$QUIET" 'key kbEnter'
both 'Ctrl+PgDn on a folder' zq_dir "$P/zq_dir" "$QUIET" 'key kbCtrlPgDn'
# (F3 asks the plugin for the file, never the folder)
ASKS='[[ $Q == "msg Cannot view zq_notes: no reason given|" ]]'
both 'F3' zq_notes tree "$ASKS" 'key kbF3'
# (no pager: kbool's own fvdlg, here one that writes into the file it is given)
mkdir -p -- "$TMP/kh/bin"
printf '%s\n' '#!/usr/bin/env bash' 'printf viewed >> "$2"' > "$TMP/kh/bin/fvdlg"
PRE='PAGER=/nonexistent/x KBOOL_HOME=$TMP/kh'
both 'F3, no pager' zq_notes tree "$ASKS" 'key kbF3'
PRE=''
both 'F4' zq_notes tree "$NODIR" 'key kbF4'
both 'Shift+F4, a name' zq_notes tree "$NODIR" 'key kbShiftF4' 'type zq_new' 'key kbEnter'

kt_test_section "052: copy and move, out of the panel and into it"
# (F5 and F6 ask the plugin for the file)
both 'F5 out of the panel' zq_notes tree '[[ $Q == "msg Cannot copy from tst: no reason given|" ]]' 'key kbF5' 'key kbEnter' 'wait x'
both 'F6 out of the panel' zq_notes tree '[[ $Q == "msg Cannot move from tst: no reason given|" ]]' 'key kbF6' 'key kbEnter' 'wait x'
# (into the plugin's panel the box offers nothing: its folder is typed; on files
# the offered folder is taken)
INTO='run if [[ $mode == plug ]]; then TQ=/dev/null/tst; fi'
both 'F5 into the panel' zq_notes tree '[[ $Q == "msg Cannot copy to /dev/null/tst: no such folder"* ]]' \
    'key kbTab' 'run fv.fm._focus 1 zq_other' 'key kbF5' "$INTO" 'key kbEnter' 'wait x'
both 'F6 into the panel' zq_notes tree '[[ $Q == "msg Cannot move to /dev/null/tst: no such folder"* ]]' \
    'key kbTab' 'run fv.fm._focus 1 zq_other' 'key kbF6' "$INTO" 'key kbEnter' 'wait x'

kt_test_section "052: new folder, delete, rename, count"
both 'F7, a name' zq_notes tree '[[ $Q == "msg Cannot create folder zq_new: "* ]]' 'key kbF7' 'type zq_new' 'key kbEnter' 'wait x'
# (there F8 asks the plugin, which is none here)
both 'F8 on a file, yes' zq_notes tree '[[ $Q == "msg Cannot delete from tst: no reason given|" ]]' 'key kbF8' 'key kbChar y' 'wait x'
both 'F8 on a folder, yes' zq_dir tree '[[ $Q == "msg Cannot count in tst: no reason given|" ]]' 'key kbF8' 'key kbChar y' 'key kbChar y' 'wait x'
# (Shift+F6 asks the plugin, which is none here: the name is typed only where there is a box)
both 'Shift+F6, a name' zq_notes tree "$QUIET" \
    'key kbShiftF6' 'run if [[ $mode == ctl ]]; then TQ=zq_renamed; fi' 'key kbEnter' 'wait x'
# (Ctrl+L and Space change nothing in files either: the control is what the
# box counts, and the size in the row. A method of the counting prints when kfm
# runs in a subshell, as here: stdout is not looked at)
count() {   # TITLE ROW WANT-ON-FILES WANT-ON-THE-PLUGIN STEP...
    local title=$1 name=$2 cwant=$3 pwant=$4 mode before after want
    shift 4
    for mode in ctl plug; do
        mk_fx
        fmt_manifest "$FX" before
        local -a pre=()
        if [[ $mode == plug ]]; then pre=('run plug 0'); want=$pwant; else want=$cwant; fi
        rm -f -- "$TMP"/d.*
        run ${pre[@]+"${pre[@]}"} "run fv.fm._focus 0 $name" "$@" 'wait x' 'snap a' 'key kbEsc' 'run dump x'
        fmt_manifest "$FX" after
        loadd x
        load a
        OUT=''
        ok "$title: $mode" '[[ $before == "$after" ]] && '"$want"
    done
}
count 'Ctrl+L' zq_notes '[[ $TXT == *"Files:   1"* && $TXT != *"could not be read"* ]]' \
    '[[ ${A0[I_D]} == /dev/null/tst && ( $TXT == *"A part could not be read"* || $Q == *"Cannot count"* ) ]]' 'key kbCtrlL'
# (the size of zq_dir's one file, 5 bytes; on the plugin's panel none: `>0`)
count 'Space on a folder' zq_dir '[[ $TXT == *"/zq_dir"*"│      5│"* ]]' \
    '[[ ${A0[I_D]} == /dev/null/tst && ${A0[I_MARKS]} == zq_dir && ( $TXT == *"│     >0│"* || $Q == *"Cannot count"* ) ]]' 'key kbChar  '
