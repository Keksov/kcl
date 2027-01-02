#!/usr/bin/env bash
# fakessh.sh - the stand-in for ssh (KCL_SSH): runs the sh of the other end here. Not a test file.
#   FS_V       what `-V` says (OpenSSH_9.9p1)           FS_PIDS  a file: its pid and that of its sh
#   FS_ARGS    a file: its words, one a line            FS_SH    the words of the sh to run (sh)
#   FS_PATH    put in front of the PATH there           FS_TEXT  that many bytes of text come first
#   FS_SAY     ssh's own words: said on stderr, 255 (FS_SAY_FILE: a file of them)
# a login with questions, asked as ssh asks them: by SSH_ASKPASS; BatchMode and StrictHostKeyChecking are minded
#   FS_KEY     lines `HOST KIND FINGERPRINT`: keys that are known only when FS_KNOWN, a file, has the line
#              (FS_NEW=1 FS_DOT='' in the words that ssh has since 10.1)
#   FS_ASK     lines `QUESTION|ANSWER`, one after the other; another answer, or none: Permission denied
#   FS_JUMP    the questions are a jump host's ssh's: it is told neither of the two
#   FS_GOT     a file: `QUESTION -> ANSWER` of every answer that came, ` -> none` of none
#   FS_ENV     a file: its environment
#   FS_PROXY   1: it has started a program, as for a ProxyCommand, that does not end by itself
# and, for an answer of the sh's (1: the first one), by a shell of bash between the two:
#   FS_DELAY   seconds before each                      FS_AT    which one FS_DO is for: its number, or, of a Get,
#              `QUESTION.PIECE`, `QUESTION.end` the last one of it (how many there are depends on the time)
#   FS_DO      end (nothing of it comes), cut:N (N bytes of it, its head counts; -N: all but N), num (a
#              wrong number), zero (a byte less than it says, a NUL for it), stall (nothing ever comes), mix:N (FS_MIX, a text of somebody
#              else's, in front of byte N of what follows the head line; N = head: in front of that, end: behind the last byte)
#   FS_RUN     a file with commands: done before that answer is passed on
#   FS_LOG     a file: the first line of every answer
# A folder `far` beside FS_PIDS is the TMPDIR there
if [[ ${1-} == -V ]]; then echo "${FS_V:-OpenSSH_9.9p1, OpenSSL 3.5.0}" >&2; exit 0; fi
if [[ -n ${FS_ARGS-} ]]; then printf '%s\n' "$@" > "$FS_ARGS"; fi
echo $$ >> "${FS_PIDS:?}"
# (the FIFO of a <( ) or <<< here, where there is no /dev/fd, stays when this is killed: not among the private folders)
export TMPDIR=${FS_PIDS%/*}/fs
if [[ -n ${FS_ENV-} ]]; then env > "$FS_ENV"; fi
if [[ -n ${FS_PROXY-} ]]; then ( trap '' HUP; exec sleep 60 ) </dev/null >/dev/null 2>&1 & echo $! >> "$FS_PIDS"; fi
if [[ -n ${FS_SAY-} ]]; then printf '%s\n' "$FS_SAY" >&2; exit 255; fi
if [[ -n ${FS_SAY_FILE-} ]]; then cat "$FS_SAY_FILE" >&2; exit 255; fi
# ask QUESTION - A = the answer; rc 1: none
ask() {
    A=$("${SSH_ASKPASS:?}" "$1") || { printf '%s -> none\n' "${1##*$'\n'}" >> "${FS_GOT:-/dev/null}"; return 1; }
    A=${A%%[$'\r\n']*}
    printf '%s -> %s\n' "${1##*$'\n'}" "$A" >> "${FS_GOT:-/dev/null}"
}
words=" $* "
if [[ -n ${FS_JUMP-} ]]; then words=' StrictHostKeyChecking=ask '; fi
exec 8<<< "${FS_KEY-}"
while read -r h kind fp <&8; do
    if [[ -z $h ]] || grep -qxF -- "$h $kind $fp" "${FS_KNOWN:?}"; then continue; fi
    say=''
    case $words in
        *' StrictHostKeyChecking=yes '*) say="No $kind host key is known for $h and you have requested strict checking." ;;
        *' StrictHostKeyChecking=ask '*)
            [[ $words != *' BatchMode=yes '* ]] && ask "The authenticity of host '$h (127.0.0.1)' can't be established.
$kind key fingerprint is${FS_NEW:+:} $fp${FS_DOT-.}
This key is not known by any other names.
Are you sure you want to continue connecting (yes/no/[fingerprint])? " && [[ $A == yes || $A == "$fp" ]] || say=no ;;
    esac
    if [[ -n $say ]]; then printf '%s\r\nHost key verification failed.\r\n' "${say#no}" >&2; exit 255; fi
    printf '%s\n' "$h $kind $fp" >> "$FS_KNOWN"
done
exec 8<<< "${FS_ASK-}"
while IFS='|' read -r q a <&8; do
    [[ -n $q ]] || continue
    if [[ $words == *' BatchMode=yes '* ]] || ! ask "$q" || [[ $A != "$a" ]]; then echo 'me@h: Permission denied (publickey,password).' >&2; exit 255; fi
done
exec 8<&-
[[ ${*: -1} == 'exec sh' ]] || { echo "fakessh: what is ${*: -1}?" >&2; exit 9; }
if [[ -n ${FS_PATH-} ]]; then PATH=$FS_PATH:$PATH; fi
if [[ -n ${FS_TEXT-} ]]; then printf "%${FS_TEXT}s" '' | tr ' ' w; fi
read -r -a sh <<< "${FS_SH:-sh}"
# (nothing of the caller's environment goes to a server)
far=${FS_PIDS%/*}/far
if [[ -d $far ]]; then sh=("TMPDIR=$far" "${sh[@]}"); fi
sh=(env -i "HOME=$HOME" "PATH=$PATH" "${sh[@]}")
if [[ -z ${FS_DELAY-}${FS_DO-}${FS_RUN-}${FS_LOG-} ]]; then exec "${sh[@]}"; fi
# (a session of its own: what the sh there ends is its own group, not this shell's too)
ses=(setsid)
if ! type -P setsid >/dev/null; then ses=(perl -e 'use POSIX; POSIX::setsid(); exec @ARGV'); fi
exec {in}<&0 {a}< <(exec "${ses[@]}" "${sh[@]}" <&0)
k=$!
echo "$k" >> "$FS_PIDS"
exec 0</dev/null {in}<&-
export LC_ALL=C
# (a piece of a file may have NULs: no variable holds it)
n=0 b=$TMPDIR/relay-$$ at=${FS_AT:-1}
# first N FILE (the `head` of the BSDs knows no 0)
first() { if (( $1 > 0 )); then head -c "$1" "$2"; fi; }
trap 'rm -f -- "$b"' EXIT
while IFS= read -r l <&"$a"; do
    if [[ $l != 'KFM '* ]]; then printf '%s\n' "$l"; continue; fi
    n=$(( n + 1 )) len=${l##* }
    : > "$b"
    if (( len )); then head -c "$len" <&"$a" > "$b"; fi
    if [[ -n ${FS_LOG-} ]]; then printf '%s\n' "$l" >> "$FS_LOG"; fi
    if [[ -n ${FS_DELAY-} ]]; then sleep "$FS_DELAY"; fi
    if [[ $at == *.* ]]; then
        # (KFM NUMBER.QUESTION.PIECE STATUS LENGTH; 7: there is more)
        read -r _ q s _ <<< "$l"; q=${q#*.}
        if [[ $q == "$at" ]] || [[ $at == *.end && $q == "${at%end}"* && $s != 7 ]]; then hit=1; else hit=''; fi
    elif (( n == at )); then hit=1; else hit=''; fi
    if [[ -n $hit ]]; then
        if [[ -n ${FS_RUN-} ]]; then bash "$FS_RUN" </dev/null >/dev/null; fi
        c=${FS_DO-}; c=${c#*:}
        case ${FS_DO-} in
            end) break ;;
            cut:-*) printf '%s\n' "$l"; first "$(( len + c ))" "$b"; break ;;
            cut:*) { printf '%s\n' "$l"; cat "$b"; } | head -c "$c"; break ;;
            num) read -r -a w <<< "$l"; l="KFM $(( ${w[1]%%.*} + 1 ))${w[1]#"${w[1]%%.*}"} ${w[2]} ${w[3]}" ;;
            zero) printf '%s\n' "$l"; first "$(( len - 1 ))" "$b"; printf '\0'; continue ;;
            stall) exec sleep 100 ;;
            mix:head) printf '%s' "$FS_MIX" ;;
            mix:end) printf %s "$FS_MIX" >> "$b" ;;
            mix:*) printf '%s\n' "$l"; first "$c" "$b"; printf %s "$FS_MIX"; tail -c "+$(( c + 1 ))" "$b"; continue ;;
        esac
    fi
    printf '%s\n' "$l"; cat "$b"
done
kill "$k" 2>/dev/null
exit 255
