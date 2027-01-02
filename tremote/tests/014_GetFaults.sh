#!/usr/bin/env bash
# GetFaults - a connection that breaks or an answer that is none, at each place of a Get; files that change while they are read; a full disk; an
# Esc: in the folder here is only what is whole, each other one has its reason, and nothing is left at either end.
source "$(dirname "${BASH_SOURCE[0]}")/trm_testlib.sh"
t_init GetFaults "$0" "$@"
source "$TRM_TESTS/trm_get.sh"
D=$TMP/d
fresh() { rm -rf "$D"; mkdir -p "$D/sub/deep"; cp "$TMP/big" "$D/big"; cp "$TMP/big" "$D/sub/big"; printf abc > "$D/a"; printf 1 > "$D/sub/1"; printf 2 > "$D/sub/deep/2"; }
head -c 2000001 /dev/urandom > "$TMP/big"
fresh
TRemote.new r
r.Init me@host; r.Limit = 60
lost='the connection was lost before it had come'

# fault WHAT Q I DO [MIX] - a Get of ${LEARN[@]} with one answer spoilt, piece I of question Q
fault() {
    fs FS_AT="$2.$3" FS_DO="$4" FS_MIX="${5-}"; r.Close; r.Connect
    get "$D" "${LEARN[@]}"; sound "$D"
    local a="$R|$WHYS|$(ls -A "$TO" | tr '\n' ' ')|$BAD"
    call r.IsReady; a+="|${R%% *}"; if [[ $WANT != *'||0' ]]; then is "$1" "$a" "$WANT|1"; else is "$1" "$a" "$WANT"; fi
}

kt_test_section "014: a break in the list"
LEARN=(big a)
WANT='1 the connection to host is lost|away|||'
fault "before it" 1 1 end
fault "in its first line" 1 1 cut:9
fault "in it" 1 1 cut:80
fault "before its last byte" 1 1 cut:-1
fault "behind it, before its end" 1 end end
fault "a byte of somebody else's in it" 1 1 mix:30 x
kt_test_section "014: a break in one file by cat"
LEARN=(big)
WANT="0 1|away|big: $lost||"
fault "before the first piece" 2 1 end
fault "in the first line of one" 2 2 cut:9
fault "in a piece" 2 2 cut:300000
fault "one byte of a piece is missing" 2 2 cut:-1
fault "between two" 2 2 end
fault "before the last one" 2 3 end
fault "behind it: the end is missing" 2 end end
fault "text of somebody else's in front of a piece" 2 2 mix:head hello
fault "... in a piece" 2 2 mix:1000 hello
fault "... instead of its end" 2 2 zero
# (the `head` of the BSDs reads ahead: what comes at once with the end goes with it, and nobody misses anything)
if [[ $OSTYPE == darwin* || $OSTYPE == freebsd* ]]; then fs; r.Close; r.Connect; get "$D" big; sound "$D"; is "a Get of it" "$R|$WHYS|$(ls "$TO")|$BAD" "0 0|||big|"; was=$WANT WANT='0 0|||big ||0'; fi
fault "... behind the last one" 2 end mix:end hello
if [[ $OSTYPE == darwin* || $OSTYPE == freebsd* ]]; then WANT=$was; fi
fault "a piece with another number" 2 2 num
fault "a break before the list is read again" 3 1 end
fault "... in it" 3 1 cut:50
kt_test_section "014: a break in a tar"
LEARN=(sub a)
WANT="0 2|away|sub: $lost"$'\n'"a: $lost||"
fault "before the first piece" 2 1 end
fault "in a piece" 2 2 cut:300000
fault "between two" 2 2 end
fault "the end is missing" 2 end end
fault "text of somebody else's in a piece" 2 2 mix:1000 hello
fault "before the list is read again" 3 end end
fs; call r.Connect; is "Connect is good again" "$R" '0 |old'
get "$D" sub a; sound "$D"; is "... and a Get" "$R$WHYS$BAD $(ls "$TO")" $'0 0| a\nsub'
kt_test_section "014: portions"
__TRM_PART=(1 268435456 33554432)
LEARN=(a sub big)
WANT="0 1|away|big: $lost|a sub |"
fault "those before the break are there" 6 2 end
WANT="0 2|away|sub: $lost"$'\n'"big: $lost|a |"
fault "... their list was read again" 5 1 end
__TRM_PART=(400 268435456 33554432)

kt_test_section "014: a file that changes while it is read"
# change WHAT WANT COMMAND... - done there behind the first piece
change() {
    fresh
    printf 'cd "%s" || exit\n%s\n' "$D" "$3" > "$TMP/run"
    fs FS_AT=2.1 FS_RUN="$TMP/run"; r.Close; r.Connect; get "$D" "${LEARN[@]}"
    is "$1" "$R|$WHYS|$(cd "$TO" && find . -type f | LC_ALL=C sort | tr '\n' ' ')" "$2"
}
LEARN=(big)
c='0 1||big: it was changed while it was read|'
change "it grows" "$c" 'echo more >> big'
change "it shrinks" "$c" ': > big; head -c 1000 sub/big > big'
change "another one has its name, as big and as old" "$c" 'cp big x; touch -r big x; mv -f x big'
change "another time" "$c" 'touch -t 202001010000 big'
change "it goes" '0 1||big: it vanished while it was read|' 'rm big'
change "a folder has its name" "$c" 'rm big; mkdir big'
LEARN=(sub a)
change "in a folder: that file is not there, the folder has a \`?\`" '0 1||sub: ?1 changed while they were read: big|./a ./sub/1 ./sub/deep/2 ' 'echo more >> sub/big'
change "... gone" '0 1||sub: ?2 vanished while they were read: deep, deep/2|./a ./sub/1 ./sub/big ' 'rm -r sub/deep'
change "a new one in it" '0 1||sub: ?1 new there since then: deep/new|./a ./sub/1 ./sub/big ./sub/deep/2 ' 'echo > sub/deep/new'
if (( WIN )); then skip "the folder they are in goes" "it is in use"
else LEARN=(a); change "the folder they are in goes" '0 1||a: it vanished while it was read|' 'cd ..; mv d d.old'; fi
rm -rf "$D.old"
call r.IsReady; is "... the connection stays" "$R" "0 old|old"

kt_test_section "014: a full disk here"
fresh; fs; r.Close; r.Connect
mkdir "$TMP/full"; old=$PATH h=$(type -P head)
# (the writes of the tool: `head -c N FILE`)
printf '#!/bin/sh\ncase $2:$3 in ??????*:*/p) "%s" -c 1000 "$3"; echo "head: write error: No space left on device" >&2; exit 1 ;; esac\nexec "%s" "$@"\n' "$h" "$h" > "$TMP/full/head"; chmod +x "$TMP/full/head"
__TRM_PART=(1 268435456 33554432)
PATH=$TMP/full:$PATH; get "$D" big a; PATH=$old
is "one that has no room is told, the others come" "$R|$WHYS|$(ls "$TO")" "0 1||big: only a part of it came, or another file (the disk is full here)|a"
call r.IsReady; is "... the connection stays" "$R" "0 old|old"
__TRM_PART=(400 268435456 33554432)
get "$D" big a; is "... and is good for the next one" "$R$WHYS" "0 0|"
sed 's/in ??????/in ?/' "$TMP/full/head" > "$TMP/full/h"; cat "$TMP/full/h" > "$TMP/full/head"; rm "$TMP/full/h"
PATH=$TMP/full:$PATH; get "$D" a; PATH=$old; is "no room for the list" "$R$(ls -A "$TO")" "1 the disk is full here|"
call r.IsReady; is "... the connection stays" "$R" "0 old|old"
# (a dd that cannot write its piece, from the third on: two are for the list)
mkdir "$TMP/dd"; : > "$TMP/dd/n"
printf '#!/bin/sh\ncase $* in *count=*) echo >> "%s"; if [ $(wc -l < "%s") -gt %%s ]; then exit 1; fi ;; esac\nexec "%s" "$@"\n' "$TMP/dd/n" "$TMP/dd/n" "$(type -P dd)" > "$TMP/dd/f"
for x in 0 2 4; do
    # shellcheck disable=SC2059 # a format
    printf "$(<"$TMP/dd/f")\n" "$x" > "$TMP/dd/dd"; chmod +x "$TMP/dd/dd"; : > "$TMP/dd/n"
    fs FS_PATH="$TMP/dd"; r.Close; r.Connect; get "$D" a big; x="$x $R $WHYS"
    call r.IsReady; is "no room there for a piece: ${x%% *}" "${x#* }$(ls -A "$TO") ${R%% *}" "$(case $x in 0*) echo "1 host has no room for a temporary folder|  0" ;; \
        *) printf '0 2| a: the other end has no room for a temporary folder\nbig: the other end has no room for a temporary folder 0' ;; esac)"
done
fs; r.Close; r.Connect
if [[ $(id -u) != 0 ]] && (( ! WIN )); then
    chmod 500 "$TMP/far"; get "$D" a; is "no room there" "$R" "1 host has no room for a temporary folder|"; chmod 700 "$TMP/far"
    call r.IsReady; is "... the connection stays" "$R" "0 old|old"
else skip "no room there" "every folder can be written"; fi

kt_test_section "014: an Esc"
# esc WHAT AFTER - cancelled when AFTER is true
esc() { while tjob.isRunning; do tjob.poll; if eval "$AFTER"; then tjob.cancel; fi; sleep 0.02; done; }
stop() {
    AFTER=$2; shift 2
    : > "$FS_PIDS"; r.Close; r.Connect; TOS=$(( TOS + 1 )) TO=$TMP/to/$TOS; mkdir -p "$TO"; NM=("$@")
    tjob.new; tjob.onWait esc; tjob.stage -p "$TMP/to"; : > "$TMP/o"
    r.GetJob "$D" NM "$TO" W; tjob.add -o "$TMP/o" "${W[@]}"; c=0; tjob.run || c=$?; tjob.end
    call r.IsReady; c+=" ${R%% *}"; n=$(grep -c . "$FS_PIDS")
    over
    R="$c$R $(ls -A "$TO")$(ls -A "$TMP/to" | grep '^\.')"
}
fs FS_LOG="$TMP/log" FS_DELAY=0.2; : > "$TMP/log"
stop "" '(( $(grep -c . "$TMP/log") > 5 ))' sub; is "between the pieces: nothing runs, nothing is left" "$R" "1 1 "
# (with FS_LOG the other end is a session of its own, as an sshd makes it: our end, which kills a slow ssh, does not reach it)
mkdir "$TMP/slow"
printf '#!/bin/sh\ncase $1 in --version) echo "tar (GNU tar) 1"; exit ;; esac\necho $$ >> "%s"\nhead -c 100000 /dev/zero; exec sleep 50\n' "$FS_PIDS" > "$TMP/slow/tar"
printf '#!/bin/sh\necho $$ >> "%s"\nexec sleep 50\n' "$FS_PIDS" > "$TMP/slow/find"; chmod +x "$TMP/slow"/*
mv "$TMP/slow/find" "$TMP/slow/f"
fs FS_PATH="$TMP/slow" FS_LOG="$TMP/log"; stop "" '(( $(grep -c . "$FS_PIDS") > 2 ))' sub; is "a tar there that says nothing for long" "$R $n" "1 1  3"
mv "$TMP/slow/f" "$TMP/slow/find"
stop "" '(( $(grep -c . "$FS_PIDS") > 2 ))' sub; is "... a find" "$R $n" "1 1  3"
fs FS_PATH="$TMP/slow" FS_LOG="$TMP/log"; r.Connect; r.Limit = 2; get "$D" sub; is "Limit" "$R" "1 host has not answered for 2 s|away"
over; is "... nothing runs, nothing is left" "$R" ''
fs; r.Limit = 60; r.Connect; get "$D" a; is "Get is good again" "$R$WHYS" "0 0|"
r.delete
over; is "nothing is left at the other end" "$R" ''
t_done
