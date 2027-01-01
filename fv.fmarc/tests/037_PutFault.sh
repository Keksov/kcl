#!/usr/bin/env bash
# 037_PutFault.sh - Put when the sources, the archive or the answer change meanwhile, when its tool fails, and on Esc: the
# archive is the old one to the byte; and the member Rename. The steps behind the command, for all changes: 033_ChangeFault.sh.
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fma_testlib.sh"
fma_init "$(basename "$0" .sh)" "$@"
source "$FM_SUITE_DIR/fma_getlib.sh"
obj
source "$FM_SUITE_DIR/fma_chglib.sh"
if one_; then
mkdir -p "$S/docs/more" "$S/late"
echo in2 > "$S/docs/in"; echo m > "$S/docs/more/m"; echo 1 > "$S/one"
# bad CODE - before the command that packs the words CODE are run, its folder is $FMA_S
BAD_DO=''
eval "t_w_$(declare -f tarchive.addJob)"
tarchive.addJob() {
    t_w_tarchive.addJob "$@" || return
    if [[ -n $BAD_DO ]]; then local -n __bw=${@: -1}; __bw=(sh -c "$BAD_DO"'; exec "$@"' sh "${__bw[@]}"); fi
}
bad() { BAD_DO=$1; }
export FMA_S=$S

kt_test_section "037: the sources change between the look at them and the packing"
at_ "$X"; keep_ "$X"
NR='the new archive is not right: '
bad 'echo more >> "$FMA_S/one"'; put_ one; kept "another size" "1 ${NR}one: another size +4"
bad 'echo x > "$FMA_S/late/x"'; put_ late; kept "a file more" "1 ${NR}late/x: it should not be there +4"
bad 'mv "$FMA_S/docs/more/m" "$FMA_S/gone"'; REPL=(replace /docs/in/); put_ docs; kept "a file less" "1 ${NR}docs/more/m: it is missing* +4"
bad 'mv "$FMA_S/one" "$FMA_S/was"; mkdir "$FMA_S/one"'; put_ one; kept "a folder now" "1 ${NR}one: another kind +4"
bad 'mv "$FMA_S/one" "$FMA_S/one2"'; put_ one; kept "gone" '1 * +2'
bad ''

kt_test_section "037: between the question and the answer"
REPL=(); put_ docs; w=$SEEN; echo k > "$S/docs/more/in"; mkdir -p "$S/docs/sub"; echo d > "$S/docs/sub/deep"
REPL=(replace "$w"); put_ docs; kept "a file more would be replaced: asked again, both told" '3 2 files: docs/in, docs/sub/deep* +1'
w=$SEEN; touch -t 200201010101 "$X"; REPL=(replace "$w"); put_ docs; KR+=' +1'; kept "the archive: no job" "$CR"
keep_ "$X"
for i in 1 2 3 4; do AT=$i DO=tjob.cancel; put_ docs; AT=0; kept "Esc after the run $i" "2 +$i"; done

kt_test_section "037: Rename"
# (a tar cannot: the zip then)
K=zip X=$A/r.zip
c Can rename "$P"; r=$R
if ! tarchive.can zip rename; then skip "a zip" "$RESULT"; else
pack_ zip "$X"
if [[ ${KINDS[0]} == tar ]]; then is "a tar: why not" "$r" '1 a tar cannot have an entry renamed: copy it out and in again'; fi
at_ "$X"; keep_ "$X"
ren_ keep 'a b'; kept "a name that is there" '1 a b is there already'
ren_ docs keep; r=$R; ren_ keep a/b; r+="|$R"; ren_ keep ''; r+="|$R"; ren_ none x; kept "a folder to it; no name; an entry that is not there" "$CR"
is "... their reasons" "$r" '1 keep is there already|1 one name is wanted, without a /|1 one name is wanted, without a /'
ren_ docs '$(touch ran) %'; r=$R; ents; r+="|$R"; P+='$(touch ran) %25'; rd "$P"; ren_ in IN; r+="|$R"; ents
un_ zip "$X"; is "a folder, and a file to other letters" "$r|$R|$REPLY" \
    '0 +3|0 $(echo x) $(touch ran) % %41x a b keep|0 +3|0 IN sub|$(echo x)=3 $(touch ran) %/ $(touch ran) %/IN=5 $(touch ran) %/sub/ $(touch ran) %/sub/deep=6 %41x=2 a b=1 keep=4 '
fi
fi
left "$O"; c Close; left "$O"; is "nothing is left" "$R$(ls -A "$A" | grep -v '^[xr]\.')" ''
kt_test_log "037_PutFault.sh completed"
