#!/usr/bin/env bash
# 049_Recent.sh - the window of the places (048), what else it shows: the note
# on a file that is not used; settings off, /dev/null, read only; odd names.

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fm_testlib.sh"
fm_init "$(basename "$0" .sh)" "$@"
source "$FM_TESTS_DIR/fm_steplib.sh"
places_tree
g() { printf 'run fv.fm._go %s %q' "${2:-0}" "$1"; }
# short NAME... — the folders under $TMP/r, short enough to be read in a row
mkdir -p -- "$TMP/r/alpha/sub" "$TMP/r/beta" "$TMP/r/gamma"
RA=$TMP/r/alpha RB=$TMP/r/beta RC=$TMP/r/gamma

kt_test_section "049: what keeps the places from their file"
fresh
printf 'something else\n' > "$S.places.a"
cp -- "$S.places.a" "$TMP/foreign"
MSG0=1
run "$(g "$RA")" "$(g "$RB")" "$AD" 'snap 1' "$ESC"
box 1
ok 'a file that is not a list: its note under the rows' '[[ ${BR[-1]} == "Not saved: the file is not a list"* && ${BR[0]} == */alpha ]]'
mkdir -p -- "$TMP/r/held"
run "$(g "$TMP/r/held")" "$(g "$RB")" 'run rmdir -- "$TMP/r/held"' "$AD" "$ENTER" 'key kbChar y' "$AD" 'snap 2' "$ESC"
brows 2
ok '... Yes on a gone place: gone for the session, the file untouched' '[[ $ROWS_ != */held\|* && $(< "$S.places.a") == "$(< "$TMP/foreign")" ]]'
MSG0=''
fresh
seed a "$RA" ''
chmod a-w "$S.places.a"
# (root, and an administrator on Cygwin, write to it all the same)
if ! { : >> "$S.places.a"; } 2>/dev/null; then
    run "$(g "$RB")" 'key kbIns' "$AD" 'snap 1' "$ESC"
    box 1
    ok 'a file that is read only (an add before the list is read): its note' '[[ ${BR[-1]} == "Not saved: the file is read only" ]]'
fi
chmod u+w "$S.places.a"
fresh
RO=1
run "$(g "$RA")" 'key kbIns' "$AD" 'snap 1' "$ESC"
RO=''
brows 1
ok 'read only settings: no note' '[[ $ROWS_ == *"/one|" && ! -e $S.places.a ]]'
SS=$S
for S in '' /dev/null; do
    run "$(g "$RA")" 'key kbIns' "$(g "$RB")" "$AD" 'snap 1' "$ESC"
    brows 1
    ok "settings [${S:-off}]: the places of the session, no note" '[[ $ROWS_ == */alpha\|*"/one|" && $ROWS_ != *"Not saved"* ]]'
done
S=$SS
# (each word of `reason`, on a list that only says it)
why() {
    local -A fk_data=([reason]=$1)
    local __FV_FM_APP=x __FV_FM_CFGRO=${2-}
    local -A __FV_FM_RCO=([a]=fk [b]='')
    fk.List() { :; }
    fv.fm._rcWhy 0
    printf '%s;' "$REPLY"
    unset -f fk.List
}
kt_test_start 'the note for each reason'
a=$(why none; why toolong; why foreign; why unreadable; why notfile; why readonly; why readonly 1; why folder; why write)
w=';;Not saved: the file is not a list of kfm;Not saved: the file cannot be read;Not saved: not a regular file;Not saved: the file is read only;;Not saved: its folder cannot be made;Not saved: the file cannot be written;'
if [[ $a == "$w" ]]; then kt_test_pass ok; else kt_test_fail "$a"; fi

kt_test_section "049: odd names"
fresh
O_=$TMP/odds
mkdir -p -- "$O_"
deep=$O_/$(printf 'd%.0s' {1..120})/$(printf 'e%.0s' {1..120})/$(printf 'f%.0s' {1..60})
names=() shown=()
odd() { if mkdir -p -- "$1" 2>/dev/null && [[ -d $1 ]]; then names+=("$1") shown+=("$2"); fi; }
odd "$O_/"$'l\nf' '*l?f'
odd "$O_/"$'t\tb' '*t?b'
odd "$O_/"$'e\es' '*e?s'
odd "$O_/"$'i\xffv' '*i*v'
odd "$deep" '*ffff*'
odd "$O_/-dash" '*/-dash'
odd "$O_/%41" '*/%41'
odd "$O_/\$(x)" '*/$(x)'
steps=()
for (( i = 0; i < ${#names[@]}; i++ )); do
    steps+=("run fv.fm._go 0 ${names[i]@Q}" "run fv.fm._go 0 ${B@Q}" "$AD" "snap $i" "$ENTER" "st $i")
done
run "${steps[@]}"
bad=''
for (( i = 0; i < ${#names[@]}; i++ )); do
    box $i
    state $i
    [[ ${BR[0]} == ${shown[i]} ]] || bad+=" row$i[${BR[0]}]"
    [[ ${ST[0]} == "${names[i]}" ]] || bad+=" to$i[${ST[0]@Q}]"
done
ok "names with LF, TAB, ESC, a bad byte, 300 characters, -, %, \$(x): as in the panels, gone to exactly (${#names[@]} of 8)" \
    '[[ -z $bad && ${#names[@]} -ge 5 ]] || { echo "$bad"; false; }'

# (fv.fm._nm has a short way for printable ASCII; a copy of it with that way
# shut goes the long one)
kt_test_start 'a cut name: the short way for ASCII gives what the long one does'
cuts() {
    local s w
    CUTS=''
    for s in "$@"; do
        for w in -1 0 1 2 3 9 20 37 200 1000; do
            fv.fm._nm "$s" "$w"; CUTS+="[$REPLY:$RESULT]"
            fv.fm._nmid "$s" "$w"; CUTS+="{$REPLY}"
        done
    done
}
texts=('' ' ' '   ' 'a b   ' '  a' abc '/x/y   ' 'cd ..  ' / // /short 'a\b\\c' '*[x]?' '%s $(x) `y` "z"' "it's ~!@#^&()-+={}|;:,<>."
    /a_long_folder/and_a_second_one/a_third_one/end "/one/$(printf 'n%.0s' {1..60})" "/two words /a b  c /d  " "$(printf 'k%.0s' {1..999})"
    "$(printf 'k%.0s' {1..1000})" "$(printf 'k%.0s' {1..1001})")
cuts "${texts[@]}"; a=$CUTS
d=$(declare -f fv.fm._nm)
q=${d/'$1 != $__FV_VS_PNA'/'-z x'}
eval "$q"
cuts "${texts[@]}"
eval "$d"
if [[ $q != "$d" && $a == "$CUTS" && ${#a} -gt 5000 ]]; then kt_test_pass "${#texts[@]} texts, 10 widths"; else kt_test_fail "short [${a:0:600}] long [${CUTS:0:600}]"; fi

kt_test_log "049_Recent.sh completed"
