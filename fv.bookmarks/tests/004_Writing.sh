#!/usr/bin/env bash
# 004_Writing.sh - the write of the file: two sessions (the second a child
# bash), also one that writes while this one does; writes that fail at each
# step, each followed by a good one: the file as it was, nothing lost, no new
# file left behind; the folder; links; mode; readonly in its three ways and
# root (hook __TLF_ROOT).

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fvb_testlib.sh"
fvb_init "$(basename "$0" .sh)" "$@"
D=$TMP/d F=$TMP/d/f WAS=$TMP/was WANT=$TMP/want
mkdir -p -- "$D" "$TMP/bin"

# start [LINE...]: F with these lines (none: item=a) and m loaded from it; WAS
# a copy of F
start() {
    rm -rf -- "$D"; mkdir -- "$D"
    if (( ! $# )); then set -- item=a; fi
    printf '%s\n' "$HEAD" "$@" > "$F"
    cp -- "$F" "$WAS"
    fresh "$F"
    m.Load
}
want() { printf '%s\n' "$HEAD" "$@" > "$WANT"; }
# shim NAME CODE: CODE runs in place of the command NAME, by a file in $TMP/bin
# (`real "$@"` runs the command itself; F is set)
shim() {
    printf '#!%s\nF=%q D=%q TMP=%q\nreal() { %q "$@"; }\n%s\n' "$BASH" "$F" "$D" "$TMP" "$(PATH=$SAVED type -P "$1")" "$2" > "$TMP/bin/$1"
    chmod +x "$TMP/bin/$1"
}
SAVED=$PATH
shims() { PATH=$TMP/bin:$SAVED; hash -r; }
noshims() { PATH=$SAVED; hash -r; rm -f -- "$TMP"/bin/*; }

kt_test_section "004: two sessions"
start
other "$F" 'o.Load; o.Insert 1 item theirs; o.Save'; r=$?
cp -- "$F" "$WAS"
m.Insert 0 item mine
call Save; REPLY="$r $REPLY"
is "a change by another session between Load and Save: changed" '0 1 changed 1'
same "... its list is not touched" "$F" "$WAS"
rows; is "... mine is still in memory" 'item(mine,,) item(a,,)'
call Save force; a=$REPLY; want item=mine item=a
REPLY=$a; is "force writes it" '0 none 0'
same "... all of it" "$F" "$WANT"
start
other "$F" 'o.Add /1 theirs'; r=$?
call Add /2 mine; REPLY="$r $REPLY"
is "an Add in each session" '0 0 none 0'
want item=a item=theirs value=/1 item=mine value=/2
same "... both are kept" "$F" "$WANT"
start sub=S end=
other "$F" 'o.Insert 0 sub T; o.Save || { o.Load; o.Insert 0 sub T; o.Save; }'
cp -- "$F" "$WAS"
call Add /x X '' 0; a=$REPLY; rows; REPLY="$a $REPLY"
is "Add with a SUB of a list that is another one now: changed, nothing added, the new list in memory" '1 changed 0 sub(T,,) end sub(S,,) end'
same "... the file is not touched" "$F" "$WAS"
call Add /x X '' 2; a=$REPLY; rows; REPLY="$a $REPLY"
is "... by the index of the new list it works" '0 none 0 sub(T,,) end sub(S,,) item(X,,/x) end'
rm -f -- "$F"; fresh "$F"; m.Insert 0 sub S; m.Save
other "$F" 'o.Load; o.Insert 0 sub T; o.Save'
call Add /x X '' 0; a=$REPLY; rows; REPLY="$a $REPLY"
is "... also when this session has made the file and never read it" '1 changed 0 sub(T,,) end sub(S,,) end'
fresh "$F"; call Add /y Y '' 0; is "... and as the first call of a session" '0 none 0'
call Add /y Y '' 1 2>/dev/null; a=$REPLY; call Add /y Y '' 99 2>/dev/null; a+=/$REPLY; call Add '' Y 2>/dev/null; a+=/$REPLY; call Add x 2>/dev/null; a+=/$REPLY; call Add a b c 0 0 2>/dev/null; REPLY=$a/$REPLY
is "an index that is no sub, no value, a wrong count: rc 2" '2 none 0/2 none 0/2 none 0/2 none 0/2 none 0'
start
other "$F" 'o.Load; o.Insert 1 line; o.Save'
m.Insert 1 line; call Save
is "both made the same change: nothing to ask" '0 none 0'
start
touch -- "$F"; m.Insert 0 line; call Save
is "the file touched, its lines the same: written" '0 none 0'
start
rm -f -- "$F"; m.Insert 0 line; call Save; a=$REPLY
[[ -e $F ]] && a+=made
call Save force; REPLY=$a/$REPLY
is "the file is gone: missing, made again only with force" '1 missing 1/0 none 0'
fresh "$F"; m.Insert 0 item blind; cp -- "$F" "$WAS"; call Save
is "a Save without a Load over a list: changed" '1 changed 1'
same "... not touched" "$F" "$WAS"
call Save now 2>/dev/null; a=$REPLY; call Save '' 2>/dev/null; REPLY=$a/$REPLY
is "Save takes force only" '2 none 1/2 none 1'

kt_test_section "004: while the new file is made"
# race WHAT CODE WANT-REPLY: CODE runs when this session's copy is made
race() {
    start
    shim cp "$2"'
real "$@"'
    m.Insert 0 item mine
    shims; call Save ${4:+"$4"}; noshims
    is "$1" "$3"
}
race "another session writes in that time: changed" 'printf "%s\n" "# kbool bookmarks 1" item=late > "$TMP/late"; real -- "$TMP/late" "$F"' '1 changed 1'
want item=late; same "... its list is not touched" "$F" "$WANT"
left "$D"; is "... no new file left" f
race "the file becomes foreign: also force stops" 'echo mine > "$TMP/late"; real -- "$TMP/late" "$F"' '1 foreign 1' force
left "$D"; is "... no new file left" f
race "the target turns into a folder" 'rm -f -- "$F"; mkdir -- "$F"; exit 0' '1 notfile 1'
a=$(ls -A -- "$F"); left "$D"; REPLY="$REPLY:$a"; is "... nothing put into it, none left" f:
rmdir -- "$F"; cp -- "$WAS" "$F"; call Save; a=$REPLY; want item=mine item=a; REPLY=$a
is "... the file is back: written" '0 none 0'
same "... nothing lost" "$F" "$WANT"
start
shim mv 'rm -f -- "$F"; mkdir -- "$F"; real "$@"'
m.Insert 0 item mine; shims; call Save; noshims
a=$REPLY; left "$F"; a+=":$REPLY"; left "$D"; REPLY="$a:$REPLY"
is "... in the last instant, so that mv puts the file into it: a failure, taken out again" '1 write 1::f'

kt_test_section "004: the new file's name"
start
shim cp 'printf "%s\n" "${@: -1}" > "$TMP/new"
real "$@"'
m.Insert 0 line; shims; call Save; noshims
a=$(<"$TMP/new"); REPLY+=" ${a%.*}"
is "a dot name beside the file" "0 none 0 $D/.tlinefile.tmp.$BASHPID"
start
RANDOM=7; x=$D/.tlinefile.tmp.$BASHPID.$RANDOM; echo mine > "$x"; cp -- "$x" "$TMP/mine"
m.Insert 0 line; RANDOM=7; call Save; a=$REPLY; call Save; REPLY=$a/$REPLY
is "somebody has that name already: write; the next try takes another one" '1 write 1/0 none 0'
same "... that file is not touched" "$x" "$TMP/mine"
printf -v x '%*s' 250 ''; x=${x// /n}
if { : > "$D/$x"; } 2>/dev/null; then
    rm -f -- "$D/$x"; fresh "$D/$x"; call Add /1 1; a=$REPLY; call Add /2 2; REPLY=$a/$REPLY
    is "a file name of 250 bytes" '0 none 0/0 none 0'
else skip 'no name of 250 bytes here' 'a long file name'; fi

kt_test_section "004: writes that fail"
# fails WHAT SETUP RESTORE REASON
fails() {
    start '# mine' item=a value=/a
    m.Insert 0 item new
    m.Remove 1
    eval "$2"
    call Save; a=$REPLY
    call Add /b b; a+=/$REPLY
    eval "$3"
    REPLY=$a
    is "$1: two tries" "1 $4 1/1 $4 1"
    same "... the file as it was" "$F" "$WAS"
    left "$D"; is "... no new file left" f
    call Save
    is "... then a good one" '0 none 0'
    want item=new item=b value=/b
    same "... nothing lost" "$F" "$WANT"
}
fails "the write" '__TLF_FAILW=1' '__TLF_FAILW=' write
fails "half of the text written (read back)" '__TLF_FAILW=short' '__TLF_FAILW=' write
fails "the rename" '__TLF_FAILMV=1' '__TLF_FAILMV=' write
fails "mv itself" 'shim mv "exit 1"; shims' 'noshims' write
fails "cp" 'shim cp "real \"\$@\"; exit 1"; shims' 'noshims' write
# (gone before the test looks at the folder: its own REPLY would be hit)
fails "the rename, with a trap for CHLD of the program's that sets REPLY" '__TLF_FAILMV=1; trap "REPLY=check" CHLD' 'trap - CHLD; __TLF_FAILMV=' write
# (a name in another charset, only LANG set: an old list is never lost. On the
# Windows runtimes another file may be written, for C and CP1251 read the name in two ways)
mkdir -- "$TMP/cp"
env -u LC_ALL -u LC_CTYPE LANG=ru_RU.CP1251 "$BASH" -c '
source "$1" || exit 9
unset LC_ALL LC_CTYPE
cd "$2" || exit 9
n=$'"'\\xe6'"'
printf "%s\nitem=precious\n" "$3" > "$n"
TBookmarks.new o "$n"; o.Add /new New
grep -q precious "$n" && printf kept' _ "$UNIT" "$TMP/cp" "$HEAD" > "$TMP/u" 2>/dev/null
REPLY=$(<"$TMP/u")
if [[ $OSTYPE == darwin* ]]; then skip 'names are UTF-8 on this disk' 'a list whose name is in CP1251'
else is "a list whose name is in CP1251 is not lost" kept; fi
start
if chmod 500 "$D" && [[ ! -w $D ]]; then
    fails "a folder without -w, the file itself could be written" 'chmod 500 "$D"' 'chmod 700 "$D"' folder
else chmod 700 "$D"; skip 'every folder can be written here' 'a folder without -w'; fi
start
__TLF_FAILW=short
rm -f -- "$F"; fresh "$F"; m.Insert 0 item x; call Save; a=$REPLY; __TLF_FAILW=''
left "$D"; REPLY="$a:$REPLY"
is "a new file: nothing is left of a write that fails" '1 write 1:'

kt_test_section "004: the folder, the mode"
rm -rf -- "$D"
fresh "$D/x y/kfm/f"; call Add /t t; a=$REPLY
want item=t value=/t
REPLY=$a; is "missing folders are made" '0 none 0'
same "... the file" "$D/x y/kfm/f" "$WANT"
# (Windows' own rights show through: there as a file made under umask 077)
( umask 077; mkdir -- "$D/ref"; : > "$D/ref/f" )
mode() { REPLY=$(ls -ld -- "$1"); REPLY=${REPLY:0:10}; }
mode "$D/ref"; b=$REPLY; mode "$D/ref/f"; b+=$REPLY
if [[ $OSTYPE != cygwin* && $OSTYPE != msys* ]]; then b=drwx-------rw-------; fi
mode "$D/x y"; a=$REPLY; mode "$D/x y/kfm"; [[ $REPLY == "$a" ]] || a+="!$REPLY"; mode "$D/x y/kfm/f"; REPLY=$a$REPLY
is "... for the user only: 700, 600" "$b"
start
chmod 600 "$F"; mode "$F"; a=$REPLY; chmod 644 "$F"; mode "$F"
if [[ $a == -rw-------* && $REPLY == -rw-r--r--* ]]; then
    b=''
    for x in 640 604 600 755; do
        chmod "$x" "$F"; mode "$F"; a=$REPLY
        m.Insert 0 line; m.Save || b+=" rc:$x"
        mode "$F"; [[ $REPLY == "$a" ]] || b+=" $x:$REPLY"
    done
    REPLY=$b; is "a file keeps its mode" ''
else skip 'modes are not kept here' 'a file keeps its mode'; fi
start
: > "$D/file"
fresh "$D/file/sub/f"; m.Insert 0 line; call Save
is "a file where the folder should be: folder" '1 folder 1'
left "$D"; is "... nothing made" 'f file'
start
if ln -- "$F" "$D/hard" 2>/dev/null && [[ $F -ef $D/hard ]]; then
    m.Insert 0 line; m.Save
    same "a hard link is cut: the other name keeps the old list (README)" "$D/hard" "$WAS"
else skip 'no hard links' 'a hard link'; fi

kt_test_section "004: readonly"
start
fresh "$F" ; m.delete; TBookmarks.new m "$F" readonly; call Load; a=$REPLY; m.Insert 0 line; call Save; a+=/$REPLY; call Save force; a+=/$REPLY; call Add x y; REPLY=$a/$REPLY
is "the constructor's flag: read, never written" '0 none 0/1 readonly 1/1 readonly 1/1 readonly 1'
same "... not touched" "$F" "$WAS"
start; chmod 400 "$F"
if [[ ! -w $F ]]; then
    m.Insert 0 line; call Save; a=$REPLY; call Save force; REPLY=$a/$REPLY
    is "a file without -w: readonly, though its folder would let it be replaced" '1 readonly 1/1 readonly 1'
    same "... not touched" "$F" "$WAS"
    chmod 600 "$F"; call Save; is "... then with -w" '0 none 0'
else skip 'every file can be written here' 'a file without -w'; fi
start
__TLF_ROOT=other; m.Insert 0 line; call Save; a=$REPLY; call Save force; a+=/$REPLY
fresh "$D/new"; m.Insert 0 line; call Save; a+=/$REPLY; fresh "$D/no/folder/new"; m.Insert 0 line; call Save; REPLY=$a/$REPLY
is "as root, with a file, a folder, a folder's parent that is not root's: readonly" '1 readonly 1/1 readonly 1/1 readonly 1/1 readonly 1'
same "... not touched" "$F" "$WAS"
left "$D"; is "... nothing made" f
__TLF_ROOT=own; fresh "$F"; m.Load; m.Insert 0 line; call Save; a=$REPLY; fresh "$D/no/folder/new"; m.Insert 0 line; call Save; __TLF_ROOT=''; REPLY=$a/$REPLY
is "as root, with root's own: written" '0 none 0/0 none 0'
if (( EUID == 0 )) && start && chown 65534 "$F" 2>/dev/null; then
    m.Insert 0 line; call Save; is "real root, another user's file: readonly" '1 readonly 1'
    chown 0 "$F"; call Save; is "... root's" '0 none 0'
else skip 'not root' "real root and another user's file"; fi

kt_test_section "004: links"
start
if link f "$D/probe"; then
    # links WHAT FILE LINK... : a change through FILE; F is written, the links stay
    links() {
        local l b=''
        fresh "$2"; call Load; a=$REPLY; m.Insert 0 line; call Save; a+=/$REPLY
        for l in "${@:3}"; do [[ -L $l ]] || b+=" cut:$l"; done
        REPLY=$a$b; is "$1" '0 none 0/0 none 0'
        want line= item=a; same "... the real file is written" "$F" "$WANT"
        call Save; cp -- "$WAS" "$F"
    }
    rm -f -- "$D/probe"; mkdir -- "$TMP/l" "$TMP/l/in"
    link "$F" "$TMP/l/abs"; link ../d/f "$TMP/l/rel"; link ../rel "$TMP/l/in/two"; link in/two "$TMP/l/three"; link "$TMP/l/in" "$TMP/l/dir"
    links "an absolute link" "$TMP/l/abs" "$TMP/l/abs"
    links "a relative one, from the link's folder" "$TMP/l/rel" "$TMP/l/rel"
    links "a chain of three" "$TMP/l/three" "$TMP/l/three" "$TMP/l/in/two" "$TMP/l/rel"
    links "in a folder that is a link" "$TMP/l/dir/two" "$TMP/l/in/two" "$TMP/l/dir"
    left "$TMP/l"; a=$REPLY; left "$D"; REPLY="$a|$REPLY"
    is "... no new file left, neither here nor there" 'abs dir in rel three|f'
    fresh "$TMP/l/rel"; m.Load; m.Insert 0 line; __TLF_FAILMV=1; call Save; __TLF_FAILMV=''; a=$REPLY; left "$D"; REPLY="$a|$REPLY"
    is "... nor by a write that fails" '1 write 1|f'
    race "... nor when the file turns into a link just before the rename: a failure" 'real "$@"; mv -- "$F" "$D/real"; MSYS=winsymlinks:nativestrict ln -s real "$F"; exit 0' '1 write 1'
    left "$D"; [[ -L $F ]] || REPLY+=' cut'; is "... the link stays" 'f real'
    same "... and its file is as it was" "$D/real" "$WAS"
    start
    # (MSYS2 makes no link to a name that is not there)
    if link ../d/later "$TMP/l/none"; then
    fresh "$TMP/l/none"; call Load; a=$REPLY; m.Insert 0 line; call Save; REPLY=$a/$REPLY
    is "a link to nothing: missing, the file is made there" '1 missing 0/0 none 0'
    want line=; same "... at its end" "$D/later" "$WANT"
    REPLY=$(readlink "$TMP/l/none"); is "... the link stays" ../d/later
    link ../gone/f "$TMP/l/gone"
    fresh "$TMP/l/gone"; m.Load; m.Insert 0 line; call Save; a=$REPLY; [[ -e $TMP/gone ]] && a+=made; REPLY=$a
    is "... into a folder that is not there: folder, it is not made" '1 folder 1'
    link loop2 "$TMP/l/loop1"; link loop1 "$TMP/l/loop2"
    fresh "$TMP/l/loop1"; call Load; a=$REPLY; m.Insert 0 line; call Save; a+=/$REPLY; call Save force; REPLY=$a/$REPLY
    is "a loop ends: notfile" '1 missing 0/1 notfile 1/1 notfile 1'
    else skip 'no link to nothing can be made here' 'a link to nothing, a loop'; fi
    link "$D" "$TMP/l/fold"
    fresh "$TMP/l/fold"; call Load; is "a link to a folder: notfile" '1 notfile 0'
    cp -- "$F" "$D/"$'nl\n' 2>/dev/null && link $'../d/nl\n' "$TMP/l/nl" && {
        fresh "$TMP/l/nl"; m.Load; m.Insert 0 line; call Save; a=$REPLY; left "$TMP/l/"; [[ -L $TMP/l/nl ]] || a+=cut
        REPLY="$a $(grep -c '' "$D/"$'nl\n')"
        is "a target whose name ends in a line feed" '0 none 0 3'
    }
    start; link "$F" "$D/ln"; chmod 400 "$F"
    if [[ ! -w $F ]]; then fresh "$D/ln"; m.Load; m.Insert 0 line; call Save; is "a link to a file without -w: readonly" '1 readonly 1'; fi
    chmod 600 "$F"
else skip 'no symlinks here' 'every link'; fi

kt_test_section "004: names"
for n in 'näme ж' '-f' 'a b*?[x]' '$(echo x)' "q'q"; do
    rm -rf -- "$D"; mkdir -- "$D"
    fresh "$D/$n/$n"; m.Add /1 1; call Add /2 2; a=$REPLY; left "$D/$n"
    REPLY="$a $REPLY"; is "a file and a folder with the name $n" "0 none 0 $n"
done
start
( cd "$D" && TBookmarks.new r f && cd "$TMP" && r.Add /r r ) ; want item=a item=r value=/r
same "a relative name stays the same file after a cd" "$F" "$WANT"
if [[ $OSTYPE == cygwin* || $OSTYPE == msys* ]]; then
    start; w=$(cygpath -w "$F"); fresh "$w"; call Add /r r; is "X:\\dir\\file" '0 none 0'; same "... the same file" "$F" "$WANT"
fi

kt_test_log "004_Writing.sh completed"
