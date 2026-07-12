---
status: current
last_verified: 2026-07-09
verified_against: docker/docker-compose.yml + docker/Dockerfile.base + docker/Dockerfile.dev
---

# Docker Guide

> Docker 化部署完整指南 — 构建、配置、运行

---

## 1. Docker Architecture

```mermaid
graph TB
    subgraph REGISTRY["NVIDIA Container Registry"]
        BASE_IMG["nvcr.io/nvidia/isaac/ros<br/>aarch64-ros2_humble<br/>~26.7 GB"]
    end

    subgraph BUILD["Build Pipeline"]
        D1["Dockerfile.base"]
        D2["Dockerfile.dev"]
        IMG1["ros2_framework:base<br/>+system deps + ML libs"]
        IMG2["ros2_framework:dev<br/>+debug tools + ccache"]
    end

    subgraph COMPOSE["docker-compose.yml (10 profiles)"]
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

    subgraph VOLUMES["Mounts"]
        V_SRC["bind: ./ → /workspaces/ros2_framework<br/>(live code editing)"]
        V_ISAAC["bind: isaac_ros-dev → /workspaces/isaac_ros-dev<br/>(read-only)"]
        V_X11["bind: /tmp/.X11-unix<br/>(GUI passthrough)"]
        V_DEV["bind: /dev<br/>(sensor access)"]
        V_CCACHE["volume: ccache<br/>(build cache)"]
        V_BASH["volume: bash_history<br/>(history persistence)"]
    end

    REGISTRY --> D1
    D1 --> IMG1
    IMG1 --> D2
    D2 --> IMG2
    IMG2 --> COMPOSE
    COMPOSE --> VOLUMES
```

## 2. Docker 镜像

系统直接使用预构建的 `isaac_ros_dev-aarch64:latest` 镜像（~27.3GB），
其中包含了完整的 Isaac ROS 3.2 包（`isaac_ros_visual_slam`、`isaac_ros_nvblox`、`isaac_ros_nitros` 等）。

```bash
# 检查镜像是否存在
docker images | grep isaac_ros_dev-aarch64

# 预期输出:
# isaac_ros_dev-aarch64:latest   785ebb1dd813   27.3GB
```

> **注意**: 该镜像的默认工作目录为 `/workspaces/isaac_ros-dev`，进入容器后需
> `cd /workspaces/ros2_framework` 切换到项目目录。

## 3. docker-compose Services

| Service | Profile | Container Name | Purpose |
|---------|---------|----------------|---------|
| `robot-shell` | dev, all | `ros2_framework_shell` | Interactive development shell |
| `visual-slam` | slam, perception, all | `ros2_visual_slam` | Isaac ROS Visual SLAM node |
| `nvblox` | mapping, perception, all | `ros2_nvblox` | Nvblox 3D reconstruction |
| `nav2` | navigation, all | `ros2_nav2` | Nav2 navigation stack |
| `sensors` | drivers, perception, all | `ros2_sensors` | Camera/sensor drivers |
| `rviz` | debug, all | `ros2_rviz` | RViz2 visualization |
| `recorder` | data, all | `ros2_recorder` | ROS2 bag recording |
| `jupyter` | dev, research | `ros2_jupyter` | Jupyter Lab (port 8888) |

## 4. Service Profile Matrix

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
        ALL["All 8 services"]
    end

    dev -->|"make up"| SHELL
    perception -->|"--profile perception"| SLAM_P
    navigation -->|"--profile navigation"| NAV_P
    all -->|"--profile all"| ALL
```

## 3. Build Commands

本项目不需要额外构建 Docker 镜像。直接使用系统上已有的 `isaac_ros_dev-aarch64:latest` 镜像。

```bash
# 编译项目源码（在容器内）
cd /workspaces/ros2_framework
source /opt/ros/humble/setup.bash
colcon build --base-paths src --symlink-install

# 或者从 HOST 执行
make build-clean    # 清理 + 编译
make build          # 增量编译
```

## 6. Run Commands

```bash
# Start dev shell (most common)
make up && make shell

# Start specific profile
docker compose -f docker/docker-compose.yml --profile slam up
docker compose -f docker/docker-compose.yml --profile perception up
docker compose -f docker/docker-compose.yml --profile navigation up

# Start everything
docker compose -f docker/docker-compose.yml --profile all up

# Execute a command in running container
docker compose -f docker/docker-compose.yml exec robot-shell \
  ros2 launch system system_bringup.launch.py

# Stop everything
make down
```

## 7. Volume Strategy

| Path (Host) | Path (Container) | Mode | Purpose |
|-------------|-----------------|------|---------|
| `./` | `/workspaces/ros2_framework` | bind (rw) | Live code — edit on host, build in container |
| `~/workspaces/isaac_ros-dev` | `/workspaces/isaac_ros-dev` | bind (ro) | Isaac ROS prebuilt workspace |
| `/tmp/.X11-unix` | `/tmp/.X11-unix` | bind (rw) | X11 for RViz, rqt |
| `~/.Xauthority` | `/home/jetson/.Xauthority` | bind (ro) | X11 auth |
| `/dev` | `/dev` | bind (rw) | Camera, sensors (used by HOST, mounted for consistency) |
| `ros2_framework_ccache` | `/workspaces/ros2_framework/.ccache` | volume | Persistent build cache |
| `ros2_framework_bash_history` | `/home/jetson/.bash_history` | volume | Persistent shell history |

## 8. DDS Configuration

Fast-DDS config at: [config/environment/fastdds.xml](../config/environment/fastdds.xml)

**Key settings for Docker**:
- SHM transport: **disabled** (Docker containers don't share `/dev/shm`)
- UDP transport: **enabled** (works across containers via host networking)
- `ROS_DOMAIN_ID=99` (default, overridable via `.env`)

**Multi-robot setup**: Assign each robot a unique `ROS_DOMAIN_ID`:

```bash
# Robot 0
ROS_DOMAIN_ID=99 docker compose -f docker/docker-compose.yml --profile all up

# Robot 1 (different terminal/host)
ROS_DOMAIN_ID=100 docker compose -f docker/docker-compose.yml --profile all up
```

## 9. GPU Access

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

Verify GPU inside container:
```bash
make gpu-info
# or
docker compose exec robot-shell nvidia-smi
```

## 10. Environment Variables

| Variable | Default | Description |
|----------|---------|-------------|
| `ROS_DOMAIN_ID` | 99 | DDS partition ID |
| `RMW_IMPLEMENTATION` | `rmw_fastrtps_cpp` | DDS middleware |
| `FASTRTPS_DEFAULT_PROFILES_FILE` | (see config) | Fast-DDS XML path |
| `DISPLAY` | :0 | X11 display for GUI |
| `RCUTILS_COLORIZED_OUTPUT` | 1 | Colored console output |
| `NVIDIA_VISIBLE_DEVICES` | all | GPU visibility |
| `NVIDIA_DRIVER_CAPABILITIES` | all | GPU capabilities |

## 11. Container Entrypoint Flow

```mermaid
sequenceDiagram
    participant D as docker compose up
    participant E as /entrypoint.sh
    participant R as ROS2 Environment

    D->>E: Start container
    E->>E: source /opt/ros/humble/setup.bash
    E->>E: source /workspaces/isaac_ros-dev/install/setup.bash (if exists)
    E->>E: source /workspaces/ros2_framework/install/setup.bash (if exists)
    E->>E: export ROS_DOMAIN_ID=99
    E->>E: export RMW_IMPLEMENTATION=rmw_fastrtps_cpp
    E->>R: nvidia-smi (GPU check)
    E->>D: exec "$@" (run container command)
```

## 12. Docker Compose Service Commands

> **Note**: The docker-compose `visual-slam` and `nvblox` services use abbreviated launch commands for docker-compose orchestration. For manual launch, use the standard `ros2 launch` commands with the correct package names as documented in [navigation/startup_guide.md](navigation/startup_guide.md).
