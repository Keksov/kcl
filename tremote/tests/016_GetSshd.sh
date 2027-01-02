#!/usr/bin/env bash
# GetSshd - Get over a real sshd: every odd name, 9 MB, 3000 files, an empty file and an empty folder, links, an Esc.
source "$(dirname "${BASH_SOURCE[0]}")/trm_testlib.sh"
t_init GetSshd "$0" "$@"
source "$TRM_TESTS/trm_sshd.sh"
if real any; then source "$TRM_TESTS/trm_getssh.sh"; fi
