#!/usr/bin/env bash
# fm_mvoutlib.sh - what 085_PluginMoveOut.sh and 086_PluginMoveOutFault.sh share: F6 in the panel of the tests' plugin
# (fm_tstplug.sh). Not a test file. Sourced after fm_cplib.sh.
#
#   mo STEP...    go, the plugin at x in panel 0, which is active, zq_notes focused; CALLS without the opening and the end
#   FOLD          a code for `gd`: `Get` gives the folder zq_dir with a and in/i, and the two files; FOLD0 the same, not at an end

HAS='zq_other=other zq_sub/' HR='zq_other=other zq_run.sh'
AGAIN='Read1 x|Title1 x|'
CO='Can1 moveout x|Get1 x'
Y='key kbChar y'
ALL3='run fv.fm._markAll 0 1'
F6_=('key kbF6' "$ENTER" "$W")
FOLD0='if [ "${2-}" ]; then mkdir -p -- "$3/zq_dir/in"; echo i > "$3/zq_dir/in/i"; echo a > "$3/zq_dir/a"; echo n > "$3/zq_notes"; echo r > "$3/zq_run.sh"; fi; '
FOLD="${FOLD0}return 0"
mo() {
    go "${PO[0]}" 'run T_DEL_RC=0' "${PO[@]:1}" "$@"
    CALLS=${CALLS#"$IN"} CALLS=${CALLS%'Close1|'}
}
