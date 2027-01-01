#!/usr/bin/env bash
# fma_getlib.sh - what the tests of Get share. Not a test file. Sourced after fma_init.
#
#   g PLACE NAME...   Get into D, a new empty folder each time; R = `rc RESULT / TREE / WHYS`: TREE what is in D, in byte
#                     order, a folder with a `/` behind it, a link with a `@`, a file with `=` and what is in it;
#                     WHYS `I:WHY[I]|` each. Something left beside D: it follows. MODE_: the rights of the first folder
#   can_ NAME         rc 0: a file can have this name here
#   AT DO             the shell text DO is run after the run number AT of a job (1: that of the unpacking); RUNS: how many
D='' GNO=0 MODE_=''
CR='1 the archive has changed: Ctrl+R'
AT=0 DO='' RUNS=0
eval "tg_$(declare -f tjob.run)"
tjob.run() {
    local r=0 s
    tg_tjob.run "$@" || r=$?
    s=$RESULT
    RUNS=$(( RUNS + 1 ))
    if (( RUNS == AT )); then
        eval "$DO"
        if tjob.isCancelled; then r=1 s=''; fi
    fi
    RESULT=$s
    return "$r"
}
tree_() {
    local f t=''
    MODE_=''
    while IFS= read -r f; do
        f=${f#./} f=${f//$'\001'/$'\n'}
        if [[ -L $D/$f ]]; then t+="$f@ "
        elif [[ -d $D/$f ]]; then
            t+="$f/ "
            if [[ -z $MODE_ ]]; then MODE_=$(command ls -ld -- "$D/$f"); MODE_=${MODE_:0:10}; fi
        else t+="$f=$(<"$D/$f") "; fi
    done < <(cd -- "$D" && find . ! -name . -print0 | LC_ALL=C tr '\n\0' '\001\n' | LC_ALL=C sort)
    REPLY=$t
}
g() {
    local p=$1 i r
    shift
    GNO=$(( GNO + 1 ))
    D=$TMP/o/$GNO/D
    mkdir -p -- "$D"
    GN=("$@") GW=(old old old) RUNS=0
    c Get "$p" GN "$D" GW
    r=$R
    tree_
    r+=" / $REPLY/ "
    for i in "${!GW[@]}"; do r+="$i:${GW[i]}|"; done
    i=$(command ls -A -- "$TMP/o/$GNO")
    if [[ $i != D ]]; then r+=" LEFT $i"; fi
    if tjob.isOpen; then r+=' A JOB'; fi
    sh "$r"
}
can_() {
    mkdir -p -- "$TMP/can"
    { : > "$TMP/can/$1"; } 2>/dev/null && [[ -f $TMP/can/$1 ]]
}
# t WHAT WANT - R is WANT, a pattern
t() { kt_test_start "$1"; if [[ $R == $2 ]]; then kt_test_pass ok; else kt_test_fail "$1: [$R] want [$2]"; fi; }
