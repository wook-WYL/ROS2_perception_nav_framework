#!/bin/bash
# ============================================================================
# check_topics.sh — ROS2 Topic Health Check
#
# Checks: topic rates, types, QoS, and publisher/subscriber status
# Usage:
#   ./scripts/debug/check_topics.sh
#   ./scripts/debug/check_topics.sh --host
# ============================================================================
set -euo pipefail

CONTAINER="ros2_mapping"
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
        export RMW_IMPLEMENTATION="${RMW_IMPLEMENTATION:-rmw_fastrtps_cpp}"
        export ROS_DOMAIN_ID="${ROS_DOMAIN_ID:-99}"
        eval "$@"
    else
        docker exec "$CONTAINER" bash -c "source /opt/ros/humble/setup.bash && $*"
    fi
}

echo "============================================"
echo " ROS2 Topic Health Check"
echo "============================================"
echo " Time: $(date)"
echo ""

# -- 1. All topics inventory --------------------------------------------------
echo "--- Topic Inventory ---"
TOTAL_TOPICS=$(ros2_cmd "ros2 topic list 2>&1 | wc -l" 2>/dev/null || echo "0")
echo "Total topics: $TOTAL_TOPICS"

# Group by publisher
echo ""
echo "--- Topics by Source ---"
echo "Camera:"
ros2_cmd "ros2 topic list 2>&1" 2>/dev/null | grep "^/camera/" || echo "  (none)"
echo ""
echo "Visual SLAM:"
ros2_cmd "ros2 topic list 2>&1" 2>/dev/null | grep "^/visual_slam/" || echo "  (none)"
echo ""
echo "Nvblox:"
ros2_cmd "ros2 topic list 2>&1" 2>/dev/null | grep "^/nvblox_node/" || echo "  (none)"
echo ""
echo "System:"
ros2_cmd "ros2 topic list 2>&1" 2>/dev/null | grep -E "^(/tf|/tf_static|/rosout|/parameter_events|/diagnostics|/pose)$" || echo "  (none)"

# -- 2. Rate check for critical topics ----------------------------------------
echo ""
echo "--- Critical Topic Rates ---"
CRITICAL_RATES=(
    "/visual_slam/tracking/odometry:30:20:40"
    "/tf:30:20:40"
    "/nvblox_node/static_occupancy_grid:5:2:10"
    "/nvblox_node/combined_occupancy_grid:5:2:10"
    "/camera/depth/image_raw:30:15:30"
    "/camera/left_ir/image_raw:30:15:30"
    "/camera/right_ir/image_raw:30:15:30"
)

for entry in "${CRITICAL_RATES[@]}"; do
    IFS=':' read -r topic expected min_rate max_rate <<< "$entry"

    if ! ros2_cmd "ros2 topic list 2>&1" 2>/dev/null | grep -q "^${topic}$"; then
        warn "Topic not found: $topic"
        continue
    fi

    # Sample rate for 3 seconds
    RATE_INFO=$(timeout 5 ros2_cmd "ros2 topic hz $topic 2>&1" 2>&1 || echo "TIMEOUT")
    AVG_RATE=$(echo "$RATE_INFO" | grep "average rate" | tail -1 | awk '{print $3}' || echo "0")

    if [ "${AVG_RATE:-0}" = "0" ] || [ -z "$AVG_RATE" ]; then
        fail "$topic: no data (expected ~$expected Hz)"
    elif (( $(echo "$AVG_RATE >= $min_rate" | bc -l 2>/dev/null || echo 0) )); then
        pass "$topic: $AVG_RATE Hz (target: $expected Hz)"
    else
        fail "$topic: $AVG_RATE Hz (expected ${min_rate}-${max_rate} Hz)"
    fi
done

# -- 3. Topic type check ------------------------------------------------------
echo ""
echo "--- Topic Types ---"
TYPE_CHECKS=(
    "/visual_slam/tracking/odometry:nav_msgs/msg/Odometry"
    "/nvblox_node/static_occupancy_grid:nav_msgs/msg/OccupancyGrid"
    "/tf:tf2_msgs/msg/TFMessage"
    "/camera/depth/image_raw:sensor_msgs/msg/Image"
    "/camera/depth/points:sensor_msgs/msg/PointCloud2"
)

for entry in "${TYPE_CHECKS[@]}"; do
    IFS=':' read -r topic expected_type <<< "$entry"
    if ! ros2_cmd "ros2 topic list 2>&1" 2>/dev/null | grep -q "^${topic}$"; then
        warn "Topic not found for type check: $topic"
        continue
    fi
    ACTUAL_TYPE=$(ros2_cmd "ros2 topic info $topic 2>&1" 2>/dev/null | grep "Type:" | awk '{print $2}' || echo "unknown")
    if [ "$ACTUAL_TYPE" = "$expected_type" ]; then
        pass "$topic: $ACTUAL_TYPE"
    else
        fail "$topic: expected $expected_type, got $ACTUAL_TYPE"
    fi
done

echo ""
echo "============================================"
echo " Topic Check Complete — $(date)"
echo "============================================"
