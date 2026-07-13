---
status: current
last_verified: 2026-07-09
verified_against: launch/system/system_bringup.launch.py + docs/navigation/startup_guide.md
---

# Documentation Index

> 科研机器人感知导航系统 — 完整文档索引

---

## Quick Navigation

| 我想... | 看这个 |
|---------|--------|
| 启动系统 | [navigation/startup_guide.md](navigation/startup_guide.md) ⭐ **官方权威指南** |
| 了解架构 | [system_overview.md](system_overview.md) |
| 搭建环境 | [build_and_run.md](build_and_run.md) |
| 配置 Docker | [docker_guide.md](docker_guide.md) |
| 调试问题 | [troubleshooting.md](troubleshooting.md) |
| 贡献代码 | [CONTRIBUTING.md](CONTRIBUTING.md) |
| Git 工作流 | [GIT_WORKFLOW.md](GIT_WORKFLOW.md) |
| 查看文档状态 | [STATUS.md](STATUS.md) |

---

## Architecture Overview

```
Orbbec Gemini 335L (HOST, USB 3.0)
  └── orbbec_camera_node ─── /camera/* topics
                                    │
                         DDS (host network, ROS_DOMAIN_ID=99)
                                    │
DOCKER (ros2_framework:dev)
  ├── Visual SLAM (GPU) ─────── /tf + /odom
  ├── Nvblox (GPU) ──────────── /nvblox_node/map_slice
  ├── Costmap Bridge ────────── /map
  ├── Nav2 Stack ─────────────── /plan + /cmd_vel
  └── Robot Controller ──────── motor commands
```

---

## Core Documentation

| Document | Status | Description |
|----------|--------|-------------|
| [STATUS.md](STATUS.md) | `current` | **文档状态清单** — 所有文档的状态、问题、操作建议 |
| [system_overview.md](system_overview.md) | `current` | 系统架构、模块详解、数据流 |
| [docker_guide.md](docker_guide.md) | `current` | Docker 构建、Compose 配置、DDS 设置 |
| [workspace_guide.md](workspace_guide.md) | `current` | 目录布局、命名规范、扩展方法 |
| [package_tree.md](package_tree.md) | `current` | 包列表、依赖关系、耦合分析 |
| [launch_tree.md](launch_tree.md) | `current` | 启动层级、时序、条件开关 |
| [topic_flow.md](topic_flow.md) | `current` | Topic 发布链、QoS 配置、消息类型 |
| [tf_tree.md](tf_tree.md) | `current` | 坐标变换树（REP-105 合规） |
| [build_and_run.md](build_and_run.md) | `current` | 编译、启动、测试、录制完整手册 |
| [dependency.md](dependency.md) | `current` | 系统/ROS2/Isaac ROS/Nav2 依赖链 |
| [troubleshooting.md](troubleshooting.md) | `current` | 常见问题、调试命令、性能调优 |

---

## 团队协作文档

| Document | Description |
|----------|-------------|
| [GIT_WORKFLOW.md](GIT_WORKFLOW.md) | Git 分支策略、Commit 规范、PR 流程（3–5 人团队） |
| [CONTRIBUTING.md](CONTRIBUTING.md) | 贡献指南 — 如何提交代码、文档和 PR |
| [DOCUMENTATION_STANDARDS.md](DOCUMENTATION_STANDARDS.md) | 文档编写规范 — 格式、命名、frontmatter |

---

## 模块文档

### Camera (`camera/`)

| Document | Description |
|----------|-------------|
| [camera_setup.md](camera/camera_setup.md) | Gemini 335L 硬件连接与驱动安装 |
| [camera_launch.md](camera/camera_launch.md) | Camera launch 参数与模式 |
| [camera_parameters.md](camera/camera_parameters.md) | Camera 参数详解 |
| [camera_topics.md](camera/camera_topics.md) | Camera 发布的 Topic 列表 |
| [camera_tf.md](camera/camera_tf.md) | Camera TF 帧配置 |
| [camera_debug.md](camera/camera_debug.md) | Camera 调试方法 |
| [camera_isaac_ros_compat.md](camera/camera_isaac_ros_compat.md) | Isaac ROS 兼容性说明 |

### SLAM (`slam/`)

| Document | Description |
|----------|-------------|
| [slam_setup.md](slam/slam_setup.md) | Visual SLAM 搭建指南 |
| [slam_debug.md](slam/slam_debug.md) | SLAM 调试方法（含立体视觉调试） |
| [slam_performance.md](slam/slam_performance.md) | SLAM 性能调优 |
| [slam_tf.md](slam/slam_tf.md) | SLAM TF 配置 |
| [slam_topics.md](slam/slam_topics.md) | SLAM Topic 列表 |

### Mapping (`mapping/`)

| Document | Description |
|----------|-------------|
| [mapping_pipeline.md](mapping/mapping_pipeline.md) | 建图管线（VSLAM + Nvblox） |
| [nvblox_setup.md](mapping/nvblox_setup.md) | Nvblox 搭建与配置 |
| [mapping_debug.md](mapping/mapping_debug.md) | 建图调试方法 |
| [mapping_performance.md](mapping/mapping_performance.md) | 建图性能分析 |
| [mapping_tf.md](mapping/mapping_tf.md) | 建图 TF 配置 |
| [mapping_topics.md](mapping/mapping_topics.md) | 建图 Topic 列表 |

### Navigation (`navigation/`) ⭐ 权威参考

| Document | Description |
|----------|-------------|
| [startup_guide.md](navigation/startup_guide.md) | **官方启动指南** — 唯一权威的启动流程 |
| [navigation_pipeline.md](navigation/navigation_pipeline.md) | 导航管线架构与数据流 |
| [nav2_setup.md](navigation/nav2_setup.md) | Nav2 配置详解 |
| [costmap_bridge.md](navigation/costmap_bridge.md) | Nvblox → Nav2 桥接器 |
| [navigation_debug.md](navigation/navigation_debug.md) | 导航调试方法 |
| [navigation_performance.md](navigation/navigation_performance.md) | 导航性能调优 |
| [navigation_tf.md](navigation/navigation_tf.md) | 导航 TF 要求 |

### Parameter Tuning (`tuning/`)

| Document | Description |
|----------|-------------|
| [tuning/README.md](tuning/README.md) | 参数调优索引与工作流 |
| [tuning/robot_tuning.md](tuning/robot_tuning.md) | 机器人参数 — 尺寸、速度限制、传感器位姿 |
| [tuning/camera_tuning.md](tuning/camera_tuning.md) | 相机参数 — 深度、IR、IMU、噪声过滤 |
| [tuning/vslam_tuning.md](tuning/vslam_tuning.md) | VSLAM 参数 — VIO、IMU 融合、定位灵敏度 |
| [tuning/nvblox_tuning.md](tuning/nvblox_tuning.md) | Nvblox 参数 — 体素、ESDF、GPU 内存 |
| [tuning/nav2_tuning.md](tuning/nav2_tuning.md) | Nav2 参数 — MPPI、Smac Planner、代价地图 |

### Stability Analysis (`stability/`)

| Document | Description |
|----------|-------------|
| [system_health_report.md](stability/system_health_report.md) | 系统健康报告 |
| [dds_analysis.md](stability/dds_analysis.md) | DDS 分析 |
| [docker_analysis.md](stability/docker_analysis.md) | Docker 分析 |
| [nav2_analysis.md](stability/nav2_analysis.md) | Nav2 分析 |
| [qos_analysis.md](stability/qos_analysis.md) | QoS 分析 |
| [resource_analysis.md](stability/resource_analysis.md) | 资源分析 |
| [tf_analysis.md](stability/tf_analysis.md) | TF 分析 |
| [long_term_test.md](stability/long_term_test.md) | 长期运行测试 |

---

## 中文文档 (Chinese)

完整中文翻译位于 `zh/` 子目录下：

| Document | Content |
|----------|---------|
| [zh/README.md](zh/README.md) | 文档索引与架构概览 |
| [zh/system_overview.md](zh/system_overview.md) | 系统架构 |
| [zh/docker_guide.md](zh/docker_guide.md) | Docker 指南 |
| [zh/workspace_guide.md](zh/workspace_guide.md) | 工作空间指南 |
| [zh/package_tree.md](zh/package_tree.md) | 包依赖分析 |
| [zh/launch_tree.md](zh/launch_tree.md) | 启动架构 |
| [zh/topic_flow.md](zh/topic_flow.md) | Topic 数据流 |
| [zh/tf_tree.md](zh/tf_tree.md) | TF 坐标树 |
| [zh/build_and_run.md](zh/build_and_run.md) | 编译运行手册 |
| [zh/dependency.md](zh/dependency.md) | 依赖关系 |
| [zh/troubleshooting.md](zh/troubleshooting.md) | 故障排查 |
| [zh/github_workflow.md](zh/github_workflow.md) | GitHub 版本管理 |

模块级中文文档在对应的 `slam/zh/`、`mapping/zh/`、`navigation/zh/` 子目录中。

---

## Project Structure

```
ros2_perception_nav_framework/
├── config/          # Global parameter files (nav2, nvblox, slam, camera, robot)
├── docker/          # Dockerfiles, compose, DDS config, entrypoint
├── launch/          # Top-level orchestrators (system/perception/navigation/drivers/debug)
├── scripts/         # Setup, build, utility scripts
├── src/
│   ├── interfaces/  # robot_msgs (custom .msg/.srv/.action)
│   ├── perception/  # visual_slam, nvblox_mapping
│   ├── navigation/  # nav2_bringup, costmap_bridge
│   ├── control/     # robot_controller
│   ├── drivers/     # camera_driver (Orbbec Gemini 335L)
│   └── tools/       # system_monitor, data_recorder
├── docs/            # Documentation
├── data/            # Runtime data (bags, maps, logs)
├── notebooks/       # Jupyter research notebooks
├── .devcontainer/   # VSCode DevContainer
├── Makefile         # 30+ convenience targets
└── .gitignore
```

## Platform Requirements

| Component | Version |
|-----------|---------|
| Platform | Jetson Orin NX (aarch64) |
| OS | Ubuntu 22.04 + JetPack 6.0+ |
| ROS2 | Humble |
| CUDA | 12.6 |
| Docker | 24+ (nvidia-docker2) |
| Camera | Orbbec Gemini 335L (USB 3.0) |
| Python | 3.10 |
