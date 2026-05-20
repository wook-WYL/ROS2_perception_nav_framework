# Mapping TF Tree — Nvblox Spatial Reference Frames

## Required TF Tree

```
map                           ← Published by: Isaac ROS Visual SLAM
└── odom                      ← Published by: Isaac ROS Visual SLAM
    └── base_link             ← Published by: Isaac ROS Visual SLAM
        └── camera_link       ← Published by: static_transform_publisher (host)
            ├── camera_depth_optical_frame   ← Published by: Camera Driver
            ├── camera_color_optical_frame   ← Published by: Camera Driver
            ├── camera_left_ir_optical_frame ← Published by: Camera Driver
            └── camera_right_ir_optical_frame ← Published by: Camera Driver
```

## Frame Details

### map
- **Publisher**: Isaac ROS Visual SLAM
- **Type**: Dynamic (updated each frame)
- **Parent**: none (world origin)
- **Purpose**: Global reference frame, origin at VSLAM initialization pose

### odom
- **Publisher**: Isaac ROS Visual SLAM
- **Type**: Dynamic (continuous)
- **Parent**: map
- **Purpose**: REP-105 compliant odom frame, drifts over time

### base_link
- **Publisher**: Isaac ROS Visual SLAM
- **Type**: Dynamic (each frame)
- **Parent**: odom
- **Purpose**: Robot base frame, estimated by visual odometry

### camera_link
- **Publisher**: static_transform_publisher (host)
- **Type**: Static
- **Parent**: base_link
- **Offset**: x=0.15, y=0.0, z=0.35
- **Purpose**: Camera sensor mounting frame

### camera_color_optical_frame
- **Publisher**: Camera Driver (orbbec_camera)
- **Type**: Static (from camera calibration)
- **Parent**: camera_link (via camera_color_frame)
- **Purpose**: Optical frame for color/depth sensor (z-forward)
- **Note**: Depth image is registered to this frame when `depth_registration: true`

### camera_left_ir_optical_frame
- **Publisher**: Camera Driver
- **Type**: Static
- **Parent**: camera_link
- **Purpose**: Left IR sensor optical frame

### camera_right_ir_optical_frame
- **Publisher**: Camera Driver
- **Type**: Static
- **Parent**: camera_link
- **Baseline**: 95.15mm from left IR
- **Purpose**: Right IR sensor optical frame

## TF Publishers

| Publisher | Location | Transforms | Rate |
|-----------|----------|------------|------|
| Isaac ROS Visual SLAM | Docker | map→odom, odom→base_link | 30 Hz |
| static_transform_publisher | Host | base_link→camera_link | Static |
| Camera Driver (orbbec_camera) | Host | camera internal frames | 30 Hz |

## Nvblox TF Usage

Nvblox uses TF for two purposes:

### 1. Pose Estimation
- Looks up `robot_frame` (base_link) in `global_frame` (map)
- Resolves the camera pose by following: depth image frame_id → camera_link → base_link → map
- `use_tf_transforms: true` enables this mode

### 2. Map Clearing
- Uses `map_clearing_frame_id` (camera_link) to determine which map regions to clear
- Disabled when `map_clearing_radius_m < 0`

## Verification Commands

### Check TF Tree
```bash
# View complete TF tree as PDF
ros2 run tf2_tools view_frames

# Monitor TF rate
ros2 topic hz /tf

# Check specific transform
ros2 run tf2_ros tf2_echo map base_link
```

### Check Frame Consistency
```bash
# Verify depth image frame
ros2 topic echo /camera/depth/image_raw --once | grep frame_id
# Expected: frame_id: camera_color_optical_frame

# Verify ESDF frame
ros2 topic echo /nvblox_node/static_esdf_pointcloud --once | grep frame_id
# Expected: frame_id: map
```

### Check TF Timing
```bash
# TF should have recent timestamps
ros2 topic echo /tf --once | grep -A2 "sec:"
```

## Common TF Issues

### "Lookup transform failed for frame camera_link"
**Cause**: Visual SLAM not running or not yet initialized.
**Fix**: Wait for VSLAM to publish map→odom→base_link. Check with `ros2 topic hz /tf`.

### Missing camera_link → camera_color_optical_frame
**Cause**: Camera driver not publishing TF frames.
**Fix**: Ensure `publish_tf: true` in camera config.

### Multiple map frames (TF conflict)
**Cause**: Two SLAM sources both publishing map→odom.
**Fix**: Only run one VSLAM instance. Check with `ros2 topic info /tf`.

### Frame timing mismatch
**Cause**: Camera timestamps in different time domain than VSLAM.
**Fix**: Ensure `time_domain: global` in camera config to use system monotonic clock.

### Optical frame orientation wrong
**Cause**: The optical frame convention requires z-forward, x-right, y-down.
**Note**: Camera driver handles this correctly for Gemini 335L. No manual adjustment needed.
