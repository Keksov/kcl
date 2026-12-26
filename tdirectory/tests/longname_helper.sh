#!/usr/bin/env bash
# Files and folders whose names have more than 255 bytes in UTF-8 (tdirectory
# 041, fv.fm 037). NTFS, APFS and exFAT hold such names; ext4 and UFS do not.
# The Windows runtimes can neither make, nor open, nor remove one: cmd does.
#
# This file is deliberately not named NNN_*.sh: the ktests runner collects
# `[0-9][0-9][0-9]_*.sh` only, so it is a library, not a test file.

# LN_85: 85 letters, 255 bytes, a legal name everywhere (and what the Windows
# runtimes leave of a longer one); LN_90: 90 letters, 270 bytes
printf -v LN_85 '%085d' 0
LN_85=${LN_85//0/漢} LN_90=${LN_85}漢漢漢漢漢

# ln_cmd WORDS... — cmd's own command, in the current directory
ln_cmd() {
    local d="${SYSTEMROOT:-${WINDIR:-C:/Windows}}"
    env LC_ALL=C.UTF-8 MSYS2_ARG_CONV_EXCL='*' "${d//\\//}/System32/cmd.exe" /d /c "$@" </dev/null >/dev/null 2>&1
}
# ln_windows — rc 0 on Git-bash, MSYS2 and Cygwin
ln_windows() { [[ "$OSTYPE" == msys* || "$OSTYPE" == cygwin* ]]; }

# ln_tree DIR — makes DIR: 7 files of 51 bytes in all, 4 directories (DIR too):
#   short              10 bytes
#   a<LN_90>           5 bytes ┐ the same first 255 bytes
#   a<LN_90>2          7 bytes ┘
#   D<LN_90>/in        11 bytes
#   D<LN_90>/sub/x     13 bytes
#   <LN_85>            3 bytes, exactly 255 bytes of name: file and,
#   e/<LN_85>          2 bytes, in the folder e, one more
# rc 1: this file system has no such names (DIR is there, without them)
ln_tree() {
    mkdir -p "$1/e" || return 2
    printf 0123456789 > "$1/short"
    printf 123 > "$1/$LN_85"
    printf 12 > "$1/e/$LN_85"
    (
        cd "$1" || exit 2
        if ln_windows; then
            # (copy: the bytes come from a file with a short name)
            printf 12345 > t1; printf 1234567 > t2; printf 12345678901 > t3; printf 1234567890123 > t4
            ln_cmd copy t1 "a$LN_90" && ln_cmd copy t2 "a${LN_90}2" \
                && ln_cmd mkdir "D$LN_90" && ln_cmd copy t3 "D$LN_90\\in" \
                && ln_cmd mkdir "D$LN_90\\sub" && ln_cmd copy t4 "D$LN_90\\sub\\x"
            r=$?
            rm -f t1 t2 t3 t4
            exit "$r"
        fi
        { printf 12345 > "a$LN_90"; } 2>/dev/null || exit 1
        printf 1234567 > "a${LN_90}2"
        mkdir -p "D$LN_90/sub"
        printf 12345678901 > "D$LN_90/in"
        printf 1234567890123 > "D$LN_90/sub/x"
    )
}
# ln_remove DIR — what ln_tree made (rm of the Windows runtimes leaves it)
ln_remove() {
    if ln_windows; then ( cd "${1%/*}" && ln_cmd rd /s /q "${1##*/}" ); fi
    rm -rf -- "$1"
}
