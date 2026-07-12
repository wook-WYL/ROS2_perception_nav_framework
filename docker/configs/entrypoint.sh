#!/bin/bash
# ============================================================================
# ROS2 Framework Entrypoint
# Sources the workspace overlay on container start.
# ============================================================================
set -e

# --- Clear HOST environment to avoid path pollution -------------------------
# HOST AMENT/COLCON/PYTHON/LD paths point to /home/jetson/...
# but Docker uses /workspaces/ros2_framework. Mixing both breaks everything.
unset AMENT_PREFIX_PATH COLCON_PREFIX_PATH PYTHONPATH
unset LD_LIBRARY_PATH CMAKE_PREFIX_PATH

# --- Source ROS2 base -------------------------------------------------------
if [ -f /opt/ros/humble/setup.bash ]; then
    source /opt/ros/humble/setup.bash
elif [ -f /opt/ros/humble/install/setup.bash ]; then
    source /opt/ros/humble/install/setup.bash
fi

# --- Source Isaac ROS workspace (read-only layer) ---------------------------
if [ -f /workspaces/isaac_ros-dev/install/setup.bash ]; then
    source /workspaces/isaac_ros-dev/install/setup.bash
fi

# --- Source framework workspace overlay (user code) -------------------------
SETUP_FILE="/workspaces/ros2_framework/install/setup.bash"
if [ -f "${SETUP_FILE}" ]; then
    source "${SETUP_FILE}"
else
    echo "[entrypoint] Framework overlay not built yet. Run './scripts/build_all.sh' inside container."
fi

# --- DDS discovery: set unique RMW ID from hostname hash --------------------
export ROS_DOMAIN_ID=${ROS_DOMAIN_ID:-99}
export RMW_IMPLEMENTATION=${RMW_IMPLEMENTATION:-rmw_fastrtps_cpp}

# --- GPU env check ----------------------------------------------------------
if command -v nvidia-smi &> /dev/null; then
    echo "[entrypoint] GPU: $(nvidia-smi --query-gpu=name --format=csv,noheader 2>/dev/null || echo 'detected')"
fi

echo "[entrypoint] ROS_DOMAIN_ID=${ROS_DOMAIN_ID}  RMW=${RMW_IMPLEMENTATION}"
echo "[entrypoint] Workspace: ${ISAAC_ROS_WS:-/workspaces/ros2_framework}"

exec "$@"
