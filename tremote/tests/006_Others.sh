#!/usr/bin/env bash
# Others - the other end: each sh that is here, the stat and readlink of other systems, a name that
# vanishes while the folder is read, one that cannot be looked at, many entries.
source "$(dirname "${BASH_SOURCE[0]}")/trm_testlib.sh"
t_init Others "$0" "$@"
REAL=$(type -P stat); GNU=0
if stat -c %f / >/dev/null 2>&1; then GNU=1; fi
F=(name kind size mode ld link)
TRemote.new r
r.Init host; r.Limit = 60
# stub NAME TEXT - a program NAME of the other end, in its folder $B
B=$TMP/bin
stub() { rm -rf -- "${B:?}"; mkdir "$B"; printf '#!/bin/sh\n%s\n' "$2" > "$B/$1"; chmod +x "$B/$1"; }

kt_test_section "006: each sh"
D=$TMP/d
mkdir "$D" "$D/sub" "$D/.dir" "$D/sub/deep"
for n in , 'a b' '*' "it's" $'li\nne' - -n .hid ..x 0 'q"u' '`x`' '$(x)' $'e\n'; do printf 1234567 > "$D/$n" 2>/dev/null; chmod 644 "$D/$n"; done
chmod 755 "$D/sub" "$D/.dir"
cp "$D/0" "$D/sub/deep/x"; chmod 600 "$D/0"
lns sub "$D/l1"; lns 0 "$D/l2"; lns $'x\ny' "$D/l3"; lns nope "$D/l4"
mkdir "$D/sub/empty"
list() {   # R = all that the other end says of D
    local a='' N=()
    call r.Connect; a=$R
    call r.List "$D" A; a+=" $R "; rows A "${F[@]}"; a+=$R
    call r.List "$D/sub/empty" A; a+=" $R ${#A_name[@]}"
    call r.Count "$D" N; a+=" $R"; N=(sub - 'l1' "it's" $'li\nne'); call r.Count "$D" N; a+=" $R"
    call r.List "$D/0" A; a+=" $R"; call r.List "$D/none" A; R="$a $R"
}
fs; r.Close; list; base=$R
P=$(cd -P "$D" && pwd)
w=$'$(x)|f|7|644||\n*|f|7|644||\n,|f|7|644||\n-|f|7|644||\n-n|f|7|644||\n..x|f|7|644||\n.dir|d||755||\n.hid|f|7|644||\n0|f|7|M0||\n`x`|f|7|644||\na b|f|7|644||'
w+=$'\ne<L>|f|7|644||\nit\'s|f|7|644||\nl1|l||M|1|sub\nl2|l||M||0\nl3|l||M|2|x<L>y\nl4|l||M|2|nope\nli<L>ne|f|7|644||\nsub|d||755||'
if (( GNU )); then a=$(stat -c %a "$D/0"); else a=$(stat -f %Lp "$D/0"); fi; w=${w/M0/"$a"}
q=$'\nq"u|f|7|644||'; w=${w/$'\nsub|d'/"$q"$'\nsub|d'}
b=$base; for m in 777 755; do b=${b//"|l||$m|"/"|l||M|"}; done
is "sh: all of it" "$b" "0 |old 0 20|$P $w 0 0|$P/sub/empty 0 0 15 4 4 105 0|old 0 4 3 1 28 0|old 1 no folder: $D/0 on host|gone 1 no such folder: $D/none on host|gone"
for s in dash bash 'bash --posix' 'busybox sh' ksh mksh yash zsh\ --emulate\ sh oksh posh; do
    if ! type -P "${s%% *}" >/dev/null || ! [[ $($s -c 'echo ok' 2>/dev/null) == ok ]]; then skip "$s" "not here"; continue; fi
    fs FS_SH="$s"; r.Close; list
    is "$s: the same" "$R" "$base"
done
stub readlink "if [ \"\$1\" = -- ] && [ \$# -gt 2 ]; then exit 1; fi; exec '$(type -P readlink)' \"\$@\""
fs FS_PATH="$B"; r.Close; list; is "a readlink for one link only: the same" "$R" "$base"
if (( GNU )); then
    # shellcheck disable=SC2016 # for the stub
    stub stat 'S="'"$REAL"'"
case "$1 $2" in "-f %z") exit 0 ;; "-f %Xp %Mp%03Lp %z %m") shift 2
"$S" -c "%f %a %s %Y" "$@" | { while read -r f a s t; do printf "%X %04d %s %s\n" "0x$f" "$a" "$s" "$t"; done; }
# (its status is that of a second look)
exec "$S" -c x "$@" >/dev/null ;; esac
exit 1'
    fs FS_PATH="$B"; r.Close; list; is "the stat of the BSDs: the same" "$R" "$base"
fi
stub stat 'exit 1'; fs FS_PATH="$B"; r.Close; r.Connect; A_name=(keep)
call r.List "$D" A; is "no stat that can be used" "$R ${A_name[*]}" '1 host has no stat, find or awk that can be used| keep'
N=(); call r.Count "$D" N; is "... counted" "$R" '1 host has no stat, find or awk that can be used|'
call r.IsReady; is "... the connection is the same" "$R" '0 old|old'

# (all that the text of the other end calls its own, in the environment of the login: what it makes of them must not get there)
e='env'; for n in kfm_nl kfm_g kfm_a kfm_f kfm_n {a..z} {A..Z}; do e+=" $n=12345"; done
stub stat "if env | grep '^[A-Za-z]=' | grep -qv '=12345\$'; then exit 1; fi; exec '$REAL' \"\$@\""
fs FS_SH="$e sh" FS_PATH="$B"; r.Close; list; is "a login that exports names of ours: the same" "$R" "$base"
fs FS_SH="env BASHOPTS=dotglob:failglob GLOBSORT=-size GLOBIGNORE=sub bash"; r.Close; list; is "a bash there with settings of its own: the same" "$R" "$base"

kt_test_section "006: what changes meanwhile"
V=$TMP/v
fill() { rm -rf -- "${V:?}"; mkdir "$V"; for n in , .hid .lost a b c gone z; do printf 12 > "$V/$n"; chmod 644 "$V/$n"; done; }
for g in gone , .hid 'gone , .lost z' ', .hid .lost a b c gone z'; do
    fill
    stub stat "case \$* in *\" $V\"*|*\" /\"*) ;; *) for f in $g; do rm -f \"$V/\$f\"; done ;; esac; exec '$REAL' \"\$@\""
    fs FS_PATH="$B"; r.Close; r.Connect
    call r.List "$V" A; w=(); for n in , .hid .lost a b c gone z; do if [[ " $g " != *" $n "* ]]; then w+=("$n"); fi; done
    rows A name size link; a=''; for n in "${w[@]}"; do a+="$n|2|"$'\n'; done
    is "gone before its stat: $g" "${R%$'\n'}" "${a%$'\n'}"
done
fill
stub stat "for f; do case \$f in b|./b|.hid|./.hid) exit 1 ;; esac; done; exec '$REAL' \"\$@\""
fs FS_PATH="$B"; r.Close; r.Connect; call r.List "$V" A; rows A name kind size mode
is "one that is there and cannot be looked at is not left out" "$R" $',|f|2|644\n.hid|o||\n.lost|f|2|644\na|f|2|644\nb|o||\nc|f|2|644\ngone|f|2|644\nz|f|2|644'
call r.Count "$V" N; is "... a count is PARTIAL then" "${R##* }" '1|old'

kt_test_section "006: many"
M=$TMP/m; mkdir "$M" "$M/f" "$M/f/sub"
( cd "$M/f" && for (( i = 0; i < 3000; i++ )); do : > "a file with the number $i"; done )
fs; r.Close; ms; a=$REPLY; call r.Connect; ms; kt_test_log "Start to the first answer: $(( REPLY - a )) ms"
ms; a=$REPLY; call r.List "$D" A; ms; kt_test_log "a folder of 20: $(( REPLY - a )) ms"
ms; a=$REPLY; call r.List "$M/f" A; ms; kt_test_log "3000 entries: $(( REPLY - a )) ms"
W=("$M/f"/*); W=("${W[@]##*/}")
mapfile -t W < <(printf '%s\n' "${W[@]}" | LC_ALL=C sort)
a=no; if [[ ${A_name[*]} == "${W[*]}" && ${#A_kind[@]} == 3001 && ${#A_link[@]} == 3001 && ${#A_ld[@]} == 3001 && ${A_kind[3000]} == d && ${#A_size[@]} == 3001 && ${#A_mtime[@]} == 3001 && ${#A_mode[@]} == 3001 ]]; then a=yes; fi
is "3001 entries: each of them, in order" "${R%%|*} $a" '0 3001 yes'
call r.Count "$M" N; is "... counted" "$R" '0 3000 2 0 0 0|old'
call r.Count "$M/f" W; is "... each by its name" "$R" '0 3000 1 0 0 0|old'
lns sub "$M/f/b link"; : > "$M/f/.dot"; rm "$M/f/a file with the number 7"
call r.List "$M/f" A; is "... with a link and a dot" "${R%%|*} ${A_name[0]} ${A_name[1]} ${A_ld[3000]}${A_link[3000]} ${A_name[3001]}" '0 3002 .dot a file with the number 0 1sub sub'
r.delete
t_done
