#!/usr/bin/env bash
# Ends - what is left, and when: an Esc while an answer is awaited, Close, two objects, a background
# program of the caller's, a subshell, a shell killed with -9.
source "$(dirname "${BASH_SOURCE[0]}")/trm_testlib.sh"
t_init Ends "$0" "$@"
D=$TMP/d
mkdir "$D" "$TMP/slow"; : > "$D/f"
# (a stat that sleeps in D: what runs at the other end when it is not waited for any more)
printf '#!/bin/sh\ncase $* in *" -- /"*|*" %%f /"*|*" %%z /"*) exit 0 ;; esac\necho $$ >> "%s"\nexec sleep 50\n' "$FS_PIDS" > "$TMP/slow/stat"; chmod +x "$TMP/slow/stat"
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
    soon "... back at once" "$a"
    ended; is "... and nothing of it runs at the other end" "$n $R" "2 "
    r.Close
done

kt_test_section "005: Close"
fs
call r.Close; is "Close of one that is closed" "$R" '0 old|old'
TRemote.new q
call q.Close; is "... of one that never was anything" "$R" '0 old|old'
r.Connect; ms; a=$REPLY; call r.Close; ms; is "Close" "$R $(left)" '0 old|old '
soon "... at once" $(( REPLY - a ))
ended; is "... ssh has gone" "$R" ''
r.Start; call r.Close; is "... right behind Start" "$R $(left)" '0 old|old '
ended; is "... ssh has gone" "$R" ''
r.Start; r.Start; r.Connect; r.Connect; call r.IsReady; is "Start again ends the one before" "$R" '0 old|old'
n=0; while read -r p; do if kproc.alive "$p"; then n=$(( n + 1 )); fi; done < "$FS_PIDS"; is "... one ssh runs" "$n" 1
kill -9 "${r_data[_pid]}"; sleep 0.3
call r.IsReady; is "an ssh that was killed: not ready" "$R" '1 old|old'
r.Connect; kill -9 "${r_data[_wp]}"; sleep 0.3
call r.List "$D" A; is "the watchdog killed: the connection works" "${R%%|*}" '0 1'
call r.Close; is "... and Close removes the folder" "$R $(left)" '0 old|old '

kt_test_section "005: what ssh has started"
# proxy WHAT WANT - the stand-in's and the one it has started: both gone
proxy() { n=$(grep -c . "$FS_PIDS"); ended; is "$1: what ssh has started has gone too" "$n $R" "$2 "; : > "$FS_PIDS"; }
: > "$FS_PIDS"; fs FS_PROXY=1
r.Connect; r.Close; proxy Close 2
r.Start; r.Close; ended; : > "$FS_PIDS"
r.Connect; kill -9 "${r_data[_pid]}"; sleep 0.3; r.Close; proxy "an ssh that was killed, and Close" 2
fs FS_PROXY=1 FS_DO=stall; r.Limit = 2; call r.Connect; proxy "Limit, at the login" 3; r.Limit = 120
fs FS_PROXY=1 FS_AT=2 FS_DO=stall; r.Connect; : > "$TMP/o"; r.ListJob "$D" W
tjob.new; tjob.onWait wait_; tjob.add -o "$TMP/o" "${W[@]}"; ms; T0=$REPLY; tjob.run; tjob.end; call r.IsReady; proxy "an Esc" 3
r.Close; fs; : > "$FS_PIDS"

kt_test_section "005: two"
q.Init me@other; r.Connect; q.Connect
r.List "$D" A; q.List "$TMP" B; is "each answers its own question" "${A_name[*]} ${B_name[*]}" "f d fs o pids said slow ssh t"
declare -a V=(); : > "$TMP/o1"; : > "$TMP/o2"
r.ListJob "$D" W; q.ListJob "$TMP/slow" V
tjob.new; tjob.add -o "$TMP/o1" "${W[@]}"; tjob.add -o "$TMP/o2" "${V[@]}"; tjob.run; tjob.end
q.ListRead "$TMP/o2" B; r.ListRead "$TMP/o1" A; is "... also in one job" "${A_name[*]} ${B_name[*]}" "f stat"
ms; a=$REPLY; r.Close; ms; soon "Close of the one at once while the other lives" $(( REPLY - a ))
call q.IsReady; a=$R; call q.List "$D" A; is "... which answers still" "$a ${R%%|*}" '0 old|old 0 1'
p=${q_data[_pid]}; r.Connect; q.delete; if kproc.alive "$p"; then a=alive; else a=gone; fi
call r.List "$D" A; is "Free of the other" "$a ${R%%|*}" 'gone 0 1'

kt_test_section "005: a background program, a subshell"
( kproc.closeFds; exec sleep 60 ) </dev/null >/dev/null 2>&1 & b=$!
p=${r_data[_pid]}; ms; a=$REPLY; r.Close; ms; soon "one that has closed our fds: Close at once" $(( REPLY - a ))
kill "$b"; wait "$b" 2>/dev/null
r.Connect
( while :; do sleep 0.2; done ) </dev/null >/dev/null 2>&1 & b=$!
p=${r_data[_pid]}; ms; a=$REPLY; r.Close; ms; soon "one that holds them: Close kills ssh after a second" $(( REPLY - a ))
if kproc.alive "$p"; then a=alive; else a=gone; fi; is "... it has gone" "$a $(left)" 'gone '
kill "$b"; wait "$b" 2>/dev/null
r.Connect
( call r.List "$D" A; printf '%s;' "${R%% SAID*}"; r.IsReady || printf 'no;'; r.Close; r.Connect; r.List "$D" A >/dev/null; printf '%s;' "${A_name[*]}"; r.Close ) > "$TMP/o"
is "a subshell has no use of it, but one of its own" "$(<"$TMP/o")" "1 the connection to host is another process's|away;no;f;"
call r.List "$D" A; is "... and leaves ours alone" "${R%%|*}" '0 1'
x=$( r.List "$D" A ); is "... in \$( ) too" "$x" "the connection to host is another process's"
call r.IsReady; is "... " "$R" '0 old|old'
ms; a=$REPLY; wait; ms; soon "a wait of the caller's does not wait for ssh or the watchdog" $(( REPLY - a ))
is "ssh is no job of the caller's" "$(jobs -p)" ''
r.Close

kt_test_section "005: the shell gone"
# gone HOW CODE - a shell of its own that connects and then does CODE
gone() {
    : > "$FS_PIDS"
    "$BASH" -c "source '$UNIT'; TRemote.new x; x.Init h; x.Connect; echo \"\$BASHPID \${x_data[_st]} \${x_data[_pid]}\"; $2" > "$TMP/o" 2> "$TMP/e"
    local i
    for (( i = 0; i < 60; i++ )); do if [[ -z $(left) ]]; then break; fi; sleep 0.1; done
    ended; read -r _ a _ < "$TMP/o"
    is "$1: ssh gone, the folder gone" "$a [$R] [$(left)]" 'ready [] []'
}
gone "the end of a script" :
gone "exit in the middle of a job" 'declare -a W; x.ListJob / W; exit 3'
gone "kill -9" 'kill -9 $BASHPID'
fs FS_AT=2 FS_DO=stall
gone "kill -9, and an ssh that does not go by itself" "declare -a W=(); : > '$TMP/o3'; x.ListJob / W; tjob.new; tjob.add -o '$TMP/o3' \"\${W[@]}\"; ( sleep 1; kill -9 \$\$ ) & tjob.run"
fs FS_PROXY=1
gone "the end of a script, and what ssh has started" :
fs FS_PROXY=1 FS_AT=2 FS_DO=stall
gone "kill -9, and what ssh has started" 'declare -a W; x.ListJob / W; kill -9 $BASHPID'
fs

kt_test_section "005: who waits for an answer and cannot end"
# hung ASK [CODE] - as the program that ssh asks by, but that it hangs: it has no parent, and its FIFO beside ASK has its number. P = that
cat > "$TMP/hung" <<'SH'
trap '' TERM; mkfifo "$1.s-$$"; echo "$$" > "$2.x"; mv "$2.x" "$2"; eval "${3-}"; while :; do sleep 1; done
SH
hung() {
    local i
    rm -f "$TMP/hpid"
    ( "$BASH" "$TMP/hung" "$1" "$TMP/hpid" "${2-}" </dev/null >/dev/null 2>&1 & )
    for (( i = 0; i < 100; i++ )); do if [[ -e $TMP/hpid ]]; then break; fi; sleep 0.1; done
    sleep 0.3; P=$(<"$TMP/hpid"); echo "$P" >> "$TMP/hpids"
}
lives() { if kproc.alive "$P"; then R=lives; kill -KILL "$P"; else R=gone; fi; }
if [[ ! -r /proc/self/exename ]]; then skip "only below a native ssh.exe" "no Windows"
else
    r.Start; hung "${r_data[_at]}"; r.Close; lives; is "Close ends it" "$R $(left)" "gone "
    r.Start; hung "${r_data[_at]}"; touch -t 202001010000 "${r_data[_at]}.s-$P"; r.Close; lives; is "one that is younger than the FIFO is another: it stays" "$R $(left)" "lives "
    r.Start; hung "${r_data[_at]}" 'exec sleep 20'; r.Close; lives; is "no bash: it stays" "$R $(left)" "lives "
    "$BASH" -c "source '$UNIT'; $(declare -f hung); TMP='$TMP'; TRemote.new x; x.Init h; x.Start; hung \"\${x_data[_at]}\"; kill -9 \$BASHPID" >/dev/null 2>&1
    P=$(<"$TMP/hpid")
    for (( i = 0; i < 60; i++ )); do if [[ -z $(left) ]]; then break; fi; sleep 0.1; done
    lives; is "the shell was killed: its watchdog ends it" "$R $(left)" "gone "
fi
r.delete
t_done
