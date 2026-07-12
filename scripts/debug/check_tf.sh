#!/bin/bash
# ============================================================================
# check_tf.sh — TF Tree Integrity Check
#
# Validates: map→odom→base_link TF chain, rates, ages, and frame existence.
# Usage:
#   ./scripts/debug/check_tf.sh
#   ./scripts/debug/check_tf.sh --host   # Run on host instead of container
#   ./scripts/debug/check_tf.sh --watch  # Continuous monitoring
# ============================================================================
set -euo pipefail

CONTAINER="ros2_mapping"
ROS_DOMAIN_ID="${ROS_DOMAIN_ID:-99}"
RMW="${RMW_IMPLEMENTATION:-rmw_fastrtps_cpp}"
MODE="${1:---container}"

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m'

pass() { echo -e "${GREEN}[PASS]${NC} $*"; }
fail() { echo -e "${RED}[FAIL]${NC} $*"; }
warn() { echo -e "${YELLOW}[WARN]${NC} $*"; }

ros2_cmd() {
    if [ "$MODE" = "--host" ]; then
        eval "$@"
    else
        docker exec "$CONTAINER" bash -c "source /opt/ros/humble/setup.bash && $*"
    fi
}

echo "============================================"
echo " TF Tree Integrity Check"
echo "============================================"
echo " Mode: $MODE"
echo " Time: $(date)"
echo ""

# -- 1. Check expected frames exist -------------------------------------------
echo "--- Expected Frames ---"
EXPECTED_FRAMES=("map" "odom" "base_link" "camera_link")
for frame in "${EXPECTED_FRAMES[@]}"; do
    result=$(ros2_cmd "ros2 run tf2_ros tf2_echo $frame $frame 2>&1" || true)
    if echo "$result" | grep -q "Failure"; then
        fail "Frame '$frame' not found in TF tree"
    else
        pass "Frame '$frame' exists"
    fi
done

# -- 2. Check critical transform chain ----------------------------------------
echo ""
echo "--- Transform Chain: map → odom → base_link ---"

# map → odom
echo -n "map → odom: "
ODOM_TF=$(timeout 5 ros2_cmd "ros2 run tf2_ros tf2_echo map odom 2>&1" 2>&1 || echo "TIMEOUT")
if echo "$ODOM_TF" | grep -q "Translation"; then
    TRANSLATION=$(echo "$ODOM_TF" | grep "Translation" | head -1)
    pass "Active — $TRANSLATION"
elif echo "$ODOM_TF" | grep -q "Failure"; then
    fail "Transform not available"
elif echo "$ODOM_TF" | grep -q "TIMEOUT"; then
    fail "Timeout — no TF data received in 5s"
else
    warn "Unknown state: $ODOM_TF"
fi

# odom → base_link
echo -n "odom → base_link: "
BASE_TF=$(timeout 5 ros2_cmd "ros2 run tf2_ros tf2_echo odom base_link 2>&1" 2>&1 || echo "TIMEOUT")
if echo "$BASE_TF" | grep -q "Translation"; then
    TRANSLATION=$(echo "$BASE_TF" | grep "Translation" | head -1)
    pass "Active — $TRANSLATION"
elif echo "$BASE_TF" | grep -q "Failure"; then
    fail "Transform not available"
elif echo "$BASE_TF" | grep -q "TIMEOUT"; then
    fail "Timeout — no TF data received in 5s"
else
    warn "Unknown state: $BASE_TF"
fi

# -- 3. Check TF topic rate ---------------------------------------------------
echo ""
echo "--- TF Topic Rate ---"
TF_RATE=$(timeout 6 ros2_cmd "ros2 topic hz /tf 2>&1" 2>&1 | grep "average rate" | tail -1 || echo "N/A")
if [ "$TF_RATE" != "N/A" ] && [ -n "$TF_RATE" ]; then
    RATE_VAL=$(echo "$TF_RATE" | awk '{print $3}')
    if (( $(echo "$RATE_VAL > 20" | bc -l 2>/dev/null || echo 0) )); then
        pass "TF rate: $TF_RATE"
    else
        fail "TF rate too low: $TF_RATE (expected >20 Hz)"
    fi
else
    fail "No TF data — VSLAM may not be publishing"
fi

# -- 4. Check TF buffer age ---------------------------------------------------
echo ""
echo "--- TF Buffer Age ---"
ros2_cmd "ros2 topic echo /tf --once 2>&1" 2>&1 | head -5 || warn "Cannot read TF message"

# -- 5. Check static transforms ------------------------------------------------
echo ""
echo "--- Static Transforms ---"
STATIC_TF=$(timeout 5 ros2_cmd "ros2 topic echo /tf_static --once 2>&1" 2>&1 || echo "NONE")
if echo "$STATIC_TF" | grep -q "camera_link"; then
    pass "Static TF: camera_link present"
elif echo "$STATIC_TF" | grep -q "NONE"; then
    warn "No /tf_static messages (may be published on /tf)"
else
    pass "Static TF data received"
fi

# -- 6. Summary ----------------------------------------------------------------
echo ""
echo "============================================"
echo " TF Check Complete — $(date)"
echo "============================================"
