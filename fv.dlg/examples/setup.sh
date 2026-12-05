#!/usr/bin/env bash
# setup.sh — the kcl fv.dlg example: a "set up a server" script that asks for a
# host, a password, a list of packages and a confirmation, with whiptail-style
# dialogs on Free Vision. Copy it and change the questions.
#
#   bash kcl/fv.dlg/examples/setup.sh                 # live, in this terminal
#   bash kcl/fv.dlg/examples/setup.sh --headless      # no terminal (tests, CI)
#
# How it works (kcl/fv.dlg/README.md has the details):
#   * fv.dlg.begin ... fv.dlg.end is ONE session: one screen for all the
#     questions, so nothing flashes between them;
#   * fv.dlg.run QUESTION leaves the answer in $RESULT (the typed text, the
#     chosen tag), a checklist's tags also in the array FV_DLG_TAGS, and
#     returns 0 for OK / Yes, 1 for Cancel / No, 255 for Esc (or an error);
#   * Cancel or Esc at any step: the session ends, one line goes to stderr,
#     the script exits with status 1. At the end the answers are printed on
#     stdout (the password: its length only, never the text).
#
# The same questions from a plain sh script (any language) use the COMMAND
# face, bin/fvdlg of kbool, with whiptail's answer-on-stderr swap or --stdout:
#   host=$(fvdlg --inputbox 'Host:' 0 0 localhost 3>&1 1>&2 2>&3) || exit 1
#   pass=$(fvdlg --stdout --passwordbox 'Password:' 0 0) || exit 1
#   fvdlg --yesno 'Install now?' 0 0 || exit 1       # the answer is the status
# (each call is its own screen there; a session needs the bash face above).
#
# LIVE (the default) turns the terminal on and gives it back as it was when the
# script ends.
#
# HEADLESS (--headless, or FV_APP_HEADLESS=1 in the environment) touches no
# terminal: the keys come from a file (--keys FILE: the bytes a terminal sends;
# without --keys a built-in script that answers every question), the frames go
# to --out FILE (default /dev/null), the size is --size WxH (default 80x24). A
# key file that ends early is Esc for the question it ends at.

SETUP_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SETUP_DIR/../../../kbool.sh" || exit 1
kk.uses fv.dlg || exit 1

usage() { sed -n '2,33p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'; }

HEADLESS=${FV_APP_HEADLESS:-0} KEYS='' OUT=/dev/null SIZE=80x24
while (( $# )); do
    case $1 in
        --headless) HEADLESS=1 ;;
        --keys)     KEYS=${2:?--keys needs a file}; shift ;;
        --keys=*)   KEYS=${1#*=} ;;
        --out)      OUT=${2:?--out needs a file}; shift ;;
        --out=*)    OUT=${1#*=} ;;
        --size)     SIZE=${2:?--size needs WxH}; shift ;;
        --size=*)   SIZE=${1#*=} ;;
        -h|--help)  usage; exit 0 ;;
        *)          echo "setup.sh: unknown option '$1' (see --help)" >&2; exit 2 ;;
    esac
    shift
done
[[ $HEADLESS == 1 ]] || HEADLESS=0
if (( ! HEADLESS )) && [[ -n $KEYS || $SIZE != 80x24 ]]; then
    echo "setup.sh: --keys and --size are for --headless (live: the terminal's keys and size)" >&2; exit 2
fi

# the built-in headless script: host, password, a checklist selection, Yes, OK
script() {
    local e=$'\e'
    REPLY='example.org'$'\r'                      # the host (typing replaces 'localhost')
    REPLY+='s3cret'$'\r'                          # the password
    REPLY+="$e[B $e[B$e[B$e[B "$'\r'              # checklist: Down Space (postgresql), Down x3 Space (htop), Enter
    REPLY+=$'\r'                                  # "Install now?": Enter is the default, Yes
    REPLY+=$'\r'                                  # the closing message: OK
}

begin=(--backtitle 'Server setup')
if (( HEADLESS )); then
    if ! [[ $SIZE == +([0-9])x+([0-9]) ]]; then
        echo "setup.sh: --size must be WxH, got '$SIZE'" >&2; exit 2
    fi
    if [[ -z $KEYS ]]; then
        KEYS=$(mktemp "${TMPDIR:-/tmp}/fvsetup.XXXXXX") || exit 1
        trap 'rm -f "$KEYS"' EXIT
        script
        printf '%s' "$REPLY" > "$KEYS"
    fi
    [[ -r $KEYS ]] || { echo "setup.sh: cannot read the key file '$KEYS'" >&2; exit 2; }
    begin+=(--fv-headless --fv-keys "$KEYS" --fv-size "$SIZE" --fv-out "$OUT")
fi

# ---- the questions ---------------------------------------------------------------
# cancelled STEP — leave the session first (the terminal comes back), then say so
cancelled() {
    fv.dlg.end
    echo "setup.sh: cancelled at the $1 question" >&2
    exit 1
}

fv.dlg.begin "${begin[@]}" || { echo "setup.sh: cannot start the dialogs (no terminal? try --headless)" >&2; exit 1; }

# 0 0 = the size that fits the text; the last word is the proposed answer
fv.dlg.run --title Host --inputbox 'Host to set up:' 0 0 localhost || cancelled host
host=${RESULT:-localhost}

fv.dlg.run --title Password --passwordbox "Password for admin@$host:" 0 0 || cancelled password
password=$RESULT

# TAG ITEM STATUS per row; the chosen tags come back in FV_DLG_TAGS (Space marks)
fv.dlg.run --title Packages --checklist 'Install:' 0 0 0 \
    nginx 'Web server' on  postgresql Database off  redis Cache off \
    git 'Version control' on  htop 'Process viewer' off || cancelled packages
packages=("${FV_DLG_TAGS[@]}")
printf -v list '%s, ' "${packages[@]}"
list=${list%, }

# a summary in the question; \n is a newline (two characters, as in whiptail)
fv.dlg.run --title Confirm --yesno "Host: $host\nPassword: ${#password} characters\nPackages: ${list:-none}\n\nInstall now?" 0 0 || cancelled confirmation

fv.dlg.run --title Done --msgbox "Setting up $host ..." 0 0
fv.dlg.end

# ---- the answers -----------------------------------------------------------------
printf -v list '%s,' "${packages[@]}"
printf 'host=%s packages=%s confirmed=yes\n' "$host" "${list%,}"
printf 'password_length=%d\n' "${#password}"
exit 0
