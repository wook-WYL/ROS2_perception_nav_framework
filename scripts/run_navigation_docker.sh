#!/bin/bash
# ============================================================================
# run_navigation_docker.sh — Launch Full Navigation Pipeline in Docker
#
# Starts: costmap_bridge + Nav2 + robot_controller inside Docker container.
# Requires: Camera driver (HOST) + Mapping pipeline (Docker) already running.
#
# Usage:
#   ./scripts/run_navigation_docker.sh
#   ./scripts/run_navigation_docker.sh /path/to/custom_nav2_params.yaml
# ============================================================================
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
WORKSPACE_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"

echo "============================================"
echo " Nav2 Navigation — Docker Launcher"
echo "============================================"
echo " ROS_DOMAIN_ID:   ${ROS_DOMAIN_ID:-99}"
echo " Workspace:       ${WORKSPACE_DIR}"
echo "============================================"

# -- X11 forwarding (optional, only for RViz) ----------------------------------
_x11_sock="/tmp/.X11-unix"
_x11_mount=""
_xauth_mount=""
_display_env="${DISPLAY:-}"

if [ -S "${_x11_sock}" ] && [ -n "${_display_env}" ]; then
    _x11_mount="-v ${_x11_sock}:${_x11_sock}:ro"
    if [ -f "${XAUTHORITY:-$HOME/.Xauthority}" ]; then
        _xauth_mount="-v ${XAUTHORITY:-$HOME/.Xauthority}:/home/jetson/.Xauthority:ro"
    fi
    echo "[INFO] X11 available — RViz will work."
else
    echo "[INFO] Headless mode — X11 not available, RViz will not open."
fi

# -- Custom params ------------------------------------------------------------
CUSTOM_PARAMS="${1:-}"
PARAMS_FILE="/workspaces/ros2_framework/config/nav2/nav2_params.yaml"
if [ -n "$CUSTOM_PARAMS" ]; then
    PARAMS_FILE="$CUSTOM_PARAMS"
fi

# -- Launch navigation ---------------------------------------------------------
docker run --rm -it \
    --name ros2_nav2 \
    --network host \
    --privileged \
    --ipc host \
    --pid host \
    -e DISPLAY="${_display_env}" \
    -e NVIDIA_VISIBLE_DEVICES=all \
    -e NVIDIA_DRIVER_CAPABILITIES=all \
    -e ROS_DOMAIN_ID="${ROS_DOMAIN_ID:-99}" \
    -e RMW_IMPLEMENTATION="${RMW_IMPLEMENTATION:-rmw_fastrtps_cpp}" \
    -e FASTRTPS_DEFAULT_PROFILES_FILE="/workspaces/ros2_framework/config/environment/fastdds.xml" \
    -e QT_X11_NO_MITSHM=1 \
    ${_x11_mount} \
    ${_xauth_mount} \
    -v "/etc/localtime:/etc/localtime:ro" \
    -v "/dev:/dev" \
    -v "${WORKSPACE_DIR}:/workspaces/ros2_framework:rw" \
    -v "/home/jetson/workspaces/isaac_ros-dev:/workspaces/isaac_ros-dev:ro" \
    isaac_ros_dev-aarch64:latest \
    /bin/bash -c '
        # Clear host env pollution (AMENT_PREFIX_PATH etc. leak into container
        # and cause "not found" errors for workspaces that dont exist here).
        unset AMENT_PREFIX_PATH COLCON_PREFIX_PATH PYTHONPATH
        unset LD_LIBRARY_PATH CMAKE_PREFIX_PATH

        # Source ROS2 base
        source /opt/ros/humble/setup.bash

        # Source Isaac ROS (read-only, has Nav2 + GPU packages)
        if [ -f /workspaces/isaac_ros-dev/install/setup.bash ]; then
            source /workspaces/isaac_ros-dev/install/setup.bash
        fi

        # Source framework overlay
        if [ -f /workspaces/ros2_framework/install/setup.bash ]; then
            source /workspaces/ros2_framework/install/setup.bash
        fi

        # Verify Nav2 packages are available
        echo "[Nav2] Checking Nav2 packages..."
        ros2 pkg list 2>/dev/null | grep -E "nav2_controller|nav2_planner|nav2_costmap" || \
            echo "[Nav2] WARNING: Some Nav2 packages may be missing"

        echo "[Nav2] ========================================"
        echo "[Nav2] Launching navigation pipeline..."
        echo "[Nav2] Params: '"${PARAMS_FILE}"'"
        echo "[Nav2] ========================================"

        ros2 launch /workspaces/ros2_framework/launch/navigation/navigation_pipeline.launch.py \
            params_file:='"${PARAMS_FILE}"'
    '
