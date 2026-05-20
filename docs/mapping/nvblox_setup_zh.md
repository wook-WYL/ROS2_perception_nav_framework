# Nvblox 安装与快速启动指南

## 系统架构

```
宿主机 (Jetson Orin NX)               Docker (isaac_ros_dev-aarch64)
┌──────────────────────┐              ┌─────────────────────────────┐
│ Gemini 335L          │   DDS/ROS2   │ Isaac ROS Visual SLAM       │
│ ├─ 红外立体 (848x480) │──────────────→│ ├─ cuVSLAM 12.6 (GPU)       │
│ ├─ 深度图 (848x480)   │              │ │ ├─ /tf (map→odom→base)    │
│ ├─ 彩色图 (1280x720)  │  domain 30   │ │ └─ /visual_slam/tracking/*│
│ ├─ IMU (200Hz)       │              │ │                           │
│ └─ TF: camera 各帧   │              │ Nvblox (GPU)                │
└──────────────────────┘              │ ├─ TSDF 层 (5cm 体素)       │
                                      │ ├─ ESDF 2D 切片             │
                                      │ ├─ 占用栅格地图             │
                                      │ └─ 3D Mesh                  │
                                      └─────────────────────────────┘
```

## 前提条件

- Jetson Orin NX + JetPack 6.0+ (L4T r36.4)
- ROS2 Humble（宿主机 + Docker）
- Docker + `nvidia-container-toolkit`
- Isaac ROS Dev Docker 镜像 (`isaac_ros_dev-aarch64:latest`)
- Orbbec Gemini 335L 通过 USB 3.0 连接

## 已验证软件版本

| 组件 | 版本 |
|------|------|
| isaac_ros_nvblox | 3.2.5 |
| nvblox_ros | 3.2.5 |
| isaac_ros_visual_slam | 12.6 (cuVSLAM) |
| ROS2 | Humble |
| JetPack | 6.0 (L4T r36.4) |

## 快速启动

### 第一步：启动相机（宿主机）

```bash
export ROS_DOMAIN_ID=30
source /opt/ros/humble/setup.bash
source install/setup.bash

# 启动相机，开启深度图（Nvblox 必需）
ros2 launch camera_driver camera.launch.py \
    enable_point_cloud:=false \
    enable_colored_point_cloud:=false \
    log_level:=none
```

### 第二步：启动建图管线（Docker）

```bash
export ROS_DOMAIN_ID=30
./scripts/run_mapping_docker.sh
```

此命令同时启动 Visual SLAM 和 Nvblox，两者运行在共享组件容器中。

### 第三步：可视化 (RViz)

在宿主机上新开终端：
```bash
rviz2 -d config/rviz/nvblox.rviz
```

### 仅启动 Nvblox（VSLAM 已运行）

```bash
./scripts/run_nvblox_docker.sh
```

### 调试模式启动

```bash
./scripts/run_mapping_docker.sh --with-vslam --debug
```

## GPU 配置（重要）

在 Jetson Orin NX 上，Docker 必须使用：
- `--runtime=nvidia`
- `--gpus all`

如果不加这些参数，Nvblox 会报错：
```
Failed to load library: libcuda.so.1: file too short
```

## ROS_DOMAIN_ID

宿主机和 Docker 必须使用相同的 `ROS_DOMAIN_ID`，默认值：30。

查询当前值：`echo $ROS_DOMAIN_ID`
设置：`export ROS_DOMAIN_ID=30`

## 关键文件说明

| 文件 | 用途 |
|------|------|
| `config/nvblox/nvblox_base.yaml` | 核心 Nvblox 参数 |
| `config/nvblox/nvblox_gemini335l.yaml` | Gemini 335L 专用参数 |
| `config/nvblox/tsdf.yaml` | TSDF 体素参数 |
| `config/nvblox/esdf.yaml` | ESDF 距离场参数 |
| `scripts/launch_nvblox.py` | 独立 Python 启动器（不依赖 ament_index） |

## Nvblox 关键参数

| 参数 | 值 | 说明 |
|------|-----|------|
| voxel_size | 0.05m | 体素分辨率，平衡细节与内存 |
| integrate_depth_rate_hz | 30 | 匹配相机深度帧率 |
| update_esdf_rate_hz | 10 | 实时规划更新频率 |
| esdf_mode | 2d | Nav2 代价地图需要的 2D 切片 |
| mapping_type | static_tsdf | 静态环境建图 |
| max_integration_distance_m | 5.0 | 匹配深度传感器量程 |
| truncation_distance_vox | 4.0 | 截断带宽 0.2m |
| use_color | false | 关闭颜色以节省 GPU 显存 |
| global_frame | map | 来自 VSLAM TF |
| robot_frame | base_link | 机器人基座 |
| map_clearing_frame_id | camera_link | 相机安装位置 |

## 已验证的话题列表

启动成功后，以下话题应当可见：

### Nvblox 输出
| 话题 | 类型 | 用途 |
|------|------|------|
| `/nvblox_node/tsdf_layer` | VoxelBlockLayer | TSDF 体素层（RViz） |
| `/nvblox_node/color_layer` | VoxelBlockLayer | 带颜色的 TSDF 层 |
| `/nvblox_node/static_esdf_pointcloud` | PointCloud2 | ESDF 2D 切片（帧: map） |
| `/nvblox_node/mesh` | Mesh | 3D 表面网格 |
| `/nvblox_node/static_map_slice` | DistanceMapSlice | 距离图切片（Nav2 输入） |
| `/nvblox_node/static_occupancy_grid` | OccupancyGrid | 占用栅格（Nav2 直用） |
| `/nvblox_node/combined_occupancy_grid` | OccupancyGrid | 合并占用栅格 |

### VSLAM 输出
| 话题 | 类型 | 用途 |
|------|------|------|
| `/visual_slam/tracking/odometry` | Odometry | 视觉里程计 |
| `/visual_slam/tracking/slam_path` | Path | SLAM 轨迹 |
| `/visual_slam/tracking/vo_path` | Path | VIO 轨迹 |

## 常见问题排查

### 问题：Lookup transform failed for frame camera_link
**原因**：Visual SLAM 未运行或尚未初始化。
**解决**：等待 VSLAM 发布 map→odom→base_link 的 TF。使用 `ros2 topic hz /tf` 检查。

### 问题：Failed to load library (CUDA 错误)
```
Failed to load library: libcuda.so.1: file too short
```
**原因**：Docker 启动时未加 `--runtime=nvidia`。
**解决**：在 docker run 命令中添加 `--runtime=nvidia --gpus all`。

### 问题：帧间隔警告（VSLAM）
```
[WARN] Delta between current and previous frame [66ms] is above threshold [35ms]
```
**原因**：相机 30Hz 帧率约 33ms 间隔，启动时首帧可能延迟。
**解决**：无害警告，启动稳定后消失。或将 `image_jitter_threshold_ms` 提高到 50ms。

### 问题：没有 nvblox 话题
检查步骤：
1. 深度图话题：`ros2 topic info /camera/depth/image_raw`
2. TF 树：`ros2 run tf2_tools view_frames`
3. GPU 访问：查看日志中是否出现 "Adding Layer" 消息

### 问题：ESDF 为空（地图不更新）
1. 移动机器人或相机以产生新视角
2. 检查 ESDF 切片高度是否匹配机器人安装高度
3. 检查深度图是否有有效数据（非全零）
