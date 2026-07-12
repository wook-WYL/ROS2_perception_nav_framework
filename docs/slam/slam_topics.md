---
status: current
last_verified: 2026-07-09
verified_against: config/camera/gemini335l_params.yaml + src/perception/visual_slam/launch/visual_slam_bringup.launch.py
---

# SLAM Topic Reference

> Visual SLAM 相关的所有 Topic 列表

---

## Input Topics (Subscribed by VSLAM)

| Topic | Type | Rate | Source |
|-------|------|------|--------|
| `/camera/left_ir/image_raw` | `sensor_msgs/Image` | 30 Hz | orbbec_camera (HOST) |
| `/camera/left_ir/camera_info` | `sensor_msgs/CameraInfo` | latch | orbbec_camera (HOST) |
| `/camera/right_ir/image_raw` | `sensor_msgs/Image` | 30 Hz | orbbec_camera (HOST) |
| `/camera/right_ir/camera_info` | `sensor_msgs/CameraInfo` | latch | orbbec_camera (HOST) |
| `/camera/accel/sample` | `sensor_msgs/Imu` | 200 Hz | orbbec_camera (HOST, optional) |

> **Note**: These topic names are for Orbbec Gemini 335L. The `visual_slam_bringup.launch.py` remaps `/visual_slam/image_0`, `/visual_slam/image_1`, and `/visual_slam/imu` to the actual camera topics.

## Output Topics (Published by VSLAM)

| Topic | Type | Rate | Consumer |
|-------|------|------|----------|
| `/visual_slam/tracking/odometry` | `nav_msgs/Odometry` | ~30 Hz | Nav2, Nvblox, TF |
| `/visual_slam/tracking/vo_pose` | `geometry_msgs/PoseStamped` | ~30 Hz | RViz, recording |
| `/tf` | `tf2_msgs/TFMessage` | ~30 Hz | ALL modules |
| `/tf_static` | `tf2_msgs/TFMessage` | latch | ALL modules |

## TF Transforms

| Transform | Rate | Description |
|-----------|------|-------------|
| `map` → `odom` | ~1 Hz | Loop closure correction (jumps) |
| `odom` → `base_link` | ~30 Hz | VIO pose (smooth) |

## Verification Commands

```bash
# Check all SLAM topics
ros2 topic list | grep visual_slam

# Verify input
ros2 topic hz /camera/left_ir/image_raw

# Verify output
ros2 topic hz /visual_slam/tracking/odometry
ros2 topic echo /visual_slam/tracking/odometry --once
```
