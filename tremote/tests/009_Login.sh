#!/usr/bin/env bash
# Login - over a real sshd with the ssh of this system: the host key, a pass phrase, a jump host, settings of the user
# that would break the connection, an Esc.
source "$(dirname "${BASH_SOURCE[0]}")/trm_testlib.sh"
t_init Login "$0" "$@"
source "$TRM_TESTS/trm_sshd.sh"
if real own; then source "$TRM_TESTS/trm_login.sh" own; fi
