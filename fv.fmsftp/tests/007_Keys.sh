#!/usr/bin/env bash
# 007_Keys.sh - a server in the panels, by keys: Ctrl+F and its line, the login's questions, down, up and out, F5 and F3, Space, a
# bookmark, Alt+Down, Ctrl+U. The server is the stand-in for ssh.
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fms_testlib.sh"
fms_init "$(basename "$0" .sh)" "$@"
server
source "$FM_SUITE_DIR/fms_steplib.sh"
printf '%s\n' '#!/usr/bin/env bash' 'printf "%s:%s|" "${1##*/}" "$(<"$1")" >> "$VWLOG"' > "$TMP/vw"; chmod +x "$TMP/vw"
export PAGER=$TMP/vw VWLOG=$TMP/vwlog
: > "$VWLOG"
foc sub; SUB=$STEP; foc a.txt; TX=$STEP

kt_test_section "007: Ctrl+F"
fs
goto "me@h:$D"
go "$CF" 'snap line' "type me@h:$D" "$ENTER" "$W" 'run pan 0' "$SUB" "$ENTER" "$W" 'run pan 1' "$UPK" "$W" 'run pan 2' 'run fv.fm._focus 0 ..' "$CF" 'snap again' "$ESC" 'run pan 3'
load line; k "the line" '[[ $TXT == *"Connect to [user@]name[:port][:/folder]"* && $TXT == *"Server:"* && $Q == "" ]]'
on 0; k "... there" 'ssh_at me@h:@/d .. && [[ $NAMES == "..|sub|a.txt|" && $DIR_ == @/in ]]'
on 1; k "Enter on a folder" 'ssh_at me@h:@/d/sub && [[ $NAMES == "..|deep|b|" ]]'
on 2; k "Backspace: up, the focus on it" 'ssh_at me@h:@/d sub'
load again; on 3; k "Ctrl+F once more: the last one is offered; Esc: nothing" '[[ $FLAT == *"Server:me@h:"* ]] && ssh_at me@h:@/d'
go "$CF" 'run __FV_FS_LAST=' "$ENTER" 'run pan 0'; on 0; k "an empty line: nothing" 'file_at in'
go "type cd sftp:me@h:$D/sub" "$ENTER" "$W" 'run pan 0' 'type cd sftp:me:S3cret@h' "$ENTER" "$W" "type cd $TMP/in" "$ENTER" 'run pan 1'
on 0; k "cd sftp:" 'ssh_at me@h:@/d/sub'
on 1; k "... with a password: refused" 'file_at in && [[ $Q == "msg Cannot open sftp:"*": no password here: this name is kept and shown; ssh asks for it, or takes a key|" ]]'
is "... and not in the history of places" "$(grep -l S3cret "$S".places.* 2>/dev/null)" ''

kt_test_section "007: the questions of a login"
: > "$TMP/known"
fs FS_KEY='h ED25519 SHA256:AbCdEf0123456789AbCdEf0123456789AbCdEf01234' FS_KNOWN="$TMP/known" FS_ASK="me@h's password: |pw 1"
go "${GO[@]}" idle 'snap key' "$YES" "$W" idle 'snap pw' 'type pw 1' 'snap typed' "$ENTER" "$W" 'run pan 0'
on 0; load key; k "a new host: its key, with the fingerprint in a line of its own" '[[ $TXT == *"Login at me@h"* && $TXT == *"SHA256:AbCdEf0123456789AbCdEf0123456789AbCdEf01234"* ]] && ssh_at me@h:@/d'
load pw; k "a password: the words of ssh, a line for it" '[[ $TXT == *"Login at me@h"* && $TXT == *"me@h'\''s password:"* ]]'
load typed; k "... stars on the screen" '[[ $TXT == *"****"* && $TXT != *"pw 1"* ]]'
go "${GO[@]}" idle "$ESC" 'run pan 0'; on 0; k "Esc: the panel as it was, no word" 'file_at in && [[ -z $Q ]]'
go "${GO[@]}" idle 'type wrong' "$ENTER" "$W" 'run pan 0'; on 0; k "a wrong one: a box with the reason of ssh" 'file_at in && [[ $Q == *"h has refused the login (me@h: Permission denied (publickey,password).)|" ]]'

kt_test_section "007: F5, F3, Space"
fs
go "${GO[@]}" "$TX" 'key kbIns' "$SUB" 'key kbIns' "$F5" 'snap dlg' "$ENTER" "$W" "$W" 'run pan 0' "$TX" "$F3" "$W" 'run pan 1' "$SUB" 'key kbIns'
k "F5: a file and a folder are in the other panel's folder" '[[ $(<"$TMP/to/a.txt")$(<"$TMP/to/sub/b") == textmore && -d $TMP/to/sub/deep && -z $Q ]]'
on 1; k "F3: the viewer has the text; the panel stays" '[[ $(<"$VWLOG") == "a.txt:text|" ]] && ssh_at me@h:@/d a.txt'
is "nothing of kfm's is left in the target" "$(ls -A "$TMP/to" | tr '\n' ' ')" 'a.txt sub '
rm -r "$TMP/to/a.txt" "$TMP/to/sub"
go "${GO[@]}" "$SUB" 'key kbChar  ' "$W" 'run pan 0' 'snap sum' "$TX" 'key kbF8' "$W" 'key kbF7' 'key kbF6' "$W" 'run pan 1'
on 0; load sum; k "Space on a folder: its size" '[[ $TXT == *"5 bytes in 1 file"* ]] && ssh_at me@h:@/d'
NOT='files at a server can only be looked at and copied from it yet'
on 1; k "F8, F7, F6: the reason; the file is there" '[[ $Q == *"$NOT"*"$NOT"*"$NOT"* && -f $D/a.txt ]] && ssh_at me@h:@/d'

kt_test_section "007: the ways back"
rm -f "$BM"
go "${GO[@]}" "$SUB" "$ENTER" "$W" "${add[@]}" 'key kbCtrlPgUp' "$W" "type cd $TMP/in" "$ENTER" 'run pan 0' "$CD" "$ENTER" "$W" 'run pan 1'
on 0; r=$PLG; infile
on 1; k "a bookmark: a new connection, there" '[[ -z $r && $FILE == *"sftp:me@h:"*"/d/sub"* ]] && ssh_at me@h:@/d/sub'
fresh
go "${GO[@]}" "type cd $TMP/in" "$ENTER" 'key kbAltDown' 'snap list' "$ENTER" "$W" 'run pan 0'
on 0; load list; k "Alt+Down: the place, with its title" 'ssh_at me@h:@/d && [[ $TXT == *"sftp:me@h:"* ]]'
go "${GO[@]}" 'key kbCtrlU' 'run pan 0' "$TAB" "$SUB" "$RR" "$W" 'run pan 1' 'run printf %s "${#FV_APP_SHELL_CLOSE[@]}" > "$TMP/n"'
on 0 1; r=$PLG$PLC_; on 1 1; k "Ctrl+U: the other panel has it, and it lives" '[[ $r == "sftpme@h:@/d" && $(<"$TMP/n") == 1 ]] && ssh_at me@h:@/d'
t_done
kt_test_log "007_Keys.sh completed"
