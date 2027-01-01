#!/usr/bin/env bash
# 036_Put.sh - the member Put on real archives: what is in them afterwards, by their own tool; what would be replaced is
# told first and nothing is done, and only that is replaced; what is refused.
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fma_testlib.sh"
fma_init "$(basename "$0" .sh)" "$@"
source "$FM_SUITE_DIR/fma_getlib.sh"
obj
source "$FM_SUITE_DIR/fma_chglib.sh"
mka tar.gz zip 7z
mkdir "$TMP/cwd"; cd "$TMP/cwd" || exit 1
NEW='n $(touch ran) %41'
mkdir -p "$S/docs/more/empty" "$S/keep" "$S/$NEW"
echo in2 > "$S/docs/in"; echo m > "$S/docs/more/-m"; echo n > "$S/$NEW/n"; echo b2 > "$S/a b"; echo d > "$S/deep"
for (( i = 1; i < 8; i++ )); do echo "$i" > "$S/f$i"; done

for K in "${KINDS[@]}"; do
    kt_test_section "036: $K"
    X=$A/x.$K
    at_ "$X"; keep_ "$X"
    put_ docs "$NEW" 'a b'; w=$SEEN; kept "$K: two are there: told, and nothing is done" '3 2 files: a b, docs/in~* +1'
    REPL=(replace "$w"); put_ docs "$NEW"; kept "$K: a yes to another question: told again" '3 1 file: docs/in~* +1'
    put_ docs "$NEW" 'a b'; r=$R; ents
    un_ "$K" "$X"; is "$K: a yes: these two, and the folders come together" "$r|$R|$REPLY" \
        "0 +4|0 \$(echo x) %41x a b docs keep $NEW|\$(echo x)=3 %41x=2 a b=b2 docs/ docs/in=in2 docs/more/ docs/more/-m=m docs/more/empty/ docs/sub/ docs/sub/deep=6 keep=4 $NEW/ $NEW/n=n "
    REPL=()
done
is "nothing was run, nothing is beside them" "$(ls -A "$TMP/cwd")|$(ls -A "$A" | grep -vc '^x\.')" "|0"

kt_test_section "036: into a folder, and what is refused"
if (( ! ${#KINDS[@]} )); then skip "a folder" "no tool that changes an archive"; else
K=${KINDS[0]} X=$A/x.${KINDS[0]}
at_ "$X" docs
put_ 'a b' f1 f2 f3 f4 f5 f6 f7; r=$R; ents; put_ f7 f6 f5 f4 f3 f2 f1 deep
is "no more than five names are told" "$r|$R" "0 +4|3 7 files: f1, f2, f3, f4, f5, ...~/f1//f2//f3//f4//f5//f6//f7/ +1"
P=${P%docs}; rd "$P"; keep_ "$X"
REPL=(replace /keep/)
put_ keep; kept "a folder over a file, though told to replace" '1 keep is a file in the archive, and a file is not replaced by a folder +1'
OWN=$S S=$TMP/s2; mkdir "$S"; echo f > "$S/docs"
put_ docs; S=$OWN; kept "a file over a folder" '1 docs is a folder in the archive, and a folder is not replaced by a file +1'
REPL=()
echo f > "$S/KEEP2"; echo g > "$S/A B"
if [[ $WIN == 1 || $OSTYPE == darwin* ]]; then put_ KEEP2 'A B'; kept "a name that differs only in its letters" '1 a b is there already +1'; fi
put_; r=$R; put_ a/b; r+="|$R"; put_ gone; kept "a name that is not there" '1 gone: *'
is "nothing, no name" "$r" '1 nothing is named|1 the tool cannot be asked for it'
S=$A; put_ "x.$K"; kept "the archive itself" "1 x.$K is the archive itself"
S=$TMP; put_ a; kept "a folder that holds it" '1 the new archive would lie in what is packed +1'
S=$OWN
if lns "$X" "$S/l"; then put_ l; r=$R; if [[ $r == 0* ]]; then ents; r+="|$R"; fi
    is "a link to it is a link, or a reason" "$(if [[ $r == '0 +4|'*' l'* || $r == '1 '* ]]; then echo ok; else echo "$r"; fi)" ok
else skip "a link" "none can be made here"; fi
fi
kt_test_log "036_Put.sh completed"
