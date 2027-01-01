#!/usr/bin/env bash
# Contract - the kcl-wide contract for this unit (kcl/README.md section 1): it loads, and re-loads,
# under `set -eu`, and loads no fv.* unit; a member is silent and answers through RESULT; inside
# `$( )` the value is printed once; the caller's shell is the same after each member, the answers do
# not depend on it, and no name is left behind.
source "$(dirname "${BASH_SOURCE[0]}")/trm_testlib.sh"
t_init Contract "$0" "$@"

kt_test_start "the unit source parses"
if err="$(bash -n "$UNIT" 2>&1)"; then kt_test_pass ok; else kt_test_fail "$err"; fi

expect_clean() {   # TITLE SNIPPET
    local out rc err
    kt_test_start "$1"
    out="$(cd "$TMP" && "$BASH" -c "set -eu
source '$UNIT'
$2
printf OK" 2>"$TMP/setu.err")"; rc=$?
    err="$(<"$TMP/setu.err")"
    if [[ $rc -eq 0 && $out == OK && -z $err ]]; then kt_test_pass ok; else kt_test_fail "rc=$rc out='$out' stderr='$err'"; fi
}
mkdir "$TMP/d" "$TMP/d/sub"; printf abc > "$TMP/d/a b"; : > "$TMP/d/"$'\303\251'
expect_clean "the unit loads under set -eu" ":"
expect_clean "loading it twice is a no-op" "source '$UNIT'"
expect_clean "it can be forgotten and loaded again, with a connection there" "
TRemote.new r; r.Init h; r.Connect
kk.unit --forget tremote
source '$UNIT'
r.List '$TMP/d' A; [ \"\$RESULT\" = 3 ]; r.delete"
expect_clean "every member under set -eu, set -C and set -f" '
set -Cf
TRemote.new r; r.Init me@h:22; [ "$RESULT" = me@h:22 ]
r.IsReady || [ "$?" = 1 ]
r.Start; declare -a W=() N=(); r.WaitJob W; : >| o
go() { : >| o; tjob.new; tjob.add -o "$PWD/o" "${W[@]}"; tjob.run; tjob.end; }
go; r.WaitRead "$PWD/o"; r.IsReady
r.ListJob "$PWD/d" W; go; r.ListRead "$PWD/o" A; [ "$RESULT${A_name[0]}" = "3a b" ]
r.CountJob "$PWD/d" N W; go; r.CountRead "$PWD/o"; [ "$RESULT" = "2 1 0 3 0" ]
r.List "$PWD/d" A; r.Count "$PWD/d" A_name; r.Connect; r.Close; r.Close; r.delete'
expect_clean "a failing call returns to the caller under set -e" '
TRemote.new r
r.Init a b || [ "$?" = 2 ]
r.Init -x || [ "$?" = 1 ]
r.Start || [ "$?" = 1 ]
r.Connect || [ "$?" = 1 ]
r.IsReady || [ "$?" = 1 ]
r.WaitJob W || [ "$?" = 1 ]
r.WaitRead o || [ "$?" = 1 ]
r.ListJob / W || [ "$?" = 1 ]
r.ListRead o A || [ "$?" = 1 ]
r.CountJob / W V || [ "$?" = 1 ]
r.CountRead o || [ "$?" = 1 ]
r.List / A || [ "$?" = 1 ]
r.Count / W || [ "$?" = 1 ]
r.Init h; FS_SAY=no r.Connect || [ "$?" = 1 ]
r.Connect; r.List /nope A || [ "$?" = 1 ]; r.delete'

kt_test_start "it loads no fv.* unit"
out="$("$BASH" -c "source '$UNIT'; printf '%s ' \"\${!__KK_UNITS[@]}\"" 2>&1)"
if [[ " $out " == *" tremote "* && $out != *fv.* ]]; then kt_test_pass "$out"; else kt_test_fail "$out"; fi

kt_test_start "a bare environment gets a UTF-8 LC_CTYPE at load"
out="$(env -u LC_ALL -u LC_CTYPE -u LANG "$BASH" -c "source '$UNIT'; printf %s \"\${LC_CTYPE:-}\"" 2>&1)"
if [[ $out == C.UTF-8 ]]; then kt_test_pass ok; else kt_test_fail "[$out]"; fi

kt_test_section "001: the answers"
out="$(TRemote.new r; r.Init me@h; printf .)"; is "\$( ) prints the value once" "$out" me@h.
out="$(TRemote.new r; r.Init h: || printf .)"; is "... the reason once" "$out" "the port is a number from 1 to 65535."
out="$(TRemote.new r; r.Init h >/dev/null; r.Connect; printf .; r.List "$TMP/d" A; printf .; r.Close)"; is "... how many entries, once" "$out" .3.
class TCaller
    public
        var    name
        proc   Go
end
TCaller.Go() { name=mine; r.List "$TMP/d" "$1"; GOT=$name$RESULT; }
build TCaller
TCaller.new caller
TRemote.new r; r.Init h; r.Connect
declare -a G_name=()
caller.Go G
is "from inside a method: the arrays are the caller's, its field stays" "${G_name[0]} $GOT" 'a b mine3'
caller.delete
call r.List "$TMP/d" __trm_x; is "malformed: a name of the unit's own" "$R" '2 |old'
tjob.new; call r.List "$TMP/d" A; is "List with a job open" "$R" '1 a job of tjob is open: take the Job and Read members|'; tjob.end
call r.IsReady; is "... the connection is the same" "$R" '0 old|old'
r.delete

kt_test_section "001: the caller's shell"
source "$TRM_TESTS/trm_states.sh"
st "nocasematch" 'shopt -s nocasematch'
st "failglob, nullglob, dotglob, extglob" 'shopt -s failglob nullglob dotglob extglob'
st "set -eu, pipefail, inherit_errexit, nocasematch" 'set -euo pipefail; shopt -s inherit_errexit nocasematch'
st "-f -C -a -m" 'set -fCam'
st "-o posix" 'POSIX=1'
t_done
kt_test_log "001_Contract.sh completed"
