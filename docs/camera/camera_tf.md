# Gemini 335L TF Tree

## Coordinate Frame Standard

All frames follow REP-105 and REP-103 conventions:
- `_optical_frame`: Z-forward, X-right, Y-down (camera optical convention)
- `_frame`: camera body convention (X-forward, Y-left, Z-up) — ROS standard

## TF Tree Structure

```
base_link                          (robot body center)
 └── camera_link                   (static: [0.15, 0.0, 0.35] from base_link)
      ├── camera_color_frame       (driver: OB_EXT_DEVICE_COLOR_TO_DEPTH)
      │    └── camera_color_optical_frame  (driver: optical rotation)
      ├── camera_depth_frame       (driver: identity)
      │    └── camera_depth_optical_frame  (driver: optical rotation)
      ├── camera_left_ir_frame     (driver: OB_EXT_DEVICE_LEFT_IR_TO_DEPTH)
      │    └── camera_left_ir_optical_frame  (driver: optical rotation)
      └── camera_right_ir_frame    (driver: OB_EXT_DEVICE_RIGHT_IR_TO_DEPTH)
           └── camera_right_ir_optical_frame  (driver: optical rotation)
```

## Frame Sources

| Frame | Published by | Type | Rate |
|-------|-------------|------|------|
| `base_link` → `camera_link` | static_transform_publisher (sensors_bringup) | static | once |
| `camera_link` → `camera_color_frame` | orbbec_camera_node | extrinsics | 30Hz (if `publish_tf: true`) |
| `camera_link` → `camera_depth_frame` | orbbec_camera_node | extrinsics | 30Hz |
| `camera_link` → `camera_left_ir_frame` | orbbec_camera_node | extrinsics | 30Hz |
| `camera_link` → `camera_right_ir_frame` | orbbec_camera_node | extrinsics | 30Hz |
| `*_frame` → `*_optical_frame` | orbbec_camera_node | fixed rotation | 30Hz |

## Optical Frame Convention

The optical frame rotation from body frame is:
- Rotation: `[ -0.5, 0.5, -0.5, 0.5 ]` (quaternion: yaw=-90° pitch=0° roll=-90°)
- This maps: body X-forward → optical Z-forward, body Y-left → optical X-right, body Z-up → optical Y-down

## Validation Commands

```bash
# View full TF tree (generates frames.pdf)
ros2 run tf2_tools view_frames

# Check specific transform
ros2 run tf2_ros tf2_echo camera_link camera_color_optical_frame

# List all frames
ros2 run tf2_tools view_frames --dot - | grep frame

# Automated check
./scripts/check_camera_tf.sh check
```

## Mounting Offsets

| Parameter | Value | Description |
|-----------|-------|-------------|
| `x` | 0.15 m | Forward from base_link center |
| `y` | 0.0 m | Lateral (centered) |
| `z` | 0.35 m | Height above ground |

Adjust in [robot_params.yaml](../config/robot/robot_params.yaml) or via launch arguments.
