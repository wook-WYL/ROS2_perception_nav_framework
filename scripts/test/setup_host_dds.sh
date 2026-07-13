#!/bin/bash
# ============================================================================
# setup_host_dds.sh — Configure host-side DDS for cross-container communication.
#
# CycloneDDS replaces FastDDS as the RMW layer because FastDDS SHM transport
# causes data delivery failures between HOST and Docker processes.
# CycloneDDS uses UDP unicast by default — no special transport config needed.
#
# Usage:
#   source /home/jetson/workspaces/ros2_perception_nav_framework/scripts/test/setup_host_dds.sh
#   # Or add to ~/.bashrc for permanent setup
# ============================================================================

export RMW_IMPLEMENTATION=rmw_cyclonedds_cpp
export ROS_DOMAIN_ID=${ROS_DOMAIN_ID:-99}

echo "[setup_host_dds] RMW_IMPLEMENTATION=${RMW_IMPLEMENTATION}"
echo "[setup_host_dds] ROS_DOMAIN_ID=${ROS_DOMAIN_ID}"

# Restart ros2 daemon to pick up new RMW
ros2 daemon stop 2>/dev/null || true
ros2 daemon start 2>/dev/null || true

echo "[setup_host_dds] CycloneDDS configured — HOST↔Docker communication ready"
