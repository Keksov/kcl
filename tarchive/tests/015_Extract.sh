#!/usr/bin/env bash
# Extract - a tar listed, a part of it picked, unpacked by the command of
# extractJob, compared by ttreecmp: each compression, names of all sorts, links,
# modes; the words, and the refusals.
source "$(dirname "${BASH_SOURCE[0]}")/tar_testlib.sh"
t_init Extract "$0" "$@"
source "$(dirname "${BASH_SOURCE[0]}")/../../ttreecmp/ttreecmp.sh"
# (all of the file, not indented)
if gnutar "unpacking a tar"; then
cd "$TMP" || exit 1
umask 022
C=$'\r'
N=(' lead' 'trail ' -dash --help @at -C.. 'a[1].txt' a1.txt $'\320\237\321\200.txt' $'t\tb' $'l\nf' "c${C}r" "cr$C" 'a -> b' 'x link to y' 'q"q' '*?' '%s' '$(id)' '`' '#' '~' $'e\033' $'\001\177'
    aux.txt e. 'two  blanks' $'\b\a1')
if (( ! WIN )); then N+=(c:x 'b\s' 'b\' '\t' '\101' '\\'); fi
# (Windows and macOS have no such names: the runtimes write `bad\377` as `bad` and a letter)
if (( ! WIN )) && [[ $OSTYPE != darwin* ]]; then N+=($'bad\377' $'\303'); fi

kt_test_section "015: the round trip"
{ for n in "${N[@]}"; do th "$n" 0 '' "<$n>"; th "./D/$n/" 5 '' '' 755; th "./D/$n/x" 0 '' "<<$n>>"; done; th big 0 '' "$(printf '%05000d' 7)"; tend; } > t.tar
# trip FILE: half of the files at the top, and half of the folders with what is in them
trip() {
    local n i=0 x bad='' f
    local -a w=()
    for n in "${N[@]}"; do i=$(( i + 1 )); if (( i % 2 )); then w+=("$n"); else w+=("D/$n"); fi; done
    room; unpack "$1" "${w[@]}"
    w=("${w[@]/*/whole}")
    is "$1: all of what was asked for, and nothing else" "$R" "0 ${w[*]}"
    i=0
    for n in "${N[@]}"; do
        i=$(( i + 1 ))
        if (( i % 2 )); then f=$IN/$n x="<$n>"; else f=$IN/D/$n/x x="<<$n>>"; fi
        printf '%s' "$x" | cmp -s - "$f" || bad+=" [$n]"
    done
    is "... what is in the files" "$bad" ''
    i=0; while IFS= read -r x; do i=$(( i + 1 )); done < told
    is "... a line per name on stdout, nothing on stderr" "$i $(<told.err)" "$ASKED "
}
trip t.tar
for k in "tgz gzip" "tbz2 bzip2" "txz xz" "tzst zstd"; do
    p=${k#* } f=t.${k% *}
    if ! type -P "$p" >/dev/null; then skip "$f" "no $p here"; continue; fi
    "$p" -c < t.tar > "$f"
    trip "$f"
done
if (( ! WIN )); then
    for n in '\t' '\\' '\101'; do room; unpack t.tar "$n"; is "[$n] is a name, and nothing for tar to read as a sign" "$R" "0 whole"; done
fi
room; unpack t.tar 'a[1].txt' '*?'; is "[a[1].txt], [*?] are names, no patterns" "$R" "0 whole whole"
{ th a//b/./c 0 '' 1; th ././e/. 5 '' '' 755; th ./f 0 '' 1; th d 5 '' '' 755; th ./g/ 5 '' '' 755; th v/w/x 0; th v/w/y 0; tend; } > r.tar
room; unpack r.tar; is "names with ./ and //, folders with a / and without, with no entry (not asked for)" "$R $ASKED" "0 whole whole whole whole whole whole 7"
{ th ././@LongLink L '' "long/$(printf '%0200d/%0200d' 0 0)"; th long 0 '' 1; tend; } > r.tar
room; unpack r.tar; is "a long name" "$R" "0 whole"

kt_test_section "015: never more than asked for"
{ th d/ 5 '' '' 755; th d/a 0; th d/p 6; th d/s/ 5 '' '' 755; th d/s/b 0; th o/ 5 '' '' 755; th o/p 6; th i/p 6; tend; } > r.tar
room; unpack r.tar d o; is "folders with a pipe in it" "$R ${#P_skip[@]} ${P_why[*]}" "0 whole whole 2 o o"
room; unpack r.tar d/s; is "a folder in a folder" "$R" "0 whole"
room; unpack r.tar i; is "nothing is left" "$R" "extractJob: 1 nothing to unpack"
room; unpack r.tar o d/a; sel o; P_take=("${S[@]}"); rm -rf "$IN"; mkdir "$IN"
call extractJob r.tar A P "$IN" "$TMP/u/w/l" W; "${W[@]}" > out 2>&1; is "a folder alone" "$(<out)$(ls -A "$IN/o")" "o/"

kt_test_section "015: hard links and links"
{ th a 0 '' 12345; th d/ 5 '' '' 755; th d/h 1 a; th c 1 d/h; tend; } > r.tar
room; unpack r.tar d; is "a hard link brings its first name" "$R $(ls -A "$IN") $(<"$IN/d/h")" $'0 whole a\nd 12345'
room; unpack r.tar c; is "... and those between" "$R $(<"$IN/c")" "0 whole 12345"
{ th file 2 ../kept; th folder 2 ../l; tend; } > r.tar
room; echo kept > "$TMP/u/w/kept"; unpack r.tar; w=''
for f in file folder; do if [[ -e $IN/$f && ! -L $IN/$f ]]; then w+=" $f"; fi; done
is "where no link can be made there is no copy of what it leads to" "$w" ''
if links "links"; then
    { th d/ 5 '' '' 755; th d/f 0 '' data; th d/up 2 ..; th good 2 d; th gone 2 nothing; th out 2 ../../x; th abs 2 /nowhere/x; th hl 1 good; tend; } > r.tar
    room; echo old > "$TMP/u/x"
    unpack r.tar good gone out d
    if (( GONE )); then w="0 whole whole whole whole" n=nothing; else w="2 whole missing=1 whole whole" n=''; fi
    is "a link is a link, wherever it leads" "$R" "$w"
    is "... as it was" "$(readlink "$IN/out") $(readlink "$IN/gone") $(cat "$IN/good/f") $(<"$TMP/u/x")" "../../x $n data old"
    # (ttreecmp takes two links to nothing in one folder for one: not both at once)
    if (( GONE )); then w="0 whole /nowhere/x"; else w="2 missing=1 "; fi
    room; unpack r.tar abs; is "... to an absolute name" "$R $(readlink "$IN/abs")" "$w"
fi

kt_test_section "015: modes, times"
{ th d5/ 5 '' '' 555; th d5/f 0 '' x 444; th s 0 '' x 4755; th g 0 '' x 2755; th t/ 5 '' '' 1777; th d0/ 5 '' '' 0; th d0/f 0 '' x; tend; } > r.tar
room; unpack r.tar d5 s g t
is "what is in a folder that nobody may write to" "$R" "0 whole whole whole whole"
{ th d5/ 5 '' '' 555; th d5/a 0 '' x; th e/ 5 '' '' 755; th e/a 0 '' x; th d5/b 0 '' x; tend; } > x.tar
room; unpack x.tar; is "... also when more for it comes later" "$R" "0 whole whole"
room; unpack r.tar d5 s g t
mkdir m; chmod 4555 m 2>/dev/null
m=$(ls -ld m); rmdir m
if [[ $m != dr-?r-xr-x* ]]; then skip "the modes" "this file system keeps none"
else
    m=''; for f in d5 d5/f s g t; do x=$(ls -ld "$IN/$f"); m+="${x:0:10} "; done
    # (on Cygwin the rights of the others come from the folder above)
    w="dr-xr-xr-x -r--r--r-- -rwxr-xr-x -rwxr-xr-x drwxr-xr-x "
    if (( WIN )); then [[ $m != *[sStT]* && $m == dr-x*' -r--'*' -rwx'*' -rwx'*' drwx'* ]] && m=$w; fi
    is "no set-uid, set-gid, sticky bit; the umask counts" "$m" "$w"
    room; unpack r.tar d0; x=$(ls -ld "$IN/d0")
    if [[ -r $IN/d0 ]]; then skip "a folder that nobody may read" "this user may"
    else
        # (that of macOS and FreeBSD: find does not list it)
        if [[ $R == "0 copy-error missing=2" ]]; then w=$R; else w="0 copy-unreadable missing=1"; fi
        is "a folder that nobody may read: it cannot be compared" "${x:0:10} $R" "d--------- $w"
    fi
fi
{ th zero 0 '' '' 644 0; th . x '' $'32 LIBARCHIVE.xattr.x.y=AAAAAA=\n'; th then 0 '' '' 644 1000000000; th late 0 '' '' 644 4000000000; tend; } > r.tar
room; unpack r.tar; is "no remark on a time to come and a header of another system" "$R $(<told.err)" "0 whole whole whole "
is "the time of a file" "$(find "$IN/then" -newer "$IN/zero" | wc -l | tr -d ' ')$(find "$IN/then" -newer r.tar)" 1

# (tells something when it is root who unpacks)
TH_UID=0001750 th a 0 '' x > x.tar; tend >> x.tar
room; unpack x.tar; if [[ -O $IN/a ]]; then w=mine; else w=$(ls -ln "$IN/a"); fi
is "the owner is not taken over" "$R $w" "0 whole mine"

kt_test_section "015: the words"
{ th a 0 '' a; th b 0 '' b; tend; } > r.tar
room; mkdir -p "$TMP/u/w/in/o [1]*?'q" "$TMP/u/w/l/-l [*]"; dir="$IN/o [1]*?'q"
if (( ! WIN )); then mkdir "$dir/\\t"; dir=$dir/'\t'; fi
call list r.tar A; sel b; call pick A tar S P
call extractJob r.tar A P "$dir" "$TMP/u/w/l/-l [*]" W; is "a folder of an odd name; RESULT: how many names" "$R" "0 1"
bad=''; for n in "${W[@]}"; do case $n in r.tar|.*|*"$PWD"/../*) bad+=" $n" ;; esac; done
is "no word of them is relative" "$bad" ''
mkdir -p else; printf 'rest\n' > in
{ ( cd else && export TAR_OPTIONS='--exclude=* --strip-components=1' LC_ALL=C.UTF-8 GZIP=-9; exec "${W[@]}" ) > out 2>&1; IFS= read -r x; } < in
is "run elsewhere, with options in the environment; stdin is left alone" "$(<out) $(ls -A "$dir") $x" "b b rest"
if type -P xz >/dev/null; then
    xz -c < r.tar > r.txz; room
    call list r.txz A; S=(0 1); call pick A tar.xz S P; call extractJob r.txz A P "$IN" "$TMP/u/w/l" W
    XZ_DEFAULTS=--memlimit=1 "${W[@]}" > out 2>&1; is "options for xz in the environment" "$? $(<out)" $'0 a\nb'
fi
room
call extractJob r.tar A P "$IN" "$TMP/u/w/l" W; call extractJob r.tar A P "$IN/" "$TMP/u/w/l/" W2
n=("$TMP"/u/w/l/*); is "a list per call, none is written over" "${#n[@]}" 2
KCL_GNU_TAR=/nowhere/tar call extractJob r.tar A P "$IN" "$TMP/u/w/l" W; is "no tar" "${R%%: *}" "1 no GNU tar"
f=a:b.tar; if (( WIN )); then f=$(cygpath -m "$TMP")/r.tar; else cp r.tar "$f"; fi
room; unpack "$f"; is "a colon in the archive's name is no other host" "$R" "0 whole whole"
room
W=(old)
# no WHAT WANT ARG...
no() { local w=$1 want=$2; shift 2; call extractJob "$@"; is "$w" "$R ${W[*]}" "$want old"; }
E="1 the folder to unpack into is not there or not empty"
no "no such archive" "1 no regular file" nope A P "$IN" "$TMP/u/w/l" W
no "no folder" "$E" r.tar A P "$IN/nope" "$TMP/u/w/l" W
no "the list in the folder itself" "1 no folder of its own for the list of names" r.tar A P "$IN" "$IN/" W
no "no folder for the list" "1 no folder of its own for the list of names" r.tar A P "$IN" "$IN/l" W
: > "$IN/.hidden"
no "a folder with a hidden file" "$E" r.tar A P "$IN" "$TMP/u/w/l" W
GLOBIGNORE='*'; shopt -s failglob
no "... whatever the caller's GLOBIGNORE" "$E" r.tar A P "$IN" "$TMP/u/w/l" W
unset -v GLOBIGNORE; shopt -u failglob
rm "$IN/.hidden"
no "malformed: a relative folder" "2 " r.tar A P in "$TMP/u/w/l" W
no "malformed: a relative folder for the list" "2 " r.tar A P "$IN" l W
no "malformed: no such P" "2 " r.tar A nope "$IN" "$TMP/u/w/l" W
no "malformed: no such PREFIX" "2 " r.tar nope P "$IN" "$TMP/u/w/l" W
no "malformed: a name of the unit's" "2 " r.tar A P "$IN" "$TMP/u/w/l" __tar_w
no "malformed: five arguments" "2 " r.tar A P "$IN" W
A_flag[1]=u; no "malformed: an unsafe name in P" "2 " r.tar A P "$IN" "$TMP/u/w/l" W

kt_test_section "015: as a job"
unset -v ${!A_*} ${!P_*}; call list r.tar A; S=(0 1); call pick A tar S P; room; W=()
r=0; { tjob.new && tjob.stage "$TMP/u/w/in" && tjob.folder; } || r=$?
l=$RESULT s=${l%/*}/new; mkdir "$s"
call extractJob r.tar A P "$s" "$l" W
is "its folder and its own folder for the lists" "$r $R" "0 0 2"
tjob.add -- "${W[@]}" && tjob.run || r=$?
is "tjob runs it" "$r $RESULT ${TJOB_LINES[*]}" "0 0 a b"
call manifest A P S r.tar M; c=("$s/a" "$s/b")
ttreecmp.read c C && ttreecmp.compare M C -; is "... and compares" "$RESULT" 2
tjob.end; is "... and nothing is left" "$(ls -A "$IN")" ''
fi
kt_test_log "015_Extract.sh completed"
