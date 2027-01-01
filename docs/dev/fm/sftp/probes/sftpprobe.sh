#!/usr/bin/env bash
# sftpprobe.sh -- for kcl/docs/dev/fm/sftp/PLAN.md: an sshd of this user on 127.0.0.1:${PORT:-42022} with its own keys and
# settings in a temporary folder, and what the ssh of this system does with the calls the plan wants to make.
# `s: ` lines for the log; a diagnostic: never fails, every call bounded, nothing of ~/.ssh is read.
#   PORT=N sftpprobe.sh [CLIENT-SSH]      another client (Windows' own ssh.exe), the server stays this system's
set -u
export LC_ALL=C.UTF-8 MSYS2_ARG_CONV_EXCL='*'
say() { printf 's: %s\n' "$*"; }
T=$(mktemp -d "${AT:-/tmp}/sftpp.XXXXXX") || exit 0
chmod 700 "$T"; mkdir "$T/r" "$T/m" "$T/w"
TMO=''; for t in timeout gtimeout; do if "$t" 5 true 2>/dev/null; then TMO=$t; break; fi; done
b() { local s=$1; shift; if [[ -n $TMO ]]; then "$TMO" -k 1 "$s" "$@"; else "$@"; fi; }
us() { local t=$EPOCHREALTIME; printf '%s' "${t/[.,]/}"; }
ms() { local t; t=$(us); printf '%d ms' $(( (t - $1) / 1000 )); }

SSHD=''; for d in /usr/sbin /usr/bin /sbin /usr/local/sbin; do if [[ -x $d/sshd ]]; then SSHD=$d/sshd; break; fi; done
SRV=''; for d in /usr/lib/openssh /usr/lib/ssh /usr/libexec /usr/libexec/openssh /usr/sbin /usr/lib64/ssh; do if [[ -x $d/sftp-server ]]; then SRV=$d/sftp-server; break; fi; done
SSH=${1:-ssh}
say "$(uname -s) $(uname -r | cut -c1-20), bash $BASH_VERSION, uid $(id -u)"
say "client: $(type -P "$SSH") $("$SSH" -V 2>&1); sshd: ${SSHD:-none}; sftp-server: ${SRV:-none}"
say "tar: $(tar --version 2>&1 | head -1); sh: $(ls -l /bin/sh | sed 's/.* \/bin/\/bin/'); setsid: $(type -P setsid)"
trap '[[ -f $T/pid ]] && kill "$(cat "$T/pid")" 2>/dev/null; cd /; rm -rf -- "${T:?}"' EXIT
[[ -n $SSHD || -n ${AT-} ]] || { say "no sshd here"; exit 0; }

ssh-keygen -q -t ed25519 -N '' -C host -f "$T/hk"; ssh-keygen -q -t ed25519 -N '' -C user -f "$T/id"; cp "$T/id.pub" "$T/auth"
[[ $(id -u) == 0 ]] && mkdir -p /run/sshd /var/empty 2>/dev/null
cat > "$T/sc" <<C
Port ${PORT:-42022}
ListenAddress 127.0.0.1
HostKey $T/hk
AuthorizedKeysFile $T/auth
PidFile $T/pid
StrictModes no
PasswordAuthentication no
PermitRootLogin prohibit-password
Subsystem sftp ${SRV:-internal-sftp}
C
if [[ -n ${AT-} && -f $AT/hk.pub ]]; then cat "$T/id.pub" >> "$AT/auth"; cp "$AT/hk.pub" "$T/hk.pub"; else "$SSHD" -f "$T/sc" -E "$T/log"; fi || { say "sshd rc $?"; sed 's/^/s:   /' "$T/log" | head; exit 0; }
sleep 1
printf '[127.0.0.1]:%s %s\n' "${PORT:-42022}" "$(cut -d' ' -f1,2 "$T/hk.pub")" > "$T/known"
P=$T; if [[ $SSH == *.exe ]]; then P=$(cygpath -m "$T"); fi
if [[ $SSH == *.exe ]]; then "${SSH%/*}/ssh-keygen.exe" -q -t ed25519 -N '' -C win -f "$P/idw"; cat "$T/idw.pub" >> "$T/auth"; [[ -n ${AT-} ]] && cat "$T/idw.pub" >> "$AT/auth"; KEY=$P/idw; else KEY=$T/id; fi
cat > "$T/c" <<C
Host t
  HostName 127.0.0.1
  Port ${PORT:-42022}
  User $(id -un)
  IdentityFile $KEY
  IdentitiesOnly yes
  IdentityAgent none
  UserKnownHostsFile $P/known
  GlobalKnownHostsFile none
  StrictHostKeyChecking yes
  BatchMode yes
  ConnectTimeout 5
C
S=("$SSH" -F "$P/c" -o LogLevel=ERROR)
r=$(b 15 "${S[@]}" t 'echo in' </dev/null 2>&1); say "login: $r"
if [[ $r != in ]]; then b 15 "$SSH" -v -F "$P/c" t true </dev/null 2>&1 | tail -5 | sed 's/^/s:   /'; tail -5 "$T/log" | sed 's/^/s:   sshd: /'; exit 0; fi

speed() {
    local i t n m k
    for i in 1 2 3; do t=$(us); b 15 "${S[@]}" t true </dev/null; say "$1 new connection: $(ms "$t")"; done
    b 15 "${S[@]}" -o ControlMaster=yes -o ControlPath="$P/m/%C" -o ControlPersist=15 t true </dev/null >"$T/mo" 2>&1; say "$1 master: rc $? $(head -1 "$T/mo")"
    for i in 1 2 3; do t=$(us); b 15 "${S[@]}" -o ControlPath="$P/m/%C" t true </dev/null >"$T/mo" 2>&1; say "$1 by the master: $(ms "$t") rc $? $(head -1 "$T/mo")"; done
    b 5 "${S[@]}" -O exit -o ControlPath="$P/m/%C" t >/dev/null 2>&1
    coproc K { exec "${S[@]}" t 'exec sh'; } 2>/dev/null
    k=$K_PID; exec {in}>&"${K[1]}" {out}<&"${K[0]}"
    for i in 1 2 3 4; do
        t=$(us); printf '%s\necho "EOA%s $?"\n' "cd '$T/r' && ls -la" "$i" >&$in; b 10 sed -n "/^EOA$i /q;p" <&$out >/dev/null; say "$1 kept shell, answer $i: $(ms "$t")"
    done
    eval "exec $in>&- $out<&- ${K[1]}>&- ${K[0]}<&-"; t=$(us); wait "$k" 2>/dev/null; say "$1 kept shell: its input closed, ended after $(ms "$t")"
}
if [[ -n ${SERVE-} ]]; then mkdir -p "$SERVE"; cp "$T/hk.pub" "$T/hk" "$SERVE/"; : > "$SERVE/auth"; sed "s#$T/auth#$SERVE/auth#; s#$T/pid#$SERVE/pid#; s#^Port .*#Port 42030#" "$T/sc" > "$SERVE/sc"; cp "$T/hk" /tmp/hk.serve; chmod 600 /tmp/hk.serve; sed -i "s#^HostKey .*#HostKey /tmp/hk.serve#" "$SERVE/sc"; "$SSHD" -f "$SERVE/sc" -E "$SERVE/log"; say "serving, rc $?"; fi
speed local
if [[ $(uname -s) == Linux ]] && type -P tc >/dev/null && ${SUDO-} tc qdisc add dev lo root netem delay 25ms 2>/dev/null; then
    speed "50 ms away:"; ${SUDO-} tc qdisc del dev lo root 2>/dev/null
fi

# names
cd "$T/r" || exit 0
n=0; for f in 'two words' 'q"u' "it's" $'li\nne' 'Привет' $'\xff\xfe' 'st*[1]?' '-dash' $'t\tb' $'e\e[1m' ' lead' 'trail ' 'b\303s'; do if printf x > "./$f" 2>/dev/null; then (( ++n )); fi; done
mkdir dir; ln -s dir ldir; ln -s no lno; touch -t 202002030405.06 ./-dash
say "names made here: $n of 13"
printf '%s\n' "cd '$T/r' && tar -cf - ./*; exit" | b 15 "${S[@]}" t 'exec sh' > "$T/a.tar" 2>"$T/e"; say "a tar down: rc ${PIPESTATUS[1]}, $(wc -c < "$T/a.tar") bytes $(head -1 "$T/e")"
same() { (cd "$1" && { find . | sort; cat ./* 2>/dev/null; } | cksum); }
tar -xf "$T/a.tar" -C "$T/w"; say "unpacked rc $?; the same names and contents: $([[ $(same "$T/r") == "$(same "$T/w")" ]] && echo yes || echo NO)"
printf '%s\n' "cd '$T/r' && find . ! -name . -prune -printf '%y %Y %s %T@ %m %f\\0'" | b 15 "${S[@]}" t 'exec sh' > "$T/l" 2>"$T/e"; say "find -printf: $(tr -cd '\0' < "$T/l" | wc -c) entries; $(head -1 "$T/e")"
printf 'ls -lan %s/r\n' "$T" > "$T/b"; F=sftp; [[ $SSH == *.exe ]] && F=sftp.exe
b 15 "$F" -q -F "$P/c" -b "$P/b" t 2>"$T/e" | tail -n +2 | head -30 | LC_ALL=C cat -v | sed 's/^/s:   sftp ls: /'

# does sh take more from its input than a line? (a file's bytes right behind the command)
printf 'head -c 5 >/dev/null; echo "the next command ran"\n12345echo behind the data\n' | b 10 "${S[@]}" t 'exec sh' 2>&1 | sed 's/^/s:   data behind a command: /'
printf '4\nabcdrest' | b 10 "${S[@]}" t 'exec sh -c '"'"'IFS= read -r n; head -c "$n"; echo; cat'"'" 2>&1 | sed 's/^/s:   a header line, then data: /'

# an upload cut off: what stays, and does it look whole
up='cd "'$T'/r/dir" && d=$(mktemp -d ./.kfm-up-XXXXXX) || exit 1; trap "rm -rf \"$d\"" EXIT; trap "exit 1" HUP TERM PIPE; cat > "$d/f"; echo "cat rc=$? size=$(wc -c < "$d/f" | tr -d " ")" >> '$T'/upl'
mkfifo "$T/ff"
if [[ $SSH != *.exe ]]; then
    "${S[@]}" t "$up" < "$T/ff" 2>/dev/null & p=$!
    exec 7> "$T/ff"; head -c 300000 /dev/zero >&7; sleep 1; say "upload, during: $(ls -A "$T/r/dir" | tr '\n' ' ')"
    kill -9 "$p"; wait "$p" 2>/dev/null; sleep 2; exec 7>&-; say "upload, 2 s after the client was killed: $(ls -A "$T/r/dir" | tr '\n' ' ')|$(cat "$T/upl" 2>/dev/null)"
fi

# the questions: an unknown host key through askpass, answered by the fingerprint that -v has shown
if [[ $SSH != *.exe ]]; then
    : > "$T/k2"; printf '%s\n' '#!/bin/sh' "printf 'ASKED %s\n' \"\$*\" >> '$T/asked'" "cat '$T/ans'" > "$T/ask"; chmod 700 "$T/ask"
    fp=$(b 10 "$SSH" -v -F "$T/c" -o UserKnownHostsFile="$T/k2" t true </dev/null 2>&1 | grep 'Server host key' | grep -o 'SHA256:[A-Za-z0-9+/]*'); printf '%s\n' "$fp" > "$T/ans"
    SSH_ASKPASS=$T/ask SSH_ASKPASS_REQUIRE=force b 10 "${S[@]}" -o BatchMode=no -o StrictHostKeyChecking=ask -o UserKnownHostsFile="$T/k2" t 'echo in' </dev/null >"$T/mo" 2>&1
    say "host key $fp: answered by the fingerprint rc $? $(head -1 "$T/mo"), known lines $(wc -l < "$T/k2")"
fi
# ---- # probe2.sh -- sourced at the end of sftpprobe.sh: the calls as the plan has them now
# 1. an answer with its length in front, read by `head -c`; 2. the portable listing: names by the shell's glob, parted by `/`, the rest by one
# `stat` without names; 3. tar with a backslash in a name; 4. many files
b 5 "${S[@]}" -O exit -o ControlPath="$P/m/%C" t >/dev/null 2>&1
coproc K { exec "${S[@]}" t 'exec sh'; } 2>/dev/null
k=$K_PID; exec {in}>&"${K[1]}" {out}<&"${K[0]}"
cat >&$in <<'R'
LC_ALL=C; export LC_ALL
kfm_out() { printf 'KFM %s %s\n' "$1" "${#2}"; printf %s "$2"; }
if stat -c %f / >/dev/null 2>&1; then kfm_st() { stat -c '%f %s %Y %i' -- "$@"; }; else kfm_st() { stat -f '%Xp %z %m %i' -- "$@"; }; fi
kfm_ls() {
    cd "$1" 2>/dev/null || { kfm_out 1 "cannot enter"; return; }
    set -- *; if [ $# = 1 ] && [ ! -e "$1" ] && [ ! -L "$1" ]; then shift; fi
    for f in .[!.]* ..?*; do if [ -e "$f" ] || [ -L "$f" ]; then set -- "$@" "$f"; fi; done
    k=; for f do if [ ! -L "$f" ]; then k=${k}0; elif [ -d "$f" ]; then k=${k}1; elif [ -e "$f" ]; then k=${k}0; else k=${k}2; fi; done
    if [ $# = 0 ]; then kfm_out 0 ''; return; fi
    s=$(kfm_st "$@") || { kfm_out 2 "stat"; return; }
    nm=$(printf '%s/' "$@"; echo .)
    kfm_out 0 "$k
$s
$nm"
}
R
ans() { local h; IFS= read -r -t 20 h <&$out || { RC='no answer'; return; }; set -- $h; RC=$2; N=$3; b 20 head -c "$N" <&$out > "$T/an"; }
t=$(us); echo "kfm_ls '$T/r'" >&$in; ans; say "framed listing: rc $RC, $N bytes, got $(wc -c < "$T/an" | tr -d ' '), $(ms "$t"); entries $(tr -cd / < "$T/an" | wc -c | tr -d ' '), rows $(($(grep -ac '' "$T/an")))"
head -3 "$T/an" | sed 's/^/s:   /'
IFS= read -r -d '' a < "$T/an"; a=${a##*$'\n'-dash/}; say "behind -dash: $(printf %q "${a:0:60}")"
mkdir "$T/many"; ( cd "$T/many" && i=0; while (( i < 3000 )); do : > "a file with a longer name $i"; (( ++i )); done )
t=$(us); echo "kfm_ls '$T/many'" >&$in; ans; say "3000 files: rc $RC, $N bytes, $(ms "$t")"
t=$(us); echo "kfm_ls '$T/none'" >&$in; ans; say "no such folder: rc $RC '$(cat "$T/an")' $(ms "$t")"
t=$(us); echo "kfm_ls '$T/w'" >&$in; ans; say "the next one: rc $RC, $N bytes, $(ms "$t")"
eval "exec $in>&- $out<&- ${K[1]}>&- ${K[0]}<&-"; wait "$k" 2>/dev/null
U=''; tar --version 2>/dev/null | grep -q GNU && U=--no-unquote
rm -rf "${T:?}/w"; mkdir "$T/w"; printf '%s\n' "cd '$T/r' && tar -cf - $U -- * ; exit" | b 15 "${S[@]}" t 'exec sh' > "$T/a.tar" 2>"$T/e"; tar -xf "$T/a.tar" -C "$T/w" 2>>"$T/e"; say "tar $U: $([[ $(same "$T/r") == "$(same "$T/w")" ]] && echo the same || echo NOT the same) $(head -1 "$T/e")"
say done
exit 0
