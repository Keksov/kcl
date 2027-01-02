#!/usr/bin/env bash
# trm_getssh.sh - Get over a real sshd; not a test file: 016 and 017 source it behind `real`.
source "$TRM_TESTS/trm_get.sh"
knows "[127.0.0.1]:$PORT" hk
# (the sshd may be of another runtime, with other names for the same folder)
D=$S/d RD=$SD/d
mkdir -p "$D/odd/e mpty" "$D/many"
n=0
for f in 'two words' 'q"u' "it's" $'li\nne' 'Привет' $'\xff\xfe' 'st*[1]?' '-dash' $'t\tb' $'e\e[1m' ' lead' 'trail ' 'b\303s' $'c\r' '#h' '=e' '~' '$(x)' ';'; do
    if (( WIN )) && [[ $f == *\\* ]]; then continue; fi
    if printf '%s' "$f" > "$D/odd/$f" 2>/dev/null && [[ -f $D/odd/$f ]]; then n=$(( n + 1 )); cp "$D/odd/$f" "$D/$f"; fi
done
: > "$D/empty"; head -c 9000001 /dev/urandom > "$D/big"
for (( i = 0; i < ${MANY:-3000}; i++ )); do echo "$i" > "$D/many/f$i"; done
touch -t 202002030405.06 "$D/odd/-dash" "$D/two words"
l=0; if links "links come as links"; then l=1; lns odd "$D/many/l1"; lns $'no\nwhere' "$D/many/l2"; lns ../../.. "$D/l3"; fi
TRemote.new r
r.Init "$(id -un)@127.0.0.1"; r.Limit = 60
call r.Connect; is "the login" "${R%%|*}" "0 "
# (its TMPDIR is that of the login)
far() { "$KCL_SSH" -o BatchMode=yes -- host 'ls "${TMPDIR:-/tmp}" | grep "^kfm-"' </dev/null 2>/dev/null; }
FAR=$(far)
r.List "$RD" A >/dev/null
ms; t=$REPLY; get "$RD"; ms; kt_test_log "all of it: $(( REPLY - t )) ms"
is "all of it: $n odd names, 9 MB, ${MANY:-3000} files, an empty file, an empty folder" "$R $(( ${#L[@]} == ${#A_name[@]} )) $WHYS" "0 0| 1 "
tree "$D"; a=$T; tree "$TO"; is "... the same: names, contents, sizes, times" "$([[ $T == "$a" ]] && echo same || diff <(echo "$T") <(echo "$a") | head -5)" same
if (( l )); then is "... the links" "$(readlink "$TO/many/l1") $(readlink "$TO/many/l2") $(readlink "$TO/l3")" $'odd no\nwhere ../../..'; fi
get "$RD" big; cmp -s "$D/big" "$TO/big"; is "9 MB by cat" "$? $R" "0 0 0|"
for f in 'two words' $'li\nne' 'Привет' 'st*[1]?' '-dash' "it's"; do
    get "$RD" "$f"; is "one of them by cat: ${f//$'\n'/?}" "$R $(cmp "$TO/$f" "$D/$f" && echo same)" "0 0| same"
done
# an Esc in the middle: nothing runs there, and its private folder has gone
NM=(); TO=$TMP/esc/to; mkdir -p "$TO"; : > "$TMP/o"
p=${r_data[_there]}
esc() { while tjob.isRunning; do tjob.poll; tjob.state JS; if [[ ${JS[cur]} == *' of '* ]]; then tjob.cancel; fi; sleep 0.02; done; }
declare -A JS=()
tjob.new; tjob.onWait esc; tjob.stage -p "$TMP/esc"; r.GetJob "$RD" NM "$TO" W; tjob.add -o "$TMP/o" "${W[@]}"; c=0; tjob.run || c=$?; tjob.end
call r.IsReady; for (( i = 0; i < 50; i++ )); do if ! there "$p"; then break; fi; sleep 0.1; done
is "an Esc: not ready; its shell there has gone; nothing in the folder" "$c ${R%% *} $(( i < 50 )) $(ls -A "$TMP/esc")$(ls -A "$TO")" "1 1 1 to"
call r.Connect; get "$RD" empty; is "... and a Get again" "$R" "0 0|"
r.delete
# (its trap runs when the connection has gone; other files of tests, beside this one, have such folders there too, and theirs go as well: what is new
# is looked at until it has gone, for a minute and a half)
new=$(far | grep -vxF -e "$FAR")
for (( i = 0; i < 90; i++ )); do if [[ -z $new ]]; then break; fi; sleep 1; x=$(far); new=$(grep -xF -e "$x" <<< "$new"); done
is "nothing is left at the other end" "$new" ''
real_done
