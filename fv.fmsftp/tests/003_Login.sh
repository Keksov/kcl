#!/usr/bin/env bash
# 003_Login.sh - Open and the login, over the stand-in for ssh: when a server is asked at all, the questions and their answers, No
# and Esc, a wrong password, a changed key; what Close leaves; a connection that has gone is made again, once.
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fms_testlib.sh"
fms_init "$(basename "$0" .sh)" "$@"
server
stubs
D=$TMP/d
mkdir -p "$D/sub" "$TMP/home/hs"; D=$(cd "$D" && pwd -P)
export HOME=$TMP/home
H=$(cd "$HOME" && pwd -P)
: > "$D/a"
# how many ssh were started
n_() { REPLY=$(wc -l < "$TMP/words"); REPLY=${REPLY//[!0-9]/}; }
# (each start, and its words)
cat > "$TMP/ssh1" <<E
#!$BASH
if [[ \${1-} != -V ]]; then echo "\$*" >> "$TMP/words"; fi
exec "$KCL_SSH" "\$@"
E
chmod +x "$TMP/ssh1"; KCL_SSH=$TMP/ssh1; : > "$TMP/words"
# what the objects leave, and the processes
none_() { ended; local p=$R; kept; R="$p$R"; }
# R = of how many connections kfm is told (FV_APP_SHELL_CLOSE), and how many descriptors, all of them open
fds() { local f n=0 l="${FV_APP_SHELL_CLOSE[*]}"; for f in $l; do if { : >&"$f"; } 2>/dev/null || { : <&"$f"; } 2>/dev/null; then n=$(( n + 1 )); else n=bad; break; fi; done; R="${#FV_APP_SHELL_CLOSE[@]} $n"; }

kt_test_section "003: Open"
fs
for x in 'me:S3cret@h' '-oProxyCommand=x' 'h:srv' "h:/a/../b"; do opn "$x"; is "wrong text, $x: a reason" "${R%% *}" 1; done
n_; none_; is "... and nothing was started or is left" "$REPLY $R" '0 '
opn "me@h:2222:$D"; is "the full form" "$R" "0 me@h:2222:@/d"
has "the words for ssh" "$(<"$TMP/words")" '-l me -p 2222 -- h'
n_; fds; is "one ssh, its descriptors told to kfm" "$REPLY $R" '1 1 3'
rd "$P"; is "the folder" "$R" "0 a sub"
cls; none_; is "Close: nothing is left" "$R" ''
opn h; is "no folder: the home folder, as the server tells it" "$V" "h:$H"; rd "$P"; is "... read" "$R" '0 hs'; cls
opn "h:$D/nope"; is "a folder that is not there: Open does not look" "${R%% *}" 0; rd "$P"; has "... Read does" "$R" '1 '; is "... no away" "${R##*\~}" "$R"; cls
fs FS_SAY='ssh: Could not resolve hostname nohost: Name or service not known'
opn nohost:/x; has "no such host" "$R" '1 there is no host nohost ('; none_; is "... nothing is left of an Open that failed" "$R" ''
KCL_SSH=$TMP/no-such opn h:/x; is "no ssh" "${R%% *}" 1; none_; is "... nothing is left" "$R" ''

kt_test_section "003: a host that is not known"
K='h ED25519 SHA256:AbCdEf0123456789'
: > "$TMP/known"
fs FS_KEY="$K" FS_KNOWN="$TMP/known"
ans no; opn "me@h:$D"; is "No: as Esc, nothing is written" "$R $(<"$TMP/known")" '2 '
is "what is asked, and the title" "$SAYS" "ask Login at me@h: h is not known here yet. Its ED25519 key has the fingerprint

SHA256:AbCdEf0123456789

Is it the right server? After a Yes its key is kept.|"
none_; is "... nothing is left" "$R" ''
ans yes; opn "me@h:$D"; is "Yes" "${R%% *} $(<"$TMP/known")" "0 $K"; rd "$P"; is "... and there it is" "$R" '0 a sub'; cls
ans; opn "me@h:$D"; is "then it is known" "${R%% *} $SAYS" '0 '; cls
W='@@@@@@@@@@@
@    WARNING: REMOTE HOST IDENTIFICATION HAS CHANGED!     @
Offending ED25519 key in /h/.ssh/known_hosts:7
Host key for h has changed and you have requested strict checking.
Host key verification failed.'
fs FS_SAY="$W"; : > "$TMP/words"
ans yes yes; opn "me@h:$D"; n_
is "a changed key: refused, and nobody is asked" "$SAYS ${R%%;*}" ' 1 the key of h has changed: another server, or somebody in between'
has "... with its line in known_hosts" "$R" '/h/.ssh/known_hosts:7'; none_; is "... nothing is left" "$R" ''

kt_test_section "003: a password"
PW='Qz7plain w%"^$x'"'"'* '$'\303\251'
fs FS_ASK="me@h's password: |$PW" FS_GOT="$TMP/got"
# nowhere TEXT - R = where TEXT is: a variable, the environment, a file below TMPDIR
nowhere() { local r=''; if declare -p | LC_ALL=C grep -vE '^declare -[-a-zA-Z]* (PW|BASH_|_=|FS_ASK)' | LC_ALL=C grep -F -- "$1" | LC_ALL=C grep -vq 'FS_ASK'; then r+='a variable '; fi; if env | LC_ALL=C grep -v ^FS_ASK | LC_ALL=C grep -qF -- "$1"; then r+='the environment '; fi; r+=$(holds "$1" "$TMPDIR"); R=$r; }
ans "=$PW"; opn "me@h:$D"; is "the right one" "${R%% *} $SAYS" "0 secret Login at me@h: me@h's password: |"
is "... RESULT is empty after it" "$(grep -c . "$TMP/got")" 1
SAYS=''; kill $(tail -n 1 "$FS_PIDS") 2>/dev/null; ended
ans; rd "$P"; is "the connection has gone: Read makes a new one, and nobody is asked again" "$R|$SAYS" '0 a sub|'
fds; is "... its descriptors are the new ones" "$R" '1 3'
ANS=() A_=''; nowhere "${PW:0:8}"; is "(while it is kept, it is in a variable, and in no other place)" "$R" 'a variable '
c Close; nowhere "${PW:0:8}"; is "after Close the password is nowhere" "$R" ''
fv.fm._plDo "$O.delete"; none_; is "... and nothing else is left" "$R" ''
ans '=wrong-one'; : > "$TMP/words"; opn "me@h:$D"; has "a wrong one: ssh's reason" "$R" '1 h has refused the login (me@h: Permission denied (publickey,password).)'
ANS=() A_=''; none_; x=$R; nowhere wrong-one; is "... nothing is left" "$x$R" ''
ans no; opn "me@h:$D"; is "Esc in the question" "$R" 2; none_; is "... nothing is left" "$R" ''
ans '='; opn "me@h:$D"; is "an empty one is an answer" "${R%% *}" 1
: > "$TMP/known"
fs FS_KEY="$K" FS_KNOWN="$TMP/known" FS_ASK="Password: |one
Verification code: |123"
ans yes =one =123; opn "me@h:$D"; is "a key, a password, a code: one after the other" "${R%% *} ${SAYS//[!|]/}" '0 |||'; rd "$P"; is "... and there it is" "$R" '0 a sub'
cls; ans no; opn "me@h:$D"; is "a new object does not know it" "${SAYS##*: }" '|'; is "... " "$R" 2

kt_test_section "003: a connection that goes"
fs; opn "me@h:$D"; rd "$P"; p1=$P o1=$O
opn "me@h:$D/sub"; rd "$P"; is "two panels on one server: two connections" "$R" "0 "
fds; is "... and the descriptors of both" "$R" '2 6'
cls; O=$o1; rd "$p1"; is "... one closed, the other lives" "$R" '0 a sub'
: > "$TMP/words"; kill $(tail -n 2 "$FS_PIDS") 2>/dev/null
"__FV_FS_R_$O.Close"
fs FS_SAY='ssh: connect to host h port 22: Connection refused'
rd "$p1"; n_; is "it cannot be made again: one try, the word away" "$R $REPLY" '1 h takes no ssh connections there (ssh: connect to host h port 22: Connection refused)~away 1'
c Count "$p1" NONE_; is "... Count: a reason" "${R%% *}" 1
fs FS_DO=end FS_AT=2; : > "$TMP/words"
rd "$p1"; n_; is "it goes while it is asked: away, and nothing is asked twice" "${R%% *} ${R##*\~} $REPLY" '1 away 1'
fs; : > "$TMP/words"; rd "$p1"; n_; is "the next Read connects again" "$R $REPLY" '0 a sub 1'
cls; none_; is "nothing is left" "$R" ''
t_done
kt_test_log "003_Login.sh completed"
