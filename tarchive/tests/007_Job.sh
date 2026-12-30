#!/usr/bin/env bash
# Job - the command of listJob: from another folder, as a job of tjob, with each
# awk that is here, with the user's own tar options; the archive's path; a tar
# that tar itself made of a real tree.
source "$(dirname "${BASH_SOURCE[0]}")/tar_testlib.sh"
t_init Job "$0" "$@"
gnutar "the listing's command" || { kt_test_log "007_Job.sh completed"; exit 0; }
source "$(dirname "${BASH_SOURCE[0]}")/../../tjob/tjob.sh"
cd "$TMP" || exit 1
ALL=(kind size mtime mode ld raw link flag)
{
    th ./ 5; th ./d/ 5; th $'./d/t\tb' 0 '' abc 4755; th $'\303\251 \377\\' 0; th l 2 d; th ../h 1 ./d; th $'l\nf/x' 0; th 10 0; th 9 0; tend
} > t.tar
call list t.tar A; is "the listing" "${R%% *}" 0
rows A "${ALL[@]}"; WANT=$R

kt_test_section "007: the words"
call listJob t.tar W; is "listJob: how many words" "$R" "0 ${#W[@]}"
mkdir else; ( cd else && "${W[@]}" ) > out 2> err
call listRead out B; rows B "${ALL[@]}"; is "a relative path, run in another folder" "$R" "$WANT"
is "... nothing on stderr" "$(<err)" ""
( export LC_ALL=C.UTF-8 TZ=Asia/Tokyo TAR_OPTIONS='--exclude=* --utc'; "${W[@]}" ) > out 2>/dev/null
call listRead out B; rows B "${ALL[@]}"; is "the caller's locale, zone and TAR_OPTIONS do not count" "$R" "$WANT"
printf 'rest\n' > in
printf '#!/bin/sh\ncase $1 in --version) echo "tar (GNU tar) 9.9" ;; *) cat >/dev/null ;; esac\n' > greedy; chmod +x greedy
KCL_GNU_TAR=$TMP/greedy call listJob t.tar W
{ "${W[@]}" > out; IFS= read -r x; } < in; is "stdin is left alone" "$x" rest
W=(old); call listJob nope W; is "no archive: the reason, WORDS as it was" "$R ${W[*]}" "1 no regular file old"
KCL_GNU_TAR=/nowhere/tar call listJob t.tar W
kt_test_start "no tar: the reason"; if [[ $R == "1 no GNU tar: "* && ${W[*]} == old ]]; then kt_test_pass "$R"; else kt_test_fail "$R"; fi
declare -A HASH=()
for w in "t.tar" "t.tar a-b" "t.tar __tar_w" "t.tar HASH" "t.tar W x"; do
    # shellcheck disable=SC2086 # words
    call listJob $w; is "malformed: listJob $w" "$R" "2 "
done

kt_test_section "007: each awk"
mkdir bin
for a in "gawk --posix" "gawk --traditional" mawk "busybox awk" original-awk nawk bwk; do
    p=$(type -P "${a%% *}")
    if [[ -z $p ]] || ! "$p" ${a#"${a%% *}"} 'BEGIN { exit 0 }' </dev/null >/dev/null 2>&1; then skip "$a" "not here"; continue; fi
    printf '#!/bin/sh\nexec "%s"%s "$@"\n' "$p" "${a#"${a%% *}"}" > bin/awk; chmod +x bin/awk
    ( PATH=$PWD/bin:$PATH; hash -r; call list t.tar B; rows B "${ALL[@]}"; printf '%s.' "$R" ) > got
    printf '%s.' "$WANT" > want
    kt_test_start "$a"; if cmp got want >/dev/null 2>&1; then kt_test_pass ok; else kt_test_fail "$(cat -v got)"; fi
done

kt_test_section "007: the archive's path"
for f in -x.tar 'a b.tar' $'\320\237\321\200.tar' 'a[1].tar' "q'q.tar"; do
    cp ./t.tar "./$f"; call list "$f" B; is "[$f]" "$R" "0 ${#A_name[@]}"
done
if (( WIN )); then
    call list "$(cygpath -m "$TMP")/t.tar" B; is "C:/... " "$R" "0 ${#A_name[@]}"
    call list "$(cygpath -w "$TMP")\\t.tar" B; is 'C:\...' "$R" "0 ${#A_name[@]}"
    call list 'else\..\t.tar' B; is 'a relative one with \' "$R" "0 ${#A_name[@]}"
else
    cp t.tar a:b.tar; call list a:b.tar B; is "a colon is no other host" "$R" "0 ${#A_name[@]}"
fi

kt_test_section "007: a real tree"
mkdir -p tree/s/deep tree/empty; printf hello > tree/s/deep/f; printf x > "tree/two  b -> c"; chmod 640 tree/s/deep/f
touch -d '2020-02-29 12:34:56 UTC' tree/s/deep/f 2>/dev/null
ln tree/s/deep/f tree/zz 2>/dev/null
"$TAR" -cf r.tar --force-local -C tree . && call list r.tar B
rows B name kind size flag
if [[ -e tree/zz ]]; then w=$'\nzz|f|5|h'; else w=''; fi
is "its entries" "$R" $'empty|d||\ns|d||\ntwo  b -> c|f|1|'"$w"$'\ns/deep|d||\ns/deep/f|f|5|'
printf -v x '%(%s)T' -1
kt_test_start "its times are those of now"
if (( B_mtime[0] > x - 600 && B_mtime[0] < x + 600 )); then kt_test_pass ok; else kt_test_fail "${B_mtime[0]} $x"; fi
if [[ -n $(find tree/s/deep/f -newermt '2020-02-29 12:34:55 UTC' ! -newermt '2020-02-29 12:34:57 UTC' 2>/dev/null) ]]; then is "a time that was set" "${B_mtime[-1]}" 1582979696
else skip "a time that was set" "touch or find cannot"; fi

kt_test_section "007: as a job"
tarchive.listJob t.tar W
r=0; tjob.new && tjob.stage "$TMP" && tjob.sink && sink=$RESULT && tjob.add -o "$sink" -- "${W[@]}" && tjob.run || r=$?
is "tjob runs it" "$r $RESULT" "0 0"
call listRead "$sink" B; rows B "${ALL[@]}"; is "... and its file is the listing" "$R" "$WANT"
tjob.end
kt_test_log "007_Job.sh completed"
