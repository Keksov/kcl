#!/usr/bin/env bash
# Test runner for fv.fmsftp (servers in the panels of kfm) using ktests framework.
# A suite of its own: kfm's own takes long enough on the CI runners.

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
exec "$SCRIPT_DIR/../../../ktests/ktests.sh" "$SCRIPT_DIR" "fv.fmsftp Test Suite" "$@"
