#!/usr/bin/env bash
# trm_states.sh - what 001 and 007 share. Not a test file. One body: every member, a refusal and a failure;
# after each one the shell is looked at. Its answers must be the same under every state.
#   st WHAT PRE [VAR=VALUE...]   a test: the body behind PRE, in an environment with VAR (else LC_ALL=C.UTF-8)
# The folder $TMP/d is the caller's to make. Sourced, it runs the body once as it is (a test) for the comparison

cat > "$TMP/body.sh" <<'BODY'
state() { ST="[$IFS] $- $BASHOPTS $SHELLOPTS [${LC_ALL-unset}] ${LC_ALL[@]@a} [$PWD] [$(umask; trap)]"; }
out='' n=0 v0='' v1='' i=0 a=''
declare -a W=() N=() M=('a b' sub)
for a in A_{name,kind,size,mtime,mode,ld,link}; do declare -a "$a=()"; done
one() {   # MEMBER ARG...
    local r=0
    n=$(( n + 1 ))
    v0=${v1:-$(compgen -v; compgen -A function)}
    "r.$1" "${@:2}" || r=$?
    v1=$(compgen -v; compgen -A function)
    out+="$n:$r:$RESULT:$REPLY|"
    state; [ "$s0" = "$ST" ] || out+="STATE $1: $s0 -> $ST|"
    [ "$v0" = "$v1" ] || out+="NAMES $1: $(comm -3 <(printf '%s\n' "$v0" | sort) <(printf '%s\n' "$v1" | sort))|"
}
go() { : >| "$PWD/o"; tjob.new; tjob.add -o "$PWD/o" "${W[@]}"; tjob.run || :; tjob.end; RESULT='' REPLY=''; }
all() { for (( i = 0; i < ${#A_name[@]}; i++ )); do out+="<${A_name[i]};${A_kind[i]};${A_size[i]};${A_ld[i]};${A_link[i]}>"; done; A_name=(); }
RESULT='' REPLY=''
TRemote.new r
# (only now: no class makes an object under it on bash before 5.3, a name with a dot is none there)
if [[ -n ${POSIX-} ]]; then set -o posix; fi
# (what the units keep from their first use on)
r.Init h; r.Connect; r.Close; RESULT='' REPLY=''
state; s0=$ST
one Init me@h:22; one Init h:x; one Init; one IsReady; one List / A
one Start; one WaitJob W; out+=${#W[@]}; go; one WaitRead "$PWD/o"; one IsReady
one ListJob "$D" W; go; one ListRead "$PWD/o" A; all
one CountJob "$D" M W; go; one CountRead "$PWD/o"; one CountRead "$PWD/o"; one IsReady
one Connect; one List "$D" A; all; one List "$D/nope" A; one List "$D" 1x; one Count "$D" N; one Close; one Close
# the caller's own 3 and 4, and a coproc
exec 3<"$D/a b" 4>"$PWD/4"
coproc CP { while IFS= read -r l; do printf 'back %s\n' "$l"; done; }
v1=''
one Connect; one List "$D" A; all; one Close
IFS= read -r a <&3 || :; out+=$a; printf four >&4; out+=$(<"$PWD/4")
printf 'x\n' >&"${CP[1]}"; IFS= read -r a <&"${CP[0]}"; out+=$a
a=${CP[1]}; exec {a}>&-; { wait "$CP_PID" || :; } 2>/dev/null
exec 3<&- 4>&-
r.delete
a=$(compgen -v | command grep '^__trm_' || :); out+=$a
printf '%s\n' "$out"
BODY
# run NAME PRE [VAR=VALUE...]
run() {
    local d=$TMP/$1 pre=$2
    shift 2
    mkdir -- "$d"
    ( cd "$d" && env -u LANG -u LC_CTYPE "$@" D="$TMP/d" "$BASH" -c "source '$UNIT' || exit 9
$pre
source '$TMP/body.sh'" ) > "$d.out" 2> "$d.err" < /dev/null
    RC=$?
}
run base '' LC_ALL=C.UTF-8
kt_test_start "the body itself"
a=$(<"$TMP/base.out")
l=$'<a b;f;3;;><sub;d;;;><\303\251;f;0;;>' P=$(cd -P "$TMP/d" && pwd)
w="1:0:me@h:22:|2:1:the port is a number from 1 to 65535:|3:2::|4:1::|5:1:there is no connection to h:away|6:0::away|7:0:14:away|148:0::|9:0::|"
w+="10:0:13:|11:0:3:$P|${l}12:0:13:$P|13:0:1 1 0 3 0:|14:1:the connection to h is lost:away|15:1:the connection to h is lost:away|"
w+="16:0::away|17:0:3:$P|${l}18:1:no such folder: $TMP/d/nope on h:gone|19:2::gone|20:0:2 1 0 3 0:gone|21:0:2 1 0 3 0:gone|22:0:2 1 0 3 0:gone|"
w+="23:0::gone|24:0:3:$P|${l}25:0:3:$P|abcfourback x"
if [[ $a == "$w" && ! -s $TMP/base.err ]]; then kt_test_pass ok; else kt_test_fail "$(cat -v "$TMP/base.out") want $(cat -v <<< "$w") [$(<"$TMP/base.err")]"; fi

m=0
# st WHAT PRE [VAR=VALUE...]
st() {
    local k=s$(( ++m )) e=''
    if (( $# < 3 )); then run "$k" "$2" LC_ALL=C.UTF-8; else run "$k" "${@:2}"; fi
    kt_test_start "$1"
    cmp -s -- "$TMP/$k.out" "$TMP/base.out" || e+=" answers [$(cat -v "$TMP/$k.out")] rc $RC"
    [[ ! -s $TMP/$k.err ]] || e+=" stderr [$(<"$TMP/$k.err")]"
    if [[ -z $e ]]; then kt_test_pass ok; else kt_test_fail "$e"; fi
}
