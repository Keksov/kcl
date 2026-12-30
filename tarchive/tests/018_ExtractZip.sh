#!/usr/bin/env bash
# ExtractZip - a zip unpacked by each program that is here, 7-Zip and unzip: the
# same checks for both. The round trip of names of all sorts, never more than asked
# for, links, modes, hostile and lying archives.
source "$(dirname "${BASH_SOURCE[0]}")/tar_testlib.sh"
t_init ExtractZip "$0" "$@"
source "$(dirname "${BASH_SOURCE[0]}")/../../ttreecmp/ttreecmp.sh"
cd "$TMP" || exit 1
umask 022
E=$'\360\237\230\200' C=$'\r'

# the names, and which of them cannot be asked for: by all, by unzip, by it on Windows, by 7-Zip, by p7zip, by
# the native one
N=(' lead' 'trail ' -dash --help @at 'a[1].txt' a1.txt $'\320\237\321\200.txt' 'a -> b' '-> b' '%s' '$(id)' '`' '#' '~' "it's" 'two  blanks' '{a,b}' '!x' '=' x=y -x '[' ']' '[]' '[-]dash' '[!a]' '^a$' '_' 'E 0' 'x OK'
    q\"q \"q\" '*?' 'a*' 'x|y' '<x>' $'t\tb' $'\001\177' $'e\033' "c${C}r" "$E" aux.txt e. 'e .x' con 'lpt1 .x' com0 console auxx)
if (( ! WIN )); then N+=(c:x 'b\s' 'b\' '\t' '\101' '\\'); fi
no_n() {   # NAME: rc 0, it has the flag n
    case $1 in *$'\r'*) return 0 ;; esac
    if [[ $HOW == unzip ]]; then
        case $1 in *[[:cntrl:]]*|*\\*) return 0 ;; esac
        (( WIN )) && case $1 in *[\"*?\<\>\|:]*|"$E") return 0 ;; esac
        return 1
    fi
    if [[ $1 == "$E" ]]; then (( __TAR_7Z[flat] )); return; fi
    if [[ $HOW == p7zip && $1 == *[*?]* ]]; then return 0; fi
    [[ $HOW == native ]] || return 1
    # (127 is no control character for it)
    case $1 in *[$'\001'-$'\037'\"*?\<\>\|:]*|*[.\ ]|aux.txt|con|lpt1\ .x|com0) return 0 ;; esac
    return 1
}
ALL=("${N[@]}")
# pack: names.zip of the names N
pack() {
    local n
    zinit
    for n in "${N[@]}"; do ze "$n" os=3 mode=100644 d="<${#n}${n//[!a-z]/}>"; ze "D/$n/" os=3 mode=40755; ze "D/$n/x" os=3 mode=100600 d="<<${#n}${n//[!a-z]/}>>"; done
    ze big os=3 mode=100644 d="$(printf '%05000d' 7)"
    zend > names.zip
}

trip() {
    local n i=0 x bad='' f got=''
    local -a w=() no=()
    N=("${ALL[@]}")
    # (the native one shows and writes a CR as `_`, some of them)
    if [[ $HOW == native ]]; then N=(); for n in "${ALL[@]}"; do if [[ $n != *$'\r'* ]]; then N+=("$n"); fi; done; fi
    pack; unset -v ${!A_*}; call list names.zip A
    # (a p7zip that takes the bytes of such names for Latin letters)
    if [[ $HOW == p7zip ]]; then
        sel $'\320\237\321\200.txt'
        if (( ! ${#S[@]} )); then N=(); for n in "${ALL[@]}"; do if [[ $n != "$E" && $n != $'\320'* ]]; then N+=("$n"); fi; done; pack; call list names.zip A; fi
    fi
    for n in "${N[@]}"; do
        if no_n "$n"; then no+=("$n"); continue; fi
        i=$(( i + 1 )); if (( i % 2 )); then w+=("$n"); else w+=("D/$n"); fi
    done
    if (( ! WIN )); then w+=(big); fi
    sel "${no[@]}"
    for i in "${S[@]}"; do if [[ ${A_flag[i]} != n ]]; then bad+=" ${A_name[i]}"; fi; done
    is "$HOW: names it cannot be asked for" "$R ${#S[@]}$bad" "0 $(( ${#N[@]} * 3 + 2 )) ${#no[@]}"
    room; unpack names.zip "${w[@]}"
    is "$HOW: all of what was asked for, and nothing else" "$R ${#P_skip[@]}" "0 ${w[*]/*/whole} 0"
    if [[ $R != "0 ${w[*]/*/whole}" ]]; then kt_test_log "$(cat -v told.err)"; fi
    i=0 bad=''
    for n in "${N[@]}"; do
        if no_n "$n"; then continue; fi
        i=$(( i + 1 ))
        if (( i % 2 )); then f=$IN/$n x="<${#n}${n//[!a-z]/}>"; else f=$IN/D/$n/x x="<<${#n}${n//[!a-z]/}>>"; fi
        printf '%s' "$x" | cmp -s - "$f" || bad+=" [$n]"
    done
    is "$HOW: what is in the files" "$bad" ''
    i=0; while IFS= read -r x; do i=$(( i + 1 )); done < told
    if (( QUIET )); then ASKED=0; fi
    # (that of FreeBSD takes the entry `\x` for `/x`, and says so though it was not asked for)
    is "$HOW: a line per name on stdout, nothing on stderr" "$i $(grep -v 'skipping insecure entry' told.err)" "$ASKED "
}

# old: what lies outside of the room, for links to lead to
old() { mkdir "$TMP/u/out"; echo old > "$TMP/u/out/x"; }

checks() {
    local r w x m f i QUIET=0
    # (that of FreeBSD says nothing when it unpacks)
    if [[ $HOW == unzip && -z ${__TAR_UNZIP[info]} ]]; then QUIET=1; fi
    kt_test_section "018: $HOW: the round trip"
    trip
    zinit; for i in v/w/x v/w/y ./dot a//b; do ze "$i" os=3 mode=100644 d=1; done; ze e/ os=3 mode=40755; ze D/ a=16; zend > r.zip
    room; unpack r.zip; is "$HOW: folders with no entry, an empty one, ./ and //" "$R ${P_why[*]}" "0 whole whole whole whole whole "

    kt_test_section "018: $HOW: never more than asked for"
    zinit; ze d/ os=3 mode=40755; ze d/a os=3 mode=100644 d=1; ze d/p os=3 mode=10644; ze d/enc os=3 fl=1 d=aaaaaaaaaaaaa; ze d/s/ os=3 mode=40755; ze d/s/b os=3 mode=100644 d=2; ze d/up/../x os=3 d=1
    ze o/ os=3 mode=40755; ze o/p os=3 mode=10644; ze e/ os=3 mode=40755; ze i/p os=3 mode=10644; zend > r.zip
    room; unpack r.zip d e; is "$HOW: a folder with a pipe, an encrypted file, .. in it" "$R ${P_why[*]}" "0 whole whole e o b u u"
    room; unpack r.zip d/s; is "$HOW: a folder in a folder" "$R ${#P_skip[@]}" "0 whole 0"
    room; unpack r.zip o d/a; is "$HOW: a folder of which nothing is left" "$R ${P_why[*]}" "0 gone whole b o"
    room; unpack r.zip o i; is "$HOW: nothing at all" "$R" "extractJob: 1 nothing to unpack"
    zinit; ze f os=3 mode=100644 d=1; ze f/x os=3 mode=100644 d=2; ze ok os=3 mode=100644 d=3; ze d/g os=3 mode=100644 d=1; ze d/g/h/i os=3 mode=100644 d=2; zend > r.zip
    room; unpack r.zip; is "$HOW: a file that has something below it is left out" "$R ${P_why[*]}" "0 gone gone whole b b b u u"
    zinit; ze CASE os=3 mode=100644 d=one; ze case os=3 mode=100644 d=twoo; ze other os=3 mode=100644 d=x; zend > r.zip
    room; unpack r.zip CASE; is "$HOW: one of two names that differ in their letters only" "$R $(<"$IN/CASE")" "0 whole one"
    room; unpack r.zip; w="0 whole whole whole"
    if [[ -e $TMP/NAMES.ZIP ]]; then [[ $R == *alias* ]]; is "$HOW: ... both, where that is one file: not complete" "$?" 0; else is "$HOW: ... both" "$R" "$w"; fi

    kt_test_section "018: $HOW: what leads out"
    zinit; ze ok os=3 mode=100644 d=1; ze ../up os=3 d=1; ze ../../up os=3 d=1; ze /abs os=3 d=1; ze a/../../up os=3 d=1; ze a/b os=3 mode=100644 d=1; zend > r.zip
    room; call list r.zip A; S=("${!A_name[@]}"); call pick A zip S P
    call extractJob r.zip A P "$IN" "$TMP/u/w/l" W; "${W[@]}" > told 2> told.err; rm -r "$TMP/u/w/l"
    is "$HOW: \`..\` and absolute ones" "$(printf %s "${P_why[@]}" | tr -d u) $(cd u && find . ! -type d | LC_ALL=C sort | tr '\n' ' ')" " ./w/in/a/b ./w/in/ok "
    zinit; ze l os=3 mode=120777 d=../../out; ze l/x os=3 mode=100644 d=new; ze m os=3 mode=120777 d=../../out/x; ze m os=3 mode=100644 d=file; ze n os=3 mode=100644 d=1; ze n os=3 mode=120777 d=../../out/x
    ze k os=3 mode=120777 d=../../out; ze k/ os=3 mode=40755; ze k/x os=3 mode=100644 d=new; zend > r.zip
    room; old; unpack r.zip; r="$(<u/out/x) $(ls -A u/out)"
    is "$HOW: a link with something below it is left out" "${P_why[*]/n/b}" "b b u"
    is "$HOW: nothing is written through a link" "$r" "old x"
    is "$HOW: ... and no copy made of what one leads to" "$(find "$IN" -type f -exec grep -l old {} \;)" ""
    # (P made by hand, as if the rule were not there)
    room; old; P_take=(0 1 2 3 4 5 6); P_help=(); call extractJob r.zip A P "$IN" "$TMP/u/w/l" W; is "$HOW: an unsafe one by hand is refused" "$R" "2 "

    kt_test_section "018: $HOW: links"
    zinit; ze d/ os=3 mode=40755; ze d/f os=3 mode=100644 d=data; ze good os=3 mode=120777 d=d; ze goodf os=3 mode=120777 d=d/f; ze gone os=3 mode=120777 d=nothing; zend > r.zip
    if [[ $HOW == native ]]; then w=(nativestrict); else w=(); fi
    if links "$HOW: links" "${w[@]}"; then
        w=(d good goodf); if (( GONE )) || [[ $HOW == native ]]; then w+=(gone); fi
        room; unpack r.zip "${w[@]}"; is "$HOW: a link is a link" "$R $(readlink "$IN/good") $(readlink "$IN/goodf") $(cat "$IN/good/f")" "0 ${w[*]/*/whole} d d/f data"
    else room; unpack r.zip goodf d; [[ $R == [02]' '?*' whole' && $R != *' whole whole' ]]; is "$HOW: ... then it is not complete" "$?" 0; fi

    kt_test_section "018: $HOW: modes, times, owners"
    zinit; ze s os=3 mode=104755 d=1; ze g os=3 mode=102755 d=1; ze t/ os=3 mode=41777; ze h/ os=3 mode=42775; ze h/x os=3 mode=100666 d=1; ze none d=1; ze d5/ os=3 mode=40555; ze d5/a os=3 mode=100644 d=1; ze d5/s/ os=3 mode=40555
    ze d5/s/b os=3 mode=100444 d=1; ze late/a os=3 mode=100644 d=1; ze late/ os=3 mode=40555; ze late/b os=3 mode=100644 d=1; zend > r.zip
    room; unpack r.zip; is "$HOW: what is in a folder that nobody may write to" "$R" "0 whole whole whole whole whole whole whole"
    m=$(cd "$IN" && find . -exec ls -ld {} \; | cut -c1-10)
    is "$HOW: no set-uid, set-gid, sticky bit" "$(grep '[sStT]' <<< "$m")" ''
    if [[ $HOW == unzip ]] || (( WIN )); then skip "$HOW: the umask counts" "not for it, or not here"; else is "$HOW: the umask counts" "$(grep -v '^[-d][-r][-w][-x][-r]-[-x][-r]-[-x]$' <<< "$m")" ''; fi
    x=''; for f in s none h/x; do if [[ ! -r $IN/$f || $HOW != native && ! -O $IN/$f ]]; then x+=" $f"; fi; done; is "$HOW: they are the caller's, and can be read" "$x" ''
    rm -r "$IN" 2>/dev/null; if [[ -e $IN ]]; then r=chmod; else r=yes; fi
    is "$HOW: rm -r takes all of it away again: a folder that something was unpacked into is as new" "$r" yes
    if [[ $HOW != native ]]; then
        zinit; ze a os=3 d=1; zend > r.zip
        room; ( export TZ=EST5; call list r.zip A; S=(0); call pick A zip S P; call extractJob r.zip A P "$IN" "$TMP/u/w/l" W; "${W[@]}" > told )
        TZ=UTC0 touch -t 202607011659 before; TZ=UTC0 touch -t 202607011701 behind; [[ $IN/a -nt before && behind -nt $IN/a ]]; is "$HOW: a local time is one of the zone here" "$?" 0
    fi

    kt_test_section "018: $HOW: less than it says"
    zinit; ze a os=3 mode=100644 d=12345; ze b os=3 mode=100644 d=123; ze c/ os=3 mode=40755; zend > r.zip
    zinit; ze a os=3 mode=100644 d=1234; ze b/ os=3 mode=40755; zend > s.zip
    room; call list r.zip A; sel a b c; call pick A zip S P
    call extractJob s.zip A P "$IN" "$TMP/u/w/l" W; ST=0; "${W[@]}" > told 2>&1 || ST=$?; compared
    r=$R; [[ $r == *' size=1 '?*' '?* && $r != *whole* ]]; is "$HOW: another size, another kind, one that is not there" "$? $r" "0 $r"
    zinit; ze a os=3 mode=100644 d=12345 crc=7; ze b os=3 mode=100644 d=123; zend > r.zip
    room; unpack r.zip b; is "$HOW: beside a damaged file" "$R" "0 whole"
    room; unpack r.zip; is "$HOW: a damaged file: the status and stderr say so" "$(( ST > 0 )) $(grep -q CRC told.err; echo $?)" "1 0"
    # (that of FreeBSD ends there)
    if (( ! QUIET )); then is "$HOW: ... and nothing else does: by the comparison all is there" "${R#* }" "whole whole"; fi
    # (the places in it are those of the whole file, or of the zip alone: a warning of unzip's; 7-Zip takes no such one)
    for i in 10 0; do
        if [[ $i == 0 && $HOW != unzip ]]; then continue; fi
        zinit; ZO=$i; ze a os=3 mode=100644 d=12345; { printf '#!/bin/sh\n'; zend; } > r.zip
        room; unpack r.zip; r=$R; call testJob r.zip W; ST=0; "${W[@]}" > told 2>&1 || ST=$?
        if (( QUIET )); then w="$r $ST"; else w="0 whole 0"; fi
        is "$HOW: something in front of it is no error: $i" "$r $ST" "$w"
    done
    zinit; ze a os=3 mode=100644 d=1; zend > r.zip; room; call list r.zip A; S=(0); call pick A zip S P; { printf X; zend; } > s.zip
    call extractJob s.zip A P "$IN" "$TMP/u/w/l" W; is "$HOW: no zip any more" "$R" "1 not an archive that is known here"

    kt_test_section "018: $HOW: the words"
    zinit; ze a d=aa os=3 mode=100644; ze b d=bb os=3 mode=100644; zend > r.zip; mkdir -p "$TMP/x=y"; zend > "$TMP/x=y/it's [1] \$(id).zip"
    room; mkdir -p "$IN/o [1]*?'q" "$TMP/u/w/l/-l [*]" else; printf 'rest\n' > in
    call list r.zip A; sel b; call pick A zip S P
    call extractJob "x=y/it's [1] \$(id).zip" A P "$IN/o [1]*?'q" "$TMP/u/w/l/-l [*]" W; is "$HOW: folders and an archive of odd names; RESULT: how many names" "$R" "0 1"
    { ( cd else && export UNZIP=-l UNZIPOPT=-l LC_ALL=C.UTF-8; exec "${W[@]}" ) > out 2>&1; IFS= read -r x; } < in
    if (( QUIET )); then w=''; else w=b; fi
    is "$HOW: run elsewhere, options in the environment; stdin is left alone" "$(<out) $(ls -A "$IN/o [1]*?'q") $(ls -A else) $x" "$w b  rest"
    mkdir "$IN/2"; mkdir "$IN/2/x"; call extractJob r.zip A P "$IN/2/x" "$TMP/u/w/l" W; rmdir "$IN/2/x"
    r=0; ( cd else && "${W[@]}" ) > out 2>&1 || r=$?; is "$HOW: DIR is gone: nothing is unpacked elsewhere" "$(( r > 0 )) $(ls -A else)" "1 "
}
for t in 7z unzip; do if tool $t "a zip through $t"; then checks; fi; done
kt_test_log "018_ExtractZip.sh completed"
