#!/usr/bin/env bash
# Doubt - changing a tar whose headers can be read in two ways: the cut is where GNU
# tar has it, or nothing is changed; the label of a pax archive; programs that
# end early, lie, or read nothing. (Plain archives: 023, 025.)
source "$(dirname "${BASH_SOURCE[0]}")/tar_testlib.sh"
t_init Doubt "$0" "$@"
source "$(dirname "${BASH_SOURCE[0]}")/../../ttreecmp/ttreecmp.sh"
# (all of the file, not indented)
if gnutar "changing a tar"; then
cd "$TMP" || exit 1
umask 022
added
LIMIT=$(type -P timeout) || LIMIT=$(type -P gtimeout) || LIMIT=''
# del: t.tar without the entry `a` (or NAME): R = the status, then what is said, or for 0 what testJob and verify say
del() {
    unset -v ${!A_*}; call list t.tar A; sel "${1:-a}"; rm -f "$O"
    call deleteJob t.tar A S "$L" "$O" W
    if [[ $R != '0 '* ]]; then return; fi
    if [[ -n $LIMIT ]]; then W=("$LIMIT" 60 "${W[@]}"); fi
    ST=0; "${W[@]}" > told 2> told.err < /dev/null || ST=$?
    if (( ST )); then R="$ST $(<told.err)"; return; fi
    whole "$O" A S '' ''; R="0 $R"
}
# cut WHAT [WORDS [NAME]]: p.go p.stay without `a`: without WORDS it is p.stay, byte for byte; else status 2 and these
cut() {
    local w=${2-}
    { cat p.go p.stay; tend; } > t.tar
    del "${3-}"
    if [[ -z $w ]]; then
        head -c "$(wc -c < p.stay | tr -d ' ')" "$O" | cmp - p.stay > told 2>&1 || R+=" other bytes"
        is "$1" "$R" "0 0 0 ${#B_name[@]}"
        return
    fi
    kt_test_start "$1"
    if [[ $R == "2 "*"tar: $w"* && ! -s $O ]]; then kt_test_pass "$R"; else kt_test_fail "$R want [$w]"; fi
}
# (a header of pax with nothing in it: one block, that the one takes for data and the other for a header)
hd PaxHeaders/x x 0 '' > p.nil
{ px uid=4242 comment=keep; hd b 0 3 ''; dat 3 b; f3 c; } > p.b
{ cat p.nil; f3 b; } > p.nb
OLD=(257 'ustar  ')
PART=(386 00000000000 398 00000001000 410 00000001000 422 00000001000 434 00000002000 446 00000001000 458 00000003000 470 00000001000)

kt_test_section "028: which size counts"
cp p.b p.stay
{ px size=1024; px comment=c; hd a 0 0 ''; } > p.go; cut "two headers of pax: the second one"
{ px size=0; px comment=c; hd a 0 1024 ''; px uid=777; } > p.go; cut "... size=0 in the first one"
{ px size=1024; px size=3; hd a 0 0 ''; dat 3; } > p.go; cut "... a size in both"
{ px GNU.sparse.realsize=9; px comment=c; hd a 0 3 ''; dat 3; } > p.go; cut "... a sparse one in the first one"
{ px size=1024; hd a 1 0 z; px uid=777; } > p.go; cut "a hard link with a size in pax" "a link or folder in it has data"
{ px size=1024; hd a 5 0 ''; } > p.go; cut "a folder with one" "a link or folder in it has data"
{ px size=0; hd a 1 1024 z; } > p.go; cut "a hard link with one in its header has no data"
{ px " size=1024"; hd a 0 0 ''; px uid=777; } > p.go; cut "a key behind two blanks" "a header of pax is not understood"
{ TYPE=g px size=512; hd a 0 512 ''; dat 512; } > p.go; cut "a size for all, in a global header" "a header of pax is not understood"
{ TYPE=g px GNU.sparse.realsize=512; hd a 0 0 ''; } > p.go; cp p.nb p.stay; cut "... of the data of sparse files" "a header of pax is not understood"
hd a 3 512 '' > p.go; cut "a device with data" "the size of an entry is not what tar takes it for"
{ hd PaxHeaders/x x $'\200' ''; f3 a; } > p.go; cut "a header of pax with a size in 256s" "a header in it is not understood"
hd a 3 $'\200' '' > p.go; cut "a device with one" "the size of an entry is not understood"
{ px comment=c; TYPE=g px comment=d; f3 a; } > p.go; cut "a global header between a header and its entry" "a header in it is not understood"
printf -v x '%*s' 1100000 ''; { px "comment=$x"; f3 a; } > p.go; cut "a header of pax of a megabyte" "a header in it is not understood"
{ px mtime=99999999999999999; f3 a; } > p.go; cut "a time that is no date"

kt_test_section "028: sparse files"
# (each has what looks like data to the one and like a header to the other)
{ px GNU.sparse.realsize=1024; hd a S 512 '' "${OLD[@]}" "${PART[@]:0:4}" 483 00000002000; dat 512; } > p.go; cut "the old kind behind a header of the new one" "the size of an entry is not what"
{ hd a S 512 '' "${OLD[@]}" "${PART[@]:0:4}" 482 $'\001' 483 00000001000; zeros 512; } > p.go; cut "more parts said than there are" "the size of an entry is not what"
{ hd a S 512 '' "${PART[@]}" 482 $'\001' 483 00000004000; zeros 512; } > p.go; cut "with the mark of another format" "the size of an entry is not what"
{ hd a S 2560 '' "${OLD[@]}" "${PART[@]}" 482 $'\001' 483 00000005000; printf '00000004000\0'; printf '00000001000\0'; zeros 480; printf '\001'; zeros 7; zeros 2560; } > p.go
cut "more parts said in the second block" "a sparse file in it is not understood"
hd a S $'\200' '' "${OLD[@]}" 483 00000001000 > p.go; cut "a size in 256s" "the size of an entry is not what"
{ px GNU.sparse.realsize=512; hd a 0 0 ''; } > p.go; cut "without a map of the parts" "the size of an entry is not what"
NEW=(GNU.sparse.major=1 GNU.sparse.minor=0 GNU.sparse.name=a GNU.sparse.realsize=512)
{ px "${NEW[@]}"; hd a 0 0 '' "${OLD[@]}"; } > p.go; cut "the new kind with the mark of the old one" "the size of an entry is not what"
{ px "${NEW[@]}"; hd a 0 0 '' 476 '00000000000 00000000000 '; } > p.go; cut "... with the times of star" "the size of an entry is not what"
{ px "${NEW[@]:0:3}" GNU.sparse.realsize=0; hd a 5 512 ''; hd $'0\n' x 0 ''; } > p.go; cut "a sparse folder" "the size of an entry is not what"
{ px GNU.sparse.size=512 GNU.sparse.numblocks=1 GNU.sparse.map=0,512; hd a 0 $'\200' ''; } > p.go; cut "the new kind with a size in 256s" "the size of an entry is not what"
{ px "${NEW[@]}"; hd a 0 1024 ''; txt $'1\n0\n512\n'; dat 512; } > p.go; cut "one as it must be"

kt_test_section "028: hard links by other names of the same"
for x in "/a a" "a /a" "../a a" "a ../q/../a" "/../a /a"; do
    # shellcheck disable=SC2086 # words
    set -- $x
    { f3 "$2"; hd h 1 0 "$1"; f3 z; tend; } > t.tar; del "$2"; is "h -> $1, its data in $2" "$R" "1 h is a hard link to $1, which has its data"
done
{ f3 a; f3 z; hd h 1 0 /b; hd k 1 0 b/a; f3 b; tend; } > t.tar; del; is "... to another one" "$R" "0 0 0 4"
f3 a > p.go; for x in ./a /a ../a; do { hd h 1 0 "$x"; f3 h; } > p.stay; cut "a link to $x that the listing does not show" "h is a hard link to ${x#./}, which has its data"; done

kt_test_section "028: the label of a pax archive"
TYPE=g px GNU.volume.label=lab > p.lab; { px atime=5; f3 a; } > p.pa; { px atime=5; f3 b; } > p.pb
{ cat p.lab p.pa p.pb; tend; } > t.tar; del; is "deleteJob" "$R" "0 0 0 1"
cat p.lab p.pb > want; head -c "$(wc -c < want | tr -d ' ')" "$O" | cmp - want; is "... keeps it" "$?" 0
ok "addJob" "lab pa pb" "lab pa pb" 1 '' f
ok "in the middle, the first entry without a header of pax" "z pa lab pb" "z pa lab pb" 1 '' f d
TYPE=g px comment=c GNU.volume.label=x > p.lab2; ok "with a comment in one" "z lab2 pb" "z lab2 pb" 1 '' f
for k in filename=x size=3 offset=3; do
    TYPE=g px "GNU.volume.$k" > p.gv; { cat p.gv p.z; tend; } > t.tar; call list t.tar A; add 1 '' f
    is "GNU.volume.${k%=*} is refused" "$R" "2 tar: a global header in it would hold for new entries too: GNU.volume.$k"
done
f3 a > p.go; { hd lab V 0 '' "${OLD[@]}"; f3 b; } > p.stay; cut "a label that is not the first thing in it"
{ hd lab V 512 '' "${OLD[@]}"; dat 512; f3 a; } > p.go; f3 b > p.stay; cut "a label with data" "the label of it is not understood"

kt_test_section "028: the list of the names that go"
# lost WHAT DO: what DO does to the list before the command runs
lost() {
    call list t.tar A
    for x in deleteJob addJob; do
        rm -f "${L:?}"/tarchive.* "$O"
        if [[ $x == addJob ]]; then N=(f); man M "$TMP/1/f"; call addJob t.tar A "$TMP/1" N '' M "$L" "$O" W; else sel f; call deleteJob t.tar A S "$L" "$O" W; fi
        "$2"; ST=0; "${W[@]}" > told 2> told.err < /dev/null || ST=$?
        kt_test_start "$1: $x"
        if [[ $ST == 2 && $(<told.err) == *"tar: the list of the names that go is not whole"* && ! -s $O ]]; then kt_test_pass "$ST"; else kt_test_fail "$ST $(<told.err)"; fi
    done
}
old f z
gone() { rm -f "${L:?}/tarchive.1"; }; lost "not there" gone
empty() { : > "$L/tarchive.1"; }; lost "empty" empty
more() { echo z >> "$L/tarchive.1"; }; lost "longer" more

kt_test_section "028: programs that end early, lie or read nothing"
mkdir fz
# fake NAME LINE...: a program NAME, the only one in fz; $REAL is the true one
fake() { rm -f fz/dd fz/awk; printf '%s\n' '#!/bin/sh' "REAL='$(type -P "$1")'" "${@:2}" > "fz/$1"; chmod +x "fz/$1"; }
Q=$PATH
fdel() { PATH=$TMP/fz:$PATH; hash -r; del; PATH=$Q; hash -r; }
# says WHAT WORDS: status 2 and these words
says() { kt_test_start "$1"; if [[ $R == "2 "*"tar: ${2-}"* ]]; then kt_test_pass "$R"; else kt_test_fail "$R want [${2-}]"; fi; }
{ f3 z; hd big 0 600000 ''; head -c 600000 /dev/zero | tr '\0' b; zeros 64; f3 a; f3 b; tend; } > t.tar
for x in "bs=512 skip=0 count=23" "bs=65536 count=9" "bs=512 skip=2 count=2" "bs=512 if=/dev/zero"; do
    # shellcheck disable=SC2016 # not here
    fake dd 'case " $* " in *" '"$x"'"*) for a; do shift; case $a in count=*) a=count=$((${a#*=} - 1)) ;; esac; set -- "$@" "$a"; done ;; esac' 'exec "$REAL" "$@"'
    # (in front of the last piece it is also seen where the end must be)
    fdel; says "dd copies one less and says 0: $x"
done
for x in bs=65536 if=/dev/zero; do
    # shellcheck disable=SC2016 # not here
    fake dd 'case " $* " in *" '"$x"' "*) "$REAL" "$@" 2>/dev/null; exit 0 ;; esac' 'exec "$REAL" "$@"'
    fdel; says "dd says nothing: $x" "dd did not copy all that it was to"
done
# (the end is where the entry was that goes)
{ f3 z; f3 a; tend; } > t.tar
# shellcheck disable=SC2016 # not here
fake awk 'case $* in *"GO["*) "$REAL" "$@" | sed "s/^[0-9]*:0:/0:0:/"; exit ;; esac' 'exec "$REAL" "$@"'
fdel; says "no zeros where the end must be" "the parts that stay cannot be copied"
# (a tar that says 0, whatever it finds)
printf '%s\n' '#!/bin/sh' "'$TAR' \"\$@\"; exit 0" > lax; chmod +x lax
for x in "size=x" "size=-1"; do { px "$x"; f3 a; f3 b; tend; } > t.tar; KCL_GNU_TAR=$TMP/lax del; says "tar has nothing against $x" "a header of pax is damaged"; done
for x in "0 a=1" "3 a=b" "x a=1" "99 a=1"; do
    { hd P x $(( ${#x} + 1 )) ''; txt "$x"$'\n'; f3 a; f3 b; tend; } > t.tar; KCL_GNU_TAR=$TMP/lax del; says "... against the record $x" "a header of pax is damaged"
done
if type -P gzip >/dev/null; then
    { f3 a; f3 b; tend; head -c 3000000 /dev/zero; } | gzip -c > z.tgz
    call list z.tgz A; sel a; rm -f out/z.tgz; goes deleteJob z.tgz A S "$L" "$TMP/out/z.tgz"; r=$R; whole "$TMP/out/z.tgz" A S '' ''; is "much behind the end of a gzip" "$r $R $(<told.err)" "0 0 0 1 "
fi

kt_test_section "028: the same with each awk"
mkdir e; f3 b > p.stay
{ px size=1024; px comment=c; hd a 0 0 ''; } > e/1
{ px " size=1024"; hd a 0 0 ''; px uid=777; } > e/2
{ hd a S 512 '' "${OLD[@]}" "${PART[@]:0:4}" 482 $'\001' 483 00000001000; zeros 512; cat p.nil; } > e/3
{ px "${NEW[@]}"; hd a 0 0 '' "${OLD[@]}"; cat p.nil; } > e/4
{ cat p.lab p.pa; } > e/5
{ sp a 30; px "${NEW[@]}"; hd a 0 1024 ''; txt $'1\n0\n512\n'; dat 512; } > e/6
{ hd a 3 512 ''; cat p.nil; } > e/7
each() {
    local r='' i
    for i in e/*; do { cat "$i" p.stay; tend; } > t.tar; del; if [[ $R == 0* ]]; then r+="${R%% SAID*}|"; else r+="${R%% *}|"; fi; done
    R=$r
}
eachAwk "yes and no" each "0 0 0 1|2|2|2|0 0 0 1|0 0 0 1|2|"

kt_test_section "028: an awk that reads nothing"
if [[ -z $LIMIT ]]; then skip "it ends" "no timeout here"
else
    { i=0; while (( i++ < 300 )); do cat p.z; done; hd big 0 600000 ''; head -c 600000 /dev/zero | tr '\0' b; zeros 64; f3 a; tend; } > t.tar
    zinit; for (( i = 0; i < 100; i++ )); do ze "$i"; done; zend > z.zip
    call list t.tar A; sel a; N=(f d); man M "$TMP/1/f" "$TMP/1/d"
    fake awk 'exit 3'
    # end WHAT MEMBER ARG...: the command of that ends, and not well
    end() {
        rm -f "$O"; call "${@:2}" W
        if [[ $R != '0 '* ]]; then is "$1" "$R" "rc 0"; return; fi
        ST=0; PATH=$TMP/fz:$PATH "$LIMIT" 30 "${W[@]}" > told 2> told.err < /dev/null || ST=$?
        kt_test_start "$1: it ends"
        if [[ $ST != 124 && ( $ST != 0 || $2 == listJob && ! -s told ) ]]; then kt_test_pass "$ST"; else kt_test_fail "$ST $(<told.err)"; fi
    }
    end "listing" listJob t.tar
    end "testing" testJob t.tar
    end "packing" createJob tar "$TMP/1" N "$L" "$O"
    end "deleting" deleteJob t.tar A S "$L" "$O"
    end "adding" addJob t.tar A "$TMP/1" N '' M "$L" "$O"
    if tool unzip "the directory of a zip"; then end "the directory of a zip" listJob z.zip; call list z.zip Q; mkdir u; N=(0); call pick Q zip N P; end "unzip" extractJob z.zip Q P "$TMP/u" "$L"; fi
    if tool 7z "7-Zip"; then end "7-Zip" testJob z.zip; fi
fi
fi
kt_test_log "028_Doubt.sh completed"
