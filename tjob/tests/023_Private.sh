#!/usr/bin/env bash
# Private - tjob.stage -p [T]: a private staging folder (mode 700, where the file system has
# modes), in $TMPDIR or /tmp without T; all else as tjob.stage T, which keeps its mode. And
# a cancelled batch never has status 0. FM_TJOB_FILE=FILE: that copy of the unit (tj_testlib.sh).

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/tj_testlib.sh"
tj_init "$0" "$@"
tj_tools

# mode DIR - REPLY = its ten letters of `ls -ld`
mode() { local m; m=$(ls -ld -- "$1"); REPLY=${m:0:10}; }
mkdir -- "$TMP/modes" && chmod 700 "$TMP/modes"
mode "$TMP/modes"
MODES=0; [[ $REPLY == drwx------ ]] && MODES=1
# the folders the private one is tried in: T; on Cygwin also one below /cygdrive, whose folders inherit their ACLs
BASES=("$T")
CD=''
if [[ $OSTYPE == cygwin && -n ${LOCALAPPDATA-} ]] && CD=$(cygpath -u "$LOCALAPPDATA/Temp") && [[ $CD == /cygdrive/* && -d $CD ]]; then
    CD=$CD/tj023-$BASHPID-$EPOCHSECONDS
    if mkdir -- "$CD"; then BASES+=("$CD"); else CD=''; fi
else CD=''; fi
U0=$(umask)

kt_test_section "023: how the folder is made"
# a fake mkdir that writes down its umask and its words
RMK=$(type -P mkdir)
"$RMK" -- "$TMP/mkbin"
{ printf '#!%s\nREAL=%q\n' "$BASH" "$RMK"; printf '%s\n' 'printf "%s\0" "$(umask)" "$@" >> "$TJ_MKLOG"; exec "$REAL" "$@"'; } > "$TMP/mkbin/mkdir"
chmod +x "$TMP/mkbin/mkdir" || exit 1
# made OPTION... - the staging folder made by those words of tjob.stage: G mkdir's umask and words, S the folder
made() {
    rm -f -- "$R/mk.log"
    tj_new
    TJ_MKLOG=$R/mk.log PATH="$TMP/mkbin:$PATH" tj_stage "$@"; RC=$?; S=$REPLY
    G=(); mapfile -d '' -t G 2>/dev/null < "$R/mk.log" || :
}
umask 022
made -p "$T"
ok "tjob.stage -p T: one mkdir, under umask 077, with -m 700 and no -p" \
    '[[ $RC == 0 && ${#G[@]} == 5 && ${G[0]} == 0077 && ${G[1]} == -m && ${G[2]} == 700 && ${G[3]} == -- && ${G[4]} == "$S" && $(umask) == 0022 ]]' "rc $RC [${G[*]}] $(umask)"
tj_end
made "$T"
ok "tjob.stage T: mkdir as before, under the caller's umask" '[[ $RC == 0 && ${#G[@]} == 3 && ${G[0]} == 0022 && ${G[1]} == -- && ${G[2]} == "$S" ]]' "rc $RC [${G[*]}]"
tj_end
for base in "${BASES[@]}"; do
    w=$([[ $base == "$T" ]] && echo T || echo "a folder below /cygdrive")
    for u in 000 077; do
        umask "$u"
        tj_new
        tj_stage -p "$base"; rc=$?; S=$REPLY
        umask "$U0"
        mode "$S"; m=$REPLY
        n=0; for e in "$base"/.tj-job-*; do [[ -e $e ]] && n=$(( n + 1 )); done
        kt_test_start "-p in $w under umask $u: made at once, one folder, rc 0$( (( MODES )) && echo ', mode 700' || echo ' (no modes on this file system)')"
        if [[ $rc == 0 && -d $S && $n == 1 ]] && { (( ! MODES )) || [[ $m == drwx------ ]]; }; then kt_test_pass "$m"; else kt_test_fail "rc $rc [$S] $m, $n folders"; fi
        tj_end
        for e in "$base"/.tj-job-*; do [[ -d $e ]] && rmdir -- "$e"; done
    done
    # without -p: the mode of a plain mkdir there
    umask 000
    mkdir -- "$base/plain"
    tj_new
    tj_stage "$base"; rc=$?; S=$REPLY
    umask "$U0"
    mode "$S"; m=$REPLY
    mode "$base/plain"; p=$REPLY
    ok "without -p in $w: the mode of a plain mkdir ($p)" '[[ $rc == 0 && $m == "$p" ]]' "rc $rc $m $p"
    tj_end
    rmdir -- "$base/plain"
done
[[ -z $CD ]] || rmdir -- "$CD"

kt_test_section "023: without T"
TD0=${TMPDIR-} TDS=${TMPDIR+x}
mkdir -p -- "$TMP/td" "$TMP/t d" "$TMP/cwd/rel" "$TMP/ro"
# in_tmpdir VALUE - P = the folder tjob.stage -p (no T) makes the staging folder in under TMPDIR=VALUE
in_tmpdir() {
    tj_new
    TMPDIR=$1
    tj_stage -p; RC=$?
    S=$REPLY P=${REPLY%/*}
    tj_end; ER=$?
    [[ ! -e $S ]] || ER=left
}
# t1 TITLE VALUE FOLDER
t1() { in_tmpdir "$2"; ok "$1" '[[ $RC == 0 && $ER == 0 && $P == "'"$3"'" ]]' "rc $RC end $ER TMPDIR [$2] in [$P]"; }
t1 "TMPDIR set: there" "$TMP/td" '$TMP/td'
t1 "TMPDIR with a blank and a / at its end: there" "$TMP/t d/" '$TMP/t d'
t1 "TMPDIR empty: /tmp" '' /tmp
t1 "TMPDIR relative, though such a folder is there: /tmp" rel /tmp
if (( WIN )); then
    t1 "TMPDIR with a drive and backslashes (C:\\…), no path the runner takes: /tmp" "$(cygpath -w "$TMP/td")" /tmp
    a=$(cygpath -m "$TMP/td")
    t1 "TMPDIR with a drive and slashes (C:/…): there" "$a" '$a'
else
    t1 "TMPDIR with a drive and backslashes (C:\\…): /tmp" 'C:\Temp' /tmp
fi
t1 "TMPDIR of a folder that is not there: /tmp" "$TMP/nowhere" /tmp
printf x > "$TMP/afile"
t1 "TMPDIR of a file: /tmp" "$TMP/afile" /tmp
chmod a-w "$TMP/ro"
if [[ -w $TMP/ro ]]; then kt_test_start "TMPDIR that cannot be written: /tmp"; kt_test_pass "SKIP: ENV chmod a-w left the folder writable here (NTFS folders, or root)"
else t1 "TMPDIR that cannot be written: /tmp" "$TMP/ro" /tmp; fi
chmod u+w "$TMP/ro"
mkdir -p -- "$TMP/nox" && chmod 600 "$TMP/nox"
if [[ -x $TMP/nox ]]; then kt_test_start "TMPDIR that cannot be entered (mode 600): /tmp"; kt_test_pass "SKIP: ENV a folder of mode 600 can be entered here (no modes, or root)"
else t1 "TMPDIR that cannot be entered (mode 600): /tmp" "$TMP/nox" /tmp; fi
chmod 700 "$TMP/nox"
printf '#!%s\n' "$BASH" > "$TMP/xfile" && chmod +x "$TMP/xfile"
t1 "TMPDIR of a file that can be run and written: /tmp" "$TMP/xfile" /tmp
unset TMPDIR
tj_new; tj_stage -p; rc=$?; S=$REPLY; tj_end
ok "TMPDIR unset, set -u aside: /tmp" '[[ $rc == 0 && ${S%/*} == /tmp && ! -e $S ]]' "rc $rc $S"
[[ -z $TDS ]] || export TMPDIR=$TD0

kt_test_section "023: all else as tjob.stage T"
tj_new
a=''
for o in "" rel; do r=0; RESULT=x; tjob.stage -p "$o" || r=$?; a+="$r[$RESULT]"; done
r=0; RESULT=x; tjob.stage -p "$T" more || r=$?; a+="$r[$RESULT]"
t_stages
ok "an empty T, a relative one, a word after T: rc 2, nothing made" '[[ $a == "2[]2[]2[]" && -z $REPLY ]]' "$a [$REPLY]"
tj_stage -p "$T/nowhere"; rc=$?
ok "a T that is not there: rc 1, notdir" '[[ $rc == 1 && $REPLY == notdir ]]' "$rc $REPLY"
tj_stage -p "$T"; S=$REPLY
tj_stage -p "$T"; rc=$?
ok "a second one in the same job: rc 1, busy" '[[ $rc == 1 && $REPLY == busy ]]' "$rc $REPLY"
tjob.isStage "$S"; a=$?
tjob.sink; b=$?; K=$RESULT
: > "$S/x"
ok "it is the job's staging folder (tjob.isStage), tjob.sink's file is in it" '[[ $a == 0 && $b == 0 && $K == "$S/.tj-mf-"*/m-* && -f $K ]]' "$a $b $K"
tj_end; rc=$?
ok "tjob.end removes it" '[[ $rc == 0 && ! -e $S ]]' "$rc"
mkdir -p -- "$T/a b" "$O/victim" && : > "$O/victim/keep"
tj_new; tj_stage -p "$T/a b/"; rc=$?; S=$REPLY
ok "a T with a blank and a / at its end" '[[ $rc == 0 && $S == "$T/a b/.tj-job-"* && -d $S ]] && tjob.isStage "$S"' "$rc [$S]"
tj_end
# (swapped in T itself: a junction of cmd's takes no blank)
tj_new; tj_stage -p "$T"; S=$REPLY
rmdir -- "$S"
if mkl "$S" "$O/victim"; then
    tj_end; rc=$?; y=$REPLY
    ok "swapped for a link: refused, the link and its target kept" '[[ $rc == 1 && $y == refused && -L $S && -e $O/victim/keep ]]' "$rc $y"
    rm -f -- "$S" 2>/dev/null || rmdir -- "$S"
else tj_end; kt_test_start "swapped for a link: refused"; kt_test_pass "SKIP: ENV no link could be made here"; fi
rmdir -- "$T/a b"
rm -f -- "$R/who"
( trap - EXIT; tjob.new -m tj; tjob.stage -p "$T"; : > "$RESULT/x"; printf '%s' "$RESULT" > "$R/who"; while :; do sleep 0.1; done ) </dev/null >/dev/null 2>&1 &
bg=$!
for (( i = 0; i < 200; i++ )); do [[ -s $R/who ]] && break; sleep 0.05; done
{ kill -KILL "$bg"; wait "$bg"; } 2>/dev/null
S=$(cat "$R/who")
for (( i = 0; i < 300; i++ )); do [[ -e $S ]] || break; sleep 0.05; done
ok "the shell killed with KILL: the watchdog removes it" '[[ -n $S && ! -e $S ]]' "[$S]"

kt_test_section "023: a cancelled batch never has status 0"
# run TICK-CONDITION - the job's batches run, cancelled once the condition holds after a poll
run() { TICK="if $1; then tjob.cancel; fi"; t_go; TICK=''; }
# trap0: a tool that catches TERM and ends well
trap0() { tjob.add -- "$BASH" -c 'trap "exit 0" TERM; printf %s "$$" > "$1"; while :; do sleep 0.1; done' "$NONCE" "$R/t.pid"; }
for o in "" -t -i; do
    t_clean
    tj_new ${o%-i}
    jb
    if [[ $o == -i ]]; then tjob.add -i -- "$BASH" -c 'trap "exit 0" TERM; printf %s "$$" > "$1"; while :; do sleep 0.1; done' "$NONCE" "$R/t.pid"; else trap0; fi
    jb "touch:$R/never"
    run '[[ -s $R/t.pid ]]'
    t_gone "$R/t.pid"; g=$?
    ok "${o:+$o: }a tool with \`trap 'exit 0' TERM\` cancelled: status 137 (or 143), the batch before it keeps its 0, the next has none" \
        '[[ $RC == 1 && $g == 0 && ${#TJOB_STATUS[@]} == 2 && ${TJOB_STATUS[0]} == 0 && ${TJOB_STATUS[1]} == 1[34][37] && ! -e $R/never ]]' "rc $RC [${TJOB_STATUS[*]}] gone $g"
    t_reap
    tj_end
done
t_clean
tj_new
jb; jb exit:3; jb "pid:$R/t.pid" "sleep:$LONG"
run '[[ -s $R/t.pid ]]'
ok "the batches that had ended before keep theirs (0, 3)" '[[ $RC == 1 && ${TJOB_STATUS[0]} == 0 && ${TJOB_STATUS[1]} == 3 && ${TJOB_STATUS[2]} == 1[34][37] ]]' "rc $RC [${TJOB_STATUS[*]}]"
t_reap
tj_end
# (the tool has ended by itself, well, and no poll has seen it)
t_clean
tj_new
# late - the running tool waited for (10 s at most) without a poll, then the cancel
late() {
    local i p=${__TJ_JOB[pid]}
    for (( i = 0; i < 200; i++ )); do kproc.alive "$p" || break; sleep 0.05; done
    tjob.cancel
}
tjob.onWait late
jb; jb "touch:$R/done"
tj_run; rc=$?
ok "cancelled after the tool ended by itself, before a poll saw it: 137, its output was not read to the end" \
    '[[ $rc == 1 && "${TJOB_STATUS[*]}" == 137 ]]' "rc $rc [${TJOB_STATUS[*]}]"
tj_end
t_clean
tj_new
tjob.onWait late
jb exit:5; jb "touch:$R/done"
tj_run; rc=$?
ok "… one that ended with 5 before the cancel keeps its 5" '[[ $rc == 1 && "${TJOB_STATUS[*]}" == 5 ]]' "rc $rc [${TJOB_STATUS[*]}]"
tj_end
# (a last line without LF is run only after the tool has been waited for: tjob._cutAt)
lf() { tjob.cancel; }
t_clean
tj_new
tj_stage "$T"
jb
tjob.add -l lf -- "${F[@]}" p:one
tjob.live 1
jb "touch:$R/never"
t_go
ok "a -l FUNC that cancels at a line read after the tool's end (a live file): 137, the batch before keeps its 0" \
    '[[ $RC == 1 && "${TJOB_STATUS[*]}" == "0 137" && ! -e $R/never ]]' "rc $RC [${TJOB_STATUS[*]}]"
tj_end
t_clean
tj_new
tj_stage "$T"
tjob.add -l lf -- "${F[@]}" p:one exit:5
tjob.live 0
t_go
ok "… a status that is not 0 is kept there" '[[ $RC == 1 && "${TJOB_STATUS[*]}" == 5 ]]' "rc $RC [${TJOB_STATUS[*]}]"
tj_end

kt_test_section "023: the folder a path lies in"
# (a drive's root is cut to `X:/`: `X:` alone is that drive's working folder; no test writes in a drive's root)
a=''
for p in C:/.x c:/.x C:/a/.x /.x /a/.x /a/b/.x "C:/a b/.x"; do tjob._parent "$p"; a+="$REPLY|"; done
ok "tjob._parent: / for the root, X:/ for a drive's, else the path less its last component" '[[ $a == "C:/|c:/|C:/a|/|/a|/a/b|C:/a b|" ]]' "$a"
PF0=$(declare -f tjob._parent)
# (both users of it ask it: a stand-in notes who)
eval "t_parent${PF0#tjob._parent}"
tjob._parent() { printf '%s\n' "${FUNCNAME[1]}" >> "$R/parent.log"; t_parent "$@"; }
rm -f -- "$R/who" "$R/parent.log"
( trap - EXIT; tjob.new -m tj; tjob.stage "$T"; printf '%s' "$RESULT" > "$R/who"; while :; do sleep 0.1; done ) </dev/null >/dev/null 2>&1 &
bg=$!
for (( i = 0; i < 200; i++ )); do [[ -s $R/who ]] && break; sleep 0.05; done
{ kill -KILL "$bg"; wait "$bg"; } 2>/dev/null
S=$(cat "$R/who")
for (( i = 0; i < 300; i++ )); do [[ -e $S ]] || break; sleep 0.05; done
eval "$PF0"
a=" $(tr '\n' ' ' < "$R/parent.log")"
ok "the watchdog and tjob.isStage cut the path by it" '[[ -n $S && ! -e $S && $a == *" tjob._dog "* && $a == *" tjob.isStage "* ]]' "[$a] $S"

tj_nostage
tj_untouched
