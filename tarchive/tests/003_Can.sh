#!/usr/bin/env bash
# Can - which actions work here, and the reasons with the package to install.
source "$(dirname "${BASH_SOURCE[0]}")/tar_testlib.sh"
t_init Can "$0" "$@"

if gnutar "the actions of a tar"; then
    for a in list extract test create add delete; do call can tar $a; is "tar $a" "$R" "0 "; done
    call can tar rename; is "tar rename" "$R" "1 tar cannot rename an entry of an archive"
    call can tar.gz rename; is "tar.gz rename" "$R" "1 tar cannot rename an entry of an archive"

    # a PATH with tar alone: the programs of the compressions are missing
    mkdir "$TMP/none"
    for k in "tar.gz gzip" "tar.bz2 bzip2" "tar.xz xz" "tar.zst zstd"; do
        R=$(KCL_GNU_TAR=$TAR PATH=$TMP/none; tarchive.can "${k% *}" list; echo "$?")
        kt_test_start "${k% *} without ${k#* }: the reason names it and a package"
        if [[ $R == "${k#* } is not on PATH; "*[:-]*" ${k#* }"*1 && $R != *$'\n'* ]]; then kt_test_pass "$R"; else kt_test_fail "$R"; fi
    done
    R=$(KCL_GNU_TAR=$TAR PATH=$TMP/none; tarchive.can tar list; echo "$?"); is "an uncompressed tar needs none of them" "$R" 0
    # what to install, per system
    while read -r os want; do
        OSTYPE_=$OSTYPE; OSTYPE=$os
        tarchive._pkg xz
        OSTYPE=$OSTYPE_
        kt_test_start "the package on $os"
        if [[ $REPLY == "xz is not on PATH; "*"$want"* ]]; then kt_test_pass "$REPLY"; else kt_test_fail "$REPLY"; fi
    done <<'LIST'
freebsd14.1 pkg install xz
darwin23 brew install xz
linux-musl apk add xz
linux-gnu apt install xz-utils; Fedora: dnf install xz
msys pacman -S xz
cygwin pacman -S xz
LIST
fi

R=$(KCL_GNU_TAR=/nowhere/tar; tarchive.can tar list; echo "$?")
kt_test_start "no GNU tar: ktool's reason"
if [[ $R == "no GNU tar: "*1 && $R != *$'\n'* ]]; then kt_test_pass "$R"; else kt_test_fail "$R"; fi
KCL_GNU_TAR=/nowhere/tar call can tar.gz list
kt_test_start "... in the shell itself too, by RESULT"
if [[ $R == "1 no GNU tar: "* ]]; then kt_test_pass "$R"; else kt_test_fail "$R"; fi

for k in zip 7z rar; do call can $k list; is "$k: no driver so far" "$R" "1 no driver for $k yet"; done

for a in "" "tar" "tar list more" "nope list" "tar nope" "tar LIST" "TAR list" "tar.gz2 list"; do
    # shellcheck disable=SC2086 # words
    call can $a; is "malformed: can $a" "$R" "2 "
done
call can '' list; is "malformed: an empty KIND" "$R" "2 "
call can tar ''; is "malformed: an empty ACTION" "$R" "2 "
call can 'x]' list; is "malformed: a KIND of signs" "$R" "2 "
shopt -s nocasematch
call can tar LIST; is "malformed: LIST under nocasematch" "$R" "2 "
shopt -u nocasematch
kt_test_log "003_Can.sh completed"
