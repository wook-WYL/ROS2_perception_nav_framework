---
status: current
last_verified: 2026-07-09
translated_from: docs/slam/slam_tf.md
translated_date: 2026-07-09
---

# SLAM TF 树（中文版）

> Visual SLAM 发布的 TF 变换 — REP-105 合规

---

## 当前 TF 树

```
map（世界固定坐标系）
 └── odom（里程计飘移坐标系）
       └── base_link（机器人中心）
             └── camera_link（相机安装位，x=0.15, z=0.35）
                   ├── camera_depth_optical_frame
                   ├── camera_color_optical_frame
                   ├── camera_left_ir_optical_frame
                   ├── camera_right_ir_optical_frame
                   ├── camera_accel_optical_frame
                   └── camera_gyro_optical_frame
```

## 发布者

| 变换 | 发布者 | 速率 | 说明 |
|------|--------|------|------|
| `map` → `odom` | Visual SLAM（回环检测） | ~1 Hz | 漂移修正 — 可能跳变 |
| `odom` → `base_link` | Visual SLAM（VIO） | ~30 Hz | 连续平滑 |
| `base_link` → `camera_link` | static_transform_publisher | static | x=0.15, z=0.35 |
| `camera_link` → `camera_*_optical_frame` | orbbec_camera_node | 30 Hz | 设备标定 |

## REP-105 合规性

- `map`: 重力对齐、世界固定（来自 VSLAM 回环检测）
- `odom`: 连续、随时间漂移（来自 VSLAM VIO）
- 核心规则：`map→odom` 可以跳变（修正），`odom→base_link` 必须平滑 ✓

## 验证

```bash
ros2 run tf2_ros tf2_echo map base_link
ros2 topic hz /tf
ros2 run tf2_tools view_frames
```
