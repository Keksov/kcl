#!/usr/bin/env bash
# LoginExe - 009 once more with the ssh.exe of Windows: the host key, a pass phrase, a jump host, settings of the user
# that would break the connection, an Esc.
source "$(dirname "${BASH_SOURCE[0]}")/trm_testlib.sh"
t_init LoginExe "$0" "$@"
source "$TRM_TESTS/trm_sshd.sh"
if real exe; then source "$TRM_TESTS/trm_login.sh" exe; fi
