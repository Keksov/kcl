#!/usr/bin/env bash
# Test runner for fv.fmarc (archives in kfm's panels) using ktests framework.
# A suite of its own: kfm's own takes long enough on the CI runners.

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
exec "$SCRIPT_DIR/../../../ktests/ktests.sh" "$SCRIPT_DIR" "fv.fmarc Test Suite" "$@"
