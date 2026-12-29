#!/usr/bin/env bash
# BatchFuncs - tjob.add -P, -p and -q in the batch's process: their order, what each one
# sees, one that says no, batches added by a work function (005_Hooks.sh: one that does not
# return).
# FM_TJOB_FILE=FILE: that copy of the unit (tj_testlib.sh).

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/tj_testlib.sh"
tj_init "$0" "$@"
tj_tools

kt_test_section "017: the functions in a batch's process (tjob.add -P, -p, -q)"
CD=$T/hdir
mkdir -p -- "$CD"
tjob.hold "$CD"; CF=$RESULT
printf given > "$R0/given"
# (18 an fd of this shell's, 17 the one -p opens. A number given, not {HX}<: bash keeps
# the copies it takes for a redirection at the lowest free fd from 10 on, where a closed
# {HX} would then look open to -P)
HX=18
exec 18<"$R0/given"
# hl TEXT — a line of the log HL: the order and what each moment sees
HL=$R0/h.log
hl() { printf '%s\n' "$1" >> "$HL"; }
hfd() { if { : <&"$1"; } 2>/dev/null; then REPLY=open; else REPLY=closed; fi; }
hin() { local x='' r=0; IFS= read -r -t 1 x || r=$?; REPLY="$r:$x"; }
# (each takes the first operand off, at the place after the tool's log)
hcut() { local -n h_a=$1; h_a=("${h_a[@]:0:2}" "${h_a[@]:3}"); }
h_P() { local REPLY a; hfd "$HX"; a=$REPLY; hfd "$CF"; a+=" $REPLY"; hin; hl "P $1 $# $a $REPLY"; echo 'said by P' >&2; hcut "$2"; }
h_p() { local REPLY a; hfd "$HX"; a=$REPLY; hfd "$CF"; a+=" $REPLY"; hin; hl "p $1 $# $a $REPLY $([[ . -ef $CD ]] && echo in)"; echo 'said by p' >&2; exec 17<"$R0/given"; hcut "$2"; }
h_q() { hl "q $1 $# $([[ $3 == "$CF" ]] && echo fd) $([[ . -ef $CD ]] && echo in)"; echo 'said by q'; hcut "$2"; }
eval "t_gap_$(declare -f tjob._cdgap)"
tjob._cdgap() { hl gap; }
eval "t_ht_$(declare -f tjob._tell)"
tjob._tell() { hl told; t_ht_tjob._tell; }
# ha OPTIONS… — a batch with them (in CD; its operands a b c d into h.args, fd 17 into h.17)
{ printf '#!%s\n' "$BASH"; printf '%s\n' 'log=$1; shift; printf "%s " "$@" > "$log"; x=none; if { : <&17; } 2>/dev/null; then IFS= read -r x <&17; fi; printf %s "$x" > "$log.17"'; } > "$BIN/hargs" && chmod +x "$BIN/hargs" || exit 1
ha() { rm -f -- "$HL" "$R0/h.args" "$R0/h.args.17"; tjob.add -c "$CD" "$CF" -k "$@" -- hargs "$R0/h.args" a b c d; }
# hs — REPLY = what is in the log and what the tool got
hs() { REPLY="$(tr '\n' '/' < "$HL")$(cat "$R0/h.args" 2>/dev/null || echo 'not run ')$(cat "$R0/h.args.17" 2>/dev/null)"; }
t_clean
tj_new
jb p:'x\n'
ha -q h_q -P h_P -p h_p; t_go; hs
ok "-P, -p and -q: the watchdog told, -P with every fd open (stdin at its end), the others closed but -c's, -p (stdin at its end; the fd it opens is the tool's), the folder entered, -q in it with -c's fd, the tool with the operands they left; what they print is among the batch's lines" \
    '[[ $RC == 0 && $REPLY == "told/told/P 1 2 open open 1:/p 1 2 closed open 1: /gap/q 1 3 fd in/d given" && "${TJOB_LINES[*]}" == "x said by P said by p said by q" && "${TJOB_LINES_BATCH[*]}" == "0 1 1 1" ]]' \
    "rc $RC [$REPLY] TJOB_LINES [${TJOB_LINES[*]-}] TJOB_LINES_BATCH [${TJOB_LINES_BATCH[*]-}]"
bad=''
for x in P p q; do
    t_clean; tj_new
    ha "-$x" "h_$x"; t_go; hs
    case $x in
        P) y='told/P 0 2 open open 1:/gap/b c d none' ;;
        p) y='told/p 0 2 closed open 1: /gap/b c d given' ;;
        q) y='told/gap/q 0 3 fd in/b c d none' ;;
    esac
    if ! [[ $RC == 0 && $REPLY == "$y" ]]; then bad+=" $x:$RC[$REPLY]"; fi
done
t_clean; tj_new
ha; t_go; hs
ok "… each of them alone, and none" '[[ -z $bad && $REPLY == "told/gap/a b c d none" ]]' "$bad [$REPLY]"
h_no() { echo "no from $1"; return 1; }
h_all() { local -n h_a=$2; h_a=(); }
bad=''
for x in P p q; do
    for y in h_no h_all h_gone; do
        t_clean; tj_new
        if [[ $y == h_gone ]]; then h_gone() { :; }; fi
        ha "-$x" "$y"
        if [[ $y == h_gone ]]; then unset -f h_gone; fi
        jb p:'after\n'
        t_go; hs
        if ! [[ $RC == 0 && $REPLY == *'not run ' && "${TJOB_STATUS[*]}" == '125 0' && ${__TJ_JOB[fail]} == 1 && ${TJOB_LINES[${#TJOB_LINES[@]} - 1]} == after ]]; then bad+=" $x $y:$RC[$REPLY][${TJOB_STATUS[*]}]"; fi
        if [[ $y == h_no && ${TJOB_LINES[0]} != 'no from 0' || $y == h_all && ${TJOB_LINES[*]} != after ]]; then bad+=" $x TJOB_LINES[${TJOB_LINES[*]-}]"; fi
    done
done
ok "one that says no, leaves no word, or is no function any more: the tool is not run, status 125 (a failed batch), its message kept, the next batch runs" '[[ -z $bad ]]' "$bad"
# (by a work function: the batches' numbers, what is written of them after tjob.add)
HB=()
h_num() { local -n h_a=$2; echo "$1 ${HB[$1]-unset}"; [[ ${HB[$1]-} != no ]]; }
HK=0
t_hadd() {
    local x r=0
    for x in one no three; do
        tjob.add -P h_num -p h_num -c "$CD" "$CF" -k -q h_num -- "$BIN/ft" "nonce:$NONCE" "p:ran $x\\n" || r=1
        HB[RESULT]=$x
    done
    HK=$(( HK + 1 ))
    return "$(( r || HK == 2 ))"
}
t_clean
tj_new
jb p:'x\n'
t_go
tjob.work t_hadd; rc=$?
tjob.count
printf -v w '%s|' ${TJOB_LINES[@]+"${TJOB_LINES[@]}"}
ok "batches added by a work function: each function is called for its own batch, and knows what was written of it after tjob.add" \
    '[[ $rc == 0 && $w == "x|2 one|2 one|2 one|ran one|3 no|4 three|4 three|4 three|ran three|5 one|5 one|5 one|ran one|6 no|7 three|7 three|7 three|ran three|" && "${TJOB_STATUS[*]}" == "0 0 0 125 0 0 125 0" ]]' "rc $rc [$w] TJOB_STATUS [${TJOB_STATUS[*]}]"
eval "$(declare -f t_ht_tjob._tell | sed '1s/t_ht_//')"
eval "$(declare -f t_gap_tjob._cdgap | sed '1s/t_gap_//')"
t_clean
if [[ -n $CF ]]; then exec {CF}<&-; fi
exec 18<&-
rm -rf -- "$CD"

t_clean
tj_untouched
