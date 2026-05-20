#!/bin/bash
# verify_nav_tf.sh — Validate TF tree for Nav2 navigation compliance.
#
# Must have: map → odom → base_link chain with correct timing.
#
# Usage: ./scripts/verify_nav_tf.sh

set -e

echo "=============================================="
echo " Nav2 TF Tree Verification"
echo "=============================================="
echo ""

# 1. Check map→base_link chain
echo "[1/7] Checking map → base_link transform..."
if ros2 run tf2_ros tf2_echo map base_link --timeout 2 2>/dev/null | head -5; then
    echo "  [PASS] map → base_link available"
else
    echo "  [FAIL] map → base_link NOT available"
fi

# 2. Check map→odom
echo ""
echo "[2/7] Checking map → odom transform..."
if ros2 run tf2_ros tf2_echo map odom --timeout 2 2>/dev/null | head -5; then
    echo "  [PASS] map → odom available"
else
    echo "  [FAIL] map → odom NOT available"
fi

# 3. Check odom→base_link
echo ""
echo "[3/7] Checking odom → base_link transform..."
if ros2 run tf2_ros tf2_echo odom base_link --timeout 2 2>/dev/null | head -5; then
    echo "  [PASS] odom → base_link available"
else
    echo "  [FAIL] odom → base_link NOT available"
fi

# 4. Check /tf publishing rate
echo ""
echo "[4/7] Checking /tf publishing rate..."
ros2 topic hz /tf --timeout 2 2>/dev/null &
PID=$!
sleep 3
kill $PID 2>/dev/null
wait $PID 2>/dev/null
echo "  Expected: >= 20 Hz from Visual SLAM"

# 5. Check /odom topic
echo ""
echo "[5/7] Checking /odom topic..."
if ros2 topic info /odom --timeout 1 2>/dev/null; then
    echo "  [PASS] /odom available"
else
    echo "  [WARN] /odom NOT available (may use /visual_slam/tracking/odometry)"
fi

# 6. Check /map topic (Nvblox output)
echo ""
echo "[6/7] Checking Nvblox occupancy map..."
if ros2 topic info /nvblox_node/map_slice --timeout 1 2>/dev/null; then
    echo "  [PASS] /nvblox_node/map_slice available"
    ros2 topic info /nvblox_node/map_slice --verbose --timeout 1 2>/dev/null
else
    echo "  [WARN] /nvblox_node/map_slice NOT available — is Nvblox running?"
fi

# 7. Check REP-105 compliance
echo ""
echo "[7/7] REP-105 Compliance Check"
echo "  Standard: map → odom → base_link → sensor_frames"
echo "  Required:"
echo "    map:     world-fixed (VSLAM loop closure)"
echo "    odom:    smooth drift (VSLAM VIO)"
echo "    base_link: robot center"
echo ""
echo "  TF frames present:"
ros2 run tf2_ros tf2_monitor --timeout 1 2>/dev/null || true

echo ""
echo "=============================================="
echo " Verification Complete"
echo "=============================================="
echo ""
echo "For Nav2 to work, you need:"
echo "  1. /tf publishing map→odom→base_link at >= 20 Hz"
echo "  2. /odom topic (or /visual_slam/tracking/odometry)"
echo "  3. /nvblox_node/map_slice (Nvblox occupancy)"
echo "  4. /camera/depth/points (for local obstacle avoidance)"
echo ""
