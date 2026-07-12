---
status: outdated
last_verified: 2026-07-09
translated_from: docs/README.md
---

# ROS2 + Isaac ROS 科研机器人框架 — 中文文档索引

[![Platform](https://img.shields.io/badge/平台-Jetson%20Orin%20NX-green)](https://www.nvidia.com/en-us/autonomous-machines/embedded-systems/jetson-orin/)
[![ROS2](https://img.shields.io/badge/ROS2-Humble-orange)](https://docs.ros.org/en/humble/)
[![Isaac ROS](https://img.shields.io/badge/Isaac_ROS-3.2-blue)](https://nvidia-isaac-ros.github.io/)
[![Docker](https://img.shields.io/badge/Docker-✓-2496ED)](https://docs.docker.com/)
[![CUDA](https://img.shields.io/badge/CUDA-12.6-76B900)](https://developer.nvidia.com/cuda-toolkit)

> ⚠️ **翻译状态**: 本中文文档基于旧版英文文档翻译，待同步更新。英文原版已全面更新（2026-07-09）。
> 在重翻译完成前，请优先参考 [英文文档](../README.md)。

基于 **ROS2 Humble** + **NVIDIA Isaac ROS** 构建的模块化、GPU 加速、
面向科研的机器人感知导航系统框架，运行平台为 **Jetson Orin NX**。

## 系统架构

```
┌───────────────────────────────────────────────────────────┐
│               HOST (Jetson Orin NX)                        │
│  Orbbec Gemini 335L (USB 3.0)                             │
│    └── orbbec_camera_node ─── /camera/* topics             │
└───────────────────────┬───────────────────────────────────┘
                        │  DDS (host network, ROS_DOMAIN_ID=99)
┌───────────────────────┴───────────────────────────────────┐
│                 DOCKER (ros2_framework:dev)                 │
│    ├── visual_slam (Isaac ROS VSLAM) → /tf, /odom         │
│    ├── nvblox_mapping (3D 重建) → /map_slice               │
│    ├── costmap_bridge → /map (QoS 中继)                    │
│    ├── Nav2 Stack (MPPI + Smac) → /plan, /cmd_vel         │
│    └── robot_controller → 电机指令                         │
└───────────────────────────────────────────────────────────┘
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

# 3. 启动系统（容器内）
ros2 launch system system_bringup.launch.py
```

> **官方启动指南**: [英文版](../navigation/startup_guide.md)

## 核心文档索引

| 中文文档 | 英文原版 | 状态 |
|----------|---------|------|
| [README.md](README.md) | [../README.md](../README.md) | ⚠️ 待重翻译 |
| [system_overview.md](system_overview.md) | [../system_overview.md](../system_overview.md) | ⚠️ 待重翻译 |
| [docker_guide.md](docker_guide.md) | [../docker_guide.md](../docker_guide.md) | ⚠️ 待重翻译 |
| [workspace_guide.md](workspace_guide.md) | [../workspace_guide.md](../workspace_guide.md) | ⚠️ 待重翻译 |
| [package_tree.md](package_tree.md) | [../package_tree.md](../package_tree.md) | ⚠️ 待重翻译 |
| [launch_tree.md](launch_tree.md) | [../launch_tree.md](../launch_tree.md) | ⚠️ 待重翻译 |
| [topic_flow.md](topic_flow.md) | [../topic_flow.md](../topic_flow.md) | ⚠️ 待重翻译 |
| [tf_tree.md](tf_tree.md) | [../tf_tree.md](../tf_tree.md) | ⚠️ 待重翻译 |
| [build_and_run.md](build_and_run.md) | [../build_and_run.md](../build_and_run.md) | ⚠️ 待重翻译 |
| [dependency.md](dependency.md) | [../dependency.md](../dependency.md) | ⚠️ 待重翻译 |
| [troubleshooting.md](troubleshooting.md) | [../troubleshooting.md](../troubleshooting.md) | ⚠️ 待重翻译 |
| [github_workflow.md](github_workflow.md) | — | ✅ 独立文档，有效 |

## 新增文档（英文，暂无中文版）

| 文档 | 用途 |
|------|------|
| [../GIT_WORKFLOW.md](../GIT_WORKFLOW.md) | Git 协作规范（3-5 人团队） |
| [../CONTRIBUTING.md](../CONTRIBUTING.md) | 贡献指南 |
| [../DOCUMENTATION_STANDARDS.md](../DOCUMENTATION_STANDARDS.md) | 文档编写规范 |
| [../STATUS.md](../STATUS.md) | 文档状态清单 |

## 平台要求

| 组件 | 版本 |
|------|------|
| 平台 | Jetson Orin NX (aarch64) |
| OS | Ubuntu 22.04 + JetPack 6.0+ |
| ROS2 | Humble |
| CUDA | 12.6 |
| Docker | 24+ |
| 相机 | **Orbbec Gemini 335L** (USB 3.0) |
| Python | 3.10 |

## 许可

MIT — 科研用途。
