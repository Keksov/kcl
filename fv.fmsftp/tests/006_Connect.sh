#!/usr/bin/env bash
# 006_Connect.sh - the member Connect (Ctrl+F): the line, what is refused and comes again, what is offered the next time. No
# server is asked by it. The line on a screen: 007.
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fms_testlib.sh"
fms_init "$(basename "$0" .sh)" "$@"
stubs
# con TEXT... - Connect, with these texts typed
con() { lines "$@"; obj; c Connect; fv.fm._plDo "$O.delete"; BOXES=${BOXES//Connect to \[user@\]name\[:port\]\[:\/folder\],Server:=/=}; }

kt_test_section "006: the line"
lines -; obj; c Connect; fv.fm._plDo "$O.delete"
is "its title, its label, nothing offered; Esc: nothing" "$R $BOXES" '2 Connect to [user@]name[:port][:/folder],Server:=|'
con me@host:2222:/srv; is "a server" "$R $BOXES" '0 me@host:2222:/srv =|'
con -; is "the next time: offered" "$R $BOXES" '2 =me@host:2222:/srv|'
con '  h  '; is "blanks around it" "$R" '0 h'
con ''; is "an empty line: nothing" "$R $BOXES" '2 =h|'
con '   '; is "... blanks only" "$R" 2
con 'me:S3cret@h' -; is "a password: why not, and the line again" "$R $BOXES" '2 =h|box: Cannot connect: no password here: this name is kept and shown; ssh asks for it, or takes a key|=me:S3cret@h|'
con -; is "... it is not offered the next time" "$BOXES" '=h|'
is "... and nowhere" "$(declare -p | LC_ALL=C grep S3cret | LC_ALL=C grep -vE '^declare -[-a-zA-Z]* (BASH_|_=)')" ''
con h:srv h:/50% '-oX' h:/srv; is "one fault after the other, then right" "$R $BOXES" '0 h:/srv =h|box: Cannot connect: a folder begins with a /, as in host:/srv|=h:srv|box: Cannot connect: a % in the folder is written as %25|=h:/50%|box: Cannot connect: this host name cannot be used|=-oX|'
con -; is "... the right one is offered" "$BOXES" '=h:/srv|'
is "nothing is left of these objects" "$(compgen -v | grep fmplug | grep -v '_class$'; echo "${!__TRM_FD[@]}${!FV_APP_SHELL_CLOSE[@]}")" ''
kt_test_log "006_Connect.sh completed"
