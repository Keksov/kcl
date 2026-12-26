#!/usr/bin/env bash
# 016_Adaptive_Growth.sh - Test Adaptive Growth
# Auto-migrated to ktests framework

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
KTESTS_LIB_DIR="$SCRIPT_DIR/../../../ktests"
source "$KTESTS_LIB_DIR/ktest.sh"

# Source tlist module
TLIST_DIR="$SCRIPT_DIR/.."
source "$TLIST_DIR/tlist.sh"

# Extract test name from filename
TEST_NAME="$(basename "$0" .sh)"
kt_test_init "$TEST_NAME" "$SCRIPT_DIR" "$@"

kt_test_section "016: Adaptive Growth"

# Test: Small array growth (fixed to 4)
kt_test_start "Small array growth"
TList.new testlist
capacity_before=$(testlist.capacity)
testlist.Add "item1"
capacity_after=$(testlist.capacity)
if [[ "$capacity_before" == "0" && "$capacity_after" == "4" ]]; then
    kt_test_pass "Small array grew to fixed capacity 4"
else
    kt_test_fail "Small array growth failed: $capacity_before -> $capacity_after"
fi
testlist.delete

# Test: Medium array growth (2x multiplier)
kt_test_start "Medium array growth"
TList.new testlist
# Fill to capacity
for i in {1..8}; do
    testlist.Add "item$i"
done
capacity_before=$(testlist.capacity)
testlist.Add "trigger_growth"
capacity_after=$(testlist.capacity)
expected=$((capacity_before * 2))
if [[ "$capacity_after" == "$expected" ]]; then
    kt_test_pass "Medium array grew 2x: $capacity_before -> $capacity_after"
else
    kt_test_fail "Medium array growth failed: expected $expected, got $capacity_after"
fi
testlist.delete

# Test: Large array growth (1.5x multiplier)
kt_test_start "Large array growth"
TList.new testlist
# Fill to large size (>16)
for i in {1..16}; do
    testlist.Add "item$i"
done
capacity_before=$(testlist.capacity)
testlist.Add "trigger_large_growth"
capacity_after=$(testlist.capacity)
expected=$((capacity_before + capacity_before / 2))
if [[ "$capacity_after" == "$expected" ]]; then
    kt_test_pass "Large array grew 1.5x: $capacity_before -> $capacity_after"
else
    kt_test_fail "Large array growth failed: expected $expected, got $capacity_after"
fi
testlist.delete

# Test: Growth during Insert
kt_test_start "Growth during Insert"
TList.new testlist
testlist.Add "existing"
capacity_before=$(testlist.capacity)
testlist.Insert 1 "inserted"
capacity_after=$(testlist.capacity)
if [[ "$capacity_after" -ge "2" ]]; then
    kt_test_pass "Insert triggered appropriate growth: $capacity_before -> $capacity_after"
else
    kt_test_fail "Insert growth failed: $capacity_before -> $capacity_after"
fi
testlist.delete

# Test: No unnecessary growth
kt_test_start "No unnecessary growth"
TList.new testlist
testlist.Add "item1"
capacity_after_add=$(testlist.capacity)
testlist.Clear
capacity_after_clear=$(testlist.capacity)
if [[ "$capacity_after_clear" == "0" ]]; then
    kt_test_pass "Clear properly reset capacity"
else
    kt_test_fail "Clear did not reset capacity: $capacity_after_clear"
fi
testlist.delete

# Test: Expand (FPC: room for more, the items as they were)
kt_test_start "Expand: the capacity grows as Grow makes it, the items stay"
TList.new testlist
caps=""
for i in 1 2 3 4 5; do testlist.Expand; caps+=" $(testlist.capacity)"; done
testlist.Add a; testlist.Add b
testlist.Expand; rc=$?
testlist.Get 0; first="$RESULT"
testlist.Get 1
if [[ "$caps" == " 4 8 16 24 36" && "$rc:$(testlist.capacity):$(testlist.count):$first:$RESULT" == "0:54:2:a:b" ]]; then
    kt_test_pass "Expand:$caps"
else
    kt_test_fail "Expand:$caps, then $rc:$(testlist.capacity):$(testlist.count):$first:$RESULT"
fi

# Test: Find is a stub here (TStringList has the real one)
kt_test_start "Find: rc 1, nothing printed, the list untouched"
out=$(testlist.Find a 2>/dev/null); rc=$?
if [[ "$rc:$out:$(testlist.count)" == "1::2" ]]; then
    kt_test_pass "Find is a stub"
else
    kt_test_fail "Find: $rc:$out:$(testlist.count)"
fi
testlist.delete

kt_test_log "016_Adaptive_Growth.sh completed"
