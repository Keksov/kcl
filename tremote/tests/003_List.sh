#!/usr/bin/env bash
# List - a folder over the connection: odd names as entries, as the folder that is entered and as
# what is counted; links; what is no folder, not there, not to be read; the home folder.
# (011_ListSshd.sh runs this file over a real sshd: TRM_REAL)
if [[ -z ${TRM_REAL-} ]]; then
    source "$(dirname "${BASH_SOURCE[0]}")/trm_testlib.sh"
    t_init List "$0" "$@"
fi

kt_test_section "003: names"
D=$TMP/d
mkdir "$D"
# (in the order of bytes)
all=($'\001x' ' ' ' lead' '!' '"' '$(x)' "'" '(' '*' '+a' '-' '-dash' '--' '.' '..' '...' '..x' '.-' '.hid' '0' 'P' 'Q' $'\\' '`x`' 'a' 'a b' "it's" $'li\nne' $'li\n\nne\n' 'q"u' 'st*[1]?' $'t\tb' 'trail ' 'KFM 2 0 0' 'b\303s' '~' $'\177' $'\303\251')
# (names that are no UTF-8 have other bytes in another locale there: see below)
if (( ! WIN )); then all+=($'\377\376' $'\303'); fi
mapfile -d '' -t all < <(printf '%s\0' "${all[@]}" | LC_ALL=C sort -z)
want=() want_n=''
for n in "${all[@]}"; do
    if [[ $n == . || $n == .. ]]; then continue; fi
    # (what this system cannot have as a name is left out)
    if { printf abc > "$D/$n"; } 2>/dev/null && [[ -f $D/$n ]]; then want+=("$n"); fi
done
mkdir -- "$D/-d" "$D/z"
W_name=(); for n in "${want[@]}" -d z; do W_name+=("$n"); done
mapfile -d '' -t W_name < <(printf '%s\0' "${W_name[@]}" | LC_ALL=C sort -z)
rows W name; names=$R
if (( ${#want[@]} > 25 )); then a=many; else a=${#want[@]}; fi
is "the names made here: ${#want[@]} of ${#all[@]}" "$a" many
touch -t 202002030405.06 "$D/a"; chmod 751 "$D/z"; chmod 600 "$D/a"
TRemote.new r
r.Init host; call r.Connect; is Connect "$R" '0 |old'
call r.IsReady; is IsReady "$R" '0 old|old'
call r.List "$D" A
is "how many, and the path" "$R" "0 ${#W_name[@]}|$(cd -P "$D" && pwd)"
rows A name; is "every name, in the order of bytes" "$R" "$names"
# what the stat of this system says of each
st() { if stat -c %f / >/dev/null 2>&1; then stat -c '%a %Y' -- "$1"; else stat -f '%Lp %m' -- "$1"; fi; }
W_kind=() W_size=() W_mtime=() W_mode=() W_ld=() W_link=()
for n in "${W_name[@]}"; do
    read -r m t <<< "$(st "$D/$n")"
    W_mode+=("$m") W_mtime+=("$t") W_ld+=('') W_link+=('')
    if [[ -d $D/$n ]]; then W_kind+=(d) W_size+=(''); else W_kind+=(f) W_size+=(3); fi
done
F=(name kind size mtime mode ld link)
rows W "${F[@]}"; w=$R; rows A "${F[@]}"; is "every field of each" "$R" "$w"
bad=''
for n in "${want[@]}"; do
    e=$TMP/e; mkdir -p "$e"; if ! mkdir -- "$e/$n" 2>/dev/null; then continue; fi; : > "$e/$n/in"
    call r.List "$e/$n" A; if [[ ${A_name[*]} != in || $REPLY != "$(cd -P "$e" && pwd)/$n" ]]; then bad+="[$n: $R ${A_name[*]}]"; fi
done
is "each of them as the folder that is listed; its path" "$bad" ''
call r.Count "$D" want; is "... as what is counted" "$R" "0 ${#want[@]} 0 0 $(( ${#want[@]} * 3 )) 0|old"
N=(); call r.Count "$D" N; is "... and all of the folder" "$R" "0 ${#want[@]} 2 0 $(( ${#want[@]} * 3 )) 0|old"
N=(z -- nope); call r.Count "$D" N; has "... one that is not there: PARTIAL" "$R" ' 1|old'
if (( WIN )); then
    mkdir "$TMP/u" "$TMP/u/"$'\377\376'; : > "$TMP/u/"$'x\303y'; : > "$TMP/u/"$'\303'
    call r.List "$TMP/u" A; a=$R; U=("${A_name[@]}")
    for n in "${U[@]}"; do if [[ ${A_kind[*]} == *d* && $n != x* && ${#n} -gt 1 ]]; then call r.List "$TMP/u/$n" B; a+=" ${R%%|*}"; fi; done
    call r.Count "$TMP/u" U; is "names that are no UTF-8: there is something by each name listed" "${a%%|*} $R" "0 3 0 2 1 0 0 0|old"
fi
N=(a/b); call r.Count "$D" N; is "malformed: a name with a /" "$R" '2 |old'
N=(..); call r.Count "$D" N; is "malformed: the name .." "$R" '2 |old'
call r.List rel A; is "malformed: a relative path" "$R" '2 |old'
call r.List / 1x; is "malformed: no name of arrays" "$R" '2 |old'
call r.List /; is "malformed: one word" "$R" '2 |old'
declare -A X_size=(); call r.List / X; is "malformed: an array of another kind" "$R" '2 |old'

kt_test_section "003: links and folders"
L=$TMP/l; mkdir "$L" "$L/dir"; printf 12345 > "$L/dir/f"; printf 1 > "$L/file"; mkdir "$L/dir/sub"
lns dir "$L/ldir"; lns file "$L/lfile"; lns no "$L/lno"; lns lself "$L/lself"; lns $'x\ny' "$L/llf"; lns $'end\n' "$L/lend"; lns ' b ' "$L/lblank"
mkfifo "$L/pipe" 2>/dev/null && p=1 || p=0
w=$'dir|d||\nfile|f||\nlblank|l|2| b \nldir|l|1|dir\nlend|l|2|end<L>\nlfile|l||file\nllf|l|2|x<L>y\nlno|l|2|no\nlself|l|2|lself'
if (( p )); then w+=$'\npipe|o||'; fi
call r.List "$L" A; rows A name kind ld link; is "what links are, and where they lead" "$R" "$w"
rm -- "$L/llf" "$L/lend"
call r.List "$L" A; rows A name kind ld link; w=${w/$'lend|l|2|end<L>\n'/}; is "... without an LF in one" "$R" "${w/$'llf|l|2|x<L>y\n'/}"
N=(); call r.Count "$L" N; is "count: links are others, and not followed" "$R" "0 2 2 $(( 5 + p )) 6 0|old"
call r.List "$L/ldir" A; is "a link to a folder is entered, the path is the true one" "$R ${A_name[*]}" "0 2|$(cd -P "$L" && pwd)/dir f sub"
call r.List "$L/dir/sub" A; is "an empty folder" "$R ${#A_name[@]}${#A_kind[@]}${#A_link[@]}" "0 0|$(cd -P "$L" && pwd)/dir/sub 000"
: > "$L/dir/sub/.a"; call r.List "$L/dir/sub" A; is "one with a hidden file only" "$R ${A_name[*]}" "0 1|$(cd -P "$L" && pwd)/dir/sub .a"
A_name=(keep me)
call r.List "$L/file" A; is "a file" "$R ${A_name[*]}" "1 no folder: $L/file on host|gone keep me"
call r.List "$L/lno" A; is "a link to nothing" "$R ${A_name[*]}" "1 no folder: $L/lno on host|gone keep me"
call r.List "$L/nope/x"$'\n' A; is "what is not there" "$R ${A_name[*]}" "1 no such folder: $L/nope/x? on host|gone keep me"
N=(); call r.Count "$L/nope" N; is "... counted" "$R" "1 no such folder: $L/nope on host|gone"
mkdir "$L/shut" "$L/shut/in"; chmod 300 "$L/shut"
if [[ -r $L/shut ]]; then skip "a folder without the right to read" "every folder can be read here"
else
    call r.List "$L/shut" A; is "a folder without the right to read" "$R ${A_name[*]}" "1 no right to read $L/shut on host|denied keep me"
    N=(shut); call r.Count "$L" N; is "... counted: PARTIAL" "$R" '0 0 1 0 0 1|old'
    chmod 600 "$L/shut"
    call r.List "$L/shut" A; is "... or to enter" "$R" "1 no right to read $L/shut on host|denied"
    if (( ! WIN )); then call r.List "$L/shut/in" A; is "... and one in it" "$R" "1 no right to read $L/shut/in on host|denied"; fi
fi
chmod 700 "$L/shut"
# (bash 5.1 has no word for the only element of an array when `#` or `%` leaves nothing of it)
O=$TMP/only; mkdir -p "$O/folder/f" "$O/link" "$O/linkf" "$O/empty"; lns "$TMP" "$O/link/f"; : > "$O/empty/f"
lns ../empty/f "$O/linkf/f"
for n in folder:d:: link:l::1 linkf:l:: empty:f:0:; do
    IFS=: read -r d k s l <<< "$n"
    call r.List "$O/$d" A
    is "a folder with only a $d: one element in each array" "${R%%|*} ${#A_name[@]}${#A_kind[@]}${#A_size[@]}${#A_mtime[@]}${#A_mode[@]}${#A_ld[@]}${#A_link[@]} ${A_kind-} ${A_size-}|${A_ld-}" "0 1 1111111 $k $s|$l"
done
call r.IsReady; is "after all that the connection is the same" "$R" '0 old|old'
r.Close
if [[ -n ${TRM_REAL-} ]]; then h=$(cd -P "$(eval "echo ~$(id -un)")" && pwd); r.Connect; call r.List '' A; is "the home folder" "${R%% *} ${R#*|}" "0 $h"
else HOME=$L/dir r.Connect; call r.List '' A; is "the home folder" "$R ${A_name[*]}" "0 2|$(cd -P "$L" && pwd)/dir f sub"; fi
call r.List / A; is "the root" "${R##*|}" /
r.delete
if [[ -n ${TRM_REAL-} ]]; then real_done; else t_done; fi
