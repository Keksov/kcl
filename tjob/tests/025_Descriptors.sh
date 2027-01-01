#!/usr/bin/env bash
# Descriptors - tjob.add -f: open fds of the caller's as the tool's 3 and 4, whatever numbers they have
# here (4 and 3 too), all others closed; not in another batch, nor in the watchdog; one that is closed by
# the time the batch starts; malformed calls.
# FM_TJOB_FILE=FILE: that copy of the unit (tj_testlib.sh).

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/tj_testlib.sh"
tj_init "$0" "$@"

# fds N... - of the tool: each fd, and a line of it, or `-` for one that is not open
BIN=$TMP/bin
mkdir -p -- "$BIN"
{
    printf '#!%s\n' "$BASH"
    printf '%s\n' 'for n; do x=-; if { : <&$n; } 2>/dev/null; then x=; IFS= read -r x <&$n; fi; printf "%s" "$n:$x "; done; echo'
} > "$BIN/fds" && chmod +x "$BIN/fds" || exit 1
export PATH="$BIN:$PATH"
printf 'one\nand\n' > "$R0/a"; printf 'two\nand\n' > "$R0/b"; printf 'other\n' > "$R0/c"

kt_test_section "025: open fds of the caller's for a tool (tjob.add -f)"
# (without a list of its fds a shell cannot close them: FreeBSD without fdescfs)
LIST=0
exec 19<"$R0/c"
for f in /proc/self/fd/19 /dev/fd/19; do if [[ -e $f ]]; then LIST=1; fi; done
# only WANT - the line of batch B is WANT; its fds 17 to 19 are not looked at where nothing could close them
only() {
    local w=$1 l=${TJOB_LINES[B]-}
    REPLY=$l
    if (( ! LIST )); then w=${w%% 17*} l=${l%% 17*}; fi
    [[ $l == "$w" ]]
}
exec 17<"$R0/a" 18<"$R0/b"
tj_new
REPLY=r0
tjob.add -f 17 -f 18 -- fds 3 4 17 18 19; rc="$? $REPLY$RESULT"
tjob.add -- fds 3 4 17 18 19
tjob.add -f 18 -- fds 3 4 17 18 19
t_go
B=0; ok "two fds are the tool's 3 and 4, at the place they were read to; every other one is closed" 'only "3:one 4:two 17:- 18:- 19:- " && [[ $rc == "0 r00" && $RC == 0 ]]' "$rc $RC [$REPLY]"
B=1; if (( LIST )); then ok "the next batch has none of them" 'only "3:- 4:- 17:- 18:- 19:- "' "[$REPLY]"; fi
B=2; ok "one -f: the tool's 3, no 4" 'only "3:and 4:- 17:- 18:- 19:- "' "[$REPLY]"
t_clean
exec 17<&- 18<&-

bad=''
for x in '3 4' '4 3' '4 17' '17 3' '3 17' '17 17' '17'; do
    exec 3<"$R0/a" 4<"$R0/b" 17<"$R0/c"
    o=(); for f in $x; do o+=(-f "$f"); done
    tj_new -t
    IFS=0123456789
    tjob.add -i -w 3 "${o[@]}" -- fds 3 4
    t_go
    IFS=$' \t\n'
    exec 3<&- 4<&- 17<&-
    case $x in
        '3 4') w='3:one 4:two ' ;; '4 3') w='3:two 4:one ' ;; '4 17') w='3:two 4:other ' ;;
        '17 3') w='3:other 4:one ' ;; '3 17') w='3:one 4:other ' ;; '17 17') w='3:other 4: ' ;;
        *) w='3:other 4:- '; if (( ! LIST )); then w=${TJOB_LINES[0]-}; fi ;;
    esac
    if [[ $RC != 0 || ${TJOB_LINES[0]-} != "$w" ]]; then bad+=" $x:$RC[${TJOB_LINES[*]-}]"; fi
    t_clean
done
ok "the caller's own 3 and 4, each way round, in a job without a terminal, with digits in IFS" '[[ -z $bad ]]' "$bad"

# (a batch in a folder whose held fd is 3; written to)
exec 3<"$T" 18>"$R0/w"
if tjob.heldTells; then
    tj_new
    tjob.add -c "$T" 3 -f 18 -- sh -c 'echo said >&3; pwd -P'
    t_go
    ok "with -c, whose fd is 3: run in that folder, and 3 is the fd of -f" '[[ $RC == 0 && ${TJOB_LINES[0]-} == "$T" && $(<"$R0/w") == said ]]' "$RC [${TJOB_LINES[*]-}]"
    t_clean
fi
exec 3<&- 18>&-

# (bash closes those at an exec, and gives a copy that flag too)
coproc CP { read -r l; printf 'back %s\n' "$l"; }
exec {P}>&"${CP[1]}" {Q}<&"${CP[0]}"
tj_new
tjob.add -f "$P" -f "$Q" -- sh -c 'echo asked >&3; read -r l <&4; echo "$l"; if read -r l; then echo "stdin: $l"; fi'
t_go
ok "the fds of a coproc; the tool's stdin is empty as ever" '[[ $RC == 0 && ${TJOB_LINES[*]-} == "back asked" ]]' "$RC [${TJOB_LINES[*]-}]"
exec {P}>&- {Q}<&-
t_clean

if (( LIST )); then
    exec {P}>| >(cat > "$R0/got"; echo ended > "$R0/ended")
    tj_new
    tj_stage "$T"
    tjob.add -f "$P" -- sh -c 'echo asked >&3'
    t_go
    exec {P}>&-
    for (( i = 0; i < 100; i++ )); do [[ -s $R0/ended ]] && break; sleep 0.05; done
    ok "the watchdog does not hold it: closed here, its reader is at the end while the job is open" 'tjob.isOpen && [[ -s $R0/ended && $(<"$R0/got") == asked ]]' "$(cat "$R0/got")"
    t_clean
fi

exec {P}<"$R0/a"
tj_new
tjob.add -f "$P" -- fds 3
tjob.add -- fds 3
exec {P}<&-
t_go
ok "an fd that is closed when the batch starts: the tool is not run, 125; the next one is" \
    '[[ $RC == 0 && "${TJOB_STATUS[*]}" == "125 0" && ${TJOB_LINES[0]} == "tj: a file of -f is no longer open: nothing run" && ${TJOB_LINES[1]} == "3:- " ]]' "$RC ${TJOB_STATUS[*]} [${TJOB_LINES[*]}]"
t_clean

exec 17<"$R0/a" 18<"$R0/b"
bad=''
bads() {
    tjob.count; local n=$RESULT r=0
    REPLY=r0 RESULT=r1
    tjob.add "$@" || r=$?
    if ! [[ $r == 2 && $REPLY == r0 && -z $RESULT && ${#__TJ_O[@]} == "$n" && ${#__TJ_FI[@]} == 0 ]]; then bad+=" [$*]:$r"; fi
}
tj_new
tjob.add -- fds 3
bads -f
bads -f '' fds
bads -f x fds
bads -f 017 fds
bads -f -1 fds
bads -f 33 -- fds
bads -f '17 18' -- fds
bads -f 17 -f 18 -f 19 -- fds
bads -f 17 -f 33 -- fds
bads -f 17 -- -x
t_go
ok "no number, no open fd, a third one: rc 2, nothing of it added" '[[ -z $bad && $RC == 0 && "${TJOB_STATUS[*]}" == 0 ]]' "$bad"
t_clean
tj_untouched
