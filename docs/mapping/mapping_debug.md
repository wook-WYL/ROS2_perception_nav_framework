---
status: current
last_verified: 2026-07-09
---

# Mapping Debug Guide

> Nvblox + VSLAM 建图管线调试

---

## Quick Diagnostics

```bash
# Are inputs available?
ros2 topic hz /camera/depth/image_raw          # → ~30 Hz
ros2 run tf2_ros tf2_echo map base_link         # → updating

# Is Nvblox running?
ros2 node info /nvblox_node

# Is map being published?
ros2 topic hz /nvblox_node/map_slice            # → ~5 Hz
```

## Common Issues

### No Map Published

```bash
# Check depth input
ros2 topic hz /camera/depth/image_raw

# Check TF chain
ros2 run tf2_ros tf2_echo map base_link

# Check camera_info
ros2 topic echo /camera/depth/camera_info --once | grep -E "fx|width"
```

### ESDF Slice Empty

```bash
# Verify ESDF enabled
ros2 param get /nvblox_node esdf_mode
# Should be "2d" or "3d" — not "off"

# Check ESDF output
ros2 topic echo /nvblox_node/combined_esdf_slice --once
```

### High GPU Memory

```bash
nvidia-smi
# If >80%, increase voxel_size in nvblox_base.yaml or reduce mesh rate
```

### Map Drift Over Time

```bash
# Check VSLAM odom quality
ros2 topic echo /visual_slam/tracking/odometry --once

# Check TF correction rate
ros2 topic hz /tf  # Should be ~30 Hz
```
