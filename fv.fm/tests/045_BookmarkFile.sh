#!/usr/bin/env bash
# 045_BookmarkFile.sh - the file of the bookmarks and the session around them
# (the driver: fm_steplib.sh):
#   * the file, for this session only, read only, two sessions;
#   * nothing of it before the first Ctrl+D, nothing left after the session;
#   * 40x12, a resize, set -eu, a readonly LC_ALL, a unit that does not load.

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fm_testlib.sh"
fm_init "$(basename "$0" .sh)" "$@"
source "$FM_TESTS_DIR/fm_steplib.sh"

kt_test_section "045: the file"
SS=$S
S=''
run "${add[@]}" 'snap 1' "$ENTER" "$CD" 'snap m' "$ESC"
load 1; a=$FLAT
load m
ok 'settings off: a list for this session' '[[ $a == *session* && $TXT == *"o  one "* ]]'
# (asked first: a unit that takes /dev/null for a file must not write one into /dev)
a=$(__FV_FM_CFG=/dev/null; RESULT=none; fv.fm.bookmarkFile; printf '%s' "$RESULT")
if [[ -z $a ]]; then
    S=/dev/null
    run "${add[@]}" 'snap 1' "$ENTER" "$CD" 'snap m' "$ESC"
    load 1; a=$FLAT
    load m
    ok '/dev/null: the same, and no file beside it' '[[ $a == *session* && $TXT == *"o  one "* && ! -e /dev/null.bookmarks ]]'
else
    kt_test_start '/dev/null: a list for this session'
    kt_test_fail "$a"
fi
S=$SS RO=1
marks Beta b "$A/beta"
infile; c=$FILE
run "${add[@]}" 'snap 1' "$ENTER" "$CD" 'snap m' 'type b'
RO=''
infile
load 1; a=$FLAT
load m
ok 'a read only session: the bookmarks are there, one more is for this session only' '[[ $a == *session* && $TXT == *"b  Beta "*"o  one "* && $FILE == "$c" && ${ST[0]} == "$A/beta" ]]'
# (a second session: a bash of its own, while this one runs)
cat > "$TMP/other.sh" <<'EOF'
source "$1"
kk.uses fv.bookmarks
TBookmarks.new o "$2"
o.Add /theirs Theirs h
EOF
marks
run "$CD" "$ESC" 'run "$BASH" "$TMP/other.sh" "$FM_KBOOL" "$BM" </dev/null' "${add[@]}" "$CD" 'snap m' "$ESC"
infile
load m
ok 'two sessions, each adds one: both are there' '[[ $FILE == *item=Theirs*item=one* && $TXT == *"h  Theirs "*"o  one "* && -z $Q ]]'
kt_test_start 'bookmarkFile: beside the settings, a list of its own, a wrong name'
a=$(
    f() { RESULT=none; fv.fm.bookmarkFile "$@"; printf '%s[%s] ' "$?" "$RESULT"; }
    __FV_FM_CFG=''; f; f sql
    __FV_FM_CFG=/x/s; f; f sql; f a1; f a; f ''; f 1a; f Sql; f a-b; f sql two
    shopt -s nocasematch; f SQL; shopt -u nocasematch
    __FV_FM_CFG=/dev/null; f; f sql
    __FV_FM_CFG=$A; f
)
if [[ $a == '0[] 0[] 0[/x/s.bookmarks] 0[/x/s.bookmarks.sql] 0[/x/s.bookmarks.a1] 2[] 2[] 2[] 2[] 2[] 2[] 2[] 0[] 0[] 0[] ' ]]; then kt_test_pass ok; else kt_test_fail "$a"; fi

kt_test_section "045: before and after"
rm -f -- "$BM" "$S"
AFTER='{ printf "%s;" "${__KK_UNITS[fv.bookmarks]-none}"; compgen -A function | grep "^TBookmarks\|^fv\.bookmarks\|fvfmbook" || :; compgen -v | grep "fvfmbook\|^TBookmarks" || :; } > "$TMP/after"'
run 'key kbDown' 'key kbF9' 'type c' "$ESC" "$ESC"
a=$(< "$TMP/after")
ok 'a session without Ctrl+D: no unit, no name, no file of bookmarks' '[[ $a == "none;" && ${ST[5]} == - && ! -e $BM ]]'
AFTER='{ compgen -A function; compgen -v; } | grep "fvfmbook" > "$TMP/after"; printf "BK=%s PRV=%s" "$__FV_FM_BK" "$__FV_FM_PRV" >> "$TMP/after"'
marks Beta b "$A/beta"
run "$CD" "$ESC"
a=$(< "$TMP/after")
ok 'after one with it: no name of the list is left' '[[ ${ST[5]} == loaded && $a == "BK= PRV=" ]]'
# (two sessions in one shell, the second with another settings file)
S2=$TMP/settings2
printf '%s\n' '# kbool bookmarks 1' item=Second letter=s "value=$B/sub" > "$S2.bookmarks"
AFTER='STEPS=("$CD" "snap two" "type s" "st two") SI=0
KFM_SETTINGS=$S2
t_o_fv.fm.main --fv-headless --fv-keys "$TMP/k.keys" --fv-size 80x24 "$A" "$B" || printf "rc %s" "$?" >&2'
run "$CD" 'type b'
a=${ST[0]}
load two
state two
ok 'a second session in the same shell has its own file' '[[ $a == "$A/beta" && $TXT == *"s  Second "* && $TXT != *Beta* && ${ST[0]} == "$B/sub" ]]'
AFTER=''
declare -f kk.uses > "$TMP/uses.sh"
run 'run kk.uses() { echo noise; echo noise >&2; return 1; }' "$CD" 'snap 1' "$ENTER" 'st 1' 'run source "$TMP/uses.sh"' "$CD" 'type b'
load 1
state 1; a=${ST[0]}
state end
ok 'a unit that does not load: a message, nothing on the screen, and the next Ctrl+D tries again' '[[ $Q == "msg The bookmarks cannot be opened: "* && $TXT != *noise* && $FM_FRAMES != *noise* && $a == "$A" && ${ST[0]} == "$A/beta" ]]'

kt_test_section "045: small, resized, strict"
marks Beta b "$A/beta" Two t "$B/sub"
SIZE=40x12
run "$CD" 'snap m' "$ESC" 'key kbF9' 'type c' 'snap c' 'type i' 'snap i' "$ESC" 'type b' 'snap m2' 'type t'
load m; a=$TXT
load c; b=$TXT
load i; c=$TXT
load m2
ok '40x12: the whole menu, by the key and by Command; the Insert items in a submenu' \
    '[[ $a == *"b  Beta "*"t  Two "*"Add this place"*"Edit the list"*"┘"* && $TXT == *"b  Beta "* && $b == *Bookmarks*Insert* && $b != *"Insert name"* && $c == *"Insert name "*"Insert marked names"*"Insert other name"*"Insert its marked"* && ${ST[0]} == "$B/sub" ]]'
# (the separator and the Insert items as far as there are rows: the box never covers the key bar)
a=''
for SIZE in 40x13 40x14; do
    run 'key kbF9' 'type c' 'snap c' "$ESC" "$ESC"
    load c
    [[ $TXT == *Bookmarks*"Insert name "*"Insert its marked"*┘* && ${ROW[-1]} == *1Help* ]] || a+=" $SIZE"
    if [[ $TXT == *├* ]]; then a+=line; fi
done
ok '40x13: all items without a separator, 40x14 with it, over the key bar' '[[ $a == line ]]'
SIZE=80x24
run "$CD" 'rsz 100 30' 'snap 1' 'st 1' "$CD" 'snap m' 'type b'
load 1; a=${#ROW[@]}:$TXT
state 1; b=${ST[0]}
load m
state end
ok 'a resize while the menu is open: closed, nothing chosen; it opens again' '[[ $a == 30:* && $a != *Beta* && $b == "$A" && $TXT == *"b  Beta "* && ${ST[0]} == "$A/beta" ]]'
# strict TITLE — a message, Add in the right panel, a double click, in one run
strict() {
    marks Beta b "$A/beta" Foo f foo
    run "$CD" 'type f' "$ENTER" 'key kbTab' "${add[@]}" "$CD" 'at Beta' "${dbl[@]}"
    infile
    ok "$1" '[[ $Q == "msg Cannot go to foo: "* && $FILE == *item=two* && ${ST[0]} == "$A" && ${ST[1]} == "$A/beta" ]]'
}
PRE='set -eu' AFTER='set +eu'
strict 'under set -eu'
PRE='readonly LC_ALL=C.UTF-8' AFTER=''
strict 'under a readonly LC_ALL'
PRE='IFS=; shopt -s nocasematch' AFTER='IFS=" "; shopt -u nocasematch'
strict 'with an empty IFS and nocasematch'
marks Beta b "$A/beta"
PRE='IFS=aeo' AFTER='IFS=" "' RO=1
run "$CD" 'type b'
ok 'with an IFS of letters, read only' '[[ ${ST[0]} == "$A/beta" && -z $Q ]]'
PRE='' AFTER='' RO=''

kt_test_log "045_BookmarkFile.sh completed"
