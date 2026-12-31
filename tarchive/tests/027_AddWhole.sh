#!/usr/bin/env bash
# AddWhole - addJob: the statuses, by false programs; what has changed since the
# manifest was read; the refusals and the words. (What is added, byte by byte: 025.)
source "$(dirname "${BASH_SOURCE[0]}")/tar_testlib.sh"
t_init AddWhole "$0" "$@"
source "$(dirname "${BASH_SOURCE[0]}")/../../ttreecmp/ttreecmp.sh"
# (all of the file, not indented)
if gnutar "adding to a tar"; then
cd "$TMP" || exit 1
umask 022
added
mkdir f fz
D=$TMP/1 N=(f d)
man M "$D/f" "$D/d"

kt_test_section "027: the statuses"
G=$(type -P gzip) DD=$(type -P dd)
old big z; if [[ -n $G ]]; then "$G" -c < t.tar > t.tar.gz; fi
# (the listing, `how` and `end`; the packing, `endc`)
printf '#!/bin/sh\ncase $1 in --version) echo "tar (GNU tar) 9.9"; exit ;; -c) "%s" "$@"; exit "$(cat "%s/endc")" ;; esac\n"%s" "$@" | sed "$(cat "%s/how")"\nexit "$(cat "%s/end")"\n' "$TAR" "$TMP" "$TAR" "$TMP" "$TMP" > f/tar
printf '#!/bin/sh\nread -r c d < "%s/endz"\nif [ "$1" = -dc ]; then "%s" -dc; exit "$d"; fi\n"%s" -c; exit "$c"\n' "$TMP" "$G" "$G" > fz/gzip
# (`when`: words of the call that fails, after its work, or with a `!` in place of it)
printf '#!/bin/sh\nw=$(cat "%s/when")\ncase " $* " in *"${w#!}"*) case $w in !*) ;; *) "%s" "$@" ;; esac; exit 1 ;; esac\nexec "%s" "$@"\n' "$TMP" "$DD" "$DD" > fz/dd
chmod +x f/tar fz/gzip fz/dd
# st WHAT KIND LIST PACK GZIP UNGZIP DD SED WANT: these statuses; the call of dd that fails; what sed makes of the lines
# of tar's list. WANT: the status, how many names came, and what is said among other things
st() {
    echo "$3" > end; echo "$4" > endc; echo "$5 $6" > endz; echo "${7:-none}" > when; echo "$8" > how; rm -f "out/s.$2"
    KCL_GNU_TAR=$TMP/f/tar PATH=$TMP/fz:$PATH goes addJob "t.$2" A "$D" N '' M "$L" "$TMP/out/s.$2"
    kt_test_start "$1"
    local w=${9#* } n
    n=$(grep -c . told)
    if [[ "$R $n" == "${9%% *} ${w%% *}" && $(<told.err) == *"${w#* }"* && ( $R != 0 || ! -s told.err ) ]]; then kt_test_pass "$R"; else kt_test_fail "$R $n [$(<told.err)] want [$9]"; fi
}
E="tar: the parts that stay cannot be copied"
st "all is well" tar 0 0 0 0 '' '' "0 6 "
st "the listing fails: nothing is packed" tar 2 0 0 0 '' '' "2 0 tar: it cannot be read whole"
st "a block elsewhere" tar 0 0 0 0 '' '/ z$/s/^block 1/block 2/' "2 0 tar: block 1173 of it is not what tar takes it for"
st "packing fails" tar 0 1 0 0 '' '' "1 6 "
st "packing is killed" tar 0 137 0 0 '' '' "137 6 "
st "no fullblock" tar 0 0 0 0 'iflag=fullblock count=0' '' "2 0 tar: this dd has no fullblock"
st "dd fails" tar 0 0 0 0 'bs=512 skip=0' '' "2 0 $E"
st "... where zeros must be" tar 0 0 0 0 '!count=1 ' '' "2 0 $E"
st "... behind what is new" tar 0 0 0 0 'if=/dev/zero' '' "2 6 $E"
if [[ -n $G ]]; then
    st "gzip: all is well" tar.gz 0 0 0 0 '' '' "0 6 "
    st "gzip: the listing fails" tar.gz 2 0 0 0 '' '' "2 0 tar: it cannot be read whole"
    st "gzip: packing fails" tar.gz 0 1 0 0 '' '' "1 6 "
    st "gzip: it fails to pack" tar.gz 0 0 1 0 '' '' "2 6 "
    st "gzip: both" tar.gz 0 2 1 0 '' '' "2 6 "
    st "gzip: it fails to unpack" tar.gz 0 0 0 1 '' '' "2 0 tar: it cannot be read whole"
    # (well for the first two, which find where everything is)
    printf '#!/bin/sh\nif [ "$1" = -dc ]; then "%s" -dc; echo x >> "%s/calls"; [ "$(grep -c x "%s/calls")" -lt 3 ]; exit; fi\nexec "%s" -c\n' "$G" "$TMP" "$TMP" "$G" > fz/gzip
    : > calls; st "gzip: it fails to unpack for the copying alone" tar.gz 0 0 0 0 '' '' "2 6 "
fi
if [[ -n $G ]]; then
    halves; rm -f out/s.tar.gz; KCL_GNU_TAR=$TMP/fh/tar PATH=$TMP/fh:$PATH goes addJob t.tar.gz A "$D" N '' M "$L" "$TMP/out/s.tar.gz"
    is "gzip speaks in the middle of a name: the one is a name, the other a word" "$R $(<told)|$(LC_ALL=C sort told.err)" "0 half a|$TMP/fh/tar: a word"$'\n'"gzip: a word"
fi
cat p.z p.x > t.tar; call list t.tar A; N=(f); man M "$D/f"; rm -f "$O"; goes addJob t.tar A "$D" N '' M "$L" "$O"
is "an archive that is cut off gets no end by this" "$R $(<told) $(<told.err)" "2  tar: it is cut off"

kt_test_section "027: what has changed since the manifest was read"
# late WHAT WANT: src/d has changed; testJob and verify
late() { rm -f "$O"; goes addJob t.tar A "$TMP/src" N '' M "$L" "$O"; r=$R; whole "$O" A '' M ''; is "$1" "$r $R" "$2"; }
mkdir -p src/d; echo 1 > src/d/a; old z d dold; N=(d); man M "$TMP/src/d"
late "nothing" "0 0 0 4"
echo 2 > src/d/b; late "one more file" "0 0 1 d/b: it should not be there"; rm src/d/b
echo 4444 > src/d/old; late "one of a name that is in the archive: it is there twice, and the new one is seen" "0 0 1 d/old: another size"; rm src/d/old
echo 333 > src/d/a; late "another size" "0 0 1 d/a: another size"
rm src/d/a; late "one less" "0 0 1 d/a: it is missing, 1 in all"
mv src/d src/e; rm -f "$O"; goes addJob t.tar A "$TMP/src" N '' M "$L" "$O"; is "the source is gone" "$R" 2
mv src/e src/d; echo 1 > src/d/a

kt_test_section "027: nothing is written over"
old z d f up vx; N=(f); man M "$D/f"; rm -f "$O"
call addJob t.tar A "$D" N '' M "$L" "$O" W; echo mine > "$O"; r=0; "${W[@]}" > told 2> told.err || r=$?
kt_test_start "what came there before the command ran"
if (( r )) && [[ $(<"$O") == mine && -s told.err ]]; then kt_test_pass "$r"; else kt_test_fail "$r [$(<told.err)] stdout [$(<told)] OUT [$(head -c 99 "$O" | cat -v)]"; fi
W=(old)
# no WHAT WANT ARG...
no() { local w=$1 want=$2; shift 2; call addJob "$@" W; is "$w" "$R ${W[*]}" "$want old"; }
no "OUT is there" "1 something is there already under the name of the new archive" t.tar A "$D" N '' M "$L" "$O"
no "OUT is the archive itself" "1 something is there already under the name of the new archive" t.tar A "$D" N '' M "$L" "$TMP/t.tar"
rm -f "$O"
no "its folder is not" "1 the folder for the new archive is not there" t.tar A "$D" N '' M "$L" "$TMP/nope/x.tar"
no "no folder for the list" "1 no folder of its own for the list of names" t.tar A "$D" N '' M "$TMP/nope" "$O"
no "no folder to pack from" "1 the folder to pack from is not there" t.tar A "$TMP/nope" N '' M "$L" "$O"
n=(d); no "OUT in what is packed" "1 the new archive would lie in what is packed" t.tar A "$D" n '' M "$L" "$D/d/x.tar"
no "the list in it" "1 the list of names would lie in what is packed" t.tar A "$D" n '' M "$D/d/s" "$O"
no "no archive" "1 no regular file" nope A "$D" N '' M "$L" "$O"
E='1 no folder of this archive'
for i in nope f z d/ ./d /d D; do no "INTO $i" "$E" t.tar A "$D" N "$i" M "$L" "$O"; done
no "INTO an unsafe one" "1 nothing is put into a folder with an unsafe name" t.tar A "$D" N .. M "$L" "$O"
{ hd was 2 0 ../out; hd was/ 5 0 ''; tend; } > w.tar; call list w.tar C
no "INTO a folder that was a link" "1 was: an earlier entry of this name is no folder, nothing is unpacked below it" w.tar C "$D" N was M "$L" "$O"
man X "$D/gone"; NX=(gone); no "M knows of a source that is gone" "1 gone: this source is not there or was not read whole" t.tar A "$D" NX '' X "$L" "$O"
KCL_GNU_TAR=/nowhere/tar call addJob t.tar A "$D" N '' M "$L" "$O" W; is "no tar" "${R%%: *}" "1 no GNU tar"
zinit; ze a d=x; zend > z.zip; call list z.zip Q; call addJob z.zip Q "$D" N '' M "$L" "$TMP/out/z.zip" W
kt_test_start "a zip: not yet"; if [[ $R == "1 adding to a zip is not there yet" || $R == "1 "*7-Zip* ]]; then kt_test_pass "$R"; else kt_test_fail "$R"; fi

kt_test_section "027: malformed"
no "no name for a file" "2 " '' A "$D" N '' M "$L" "$O"
no "no such arrays" "2 " t.tar nope_ "$D" N '' M "$L" "$O"
no "a relative DIR" "2 " t.tar A 1 N '' M "$L" "$O"
no "a relative LISTS" "2 " t.tar A "$D" N '' M l "$O"
no "a relative OUT" "2 " t.tar A "$D" N '' M "$L" x.tar
no "no such NAMES" "2 " t.tar A "$D" nope_ '' M "$L" "$O"
no "no such M" "2 " t.tar A "$D" N '' nope_ "$L" "$O"
n=(); no "no names" "2 " t.tar A "$D" n '' M "$L" "$O"
for x in '' .. d/in; do n=("$x"); no "a name [$x]" "2 " t.tar A "$D" n '' M "$L" "$O"; done
n=(d); no "M is of another one" "2 " t.tar A "$D" n '' M "$L" "$O"
n=(f d); no "... of less" "2 " t.tar A "$D" n '' M "$L" "$O"
man X "$D/f" "$D/d"; no "... of more" "2 " t.tar A "$D" N '' X "$L" "$O"
n=(d f); no "... in another order" "2 " t.tar A "$D" n '' X "$L" "$O"
call addJob t.tar A "$D" N '' M "$L" "$O"; is "eight arguments" "$R" "2 "
is "nothing was made" "$(ls "$O" 2>/dev/null)" ''

kt_test_section "027: the words"
mkdir else w; printf 'rest\n' > in; N=(d f); man M "$D/d" "$D/f"; old z f
call addJob t.tar A "$D" N '' M "$TMP/w" "$O" W; x=$(LC_ALL=C cksum < t.tar)
is "two lists: the names that go, those that come" "$(cd w && for i in *; do tr '\0' ' ' < "$i"; done)" $'f\nd f '
{ ( cd else && export TAR_OPTIONS='--exclude=* -h' LC_ALL=C.UTF-8 GZIP=-t; exec "${W[@]}" ) > told 2> told.err; IFS= read -r y; } < in; whole "$O" A '' M ''
is "run elsewhere, with options in the environment; stdin is left alone" "$R $(<told.err) $(ls -A else) $y" "0 0 ${#B_name[@]}   rest"
is "a line per source on stdout, as it is called there" "$(LC_ALL=C sort told)" $'d/\nd/in\nd/s/\nd/s/new/\nd/s/new/a\nf'
is "the archive is as it was" "$(LC_ALL=C cksum < t.tar)" "$x"
# (in a subshell verify prints its answer, too)
plus() { add 1 '' d f; R=${R% SAID*}; }
STAY=(z); eachAwk "adding" plus "0 0 0 7"
tjob.new && tjob.stage "$TMP/out" && tjob.folder; l=$RESULT s=${l%/*}
call addJob t.tar A "$D" N '' M "$l" "$s/new.tar" W; r=$R
tjob.add -- "${W[@]}" && tjob.run; is "as a job" "$r $RESULT ${TJOB_LINES[0]}" "0 2 0 d/"
tjob.end
fi
kt_test_log "027_AddWhole.sh completed"
