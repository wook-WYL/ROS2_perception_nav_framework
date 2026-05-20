# Nvblox 建图 — 中文说明文档

## 概述

本文档集涵盖 Nvblox 与 Gemini 335L + Isaac ROS Visual SLAM 的完整建图链路。

## 文档索引

| 文档 | 内容 |
|------|------|
| [nvblox_setup_zh.md](nvblox_setup_zh.md) | Nvblox 安装与快速启动指南 |
| [mapping_pipeline_zh.md](mapping_pipeline_zh.md) | 建图管线架构与数据流 |
| [mapping_topics_zh.md](mapping_topics_zh.md) | 话题完整参考 |
| [mapping_tf_zh.md](mapping_tf_zh.md) | TF 坐标树参考 |
| [mapping_debug_zh.md](mapping_debug_zh.md) | 调试与故障排查 |
| [mapping_performance_zh.md](mapping_performance_zh.md) | 性能分析与参数调优 |

## 快速开始

### 1. 启动相机（宿主机）
```bash
export ROS_DOMAIN_ID=30
source /opt/ros/humble/setup.bash
source install/setup.bash

ros2 launch camera_driver camera.launch.py \
    enable_point_cloud:=false \
    enable_colored_point_cloud:=false \
    log_level:=none
```

### 2. 启动建图管线（Docker）
```bash
export ROS_DOMAIN_ID=30
./scripts/run_mapping_docker.sh
```

### 3. 可视化
```bash
rviz2 -d config/rviz/nvblox.rviz
```

## 系统架构

```
宿主机 (Jetson Orin NX)               Docker (isaac_ros_dev-aarch64)
┌──────────────────────┐              ┌─────────────────────────────┐
│ Gemini 335L          │   DDS/ROS2   │ Isaac ROS Visual SLAM       │
│ ├─ 红外立体 (848x480) │──────────────→│ ├─ cuVSLAM 12.6 (GPU)       │
│ ├─ 深度图 (848x480)   │              │ │  └─ /tf (map→odom→base)   │
│ ├─ 彩色图 (1280x720)  │  domain 30   │ │                           │
│ ├─ IMU (200Hz)       │              │ Nvblox (GPU)                │
│ └─ TF: camera 各帧   │              │ ├─ TSDF 层 (5cm 体素)       │
└──────────────────────┘              │ ├─ ESDF 2D 切片             │
                                      │ ├─ 占用栅格地图             │
                                      │ └─ 3D Mesh                  │
                                      └─────────────────────────────┘
```

## 已验证的软件版本

| 组件 | 版本 |
|------|------|
| isaac_ros_nvblox | 3.2.5 |
| nvblox_ros | 3.2.5 |
| isaac_ros_visual_slam | 12.6 (cuVSLAM) |
| ROS2 | Humble |
| JetPack | 6.0 (L4T r36.4) |

## 已验证的功能

- [x] Nvblox GPU 加速启动
- [x] TSDF 体素层生成
- [x] ESDF 距离场生成
- [x] 占用栅格地图生成
- [x] TF 树完整性 (map→odom→base_link→camera_link)
- [x] VSLAM + Nvblox 共存同一容器
- [x] 深度图订阅与积分
- [x] RViz 可视化

## 下一步：Nav2 导航

当前建图阶段已完成。距离 Nav2 自主导航还需要：

1. **代价地图桥接** — 将 `/nvblox_node/static_occupancy_grid` 接入 Nav2 全局代价地图
2. **局部代价地图** — 从 ESDF 生成 2D 激光扫描或直接使用距离切片
3. **Nav2 配置** — 规划器、控制器、行为树配置
4. **机器人控制** — `cmd_vel` → 电机控制链路
