#!/bin/bash
# ============================================================================
# run_phase2_test.sh — Phase 2: Nav2 + Simulated Odometry + AMCL + Control
#
# Full navigation pipeline test with:
#   1. nav2_map_server        — loads test_map.pgm
#   2. odom_motion_simulator  — cmd_vel → odom→base_link TF + /odom
#   3. scan_simulator         — raycasts PGM map → /scan (for AMCL)
#   4. nav2_amcl              — particle-filter localization (map→odom TF)
#   5. nav2_bringup           — planner + controller + BT + costmaps
#   6. control_bringup        — cmd_vel → motor commands (robot controller)
#
# Compared to Phase 1:
#   - AMCL replaces static TF broadcaster (dynamic map→odom)
#   - odom_motion_simulator replaces fake_odom_publisher (integrates cmd_vel)
#   - scan_simulator provides /scan for AMCL localization
#   - Robot can actually move (cmd_vel → odom → TF → scan → AMCL corrects)
#
# Usage (inside Docker container):
#   source /opt/ros/humble/setup.bash
#   source /workspaces/ros2_framework/install/setup.bash
#   bash /workspaces/ros2_framework/scripts/test/run_phase2_test.sh
# ============================================================================

# ---- Config ------------------------------------------------------------------
PID_FILE="/tmp/phase2_test_pids.txt"
> "$PID_FILE"

cleanup() {
    if [ -f "$PID_FILE" ]; then
        while read -r pid; do
            kill "$pid" 2>/dev/null
        done < "$PID_FILE"
    fi
    rm -f "$PID_FILE"
}
trap cleanup INT TERM

RED='\033[0;31m'; GREEN='\033[0;32m'; YELLOW='\033[1;33m'; NC='\033[0m'
info()  { echo -e "${GREEN}[INFO]${NC}  $1"; }
warn()  { echo -e "${YELLOW}[WARN]${NC}  $1"; }
error() { echo -e "${RED}[ERROR]${NC} $1"; }

WS_ROOT="${WS_ROOT:-/workspaces/ros2_framework}"
SCRIPT_DIR="${WS_ROOT}/scripts/test"
MAP_YAML="${SCRIPT_DIR}/test_map.yaml"
PARAMS_FILE="${WS_ROOT}/config/nav2/nav2_params.yaml"

# ---- Pre-flight --------------------------------------------------------------
info "=== Phase 2: Full Navigation + AMCL + Control ==="

if [ ! -f "$MAP_YAML" ]; then
    error "Map YAML not found: $MAP_YAML"
    exit 1
fi

# ---- Cleanup ----------------------------------------------------------------
# CRITICAL: Phase 2 uses AMCL for map→odom TF. Phase 1's static_tf_broadcaster
# publishes a conflicting identity map→odom. Both running = scan jitter + MPPI failure.
# Use kill + pgrep (not pkill -f) to avoid accidentally killing our own script.
info "Cleaning up previous ROS2 processes..."
for proc in static_tf_broadcaster fake_odom_publisher scan_simulator \
            odom_motion_simulator amcl map_server \
            controller_server planner_server behavior_server \
            bt_navigator waypoint_follower velocity_smoother lifecycle_manager; do
    kill $(pgrep -f "$proc" 2>/dev/null) 2>/dev/null || true
done
sleep 2
# Verify critical cleanup
if pgrep -f "static_tf_broadcaster" > /dev/null 2>&1; then
    warn "Phase 1 static_tf_broadcaster still running! TF conflict likely."
    warn "Run:  kill \$(pgrep -f static_tf_broadcaster)"
fi

# ---- Stage 1/6: Map Server --------------------------------------------------
info "[1/6] Starting nav2_map_server..."
ros2 run nav2_map_server map_server --ros-args \
    -p yaml_filename:="$MAP_YAML" \
    -r __node:=map_server &
echo $! >> "$PID_FILE"
sleep 3
ros2 lifecycle set /map_server configure 2>/dev/null
sleep 1
ros2 lifecycle set /map_server activate 2>/dev/null
sleep 1
info "  map_server active ✓"

# ---- Stage 2/6: Odom Motion Simulator ---------------------------------------
info "[2/6] Starting odom_motion_simulator (cmd_vel → odom→base_link)..."
python3 "${SCRIPT_DIR}/odom_motion_simulator.py" &
echo $! >> "$PID_FILE"
sleep 1
info "  odom ready ✓"

# ---- Stage 3/6: Scan Simulator ----------------------------------------------
info "[3/6] Starting scan_simulator (raycasting PGM → /scan)..."
python3 "${SCRIPT_DIR}/scan_simulator.py" &
echo $! >> "$PID_FILE"
sleep 3
# Verify scan
if ros2 topic list 2>/dev/null | grep -q "^/scan$"; then
    info "  /scan publishing ✓"
else
    warn "  /scan not yet available"
fi

# ---- Stage 4/6: AMCL ---------------------------------------------------------
info "[4/6] Starting AMCL (particle-filter localization)..."
# Isaac ROS 3.2 AMCL plugin names use full class paths (missing name attr in XML)
ros2 run nav2_amcl amcl --ros-args \
    --params-file "${PARAMS_FILE}" \
    -p "robot_model_type:=nav2_amcl::DifferentialMotionModel" \
    -r __node:=amcl &
echo $! >> "$PID_FILE"
sleep 2

# Activate AMCL lifecycle
ros2 lifecycle set /amcl configure 2>/dev/null
sleep 1
ros2 lifecycle set /amcl activate 2>/dev/null
sleep 1

# Set initial pose at map center (free space).
# AMCL needs extra time after activation for DDS subscriptions to be discovered.
info "  Setting initial pose at (0, 0, 0) in map frame..."
sleep 3  # wait for AMCL /initialpose subscription to be discovered
for attempt in 1 2 3; do
    if timeout 5 ros2 topic pub /initialpose geometry_msgs/msg/PoseWithCovarianceStamped '{
      header: {frame_id: "map"},
      pose: {
        pose: {
          position: {x: 0.0, y: 0.0, z: 0.0},
          orientation: {z: 0.0, w: 1.0}
        },
        covariance: [0.25,0,0,0,0,0, 0,0.25,0,0,0,0, 0,0,0,0,0,0, 0,0,0,0,0,0, 0,0,0,0,0,0, 0,0,0,0,0,0.0685]
      }
    }' --once 2>/dev/null; then
        info "  initialpose sent ✓"
        break
    fi
    warn "  retry $attempt..."
    sleep 2
done

# ---- Wait for AMCL to publish map→odom TF (Nav2 global_costmap needs "map" frame)
info "  Waiting for AMCL to publish map→odom TF..."
TF_READY=false
for i in $(seq 1 15); do
    sleep 1
    # Check if /tf contains a transform with child_frame_id=odom and frame_id=map
    if timeout 2 ros2 topic echo /tf --once 2>/dev/null | grep -q "frame_id: map"; then
        TF_READY=true
        info "  AMCL map→odom TF detected (took ${i}s) ✓"
        break
    fi
done

if ! $TF_READY; then
    warn "  AMCL map→odom TF not detected after 15s."
    warn "  Nav2 global_costmap may fail. Check: ros2 topic echo /tf"
    warn "  Manual fix: ensure AMCL received /initialpose + /scan"
fi

# ---- Stage 5/6: Nav2 Bringup ------------------------------------------------
info "[5/6] Starting Nav2 stack (planner + controller + BT + costmaps)..."
ros2 launch "${WS_ROOT}/launch/navigation/nav2_bringup.launch.py" \
    use_sim_time:=false \
    autostart:=true \
    map_topic:=/map \
    odom_topic:=/visual_slam/tracking/odometry &
echo $! >> "$PID_FILE"

# ---- Stage 6/6: Robot Controller --------------------------------------------
info "[6/6] Starting robot controller (cmd_vel → motors)..."
ros2 launch "${WS_ROOT}/launch/control/control_bringup.launch.py" &
echo $! >> "$PID_FILE"

# ---- Wait for all Nav2 lifecycle nodes ---------------------------------------
info "Waiting for Nav2 lifecycle nodes (may take ~30s for Smac planner)..."
ELAPSED=0; MAX_WAIT=60
ALL_NAMES="controller_server planner_server behavior_server bt_navigator waypoint_follower velocity_smoother"

while [ $ELAPSED -lt $MAX_WAIT ]; do
    ALL_ACTIVE=true
    for node in $ALL_NAMES; do
        state=$(ros2 lifecycle get "/$node" 2>/dev/null | tail -1 | grep -oE "active" || echo "")
        if [ "$state" != "active" ]; then
            ALL_ACTIVE=false
            break
        fi
    done
    if $ALL_ACTIVE; then
        echo ""
        info "All Nav2 nodes active (took ${ELAPSED}s)"
        break
    fi
    if [ $((ELAPSED % 10)) -eq 0 ] && [ $ELAPSED -gt 0 ]; then
        echo "  (${ELAPSED}s elapsed, Smac planner heuristic table computing...)"
    fi
    sleep 2
    ELAPSED=$((ELAPSED + 2))
done

# ---- Verify AMCL -------------------------------------------------------------
echo ""
info "=== AMCL Status ==="
amcl_state=$(ros2 lifecycle get /amcl 2>/dev/null | tail -1 | grep -oE "active" || echo "-")
if [ "$amcl_state" = "active" ]; then
    echo -e "  ${GREEN}✓${NC} amcl ($amcl_state)"
else
    echo -e "  ${YELLOW}⚠${NC}  amcl ($amcl_state)"
fi

# Check /amcl_pose
if ros2 topic list 2>/dev/null | grep -q "/amcl_pose"; then
    info "  /amcl_pose publishing ✓"
fi

# ---- Verify Lifecycle Nodes -------------------------------------------------
echo ""
info "=== Nav2 Lifecycle Nodes ==="
for node in $ALL_NAMES; do
    state=$(ros2 lifecycle get "/$node" 2>/dev/null | tail -1 | grep -oE "active|inactive" || echo "-")
    case "$state" in
        active)   echo -e "  ${GREEN}✓${NC} $node ($state)" ;;
        inactive) echo -e "  ${YELLOW}⚠${NC}  $node ($state)" ;;
        *)        echo -e "  ${RED}✗${NC} $node ($state)" ;;
    esac
done

# ---- Summary -----------------------------------------------------------------
echo ""
info "=== Phase 2 Ready ==="
echo "  TF tree:      map →(AMCL)→ odom →(odom_sim)→ base_link"
echo "  Scan:         /scan (360 beams @ 10Hz, raycast from PGM)"
echo "  Localization: AMCL (particle filter, publishes map→odom)"
echo "  Planner:      Smac Hybrid-A* (GridBased)"
echo "  Controller:   MPPI (FollowPath)"
echo "  Motors:       control_bringup"
echo ""
echo "  Verification:"
echo "    1. RViz: Add /map, /scan, /global_costmap/costmap, /plan, /amcl_pose"
echo "    2. RViz: Use '2D Pose Estimate' to verify AMCL particles"
echo "    3. RViz: Use '2D Goal Pose' to send navigation goal"
echo "    4. Watch robot move in RViz (odom updates from cmd_vel)"
echo ""
echo "  Stop:  Ctrl+C"
echo ""

wait
