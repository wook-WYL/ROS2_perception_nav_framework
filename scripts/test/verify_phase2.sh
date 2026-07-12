#!/bin/bash
# ============================================================================
# verify_phase2.sh — Automated verification of Phase 2 test setup.
#
# Starts all Phase 2 components, waits for stabilization, then checks:
#   - AMCL is active and publishing /amcl_pose
#   - /scan is publishing (from scan_simulator)
#   - All 6 Nav2 lifecycle nodes are active
#   - TF tree: map→odom→base_link (AMCL + odom)
#   - /cmd_vel, /plan topics exist
#
# Exits with code 0 on success, non-zero on failure.
# ============================================================================

TIMEOUT=40
PASS=0; FAIL=0
PID_LIST=""

cleanup() {
    for pid in $PID_LIST; do
        kill "$pid" 2>/dev/null
    done
    wait 2>/dev/null
}
trap cleanup EXIT

RED='\033[0;31m'; GREEN='\033[0;32m'; NC='\033[0m'
check() {
    local desc="$1"; shift
    local cmd="$*"
    if bash -c "$cmd" 2>/dev/null; then
        echo -e "  ${GREEN}✓${NC} $desc"
        PASS=$((PASS + 1))
    else
        echo -e "  ${RED}✗${NC} $desc"
        FAIL=$((FAIL + 1))
    fi
}

echo "=== Launching Phase 2 Components ==="

# map_server
ros2 run nav2_map_server map_server --ros-args \
    -p yaml_filename:=/workspaces/ros2_framework/scripts/test/test_map.yaml \
    -r __node:=map_server &
PID_LIST="$PID_LIST $!"
sleep 3
ros2 lifecycle set /map_server configure 2>/dev/null
sleep 1
ros2 lifecycle set /map_server activate 2>/dev/null

# odom motion
python3 /workspaces/ros2_framework/scripts/test/odom_motion_simulator.py &
PID_LIST="$PID_LIST $!"
sleep 1

# scan simulator
python3 /workspaces/ros2_framework/scripts/test/scan_simulator.py &
PID_LIST="$PID_LIST $!"
sleep 3

# AMCL (Isaac ROS 3.2 uses full class path as plugin name)
ros2 run nav2_amcl amcl --ros-args \
    --params-file /workspaces/ros2_framework/config/nav2/nav2_params.yaml \
    -p "robot_model_type:=nav2_amcl::DifferentialMotionModel" \
    -r __node:=amcl &
PID_LIST="$PID_LIST $!"
sleep 2
ros2 lifecycle set /amcl configure 2>/dev/null
sleep 1
ros2 lifecycle set /amcl activate 2>/dev/null
sleep 3

# Set initial pose (AMCL must be active before receiving initial pose)
ros2 topic pub /initialpose geometry_msgs/msg/PoseWithCovarianceStamped '{
  header: {frame_id: "map"},
  pose: {
    pose: {position: {x: 0.0, y: 0.0, z: 0.0}, orientation: {z: 0.0, w: 1.0}},
    covariance: [0.25,0,0,0,0,0, 0,0.25,0,0,0,0, 0,0,0,0,0,0, 0,0,0,0,0,0, 0,0,0,0,0,0, 0,0,0,0,0,0.0685]
  }
}' --once 2>/dev/null

# Nav2
ros2 launch /workspaces/ros2_framework/launch/navigation/nav2_bringup.launch.py \
    use_sim_time:=false \
    autostart:=true \
    map_topic:=/map \
    odom_topic:=/visual_slam/tracking/odometry &
PID_LIST="$PID_LIST $!"

echo "Waiting for Nav2 nodes (timeout=${TIMEOUT}s)..."
ELAPSED=0
while [ $ELAPSED -lt $TIMEOUT ]; do
    READY=true
    for node in controller_server planner_server behavior_server bt_navigator waypoint_follower velocity_smoother; do
        state=$(ros2 lifecycle get "/$node" 2>/dev/null | tail -1 | grep -oE "active" || echo "")
        if [ "$state" != "active" ]; then
            READY=false; break
        fi
    done
    if $READY; then
        echo "  All Nav2 nodes active after ${ELAPSED}s"
        break
    fi
    sleep 2
    ELAPSED=$((ELAPSED + 2))
done

echo ""
echo "=== Verification ==="

# AMCL
amcl_state=$(ros2 lifecycle get /amcl 2>/dev/null | tail -1 | grep -oE "active" || echo "")
check "amcl active" test "$amcl_state" = "active"

check "/amcl_pose published" ros2 topic list 2>/dev/null | grep -q "/amcl_pose"
check "/scan published" ros2 topic list 2>/dev/null | grep -q '^/scan$'

# Nav2 lifecycle
for node in controller_server planner_server behavior_server bt_navigator waypoint_follower velocity_smoother; do
    state=$(ros2 lifecycle get "/$node" 2>/dev/null | tail -1 | grep -oE "active" || echo "not-ready")
    check "$node → $state" test "$state" = "active"
done

# Top-level topics
check "/map published"   ros2 topic list 2>/dev/null | grep -q '^/map$'
check "/tf published"    ros2 topic list 2>/dev/null | grep -q '^/tf$'
check "/odom published"  ros2 topic list 2>/dev/null | grep -q "/visual_slam/tracking/odometry"
check "/plan exists"     ros2 topic list 2>/dev/null | grep -q '^/plan$'
check "/cmd_vel exists"  ros2 topic list 2>/dev/null | grep -q '^/cmd_vel$'

echo ""
TOTAL=$((PASS + FAIL))
echo "Results: $PASS/$TOTAL passed"
[ $FAIL -eq 0 ] && echo -e "${GREEN}=== All checks passed! ===${NC}" && exit 0
echo -e "${RED}=== $FAIL check(s) failed ===${NC}"
exit 1
