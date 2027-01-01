#!/usr/bin/env bash
# part11_prep.sh - sourced by the scenarios of LIVE_FM part 11 after the session block: the folders and files of the part,
# settings of its own in the run folder, and st.sh, which writes what the disk and the archive hold into $R/NAME
case ${T-} in
*/Temp/kfmlive)
    export T R KFM_SETTINGS="$R/settings"
    rm -rf "${T:?}/arc"
    mkdir -p "$T/arc/from/docs/deep" "$T/arc/to"
    for i in {1..9}; do printf 'file %s\n' "$i" > "$T/arc/from/docs/f$i.txt"; done
    printf 'deep\n' > "$T/arc/from/docs/deep/one.txt"
    printf 'hello\n' > "$T/arc/from/note one.txt"
    printf 'привет\n' > "$T/arc/from/файл.txt"
    head -c 60M /dev/urandom > "$T/arc/from/big.dat"
    cat > "$R/st.sh" <<'S'
Z=$(type -P 7z || echo "$PROGRAMFILES/7-Zip/7z.exe")
{
    echo "== from"; (cd "$T/arc/from" && find . -type f ! -name big.dat -exec cksum {} + | LC_ALL=C sort -k 3; ls -l big.dat)
    echo "== to"; ls -lA "$T/arc/to"
    for a in "$T/arc/to"/*.zip; do echo "== $a"; "$Z" t "$(cygpath -m "$a")" | tr -d '\r' | grep -E 'Everything|rror'; "$Z" l -ba -sccUTF-8 "$(cygpath -m "$a")" | tr -d '\r' | cut -c21-; done
    for a in "$T/arc/to"/*.tar.gz; do if [[ -f $a ]]; then echo "== $a"; tar -tzvf "$a"; fi; done
} > "$R/$1.part" 2>&1
mv "$R/$1.part" "$R/$1"
S
    echo READY > "$R/prep.txt" ;;
*) echo "no session block: T=${T-}" ;;
esac
