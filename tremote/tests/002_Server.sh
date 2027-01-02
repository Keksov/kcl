#!/usr/bin/env bash
# Server - Init: the three parts of [USER@]HOST[:PORT] and what is refused; Start: which ssh, and the
# words it gets.
source "$(dirname "${BASH_SOURCE[0]}")/trm_testlib.sh"
t_init Server "$0" "$@"

kt_test_section "002: the server"
TRemote.new r
# ok TEXT HOST USER PORT
ok() { call r.Init "$1"; is "Init $1" "$R ${r_data[_host]} ${r_data[_user]} ${r_data[_port]}" "0 ${5-$1}|old $2 $3 $4"; }
ok host host '' ''
ok me@host host me ''
ok me@host:22 host me 22
ok host:0022 host '' 22 host:22
ok a@b@my-host.example.org my-host.example.org a@b ''
ok D+u_x.y=z-1@10.0.0.1:65535 10.0.0.1 D+u_x.y=z-1 65535
ok '[::1]' ::1 '' ''
ok 'me@[fe80::A:1]:2222' fe80::A:1 me 2222
no() { r.Init good; call r.Init "$1"; is "refused: $1" "$R ${r_data[_host]}" "1 $2| good"; }
pw='no password here: this name is kept and shown; ssh asks for it, or takes a key'
no 'me:secret@host' "$pw"
no 'me:@host:22' "$pw"
no 'a:b@c@host' "$pw"
u='this user name cannot be used'
for x in @host -l@host 'a b@host' $'a\nb@host' "a'b@host" 'a$(x)@host' 'a/b@host' $'\303\251@host'; do no "$x" "$u"; done
h='this host name cannot be used'
for x in '' me@ -oProxyCommand=x me@-x 'a b' 'a;b' 'a/b' 'a%h' $'a\n' ':22' $'\303\251'; do no "$x" "$h"; done
no ::1 'an address with colons goes into brackets: [::1]'
no '[host]' 'no address in the brackets'
no '[::1%eth0]' 'no address in the brackets'
no '[]' 'no address in the brackets'
no '[::1]22' 'only :PORT can stand behind the brackets'
for x in host: host:0 host:65536 host:x host:-1 host:999999 '[::1]:' 'host:2 2'; do no "$x" 'the port is a number from 1 to 65535'; done
call r.Init; is "malformed: Init" "$R" '2 |old'
call r.Init a b; is "malformed: Init a b" "$R" '2 |old'
is "nothing was started" "$(<"$FS_PIDS")$(left)" ''

kt_test_section "002: the ssh"
TRemote.new s
call s.Start; is "Start before Init" "$R" '1 no server: Init comes first|'
call s.Start x; is "malformed: Start x" "$R" '2 |old'
opts='-T -o BatchMode=yes -o StrictHostKeyChecking=yes -o NumberOfPasswordPrompts=1 -o ServerAliveInterval=15 -o ServerAliveCountMax=3 -o ConnectTimeout=20 -o LogLevel=ERROR'
opts+=' -o RemoteCommand=none -o PermitLocalCommand=no -o ControlMaster=no -o ControlPath=none -o ForwardAgent=no -o ForwardX11=no -o ClearAllForwardings=yes -o Tunnel=no -o EscapeChar=none'
new=' -o StdinNull=no -o SessionType=default -o ForkAfterAuthentication=no'
# words SERVER VERSION WANT
words() {
    fs FS_ARGS="$TMP/args" FS_V="$2"
    __TRM_SSH=()
    s.Init "$1"; call s.Connect
    is "the words for $1, $2" "$R $(tr '\n' ' ' < "$TMP/args")" "0 |old $3 "
}
words 'me@[::1]:2222' 'OpenSSH_9.9p1, OpenSSL 3.5.0' "$opts$new -l me -p 2222 -- ::1 exec sh"
words host 'OpenSSH_8.7p1' "$opts$new -- host exec sh"
words host 'OpenSSH_8.6p1, LibreSSL 2.8.3' "$opts -- host exec sh"
words host 'OpenSSH_for_Windows_9.5p2, LibreSSL 3.8.2' "${opts/LogLevel=ERROR/LogLevel=INFO}$new -- host exec sh"
words host 'OpenSSH_10.0p2' "$opts$new -- host exec sh"
ask() { return 1; }
s.Close; call s.Connect ask
opts=${opts/ConnectTimeout=20/ConnectTimeout=600}
is "... with somebody to be asked" "$R $(tr '\n' ' ' < "$TMP/args")" "0 |old ${opts/BatchMode=yes -o StrictHostKeyChecking=yes/BatchMode=no -o StrictHostKeyChecking=ask}$new -- host exec sh "
if [[ -r /proc/$BASHPID/stat ]]; then
    kproc.parent "${s_data[_pid]}"; p=$RESULT
    is "it is this shell's child" "$p" "$BASHPID"
    a=$(< "/proc/${s_data[_pid]}/stat"); a=${a##*) }; read -r _ _ a _ <<< "$a"
    is "... in a process group of its own" "$a" "${s_data[_pid]}"
fi
is "... at /, so that no folder is held" "$(readlink "/proc/${s_data[_pid]}/cwd" 2>/dev/null || echo /)" /
fs
__TRM_SSH=(); printf '#!/bin/sh\necho "Sun_SSH_1.1" >&2\n' > "$TMP/other"; chmod +x "$TMP/other"
KCL_SSH=$TMP/other call s.Start; is "an ssh of another kind" "$R" "1 $TMP/other is not the ssh of OpenSSH|"
KCL_SSH=$TMP/none call s.Start; is "KCL_SSH that is not there: no other one is taken" "$R" "1 KCL_SSH names no ssh: $TMP/none|"
mkdir -p "$TMP/empty"
KCL_SSH='' PATH=$TMP/empty call s.Start
has "no ssh: the package is named" "$R" "1 ssh is not on PATH; "
cd "$TMP" && KCL_SSH=./ssh call s.Connect; is "KCL_SSH as a relative path" "$R" '0 |old'
cd /
( TMPDIR=relative; s.Close; call s.Start; [[ $R == '0 |old' && ${s_data[_dir]} == /tmp/.tremote-* ]] && echo yes; s.Close ) > "$TMP/o" 2>&1
is "a TMPDIR that is no folder: /tmp" "$(<"$TMP/o")" yes
call s.Init other; is "Init of a connected one ends it" "$R ${s_data[_st]}." '0 other|old .'
r.delete; s.delete
t_done
