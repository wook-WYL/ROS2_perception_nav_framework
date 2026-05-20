# System Overview

> 科研机器人感知导航系统 — 完整架构文档

---

## 1. System Architecture

```mermaid
graph TB
    subgraph HARDWARE["🖥️ Hardware Layer"]
        JETSON["Jetson Orin NX<br/>2048 CUDA cores<br/>16GB RAM<br/>ARM aarch64"]
        RS["RealSense D455<br/>RGB-D Stereo + IMU"]
        MOTORS["Motor Drivers<br/>Differential Drive"]
    end

    subgraph DOCKER["🐳 Docker Runtime"]
        subgraph CONTAINERS["Service Containers"]
            direction LR
            C1["robot-shell<br/>Dev Entry"]
            C2["sensors<br/>Camera Drivers"]
            C3["visual-slam<br/>VIO + Loop"]
            C4["nvblox<br/>TSDF/ESDF"]
            C5["nav2<br/>Navigation Stack"]
            C6["rviz<br/>Visualization"]
        end

        DDS["DDS Discovery<br/>UDP / ROS_DOMAIN_ID"]
        HOSTNET["host network mode"]
    end

    subgraph ROS["🤖 ROS2 Layer"]
        DRIVERS["Drivers Layer<br/>camera_driver"]
        PERCEPTION["Perception Layer<br/>visual_slam / nvblox_mapping"]
        NAVIGATION["Navigation Layer<br/>nav2_bringup"]
        CONTROL["Control Layer<br/>robot_controller"]
        TOOLS["Tools Layer<br/>system_monitor / data_recorder"]
        INTERFACES["Interface Layer<br/>robot_msgs"]
    end

    subgraph APPS["🎯 Applications"]
        SLAM_APP["Visual SLAM"]
        MAPPING["3D Mapping"]
        NAV_APP["Autonomous Nav"]
        EXPLORE["Exploration"]
        RESEARCH["RL / Terrain Analysis"]
    end

    HARDWARE --> DOCKER
    DOCKER --> ROS
    ROS --> APPS
    INTERFACES -.-> DRIVERS
    INTERFACES -.-> PERCEPTION
    INTERFACES -.-> NAVIGATION
    INTERFACES -.-> CONTROL
    INTERFACES -.-> TOOLS
```

## 2. Module Descriptions

### 2.1 Driver Layer (`src/drivers/`)

| Package | Status | Description |
|---|---|---|
| `camera_driver` | Active | RealSense D435/D455 wrapper — RGB, depth, IR stereo, IMU |
| `imu_driver` | Reserved | External IMU (BNO055, ICM-20948) |
| `lidar_driver` | Reserved | 2D/3D LiDAR (RPLIDAR, Ouster) |

**Interfaces**:
- Publishes: `/camera/color/image_raw`, `/camera/depth/image_rect_raw`, `/camera/depth/color/points`, `/camera/infra1/image_rect_raw`, `/camera/infra2/image_rect_raw`, `/camera/accel/sample`
- Publishes TF: `base_link` → `camera_link` → `camera_*_frame`

### 2.2 Perception Layer (`src/perception/`)

| Package | Status | GPU | Description |
|---|---|---|---|
| `visual_slam` | Active | Yes | Isaac ROS Visual SLAM — stereo VIO + loop closure, publishes `/visual_slam/tracking/odometry` + TF |
| `nvblox_mapping` | Active | Yes | GPU TSDF/ESDF from depth + pose, publishes `/nvblox_node/map_slice` for Nav2 |
| `object_detection` | Reserved | Yes | YOLO/DetectNet for obstacle detection |
| `sensor_fusion` | Reserved | Partial | Multi-sensor Kalman filter fusion |

**Data Flow**:
```
Camera images + IMU → visual_slam → TF (map→odom→base_link)
                                      odom (nav_msgs/Odometry)
Depth + CameraInfo + TF → nvblox → TSDF mesh
                                    ESDF slice → Nav2 costmap
```

### 2.3 Navigation Layer (`src/navigation/`)

| Package | Status | Description |
|---|---|---|
| `nav2_bringup` | Active | Nav2 stack config — MPPI controller, Smac Planner (optional), SLAM Toolbox |
| `path_planning` | Reserved | Custom global/local planners, RL-based planning |

**Planner**: Navfn (default) or Smac Hybrid-A\* (research mode)
**Controller**: MPPI (Model Predictive Path Integral) — GPU-friendly, sampling-based
**Localization**: SLAM Toolbox (mapping mode) or AMCL (localization mode)

### 2.4 Control Layer (`src/control/`)

| Package | Status | Description |
|---|---|---|
| `robot_controller` | Active | `/cmd_vel` → motor PWM/CAN, publishes `/odom` (wheel), watchdog e-stop |

### 2.5 Tools Layer (`src/tools/`)

| Package | Status | Description |
|---|---|---|
| `system_monitor` | Active | Publishes `robot_msgs/RobotStatus` at 1Hz — GPU temp, battery, errors |
| `data_recorder` | Active | Configurable ROS2 bag recording with trigger conditions |

### 2.6 Interfaces (`src/interfaces/`)

| Package | Description |
|---|---|
| `robot_msgs` | 4 messages + 1 service + 1 action — all modules depend on this |

**Custom Messages**:
- `RobotStatus.msg` — health: state, battery, GPU temp, error flags
- `TaskCommand.msg` — high-level task: NAVIGATE, EXPLORE, PATROL, DOCK
- `PerceptionOutput.msg` — aggregated: detected objects, free space, terrain
- `TerrainInfo.msg` — traversability map, terrain classification

**Service**: `SetMode.srv` — switch operation modes
**Action**: `ExploreTask.action` — autonomous exploration with progress feedback

## 3. Communication Architecture

```mermaid
graph LR
    subgraph Sensors
        CAM["/camera/*"]
        IMU["/camera/accel/sample"]
    end

    subgraph SLAM["Visual SLAM"]
        VIO["VIO Pipeline"]
        LOOP["Loop Closure"]
    end

    subgraph NVBLOX["Nvblox"]
        TSDF["TSDF Builder"]
        ESDF["ESDF Builder"]
    end

    subgraph NAV2["Nav2 Stack"]
        COSTMAP["Costmap 2D"]
        PLANNER["Global Planner"]
        MPPI["MPPI Controller"]
    end

    subgraph CTRL["Control"]
        MOTOR["Motor Driver"]
    end

    CAM -->|"image_rect"| VIO
    IMU -->|"accel"| VIO
    VIO -->|"/tf"| TSDF
    VIO -->|"/tf"| COSTMAP
    CAM -->|"depth + camera_info"| TSDF
    TSDF -->|"ESDF slice"| ESDF
    ESDF -->|"/nvblox_node/map_slice"| COSTMAP
    COSTMAP -->|"costmap"| PLANNER
    PLANNER -->|"/plan"| MPPI
    MPPI -->|"/cmd_vel"| MOTOR
    VIO -->|"/visual_slam/tracking/odometry"| COSTMAP
```

## 4. Key Design Decisions

| Decision | Rationale |
|---|---|
| Monorepo (not multi-repo) | Single source of truth, atomic commits across modules |
| Custom `robot_msgs` interface package | Decouples modules — no module directly depends on another |
| Parameters in `config/` not `share/` | Survives colcon build artifacts, easy to version control |
| 3-tier launch (system→module→component) | Any component can be launched independently for debugging |
| Docker host network + UDP DDS | No NAT overhead, containers discover each other via DDS |
| SHM transport disabled | Docker containers don't share `/dev/shm` easily |
| ccache with CUDA compiler wrapper | Incremental builds: from 5 min to 30 sec on Orin NX |
| Python for orchestration, C++ for compute | Python: launch scripts, monitors, recorders. C++: perception pipelines, controllers |

## 5. Future Expansion Paths

| Module | Path | Integration Point |
|---|---|---|
| Isaac Sim | `src/simulation/isaac_sim_bridge/` | Replace hardware sensors with sim topics |
| Reinforcement Learning | `src/navigation/path_planning/` | Custom planner plugin in Nav2 |
| Robotic Arm | `src/control/arm_controller/` | MoveIt2 + custom arm interfaces |
| Terrain Analysis | `src/perception/sensor_fusion/` | Elevation mapping + traversability |
| Multi-Sensor Fusion | `src/perception/sensor_fusion/` | EKF/UKF for LiDAR + Camera + IMU |
