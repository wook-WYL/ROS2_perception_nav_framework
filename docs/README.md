# ROS2 + Isaac ROS Research Robot Framework

[![Platform](https://img.shields.io/badge/platform-Jetson%20Orin%20NX-green)](https://www.nvidia.com/en-us/autonomous-machines/embedded-systems/jetson-orin/)
[![ROS2](https://img.shields.io/badge/ROS2-Humble-orange)](https://docs.ros.org/en/humble/)
[![Isaac ROS](https://img.shields.io/badge/Isaac_ROS-3.2-blue)](https://nvidia-isaac-ros.github.io/)
[![Docker](https://img.shields.io/badge/Docker-✓-2496ED)](https://docs.docker.com/)
[![CUDA](https://img.shields.io/badge/CUDA-12.6-76B900)](https://developer.nvidia.com/cuda-toolkit)

A modular, GPU-accelerated, research-oriented robot perception and navigation
framework built on **ROS2 Humble** + **NVIDIA Isaac ROS**, targeting the
**Jetson Orin NX** platform.

## Architecture Overview

```mermaid
graph TB
    subgraph HOST["Jetson Orin NX — Ubuntu 22.04"]
        subgraph DC["Docker Compose (host network)"]
            SHELL["robot-shell<br/>Dev Environment"]
            SLAM["visual-slam<br/>Isaac ROS VSLAM"]
            NVBLOX["nvblox<br/>3D Reconstruction"]
            NAV["nav2<br/>Navigation Stack"]
            SENSOR["sensors<br/>RealSense Drivers"]
            RVIZ["rviz<br/>Visualization"]
        end
    end

    subgraph HARDWARE["Hardware Sensors"]
        RS["Intel RealSense<br/>D435/D455"]
    end

    RS -->|USB3| SENSOR
    SENSOR -->|"/camera/*"| SLAM
    SLAM -->|"/tf + /odom"| NVBLOX
    SLAM -->|"/tf"| NAV
    NVBLOX -->|"/nvblox_node/map_slice"| NAV
    NAV -->|"/cmd_vel"| CONTROL["robot_controller<br/>Motor Commands"]
    RVIZ -->|subscribe all| SLAM
    RVIZ -->|subscribe all| NVBLOX
    RVIZ -->|subscribe all| NAV
```

## Quick Start

```bash
# 1. One-time setup
bash scripts/setup_workspace.sh
source ~/.bashrc

# 2. Start development
ros2-up                       # Start container
ros2-framework                # Enter shell
ros2-build                    # Build all packages

# 3. Launch system
ros2 launch system system_bringup.launch.py
```

## Key Features

| Module | Technology | GPU Accelerated | Description |
|---|---|---|---|
| Visual SLAM | Isaac ROS Visual SLAM | Yes | Stereo VIO + loop closure |
| 3D Mapping | Nvblox | Yes | TSDF/ESDF reconstruction |
| Navigation | Nav2 + MPPI Controller | No | Path planning + control |
| Sensing | RealSense ROS2 | No | RGB-D stereo + IMU |
| Monitoring | Custom | No | GPU/CPU/temp health |

See [System Overview](system_overview.md) for the complete architecture.

## Documentation Index

| Document | Description |
|---|---|
| [system_overview.md](system_overview.md) | Architecture, modules, data flow |
| [docker_guide.md](docker_guide.md) | Docker build, compose profiles, DDS setup |
| [workspace_guide.md](workspace_guide.md) | Directory layout, naming conventions |
| [package_tree.md](package_tree.md) | Package list, dependencies, coupling analysis |
| [launch_tree.md](launch_tree.md) | Launch hierarchy, startup order, conditional flags |
| [topic_flow.md](topic_flow.md) | Topic publishing chains, QoS profiles |
| [tf_tree.md](tf_tree.md) | Coordinate frame tree (REP-105) |
| [build_and_run.md](build_and_run.md) | Build commands, make targets, run modes |
| [dependency.md](dependency.md) | ROS2 deps, system deps, external repos |
| [troubleshooting.md](troubleshooting.md) | Common issues, debug commands, FAQ |
| [github_workflow.md](zh/github_workflow.md) | GitHub version management: branches, PR, release, CI/CD (中文) |

## 中文文档 (Chinese)

Full Chinese translations available in [docs/zh/](zh/):

| Document | Content |
|---|---|
| [zh/README.md](zh/README.md) | 文档索引与架构概览 |
| [zh/system_overview.md](zh/system_overview.md) | 系统架构、模块详解、数据流 |
| [zh/docker_guide.md](zh/docker_guide.md) | Docker 构建、Compose 配置、DDS 设置 |
| [zh/workspace_guide.md](zh/workspace_guide.md) | 目录布局、命名规范、扩展方法 |
| [zh/package_tree.md](zh/package_tree.md) | 包列表、依赖关系、耦合分析 |
| [zh/launch_tree.md](zh/launch_tree.md) | 启动层级、时序、条件开关 |
| [zh/topic_flow.md](zh/topic_flow.md) | Topic 发布链、QoS 配置、消息类型 |
| [zh/tf_tree.md](zh/tf_tree.md) | 坐标变换树（REP-105 合规） |
| [zh/build_and_run.md](zh/build_and_run.md) | 编译、启动、测试、录制完整手册 |
| [zh/dependency.md](zh/dependency.md) | 系统/ROS2/Isaac ROS/Nav2 依赖链 |
| [zh/troubleshooting.md](zh/troubleshooting.md) | 常见问题、调试命令、性能调优 |
| [zh/github_workflow.md](zh/github_workflow.md) | GitHub 版本管理完整操作流程 |

## Project Structure

```
ros2_perception_nav_framework/
├── config/          # Global parameter files
├── docker/          # Dockerfiles, compose, DDS config
├── launch/          # Top-level orchestrators (system/perception/nav/drivers/debug)
├── scripts/         # Setup, build, utility scripts
├── src/
│   ├── interfaces/  # Custom .msg/.srv/.action
│   ├── perception/  # Visual SLAM, Nvblox, object detection
│   ├── navigation/  # Nav2 bringup, path planning
│   ├── control/     # Robot motion controller
│   ├── drivers/     # Camera, IMU, LiDAR drivers
│   ├── tools/       # System monitor, data recorder
│   └── simulation/  # Isaac Sim bridge (future)
├── docs/            # Documentation
├── data/            # Runtime data (bags, maps, logs)
├── notebooks/       # Jupyter research notebooks
├── .devcontainer/   # VSCode DevContainer
├── .vscode/         # VSCode tasks, launch, settings
├── Makefile         # 30+ convenience targets
└── .gitignore
```

## Platform Requirements

| Component | Version |
|---|---|
| Ubuntu | 22.04 (arm64) |
| ROS2 | Humble |
| CUDA | 12.6 |
| Docker | 24+ |
| JetPack | 6.0+ |
| Python | 3.10 |

## License

MIT — Research use. See LICENSE for details.
