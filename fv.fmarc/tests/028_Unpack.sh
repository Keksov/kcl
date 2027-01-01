#!/usr/bin/env bash
# 028_Unpack.sh - Alt+F9 on real archives, by keys: three with a damaged one in the middle, a folder of its own that
# is there already, a tar without one, what is no archive, an entry in the place of its own archive, one with a
# folder of its own that is not whole. What the keys and the box do: fv.fm/tests/076 to 078; what
# is unpacked: 020-023. Keys: fma_steplib.sh.
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fma_testlib.sh"
fma_init "$(basename "$0" .sh)" "$@"
source "$FM_SUITE_DIR/fma_cplib.sh"
arcs "$L" <<'ARCS'
zinit; ze docs/ mode=40755 os=3; ze docs/b d=in-docs; ze -x d=dash; zend > m.zip
zinit; ze a.txt d=text; zend > cut.zip
zinit; ze self.zip d=bad; ze ok d=1; zend > self.zip
zinit; ze in/ok d=1; ze in/bad d=2 crc=7; ze ../up d=up; zend > part.zip
{ th d/ 5 '' '' 755; th d/f 0 '' 1234 644; tend; } > a.b.tar
zinit; ze d/ mode=40755 os=3; ze d/f d=1234; zend > a.b.zip
ARCS
head -c 40 "$L/cut.zip" > "$L/n"; mv "$L/n" "$L/cut.zip"; echo text > "$L/plain"
A9='key kbAltF9' OW='key kbAltO o'
G9=("$A9" "$ENTER" "$W")

obj
if ! tarchive.can zip extract; then skip "zips" "$RESULT"; else
kt_test_section "028: archives as they are"
# (AB: a zip of the same where there is no GNU tar)
AB=a.b.tar; if ! ktool.gnu tar; then AB=a.b.zip; fi
F m.zip cut.zip plain "$AB"
ON_T='mkdir a.b; echo mine > a.b/mine'
cp_ "${STEPS_[@]}" "${G9[@]}" "$ESC" 'run pan 1'
on 1; c5 "a cut one and a text among them: one box, the others are there, each in its folder, one of which was there" \
    '[[ $T_ == "a.b/ a.b/d/ a.b/d/f=1234 a.b/mine=mine keep=keep m/ m/-x=dash m/docs/ m/docs/b=in-docs " && $MARKS == 2 && $ERR == "Unpacked 4 "*"cut.zip="*"|"* && $ERR == *"plain="*"|"* && $ERR != *";"*";"* && -z $Q$ASK ]]'
F "$AB"
cp_ "${STEPS_[@]}" "${G9[@]}" 'run fv.fm._focus 0 plain' "${G9[@]}" "$ESC"
c5 "$AB, without a folder of its own; a text" '[[ $T_ == "d/ d/f=1234 keep=keep " && $ERR == "Unpacked 1 plain="*"|;" ]]'

kt_test_section "028: what is not whole, and the archive itself"
F part.zip
cp_ "${STEPS_[@]}" "$A9" "$OW" "$ENTER" "$W" 'key kbChar y' "$W" "$ESC"
c5 "its own folder is not whole: asked; Yes; nothing beside the target" \
    '[[ $T_ == "keep=keep part/ part/in/ "*"part/in/ok=1 " && $ASK == "The tool reported an error for 1 folder: in: "*CRC*"Copy it all the same?|" && $ERR == "Unpacked 1 part=in: "*"../up"*"|;" && ! -e $TMP/o/up ]]'
F self.zip
a=$(cksum < "$L/self.zip")
cp_ "${STEPS_[@]}" "$A9" "type $L" "$ENTER" "$W" 'key kbChar o' "$W" "$ESC"
b=$(cksum < "$L/self.zip")
kt_test_start "an entry with the archive's name, into its own folder: refused, the archive is as it was"
if [[ -z $FM_ERR$BAD && $a == "$b" && $(<"$L/ok") == 1 && -z $LEFT && $ONS == 0 && $ERR == "Unpacked 2 self.zip=refused: the file of that name in the target is an archive to unpack"*"|"*";" ]]; then kt_test_pass ok; else kt_test_fail "errors [$ERR] left [$LEFT] asked [$Q] around [$OUTS] sums [$a] [$b]"; fi
fi
kt_test_log "028_Unpack.sh completed"
