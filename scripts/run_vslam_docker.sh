#!/bin/bash
# ============================================================================
# run_vslam_docker.sh — Launch Isaac ROS Visual SLAM in Docker container
#
# The camera driver runs directly on the Jetson Orin NX host.
# This script launches the Visual SLAM node inside the isaac_ros_dev
# Docker container, which has the required Isaac ROS packages.
#
# Communication: ROS2 DDS via host networking (ROS_DOMAIN_ID=99).
#
# Usage:
#   ./scripts/run_vslam_docker.sh
#   ./scripts/run_vslam_docker.sh camera_name:=camera_front
#   ./scripts/run_vslam_docker.sh enable_imu_fusion:=true
# ============================================================================
set -euo pipefail

CAMERA_NAME="${1:-camera}"
ADDITIONAL_ARGS="${@:2}"

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
WORKSPACE_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"

echo "============================================"
echo " Isaac ROS Visual SLAM — Docker Launcher"
echo "============================================"
echo " Camera name:     ${CAMERA_NAME}"
echo " Workspace dir:   ${WORKSPACE_DIR}"
echo " Isaac ROS image: isaac_ros_dev-aarch64:latest"
echo " ROS_DOMAIN_ID:   ${ROS_DOMAIN_ID:-99}"
echo "============================================"

docker run --rm -it \
    --name ros2_visual_slam \
    --network host \
    --privileged \
    --ipc host \
    --pid host \
    -e DISPLAY="${DISPLAY:-:0}" \
    -e NVIDIA_VISIBLE_DEVICES=all \
    -e NVIDIA_DRIVER_CAPABILITIES=all \
    -e ROS_DOMAIN_ID="${ROS_DOMAIN_ID:-99}" \
    -e RMW_IMPLEMENTATION="${RMW_IMPLEMENTATION:-rmw_fastrtps_cpp}" \
    -e RCUTILS_COLORIZED_OUTPUT=1 \
    -v "/tmp/.X11-unix:/tmp/.X11-unix:ro" \
    -v "/etc/localtime:/etc/localtime:ro" \
    -v "/dev:/dev" \
    -v "${WORKSPACE_DIR}:/workspaces/ros2_framework:rw" \
    isaac_ros_dev-aarch64:latest \
    /bin/bash -c "
        echo '[VSLAM Container] Sourcing ROS2 Humble + Framework workspace...'
        source /opt/ros/humble/setup.bash
        if [ -f /workspaces/ros2_framework/install/setup.bash ]; then
            source /workspaces/ros2_framework/install/setup.bash
            echo '[VSLAM Container] Framework workspace sourced.'
        else
            echo '[VSLAM Container] WARNING: Framework workspace not built. Using raw launch.'
        fi
        echo '[VSLAM Container] Container packages available:'
        ros2 pkg list | grep -E 'isaac_ros_visual_slam|camera_driver' || true
        echo '[VSLAM Container] Launching Isaac ROS Visual SLAM for Gemini 335L...'
        ros2 launch camera_driver visual_slam_docker.launch.py \
            camera_name:=${CAMERA_NAME} \
            ${ADDITIONAL_ARGS}
    "
