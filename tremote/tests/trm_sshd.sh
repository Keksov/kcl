#!/usr/bin/env bash
# trm_sshd.sh - a real sshd of this user's on 127.0.0.1, and a real ssh as its client. Not a test file; sourced behind trm_testlib.sh.
#
#   real CLIENT          CLIENT own (the ssh of this system), exe (the ssh.exe of Windows) or any (own, else exe): the sshd is started, KCL_SSH is that
#                        ssh with the settings $S/c; rc 1 where there is none of one of them: the file is over then, with a
#                        skip, and where KT_SSHD_MUST=1 says that there has to be (not for exe), with a failure
#   conf [LINE...]       the settings: the LINEs, and the common ones behind them (the first value of an option counts); the key is $S/$ID
#   sshd_start KEY       one more sshd, with the host key $S/KEY: PORT. At the end of the file all are stopped
#   there PID            rc 0: this process, or one of its group, runs on the server
# $S     the folder; $S/known known_hosts; $S/id the client's key, $S/hk the host's; SC = $S as the client's program names it
# PORT   of the first one. The names `host`, `gate`, `inner`, `twin` are this server; the last three have a HostKeyAlias
# KT_SSHD is the program when it is not in the usual places. It may be another MSYS2's or Cygwin's, whose /tmp is another folder:
# its files are called /proc/cygdrive/c/... then, which is the same everywhere
# Nothing of ~/.ssh is read or written: every ssh here has -F; at the end known_hosts is looked at, by time and size

S=$TMP/s
SSHD='' KEYGEN=ssh-keygen SKILL=kill SD=$S CLI='' SC=$S
SRV=() SRVP=() ID=id DOG=''
# (ssh.exe does nothing at all without a ProgramData, not even -V, and the runner of the tests takes that away)
if (( WIN )); then export ProgramData; ProgramData=$(cygpath -m "$TMP"); fi

home_ssh() {
    local f h
    h=$(eval "echo ~$(id -un)")
    for f in "$h/.ssh/known_hosts" "$HOME/.ssh/known_hosts" ${USERPROFILE:+"$(cygpath -u "$USERPROFILE" 2>/dev/null)/.ssh/known_hosts"}; do
        if [[ -e $f ]]; then stat -c '%s %Y' -- "$f" 2>/dev/null || stat -f '%z %m' -- "$f"; else echo none; fi
    done
}
# sv COMMAND... - a program of the server's runtime: its paths are not ours to translate (MSYS2 would)
sv() { MSYS2_ARG_CONV_EXCL='*' "$@"; }
# none WHY - rc 1, the last tests of the file: there is no sshd, or no such ssh
none() {
    if [[ ${KT_SSHD_MUST-} == 1 && ${2-} != may ]]; then is "ssh and sshd of this row" "$1" there; else skip "a real sshd" "$1"; fi
    t_done
    return 1
}
sshd_stop() {
    local rc=$? p
    for p in ${SRVP[@]+"${SRVP[@]}"}; do if [[ -s $p ]]; then "$SKILL" "$(<"$p")" 2>/dev/null; fi; done
    for p in ${SRV[@]+"${SRV[@]}"}; do kill "$p" 2>/dev/null; done
    if [[ -n $DOG ]]; then kill "$DOG" 2>/dev/null; fi
    SRV=() SRVP=() DOG=''
    return "$rc"
}
# dog - stops them when this shell has been killed (a time limit of the runner's)
dog() {
    local o=$BASHPID
    if [[ -n $DOG ]]; then kill "$DOG" 2>/dev/null; fi
    ( trap - EXIT; trap '' HUP INT; DOG=''; while kill -0 "$o" 2>/dev/null; do sleep 1; done; sshd_stop ) </dev/null >/dev/null 2>&1 & DOG=$!
    disown "$DOG" 2>/dev/null
}
there() { "$SKILL" -0 "$1" 2>/dev/null || { [[ $SKILL == kill ]] && kill -0 -- "-$1" 2>/dev/null; }; }

sshd_start() {
    local n=${#SRV[@]} i j c=$S/sc${#SRV[@]}
    for (( i = 0; i < 8; i++ )); do
        PORT=$(( 20000 + (RANDOM * 32768 + RANDOM) % 30000 ))
        {
            printf '%s\n' "Port $PORT" 'ListenAddress 127.0.0.1' "HostKey $SD/$1" "AuthorizedKeysFile $SD/auth" "PidFile $SD/pid$n" 'StrictModes no' \
                'PasswordAuthentication yes' 'PermitRootLogin prohibit-password' 'MaxStartups 50'
            # (OpenSSH 9.8 and later: a refused login would cost the next one its turn)
            if [[ -n ${NOPENAL-} ]]; then echo 'PerSourcePenalties no'; fi
        } > "$c"
        : > "$S/log$n"; rm -f -- "$S/pid$n"
        sv "$SSHD" -D -f "$SD/sc$n" -E "$SD/log$n" </dev/null >"$S/out$n" 2>&1 &
        SRV[n]=$! SRVP[n]=$S/pid$n
        disown "${SRV[n]}" 2>/dev/null
        for (( j = 0; j < 100; j++ )); do
            if grep -q 'Server listening on 127.0.0.1' "$S/log$n" && [[ -s $S/pid$n ]]; then dog; return 0; fi
            if ! kill -0 "${SRV[n]}" 2>/dev/null; then break; fi
            sleep 0.1
        done
        kill "${SRV[n]}" 2>/dev/null
    done
    return 1
}
# key NAME PHRASE - a key of the client's. (Cygwin: what a file inherits may be more than ssh allows a key)
key() { "$KG" -q -t ed25519 -N "$2" -C user -f "$SC/$1"; if [[ $SC == "$S" ]]; then chmod 600 "$S/$1"; fi; }
conf() { printf '%s\n' "$@" "${BASE[@]}" "  IdentityFile $SC/$ID" > "$S/c"; }

# client USER - KCL_SSH: the ssh CLI with the settings of conf
client() {
    : > "$S/known"
    BASE=('Host gate' '  HostKeyAlias gate' 'Host inner' '  HostKeyAlias inner' '  ProxyJump gate' 'Host twin' '  HostKeyAlias twin' 'Host *' '  HostName 127.0.0.1' "  Port $PORT" "  User $1"
        '  IdentitiesOnly yes' '  IdentityAgent none' '  PasswordAuthentication no' '  KbdInteractiveAuthentication no' "  UserKnownHostsFile $SC/known" '  GlobalKnownHostsFile none')
    conf
    printf '#!%s\nif [[ ${1-} == -V ]]; then exec %q -V; fi\nexec %q -F %q "$@"\n' "$BASH" "$CLI" "$CLI" "$SC/c" > "$S/ssh"; chmod +x "$S/ssh"
    # (a jump is started by way of it)
    export KCL_SSH=$S/ssh SHELL=/bin/sh
}

real() {
    local d x
    HOME_SSH=$(home_ssh)
    for x in "${KT_SSHD-}" /usr/sbin/sshd /usr/bin/sshd /sbin/sshd /usr/local/sbin/sshd; do if [[ -n $x && -x $x ]]; then SSHD=$x; break; fi; done
    if [[ $1 == any ]]; then
        set -- own; if (( WIN )) && { ! type -P ssh || [[ $(ssh -V 2>&1) == *for_Windows* ]]; } >/dev/null; then set -- exe; fi
    fi
    if [[ $1 == exe ]]; then
        if (( WIN )); then CLI=$(cygpath -u 'C:\Windows\System32\OpenSSH\ssh.exe'); fi
        if [[ -z $CLI || ! -x $CLI ]]; then none "no ssh.exe of Windows here" may; return; fi
    else
        CLI=$(type -P ssh)
        if [[ -n $CLI && $("$CLI" -V 2>&1) == *for_Windows* ]]; then none "the ssh here is that of Windows: 010 has it" may; return; fi
    fi
    if [[ -z $SSHD || -z $CLI ]]; then none "ssh: ${CLI:-none}, sshd: ${SSHD:-none}"; return; fi
    # (the folder as it is: a name of 8.3 or a link in it would come back another from `pwd`)
    mkdir "$S" && chmod 700 "$S"
    if [[ -n ${KT_SSHD-} ]] && (( WIN )); then
        SD=/proc/cygdrive$(x=$(cygpath -m "$S"); printf '/%s%s' "${x%%:*}" "${x#?:}")
        d=${SSHD%/*}
        for x in "$d" "$d/../../bin"; do if [[ -x $x/ssh-keygen.exe ]]; then KEYGEN=$x/ssh-keygen.exe SKILL=$x/kill.exe; fi; done
        sv "$KEYGEN" -q -t ed25519 -N '' -C host -f "$SD/hk" && sv "$KEYGEN" -q -t ed25519 -N '' -C host -f "$SD/hk2"
        sv "${KEYGEN%/*}/chmod.exe" 600 "$SD/hk" "$SD/hk2"
        # (its dll beside its tools)
        printf '#!%s\nPATH=%q:$PATH exec %q "$@"\n' "$BASH" "${KEYGEN%/*}" "$SSHD" > "$S/sshd"; chmod +x "$S/sshd"; SSHD=$S/sshd
    else
        "$KEYGEN" -q -t ed25519 -N '' -C host -f "$S/hk" && "$KEYGEN" -q -t ed25519 -N '' -C host -f "$S/hk2"
        chmod 600 "$S/hk" "$S/hk2"
        if [[ $(id -u) == 0 ]]; then mkdir -p /run/sshd /var/empty 2>/dev/null; fi
    fi
    KG=ssh-keygen
    if [[ $1 == exe ]]; then SC=$(cygpath -m "$S") KG=${CLI%/*}/ssh-keygen.exe; fi
    key id ''
    cat "$S/id.pub" > "$S/auth"
    eval "trap -- 'sshd_stop; '${OLD_EXIT} EXIT"
    printf 'PerSourcePenalties no\nHostKey %s\n' "$SD/hk" > "$S/sc0"
    NOPENAL=''; if sv "$SSHD" -t -f "$SD/sc0" >/dev/null 2>&1 </dev/null; then NOPENAL=1; fi
    if ! sshd_start hk; then none "sshd does not start: $(tail -n 3 "$S/log0" "$S/out0" 2>&1 | tr '\n' ' ')"; return; fi
    client "$(id -un)"
}
# knows NAME KEY - NAME with the host key $S/KEY in known_hosts
knows() { printf '%s %s\n' "$1" "$(cut -d' ' -f1,2 "$S/$2.pub")" >> "$S/known"; }
real_done() { sshd_stop; is "known_hosts of this user is as before" "$(home_ssh)" "$HOME_SSH"; t_done; }
# (the file's own trap, kept as text: in real it is run behind ours)
OLD_EXIT=$(trap -p EXIT); OLD_EXIT=${OLD_EXIT#trap -- }; OLD_EXIT=${OLD_EXIT% EXIT}
