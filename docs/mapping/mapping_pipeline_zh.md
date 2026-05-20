# 建图管线 — 中文说明

## 数据流全景

```
┌──────────────────────────────────────────────────────────────────┐
│                     宿主机 (Jetson Orin NX)                       │
│                                                                  │
│  ┌──────────────────┐                                            │
│  │ Gemini 335L      │                                            │
│  │                  │                                            │
│  │ ├─ 左红外 ──────────┐                                         │
│  │ ├─ 右红外 ─────────┤                                         │
│  │ ├─ 深度图 ─────────┼───┐                                     │
│  │ ├─ 彩色图           │   │                                     │
│  │ ├─ IMU             │   │                                     │
│  │ └─ TF (camera各帧) │   │                                     │
│  └──────────────────┘   │   │                                     │
└─────────────────────────┼───┼────────────────────────────────────┘
                          │   │
              DDS/ROS2    │   │     DDS/ROS2
           (domain 30)    │   │  (domain 30)
                          ▼   ▼
┌──────────────────────────────────────────────────────────────────┐
│                 Docker (isaac_ros_dev-aarch64)                    │
│                                                                  │
│  ┌────────────────────────┐    ┌─────────────────────────────┐  │
│  │ Isaac ROS Visual SLAM  │    │ Nvblox (GPU TSDF/ESDF)      │  │
│  │ (cuVSLAM 12.6)         │    │                             │  │
│  │                        │    │ 输入：                      │  │
│  │ 输入：                 │    │  - 深度图 (848x480 Y16)     │  │
│  │  - 红外立体图像        │    │  - CameraInfo               │  │
│  │  - CameraInfo          │    │  - TF (map→base_link)       │  │
│  │                        │    │                             │  │
│  │ 输出：                 │    │ 输出：                      │  │
│  │  - /tf                 │    │  - TSDF 体素层              │  │
│  │    map→odom→base_link  │───→│  - ESDF 2D 切片             │  │
│  │  - /visual_slam/       │    │  - 占用栅格地图            │  │
│  │    tracking/odometry   │    │  - 3D Mesh                  │  │
│  │  - /visual_slam/       │    │  - ESDF 点云               │  │
│  │    tracking/vo_path    │    │                             │  │
│  └────────────────────────┘    └─────────────────────────────┘  │
│                                                                  │
│  两者在共享 component_container_mt 中运行（多线程）              │
└──────────────────────────────────────────────────────────────────┘
```

## 管线四阶段

### 阶段一：相机采集（宿主机）
- Gemini 335L 同时输出红外立体（848x480, Y8, 30Hz）和深度图（848x480, Y16, 30Hz）
- 深度图硬件对齐到彩色帧（`camera_color_optical_frame`）
- 相机驱动发布 TF 帧和 camera_info
- 静态 TF：`base_link` → `camera_link`（安装偏移 x=0.15, z=0.35）

### 阶段二：视觉里程计（Docker, GPU）
- cuVSLAM 12.6 处理立体红外对
- 通过视觉-惯性里程计估计 6-DOF 姿态
- 发布 TF：`map` → `odom` → `base_link`
- 按帧率发布里程计数据

### 阶段三：TSDF 积分（Docker, GPU）
- Nvblox 接收深度图 + camera_info
- 通过 TF 查询 `camera_link` 在 `map` 帧中的姿态
- 将深度射线反向投影为 3D 点云
- 将点积分到 TSDF 体素网格中（5cm 分辨率）
- 从 TSDF 更新 ESDF 距离值

### 阶段四：输出发布（Docker）
- `/nvblox_node/tsdf_layer` — TSDF 体素块层
- `/nvblox_node/static_esdf_pointcloud` — 2D ESDF 切片（彩虹色点云）
- `/nvblox_node/static_map_slice` — 距离图切片（兼容 Nav2）
- `/nvblox_node/static_occupancy_grid` — 占用栅格
- `/nvblox_node/mesh` — 3D 表面网格

## 启动方式

### 方式一：完整管线（推荐）
```bash
# 宿主机：启动相机
ros2 launch camera_driver camera.launch.py enable_point_cloud:=false

# Docker：启动 VSLAM + Nvblox
./scripts/run_mapping_docker.sh
```

### 方式二：单独启动 Nvblox（VSLAM 已在另一个容器运行）
```bash
./scripts/run_nvblox_docker.sh
```

### 方式三：Docker 内直接 Python 启动
```bash
docker run --rm -it --runtime=nvidia --gpus all \
    --network host --privileged \
    -e ROS_DOMAIN_ID=30 \
    -v $(pwd):/workspaces/ros2_framework:rw \
    isaac_ros_dev-aarch64:latest bash

# 进入容器后：
source /opt/ros/humble/setup.bash
python3 /workspaces/ros2_framework/scripts/launch_nvblox.py --with-vslam --debug
```

## 参数调优

### 体素尺寸权衡
| voxel_size | 100m³ 内存占用 | 细节度 | GPU 负载 |
|------------|----------------|--------|----------|
| 0.02m | ~1.2 GB | 高 | 高 |
| 0.05m | ~80 MB | 中 | 中 |
| 0.10m | ~10 MB | 低 | 低 |

默认值：**0.05m**（在 Orin NX 16GB 上平衡良好）

### ESDF 切片高度
ESDF 2D 切片参数控制用于导航的水平面：

```yaml
static_mapper:
  esdf_slice_height: 0.0       # 地面高度
  esdf_slice_min_height: -0.1  # 地面以下（捕捉凹陷）
  esdf_slice_max_height: 0.3   # 地面以上（捕捉低矮障碍物）
```

### 积分频率
- `integrate_depth_rate_hz: 30` — 全帧率，最佳地图质量
- `update_esdf_rate_hz: 10` — 10Hz 适合实时规划
- `update_mesh_rate_hz: 5` — 降低以节省 GPU

### 地图清理
- `map_clearing_radius_m: -1.0` — 禁用（VSLAM 处理漂移）
- 设置为 ~7.0 时清除机器人周围指定半径外的地图

## Orin NX 性能概况

- GPU 显存：Nvblox 各层 ~500 MB（5cm 体素）
- CPU：VSLAM 1-2 核，Nvblox 1 核
- 深度数据带宽：~12 MB/s (848×480×2 × 30Hz)
- TF 带宽：可忽略
- DDS 总带宽：~15-20 MB/s

## 验证清单

启动管线后，按以下步骤验证：

- [ ] `ros2 topic list | grep nvblox` 显示所有预期话题
- [ ] `ros2 topic echo /nvblox_node/static_esdf_pointcloud --once` 显示 `frame_id: map`
- [ ] `ros2 topic info /camera/depth/image_raw` 显示 Subscription count: 1
- [ ] `ros2 topic info /tf` 显示 Publisher count: 2（VSLAM + 相机）
- [ ] `ros2 run tf2_tools view_frames` 显示 `map → odom → base_link → camera_link`
- [ ] RViz 显示 TSDF 体素和 ESDF 点云
- [ ] Nvblox 日志无 CUDA 或 TF 错误
