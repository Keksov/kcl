#!/usr/bin/env bash
# 033_ChangeFault.sh - a change that goes wrong: a tool that fails, or lies with status 0, at each step; a file that
# another program changes meanwhile; an Esc; a rename that cannot be done. Each time the archive is the old one to the
# byte, and nothing is left beside it. The tools are the real ones, with what goes wrong put around them.
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fma_testlib.sh"
fma_init "$(basename "$0" .sh)" "$@"
source "$FM_SUITE_DIR/fma_getlib.sh"
obj
source "$FM_SUITE_DIR/fma_chglib.sh"
# (one `if` to the end: an `exit` is an aborted file for the runner)
if one_; then

# bad STEP CODE - at STEP (delete add test list) the words of the command are `sh -c CODE sh WORDS`; '' none
BAD_AT='' BAD_DO=''
bad() { BAD_AT=$1 BAD_DO=$2; }
for s in delete add test list; do
    eval "t_w_$(declare -f tarchive.${s}Job)"
    eval "tarchive.${s}Job() {
        t_w_tarchive.${s}Job \"\$@\" || return
        if [[ \$BAD_AT == $s ]]; then local -n __bw=\${@: -1}; __bw=(sh -c \"\$BAD_DO\" sh \"\${__bw[@]}\"); fi
    }"
done
at_ "$X"; keep_ "$X"
NW='the new archive is not whole: '

kt_test_section "033: a tool that fails"
bad delete '"$@"; exit 3'; rm_ keep; kept "the command, though all is written" '1 the tool ended with status 3 +1'
bad delete 'echo "tar: bad day" >&2; exit 1'; rm_ keep; kept "... what it says" '1 tar: bad day +1'
bad delete 'echo "cat: write error: No space left on device" >&2; exit 1'; rm_ keep; kept "a full disk" '1 the disk is full +1'
bad delete 'exit 0'; rm_ keep; kept "status 0, and no file" "1 ${NW}* +1"
bad test '"$@"; exit 2'; rm_ keep; kept "the test" "1 ${NW}the tool ended with status 2 +2"
bad list '"$@"; exit 2'; rm_ keep; kept "the list" "1 ${NW}* +3"

kt_test_section "033: status 0, and it is wrong"
# (the last line of `"$@"` is done, and then its OUT is made another)
OUT='o=$(echo "$FMA_ST"/.k*-job-*/new.'"$K"'); '
export FMA_ST=$A FMA_FEW=$TMP/few.$K FMA_X=$TMP/all.$K
cp "$X" "$FMA_X"; pack_ "$K" "$FMA_FEW" docs 'a b' '%41x'
CUT=700; if [[ $K == zip ]]; then CUT=300; fi
bad delete '"$@" && '"$OUT"'head -c '$CUT' "$o" > "$o.c" && mv -f "$o.c" "$o"'; rm_ keep; kept "a broken archive" "1 ${NW}* +2"
NR='the new archive is not right: '
bad delete '"$@" && '"$OUT"'cp "$FMA_FEW" "$o"'; rm_ keep; kept "an entry too few" "1 ${NR}* +3"
bad delete '"$@" && '"$OUT"'cp "$FMA_X" "$o"'; rm_ keep; kept "one too many" "1 ${NR}*keep* +3"
bad add '"$@" && '"$OUT"'cp "$FMA_X" "$o"'; md_ new; kept "MakeDir: no folder in it" "1 ${NR}*new* +4"
bad '' ''

kt_test_section "033: another program writes to it"
AT=3 DO='touch -t 200101010101 "$X"'
rm_ keep; AT=0
KR+=' +1'; kept "while it was made" '1 the archive has changed meanwhile +3'
keep_ "$X"; touch -t 200201010101 "$X"; rm_ keep; KR+=' +1'; kept "before it: no job" "$CR"

kt_test_section "033: Esc"
keep_ "$X"
for i in 1 2 3; do AT=$i DO=tjob.cancel; rm_ keep; AT=0; kept "after the run $i" "2 +$i"; done

kt_test_section "033: the rename"
mkdir "$TMP/bin"
export MV_LOG=$TMP/mv.log MV_REAL MV_BAD=0 MV_HOW=''
MV_REAL=$(type -P mv)
printf '#!%s\n' "$BASH" > "$TMP/bin/mv"
cat >> "$TMP/bin/mv" <<'MV'
echo "$*" >> "$MV_LOG"
n=$(wc -l < "$MV_LOG")
if (( n <= MV_BAD )); then
    if [[ $MV_HOW == lie ]]; then exit 0; fi
    if [[ $MV_HOW == touch ]]; then touch -t 200301010101 "${@: -1}"; fi
    echo "mv: cannot move 'x' to 'y': Device or resource busy" >&2
    exit 1
fi
exec "$MV_REAL" "$@"
MV
chmod +x "$TMP/bin/mv"
PATH=$TMP/bin:$PATH; hash -r
mv_() { : > "$MV_LOG"; MV_BAD=$1 MV_HOW=${2-}; rm_ keep; R+=" mv $(grep -c . "$MV_LOG")"; }
NP='1 the new archive cannot take its place: ' OWN=$__FV_FA_WIN
# (elsewhere than on Windows there are no rights to ask for)
if (( ! OWN )); then fv.fmarc._modeless() { return 1; }; fi
__FV_FA_WIN=1
mv_ 9; kept "as on Windows: it fails for ever" "${NP}another program may have it open +3 mv 4"
mv_ 9 touch; KR+=' +1'; kept "... the file is changed between two tries" '1 the archive has changed meanwhile +3 mv 1'
__FV_FA_WIN=0
keep_ "$X"; mv_ 9; kept "as elsewhere: told at once" "${NP}Device or resource busy +3 mv 1"
mv_ 9 lie; kept "status 0, and nothing done" "${NP}the rename has failed +3 mv 1"
__FV_FA_WIN=1
mv_ 2; r=$R; ents; is "it fails twice and works then" "$r|$R|$(ls -A "$A")" "0 +3 mv 3|0 \$(echo x) %41x a b docs|x.$K"
__FV_FA_WIN=$OWN
fi
kt_test_log "033_ChangeFault.sh completed"
