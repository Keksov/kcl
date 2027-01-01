#!/usr/bin/env bash
# Faults - a login that fails, in words; an answer that is late, cut at each place, has the wrong number
# or never comes: no array is touched, the connection is ended, and the next Connect is good again.
source "$(dirname "${BASH_SOURCE[0]}")/trm_testlib.sh"
t_init Faults "$0" "$@"
D=$TMP/d
mkdir "$D" "$D/sub"; printf abc > "$D/a b"; : > "$D/z"
P=$(cd -P "$D" && pwd)
TRemote.new r
r.Init me@host; r.Limit = 20

kt_test_section "004: logins"
# says WORDS REASON
says() { fs FS_SAY="$1"; call r.Connect; is "ssh says: ${1##*$'\n'}" "$R" "1 $2|away"; }
says 'ssh: connect to host h port 22: Connection refused' 'host takes no ssh connections there (ssh: connect to host h port 22: Connection refused)'
says 'ssh: Could not resolve hostname h: Name or service not known' 'there is no host host (ssh: Could not resolve hostname h: Name or service not known)'
says $'ssh: connect to host h port 22: Connection timed out\r' 'host does not answer (ssh: connect to host h port 22: Connection timed out)'
says 'ssh: connect to host h port 22: No route to host' 'there is no way to host (ssh: connect to host h port 22: No route to host)'
says 'ssh: connect to host h port 22: Network is unreachable' 'there is no way to host (ssh: connect to host h port 22: Network is unreachable)'
says 'me@h: Permission denied (publickey).' 'host has refused the login (me@h: Permission denied (publickey).)'
says $'No ED25519 host key is known for h and you have requested strict checking.\nHost key verification failed.' 'the key of h is not known here (Host key verification failed.)'
says $'@ WARNING: REMOTE HOST IDENTIFICATION HAS CHANGED! @\nHost key verification failed.' 'the key of host has changed: another server, or somebody in between (Host key verification failed.)'
says $'@ WARNING: REMOTE HOST IDENTIFICATION HAS CHANGED! @\r\nAdd correct host key in /h/known to get rid of this message.\r\nOffending RSA key in /h/known:3\r\nHost key for [gate]:22 has changed and you have requested strict checking.\r\nHost key verification failed.\r' \
    'the key of [gate]:22 has changed: another server, or somebody in between; the one that is known is in /h/known:3 (Host key verification failed.)'
says $'@ WARNING: REVOKED HOST KEY DETECTED! @\nHost key verification failed.' 'the key of host is marked as revoked (Host key verification failed.)'
printf -v x '%01999999d' 0
fs FS_SAY_FILE="$TMP/much"; printf '%s\nssh: connect to host h port 22: Connection refused\n' "$x" > "$TMP/much"; call r.Connect
is "the last line of 2 MB" "$R" '1 host takes no ssh connections there (ssh: connect to host h port 22: Connection refused)|away'
says $'something \e[1m new' 'no connection to host (something ?[1m new)'
fs FS_SH='echo This account is not available.'; call r.Connect
is "no shell there, and what came instead" "$R" '1 host has no shell for this login (This account is not available.)|away'
fs FS_SH=true; call r.Connect; is "nothing at all" "$R" '1 host has no shell for this login|away'
fs FS_TEXT=3000; call r.Connect; is "a login text in front" "$R" '0 |old'
call r.List "$D" A; is "... and a listing" "$R ${A_name[*]}" "0 3|$P a b sub z"
fs FS_TEXT=70000; r.Close; call r.Connect; is "one of 70 KB is too much" "$R" '1 host sends more than 64 KB of text before its shell is there|away'
call r.IsReady; is "... not connected then" "$R" '1 old|old'
call r.List "$D" A; is "List without a connection" "$R" '1 there is no connection to host|away'

kt_test_section "004: answers"
keep() { A_name=(k1 k2) A_kind=(f d) A_size=(1 '') A_mtime=(1 2) A_mode=(7 7) A_ld=('' '') A_link=('' ''); }
kept=$'k1|f|1|1|7||\nk2|d||2|7||'
F=(name kind size mtime mode ld link)
lost='1 the connection to host is lost|away'
# fault WHAT FS_DO - at the listing
fault() {
    fs FS_AT=2 FS_DO="$2"; r.Close; r.Connect; keep
    call r.List "$D" A; local a=$R; rows A "${F[@]}"; a+=" $R"
    call r.IsReady; is "$1: nothing of it is taken" "$a $R" "$lost $kept 1 old|old"
}
fault "the connection ends before the answer" end
fault "a cut in the head line" cut:7
fault "a cut behind it" cut:21
fault "a cut in the names" cut:31
fault "a cut before the last byte" cut:-1
fault "a wrong number" num
fault "a byte less, and a NUL" zero
fs; call r.Connect; is "Connect is good again" "$R" '0 |old'
call r.List "$D" A; is "... and a listing" "$R ${A_name[*]}" "0 3|$P a b sub z"
N=()
for x in end cut:20 cut:-1 num; do
    fs FS_AT=2 FS_DO=$x; r.Close; r.Connect; call r.Count "$D" N; is "a count, $x" "$R" "$lost"
done
for x in end cut:5 cut:-1 num; do fs FS_DO=$x; r.Close; call r.Connect; a=${R%|away}; is "the first answer, $x" "${a%% (*}" '1 host has no shell for this login'; done
fs FS_DELAY=0.6; call r.Connect; a=$R; call r.List "$D" A; is "late answers" "$a $R ${A_name[*]}" "0 |old 0 3|$P a b sub z"
fs FS_AT=2 FS_DO=stall; r.Close; r.Connect; r.Limit = 1; keep; ms; a=$REPLY
call r.List "$D" A; ms; a=$(( REPLY - a )); b=$R; rows A name
is "one that never comes: an end after Limit" "$b $R" $'1 host has not answered for 1 s|away k1\nk2'
if (( a >= 1000 && a < 6000 )); then b=yes; else b="$a ms"; fi; is "... in time" "$b" yes
ended; is "... and that ssh, which did not go by itself, has been ended" "$R" ''
r.Limit = 20

kt_test_section "004: files that are no answer"
fs; r.Connect
declare -a W=()
go() { : > "$TMP/o"; tjob.new; tjob.add -o "$TMP/o" "${W[@]}"; tjob.run; tjob.end; }
call r.ListJob "$D" W; is "ListJob: how many words" "$R" "0 ${#W[@]}|old"
go; cp "$TMP/o" "$TMP/good"; call r.ListRead "$TMP/o" A; is "ListRead of its output" "$R" "0 3|$P"
call r.ListRead "$TMP/o" A; is "... a second time: no answer is awaited" "$R" "$lost"
r.Connect; r.ListJob "$D" W; go; call r.ListRead "$TMP/good" A; is "the output of an earlier one: another number" "$R" "$lost"
r.Connect; r.ListJob "$D" W; go; call r.CountRead "$TMP/o"; is "a listing read as a count" "$R" "$lost"
r.Connect; r.ListJob "$D" W; call r.ListRead "$TMP/nope" A; is "no file there" "$R" "$lost"
r.Connect; r.ListJob "$D" W; call r.ListJob "$D" W; is "a question while one is open ends the connection" "$R" '1 there is no connection to host|away'
call r.ListRead; is "malformed: ListRead" "$R" '2 |old'
# forge WHAT TEXT [WANT] - TEXT as the answer, with its number and the length
head=$(head -n 1 "$TMP/good"); body=$(tail -n +2 "$TMP/good"; echo .); body=${body%.}
forge() {
    local b=$2 LC_ALL=C
    r.Connect; r.ListJob "$D" W
    printf 'KFM %s 0 %s\n%s' "${r_data[_num]}" "${#b}" "$b" > "$TMP/o"
    keep; call r.ListRead "$TMP/o" A
    if [[ -n ${3-} ]]; then is "$1" "$R ${A_name[*]}" "$3"; else is "forged, $1" "$R ${A_name[*]}" "$lost k1 k2"; fi
}
n=$'\n'
row='81a4 644 3 5' dir='41ed 755 0 6'
forge "not at all" "2 2 0 -c${n}a/b/$n$row$n$dir$n=/p" "0 2|/p a b"
forge "a name less" "2 2 0 -c${n}a/$n$row$n$dir$n=/p"
forge "a name more" "2 2 0 -c${n}a/b/c/$n$row$n$dir$n=/p"
forge "an empty name" "2 2 0 -c${n}a//$n$row$n$dir$n=/p"
forge "a row less" "2 2 0 -c${n}a/b/$n$row$n=/p"
forge "a row more" "2 2 0 -c${n}a/b/$n$row$n$dir$n$dir$n=/p"
forge "something behind the path" "2 2 0 -c${n}a/b/$n$row$n$dir$n=/p${n}x"
forge "no LF behind the names" "2 2 0 -c${n}a/b/$row$n$dir$n=/p"
forge "no path" "2 2 0 -c${n}a/b/$n$row$n$dir$n"
forge "a name .." "2 2 0 -c${n}a/../$n$row$n$dir$n=/p"
forge "a size that is no number" "2 2 0 -c${n}a/b/${n}81a4 644 x[0] 5$n$dir$n=/p"
forge "a mode that is none" "2 2 0 -c${n}a/b/${n}81a4 \$(x) 5 5$n$dir$n=/p"
forge "a time that is none" "2 2 0 -c${n}a/b/${n}81a4 644 5 1e5$n$dir$n=/p"
for x in '644 5- 5' '644 008 5' '644 5 1-2' '644 5 --2' '644 5 -' '688 5 5'; do forge "numbers that are none: $x" "2 2 0 -c${n}a/b/${n}81a4 $x$n$dir$n=/p"; done
forge "a time before 1970" "2 2 0 -c${n}a/b/${n}81a4 644 0 -2$n$dir$n=/p" "0 2|/p a b"
forge "more without a dot than there are" "2 3 0 -c${n}a/b/$n$row$n$dir$n=/p"
forge "a first line that is none" "2 2 0 -x${n}a/b/$n$row$n$dir$n=/p"
forge "links, and no rows for them" "2 2 1 -c${n}a/b/$n$row$n$dir$n=/p"
forge "a kind of link that is none" "2 2 1 -c${n}a/b/$n-${n}7$n$row$n$dir$n=$n=$n=/p"
if [[ $body != *$'a b/sub/z/'* || $head != 'KFM '* ]]; then a=no; else a=yes; fi; is "(the answers look like that)" "$a" yes
r.delete
t_done
