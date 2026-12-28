#!/usr/bin/env bash
# 004_Failures.sh - every word of `reason`; a foreign file and every member; a
# link that stays one; the hooks of tlinefile and writes that fail, each
# followed by a good one; readonly in its ways and root; what is no file.
# Every case has a folder of its own (newdir).

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/trl_testlib.sh"
trl_init "$(basename "$0" .sh)" "$@"
WANT=$TMP/want WAS=$TMP/was

# start [RECORD...]: F with these records (none: a), m anew on it, WAS a copy
start() {
    newdir; mkdir -- "$D"
    if (( ! $# )); then set -- "a$TAB$TAB"; fi
    want "$F" "$@"
    cp -- "$F" "$WAS"
    fresh "$F"
}
# all: every member that touches the file, `rc reason` of each in REPLY
all() {
    local a='' r=0
    m.Load || r=$?; a="$r $(m.reason)"
    call Add x; a+=",$REPLY"
    call Remove x; a+=",$REPLY"
    call Remove nothing; a+=",$REPLY"
    call Clear; a+=",$REPLY"
    call Close; a+=",$REPLY"
    REPLY=$a
}

kt_test_section "004: none"
start
REPLY=$(m.reason); is "after Create" none
call Load; a=$REPLY; call Add b; a+=",$REPLY"; call Remove b; a+=",$REPLY"; call Clear; a+=",$REPLY"; call Close; REPLY="$a,$REPLY"
is "every member of a good file" '0 none,0 none,0 none,0 none,0 none'
start
m_data[reason]=toolong
m.Count >/dev/null; REPLY=$(m.reason); is "the first read sets it" none
m_data[reason]=toolong
m.Count >/dev/null; m.Get 0 >/dev/null; m.List arr; REPLY=$(m.reason); is "... a read from memory leaves it" toolong

kt_test_section "004: toolong"
printf -v long '%*s' 1000 ''; long=${long// /v}
start
call Add "$long"; is "Add" '1 toolong'
same "... the file as it was" "$F" "$WAS"
call Add b; is "... the next one is good" '0 none'

kt_test_section "004: foreign"
newdir; mkdir -- "$D"; printf 'my notes\n' > "$F"; cp -- "$F" "$WAS"; fresh "$F"
all; is "every member" '1 foreign,1 foreign,1 foreign,0 none,1 foreign,0 none'
same "... byte for byte the same" "$F" "$WAS"
left "$D"; is "... nothing beside it" f
rows; is "... the list is for the session" ''
call Add kept; rows; is "... an Add stays in memory" 'kept'
newdir; mkdir -- "$D"; printf 'my notes\n' > "$F"; fresh "$F"; m.Add v; call Remove v; is "Remove of what only memory has: in the file it cannot be said" '1 foreign'
rows; is "... gone from memory" ''

kt_test_section "004: readonly"
start
fresh "$F" readonly
call Load; is "asked for at Create: Load is good" '0 none'
call Add b; is "... Add" '1 readonly'
rows; is "... in memory" 'b a'
call Remove nothing; is "... Remove of what is nowhere" '0 none'
call Remove b; is "... Remove of what only memory has: the file is without it" '0 none'
call Remove a; is "... Remove of what the file has" '1 readonly'
rows; is "... gone from memory" ''
call Clear; is "... Clear" '1 readonly'
call Close; is "... Close has nothing to do" '0 none'
same "... the file is not touched" "$F" "$WAS"
left "$D"; is "... nothing beside it" f
newdir; fresh "$D/no/f" readonly; call Add x; a=$REPLY; [[ -e $D ]] && a+=made; call Clear; REPLY="$a,$REPLY"
is "... a missing file is not made" '1 readonly,0 none'
start
chmod 400 "$F"
if [[ ! -w $F ]]; then
    call Load; is "a file without -w: Load" '0 none'
    call Add b; is "... Add" '1 readonly'
    call Remove a; is "... Remove, though its folder would let it be replaced" '1 readonly'
    same "... not touched" "$F" "$WAS"
    chmod 600 "$F"
    call Add c; is "... then with -w: tried anew" '0 none'
else chmod 600 "$F"; skip 'every file can be written here' 'a file without -w'; fi
start
__TLF_ROOT=other
call Add b; a=$REPLY; call Remove a; a+=",$REPLY"; cp -- "$F" "$TMP/root"
newdir; mkdir -- "$D"; fresh "$F"; call Add b; a+=",$REPLY"; [[ -e $F ]] && a+=made
newdir; fresh "$D/no/f"; call Add b; a+=",$REPLY"; [[ -e $D ]] && a+=made
__TLF_ROOT=''
REPLY=$a; is "as root, with a file, a folder, a folder's parent that is not root's" '1 readonly,1 readonly,1 readonly,1 readonly'
same "... the file is not touched" "$TMP/root" "$WAS"
start
__TLF_ROOT=own
call Add b; a=$REPLY; newdir; fresh "$D/no/f"; call Add b; REPLY="$a,$REPLY"; __TLF_ROOT=''
is "as root, with root's own" '0 none,0 none'

kt_test_section "004: notfile"
newdir; mkdir -- "$D" "$F"; fresh "$F"
all; is "a folder: every member" '1 notfile,1 notfile,1 notfile,0 none,1 notfile,0 none'
left "$F"; is "... nothing put into it" ''
newdir; mkdir -- "$D"; fresh "$F/"; call Add x; a=$REPLY; [[ -e $F ]] && a+=made; REPLY=$a
is "a name that ends in /" '1 notfile'
fresh /dev/null; all; is "/dev/null" '1 notfile,1 notfile,1 notfile,0 none,1 notfile,0 none'
# (in a child with a time limit: a unit that opens a FIFO waits for ever)
newdir; mkdir -- "$D"
if mkfifo -- "$F" 2>/dev/null && [[ -p $F ]]; then
    lim=()
    if command -v timeout >/dev/null; then lim=(timeout -k 5 15); fi
    REPLY=$("${lim[@]}" "$BASH" -c "source '$KBOOL'; source '$UNIT'; TRecentList.new l '$F'
l.Load || :; printf '%s,' \$(l.reason); l.Add x || :; printf '%s,' \$(l.reason); TRecentList.new a '$F'; a.Add y || :; printf '%s' \$(a.reason)" 2>&1 </dev/null)
    REPLY+=" $?"
    is "a FIFO: notfile, never opened" 'notfile,notfile,notfile 0'
else skip 'no FIFO' 'a FIFO'; fi
start
m.Add b; rm -f -- "$F"; mkdir -- "$F"
call Add c; is "a folder in the file's place: the append fails" '1 notfile'
rmdir -- "$F"; call Add d; is "... found so until the next Load" '1 notfile'
call Load; a=$REPLY; call Add e; REPLY="$a,$REPLY"; is "... then a good one" '0 none,0 none'
want "$WANT" "e$TAB$TAB"; same "... the file" "$F" "$WANT"
rows; is "... memory has every one of this session" 'e d c b'

kt_test_section "004: folder"
newdir; mkdir -- "$D"; : > "$D/file"
fresh "$D/file/sub/f"; call Add x; is "a file where the folder should be" '1 folder'
left "$D"; is "... nothing made" file
rm -f -- "$D/file"; call Add y; is "... then a good one: tried anew" '0 none'
want "$WANT" "y$TAB$TAB"; same "... the file" "$D/file/sub/f" "$WANT"

kt_test_section "004: write"
newdir; mkdir -- "$D"
printf -v n '%300s' ''; n=$D/${n// /n}
if ! { : >> "$n"; } 2>/dev/null; then
    fresh "$n"; call Add x; is "a name no file can have: write" '1 write'
    rows; is "... in memory" x
else rm -f -- "$n"; skip 'a name of 300 bytes can be made here' 'a file that cannot be made'; fi
start
if ( ulimit -S -f 0 ) 2>/dev/null; then
    REPLY=$("$BASH" -c "trap '' XFSZ; source '$KBOOL'; source '$UNIT'; TRecentList.new l '$F'
ulimit -S -f 0; l.Add x || :; a=\${l_data[reason]}; ulimit -S -f unlimited; l.Add y; printf '%s,%s' \$a \${l_data[reason]}" 2>&1 </dev/null)
    is "an append that fails, then a good one" 'write,none'
    want "$WANT" "a$TAB$TAB" "y$TAB$TAB"; same "... the file: the good one only" "$F" "$WANT"
else skip 'no ulimit -f here' 'an append that fails'; fi
# fails WHAT SETUP RESTORE WORD: a Remove whose rewriting fails
fails() {
    start "a$TAB$TAB" "b$TAB$TAB"
    m.Load
    eval "$2"
    call Remove a; local r=$REPLY
    eval "$3"
    REPLY=$r
    is "$1" "1 $4"
    same "... the file as it was" "$F" "$WAS"
    left "$D"; is "... no new file left" f
    call Remove b; is "... then a good one" '0 none'
}
fails "the write of the new file" '__TLF_FAILW=1' '__TLF_FAILW=' write
fails "half of it written" '__TLF_FAILW=short' '__TLF_FAILW=' write
fails "the rename" '__TLF_FAILMV=1' '__TLF_FAILMV=' write
fails "mv itself" 'shim mv "exit 1"; shims' 'noshims' write
fails "cp" 'shim cp "exit 1"; shims' 'noshims' write
start "a$TAB$TAB" "b$TAB$TAB"
m.Load; __TLF_FAILMV=1; call Clear; __TLF_FAILMV=''; is "a Clear that fails" '1 write'
same "... the file as it was" "$F" "$WAS"
call Load; rows; is "... its records come back at the next Load" 'b a'
start "a$TAB$TAB" "b$TAB$TAB" "c$TAB$TAB" "d$TAB$TAB" "e$TAB$TAB"
m.Max = 1; __TLF_FAILMV=1; call Load; a=$REPLY; __TLF_FAILMV=''
REPLY=$a; is "a failed compaction at Load is not told" '0 none'
same "... and loses nothing" "$F" "$WAS"
rows; is "... memory" e
m.Add f; cp -- "$F" "$WAS"; __TLF_FAILMV=1; call Close; __TLF_FAILMV=''; is "... at Close it is" '1 write'
same "... nothing lost" "$F" "$WAS"
call Close; is "... the next Close does it" '0 none'
want "$WANT" "f$TAB$TAB"; same "... compacted" "$F" "$WANT"

kt_test_section "004: unreadable"
start
chmod 000 "$F"
if [[ ! -r $F ]]; then
    all; is "a file without -r" '1 unreadable,1 unreadable,1 unreadable,1 unreadable,1 unreadable,0 none'
    chmod 600 "$F"; same "... not written" "$F" "$WAS"
    fresh "$F"; chmod 200 "$F"; call Add z; is "... also when Add is the first call" '1 unreadable'
    chmod 600 "$F"; same "... not written" "$F" "$WAS"
    call Load; a=$REPLY; call Add z; REPLY="$a,$REPLY"; is "... readable again, after Load" '0 none,0 none'
else chmod 600 "$F"; skip 'every file can be read here' 'a file without -r'; fi
start
# (Windows may let a file be reached through such a folder all the same)
if chmod 000 "$D" && [[ ! -x $D && ! -e $F ]]; then
    call Load; a=$REPLY; chmod 700 "$D"
    REPLY=$a; is "a folder that may not be looked into" '1 unreadable'
else chmod 700 "$D"; skip 'every folder can be looked into here' 'a folder without -x'; fi

kt_test_section "004: a link"
start
if link f "$D/probe"; then
    rm -f -- "$D/probe"; mkdir -- "$D/l"
    link ../f "$D/l/ln"
    fresh "$D/l/ln"
    call Add b; a=$REPLY; m.Max = 1; for i in 1 2 3 4; do m.Add "$i"; done; call Close; a+=",$REPLY"
    want "$WANT" "4$TAB$TAB"
    REPLY=$a; is "Add and a compaction through a link" '0 none,0 none'
    same "... the real file" "$F" "$WANT"
    kt_test_start "... the link stays one"
    if [[ -L $D/l/ln ]]; then kt_test_pass ok; else kt_test_fail cut; fi
    call Remove 4; a=$REPLY; call Add r; call Clear; REPLY="$a,$REPLY"
    is "Remove and Clear through it" '0 none,0 none'
    want "$WANT"; same "... the real file" "$F" "$WANT"
    kt_test_start "... the link stays one"
    if [[ -L $D/l/ln ]]; then kt_test_pass ok; else kt_test_fail cut; fi
    left "$D/l"; a=$REPLY; left "$D"; REPLY="$a|$REPLY"; is "... nothing left beside either" 'ln|f l'
    chmod 400 "$F"
    if [[ ! -w $F ]]; then call Add x; is "... a link to a file without -w" '1 readonly'; else skip 'every file can be written here' 'a link to a readonly file'; fi
    chmod 600 "$F"
    printf 'notes\n' > "$D/notes"; cp -- "$D/notes" "$WAS"; link ../notes "$D/l/n"; fresh "$D/l/n"; call Add x
    is "a link to a foreign file" '1 foreign'
    same "... not written" "$D/notes" "$WAS"
    # (MSYS2 makes no link to a name that is not there)
    if link ../later "$D/l/none"; then
        fresh "$D/l/none"; call Add x; want "$WANT" "x$TAB$TAB"; is "a dangling link: the file is made at its end" '0 none'
        same "... there" "$D/later" "$WANT"
    else skip 'no link to nothing can be made here' 'a dangling link'; fi
else skip 'no symlinks here' 'every link'; fi

kt_test_log "004_Failures.sh completed"
