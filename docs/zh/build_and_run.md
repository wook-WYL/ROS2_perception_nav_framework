# 编译与运行指南

> 编译、启动、测试、录制、部署的完整操作手册

---

## 1. 快速参考卡

```bash
# ── 首次安装 ──
bash scripts/setup_workspace.sh    # 一次性宿主机初始化
source ~/.bashrc                    # 加载别名

# ── 日常开发 ──
ros2-up                            # 启动容器
ros2-framework                     # 进入容器 Shell
ros2-build                         # 编译所有包
make launch-system                 # 启动全系统

# ── 关闭 ──
ros2-down                          # 停止容器
```

## 2. 编译流程

```mermaid
sequenceDiagram
    participant H as 宿主机
    participant D as Docker 容器
    participant C as Colcon
    participant T as 测试

    H->>H: make up（启动容器）
    H->>D: make shell（连接容器）
    D->>C: make build（colcon 编译）
    C->>C: 1. 编译 robot_msgs（接口）
    C->>C: 2. 编译 L1 包（驱动、控制、工具）
    C->>C: 3. 编译 L2 包（visual_slam、nvblox、nav2）
    C->>T: make test（可选）
    T->>D: 测试结果

    Note over D,T: 就绪，可以启动
```

## 3. 编译命令

### 3.1 使用 Make（推荐）

```bash
make build              # 默认：RelWithDebInfo
make build-clean        # Clean 重新编译 + 测试
make build-release      # 优化版本（-O3）
make build-debug        # 调试版本 + sanitizer
make test               # 运行所有测试
make test-pkg PKG=camera_driver  # 测试特定包
```

### 3.2 直接使用 colcon

```bash
# 在容器内
bash /workspaces/ros2_framework/scripts/build_all.sh

# 编译参数
bash scripts/build_all.sh --clean          # Clean 编译
bash scripts/build_all.sh --release        # Release 编译
bash scripts/build_all.sh --debug          # Debug 编译
bash scripts/build_all.sh --packages "visual_slam nvblox_mapping"
bash scripts/build_all.sh --no-gpu         # 纯 CPU 编译（CI）
```

### 3.3 编译输出

```
build/           ← CMake 中间文件
install/         ← Colcon 安装树（setup.bash 从此 source）
log/             ← 每个包的编译日志
.ccache/         ← 编译器缓存（通过 Docker volume 持久化）
```

### 3.4 编译性能

| 场景 | 使用 ccache | 不使用 |
|---|---|---|
| 首次编译（冷启动） | ~5 分钟 | ~5 分钟 |
| 二次编译（热缓存，1 个文件改动） | ~30 秒 | ~4 分钟 |
| 二次编译（热缓存，无改动） | ~2 秒 | ~30 秒 |

## 4. 运行命令

### 4.1 模块启动

```bash
# 全系统（所有模块，分阶段 0/2/4/5/6 秒启动）
make launch-system

# 独立模块
make launch-perception   # VSLAM + Nvblox
make launch-nav          # 仅 Nav2
make launch-sensors      # 仅相机驱动

# 带参数启动
ros2 launch system system_bringup.launch.py \
  enable_navigation:=false \
  enable_perception:=true
```

### 4.2 调试启动

```bash
# RViz（预配置显示面板）
make rviz

# 全系统 + 调试日志
ros2 launch system system_bringup.launch.py \
  ros_args:='--log-level debug'

# 特定节点调试
ros2 run visual_slam visual_slam_node --ros-args --log-level debug
```

### 4.3 使用 docker-compose Profile

```bash
# 仅 SLAM
docker compose -f docker/docker-compose.yml --profile slam up

# 感知（传感器 + VSLAM + Nvblox）
docker compose -f docker/docker-compose.yml --profile perception up

# 导航
docker compose -f docker/docker-compose.yml --profile navigation up

# 所有服务
docker compose -f docker/docker-compose.yml --profile all up

# 停止特定 profile
docker compose -f docker/docker-compose.yml --profile slam down
```

## 5. 测试命令

```bash
# 运行所有测试
make test

# 特定包测试
make test-pkg PKG=robot_msgs

# 详细输出
docker compose exec robot-shell bash -c \
  "cd /workspaces/ros2_framework && colcon test --event-handlers console_direct+"

# 查看测试结果
docker compose exec robot-shell bash -c \
  "cd /workspaces/ros2_framework && colcon test-result --verbose"
```

## 6. 数据录制

```bash
# 录制所有 topic
make record

# 录制特定 topic
make record-topics TOPICS="/camera/infra1/image_rect_raw /tf /odom"

# 播放录制文件
make play-bag BAG=data/bags/session_20260516_120000

# 容器内 — 压缩录制
ros2 bag record -a --compression-mode file --compression-format zstd \
  -o /workspaces/ros2_framework/data/bags/compressed_session

# 变速播放
ros2 bag play data/bags/session --rate 0.5  # 半速
```

## 7. RViz 验证

```bash
# 使用框架配置启动 RViz
make rviz

# 或容器内
rviz2 -d /workspaces/ros2_framework/config/rviz/default.rviz
```

**RViz 验证清单**:
1. 检查 TF 显示绿色箭头（所有坐标系）
2. `/map` 显示占据栅格地图（SLAM 运行中）
3. `/visual_slam/tracking/odometry` 蓝色轨迹
4. `/nvblox_node/mesh` 3D 重建（如启用）
5. `/plan` 绿色虚线全局路径
6. `/local_plan` 黄色 MPPI 轨迹采样

## 8. 新人入职全流程

```bash
# 第 0 天：一次性初始化（约 15 分钟）
cd /home/jetson/workspaces
git clone <repo-url> ros2_perception_nav_framework
cd ros2_perception_nav_framework
bash scripts/setup_workspace.sh
source ~/.bashrc

# 第 1 天：编译与探索
ros2-up                                    # 启动容器
ros2-framework                             # 进入 Shell
ros2-build                                 # 编译（约 5 分钟）
ros2 launch drivers sensors_bringup.launch.py  # 测试相机
ros2 topic list                            # 查看发布 topic

# 第 2 天：运行感知
ros2 launch perception perception_bringup.launch.py
make rviz                                  # 可视化

# 第 N 天：修改代码
# 宿主机编辑 → 容器编译 → 测试 → 提交
vim src/perception/visual_slam/config/visual_slam_params.yaml
make build
ros2 launch visual_slam visual_slam_bringup.launch.py
```

## 9. 容器生命周期

```mermaid
stateDiagram-v2
    [*] --> Down
    Down --> Up: make up / docker compose up
    Up --> Building: make build
    Building --> Running: make shell / make launch-system
    Running --> Running: 修改代码 → make build → 重新启动
    Running --> Down: make down / docker compose down
    Down --> Up: 重新启动
    Down --> Clean: make clean-ws
    Clean --> [*]
```

## 10. 环境变量参考

| 变量 | 设置位置 | 用途 |
|---|---|---|
| `ROS_DOMAIN_ID` | docker/.env | DDS 分区（默认 99） |
| `RMW_IMPLEMENTATION` | docker/.env | 中间件（fastrtps） |
| `FASTRTPS_DEFAULT_PROFILES_FILE` | entrypoint.sh | DDS XML 路径 |
| `DISPLAY` | docker/.env | X11（$DISPLAY 或 :0） |
| `RCUTILS_COLORIZED_OUTPUT` | Dockerfile | 彩色日志（1） |
| `CCACHE_DIR` | Dockerfile.dev | ccache 位置 |
| `CCACHE_MAXSIZE` | Dockerfile.dev | 缓存容量上限（10G） |
