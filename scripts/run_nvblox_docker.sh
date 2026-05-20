#!/bin/bash
# ============================================================================
# run_nvblox_docker.sh — Launch Nvblox ONLY (VSLAM already running separately)
#
# Usage:
#   ./scripts/run_nvblox_docker.sh
#   ./scripts/run_nvblox_docker.sh enable_esdf:=false
# ============================================================================
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
WORKSPACE_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
ADDITIONAL_ARGS="$@"

echo "============================================"
echo " Nvblox Mapping — Docker Launcher"
echo "============================================"
echo " ROS_DOMAIN_ID:   ${ROS_DOMAIN_ID:-99}"
echo "============================================"

docker run --rm -it \
    --name ros2_nvblox \
    --network host \
    --privileged \
    --ipc host \
    --pid host \
    -e DISPLAY="${DISPLAY:-:0}" \
    -e NVIDIA_VISIBLE_DEVICES=all \
    -e NVIDIA_DRIVER_CAPABILITIES=all \
    -e ROS_DOMAIN_ID="${ROS_DOMAIN_ID:-99}" \
    -e RMW_IMPLEMENTATION="${RMW_IMPLEMENTATION:-rmw_fastrtps_cpp}" \
    -v "/tmp/.X11-unix:/tmp/.X11-unix:ro" \
    -v "/etc/localtime:/etc/localtime:ro" \
    -v "/dev:/dev" \
    -v "${WORKSPACE_DIR}:/workspaces/ros2_framework:rw" \
    isaac_ros_dev-aarch64:latest \
    /bin/bash -c "
        source /opt/ros/humble/setup.bash
        if [ -f /workspaces/ros2_framework/install/setup.bash ]; then
            source /workspaces/ros2_framework/install/setup.bash
        fi
        echo '[Nvblox] Launching Nvblox reconstruction...'
        ros2 launch nvblox_mapping nvblox_bringup.launch.py ${ADDITIONAL_ARGS}
    "
