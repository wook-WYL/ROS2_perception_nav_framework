---
status: current
last_verified: 2026-07-09
verified_against: launch/system/system_bringup.launch.py + launch/navigation/navigation_pipeline.launch.py + Makefile
translated_from: docs/build_and_run.md
translated_date: 2026-07-09
---

# 构建与运行指南

> 编译、启动、测试、录制、部署的完整操作手册

---

## 1. 快速参考卡片

```bash
# ── 首次设置 ──
bash scripts/setup_workspace.sh    # 一次性 Host 设置
source ~/.bashrc                    # 加载别名

# ── 日常工作流 ──
ros2-up                            # 启动容器
ros2-framework                     # 进入容器 Shell
ros2-build                         # 构建所有包

# ── 启动 ──
ros2 launch system system_bringup.launch.py     # 完整系统

# ── 关闭 ──
ros2-down                          # 停止容器
```

> **完整启动流程**: 参考 [navigation/startup_guide.md](navigation/startup_guide.md)（官方权威指南）

---

## 2. 构建流程

```mermaid
sequenceDiagram
    participant H as Host
    participant D as Docker 容器
    participant C as Colcon
    participant T as 测试

    H->>H: make up (启动容器)
    H->>D: make shell (附加)
    D->>C: make build (colcon build)
    C->>C: 1. 构建 robot_msgs (接口)
    C->>C: 2. 构建 L1 包 (drivers, control, tools)
    C->>C: 3. 构建 L2 包 (visual_slam, nvblox_mapping, nav2_bringup)
    C->>T: make test (可选)
    T->>D: 测试结果

    Note over D,T: 准备启动
```

## 3. 构建命令

### 3.1 使用 Make (推荐)

```bash
make build              # 默认: RelWithDebInfo
make build-clean        # 清理后重新构建
make build-release      # 优化发布版 (-O3)
make build-debug        # 调试符号 + sanitizers
make test               # 运行所有测试
make test-pkg PKG=visual_slam  # 测试特定包
```

### 3.2 直接使用 colcon

```bash
# 在容器内
bash /workspaces/ros2_framework/scripts/build_all.sh

# 构建参数
bash scripts/build_all.sh --clean
bash scripts/build_all.sh --release
bash scripts/build_all.sh --debug
bash scripts/build_all.sh --packages "visual_slam nvblox_mapping"
bash scripts/build_all.sh --no-gpu          # 仅 CPU 构建 (CI)
```

### 3.3 构建输出

```
build/           ← CMake 中间文件
install/         ← Colcon 安装树 (从此处 source setup.bash)
log/             ← 每个包的构建日志
.ccache/         ← 编译器缓存 (通过 Docker volume 持久化)
```

### 3.4 构建性能

| 场景 | 使用 ccache | 不使用 |
|----------|-------------|---------|
| 首次构建 (冷) | ~5 分钟 | ~5 分钟 |
| 第二次构建 (热, 1 个文件变更) | ~30 秒 | ~4 分钟 |
| 第二次构建 (热, 无变更) | ~2 秒 | ~30 秒 |

---

## 4. 运行命令

### 4.1 完整系统启动

```bash
# 在容器内 — 完整系统 (推荐)
ros2 launch system system_bringup.launch.py

# 选择性模块
ros2 launch system system_bringup.launch.py \
  enable_perception:=false
ros2 launch system system_bringup.launch.py \
  enable_navigation:=false

# 使用机器人命名空间
ros2 launch system system_bringup.launch.py \
  robot_namespace:=robot_1
```

### 4.2 模块启动

```bash
# 仅感知 (VSLAM + Nvblox)
ros2 launch perception perception_bringup.launch.py

# 仅导航 (costmap_bridge + Nav2 + control)
ros2 launch navigation navigation_pipeline.launch.py

# 仅相机 (在 HOST 上)
ros2 launch camera_driver camera.launch.py
```

### 4.3 组件启动 (调试)

```bash
# Visual SLAM 独立运行
ros2 launch visual_slam visual_slam_bringup.launch.py

# Nvblox 独立运行 (需要 VSLAM 运行以提供 TF)
ros2 launch nvblox_mapping nvblox_bringup.launch.py

# Nav2 独立运行 (需要地图 + TF)
ros2 launch navigation nav2_bringup.launch.py

# Costmap bridge 独立运行
ros2 launch navigation costmap_bridge.launch.py
```

### 4.4 调试启动

```bash
# RViz 预配置显示
make rviz

# 完整系统带调试日志
ros2 launch system system_bringup.launch.py \
  ros_args:='--log-level debug'

# 特定节点调试
ros2 run rqt_console rqt_console
```

### 4.5 使用 docker-compose Profile

```bash
# 仅 SLAM
docker compose -f docker/docker-compose.yml --profile slam up

# 感知 (sensors + VSLAM + Nvblox)
docker compose -f docker/docker-compose.yml --profile perception up

# 导航
docker compose -f docker/docker-compose.yml --profile navigation up

# 全部服务
docker compose -f docker/docker-compose.yml --profile all up

# 停止特定 profile
docker compose -f docker/docker-compose.yml --profile slam down
```

---

## 5. 测试命令

```bash
# 运行所有测试
make test

# 特定包测试
make test-pkg PKG=robot_msgs

# 详细输出运行测试
docker compose exec robot-shell bash -c \
  "cd /workspaces/ros2_framework && colcon test --event-handlers console_direct+"

# 查看测试结果
docker compose exec robot-shell bash -c \
  "cd /workspaces/ros2_framework && colcon test-result --verbose"
```

---

## 6. 数据录制

```bash
# 录制所有 Topic
make record

# 录制特定 Topic
make record-topics TOPICS="/camera/left_ir/image_raw /tf /odom"

# 回放录制
make play-bag BAG=data/bags/session_20260516_120000

# 在容器内 — 带压缩录制
ros2 bag record -a --compression-mode file --compression-format zstd \
  -o /workspaces/ros2_framework/data/bags/compressed_session

# 带速率控制回放
ros2 bag play data/bags/session --rate 0.5  # 半速
```

---

## 7. RViz 验证

```bash
# 使用 framework 配置启动 RViz
make rviz

# 或在容器内
rviz2 -d /workspaces/ros2_framework/config/rviz/default.rviz
```

**在 RViz 中验证**:
1. 检查 TF 显示所有坐标系的绿色箭头
2. `/map` 显示占用栅格地图
3. `/visual_slam/tracking/odometry` 显示蓝色轨迹
4. `/nvblox_node/mesh` 显示 3D 重建 (如果启用)
5. `/plan` 显示绿色虚线全局路径
6. `/local_plan` 显示黄色 MPPI 轨迹采样

---

## 8. 完整工作流: 新开发者入门

```bash
# 第 0 天: 一次性设置 (15 分钟)
cd /home/jetson/workspaces
git clone <repo-url> ros2_perception_nav_framework
cd ros2_perception_nav_framework
bash scripts/setup_workspace.sh
source ~/.bashrc

# 第 1 天: 构建与探索
ros2-up                                    # 启动容器
ros2-framework                             # 进入 Shell
ros2-build                                 # 构建 (5 分钟)
ros2 launch camera_driver camera.launch.py # 测试相机
ros2 topic list                            # 查看活跃 Topic

# 第 2 天: 完整系统
ros2 launch system system_bringup.launch.py
make rviz                                  # 可视化

# 第 N 天: 修改代码
# 在 Host 编辑 → 在容器构建 → 测试 → 提交
vim src/perception/visual_slam/config/visual_slam_params.yaml
colcon build --packages-select visual_slam
ros2 launch visual_slam visual_slam_bringup.launch.py
```

---

## 9. 容器生命周期

```mermaid
stateDiagram-v2
    [*] --> 已停止
    已停止 --> 已启动: make up / docker compose up
    已启动 --> 构建中: make build
    构建中 --> 运行中: make shell / make launch-system
    运行中 --> 运行中: 修改代码 → colcon build → 重新启动
    运行中 --> 已停止: make down / docker compose down
    已停止 --> 已启动: 重新启动
    已停止 --> 已清理: make clean-ws
    已清理 --> [*]
```

---

## 10. 生产环境 vs 开发环境

| 方面 | 开发模式 | 生产模式 |
|--------|----------|-----------------|
| 构建类型 | `RelWithDebInfo` | `Release` |
| 符号级别 | 完整调试信息 | 已剥离 |
| Sanitizers | 启用 (asan, ubsan) | 禁用 |
| ccache | 启用 (10GB) | 禁用 |
| 测试 | 构建后运行 | 不运行 |
| 日志 | DEBUG / INFO | WARN / ERROR |
| 工作空间挂载 | bind (rw) | Copy (ro) |
