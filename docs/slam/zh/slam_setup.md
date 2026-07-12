---
status: current
last_verified: 2026-07-09
translated_from: docs/slam/slam_setup.md
translated_date: 2026-07-09
---

# Visual SLAM 搭建指南 — Orbbec Gemini 335L（中文版）

> 在 Jetson Orin NX 上搭建 Isaac ROS Visual SLAM 的完整指南

---

## 1. 架构

```
HOST (Jetson Orin NX)                    DOCKER (ros2_framework:dev)
┌─────────────────────────┐              ┌──────────────────────────────┐
│ Orbbec Gemini 335L      │   DDS/ROS2   │ Isaac ROS Visual SLAM        │
│ ├─ /camera/left_ir      │──────────────→│ ├─ /visual_slam/image_0      │
│ ├─ /camera/right_ir     │  domain 99    │ ├─ /visual_slam/image_1      │
│ ├─ /camera/accel/sample │              │ ├─ cuVSLAM 12.6 (GPU)        │
│ └─ TF: camera frames    │              │ ├─ /visual_slam/tracking/*   │
└─────────────────────────┘              │ └─ TF: map→odom→base_link    │
                                         └──────────────────────────────┘
```

## 2. 前提条件

- Jetson Orin NX + JetPack 6.0+
- ROS2 Humble（宿主机）
- Docker + nvidia-container-toolkit
- Docker 镜像：`ros2_framework:dev`（本地构建）
- Orbbec Gemini 335L 通过 USB 3.0 连接
- `ROS_DOMAIN_ID=99`（在 docker-compose 和 entrypoint 中设置）

## 3. 快速开始

### 步骤 1：启动相机驱动（宿主机）

```bash
cd /home/jetson/workspaces/ros2_perception_nav_framework
source install/setup.bash
ros2 launch camera_driver camera.launch.py \
    enable_color:=false \
    enable_depth:=false \
    enable_point_cloud:=false
```

**验证**：
```bash
ros2 topic hz /camera/left_ir/image_raw      # → ~30 Hz
ros2 topic hz /camera/right_ir/image_raw     # → ~30 Hz
ros2 run tf2_ros tf2_echo base_link camera_link
```

### 步骤 2：启动 Visual SLAM（Docker）

```bash
make up && make shell
ros2 launch visual_slam visual_slam_bringup.launch.py
```

或指定自定义 Topic 映射：
```bash
ros2 launch visual_slam visual_slam_bringup.launch.py \
    image_topic_left:=/camera/left_ir/image_raw \
    image_topic_right:=/camera/right_ir/image_raw
```

### 步骤 3：验证

```bash
ros2 topic echo /visual_slam/tracking/odometry --once
ros2 run tf2_tools view_frames
ros2 run tf2_ros tf2_echo map base_link
```

## 4. VSLAM 相机配置

[gemini335l_params.yaml](../../config/camera/gemini335l_params.yaml) 关键设置：

| 参数 | 值 | 原因 |
|------|---|------|
| `enable_left_ir` | `true` | 立体左目输入 |
| `enable_right_ir` | `true` | 立体右目输入 |
| `enable_color` | `false` | VSLAM 不需要彩色 |
| `enable_depth` | `false` | VSLAM 不需要深度 |
| `enable_point_cloud` | `false` | 节省 CPU/带宽 |
| `enable_frame_sync` | `true` | 硬件立体同步 |

## 5. VSLAM 参数

合并后的 [visual_slam_params.yaml](../../src/perception/visual_slam/config/visual_slam_params.yaml) 关键设置：

| 参数 | 值 | 原因 |
|------|---|------|
| `rectified_images` | `true` | Gemini 335L 硬件矫正 |
| `enable_image_denoising` | `false` | Orin NX GPU 性能 |
| `enable_imu_fusion` | `false` | IMU 融合待验证 |
| `base_frame` | `base_link` | REP-105 合规 |
| `num_cameras` | `2` | 立体对 |
| `image_jitter_threshold_ms` | `35.0` | 适配 30Hz 相机 |

## 6. 已知问题

1. **帧同步抖动**：30Hz 相机约 33ms 间隔，`image_jitter_threshold_ms: 35.0` 已放宽。
2. **ROS_DOMAIN_ID 不匹配**：宿主机与 Docker 必须一致，默认 **99**。
3. **GPU 访问**：Docker 需要 `--gpus all`，容器内用 `nvidia-smi` 验证。
4. **Topic 名称不匹配**：需指定 `image_topic_left:=/camera/left_ir/image_raw`（非 RealSense 风格）。

## 7. 验证检查清单

- [ ] `ros2 topic hz /camera/left_ir/image_raw` → ~30 Hz
- [ ] `ros2 run tf2_ros tf2_echo base_link camera_link` → 成功
- [ ] `ros2 node info /visual_slam_node` → 运行中
- [ ] `ros2 topic hz /visual_slam/tracking/odometry` → ~30 Hz
- [ ] `ros2 run tf2_ros tf2_echo map base_link` → 成功
