#!/usr/bin/env bash
# 002_Place.sh - a place of the plugin as text (docs/dev/fm/archives/PLAN.md §4.1):
# FILE//FOLDER, both ways, with any byte in it; the plain path of a file; what is
# refused before a file is looked at; Has takes the full form only.
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fma_testlib.sh"
fma_init "$(basename "$0" .sh)" "$@"
arcs "$TMP/a" <<'ARCS'
zinit; ze docs/ os=3 mode=40755; ze docs/img/x d=1; ze a.txt; zend > a.zip
zend > '100%41.zip'; zend > 'a %.zip'; zend > '[a]$(touch hit)`touch hit`.zip'
zend > $'\320\237\321\200.zip'
{ zend > $'t\tl\nr\rb\001d\177.zip'; zend > $'c\302\205.zip'; zend > $'x\377y.zip'; if (( ! WIN )); then zend > 'a\b.zip'; fi; } 2>/dev/null
# (folders of any name)
zinit
for n in 'p%41%' '..x' 'x..' ' lead' 'a b' '$(touch hit)' '*[a]?' '~' '-r' '&' "q'\"\`" 'c:' $'\320\237\321\200' $'c\302\205'; do ze "$n/in" os=3 mode=100644; done
ze 't\011l\012r\015b\001e\033d\177/in' raw=1 os=3 mode=100644; ze 'bad\377\303/in' raw=1 os=3 mode=100644
zend > odd.zip
ARCS
A=$TMP/a

kt_test_section "002: a plain path"
opn "$A/a.zip"; is "the full form, and the folder that holds it" "$R" "0 @/a/a.zip//~@/a"
for f in '100%41.zip' 'a %.zip' '[a]$(touch hit)`touch hit`.zip' $'\320\237\321\200.zip'; do
    opn "$A/$f"; is "the name [$f] as it is, no % decoded" "$R" "0 @/a/${f//%/%25}//~@/a"
done
odd=("t	l"$'\n'"r"$'\r'"b"$'\001'"d"$'\177'.zip $'c\302\205.zip' 'a\b.zip' $'x\377y.zip')
want=('t%09l%0Ar%0Db%01d%7F.zip' $'c\302\205.zip' 'a\b.zip' $'x\377y.zip')
for i in "${!odd[@]}"; do
    if ! [[ -f $A/${odd[i]} ]]; then skip "the name [${want[i]}]" "no such name can be made here"; continue; fi
    opn "$A/${odd[i]}"; is "the name [${want[i]}]" "$R" "0 @/a/${want[i]}//~@/a"
    is "... in full" "$P" "$A/${want[i]}//"
    rd "$P"; r=$R; w='0 a.txt docs'
    # (p7zip does not find a file whose name is no UTF-8)
    if [[ ${odd[i]} == *$'\377'* && ${__TAR_7Z[how]-} == p7zip && $r != "$w" ]]; then w='1 it cannot be read as a zip archive'; fi
    c Source; is "... [${want[i]}] is read; Source is the file itself" "$r|$([ "$PL_" = "$A/${odd[i]}" ] && echo same)" "$w|same"
done
if (( WIN )); then
    w=$(cygpath -w "$A/a.zip") m=$(cygpath -m "$A/a.zip")
    opn "$w"; is 'Windows: `\` is read as `/`' "$PL_~$REPLY" "$m//~${m%/*}"
    obj; c Open "$w//docs"; is '... in the full form too' "$PL_" "$m//docs"
fi

kt_test_section "002: a full form"
obj; c Open "$A/a.zip//docs/img"; is "a folder in it" "$R" "0 @/a/a.zip//docs/img~@/a"
obj; c Open "$A/a.zip//d%6Fcs%2Fimg"; is "another spelling: the full form comes back" "$R" "0 @/a/a.zip//docs/img~@/a"
obj; c Open "$A/100%2541.zip//"; is "a % in the archive's name" "$R" "0 @/a/100%2541.zip//~@/a"
NO='1 this is no place in an archive'
for p in %41 %4 % %0a %00 %GG x%2 .. . a/.. ../a a/../b a/./b /etc docs/ a//.. %2E%2E %2E%2E/a docs%2F %2Fetc a%2F%2Fb; do
    [[ $p == a//.. || $p == %41 ]] && continue
    obj; c Open "$A/a.zip//$p"; is "the folder [$p] is refused" "$R" "$NO"
done
obj; c Open "$A/a%4.zip//docs"; is "a bad % in the file" "$R" "$NO"
left; is "a failed Open leaves nothing of the object" "$(grep -c "fmplug$ON" <<< "$R")" 0

kt_test_section "002: written another way"
for p in a.zip/docs a.zip/docs/img/ a.zip/ a.zip/docs//img a.zip/none '100%41.zip/x%y' "a.zip//docs"; do
    case $p in */docs) w=a.zip//docs ;; *img*) w=a.zip//docs/img ;; a.zip/) w=a.zip// ;; *none) w=a.zip//none ;; *) w=100%2541.zip//x%25y ;; esac
    obj; c Open "$A/$p"
    if [[ $p == a.zip//docs ]]; then is "(as it has to be)" "$R" "0 @/a/a.zip//docs~@/a"; else is "[$p], as the title has it: how to write it" "$R" "1 write it as @/a/$w"; fi
done
obj; c Open "$A/none/docs"; r=$R; obj; c Open "$A/a.zip/../none"; is "no archive above it; no place" "$r|${R%% *}" "1 the archive is not there|1"
w="0 @/a/a.zip//~@/a"
for p in "$TMP//a/a.zip" "$A//a.zip" "$TMP//a//a.zip" "$TMP///a////a.zip" "$TMP//a/a.zip//"; do obj; c Open "$p"; is "[${p#"$TMP"}]: the folder in front is none, one \`/\` for each" "$R" "$w"; done
obj; c Open "$TMP//a/a.zip//docs"; is "... with a folder" "$R" "0 @/a/a.zip//docs~@/a"
obj; c Open "$TMP//a"; is "a folder" "$R" "1 it is no regular file"

kt_test_section "002: no full path; roots"
FULL='1 the full path of an archive is wanted'
for p in a.zip ./a.zip '' a.zip//docs '~/a.zip' -x.zip; do obj; c Open "$p"; is "[$p]" "$R" "$FULL"; done
# (a file in a root cannot be made here: the test of the file and of its kind says yes)
eval "t_$(declare -f fv.fmarc._there)"; eval "t_$(declare -f tarchive.kindOf)"
fv.fmarc._there() { REPLY=''; }; tarchive.kindOf() { REPLY=name RESULT=zip; }
obj; c Open /a.zip; is "in the root" "$R" "0 /a.zip//~/"
obj; c Open //host/share/a.zip; is "//host/share" "$R" "0 //host/share/a.zip//~//host/share"
obj; c Open //host/share/a.zip//docs/x; is "... with a folder" "$R" "0 //host/share/a.zip//docs/x~//host/share"
c Has //host/share/a.zip//docs; is "... Has" "$R" 0
c Title //host/share/a.zip//docs; is "... Title" "$R" "0 //host/share/a.zip/docs"
c Source; is "... Source" "$R" "0 //host/share/a.zip"
obj; c Open C:/a.zip; if (( WIN )); then w='0 C:/a.zip//~C:/'; else w=$FULL; fi
is "the root of a drive, with its slash" "$R" "$w"
eval "$(declare -f t_fv.fmarc._there | sed '1s/t_//')"; eval "$(declare -f t_tarchive.kindOf | sed '1s/t_//')"

kt_test_section "002: Has"
obj; c Open "$A/100%41.zip"; B=$A/100%2541.zip
for p in "$B//:0" "$B//docs:0" "$B//docs/none:0" "$B:1" "$A/100%41.zip:1" "$B//docs/:1" "$B//..:1" "$B//d%6Fcs:1" "$B//p%0a:1" "$B//p%0A:0" \
    "$A/a.zip//:1" "$A//100%2541.zip//:1" ":1" "$B//x%:1" "$B///docs:1"; do
    c Has "${p%:*}"; is "Has ${p%:*}" "${R%% *}" "${p##*:}"
done

kt_test_section "002: every folder there and back"
opn "$A/odd.zip"; rd "$P"
is "the listing is taken" "${R%% *} ${#N_name[@]}" "0 16"
top=("${N_name[@]}") bad='' lines='' up='' has=''
for n in "${top[@]}"; do
    c Enter "$P" "$n"
    pl=$PL_
    if [[ $R != 0* || $pl == *[$'\001'-$'\037\177']* ]]; then lines+="[$n]:$R "; fi
    c Has "$pl"; if [[ $R != 0 ]]; then has+="[$n] "; fi
    rd "$pl"; if [[ $R != "0 in" ]]; then bad+="[$n]:$R "; fi
    c Title "$pl"; if ! [ "$PL_" = "$A/odd.zip/$n" ]; then bad+="title [$n]:$PL_ "; fi
    c Up "$pl"; if ! [ "$PL_" = "$P" ] || ! [ "$REPLY" = "$n" ]; then up+="[$n]:$R "; fi
    # (as from the history: a new object)
    k=$O; obj; c Open "$pl"; if ! [ "$PL_" = "$pl" ]; then bad+="open [$n]:$R "; fi
    c Close; O=$k; rd "$P"
done
is "Enter: a place of one line" "$lines" ''
is "... that Has takes" "$has" ''
is "... that Read, Title and Open know" "$bad" ''
is "Up: the place above and the name itself" "$up" ''
is "nothing of a name was run" "$(ls "$A/hit" "$TMP/hit" "$PWD/hit" 2>/dev/null)" ''
kt_test_log "002_Place.sh completed"
