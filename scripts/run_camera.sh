#!/bin/bash
# ============================================================================
# run_camera.sh — Launch Gemini 335L camera
#
# Usage:
#   ./run_camera.sh                    # Default settings
#   ./run_camera.sh HighAccuracy       # With depth preset
#   ./run_camera.sh Default false      # Without point cloud
# ============================================================================
set -e

DEPTH_PRESET="${1:-Default}"
ENABLE_PC="${2:-true}"
CAMERA_NAME="${3:-camera}"

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
WS_DIR="$(dirname "$SCRIPT_DIR")"

echo "============================================"
echo " Gemini 335L Camera Launch"
echo " Depth Preset:  ${DEPTH_PRESET}"
echo " Point Cloud:   ${ENABLE_PC}"
echo " Camera Name:   ${CAMERA_NAME}"
echo "============================================"

cd "${WS_DIR}"

# Source ROS2
source /opt/ros/humble/setup.bash

# Source workspace
if [ -f install/setup.bash ]; then
    source install/setup.bash
fi

ros2 launch camera_driver camera.launch.py \
    camera_name:=${CAMERA_NAME} \
    depth_preset:=${DEPTH_PRESET} \
    enable_point_cloud:=${ENABLE_PC} \
    enable_colored_point_cloud:=${ENABLE_PC}
