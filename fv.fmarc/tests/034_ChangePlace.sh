#!/usr/bin/env bash
# 034_ChangePlace.sh - which file a change takes the place of: a link, a file of two names, one that may not be
# written, the jail; the rights, the group and the ACL stay, and where kfm cannot keep them it refuses. The rename
# that fails: 033_ChangeFault.sh.
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fma_testlib.sh"
fma_init "$(basename "$0" .sh)" "$@"
source "$FM_SUITE_DIR/fma_getlib.sh"
obj
source "$FM_SUITE_DIR/fma_chglib.sh"
HAVE=1; if ! one_; then HAVE=0; : > "$X"; fi

kt_test_section "034: which file"
if (( ! HAVE )); then skip "which file" "no tool that changes an archive"; else
mkdir "$TMP/l" "$TMP/h" "$TMP/b"
if lns "$X" "$TMP/l/l.$K"; then
    at_ "$TMP/l/l.$K"; rm_ keep; r=$R; at_ "$X"
    w=0; if [[ -L $TMP/l/l.$K && $TMP/l/l.$K -ef $X ]]; then w=1; fi
    is "a link stays one, its file is changed" "$r|$R|$w|$(ls -A "$TMP/l")" "0 +3|0 \$(echo x) %41x a b docs|1|l.$K"
else skip "a link" "none can be made here"; fi
cp "$X" "$TMP/h/x.$K"
if ln "$TMP/h/x.$K" "$TMP/h/y.$K" 2>/dev/null && [[ $TMP/h/x.$K -ef $TMP/h/y.$K ]]; then
    at_ "$TMP/h/x.$K"; keep_ "$TMP/h/x.$K"; rm_ docs; kept "two names" '1 it has 2 names (hard links): a change would part them'
else skip "two names" "no hard links here"; fi
at_ "$X"; keep_ "$X"
export KFM_JAIL=$TMP/b; rm_ docs; unset KFM_JAIL; kept "outside the jail" '1 it is outside the jail (KFM_JAIL)'
chmod a-w "$X"; rd "$P" fresh; keep_ "$X"
if [[ -w $X ]]; then skip "write-protected" "nothing is, for root"; else rm_ docs; kept "write-protected" '1 it is write-protected'; fi
chmod u+w "$X"; rd "$P" fresh; keep_ "$X"
chmod a-w "$A"
if [[ -w $A ]]; then skip "its folder" "it can be written all the same"; else rm_ docs; kept "its folder is write-protected" '1 its folder cannot be written'; fi
chmod u+w "$A"
fi

kt_test_section "034: rights as Windows lists them"
# (a list of the test's own in the place of that of icacls: no rights are changed)
if (( ! WIN )); then skip "rights of Windows" "no Windows"; else
    mkdir -p "$TMP/sys/System32"
    printf '#!%s\ncat "%s"\n' "$BASH" "$TMP/list" > "$TMP/sys/System32/icacls.exe"
    chmod +x "$TMP/sys/System32/icacls.exe"
    OWN_ROOT=${SYSTEMROOT-}
    fo() { printf '%b' "$1" > "$TMP/list"; SYSTEMROOT=$TMP/sys; R=0; if fv.fmarc._do _foreign "$X"; then R="1 $REPLY"; fi; SYSTEMROOT=$OWN_ROOT; }
    Y='1 it has Windows rights of its own, which a change would lose' E='\r\n\r\nSuccessfully processed 1 files\r\n'
    I='C:\\\\a\\\\x.tar NT AUTHORITY\\\\SYSTEM:(I)(F)\r\n      PC\\\\me:(I)(RX,W)'
    fo "$I$E"; is "all of them inherited" "$R" 0
    fo "$I\\r\\n      Everyone:(R)$E"; is "one of its own" "$R" "$Y"
    fo "$I\\r\\n      PC\\\\\\\\you:(DENY)(W)$E"; is "one that denies" "$R" "$Y"
    fo "C:\\\\\\\\a\\\\\\\\x.tar$E"; is "none at all" "$R" "$Y"
    if (( HAVE )) && fv.fmarc._modeless "$X"; then
        fo "$I\\r\\n      Everyone:(R)$E"
        rd "$P" fresh; keep_ "$X"; SYSTEMROOT=$TMP/sys; rm_ docs; SYSTEMROOT=$OWN_ROOT; kept "one of its own: nothing is changed" "$Y"
    fi
    fo ''; is "nothing said" "$R" '1 its Windows rights cannot be read'
    SYSTEMROOT=$TMP/b; fv.fmarc._do _foreign "$X"; R=$? r=$REPLY; SYSTEMROOT=$OWN_ROOT
    is "no icacls" "$R $r" '0 its Windows rights cannot be read'
fi

kt_test_section "034: its rights"
look() { local a; a=$(command ls -ldn -- "$X"); a=(${a}); LOOK="${a[0]} ${a[2]} ${a[3]}"; }
if (( ! HAVE )); then skip "its rights" "no tool that changes an archive"
elif fv.fmarc._modeless "$X"; then
    for n in "mode 640" "... without a cp of GNU" "an ACL" "... without a cp of GNU"; do skip "$n" "the runtime shows no rights here"; done
else
    chmod 640 "$X"
    for g in "${GROUPS[@]}"; do
        look
        if [[ $g != "${LOOK##* }" ]] && chgrp "$g" "$X" 2>/dev/null; then break; fi
    done
    look; w=$LOOK MADE=''
    AT=1 DO='set +f; MADE=$(command ls -ld "$A"/.k*-job-*); MADE=${MADE:0:10}; set -f'
    rd "$P" fresh; rm_ docs; AT=0; look
    is "mode 640 and the group stay, and nobody else can read it while it is made" "$R|$LOOK|$MADE" "0 +3|$w|drwx------"
    # (a cp that does not know the option)
    mkdir "$TMP/bin"
    printf '#!%s\nif [[ $1 == --attr* ]]; then exit 1; fi\nexec "%s" "$@"\n' "$BASH" "$(type -P cp)" > "$TMP/bin/cp"
    chmod +x "$TMP/bin/cp"
    OWN_PATH=$PATH
    PATH=$TMP/bin:$PATH; hash -r
    rd "$P"
    # (on Cygwin each file has an ACL by its folder)
    acl=''
    if [[ $w == *+* ]]; then skip "... without a cp of GNU" "every file has an ACL here"; acl=1
    else md_ new; look; is "... without a cp of GNU" "$R|$LOOK" "0 +4|$w"; fi
    if [[ -z $acl ]] && type -P setfacl >/dev/null; then
        for g in u:0:r u:18:r "g:${GROUPS[0]}:r"; do
            setfacl -m "$g" "$X" 2>/dev/null || continue
            n=$(command ls -ld "$X")
            if [[ ${n:10:1} == + ]]; then acl=1; break; fi
        done
    fi
    if [[ -z $acl ]]; then
        skip "an ACL, without a cp of GNU" "none can be given here"; skip "an ACL" "none can be given here"
    else
        rd "$P" fresh; keep_ "$X"; w=$(getfacl -- "$X" 2>/dev/null)
        rm_ 'a b'; kept "an ACL, without a cp of GNU: refused" '1 *'
        PATH=$OWN_PATH; hash -r
        rd "$P"; rm_ 'a b'
        if [[ $R == 0* ]]; then is "an ACL stays" "$(getfacl -- "$X" 2>/dev/null)" "$w"
        else kept "an ACL that this cp cannot keep: refused" '1 *'; fi
    fi
fi
kt_test_log "034_ChangePlace.sh completed"
