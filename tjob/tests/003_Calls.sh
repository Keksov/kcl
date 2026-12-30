#!/usr/bin/env bash
# Calls - every public call of tjob, row by row of README.md's table: its status, its
# answer in RESULT ('' when it has none to give), and what it leaves alone: REPLY always,
# RESULT too when the call has nothing to say; nothing is ever printed. FM_TJOB_FILE=FILE:
# that copy of the unit.

KTESTS_LIB_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../../../ktests" && pwd)"
source "$KTESTS_LIB_DIR/ktest.sh"

kt_test_init "Calls" "$(dirname "$0")" "$@"

if [[ -n ${FM_TJOB_FILE-} ]]; then source "$(cd "$(dirname "${BASH_SOURCE[0]}")/../../.." && pwd)/kbool.sh"; fi
source "${FM_TJOB_FILE:-"$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)/tjob.sh"}"
TMP="$(cd "$(kt_fixture_tmpdir)" && pwd)"
: "${TMP:?no folder of its own}"
OUT=$TMP/out
bad='' NOW=''

# row RC RESULT CALL… - the call made with a word in RESULT and one in REPLY: its status, what
# RESULT is then (`=` as it was; `~GLOB` like that; else the text), REPLY as it was, no output.
# What is not so goes to `bad`; GOT is RESULT; NOW the call while it runs (an error in an
# arithmetic expansion unwinds to the top level, past this function)
row() {
    local want_rc=$1 want=$2 rc=0
    shift 2
    RESULT='r before' REPLY='p before' NOW=${NOW:-$*}
    "$@" > "$OUT" 2>&1 || rc=$?
    if [[ $NOW == "$*" ]]; then NOW=''; fi
    GOT=$RESULT
    if [[ $rc != "$want_rc" ]]; then bad+=" {$*: rc $rc, not $want_rc}"; fi
    case $want in
        =) if [[ $GOT != 'r before' ]]; then bad+=" {$*: RESULT [$GOT], not kept}"; fi ;;
        '~'*) if [[ $GOT != ${want#\~} ]]; then bad+=" {$*: RESULT [$GOT], not ${want#\~}}"; fi ;;
        *) if [[ $GOT != "$want" ]]; then bad+=" {$*: RESULT [$GOT], not [$want]}"; fi ;;
    esac
    if [[ $REPLY != 'p before' ]]; then bad+=" {$*: REPLY [$REPLY], not kept}"; fi
    if [[ -s $OUT ]]; then bad+=" {$*: printed [$(<"$OUT")]}"; fi
}
# done_ TITLE - the rows since the last one
done_() {
    if [[ -n $NOW ]]; then bad+=" {$NOW: did not return}"; fi
    kt_test_start "$1"; if [[ -z $bad ]]; then kt_test_pass ok; else kt_test_fail "$bad"; fi
    bad='' NOW=''
}

mkdir -p -- "$TMP/dst" "$TMP/src/d/e" "$TMP/other"
printf 12345 > "$TMP/src/d/f"
: > "$TMP/plain"

# ---- with no job yet, then after tjob.end ---------------------------------------------
idle() {   # COUNT WHY: the number of batches of the last job, the word of its end
    local s
    s=$(declare -p __TJ_JOB)
    row 1 = tjob.isOpen
    row 1 = tjob.isReady
    row 1 = tjob.isRunning
    row 1 = tjob.isCancelled
    row 0 = tjob.cancel
    row 0 = tjob.poll
    row 0 = tjob.poll 1
    row 0 = tjob.guard 0.05
    row 0 = tjob.guard
    row 0 = tjob.progress 1 2
    row 0 = tjob.progressBase
    row 0 = tjob.end
    if [[ $(declare -p __TJ_JOB) != "$s" ]]; then bad+=" {a call that does nothing changed $(declare -p __TJ_JOB)}"; fi
    row 3 '' tjob.run
    row 1 '' tjob.silent
    row 0 "$1" tjob.count
    row 0 "$2" tjob.get why
    row 0 idle tjob.get state
    row 0 '' tjob.get stage
    row 1 '' tjob.stage "$TMP/dst"
    row 0 busy tjob.get why
    row 1 '' tjob.folder
    row 1 '' tjob.sink
    row 2 '' tjob.add -- true
    row 2 '' tjob.workAdd idle
    row 2 '' tjob.batches NONE NONE NONE
    row 3 '' tjob.scan NONE
    row 2 = tjob.live 0
    row 2 = tjob.keep
    row 2 = tjob.moved "$TMP/dst"
    row 2 = tjob.onWait idle
    row 2 = tjob.onRemove idle
    row 1 = tjob.isStage "$TMP/dst"
    row 0 = tjob.state ST
    row 0 1 tjob.split ONE
    row 0 = tjob.tool "$TMP/tool" true
}
declare -a NONE=() ONE=(x)
declare -A ST=()
idle 0 ''
done_ "no job yet: every call returns; nothing is done, nothing said, no job there after it"
tjob.new; r=$?
tjob.end
kt_test_start "… and the next tjob.new is not told that a job is open"
if [[ $r == 0 ]]; then kt_test_pass ok; else kt_test_fail "rc $r"; fi
tjob.new; tjob.add -- true; tjob.run; tjob.end
idle 1 ''
done_ "after tjob.end: the same; the results of the last job stay"

for u in -u +u; do
    kt_test_start "the same calls with no job in a shell under set ${u/+u/+u (and -e)}: none ends it"
    out=$(bash -c "
source '$(cd "$(dirname "${BASH_SOURCE[0]}")/../../.." && pwd)/kbool.sh'
source '${FM_TJOB_FILE:-"$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)/tjob.sh"}'
set -e $u
f() { return 1; }
declare -a E=()
declare -A A=()
for i in 1 2; do
    for c in isOpen isReady isRunning isCancelled cancel poll 'poll 1' 'progress 1 2' progressBase end run silent count 'get why' 'get state' \\
        'stage /' folder sink 'add -- true' 'workAdd f' 'batches E E E' 'scan E' 'live 0' keep 'moved /' 'onWait f' 'onRemove f' 'isStage /' 'state A' \\
        'split E' 'work f' findPrints heldTells 'held / 0' 'heldPath / /' 'heldAt 0' 'heldRef 0' 'heldNum x' 'isHere 0' hold isStage held heldPath \\
        heldAt heldRef heldNum isHere get state scan split batches add workAdd live moved stage tool progress; do
        tjob.\$c || :
    done
    if (( i == 1 )); then tjob.new; tjob.add -- true; tjob.run; tjob.end; fi
done
printf OK" 2>&1 </dev/null)
    if [[ $out == OK ]]; then kt_test_pass ok; else kt_test_fail "[$out]"; fi
done

# ---- a job, call by call ----------------------------------------------------------------
work() { tjob.progress "+1" 3; REPLY=work RESULT=work; return 1; }
row 0 = tjob.new
row 1 '' tjob.new
row 2 '' tjob.new -x
row 0 = tjob.isOpen
row 0 = tjob.isReady
row 0 new tjob.get state
row 0 0 tjob.get fail
row 0 '' tjob.get why
row 2 '' tjob.get nothing
row 2 '' tjob.get
done_ "tjob.new: 0, RESULT kept; 1 a job is open; 2 another word; the job is there"

row 1 '' tjob.stage "$TMP/no such"
row 0 notdir tjob.get why
row 1 '' tjob.stage "$TMP/plain"
row 0 notdir tjob.get why
row 0 "~$TMP/dst/.kcl-job-$BASHPID-*" tjob.stage "$TMP/dst"
S=$GOT
row 0 '' tjob.get why
row 0 "$S" tjob.get stage
row 1 '' tjob.stage "$TMP/dst"
row 0 busy tjob.get why
row 0 = tjob.isStage "$S"
row 1 = tjob.isStage "$TMP/dst"
row 0 "~$S/.kcl-mf-$BASHPID-*" tjob.folder
F=$GOT
row 0 "$F" tjob.folder
row 0 "$F" tjob.get mfd
row 0 "~$F/m-*" tjob.sink
if [[ ! -f $GOT || -s $GOT ]]; then bad+=" {the sink [$GOT] is no empty file}"; fi
done_ "tjob.stage: the staging folder; 1 with nothing in RESULT, the word by tjob.get why (notdir, busy; none after one that worked); folder and sink their paths"

kt_test_start "… why is mkdir where the folder cannot be made"
( mkdir() { return 1; }; tjob.end; tjob.new; tjob.stage "$TMP/other"; r=$?; [[ $r == 1 && -z $RESULT ]] && tjob.get why && [[ $RESULT == mkdir ]] ) </dev/null > "$OUT" 2>&1; r=$?
S2=$S
# (that subshell has ended the job for itself: its staging folder is gone)
tjob.end
if [[ $r == 0 && ! -s $OUT && ! -e $S2 && -z $(ls -A -- "$TMP/other") ]]; then kt_test_pass ok; else kt_test_fail "rc $r [$(<"$OUT")] left [$(ls -A -- "$TMP/other")]"; fi

tjob.new
row 0 0 tjob.add -- true
row 0 1 tjob.add -w 3 -- sh -c 'exit 3'
row 0 2 tjob.workAdd work
row 0 3 tjob.count
A1=(printf '%s\n') P1=() IT=("a b" c)
row 0 3 tjob.batches A1 P1 IT
row 0 4 tjob.batches A1 P1 NONE
row 0 4 tjob.count
row 0 = tjob.live 1
row 1 = tjob.isReady
row 0 1 tjob.run
row 0 = tjob.isReady
row 2 = tjob.live 1
row 0 1 tjob.get fail
row 0 done tjob.get state
if [[ "${TJOB_STATUS[*]}" != '0 3 0 0' || "${TJOB_LINES[*]}" != 'a b c' ]]; then bad+=" {statuses [${TJOB_STATUS[*]}] lines [${TJOB_LINES[*]}]}"; fi
row 0 '~[0-9]*' tjob.silent
row 0 = tjob.guard .5
row 0 = tjob.guard
row 0 = tjob.state ST
row 0 = tjob.progressBase
row 0 = tjob.poll 0
row 0 1 tjob.run
row 0 = tjob.end
done_ "tjob.add, workAdd, batches: the number of the (first) batch, with no item the next one's; count, run (how many failed; again with nothing new to run: the same), state, silent"

tjob.new -s
tjob.add -- sh -c 'exit 1'
tjob.add -- true
row 2 '' tjob.run
row 0 1 tjob.get fail
row 0 stop tjob.get state
row 0 = tjob.end
row 0 1 tjob.get fail
done_ "tjob.run of a job with -s that stopped: rc 2, RESULT '', the number by tjob.get fail"

drive() { tjob.poll 0; tjob.cancel; RESULT=drive REPLY=drive; }
tjob.new
row 0 = tjob.onWait drive
row 0 = tjob.onRemove drive
row 0 = tjob.keep 0
tjob.add -- sleep 60
row 1 '' tjob.run
row 0 = tjob.isCancelled
row 1 '' tjob.run
row 2 '' tjob.add -- true
row 1 '' tjob.stage "$TMP/dst"
row 0 = tjob.cancel
row 0 = tjob.end
done_ "a cancelled job: tjob.run rc 1, RESULT ''; the calls of the function that drives the polls change neither variable for who runs the job"

# ---- the end that fails: the word -------------------------------------------------------
rm() { :; }
tjob.new; tjob.stage "$TMP/dst"; S=$RESULT
row 1 '' tjob.end
unset -f rm
row 0 kept tjob.get why
row 1 = tjob.isOpen
if [[ $S != "$TMP/dst/.kcl-job-"* || ! -d $S ]]; then bad+=" {the folder [$S]}"; else command rm -rf -- "$S"; fi
tjob.new; tjob.stage "$TMP/dst"; S=$RESULT
rmdir -- "$S"; : > "$S"
row 1 '' tjob.end
row 0 refused tjob.get why
if [[ ! -f $S ]]; then bad+=" {a file in the folder's place was removed}"; fi
command rm -f -- "$S"
tjob.new
row 0 '' tjob.get why
eval "t_$(declare -f tjob._kill)"
# (a seam: the kill says that another process of the tree is still alive: a sleep of ours,
# which the watchdog then kills, and removes the folder)
sleep 60 & V=$!
tjob._kill() { t_tjob._kill "$@"; REPLY=$V; return 1; }
tjob.stage "$TMP/dst"; S=$RESULT
tjob.onWait drive
tjob.add -- sleep 60
row 1 '' tjob.run
eval "$(declare -f t_tjob._kill | sed '1s/t_//')"
unset -f t_tjob._kill
row 1 '' tjob.end
row 0 stuck tjob.get why
{ wait "$V"; } 2>/dev/null
# (it removes the folder after the kill: up to 10 s for a loaded machine)
e=$(( ${EPOCHREALTIME//[!0123456789]/} + 10000000 ))
while [[ -e $S ]] && (( ${EPOCHREALTIME//[!0123456789]/} < e )); do sleep 0.05; done
if [[ -e $S ]]; then bad+=" {the watchdog left [$S]}"; fi
tjob.new
row 0 '' tjob.get why
row 0 = tjob.end
done_ "tjob.end that leaves the folder: rc 1, RESULT '', the word by tjob.get why (kept, refused, stuck), '' again from the next job on"

# ---- scan, split ----------------------------------------------------------------------
IT=("$TMP/src/d" "$TMP/src/not there")
tjob.new
row 0 0 tjob.scan IT "$TMP/src"
if [[ "${TJOB_ENTRIES[*]}" != '3 0' ]]; then bad+=" {entries [${TJOB_ENTRIES[*]}]}"; fi
row 0 3 tjob.get ents
row 0 0 tjob.scan NONE
r=0; find / -maxdepth 0 -printf '' </dev/null >/dev/null 2>&1 || r=1
row "$r" = tjob.findPrints
mkdir -p -- "$TMP/bin"
printf '#!/bin/sh\necho "find: no" >&2\nexit 7\n' > "$TMP/bin/find"; chmod +x "$TMP/bin/find"
P0=$PATH; PATH=$TMP/bin:$PATH; hash -r
row 0 7 tjob.scan IT "$TMP/src"
PATH=$P0; hash -r
tjob.end
row 3 '' tjob.scan IT
IT=(a b c d e)
row 0 3 tjob.split IT 2
if [[ "${TJOB_SPLIT[*]}" != '0 2 4 5' ]]; then bad+=" {split [${TJOB_SPLIT[*]}]}"; fi
row 0 1 tjob.split IT '' ''
row 0 0 tjob.split NONE
done_ "tjob.scan: the first failed find's status, or 0; tjob.split: the number of batches"

# ---- work -----------------------------------------------------------------------------
row 0 = tjob.work work
tjob.new
row 0 = tjob.work work
tjob.end
wc() { tjob.cancel; RESULT=wc REPLY=wc; return 1; }
tjob.new
row 1 = tjob.work wc
row 0 = tjob.end
done_ "tjob.work: neither variable changed, whatever the function does to them; 1 cancelled"

# ---- held folders -----------------------------------------------------------------------
held() {
    row 0 '~[0-9]*' tjob.hold "$TMP/src"
    H=$GOT
    row 1 '' tjob.hold "$TMP/no such"
    row 2 '' tjob.hold
    row 0 = tjob.held "$TMP/src" "$H"
    row 1 = tjob.held "$TMP/dst" "$H"
    row 0 "$__TJ_FDP/$H" tjob.heldRef "$H"
    R=$GOT
    row 0 "$H" tjob.heldNum "$R"
    row 1 '' tjob.heldNum "$TMP/src"
    row 1 '' tjob.heldNum
    row 0 = tjob.heldPath "$TMP/src" "$R"
    row 1 = tjob.heldPath "$TMP/dst" "$R"
    row 0 = tjob.heldPath "$TMP/src" "$TMP/src"
    row 0 '~/?*' tjob.heldAt "$H"
    if ! [[ $TMP/src -ef $GOT ]]; then bad+=" {heldAt [$GOT]}"; fi
    cd -- "$TMP/src" && row 0 = tjob.isHere "$H"
    cd -- "$TMP/dst" && row 1 = tjob.isHere "$H"
    cd -- "$TMP" || exit
    exec {H}<&-
}
held
tjob.heldTells; r=$?
row "$r" = tjob.heldTells
done_ "the calls of the held folders: hold, heldAt, heldRef, heldNum their values; held, heldPath, isHere, heldTells the status alone"
FDP0=$__TJ_FDP
__TJ_FDP=$TMP/nofd __TJ_FD=''
row 1 = tjob.heldTells
row 0 '~[0-9]*' tjob.hold "$TMP/src"; H=$GOT
row 0 = tjob.held "$TMP/src" "$H"
row 1 = tjob.held "$TMP/dst" "$H"
row 0 '~/?*' tjob.heldAt "$H"
row 1 '' tjob.hold "$TMP/plain"
exec {H}<&-
unset "__TJ_HP[$H]"
__TJ_FDP=$FDP0 __TJ_FD=''
done_ "… and where the fd paths name no folder (macOS; here a folder that is not there): the physical path is kept"

row 0 = tjob.tool "$OUT.t" sh -c 'echo hello; echo there >&2; exit 0'
row 5 = tjob.tool "$OUT.t2" sh -c 'exit 5'
if [[ $(<"$OUT.t") != $'hello\nthere' ]]; then bad+=" {the tool's output [$(<"$OUT.t")]}"; fi
done_ "tjob.tool: the tool's status, its output in the file"

kt_test_start "nothing is left in the target folders"
left=$(ls -A -- "$TMP/dst"; ls -A -- "$TMP/other")
if [[ -z $left ]]; then kt_test_pass ok; else kt_test_fail "$left"; fi
