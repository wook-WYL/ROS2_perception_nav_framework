# 导航系统启动指南

> Jetson Orin NX + Docker + ROS2 Humble 完整导航系统启动流程

---

## 1. 部署架构

```
┌─────────────────────────────────────────────────────────┐
│                    HOST (Jetson Orin NX)                 │
│                                                         │
│  Gemini 335L ──→ orbbec_camera_node ──→ /camera/*       │
│                     (native ROS2)        topics          │
│                                                         │
│  static_transform_publisher:                             │
│    base_link → camera_link                               │
└────────────────────┬────────────────────────────────────┘
                     │ DDS (host network)
┌────────────────────┴────────────────────────────────────┐
│              DOCKER (isaac_ros_dev-aarch64)              │
│                                                         │
│  ┌─────────────────────────────────────────────┐        │
│  │ Container 1: ros2_mapping                   │        │
│  │  Visual SLAM (GPU) + Nvblox (GPU)           │        │
│  │  → /tf (map→odom→base_link)                │        │
│  │  → /nvblox_node/map_slice                   │        │
│  │  → /visual_slam/tracking/odometry           │        │
│  └─────────────────────────────────────────────┘        │
│                                                         │
│  ┌─────────────────────────────────────────────┐        │
│  │ Container 2: ros2_nav2                      │        │
│  │  costmap_bridge: nvblox map → /map          │        │
│  │  Nav2: planner + controller + costmap       │        │
│  │  robot_controller: cmd_vel → motor          │        │
│  │  → /map, /plan, /cmd_vel                    │        │
│  └─────────────────────────────────────────────┘        │
│                                                         │
│  ┌─────────────────────────────────────────────┐        │
│  │ Container 3: ros2_rviz (optional)            │        │
│  │  RViz2: 可视化全部导航数据                    │        │
│  └─────────────────────────────────────────────┘        │
└─────────────────────────────────────────────────────────┘
```

**关键设计**：
- 相机驱动跑在 HOST（需要 USB 访问）
- VSLAM + Nvblox 跑在 Docker（需要 ISAAC ROS GPU 库）
- Nav2 跑在 Docker（Nav2 包在 Isaac ROS 镜像中）
- 全部容器使用 `--network host`，通过 DDS 通信（`ROS_DOMAIN_ID=99`）

---

## 2. 前置检查

在启动任何组件之前，执行以下检查：

```bash
# 检查 Docker 镜像存在
docker images | grep isaac_ros_dev-aarch64

# 检查相机连接
lsusb | grep "2bc5"  # Orbbec Gemini 335L

# 检查 GPU 可用
nvidia-smi

# 检查 ROS2 环境
source /opt/ros/humble/setup.bash && ros2 doctor
```

---

## 3. 逐步启动流程

### 第一步：启动相机驱动（HOST）

在 HOST 终端执行：

```bash
cd /home/jetson/workspaces/ros2_perception_nav_framework

# 启动 Gemini 335L 相机
# 参数: [Depth Preset] [Enable Point Cloud] [Camera Name]
./scripts/run_camera.sh Default true camera

# 或手动启动：
source /opt/ros/humble/setup.bash
source install/setup.bash
ros2 launch camera_driver camera.launch.py \
    camera_name:=camera \
    enable_point_cloud:=true \
    enable_depth:=true \
    enable_left_ir:=true \
    enable_right_ir:=true \
    depth_preset:=Default
```

**验证**：
```bash
# 确认相机 topics 出现
ros2 topic list | grep camera

# 确认点云发布（Nav2 局部代价地图需要）
ros2 topic hz /camera/depth/points
# 期望: ~30 Hz

# 确认深度图发布
ros2 topic hz /camera/depth/image_raw
# 期望: ~30 Hz

# 确认 TF 发布（camera_link）
ros2 run tf2_ros tf2_echo base_link camera_link
```

### 第二步：启动 Mapping Pipeline（Docker 容器 1）

在 HOST 上新开终端执行：

```bash
cd /home/jetson/workspaces/ros2_perception_nav_framework

# 启动 VSLAM + Nvblox（单容器，共享 GPU 进程）
./scripts/run_mapping_docker.sh --with-vslam
```

**验证**（在 HOST 或 Docker 内执行均可）：
```bash
# 确认 TF 树完整
ros2 run tf2_ros tf2_echo map base_link
# 期望: 显示 Translation 和 Rotation，持续更新

# 确认 Nvblox 发布占据栅格地图
ros2 topic hz /nvblox_node/map_slice
# 期望: ~5 Hz

# 确认 VSLAM 里程计
ros2 topic hz /visual_slam/tracking/odometry
# 期望: ~30 Hz

# 可视化 TF 树
ros2 run tf2_tools view_frames
```

### 第三步：启动 Navigation Pipeline（Docker 容器 2）

在 HOST 上新开终端执行：

```bash
cd /home/jetson/workspaces/ros2_perception_nav_framework

# 启动 Costmap Bridge + Nav2 + Robot Controller
./scripts/run_navigation_docker.sh
```

**等待 ~5 秒**，让 lifecycle_manager 自动激活所有 Nav2 节点。

**验证**：
```bash
# 检查 /map topic（桥接后）
ros2 topic hz /map
# 期望: ~5 Hz

# 检查 /map QoS（必须为 TRANSIENT_LOCAL）
ros2 topic info /map --verbose | grep Durability
# 期望: Durability: TRANSIENT_LOCAL

# 检查 Nav2 节点生命周期状态
ros2 lifecycle list
# 期望: 所有节点状态为 active

# 检查全局代价地图
ros2 topic hz /global_costmap/costmap_raw
# 期望: ~0.5 Hz

# 检查局部代价地图
ros2 topic hz /local_costmap/costmap_raw
# 期望: ~2 Hz
```

### 第四步：启动 RViz2（Docker 容器 3，可选）

在 HOST 上新开终端执行：

```bash
xhost +local:docker  # 允许 Docker 访问 X11

docker run --rm -it \
    --name ros2_rviz \
    --network host \
    --privileged \
    --ipc host \
    -e DISPLAY="${DISPLAY:-:0}" \
    -e NVIDIA_VISIBLE_DEVICES=all \
    -e NVIDIA_DRIVER_CAPABILITIES=all \
    -e ROS_DOMAIN_ID=99 \
    -e RMW_IMPLEMENTATION=rmw_fastrtps_cpp \
    -e QT_X11_NO_MITSHM=1 \
    -v "/tmp/.X11-unix:/tmp/.X11-unix:ro" \
    -v "/home/jetson/workspaces/ros2_perception_nav_framework:/workspaces/ros2_framework:rw" \
    -v "/home/jetson/workspaces/isaac_ros-dev:/workspaces/isaac_ros-dev:ro" \
    -v "/home/jetson/.Xauthority:/home/jetson/.Xauthority:ro" \
    isaac_ros_dev-aarch64:latest \
    /bin/bash -c "
        source /opt/ros/humble/setup.bash
        source /workspaces/isaac_ros-dev/install/setup.bash 2>/dev/null || true
        source /workspaces/ros2_framework/install/setup.bash 2>/dev/null || true
        rviz2 -d /workspaces/ros2_framework/config/rviz/navigation.rviz
    "
```

---

## 4. docker-compose 一键启动（4 容器）

```bash
cd /home/jetson/workspaces/ros2_perception_nav_framework

# 启动所有服务（后台运行）
docker compose -f docker/docker-compose.yml --profile all up -d

# 查看各容器日志
docker compose -f docker/docker-compose.yml logs -f

# 或分别启动各 profile：
docker compose -f docker/docker-compose.yml --profile drivers up -d    # 相机*
docker compose -f docker/docker-compose.yml --profile perception up -d # SLAM+Nvblox
docker compose -f docker/docker-compose.yml --profile navigation up -d # Nav2
docker compose -f docker/docker-compose.yml --profile debug up -d      # RViz

# *注意：相机需要在 HOST 上启动，docker-compose 的 drivers profile 也尝试在容器内启动（可能失败，因为 USB 权限）
# 推荐：相机在 HOST 手动启动，mapping/nav2/rviz 用 docker-compose
```

> **重要**：`sensors` 服务在容器内运行相机驱动可能失败（USB 访问受限）。推荐用 `./scripts/run_camera.sh` 在 HOST 启动相机。

---

## 5. 发送导航目标

### 方式一：RViz 2D Goal Pose（推荐）

1. 在 RViz 顶部工具栏点击 **"2D Goal Pose"** 按钮
2. 在地图上点击并拖拽，设定目标位置和朝向
3. 观察：
   - 绿色线 = 全局路径 (`/plan`)
   - 黄色线 = 局部轨迹 (`/local_plan`)
   - 橙色多边形 = 机器人轮廓
   - 彩色地图 = 代价地图

### 方式二：命令行

```bash
# 发送导航目标 (x=3.0, y=2.0, yaw=0.0)
ros2 action send_goal /navigate_to_pose nav2_msgs/action/NavigateToPose \
  "{pose: {header: {frame_id: map}, pose: {position: {x: 3.0, y: 2.0, z: 0.0}, orientation: {x: 0.0, y: 0.0, z: 0.0, w: 1.0}}}}"

# 查看反馈
ros2 action send_goal -f /navigate_to_pose nav2_msgs/action/NavigateToPose \
  "{pose: {header: {frame_id: map}, pose: {position: {x: 3.0, y: 2.0, z: 0.0}, orientation: {w: 1.0}}}}"

# 取消导航
ros2 action send_goal /navigate_to_pose nav2_msgs/action/NavigateToPose "{}" --cancel
```

---

## 6. 验证检查清单

启动完成后，逐个确认：

```
[ ] 相机:       ros2 topic hz /camera/depth/points           → ~30 Hz
[ ] 相机:       ros2 topic hz /camera/depth/image_raw        → ~30 Hz
[ ] TF:         ros2 run tf2_ros tf2_echo map base_link       → 持续更新
[ ] TF:         ros2 run tf2_ros tf2_echo odom base_link      → 持续更新
[ ] VSLAM:      ros2 topic hz /visual_slam/tracking/odometry  → ~30 Hz
[ ] Nvblox Map: ros2 topic hz /nvblox_node/map_slice          → ~5 Hz
[ ] Bridge:     ros2 topic hz /map                            → ~5 Hz
[ ] Bridge QoS: ros2 topic info /map --verbose | grep Durability → TRANSIENT_LOCAL
[ ] Global CM:  ros2 topic hz /global_costmap/costmap_raw     → ~0.5 Hz
[ ] Local CM:   ros2 topic hz /local_costmap/costmap_raw      → ~2 Hz
[ ] Lifecycle:  ros2 lifecycle list                            → all active
[ ] Planner:    发送目标后 ros2 topic echo /plan --once       → 包含多个 pose
[ ] Controller: ros2 topic hz /cmd_vel                        → ~20 Hz（导航时）
```

---

## 7. 常见启动问题

### 7.1 /map topic 没有数据

```
ros2 topic hz /map
# 输出: no new messages
```

**排查**：
```bash
# 检查 Nvblox 是否发布
ros2 topic echo /nvblox_node/map_slice --once

# 检查 map_bridge 是否运行
ros2 node list | grep map_bridge

# 查看 map_bridge 日志
ros2 run rqt_console rqt_console &
```

### 7.2 Nav2 节点未激活

```
ros2 lifecycle list
# 部分节点状态为 inactive 或 unconfigured
```

**原因**：lifecycle_manager 需要 `autostart: true`

**修复**：确认 `nav2_params.yaml` 中：
```yaml
lifecycle_manager:
  ros__parameters:
    autostart: true
```

或手动激活：
```bash
ros2 lifecycle set /controller_server configure
ros2 lifecycle set /controller_server activate
```

### 7.3 局部代价地图无数据

**排查**：
```bash
# 检查点云是否发布
ros2 topic hz /camera/depth/points

# 如果没有，重新启动相机并启用点云：
# Ctrl+C 停止相机
./scripts/run_camera.sh Default true
```

### 7.4 TF 变换不可用

```
Lookup would require extrapolation into the past
```

**修复**：
```bash
# 增大 Nav2 中 transform_tolerance
ros2 param set /controller_server transform_tolerance 0.5

# 或检查 VSLAM 是否在发布 TF
ros2 topic hz /tf
```

### 7.5 Docker 容器无法访问 GPU

```
Error: cannot open shared object file: libcuda.so.1
```

**修复**：
```bash
# 确认 nvidia-container-toolkit 安装
nvidia-container-cli info

# 如未安装
sudo apt-get install -y nvidia-container-toolkit
sudo systemctl restart docker
```

---

## 8. Docker 容器管理

```bash
# 查看运行中的容器
docker ps

# 进入已运行的容器
docker exec -it ros2_nav2 bash
docker exec -it ros2_mapping bash

# 查看容器日志
docker logs -f ros2_nav2
docker logs -f ros2_mapping

# 停止指定容器
docker stop ros2_nav2
docker stop ros2_mapping

# 停止所有框架容器
docker stop ros2_nav2 ros2_mapping ros2_rviz 2>/dev/null

# 清理已停止的容器
docker container prune
```

---

## 9. 调试工具速查

```bash
# TF 树可视化
ros2 run tf2_tools view_frames && evince frames.pdf &

# 节点图
ros2 run rqt_graph rqt_graph &

# Topic 监控
ros2 topic list -t
ros2 topic hz /cmd_vel

# 节点信息
ros2 node info /controller_server

# 参数查看
ros2 param list /controller_server

# 录制调试数据
ros2 bag record \
  /tf /tf_static /map \
  /global_costmap/costmap_raw \
  /local_costmap/costmap_raw \
  /plan /local_plan /cmd_vel \
  -o nav_debug_$(date +%Y%m%d_%H%M%S)
```

---

## 10. 退出流程

```bash
# 1. 停止所有 Docker 容器
docker stop ros2_nav2 ros2_mapping ros2_rviz 2>/dev/null

# 2. 停止相机（HOST）
# Ctrl+C 在相机终端

# 3. 确认所有进程已清理
ps aux | grep ros2
```
