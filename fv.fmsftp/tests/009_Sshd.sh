#!/usr/bin/env bash
# 009_Sshd.sh - the plugin over a real sshd of this user's own on 127.0.0.1 (tremote/tests/trm_sshd.sh), with the ssh of this
# system, else that of Windows: a new host key, a changed one, a pass phrase, a folder, F5's Get, a connection that has died.
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fms_testlib.sh"
fms_init "$(basename "$0" .sh)" "$@"
server
stubs
fv.fm._plLoad sftp
source "$FMS_KCL/tremote/tests/trm_sshd.sh"
kt_test_section "009: a real sshd"
if real any; then
mkdir -p "$S/d/sub"; echo text > "$S/d/a b"; echo more > "$S/d/sub/b"
fp=$(sv "$KEYGEN" -l -f "$SD/hk.pub"); fp=${fp#* }; fp=${fp%% *}
ans no; opn "gate:$SD/d"; is "a new host, No: nothing is written" "$R $(<"$S/known")" '2 '
is "... its fingerprint was shown in a line of its own" "$SAYS" "ask Login at gate: gate is not known here yet. Its ED25519 key has the fingerprint"$'\n\n'"$fp"$'\n\n'"Is it the right server? After a Yes its key is kept.|"
ans yes; opn "gate:$SD/d"; is "Yes" "${R%% *}" 0; is "... ssh has written the key" "$(cut -d' ' -f1-3 "$S/known" | tr -d '\r')" "gate $(cut -d' ' -f1,2 "$S/hk.pub")"
rd "$P"; is "the folder" "$R" '0 a b sub'
NM=('a b' sub); c Count "$P" NM; is "Count" "$R" '0 2 1 0 10 0'
mkdir "$TMP/to"; WHY_=(); c Get "$P" NM "$TMP/to" WHY_; is "Get" "$R ${#WHY_[@]} $(<"$TMP/to/a b") $(<"$TMP/to/sub/b")" '0 0 text more'
ans; "__FV_FS_R_$O.Close"; rd "$P"; is "the connection has gone: made again, nobody is asked" "$R $SAYS" '0 a b sub '
cls
opn gate; is "no folder: the home folder in full" "$(x=${V#gate:/}; [[ $V == gate:/* && -n $x ]] && echo yes)" yes; cls
: > "$S/known"; knows gate hk2; cp "$S/known" "$S/k"
ans yes yes; opn "gate:$SD/d"; is "a changed key: refused, nobody is asked" "${R%%; *}|$SAYS" '1 the key of gate has changed: another server, or somebody in between|'
is "... nothing is written" "$(cmp "$S/k" "$S/known" 2>&1)" ''
: > "$S/known"; knows gate hk
key idp 'pass word 1'; cat "$S/idp.pub" > "$S/auth"; ID=idp; conf
ans '=wrong'; opn "gate:$SD/d"; has "a pass phrase, a wrong one: the reason of ssh" "$R" '1 gate has refused the login ('
ans '=pass word 1'; opn "gate:$SD/d"; is "the right one" "${R%% *}" 0
has "... the words of ssh" "$SAYS" "secret Login at gate: Enter passphrase for key '"
ans; "__FV_FS_R_$O.Close"; rd "$P"; is "... kept for the same connection" "$R $SAYS" '0 a b sub '
cls; ans no; opn "gate:$SD/d"; is "... not for the next one: Esc" "$R ${SAYS%%:*}" '2 secret Login at gate'
kept; is "nothing is left" "$R" ''
real_done
fi
kt_test_log "009_Sshd.sh completed"
