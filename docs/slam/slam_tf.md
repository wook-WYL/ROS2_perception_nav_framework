# VSLAM TF Tree — REP-105 Compliant

## Current TF Tree (Verified)

```
map                           ← world-fixed, published by VSLAM
 └── odom                     ← odometry drift, published by VSLAM @ 30 Hz
      └── base_link           ← robot center, published by VSLAM @ 30 Hz
           └── camera_link    ← static TF (0.15, 0, 0.35) from launch file
                └── camera_left_ir_frame          ← driver TF @ 30 Hz
                     ├── camera_left_ir_optical_frame   ← driver TF @ 30 Hz
                     ├── camera_right_ir_frame          ← driver TF @ 30 Hz
                     │    └── camera_right_ir_optical_frame  ← driver TF @ 30 Hz
                     ├── camera_accel_frame              ← driver TF @ 30 Hz
                     │    └── camera_accel_optical_frame      ← driver TF @ 30 Hz
                     └── camera_gyro_frame               ← driver TF @ 30 Hz
                          └── camera_gyro_optical_frame       ← driver TF @ 30 Hz
```

## Frame Details

### Root Frames

| Frame | Parent | Publisher | Rate | Type |
|---|---|---|---|---|
| `map` | (root) | `visual_slam_node` | 30 Hz | world-fixed |
| `odom` | `map` | `visual_slam_node` | 30 Hz | continuous drift |
| `base_link` | `odom` | `visual_slam_node` | 30 Hz | robot body |

### Static Transform

| Transform | Value | Publisher |
|---|---|---|
| `base_link → camera_link` | x=0.15, y=0, z=0.35, rpy=0 | `static_transform_publisher` (launch file) |

### Dynamic Transforms (Camera Driver)

| Transform | Rate | Notes |
|---|---|---|
| `camera_link → camera_left_ir_frame` | 30 Hz | Identity (sensor origin) |
| `camera_left_ir_frame → camera_left_ir_optical_frame` | 30 Hz | Optical convention rotation |
| `camera_left_ir_frame → camera_right_ir_frame` | 30 Hz | y=-0.09515m (baseline) |
| `camera_right_ir_frame → camera_right_ir_optical_frame` | 30 Hz | Optical convention rotation |
| `camera_left_ir_frame → camera_accel_frame` | 30 Hz | IMU accel offset |
| `camera_left_ir_frame → camera_gyro_frame` | 30 Hz | IMU gyro offset |

### Optical Frame Convention

All `*_optical_frame` transforms apply the standard ROS optical convention rotation:
- x-forward, y-left, z-up → x-right, y-down, z-forward
- Rotation: (x=-0.5, y=0.5, z=-0.5, w=0.5) — 180° around forward axis

## VSLAM Published Transforms

### odom → base_link

Published at 30 Hz from stereo VIO pose estimates. This is the core odometry output.

- Continuous, smooth
- Drifts over time (no loop closure when `enable_localization_n_mapping: false`)
- Used by Nav2 for local planning

### map → odom

Published at 30 Hz. With localization disabled, this is set as identity initially.
When localization is enabled, map→odom is updated on loop closure detection.

## Verification Commands

```bash
# Full TF tree
ros2 run tf2_tools view_frames

# Check specific transform
ros2 run tf2_ros tf2_echo base_link camera_link

# Monitor TF rate
ros2 topic hz /tf

# Check TF errors
ros2 run tf2_ros tf2_monitor

# Verify REP-105 chain
ros2 run tf2_ros tf2_echo map base_link
```

## Known TF Issues

1. **base_link not visible initially**: The static TF publisher creates `base_link → camera_link` but `base_link` only becomes visible once VSLAM publishes `odom → base_link`. This is expected — VSLAM must initialize first.

2. **camera_link double parent**: VSLAM publishes `odom → base_link` and static TF publishes `base_link → camera_link`. No conflict — these chain together correctly.

3. **Optical frame convention**: The Orbbec driver uses ROS-standard optical frame conventions, compatible with Isaac ROS VSLAM.

## Future TF Expansions

```
map
 └── odom
      └── base_footprint        (from robot_state_publisher)
           └── base_link        (from VSLAM + static)
                ├── camera_link (current)
                │    └── ... sensor frames
                ├── imu_link    (static)
                └── lidar_link  (future)
```
