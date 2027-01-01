#!/usr/bin/env bash
# 077_UnpackAsk.sh - Alt+F9: the answers to a conflict, for each archive its own; Esc there; the question for a folder
# of its own that is not whole; a folder that is there already. The rest: 076_Unpack.sh, 078_UnpackMore.sh.

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fm_testlib.sh"
fm_init "$(basename "$0" .sh)" "$@"
source "$FM_TESTS_DIR/fm_steplib.sh"
source "$FM_TESTS_DIR/fm_pluglib.sh"
source "$FM_TESTS_DIR/fm_tstlib.sh"
source "$FM_TESTS_DIR/fm_cplib.sh"
source "$FM_TESTS_DIR/fm_unlib.sh"
T0='zq_other=other zq_sub/'
OA='a/ a/one=one of a.tar.tst a/two=two of a.tar.tst' OC='c/ c/one=one of c.tst c/two=two of c.tst'
O9=("$A9" 'key kbAltO o' "$ENTER" "$W")
# bad CODE - a step's: what `Get` does for b.tst; for the others all is well
bad() { gd "if [[ \$1 == *b.tst ]]; then $1; else $GETS; fi; return 0"; }

kt_test_section "077: the questions"
un "$ALL3" "${O9[@]}" 'key kbChar s' "$W" 'key kbChar o' "$W"
u '"all" is for one archive: the second skipped, the third asked about again' '[[ -z $E$Q && $M == "b.tst " ]] && tree "one=one of c.tst two=two of c.tst $T0"'
un "$ALL3" "${O9[@]}" "$ESC" "$W" 'snap 1'
load 1; u 'Esc in the question about the second: the first stays, no box, no third' '[[ -z $E$Q && $TXT != *exists* && $M == "b.tst c.tst " && $CALLS != *Open3* ]] && tree "one=one of a.tar.tst two=two of a.tar.tst $T0"'
HALF=$(bad 'printf half > "$3/one"; __tw[0]="?a link in it"; __tw[1]="bad crc"')
un "$ALL3" "$HALF" "${G9[@]}" "$ENTER" "$W" "$ESC"
u 'a folder of its own that is not whole: one question, Enter is No' \
    '[[ $AS == "Unpack b.tst=The tool reported an error for 1 folder: one: a link in it; two: bad crc. Copy it all the same?|" && $E == "Unpacked 3 b=one: a link in it; two: bad crc|;" && $M == "b.tst " ]] && tree "$OA $OC $T0"'
un "$ALL3" "$HALF" "${G9[@]}" 'key kbChar y' "$W" "$ESC"
u '... Yes: it is there, and the row; the mark stays' '[[ $E == "Unpacked 3 b=one: a link in it; two: bad crc|;" && $M == "b.tst " ]] && tree "$OA b/ b/one=half $OC $T0"'
un "$(f9 b.tst)" "run mkdir $D2/b; echo mine > $D2/b/mine; echo old > $D2/b/one" "$A9" 'key kbAltO o' "$ENTER" "$W" 'snap 1' 'key kbChar o' "$W"
load 1; u 'a folder of that name is there: merged, with the question' '[[ -z $E$Q && $TXT == *exists* ]] && tree "b/ b/mine=mine b/one=one of b.tst b/two=two of b.tst $T0"'

kt_test_section "077: a file in a folder that is there keeps its place: the archive keeps its mark"
# (the folders a, b and c are there, each with an old `one`; that of b/one is newer than the archive's, b/two is older)
cat > "$TMP/there" <<'THERE'
mkdir "$D2/a" "$D2/b" "$D2/c"
for n in a b c; do echo "old $n" > "$D2/$n/one"; done
echo 'old b' > "$D2/b/two"
touch -t 203001010000 "$D2/b/one"; touch -t 200101010000 "$D2/b/two"
THERE
un "$ALL3" 'run source $TMP/there' "${G9[@]}" 'key kbChar s' "$W" 'key kbChar l' "$W" 'key kbChar o' "$W"
u '"Skip all", "Overwrite older" with one that is newer, "Overwrite all": the third alone loses its mark' \
    '[[ -z $E$Q && $M == "a.tar.tst b.tst " ]] && tree "a/ a/one=old a a/two=two of a.tar.tst b/ b/one=old b b/two=two of b.tst $OC $T0"'
un "$ALL3" 'run source $TMP/there' "run rm $D2/c/one; mkdir $D2/c/one" "${G9[@]}" 'key kbChar a' "$W" 'key kbChar s' "$W" 'key kbChar a' "$W" 'key kbChar o' "$W" 'key kbChar o' "$W" "$ESC"
u 'asked for each, one skipped; both overwritten; a folder in the place of a file' \
    '[[ $E == "Unpacked 3 c="*"|"*";" && $E != *";"*";"* && $M == "a.tar.tst c.tst " ]] && tree "a/ a/one=old a a/two=two of a.tar.tst b/ b/one=one of b.tst b/two=two of b.tst c/ c/one/ c/two=two of c.tst $T0"'
un "$(f9 b.tst)" 'run fv.fm._mark 0 1 b.tst' "run mkdir -p $D2/b/one" "$A9" 'key kbAltO o' "$ENTER" "$W" "run rmdir $D2/b/one; echo old > $D2/b/one" 'key kbAltR r' "$W" 'key kbChar s' "$W"
u 'skipped in a Retry' '[[ $E == "Unpacked 1 b="*"| retry;" && -z $Q && $M == "b.tst " ]] && tree "b/ b/one=old b/two=two of b.tst $T0"'

kt_test_log "077_UnpackAsk.sh completed"
