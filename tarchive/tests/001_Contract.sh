#!/usr/bin/env bash
# Contract - the kcl-wide contract for this unit (kcl/README.md section 1):
# it loads, and re-loads, under `set -eu`, and loads no fv.* unit; a direct call
# is silent and answers through RESULT; inside `$( )` the value is printed once;
# a malformed call is rc 2; the caller's shell is the same after each member, the
# answers do not depend on it, and no name is left behind but the driver's object.
source "$(dirname "${BASH_SOURCE[0]}")/tar_testlib.sh"
t_init Contract "$0" "$@"

kt_test_start "the unit source parses"
if err="$(bash -n "$UNIT" 2>&1)"; then kt_test_pass ok; else kt_test_fail "$err"; fi

# the fixtures; without a GNU tar the listing half is a written one
{ th ./d/ 5; th $'./d/\303\251 \377x' 0 '' abc; th $'t\tb' 0; th '*' 0; th l 2 d; tend; } > "$TMP/t.tar"
printf 'PK\003\004' > "$TMP/z.docx"
printf 'TARCHIVE 1 0 1 1\na\a3b\b\nf\b\n1\b\n2\b\n644\b\n\b\na\a3b\b\n\b\n\b\nEND\n' > "$TMP/listing"

expect_clean() {   # TITLE SNIPPET
    local out rc err
    kt_test_start "$1"
    out="$(cd "$TMP" && "$BASH" -c "set -eu
source '$UNIT'
$2
printf OK" 2>"$TMP/setu.err")"; rc=$?
    err="$(<"$TMP/setu.err")"
    if [[ $rc -eq 0 && $out == OK && -z $err ]]; then kt_test_pass ok; else kt_test_fail "rc=$rc out='$out' stderr='$err'"; fi
}
expect_clean "the unit loads under set -eu" ":"
expect_clean "loading it twice is a no-op" "source '$UNIT'"
expect_clean "it can be forgotten and loaded again, with a driver's object there" "
tarchive.can tar list || :
kk.unit --forget tarchive
source '$UNIT'
tarchive.can tar list || :"
expect_clean "every member under set -eu, set -C and set -f" '
set -Cf
tarchive.kindOf t.tar; [ "$RESULT$REPLY" = tarname ]
tarchive.can tar list || [ "$?" = 1 ]
tarchive.listJob t.tar W || [ "$?" = 1 ]
tarchive.list t.tar A || [ "$?" = 1 ]
tarchive.listRead listing L; tarchive.folder L "" O; [ "$RESULT${O_size[0]}" = 11 ]
S=(0); tarchive.pick L tar S P; tarchive.manifest L P S t.tar M; [ "$RESULT${M_k[0]}" = 1f ]
mkdir -p in lists; tarchive.extractJob t.tar L P "$PWD/in" "$PWD/lists" W || [ "$?" = 1 ]
tarchive.testJob t.tar W || [ "$?" = 1 ]
N=(t.tar); tarchive.createJob tar "$PWD" N "$PWD/lists" "$PWD/new.tar" W || [ "$?" = 1 ]
tarchive.deleteJob t.tar L S "$PWD/lists" "$PWD/new.tar" W || [ "$?" = 1 ]
M_r=(/x/t.tar) M_x=("") M_i=(0) M_p=("") M_k=(f) M_z=(1)
tarchive.addJob t.tar L "$PWD" N "" M "$PWD/lists" "$PWD/new.tar" W || [ "$?" = 1 ]
G=(); tarchive.verify L G L "" ""; [ "$RESULT" = 1 ]; tarchive.verify L S L "" "" || [ "$?" = 1 ]
S=(); tarchive.pick L tar S P; tarchive.manifest L P S t.tar M; [ "$RESULT${#M_r[@]}${#P_why[@]}" = 000 ]'
expect_clean "a failing call returns to the caller under set -e" '
tarchive.kindOf nope || [ "$?" = 1 ]
tarchive.kindOf || [ "$?" = 2 ]
tarchive.can zip rename || [ "$?" = 1 ]
tarchive.listJob nope W || [ "$?" = 1 ]
tarchive.listRead nope W || [ "$?" = 1 ]
tarchive.list nope W || [ "$?" = 1 ]
tarchive.folder nope "" W || [ "$?" = 2 ]
tarchive.pick nope tar S P || [ "$?" = 2 ]
tarchive.manifest nope P S / M || [ "$?" = 2 ]
tarchive.extractJob nope A P /in /l W || [ "$?" = 2 ]
tarchive.testJob nope W || [ "$?" = 1 ]
tarchive.createJob tar /nope W /l /o W || [ "$?" = 2 ]
tarchive.deleteJob nope A S /l /o W || [ "$?" = 2 ]
tarchive.addJob nope A /in W "" M /l /o W || [ "$?" = 2 ]
tarchive.verify nope S nope "" "" || [ "$?" = 2 ]'

kt_test_start "it loads no fv.* unit"
out="$("$BASH" -c "source '$UNIT'; printf '%s ' \"\${!__KK_UNITS[@]}\"" 2>&1)"
if [[ " $out " == *" tarchive "* && $out != *fv.* ]]; then kt_test_pass "$out"; else kt_test_fail "$out"; fi

kt_test_start "a bare environment gets a UTF-8 LC_CTYPE at load"
out="$(env -u LC_ALL -u LC_CTYPE -u LANG "$BASH" -c "source '$UNIT'; printf %s \"\${LC_CTYPE:-}\"" 2>&1)"
if [[ $out == C.UTF-8 ]]; then kt_test_pass ok; else kt_test_fail "[$out]"; fi

kt_test_section "001: the answers"
cd "$TMP" || exit 1
call kindOf z.docx; is "kindOf: RESULT the kind, REPLY what says so" "$R $REPLY" "0 zip content"
call listRead listing L; is "listRead answers in RESULT, the caller's REPLY is left alone" "$R $REPLY" "0 1 old"
call folder L '' O; is "... folder too" "$R $REPLY" "0 1 old"
call listRead nope L; is "... and with a reason" "$R $REPLY" "1 the listing is not there or not readable old"
out="$(tarchive.kindOf z.docx; printf .)"; is "\$( ) prints the kind once" "$out" zip.
out="$(tarchive.kindOf nope; printf .)"; is "... nothing when there is none" "$out" .
out="$(tarchive.listRead listing L; printf .)"; is "... the number of entries once" "$out" 1.
out="$(KCL_7Z=/none; tarchive.can 7z list; printf .)"; is "... the reason once" "$out" "KCL_7Z names no 7-Zip: /none."
if gnutar "\$( ) and list"; then out="$(tarchive.list t.tar L; printf .)"; is "... of a tar, the driver made in the subshell" "$out" 5.; fi

S=(0)
out="$(tarchive.pick L tar S P; printf .)"; is "... how many can be unpacked, once" "$out" 1.
for w in kindOf 'kindOf a b' listJob 'listJob a' 'list a' 'list a b c' 'listRead a' 'folder a b' can 'createJob tar / a / /a' 'deleteJob a A S / /a' 'verify L S L a' 'addJob a L / S d L / /a'; do
    # shellcheck disable=SC2086 # words
    call $w; is "malformed: $w" "$R" "2 "
done
call kindOf ''; is "malformed: kindOf of an empty name" "$R$REPLY" "2 "
call list '' A; is "malformed: list of an empty name" "$R" "2 "
N=(); out="$(tarchive.verify L N L '' ''; printf .)"; is "... how many entries are as they must be, once" "$out" 1.
out="$(tarchive.verify L S L '' '' || printf .)"; is "... what is not, once" "$out" "a?b: it should not be there."

class TCaller
    public
        var    name
        proc   Go
end
TCaller.Go() { name=mine; tarchive.kindOf z.docx; tarchive.listRead listing "$1"; GOT=$name$RESULT; }
build TCaller
TCaller.new caller
declare -a G_name=()
caller.Go G
is "from inside a method: the arrays are the caller's, its field stays" "${G_name[0]} $GOT" $'a\tb mine1'
caller.delete

kt_test_section "001: the caller's shell"
# One body: every member, a refusal and a failure of each kind; after each one
# the shell is looked at. Its answers must be the same under every state.
cat > "$TMP/body.sh" <<'BODY'
state() { ST="[$IFS] $- $BASHOPTS $SHELLOPTS [${LC_ALL-unset}] ${LC_ALL[@]@a} [$PWD] [$(umask; trap)]"; }
out='' n=0 v0='' v1='' i=0 a=''
declare -a M=() W=() S=(0) D=(3 4) N=('*' $'t\tb')
for a in {A,O,B}_{name,kind,size,mtime,mode,ld,raw,link,flag} P_{take,skip,why,help} M_{r,x,i,p,k,z}; do declare -a "$a=()"; done
one() {   # MEMBER ARG...
    local r=0
    n=$(( n + 1 ))
    # (what was there after the one before it: a process less)
    v0=${v1:-$(compgen -v; compgen -A function)}
    "tarchive.$1" "${@:2}" || r=$?
    v1=$(compgen -v; compgen -A function)
    out+="$n:$r:$RESULT:$REPLY|"
    state; [ "$s0" = "$ST" ] || out+="STATE $1: $s0 -> $ST|"
    [ "$v0" = "$v1" ] || out+="NAMES $1|"
}
all() {   # P: the arrays of P
    local -n a1=${1}_name a2=${1}_kind a3=${1}_size a4=${1}_raw a5=${1}_flag
    for (( i = 0; i < ${#a1[@]}; i++ )); do out+="<${a1[i]};${a2[i]};${a3[i]};${a4[i]};${a5[i]}>"; done
}
RESULT='' REPLY=''
# (the driver's object is made at the first use, and stays)
tarchive.can tar list || :
state; s0=$ST
one kindOf t.tar
one kindOf z.docx
one kindOf nope
one kindOf
one can tar rename
one can TAR list
one listRead listing A; all A
one listRead nope A
one listRead listing 1x
one list nope A
if [ "$HAVE" ]; then one list t.tar A; all A; one folder A d O; all O; one listJob t.tar W; one testJob t.tar W; fi
one pick A tar S P; out+="<${P_take[0]-};${P_skip[0]-}>"
one manifest A P S t.tar M; out+="<${M_r[0]-};${M_k[0]-};${M_z[0]-}>"
one pick A tar W P
if [ "$HAVE" ]; then mkdir in l; one extractJob t.tar A P "$PWD/in" "$PWD/l" W; out+=${#W[@]}; one extractJob t.tar A P "$PWD" "$PWD/l" W
    one deleteJob t.tar A D "$PWD/l" "$PWD/n.tar" W; out+="${#W[@]}<$(<l/tarchive.2)>"
    "${W[@]}" || out+="no command"
    one list n.tar B; all B; one verify A D B '' ''; one deleteJob t.tar A D "$PWD/l" "$PWD/n.tar" W
    one createJob tar "$PWD/in" N "$PWD/l" "$PWD/c.tar" W; out+="${#W[@]}<$(tr '\0' '|' < l/tarchive.3)>"
    M=('*'); one addJob t.tar A "$PWD/in" M d M "$PWD/l" "$PWD/a.tar" W; out+="${#W[@]}<$(tr '\0' '|' < l/tarchive.5)>"
    M=(x); one addJob t.tar A "$PWD/in" M d M "$PWD/l" "$PWD/a.tar" W
    one createJob tar "$PWD/in" N "$PWD/l" "$PWD/n.tar" W
fi
one verify A S A '' ''; one verify A S A nope_ ''
one folder A nix O
v=$(compgen -v | command grep '^__tar_' | command grep -v '^__tar_o_' || :); out+=$v
printf '%s\n' "$out"
BODY
# run NAME PRE [VAR=VALUE...]
run() {
    local d=$TMP/$1 pre=$2
    shift 2
    mkdir -- "$d"; cp -- "$TMP/t.tar" "$TMP/z.docx" "$TMP/listing" "$d"
    ( cd "$d" && env -u LANG -u LC_CTYPE "$@" HAVE="$TAR" "$BASH" -c "source '$UNIT' || exit 9
$pre
source '$TMP/body.sh'" ) > "$d.out" 2> "$d.err" < /dev/null
}
run base '' LC_ALL=C.UTF-8
kt_test_start "the body itself"
a=$(<"$TMP/base.out")
w=$'1:0:tar:name|2:0:zip:content|3:1::no regular file|4:2::|5:1:tar cannot rename an entry of an archive:|6:2::|7:0:1:|<a\tb;f;1;a\tb;>8:1:the listing is not there or not readable:|9:2::|10:1:no regular file:|'
if [[ -n $TAR ]]; then w+=$'11:0:5:|<*;f;0;*;><d;d;;./d/;><l;l;;l;><t\tb;f;0;t\tb;><d/\303\251 \377x;f;3;./d/\303\251 \377x;>12:0:1:|<\303\251 \377x;f;3;./d/\303\251 \377x;>13:0:'; fi
# (what is left of the tar and its verify, an OUT that is there, the names to pack)
x=$'x>21:0:3:|<*;f;0;*;><d;d;;./d/;><l;l;;l;>22:0:3:|23:1:something is there already under the name of the new archive:|24:0:2:|25<*|t\tb|>25:0:1:|29<*|>26:2::|27:1:'
if [ "${a:0:${#w}}" = "$w" ] && [[ $a == *':0:1:|<0;>'*':0:1:|<t.tar/'*';f;'*'no folder of this archive:|' && ( -z $TAR || $a == *'is not there or not empty:|'* ) && ( -z $TAR || $a == *"$x"* ) && $a == *": it should not be there:|"* && $a != *STATE* && $a != *NAMES* && ! -s $TMP/base.err ]]; then kt_test_pass ok; else kt_test_fail "$(cat -v "$TMP/base.out") [$(<"$TMP/base.err")]"; fi

m=0
# st WHAT PRE [VAR=VALUE...]
st() {
    local k=s$(( ++m )) e=''
    if (( $# < 3 )); then run "$k" "$2" LC_ALL=C.UTF-8; else run "$k" "${@:2}"; fi
    kt_test_start "$1"
    cmp -s -- "$TMP/$k.out" "$TMP/base.out" || e+=" answers [$(cat -v "$TMP/$k.out")]"
    [[ ! -s $TMP/$k.err ]] || e+=" stderr [$(<"$TMP/$k.err")]"
    if [[ -z $e ]]; then kt_test_pass ok; else kt_test_fail "$e"; fi
}
st "nocasematch" 'shopt -s nocasematch'
st "failglob, nullglob, dotglob, extglob" 'shopt -s failglob nullglob dotglob extglob'
st "set -eu, pipefail, inherit_errexit, nocasematch" 'set -euo pipefail; shopt -s inherit_errexit nocasematch'
st "-f -C -a" 'set -fCa'
st "-o posix" 'set -o posix'
st "IFS empty" "IFS=''"
st "IFS of signs and letters" "IFS='%/.#:|abcdefprt~'"
st "an ERR, a RETURN and a DEBUG trap" "set -ET; trap ': err' ERR; trap ': ret' RETURN; trap ': dbg' DEBUG"
st "the C locale" '' LC_ALL=C
st "no locale at all" '' -u LC_ALL
st "a readonly LC_ALL=C" 'readonly LC_ALL' LC_ALL=C
st "a readonly LC_ALL=C.UTF-8, set -eu, nocasematch" 'readonly LC_ALL=C.UTF-8; set -eu; shopt -s nocasematch'
st "a readonly LC_ALL that is unset" 'readonly LC_ALL' -u LC_ALL LANG=C.UTF-8
kt_test_log "001_Contract.sh completed"
