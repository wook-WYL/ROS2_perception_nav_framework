---
status: current
last_verified: 2026-07-09
---

# SLAM TF Tree

> Visual SLAM 发布的 TF 变换 — REP-105 合规

---

## Current TF Tree

```
map
 └── odom
       └── base_link
             └── camera_link
                   ├── camera_depth_optical_frame
                   ├── camera_color_optical_frame
                   ├── camera_left_ir_optical_frame
                   ├── camera_right_ir_optical_frame
                   ├── camera_accel_optical_frame
                   └── camera_gyro_optical_frame
```

## Publishers

| Transform | Publisher | Rate | Description |
|-----------|-----------|------|-------------|
| `map` → `odom` | Visual SLAM (loop closure) | ~1 Hz | Drift correction — may jump |
| `odom` → `base_link` | Visual SLAM (VIO) | ~30 Hz | Continuous — smooth |
| `base_link` → `camera_link` | static_transform_publisher | static | x=0.15, z=0.35 |
| `camera_link` → `camera_*_optical_frame` | orbbec_camera_node | 30 Hz | Device calibration |

## REP-105 Compliance

```
map:     Gravity-aligned, world-fixed (from VSLAM loop closure)
odom:    Continuous, drifts over time (from VSLAM VIO)
base_link: Robot center

Key Rule: map→odom may jump (correction), odom→base_link must be smooth ✓
```

## Verification

```bash
# Check full chain
ros2 run tf2_ros tf2_echo map base_link
# Must succeed — if not, SLAM may not be publishing TF

# Check at what rate
ros2 topic hz /tf
# Should be ~30 Hz

# Visualize
ros2 run tf2_tools view_frames
```
