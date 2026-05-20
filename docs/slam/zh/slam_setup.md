# Isaac ROS Visual SLAM — Gemini 335L 部署指南

## 系统架构

```
主机 (Jetson Orin NX)                     Docker (isaac_ros_dev-aarch64)
┌─────────────────────────┐              ┌──────────────────────────────┐
│ Orbbec Gemini 335L      │   DDS/ROS2   │ Isaac ROS Visual SLAM        │
│ ├─ /camera/left_ir      │──────────────→│ ├─ /visual_slam/image_0      │
│ ├─ /camera/right_ir     │  域ID: 99     │ ├─ /visual_slam/image_1      │
│ ├─ /camera/accel/sample │              │ ├─ cuVSLAM 12.6 (GPU)        │
│ ├─ /camera/gyro/sample  │              │ ├─ /visual_slam/tracking/*   │
│ └─ TF: 相机坐标系        │              │ └─ TF: map→odom→base_link    │
└─────────────────────────┘              └──────────────────────────────┘
```

## 前置条件

- Jetson Orin NX + JetPack 6.0+ (L4T r36.4)
- ROS2 Humble（主机安装）
- Docker + nvidia-container-toolkit
- Isaac ROS Dev Docker 镜像 (`isaac_ros_dev-aarch64:latest`)
- Orbbec Gemini 335L 通过 USB 3.0 连接

## 快速启动

### 第一步：启动相机（主机）

```bash
export ROS_DOMAIN_ID=30
source /opt/ros/humble/setup.bash
source ~/workspaces/ros2_perception_nav_framework/install/setup.bash

# 仅启动双目红外（关闭彩色/深度/点云以节省带宽）
ros2 launch camera_driver camera.launch.py \
    enable_color:=false \
    enable_depth:=false \
    enable_point_cloud:=false \
    enable_colored_point_cloud:=false \
    log_level:=none
```

### 第二步：启动 VSLAM（Docker）

```bash
# 新终端：启动 VSLAM 容器
docker run --rm -it --name ros2_vslam \
    --runtime=nvidia --gpus all \
    --network host --privileged \
    --ipc host --pid host \
    -e ROS_DOMAIN_ID=30 \
    -v /dev:/dev \
    -v "/home/jetson/workspaces/ros2_perception_nav_framework:/workspaces/ros2_framework:rw" \
    isaac_ros_dev-aarch64:latest \
    /bin/bash -c "
        source /opt/ros/humble/setup.bash
        python3 /workspaces/ros2_framework/scripts/vslam_bringup.py \
            --left /camera/left_ir/image_raw \
            --left-info /camera/left_ir/camera_info \
            --right /camera/right_ir/image_raw \
            --right-info /camera/right_ir/camera_info \
            --base-frame base_link
    "
```

### 第三步：验证

```bash
export ROS_DOMAIN_ID=30

# 检查里程计
ros2 topic echo /visual_slam/tracking/odometry

# 检查 TF 树
ros2 run tf2_tools view_frames

# 检查跟踪状态
ros2 topic echo /visual_slam/status
```

## VSLAM 相机参数配置

[gemini335l_params.yaml](../../config/camera/gemini335l_params.yaml) 中关键参数：

| 参数 | 值 | 原因 |
|---|---|---|
| enable_left_ir | true | 左目输入 |
| enable_right_ir | true | 右目输入 |
| enable_color | false | VSLAM 不需要彩色 |
| enable_depth | false | VSLAM 不需要深度 |
| enable_point_cloud | false | 节省 CPU/带宽 |
| enable_frame_sync | true | 硬件双目同步 |
| time_domain | global | 系统时钟对齐 |
| left_ir_width | 848 | 原生红外分辨率 |
| left_ir_height | 480 | |
| publish_tf | true | 发布相机传感器坐标系 |

## VSLAM 算法参数

[visual_slam_params.yaml](../../config/slam/visual_slam_params.yaml) 中关键参数：

| 参数 | 值 | 原因 |
|---|---|---|
| rectified_images | true | Gemini 335L 硬件矫正（D=0） |
| enable_image_denoising | false | Orin NX 上节省 GPU 算力 |
| enable_imu_fusion | false | IMU 融合待测试 |
| base_frame | base_link | 符合 REP-105 标准 |
| image_jitter_threshold_ms | 22.0 | 同步容差 |
| num_cameras | 2 | 双目配置 |

## 已知问题

1. **帧间隔警告**：30fps 相机产生约 33ms 帧间隔，超过 22ms 阈值。将 `image_jitter_threshold_ms` 调大至 35.0 可减少日志噪音。

2. **ROS_DOMAIN_ID 不匹配**：主机和 Docker 必须使用相同的域 ID（默认 99）。每次启动前执行 `export ROS_DOMAIN_ID=99`。

3. **TF 时序**：静态变换（base_link → camera_link）和动态驱动帧必须同时可用。确保相机配置中 `publish_tf: true`。

4. **GPU 访问**：Docker 必须使用 `--runtime=nvidia --gpus all`。没有 GPU，cuVSLAM 无法初始化。
