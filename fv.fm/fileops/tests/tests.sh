#!/usr/bin/env bash
# Test runner for fv.fm's file operations (jobs, mkdir, delete, copy, move,
# conflicts, long names) using ktests framework. A suite of its own: on the
# Windows runtimes all of fv.fm's tests in one suite came near the CI gate's
# time limit for a suite. The rest is ../../tests; a number is used once in
# both folders.

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
exec "$SCRIPT_DIR/../../../../ktests/ktests.sh" "$SCRIPT_DIR" "fv.fm File Operations Test Suite" "$@"
