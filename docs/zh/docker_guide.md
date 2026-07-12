---
status: current
last_verified: 2026-07-09
verified_against: docker/docker-compose.yml + docker/Dockerfile.base + docker/Dockerfile.dev
translated_from: docs/docker_guide.md
translated_date: 2026-07-09
---

# Docker 指南

> Docker 化部署完整指南 — 构建、配置、运行

---

## 1. Docker 架构

```mermaid
graph TB
    subgraph REGISTRY["NVIDIA 容器注册中心"]
        BASE_IMG["nvcr.io/nvidia/isaac/ros<br/>aarch64-ros2_humble<br/>~26.7 GB"]
    end

    subgraph BUILD["构建流水线"]
        D1["Dockerfile.base"]
        D2["Dockerfile.dev"]
        IMG1["ros2_framework:base<br/>+系统依赖 + ML 库"]
        IMG2["ros2_framework:dev<br/>+调试工具 + ccache"]
    end

    subgraph COMPOSE["docker-compose.yml (10 个 profile)"]
        direction TB
        P_DEV["profile: dev"]
        P_SLAM["profile: slam"]
        P_PERC["profile: perception"]
        P_MAP["profile: mapping"]
        P_NAV["profile: navigation"]
        P_DRV["profile: drivers"]
        P_DBG["profile: debug"]
        P_DATA["profile: data"]
        P_RESEARCH["profile: research"]
        P_ALL["profile: all"]
    end

    subgraph VOLUMES["挂载"]
        V_SRC["bind: ./ → /workspaces/ros2_framework<br/>(实时代码编辑)"]
        V_ISAAC["bind: isaac_ros-dev → /workspaces/isaac_ros-dev<br/>(只读)"]
        V_X11["bind: /tmp/.X11-unix<br/>(GUI 透传)"]
        V_DEV["bind: /dev<br/>(传感器访问)"]
        V_CCACHE["volume: ccache<br/>(构建缓存)"]
        V_BASH["volume: bash_history<br/>(历史记录持久化)"]
    end

    REGISTRY --> D1
    D1 --> IMG1
    IMG1 --> D2
    D2 --> IMG2
    IMG2 --> COMPOSE
    COMPOSE --> VOLUMES
```

## 2. 镜像分层

### Dockerfile.base

```
FROM nvcr.io/nvidia/isaac/ros:aarch64-ros2_humble (Isaac ROS 3.2)

+ 系统依赖: build-essential, cmake, git-lfs, ccache
+ 数学库: libceres-dev, libgoogle-glog-dev, libeigen3-dev, nlohmann-json3
+ Python: numpy, scipy, opencv, jupyter, colcon, rosdep
+ 非 root 用户: jetson (UID=1000)
+ 环境变量: ROS_DOMAIN_ID=99, RMW=rmw_fastrtps_cpp
```

### Dockerfile.dev

```
FROM ros2_framework:base

+ 调试工具: gdb-multiarch, clang-tidy, valgrind, asan
+ ROS 工具: ros2bag, ros2trace, tracetools
+ Python: pytest, black, pre-commit, tensorboard
+ ccache: 10GB, 封装 C/C++/CUDA 编译器
+ 入口点: /entrypoint.sh (source ROS2 + Isaac ROS + framework overlay)
```

## 3. docker-compose 服务

| 服务 | Profile | 容器名称 | 用途 |
|---------|---------|----------------|---------|
| `robot-shell` | dev, all | `ros2_framework_shell` | 交互式开发 Shell |
| `visual-slam` | slam, perception, all | `ros2_visual_slam` | Isaac ROS Visual SLAM 节点 |
| `nvblox` | mapping, perception, all | `ros2_nvblox` | Nvblox 3D 重建 |
| `nav2` | navigation, all | `ros2_nav2` | Nav2 导航栈 |
| `sensors` | drivers, perception, all | `ros2_sensors` | 相机/传感器驱动 |
| `rviz` | debug, all | `ros2_rviz` | RViz2 可视化 |
| `recorder` | data, all | `ros2_recorder` | ROS2 bag 录制 |
| `jupyter` | dev, research | `ros2_jupyter` | Jupyter Lab (端口 8888) |

## 4. 服务 Profile 矩阵

```mermaid
graph LR
    subgraph "Profile: dev"
        SHELL["robot-shell"]
        JUP["jupyter"]
    end

    subgraph "Profile: perception"
        SLAM_P["visual-slam"]
        NV_P["nvblox"]
        SEN_P["sensors"]
    end

    subgraph "Profile: navigation"
        NAV_P["nav2"]
    end

    subgraph "Profile: all"
        ALL["全部 8 个服务"]
    end

    dev -->|"make up"| SHELL
    perception -->|"--profile perception"| SLAM_P
    navigation -->|"--profile navigation"| NAV_P
    all -->|"--profile all"| ALL
```

## 5. 构建命令

```bash
# 构建 base 镜像 (Orin 上约 10 分钟)
docker build -f docker/Dockerfile.base -t ros2_framework:base .

# 构建 dev 镜像
docker build -f docker/Dockerfile.dev -t ros2_framework:dev .

# 或使用 make
make image-base
make image-dev
```

## 6. 运行命令

```bash
# 启动开发 Shell (最常用)
make up && make shell

# 启动特定 profile
docker compose -f docker/docker-compose.yml --profile slam up
docker compose -f docker/docker-compose.yml --profile perception up
docker compose -f docker/docker-compose.yml --profile navigation up

# 启动全部服务
docker compose -f docker/docker-compose.yml --profile all up

# 在运行中的容器内执行命令
docker compose -f docker/docker-compose.yml exec robot-shell \
  ros2 launch system system_bringup.launch.py

# 停止全部服务
make down
```

## 7. 卷策略

| 路径 (Host) | 路径 (Container) | 模式 | 用途 |
|-------------|-----------------|------|---------|
| `./` | `/workspaces/ros2_framework` | bind (rw) | 实时代码 — 在 Host 编辑, 在容器内构建 |
| `~/workspaces/isaac_ros-dev` | `/workspaces/isaac_ros-dev` | bind (ro) | Isaac ROS 预构建工作空间 |
| `/tmp/.X11-unix` | `/tmp/.X11-unix` | bind (rw) | X11 用于 RViz, rqt |
| `~/.Xauthority` | `/home/jetson/.Xauthority` | bind (ro) | X11 认证 |
| `/dev` | `/dev` | bind (rw) | 相机, 传感器 (由 HOST 使用, 为保持一致性而挂载) |
| `ros2_framework_ccache` | `/workspaces/ros2_framework/.ccache` | volume | 持久化构建缓存 |
| `ros2_framework_bash_history` | `/home/jetson/.bash_history` | volume | 持久化 Shell 历史 |

## 8. DDS 配置

Fast-DDS 配置文件位于: [config/environment/fastdds.xml](../config/environment/fastdds.xml)

**Docker 关键设置**:
- SHM 传输: **已禁用** (Docker 容器不共享 `/dev/shm`)
- UDP 传输: **已启用** (通过 host 网络跨容器工作)
- `ROS_DOMAIN_ID=99` (默认值, 可通过 `.env` 覆盖)

**多机器人设置**: 为每台机器人分配唯一的 `ROS_DOMAIN_ID`:

```bash
# 机器人 0
ROS_DOMAIN_ID=99 docker compose -f docker/docker-compose.yml --profile all up

# 机器人 1 (不同终端/主机)
ROS_DOMAIN_ID=100 docker compose -f docker/docker-compose.yml --profile all up
```

## 9. GPU 访问

```yaml
# docker-compose.yml
deploy:
  resources:
    reservations:
      devices:
        - driver: nvidia
          count: all
          capabilities: [gpu, compute, utility]
```

在容器内验证 GPU:
```bash
make gpu-info
# 或
docker compose exec robot-shell nvidia-smi
```

## 10. 环境变量

| 变量 | 默认值 | 描述 |
|----------|---------|-------------|
| `ROS_DOMAIN_ID` | 99 | DDS 分区 ID |
| `RMW_IMPLEMENTATION` | `rmw_fastrtps_cpp` | DDS 中间件 |
| `FASTRTPS_DEFAULT_PROFILES_FILE` | (参见配置) | Fast-DDS XML 路径 |
| `DISPLAY` | :0 | GUI 的 X11 显示 |
| `RCUTILS_COLORIZED_OUTPUT` | 1 | 彩色控制台输出 |
| `NVIDIA_VISIBLE_DEVICES` | all | GPU 可见性 |
| `NVIDIA_DRIVER_CAPABILITIES` | all | GPU 能力 |

## 11. 容器入口点流程

```mermaid
sequenceDiagram
    participant D as docker compose up
    participant E as /entrypoint.sh
    participant R as ROS2 环境

    D->>E: 启动容器
    E->>E: source /opt/ros/humble/setup.bash
    E->>E: source /workspaces/isaac_ros-dev/install/setup.bash (如果存在)
    E->>E: source /workspaces/ros2_framework/install/setup.bash (如果存在)
    E->>E: export ROS_DOMAIN_ID=99
    E->>E: export RMW_IMPLEMENTATION=rmw_fastrtps_cpp
    E->>R: nvidia-smi (GPU 检查)
    E->>D: exec "$@" (运行容器命令)
```

## 12. Docker Compose 服务命令

> **注意**: docker-compose 的 `visual-slam` 和 `nvblox` 服务使用简化的启动命令用于 docker-compose 编排。手动启动时，请使用 [navigation/startup_guide.md](navigation/startup_guide.md) 中记录的带有正确包名的标准 `ros2 launch` 命令。
