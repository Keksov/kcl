#!/usr/bin/env bash
# Ends - what is left, and when: an Esc while an answer is awaited, Close, two objects, a background
# program of the caller's, a subshell, a shell killed with -9.
source "$(dirname "${BASH_SOURCE[0]}")/trm_testlib.sh"
t_init Ends "$0" "$@"
D=$TMP/d
mkdir "$D" "$TMP/slow"; : > "$D/f"
# (a stat that sleeps in D: what runs at the other end when it is not waited for any more)
printf '#!/bin/sh\ncase $* in *" -- /"*|*" %%f /"*|*" %%z /"*) exit 0 ;; esac\necho $$ >> "%s"\nexec sleep 50\n' "$FS_PIDS" > "$TMP/slow/stat"; chmod +x "$TMP/slow/stat"
# soon WHAT MS MAX - a time; counts only when it is far off: other programs run here too
soon() { if (( $2 <= $3 )); then is "$1" yes yes; else is "$1" "$2 ms" "$3 ms at most"; fi; }
N=()

kt_test_section "005: an Esc"
TRemote.new r
r.Init host
esc() { ms; if (( REPLY - T0 > 700 )); then T1=$REPLY; tjob.cancel; fi; }
wait_() { while tjob.isRunning; do tjob.poll; esc; sleep 0.02; done; }
declare -a W=()
for how in list count first; do
    fs FS_PATH="$TMP/slow"; if [[ $how == first ]]; then fs FS_DO=stall; fi
    : > "$FS_PIDS"; : > "$TMP/o"
    if [[ $how == first ]]; then r.Start; r.WaitJob W; else r.Connect; fi
    if [[ $how == list ]]; then r.ListJob "$D" W; elif [[ $how == count ]]; then r.CountJob "$D" N W; fi
    tjob.new; tjob.onWait wait_; tjob.add -o "$TMP/o" "${W[@]}"
    ms; T0=$REPLY; T1=$REPLY
    c=0; tjob.run || c=$?; ms; a=$(( REPLY - T1 )); tjob.end
    n=$(grep -c . "$FS_PIDS")
    call r.IsReady
    is "$how: cancelled; not ready" "$c $R" '1 1 old|old'
    soon "... back within a second" "$a" 1500
    ended; is "... and nothing of it runs at the other end" "$n $R" "2 "
    r.Close
done

kt_test_section "005: Close"
fs
call r.Close; is "Close of one that is closed" "$R" '0 old|old'
TRemote.new q
call q.Close; is "... of one that never was anything" "$R" '0 old|old'
r.Connect; ms; a=$REPLY; call r.Close; ms; is "Close" "$R $(ls -A "$TMPDIR")" '0 old|old '
soon "... within a second" $(( REPLY - a )) 1000
ended; is "... ssh has gone" "$R" ''
r.Start; call r.Close; is "... right behind Start" "$R $(ls -A "$TMPDIR")" '0 old|old '
ended; is "... ssh has gone" "$R" ''
r.Start; r.Start; r.Connect; r.Connect; call r.IsReady; is "Start again ends the one before" "$R" '0 old|old'
n=0; while read -r p; do if kproc.alive "$p"; then n=$(( n + 1 )); fi; done < "$FS_PIDS"; is "... one ssh runs" "$n" 1
kill -9 "${r_data[_pid]}"; sleep 0.3
call r.IsReady; is "an ssh that was killed: not ready" "$R" '1 old|old'
r.Connect; kill -9 "${r_data[_wp]}"; sleep 0.3
call r.List "$D" A; is "the watchdog killed: the connection works" "${R%%|*}" '0 1'
call r.Close; is "... and Close removes the folder" "$R $(ls -A "$TMPDIR")" '0 old|old '

kt_test_section "005: two"
q.Init me@other; r.Connect; q.Connect
r.List "$D" A; q.List "$TMP" B; is "each answers its own question" "${A_name[*]} ${B_name[*]}" "f d o pids said slow ssh t"
declare -a V=(); : > "$TMP/o1"; : > "$TMP/o2"
r.ListJob "$D" W; q.ListJob "$TMP/slow" V
tjob.new; tjob.add -o "$TMP/o1" "${W[@]}"; tjob.add -o "$TMP/o2" "${V[@]}"; tjob.run; tjob.end
q.ListRead "$TMP/o2" B; r.ListRead "$TMP/o1" A; is "... also in one job" "${A_name[*]} ${B_name[*]}" "f stat"
ms; a=$REPLY; r.Close; ms; soon "Close of the one within a second while the other lives" $(( REPLY - a )) 1000
call q.IsReady; a=$R; call q.List "$D" A; is "... which answers still" "$a ${R%%|*}" '0 old|old 0 1'
p=${q_data[_pid]}; r.Connect; q.delete; if kproc.alive "$p"; then a=alive; else a=gone; fi
call r.List "$D" A; is "Free of the other" "$a ${R%%|*}" 'gone 0 1'

kt_test_section "005: a background program, a subshell"
( kproc.closeFds; exec sleep 20 ) </dev/null >/dev/null 2>&1 & b=$!
p=${r_data[_pid]}; ms; a=$REPLY; r.Close; ms; soon "one that has closed our fds: Close within a second" $(( REPLY - a )) 1000
kill "$b"; wait "$b" 2>/dev/null
r.Connect
( while :; do sleep 0.2; done ) </dev/null >/dev/null 2>&1 & b=$!
p=${r_data[_pid]}; ms; a=$REPLY; r.Close; ms; soon "one that holds them: Close kills ssh after a second" $(( REPLY - a )) 3000
if kproc.alive "$p"; then a=alive; else a=gone; fi; is "... it has gone" "$a $(ls -A "$TMPDIR")" 'gone '
kill "$b"; wait "$b" 2>/dev/null
r.Connect
( call r.List "$D" A; printf '%s;' "${R%% SAID*}"; r.IsReady || printf 'no;'; r.Close; r.Connect; r.List "$D" A >/dev/null; printf '%s;' "${A_name[*]}"; r.Close ) > "$TMP/o"
is "a subshell has no use of it, but one of its own" "$(<"$TMP/o")" "1 the connection to host is another process's|away;no;f;"
call r.List "$D" A; is "... and leaves ours alone" "${R%%|*}" '0 1'
x=$( r.List "$D" A ); is "... in \$( ) too" "$x" "the connection to host is another process's"
call r.IsReady; is "... " "$R" '0 old|old'
ms; a=$REPLY; wait; ms; soon "a wait of the caller's does not wait for ssh or the watchdog" $(( REPLY - a )) 1000
is "ssh is no job of the caller's" "$(jobs -p)" ''
r.Close

kt_test_section "005: the shell gone"
# gone HOW CODE - a shell of its own that connects and then does CODE
gone() {
    : > "$FS_PIDS"
    "$BASH" -c "source '$UNIT'; TRemote.new x; x.Init h; x.Connect; echo \"\$BASHPID \${x_data[_st]} \${x_data[_pid]}\"; $2" > "$TMP/o" 2> "$TMP/e"
    local i
    for (( i = 0; i < 60; i++ )); do if [[ -z $(ls -A "$TMPDIR") ]]; then break; fi; sleep 0.1; done
    ended; read -r _ a _ < "$TMP/o"
    is "$1: ssh gone, the folder gone" "$a [$R] [$(ls -A "$TMPDIR")]" 'ready [] []'
}
gone "the end of a script" :
gone "exit in the middle of a job" 'declare -a W; x.ListJob / W; exit 3'
gone "kill -9" 'kill -9 $BASHPID'
fs FS_AT=2 FS_DO=stall
gone "kill -9, and an ssh that does not go by itself" "declare -a W=(); : > '$TMP/o3'; x.ListJob / W; tjob.new; tjob.add -o '$TMP/o3' \"\${W[@]}\"; ( sleep 1; kill -9 \$\$ ) & tjob.run"
fs
r.delete
t_done
