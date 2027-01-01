#!/usr/bin/env bash
# state.sh - shows whether a division of the unit fv.fm changed anything (SPLIT_PLAN.md §6).
#     KBOOL_IMAGE=off bash state.sh ROOT OUT    the whole state of a shell (variables, functions, options,
#                                traps) after a plain load of fv.fm from the kbool in ROOT, as the dump of
#                                kkore's image writer puts it
#     bash state.sh --cmp ROOT1 OUT1 ROOT2 OUT2   the two dumps compared, without what has to differ: the
#                                loader's tables of files, the classes' line numbers, process numbers, the
#                                folder. rc 0: the same; 1: the lines that differ, printed; 2: no dump
if [[ $1 == --cmp ]]; then
    plain() {
        LC_ALL=C sed -e "s#$1/#ROOT/#g" -e "s#$1\"#ROOT\"#g" "$2" | LC_ALL=C grep -avE \
            '^(__KK_UNIT[A-Z_]*\[|declare -a __KK_UNIT_ORDER=|_KKLASS_CLASS_SITE\[|declare -ir PPID=|declare -- __FV_VW_OWNER="[0-9]+"$|declare -x OLDPWD=)'
    }
    [[ -s $3 && -s $5 ]] || { echo 'state.sh: a dump is missing or empty' >&2; exit 2; }
    diff -a <(plain "$2" "$3") <(plain "$4" "$5") && printf 'the same state, %s lines compared\n' "$(plain "$2" "$3" | wc -l)"
    exit
fi
source "$1/kbool.sh" || exit 2
kk.uses fv.fm || exit 2
source "$1/kkore/kimage.sh" || exit 2
kk._img_state "$2" canon
