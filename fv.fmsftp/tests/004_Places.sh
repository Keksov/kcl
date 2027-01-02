#!/usr/bin/env bash
# 004_Places.sh - Read, Enter, Up, Title and Has over the stand-in for ssh: what kfm gets of a folder, names of every kind, links,
# the way down and up again, folders that are gone or closed.
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fms_testlib.sh"
fms_init "$(basename "$0" .sh)" "$@"
server
stubs
mkdir -p "$TMP/d"; D=$(cd "$TMP/d" && pwd -P)
mkdir -p "$D/sub/deep" "$D/50% off" "$D/.dot" "$D/"$'Z\303\274rich' "$D/-rf" "$D/"$'c\rr/in'
printf 12345 > "$D/a b"; touch -t 202001020304.05 "$D/a b"; : > "$D/\$(x)\`x\`'&;"
chmod 640 "$D/a b"
lns sub "$D/lsub"; lns 'a b' "$D/lfile"; lns no/where "$D/lnone"
NAMES=("a b" "\$(x)\`x\`'&;" '50% off' .dot $'Z\303\274rich' -rf sub lsub lfile lnone)
CR=$'c\rr'; NAMES+=("$CR")
# (Windows has no such names, macOS not the second one)
NL=''
if (( ! WIN )); then NL=1; mkdir "$D/"$'by\374te' 2>/dev/null && mkdir "$D/"$'n\nl' || NL=''; fi
if [[ -n $NL ]]; then NAMES+=($'n\nl' $'by\374te'); fi
fs
opn "me@h:$D"; rd "$P"

kt_test_section "004: a folder"
is "kfm takes the names, each once, in the order of their bytes" "$(printf '%s\0' "${N_name[@]}" | LC_ALL=C tr '\n\0' '\001\n')" "$(printf '%s\0' "${NAMES[@]}" | LC_ALL=C tr '\n\0' '\001\n' | LC_ALL=C sort)"
at() { local i; for i in "${!N_name[@]}"; do if [ "${N_name[i]}" = "$1" ]; then R="${N_kind[i]}|${N_size[i]}|${N_mtime[i]}|${N_mode[i]}|${N_ld[i]}"; return; fi; done; R=none; }
at 'a b'; r=$R; x=$(stat -c '%s|%Y|%a' "$D/a b" 2>/dev/null || stat -f '%z|%m|%Lp' "$D/a b"); is "a file" "$r" "f|$x|"
at sub; is "a folder" "${R%%|*} ${R##*|}" 'd '
at lsub; is "a link to a folder" "${R%%|*} ${R##*|}" 'l 1'
at lfile; is "a link to a file" "${R%%|*} ${R##*|}" 'l '
at lnone; is "a link to nothing" "${R%%|*} ${R##*|}" 'l 2'
: > "$D/later"; rd "$P"; at later; is "read again: what is new is there, nothing is kept" "${R%%|*}" f; rm "$D/later"; rd "$P"

kt_test_section "004: the way down and up"
c Title "$P"; is "the title" "$R" '0 sftp:me@h:@/d'
c Enter "$P" sub; is "into a folder" "$R" '0 me@h:@/d/sub'; q=$V
c Up "$q"; is "... and up, to the entry" "$R" '0 me@h:@/d~sub'
c Enter "$P" '50% off'; is "a name with a %" "$R" '0 me@h:@/d/50%25 off'; q=$V
c Title "$q"; is "... its title" "$R" '0 sftp:me@h:@/d/50% off'
c Up "$q"; is "... up" "$R" '0 me@h:@/d~50% off'; rd "$q"; is "... read" "$R" '0 '; rd "$P"
c Enter "$P" $'c\rr'; is "a name with a CR" "$R" '0 me@h:@/d/c%0Dr'; rd "$V"; is "... read: bash of Git keeps the CR" "$R" '0 in'; rd "$P"
if [[ -n $NL ]]; then
    c Enter "$P" $'n\nl'; is "a name of two lines" "$R" '0 me@h:@/d/n%0Al'; q=$V
    c Title "$q"; is "... its title is one line" "$R" '0 sftp:me@h:@/d/n%0Al'
    c Up "$q"; is "... up" "$R" '0 me@h:@/d~n<L>l'; rd "$q"; is "... read" "$R" '0 '; rd "$P"
    c Enter "$P" $'by\374te'; is "a name that is no UTF-8" "$R" '0 me@h:@/d/by%FCte'; rd "$V"; is "... read" "$R" '0 '; rd "$P"
fi
c Enter "$P" $'Z\303\274rich'; is "a name of UTF-8 stays as it is" "$R" $'0 me@h:@/d/Z\303\274rich'
c Enter "$P" 'a b'; is "a file: nothing to enter, no reason" "$R" 1
c Enter "$P" lfile; is "a link to a file: as a file" "$R" 1
c Enter "$P" lsub; is "a link to a folder: by its own name" "$R" '0 me@h:@/d/lsub'; q=$V
rd "$q"; is "... it is read" "$R" '0 deep'; c Up "$q"; is "... up: where the user came from" "$R" '0 me@h:@/d~lsub'
c Enter "$P" sub; is "a folder that is not the last one read: to be read again" "$R" '1 this folder has to be read again: Ctrl+R'; rd "$P"
c Enter "$P" lnone; is "a link to nothing: where it leads" "$R" '1 it is a link to no/where, which leads to nothing'
c Enter "$P" lnone view; is "... F3" "$R" '1 it is a link to no/where, which leads to nothing'
c Enter "$P" lfile view; is "F3 on a link to a file" "$R" '1 it is a link to a b'
c Enter "$P" lsub view; is "F3 on a link to a folder" "$R" '1 it is a link to sub'
c Enter "$P" nobody; is "no such entry" "$R" 1
c Up me@h:/srv; is "Up: no process, the text only" "$R" '0 me@h:/~srv'; c Up me@h:/; is "at the top: out" "$R" 1
c Title me@h:/; is "the title of the top" "$R" '0 sftp:me@h:/'
O1=$O; opn h:/; rd "$P"; for (( i = 0; i < ${#N_name[@]}; i++ )); do if [[ ${N_kind[i]} == d ]]; then break; fi; done; c Enter "$P" "${N_name[i]}"; is "from the top: one / only" "$V" "h:/${N_name[i]}"; cls
O=$O1 P=me@h:$D

kt_test_section "004: whose a place is"
out=''
for x in "me@h:$D" me@h:/ "me@h:$D/50%25 off" me@h:/none; do c Has "$x"; if [[ $R != 0 ]]; then out+="$x "; fi; done; is "places of this server" "$out" ''
out=''
for x in "h:$D" "you@h:$D" "me@H:$D" "me@h:22:$D" me@h me@h: "me@h:$D/" "me@h:/$D" "me@h:$D/%41" "me@h:$D/50% off" "me@h:$D/.." me@h:x ''; do c Has "$x"; if [[ ${R%% *} != 1 ]]; then out+="$x "; fi; done
is "another user, host or port, and another form of the same" "$out" ''
for m in Read Enter Up Title; do c "$m" me@other:/x N; out+="$R "; done; is "the others: such a place is none of theirs" "${out//1 this is no place at the server /}" ''

kt_test_section "004: what cannot be read"
mkdir "$D/gone" "$D/shut"; rd "$P"; c Enter "$P" gone; q=$V
rmdir "$D/gone"; rd "$q"; is "a folder that has gone: no word away" "${R%% *} ${R##*\~}" "1 $R"
c Enter "$P" sub; is "... the listing before it is there still" "$R" '0 me@h:@/d/sub'
chmod 000 "$D/shut"; c Enter "$P" shut; q=$V
if (( WIN )) || [[ $(id -u) == 0 ]]; then skip "a folder that may not be read" "nobody is kept out of it here"
else rd "$q"; is "a folder that may not be read" "${R%% *} ${R##*\~}" "1 $R"; fi
chmod 755 "$D/shut"
rd "me@h:$D/a b"; is "a file is no folder" "${R%% *}" 1
cls; ended; x=$R; kept; is "nothing is left" "$x$R" ''
t_done
kt_test_log "004_Places.sh completed"
