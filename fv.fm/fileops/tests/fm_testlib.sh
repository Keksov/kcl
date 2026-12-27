#!/usr/bin/env bash
# fm_testlib.sh - fv.fm's test lib (../../tests/fm_testlib.sh) for the suite in
# this folder: the fixture folders of its tests are made here (FM_SUITE_DIR),
# where its runner looks for them. FM_TESTS_DIR stays fv.fm/tests.

FM_SUITE_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$FM_SUITE_DIR/../../tests/fm_testlib.sh"
