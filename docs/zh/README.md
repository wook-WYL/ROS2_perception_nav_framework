# ROS2 + Isaac ROS 科研机器人框架 — 中文文档索引

[![Platform](https://img.shields.io/badge/平台-Jetson%20Orin%20NX-green)](https://www.nvidia.com/en-us/autonomous-machines/embedded-systems/jetson-orin/)
[![ROS2](https://img.shields.io/badge/ROS2-Humble-orange)](https://docs.ros.org/en/humble/)
[![Isaac ROS](https://img.shields.io/badge/Isaac_ROS-3.2-blue)](https://nvidia-isaac-ros.github.io/)
[![Docker](https://img.shields.io/badge/Docker-✓-2496ED)](https://docs.docker.com/)
[![CUDA](https://img.shields.io/badge/CUDA-12.6-76B900)](https://developer.nvidia.com/cuda-toolkit)

基于 **ROS2 Humble** + **NVIDIA Isaac ROS** 构建的模块化、GPU 加速、
面向科研的机器人感知导航系统框架，运行平台为 **Jetson Orin NX**。

## 系统架构

```mermaid
graph TB
    subgraph HOST["Jetson Orin NX — Ubuntu 22.04"]
        subgraph DC["Docker Compose（host 网络模式）"]
            SHELL["robot-shell<br/>开发环境"]
            SLAM["visual-slam<br/>Isaac ROS VSLAM"]
            NVBLOX["nvblox<br/>3D 重建"]
            NAV["nav2<br/>导航栈"]
            SENSOR["sensors<br/>RealSense 驱动"]
            RVIZ["rviz<br/>可视化"]
        end
    end

    subgraph HARDWARE["硬件传感器"]
        RS["Intel RealSense D435/D455"]
    end

    RS -->|USB3| SENSOR
    SENSOR -->|"/camera/*"| SLAM
    SLAM -->|"/tf + /odom"| NVBLOX
    SLAM -->|"/tf"| NAV
    NVBLOX -->|"/nvblox_node/map_slice"| NAV
    NAV -->|"/cmd_vel"| CONTROL["robot_controller<br/>电机指令"]
    RVIZ -->|订阅所有| SLAM
    RVIZ -->|订阅所有| NVBLOX
    RVIZ -->|订阅所有| NAV
```

## 快速开始

```bash
# 1. 一次性初始化
bash scripts/setup_workspace.sh
source ~/.bashrc

# 2. 启动开发环境
ros2-up                       # 启动容器
ros2-framework                # 进入容器 Shell
ros2-build                    # 编译所有包

# 3. 启动系统
ros2 launch system system_bringup.launch.py
```

## 文档索引

| 中文文档 | 英文原版 | 内容 |
|---|---|---|
| [README.md](README.md) | [../README.md](../README.md) | 文档索引与架构概览 |
| [system_overview.md](system_overview.md) | [../system_overview.md](../system_overview.md) | 系统架构、模块详解、数据流 |
| [docker_guide.md](docker_guide.md) | [../docker_guide.md](../docker_guide.md) | Docker 构建、Compose 配置、DDS 设置 |
| [workspace_guide.md](workspace_guide.md) | [../workspace_guide.md](../workspace_guide.md) | 目录布局、命名规范、扩展方法 |
| [package_tree.md](package_tree.md) | [../package_tree.md](../package_tree.md) | 包列表、依赖关系、耦合分析 |
| [launch_tree.md](launch_tree.md) | [../launch_tree.md](../launch_tree.md) | 启动层级、时序、条件开关 |
| [topic_flow.md](topic_flow.md) | [../topic_flow.md](../topic_flow.md) | Topic 发布链、QoS 配置、消息类型 |
| [tf_tree.md](tf_tree.md) | [../tf_tree.md](../tf_tree.md) | 坐标变换树（REP-105 合规） |
| [build_and_run.md](build_and_run.md) | [../build_and_run.md](../build_and_run.md) | 编译、启动、测试、录制完整手册 |
| [dependency.md](dependency.md) | [../dependency.md](../dependency.md) | 系统/ROS2/Isaac ROS/Nav2 依赖链 |
| [troubleshooting.md](troubleshooting.md) | [../troubleshooting.md](../troubleshooting.md) | 常见问题、调试命令、性能调优 |
| [github_workflow.md](github_workflow.md) | — | GitHub 版本管理完整操作流程 |

## 平台要求

| 组件 | 版本 |
|---|---|
| Ubuntu | 22.04 (arm64) |
| ROS2 | Humble |
| CUDA | 12.6 |
| Docker | 24+ |
| JetPack | 6.0+ |
| Python | 3.10 |

## 许可

MIT — 科研用途。
