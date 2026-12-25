#!/usr/bin/env bash
# 031_FrontList.sh - fv.views._frontList: __FV_VW_FRL[V] = the views in front
# of V and of each of its owners, level by level from V's up, back to front,
# each followed by a blank. The lists are cut as strings, so against a walk
# by index here:
#   * every view of a tree of groups in groups (the first, the last, the only
#     one of its list; names that start or end with another one's);
#   * after putInFrontOf, insert and delete (the caches dropped as before);
#   * under nocasematch (names that differ by case only) and a caller's IFS;
#   * a view that is not in its owner's list, an empty list.

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fvw_testlib.sh"
fvw_init "$(basename "$0" .sh)" "$@"

kt_test_section "031: the views in front, cut from the lists"

# ref V -> REPLY = FRL[V] by index (the last of equal names counts)
ref() {
    local v=$1 o i k
    REPLY=''
    while :; do
        local -n r_d=${v}_data
        o=${r_d[Owner]-}
        [[ -n $o ]] || break
        local -n r_l=${o}_views
        k=-1
        for (( i = 0; i < ${#r_l[@]}; i++ )); do if [ "${r_l[i]}" = "$v" ]; then k=$i; fi; done
        for (( i = k + 1; i < ${#r_l[@]}; i++ )); do REPLY+="${r_l[i]} "; done
        v=$o
    done
}
# all TITLE V... — one test: FRL of every V, built anew, is ref's
all() {
    local t=$1 v bad=''
    shift
    for v; do
        __FV_VW_FRL=()
        fv.views._frontList "$v"
        ref "$v"
        if ! [ "${__FV_VW_FRL[$v]-unset}" = "$REPLY" ]; then bad+=" $v:[${__FV_VW_FRL[$v]-unset}] want [$REPLY]"; fi
    done
    fvw_check "$t" "" "$bad"
}
fvw_screen 80 24
TGroup.new root 0 0 80 24
for g in g ag ga; do TGroup.new "$g" 1 1 40 20; fv.views.insert root "$g"; done
for v in v v1 v10 a_v V va xv; do TView.new "$v" 1 1 5 5; fv.views.insert g "$v"; done
TGroup.new in 2 2 20 10; fv.views.insert ag in
TView.new deep 0 0 3 3; fv.views.insert in deep
TView.new x1 0 0 3 3; fv.views.insert ga x1
TView.new x2 0 0 3 3; fv.views.insert ga x2
ALL=(root g ag ga v v1 v10 a_v V va xv in deep x1 x2)
all "a tree of groups: every view" "${ALL[@]}"
__FV_VW_FRL=(); fv.views._frontList v10; fv.views._frontList deep; fv.views._frontList root
fvw_check "by hand: v10 in g (then g's owner's), deep (only one in its list), the root" "a_v V va xv ag ga |ga |" "${__FV_VW_FRL[v10]}|${__FV_VW_FRL[deep]}|${__FV_VW_FRL[root]}"
shopt -s nocasematch
all "under nocasematch: v and V are two views" "${ALL[@]}"
shopt -u nocasematch
OLDIFS=$IFS; IFS=v1
all "under a caller's IFS of letters" "${ALL[@]}"
IFS=$OLDIFS

fv.views.putInFrontOf v v10 || :
fv.views.putInFrontOf g '' || :
all "after two order changes" "${ALL[@]}"
v10.delete
ALL=(root g ag ga v v1 a_v V va xv in deep x1 x2)
all "after a view is gone" "${ALL[@]}"

# not in its owner's list (an owner half-way through an edit): all of that list is in front
x2_views_saved=("${ga_views[@]}")
ga_views=(x1)
__FV_VW_FRL=(); fv.views._frontList x2; ref x2
fvw_check "a view its owner's list does not hold: the whole list, then the owner's front" "x1 ${REPLY#x1 }|$REPLY" "${__FV_VW_FRL[x2]}|$REPLY"
ga_views=()
__FV_VW_FRL=(); fv.views._frontList x2; ref x2
fvw_check "an empty list adds nothing" "$REPLY" "${__FV_VW_FRL[x2]}"
ga_views=("${x2_views_saved[@]}")
fv.views._restruct
root.delete
