#!/usr/bin/env bash
# Replace - tlinefile.replace and _replace: a new file, an old one, the folder,
# links, what is no regular file, readonly and root, FUNC, the hooks, a taken
# temporary name, texts. After every failure: the old content byte for byte and
# nothing left beside the file.

KTESTS_LIB_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../../../ktests" && pwd)"
source "$KTESTS_LIB_DIR/ktest.sh"

kt_test_init "Replace" "$(dirname "$0")" "$@"

UNIT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)/tlinefile.sh"
source "$UNIT"
TMP="$(cd "$(kt_fixture_tmpdir)" && pwd)"
D=$TMP/d F=$TMP/d/f WAS=$TMP/was WANT=$TMP/want
mkdir -p -- "$D" "$TMP/bin"

is() {   # WHAT WANT: REPLY is WANT
    local got=$REPLY
    kt_test_start "$1"
    if [ "$got" = "$2" ]; then kt_test_pass ok; else kt_test_fail "[$got] want [$2]"; fi
}
same() {   # WHAT FILE FILE: the same bytes
    kt_test_start "$1"
    if cmp -- "$2" "$3" >/dev/null 2>&1; then kt_test_pass ok; else kt_test_fail "$(od -c "$2" 2>&1 | head -20) want $(od -c "$3" 2>&1 | head -20)"; fi
}
skip() { kt_test_start "SKIP: ENV ($1): $2"; kt_test_pass skip; }
left() {   # DIR: REPLY = the names in it, dot names too
    local f
    REPLY=''
    while IFS= read -r f; do REPLY+="${REPLY:+ }$f"; done < <(ls -A -- "$1")
}
# rep FILE TEXT [FUNC]: REPLY = "rc reason" (and RESULT, when it is not empty)
rep() {
    local __rc
    RESULT=old REPLY=old
    tlinefile.replace "$@"; __rc=$?
    REPLY="$__rc ${REPLY:-none}$RESULT"
}
# start: F holds two lines; WAS is a copy
start() {
    chmod -R u+w "$D" 2>/dev/null
    rm -rf -- "$D"; mkdir -- "$D"
    printf 'old\nlines\n' > "$F"
    cp -- "$F" "$WAS"
}
mode() { REPLY=$(ls -ld -- "$1"); REPLY=${REPLY:0:10}; }
link() {
    if [[ $OSTYPE == msys* || ( $OSTYPE == cygwin* && -d /mingw64 ) ]]; then MSYS=winsymlinks:nativestrict ln -s -- "$1" "$2" 2>/dev/null
    else ln -s -- "$1" "$2" 2>/dev/null; fi
    [[ -L $2 ]]
}
# shim NAME CODE: CODE runs in place of the command NAME, by a file in $TMP/bin
# (`real "$@"` runs the command itself; F is set)
shim() {
    printf '#!%s\nF=%q D=%q TMP=%q\nreal() { %q "$@"; }\n%s\n' "$BASH" "$F" "$D" "$TMP" "$(PATH=$SAVED type -P "$1")" "$2" > "$TMP/bin/$1"
    chmod +x "$TMP/bin/$1"
}
SAVED=$PATH
shims() { PATH=$TMP/bin:$SAVED; hash -r; }
noshims() { PATH=$SAVED; hash -r; rm -f -- "$TMP"/bin/*; }

kt_test_section "003: a new file, an old one, the folder"
( umask 077; mkdir -- "$TMP/ref"; : > "$TMP/ref/f" )
# (Windows' own rights show through: there as a file made under umask 077)
mode "$TMP/ref"; dm=$REPLY; mode "$TMP/ref/f"; fm=$REPLY
if [[ $OSTYPE != cygwin* && $OSTYPE != msys* ]]; then dm=drwx------ fm=-rw-------; fi
rep "$D/new" $'one\ntwo\n'; is "a new file" '0 none'
printf 'one\ntwo\n' > "$WANT"; same "... the text" "$D/new" "$WANT"
mode "$D/new"; is "... for the user only" "$fm"
left "$D"; is "... nothing beside it" new
(
    umask 000
    rep "$D/new2" x; a=$REPLY; mode "$D/new2"; b=$REPLY; printf '%s %s %s' "$a" "$b" "$(umask)" > "$TMP/u"
)
REPLY=$(<"$TMP/u"); is "... also under umask 000, which stays" "0 none $fm 0000"
start
rep "$F" $'new\n'; is "an old file" '0 none'
printf 'new\n' > "$WANT"; same "... the text" "$F" "$WANT"
left "$D"; is "... nothing beside it" f
rm -rf -- "$D"
rep "$D/a b/c/f" x; is "no folder: it is made" '0 none'
printf x > "$WANT"; same "... the file" "$D/a b/c/f" "$WANT"
mode "$D/a b"; a=$REPLY; mode "$D/a b/c"; REPLY=$a$REPLY; is "... the folders for the user only" "$dm$dm"
rm -rf -- "$D"; mkdir -- "$D"
( cd "$D" && tlinefile.replace f rel && tlinefile.replace sub/g deeper && tlinefile._replace ../d/h plain )
left "$D"; a=$REPLY; REPLY="$a $(<"$D/f") $(<"$D/sub/g") $(<"$D/h")"
is "a relative name is taken from PWD" 'f h sub rel deeper plain'
if [[ $OSTYPE == cygwin* || $OSTYPE == msys* ]]; then
    start; w=$(cygpath -w "$F"); rep "$w" win; is "X:\\dir\\file" '0 none'
    printf win > "$WANT"; same "... the same file" "$F" "$WANT"
    start; ( cd "$TMP" && tlinefile.replace 'd\f' back ); printf back > "$WANT"; same "a relative name with \\" "$F" "$WANT"
fi
start
chmod 600 "$F"; mode "$F"; a=$REPLY; chmod 644 "$F"; mode "$F"
if [[ $a == -rw-------* && $REPLY == -rw-r--r--* ]]; then
    b=''
    for x in 640 604 600 755; do
        chmod "$x" "$F"; mode "$F"; a=$REPLY
        rep "$F" "mode $x"; [[ $REPLY == '0 none' ]] || b+=" $x:$REPLY"
        mode "$F"; [[ $REPLY == "$a" ]] || b+=" $x:$REPLY"
    done
    REPLY=$b; is "a file keeps its mode" ''
else skip 'modes are not kept here' 'a file keeps its mode'; fi
start
: > "$D/file"
rep "$D/file/sub/f" x; is "a file where the folder should be: folder" '1 folder'
left "$D"; is "... nothing made" 'f file'
printf -v x '%*s' 250 ''; x=${x// /n}
start
if { : > "$D/$x"; } 2>/dev/null; then
    rep "$D/$x" long; is "a file name of 250 bytes" '0 none'
else skip 'no name of 250 bytes here' 'a long file name'; fi
for n in 'näme ж' '-f' 'a b*?[x]' '$(echo x)' "q'q"; do
    rm -rf -- "$D"; mkdir -- "$D"
    rep "$D/$n/$n" x; a=$REPLY; left "$D/$n"; REPLY="$a $REPLY"
    is "a file and a folder with the name $n" "0 none $n"
done

kt_test_section "003: what is no regular file"
start
rep "$D" x; is "a folder as FILE: notfile" '1 notfile'
left "$D"; is "... nothing put into it" f
rep /dev/null x; is "/dev/null: notfile" '1 notfile'
rep "$D/none/" x; is "a name that ends in /: notfile" '1 notfile'
rep "$F/" x; is "... a file's name with a / too" '1 notfile'
left "$D"; is "... nothing made" f
same "... not touched" "$F" "$WAS"
if mkfifo -- "$D/p" 2>/dev/null && [[ -p $D/p ]]; then
    rep "$D/p" x; is "a FIFO: notfile, never opened" '1 notfile'
else skip 'no FIFO' 'a FIFO'; fi

kt_test_section "003: readonly and root"
start; chmod 400 "$F"
if [[ ! -w $F ]]; then
    rep "$F" x; is "a file without -w: readonly, though its folder would let it be replaced" '1 readonly'
    same "... not touched" "$F" "$WAS"
    left "$D"; is "... nothing beside it" f
    chmod 600 "$F"; rep "$F" x; is "... then with -w" '0 none'
else skip 'every file can be written here' 'a file without -w'; fi
chmod 600 "$F"
start
if chmod 500 "$D" && [[ ! -w $D ]]; then
    rep "$F" x; is "a folder without -w, the file itself could be written: folder" '1 folder'
    same "... not touched" "$F" "$WAS"
    left "$D"; is "... nothing beside it" f
    rep "$D/no/f" x; is "... a folder to be made in it: folder" '1 folder'
    chmod 700 "$D"
else chmod 700 "$D"; skip 'every folder can be written here' 'a folder without -w'; fi
start
__TLF_ROOT=other
rep "$F" x; a=$REPLY; rep "$D/new" x; a+=/$REPLY; rep "$D/no/folder/new" x; REPLY=$a/$REPLY
is "as root, with a file, a folder, a folder's parent that is not root's: readonly" '1 readonly/1 readonly/1 readonly'
same "... not touched" "$F" "$WAS"
left "$D"; is "... nothing made" f
__TLF_ROOT=own
rep "$F" x; a=$REPLY; rep "$D/no/folder/new" x; REPLY=$a/$REPLY; __TLF_ROOT=''
is "as root, with root's own: written" '0 none/0 none'
if (( EUID == 0 )) && start && chown 65534 "$F" 2>/dev/null; then
    rep "$F" x; is "real root, another user's file: readonly" '1 readonly'
    chown 0 "$F"; rep "$F" x; is "... root's" '0 none'
else skip 'not root' "real root and another user's file"; fi

kt_test_section "003: FUNC"
start
yes_() { SEEN="$# [$mine] $(cat "$F")"; left "$D"; SEEN+=" $REPLY"; REPLY=used; return 0; }
caller() { local mine='a local'; rep "$F" $'new\n' yes_; }
SEEN=''
caller; is "FUNC rc 0: written" '0 none'
tmpn=".tlinefile.tmp.$BASHPID."
REPLY=${SEEN%"$tmpn"*}
is "... FUNC has no argument, sees its caller's local and the old file" '0 [a local] old
lines '
kt_test_start "... and the new file is beside it at that time"
if [[ $SEEN =~ lines\ \.tlinefile\.tmp\.$BASHPID\.[0-9]+\ f$ ]]; then kt_test_pass ok; else kt_test_fail "$SEEN"; fi
printf 'new\n' > "$WANT"; same "... then the text is there" "$F" "$WANT"
# names a FUNC's caller may well use: none of them is taken by the unit
start
names_() { SEEN="$file $text $func $f $x $c $d $p $t $y $n $g $r $i $w"; [[ $file == file ]]; }
caller() {
    local file=file text=text func=func f=f x=x c=c d=d p=p t=t y=y n=n g=g r=r i=i w=w
    rep "$F" z names_
}
caller; is "FUNC sees every name of its caller's" '0 none'
REPLY=$SEEN; is "... all of them" 'file text func f x c d p t y n g r i w'
start
no_() { REPLY=mine; return 1; }
rep "$F" x no_; is "FUNC rc 1: check" '1 check'
same "... not touched" "$F" "$WAS"
left "$D"; is "... no new file left" f
seven_() { return 7; }
rep "$F" x seven_; is "any other rc: check" '1 check'
same "... not touched" "$F" "$WAS"
tlinefile._replace "$F" x no_; REPLY="$? $REPLY"; is "the plain function: the same" '1 check'
left "$D"; is "... no new file left" f
rm -f -- "$D/later"; rep "$D/later" x no_; a=$REPLY; [[ -e $D/later ]] && a+=made; REPLY=$a
is "a new file that FUNC refuses is not made" '1 check'
left "$D"; is "... nothing left" f
ran=''
note_() { ran+=x; }
__TLF_FAILW=1; rep "$F" x note_; __TLF_FAILW=''; a=$REPLY; rep "$D" x note_; REPLY="$a/$REPLY/$ran"
is "FUNC is not called when the write fails or FILE is no file" '1 write/1 notfile/'
cdaway_() { cd "$TMP/ref"; }
start; ( cd "$D" && tlinefile.replace f moved cdaway_ ); printf moved > "$WANT"
same "a FUNC that changes the folder does not move a relative file" "$F" "$WANT"
start
folder_() { rm -f -- "$F"; mkdir -- "$F"; }
rep "$F" x folder_; is "the file turns into a folder under FUNC: write" '1 write'
a=$(ls -A -- "$F"); left "$D"; REPLY="$REPLY:$a"; is "... nothing put into it, none left" f:
start
shim mv 'rm -f -- "$F"; mkdir -- "$F"; real "$@"'
shims; rep "$F" x; noshims
a=$REPLY; left "$F"; a+=":$REPLY"; left "$D"; REPLY="$a:$REPLY"
is "a folder comes in between in the last instant, mv puts the file into it: write, taken out again" '1 write::f'

kt_test_section "003: the caller around it"
start
setr_() { REPLY=mine; return 0; }
__TLF_FAILMV=1; rep "$F" x setr_; __TLF_FAILMV=''; is "a FUNC that sets REPLY, then a rename that fails: write" '1 write'
start
trap 'REPLY=zz' CHLD
__TLF_FAILMV=1; rep "$F" x; __TLF_FAILMV=''; trap - CHLD
is "a trap for CHLD that sets REPLY: still write" '1 write'
start
look_() { SEEN="$- ${LC_ALL-unset}"; [[ a == A ]] && SEEN+=nocase; return 0; }
( shopt -s nocasematch; set -fuC; LC_ALL=C.UTF-8; tlinefile.replace "$F" x look_; printf '%s' "$SEEN" >| "$TMP/u" )
SEEN=$(<"$TMP/u"); a=ok; [[ ${SEEN%% *} != *[aefuCET]* ]] || a=options; REPLY="$a ${SEEN#* }"
is "FUNC runs with calm options, no nocasematch, in the caller's locale" 'ok C.UTF-8'
nest_() { tlinefile.replace "$D/two" inner; tlinefile.replace "$D/none/" x; umask 000; return 0; }
( rep "$F" outer nest_; printf '%s' "$REPLY" > "$TMP/u" )
REPLY="$(<"$TMP/u") $(<"$F") $(<"$D/two")"; is "a FUNC that calls replace itself" '0 none outer inner'
start
( cp() { :; }; mv() { :; }; rm() { :; }; mkdir() { :; }; readlink() { :; }; rep "$F" funcs; printf '%s' "$REPLY" > "$TMP/u" )
REPLY="$(<"$TMP/u") $(<"$F")"; left "$D"; a=$REPLY; REPLY="$(<"$TMP/u") $(<"$F") $a"
is "functions of the user's named cp, mv, rm, mkdir, readlink are not used" '0 none funcs f'
# (a readonly LC_ALL; bytes that are no characters in the text and in the name)
start; n=$D/$'b\xffc'
if { : > "$n"; } 2>/dev/null; then
    ( readonly LC_ALL=C.UTF-8; rep "$n" $'\xc3\n\xff\xd0\n'; printf '%s' "$REPLY" > "$TMP/u" ) 2>/dev/null
    REPLY=$(<"$TMP/u"); is "bytes that are not UTF-8, in a readonly UTF-8 LC_ALL" '0 none'
    printf '\xc3\n\xff\xd0\n' > "$WANT"; same "... byte for byte" "$n" "$WANT"
else skip 'no such name here' 'a name that is not UTF-8'; fi
if [[ $OSTYPE == cygwin* || $OSTYPE == msys* ]]; then
    start; echo exe > "$D/g.exe"; rep "$D/g" new; a=$REPLY; left "$D"; REPLY="$a $REPLY $(<"$D/g.exe")"
    is "a g.exe beside a g that is not there: nothing is left, it is not touched" '0 none f g g.exe exe'
fi
# (the name in the caller's own charset. On the Windows runtimes bash, cp and mv
# take it for different files when they do not agree on the locale)
rm -rf -- "$D"; mkdir -- "$D"
env -u LC_ALL -u LC_CTYPE LANG=ru_RU.CP1251 "$BASH" -c '
source "$1" || exit 9
unset LC_ALL LC_CTYPE
cd "$2" || exit 9
n=$'"'\\xe6'"'
echo old > "$n"
sees() { [[ -e $n ]] && s=yes; return 0; }
s=no; tlinefile.replace "$n" new sees; r=$?
f=(*)
printf "%s %s %s %s %s" "$r" "${REPLY:-none}" "$s" "$(<"$n")" "${#f[@]}"' _ "$UNIT" "$D" > "$TMP/u" 2>&1
# (a system without that locale: bash says so and stays in the C locale)
REPLY=$(LC_ALL=C grep -v 'warning: setlocale: ' "$TMP/u")
if [[ $OSTYPE == darwin* ]]; then skip 'names are UTF-8 on this disk' 'a name in CP1251'
else is "a name in CP1251 with only LANG set: that file is written, FUNC sees it" '0 none yes new 1'; fi

kt_test_section "003: writes that fail"
# fails WHAT SETUP RESTORE REASON
fails() {
    start
    eval "$2"
    rep "$F" $'a new text\n'; a=$REPLY
    eval "$3"
    REPLY=$a
    is "$1" "1 $4"
    same "... the file as it was" "$F" "$WAS"
    left "$D"; is "... no new file left" f
    rep "$F" $'a new text\n'; is "... then a good one" '0 none'
}
fails "the write" '__TLF_FAILW=1' '__TLF_FAILW=' write
fails "half of the text written (read back)" '__TLF_FAILW=short' '__TLF_FAILW=' write
fails "the rename" '__TLF_FAILMV=1' '__TLF_FAILMV=' write
fails "mv itself" 'shim mv "exit 1"; shims' 'noshims' write
fails "cp" 'shim cp "real \"\$@\"; exit 1"; shims' 'noshims' write
start
__TLF_FAILW=short; rep "$D/new" text; a=$REPLY; __TLF_FAILW=''; left "$D"; REPLY="$a:$REPLY"
is "a new file: nothing is left of a write that fails" '1 write:f'

kt_test_section "003: the new file's name"
start
shim cp 'printf "%s\n" "${@: -1}" > "$TMP/name"
real "$@"'
shims; rep "$F" x; noshims
a=$(<"$TMP/name"); REPLY+=" ${a%.*}"
is "a dot name beside the file" "0 none $D/.tlinefile.tmp.$BASHPID"
start
RANDOM=7; x=$D/.tlinefile.tmp.$BASHPID.$RANDOM; echo mine > "$x"; cp -- "$x" "$TMP/mine"
RANDOM=7; rep "$F" x; is "somebody has that name already: write" '1 write'
same "... that file is not touched" "$x" "$TMP/mine"
same "... nor the file" "$F" "$WAS"
rep "$F" x; is "... the next try takes another one" '0 none'

kt_test_section "003: texts"
start
rep "$F" 'no LF at its end'; is "a text without a LF at its end" '0 none'
printf 'no LF at its end' > "$WANT"; same "... byte for byte" "$F" "$WANT"
rep "$F" ''; is "an empty text" '0 none'
kt_test_start "... an empty file"
if [[ -f $F && ! -s $F ]]; then kt_test_pass ok; else kt_test_fail "$(od -c "$F" | head)"; fi
rep "$F" $'\n'; is "one LF" '0 none'
printf '\n' > "$WANT"; same "... one byte" "$F" "$WANT"
t=$'\r\n%09\t$(x) \\ \xff\xc3\n\n'
rep "$F" "$t"; is "CR, TAB, backslash, bytes that are not UTF-8, LFs at the end" '0 none'
printf '%s' "$t" > "$WANT"; same "... byte for byte" "$F" "$WANT"
printf -v x '%*s' 3000 ''; x=${x// /$'99 bytes of a line, and then some more to make it long, and longer, and longer, and longer, abcdef\xd0\xb6\n'}
rep "$F" "$x"; is "a text of 300 KB" '0 none'
printf '%s' "$x" > "$WANT"; same "... byte for byte" "$F" "$WANT"
left "$D"; is "... nothing beside it" f
start
( set -a; rep "$F" "$x"; printf '%s' "$REPLY" > "$TMP/u" )
REPLY=$(<"$TMP/u"); is "... under allexport: the commands can still be started" '0 none'

kt_test_section "003: links"
start
if link f "$D/probe"; then
    rm -f -- "$D/probe"; mkdir -- "$TMP/l" "$TMP/l/in"
    link "$F" "$TMP/l/abs"; link ../d/f "$TMP/l/rel"; link ../rel "$TMP/l/in/two"; link in/two "$TMP/l/three"; link "$TMP/l/in" "$TMP/l/dir"
    # links WHAT FILE LINK... : F is written through FILE, the links stay
    links() {
        local l b=''
        cp -- "$WAS" "$F"
        rep "$2" through
        for l in "${@:3}"; do [[ -L $l ]] || b+=" cut:$l"; done
        REPLY+=$b; is "$1" '0 none'
        printf through > "$WANT"; same "... the real file is written" "$F" "$WANT"
    }
    links "an absolute link" "$TMP/l/abs" "$TMP/l/abs"
    links "a relative one, from the link's folder" "$TMP/l/rel" "$TMP/l/rel"
    links "a chain of three" "$TMP/l/three" "$TMP/l/three" "$TMP/l/in/two" "$TMP/l/rel"
    links "in a folder that is a link" "$TMP/l/dir/two" "$TMP/l/in/two" "$TMP/l/dir"
    left "$TMP/l"; a=$REPLY; left "$D"; REPLY="$a|$REPLY"
    is "... no new file left, neither here nor there" 'abs dir in rel three|f'
    cp -- "$WAS" "$F"
    __TLF_FAILMV=1; rep "$TMP/l/rel" x; __TLF_FAILMV=''; a=$REPLY; left "$D"; REPLY="$a|$REPLY"
    is "... nor by a write that fails" '1 write|f'
    same "... the file as it was" "$F" "$WAS"
    start
    turn_() { mv -- "$F" "$D/real"; MSYS=winsymlinks:nativestrict ln -s real "$F"; }
    rep "$F" x turn_; is "the file turns into a link just before the rename: write" '1 write'
    left "$D"; [[ -L $F ]] || REPLY+=' cut'; is "... the link stays" 'f real'
    same "... and its file is as it was" "$D/real" "$WAS"
    start
    link "$F" "$D/ln"; chmod 400 "$F"
    if [[ ! -w $F ]]; then rep "$D/ln" x; is "a link to a file without -w: readonly" '1 readonly'; else skip 'every file can be written here' 'a link to a readonly file'; fi
    chmod 600 "$F"
    link "$D" "$TMP/l/fold"
    rep "$TMP/l/fold" x; is "a link to a folder: notfile" '1 notfile'
    link /dev/null "$TMP/l/null" && { rep "$TMP/l/null" x; is "a link to /dev/null: notfile" '1 notfile'; }
    cp -- "$F" "$D/"$'nl\n' 2>/dev/null && link $'../d/nl\n' "$TMP/l/nl" && {
        rep "$TMP/l/nl" $'a\n'; a=$REPLY; [[ -L $TMP/l/nl ]] || a+=cut
        REPLY="$a $(grep -c '' "$D/"$'nl\n')"
        is "a target whose name ends in a line feed" '0 none 1'
    }
    # (MSYS2 makes no link to a name that is not there)
    if link ../d/later "$TMP/l/none"; then
        rep "$TMP/l/none" later; is "a dangling link: the file is made at its end" '0 none'
        printf later > "$WANT"; same "... there" "$D/later" "$WANT"
        REPLY=$(readlink "$TMP/l/none"); is "... the link stays" ../d/later
        link ../gone/f "$TMP/l/gone"
        rep "$TMP/l/gone" x; a=$REPLY; [[ -e $TMP/gone ]] && a+=made; REPLY=$a
        is "... into a folder that is not there: folder, it is not made" '1 folder'
        link loop2 "$TMP/l/loop1"; link loop1 "$TMP/l/loop2"
        rep "$TMP/l/loop1" x; is "a loop ends: notfile" '1 notfile'
        link self "$TMP/l/self"; rep "$TMP/l/self" x; is "a link to itself: notfile" '1 notfile'
    else skip 'no link to nothing can be made here' 'a dangling link, a loop'; fi
    start
    link f "$D/ln"
    ( set -T; trap 'echo dbg' DEBUG; tlinefile.replace "$D/ln" traced; trap - DEBUG ) >/dev/null
    left "$D"; REPLY+=" $(<"$F")"; is "a DEBUG trap that prints, with set -T: the link's own file is written" 'f ln traced'
    # a chain of 40 links is followed, one of 41 is not
    start; mkdir -- "$TMP/c"; prev=$F
    for (( i = 1; i <= 41; i++ )); do link "$prev" "$TMP/c/$i"; prev=$TMP/c/$i; done
    if [[ -L $TMP/c/41 ]]; then
        rep "$TMP/c/40" forty; a=$REPLY; rep "$TMP/c/41" x; REPLY="$a/$REPLY $(<"$F")"
        is "40 links are followed, 41 are notfile" '0 none/1 notfile forty'
    else skip 'no such chain can be made here' 'a chain of 40 links'; fi
else skip 'no symlinks here' 'every link'; fi
