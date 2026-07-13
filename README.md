# ROS2 + Isaac ROS Research Robot Framework

[![Platform](https://img.shields.io/badge/platform-Jetson%20Orin%20NX-green)](https://www.nvidia.com/en-us/autonomous-machines/embedded-systems/jetson-orin/)
[![ROS2](https://img.shields.io/badge/ROS2-Humble-orange)](https://docs.ros.org/en/humble/)
[![Isaac ROS](https://img.shields.io/badge/Isaac_ROS-3.2-blue)](https://nvidia-isaac-ros.github.io/)
[![Docker](https://img.shields.io/badge/Docker-✓-2496ED)](https://docs.docker.com/)
[![CUDA](https://img.shields.io/badge/CUDA-12.6-76B900)](https://developer.nvidia.com/cuda-toolkit)

A modular, GPU-accelerated, research-oriented robot perception and navigation
framework built on **ROS2 Humble** + **NVIDIA Isaac ROS**, targeting the
**Jetson Orin NX** platform (aarch64).

## System Architecture

```
┌───────────────────────────────────────────────────────────┐
│               HOST (Jetson Orin NX)                        │
│                                                           │
│  Orbbec Gemini 335L (USB 3.0)                             │
│    └── orbbec_camera_node ─── /camera/* topics             │
│                                                           │
│  static_transform_publisher: base_link → camera_link       │
└───────────────────────┬───────────────────────────────────┘
                        │  DDS (host network, ROS_DOMAIN_ID=99)
┌───────────────────────┴───────────────────────────────────┐
│           DOCKER (isaac_ros_dev-aarch64:latest)             │
│                                                           │
│  Container: robot-shell                                    │
│    ├── visual_slam (Isaac ROS VSLAM) → /tf, /odom         │
│    ├── nvblox_mapping (3D Reconstruction) → /map_slice     │
│    ├── costmap_bridge → /map (QoS relay)                   │
│    ├── Nav2 Stack (MPPI + Smac) → /plan, /cmd_vel         │
│    └── robot_controller → motor commands                   │
└───────────────────────────────────────────────────────────┘
```

## Quick Start

```bash
# 1. One-time setup (HOST)
bash scripts/setup_workspace.sh
source ~/.bashrc

# 2. Start container + build (HOST)
ros2-up                       # docker compose up -d robot-shell
make build-clean              # clean + colcon build

# 3. Enter container, source, launch (CONTAINER)
ros2-framework                # enter container shell
cd /workspaces/ros2_framework && source install/setup.bash
ros2 launch /workspaces/ros2_framework/launch/system/system_bringup.launch.py

# 4. Stop (HOST)
ros2-down                     # docker compose down
```

> **官方启动指南**: [docs/navigation/startup_guide.md](docs/navigation/startup_guide.md)

## Modules

| Module | Technology | GPU | Status | Description |
|--------|-----------|-----|--------|-------------|
| Camera Driver | Orbbec Gemini 335L | No | **Stable** | Stereo IR + Depth + RGB + IMU |
| Visual SLAM | Isaac ROS Visual SLAM | Yes | **Stable** | Stereo VIO + loop closure |
| 3D Mapping | Nvblox | Yes | **Stable** | TSDF/ESDF reconstruction |
| Costmap Bridge | Custom QoS bridge | No | **Stable** | Nvblox → Nav2 map relay |
| Navigation | Nav2 (MPPI Controller) | No | **Stable** | Path planning + obstacle avoidance |
| Control | robot_controller | No | **Stub** | cmd_vel → motor commands |
| Monitoring | system_monitor | No | **Stub** | GPU/CPU/temperature health |

## Documentation

See the [docs/](docs/) directory:

| Document | Description |
|----------|-------------|
| [docs/README.md](docs/README.md) | Documentation index & architecture overview |
| [docs/STATUS.md](docs/STATUS.md) | Document status inventory (current/outdated/deprecated) |
| [docs/GIT_WORKFLOW.md](docs/GIT_WORKFLOW.md) | Git workflow for 3–5 person team |
| [docs/CONTRIBUTING.md](docs/CONTRIBUTING.md) | Contribution guide for new developers |
| [docs/DOCUMENTATION_STANDARDS.md](docs/DOCUMENTATION_STANDARDS.md) | Documentation formatting and quality standards |
| [docs/navigation/startup_guide.md](docs/navigation/startup_guide.md) | **Official startup guide** (authoritative reference) |
| [docs/build_and_run.md](docs/build_and_run.md) | Build commands, launch flow, RViz setup, recording |
| [docs/system_overview.md](docs/system_overview.md) | Architecture, modules, data flow (Mermaid diagrams) |
| [docs/docker_guide.md](docs/docker_guide.md) | Docker build, compose profiles, DDS config |
| [docs/workspace_guide.md](docs/workspace_guide.md) | Directory layout, naming conventions, how to extend |
| [docs/package_tree.md](docs/package_tree.md) | Package list, dependency graph, coupling analysis |
| [docs/launch_tree.md](docs/launch_tree.md) | Launch hierarchy, startup timing, conditional flags |
| [docs/topic_flow.md](docs/topic_flow.md) | Topic publishing chains, QoS profiles, message types |
| [docs/tf_tree.md](docs/tf_tree.md) | TF coordinate frame tree (REP-105 compliant) |
| [docs/dependency.md](docs/dependency.md) | System/ROS2/Isaac ROS/Nav2 dependency map |
| [docs/troubleshooting.md](docs/troubleshooting.md) | Common issues, debug commands, performance tuning |
| [docs/GIT_WORKFLOW.md](docs/GIT_WORKFLOW.md) | Git workflow for team collaboration |
| [docs/CONTRIBUTING.md](docs/CONTRIBUTING.md) | Contribution guide for new developers |

### Parameter Tuning

| Document | Module | Config File |
|----------|--------|-------------|
| [docs/tuning/robot_tuning.md](docs/tuning/robot_tuning.md) | Robot dimensions & kinematics | `config/robot/robot_params.yaml` |
| [docs/tuning/camera_tuning.md](docs/tuning/camera_tuning.md) | Gemini 335L camera | `config/camera/gemini335l_params.yaml` |
| [docs/tuning/vslam_tuning.md](docs/tuning/vslam_tuning.md) | Visual SLAM | `src/perception/visual_slam/config/visual_slam_params.yaml` |
| [docs/tuning/nvblox_tuning.md](docs/tuning/nvblox_tuning.md) | Nvblox 3D mapping | `src/perception/nvblox/config/nvblox_base.yaml` |
| [docs/tuning/nav2_tuning.md](docs/tuning/nav2_tuning.md) | Nav2 navigation | `config/nav2/nav2_params.yaml` |

## Requirements

| Component | Version |
|-----------|---------|
| Platform | Jetson Orin NX (aarch64) |
| OS | Ubuntu 22.04 + JetPack 6.0+ |
| ROS2 | Humble |
| CUDA | 12.6 |
| Docker | 24+ (with nvidia-docker2) |
| Docker Image | `isaac_ros_dev-aarch64:latest` (~27.3GB, contains Isaac ROS 3.2) |
| Camera | Orbbec Gemini 335L (USB 3.0) |

## License

MIT — Research use.
