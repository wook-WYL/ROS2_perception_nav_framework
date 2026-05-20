# Docker 指南

> Docker 化部署完整指南 — 构建、配置、运行

---

## 1. Docker 架构

```mermaid
graph TB
    subgraph REGISTRY["NVIDIA 容器仓库"]
        BASE_IMG["nvcr.io/nvidia/isaac/ros<br/>aarch64-ros2_humble<br/>~26.7 GB"]
    end

    subgraph BUILD["构建流水线"]
        D1["Dockerfile.base"]
        D2["Dockerfile.dev"]
        IMG1["ros2_framework:base<br/>~27.3 GB"]
        IMG2["ros2_framework:dev<br/>+调试工具、ccache"]
    end

    subgraph COMPOSE["docker-compose.yml（7 个 Profile）"]
        direction TB
        P_DEV["profile: dev"]
        P_SLAM["profile: slam"]
        P_PERC["profile: perception"]
        P_MAP["profile: mapping"]
        P_NAV["profile: navigation"]
        P_DRV["profile: drivers"]
        P_ALL["profile: all"]
    end

    subgraph VOLUMES["挂载"]
        V_SRC["bind: ./ → /workspaces/ros2_framework<br/>（代码热编辑）"]
        V_ISAAC["bind: isaac_ros-dev → /workspaces/isaac_ros-dev<br/>（只读）"]
        V_X11["bind: /tmp/.X11-unix<br/>（GUI 透传）"]
        V_DEV["bind: /dev<br/>（传感器访问）"]
        V_CCACHE["volume: ccache<br/>（编译缓存）"]
        V_BASH["volume: bash_history<br/>（命令历史持久化）"]
    end

    REGISTRY --> D1
    D1 --> IMG1
    IMG1 --> D2
    D2 --> IMG2
    IMG2 --> COMPOSE
    COMPOSE --> VOLUMES
```

## 2. 镜像层级

### Dockerfile.base

```
FROM nvcr.io/nvidia/isaac/ros:aarch64-ros2_humble (Isaac ROS 3.2)

+ 系统依赖: build-essential、cmake、git-lfs、ccache
+ 数学库: libceres-dev、libgoogle-glog-dev、libeigen3-dev、nlohmann-json3
+ Python: numpy、scipy、opencv、jupyter、colcon、rosdep、vcstool
+ 非 root 用户: jetson (UID=1000)
+ 环境变量: ROS_DOMAIN_ID=99, RMW=rmw_fastrtps_cpp
```

### Dockerfile.dev

```
FROM ros2_framework:base

+ 调试工具: gdb-multiarch、clang-tidy、valgrind、asan
+ ROS 工具: ros2bag、ros2trace、tracetools
+ Python: pytest、black、pre-commit、tensorboard
+ ccache: 10GB，C/C++/CUDA 编译器加速包装器
+ 入口: /entrypoint.sh（自动 source ROS2 + Isaac ROS + Framework overlay）
```

## 3. docker-compose 服务

| 服务 | Profile | 容器名 | 用途 |
|---|---|---|---|
| `robot-shell` | dev, all | `ros2_framework_shell` | 交互式开发 Shell |
| `visual-slam` | slam, perception, all | `ros2_visual_slam` | Isaac ROS 视觉 SLAM 节点 |
| `nvblox` | mapping, perception, all | `ros2_nvblox` | Nvblox 3D 重建 |
| `nav2` | navigation, all | `ros2_nav2` | Nav2 导航栈 |
| `sensors` | drivers, perception, all | `ros2_sensors` | 相机/传感器驱动 |
| `rviz` | debug, all | `ros2_rviz` | RViz2 可视化 |
| `recorder` | data, all | `ros2_recorder` | ROS2 bag 录制 |
| `jupyter` | dev, research | `ros2_jupyter` | Jupyter Lab（端口 8888） |

## 4. Profile 组合矩阵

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
        ALL["所有 8 个服务"]
    end

    dev -->|"make up"| SHELL
    perception -->|"--profile perception"| SLAM_P
    navigation -->|"--profile navigation"| NAV_P
    all -->|"--profile all"| ALL
```

## 5. 构建命令

```bash
# 构建基础镜像（Orin 上约 10 分钟）
docker build -f docker/Dockerfile.base -t ros2_framework:base .

# 构建开发镜像
docker build -f docker/Dockerfile.dev -t ros2_framework:dev .

# 或使用 make
make image-base
make image-dev
```

## 6. 运行命令

```bash
# 启动开发 Shell（最常用）
make up && make shell

# 启动特定模块
docker compose -f docker/docker-compose.yml --profile slam up
docker compose -f docker/docker-compose.yml --profile navigation up

# 启动全部
docker compose -f docker/docker-compose.yml --profile all up

# 在运行中的容器执行命令
docker compose -f docker/docker-compose.yml exec robot-shell \
  ros2 launch system system_bringup.launch.py

# 停止一切
make down
```

## 7. 挂载策略

| 路径（宿主机） | 路径（容器） | 模式 | 用途 |
|---|---|---|---|
| `./` | `/workspaces/ros2_framework` | bind (rw) | 实时代码 — 宿主机编辑，容器编译 |
| `~/workspaces/isaac_ros-dev` | `/workspaces/isaac_ros-dev` | bind (ro) | Isaac ROS 预编译工作空间 |
| `/tmp/.X11-unix` | `/tmp/.X11-unix` | bind (rw) | X11（RViz、rqt） |
| `~/.Xauthority` | `/home/jetson/.Xauthority` | bind (ro) | X11 认证 |
| `/dev` | `/dev` | bind (rw) | 相机、传感器设备 |
| `ros2_framework_ccache` | `.ccache` | volume | 持久化编译缓存 |
| `ros2_framework_bash_history` | `/home/jetson/.bash_history` | volume | 持久化命令历史 |

## 8. DDS 配置

Fast-DDS 配置文件位置: [config/environment/fastdds.xml](../config/environment/fastdds.xml)

**Docker 环境关键设置**:
- SHM 传输: **禁用**（Docker 容器不共享 `/dev/shm`）
- UDP 传输: **启用**（通过 host 网络跨容器通信）
- `ROS_DOMAIN_ID=99`（默认，可通过 `.env` 覆盖）

**多机器人配置**: 为每个机器人分配唯一 `ROS_DOMAIN_ID`:

```bash
# 机器人 0
ROS_DOMAIN_ID=99 docker compose -f docker/docker-compose.yml --profile all up

# 机器人 1（另一终端/主机）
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

容器内验证 GPU：
```bash
make gpu-info
# 或
docker compose exec robot-shell nvidia-smi
```

## 10. 环境变量

| 变量 | 默认值 | 说明 |
|---|---|---|
| `ROS_DOMAIN_ID` | 99 | DDS 分区 ID |
| `RMW_IMPLEMENTATION` | `rmw_fastrtps_cpp` | DDS 中间件 |
| `FASTRTPS_DEFAULT_PROFILES_FILE` | （见 config） | Fast-DDS XML 路径 |
| `DISPLAY` | :0 | X11 显示器 |
| `RCUTILS_COLORIZED_OUTPUT` | 1 | 彩色控制台输出 |
| `NVIDIA_VISIBLE_DEVICES` | all | GPU 可见性 |
| `NVIDIA_DRIVER_CAPABILITIES` | all | GPU 能力范围 |
