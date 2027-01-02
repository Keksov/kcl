#!/usr/bin/env bash
# 010_TerminalGone.sh - kfm is at a server and its viewer has the terminal (F3), then the terminal ends: on Windows by taskkill, as the
# Task Manager does it (no SIGHUP from the runtime: fv.video._hwon, fv.app/tests/019_TerminalGone.sh), and by a SIGHUP on any
# system. ssh is in a group of its own, so no signal of the terminal's reaches it: kfm and its watchdog have to end it. Needs
# script(1) for a pty: none in Git-bash.
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fms_testlib.sh"
fms_init "$(basename "$0" .sh)" "$@"
server
source "$FMS_KCL/fv.video/tests/fvv_pty.sh"
FVP_ROOT=$TMP/pty
mkdir -p "$FVP_ROOT" "$TMP/in" "$TMP/d" "$TMP/to"; D=$(cd "$TMP/d" && pwd -P); echo text > "$D/a.txt"
# (the viewer: it reads the terminal, as less does)
printf '#!%s\nprintf %%s "$$" > "$VW/rpid.v"; ls "$1" > "$VW/shown"; ls -l /proc/self/fd > "$VW/fds" 2>/dev/null; : > "$VW/up"; while IFS= read -r x < /dev/tty; do :; done\n' "$BASH" > "$TMP/vw"; chmod +x "$TMP/vw"
BODY='export KBOOL_IMAGE=off KFM_SETTINGS= PAGER='"$TMP/vw"' VW=$D
if [[ -r /proc/$BASHPID/sid ]]; then sid=$(</proc/$BASHPID/sid); printf "%s" "$(</proc/$sid/ppid)" > "$D/holder"; fi
source '"'$FMS_KCL'"'/fv.fm/fv.fm.sh || exit 91
if [[ -n ${FMSFTP_FILE-} ]]; then __FV_FM_PLU[sftp]=$FMSFTP_FILE; fi
eval "t_i_$(declare -f fv.fm._plShow)"
fv.fm._plShow() { local s=0; t_i_fv.fm._plShow "$@" || s=$?; printf %s "${FV_APP_SHELL_CLOSE[*]}" > "$D/conn"; : > "$D/there"; return "$s"; }
: > "$D/ready"
fv.fm.main '"'$TMP/in' '$TMP/to'"
# gone_ NAME ACT... - the case: what is left of it: the viewer, kfm, ssh, the private folder; VW_: F3's copies
gone_() {
    local i f n=$1
    shift
    : > "$FS_PIDS"
    fvp_case "$n" "$BODY"
    fvp_run "$n" ready sleep:1 "type:cd sftp:me@h:$D\r" wait:there sleep:0.5 'type:\e[B' sleep:0.2 'type:\eOR' wait:up sleep:0.5 "$@" call:soon_
    fvp_file "$n" up; X=$([[ -e $FVP_ROOT/$n/up && -s $FS_PIDS ]] && echo up); fvp_file "$n" gone; X+="$REPLY"
    VW_=$(ls -A "$TMPDIR" | grep -c '^\.kfm-vw-'); kt_test_log "$n: $VW_ copies of F3 left"
    for i in "$TMPDIR"/.kfm-vw-*; do if [[ -d $i ]]; then rm -r -- "$i"; fi; done
}
# (looked at for 10 s; the wrapper itself may have gone with the terminal. F3's copy is not counted: a SIGHUP
# ends kfm where it stands, and its .kfm-vw-... may stay, for an archive as well)
soon_() {
    local i r='' p
    for (( i = 0; i < 100; i++ )); do
        r=''
        for p in "$1/rpid.v" "$1/pid"; do if [[ -s $p ]] && kproc.alive "$(<"$p")"; then r+=" ${p##*/}"; fi; done
        while read -r p; do if kproc.alive "$p"; then r+=" ssh"; fi; done < "$FS_PIDS"
        r+=" $(ls -A "$TMPDIR" | grep -vE '^(sh-np\.|\.kfm-vw-)' | tr '\n' ' ')"
        if [[ $r == ' ' ]]; then break; fi
        sleep 0.1
    done
    printf %s "$r" > "$1/gone"
    : > "$1/done"
}
fv.fm._plLoad sftp

kt_test_section "010: the terminal ends while F3 is open and the connection lives"
T1="ended by Windows: no viewer, no kfm, no ssh, no private folder"
T2="a SIGHUP to kfm and the viewer: the same"
T3="the viewer has no descriptor of the connection"
if ! fvp_detect; then for t in "$T1" "$T2" "$T3"; do skip "$t" "$FVP_WHY"; done
else
    fs
    if (( WIN )); then gone_ win call:fvp_termkill; is "$T1" "$X" 'up '; else skip "$T1" "not a runtime on Windows"; fi
    hup_() { kill -HUP "$(<"$1/rpid.v")" "$(<"$1/pid")"; }
    gone_ hup call:hup_; is "$T2" "$X" 'up '
    fvp_file hup fds
    if [[ -z $REPLY ]]; then skip "$T3" "no /proc here"; else
        f=$REPLY r=''; fvp_file hup conn
        for i in $REPLY; do if [[ $f == *" $i -> pipe"* ]]; then r+="$i "; fi; done
        is "$T3" "$(wc -w <<< "$REPLY" | tr -d ' ') $r" '3 '
    fi
fi
t_done
kt_test_log "010_TerminalGone.sh completed"
