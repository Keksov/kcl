#!/usr/bin/env bash
# 008_KeysEnd.sh - a connection that stands, goes or is ended, by keys: Esc in the login, in a listing and in F5, a dead connection
# and then Ctrl+R, a server that is away, kfm left with connections open, kfm killed. After each nothing is left.
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fms_testlib.sh"
fms_init "$(basename "$0" .sh)" "$@"
server
source "$FM_SUITE_DIR/fms_steplib.sh"
foc sub; SUB=$STEP; foc a.txt; TX=$STEP
DEAD='run kill -KILL $(tail -n 1 "$FS_PIDS"); ended'
goto "me@h:$D"
# (the stand-in reads its variables when it starts: what is set in a step is for the next login)
OKAY='run fs'
# (until the box of the second job is there)
READ='run if (( SECONDS < LIM )) && [[ "${__FV_VS_CH[*]}" != *"Reading "* ]]; then SI=$(( SI - 1 )) RESULT=evNothing; return 0; fi'

kt_test_section "008: Esc"
fs FS_DO=stall FS_AT=1
go "${GO[@]:0:3}" "$UP_" 'snap box' "$ESC" "$W" 'run pan 0' "$OKAY" "${GO[@]}" 'run pan 1'
on 0; load box; k "in the login: the panel as it was, no word" 'file_at in && [[ $TXT == *"Login at me@h"* && -z $Q$JOB_ ]]'
on 1; k "... the next try is a login of its own" 'ssh_at me@h:@/d'
fs FS_DO=stall FS_AT=2
go "${GO[@]:0:3}" "$UP_" "$READ" 'snap box' "$ESC" "$W" 'run pan 0'
on 0; load box; k "in the first listing: the same" 'file_at in && [[ $TXT == *"Reading d"* && -z $Q$JOB_ ]]'
fs FS_DO=stall FS_AT=3
go "${GO[@]}" "$SUB" 'key kbIns' "$SUB" 'run pan 0' "$OKAY" "$RR" "$UP_" 'snap box' "$ESC" "$W" 'run pan 1' "$RR" "$W" 'run pan 2'
on 0; r=$PLC_$FOC_$NAMES$MARKS; on 1; load box; k "at Ctrl+R: rows, mark and focus stay" '[[ $r == "$PLC_$FOC_$NAMES$MARKS" && $MARKS == 1 && $TXT == *"Reading d"* && -z $Q$JOB_ ]]'
on 2; k "... the next Ctrl+R connects again" 'ssh_at me@h:@/d sub'
fs FS_DO=stall FS_AT=3
go "${GO[@]}" "$TX" "$OKAY" "$F5" "$ENTER" "$UP_" 'snap box' "$ESC" "$W" 'run pan 1' "run ls -A '$TMP/to' > '$TMP/n'" "$TX" "$F5" "$ENTER" "$W" "$W" 'run pan 2'
on 1; load box; k "in F5: nothing is there" 'ssh_at me@h:@/d && [[ -z $(<"$TMP/n") && $TXT == *"Copying from h"* ]]'
on 2; k "... and F5 again: done" 'ssh_at me@h:@/d && [[ $(<"$TMP/to/a.txt") == text ]]'
rm "$TMP/to/a.txt"

kt_test_section "008: a dead connection"
fs
go "${GO[@]}" "$DEAD" "$RR" "$W" 'run pan 0' "$DEAD" "$SUB" "$ENTER" "$W" 'run pan 1' 'run fv.fm._focus 0 b' "$DEAD" "$F5" "$ENTER" "$W" "$W" 'run pan 2'
on 0; k "Ctrl+R: a new one, no word" 'ssh_at me@h:@/d && [[ -z $Q ]]'
on 1; k "Enter: a new one" 'ssh_at me@h:@/d/sub'
on 2; k "F5: a new one, and it is copied" 'ssh_at me@h:@/d/sub b && [[ $(<"$TMP/to/b") == more ]]'; rm -f "$TMP/to/b"
GONE='run fs FS_SAY="ssh: connect to host h port 22: Connection refused"'
AW='h takes no ssh connections there (ssh: connect to host h port 22: Connection refused)'
go "${GO[@]}" "$SUB" "$ENTER" "$W" "$DEAD" "$GONE" "$RR" "$W" 'run pan 0' "$UPK" "$W" 'run pan 1' "$OKAY" "$UPK" "$W" 'run pan 2'
on 0; k "the server is away: Ctrl+R says it, the panel stays" 'ssh_at me@h:@/d/sub && [[ $NAMES == "..|deep|b|" && $Q == *"$AW"* ]]'
on 1; k "... \`..\`: the same" 'ssh_at me@h:@/d/sub'
on 2; k "... it is back: on it goes" 'ssh_at me@h:@/d sub'

kt_test_section "008: the end"
fs
go "${GO[@]}" "$TAB" "${GO[@]}" "$SUB" 'run pan 0'
on 0 1; k "kfm is left with both panels at a server: nothing stays" 'ssh_at me@h:@/d'
ended; is "... no ssh either" "$R$(left)" ''; R=$TMP/to
( go "${GO[@]}" 'run : > "$TMP/was"; kill -KILL "$BASHPID"' ) 2>/dev/null
is "(kfm was at the server when it was killed)" "$(ls "$TMP/was")" "$TMP/was"
ended; for (( i = 0; i < 50; i++ )); do if [[ -z $(left) ]]; then break; fi; sleep 0.1; done
is "kfm killed: no ssh, no private folder" "$R$(left)" ''; R=$TMP/to
t_done
kt_test_log "008_KeysEnd.sh completed"
