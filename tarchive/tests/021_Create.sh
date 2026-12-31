#!/usr/bin/env bash
# Create - a tree of odd names packed by the command of createJob, tested, listed,
# verified and unpacked again, in each compression; links, modes, what cannot be
# read; the statuses, by false programs; the refusals and the words.
source "$(dirname "${BASH_SOURCE[0]}")/tar_testlib.sh"
t_init Create "$0" "$@"
source "$(dirname "${BASH_SOURCE[0]}")/../../ttreecmp/ttreecmp.sh"
# (all of the file, not indented)
if gnutar "making a tar"; then
cd "$TMP" || exit 1
umask 022
C=$'\r'
N=(' lead' 'trail ' -dash --help @at -C.. 'a[1].txt' $'\320\237\321\200.txt' $'t\tb' $'l\nf' "c${C}r" 'a -> b' 'x link to y' 'q"q' '*?' '%s' '$(id)' '`' '#' '~' $'e\033' 'two  blanks')
if (( ! WIN )); then N+=(c:x 'b\s' '\t' '\\'); fi
if (( ! WIN )) && [[ $OSTYPE != darwin* ]]; then N+=($'bad\377'); fi
LONG=$(printf '%0120d' 0)
mkdir -p src/D/empty "src/$LONG/$LONG" l out
for n in "${N[@]}"; do printf '<%s>' "$n" > "src/$n"; mkdir "src/D/$n"; printf '<<%s>>' "$n" > "src/D/$n/x"; done
: > src/none; printf '%070000d' 7 > src/big; echo long > "src/$LONG/$LONG/f"
printf x > src/D/m640; chmod 640 src/D/m640; printf x > src/D/m755; chmod 755 src/D/m755
printf hard > src/D/h1; ln src/D/h1 src/D/h2 2>/dev/null
NAMES=("${N[@]}" D none big "$LONG")
paths() { P=(); local n; for n in "${NAMES[@]}"; do P+=("$TMP/src/$n"); done; }

kt_test_section "021: the round trip"
paths; man M "${P[@]}"
x="${M_x[*]}"; is "the manifest of the tree" "${x// }" ''
for k in "tar" "tar.gz gzip" "tar.bz2 bzip2" "tar.xz xz" "tar.zst zstd"; do
    p=${k#* } k=${k% *} f=$TMP/out/t.$k
    if [[ $p != tar ]] && ! type -P "$p" >/dev/null; then skip "$k" "no $p here"; continue; fi
    goes createJob "$k" "$TMP/src" NAMES "$TMP/l" "$f"
    is "$k: the command; how many names it asks for" "$R $ASKED $(<told.err)" "0 ${#NAMES[@]} "
    whole "$f" '' '' M ''
    is "... whole, and by verify all of it is there and nothing else" "$R" "0 0 ${#M_p[@]}"
    i=0; while IFS= read -r x; do i=$(( i + 1 )); done < told
    is "... a line per entry on stdout" "$i" "${#B_name[@]}"
    if [[ $p == tar ]]; then cp "$f" one.tar; else "$p" -dc < "$f" | cmp -s - one.tar; is "... the same tar in it" "$?" 0; fi
done
room; unpack out/t.tar "${NAMES[@]}"
w=("${NAMES[@]/*/whole}"); is "unpacked again: all is there" "$R" "0 ${w[*]}"
bad=''
for i in "${!B_name[@]}"; do if [[ ${B_kind[i]} == f ]]; then cmp -s "src/${B_name[i]}" "$IN/${B_name[i]}" || bad+=" ${B_name[i]}"; fi; done
is "... with what was in the files" "$bad" ''
x=''; for i in "${!B_name[@]}"; do case ${B_name[i]} in D/m640|D/m755) x+="${B_mode[i]} " ;; D/h[12]) x+="${B_flag[i]}${B_link[i]}" ;; esac; done
m=$(ls -l src/D/m640)
if [[ $m != -rw-r-----* ]]; then skip "the modes" "this file system keeps none"; else is "the modes; a hard link" "${x//D\/h?/D}" "hD640 755 "; fi

kt_test_section "021: links"
if links "links"; then
    # (for the ln of Windows, as in links; it may want a target that is there)
    export MSYS=winsymlinks:nativestrict CYGWIN=winsymlinks:native
    mkdir -p lk/d; echo in > lk/d/f; ln -s d lk/ld; ln -s ../out lk/out; ln -s f lk/d/lf
    if (( GONE )); then ln -s nothing lk/gone; fi
    n=(ld out d); if (( GONE )); then n+=(gone); fi
    w=''; for i in "${n[@]}"; do w+=" $TMP/lk/$i"; done
    # shellcheck disable=SC2086 # words
    man M $w
    goes createJob tar "$TMP/lk" n "$TMP/l" "$TMP/out/lk.tar"; whole out/lk.tar '' '' M ''
    is "a link is packed as a link" "$R $(rows B name kind link; grep -c . <<< "$R")" "0 0 ${#M_p[@]} ${#M_p[@]}"
    listing "... wherever it leads" out/lk.tar "$(if (( GONE )); then echo 'd|d|'; echo 'gone|l|nothing'; else echo 'd|d|'; fi; printf '%s\n' 'ld|l|d' 'out|l|../out' 'd/f|f|' 'd/lf|l|f')" kind link
    mkdir -p lk/d/sub; ln -s lk/d/sub to; n=(d)
    call createJob tar "$TMP/lk" n "$TMP/l" "$TMP/to/x.tar" W; is "OUT over a link into what is packed" "$R" "1 the new archive would lie in what is packed"
    ln -s "$TMP/out" lk/lo; n=(lo)
    call createJob tar "$TMP/lk" n "$TMP/l" "$TMP/out/x.tar" W; is "... not when only a link to its folder is packed" "$R" "0 1"
    n=(ld); call createJob tar "$TMP/lk" n "$TMP/l" "$TMP/lk/d/x.tar" W; is "... nor when that folder stands beside the link" "$R" "0 1"
fi

kt_test_section "021: what cannot be packed whole"
mkdir -p s/d; echo 1 > s/a; echo 2 > s/d/b; n=(a gone d)
goes createJob tar "$TMP/s" n "$TMP/l" "$TMP/out/g.tar"; kt_test_start "a source that is gone"
if [[ $R == [12] && $(<told.err) == *gone* ]]; then kt_test_pass "$R"; else kt_test_fail "$R [$(<told.err)]"; fi
n=(a d); man M "$TMP/s/a" "$TMP/s/d"; echo more >> s/d/b
goes createJob tar "$TMP/s" n "$TMP/l" "$TMP/out/c.tar"; whole out/c.tar '' '' M ''
is "another size than it had: verify says so" "$R" "0 1 d/b: another size"
chmod 000 s/d/b
if [[ -r s/d/b ]]; then skip "a file that cannot be read" "this user may"
else goes createJob tar.gz "$TMP/s" n "$TMP/l" "$TMP/out/r.tgz"; is "a file that cannot be read" "$R" 2; fi
chmod 644 s/d/b
printf '%s\n' 'use IO::Socket::UNIX; chdir $ARGV[0] or exit 1; IO::Socket::UNIX->new(Local => "sock", Listen => 1) or exit 1;' > sock.pl
if type -P perl >/dev/null && perl sock.pl "$TMP/s/d" 2>/dev/null && [[ -S s/d/sock ]]; then
    man M "$TMP/s/a" "$TMP/s/d"; goes createJob tar "$TMP/s" n "$TMP/l" "$TMP/out/s.tar"; r=$R; whole out/s.tar '' '' M ''
    is "a socket is left out with status 0, and verify says so" "$r $R" "0 0 1 d/sock: it is missing, 1 in all"
    rm -f s/d/sock
else skip "a socket" "none can be made here"; fi
if mkfifo s/d/p 2>/dev/null && [[ -p s/d/p ]]; then
    man M "$TMP/s/a" "$TMP/s/d"; goes createJob tar "$TMP/s" n "$TMP/l" "$TMP/out/p.tar"; r=$R; whole out/p.tar '' '' M ''
    is "a pipe is packed as one, and not read" "$r $R" "0 0 0 4"
fi

kt_test_section "021: the statuses"
mkdir -p f fz; n=(a)
printf '#!/bin/sh\ncase $1 in --version) echo "tar (GNU tar) 9.9"; exit ;; esac\necho "one name" >&2; echo "$0: a word" >&2; cat "%s/s/a"; exit "$(cat "%s/end")"\n' "$TMP" "$TMP" > f/tar
printf '#!/bin/sh\nif [ "$1" = -dc ]; then cat; exit; fi\ncat; echo "gzip: a word" >&2; exit "$(cat "%s/endz")"\n' "$TMP" > fz/gzip
chmod +x f/tar fz/gzip
# st WHAT TAR GZIP WANT KIND: with these statuses of the two
st() {
    echo "$2" > end; echo "$3" > endz; rm -f out/f
    KCL_GNU_TAR=$TMP/f/tar PATH=$TMP/fz:$PATH goes createJob "$5" "$TMP/s" n "$TMP/l" "$TMP/out/f"
    is "$1" "$R" "$4"
}
st "both whole" 0 0 0 tar.gz
is "... names on stdout, words on stderr" "$(<told)|$(LC_ALL=C sort told.err)" "one name|$TMP/f/tar: a word"$'\n'"gzip: a word"
st "tar fails" 1 0 1 tar.gz; st "gzip fails" 0 1 2 tar.gz; st "both fail" 2 1 2 tar.gz
st "tar is killed" 137 0 137 tar.gz; st "tar fails, no gzip" 2 0 2 tar
echo 0 > end; echo 0 > endz
halves
KCL_GNU_TAR=$TMP/fh/tar PATH=$TMP/fh:$PATH goes createJob tar.gz "$TMP/s" n "$TMP/l" "$TMP/out/h.tar.gz"
is "gzip speaks in the middle of a name: the one is a name, the other a word" "$R $(<told)|$(LC_ALL=C sort told.err)" "0 half a|$TMP/fh/tar: a word"$'\n'"gzip: a word"
printf '#!/bin/sh\ncat >/dev/null; echo "gzip: stdout: No space left on device" >&2; exit 1\n' > fz/gzip
st "a full disk, as gzip says it" 0 0 2 tar.gz; is "... with its words" "$(grep '^gzip: ' told.err)" "gzip: stdout: No space left on device"
if ( ulimit -f 16 2>/dev/null && trap '' XFSZ && ! head -c 100000 /dev/zero > lim ) 2>/dev/null; then
    n=(big)
    for k in tar tar.gz; do
        # (what does not pack well: gzip has to write)
        head -c 300000 /dev/urandom > s/big; call createJob $k "$TMP/s" n "$TMP/l" "$TMP/out/lim.$k" W
        r=0; ( trap '' XFSZ; ulimit -f 16; exec "${W[@]}" ) > told 2> told.err || r=$?
        kt_test_start "$k: no room for it"
        if (( r )); then kt_test_pass "$r $(tail -n 1 told.err)"; else kt_test_fail "status 0"; fi
    done
else skip "no room for it" "no limit for the size of a file here"; fi

kt_test_section "021: nothing is written over"
n=(a); for k in tar tar.gz; do
    call createJob $k "$TMP/s" n "$TMP/l" "$TMP/out/late.$k" W; echo mine > "out/late.$k"
    r=0; "${W[@]}" > told 2> told.err || r=$?
    kt_test_start "$k: what came there before the command ran"
    if (( r )) && [[ $(<"out/late.$k") == mine && -s told.err ]]; then kt_test_pass "$r $(<told.err)"; else kt_test_fail "$r [$(<told.err)] stdout [$(<told)] OUT [$(head -c 99 "out/late.$k" | cat -v)]"; fi
done
W=(old)
# no WHAT WANT ARG...
no() { local w=$1 want=$2; shift 2; call createJob "$@" W; is "$w" "$R ${W[*]}" "$want old"; }
S=$TMP/s L=$TMP/l O=$TMP/out/new.tar
no "OUT is there" "1 something is there already under the name of the new archive" tar "$S" n "$L" "$TMP/out/late.tar"
no "its folder is not" "1 the folder for the new archive is not there" tar "$S" n "$L" "$TMP/nope/x.tar"
no "no folder for the list" "1 no folder of its own for the list of names" tar "$S" n "$TMP/nope" "$O"
no "no folder to pack from" "1 the folder to pack from is not there" tar "$TMP/nope" n "$L" "$O"
E="1 the new archive would lie in what is packed"
n=(d); no "OUT in one of the names" "$E" tar "$S" n "$L" "$S/d/x.tar"
mkdir -p s/d/e; no "... or below one" "$E" tar "$S" n "$L" "$S/d/e/x.tar"
no "... whatever its folder is called" "$E" tar "$S" n "$L" "$S/d/../d/x.tar"
n=(a new.tar); no "... or is one of them" "$E" tar "$S" n "$L" "$S/new.tar"
if (( WIN )); then n=(a NEW.tar); no "... in other letters" "$E" tar "$S" n "$L" "$S/new.tar"; fi
n=(d); no "the list in one of them" "1 the list of names would lie in what is packed" tar "$S" n "$S/d/e" "$O"
n=(a); call createJob tar "$S" n "$L" "$S/beside.tar" W; is "OUT beside them" "$R" "0 1"; W=(old)
KCL_GNU_TAR=/nowhere/tar call createJob tar "$S" n "$L" "$O" W; is "no tar" "${R%%: *}" "1 no GNU tar"

kt_test_section "021: malformed"
no "no such KIND" "2 " nope "$S" n "$L" "$O"
no "a relative DIR" "2 " tar s n "$L" "$O"
no "a relative LISTS" "2 " tar "$S" n l "$O"
no "a relative OUT" "2 " tar "$S" n "$L" x.tar
no "OUT with a / at its end" "2 " tar "$S" n "$L" "$O/"
for x in '' . .. a/b d/ /a; do n=(a "$x"); no "a name [$x]" "2 " tar "$S" n "$L" "$O"; done
if (( WIN )); then n=('a\b'); no 'Windows: a name [a\b]' "2 " tar "$S" n "$L" "$O"; fi
n=(a d a); no "a name twice" "2 " tar "$S" n "$L" "$O"
n=(); no "no names" "2 " tar "$S" n "$L" "$O"
no "no such array" "2 " tar "$S" nope_ "$L" "$O"
n=(a); no "a name of the unit's" "2 " tar "$S" __tar_x "$L" "$O"
call createJob tar "$S" n "$L" "$O"; is "five arguments" "$R" "2 "
is "nothing was made" "$(ls "$O" 2>/dev/null)" ''

kt_test_section "021: the words"
mkdir -p else; printf 'rest\n' > in; n=(a d)
call createJob tar.gz "$S" n "$L" "$O" W
{ ( cd else && export TAR_OPTIONS='--exclude=* -h' LC_ALL=C.UTF-8 GZIP=-t; exec "${W[@]}" ) > told 2>&1; IFS= read -r x; } < in
is "run elsewhere, with options in the environment; stdin is left alone" "$(head -n 1 told) $(ls -A else) $x" "a  rest"
call list "$O" B; is "... all is in it" "${B_name[*]}" "a d d/b d/e$(if [[ -p s/d/p ]]; then echo ' d/p'; fi)"
call createJob zip "$S" n "$L" "$TMP/out/x.zip" W
kt_test_start "a zip: not yet"; if [[ $R == "1 making a zip is not there yet" || $R == "1 "*7-Zip* ]]; then kt_test_pass "$R"; else kt_test_fail "$R"; fi
rm -f "$O"; packed() { rm -f "$O"; goes createJob tar "$S" n "$L" "$O"; R="$R $(head -n 1 told)"; }
eachAwk "packing" packed "0 a"
tjob.new && tjob.stage "$TMP/out" && tjob.folder; l=$RESULT s=${l%/*}
call createJob tar.gz "$S" n "$l" "$s/new" W; r=$R
tjob.add -- "${W[@]}" && tjob.run; is "as a job" "$r $RESULT ${TJOB_LINES[0]}" "0 2 0 a"
tjob.end
fi
kt_test_log "021_Create.sh completed"
