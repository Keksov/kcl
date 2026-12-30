#!/usr/bin/env bash
# 046_Places.sh - the places kfm records (stage H2; plan
# docs/dev/fm/plugins/PLAN.md §6), headless through fm_run with the unit loaded
# in this shell (the driver: fm_steplib.sh; what counts as done: 047):
#   * which place is kept when it is left (the thinning), the way by the texts;
#   * the rows the history will show; fv.fm._goPlace's entry and words;
#   * the letters of the lists in the settings file, Ctrl+U, a second kfm;
#   * the files: settings off, /dev/null, read only, foreign; recentFile.

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fm_testlib.sh"
fm_init "$(basename "$0" .sh)" "$@"
source "$FM_TESTS_DIR/fm_steplib.sh"
places_tree
g() { printf -v REPLY 'run fv.fm._go 0 %q' "$1"; }
g "$W"; GW=$REPLY; g "$W/src"; GS=$REPLY; g "$W/src/lib"; GL=$REPLY; g "$W/src/lib/core"; GC=$REPLY; g "$T"; GT=$REPLY; g "$P"; GP=$REPLY; g "$Q_"; GQ=$REPLY
# thin TITLE START WANT STEP... — from START (the left panel; the right one on
# $B) the STEPs; WANT: what the left list's file holds then, before the end
thin() {
    local title=$1 want=$3 keep=$L
    fresh
    L=$2
    shift 3
    run "$@" 'run peek t'
    L=$keep
    loadp t
    ok "$title" "[[ \$PA == $(printf %q "$want") ]]"
}

kt_test_section "046: what is kept of a place that is left"
thin 'nothing done, came by a jump, leaves down: not kept' "$W" none "$GS"
thin '... came down, leaves down: not kept' "$W" none "$GS" "$GL"
thin 'nothing done, came down, leaves up: kept' "$W" 'w/src:|' "$GS" "$GW"
thin '... came by a jump (the start), leaves up: kept' "$W/src" 'w/src:|' "$GW"
thin 'nothing done, came up, leaves up: not kept' "$W/src/lib" 'w/src/lib:|' "$GS" "$GW"
thin '... came up, leaves down: not kept' "$W/src/lib" 'w/src/lib:|' "$GS" "$GL"
thin 'nothing done, came down, leaves by a jump: kept' "$W" 'w/src:|' "$GS" "$GT"
thin '... came up, leaves by a jump: kept' "$W/src" 'w/src:|w:|' "$GW" "$GT"
thin 'something done (came up, leaves up): kept, with the entry it was left on' "$W/src/lib" 'w/src/lib:|w/src:lib|w/src:x.txt|' "$GS" 'key kbDown' 'key kbIns' "$GW"
thin '... (came down, leaves down): kept' "$W" 'w/src:lib|w/src:x.txt|' "$GS" 'key kbDown' 'key kbIns' "$GL"
thin 'the same place again, Ctrl+R: nothing' "$W" none "$GW" 'key kbCtrlR'
MSG0=1
thin 'a place that does not open: nothing' "$W/src" none "run fv.fm._go 0 \"\$TMP/nowhere\" || :"
MSG0=''
ENTER_='key kbEnter'
thin '/work, src, lib, core, then cd: only core is kept (by the keys)' "$W" 'w/src/lib/core:|' \
    'key kbDown' "$ENTER_" 'key kbDown' "$ENTER_" 'key kbDown' "$ENTER_" "type cd $T" "$ENTER_"
export PAGER=$TMP/pg.sh PF=$TMP/nofile PO=$TMP/pg.out
thin 'the same with a file viewed in src: src and core' "$W" 'w/src:x.txt|w/src:lib|w/src/lib/core:|' \
    'key kbDown' "$ENTER_" 'key kbDown' 'key kbDown' 'key kbF3' 'key kbUp' "$ENTER_" 'key kbDown' "$ENTER_" "type cd $T" "$ENTER_"
unset PAGER PF PO
thin 'Backspace and Enter: passed through and looked at' "$W" 'w/src:|' 'key kbDown' "$ENTER_" 'key kbBack'
thin 'a lone cd .. is up, as Backspace' "$W/src" 'w/src:|' 'type cd ..' "$ENTER_"

kt_test_section "046: the way, by the texts"
way() {
    local OSTYPE=$4 got
    fv.fm._rcWay "$1" "$2"
    got=$REPLY
    kt_test_start "$1 -> $2 ($4): $3"
    if [[ $got == "$3" ]]; then kt_test_pass ok; else kt_test_fail "got $got"; fi
}
way /a/b /a/bc jump linux-gnu
way /a/bc /a/b jump linux-gnu
way /a/b /a/b jump linux-gnu
way /a /a/b/c down linux-gnu
way /a/b/c /a up linux-gnu
way / /a down linux-gnu
way /a / up linux-gnu
way / /a down cygwin
way C:/ C:/x down msys
way C:/x C:/ up msys
way C:/x D:/x jump msys
way / //host/x jump cygwin
way //host/x / jump msys
way / //host/x down linux-gnu
way //host/share //host/share/x down cygwin
way '/a/*' /a/b jump linux-gnu
shopt -s nocasematch
way /a /A/b jump linux-gnu
way /A/b /a jump linux-gnu
way /a /a/b down linux-gnu
shopt -u nocasematch

kt_test_section "046: the rows"
fresh
L=$P
run "$GQ" 'key kbIns' 'run rows 0 1'
loadr 1
ok 'start in p, cd q, a mark set: p' '[[ $ROWS_ == "0/1: p>p>;" ]]'
L=$Q_
run 'run rows 0 2'
loadr 2
ok '... kfm ended and started again in q: p (q, the newest record, is no row)' '[[ $ROWS_ == "0/1: p>p>;" ]]'
L=$P
fresh
g "$Q_"
run "$REPLY" 'run rows 0 1' "run fv.fm._goPlace 0 \"$P\"" 'st 1' 'run rows 0 2' "run fv.fm._goPlace 0 \"$Q_\"" 'run rows 0 3'
loadr 1; a=$ROWS_
state 1; b=${ST[0]}
loadr 2; c=$ROWS_
loadr 3
ok 'p, cd q, the first row, Enter: in p the first row is q; and back again' '[[ $a == "0/1: p>p>;" && $b == "$P" && $c == "0/1: q>q>;" && $ROWS_ == "0/1: p>p>;" ]]'
fresh
run 'key kbDown' "$GQ" 'run rows 0 1'
loadr 1
ok 'left by a jump: the held place and the list have it, one row, the entry it was left on' '[[ $ROWS_ == "0/1: p>p>sub;" ]]'
fresh
run 'key kbDown' "key kbEnter" 'run rows 0 1' 'run peek 1'
loadr 1; loadp 1
ok '... down: p is nowhere in the file, and still the first row, its entry sub' '[[ $PA == none && $ROWS_ == "0/1: p>p>sub;" ]]'
fresh
# (a list of t, q; then p held: the order and the entries)
L=$T
g "$T"
run 'run :'
L=$Q_
run 'key kbIns' "$GP" 'key kbDown' "key kbEnter" 'run rows 0 1'
loadr 1
ok 'the held one first, then the list without it and without the place shown' '[[ $ROWS_ == "0/3: p>p>sub; q>q>; t>t>;" ]]'
L=$A
kt_test_start 'rows without a session: the held place alone, rc 0'
a=$(
    __FV_FM_APP='' __FV_FM_D=(/x /y) __FV_FM_RCP=(/w /y) __FV_FM_RCE=(f g)
    declare -a r=()
    fv.fm._rcRows 0 r; printf '%s %s %s;' "$?" "$RESULT" "${r[*]}"
    fv.fm._rcRows 1 r; printf '%s %s %s' "$?" "$RESULT" "${#r[@]}"
)
if [[ $a == '0 1 /w /w f;0 0 0' ]]; then kt_test_pass ok; else kt_test_fail "$a"; fi

kt_test_section "046: _goPlace, its entry"
fresh
S_=$TMP/s.gp
# gp N TARGET ENTRY — the focus' row after it, and rc
gpl() { printf 'run fv.fm._goPlace 0 %q %q; printf "%%s" "$?" > "$TMP/rc.%s"' "$1" "$2" "$3"; }
run "$(gpl "$B" z.txt 1)" 'st 1' "$(gpl "$A" b.txt 2)" 'st 2' "$(gpl "$A" c.txt 3)" 'st 3' \
    "$(gpl "$A" nothing 4)" 'st 4' "$(gpl "$A" .. 5)" 'st 5' "$(gpl "$B" '' 6)" 'st 6'
state 1; a=${ST[0]}:${ST[4]}
state 2; b=${ST[4]}
state 3; c=${ST[4]}
state 4; d=${ST[4]}
state 5; e=${ST[4]}
state 6; f=${ST[0]}:${ST[4]}
ok '_goPlace with an entry: another folder, the place shown, not there, `..`, none' \
    '[[ $a == "$B:2" && $b == 4 && $c == 5 && $d == 5 && $e == 0 && $f == "$B:0" && $(< "$TMP/rc.1")$(< "$TMP/rc.2")$(< "$TMP/rc.4")$(< "$TMP/rc.6") == 0000 ]]'

kt_test_section "046: _goPlace, why not"
# why TARGET — a step: rc and REPLY appended to $TMP/why
why() { printf 'run REPLY=keep; r=0; fv.fm._goPlace 0 %q || r=$?; printf "%%s:%%s;" "$r" "$REPLY" >> "$TMP/why"' "$1"; }
rm -f "$TMP/why"
MSG0=1
run "$(why foo)" "$(why "$A/nope")" "$(why "$A/nope/deeper")" "$(why "$A/a.txt")" "$(why "$A/a.txt/x")" "$(why '')"
MSG0=''
a=$(< "$TMP/why")
ok 'no full path: text; gone: no folder and a parent that can be listed; a file as a parent: denied' \
    '[[ $a == "1:text;1:gone;1:gone;1:gone;1:denied;1:text;" && ${ST[0]} == "$A" ]]'
if (( WIN )); then
    letter=''
    for c in Q R V W Y; do if ! [[ -e $c:/ ]]; then letter=$c; break; fi; done
    if [[ -n $letter ]]; then
        rm -f "$TMP/why"; MSG0=1
        run "$(why "$letter:/x/y")" "$(why "$letter:/")"
        MSG0=''
        a=$(< "$TMP/why")
        ok "a drive that is not there: denied" '[[ $a == "1:denied;1:denied;" ]]'
    fi
fi
mkdir -p -- "$TMP/locked/in" "$TMP/blind/in"
chmod 000 "$TMP/locked"
chmod a-r "$TMP/blind"
if (( EUID != 0 )) && ! [[ -r $TMP/locked || -r $TMP/blind ]]; then
    rm -f "$TMP/why"; MSG0=1
    run "$(why "$TMP/locked")" "$(why "$TMP/locked/gone")" "$(why "$TMP/blind/gone")"
    MSG0=''
    a=$(< "$TMP/why")
    ok 'a folder that cannot be listed, and a parent that cannot: denied' '[[ $a == "1:denied;1:denied;1:denied;" ]]'
else
    kt_test_start 'a folder that cannot be listed, and a parent that cannot: denied'
    kt_test_pass 'SKIP: ENV - rights do nothing here (or root)'
fi
chmod 755 "$TMP/locked" "$TMP/blind"

kt_test_section "046: the letters in the settings file, Ctrl+U"
fresh
run 'key kbCtrlU' 'run cp -- "$S" "$TMP/mid"'
mid=$(< "$TMP/mid")
ok 'Ctrl+U writes the file, also when no setting differs: left b, right a, each after its folder' \
    '[[ $mid == *$'"'"'\nleft.folder='"'"'"$B"$'"'"'\nleft.places=b\n'"'"'* && $mid == *$'"'"'\nright.folder='"'"'"$A"$'"'"'\nright.places=a\n'"'"'* ]]'
# (marks in both, swapped; then a restart without DIRs)
run0() {
    STEPS=("$@" 'st end') SI=0 TQ=''
    rm -f -- "$TMP"/s.* "$TMP"/t.* "$ASKED" "$TMP/bad"
    fm_keys "$TMP/k.keys" f10
    fm_run HOME=/nonexistent "KFM_SETTINGS=$S" -- --fv-keys "$TMP/k.keys" --fv-size "$SIZE" > "$TMP/stdout"
    OUT='' BAD='' Q=''
    { IFS= read -r -d '' OUT < "$TMP/stdout" || :; } 2>/dev/null
    state end
}
fresh
run 'key kbDown' 'key kbIns' 'key kbTab' 'key kbDown' 'key kbIns' 'key kbCtrlU' 'run rows 0 0' 'run rows 1 1'
loadr 0; a=$ROWS_
loadr 1; b=$ROWS_
ok 'Ctrl+U: what was done in a folder goes with it (no row is the folder shown)' '[[ $a == "0/0:" && $b == "0/0:" ]]'
peek e; loadp e
ok '... the end adds each panel'"'"'s place to its own list' '[[ $PA == "one:beta|one:other|" && $PB == "two:sub|two:z.txt|" ]]'
pa=$PA
run0 'st 1' "run fv.fm._go 0 \"$A\"" 'key kbTab' 'key kbDown' 'key kbIns' 'run rows 0 0' 'run peek 1'
state 1; c=${ST[0]}
loadr 0; loadp 1
ok '... after a restart each folder still has its own places (left: two, list b)' \
    '[[ $c == "$B" && $ROWS_ == "0/1: two>two>;" && $PB == *"one:beta|"* && $PA == "$pa" ]]'
fresh
run 'run cp -- "$S" "$TMP/none" 2>/dev/null || :' 'key kbDown' 'key kbIns'
a=$(< "$S")
ok 'a first session: a and b' '[[ $a == *$'"'"'\nleft.places=a\n'"'"'* && $a == *$'"'"'\nright.places=b\n'"'"'* ]]'
# (another kfm swaps and ends before this one: the file is written by hand)
run 'run t=$(< "$S"); t=${t/left.places=a/left.places=x1}; t=${t/right.places=b/right.places=a}; printf "%s\n" "${t/left.places=x1/left.places=b}" > "$S"; cp -- "$S" "$TMP/mid"'
a=$(< "$S") mid=$(< "$TMP/mid")
ok 'a swap in a second kfm that ends before the first: the first writes its own letters again' \
    '[[ $mid == *left.places=b*right.places=a* && $a == *left.places=a*right.places=b* ]]'
# (a file by hand: the folders and the side as the session ends them)
hand() { fresh; printf '%s\n' "$@" "left.folder=$A" "right.folder=$B" 'active=left' > "$S"; before=$(< "$S"); }
for keys in '' 'left.places=a right.places=a' 'left.places=x right.places=b' 'left.places=B right.places=A'; do
    hand $keys
    run 'key kbDown' 'key kbIns' 'run peek 1'
    loadp 1
    a=$(< "$S")
    ok "keys [${keys:-none}]: a and b are used, the file is not rewritten for them" '[[ $PA == "one:beta|" && $PB == none && $a == "$before" ]]'
done
hand 'left.places=b' 'right.places=a'
run 'key kbDown' 'key kbIns' 'run peek 1'
loadp 1
ok 'left b, right a: the left panel'"'"'s places go to b' '[[ $PA == none && $PB == "one:beta|" && $(< "$S") == "$before" ]]'
fresh
printf '%s\n' 'left.places=x' 'right.places=zz' 'other=1' "left.folder=/nowhere" 'active=left' > "$S"
run 'run :'
a=$(< "$S")
b=${a//places=/}
ok 'keys that make no sense are no unknown lines: one of each is written, the unknown line stays' \
    '[[ $a == *left.places=a* && $a == *right.places=b* && $a != *places=x* && $a != *places=zz* && $a == *other=1* && $(( (${#a} - ${#b}) / 7 )) == 2 ]]'

# (what the panel holds goes with its folder too)
fresh
L=$P
g "$Q_"
run "$REPLY" 'key kbCtrlU' 'run rows 0 0' 'run rows 1 1'
L=$A
loadr 0; a=$ROWS_
loadr 1
ok 'Ctrl+U moves the place held for the first row to the other side' '[[ $a == "0/0:" && $ROWS_ == "0/1: p>p>;" ]]'

kt_test_section "046: the files"
kt_test_start 'recentFile: beside the settings, NAME needed, the rules of bookmarkFile'
a=$(
    f() { RESULT=none; fv.fm.recentFile "$@"; printf '%s[%s] ' "$?" "$RESULT"; }
    __FV_FM_CFG=''; f sql
    __FV_FM_CFG=/x/s; f sql; f a1; f; f a; f ''; f 1a; f Sql; f a-b; f sql two
    shopt -s nocasematch; f SQL; shopt -u nocasematch
    __FV_FM_CFG=/dev/null; f sql
    __FV_FM_CFG=$A; f sql
)
if [[ $a == '0[] 0[/x/s.recent.sql] 0[/x/s.recent.a1] 2[] 2[] 2[] 2[] 2[] 2[] 2[] 2[] 0[] 0[] ' ]]; then kt_test_pass ok; else kt_test_fail "$a"; fi
fresh
SS=$S S=''
run 'key kbDown' 'key kbIns' "$GQ" 'run rows 0 1' 'run compgen -G "$TMP/*places*" > "$TMP/files" || :'
loadr 1
S=$SS
ok 'settings off: the session still remembers, no file anywhere' '[[ $ROWS_ == "0/1: one>one>other;" && ! -s $TMP/files ]]'
a=$(__FV_FM_CFG=/dev/null; RESULT=none; fv.fm._beside .places.a; printf '%s' "$RESULT")
if [[ -z $a ]]; then
    S=/dev/null
    run 'key kbDown' 'key kbIns' "$GQ" 'run rows 0 1'
    loadr 1
    S=$SS
    ok '/dev/null: the same, and no file beside it' '[[ $ROWS_ == "0/1: one>one>other;" && ! -e /dev/null.places.a && ! -e /dev/null.places.b ]]'
else
    kt_test_start '/dev/null: a list for this session'
    kt_test_fail "$a"
fi
fresh
printf '# kbool recent list 1\n\n%s\t\t\n' "$T" > "$S.places.a"
before=$(< "$S.places.a")
RO=1
run 'key kbDown' 'key kbIns' "$GQ" 'key kbIns' 'run rows 0 1'
RO=''
loadr 1
ok 'read only settings: the list is read, nothing written, the session remembers' \
    '[[ $ROWS_ == "0/2: one>one>other; t>t>;" && $(< "$S.places.a") == "$before" && ! -e $S.places.b && ! -e $S ]]'
fresh
printf 'somebody else\nsecond line\n' > "$S.places.a"
before=$(< "$S.places.a")
run 'key kbDown' 'key kbIns' "$GQ" 'key kbIns' 'run rows 0 1' 'st 1'
loadr 1
state 1
ok 'a foreign file at the list'"'"'s name: untouched, no message, the session goes on' \
    '[[ $ROWS_ == "0/1: one>one>other;" && $(< "$S.places.a") == "$before" && -z $Q && ${ST[0]} == "$Q_" ]]'

kt_test_section "046: a start and an end"
fresh
run 'run :'
ok 'a start and F10: both places are recorded at the end' '[[ $(places a; echo "$PL") == "one:|" && $(places b; echo "$PL") == "two:|" ]]'
run 'run printf "%s|%s|%s" "${__FV_FM_RCO[a]}" "${__FV_FM_RCO[b]}" "$__FV_FM_RCD" > "$TMP/none"' 'run PATH='
ok '... the lists are not made at the start; the end with the files there starts no program' \
    '[[ $(< "$TMP/none") == "||" && $(places a; echo "$PL") == "one:|one:|" ]]'
AFTER='{ compgen -v; compgen -A function; } | grep "fmplaces" > "$TMP/after" || :; printf "%s%s" "${__FV_FM_RCO[a]}" "${__FV_FM_RCO[b]}" >> "$TMP/after"'
run 'key kbDown' 'key kbIns'
AFTER=''
ok 'after the session no name of a list is left' '[[ ! -s $TMP/after ]]'

kt_test_section "046: a folder removed under the panel"
fresh
mkdir -p -- "$A/there/deep"
: > "$A/there/deep/f"
L=$Q_
g "$A/there"
t=$REPLY
g "$A/there/deep"
# (there by a jump, then down to deep and a mark there: the way is `down` and something is done)
run "$t" "$REPLY" 'key kbDown' 'key kbIns' 'run peek 1' 'run printf "%s|%s;" "${__FV_FM_RCW[0]}" "${__FV_FM_RCD[0]}" > "$TMP/st"' \
    'run rm -rf -- "$A/there"' 'key kbCtrlR' \
    'run printf "%s|%s|%s;%s" "${__FV_FM_D[0]}" "${__FV_FM_RCW[0]}" "${__FV_FM_RCD[0]}" "${__FV_FM_RCP[0]}" >> "$TMP/st"' 'run peek 2'
L=$A
a=$(< "$TMP/st")
loadp 1; p=$PA
loadp 2
ok 'the climb records nothing, the place held stays, the way is a jump and nothing is done' \
    '[[ $a == "down|1;$A|jump|;$A/there" && $PA == "$p" && $p == "q:|one/there/deep:f|" ]]'

kt_test_log "046_Places.sh completed"
