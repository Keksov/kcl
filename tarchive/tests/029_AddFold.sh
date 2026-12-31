#!/usr/bin/env bash
# AddFold - addJob where the file system takes `A` and `a` for one name, on every
# system: refused is what would lie below something that is no folder there; and
# names that Windows takes for others.
source "$(dirname "${BASH_SOURCE[0]}")/tar_testlib.sh"
t_init AddFold "$0" "$@"
source "$(dirname "${BASH_SOURCE[0]}")/../../ttreecmp/ttreecmp.sh"
# (all of the file, not indented)
if gnutar "adding to a tar"; then
cd "$TMP" || exit 1
umask 022
added
f3 F/x > p.Fx; hd F/ 5 0 '' > p.Fd; f3 D/F/x > p.DFx; f3 G > p.G; hd G 2 0 q > p.Gl; hd G/ 5 0 '' > p.Gd; hd D 2 0 q > p.Dl; f3 d/x > p.dx
mkdir -p 6/g 7; echo 1 > 6/g/y; echo 1 > 7/G
WAS=$__TAR_FOLD

kt_test_section "029: a file beside a folder, a folder beside a file"
# fold WHAT WANT OLD INTO PATH...: refused where names fold, and why; and elsewhere not
fold() {
    local what=$1 want="1 $2, which is no folder" old=$3 into=$4 n
    shift 4
    N=(); for n; do N+=("${n##*/}"); done
    man M "${@/#/$TMP/}"
    for __TAR_FOLD in 1 0; do
        # shellcheck disable=SC2086 # words
        old $old
        rm -f "$O"; W=(old)
        call addJob t.tar A "$TMP/${1%/*}" N "$into" M "$L" "$O" W
        is "$what: fold=$__TAR_FOLD" "$R" "$want"
        want="0 $#"
    done
    __TAR_FOLD=$WAS
}
fold "a file to a folder" "F/x: it would be below f" "z Fd Fx" '' 1/f
fold "... without an entry" "F/x: it would be below f" "z Fx" '' 1/f
fold "... in a folder" "D/F/x: it would be below D/f" "z DFx" D 1/f
fold "a folder to a file" "g/y: it would be below G" "z G" '' 6/g
fold "... to a link" "g/y: it would be below G" "Gl z" '' 6/g
fold "... to a folder that was a link" "g/y: it would be below G" "Gl Gd z" '' 6/g
fold "into a folder beside a link" "d/f: it would be below D" "d Dl" d 1/f
fold "a folder and a file, both new" "g/y: it would be below G" "z" '' 6/g 7/G

kt_test_section "029: what is none the worse"
__TAR_FOLD=1
ok "a file beside a file" "z up2" "z up2" 1 '' f
ok "a folder beside a folder" "z Gd" "z Gd" 6 '' g
f3 g/x > p.gx; ok "what was unsafe before" "Gl gx z" "gx z" 7 '' G
ok "a file for a folder: what was in that goes" "z d din" "z" 2 '' d
ok "the file goes, a folder comes" "f z" "z" 2 '' f
__TAR_FOLD=$WAS

kt_test_section "029: names like a drive's"
mkdir -p 8/c:d; echo 1 > 8/c:x; echo 1 > 8/c:d/y; echo 1 > 8/c:
N=(c:x); man M "$TMP/8/c:x"; old z d; W=(old); rm -f "$O"
if (( WIN )); then
    E="1 c:x: it could not be unpacked again under this name on Windows old"
    call addJob t.tar A "$TMP/8" N '' M "$L" "$O" W; is "refused at the top" "$R ${W[*]}" "$E"
    call createJob tar "$TMP/8" N "$L" "$O" W; is "... of a new archive" "$R ${W[*]}" "$E"
else ok "at the top" "z d" "z d" 8 '' c:x c:d c:; fi
ok "in a folder they keep it" "z d" "z d" 8 d c:x c:d c:
rows B name; is "... as they are" "$R" $'d\nz\nd/c:\nd/c:d\nd/c:x\nd/c:d/y'
fi
kt_test_log "029_AddFold.sh completed"
