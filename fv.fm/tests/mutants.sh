#!/usr/bin/env bash
# mutants.sh - the mutant harness for fv.fm.sh, tjob.sh and ttreecmp.sh (PLAN §10; the critic runs it,
# the gate does not: the name has no NNN_). Not a test file.
#
#   mutants.sh [-u UNIT] [-t TESTSDIR] LISTFILE [NAME...]
#
# LISTFILE: one mutant per line, three TAB-separated fields, '#' lines and
# blank lines skipped:
#
#   NAME <TAB> SED-EXPR <TAB> TESTFILE [TESTFILE...]
#
# (TESTFILEs are names in TESTSDIR, or in ../fileops/tests when TESTSDIR has no
# such file, space separated.) For each mutant (or the
# NAMEs given): fmt_mutate makes a scratch COPY of UNIT (default ../fv.fm.sh)
# through sed -e SED-EXPR, then each TESTFILE runs as `bash TESTFILE` with
# FM_UNIT_FILE=COPY in its environment: fm_testlib's fm_init loads the copy
# instead of the real unit (a UNIT named fv.fm.PART.sh, `-u ../fv.fm.copy.sh`, is a part of kfm's: all
# its files are copied, that one through sed, and COPY is the fv.fm.sh beside it), so a mutant reaches the tests that load the unit
# in-process (what bin/kfm children load is the real unit). A UNIT named tjob.sh
# (`-u …/kcl/tjob/tjob.sh`) is the job runner's: its copy goes by FM_TJOB_FILE, and fm_init
# loads it in place of the real one, after the real fv.fm.sh; one named ttreecmp.sh is the tree
# compare's, by FM_TTREECMP_FILE, the same way. The first test
# file that fails (status != 0, or MUT_TIMEOUT seconds, default 600) KILLS the
# mutant; all passing = SURVIVED (a weak test); an expression that changes
# nothing is marked "[no change]"; one of tjob.sh or ttreecmp.sh that changes only the lines of its head that
# fm_init does not load (FM_TJOB_HEAD) "[head: not loaded]", unless a file of kcl/tjob/tests (of
# kcl/ttreecmp/tests) ran (`-t …/kcl/tjob/tests`: those load the copy whole). One line per mutant:
#
#   KILLED   NAME  (FILE rc N: first [FAIL] line)
#   SURVIVED NAME  [no change]
#
# then a count. Status 0; 2 usage; 3 the real unit differs from the copy taken
# at the start (it never edits it: this checks). Scratch: one mktemp -d, removed
# at the end. Foreground only.

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fm_testlib.sh"

HERE=$FM_TESTS_DIR UNIT=$FM_TESTS_DIR/../fv.fm.sh TESTS=$FM_TESTS_DIR
while getopts u:t: o; do
    case $o in
        u) UNIT=$OPTARG ;;
        t) TESTS=$OPTARG ;;
        *) exit 2 ;;
    esac
done
shift $((OPTIND - 1))
LIST=${1-}
if [[ -z $LIST || ! -f $LIST || ! -f $UNIT || ! -d $TESTS ]]; then
    echo 'usage: mutants.sh [-u UNIT] [-t TESTSDIR] LISTFILE [NAME...]' >&2
    exit 2
fi
shift
# (kk.unit wants the copy's name to be the unit's)
NAME=fv.fm.sh HOOK=FM_UNIT_FILE
if [[ ${UNIT##*/} == fv.fm.*.sh ]]; then NAME=${UNIT##*/}; fi
if [[ ${UNIT##*/} == tjob.sh ]]; then NAME=tjob.sh HOOK=FM_TJOB_FILE
elif [[ ${UNIT##*/} == ttreecmp.sh ]]; then NAME=ttreecmp.sh HOOK=FM_TTREECMP_FILE; fi
SCR=$(mktemp -d "${TMPDIR:-/tmp}/fm-mut.XXXXXX") || exit 2
trap 'rm -rf -- "$SCR"' EXIT
cp -- "$UNIT" "$SCR/orig.sh" || exit 2
TMO=()
if type -P timeout >/dev/null; then TMO=(timeout -k 10 "${MUT_TIMEOUT:-600}"); fi

killed=0 survived=0 n=0
while IFS=$'\t' read -r name expr files; do
    [[ -z $name || $name == '#'* ]] && continue
    if (( $# )); then
        want=0
        for a; do [[ $a == "$name" ]] && want=1; done
        (( want )) || continue
    fi
    n=$((n + 1))
    mkdir -p -- "$SCR/m$n"
    if [[ $HOOK == FM_UNIT_FILE ]]; then cp -- "${UNIT%/*}"/fv.fm*.sh "$SCR/m$n/" || exit 2; fi
    cp=$SCR/m$n/$NAME
    fmt_mutate "$UNIT" "$expr" "$cp"
    case $? in 0) note='' ;; 3) note=' [no change]' ;; *) echo "ERROR    $name  (sed failed)"; continue ;; esac
    if [[ -z $note && $HOOK != FM_UNIT_FILE ]] && cmp -s <(grep -vE "$FM_TJOB_HEAD" "$UNIT") <(grep -vE "$FM_TJOB_HEAD" "$cp"); then note=' [head: not loaded]'; fi
    if [[ $HOOK == FM_UNIT_FILE ]]; then cp=$SCR/m$n/fv.fm.sh; fi
    verdict=SURVIVED why=''
    for f in $files; do
        f=$TESTS/$f
        [[ -f $f ]] || f=$HERE/../fileops/tests/${f##*/}
        env -u KK_OUTPUT_COUNTS "$HOOK=$cp" ${TMO[@]+"${TMO[@]}"} bash "$f" > "$SCR/m$n/out" 2>&1 < /dev/null
        rc=$?
        if [[ $note == *head:* && $(cd "${f%/*}" && pwd) == */"${NAME%.sh}"/tests ]]; then note=''; fi
        if (( rc )); then
            l=$(grep -a -m1 -F '[FAIL]' "$SCR/m$n/out")
            verdict=KILLED why="  (${f##*/} rc $rc: ${l:0:100})" note=''
            break
        fi
    done
    if [[ $verdict == KILLED ]]; then killed=$((killed + 1)); else survived=$((survived + 1)); fi
    printf '%-8s %s%s%s\n' "$verdict" "$name" "$why" "$note"
done < "$LIST"
printf 'mutants: %d, killed %d, survived %d\n' "$n" "$killed" "$survived"
if ! cmp -s "$UNIT" "$SCR/orig.sh"; then echo 'mutants.sh: THE REAL UNIT CHANGED' >&2; exit 3; fi
exit 0
