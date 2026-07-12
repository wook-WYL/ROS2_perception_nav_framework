---
status: current
last_verified: 2026-07-09
verified_against: launch/system/system_bringup.launch.py + launch/navigation/navigation_pipeline.launch.py
translated_from: docs/system_overview.md
translated_date: 2026-07-09
---

# 系统概览

> 科研机器人感知导航系统 — 完整架构文档

---

## 1. 系统架构

```mermaid
graph TB
    subgraph HARDWARE["🖥️ 硬件层"]
        JETSON["Jetson Orin NX<br/>2048 CUDA cores<br/>16GB RAM<br/>ARM aarch64"]
        GEMINI["Orbbec Gemini 335L<br/>立体 IR + 深度 + RGB + IMU"]
        MOTORS["电机驱动<br/>差速驱动"]
    end

    subgraph DOCKER["🐳 Docker 运行时"]
        subgraph CONTAINERS["服务容器"]
            direction LR
            C1["robot-shell<br/>开发入口"]
            C2["visual-slam<br/>VIO + 回环"]
            C3["nvblox<br/>TSDF/ESDF"]
            C4["nav2<br/>导航栈"]
            C5["rviz<br/>可视化"]
        end

        DDS["DDS 发现<br/>UDP / ROS_DOMAIN_ID=99"]
        HOSTNET["host 网络模式"]
    end

    subgraph ROS["🤖 ROS2 层"]
        DRIVERS["驱动层<br/>orbbec_camera (HOST)"]
        PERCEPTION["感知层<br/>visual_slam / nvblox_mapping"]
        NAVIGATION["导航层<br/>costmap_bridge + nav2_bringup"]
        CONTROL["控制层<br/>robot_controller"]
        TOOLS["工具层<br/>system_monitor / data_recorder"]
        INTERFACES["接口层<br/>robot_msgs"]
    end

    HARDWARE --> DOCKER
    DOCKER --> ROS
    INTERFACES -.-> DRIVERS
    INTERFACES -.-> PERCEPTION
    INTERFACES -.-> NAVIGATION
    INTERFACES -.-> CONTROL
    INTERFACES -.-> TOOLS
```

## 2. 模块说明

### 2.1 相机驱动 (HOST — `src/drivers/camera_driver/`)

| 属性 | 值 |
|----------|-------|
| 相机 | **Orbbec Gemini 335L** |
| 接口 | USB 3.0 Type-C |
| 驱动 | `orbbec_camera_node` (运行在 **HOST** 上, 不在 Docker 中) |
| 分辨率 | IR: 848×480 @ 30fps, Depth: 640×400 @ 30fps |

**发布的 Topic**:
- `/camera/left_ir/image_raw` + `/camera/left_ir/camera_info` — VSLAM 左目输入
- `/camera/right_ir/image_raw` + `/camera/right_ir/camera_info` — VSLAM 右目输入
- `/camera/depth/image_raw` + `/camera/depth/camera_info` — Nvblox 深度输入
- `/camera/depth/points` — Nav2 local costmap 点云输入
- `/camera/color/image_raw` — 彩色图像 (可选)
- `/camera/accel/sample` — IMU 加速度计
- TF: `base_link` → `camera_link` (static, x=0.15, z=0.35)

### 2.2 感知层 (`src/perception/`) — Docker

| 包 | 状态 | GPU | 描述 |
|---------|--------|-----|-------------|
| `visual_slam` | **稳定** | 是 | Isaac ROS Visual SLAM 封装 — 立体 VIO + 回环检测 |
| `nvblox_mapping` | **稳定** | 是 | Nvblox TSDF/ESDF 3D 重建 |
| `object_detection` | 预留 | 是 | YOLO/DetectNet (未来) |
| `sensor_fusion` | 预留 | 部分 | 多传感器卡尔曼滤波 (未来) |

**数据流**:
```
相机 IR 立体 → visual_slam → TF (map→odom→base_link) + /visual_slam/tracking/odometry
相机深度 + TF → nvblox_mapping → /nvblox_node/map_slice (OccupancyGrid)
```

### 2.3 导航层 (`src/navigation/`) — Docker

| 包 | 状态 | 描述 |
|---------|--------|-------------|
| `nav2_bringup` | **稳定** | Nav2 栈配置 — MPPI 控制器, Smac 规划器 |
| `costmap_bridge` | **稳定** | Nvblox 地图 QoS 中继 + 可选的 depth→scan |
| `path_planning` | 预留 | 自定义规划器, 基于 RL 的规划 (未来) |

**规划器**: Smac Hybrid-A\* (REEDS_SHEPP 运动模型)
**控制器**: MPPI (Model Predictive Path Integral) — GPU 友好, 基于采样
**定位**: Visual SLAM 里程计 (默认) 或 AMCL (使用已知地图)

### 2.4 控制层 (`src/control/`) — Docker

| 包 | 状态 | 描述 |
|---------|--------|-------------|
| `robot_controller` | **活跃** (stub) | `/cmd_vel` → 电机 PWM/CAN, 看门狗急停 |

当前实现订阅 `/cmd_vel` 和 `/odom`。电机指令转换 (PWM/CAN) 标记为 TODO。

### 2.5 工具层 (`src/tools/`) — Docker

| 包 | 状态 | 描述 |
|---------|--------|-------------|
| `system_monitor` | **活跃** (stub) | 以 1 Hz 发布 `robot_msgs/RobotStatus` |
| `data_recorder` | **活跃** (stub) | 可配置的 ROS2 bag 录制 (委托给 CLI) |

### 2.6 接口 (`src/interfaces/`)

| 包 | 描述 |
|---------|-------------|
| `robot_msgs` | 4 个消息 + 1 个服务 + 1 个动作 — 所有模块均依赖此包 |

**自定义消息**:
- `RobotStatus.msg` — 健康状态: state, battery, GPU temp, error flags
- `TaskCommand.msg` — 高层任务: NAVIGATE, EXPLORE, PATROL, DOCK
- `PerceptionOutput.msg` — 聚合输出: detected objects, free space, terrain
- `TerrainInfo.msg` — 可通行性地图, 地形分类

## 3. 通信架构

```mermaid
graph LR
    subgraph HOST["HOST"]
        CAM["Orbbec Gemini 335L<br/>orbbec_camera_node"]
    end

    subgraph DOCKER["Docker (ros2_framework:dev)"]
        subgraph SLAM["Visual SLAM"]
            VIO["VIO 流水线"]
        end

        subgraph NVBLOX["Nvblox"]
            TSDF["TSDF 构建器"]
        end

        subgraph NAV2["Nav2 栈"]
            COSTMAP["2D 代价地图"]
            PLANNER["全局规划器"]
            MPPI["MPPI 控制器"]
        end

        subgraph CTRL["控制"]
            MOTOR["电机驱动"]
        end

        BRIDGE["costmap_bridge"]
    end

    CAM -->|"/camera/left_ir + /camera/right_ir"| VIO
    CAM -->|"/camera/depth/image_raw"| TSDF
    VIO -->|"/tf"| TSDF
    VIO -->|"/tf"| COSTMAP
    VIO -->|"/visual_slam/tracking/odometry"| NAV2
    TSDF -->|"/nvblox_node/map_slice"| BRIDGE
    BRIDGE -->|"/map (TRANSIENT_LOCAL)"| COSTMAP
    CAM -->|"/camera/depth/points"| COSTMAP
    COSTMAP --> PLANNER
    PLANNER -->|"/plan"| MPPI
    MPPI -->|"/cmd_vel"| MOTOR
```

## 4. 关键设计决策

| 决策 | 理由 |
|----------|-----------|
| 相机驱动在 HOST 上运行 | 需要 USB 访问; Docker USB 透传不可靠 |
| 感知 + 导航在 Docker 中 | Isaac ROS GPU 库已打包在 Docker 镜像中 |
| 单体仓库 (非多仓库) | 单一事实来源, 跨模块原子提交 |
| 自定义 `robot_msgs` 接口包 | 解耦模块 — 没有模块直接依赖另一个模块 |
| 参数放在 `config/` 而非 `share/` | 不受 colcon 构建产物影响, 易于版本控制 |
| 三级 launch (system→module→component) | 任何组件均可独立启动以进行调试 |
| Docker host 网络 + UDP DDS | 无 NAT 开销, 容器通过 DDS 互相发现 |
| SHM 传输已禁用 | Docker 容器不轻易共享 `/dev/shm` |
| ccache 配合 CUDA 编译器封装 | 增量构建: 在 Orin NX 上从 5 分钟降至 30 秒 |

## 5. 模块状态汇总

| 模块 | 状态 | GPU | 运行位置 |
|--------|--------|-----|-------------|
| camera_driver | **稳定** | 否 | HOST |
| visual_slam | **稳定** | 是 | Docker |
| nvblox_mapping | **稳定** | 是 | Docker |
| nav2_bringup | **稳定** | 否 | Docker |
| costmap_bridge | **稳定** | 否 | Docker |
| robot_controller | **Stub** | 否 | Docker |
| system_monitor | **Stub** | 否 | Docker |
| data_recorder | **Stub** | 否 | Docker |
| object_detection | 预留 | — | — |
| sensor_fusion | 预留 | — | — |
| path_planning | 预留 | — | — |
| imu_driver | 预留 | — | — |
| lidar_driver | 预留 | — | — |
| isaac_sim_bridge | 预留 | — | — |

## 6. 未来扩展路径

| 模块 | 路径 | 集成点 |
|--------|------|-------------------|
| Isaac Sim | `src/simulation/isaac_sim_bridge/` | 用仿真 Topic 替代硬件传感器 |
| 强化学习 | `src/navigation/path_planning/` | Nav2 中的自定义规划器插件 |
| 机械臂 | `src/control/arm_controller/` | MoveIt2 + 自定义机械臂接口 |
| 地形分析 | `src/perception/sensor_fusion/` | 高程建图 + 可通行性分析 |
| 多传感器融合 | `src/perception/sensor_fusion/` | EKF/UKF 用于 LiDAR + 相机 + IMU |
