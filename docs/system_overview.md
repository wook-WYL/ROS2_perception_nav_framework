---
status: current
last_verified: 2026-07-09
verified_against: launch/system/system_bringup.launch.py + launch/navigation/navigation_pipeline.launch.py
---

# System Overview

> 科研机器人感知导航系统 — 完整架构文档

---

## 1. System Architecture

```mermaid
graph TB
    subgraph HARDWARE["🖥️ Hardware Layer"]
        JETSON["Jetson Orin NX<br/>2048 CUDA cores<br/>16GB RAM<br/>ARM aarch64"]
        GEMINI["Orbbec Gemini 335L<br/>Stereo IR + Depth + RGB + IMU"]
        MOTORS["Motor Drivers<br/>Differential Drive"]
    end

    subgraph DOCKER["🐳 Docker Runtime"]
        subgraph CONTAINERS["Service Containers"]
            direction LR
            C1["robot-shell<br/>Dev Entry"]
            C2["visual-slam<br/>VIO + Loop"]
            C3["nvblox<br/>TSDF/ESDF"]
            C4["nav2<br/>Navigation Stack"]
            C5["rviz<br/>Visualization"]
        end

        DDS["DDS Discovery<br/>UDP / ROS_DOMAIN_ID=99"]
        HOSTNET["host network mode"]
    end

    subgraph ROS["🤖 ROS2 Layer"]
        DRIVERS["Drivers Layer<br/>orbbec_camera (HOST)"]
        PERCEPTION["Perception Layer<br/>visual_slam / nvblox_mapping"]
        NAVIGATION["Navigation Layer<br/>costmap_bridge + nav2_bringup"]
        CONTROL["Control Layer<br/>robot_controller"]
        TOOLS["Tools Layer<br/>system_monitor / data_recorder"]
        INTERFACES["Interface Layer<br/>robot_msgs"]
    end

    HARDWARE --> DOCKER
    DOCKER --> ROS
    INTERFACES -.-> DRIVERS
    INTERFACES -.-> PERCEPTION
    INTERFACES -.-> NAVIGATION
    INTERFACES -.-> CONTROL
    INTERFACES -.-> TOOLS
```

## 2. Module Descriptions

### 2.1 Camera Driver (HOST — `src/drivers/camera_driver/`)

| Property | Value |
|----------|-------|
| Camera | **Orbbec Gemini 335L** |
| Interface | USB 3.0 Type-C |
| Driver | `orbbec_camera_node` (runs on **HOST**, not in Docker) |
| Resolution | IR: 848×480 @ 30fps, Depth: 640×400 @ 30fps |

**Topics published**:
- `/camera/left_ir/image_raw` + `/camera/left_ir/camera_info` — VSLAM 左目输入
- `/camera/right_ir/image_raw` + `/camera/right_ir/camera_info` — VSLAM 右目输入
- `/camera/depth/image_raw` + `/camera/depth/camera_info` — Nvblox 深度输入
- `/camera/depth/points` — Nav2 local costmap 点云输入
- `/camera/color/image_raw` — 彩色图像 (可选)
- `/camera/accel/sample` — IMU 加速度计
- TF: `base_link` → `camera_link` (static, x=0.15, z=0.35)

### 2.2 Perception Layer (`src/perception/`) — Docker

| Package | Status | GPU | Description |
|---------|--------|-----|-------------|
| `visual_slam` | **Stable** | Yes | Isaac ROS Visual SLAM wrapper — stereo VIO + loop closure |
| `nvblox_mapping` | **Stable** | Yes | Nvblox TSDF/ESDF 3D reconstruction |
| `object_detection` | Reserved | Yes | YOLO/DetectNet (future) |
| `sensor_fusion` | Reserved | Partial | Multi-sensor Kalman filter (future) |

**Data Flow**:
```
Camera IR stereo → visual_slam → TF (map→odom→base_link) + /visual_slam/tracking/odometry
Camera depth + TF → nvblox_mapping → /nvblox_node/map_slice (OccupancyGrid)
```

### 2.3 Navigation Layer (`src/navigation/`) — Docker

| Package | Status | Description |
|---------|--------|-------------|
| `nav2_bringup` | **Stable** | Nav2 stack config — MPPI controller, Smac planner |
| `costmap_bridge` | **Stable** | Nvblox map QoS relay + optional depth→scan |
| `path_planning` | Reserved | Custom planners, RL-based planning (future) |

**Planner**: Smac Hybrid-A\* (REEDS_SHEPP motion model)
**Controller**: MPPI (Model Predictive Path Integral) — GPU-friendly, sampling-based
**Localization**: Visual SLAM odometry (default) or AMCL (with known map)

### 2.4 Control Layer (`src/control/`) — Docker

| Package | Status | Description |
|---------|--------|-------------|
| `robot_controller` | **Active** (stub) | `/cmd_vel` → motor PWM/CAN, watchdog e-stop |

The current implementation subscribes to `/cmd_vel` and `/odom`. Motor command conversion (PWM/CAN) is marked as TODO.

### 2.5 Tools Layer (`src/tools/`) — Docker

| Package | Status | Description |
|---------|--------|-------------|
| `system_monitor` | **Active** (stub) | Publishes `robot_msgs/RobotStatus` at 1 Hz |
| `data_recorder` | **Active** (stub) | Configurable ROS2 bag recording (delegates to CLI) |

### 2.6 Interfaces (`src/interfaces/`)

| Package | Description |
|---------|-------------|
| `robot_msgs` | 4 messages + 1 service + 1 action — all modules depend on this |

**Custom Messages**:
- `RobotStatus.msg` — health: state, battery, GPU temp, error flags
- `TaskCommand.msg` — high-level task: NAVIGATE, EXPLORE, PATROL, DOCK
- `PerceptionOutput.msg` — aggregated: detected objects, free space, terrain
- `TerrainInfo.msg` — traversability map, terrain classification

## 3. Communication Architecture

```mermaid
graph LR
    subgraph HOST["HOST"]
        CAM["Orbbec Gemini 335L<br/>orbbec_camera_node"]
    end

    subgraph DOCKER["Docker (ros2_framework:dev)"]
        subgraph SLAM["Visual SLAM"]
            VIO["VIO Pipeline"]
        end

        subgraph NVBLOX["Nvblox"]
            TSDF["TSDF Builder"]
        end

        subgraph NAV2["Nav2 Stack"]
            COSTMAP["Costmap 2D"]
            PLANNER["Global Planner"]
            MPPI["MPPI Controller"]
        end

        subgraph CTRL["Control"]
            MOTOR["Motor Driver"]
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

## 4. Key Design Decisions

| Decision | Rationale |
|----------|-----------|
| Camera driver on HOST | USB access required; Docker USB passthrough unreliable |
| Perception + Nav in Docker | Isaac ROS GPU libraries are bundled in Docker image |
| Monorepo (not multi-repo) | Single source of truth, atomic commits across modules |
| Custom `robot_msgs` interface package | Decouples modules — no module directly depends on another |
| Parameters in `config/` not `share/` | Survives colcon build artifacts, easy to version control |
| 3-tier launch (system→module→component) | Any component can be launched independently for debugging |
| Docker host network + UDP DDS | No NAT overhead, containers discover each other via DDS |
| SHM transport disabled | Docker containers don't share `/dev/shm` easily |
| ccache with CUDA compiler wrapper | Incremental builds: from 5 min to 30 sec on Orin NX |

## 5. Module Status Summary

| Module | Status | GPU | Run Location |
|--------|--------|-----|-------------|
| camera_driver | **Stable** | No | HOST |
| visual_slam | **Stable** | Yes | Docker |
| nvblox_mapping | **Stable** | Yes | Docker |
| nav2_bringup | **Stable** | No | Docker |
| costmap_bridge | **Stable** | No | Docker |
| robot_controller | **Stub** | No | Docker |
| system_monitor | **Stub** | No | Docker |
| data_recorder | **Stub** | No | Docker |
| object_detection | Reserved | — | — |
| sensor_fusion | Reserved | — | — |
| path_planning | Reserved | — | — |
| imu_driver | Reserved | — | — |
| lidar_driver | Reserved | — | — |
| isaac_sim_bridge | Reserved | — | — |

## 6. Future Expansion Paths

| Module | Path | Integration Point |
|--------|------|-------------------|
| Isaac Sim | `src/simulation/isaac_sim_bridge/` | Replace hardware sensors with sim topics |
| Reinforcement Learning | `src/navigation/path_planning/` | Custom planner plugin in Nav2 |
| Robotic Arm | `src/control/arm_controller/` | MoveIt2 + custom arm interfaces |
| Terrain Analysis | `src/perception/sensor_fusion/` | Elevation mapping + traversability |
| Multi-Sensor Fusion | `src/perception/sensor_fusion/` | EKF/UKF for LiDAR + Camera + IMU |
