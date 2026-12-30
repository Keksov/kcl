#!/usr/bin/env bash
# Output - how a tool's output is read (split lines, UTF-8 at a read's end, long lines, the
# 30 ms of a UI poll) and the live output file (a scan's records, cp's -v lines).
# FM_TJOB_FILE=FILE: that copy of the unit (tj_testlib.sh).

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/tj_testlib.sh"
tj_init "$0" "$@"
tj_tools
tj_scanfix
__TJ_FG=1   # (the fake finds know no --version)

kt_test_section "013: the reads (bash < 5.3 rules, the C locale)"
t_clean
tj_new
jb p:"'abc" sleep:0.7 p:"def' -> 'x'\n"
t_go
ok "a line split across two reads (0.7 s between): one progress line, whole; nothing taken for a message; more than one poll" \
    '[[ $RC == 0 && ${__TJ_JOB[n]} == 1 && ${__TJ_JOB[cur]} == "${q}abcdef${q} -> ${q}x${q}" && ${#TJOB_LINES[@]} == 0 && ${__TJ_JOB[polls]} -ge 2 ]]' \
    "rc $RC n ${__TJ_JOB[n]} cur [${__TJ_JOB[cur]}] TJOB_LINES [${TJOB_LINES[*]-}] polls ${__TJ_JOB[polls]}"
tj_end
t_clean
tj_new
jb p:"'x\xc3" sleep:0.7 p:"\xa9' -> 'y'\n" sleep:0.5
LC_ALL=${U8:-C} t_go
w=$'\'x\xc3\xa9\' -> \'y\''
ok "a lone UTF-8 lead byte at a read's end (LC_ALL ${U8:-C} around): the line's bytes whole" '[[ $RC == 0 && ${__TJ_JOB[n]} == 1 && ${__TJ_JOB[cur]} == "$w" && ${#TJOB_LINES[@]} == 0 ]]' \
    "rc $RC n ${__TJ_JOB[n]} cur [${__TJ_JOB[cur]}] TJOB_LINES [${TJOB_LINES[*]-}]"
tj_end
t_clean
tj_new
jb p:'x\xc3' sleep:0.7 p:'\xa9 -> y\nnext -> z\n'
LC_ALL=${U8:-C} t_go
ok "… and the line after it its own" '[[ $RC == 0 && ${__TJ_JOB[n]} == 2 && ${__TJ_JOB[cur]} == "next -> z" && ${#TJOB_LINES[@]} == 0 ]]' "rc $RC n ${__TJ_JOB[n]} cur [${__TJ_JOB[cur]}] TJOB_LINES [${TJOB_LINES[*]-}]"
tj_end
t_clean
tj_new
jb p:"'x\xe2\x82" sleep:0.7 p:"\xac' -> 'y'\n" sleep:0.5
LC_ALL=${U8:-C} t_go
w=$'\'x\xe2\x82\xac\' -> \'y\''
ok "a read that times out inside a 3-byte character (e2 82 | ac; a UTF-8 read would lose the 82: bug 2): the bytes whole" \
    '[[ $RC == 0 && ${__TJ_JOB[n]} == 1 && ${__TJ_JOB[cur]} == "$w" ]]' "rc $RC n ${__TJ_JOB[n]} cur [${__TJ_JOB[cur]}]"
tj_end
t_clean
tj_new
jb rep:4095:a p:'\xc3\xa9 -> z\r\ntail\n'
LC_ALL=${U8:-C} t_go
printf -v w '%4095s' ''
w=${w// /a}$'\xc3\xa9 -> z'
ok "a 4096-byte slice ending inside a character: the line whole, CRLF's CR dropped, the next line a message" \
    '[[ $RC == 0 && ${__TJ_JOB[n]} == 1 && ${__TJ_JOB[cur]} == "$w" && "${TJOB_LINES[*]}" == tail ]]' "rc $RC n ${__TJ_JOB[n]} cur [${__TJ_JOB[cur]:4090}] TJOB_LINES [${TJOB_LINES[*]-}]"
tj_end
t_clean
tj_new
jb p:'one -> a\nlast -> w'
t_go
ok "the last line without LF taken" '[[ $RC == 0 && ${__TJ_JOB[n]} == 2 && ${__TJ_JOB[cur]} == "last -> w" ]]' "rc $RC n ${__TJ_JOB[n]} cur [${__TJ_JOB[cur]}]"
tj_end
t_clean
tj_new
jb rep:40000:x p:'\nend\n'
t_go
# a cut comes after the slice that takes the buffer past 16 KiB, so every
# piece but the rest is 16385..20480 bytes; how many pieces the slice sizes
# decide (a loaded machine reads smaller slices: 19049 20480 471)
CN=$(( ${#TJOB_LINES[@]} - 1 )) CS=0 CB='' CL=''
for (( i = 0; i < CN; i++ )); do
    (( CS += ${#TJOB_LINES[i]} )); CL+=" ${#TJOB_LINES[i]}"
    (( ${#TJOB_LINES[i]} <= 20480 && ( i == CN - 1 || ${#TJOB_LINES[i]} > 16384 ) )) || CB=1
done
ok "a line past 16 KiB with no LF: run as it is (cut at a slice past 16 KiB), the rest its own line, then the next" \
    '[[ $RC == 0 && $CN -ge 2 && -z $CB && $CS == 40000 && ${TJOB_LINES[CN]} == end ]]' \
    "rc $RC $CN pieces:$CL [${TJOB_LINES[CN]-}]"
tj_end
# the budget: one UI poll (tjob.poll 0) with more output waiting than 30
# ms can take — it returns with the batch running and output unread. BL the
# lines: what a 3 s budget would read all of (the Windows runtimes read a
# pipe a byte a syscall, ~15 KB/s; elsewhere ~1 MB/s), 15 times what 30 ms
# reads. BU the most one poll may take: BL/4 (BL/2 on the Windows runtimes:
# a quick moment there took 260 of 1000 lines, the slice over its budget)
t_clean
BT='' BM='' BS='' BN='' BL=80000 BU=20000
if (( WIN )); then BL=1000 BU=500; fi
tj_new
jb "pid:$R/t.pid" sleep:0.5 "rep:$BL:x -> y
"
# (the measured poll once the output is in the pipe — ft builds its lines
# first, slowly on some runtimes — and a moment more for the pipe to fill)
# (a poll whose one slice was cut before a whole line, a machine held up, has taken
# none: the next one is measured)
t_inpipe() {
    local e=$(( ${EPOCHREALTIME//[!0123456789]/} + 20000000 ))
    until read -t 0 -u "$1" 2>/dev/null; do
        if (( ${EPOCHREALTIME//[!0123456789]/} >= e )); then return 1; fi
        sleep 0.05
    done
}
TICK='if [[ -z $BT && -s $R/t.pid ]]; then BT=1; t_inpipe "${__TJ_JOB[fd]}"; sleep 0.3; for BI in 1 2 3 4 5 6 7 8 9 10; do tjob.poll 0; BM=${__TJ_JOB[more]} BS=${__TJ_JOB[st]} BN=${__TJ_JOB[n]}; if (( BN )); then break; fi; done; tjob.cancel; fi'
t_go
TICK=''
ok "one UI poll with $BL lines waiting: it stops on its budget (JOB[more] 1; a slice that timed out with bytes does not end it), the batch still running, a part of the lines taken" \
    '[[ $BT == 1 && $BM == 1 && $BS == run && ${BN:-0} -gt 0 && ${BN:-0} -lt $BU ]]' "more [$BM] st [$BS] lines [$BN] (fewer than $BU)"
t_reap
tj_end
# (FM-N34: the clock past the budget from the start, as in a shell the system
# held up: a poll that looks at it first would never take anything. Ten polls,
# since one short slice may come back empty under load)
t_clean
BT='' BN=''
tj_new
jb "pid:$R/t.pid" sleep:0.5 "rep:$BL:x -> y
"
eval "t_jl_$(declare -f tjob._late)"
TICK='if [[ -z $BT && -s $R/t.pid ]]; then BT=1; t_inpipe "${__TJ_JOB[fd]}"; sleep 0.3; tjob._late() { return 0; }; for BI in 1 2 3 4 5 6 7 8 9 10; do tjob.poll 0; done; eval "$(declare -f t_jl_tjob._late | sed "1s/t_jl_//")"; BN=${__TJ_JOB[n]}; tjob.cancel; fi'
t_go
TICK=''
ok "polls that are late from the start take lines all the same (one slice each)" '[[ $BT == 1 && ${BN:-0} -gt 0 ]]' "lines [$BN]"
t_reap
tj_end
kt_test_section "013: a live output file (tjob.live: a scan's records, cp's -v lines)"
t_clean
tj_new
tj_stage "$T"; S=$REPLY
jb "p:a -> b\nc -> " "touch:$R/half" sleep:1 "p:d\nnot a progress line\n" "rep:600:r -> s
" "p:last -> z"
jb p:'x -> y\n'
tjob.live 0; LF0=${__TJ_OF[0]}
LN='' LB=''
TICK='if [[ -z $LN && -e $R/half && ${__TJ_JOB[n]} -gt 0 ]]; then LN=${__TJ_JOB[n]} LB=${__TJ_JOB[sbuf]}; fi'
t_go
TICK=''
ok "read while the batch runs (1 line, the half line kept for later), a line in two writes whole, 600 at once, the last one without LF; a line that is no progress to TJOB_LINES, with its batch" \
    '[[ $RC == 0 && $LF0 == "$S"/.tj-mf-*/m-* && $LN == 1 && $LB == "c -> " && ${__TJ_JOB[n]} == 604 && "${TJOB_LINES[*]}" == "not a progress line" && "${TJOB_LINES_BATCH[*]}" == 0 && ${__TJ_JOB[cur]} == "x -> y" ]]' \
    "rc $RC file [$LF0] early [$LN] [$LB] n ${__TJ_JOB[n]} TJOB_LINES [${TJOB_LINES[*]-}] cur [${__TJ_JOB[cur]}]"
ok "… the file closed and emptied when its batch ended" '[[ -z ${__TJ_JOB[sfd]} && -f $LF0 && ! -s $LF0 ]]' "fd [${__TJ_JOB[sfd]}] $(wc -c < "$LF0")"
tj_end
t_clean
tj_new
tj_stage "$T"; S=$REPLY
jb p:'a -> b\nc -> d\n' exit:4
tjob.live 0
rm -f -- "${__TJ_OF[0]}"
t_go
ok "the file gone before its batch: the output through the pipe, the tool run all the same (its status 4)" \
    '[[ $RC == 0 && "${TJOB_STATUS[*]}" == 4 && ${__TJ_JOB[n]} == 2 && ${#TJOB_LINES[@]} == 0 && ! -e ${__TJ_OF[0]} ]]' "rc $RC TJOB_STATUS ${TJOB_STATUS[*]} n ${__TJ_JOB[n]} TJOB_LINES [${TJOB_LINES[*]-}]"
tj_end
t_clean
tj_new
tj_stage "$T"; S=$REPLY
tjob.add -- "$BASH" -c 'exec 2>&-; sleep 0.4; echo "late -> x"; printf "late too"'
tjob.live 0
t_go
ok "the pipe closed (stderr) before the last lines are written to the file: they are read once the tool has ended" \
    '[[ $RC == 0 && "${TJOB_STATUS[*]}" == 0 && ${__TJ_JOB[n]} == 1 && "${TJOB_LINES[*]}" == "late too" ]]' "rc $RC TJOB_STATUS ${TJOB_STATUS[*]} n ${__TJ_JOB[n]} TJOB_LINES [${TJOB_LINES[*]-}]"
tj_end
t_clean
tj_new
tjob.live 0
ok "no staging folder (a delete's job): no file, the pipe" '[[ -z ${__TJ_OF[0]-}${__TJ_LV[0]-} ]]' "[${__TJ_OF[0]-}]"
tj_end
if (( JPF0 )); then
    # (the same tree scanned both ways)
    LE=()
    for LK0 in 0 1; do
        tj_new
        if (( LK0 )); then tj_stage "$T" || :; fi
        __TJ_PF=1
        tjob.scan IT || :
        LE[LK0]="${TJOB_ENTRIES[*]}|${TJOB_BYTES[*]}|${TJOB_MOUNTS[*]}|${__TJ_JOB[ents]}|${__TJ_JOB[dirs]}|${__TJ_LV[*]-}"
        tj_end
    done
    ok "a scan through the file and through the pipe: the same counts, bytes, devices" '[[ ${LE[0]} == "4 1 0 2|30 3 0 7|0 0 0 0|7|3|" && ${LE[1]} == "${LE[0]}1" ]]' "[${LE[0]}] [${LE[1]}]"
fi
# (find's records cut by a full disk: this find writes only the item's start the first time, then fails)
FD=$TMP/fdisk
mkdir -p -- "$FD"
{
    printf '#!%s\n' "$BASH"
    cat <<'EOF'
for a; do if [ "$a" = -maxdepth ]; then exit 0; fi; done
printf '0 5 d\n'
if [ ! -e "$FDONCE" ]; then : > "$FDONCE"; printf 'find: write error\n' >&2; exit 1; fi
printf '1 9 f4\n'
EOF
} > "$FD/find" && chmod +x "$FD/find" || exit 1
IT1=("$SC/a b")
JM0=$__TJ_LMAX
for jm in "$JM0" 0; do
t_clean
rm -f -- "$FD/once"
tj_new
tj_stage "$T" || :
__TJ_PF=1 __TJ_LMAX=$jm
FDONCE=$FD/once PATH="$FD:$PATH" tjob.scan IT1; rc=$?; y=$RESULT
__TJ_LMAX=$JM0
ok "a find that failed while it wrote to the file (at most $jm messages): scanned again through the pipe, the mount point in the item seen (TJOB_MOUNTS 1), counted once, no message of the first left" \
    '[[ $rc == 0 && $y == 0 && "${TJOB_STATUS[*]}" == "1 0" && "${__TJ_LV[*]}" == 1 && "${TJOB_MOUNTS[*]}" == 1 && "${TJOB_ENTRIES[*]}" == 2 && ${__TJ_JOB[ents]} == 2 && ${__TJ_JOB[dirs]} == 1 && ${#TJOB_LINES[@]} == 0 && ${__TJ_JOB[lost]} == 0 ]]' \
    "rc $rc $y TJOB_STATUS ${TJOB_STATUS[*]} __TJ_LV [${__TJ_LV[*]-}] TJOB_MOUNTS [${TJOB_MOUNTS[*]}] TJOB_ENTRIES ${TJOB_ENTRIES[*]} ents ${__TJ_JOB[ents]} TJOB_LINES [${TJOB_LINES[*]-}] lost ${__TJ_JOB[lost]}"
tj_end
done
# (mapfile reads on at the end of a growing file: a line written meanwhile is two
# elements anywhere in its array. Here it cuts every line so, each at another
# place, and the polls are the UI's)
CUT=0
mapfile() {
    builtin mapfile "$@" || return
    if [[ "$1 $2" != '-n 256' ]]; then return 0; fi
    local e i
    local -a o=()
    for e in ${__tj_a[@]+"${__tj_a[@]}"}; do
        i=$(( CUT++ % ${#e} ))
        if (( i )); then o+=("${e:0:i}" "${e:i}"); else o+=("$e"); fi
    done
    __tj_a=(${o[@]+"${o[@]}"})
}
eval "t_jr_$(declare -f tjob.poll)"
tjob.poll() { t_jr_tjob.poll 0; }
t_clean
tj_new
tj_stage "$T"
jb "rep:700:dir/a file -> S/dir/a file
" "p:b * -> S/b" sleep:0.1 "p: *\nc -" sleep:0.1 "p:> S/c\n"
tjob.live 0
t_go
ok "every line cut in two by mapfile: 702 progress lines, none taken for a message" \
    '[[ $RC == 0 && "${__TJ_LV[*]}" == 1 && ${__TJ_JOB[n]} == 702 && ${#TJOB_LINES[@]} == 0 && ${__TJ_JOB[lost]} == 0 && ${__TJ_JOB[cur]} == "c -> S/c" ]] && (( CUT > 700 ))' \
    "rc $RC cut $CUT n ${__TJ_JOB[n]} TJOB_LINES ${#TJOB_LINES[@]} [${TJOB_LINES[*]:0:3}] cur [${__TJ_JOB[cur]}]"
tj_end
# (fg: `find --version` says $FVER, noted in $R/ver.log; else a folder, a file, an entry on another device, a file)
FG=$TMP/fgnu
mkdir -p -- "$FG"
{
    printf '#!%s\n' "$BASH"
    cat <<'EOF'
for a; do
    if [ "$a" = -maxdepth ]; then exit 0; fi
    if [ "$a" = --version ]; then printf 'x\n' >> "$FVLOG"; printf '%s\n' "$FVER"; exit 0; fi
done
printf '0 5 d\n1 5 f7\n1 9 d4\n2 5 f1\n'
EOF
} > "$FG/find" && chmod +x "$FG/find" || exit 1
bad=''
for (( i = 0; i < 8; i++ )); do
    t_clean
    tj_new
    tj_stage "$T" || :
    __TJ_PF=1 CUT=$i
    PATH="$FG:$PATH" tjob.scan IT1 || bad+=" rc $?"
    if ! [[ "${__TJ_LV[*]-} ${TJOB_MOUNTS[*]} ${TJOB_ENTRIES[*]} ${TJOB_BYTES[*]} ${#TJOB_LINES[@]}" == '1 1 4 8 0' ]]; then bad+=" $i: [${__TJ_LV[*]-} ${TJOB_MOUNTS[*]} ${TJOB_ENTRIES[*]} ${TJOB_BYTES[*]} ${TJOB_LINES[*]-}]"; fi
    tj_end
done
ok "… a scan's records cut so, at 8 places: the entry on another device seen (TJOB_MOUNTS 1), 4 entries, 8 bytes" '[[ -z $bad ]]' "$bad"
unset -f mapfile
eval "$(declare -f t_jr_tjob.poll | sed '1s/t_jr_//')"
unset -f t_jr_tjob.poll
bad=''
for v in 'find (GNU findutils) 4.9.0:1' 'find: illegal option -- -:' ':'; do
    t_clean
    rm -f -- "$R/ver.log"
    __TJ_FG=''
    for i in 1 2; do
        tj_new
        if (( i )); then tj_stage "$T" || :; fi
        __TJ_PF=1
        FVLOG=$R/ver.log FVER=${v%:*} PATH="$FG:$PATH" tjob.scan IT1 || bad+=" rc $?"
        if ! [[ "${__TJ_LV[*]-}|${TJOB_MOUNTS[*]} ${TJOB_ENTRIES[*]}" == "${v##*:}|1 4" ]]; then bad+=" $v: [${__TJ_LV[*]-}|${TJOB_MOUNTS[*]} ${TJOB_ENTRIES[*]}]"; fi
        tj_end
    done
    if [[ $(< "$R/ver.log") != x ]]; then bad+=" $v: probed [$(< "$R/ver.log")]"; fi
done
ok "only a find that says GNU writes its records to the file, any other to the pipe; asked once a session" '[[ -z $bad ]]' "$bad"
__TJ_FG=1
__TJ_PF=''
t_clean
# (a live file that can be read and not written: its tool runs, its output through the pipe)
tj_new
tj_stage "$T"; S=$REPLY
jb p:'a -> b\nc -> d\n' exit:4
tjob.live 0
LF=${__TJ_OF[0]-}
chmod a-w "$LF"
if [[ -w $LF ]]; then
    kt_test_start "a live file that cannot be written"; kt_test_pass "SKIP: ENV chmod a-w left the file writable here (root)"
else
    t_go
    ok "a live file that cannot be written: the tool run all the same (its status 4), its lines through the pipe" \
        '[[ $RC == 0 && "${TJOB_STATUS[*]}" == 4 && ${__TJ_JOB[n]} == 2 ]]' "rc $RC TJOB_STATUS ${TJOB_STATUS[*]} n ${__TJ_JOB[n]} TJOB_LINES [${TJOB_LINES[*]-}]"
fi
chmod u+w "$LF" 2>/dev/null
tj_end
t_clean
# (a record of a scan that was cut short, among whole ones: it is a message, not an entry)
FR=$TMP/frec
mkdir -p -- "$FR"
{
    printf '#!%s\n' "$BASH"
    cat <<'EOF'
for a; do if [ "$a" = -maxdepth ]; then exit 0; fi; done
printf '0 5 d\n1 5 f7\n1 9\n1 5 f1\n'
EOF
} > "$FR/find" && chmod +x "$FR/find" || exit 1
tj_new
__TJ_PF=1
IT1=("$SC/a b")
PATH="$FR:$PATH" tjob.scan IT1; rc=$?
ok "a record with no type (a cut one) is a message: 3 entries, 8 bytes, the line in TJOB_LINES" \
    '[[ $rc == 0 && "${TJOB_ENTRIES[*]}" == 3 && "${TJOB_BYTES[*]}" == 8 && "${TJOB_LINES[*]}" == "1 9" ]]' \
    "rc $rc TJOB_ENTRIES ${TJOB_ENTRIES[*]} TJOB_BYTES ${TJOB_BYTES[*]} TJOB_LINES [${TJOB_LINES[*]-}]"
tj_end
__TJ_PF=''

tj_nostage
tj_untouched
