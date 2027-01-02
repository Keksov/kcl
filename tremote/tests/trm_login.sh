#!/usr/bin/env bash
# trm_login.sh - the body of 009 (the ssh of this system) and 010 (the ssh.exe of Windows), over a real sshd. Not a test file.
# $1 the client; `real` has been called for it
TRemote.new r
r.Limit = 40
declare -a W=()
wait_() { r.WaitJob W; : > "$TMP/o"; tjob.new; tjob.add -o "$TMP/o" "${W[@]}"; tjob.run; tjob.end; call r.WaitRead "$TMP/o"; }
# ask KIND TEXT: says keeps it, YES is the answer to a key, SECRET to all else
ask() { n=$(( n + 1 )) says+="<$1|$2>"; if [[ $1 == hostkey ]]; then RESULT=$YES; else RESULT=$SECRET; fi; [[ -n $RESULT ]]; }
# login NAME [nobody] - a new connection: R, n how often ssh asked, says what
login() { n=0 says=''; r.Close; if [[ ${r_data[_host]} != "$1" ]]; then r.Init "$1" >/dev/null; fi; if (( $# > 1 )); then call r.Connect; else call r.Connect ask; fi; }
fp=$(sv "$KEYGEN" -l -f "$SD/hk.pub"); fp=${fp#* }; fp=${fp%% *}
mkdir "$TMP/d"; : > "$TMP/d/a"
YES=yes SECRET=''

kt_test_section "${0##*/}: the host key"
login gate nobody; is "unknown, nobody to be asked" "$R $(<"$S/known")" '1 the key of gate is not known here (Host key verification failed.)|away '
YES=''; login gate; is "the question" "$n $says" "1 <hostkey|gate"$'\n'"ED25519"$'\n'"$fp>"
is "... no: nothing is written" "$R $(<"$S/known")" '1 the key of gate was not taken| '
conf 'StrictHostKeyChecking no'; login gate; is "a user's StrictHostKeyChecking no is asked as well" "$n $R $(<"$S/known")" '1 1 the key of gate was not taken| '
conf 'BatchMode yes'; login gate; is "... and a BatchMode yes" "$n $R $(<"$S/known")" '1 1 the key of gate was not taken| '
conf
call r.Init 127.0.0.1:"$PORT"; r.Start; wait_; is "Start, WaitJob, WaitRead: the question" "$R" "3 hostkey|[127.0.0.1]:$PORT"$'\n'"ED25519"$'\n'"$fp"
r.Close; is "... Close: nothing is written" "$(<"$S/known")" ''
YES=yes; login gate; is "yes" "$n $R" '1 0 |old'
is "... ssh has written the key" "$(cut -d' ' -f1-3 "$S/known" | tr -d '\r')" "gate $(cut -d' ' -f1,2 "$S/hk.pub")"
call r.List "$SD" A; has "... a listing" "${R%%|*} ${A_name[*]}" ' hk hk.pub '
login gate; is "... and nobody is asked again" "$n $R" '0 0 |old'
: > "$S/known"; r.Init twin; r.Start; wait_; P1=$PORT
if sshd_start hk2; then
    f2=$(sv "$KEYGEN" -l -f "$SD/hk2.pub"); f2=${f2#* }; f2=${f2%% *}
    conf "Port $PORT"; call r.Answer yes; a=$R; wait_
    is "another server by the time of the yes" "$a $R $(<"$S/known")" "0 |old 1 twin has shown another key than the one that was taken a moment ago: $f2|away "
else kt_test_start "a second sshd"; kt_test_fail "$(<"$S/log1")"; fi
PORT=$P1; conf
knows other hk2; knows twin hk2; cp "$S/known" "$S/k"
login twin; is "a changed key: nobody is asked, its line is named" "$n ${R//"${SC}"/S}" '0 1 the key of twin has changed: another server, or somebody in between; the one that is known is in S/known:2 (Host key verification failed.)|away'
conf 'StrictHostKeyChecking no'; login twin; has "... and a user's StrictHostKeyChecking no changes nothing" "$n $R" '0 1 the key of twin has changed'
if cmp -s "$S/k" "$S/known"; then a=yes; else a=no; fi; is "... nothing is written" "$a" yes
conf; : > "$S/known"

kt_test_section "${0##*/}: a pass phrase"
SECRET='a b%OS%&"^\$x'$'\303\251'"'"'* '
# (ssh-keygen.exe takes its arguments as text of Windows: the phrase for it without the bytes above 127)
if [[ $1 == exe ]]; then SECRET=${SECRET//[!$'\x01'-~]/}; fi
GOOD=$SECRET
key idp "$GOOD"; cat "$S/id.pub" "$S/idp.pub" > "$S/auth"
knows gate hk; ID=idp; conf 'NumberOfPasswordPrompts 3'
login gate nobody; has "nobody to be asked" "$R" '1 gate has refused the login ('
login gate; is "right" "$n $R" '1 0 |old'
is "... the words of the question" "${says//"${SC}"/S}" "<secret|Enter passphrase for key 'S/idp': >"
login gate; is "... not kept: asked each time" "$n ${R%%|*}" '1 0 '
SECRET=wrong; login gate; has "wrong: one question" "$n $R" '1 1 gate has refused the login ('
r.KeepSecret; SECRET=$GOOD; login gate; a=$n; login gate; a+=$n; login gate; is "kept: asked once in three logins" "$a$n ${R%%|*}" '100 0 '
SECRET=wrong; login gate; is "... nobody is asked, whatever they would say" "$n ${R%%|*}" '0 0 '
"$KG" -q -p -P "$GOOD" -N an-other-1 -f "$SC/idp" >/dev/null; if [[ $1 != exe ]]; then chmod 600 "$S/idp"; fi
login gate; is "... the key has another one now: no login" "$n ${R%% *}" '0 1'
SECRET=an-other-1; login gate; is "... it is forgotten, and asked for" "$n ${R%%|*}" '1 0 '
if [[ -r /proc/$BASHPID/environ ]]; then
    r.ForgetSecret; conf; r.Close; r.Start; wait_; is "(a question stands)" "${R%%|*}" '3 secret'
    printf an-other-1 > "$TMP/pat"; r.Answer an-other-1; a=$(grep -laF -f "$TMP/pat" -- /proc/[0-9]*/environ /proc/[0-9]*/cmdline 2>/dev/null | head -n 3); wait_
    is "in no process's words or environment while it is given" "$a ${R%%|*}" ' 0 '
fi

kt_test_section "${0##*/}: a password"
# (that of no user can be checked by this sshd: it is asked for, and refused. 012 has the rest)
ID=id; conf 'PubkeyAuthentication no' 'PasswordAuthentication yes'; r.ForgetSecret
login gate; is "asked for once, in ssh's words, and refused" "$n $says ${R%% (*}" "1 <secret|$(id -un)@gate's password: > 1 gate has refused the login"
login gate; is "... a wrong one is not kept" "$n" 1

kt_test_section "${0##*/}: a jump host"
r.ForgetSecret; r.Close; ID=id; conf; : > "$S/known"
login inner nobody; has "unknown, nobody to be asked" "$n $R" '0 1 the key of inner, or of a host on the way to it, is not known here ('
YES=''; login inner; is "its key first" "$says $(<"$S/known")" "<hostkey|gate"$'\n'"ED25519"$'\n'"$fp> "
YES=yes; login inner; is "two keys, two questions" "$says $R" "<hostkey|gate"$'\n'"ED25519"$'\n'"$fp><hostkey|inner"$'\n'"ED25519"$'\n'"$fp> 0 |old"
is "... both are written" "$(cut -d' ' -f1 "$S/known" | tr '\n' ' ')" 'gate inner '
call r.List "$SD" A; has "... a listing" "${R%%|*} ${A_name[*]}" ' hk hk.pub '
ID=idp; conf; login inner; is "each of the two asks for the pass phrase" "$n ${R%%|*}" '2 0 '
login inner nobody; is "... nobody to be asked" "${R%% *}" 1
r.ForgetSecret; ID=id

kt_test_section "${0##*/}: settings of the user that would break it"
for x in 'RemoteCommand echo no' 'RequestTTY force' "LocalCommand echo x> $SC/local" "ControlPath $SC/ctl" 'ForwardAgent yes' 'ForwardX11 yes' "LocalForward $(( PORT + 1 )) 127.0.0.1:$PORT" \
    'Tunnel point-to-point' 'EscapeChar x' 'StdinNull yes' 'SessionType none' 'ForkAfterAuthentication yes' 'LogLevel QUIET' 'ServerAliveInterval 1'; do
    l=("$x"); case $x in LocalC*) l+=('PermitLocalCommand yes') ;; ControlP*) l+=('ControlMaster auto' 'ControlPersist 5') ;; esac
    conf "${l[@]}"; login gate; a="$n ${R%%|*}"; b=$R; A_name=(); call r.List "$SD" A; if [[ " ${A_name[*]} " == *' hk.pub '* ]]; then a+=listed; else a+=$R; fi
    # (an ssh that does not know the option refuses the file: not ours to mend)
    if [[ $b == *'ad configuration option'* ]]; then skip "$x" "this ssh does not know it"; else is "$x" "$a" '0 0 listed'; fi
done
is "... no command was run here, no socket made" "$(ls "$S/local" "$S/ctl" 2>/dev/null)" ''
conf

kt_test_section "${0##*/}: an Esc in a long count"
login gate; T=${r_data[_there]} N=()
if there "$T"; then a=yes; else a=no; fi; is "(the shell there is seen from here)" "$a" yes
# (a find that does not come to an end, and says who it is)
r.Close; keep=$__TRM_SH; __TRM_SH="find() { exec sh -c 'echo \$\$ > $SD/find; exec sleep 100'; }"$'\n'"$__TRM_SH"; login gate; __TRM_SH=$keep
T=${r_data[_there]}
tick() { local i; for (( i = 0; i < 400; i++ )); do if [[ -s $S/find ]] || ! tjob.isRunning; then break; fi; tjob.poll; sleep 0.05; done; tjob.cancel; }
r.CountJob / N W; : > "$TMP/o"; tjob.new; tjob.onWait tick; tjob.add -o "$TMP/o" "${W[@]}"; if tjob.run; then a=whole; else a=cut; fi; tjob.end
call r.IsReady; is "cancelled, and the connection is over" "$a ${R%% *}" 'cut 1'
F=$(<"$S/find")
for (( i = 0; i < 100; i++ )); do if ! there "$T" && ! there "$F"; then break; fi; sleep 0.1; done
a=no; if there "$T"; then a=sh; fi; if there "$F"; then a+=find; fi; is "... and soon nothing of it runs there" "${F:+started }$a" 'started no'
login gate; is "... Connect is good again" "$n ${R%%|*}" '0 0 '

kt_test_section "${0##*/}: a way to the host that says nothing"
if [[ $1 == exe ]]; then skip "what ssh has started" "no process of this runtime: seen by hand, README, Limits"
else
    conf "ProxyCommand sh -c 'echo \$\$ > $S/way; exec sleep 100'"; r.Limit = 3; login gate
    F=$(<"$S/way")
    for (( i = 0; i < 100; i++ )); do if ! kproc.alive "$F"; then break; fi; sleep 0.1; done
    a=no; if kproc.alive "$F"; then a=yes; fi; is "Limit: and what ssh has started for it has gone" "${F:+started }$a $R" 'started no 1 gate has not answered for 3 s|away'
    conf; r.Limit = 40
fi
r.delete
real_done
