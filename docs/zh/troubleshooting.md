---
status: current
last_verified: 2026-07-09
verified_against: launch/system/system_bringup.launch.py + config/camera/gemini335l_params.yaml
translated_from: docs/troubleshooting.md
translated_date: 2026-07-09
---

# 故障排除指南

> 常见问题、调试命令、性能优化

---

## 1. 快速诊断清单

```bash
# 1. Docker 是否在运行？
docker ps

# 2. 容器是否在运行？
docker compose -f docker/docker-compose.yml ps

# 3. 能否进入容器？
make shell

# 4. 容器内的 ROS2 是否正常工作？
ros2 topic list

# 5. GPU 是否可见？
make gpu-info
```

---

## 2. 常见问题

### 2.1 Docker / 构建问题

| 症状 | 可能原因 | 解决方法 |
|---------|---------------|-----|
| `docker: permission denied` | 用户不在 `docker` 组中 | `sudo usermod -aG docker $USER && newgrp docker` |
| `nvidia-container-runtime: not found` | 未安装 nvidia-docker2 | `sudo apt install nvidia-docker2 && sudo systemctl restart docker` |
| 构建时 `apt-get update` 失败 | Docker 中 apt 缓存过期 | 使用 `--no-cache` 构建: `docker build --no-cache -f docker/Dockerfile.base .` |
| `colcon build` 失败: `rosidl_generate_interfaces` | 缺少 rosidl 依赖 | `apt install ros-humble-rosidl-default-generators` |
| 构建在 CUDA 链接处挂起 | GPU 显存耗尽 | 减少 `--parallel-workers 4` |

### 2.2 DDS / 发现机制问题

| 症状 | 可能原因 | 解决方法 |
|---------|---------------|-----|
| `ros2 topic list` 无输出 | DDS 发现失败 | 检查 `ROS_DOMAIN_ID` 一致性（应为 99） |
| Node 之间无法互相发现 | SHM 传输已启用 | 确认 `fastdds.xml` 中 SHM 已禁用 |
| "No transports available" | DDS XML 路径错误 | 检查 `FASTRTPS_DEFAULT_PROFILES_FILE` 环境变量 |
| HOST 上可见相机 Topic，但 Docker 内不可见 | ROS_DOMAIN_ID 不一致 | 确保 HOST 和 Docker 使用相同的 `ROS_DOMAIN_ID=99` |

```bash
# 验证 DDS 配置
echo $ROS_DOMAIN_ID        # 应为 99
echo $RMW_IMPLEMENTATION   # 应为 rmw_fastrtps_cpp
echo $FASTRTPS_DEFAULT_PROFILES_FILE

# 强制 DDS 重置
ros2 daemon stop && ros2 daemon start
```

### 2.3 相机问题（Orbbec Gemini 335L）

| 症状 | 可能原因 | 解决方法 |
|---------|---------------|-----|
| 未检测到相机 | USB 权限 / 端口错误 | `lsusb | grep "2bc5:0804"` — 检查 USB 3.0 端口 |
| 深度图像全黑 | 发射器已禁用 | 在相机参数中设置 `enable_laser: true` |
| IR 图像闪烁 | 自动曝光冲突 | 设置 `enable_ir_auto_exposure: false` |
| IMU 未发布 | IMU 已禁用 | 设置 `enable_accel: true`, `enable_gyro: true` |
| HOST 上相机正常但 Docker 内不工作 | Docker 中 USB 访问不可靠 | **相机驱动应在 HOST 上运行**，而非在 Docker 内 |

```bash
# 验证相机设备
lsusb | grep -i "2bc5"

# 检查相机是否正在发布
ros2 topic hz /camera/left_ir/image_raw
ros2 topic hz /camera/depth/image_raw

# 列出所有相机 Topic
ros2 topic list | grep /camera
```

### 2.4 Visual SLAM 问题

| 症状 | 可能原因 | 解决方法 |
|---------|---------------|-----|
| VSLAM Node 启动时崩溃 | GPU 显存不足 | 使用 `nvidia-smi` 检查；降低图像分辨率 |
| 无里程计发布 | IR 立体图像未同步 | 在相机配置中确认 `enable_frame_sync: true` |
| 跟踪频繁丢失 | 低纹理环境 | 在 VSLAM 参数中调整定位灵敏度 |
| "Invalid camera model" | 标定错误或 Topic 名称错误 | 确认 IR Topic 名称: `/camera/left_ir/image_raw`, `/camera/right_ir/image_raw` |
| TF 未发布 | VSLAM 未接收到图像 | `ros2 topic hz /camera/left_ir/image_raw` |

```bash
# 检查 VSLAM Node
ros2 node info /visual_slam_node

# 监控 VSLAM 输出
ros2 topic hz /visual_slam/tracking/odometry
ros2 topic echo /visual_slam/tracking/odometry --once

# 检查来自 VSLAM 的 TF
ros2 run tf2_ros tf2_echo map base_link
```

### 2.5 Nvblox 问题

| 症状 | 可能原因 | 解决方法 |
|---------|---------------|-----|
| 无地图发布 | TF 不可用 | `ros2 run tf2_ros tf2_echo map base_link`（必须成功） |
| 无 map_slice | ESDF 已禁用 | 确保 `enable_esdf:=true`（默认值） |
| GPU 显存占用过高 | 体素尺寸过小 | 在 nvblox 参数中将 `voxel_size` 从 0.05 增大到 0.1 |
| 地图随时间漂移 | 位姿源噪声较大 | 检查 VSLAM 里程计质量 |

```bash
# 检查 Nvblox 输出
ros2 topic hz /nvblox_node/map_slice
ros2 topic echo /nvblox_node/map_slice --once

# 验证输入
ros2 topic hz /camera/depth/image_raw
ros2 topic hz /tf
```

### 2.6 Nav2 问题

| 症状 | 可能原因 | 解决方法 |
|---------|---------------|-----|
| `/plan` 未发布 | 未收到 `/map` | 检查 costmap_bridge: `ros2 topic hz /map` |
| 机器人不移动 | `/cmd_vel` 未发布 | 检查控制器生命周期状态 |
| Global costmap 为空 | `/map` Topic 存在但 QoS 错误 | 验证 TRANSIENT_LOCAL: `ros2 topic info /map --verbose` |
| Local costmap 为空 | 无点云数据 | `ros2 topic hz /camera/depth/points` |
| MPPI 计算耗时过长 | `batch_size` 过大 | 减少到 500 或更少的时间步长 |

```bash
# 检查 Nav2 生命周期
ros2 lifecycle list

# 手动激活某个 Node
ros2 lifecycle set /controller_server activate

# 检查 Nav2 输出
ros2 topic echo /plan --once
ros2 topic hz /cmd_vel

# 完整生命周期诊断
ros2 lifecycle list /controller_server
ros2 lifecycle list /planner_server
```

### 2.7 TF 问题

| 症状 | 可能原因 | 解决方法 |
|---------|---------------|-----|
| Map 帧缺失 | VSLAM 未运行 | 先启动 VSLAM |
| "Lookup would require extrapolation" | TF 数据过旧 | 在 Nav2 参数中增大 `transform_tolerance` |
| 帧之间断开 | 缺少静态变换 | 检查 `sensors_bringup.launch.py` 中 base_link→camera_link 的配置 |
| 同一帧存在多个发布者 | 两个 Node 发布了相同的变换 | 检查是否存在重复 TF |

```bash
# 完整 TF 诊断
ros2 run tf2_tools view_frames

# 实时监控 TF
ros2 run tf2_ros tf2_monitor

# 检查特定变换
ros2 run tf2_ros tf2_echo map base_link

# 从 HOST 外部查看 TF（Docker 外部）
ros2 run tf2_ros tf2_echo base_link camera_link
```

### 2.8 Costmap Bridge 问题

| 症状 | 可能原因 | 解决方法 |
|---------|---------------|-----|
| `/map` 未发布 | Nvblox 未发布 | `ros2 topic hz /nvblox_node/map_slice` |
| `/map` QoS 错误 | Bridge 未运行 | 检查: `ros2 topic info /map --verbose` 应显示 TRANSIENT_LOCAL |
| Nav2 看不到 `/map` | Topic 名称不匹配 | 在 nav2_bringup 中确认 `map_topic:=/map` |

---

## 3. 性能调优

### 3.1 Jetson Orin NX 电源模式

```bash
# 查看当前电源模式
sudo nvpmodel -q

# 设置为 MAXN（最高性能）
sudo nvpmodel -m 0
sudo jetson_clocks

# 查看 GPU/CPU 频率
sudo jetson_clocks --show
```

### 3.2 ROS2 性能调优

```bash
# 使用进程内通信
# （需要可组合 Node 在同一容器中）
ros2 run rclcpp_components component_container

# 增大 DDS 缓冲区大小（在 fastdds.xml 中）
<sendBufferSize>2097152</sendBufferSize>
<receiveBufferSize>2097152</receiveBufferSize>

# 使用 CycloneDDS 替代 FastDDS（备选方案）
export RMW_IMPLEMENTATION=rmw_cyclonedds_cpp
```

### 3.3 GPU 显存管理

```bash
# 监控 GPU 显存
watch -n 1 nvidia-smi

# 查看哪些进程在使用 GPU
sudo tegrastats

# 在 nvblox 参数中减小 Nvblox 缓存
max_tsdf_cache_size_mb: 256   # 原为 512
max_esdf_cache_size_mb: 128   # 原为 256
```

---

## 4. 调试命令参考

```bash
# ── 系统发现 ──
ros2 node list                          # 所有运行中的 Node
ros2 node info /visual_slam_node        # Node 详情
ros2 topic list                         # 所有活跃 Topic
ros2 topic info /map --verbose          # Topic 详情 + QoS
ros2 service list                       # 所有可用 Service
ros2 action list                        # 所有活跃 Action

# ── 数据检查 ──
ros2 topic echo /odom --once            # 单条消息
ros2 topic hz /camera/depth/image_raw   # 发布频率
ros2 topic bw /camera/depth/points      # 带宽 (MB/s)
ros2 interface show robot_msgs/msg/RobotStatus  # 消息定义

# ── Node 调试 ──
ros2 run <pkg> <node> --ros-args --log-level debug
ros2 param list /visual_slam_node
ros2 param get /visual_slam_node verbosity
ros2 param set /visual_slam_node verbosity 3
ros2 lifecycle list /controller_server

# ── Bag 操作 ──
ros2 bag record -a -o data/bags/test
ros2 bag info data/bags/test
ros2 bag play data/bags/test --clock 100

# ── 系统健康检查 ──
ros2 topic echo /robot_status
ros2 run rqt_graph rqt_graph            # Node/Topic 关系图 (GUI)
```

---

## 5. 日志文件位置

| 日志 | 路径 | 用途 |
|-----|------|---------|
| 构建日志 | `data/logs/build_*.log` | Colcon 构建输出 |
| ROS2 日志 | `~/.ros/log/`（容器内） | Node 运行时日志 |
| Docker 日志 | `docker compose logs robot-shell` | 容器 stdout/stderr |
| 系统日志 | `/var/log/syslog` | HOST 内核/驱动错误 |

---

## 6. 紧急恢复

```bash
# 完全重置 — 清除并重建
make down                           # 停止容器
make clean-ws                       # 移除 build/install/log
make reset                          # 上述两项同时执行
rm -rf ~/.ros/log/*                 # 清除 ROS2 日志
docker system prune -a --volumes    # 清理 Docker（谨慎操作！）
make image-base image-dev           # 重新构建镜像
make up && make shell && make build # 全新启动
```
