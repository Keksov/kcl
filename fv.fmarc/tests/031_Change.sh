#!/usr/bin/env bash
# 031_Change.sh - the members Remove and MakeDir on real archives: what is gone and what has come, by the archive's own
# tool; the list of the object is the new one without a second look; what is refused before a job.
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fma_testlib.sh"
fma_init "$(basename "$0" .sh)" "$@"
source "$FM_SUITE_DIR/fma_getlib.sh"
obj
source "$FM_SUITE_DIR/fma_chglib.sh"
mka tar.gz zip 7z
mkdir "$TMP/cwd"; cd "$TMP/cwd" || exit 1

NEW='n $(touch ran) %41'
for K in "${KINDS[@]}"; do
    kt_test_section "031: $K"
    at_ "$A/x.$K" docs
    rm_ in; r=$R; ents; is "$K: a file of a folder" "$r|$R" "0 +3|0 sub"
    md_ "$NEW"; r=$R; ents; is "$K: a folder in it" "$r|$R" "0 +4|0 $NEW sub"
    r=''; for n in sub "$NEW" a/b '' . ..; do md_ "$n"; r+="$R|"; done
    W='1 one name is wanted, without a /|'
    is "$K: refused, no job" "$r" "1 sub is there already|1 $NEW is there already|$W$W$W$W"
    P=${P%docs}; rd "$P"
    rm_ 'a b' '%41x' '$(echo x)'; r=$R; ents; is "$K: three at the top" "$r|$R" "0 +3|0 docs keep"
    un_ "$K" "$A/x.$K"; is "$K: what its tool finds in it" "$REPLY" "docs/ docs/$NEW/ docs/sub/ docs/sub/deep=6 keep=4 "
    GN=(); RUNS=0; c Remove "$P" GN; r=$R; rm_ keep none; r+="|$R"; P+=docs; rm_ sub
    is "$K: nothing named, a name that is not there, another folder than the rows are of" "$r|$R" \
        "1 nothing is named|1 the archive has changed: Ctrl+R|1 the archive has changed: Ctrl+R"
    left "$O"; c Close; left "$O"; is "$K: nothing is left" "$R" ''
done
is "nothing was run, nothing is beside them" "$(ls -A "$TMP/cwd")|$(ls -A "$A" | grep -vc '^x\.')" "|0"

kt_test_section "031: names with a line feed"
if ! ktool.gnu tar; then skip "a tar" "no GNU tar"; else
arcs "$A" <<'ARCS'
{ th $'l\nf/' 5 '' '' 755; th $'l\nf/a' 0 '' A; th $'l\nf/-b' 0 '' B; tend; } > lf.tar
ARCS
at_ "$A/lf.tar" 'l%0Af'
rm_ -b; r=$R; ents; r+="|$R"; md_ $'-n\nx'; r+="|$R"; ents; is "a tar" "$r|$R" "0 +3|0 a|0 +4|0 -n<L>x a"
fi
kt_test_log "031_Change.sh completed"
