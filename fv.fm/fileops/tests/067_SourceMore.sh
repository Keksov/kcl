#!/usr/bin/env bash
# 067_SourceMore.sh - the file a plugin stands on (stage P2b), the rest of
# 061_Source.sh: the askers over the very link it was opened through, which
# links are free, the rows of awkward chains, the conflict over a read-only
# file. Every case that would touch something has its control: the same without
# the Source.

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fm_testlib.sh"
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fm_navlib.sh"
fm_init "$(basename "$0" .sh)" "$@"
fmn_init
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fm_copylib.sh"
fmc_mv
# (not fm_conflictlib.sh: its wrapper of fv.fm._ui over fmc_mv's calls itself)
pol() { cpy IT "$T" '' '' "$1"; }

TOPEN='refused: a panel has the file of that name in the target open'
ISOPEN='refused: a panel has this file open'
LEADS='refused: it leads to a file that a panel has open'
HAS='refused: it holds a file that a panel has open'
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
# hit PATH WORD — rc 0: fv.fm._srcHit refuses PATH, with WORD
hit() {
    REPLY=''
    if ! fv.fm._srcHit "$1"; then WHY="$1 not refused"; return 1; fi
    if [[ $REPLY != "$2" ]]; then WHY="$1: [$REPLY], not [$2]"; return 1; fi
}
# nohit PATH… — rc 0: none is refused
nohit() {
    local p
    for p; do
        REPLY=''
        if fv.fm._srcHit "$p"; then WHY="$p refused: $REPLY"; return 1; fi
    done
}
# dl NAME… — F8's engine on those below S
dl() {
    local -a l=()
    local x
    for x; do l+=("$S/$x"); done
    rm -f -- "$R/ee.log"
    fv.fm.delItems l || :
    EP=(${__FV_FM_EP[@]+"${__FV_FM_EP[@]}"}) EM=(${__FV_FM_EM[@]+"${__FV_FM_EM[@]}"}) ET=() CPN=()
}
# mv1 NAME… — F6's engine on those below S, into T
mv1() {
    local x
    IT=()
    for x; do IT+=("$S/$x"); done
    ENG=$MOVE; cpy IT "$T" '' '' all; ENG=$COPY
}
NOL='no links here'

kt_test_section "067: the very link the plugin was opened through"
# (ld/lk.zip -> ../real/a.zip)
via() { fx f:real/a.zip=ZIP f:real/b=B d:ld; lnk ../real/a.zip "$S/ld/lk.zip"; }
if (( LNK )); then
    via; unsrc; src t1 "$S/ld/lk.zip"; dl ld/lk.zip
    ok "delItems of it: leads, the link still there" \
        '[[ $SRC_RC == 0 && -L $S/ld/lk.zip && ${#EP[@]} == 1 ]] && em "$S/ld/lk.zip" "$LEADS" && cont "$S/real/a.zip" ZIP' "$WHY $WHY_"
    via; unsrc; dl ld/lk.zip
    ok "… without the Source: removed" 'no "$S/ld/lk.zip" && [[ ${#EP[@]} == 0 ]]'
    via; unsrc; src t1 "$S/ld/lk.zip"; mv1 ld/lk.zip
    ok "moveItems of it: leads, the link still there" \
        '[[ -L $S/ld/lk.zip && ${#EP[@]} == 1 ]] && em "$S/ld/lk.zip" "$LEADS" && no "$T/lk.zip"' "$WHY"
    via; unsrc; mv1 ld/lk.zip
    ok "… without the Source: moved" 'no "$S/ld/lk.zip" && [[ ${#EP[@]} == 0 ]]' "$WHY"
else skip "the link it was opened through" "$NOL"; fi

kt_test_section "067: which links are that link"
if (( LNK && WIN )); then
    via; unsrc; src t1 "$S/ld/LK.zip"; dl ld/lk.zip
    ok "a Source ld/LK.zip, the item lk.zip: leads" '[[ $SRC_RC == 0 && -L $S/ld/lk.zip ]] && em "$S/ld/lk.zip" "$LEADS"' "$WHY $WHY_"
    via; unsrc; dl ld/lk.zip
    ok "… without the Source: removed" 'no "$S/ld/lk.zip" && [[ ${#EP[@]} == 0 ]]'
else skip "a link named in another case" "not a Windows runtime, or $NOL"; fi
if (( LNK )); then
    two_in_one() { via; lnk ../real/a.zip "$S/ld/other"; }
    two_in_one; unsrc; src t1 "$S/ld/lk.zip"; dl ld/other ld/lk.zip
    ok "another link to the file in the same folder: free" \
        'no "$S/ld/other" && [[ -L $S/ld/lk.zip && ${#EP[@]} == 1 ]] && em "$S/ld/lk.zip" "$LEADS" && cont "$S/real/a.zip" ZIP' "$WHY ${EP[*]-}"
    two_in_one; unsrc; dl ld/other ld/lk.zip
    ok "… without the Source: both removed" 'no "$S/ld/other" && no "$S/ld/lk.zip"'
    same_name() { fx f:real/a.zip=ZIP d:d1 d:d2; lnk ../real/a.zip "$S/d1/lk"; lnk ../real/a.zip "$S/d2/lk"; }
    same_name; unsrc; src t1 "$S/d1/lk"; dl d2/lk d1/lk
    ok "a link of the same name in another folder: free" \
        'no "$S/d2/lk" && [[ -L $S/d1/lk && ${#EP[@]} == 1 ]] && em "$S/d1/lk" "$LEADS"' "$WHY ${EP[*]-}"
    same_name; unsrc; dl d2/lk d1/lk
    ok "… without the Source: both removed" 'no "$S/d1/lk" && no "$S/d2/lk"'
    # (the name is compared with case aside; where two names differ in case only,
    # -ef tells them apart)
    fx f:real/a.zip=ZIP f:real/b=B d:ld; cs "$S/ld"
    if lnk ../real/a.zip "$S/ld/lk.zip" && lnk ../real/b "$S/ld/LK.zip" 2>/dev/null && two "$S/ld"; then
        unsrc; src t1 "$S/ld/lk.zip"; dl ld/LK.zip
        ok "LK.zip beside lk.zip, to another file: free" 'no "$S/ld/LK.zip" && [[ -L $S/ld/lk.zip && ${#EP[@]} == 0 ]] && hit "$S/ld/lk.zip" leads' "$WHY ${EM[*]-}"
        unsrc; dl ld/lk.zip
        ok "… without the Source: lk.zip removed" 'no "$S/ld/lk.zip"'
    else skip "LK.zip beside lk.zip" "this file system ignores case"; fi
    WHY=''
    # (after the opening the link is made to lead to a file that then goes: -ef
    # of the link and the row no longer holds)
    via; unsrc; src t1 "$S/ld/lk.zip"
    ok "the link before it is re-pointed: leads" 'hit "$S/ld/lk.zip" leads' "$WHY"
    rm -f -- "$S/ld/lk.zip"; printf G > "$S/real/g"; lnk ../real/g "$S/ld/lk.zip"; rm -f -- "$S/real/g"
    dl ld/lk.zip
    ok "re-pointed to what is gone since: free" 'no "$S/ld/lk.zip" && [[ ${#EP[@]} == 0 ]] && cont "$S/real/a.zip" ZIP' "$WHY ${EM[*]-}"
else skip "which links" "$NOL"; fi

kt_test_section "067: the rows of awkward chains"
if (( LNK )); then
    # (real/x.zip -> ../lk/a.zip, lk -> real: lk is a folder that has a row
    # already (-ef), and a link. A native link of Cygwin's is made with the
    # target it leads to: lk is then nothing of the path)
    loopy() { fx f:real/a.zip=ZIP; lnk real "$S/lk"; lnk ../lk/a.zip "$S/real/x.zip"; }
    loopy
    if [[ $(readlink -n "$S/real/x.zip") == ../lk/a.zip ]]; then
        unsrc; src t1 "$S/real/x.zip"; dl lk
        ok "a link to a folder already named, met in a link's text: leads" \
            '[[ $SRC_RC == 0 && -L $S/lk ]] && em "$S/lk" "$LEADS"' "$WHY $WHY_"
    else skip "a link met in a link's text" "links are made with the target they lead to"; fi
    loopy; unsrc; dl lk
    ok "… without the Source: removed" 'no "$S/lk" && [[ ${#EP[@]} == 0 ]]'
    three() { fx f:real/a.zip=ZIP d:free; lnk real/a.zip "$S/c3"; lnk c3 "$S/c2"; lnk c2 "$S/c1"; }
    three; unsrc; src t1 "$S/c1"
    ok "a chain of three links: taken, every link leads, the file is open" \
        '[[ $SRC_RC == 0 ]] && hit "$S/c1" leads && hit "$S/c2" leads && hit "$S/c3" leads && hit "$S/real/a.zip" isopen && nohit "$S/free"' "$WHY $WHY_"
    dl c3 real/a.zip
    ok "… its last link and the file: refused" '[[ -L $S/c3 ]] && cont "$S/real/a.zip" ZIP && em "$S/c3" "$LEADS" && em "$S/real/a.zip" "$ISOPEN"' "$WHY"
    three; unsrc; dl c3 real/a.zip
    ok "… without the Source: removed" 'no "$S/c3" && no "$S/real/a.zip"'
    # (a link whose target ends in a line feed)
    lfname=$'z\n'
    fx d:w d:free
    if { printf Z > "$S/w/$lfname"; } 2>/dev/null && lnk "w/$lfname" "$S/lf" && [[ $S/lf -ef $S/w/$lfname ]]; then
        unsrc; src t1 "$S/lf"
        ok "a link's target ending in a line feed: the file and its folder, nothing else" \
            '[[ $SRC_RC == 0 ]] && hit "$S/w/$lfname" isopen && hit "$S/w" hasopen && nohit "$S/free"' "$WHY $WHY_"
        dl w
        ok "… F8 of its folder: it holds the file" '[[ -f $S/w/$lfname ]] && em "$S/w" "$HAS"' "$WHY"
        unsrc; dl w free
        ok "… without the Source: removed" 'no "$S/w" && no "$S/free"'
    else skip "a link's target ending in a line feed" "none can be made here"; fi
else skip "awkward chains" "$NOL"; fi

kt_test_section "067: a walk that stops"
eval "t_pa_$(declare -f tpath.physicalAncestors)"
two_obj() { fx f:one/a.zip=A f:two/deep/b.zip=B d:free; }
two_obj; unsrc
tpath.physicalAncestors() { local -n __o=$2; __o=(); RESULT=notdir; return 3; }
src t1 "$S/one/a.zip"
eval "$(declare -f t_pa_tpath.physicalAncestors | sed '1s/^t_pa_//')"
src t2 "$S/two/deep/b.zip"
# (the row '' stands before the d rows of the second object)
q=-1 d=-1
for i in "${!__FV_FM_SRP[@]}"; do
    if [[ -z ${__FV_FM_SRP[i]} ]]; then q=$i; fi
    if [[ ${__FV_FM_SRO[i]} == t2 && ${__FV_FM_SRK[i]} == d ]]; then d=$i; break; fi
done
ok "a row '' before a matching folder: it holds the file, not 'cannot tell'" \
    '(( q >= 0 && d > q )) && hit "$S/two/deep" hasopen && hit "$S/two" hasopen && hit "$S/free" mayopen' "$WHY q=$q d=$d"
dl two
ok "… F8 of that folder" 'cont "$S/two/deep/b.zip" B && em "$S/two" "$HAS"' "$WHY ${EM[*]-}"
two_obj; unsrc; dl two
ok "… without the Source: removed" 'no "$S/two" && [[ ${#EP[@]} == 0 ]]'
if (( LNK )); then
    # (p/q is named by no text: only the physical walk gives it)
    partly() { fx f:p/q/r/a.zip=ZIP; lnk p/q/r "$S/lk"; }
    partly; unsrc
    tpath.physicalAncestors() {
        t_pa_tpath.physicalAncestors "$@" || :
        local -n __o=$2
        __o=("${__o[@]:0:3}")
        RESULT=notdir
        return 3
    }
    src t1 "$S/lk/a.zip"
    eval "$(declare -f t_pa_tpath.physicalAncestors | sed '1s/^t_pa_//')"
    ok "a walk that stops half way: what was walked has its rows" '[[ $SRC_RC == 0 ]] && hit "$S/p/q" hasopen && hit "$S/p/q/r" hasopen' "$WHY $WHY_"
    dl p/q
    ok "… F8 of a folder it walked: it holds the file" 'cont "$S/p/q/r/a.zip" ZIP && em "$S/p/q" "$HAS"' "$WHY ${EM[*]-}"
    partly; unsrc; dl p/q
    ok "… without the Source: removed" 'no "$S/p/q" && [[ ${#EP[@]} == 0 ]]'
else skip "a walk that stops half way" "$NOL"; fi

kt_test_section "067: the conflict over a read-only file that is open"
ro() { fx f:a.zip=new; fxt f:a.zip=OLD; chmod 0444 "$T/a.zip"; all; }
ro
if [[ ! -w $T/a.zip ]]; then
    unsrc; src t1 "$T/a.zip"; pol all
    ok "read-only and open: the text of the open file, not of a read-only one" \
        'cont "$T/a.zip" OLD && [[ ${#EP[@]} == 1 ]] && em "$S/a.zip" "$TOPEN"' "$WHY ${EM[*]-}"
    ro; unsrc; src t1 "$T/a.zip"; UIF=1 ASK=() ANS=(1); pol all; UIF=''
    ok "… with an application: not asked about" 'cont "$T/a.zip" OLD && [[ ${#ASK[@]} == 0 ]] && em "$S/a.zip" "$TOPEN"' "$WHY ${ASK[*]-}"
    ro; unsrc; UIF=1 ASK=() ANS=(1); pol all; UIF=''
    ok "… without the Source: asked, Yes, replaced" 'cont "$T/a.zip" new && [[ ${#ASK[@]} == 1 && ${ASK[0]} == *"is read-only"* && ${#EP[@]} == 0 ]]' "$WHY ${ASK[*]-}"
else skip "a read-only open file in the target" "a read-only file is writable here (root)"; fi

fmt_assert_untouched "$TMP/canary"
chmod -R -- u+rwx "$J" 2>/dev/null
kt_test_log "067_SourceMore.sh completed"
