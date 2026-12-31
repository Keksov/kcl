#!/usr/bin/env bash
# ToolOf - tjob.toolOf B: the name of what batch B runs, `env` passed over, and whether it was
# added with -i. FM_TJOB_FILE=FILE: that copy of the unit (tj_testlib.sh).

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/tj_testlib.sh"
tj_init "$0" "$@"

# of B - A = "rc RESULT|REPLY"
of() { local r=0; RESULT=x REPLY=x; tjob.toolOf "$@" || r=$?; A="$r $RESULT|$REPLY"; }
# is TITLE WANT WORD... - a batch of the WORDs (never run): tjob.toolOf says WANT
is() {
    local t=$1 w=$2
    shift 2
    tjob.add -- "$@"
    of "$RESULT"
    ok "$t" '[[ $A == "$w" ]]' "$A want $w"
}

kt_test_section "024: no job yet"
of 0
ok "before any job: rc 2, RESULT and REPLY ''" '[[ $A == "2 |" ]]' "$A"

kt_test_section "024: the words of a batch"
t_clean
tj_new
is "a tool: its name" "0 cp|" cp -R a b
is "a path: without its folder" "0 unzip|" /usr/bin/unzip -l x
is "a name with a blank" "0 a tool|" "/opt/x y/a tool" x
is "env and the tool" "0 tar|" env tar -tf x
is "env by its path, a variable or two, the tool by its path" "0 7z|" /usr/bin/env LC_ALL=C X= /opt/7z l a=b
is "env -i" "0 ssh|" env -i ssh host
is "env -" "0 ssh|" env - A=1 ssh host
is "env -u NAME (its name is no tool)" "0 ssh|" env -u SSH_ASKPASS -u DISPLAY ssh host
is "env -uNAME" "0 ssh|" env -uDISPLAY ssh host
is "env -- and variables after it" "0 ssh|" env -i -- A=1 ssh host
is "env in env" "0 sh|" env A=1 env -i sh -c 'x=1'
is "a word with - after a variable is the command" "0 -n|" env A=1 -n
is "env -S: not handled, env" "0 env|" env -S 'ssh host'
is "another option: env" "0 env|" env -C /tmp ls
is "env alone" "0 env|" env
is "env with variables only" "0 env|" env A=1 B=2
is "env -u without a tool" "0 env|" env -u NAME
is "a tool that is called like an option's word" "0 env.sh|" env.sh -i x
is "a tool with env in its arguments" "0 ls|" ls env -i

kt_test_section "024: the kinds of a batch"
lf() { :; }
tjob.add -i -- find /x; of "$RESULT"
ok "added with -i: REPLY info" '[[ $A == "0 find|info" ]]' "$A"
tjob.add -i -l lf -- env A=1 stat x; of "$RESULT"
ok "added with -i -l: info too" '[[ $A == "0 stat|info" ]]' "$A"
tjob.add -l lf -- ls; of "$RESULT"
ok "added with -l alone: ''" '[[ $A == "0 ls|" ]]' "$A"
W=(env A=1 rm -rf --) P=() I=(a b)
tjob.batches W P I; of "$RESULT"
ok "a batch of tjob.batches: what is run" '[[ $A == "0 rm|" ]]' "$A"
wk() { return 1; }
tjob.workAdd wk; wb=$RESULT; of "$wb"
ok "a work batch runs no tool: rc 1, RESULT and REPLY ''" '[[ $A == "1 |" ]]' "$A"
tjob.count; n=$RESULT
a=''
for b in "$n" 999999999999999999999 -1 x '' 1.5 ' 1'; do of "$b"; a+="$A;"; done
of; a+="$A;"
ok "no number of a batch: rc 2, RESULT and REPLY ''" '[[ $a == "2 |;2 |;2 |;2 |;2 |;2 |;2 |;2 |;" ]]' "$a"
of 001
ok "a number with zeros before it is that number" '[[ $A == "0 unzip|" ]]' "$A"
tj_end
of 0; a=$A; of 19; a+=" $A"
ok "after tjob.end: still the last job's" '[[ $a == "0 cp| 0 find|info" ]]' "$a"
tj_new
of 0
ok "a new job: the last one's numbers are no more" '[[ $A == "2 |" ]]' "$A"
tj_end

kt_test_section "024: a scan's own batch"
mkdir -p -- "$T/sc" && : > "$T/sc/f"
IT=("$T/sc")
t_clean
tj_new
tjob.scan IT; rc=$?
of 0
ok "what is really run: find" '[[ $rc == 0 && $A == "0 find|" ]]' "rc $rc $A"
tj_end

kt_test_section "024: set -eu, a readonly LC_ALL, no program on PATH"
a=$("$BASH" -c 'set -eu; readonly LC_ALL=C; export KBOOL_IMAGE=off; source "$1"; source "$2"
PATH=""
tjob.new; tjob.add -i -- env -u A B=1 x/y; tjob.toolOf 0; printf "%s|%s;" "$RESULT" "$REPLY"
tjob.toolOf 7 || printf "%s[%s%s]" "$?" "$RESULT" "$REPLY"; tjob.end' x "$TJ_KBOOL" "$TJ_UNIT" 2>&1 </dev/null); rc=$?
ok "all of it in a shell of set -eu" '[[ $rc == 0 && $a == "y|info;2[]" ]]' "rc $rc [$a]"

tj_nostage
tj_untouched
