#!/usr/bin/env bash
# Malformed - a call that cannot mean anything: rc 2, RESULT '' (kept by a call that has
# nothing to say), REPLY kept, nothing printed and nothing changed; a path that is not
# absolute where the runner holds or removes by it; and names that are odd but data:
# with LF, CR, `*`, spaces, a leading `-`, bytes that are no UTF-8. FM_TJOB_FILE=FILE: that
# copy of the unit.

KTESTS_LIB_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../../../ktests" && pwd)"
source "$KTESTS_LIB_DIR/ktest.sh"

kt_test_init "Malformed" "$(dirname "$0")" "$@"

KBOOL="$(cd "$(dirname "${BASH_SOURCE[0]}")/../../.." && pwd)/kbool.sh"
UNIT=${FM_TJOB_FILE:-"$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)/tjob.sh"}
source "$KBOOL"
source "$UNIT"
TMP="$(cd "$(kt_fixture_tmpdir)" && pwd)"
: "${TMP:?no folder of its own}"
OUT=$TMP/out
bad='' NOW=''

# snap - SNAP: all the unit's own state, as text (no fork: it is asked for at every call here)
mapfile -t VARS < <(compgen -v | LC_ALL=C grep -E '^(__TJ_|TJOB_)')
snap() { declare -p "${VARS[@]}" > "$TMP/snap"; IFS= read -r -d '' SNAP < "$TMP/snap" || :; }
# no RC KEEP CALL… - the malformed CALL: its status, RESULT ('' or, KEEP 1, as it was), REPLY, no
# output, the unit's state as before it. NOW the call while it runs: an error in an arithmetic
# expansion unwinds to the top level, past this function
no() {
    local want_rc=$1 want='' rc=0 s0
    if (( $2 )); then want='r before'; fi
    shift 2
    snap; s0=$SNAP
    RESULT='r before' REPLY='p before' NOW=${NOW:-$*}
    "$@" > "$OUT" 2>&1 || rc=$?
    if [[ $NOW == "$*" ]]; then NOW=''; fi
    if [[ $rc != "$want_rc" || $RESULT != "$want" || $REPLY != 'p before' || -s $OUT ]]; then bad+=" {$*: rc $rc RESULT [$RESULT] REPLY [$REPLY] printed [$(<"$OUT")]}"; fi
    snap
    if [[ $SNAP != "$s0" ]]; then bad+=" {$*: changed: $(diff <(printf %s "$s0") <(printf %s "$SNAP") | head -4)}"; fi
}
done_() {
    if [[ -n $NOW ]]; then bad+=" {$NOW: did not return}"; fi
    kt_test_start "$1"; if [[ -z $bad ]]; then kt_test_pass ok; else kt_test_fail "$bad"; fi
    bad='' NOW=''
}

mkdir -p -- "$TMP/dst" "$TMP/w/dst" "$TMP/src"
: > "$TMP/src/f"
f() { return 0; }
# (what the runner asks once a session, asked now)
tjob.heldTells || :
tjob.findPrints || :

# ---- arrays by name -------------------------------------------------------------------
declare -a E=() L=(echo /x) HOLE=([0]=/a [2]=/b) TAIL=([1]=/a)
declare -A AA=() AK=([k]=v) RO=([k]=v) ROE=()
declare -r RO ROE
declare -i num=0
str=text empty=''
unset nothere
__tjmine=(/a) __TJ_mine=(/a) TJOB_mine=(/a) __kkmine=(/a)
declare -A __tjassoc=([k]=v)
BADARR=('' nothere str empty num AA AK HOLE TAIL 1x 'a b' 'L[0]' '-x' 'x;y' $'a\nb' __tjmine __TJ_mine TJOB_mine __kkmine __tj_a __tj_k __tjj_k __TJ_A __TJ_O TJOB_SPLIT RESULT REPLY IFS)
tjob.new; tjob.add -- true; tjob.run
TJOB_SPLIT=(7 8)
for a in "${BADARR[@]}"; do no 2 0 tjob.split "$a"; done
no 2 0 tjob.split
no 2 0 tjob.split L x
no 2 0 tjob.split L 1 -1
no 2 0 tjob.split L 1234567890123456789
done_ "tjob.split: no name, no such array, an associative one, one with a hole, one of the unit's names, a limit that is no number"
for a in "${BADARR[@]}"; do
    no 2 0 tjob.batches L E "$a"
    if [[ $a != HOLE && $a != TAIL ]]; then no 2 0 tjob.batches "$a" E L; no 2 0 tjob.batches L "$a" L; fi
done
no 2 0 tjob.batches
no 2 0 tjob.batches L E
no 2 0 tjob.batches L E L more
OPT=(-rf) EQ=(a=b) MIX=(echo -n) NUL=('')
for a in OPT EQ NUL; do no 2 0 tjob.batches "$a" E L; no 2 0 tjob.batches E E "$a"; done
__TJ_MN=1; no 2 0 tjob.batches E E MIX; __TJ_MN=200
done_ "tjob.batches: the same of each of its three arrays, a word no tool can have; checked before the first batch is added (TJOB_SPLIT too as it was)"
for a in "${BADARR[@]}"; do no 2 0 tjob.scan "$a"; done
REL=(/a b) DOT=(./a) DASH=(-delete) NONE=('')
for a in REL DOT DASH NONE; do no 2 0 tjob.scan "$a"; done
no 2 0 tjob.scan
no 2 0 tjob.scan -d 3 E
no 2 0 tjob.scan -d
no 2 0 tjob.scan -d 1
done_ "tjob.scan: the same, a path that is not absolute, another HOW"
for a in '' nothere str empty num E L 1x 'a b' 'AK[k]' __tjassoc __tj_js __TJ_JOB __TJ_HP RESULT REPLY RO ROE; do no 2 1 tjob.state "$a"; done
no 2 1 tjob.state
done_ "tjob.state: no associative array that can be written, or one of the unit's names"
kt_test_start "… RESULT and REPLY neither, when they are arrays"
r=$(unset RESULT REPLY; RESULT=(/a /b) REPLY=(/a /b); tjob.split REPLY; printf '%s ' "$?"; RESULT=(/a /b); tjob.split RESULT; printf '%s ' "$?"
    unset RESULT REPLY; declare -A RESULT=([a]=1) REPLY=([a]=1); tjob.state RESULT; printf '%s ' "$?"; tjob.state REPLY; printf '%s %s' "$?" "${RESULT[*]}${REPLY[*]}")
if [[ $r == '2 2 2 2 11' ]]; then kt_test_pass ok; else kt_test_fail "[$r]"; fi
shopt -s nocasematch
no 2 0 tjob.split AK
no 2 1 tjob.state L
shopt -u nocasematch
done_ "… the kind of an array is told under a caller's nocasematch too"
if [[ ${nothere+x}${AA[*]-} != '' || ${#E[@]} != 0 || $empty != '' || ${RO[*]} != v ]]; then bad=' {a variable of the caller was changed}'; fi
done_ "none of the caller's variables was changed by the asking"
tjob.end

# ---- the words of the other calls ------------------------------------------------------
no 2 0 tjob.new -x
no 2 0 tjob.new x
no 2 0 tjob.new -s x
tjob.new
for a in x -1 1x '' 1234567890123456789 ' 1' '1 ' 0x10; do no 2 0 tjob.add -w "$a" -- true; done
exec {h}< "$TMP/src/f"
exec {d}< "$TMP/dst"
for a in '' x -1 987 "$h" "0$d" "$d " 1234567890123456789; do no 2 0 tjob.add -c "$TMP/dst" "$a" -- true; done
no 2 0 tjob.add -c '' "$d" -- true
no 2 0 tjob.add -c "$TMP/dst"
no 2 0 tjob.add -c
exec {h}<&-
no 2 0 tjob.add -c "$TMP/dst" "$h" -- true
for a in '' out ./out ../out -; do no 2 0 tjob.add -o "$a" -- true; done
for a in -l -P -p -q; do no 2 0 tjob.add $a; no 2 0 tjob.add $a '' -- true; no 2 0 tjob.add $a no.such.function -- true; done
no 2 0 tjob.add -q f -- true
for a in '' -x a=b =; do no 2 0 tjob.add -- "$a"; done
no 2 0 tjob.add
no 2 0 tjob.add --
no 2 0 tjob.add -w 2
tjob.add -w 999999999999999999 -- true
for a in 1 2 3 4 5 6 7 8; do tjob.add -w 999999999999999999 -- true; done
no 2 0 tjob.add -w 999999999999999999 -- true
no 2 0 tjob.workAdd
no 2 0 tjob.workAdd no.such.function
done_ "tjob.add, workAdd: a weight, an fd (none, closed, a file's), a DIR, a FILE, a FUNC, a TOOL that cannot be; a sum of weights past a number"
for a in 9 10 -1 x '' 1234567890123456789; do no 2 1 tjob.live "$a"; done
for a in 2 '' x 00; do no 2 1 tjob.poll "$a"; no 2 1 tjob.keep "$a"; done
for a in "" x . -1 1x 1.2.3 "1 2" 1e3 1234567890; do no 2 1 tjob.guard "$a"; done
for a in x -1 '' + 1x +-1 1234567890123456789; do no 2 1 tjob.progress "$a"; no 2 1 tjob.progress 1 "$a"; done
no 2 1 tjob.progress
no 2 1 tjob.onWait no.such.function
no 2 1 tjob.onRemove no.such.function
no 2 1 tjob.work no.such.function
no 2 1 tjob.work
for a in stage' 'why STAGE st wfd ' ' ''; do no 2 0 tjob.get "$a"; done
for a in '' x -1 1x; do no 2 0 tjob.heldAt "$a"; no 2 0 tjob.heldRef "$a"; no 2 1 tjob.held "$TMP/dst" "$a"; no 2 1 tjob.isHere "$a"; done
for a in '' "$__TJ_FDP" "$__TJ_FDP/" "$__TJ_FDP/x" "$TMP/dst"; do no 1 0 tjob.heldNum "$a"; done
no 2 1 tjob.tool
no 2 1 tjob.tool "$TMP/o"
no 2 1 tjob.tool '' true
no 2 1 tjob.tool "$TMP/o" a=b
no 2 1 tjob.tool "$TMP/o" -x
if [[ -e $TMP/o ]]; then bad+=" {tjob.tool made its file}"; fi
done_ "live, poll, keep, progress, onWait, onRemove, work, get, the held folders, tool: a word that cannot be"
tjob.end
exec {d}<&-

# ---- paths that are not absolute -------------------------------------------------------
cd -- "$TMP/w" || exit
tjob.new
for a in dst ./dst . .. ../dst '' -; do no 2 0 tjob.stage "$a"; done
tjob.stage "$TMP/dst"; S=$RESULT
for a in dst . ../dst '' -; do no 2 1 tjob.moved "$a"; done
done_ "tjob.stage, moved: a path that is not absolute"
kt_test_start "a cd between tjob.stage and tjob.end: the staging folder is removed, a folder of the same name where the shell is now stays"
D=$TMP/w/dst/${S##*/}
mkdir -- "$D"; : > "$D/theirs"
cd -- "$TMP/src" || exit
tjob.add -- true; tjob.run; r=$RESULT
cd -- "$TMP/w" || exit
tjob.end; r+=" $?"
if [[ $r == '0 0' && -n $S && ! -e $S && -f $D/theirs ]]; then kt_test_pass ok; else kt_test_fail "rc $r S [$S] $(ls -A -- "$TMP/dst" "$D" 2>&1)"; fi
rm -rf -- "${D:?}"

# later FILE-TEST… - rc 0 once the test holds, 20 s at most
later() { local n; for (( n = 0; n < 200; n++ )); do if "$@"; then return 0; fi; sleep 0.1; done; return 1; }
gone() { [[ ! -e $1 && ! -L $1 ]]; }
kt_test_start "the shell killed after a cd: the watchdog removes the staging folder it was told of, and nothing of that name elsewhere"
{ bash -c "
source '$KBOOL'
source '$UNIT'
cd -- '$TMP/dst' || exit
tjob.new || exit
tjob.stage \"\$PWD\" || exit
s=\$RESULT
cd -- '$TMP/w/dst' || exit
mkdir -- \"\${s##*/}\" || exit
: > \"\${s##*/}/theirs\"
printf '%s\n' \"\$s\" > '$TMP/s'
kill -KILL \$\$" </dev/null >"$OUT" 2>&1; } 2>/dev/null
S=$(<"$TMP/s")
if [[ $S == "$TMP/dst/.kcl-job-"* ]] && later gone "$S" && sleep 0.5 && [[ -f $TMP/w/dst/${S##*/}/theirs && -z $(ls -A -- "$TMP/dst") ]]; then kt_test_pass ok
else kt_test_fail "S [$S] [$(<"$OUT")] $(ls -AR -- "$TMP/dst" "$TMP/w" 2>&1)"; fi
cd -- "$TMP" || exit

# ---- odd names are data ----------------------------------------------------------------
NAMES=($'l\nf' '-rf' '*' ' a  b ' $'c\rr' $'cr\r' $'no\xffutf' "q'\"\$x\`")
mkdir -- "$TMP/odd" "$TMP/odd/keep"
: > "$TMP/odd/keep/k"
ODD=()
for n in "${NAMES[@]}"; do if mkdir -- "$TMP/odd/$n" 2>/dev/null && [[ -d $TMP/odd/$n ]]; then ODD+=("$n"); fi; done
kt_test_start "odd names could be made here"
if (( ${#ODD[@]} >= 4 )); then kt_test_pass "${#ODD[@]} of ${#NAMES[@]}"; else kt_test_fail "${#ODD[@]} of ${#NAMES[@]}"; fi

for n in ${ODD[@]+"${ODD[@]}"}; do
    p=$TMP/odd/$n
    tjob.new; tjob.stage "$p" || bad+=" {stage ${n@Q}: rc $?}"
    S=$RESULT
    if [[ $S != "$p/.kcl-job-"* || ! -d $S ]]; then bad+=" {stage ${n@Q}: [${S@Q}]}"; fi
    tjob.add -- mkdir -- "$S/x"; tjob.run
    if [[ ! -d $S/x ]]; then bad+=" {stage ${n@Q}: the tool did not get the path}"; fi
    tjob.sink || bad+=" {sink ${n@Q}}"; o=$RESULT
    tjob.add -o "$o" -- printf 'out\n'; b=$RESULT; tjob.run
    if [[ ${TJOB_STATUS[b]} != 0 || $(<"$o") != out ]]; then bad+=" {sink ${n@Q}: status ${TJOB_STATUS[b]}}"; fi
    tjob.end || bad+=" {end ${n@Q}}"
    if [[ -n $(ls -A -- "$p") ]]; then bad+=" {left in ${n@Q}}"; fi
done
done_ "tjob.stage in a folder with an odd name, and tjob.sink there: made, used, removed; nothing else"

SC=()
for n in ${ODD[@]+"${ODD[@]}"}; do : > "$TMP/odd/$n/one"; SC+=("$TMP/odd/$n"); done
tjob.new; tjob.scan SC "$TMP/odd"; r="$? $RESULT"; tjob.end
kt_test_start "tjob.scan of folders with odd names: each its two entries"
want=''; for n in ${ODD[@]+"${ODD[@]}"}; do want+='2 '; done
tjob.findPrints; pf=$?
if [[ $r == '0 0' && ( ${TJOB_ENTRIES[*]} == "${want% }" || $pf != 0 ) ]]; then kt_test_pass ok; else kt_test_fail "rc $r [${TJOB_ENTRIES[*]}] want [$want] lines [${TJOB_LINES[*]}]"; fi

for n in ${ODD[@]+"${ODD[@]}"}; do
    p=$TMP/odd/$n
    tjob.hold "$p" || bad+=" {hold ${n@Q}}"; h=$RESULT
    tjob.new; tjob.add -c "$p" "$h" -- rm -f -- ./one; tjob.run
    if [[ ${TJOB_STATUS[0]} != 0 || -e $p/one ]]; then bad+=" {-c ${n@Q}: status ${TJOB_STATUS[0]} [${TJOB_LINES[*]}]}"; fi
    # (the operand odd too, in the folder of them all)
    tjob.end; exec {h}<&-
    tjob.hold "$TMP/odd"; h=$RESULT
    tjob.new; tjob.add -c "$TMP/odd" "$h" -- rmdir -- "./$n"; tjob.run
    if [[ ${TJOB_STATUS[0]} != 0 || -e $p ]]; then bad+=" {-c, ./${n@Q}: status ${TJOB_STATUS[0]} [${TJOB_LINES[*]}]}"; fi
    tjob.end; exec {h}<&-
    : > "$p"
    tjob.new; tjob.add -o "$p" -- printf 'out\n'; tjob.run
    if [[ ${TJOB_STATUS[0]} != 0 || $(<"$p") != out ]]; then bad+=" {-o ${n@Q}: status ${TJOB_STATUS[0]} [${TJOB_LINES[*]}]}"; fi
    tjob.end
    rm -f -- "$p"
done
done_ "tjob.add -c in a folder with an odd name, on an operand with one, and -o to a file with one"
kt_test_start "… and nothing but them was touched"
x=$(ls -A -- "$TMP/odd")
if [[ $x == keep && -f $TMP/odd/keep/k ]]; then kt_test_pass ok; else kt_test_fail "[$x]"; fi
