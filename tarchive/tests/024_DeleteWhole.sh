#!/usr/bin/env bash
# DeleteWhole - deleteJob in each compression, and unpacked again; what is cut off,
# damaged or not understood is refused; the statuses, by false programs; the
# refusals and the words. (What stays, byte by byte: 023.)
source "$(dirname "${BASH_SOURCE[0]}")/tar_testlib.sh"
t_init DeleteWhole "$0" "$@"
source "$(dirname "${BASH_SOURCE[0]}")/../../ttreecmp/ttreecmp.sh"
# (all of the file, not indented)
if gnutar "deleting from a tar"; then
cd "$TMP" || exit 1
mkdir l out f fz
{ hd a 0 3 ''; dat 3 a; } > p.a; { hd d/ 5 0 ''; hd d/b 0 600000 ''; head -c 600000 /dev/zero | tr '\0' b; zeros 64; } > p.d; { hd c 0 700 ''; dat 700 c; } > p.c
{ cat p.a p.d p.c; tend; } > t.tar
L=$TMP/l O=$TMP/out/o.tar

kt_test_section "024: each compression"
for k in "tar" "tar.gz gzip" "tar.bz2 bzip2" "tar.xz xz" "tar.zst zstd"; do
    p=${k#* } k=${k% *}
    if [[ $p == tar ]]; then p=cat
    elif ! type -P "$p" >/dev/null; then skip "$k" "no $p here"; continue
    else "$p" -c < t.tar > "t.$k"; fi
    u=("$p"); if [[ $p != cat ]]; then u+=(-dc); fi
    # (one in front of what is long, the long one, the last one)
    for n in "a d c" "d a c" "c a d"; do
        call list "t.$k" A; sel ${n%% *}; f=$TMP/out/o.$k; rm -f "$f"
        goes deleteJob "t.$k" A S "$L" "$f"; r=$R; whole "$f" A S '' ''
        { for x in ${n#* }; do cat "p.$x"; done; } > want
        "${u[@]}" < "$f" > got; x=$(wc -c < got)
        # (no cmp -n: that of the BSDs says 1 when one of the two is longer)
        head -c "$(wc -c < want | tr -d ' ')" got | cmp want - > told 2>&1; r+=" $?"
        is "$k without ${n%% *}: status, bytes, blocks, testJob, verify" "$r $(( x % 10240 )) $R $(<told.err)" "0 0 0 0 0 ${#B_name[@]} "
    done
    if [[ $p == cat ]]; then continue; fi
    room; unpack "$f"; is "... unpacked" "$R" "0 whole whole"
done
if type -P gzip >/dev/null; then
    { gzip -c < p.a; { cat p.d p.c; tend; } | gzip -c; } > two.tgz
    call list two.tgz A; sel d; rm -f "$O"; goes deleteJob two.tgz A S "$L" "$TMP/out/two.tgz"; whole "$TMP/out/two.tgz" A S '' ''; is "a gzip of two parts" "$R" "0 0 2"
fi

kt_test_section "024: refused, and why"
# refuse WHAT WORDS [NAME]: x.tar without NAME (a): a status, and these words
refuse() {
    unset -v ${!A_*}; call list x.tar A; sel "${3:-a}"; rm -f "$O"
    goes deleteJob x.tar A S "$L" "$O"
    kt_test_start "$1"
    if [[ $R == [12] && $(<told.err) == *"$2"* ]]; then kt_test_pass "$R"; else kt_test_fail "$R [$(<told.err)] want [$2]"; fi
}
cat p.a p.c > x.tar; refuse "cut off between two entries" "tar: it is cut off"
{ cat p.a p.c; zeros 512; } > x.tar; call list x.tar A; sel a; rm -f "$O"; goes deleteJob x.tar A S "$L" "$O"; r=$R; whole "$O" A S '' ''
is "one block of zeros at the end is an end for tar: the new one has two" "$r $R $(tail -c +1537 "$O" | tr -d '\0' | wc -c | tr -d ' ')" "0 0 0 1 0"
{ cat p.a p.c; tend; } | head -c 1200 > x.tar; call list t.tar A; sel a; rm -f "$O"; goes deleteJob x.tar A S "$L" "$O"; is "cut off in an entry" "$R" 2
{ cat p.a p.c; tend; } > x.tar; printf X | dd of=x.tar bs=1 seek=1030 conv=notrunc 2>/dev/null
rm -f "$O"; goes deleteJob x.tar A S "$L" "$O"; is "a damaged header" "$R" 2
{ cat p.a; hd m M 700 ''; dat 700; cat p.c; tend; } > x.tar; refuse "a part of an archive in several" "in several"
{ cat p.a; px size=x; cat p.c; tend; } > x.tar; rm -f "$O"; goes deleteJob x.tar A S "$L" "$O"; kt_test_start "a header of pax with a bad size"
if [[ $R != 0 ]]; then kt_test_pass "$R $(tail -n 1 told.err)"; else kt_test_fail "$R"; fi
{ cat p.a p.c; hd new 0 0 ''; tend; } > x.tar; call list x.tar A; sel new a; cp t.tar x.tar; rm -f "$O"; goes deleteJob x.tar A S "$L" "$O"
is "the archive is another one now" "$R $(<told.err)" "2 tar: an entry that is to go is not in it"
# a size in 256s: the field is \200, zeros, 2 188 (700); the sum has 190 more
{ hd big 0 $'\200' ''; dat 700; } > p.big
s=$(dd if=p.big bs=1 skip=148 count=6 2>/dev/null); printf -v s '%06o' $(( 8#$s + 190 ))
printf %s "$s" | dd of=p.big bs=1 seek=148 conv=notrunc 2>/dev/null; printf '\002\274' | dd of=p.big bs=1 seek=134 conv=notrunc 2>/dev/null
{ cat p.a p.big p.c; tend; } > x.tar; call list x.tar A; sel a; rm -f "$O"; goes deleteJob x.tar A S "$L" "$O"; r=$R; whole "$O" A S '' ''
is "a size that is no octal number: tar's counts" "$r $R $(head -c 3072 "$O" > got; cat p.big p.c | cmp - got 2>&1)" "0 0 0 2 "
sel big; rm -f "$O"; goes deleteJob x.tar A S "$L" "$O"; r=$R; whole "$O" A S '' ''; is "... it goes" "$r $R" "0 0 0 2"
if type -P gzip >/dev/null; then
    call list t.tar.gz A; sel a
    head -c 700 t.tar.gz > x.tgz; rm -f out/x.tgz; goes deleteJob x.tgz A S "$L" "$TMP/out/x.tgz"; is "a gzip that is cut off" "$R" 2
    i=$(( $(wc -c < t.tar.gz) - 8 )); { head -c "$i" t.tar.gz; printf '\1\2\3\4'; tail -c 4 t.tar.gz; } > x.tgz
    rm -f out/x.tgz; goes deleteJob x.tgz A S "$L" "$TMP/out/x.tgz"; is "... with a wrong check sum" "$R" 2
fi

kt_test_section "024: the statuses"
G=$(type -P gzip) DD=$(type -P dd)
printf '#!/bin/sh\ncase $1 in --version) echo "tar (GNU tar) 9.9"; exit ;; esac\n"%s" "$@" | sed "$(cat "%s/how")"\nexit "$(cat "%s/end")"\n' "$TAR" "$TMP" "$TMP" > f/tar
printf '#!/bin/sh\nread -r c d < "%s/endz"\nif [ "$1" = -dc ]; then "%s" -dc; exit "$d"; fi\n"%s" -c; exit "$c"\n' "$TMP" "$G" "$G" > fz/gzip
# (the first call asks for fullblock. `when`: words of the call that fails, after its work, or with a `!` in place of it)
printf '#!/bin/sh\nw=$(cat "%s/when")\ncase " $* " in *"${w#!}"*) case $w in !*) ;; *) "%s" "$@" ;; esac; echo "dd: a word" >&2; exit 1 ;; esac\nexec "%s" "$@"\n' "$TMP" "$DD" "$DD" > fz/dd
chmod +x f/tar fz/gzip fz/dd
# st WHAT KIND TAR GZIP UNGZIP DD SED WANT: these statuses; the call of dd that fails; what sed makes of tar's lines.
# WANT: the status, and what is said among other things (two processes speak, in any order)
st() {
    echo "$3" > end; echo "$4 $5" > endz; echo "${6:-none}" > when; echo "$7" > how
    call list "t.$2" A; sel c; rm -f "out/s.$2"
    KCL_GNU_TAR=$TMP/f/tar PATH=$TMP/fz:$PATH goes deleteJob "t.$2" A S "$L" "$TMP/out/s.$2"
    kt_test_start "$1"
    if [[ $R == "${8%% *}" && $(<told.err) == *"${8#* }"* && ( $R != 0 || ! -s told.err ) ]]; then kt_test_pass "$R"; else kt_test_fail "$R [$(<told.err)] want [$8]"; fi
}
E="tar: the parts that stay cannot be copied"
st "all is well" tar 0 0 0 '' '' "0 "
st "tar fails" tar 2 0 0 '' '' "2 tar: it cannot be read whole"
st "a block elsewhere" tar 0 0 0 '' '/ d.b$/s/^block 3/block 4/' "2 tar: block 3 of it is not what tar takes it for"
st "the end elsewhere" tar 0 0 0 '' '/Block of NULs/s/^block [0-9]*/block 9/' "2 tar: its end is not where tar finds it"
st "another size" tar 0 0 0 '' '/ c$/s/ 700 / 701 /' "2 tar: the size of an entry is not what tar takes it for"
st "a size that is none" tar 0 0 0 '' '/ c$/s/ 700 / 7x0 /' "2 tar: the size of an entry is not what tar takes it for"
{ hd size/ 5 700 ''; cat p.a p.c; tend; } > t.sz.tar
st "a folder that has a size: tar says it" sz.tar 0 0 0 '' '/ size\/$/s/ 0 / 700 /' "0 "
st "... or 0" sz.tar 0 0 0 '' '/ size\/$/s/ 700 / 0 /' "0 "
st "... or something else" sz.tar 0 0 0 '' '/ size\/$/s/ 7*00* 2/ 512 2/' "2 tar: the size of an entry is not what tar takes it for"
st "an entry less" tar 0 0 0 '' '/ d.b$/d' "2 tar: block 3 of it is not what"
st "an entry more" tar 0 0 0 '' '/ c$/p' "2 tar: its end is not where tar finds it"
st "a line that is none" tar 0 0 0 '' '1s/^block/blick/' "2 tar: tar listed something that is not understood"
st "no fullblock" tar 0 0 0 'iflag=fullblock count=0' '' "2 tar: this dd has no fullblock"
st "dd fails" tar 0 0 0 '!bs=512 skip=0' '' "2 $E"
st "... having written all" tar 0 0 0 'bs=512 skip=0' '' "2 $E"
st "... in the long piece" tar 0 0 0 'bs=65536 count=9 ' '' "2 $E"
st "... where zeros must be" tar 0 0 0 '!count=1 ' '' "2 $E"
st "... at the end" tar 0 0 0 'if=/dev/zero' '' "2 $E"
if [[ -n $G ]]; then
    st "gzip: all is well" tar.gz 0 0 0 '' '' "0 "
    st "gzip: tar fails" tar.gz 2 0 0 '' '' "2 tar: it cannot be read whole"
    st "gzip: packing fails" tar.gz 0 1 0 '' '' "2 "
    st "gzip: unpacking fails" tar.gz 0 0 1 '' '' "2 tar: it cannot be read whole"
    st "gzip: dd fails" tar.gz 0 0 0 'bs=512 skip=0' '' "2 $E"
fi

kt_test_section "024: nothing is written over"
call list t.tar A; sel a
rm -f "$O"; call deleteJob t.tar A S "$L" "$O" W; echo mine > "$O"
r=0; "${W[@]}" > told 2> told.err || r=$?; kt_test_start "what came there before the command ran"
if (( r )) && [[ $(<"$O") == mine && -s told.err ]]; then kt_test_pass "$r"; else kt_test_fail "$r $(<told.err)"; fi
W=(old)
# no WHAT WANT ARG...
no() { local w=$1 want=$2; shift 2; call deleteJob "$@" W; is "$w" "$R ${W[*]}" "$want old"; }
no "OUT is there" "1 something is there already under the name of the new archive" t.tar A S "$L" "$O"
no "OUT is the archive itself" "1 something is there already under the name of the new archive" t.tar A S "$L" "$TMP/t.tar"
rm -f "$O"
no "its folder is not" "1 the folder for the new archive is not there" t.tar A S "$L" "$TMP/nope/x.tar"
no "no folder for the list" "1 no folder of its own for the list of names" t.tar A S "$TMP/nope" "$O"
no "no archive" "1 no regular file" nope A S "$L" "$O"
N=(); no "nothing to delete" "1 nothing to delete" t.tar A N "$L" "$O"
KCL_GNU_TAR=/nowhere/tar call deleteJob t.tar A S "$L" "$O" W; is "no tar" "${R%%: *}" "1 no GNU tar"
zinit; ze a d=x; zend > z.zip; call list z.zip Q; N=(0); call deleteJob z.zip Q N "$L" "$TMP/out/z.zip" W
kt_test_start "a zip: not yet"; if [[ $R == "1 deleting from a zip is not there yet" || $R == "1 "*7-Zip* ]]; then kt_test_pass "$R"; else kt_test_fail "$R"; fi

kt_test_section "024: malformed"
no "no name for a file" "2 " '' A S "$L" "$O"
no "no such arrays" "2 " t.tar nope_ S "$L" "$O"
N=(99); no "an index that is none" "2 " t.tar A N "$L" "$O"
N=(x); no "a word for an index" "2 " t.tar A N "$L" "$O"
no "a relative LISTS" "2 " t.tar A S l "$O"
no "a relative OUT" "2 " t.tar A S "$L" x.tar
no "OUT with a / at its end" "2 " t.tar A S "$L" "$O/"
call deleteJob t.tar A S "$L" "$O"; is "five arguments" "$R" "2 "

kt_test_section "024: the words"
mkdir else; printf 'rest\n' > in
call deleteJob t.tar A S "$L" "$O" W; x=$(LC_ALL=C cksum < t.tar)
{ ( cd else && export TAR_OPTIONS='--exclude=* -h' LC_ALL=C.UTF-8 GZIP=-t; exec "${W[@]}" ) > told 2>&1; IFS= read -r y; } < in; whole "$O" A S '' ''
is "run elsewhere, with options in the environment; stdin is left alone" "$R $(<told) $(ls -A else) $y" "0 0 3   rest"
is "the archive is as it was" "$(LC_ALL=C cksum < t.tar)" "$x"
cut() { rm -f "$O"; goes deleteJob t.tar A S "$L" "$O"; R="$R $(head -c 602624 "$O" > got; cat p.d p.c | cmp - got 2>&1)"; }
eachAwk "deleting" cut "0 "
tjob.new && tjob.stage "$TMP/out" && tjob.folder; l=$RESULT s=${l%/*}
call deleteJob t.tar A S "$l" "$s/new.tar" W; r=$R
tjob.add -- "${W[@]}" && tjob.run; is "as a job" "$r $RESULT" "0 1 0"
tjob.end
fi
kt_test_log "024_DeleteWhole.sh completed"
