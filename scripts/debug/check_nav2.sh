#!/bin/bash
# ============================================================================
# check_nav2.sh — Nav2 Stack Health Check
#
# Validates: lifecycle states, costmaps, planner, controller, BT navigator.
# Usage:
#   ./scripts/debug/check_nav2.sh
#   ./scripts/debug/check_nav2.sh --host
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
echo " Nav2 Stack Health Check"
echo "============================================"
echo " Time: $(date)"
echo ""

# -- 1. Check Nav2 nodes -----------------------------------------------------
echo "--- Nav2 Node Status ---"
NAV2_NODES=(
    "controller_server"
    "planner_server"
    "behavior_server"
    "bt_navigator"
    "waypoint_follower"
    "velocity_smoother"
    "lifecycle_manager"
)

FOUND=0
for node in "${NAV2_NODES[@]}"; do
    if ros2_cmd "ros2 node list 2>&1" 2>/dev/null | grep -q "$node"; then
        pass "Node found: $node"
        FOUND=$((FOUND + 1))
    else
        fail "Node not found: $node"
    fi
done

if [ "$FOUND" -eq 0 ]; then
    echo ""
    fail "NAV2 IS NOT RUNNING — no Nav2 nodes detected"
    echo ""
    echo "To start Nav2:"
    echo "  docker compose -f docker/docker-compose.yml --profile navigation up -d nav2"
    echo "  or for host-based Nav2:"
    echo "  ros2 launch navigation nav_bringup.launch.py"
    exit 1
fi

# -- 2. Lifecycle states ------------------------------------------------------
echo ""
echo "--- Lifecycle States ---"
for node in "${NAV2_NODES[@]}"; do
    if [ "$node" = "lifecycle_manager" ]; then
        continue
    fi
    STATE=$(ros2_cmd "ros2 lifecycle get /$node 2>&1" 2>/dev/null | grep "current state" | awk '{print $4}' || echo "unknown")
    case "$STATE" in
        "active")
            pass "$node: ACTIVE"
            ;;
        "inactive")
            warn "$node: INACTIVE"
            ;;
        "unconfigured")
            warn "$node: UNCONFIGURED"
            ;;
        "finalized")
            fail "$node: FINALIZED (destroyed)"
            ;;
        *)
            fail "$node: $STATE"
            ;;
    esac
done

# -- 3. Costmap topics --------------------------------------------------------
echo ""
echo "--- Costmap Status ---"
COSTMAP_TOPICS=(
    "/global_costmap/costmap"
    "/local_costmap/costmap"
    "/global_costmap/costmap_updates"
    "/local_costmap/costmap_updates"
)

for topic in "${COSTMAP_TOPICS[@]}"; do
    if ros2_cmd "ros2 topic list 2>&1" 2>/dev/null | grep -q "^${topic}$"; then
        RATE=$(timeout 4 ros2_cmd "ros2 topic hz $topic 2>&1" 2>&1 | grep "average rate" | tail -1 || echo "N/A")
        pass "$topic — $RATE"
    else
        fail "$topic — not publishing"
    fi
done

# -- 4. Nav2 TF dependencies --------------------------------------------------
echo ""
echo "--- TF Dependencies ---"
NAV2_TF_DEPS=("map" "odom" "base_link")
for frame in "${NAV2_TF_DEPS[@]}"; do
    if timeout 3 ros2_cmd "ros2 run tf2_ros tf2_echo $frame $frame 2>&1" 2>/dev/null | grep -q "Failure"; then
        fail "Frame '$frame' not available for Nav2"
    else
        pass "Frame '$frame' available"
    fi
done

# -- 5. /map topic check ------------------------------------------------------
echo ""
echo "--- Map Topic ---"
if ros2_cmd "ros2 topic list 2>&1" 2>/dev/null | grep -q "^/map$"; then
    MAP_INFO=$(ros2_cmd "ros2 topic info /map 2>&1" 2>/dev/null)
    PUB_COUNT=$(echo "$MAP_INFO" | grep "Publisher count" | awk '{print $3}')
    SUB_COUNT=$(echo "$MAP_INFO" | grep "Subscription count" | awk '{print $3}')
    pass "/map: $PUB_COUNT publisher(s), $SUB_COUNT subscriber(s)"
else
    fail "/map topic not found — costmap_bridge may not be running"
    info "Expected: /nvblox_node/static_occupancy_grid → costmap_bridge → /map"
fi

# -- 6. Odometry topic check --------------------------------------------------
echo ""
echo "--- Odometry Topic ---"
ODOM_TOPIC="/visual_slam/tracking/odometry"
if ros2_cmd "ros2 topic list 2>&1" 2>/dev/null | grep -q "^${ODOM_TOPIC}$"; then
    pass "Odometry available at $ODOM_TOPIC"
else
    if ros2_cmd "ros2 topic list 2>&1" 2>/dev/null | grep -q "^/odom$"; then
        warn "Odometry at /odom (vs expected /visual_slam/tracking/odometry)"
    else
        fail "No odometry topic found"
    fi
fi

# -- 7. Summary ----------------------------------------------------------------
echo ""
echo "============================================"
echo " Nav2 Check Complete — $(date)"
echo " $FOUND/7 Nav2 nodes found"
echo "============================================"
