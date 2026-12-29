#!/usr/bin/env bash
# Readme - the example script of kcl/ttreecmp/README.md, run as the file has it: cut out from
# between its fences, only /path/to/kbool replaced. A whole copy goes into the target; a copy that is
# not whole is said to be so entry by entry and does not; nothing is left behind. With
# FM_TTREECMP_FILE the script's line `kk.uses ttreecmp` is made to load that copy.

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/tc_testlib.sh"
tc_init "$0" "$@"

README=$TJ_SUITE_DIR/../README.md
ROOT=${TJ_KBOOL%/kbool.sh}
SCRIPT=$TMP/copycheck.sh

# the fenced block that follows the one `<!-- example:` comment
marks=0 in=0 body='' line=''
while IFS= read -r line || [[ -n $line ]]; do
    line=${line%$'\r'}
    if [[ $line == '<!-- example:'* ]]; then marks=$(( marks + 1 )) in=1
    elif (( in == 1 )) && [[ $line == '```bash' ]]; then in=2
    elif (( in == 2 )) && [[ $line == '```' ]]; then in=3
    elif (( in == 2 )); then body+=${line//\/path\/to\/kbool/$ROOT}$'\n'; fi
done < "$README"
if [[ -n ${FM_TTREECMP_FILE-} ]]; then
    printf -v line 'source %q' "$TC_UNIT"
    body=${body/$'\nkk.uses ttreecmp\n'/$'\n'"$line"$'\n'}
fi
printf '%s' "$body" > "$SCRIPT"
ok "README: one example, a whole fenced block" '(( marks == 1 && in == 3 )) && [[ $body == *ttreecmp.compare* && $body == *tjob.end* ]]' "$marks $in"
ok "the example parses" '"$BASH" -n "$SCRIPT"'

# run_it ARGS... - the script; RC, OUT, ERR
run_it() {
    RC=0
    env KFMT_NONCE="$NONCE" "$BASH" "$SCRIPT" "$@" </dev/null >"$TMP/out" 2>"$TMP/err" || RC=$?
    OUT=$(<"$TMP/out") ERR=$(<"$TMP/err")
}
stages() { local e; REPLY=''; tj_gl; for e in "$1"/.kcl-job-*; do REPLY+="${e##*/} "; done; tj_gl_off; }

SRC="$T/a tree"
tc_tree "$SRC" 'f:f 1=one' 'f:sub dir/-f2=two' 'f:sub dir/f3=three' f:big=0123456789 d:empty
mkdir -p -- "$T/dst" "$T/dst2" "$T/dst3"
tj_sum "$SRC" WANT

run_it "$SRC" "$T/dst"
ok "example: a whole copy is rc 0 and says what it is (4 files, 3 folders), nothing on stderr" '[[ $RC == 0 && -z $ERR && $OUT == "whole: 4 files, 3 folders" ]]' "$RC [$OUT] [$ERR]"
tj_sum "$T/dst/a tree" GOT
ok "example: the copy is the tree" '[[ $GOT == "$WANT" ]]' "[$GOT]"
stages "$T/dst"
ok "example: no private folder left" '[[ -z $REPLY ]]' "$REPLY"
run_it "$SRC" "$T/dst"
ok "example: a target that is there is rc 1" '[[ $RC == 1 && $ERR == *"is there" ]]' "$RC [$ERR]"
run_it "$SRC"
ok "example: one argument is the usage, rc 2" '[[ $RC == 2 && $ERR == usage:* ]]' "$RC [$ERR]"

# a cp that leaves one file out, cuts one short, makes a folder of a third and adds one, and says 0
RCP=$(type -P cp)
mkdir -- "$TMP/badcp"
{
    printf '#!%s\nRCP=%q\n' "$BASH" "$RCP"
    printf '%s\n' '"$RCP" "$@" || exit' 'd=${!#}"a tree"' 'rm -- "$d/f 1" "$d/sub dir/f3"' 'printf 0123 > "$d/big"' 'mkdir -- "$d/sub dir/f3"' 'printf x > "$d/new"' 'exit 0'
} > "$TMP/badcp/cp" && chmod +x "$TMP/badcp/cp"
PATH="$TMP/badcp:$PATH" run_it "$SRC" "$T/dst2"
WANTL=$'  big: another size\n  f\\ 1: missing in the copy\n  new: only in the copy\n  sub\\ dir/f3: another kind'
GOTL=$(printf '%s\n' "$OUT" | tail -n +2 | LC_ALL=C sort)
ok "example: a cp that says 0 and left things out: rc 1, the verdict in words" '[[ $RC == 1 && ${OUT%%$'"'\n'"'*} == "not whole: 1 missing in the copy; 1 of another kind in the copy; 1 of another size in the copy" ]]' "$RC [$OUT] [$ERR]"
ok "… each entry that differs with its word" '[[ $GOTL == "$WANTL" ]]' "[$GOTL]"
stages "$T/dst2"
ok "example: then nothing is in the target folder" '[[ -z $REPLY && ! -e "$T/dst2/a tree" ]]' "$REPLY"
# a cp that does nothing and fails
printf '#!%s\necho "cp: it broke" >&2; exit 1\n' "$BASH" > "$TMP/badcp/cp"
PATH="$TMP/badcp:$PATH" run_it "$SRC" "$T/dst3"
ok "example: a cp that fails and made nothing: rc 1, all of it missing, its message on stderr" '[[ $RC == 1 && $OUT == "not whole: 7 missing in the copy"* && $ERR == *"cp: it broke"* ]]' "$RC [$OUT] [$ERR]"
tj_sum "$SRC" GOT
ok "example: the source is as it was" '[[ $GOT == "$WANT" ]]' "[$GOT]"
rm -rf -- "${SRC:?}" "${T:?}/dst" "${T:?}/dst2" "${T:?}/dst3"

tj_untouched
