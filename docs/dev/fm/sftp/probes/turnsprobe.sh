#!/usr/bin/env bash
# turnsprobe.sh -- the second probe (the first: sftpprobe.sh), everything over one kept connection; for kcl/docs/dev/fm/sftp/PLAN.md: an sshd of this user on 127.0.0.1:${PORT:-42022} with its own keys and
# settings in a temporary folder, and what the ssh of this system does with the calls the plan wants to make.
# `s: ` lines for the log; a diagnostic: never fails, every call bounded, nothing of ~/.ssh is read.
#   PORT=N turnsprobe.sh [CLIENT-SSH]      another client (Windows' own ssh.exe), the server stays this system's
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
if [[ -n ${SERVE-} ]]; then mkdir -p "$SERVE"; cp "$T/hk.pub" "$T/hk" "$SERVE/"; : > "$SERVE/auth"; sed "s#$T/auth#$SERVE/auth#; s#$T/pid#$SERVE/pid#; s#^Port .*#Port 42030#" "$T/sc" > "$SERVE/sc"; cp "$T/hk" /tmp/hk.serve; chmod 600 /tmp/hk.serve; sed -i "s#^HostKey .*#HostKey /tmp/hk.serve#" "$SERVE/sc"; "$SSHD" -f "$SERVE/sc" -E "$SERVE/log"; say "serving, rc $?"; fi
# names
cd "$T/r" || exit 0
n=0; for f in 'two words' 'q"u' "it's" $'li\nne' 'Привет' $'\xff\xfe' 'st*[1]?' '-dash' $'t\tb' $'e\e[1m' ' lead' 'trail ' 'b\303s'; do if printf x > "./$f" 2>/dev/null; then (( ++n )); fi; done
mkdir dir; ln -s dir ldir; ln -s no lno; touch -t 202002030405.06 ./-dash
say "names made here: $n of 13"
same() { (cd "$1" && { find . | sort; cat ./* 2>/dev/null; } | cksum); }
U=''; tar --version 2>/dev/null | grep -q GNU && U=--no-unquote
# ---- probe 4: everything over the one kept connection; in turns: behind every answer inside an action the client says a line
coproc K { exec "${S[@]}" t 'exec sh'; } 2>/dev/null
k=$K_PID; i1=${K[1]} o0=${K[0]}; exec {in}>&"$i1" {out}<&"$o0"
cat >&$in <<'R'
LC_ALL=C; export LC_ALL; exec 3<&0 4>&1
kfm_out() { printf 'KFM %s %s\n' "$1" "${#2}" >&4; printf %s "$2" >&4; }
kfm_more() { read -r kfm_l <&3 && [ "$kfm_l" = more ]; }
# (an empty file has no "go": no two answers without a line or data of the client between them)
kfm_take() { if [ "$1" = 0 ]; then : > "$2"; else kfm_out 0 go; head -c "$1" <&3 > "$2"; fi; kfm_out $? "$(wc -c < "$2" | tr -d ' ')"; }
# the output of a command in pieces; dd takes what the pipe has and never more than it was asked for
kfm_give() {
    p=$1; shift; { "$@" 2>/dev/null </dev/null; echo $? > "$p.rc"; } | while :; do
        dd bs=65536 count=64 2>/dev/null > "$p"; n=$(wc -c < "$p" | tr -d ' '); [ "$n" = 0 ] && break; printf 'KFM 0 %s\n' "$n" >&4; cat "$p" >&4; kfm_more || break; done
    kfm_out "$(cat "$p.rc")" ''
}
# pieces of the client into a command; `whole` only when the piece of length 0 has come
kfm_put() {
    p=$1; shift; echo cut > "$p.ok"
    while :; do kfm_out 0 go; read -r n <&3 || break; [ "$n" = 0 ] && { echo whole > "$p.ok"; break; }; head -c "$n" <&3 > "$p" && cat "$p" || { kfm_out 1 stop; kfm_more; break; }; done 2>/dev/null | "$@" >/dev/null 2>&1
    kfm_out $? "$(cat "$p.ok")"
}
# a long command: its answer comes from the side, and the shell waits for the client's line; the end of input ends the command
kfm_long() { ( "$@" </dev/null & p=$!; trap 'kill "$p"' TERM; wait "$p"; r=$?; trap '' TERM; kfm_out "$r" '' ) & c=$!; read -r _ <&3 || kill "$c"; wait "$c"; }
kfm_slow() { i=0; while [ $i -lt 7 ]; do i=$((i+1)); echo $i >> "$1"; sleep 1; done; }
R
ans() { local h; RC='no answer' N=0; : > "$T/an"; IFS= read -r -t 20 h <&$out || return 1; set -- $h; RC=$2; N=$3; [[ $N == 0 ]] || b 20 head -c "$N" <&$out > "$T/an"; }
q() { [[ $1 == "$2" ]] && echo the same || echo NOT the same; }
head -c 9000001 /dev/urandom > "$T/up"; : > "$T/empty"; mkdir -p "$T/up d"
for f in up empty up; do t=$(us); n=$(wc -c < "$T/$f" | tr -d ' ')
    echo "kfm_take $n '$T/up d/$f'" >&$in; g=none; if [[ $n != 0 ]]; then ans; g=$(cat "$T/an"); cat "$T/$f" >&$in; fi; ans
    say "up, $f: $g, rc $RC, $(cat "$T/an") of $n, $(ms "$t"), $(cmp "$T/$f" "$T/up d/$f" >/dev/null 2>&1 && echo the same || echo NOT the same)"
done
cp "$T/up" "$T/r/dir/up"
give() { : > "$T/dn"; PCS=0; while ans && [[ $RC == 0 && $N != 0 ]]; do cat "$T/an" >> "$T/dn"; (( ++PCS )); echo more >&$in; done; }
t=$(us); echo "kfm_give '$T/pc' cat '$T/up'" >&$in; give; say "down: rc $RC, $PCS pieces, $(ms "$t"), $(cmp "$T/up" "$T/dn" >/dev/null 2>&1 && echo the same || echo NOT the same)"
echo "kfm_give '$T/pc' cat '$T/up' '$T/none'" >&$in; give; say "a command that fails at its end: rc $RC"
t=$(us); echo "cd '$T/r'; kfm_give '$T/pc' tar -cf - $U -- *" >&$in; give; tm=$(ms "$t"); rm -rf "${T:?}/w"; mkdir "$T/w"; tar -xf "$T/dn" -C "$T/w" 2>/dev/null; say "a tar down: rc $RC, $PCS pieces, $tm, $(q "$(same "$T/r")" "$(same "$T/w")")"
put() { PCS=0; while ans && [[ $RC == 0 && $(cat "$T/an") == go ]]; do dd bs=65536 count=64 2>/dev/null > "$T/pl"; n=$(wc -c < "$T/pl" | tr -d ' '); echo "$n" >&$in; [[ $n == 0 ]] && break; cat "$T/pl" >&$in; (( ++PCS )); done; if [[ $RC != 0 ]]; then say "  the other end: $(cat "$T/an")"; echo more >&$in; fi; ans; }
rm -rf "${T:?}/w"; mkdir "$T/w"; (cd "$T/r" && tar -cf "$T/o.tar" $U -- *)
t=$(us); echo "kfm_put '$T/pc' tar -xf - -C '$T/w'" >&$in; put < "$T/o.tar"; tm=$(ms "$t"); say "a tar up: rc $RC, $(cat "$T/an"), $PCS pieces, $tm, $(q "$(same "$T/r")" "$(same "$T/w")")"
echo "kfm_put '$T/pc' false" >&$in; put < "$T/o.tar"; say "a tar up that fails at the other end: rc $RC, $(cat "$T/an"), $PCS pieces"; echo "kfm_out 0 next" >&$in; ans; say "  behind it: $(cat "$T/an")"
t=$(us); echo "kfm_long sleep 1" >&$in; ans; r=$RC; echo more >&$in; echo "kfm_out 0 next" >&$in; ans; say "a long command: rc $r, then '$(cat "$T/an")' rc $RC, $(ms "$t")"
( trap '' PIPE; echo "kfm_long kfm_slow '$T/slow'" >&$in ) || say "the connection was gone"; sleep 2.5; kill -9 "$k"; wait "$k" 2>/dev/null; eval "exec $in>&- $out<&- $i1>&- $o0<&-"
n=$(wc -l < "$T/slow" | tr -d ' '); sleep 3; say "the client killed during it: $n steps then, $(wc -l < "$T/slow" | tr -d ' ') 3 s later"
# the placing: what ln and mv do when the name has become a folder
mkdir "$T/plc"; cd "$T/plc" || exit 0; mkdir x d1 d2; echo n > n; ln n x 2>/dev/null; say "ln onto a folder: rc $?, in it: $(ls x)"; ln -T n x 2>/dev/null; say "ln -T: rc $?"; ln -h n x 2>/dev/null; say "ln -h: rc $?"
mv d1 d2; say "mv a folder onto a folder: rc $?, in it: $(ls d2)"; echo m > m; rm x/n; mv -T m x 2>/dev/null; say "mv -T: rc $?"; mv -h m x 2>/dev/null; say "mv -h: rc $?, in the folder: $(ls x)"
# options of a user's settings, with and without the plan's fixed list
FIX=(-T -o RemoteCommand=none -o PermitLocalCommand=no -o ForwardAgent=no -o ForwardX11=no -o ClearAllForwardings=yes -o Tunnel=no -o ControlMaster=no -o ControlPath=none -o RequestTTY=no -o EscapeChar=none)
for o in '' 'StdinNull=no' 'SessionType=default' 'ForkAfterAuthentication=no'; do r=$(b 10 "${S[@]}" "${FIX[@]}" ${o:+-o "$o"} t 'echo in' </dev/null 2>&1 | head -1); say "the fixed list ${o:+and $o}: $r"; done
{ cat "$T/c"; printf '  RemoteCommand echo remote\n  RequestTTY force\n  PermitLocalCommand yes\n  LocalCommand echo local\n  ControlMaster auto\n  ControlPath %s/m/%%C\n' "$P"; } > "$T/c2"
S2=("$SSH" -F "$P/c2" -o LogLevel=ERROR); say "bad settings, without the list: $(b 10 "${S2[@]}" t 'echo in' </dev/null 2>&1 | head -2 | tr '\n' ' '); with it: $(b 10 "${S2[@]}" "${FIX[@]}" t 'echo in' </dev/null 2>&1 | head -2 | tr '\n' ' ')"
say done
exit 0
