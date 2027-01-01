#!/usr/bin/env bash
# 040_PackFault.sh - Pack when something goes wrong: a tool that fails, a source that changes, an Esc, a file that gets the name
# meanwhile, a rename that cannot be done. What had the name is there to the byte, and nothing is beside it.
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fma_testlib.sh"
fma_init "$(basename "$0" .sh)" "$@"
source "$FM_SUITE_DIR/fma_getlib.sh"
obj
source "$FM_SUITE_DIR/fma_chglib.sh"
K=''
for k in tar zip; do if tarchive.can "$k" create; then K=$k; break; fi; done
if [[ -z $K ]]; then skip "all of it" "$RESULT"; else
mkdir -p "$S/docs"
echo in > "$S/docs/in"; echo 1 > "$S/one"
# bad CODE - the words of the command that packs are `sh -c CODE sh WORDS`
BAD_DO=''
eval "t_w_$(declare -f tarchive.createJob)"
tarchive.createJob() {
    t_w_tarchive.createJob "$@" || return
    if [[ -n $BAD_DO ]]; then local -n __bw=${@: -1}; __bw=(sh -c "$BAD_DO" sh "${__bw[@]}"); fi
}
bad() { BAD_DO=$1; }
export FMA_S=$S
F=x.$K N=n.$K
echo old > "$A/$F"; hold_ "$F"
pk_ "$F" docs; YES=(replace "$SEEN")
# both WHAT WANT: a new name, and the file that is there with its Yes
both() {
    REPL=(); pk_ "$N" docs one; stays "$1" "$2"
    REPL=("${YES[@]}"); pk_ "$F" docs one; stays "... in the place of another" "$2"
}

kt_test_section "040: the tool, the sources, an Esc"
bad '"$@"; exit 3'; both "it fails, though all is written" '1 the tool ended with status 3 +2'
bad 'echo more >> "$FMA_S/one"; exec "$@"'; both "another size meanwhile" '1 the new archive is not right: one: another size +4'
bad 'mkdir "$FMA_S/docs/m$$"; exec "$@"'; both "an entry more" '1 the new archive is not right: docs/m*: it should not be there +4'
bad ''
for i in 1 2 4; do AT=$i DO=tjob.cancel; if (( i == 2 )); then both "Esc after the run 2" '2 +2'; else REPL=(); pk_ "$N" docs; stays "Esc after the run $i" "2 +$i"; fi; AT=0; done

kt_test_section "040: the name has come meanwhile"
REPL=(); NB='1 something has this name by now, and it is not replaced +4'
AT=4 DO='echo theirs > "$A/$N"'; pk_ "$N" docs; AT=0
r=$R; hold_ "$F"; R=$r; stays "a file" "$NB"
is "... it is theirs" "$(<"$A/$N")|$(ls -A "$A" | LC_ALL=C tr '\n' ' ')" "theirs|$N $F "
rm -- "$A/$N"; AT=4 DO='mkdir "$A/$N"'; pk_ "$N" docs; AT=0
is "a folder, and nothing comes into it" "$R|$(ls -A "$A/$N")" "$NB|"; rmdir "$A/$N"
hold_ "$F"
AT=4 DO='touch -t 200101010101 "$A/$F"'; REPL=("${YES[@]}"); pk_ "$F" docs; AT=0
stays "the one to replace is another by now" '1 the archive has changed meanwhile +4'
REPL=(); pk_ "$F" docs; YES=(replace "$SEEN")

kt_test_section "040: the rename"
mkdir "$TMP/bin"
export MV_LOG=$TMP/mv.log MV_REAL MV_BAD=0 MV_HOW=''
MV_REAL=$(type -P mv)
printf '#!%s\n' "$BASH" > "$TMP/bin/mv"
cat >> "$TMP/bin/mv" <<'MV'
echo "$*" >> "$MV_LOG"
if (( $(wc -l < "$MV_LOG") <= MV_BAD )); then
    if [[ $MV_HOW == lie ]]; then exit 0; fi
    echo "mv: cannot move 'x' to 'y': Device or resource busy" >&2
    exit 1
fi
exec "$MV_REAL" "$@"
MV
chmod +x "$TMP/bin/mv"
PATH=$TMP/bin:$PATH; hash -r
mv_() { : > "$MV_LOG"; MV_BAD=$1 MV_HOW=$2; pk_ "$3" one; R+=" mv $(grep -c . "$MV_LOG")"; }
OWN=$__FV_FA_WIN OB='another program may have it open +4 mv 4'
# (elsewhere than on Windows there are no rights to ask for)
if (( ! OWN )); then fv.fmarc._modeless() { return 1; }; fi
__FV_FA_WIN=1 REPL=()
mv_ 9 '' "$N"; stays "as on Windows: it fails for ever" "1 the new archive cannot get its name: $OB"
REPL=("${YES[@]}"); mv_ 9 '' "$F"; stays "... in the place of another" "1 the new archive cannot take its place: $OB"
__FV_FA_WIN=0 REPL=()
mv_ 9 '' "$N"; stays "as elsewhere: told at once" '1 the new archive cannot get its name: Device or resource busy +4 mv 1'
mv_ 9 lie "$N"; stays "status 0, and nothing done" '1 the new archive cannot get its name: the rename has failed +4 mv 1'
__FV_FA_WIN=1
mv_ 2 '' "$N"; r=$R; un_ "$K" "$A/$N"; is "it fails twice and works then" "$r|$REPLY" $'0 +4 mv 4|one=1\nmore\nmore '
__FV_FA_WIN=$OWN
fi
left; is "nothing is left" "$R" ''
kt_test_log "040_PackFault.sh completed"
