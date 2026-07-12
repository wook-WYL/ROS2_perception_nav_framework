#!/bin/bash
# ============================================================================
# run_phase1_test.sh — Phase 1: Nav2 Static Map Independent Test
#
# Launches:
#   1. nav2_map_server      — loads test_map.pgm
#   2. static_tf_broadcaster — publishes map→odom (identity)
#   3. fake_odom_publisher   — publishes /visual_slam/tracking/odometry
#   4. nav2_bringup          — planner + controller + BT + costmaps
#
# After launch, use RViz to set a 2D Goal Pose and verify:
#   - Planner (Smac Hybrid-A*) generates a path (/plan)
#   - Controller (MPPI) publishes /cmd_vel
#
# Usage (inside Docker container):
#   source /opt/ros/humble/setup.bash
#   source /workspaces/ros2_framework/install/setup.bash
#   bash /workspaces/ros2_framework/scripts/test/run_phase1_test.sh
# ============================================================================

# ---- Config ------------------------------------------------------------------
PID_FILE="/tmp/phase1_test_pids.txt"
> "$PID_FILE"

# ---- Cleanup ----------------------------------------------------------------
cleanup() {
    if [ -f "$PID_FILE" ]; then
        while read -r pid; do
            kill "$pid" 2>/dev/null
        done < "$PID_FILE"
    fi
    rm -f "$PID_FILE"
}
trap cleanup INT TERM

# ---- Helpers ----------------------------------------------------------------
RED='\033[0;31m'; GREEN='\033[0;32m'; YELLOW='\033[1;33m'; NC='\033[0m'
info()  { echo -e "${GREEN}[INFO]${NC}  $1"; }
warn()  { echo -e "${YELLOW}[WARN]${NC}  $1"; }
error() { echo -e "${RED}[ERROR]${NC} $1"; }

WS_ROOT="${WS_ROOT:-/workspaces/ros2_framework}"
SCRIPT_DIR="${WS_ROOT}/scripts/test"
MAP_YAML="${SCRIPT_DIR}/test_map.yaml"

# ---- Pre-flight --------------------------------------------------------------
info "=== Phase 1: Nav2 Static Map Test ==="

if [ ! -f "$MAP_YAML" ]; then
    error "Map YAML not found: $MAP_YAML"
    error "Run: python3 ${SCRIPT_DIR}/generate_map.py"
    exit 1
fi

# ---- Cleanup leftover processes from previous runs ---------------------------
info "Cleaning up previous ROS2 processes..."
pkill -f "map_server" 2>/dev/null || true
pkill -f "static_tf_broadcaster" 2>/dev/null || true
pkill -f "fake_odom_publisher" 2>/dev/null || true
for node in controller_server planner_server behavior_server bt_navigator \
            waypoint_follower velocity_smoother lifecycle_manager; do
    pkill -f "$node" 2>/dev/null || true
done
sleep 2

# ---- Stage 1: Map Server ----------------------------------------------------
info "[1/4] Starting nav2_map_server..."
ros2 run nav2_map_server map_server --ros-args \
    -p yaml_filename:="$MAP_YAML" \
    -r __node:=map_server &
MAP_PID=$!
echo "$MAP_PID" >> "$PID_FILE"
sleep 3

ros2 lifecycle set /map_server configure 2>/dev/null
sleep 1
ros2 lifecycle set /map_server activate 2>/dev/null
sleep 1

if ros2 topic list 2>/dev/null | grep -q "/map"; then
    info "  /map published ✓"
else
    warn "  /map not yet available — check map_server lifecycle"
fi

# ---- Stage 2: Static TF Broadcaster -----------------------------------------
info "[2/4] Starting static_tf_broadcaster..."
python3 "${SCRIPT_DIR}/static_tf_broadcaster.py" &
TF_PID=$!
echo "$TF_PID" >> "$PID_FILE"
sleep 1

# ---- Stage 3: Fake Odometry Publisher ---------------------------------------
info "[3/4] Starting fake_odom_publisher..."
python3 "${SCRIPT_DIR}/fake_odom_publisher.py" &
ODOM_PID=$!
echo "$ODOM_PID" >> "$PID_FILE"
sleep 2

# ---- Stage 4: Nav2 Bringup --------------------------------------------------
info "[4/4] Starting Nav2 stack (planner + controller + BT + costmaps)..."
info "  Note: SmacPlannerHybrid takes ~20s to compute heuristic lookup table"
ros2 launch "${WS_ROOT}/launch/navigation/nav2_bringup.launch.py" \
    use_sim_time:=false \
    autostart:=true \
    map_topic:=/map \
    odom_topic:=/visual_slam/tracking/odometry &
NAV2_PID=$!
echo "$NAV2_PID" >> "$PID_FILE"

# ---- Wait for all lifecycle nodes to become active ---------------------------
# SmacPlannerHybrid needs ~20s to compute its 20m lookup table (O(n²) on ARM).
# We poll every 2s with a 60s timeout, showing progress indicators:
#   ✓ = active   ○ = configured (waiting for activation)   · = not ready
info "Waiting for Nav2 lifecycle nodes to become active (may take ~25s)..."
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
    # Progress display every 5s
    if [ $((ELAPSED % 5)) -eq 0 ] && [ $ELAPSED -gt 0 ]; then
        echo -n "  [${ELAPSED}s] "
        for node in $ALL_NAMES; do
            state=$(ros2 lifecycle get "/$node" 2>/dev/null | tail -1 | grep -oE "active|inactive|unconfigured|finalized" || echo "-")
            case "$state" in
                active)   echo -n "✓" ;;
                inactive) echo -n "○" ;;
                *)        echo -n "·" ;;
            esac
        done
        echo "  (✓=active ○=configured ·=pending)"
    fi
    sleep 2
    ELAPSED=$((ELAPSED + 2))
done

if [ $ELAPSED -ge $MAX_WAIT ]; then
    warn "Timeout after ${MAX_WAIT}s — some nodes may still be starting"
fi

# ---- Verify Lifecycle Nodes -------------------------------------------------
echo ""
info "=== Lifecycle Node Status ==="
for node in $ALL_NAMES; do
    state=$(ros2 lifecycle get "/$node" 2>/dev/null | tail -1 | grep -oE "active|inactive|unconfigured|finalized" || echo "-")
    case "$state" in
        active)   echo -e "  ${GREEN}✓${NC} $node ($state)" ;;
        inactive) echo -e "  ${YELLOW}⚠${NC}  $node ($state) — still in configuration phase" ;;
        *)        echo -e "  ${RED}✗${NC} $node ($state) — lifecycle manager may still be working" ;;
    esac
done

# ---- Summary -----------------------------------------------------------------
echo ""
info "=== Phase 1 Ready ==="
echo "  TF tree:      map → odom → base_link"
echo "  Map:          $MAP_YAML"
echo "  Planner:      Smac Hybrid-A* (GridBased)"
echo "  Controller:   MPPI (FollowPath)"
echo ""
echo "  Verification steps:"
echo "    1. RViz:  Add /map, /global_costmap/costmap, /plan, /local_costmap/costmap"
echo "    2. Tool:  Use '2D Goal Pose' to set a navigation goal"
echo "    3. Check: ros2 topic echo /plan"
echo "    4. Check: ros2 topic echo /cmd_vel"
echo ""
echo "  PIDs saved to: $PID_FILE"
echo "  Press Ctrl+C to stop all processes."
echo ""

# Wait for user to interrupt
wait
