#!/usr/bin/env bash
# 002_Places.sh - the text of a place (PLAN 3.4), without a server: what is typed and what becomes of it, what is refused and
# with which words, the bytes that are written as %XX, and back.
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fms_testlib.sh"
fms_init "$(basename "$0" .sh)" "$@"
fv.fm._plLoad sftp

# full DATA - R = the place that Open would make of it (`HOME` for a folder that is not given), or `1 REASON`
full() {
    local __fs_s __fs_p __fs_r='' __fs_c=tr_ RESULT=''
    if ! fv.fmsftp._c _parts "$1"; then R="1 $REPLY"; return; fi
    if ! fv.fmsftp._do _server "$__fs_s"; then R="1 $__fs_r"; return; fi
    tr_.delete
    if [[ -z $__fs_p ]]; then R=$__fs_s:HOME; return; fi
    fv.fmsftp._c _place "$__fs_s" "$__fs_p"
    R=$REPLY
}
# all WANT - what full makes of the lines of stdin, a line each
all() {
    local l out=''
    while IFS= read -r l; do full "$l"; out+="$l => $R"$'\n'; done
    REPLY=$out
}

kt_test_section "002: what is typed"
T=$(cat <<'E'
me@host => me@host:HOME
host => host:HOME
host:/srv => host:/srv
me@host:/ => me@host:/
me@host:2222:/srv => me@host:2222:/srv
me@host:02222:/srv => me@host:2222:/srv
me@host:22 => me@host:22:HOME
[::1]:/srv => [::1]:/srv
me@[fe80::1]:22:/srv => me@[fe80::1]:22:/srv
me@corp@host:/srv => me@corp@host:/srv
host:/a/b/ => host:/a/b
host://a///b// => host:/a/b
host:/a b/c:/d@e => host:/a b/c:/d@e
host:/~x/... => host:/~x/...
host:/a%25b%0Ac => host:/a%25b%0Ac
host:/a%41 => host:/aA
host:/$(x)`x`'"*?[a] => host:/$(x)`x`'"*?[a]
E
)
all < <(sed 's/ => .*//' <<< "$T"); is "the full form" "$REPLY" "$T"$'\n'
T=$(cat <<'E'
 => 1 this host name cannot be used
me:pw@host => 1 no password here: this name is kept and shown; ssh asks for it, or takes a key
me:pw@host:/srv => 1 no password here: this name is kept and shown; ssh asks for it, or takes a key
me:pw@host:srv => 1 no password here: this name is kept and shown; ssh asks for it, or takes a key
-oProxyCommand=x => 1 this host name cannot be used
me@-oProxyCommand=x:/srv => 1 this host name cannot be used
-lroot@host => 1 this user name cannot be used
me@host;x => 1 this host name cannot be used
a b@host => 1 this user name cannot be used
@host => 1 this user name cannot be used
me@ => 1 this host name cannot be used
host: => 1 the port is a number from 1 to 65535
host:0:/srv => 1 the port is a number from 1 to 65535
host:65536 => 1 the port is a number from 1 to 65535
::1 => 1 an address with colons goes into brackets: [::1]
fe80::ab => 1 an address with colons goes into brackets: [::1]
[host]:/srv => 1 no address in the brackets
//me@host/srv => 1 it is written as [USER@]HOST[:PORT][:/FOLDER], without //
host:srv => 1 a folder begins with a /, as in host:/srv
host:srv/x => 1 a folder begins with a /, as in host:/srv
host:2222:srv => 1 a folder begins with a /, as in host:/srv
[::1]:srv => 1 a folder begins with a /, as in host:/srv
host:~ => 1 ~ is not known here: a folder is written in full, and the home folder is the one without any
me@host:~/x => 1 ~ is not known here: a folder is written in full, and the home folder is the one without any
host:/50% => 1 a % in the folder is written as %25
host:/a%0a => 1 a % in the folder is written as %25
host:/a%00 => 1 a % in the folder is written as %25
host:/a/../b => 1 the folder is written in full, without . and ..
host:/a/. => 1 the folder is written in full, without . and ..
host:/a/%2E%2E => 1 the folder is written in full, without . and ..
E
)
all < <(sed 's/ => .*//' <<< "$T"); is "what is refused, and why" "$REPLY" "$T"$'\n'
for x in $'host:/a\nb' $'host\t:/a' $'ho\177st'; do full "$x"; is "a control character: ${x@Q}" "$R" '1 a control character is written with a %, as %0A'; done
out=''
for x in 'me:S3cret@host' 'me:S3@cret@host:/x' 'me:S3cret@host:cret' '//me:S3cret@host/x' $'me:S3cret@host\n'; do full "$x"; if [[ $R != 1\ * || $R == *S3* || $R == *cret* ]]; then out+="$x "; fi; done
is "no reason shows a password" "$out" ''

kt_test_section "002: the bytes"
# hx TEXT - REPLY = its bytes as \xXX (printf %q goes by the locale)
enc() { fv.fmsftp._c _enc "$@"; }
T=''; for (( i = 1; i < 256; i++ )); do printf -v x '\\x%02x' "$i"; printf -v x "$x"; T+=$x; done
enc "$T"; e=$REPLY
is "each byte by itself: what stays" "${e//%[0123456789ABCDEF][0123456789ABCDEF]/}" ' !"#$&'\''()*+,-./0123456789:;<=>?@ABCDEFGHIJKLMNOPQRSTUVWXYZ[\]^_`abcdefghijklmnopqrstuvwxyz{|}~'
is "... how many are %XX" "$(( ${#e} - 94 ))" "$(( 3 * (255 - 94) ))"
fv.fmsftp._c _dec "$e"; if [ "$REPLY" = "$T" ]; then r=yes; else r=no; fi; is "... and back" "$r" yes
enc '%41%' show; is "the title has a % as it is" "$REPLY" '%41%'
u=$'Z\303\274rich \342\202\254 \360\237\230\200 \355\237\277 \356\200\200 \364\217\277\277 \340\240\200 \360\220\200\200'
enc "/$u"; if [ "$REPLY" = "/$u" ]; then r=yes; else r=$REPLY; fi; is "UTF-8 of two, three and four bytes stays" "$r" yes
enc $'\300\257 \340\237\277 \355\240\200 \360\217\277\277 \364\220\200\200 \365\200\200\200 \302 \342\202 \200 \303('
is "what only looks like it does not" "$REPLY" '%C0%AF %E0%9F%BF %ED%A0%80 %F0%8F%BF%BF %F4%90%80%80 %F5%80%80%80 %C2 %E2%82 %80 %C3('
enc $'\303\274\n\374\303\274'; is "the two beside each other" "$REPLY" $'\303\274%0A%FC\303\274'
r=$(LC_ALL=C.UTF-8 2>/dev/null; x=$'\303\274'
    if (( ${#x} != 1 )); then echo none; else readonly LC_ALL; enc $'\303\274\n\374\303\274'; printf %s "$REPLY"; fi)
if [[ $r == none ]]; then skip "... with a readonly LC_ALL" "no C.UTF-8 here"
else is "... with a readonly LC_ALL" "$r" $'\303\274%0A%FC\303\274'; fi
r=''; for x in $'host:/a\374' 'host:/a%FC'; do full "$x"; r+="$R "; done; is "a byte typed as it is: the same place" "$r" 'host:/a%FC host:/a%FC '
printf -v x '%4000s' ''; x=/${x// /$'\303\274'}; enc "$x"; if [ "$REPLY" = "$x" ]; then r=yes; else r=no; fi; is "a path of 8 KB" "$r" yes
x=$(shopt -s nocasematch; fv.fmsftp._do _c _dec '%0a' || echo no; shopt -q nocasematch && echo on); is "a caller with nocasematch" "$x" $'no\non'
is "no TRemote is left" "$(compgen -v tr_; echo "${!__TRM_FD[@]}")" ''
kt_test_log "002_Places.sh completed"
