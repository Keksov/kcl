#!/usr/bin/env bash
# Get - entries of a folder there into an empty one here: names, kinds, sizes, times, rights; some, all, none of them there; in halves;
# a file by `cat`, portions; what may not be read; calls that are none.
source "$(dirname "${BASH_SOURCE[0]}")/trm_testlib.sh"
t_init Get "$0" "$@"
source "$TRM_TESTS/trm_get.sh"
D=$TMP/d
mkdir -p "$D/sub/e mpty" "$D/sub/deep/er" "$D/q'u\"o"
printf abc > "$D/a b"; : > "$D/empty"; printf 1 > "$D/-dash"; printf 2 > "$D/@at"; printf 3 > "$D/st*[1]?"; printf 4 > "$D/Привет"; printf 5 > "$D/.dot"
head -c 3000001 /dev/urandom > "$D/sub/big"; printf 6 > "$D/sub/li"$'\n'"ne"; printf 7 > "$D/sub/deep/er/c"$'\r'; printf 8 > "$D/sub/t"$'\t'"b"; printf 9 > "$D/q'u\"o/x"
printf 10 > "$D/li"$'\n'"ne"; printf 11 > "$D/ lead"; printf 12 > "$D/sub/--help"
touch -t 202002030405.06 "$D/a b" "$D/sub/deep/er/c"$'\r'
TRemote.new r
r.Init me@host; r.Limit = 60
fs; r.Connect

kt_test_section "013: all of a folder"
get "$D"; is "every entry, and no reason" "$R ${#L[@]} $WHYS" "0 0| 11 "
tree "$D"; a=$T; tree "$TO"; is "... the same: names, contents, sizes, times" "$T" "$a"
call r.IsReady; is "... the connection stays" "$R" "0 old|old"
mkdir "$TMP/none"
get "$TMP/none"; is "an empty folder" "$R ${#L[@]} $(ls -A "$TO")" "0 0| 0 "
n=$(ls -A "$TMPDIR" | grep -v '^\.tremote-' | grep -v '^sh-np')
is "nothing is left beside them" "$n $(ls -A "$TMP/to" | grep -c '^\.')" " 0"

kt_test_section "013: some of them"
get "$D" sub nix "a b" sub; is "one that is not there, one twice" "$R $WHYS" "0 1| nix: it is not there"
is "... the others" "$(ls "$TO") $(<"$TO/a b")" $'a b\nsub abc'
get "$D" nix "a b"; is "the time of a file by cat" "$(st %m %Y "$TO/a b")" "$(st %m %Y "$D/a b")"
get "$D" nix; is "none of them" "$R $WHYS $(ls -A "$TO")" "0 1| nix: it is not there "
get "$D" "sub"; cd "$TO" && is "a folder" "$(cmp sub/big "$D/sub/big" && echo same) $R" "same 0 0|"
cd /
N=(); for (( i = 0; i < 1500; i++ )); do N+=("none of them has this name $i"); done
get "$D" "${N[@]}" empty; is "1500 that are not there" "$R ${#Y[@]} ${Y[1499]} $(ls "$TO")" "0 1500| 1500 it is not there empty"
get "$D" empty "e mpty"; is "an empty file" "$R $(ls -A "$TO") $(wc -c < "$TO/empty" | tr -d ' ')" "0 1| empty 0"
# (in a variable: the bash of Git and MSYS2 drops a CR that is written out within ( ) or $( ))
CR=$'\r'; printf 13 > "$D/c$CR"; mkdir "$D/d$CR"; printf 14 > "$D/d$CR/x"
for f in -dash @at 'st*[1]?' Привет "li"$'\n'"ne" " lead" "c$CR"; do get "$D" "$f"; cmp -s "$D/$f" "$TO/$f"; is "one file by cat: ${f//[$'\r\n']/?}" "$? $R" "0 0 0|"; done
get "$D" "c$CR" "d$CR"; is "names with a CR" "$R$WHYS $(cat "$TO/c$CR" "$TO/d$CR/x")" "0 0| 1314"
NM=("c$CR" "d$CR"); call r.Count "$D" NM; x=${R%%|*}; get "$D/d$CR"; is "... counted, and as the folder" "$x $R $(ls "$TO")" "0 2 1 0 4 0 0 0| x"; rm -r "$D/c$CR" "$D/d$CR"
printf 'x\n' > "$D/run"; chmod 750 "$D/run"; chmod 600 "$D/a b"
get "$D" run; is "its rights, by cat" "$(st %Lp %a "$TO/run")" "$(umask 022; st %Lp %a "$D/run" | sed 's/^75.$/750/')"
get "$D" run "a b"; is "... by tar" "$(st %Lp %a "$TO/run") $(st %Lp %a "$TO/a b")" "$(st %Lp %a "$D/run") $(st %Lp %a "$D/a b")"

kt_test_section "013: links"
lns "a b" "$D/l1"; lns sub "$D/l2"; lns "$TMP/nowhere" "$D/l3"; lns ../../.. "$D/sub/l4"
if links "links come as links"; then
    get "$D" l1 l2 l3 sub; is "links come as links" "$R $WHYS $(readlink "$TO/l1") $(readlink "$TO/l2") $(readlink "$TO/l3") $(readlink "$TO/sub/l4")" "0 0|  a b sub $TMP/nowhere ../../.."
else
    # (the runtimes of Cygwin and MSYS2 make none to what is not there, or not there yet; others they make)
    get "$D" l1 "a b" sub
    is "a link that this system does not make is told" "$([[ -L $TO/l1 ]] && echo made) ${Y[0]:+told}" "$([[ -L $TO/l1 ]] && echo 'made ' || echo ' told')"
    if [[ -L $TO/sub/l4 ]]; then is "... a folder with one" "${Y[2]-}" ''; else has "... a folder with one" "${Y[2]-}" "?1 missing: l4 ("; fi
    is "... the rest comes" "$(cmp "$D/a b" "$TO/a b" && cmp "$D/sub/big" "$TO/sub/big" && echo same)" same
fi
rm "$D"/l? "$D/sub/l4"

kt_test_section "013: portions"
__TRM_PART=(3 100000 2000000)
fs FS_LOG="$TMP/log"; : > "$TMP/log"; r.Close; r.Connect
get "$D"; is "small ones: every entry" "$R $WHYS" "0 0| "
tree "$D"; a=$T; tree "$TO"; is "... the same" "$T" "$a"
n=$(cut -d' ' -f2 "$TMP/log" | cut -d. -f2 | sort -un | grep -c .); is "... in several" "$(( n > 6 ))" 1
__TRM_PART=(400 268435456 33554432)
fs; r.Close; r.Connect

kt_test_section "013: without a right"
if [[ $(id -u) == 0 ]] || (( WIN )); then skip "no right to read" "nobody is refused here"
else
    mkdir -p "$D/p/shut" "$D/p/open"; echo 1 > "$D/p/open/f"; echo 2 > "$D/p/secret"; echo 3 > "$D/p/shut/f"; echo 4 > "$D/own"; chmod 0 "$D/p/shut" "$D/p/secret" "$D/own"
    get "$D" p own run
    # (in the order of the folder there)
    WHYS=${WHYS/shut, secret/secret, shut}
    is "what may not be read is told" "$R $WHYS" "0 2| p: ?2 that may not be read: secret, shut"$'\n'"own: no right to read it"
    # (the folder that may not be read comes too, empty, or not, as the tar there has it)
    is "... the rest is there" "$(<"$TO/p/open/f") $(ls -A "$TO/p" | grep -v shut) $(ls "$TO")" $'1 open p\nrun'
    if [[ -d $TO/p/shut ]]; then chmod 755 "$TO/p/shut"; fi
    mkdir "$D/p/ro"; echo 5 > "$D/p/ro/f"; chmod 555 "$D/p/ro" "$D/p"; get "$D" p
    is "a folder that nobody may write to" "${R%%|*} $(st %Lp %a "$TO/p") $(<"$TO/p/ro/f")" "0 1 555 5"
    chmod -R u+rwx "$D/p" "$D/own" "$TO/p"; rm -r "$D/p" "$D/own"
    mkdir "$D/shut"; chmod 0 "$D/shut"; get "$D/shut"; is "the folder itself" "$R" "1 no right to read $D/shut on host|denied"
    get "$D/shut" x; is "... with a name" "$R" "1 no right to read $D/shut on host|denied"
    chmod 700 "$D/shut"; rmdir "$D/shut"
fi
get "$D/nix"; is "a folder that is not there" "$R ${#Y[@]}" "1 no such folder: $D/nix on host|gone 0"
get "$D/a b"; is "... that is none" "$R" "1 no folder: $D/a b on host|gone"
call r.IsReady; is "... the connection stays" "$R" "0 old|old"
mkfifo "$D/sub/pipe" "$D/pipe" 2>/dev/null
if [[ -p $D/pipe ]]; then
    get "$D" pipe sub; is "a FIFO: none is read" "$R $WHYS $(ls "$TO")" "0 2| pipe: neither a file, a folder nor a link"$'\n'"sub: ?1 that are neither files, folders nor links: pipe sub"
else skip "a FIFO: none is read" "none can be made"; fi
rm -f "$D/sub/pipe" "$D/pipe"

kt_test_section "013: the tools of other systems"
mkdir "$TMP/o1" "$TMP/o1/e" "$TMP/b"; printf 1 > "$TMP/o1/-a b"; printf 23 > "$TMP/o1/e/li"$'\n'"ne"; printf 4 > "$TMP/o1/e/Привет"; cp "$D/sub/big" "$TMP/o1/e/"; mkfifo "$TMP/o1/e/p 017" 2>/dev/null
lns e "$TMP/o1/e/l"
# other WHAT - a Get with what is in $TMP/b in front there, or here
get "$TMP/o1"; base="$R $WHYS"; tree "$TO"; base+=$T
other() {
    if [[ ${2-} != here ]]; then fs FS_PATH="$TMP/b"; r.Close; r.Connect; get "$TMP/o1"
    else local p=$PATH; if ! r.IsReady; then r.Connect; fi; PATH=$TMP/b:$PATH; get "$TMP/o1"; PATH=$p; fi
    R+=" $WHYS"; tree "$TO"; is "$1: the same" "$R$T" "$base"; rm -f "$TMP/b"/*
}
prog() { printf '#!/bin/sh\n%s\n' "$2" > "$TMP/b/$1"; chmod +x "$TMP/b/$1"; }
for s in dash bash 'bash --posix' 'busybox sh' ksh mksh yash; do
    if ! type -P "${s%% *}" >/dev/null || ! [[ $($s -c 'echo ok' 2>/dev/null) == ok ]]; then skip "sh there: $s" "not here"; continue; fi
    prog sh "exec '$(type -P "${s%% *}")'${s#"${s%% *}"} \"\$@\""
    sed -i.x "1s%.*%#!$(type -P dash || type -P bash)%" "$TMP/b/sh"; rm -f "$TMP/b/sh.x"
    fs FS_SH="$s"; other "sh there: $s"
done
fs; r.Close; r.Connect
for s in 'gawk --posix' 'gawk --traditional' mawk 'busybox awk' original-awk nawk bwk; do
    # shellcheck disable=SC2086 # words
    if ! type -P "${s%% *}" >/dev/null || ! ${s%% *} ${s#"${s%% *}"} 'BEGIN { exit 0 }' </dev/null >/dev/null 2>&1; then skip "awk here: $s" "not here"; continue; fi
    prog awk "exec '$(type -P "${s%% *}")'${s#"${s%% *}"} \"\$@\""; other "awk here: $s" here
done
if (( ! BSD )); then
    # shellcheck disable=SC2016 # for the stub
    prog stat 'S="'"$(type -P stat)"'"
case "$1 $2" in "-f %z") exit 0 ;; "-f %Xp %Mp%03Lp %z %m %i") shift 2
"$S" -c "%f %a %s %Y %i" "$@" | { while read -r f a s t i; do printf "%X %04d %s %s %s\n" "0x$f" "$a" "$s" "$t" "$i"; done; }; exit ;; esac
exit 1'
    other "the stat of the BSDs there"
fi
for s in 'busybox tar' bsdtar; do
    if ! type -P "${s%% *}" >/dev/null || ! [[ $($s --help 2>&1) == *-f* ]]; then skip "tar there: $s" "not here"; continue; fi
    prog tar "exec '$(type -P "${s%% *}")'${s#"${s%% *}"} \"\$@\""; other "tar there: $s"
done
fs; r.Close; r.Connect
# (what was written into the pipe is not touched by the next piece: seen with the uutils of Ubuntu)
if ktool.gnu tar; then
    mkdir "$TMP/o2"; for (( i = 0; i < 700; i++ )); do printf '%s' "$i" > "$TMP/o2/$i"; done; cp "$D/sub/big" "$TMP/o2/big"
    printf '#!%s\ntar="%s"\n' "$BASH" "$RESULT" > "$TMP/b/slow"
    cat >> "$TMP/b/slow" <<'SLOW'
n=0
while dd bs=65536 count=1 2> "$0.e" && ! grep -q '^0+0 ' "$0.e"; do n=$(( n + 1 )); if (( n < 90 )); then sleep 0.05; fi; done | "$tar" "$@"
SLOW
    chmod +x "$TMP/b/slow"
    tremote._tar() { __trm_k=gnu __trm_t=$TMP/b/slow; }
    get "$TMP/o2"; tree "$TMP/o2"; a=$T; tree "$TO"; is "a tar here that is slow: the same" "$R $WHYS$T" "0 0| $a"
    unset -f tremote._tar; eval "$(sed -n '/^tremote._tar() {/,/^}/p' "${UNIT%/*}/tremote.get.sh")"; rm -f "$TMP/b"/*
else skip "a tar here that is slow: the same" "no GNU tar here"; fi

kt_test_section "013: in halves"
NM=("a b" nix); mkdir "$TMP/h" "$TMP/h/to"; : > "$TMP/o"
call r.GetJob "$D" NM "$TMP/h/to" W; is "no job is open" "$R" '1 no job with a staging folder is open|'
tjob.new; tjob.stage -p "$TMP/h"
call r.GetJob "$D" NM "$TMP/h/to" W; is "GetJob" "${R%% *} $(( ${#W[@]} > 10 ))" "0 1"
call r.IsReady; is "... busy now" "$R" "1 old|old"
tjob.end; r.Connect; tjob.new; tjob.stage -p "$TMP/h"; r.GetJob "$D" NM "$TMP/h/to" W
tjob.add -o "$TMP/o" "${W[@]}"; tjob.run; declare -A JS=(); tjob.state JS
has "progress lines for the job's box" "${JS[cur]}" "server -> comparing"
tjob.end; Y=() L=(); call r.GetRead "$TMP/o" Y; is "GetRead" "$R ${Y[*]} $(ls -A "$TMP/h" "$TMP/h/to" | tr '\n' ' ')" "0 1| it is not there $TMP/h: to  $TMP/h/to: a b "
call r.GetRead "$TMP/o" Y; is "... once only" "$R" '1 the connection to host is lost|away'
r.Connect

kt_test_section "013: calls that are none"
NM=(a)
bad() { call "${@:2}"; is "$1" "$R" "2 |old"; }
bad "no PATH from /" r.Get x NM "$TO" Y
bad "no folder here" r.Get "$D" NM "$TMP/nix" Y
bad "one that is not absolute" r.Get "$D" NM to Y
bad "too few words" r.Get "$D" NM "$TO"
bad "WHY and ALL the same" r.Get "$D" NM "$TO" Y Y
NM=(a/b); bad "a name with a slash" r.Get "$D" NM "$TO" Y
NM=(..); bad "two dots" r.Get "$D" NM "$TO" Y
NM=(run); tjob.new; call r.Get "$D" NM "$TO" Y; is "a job is open" "$R" "1 a job of tjob is open: take the Job and Read members|"; tjob.end
r.Close; get "$D" run; is "no connection" "$R" "1 there is no connection to host|away"
r.delete
over; is "nothing is left at the other end" "$R" ''
t_done
