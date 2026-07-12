#!/bin/bash
# ============================================================================
# run_mapping_docker.sh — Launch Visual SLAM + Nvblox Mapping in Docker
#
# Prerequisites:
#   1. Camera driver running on host
#   2. ROS_DOMAIN_ID exported (default 99)
#   3. nvidia-container-toolkit installed (for GPU access)
#
# Usage:
#   ./scripts/run_mapping_docker.sh
#   ./scripts/run_mapping_docker.sh --with-vslam --debug
#   ./scripts/run_mapping_docker.sh --depth /camera_front/depth/image_raw
# ============================================================================
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
WORKSPACE_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
PYTHON_LAUNCHER="/workspaces/ros2_framework/scripts/launch_nvblox.py"
EXTRA_ARGS="${@:---with-vslam}"

echo "============================================"
echo " Mapping Pipeline — Docker Launcher"
echo "============================================"
echo " Workspace dir:   ${WORKSPACE_DIR}"
echo " Isaac ROS image: isaac_ros_dev-aarch64:latest"
echo " ROS_DOMAIN_ID:   ${ROS_DOMAIN_ID:-99}"
echo " Args:            ${EXTRA_ARGS}"
echo "============================================"

if ! ros2 topic list 2>/dev/null | grep -q "/camera/"; then
    echo ""
    echo "WARNING: No /camera/* topics found on host!"
    echo "Start the camera driver first:"
    echo "  source install/setup.bash"
    echo "  ros2 launch camera_driver camera.launch.py enable_point_cloud:=false"
    echo ""
    read -rp "Continue anyway? [y/N] " yn
    case $yn in
        [Yy]*) ;;
        *) exit 1 ;;
    esac
fi

docker run --rm -it \
    --name ros2_mapping \
    --runtime=nvidia \
    --gpus all \
    --network host \
    --privileged \
    --ipc host \
    --pid host \
    --shm-size=256m \
    -e DISPLAY="${DISPLAY:-:0}" \
    -e NVIDIA_VISIBLE_DEVICES=all \
    -e NVIDIA_DRIVER_CAPABILITIES=all \
    -e ROS_DOMAIN_ID="99" \
    -e RMW_IMPLEMENTATION="${RMW_IMPLEMENTATION:-rmw_fastrtps_cpp}" \
    -e RCUTILS_COLORIZED_OUTPUT=1 \
    -v "/tmp/.X11-unix:/tmp/.X11-unix:ro" \
    -v "/etc/localtime:/etc/localtime:ro" \
    -v "/dev:/dev" \
    -v "${WORKSPACE_DIR}:/workspaces/ros2_framework:rw" \
    -v "/home/jetson/workspaces/isaac_ros-dev:/workspaces/isaac_ros-dev:ro" \
    isaac_ros_dev-aarch64:latest \
    /bin/bash -c '
        # Clear host env pollution to avoid "not found" errors
        unset AMENT_PREFIX_PATH COLCON_PREFIX_PATH PYTHONPATH
        unset LD_LIBRARY_PATH CMAKE_PREFIX_PATH

        source /opt/ros/humble/setup.bash

        if [ -f /workspaces/isaac_ros-dev/install/setup.bash ]; then
            source /workspaces/isaac_ros-dev/install/setup.bash
        fi

        if [ -f /workspaces/ros2_framework/install/setup.bash ]; then
            source /workspaces/ros2_framework/install/setup.bash
        fi

        echo "[Mapping] Launching VSLAM + Nvblox pipeline..."
        python3 '"${PYTHON_LAUNCHER}"' '"${EXTRA_ARGS}"'
    '
