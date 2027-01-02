#!/usr/bin/env bash
# GetSshdExe - 016 once more with the ssh.exe of Windows.
source "$(dirname "${BASH_SOURCE[0]}")/trm_testlib.sh"
t_init GetSshdExe "$0" "$@"
source "$TRM_TESTS/trm_sshd.sh"
if real exe; then MANY=300; source "$TRM_TESTS/trm_getssh.sh"; fi
