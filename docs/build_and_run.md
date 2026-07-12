---
status: current
last_verified: 2026-07-11
verified_against: launch/system/system_bringup.launch.py + docker/docker-compose.yml + scripts/build_all.sh
---

# Build & Run Guide

> 编译、启动、测试、录制的完整操作手册

---

## 核心设计

**所有包在 Docker 容器内统一编译，宿主机（HOST）直接使用编译产物。**

```
Docker 容器                        HOST
┌──────────────────────┐          ┌──────────────────────┐
│ colcon build (全部包) │          │ 无需编译              │
│   ↓                   │          │                      │
│ install/              │──bind──→│ source install/       │
│   ├── visual_slam     │  mount   │   setup.bash          │
│   ├── nvblox_mapping  │          │   ↓                   │
│   ├── nav2_bringup    │          │ ros2 launch camera_   │
│   ├── camera_driver   │          │   driver camera.      │
│   ├── orbbec_camera   │          │   launch.py           │
│   └── ...             │          └──────────────────────┘
└──────────────────────┘
```

**为什么可行**：colcon `--symlink-install` 使用相对路径 symlink，编译产物在容器内外通用。

---

## 1. 快速参考卡片

```bash
# ════════════════════════════════════════════════════
# 编译（仅一次）
# ════════════════════════════════════════════════════
make build-clean                     # 容器内编译全部包（~30s）

# ════════════════════════════════════════════════════
# 启动（两个终端）
# ════════════════════════════════════════════════════

# 终端 1 — HOST：相机
cd ~/workspaces/ros2_perception_nav_framework
source install/setup.bash
ros2 launch camera_driver camera.launch.py

# 终端 2 — CONTAINER：感知 + 导航
ros2-framework
cd /workspaces/ros2_framework && source install/setup.bash
ros2 launch /workspaces/ros2_framework/launch/system/system_bringup.launch.py \
    enable_drivers:=false

# ════════════════════════════════════════════════════
# 关闭
# ════════════════════════════════════════════════════
# 终端 1: Ctrl+C
# 终端 2: exit
# HOST:   ros2-down
```

---

## 2. 编译（Docker 容器内完成）

### 完整编译

```bash
make build-clean        # 清理 + 编译全部包（推荐：首次或出问题时）
make build              # 增量编译（仅改动的包）
```

编译完成后，`install/` 中应包含全部 9 个包：

```bash
ls install/
# camera_driver  costmap_bridge  data_recorder  nav2_bringup
# nvblox_mapping  orbbec_camera  orbbec_camera_msgs
# robot_controller  robot_msgs  system_monitor  visual_slam
```

### 容器内手动编译

```bash
ros2-framework
cd /workspaces/ros2_framework
source /opt/ros/humble/setup.bash
bash scripts/build_all.sh
```

---

## 3. 启动（两个终端）

### 终端 1 — HOST：相机驱动

```bash
cd ~/workspaces/ros2_perception_nav_framework
source install/setup.bash

ros2 launch camera_driver camera.launch.py
```

验证：
```bash
ros2 topic hz /camera/left_ir/image_raw      # → ~30 Hz
ros2 topic hz /camera/depth/image_raw         # → ~30 Hz
ros2 run tf2_ros tf2_echo base_link camera_link
```

### 终端 2 — CONTAINER：感知 + 导航

```bash
ros2-framework
cd /workspaces/ros2_framework
source install/setup.bash

ros2 launch /workspaces/ros2_framework/launch/system/system_bringup.launch.py \
    enable_drivers:=false
```

> **`enable_drivers:=false` 是必需的**：相机已在 HOST 运行，跳过容器内相机驱动。

ros2 launch /workspaces/ros2_framework/launch/perception/perception_bringup.launch.py

ros2 launch /workspaces/ros2_framework/launch/navigation/navigation_pipeline.launch.py
验证：
```bash
ros2 run tf2_ros tf2_echo map base_link       # → 持续更新
ros2 topic hz /visual_slam/tracking/odometry  # → ~30 Hz
ros2 topic hz /nvblox_node/map_slice           # → ~5 Hz
```

---

## 4. 启动参数

| Argument | Default | Description |
|----------|---------|-------------|
| `enable_drivers` | `true` | **Docker 内设为 `false`** — 相机在 HOST |
| `enable_perception` | `true` | VSLAM + Nvblox |
| `enable_navigation` | `true` | Nav2 导航管线 |
| `enable_control` | `true` | 机器人控制器 |
| `enable_monitor` | `true` | 系统监控 |
| `robot_namespace` | `robot_0` | 多机器人命名空间 |

### 启动时序

```
HOST:  t=0s   相机驱动        → /camera/*
Docker:t=2s   visual_slam     → /tf + /odom
       t=5s   nvblox          → /nvblox_node/map_slice
       t=2s   costmap_bridge  → /map
       t=4s   Nav2            → /plan + /cmd_vel
       t=6s   监控             → /robot_status
```

---

## 5. 按模块启动（调试）

```bash
# 仅感知
ros2 launch /workspaces/ros2_framework/launch/perception/perception_bringup.launch.py

# 仅导航
ros2 launch /workspaces/ros2_framework/launch/navigation/navigation_pipeline.launch.py

# 单独 VSLAM
ros2 launch visual_slam visual_slam_bringup.launch.py

# 单独 Nvblox（需 VSLAM 已运行）
ros2 launch nvblox_mapping nvblox_bringup.launch.py
```

---

## 6. 验证检查清单

```bash
# [ ] 相机
ros2 topic hz /camera/left_ir/image_raw              # → ~30 Hz

# [ ] TF 链
ros2 run tf2_ros tf2_echo map base_link               # → 持续更新

# [ ] VSLAM 里程计
ros2 topic hz /visual_slam/tracking/odometry          # → ~30 Hz

# [ ] Nvblox 地图
ros2 topic hz /nvblox_node/map_slice                  # → ~5 Hz

# [ ] Bridge → /map
ros2 topic hz /map                                     # → ~5 Hz
ros2 topic info /map --verbose | grep Durability      # → TRANSIENT_LOCAL

# [ ] Nav2 生命周期
ros2 lifecycle list                                    # → 全部 active

# [ ] 发送导航目标（Rviz "2D Goal Pose" 或 CLI）
ros2 action send_goal /navigate_to_pose nav2_msgs/action/NavigateToPose \
  "{pose: {header: {frame_id: map}, pose: {position: {x: 3.0, y: 2.0}, orientation: {w: 1.0}}}}"
```

---

## 7. RViz 可视化

```bash
make rviz
# 或容器内:
rviz2 -d /workspaces/ros2_framework/config/rviz/navigation.rviz
```

---

## 8. 数据录制

```bash
# 感知管线
ros2 bag record \
  /camera/left_ir/image_raw /camera/right_ir/image_raw \
  /camera/depth/image_raw /visual_slam/tracking/odometry \
  /nvblox_node/map_slice /tf /tf_static \
  -o data/bags/perception_test

# 全部（排除点云节省空间）
ros2 bag record -a --exclude '/camera/depth/points' -o data/bags/session
```

---

## 9. 新开发者上手

```bash
# Day 0: 搭建
git clone <repo-url> && cd ros2_perception_nav_framework
bash scripts/setup_workspace.sh && source ~/.bashrc

# Day 1: 编译 + 测试
make build-clean
source install/setup.bash
ros2 launch camera_driver camera.launch.py     # 测试相机
# 另一个终端:
ros2-framework
cd /workspaces/ros2_framework && source install/setup.bash
ros2 launch /workspaces/ros2_framework/launch/system/system_bringup.launch.py \
    enable_drivers:=false

# Day N: 修改代码 → 增量编译 → 重启
vim src/perception/visual_slam/config/visual_slam_params.yaml
make build                                       # 增量编译（仅改动的包）
```

---

## 10. 常见问题

| 问题 | 原因 | 解决 |
|------|------|------|
| `ros2-build: command not found` | 容器内无此 alias | 从 HOST 执行 `make build` |
| `CMakeCache.txt is different` | build/ 残留旧环境编译缓存 | `make build-clean` |
| `orbbec_camera not found` (Docker) | `camera_driver` 是 ROS2 包，colcon 不递归其子目录 | 已修复：`build_all.sh` 显式指定 Orbbec SDK 路径 |
| `isaac_ros_visual_slam not found` | Docker 镜像不对 | 确认使用 `isaac_ros_dev-aarch64:latest` |
| `Permission denied` 删除 build/ | Docker root 创建的文件 | `docker compose exec -u root robot-shell rm -rf /workspaces/ros2_framework/build` |
| TF chain 不完整 | VSLAM 未收到立体图像 | 检查相机和 `ROS_DOMAIN_ID=99` |
| `/map` 无数据 | costmap_bridge 或 Nvblox 异常 | 检查 Nvblox 输入和 TF |
