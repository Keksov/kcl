#!/usr/bin/env bash
# 005_TwoSessions.sh - two sessions on one file: two processes that append 200
# records each, of 100 and of 900 bytes; both make the file at once; one appends
# while the other compacts (a shim of cp or mkdir, not timing); one removes a
# value the other has in memory. Every case has a folder of its own (newdir).

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/trl_testlib.sh"
trl_init "$(basename "$0" .sh)" "$@"
WANT=$TMP/want WAS=$TMP/was

start() { newdir; mkdir -- "$D"; fresh "$F"; }
# with RECORD...: F with these records, m anew on it
with() { newdir; mkdir -- "$D"; want "$F" "$@"; cp -- "$F" "$WAS"; fresh "$F"; }

# writer NAME BYTES COUNT: a process that waits for $D.gate/go, then adds COUNT values
# whose records, both LFs counted, have BYTES bytes
writer() {
    "$BASH" -c "source '$KBOOL'; source '$UNIT' || exit 9
TRecentList.new l '$F'
printf -v pad '%*s' \$(( $2 - 4 - 4 )) ''; pad=\${pad// /$1}
: > '$D.gate/ready.$1'
SECONDS=0; until [[ -e '$D.gate/go' ]]; do (( SECONDS < 30 )) || exit 8; done
for (( i = 1000; i < 1000 + $3; i++ )); do l.Add \"\$i\$pad\" || exit 7; done" </dev/null
}
# pair BYTES COUNT: writers `a` and `b` at the same time; REPLY = their rc
pair() {
    local pa pb ra=0 rb=0
    # (beside the case's folder, which may be left to the Add to make)
    mkdir -- "$D.gate"
    writer a "$1" "$2" & pa=$!
    writer b "$1" "$2" & pb=$!
    SECONDS=0; until [[ -e $D.gate/ready.a && -e $D.gate/ready.b ]] || (( SECONDS >= 30 )); do :; done
    : > "$D.gate/go"
    wait "$pa" || ra=$?
    wait "$pb" || rb=$?
    REPLY="$ra $rb"
}
# whole BYTES: REPLY = "records-of-a records-of-b damaged header-lines"
whole() {
    local l m a=0 b=0 bad=0 h=0 LC_ALL=C
    local -A seen=()
    while IFS= read -r l; do
        if [[ -z $l ]]; then continue; fi
        if [ "$l" = "$HEAD" ]; then h=$(( h + 1 )); continue; fi
        # (four digits, the writer's letter, two TABs, that many bytes, once)
        m=${l:4:${#l} - 6}
        if (( ${#l} != $1 - 2 )) || [[ ${l:0:4} != [0-9][0-9][0-9][0-9] || $l != *"$TAB$TAB" || -n ${seen[$l]+x} ]]; then bad=$(( bad + 1 ))
        elif [[ -z ${m//a/} ]]; then a=$(( a + 1 ))
        elif [[ -z ${m//b/} ]]; then b=$(( b + 1 ))
        else bad=$(( bad + 1 )); fi
        seen[$l]=1
    done < "$F"
    REPLY="$a $b $bad $h"
}

kt_test_section "005: two processes append"
for n in 100 900; do
    newdir; mkdir -- "$D"; printf '%s\n' "$HEAD" > "$F"
    pair "$n" 200; is "200 records of $n bytes each: both wrote" '0 0'
    whole "$n"; is "... all 400 whole, the first line once" '200 200 0 1'
done

kt_test_section "005: both make the file at once"
bad=''
for (( r = 0; r < 8; r++ )); do
    newdir
    pair 100 3; [[ $REPLY == '0 0' ]] || bad+=" rc:$REPLY"
    whole 100
    [[ $REPLY == '3 3 0 1' || $REPLY == '3 3 0 2' ]] || bad+=" $REPLY"
done
REPLY=$bad; is "8 times: every record there, the first line once or twice" ''
# (the other one gets in between: mkdir is run by the Add that makes the file)
newdir
shim mkdir 'real "$@" || exit
printf "# kbool recent list 1\n\ntheirs\t\t\n" >> "$F"'
fresh "$F"
shims; call Add mine; noshims
is "another one has made it while this one was about to" '0 none'
printf '%s\n' "$HEAD" "" "theirs$TAB$TAB" "$HEAD" "" "mine$TAB$TAB" > "$WANT"
same "... its record stays: the first line is added, never written over" "$F" "$WANT"
call Load; rows; is "... the first line twice is read" 'mine theirs'

# (between two looks of Add: seen in ci 52609857134, `notfile`, and nothing of that
# session was written any more)
newdir; mkdir -- "$D"; fresh "$F"
eval "real_$(declare -f trecentlist._notfile)"
trecentlist._notfile() { printf '%s\n\ntheirs\t\t\n' "$HEAD" > "$F"; real_trecentlist._notfile; }
call Add mine; a=$REPLY
eval "$(declare -f real_trecentlist._notfile | sed '1s/^real_//')"
call Add more; REPLY="$a/$REPLY"
is "... between the looks at what is there" '0 none/0 none'
call Load; rows; is "... every record there" 'more mine theirs'
# (what bash 5.1-5.3 does now and then to a child that ends at once)
newdir; fresh "$F"
umask() { builtin umask "$@"; trap 'exit 254' EXIT; }
call Add mine; unset -f umask
is "the status of the child that makes the file is lost" '0 none'
want "$WANT" "mine$TAB$TAB"; same "... the record is written" "$F" "$WANT"

kt_test_section "005: an append while the other compacts"
# (cp is run by the rewriting, after the file was read and before its last look)
with "a$TAB$TAB" "b$TAB$TAB"
shim cp 'if [[ ! -e $TMP/once ]]; then : > "$TMP/once"; printf "\nother\t\t\n" >> "$F"; fi
real "$@"'
shims; call Remove a; noshims
is "Remove: the whole step begins again" '0 none'
want "$WANT" "b$TAB$TAB" "other$TAB$TAB"
same "... the other one's record is kept" "$F" "$WANT"
left "$D"; is "... nothing beside it" f
with "a$TAB$TAB" "b$TAB$TAB"
shim cp 'printf "\no%s\t\t\n" "$(grep -c . "$F")" >> "$F"; echo x >> "$TMP/count"
real "$@"'
shims; call Remove a; noshims
is "somebody who writes every time: write" '1 write'
REPLY=$(grep -c x "$TMP/count"); is "... after five times" 5
want "$WANT" "a$TAB$TAB" "b$TAB$TAB" "o3$TAB$TAB" "o4$TAB$TAB" "o5$TAB$TAB" "o6$TAB$TAB" "o7$TAB$TAB"
same "... nothing is rewritten" "$F" "$WANT"
left "$D"; is "... nothing beside it" f
call Remove a; is "... then a good one" '0 none'
with "1$TAB$TAB" "2$TAB$TAB" "3$TAB$TAB" "4$TAB$TAB" "5$TAB$TAB"
shim cp 'if [[ ! -e $TMP/load ]]; then : > "$TMP/load"; printf "\nother\t\t\n" >> "$F"; fi
real "$@"'
m.Max = 1; shims; call Load; noshims
is "a compaction at Load" '0 none'
want "$WANT" "other$TAB$TAB"; same "... takes what was added into account" "$F" "$WANT"
with "a$TAB$TAB" "b$TAB$TAB"
shim cp 'printf "notes\n" > "$F"
real "$@"'
shims; call Remove a; noshims
is "the file becomes a foreign one while it is rewritten" '1 foreign'
printf 'notes\n' > "$WANT"; same "... it is not touched" "$F" "$WANT"
left "$D"; is "... nothing beside it" f
with "a$TAB$TAB" "b$TAB$TAB"
shim cp 'real "$@"; rm -f -- "$F"'
shims; call Remove a; noshims
is "the file is deleted while it is rewritten" '0 none'
left "$D"; is "... it is not made again, nothing left" ''

kt_test_section "005: what another session has removed"
with
m.Max = 2; m.Add x; m.Add y
other "$F" 'o.Remove x'
want "$WANT" "y$TAB$TAB"; same "the other one removes a value this one has in memory" "$F" "$WANT"
for i in 1 2 3 4 5 6 7 8; do m.Add y; done
rows; is "... this one still shows it" 'y x'
call Close; is "... its Close compacts" '0 none'
same "... the value stays gone" "$F" "$WANT"
with "k$TAB$TAB"
m.Load; other "$F" 'o.Remove k'
m.Max = 1; for i in 1 2 3 4 5; do m.Add z; done; m.Close
want "$WANT" "z$TAB$TAB"; same "... also one that it has read" "$F" "$WANT"
with "a$TAB$TAB" "b$TAB$TAB"
m.Load; other "$F" 'o.Clear; o.Add n'; call Remove b
is "Remove after another one's Clear: nothing of this memory goes back" '0 none'
want "$WANT"; printf '\nn\t\t\n' >> "$WANT"; same "... the file has the other one's only" "$F" "$WANT"

kt_test_log "005_TwoSessions.sh completed"
