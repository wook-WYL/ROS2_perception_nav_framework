---
status: current
last_verified: 2026-07-09
verified_against: launch/perception/perception_bringup.launch.py
---

# Visual SLAM Debugging Guide

> Isaac ROS Visual SLAM 调试方法 — 含立体视觉诊断

---

## 1. Quick Diagnostic

```bash
# Is VSLAM running?
ros2 node info /visual_slam_node

# Is it receiving images?
ros2 topic hz /visual_slam/image_0
ros2 topic hz /visual_slam/image_1

# Is it publishing odometry?
ros2 topic hz /visual_slam/tracking/odometry

# Is TF tree intact?
ros2 run tf2_ros tf2_echo map base_link
```

## 2. Common Debug Scenarios

### 2.1 VSLAM Not Initializing

```bash
# Check input images are arriving
ros2 topic hz /camera/left_ir/image_raw
ros2 topic hz /camera/right_ir/image_raw

# Check resolution matches VSLAM config (848x480)
ros2 topic echo /camera/left_ir/image_raw --once | grep -E "width|height"

# Check camera_info is published
ros2 topic echo /camera/left_ir/camera_info --once | grep -E "fx|fy|width|height"
```

### 2.2 Poor Tracking Quality

```bash
# Monitor tracking status
ros2 topic echo /visual_slam/tracking/odometry --once

# Check frame rate
ros2 topic hz /visual_slam/tracking/odometry
# Should be ~30 Hz — if lower, GPU may be overloaded

# Check TF latency
ros2 run tf2_ros tf2_monitor
```

### 2.3 Stereo Sync Issues

```bash
# Verify both IR streams at same rate
ros2 topic hz /camera/left_ir/image_raw &
ros2 topic hz /camera/right_ir/image_raw &
# Both should show ~30 Hz

# Check frame_sync enabled in camera config
ros2 param get /camera/ob_camera_node enable_frame_sync

# Check jitter threshold in VSLAM
ros2 param get /visual_slam_node image_jitter_threshold_ms
```

### 2.4 TF Chain Broken

```bash
# Full TF tree visualization
ros2 run tf2_tools view_frames

# Check each link in the chain
ros2 run tf2_ros tf2_echo map odom          # From VSLAM (~1 Hz)
ros2 run tf2_ros tf2_echo odom base_link    # From VSLAM (~30 Hz)
ros2 run tf2_ros tf2_echo base_link camera_link  # Static

# Check TF publishing rate
ros2 topic hz /tf
ros2 topic hz /tf_static
```

## 3. Debug Logging

```bash
# Launch VSLAM with debug output
ros2 launch visual_slam visual_slam_bringup.launch.py \
    ros_args:='--log-level debug'

# Check specific node logs
ros2 run rqt_console rqt_console
```

## 4. VSLAM Parameter Tuning at Runtime

```bash
# View all VSLAM parameters
ros2 param list /visual_slam_node

# Get specific parameter
ros2 param get /visual_slam_node localization_sensitivity

# Set parameter at runtime (temporary)
ros2 param set /visual_slam_node localization_sensitivity 0.15

# Enable image denoising (if texture-poor environment)
ros2 param set /visual_slam_node enable_image_denoising true
```

## 5. Performance Monitoring

```bash
# GPU usage
nvidia-smi

# CPU usage of VSLAM node
top -p $(pgrep -f visual_slam_node)

# Topic bandwidth
ros2 topic bw /camera/left_ir/image_raw
ros2 topic bw /camera/right_ir/image_raw
ros2 topic bw /tf
```

## 6. Map Save/Load for Debug

```bash
# VSLAM saves map on shutdown by default
# Check save directory: /workspaces/ros2_framework/data/maps
# Map name: visual_slam_map

# Load map on next startup
# Set in visual_slam_params.yaml: load_map_on_startup: true
```

## 7. Complete Diagnostic Script

```bash
#!/bin/bash
# Quick VSLAM health check
echo "=== VSLAM Diagnostic ==="

echo -n "Node running: "
ros2 node list 2>/dev/null | grep visual_slam_node || echo "NOT FOUND"

echo -n "IR left rate: "
ros2 topic hz /camera/left_ir/image_raw --window 5 2>/dev/null | tail -1

echo -n "IR right rate: "
ros2 topic hz /camera/right_ir/image_raw --window 5 2>/dev/null | tail -1

echo -n "Odometry rate: "
ros2 topic hz /visual_slam/tracking/odometry --window 5 2>/dev/null | tail -1

echo -n "TF chain: "
timeout 3 ros2 run tf2_ros tf2_echo map base_link 2>/dev/null && echo "OK" || echo "BROKEN"

echo "=== Done ==="
```
