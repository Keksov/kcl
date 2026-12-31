#!/usr/bin/env bash
# 061_Source.sh - the file a plugin stands on (stage P2b; plan
# docs/dev/fm/plugins/PLAN.md §3.4): kfm's copy, move, rename and delete never
# replace, move or remove it, a folder that holds it, or a folder or link of
# the text of its path. The engines, without a screen: the rows are made by
# fv.fm._srcSet on a function `OBJECT.Source`, on fm_copylib.sh's fixtures.
# Every case that would touch the file has its control: the same without the
# Source. The keys of kfm: ../../tests/059_PluginSource.sh.

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fm_testlib.sh"
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fm_navlib.sh"
fm_init "$(basename "$0" .sh)" "$@"
fmn_init
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fm_copylib.sh"
fmc_mv
source "$FM_SUITE_DIR/fm_conflictlib.sh"

TOPEN='refused: a panel has the file of that name in the target open'
TLEADS='refused: what the target has under that name leads to a file that a panel has open'
ISOPEN='refused: a panel has this file open'
LEADS='refused: it leads to a file that a panel has open'
HAS='refused: it holds a file that a panel has open'
MAY='refused: kfm cannot tell whether it holds a file that a panel has open'
COPY=fv.fm.copyItems MOVE=fv.fm.moveItems

# unsrc — no row
unsrc() { __FV_FM_SRP=() __FV_FM_SRK=() __FV_FM_SRO=(); }
# src OBJECT PATH — OBJECT stands on PATH (more rows): SRC_RC, WHY_
declare -A SRCS=()
src() {
    SRCS[$1]=$2
    eval "$1.Source() { kk._return \"\${SRCS[$1]}\"; }"
    SRC_RC=0 RESULT=''
    fv.fm._srcSet "$1" || SRC_RC=$?
    WHY_=$REPLY
}
# hit PATH [WORD] — rc 0: fv.fm._srcHit refuses PATH, with WORD
hit() {
    local r=0
    REPLY=kept RESULT=res
    fv.fm._srcHit "$1" || r=$?
    HW=$REPLY HR=$RESULT
    if (( r )); then WHY="$1 not refused"; [[ $REPLY == kept && $RESULT == res ]] || WHY="$1: REPLY [$REPLY] RESULT [$RESULT]"; return 1; fi
    if [[ -n ${2-} && $REPLY != "$2" || $RESULT != res ]]; then WHY="$1: [$REPLY] RESULT [$RESULT], not [$2]"; return 1; fi
}
# nohit PATH… — rc 0: none is refused, REPLY and RESULT kept
nohit() {
    local p r
    for p; do
        REPLY=kept RESULT=res r=0
        fv.fm._srcHit "$p" || r=$?
        if (( r == 0 )); then WHY="$p refused: $REPLY"; return 1; fi
        if [[ $REPLY != kept || $RESULT != res ]]; then WHY="$p: REPLY [$REPLY] RESULT [$RESULT]"; return 1; fi
    done
}
# rows — REPLY = the number of rows, the three arrays of one length
rows() {
    REPLY=${#__FV_FM_SRP[@]}
    if (( ${#__FV_FM_SRK[@]} != REPLY || ${#__FV_FM_SRO[@]} != REPLY )); then REPLY=bad; fi
}
# inode FILE — FILE is the file that keep FILE saw
keep() { rm -f -- "$TMP/id"; ln -- "$1" "$TMP/id"; }
same_file() { [[ $1 -ef $TMP/id ]]; }
HARD=0; : > "$TMP/h1"; if ln -- "$TMP/h1" "$TMP/h2" 2>/dev/null && [[ $TMP/h2 -ef $TMP/h1 ]]; then HARD=1; fi

kt_test_section "061: the three conflicts, one on the open file"
# conf POLICY OVERWRITE-WORD — s: a.zip b c (newer), t: the same old
conf() {
    fx f:a.zip=new f:b=new f:c=new
    fxt f:a.zip=OLD f:b=old f:c=old
    touch -t 200001010101 -- "$T/a.zip" "$T/b" "$T/c"
    if (( HARD )); then keep "$T/a.zip"; fi
    all
}
# after POLICY ENG — what the run left, the open file being kept
kept() { cont "$T/a.zip" OLD && { (( ! HARD )) || same_file "$T/a.zip"; }; }
for ENG in "$COPY" "$MOVE"; do
    v=copy; if [[ $ENG == "$MOVE" ]]; then v=move; fi
    for p in all skip older each; do
        conf
        unsrc; src t1 "$T/a.zip"
        ASK=() ANS=()
        if [[ $p == each ]]; then UIF=1 ANS=(1 1); fi
        pol "$p"; UIF=''
        want=new; if [[ $p == skip ]]; then want=old; fi
        r='kept && cont "$T/b" "$want" && cont "$T/c" "$want" && [[ ${#EP[@]} == 1 ]] && em "$S/a.zip" "$TOPEN" && clean'
        if [[ $p == each ]]; then r+=' && [[ ${#ASK[@]} == 2 && ${ASK[0]} == *"(1 of 2)"* && ${ASK[1]} == *"(2 of 2)"* ]]'; fi
        if [[ $v == move ]]; then r+=' && cont "$S/a.zip" new'; fi
        ok "$v, $p: that one refused, the file as it was, the other two done" "$r" "$WHY ${ASK[*]-}"
    done
    conf; unsrc; pol all
    ok "$v, all, without the Source: replaced" 'cont "$T/a.zip" new && [[ ${#EP[@]} == 0 ]]'
done
ENG=$COPY

kt_test_section "061: merges, links in the target, rename"
deep() { fx f:m/n/a.zip=new f:m/n/b=new; fxt f:m/n/a.zip=OLD f:m/n/b=old; all; }
deep; unsrc; src t1 "$T/m/n/a.zip"; pol all
ok "through a merge, two folders deep: refused, the other one replaced" \
    'cont "$T/m/n/a.zip" OLD && cont "$T/m/n/b" new && em "$S/m" "$TOPEN" && clean' "$WHY"
deep; unsrc; pol all
ok "… without the Source: replaced" 'cont "$T/m/n/a.zip" new && [[ ${#EP[@]} == 0 ]]'
if (( LNK )); then
    fx f:a.zip=new; fxt f:a.zip=OLD; lnk "$T" "$J/tl"; all
    unsrc; src t1 "$T/a.zip"; cpy IT "$J/tl" '' '' all
    ok "through a target folder that is a link: refused" 'cont "$T/a.zip" OLD && em "$S/a.zip" "$TOPEN"' "$WHY"
    fx f:a.zip=new; fxt f:a.zip=OLD; lnk "$T" "$J/tl"; all
    unsrc; cpy IT "$J/tl" '' '' all
    ok "… without the Source: replaced" 'cont "$T/a.zip" new && [[ ${#EP[@]} == 0 ]]'
    fx f:a.zip=new; mkdir "$J/keep"; printf ORIG > "$J/keep/a.zip"; lnk "$J/keep/a.zip" "$T/a.zip"; all
    unsrc; src t1 "$J/keep/a.zip"; pol all
    ok "onto a link to the file that is not on the way: the link replaced, the file as it was" \
        '[[ ${#EP[@]} == 0 && ! -L $T/a.zip ]] && cont "$T/a.zip" new && cont "$J/keep/a.zip" ORIG' "$WHY"
    fx f:a.zip=new; mkdir "$J/keep"; printf ORIG > "$J/keep/a.zip"; lnk "$J/keep/a.zip" "$T/a.zip"; all
    unsrc; src t1 "$T/a.zip"; pol all
    ok "onto the link it was opened through: refused" '[[ -L $T/a.zip ]] && cont "$J/keep/a.zip" ORIG && em "$S/a.zip" "$TLEADS"' "$WHY"
    # (opened through one link: another link to the same file is nothing of its path)
    fx f:a.zip=new; mkdir "$J/keep"; printf ORIG > "$J/keep/a.zip"; lnk "$J/keep/a.zip" "$T/a.zip"; lnk "$J/keep/a.zip" "$J/keep/other"; all
    unsrc; src t1 "$J/keep/other"; pol all
    ok "opened through another link: this one replaced" '[[ ${#EP[@]} == 0 && ! -L $T/a.zip ]] && cont "$T/a.zip" new' "$WHY"
    unsrc; rm -rf -- "$J/keep"
else skip "links in the target" "no links here"; fi
ren() { fx f:x=x; fxt f:a.zip=OLD f:b.zip=NEW; IT=("$T/b.zip"); }
for x in '' 1; do
    ren; unsrc; src t1 "$T/a.zip"; XDEV=$x
    cpy IT "$T" a.zip '' all; ENG=$MOVE; cpy IT "$T" a.zip '' all; ENG=$COPY
    way=rename; if [[ -n $x ]]; then way='the copy way'; fi
    ok "a move onto the open file under its name ($way): refused, both kept" \
        'cont "$T/a.zip" OLD && cont "$T/b.zip" NEW && em "$T/b.zip" "$TOPEN"' "$WHY"
    ren; unsrc; ENG=$MOVE; cpy IT "$T" a.zip '' all; ENG=$COPY
    ok "… ($way) without the Source: replaced" 'cont "$T/a.zip" NEW && no "$T/b.zip" && [[ ${#EP[@]} == 0 ]]' "$WHY"
done
XDEV=''

kt_test_section "061: Retry"
conf; unsrc; src t1 "$T/a.zip"
ENG=$COPY EERETRY=: UIF=1 ASK=() ANS=(1); pol all; UIF=''
ok "Retry of a copy: refused again, nothing asked" \
    'kept && [[ ${#EP1[@]} == 1 && ${#EP[@]} == 1 && ${#ASK[@]} == 0 ]] && em "$S/a.zip" "$TOPEN"' "$WHY ${ASK[*]-}"
fx f:a.zip=ZIP; unsrc; src t1 "$S/a.zip"; all
ENG=$MOVE EERETRY=:; cpy IT "$T"; ENG=$COPY
ok "Retry of a move of the file: listed again, never run" \
    'cont "$S/a.zip" ZIP && no "$T/a.zip" && [[ ${#EP1[@]} == 1 && ${#EP[@]} == 1 && " $EHE " == *" $S/a.zip x $ISOPEN "* ]] && em "$S/a.zip" "$ISOPEN"' "$WHY"

kt_test_section "061: moves"
mv1() { ENG=$MOVE; cpy IT "$T" "${1-}" '' all; ENG=$COPY; }
tree() { fx f:p/q/r/a.zip=ZIP f:beside/b=B f:o=O; }
for c in "p/q/r/a.zip:$ISOPEN" "p/q/r:$HAS" "p:$HAS"; do
    item=${c%%:*} why=${c#*:}
    tree; unsrc; src t1 "$S/p/q/r/a.zip"; IT=("$S/$item"); mv1
    ok "move of $item: refused" 'cont "$S/p/q/r/a.zip" ZIP && em "$S/$item" "$why" && fmt__ls "$T" && (( ${#FMT__HAVE[@]} == 0 ))' "$WHY"
    tree; unsrc; IT=("$S/$item"); mv1
    ok "… without the Source: moved" 'no "$S/$item" && [[ ${#EP[@]} == 0 ]]' "$WHY"
done
tree; unsrc; src t1 "$S/p/q/r/a.zip"; IT=("$S/beside"); mv1
ok "a folder beside it: moved" 'no "$S/beside" && cont "$T/beside/b" B && [[ ${#EP[@]} == 0 ]]' "$WHY"
fx f:a.zip=ZIP; unsrc; src t1 "$S/a.zip"; IT=("$S/a.zip"); mv1 new
ok "with a new name: refused" 'cont "$S/a.zip" ZIP && no "$T/new" && em "$S/a.zip" "$ISOPEN"' "$WHY"
fx f:a.zip=ZIP; unsrc; src t1 "$S/a.zip"; IT=("$S/a.zip"); ENG=$MOVE; cpy IT "$S" A.zip '' ''; ENG=$COPY
ok "only the case of its name: refused" 'fmt__ls "$S" && [[ -n ${FMT__HAVE["a.zip"]+x} ]] && em "$S/a.zip" "$ISOPEN"' "$WHY ${!FMT__HAVE[*]}"
fx f:a.zip=ZIP; unsrc; IT=("$S/a.zip"); ENG=$MOVE; cpy IT "$S" A.zip '' ''; ENG=$COPY
ok "… without the Source: renamed" 'fmt__ls "$S" && [[ -n ${FMT__HAVE["A.zip"]+x} && ${#EP[@]} == 0 ]]' "$WHY ${!FMT__HAVE[*]}"
if (( LNK )); then
    # (opened through a link in ld, to the file in real)
    via() { fx f:real/a.zip=ZIP d:ld; lnk ../real/a.zip "$S/ld/lk.zip"; }
    for item in ld real; do
        via; unsrc; src t1 "$S/ld/lk.zip"; IT=("$S/$item"); mv1
        ok "move of the folder that holds $item (the link it was opened through, its file): refused" \
            'cont "$S/real/a.zip" ZIP && [[ -L $S/ld/lk.zip ]] && em "$S/$item" "$HAS"' "$WHY"
    done
    via; unsrc; src t1 "$S/ld/lk.zip"
    ok "… the link itself leads to it, the file is open, both folders hold it" \
        'hit "$S/ld/lk.zip" leads && hit "$S/real/a.zip" isopen && hit "$S/ld" hasopen && hit "$S/real" hasopen'
    # (a folder of the link's target that no text names: the physical folders)
    fx f:p/q/r/a.zip=ZIP; lnk "$S/p/q/r" "$S/lk"; unsrc; src t1 "$S/lk/a.zip"
    ok "a folder above the folder a link in the path leads to: protected" 'hit "$S/p" hasopen && hit "$S/p/q" hasopen'
    ok "… the link in the path is one of the text's folders: it leads" 'hit "$S/lk" leads'
else skip "moves through links" "no links here"; fi

kt_test_section "061: deletes"
dl() {
    local -a l=()
    local x
    for x; do l+=("$S/$x"); done
    cpy_del l
}
cpy_del() {
    rm -f -- "$R/ee.log"
    fv.fm.delItems "$1" || :
    EP=(${__FV_FM_EP[@]+"${__FV_FM_EP[@]}"}) EM=(${__FV_FM_EM[@]+"${__FV_FM_EM[@]}"}) ET=() CPN=()
}
dtree() {
    fx f:a.zip=ZIP f:p/q/r/b.zip=B d:empty f:beside=C d:ld
    if (( HARD )); then ln -- "$S/a.zip" "$S/hard"; fi
    if (( LNK )); then lnk ../p/q/r/b.zip "$S/ld/lk.zip"; lnk a.zip "$S/latest"; lnk p "$S/lp"; lnk / "$S/root"; fi
}
items=(a.zip p/q/r p ld empty)
dtree; unsrc; src t1 "$S/a.zip"; src t2 "$S/p/q/r/b.zip"
if (( LNK )); then src t3 "$S/ld/lk.zip"; fi
if (( HARD )); then items+=(hard); fi
if (( LNK )); then items+=(latest lp root); fi
dl "${items[@]}"
ok "F8's engine: the file, the folders above it, the folder of its link: refused; an empty folder gone" \
    'cont "$S/a.zip" ZIP && cont "$S/p/q/r/b.zip" B && em "$S/a.zip" "$ISOPEN" && em "$S/p" "$HAS" && em "$S/p/q/r" "$HAS" && no "$S/empty" && { (( ! LNK )) || { [[ -L $S/ld/lk.zip ]] && em "$S/ld" "$HAS"; }; }' "$WHY ${EP[*]-}"
if (( HARD )); then ok "a second hard link: refused" 'cont "$S/hard" ZIP && em "$S/hard" "$ISOPEN"' "$WHY"; else skip "a second hard link" "no hard links here"; fi
if (( LNK )); then
    ok "links elsewhere, to the file, to a folder above it, to /: gone, the file as it was" \
        'no "$S/latest" && no "$S/lp" && no "$S/root" && cont "$S/a.zip" ZIP && cont "$S/p/q/r/b.zip" B' "$WHY ${EP[*]-}"
else skip "links elsewhere" "no links here"; fi
dtree; unsrc; items=(a.zip p ld empty)
if (( HARD )); then items+=(hard); fi
dl "${items[@]}"
ok "… without the Source: all gone" 'no "$S/a.zip" && no "$S/p" && no "$S/ld" && no "$S/hard" && [[ ${#EP[@]} == 0 ]]' "$WHY ${EP[*]-}"
dtree; unsrc; src t1 "$S/a.zip"; __FV_FM_EH=(); dl a.zip
fv.fm._eretry || :
EP=(${__FV_FM_EP[@]+"${__FV_FM_EP[@]}"}) EM=(${__FV_FM_EM[@]+"${__FV_FM_EM[@]}"})
ok "… Retry of a delete: refused again" 'cont "$S/a.zip" ZIP && em "$S/a.zip" "$ISOPEN"' "$WHY"

kt_test_section "061: the path as the system takes it"
if (( LNK )); then
    fx d:a d:real/q f:real/y/z.zip=Z f:a/y/z.zip=OTHER
    lnk ../real/q "$S/a/l"
    if [[ $S/a/l/../y/z.zip -ef $S/real/y/z.zip ]]; then
        unsrc; src t1 "$S/a/l/../y/z.zip"
        ok "a/l/../y/z.zip, l a link: the real file and its folder, not a/y/z.zip" \
            '[[ $SRC_RC == 0 ]] && hit "$S/real/y/z.zip" isopen && hit "$S/real/y" hasopen && hit "$S/real" hasopen && nohit "$S/a/y/z.zip" "$S/a/y"' "$WHY"
    else skip "a/l/.." "this host takes .. by the text"; fi
    probe() {
        local i l
        for l in ld c2 c1; do WHY+=" $l->[$(readlink -n "$S/$l")]"; done
        for i in "${!__FV_FM_SRP[@]}"; do WHY+=" {${__FV_FM_SRK[i]} ${__FV_FM_SRP[i]#"$S"} $([[ -L ${__FV_FM_SRP[i]} ]] && echo L) $([[ ${__FV_FM_SRP[i]} -ef $S/p/o.zip ]] && echo =)}"; done
        [[ $S/ld/../o.zip -ef $S/p/o.zip ]] && WHY+=' ld/..:phys' || WHY+=' ld/..:text'
        WHY+=" LKV $LKV $(uname -r)"
    }
    # (c1 -> c2 -> ld/../o.zip, ld -> p/q: physically p/o.zip)
    fx d:p/q f:p/o.zip=O d:x f:o.zip=WRONG
    lnk p/q "$S/ld"; lnk ld/../o.zip "$S/c2"; lnk c2 "$S/c1"
    if [[ $S/c1 -ef $S/p/o.zip ]]; then
        unsrc; src t1 "$S/c1"
        ok "a chain of two links, a relative target with .. after a link: each link leads, the file and its folders" \
            '[[ $SRC_RC == 0 ]] && hit "$S/c1" leads && hit "$S/c2" leads && hit "$S/ld" leads && hit "$S/p/o.zip" isopen && hit "$S/p" hasopen && hit "$S/p/q" hasopen && nohit "$S/x" "$S/o.zip" || { probe; false; }' "$WHY"
    else skip "a chain with .." "this host takes .. by the text"; fi
else skip "paths through links" "no links here"; fi

kt_test_section "061: names, spellings, what is no file"
# (a line feed, a blank, * and [ in a name, where the host can make them)
for n in $'nl\n' ' sp ' 'st*r' 'br[1]'; do
    fx d:w; d=$S/w/'d[x] *'
    if ! { mkdir -- "$d" && printf Z > "$d/$n" && printf o > "$S/w/other"; } 2>/dev/null || ! [[ -f $d/$n ]]; then
        skip "a name like $(printf '%q' "$n")" "this file system"; continue
    fi
    unsrc; src t1 "$d/$n"
    ok "a name $(printf '%q' "$n"): the file and its folders, nothing beside" \
        '[[ $SRC_RC == 0 ]] && hit "$d/$n" isopen && hit "$d" hasopen && hit "$S/w" hasopen && nohit "$S/w/other" "$S/w/nothing"' "$WHY"
done
if (( LNK )); then
    fx f:a=A
    if (( DANG )); then
        lnk loop2 "$S/loop1"; lnk loop1 "$S/loop2"; lnk nowhere "$S/dead"
        for x in loop1 dead; do
            unsrc; src t1 "$S/$x"; rows
            ok "a $x link: not taken, no row" '[[ $SRC_RC == 1 && $WHY_ == "its file is not there" && $REPLY == 0 ]]' "$WHY_"
        done
    else skip "a loop, a link to nothing" "none can be made here"; fi
    # (a readlink that answers nothing; one that answers another file)
    lnk a "$S/la"; mkdir "$TMP/rl"; printf OTHER > "$TMP/rl/other"
    printf '#!%s\nexit 1\n' "$BASH" > "$TMP/rl/readlink"; chmod +x "$TMP/rl/readlink"
    OP=$PATH; PATH=$TMP/rl:$PATH; hash -r
    unsrc; src t1 "$S/la"; rows
    PATH=$OP; hash -r
    ok "a link that cannot be read: not taken" '[[ $SRC_RC == 1 && $WHY_ == "its file is not there" && $REPLY == 0 ]]' "$WHY_"
    printf '#!%s\nif [[ ${!#} == */la ]]; then printf %%s %q; else exit 1; fi\n' "$BASH" "$TMP/rl/other" > "$TMP/rl/readlink"
    PATH=$TMP/rl:$PATH; hash -r
    unsrc; src t1 "$S/la"
    PATH=$OP; hash -r
    ok "a name of the chain that is not the file: no rows of its own, a row ''" \
        'hit "$S/a" isopen && nohit "$TMP/rl/other" && hit "$TMP/cwd" mayopen' "$WHY"
fi
if (( WIN )); then
    fx f:d/a.zip=Z; unsrc; src t1 "$(cygpath -m "$S/d/a.zip")"
    ok "a Source by C:/…, the items /c/…: protected" '[[ $SRC_RC == 0 ]] && hit "$S/d/a.zip" isopen && hit "$S/d" hasopen' "$WHY_"
fi

kt_test_section "061: the rows of a file in a root"
eval "t_pa_$(declare -f tpath.physicalAncestors)"
tpath.physicalAncestors() { printf '[%s]' "$1" >> "$TMP/pa"; if [[ $1 == //* ]]; then local -n __o=$2; __o=(); RESULT=notdir; return 3; fi; t_pa_tpath.physicalAncestors "$@"; }
# roots PATH… — the rows of PATH as if it were a file: no row is a root, or //host
roots() {
    local p r x bad=''
    local -a dr=()
    # (a physical folder is spelled by `..`: a root is told by -ef)
    tpath.driveRoots dr
    if (( ! WIN )); then dr=(/); fi
    rm -f -- "$TMP/pa"
    for p; do
        unsrc
        fv.fm._srcFile t1 "$p"
        for r in "${__FV_FM_SRP[@]}"; do
            if [[ $r == / || $r == [A-Za-z]: || $r == [A-Za-z]:/ || $r == //host || $r == //host/share ]]; then bad+=" $p:[$r]"; fi
            for x in ${dr[@]+"${dr[@]}"}; do if [[ -n $r && $r -ef $x ]]; then bad+=" $p:[$r is $x]"; fi; done
        done
        if [[ ${__FV_FM_SRP[0]} != "$p" ]]; then bad+=" $p: first [${__FV_FM_SRP[0]-}]"; fi
    done
    local pa=''
    { IFS= read -r -d '' pa < "$TMP/pa" || :; } 2>/dev/null
    WHY="$bad called $pa"
    [[ -z $bad && $pa != *'[]'* && -n $pa ]]
}
ok "/a.zip: no root among the rows, physicalAncestors never of ''" 'roots /a.zip' "$WHY"
if (( WIN )); then ok "C:/a.zip, //host/share/a.zip: the same" 'roots C:/a.zip //host/share/a.zip' "$WHY"; fi
tpath.physicalAncestors() { t_pa_tpath.physicalAncestors "$@"; }

kt_test_section "061: the physical folders not known"
fx f:d/a.zip=Z d:other f:other/x=X f:file=F
tpath.physicalAncestors() { local -n __o=$2; __o=(); RESULT=deep; return 3; }
unsrc; src t1 "$S/d/a.zip"
tpath.physicalAncestors() { t_pa_tpath.physicalAncestors "$@"; }
ok "physicalAncestors not at the end: every real folder may hold it, a file beside does not" \
    'hit "$S/other" mayopen && hit "$S/d" hasopen && nohit "$S/file" "$S/other/x" && hit "$S/d/a.zip" isopen' "$WHY"
dl other file
ok "… F8: the folder refused, the file beside gone" 'cont "$S/other/x" X && no "$S/file" && em "$S/other" "$MAY"' "$WHY ${EM[*]-}"
IT=("$S/other"); ENG=$MOVE; cpy IT "$T"; ENG=$COPY
ok "… a move: the same" 'cont "$S/other/x" X && em "$S/other" "$MAY"' "$WHY ${EM[*]-}"

kt_test_section "061: objects"
fx f:d1/a.zip=A f:d2/b.zip=B
unsrc; src t1 "$S/d1/a.zip"; src t2 "$S/d2/b.zip"; src t3 "$S/d1/a.zip"
fv.fm._srcDrop t1; rows; n=$REPLY
ok "two objects on one file, one dropped: the other's rows stay" \
    '[[ $n != bad ]] && hit "$S/d1/a.zip" isopen && hit "$S/d2/b.zip" isopen && hit "$S/d1" hasopen && [[ " ${__FV_FM_SRO[*]} " != *" t1 "* ]]' "$WHY"
fv.fm._srcDrop t3
ok "… both dropped: its file is free, the third's not" 'nohit "$S/d1/a.zip" "$S/d1" && hit "$S/d2/b.zip" isopen' "$WHY"
fv.fm._srcDrop t2; rows
ok "… all dropped: no row" '[[ $REPLY == 0 ]]'
unsrc; src t1 ''; rows
ok "'' from Source: rc 0, no row" '[[ $SRC_RC == 0 && $REPLY == 0 ]]'
fx f:a=A
for x in "relative/a:it does not name its file by a full path" "$S:its file is not there" "$S/none:its file is not there"; do
    unsrc; src t1 "${x%%:*}"; rows
    if [[ ${x%%:*} == [A-Za-z] ]]; then continue; fi
    ok "Source ${x%%:*}: not taken, no row" '[[ $SRC_RC == 1 && $WHY_ == "${x#*:}" && $REPLY == 0 ]]' "$WHY_"
done

kt_test_section "061: no rows, one command"
unsrc
exec 7> "$TMP/x"
BASH_XTRACEFD=7
r=0
set -x
fv.fm._srcHit "$S/a" || r=$?
set +x
unset BASH_XTRACEFD
mapfile -t tr < "$TMP/x"
ok "_srcHit without rows: one test" '[[ $r == 1 && ${#tr[@]} == 4 && ${tr[1]} == *"(("* ]]' "$r ${tr[*]}"

fmt_assert_untouched "$TMP/canary"
chmod -R -- u+rwx "$J" 2>/dev/null
kt_test_log "061_Source.sh completed"
