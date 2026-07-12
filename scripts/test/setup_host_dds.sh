#!/bin/bash
# ============================================================================
# setup_host_dds.sh — Configure host-side DDS for cross-container communication.
#
# FastDDS uses Shared Memory Transport by default for same-host processes.
# But Docker container SHM segments are not compatible with host SHM segments,
# even with --net=host + --ipc=host.
#
# This script disables SHM, forcing UDP-only transport. Must be sourced
# before running rviz2 or any host-side ROS2 tool.
#
# Usage:
#   source /home/jetson/workspaces/ros2_perception_nav_framework/scripts/test/setup_host_dds.sh
#   # Or add to ~/.bashrc for permanent setup
# ============================================================================

WS_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
FASTDDS_XML="${WS_DIR}/config/dds/fastdds.xml"

if [ -f "${FASTDDS_XML}" ]; then
    export FASTRTPS_DEFAULT_PROFILES_FILE="${FASTDDS_XML}"
    export ROS_DOMAIN_ID=${ROS_DOMAIN_ID:-99}
    echo "[setup_host_dds] FASTRTPS_DEFAULT_PROFILES_FILE=${FASTDDS_XML}"
    echo "[setup_host_dds] ROS_DOMAIN_ID=${ROS_DOMAIN_ID}"

    # Restart ros2 daemon to pick up new transport config
    ros2 daemon stop 2>/dev/null || true
    echo "[setup_host_dds] DDS configured for cross-container UDP transport"
else
    echo "[setup_host_dds] ERROR: FastDDS config not found at ${FASTDDS_XML}"
    echo "[setup_host_dds] Run: ls /home/jetson/workspaces/ros2_perception_nav_framework/config/dds/"
    return 1
fi
