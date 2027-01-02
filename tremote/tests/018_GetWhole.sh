#!/usr/bin/env bash
# GetWhole - what is told as whole is whole: a tar, find or cat that fails there, a tar that fails here, an answer without an end, and notes that
# cannot be written here. No disk is needed that is bad or full: stand-ins say what a program says then.
source "$(dirname "${BASH_SOURCE[0]}")/trm_testlib.sh"
t_init GetWhole "$0" "$@"
source "$TRM_TESTS/trm_get.sh"
umask 022
D=$TMP/d B=$TMP/bin
mkdir -p "$B" "$D/sub/deep"
head -c 100000 /dev/urandom > "$D/sub/big"; printf abc > "$D/a"; printf 1 > "$D/sub/1"; printf 2 > "$D/sub/deep/2"; cp "$D/sub/big" "$D/sub/c: d"
# (the tar there: while $TMP/pad is there, the file that it names has zeros for the tar, as GNU tar puts them for what it cannot read; then $TMP/say, status $TMP/rc)
printf '#!/bin/sh\nT="%s" R="%s"\n' "$TMP" "$(type -P tar)" > "$B/tar"
cat >> "$B/tar" <<'SH'
case $1 in --version) exec "$R" --version ;; esac
if [ -e "$T/pad" ]; then f=$(cat "$T/pad"); cp -p "$f" "$T/was"; dd if=/dev/zero of="$f" bs=1000 count=100 conv=notrunc 2>/dev/null; touch -r "$T/was" "$f"; fi
"$R" "$@"
if [ -e "$T/pad" ]; then dd if="$T/was" of="$f" bs=1000 conv=notrunc 2>/dev/null; touch -r "$T/was" "$f"; fi
if [ -e "$T/die" ]; then kill -KILL $$; fi
cat "$T/more" 2>/dev/null
cat "$T/say" >&2; exit "$(cat "$T/rc")"
SH
# (the cat there cannot read the file $TMP/nocat to its end)
printf '#!/bin/sh\nif [ "$1" = "$(head -n 1 "%s" 2>/dev/null)" ]; then head -c 1000 "$1"; echo "cat: $1: Input/output error" >&2; exit 1; fi\nexec "%s" "$@"\n' "$TMP/nocat" "$(type -P cat)" > "$B/cat"
chmod +x "$B"/*
TRemote.new r
r.Init me@host; r.Limit = 60
on() { fs "$@"; r.Close; r.Connect; }
# got WHAT WANT [NAMES...] - WANT: `RC N||REASONS|the files here|those that are not as there`, 1 behind it: the connection is good
ALL='./a ./sub/1 ./sub/big ./sub/c: d ./sub/deep/2 '
got() {
    get "$D" "${@:3}"; sound "$D"
    local a="$R|$WHYS|$(cd "$TO" && find . -type f | LC_ALL=C sort | tr '\n' ' ')|$BAD"
    call r.IsReady; is "$1" "$a|$(( ${R%% *} == 0 ))" "$2|1"
}
say() { printf '%s\n' "$@" > "$TMP/say"; }
end='tar: Exiting with failure status due to previous errors'

kt_test_section "018: a tar there that cannot read a file"
on FS_PATH="$B"
echo 2 > "$TMP/rc"; echo ./sub/big > "$TMP/pad"
e='Read error at byte 0, while reading 10240 bytes: Input/output error'
say "tar: ./sub/big: $e" "$end"
got "it has zeros, and is named: it does not come" "0 1||sub: ?1 that have not come whole: big ($e)|./a ./sub/1 ./sub/c: d ./sub/deep/2 |" sub a
say "tar: Lesefehler" "$end"; got "not named: each is fetched again" "0 0|||$ALL|" sub a
echo ./sub/big > "$TMP/nocat"
got "... which fails for it" "0 1||sub: ?1 that have not come whole: big (Input/output error)|./a ./sub/1 ./sub/c: d ./sub/deep/2 |" sub a
rm "$TMP/nocat"
: > "$TMP/say"; got "no word of it" "0 0|||$ALL|" sub a
: > "$TMP/die"; got "it was killed" "0 0|||$ALL|" sub a; rm "$TMP/die"
{ for (( i = 0; i < 1000; i++ )); do printf "tar: ./sub/deep: %042d\n" "$i"; done; echo "tar: ./sub/big: $e"; echo "$end"; } > "$TMP/say"; got "more words than are taken" "0 0|||$ALL|" sub a
echo './sub/c: d' > "$TMP/pad"; say "tar: ./sub/c\\: d: $e" "$end"
got "a name with a colon" "0 1||sub: ?1 that have not come whole: c: d ($e)|./a ./sub/1 ./sub/big ./sub/deep/2 |" sub a
rm "$TMP/pad"
say "tar: ./sub/deep: file changed as we read it"; echo 1 > "$TMP/rc"; got "words about a folder: its files are looked at" "0 0|||$ALL|" sub a
echo 2 > "$TMP/rc"
u=$'\321\204'; mkdir "$D/u"; printf 1 > "$D/u/$u"; printf 2 > "$D/u/b"; say 'tar: ./u/\321\204: '"$e" "$end"
got "a name that is no ASCII" "0 1||u: ?1 that have not come whole: $u ($e)|./u/b |" u
rm -r "$D/u"
mkdir "$D/many"; for (( i = 0; i < 201; i++ )); do echo 1 > "$D/many/$i"; done; say "tar: Lesefehler"
# (which of them are named is as its find has them)
get "$D" many; is "too many to be fetched again: none is told as whole" "$R|${WHYS/whole: *, .../whole: ...}|$(find "$TO" -type f)" "0 1||many: ?201 that may not have come whole: ... (tar: Lesefehler)|"
rm -r "$D/many"
echo 0 > "$TMP/rc"; : > "$TMP/say"
echo ./a > "$TMP/nocat"; got "one file by cat" "0 1||a: it has not come whole (Input/output error)||" a; rm "$TMP/nocat"

kt_test_section "018: a tar here that cannot write"
mkdir "$TMP/here"
tremote._tar; was=$(declare -f tremote._tar); KIND=$__trm_k
printf '#!/bin/sh\n"%s" "$@"\ncat "%s" >&2; exit 2\n' "$__trm_t" "$TMP/hsay" > "$TMP/here/tar"; chmod +x "$TMP/here/tar"
if [[ -z $KIND ]]; then skip "a tar here" "none"
else
    tremote._tar() { __trm_k=$KIND __trm_t=$TMP/here/tar; }
    printf '%s\n' "tar: ./sub/big: Cannot close: Input/output error" "$end" > "$TMP/hsay"
    got "a file that is named" "0 1||sub: ?1 that have not come whole: big (Cannot close: Input/output error)|./a ./sub/1 ./sub/c: d ./sub/deep/2 |" sub a
    printf '%s\n' "tar: ./sub/big: Cannot change mode to rw-r--r--: Operation not permitted" "$end" > "$TMP/hsay"
    got "a disk without permissions" "0 0|||$ALL|" sub a
    printf '%s\n' "tar: ./sub/b" > "$TMP/hsay"
    get "$D" sub a; is "its words are cut off" "$R|${WHYS/whole: *, .../whole: ...}|$(find "$TO" -type f)" "0 2||sub: ?4 that may not have come whole: ..."$'\n'"a: it may not have come whole|"
    eval "$was"
fi

kt_test_section "018: a folder there that cannot be listed"
mkdir -p "$TMP/b2" "$D/ok/mail" "$D/two"; echo x > "$D/ok/mail/letter"; echo y > "$D/two/f"
printf '#!/bin/sh\nfor x do shift; if [ "$x" = -exec ]; then set -- "$@" ! -path "*/mail/*"; fi; set -- "$@" "$x"; done\n"%s" "$@"; cat "%s" >&2; exit 1\n' "$(type -P find)" "$TMP/fsay" > "$TMP/b2/find"; chmod +x "$TMP/b2/find"
on FS_PATH="$TMP/b2"
echo "find: './ok/mail': Input/output error" > "$TMP/fsay"
m='ok: ?1 that could not be listed: mail (Input/output error)'
got "it is told, and the other one is whole" "0 1||$m|./two/f |" ok two
got "... and beside a name that is not there" "0 2||$m"$'\n'"nosuch: it is not there|./two/f |" ok two nosuch
m='it may not have been listed whole'
echo "find: Fehler" > "$TMP/fsay"; got "words that name nothing" "0 3||ok: ?$m"$'\n'"two: ?$m"$'\n'"nosuch: it is not there|./two/f |" ok two nosuch
: > "$TMP/fsay"; got "no words" "0 2||ok: ?$m"$'\n'"two: ?$m|./two/f |" ok two
echo "find: './nosuch': No such file or directory" > "$TMP/fsay"
got "only what is known already" "0 1||nosuch: it is not there|./two/f |" two nosuch

kt_test_section "018: an answer without an end"
# sent: R = how many MB the other end has sent
: > "$TMP/log"
sent() { R=$(awk '{ n += $4 } END { printf "%d", n / 1000000 }' "$TMP/log"); if (( R < 12 )); then R=few; fi; : > "$TMP/log"; }
mkdir "$TMP/b3"; c=$(type -P cat)
printf '#!/bin/sh\nif [ "$1" = ./a ]; then exec head -c 40000000 /dev/zero; fi\nexec "%s" "$@"\n' "$c" > "$TMP/b3/cat"; chmod +x "$TMP/b3/cat"
on FS_PATH="$TMP/b3" FS_LOG="$TMP/log"
got "a file by cat" "0 1||a: it was changed while it was read||" a; sent; is "... is not taken to its end" "$R" few
rm "$TMP/b3/cat"; cp "$B/tar" "$TMP/b3/tar"; head -c 40000000 /dev/zero > "$TMP/more"
on FS_PATH="$TMP/b3" FS_LOG="$TMP/log"
__TRM_PART=(400 268435456 33554432 20000)
got "a tar: each file is fetched again" "0 0|||$ALL|" sub a; sent; is "... is not taken to its end" "$R" few
__TRM_PART=(400 268435456 33554432 67108864)
rm "$TMP/b3/tar" "$TMP/more"
printf '#!/bin/sh\nT="%s"\nif [ -e "$T/late" ]; then rm "$T/late"; exec "%s" "$@"; fi\necho "B 3000000"; exec tr "\\000" "\\n" < "$T/null"\n' "$TMP" "$(type -P find)" > "$TMP/b3/find"; chmod +x "$TMP/b3/find"
head -c 40000000 /dev/zero > "$TMP/null"
m=$__TRM_MAX __TRM_MAX=100
got "the list" "1 more than 100 entries: $D on host||||" a; sent; is "... is not taken to its end" "$R" few
: > "$TMP/late"
got "the list of a portion" "0 1||a: it was changed while it was read||" a; sent; is "... is not taken to its end" "$R" few
__TRM_MAX=$m; rm "$TMP/null"

kt_test_section "018: notes that cannot be written here"
on
mkdir "$TMP/b4"
# (an awk that does as on a full disk: after its run for $TMP/at the file $TMP/cut, `v` its output, has lost its last bytes, and it says so or not)
printf '#!/bin/sh\nN="%s"; R="%s"\n' "$TMP" "$(type -P awk)" > "$TMP/b4/awk"
cat >> "$TMP/b4/awk" <<'SH'
at=$(cat "$N/at") f=$(cat "$N/cut") n=$(cat "$N/less")
if [ "$2" != "J=$at" ]; then exec "$R" "$@"; fi
if [ "$f" = v ]; then "$R" "$@" > "$N/o"; f=$N/o; else "$R" "$@"; f=$T/$f; fi
s=$(($(wc -c <"$f") - n)); if [ $s -gt 0 ]; then head -c $s "$f" > "$N/x"; else : > "$N/x"; fi
cat "$N/x" > "$f"; if [ "$f" = "$N/o" ]; then cat "$f"; fi
exit "$(cat "$N/arc")"
SH
chmod +x "$TMP/b4/awk"
old=$PATH w='1 what came could not be looked at: is there no room left on the disk here?|'
# cut J FILE BYTES STATUS
cut() {
    echo "$1" > "$TMP/at"; echo "$2" > "$TMP/cut"; echo "$3" > "$TMP/less"; echo "$4" > "$TMP/arc"
    PATH=$TMP/b4:$PATH; got "$2, $3 bytes less, status $4" "$w|||" sub a nosuch; PATH=$old
}
cut 2 v 1000 2; cut 2 v 0 2; cut 2 v 1000 0; cut 2 v 3 0
cut 2 rm 2 0; cut 3 v 2 0
# (m.1 is what GNU's tar takes; no other reads it)
for x in g no q.1 m.1; do if [[ $x == m.1 && $KIND != gnu ]]; then continue; fi; cut 1 "$x" 3 0; done
echo 9 > "$TMP/at"; PATH=$TMP/b4:$PATH; got "... and with room" "0 1||nosuch: it is not there|$ALL|" sub a nosuch; PATH=$old

kt_test_section "018: two folders in a folder that are one here"
T=$TMP/v; mkdir "$T"; printf 'd\n' > "$T/n"
mk() { local i n=$(( $# / 2 )); echo "B $n"; for (( i = 1; i <= $#; i += 2 )); do echo "${!i}"; done; for (( i = 2; i <= $#; i += 2 )); do echo "=./${!i}"; done; echo "E 0"; }
d='41ed 755 0 1700000000' f='81a4 644 1 1700000000'
mk "$d 1" d "$d 2" d/A "$f 3" d/A/x "$d 4" d/a "$f 5" d/a/y "$f 6" d/b > "$T/l1"
mk "$d 11" d "$d 12" d/A "$f 13" d/A/x "$f 15" d/A/y "$f 16" d/b > "$T/l3"
mk "$d 12" d/a "$f 15" d/a/y > "$T/al"; echo '1 d' > "$T/done"
R=$(T=$T awk -v J=2 -v WIN=1 -v MAX=100 -v TAR=1 -v PN=400 -v PB=1e9 -v PO=1e9 "$__TRM_AWK" F=0 "$T/n" F=1 "$T/l1" F=2 "$T/l1" F=3 "$T/l3" F=4 "$T/al" F=6 "$T/done")
is "neither comes" "$R|$(LC_ALL=C sort -u "$T/rm" | tr '\n' ' ')" $'?d\n2 whose names are one here: a, A\n/|/ d/A '

kt_test_section "018: nobody else's processes are ended"
# (the shell there ends its process group; with the number 1 that would be everything that this user may end)
x=${__TRM_SH_GET//\$PPID/1} k='kill() { echo "$*" >> "$L"; }; kfm_piece() { :; }; kfm_q=1; kfm_turns <<E'$'\nE\n'
x=${x%case \$1 in here*}
printf 'quit\n' | L=$TMP/kills sh -c "${x}exec 3<&0; $k" >/dev/null 2>&1
is "the process group of 1: not at all" "$(grep -c -e '-TERM -1$' "$TMP/kills") $(grep -c . "$TMP/kills")" "0 1"
r.delete
over; is "nothing is left at the other end" "$R" ''
t_done
