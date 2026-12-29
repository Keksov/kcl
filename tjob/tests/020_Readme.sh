#!/usr/bin/env bash
# Readme - the example script of kcl/tjob/README.md, run as the file has it: cut out from
# between its fences, only /path/to/kbool replaced. It copies, it refuses a target that is
# there, it leaves nothing behind when cp fails, and a signal cancels it. With FM_TJOB_FILE
# the script's line `kk.uses tjob` is made to load that copy (a unit of that name cannot be
# loaded first and asked for by name again).

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/tj_testlib.sh"
tj_init "$0" "$@"

README=$TJ_TESTS_DIR/../README.md
ROOT=${TJ_KBOOL%/kbool.sh}
SCRIPT=$TMP/copytree.sh

# the fenced block that follows the one `<!-- example:` comment
marks=0 in=0 body='' line=''
while IFS= read -r line || [[ -n $line ]]; do
    line=${line%$'\r'}
    if [[ $line == '<!-- example:'* ]]; then marks=$(( marks + 1 )) in=1
    elif (( in == 1 )) && [[ $line == '```bash' ]]; then in=2
    elif (( in == 2 )) && [[ $line == '```' ]]; then in=3
    elif (( in == 2 )); then body+=${line//\/path\/to\/kbool/$ROOT}$'\n'; fi
done < "$README"
if [[ -n ${FM_TJOB_FILE-} ]]; then
    printf -v line 'source %q' "$TJ_UNIT"
    body=${body/$'\nkk.uses tjob\n'/$'\n'"$line"$'\n'}
fi
printf '%s' "$body" > "$SCRIPT"
ok "README: one example, a whole fenced block" '(( marks == 1 && in == 3 )) && [[ $body == *tjob.new* && $body == *tjob.end* ]]' "$marks $in"
ok "the example parses" '"$BASH" -n "$SCRIPT"'

# run_it ARGS... - the script; RC, $TMP/out, $TMP/err
run_it() {
    RC=0
    env KFMT_NONCE="$NONCE" "$BASH" "$SCRIPT" "$@" </dev/null >"$TMP/out" 2>"$TMP/err" || RC=$?
    OUT=$(<"$TMP/out") ERR=$(<"$TMP/err")
}
# (no staging folder of the example's, whose MARK is the default one)
stages() { local e; REPLY=''; tj_gl; for e in "$1"/.kcl-job-*; do REPLY+="${e##*/} "; done; tj_gl_off; }

SRC="$T/a tree"
mkdir -p -- "$SRC/sub dir" "$T/dst" "$T/dst2"
printf one > "$SRC/f 1"
printf two > "$SRC/sub dir/-f2"
printf three > "$SRC/sub dir/f3"
tj_sum "$SRC" WANT

run_it "$SRC" "$T/dst"
ok "example: a copy is rc 0 and says so, nothing on stderr" '[[ $RC == 0 && -z $ERR && $OUT == *"copied to $T/dst/a tree" ]]' "$RC [$OUT] [$ERR]"
tj_sum "$T/dst/a tree" GOT
ok "example: the copy is the tree" '[[ $GOT == "$WANT" ]]' "[$GOT]"
ok "example: progress lines N of M, M the entries of the tree (5)" 'grep -q "^5 of 5$" "$TMP/out"' "$OUT"
stages "$T/dst"
ok "example: no staging folder left" '[[ -z $REPLY ]]' "$REPLY"

printf mine > "$T/dst/a tree/mine"
run_it "$SRC" "$T/dst"
ok "example: a target that is there is rc 1 and left as it is" '[[ $RC == 1 && $ERR == *"is there" && -f "$T/dst/a tree/mine" ]]' "$RC [$ERR]"
run_it "$SRC"
ok "example: one argument is the usage, rc 2" '[[ $RC == 2 && $ERR == usage:* ]]' "$RC [$ERR]"

# a cp that writes a part of the tree and fails
mkdir -- "$TMP/badcp"
{
    printf '#!%s\n' "$BASH"
    printf '%s\n' 'd=${!#}; mkdir -- "$d/a tree"; printf part > "$d/a tree/part"; echo "cp: it broke" >&2; exit 1'
} > "$TMP/badcp/cp" && chmod +x "$TMP/badcp/cp"
PATH="$TMP/badcp:$PATH" run_it "$SRC" "$T/dst2"
ok "example: a cp that fails is rc 1 with its message" '[[ $RC == 1 && $ERR == *"cp: it broke"* ]]' "$RC [$ERR]"
stages "$T/dst2"
ok "example: then nothing is in the target folder" '[[ -z $REPLY && ! -e "$T/dst2/a tree" ]]' "$REPLY"

# a signal cancels: a cp that sleeps before each item
tj_slow_cp "$TMP/slow" "$LONG" || exit 1
# cancel_by TITLE SIG GROUP - SIG to the script (GROUP 1: to its process group, as a
# terminal's Ctrl+C does) once cp is at work
cancel_by() {
    local p e target
    : > "$TMP/slow/slow.log"
    mkdir -p -- "$T/c-$2"
    set -m
    env KFMT_NONCE="$NONCE" PATH="$TMP/slow:$PATH" "$BASH" "$SCRIPT" "$SRC" "$T/c-$2" </dev/null >"$TMP/out" 2>"$TMP/err" &
    p=$!
    set +m
    printf '%s' "$p" > "$R/script.pid"
    e=$(( ${EPOCHREALTIME//[!0123456789]/} + 30000000 ))
    while [[ ! -s $TMP/slow/slow.log ]] && t_alive "$p" && (( ${EPOCHREALTIME//[!0123456789]/} < e )); do sleep 0.05; done
    stages "$T/c-$2"
    ok "$1: cp at work in a staging folder" '[[ -s $TMP/slow/slow.log && -n $REPLY ]]' "$REPLY"
    target=$p
    if (( $3 )); then target=-$p; fi
    kill -"$2" -- "$target" 2>/dev/null
    if ! t_gone "$R/script.pid"; then kill -KILL "$p" 2>/dev/null; fi
    RC=0
    wait "$p" || RC=$?
    ERR=$(<"$TMP/err")
    ok "$1: rc 130 and the word cancelled" '[[ $RC == 130 && $ERR == *cancelled* ]]' "$RC [$ERR]"
    stages "$T/c-$2"
    ok "$1: no target and no staging folder" '[[ -z $REPLY && ! -e "$T/c-$2/a tree" ]]' "$REPLY"
    t_clear
    ok "$1: no process left" '[[ -z $REPLY ]]' "$REPLY"
    rm -f -- "$R/script.pid"
}
cancel_by "example: SIGTERM" TERM 0
cancel_by "example: SIGHUP" HUP 0
cancel_by "example: Ctrl+C (SIGINT to the group)" INT 1

tj_untouched
