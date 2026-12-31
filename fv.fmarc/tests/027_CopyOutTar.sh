#!/usr/bin/env bash
# 027_CopyOutTar.sh - F5 out of a tar: names for a shell or a program, a merge with a folder of the
# target out of folders that nobody may write to, a file that is there (Skip), a device, Esc
# while the tool runs. The rest: 025_CopyOut.sh.
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fma_testlib.sh"
fma_init "$(basename "$0" .sh)" "$@"
source "$FM_SUITE_DIR/fma_cplib.sh"
source "$FM_TESTS_DIR/fm_joblib.sh"
arcs "$L" <<'ARCS'
{ th d/ 5 '' '' 555; th d/in/ 5 '' '' 555; th d/in/x 0 '' new 444; th d/f 0 '' data; th h 1 d/f; th dev 3; th -rf 0 '' 4; th '$(touch hit)' 0 '' 3; th '*' 0 '' 6; th "it's" 0 '' 7; tend; } > t.tar
{ th $'l\nf' 0 '' 1; th ok 0 '' 2; tend; } > ctl.tar
ARCS

obj
if ! ktool.gnu tar; then skip "tars" "no GNU tar"; else
kt_test_section "027: a tar"
F d dev h -rf '$(touch hit)' "it's"
ON_T='mkdir -p d/in; echo mine > d/in/y; echo old > h'
cp_ "${TAR[@]}" "${STEPS_[@]}" "${F5[@]}" 'key kbChar s' "$W" "$ESC" 'run pan 1'
on 1
c5 "names for a shell, a merge out of folders without w, a hard link, a file that is there (Skip all), a device" \
    '[[ $T_ == "\$(touch hit)=3 -rf=4 d/ d/f=data d/in/ d/in/x=new d/in/y=mine h=old it'\''s=7 keep=keep " && $MARKS == 2 && $ERR == "Copied 5 dev=a device, a pipe or a socket|"*";" ]] &&
        [[ -z $(find "$TMP" -name hit) ]]'
if ( : > "$TMP/cwd/"$'l\nf' ) 2>/dev/null && [[ -f $TMP/cwd/$'l\nf' ]]; then
    F $'l\nf'
    cp_ 'run fv.fm._focus 0 ctl.tar' "$ENTER" "$W" "${STEPS_[@]}" "${F5[@]}"
    c5 "a line feed in a name" '[[ $T_ == "keep=keep l"?"f=1 " && -z $ERR$Q ]]'
else skip "a line feed" "no such name here"; fi

kt_test_section "027: a cancel"
cat > "$TMP/hold" <<'EOT'
#!/usr/bin/env bash
echo "$BASHPID" >> "$T_PIDS"
while [[ ! -e $1 ]] && (( SECONDS < 25 )); do sleep 0.05; done
exec "${@:2}"
EOT
HELD=''
eval "t_j_$(declare -f tjob.add)"
tjob.add() {
    local -a a=()
    a=("$@")
    if [[ -n $HELD && $1 == -o ]]; then a=("${@:1:3}" bash "$TMP/hold" "$FLAG" "${@:4}"); fi
    t_j_tjob.add "${a[@]}"
}
LIM=$(( SECONDS + 40 ))
UP_='run if (( SECONDS < LIM )) && [[ ! -s $TMP/boxes || ${__FV_FM_JB[dlg]-} == "" ]]; then SI=$(( SI - 1 )) RESULT=evNothing; return 0; fi'
F h
rm -f -- "$TMP/boxes" "$T_PIDS"
cp_ "${TAR[@]}" "${STEPS_[@]}" 'key kbIns' 'run HELD=1' "$V" "$ENTER" "$UP_" 'snap box' "$ESC" "$W" 'run jb x' 'run pan 1'
load box; on 1; { IFS= read -r -d '' JB_ < "$TMP/jb.x" || :; }
c5 "Esc in the box of the job: no word, nothing there, the mark stays" '[[ $T_ == "keep=keep " && -z $ERR$Q$ASK && $MARKS == 1 && $TXT == *"Unpacking t.tar"* && $JB_ == "$CLEAN" ]]'
fi
kt_test_log "027_CopyOutTar.sh completed"
