#!/usr/bin/env bash
# fm_srclib.sh - what 059_PluginSource.sh and 062_PluginSourceLeft.sh share: the
# fixture of the folder of files, the spies, the steps. Not a test file.
# Sourced after fm_tstlib.sh.

MSG0=1
X=$TMP/x
L=$X R=$D2
export VISUAL= EDITOR=true
TOPEN='refused: a panel has the file of that name in the target open'
ISOPEN='a panel has this file open'
HAS='it holds a file that a panel has open'

# what is opened or asked, each noted; the overwrite question answered with
# `Overwrite all`, a command not run; each row of the error list noted
for f in fv.fm._confirm fv.fm._cpDlg tjob.hold; do
    eval "t_$(declare -f "$f")"
    eval "$f() { printf '%s|' $f >> \"\$TMP/z.started\"; t_$f \"\$@\"; }"
done
fv.fm._cfDlg() { printf 'ask %s|' "$1" >> "$TMP/z.started"; REPLY=1; }
fv.fm._exec() { printf '%s|' "$3" >> "$TMP/z.exec"; }
eval "t_$(declare -f fv.fm.errAdd)"
fv.fm.errAdd() { printf '%s=%s|' "${1#"$X"/}" "${2-}" >> "$TMP/z.err"; t_fv.fm.errAdd "$@"; }

# mk — X anew: a.zip (the file a plugin stands on), b, c; d/e/y.zip; t with the
# same three names, old; t2 empty
mk() {
    mk_fx
    rm -rf -- "$X"
    fmt_tree "$X" f:a.zip=ZIP f:b=B f:c=C f:d/e/y.zip=Y f:t/a.zip=OLD f:t/b=old f:t/c=old d:t2 >/dev/null
}
# go STEP... — runp on a fresh fixture; STARTED, EXEC, ERRS, ROWSN (the rows at
# the end of the run, when a step wrote them)
go() {
    fresh
    mk
    rm -f -- "$TMP"/z.*
    runp "$@"
    rd STARTED "$TMP/z.started"
    rd EXEC "$TMP/z.exec"
    rd ERRS "$TMP/z.err"
    rd ROWSN "$TMP/z.rows"
}
cont() { local c=''; { IFS= read -r -d '' c < "$1"; } 2>/dev/null; [[ $c == "$2" ]]; }
# op FILE [N] — the steps that open the plugin in panel N (1) standing on FILE
op() { OP=("run T_BASE=\$P T_SRC=$(printf '%q' "$1")" "run po ${2-1} tst x"); }
NOSRC=('run T_BASE=$P T_SRC=' 'run po 1 tst x')
ROWSNOW='run printf %s "${#__FV_FM_SRP[@]}" > "$TMP/z.rows"'
f0() { printf 'run fv.fm._focus 0 %q' "$1"; }
