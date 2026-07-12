---
status: current
last_verified: 2026-07-09
verified_against: src/ package.xml files
---

# Package Tree & Dependency Map

> 所有 Package 列表、依赖关系、耦合度分析

---

## 1. Package Dependency Graph

```mermaid
graph TB
    subgraph EXTERNAL["External (Isaac ROS / ROS2)"]
        IR_VSLAM["isaac_ros_visual_slam"]
        IR_NVBLOX["isaac_ros_nvblox"]
        IR_NITROS["isaac_ros_nitros"]
        N2_BRINGUP["nav2_bringup"]
        N2_MPPI["nav2_mppi_controller"]
        N2_SMAC["nav2_smac_planner"]
        OBB["orbbec_camera"]
    end

    subgraph INTERFACES["Interface Layer (0 internal deps)"]
        ROBOT_MSGS["robot_msgs<br/>4 msg + 1 srv + 1 action"]
    end

    subgraph DRIVERS["Driver Layer"]
        CAM_DRV["camera_driver<br/>→ robot_msgs<br/>→ orbbec_camera"]
    end

    subgraph PERCEPTION["Perception Layer"]
        VSLAM["visual_slam<br/>→ robot_msgs<br/>→ isaac_ros_visual_slam"]
        NVBLOX["nvblox_mapping<br/>→ robot_msgs<br/>→ isaac_ros_nvblox"]
    end

    subgraph NAVIGATION["Navigation Layer"]
        NAV2["nav2_bringup<br/>→ robot_msgs<br/>→ nav2_* (7 pkgs)"]
        BRIDGE["costmap_bridge<br/>→ rclpy"]
    end

    subgraph CONTROL["Control Layer"]
        CTRL["robot_controller<br/>→ robot_msgs"]
    end

    subgraph TOOLS["Tools Layer"]
        MONITOR["system_monitor<br/>→ robot_msgs"]
        RECORDER["data_recorder<br/>→ robot_msgs"]
    end

    ROBOT_MSGS --> CAM_DRV
    ROBOT_MSGS --> VSLAM
    ROBOT_MSGS --> NVBLOX
    ROBOT_MSGS --> NAV2
    ROBOT_MSGS --> CTRL
    ROBOT_MSGS --> MONITOR
    ROBOT_MSGS --> RECORDER

    IR_VSLAM --> VSLAM
    IR_NVBLOX --> NVBLOX
    IR_NITROS --> VSLAM
    N2_BRINGUP --> NAV2
    N2_MPPI --> NAV2
    N2_SMAC --> NAV2
    OBB --> CAM_DRV
```

## 2. Complete Package List

### 2.1 Internal Packages (8 active + 7 reserved)

| Package | Path | Type | Status | Language |
|---------|------|------|--------|----------|
| `robot_msgs` | `src/interfaces/robot_msgs` | Interface | **Active** | ROS2 .msg/.srv/.action |
| `visual_slam` | `src/perception/visual_slam` | Perception | **Active** | Python+Launch |
| `nvblox_mapping` | `src/perception/nvblox` | Perception | **Active** | Python+Launch |
| `nav2_bringup` | `src/navigation/nav2_bringup` | Navigation | **Active** | Python+Launch+Config |
| `costmap_bridge` | `src/navigation/costmap_bridge` | Navigation | **Active** | Python |
| `robot_controller` | `src/control/robot_controller` | Control | **Active** (stub) | Python |
| `camera_driver` | `src/drivers/camera_driver` | Driver | **Active** | Python+Launch |
| `system_monitor` | `src/tools/system_monitor` | Tool | **Active** (stub) | Python |
| `data_recorder` | `src/tools/data_recorder` | Tool | **Active** (stub) | Python |

| Package | Path | Status |
|---------|------|--------|
| `sensor_msgs` | `src/interfaces/sensor_msgs` | Reserved — custom sensor interfaces |
| `object_detection` | `src/perception/object_detection` | Reserved — YOLO/DetectNet |
| `sensor_fusion` | `src/perception/sensor_fusion` | Reserved — EKF/multi-sensor |
| `path_planning` | `src/navigation/path_planning` | Reserved — RL planner |
| `imu_driver` | `src/drivers/imu_driver` | Reserved — external IMU |
| `lidar_driver` | `src/drivers/lidar_driver` | Reserved — LiDAR |
| `isaac_sim_bridge` | `src/simulation/isaac_sim_bridge` | Reserved — Isaac Sim |

> **Note**: `nvblox_mapping` is the package name but the directory is `src/perception/nvblox/`. Always use the package name in `ros2 launch` commands.

### 2.2 External Dependencies

| Package | Provider | Type | GPU |
|---------|----------|------|-----|
| `isaac_ros_visual_slam` | NVIDIA Isaac ROS 3.2 | Perception | Yes |
| `isaac_ros_nvblox` | NVIDIA Isaac ROS 3.2 | 3D Mapping | Yes |
| `isaac_ros_nitros` | NVIDIA Isaac ROS 3.2 | Compute Graph | Yes |
| `isaac_ros_common` | NVIDIA Isaac ROS 3.2 | Utilities | No |
| `nav2_bringup` | ROS2 Nav2 | Navigation | No |
| `nav2_mppi_controller` | ROS2 Nav2 | Controller | No |
| `nav2_smac_planner` | ROS2 Nav2 | Planner | No |
| `nav2_navfn_planner` | ROS2 Nav2 | Planner | No |
| `nav2_amcl` | ROS2 Nav2 | Localization | No |
| `slam_toolbox` | ROS2 Slam Toolbox | SLAM | No |
| `orbbec_camera` | Orbbec SDK ROS2 | Driver | No |
| `rclcpp` / `rclpy` | ROS2 Core | Runtime | No |
| `tf2_ros` | ROS2 Geometry | TF | No |
| `cv_bridge` | ROS2 Vision | Image Bridge | No |
| `image_transport` | ROS2 Image | Transport | No |

## 3. Coupling Analysis

```mermaid
graph LR
    subgraph L0["Level 0: Zero Internal Dependencies"]
        MSGS["robot_msgs"]
    end

    subgraph L1["Level 1: Depend Only on robot_msgs"]
        CAM["camera_driver"]
        CTRL["robot_controller"]
        MON["system_monitor"]
        REC["data_recorder"]
        BR["costmap_bridge"]
    end

    subgraph L2["Level 2: Depend on robot_msgs + External"]
        VSLAM["visual_slam ↓ isaac_ros_visual_slam"]
        NV["nvblox_mapping ↓ isaac_ros_nvblox"]
        NAV["nav2_bringup ↓ nav2_* (7 pkgs)"]
    end

    L0 --> L1
    L0 --> L2
    EXTERN["External (Isaac ROS)"] -.-> L2
```

**耦合规则**：
- Package 之间 **无直接依赖**（除 `robot_msgs` 接口层）
- 所有模块仅通过 **topic/service/action** 通信
- `robot_msgs` 是唯一的共享依赖 — 修改它 = 全部模块需重新编译

## 4. Build Order

```mermaid
graph TB
    STEP1["1. robot_msgs<br/>(no internal deps)"]
    STEP2["2. All L1 packages<br/>(camera_driver, costmap_bridge, robot_controller,<br/>system_monitor, data_recorder)"]
    STEP3["3. L2 packages<br/>(visual_slam, nvblox_mapping,<br/>nav2_bringup)"]

    STEP1 --> STEP2
    STEP2 --> STEP3
```

`colcon build` 自动解析依赖顺序，无需手动指定。上述仅为逻辑顺序说明。

## 5. Package Checklist for New Modules

新增 package 时必须提供：

- [ ] `package.xml` — 声明 `buildtool_depend`, `depend`, `exec_depend`
- [ ] `CMakeLists.txt` / `setup.py` — 编译入口
- [ ] `resource/<package_name>` — ament index marker
- [ ] `config/<name>_params.yaml` — 参数文件（如有）
- [ ] `launch/<name>_bringup.launch.py` — 独立启动文件（如有）
- [ ] Node script（`<package>/<node>.py` 或 C++ 源）
- [ ] 模块级 launch 入口注册到 `launch/<module>/`
- [ ] （可选）注册到 `launch/system/system_bringup.launch.py`
