#!/usr/bin/env bash
# NoTerminal - tjob.new -t: the tools of the job run in a session of their own, without a
# controlling terminal (`setsid`, else perl, else as without -t). The choice and the words it
# is made of, the pid and session of the tool, /dev/tty on a real pseudo-terminal, the words
# and statuses that arrive, a cancel and the watchdog; a job without -t runs the command it
# ran before. FM_TJOB_FILE=FILE: that copy of the unit (tj_testlib.sh).

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/tj_testlib.sh"
tj_init "$0" "$@"
tj_tools

# sid FILE - "PID SESSION" into FILE (the process group where there is no /proc), then waits
# up to 10 s for FILE.go
# wd FILE WORD... - the WORDs, NUL-ended, into FILE; exit $WRC (0)
# pfx LOG WORD... - __TJOB and the WORDs into LOG, then exec the WORDs (a fake prefix)
{
    printf '#!%s\n' "$BASH"
    cat <<'EOF'
p=$$ s=''
if [[ -r /proc/$p/sid ]]; then read -r s < "/proc/$p/sid"
elif [[ -r /proc/$p/stat ]]; then IFS= read -r s < "/proc/$p/stat"; read -r -a f <<< "${s##*) }"; s=${f[3]}
else s=$(ps -o pgid= -p "$p"); s=${s//[[:space:]]/}; fi
printf '%s %s' "$p" "$s" > "$1"
for (( i = 0; i < 200; i++ )); do [[ -e $1.go ]] && break; sleep 0.05; done
EOF
} > "$BIN/sid"
{ printf '#!%s\n' "$BASH"; printf '%s\n' 'f=$1; shift; printf "%s\0" "$@" > "$f"; exit "${WRC:-0}"'; } > "$BIN/wd"
{ printf '#!%s\n' "$BASH"; printf '%s\n' 'log=$1; shift; printf "%s\0" "__TJOB=${__TJOB-unset}" "$@" >> "$log"; exec "$@"'; } > "$BIN/pfx"
printf '#!%s\nexit 1\n' "$BASH" > "$BIN/failing"
chmod +x "$BIN/sid" "$BIN/wd" "$BIN/pfx" "$BIN/failing" || exit 1

FIND0=$(declare -f tjob._find)
find_back() { eval "$FIND0"; }
# sess PID - REPLY = its session (its process group without /proc), as sid tells it
sess() {
    local s=''
    local -a f=()
    if [[ -r /proc/$1/sid ]]; then read -r s < "/proc/$1/sid"
    elif [[ -r /proc/$1/stat ]]; then IFS= read -r s < "/proc/$1/stat"; read -r -a f <<< "${s##*) }"; s=${f[3]}
    else s=$(ps -o pgid= -p "$1"); s=${s//[[:space:]]/}; fi
    REPLY=$s
}
# words FILE - G = the NUL-ended words in it
words() { G=(); mapfile -d '' -t G 2>/dev/null < "$1" || :; }
# same ARRAY ARRAY - rc 0: word for word
same() {
    local -n x=$1 y=$2
    local i
    (( ${#x[@]} == ${#y[@]} )) || return 1
    for (( i = 0; i < ${#x[@]}; i++ )); do [ "${x[i]}" = "${y[i]}" ] || return 1; done
}

# the ways that work here, each as the unit's own array has it
__TJ_SES=()
for n in setsid perl; do
    tjob._find "$n" || continue
    w=("$REPLY")
    [[ $n == perl ]] && w+=(-e "$__TJ_PL")
    if x=$("${w[@]}" true </dev/null 2>&1); then
        if [[ $n == setsid ]]; then W_setsid=(setsid "${w[@]}"); else W_perl=(perl "${w[@]}"); fi
    fi
done
WAYS=()
[[ -z ${W_setsid+x} ]] || WAYS+=(setsid)
[[ -z ${W_perl+x} ]] || WAYS+=(perl)
# use WAY - the unit takes that way, asked
use() { local -n u=W_$1; __TJ_SES=("${u[@]}"); }

kt_test_section "022: the choice"
__TJ_SES=()
t_clean
tj_new
tjob.get session; a=$RESULT
tj_end
ok "a job without -t: tjob.get session '', nothing asked" '[[ -z $a && ${#__TJ_SES[@]} == 0 ]]' "[$a] ${#__TJ_SES[@]}"
tj_new -t; tjob.get session; a=$RESULT; tj_end
ok "a job with -t: tjob.get session is the first way that works here (${WAYS[0]-none}), and stays the last job's" \
    '[[ $a == "${WAYS[0]-}" && ${__TJ_SES[0]} == "${WAYS[0]-}" ]] && tjob.get session && [[ $RESULT == "$a" ]]' "[$a] [${__TJ_SES[*]}]"

kt_test_start "tjob.new: the options in any order (-t -s -m x, -s -t)"
r=0; tjob.new -t -s -m x || r=$?
a="$r ${__TJ_JOB[stop]} ${__TJ_JOB[nm]} ${__TJ_JOB[session]:-none}"; tjob.end
r=0; tjob.new -s -t || r=$?
a+=" | $r ${__TJ_JOB[stop]} ${__TJ_JOB[nm]} ${__TJ_JOB[session]:-none}"; tjob.end
s=${WAYS[0]:-none}
if [[ $a == "0 1 x $s | 0 1 kcl $s" ]]; then kt_test_pass "$a"; else kt_test_fail "[$a]"; fi
kt_test_start "-t twice, another word: rc 2, RESULT '', nothing opened"
a=''
for o in "-t -t" "-t -x" "-x -t" "-t -T" "-t -m"; do
    r=0; RESULT=x; tjob.new $o || r=$?
    a+="$r[$RESULT]"; if tjob.isOpen; then a+=open; tjob.end; fi
done
if [[ $a == '2[]2[]2[]2[]2[]' ]]; then kt_test_pass ok; else kt_test_fail "$a"; fi

# (the search and the trial run, with programs given by the seam tjob._find)
CALLS=''
printf '#!%s\nexec "$@"\n' "$BASH" > "$BIN/okpre" && chmod +x "$BIN/okpre" || exit 1
tjob._find() { CALLS+="$1 "; local -n p=F_$1; REPLY=$p; [[ -n $REPLY ]]; }
probe() { F_setsid=$1 F_perl=$2 CALLS=''; __TJ_SES=(); tj_new -t; tjob.get session; SW=$RESULT; }
probe "$BIN/okpre" ''
w=(setsid "$BIN/okpre")
ok "setsid found and working: the unit's array is (setsid PATH), no more words; perl not looked for" \
    'same __TJ_SES w && [[ $SW == setsid && $CALLS == "setsid " ]]' "[${__TJ_SES[*]}] $SW [$CALLS]"
tj_end; tj_new -t; tjob.get session; a=$RESULT; tj_end
ok "asked once a session: a second job looks for nothing" '[[ $a == setsid && $CALLS == "setsid " ]]' "$a [$CALLS]"
PL0='use POSIX (); POSIX::setsid(); exec { $ARGV[0] } @ARGV; my $e = $! + 0; print STDERR "$ARGV[0]: $!\n"; exit($e == POSIX::ENOENT() ? 127 : 126)'
if [[ -n ${W_perl+x} ]]; then
    probe "$BIN/failing" "${W_perl[1]}"
    w=(perl "${W_perl[1]}" -e "$PL0")
    ok "a setsid whose trial run fails: perl, the unit's array (perl PATH -e PROGRAM)" 'same __TJ_SES w && [[ $SW == perl ]]' "[${__TJ_SES[*]}] $SW"
    tj_end
    PERL5OPT=-MTjNoSuchModule probe '' "${W_perl[1]}"
    w=('')
    ok "a PERL5OPT with a module that is not there: perl's trial run fails, no way here (session '')" 'same __TJ_SES w && [[ -z $SW && $CALLS == "setsid perl " ]]' "[${__TJ_SES[*]}] [$SW] [$CALLS]"
    jb "touch:$R/ran"; t_go
    ok "… and the tool runs as without -t" '[[ $RC == 0 && ${TJOB_STATUS[0]} == 0 && -e $R/ran && ${#TJOB_LINES[@]} == 0 ]]' "$RC ${TJOB_STATUS[*]} [${TJOB_LINES[*]-}]"
    tj_end
else
    kt_test_start "perl after a setsid whose trial run fails"; kt_test_pass "SKIP: ENV no perl with POSIX::setsid here"
fi
probe "$BIN/failing" "$BIN/failing"
w=('')
ok "both trial runs fail: no way (session '')" 'same __TJ_SES w && [[ -z $SW ]]' "[${__TJ_SES[*]}] [$SW]"
tj_end
find_back

# (the search itself)
mkdir -p -- "$TMP/pp" "$TMP/cwd/rel"
for n in setsid perl; do printf '#!%s\nexit 0\n' "$BASH" > "$TMP/pp/$n"; chmod +x "$TMP/pp/$n"; cp "$TMP/pp/$n" "$TMP/cwd/rel/$n"; done
if (( WIN )); then
    a=''
    for n in setsid perl; do
        r=0; PATH="$TMP/pp:$PATH" tjob._find "$n" || r=$?
        x=${BASH%/*}/$n
        if [[ -f $x || -f $x.exe ]]; then [[ $r == 0 && $REPLY == "$x" ]] || a+=" $n:$r[$REPLY]"
        else [[ $r == 1 && -z $REPLY ]] || a+=" $n:$r[$REPLY]"; fi
    done
    ok "the Windows runtimes: each program from the runtime's own folder (${BASH%/*}), never one that comes first on PATH" '[[ -z $a ]]' "$a"
else
    r=0; PATH="rel:$TMP/pp:$PATH" tjob._find setsid || r=$?; a="$r $REPLY"
    r=0; PATH="rel" tjob._find perl || r+=$?; a+=" $r [$REPLY]"
    ok "the first on PATH by an absolute path: a relative entry is passed over" '[[ $a == "0 $TMP/pp/setsid 1 []" ]]' "$a"
fi

kt_test_section "022: the tool's session and pid"
# srun NEW-OPTIONS ADD-OPTIONS - one batch of sid: SP its pid, SS its session, JP the job's pid for it
srun() {
    rm -f -- "$R/s.out" "$R/s.out.go"
    JP=''
    tj_new $1
    tjob.add $2 -- sid "$R/s.out"
    TICK='if [[ -s $R/s.out && -z $JP ]]; then JP=${__TJ_JOB[pid]}; : > "$R/s.out.go"; fi'
    t_go
    TICK=''
    SP='' SS=''
    read -r SP SS < "$R/s.out" || :
    tj_end
}
sess "$BASHPID"; MINE=$REPLY
for way in "${WAYS[@]}"; do
    use "$way"
    for add in "" -i; do
        srun -t "$add"
        ok "$way${add:+, $add}: with -t the tool leads a session of its own, and its pid is the job's (\$!)" \
            '[[ $RC == 0 && -n $SP && $SP == "$JP" && $SS == "$SP" && $SS != "$MINE" ]]' "rc $RC pid $SP job $JP session $SS mine $MINE status ${TJOB_STATUS[*]}"
    done
done
# (the way the unit finds by itself, its words as it makes them)
if (( ${#WAYS[@]} )); then
    __TJ_SES=()
    srun -t ""
    ok "the unit's own choice (${__TJ_SES[0]-}): a session of its own, the pid the job's, status 0" \
        '[[ $RC == 0 && -n $SP && $SP == "$JP" && $SS == "$SP" ]]' "rc $RC pid $SP job $JP session $SS status ${TJOB_STATUS[*]} [${__TJ_SES[*]}]"
fi
srun "" ""
ok "the control: without -t the caller's session" '[[ $RC == 0 && $SP == "$JP" && $SS == "$MINE" ]]' "rc $RC pid $SP job $JP session $SS mine $MINE"

# (with set -m, in a shell of its own: a job-control shell's messages are no business of this file)
{
    printf 'export KBOOL_IMAGE=off\nset -m\nsource %q\nsource %q || exit 1\n' "$TJ_KBOOL" "$TJ_UNIT"
    cat <<'EOF'
R=$1
tjob.new -t -m tj
tjob.add -- sid "$R/m.out"
w() { while tjob.isRunning; do tjob.poll 1; if [[ -s $R/m.out && ! -e $R/m.out.go ]]; then printf '%s' "${__TJ_JOB[pid]}" > "$R/m.jp"; : > "$R/m.out.go"; fi; done; }
tjob.onWait w
tjob.run
tjob.get session
printf '%s %s' "${TJOB_STATUS[0]}" "$RESULT" > "$R/m.st"
tjob.end
EOF
} > "$TMP/m.sh"
for way in "${WAYS[@]:0:1}"; do
    rm -f -- "$R/m.out" "$R/m.out.go" "$R/m.jp" "$R/m.st"
    ${KT_TIMEOUT:+"$KT_TIMEOUT" 60} "$BASH" "$TMP/m.sh" "$R" </dev/null >"$R/m.log" 2>&1
    r=$?
    SP='' SS=''; read -r SP SS < "$R/m.out" || :
    ok "$way under set -m: a session of its own, the pid the job's" \
        '[[ $r == 0 && -n $SP && $SP == "$SS" && $SP == "$(cat "$R/m.jp")" && $(cat "$R/m.st") == "0 $way" ]]' "rc $r [$SP $SS] [$(cat "$R/m.jp" "$R/m.st" "$R/m.log" 2>&1)]"
done
if (( ! ${#WAYS[@]} )); then kt_test_start "a session of its own"; kt_test_pass "SKIP: ENV no setsid and no perl here"; fi

# (not for a scan, nor tjob.tool: the fake prefix writes down what it is given)
rm -f -- "$R/pfx.log"
__TJ_SES=(setsid "$BIN/pfx" "$R/pfx.log")
mkdir -p -- "$TMP/sc" && : > "$TMP/sc/f"
IT=("$TMP/sc")
tj_new -t
tjob.scan IT; r=$?
tjob.tool "$R/tool.out" true; r+=$?
ok "-t: a scan's batches and tjob.tool run without the prefix" '[[ $r == 00 && ${TJOB_STATUS[0]} == 0 && ! -e $R/pfx.log ]]' "$r ${TJOB_STATUS[*]}"
tj_end

kt_test_section "022: what env is given (the order, and nothing new without -t)"
RENV=$(type -P env)
mkdir -p -- "$TMP/envbin"
{ printf '#!%s\nREAL=%q\n' "$BASH" "$RENV"; printf '%s\n' 'printf "%s\0" "$@" > "$TJ_ENVLOG"; exec "$REAL" "$@"'; } > "$TMP/envbin/env"
chmod +x "$TMP/envbin/env" || exit 1
P0=$PATH SB0=$__TJ_SB
# erun NEW-OPTIONS ADD-OPTIONS SB - a batch of `wd`: G env's words
erun() {
    rm -f -- "$R/env.log" "$R/pfx.log" "$R/w.out"
    __TJ_SB=$3
    tj_new $1
    MARK=${__TJ_JOB[mark]}
    tjob.add $2 -- wd "$R/w.out" 'a b' -x
    TJ_ENVLOG=$R/env.log PATH="$TMP/envbin:$PATH" t_go
    words "$R/env.log"
    tj_end
}
HEAD() { W=("__TJOB=$MARK" LC_ALL=C MSYS=winsymlinks:nativestrict CYGWIN=winsymlinks:nativestrict); }
TAIL=(wd "$R/w.out" 'a b' -x)
if type -P stdbuf >/dev/null; then SBS=(0 1); else SBS=(0); fi
__TJ_SES=(setsid "$BIN/pfx" "$R/pfx.log")
for sb in "${SBS[@]}"; do
    erun "" "" "$sb"
    HEAD; (( sb )) && W+=(stdbuf -oL); W+=("${TAIL[@]}")
    ok "without -t (stdbuf $sb): env's words as before this stage, word for word, though a way is known" \
        '[[ $RC == 0 && ${TJOB_STATUS[0]} == 0 && ! -e $R/pfx.log ]] && same G W' "rc $RC [${G[*]}]"
    erun -t "" "$sb"
    HEAD; W+=("$BIN/pfx" "$R/pfx.log"); (( sb )) && W+=(stdbuf -oL); W+=("${TAIL[@]}")
    ok "with -t (stdbuf $sb): the prefix after env's variables and before stdbuf" '[[ $RC == 0 && ${TJOB_STATUS[0]} == 0 ]] && same G W' "rc $RC [${G[*]}]"
    words "$R/pfx.log"
    W=("__TJOB=$MARK"); (( sb )) && W+=(stdbuf -oL); W+=("${TAIL[@]}")
    ok "… what it is given begins with stdbuf or the tool, __TJOB in its environment" 'same G W' "[${G[*]}]"
done
erun -t -i "${SBS[-1]}"
HEAD; W+=("$BIN/pfx" "$R/pfx.log" "${TAIL[@]}")
ok "with -t, an inner batch: the prefix, no stdbuf" '[[ $RC == 0 ]] && same G W' "rc $RC [${G[*]}]"
__TJ_SES=(perl "$BIN/pfx" "$R/pfx.log"); tj_new -t; tjob.get session; a=$RESULT; tj_end
__TJ_SES=(''); tj_new -t; tjob.get session; b=$RESULT
rm -f -- "$R/pfx.log" "$R/w.out"
tjob.add -- wd "$R/w.out"; t_go
ok "the array says what tjob.get session says: (perl …) perl, ('') none and the tool runs bare" \
    '[[ $a == perl && -z $b && $RC == 0 && -e $R/w.out && ! -e $R/pfx.log ]]' "[$a] [$b] $RC"
tj_end
PATH=$P0 __TJ_SB=$SB0

kt_test_section "022: the words and statuses, as without -t"
ARGS=('a b' '' $'l\nf' '*' -x $'\xd0\xb6\xc3\xa9' '-' ' ')
printf '#!%s\n' "$BASH" > "$BIN/two words" && printf '%s\n' ': > "$TJ_TWO"' >> "$BIN/two words"
printf '#!/no/such/interpreter\n' > "$BIN/badint"
printf '#!%s\n' "$TMP" > "$BIN/dirint"
chmod +x "$BIN/two words" "$BIN/badint" "$BIN/dirint" || exit 1
# odd NEW-OPTIONS - the statuses of: an exit 3, a missing tool, a signal, a missing interpreter, a folder as one
odd() {
    tj_new $1
    jb exit:3
    tjob.add -- tj-no-such-tool
    tjob.add -- "$BASH" -c 'kill -TERM $$; sleep 5'
    tjob.add -i -- badint
    tjob.add -i -- dirint
    t_go
    ST="${TJOB_STATUS[*]}"
    LN=("${TJOB_LINES[@]}") LB=("${TJOB_LINES_BATCH[@]}")
    tj_end
}
__TJ_SES=('')
odd ""
CST=$ST
for way in "${WAYS[@]}"; do
    use "$way"
    for add in "" -i; do
        rm -f -- "$R/w.out"
        tj_new -t
        tjob.add $add -- wd "$R/w.out" "${ARGS[@]}"
        t_go
        words "$R/w.out"
        ok "$way${add:+, $add}: the words arrive as given (blanks, empty, a line feed, *, a leading -, UTF-8), status 0" \
            '[[ $RC == 0 && ${TJOB_STATUS[0]} == 0 && ${#TJOB_LINES[@]} == 0 ]] && same G ARGS' "rc $RC ${TJOB_STATUS[*]} ${#G[@]} [${G[*]}] [${TJOB_LINES[*]-}]"
        tj_end
    done
    rm -f -- "$R/two"
    tj_new -t
    TJ_TWO=$R/two; export TJ_TWO
    tjob.add -i -- "two words"
    t_go
    ok "$way: a tool with a blank in its name and no word after it runs (never through a shell)" '[[ ${TJOB_STATUS[0]} == 0 && -e $R/two && ${#TJOB_LINES[@]} == 0 ]]' "${TJOB_STATUS[*]} [${TJOB_LINES[*]-}]"
    tj_end
    odd -t
    read -r -a s <<< "$ST"
    lines="${LN[*]-}"
    ok "$way: statuses 3, 127 (the message of a missing tool as today), 143, and the interpreter cases as without -t ($CST)" \
        '[[ $ST == "$CST" && ${s[0]} == 3 && ${s[1]} == 127 && ${s[2]} == 143 && ${LN[0]} == "tj-no-such-tool: command not found" ]]' "[$ST] want [$CST] [$lines]"
    a='' b=''
    for (( i = 0; i < ${#LN[@]}; i++ )); do [[ ${LB[i]} == 3 ]] && a+="${LN[i]};"; [[ ${LB[i]} == 4 ]] && b+="${LN[i]};"; done
    ok "$way: a script whose interpreter is missing: status 126 or 127 and a line with the tool's name" \
        '[[ ${s[3]} == 12[67] && $a == *badint* && ${s[4]} == 12[67] && $b == *dirint* ]]' "[${s[3]}] [$a] [${s[4]}] [$b]"
    if [[ $way == perl ]]; then
        ok "perl says why in one line, with the status a shell gives: 127 for what is not there, 126 else" \
            '[[ $a == "badint: "?*";" && $b == "dirint: "?*";" && ${s[3]} == 127 && ${s[4]} == 126 ]]' "[${s[3]}] [$a] [${s[4]}] [$b]"
    fi
done

# -o, -c DIR FD, -p, -q, tjob.live
mkdir -p -- "$T/cd"
: > "$T/cd/here"
hk() { printf 'hook %s\n' "$2" >> "$R/hook.log"; }
# all NEW-OPTIONS - OUT what reached the files and the job's lines
all() {
    rm -f -- "$R/hook.log" "$R/o.out"
    : > "$R/o.out"
    local fd RESULT=''
    tjob.hold "$T/cd"; fd=$RESULT
    tj_new $1
    tj_stage "$T"
    tjob.add -o "$R/o.out" -- "${F[@]}" 'p:out\n'
    tjob.add -c "$T/cd" "$fd" -p hk -q hk -- ls -- ./here
    tjob.add -l hk_l -- "${F[@]}" 'p:one\ntwo\n'
    tjob.live "$RESULT"
    GOT=''
    t_go
    OUT="rc $RC st ${TJOB_STATUS[*]} o [$(cat "$R/o.out")] lines [${TJOB_LINES[*]-}] live [$GOT] hooks [$(cat "$R/hook.log")]"
    tj_end
    exec {fd}<&-
}
hk_l() { GOT+="$1;"; }
__TJ_SES=('')
all ""
COUT=$OUT
for way in "${WAYS[@]}"; do
    use "$way"
    all -t
    ok "$way: -o, -c DIR FD, -p, -q and a live file as without -t" \
        '[[ $OUT == "$COUT" && $OUT == "rc 0 st 0 0 0 o [out] lines [./here] live [one;two;] hooks ["* ]]' "[$OUT] want [$COUT]"
done

kt_test_section "022: a cancel and the watchdog end the whole tree"
# the tree of an archive's tools: env - sh - two in a pipe, the first deaf to TERM
printf 'trap "" TERM\nprintf %%s "$$" > "$1/deaf.pid"\nwhile :; do echo x; sleep 0.2; done\n' > "$TMP/deaf.sh"
printf 'printf %%s "$$" > "$1/loop.pid"\nwhile :; do IFS= read -r l || sleep 0.2; done\n' > "$TMP/loop.sh"
printf 'printf %%s "$$" > "$2/sh.pid"\n"$3" "$1/deaf.sh" "$2" | "$3" "$1/loop.sh" "$2"\n' > "$TMP/tree.sh"
tree() { tjob.add -- env "KFMT_NONCE=$NONCE" sh "$TMP/tree.sh" "$TMP" "$R" "$BASH"; }
alive() {
    local f a=''
    for f in sh deaf loop; do t_pid "$R/$f.pid"; if [[ -z $REPLY ]] || t_alive "$REPLY"; then a+="$f:$REPLY "; fi; done
    REPLY=$a
}
if (( ${#WAYS[@]} )); then use "${WAYS[0]}"; fi
t_clean
tj_new -t
tj_stage "$T"; S=$REPLY
tree
TICK='if [[ -s $R/deaf.pid && -s $R/loop.pid ]]; then tjob.cancel; fi'
t_go
TICK=''
alive; a=$REPLY
j0=${TJOB_STATUS[0]-} sk=${__TJ_JOB[stuck]}
gone=$([[ -e $S ]] || echo yes)
ok "-t: a cancel: env, sh and both of its pipe (one deaf to TERM) all gone when it returns, then the folder; status 137 or 143" \
    '[[ $RC == 1 ]] && { { [[ -z $a && $gone == yes && $j0 == 1[34][37] ]]; } || { [[ $WIN == 1 && -n $sk ]]; }; }' "rc $RC left [$a] stage gone [$gone] status [$j0] stuck [$sk]"
tj_end
t_clear; nz=$REPLY
ok "… nothing left" '[[ -z $nz ]]' "[$nz] $(t_desc $nz)"
t_reap
t_clean
( trap - EXIT; tjob.new -t -m tj; tjob.stage "$T"; printf '%s' "$RESULT" > "$R/stage"; tree; tjob.run ) </dev/null >/dev/null 2>&1 &
bg=$!
for (( i = 0; i < 200; i++ )); do [[ -s $R/deaf.pid && -s $R/loop.pid ]] && break; sleep 0.05; done
{ kill -KILL "$bg"; wait "$bg"; } 2>/dev/null
S=$(cat "$R/stage")
t_gone "$R/sh.pid" "$R/deaf.pid" "$R/loop.pid"; g=$?
for (( i = 0; i < 300; i++ )); do [[ -e $S ]] || break; sleep 0.05; done
t_clear; nz=$REPLY
ok "-t: the caller killed with KILL: the watchdog ends the tree and removes the folder" '[[ -n $S && ! -e $S && $g == 0 && -z $nz ]]' "gone $g [$GONE] left [$nz] stage $([[ -e $S ]] && echo kept)"
t_reap

kt_test_section "022: /dev/tty on a real pseudo-terminal"
# the child of the terminal: a job without -t, one with it, one with -t -i
{
    printf 'export KBOOL_IMAGE=off\nsource %q\nsource %q || exit 1\n' "$TJ_KBOOL" "$TJ_UNIT"
    cat <<'EOF'
tty='{ exec 9<>/dev/tty; } 2>/dev/null && echo yes || echo no'
out=''
( eval "$tty" ) > "$1/tty.self"
for o in "" -t "-t -i"; do
    n=${o% -i} i=''
    [[ $o == *-i ]] && i=-i
    tjob.new $n -m tj
    tjob.add $i -- "$BASH" -c "$tty"
    tjob.run
    out+="[$o] ${TJOB_STATUS[0]} ${TJOB_LINES[*]-}; "
    tjob.end
done
tjob.get session
printf '%s%s' "$out" "$RESULT" > "$1/tty.out"
: > "$1/tty.done"
EOF
} > "$TMP/tty.sh"
# (a pseudo-terminal of a Cygwin-type runtime without script(1), Git-bash: /dev/ptmx, the slave that appeared,
# opened by the leader of a new session; bounded by its own alarm)
cat > "$TMP/pty.pl" <<'EOF'
use strict; use POSIX (); use Fcntl;
my %was = map { $_ => 1 } glob '/dev/pty*';
sysopen(my $m, '/dev/ptmx', O_RDWR | O_NOCTTY) or die "ptmx: $!";
my ($s) = grep { !$was{$_} } glob '/dev/pty*';
$s or die "no slave found";
my $pid = fork; defined $pid or die;
if (!$pid) {
    close $m; POSIX::setsid();
    sysopen(my $t, $s, O_RDWR) or die "$s: $!";
    POSIX::dup2(fileno($t), $_) for 0, 1, 2;
    close $t; exec @ARGV; exit 126;
}
$SIG{ALRM} = sub { kill KILL => $pid; exit 99 }; alarm 45;
my $done = 0;
while (1) {
    my $r = ''; vec($r, fileno($m), 1) = 1;
    if (select($r, undef, undef, 0.3)) { my $n = sysread($m, my $b, 4096); last unless $n; syswrite(STDOUT, $b); next }
    last if $done;
    $done = 1 if waitpid($pid, POSIX::WNOHANG()) == $pid;
}
EOF
# (the input of script stays open while the child runs: at its end script would end the child)
held() { local i; for (( i = 0; i < 600; i++ )); do [[ -e $R/tty.done ]] && return 0; sleep 0.05; done; }
PTY=''
rm -f -- "$R/tty.out" "$R/tty.done" "$R/tty.self"
if (( WIN )); then sc=${BASH%/*}/script; [[ -x $sc ]] || sc=''; else sc=$(type -P script) || sc=''; fi
if [[ -n $sc ]] && [[ $("$sc" --version </dev/null 2>&1) == *util-linux* ]]; then
    PTY="script (util-linux)"
    held | SHELL=$BASH ${KT_TIMEOUT:+"$KT_TIMEOUT" 60} "$sc" -qec "'$BASH' '$TMP/tty.sh' '$R'" /dev/null >"$R/tty.log" 2>&1
elif [[ -n $sc && ( $OSTYPE == darwin* || $OSTYPE == freebsd* ) ]]; then
    PTY="script (BSD)"
    held | SHELL=$BASH ${KT_TIMEOUT:+"$KT_TIMEOUT" 60} "$sc" -q /dev/null "$BASH" "$TMP/tty.sh" "$R" >"$R/tty.log" 2>&1
elif (( WIN )) && [[ -c /dev/ptmx && -x ${BASH%/*}/perl ]]; then
    PTY="perl over /dev/ptmx"
    ${KT_TIMEOUT:+"$KT_TIMEOUT" 60} "${BASH%/*}/perl" "$TMP/pty.pl" "$BASH" "$TMP/tty.sh" "$R" </dev/null >"$R/tty.log" 2>&1
fi
kt_test_start "a tool that opens /dev/tty fails with -t (with -i too); without -t it succeeds${PTY:+ (the terminal: $PTY)}"
way=${WAYS[0]-}
if [[ -z $PTY ]]; then kt_test_pass "SKIP: ENV no pseudo-terminal to be had here (no script, no perl over /dev/ptmx)"
elif [[ -z $way ]]; then kt_test_pass "SKIP: ENV no setsid and no perl here"
else
    a=$(cat "$R/tty.out" 2>/dev/null) s=$(cat "$R/tty.self" 2>/dev/null)
    if [[ $s == yes && $a == "[] 0 yes; [-t] 0 no; [-t -i] 0 no; $way" ]]; then kt_test_pass "$a"
    else kt_test_fail "[$a] the child's own [$s] $(head -c 600 "$R/tty.log")"; fi
fi

tj_nostage
tj_untouched
