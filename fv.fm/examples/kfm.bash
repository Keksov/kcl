# kfm.bash — `fm`, the shell function that runs kfm and leaves your shell in
# the folder kfm's active panel showed at its end (fm PLAN §7.5, Q2: kfm runs
# commands in a child, so it cannot change your shell's folder itself).
# Source it from your ~/.bashrc, with kbool's bin/ on PATH:
#
#   source /path/to/kbool/kcl/fv.fm/examples/kfm.bash
#   fm                  # kfm in the current folder; F10 / Alt+X: you are
#                       # in the folder of the active panel
#   fm DIR1 [DIR2]      # any kfm arguments
#
# kfm --cwd-file FILE writes the active panel's folder and a NUL into FILE
# whenever it changes, so a quit by F10 / Alt+X, a `kill -INT` / `-TERM` and
# the end of the keys all leave it there; a refusal (bad options: 255) writes
# nothing and the shell stays. The status is kfm's; a shell under `set -e`
# is not ended by it.

fm() {
    local f rc=0 d=''
    f=$(mktemp "${TMPDIR:-/tmp}/kfm.XXXXXX") || return
    command kfm --cwd-file "$f" "$@" || rc=$?
    if [[ -s $f ]]; then
        IFS= read -r -d '' d < "$f" || :
        if [[ -d $d ]]; then cd -- "$d" || :; fi
    fi
    rm -f -- "$f"
    return "$rc"
}
