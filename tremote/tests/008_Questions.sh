#!/usr/bin/env bash
# Questions - what ssh asks at a login, by the stand-in: the host key, answered by the fingerprint the user has seen and by no
# other; a secret, given to the question it was typed for, and where it must not be.
source "$(dirname "${BASH_SOURCE[0]}")/trm_testlib.sh"
t_init Questions "$0" "$@"
D=$TMP/d
mkdir "$D"; : > "$D/a"
K=$TMP/known G=$TMP/got
F1=SHA256:aaaaBBBB+/1 F2=SHA256:ccccDDDD+/2
TRemote.new r
r.Init me@host; r.Limit = 60
declare -a W=()
# wait_ - the job and its reading; R as call gives it
wait_() { r.WaitJob W; : > "$TMP/o"; tjob.new; tjob.add -o "$TMP/o" "${W[@]}"; tjob.run; tjob.end; call r.WaitRead "$TMP/o"; }
# new [VAR=VALUE...] - the stand-in's, and what it has written so far forgotten
new() { : > "$K"; : > "$G"; fs FS_KNOWN="$K" FS_GOT="$G" "$@"; }

kt_test_section "008: an unknown host key"
new FS_KEY="h ED25519 $F1"
call r.Connect; is "nobody to be asked" "$R $(<"$K")$(<"$G")" '1 the key of h is not known here (Host key verification failed.)|away '
q=$'3 hostkey|h\nED25519\n'$F1
r.Start; wait_; is "the question" "$R" "$q"
is "... nothing is written" "$(<"$K")" ''
call r.IsReady; is "... not ready" "$R" '1 old|old'
call r.Answer yes; is "Answer yes" "$R" '0 |old'
wait_; is "... and it is there" "$R" '0 |old'
is "ssh has got the fingerprint, and no yes" "$(tail -n 1 "$G")" "Are you sure you want to continue connecting (yes/no/[fingerprint])?  -> $F1"
is "... its line is written" "$(<"$K")" "h ED25519 $F1"
call r.List "$D" A; is "... a listing" "${R%%|*} ${A_name[*]}" '0 1 a'
call r.Answer yes; is "an answer, and no question" "$R" '1 host has not asked anything|'
call r.IsReady; is "... does no harm" "$R" '0 old|old'
new FS_KEY="h ED25519 $F1" FS_NEW=1 FS_DOT=''
r.Start; wait_; a=$R; r.Answer yes; wait_; is "the words of ssh 10.1" "$a $R $(<"$K")" "$q 0 |old h ED25519 $F1"
new FS_KEY="h ED25519 $F1"
r.Start; wait_; call r.Answer no; is "Answer no" "$R $(<"$K")" '1 the key of h was not taken| '
call r.Answer yes; is "... it is over then" "$R" '1 host has not asked anything|'
for x in '' Yes $'yes\n' "$F1"; do r.Start; wait_; call r.Answer "$x"; is "no yes: $(printf %q "$x")" "$R $(<"$K")" '1 the key of h was not taken| '; done
r.Start; wait_; r.Close; is "Close" "$(<"$K")$(left)" ''
r.Start; wait_; call r.List "$D" A; is "a member that is not for it" "$R" '1 there is no connection to host|away'
call r.Answer yes; is "... and no answer after it" "$R $(<"$K")" '1 host has not asked anything| '
r.Start; wait_; export FS_KEY="h ED25519 $F2"; r.Answer yes; wait_
is "another key than the one shown" "$R $(<"$K")" "1 h has shown another key than the one that was taken a moment ago: $F2|away "
if [[ $(<"$G") == *"-> $F1"* || $(<"$G") == *"-> $F2"* ]]; then a=yes; else a=no; fi; is "... nothing was said for it" "$a" no
r.Start; wait_; is "... a new Start asks for that one" "$R" $'3 hostkey|h\nED25519\n'$F2
r.Start; wait_; export FS_KEY="h RSA $F1"; r.Answer yes; wait_; is "another kind, the same host" "${R%%|*} $(<"$K")" "1 h has shown another key than the one that was taken a moment ago: $F1 "
new FS_JUMP=1 FS_KEY=$'gate ED25519 '$F1$'\n''[h]:22 RSA '$F2
call r.Connect; is "a jump host's ssh asks whatever we tell it: refused" "$R $(<"$K")" '1 the key of host, or of a host on the way to it, is not known here (Host key verification failed.)|away '
says=''; : > "$G"
ask() { says+="<$1|$2>"; RESULT=yes; }
call r.Connect ask; is "two hosts, two questions" "$R $says" "0 |old <hostkey|gate"$'\n'"ED25519"$'\n'"$F1><hostkey|[h]:22"$'\n'"RSA"$'\n'"$F2>"
is "... each has its own fingerprint" "$(sed 's/.*-> //' "$G" | tr '\n' ' ')" "none $F1 none $F2 "
new FS_ASK="Are you sure (yes/no)? |yes"; says=''; r.Close
call r.Connect ask; is "a yes or no in other words is nobody's" "$says $(<"$G")" ' Are you sure (yes/no)?  -> none'
new FS_ASK="Please type 'yes', 'no' or the fingerprint: |yes"
call r.Connect ask; is "... what ssh says when an answer was wrong" "$says ${R%%|*}" ' 1 host has refused the login (me@h: Permission denied (publickey,password).)'

kt_test_section "008: a bash before 5.2"
# (such a one has its own name in \$0 when it reads BASH_ENV; from 5.0 on that can be made here)
keep=$__TRM_ASKER __TRM_ASKER='BASH_ARGV0=$BASH'$'\n'$__TRM_ASKER
new FS_KEY="h ED25519 $F1" FS_ASK="me@h's password: |x"; r.Close; r.Start; wait_; a=$R; r.Answer yes; wait_; a+=" $R"; r.Answer x; wait_
if [[ -r /proc/$BASHPID/cmdline ]]; then is "it is asked as well" "$a $R" "$q 3 secret|me@h's password:  0 |old"
else has "nobody is asked, where there is no /proc" "$a" 'is not known here'; fi
__TRM_ASKER=$keep; r.Close

kt_test_section "008: a secret"
S='  a b%OS%&"^\$x'$'\303\251'"'"'*  '
new FS_ASK="me@h's password: |$S"
call r.Connect; is "nobody to be asked" "$R" '1 host has refused the login (me@h: Permission denied (publickey,password).)|away'
r.Start; wait_; is "the question" "$R" "3 secret|me@h's password: "
f=${r_data[_fifo]}; p=${f##*-}
call r.Answer $'a\nb'; is "an answer of two lines" "$R" '1 an answer is one line of 1000 bytes at most|'
printf -v x '%01001d' 0; call r.Answer "$x"; is "... of 1001 bytes" "$R" '1 an answer is one line of 1000 bytes at most|'
call r.Answer; is "malformed: Answer" "$R" '2 |old'
call r.Answer "$S"; is "Answer" "$R" '0 |old'
wait_; is "... it is there" "$R" '0 |old'
is "ssh has got it byte for byte" "$(<"$G")" "me@h's password:  -> $S"
if kproc.alive "$p"; then a=yes; else a=no; fi; is "... who waited for it has gone" "$a" no
printf -v x '%01000d' 0; new FS_ASK="q |$x"; r.Start; wait_; r.Answer "$x"; wait_; is "1000 bytes" "$R" '0 |old'
new FS_ASK="me@h's password: |good"; r.Start; wait_; r.Answer bad; wait_
is "a wrong one" "$R" '1 host has refused the login (me@h: Permission denied (publickey,password).)|away'
new FS_ASK=$'for key: |one\nPIN: |two'; says=''
ask() { says+="<$1|$2>"; if [[ $2 == PIN* ]]; then RESULT=two; else RESULT=one; fi; }
call r.Connect ask; is "two questions of one ssh" "$R $says" '0 |old <secret|for key: ><secret|PIN: >'
new FS_ASK=$'PIN\e[1m\a: |x'; r.Start; wait_; is "no control bytes in the words" "$R" '3 secret|PIN?[1m?: '
f=${r_data[_fifo]}; p=${f##*-}; ms; a=$REPLY; r.Close; ms; a=$(( REPLY - a ))
soon "Close while it stands, at once" "$a"; is "... no folder is left" "$(left)" ''
for (( i = 0; i < 30; i++ )); do if ! kproc.alive "$p"; then break; fi; sleep 0.1; done
if kproc.alive "$p"; then a=yes; else a=no; fi; is "... who waited for the answer goes" "$a" no
new FS_ASK='q: |x'; r.Start; wait_; kill -KILL "$(tail -n 1 "$FS_PIDS")"; sleep 0.7; ms; a=$REPLY
call r.Answer x; b=$R; ms; is "ssh has gone meanwhile" "$b" '1 the connection to host is lost|away'; soon "... in time" $(( REPLY - a ))
ask() { RESULT=x; return 1; }
call r.Connect ask; is "ASK says no" "$R" '1 host has got no answer|'
ask() { RESULT=$'a\nb'; }
call r.Connect ask; is "ASK gives two lines" "$R" '1 an answer is one line of 1000 bytes at most|'
call r.IsReady; is "... and it is over" "$R ${r_data[_st]}" '1 old|old '
fs; r.Connect; kill -KILL "${r_data[_pid]}"; sleep 0.3; call r.Connect; is "Connect when the ssh before has died: nothing is left of that" "$R" '0 |old'
# (bash takes the pipes of a coproc that has ended away: so does the one that hands an answer over, which has nothing else to do)
keep=$(declare -f tremote._spawn)
eval "$(sed 's/__trm_p=\$!;/& sleep 0.3;/' <<< "$keep")"
if [[ $(declare -f tremote._spawn) == "$keep" ]]; then a=no; else a=yes; fi; is "(a _spawn that is late)" "$a" yes
new FS_ASK=$'for key: |x\nPIN: |x'; ask() { RESULT=x; }
a=''; for i in 1 2 3; do r.Close; call r.Connect ask; a+="$R "; done; is "... every answer arrives all the same" "$a" '0 |old 0 |old 0 |old '
r.Close; eval "$keep"
call r.Connect nobody; is "malformed: Connect with no function" "$R" '2 |old'
call r.Connect ask ask; is "malformed: Connect with two" "$R" '2 |old'

kt_test_section "008: where a secret is not"
S=hunter-9-2
new FS_ASK="q: |$S" FS_ENV="$TMP/env" FS_ARGS="$TMP/args"
ask() { FILES=$(holds "$S" "$TMPDIR"); LOC=${LC_ALL-none}; RESULT=$S; }
( r.Close ); r.Close
r.KeepSecret
( exec 2> "$TMP/trace"; BASH_XTRACEFD=2; set -x; r.Connect ask; echo "$? $LOC" > "$TMP/o"; r.List "$D" A; r.Close; r.Connect ask; r.delete ) > "$TMP/said" 2>&1
is "(Connect, twice, under -x)" "$(<"$TMP/o") $(wc -l < "$G" | tr -d ' ')" "0 ${LC_ALL-none} 2"
is "... not in the trace" "$(grep -cF -- "${S#hunter}" < <(grep -v "RESULT=" "$TMP/trace"))$(grep -F "RESULT=$S" "$TMP/trace" | head -n 1)" 0
is "... not printed" "$(grep -cF -- "$S" "$TMP/said")" 0
TRemote.new r; r.Init me@host; r.Limit = 60; r.KeepSecret
call r.Connect ask; is "in no file while it is asked for, and RESULT is empty again" "$R $FILES" '0 |old '
is "... a jump host's ssh may wait for an answer longer than 20 s" "$(grep ConnectTimeout "$TMP/args")" ConnectTimeout=600
is "... and none later" "$(holds "$S" "$TMPDIR")" ''
is "... not in ssh's environment or words" "$(grep -v '^FS_ASK=' "$TMP/env" | cat - "$TMP/args" | grep -cF -- "$S")" 0
is "... in no variable but the one that keeps it" "$(declare -p | grep -F -- "$S" | sed 's/=.*//' | grep -v '^declare -[-x]* \(S\|FS_ASK\|TEST_IS\|_\|BASH_[A-Z]*\)$')" 'declare -A __TRM_SEC'
r.ForgetSecret; is "... and not there after ForgetSecret" "$(declare -p __TRM_SEC | grep -cF -- "$S")" 0
r.Close; r.Connect ask; is "... kept again" "$(declare -p __TRM_SEC | grep -cF -- "$S")" 1
r.delete; is "... and not after Free" "$(declare -p __TRM_SEC)" 'declare -A __TRM_SEC=()'

kt_test_section "008: KeepSecret"
TRemote.new r; r.Init me@host; r.Limit = 60
n=0
ask() { n=$(( n + 1 )) says+="<$2>"; RESULT=$S; }
# again WHAT RC ASKED - Close, and a Connect: its rc and how often somebody was asked
again() { n=0 says=''; r.Close; call r.Connect ask; if [[ ${R%% *} != "$2" ]]; then n+=" $R"; fi; is "$1" "${R%% *} $n" "$2 $3"; }
# given - for onWait: a cancel when ssh has got an answer
given() { local i; for (( i = 0; i < 200; i++ )); do if [[ -s $G ]] || ! tjob.isRunning; then break; fi; tjob.poll; sleep 0.05; done; tjob.cancel; }
new FS_ASK="q: |$S"
again "the first login" 0 1
again "not kept: asked again" 0 1
r.KeepSecret
again "KeepSecret, and a login" 0 1
again "... nobody is asked now" 0 0
again "... nor the next time" 0 0
export FS_ASK="Q: |$S"; again "another question, a letter of it" 0 1; is "... is the user's" "$says" '<Q: >'
again "... which is the last one now" 0 0
export FS_ASK="Q: |$S"$'\n'"Q: |$S"; again "the same question twice: the kept one is used once" 0 1
export FS_ASK="Q: |$S"; again "... and no answer to such a one is kept" 0 1
export FS_ASK="Q: |new"; : > "$G"; again "the server's has changed" 1 0; is "... it was tried once" "$(<"$G")" "Q:  -> $S"
S=new; again "... and is forgotten" 0 1
again "... the new one is kept" 0 0
r.ForgetSecret; again "ForgetSecret" 0 1
call r.Init me@host; again "Init forgets" 0 1
export FS_ASK="Verification Code: |$S"; again "a code" 0 1; again "... is never kept" 0 1
export FS_ASK="q: |$S"; r.Close; r.Start; wait_; r.Answer "$S"; wait_; again "kept by way of Answer" 0 0
r.ForgetSecret; export FS_ASK="p: |$S"$'\n'"p: |$S"; again "a question that comes twice, a jump host's and the host's" 0 2
again "... which of them it was nobody knows: not kept" 0 2
for how in Limit Close Start IsReady; do
    export FS_ASK="p: |$S"; r.ForgetSecret; r.Close; r.Connect ask; r.Close
    export FS_DO=stall; : > "$G"
    if [[ $how == Limit ]]; then r.Limit = 2; r.Connect ask; r.Limit = 60
    else
        r.Start; r.WaitJob W; : > "$TMP/o"; tjob.new; tjob.onWait given; tjob.add -o "$TMP/o" "${W[@]}"; tjob.run; tjob.end
        "r.$how"
    fi
    unset FS_DO; a=$(<"$G"); again "the kept one is given, and the login ends by $how: forgotten" 0 1; is "(it was given)" "$a" "p:  -> $S"
done
__TRM_SSH=(); export FS_V=OpenSSH_8.6p1; again "an ssh that does not say whose question it is: the user's" 0 1
__TRM_SSH=(); unset FS_V; export FS_KEY="h ED25519 $F1"; : > "$K"
ask() { n=$(( n + 1 )); if [[ $1 == hostkey ]]; then RESULT=yes; else RESULT=$S; fi; }
r.ForgetSecret; again "a key and a secret" 0 2
: > "$K"; again "... the key alone" 0 1

kt_test_section "008: the user's own BASH_ENV"
printf '%s\n' "echo \"\${0##*/}\" >> '$TMP/ran'" > "$TMP/benv"
export BASH_ENV=$TMP/benv
again "a login with it" 0 0
unset BASH_ENV
# (the ssh is a script here. What it is called then is not bash's business before 5.2)
if [[ -s $TMP/ran ]]; then a=yes; else a=no; fi; is "... a bash below ssh reads it still" "$a" yes
r.delete
t_done
