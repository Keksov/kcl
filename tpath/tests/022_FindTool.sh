#!/usr/bin/env bash
# 022_FindTool.sh - tpath.findTool and tpath.toolPath: which folders of a PATH
# list are searched (absolute ones only), which are Windows' (System32 /
# SysWOW64 in any case), what a tool is, and what the answer looks like.

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/../../../ktests/ktest.sh"

kt_test_init "FindTool" "$SCRIPT_DIR" "$@"

UNIT="$SCRIPT_DIR/../tpath.sh"
source "$UNIT"

TMP="$(cd "$(kt_fixture_tmpdir)" && pwd)"
F="$TMP/f"
mk() {   # FILE...: small executable scripts
    local f
    for f; do mkdir -p "${f%/*}"; printf '#!/bin/sh\nexit 0\n' > "$f"; chmod +x "$f"; done
}
mk "$F/a/tool" "$F/b/tool" "$F/b/other" "$F/w/System32/tool" "$F/w/SysWOW64/tool" "$F/u/SYSTEM32/tool" \
   "$F/w/System32/find" "$F/w/SysWOW64/find" "$F/a/find" "$F/with space/tool" "$F/g*/tool" "$F/~/tool" \
   "$F/s32/system32x/tool" "$F/rel/tool" "$F/rel/find" "$F/c/System32"/sub/tool
mkdir -p "$F/dirtool/tool" "$F/noexec" "$F/none" "$F/gx" "$F/dirfind/find"
printf x > "$F/noexec/tool"; chmod -x "$F/noexec/tool"

eq() {   # TITLE EXPECTED GOT
    kt_test_start "$1"
    if [[ $3 == "$2" ]]; then kt_test_pass ok; else kt_test_fail "[$3], expected [$2]"; fi
}
# ft NAME [LIST] - GOT = "rc RESULT"
ft() {
    local rc=0
    RESULT=__unset__
    tpath.findTool "$@" > "$TMP/out" 2>&1 || rc=$?
    GOT="$rc $RESULT"
    if [[ -s $TMP/out ]]; then GOT+=" printed[$(<"$TMP/out")]"; fi
}

kt_test_section "022: findTool"
ft tool "$F/a:$F/b"; eq "the first folder that has it" "0 $F/a/tool" "$GOT"
ft other "$F/a:$F/b"; eq "a later folder" "0 $F/b/other" "$GOT"
ft nosuch "$F/a:$F/b"; eq "none: rc 1 and RESULT=''" "1 " "$GOT"
ft tool ""; eq "an empty list: rc 1" "1 " "$GOT"
ft tool "$F/a/::"; eq "slashes at the end of an entry do not count" "0 $F/a/tool" "$GOT"
ft tool "$F/a///"; eq "... several of them" "0 $F/a/tool" "$GOT"
ft tool "$F/w/System32:$F/w/SysWOW64/:$F/u/SYSTEM32:$F/w/system32//:$F/b"
eq "Windows' folders, in any case and with slashes, are passed over" "0 $F/b/tool" "$GOT"
ft tool "$F/w/System32:$F/w/SysWOW64"; eq "only Windows' folders: rc 1" "1 " "$GOT"
ft tool "$F/s32/system32x"; eq "a name that only begins as Windows' one is searched" "0 $F/s32/system32x/tool" "$GOT"
ft tool "$F/c/System32/sub"; eq "... and a folder below one of them" "0 $F/c/System32/sub/tool" "$GOT"
ft tool "$F/dirtool:$F/noexec:$F/b"
if [[ ! -x $F/noexec/tool ]]; then eq "a directory and a file that is not executable are no tool" "0 $F/b/tool" "$GOT"
else kt_test_start "a file that is not executable"; kt_test_pass "SKIP: ENV every file is executable here"; fi
ft tool "$F/dirtool:$F/b"; eq "a directory is no tool" "0 $F/b/tool" "$GOT"
pushd "$F/rel" >/dev/null
ft tool ":.:./:../a:$F/none:"; eq "no empty and no relative entry is searched (the current folder has the tool)" "1 " "$GOT"
ft tool "::.:rel:$F/b"; eq "... the next absolute one is" "0 $F/b/tool" "$GOT"
popd >/dev/null
ft tool "$F/with space"; eq "a folder with a space" "0 $F/with space/tool" "$GOT"
ft tool "$F/g*"; eq "glob characters stay as they are" "0 $F/g*/tool" "$GOT"
ft tool "$F/g?"; eq "... and are not expanded" "1 " "$GOT"
oh=$HOME; HOME=$F/a; ft tool "~:$F/b"; HOME=$oh; eq "a ~ entry is relative: not expanded" "0 $F/b/tool" "$GOT"
ft tool "$F/~"; eq "a folder named ~" "0 $F/~/tool" "$GOT"
tname=''
for n in /*; do if [[ -x $n && ! -d $n ]]; then tname=${n#/}; break; fi; done
if [[ -n $tname ]]; then ft "$tname" /; eq "one slash between the folder / and the name" "0 /$tname" "$GOT"
else kt_test_start "the folder /"; kt_test_pass "SKIP: ENV no executable file in /"; fi
for n in '' a/b /bin/sh; do ft "$n" "$F/a"; eq "a malformed NAME [$n]: rc 2" "2 " "$GOT"; done
ft; eq "no NAME: rc 2" "2 " "$GOT"
ft tool "$F/a" x; eq "three arguments: rc 2" "2 " "$GOT"
op=$PATH; PATH="$F/w/System32:$F/b"; ft tool; PATH=$op
eq "PATHLIST defaults to \$PATH" "0 $F/b/tool" "$GOT"
out="$(bash -c "set -eu; source '$UNIT'; unset PATH; tpath.findTool tool >/dev/null || printf 'rc%s[%s]' \$? \"\$RESULT\"; tpath.toolPath >/dev/null; printf '[%s]' \"\$RESULT\"" 2>&1)"
eq "PATH unset, under set -eu: nothing found, an empty list" "rc1[][]" "$out"
out="$(tpath.findTool tool "$F/a"; printf .)"; eq "in a subshell: the value alone, once" "$F/a/tool." "$out"
out="$(tpath.findTool nosuch "$F/a" 2>&1; printf .)"; eq "a miss in a subshell prints nothing" "." "$out"
RESULT=''; REPLY=keep; tpath.findTool tool "$F/a"; eq "a direct call leaves REPLY alone" keep "$REPLY"

kt_test_section "022: toolPath"
tl() {   # [LIST] - GOT = "rc RESULT"
    local rc=0
    RESULT=__unset__
    tpath.toolPath "$@" > "$TMP/out" 2>&1 || rc=$?
    GOT="$rc $RESULT"
    if [[ -s $TMP/out ]]; then GOT+=" printed[$(<"$TMP/out")]"; fi
}
W=$F/w/System32 X=$F/w/SysWOW64/ A=$F/a B=$F/b
tl "$W:$A:$B"; eq "Windows' find first: that folder after all the others" "0 $A:$B:$W" "$GOT"
tl "$W:$A:$X:$B"; eq "each group in its order" "0 $A:$B:$W:$X" "$GOT"
tl "$A:$W:$B"; eq "another find first: as it is" "0 $A:$W:$B" "$GOT"
tl "$B:$W"; eq "Windows' find is the first one though another folder stands before" "0 $B:$W" "$GOT"
tl "$B:$X:$A"; eq "... moved behind" "0 $B:$A:$X" "$GOT"
tl "$W:$B"; eq "no other find at all: still moved" "0 $B:$W" "$GOT"
tl "$B:$F/none"; eq "no find anywhere: as it is" "0 $B:$F/none" "$GOT"
tl "$F/dirfind:$W:$B"; eq "a directory named find is no find" "0 $F/dirfind:$B:$W" "$GOT"
tl ""; eq "an empty list" "0 " "$GOT"
tl "$W::.:$B:"; eq "empty and relative entries and a trailing ':' are kept, in their places" "0 :.:$B::$W" "$GOT"
tl "$W:~:\$HOME:$F/g*:$F/with space:"
eq "nothing is expanded or lost" "0 ~:\$HOME:$F/g*:$F/with space::$W" "$GOT"
tl "$W"; eq "one entry, Windows'" "0 $W" "$GOT"
pushd "$F/rel" >/dev/null
tl ".::$W:$B"; eq "a find in the current folder does not count: not searched" "0 .::$B:$W" "$GOT"
popd >/dev/null
tl "rel/System32:$W:$B"; eq "a relative entry is not one of Windows' folders: it keeps its place" "0 rel/System32:$B:$W" "$GOT"
tl "$F/u/SYSTEM32:$W:$B"; eq "upper case is Windows' folder too" "0 $B:$F/u/SYSTEM32:$W" "$GOT"
op=$PATH; PATH="$W:$B"; tl; PATH=$op; eq "PATHLIST defaults to \$PATH" "0 $B:$W" "$GOT"
out="$(tpath.toolPath "$W:$B"; printf .)"; eq "in a subshell: the value alone, once" "$B:$W." "$out"
