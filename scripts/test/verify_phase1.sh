#!/bin/bash
# ============================================================================
# verify_phase1.sh — Automated verification of Phase 1 test setup.
#
# Starts all components, waits for them to stabilize, then checks:
#   - All lifecycle nodes are "active"
#   - /map topic is being published
#   - /plan topic is available (requires sending a goal via action)
#   - /cmd_vel topic is available
#   - TF tree is complete (map → odom → base_link)
#
# Exits with code 0 on success, non-zero on failure.
# ============================================================================

# ---- Config ------------------------------------------------------------------
TIMEOUT=30  # max seconds to wait for Nav2 to be ready
PASS=0; FAIL=0
PID_LIST=""

cleanup() {
    for pid in $PID_LIST; do
        kill "$pid" 2>/dev/null
    done
    wait 2>/dev/null
}

trap cleanup EXIT

# ---- Helpers ----------------------------------------------------------------
RED='\033[0;31m'; GREEN='\033[0;32m'; NC='\033[0m'
check() {
    local desc="$1"; shift
    if "$@" 2>/dev/null; then
        echo -e "  ${GREEN}✓${NC} $desc"
        PASS=$((PASS + 1))
    else
        echo -e "  ${RED}✗${NC} $desc"
        FAIL=$((FAIL + 1))
    fi
}

# ---- Launch All Components ---------------------------------------------------
echo "=== Launching Phase 1 Components ==="

# map_server
ros2 run nav2_map_server map_server --ros-args \
    -p yaml_filename:=/workspaces/ros2_framework/scripts/test/test_map.yaml \
    -r __node:=map_server &
PID_LIST="$PID_LIST $!"
sleep 2
ros2 lifecycle set /map_server configure 2>/dev/null
sleep 1
ros2 lifecycle set /map_server activate 2>/dev/null

# TF broadcaster
python3 /workspaces/ros2_framework/scripts/test/static_tf_broadcaster.py &
PID_LIST="$PID_LIST $!"
sleep 1

# Odom publisher
python3 /workspaces/ros2_framework/scripts/test/fake_odom_publisher.py &
PID_LIST="$PID_LIST $!"
sleep 2

# Nav2 bringup
ros2 launch /workspaces/ros2_framework/launch/navigation/nav2_bringup.launch.py \
    use_sim_time:=false \
    autostart:=true \
    map_topic:=/map \
    odom_topic:=/visual_slam/tracking/odometry &
PID_LIST="$PID_LIST $!"

# ---- Wait for Nav2 to Come Up ------------------------------------------------
# SmacPlannerHybrid takes ~20s to compute heuristic lookup table on ARM.
echo "Waiting for Nav2 nodes to become active (timeout=${TIMEOUT}s)..."
echo "  (SmacPlannerHybrid needs ~20s for heuristic lookup table)"
ELAPSED=0
while [ $ELAPSED -lt $TIMEOUT ]; do
    READY=true
    for node in controller_server planner_server behavior_server bt_navigator waypoint_follower velocity_smoother; do
        state=$(ros2 lifecycle get "/$node" 2>/dev/null | tail -1 | grep -oE "active" || echo "")
        if [ "$state" != "active" ]; then
            READY=false
            break
        fi
    done
    if $READY; then
        echo "  All Nav2 nodes active after ${ELAPSED}s"
        break
    fi
    if [ $((ELAPSED % 10)) -eq 0 ] && [ $ELAPSED -gt 0 ]; then
        echo "  (${ELAPSED}s elapsed, still waiting...)"
    fi
    sleep 2
    ELAPSED=$((ELAPSED + 2))
done

# ---- Verification ------------------------------------------------------------
echo ""
echo "=== Verification ==="

# Lifecycle
for node in controller_server planner_server behavior_server bt_navigator waypoint_follower velocity_smoother; do
    state=$(ros2 lifecycle get "/$node" 2>/dev/null | tail -1 | grep -oE "active" || echo "not-ready")
    check "$node → $state" test "$state" = "active"
done

# Topics
check "/map published"     ros2 topic list 2>/dev/null | grep -q "/map"
check "/tf published"      ros2 topic list 2>/dev/null | grep -q "^/tf$"
check "/tf_static published"  ros2 topic list 2>/dev/null | grep -q "^/tf_static$"
check "/odom published"    ros2 topic list 2>/dev/null | grep -q "/visual_slam/tracking/odometry"
check "/plan topic exists" ros2 topic list 2>/dev/null | grep -q "/plan"
check "/cmd_vel topic exists" ros2 topic list 2>/dev/null | grep -q "/cmd_vel"
check "/global_costmap/costmap exists" ros2 topic list 2>/dev/null | grep -q "/global_costmap/costmap"
check "/local_costmap/costmap exists"  ros2 topic list 2>/dev/null | grep -q "/local_costmap/costmap"

# TF frames
check "map→odom TF"       ros2 run tf2_ros tf2_echo map odom --timeout 2 2>/dev/null | grep -q "Translation"
check "odom→base_link TF" ros2 run tf2_ros tf2_echo odom base_link --timeout 2 2>/dev/null | grep -q "Translation"

# ---- Summary -----------------------------------------------------------------
echo ""
TOTAL=$((PASS + FAIL))
echo "Results: $PASS/$TOTAL passed"

if [ $FAIL -eq 0 ]; then
    echo -e "${GREEN}=== All checks passed! Phase 1 is ready for RViz testing. ===${NC}"
    exit 0
else
    echo -e "${RED}=== $FAIL check(s) failed. Review output above. ===${NC}"
    exit 1
fi
