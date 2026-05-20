# 故障排除指南

> 常见问题、调试命令、性能优化

---

## 1. 快速诊断检查清单

```bash
# 1. Docker 是否运行？
docker ps

# 2. 容器是否运行？
docker compose -f docker/docker-compose.yml ps

# 3. 能否进入容器？
make shell

# 4. 容器内 ROS2 是否正常工作？
ros2 topic list

# 5. GPU 是否可见？
make gpu-info
```

## 2. 常见问题

### 2.1 Docker / 编译问题

| 症状 | 可能原因 | 解决方案 |
|---|---|---|
| `docker: permission denied` | 用户不在 `docker` 组 | `sudo usermod -aG docker $USER && newgrp docker` |
| `nvidia-container-runtime: not found` | nvidia-docker2 未安装 | `sudo apt install nvidia-docker2 && sudo systemctl restart docker` |
| 构建时 `apt-get update` 失败 | Docker 中 apt 缓存过期 | 构建时加 `--no-cache` |
| `colcon build` 失败：`rosidl_generate_interfaces` | 缺少 rosidl 依赖 | `apt install ros-humble-rosidl-default-generators` |
| 编译在 CUDA 链接时挂起 | GPU 内存耗尽 | 减少 `--parallel-workers 4` |

### 2.2 DDS / 发现机制问题

| 症状 | 可能原因 | 解决方案 |
|---|---|---|
| `ros2 topic list` 无输出 | DDS 发现失败 | 检查所有容器 `ROS_DOMAIN_ID` 一致性 |
| 节点相互不可见 | SHM 传输已启用 | 验证 `fastdds.xml` 中 SHM 已禁用 |
| "No transports available" | DDS XML 路径错误 | 检查 `FASTRTPS_DEFAULT_PROFILES_FILE` 环境变量 |
| topics 延迟很久才出现 | DDS 发现超时 | 缩小 `initialPeersList` 范围或增大 TTL |

```bash
# 验证 DDS 配置
echo $ROS_DOMAIN_ID
echo $RMW_IMPLEMENTATION
echo $FASTRTPS_DEFAULT_PROFILES_FILE
cat $FASTRTPS_DEFAULT_PROFILES_FILE

# 强制重启 DDS
ros2 daemon stop && ros2 daemon start
```

### 2.3 相机 / 传感器问题

| 症状 | 可能原因 | 解决方案 |
|---|---|---|
| 相机未检测到 | USB 权限 | `lsusb` 检查设备 VID/PID |
| 容器内可见但无数据 | `/dev` 未挂载 | 检查 compose 中 `volumes: - /dev:/dev` |
| 深度图像全黑 | 发射器禁用 | 设置 `depth_module.emitter_enabled: 1` |
| IR 图像闪烁 | 自动曝光冲突 | 在 `realsense_params.yaml` 中设置手动曝光 |

```bash
# 验证相机设备
lsusb | grep -i realsense

# 检查相机信息
rs-enumerate-devices

# ROS2 中测试相机
ros2 launch realsense2_camera rs_launch.py
ros2 topic hz /camera/depth/image_rect_raw
```

### 2.4 视觉 SLAM 问题

| 症状 | 可能原因 | 解决方案 |
|---|---|---|
| VSLAM 节点崩溃 | GPU 内存不足 | 降低图像分辨率或禁用网格 |
| 无里程计发布 | 图像未同步 | 检查 VSLAM 参数中的 `image_sync_timeout` |
| 频繁丢失跟踪 | 低纹理环境 | 调整 `localization_sensitivity` |
| 回环检测未触发 | `enable_loop_closure: false` | 在 config 中设为 `true` |

```bash
# 检查 VSLAM 节点状态
ros2 node info /visual_slam_node

# 监控 VSLAM 输出
ros2 topic hz /visual_slam/tracking/odometry
ros2 topic echo /visual_slam/tracking/odometry --once

# 调试 VSLAM
ros2 run visual_slam visual_slam_node --ros-args --log-level debug
```

### 2.5 Nvblox 问题

| 症状 | 可能原因 | 解决方案 |
|---|---|---|
| 无网格发布 | TF 不可用 | 检查 `ros2 run tf2_ros tf2_echo map base_link` |
| ESDF 切片为空 | `esdf_mode: 0` | 设为 `1`（2D）或 `2`（3D） |
| GPU 内存使用过高 | 体素尺寸过小 | 将 `voxel_size` 从 0.05 增大到 0.1 |

```bash
# 检查 Nvblox 输出
ros2 topic hz /nvblox_node/map_slice
ros2 topic echo /nvblox_node/map_slice --once

# 验证输入
ros2 topic hz /camera/depth/image_rect_raw
ros2 topic hz /tf
```

### 2.6 Nav2 问题

| 症状 | 可能原因 | 解决方案 |
|---|---|---|
| 无 `/plan` 发布 | 未收到地图 | 检查 `/map` topic |
| 机器人不动 | `/cmd_vel` 未发布 | 检查控制器激活状态 |
| MPPI 耗时过高 | `batch_size` 太大 | 减少到 500 或更少时间步 |
| Costmap 不更新 | 无点云/LiDAR 数据 | 检查 costmap 配置中的观测源 |

```bash
# 检查 Nav2 生命周期
ros2 lifecycle list /controller_server

# 激活节点
ros2 lifecycle set /controller_server activate

# 检查 Nav2 状态
ros2 topic echo /plan --once
ros2 topic hz /cmd_vel
```

### 2.7 TF 问题

| 症状 | 可能原因 | 解决方案 |
|---|---|---|
| Map 坐标系缺失 | VSLAM/AMCL 未启动 | 启动 VSLAM 或 AMCL |
| "Lookup would require extrapolation" | TF 数据过旧 | 增大 `transform_tolerance` |
| 坐标系断开 | 缺少静态变换 | 检查 `sensors_bringup.launch.py` |
| 同一坐标系有多个发布者 | 两个节点发布相同变换 | 检查重复 TF 发布者 |

```bash
# 完整 TF 诊断
ros2 run tf2_tools view_frames

# 实时监控 TF
ros2 run tf2_ros tf2_monitor

# 检查特定变换
ros2 run tf2_ros tf2_echo map base_link

# 检查 TF 频率
ros2 topic hz /tf
ros2 topic hz /tf_static
```

## 3. 性能调优

### 3.1 Jetson Orin NX 电源模式

```bash
# 检查当前电源模式
sudo nvpmodel -q

# 设为 MAXN（最高性能）
sudo nvpmodel -m 0
sudo jetson_clocks

# 检查 GPU/CPU 频率
sudo jetson_clocks --show
```

### 3.2 ROS2 性能调优

```bash
# 对高吞吐 topic 使用 intra-process 通信
# （需要同一容器内的可组合节点）
ros2 run rclcpp_components component_container

# 增大 DDS 缓冲区大小（在 fastdds.xml 中）
<sendBufferSize>2097152</sendBufferSize>
<receiveBufferSize>2097152</receiveBufferSize>

# 尝试 CycloneDDS（FastDDS 替代方案）
export RMW_IMPLEMENTATION=rmw_cyclonedds_cpp
```

### 3.3 GPU 内存管理

```bash
# 监控 GPU 内存
watch -n 1 nvidia-smi

# 查看 GPU 进程占用
sudo tegrastats

# 在 nvblox_params.yaml 中减小 Nvblox 缓存
max_tsdf_cache_size_mb: 256   # 原是 512
max_esdf_cache_size_mb: 128   # 原是 256
```

## 4. 调试命令速查

```bash
# ── 系统发现 ──
ros2 node list                          # 所有运行中节点
ros2 node info /visual_slam_node        # 节点详情
ros2 topic list                         # 所有活跃 topic
ros2 topic info /cmd_vel --verbose      # Topic 详情 + QoS
ros2 service list                       # 所有可用服务
ros2 action list                        # 所有活跃 action

# ── 数据检查 ──
ros2 topic echo /odom --once            # 单条消息
ros2 topic echo /odom --field pose.pose # 指定字段
ros2 topic hz /camera/depth/image_rect_raw  # 发布频率
ros2 topic bw /camera/depth/color/points    # 带宽（MB/s）
ros2 topic delay /tf /odom              # topic 间延迟
ros2 interface show robot_msgs/msg/RobotStatus  # 消息定义

# ── 节点调试 ──
ros2 run <pkg> <node> --ros-args --log-level debug
ros2 param list /visual_slam_node       # 所有参数
ros2 param get /visual_slam_node verbosity  # 获取参数
ros2 param set /visual_slam_node verbosity 3  # 运行时设置参数
ros2 lifecycle list /controller_server  # 生命周期状态

# ── Bag 操作 ──
ros2 bag record -a -o data/bags/test    # 录制所有
ros2 bag info data/bags/test            # Bag 元信息
ros2 bag play data/bags/test --clock    # 回放（带 /clock）
ros2 bag play data/bags/test --topics /odom /tf  # 选择性回放

# ── 系统健康 ──
ros2 topic echo /robot_status           # 机器人健康
ros2 run rqt_top rqt_top                # ROS2 进程监视器（GUI）
ros2 run rqt_graph rqt_graph            # 节点/topic 图（GUI）
ros2 wtf                                # ROS2 "哪里出错了" 诊断
```

## 5. 日志文件位置

| 日志 | 路径 | 用途 |
|---|---|---|
| 编译日志 | `data/logs/build_*.log` | Colcon 编译输出 |
| ROS2 日志 | `~/.ros/log/`（容器内） | 节点运行时日志 |
| Docker 日志 | `docker compose logs robot-shell` | 容器 stdout/stderr |
| 系统日志 | `/var/log/syslog` | 宿主机内核/驱动错误 |

## 6. 紧急恢复

```bash
# 完全重置 — 清除并重新构建
make down                           # 停止容器
make clean-ws                       # 删除 build/install/log
make reset                          # 以上两者
rm -rf ~/.ros/log/*                 # 清除 ROS2 日志
docker system prune -a --volumes    # 清理 Docker（谨慎操作！）
make image-base image-dev           # 重新构建镜像
make up && make shell && make build # 全新开始
```
