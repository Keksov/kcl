#!/usr/bin/env bash
# 013_Search.sh - the quick search (stage 8; PLAN §8.1, §8.2, §9.2), headless
# through fm_run with the unit loaded in this shell (mutants.sh reaches every
# assertion). A run's state is read at its last key, F12: the hook dumps the
# model, the search's variables and the frames so far (the screen mid-search),
# and F12 itself ends the search only after that:
#   * start: Ctrl+S, Alt+letter / digit / punctuation / space (the character
#     typed, upper case kept); Alt+X (quit), Alt+. (dot names), Alt+Enter and
#     a plain character do not start it; the prefix is in the mini status
#     (`Search: abc`) in place of the focused entry, the other panel's stays;
#   * the match: the first row in DISPLAY order (dirs first, a reversed sort,
#     dirs not first), `..` never, bytes compared, lower case on both sides when
#     the panel's folder folds case (injected per panel both ways: the left
#     panel folds, the right one does not); a prefix nothing matches is not
#     taken; Backspace / Ctrl+H shorten (re-searched from the top; an empty
#     prefix leaves the focus); Ctrl+S: the next match after the focus,
#     wrapping, none for an empty prefix; a character after an Alt key too;
#   * ending: Esc (focus stays), Enter (and enters), Up / Down / PgUp / PgDn /
#     Home / End (and move), Tab, an F key, Ctrl+C, Ctrl+R, Alt+X (quits),
#     Alt+. (toggles), a click; a typed character after the end searches
#     nothing; a character the search takes does not mark (Space);
#   * UTF-8 names (Cyrillic, CJK, Latin-1) as bytes and, folding, as letters;
#   * odd names: `* ? [` and a leading `-` / space match literally, no glob
#     (unit level on the arrays: no file system keeps `*` and `?` everywhere);
#   * the fold probe (fv.fm._fold) on real folders: the answer equals what
#     `[[ -e ]]` says of the other-case name (and Windows runtimes fold), a
#     folder without letters never probes, an incomplete read says no, the
#     answer is kept, a read and a swap handle it per panel;
#   * rule 4: a character moves the focus by the old and the new row and the
#     status row (one write), the page only when the match is off it;
#   * PATH='': the whole flow without a fork, fold probe included.

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fm_testlib.sh"
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fm_navlib.sh"
fm_init "$(basename "$0" .sh)" "$@"
fmn_init

TMP=$FVW_TMP
ESC=$'\e'
K_ESC=raw:$'\e[27u' K_BS=raw:$'\x7f' K_CH=raw:$'\x08'
S=$TMP/s M=$TMP/many D=$TMP/dots N=$TMP/nodots U=$TMP/utf P=$TMP/punct
# the display order of S: .., Beta, alpha, then Avocado abc2 abd apple ba banana zeta
fmt_tree "$S" d:alpha d:Beta f:apple f:Avocado f:abc2 f:abd f:ba f:banana f:zeta >/dev/null
names=()
for (( i = 1; i <= 40; i++ )); do printf -v n 'f%02d' "$i"; names+=("$n"); done
fm_mk "$M" "${names[@]}"
fmt_tree "$D" f:.h f:a.txt f:b >/dev/null
fmt_tree "$N" f:a.txt f:b >/dev/null
fmt_tree "$P" f:1st f:-dash f:,c f:_u f:' sp' f:'with space' f:'[x]y' f:'-lead' >/dev/null
fmt_tree "$U" f:$'\xd0\x9f\xd1\x80\xd0\xb8\xd0\xb2\xd0\xb5\xd1\x82' f:$'\xe6\x97\xa5\xe6\x9c\xac\xe8\xaa\x9e' f:$'\xc3\x9cn\xc3\xaf' f:plain >/dev/null
RU=$'\xd0\x9f\xd1\x80\xd0\xb8\xd0\xb2\xd0\xb5\xd1\x82' CJK=$'\xe6\x97\xa5\xe6\x9c\xac\xe8\xaa\x9e' LAT=$'\xc3\x9cn\xc3\xaf'
DIRS=("$S" "$S")
Q=()
HK[kbF12]='dump "$TMP/d.1"; printf "%s\0%s\0%s\0%s\0%s\0" "$__FV_FM_QN" "$__FV_FM_QP" "${__FV_FM_FOLD[0]-}" "${__FV_FM_FOLD[1]-}" "$__FV_FM_NCC" > "$TMP/q.1"; cp -- "$TMP/fm.out" "$TMP/mid.out"'

# typ STR — KEYS += the characters of STR, one raw key each
typ() { local i; for (( i = 0; i < ${#1}; i++ )); do KEYS+=("raw:${1:i:1}"); done; }
eval "t_aa_$(declare -f fv.app._appEvent)"
fv.app._appEvent() {
    if [[ ${FV_EV_WHAT-} == evKeyDown && ${FV_EV_KEY-} == kbEsc ]]; then printf x >> "$TMP/esc.cnt"; fi
    t_aa_fv.app._appEvent "$@"
}
# nesc — REPLY = the Esc keys that reached the application (TFmApp passes them on to fv.app)
nesc() { REPLY=''; { IFS= read -r -d '' REPLY < "$TMP/esc.cnt"; } 2>/dev/null || :; REPLY=${#REPLY}; }
# qgo KEY... — the keys, then F12; DUMP (the model), Q (QN QP FOLD0 FOLD1 NCC),
# the screen of the F12 moment (FM_ROW); FM_RC 255 (the key file ended)
qgo() {
    fm_keys "$TMP/k.keys" "$@" f12 || return
    rm -f -- "$TMP/mid.out" "$TMP/d.1" "$TMP/q.1"
    fm_run HOME=/nonexistent "${RUNENV[@]}" -- --fv-keys "$TMP/k.keys" "${DIRS[@]}"
    getd "$TMP/d.1"
    Q=()
    mapfile -d '' -t Q < "$TMP/q.1" 2>/dev/null || :
    if [[ -f $TMP/mid.out ]]; then fm_screen "$TMP/mid.out" 80 24; fi
}
# bare KEY... — the keys alone (no F10): FM_RC 0 only when a key quit
bare() {
    fm_keys "$TMP/k.keys" "$@" || return
    fm_run HOME=/nonexistent -- --fv-keys "$TMP/k.keys" "${DIRS[@]}"
}
# st0 / st1 — REPLY = the left / right panel's entry row of the mini status, trimmed
st0() { REPLY=${FM_ROW[20]:1:38}; REPLY=${REPLY%"${REPLY##*[! ]}"}; }
st1() { REPLY=${FM_ROW[20]:41:38}; REPLY=${REPLY%"${REPLY##*[! ]}"}; }
# qwant DESC FOCUS STATUS QN QP — after qgo: the left focus (name), the status
# row (with QN set: exactly STATUS; else it begins with STATUS and a blank), QN, QP
qwant() {
    local s ok=0 e=$3
    st0
    s=$REPLY
    kt_test_start "$1"
    e=${e%"${e##*[! ]}"}
    if [[ -n $4 ]]; then [[ $s == "$e" ]] && ok=1; else [[ $s == "$3 "* ]] && ok=1; fi
    if [[ $FM_RC == 255 && -z $FM_ERR && -z $FM_VT && $ok == 1 && ${DUMP[18]-} == "$2" && ${Q[0]-x} == "$4" && ${Q[1]-x} == "$5" ]]; then kt_test_pass ok
    else kt_test_fail "rc $FM_RC err [$FM_ERR] vt [$FM_VT] focus [${DUMP[18]-}] status [$s] QN [${Q[0]-}] QP [${Q[1]-}]"; fi
}
# qkeys DESC FOCUS STATUS QN QP FOLD STR [KEY...] — ctrl:s, STR typed, KEY...; qwant
qkeys() {
    local d=$1 f=$2 s=$3 n=$4 p=$5
    POST="__FV_FM_FOLD=($6 $6)"
    KEYS=(ctrl:s)
    typ "$7"
    shift 7
    qgo "${KEYS[@]}" "$@"
    qwant "$d" "$f" "$s" "$n" "$p"
}

kt_test_section "013: Ctrl+S starts it; the status row shows the prefix"
POST='__FV_FM_FOLD=(0 0)'
qgo ctrl:s
qwant "Ctrl+S: active on the left panel (QN 0), the prefix empty, the status row says 'Search:', the focus stays on '..'" '..' 'Search:' 0 ''
st1
kt_test_start "... the other panel's mini status is its own entry ('..'), the left one has no entry text"
if [[ $REPLY == '..'* && ${FM_ROW[20]:1:38} != *UP--DIR* ]]; then kt_test_pass ok; else kt_test_fail "[$REPLY] [${FM_ROW[20]}]"; fi
qgo raw:a
qwant "a plain character does not start it: no search, the focus stays" '..' '..' '' ''
qgo ctrl:s ctrl:s
qwant "Ctrl+S twice on an empty prefix: still empty, the focus stays" '..' 'Search:' 0 ''

kt_test_section "013: Alt+character starts it with that character"
qgo raw:${ESC}a
qwant "Alt+a: the prefix 'a', the focus on alpha (the first 'a' in display order), the status 'Search: a'" alpha 'Search: a' 0 a
qgo raw:${ESC}A
qwant "Alt+A: the typed character, not the key's name: 'A' (Avocado)" Avocado 'Search: A' 0 A
qgo raw:${ESC}q
qwant "Alt+q matching nothing: the search is on, the prefix empty, the focus stays" '..' 'Search:' 0 ''
DIRS=("$P" "$P")
for c in 1 - , _ ' '; do
    qgo raw:${ESC}"$c"
    case $c in 1) f=1st ;; -) f=-dash ;; ,) f=,c ;; _) f=_u ;; *) f=' sp' ;; esac
    qwant "Alt+'$c': the prefix is the character itself ($f)" "$f" "Search: $c" 0 "$c"
done
DIRS=("$S" "$S")
qgo ctrl:s raw:${ESC}b
qwant "Alt+b while searching extends the prefix like typing (ba, the first 'b' name that is not 'B...')" ba 'Search: b' 0 b
qgo raw:${ESC}$'\r'
qwant "Alt+Enter (no character): not a search start" '..' '..' '' ''
bare altx
kt_test_start "Alt+X is quit, not a search start: rc 0"
if [[ $FM_RC == 0 && -z $FM_ERR ]]; then kt_test_pass ok; else kt_test_fail "rc $FM_RC [$FM_ERR]"; fi
DIRS=("$D" "$D")
qgo altdot
qwant "Alt+. toggles the dot names, no search (the focus stays on '..', the dot name gone)" '..' '..' '' ''
lnames
kt_test_start "... the left panel lists '..|a.txt|b|' now"
if [[ $REPLY == '..|a.txt|b|' ]]; then kt_test_pass ok; else kt_test_fail "[$REPLY]"; fi
DIRS=("$S" "$S")

kt_test_section "013: the match: display order, case, no match, UTF-8 off"
qkeys "'a' (exact case): alpha, a dir, before the files" alpha 'Search: a' 0 a 0 a
qkeys "'ab': abc2 (the first of abc2, abd)" abc2 'Search: ab' 0 ab 0 ab
qkeys "'abd'" abd 'Search: abd' 0 abd 0 abd
qkeys "'A': Avocado (case-sensitive: not alpha)" Avocado 'Search: A' 0 A 0 A
qkeys "'B': Beta (a dir; the files' 'ba' is lower case)" Beta 'Search: B' 0 B 0 B
qkeys "'b': ba, not Beta (case-sensitive), the first of ba, banana" ba 'Search: b' 0 b 0 b
qkeys "'AB' case-sensitive: 'A' takes Avocado, 'B' matches nothing after it: the prefix stays 'A'" Avocado 'Search: A' 0 A 0 AB
qkeys "folding: 'b' is Beta (the first of Beta, ba, banana)" Beta 'Search: b' 0 b 1 b
qkeys "folding: 'a' is alpha" alpha 'Search: a' 0 a 1 a
qkeys "folding: 'AB' is abc2" abc2 'Search: AB' 0 AB 1 AB
qkeys "folding: 'av' is Avocado" Avocado 'Search: av' 0 av 1 av
qkeys "folding: 'BA' is Beta? no: 'BA' is ba (Beta starts 'Be')" ba 'Search: BA' 0 BA 1 BA
qkeys "'z' is zeta" zeta 'Search: z' 0 z 0 z

kt_test_section "013: per-panel folding; the other panel after Tab"
POST='__FV_FM_FOLD=(1 0)'
qgo ctrl:s raw:A raw:B
kt_test_start "the left folds (FOLD 1 0): 'AB' finds abc2, the left panel's"
if [[ ${DUMP[18]-} == abc2 && ${Q[2]-} == 1 && ${Q[3]-} == 0 ]]; then kt_test_pass ok; else kt_test_fail "[${DUMP[18]-}] [${Q[*]}]"; fi
qgo tab ctrl:s raw:A raw:B
kt_test_start "... the right does not (after Tab): 'A' takes Avocado, 'AB' matches nothing: the prefix stays 'A' (QN 1), the left focus stays on '..'"
if [[ ${DUMP[19]-} == Avocado && ${DUMP[18]-} == .. && ${Q[0]-} == 1 && ${Q[1]-} == A ]]; then kt_test_pass ok; else kt_test_fail "[${DUMP[18]-}] [${DUMP[19]-}] [${Q[*]}]"; fi
POST='__FV_FM_FOLD=(0 1)'
qgo tab ctrl:s raw:A raw:B
kt_test_start "FOLD 0 1: after Tab the right panel folds: 'AB' finds abc2 in the right panel (QN 1), the left focus stays"
if [[ ${DUMP[19]-} == abc2 && ${DUMP[18]-} == .. && ${Q[0]-} == 1 && ${Q[1]-} == AB ]]; then kt_test_pass ok; else kt_test_fail "[${DUMP[18]-}] [${DUMP[19]-}] [${Q[*]}]"; fi
st1
kt_test_start "... the prefix shows in the right panel's status row; the left one's shows its own entry"
if [[ $REPLY == 'Search: AB' ]]; then st0; [[ $REPLY == '..'* ]] && kt_test_pass ok || kt_test_fail "left [$REPLY]"; else kt_test_fail "right [$REPLY]"; fi

kt_test_section "013: display order: reversed, dirs not first"
POST='__FV_FM_FOLD=(1 1); fv.fm._set 0 rev 1'
KEYS=(ctrl:s); typ ab; qgo "${KEYS[@]}"
qwant "reversed, folding: 'ab' is abd (the display order is zeta banana ba apple abd abc2 Avocado)" abd 'Search: ab' 0 ab
POST='__FV_FM_FOLD=(0 0); fv.fm._set 0 rev 1'
KEYS=(ctrl:s); typ ba; qgo "${KEYS[@]}"
qwant "reversed: 'ba' is banana (before ba in this order)" banana 'Search: ba' 0 ba
POST='__FV_FM_FOLD=(0 0); fv.fm._set 0 df 0'
KEYS=(ctrl:s); typ a; qgo "${KEYS[@]}"
qwant "dirs not first: 'a' is abc2 (Avocado Beta abc2 abd alpha ...)" abc2 'Search: a' 0 a
POST='__FV_FM_FOLD=(0 0); fv.fm._set 0 sort ext'
KEYS=(ctrl:s); typ a; qgo "${KEYS[@]}"
qwant "sort by extension, dirs first: 'a' is alpha" alpha 'Search: a' 0 a

kt_test_section "013: a prefix nothing matches is not taken; Backspace"
POST='__FV_FM_FOLD=(0 0)'
qkeys "'ab' then 'x': the prefix stays 'ab', the focus on abc2" abc2 'Search: ab' 0 ab 0 abx
qkeys "... then 'd' after the ignored 'x': 'abd'" abd 'Search: abd' 0 abd 0 abxd
qkeys "'x' first: nothing, the status says 'Search:', the focus stays" '..' 'Search:' 0 '' 0 x
qkeys "Backspace: 'abd' -> 'ab', abc2 (re-searched from the top)" abc2 'Search: ab' 0 ab 0 abd "$K_BS"
qkeys "Ctrl+H is Backspace too" abc2 'Search: ab' 0 ab 0 abd "$K_CH"
qkeys "Backspace to 'a': alpha" alpha 'Search: a' 0 a 0 abd "$K_BS" "$K_BS"
qkeys "Backspace to empty: the search stays on, the prefix empty, the focus stays where it was (alpha)" alpha 'Search:' 0 '' 0 abd "$K_BS" "$K_BS" "$K_BS"
qkeys "Backspace on an empty prefix: nothing changes (still on)" alpha 'Search:' 0 '' 0 abd "$K_BS" "$K_BS" "$K_BS" "$K_BS"
qkeys "a character after an emptied prefix starts again from the top: 'z'" zeta 'Search: z' 0 z 0 abd "$K_BS" "$K_BS" "$K_BS" raw:z

kt_test_section "013: Ctrl+S: the next match, wrapping"
for n in 0 1 2 3 4; do
    k=(); for (( i = 0; i < n; i++ )); do k+=(ctrl:s); done
    case $n in 0) f=alpha ;; 1) f=abc2 ;; 2) f=abd ;; 3) f=apple ;; *) f=alpha ;; esac
    qkeys "'a' then Ctrl+S x $n: $f (alpha abc2 abd apple, wrapping; Avocado is 'A')" "$f" 'Search: a' 0 a 0 a "${k[@]}"
done
qkeys "'a', Ctrl+S twice (abd), then 'b': 'ab' is searched from the TOP (abc2), not from the focus (abd)" abc2 'Search: ab' 0 ab 0 a ctrl:s ctrl:s raw:b
qkeys "'z' then Ctrl+S: the only match stays" zeta 'Search: z' 0 z 0 z ctrl:s
qkeys "Ctrl+S (abd) then Backspace: the shorter prefix 'a' is searched from the top again (alpha, not abd)" alpha 'Search: a' 0 a 0 ab ctrl:s "$K_BS"
qkeys "Ctrl+S after a Backspace to empty: nothing (empty prefix)" alpha 'Search:' 0 '' 0 a "$K_BS" ctrl:s
qkeys "folding: 'a' Ctrl+S is the next: Avocado is a match too (alpha Avocado abc2 abd apple)" Avocado 'Search: a' 0 a 1 a ctrl:s
qkeys "... and it wraps after 5" alpha 'Search: a' 0 a 1 a ctrl:s ctrl:s ctrl:s ctrl:s ctrl:s

HK[kbShiftF11]='__FV_FM_QN=0 __FV_FM_QP=zz; fv.fm._bars 0; fv.fm._bars 1; fv.video.updateScreen; cp -- "$TMP/fm.out" "$TMP/mid2.out"'
POST='__FV_FM_FOLD=(0 0)'
rm -f -- "$TMP/mid2.out"
qgo sf11
fm_screen "$TMP/mid2.out" 80 24
st1; r1=$REPLY
st0; r0=$REPLY
kt_test_start "while the left panel searches, a full redraw of both status rows shows the prefix in the left one only (the right one keeps its entry)"
if [[ $r0 == 'Search: zz' && $r1 == '..'* ]]; then kt_test_pass ok; else kt_test_fail "left [$r0] right [$r1]"; fi
HK[kbShiftF11]=''
kt_test_section "013: Esc ends it, the focus stays"
qkeys "Esc: the search is over (QN empty), the focus on alpha, the status back to the entry" alpha alpha '' '' 0 a "$K_ESC"
qkeys "after Esc a typed character searches nothing (the focus stays on alpha)" alpha alpha '' '' 0 a "$K_ESC" raw:z
qkeys "Esc in an empty search: over too" '..' '..' '' '' 0 '' "$K_ESC"
qgo "$K_ESC" raw:a
qwant "Esc without a search does nothing, a character after it no search" '..' '..' '' ''
rm -f -- "$TMP/esc.cnt"
qgo ctrl:s raw:a "$K_ESC"
nesc
kt_test_start "Esc ends the search and is taken: it does not reach the application"
if [[ $REPLY == 0 ]]; then kt_test_pass ok; else kt_test_fail "Esc keys passed on: $REPLY"; fi
rm -f -- "$TMP/esc.cnt"
qgo "$K_ESC"
nesc
kt_test_start "... an Esc with no search running does reach it (it is no key of the search's)"
if [[ $REPLY == 1 ]]; then kt_test_pass ok; else kt_test_fail "Esc keys passed on: $REPLY"; fi

kt_test_section "013: Enter, movement keys, Tab, F keys end it and act"
qkeys "Enter on a file: over, focus on zeta, nothing else" zeta zeta '' '' 0 z enter
qgo ctrl:s raw:B enter
kt_test_start "Enter on a folder: the search ends AND the folder is entered (the left panel now /s/Beta, focus '..')"
st0
if [[ ${DUMP[0]-} == "$S/Beta" && ${DUMP[18]-} == .. && ${Q[0]-x} == '' && $REPLY == '..'* ]]; then kt_test_pass ok; else kt_test_fail "[${DUMP[0]-}] [${DUMP[18]-}] [${Q[*]}] [$REPLY]"; fi
qkeys "Down: over and moves down (alpha -> Avocado)" Avocado Avocado '' '' 0 a down
qkeys "Up: over and moves up (alpha -> Beta)" Beta Beta '' '' 0 a up
qkeys "after Down a typed character searches nothing" Avocado Avocado '' '' 0 a down raw:z
DIRS=("$M" "$M")
qkeys "PgDn: over and a page down (f20 -> f37)" f37 f37 '' '' 0 f20 pgdn
qkeys "PgUp: over and a page up (f20 -> f03)" f03 f03 '' '' 0 f20 raw:$'\e[5~'
qkeys "Home: over and the first row" '..' '..' '' '' 0 f20 raw:$'\e[H'
qkeys "End: over and the last row" f40 f40 '' '' 0 f20 raw:$'\e[F'
DIRS=("$S" "$S")
qgo ctrl:s raw:a tab
kt_test_start "Tab: over (QN empty), the right panel is the active one, the left status is its entry again"
st0
if [[ ${Q[0]-x} == '' && ${Q[1]-x} == '' && ${DUMP[18]-} == alpha && $REPLY == alpha\ * && ${FM_ROW[0]:0:1} != '╔' ]]; then kt_test_pass ok; else kt_test_fail "[${Q[*]}] [${DUMP[18]-}] [$REPLY] [${FM_ROW[0]}]"; fi
qgo ctrl:s raw:a tab raw:z
kt_test_start "... and a character typed in the right panel searches nothing there"
if [[ ${Q[0]-x} == '' && ${DUMP[19]-} == .. ]]; then kt_test_pass ok; else kt_test_fail "[${Q[*]}] [${DUMP[19]-}]"; fi
qkeys "an F key (Shift+F12, a key nothing handles): over, the focus stays" alpha alpha '' '' 0 a sf12
qkeys "Ctrl+R: over, the panel read again, the focus stays on alpha" alpha alpha '' '' 0 a ctrlr
qkeys "Ctrl+C is a key (counted) and ends it" alpha alpha '' '' 0 a ctrlc
kt_test_start "... the counted Ctrl+C: NCC 1"
if [[ ${Q[4]-} == 1 ]]; then kt_test_pass ok; else kt_test_fail "NCC [${Q[4]-}]"; fi
qkeys "Alt+. while searching: over, and the dot names toggled (nothing hidden here: the focus stays)" alpha alpha '' '' 0 a altdot
qkeys "Space while searching is a prefix character, not a mark (names with a space)" '..' 'Search:' 0 '' 0 ' '
qgo ctrl:s raw:a raw:$'\e[2~'
kt_test_start "Ins while searching ends it and acts as Ins: the search is over (QN empty) and the focus moved down to Avocado"
if [[ ${Q[0]-x} == '' && ${DUMP[18]-} == Avocado ]]; then kt_test_pass ok; else kt_test_fail "[${Q[*]}] [${DUMP[18]-}]"; fi
bare ctrl:s raw:a altx
kt_test_start "Alt+X while searching quits (rc 0)"
if [[ $FM_RC == 0 && -z $FM_ERR ]]; then kt_test_pass ok; else kt_test_fail "rc $FM_RC [$FM_ERR]"; fi
bare ctrl:s raw:a f10
kt_test_start "F10 while searching quits (rc 0)"
if [[ $FM_RC == 0 && -z $FM_ERR ]]; then kt_test_pass ok; else kt_test_fail "rc $FM_RC [$FM_ERR]"; fi

kt_test_section "013: a mouse click ends it"
qgo ctrl:s raw:a click:6:6
kt_test_start "a click on row 3 (Avocado): the search is over, the focus follows the click, the status is the entry"
st0
if [[ ${Q[0]-x} == '' && ${DUMP[18]-} == Avocado && $REPLY == Avocado\ * ]]; then kt_test_pass ok; else kt_test_fail "[${Q[*]}] [${DUMP[18]-}] [$REPLY]"; fi
qgo ctrl:s raw:a click:46:4
kt_test_start "a click on the other panel: over, the right panel active with the clicked row (Beta... row 1 of the right panel)"
if [[ ${Q[0]-x} == '' && ${DUMP[19]-} == Beta && ${DUMP[18]-} == alpha && ${FM_ROW[0]:0:1} != '╔' ]]; then kt_test_pass ok; else kt_test_fail "[${Q[*]}] [${DUMP[18]-}] [${DUMP[19]-}] [${FM_ROW[0]}]"; fi
qgo ctrl:s raw:a wheeld:6:6
kt_test_start "the wheel scrolls and does not end the search"
if [[ ${Q[0]-x} == 0 && ${Q[1]-x} == a ]]; then kt_test_pass ok; else kt_test_fail "[${Q[*]}]"; fi

kt_test_section "013: '..' is never a match"
POST='__FV_FM_FOLD=(0 0)'
DIRS=("$D" "$D")
qkeys "'.' finds .h (a dot name), not '..'" .h 'Search: .' 0 . 0 .
qkeys "'..' : the second dot matches nothing, the prefix stays '.'" .h 'Search: .' 0 . 0 ..
DIRS=("$N" "$N")
qkeys "no dot names: '.' matches nothing ('..' is not a match), the focus stays on '..'" '..' 'Search:' 0 '' 0 .
DIRS=("$S" "$S")

kt_test_section "013: odd names (literal bytes) at the keys"
DIRS=("$P" "$P")
qkeys "'with ' with the space typed: with space; not a mark" 'with space' 'Search: with ' 0 'with ' 0 'with '
kt_test_start "... Space in the prefix marked nothing"
if [[ -z ${DUMP[8]-} && -z ${DUMP[6]-} ]]; then kt_test_pass ok; else kt_test_fail "marks [${DUMP[6]-}] [${DUMP[8]-}]"; fi
qkeys "'-l': -lead (the leading dash is a character)" -lead 'Search: -l' 0 -l 0 -l
qkeys "'[x': [x]y (no glob: the bracket is a character)" '[x]y' 'Search: [x' 0 '[x' 0 '[x'
qkeys "a leading space: ' s'" ' sp' 'Search:  s' 0 ' s' 0 ' s'
DIRS=("$S" "$S")

kt_test_section "013: UTF-8 names"
DIRS=("$U" "$U")
POST='__FV_FM_FOLD=(0 0)'
qkeys "Cyrillic: the first two letters of the name" "$RU" "Search: ${RU:0:2}" 0 "${RU:0:2}" 0 "${RU:0:2}"
qkeys "CJK: the first character" "$CJK" "Search: ${CJK:0:1}" 0 "${CJK:0:1}" 0 "${CJK:0:1}"
qkeys "Latin-1 (Ü...): 'Ün'" "$LAT" "Search: ${LAT:0:2}" 0 "${LAT:0:2}" 0 "${LAT:0:2}"
qkeys "Backspace removes a whole character of a multi-byte prefix: the Cyrillic prefix of three letters shortens to two" "$RU" "Search: ${RU:0:2}" 0 "${RU:0:2}" 0 "${RU:0:3}" "$K_BS"
qkeys "case-sensitive: lower-case Cyrillic does not match the capital" '..' 'Search:' 0 '' 0 $'\xd0\xbf'
if [[ ${#RU} == 6 ]]; then
    qkeys "folding: lower-case 'пр' finds the capital name" "$RU" "Search: пр" 0 "пр" 1 "пр"
    qkeys "folding: 'ÜN' ... lower-case 'ün' finds Ünï" "$LAT" "Search: ün" 0 "ün" 1 "ün"
else kt_test_start "UTF-8 folding"; kt_test_pass "SKIP: ENV the locale is not UTF-8"; fi
DIRS=("$S" "$S")

kt_test_section "013: the unit's matcher: literal prefixes, wrap, '..'"
POST=''
fv.fm._load 0 "$S" >/dev/null
fv.fm._qsFind 0 a 0 0; r1=$? a1=$RESULT
fv.fm._qsFind 0 a 3 0; a2=$RESULT
fv.fm._qsFind 0 a 7 0; r3=$? a3=$RESULT
fv.fm._qsFind 0 a 7 1; r4=$? a4=$RESULT
fv.fm._qsFind 0 a 99 1; a5=$RESULT
fv.fm._qsFind 0 a -4 0; a6=$RESULT
fv.fm._qsFind 0 '' 0 0; a7=$RESULT
fv.fm._qsFind 0 '..' 0 1; r8=$? a8=$RESULT
kt_test_start "_qsFind N PREFIX FROM WRAP: the first at or after FROM (4 after 3), none past the end without a wrap (rc 1, -1), the wrap finds the top, a FROM past the end or negative is clamped"
if [[ $r1 == 0 && $a1 == 2 && $a2 == 4 && $r3 == 1 && $a3 == -1 && $r4 == 0 && $a4 == 2 && $a5 == 2 && $a6 == 2 ]]; then kt_test_pass ok; else kt_test_fail "[$r1 $a1] [$a2] [$r3 $a3] [$r4 $a4] [$a5] [$a6]"; fi
kt_test_start "an empty prefix matches the first row that is not '..'; the prefix '..' matches nothing"
if [[ $a7 == 1 && $r8 == 1 && $a8 == -1 ]]; then kt_test_pass ok; else kt_test_fail "[$a7] [$r8 $a8]"; fi
# the arrays by hand: names no file system here keeps
__FMFV_0_dn=('..' 'glob#x' 'glob*?[x]' '-lead' 'with space' '[x]y' ' sp' $'tab\tx' 'ABC' 'sh*') __FMFV_0_ord=(0 1 2 3 4 5 6 7 8 9)
__FV_FM_UP[0]=0 __FV_FM_FOLD[0]=0
odd() { fv.fm._qsFind 0 "$1" 0 0; REPLY=$RESULT; }
res=''
for p in 'glob*' 'glob*?[' 'glob?' 'glob*?[x]' '*' '?' '-l' 'with ' '[' '[x' ' ' ' s' $'tab\t' 'sh*' 'sh' 'AB' 'ab'; do odd "$p"; res+=$REPLY,; done
kt_test_start "literal prefixes on odd names (no glob, no bracket expression): glob* -> 2, glob*?[ -> 2, glob? none, the whole name 2, * ? none, -l 3, 'with ' 4, [ and [x 5, ' ' and ' s' 6, TAB 7, 'sh*' 9, 'sh' 9, AB 8, ab none (exact case)"
if [[ $res == '2,2,-1,2,-1,-1,3,4,5,5,6,6,7,9,9,8,-1,' ]]; then kt_test_pass ok; else kt_test_fail "[$res]"; fi
__FV_FM_FOLD[0]=1
odd ab; r1=$REPLY
odd 'AB'; r2=$REPLY
odd 'GLOB*'; r3=$REPLY
kt_test_start "folding: ab and AB find ABC (8), GLOB* finds glob* (2): both sides lower-cased, still literal"
if [[ $r1 == 8 && $r2 == 8 && $r3 == 2 ]]; then kt_test_pass ok; else kt_test_fail "[$r1] [$r2] [$r3]"; fi
__FV_FM_FOLD[0]=''

kt_test_section "013: the fold probe on real folders (fv.fm._fold)"
R1=$TMP/r1 R2=$TMP/r2 R3=$TMP/r3 R4=$TMP/r4
fmt_tree "$R1" f:ABC >/dev/null
fmt_tree "$R3" f:123 f:456 >/dev/null
fmt_tree "$R4" f:123 f:Zed >/dev/null
fmt_tree "$R2" f:abc >/dev/null
{ : > "$R2/ABC"; } 2>/dev/null
both=0
[[ -e $R2/abc && -e $R2/ABC ]] && fmt__ls "$R2" && (( ${#FMT__HAVE[@]} == 2 )) && both=1
fold() { __FV_FM_FOLD[$1]=''; fv.fm._load "$1" "$2" >/dev/null; fv.fm._fold "$1"; REPLY=${__FV_FM_FOLD[$1]}; }
if [[ -e $R1/abc ]]; then truth=1; else truth=0; fi
fold 0 "$R1"; f1=$REPLY
kt_test_start "ABC alone: FOLD is what '[[ -e abc ]]' says ($truth); a Windows runtime folds"
want=$truth
if [[ $OSTYPE == cygwin* || $OSTYPE == msys* ]]; then want=1; fi
if [[ $f1 == "$truth" && $f1 == "$want" ]]; then kt_test_pass ok; else kt_test_fail "FOLD [$f1] -e says [$truth] want [$want]"; fi
fold 0 "$R3"; f3=$REPLY
kt_test_start "names without letters (123, 456): FOLD 0 on every file system, no probe"
if [[ $f3 == 0 ]]; then kt_test_pass ok; else kt_test_fail "[$f3]"; fi
fold 0 "$R4"; f4=$REPLY
if [[ -e $R4/zed ]]; then truth=1; else truth=0; fi
kt_test_start "123 and Zed: the letter-less name is skipped, Zed probes zed ($truth)"
if [[ $f4 == "$truth" ]]; then kt_test_pass ok; else kt_test_fail "[$f4] want [$truth]"; fi
fold 0 "$R2"; f2=$REPLY
kt_test_start "abc and ABC both listed (a case-sensitive folder): 0, whatever 'abc' says; a folding one has one name, the probe says 1"
if (( both )); then [[ $f2 == 0 ]] && kt_test_pass ok || kt_test_fail "both listed, FOLD [$f2]"
else [[ $f2 == 1 ]] && kt_test_pass ok || kt_test_fail "folding folder, FOLD [$f2]"; fi
__FV_FM_FOLD[0]=1
fv.fm._load 0 "$R3" >/dev/null
fv.fm._fold 0
kt_test_start "a read empties FOLD (fv.fm._load): '' after it; _fold decides again (0 for 123 456, whatever it was)"
if [[ ${__FV_FM_FOLD[0]} == 0 ]]; then kt_test_pass ok; else kt_test_fail "[${__FV_FM_FOLD[0]}]"; fi
__FV_FM_FOLD=(1 1)
fv.fm._read 0 "$R3" >/dev/null
kt_test_start "fv.fm._read itself empties FOLD of its panel only"
if [[ -z ${__FV_FM_FOLD[0]} && ${__FV_FM_FOLD[1]} == 1 ]]; then kt_test_pass ok; else kt_test_fail "[${__FV_FM_FOLD[*]}]"; fi
__FV_FM_FOLD=(1 1)
fv.fm._fold 0
fv.fm._fold 1
kt_test_start "a decided FOLD is kept (no new probe): 1 stays 1"
if [[ ${__FV_FM_FOLD[0]} == 1 && ${__FV_FM_FOLD[1]} == 1 ]]; then kt_test_pass ok; else kt_test_fail "[${__FV_FM_FOLD[*]}]"; fi
fv.fm._load 0 "$R1" >/dev/null
__FV_FM_INC[0]=1
fv.fm._fold 0
kt_test_start "an incomplete read (INC 1) is never trusted: FOLD 0 even on a folding file system"
if [[ ${__FV_FM_FOLD[0]} == 0 ]]; then kt_test_pass ok; else kt_test_fail "[${__FV_FM_FOLD[0]}]"; fi
__FV_FM_INC[0]=0
R5=$TMP/r5
fmt_tree "$R5" f:abc >/dev/null
fv.fm._load 0 "$R5" >/dev/null
__FMFV_0_name=(abc ABC ..) __FV_FM_UP[0]=2 __FV_FM_FOLD[0]=''
fv.fm._fold 0
kt_test_start "a listing that has both abc and ABC (a case-sensitive folder, faked over a folder that does hold 'abc'): FOLD 0 without a probe, even where 'ABC' exists"
if [[ ${__FV_FM_FOLD[0]} == 0 ]]; then kt_test_pass ok; else kt_test_fail "[${__FV_FM_FOLD[0]}]"; fi
__FMFV_0_name=(ABC ..) __FV_FM_UP[0]=1 __FV_FM_D[0]=$TMP/gone __FV_FM_FOLD[0]=''
fv.fm._fold 0
kt_test_start "a name whose other-case form is not in the folder (the folder is gone here): FOLD 0 on every file system"
if [[ ${__FV_FM_FOLD[0]} == 0 ]]; then kt_test_pass ok; else kt_test_fail "[${__FV_FM_FOLD[0]}]"; fi
fv.fm._load 0 "$R3" >/dev/null
fv.fm._load 1 "$R1" >/dev/null
__FV_FM_FOLD=(1 0)
fv.fm._swap
kt_test_start "Ctrl+U swaps FOLD with the folders"
if [[ ${__FV_FM_FOLD[0]} == 0 && ${__FV_FM_FOLD[1]} == 1 && ${__FV_FM_D[0]} == "$R1" ]]; then kt_test_pass ok; else kt_test_fail "[${__FV_FM_FOLD[*]}] [${__FV_FM_D[*]}]"; fi
fv.fm._load 0 "$S" >/dev/null
fv.fm._load 1 "$S" >/dev/null
__FV_FM_FOLD=('' '')
DIRS=("$S" "$S")
POST=''
qgo ctrl:s
kt_test_start "the real probe inside a session (no injection): FOLD of both panels decided at the first search (S has letters: 0 or 1 as '[[ -e ]]' says)"
if [[ -e $S/ALPHA ]]; then truth=1; else truth=0; fi
if [[ ${Q[2]-} == "$truth" && ${Q[3]-} == '' ]]; then kt_test_pass ok; else kt_test_fail "[${Q[*]}] truth $truth"; fi
if (( truth )); then
    KEYS=(ctrl:s); typ AL; qgo "${KEYS[@]}"
    qwant "a folding folder (real probe): 'AL' finds alpha" alpha 'Search: AL' 0 AL
else
    KEYS=(ctrl:s); typ AL; qgo "${KEYS[@]}"
    qwant "a case-sensitive folder (real probe): 'A' finds Avocado, 'L' nothing after it: the prefix stays 'A'" Avocado 'Search: A' 0 A
fi

kt_test_section "013: rule 4: a character repaints the old and the new row and the status row"
DIRS=("$M" "$M")
PLOG=$TMP/paint.log
eval "fm_pt_$(declare -f fv.fm._paint)"
fv.fm._paint() {
    fm_pt_fv.fm._paint "$@"
    if [[ -n $PLOG ]]; then
        local -n t_d=${1}_data
        printf 'p%s %s %s %s\n' "${t_d[Num]-}" "$2" "$3" "${t_d[Focused]}" >> "$PLOG"
    fi
}
eval "fm_bd_$(declare -f fv.fm._barDraw)"
fv.fm._barDraw() {
    fm_bd_fv.fm._barDraw "$@"
    local -n t_b=${1}_data
    if [[ -n $PLOG && ${t_b[Part]} == s && ${FV_DRAW_VIEW-} == "$1" ]]; then printf 'b%s %s\n' "${t_b[Num]}" "${__FV_FM_SO:-0}" >> "$PLOG"; fi
}
# plog KEY... — the Painter / status draws the keys cause after the first paint
plog() {
    local base l n=0
    : > "$PLOG"
    fm_keys "$TMP/p.keys" "$@" || return
    fm_run HOME=/nonexistent -- --fv-keys /dev/null "${DIRS[@]}"
    base=$(wc -l < "$PLOG")
    : > "$PLOG"
    fm_run HOME=/nonexistent -- --fv-keys "$TMP/p.keys" "${DIRS[@]}"
    REPLY=''
    while IFS= read -r l; do
        n=$(( n + 1 ))
        if (( n > base )); then REPLY+="$l|"; fi
    done < "$PLOG"
}
POST='__FV_FM_FOLD=(0 0)'
plog ctrl:s
kt_test_start "Ctrl+S: the status row only (no row, no page): b0 1"
if [[ $REPLY == 'b0 1|' ]]; then kt_test_pass ok; else kt_test_fail "[$REPLY]"; fi
plog ctrl:s raw:f
kt_test_start "'f' (row 0 -> 1, neighbours): one Painter call for rows 0-1 (Focused 1), then the status row, once"
if [[ $REPLY == 'b0 1|p0 0 2 1|b0 1|' ]]; then kt_test_pass ok; else kt_test_fail "[$REPLY]"; fi
plog ctrl:s raw:f raw:1
kt_test_start "'f1' (row 1 -> 10): one call for row 1, one for row 10, then the status row"
if [[ $REPLY == 'b0 1|p0 0 2 1|b0 1|p0 1 2 10|p0 10 11 10|b0 1|' ]]; then kt_test_pass ok; else kt_test_fail "[$REPLY]"; fi
plog ctrl:s raw:f raw:1 raw:x
kt_test_start "... a character nothing matches repaints nothing at all"
if [[ $REPLY == 'b0 1|p0 0 2 1|b0 1|p0 1 2 10|p0 10 11 10|b0 1|' ]]; then kt_test_pass ok; else kt_test_fail "[$REPLY]"; fi
plog ctrl:s raw:f raw:1 raw:2
kt_test_start "'f12' after 'f1' (row 10 -> 12): the same, two row calls (rows 10 and 12) and the status row, no page"
if [[ $REPLY == 'b0 1|p0 0 2 1|b0 1|p0 1 2 10|p0 10 11 10|b0 1|p0 10 11 12|p0 12 13 12|b0 1|' ]]; then kt_test_pass ok; else kt_test_fail "[$REPLY]"; fi
plog ctrl:s raw:f raw:3
kt_test_start "'f3' (row 30, off the page): the page is painted once (rows 0-17, Focused 30), then the status row"
if [[ $REPLY == 'b0 1|p0 0 2 1|b0 1|p0 0 17 30|b0 1|' ]]; then kt_test_pass ok; else kt_test_fail "[$REPLY]"; fi
plog ctrl:s raw:f raw:1 raw:0 "$K_BS"
kt_test_start "'f10' (no row moves), then Backspace to 'f1' (still f10): one status row each, no Painter call"
if [[ $REPLY == 'b0 1|p0 0 2 1|b0 1|p0 1 2 10|p0 10 11 10|b0 1|b0 1|b0 1|' ]]; then kt_test_pass ok; else kt_test_fail "[$REPLY]"; fi
plog ctrl:s raw:f raw:1 "$K_ESC"
kt_test_start "Esc: the status row once (the entry back), no row"
if [[ $REPLY == 'b0 1|p0 0 2 1|b0 1|p0 1 2 10|p0 10 11 10|b0 1|b0 1|' ]]; then kt_test_pass ok; else kt_test_fail "[$REPLY]"; fi
PLOG=''

kt_test_section "013: PATH='' (no fork on the search's key paths, the fold probe included)"
DIRS=("$S" "$S")
KEYS=(ctrl:s); typ ab; KEYS+=("$K_BS" ctrl:s raw:${ESC}b "$K_ESC" ctrl:s raw:A tab ctrl:s raw:z down)
POST=''
go "${KEYS[@]}"
GF=$FM_GRID rcf=$FM_RC
POST="PATH=''"
go "${KEYS[@]}"
kt_test_start "a whole flow (typing, Backspace, next, Alt key, Esc, Tab, an ignored key) under PATH='': rc 0, nothing on stderr, the screen as with a PATH"
if [[ $rcf == 0 && $FM_RC == 0 && -z $FM_ERR && -z $FM_VT && $FM_GRID == "$GF" ]]; then kt_test_pass ok
else kt_test_fail "rc $rcf / $FM_RC err [$FM_ERR] vt [$FM_VT]: same screen=$([[ $FM_GRID == "$GF" ]] && echo 1 || echo 0)"; fi
KEYS=(ctrl:s); typ ab; KEYS+=(raw:x ctrl:s raw:${ESC}z)
fm_keys "$TMP/e.keys" "${KEYS[@]}"
POST=''
fm_run HOME=/nonexistent -- --fv-keys "$TMP/e.keys" "${DIRS[@]}"
GF=$FM_GRID rcf=$FM_RC
POST="PATH=''"
fm_run HOME=/nonexistent -- --fv-keys "$TMP/e.keys" "${DIRS[@]}"
kt_test_start "the same ending in a search (no F10, rc 255): the search screen is the same without a PATH, 'Search:' on the status row"
if [[ $rcf == 255 && $FM_RC == 255 && -z $FM_ERR && $FM_GRID == "$GF" && ${FM_ROW[20]:1:38} == 'Search: ab  '* ]]; then kt_test_pass ok
else kt_test_fail "rc $rcf / $FM_RC err [$FM_ERR] row [${FM_ROW[20]}]"; fi
POST=''

kt_test_log "013_Search.sh completed"
