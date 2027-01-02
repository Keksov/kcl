#!/usr/bin/env bash
# Faults - a login that fails, in words; an answer that is late, cut at each place, has the wrong number
# or never comes: no array is touched, the connection is ended, and the next Connect is good again.
source "$(dirname "${BASH_SOURCE[0]}")/trm_testlib.sh"
t_init Faults "$0" "$@"
D=$TMP/d
mkdir "$D" "$D/sub"; printf abc > "$D/a b"; : > "$D/z"
P=$(cd -P "$D" && pwd)
TRemote.new r
r.Init me@host; r.Limit = 60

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
# fault WHAT FS_DO [FS_MIX] - at the listing
fault() {
    fs FS_AT=2 FS_DO="$2" FS_MIX="${3-}"; r.Close; r.Connect; keep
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
# (a job that the login has left in the background writes to the same pipe)
fault "a byte of somebody else's in a name" mix:20 x
fault "a name of somebody else's" mix:16 b/
fault "a text in the rows" mix:40 '[1] Done'
fault "... in front of the head line" mix:head x
fault "... with an LF" mix:head $'x\n'
fs FS_AT=2 FS_DO=mix:end FS_MIX=x; r.Close; r.Connect; call r.List "$D" A; a=$R; call r.List "$D" A
# (the head of the BSDs reads more than it has to: it may have taken that byte away)
if [[ $R == "0 3|$P" ]] && [[ $OSTYPE == darwin* || $OSTYPE == freebsd* ]]; then R=$lost; fi
is "... behind the last byte: the next question notices" "$a $R" "0 3|$P $lost"
fs FS_DO=mix:1 FS_MIX=9; r.Close; call r.Connect; is "... in the first answer" "${R%% (*}" '1 host has no shell for this login|away'
N=(z); fs FS_AT=2 FS_DO=mix:0 FS_MIX='0 '; r.Close; r.Connect; call r.Count "$D" N; is "... in a count" "$R" "$lost"
N=()
for x in end cut:20 cut:-1 num; do
    fs FS_AT=2 FS_DO=$x; r.Close; r.Connect; call r.Count "$D" N; is "a count, $x" "$R" "$lost"
done
for x in end cut:5 cut:-1 num; do fs FS_DO=$x; r.Close; call r.Connect; a=${R%|away}; is "the first answer, $x" "${a%% (*}" '1 host has no shell for this login'; done
fs FS_DELAY=0.6; call r.Connect; a=$R; call r.List "$D" A; is "late answers" "$a $R ${A_name[*]}" "0 |old 0 3|$P a b sub z"
fs FS_AT=2 FS_DO=stall; r.Close; r.Connect; r.Limit = 1; keep; ms; a=$REPLY
call r.List "$D" A; ms; a=$(( REPLY - a )); b=$R; rows A name
is "one that never comes: an end after Limit" "$b $R" $'1 host has not answered for 1 s|away k1\nk2'
if (( a >= 1000 )); then b=yes; else b="$a ms"; fi; is "... not before" "$b" yes; soon "... and then" "$a"
ended; is "... and that ssh, which did not go by itself, has been ended" "$R" ''
r.Limit = 60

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
    local b=$2 n LC_ALL=C
    r.Connect; r.ListJob "$D" W
    # (HOW@: the names' length is put there)
    if [[ $b == *@* ]]; then n=${b#*$'\n'}; n=${n%%/$'\n'*}/; b=${b/@/ ${#n}}; fi
    b+=$'\n'${r_data[_num]}
    printf 'KFM %s 0 %s\n%s' "${r_data[_num]}" "${#b}" "$b" > "$TMP/o"
    keep; call r.ListRead "$TMP/o" A
    if [[ -n ${3-} ]]; then is "$1" "$R ${A_name[*]}" "$3"; else is "forged, $1" "$R ${A_name[*]}" "$lost k1 k2"; fi
}
n=$'\n'
row='81a4 644 3 5' dir='41ed 755 0 6'
forge "not at all" "2 2 0 -c@${n}a/b/$n$row$n$dir$n=/p" "0 2|/p a b"
forge "a name less" "2 2 0 -c@${n}a/$n$row$n$dir$n=/p"
forge "a name more" "2 2 0 -c@${n}a/b/c/$n$row$n$dir$n=/p"
forge "an empty name" "2 2 0 -c@${n}a//$n$row$n$dir$n=/p"
forge "a row less" "2 2 0 -c@${n}a/b/$n$row$n=/p"
forge "a row more" "2 2 0 -c@${n}a/b/$n$row$n$dir$n$dir$n=/p"
forge "something behind the path" "2 2 0 -c@${n}a/b/$n$row$n$dir$n=/p${n}x"
forge "no LF behind the names" "2 2 0 -c@${n}a/b/$row$n$dir$n=/p"
forge "no path" "2 2 0 -c@${n}a/b/$n$row$n$dir$n"
forge "a name .." "2 2 0 -c@${n}a/../$n$row$n$dir$n=/p"
forge "a size that is no number" "2 2 0 -c@${n}a/b/${n}81a4 644 x[0] 5$n$dir$n=/p"
forge "a mode that is none" "2 2 0 -c@${n}a/b/${n}81a4 \$(x) 5 5$n$dir$n=/p"
forge "a time that is none" "2 2 0 -c@${n}a/b/${n}81a4 644 5 1e5$n$dir$n=/p"
for x in '644 5- 5' '644 008 5' '644 5 1-2' '644 5 --2' '644 5 -' '688 5 5'; do forge "numbers that are none: $x" "2 2 0 -c@${n}a/b/${n}81a4 $x$n$dir$n=/p"; done
x=1234567890123456789
forge "a size of 19 digits" "2 2 0 -c@${n}a/b/${n}81a4 644 $x 5$n$dir$n=/p"
forge "... of 18" "2 2 0 -c@${n}a/b/${n}81a4 644 ${x%?} 5$n$dir$n=/p" "0 2|/p a b"
forge "a time of 19 digits" "2 2 0 -c@${n}a/b/${n}81a4 644 5 -$x$n$dir$n=/p"
forge "the same name twice" "2 2 0 -c@${n}a/a/$n$row$n$dir$n=/p"
forge "a name with a dot among the others" "2 2 0 -c@${n}.a/b/$n$row$n$dir$n=/p"
forge "... and one without behind them" "2 1 0 -c@${n}a/b/$n$row$n$dir$n=/p"
forge "a path that is none" "2 2 0 -c@${n}a/b/$n$row$n$dir$n=p"
forge "one in hex" "2 2 0 -c@${n}a/b/$n$row$n$dir$n#2f0a78" "0 2|/"$'\n'"x a b"
forge "... of half a byte more" "2 2 0 -c@${n}a/b/$n$row$n$dir$n#2f0a7"
forge "... that is no hex" "2 2 0 -c@${n}a/b/$n$row$n$dir$n#2f0g"
forge "... with a NUL" "2 2 0 -c@${n}a/b/$n$row$n$dir$n#2f00"
printf -v x '%016380d' 0; x=${x//0/a}
forge "... of 16 KB" "2 2 0 -c@${n}a/b/$n$row$n$dir$n#2f$x" "0 2|/$(printf "%08190d" 0 | LC_ALL=C tr 0 '\252') a b"
forge "... of more" "2 2 0 -c@${n}a/b/$n$row$n$dir$n#2f${x}aaaa"
forge "a link that leads to half a byte" "2 2 1 -c@${n}a/b/$n-${n}0$n$row$n$dir$n=$n#616$n=/p"
forge "... to what is no text" "2 2 1 -c@${n}a/b/$n-${n}0$n$row$n$dir$n=${n}x$n=/p"
forge "a length of the names that is another" "2 2 0 -c 3${n}a/b/$n$row$n$dir$n=/p"
forge "an index too many" "1 1 0 -c@ 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0${n}a/$n$row$n=/p"
a=$__TRM_MAX __TRM_MAX=1
forge "too many entries: in words" "2 2 0 -c@${n}a/b/$n$row$n$dir$n=/p" "1 more than 1 entries: $D on host| k1 k2"
call r.IsReady; is "... the connection is good" "$R" '0 old|old'
__TRM_MAX=$a
# (what would be cut into 2 000 000 words: it must not get that far. Looked at where it is refused)
keep=$(declare -f tremote._lost)
eval "$(sed 's/^{/{ WORDS="${#__trm_f[@]} ${#__trm_s4[@]}";/' <<< "$keep")"
x=a/; while (( ${#x} < 4000000 )); do x+=$x; done
# much TEXT - as the answer
much() { r.Connect; r.ListJob "$D" W; printf 'KFM %s 0 %s\n%s\n%s' "${r_data[_num]}" "$(( ${#1} + 1 + ${#r_data[_num]} ))" "$1" "${r_data[_num]}" > "$TMP/o"; WORDS=none; call r.ListRead "$TMP/o" A; }
much "2 2 0 -c ${#x}$n$x$n$row$n$dir$n=/p"; is "2 000 000 names where two were announced: they are not cut" "$R $WORDS" "$lost 0 0"
x=a$n; while (( ${#x} < 4000000 )); do x+=$x; done
much "2 2 0 -c 4${n}a/b/$n$x=/p"; is "... as many lines" "$R $WORDS" "$lost 0 0"
eval "$keep"; x=''
forge "a time before 1970" "2 2 0 -c@${n}a/b/${n}81a4 644 0 -2$n$dir$n=/p" "0 2|/p a b"
forge "more without a dot than there are" "2 3 0 -c@${n}a/b/$n$row$n$dir$n=/p"
forge "a first line that is none" "2 2 0 -x@${n}a/b/$n$row$n$dir$n=/p"
forge "links, and no rows for them" "2 2 1 -c@${n}a/b/$n$row$n$dir$n=/p"
forge "a kind of link that is none" "2 2 1 -c@${n}a/b/$n-${n}7$n$row$n$dir$n=$n=$n=/p"
if [[ $body != *$'a b/sub/z/'* || $head != 'KFM '* ]]; then a=no; else a=yes; fi; is "(the answers look like that)" "$a" yes
# count WHAT TEXT - the same for a count
count() {
    local b=$2
    r.Connect; r.CountJob "$D" N W; b+=$'\n'${r_data[_num]}
    printf 'KFM %s 0 %s\n%s' "${r_data[_num]}" "${#b}" "$b" > "$TMP/o"
    call r.CountRead "$TMP/o"; is "a count, $1" "$R" "${3-$lost}"
}
count "not at all" '1 2 3 123456789012345678 1' '0 1 2 3 123456789012345678 1|old'
for x in '01 2 3 4 0' '1 2 3 08 0' '1 2 3 1234567890123456789 0' '1 2 3 4 2' '1 2 3 4 00' ' 1 2 3 4 0' '1 2 3 4 5 0' '1 2 3 -4 0'; do count "$x" "$x"; done
r.delete
t_done
