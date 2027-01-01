#!/usr/bin/env bash
# fakessh.sh - the stand-in for ssh (KCL_SSH): runs the sh of the other end here. Not a test file.
#   FS_V       what `-V` says (OpenSSH_9.9p1)           FS_PIDS  a file: its pid and that of its sh
#   FS_ARGS    a file: its words, one a line            FS_SH    the words of the sh to run (sh)
#   FS_PATH    put in front of the PATH there           FS_TEXT  that many bytes of text come first
#   FS_SAY     ssh's own words: said on stderr, 255
# and, for an answer of the sh's (1: the first one), by a shell of bash between the two:
#   FS_DELAY   seconds before each                      FS_AT    which one FS_DO is for
#   FS_DO      end (nothing of it comes), cut:N (N bytes of it, its head counts; -N: all but N), num (a
#              wrong number), zero (a byte less than it says, a NUL for it), stall (nothing ever comes)
if [[ ${1-} == -V ]]; then echo "${FS_V:-OpenSSH_9.9p1, OpenSSL 3.5.0}" >&2; exit 0; fi
if [[ -n ${FS_ARGS-} ]]; then printf '%s\n' "$@" > "$FS_ARGS"; fi
echo $$ >> "${FS_PIDS:?}"
if [[ -n ${FS_SAY-} ]]; then printf '%s\n' "$FS_SAY" >&2; exit 255; fi
[[ ${*: -1} == 'exec sh' ]] || { echo "fakessh: what is ${*: -1}?" >&2; exit 9; }
if [[ -n ${FS_PATH-} ]]; then PATH=$FS_PATH:$PATH; fi
if [[ -n ${FS_TEXT-} ]]; then printf "%${FS_TEXT}s" '' | tr ' ' w; fi
read -r -a sh <<< "${FS_SH:-sh}"
# (nothing of the caller's environment goes to a server)
sh=(env -i "HOME=$HOME" "PATH=$PATH" "${sh[@]}")
if [[ -z ${FS_DELAY-}${FS_DO-} ]]; then exec "${sh[@]}"; fi
# (a session of its own: what the sh there ends is its own group, not this shell's too)
ses=(setsid)
if ! type -P setsid >/dev/null; then ses=(perl -e 'use POSIX; POSIX::setsid(); exec @ARGV'); fi
exec {in}<&0 {a}< <(exec "${ses[@]}" "${sh[@]}" <&0)
k=$!
echo "$k" >> "$FS_PIDS"
exec 0</dev/null {in}<&-
export LC_ALL=C
n=0
while IFS= read -r l <&"$a"; do
    if [[ $l != 'KFM '* ]]; then printf '%s\n' "$l"; continue; fi
    n=$(( n + 1 )) len=${l##* } t=''
    if (( len )); then IFS= read -r -N "$len" t <&"$a"; fi
    if [[ -n ${FS_DELAY-} ]]; then sleep "$FS_DELAY"; fi
    if (( n == ${FS_AT:-1} )); then
        case ${FS_DO-} in
            end) break ;;
            cut:*) l+=$'\n'$t; printf %s "${l:0:${FS_DO#cut:}}"; break ;;
            num) read -r -a w <<< "$l"; l="KFM $(( w[1] + 1 )) ${w[2]} ${w[3]}" ;;
            zero) printf '%s\n%s\0' "$l" "${t%?}"; continue ;;
            stall) exec sleep 100 ;;
        esac
    fi
    printf '%s\n%s' "$l" "$t"
done
kill "$k" 2>/dev/null
exit 255
