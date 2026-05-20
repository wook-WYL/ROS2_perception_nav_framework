# ROS2 + Isaac ROS Research Robot Framework

[![Platform](https://img.shields.io/badge/platform-Jetson%20Orin%20NX-green)](https://www.nvidia.com/en-us/autonomous-machines/embedded-systems/jetson-orin/)
[![ROS2](https://img.shields.io/badge/ROS2-Humble-orange)](https://docs.ros.org/en/humble/)
[![Isaac ROS](https://img.shields.io/badge/Isaac_ROS-3.2-blue)](https://nvidia-isaac-ros.github.io/)
[![Docker](https://img.shields.io/badge/Docker-✓-2496ED)](https://docs.docker.com/)
[![CUDA](https://img.shields.io/badge/CUDA-12.6-76B900)](https://developer.nvidia.com/cuda-toolbox)

A modular, GPU-accelerated, research-oriented robot perception and navigation
framework built on **ROS2 Humble** + **NVIDIA Isaac ROS**, targeting the
**Jetson Orin NX** platform (aarch64).

## Quick Start

```bash
git clone <repo-url> && cd ros2_perception_nav_framework
bash scripts/setup_workspace.sh
source ~/.bashrc
ros2-up && ros2-framework && ros2-build
```

## System Architecture

```
Hardware Sensors → Docker Containers (host network) → ROS2 Nodes
                                                         ├── drivers (RealSense)
                                                         ├── perception (VSLAM + Nvblox)
                                                         ├── navigation (Nav2)
                                                         ├── control (motor)
                                                         └── tools (monitor, recorder)
```

## Modules

| Module | Technology | GPU | Description |
|---|---|---|---|
| Visual SLAM | Isaac ROS Visual SLAM | Yes | Stereo VIO + loop closure |
| 3D Mapping | Nvblox | Yes | TSDF/ESDF reconstruction |
| Navigation | Nav2 (MPPI Controller) | No | Path planning + control |
| Sensing | RealSense ROS2 | No | RGB-D stereo + IMU |

## Full Documentation

See the [docs/](docs/) directory:

| Document | Content |
|---|---|
| [docs/README.md](docs/README.md) | Documentation index & architecture overview |
| [docs/system_overview.md](docs/system_overview.md) | Architecture, modules, data flow (Mermaid diagrams) |
| [docs/docker_guide.md](docs/docker_guide.md) | Docker build, compose profiles, DDS config |
| [docs/workspace_guide.md](docs/workspace_guide.md) | Directory layout, naming conventions, how to extend |
| [docs/package_tree.md](docs/package_tree.md) | Package list, dependency graph, coupling analysis |
| [docs/launch_tree.md](docs/launch_tree.md) | Launch hierarchy, startup timing, conditional flags |
| [docs/topic_flow.md](docs/topic_flow.md) | Topic publishing chains, QoS profiles, message types |
| [docs/tf_tree.md](docs/tf_tree.md) | TF coordinate frame tree (REP-105 compliant) |
| [docs/build_and_run.md](docs/build_and_run.md) | Build commands, make targets, test, record, deploy |
| [docs/dependency.md](docs/dependency.md) | System/ROS2/Isaac ROS/Nav2 dependency map |
| [docs/troubleshooting.md](docs/troubleshooting.md) | Common issues, debug commands, performance tuning |

## Requirements

- Jetson Orin NX (aarch64), JetPack 6.0+, CUDA 12.6
- Docker 24+, nvidia-docker2
- ROS2 Humble (inside container)
- Intel RealSense D435/D455

## License

MIT — Research use.
