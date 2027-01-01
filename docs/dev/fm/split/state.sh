#!/usr/bin/env bash
# state.sh ROOT OUT - the whole state of a shell (variables, functions, options, traps) after a
# plain load of fv.fm from the kbool in ROOT, written by the dump of kkore's image writer.
# The dumps of two trees show whether a division of the unit changed anything (SPLIT_PLAN.md §6).
#     KBOOL_IMAGE=off bash state.sh ROOT OUT
source "$1/kbool.sh" || exit 2
kk.uses fv.fm || exit 2
source "$1/kkore/kimage.sh" || exit 2
kk._img_state "$2" canon
