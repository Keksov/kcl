#!/usr/bin/env bash
# fm_joblib.sh - what 065_PluginJob.sh and 066_PluginJobEnd.sh share: the tools
# of the test plugin's jobs, what is left of a job, and the members' texts. Not a
# test file. Sourced after fm_tstlib.sh.
#
# Every tool writes its pid to $T_PIDS; `jb` looks that none is alive. A tool
# that waits for a file gives up after 25 s by itself (a broken cancel ends the
# test, it does not hang it).

T_PIDS=$TMP/pids JTMP=$TMP/jt
mkdir -p -- "$JTMP"
export T_PIDS TMPDIR="$JTMP"

# zqlist WAIT STATUS [MSG] — WAIT: seconds, or `@FILE` until FILE is there; then
# the listing on stdout, MSG on stderr, STATUS
T_TOOL=$TMP/zqlist
cat > "$T_TOOL" <<'EOT'
#!/usr/bin/env bash
if [[ -n ${T_PIDS-} ]]; then echo "$BASHPID" >> "$T_PIDS"; fi
if [[ $1 == @* ]]; then
    while [[ ! -e ${1#@} ]] && (( SECONDS < 25 )); do sleep 0.05; done
elif [[ $1 != 0 ]]; then sleep "$1"; fi
printf '%s\n' 'zq_dir d 4096' 'zq_notes f 5' 'zq_run.sh f 40'
if [[ -n ${3-} ]]; then printf '%s\n' "$3" >&2; fi
exit "${2:-0}"
EOT
# zqfail STATUS [MSG] — MSG on stderr, STATUS
F_TOOL=$TMP/zqfail
cat > "$F_TOOL" <<'EOT'
#!/usr/bin/env bash
if [[ -n ${2-} ]]; then printf '%s\n' "$2" >&2; fi
exit "${1:-1}"
EOT
chmod +x "$T_TOOL" "$F_TOOL"
export T_TOOL F_TOOL

# what a member runs: a job of the plugin's (tst_job), a failure told as rc 1
JOB='tst_job || { kk._return "$REPLY"; return 1; }'

# jb NAME — a step's: what is left of a job: open, the box's views, staging
# folders, tools alive
jb() {
    local v n=0 o=0 a=0 p
    for v in "${!__FV_VW_LIVE[@]}"; do if [[ $v == *fmjob* ]]; then n=$(( n + 1 )); fi; done
    for v in "$JTMP"/.kfm-job-*; do if [[ -e $v ]]; then o=$(( o + 1 )); fi; done
    if [[ -f $T_PIDS ]]; then
        while IFS= read -r p; do if [[ -n $p ]] && kill -0 "$p" 2>/dev/null; then a=$(( a + 1 )); fi; done < "$T_PIDS"
    fi
    if tjob.isOpen; then v=1; else v=0; fi
    printf 'open=%s dlg=%s views=%s dirs=%s alive=%s' "$v" "${__FV_FM_JB[dlg]-}" "$n" "$o" "$a" > "$TMP/jb.$1"
}
CLEAN='open=0 dlg= views=0 dirs=0 alive=0'
# (the boxes drawn: a line a run of the box)
eval "t_j_$(declare -f fv.fm._jdlg)"
fv.fm._jdlg() { printf x >> "$TMP/boxes"; t_j_fv.fm._jdlg "$@"; }
# (times a box of this run was run, REPLY)
nbox() { local t=''; { IFS= read -r -d '' t < "$TMP/boxes" || :; } 2>/dev/null; REPLY=${#t}; }
# jrun STEP... — runp with a fresh flag, fresh counters and no tool left over
jrun() {
    rm -f -- "$TMP/flag" "$TMP/boxes" "$T_PIDS" "$TMP"/jb.*
    T_WAIT=0 T_STATUS=0 T_MSG='' T_JTITLE='Tst list'
    runp "$@"
}
FLAG=$TMP/flag
# (a job that waits for the flag)
HOLD='T_WAIT=@$FLAG'
