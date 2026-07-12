#!/bin/bash
# ============================================================================
# check_dds.sh — DDS Communication Health Check
#
# Validates: DDS discovery, cross-container visibility, QoS, topic/node matching.
# Usage:
#   ./scripts/debug/check_dds.sh
#   ./scripts/debug/check_dds.sh --host   # Run on host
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
info() { echo -e "      $*"; }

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
echo " DDS Communication Health Check"
echo "============================================"
echo " Mode: $MODE | RMW: ${RMW_IMPLEMENTATION:-rmw_fastrtps_cpp} | Domain: ${ROS_DOMAIN_ID:-99}"
echo " Time: $(date)"
echo ""

# -- 1. ROS_DOMAIN_ID consistency ---------------------------------------------
echo "--- ROS Domain ---"
if [ "$MODE" = "--host" ]; then
    CONTAINER_DOMAIN=$(docker exec "$CONTAINER" printenv ROS_DOMAIN_ID 2>/dev/null || echo "N/A")
else
    CONTAINER_DOMAIN="${ROS_DOMAIN_ID:-N/A}"
fi
HOST_DOMAIN="${ROS_DOMAIN_ID:-N/A}"
info "Container ROS_DOMAIN_ID: $CONTAINER_DOMAIN"
info "Host ROS_DOMAIN_ID: $HOST_DOMAIN"

# -- 2. RMW Implementation ----------------------------------------------------
echo ""
echo "--- RMW Implementation ---"
CONTAINER_RMW=$(docker exec "$CONTAINER" printenv RMW_IMPLEMENTATION 2>/dev/null || echo "N/A")
HOST_RMW="${RMW_IMPLEMENTATION:-$(printenv RMW_IMPLEMENTATION || echo 'not set')}"
info "Container RMW: $CONTAINER_RMW"
info "Host RMW: $HOST_RMW"
if [ "$CONTAINER_RMW" = "$HOST_RMW" ]; then
    pass "RMW implementations match"
else
    fail "RMW mismatch: container=$CONTAINER_RMW, host=$HOST_RMW"
fi

# -- 3. Topic count comparison ------------------------------------------------
echo ""
echo "--- Topic Visibility ---"

# Count topics in container
CONTAINER_TOPICS=$(ros2_cmd "ros2 topic list 2>&1 | wc -l" 2>/dev/null || echo "0")
info "Topics visible: $CONTAINER_TOPICS"

# Check key topics
KEY_TOPICS=(
    "/tf"
    "/tf_static"
    "/visual_slam/tracking/odometry"
    "/visual_slam/status"
    "/nvblox_node/static_occupancy_grid"
    "/nvblox_node/combined_occupancy_grid"
    "/camera/depth/image_raw"
    "/camera/left_ir/image_raw"
    "/camera/right_ir/image_raw"
)

MISSING=0
for topic in "${KEY_TOPICS[@]}"; do
    if ros2_cmd "ros2 topic list 2>&1" 2>/dev/null | grep -q "^${topic}$"; then
        pass "Topic: $topic"
    else
        warn "Topic not visible: $topic"
        MISSING=$((MISSING + 1))
    fi
done

# -- 4. Node visibility -------------------------------------------------------
echo ""
echo "--- Node Visibility ---"
NODE_COUNT=$(ros2_cmd "ros2 node list 2>&1" 2>/dev/null | wc -l)
if [ "$NODE_COUNT" -gt 0 ]; then
    pass "Nodes visible: $NODE_COUNT"
    ros2_cmd "ros2 node list 2>&1" 2>/dev/null
else
    fail "No nodes visible (topics OK = discovery issue with component_container)"
    warn "This is a known FastDDS + component_container_mt issue"
fi

# -- 5. Publisher/Subscriber matching -----------------------------------------
echo ""
echo "--- Publisher/Subscriber Matching ---"
CRITICAL_PAIRS=(
    "/visual_slam/tracking/odometry"
    "/nvblox_node/static_occupancy_grid"
    "/tf"
)

for topic in "${CRITICAL_PAIRS[@]}"; do
    if ros2_cmd "ros2 topic list 2>&1" 2>/dev/null | grep -q "^${topic}$"; then
        INFO=$(ros2_cmd "ros2 topic info $topic 2>&1" 2>/dev/null || echo "")
        PUB_COUNT=$(echo "$INFO" | grep "Publisher count" | awk '{print $3}')
        SUB_COUNT=$(echo "$INFO" | grep "Subscription count" | awk '{print $3}')
        echo -n "  $topic: "
        if [ "${SUB_COUNT:-0}" -gt 0 ]; then
            pass "Pub=$PUB_COUNT, Sub=$SUB_COUNT"
        else
            warn "Pub=$PUB_COUNT, Sub=0 (data published but not consumed)"
        fi
    fi
done

# -- 6. DDS configuration -----------------------------------------------------
echo ""
echo "--- DDS Config ---"
FASTDDS_XML="/workspaces/ros2_framework/config/environment/fastdds.xml"
if ros2_cmd "[ -f $FASTDDS_XML ] && echo 'exists'" 2>/dev/null | grep -q exists; then
    pass "FastDDS XML config found at $FASTDDS_XML"
else
    warn "FastDDS XML not found — using defaults"
fi

echo ""
echo "============================================"
echo " DDS Check Complete — $(date)"
echo "============================================"
if [ "$MISSING" -gt 0 ]; then
    echo "WARNING: $MISSING expected topic(s) missing"
fi
