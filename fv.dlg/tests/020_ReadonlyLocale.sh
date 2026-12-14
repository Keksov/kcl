#!/usr/bin/env bash
# 020_ReadonlyLocale.sh — the gauge's stdin reads for a caller whose LC_ALL
# is readonly (kcl docs/dev/archive/ro-lcall/PLAN.md, rows 1-2). The reads take an
# `LC_ALL=C` prefix; a prefix assignment to a readonly LC_ALL prints
# "readonly variable" and, under `set -e`, ends the shell — inside the read
# loop's `2>/dev/null` too (014's RA-1 rows run without set -e). There the
# reads run without the prefix, in the caller's locale. In a child "$BASH"
# that makes LC_ALL readonly itself (readonly does not cross exec) and sets
# `set -e` + inherit_errexit before the unit is loaded:
#   * readonly C and C.UTF-8, each read mode — line (bash 5.3+, timed line
#     reads), split (bash < 5.3: `-n 1` bytes, then `-n 4096` slices; forced
#     with __FV_DL_NSPLIT=1) and file (a regular file, untimed): the gauge
#     reads its percentages and its XXX prompt (rc 0, 50, hello), the shell
#     goes on, nothing on stderr.

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fvdlg_testlib.sh"
fvdl_init "$(basename "$0" .sh)" "$@"
TMP=$FVW_TMP

kt_test_section "020: the gauge under a readonly LC_ALL and set -e"

printf '10\n40\nXXX\n50\nhello\nXXX\n' > "$TMP/g.in"
cat > "$TMP/ro.sh" <<'EOF'
export KBOOL_IMAGE=off
readonly LC_ALL=$3
set -e; shopt -s inherit_errexit
source "$1" || exit 9
if [[ $2 == split ]]; then __FV_DL_NSPLIT=1; fi
rc=0
if [[ $2 == file ]]; then
    fv.dlg.run --fv-headless --fv-out /dev/null --gauge 'Ro' 0 0 < "$4" || rc=$?
else
    fv.dlg.run --fv-headless --fv-out /dev/null --gauge 'Ro' 0 0 < <(printf '10\n'; sleep 0.2; printf '40\nXXX\n50\nhello\nXXX\n'; sleep 0.2) || rc=$?
fi
echo "rc=$rc pct=${__FV_DL_G[pct]} text=${__FV_DL_G[text]} in=${__FV_DL_G[in]}"
EOF
for L in C C.UTF-8; do
    for mode in line split file; do
        out=$(unset LC_ALL LC_CTYPE LANG; "$BASH" "$TMP/ro.sh" "$FVDL_TESTS_DIR/../fv.dlg.sh" "$mode" "$L" "$TMP/g.in" 2>"$TMP/ro.err")
        err=$(<"$TMP/ro.err")
        want="rc=0 pct=50 text=hello in=$mode"
        # (bash 5.1 / 5.2 read a pipe in split mode whatever was asked)
        if [[ $mode == line && $out == *' in=split' ]]; then want="rc=0 pct=50 text=hello in=split"; fi
        kt_test_start "readonly LC_ALL=$L + set -e, $mode read: the gauge reads its percentages and prompt (rc 0, 50, hello); the shell goes on; stderr empty"
        if [[ $out == "$want" && -z $err ]]; then kt_test_pass ok
        else kt_test_fail "out [$out] want [$want] err [$(head -c 300 <<< "$err")]"; fi
    done
done

kt_test_log "020_ReadonlyLocale.sh completed"
