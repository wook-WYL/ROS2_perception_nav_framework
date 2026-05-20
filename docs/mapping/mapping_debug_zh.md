# 建图调试指南 — 中文

## 快速诊断

### 1. 检查管线状态
```bash
export ROS_DOMAIN_ID=30

# 查看所有建图相关话题
ros2 topic list | grep -E "nvblox|visual_slam/tracking"

# 预期输出应包含:
# /nvblox_node/tsdf_layer
# /nvblox_node/color_layer
# /nvblox_node/static_esdf_pointcloud
# /nvblox_node/mesh
# /nvblox_node/static_occupancy_grid
# /visual_slam/tracking/odometry
# /visual_slam/tracking/vo_path
```

### 2. 检查 TF 树
```bash
# 完整 TF 树
ros2 run tf2_tools view_frames

# 必需的变换链：map → odom → base_link → camera_link

# TF 频率
ros2 topic hz /tf   # 预期：~30 Hz
```

### 3. 检查深度输入
```bash
# 深度图频率
ros2 topic hz /camera/depth/image_raw   # 预期：~30 Hz

# 编码格式（必须是 16UC1 或 32FC1）
ros2 topic echo /camera/depth/image_raw --once | grep encoding
# 预期：encoding: 16UC1

# Nvblox 是否已订阅
ros2 topic info /camera/depth/image_raw
# 预期：Subscription count: 1
```

### 4. 检查 Nvblox 输出
```bash
# ESDF 点云
ros2 topic echo /nvblox_node/static_esdf_pointcloud --once | head -5
# 预期：frame_id: map

# 占用栅格
ros2 topic echo /nvblox_node/static_occupancy_grid --once | head -10
```

## 常见问题及解决

### 问题：CUDA 库加载失败
```
[ERROR] Failed to load library: libcuda.so.1: file too short
```
**原因**：Docker 未使用 `--runtime=nvidia` 启动。
**解决**：在 docker run 命令中加入 `--runtime=nvidia --gpus all`。

### 问题：TF 查找失败
```
[INFO] Lookup transform failed for frame camera_link. Layer pointclouds not published
```
**原因 1**：Visual SLAM 未运行。
**解决 1**：先启动 VSLAM，或使用 `--with-vslam` 参数。

**原因 2**：VSLAM 尚未完成初始化（首帧处理中）。
**解决 2**：等待 5-10 秒，让 VSLAM 完成初始化并发布 TF。

**原因 3**：static_transform_publisher 未运行。
**解决 3**：检查相机启动是否包含静态 TF 发布器：
```bash
ros2 topic info /tf_static
ros2 run tf2_ros tf2_echo base_link camera_link
```

### 问题：深度图无订阅者
```bash
ros2 topic info /camera/depth/image_raw
# Subscription count: 0
```
**原因**：Nvblox 找不到或无法连接深度话题。
**解决**：检查 Nvblox 话题重映射：
```bash
ros2 node info /nvblox_node | grep -A5 Subscribers
```

### 问题：VSLAM 帧间隔警告
```
[WARN] Delta between current and previous frame [66ms] is above threshold [35ms]
```
**原因**：相机 30Hz 帧率产生约 33ms 间隔，但启动阶段帧可能延迟到达。
**解决**：将抖动阈值提高到 50ms，或忽略此警告（稳定后自动消失）。

### 问题：ESDF 为空
**原因 1**：机器人没有移动（无新视角）。
**解决 1**：移动机器人或相机产生新的深度视图。

**原因 2**：ESDF 切片高度不正确。
**解决 2**：调整 ESDF 参数：
```yaml
static_mapper:
  esdf_slice_height: 0.0       # 地面高度
  esdf_slice_min_height: -0.1
  esdf_slice_max_height: 0.3
```

### 问题：GPU 显存不足
**表现**：nvblox_node 崩溃或系统变慢。
**解决**：降低体素分辨率或积分范围：
```bash
python3 launch_nvblox.py --voxel-size 0.10
```

## 调试启动模式

```bash
# Docker 内启动（详细日志）
python3 /workspaces/ros2_framework/scripts/launch_nvblox.py --with-vslam --debug
```

调试模式会输出：
- 控制台频率统计（每 5 秒）
- 时间统计
- 队列丢失警告
- 延迟诊断

## 日志关键信息

### Nvblox 日志
关注以下关键消息：
- `"Started up nvblox node in frame map"` — 初始化成功
- `"Adding Layer with type: ... TsdfVoxel"` — GPU 图层创建
- `"Subscribing input topics"` — 话题连接已建立
- `"Layer pointclouds not published"` — TF 缺失（见上文排查）

### VSLAM 日志
关注以下消息：
- `"cuVSLAM tracker was successfully initialized"` — VSLAM 就绪
- `"Initializing cuVSLAM"` — GPU 预热中
- 帧间隔警告 — 启动阶段正常

## RViz 调试视图

```bash
rviz2 -d config/rviz/nvblox.rviz
```

需要检查的显示项：
1. **TSDF Layer**（NvbloxVoxelBlockLayer）：相机周围显示彩色体素块
2. **ESDF Slice**（PointCloud2）：地面高度彩虹色水平切片
3. **TF 帧**：map、odom、base_link、camera_link 均应可见
4. **Workspace Bounds**：绿色线框显示 Nvblox 工作空间
5. **SLAM Path**：蓝色轨迹线显示相机运动路径

如果 TSDF 为空：
- 缓慢平移移动相机
- 确保环境光线充足（红外需要纹理）
- 检查深度图是否有有效数据

## 系统健康检查

```bash
# CPU
htop

# GPU（Jetson）
tegrastats

# 内存
free -h

# 磁盘
df -h
```
